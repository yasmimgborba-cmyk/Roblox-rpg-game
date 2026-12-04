-- Monstros: nascem no mapa, levam dano e dão moedas a quem ajudou a derrotar.
-- O jogador clica em qualquer lugar; o servidor escolhe o monstro mais próximo e valida tudo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CombatService = {}

local DataService
local MonetizationService
local PetService
local enemiesFolder
local hitRemote
local lastAttack = {}
local damageBy = {} -- [model] = { [player] = dano }

-- ===================== Dano =====================

function CombatService.GetDamage(player)
	local profile = DataService.Get(player)
	if not profile then
		return 0
	end
	local weapon = Config.Weapons[profile.Weapon] or Config.Weapons[1]
	local damage = weapon.Damage + PetService.GetPetDamage(player)
	return math.floor(damage * MonetizationService.GetDamageMultiplier(player))
end

-- ===================== Placa de nome e vida =====================

local function updateBillboard(model)
	local body = model.PrimaryPart
	local gui = body and body:FindFirstChild("Info")
	if not gui then
		return
	end
	local health = model:GetAttribute("Health")
	local maxHealth = model:GetAttribute("MaxHealth")
	local ratio = math.clamp(health / maxHealth, 0, 1)
	gui.Bar.Fill.Size = UDim2.fromScale(ratio, 1)
	gui.Bar.Fill.BackgroundColor3 = Color3.fromRGB(235, 70, 70):Lerp(Color3.fromRGB(90, 220, 110), ratio)
	-- Números só aparecem depois do primeiro golpe
	gui.Bar.Label.Visible = health < maxHealth
	gui.Bar.Label.Text = Config.FormatNumber(health) .. " / " .. Config.FormatNumber(maxHealth)
end

local function createBillboard(body, data)
	local s = data.Size
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	-- Tamanho em studs: a placa diminui com a distância, como no mundo real
	local width = math.clamp(2.6 + s * 0.35, 3, 9)
	gui.Size = UDim2.fromScale(width, width * 0.26)
	gui.StudsOffset = Vector3.new(0, s * 0.6 + 1.2, 0)
	gui.MaxDistance = data.Boss and 160 or 55
	gui.LightInfluence = 0

	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.Size = UDim2.fromScale(1, 0.55)
	name.BackgroundTransparency = 1
	name.Text = (data.Boss and "BOSS · " or "") .. "Nv." .. data.Level .. "  " .. data.Name
	name.TextScaled = true
	name.Font = Enum.Font.GothamBold
	name.TextColor3 = data.Boss and Color3.fromRGB(255, 210, 80) or Color3.new(1, 1, 1)
	name.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Transparency = 0.2
	stroke.Parent = name

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.62)
	bar.Size = UDim2.fromScale(0.86, 0.3)
	bar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	bar.BackgroundTransparency = 0.25
	bar.BorderSizePixel = 0
	bar.Parent = gui
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(1, 0)
	barCorner.Parent = bar
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.fromRGB(0, 0, 0)
	barStroke.Transparency = 0.4
	barStroke.Parent = bar

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = bar
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Visible = false
	label.ZIndex = 2
	label.Parent = bar

	gui.Parent = body
end

-- ===================== Onde nascer =====================

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local BAD_GROUND = { [Enum.Material.Water] = true, [Enum.Material.CrackedLava] = true, [Enum.Material.Ice] = true }

-- Acha um lugar no chão, longe de água, lava, árvores e outros monstros
local function findSpawnPosition(data)
	local range = Config.GetEnemyRange(data)
	local fallback
	for _ = 1, 25 do
		local angle = math.random() * math.pi * 2
		local radius = range[1] + math.random() * (range[2] - range[1])
		local x, z = math.cos(angle) * radius, math.sin(angle) * radius
		local result = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainParams)
		local ground = result and result.Position or Vector3.new(x, 0, z)
		fallback = fallback or ground
		if result and not BAD_GROUND[result.Material] then
			local center = ground + Vector3.new(0, data.Size / 2, 0)
			if #workspace:GetPartBoundsInRadius(center, data.Size * 0.7, overlapParams) == 0 then
				return ground
			end
		end
	end
	return fallback
end

-- ===================== Visual dos monstros =====================

local function addPart(model, cf, size, color, material, shape)
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Esfera achatada (corpo de slime)
local function squash(part, x, y, z)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(x, y, z)
	mesh.Parent = part
end

local BALL = Enum.PartType.Ball
local NEON = Enum.Material.Neon
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local BONE = Color3.fromRGB(240, 230, 200)

local function pair(fn)
	fn(-1)
	fn(1)
end

-- Olhos fofos de slime: preto com brilho branco
local function cuteEyes(model, cf, s, y, z, spread)
	pair(function(side)
		local eye = cf * CFrame.new(side * spread * s, y * s, -z * s)
		local e = addPart(model, eye, Vector3.one * 0.2 * s, BLACK, nil, BALL)
		squash(e, 0.8, 1.15, 0.6)
		addPart(model, eye * CFrame.new(0.03 * s, 0.05 * s, -0.06 * s), Vector3.one * 0.07 * s, WHITE, NEON, BALL)
	end)
	-- bochechas
	pair(function(side)
		local cheek = addPart(model, cf * CFrame.new(side * 0.3 * s, (y - 0.12) * s, -(z - 0.06) * s), Vector3.one * 0.12 * s, Color3.fromRGB(255, 140, 160), nil, BALL)
		squash(cheek, 1, 0.5, 0.3)
	end)
end

local STYLES = {}

STYLES.slime = function(model, cf, s, body, data)
	body.Material = Enum.Material.Glass
	body.Transparency = 0.12
	body.Reflectance = 0.08
	squash(body, 1.05, 0.82, 1.05)
	local core = addPart(model, cf * CFrame.new(0, -0.08 * s, 0), Vector3.one * 0.55 * s, data.Color:Lerp(BLACK, 0.3), nil, BALL)
	squash(core, 1, 0.8, 1)
	-- brilho no topo
	local shine = addPart(model, cf * CFrame.new(-0.18 * s, 0.28 * s, -0.15 * s), Vector3.one * 0.16 * s, WHITE, NEON, BALL)
	shine.Transparency = 0.35
	squash(shine, 1.4, 0.6, 1)
	cuteEyes(model, cf, s, 0.08, 0.43, 0.16)
end

STYLES.mushroom = function(model, cf, s, body, data)
	-- corpo vira o caule; o chapéu fica em cima
	body.Color = Color3.fromRGB(245, 235, 215)
	squash(body, 0.75, 1, 0.75)
	local cap = addPart(model, cf * CFrame.new(0, 0.42 * s, 0), Vector3.one * 1.25 * s, data.Color, nil, BALL)
	squash(cap, 1, 0.55, 1)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local dot = addPart(model, cf * CFrame.new(math.cos(a) * 0.38 * s, 0.62 * s, math.sin(a) * 0.38 * s), Vector3.one * 0.16 * s, WHITE, nil, BALL)
		squash(dot, 1, 0.5, 1)
	end
	-- olhos bravos
	pair(function(side)
		addPart(model, cf * CFrame.new(side * 0.13 * s, 0.02 * s, -0.36 * s), Vector3.one * 0.13 * s, BLACK, nil, BALL)
		addPart(model, cf * CFrame.new(side * 0.13 * s, 0.13 * s, -0.36 * s) * CFrame.Angles(0, 0, side * 0.4), Vector3.new(0.18, 0.04, 0.04) * s, BLACK)
	end)
end

STYLES.crystal = function(model, cf, s, body, data)
	STYLES.slime(model, cf, s, body, data)
	-- cristais saindo das costas
	local spikes = { { 0, 0.42, 0.1, 0 }, { -0.22, 0.32, 0.18, -0.5 }, { 0.22, 0.32, 0.18, 0.5 }, { 0, 0.3, 0.32, 0 } }
	for _, sp in ipairs(spikes) do
		local c = addPart(model, cf * CFrame.new(sp[1] * s, sp[2] * s, sp[3] * s) * CFrame.Angles(0.3, 0, sp[4]), Vector3.new(0.14, 0.45, 0.14) * s, data.Color:Lerp(WHITE, 0.3), NEON)
		c.Transparency = 0.15
	end
	local light = Instance.new("PointLight")
	light.Color = data.Color
	light.Range = s * 2.5
	light.Brightness = 1.2
	light.Parent = body
end

STYLES.golem = function(model, cf, s, body, data)
	body.Material = Enum.Material.Basalt
	squash(body, 1, 0.9, 0.9)
	local glow = Color3.fromRGB(255, 120, 30)
	-- rachaduras de lava
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		addPart(model, cf * CFrame.new(math.cos(a) * 0.44 * s, (i % 3 - 1) * 0.15 * s, math.sin(a) * 0.4 * s) * CFrame.Angles(0, -a, 0.6), Vector3.new(0.05, 0.3, 0.05) * s, glow, NEON)
	end
	pair(function(side)
		addPart(model, cf * CFrame.new(side * 0.17 * s, 0.12 * s, -0.42 * s), Vector3.one * 0.12 * s, glow, NEON, BALL)
		-- braços de pedra
		local arm = addPart(model, cf * CFrame.new(side * 0.62 * s, -0.1 * s, -0.05 * s), Vector3.one * 0.38 * s, data.Color, Enum.Material.Basalt, BALL)
		squash(arm, 0.9, 1.2, 0.9)
	end)
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = s * 2
	light.Parent = body
end

STYLES.dragon = function(model, cf, s, body, data)
	local dark = data.Color:Lerp(BLACK, 0.35)
	local snout = addPart(model, cf * CFrame.new(0, -0.05 * s, -0.5 * s), Vector3.one * 0.45 * s, dark, nil, BALL)
	local fire = Instance.new("Fire")
	fire.Size = math.clamp(s * 0.4, 2, 8)
	fire.Heat = 4
	fire.Parent = snout
	pair(function(side)
		addPart(model, cf * CFrame.new(side * 0.07 * s, 0, -0.72 * s), Vector3.one * 0.06 * s, BLACK, nil, BALL)
		addPart(model, cf * CFrame.new(side * 0.2 * s, 0.18 * s, -0.42 * s), Vector3.one * 0.13 * s, Color3.fromRGB(255, 210, 0), NEON, BALL)
		addPart(model, cf * CFrame.new(side * 0.2 * s, 0.52 * s, 0.05 * s) * CFrame.Angles(0.5, 0, -side * 0.25), Vector3.new(0.1, 0.4, 0.1) * s, BONE)
		addPart(model, cf * CFrame.new(side * 0.75 * s, 0.3 * s, 0.15 * s) * CFrame.Angles(0, 0, side * 0.45), Vector3.new(0.9, 0.05, 0.55) * s, dark)
		addPart(model, cf * CFrame.new(side * 1.15 * s, 0.6 * s, 0.25 * s) * CFrame.Angles(0, 0, side * 0.9), Vector3.new(0.5, 0.05, 0.4) * s, dark)
	end)
	for _, z in ipairs({ -0.1, 0.1, 0.3 }) do
		local y = math.sqrt(0.25 - z * z) + 0.05
		addPart(model, cf * CFrame.new(0, y * s, z * s), Vector3.new(0.06, 0.18, 0.12) * s, BONE)
	end
	local tail = { { -0.3, 0.55, 0.3 }, { -0.33, 0.75, 0.22 }, { -0.3, 0.92, 0.15 } }
	for _, t in ipairs(tail) do
		addPart(model, cf * CFrame.new(0, t[1] * s, t[2] * s), Vector3.one * t[3] * s, data.Color, nil, BALL)
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 40)
	light.Range = math.clamp(s * 1.6, 10, 30)
	light.Parent = body
end

local function buildVisual(model, data, ground)
	local s = data.Size
	local center = ground + Vector3.new(0, s * 0.42, 0)
	local cf = CFrame.lookAt(center, Vector3.new(0, center.Y, 0)) * CFrame.Angles(0, math.rad(math.random(-40, 40)), 0)
	local body = addPart(model, cf, Vector3.one * s, data.Color, nil, BALL)
	body.Name = "Body"
	body.CanCollide = true
	model.PrimaryPart = body
	local style = STYLES[data.Style] or STYLES.slime
	style(model, cf, s, body, data)
	-- sombra suave no chão
	local shadow = addPart(model, CFrame.new(ground + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.1, s * 0.9, s * 0.9), BLACK, nil, Enum.PartType.Cylinder)
	shadow.Name = "Shadow"
	shadow.Transparency = 0.7
	shadow.CastShadow = false
	shadow.CanQuery = false
	return body
end

-- ===================== Nascer, apanhar, morrer =====================

local spawnEnemy

local function onDefeated(model)
	model:SetAttribute("Dead", true)
	local index = model:GetAttribute("EnemyIndex")
	local data = Config.Enemies[index]
	local contributions = damageBy[model] or {}
	damageBy[model] = nil

	-- Divide a recompensa pelo dano de cada um (quem mais ajudou ganha mais)
	local total = 0
	for _, dmg in pairs(contributions) do
		total = total + dmg
	end
	local position = model.PrimaryPart and model.PrimaryPart.Position
	for player, dmg in pairs(contributions) do
		if player.Parent and DataService.Get(player) and total > 0 then
			local share = dmg / total
			local reward = math.max(1, math.floor(data.Reward * share * MonetizationService.GetCoinMultiplier(player)))
			DataService.Increment(player, "Coins", reward)
			hitRemote:FireClient(player, "kill", position, reward, data.Size)
		end
	end

	model:Destroy()
	local delay = Config.RespawnTime * (data.Boss and 6 or 1)
	task.delay(delay, spawnEnemy, index)
end

local function applyDamage(player, model, damage)
	if not model.Parent or model:GetAttribute("Dead") or damage <= 0 then
		return
	end
	local health = math.max(model:GetAttribute("Health") - damage, 0)
	model:SetAttribute("Health", health)
	updateBillboard(model)

	damageBy[model] = damageBy[model] or {}
	damageBy[model][player] = (damageBy[model][player] or 0) + damage
	hitRemote:FireClient(player, "hit", model.PrimaryPart.Position, damage, model:GetAttribute("Size"))

	if health <= 0 then
		onDefeated(model)
	end
end

local function playSlash(character)
	local tool = character:FindFirstChildOfClass("Tool")
	if tool then
		-- O script Animate padrão do Roblox toca o golpe de espada com isso
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
		task.delay(0.5, function()
			anim:Destroy()
		end)
	end
end

local function findTarget(player, root, profile)
	local best, bestDistance = nil, math.huge
	for _, model in ipairs(enemiesFolder:GetChildren()) do
		local body = model.PrimaryPart
		if body and not model:GetAttribute("Dead") and (model:GetAttribute("World") or 1) <= profile.Worlds then
			local distance = (body.Position - root.Position).Magnitude - (model:GetAttribute("Size") or 0) / 2
			if distance <= Config.AttackRange and distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best
end

-- Ataque pedido pelo jogador (clique/toque) ou pelo Ataque Automático
function CombatService.Attack(player, fromAuto)
	local now = os.clock()
	if not fromAuto then
		if lastAttack[player] and now - lastAttack[player] < Config.AttackCooldown then
			return
		end
		lastAttack[player] = now
	end
	local profile = DataService.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not profile or not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local target = findTarget(player, root, profile)
	if not target then
		return
	end
	if not fromAuto then
		playSlash(character)
	end
	applyDamage(player, target, CombatService.GetDamage(player))
end

spawnEnemy = function(index)
	local data = Config.Enemies[index]
	local model = Instance.new("Model")
	model.Name = data.Name
	local body = buildVisual(model, data, findSpawnPosition(data))

	model:SetAttribute("EnemyIndex", index)
	model:SetAttribute("World", data.World)
	model:SetAttribute("Size", data.Size)
	model:SetAttribute("MaxHealth", data.MaxHealth)
	model:SetAttribute("Health", data.MaxHealth)
	createBillboard(body, data)
	updateBillboard(model)

	model.Parent = enemiesFolder
end

local function autoAttackLoop()
	while true do
		task.wait(Config.AutoAttackInterval)
		for _, player in ipairs(Players:GetPlayers()) do
			if MonetizationService.HasPass(player, "AutoAttack") then
				task.spawn(CombatService.Attack, player, true)
			end
		end
	end
end

function CombatService.Start(services, remotes)
	DataService = services.DataService
	MonetizationService = services.MonetizationService
	PetService = services.PetService
	hitRemote = remotes.Hit

	enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "Enemies"
	enemiesFolder.Parent = workspace
	local mapFolder = workspace:FindFirstChild("Map")
	overlapParams.FilterDescendantsInstances = mapFolder and { mapFolder, enemiesFolder } or { enemiesFolder }

	for index, data in ipairs(Config.Enemies) do
		for _ = 1, data.Count do
			spawnEnemy(index)
		end
	end

	remotes.Attack.OnServerEvent:Connect(function(player)
		CombatService.Attack(player, false)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastAttack[player] = nil
		for _, contributions in pairs(damageBy) do
			contributions[player] = nil
		end
	end)

	task.spawn(autoAttackLoop)
end

return CombatService
