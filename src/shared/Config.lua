-- SLIME HUNTER: configurações do jogo.
-- Edite aqui preços, armas, mundos, monstros, ovos e IDs de Robux.
local Config = {}

Config.GameName = "Slime Hunter"
Config.DataStoreName = "SlimeHunter_v1"

-- ===== ARMAS =====
-- Compre a próxima para causar mais dano
Config.Weapons = {
	{ Name = "Espada de Madeira", Price = 0, Damage = 5, Color = Color3.fromRGB(150, 105, 60), Material = Enum.Material.Wood },
	{ Name = "Espada de Pedra", Price = 100, Damage = 15, Color = Color3.fromRGB(130, 130, 135), Material = Enum.Material.Slate },
	{ Name = "Espada de Ferro", Price = 500, Damage = 35, Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal },
	{ Name = "Espada de Ouro", Price = 2000, Damage = 80, Color = Color3.fromRGB(255, 200, 50), Material = Enum.Material.Metal },
	{ Name = "Espada de Cristal", Price = 10000, Damage = 180, Color = Color3.fromRGB(110, 220, 255), Material = Enum.Material.Glass },
	{ Name = "Espada do Dragão", Price = 50000, Damage = 450, Color = Color3.fromRGB(220, 50, 40), Material = Enum.Material.Metal },
	{ Name = "Lâmina de Gelo", Price = 150000, Damage = 1100, Color = Color3.fromRGB(180, 235, 255), Material = Enum.Material.Ice },
	{ Name = "Lâmina de Magma", Price = 600000, Damage = 2800, Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon },
	{ Name = "Lâmina Mítica", Price = 2500000, Damage = 7000, Color = Color3.fromRGB(190, 110, 255), Material = Enum.Material.Neon },
	{ Name = "Espada Cósmica", Price = 10000000, Damage = 18000, Color = Color3.fromRGB(255, 255, 255), Material = Enum.Material.ForceField },
}

-- ===== MUNDOS =====
-- Anéis em volta da vila. Inner/Outer = distância do centro.
-- Theme = visual do mapa (MapBuilder). Price = moedas para desbloquear.
Config.PlazaRadius = 16
Config.PlazaName = "Vila Inicial"

Config.Worlds = {
	{ Name = "Green Meadows", Theme = "meadow", Price = 0, Inner = 16, Outer = 90, Color = Color3.fromRGB(110, 210, 90) },
	{ Name = "Crystal Forest", Theme = "crystal", Price = 5000, Inner = 90, Outer = 155, Color = Color3.fromRGB(110, 220, 255) },
	{ Name = "Frozen Kingdom", Theme = "frozen", Price = 25000, Inner = 155, Outer = 220, Color = Color3.fromRGB(200, 235, 255) },
	{ Name = "Lava Lands", Theme = "lava", Price = 100000, Inner = 220, Outer = 285, Color = Color3.fromRGB(255, 110, 40) },
	{ Name = "Dragon Realm", Theme = "dragon", Price = 500000, Inner = 285, Outer = 350, Color = Color3.fromRGB(190, 110, 255) },
}

-- ===== MONSTROS =====
-- World = em qual mundo vive. Distance = faixa dentro do mundo (opcional).
-- Style = visual (slime, mushroom, crystal, golem, dragon). Boss = maior, renasce devagar.
-- A recompensa é dividida entre quem ajudou, pelo dano de cada um.
Config.Enemies = {
	{ Name = "Green Slime", World = 1, Level = 1, Style = "slime", MaxHealth = 20, Reward = 5, Size = 3, Count = 10, Distance = { 24, 50 }, Color = Color3.fromRGB(90, 215, 90) },
	{ Name = "Blue Slime", World = 1, Level = 3, Style = "slime", MaxHealth = 100, Reward = 25, Size = 3.6, Count = 8, Distance = { 48, 70 }, Color = Color3.fromRGB(70, 150, 255) },
	{ Name = "Cogumelo Bravo", World = 1, Level = 5, Style = "mushroom", MaxHealth = 350, Reward = 70, Size = 4.5, Count = 6, Distance = { 66, 86 }, Color = Color3.fromRGB(220, 60, 60) },

	{ Name = "Magic Slime", World = 2, Level = 8, Style = "slime", MaxHealth = 1500, Reward = 250, Size = 4.5, Count = 8, Color = Color3.fromRGB(170, 90, 240) },
	{ Name = "Crystal Slime", World = 2, Level = 12, Style = "crystal", MaxHealth = 4000, Reward = 600, Size = 5, Count = 6, Color = Color3.fromRGB(110, 220, 255) },

	{ Name = "Ice Slime", World = 3, Level = 16, Style = "slime", MaxHealth = 12000, Reward = 1500, Size = 5, Count = 7, Color = Color3.fromRGB(170, 225, 255) },
	{ Name = "Snow King", World = 3, Level = 20, Style = "crystal", MaxHealth = 30000, Reward = 3500, Size = 6.5, Count = 4, Color = Color3.fromRGB(240, 248, 255) },

	{ Name = "Lava Slime", World = 4, Level = 25, Style = "slime", MaxHealth = 50000, Reward = 6000, Size = 6, Count = 6, Color = Color3.fromRGB(255, 90, 30) },
	{ Name = "Golem de Magma", World = 4, Level = 30, Style = "golem", MaxHealth = 120000, Reward = 13000, Size = 8, Count = 4, Color = Color3.fromRGB(80, 55, 50) },

	{ Name = "Dragon Slime", World = 5, Level = 35, Style = "dragon", MaxHealth = 300000, Reward = 30000, Size = 8, Count = 4, Color = Color3.fromRGB(150, 60, 220) },
	{ Name = "Dragão Ancião", World = 5, Level = 50, Style = "dragon", Boss = true, MaxHealth = 2000000, Reward = 250000, Size = 16, Count = 1, Distance = { 310, 330 }, Color = Color3.fromRGB(200, 30, 50) },
}

-- ===== COMBATE =====
Config.RespawnTime = 5 -- segundos (bosses: x6)
Config.AttackRange = 16 -- distância até o monstro mais próximo (além do tamanho dele)
Config.AttackCooldown = 0.2 -- 5 ataques por segundo no máximo
Config.AutoAttackInterval = 0.5

-- ===== PETS E OVOS =====
Config.Rarities = {
	{ Name = "Comum", Chance = 50, Color = Color3.fromRGB(200, 200, 200) },
	{ Name = "Incomum", Chance = 30, Color = Color3.fromRGB(90, 210, 90) },
	{ Name = "Raro", Chance = 13, Color = Color3.fromRGB(70, 150, 255) },
	{ Name = "Épico", Chance = 5, Color = Color3.fromRGB(170, 90, 240) },
	{ Name = "Lendário", Chance = 1.8, Color = Color3.fromRGB(255, 190, 40) },
	{ Name = "Mítico", Chance = 0.2, Color = Color3.fromRGB(255, 70, 140) },
}
-- Dano que cada pet acrescenta = RarityPower[raridade] * Multiplier do ovo
Config.RarityPower = { 2, 4, 8, 15, 35, 80 }
Config.PetSlots = 3 -- +2 com o gamepass
Config.MaxPets = 60 -- tamanho da mochila

Config.Eggs = {
	{ Name = "Ovo do Prado", World = 1, Price = 250, Multiplier = 1, Color = Color3.fromRGB(150, 230, 120),
		Pets = { "Slimey", "Coelhinho", "Sapinho", "Raposa Mística", "Dragãozinho", "Unicórnio" } },
	{ Name = "Ovo de Cristal", World = 2, Price = 3000, Multiplier = 8, Color = Color3.fromRGB(130, 220, 255),
		Pets = { "Cristalino", "Morceguinho", "Coruja Azul", "Lobo de Cristal", "Fênix de Gelo", "Golem Prisma" } },
	{ Name = "Ovo de Gelo", World = 3, Price = 20000, Multiplier = 40, Color = Color3.fromRGB(220, 240, 255),
		Pets = { "Pinguim", "Foca", "Raposa Ártica", "Lobo Glacial", "Urso Polar Real", "Yeti" } },
	{ Name = "Ovo de Lava", World = 4, Price = 120000, Multiplier = 180, Color = Color3.fromRGB(255, 120, 40),
		Pets = { "Brasinha", "Salamandra", "Cão Infernal", "Fênix", "Titã de Magma", "Coração do Vulcão" } },
	{ Name = "Ovo do Dragão", World = 5, Price = 600000, Multiplier = 800, Color = Color3.fromRGB(190, 110, 255),
		Pets = { "Filhote Dracônico", "Wyvern", "Dragão Azul", "Dragão Sombrio", "Dragão Dourado", "Dragão Cósmico" } },
}

-- ===== RENASCIMENTO =====
-- Zera moedas e arma (mantém mundos e pets) e dá bônus permanente de moedas
Config.Rebirth = {
	BasePrice = 500000,
	PriceMultiplier = 3,
	CoinBonus = 0.5, -- +50% de moedas por renascimento
}

-- ===== MONETIZAÇÃO (Robux) =====
-- Crie os itens no Creator Dashboard e cole os IDs aqui (0 = desativado).
-- Price é só o valor mostrado antes de carregar: a loja busca o preço real no Roblox.
-- RandomItems = mexe com sorte de ovos: fica escondido onde a lei restringe itens aleatórios pagos.
Config.GamePasses = {
	VIP = { Id = 0, Name = "VIP", Description = "+25% de dano e moedas, nome dourado", Price = 249, Order = 1 },
	PetSlots = { Id = 0, Name = "+2 Pets Equipados", Description = "Equipe 5 pets ao mesmo tempo", Price = 199, Order = 2 },
	AutoAttack = { Id = 0, Name = "Ataque Automático", Description = "Ataca o monstro mais próximo sozinho", Price = 199, Order = 3 },
	DoubleCoins = { Id = 0, Name = "2x Moedas", Description = "Ganhe o dobro de moedas para sempre", Price = 149, Order = 4 },
	Luck = { Id = 0, Name = "2x Sorte", Description = "Dobra a chance de pets Raros ou melhores", Price = 149, Order = 5, RandomItems = true },
}

-- Developer Products (podem ser comprados várias vezes)
-- Kind = "coins" (moedas que crescem com o renascimento) ou "boost" (por um tempo)
Config.DevProducts = {
	{ Id = 0, Kind = "coins", Name = "Saco de Moedas", Coins = 1000, Price = 25, RandomItems = true },
	{ Id = 0, Kind = "coins", Name = "Baú de Moedas", Coins = 8000, Price = 99, RandomItems = true },
	{ Id = 0, Kind = "coins", Name = "Tesouro do Rei", Coins = 60000, Price = 399, RandomItems = true },
	{ Id = 0, Kind = "boost", Boost = "Coins", Name = "Boost 2x Moedas (15 min)", Seconds = 900, Price = 49, RandomItems = true },
	{ Id = 0, Kind = "boost", Boost = "Luck", Name = "Boost 2x Sorte (15 min)", Seconds = 900, Price = 49, RandomItems = true },
}

Config.VipBonus = 1.25
Config.PremiumCoinBonus = 1.1 -- +10% para assinantes Roblox Premium/Plus

-- ===== FUNÇÕES =====

function Config.GetZoneStart(world)
	return Config.Worlds[world].Inner
end

function Config.GetZoneEnd(world)
	return Config.Worlds[world].Outer
end

-- Em qual mundo está quem está a essa distância do centro (0 = vila)
function Config.GetZoneAt(distance)
	local zone = 0
	for index, world in ipairs(Config.Worlds) do
		if distance >= world.Inner then
			zone = index
		end
	end
	return zone
end

-- Faixa onde um monstro nasce
function Config.GetEnemyRange(enemy)
	if enemy.Distance then
		return enemy.Distance
	end
	local world = Config.Worlds[enemy.World]
	return { world.Inner + 8, world.Outer - 8 }
end

function Config.GetRebirthPrice(rebirths)
	return math.floor(Config.Rebirth.BasePrice * (Config.Rebirth.PriceMultiplier ^ rebirths))
end

function Config.GetCoinMultiplier(rebirths, flags)
	local mult = 1 + rebirths * Config.Rebirth.CoinBonus
	if flags.DoubleCoins then
		mult = mult * 2
	end
	if flags.CoinBoost then
		mult = mult * 2
	end
	if flags.VIP then
		mult = mult * Config.VipBonus
	end
	if flags.Premium then
		mult = mult * Config.PremiumCoinBonus
	end
	return mult
end

function Config.GetProductCoins(product, rebirths)
	return math.floor((product.Coins or 0) * (1 + rebirths))
end

function Config.GetPetPower(eggIndex, rarity)
	local egg = Config.Eggs[eggIndex]
	return math.floor(Config.RarityPower[rarity] * egg.Multiplier)
end

function Config.GetPetName(eggIndex, rarity)
	return Config.Eggs[eggIndex].Pets[rarity]
end

-- Chances (em %) de cada raridade. Com sorte, Raro ou melhor tem peso dobrado.
function Config.GetEggChances(lucky)
	local weights = {}
	local total = 0
	for index, rarity in ipairs(Config.Rarities) do
		local weight = rarity.Chance
		if lucky and index >= 3 then
			weight = weight * 2
		end
		weights[index] = weight
		total = total + weight
	end
	for index, weight in ipairs(weights) do
		weights[index] = weight / total * 100
	end
	return weights
end

function Config.FormatNumber(n)
	n = math.floor(n)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi" }
	local i = 1
	local value = n
	while math.abs(value) >= 1000 and i < #suffixes do
		value = value / 1000
		i = i + 1
	end
	if i == 1 then
		return tostring(n)
	end
	local text = string.format("%.1f", value):gsub("%.0$", "")
	return text .. suffixes[i]
end

function Config.FormatChance(percent)
	if percent >= 10 then
		return string.format("%.0f%%", percent)
	elseif percent >= 1 then
		return string.format("%.1f%%", percent)
	end
	return string.format("%.2f%%", percent)
end

return Config
