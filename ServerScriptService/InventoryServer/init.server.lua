local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)

local _audio = require(sss.AudioEngine)

local function playRandomSound(playOn, animLength: number)
	local doIwantASound = math.random()
	if doIwantASound > 0 then
		local delay = math.random(0, animLength * 100) / 100
		task.delay(delay, function() _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", playOn, 0.36) end)
	end
end

local function checkForPullOutAnim(player)
	local animator = player.Character.Humanoid.Animator
	local pullOut = _animlist.GetAnimation("RadioPullOut")
	for _, v in ipairs(animator:GetPlayingAnimationTracks()) do
		if v.Animation.AnimationId == pullOut and v.TimePosition <= 0.54 then return true end
	end

	return false
end

local function flickerLerp(instance, property, startValue, endValue, duration)
	local startTime = tick()
	local connection
	connection = rns.Heartbeat:Connect(function()
		local elapsed = tick() - startTime
		local t = math.clamp(elapsed / duration, 0, 1)
		local flicker = math.abs(math.sin(elapsed * 15)) * (0.6 + math.random(-20, 20) / 100)
 		local currentValue = startValue + (endValue - startValue) * math.clamp(t + flicker, 0, 1)
		instance[property] = currentValue
		if t >= 1 then
			instance[property] = endValue
			connection:Disconnect()
		end
	end)
end

local function toggleFlashlight(flashlight)
	local flashState = require(flashlight.FlashlightData).Enabled
	if flashState then
		flickerLerp(flashlight.LightAttach.SurfaceLight, "Brightness", 12, 0, 0.2)
		flickerLerp(flashlight.LightAttach.SurfaceLight, "Range", 25, 0, 0.2)
		task.delay(0.2, function() flashlight.LightAttach.SurfaceLight.Enabled = false end)
	else
		flickerLerp(flashlight.LightAttach.SurfaceLight, "Brightness", 0, 12, 1.4)
		flickerLerp(flashlight.LightAttach.SurfaceLight, "Range", 0, 25, 1.4)

		flashlight.LightAttach.SurfaceLight.Enabled = true
		_audio.playOnce(rs.Sounds.Inventory, "FlashlightWarmup", flashlight, 0.13)
	end

	_audio.playOnce(rs.Sounds.Inventory, "FlashlightToggle", flashlight, 0.4)
	require(flashlight.FlashlightData).Enabled = not flashState
end

pls.PlayerAdded:Connect(function(player)
    local inventoryData = script.InventoryData:Clone()
    inventoryData.Parent = player
end)

local flashLightConnects = {}

local actions = {
    ["FLASHLIGHT"] = function(player, state)
        if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Running", "Crouching"}, false) then return end
        if state ~= "Began" then return end

        if _checker.HasBlock(player, "FlashlightPulledOut") then
            local flashState = require(player.Character.Flashlight.FlashlightData).Enabled
            if flashState then
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOffPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						_checker.RemoveBlock(player, "FlashlightPulledOut")
						_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
					end,
					priority = Enum.AnimationPriority.Action2
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingPulledBack", 2, "FLASHLIGHT", true)
            else
				local anim = _animation.new(_animlist.GetAnimation("FlashlightPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						_checker.RemoveBlock(player, "FlashlightPulledOut")
						_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
					end,
					priority = Enum.AnimationPriority.Action2
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingPulledBack", 2, "FLASHLIGHT", true)
            end
        else
            local anim = _animation.new(_animlist.GetAnimation("FlashlightPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
					_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
				end,
				priority = Enum.AnimationPriority.Action2
			})

			local predictTime = anim.animTrack.Length - 0.34
			_binder.tellSomethingPredicted("FlashlightPulledOut", player, predictTime)

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "FlashlightBeingPulledOut", 2, "FLASHLIGHT", true)
        end
    end,
    ["USE_ITEM"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Running", "Crouching"}, false) then return end
        if state ~= "Began" then return end

        if _checker.HasBlock(player, "FlashlightBeingPulledOut") and checkForPullOutAnim(player) then
			local oldPullOut = _animation.GetAnimationById(_animlist.GetAnimation("FlashlightPullOut"))
			if not oldPullOut then return end


        else
            local flashState = require(player.Character.Flashlight.FlashlightData).Enabled
            if flashState then
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOff"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
					priority = Enum.AnimationPriority.Action2
				})

				_binder.tellSomethingPredicted("FlashlightToggled", player, 0.4, true)
				task.delay(0.4, function() toggleFlashlight(player.Character.Flashlight) end)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 2, "FLASHLIGHT", true)
            else
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOn"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
					priority = Enum.AnimationPriority.Action2
				})

				_binder.tellSomethingPredicted("FlashlightToggled", player, 0.4, true)
				task.delay(0.4, function() toggleFlashlight(player.Character.Flashlight) end)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 2, "FLASHLIGHT", true)
            end
        end
    end,
    ["THROW"] = function(player, state)
        
    end
}

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if _checker.HasBlockOfGroup(player, "RADIO") or not require(player.InventoryData).HasFlashlight then return end
	if control.owner ~= "FLASHLIGHT" then return end

	actions[control.action](player, state)
end)