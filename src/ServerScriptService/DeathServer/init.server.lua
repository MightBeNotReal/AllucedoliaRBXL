local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _walkState = require(sss.MovementServer.WalkStateManager)
local _injuries = require(sss.InjuryServer.InjuryModule)

pl.PlayerAdded:Connect(function(player)
	local data = script.PlayerData:Clone()
	data.Parent = player

	player.CharacterAdded:Connect(function(character)
		local humanoid = character.Humanoid
		humanoid.WalkSpeed = 0

		local causeOfDeath = Instance.new("StringValue", character)
		causeOfDeath.Name = "CauseOfDeath"
		causeOfDeath.Value = "Unknown"

		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Connect(function()
			for _, v in player.InHand:GetChildren() do
				v.Parent = workspace
				if v:IsA("Model") then
					v:SetPrimaryPartCFrame(character.HumanoidRootPart.CFrame + Vector3.new(0, 2, 0))
				else
					v.CFrame = character.HumanoidRootPart.CFrame + Vector3.new(0, 2, 0)
				end
			end
			for _, v in player.Inventory:GetChildren() do
				v.Parent = workspace
				if v:IsA("Model") then
					v:SetPrimaryPartCFrame(character.HumanoidRootPart.CFrame + Vector3.new(0, 2, 0))
				else
					v.CFrame = character.HumanoidRootPart.CFrame + Vector3.new(0, 2, 0)
				end
			end
			
			character.Leg1.Bornal.CanCollide = false
			character.Leg2.Coldre.CanCollide = false

			local tool = character:FindFirstChildOfClass("Tool")
			if tool then tool:Destroy() end
	
		    _injuries.BodyFallSound(player)

			for _, joint in pairs(character:GetDescendants()) do
				if joint:IsA('Motor6D') then
					character.Torso:ApplyImpulse(Vector3.new(math.random(0, 15), 25, math.random(0, 15)))
	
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

rs.RemoteEvents.Death.PlayerLoadedIn.OnServerEvent:Connect(function(player)
	_walkState.ChangeWalkSpeed(player, 16)
end)

rs.RemoteEvents.Death.DeathAnimationPlayed.OnServerEvent:Connect(function(player)
	player.Character.Archivable = false

	local char = player.Character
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