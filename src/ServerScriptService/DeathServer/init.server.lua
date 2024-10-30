local sss = game:GetService("ServerScriptService")
local dss = game:GetService("DataStoreService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _walkState = require(sss.MovementServer.WalkStateManager)
local _injuries = require(sss.InjuryServer.InjuryModule)

local base_key_data = {
	["INTERACT"] = "F",
	["ALT_INTERACT"] = "Q",
	["PDA"] = "Q",
	["RELOAD"] = "R",
	["SAFETY_KEY"] = "V",
	["INSPECT"] = "K",
	["UNJAM"] = "MouseMiddleButton",
	["PRIMARY_SLOT"] = "One",
	["SECONDARY_SLOT"] = "Two",
	["SPRINT"] = "LeftShift",
	["RADIO"] = "Y",
	["FLASHLIGHT"] = "T"
}

pl.PlayerAdded:Connect(function(player)
	_walkState.newStateData(player)

	local data = script.PlayerData:Clone()
	data.Parent = player

	player.CharacterAdded:Connect(function(character)
		local humanoid = character.Humanoid
		humanoid.WalkSpeed = 0

		local causeOfDeath = Instance.new("StringValue", character)
		causeOfDeath.Name = "CauseOfDeath"
		causeOfDeath.Value = "Unknown"

		humanoid.BreakJointsOnDeath = false
		humanoid.Died:Once(function()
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

rs.RemoteEvents.Death.PassRandomKeyData.OnServerInvoke = function(player): Enum.KeyCode
	local allActions = {}
	for i, _ in base_key_data do
		table.insert(allActions, i)
	end

	local randomAction = allActions[math.random(1, #allActions)]
	local keyStore = dss:GetDataStore("KeyData".. player.UserId)
	
	local getState, key = pcall(function()
		return keyStore:GetAsync(randomAction)
	end)
	if not getState or key == nil then
		return Enum.KeyCode[base_key_data[randomAction]]
	else return Enum.KeyCode[key] end
end

rs.RemoteEvents.Death.PassKeyData.OnServerInvoke = function(player, action): Enum.KeyCode
	local keyStore = dss:GetDataStore("KeyData".. player.UserId)
	local getState, key = pcall(function()
		return keyStore:GetAsync(action)
	end)
	if not getState or key == nil then
		return Enum.KeyCode[base_key_data[action]]
	else return Enum.KeyCode[key] end
end

rs.RemoteEvents.Death.ChangeKeyData.OnServerInvoke = function(player, action, key): ()
	local keyStore = dss:GetDataStore("KeyData".. player.UserId)
	local setState, warnMessage = pcall(function()
		keyStore:SetAsync(action, key)
	end)
	if not setState then warn(warnMessage) end
end

rs.RemoteEvents.Death.PlayerLoadedIn.OnServerEvent:Connect(function(player)
	_walkState.ChangeWalkSpeed(player, 16)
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