local player = game.Players.LocalPlayer
local char = player.Character

local humanoid = char:WaitForChild("Humanoid")
local hrp = char:WaitForChild("HumanoidRootPart")

local rns = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local rs = game:GetService("ReplicatedStorage")
local gs = game:GetService("GuiService")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local _shake = require(rs.VisualEffects.CameraShake)

local _controls = require(player.PlayerScripts.DeathClient.ControlsManager)

local _camera = require(script:WaitForChild("CameraManager"))
local _mouse = require(script:WaitForChild("MouseManager"))

local _animations = require(rs.Animations)
local _audio = require(player.PlayerScripts.AudioClient.AudioHandler)

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)

local movementReplicator = rs.RemoteEvents.Movement.MovementReplicator

local Angles = CFrame.Angles
local AnglesXYZ = CFrame.fromEulerAnglesXYZ

local fuckTheseAccessories = {Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash}

local camera = workspace.CurrentCamera

local mouse = player:GetMouse()
local turn = 0

local gui = player.PlayerGui.MouseGUI
local cursor = gui:WaitForChild("Cursor")

char.Humanoid.AutoJumpEnabled = false
char.Humanoid.AutoRotate = false

uis.MouseIconEnabled = false

_controls.CreateConnection("SPRINT", "SPRINT", _controls.InputTypes["Hold"])
_controls.CreateConnection("CROUCH", "CROUCH", _controls.InputTypes["Toggle"])

local shadowClonesliterally = {}
local function UpdateVisibility(v)
	if not v:IsA("BasePart") then return end

	if v.Name == "Head" or (v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then
		local clone = v:Clone() :: BasePart
		for _, vv in ipairs(clone:GetChildren()) do
			if vv:IsA("SpecialMesh") then continue end
			vv:Destroy()
		end

		clone.Material = Enum.Material.ForceField
		clone.Transparency = -math.huge
		clone.CanCollide = false
		clone.CanQuery = false
		clone.CanTouch = false
		clone.Position = Vector3.new(1e6, 1e6, 1e6)
		clone.Parent = workspace
		clone.Anchored = true

		shadowClonesliterally[v] = clone
		return
	end

	v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
		v.LocalTransparencyModifier = v.Transparency
	end)

	v.LocalTransparencyModifier = v.Transparency
end

for _, v in pairs(char:GetDescendants()) do UpdateVisibility(v) end
char.DescendantAdded:Connect(UpdateVisibility)

local cameraPartRig = rs.CameraPartRig
local cameraPart = cameraPartRig.CameraPart:Clone()
cameraPart.Parent = char

local cameraPartWeld = cameraPartRig.Torso.CameraPart:Clone()
cameraPartWeld.Parent = char.Torso
cameraPartWeld.Part0 = char.Torso
cameraPartWeld.Part1 = cameraPart

local lShoulder = char:FindFirstChild("Left Shoulder", true)
local rShoulder = char:FindFirstChild("Right Shoulder", true)

local lx, ly, lz = lShoulder.C0.X, lShoulder.C0.Y, lShoulder.C0.Z
local rx, ry, rz = rShoulder.C0.X, rShoulder.C0.Y, rShoulder.C0.Z

local lHip = char:FindFirstChild("Left Hip", true)
local rHip = char:FindFirstChild("Right Hip", true)
local origLHipC0 = lHip.C0
local origRHipC0 = rHip.C0

local walkieTalkie = char.Torso:FindFirstChild("WalkieTalkie")
local origWTC0 = walkieTalkie and walkieTalkie.C0 or CFrame.new()

local flashlight = char["Right Leg"]:FindFirstChild("Flashlight")
local origfsC0 = flashlight and flashlight.C0 or CFrame.new()

local function Lerp(a, b, t)
	return a + (b - a) * t
end

-- TODO: Tie this to the mouse behaviour
mouse.Button1Down:Connect(function()
	if true then return end
	ts:Create(gui.Cursor, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { BackgroundColor3 = Color3.fromRGB(90, 0, 0) }):Play()
	ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { Thickness = 0 }):Play()
end)

mouse.Button1Up:Connect(function()
	if true then return end
	ts:Create(gui.Cursor, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { BackgroundColor3 = Color3.fromRGB(90, 90, 90) }):Play()
	ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { Thickness = 3 }):Play()
end)

local movementRotationSpeed = 5.4
local vertRotLimit = 30

local exhaustionStage = 0

local neck = char:FindFirstChild("Neck", true)

local lastC0 = neck.C0

local latestTurnAnimInst;
local latestTurnAnimTrack;

local lastCharacterUpdate = tick()

local lastMovementReplication = os.clock() - 1000
local replicationRate = 1/120

local armFactorX = 0.3
local armFactorZ = 0.07
local lastLeftShoulderC0 = lShoulder.C0
local lastRightShoulderC0 = rShoulder.C0
local lastWalkieTalkieC0 = walkieTalkie and walkieTalkie.C0 or CFrame.new()
local lastFlashlightC0 = flashlight and flashlight.C0 or CFrame.new()
local lastTargetAngle = 0

local function UpdateCharacter()
	local step = tick() - lastCharacterUpdate
	lastCharacterUpdate = tick()

	local hrpLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local camLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z).Unit

	local dot = hrpLook:Dot(camLook)
	local angle = math.acos(math.clamp(dot, -1, 1))

	local turnSpeed = math.clamp(angle / math.rad(45), 0.5, 2)
	local lerpFactor = math.clamp(angle / math.rad(45), 0, 1)

	local camDirection = hrp.CFrame:ToObjectSpace(camera.CFrame).LookVector
	local valuesData = {}

	local C0 = lastC0
	if _camera.AllowHeadRotation then
		C0 = CFrame.new(0, neck.C0.Y, 0) * Angles(3 * math.pi/2, 0, math.pi)
			* Angles(0, 0, -math.asin(camDirection.X)) * Angles(math.clamp(-math.asin(camDirection.Y), math.rad(-vertRotLimit), math.rad(vertRotLimit)), 0, 0)
	end

	valuesData["C0"] = C0
	neck.C0 = C0

	local targetLeft = CFrame.new()
	local targetRight = CFrame.new()
	if _checker.HasBlock(nil, "AimingAnimation") then
		targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
		* Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * -armFactorZ * 4)
		targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(82), 0)
		* Angles(math.asin(camDirection.X) * armFactorX * 4, 0, math.asin(camDirection.Y) * armFactorZ * 14)
	else
		targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
		* Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * -armFactorZ * 0.4)
		targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(90), 0)
		* Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * armFactorZ * 0.4)
	end

	local lerpAlpha = math.clamp(step * 5, 0, 1)
	local changeValueL = lastLeftShoulderC0:Lerp(targetLeft, lerpAlpha)
	local changeValueR = lastRightShoulderC0:Lerp(targetRight, lerpAlpha)

	lShoulder.C0 = changeValueL
	rShoulder.C0 = changeValueR

	lastLeftShoulderC0 = changeValueL
	lastRightShoulderC0 = changeValueR

	valuesData["lC0"] = changeValueL
	valuesData["rC0"] = changeValueR

	if char:FindFirstChild("WalkieTalkie") and walkieTalkie then
		local targetPos = origWTC0.Position:Lerp(targetRight.Position + Vector3.new(0, 0.1 * lerpFactor, 0), lerpFactor / 70)
		local targetRotation = origWTC0.Rotation * Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * armFactorZ)
		local targetWT = CFrame.new(targetPos) * targetRotation
		local wtC0 = lastWalkieTalkieC0:Lerp(targetWT, lerpAlpha)
		walkieTalkie.C0 = wtC0
		lastWalkieTalkieC0 = wtC0
		valuesData["wtC0"] = wtC0
	end

	if char:FindFirstChild("Flashlight") and flashlight then
		local targetPos = origfsC0.Position:Lerp(targetRight.Position + Vector3.new(0, 0.1 * lerpFactor, 0), lerpFactor / 70)
		local targetRotation = origfsC0.Rotation * Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * armFactorZ)
		local targetfs = CFrame.new(targetPos) * targetRotation
		local fsC0 = lastFlashlightC0:Lerp(targetfs, lerpAlpha)
		flashlight.C0 = fsC0
		lastFlashlightC0 = fsC0
		valuesData["fsC0"] = fsC0
	end

	local moveDirection = humanoid.MoveDirection

	local targetCf = hrp.CFrame
	if moveDirection.Magnitude > 0 then
		local desiredPos = Vector3.new(mouse.Hit.Position.X, hrp.Position.Y, mouse.Hit.Position.Z)
		local direction = desiredPos - hrp.Position
		if direction.Magnitude > 0.1 then
			local desiredForward = direction.Unit
			local currentForward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
			local angleF = math.atan2(desiredForward.X, desiredForward.Z) - math.atan2(currentForward.X, currentForward.Z)
			targetCf = targetCf * CFrame.Angles(0, angleF, 0)
		end
	else
		local hrpForward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
		local angleF = math.atan2(camLook.X, camLook.Z) - math.atan2(hrpForward.X, hrpForward.Z)
		angleF = (angleF + math.pi) % (2 * math.pi) - math.pi
		local smoothedAngle = Lerp(lastTargetAngle, angleF, math.clamp(step * 10, 0, 1))
		lastTargetAngle = smoothedAngle
		targetCf = targetCf * CFrame.Angles(0, smoothedAngle, 0)
	end

	if _camera.AllowCharacterMovement then
		if moveDirection.Magnitude > 0 then
			local angleFactor = math.clamp(angle / math.rad(45), 0.5, 3)
			local adjustedMovementSpeed = movementRotationSpeed * angleFactor
			lerpAlpha = math.clamp(step * adjustedMovementSpeed, 0, 1)
			hrp.CFrame = hrp.CFrame:Lerp(targetCf, lerpAlpha)

			local moveDirFlat = Vector3.new(moveDirection.X, 0, moveDirection.Z).Unit
			local hrpForwardFlat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit

			local moveAngle = math.atan2(moveDirFlat.X, moveDirFlat.Z) - math.atan2(hrpForwardFlat.X, hrpForwardFlat.Z)

			if humanoid.WalkSpeed > 18 then
				ts:Create(lHip, TweenInfo.new(0.13), { C0 = origLHipC0 * Angles(0, math.clamp(moveAngle, -0.27, 0.27), 0)} ):Play()
				ts:Create(rHip, TweenInfo.new(0.13), { C0 = origRHipC0 * Angles(0, math.clamp(moveAngle, -0.27, 0.27), 0)} ):Play()
			elseif humanoid.WalkSpeed < 10 then
				ts:Create(lHip, TweenInfo.new(0.13), { C0 = origLHipC0 * Angles(0, math.clamp(moveAngle, -0.08, 0.08), 0)} ):Play()
				ts:Create(rHip, TweenInfo.new(0.13), { C0 = origRHipC0 * Angles(0, math.clamp(moveAngle, -0.08, 0.08), 0)} ):Play()
			else
				ts:Create(lHip, TweenInfo.new(0.13), { C0 = origLHipC0 * Angles(0, math.clamp(moveAngle, -0.15, 0.15), 0)} ):Play()
				ts:Create(rHip, TweenInfo.new(0.13), { C0 = origRHipC0 * Angles(0, math.clamp(moveAngle, -0.15, 0.15), 0)} ):Play()
			end
		else
			ts:Create(lHip, TweenInfo.new(0.13), { C0 = origLHipC0 }):Play()
			ts:Create(rHip, TweenInfo.new(0.13), { C0 = origRHipC0 }):Play()

			if angle > 0.37 or _checker.HasBlock(nil, "AimingAnimation") then
				local angleFactor = math.clamp(angle / math.rad(45), 0.5, 3)
				local adjustedMovementSpeed = movementRotationSpeed * angleFactor
				lerpAlpha = math.clamp(step * adjustedMovementSpeed, 0, 1)
				hrp.CFrame = hrp.CFrame:Lerp(targetCf, lerpAlpha)
			end

			if angle > 1 then
				local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
					camera.CFrame = camera.CFrame * cfShake
				end)

				cs:Start()
				cs:ShakeOnce(1, 2, 0.15, 0.45, Vector3.new(0, 0, 0), Vector3.new(1, 1, 1))
			end
		end

		if angle > 1.4 then
			local cross = hrpLook:Cross(camLook)
			local right = cross.Y < 0

			if not latestTurnAnimTrack then
				local anim = Instance.new("Animation")
				if right then
					anim.AnimationId = _animations.GetAnimation("RightTurn")
				else anim.AnimationId = _animations.GetAnimation("LeftTurn") end

				latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)

			elseif latestTurnAnimTrack and not latestTurnAnimTrack.IsPlaying then
				latestTurnAnimTrack:Destroy()
				latestTurnAnimInst:Destroy()

				local anim = Instance.new("Animation")
				if right then
					anim.AnimationId = _animations.GetAnimation("RightTurn")
				else anim.AnimationId = _animations.GetAnimation("LeftTurn") end

				latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)
				track:AdjustWeight(0.25)

			end
		end

		if latestTurnAnimTrack and latestTurnAnimTrack.IsPlaying then
			latestTurnAnimTrack:AdjustSpeed(turnSpeed / 2)
		end

		if angle <= 0.6 and latestTurnAnimTrack and latestTurnAnimTrack.IsPlaying then
			latestTurnAnimTrack:Stop(0.2)
		end
	end

	valuesData["lhC0"] = lHip.C0
	valuesData["rhC0"] = rHip.C0

	if lastMovementReplication + replicationRate < os.clock() then
		lastMovementReplication = os.clock()
		local yaw = math.atan2(hrp.CFrame.LookVector.X, hrp.CFrame.LookVector.Z)
		movementReplicator:FireServer({position = hrp.Position, yaw = yaw})
	end

	for og, v: BasePart in pairs(shadowClonesliterally) do v.CFrame = og.CFrame end
	rs.RemoteEvents.Movement.CharacterAnimationRequest:FireServer(valuesData)
end

local latestCframes = {}
movementReplicator.OnClientEvent:Connect(function(playerReplicated: Player, cframe: CFrame)
	if playerReplicated == player then return end
	latestCframes[playerReplicated] = cframe
end)

rns.RenderStepped:Connect(function()
	for rplayer: Player, latestCframe: CFrame in pairs(latestCframes) do
		if rplayer == player then continue end

		if not player.Character or not player.Character:FindFirstChild("Humanoid") then continue end

		player.Character.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		player.Character:PivotTo(latestCframe)
	end
end)

local func5 = 0
local func6 = 0
local crouched = false

local crouchingFuncValue = Instance.new("NumberValue", script)
local runningFuncValue = Instance.new("NumberValue", script)

local func5Connect;
local coverWalkspeedConnect;
_binder.Subscribe("IsCrouched", function(value)
	crouched = value

	local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(2.5, 4, 0.15, 0.55, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

	if crouched then
		if func5Connect then func5Connect:Disconnect() end

		func5 = 0
		ts:Create(crouchingFuncValue, TweenInfo.new(0.7), { Value = -0.67 }):Play()

		func5Connect = crouchingFuncValue:GetPropertyChangedSignal("Value"):Connect(function()
			func5 = crouchingFuncValue.Value
		end)

		coverWalkspeedConnect = humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if humanoid.WalkSpeed > 10 then
				ts:Create(crouchingFuncValue, TweenInfo.new(0.7), { Value = -0.5 }):Play()
			else
				ts:Create(crouchingFuncValue, TweenInfo.new(0.7), { Value = -0.67 }):Play()
			end
		end)
	else
		if func5Connect then func5Connect:Disconnect() end
		if coverWalkspeedConnect then coverWalkspeedConnect:Disconnect() end

		if humanoid.WalkSpeed < 10 then func5 = -0.67 end
		ts:Create(crouchingFuncValue, TweenInfo.new(0.7), { Value = 0 }):Play()

		func5Connect = crouchingFuncValue:GetPropertyChangedSignal("Value"):Connect(function()
			func5 = crouchingFuncValue.Value
		end)
	end
end)

_binder.Subscribe("IsRunning", function(value)
	if not value then
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		cs:Start()
		cs:ShakeOnce(1, 2, 0.1, 0.6, Vector3.new(0.25, 0.25, 0.25), Vector3.new(3, 1.7, 1.7))
	end
end)

local currentFovTask;

runningFuncValue:GetPropertyChangedSignal("Value"):Connect(function() func6 = runningFuncValue.Value end)
humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	if crouched then
		if humanoid.WalkSpeed > 10 then
			if currentFovTask then currentFovTask:Stop() end

			ts:Create(runningFuncValue, TweenInfo.new(0.3), { Value = -0.125 }):Play()

			currentFovTask = _camera.new(10, 3600, TweenInfo.new(1.2))
			currentFovTask:Play()
		else
			ts:Create(runningFuncValue, TweenInfo.new(0.3), { Value = 0 }):Play()
			if currentFovTask then currentFovTask:Stop() end
		end
	else
		if humanoid.WalkSpeed > 18 then
			if currentFovTask then currentFovTask:Stop() end

			ts:Create(runningFuncValue, TweenInfo.new(0.3), { Value = -0.125 }):Play()

			currentFovTask = _camera.new(10, 3600, TweenInfo.new(1.2))
			currentFovTask:Play()
		else
			ts:Create(runningFuncValue, TweenInfo.new(0.3), { Value = 0 }):Play()
			if currentFovTask then currentFovTask:Stop() end
		end
	end
end)

local func1 = 0
local func2 = 0
local func3 = 0
local func4 = 0
local val = 0
local val2 = 0
local magnitude = 10
local roughness = 10
local vect3 = Vector3.new()

local lastCFrame = camera.CFrame
local MAX_ROTATION_SPEED = math.rad(500)

local lastCameraUpdate = tick()
local function UpdateCamera()
	local step = tick() - lastCameraUpdate
	lastCameraUpdate = tick()

	if not _camera.AllowBaseCameraMovement then return end

	local newCFrame = camera.CFrame
	local timeSinceReset = tick() - _camera.LAST_OWNER_RESET
	if timeSinceReset < 0.4 then
		local progress = timeSinceReset / 0.4
		camera.CFrame = lastCFrame:Lerp(newCFrame, progress * 1.4)
	else
		local currentRot = lastCFrame - lastCFrame.Position
		local targetRot = newCFrame - newCFrame.Position

		local dot = currentRot.LookVector:Dot(targetRot.LookVector)
		local angleBetween = math.acos(math.clamp(dot, -1, 1))

		local maxAngle = MAX_ROTATION_SPEED * step
		if angleBetween > maxAngle then
			local limitedRot = currentRot:Lerp(targetRot, maxAngle / angleBetween)
			camera.CFrame = CFrame.new(newCFrame.Position) * limitedRot
		else
			camera.CFrame = newCFrame
		end
	end

	lastCFrame = camera.CFrame

	local mouseDelta = uis:GetMouseDelta()

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {char}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
	char.Humanoid.CameraOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6)

	turn = Lerp(turn, math.clamp(mouseDelta.X, -6, 6), (6 * step))

	cursor.Crosshair.Rotation = turn * 3
	ls.TurnBlur.Size = math.abs(turn) * 2

	step = step * 60
	local rootMagnitude = humanoid.RootPart
	and Vector3.new(humanoid.RootPart.AssemblyLinearVelocity.X, 0, humanoid.RootPart.AssemblyLinearVelocity.Z).Magnitude or 0
	local calcRootMagnitude = math.min(rootMagnitude, 50)
	if step > 3 then
		func1 = 0
		func2 = 0
	else
		func1 = Lerp(func1, math.cos(tick() * 0.5 * math.random(10, 15)) * (math.random(5, 20) / 200) * step, 0.05 * step)
		func2 = Lerp(func2, math.cos(tick() * 0.5 * math.random(5, 10)) * (math.random(2, 10) / 200) * step, 0.05 * step)
	end

	camera.CFrame = camera.CFrame *
	(AnglesXYZ(0, 0, math.rad(func3))
	* AnglesXYZ(math.rad(func4 * step), math.rad(val * step), val2)
	* Angles(0, 0, math.rad(func4 * step * (calcRootMagnitude / 5)))
	* AnglesXYZ(math.rad(func1), math.rad(func2), math.rad(func2 * 10)))

	val2 = math.clamp(Lerp(val2, -camera.CFrame:VectorToObjectSpace((humanoid.RootPart and humanoid.RootPart.AssemblyLinearVelocity or Vector3.new())
		/ math.max(humanoid.WalkSpeed, 0.01)).X * 0.08, 0.1 * step), -0.35, 0.2)

	func3 = Lerp(func3, math.clamp(uis:GetMouseDelta().X, -5, 5), 0.25 * step)
	func4 = Lerp(func4, math.sin(tick() * magnitude) / 5 * math.min(1, roughness / 10), 0.25 * step)

	if rootMagnitude > 1 then
		val = Lerp(val, math.cos(tick() * 0.5 * math.floor(magnitude)) * (magnitude / 200), 0.25 * step)
	else val = Lerp(val, 0, 0.05 * step) end

	if rootMagnitude > 12 then
		if crouched then
			magnitude = 11
			roughness = 17
		else
			magnitude = 20
			roughness = 18
		end
	elseif rootMagnitude > 0.1 then
		if crouched then
			magnitude = 4
			roughness = 5
		else
			magnitude = 6
			roughness = 7
		end
	else
		roughness = 0
	end

	if exhaustionStage == 1 then
		magnitude += 9
		roughness += 4
	elseif exhaustionStage == 2 then
		magnitude += 12
		roughness += 6
	end

	vect3 = Lerp(vect3, camera.CFrame.LookVector, 0.125 * step)
end

rns:BindToRenderStep("BaseCameraUpdate", Enum.RenderPriority.Camera.Value + 1, UpdateCamera)
rns:BindToRenderStep("BaseCharacterUpdate", Enum.RenderPriority.Character.Value + 1, UpdateCharacter)

local nextCameraUpdate = 0
local cameraUpdateDebounce = .4

rns.PreRender:Connect(function(deltaTime)
	if _mouse.AllowPositionHandling then
		local guiInset = Vector2.zero
		if gui.IgnoreGuiInset then
			guiInset = gs:GetGuiInset()
		end

		local mousePos = UDim2.fromOffset(mouse.X + guiInset.X, mouse.Y + guiInset.Y)

		cursor.Position = mousePos
	end

	if _mouse.GetMouseState() ~= "NONE" then

	else
		cursor.Visible = false
	end

	nextCameraUpdate += deltaTime
	if nextCameraUpdate >= cameraUpdateDebounce  then
		nextCameraUpdate -= cameraUpdateDebounce
		if humanoid.MoveDirection.Magnitude > 0 or exhaustionStage ~= 0 then
			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)

			cs:Start()
			if humanoid.WalkSpeed > 18 then
				cs:ShakeOnce(1.7, 3, 0.14, 0.37, Vector3.new(0.5, 0, 0.5), Vector3.new(1.7, 0, 1.7))
			else
				cs:ShakeOnce(1, 2, 0.14, 0.37, Vector3.new(0.4, 0, 0.4), Vector3.new(1, 0, 1))
			end
		end
	end
end)

local panicScreenGui = player.PlayerGui.PanicEffect.ExhaustionPanic

local exhaustionEffect = Instance.new("ColorCorrectionEffect", ls)
exhaustionEffect.Enabled = true
exhaustionEffect.Name = "RelieveMeOfThisPain"

local exhaustionBlur = Instance.new("BlurEffect", ls)
exhaustionBlur.Size = 0
exhaustionBlur.Enabled = true
exhaustionBlur.Name = "LetMeSeeTheWorldWithoutAgony"

local heartbeatSound = _audio.new(rs.Sounds.Injuries.Heartbeat, 0.67)
local soundsConnect = nil

local affectedSounds = {}

_binder.Subscribe("ExhaustionStage", function(stage)
	exhaustionStage = stage
	if stage == 1 then -- low exhaustion
		if soundsConnect then soundsConnect:Disconnect() end
		for _, v in ipairs(workspace:GetDescendants()) do
			if not v:IsA("Sound") then continue end
			if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

			local effect = Instance.new("CompressorSoundEffect", v)
			effect.Name = "ExhaustionCompression"
			effect.Attack = 0
			effect.GainMakeup = 0
			effect.Priority = 10
			effect.Release = 0
			effect.Threshold = 0

			ts:Create(effect, TweenInfo.new(1.6), {
				Attack = 0.07,
				GainMakeup = -2,
				Release = 0.07,
				Threshold = -12
			}):Play()

			affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
		end

		soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
			if not child:IsA("Sound") then return end

			local effect = Instance.new("CompressorSoundEffect", child)
			effect.Name = "ExhaustionCompression"
			effect.Attack = 0.07
			effect.GainMakeup = -2
			effect.Priority = 10
			effect.Release = 0.07
			effect.Threshold = -12

			affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
		end)

		ts:Create(panicScreenGui, TweenInfo.new(1.6), { ImageTransparency = 0.67 }):Play()
		ts:Create(exhaustionEffect, TweenInfo.new(1.6), 
			{ Contrast = -2, Saturation = -0.1, TintColor = Color3.fromRGB(227, 227, 227) }):Play()
		ts:Create(exhaustionBlur, TweenInfo.new(1.6), { Size = 2 }):Play()

	elseif stage == 2 then -- late exhaustion
		if soundsConnect then soundsConnect:Disconnect() end
		for _, v in ipairs(workspace:GetDescendants()) do
			if not v:IsA("Sound") then continue end
			if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

			local effect = Instance.new("CompressorSoundEffect", v)
			effect.Name = "ExhaustionCompression"
			effect.Attack = 0
			effect.GainMakeup = 0
			effect.Priority = 10
			effect.Release = 0
			effect.Threshold = 0

			ts:Create(effect, TweenInfo.new(1.6), {
				Attack = 0.24,
				GainMakeup = -7,
				Release = 0.2,
				Threshold = -27
			}):Play()

			affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
		end

		soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
			if not child:IsA("Sound") then return end

			local effect = Instance.new("CompressorSoundEffect", child)
			effect.Name = "ExhaustionCompression"
			effect.Attack = 0.24
			effect.GainMakeup = -7
			effect.Priority = 10
			effect.Release = 0.2
			effect.Threshold = -27

			affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
		end)

		ts:Create(panicScreenGui, TweenInfo.new(1.2), { ImageTransparency = 0.24 }):Play()
		ts:Create(exhaustionEffect, TweenInfo.new(1.2), 
			{ Contrast = -10, Saturation = -0.6, TintColor = Color3.fromRGB(190, 190, 190) }):Play()
		ts:Create(exhaustionBlur, TweenInfo.new(1.2), { Size = 5 }):Play()

		heartbeatSound:Play(char.Head, 2.4)

	else -- none
		if soundsConnect then soundsConnect:Disconnect() end

		ts:Create(panicScreenGui, TweenInfo.new(1.8), { ImageTransparency = 1 }):Play()
		ts:Create(exhaustionEffect, TweenInfo.new(1.8), 
			{ Contrast = 0, Saturation = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
		ts:Create(exhaustionBlur, TweenInfo.new(1.8), { Size = 0 }):Play()

		for sound, connect in pairs(affectedSounds) do
			if connect then connect:Disconnect() end

			local effect = sound:FindFirstChild("ExhaustionCompression")
			if not effect then
				affectedSounds[sound] = nil
				continue
			end

			ts:Create(effect, TweenInfo.new(1.8), {
				Attack = 0,
				GainMakeup = 0,
				Release = 0,
				Threshold = 0
			}):Play()

			task.delay(1.8, function()
				effect:Destroy()
				affectedSounds[sound] = nil
			end)
		end

		heartbeatSound:Pause(4)
	end

	while panicScreenGui do
		local currentRot = panicScreenGui.FirstPanic.Rotation
		local newRot = math.random(6, 17)

		local posX = math.random(-50, 50) / 10000
		local posY = math.random(-50, 50) / 10000
		local pos = UDim2.fromScale(posX, posY)

		if math.random(0, 100) / 100 >= 0.5 then newRot *= -1 end
		local actualDiff = math.abs(currentRot - newRot)

		ts:Create(panicScreenGui.FirstPanic, TweenInfo.new(actualDiff * 0.7), { Rotation = actualDiff }):Play()
		ts:Create(panicScreenGui, TweenInfo.new(actualDiff * 0.7), { Position = pos }):Play()
		task.wait(actualDiff * 0.7)
	end
end)

local fellOverlayAnim;
_binder.Subscribe("FellDown", function(pong)
	if not fellOverlayAnim then
		local animId = _animations.GetAnimation("FellDownOverlay")
		fellOverlayAnim = Instance.new("Animation")
		fellOverlayAnim.AnimationId = animId
	end

	local track = humanoid.Animator:LoadAnimation(fellOverlayAnim) :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = false

	track:Play(0.17, 0.7)

	track.Ended:Once(function() track:Destroy() end)

	local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(4, 4, 0, 0.7, Vector3.new(0.25, 0.25, 0.25), Vector3.new(3, 1.7, 1.7))
end)