local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local char = script.Parent
local hum = char:FindFirstChildWhichIsA("Humanoid")
local animator = hum.Animator

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)
local _animations = require(rs.Animations)

local contentProvider = game:GetService("ContentProvider")

local isCrouching = false

local idleAnims = {
	["standing"] = {
		{
			id = _animations.GetAnimation("IdleStanding"),
		},
		{
			id = _animations.GetAnimation("IdleStandingArms"),
		},
		{
			id = _animations.GetAnimation("IdleStandingArmsBehind"),
		},
	},
	["walking"] = {
		{
			id = _animations.GetAnimation("IdleWalkingArmsFree"),
			speed = 17.5
		},
		{
			id = _animations.GetAnimation("IdleWalkingBothArms"),
			speed = 17.5
		},
		{
			id = _animations.GetAnimation("IdleWalking"),
			speed = 17.5
		},
	},
	["running"] = {
		{
			id = _animations.GetAnimation("IdleRunning"),
			speed = 16
		},
	},
	["sideStepping"] = {
		{
			id = _animations.GetAnimation("IdleSidestepping"),
			speed = 22
		},
	},
	["backtrack"] = {
		{
			id = _animations.GetAnimation("IdleBacktracking"),
			speed = 19
		},
	},
	["prone"] = {
		{
			id = _animations.GetAnimation("IdleProne"),
			speed = 8
		},
		{
			id = _animations.GetAnimation("IdleProneArms"),
			speed = 8
		},
	}
}

for _, v in pairs(idleAnims) do
	for _, vv in pairs(v) do
		vv.anim = Instance.new("Animation")
		vv.anim.AnimationId = vv.id

		task.spawn(function() contentProvider:PreloadAsync({vv.anim}) end)
	end
end

local legAnims = {
	["walkFrontRight"] = {
		id = _animations.GetAnimation("WalkFrontwardsRight"),
		speed = 14
	},
	["walkFrontLeft"] = {
		id = _animations.GetAnimation("WalkFrontwardsLeft"),
		speed = 14
	},
	["walkBackRight"] = {
		id = _animations.GetAnimation("WalkBackwardsRight"),
		speed = 14
	},
	["walkBackLeft"] = {
		id = _animations.GetAnimation("WalkBackwardsLeft"),
		speed = 14
	},
	["walkLeft"] = {
		id = _animations.GetAnimation("WalkLeft"),
		speed = 11.5
	},
	["walkRight"] = {
		id = _animations.GetAnimation("WalkRight"),
		speed = 11.5
	},
	["runRight"] = {
		id = _animations.GetAnimation("RunRight"),
		speed = 15.5
	},
	["runLeft"] = {
		id = _animations.GetAnimation("RunLeft"),
		speed = 15.5
	},
}

for _, v in pairs(legAnims) do
	v.anim = Instance.new("Animation")
	v.anim.AnimationId = v.id

	task.spawn(function() contentProvider:PreloadAsync({v.anim}) end)
end

local toolAnimations = {
	["idleflashlighton"] = {
		{
			id = _animations.GetAnimation("FlashlightOnIdle")
		},
	},
	["idleflashlightoff"] = {
		{
			id = _animations.GetAnimation("FlashlightOffIdle")
		},
	},
	["walkflashlighton"] = {
		{
			id = _animations.GetAnimation("FlashlightOnWalk")
		},
	},
	["walkflashlightoff"] = {
		{
			id = _animations.GetAnimation("FlashlightOffWalk")
		},
	},
	["runflashlighton"] = {
		{
			id = _animations.GetAnimation("FlashlightOnRun")
		},
	},
	["runflashlightoff"] = {
		{
			id = _animations.GetAnimation("FlashlightOffRun")
		},
	},
	["proneflashlighton"] = {
		{
			id = _animations.GetAnimation("FlashlightOnProne"),
			speed = 6
		},
	},
	["proneflashlightoff"] = {
		{
			id = _animations.GetAnimation("FlashlightOffProne"),
			speed = 6
		},
	},
	["crawlflashlighton"] = {
		{
			id = _animations.GetAnimation("FlashlightOnCrawl"),
			speed = 6
		},
	},
	["crawlflashlightoff"] = {
		{
			id = _animations.GetAnimation("FlashlightOffCrawl"),
			speed = 6
		},
	},
	["idleradioon"] = {
		{
			id = _animations.GetAnimation("RadioOnIdle")
		},
	},
	["idleradiooff"] = {
		{
			id = _animations.GetAnimation("RadioOffIdle")
		},
	},
	["walkradioon"] = {
		{
			id = _animations.GetAnimation("RadioWalk"),
			speed = 10
		},
	},
	["walkradiooff"] = {
		{
			id = _animations.GetAnimation("RadioWalk"),
			speed = 10
		},
	},
	["runradioon"] = {
		{
			id = _animations.GetAnimation("RadioRun"),
			speed = 14
		},
	},
	["runradiooff"] = {
		{
			id = _animations.GetAnimation("RadioRun"),
			speed = 14
		},
	},
	["proneradioon"] = {
		{
			id = _animations.GetAnimation("RadioOnProne"),
			speed = 6
		},
	},
	["proneradiooff"] = {
		{
			id = _animations.GetAnimation("RadioOffProne"),
			speed = 6
		},
	},
	["crawlradioon"] = {
		{
			id = _animations.GetAnimation("RadioOnCrawl"),
			speed = 3
		},
	},
	["crawlradiooff"] = {
		{
			id = _animations.GetAnimation("RadioOffCrawl"),
			speed = 3
		},
	},
}

for _, v in pairs(toolAnimations) do
	for _, vv in pairs(v) do
		vv.anim = Instance.new("Animation")
		vv.anim.AnimationId = vv.id

		task.spawn(function() contentProvider:PreloadAsync({vv.anim}) end)
	end
end

local crouchAnims = {
	["standing"] = {
		{
			id = _animations.GetAnimation("IdleStandingCrouched"),
		},
		{
			id = _animations.GetAnimation("IdleStandingArmsCrouched"),
		},
	},
	["walking"] = {
		{
			id = _animations.GetAnimation("IdleWalkingCrouched"),
			speed = 16
		},
		{
			id = _animations.GetAnimation("IdleWalkingArmsCrouched"),
			speed = 16
		},
	},
	["backtrack"] = {
		{
			id = _animations.GetAnimation("IdleBacktrackingCrouched"),
			speed = 12
		},
	},
	["sidestepping"] = {
		{
			id = _animations.GetAnimation("IdleSidesteppingCrouched"),
			speed = 15
		},
	},
	["run"] = {
		{
			id = _animations.GetAnimation("CoverRunningIdle"),
			speed = 14
		},
	}
}

for _, v in pairs(crouchAnims) do
	for _, vv in pairs(v) do
		vv.anim = Instance.new("Animation")
		vv.anim.AnimationId = vv.id

		task.spawn(function() contentProvider:PreloadAsync({vv.anim}) end)
	end
end

local crouchLegAnims = {
	["walkFrontRight"] = {
		id = _animations.GetAnimation("WalkFrontwardsRightCrouched"),
		speed = 16
	},
	["walkFrontLeft"] = {
		id = _animations.GetAnimation("WalkFrontwardsLeftCrouched"),
		speed = 16
	},
	["walkBackRight"] = {
		id = _animations.GetAnimation("WalkBackwardsRightCrouched"),
		speed = 18
	},
	["walkBackLeft"] = {
		id = _animations.GetAnimation("WalkBackwardsLeftCrouched"),
		speed = 18
	},
	["walkLeft"] = {
		id = _animations.GetAnimation("WalkLeftCrouched"),
		speed = 12
	},
	["walkRight"] = {
		id = _animations.GetAnimation("WalkRightCrouched"),
		speed = 12
	},
	["runRight"] = {
		id = _animations.GetAnimation("RunRightCrouched"),
		speed = 12
	},
	["runLeft"] = {
		id = _animations.GetAnimation("RunLeftCrouched"),
		speed = 12
	},
}

for _, v in pairs(crouchLegAnims) do
	v.anim = Instance.new("Animation")
	v.anim.AnimationId = v.id

	task.spawn(function() contentProvider:PreloadAsync({v.anim}) end)
end

local proneAnims = {
	["crawlFrontwardsRight"] = {
		id = _animations.GetAnimation("CrawlFrontwardsRight"),
		speed = 10
	},
	["crawlFrontwardsLeft"] = {
		id = _animations.GetAnimation("CrawlFrontwardsLeft"),
		speed = 10
	},
	["crawlSidewaysRight"] = {
		id = _animations.GetAnimation("CrawlSidewaysRight"),
		speed = 8
	},
	["crawlSidewaysLeft"] = {
		id = _animations.GetAnimation("CrawlSidewaysLeft"),
		speed = 8
	},
	["crawlBackwardsRight"] = {
		id = _animations.GetAnimation("CrawlBackwardsRight"),
		speed = 6.5
	},
	["crawlBackwardsLeft"] = {
		id = _animations.GetAnimation("CrawlBackwardsLeft"),
		speed = 6.5
	},
}

for _, v in pairs(proneAnims) do
	v.anim = Instance.new("Animation")
	v.anim.AnimationId = v.id

	task.spawn(function() contentProvider:PreloadAsync({v.anim}) end)
end

local bodyState = "Standing"
local lastBodyState = "Standing"

local lastFoot = "Right"

local currentAnims = {}

local currentTool = nil
local itemState = "off"

local function killAnim(id, transitionTime)
	local anim = currentAnims[id]
	if not anim then return end

	local track = anim.track

	track:Stop(transitionTime)
	track:Destroy()

	currentAnims[id] = nil
end

local function playAnimation(id, name, animName, transitionTime)
	local anim = currentAnims[id]
	if not anim then
		currentAnims[id] = {}
		anim = currentAnims[id]
	end

	if name == anim.name then return end
	if anim.track then
		anim.track:Stop(transitionTime)
		anim.track:Destroy()

		if id == "main" then
			if lastFoot == "Right" then lastFoot = "Left" else lastFoot = "Right" end
		end
	end

	if animName["speed"] then
		anim.baseSpeed = id == "main" and animName.speed or animName.speed - 2.5
	end

	anim.name = name
	anim.anim = animName.anim
	anim.track = animator:LoadAnimation(anim.anim)

	local priority = Enum.AnimationPriority.Idle
	if id == "tool" then
		priority = Enum.AnimationPriority.Action
	elseif isCrouching and id == "idle" then
		priority = Enum.AnimationPriority.Movement
	end

	anim.track.Priority = priority

	anim.track:Play(transitionTime)
	anim.track.Looped = true
end

local toggleable = {"flashlight", "radio"}
local function playToolAnimation(transitionTime)
	if not currentTool then return end

	local currentState = currentAnims["main"].name
	if bodyState == "Prone" then
		if string.sub(currentState, 1, 5) == "crawl" then
			local animName = "crawl".. currentTool
			if table.find(toggleable, currentTool) then animName = animName.. itemState end

			playAnimation("tool", "crawl".. itemState, toolAnimations[animName][math.random(1, #toolAnimations[animName])], transitionTime)
		else
			local animName = "prone".. currentTool
			if table.find(toggleable, currentTool) then animName = animName.. itemState end

			playAnimation("tool", "prone".. itemState, toolAnimations[animName][math.random(1, #toolAnimations[animName])], transitionTime)
		end
	else
		if currentState == "run" then
			local animName = "run".. currentTool
			if table.find(toggleable, currentTool) then animName = animName.. itemState end

			playAnimation("tool", "run".. itemState, toolAnimations[animName][math.random(1, #toolAnimations[animName])], transitionTime)
		elseif string.sub(currentState, 1, 4) == "walk" then
			local animName = "walk".. currentTool
			if table.find(toggleable, currentTool) then animName = animName.. itemState end

			playAnimation("tool", "walk".. itemState, toolAnimations[animName][math.random(1, #toolAnimations[animName])], transitionTime)
		else
			local animName = "idle".. currentTool
			if table.find(toggleable, currentTool) then animName = animName.. itemState end

			playAnimation("tool", "idle".. itemState, toolAnimations[animName][math.random(1, #toolAnimations[animName])], transitionTime)
		end
	end
end

local function playNewAnim()
	local facingDirection = char.HumanoidRootPart.CFrame.LookVector
	local moveDirection = hum.MoveDirection.Unit
	local lookDot = facingDirection:Dot(moveDirection)

	local moveDir = char.HumanoidRootPart.CFrame:VectorToObjectSpace(hum.MoveDirection)

	if bodyState == "Crouched" then
		if hum.WalkSpeed >= 12 then
			playAnimation("main", "run", crouchLegAnims["run".. lastFoot], 0.8)
			playAnimation("idle", "running", crouchAnims["run"][math.random(1, #crouchAnims["run"])], 0.8)

			playToolAnimation(0.8)
			return
		end

		if lookDot >= 0.1 then
			playAnimation("main", "walkFront", crouchLegAnims["walkFront".. lastFoot], 0.6)
			playAnimation("idle", "walking", crouchAnims["walking"][math.random(1, #crouchAnims["walking"])], 0.6)
			if moveDir.X >= 0.2 then
				playAnimation("strafe", "walkRight", crouchLegAnims["walkRight"], 0.6)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			elseif moveDir.X <= -0.2 then
				playAnimation("strafe", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			else
				killAnim("strafe", 0.6)
			end
		elseif lookDot <= -0.1 then
			playAnimation("main", "walkBack", crouchLegAnims["walkBack".. lastFoot], 0.6)
			playAnimation("idle", "backtrack", crouchAnims["backtrack"][math.random(1, #crouchAnims["backtrack"])], 0.6)
			if moveDir.X >= 0.2 then
				playAnimation("strafe", "walkRight", crouchLegAnims["walkRight"], 0.6)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			elseif moveDir.X <= -0.2 then
				playAnimation("strafe", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			else
				killAnim("strafe", 0.6)
			end
		else
			playAnimation("idle", "sidestep", crouchAnims["sidestepping"][math.random(1, #crouchAnims["sidestepping"])], 0.6)
			if moveDir.X >= 0.1 then
				playAnimation("main", "walkRight", crouchLegAnims["walkRight"], 0.6)
			elseif moveDir.X <= -0.1 then
				playAnimation("main", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
			end
		end

		playToolAnimation(0.6)
	elseif bodyState == "Prone" then
		if lookDot >= 0.1 then
			playAnimation("main", "crawlFrontwards", proneAnims["crawlFrontwards".. lastFoot], 0.5)
		elseif lookDot <= -0.1 then
			playAnimation("main", "crawlBackwards", proneAnims["crawlBackwards".. lastFoot], 0.3)
		else
			if moveDir.X >= 0.1 then
				playAnimation("main", "crawlRight", proneAnims["crawlSidewaysRight"], 0.4)
			elseif moveDir.X <= -0.1 then
				playAnimation("main", "crawlLeft", proneAnims["crawlSidewaysLeft"], 0.4)
			end
		end

		killAnim("idle", 0.6)
		killAnim("strafe", 0.6)
		playToolAnimation(0.6)
	else
		if lookDot >= 0.1 then
			if hum.WalkSpeed >= 18 then
				playAnimation("main", "run", legAnims["run".. lastFoot], 0.6)
				playAnimation("idle", "running", idleAnims["running"][math.random(1, #idleAnims["running"])], 0.6)

				playToolAnimation(0.6)
				return
			end

			playAnimation("main", "walkFront", legAnims["walkFront".. lastFoot], 0.4)
			playAnimation("idle", "walking", idleAnims["walking"][math.random(1, #idleAnims["walking"])], 0.7)
			if moveDir.X >= 0.2 then
				playAnimation("strafe", "walkRight", legAnims["walkRight"], 0.4)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			elseif moveDir.X <= -0.2 then
				playAnimation("strafe", "walkLeft", legAnims["walkLeft"], 0.4)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			else
				killAnim("strafe", 0.4)
			end
		elseif lookDot <= -0.1 then
			playAnimation("main", "walkBack", legAnims["walkBack".. lastFoot], 0.4)
			playAnimation("idle", "backtrack", idleAnims["backtrack"][math.random(1, #idleAnims["backtrack"])], 0.7)
			if moveDir.X >= 0.2 then
				playAnimation("strafe", "walkRight", legAnims["walkRight"], 0.4)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			elseif moveDir.X <= -0.2 then
				playAnimation("strafe", "walkLeft", legAnims["walkLeft"], 0.4)
				currentAnims["strafe"].track:AdjustWeight(0.9)
			else
				killAnim("strafe", 0.4)
			end
		else
			playAnimation("idle", "sidestep", idleAnims["sideStepping"][math.random(1, #idleAnims["sideStepping"])], 0.7)
			if moveDir.X >= 0.1 then
				playAnimation("main", "walkRight", legAnims["walkRight"], 0.4)
			elseif moveDir.X <= -0.1 then
				playAnimation("main", "walkLeft", legAnims["walkLeft"], 0.4)
			end

			killAnim("strafe", 0.4)
		end

		playToolAnimation(0.4)
	end
end

rns.RenderStepped:Connect(function()
	if hum.MoveDirection.Magnitude > 0.9 then
		playNewAnim()
	else
		if bodyState == "Crouched" then
			playAnimation("main", "standing", crouchAnims["standing"][math.random(1, #crouchAnims["standing"])], 0.7)
			playToolAnimation(0.7)
		elseif bodyState == "Prone" then
			playAnimation("main", "prone", idleAnims["prone"][math.random(1, #idleAnims["prone"])], 0.7)
			playToolAnimation(0.7)
		else
			playAnimation("main", "standing", idleAnims["standing"][math.random(1, #idleAnims["standing"])], 0.7)
			playToolAnimation(0.7)
		end

		killAnim("idle", 0.7)
		killAnim("strafe", 0.4)
	end
end)

local crouchDownAnim = Instance.new("Animation")
crouchDownAnim.AnimationId = _animations.GetAnimation("CrouchDown")

local crouchUpAnim = Instance.new("Animation")
crouchUpAnim.AnimationId = _animations.GetAnimation("CrouchUp")

local goProneAnim = Instance.new("Animation")
goProneAnim.AnimationId = _animations.GetAnimation("GoProne")

local getUpProneAnim = Instance.new("Animation")
getUpProneAnim.AnimationId = _animations.GetAnimation("GetUpProne")

contentProvider:PreloadAsync({crouchDownAnim, crouchUpAnim, goProneAnim, getUpProneAnim})

_binder.Subscribe("IsCrouched", function(value)
	if value then
		lastBodyState = bodyState
		bodyState = "Crouched"

		if lastBodyState == "Standing" then
			if not _checker.HasBlock(nil, "Running") then
				killAnim("main", 0.6)

				local track = animator:LoadAnimation(crouchDownAnim)
				track:Play(0.6)

				track.Stopped:Wait()
			end
		else
			killAnim("main", 0.6)

			local track = animator:LoadAnimation(getUpProneAnim)
			track:Play(0.6)
			track:AdjustSpeed(0.76)

			track.Stopped:Wait()
		end

		killAnim("strafe", 0.6)
		if not _checker.HasBlock(nil, "Running") then killAnim("idle", 0.6) end

		if hum.MoveDirection.Magnitude > 0.01 then
			playNewAnim()
		else
			playAnimation("main", "standing", crouchAnims["standing"][1], 0.3)
			playToolAnimation(0.6)
		end
	end
end)

_binder.Subscribe("IsProne", function(value)
	if value then
		lastBodyState = bodyState
		bodyState = "Prone"

		if not _checker.HasBlock(nil, "PanicFalling") then
			local track = animator:LoadAnimation(goProneAnim)
			track:Play(0.6)

			track.Stopped:Wait()

			killAnim("strafe", 0.6)
			killAnim("idle", 0.6)
		end

		if hum.MoveDirection.Magnitude > 0.01 then
			playNewAnim()
		else
			playAnimation("main", "prone", idleAnims["prone"][2], 0.6)
			playToolAnimation(0.6)
		end
	end
end)

_binder.Subscribe("IsStanding", function(value)
	if value then
		lastBodyState = bodyState
		bodyState = "Standing"

		if lastBodyState == "Crouched" then
			if not _checker.HasBlock(nil, "Running") then
				killAnim("main", 0.6)

				local track = animator:LoadAnimation(crouchUpAnim)
				track:Play(0.6)

				track.Stopped:Wait()
			end
		end

		killAnim("strafe", 0.6)
		if not _checker.HasBlock(nil, "Running") then killAnim("idle", 0.6) end

		if hum.MoveDirection.Magnitude > 0.01 then
			playNewAnim()
		else
			playAnimation("main", "standing", idleAnims["standing"][1], 0.6)
			playToolAnimation(0.6)
		end
	end
end)

_binder.Subscribe("IsRunning", function()
	if hum.WalkSpeed > 20 then
		local multiplier = hum.WalkSpeed / 20
		hum:MoveTo(char.HumanoidRootPart.Position + char.HumanoidRootPart.CFrame.LookVector * 4 * multiplier)

		local reached = false
		hum.MoveToFinished:Once(function()
			reached = true

			killAnim("strafe", 0.6)
			killAnim("idle", 0.6)

			if hum.MoveDirection.Magnitude > 0.01 then
				playNewAnim()
			else
				playAnimation("main", "standing", idleAnims["standing"][math.random(1, #idleAnims["standing"])], 0.7)
				playToolAnimation(0.7)
			end
		end)

		repeat playNewAnim() task.wait(0.05) until reached
	end
end)

hum.Running:Connect(function(speed)
	if hum.MoveDirection.Magnitude > 0.01 and hum.WalkSpeed >= 18 then
		playAnimation("main", "run", legAnims["run".. lastFoot], 0.6)
		playAnimation("idle", "running", idleAnims["running"][math.random(1, #idleAnims["running"])], 0.6)
	else
		if not currentAnims["main"] or currentAnims["main"].name == "run" then playNewAnim() end
	end
end)

rns.Heartbeat:Connect(function()
	for i, v in pairs(currentAnims) do
		if not v.baseSpeed then continue end

		local animSpeed = hum.WalkSpeed / v.baseSpeed
		v.track:AdjustSpeed(animSpeed)
	end
end)

_binder.Subscribe("RadioPulledOut", function()
	currentTool = "radio"
	playToolAnimation(0.4)
end)

_binder.Subscribe("RadioPulledBack", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

_binder.Subscribe("RadioTurned", function(value)
	if value then itemState = "on" else itemState = "off" end
	playToolAnimation(0.4)
end)

_binder.Subscribe("RadioThrownOut", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

_binder.Subscribe("RadioDiscarded", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

_binder.Subscribe("FlashlightPulledOut", function()
	currentTool = "flashlight"
	playToolAnimation(0.4)
end)

_binder.Subscribe("FlashlightPulledBack", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

_binder.Subscribe("FlashlightToggled", function(value)
	if value then itemState = "on" else itemState = "off" end
	playToolAnimation(0.4)
end)

_binder.Subscribe("FlashlightThrownOut", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

_binder.Subscribe("FlashlightDiscarded", function()
	currentTool = nil
	itemState = "off"

	killAnim("tool", 0.4)
end)

local exhaustionOverlayAnim: Animation
local exhaustionOverlayAnimTrack: AnimationTrack
_binder.Subscribe("ExhaustionStage", function(value)
	if true then return end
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

playAnimation("main", "standing", idleAnims["standing"][math.random(1, #idleAnims["standing"])], 0.6)