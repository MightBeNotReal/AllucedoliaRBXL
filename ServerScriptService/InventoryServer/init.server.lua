local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)

local _config = require(sss.ServerConfig)

local function playRandomSound(playOn, animLength: number)
	local doIwantASound = math.random()
	if doIwantASound > 0 then
		local delay = math.random(0, animLength * 100) / 100
		task.delay(delay, function() _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", playOn, 0.36) end)
	end
end

local function checkForPullOutAnim(player)
	local animator = player.Character.Humanoid.Animator
	local pullOut = _animlist.GetAnimation("FlashlightPullOut")
	for _, v in ipairs(animator:GetPlayingAnimationTracks()) do
		if v.Animation.AnimationId == pullOut and v.TimePosition <= 0.5 then return true end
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
		flickerLerp(flashlight.LightAttach.InnerRing, "Brightness", require(flashlight.FlashlightData).InnerBrightness, 0, 0.2)
		flickerLerp(flashlight.LightAttach.InnerRing, "Range", require(flashlight.FlashlightData).InnerRange, 0, 0.2)
		flickerLerp(flashlight.LightAttach.OuterRing, "Brightness", require(flashlight.FlashlightData).OuterBrightness, 0, 0.2)
		flickerLerp(flashlight.LightAttach.OuterRing, "Range", require(flashlight.FlashlightData).OuterRange, 0, 0.2)

		flashlight.LightsBlock.LightSurface.MaxDistance = 0.001

		task.delay(0.2, function()
			flashlight.LightAttach.InnerRing.Enabled = false
			flashlight.LightAttach.OuterRing.Enabled = false

			flashlight.LightAttach.VolumetricLight:Destroy()
			flashlight.VolumetricLight.Part1 = nil
		end)
	else
		local volumetricLight = rs.Effects.VolumetricPart:Clone()
		volumetricLight.Name = "VolumetricLight"
		volumetricLight.Parent = flashlight.LightAttach

		flashlight.VolumetricLight.Part1 = volumetricLight

		flickerLerp(flashlight.LightAttach.InnerRing, "Brightness", 0, require(flashlight.FlashlightData).InnerBrightness, 0.8)
		flickerLerp(flashlight.LightAttach.InnerRing, "Range", 0, require(flashlight.FlashlightData).InnerRange, 0.8)
		flickerLerp(flashlight.LightAttach.OuterRing, "Brightness", 0, require(flashlight.FlashlightData).OuterBrightness, 0.8)
		flickerLerp(flashlight.LightAttach.OuterRing, "Range", 0, require(flashlight.FlashlightData).OuterRange, 0.8)

		flashlight.LightsBlock.LightSurface.MaxDistance = 1/0

		flashlight.LightAttach.InnerRing.Enabled = true
		flashlight.LightAttach.OuterRing.Enabled = true
		_audio.playOnce(rs.Sounds.Inventory, "FlashlightWarmup", flashlight, 0.2)
	end

	_audio.playOnce(rs.Sounds.Inventory, "FlashlightToggle", flashlight, 0.4)
	require(flashlight.FlashlightData).Enabled = not flashState
end

local flashlightAnimations = {}
local knobConnects = {}
local tightenConnects = {}

local lastActionTasks = {}
local function cleanUpOldActionTasks(player)
	for _, v in ipairs(lastActionTasks[player]) do task.cancel(v) end
	table.clear(lastActionTasks[player])
end

pls.PlayerAdded:Connect(function(player)
	lastActionTasks[player] = {}

    local inventoryData = script.InventoryData:Clone()
    inventoryData.Parent = player
end)

local actions = {
    ["FLASHLIGHT"] = function(player, state)
        if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end

		cleanUpOldActionTasks(player)

        if _checker.HasBlock(player, "FlashlightPulledOut") then
            local flashState = require(player.Character.Flashlight.FlashlightData).Enabled
            if flashState then
				table.clear(lastActionTasks[player])
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOffPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						_checker.RemoveBlock(player, "FlashlightPulledOut")
						_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
					end,
					priority = Enum.AnimationPriority.Action2,
					speed = 0.9
				})

				_checker.AddBlock(player, "AimingAnimationLeft", 0, "CLIENT", false)
				task.delay(0.226, function() _checker.RemoveBlock(player, "AimingAnimationLeft") end)

				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 0.226, false))
				table.insert(lastActionTasks[player], task.delay(0.506, function()
					toggleFlashlight(player.Character.Flashlight)
					_walk.ChangeAdditionalSpeed(player, "PullingBackFlashlight", -8)
				end))

				local char = player.Character
				local rightLegFlash = char["Right Leg"].Flashlight
				local rightArmFlash = char["Right Arm"].Flashlight

				rightLegFlash.Enabled = false
				rightArmFlash.Enabled = true

				local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
				for _, v in ipairs(pls:GetPlayers()) do
					table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.935,
						rightLegFlash, rightArmFlash,
						char.Torso["Right Hip"], char.Torso["Right Shoulder"],
						0.4, 1.4, crouchBinder))
				end

				table.insert(lastActionTasks[player], task.delay(1.375, function()
					rightLegFlash.Enabled = true
					rightArmFlash.Enabled = false
					_walk.RemoveAdditionalSpeed(player, "PullingBackFlashlight")
				end))

				local predictTime = anim.animTrack.Length - 0.34
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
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

				local char = player.Character
				local rightLegFlash = char["Right Leg"].Flashlight
				local rightArmFlash = char["Right Arm"].Flashlight

				rightLegFlash.Enabled = false
				rightArmFlash.Enabled = true

				local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
				for _, v in ipairs(pls:GetPlayers()) do
					table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.74,
						rightLegFlash, rightArmFlash,
						char.Torso["Right Hip"], char.Torso["Right Shoulder"],
						0.4, 1.4, crouchBinder))
				end

				table.insert(lastActionTasks[player], task.delay(1.14, function()
					rightLegFlash.Enabled = true
					rightArmFlash.Enabled = false
					_walk.RemoveAdditionalSpeed(player, "PullingBackFlashlight")
				end))

				_walk.ChangeAdditionalSpeed(player, "PullingBackFlashlight", -8)

				local predictTime = anim.animTrack.Length - 0.34
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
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

			local char = player.Character
			local rightLegFlash = char["Right Leg"].Flashlight
			local rightArmFlash = char["Right Arm"].Flashlight

			rightLegFlash.Enabled = true
			rightArmFlash.Enabled = false

			local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.47,
						rightArmFlash, rightLegFlash,
						char.Torso["Right Hip"], char.Torso["Right Shoulder"],
						0.4, 1.4, crouchBinder))
			end

			table.insert(lastActionTasks[player], task.delay(0.87, function()
				rightLegFlash.Enabled = false
				rightArmFlash.Enabled = true
				_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
			end))

			_walk.ChangeAdditionalSpeed(player, "PullingOutFlashlight", -8)

			local predictTime = anim.animTrack.Length - 0.34
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, predictTime))

			playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "FlashlightBeingPulledOut", 2, "FLASHLIGHT", true)
        end
    end,
    ["USE_ITEM"] = function(player, state)
        if _checker.HasBlock(player, "FlashlightBeingPulledOut") and checkForPullOutAnim(player) then
			if _checker.HasBlock(player, "FlashlightBeingToggled") then return end

			local oldPullOut = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightPullOut"))
			if not oldPullOut then return end

			cleanUpOldActionTasks(player)

			local timePos = oldPullOut.animTrack.TimePosition
			oldPullOut:Stop(0.5 - timePos, false)

			local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOnPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
					_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					_checker.RemoveBlock(player, "FlashlightBeingToggled")
				end,
				priority = Enum.AnimationPriority.Action2
			})

			local char = player.Character
			local rightLegFlash = char["Right Leg"].Flashlight
			local rightArmFlash = char["Right Arm"].Flashlight

			rightLegFlash.Enabled = true
			rightArmFlash.Enabled = false

			local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.54 - timePos,
						rightArmFlash, rightLegFlash,
						char.Torso["Right Hip"], char.Torso["Right Shoulder"],
						0.4, 1.4, crouchBinder))
			end

			table.insert(lastActionTasks[player], task.delay(0.94 - timePos, function()
				rightLegFlash.Enabled = false
				rightArmFlash.Enabled = true
				_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
			end))

			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 1.37 - timePos, true))
			table.insert(lastActionTasks[player], task.delay(1.37 - timePos, function()
				toggleFlashlight(player.Character.Flashlight)
			end))

			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, 1.6))
			playRandomSound(player.Character.Flashlight, anim.animTrack.Length - (timePos + 0.3))
			anim:Play(0.5 - timePos, timePos)

			_checker.AddBlock(player, "FlashlightBeingToggled", 2, "FLASHLIGHT", true)
        else
			if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Running", "Crouching"}, false) then return end
			if _checker.HasBlock(player, "FlashlightBeingToggled") or not _checker.HasBlock(player, "FlashlightPulledOut") then return end

			cleanUpOldActionTasks(player)

            local flashState = require(player.Character.Flashlight.FlashlightData).Enabled
            if flashState then
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOff"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
					priority = Enum.AnimationPriority.Action2
				})

				_checker.AddBlock(player, "AimingAnimationLeft", 0, "CLIENT", false)
				task.delay(0.34, function() _checker.RemoveBlock(player, "AimingAnimationLeft") end)

				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 0.34, false))
				table.insert(lastActionTasks[player], task.delay(0.63, function() toggleFlashlight(player.Character.Flashlight) end))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 2, "FLASHLIGHT", true)
            else
				local anim = _animation.new(_animlist.GetAnimation("FlashlightTurnOn"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "FlashlightBeingToggled") end,
					priority = Enum.AnimationPriority.Action2
				})

				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightToggled", player, 0.4, true))
				table.insert(lastActionTasks[player], task.delay(0.4, function() toggleFlashlight(player.Character.Flashlight) end))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingToggled", 2, "FLASHLIGHT", true)
            end
        end
    end,
	["INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "TighteningFlashlight", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end

		cleanUpOldActionTasks(player)

		if _checker.HasBlock(player, "TighteningFlashlight") then
			flashlightAnimations[player]:Stop(0.34)
			tightenConnects[player]:Disconnect()
			knobConnects[player]:Disconnect()

			_checker.AddBlock(player, "FlashlightBeingPulledBack", 2, "FLASHLIGHT", true)

			table.insert(lastActionTasks[player], task.delay(0.24, function()
				_checker.RemoveBlock(player, "TighteningFlashlight")
				_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
			end))
		else
			local anim = _animation.new(_animlist.GetAnimation("FlashlightTightenPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.RemoveBlock(player, "FlashlightBeingPulledOut")
					_checker.AddBlock(player, "TighteningFlashlight", 2, "FLASHLIGHT", true)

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

			anim:Play(0.12)
			_checker.AddBlock(player, "FlashlightBeingPulledOut", 2, "FLASHLIGHT", true)

			table.insert(lastActionTasks[player],
				_binder.tellSomethingPredicted("TightenFlashlight", player, anim.animTrack.Length - 0.12,
				require(player.Character.Flashlight.FlashlightData).InnerRange - _config.DefaultInnerRange))
		end
	end,
    ["THROW"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end

		cleanUpOldActionTasks(player)

		_checker.AddBlock(player, "Throwing", 3, "FLASHLIGHT", true)
		_checker.RemoveBlock(player, "FlashlightPulledOut")

		_walk.ChangeAdditionalSpeed(player, "Throwing", -5)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightThrow"), player.Character.Humanoid.Animator, {
			speed = 1.2,
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "RadioPulledOut")
				_checker.RemoveBlock(player, "Throwing")
				_walk.RemoveAdditionalSpeed(player, "Throwing")
			end,
			priority = Enum.AnimationPriority.Action2
		})

		_binder.tellSomethingPredicted("FlashlightThrownOut", player, 1)

		local additionalThrowStrength = 0
		task.delay(0.75, function()
			local armDir = player.Character["Right Arm"].CFrame:ToObjectSpace(player.Character.HumanoidRootPart.CFrame).LookVector
			additionalThrowStrength = math.abs(math.asin(armDir.Z))
		end)

		task.delay(0.82, function()
			local flashlight = player.Character.Flashlight
			local motor6D = player.Character["Right Arm"].Flashlight

			require(player.InventoryData).HasFlashlight = false
			flashlight.LightsBlock.LightSurface.PlayerToHideFrom = nil

			flashlight.CanCollide = true
			flashlight.CanTouch = true
			flashlight.CanQuery = true
			flashlight.AudioCanCollide = true

			local firstHit = true
			local touchConnect = flashlight.Touched:Connect(function(hit)
				if firstHit then
					if hit.Parent:FindFirstChildOfClass("Humanoid") then
						-- TODO: apply damage if it's a humanoid and play a different sound
					else
						local params = RaycastParams.new()
						params.RespectCanCollide = true

						local soundPos = hit
						local raycast = workspace:Raycast(flashlight.Position, flashlight.Position - hit.Position)
						if raycast then
							local soundBrick = Instance.new("Part")
							soundBrick.Name = "ThrowSoundPos"
							soundBrick.Transparency = 1
							soundBrick.CanCollide = false
							soundBrick.CanTouch = false
							soundBrick.AudioCanCollide = false
							soundBrick.CanQuery = false
							soundBrick.CastShadow = false
							soundBrick.Position = raycast.Position
							soundBrick.Parent = hit

							soundPos = soundBrick
							task.delay(10, function() soundBrick:Destroy() end)
						end

						_audio.playOnce(rs.Sounds.Inventory, "PlasticHit", soundPos, 1)
						_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.5)
					end
					firstHit = false

					local chance = math.random(1, 100)
					if chance <= 10 then
						toggleFlashlight(flashlight)
					end
				else
					local params = RaycastParams.new()
					params.RespectCanCollide = true

					local soundPos = hit
					local raycast = workspace:Raycast(flashlight.Position, flashlight.Position - hit.Position)
					if raycast then
						local soundBrick = Instance.new("Part")
						soundBrick.Name = "ThrowSoundPos"
						soundBrick.Transparency = 1
						soundBrick.CanCollide = false
						soundBrick.CanTouch = false
						soundBrick.AudioCanCollide = false
						soundBrick.CanQuery = false
						soundBrick.CastShadow = false
						soundBrick.Position = raycast.Position
						soundBrick.Parent = hit

						soundPos = soundBrick
						task.delay(10, function() soundBrick:Destroy() end)
					end

					local chance = math.random(1, 100)
					if chance <= 3 then
						toggleFlashlight(flashlight)
					end

					_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
					if math.random() > 0 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
				end
			end)
			flashlight.Destroying:Once(function() touchConnect:Disconnect() end)

			flashlight.Parent = workspace
			motor6D:Destroy()

			local throwStrength = 0.35 + additionalThrowStrength
			print("Throwing item FLASHLIGHT with throwStrength.. ".. throwStrength)

			flashlight.CFrame = CFrame.new(flashlight.Position + player.Character["Right Arm"].CFrame.UpVector * -0.4)
			* CFrame.Angles(math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)))
			flashlight.Velocity = (player.Character["Right Arm"].CFrame.UpVector * -75 * throwStrength) + Vector3.new(0, 15, 0)

			flashlight:SetNetworkOwner(player)
		end)

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.53)
		anim:Play(0.37)
    end,
	["DISCARD"] = function(player, state)
		if not _checker.HasBlock(player, "FlashlightPulledOut") then return end
		if _checker.IsBlocked(player, 3, false) or _checker.HasBlock(player, "Discarding") then return end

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
			priority = Enum.AnimationPriority.Action2
		})

		table.insert(lastActionTasks[player], task.delay(1.27, function()
			local char = player.Character
			local flash = char.Flashlight

			require(player.InventoryData).HasFlashlight = false
			char["Right Arm"].Flashlight.Enabled = false

			flash.LightsBlock.LightSurface.PlayerToHideFrom = nil

			flash.CanCollide = true
			flash.CanTouch = true
			flash.CanQuery = true
			flash.AudioCanCollide = true

			flash.Parent = workspace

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
					soundBrick.Position = raycast.Position
					soundBrick.Parent = hit

					soundPos = soundBrick
					task.delay(10, function() soundBrick:Destroy() end)
				end

				local chance = math.random(1, 100)
				if chance <= 3 then
					toggleFlashlight(flash)
				end

				_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
				if math.random() > 0 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
			end)
			flash.Destroying:Once(function() touchConnect:Disconnect() end)

			flash.Velocity = char.HumanoidRootPart.CFrame.LookVector * -20 + Vector3.new(0, 10, 0)
			flash:SetNetworkOwner(player)
		end))
		table.insert(lastActionTasks[player], task.delay(anim.animTrack.Length - 0.25, function()
			_binder.tellSomething("FlashlightDiscarded", player)
			_checker.RemoveBlock(player, "Discarding")
		end))

		anim:Play(0.25)
	end,
	["INVENTORY"] = function(player, state)
		if _checker.HasBlock(player, "InventoryState") then
			_checker.RemoveBlock(player, "InventoryState")
			_checker.AddBlock(player, "InventoryDebounce", 0, "INVENTORY", false)
			task.delay(0.81, _checker.RemoveBlock, player, "InventoryDebounce")

			_walk.RemoveAdditionalSpeed(player, "InventoryState")
		else
			if _checker.HasBlock(player, "InventoryDebounce") then return end
			if _checker.IsBlockedExcept(player, 2, "Crouching", false) then return end

			_checker.AddBlock(player, "InventoryState", 3, "INVENTORY", true)
			_walk.ChangeAdditionalSpeed(player, "InventoryState", -50)
		end
	end
}

local function pullBackFlashPullOutRadio(player)
	if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightBeingPulledBack", "Crouching"}, false) then return end

	local oldAnim
	local timeLim

	oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightPullBack"))
	timeLim = 0.92
	if not oldAnim then
		oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightTurnOffPullBack"))
		timeLim = 1.25

		if not oldAnim or oldAnim.animTrack.TimePosition < 0.643 then return end
	end

	local timePos = oldAnim.animTrack.TimePosition
	if timePos > timeLim then return end

	if _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("PutBackFlashPullOutRadio")) then return end

	cleanUpOldActionTasks(player)

	oldAnim:Stop(timeLim - timePos, false)

	local anim =
		_animation.new(_animlist.GetAnimation("PutBackFlashPullOutRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			priority = Enum.AnimationPriority.Action2
		})
	anim:Play(timeLim - timePos, timeLim - timePos)

	local char = player.Character
	local rightLegFlash = char["Right Leg"].Flashlight
	local rightArmFlash = char["Right Arm"].Flashlight

	rightLegFlash.Enabled = false
	rightArmFlash.Enabled = true

	local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 0.516 - timePos,
				rightLegFlash, rightArmFlash,
				char.Torso["Right Hip"], char.Torso["Right Shoulder"],
				0.4, 1.4, crouchBinder))
	end

	table.insert(lastActionTasks[player], task.delay(0.92 - timePos, function()
		rightLegFlash.Enabled = true
		rightArmFlash.Enabled = false

		_checker.RemoveBlock(player, "FlashlightPulledOut")
		_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
		_walk.RemoveAdditionalSpeed(player, "PullingBackFlashlight")
	end))
	table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledBack", player, 0.92 - timePos))

	_binder.tellSomethingBindable("PullBackFlashlightPullOutRadio", player)
end

_binder.Subscribe("PullBackRadioPullOutFlashlight", function(player)
	local anim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("PutBackRadioPullOutFlash"))
	local timePos = anim.animTrack.TimePosition

	local char = player.Character
	local rightLegFlash = char["Right Leg"].Flashlight
	local rightArmFlash = char["Right Arm"].Flashlight

	local crouchBinder = _walk.GetWalkStateData(player).IsCrouched
	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
			"AnimateFlashlight", v, 1.65 - timePos,
			rightArmFlash, rightLegFlash,
			char.Torso["Right Hip"], char.Torso["Right Shoulder"],
			0.4, 1.4, crouchBinder))
	end

	table.insert(lastActionTasks[player], task.delay(1.61 - timePos, function()
		_checker.AddBlock(player, "FlashlightBeingPulledOut", 2, "FLASHLIGHT", true)
	end))

	table.insert(lastActionTasks[player], task.delay(1.65 - timePos, function()
		rightLegFlash.Enabled = true
		rightArmFlash.Enabled = false
		_walk.ChangeAdditionalSpeed(player, "PullingOutFlashlight", -8)
	end))

	table.insert(lastActionTasks[player], task.delay(2.05 - timePos, function()
		rightLegFlash.Enabled = false
		rightArmFlash.Enabled = true

		_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
		_checker.RemoveBlock(player, "FlashlightBeingPulledOut")

		_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
	end))
	table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, 1.69 - timePos))
end, true)

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if control.action == "INVENTORY" then actions["INVENTORY"](player, state) return end

	if not require(player.InventoryData).HasFlashlight then return end
	if control.action == "RADIO" and _checker.HasBlock(player, "FlashlightBeingPulledBack") then
		pullBackFlashPullOutRadio(player)
		return
	end

	if control.owner ~= "FLASHLIGHT" then return end
	if _checker.HasBlockOfGroup(player, "RADIO") then return end

	actions[control.action](player, state)
end)

_binder.Subscribe("PickingUpFlashlight", function(player)
	local char = player.Character

	local rightLegFlash = char["Right Leg"].Flashlight
	local rightArmFlash = char["Right Arm"].Flashlight

	for _, v in ipairs(pls:GetPlayers()) do
		_binder.tellSomethingPredicted(
			"AnimateFlashlight", v, 0.65,
			rightArmFlash, rightLegFlash, 0.2)
	end
end, true)

local playerPickUpAnims = {}
rs.RemoteEvents.Inventory.ItemPickUp.OnServerEvent:Connect(function(player, item, state)
	if state then
		local heightDiff = player.Character.HumanoidRootPart.Position.Y - item.Position.Y
		if heightDiff < 0.4 then
			return
		elseif heightDiff > 0.75 then
			if not _checker.HasBlock(player, "Crouching") then return end

			_binder.tellSomethingBindable("PickingUp".. item.Name, player)
			local anim = _animation.new(_animlist.GetAnimation(item.Name.. "CrouchedPickUp"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.RemoveBlock(player, "PickingUpItem")

					local value = Instance.new("NumberValue")
					value.Value = -16

					ts:Create(value, TweenInfo.new(1.2), { Value = 0 }):Play()
					local connect
					connect = value:GetPropertyChangedSignal("Value"):Connect(function()
						_walk.ChangeAdditionalSpeed(player, "PickingUpItem", value.Value)
						if value.Value <= 0 then
							value:Destroy()
							connect:Disconnect()

							_walk.RemoveAdditionalSpeed(player, "PickingUpItem")
						end
					end)

					_binder.tellSomethingBindable("ItemPickedUp", player, item)
					playerPickUpAnims[player] = nil
				end,
				priority = Enum.AnimationPriority.Action2
			})

			playerPickUpAnims[player] = anim
			anim:Play(0.4)

			_checker.AddBlock(player, "PickingUpItem", 2, "INVENTORY", false)
			_walk.ChangeAdditionalSpeed(player, "PickingUpItem", -50)
		else
			
		end
	else
		if not playerPickUpAnims[player] then return end


	end
end)