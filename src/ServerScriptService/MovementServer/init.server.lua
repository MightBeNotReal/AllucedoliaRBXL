local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local ts = game:GetService("TweenService")

local _mobState = require(script.MobStateHandler)
local _walkState = require(script.WalkStateManager)

local _checker = require(rs.ActionChecker)

pl.PlayerAdded:Connect(function(player)
	player.CharacterAppearanceLoaded:Connect(function(character)
		for _, v in pairs(character:GetDescendants()) do
			v:AddTag("Character")

			if v:IsA("Accessory") then
				v.Handle.CanQuery = false
				v.Handle.CanCollide = false
			end
		end

		local hum: Humanoid = character.Humanoid
		local hrp = character.HumanoidRootPart

		hrp.CanQuery = false
		hrp.CanCollide = false
		hrp.CanTouch = false

		local lastDir = 0
		hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			local backDir = hrp.CFrame:VectorToObjectSpace(hum.MoveDirection)
			local backwards = false

			if backDir.Z > 0.34 then
				backwards = true
				_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", -6)
			else _walkState.RemoveAdditionalSpeed(player, "MovingBackwards") end

			local sideDebuff = -4
			if backwards then sideDebuff = -2 end

			local sideDir = hum.MoveDirection:Dot(hrp.CFrame.RightVector)
			if sideDir > 0.5 or sideDir < -0.5 then
				_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuff)
			else _walkState.RemoveAdditionalSpeed(player, "SideMovement") end

			local dir = hum.MoveDirection:Dot(hrp.CFrame.LookVector)
			local diff = lastDir - dir

			lastDir = dir
			if math.abs(diff) > 0.06 then
				_walkState.ChangeAdditionalSpeed(player, "RapidTurn", -2)
				local walkSpeedTweenValue = Instance.new("NumberValue")
				walkSpeedTweenValue.Value = -2

				ts:Create(walkSpeedTweenValue, TweenInfo.new(1.5), { Value = 0 }):Play()

				local changeConnect;
				changeConnect = walkSpeedTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "RapidTurn", walkSpeedTweenValue.Value)
					if walkSpeedTweenValue.Value == 0 then
						changeConnect:Disconnect()
						walkSpeedTweenValue:Destroy()

						_walkState.RemoveAdditionalSpeed(player, "RapidTurn")
					end
				end)
			end
		end)
	end)
end)

-- TODO: also add crouching button
rs.RemoteEvents.Movement.CharacterAnimationRequest.OnServerEvent:Connect(function(player, values)
	if not player.Character then return end
	local neck = player.Character:FindFirstChild("Neck", true)

	neck.C0 = values["C0"]
end)

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, message, control)
	local humanoid = player.Character.Humanoid
	if humanoid:GetState() == Enum.HumanoidStateType.RunningNoPhysics then return end

	if control.owner == "SPRINT" then
		if message == "Began" then
                        if _checker.IsBlockedExcept(player, 2, "Crouching") then return end
			if humanoid.MoveDirection.Magnitude <= 0 or 
				humanoid.MoveDirection:Dot(player.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 then return end
			-- TODO: I need an action check
			if _mobState.Stamina(player) <= 0 then return end

			_walkState.UpdateRunningState(player)
			rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Began")

		else
			if _walkState.GetWalkState(player) == _walkState.SpeedState.Walking then return end

			_walkState.UpdateRunningState(player)
			rs.RemoteEvents.Movement.BobbleEvent:FireClient(player, "Ended")

		end
	elseif control.owner == "CROUCH" then
                if _checker.IsBlockedExcept(player, 2, "Crouching") then return end
		              _walkState.UpdateCrouchingState(player)
	end
end)
