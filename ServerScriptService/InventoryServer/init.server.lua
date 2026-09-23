local cs = game:GetService("CollectionService")
local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")
local ts = game:GetService("TweenService")
local sp = game:GetService("AnimationClipProvider")

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)
local _sparkles = require(rs.VisualEffects.SparklesModule)

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)
local _injuries = require(sss.InjuryServer.InjuryModule)

local _config = require(sss.ServerConfig)

local droppedItemConnects = {}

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
	local startTime = os.clock()
	local connection
	connection = rns.Heartbeat:Connect(function()
		local elapsed = os.clock() - startTime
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

local additionalIdles = {}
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

local function scaleEffect(effect: Model, duration, finalSize)
	local timeStart = os.clock()
	local startSize = effect:GetScale()

	local conn;
	conn = rns.Heartbeat:Connect(function()
		local progression = (os.clock() - timeStart) / duration
		effect:ScaleTo(math.lerp(startSize, finalSize, progression))

		if progression >= 1 then
			conn:Disconnect()
		end
	end)
end

local burnMarks = {
	"http://www.roblox.com/asset/?id=10618293971",
	"http://www.roblox.com/asset/?id=486848095"
}

local function spawnBurnMark(sparkle, otherPart)
	task.spawn(function()
		local burnMark = Instance.new("Part")
		burnMark.Transparency = 1
		burnMark.CanCollide = false
		burnMark.CanQuery = false
		burnMark.CanTouch = false
		burnMark.AudioCanCollide = false
		burnMark.EnableFluidForces = false
		local size = math.random(3, 4)
		burnMark.Size = Vector3.new((size + math.random(-1, 1)) / 10, 0.01, (size + math.random(-1, 1)) / 10)
		burnMark.Name = "BurnMark"
		burnMark.Anchored = true

		local decal = Instance.new("Decal", burnMark)
		local burnMarkColor = math.random(150, 255)
		decal.Color3 = Color3.fromRGB(burnMarkColor, burnMarkColor, burnMarkColor)
		decal.Face = Enum.NormalId.Top
		decal.ColorMap = burnMarks[math.random(1, #burnMarks)]
		decal.Transparency = math.random(15, 60) / 100

		local params = RaycastParams.new()
		params.RespectCanCollide = true
		params.CollisionGroup = "Default"

		local raycast = workspace:Raycast(sparkle.Position, otherPart.Position:Lerp(sparkle.Position, 0.5) - sparkle.Position, params)
		if raycast then
			burnMark.Parent = raycast.Instance
			burnMark.Anchored = burnMark.Parent.Anchored
			if not burnMark.Anchored then burnMark:Destroy() return end

			burnMark.CFrame = CFrame.new(raycast.Position, raycast.Position + raycast.Normal)
			* CFrame.Angles(math.rad(-90), math.rad(math.random(-120, 120)), 0)
		else
			burnMark:Destroy()
		end
	end)
end

local bruiseImagery = {
	"rbxassetid://16104888941",
	"rbxassetid://16104889998",
	"rbxassetid://16104895123",
	"rbxassetid://16104896428"
}

local cutVfx = {
	"rbxassetid://16104897430",
	"rbxassetid://16104898642"
}

local bloodSplatters = {
	"rbxassetid://16104899737",
	"rbxassetid://119272733960545",
	"rbxassetid://133526260794677"
}

local function clampToSurface(localPos, halfSize, localNormal, margin)
    local nx, ny, nz = math.abs(localNormal.X), math.abs(localNormal.Y), math.abs(localNormal.Z)
    local x, y, z = localPos.X, localPos.Y, localPos.Z

    if nx < 0.9 then
        local limit = math.max(halfSize.X - margin, 0)
        x = math.clamp(x, -limit, limit)
    end
    if ny < 0.9 then
        local limit = math.max(halfSize.Y - margin, 0)
        y = math.clamp(y, -limit, limit)
    end
    if nz < 0.9 then
        local limit = math.max(halfSize.Z - margin, 0)
        z = math.clamp(z, -limit, limit)
    end

    return Vector3.new(x, y, z)
end

local function throwFlashlight(player, flashlight)
	local char = player.Character

	require(player.InventoryData).HasFlashlight = false
	char["Right Leg"].Flashlight.Part1 = nil
	char["Right Leg"].Flashlight.Enabled = false
	char["Right Arm"].Flashlight.Part1 = nil
	char["Right Arm"].Flashlight.Enabled = false
	char["Left Arm"].Flashlight.Part1 = nil
	char["Left Arm"].Flashlight.Enabled = false
	flashlight.LightsBlock.LightSurface.PlayerToHideFrom = nil

	local sound = rs.Sounds.Inventory.ThrownItemWind:Clone()
	sound.Parent = flashlight
	sound:Play()

	flashlight.CanCollide = true
	flashlight.CanTouch = true
	flashlight.CanQuery = true
	flashlight.AudioCanCollide = true

	local connects = {}

	local firstHit = true
	local touchConnect = flashlight.Touched:Connect(function(hit)
		if firstHit then
			if hit.Parent:FindFirstChildOfClass("Humanoid") then
				local injury = _injuries.afflictInjury(
					_injuries.GetLimbData(pls:GetPlayerFromCharacter(hit.Parent), hit),
					_injuries.InjuryTypes["Blunt"], _injuries.BleedingTypes["Normal"],
					math.ceil(flashlight.AssemblyLinearVelocity.Magnitude / 7))

				local params = RaycastParams.new()
				params.FilterDescendantsInstances = {flashlight}
				params.FilterType = Enum.RaycastFilterType.Exclude

				local raycast = workspace:Raycast(flashlight.Position, hit.Position - flashlight.Position, params)
				if raycast then
					local localPos = hit.CFrame:PointToObjectSpace(raycast.Position)
					local localNormal = hit.CFrame:VectorToObjectSpace(raycast.Normal)
					local halfSize = hit.Size / 2

					local clampedLocalPos = clampToSurface(localPos, halfSize, localNormal, 0.2)
					local worldPos = hit.CFrame:PointToWorldSpace(clampedLocalPos)

					local baseCFrame = CFrame.lookAt(worldPos, worldPos + raycast.Normal)
					local markCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)
					if hit.Name == "Torso" then markCFrame = markCFrame + markCFrame.LookVector * -0.05 end

					local bruiseMark = Instance.new("Part", hit)
					bruiseMark.Size = Vector3.new(0.4, 0.4, 0.1)
					bruiseMark.Transparency = 1
					bruiseMark.Name = "BruiseMark"
					bruiseMark.CFrame = markCFrame
					bruiseMark.CanCollide = false
					bruiseMark.CanQuery = false
					bruiseMark.CanTouch = false
					bruiseMark.AudioCanCollide = false

					local bruiseWeld = Instance.new("WeldConstraint", bruiseMark)
					bruiseWeld.Part0 = bruiseMark
					bruiseWeld.Part1 = hit

					local actualBruiseMark = Instance.new("Decal", bruiseMark)
					actualBruiseMark.ColorMapContent = Content.fromUri(bruiseImagery[math.random(1, #bruiseImagery)])
					actualBruiseMark.Face = Enum.NormalId.Front
					actualBruiseMark.ZIndex = 2
					actualBruiseMark.Transparency = 0.1

					local createdBleedVFX = {}
					for _ = 1, math.random(1, 2) do
						local splatterCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)

						local bloodSplatter = Instance.new("Part", bruiseMark)
						bloodSplatter.Size = Vector3.new(0.4, 0.4, 0.1)
						bloodSplatter.Transparency = 1
						bloodSplatter.Name = "BloodSplatter"
						bloodSplatter.CFrame = splatterCFrame
						bloodSplatter.CanCollide = false
						bloodSplatter.CanQuery = false
						bloodSplatter.CanTouch = false
						bloodSplatter.AudioCanCollide = false
						local splatterWeld = Instance.new("WeldConstraint", bloodSplatter)
						splatterWeld.Part0 = bruiseMark
						splatterWeld.Part1 = bloodSplatter

						local actualBloodSplatter = Instance.new("Decal", bloodSplatter)
						actualBloodSplatter.ColorMapContent = Content.fromUri(bloodSplatters[math.random(1, #bloodSplatters)])
						actualBloodSplatter.Color3 =
							actualBloodSplatter.ColorMap == bloodSplatters[1] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(167, 0, 0)
						actualBloodSplatter.Face = Enum.NormalId.Front
						actualBloodSplatter.ZIndex = 1
						actualBloodSplatter.Transparency = math.random(10, 40) / 100

						createdBleedVFX[#createdBleedVFX+1] = bloodSplatter
					end

					injury.InjuryVFX[1] = bruiseMark
					injury.InjuryVFX[2] = createdBleedVFX
				end

				_audio.playOnce(rs.Sounds.Injuries, "LightBlunt", hit, 0.7)
				_audio.playOnce(rs.Sounds.Inventory, "PlasticHit", hit, 0.7)
				_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", hit, 0.5)
			else
				local params = RaycastParams.new()
				params.RespectCanCollide = true

				local soundPos = flashlight
				local raycast = workspace:Raycast(flashlight.Position + Vector3.new(0, 0.5, 0), flashlight.Position - hit.Position)
				if raycast then
					local soundBrick = Instance.new("Part")
					soundBrick.Name = "ThrowSoundPos"
					soundBrick.Transparency = 1
					soundBrick.CanCollide = false
					soundBrick.CanTouch = false
					soundBrick.AudioCanCollide = false
					soundBrick.CanQuery = false
					soundBrick.CastShadow = false
					soundBrick.Position = raycast.Position:Lerp(flashlight.Position, 0.7)
					soundBrick.Parent = hit

					soundPos = soundBrick
					task.delay(10, function() soundBrick:Destroy() end)
				end

				_audio.playOnce(rs.Sounds.Inventory, "PlasticHit", soundPos, 0.7)
				_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.5)
			end

			sound:Stop()
			sound:Destroy()

			firstHit = false

			local anotherChance = math.random(1, 100)
			if anotherChance <= 2 then
				if require(flashlight.FlashlightData).Enabled then toggleFlashlight(flashlight, nil, false) end
				require(flashlight.FlashlightData).IsMalfunctioning = true

				flashlight.IsBroken.Value = true

				if droppedItemConnects[flashlight] then
					for _, v in ipairs(droppedItemConnects[flashlight]) do v:Disconnect() end
				end

				_audio.playOnce(rs.Sounds.Inventory.Scripted, "Death", flashlight, 0.2)
				_audio.playOnce(rs.Sounds.Inventory.Scripted, "Malfunctioned", flashlight, 0.07)

				local firstSparklesBatch;
				local secondSparklesBatch;

				task.spawn(function()
					firstSparklesBatch = _sparkles.new({ CFrame = flashlight.CFrame + Vector3.new(0, 0.25, 0) }, { Xmin = 20, Xmax = 75, Ymin = 20, Ymax = 60 }, {
						client = player,
						emitter = flashlight,
						collideable = true,
						rate = 24,
						color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
						trailLT = 0.12,
						lifetime = 2,
						lightEmission = 1,
						actualLight = true,
						collisionCallback = spawnBurnMark
					})

					secondSparklesBatch = _sparkles.new({ CFrame = flashlight.CFrame + Vector3.new(0, 0.25, 0) }, { Xmin = 20, Xmax = 75, Ymin = 20, Ymax = 60 }, {
						client = player,
						emitter = flashlight,
						collideable = true,
						rate = 12,
						color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
						trailLT = 0.12,
						lifetime = 2,
						lightEmission = 1,
						actualLight = true,
						collisionCallback = spawnBurnMark
					})
				end)

				local burningDownSfx = rs.Sounds.Inventory.Scripted.BurningDown:Clone()
				burningDownSfx.Parent = flashlight
				burningDownSfx.Volume = 0

				ts:Create(burningDownSfx, TweenInfo.new(2), { Volume = 0.25 }):Play()
				burningDownSfx:Play()

				for _ = 20, 0, -1 do
					_sparkles.new(
					{ Position = flashlight.Position + Vector3.new(0, 0.25, 0), CFrame = flashlight.CFrame },
					{ Xmin = 12, Xmax = 35, Ymin = 12, Ymax = 35, Zmin = 12, Zmax = 27 }, {
						client = player,
						emitter = flashlight,
						collideable = true,
						rate = math.random(1, 3),
						color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
						trailLT = 0.12,
						lifetime = 2,
						lightEmission = 1,
						actualLight = true,
						collisionCallback = spawnBurnMark
					}):EmitPredicted(0, "Shoot", { Position = flashlight.Position + Vector3.new(0, 0.1, 0), CFrame = flashlight.CFrame })
					task.wait(math.random(100, 400) / 1000)
				end

				ts:Create(burningDownSfx, TweenInfo.new(0.8), { Volume = 0 }):Play()
				task.delay(0.8, function()
					burningDownSfx:Destroy()
				end)

				task.delay(0.2, function()
					local burnMarkEffect = rs.Effects.BurnMark:Clone()
					burnMarkEffect.Size = Vector3.new(0.5, 0.01, 0.5)

					flashlight.SurfaceAppearance:Destroy()
					rs.Effects.SurfaceAppearances["FlashlightBurned".. tostring(math.random(1, 2))]:Clone().Parent = flashlight

					local params = RaycastParams.new()
					params.RespectCanCollide = true
					params.CollisionGroup = "Default"

					local raycast = workspace:Raycast(flashlight.Position, Vector3.new(0, -100, 0), params)
					if raycast then
						burnMarkEffect.CFrame = CFrame.new(raycast.Position, raycast.Position + raycast.Normal) * CFrame.Angles(math.rad(-90), 0, 0)
						burnMarkEffect.Parent = raycast.Instance
						ts:Create(burnMarkEffect, TweenInfo.new(1.5), { Size = Vector3.new(3, 0.01, 3) }):Play()
					else
						burnMarkEffect:Destroy()
					end
				end)

				_audio.playOnce(rs.Sounds.Inventory.Scripted, "Death", flashlight, 0.6)
				_audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightBang", flashlight, 1.2)
				task.delay(0.4, function() _audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightAdditionalBang", flashlight, 2) end)

				local fireEffect = rs.Effects.FireEffect:Clone()
				fireEffect.Parent = flashlight
				fireEffect:ScaleTo(0.42)
				fireEffect:MoveTo(flashlight.Position)

				local weld = Instance.new("WeldConstraint")
				weld.Part0 = flashlight
				weld.Part1 = fireEffect.PrimaryPart
				weld.Parent = fireEffect.PrimaryPart

				_audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightSetOff", flashlight, 0.6)
				task.delay(0.7, function() _audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightCookingOff", flashlight, 0.6) end)

				firstSparklesBatch:EmitPredicted(0.2, "SprayWithFunnies", { CFrame = flashlight.CFrame })

				task.spawn(function()
					for _ = 25, 0, -1 do
						_sparkles.new(
						{ Position = flashlight.Position + Vector3.new(0, 0.25, 0), CFrame = flashlight.CFrame },
						{ Xmin = 10, Xmax = 35, Ymin = 10, Ymax = 35, Zmin = 20, Zmax = 60 }, {
							client = player,
							emitter = flashlight,
							collideable = true,
							rate = math.random(3, 7),
							color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
							trailLT = 0.12,
							lifetime = 2,
							lightEmission = 1,
							actualLight = true,
							collisionCallback = spawnBurnMark
						}):Emit("Spray")
						task.wait(0.2)
					end
				end)

				task.delay(5.2, function()
					_audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightAdditionalBang", flashlight, 2)
					_audio.playOnce(rs.Sounds.Inventory.Scripted, "FlashlightFinalBang", flashlight, 0.9)

					for _, v in ipairs(fireEffect.Content:GetDescendants()) do
						if not v:IsA("ParticleEmitter") then continue end
						v.Enabled = false
					end

					task.delay(4, function()
						fireEffect:Destroy()
					end)
				end)

				secondSparklesBatch:EmitPredicted(5, "SprayWithFunnies", { CFrame = flashlight.CFrame })

				local light = Instance.new("PointLight", flashlight)
				light.Brightness = 0
				light.Range = 9
				light.Color = Color3.fromRGB(210, 82, 18)
				light.Enabled = true

				ts:Create(light, TweenInfo.new(0.75), { Color = Color3.fromRGB(209, 68, 12) }):Play()

				ts:Create(light, TweenInfo.new(0.2), { Brightness = 10, Range = 5 }):Play()
				task.delay(0.35, function()
					ts:Create(light, TweenInfo.new(0.4), { Brightness = 2.7 }):Play()
					task.wait(1.8)
					ts:Create(light, TweenInfo.new(3), { Brightness = 0, Range = 4 }):Play()
					task.wait(3)
					light:Destroy()
				end)

				local lightPos = flashlight.Position
				for _, v in ipairs(pls:GetPlayers()) do
					local diff = (v.Character.HumanoidRootPart.Position - lightPos).Magnitude
					local severity = "None"
					if diff <= 25 then
						severity = "Major"
						_animation.new(_animlist.GetAnimation("ConcussedStanding"), v.Character.Humanoid.Animator, {
							eventCallback = _animation.AnimationEvents.Stopped,
							responseCallback = function()
								_checker.RemoveBlock(v, "Concussed")
								_walk.RemoveAdditionalSpeed(v, "Concussed")
							end,
							priority = Enum.AnimationPriority.Action4,
							speed = 0.87
						}):Play(0.43)

						_walk.ChangeAdditionalSpeed(v, "Concussed", -500)
						_checker.AddBlock(v, "Concussed", 4, "Stunlocks", true)

						_binder.tellSomething("ThinkPreset", player, "Concussed", 1.2, 3, "Alert", nil, 8, "LetMeForget")

						local params = RaycastParams.new()
						params.FilterDescendantsInstances = {flashlight}
						params.FilterType = Enum.RaycastFilterType.Exclude

						for _, vv in pairs(_injuries.GetConsciousnessData(v).LimbDatas) do
							local target = vv

							local createdCutVFX = {}
							local createdBleedVFX = {}

							local limb = vv.LimbItself
							local halfSize = limb.Size / 2

							local spread = 0.2
							local localOffset = Vector3.new(
								(math.random() * 2 - 1) * halfSize.X * spread,
								(math.random() * 2 - 1) * halfSize.Y * spread,
								(math.random() * 2 - 1) * halfSize.Z * spread
							)
							local targetPos = limb.CFrame:PointToWorldSpace(localOffset)

							local raycastCheck = workspace:Raycast(lightPos, targetPos - lightPos, params)
							if raycastCheck then
								local plr = pls:GetPlayerFromCharacter(raycastCheck.Instance.Parent)
								if plr then
									local data = _injuries.GetLimbData(plr, raycastCheck.Instance)
									if data then
										target = data
										local hitPart = target.LimbItself

										for _ = 1, math.random(3, 6) do
											local localPos = hitPart.CFrame:PointToObjectSpace(raycastCheck.Position)
											local localNormal = hitPart.CFrame:VectorToObjectSpace(raycastCheck.Normal)
											local halfSize = hitPart.Size / 2

											local clampedLocalPos = clampToSurface(localPos, halfSize, localNormal, 0.2)
											local worldPos = hitPart.CFrame:PointToWorldSpace(clampedLocalPos)

											local baseCFrame = CFrame.lookAt(worldPos, worldPos + raycastCheck.Normal)
											local markCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)
											if hitPart.Name == "Torso" then markCFrame = markCFrame + markCFrame.LookVector * -0.05 end

											local cutMark = Instance.new("Part", hitPart)
											cutMark.Size = Vector3.new(0.4, 0.4, 0.1)
											cutMark.Transparency = 1
											cutMark.Name = "CutMark"
											cutMark.CFrame = markCFrame
											cutMark.CanCollide = false
											cutMark.CanQuery = false
											cutMark.CanTouch = false
											cutMark.AudioCanCollide = false

											local cutWeld = Instance.new("WeldConstraint", cutMark)
											cutWeld.Part0 = cutMark
											cutWeld.Part1 = hitPart

											local actualCutMark = Instance.new("Decal", cutMark)
											actualCutMark.ColorMapContent = Content.fromUri(cutVfx[math.random(1, #cutVfx)])
											actualCutMark.Face = Enum.NormalId.Front
											actualCutMark.ZIndex = 2

											createdCutVFX[#createdCutVFX+1] = cutMark

											for _ = 1, math.random(1, 2) do
												local splatterCFrame = (baseCFrame + baseCFrame.LookVector * -0.1) * CFrame.Angles(0, 0, math.random() * math.pi * 2)

												local bloodSplatter = Instance.new("Part", cutMark)
												bloodSplatter.Size = Vector3.new(0.4, 0.4, 0.1)
												bloodSplatter.Transparency = 1
												bloodSplatter.Name = "BloodSplatter"
												bloodSplatter.CFrame = splatterCFrame
												bloodSplatter.CanCollide = false
												bloodSplatter.CanQuery = false
												bloodSplatter.CanTouch = false
												bloodSplatter.AudioCanCollide = false

												local splatterWeld = Instance.new("WeldConstraint", bloodSplatter)
												splatterWeld.Part0 = cutMark
												splatterWeld.Part1 = bloodSplatter

												local actualBloodSplatter = Instance.new("Decal", bloodSplatter)
												actualBloodSplatter.ColorMapContent = Content.fromUri(bloodSplatters[math.random(1, #bloodSplatters)])
												actualBloodSplatter.Color3 =
													actualBloodSplatter.ColorMap == bloodSplatters[1] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(167, 0, 0)
												actualBloodSplatter.Face = Enum.NormalId.Front
												actualBloodSplatter.ZIndex = 1
												actualBloodSplatter.Transparency = math.random(10, 40) / 100

												createdBleedVFX[#createdBleedVFX+1] = bloodSplatter
											end
										end
									end
								end
							end

							local injurySlash = _injuries.afflictInjury(target,
								_injuries.InjuryTypes["Slash"], _injuries.BleedingTypes["Normal"],
								math.ceil(diff / 7))
							local injuryPiercing = _injuries.afflictInjury(target,
								_injuries.InjuryTypes["Piercing"], _injuries.BleedingTypes["Normal"],
								math.ceil(diff / 7))

							injurySlash.InjuryVFX = createdCutVFX
							injuryPiercing.InjuryVFX = createdBleedVFX
						end
					elseif diff > 25 and diff < 65 then
						severity = "Minor"
					end

					_binder.tellSomething("FlashlightExplosion", v, flashlight, severity)
				end

				task.delay(4.8, function()
					local anotherLight = Instance.new("PointLight", flashlight)
					anotherLight.Brightness = 0
					anotherLight.Range = 10
					anotherLight.Color = Color3.fromRGB(210, 82, 18)
					anotherLight.Enabled = true

					ts:Create(anotherLight, TweenInfo.new(0.75), { Color = Color3.fromRGB(209, 68, 12) }):Play()
					scaleEffect(fireEffect, 0.2, 0.7)

					ts:Create(anotherLight, TweenInfo.new(0.2), { Brightness = 11, Range = 7 }):Play()
					task.delay(0.25, function()
						scaleEffect(fireEffect, 0.45, 0.25)
						ts:Create(anotherLight, TweenInfo.new(0.4), { Brightness = 3, Range = 5 }):Play()
						task.wait(0.4)
						ts:Create(anotherLight, TweenInfo.new(3.5), { Brightness = 0, Range = 3 }):Play()
						task.wait(1.9)
						fireEffect.Base.Fire.Enabled = false
						task.wait(1.6)
						anotherLight:Destroy()
					end)
				end)
			else
				local chance = math.random(1, 100)
				if chance <= 10 then
					task.spawn(toggleFlashlight, flashlight)
				end
			end
		else
			local params = RaycastParams.new()
			params.RespectCanCollide = true

			local soundPos = flashlight
			local raycast = workspace:Raycast(flashlight.Position + Vector3.new(0, 0.5, 0), flashlight.Position - hit.Position)
			if raycast then
				local soundBrick = Instance.new("Part")
				soundBrick.Name = "ThrowSoundPos"
				soundBrick.Transparency = 1
				soundBrick.CanCollide = false
				soundBrick.CanTouch = false
				soundBrick.AudioCanCollide = false
				soundBrick.CanQuery = false
				soundBrick.CastShadow = false
				soundBrick.Position = raycast.Position:Lerp(flashlight.Position, 0.7)
				soundBrick.Parent = hit

				soundPos = soundBrick
				task.delay(10, function() soundBrick:Destroy() end)
			end

			local chance = math.random(1, 100)
			if chance <= 3 then
				task.spawn(toggleFlashlight, flashlight)
			end

			_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.32)
			if math.random() > 0 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
		end
	end)

	connects[1] = touchConnect
	connects[2] = flashlight.Destroying:Once(function() touchConnect:Disconnect() end)
	droppedItemConnects[flashlight] = connects
end

local heartbeats = {}
local actions = {
    ["FLASHLIGHT"] = function(player, state)
        if _checker.IsBlockedExceptBatch(player, 2, {"FlashlightPulledOut", "Crouching", "Prone"}, false) then return end

		cleanUpOldActionTasks(player)
		_binder.tellSomething("InputHandled", player, "FLASHLIGHT", "FLASHLIGHT")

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
					toggleFlashlight(player.Character.Flashlight, player)
					_walk.ChangeAdditionalSpeed(player, "PullingBackFlashlight", -8)
				end))

				local char = player.Character
				local rightLegFlash = char["Right Leg"].Flashlight
				local rightArmFlash = char["Right Arm"].Flashlight

				local crouched = _checker.HasBlock(player, "Crouching")
				for _, v in ipairs(pls:GetPlayers()) do
					table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.25,
						rightLegFlash, rightArmFlash,
						char.Torso["Right Shoulder"], 0.25, 1.2, crouched, 0.7))
				end

				table.insert(lastActionTasks[player], task.delay(1.4, function()
					_walk.RemoveAdditionalSpeed(player, "PullingBackFlashlight")
				end))

				local predictTime = anim.animTrack.Length - 0.34
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "FlashlightBeingPulledBack", 3, "FLASHLIGHT", true)
            else
				local anim;
				local prone = false
				if _checker.HasBlock(player, "Prone") then
					prone = true
					anim = _animation.new(_animlist.GetAnimation("FlashlightPullBackProne"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "FlashlightPulledOut")
							_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
						end,
						priority = Enum.AnimationPriority.Action2
					})
				else
					anim = _animation.new(_animlist.GetAnimation("FlashlightPullBack"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "FlashlightPulledOut")
							_checker.RemoveBlock(player, "FlashlightBeingPulledBack")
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
						"AnimateFlashlight", v, 0.4,
						rightLegFlash, rightArmFlash,
						char.Torso["Right Shoulder"], 0.25, 0.9, crouched, 0.4))
				end

				table.insert(lastActionTasks[player], task.delay(0.9, function()
					_walk.RemoveAdditionalSpeed(player, "PullingBackFlashlight")
				end))

				_walk.ChangeAdditionalSpeed(player, "PullingBackFlashlight", -8)

				local predictTime = anim.animTrack.Length - 0.34
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledBack", player, predictTime))

				playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.5)
				if prone then anim:Play(0.5) else anim:Play(0.34) end

				_checker.AddBlock(player, "FlashlightBeingPulledBack", 3, "FLASHLIGHT", true)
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

			local oldPullOut = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightPullOut"))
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
				task.spawn(function() player.Character.Flashlight:SetNetworkOwner(player) end)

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
					task.spawn(function() flashlight:SetNetworkOwner(player) end)

					local throwStrength = 0.35 + additionalThrowStrength
					_binder.tellSomethingPredicted("FlashlightThrownOut", player, 0.8, flashlight, throwStrength)

					task.delay(0.75, function()
						print("Throwing (UNDERHAND) item FLASHLIGHT with throwStrength.. ".. throwStrength)
						throwFlashlight(player, flashlight)

						flashlight.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 75 * throwStrength) + Vector3.new(0, 7, 0)
						task.spawn(function() flashlight:SetNetworkOwner(player) end)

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
					task.spawn(function() flashlight:SetNetworkOwner(player) end)

					local throwStrength = 0.44 + additionalThrowStrength
					_binder.tellSomethingPredicted("FlashlightThrownOut", player, 0.8, flashlight, throwStrength)

					task.delay(0.75, function()
						print("Throwing (OVERHAND) item FLASHLIGHT with throwStrength.. ".. throwStrength)
						throwFlashlight(player, flashlight)

						flashlight.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 135 * throwStrength) + Vector3.new(0, 20, 0)
						task.spawn(function() flashlight:SetNetworkOwner(player) end)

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

			task.spawn(function() flash:SetNetworkOwner(player) end)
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

local function pullBackFlashPullOutRadio(player)
	if _checker.IsBlockedExceptBatch(player, 3, {"FlashlightBeingPulledBack", "Crouching"}, false) then return end

	local oldAnim
	local timeLim

	oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightPullBack"))
	timeLim = 0.44
	if not oldAnim then
		oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("FlashlightTurnOffPullBack"))
		timeLim = 0.88

		if not oldAnim or oldAnim.animTrack.TimePosition < 0.64 then return end
	end

	local timePos = oldAnim.animTrack.TimePosition
	if timePos > timeLim then return end

	if _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("PutBackFlashPullOutRadio")) then return end

	_binder.tellSomething("InputHandled", player, "FLASHLIGHT", "FLASHLIGHT")
	cleanUpOldActionTasks(player)

	oldAnim:Stop(timeLim + 0.2 - timePos, false)

	local anim =
		_animation.new(_animlist.GetAnimation("PutBackFlashPullOutRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			priority = Enum.AnimationPriority.Action3
		})
	anim:Play(timeLim + 0.2 - timePos, timeLim + 0.2 - timePos)

	local char = player.Character
	local rightLegFlash = char["Right Leg"].Flashlight
	local rightArmFlash = char["Right Arm"].Flashlight

	local crouched = _checker.HasBlock(player, "Crouching")
	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 0.5 - timePos,
				rightLegFlash, rightArmFlash,
				char.Torso["Right Shoulder"], 0.4, 0.8, crouched))
	end

	table.insert(lastActionTasks[player], task.delay(0.92 - timePos, function()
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

	_binder.tellSomething("InputHandled", player, "RADIO", "RADIO")

	local crouched = _checker.HasBlock(player, "Crouching")
	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
			"AnimateFlashlight", v, 1.67 - timePos,
			rightArmFlash, rightLegFlash,
			char.Torso["Right Shoulder"], 0.3, 0.6, crouched))
	end

	table.insert(lastActionTasks[player], task.delay(1.65 - timePos, function()
		_checker.AddBlock(player, "FlashlightBeingPulledOut", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "PullingOutFlashlight", -8)
	end))

	table.insert(lastActionTasks[player], task.delay(2.05 - timePos, function()
		_checker.AddBlock(player, "FlashlightPulledOut", 2, "FLASHLIGHT", false)
		_checker.RemoveBlock(player, "FlashlightBeingPulledOut")

		_walk.RemoveAdditionalSpeed(player, "PullingOutFlashlight")
	end))
	table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("FlashlightPulledOut", player, 2.05 - timePos))
end, true)

local function additionalFlashlight(player)
	_binder.tellSomething("InputHandled", player, "FLASHLIGHT", "FLASHLIGHT")
	cleanUpOldActionTasks(player)

	_binder.tellSomething("AdditionalFlashlight", player)
	if _checker.HasBlock(player, "FlashlightAdditional") then
		_checker.AddBlock(player, "FlashlightAdditionalPullingBack", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "FlashlightAdditionalPullingBack", -8)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightAdditionalPullBack"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				additionalIdles[player][1]:Stop(0.3)

				_checker.RemoveBlock(player, "FlashlightAdditionalPullingBack")
				_checker.RemoveBlock(player, "FlashlightAdditional")

				_walk.RemoveAdditionalSpeed(player, "FlashlightAdditionalPullingBack")
			end,
			priority = Enum.AnimationPriority.Action3
		})

		additionalIdles[player][2]:Stop(0.3)

		local char = player.Character
		local rightLegFlash = char["Right Leg"].Flashlight
		local leftArmFlash = char["Left Arm"].Flashlight

		local crouched = _checker.HasBlock(player, "Crouching")
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 0.1,
				rightLegFlash, leftArmFlash,
				char.Torso["Left Shoulder"], 0.2, 0.6, crouched, 0.2))
		end

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.4)
		anim:Play(0.3)
	else
		_checker.AddBlock(player, "FlashlightAdditionalPullingOut", 3, "FLASHLIGHT", true)
		_checker.AddBlock(player, "FlashlightAdditional", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "FlashlightAdditionalPullingOut", -8)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightAdditionalPullOut"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				additionalIdles[player][2] =
					_animation.new(_animlist.GetAnimation("FlashlightAdditionalIdle"), player.Character.Humanoid.Animator, {
						looped = true,
						priority = Enum.AnimationPriority.Action3
					})
				additionalIdles[player][2]:Play(0.2)

				_checker.RemoveBlock(player, "FlashlightAdditionalPullingOut")
				_walk.RemoveAdditionalSpeed(player, "FlashlightAdditionalPullingOut")
			end,
			priority = Enum.AnimationPriority.Action3
		})

		if not additionalIdles[player] then additionalIdles[player] = {} end
		additionalIdles[player][1] =
			_animation.new(_animlist.GetAnimation(require(player.PlayerData).CurrentItem.Name.. "AddItemIdle"), player.Character.Humanoid.Animator, {
				looped = true,
				priority = Enum.AnimationPriority.Action3
			})
		additionalIdles[player][1]:Play(0.6)

		local char = player.Character
		local rightLegFlash = char["Right Leg"].Flashlight
		local leftArmFlash = char["Left Arm"].Flashlight

		local crouched = _checker.HasBlock(player, "Crouching")
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 0.25,
				leftArmFlash, rightLegFlash,
				char.Torso["Left Shoulder"], 0.25, 0.7, crouched, 0.2))
		end

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.4)
		anim:Play(0.2)
	end
end

local function turnAddFlash(player)
	if not _checker.HasBlock(player, "FlashlightAdditional") then return end

	_binder.tellSomething("InputHandled", player, "USE_ITEM", "FLASHLIGHT")
	cleanUpOldActionTasks(player)

	if _checker.HasBlock(player, "AddFlashEnabled") then
		_checker.AddBlock(player, "TurningAddFlashlight", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "TurningAddFlashlight", -8)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightAdditionalTurnOff"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "AddFlashEnabled")

				additionalIdles[player][2] =
					_animation.new(_animlist.GetAnimation("FlashlightAdditionalIdle"), player.Character.Humanoid.Animator, {
						looped = true,
						priority = Enum.AnimationPriority.Action3
					})
				additionalIdles[player][2]:Play(0.2)

				_checker.RemoveBlock(player, "TurningAddFlashlight")
				_walk.RemoveAdditionalSpeed(player, "TurningAddFlashlight")
			end,
			priority = Enum.AnimationPriority.Action3
		})
		additionalIdles[player][2]:Stop(0.2)

		table.insert(lastActionTasks[player], task.delay(0.4, function()
			toggleFlashlight(player.Character.Flashlight, player, true)
		end))

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.4)
		anim:Play(0.2)
	else
		_checker.AddBlock(player, "TurningAddFlashlight", 3, "FLASHLIGHT", true)
		_checker.AddBlock(player, "AddFlashEnabled", 0, "FLASHLIGHT", false)

		_walk.ChangeAdditionalSpeed(player, "TurningAddFlashlight", -8)

		local anim = _animation.new(_animlist.GetAnimation("FlashlightAdditionalTurnOn"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				additionalIdles[player][2] =
					_animation.new(_animlist.GetAnimation("FlashlightAdditionalIdleOn"), player.Character.Humanoid.Animator, {
						looped = true,
						priority = Enum.AnimationPriority.Action3
					})
				additionalIdles[player][2]:Play(0.2)

				_checker.RemoveBlock(player, "TurningAddFlashlight")
				_walk.RemoveAdditionalSpeed(player, "TurningAddFlashlight")
			end,
			priority = Enum.AnimationPriority.Action3
		})
		additionalIdles[player][2]:Stop(0.2)

		table.insert(lastActionTasks[player], task.delay(0.4, function()
			toggleFlashlight(player.Character.Flashlight, player, true)
		end))

		playRandomSound(player.Character.Flashlight, anim.animTrack.Length - 0.4)
		anim:Play(0.2)
	end
end

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if control.action == "INVENTORY" then actions["INVENTORY"](player, state) return end

	if not require(player.InventoryData).HasFlashlight then return end
	if require(player.PlayerData).CurrentItem ~= "NONE" then
		if _checker.IsBlockedExceptBatch(player, 2, {
			require(player.PlayerData).CurrentItem.Name.. "Equipped",
			"Crouching", "FlashlightAdditional"}, false) then return end
		if control.action == "FLASHLIGHT" then
			if _checker.HasBlock(player, "AddFlashEnabled") then turnAddFlash(player) else additionalFlashlight(player) end
		elseif control.action == "USE_ITEM" then turnAddFlash(player) end
	end

	if control.action == "RADIO" and _checker.HasBlock(player, "FlashlightBeingPulledBack") then
		pullBackFlashPullOutRadio(player)
		return
	end

	if control.owner ~= "FLASHLIGHT" then return end
	if _checker.HasBlockOfGroup(player, "RADIO") then return end

	actions[control.action](player, state)
end)

local speeds = {
	["FlashlightCrouchedTurnOffPickUp"] = 1.2,
	["FlashlightCrouchedPickUp"] = 1.1,
	["FlashlightPickUp"] = 1,
	["FlashlightTurnOffPickUp"] = 1
}

local transformByAnimation = {}
task.spawn(function()
	local animationsToGrabTransform =
		{"FlashlightCrouchedPickUp", "FlashlightCrouchedTurnOffPickUp", "FlashlightPickUp", "FlashlightTurnOffPickUp"}

	local animRig = ss.Rigs.FemaleRig:Clone()
	animRig.PrimaryPart.Anchored = true
	animRig.PrimaryPart.Position = Vector3.new()
	animRig.Parent = workspace

	for _, v in ipairs(animRig.Welds:GetChildren()) do
		local partToWeldToR = v.Weld.Value
		local partToWeldToC = animRig:FindFirstChild(partToWeldToR.Name)
		local motor6D = partToWeldToR:FindFirstChild(v.Name)
		local c0 = motor6D.C0
		local newCf = partToWeldToC.CFrame * c0

		motor6D:Destroy()
		v.CFrame = newCf

		if v.Name == "Flashlight" then
			local gripMotor = animRig["Right Arm"]:FindFirstChild("Flashlight")
			local newGripMotor = Instance.new("Motor6D")

			newGripMotor.Name = v.Name
			newGripMotor.Part0 = animRig["Right Arm"]
			newGripMotor.Part1 = v
			newGripMotor.Parent = animRig["Right Arm"]

			newGripMotor.C0 = gripMotor.C0
			newGripMotor.C1 = gripMotor.C1

			gripMotor:Destroy()
		else
			local newMotor6D = Instance.new("Motor6D")
			newMotor6D.Name = v.Name
			newMotor6D.Part0 = partToWeldToC
			newMotor6D.Part1 = v
			newMotor6D.Parent = partToWeldToC

			newMotor6D.C0 = c0
		end

		v.Parent = animRig
		v.Weld:Destroy()
	end

	for _, v in ipairs(animationsToGrabTransform) do
		local animId = _animlist.GetAnimation(v)
		local sequence = sp:GetAnimationClipAsync(animId)
		local times = {}

		for _, keyframe in ipairs(sequence:GetKeyframes()) do
			for _, descendant in ipairs(keyframe:GetDescendants()) do
				if descendant:IsA("Pose") and descendant.Name == "Flashlight" then
					if descendant.CFrame == CFrame.identity then continue end

					table.insert(times, keyframe.Time)
					break
				end
			end
		end

		table.sort(times)
		local desiredPosition = 0.6 / speeds[v] or 1
		for _, vv in ipairs(times) do
			if vv ~= 0 then desiredPosition = vv break end
		end

		local anim = Instance.new("Animation")
		anim.AnimationId = animId

		local track = animRig.Humanoid.Animator:LoadAnimation(anim)
		track:Play(0)
		track:AdjustSpeed(0)
		track.TimePosition = desiredPosition

		rns.Heartbeat:Wait()

		transformByAnimation[animId] = {desiredPosition, animRig["Right Arm"].Flashlight.Transform}
		print("Successfully cached Transform data for animation ".. v)

		track:Stop(0)
		anim:Destroy()
		track:Destroy()

		rns.Heartbeat:Wait()
	end

	animRig:Destroy()
	print(transformByAnimation)
	print("Flashlight pick up animations Transform preloading job done")
end)

local playerPickUpAnims = {}
_binder.Subscribe("PickingUpFlashlight", function(player, flashlightItself, anim)
	local char = player.Character

	local rightLegFlash = char["Right Leg"].Flashlight
	local rightArmFlash = char["Right Arm"].Flashlight

	task.delay(0.6, function()
		if not playerPickUpAnims[player] then return end
		flashlightItself.CanCollide = false
		flashlightItself.Parent = char

		flashlightItself.LightsBlock.LightSurface.PlayerToHideFrom = player

		if droppedItemConnects[flashlightItself] then
			for _, v in ipairs(droppedItemConnects[flashlightItself]) do v:Disconnect() end
		end
	end)

	if require(flashlightItself.FlashlightData).Enabled then
		task.delay(2.7, function() if not playerPickUpAnims[player] then return end
			require(player.InventoryData).HasFlashlight = true end)

		local desiredTimePosition, goalTransform = transformByAnimation[anim.animationId][1], transformByAnimation[anim.animationId][2]
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimatePickUp", v, desiredTimePosition - 0.5,
				flashlightItself, goalTransform, rightArmFlash, char.Torso["Right Shoulder"], 0.5))
		end

		task.delay(1.25, function()
			if not playerPickUpAnims[player] then return end
			toggleFlashlight(flashlightItself, player)
		end)

		task.delay(0.7, function()
			if not playerPickUpAnims[player] then return end

			_binder.tellSomethingPredicted("FlashlightPickedUp", player, 2)

			local crouched = _checker.HasBlock(player, "Crouching")
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 1.12,
					rightLegFlash, rightArmFlash,
					char.Torso["Right Shoulder"],
					0.4, 1.2, crouched, 0.6, true))
			end
		end)
	else
		task.delay(1.27, function() if not playerPickUpAnims[player] then return end
			require(player.InventoryData).HasFlashlight = true end)

		local desiredTimePosition, goalTransform = transformByAnimation[anim.animationId][1], transformByAnimation[anim.animationId][2]
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimatePickUp", v, desiredTimePosition - 0.5,
				flashlightItself, goalTransform, rightArmFlash, char.Torso["Right Shoulder"], 0.5))
		end

		task.delay(0.7, function()
			if not playerPickUpAnims[player] then return end

			_binder.tellSomethingPredicted("FlashlightPickedUp", player, 1.3)

			local crouched = _checker.HasBlock(player, "Crouching")
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 0.4,
					rightLegFlash, rightArmFlash,
					char.Torso["Right Shoulder"],
					0.3, 1.1, crouched, 0.6, true))
			end
		end)
	end
end, true)

_binder.answer("PickUpAttemptFlashlight", function(player, item)
	if item.IsBroken.Value then return false end
	if require(player.InventoryData).HasFlashlight then return false end
	return true
end, true)

_binder.Subscribe("BrokeFlashlightPickUp", function(player)
	player.Character["Right Arm"].Flashlight.Part1 = nil
	player.Character["Right Arm"].Flashlight.Enabled = false
	player.Character["Left Arm"].Flashlight.Part1 = nil
	player.Character["Left Arm"].Flashlight.Enabled = false
	player.Character["Right Leg"].Flashlight.Part1 = nil
	player.Character["Right Leg"].Flashlight.Enabled = false

	for _, v in ipairs(pls:GetPlayers()) do
		_binder.tellSomething("KillMotors", v, {
			player.Character["Right Arm"].Flashlight,
			player.Character["Left Arm"].Flashlight,
			player.Character["Right Leg"].Flashlight})
	end
end, true)

local cancellableThreshold = {
	["Flashlight"] = 0.6,
	["WalkieTalkie"] = 0.6
}

rs.RemoteEvents.Inventory.ItemPickUp.OnServerEvent:Connect(function(player, item, state)
	if state then
		if _checker.IsBlockedExceptBatch(player, 2, { "Crouching", "InventoryState" }, false) then return end

		local itemPosition = item:IsA("Model") and item.PrimaryPart.Position or item.Position
		if (itemPosition - player.Character.Head.Position).Magnitude > 5 then return end

		local attempt = _binder.askSomethingBindable("PickUpAttempt".. item.Name, player, item)
		if not attempt then return end

		for _, v in pairs(playerPickUpAnims) do
			if v[2] == item then return end
		end

		if item.Name == "VelesPrecisionRifle" then
			_binder.tellSomethingBindable("ItemPickedUp", player, item)
			return
		end

		local heightDiff = player.Character.HumanoidRootPart.Position.Y - itemPosition.Y
		if heightDiff < 0.4 then
			return
		elseif heightDiff > 0.75 then
			if not _checker.HasBlock(player, "Crouching") then return end

			local message = "Dropped".. item.Name
			if item.OwnerUsername == player.Name then message = "Dropped".. item.Name.. "Self" end

			_binder.tellSomething("ThinkPreset", player, message, 1.2, 1.2, "JustThoughts", nil, 8, "Vanish")

			local animName = item.Name.. "CrouchedPickUp"
			if item.Name == "Flashlight" then
				if require(item.FlashlightData).Enabled then animName = "FlashlightCrouchedTurnOffPickUp" end
			elseif item.Name == "WalkieTalkie" then
				if require(item.RadioData).Enabled then animName = "WalkieTalkieCrouchedTurnOffPickUp" end
			end

			local anim = _animation.new(_animlist.GetAnimation(animName), player.Character.Humanoid.Animator, {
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
				priority = Enum.AnimationPriority.Action4,
				speed = speeds[animName] or 1
			})
			_binder.tellSomethingBindable("PickingUp".. item.Name, player, item, anim)

			playerPickUpAnims[player] = {anim, item}
			anim:Play(0.4)

			_checker.AddBlock(player, "PickingUpItem", 3, "INVENTORY", true)
			_walk.ChangeAdditionalSpeed(player, "PickingUpItem", -50)
		else
			if _checker.HasBlock(player, "Crouching") then return end
			if item.Name == "VelesPrecisionRifle" then return end

			local animName = item.Name.. "PickUp"
			if item.Name == "Flashlight" then
				if require(item.FlashlightData).Enabled then animName = "FlashlightTurnOffPickUp" end
			elseif item.Name == "WalkieTalkie" then
				if require(item.RadioData).Enabled then animName = "WalkieTalkieTurnOffPickUp" end
			end

			local anim = _animation.new(_animlist.GetAnimation(animName), player.Character.Humanoid.Animator, {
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
				priority = Enum.AnimationPriority.Action4
			})
			_binder.tellSomethingBindable("PickingUp".. item.Name, player, item, anim)

			playerPickUpAnims[player] = {anim, item}
			anim:Play(0.4)

			_checker.AddBlock(player, "PickingUpItem", 3, "INVENTORY", true)
			_walk.ChangeAdditionalSpeed(player, "PickingUpItem", -50)
		end
	else
		if not playerPickUpAnims[player] then return end

		local anim = playerPickUpAnims[player][1]
		local cancelTime = cancellableThreshold[item.Name]

		if anim.animTrack.TimePosition > cancelTime then return end

		anim:Stop(0.4, false)
		_checker.RemoveBlock(player, "PickingUpItem")

		local value = Instance.new("NumberValue")
		value.Value = -16

		ts:Create(value, TweenInfo.new(0.75), { Value = 0 }):Play()
		local connect
		connect = value:GetPropertyChangedSignal("Value"):Connect(function()
			_walk.ChangeAdditionalSpeed(player, "PickingUpItem", value.Value)
			if value.Value <= 0 then
				value:Destroy()
				connect:Disconnect()

				_walk.RemoveAdditionalSpeed(player, "PickingUpItem")
			end
		end)

		_binder.tellSomethingBindable("Broke".. item.Name.. "PickUp", player)
		playerPickUpAnims[player] = nil
	end
end)