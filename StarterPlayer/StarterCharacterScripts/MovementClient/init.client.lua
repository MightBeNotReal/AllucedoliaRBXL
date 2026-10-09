local player = game.Players.LocalPlayer
local char = player.Character

local humanoid = char:WaitForChild("Humanoid")
local hrp = char:WaitForChild("HumanoidRootPart")

local rns = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local rs = game:GetService("ReplicatedStorage")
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
local _animList = require(rs.Animations)

local movementReplicator = rs.RemoteEvents.Movement.MovementReplicator

local Angles = CFrame.Angles
local AnglesXYZ = CFrame.fromEulerAnglesXYZ

local fuckTheseAccessories = {Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash}

local camera = workspace.CurrentCamera

local mouse = player:GetMouse()

char.Humanoid.AutoJumpEnabled = false
char.Humanoid.AutoRotate = false

rns:UnbindFromRenderStep("RagdollCameraAnimation")
_camera.GiveUpOwnership(camera.CFrame)

uis.MouseBehavior = Enum.MouseBehavior.LockCenter
uis.MouseIconEnabled = false

_controls.CreateConnection("SPRINT", "SPRINT", _controls.InputTypes.RealHold).deadlineThreshold = 0.34
_controls.CreateConnection("CROUCH", "CROUCH", _controls.InputTypes.Hold).deadlineThreshold = 0.2

_controls.CreateConnection("PRONE", "PRONE", _controls.InputTypes.Hold)
_controls.CreateConnection("VAULT", "VAULT", _controls.InputTypes.Began, 0, function()
	_camera.AllowCharacterMovement = false
end, function()
	task.delay(_binder.ClientDelays * 2.1, function()
		if _checker.HasBlock(nil, "Vaulting") then return end
		_camera.AllowCharacterMovement = true
	end)
end)

_controls.CreateConnection("FALL", "FALL", _controls.InputTypes.Began)

local shadowClonesliterally = {}
local function UpdateVisibility(v)
	if not v:IsA("BasePart") and not v:IsA("Decal") then return end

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
	v:GetPropertyChangedSignal("Transparency"):Connect(function()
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

local function Lerp(a, b, t)
	return a + (b - a) * t
end

local movementRotationSpeed = 5.4
local vertRotLimit = 30

local exhaustionStage = 0

local neck = char:FindFirstChild("Neck", true)

local lastC0 = neck.C0

local latestTurnAnimInst;
local latestTurnAnimTrack;

local lastCharacterUpdate = os.clock()

local lastMovementReplication = os.clock()
local replicationRate = 1/120

local armFactorX = 0.3
local armFactorZ = 0.07
local lastLeftShoulderC0 = lShoulder.C0
local lastRightShoulderC0 = rShoulder.C0

local lastTargetAngle = 0
local currentAngle = 0

local BODY_AIM_ANGLE_VEL = 0

local SPRING_FREQUENCY = 8
local SPRING_DAMPING = 0.55

local MAX_LEG_TILT   = math.rad(30)
local MAX_LEG_OFFSET = 1.2
local LEG_LERP_SPEED = 6

local legRaycastParams = RaycastParams.new()
legRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
legRaycastParams.FilterDescendantsInstances = {char, workspace.WeaponEffects, workspace.ActiveWeapons, workspace.DroppedItems}

local legStateL = { rot = CFrame.identity, offset = Vector3.zero, leg = char["Left Leg"], joint = char["Torso"]["Left Hip"] }
local legStateR = { rot = CFrame.identity, offset = Vector3.zero, leg = char["Right Leg"], joint = char["Torso"]["Right Hip"] }

local function UpdateCharacter()
	local step = os.clock() - lastCharacterUpdate
	lastCharacterUpdate = os.clock()

	local hrpLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local camLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z).Unit

	local dot = hrpLook:Dot(camLook)
	local angle = math.acos(math.clamp(dot, -1, 1))

	local turnSpeed = math.clamp(angle / math.rad(45), 0.5, 2)

	local camDirection = hrp.CFrame:ToObjectSpace(camera.CFrame).LookVector
	local valuesData = {}

	local targetLeft = CFrame.new()
	local targetRight = CFrame.new()

	local allTheBlocks = {}
	for _, v in ipairs(_checker.CurrentBlocks) do allTheBlocks[v.identifier] = v.blockGroup end

	local aimingRight = allTheBlocks["AimingAnimationRight"]
	local additionals = false
	local weaponItem = false
	local aiming = false

	if aimingRight then
		allTheBlocks["AimingAnimationRight"] = nil

		for i, v in pairs(allTheBlocks) do
			if i == "AimingGun" then aiming = true end
			if v == "Weapon" then weaponItem = true allTheBlocks[i] = nil end
			if aiming and weaponItem then break end
		end

		local proneFactor = allTheBlocks["Prone"] and weaponItem and 90 or 0
		if weaponItem and not aiming then
			if proneFactor then
				targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(90), 0)
				* Angles(math.asin(camDirection.X) * armFactorX * 0.25, 0, math.asin(camDirection.Y) * armFactorZ * 0.25)
			else
				targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(90), 0)
				* Angles(math.asin(camDirection.X) * armFactorX * 0.5, 0, math.asin(camDirection.Y) * armFactorZ * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4

			targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(82.5), 0)
			* Angles(math.asin(camDirection.X) * armFactorX * xFactor, 0,
			math.clamp(math.asin(camDirection.Y) * armFactorZ * 14, -0.95, 0.95) + math.rad(proneFactor))
		end
	else
		targetRight = CFrame.new(rx, ry, rz) * Angles(0, math.rad(90), 0)
		* Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * armFactorZ * 0.4)
	end

	local aimingLeft = allTheBlocks["AimingAnimationLeft"]
	if aimingLeft and not allTheBlocks["RadioAdditional"] then
		allTheBlocks["AimingAnimationLeft"] = nil

		for i, _ in pairs(allTheBlocks) do
			if i == "AddFlashEnabled" then additionals = true allTheBlocks[i] = nil end
			if additionals then break end
		end

		local proneFactor = allTheBlocks["Prone"] and weaponItem and -85 or 0
		if weaponItem and not aiming and not additionals then
			if proneFactor then
				targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
				* Angles(math.asin(camDirection.X) * armFactorX * 0.25, 0, math.asin(camDirection.Y) * -armFactorZ * 0.25)
			else
				targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
				* Angles(math.asin(camDirection.X) * armFactorX * 0.5, 0, math.asin(camDirection.Y) * -armFactorZ * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4
			targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
			* Angles(math.asin(camDirection.X) * armFactorX * xFactor, 0,
			math.clamp(math.asin(camDirection.Y) * -armFactorZ * 14, -0.95, 0.95) + math.rad(proneFactor))
		end
	else
		targetLeft = CFrame.new(lx, ly, lz) * Angles(0, math.rad(-90), 0)
		* Angles(math.asin(camDirection.X) * armFactorX, 0, math.asin(camDirection.Y) * -armFactorZ * 0.4)
	end

	local C0 = lastC0
	if _camera.AllowHeadRotation then
		local proneFactor = allTheBlocks["Prone"] and weaponItem and aiming and allTheBlocks["ShoulderAimIntent"] and -90 or 0
		C0 = CFrame.new(0, neck.C0.Y, 0) * Angles(3 * math.pi/2, 0, math.pi)
			* Angles(0, 0, -math.asin(camDirection.X))
			* Angles(math.clamp(-math.asin(camDirection.Y) + math.rad(proneFactor), math.rad(-vertRotLimit + proneFactor), math.rad(vertRotLimit)), 0, 0)
	end

	valuesData["C0"] = C0
	neck.C0 = C0

	local lerpAlpha = math.clamp(step * 5, 0, 1)

	local attemptL = _binder.askSomethingBindable("AdditionalLShoulderC0", targetLeft)
	if attemptL then targetLeft = attemptL end

	local attemptR = _binder.askSomethingBindable("AdditionalRShoulderC0", targetRight)
	if attemptR then targetRight = attemptR end

	local changeValueL = lastLeftShoulderC0:Lerp(targetLeft, lerpAlpha)
	local changeValueR = lastRightShoulderC0:Lerp(targetRight, lerpAlpha)

	lShoulder.C0 = changeValueL
	rShoulder.C0 = changeValueR

	lastLeftShoulderC0 = changeValueL
	lastRightShoulderC0 = changeValueR

	valuesData["lC0"] = changeValueL
	valuesData["rC0"] = changeValueR

	local moveDirection = humanoid.MoveDirection

	local targetCf = hrp.CFrame
	if allTheBlocks["BodyAim"] then
		local hrpForward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
		local angleF = math.atan2(camLook.X, camLook.Z) - math.atan2(hrpForward.X, hrpForward.Z)
		angleF = (angleF + math.pi) % (2 * math.pi) - math.pi

		local delta = angleF - lastTargetAngle
		delta = (delta + math.pi) % (2 * math.pi) - math.pi
		local springTarget = lastTargetAngle + delta

		local f, z = SPRING_FREQUENCY, SPRING_DAMPING
		local accel = (springTarget - lastTargetAngle) * f * f - BODY_AIM_ANGLE_VEL * 2 * f * z
		BODY_AIM_ANGLE_VEL = BODY_AIM_ANGLE_VEL + accel * step
		local smoothedAngle = lastTargetAngle + BODY_AIM_ANGLE_VEL * step

		lastTargetAngle = smoothedAngle
		targetCf = targetCf * CFrame.Angles(0, smoothedAngle, 0)
	elseif moveDirection.Magnitude > 0 then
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
		local ikAlpha = 1 - math.exp(-LEG_LERP_SPEED * step)

		local function applyRot(c0: CFrame, rot: CFrame): CFrame
			local p = c0.Position
			return CFrame.new(p) * rot * CFrame.new(-p) * c0
		end

		local function solveLeg(origC0: CFrame, state): CFrame
			local torsoCF = char.Torso.CFrame
			local leg: BasePart = state.leg
			local joint: Motor6D = state.joint
			local c1Inv = joint.C1:Inverse()

			local animCF = torsoCF * origC0 * joint.Transform * c1Inv
			local legCF = torsoCF * applyRot(origC0, state.rot) * joint.Transform * c1Inv

			local result = workspace:Raycast(
				legCF.Position + Vector3.yAxis * 3,
				Vector3.new(0, -(3 + MAX_LEG_OFFSET), 0),
				legRaycastParams
			)

			local targetOffset = Vector3.zero
			local targetRot = CFrame.identity

			if result then
				local normal = result.Normal
				if normal.Y < 0.5 then normal = Vector3.yAxis end

				local up = animCF.UpVector
				local angle = math.min(math.acos(math.clamp(up:Dot(normal), -1, 1)), MAX_LEG_TILT)
				local axis = up:Cross(normal)
				if angle > 1e-4 and axis.Magnitude > 1e-4 then
					targetRot = CFrame.fromAxisAngle(torsoCF:VectorToObjectSpace(axis.Unit), angle)
				end

				local hit = result.Position
				local hs = leg.Size / 2
				local dy = -math.huge
				for _, sx in {-1, 1} do
					for _, sy in {-1, 1} do
						for _, sz in {-1, 1} do
							local p = legCF:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
							local planeY = hit.Y - ((p.X - hit.X) * normal.X + (p.Z - hit.Z) * normal.Z) / normal.Y
							dy = math.max(dy, planeY - p.Y)
						end
					end
				end

				targetOffset = torsoCF:VectorToObjectSpace(Vector3.new(0, dy, 0))
				if targetOffset.Magnitude > MAX_LEG_OFFSET then
					targetOffset = targetOffset.Unit * MAX_LEG_OFFSET
				end
			end

			state.offset = state.offset:Lerp(targetOffset, ikAlpha)
			state.rot = state.rot:Lerp(targetRot, ikAlpha)

			return CFrame.new(state.offset) * applyRot(origC0, state.rot)
		end

		local lOffset = solveLeg(origLHipC0, legStateL)
		local rOffset = solveLeg(origRHipC0, legStateR)

		if allTheBlocks["BodyAim"] then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local adjustedMovementSpeed = movementRotationSpeed * angleFactor
			lerpAlpha = math.clamp(step * adjustedMovementSpeed, 0, 1)
			hrp.CFrame = hrp.CFrame:Lerp(targetCf, lerpAlpha)

			local camForwardFlat = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z).Unit
			local hrpForwardFlat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit

			local camDot = hrpForwardFlat:Dot(camForwardFlat)
			local cross = hrpForwardFlat:Cross(camForwardFlat).Y

			local limit = 0
			if humanoid.WalkSpeed > 18 then limit = 0.27
			elseif humanoid.WalkSpeed < 10 then limit = 0.08
			else limit = 0.15 end

			local targetAngle = math.clamp(math.atan2(cross, camDot), -limit, limit)
			currentAngle = currentAngle + (targetAngle - currentAngle) * lerpAlpha

			lHip.C0 = lOffset * Angles(0, currentAngle, 0)
			rHip.C0 = rOffset * Angles(0, currentAngle, 0)
		elseif moveDirection.Magnitude > 0 then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local adjustedMovementSpeed = movementRotationSpeed * angleFactor
			lerpAlpha = math.clamp(step * adjustedMovementSpeed, 0, 1)
			hrp.CFrame = hrp.CFrame:Lerp(targetCf, lerpAlpha)

			local moveDirFlat = Vector3.new(moveDirection.X, 0, moveDirection.Z).Unit
			local hrpForwardFlat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit

			local moveDirDot = hrpForwardFlat:Dot(moveDirFlat)
			local cross = hrpForwardFlat:Cross(moveDirFlat).Y

			local limit = 0
			if humanoid.WalkSpeed > 18 then limit = 0.27
			elseif humanoid.WalkSpeed < 10 then limit = 0.08
			else limit = 0.15 end

			local targetAngle = math.clamp(math.atan2(cross, moveDirDot), -limit, limit)
			currentAngle = currentAngle + (targetAngle - currentAngle) * lerpAlpha

			lHip.C0 = lOffset * Angles(0, currentAngle, 0)
			rHip.C0 = rOffset * Angles(0, currentAngle, 0)
		else
			lHip.C0 = lOffset
			rHip.C0 = rOffset

			if angle > _camera.TurningAngle or aimingRight or aimingLeft then
				local angleFactor = math.clamp(math.min(angle, 0.4) / math.rad(45), 0.5, 3)
				local adjustedMovementSpeed = movementRotationSpeed * angleFactor
				lerpAlpha = math.clamp(step * adjustedMovementSpeed, 0, 1)
				hrp.CFrame = hrp.CFrame:Lerp(targetCf, lerpAlpha)
			end

			if angle > _camera.TurningAngle + 0.63 then
				local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
					camera.CFrame = camera.CFrame * cfShake
				end)

				cs:Start()
				cs:ShakeOnce(1, 2, 0.15, 0.45, Vector3.new(0, 0, 0), Vector3.new(1, 1, 1))
			end
		end

		if angle > _camera.AnimationTurningAngle and not _checker.HasBlock(nil, "Prone") then
			local cross = hrpLook:Cross(camLook)
			local right = cross.Y < 0

			if not latestTurnAnimTrack then
				local prefix = ""
				if _checker.HasBlock(nil, "Crouching") then prefix = "Crouched" end

				local anim = Instance.new("Animation")
				if right then
					anim.AnimationId = _animations.GetAnimation(prefix.. "RightTurn")
				else anim.AnimationId = _animations.GetAnimation(prefix.. "LeftTurn") end

				latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)

			elseif latestTurnAnimTrack and not latestTurnAnimTrack.IsPlaying then
				latestTurnAnimTrack:Destroy()
				latestTurnAnimInst:Destroy()

				local prefix = ""
				if _checker.HasBlock(nil, "Crouching") then prefix = "Crouched" end

				local anim = Instance.new("Animation")
				if right then
					anim.AnimationId = _animations.GetAnimation(prefix.. "RightTurn")
				else anim.AnimationId = _animations.GetAnimation(prefix.. "LeftTurn") end

				latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)
				track:AdjustWeight(0.65)
			end
		end

		if latestTurnAnimTrack and latestTurnAnimTrack.IsPlaying then
			latestTurnAnimTrack:AdjustSpeed(turnSpeed)
		end

		if angle <= 0.6 and latestTurnAnimTrack and latestTurnAnimTrack.IsPlaying then
			latestTurnAnimTrack:Stop(0.6)
		end
	end

	valuesData["lhC0"] = lHip.C0
	valuesData["rhC0"] = rHip.C0

	if lastMovementReplication + replicationRate < os.clock() then
		lastMovementReplication = os.clock()
		movementReplicator:FireServer(hrp.CFrame)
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
		if not rplayer.Character or not rplayer.Character:FindFirstChildOfClass("Humanoid") then continue end
		rplayer.Character.HumanoidRootPart.CFrame = latestCframe
	end
end)

--_binder.tellSomething("ClientListening", player, true)

local func5 = 0
local func6 = 0
local func7 = 0

local crouched = false
local oldBodyState = "Standing"
local bodyState = "Standing"

local crouchingFuncValue = Instance.new("NumberValue", script)
local runningFuncValue = Instance.new("NumberValue", script)

local func5Connect;
local coverWalkspeedConnect;

local MOUSE_SENSITIVITY = 0.0009
local MAX_OFFSET_ANGLE = 7.4
local SMOOTHING = 0.25

local headOffset = Vector3.new(0, 1.5, 0)

_binder.Subscribe("IsStanding", function(value)
	if value then
		oldBodyState = bodyState
		bodyState = "Standing"

		if oldBodyState == "Crouched" then
			if func5Connect then func5Connect:Disconnect() end
			if coverWalkspeedConnect then coverWalkspeedConnect:Disconnect() end

			if humanoid.WalkSpeed < 10 then func5 = -0.8 end
			task.delay(0.2, function()
				crouchingFuncValue.Value = func5
				ts:Create(crouchingFuncValue, TweenInfo.new(0.6), { Value = 0 }):Play()
			end)

			func5Connect = crouchingFuncValue:GetPropertyChangedSignal("Value"):Connect(function()
				func5 = crouchingFuncValue.Value
				if func5 == 0 then func5Connect:Disconnect() end
			end)
		elseif oldBodyState == "Prone" then
			func5 = 0
			func7 = 0

			_camera.MaxRotationSpeed = math.rad(500)
			_camera.TurningAngle = 0.37
			_camera.AnimationTurningAngle = 1.4
		end
	end
end)

local MAX_PITCH = math.rad(90)
local function clampPitchToHrp(camCFrame, hrpCFrame)
    local hrpLook = hrpCFrame.LookVector
    local flatForward = Vector3.new(hrpLook.X, 0, hrpLook.Z)
    flatForward = flatForward.Magnitude > 1e-4 and flatForward.Unit or Vector3.new(0, 0, -1)

    local look = camCFrame.LookVector
    local horizontalLook = Vector3.new(look.X, 0, look.Z)
    local horizontalMag = horizontalLook.Magnitude

    local pitch = math.atan2(look.Y, horizontalMag)
    local clampedPitch = math.clamp(pitch, -MAX_PITCH, MAX_PITCH)

    local horizontalDir = horizontalMag > 1e-4 and horizontalLook.Unit or flatForward

    local newLook = (horizontalDir * math.cos(clampedPitch) + Vector3.new(0, 1, 0) * math.sin(clampedPitch)).Unit

    return CFrame.lookAt(camCFrame.Position, camCFrame.Position + newLook)
end

_binder.Subscribe("IsCrouched", function(value)
	crouched = value

	if crouched then
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		cs:Start()
		cs:ShakeOnce(2.5, 2, 0.15, 0.55, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

		oldBodyState = bodyState
		bodyState = "Crouched"

		if oldBodyState == "Prone" then
			func5 = -0.8

			_camera.AllowCharacterMovement = false
			_camera.AllowBaseCameraMovement = false
			_camera.TakeOwnership("BodyStateAnimation")
			camera.CameraType = Enum.CameraType.Scriptable

			local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

			local getUpMouseConnect;

			local currentYaw = 0
			local currentPitch = 0

			local lastMousePos = uis:GetMouseLocation()
			getUpMouseConnect = uis.InputChanged:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseMovement then
					local currentPos = uis:GetMouseLocation()
					local delta = currentPos - lastMousePos
					lastMousePos = currentPos

					currentYaw -= delta.X * MOUSE_SENSITIVITY
					currentPitch -= delta.Y * MOUSE_SENSITIVITY

					local maxRad = math.rad(MAX_OFFSET_ANGLE)
					currentYaw = math.clamp(currentYaw, -maxRad, maxRad)
					currentPitch = math.clamp(currentPitch, -maxRad, maxRad)
				end
			end)

			local start = os.clock()
			rns:BindToRenderStep("ProneStateAnimation", Enum.RenderPriority.Camera.Value, function()
				local head = player.Character.Head
				local mouseOffset = CFrame.Angles(currentPitch, currentYaw, 0)
				local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

				local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
				lerpedRotation = clampPitchToHrp(camera.CFrame, hrp.CFrame).Rotation

				local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
    			local assumedOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6 + func7)

				local assumedCameraCF = CFrame.new((hrp.CFrame * CFrame.new(headOffset + assumedOffset)).Position)
				assumedCameraCF = assumedCameraCF * (assumedCameraCF - assumedCameraCF.Position)

				camera.CFrame = CFrame.new(targetCFrame.Position:Lerp(assumedCameraCF.Position, (os.clock() - start) / 1)) * lerpedRotation
			end)

			local anothercs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)

			task.wait(0.75)

			anothercs:Start()
			anothercs:ShakeOnce(2.5, 4, 0.15, 0.55, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

			task.wait(0.25)

			_camera.GiveUpOwnership(camera.CFrame)
			rns:UnbindFromRenderStep("ProneStateAnimation")

			getUpMouseConnect:Disconnect()
		else
			crouchingFuncValue.Value = func5
			ts:Create(crouchingFuncValue, TweenInfo.new(0.6), { Value = -0.8 }):Play()

			if func5Connect then func5Connect:Disconnect() end
			func5Connect = crouchingFuncValue:GetPropertyChangedSignal("Value"):Connect(function()
				func5 = crouchingFuncValue.Value
				if func5 == -0.8 then func5Connect:Disconnect() end
			end)
		end

		if coverWalkspeedConnect then coverWalkspeedConnect:Disconnect() end
		coverWalkspeedConnect = humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if humanoid.WalkSpeed > 10 then
				ts:Create(crouchingFuncValue, TweenInfo.new(0.8), { Value = -0.72 }):Play()
			else
				ts:Create(crouchingFuncValue, TweenInfo.new(0.6), { Value = -0.8 }):Play()
			end
		end)
	end
end)

_binder.Subscribe("IsProne", function(value)
	if value then
		oldBodyState = bodyState
		bodyState = "Prone"

		func5 = -2.7
		func7 = -0.6

		_camera.AllowCharacterMovement = false
		_camera.AllowBaseCameraMovement = false
		_camera.TakeOwnership("BodyStateAnimation")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.MaxRotationSpeed = math.rad(200)
		_camera.TurningAngle = 0.25
		_camera.AnimationTurningAngle = 999

		local goProneMouseConnect;
		if not _checker.HasBlock(nil, "PanicFalling") then
			local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

			local currentYaw = 0
			local currentPitch = 0

			local lastMousePos = uis:GetMouseLocation()
			goProneMouseConnect = uis.InputChanged:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseMovement then
					local currentPos = uis:GetMouseLocation()
					local delta = currentPos - lastMousePos
					lastMousePos = currentPos

					currentYaw -= delta.X * MOUSE_SENSITIVITY
					currentPitch -= delta.Y * MOUSE_SENSITIVITY

					local maxRad = math.rad(MAX_OFFSET_ANGLE)
					currentYaw = math.clamp(currentYaw, -maxRad, maxRad)
					currentPitch = math.clamp(currentPitch, -maxRad, maxRad)
				end
			end)

			local start = os.clock()
			rns:BindToRenderStep("ProneStateAnimation", Enum.RenderPriority.Camera.Value, function()
				local head = player.Character.Head
				local mouseOffset = CFrame.Angles(currentPitch, currentYaw, 0)
				local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

				local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
				lerpedRotation = clampPitchToHrp(camera.CFrame, hrp.CFrame).Rotation

				local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
				local assumedOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6 + func7)

				local assumedCameraCF = CFrame.new((hrp.CFrame * CFrame.new(headOffset + assumedOffset)).Position)
				assumedCameraCF = assumedCameraCF * (assumedCameraCF - assumedCameraCF.Position)

				camera.CFrame = CFrame.new(targetCFrame.Position:Lerp(assumedCameraCF.Position, (os.clock() - start) / 1)) * lerpedRotation
			end)
		end

		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		task.wait(0.75)

		cs:Start()
		cs:ShakeOnce(2.5, 4, 0.15, 0.75, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

		task.wait(0.25)

		_camera.GiveUpOwnership(camera.CFrame)
		rns:UnbindFromRenderStep("ProneStateAnimation")

		if goProneMouseConnect then goProneMouseConnect:Disconnect() end
	else
		func7 = 0

		_camera.MaxRotationSpeed = math.rad(500)
		_camera.TurningAngle = 0.37
		_camera.AnimationTurningAngle = 1.4
	end
end)

local vaultParams = RaycastParams.new()
vaultParams.RespectCanCollide = true
vaultParams.FilterDescendantsInstances = {char, workspace.WeaponEffects, workspace.ActiveWeapons, workspace.DroppedItems}
vaultParams.FilterType = Enum.RaycastFilterType.Exclude

local function GetVaultDistance(charMainPart: Part, distanceToVault: number)
	local distance = 0
	local start = 0
	local heightDiff = 0

	local raycast = workspace:Blockcast(charMainPart.CFrame + Vector3.new(0, 1.2, 0), Vector3.new(2, 2, 2), charMainPart.CFrame.LookVector * 12, vaultParams)
	if raycast and (charMainPart.Position - raycast.Position).Magnitude < distanceToVault then return {"TooHigh"}
	else
		repeat
			distance += 0.05

			local vaultCheckpos = charMainPart.Position + Vector3.new(0, 0.5, 0) + charMainPart.CFrame.LookVector * (distance - start)
			local vaultRaycast = workspace:Raycast(vaultCheckpos, charMainPart.CFrame.UpVector * -100, vaultParams)

			if vaultRaycast then
				local height = (vaultCheckpos - vaultRaycast.Position).Magnitude
				if distance < 2.05 then
					if height > 1.4 then
						if distance > 2 then return {"NoReach"} end
					else
						start = 2 - distance
						distance = 2
					end
				else
					if heightDiff == 0 then heightDiff = 0.235 - height end
					if height > 1.4 then return {"LowThreshold", start, distance, heightDiff} end
				end
			else return {"FarTooFar"} end
		until distance > distanceToVault
		return {"VaultOnto", start, distance, heightDiff}
	end
end

local vaultCameraMouseConnect;
local runVaulting = false

local function runVault(start, heightDiff, anim)
	if runVaulting then return end
	runVaulting = true

	if not heightDiff then heightDiff = 0 end

	_camera.AllowCharacterMovement = false
	_camera.AllowBaseCameraMovement = false
	_camera.TakeOwnership("VaultAnimation")
	camera.CameraType = Enum.CameraType.Scriptable

	ts:Create(hrp, TweenInfo.new(0.2), { CFrame = hrp.CFrame + hrp.CFrame.LookVector * start + hrp.CFrame.UpVector * heightDiff }):Play()

	local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(2, 2, 0, 0.4, Vector3.new(0.25, 0.25, 0.25), Vector3.new(1.7, 1.7, 1.7))

	local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

	local currentYaw = 0
	local currentPitch = 0

	if anim ~= "RollOver" then
		local lastMousePos = uis:GetMouseLocation()
		vaultCameraMouseConnect = uis.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				local currentPos = uis:GetMouseLocation()
				local delta = currentPos - lastMousePos
				lastMousePos = currentPos

				currentYaw -= delta.X * MOUSE_SENSITIVITY
				currentPitch -= delta.Y * MOUSE_SENSITIVITY

				local maxRad = math.rad(MAX_OFFSET_ANGLE)
				currentYaw = math.clamp(currentYaw, -maxRad, maxRad)
				currentPitch = math.clamp(currentPitch, -maxRad, maxRad)
			end
		end)
	end

	rns:BindToRenderStep("VaultCameraAnimation", Enum.RenderPriority.Camera.Value, function()
		local head = player.Character.Head
		local mouseOffset = CFrame.Angles(currentPitch, currentYaw, 0)
		local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

		local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
		camera.CFrame = CFrame.new(targetCFrame.Position) * lerpedRotation
	end)
end

_binder.Subscribe("RunVaultBroken", function(reason)
	rns:UnbindFromRenderStep("VaultCameraAnimation")
	_camera.GiveUpOwnership(camera.CFrame)

	runVaulting = false
	if vaultCameraMouseConnect then vaultCameraMouseConnect:Disconnect() end
end)

_binder.Subscribe("RunVaultOver", function(animName)
	local animId = _animList.GetAnimation(animName)
	local startingCframe = char.Torso.CFrame

	local affectedParts = {}
	for _, v in ipairs(char:GetChildren()) do
		if not v:IsA("BasePart") then continue end
		if v.CanCollide then
			v.CanCollide = false
			table.insert(affectedParts, v)
		end
	end

	if not string.find(animName, "RollOver") then
		local track = nil;
		repeat
			for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
				if v.Animation.AnimationId == animId then
					local curWeight = v.WeightCurrent
					track = v
					repeat
						local _, yaw, _ = char.Torso.CFrame:ToEulerAnglesYXZ()
						startingCframe = CFrame.new(char.Torso.CFrame.Position) * Angles(0, yaw, 0)
						task.wait()
					until v.WeightCurrent ~= curWeight
					break
				end
			end
		until track

		local startingHrp = hrp.CFrame

		startingCframe = startingCframe + hrp.CFrame.LookVector * 1.2
		local raycastCheck = workspace:Raycast(startingCframe.Position, Vector3.new(0, -20, 0), vaultParams)

		local heightDiff = 0
		if raycastCheck then
			local posHeightDiff = startingCframe.Position.Y - raycastCheck.Position.Y
			heightDiff = 3 - posHeightDiff
		else heightDiff = 3 end

		startingCframe = CFrame.new(startingCframe.Position + hrp.CFrame.UpVector * heightDiff) * Angles(startingCframe:ToEulerAnglesXYZ())

		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
			task.wait()
		until track.WeightCurrent <= 0
	else
		local track = nil;
		repeat
			for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
				if v.Animation.AnimationId == animId then
					local curWeight = v.WeightCurrent
					track = v
					repeat
						local _, yaw, _ = char.Torso.CFrame:ToEulerAnglesYXZ()
						startingCframe = CFrame.new(char.Torso.CFrame.Position) * Angles(0, yaw, 0)
						task.wait()
					until v.WeightCurrent ~= curWeight
					break
				end
			end
		until track

		local startingHrp = hrp.CFrame

		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
			task.wait()
		until track.WeightCurrent <= 0

		local foundVaultEnd = nil;
		local vaultEnds = {_animList.GetAnimation("VaultGetOff")}

		startingHrp = hrp.CFrame
		repeat
			for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
				if table.find(vaultEnds, v.Animation.AnimationId) then
					local curWeight = v.WeightCurrent
					foundVaultEnd = v
					repeat
						local _, yaw, _ = char.Torso.CFrame:ToEulerAnglesYXZ()
						startingCframe = CFrame.new(char.Torso.CFrame.Position) * Angles(0, yaw, 0)
						task.wait()
					until v.WeightCurrent ~= curWeight
					break
				end
			end
			task.wait()
		until foundVaultEnd

		startingCframe = startingCframe + hrp.CFrame.LookVector * 1.2

		local raycastCheck = workspace:Raycast(startingCframe.Position, Vector3.new(0, -20, 0), vaultParams)

		local heightDiff = 0
		if raycastCheck then
			local posHeightDiff = startingCframe.Position.Y - raycastCheck.Position.Y
			heightDiff = 3 - posHeightDiff
		else heightDiff = 3 end

		startingCframe = CFrame.new(startingCframe.Position + hrp.CFrame.UpVector * heightDiff) * Angles(startingCframe:ToEulerAnglesXYZ())

		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - foundVaultEnd.WeightCurrent)
			task.wait()
		until foundVaultEnd.WeightCurrent <= 0

		for _, v in ipairs(affectedParts) do v.CanCollide = true end
	end

	rns:UnbindFromRenderStep("VaultCameraAnimation")
	_camera.GiveUpOwnership(camera.CFrame)

	if vaultCameraMouseConnect then vaultCameraMouseConnect:Disconnect() end

	task.wait(0.2)
	runVaulting = false
end)

local runVaultCheckCd = 0.12
local accumulated = 0

_binder.Subscribe("IsRunning", function(value)
	if not value then
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		cs:Start()
		cs:ShakeOnce(1, 2, 0.1, 0.6, Vector3.new(0.25, 0.25, 0.25), Vector3.new(3, 1.7, 1.7))
	else
		rns.Heartbeat:Connect(function(dt)
			accumulated += dt
			if accumulated < runVaultCheckCd then return end

			accumulated -= runVaultCheckCd
			if runVaulting then return end

			local anotherToIgnore = "NONE"
			for _, v in ipairs(_checker.CurrentBlocks) do
				if string.find(v.identifier, "Equipped") then anotherToIgnore = v.identifier break end
			end

			if _checker.IsBlockedExceptBatch(player, 3, {"Running", anotherToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			if humanoid.WalkSpeed <= 20 then return end

			local result = GetVaultDistance(hrp, 7)
			if result[1] == "FarTooFar" or result[1] == "TooHigh" or result[1] == "NoReach" then return end

			local anim = "Slide"
			if result[3] > 5.2 then
				anim = "RollOver"
			elseif result[1] == "VaultOnto" then
				anim = "JumpOnto"
			end

			_binder.tellSomething("RunVaulting", player, hrp.CFrame)
			runVault(-result[2], result[4], anim)
		end)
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

local backRollMouseConnect;
_binder.Subscribe("RollingOntoTheBack", function(state)
	rolling = true

	task.spawn(function()
		if state then task.wait(0.75) end
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position - hrp.CFrame.LookVector)
	end)

	local mouseYaw = 0
	local mousePitch = 0

	if state then
		func5 = -2.45
		func7 = 1.1

		_camera.AllowCharacterMovement = false
		_camera.AllowBaseCameraMovement = false
		_camera.TakeOwnership("BackRollAnimation")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.TurningAngle = 500
		_camera.AnimationTurningAngle = 500

		local lastMousePos = uis:GetMouseLocation()
		backRollMouseConnect = uis.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				local currentPos = uis:GetMouseLocation()
				local delta = currentPos - lastMousePos
				lastMousePos = currentPos

				mouseYaw -= delta.X * MOUSE_SENSITIVITY
				mousePitch -= delta.Y * MOUSE_SENSITIVITY
			end
		end)
	else
		func5 = -2.7
		func7 = -0.6

		backRollMouseConnect:Disconnect()
		rns:UnbindFromRenderStep("BackRollIdleCamera")

		_camera.AllowCharacterMovement = false
		_camera.AllowBaseCameraMovement = false
		_camera.TakeOwnership("BackRollAnimation")
		camera.CameraType = Enum.CameraType.Scriptable
	end

	local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

	local start = os.clock()
	rns:BindToRenderStep("BackRollCameraAnimation", Enum.RenderPriority.Camera.Value, function(dt)
		local head = player.Character.Head
		local mouseOffset = CFrame.Angles(mousePitch, mouseYaw, 0)
		local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

		local elapsed = os.clock() - start
		local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
		lerpedRotation = lerpedRotation:Lerp(hrp.CFrame.Rotation, elapsed / 2)

		local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
		local assumedOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6 + func7)

		local assumedCameraCF = CFrame.new((hrp.CFrame * CFrame.new(headOffset + assumedOffset)).Position)

		camera.CFrame =
			camera.CFrame:Lerp(CFrame.new(targetCFrame.Position:Lerp(assumedCameraCF.Position, elapsed / 1.2)) * lerpedRotation, SMOOTHING)
	end)

	task.delay(1.2, function()
		_camera.GiveUpOwnership(camera.CFrame)

		if state then _camera.AllowCharacterMovement = false end

		rns:UnbindFromRenderStep("BackRollCameraAnimation")

		task.delay(1.2, function() rolling = false end)
		if state then
			local maxAngle = math.rad(72)
			local maxAngleVert = math.rad(60)
			rns:BindToRenderStep("BackRollIdleCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
				local relativeCF = hrp.CFrame.Rotation:ToObjectSpace(camera.CFrame.Rotation)
				local pitch, yaw, roll = relativeCF:ToEulerAnglesYXZ()

				pitch = math.clamp(pitch, -maxAngleVert, maxAngleVert)
				yaw = math.clamp(yaw, -maxAngle, maxAngle)

				local yawAlpha = yaw / maxAngle
   				local sideOffset = hrp.CFrame.RightVector * (yawAlpha * -0.55)

				local clampedRelativeCF = CFrame.fromEulerAnglesYXZ(pitch, yaw, roll)
				camera.CFrame = camera.CFrame:Lerp(CFrame.new(camera.CFrame.Position + sideOffset) * (hrp.CFrame.Rotation * clampedRelativeCF), 0.4)
			end)
		else
			_camera.TurningAngle = 0.25
			_camera.AnimationTurningAngle = 999
		end
	end)

	local torsoPos = char.Torso.Position
	local startingCframe = CFrame.new(Vector3.new(torsoPos.X, hrp.Position.Y, torsoPos.Z)) * CFrame.Angles(hrp.CFrame:ToEulerAnglesXYZ())

	local anims = {_animations.GetAnimation("GetOnBackLeft"), _animations.GetAnimation("GetOnBackRight")}
	if not state then
		anims = {_animations.GetAnimation("GetOffBackLeftLeft"), _animations.GetAnimation("GetOffBackLeftRight"),
				_animations.GetAnimation("GetOffBackRightLeft"), _animations.GetAnimation("GetOffBackRightRight")} end

	local track = nil;
	repeat
		for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
			if table.find(anims, v.Animation.AnimationId) then
				local curWeight = v.WeightCurrent
				track = v
				repeat
				    torsoPos = char.Torso.Position
					startingCframe = CFrame.new(Vector3.new(torsoPos.X, hrp.Position.Y, torsoPos.Z)) * CFrame.Angles(hrp.CFrame:ToEulerAnglesXYZ())
					task.wait()
				until v.WeightCurrent ~= curWeight
				break
			end
		end
		task.wait()
	until track

	task.delay(0.4, function()
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		cs:Start()
		cs:ShakeOnce(1.5, 1.5, 0.1, 0.4, Vector3.new(0.12, 0.12, 0.12), Vector3.new(1.5, 1.5, 1.5))
	end)

	local startingHrp = hrp.CFrame
	repeat
		hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
		task.wait()
	until not track or track.WeightCurrent <= 0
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
local lastOwner = "NONE"

local lastCameraUpdate = os.clock()
local RESET_DURATION = 0.3

local turn = 0
local lastAngle = 0

local rolling = false
local function UpdateCamera()
    local step = os.clock() - lastCameraUpdate
    lastCameraUpdate = os.clock()

    if _camera.CURRENT_OWNER ~= lastOwner then
        lastOwner = _camera.CURRENT_OWNER
        lastCFrame = _camera.LastCFrameBeforeReset
    end

	local camLook = camera.CFrame.LookVector
	local hrpLook = hrp.CFrame.LookVector

	local angle = math.deg(math.atan2(hrpLook:Cross(camLook).Y, hrpLook:Dot(camLook)))

	local angleDiff = lastAngle - angle
	lastAngle = angle

    if not _camera.AllowBaseCameraMovement then return end
    local isResetting = _camera.CURRENT_OWNER == "NONE" and os.clock() <= _camera.LAST_OWNER_RESET + RESET_DURATION

	local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
    char.Humanoid.CameraOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6 + func7)

	camera.CFrame =
		CFrame.new((hrp.CFrame * CFrame.new(headOffset + humanoid.CameraOffset)).Position) * (camera.CFrame - camera.CFrame.Position)

    local currentRot = lastCFrame - lastCFrame.Position
    local targetRot = camera.CFrame - camera.CFrame.Position
    local dot = currentRot.LookVector:Dot(targetRot.LookVector)
    local angleBetween = math.acos(math.clamp(dot, -1, 1))
    local maxAngle = _camera.MaxRotationSpeed * step

	if isResetting then
		local elapsed = os.clock() - _camera.LAST_OWNER_RESET
		local progress = math.clamp(elapsed / RESET_DURATION, 0, 1)

		local lerpedPosition = lastCFrame.Position:Lerp(camera.CFrame.Position, progress)
		camera.CFrame = CFrame.new(lerpedPosition) * (camera.CFrame - camera.CFrame.Position)
	else
        if angleBetween > maxAngle then
            local limitedRot = currentRot:Lerp(targetRot, maxAngle / angleBetween)
            camera.CFrame = CFrame.new(camera.CFrame.Position) * limitedRot
        else
            camera.CFrame = camera.CFrame
        end
    end

	lastCFrame = camera.CFrame

	turn = Lerp(turn, math.clamp(angle, -90, 90), 6 * step)
	ls.TurnBlur.Size = (math.abs(turn) / 90) * 1.2

	if _checker.HasBlock(nil, "Prone") and (angleDiff > 10 or angleDiff < -10) then
		if not rolling and not _checker.IsBlockedExceptBatch(player, 2, {"Prone", "OnTheBack"}, false) then
			local side = angleDiff < 0 and "Left" or "Right"
			_binder.tellSomething("RollOnTheBack", nil, side)
		end
	end

    step = step * 60

    local rootMagnitude = humanoid.RootPart
        and Vector3.new(humanoid.RootPart.AssemblyLinearVelocity.X, 0, humanoid.RootPart.AssemblyLinearVelocity.Z).Magnitude or 0
    local calcRootMagnitude = math.min(rootMagnitude, 50)

    if step > 3 then
        func1 = 0
        func2 = 0
    else
        func1 = Lerp(func1, math.cos(os.clock() * 0.5 * math.random(10, 15)) * (math.random(5, 20) / 200) * step, 0.05 * step)
        func2 = Lerp(func2, math.cos(os.clock() * 0.5 * math.random(5, 10)) * (math.random(2, 10) / 200) * step, 0.05 * step)
    end

    camera.CFrame = camera.CFrame *
        (AnglesXYZ(0, 0, math.rad(func3))
        * AnglesXYZ(math.rad(func4 * step), math.rad(val * step), val2)
        * Angles(0, 0, math.rad(func4 * step * (calcRootMagnitude / 5)))
        * AnglesXYZ(math.rad(func1), math.rad(func2), math.rad(func2 * 10)))

    val2 = math.clamp(Lerp(val2, -camera.CFrame:VectorToObjectSpace((humanoid.RootPart and humanoid.RootPart.AssemblyLinearVelocity or Vector3.new())
        / math.max(humanoid.WalkSpeed, 0.01)).X * 0.08, 0.1 * step), -0.35, 0.2)
    func3 = Lerp(func3, math.clamp(uis:GetMouseDelta().X, -5, 5), 0.25 * step)
    func4 = Lerp(func4, math.sin(os.clock() * magnitude) / 5 * math.min(1, roughness / 10), 0.25 * step)

    if rootMagnitude > 1 then
        val = Lerp(val, math.cos(os.clock() * 0.5 * math.floor(magnitude)) * (magnitude / 200), 0.25 * step)
    else
        val = Lerp(val, 0, 0.05 * step)
    end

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

rns:BindToRenderStep("BaseCameraUpdate", Enum.RenderPriority.Camera.Value, UpdateCamera)
rns:BindToRenderStep("BaseCharacterUpdate", Enum.RenderPriority.Character.Value, UpdateCharacter)

local nextCameraUpdate = 0
local cameraUpdateDebounce = .4

rns.PreRender:Connect(function(deltaTime)
	nextCameraUpdate += deltaTime
	if nextCameraUpdate >= cameraUpdateDebounce  then
		nextCameraUpdate -= cameraUpdateDebounce

		if humanoid.WalkSpeed <= 0 then return end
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

local activeGetupBlends = {}

local GETUP_BLEND_DURATION = 0.25

rs.RemoteEvents.Movement.RagdollRequest.OnClientEvent:Connect(function(state, targetChar, motors, pushForce)
	local startTransforms = {}
	if not state then
        for _, motor in ipairs(motors) do
            local part0, part1 = motor.Part0, motor.Part1
            if part0 and part1 then
                startTransforms[motor] = motor.C0:Inverse() * part0.CFrame:Inverse() * part1.CFrame * motor.C1
            end
        end
	end

	for _, motor in ipairs(motors) do
		if state then
            local part0, part1 = motor.Part0, motor.Part1
            if part0 and part1 then
                local a1 = part1:FindFirstChild("RagdollA1")
                if a1 then
                    a1.CFrame = part1.CFrame:ToObjectSpace(part0.CFrame * motor.C0)
                end
            end
		end

		motor.Enabled = not state
		local socket = motor:FindFirstChild("RagdollConstraint")
		if socket then socket.Enabled = state end

		if not state then
			local startTransform = startTransforms[motor]
            if startTransform then
                motor.Transform = startTransform
            end
		end
	end

	if not state then
		if activeGetupBlends[char] then
            activeGetupBlends[char]:Disconnect()
            activeGetupBlends[char] = nil
        end

        local elapsed = 0
        activeGetupBlends[char] = rns.Heartbeat:Connect(function(dt)
            elapsed += dt
            local alpha = math.clamp(elapsed / GETUP_BLEND_DURATION, 0, 1)

            for _, motor in ipairs(motors) do
                local startTransform = startTransforms[motor]
                if not startTransform then continue end
                local liveTarget = motor.Transform
                motor.Transform = startTransform:Lerp(liveTarget, alpha)
            end

            if alpha >= 1 and activeGetupBlends[char] then
                activeGetupBlends[char]:Disconnect()
                activeGetupBlends[char] = nil
            end
        end)
	end

	if state and pushForce then
		targetChar.Torso:ApplyImpulse(pushForce)
	end

	local hum = targetChar:FindFirstChildOfClass("Humanoid")
	targetChar.HumanoidRootPart.Massless = state
	hum.PlatformStand = state

	if state then
		hum:ChangeState(Enum.HumanoidStateType.Ragdoll)
		hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	else
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end

	if not state then
		local torso = char.Torso
        local rootPart = char.HumanoidRootPart
        local flatLook = Vector3.new(torso.CFrame.LookVector.X, 0, torso.CFrame.LookVector.Z)
        if flatLook.Magnitude < 0.05 then
            flatLook = Vector3.new(torso.CFrame.UpVector.X, 0, torso.CFrame.UpVector.Z)
        end
        if flatLook.Magnitude > 0.05 then
            flatLook = flatLook.Unit
            rootPart.CFrame = CFrame.lookAt(torso.Position, torso.Position + flatLook)
            rootPart.AssemblyLinearVelocity = Vector3.zero
            rootPart.AssemblyAngularVelocity = Vector3.zero
        end
	end

	if targetChar == player.Character then
		if state then
			_camera.AllowCharacterMovement = false
			_camera.AllowBaseCameraMovement = false
			_camera.TakeOwnership("Ragdolled")
			camera.CameraType = Enum.CameraType.Scriptable

			local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

			rns:BindToRenderStep("RagdollCameraAnimation", Enum.RenderPriority.Camera.Value, function()
				local head = player.Character.Head
				local targetCFrame = head.CFrame:ToWorldSpace(relation)

				local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
				camera.CFrame = CFrame.new(targetCFrame.Position) * lerpedRotation
			end)
		else
			_camera.GiveUpOwnership(camera.CFrame)
			rns:UnbindFromRenderStep("RagdollCameraAnimation")
		end
	end
end)

local panicScreenGui = player.PlayerGui:WaitForChild("PanicEffect").ExhaustionPanic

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

_binder.Subscribe("PanicFalling", function()
	_camera.AllowCharacterMovement = false
	_camera.AllowBaseCameraMovement = false
	_camera.TakeOwnership("BodyStateAnimation")
	camera.CameraType = Enum.CameraType.Scriptable

	local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

	local head = player.Character.Head
	rns:BindToRenderStep("PanicFallCameraAnimation", Enum.RenderPriority.Camera.Value, function()
		local targetCFrame = head.CFrame:ToWorldSpace(relation)
		local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)

		camera.CFrame = CFrame.new(targetCFrame.Position) * lerpedRotation
	end)

	local torsoPos = char.Torso.Position
	local startingCframe = CFrame.new(Vector3.new(torsoPos.X, hrp.Position.Y, torsoPos.Z)) * CFrame.Angles(hrp.CFrame:ToEulerAnglesXYZ())

	local anims = {_animations.GetAnimation("PanicFall1"), _animations.GetAnimation("PanicFall2")}

	local track = nil;
	for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
		if table.find(anims, v.Animation.AnimationId) then
			track = v
			repeat
				torsoPos = char.Torso.Position
				startingCframe = CFrame.new(Vector3.new(torsoPos.X, hrp.Position.Y, torsoPos.Z)) * CFrame.Angles(hrp.CFrame:ToEulerAnglesXYZ())
				task.wait()
			until v.WeightTarget ~= 1
			break
		end
	end

	local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(1.5, 1.5, 0.1, 0.4, Vector3.new(0.12, 0.12, 0.12), Vector3.new(1.5, 1.5, 1.5))

	local startingHrp = hrp.CFrame
	repeat
		hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
		task.wait()
	until track.WeightCurrent <= 0

	rns:UnbindFromRenderStep("PanicFallCameraAnimation")
end)

_binder.Subscribe("GettingUp", function()
	_camera.AllowCharacterMovement = false
	_camera.AllowBaseCameraMovement = false
	_camera.TakeOwnership("BodyStateAnimation")
	camera.CameraType = Enum.CameraType.Scriptable

	func5 = 0
	func7 = 0

	local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

	local gettingUpMouseConnect;

	local currentYaw = 0
	local currentPitch = 0

	local lastMousePos = uis:GetMouseLocation()
	gettingUpMouseConnect = uis.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local currentPos = uis:GetMouseLocation()
			local delta = currentPos - lastMousePos
			lastMousePos = currentPos

			currentYaw -= delta.X * MOUSE_SENSITIVITY
			currentPitch -= delta.Y * MOUSE_SENSITIVITY

			local maxRad = math.rad(MAX_OFFSET_ANGLE)
			currentYaw = math.clamp(currentYaw, -maxRad, maxRad)
			currentPitch = math.clamp(currentPitch, -maxRad, maxRad)
		end
	end)

	local start = os.clock()
	rns:BindToRenderStep("GettingUpCameraAnimation", Enum.RenderPriority.Camera.Value, function()
		local head = player.Character.Head
		local mouseOffset = CFrame.Angles(currentPitch, currentYaw, 0)
		local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

		local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
		lerpedRotation = clampPitchToHrp(camera.CFrame, hrp.CFrame).Rotation

		local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
		local assumedOffset = Vector3.new(0, 0.4 + 0.5 * difference + func5, -0.7 + 0.3 * difference + func6 + func7 - 0.4)

		local assumedCameraCF = CFrame.new((hrp.CFrame * CFrame.new(headOffset + assumedOffset)).Position)
		assumedCameraCF = assumedCameraCF * (assumedCameraCF - assumedCameraCF.Position)

		camera.CFrame = CFrame.new(targetCFrame.Position:Lerp(assumedCameraCF.Position, (os.clock() - start) / 0.85)) * lerpedRotation
	end)

	task.wait(0.85)

	_camera.GiveUpOwnership(camera.CFrame)
	rns:UnbindFromRenderStep("GettingUpCameraAnimation")

	gettingUpMouseConnect:Disconnect()
end)

_binder.Subscribe("Vaulting", function(start, heightDiff)
	if not heightDiff then heightDiff = 0 end

	_camera.AllowCharacterMovement = false
	_camera.AllowBaseCameraMovement = false
	_camera.TakeOwnership("VaultAnimation")
	camera.CameraType = Enum.CameraType.Scriptable

	ts:Create(hrp, TweenInfo.new(0.4), { CFrame = hrp.CFrame + hrp.CFrame.LookVector * start + hrp.CFrame.UpVector * heightDiff }):Play()

	task.delay(0.15, function()
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		cs:Start()
		cs:ShakeOnce(1.5, 1.5, 0, 0.7, Vector3.new(0.25, 0.25, 0.25), Vector3.new(1.7, 1.7, 1.7))
	end)

	local relation = player.Character.Head.CFrame:ToObjectSpace(camera.CFrame)

	local currentYaw = 0
	local currentPitch = 0

	local lastMousePos = uis:GetMouseLocation()
	vaultCameraMouseConnect = uis.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local currentPos = uis:GetMouseLocation()
			local delta = currentPos - lastMousePos
			lastMousePos = currentPos

			currentYaw -= delta.X * MOUSE_SENSITIVITY
			currentPitch -= delta.Y * MOUSE_SENSITIVITY

			local maxRad = math.rad(MAX_OFFSET_ANGLE)
			currentYaw = math.clamp(currentYaw, -maxRad, maxRad)
			currentPitch = math.clamp(currentPitch, -maxRad, maxRad)
		end
	end)

	rns:BindToRenderStep("VaultCameraAnimation", Enum.RenderPriority.Camera.Value, function()
		local head = player.Character.Head
		local mouseOffset = CFrame.Angles(currentPitch, currentYaw, 0)
		local targetCFrame = head.CFrame:ToWorldSpace(relation * mouseOffset)

		local lerpedRotation = camera.CFrame.Rotation:Lerp(targetCFrame.Rotation, SMOOTHING)
		camera.CFrame = CFrame.new(targetCFrame.Position) * lerpedRotation
	end)
end)

_binder.Subscribe("VaultOver", function(animName)
	local animId = _animList.GetAnimation(animName)
	local startingCframe = char.Torso.CFrame

	local affectedParts = {}
	for _, v in ipairs(char:GetChildren()) do
		if not v:IsA("BasePart") then continue end
		if v.CanCollide then
			v.CanCollide = false
			table.insert(affectedParts, v)
		end
	end

	local track = nil;
	repeat
		for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
			if v.Animation.AnimationId == animId then
				local curWeight = v.WeightCurrent
				track = v
				repeat
					local _, yaw, _ = char.Torso.CFrame:ToEulerAnglesYXZ()
					startingCframe = CFrame.new(char.Torso.CFrame.Position) * Angles(0, yaw, 0)
					task.wait()
				until v.WeightCurrent ~= curWeight
				break
			end
		end
		task.wait()
	until track

	local startingHrp = hrp.CFrame
	if string.find(animName, "VaultOnto") then
		startingCframe = startingCframe + hrp.CFrame.LookVector * 1.2

		local vaultParams = RaycastParams.new()
		vaultParams.RespectCanCollide = true
		vaultParams.FilterDescendantsInstances = {char, workspace.WeaponEffects, workspace.ActiveWeapons, workspace.DroppedItems}
		vaultParams.FilterType = Enum.RaycastFilterType.Exclude

		local raycastCheck = workspace:Raycast(startingCframe.Position, Vector3.new(0, -20, 0), vaultParams)

		local heightDiff = 0
		if raycastCheck then
			local posHeightDiff = startingCframe.Position.Y - raycastCheck.Position.Y
			heightDiff = 3 - posHeightDiff
		else heightDiff = 3 end

		startingCframe = CFrame.new(startingCframe.Position + hrp.CFrame.UpVector * heightDiff) * Angles(startingCframe:ToEulerAnglesXYZ())

		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
			task.wait()
		until track.WeightCurrent <= 0
	else
		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - track.WeightCurrent)
			task.wait()
		until track.WeightCurrent <= 0
	end

	if not string.find(animName, "VaultOnto") then
		local foundVaultEnd = nil;
		local vaultEnds = {_animList.GetAnimation("VaultGetOff")}

		startingHrp = hrp.CFrame
		repeat
			for _, v in ipairs(humanoid.Animator:GetPlayingAnimationTracks()) do
				if table.find(vaultEnds, v.Animation.AnimationId) then
					local curWeight = v.WeightCurrent
					foundVaultEnd = v
					repeat
						local _, yaw, _ = char.Torso.CFrame:ToEulerAnglesYXZ()
						startingCframe = CFrame.new(char.Torso.CFrame.Position) * Angles(0, yaw, 0)
						task.wait()
					until v.WeightCurrent ~= curWeight
					break
				end
			end
			task.wait()
		until foundVaultEnd

		startingCframe = startingCframe + hrp.CFrame.LookVector * 1.2

		local raycastCheck = workspace:Raycast(startingCframe.Position, Vector3.new(0, -20, 0), vaultParams)

		local heightDiff = 0
		if raycastCheck then
			local posHeightDiff = startingCframe.Position.Y - raycastCheck.Position.Y
			heightDiff = 3 - posHeightDiff
		else heightDiff = 3 end

		startingCframe = CFrame.new(startingCframe.Position + hrp.CFrame.UpVector * heightDiff) * Angles(startingCframe:ToEulerAnglesXYZ())

		repeat
			hrp.CFrame = startingHrp:Lerp(startingCframe, 1 - foundVaultEnd.WeightCurrent)
			task.wait()
		until foundVaultEnd.WeightCurrent <= 0
	end

	rns:UnbindFromRenderStep("VaultCameraAnimation")
	_camera.GiveUpOwnership(camera.CFrame)

	task.wait(0.4)

	runVaulting = false
	vaultCameraMouseConnect:Disconnect()

	for _, v in ipairs(affectedParts) do v.CanCollide = true end
end)