local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local _animate = require(rs.AnimatingModule)

local _static = require(rs.StaticModule)
local _sef = nil

local player = game:GetService("Players").LocalPlayer
local char = player.Character
local humanoid = char:WaitForChild("Humanoid")

local _camera = require(script.Parent:WaitForChild("MovementClient").CameraManager)
local ctask = nil

local currentAnimTrack = nil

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

local storedAnimProtos = {}

local responseEvent = rs.RemoteEvents.Injuries.AnimationUpdateEvent
responseEvent.OnClientEvent:Connect(function(task: string, action: string, info: {})
	if storedAnimProtos[task] == nil and action ~= "new" then return end

	if action == "new" then storedAnimProtos[task] = _animate.new(info.animationId, info.animator, info)
    elseif action == "Play" then storedAnimProtos[task]:Play(info.transitionTime)
	if currentAnimTrack ~= nil then currentAnimTrack:Stop(info.transitionTime) currentAnimTrack:Destroy() end
    elseif action == "Stop" then storedAnimProtos[task]:Stop(info.transitionTime)
    elseif action == "SubscribeOnEvent" then storedAnimProtos[task]:SubscribeOnEvent(info.event, info.targetKeyframe, info.pauseOnTrigger)
    elseif action == "UpdateClientCallback" then storedAnimProtos[task]:UpdateClientCallback(info.callbackEvent)
    elseif action == "Pause" then storedAnimProtos[task]:Pause() 
    elseif action == "Resume" then storedAnimProtos[task]:Resume(info.speed)
    elseif action == "EditLoop" then storedAnimProtos[task]:EditLoop(info.looped)
    elseif action == "EditCallbackLoop" then storedAnimProtos[task]:EditCallbackLoop(info.looped) end
end)

local function UpdateBleedingVisual(damage: {})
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
	[10] = "IS SHE WITH US?"
}

local placeholders = {
	[1] = "ASK?",
	[2] = "WHY?",
	[3] = "WHO?",
	[4] = "SHE?",
	[5] = "WILL",
	[6] = "YOU?"
}

local specDebounce = false

local function GenerateErrorEffect(dmg)
	if humanoid:GetState() == Enum.HumanoidStateType.Ragdoll then return end
	if debounce > 0 then return end

	if dmg >= 85 and not specDebounce then
		specDebounce = true
		debounce = 40

		_animate.new("rbxassetid://18286404965", char.Humanoid.Animator, { speed = 1, priority = Enum.AnimationPriority.Action4 }):Play(0.2)
		rs.RemoteEvents.Safety.ModsCensorThisGuy:FireServer(nil, "WoolfieWithNoCaffeine")

		for _, vv: SoundGroup in pairs(SoundService:GetChildren()) do
			vv.Volume = vv.Volume - vv.Volume / 2.4

			local sfx = Instance.new("EqualizerSoundEffect", vv)
			sfx.HighGain, sfx.MidGain, sfx.LowGain = -20, -12, 0
		end 

		deathSfx:Play()
		sounds.Death.ErrorSFX:Play()

		deathGui.Enabled = true

		local codeList = deathGui.MainFrame.CodeList

		ts:Create(deathGui.MainFrame.TheCondemned.CoolGradient, TweenInfo.new(3.5, Enum.EasingStyle.Linear), { BackgroundTransparency = 0.2 }):Play()

		local i = 0
		repeat
			i += 1

			PushCodeLine(codeList, placeholders[math.random(1, #placeholders)], "WHO ARE YOU?")
			deathGui.MainFrame.TheCondemned.Text = antimotivationMessages[i]
			
			task.wait(0.25)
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

		deathGui.MainFrame.TheCondemned.Text = "YOU WILL LIVE"
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = "IN ETERNAL FEAR"
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = "OF YOUR VERY OWN ACTIONS"
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = "AND THE GUILT"
		task.wait(0.25)
		deathGui.MainFrame.TheCondemned.Text = "WILL NEVER LEAVE"
		for _, v in codeList:GetChildren() do if v.Name ~= "MSG" then continue end v:Destroy() end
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

		for _, vv: SoundGroup in SoundService:GetChildren() do
			vv.Volume = vv.Volume * 2.4

			vv:FindFirstChildOfClass("EqualizerSoundEffect"):Destroy()
		end 
	else
		debounce = 12

		local messages = {}

		local count = math.random(1, 3)
		for _ = 1, count do
			local msg = jumpskarGui.MessageExample:Clone()
			msg.Name = tostring(dmg)
			msg.Parent = jumpskarGui

			msg.Rotation = math.random(-24, 24)
			local pos = UDim2.fromScale(math.random(200, 800) / 1000, math.random(200, 800) / 1000)
			msg.Position = pos

			msg.Message.Text = anotherAntimotivationMsgs[math.random(1, #anotherAntimotivationMsgs)]

			Frames[msg.Static] = { 268592485, 0.12 }
			msg.Visible = true

			messages[msg] = msg.Position
		end
		
		jumpskarGui.Static2.Visible = true
		ts:Create(jumpskarGui.Static2, TweenInfo.new(1, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(0, 0) }):Play()

		sounds.Death.StaticAndGlitching:Play()
		
		local R00, R11, R22 = 0.12, 0.12, 0.06

		errorColorCorrect.Enabled = true
		if currentCamera.CameraType ~= Enum.CameraType.Scriptable then
			currentCamera.CameraType = Enum.CameraType.Scriptable
			local i = 0
			repeat 
				i += 1 
				
				for ii, _ in pairs(messages) do
					ii.Message.Text = anotherAntimotivationMsgs[math.random(1, 10)]
		
					ii.Position = UDim2.fromScale(ii.Position.X.Scale - math.random(-50, 50) / 1000, ii.Position.Y.Scale - math.random(-50, 50) / 1000) 
					ii.Rotation = math.random(-24, 24)
				end
				
				jumpskarGui.Static1.Visible = not jumpskarGui.Static1.Visible
	
				currentCamera.CFrame = currentCamera.CFrame * CFrame.new(math.random(100, 250) / 1000, math.random(100, 250) / 1000, math.random(100, 250) / 1000, R00, 0, 0, 0, R11, 0, 0, 0, R22)
				R00 -= 0.04
				R11 -= 0.04
				R22 += 0.08
	
				task.wait(0.125)
			until i == 3
			currentCamera.CameraType = Enum.CameraType.Custom
		end

		task.wait(0.125)

		for i, v in pairs(messages) do
			i.Position = v
		end

		task.wait(0.125)
		errorColorCorrect.Enabled = false

		sounds.Death.StaticAndGlitching:Stop()
		for i, _ in pairs(messages) do
			i:Destroy()
		end
		jumpskarGui.Static1.Visible = false
		jumpskarGui.Static2.Visible = false

		jumpskarGui.Static2.Position = UDim2.fromScale(0, -0.5)

		if _sef ~= nil then _sef:ModifyLifetime(0) end
		local tableC = {
			["TrailStatic"] = 80, -- 80
			["GUIJump"] = 15, -- 15
			["Blackout"] = 5, -- 5 :t 100
		}
		_sef = _static.new(75, 30, jumpskarGui.StaticComesHere, tableC, { updateRate = 5 })
		_sef:Play()

		task.spawn(function()
			if jumpskarGui.StaticComesHere:FindFirstChild("SillyStatic") then
				jumpskarGui.StaticComesHere.SillyStatic:Destroy() end

			local static = Instance.new("ImageLabel")
			static.BackgroundTransparency = 1
			static.ImageTransparency = 0.78
			static.ZIndex = 1
			static.Visible = true
			static.Size = UDim2.new(1.24, 0, 1.24, 0)
			static.Position = UDim2.fromScale(-0.12, -0.12)
			static.Parent = jumpskarGui.StaticComesHere

			static.Name = "SillyStatic"

			local accumulated = 0
            while accumulated < 30 do
                for _, v in pairs(Textures) do
                    static.Image = "http://www.roblox.com/asset/?id=".. v
                    accumulated += rns.Heartbeat:Wait()
                end
            end

			static:Destroy()
		end)
	end
end

rs.RemoteEvents.Injuries.InjuryCreated.OnClientEvent:Connect(function(type, damage: {})
	if humanoid.Health <= 0 then return end
	if humanoid.Health <= 60 then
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

		adrenalineRushEffect.Brightness, adrenalineRushEffect.Contrast, adrenalineRushEffect.Saturation = -0.08, -0.040, -0.05
		adrenalineRushEffect.TintColor = Color3.fromRGB(210, 230, 255)

		ts:Create(adrenalineRushEffect, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { Brightness = -0.16, Contrast = -0.08, Saturation = -0.1 }):Play()

		ctask = _camera.new(12, 3600, TweenInfo.new(0.8, Enum.EasingStyle.Exponential))
		ctask:Play()

	elseif not state then
		connection = task.spawn(function()
			ts:Create(adrenalineRushEffect, TweenInfo.new(4, Enum.EasingStyle.Exponential), { 
				Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
		end)

		if ctask ~= nil then ctask:Stop() end
	end

	adrenalineRush = state
end)

rs.RemoteEvents.Injuries.HelloSirCritPlease.OnClientEvent:Connect(function()
	local depthGUI = gui.DeathGUI
	local critGUI = depthGUI.MainFrame.CritFrame

	depthGUI.MainFrame.TheCondemned.Text = ""

	char.Humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	char.Humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)

	depthGUI.Enabled = true
	critGUI.Visible = true

	gui.PanicEffect.PanicEffectHorizontalShoot.ImageTransparency = 0
	gui.PanicEffect.PanicEffectVerticalShoot.ImageTransparency = 0

	rs.Sounds.Death.DeathSound:Play()
	rs.Sounds.Death.BackgroundDeathSound:Play()

	rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Play()

	for _, vv: SoundGroup in SoundService:GetChildren() do
		vv.Volume = vv.Volume - vv.Volume / 2.4

		local sfx = Instance.new("EqualizerSoundEffect", vv)
		sfx.HighGain, sfx.MidGain, sfx.LowGain = -20, -12, 0
	end

	local accumulated = 0
	local connectionH = nil
	connectionH = rns.Heartbeat:Connect(function(deltaTime)
		critGUI.LeDeathFrame.BackgroundColor3 = Color3.fromRGB(60, 80, 190):Lerp(Color3.new(80, 0, 0), -0.05 * (char.Humanoid.Health - 20))

		accumulated += deltaTime
		if accumulated > 1.2 then
			accumulated = 0

			rs.Sounds.Injuries.Heartbeat:Play()
			task.delay(0.4, function() rs.Sounds.Injuries.Heartbeat:Stop() end)

			local Clone = critGUI.heart:Clone()
			Clone.Parent = critGUI
			
			local Tween = ts:Create(Clone, TweenInfo.new(0.8, Enum.EasingStyle.Quint), {
				ImageTransparency = 1,
				Size = UDim2.new(critGUI.heart.Size.X.Scale * 1.5, 0, critGUI.heart.Size.Y.Scale * 1.5, 0)
			})
			Tween:Play()
			Tween.Completed:Once(function() Clone:Destroy() end)
		end
	end)
	
	humanoid.Died:Once(function()
		connectionH:Disconnect()

		ts:Create(rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN, TweenInfo.new(2.4), { Volume = 0 }):Play()
		task.delay(2.4, function() rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Stop() rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN.Volume = 0.5 end)

		ts:Create(critGUI.eh, TweenInfo.new(4), { TextTransparency = 1 }):Play()
		ts:Create(critGUI.welp, TweenInfo.new(4), { TextTransparency = 1 }):Play()

		task.delay(2, function()
			ts:Create(critGUI.LeDeathFrame, TweenInfo.new(6), { BackgroundTransparency = 1, BackgroundColor3 = Color3.fromRGB(80, 0, 0) }):Play()
			for _, v in critGUI:GetChildren() do
				if v:IsA("ImageLabel") then
					ts:Create(v, TweenInfo.new(3), { ImageTransparency = 1 }):Play()
				end
			end
		end)

		task.delay(4, function() gui.PanicEffect.Enabled = false end)
		for _, v in gui.PanicEffect:GetChildren() do
			if v:IsA("ImageLabel") then
				ts:Create(v, TweenInfo.new(4), { ImageTransparency = 1 }):Play()
			end
		end

		for _, vv: SoundGroup in SoundService:GetChildren() do
			vv.Volume = vv.Volume * 2.4

			vv:FindFirstChildOfClass("EqualizerSoundEffect"):Destroy()
		end 
	end)
end)

local connec = nil
connec = rns.Heartbeat:Connect(function(deltaTime)
	humanoid.Died:Once(function() connec:Disconnect() end)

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