local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local player = game:GetService("Players").LocalPlayer
local char = player.Character

local currentAnimTrack = nil
local currentAnimation = nil

local gui = player.PlayerGui

local bloodStuff: ScreenGui = gui.PanicEffect
local bloodScreen: ImageLabel = bloodStuff.Blood

local bleedingColorCorrect: ColorCorrectionEffect = game:GetService("Lighting").BleedingColorCorrection

local accumulatedTime = 0
local Heartbeat = false

local responseEvent = rs.RemoteEvents.Injuries.AnimationUpdateEvent
local events = {
	["Stopped"] = function()
		currentAnimTrack.Stopped:Once(function()
			responseEvent:FireServer("Stopped")

			currentAnimation:Destroy()
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil
		end)
	end,
	["Ended"] = function()
		currentAnimTrack.Ended:Once(function()
			responseEvent:FireServer("Ended")

			currentAnimation:Destroy()
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil
		end)
	end,
	["Keyframe"] = function(info: {})
		currentAnimTrack.KeyframeReached:Once(function(keyframeName)
			if keyframeName ~= info.targetKeyframe then return end

			responseEvent:FireServer("Keyframe", keyframeName)

			if info.pauseOnTrigger then
				currentAnimTrack:AdjustSpeed(0)
			end
		end)
	end,
	["None"] = function()
		currentAnimTrack.Stopped:Once(function()
			currentAnimation:Destroy()
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil
		end)
	end
}

local responseActions = {
	["Play"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:Stop(info.transitionTime)
			currentAnimTrack:Destroy()
		end

		local animation = Instance.new("Animation", workspace)		
		animation.AnimationId = info.animationId

		local anim = player.Character.Humanoid.Animator:LoadAnimation(animation)
		anim.Priority = Enum.AnimationPriority.Action3

		anim:Play(info.transitionTime)
		
		currentAnimation = animation
		currentAnimTrack = anim

		events[info.trigger](info)
	end,
	["SubscribeOnEvent"] = function(info: {})
		if currentAnimTrack ~= nil then
			events[info.trigger](info)
		end
	end,
	["Pause"] = function()
		if currentAnimTrack ~= nil then
			currentAnimTrack:AdjustSpeed(0)
		end
	end,
	["Resume"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:AdjustSpeed(info.speed)
		end
	end,
	["Stop"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:Stop(info.transitionTime)
			currentAnimTrack:Destroy()
		end

		currentAnimation:Destroy()
		currentAnimation = nil
	end
}

responseEvent.OnClientEvent:Connect(function(action: string, info: {})
	responseActions[action](info)
end)

local function UpdateBleedingVisual(damage: {})
	local bloodScreen: ImageLabel = bloodStuff.Blood

	local changeFormula = (damage.BleedingButInternal + damage.Bleeding) / 22
	local timeFormula = changeFormula * bloodScreen.ImageTransparency

	ts:Create(bloodScreen, TweenInfo.new(timeFormula), { ImageTransparency = (1 - changeFormula) }):Play()

	local sound: Sound = rs.Sounds.Injuries.Heartbeat
	if (damage.BleedingButInternal + damage.Bleeding) > 25 then
		if not sound.Playing then
			sound:Play()
		end
	else
		sound:Stop()
	end
end

rs.RemoteEvents.Injuries.InjuryCreated.OnClientEvent:Connect(function(type, damage: {})
	if type == "Internal" then
		local dropsScreen: ImageLabel = bloodStuff.BloodDroplets

		ts:Create(bloodScreen, TweenInfo.new(0.24, Enum.EasingStyle.Exponential), { ImageTransparency = bloodScreen.ImageTransparency - 0.13 }):Play()

		for _, v in char.Humanoid.Animator:GetPlayingAnimationTracks() do
			if v.Animation.AnimationId == "rbxassetid://17053368055" then
				local animTrack: AnimationTrack = v
				animTrack.KeyframeReached:Once(function(keyframeName)
					if keyframeName ~= "FirstCough" then return end

					local panicEffectVert = bloodStuff.PanicEffectVerticalBlood
					local panicEffectHorz = bloodStuff.PanicEffectHorizontalBlood

					task.wait(0.43)
					
					ts:Create(panicEffectVert, TweenInfo.new(0.98), { ImageTransparency = 0.34 }):Play()
					ts:Create(panicEffectHorz, TweenInfo.new(0.98), { ImageTransparency = 0.34 }):Play()
					ts:Create(dropsScreen, TweenInfo.new(0.34), { ImageTransparency = 0.34 }):Play()

					bleedingColorCorrect.Enabled = true
					ts:Create(bleedingColorCorrect, TweenInfo.new(0.25, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Brightness = -0.06 }):Play()

					task.wait(0.25)

					local changeTime = animTrack:GetTimeOfKeyframe("SecondCough") - animTrack:GetTimeOfKeyframe("FirstCough")
					ts:Create(dropsScreen, TweenInfo.new(changeTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
					ts:Create(bleedingColorCorrect, TweenInfo.new(changeTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Brightness = 0 }):Play()

					animTrack.KeyframeReached:Once(function(keyframeName)
						if keyframeName ~= "SecondCough" then return end

						task.wait(0.17)

						ts:Create(bleedingColorCorrect, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Brightness = -0.06 }):Play()
						ts:Create(dropsScreen, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { ImageTransparency = 0.17 }):Play()

						task.wait(0.24)

						changeTime = (animTrack:GetTimeOfKeyframe("DasEnde") - animTrack:GetTimeOfKeyframe("SecondCough")) * 2
						ts:Create(dropsScreen, TweenInfo.new(changeTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()

						ts:Create(bleedingColorCorrect, TweenInfo.new(changeTime, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), 
						{ Brightness = 0, TintColor = Color3.fromRGB(255, 255, 255), Saturation = 0 }):Play()

						ts:Create(panicEffectVert, TweenInfo.new(changeTime), { ImageTransparency = 1 }):Play()
						ts:Create(panicEffectHorz, TweenInfo.new(changeTime), { ImageTransparency = 1 }):Play()

						task.wait(changeTime + 0.1)

						bleedingColorCorrect.Enabled = false
						bleedingColorCorrect.Saturation = -0.7
						bleedingColorCorrect.TintColor = Color3.fromRGB(255, 160, 160)

						UpdateBleedingVisual(damage)
					end)
				end)
			end
		end
	elseif type == "Bleeding" then
		UpdateBleedingVisual(damage)
	end
end)

rns.Heartbeat:Connect(function(deltaTime)
	accumulatedTime += deltaTime
	if accumulatedTime >= 1.6 then
		if Heartbeat and bloodScreen.ImageTransparency ~= 1 then
			local changeFormula = bloodScreen.ImageTransparency - 0.12
			ts:Create(bloodScreen, TweenInfo.new(0.4), { ImageTransparency = changeFormula }):Play()
		else
			local changeFormula = bloodScreen.ImageTransparency + 0.12
			ts:Create(bloodScreen, TweenInfo.new(0.4), { ImageTransparency = changeFormula }):Play()
		end

		accumulatedTime -= 1.6
		Heartbeat = not Heartbeat
	end
end)