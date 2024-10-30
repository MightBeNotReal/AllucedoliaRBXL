local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local ts = game:GetService("TweenService")

local _mobState = require(script.MobStateHandler)
local _walkState = require(script.WalkStateManager)

local MaxStamina = 2500

pl.PlayerAdded:Connect(function(player)
	local stamina = Instance.new("IntValue", player)
	stamina.Value = MaxStamina
	stamina.Name = "Stamina"
	
	player.CharacterAppearanceLoaded:Connect(function(character)
		_walkState.ChangeWalkSpeed(player, 16)
		stamina.Value = MaxStamina

		for _, v in pairs(character:GetDescendants()) do
			v:AddTag("Character")

			if v:IsA("Accessory") then
				v.Handle.CanQuery = false
				v.Handle.CanCollide = false
			end
		end

		character.HumanoidRootPart.CanQuery = false
		character.HumanoidRootPart.CanCollide = false
		character.HumanoidRootPart.CanTouch = false

		character.Humanoid.Died:Once(function() _walkState.ChangeWalkSpeed(player, 0) end)
	end)
end)

rs.RemoteEvents.Movement.PlayerCameraUpdateEvent.OnServerEvent:Connect(function(_, neck, value, tween)
	if neck == nil or value == nil then return end

	if tween then
		ts:Create(neck, TweenInfo.new(0.13, Enum.EasingStyle.Linear), { C0 = value }):Play()
	else neck.C0 = value end
end)

rs.RemoteEvents.Movement.SprintEvent.OnServerEvent:Connect(function(player, state)
	local humanoid = player.Character.Humanoid

	if state == "Began" and humanoid:GetState() ~= Enum.HumanoidStateType.RunningNoPhysics and humanoid.MoveDirection.Magnitude > 0
		and humanoid.MoveDirection:Dot(player.Character:WaitForChild("HumanoidRootPart").CFrame.LookVector) >= 0.6 then
		if _mobState.Stamina(player) <= 0 then return end

		local item = player.InHand:FindFirstChildOfClass("Model")
		if item and item:FindFirstChild("Data") then
			if require(item.Data).Softblocked then return end
		end

		_walkState.UpdateRunningState(player)
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)
		
	elseif state == "Ended" then
		if _walkState.GetWalkState(player) == _walkState.SpeedState.Walking then return end

		_walkState.UpdateRunningState(player)
		rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, state)

	end
end)