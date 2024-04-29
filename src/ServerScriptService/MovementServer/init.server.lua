local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local rns = game:GetService("RunService")
local ss = game:GetService("ServerStorage")
local sss = game:GetService("ServerScriptService")
local ts = game:GetService("TweenService")

local MaxStamina = 2500
local StaminaRegen = 3
local sprintModifier = 2

local EarlyExhaustionThreshold = 700
local LateExhaustionThreshold = 300

local sprintingPlayers = {}
local aimingPlayers = {}
local blockedPlayers = {}

local currentDebounces = {}

local appliedHardDamage = {}

local Tables = require(ss:WaitForChild("ThresholdsStorage"))
local ThirstTable = Tables.ThirstThresholds
local HungerTable = Tables.HungerThresholds
local WeightTable = Tables.WeightThresholds

local RandomHelpers = require(ss:WaitForChild("RandomHelpers"))

function GetStaminaCost(Player)
	local baseStaminaCost = 4
	
	local Hunger = Player:WaitForChild("HungerInt").Value
	local Thirst = Player:WaitForChild("ThirstInt").Value
	
	local Weight = Player:WaitForChild("WeightInt").Value

	local modifier = 
		RandomHelpers.GetClosestThreshold(ThirstTable, Thirst) +
		RandomHelpers.GetClosestThreshold(HungerTable, Hunger) +
		RandomHelpers.GetClosestThreshold(WeightTable, Weight)

	baseStaminaCost += modifier
	
	return baseStaminaCost
end

function UpdateStaminaRegen(stamina, player)
	if stamina.Value < LateExhaustionThreshold then
		appliedHardDamage[player.Name] = 
			((LateExhaustionThreshold - stamina.Value) / 175)
	end
end

function GetStaminaRegen(Player)
	local baseStaminaRegen = StaminaRegen
	
	if appliedHardDamage[Player.Name] then
		baseStaminaRegen = math.clamp(baseStaminaRegen - appliedHardDamage[Player.Name], 1, 3)
	end
	
	return baseStaminaRegen
end

pl.PlayerAdded:Connect(function(player)
	local stamina = Instance.new("IntValue", player)
	stamina.Value = MaxStamina
	stamina.Name = "Stamina"
	
	player.CharacterAppearanceLoaded:Connect(function(character)
		for _, v in pairs(character:GetDescendants()) do
			if v:IsA("Accessory") then
				v.Handle.CanQuery = false
				v.Handle.CanCollide = false
			end
		end
	end)

	player.CharacterAdded:Connect(function(character)
		character.Humanoid.WalkSpeed = 16
		
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
		
		stamina.Value = MaxStamina
		
		character.Humanoid.Died:Connect(function()
			character.Humanoid.WalkSpeed = 0
			sprintingPlayers[player.Name] = nil

			rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")
			sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
		end)
	end)
end)

rs.RemoteEvents.Inventory.PDAPullOutEvent.OnServerEvent:Connect(function(player, char)
	if sprintingPlayers[player.Name] then
		sprintingPlayers[player.Name] = nil
		
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
		
		UpdateStaminaRegen(player.Stamina, player)
	end
end)

rs.RemoteEvents.Movement.StopPlayerFromMoving.OnServerEvent:Connect(function(player, state)
	if state and sprintingPlayers[player.Name] then
		sprintingPlayers[player.Name] = nil
		
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
		
		UpdateStaminaRegen(player.Stamina, player)

		rs.RemoteEvents.Movement.MessageClientAboutStopping:FireClient(player, state)
	end
end)

rs.RemoteEvents.Movement.PlayerCameraUpdateEvent.OnServerEvent:Connect(function(_, neck, value)
	if neck == nil or neck.C0 == nil then return end
	ts:Create(neck, TweenInfo.new(0.07), { C0 = value }):Play()
end)

rs.RemoteEvents.Movement.SprintEvent.OnServerEvent:Connect(function(player, state)
	if aimingPlayers[player] or blockedPlayers[player] then return end
	
	local humanoid = player.Character.Humanoid
	local stamina = player.Stamina

	if state == "Began" and humanoid:GetState() ~= Enum.HumanoidStateType.RunningNoPhysics and humanoid.MoveDirection.Magnitude > 0
		and humanoid.MoveDirection:Dot(player.Character:WaitForChild("HumanoidRootPart").CFrame.LookVector) >= 0.6 then
		if humanoid.Health <= 0 then return end
		
		sprintingPlayers[player.Name] = humanoid.WalkSpeed
		humanoid.WalkSpeed = humanoid.WalkSpeed * sprintModifier
		
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, true)
		
	elseif state == "Ended" and sprintingPlayers[player.Name] then
		humanoid.WalkSpeed = sprintingPlayers[player.Name]
		sprintingPlayers[player.Name] = nil
		
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
		
		UpdateStaminaRegen(stamina, player)
	end
	
	while true do
		if player.Character == nil then break end
		
		task.wait()

		if humanoid.MoveDirection:Dot(player.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 and sprintingPlayers[player.Name] then
			humanoid.WalkSpeed = sprintingPlayers[player.Name]
			sprintingPlayers[player.Name] = nil

			rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")
			sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)

			UpdateStaminaRegen(stamina, player)
		end

		if stamina.Value < LateExhaustionThreshold then
			currentDebounces[player.Name] = true

			rs.RemoteEvents.Movement.StaminaExhaustion:FireClient(player, "Late", state, false)
			return

		elseif stamina.Value < EarlyExhaustionThreshold and stamina.Value > LateExhaustionThreshold then
			if currentDebounces[player.Name] then return end
			currentDebounces[player.Name] = true

			rs.RemoteEvents.Movement.StaminaExhaustion:FireClient(player, "Early", state, false)
			return
		end
		
		if not sprintingPlayers[player.Name] then break end
	end
end)

rns.Heartbeat:Connect(function()
	for _, player in pairs(pl:GetChildren()) do
		local staminaCost = GetStaminaCost(player)
		local staminaRegen = GetStaminaRegen(player)
		
		local stamina = player.Stamina
		local name = player.name

		if not sprintingPlayers[name] then
			if stamina.Value > MaxStamina then
				stamina.Value = MaxStamina
			elseif stamina.Value < MaxStamina then
				stamina.Value += staminaRegen
			end
		else
			if stamina.Value >= staminaCost then
				stamina.Value -= staminaCost
			else
				player.Character.Humanoid.WalkSpeed = sprintingPlayers[name]
				sprintingPlayers[name] = nil
				
				rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, player, "Ended")
				sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
				
				UpdateStaminaRegen(stamina, player)
			end
		end
		
		if appliedHardDamage[player.Name] and stamina.Value >= 500 then
			appliedHardDamage[player.Name] -= 0.005
		end
	end
end)

rs.RemoteEvents.Movement.StaminaExhaustion.OnServerEvent:Connect(function(player, state, debounce, Time)
	if debounce then
		currentDebounces[player.Name] = tick() + Time
		rs.RemoteEvents.Movement.StaminaExhaustion:FireClient(player, nil, nil, true, currentDebounces[player.Name])
		
	else
		currentDebounces[player.Name] = nil
		
	end
end)

rs.RemoteEvents.Movement.SoundUpdateEvent.OnServerEvent:Connect(function(player, sound, forced)
	local soundItem = rs.Sounds.Movement:FindFirstChild(sound)
	
	local directory = player.Character:FindFirstChild("PlayedSounds")
	if not directory then
		directory = Instance.new("Folder")
		directory.Name = "PlayedSounds"
		directory.Parent = player.Character
	end
	
	local soundToPlay = soundItem:Clone()
	soundToPlay.Parent = directory
	
	soundToPlay:Play()

	task.wait(soundToPlay.TimeLength)

	soundToPlay:Destroy()
end)

local function StopPlayerFromMoving(player, state)
	if state == true then
		blockedPlayers[player] = true
		if sprintingPlayers[player.Name] == true then
			sprintingPlayers[player.Name] = nil
	
			rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)
			sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)
	
			UpdateStaminaRegen(player.Stamina, player)
		end
	
		player.Character.Humanoid.WalkSpeed = 0
	else
		blockedPlayers[player] = nil

		player.Character.Humanoid.WalkSpeed = 16
	end
end

sss.ServerBindables.StopPlayerFromMoving.Event:Connect(function(player, state)
	StopPlayerFromMoving(player, state)
end)

rs.RemoteEvents.Movement.StopPlayerFromMoving.OnServerEvent:Connect(function(player, state)
	StopPlayerFromMoving(player, state)
end)

sss.ServerBindables.WeaponBeingAimed.Event:Connect(function(player, state)
	aimingPlayers[player] = state
	
	if sprintingPlayers[player.Name] then
		player.Character.Humanoid.WalkSpeed = sprintingPlayers[player.Name]
		sprintingPlayers[player.Name] = nil

		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)
		sss.ServerBindables.FootstepSoundUpdate:Fire(player.Name, false)

		UpdateStaminaRegen(player.Stamina, player)
	end
end)