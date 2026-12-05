-- Gera o mapa inteiro por código: terreno, zonas temáticas, decoração e iluminação.
-- Usa uma semente fixa, então o mapa sai igual toda vez.
local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MapBuilder = {}

local M = Enum.Material
local rng = Random.new(2026)
local terrain = workspace.Terrain
local mapFolder

local PATH_HALF_WIDTH = 6
local LAST_ZONE = #Config.Worlds
local EDGE = Config.GetZoneEnd(LAST_ZONE)

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { terrain }

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

local BAD_GROUND = { [M.Water] = true, [M.CrackedLava] = true, [M.Ice] = true }

-- ===================== Utilidades =====================

local FIRST_PROPS = { "Shape", "Size", "CFrame", "Position", "CanCollide" }

local function part(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = M.SmoothPlastic
	for _, key in ipairs(FIRST_PROPS) do
		if props[key] ~= nil then
			p[key] = props[key]
		end
	end
	for key, value in pairs(props) do
		if not table.find(FIRST_PROPS, key) then
			p[key] = value
		end
	end
	p.Parent = parent or mapFolder
	return p
end

-- Enfeites que não bloqueiam o clique nos monstros
local function decorProps(props)
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	return props
end

local function ball(center, diameter, props, parent)
	props.Shape = Enum.PartType.Ball
	props.Size = Vector3.one * diameter
	props.Position = center
	return part(props, parent)
end

local function vcyl(center, height, diameter, props, parent)
	props.Shape = Enum.PartType.Cylinder
	props.Size = Vector3.new(height, diameter, diameter)
	props.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2)
	return part(props, parent)
end

local function group(name)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = mapFolder
	return model
end

local function shade(color, amount)
	return color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, amount or 0.18))
end

local function addLight(parentPart, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = parentPart
end

local function addFire(parentPart, size, heat)
	local fire = Instance.new("Fire")
	fire.Size = size
	fire.Heat = heat
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
	fire.Parent = parentPart
end

local function randomPointInRing(inner, outer)
	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = math.sqrt(rng:NextNumber(inner * inner, outer * outer))
	return Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

local function nearPath(point, margin)
	return point.Z < 0 and math.abs(point.X) < PATH_HALF_WIDTH + margin
end

local function groundAt(x, z)
	local result = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainParams)
	if result then
		return result.Position, result.Material
	end
	return Vector3.new(x, 0, z), nil
end

-- Acha um lugar livre na zona (sem caminho, água, lava ou outro enfeite)
local function findSpot(zone, footprint)
	local inner, outer = Config.GetZoneStart(zone), Config.GetZoneEnd(zone)
	for _ = 1, 25 do
		local point = randomPointInRing(inner + footprint, outer - footprint)
		if not nearPath(point, footprint + 4) then
			local position, material = groundAt(point.X, point.Z)
			if not BAD_GROUND[material] and #workspace:GetPartBoundsInRadius(position, footprint, overlapParams) == 0 then
				return position
			end
		end
	end
	return nil
end

local function scatter(zone, count, footprint, builder)
	for _ = 1, count do
		local position = findSpot(zone, footprint)
		if position then
			builder(position)
		end
	end
end

-- Ponto aleatório para recursos de terreno (antes dos enfeites existirem)
local function terrainSpot(zone, margin)
	local inner, outer = Config.GetZoneStart(zone), Config.GetZoneEnd(zone)
	local point = randomPointInRing(inner + margin, outer - margin)
	for _ = 1, 25 do
		if not nearPath(point, margin + 4) then
			break
		end
		point = randomPointInRing(inner + margin, outer - margin)
	end
	-- já na altura do relevo
	local ground = groundAt(point.X, point.Z)
	return Vector3.new(point.X, ground.Y, point.Z)
end

-- ===================== Modelos grátis da Creator Store =====================
-- Modelos grátis, sem scripts e de criadores verificados. Se algum não carregar
-- (sem internet, API desligada etc.), o enfeite feito por código é usado no lugar.
-- Height = altura final em studs (antes da escala do enfeite).
local STORE_ASSETS = {
	Tree = { Ids = { 4893246329, 3287226226 }, Height = 13 },
	Bush = { Ids = { 14720410685 }, Height = 3.5 },
	Flower = { Ids = { 16071638063 }, Height = 1.6 },
	Mushroom = { Ids = { 4644085527 }, Height = 3 },
	DeadTree = { Ids = { 5575673162 }, Height = 11 },
}

local storeTemplates = {}

local function loadStoreAssets()
	for key, info in pairs(STORE_ASSETS) do
		local list = {}
		for _, id in ipairs(info.Ids) do
			local ok, container = pcall(InsertService.LoadAsset, InsertService, id)
			if ok and container then
				-- tira qualquer script por segurança
				for _, d in ipairs(container:GetDescendants()) do
					if d:IsA("BaseScript") or d:IsA("ModuleScript") then
						d:Destroy()
					end
				end
				local model = Instance.new("Model")
				model.Name = key
				for _, child in ipairs(container:GetChildren()) do
					if child:IsA("Model") or child:IsA("BasePart") or child:IsA("Folder") then
						child.Parent = model
					end
				end
				container:Destroy()
				local hasPart = false
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide = false
						d.CanTouch = false
						d.CanQuery = false
						d.CastShadow = true
						hasPart = true
					end
				end
				if hasPart then
					local _, size = model:GetBoundingBox()
					model:SetAttribute("BaseHeight", size.Y)
					table.insert(list, model)
				else
					model:Destroy()
				end
			else
				warn(("[MapBuilder] Modelo %d (%s) não carregou: %s"):format(id, key, tostring(container)))
			end
		end
		if #list > 0 then
			storeTemplates[key] = list
		end
	end
end

-- Coloca um modelo da Store em cima do chão. Retorna false se não houver modelo.
local function placeStore(key, position, scale)
	local list = storeTemplates[key]
	if not list then
		return false
	end
	local model = list[rng:NextInteger(1, #list)]:Clone()
	local wanted = STORE_ASSETS[key].Height * (scale or 1)
	local base = model:GetAttribute("BaseHeight")
	if base and base > 0 then
		model:ScaleTo(model:GetScale() * wanted / base)
	end
	model:PivotTo(CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	-- apoia a base no chão (um pouco enterrado para não flutuar no relevo)
	local cf, size = model:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	model:PivotTo(model:GetPivot() + Vector3.new(0, position.Y - bottom - 0.3, 0))
	model.Parent = mapFolder
	-- base invisível para o findSpot enxergar o enfeite
	part({
		Size = Vector3.new(1, 1, 1), Position = position + Vector3.new(0, 0.5, 0),
		Transparency = 1, CanCollide = false, CanTouch = false, Name = "Base",
	}, model)
	return true
end

-- ===================== Enfeites =====================

local WOOD = Color3.fromRGB(105, 72, 45)

local function roundTree(position, scale, leafColor)
	if placeStore("Tree", position, scale) then
		return
	end
	local model = group("Arvore")
	local height = 7 * scale
	vcyl(position + Vector3.new(0, height / 2, 0), height, 1.4 * scale, { Color = WOOD, Material = M.Wood }, model)
	local top = position + Vector3.new(0, height + scale, 0)
	ball(top, 7 * scale, decorProps({ Color = shade(leafColor), Material = M.Grass }), model)
	for i = 1, 3 do
		local angle = i * 2.1 + rng:NextNumber(0, 0.8)
		local offset = Vector3.new(math.cos(angle) * 2.4 * scale, rng:NextNumber(-1, 1) * scale, math.sin(angle) * 2.4 * scale)
		ball(top + offset, rng:NextNumber(4, 5.5) * scale, decorProps({ Color = shade(leafColor), Material = M.Grass }), model)
	end
end

local function pineTree(position, scale, leafColor)
	local model = group("Pinheiro")
	local trunk = 4 * scale
	vcyl(position + Vector3.new(0, trunk / 2, 0), trunk, 1.2 * scale, { Color = WOOD, Material = M.Wood }, model)
	for i = 0, 3 do
		local diameter = (8 - 1.8 * i) * scale
		local y = trunk + i * 2.1 * scale
		vcyl(position + Vector3.new(0, y, 0), 1.7 * scale, diameter, decorProps({ Color = shade(leafColor, 0.1), Material = M.Grass }), model)
	end
end

local function deadTree(position, scale, color)
	if placeStore("DeadTree", position, scale) then
		return
	end
	local model = group("ArvoreSeca")
	local height = 9 * scale
	vcyl(position + Vector3.new(0, height / 2, 0), height, 1.2 * scale, { Color = color, Material = M.Wood }, model)
	for _ = 1, 3 do
		local start = rng:NextNumber(0.45, 0.9) * height
		local length = rng:NextNumber(3, 5) * scale
		local cf = CFrame.new(position + Vector3.new(0, start, 0))
			* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			* CFrame.Angles(0, 0, math.rad(rng:NextNumber(35, 65)))
			* CFrame.new(length / 2, 0, 0)
		part(decorProps({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(length, 0.5 * scale, 0.5 * scale), CFrame = cf, Color = color, Material = M.Wood }), model)
	end
end

local FLOWER_COLORS = {
	Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 70), Color3.fromRGB(170, 120, 255),
	Color3.fromRGB(255, 255, 255), Color3.fromRGB(90, 170, 255),
}

local function flower(position)
	if placeStore("Flower", position, rng:NextNumber(0.8, 1.2)) then
		return
	end
	local model = group("Flor")
	part(decorProps({ Size = Vector3.new(0.15, 1, 0.15), Position = position + Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(60, 140, 50) }), model)
	ball(position + Vector3.new(0, 1.1, 0), 0.7, decorProps({ Color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)] }), model)
end

local function bush(position, scale, color)
	if placeStore("Bush", position, scale) then
		return
	end
	local model = group("Arbusto")
	for _ = 1, 3 do
		local offset = Vector3.new(rng:NextNumber(-1, 1) * scale, 0.8 * scale, rng:NextNumber(-1, 1) * scale)
		ball(position + offset, rng:NextNumber(2.5, 4) * scale, decorProps({ Color = shade(color), Material = M.Grass }), model)
	end
end

local function mushroom(position, scale)
	if placeStore("Mushroom", position, scale) then
		return
	end
	local model = group("Cogumelo")
	local red = Color3.fromRGB(210, 50, 50)
	vcyl(position + Vector3.new(0, 0.8 * scale, 0), 1.6 * scale, 0.6 * scale, { Color = Color3.fromRGB(240, 230, 210) }, model)
	ball(position + Vector3.new(0, 1.8 * scale, 0), 2.2 * scale, decorProps({ Color = red }), model)
	vcyl(position + Vector3.new(0, 1.7 * scale, 0), 0.4 * scale, 2.4 * scale, decorProps({ Color = red }), model)
	for i = 1, 4 do
		local angle = i * math.pi / 2 + 0.4
		local spot = position + Vector3.new(math.cos(angle) * 0.6 * scale, 2.65 * scale, math.sin(angle) * 0.6 * scale)
		ball(spot, 0.35 * scale, decorProps({ Color = Color3.new(1, 1, 1) }), model)
	end
end

local function campfire(position)
	local model = group("Fogueira")
	for _, yaw in ipairs({ 0.6, -0.6 }) do
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 0.6, 0.6), CFrame = CFrame.new(position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, yaw, 0), Color = Color3.fromRGB(80, 50, 30), Material = M.Wood }, model)
	end
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		ball(position + Vector3.new(math.cos(angle) * 1.8, 0.2, math.sin(angle) * 1.8), 0.8, { Color = Color3.fromRGB(110, 110, 115), Material = M.Slate }, model)
	end
	local flame = part(decorProps({ Size = Vector3.one, Position = position + Vector3.new(0, 0.8, 0), Transparency = 1 }), model)
	addFire(flame, 5, 9)
	addLight(flame, Color3.fromRGB(255, 150, 60), 24, 2)
end

local function tombstone(position)
	local model = group("Lapide")
	local stone = Color3.fromRGB(125, 125, 135)
	local cf = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
		* CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-8, 8)))
	if rng:NextNumber() < 0.3 then
		part({ Size = Vector3.new(0.5, 3.4, 0.5), CFrame = cf * CFrame.new(0, 1.7, 0), Color = stone, Material = M.Slate }, model)
		part({ Size = Vector3.new(2, 0.5, 0.5), CFrame = cf * CFrame.new(0, 2.4, 0), Color = stone, Material = M.Slate }, model)
	else
		part({ Size = Vector3.new(2, 2.4, 0.6), CFrame = cf * CFrame.new(0, 1.2, 0), Color = shade(stone, 0.2), Material = M.Slate }, model)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 2, 2), CFrame = cf * CFrame.new(0, 2.4, 0) * CFrame.Angles(0, math.pi / 2, 0), Color = stone, Material = M.Slate }, model)
	end
	part(decorProps({ Size = Vector3.new(2.2, 0.4, 3.5), CFrame = cf * CFrame.new(0, 0.1, -2), Color = Color3.fromRGB(70, 55, 45), Material = M.Ground }), model)
end

local function lantern(position, color, height)
	local model = group("Lanterna")
	local metal = Color3.fromRGB(40, 40, 45)
	part({ Size = Vector3.new(0.4, height, 0.4), Position = position + Vector3.new(0, height / 2, 0), Color = metal, Material = M.Metal }, model)
	part({ Size = Vector3.new(1.3, 0.3, 1.3), Position = position + Vector3.new(0, height + 1.4, 0), Color = metal, Material = M.Metal }, model)
	local glow = part({ Size = Vector3.new(0.8, 1.1, 0.8), Position = position + Vector3.new(0, height + 0.7, 0), Color = color, Material = M.Neon }, model)
	addLight(glow, color, 20, 1.6)
end

local function boulder(position, radius, material)
	terrain:FillBall(position - Vector3.new(0, radius * 0.3, 0), radius, material)
end

local function rockPillar(position, scale, material)
	local radius = 6 * scale
	local y = 0
	for _ = 1, 4 do
		terrain:FillBall(position + Vector3.new(rng:NextNumber(-1, 1), y, rng:NextNumber(-1, 1)), radius, material)
		y = y + radius * 0.9
		radius = radius * 0.82
	end
end

local function basaltSpike(position, scale)
	local steps = { { 4, 0 }, { 3, 3 }, { 2, 5.5 }, { 1.2, 7.5 } }
	for _, step in ipairs(steps) do
		terrain:FillBall(position + Vector3.new(0, step[2] * scale, 0), step[1] * scale, M.Basalt)
	end
end

-- Abre espaço acima (caso caia num morro)
local function clearAbove(position, radius)
	terrain:FillCylinder(CFrame.new(position.X, position.Y + 8, position.Z), 16, radius, M.Air)
end

local function lavaPool(position, radius)
	clearAbove(position, radius + 2)
	local y = position.Y
	terrain:FillCylinder(CFrame.new(position.X, y - 1.5, position.Z), 3, radius + 1.5, M.Basalt)
	terrain:FillCylinder(CFrame.new(position.X, y - 0.7, position.Z), 1.8, radius, M.CrackedLava)
	local flame = part(decorProps({ Size = Vector3.one, Position = Vector3.new(position.X, y + 0.6, position.Z), Transparency = 1 }))
	flame.Name = "Lava"
	addFire(flame, math.min(radius, 10), 12)
	addLight(flame, Color3.fromRGB(255, 100, 30), radius * 3, 2)
end

local function pond(position, radius)
	clearAbove(position, radius + 3)
	local y = position.Y
	terrain:FillCylinder(CFrame.new(position.X, y - 2, position.Z), 4, radius + 2.5, M.Sand)
	terrain:FillCylinder(CFrame.new(position.X, y - 1.6, position.Z), 3, radius, M.Water)
end

-- Mais enfeites para os mundos novos

local function crystalCluster(position, scale, color)
	local model = group("Cristais")
	local count = rng:NextInteger(3, 5)
	for i = 1, count do
		local height = rng:NextNumber(2.5, 6) * scale
		local tilt = CFrame.Angles(rng:NextNumber(-0.45, 0.45), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.45, 0.45))
		local cf = CFrame.new(position + Vector3.new(rng:NextNumber(-1, 1) * scale, 0, rng:NextNumber(-1, 1) * scale)) * tilt * CFrame.new(0, height / 2, 0)
		local crystal = part({ Size = Vector3.new(0.9, height, 0.9) * Vector3.new(scale, 1, scale), CFrame = cf, Color = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.35)), Material = M.Glass, Transparency = 0.2, Reflectance = 0.15 }, model)
		if i == 1 then
			local glow = part(decorProps({ Size = crystal.Size * 0.6, CFrame = cf, Color = color, Material = M.Neon, Transparency = 0.3 }), model)
			addLight(glow, color, 14 * scale, 1.2)
		end
	end
end

local function snowPine(position, scale)
	pineTree(position, scale, Color3.fromRGB(45, 95, 70))
	local model = group("NevePinheiro")
	for i = 0, 3 do
		local diameter = (8 - 1.8 * i) * scale * 0.9
		local y = 4 * scale + i * 2.1 * scale + 0.95 * scale
		vcyl(position + Vector3.new(0, y, 0), 0.3 * scale, diameter, decorProps({ Color = Color3.fromRGB(245, 250, 255), Material = M.Snow }), model)
	end
end

local function iceSpike(position, scale)
	local steps = { { 3, 0 }, { 2.2, 2.6 }, { 1.4, 4.8 }, { 0.8, 6.5 } }
	for _, step in ipairs(steps) do
		terrain:FillBall(position + Vector3.new(0, step[2] * scale, 0), step[1] * scale, M.Glacier)
	end
end

local function frozenPond(position, radius)
	clearAbove(position, radius + 3)
	local y = position.Y
	terrain:FillCylinder(CFrame.new(position.X, y - 2, position.Z), 4, radius + 2.5, M.Snow)
	terrain:FillCylinder(CFrame.new(position.X, y - 1.2, position.Z), 2.6, radius, M.Ice)
end

local function snowman(position)
	local model = group("BonecoDeNeve")
	local white = Color3.fromRGB(245, 248, 255)
	ball(position + Vector3.new(0, 1.4, 0), 3, { Color = white, Material = M.Snow }, model)
	ball(position + Vector3.new(0, 3.5, 0), 2.2, { Color = white, Material = M.Snow }, model)
	ball(position + Vector3.new(0, 5.1, 0), 1.6, { Color = white, Material = M.Snow }, model)
	part(decorProps({ Size = Vector3.new(0.25, 0.25, 0.8), Position = position + Vector3.new(0, 5.1, -0.9), Color = Color3.fromRGB(255, 140, 40) }), model)
end

local function ruinColumn(position, scale)
	local model = group("Ruina")
	local height = rng:NextNumber(4, 11) * scale
	local stone = Color3.fromRGB(150, 140, 165)
	vcyl(position + Vector3.new(0, 0.5 * scale, 0), 1 * scale, 3.4 * scale, { Color = stone, Material = M.Marble }, model)
	local column = vcyl(position + Vector3.new(0, height / 2 + scale, 0), height, 2.2 * scale, { Color = stone, Material = M.Marble }, model)
	column.CFrame = column.CFrame * CFrame.Angles(rng:NextNumber(-0.08, 0.08), 0, 0)
	if rng:NextNumber() < 0.5 then
		ball(position + Vector3.new(rng:NextNumber(-3, 3), 0.9 * scale, rng:NextNumber(-3, 3)), 1.8 * scale, { Color = stone, Material = M.Marble }, model)
	end
end

-- ===================== Temas dos mundos =====================
-- Config.Worlds[i].Theme escolhe qual destes usar

local THEMES = {
	meadow = {
		Ground = M.Grass, Color = Color3.fromRGB(110, 190, 75),
		Terrain = function(zone)
			for _ = 1, 2 do
				pond(terrainSpot(zone, 12), rng:NextNumber(6, 9))
			end
		end,
		Decorate = function(zone)
			scatter(zone, 18, 5, function(p) roundTree(p, rng:NextNumber(0.9, 1.4), Color3.fromRGB(95, 180, 60)) end)
			scatter(zone, 25, 2.5, function(p) bush(p, rng:NextNumber(0.8, 1.2), Color3.fromRGB(80, 165, 55)) end)
			scatter(zone, 14, 1.5, function(p) mushroom(p, rng:NextNumber(0.7, 1.2)) end)
			scatter(zone, 90, 0.6, flower)
		end,
	},
	crystal = {
		Ground = M.LeafyGrass, Color = Color3.fromRGB(60, 120, 85),
		Terrain = function(zone)
			for _ = 1, 12 do
				boulder(terrainSpot(zone, 6), rng:NextNumber(2, 4), M.Slate)
			end
		end,
		Decorate = function(zone)
			scatter(zone, 22, 4, function(p) crystalCluster(p, rng:NextNumber(0.8, 1.5), Color3.fromRGB(110, 220, 255)) end)
			scatter(zone, 10, 4, function(p) crystalCluster(p, rng:NextNumber(0.8, 1.3), Color3.fromRGB(190, 120, 255)) end)
			scatter(zone, 40, 5, function(p) roundTree(p, rng:NextNumber(1, 1.5), Color3.fromRGB(50, 130, 110)) end)
			scatter(zone, 25, 4, function(p) pineTree(p, rng:NextNumber(1, 1.6), Color3.fromRGB(35, 95, 80)) end)
			scatter(zone, 12, 3, function(p) lantern(p, Color3.fromRGB(120, 220, 255), 5) end)
		end,
	},
	frozen = {
		Ground = M.Snow, Color = Color3.fromRGB(235, 242, 252),
		Terrain = function(zone)
			for _ = 1, 3 do
				frozenPond(terrainSpot(zone, 12), rng:NextNumber(7, 11))
			end
			for _ = 1, 22 do
				iceSpike(terrainSpot(zone, 6), rng:NextNumber(0.8, 1.6))
			end
		end,
		Decorate = function(zone)
			scatter(zone, 40, 4, function(p) snowPine(p, rng:NextNumber(1, 1.6)) end)
			scatter(zone, 14, 3, function(p) crystalCluster(p, rng:NextNumber(0.7, 1.1), Color3.fromRGB(180, 235, 255)) end)
			scatter(zone, 6, 3, snowman)
			scatter(zone, 4, 6, campfire)
		end,
	},
	lava = {
		Ground = M.Basalt, Color = Color3.fromRGB(55, 48, 48),
		Terrain = function(zone)
			for _ = 1, 20 do
				lavaPool(terrainSpot(zone, 12), rng:NextNumber(5, 10))
			end
			for _ = 1, 30 do
				basaltSpike(terrainSpot(zone, 6), rng:NextNumber(0.8, 1.6))
			end
		end,
		Decorate = function(zone)
			scatter(zone, 18, 3, function(p) deadTree(p, rng:NextNumber(0.8, 1.1), Color3.fromRGB(30, 25, 25)) end)
		end,
	},
	dragon = {
		Ground = M.Slate, Color = Color3.fromRGB(75, 60, 95),
		Terrain = function(zone)
			for _ = 1, 12 do
				rockPillar(terrainSpot(zone, 10), rng:NextNumber(0.9, 1.4), M.Rock)
			end
			for _ = 1, 25 do
				boulder(terrainSpot(zone, 8), rng:NextNumber(3, 6), M.Basalt)
			end
		end,
		Decorate = function(zone)
			scatter(zone, 24, 4, function(p) crystalCluster(p, rng:NextNumber(1, 1.8), Color3.fromRGB(190, 110, 255)) end)
			scatter(zone, 22, 4, function(p) ruinColumn(p, rng:NextNumber(0.9, 1.3)) end)
			scatter(zone, 14, 3, function(p) lantern(p, Color3.fromRGB(200, 120, 255), 6) end)
			scatter(zone, 10, 3, function(p) deadTree(p, rng:NextNumber(0.8, 1.2), Color3.fromRGB(40, 30, 45)) end)
		end,
	},
}

local DEFAULT_THEME = { Ground = M.Grass, Color = Color3.fromRGB(110, 185, 75) }

local buildHeightmap

local function getTheme(zone)
	local world = Config.Worlds[zone]
	return (world and THEMES[world.Theme]) or DEFAULT_THEME
end

-- ===================== Relevo =====================
-- Mapa de altura feito com ruído (math.noise) e gravado em blocos com WriteVoxels.
-- Cada mundo tem uma "altura de morro" própria; caminho e vila ficam planos.

local AMPLITUDE = { meadow = 3.5, crystal = 6, frozen = 8, lava = 5, dragon = 11 }
local SECONDARY = { meadow = M.LeafyGrass, crystal = M.Grass, frozen = M.Glacier, lava = M.Rock, dragon = M.Rock }
local SEED = 17.3

local function smoothstep(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function amplitudeAt(radius)
	local prevMid, prevAmp = 0, 1
	for _, world in ipairs(Config.Worlds) do
		local mid = (world.Inner + world.Outer) / 2
		local amp = AMPLITUDE[world.Theme] or 4
		if radius <= mid then
			return prevAmp + (amp - prevAmp) * smoothstep(prevMid, mid, radius)
		end
		prevMid, prevAmp = mid, amp
	end
	return prevAmp
end

local function heightAt(x, z)
	local radius = math.sqrt(x * x + z * z)
	if radius > EDGE + 4 then
		-- sobe em rampa até as montanhas
		return (radius - EDGE) * 0.3
	end
	local n = math.noise(x / 110, z / 110, SEED) + math.noise(x / 38, z / 38, SEED + 5) * 0.4 + math.noise(x / 14, z / 14, SEED + 9) * 0.1
	local h = math.max((n + 0.35) * amplitudeAt(radius), 0)
	local pathDistance = (z < 0) and math.abs(x) or math.huge
	local flat = math.min(
		smoothstep(PATH_HALF_WIDTH + 2, PATH_HALF_WIDTH + 14, pathDistance),
		smoothstep(Config.PlazaRadius + 8, Config.PlazaRadius + 22, radius)
	)
	return h * flat
end

local function materialAt(x, z)
	local radius = math.sqrt(x * x + z * z)
	if radius > EDGE + 4 then
		return M.Rock
	end
	-- borda irregular entre mundos
	local jitter = math.noise(x / 22, z / 22, SEED + 20) * 9
	local zone = math.clamp(Config.GetZoneAt(radius + jitter), 1, LAST_ZONE)
	local theme = Config.Worlds[zone].Theme
	if math.noise(x / 26, z / 26, SEED + 30) > 0.22 and SECONDARY[theme] then
		return SECONDARY[theme]
	end
	return getTheme(zone).Ground
end

function buildHeightmap()
	local RES = 4
	local CHUNK = 64
	local LIMIT = math.ceil((EDGE + 96) / CHUNK) * CHUNK
	local BOTTOM, TOP = -16, 40
	for cx = -LIMIT, LIMIT - CHUNK, CHUNK do
		for cz = -LIMIT, LIMIT - CHUNK, CHUNK do
			local minCorner = Vector3.new(cx, BOTTOM, cz)
			local region = Region3.new(minCorner, minCorner + Vector3.new(CHUNK, TOP - BOTTOM, CHUNK)):ExpandToGrid(RES)
			local nx, ny, nz = CHUNK / RES, (TOP - BOTTOM) / RES, CHUNK / RES
			local materials, occupancy = {}, {}
			for ix = 1, nx do
				materials[ix], occupancy[ix] = {}, {}
				for iy = 1, ny do
					materials[ix][iy], occupancy[ix][iy] = {}, {}
				end
				local x = cx + (ix - 0.5) * RES
				for iz = 1, nz do
					local z = cz + (iz - 0.5) * RES
					local h = heightAt(x, z)
					local surface = materialAt(x, z)
					for iy = 1, ny do
						local bottom = BOTTOM + (iy - 1) * RES
						local occ = math.clamp((h - bottom) / RES, 0, 1)
						if occ <= 0 then
							materials[ix][iy][iz] = M.Air
						elseif bottom < h - 8 then
							materials[ix][iy][iz] = M.Rock
						else
							materials[ix][iy][iz] = surface
						end
						occupancy[ix][iy][iz] = occ
					end
				end
			end
			terrain:WriteVoxels(region, RES, materials, occupancy)
		end
		task.wait()
	end
end

-- ===================== Partes do mapa =====================

local function setupLighting()
	-- Estilo "Soft" combina com visual de jogo (pcall caso a versão não tenha a propriedade)
	pcall(function()
		Lighting.LightingStyle = Enum.LightingStyle.Soft
		Lighting.PrioritizeLightingQuality = true
	end)
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	Lighting.GlobalShadows = true
	Lighting.Ambient = Color3.fromRGB(70, 70, 80)
	Lighting.OutdoorAmbient = Color3.fromRGB(135, 135, 145)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1

	local function getOrCreate(className, name)
		local object = Lighting:FindFirstChild(name) or Instance.new(className)
		object.Name = name
		object.Parent = Lighting
		return object
	end

	local atmosphere = getOrCreate("Atmosphere", "Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(199, 199, 199)
	atmosphere.Decay = Color3.fromRGB(106, 112, 125)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.5

	local bloom = getOrCreate("BloomEffect", "Bloom")
	bloom.Intensity = 0.4
	bloom.Size = 24
	bloom.Threshold = 1.2

	local sunRays = getOrCreate("SunRaysEffect", "SunRays")
	sunRays.Intensity = 0.06
	sunRays.Spread = 0.8

	local color = getOrCreate("ColorCorrectionEffect", "ZoneColor")
	color.Saturation = 0.15
	color.Contrast = 0.08
	color.Brightness = 0.02

	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.7
	clouds.Parent = terrain

	-- grama animada (pcall: algumas versões só deixam ligar no Studio)
	pcall(function()
		terrain.Decoration = true
	end)
	terrain.WaterColor = Color3.fromRGB(40, 140, 170)
	terrain.WaterTransparency = 0.6
	terrain.WaterWaveSize = 0.1
	terrain.WaterReflectance = 0.6
end

local function buildTerrain()
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(125, 115, 105))
	terrain:SetMaterialColor(M.Snow, Color3.fromRGB(240, 245, 255))
	terrain:SetMaterialColor(M.Cobblestone, Color3.fromRGB(150, 140, 125))
	terrain:SetMaterialColor(M.Pavement, Color3.fromRGB(185, 178, 165))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(220, 200, 150))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(95, 95, 105))
	terrain:SetMaterialColor(M.CrackedLava, Color3.fromRGB(255, 90, 20))
	terrain:SetMaterialColor(M.Glacier, Color3.fromRGB(170, 220, 245))
	terrain:SetMaterialColor(M.Ice, Color3.fromRGB(190, 230, 250))
	terrain:SetMaterialColor(M.Basalt, Color3.fromRGB(55, 48, 48))

	for zone = 1, LAST_ZONE do
		local theme = getTheme(zone)
		terrain:SetMaterialColor(theme.Ground, theme.Color)
	end
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(85, 160, 70))

	-- Relevo natural com ruído (morros, vales e transições irregulares entre mundos)
	buildHeightmap()

	-- Recursos especiais de cada zona (lagos, lava, rochas)
	for zone = 1, LAST_ZONE do
		local theme = getTheme(zone)
		if theme.Terrain then
			theme.Terrain(zone)
		end
	end

	-- Montanhas em volta do mapa
	local count = 70
	for i = 1, count do
		local angle = i / count * math.pi * 2 + rng:NextNumber(-0.03, 0.03)
		local radius = rng:NextNumber(25, 45)
		local distance = EDGE + 25 + rng:NextNumber(0, 25)
		local center = Vector3.new(math.cos(angle) * distance, -5, math.sin(angle) * distance)
		terrain:FillBall(center, radius, M.Rock)
		if radius > 33 then
			terrain:FillBall(center + Vector3.new(0, radius * 0.6, 0), radius * 0.45, M.Snow)
		end
	end

	-- Caminho de pedra da vila até o vulcão
	local length = EDGE
	terrain:FillBlock(CFrame.new(0, 12, -length / 2), Vector3.new(PATH_HALF_WIDTH * 2 + 2, 24, length), M.Air)
	terrain:FillBlock(CFrame.new(0, -1.5, -length / 2), Vector3.new(PATH_HALF_WIDTH * 2, 3, length), M.Cobblestone)

	-- Praça da vila
	terrain:FillBlock(CFrame.new(0, 12, 0), Vector3.new(Config.PlazaRadius * 2 + 4, 24, Config.PlazaRadius * 2 + 4), M.Air)
	terrain:FillCylinder(CFrame.new(0, -1.5, 0), 3, Config.PlazaRadius + 2, M.Grass)
	terrain:FillCylinder(CFrame.new(0, -1.5, 0), 3, Config.PlazaRadius, M.Pavement)
end

-- Casinha de vila: base de pedra, paredes de madeira, telhado de duas águas, janelas acesas
local ROOF_COLORS = { Color3.fromRGB(190, 70, 60), Color3.fromRGB(70, 110, 180), Color3.fromRGB(90, 150, 80), Color3.fromRGB(160, 100, 190) }

local function buildHouse(position, roofColor)
	local ground = groundAt(position.X, position.Z)
	local cf = CFrame.lookAt(Vector3.new(position.X, ground.Y, position.Z), Vector3.new(0, ground.Y, 0))
	local model = group("Casa")
	local wall = Color3.fromRGB(240, 228, 205)
	local wood = Color3.fromRGB(110, 75, 50)
	part({ Size = Vector3.new(13, 4, 11), CFrame = cf * CFrame.new(0, -1.2, 0), Color = Color3.fromRGB(135, 130, 125), Material = M.Cobblestone }, model)
	part({ Size = Vector3.new(12, 7, 10), CFrame = cf * CFrame.new(0, 4.3, 0), Color = wall, Material = M.Plaster }, model)
	-- vigas de madeira nos cantos
	for _, x in ipairs({ -6, 6 }) do
		for _, z in ipairs({ -5, 5 }) do
			part({ Size = Vector3.new(0.6, 7, 0.6), CFrame = cf * CFrame.new(x, 4.3, z), Color = wood, Material = M.Wood }, model)
		end
	end
	-- telhado (duas cunhas formando a cumeeira)
	local roof = shade(roofColor, 0.1)
	-- WedgePart: lado alto fica em +Z, então a da frente fica normal e a de trás gira 180°
	local wedgeA = Instance.new("WedgePart")
	wedgeA.Anchored = true
	wedgeA.Size = Vector3.new(13.4, 4.5, 6)
	wedgeA.CFrame = cf * CFrame.new(0, 10.05, -2.7)
	wedgeA.Color = roof
	wedgeA.Material = M.Slate
	wedgeA.Parent = model
	local wedgeB = wedgeA:Clone()
	wedgeB.CFrame = cf * CFrame.new(0, 10.05, 2.7) * CFrame.Angles(0, math.pi, 0)
	wedgeB.Parent = model
	-- chaminé
	part({ Size = Vector3.new(1.6, 4, 1.6), CFrame = cf * CFrame.new(3.5, 11.5, 2), Color = Color3.fromRGB(150, 80, 60), Material = M.Brick }, model)
	-- porta e janelas (de frente para a fonte)
	part({ Size = Vector3.new(2.4, 4.2, 0.3), CFrame = cf * CFrame.new(0, 2.9, -5.1), Color = wood, Material = M.WoodPlanks }, model)
	for _, x in ipairs({ -3.6, 3.6 }) do
		local window = part({ Size = Vector3.new(2, 1.8, 0.3), CFrame = cf * CFrame.new(x, 4.6, -5.1), Color = Color3.fromRGB(255, 215, 140), Material = M.Neon }, model)
		window.CastShadow = false
		part(decorProps({ Size = Vector3.new(2.4, 0.3, 0.6), CFrame = cf * CFrame.new(x, 3.6, -5.2), Color = wood, Material = M.Wood }), model)
	end
	-- floreira
	part(decorProps({ Size = Vector3.new(2.2, 0.5, 0.7), CFrame = cf * CFrame.new(-3.6, 3.3, -5.5), Color = Color3.fromRGB(230, 80, 110), Material = M.Grass }), model)
end

local function buildVillage()
	-- Fonte no centro
	local fountain = group("Fonte")
	local stone = Color3.fromRGB(200, 195, 185)
	vcyl(Vector3.new(0, 0.75, 0), 1.5, 11, { Color = stone, Material = M.Marble }, fountain)
	vcyl(Vector3.new(0, 1.45, 0), 0.2, 9.6, decorProps({ Color = Color3.fromRGB(70, 170, 230), Material = M.Glass, Transparency = 0.25, Reflectance = 0.2 }), fountain)
	vcyl(Vector3.new(0, 3, 0), 3.5, 1.4, { Color = stone, Material = M.Marble }, fountain)
	vcyl(Vector3.new(0, 4.9, 0), 0.6, 4.5, { Color = stone, Material = M.Marble }, fountain)
	local top = vcyl(Vector3.new(0, 5.25, 0), 0.15, 3.8, decorProps({ Color = Color3.fromRGB(70, 170, 230), Material = M.Glass, Transparency = 0.25 }), fountain)
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = Color3.fromRGB(150, 220, 255)
	sparkle.Parent = top

	-- Postes de luz
	for i = 1, 8 do
		local angle = i / 8 * math.pi * 2 + math.pi / 8
		local r = Config.PlazaRadius - 2
		lantern(Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r), Color3.fromRGB(255, 210, 140), 7)
	end

	-- Barracas de ovos em arco, ao sul da praça (fora do caminho)
	local eggCount = #Config.Eggs
	for index, egg in ipairs(Config.Eggs) do
		local t = (index - 0.5) / eggCount
		local angle = math.rad(35 + t * 110)
		local radius = Config.PlazaRadius + 5
		local position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local ground = groundAt(position.X, position.Z)
		MapBuilder.BuildEggStand(Vector3.new(position.X, ground.Y, position.Z), index, egg)
	end

	-- Casinhas em volta da vila (deixando o caminho livre)
	for i, degrees in ipairs({ 200, 232, 308, 340 }) do
		local angle = math.rad(degrees)
		buildHouse(Vector3.new(math.cos(angle) * 40, 0, math.sin(angle) * 40), ROOF_COLORS[i])
	end

	-- Loja de armas, a oeste da praça
	MapBuilder.BuildWeaponStand(Vector3.new(-(Config.PlazaRadius + 4), 0, -6))

	-- Ponto de nascimento ao sul da fonte
	local spawn = workspace:FindFirstChildOfClass("SpawnLocation") or Instance.new("SpawnLocation")
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(0, 0.2, 10)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Material = M.Marble
	spawn.Color = Color3.fromRGB(230, 225, 215)
	spawn.Parent = workspace
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
end

local function buildGate(z, title, color)
	local model = group("Portao")
	model.Name = "Gate"
	local stone = Color3.fromRGB(140, 135, 130)
	for _, x in ipairs({ -PATH_HALF_WIDTH - 1.5, PATH_HALF_WIDTH + 1.5 }) do
		part({ Size = Vector3.new(2.5, 14, 2.5), Position = Vector3.new(x, 7, z), Color = stone, Material = M.Cobblestone }, model)
		local torch = part(decorProps({ Size = Vector3.one, Position = Vector3.new(x, 14.8, z), Transparency = 1 }), model)
		addFire(torch, 2.5, 6)
		addLight(torch, Color3.fromRGB(255, 160, 70), 18, 1.6)
	end
	part({ Size = Vector3.new(PATH_HALF_WIDTH * 2 + 5.5, 2, 2.5), Position = Vector3.new(0, 13, z), Color = stone, Material = M.Cobblestone }, model)

	local sign = part(decorProps({ Size = Vector3.new(12, 2.6, 0.4), Position = Vector3.new(0, 10.6, z), Color = Color3.fromRGB(90, 60, 40), Material = M.Wood }), model)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Parent = sign
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = title
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = color
		text.TextStrokeTransparency = 0
		text.Parent = gui
	end
	return model
end

-- Barreira mágica em volta de um mundo trancado (anel de painéis brilhantes).
-- O servidor mantém sólida; o cliente abre as dos mundos desbloqueados.
local function buildBarrier(zone, world)
	local folder = mapFolder:FindFirstChild("Barriers")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Barriers"
		folder.Parent = mapFolder
	end
	local ring = Instance.new("Model")
	ring.Name = "Barrier_" .. zone
	ring:SetAttribute("World", zone)
	local radius = world.Inner
	local segments = math.max(24, math.floor(2 * math.pi * radius / 12))
	local width = 2 * math.pi * radius / segments + 0.6
	for i = 1, segments do
		local angle = (i / segments) * math.pi * 2
		local position = Vector3.new(math.cos(angle) * radius, 10, math.sin(angle) * radius)
		local wall = Instance.new("Part")
		wall.Anchored = true
		wall.Size = Vector3.new(width, 34, 1)
		wall.CFrame = CFrame.lookAt(position, Vector3.new(0, 10, 0))
		wall.Material = M.ForceField
		wall.Color = world.Color
		wall.Transparency = 0.3
		wall.CanQuery = false
		wall.CanTouch = false
		wall.CastShadow = false
		wall.Parent = ring
	end
	ring.Parent = folder
end

-- Barraca de ovo: balcão, ovo grande brilhando e placa com as chances
function MapBuilder.BuildEggStand(position, index, egg)
	local model = group("EggStand")
	model.Name = "EggStand_" .. index
	model:SetAttribute("EggIndex", index)
	local cf = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
	local wood = Color3.fromRGB(120, 80, 50)
	part({ Size = Vector3.new(5, 1.2, 5), CFrame = cf * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(200, 195, 185), Material = M.Marble }, model)
	part({ Size = Vector3.new(4, 0.4, 4), CFrame = cf * CFrame.new(0, 1.4, 0), Color = egg.Color, Material = M.Neon, Transparency = 0.4 }, model)
	-- telhadinho
	for _, x in ipairs({ -2.1, 2.1 }) do
		part({ Size = Vector3.new(0.4, 6.5, 0.4), CFrame = cf * CFrame.new(x, 3.25, 2), Color = wood, Material = M.Wood }, model)
	end
	part({ Size = Vector3.new(5.4, 0.4, 3), CFrame = cf * CFrame.new(0, 6.6, 1.1) * CFrame.Angles(-0.35, 0, 0), Color = egg.Color:Lerp(Color3.new(1, 1, 1), 0.3), Material = M.SmoothPlastic }, model)
	-- o ovo
	local eggPart = Instance.new("Part")
	eggPart.Name = "Egg"
	eggPart.Shape = Enum.PartType.Ball
	eggPart.Size = Vector3.new(2.6, 2.6, 2.6)
	eggPart.CFrame = cf * CFrame.new(0, 3.2, 0)
	eggPart.Color = egg.Color
	eggPart.Material = M.SmoothPlastic
	eggPart.Anchored = true
	eggPart.Parent = model
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(0.85, 1.1, 0.85)
	mesh.Parent = eggPart
	addLight(eggPart, egg.Color, 12, 1)
	local sparkles = Instance.new("Sparkles")
	sparkles.SparkleColor = egg.Color
	sparkles.Parent = eggPart

	-- Placa de chances (precisa aparecer antes da compra)
	local board = Instance.new("BillboardGui")
	board.Name = "Odds"
	board.Size = UDim2.fromScale(5.5, 4.6)
	board.StudsOffset = Vector3.new(0, 4.4, 0)
	board.MaxDistance = 28
	board.LightInfluence = 0
	board.Parent = eggPart
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
	frame.BackgroundTransparency = 0.15
	frame.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.08, 0)
	corner.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.04, 0)
	padding.PaddingBottom = UDim.new(0.04, 0)
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(1, 0.18)
	title.BackgroundTransparency = 1
	title.Text = egg.Name .. " · " .. Config.FormatNumber(egg.Price)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBlack
	title.TextColor3 = egg.Color
	title.LayoutOrder = 0
	title.Parent = frame
	local chances = Config.GetEggChances(false)
	for rarity, info in ipairs(Config.Rarities) do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. rarity
		row.Size = UDim2.fromScale(1, 0.13)
		row.BackgroundTransparency = 1
		row.TextScaled = true
		row.Font = Enum.Font.GothamBold
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = info.Color
		row.RichText = true
		row.Text = egg.Pets[rarity] .. "  <font color=\"#FFFFFF\">" .. Config.FormatChance(chances[rarity]) .. "</font>"
		row.LayoutOrder = rarity
		row.Parent = frame
	end
	return model
end

-- Loja de armas: balcão com espadas em exposição e um ProximityPrompt
function MapBuilder.BuildWeaponStand(position)
	local ground = groundAt(position.X, position.Z)
	position = Vector3.new(position.X, ground.Y, position.Z)
	local model = group("WeaponShop")
	model.Name = "WeaponShop"
	local cf = CFrame.lookAt(position, Vector3.new(0, position.Y, position.Z))
	local wood = Color3.fromRGB(120, 80, 50)
	part({ Size = Vector3.new(8, 3, 3), CFrame = cf * CFrame.new(0, 1.5, 0), Color = wood, Material = M.WoodPlanks }, model)
	part({ Size = Vector3.new(8.4, 0.3, 3.4), CFrame = cf * CFrame.new(0, 3.1, 0), Color = Color3.fromRGB(90, 60, 40), Material = M.Wood }, model)
	for _, x in ipairs({ -3.8, 3.8 }) do
		part({ Size = Vector3.new(0.5, 8, 0.5), CFrame = cf * CFrame.new(x, 4, 1.4), Color = wood, Material = M.Wood }, model)
	end
	-- toldo listrado
	for i = 0, 5 do
		local color = (i % 2 == 0) and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(250, 245, 235)
		part({ Size = Vector3.new(1.4, 0.3, 4), CFrame = cf * CFrame.new(-3.5 + i * 1.4, 7.9, 0.4) * CFrame.Angles(-0.3, 0, 0), Color = color }, model)
	end
	-- espadas em exposição
	for i = 1, 3 do
		local weapon = Config.Weapons[i + 1]
		part(decorProps({ Size = Vector3.new(0.3, 2.6, 0.12), CFrame = cf * CFrame.new(-2 + (i - 1) * 2, 4.6, 1.2), Color = weapon.Color, Material = weapon.Material }), model)
		part(decorProps({ Size = Vector3.new(1, 0.2, 0.3), CFrame = cf * CFrame.new(-2 + (i - 1) * 2, 3.4, 1.2), Color = Color3.fromRGB(70, 50, 35) }), model)
	end
	local anchor = part({ Size = Vector3.new(1, 1, 1), CFrame = cf * CFrame.new(0, 3.8, -1), Transparency = 1, CanCollide = false }, model)
	anchor.Name = "PromptAnchor"
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenWeapons"
	prompt.ActionText = "Ver armas"
	prompt.ObjectText = "Ferreiro"
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	return model
end

function MapBuilder.Build()
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	mapFolder.Parent = workspace
	overlapParams.FilterDescendantsInstances = { mapFolder }

	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	setupLighting()
	loadStoreAssets()
	buildTerrain()
	buildVillage()

	-- Postes iluminando o caminho, com a cor de cada mundo
	for z = 28, EDGE - 10, 26 do
		local zone = math.clamp(Config.GetZoneAt(z), 1, LAST_ZONE)
		local nearGate = math.abs(z - Config.Worlds[zone].Inner) < 6
		if not nearGate then
			for _, x in ipairs({ -(PATH_HALF_WIDTH + 2), PATH_HALF_WIDTH + 2 }) do
				local ground = groundAt(x, -z)
				lantern(Vector3.new(x, ground.Y, -z), Config.Worlds[zone].Color:Lerp(Color3.fromRGB(255, 220, 150), 0.5), 6)
			end
		end
	end

	for zone, world in ipairs(Config.Worlds) do
		local gate = buildGate(-world.Inner, world.Name, world.Color)
		gate:SetAttribute("World", zone)
		if zone > 1 then
			buildBarrier(zone, world)
		end
	end

	for zone = 1, LAST_ZONE do
		local theme = getTheme(zone)
		if theme.Decorate then
			theme.Decorate(zone)
		end
	end
end

return MapBuilder
