-- Mundos: desbloquear com moedas, teleportar e impedir entrada em mundos trancados.
-- As barreiras mágicas (Map > Barriers) ficam sólidas no servidor; o cliente
-- abre só as dos mundos que o jogador já desbloqueou.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local WorldService = {}

local DataService
local notifyRemote
local lastTeleport = {}

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }

local function groundAt(x, z)
	local result = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainParams)
	return result and result.Position.Y or 0
end

-- Ponto de chegada de cada mundo: no caminho de pedra, logo depois do portão
function WorldService.GetSpawnPoint(index)
	if index == 0 then
		return Vector3.new(0, 4, 10)
	end
	local z = -(Config.Worlds[index].Inner + 6)
	return Vector3.new(0, groundAt(0, z) + 4, z)
end

local function moveTo(player, position)
	local character = player.Character
	if character and character.PrimaryPart then
		character:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.pi, 0))
	end
end

local function unlock(player, index)
	local profile = DataService.Get(player)
	local world = type(index) == "number" and Config.Worlds[index]
	if not profile or not world then
		return false, "Mundo inválido."
	end
	if index <= profile.Worlds then
		return false, "Você já desbloqueou esse mundo."
	end
	if index ~= profile.Worlds + 1 then
		return false, "Desbloqueie " .. Config.Worlds[profile.Worlds + 1].Name .. " antes."
	end
	if profile.Coins < world.Price then
		return false, "Você precisa de " .. Config.FormatNumber(world.Price) .. " moedas."
	end
	DataService.Increment(player, "Coins", -world.Price)
	DataService.Set(player, "Worlds", index)
	task.spawn(DataService.Save, player)
	return true, world.Name .. " desbloqueado!"
end

local function teleport(player, index)
	local profile = DataService.Get(player)
	if not profile or type(index) ~= "number" or index < 0 or index > profile.Worlds or index % 1 ~= 0 then
		return false, "Mundo trancado."
	end
	local now = os.clock()
	if lastTeleport[player] and now - lastTeleport[player] < 2 then
		return false, "Espere um pouco."
	end
	lastTeleport[player] = now
	moveTo(player, WorldService.GetSpawnPoint(index))
	return true, ""
end

-- Se alguém entrar num mundo trancado (pulando a barreira, por exemplo), volta para a borda
local function guardLoop()
	while true do
		task.wait(0.5)
		for _, player in ipairs(Players:GetPlayers()) do
			local profile = DataService.Get(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if profile and root then
				local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
				local zone = Config.GetZoneAt(flat.Magnitude)
				if zone > profile.Worlds and flat.Magnitude > 1 then
					local locked = Config.Worlds[profile.Worlds + 1]
					local safe = flat.Unit * (locked.Inner - 5)
					moveTo(player, Vector3.new(safe.X, groundAt(safe.X, safe.Z) + 4, safe.Z))
					notifyRemote:FireClient(player, "🔒 Desbloqueie " .. locked.Name .. " no menu Mundos.")
				end
			end
		end
	end
end

function WorldService.Start(services, remotes)
	DataService = services.DataService
	notifyRemote = remotes.Notify

	remotes.WorldAction.OnServerInvoke = function(player, action, index)
		if action == "unlock" then
			return unlock(player, index)
		elseif action == "teleport" then
			return teleport(player, index)
		end
		return false, "Ação inválida."
	end

	Players.PlayerRemoving:Connect(function(player)
		lastTeleport[player] = nil
	end)

	task.spawn(guardLoop)
end

return WorldService
