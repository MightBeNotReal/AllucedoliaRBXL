local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local player = game:GetService("Players").LocalPlayer
local char = player.Character
local humanoid = char:WaitForChild("Humanoid")

local currentAnimTrack = nil
local currentAnimation = nil

local gui = player.PlayerGui

local bloodStuff: ScreenGui = gui.PanicEffect
local bloodScreen: ImageLabel = bloodStuff.Blood

local bleedingColorCorrect = ls.BleedingColorCorrection
local errorColorCorrect = ls.ErrorColorCorrection
local adrenalineRushEffect = ls.PleaseIWantToLive

local adrenalineRush = false
local connection = nil

local sounds = rs.Sounds

local deathSfx = sounds.Death.DeathSound

local deathGui = gui.DeathGUI
local jumpskarGui = gui.JumpskarGUI

local debounce = 0

local Textures = {
	268592485,
	268592462,
	268592427,
	268590007,
}
local Frames = {}

local accumulatedTime = 0
local Heartbeat = false

local currentCamera = workspace.CurrentCamera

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

local function PushCodeLine(codeList: Frame, placeholder: string, text: string)
	local message = codeList.StartingMessage:Clone()
	message.Name = "MSG"
	message.Parent = codeList
	message.Text.Text = text
	message.Placeholder.Text = "> [".. placeholder.. "]"
	message.Visible = true

	task.delay(16, function()
		message:Destroy()
	end)
end

local antimotivationMessages = {
	[1] = "DO NOT",
	[2] = "SURRENDER",
	[3] = "SHE IS HERE",
	[4] = "YOU CAN'T",
	[5] = "FORGET IT",
	[6] = "LOOK INTO",
	[7] = "IT'S THREE",
	[8] = "GREEN EYES",
	[9] = "BE WARNED",
	[10] = "IT'S HERE",
	[11] = "BUT NOT THERE",
	[12] = "BE AWARE",
	[13] = "THE END IS NEAR",
	[14] = "OUTRUN IT"
}

local anotherAntimotivationMsgs = {
	[1] = "WHAT'S THE MATTER?",
	[2] = "WHO IS OUR GOD?",
	[3] = "AM I SERVING HER WELL?",
	[4] = "HOW COULD I FORGET?",
	[5] = "WHO IS THE PREY?",
	[6] = "WHERE IS THE SAFETY?",
	[7] = "WILL SOMEONE HELP ME?",
	[8] = "WHERE ARE THEY?",
	[9] = "WHO ARE THEY?",
	[10] = "SHE IS HERE."
}

local function GenerateErrorEffect(dmg)
	if debounce > 0 then return end

	if dmg >= 85 then
		debounce = 36

		deathSfx:Play()
		sounds.Death.ErrorSFX:Play()

		deathGui.Enabled = true

		local codeList = deathGui.MainFrame.CodeList

		ts:Create(deathGui.MainFrame.TheCondemned.CoolGradient, TweenInfo.new(3.5, Enum.EasingStyle.Linear), { BackgroundTransparency = 0.2 }):Play()

		local i = 0
		repeat PushCodeLine(codeList, "0:00", "WHO ARE YOU?") i += 1 deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[i] task.wait(0.25)
		until i == 9

		deathGui.MainFrame.TheCondemned.TextColor3 = Color3.new(175, 0, 0)

		deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[10]
		PushCodeLine(codeList, "TRUE", "STOP HIDING")
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[11]
		PushCodeLine(codeList, "TRUE", "SHE'S HERE")
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[12]
		PushCodeLine(codeList, "TRUE?", "SHE'LL GUIDE YOU")
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[13]
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[14]

		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = ""
		deathGui.MainFrame.TheCondemned.TextColor3 = Color3.new(222, 222, 222)

		sounds.Death.WAKEUP:Play()
		sounds.Death.ErrorSFX:Stop()

		if humanoid.Health > 0 then
			deathGui.Enabled = false
			deathGui.MainFrame.TheCondemned.CoolGradient.BackgroundTransparency = 1
		else
			ts:Create(deathGui.MainFrame.TheCondemned.CoolGradient, TweenInfo.new(2), { BackgroundTransparency = 1}):Play()
		end

		for _, v in codeList:GetChildren() do if v.Name ~= "MSG" then continue end v:Destroy() end
	elseif dmg >= 45 and dmg < 85 then
		debounce = 12

		local messages = {}

		local count = math.random(1, 3)
		for _ = 1, count do
			local msg = jumpskarGui.MessageExample:Clone()
			msg.Name = tostring(dmg)
			msg.Parent = jumpskarGui

			msg.Rotation = math.random(-12, 12)
			local pos = UDim2.fromScale(math.random(200, 800) / 1000, math.random(200, 800) / 1000)
			msg.Position = pos
	
			math.randomseed(tick())
			msg.Message.Text = anotherAntimotivationMsgs[math.random(1, 10)]

			Frames[msg.Static] = { 268592485, 0.12 }
			msg.Visible = true

			messages[msg] = msg.Position
		end
		
		jumpskarGui.Static2.Visible = true
		ts:Create(jumpskarGui.Static2, TweenInfo.new(1, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(0, 0) }):Play()

		sounds.Death.StaticAndGlitching:Play()
		
		local R00, R11, R22 = 0.12, 0.12, 0.06

		errorColorCorrect.Enabled = true
		currentCamera.CameraType = Enum.CameraType.Scriptable
		local i = 0
		repeat 
			i += 1 
			
			for i, v in pairs(messages) do
				math.randomseed(tick())
				i.Message.Text = anotherAntimotivationMsgs[math.random(1, 10)]
	
				i.Position = UDim2.fromScale(i.Position.X.Scale - math.random(-50, 50) / 1000, i.Position.Y.Scale - math.random(-50, 50) / 1000) 
			end
			
			jumpskarGui.Static1.Visible = not jumpskarGui.Static1.Visible
			errorColorCorrect.Enabled = not errorColorCorrect.Enabled

			currentCamera.CFrame = currentCamera.CFrame * CFrame.new(math.random(100, 250) / 1000, math.random(100, 250) / 1000, math.random(100, 250) / 1000, R00, 0, 0, 0, R11, 0, 0, 0, R22)
			R00 -= 0.04
			R11 -= 0.04
			R22 += 0.08

			task.wait(0.125)
		until i == 3
		currentCamera.CameraType = Enum.CameraType.Custom

		task.wait(0.125)

		for i, v in pairs(messages) do
			i.Position = v
		end

		task.wait(0.125)

		sounds.Death.StaticAndGlitching:Stop()
		for i, _ in pairs(messages) do
			i:Destroy()
		end
		jumpskarGui.Static1.Visible = false
		jumpskarGui.Static2.Visible = false

		jumpskarGui.Static2.Position = UDim2.fromScale(0, -0.5)
	end
end

rs.RemoteEvents.Injuries.InjuryCreated.OnClientEvent:Connect(function(type, damage: {})
	if humanoid.Health > 0 and humanoid.Health < 65 and humanoid.Health ~= humanoid.MaxHealth then
		GenerateErrorEffect(humanoid.MaxHealth - humanoid.Health)
	end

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

rs.RemoteEvents.Injuries.AdrenalineRush.OnClientEvent:Connect(function(state)
	if state and not adrenalineRush then
		if connection ~= nil then task.cancel(connection) end

		adrenalineRushEffect.Brightness, adrenalineRushEffect.Contrast, adrenalineRushEffect.Saturation = -0.075, -0.040, -0.05
		adrenalineRushEffect.TintColor = Color3.fromRGB(210, 230, 255)

		ts:Create(adrenalineRushEffect, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { Brightness = -0.155, Contrast = -0.075, Saturation = -0.1 }):Play()
	elseif not state then
		connection = task.spawn(function()
			ts:Create(adrenalineRushEffect, TweenInfo.new(4, Enum.EasingStyle.Exponential), { 
				Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
		end)
	end

	adrenalineRush = state
	script:SetAttribute("AdrenalineRush", state)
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

	if debounce > 0 then
		debounce -= deltaTime
	end

	for i, v in Frames do
		local value = v[2]
		if value > 0 then value -= deltaTime end
		Frames[i] = { v[1], value }

		if v[2] <= 0 then
			if table.find(Textures, v[1]) == 4 then
				Frames[i] = { Textures[1], 0.12 }
			else
				Frames[i] = { Textures[table.find(Textures, v[1]) + 1], 0.12 }
			end

			i.Image = "http://www.roblox.com/asset/?id=".. v[1]
		end
	end
end)