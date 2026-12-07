local Simulation = {}

local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")
local cs = game:GetService("CollectionService")

local _itemData = require(script.ItemDatas.GlobalData)

local _animation = require(rs.VisualEffects.AnimatingModule)
local _procedural = require(rs.VisualEffects.ProceduralAnimator)

local _walk = require(rs.Handlers.WalkStateHandler)

local _audio = require(rs.AudioHandler)
local _helpers = require(rs.NetworkingHelpers)

local scheduler = require(rs.ActionScheduler)
local checker = require(rs.ActionChecker)
local binder = require(rs.ValueBinder)
local simState = require(rs.SimState)

local tertiaryInputs: { [Player]: any } = {}

local function playRandomSound(playOn, animLength: number)
	local doIwantASound = _helpers.networkSafeRange(0, 100, playOn:GetAttribute("SoundSeed"))
	if doIwantASound > 50 then
		local delay = _helpers.networkSafeRange(0, animLength * 100, playOn:GetAttribute("SoundSeed")) / 100
		task.delay(delay, function() _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", playOn, 0.36) end)
	end
end

local function toggleFlashlight(flashlight, player, sound)
	if not sound then sound = true end

	local flashState = require(flashlight.FlashlightData)
	if flashState.Enabled then
		if type(flashState.ChargeConnect) == "function" or type(flashState.ChargeConnect) == "thread" then
			task.cancel(flashState.ChargeConnect)
		else
			if flashState.ChargeConnect then flashState.ChargeConnect:Disconnect() end
		end
		flashState.FlashPredict = nil

		flashState.ChargeConnect = rns.Heartbeat:Connect(function(deltaTime)
			flashState.Charge = math.min(flashState.Charge + deltaTime, 600)
			if flashState.Charge == 600 then flashState.ChargeConnect:Disconnect() end
		end)

		local soundInstance = flashlight:FindFirstChild("HighChargeHum") or flashlight:FindFirstChild("LowChargeHum")
		if soundInstance then
			ts:Create(soundInstance, TweenInfo.new(1), { Volume = 0 }):Play()
			task.delay(1, function()
				soundInstance:Destroy()
				soundInstance = nil
			end)
		end

		flickerLerp(flashlight.LightAttach.InnerRing, "Brightness", require(flashlight.FlashlightData).InnerBrightness, 0, 0.2)
		flickerLerp(flashlight.LightAttach.InnerRing, "Range", require(flashlight.FlashlightData).InnerRange, 0, 0.2)
		flickerLerp(flashlight.LightAttach.OuterRing, "Brightness", require(flashlight.FlashlightData).OuterBrightness, 0, 0.2)
		flickerLerp(flashlight.LightAttach.OuterRing, "Range", require(flashlight.FlashlightData).OuterRange, 0, 0.2)

		flickerLerp(flashlight.VolumetricLight.Part1, "Transparency", flashlight.VolumetricLight.Part1.Transparency, 1, 0.2)

		flashlight.LightsBlock.LightSurface.MaxDistance = 0.001
		cs:RemoveTag(flashlight.LightsBlock.LightSurface, "LightSurface")

		task.delay(0.2, function()
			flashlight.LightAttach.InnerRing.Enabled = false
			flashlight.LightAttach.OuterRing.Enabled = false

			flashlight.LightAttach.VolumetricLight:Destroy()
			flashlight.VolumetricLight.Part1 = nil
		end)
	else
		if flashState.Charge <= 30 then return end
		if flashState.IsMalfunctioning then return end

		task.spawn(function()
			local volumetricLight = rs.Effects.VolumetricPart:Clone()
			volumetricLight.Name = "VolumetricLight"
			volumetricLight.Parent = flashlight.LightAttach

			flashlight.VolumetricLight.Part1 = volumetricLight
			flickerLerp(flashlight.VolumetricLight.Part1, "Transparency", flashlight.VolumetricLight.Part1.Transparency, 0.9, 0.8)
		end)

		flickerLerp(flashlight.LightAttach.InnerRing, "Brightness", 0, require(flashlight.FlashlightData).InnerBrightness, 0.8)
		flickerLerp(flashlight.LightAttach.InnerRing, "Range", 0, require(flashlight.FlashlightData).InnerRange, 0.8)
		flickerLerp(flashlight.LightAttach.OuterRing, "Brightness", 0, require(flashlight.FlashlightData).OuterBrightness, 0.8)
		flickerLerp(flashlight.LightAttach.OuterRing, "Range", 0, require(flashlight.FlashlightData).OuterRange, 0.8)

		if flashState.ChargeConnect then flashState.ChargeConnect:Disconnect() end

		local soundInstance = nil
		flashState.ChargeConnect = task.delay(0.8, function()
			flashState.ChargeConnect = rns.Heartbeat:Connect(function(dt)
				flashState.Charge = math.max(flashState.Charge - dt, 0)
				flashState.MalfunctionImmunity = math.max(flashState.MalfunctionImmunity - dt, 0)

				if player ~= nil and flashState.FlashPredict == nil and flashState.Charge < _binder.ClientDelays[player] / 1000 then
					flashState.FlashPredict = _binder.tellSomethingPredicted("FlashlightToggled", player, flashState.Charge, false)
				end

				if flashState.Charge > flashState.HighCharge then
					if soundInstance == nil then
						soundInstance = rs.Sounds.Inventory.Scripted.HighChargeHum:Clone()
						soundInstance.Parent = flashlight

						soundInstance.Volume = 0
						ts:Create(soundInstance, TweenInfo.new(2), { Volume = 0.007 }):Play()

						soundInstance:Play()
					end
				elseif flashState.Charge < flashState.LowCharge then
					if soundInstance == nil then
						soundInstance = rs.Sounds.Inventory.Scripted.LowChargeHum:Clone()
						soundInstance.Parent = flashlight

						soundInstance.Volume = 0
						ts:Create(soundInstance, TweenInfo.new(2), { Volume = 0.007 }):Play()

						soundInstance:Play()
					end
				else
					if soundInstance ~= nil then
						ts:Create(soundInstance, TweenInfo.new(1), { Volume = 0 }):Play()
						task.delay(1, function()
							if soundInstance then
								soundInstance:Destroy()
								soundInstance = nil
							end
						end)
					end
				end

				if (flashState.Charge > flashState.HighCharge or flashState.Charge < flashState.LowCharge) and not flashState.IsMalfunctioning then
					if flashState.MalfunctionImmunity <= 0 and math.random(0, 10000) <= flashState.MalfunctionChance then
						if flashState.Charge > flashState.HighCharge then
							ts:Create(flashlight.LightAttach.InnerRing, TweenInfo.new(2), { Brightness = require(flashlight.FlashlightData).InnerBrightness + 2 }):Play()
							ts:Create(flashlight.LightAttach.OuterRing, TweenInfo.new(2), { Brightness = require(flashlight.FlashlightData).OuterBrightness + 1 }):Play()
						elseif flashState.Charge < flashState.LowCharge then
							ts:Create(flashlight.LightAttach.InnerRing, TweenInfo.new(2), { Brightness = require(flashlight.FlashlightData).InnerBrightness - 1 }):Play()
							ts:Create(flashlight.LightAttach.OuterRing, TweenInfo.new(2), { Brightness = require(flashlight.FlashlightData).OuterBrightness - 0.5 }):Play()
						end

						_binder.tellSomethingPredicted("FlashlightToggled", player, 2.4, false)
						task.delay(2.4, function()
							toggleFlashlight(flashlight, nil, false)
							_audio.playOnce(rs.Sounds.Inventory.Scripted, "Death", flashlight, 0.2)

							if player then
								if require(player.PlayerData).Sighting ~= "Censor" and not _checker.IsBlocked(player, 3, false) then
									local id = _animlist.GetAnimation("FlashlightMalfunctioned2")
									if math.random() >= 0.4 then
										id = _animlist.GetAnimation("FlashlightMalfunctioned1")
									end

									_animation.new(id, player.Character.Humanoid.Animator, {
										eventCallback = _animation.AnimationEvents.Stopped,
										responseCallback = function()
											_checker.RemoveBlock(player, "FlashlightMalfunctioned")
											_walk.RemoveAdditionalSpeed(player, "TreatingToMalfunction")

											flashState.IsMalfunctioning = false
										end,
										priority = Enum.AnimationPriority.Action4
									}):Play(0.4)

									_checker.AddBlock(player, "FlashlightMalfunctioned", 3, "FLASHLIGHT", true)
									_walk.ChangeAdditionalSpeed(player, "TreatingToMalfunction", -6)
								elseif _checker.HasBlock(player, "FlashlightAdditional") then
									_checker.AddBlock(player, "FlashlightDeath", 3, "FLASHLIGHT", true)
									task.delay(0.6, function()
										additionalIdles[player][2]:Stop(0.4)
										additionalIdles[player][2] =
											_animation.new(_animlist.GetAnimation("FlashlightAdditionalIdle"), player.Character.Humanoid.Animator, {
												looped = true,
												priority = Enum.AnimationPriority.Action3
											})
										additionalIdles[player][2]:Play(0.4)
										task.wait(0.2)
										_checker.RemoveBlock(player, "FlashlightDeath")
									end)
								end
							else
								task.delay(1.2, function()
									flashState.IsMalfunctioning = false
								end)
							end

						end)

						flashState.Charge = math.max(flashState.Charge - flashState.MalfunctionChargeLoss, 0)
						flashState.IsMalfunctioning = true
						flashState.MalfunctionImmunity = 30

						_audio.playOnce(rs.Sounds.Inventory.Scripted, "Malfunctioned", flashlight, 0.06)
					end
				end

				if flashState.Charge == 0 then
					toggleFlashlight(flashlight, nil, false)
					if player then
						if _checker.HasBlock(player, "FlashlightAdditional") then
							_checker.AddBlock(player, "FlashlightDeath", 3, "FLASHLIGHT", true)
							task.delay(0.6, function()
								additionalIdles[player][2]:Stop(0.4)
								additionalIdles[player][2] =
									_animation.new(_animlist.GetAnimation("FlashlightAdditionalIdle"), player.Character.Humanoid.Animator, {
										looped = true,
										priority = Enum.AnimationPriority.Action3
									})
								additionalIdles[player][2]:Play(0.4)
								task.wait(0.2)
								_checker.RemoveBlock(player, "FlashlightDeath")
							end)
						else
							_binder.tellSomethingPredicted("FlashlightToggled", player, 0.4, true)
						end
					end
				end
			end)
		end)

		flashlight.LightsBlock.LightSurface.MaxDistance = 1/0
		cs:AddTag(flashlight.LightsBlock.LightSurface, "LightSurface")

		flashlight.LightAttach.InnerRing.Enabled = true
		flashlight.LightAttach.OuterRing.Enabled = true
		_audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightWarmup", flashlight, 0.07)
	end

	if sound then _audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightToggle", flashlight, 0.4) end
	flashState.Enabled = not flashState.Enabled
end

local function flashGroup(player) return "Flashlight." .. player.UserId end

local function delay(player, handler, t, payload)
	scheduler.schedule(player, `{handler}:{flashGroup(player)}/1`, t, { payload = payload, mode = "latest" })
end

scheduler.register("Flashlight.Toggle", function(player, payload)
	toggleFlashlight(payload.flashlight, player)
end)

local function cancelFlashlightAction(player)
	scheduler.cancelGroup(flashGroup(player))
	_walk.CancelScheduledSpeeds(player, "Flashlight.")

	_procedural.CancelPending(player, "Flashlight")
	_procedural.Stop(player, "Flashlight")
end

local function animateFlashlight(player, char, startDelay, motorA, motorB, flashDur, limbDur, crouched, limbDelay)
	_procedural.Play(player, "Flashlight", {
		MotorA = motorA, MotorB = motorB, LimbMotor = char.Torso["Right Shoulder"],
		FlashlightDuration = flashDur, LimbDuration = limbDur,
		Crouched = crouched, LimbDelay = limbDelay,
	}, { delay = startDelay })
end

local actions = {
    ["FLASHLIGHT"] = function(player, state)
        local exceptions = checker.Exceptions("FlashlightPulledOut", "Crouching", "Prone")
        if checker.IsBlockedExceptBatch(player, 2, exceptions, false) then return end

		cancelFlashlightAction(player)
		local group = flashGroup(player)

		binder.tellSomethingPredicted("InputHandled", player, 0, "FLASHLIGHT", "FLASHLIGHT")

		local char = player.Character
        if checker.HasBlock(player, "FlashlightPulledOut") then
            local flashState = require(char.Flashlight.FlashlightData).Enabled
            if flashState then
				local anim = _animation.new("FlashlightTurnOffPullBack", char.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						checker.RemoveBlock(player, "FlashlightPulledOut")
						checker.RemoveBlock(player, "FlashlightBeingPulledBack")
					end,
					priority = Enum.AnimationPriority.Action2,
					speed = 0.9
				})

				checker.AddBlock(player, "AimingAnimationLeft", 0, "CLIENT", false)
				checker.ScheduleBlockRemoval(player, "AimingAnimationLeft", 0.226)

				binder.tellSomethingPredictedIn(group, "FlashlightToggled", player, 0.226, false)
				delay(player, "Flashlight.Toggle", 0.5, { flashlight = char.Flashlight })

				local rightLegFlash = char["Right Leg"].Flashlight
				local rightArmFlash = char["Right Arm"].Flashlight

				local crouched = checker.HasBlock(player, "Crouching")
				animateFlashlight(player, char, 0.25, rightLegFlash, rightArmFlash, 0.25, 1.2, crouched, 0.7)

				_walk.ScheduleAdditionalSpeed(player, "Flashlight.PullBack", 0.5, -8, 0.9)

				local predictTime = anim.animTrack.Length - 0.34
				binder.tellSomethingPredictedIn(group, "FlashlightPulledBack", player, predictTime)

				playRandomSound(char.Flashlight, anim:getLength() - 0.34)
				anim:Play(0.34)

				checker.AddBlock(player, "FlashlightBeingPulledBack", 3, "FLASHLIGHT", true)
            else
				local anim;
				local prone = false
				if checker.HasBlock(player, "Prone") then
					prone = true
					anim = _animation.new("FlashlightPullBackProne", char.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							checker.RemoveBlock(player, "FlashlightPulledOut")
							checker.RemoveBlock(player, "FlashlightBeingPulledBack")
						end,
						priority = Enum.AnimationPriority.Action2
					})
				else
					anim = _animation.new("FlashlightPullBack", char.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							checker.RemoveBlock(player, "FlashlightPulledOut")
							checker.RemoveBlock(player, "FlashlightBeingPulledBack")
						end,
						priority = Enum.AnimationPriority.Action2
					})
				end

				local char = player.Character
				local rightLegFlash = char["Right Leg"].Flashlight
				local rightArmFlash = char["Right Arm"].Flashlight

				local crouched = checker.HasBlock(player, "Crouching")
				animateFlashlight(player, char, 0.4, rightLegFlash, rightArmFlash, 0.25, 0.9, crouched, 0.4)

				_walk.ScheduleAdditionalSpeed(player, "Flashlight.PullBack", 0, -8, 0.9)

				local predictTime = anim.animTrack.Length - 0.34
				binder.tellSomethingPredictedIn(group, "FlashlightPulledBack", player, predictTime)

				playRandomSound(player.Character.Flashlight, anim:getLength() - 0.34)
				if prone then anim:Play(0.5) else anim:Play(0.34) end

				checker.AddBlock(player, "FlashlightBeingPulledBack", 3, "FLASHLIGHT", true)
            end
        else
			local anim;
			local prone = false
			if _checker.HasBlock(player, "Prone") then
				prone = true
				anim = _animation.new(_animlist.GetAnimation("FlashlightPullOutProne"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
						_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					end,
					priority = Enum.AnimationPriority.Action2
				})
			else
				anim = _animation.new(_animlist.GetAnimation("FlashlightPullOut"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
						_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					end,
					priority = Enum.AnimationPriority.Action2
				})
			end

			local char = player.Character
			local rightLegFlash = char["Right Leg"].Flashlight
			local rightArmFlash = char["Right Arm"].Flashlight

			local crouched = _checker.HasBlock(player, "Crouching")
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.2,
						rightArmFlash, rightLegFlash,
						char.Torso["Right Shoulder"], 0.34, 0.8, crouched, 0.2))
			end

			table.insert(lastActionTasks[player], task.delay(0.9, function()
				_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
			end))

			_walk.ChangeAdditionalSpeed(player, "PullingOutFlashlight", -8)

			local predictTime = anim.animTrack.Length - 0.34
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, predictTime))

			playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
			if prone then anim:Play(0.7) else anim:Play(0.34) end

			_checker.AddBlock(player, "FlashlightBeingPulledOut", 3, "FLASHLIGHT", true)
        end
    end,
    ["USE_ITEM"] = function(player, state)
		local flashState = require(player.Character.Flashlight.FlashlightData)
		if flashState.Charge <= 30 and not flashState.Enabled then return end
		if flashState.IsMalfunctioning then return end

        if _checker.HasBlock(player, "FlashlightBeingPulledOut") and checkForPullOutAnim(player) then
			if _checker.HasBlock(player, "FlashlightBeingToggled") then return end

			local oldPullOut = _animation.getAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightPullOut"))
			if not oldPullOut then return end

			_binder.tellSomething("InputHandled", player, "USE_ITEM", "FLASHLIGHT")
			cleanUpOldActionTasks(player)

			local timePos = oldPullOut.animTrack.TimePosition
			local predictTime = math.max(0.62 - timePos * 1.1, 0)
			oldPullOut:Stop(0.642 - timePos, false)

			local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOnPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
					_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					_checker.RemoveBlock(player, "FlashlightBeingToggled")
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = 0.9
			})

			local char = player.Character
			local rightLegFlash = char["Right Leg"].Flashlight
			local rightArmFlash = char["Right Arm"].Flashlight

			local crouched = _checker.HasBlock(player, "Crouching")
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, math.clamp(predictTime - 0.3, 0, 1),
						rightArmFlash, rightLegFlash,
						char.Torso["Right Shoulder"], 0.25, 0.8, crouched, 0.3))
			end

			table.insert(lastActionTasks[player], task.delay(0.94 - timePos, function()
				_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
			end))

			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 1.37 - timePos, true))
			table.insert(lastActionTasks[player], task.delay(1.37 - timePos, function()
				toggleFlashlight(player.Character.Flashlight, player)
			end))

			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, 1.6))
			playRandomSound(player.Character.Flashlight, anim.animTrack.Length - (timePos + 0.3))
			anim:Play(0.5 - timePos, timePos)

			_checker.AddBlock(player, "FlashlightBeingToggled", 3, "FLASHLIGHT", true)
        else
			if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Running", "Crouching", "Prone"}, false) then return end
			if _checker.HasBlock(player, "FlashlightBeingToggled") or not _checker.HasBlock(player, "FlashlightPulledOut") then return end

			_binder.tellSomething("InputHandled", player, "USE_ITEM", "FLASHLIGHT")
			cleanUpOldActionTasks(player)

            if flashState.Enabled then
				local anim;
				local prone = false
				if _checker.HasBlock(player, "Prone") then
					prone = true
					anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOffProne"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
						priority = Enum.AnimationPriority.Action2
					})
				else
					anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOff"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
						priority = Enum.AnimationPriority.Action2
					})
				end

				_checker.AddBlock(player, "AimingAnimationLeft", 0, "CLIENT", false)
				task.delay(0.34, function() _checker.RemoveBlock(player, "AimingAnimationLeft") end)

				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 0.34, false))
				table.insert(lastActionTasks[player], task.delay(prone and 0.4 or 0.63, function() toggleFlashlight(player.Character.Flashlight, player) end))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 3, "FLASHLIGHT", true)
            else
				local anim;
				if _checker.HasBlock(player, "Prone") then
					anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOnProne"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
						priority = Enum.AnimationPriority.Action2
					})
				else
					anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOn"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
						priority = Enum.AnimationPriority.Action2
					})
				end

				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 0.4, true))
				table.insert(lastActionTasks[player], task.delay(0.4, function() toggleFlashlight(player.Character.Flashlight, player) end))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 3, "FLASHLIGHT", true)
            end
        end
    end,
	["INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "TighteningFlashlight", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end

		_binder.tellSomething("InputHandled", player, "INTERACT", "FLASHLIGHT")
		cleanUpOldActionTasks(player)

		if _checker.HasBlock(player, "TighteningFlashlight") then
			flashlightAnimations[player]:Stop(0.6)
			tightenConnects[player]:Disconnect()
			knobConnects[player]:Disconnect()

			_checker.AddBlock(player, "FlashlightBeingPulledBack", 3, "FLASHLIGHT", true)

			table.insert(lastActionTasks[player], task.delay(0.5, function()
				_checker.RemoveBlock(player, "TighteningFlashlight")
				_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
			end))
		else
			local anim = _animation.new(_animlist.GetAnimation("FlashlightTightenPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					_checker.AddBlock(player, "TighteningFlashlight", 3, "FLASHLIGHT", true)

					flashlightAnimations[player] =
						_animation.new(_animlist.GetAnimation("FlashlightTightenIdle"), player.Character.Humanoid.Animator, { priority = Enum.AnimationPriority.Action2, looped = true })
					flashlightAnimations[player]:Play(0)

					knobConnects[player] = player.Character.Humanoid.Animator.AnimationPlayed:Connect(function(track)
						local id = track.Animation.AnimationId
						if id == _animlist.GetAnimation("FlashlightTightenActive") then
							_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", player.Character.Flashlight, 0.15)
							_audio.playOnce(rs.Sounds.Inventory, "Tightened", player.Character.Flashlight, 0.1)
						end
					end)

					tightenConnects[player] = rs.RemoteEvents.Inventory.FlashlightTightenInput.OnServerEvent:Connect(function(sender, change)
						if sender ~= player then return end
						local flashlightData = require(player.Character.Flashlight.FlashlightData)

						local rangeInnerMin, rangeInnerMax =
							_config.DefaultInnerRange - _config.RangeChangeMax, _config.DefaultInnerRange + _config.RangeChangeMax
						local angleInnerMin, angleInnerMax =
							_config.DefaultInnerAngle - _config.AngleChangeMax, _config.DefaultInnerAngle + _config.AngleChangeMax

						flashlightData.InnerRange = math.clamp(_config.DefaultInnerRange - change, rangeInnerMin, rangeInnerMax)
						flashlightData.InnerAngle = math.clamp(_config.DefaultInnerAngle + change * 2, angleInnerMin, angleInnerMax)

						local rangeMin, rangeMax =
							_config.DefaultOuterRange - _config.RangeChangeMax, _config.DefaultOuterRange + _config.RangeChangeMax
						local angleMin, angleMax =
							_config.DefaultOuterAngle - _config.AngleChangeMax, _config.DefaultOuterAngle + _config.AngleChangeMax

						flashlightData.OuterRange = math.clamp(_config.DefaultOuterRange - change, rangeMin, rangeMax)
						flashlightData.OuterAngle = math.clamp(_config.DefaultOuterAngle + change * 2, angleMin, angleMax)

						ts:Create(player.Character.Flashlight.LightAttach.InnerRing, TweenInfo.new(0.2), {
							Angle = flashlightData.InnerAngle,
							Range = flashlightData.InnerRange
						}):Play()
						ts:Create(player.Character.Flashlight.LightAttach.OuterRing, TweenInfo.new(0.2), {
							Angle = flashlightData.OuterAngle,
							Range = flashlightData.OuterRange
						}):Play()
					end)

				end,
				priority = Enum.AnimationPriority.Action2
			})

			playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.4)
			anim:Play(0.4)
			_checker.AddBlock(player, "FlashlightBeingPulledOut", 3, "FLASHLIGHT", true)

			table.insert(lastActionTasks[player],
				_binder.tellSomethingPredicted("TightenFlashlight", player, anim.animTrack.Length - 0.12,
				_config.DefaultInnerRange - require(player.Character.Flashlight.FlashlightData).InnerRange))
		end
	end,
    ["THROW"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end

		_binder.tellSomething("InputHandled", player, "THROW", "FLASHLIGHT")
		cleanUpOldActionTasks(player)

		_checker.AddBlock(player, "Throwing", 3, "FLASHLIGHT", true)
		_checker.RemoveBlock(player, "FlashlightPulledOut")

		_walk.ChangeAdditionalSpeed(player, "Throwing", -7)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightPreparingThrow"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				local additionalThrowStrength = math.clamp(math.asin(player.Character.Head.CFrame.LookVector.Y), 0, 0.2)
				if additionalThrowStrength < 0.03 then
					additionalThrowStrength = math.abs(additionalThrowStrength)

					_animation.new(_animlist.GetAnimation("FlashlightUnderhandThrow"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Throwing")
							_walk.RemoveAdditionalSpeed(player, "Throwing")
						end,
						priority = Enum.AnimationPriority.Action2,
						speed = 1.2
					}):Play(0.5)

					local flashlight = player.Character.Flashlight
					flashlight.Parent = workspace.DroppedItems

					local throwStrength = 0.35 + additionalThrowStrength
					_binder.tellSomethingPredicted("FlashlightThrownOut", player, 0.8, flashlight, throwStrength)

					task.delay(0.75, function()
						print("Throwing (UNDERHAND) item FLASHLIGHT with throwStrength.. ".. throwStrength)
						throwFlashlight(player, flashlight)

						flashlight.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 75 * throwStrength) + Vector3.new(0, 7, 0)

						flashlight:ApplyImpulse(
							((player.Character.HumanoidRootPart.CFrame.LookVector * 90 * throwStrength)
							+ Vector3.new(0, 40 * throwStrength, 0)) * 2)

						flashlight:ApplyAngularImpulse(flashlight.CFrame.UpVector * 77)
						flashlight:ApplyAngularImpulse(flashlight.CFrame.RightVector * 77)
						flashlight:ApplyAngularImpulse(flashlight.CFrame.LookVector * 77)
					end)
				else
					_animation.new(_animlist.GetAnimation("FlashlightOverhandThrow"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Throwing")
							_walk.RemoveAdditionalSpeed(player, "Throwing")
						end,
						priority = Enum.AnimationPriority.Action2,
						speed = 1.2
					}):Play(0.5)

					local flashlight = player.Character.Flashlight
					flashlight.Parent = workspace.DroppedItems

					local throwStrength = 0.44 + additionalThrowStrength
					_binder.tellSomethingPredicted("FlashlightThrownOut", player, 0.8, flashlight, throwStrength)

					task.delay(0.75, function()
						print("Throwing (OVERHAND) item FLASHLIGHT with throwStrength.. ".. throwStrength)
						throwFlashlight(player, flashlight)

						flashlight.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 135 * throwStrength) + Vector3.new(0, 20, 0)

						flashlight:ApplyImpulse(
							((player.Character.HumanoidRootPart.CFrame.LookVector * 150 * throwStrength)
							+ Vector3.new(0, 80 * throwStrength, 0)) * 5)
						flashlight:ApplyAngularImpulse(flashlight.CFrame.UpVector * 200)
						flashlight:ApplyAngularImpulse(flashlight.CFrame.RightVector * 77)
						flashlight:ApplyAngularImpulse(flashlight.CFrame.LookVector * 77)
					end)
				end
			end,
			priority = Enum.AnimationPriority.Action2,
			speed = 0.75
		})

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
		anim:Play(0.5)
    end,
	["DISCARD"] = function(player, state)
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end
		if _checker.IsBlocked(player, 3, false) or _checker.HasBlock(player, "Discarding") then return end

		_binder.tellSomething("InputHandled", player, "DISCARD", "FLASHLIGHT")
		_checker.AddBlock(player, "Discarding", 2, "INVENTORY", true)

		for _, v in ipairs(_checker.CurrentBlocks[player]) do
			if v.blockGroup == "FLASHLIGHT" then _checker.RemoveBlock(player, v.identifier) end
		end

		if flashlightAnimations[player] then flashlightAnimations[player]:Stop(0.25) end
		if tightenConnects[player] then tightenConnects[player]:Disconnect() end
		if knobConnects[player] then knobConnects[player]:Disconnect() end

		for _, v in ipairs(_animation.CachedInstances[player.Character.Humanoid.Animator]) do
			if v.priority ~= Enum.AnimationPriority.Action2 then continue end
			v:Stop(0.25, false)
 		end

		local anim = _animation.new(_animlist.GetAnimation("DiscardFlashlight"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			priority = Enum.AnimationPriority.Action2,
			speed = 1.32
		})

		local connects = {}
		local char = player.Character
		local flash = char.Flashlight

		table.insert(lastActionTasks[player], task.delay(0.94, function()
			require(player.InventoryData).HasFlashlight = false
			char["Right Leg"].Flashlight.Part1 = nil
			char["Right Leg"].Flashlight.Enabled = false
			char["Right Arm"].Flashlight.Part1 = nil
			char["Right Arm"].Flashlight.Enabled = false
			char["Left Arm"].Flashlight.Part1 = nil
			char["Left Arm"].Flashlight.Enabled = false

			flash.LightsBlock.LightSurface.PlayerToHideFrom = nil

			flash.CanCollide = true
			flash.CanTouch = true
			flash.CanQuery = true
			flash.AudioCanCollide = true

			flash.Parent = workspace.DroppedItems

			local touchConnect = flash.Touched:Connect(function(hit)
				local params = RaycastParams.new()
				params.RespectCanCollide = true

				local soundPos = hit
				local raycast = workspace:Raycast(flash.Position, flash.Position - hit.Position)
				if raycast then
					local soundBrick = Instance.new("Part")
					soundBrick.Name = "ThrowSoundPos"
					soundBrick.Transparency = 1
					soundBrick.CanCollide = false
					soundBrick.CanTouch = false
					soundBrick.AudioCanCollide = false
					soundBrick.CanQuery = false
					soundBrick.CastShadow = false
					soundBrick.Position = raycast.Position:Lerp(flash.Position, 0.7)
					soundBrick.Parent = hit

					soundPos = soundBrick
					task.delay(10, function() soundBrick:Destroy() end)
				end

				local chance = math.random(1, 100)
				if chance <= 3 then
					task.spawn(toggleFlashlight, flash)
				end

				_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
				if math.random() > 0.5 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
			end)

			connects[1] = touchConnect
			connects[2] = flash.Destroying:Once(function() touchConnect:Disconnect() end)
			droppedItemConnects[flash] = connects

			flash.Velocity = char.HumanoidRootPart.CFrame.LookVector * -20 + Vector3.new(0, 10, 0)
		end))

		table.insert(lastActionTasks[player],
			_binder.tellSomethingPredicted("FlashlightDiscarded", player, 0.94, flash))
		table.insert(lastActionTasks[player], task.delay(anim.animTrack.Length - 0.25, function()
			_checker.RemoveBlock(player, "Discarding")
		end))

		anim:Play(0.25)
	end,
	["INVENTORY"] = function(player, state)
		if _checker.HasBlock(player, "Prone") then return end
		if _checker.HasBlock(player, "InventoryState") then
			if state ~= "Released" and state ~= "Triggered" then return end

			_binder.tellSomething("InputHandled", player, "INVENTORY", "INVENTORY")

			_checker.RemoveBlock(player, "InventoryState")
			_checker.AddBlock(player, "InventoryDebounce", 0, "INVENTORY", false)
			task.delay(0.8, _checker.RemoveBlock, player, "InventoryDebounce")

			heartbeats[player]:Disconnect()
			_walk.RemoveAdditionalSpeed(player, "InventoryState")
		else
			if state ~= "Held" then return end

			if _checker.HasBlock(player, "InventoryDebounce") then return end
			if _checker.IsBlockedExcept(player, 2, "Crouching", false) then return end

			_binder.tellSomething("InputHandled", player, "INVENTORY", "INVENTORY")

			heartbeats[player] = rns.Heartbeat:Connect(function()
				local inventoryState = false
				for _, v in ipairs(player.Character.Humanoid.Animator:GetPlayingAnimationTracks()) do
					if v.Animation.AnimationId == _animlist.GetAnimation("InventoryIdle") then inventoryState = true break end
				end

				if inventoryState then
					local walkState = _walk.GetWalkStateData(player)
					local deduction = walkState.IsCrouched and -2 or -6

					_walk.ChangeAdditionalSpeed(player, "InventoryState", deduction)
				else
					_walk.ChangeAdditionalSpeed(player, "InventoryState", 0)
				end
			end)

			_checker.AddBlock(player, "InventoryState", 3, "INVENTORY", true)
		end
	end
}

local function pollTertiaryInputs()
	for player, entry in pairs(tertiaryInputs) do
		local prev = entry.prev

		for _, input in entry.list do
			local name = input.name
			local state = input.action:GetState()

			if state ~= prev[name] then
				prev[name] = state

				local handler = actions[name]
				if handler then
					handler(player, state)
				end
			end
		end
	end
end

local function track(player: Player)
	task.spawn(function()
		local tertiaryContext = player:WaitForChild("Inputs"):WaitForChild("Tertiary")
        local flashlightContext = player:WaitForChild("Inputs"):WaitForChild("Flashlight")
		if not player.Parent then return end

		local list, prev = {}, {}
		for _, action in ipairs(tertiaryContext:GetChildren()) do
			if action:IsA("InputAction") then
				table.insert(list, { name = action.Name, action = action })
				prev[action.Name] = action:GetState()
			end
		end

        for _, action in ipairs(flashlightContext:GetChildren()) do
			if action:IsA("InputAction") then
				table.insert(list, { name = action.Name, action = action })
				prev[action.Name] = action:GetState()
			end
		end

		table.sort(list, function(a, b) return a.name < b.name end)

		local entry = { list = list, prev = prev }
		if simState.Enabled then
			entry.SimHandle = simState.track(entry, { maps = { "prev" } })
		end

		tertiaryInputs[player] = entry
	end)

    player.CharacterAdded:Connect(function(char)
        if rns:IsServer() then
            local rig = ss.Rigs[require(player.PlayerData).CharacterGender.. "Rig"]:Clone()
            for _, v in ipairs(rig.Welds:GetChildren()) do
                local partToWeldToR = v.Weld.Value
                local partToWeldToC = char:FindFirstChild(partToWeldToR.Name)
                local motor6D = partToWeldToR:FindFirstChild(v.Name)
                local c0 = motor6D.C0
                local newCf = partToWeldToC.CFrame * c0

                if _itemData[v.Name] then
                    local record = Instance.new("StringValue", v)
                    record.Name = "OwnerUsername"
                    record.Value = player.Name

                    local brokenRecord = Instance.new("BoolValue", v)
                    brokenRecord.Name = "IsBroken"
                    brokenRecord.Value = false
                end

                motor6D:Destroy()
                v.CFrame = newCf

                local newMotor6D = Instance.new("Motor6D")
                newMotor6D.Name = v.Name
                newMotor6D.Part0 = partToWeldToC
                newMotor6D.Part1 = v
                newMotor6D.Parent = partToWeldToC

                newMotor6D.C0 = c0

                if v.Name == "Flashlight" or v.Name == "WalkieTalkie" then
                    if v.Name == "Flashlight" then
                        local flashData = script.ItemDatas.FlashlightData:Clone()
                        flashData.Parent = v

                        v.LightsBlock.LightSurface.PlayerToHideFrom = player
                        table.insert(require(game.ServerScriptService.MapServer.ItemList).MovingLightSurfaces,
                            { v.LightsBlock.LightSurface, v.LightsBlock.Position, nil })
                    end

                    local gripMotor = rig["Right Arm"]:FindFirstChild(v.Name)
                    local addGripMotor = rig["Left Arm"]:FindFirstChild(v.Name)

                    local newGripMotor = Instance.new("Motor6D")
                    newGripMotor.Enabled = false

                    newGripMotor.Name = v.Name
                    newGripMotor.Part0 = char["Right Arm"]
                    newGripMotor.Part1 = v
                    newGripMotor.Parent = char["Right Arm"]

                    local additionalGripMotor = Instance.new("Motor6D")
                    additionalGripMotor.Enabled = false

                    additionalGripMotor.Name = v.Name
                    additionalGripMotor.Part0 = char["Left Arm"]
                    additionalGripMotor.Part1 = v
                    additionalGripMotor.Parent = char["Left Arm"]

                    newGripMotor.C0 = gripMotor.C0
                    newGripMotor.C1 = gripMotor.C1

                    additionalGripMotor.C0 = addGripMotor.C0
                    additionalGripMotor.C1 = addGripMotor.C1
                end

                v.Parent = char
                v.Weld:Destroy()
            end

            rig:Destroy()
        end
    end)
end

function Simulation.Initialize()
    simState.onFrameStart(pollTertiaryInputs)

	for _, p in ipairs(pls:GetPlayers()) do track(p) end
    pls.PlayerAdded:Connect(track)

    pls.PlayerRemoving:Connect(function(player)
        
    end)

	rns.PreAnimation:Connect(function()
	
	end)
end

return Simulation