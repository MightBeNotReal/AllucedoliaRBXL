local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ss = game:GetService("ServerStorage")

local _walkState = require(sss.MovementServer.WalkStateManager)
local _injuries = require(sss.InjuryServer.InjuryModule)

local _checker = require(rs.ActionChecker)

local _config = require(sss.ServerConfig)

local pickUpAble = { "WalkieTalkie", "Flashlight" }

local playerIndex = 0
pl.PlayerAdded:Connect(function(player)
	local data = script.PlayerData:Clone()
	data.Parent = player

	playerIndex += 1
	require(data).PlayerIndex = playerIndex

	_walkState.newStateData(player)

	player.CharacterAdded:Connect(function(character)
		local humanoid = character.Humanoid
		humanoid.WalkSpeed = 15

		if _walkState.SpeedDebuffs[player] then
			for i, _ in pairs(_walkState.SpeedDebuffs[player]) do
				_walkState.RemoveAdditionalSpeed(player, i)
			end
		end

		task.spawn(function()
			_walkState.PrepareRagdoll(player)
			print("Constructed ragdoll joints for ".. character.Name)
		end)

		task.spawn(function()
			_injuries.newConsciousnessData(player, _config.DefaultMaxConsciousness, _config.ConsciousnessCritThreshold)
			repeat task.wait() until _checker.CurrentBlocks[player]
			for _, v in ipairs(_checker.CurrentBlocks[player]) do _checker.RemoveBlock(player, v.identifier) end
		end)

		local rig = ss.Rigs[require(player.PlayerData).CharacterGender.. "Rig"]:Clone()
		for _, v in ipairs(rig.Welds:GetChildren()) do
			local partToWeldToR = v.Weld.Value
			local partToWeldToC = character:FindFirstChild(partToWeldToR.Name)
			local motor6D = partToWeldToR:FindFirstChild(v.Name)
			local c0 = motor6D.C0
			local newCf = partToWeldToC.CFrame * c0

			if table.find(pickUpAble, v.Name) then
				local record = Instance.new("StringValue", v)
				record.Name = "OwnerUsername"
				record.Value = player.Name

				local brokenRecord = Instance.new("BoolValue", v)
				brokenRecord.Name = "IsBroken"
				brokenRecord.Value = false
			end

			motor6D:Destroy()
			v.CFrame = newCf

			local newMotor6D = Instance.new("Motor6D")
			newMotor6D.Name = v.Name
			newMotor6D.Part0 = partToWeldToC
			newMotor6D.Part1 = v
			newMotor6D.Parent = partToWeldToC

			newMotor6D.C0 = c0

			if v.Name == "Flashlight" or v.Name == "WalkieTalkie" then
				if v.Name == "Flashlight" then
					local flashData = sss.InventoryServer.FlashlightData:Clone()
					flashData.Parent = v

					v.LightsBlock.LightSurface.PlayerToHideFrom = player
					table.insert(require(sss.MapServer.ItemList).MovingLightSurfaces,
						{ v.LightsBlock.LightSurface, v.LightsBlock.Position, nil })
				end

				local gripMotor = rig["Right Arm"]:FindFirstChild(v.Name)
				local addGripMotor = rig["Left Arm"]:FindFirstChild(v.Name)

				local newGripMotor = Instance.new("Motor6D")
				newGripMotor.Enabled = false

				newGripMotor.Name = v.Name
				newGripMotor.Part0 = character["Right Arm"]
				newGripMotor.Part1 = v
				newGripMotor.Parent = character["Right Arm"]

				local additionalGripMotor = Instance.new("Motor6D")
				additionalGripMotor.Enabled = false

				additionalGripMotor.Name = v.Name
				additionalGripMotor.Part0 = character["Left Arm"]
				additionalGripMotor.Part1 = v
				additionalGripMotor.Parent = character["Left Arm"]

				newGripMotor.C0 = gripMotor.C0
				newGripMotor.C1 = gripMotor.C1

				additionalGripMotor.C0 = addGripMotor.C0
				additionalGripMotor.C1 = addGripMotor.C1
			end

			v.Parent = character
			v.Weld:Destroy()
		end

		rig:Destroy()
		humanoid.BreakJointsOnDeath = false
	end)

	player:LoadCharacterAsync()
end)