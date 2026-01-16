local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local preloader = game:GetService("ContentProvider")

local Figure = script.Parent
local Humanoid = Figure:WaitForChild("Humanoid") :: Humanoid
local hrp = Figure.HumanoidRootPart

local _camera = require(script.Parent:WaitForChild("MovementClient").CameraManager)

local lastAnim = ""
local lastIdx = 0
local lastAnimTick = 0

local currentAnimInstance: Animation = nil
local currentAnimTrack: AnimationTrack = nil
local currentAnimKeyframeHandler = nil

local currentToolAnimInst: Animation = nil
local currentToolAnimTrack: AnimationTrack = nil
local currentTool = nil

local currentStrafeAnimInst: Animation = nil
local currentStrafeTrack: AnimationTrack = nil

local _binder = require(rs.ValueBinder)
local isCrouching = false

local _animations = require(rs.Animations)

local animNames = {
	idle = 	{
		        { id = "rbxassetid://102589776866126", weight = 20 },
				{ id = "rbxassetid://92876541984160", weight = 10 },
				{ id = "rbxassetid://121471317635604", weight = 14 },
				{ id = "rbxassetid://73256303743378", weight = 5 },
				{ id = "rbxassetid://101736146642258", weight = 5, special = true, breakout = "rbxassetid://92576716611428" },

				baseSpeed = 0,

				transitionTime = 0.7,
				stopsAllAnimations = true,
			},
	idleC = {
				{ id = "rbxassetid://93535080087572", weight = 10 },
				{ id = "rbxassetid://97326003128324", weight = 10 },
				{ id = "rbxassetid://125464866116625", weight = 4, special = true, breakout = "rbxassetid://80805674101449" },

				baseSpeed = 0,

				transitionTime = 0.4,
				stopsAllAnimations = true,
			},
	walk = 	{
		        { id = "rbxassetid://87432220688072", weight = 10 },

				strafing = true,
				canStrafeTo = { "sideR", "sideL" },

				baseSpeed = 14,

				stopsAllAnimations = false,
	        },
	walkC = {
				{ id = "rbxassetid://116697082261903", weight = 10, speed = 0.87 },

				strafing = true,
				canStrafeTo = { "sideRC", "sideLC" },

				baseSpeed = 10,

				stopsAllAnimations = false,
			},
	sideR = {
		        { id = "rbxassetid://112041248275251", weight = 10, speed = 0.75 },

          		strafing = true,
          		canStrafeTo = { "walk", "backw" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	sideL = {
		        { id = "rbxassetid://123215423427424", weight = 10, speed = 0.75 },

				strafing = true,
				canStrafeTo = { "walk", "backw" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	sideRC ={
		        { id = "rbxassetid://104666471908415", weight = 10, speed = 0.67 },

          		strafing = true,
          		canStrafeTo = { "walkC", "backwC" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	sideLC ={
		        { id = "rbxassetid://89912891569657", weight = 10, speed = 0.67 },

				strafing = true,
				canStrafeTo = { "walkC", "backwC" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	backw = {
		        { id = "rbxassetid://116416462715132", weight = 10, speed = 0.75 },

				strafing = true,
				canStrafeTo = { "sideR", "sideL" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	backwC ={
		        { id = "rbxassetid://109076506686413", weight = 10, speed = 0.88 },

				strafing = true,
				canStrafeTo = { "sideRC", "sideLC" },

				baseSpeed = 10,

				stopsAllAnimations = false,
	        },
	runr =  {
		        { id = "rbxassetid://127046410605854", weight = 10, speed = 2.2 },

				baseSpeed = 28,

				stopsAllAnimations = true,
	        },
	runrC = {
		        { id = "rbxassetid://130720639601155", weight = 10, speed = 1.7 },

				baseSpeed = 18,

				stopsAllAnimations = true,
	        },
	leanS = {
				{ id = "rbxassetid://98422399315778", weight = 10, special = true, speed = 0.87 },
				{ id = "rbxassetid://108111892886638", weight = 4, special = true, speed = 0.87 },

				baseSpeed = 0,

				stopsAllAnimations = true,
			},
}

local toolAnimNames = {
	-- radio
	radiorunr = {
				{ id = _animations.GetAnimation("RadioRun"), weight = 10, speed = 2.2 },

				stopsAllAnimations = false,
			},
	radiorunrC = {
				{ id = _animations.GetAnimation("RadioRun"), weight = 10, speed = 1.7 },

				stopsAllAnimations = false,
			},
	radioidleoff = {
				{ id = _animations.GetAnimation("RadioOffIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
		    },
	radioidleCoff = {
				{ id = _animations.GetAnimation("RadioOffIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
		    },
	radioidleon = {
				{ id = _animations.GetAnimation("RadioOnIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	radioidleCon = {
				{ id = _animations.GetAnimation("RadioOnIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	radiowalk = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.8 },

				stopsAllAnimations = false,
			},
	radiowalkC = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.6 },

				stopsAllAnimations = false,
			},
	radiobackw = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.7 },

				stopsAllAnimations = false,
			},
	radiobackwC = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.4 },

				stopsAllAnimations = false,
			},
	radiosideR = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.7 },

				stopsAllAnimations = false,
			},
	radiosideRC = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.4 },

				stopsAllAnimations = false,
			},
	radiosideL = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.7 },

				stopsAllAnimations = false,
			},
	radiosideLC = {
				{ id = _animations.GetAnimation("RadioWalk"), weight = 10, speed = 0.4 },

				stopsAllAnimations = false,
			},
	-- flashlight
	flashlightrunroff = {
				{ id = _animations.GetAnimation("FlashlightOffRun"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightrunron = {
				{ id = _animations.GetAnimation("FlashlightOnRun"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightrunrCoff = {
				{ id = _animations.GetAnimation("FlashlightOffRun"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightrunrCon = {
				{ id = _animations.GetAnimation("FlashlightOnRun"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightidleoff = {
				{ id = _animations.GetAnimation("FlashlightOffIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
		    },
	flashlightidleon = {
				{ id = _animations.GetAnimation("FlashlightOnIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightidleCoff = {
				{ id = _animations.GetAnimation("FlashlightOffIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
		    },
	flashlightidleCon = {
				{ id = _animations.GetAnimation("FlashlightOnIdle"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightwalkoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightwalkon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightwalkCoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightwalkCon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightbackwoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightbackwon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightbackwCoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightbackwCon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideRoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideRon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideRCoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideRCon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideLoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideLon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideLCoff = {
				{ id = _animations.GetAnimation("FlashlightOffWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
	flashlightsideLCon = {
				{ id = _animations.GetAnimation("FlashlightOnWalk"), weight = 10, speed = 1 },

				stopsAllAnimations = false,
			},
}

local nonuniqueAnimsSinceLastSpecial = 0
local nonuniqueAnimReqForASpecial = 4

local animator = Humanoid:FindFirstChildOfClass("Animator")
if animator then
	local animTracks = animator:GetPlayingAnimationTracks()
	for _, track in ipairs(animTracks) do
		track:Stop(0)
		track:Destroy()
	end
end

for i, v in pairs(animNames) do
	local totalWeight = 0
	for _, vv in v do
		if typeof(vv) ~= "table" or not vv.weight then continue end

		totalWeight += vv.weight

		local anim = Instance.new("Animation")
		anim.AnimationId = vv.id

		task.spawn(function() preloader:PreloadAsync({anim}) end)

		if vv.breakout then
			local breakoutAnim = Instance.new("Animation")
			breakoutAnim.AnimationId = vv.breakout

			task.spawn(function()
				preloader:PreloadAsync({breakoutAnim})
				breakoutAnim:Destroy()
			end)
		end

		vv.anim = anim
	end

	if totalWeight == 0 then error("No animations in.. ".. i) end
	v.totalWeight = totalWeight
end

for i, v in pairs(toolAnimNames) do
	local totalWeight = 0
	for _, vv in v do
		if typeof(vv) ~= "table" or not vv.weight then continue end

		totalWeight += vv.weight

		local anim = Instance.new("Animation")
		anim.AnimationId = vv.id

		task.spawn(function() preloader:PreloadAsync({anim}) end)

		vv.anim = anim
	end

	if totalWeight == 0 then error("No tool animations in.. ".. i) end
	v.totalWeight = totalWeight
end

local camera = workspace.CurrentCamera
local specialAnimations = {
	-- idle special animation
	[animNames.idle[5].id] = function()
		_camera.TakeOwnership("IdleAnimator")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.AllowCharacterMovement = false

		local connect;
		local tween = ts:Create(camera, TweenInfo.new(0.4), { CFrame = Figure.CameraPart.CFrame })
		tween:Play()

		task.spawn(function()
			local length = currentAnimTrack.Length
			local startOfWaitTime = tick()
			currentAnimTrack.Stopped:Wait()

			tween:Cancel()
			task.cancel(connect)

			local timeInAnim = tick() - startOfWaitTime
			rns:UnbindFromRenderStep("CameraFollow")

			local anim = Instance.new("Animation")
			anim.AnimationId = animNames.idle[5].breakout

			if timeInAnim < length - 0.4 then
				local breakOutTrack = animator:LoadAnimation(anim)
				breakOutTrack.Priority = Enum.AnimationPriority.Idle

				breakOutTrack:Play(0.2)

				breakOutTrack.Stopped:Once(function()
					anim:Destroy()
					breakOutTrack:Destroy()
				end)
			end

			_camera.GiveUpOwnership()
		end)

		connect = task.spawn(function()
			task.wait(0.4)
			local currentCamCFrame = Figure.CameraPart.CFrame
			local wobbleTime = 0
			rns:BindToRenderStep("CameraFollow", Enum.RenderPriority.Camera.Value, function()
				wobbleTime += 0.034

				local wobble = CFrame.Angles(0, 0, math.sin(wobbleTime) * 0.02)
				local baseCFrame = Figure.CameraPart.CFrame
				local target = baseCFrame * wobble

				currentCamCFrame = currentCamCFrame:Lerp(target, 0.15)
				camera.CFrame = currentCamCFrame
			end)
		end)
	end,
	[animNames.idleC[3].id] = function()
		_camera.TakeOwnership("IdleAnimator")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.AllowCharacterMovement = false

		local connect;
		local tween = ts:Create(camera, TweenInfo.new(0.4), { CFrame = Figure.CameraPart.CFrame })
		tween:Play()

		currentAnimTrack.Stopped:Once(function()
			rns:UnbindFromRenderStep("CameraFollow")

			tween:Cancel()
			task.cancel(connect)

			local anim = Instance.new("Animation")
			anim.AnimationId = animNames.idleC[3].breakout

			local breakOutTrack = animator:LoadAnimation(anim)
			breakOutTrack.Priority = Enum.AnimationPriority.Action

			breakOutTrack:Play(0)

			breakOutTrack.Stopped:Once(function()
				anim:Destroy()
				breakOutTrack:Destroy()
			end)

			_camera.GiveUpOwnership()
		end)

		connect = task.spawn(function()
			local maxAngle = math.rad(12)

			local screenSize = camera.ViewportSize
			local center = screenSize / 2

			local currentCamCFrame = Figure.CameraPart.CFrame
			local wobbleTime = 0

			rns:BindToRenderStep("CameraFollow", Enum.RenderPriority.Camera.Value, function()
				local mousePos = uis:GetMouseLocation()
				local delta = (mousePos - center) / center

				delta = Vector2.new(math.clamp(delta.X, -1, 1), math.clamp(delta.Y, -1, 1))

				local angleX = delta.Y * maxAngle
				local angleY = delta.X * maxAngle

				local baseCFrame = Figure.CameraPart.CFrame
				local offsetCFrame = CFrame.Angles(-angleX, -angleY, 0)

				wobbleTime += 0.014

				local wobble = CFrame.Angles(0, 0, math.sin(wobbleTime) * 0.02)
				local target = baseCFrame * offsetCFrame * wobble

				currentCamCFrame = currentCamCFrame:Lerp(target, 0.15)
				camera.CFrame = currentCamCFrame
			end)
		end)
	end,
	[animNames.leanS[1].id] = function()
		_camera.TakeOwnership("IdleAnimator")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.AllowCharacterMovement = false

		local connect;
		currentAnimTrack.Stopped:Once(function()
			task.cancel(connect)

			if currentAnimInstance ~= animNames["leanS"][1].anim or currentAnimInstance ~= animNames["leanS"][2].anim then
				rns:UnbindFromRenderStep("CameraFollow")
				_camera.GiveUpOwnership()

				Figure.Head.CanCollide = true
				Figure["Left Leg"].CanCollide = true
			else
				task.delay(0.4, function()
					rns:UnbindFromRenderStep("CameraFollow")
				end)
			end
		end)

		connect = task.spawn(function()
			local maxAngle = math.rad(30)

			local screenSize = camera.ViewportSize
			local center = screenSize / 2

			local currentCamCFrame = Figure.CameraPart.CFrame
			local wobbleTime = 0

			rns:BindToRenderStep("CameraFollow", Enum.RenderPriority.Camera.Value, function()
				local mousePos = uis:GetMouseLocation()
				local delta = (mousePos - center) / center

				delta = Vector2.new(math.clamp(delta.X, -1, 1), math.clamp(delta.Y, -1, 1))

				local angleX = delta.Y * maxAngle
				local angleY = delta.X * maxAngle

				local baseCFrame = Figure.CameraPart.CFrame
				local offsetCFrame = CFrame.Angles(-angleX, -angleY, 0)

				wobbleTime += 0.014

				local wobble = CFrame.Angles(0, 0, math.sin(wobbleTime) * 0.02)
				local target = baseCFrame * offsetCFrame * wobble

				currentCamCFrame = currentCamCFrame:Lerp(target, 0.12)
				camera.CFrame = currentCamCFrame
			end)
		end)
	end,
	[animNames.leanS[2].id] = function()
		_camera.TakeOwnership("IdleAnimator")
		camera.CameraType = Enum.CameraType.Scriptable

		_camera.AllowCharacterMovement = false

		local connect;
		currentAnimTrack.Stopped:Once(function()
			task.cancel(connect)

			if currentAnimInstance ~= animNames["leanS"][1].anim or currentAnimInstance ~= animNames["leanS"][2].anim then
				rns:UnbindFromRenderStep("CameraFollow")
				_camera.GiveUpOwnership()

				Figure.Head.CanCollide = true
				Figure["Left Leg"].CanCollide = true
			else
				task.delay(0.4, function()
					rns:UnbindFromRenderStep("CameraFollow")
				end)
			end
		end)

		connect = task.spawn(function()
			local maxAngle = math.rad(30)

			local screenSize = camera.ViewportSize
			local center = screenSize / 2

			local currentCamCFrame = Figure.CameraPart.CFrame
			local wobbleTime = 0

			rns:BindToRenderStep("CameraFollow", Enum.RenderPriority.Camera.Value, function()
				local mousePos = uis:GetMouseLocation()
				local delta = (mousePos - center) / center

				delta = Vector2.new(math.clamp(delta.X, -1, 1), math.clamp(delta.Y, -1, 1))

				local angleX = delta.Y * maxAngle
				local angleY = delta.X * maxAngle

				local baseCFrame = Figure.CameraPart.CFrame
				local offsetCFrame = CFrame.Angles(-angleX, -angleY, 0)

				wobbleTime += 0.014

				local wobble = CFrame.Angles(0, 0, math.sin(wobbleTime) * 0.02)
				local target = baseCFrame * offsetCFrame * wobble

				currentCamCFrame = currentCamCFrame:Lerp(target, 0.12)
				camera.CFrame = currentCamCFrame
			end)
		end)
	end
}

local leanTween;
local itemState = "off"

local function playToolAnimation(animName, transitionTime)
	if not currentTool then
		if currentToolAnimTrack then
			currentToolAnimTrack:Stop(transitionTime)
			currentToolAnimTrack:Destroy()
		end
		return false
	end

	if toolAnimNames[currentTool.. animName.. "on"] then
		animName = currentTool.. animName.. itemState
	else animName = currentTool.. animName end

	if not toolAnimNames[animName] then return false end

	local roll = math.random(1, toolAnimNames[animName].totalWeight)
	local idx = 1

	while roll > toolAnimNames[animName][idx].weight do
		roll = roll - toolAnimNames[animName][idx].weight
		idx += 1
	end

	local anim = toolAnimNames[animName][idx].anim
	if anim == currentToolAnimInst then return end

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(transitionTime)
		currentToolAnimTrack:Destroy()
	end

	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true

	track:Play(transitionTime)

	currentToolAnimTrack = track
	currentToolAnimInst = anim

	local speed = toolAnimNames[animName][idx].speed or 1
	track:AdjustSpeed(speed)

	return true
end

local function playAnimation(animName, transitionTime)
	local roll = math.random(1, animNames[animName].totalWeight)
	local idx = 1

	local isSpecial = false
	if animNames[animName][idx].special and roll < animNames[animName][idx].weight then
		if nonuniqueAnimsSinceLastSpecial < nonuniqueAnimReqForASpecial then
			idx = 1

			animName = "idle"
			roll = math.random(1, animNames[animName].totalWeight) -- restart rolling
		end

		isSpecial = true
		nonuniqueAnimsSinceLastSpecial = 0
	end

	while roll > animNames[animName][idx].weight do
		roll = roll - animNames[animName][idx].weight
		idx += 1

		if animNames[animName][idx].special then
			if nonuniqueAnimsSinceLastSpecial < nonuniqueAnimReqForASpecial then
				idx -= 1
				if idx == 1 then -- corner case with leanS
					animName = "idle"
					roll = math.random(1, animNames[animName].totalWeight) -- restart rolling, just for idle now
				end
			end

			isSpecial = true
			nonuniqueAnimsSinceLastSpecial = 0
			break
		end
	end

	lastIdx = idx

	local anim = animNames[animName][idx].anim
	if anim == currentAnimInstance then return end

    local strafing =
	animNames[lastAnim]
	and animNames[lastAnim].strafing
	and currentAnimTrack
	and currentAnimTrack.IsPlaying
	and table.find(animNames[lastAnim].canStrafeTo, animName) ~= nil

	if strafing and anim == currentStrafeAnimInst then return end

	if leanTween and animName ~= "leanS" then leanTween:Cancel() end

	playToolAnimation(animName, transitionTime)

	if lastAnim ~= animName then nonuniqueAnimsSinceLastSpecial = 0 end
	if not strafing then
		lastAnim = animName
		lastAnimTick = tick()
	end

	nonuniqueAnimsSinceLastSpecial += 1

	if not strafing and currentAnimTrack then
		currentAnimTrack:Stop(transitionTime)
		currentAnimTrack:Destroy()
	end

	if currentStrafeTrack and (strafing or animNames[animName].stopsAllAnimations) then
		currentStrafeTrack:Stop(transitionTime)
		currentStrafeTrack:Destroy()
	end

	local track = animator:LoadAnimation(anim)
	if isSpecial then track.Priority = Enum.AnimationPriority.Action
	else track.Priority = Enum.AnimationPriority.Idle end

	track.Looped = true

	track:Play(transitionTime)

	if strafing then
		currentStrafeTrack = track
		currentStrafeAnimInst = anim
	else
		currentAnimTrack = track
		currentAnimInstance = anim
	end

	local speed = animNames[animName][idx].speed or 1
	track:AdjustSpeed(speed)

	if strafing then
		currentAnimTrack:AdjustSpeed(currentAnimTrack.Speed - 0.1)
		currentStrafeTrack:AdjustSpeed(currentStrafeTrack.Speed)
	end

	if currentAnimKeyframeHandler then currentAnimKeyframeHandler:Disconnect() end
	currentAnimKeyframeHandler = currentAnimTrack.DidLoop:Connect(function()
		if math.random() > 0 then return end

		if animName == "leanS" then nonuniqueAnimsSinceLastSpecial = 5 end
		playAnimation(animName, animNames[animName].transitionTime or 0.5)
	end)

	if isSpecial then
		if specialAnimations[animNames[animName][idx].id] then specialAnimations[animNames[animName][idx].id]() end
	end
end

local sideAnims =
{table.unpack(animNames["sideL"]), table.unpack(animNames["sideR"]),
table.unpack(animNames["sideLC"]), table.unpack(animNames["sideRC"])}

local function move()
	local direction = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.LookVector)
	local sideDirection = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.RightVector)

	if currentAnimTrack and animNames[lastAnim].baseSpeed ~= 0 then
		local speed = animNames[lastAnim][lastIdx].speed or 1
		local actualSpeed = math.lerp(0, speed, Humanoid.WalkSpeed / animNames[lastAnim].baseSpeed)

		currentAnimTrack:AdjustSpeed(actualSpeed)
	end

	local animation = "walk"
	local transition = 0.4
	if isCrouching then
		if Humanoid.WalkSpeed > 10 then
			animation = "runrC"
			transition = 1

			playAnimation(animation, transition)

			return
		end
	else
		if Humanoid.WalkSpeed > 18 then
			animation = "runr"
			transition = 0.6

			playAnimation(animation, transition)

			return
		end
	end

	if sideDirection < -0.47 then
		animation = "sideL"
		transition = 0.5

		if isCrouching then animation = animation.. "C" end
		playAnimation(animation, transition)

		return

	elseif sideDirection > 0.47 then
		animation = "sideR"
		transition = 0.5

		if isCrouching then animation = animation.. "C" end
		playAnimation(animation, transition)

		return

	else
		for _, v in sideAnims do
			if currentAnimInstance == v.anim then
				currentAnimTrack:Stop(0.3)
				currentAnimTrack:Destroy()
			end

			if currentStrafeAnimInst == v.anim then
				currentStrafeTrack:Stop(0.3)
				currentStrafeTrack:Destroy()
			end
		end
	end

	if direction < -0.5 then
		animation = "backw"
		transition = 0.4
	else
		animation = "walk"
		transition = 0.4
	end

	if lastAnim == "runr" then transition += 0.7 end

	if isCrouching then animation = animation.. "C" end
	playAnimation(animation, transition)
end

local function onRunning(speed)
	if Humanoid.MoveDirection.Magnitude <= 0 then
		if isCrouching then
			playAnimation("idleC", 0.5)
		else
			if lastAnim == "leanS" and lastAnimTick + 0.1 < tick() then
				playAnimation("idle", 0.7)
			else
				local params = RaycastParams.new()
				params.RespectCanCollide = true

				local raycast = workspace:Raycast(hrp.Position, hrp.CFrame.LookVector * -1, params)
				if raycast and raycast.Instance:HasTag("Wall") and raycast.Distance < 1.4 then
					Figure.Head.CanCollide = false
					Figure["Left Leg"].CanCollide = false

					nonuniqueAnimsSinceLastSpecial += 3
					playAnimation("leanS", 0.28)
				else
					playAnimation("idle", 0.7)
				end
			end
		end

		return
	end

	if speed > 0.01 then
		move()
	else
		if isCrouching then
			playAnimation("idleC", 0.5)
		else
			playAnimation("idle", 0.7)
		end
	end
end

Humanoid.Running:Connect(onRunning)
_binder.Subscribe("IsCrouched", function(value)
	isCrouching = value

	if currentStrafeTrack then
		currentStrafeTrack:Stop(0.2)
		currentStrafeTrack:Destroy()
	end

	onRunning(1)
end)

_binder.Subscribe("RadioPulledOut", function()
	currentTool = "radio"
	playToolAnimation(lastAnim, 0.3)
end)

_binder.Subscribe("RadioPulledBack", function()
	currentTool = nil
	itemState = "off"

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(0)
		currentToolAnimTrack:Destroy()
	end
	currentToolAnimInst = nil
end)

_binder.Subscribe("RadioTurned", function(value)
	if value then itemState = "on" else itemState = "off" end
	playToolAnimation(lastAnim, 0.4)
end)

_binder.Subscribe("RadioThrownOut", function()
	currentTool = nil
	itemState = "off"

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(0)
		currentToolAnimTrack:Destroy()
	end
	currentToolAnimInst = nil
end)

_binder.Subscribe("FlashlightPulledOut", function()
	currentTool = "flashlight"
	playToolAnimation(lastAnim, 0.3)
end)

_binder.Subscribe("FlashlightPulledBack", function()
	currentTool = nil
	itemState = "off"

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(0)
		currentToolAnimTrack:Destroy()
	end
	currentToolAnimInst = nil
end)

_binder.Subscribe("FlashlightToggled", function(value)
	if value then itemState = "on" else itemState = "off" end
	playToolAnimation(lastAnim, 0.4)
end)

_binder.Subscribe("FlashlightThrownOut", function()
	currentTool = nil
	itemState = "off"

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(0)
		currentToolAnimTrack:Destroy()
	end
	currentToolAnimInst = nil
end)

_binder.Subscribe("FlashlightDiscarded", function()
	currentTool = nil
	itemState = "off"

	if currentToolAnimTrack then
		currentToolAnimTrack:Stop(0)
		currentToolAnimTrack:Destroy()
	end
	currentToolAnimInst = nil
end)

local exhaustionOverlayAnim: Animation
local exhaustionOverlayAnimTrack: AnimationTrack
_binder.Subscribe("ExhaustionStage", function(value)
	if value > 1 then
		if not exhaustionOverlayAnim then
			local animId = _animations.GetAnimation("ExhaustedOverlay")
			exhaustionOverlayAnim = Instance.new("Animation")
			exhaustionOverlayAnim.AnimationId = animId
		end

		local track = animator:LoadAnimation(exhaustionOverlayAnim)
		track.Priority = Enum.AnimationPriority.Idle

		track:Play(0.8, 0.27, 1.4)

		exhaustionOverlayAnimTrack = track
	else
		if exhaustionOverlayAnimTrack then
			exhaustionOverlayAnimTrack:Stop(1.4)
			exhaustionOverlayAnimTrack:Destroy()
		end
	end
end)

-- initialize to idle
playAnimation("idle", 0)