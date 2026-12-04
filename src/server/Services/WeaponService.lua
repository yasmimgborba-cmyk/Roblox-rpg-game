-- Espada na mão: monta a ferramenta da arma atual com peças e entrega ao jogador.
-- Também coloca a placa VIP em quem tem o gamepass.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WeaponService = {}

local DataService
local MonetizationService

local function weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makePart(name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function buildSword(weapon)
	local tool = Instance.new("Tool")
	tool.Name = weapon.Name
	tool.CanBeDropped = false
	tool.ToolTip = weapon.Name .. " · " .. Config.FormatNumber(weapon.Damage) .. " de dano"
	-- Mesma pegada da espada clássica do Roblox: lâmina para a frente
	tool.Grip = CFrame.new(0, 0, -1.7, 0, 0, 1, 1, 0, 0, 0, 1, 0)

	local origin = CFrame.new(0, 50, 0)
	local handle = makePart("Handle", Vector3.new(0.25, 0.8, 4.4), origin, weapon.Color, weapon.Material)
	handle.Parent = tool
	if weapon.Material == Enum.Material.Neon or weapon.Material == Enum.Material.ForceField then
		local light = Instance.new("PointLight")
		light.Color = weapon.Color
		light.Range = 8
		light.Brightness = 1.5
		light.Parent = handle
	end

	local dark = Color3.fromRGB(70, 45, 30)
	local gold = Color3.fromRGB(230, 180, 60)
	local grip = makePart("Grip", Vector3.new(0.35, 0.35, 1.1), origin * CFrame.new(0, 0, -1.75), dark, Enum.Material.Wood)
	local guard = makePart("Guard", Vector3.new(0.4, 1.6, 0.3), origin * CFrame.new(0, 0, -1.15), gold, Enum.Material.Metal)
	local pommel = makePart("Pommel", Vector3.new(0.45, 0.45, 0.45), origin * CFrame.new(0, 0, -2.35), gold, Enum.Material.Metal)
	pommel.Shape = Enum.PartType.Ball
	for _, piece in ipairs({ grip, guard, pommel }) do
		piece.Parent = tool
		weld(handle, piece)
	end
	return tool
end

-- Troca a espada do jogador pela arma atual e equipa
function WeaponService.Give(player)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local weapon = Config.Weapons[profile.Weapon] or Config.Weapons[1]
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	for _, container in ipairs({ backpack, character }) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") and item:GetAttribute("SlimeHunterWeapon") then
					item:Destroy()
				end
			end
		end
	end
	local tool = buildSword(weapon)
	tool:SetAttribute("SlimeHunterWeapon", true)
	tool.Parent = backpack
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid:EquipTool(tool)
	end
end

local function addVipTag(player, character)
	if not MonetizationService.HasPass(player, "VIP") then
		return
	end
	local head = character:WaitForChild("Head", 10)
	if not head or head:FindFirstChild("VipTag") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "VipTag"
	gui.Size = UDim2.fromScale(3, 0.8)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "👑 VIP"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 205, 60)
	label.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Parent = label
	gui.Parent = head
end

local function onCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	task.wait(0.2)
	WeaponService.Give(player)
	task.spawn(addVipTag, player, character)
end

function WeaponService.LoadPlayer(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
	player:GetAttributeChangedSignal("Pass_VIP"):Connect(function()
		if player.Character then
			task.spawn(addVipTag, player, player.Character)
		end
	end)
end

function WeaponService.Start(services)
	DataService = services.DataService
	MonetizationService = services.MonetizationService
end

return WeaponService
