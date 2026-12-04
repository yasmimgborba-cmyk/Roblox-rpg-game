-- Pets equipados flutuando atrás de cada jogador (só visual, roda no cliente).
-- Lê o atributo "EquippedPets" que o servidor publica.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local folder = Instance.new("Folder")
folder.Name = "LocalPets"
folder.Parent = workspace

local tracked = {} -- [player] = { models = {...}, key = string }

local function newPart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		p[key] = value
	end
	p.Parent = parent
	return p
end

-- Bichinho fofo: corpo redondo, olhos, orelhas; raros brilham
local function buildPet(eggIndex, rarity)
	local egg = Config.Eggs[eggIndex]
	local info = Config.Rarities[rarity]
	local model = Instance.new("Model")
	local size = 1.6 + rarity * 0.12
	local color = egg.Color:Lerp(info.Color, 0.45)
	local body = newPart({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.one * size, Color = color }, model)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 0.9, 1)
	mesh.Parent = body
	model.PrimaryPart = body
	local offsets = {}
	local function attach(part, offset)
		offsets[part] = offset
	end
	for _, side in ipairs({ -1, 1 }) do
		local eye = newPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 0.22, Color = Color3.new(0, 0, 0) }, model)
		attach(eye, CFrame.new(side * size * 0.18, size * 0.08, -size * 0.42))
		local shine = newPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * size * 0.08, Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon }, model)
		attach(shine, CFrame.new(side * size * 0.18 + size * 0.03, size * 0.12, -size * 0.5))
		local ear = newPart({ Size = Vector3.new(0.18, 0.5, 0.3) * size, Color = color:Lerp(Color3.new(0, 0, 0), 0.15) }, model)
		attach(ear, CFrame.new(side * size * 0.28, size * 0.5, 0) * CFrame.Angles(0, 0, -side * 0.35))
	end
	if rarity >= 4 then
		local light = Instance.new("PointLight")
		light.Color = info.Color
		light.Range = 6 + rarity
		light.Brightness = 1
		light.Parent = body
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(info.Color)
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new(0.2, 0)
		sparkle.Lifetime = NumberRange.new(0.6)
		sparkle.Rate = rarity * 2
		sparkle.Speed = NumberRange.new(1)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Parent = body
	end
	model.Parent = folder
	return { model = model, body = body, offsets = offsets, size = size }
end

local function clear(player)
	local entry = tracked[player]
	if entry then
		for _, pet in ipairs(entry.pets) do
			pet.model:Destroy()
		end
	end
	tracked[player] = nil
end

local function rebuild(player)
	clear(player)
	local raw = player:GetAttribute("EquippedPets")
	if type(raw) ~= "string" then
		return
	end
	local ok, list = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(list) ~= "table" then
		return
	end
	local entry = { pets = {} }
	for _, info in ipairs(list) do
		if Config.Eggs[info.e] and Config.Rarities[info.r] then
			table.insert(entry.pets, buildPet(info.e, info.r))
		end
	end
	tracked[player] = entry
end

local function watch(player)
	player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player)
	end)
	rebuild(player)
end

Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(watch, player)
end
Players.PlayerRemoving:Connect(clear)

-- Posições em leque atrás do jogador
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for player, entry in pairs(tracked) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local count = #entry.pets
		for index, pet in ipairs(entry.pets) do
			if root then
				local spread = (index - (count + 1) / 2) * 3
				local bob = math.sin(t * 3 + index) * 0.4
				local target = root.CFrame * CFrame.new(spread, 0.5 + bob, 4 + math.abs(spread) * 0.3)
				local current = pet.body.CFrame
				local goal = CFrame.lookAt(target.Position, target.Position + root.CFrame.LookVector)
				local cf = current:Lerp(goal, math.clamp(dt * 8, 0, 1))
				if (current.Position - goal.Position).Magnitude > 60 then
					cf = goal
				end
				pet.body.CFrame = cf
				for part, offset in pairs(pet.offsets) do
					part.CFrame = cf * offset
				end
			end
		end
	end
end)
