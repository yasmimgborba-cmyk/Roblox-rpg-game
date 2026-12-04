-- SLIME HUNTER: interface do jogador
-- HUD, ataque (clique/toque/segurar), armas, pets, mundos, loja VIP, renascer,
-- números de dano, moedas voando e a abertura de ovos.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local HttpService = game:GetService("HttpService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local fmt = Config.FormatNumber

-- ===================== Estilo =====================
local C = {
	Panel = Color3.fromRGB(24, 27, 40),
	Card = Color3.fromRGB(36, 40, 58),
	Line = Color3.fromRGB(70, 76, 105),
	Text = Color3.fromRGB(245, 247, 255),
	Muted = Color3.fromRGB(165, 172, 200),
	Green = Color3.fromRGB(70, 200, 110),
	Blue = Color3.fromRGB(70, 140, 240),
	Gold = Color3.fromRGB(255, 196, 60),
	Purple = Color3.fromRGB(150, 95, 235),
	Red = Color3.fromRGB(230, 75, 85),
	Gray = Color3.fromRGB(85, 90, 115),
}
local TITLE_FONT = Enum.Font.FredokaOne
local BODY_FONT = Enum.Font.GothamBold

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in pairs(props) do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(object, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, object)
end

local function stroke(object, color, thickness, transparency)
	return make("UIStroke", {
		Color = color or Color3.new(0, 0, 0),
		Thickness = thickness or 2,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
end

local function textStroke(label, thickness)
	make("UIStroke", { Thickness = thickness or 1.5, Transparency = 0.25 }, label)
end

local function pad(object, px)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, px), PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, px), PaddingBottom = UDim.new(0, px),
	}, object)
end

local function label(text, props, parent)
	local base = {
		Text = text, BackgroundTransparency = 1, TextColor3 = C.Text,
		Font = BODY_FONT, TextScaled = true,
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return make("TextLabel", base, parent)
end

local function button(text, color, props, parent)
	local base = {
		Text = text, BackgroundColor3 = color, TextColor3 = C.Text,
		Font = TITLE_FONT, TextScaled = true, AutoButtonColor = true,
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	local btn = make("TextButton", base, parent)
	round(btn, 10)
	stroke(btn, color:Lerp(Color3.new(0, 0, 0), 0.45), 2)
	make("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
		Rotation = 90,
	}, btn)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5),
	}, btn)
	textStroke(btn, 1.2)
	return btn
end

local function pop(object)
	local scale = object:FindFirstChildOfClass("UIScale") or make("UIScale", {}, object)
	scale.Scale = 0.92
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local gui = make("ScreenGui", {
	Name = "SlimeHunterUI", ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
}, player:WaitForChild("PlayerGui"))

-- Escala tudo conforme a tela (celular fica menor)
local uiScale = make("UIScale", {}, gui)
local function updateScale()
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	uiScale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.6, 1.15)
end
updateScale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

-- ===================== HUD: moedas e dano =====================
local hud = make("Frame", {
	Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(260, 0),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
}, gui)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hud)

local function pill(icon, color, order)
	local frame = make("Frame", {
		Size = UDim2.fromOffset(220, 40), BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.1, LayoutOrder = order,
	}, hud)
	round(frame, 20)
	stroke(frame, color, 2, 0.2)
	local iconLabel = label(icon, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(4, 3), Font = TITLE_FONT }, frame)
	local value = label("0", {
		Position = UDim2.fromOffset(42, 4), Size = UDim2.new(1, -52, 1, -8),
		TextXAlignment = Enum.TextXAlignment.Left, Font = TITLE_FONT, TextColor3 = color,
	}, frame)
	textStroke(value, 1.5)
	return value, frame, iconLabel
end

local coinsValue, coinsPill = pill("🪙", C.Gold, 1)
local damageValue = pill("⚔️", Color3.fromRGB(255, 120, 110), 2)
local rebirthValue, rebirthPill = pill("♻️", C.Purple, 3)
rebirthPill.Size = UDim2.fromOffset(180, 32)
local boostLabel = label("", {
	Size = UDim2.fromOffset(240, 22), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = C.Green, LayoutOrder = 4, Visible = false,
}, hud)
textStroke(boostLabel)

-- ===================== Avisos =====================
local toast = label("", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70),
	Size = UDim2.fromOffset(520, 36), TextTransparency = 1, Font = TITLE_FONT, ZIndex = 20,
}, gui)
local toastStroke = make("UIStroke", { Thickness = 2, Transparency = 1 }, toast)
local toastToken = 0
local function showToast(text, color)
	toastToken = toastToken + 1
	local myToken = toastToken
	toast.Text = text
	toast.TextColor3 = color or C.Text
	toast.TextTransparency = 0
	toastStroke.Transparency = 0.2
	pop(toast)
	task.delay(2.4, function()
		if myToken == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			TweenService:Create(toastStroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		end
	end)
end
Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text)
	showToast(text, C.Gold)
end)

-- ===================== Painéis =====================
local panels = {}
local function createPanel(title, color, height)
	local panel = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48),
		Size = UDim2.fromOffset(560, height or 430), BackgroundColor3 = C.Panel,
		Visible = false, ZIndex = 5,
	}, gui)
	round(panel, 16)
	stroke(panel, color, 3)
	local header = make("Frame", { Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = color, ZIndex = 5 }, panel)
	round(header, 16)
	make("Frame", { Position = UDim2.new(0, 0, 1, -16), Size = UDim2.new(1, 0, 0, 16), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 5 }, header)
	local titleLabel = label(title, {
		Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -80, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left, Font = TITLE_FONT, ZIndex = 6,
	}, header)
	textStroke(titleLabel, 2)
	local close = button("X", C.Red, { Position = UDim2.new(1, -48, 0, 8), Size = UDim2.fromOffset(38, 36), ZIndex = 6 }, header)
	close.MouseButton1Click:Connect(function()
		panel.Visible = false
	end)
	local body = make("Frame", {
		Position = UDim2.fromOffset(14, 62), Size = UDim2.new(1, -28, 1, -76),
		BackgroundTransparency = 1, ZIndex = 5,
	}, panel)
	table.insert(panels, panel)
	return panel, body, titleLabel
end

local function scrollList(parent, size, position)
	local list = make("ScrollingFrame", {
		Position = position or UDim2.new(), Size = size or UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
	}, parent)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	make("UIPadding", { PaddingRight = UDim.new(0, 8) }, list)
	return list
end

local function togglePanel(panel)
	local show = not panel.Visible
	for _, other in ipairs(panels) do
		other.Visible = false
	end
	panel.Visible = show
	if show then
		pop(panel)
	end
end

local function createRow(list, order, title, subtitle, buttonColor, accent)
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = C.Card, LayoutOrder = order, ZIndex = 5 }, list)
	round(row, 12)
	if accent then
		make("Frame", { Size = UDim2.new(0, 6, 1, -16), Position = UDim2.fromOffset(6, 8), BackgroundColor3 = accent, BorderSizePixel = 0, ZIndex = 6 }, row)
	end
	local titleLabel = label(title, {
		Position = UDim2.fromOffset(20, 7), Size = UDim2.new(1, -170, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left, Font = TITLE_FONT, ZIndex = 6,
	}, row)
	local sub = label(subtitle, {
		Position = UDim2.fromOffset(20, 34), Size = UDim2.new(1, -170, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Muted, Font = Enum.Font.Gotham, ZIndex = 6,
	}, row)
	local btn = button("", buttonColor, {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(140, 42), ZIndex = 6,
	}, row)
	return btn, sub, titleLabel, row
end

-- ===================== Armas =====================
local weaponPanel, weaponBody = createPanel("⚔️ Ferreiro", C.Blue)
local weaponList = scrollList(weaponBody)
local weaponButtons = {}
for index, weapon in ipairs(Config.Weapons) do
	local btn = createRow(weaponList, index, weapon.Name, "Dano " .. fmt(weapon.Damage), C.Green, weapon.Color)
	weaponButtons[index] = btn
	btn.MouseButton1Click:Connect(function()
		pop(btn)
		local ok, message = Remotes.BuyWeapon:InvokeServer(index)
		showToast(message, ok and C.Green or C.Red)
	end)
end

-- ===================== Mundos =====================
local worldPanel, worldBody = createPanel("🌍 Mundos", C.Green)
local worldList = scrollList(worldBody)
local worldButtons = {}
do
	local btn = createRow(worldList, 0, "🏠 " .. Config.PlazaName, "Ovos, ferreiro e fonte", C.Blue, C.Gold)
	btn.Text = "Ir"
	btn.MouseButton1Click:Connect(function()
		Remotes.WorldAction:InvokeServer("teleport", 0)
		worldPanel.Visible = false
	end)
end
for index, world in ipairs(Config.Worlds) do
	local names = {}
	for _, enemy in ipairs(Config.Enemies) do
		if enemy.World == index then
			table.insert(names, enemy.Name)
		end
	end
	local btn, sub = createRow(worldList, index, world.Name, table.concat(names, " · "), C.Green, world.Color)
	worldButtons[index] = { button = btn, sub = sub }
	btn.MouseButton1Click:Connect(function()
		pop(btn)
		local unlocked = player:GetAttribute("Worlds") or 1
		local action = index <= unlocked and "teleport" or "unlock"
		local ok, message = Remotes.WorldAction:InvokeServer(action, index)
		if message ~= "" then
			showToast(message, ok and C.Green or C.Red)
		end
		if ok and action == "teleport" then
			worldPanel.Visible = false
		end
	end)
end

-- ===================== Pets =====================
local petPanel, petBody, petTitle = createPanel("🐾 Pets", C.Purple, 470)
local petTop = make("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, ZIndex = 5 }, petBody)
local petInfo = label("", {
	Size = UDim2.new(1, -170, 1, 0), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = C.Muted, Font = BODY_FONT, ZIndex = 6,
}, petTop)
local bestButton = button("Equipar melhores", C.Green, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(160, 40), ZIndex = 6,
}, petTop)
bestButton.MouseButton1Click:Connect(function()
	local ok, message = Remotes.PetAction:InvokeServer("best")
	showToast(message, ok and C.Green or C.Red)
end)
local petGrid = make("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 1, -50),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5,
}, petBody)
make("UIGridLayout", {
	CellSize = UDim2.fromOffset(122, 132), CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, petGrid)
local petEmpty = label("Abra ovos nas barracas da vila para ganhar pets!", {
	Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 30),
	TextColor3 = C.Muted, Visible = false, ZIndex = 6,
}, petBody)

local function petCard(pet, equipped, order)
	local rarity = Config.Rarities[pet.r]
	local card = make("Frame", { BackgroundColor3 = C.Card, LayoutOrder = order, ZIndex = 6 }, petGrid)
	round(card, 12)
	stroke(card, equipped and C.Green or rarity.Color, equipped and 3 or 2, equipped and 0 or 0.35)
	-- bichinho desenhado com bolinhas
	local icon = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Config.Eggs[pet.e].Color:Lerp(rarity.Color, 0.5), ZIndex = 7,
	}, card)
	round(icon, 23)
	stroke(icon, Color3.new(0, 0, 0), 2, 0.4)
	for _, x in ipairs({ 14, 26 }) do
		local eye = make("Frame", { Position = UDim2.fromOffset(x, 16), Size = UDim2.fromOffset(6, 9), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 8 }, icon)
		round(eye, 3)
	end
	label(Config.GetPetName(pet.e, pet.r), {
		Position = UDim2.fromOffset(4, 58), Size = UDim2.new(1, -8, 0, 18), Font = TITLE_FONT, ZIndex = 7,
	}, card)
	label(rarity.Name .. " · +" .. fmt(Config.GetPetPower(pet.e, pet.r)), {
		Position = UDim2.fromOffset(4, 78), Size = UDim2.new(1, -8, 0, 14), TextColor3 = rarity.Color, ZIndex = 7,
	}, card)
	local equipBtn = button(equipped and "Tirar" or "Equipar", equipped and C.Gray or C.Green, {
		Position = UDim2.fromOffset(6, 98), Size = UDim2.new(1, -46, 0, 28), ZIndex = 7,
	}, card)
	local releaseBtn = button("🗑", C.Red, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 98), Size = UDim2.fromOffset(30, 28), ZIndex = 7,
	}, card)
	equipBtn.MouseButton1Click:Connect(function()
		local ok, message = Remotes.PetAction:InvokeServer(equipped and "unequip" or "equip", pet.id)
		if not ok then
			showToast(message, C.Red)
		end
	end)
	local confirming = false
	releaseBtn.MouseButton1Click:Connect(function()
		if equipped then
			showToast("Tire o pet antes de soltar.", C.Red)
			return
		end
		if not confirming then
			confirming = true
			releaseBtn.Text = "?"
			showToast("Toque de novo para soltar " .. Config.GetPetName(pet.e, pet.r) .. ".", C.Gold)
			task.delay(2.5, function()
				confirming = false
				if releaseBtn.Parent then
					releaseBtn.Text = "🗑"
				end
			end)
			return
		end
		Remotes.PetAction:InvokeServer("release", pet.id)
	end)
end

local function refreshPets()
	for _, child in ipairs(petGrid:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("PetsData") or "{}")
	end)
	if not ok or type(data) ~= "table" then
		return
	end
	local pets = data.pets or {}
	local equipped = data.equipped or {}
	local slots = player:GetAttribute("PetSlots") or Config.PetSlots
	petTitle.Text = "🐾 Pets (" .. #pets .. "/" .. Config.MaxPets .. ")"
	petInfo.Text = "Equipados " .. #equipped .. "/" .. slots .. " · +" .. fmt(player:GetAttribute("PetDamage") or 0) .. " de dano"
	petEmpty.Visible = #pets == 0
	table.sort(pets, function(a, b)
		local ea, eb = table.find(equipped, a.id) ~= nil, table.find(equipped, b.id) ~= nil
		if ea ~= eb then
			return ea
		end
		return Config.GetPetPower(a.e, a.r) > Config.GetPetPower(b.e, b.r)
	end)
	for order, pet in ipairs(pets) do
		if Config.Eggs[pet.e] and Config.Rarities[pet.r] then
			petCard(pet, table.find(equipped, pet.id) ~= nil, order)
		end
	end
end

-- ===================== Loja VIP (Robux) =====================
local storePanel, storeBody = createPanel("🛒 Loja", C.Gold)
local storeList = scrollList(storeBody)
local passRows = {}
local productRows = {}

local function fetchPrice(id, infoType, btn)
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfoAsync(id, infoType)
		end)
		if ok and info and info.PriceInRobux and btn.Text ~= "Possui" then
			btn.Text = "R$ " .. info.PriceInRobux
		end
	end)
end

local passKeys = {}
for key in pairs(Config.GamePasses) do
	table.insert(passKeys, key)
end
table.sort(passKeys, function(a, b)
	return (Config.GamePasses[a].Order or 99) < (Config.GamePasses[b].Order or 99)
end)
for order, key in ipairs(passKeys) do
	local pass = Config.GamePasses[key]
	local btn, _, _, row = createRow(storeList, order, pass.Name, pass.Description, C.Purple, C.Purple)
	btn.Text = "R$ " .. pass.Price
	passRows[key] = { button = btn, row = row, pass = pass }
	if pass.Id ~= 0 then
		fetchPrice(pass.Id, Enum.InfoType.GamePass, btn)
	end
	btn.MouseButton1Click:Connect(function()
		if player:GetAttribute("Pass_" .. key) then
			return
		end
		if pass.Id == 0 then
			showToast("Configure o ID deste gamepass no Config.", C.Red)
			return
		end
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end)
end
for index, product in ipairs(Config.DevProducts) do
	local btn, sub, _, row = createRow(storeList, 100 + index, product.Name, "", C.Gold, C.Gold)
	btn.Text = "R$ " .. product.Price
	productRows[index] = { button = btn, sub = sub, row = row, product = product }
	if product.Id ~= 0 then
		fetchPrice(product.Id, Enum.InfoType.Product, btn)
	end
	btn.MouseButton1Click:Connect(function()
		if product.Id == 0 then
			showToast("Configure o ID deste produto no Config.", C.Red)
			return
		end
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end)
end

-- ===================== Barra de botões =====================
local bar = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14),
	Size = UDim2.fromOffset(600, 70), BackgroundTransparency = 1,
}, gui)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

local function barButton(icon, text, color, order)
	local btn = button("", color, { Size = UDim2.fromOffset(104, 66), LayoutOrder = order }, bar)
	btn.TextScaled = false
	label(icon, { Size = UDim2.new(1, 0, 0.58, 0), Font = TITLE_FONT, ZIndex = 2 }, btn)
	local caption = label(text, { Position = UDim2.fromScale(0, 0.6), Size = UDim2.new(1, 0, 0.4, 0), Font = TITLE_FONT, ZIndex = 2 }, btn)
	textStroke(caption, 1.2)
	return btn
end

local weaponsBtn = barButton("⚔️", "Armas", C.Blue, 1)
local petsBtn = barButton("🐾", "Pets", C.Purple, 2)
local worldsBtn = barButton("🌍", "Mundos", C.Green, 3)
local storeBtn = barButton("🛒", "Loja", C.Gold, 4)
local rebirthBtn = barButton("♻️", "Renascer", C.Red, 5)

weaponsBtn.MouseButton1Click:Connect(function()
	togglePanel(weaponPanel)
end)
petsBtn.MouseButton1Click:Connect(function()
	refreshPets()
	togglePanel(petPanel)
end)
worldsBtn.MouseButton1Click:Connect(function()
	togglePanel(worldPanel)
end)
storeBtn.MouseButton1Click:Connect(function()
	togglePanel(storePanel)
end)

local rebirthArmed = false
rebirthBtn.MouseButton1Click:Connect(function()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local price = Config.GetRebirthPrice(rebirths)
	if not rebirthArmed then
		rebirthArmed = true
		showToast("Renascer custa " .. fmt(price) .. " e zera moedas e arma. Toque de novo para confirmar.", C.Gold)
		task.delay(3, function()
			rebirthArmed = false
		end)
		return
	end
	rebirthArmed = false
	local ok, message = Remotes.Rebirth:InvokeServer()
	showToast(message, ok and C.Green or C.Red)
end)

-- Abre o ferreiro pelo balcão da vila
ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who == player and prompt.Name == "OpenWeapons" then
		if not weaponPanel.Visible then
			togglePanel(weaponPanel)
		end
	end
end)

-- ===================== Ataque =====================
-- PC: clique (ou segure). Celular: toque na tela ou segure o botão de espada.
local attackRemote = Remotes:WaitForChild("Attack")
local holding = false
local lastFire = 0
local function fireAttack()
	local now = os.clock()
	if now - lastFire >= Config.AttackCooldown then
		lastFire = now
		attackRemote:FireServer()
	end
end

task.spawn(function()
	while true do
		task.wait(0.05)
		if holding then
			fireAttack()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = true
		fireAttack()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		fireAttack()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = false
	end
end)

local attackBtn = button("⚔️", C.Red, {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -110),
	Size = UDim2.fromOffset(92, 92), Visible = UserInputService.TouchEnabled,
}, gui)
round(attackBtn, 46)
attackBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = true
		fireAttack()
		pop(attackBtn)
	end
end)
attackBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		holding = false
	end
end)

-- ===================== Números de dano e moedas =====================
local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalEffects"
fxFolder.Parent = workspace

local function floatingText(position, text, color, size)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = position
	anchor.Parent = fxFolder
	local board = make("BillboardGui", {
		Size = UDim2.fromScale(size, size * 0.45), AlwaysOnTop = true, LightInfluence = 0,
		StudsOffset = Vector3.new((math.random() - 0.5) * 1.5, 0, 0),
	}, anchor)
	local text_ = label(text, { Size = UDim2.fromScale(1, 1), TextColor3 = color, Font = TITLE_FONT }, board)
	textStroke(text_, 2)
	TweenService:Create(board, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = board.StudsOffset + Vector3.new(0, 3, 0),
	}):Play()
	TweenService:Create(text_, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.4), { TextTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1)
end

local function coinBurst(position, amount)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	anchor.Parent = fxFolder
	local emitter = make("ParticleEmitter", {
		Color = ColorSequence.new(Color3.fromRGB(255, 215, 60)),
		LightEmission = 0.6,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -30, 0),
		Rate = 0,
	}, anchor)
	emitter:Emit(math.clamp(8 + math.floor(math.log10(amount + 1) * 4), 8, 30))
	Debris:AddItem(anchor, 1.5)
end

Remotes:WaitForChild("Hit").OnClientEvent:Connect(function(kind, position, amount, size)
	if typeof(position) ~= "Vector3" then
		return
	end
	size = size or 3
	if kind == "hit" then
		floatingText(position + Vector3.new(0, size * 0.5, 0), fmt(amount), Color3.fromRGB(255, 255, 255), 2.2)
	elseif kind == "kill" then
		coinBurst(position, amount)
		floatingText(position + Vector3.new(0, size * 0.8, 0), "+" .. fmt(amount) .. " 🪙", C.Gold, 3.2)
	end
end)

-- ===================== Abertura de ovo =====================
local hatchFrame = make("Frame", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1, Visible = false, ZIndex = 30,
}, gui)
local hatchEgg = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(150, 190), ZIndex = 31,
}, hatchFrame)
round(hatchEgg, 75)
stroke(hatchEgg, Color3.new(1, 1, 1), 4, 0.2)
local hatchName = label("", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.45, 120),
	Size = UDim2.fromOffset(520, 50), Font = TITLE_FONT, ZIndex = 31, TextTransparency = 1,
}, hatchFrame)
textStroke(hatchName, 3)
local hatchRarity = label("", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.45, 172),
	Size = UDim2.fromOffset(400, 30), ZIndex = 31, TextTransparency = 1,
}, hatchFrame)
textStroke(hatchRarity, 2)

local hatching = false
local function playHatch(eggIndex, rarity)
	if hatching then
		return
	end
	hatching = true
	local egg = Config.Eggs[eggIndex]
	local info = Config.Rarities[rarity]
	hatchFrame.Visible = true
	hatchFrame.BackgroundTransparency = 1
	TweenService:Create(hatchFrame, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	hatchEgg.BackgroundColor3 = egg.Color
	hatchEgg.Rotation = 0
	hatchName.TextTransparency = 1
	hatchRarity.TextTransparency = 1
	-- treme cada vez mais
	for i = 1, 8 do
		local angle = (i % 2 == 0 and 1 or -1) * (6 + i * 2)
		TweenService:Create(hatchEgg, TweenInfo.new(0.09), { Rotation = angle }):Play()
		task.wait(0.11)
	end
	hatchEgg.Rotation = 0
	-- revela
	hatchEgg.BackgroundColor3 = info.Color
	pop(hatchEgg)
	hatchName.Text = "Você ganhou " .. Config.GetPetName(eggIndex, rarity) .. "!"
	hatchName.TextColor3 = info.Color
	hatchRarity.Text = info.Name .. " · +" .. fmt(Config.GetPetPower(eggIndex, rarity)) .. " de dano"
	TweenService:Create(hatchName, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	TweenService:Create(hatchRarity, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	task.wait(2.2)
	TweenService:Create(hatchFrame, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	task.wait(0.3)
	hatchFrame.Visible = false
	hatching = false
end

Remotes:WaitForChild("Egg").OnClientEvent:Connect(function(kind, a, b)
	if kind == "hatched" then
		task.spawn(playHatch, a, b)
	elseif kind == "error" then
		showToast(a, C.Red)
	end
end)

-- ===================== Atualização =====================
local function formatTime(seconds)
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function refresh()
	local coins = player:GetAttribute("Coins") or 0
	local weaponIndex = player:GetAttribute("Weapon") or 1
	local rebirths = player:GetAttribute("Rebirths") or 0
	local unlocked = player:GetAttribute("Worlds") or 1
	local weapon = Config.Weapons[weaponIndex] or Config.Weapons[1]
	local restricted = player:GetAttribute("RandomRestricted") == true

	coinsValue.Text = fmt(coins)
	local damage = weapon.Damage + (player:GetAttribute("PetDamage") or 0)
	if player:GetAttribute("Pass_VIP") then
		damage = math.floor(damage * Config.VipBonus)
	end
	damageValue.Text = fmt(damage) .. " de dano"
	rebirthValue.Text = rebirths .. " renasc. · x" .. string.format("%.1f", 1 + rebirths * Config.Rebirth.CoinBonus)

	for index, btn in ipairs(weaponButtons) do
		local w = Config.Weapons[index]
		if index <= weaponIndex then
			btn.Text = index == weaponIndex and "Equipada" or "Comprada"
			btn.BackgroundColor3 = C.Gray
		else
			btn.Text = "🪙 " .. fmt(w.Price)
			btn.BackgroundColor3 = coins >= w.Price and C.Green or C.Red
		end
	end

	for index, entry in ipairs(worldButtons) do
		local world = Config.Worlds[index]
		if index <= unlocked then
			entry.button.Text = "Ir"
			entry.button.BackgroundColor3 = C.Blue
		elseif index == unlocked + 1 then
			entry.button.Text = "🔓 " .. fmt(world.Price)
			entry.button.BackgroundColor3 = coins >= world.Price and C.Green or C.Red
		else
			entry.button.Text = "🔒"
			entry.button.BackgroundColor3 = C.Gray
		end
	end

	for key, entry in pairs(passRows) do
		entry.row.Visible = not (restricted and entry.pass.RandomItems)
		if player:GetAttribute("Pass_" .. key) then
			entry.button.Text = "Possui"
			entry.button.BackgroundColor3 = C.Gray
		end
	end
	for _, entry in ipairs(productRows) do
		local product = entry.product
		entry.row.Visible = not (restricted and product.RandomItems)
		if product.Kind == "coins" then
			entry.sub.Text = "+" .. fmt(Config.GetProductCoins(product, rebirths)) .. " moedas"
		else
			entry.sub.Text = "Dura " .. math.floor(product.Seconds / 60) .. " minutos (acumula)"
		end
	end
end

-- Boosts com contagem regressiva
task.spawn(function()
	while true do
		local now = os.time()
		local parts = {}
		local coinsLeft = (player:GetAttribute("BoostCoins") or 0) - now
		local luckLeft = (player:GetAttribute("BoostLuck") or 0) - now
		if coinsLeft > 0 then
			table.insert(parts, "2x Moedas " .. formatTime(coinsLeft))
		end
		if luckLeft > 0 then
			table.insert(parts, "2x Sorte " .. formatTime(luckLeft))
		end
		boostLabel.Visible = #parts > 0
		boostLabel.Text = "⚡ " .. table.concat(parts, " · ")
		task.wait(1)
	end
end)

local lastCoins = player:GetAttribute("Coins") or 0
player:GetAttributeChangedSignal("Coins"):Connect(function()
	local coins = player:GetAttribute("Coins") or 0
	if coins > lastCoins and player:GetAttribute("Loaded") then
		pop(coinsPill)
	end
	lastCoins = coins
end)

player.AttributeChanged:Connect(function(name)
	refresh()
	if name == "PetsData" or name == "PetSlots" or name == "PetDamage" then
		if petPanel.Visible then
			refreshPets()
		end
	end
end)
refresh()
