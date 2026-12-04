-- Ponto de entrada do servidor do Slime Hunter
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Services = script.Parent:WaitForChild("Services")
local DataService = require(Services.DataService)
local MonetizationService = require(Services.MonetizationService)
local PetService = require(Services.PetService)
local CombatService = require(Services.CombatService)
local WorldService = require(Services.WorldService)
local WeaponService = require(Services.WeaponService)
local MapBuilder = require(Services.MapBuilder)

-- ===== Remotes (o cliente só PEDE; o servidor decide tudo) =====
local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"
local remotes = {}
local function remote(className, name)
	local object = Instance.new(className)
	object.Name = name
	object.Parent = remotesFolder
	remotes[name] = object
	return object
end
remote("RemoteFunction", "BuyWeapon")
remote("RemoteFunction", "Rebirth")
remote("RemoteFunction", "PetAction")
remote("RemoteFunction", "WorldAction")
remote("RemoteEvent", "Attack") -- cliente -> servidor: "quero atacar"
remote("RemoteEvent", "Hit") -- servidor -> cliente: dano, morte, moedas
remote("RemoteEvent", "Egg") -- servidor -> cliente: resultado do ovo
remote("RemoteEvent", "Notify") -- servidor -> cliente: avisos
remotesFolder.Parent = ReplicatedStorage

local services = {
	DataService = DataService,
	MonetizationService = MonetizationService,
	PetService = PetService,
	CombatService = CombatService,
	WorldService = WorldService,
	WeaponService = WeaponService,
}

MapBuilder.Build()
DataService.Start()
MonetizationService.Start(DataService)
PetService.Start(services, remotes)
WeaponService.Start(services)
WorldService.Start(services, remotes)
CombatService.Start(services, remotes)

remotes.BuyWeapon.OnServerInvoke = function(player, index)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Carregando seus dados..."
	end
	if type(index) ~= "number" or index % 1 ~= 0 or not Config.Weapons[index] then
		return false, "Arma inválida."
	end
	if index <= profile.Weapon then
		return false, "Você já tem essa arma."
	end
	local weapon = Config.Weapons[index]
	if profile.Coins < weapon.Price then
		return false, "Moedas insuficientes."
	end
	DataService.Increment(player, "Coins", -weapon.Price)
	DataService.Set(player, "Weapon", index)
	WeaponService.Give(player)
	return true, "Você comprou " .. weapon.Name .. "!"
end

remotes.Rebirth.OnServerInvoke = function(player)
	local profile = DataService.Get(player)
	if not profile then
		return false, "Carregando seus dados..."
	end
	local price = Config.GetRebirthPrice(profile.Rebirths)
	if profile.Coins < price then
		return false, "Você precisa de " .. Config.FormatNumber(price) .. " moedas."
	end
	-- Mantém mundos e pets; zera moedas e arma
	DataService.Set(player, "Coins", 0)
	DataService.Set(player, "Weapon", 1)
	DataService.Increment(player, "Rebirths", 1)
	WeaponService.Give(player)
	task.spawn(DataService.Save, player)
	return true, "Renasceu! Bônus de moedas aumentou."
end

local function onPlayerAdded(player)
	local profile = DataService.Load(player)
	if profile then
		MonetizationService.LoadPlayer(player)
		PetService.LoadPlayer(player)
		WeaponService.LoadPlayer(player)
		player:SetAttribute("Loaded", true)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end
