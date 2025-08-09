local player = game.Players.LocalPlayer
local char = player.Character

local humanoid = char:WaitForChild("Humanoid")
local hrp = char:WaitForChild("HumanoidRootPart")

local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local gs = game:GetService("GuiService")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local _shake = require(rs.VisualEffects.CameraShake)

local _controls = require(player.PlayerScripts.DeathClient.ControlsManager)

local _camera = require(script:WaitForChild("CameraManager"))
local _mouse = require(script:WaitForChild("MouseManager"))

local _animations = require(rs.Animations)

local fuckTheseAccessories = {Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash}

local camera = workspace.CurrentCamera

local mouse = player:GetMouse()
local turn = 0

local gui = player.PlayerGui.MouseGUI
local cursor = gui:WaitForChild("Cursor")

char.Humanoid.AutoJumpEnabled = false
char.Humanoid.AutoRotate = false

uis.MouseIconEnabled = false

_controls.CreateConnection(_controls.GetLocalControl("SPRINT"), "SPRINT", false, 0, false)
_controls.CreateConnection(_controls.GetLocalControl("CROUCH"), "CROUCH", false, 0, false)

local function UpdateVisibility(v)
	if not v:IsA("BasePart") then return end

	if v.Name == "Head" or (v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then return end

	v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
		v.LocalTransparencyModifier = v.Transparency
	end)

	v.LocalTransparencyModifier = v.Transparency
end

for _, v in pairs(char:GetDescendants()) do UpdateVisibility(v) end
char.DescendantAdded:Connect(function(v) UpdateVisibility(v) end)

local cameraPartRig = rs.CameraPartRig
local cameraPart = cameraPartRig.CameraPart:Clone()
cameraPart.Parent = char

local cameraPartWeld = cameraPartRig.Torso.CameraPart:Clone()
cameraPartWeld.Parent = char.Torso
cameraPartWeld.Part0 = char.Torso
cameraPartWeld.Part1 = cameraPart

local lShoulder = char:FindFirstChild("Left Shoulder", true)
local rShoulder = char:FindFirstChild("Right Shoulder", true)

local origLC0 = lShoulder.C0
local origRC0 = rShoulder.C0

local lx, ly, lz = lShoulder.C0.X, lShoulder.C0.Y, lShoulder.C0.Z
local rx, ry, rz = rShoulder.C0.X, rShoulder.C0.Y, rShoulder.C0.Z

local function Lerp(a, b, t)
	return a + (b - a) * t
end

	--if neck then
	--	local camDirection = HumanoidRootPart.CFrame:ToObjectSpace(camera.CFrame).LookVector

	--	local changeValue = nil
	--	if humanoid.WalkSpeed == 0 and player.InHand:FindFirstChildOfClass("Model") then
	--		changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi)
	--		* CFrame.Angles(-math.asin(camDirection.Y), 0, -math.asin(camDirection.X))

	--	elseif humanoid.WalkSpeed == 0 and not player.InHand:FindFirstChildOfClass("Model") then
	--		changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi, 0, math.pi)
	--		* CFrame.Angles(math.clamp(-math.asin(camDirection.Y) + math.rad(-140), -1.8, -1), 0, math.clamp(math.rad(37) - math.asin(camDirection.X), 0, 0.7))

	--	else
	--		changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi)
	--		* CFrame.Angles(0, 0, 0) * CFrame.Angles(-math.asin(camDirection.Y), 0, 0)

	--		for _, v in humanoid.Animator:GetPlayingAnimationTracks() do
	--			if table.find(animateHandToo, v.Animation.AnimationId) then
	--				animatingHandToo = true

	--				local changeValueL = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(-90), 0)
	--					* CFrame.Angles(math.asin(camDirection.X), 0, -math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, math.rad(turn))
	--				lShoulder.C0 = changeValueL

	--				rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)
	--			end
	--		end

	--	end

		--rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(neck, changeValue, true)

		--if aiming then
		--	local changeValueL = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(-90), 0)
		--		* CFrame.Angles(math.clamp(math.asin(camDirection.X), -3, 0.02), 0, -math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, math.rad(turn))

		--	local changeValueR = CFrame.new(rx, ry, rz) * CFrame.Angles(0, math.rad(90), 0)
		--		* CFrame.Angles(math.asin(camDirection.X), 0, math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, -math.rad(turn))

		--	lShoulder.C0 = changeValueL
		--	rShoulder.C0 = changeValueR

		--	rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)
		--	rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, changeValueR, true)

		--end

		
		--if interacting then
		--	local interactDirection = HumanoidRootPart.CFrame:ToObjectSpace(CFrame.new(interactionInterestPos)).LookVector
        --    local changeValueL = (CFrame.new(lx, ly, lz) + HumanoidRootPart.CFrame.RightVector * 0.3) * CFrame.Angles(0, math.rad(-90), 0)
		--		* CFrame.Angles(math.asin(interactDirection.X), 0, math.asin(interactDirection.Y))

		--	lShoulder.C0 = changeValueL
		--	rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)

		--end

		--if aiming == false and interacting == false and animatingHandToo == false then
		--	ts:Create(lShoulder, TweenInfo.new(0.13, Enum.EasingStyle.Linear), { C0 = origLC0 }):Play()
		--	ts:Create(rShoulder, TweenInfo.new(0.13, Enum.EasingStyle.Linear), { C0 = origRC0 }):Play()

		--	rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, origLC0, true)
		--	rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, origRC0, true)
		--end
	--end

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

-- limit camera
local rotationTime = 0.67
local movementRotationSpeed = 10
local vertRotLimit = 75

local neck = char:FindFirstChild("Neck", true)

local tween;

local latestTurnAnimInst;
local latestTurnAnimTrack;

local function UpdateCharacter()
	if _camera.CURRENT_OWNER ~= "NONE" then return end

	local hrpLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local camLook = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z).Unit

        local moveDirection = humanoid.MoveDirection
	if moveDirection.Magnitude > 0 then
		local targetCFrame = CFrame.lookAt(hrp.Position, hrp.Position + Vector3.new(moveDirection.X, 0, moveDirection.Z))
		hrp.CFrame = hrp.CFrame:Lerp(targetCFrame, math.clamp(deltaTime * movementRotationSpeed, 0, 1))
	end

	local dot = hrpLook:Dot(camLook)
	local angle = math.acos(math.clamp(dot, -1, 1))

	local camDirection = hrp.CFrame:ToObjectSpace(camera.CFrame).LookVector
	local valuesData = {}

	local C0 = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi)
		* CFrame.Angles(0, 0, -math.asin(camDirection.X)) * CFrame.Angles(math.clamp(-math.asin(camDirection.Y), math.rad(-vertRotLimit), math.rad(vertRotLimit))), 0, 0)

	valuesData["C0"] = C0
	neck.C0 = C0

	if angle > 0.37 then
		local targetCf = CFrame.lookAt(hrp.Position, Vector3.new(mouse.Hit.Position.X, hrp.Position.Y, mouse.Hit.Position.Z))
		tween = ts:Create(hrp, TweenInfo.new(rotationTime / angle, Enum.EasingStyle.Back), { CFrame = targetCf })

		if angle > 1 then
			local cross = hrpLook:Cross(camLook)
			local right = cross.Y < 0

			if not latestTurnAnimTrack then
				local anim = Instance.new("Animation")
				if right then 
					-- TODO: reanimate this.
					anim.AnimationId = _animations.GetAnimation("RightTurn")
				else anim.AnimationId = _animations.GetAnimation("LeftTurn") end

				latestTurnAnimInst = anim
		
				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Core

				latestTurnAnimTrack = track
				track:Play()

			elseif latestTurnAnimTrack and not latestTurnAnimTrack.IsPlaying then
				latestTurnAnimTrack:Destroy()
				latestTurnAnimInst:Destroy()

				local anim = Instance.new("Animation")
				if right then 
					anim.AnimationId = _animations.GetAnimation("RightTurn")
				else anim.AnimationId = _animations.GetAnimation("LeftTurn") end

				latestTurnAnimInst = anim
		
				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Core

				latestTurnAnimTrack = track
				track:Play()

			end
		end

		tween:Play()
	else 
		if tween then tween:Cancel() end
	end

	rs.RemoteEvents.Movement.CharacterAnimationRequest:FireServer(valuesData)
end

local cursorClones = {}

local func1 = 0
local func2 = 0
local func3 = 0
local func4 = 0
local val = 0
local val2 = 0
local magnitude = 10
local roughness = 10 -- TODO: this should change when exhausted
local vect3 = Vector3.new()

local lastCFrame = camera.CFrame
local MAX_ROTATION_SPEED = math.rad(500)

local lastCameraUpdate = tick()
local function UpdateCamera()
	local step = tick() - lastCameraUpdate
	lastCameraUpdate = tick()

	if not _camera.AllowBaseCameraMovement then return end

	local newCFrame = camera.CFrame
	local currentRot = lastCFrame - lastCFrame.Position
	local targetRot = newCFrame - newCFrame.Position

	local dot = currentRot.LookVector:Dot(targetRot.LookVector)
	local angleBetween = math.acos(dot)

	local maxAngle = MAX_ROTATION_SPEED * step
	if angleBetween > maxAngle then
		local limitedRot = currentRot:Lerp(targetRot, maxAngle / angleBetween)
		camera.CFrame = CFrame.new(newCFrame.Position) * limitedRot
	else
		camera.CFrame = newCFrame
	end

	lastCFrame = camera.CFrame

	local mouseDelta = uis:GetMouseDelta()

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {char}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local difference = camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0))
	if difference < -.6 then
		char.Humanoid.CameraOffset = Vector3.new(0, -0.225 * -difference, -1.125)
	elseif difference > .6 then
		char.Humanoid.CameraOffset = Vector3.new(0, -0.225 * -difference, -1.125)
	else
		char.Humanoid.CameraOffset = Vector3.new(0, -0.155, -1.125)
	end

	turn = Lerp(turn, math.clamp(mouseDelta.X, -6, 6), (6 * step))
	camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, math.rad(turn))

	cursor.Crosshair.Rotation = turn * 3
	ls.TurnBlur.Size = math.abs(turn) * 3

	step = step * 60
	local rootMagnitude = humanoid.RootPart and Vector3.new(humanoid.RootPart.Velocity.X, 0, humanoid.RootPart.Velocity.Z).Magnitude or 0
	local calcRootMagnitude = math.min(rootMagnitude, 50)
	if step > 3 then
		func1 = 0
		func2 = 0
	else
		func1 = Lerp(func1, math.cos(tick() * 0.5 * math.random(10, 15)) * (math.random(5, 20) / 200) * step, 0.05 * step)
		func2 = Lerp(func2, math.cos(tick() * 0.5 * math.random(5, 10)) * (math.random(2, 10) / 200) * step, 0.05 * step)
	end

	camera.CFrame = camera.CFrame *
	(CFrame.fromEulerAnglesXYZ(0, 0, math.rad(func3))
	* CFrame.fromEulerAnglesXYZ(math.rad(func4 * step), math.rad(val * step), val2)
	* CFrame.Angles(0, 0, math.rad(func4 * step * (calcRootMagnitude / 5)))
	* CFrame.fromEulerAnglesXYZ(math.rad(func1), math.rad(func2), math.rad(func2 * 10)))

	val2 = math.clamp(Lerp(val2, -camera.CFrame:VectorToObjectSpace((humanoid.RootPart and humanoid.RootPart.Velocity or Vector3.new())
		/ math.max(humanoid.WalkSpeed, 0.01)).X * 0.08, 0.1 * step), -0.35, 0.2)

	func3 = Lerp(func3, math.clamp(uis:GetMouseDelta().X, -5, 5), 0.25 * step)
	func4 = Lerp(func4, math.sin(tick() * magnitude) / 5 * math.min(1, roughness / 10), 0.25 * step)

	if rootMagnitude > 1 then
		val = Lerp(val, math.cos(tick() * 0.5 * math.floor(magnitude)) * (magnitude / 200), 0.25 * step)
	else val = Lerp(val, 0, 0.05 * step) end

	if rootMagnitude > 12 then
		magnitude = 20
		roughness = 18
	elseif rootMagnitude > 0.1 then
		magnitude = 12
		roughness = 14
	else
		roughness = 0
	end

	vect3 = Lerp(vect3, camera.CFrame.LookVector, 0.125 * step)
end

rns:BindToRenderStep("BaseCameraUpdate", Enum.RenderPriority.Camera.Value + 1, UpdateCamera)
rns:BindToRenderStep("BaseCharacterUpdate", Enum.RenderPriority.Character.Value + 1, UpdateCharacter)

local clonesCount = 3

local nextMouseUpdate = 0
local mouseUpdateDebounce = .005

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

	if _mouse.GetMouseState() == "NONE" then
		nextMouseUpdate += deltaTime
		if nextMouseUpdate >= mouseUpdateDebounce then
			mouseUpdateDebounce = 0

			-- TODO: Improve the default cursor
			if cursorClones[clonesCount] then
				cursorClones[clonesCount]:Destroy()
				table.remove(cursorClones, clonesCount)
			end

			for i, clone in cursorClones do
				clone.BackgroundColor3 = Color3.fromRGB(180, 33, 0):Lerp(Color3.fromRGB(62, 62, 62), i * 0.09)

				clone.ZIndex -= 1
				clone.BackgroundTransparency += 0.016
				clone.Size -= UDim2.fromOffset(1, 1)
			end

			local newClone = cursor:Clone()
			newClone.ZIndex = clonesCount - 1
			newClone.BackgroundTransparency = 0.45
			newClone.Parent = gui
			newClone.Crosshair:Destroy()
			newClone.Name = "CursorFade"

			table.insert(cursorClones, 1, newClone)
		end
	else
		cursor.Visible = false
	end

	nextCameraUpdate += deltaTime
	if nextCameraUpdate >= cameraUpdateDebounce  then
		nextCameraUpdate -= cameraUpdateDebounce
		if humanoid.MoveDirection.Magnitude > 0 and humanoid.WalkSpeed > 0 then
			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)

			cs:Start()
			if humanoid.WalkSpeed > 16 then
				cs:ShakeOnce(1.7, 3, 0.07, 0.17, Vector3.new(0.5, 0, 0.5), Vector3.new(1.7, 0, 1.7))
			else
				cs:ShakeOnce(1, 2, 0.14, 0.26, Vector3.new(0.4, 0, 0.4), Vector3.new(1, 0, 1))
			end
		end
	end

	-- TODO: Exhaustion effects
end)