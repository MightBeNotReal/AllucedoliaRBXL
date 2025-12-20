local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local ts = game:GetService("TweenService")
local is = game:GetService("InsertService")

local _mobState = require(script.MobStateHandler)
local _walkState = require(script.WalkStateManager)

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _audio = require(sss.AudioEngine)

local serverConfig = require(sss.ServerConfig)

local fakePlayerParts = {}
local playerForgivenessBuffer = {}

local latestCframes = {}
local latestWalkspeeds = {}
local lastTimeReplicated = {}

local movementReplicator = rs.RemoteEvents.Movement.MovementReplicator

local maxAccessSizes = serverConfig.AccessoriesMaxSize
pl.PlayerAdded:Connect(function(player)
	playerForgivenessBuffer[player] = 20

	lastTimeReplicated[player] = tick()
	latestWalkspeeds[player] = 16

	player.CharacterAppearanceLoaded:Connect(function(character)
		for _, v in pairs(character:GetDescendants()) do
			if v:IsA("BasePart") then v:AddTag("Character") end
			if v:IsA("Accessory") then
				local part = v.Handle

				task.spawn(function()
					local partToCheck = is:CreateMeshPartAsync(part:FindFirstChildOfClass("SpecialMesh").MeshId,
					Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.RenderFidelity.Performance)
					local size = partToCheck.MeshSize

					if size.X > maxAccessSizes.X
					or size.Y > maxAccessSizes.Y
					or size.Z > maxAccessSizes.Z then
						warn(v.Name.. " hasn't passed size checks, removing")
						v:Destroy()
					else
						v.Handle.CanQuery = false
						v.Handle.CanCollide = false
						v.Handle.CanTouch = false
					end

					partToCheck:Destroy()
				end)
			end
		end

		local hum: Humanoid = character.Humanoid
		local hrp: BasePart = character.HumanoidRootPart

		hrp.CanQuery = false
		hrp.CanCollide = false
		hrp.CanTouch = false

		local playerToPlayerHitbox = Instance.new("Part")
		playerToPlayerHitbox.CollisionGroup = "Character"
		playerToPlayerHitbox.Size = Vector3.new(4.5, 5, 1.5)
		playerToPlayerHitbox.CanQuery = false
		playerToPlayerHitbox.CanTouch = false
		playerToPlayerHitbox.AudioCanCollide = false
		playerToPlayerHitbox.Transparency = 1
		playerToPlayerHitbox.Anchored = true
		playerToPlayerHitbox.Name = player.Name.. "CharacterBox"

		fakePlayerParts[player] = playerToPlayerHitbox

		local changeConnect;
		local sideChangeConnect;
		local backwardsChangeConnect;
		local fellDownConnect;

		local sideDebuffTweenValue = Instance.new("NumberValue")
		sideDebuffTweenValue.Value = 0

		local backwardsDebuffTween = Instance.new("NumberValue")
		backwardsDebuffTween.Value = 0

		local walkSpeedTweenValue = Instance.new("NumberValue")
		walkSpeedTweenValue.Value = 0

		local fellDownTweenValue = Instance.new("NumberValue")
		fellDownTweenValue.Value = 0

		local lastDir = 0
		local movDirConnect;
		movDirConnect = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			local backDir = hrp.CFrame:VectorToObjectSpace(hum.MoveDirection)
			local backwards = false

			local walkData = _walkState.GetWalkStateData(player)
			if backDir.Z > 0.34 then
				backwards = true
				local debuff = -6
				if walkData.IsCrouched.value then debuff = -2.5 end

				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end 
				ts:Create(backwardsDebuffTween, TweenInfo.new(1.5), { Value = debuff }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == debuff then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			else
				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end 
				ts:Create(backwardsDebuffTween, TweenInfo.new(1.5), { Value = 0 }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == 0 then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			end

			local sideDebuff = -6
			if backwards or walkData.IsCrouched.value then sideDebuff = -3 end

			local sideDir = hum.MoveDirection:Dot(hrp.CFrame.RightVector)
			if sideDir > 0.5 or sideDir < -0.5 then
				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(1.5), { Value = sideDebuff }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == sideDebuff then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			else
				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(1.5), { Value = 0 }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == 0 then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			end

			local dir = hum.MoveDirection:Dot(hrp.CFrame.LookVector)
			local diff = lastDir - dir

			lastDir = dir
			if math.abs(diff) > 0.06 then
				_walkState.ChangeAdditionalSpeed(player, "RapidTurn", -2)
				walkSpeedTweenValue.Value = -2

				ts:Create(walkSpeedTweenValue, TweenInfo.new(1.5), { Value = 0 }):Play()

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

		local stateChangedConnect;
		local lastPosition = hrp.Position;

		local ihatecheaters;
		stateChangedConnect = hum.StateChanged:Connect(function(old, new)
			if new == Enum.HumanoidStateType.Freefall then
				ihatecheaters = task.spawn(function()
					task.wait(serverConfig.FreeFallTimeLimit)
					warn(player.Name.. " exceeded the time limit for freefalling. No replication penalty authorised.")
				end)
			end

			if old == Enum.HumanoidStateType.Freefall then
				task.cancel(ihatecheaters)

				local curPosition = hrp.Position
				local diff = (curPosition - lastPosition).Magnitude

				if diff > 2.4 then
					_audio.playOnce(rs.Sounds.Movement.JustSounds, "FallDown", hrp, 1.2)
					task.delay(0.4, function()
						_audio.playOnce(rs.Sounds.Movement.JustSounds, "Movement", hrp, 0.7)
					end)

					if _walkState.IsRunning(player) then 
						_walkState.UpdateRunningState(player)
						_walkState.AddDebounce(player, 2)
					end

					_binder.tellSomething("FellDown", player)

					_walkState.ChangeAdditionalSpeed(player, "FellDown", -6)
					fellDownTweenValue.Value = -6

					ts:Create(fellDownTweenValue, TweenInfo.new(2), { Value = 0 }):Play()

					fellDownConnect = fellDownTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
						_walkState.ChangeAdditionalSpeed(player, "FellDown", fellDownTweenValue.Value)
						if fellDownTweenValue.Value == 0 then
							fellDownConnect:Disconnect()
							fellDownTweenValue:Destroy()

							_walkState.RemoveAdditionalSpeed(player, "FellDown")
						end
					end)
				end
			else
				lastPosition = hrp.Position
			end
		end)

		local theInevitable;
		local charDestroyal;
		charDestroyal = character.Destroying:Once(function()
			fakePlayerParts[player]:Destroy()
			fakePlayerParts[player] = nil

			movDirConnect:Disconnect()
			stateChangedConnect:Disconnect()
			theInevitable:Disconnect()

			sideDebuffTweenValue:Destroy()
			walkSpeedTweenValue:Destroy()
			backwardsDebuffTween:Destroy()
			fellDownTweenValue:Destroy()

			if changeConnect then changeConnect:Disconnect() end
			if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
			if sideChangeConnect then sideChangeConnect:Disconnect() end
			if fellDownConnect then fellDownConnect:Disconnect() end
		end)

		theInevitable = hum.Died:Once(function()
			fakePlayerParts[player]:Destroy()
			fakePlayerParts[player] = nil

			charDestroyal:Disconnect()
			movDirConnect:Disconnect()
			stateChangedConnect:Disconnect()

			sideDebuffTweenValue:Destroy()
			walkSpeedTweenValue:Destroy()
			backwardsDebuffTween:Destroy()
			fellDownTweenValue:Destroy()

			if changeConnect then changeConnect:Disconnect() end
			if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
			if sideChangeConnect then sideChangeConnect:Disconnect() end
			if fellDownConnect then fellDownConnect:Disconnect() end
		end)
	end)
end)

pl.PlayerRemoving:Connect(function(player)
	if fakePlayerParts[player] then fakePlayerParts[player]:Destroy() end
	fakePlayerParts[player] = nil

	playerForgivenessBuffer[player] = nil

	latestCframes[player] = nil
	lastTimeReplicated[player] = nil
	latestWalkspeeds[player] = nil
end)

local playerForgivenessAmount = serverConfig.PlayerForgivenessAmount
local walkSpeedForgiveness = serverConfig.WalkSpeedDiffForgiveness

rns.Heartbeat:Connect(function(deltaTime)
	for rplayer: Player, part: Part in pairs(fakePlayerParts) do
		local latestCframe = latestCframes[rplayer]
		if not latestCframe then continue end

		local cfRot = latestCframe.Rotation
		local scaler = math.clamp(deltaTime * 0.5 * 30, 0, 1)

		local lerpedPos = part.CFrame:Lerp(latestCframe, scaler).Position
		local finalCFrame = CFrame.new(lerpedPos) * cfRot

		local curWalkspeed = rplayer.Character.Humanoid.WalkSpeed
		local lastWalkspeed = latestWalkspeeds[rplayer]

		local walkspeedDiff = math.abs(lastWalkspeed - curWalkspeed)
		latestWalkspeeds[rplayer] = curWalkspeed

		if tick() - lastTimeReplicated[rplayer] > 0.5 then
			rplayer.Character.HumanoidRootPart:SetNetworkOwner(nil)
			playerForgivenessBuffer[rplayer] = 0.9
		else
			if rplayer.Character.HumanoidRootPart:GetNetworkOwner() ~= rplayer then
				finalCFrame = latestCframe
				rplayer.Character.HumanoidRootPart.CFrame = latestCframe

				rplayer.Character.HumanoidRootPart:SetNetworkOwner(rplayer)
			end

			local diff = 0
			if rplayer.Character.Humanoid:GetState() == Enum.HumanoidStateType.Freefall then
				diff = (Vector3.new(latestCframe.Position.X, 0, latestCframe.Position.Z)
				- Vector3.new(finalCFrame.Position.X, 0, finalCFrame.Position.Z)).Magnitude
				/ rplayer.Character.Humanoid.WalkSpeed
			else
				diff = (latestCframe.Position - finalCFrame.Position).Magnitude / rplayer.Character.Humanoid.WalkSpeed
			end

			if diff > playerForgivenessAmount + walkspeedDiff * walkSpeedForgiveness then
				playerForgivenessBuffer[rplayer] = math.clamp(playerForgivenessBuffer[rplayer] - diff - playerForgivenessAmount, -0.2, 0.9)
			elseif diff >= 0.02 and diff <= playerForgivenessAmount then
				playerForgivenessBuffer[rplayer] = math.clamp(playerForgivenessBuffer[rplayer] + playerForgivenessAmount - diff, -0.2, 0.9)
			end

			if playerForgivenessBuffer[rplayer] < 0 then
				warn(rplayer.Name.. " has exceeded the forgiveness buffer. No replication punishment authorised.")
			end
		end

		part.CFrame = finalCFrame
		movementReplicator:FireAllClients(finalCFrame)
	end
end)

movementReplicator.OnServerEvent:Connect(function(playerReplicated, data)
	local cframe
	if typeof(data) == "CFrame" then
		cframe = data
	else
		local position = data.position
		local yaw = data.yaw
		cframe = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	end

	if not latestCframes[playerReplicated] then
		latestCframes[playerReplicated] = cframe
		return
	end

	latestCframes[playerReplicated] = cframe
	lastTimeReplicated[playerReplicated] = tick()
end)

rs.RemoteEvents.Movement.CharacterAnimationRequest.OnServerEvent:Connect(function(player, values)
	if not player.Character then return end

	local neck = player.Character:FindFirstChild("Neck", true)
	ts:Create(neck, TweenInfo.new(0.13), { C0 = values["C0"]} ):Play()

	if values["lhC0"] then
		local lhip = player.Character:FindFirstChild("Left Hip", true)
		ts:Create(lhip, TweenInfo.new(0.13), { C0 = values["lhC0"]} ):Play()
	end

	if values["rhC0"] then
		local rhip = player.Character:FindFirstChild("Right Hip", true)
		ts:Create(rhip, TweenInfo.new(0.13), { C0 = values["rhC0"]} ):Play()
	end

	if values["lC0"] then
		local larm = player.Character:FindFirstChild("Left Shoulder", true)
		ts:Create(larm, TweenInfo.new(0.13), { C0 = values["lC0"]} ):Play()
	end

	if values["rC0"] then
		local rarm = player.Character:FindFirstChild("Right Shoulder", true)
		ts:Create(rarm, TweenInfo.new(0.13), { C0 = values["rC0"]} ):Play()
	end

	if values["wtC0"] then
		local wt = player.Character.Torso:FindFirstChild("WalkieTalkie")
		ts:Create(wt, TweenInfo.new(0.13), { C0 = values["wtC0"]} ):Play()
	end

	if values["fsC0"] then
		local fs = player.Character["Right Leg"]:FindFirstChild("Flashlight")
		ts:Create(fs, TweenInfo.new(0.13), { C0 = values["fsC0"]} ):Play()
	end
end)

local peopleWhoDontWantToAutorun = {} -- TODO: support for disabling autorun
local peopleHoldingTheirSprintButton = {}

_binder.Subscribe("IsRunning", function(value, self)
	if not value then
		for _ = 1, 7 do
			if _walkState.IsRunning(self.playerFilter[1]) then break end
			local thePersonNotRunning = self.playerFilter[1]

			task.wait(0.2) -- delay the autorun so no one dies

			local humanoid = thePersonNotRunning.Character.Humanoid
			if humanoid:GetState() == Enum.HumanoidStateType.RunningNoPhysics then continue end

			if peopleHoldingTheirSprintButton[thePersonNotRunning] then
				if _checker.IsBlockedExcept(thePersonNotRunning, 2, "Crouching") then continue end

				if humanoid.MoveDirection.Magnitude <= 0 or
					humanoid.MoveDirection:Dot(thePersonNotRunning.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 then continue end
				if _mobState.Stamina(thePersonNotRunning) <= _walkState.LATE_EXHAUSTION_THRESHOLD then continue end

				_walkState.UpdateRunningState(thePersonNotRunning)
			end
		end
	end
end)

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, message, control)
	local humanoid = player.Character.Humanoid
	if humanoid:GetState() == Enum.HumanoidStateType.RunningNoPhysics then return end

	if control.owner == "SPRINT" then
		if message == "Began" then
            if _checker.IsBlockedExcept(player, 2, "Crouching") then return end

			if humanoid.MoveDirection.Magnitude <= 0 or
				humanoid.MoveDirection:Dot(player.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 then return end
			if _mobState.Stamina(player) <= 0 then return end

			_walkState.UpdateRunningState(player)
			peopleHoldingTheirSprintButton[player] = true

		else
			peopleHoldingTheirSprintButton[player] = false
			if _walkState.GetWalkState(player) == _walkState.SpeedState.Walking then return end

			_walkState.UpdateRunningState(player)

		end
	elseif control.owner == "CROUCH" then
		if message ~= "Began" then return end
        if _checker.IsBlockedExcept(player, 2, "Crouching") then return end

		_walkState.UpdateCrouchingState(player)
	end
end)
