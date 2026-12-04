-- Gamepasses, pacotes de moedas, boosts e regras de itens aleatórios pagos
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MonetizationService = {}

local DataService
local owned = {}

local function grantPass(player, key)
	owned[player] = owned[player] or {}
	owned[player][key] = true
	player:SetAttribute("Pass_" .. key, true)
end

function MonetizationService.HasPass(player, key)
	return owned[player] ~= nil and owned[player][key] == true
end

-- Boost por tempo ("Coins" ou "Luck")
function MonetizationService.HasBoost(player, kind)
	local profile = DataService.Get(player)
	return profile ~= nil and (profile["Boost" .. kind] or 0) > os.time()
end

function MonetizationService.IsLucky(player)
	return MonetizationService.HasPass(player, "Luck") or MonetizationService.HasBoost(player, "Luck")
end

-- Bônus de moedas e de dano de cada jogador
function MonetizationService.GetCoinMultiplier(player)
	local profile = DataService.Get(player)
	if not profile then
		return 1
	end
	return Config.GetCoinMultiplier(profile.Rebirths, {
		DoubleCoins = MonetizationService.HasPass(player, "DoubleCoins"),
		CoinBoost = MonetizationService.HasBoost(player, "Coins"),
		VIP = MonetizationService.HasPass(player, "VIP"),
		Premium = player.HasRobloxSubscription == true,
	})
end

function MonetizationService.GetDamageMultiplier(player)
	if MonetizationService.HasPass(player, "VIP") then
		return Config.VipBonus
	end
	return 1
end

function MonetizationService.GetPetSlots(player)
	if MonetizationService.HasPass(player, "PetSlots") then
		return Config.PetSlots + 2
	end
	return Config.PetSlots
end

local function checkPolicy(player)
	-- Onde a lei restringe itens aleatórios pagos, escondemos o que ligaria Robux aos ovos.
	-- Assim os ovos ficam só com moedas ganhas jogando.
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	local restricted = true -- na dúvida, restringe
	if ok and info then
		restricted = info.ArePaidRandomItemsRestricted == true
	end
	player:SetAttribute("RandomRestricted", restricted)
end

function MonetizationService.LoadPlayer(player)
	owned[player] = owned[player] or {}
	task.spawn(checkPolicy, player)
	for key, pass in pairs(Config.GamePasses) do
		if pass.Id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and has then
				grantPass(player, key)
			end
		end
	end
end

local function findProduct(productId)
	for _, product in ipairs(Config.DevProducts) do
		if product.Id == productId then
			return product
		end
	end
	return nil
end

local function grantProduct(player, profile, product)
	if product.Kind == "boost" then
		local key = "Boost" .. product.Boost
		local now = os.time()
		DataService.Set(player, key, math.max(profile[key] or 0, now) + product.Seconds)
	else
		DataService.Increment(player, "Coins", Config.GetProductCoins(product, profile.Rebirths))
	end
end

local function processReceipt(receiptInfo)
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService.Get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Já entregue antes? Não entrega de novo.
	if table.find(profile.Receipts, receiptInfo.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local product = findProduct(receiptInfo.ProductId)
	if not product then
		warn("[Monetization] Produto desconhecido: " .. tostring(receiptInfo.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	grantProduct(player, profile, product)
	table.insert(profile.Receipts, receiptInfo.PurchaseId)
	while #profile.Receipts > 50 do
		table.remove(profile.Receipts, 1)
	end

	if DataService.Save(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService.Start(dataService)
	DataService = dataService

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for key, pass in pairs(Config.GamePasses) do
			if pass.Id == passId then
				grantPass(player, key)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = processReceipt

	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
end

return MonetizationService
