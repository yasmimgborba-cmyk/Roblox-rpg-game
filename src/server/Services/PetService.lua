-- Pets: abrir ovos, mochila, equipar e dano extra.
-- Os ovos ficam em barracas na vila (Map > Village > EggStand). As chances aparecem
-- em cima de cada ovo ANTES da compra (regra do Roblox para itens aleatórios).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PetService = {}

local DataService
local MonetizationService
local eggRemote
local busy = {}

local function findPet(profile, id)
	for index, pet in ipairs(profile.Pets) do
		if pet.id == id then
			return pet, index
		end
	end
	return nil
end

local function isValidPet(pet)
	return type(pet) == "table" and Config.Eggs[pet.e] ~= nil and Config.RarityPower[pet.r] ~= nil
end

-- Manda a mochila para o cliente (atributo JSON) e os equipados para todos verem
local function sync(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local slots = MonetizationService.GetPetSlots(player)
	while #profile.Equipped > slots do
		table.remove(profile.Equipped)
	end
	local equippedPets = {}
	for _, id in ipairs(profile.Equipped) do
		local pet = findPet(profile, id)
		if pet then
			table.insert(equippedPets, { e = pet.e, r = pet.r })
		end
	end
	player:SetAttribute("PetsData", HttpService:JSONEncode({ pets = profile.Pets, equipped = profile.Equipped }))
	player:SetAttribute("EquippedPets", HttpService:JSONEncode(equippedPets))
	player:SetAttribute("PetSlots", slots)
	player:SetAttribute("PetDamage", PetService.GetPetDamage(player))
end
PetService.Sync = sync

function PetService.GetPetDamage(player)
	local profile = DataService.Get(player)
	if not profile then
		return 0
	end
	local total = 0
	for _, id in ipairs(profile.Equipped) do
		local pet = findPet(profile, id)
		if pet then
			total = total + Config.GetPetPower(pet.e, pet.r)
		end
	end
	return total
end

local function rollRarity(lucky)
	local chances = Config.GetEggChances(lucky)
	local roll = math.random() * 100
	local acc = 0
	for index, chance in ipairs(chances) do
		acc = acc + chance
		if roll <= acc then
			return index
		end
	end
	return 1
end

function PetService.HatchEgg(player, eggIndex)
	local profile = DataService.Get(player)
	local egg = Config.Eggs[eggIndex]
	if not profile or not egg then
		return
	end
	if busy[player] then
		return
	end
	if egg.World > profile.Worlds then
		eggRemote:FireClient(player, "error", "Desbloqueie " .. Config.Worlds[egg.World].Name .. " primeiro.")
		return
	end
	if #profile.Pets >= Config.MaxPets then
		eggRemote:FireClient(player, "error", "Mochila cheia! Solte alguns pets.")
		return
	end
	if profile.Coins < egg.Price then
		eggRemote:FireClient(player, "error", "Moedas insuficientes.")
		return
	end

	busy[player] = true
	DataService.Increment(player, "Coins", -egg.Price)
	local rarity = rollRarity(MonetizationService.IsLucky(player))
	local pet = { id = profile.NextPetId, e = eggIndex, r = rarity }
	DataService.Set(player, "NextPetId", profile.NextPetId + 1)
	table.insert(profile.Pets, pet)

	-- Equipa sozinho se tiver vaga
	if #profile.Equipped < MonetizationService.GetPetSlots(player) then
		table.insert(profile.Equipped, pet.id)
	end
	sync(player)
	eggRemote:FireClient(player, "hatched", eggIndex, rarity)
	task.delay(1, function()
		busy[player] = nil
	end)
end

local function equip(player, id)
	local profile = DataService.Get(player)
	if not profile or type(id) ~= "number" then
		return false, "Pet inválido."
	end
	if not findPet(profile, id) then
		return false, "Pet não encontrado."
	end
	if table.find(profile.Equipped, id) then
		return false, "Já equipado."
	end
	if #profile.Equipped >= MonetizationService.GetPetSlots(player) then
		return false, "Sem vagas. Desequipe um pet ou compre +2 vagas."
	end
	table.insert(profile.Equipped, id)
	sync(player)
	return true, "Equipado!"
end

local function unequip(player, id)
	local profile = DataService.Get(player)
	if not profile then
		return false, ""
	end
	local index = table.find(profile.Equipped, id)
	if index then
		table.remove(profile.Equipped, index)
		sync(player)
	end
	return true, "Desequipado."
end

local function release(player, id)
	local profile = DataService.Get(player)
	if not profile or type(id) ~= "number" then
		return false, ""
	end
	local _, index = findPet(profile, id)
	if not index then
		return false, "Pet não encontrado."
	end
	unequip(player, id)
	table.remove(profile.Pets, index)
	sync(player)
	return true, "Pet solto."
end

local function equipBest(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, ""
	end
	local sorted = table.clone(profile.Pets)
	table.sort(sorted, function(a, b)
		return Config.GetPetPower(a.e, a.r) > Config.GetPetPower(b.e, b.r)
	end)
	profile.Equipped = {}
	for i = 1, math.min(MonetizationService.GetPetSlots(player), #sorted) do
		table.insert(profile.Equipped, sorted[i].id)
	end
	sync(player)
	return true, "Melhores pets equipados!"
end

-- Coloca o ProximityPrompt e a placa de chances em cada barraca de ovo
local function setupStands()
	local map = workspace:WaitForChild("Map", 30)
	if not map then
		return
	end
	for _, stand in ipairs(map:GetDescendants()) do
		local eggIndex = stand:IsA("Model") and stand:GetAttribute("EggIndex")
		local egg = eggIndex and Config.Eggs[eggIndex]
		local anchor = egg and stand:FindFirstChild("Egg")
		if anchor then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "HatchEgg"
			prompt.ActionText = "Abrir (" .. Config.FormatNumber(egg.Price) .. " moedas)"
			prompt.ObjectText = egg.Name
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			prompt.Triggered:Connect(function(player)
				PetService.HatchEgg(player, eggIndex)
			end)
		end
	end
end

function PetService.LoadPlayer(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	-- Limpa dados estranhos
	local clean = {}
	for _, pet in ipairs(profile.Pets) do
		if isValidPet(pet) and type(pet.id) == "number" then
			table.insert(clean, pet)
		end
	end
	profile.Pets = clean
	local equipped = {}
	for _, id in ipairs(profile.Equipped) do
		if findPet(profile, id) and not table.find(equipped, id) then
			table.insert(equipped, id)
		end
	end
	profile.Equipped = equipped
	sync(player)
end

function PetService.Start(services, remotes)
	DataService = services.DataService
	MonetizationService = services.MonetizationService
	eggRemote = remotes.Egg

	remotes.PetAction.OnServerInvoke = function(player, action, id)
		if action == "equip" then
			return equip(player, id)
		elseif action == "unequip" then
			return unequip(player, id)
		elseif action == "release" then
			return release(player, id)
		elseif action == "best" then
			return equipBest(player)
		end
		return false, "Ação inválida."
	end

	-- Comprou o gamepass de vagas: atualiza na hora
	Players.PlayerAdded:Connect(function(player)
		player:GetAttributeChangedSignal("Pass_PetSlots"):Connect(function()
			sync(player)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)

	task.spawn(setupStands)
end

return PetService
