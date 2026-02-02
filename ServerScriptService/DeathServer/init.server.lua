local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ss = game:GetService("ServerStorage")

local _walkState = require(sss.MovementServer.WalkStateManager)
--local _injuries = require(sss.InjuryServer.InjuryModule)

local playerIndex = 0
pl.PlayerAdded:Connect(function(player)
	local data = script.PlayerData:Clone()
	data.Parent = player

	playerIndex += 1
	require(data).PlayerIndex = playerIndex

	_walkState.newStateData(player)

	player.CharacterAdded:Connect(function(character)
		local humanoid = character.Humanoid
		humanoid.WalkSpeed = 16

		local rig = ss.Rigs[require(data).CharacterGender.. "Rig"]:Clone()
		for _, v in ipairs(rig.Welds:GetChildren()) do
			local partToWeldToR = v.Weld.Value
			local partToWeldToC = character:FindFirstChild(partToWeldToR.Name)
			local motor6D = partToWeldToR:FindFirstChild(v.Name)
			local c0 = motor6D.C0
			local newCf = partToWeldToC.CFrame * c0

			motor6D:Destroy()
			v.CFrame = newCf

			local newMotor6D = Instance.new("Motor6D")
			newMotor6D.Name = v.Name
			newMotor6D.Part0 = partToWeldToC
			newMotor6D.Part1 = v
			newMotor6D.Parent = partToWeldToC

			newMotor6D.C0 = c0

			if v.Name == "Flashlight" then
				local flashData = sss.InventoryServer.FlashlightData:Clone()
				flashData.Parent = v

				v.LightsBlock.LightSurface.PlayerToHideFrom = player

				local gripMotor = rig["Right Arm"]:FindFirstChild("Flashlight")

				local newGripMotor = Instance.new("Motor6D")
				newGripMotor.Enabled = false

				newGripMotor.Name = v.Name
				newGripMotor.Part0 = character["Right Arm"]
				newGripMotor.Part1 = v
				newGripMotor.Parent = character["Right Arm"]

				newGripMotor.C0 = gripMotor.C0
			end

			v.Parent = character
			v.Weld.Value = partToWeldToC
		end

		rig:Destroy()

		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Once(function()
			character.Torso:ApplyImpulse(Vector3.new(math.random(-100, 100), 250, math.random(-100, 100)))
			for _, joint in pairs(character:GetDescendants()) do
				if joint:IsA('Motor6D') then
					local socket = Instance.new('BallSocketConstraint')
					local a1 = Instance.new('Attachment')
					local a2 = Instance.new('Attachment')
					a1.Parent = joint.Part0
					a2.Parent = joint.Part1

					socket.Parent = joint.Parent

					socket.Attachment0 = a1
					socket.Attachment1 = a2

					a1.CFrame = joint.C0
					a2.CFrame = joint.C1

					socket.LimitsEnabled = true
					socket.TwistLimitsEnabled = true

					joint:Destroy()
				end
			end
		end)
	end)

	player:LoadCharacter()
end)

rs.RemoteEvents.Death.DeathAnimationPlayed.OnServerEvent:Connect(function(player)
	local char = player.Character

	player.Character.Archivable = false
	player.Character = nil

	char.Parent = workspace.Corpses

	player:LoadCharacter()	

	task.delay(4, function() _walkState.ChangeWalkSpeed(player, 16) end) --! TEMPORARY, REMOVE WHEN LOAD IN ANIMATION IS DONE

	if char.Head:FindFirstChild("Information") then
		local info = char.Head.Information
		for _, v in info:GetDescendants() do
			if v:IsA("Frame") and v.BackgroundTransparency ~= 1 then
				ts:Create(v, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
			elseif v:IsA("UIStroke") then
				ts:Create(v, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.In), { Transparency = 1 }):Play()
			elseif v:IsA("TextLabel") then
				ts:Create(v, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
			end
		end

		task.delay(3, function() info:Destroy() end)

	end
end)