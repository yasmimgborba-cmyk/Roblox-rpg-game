-- Clima por mundo, aviso "entrando em...", barreiras abertas para mundos desbloqueados
-- e cadeado com preço nos portões trancados.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local atmosphere = Lighting:WaitForChild("Atmosphere", 15)
local colorFx = Lighting:WaitForChild("ZoneColor", 15)

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- Clima de cada tema de mundo
local PRESETS = {
	village = { Density = 0.28, Color = rgb(205, 215, 230), Decay = rgb(106, 112, 125), Tint = rgb(255, 255, 255) },
	meadow = { Density = 0.28, Color = rgb(205, 225, 235), Decay = rgb(110, 130, 150), Tint = rgb(255, 255, 250) },
	crystal = { Density = 0.38, Color = rgb(170, 215, 225), Decay = rgb(60, 100, 120), Tint = rgb(235, 250, 255) },
	frozen = { Density = 0.42, Color = rgb(225, 235, 250), Decay = rgb(150, 170, 200), Tint = rgb(240, 248, 255) },
	lava = { Density = 0.48, Color = rgb(200, 110, 80), Decay = rgb(110, 35, 20), Tint = rgb(255, 215, 200) },
	dragon = { Density = 0.45, Color = rgb(160, 130, 200), Decay = rgb(60, 40, 90), Tint = rgb(235, 220, 255) },
}

-- ===== Aviso na tela =====
local gui = Instance.new("ScreenGui")
gui.Name = "ZoneBanner"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0.16, 0)
banner.Size = UDim2.fromOffset(560, 60)
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.FredokaOne
banner.TextScaled = true
banner.TextColor3 = Color3.new(1, 1, 1)
banner.TextTransparency = 1
banner.Parent = gui
local bannerStroke = Instance.new("UIStroke")
bannerStroke.Thickness = 3
bannerStroke.Transparency = 1
bannerStroke.Parent = banner

local function showBanner(text, color)
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	bannerStroke.Transparency = 0.2
	task.delay(2.5, function()
		if banner.Text == text then
			TweenService:Create(banner, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
			TweenService:Create(bannerStroke, TweenInfo.new(0.8), { Transparency = 1 }):Play()
		end
	end)
end

local function applyZone(zone)
	local world = Config.Worlds[zone]
	local preset = PRESETS[world and world.Theme or "village"] or PRESETS.village
	local info = TweenInfo.new(2, Enum.EasingStyle.Sine)
	if atmosphere then
		TweenService:Create(atmosphere, info, { Density = preset.Density, Color = preset.Color, Decay = preset.Decay }):Play()
	end
	if colorFx then
		TweenService:Create(colorFx, info, { TintColor = preset.Tint }):Play()
	end
	if world then
		showBanner(world.Name, world.Color)
	else
		showBanner(Config.PlazaName, Color3.fromRGB(255, 230, 160))
	end
end

-- ===== Barreiras e portões =====
-- Feito para funcionar com streaming: peças distantes chegam depois e são tratadas quando aparecem.
local map = workspace:WaitForChild("Map", 60)
local playerGui = player:WaitForChild("PlayerGui")
local lockBoards = {}

local function unlockedWorlds()
	return player:GetAttribute("Worlds") or 1
end

local function applyWall(wall)
	local ring = wall.Parent
	local world = ring and ring:GetAttribute("World")
	if not world or not wall:IsA("BasePart") then
		return
	end
	local open = world <= unlockedWorlds()
	-- só neste cliente: o personagem é controlado aqui, então ele passa
	wall.CanCollide = not open
	wall.Transparency = open and 1 or 0.3
end

local function addLockBoard(gate)
	local world = gate:GetAttribute("World")
	if not world or world <= 1 or lockBoards[world] then
		return
	end
	local anchor = gate:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return
	end
	local board = Instance.new("BillboardGui")
	board.Name = "GateLock_" .. world
	board.Size = UDim2.fromScale(7, 1.6)
	board.StudsOffset = Vector3.new(0, 4, 0)
	board.MaxDistance = 90
	board.LightInfluence = 0
	pcall(function()
		board.ResetOnSpawn = false -- não some quando o jogador renasce
	end)
	board.Adornee = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 215, 80)
	text.Text = "🔒 " .. Config.FormatNumber(Config.Worlds[world].Price) .. " moedas"
	text.Parent = board
	local s = Instance.new("UIStroke")
	s.Thickness = 2
	s.Parent = text
	board.Enabled = world > unlockedWorlds()
	board.Parent = playerGui
	lockBoards[world] = board
end

local function updateAll()
	if not map then
		return
	end
	local barriers = map:FindFirstChild("Barriers")
	if barriers then
		for _, wall in ipairs(barriers:GetDescendants()) do
			applyWall(wall)
		end
	end
	for world, board in pairs(lockBoards) do
		board.Enabled = world > unlockedWorlds()
	end
end

if map then
	for _, child in ipairs(map:GetChildren()) do
		if child.Name == "Gate" then
			addLockBoard(child)
		end
	end
	map.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			local parent = descendant.Parent
			if parent and parent.Name == "Gate" then
				addLockBoard(parent)
			elseif parent and parent.Parent and parent.Parent.Name == "Barriers" then
				applyWall(descendant)
			end
		end
	end)
end
updateAll()
player:GetAttributeChangedSignal("Worlds"):Connect(updateAll)

-- ===== Detecta troca de zona =====
local currentZone = nil
while true do
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
		local zone = Config.GetZoneAt(flat.Magnitude)
		if zone ~= currentZone then
			currentZone = zone
			applyZone(zone)
		end
	end
	task.wait(0.5)
end
