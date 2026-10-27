local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local char = script.Parent
local hum = char:FindFirstChildWhichIsA("Humanoid")
local animator = hum.Animator

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)
local _animations = require(rs.Animations)

local contentProvider = game:GetService("ContentProvider")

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

local bodyState = "Standing"
local lastBodyState = "Standing"

local lastFoot = "Right"

local currentAnims = {}

local currentTool = nil
local itemState = "off"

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
