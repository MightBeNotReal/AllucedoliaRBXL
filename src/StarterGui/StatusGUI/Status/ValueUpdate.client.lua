local pl = game:GetService("Players")
local sns = game:GetService("SoundService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local textGlitcher = require(rs:WaitForChild("TextGlitchEffect"))
local CSNS = require(rs:WaitForChild("CSNSModule"))

local originSounds = rs.Sounds

local warningSounds = originSounds.Warnings
local sounds = originSounds.Typing
local fanSound = sounds:WaitForChild("Fan")

local GUI = script.Parent

local ProgressBar = GUI.Bar.Progress
local PlaceholderValue = GUI.Placeholder.Value

local warnMsg = GUI.Bar.WarnMsg
local DeadMsg = GUI.Bar.DeadMsg

local defaultSize = ProgressBar.Size.X.Scale

local prefix = ">STATE: "

local player = pl.LocalPlayer
local character = player.Character
local hum = character:WaitForChild("Humanoid")

local lastRecordedHp = 0

local currentAnimation = nil
local animationTask = nil

local lowHpColor = Color3.fromRGB(140, 0, 0)
local normalHpColor = Color3.fromRGB(70, 95, 222)

local failsToUpdate = 0
local deathThreshold = math.random(12, 24)

local fatalErrorState = false

local state = false
local waitTime = 0
local bounceWaitTime = 0

local function ScaleToOffset(Scale)
	local ViewPortSize = workspace.Camera.ViewportSize
	return ({ViewPortSize.X * Scale[1], ViewPortSize.Y * Scale[2]})
end

local function GetScaleBasedOnHealth(health)
	local unit = defaultSize / 100
	local size = unit * health
	
	return UDim2.new(size, 0, ProgressBar.Size.Y.Scale, 0)
end

local function UpdateGraphics(health)
	if animationTask ~= nil then
		task.cancel(animationTask)
	end

	animationTask = task.spawn(function()
		local Index = 1
		local l = false
	
		ProgressBar.BackgroundColor3 = normalHpColor:Lerp(lowHpColor, (hum.MaxHealth - health) / 100)
		ProgressBar:TweenSize(
			GetScaleBasedOnHealth(health), 
			Enum.EasingDirection.InOut,
			Enum.EasingStyle.Quint,
			health / 50,
			true
		)
	
		fanSound:Play()
	
		PlaceholderValue.Text = prefix
	
		local healthS = string.format("%.1f", health).. "%"
		for i = Index, #healthS do
			if currentAnimation ~= health then return end
	
			if l then
				PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index).. "|"
			else
				PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index)
			end
	
			task.wait(math.random(40, 80) / 100)
	
			PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index).. "|"
	
			local rndnumber = math.random(1, 4)
			local sound = "Click".. rndnumber
			local sounditem = sounds:FindFirstChild(sound)
	
			sns:PlayLocalSound(sounditem)
	
			l = true
			Index = i
	
			if Index == #healthS then
				PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index)
				currentAnimation = nil
				l = false
	
				for i = 1, 50, 1 do
					fanSound.Volume -= 0.01
					task.wait(0.01)
				end
	
				fanSound:Stop()
				fanSound.Volume = 0.5
			end
		end
	
		while task.wait(0.3) do
			if Index == #healthS or currentAnimation ~= health then 
				return
			end
	
			if l then
				PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index)
				l = false
			else
				PlaceholderValue.Text = prefix.. string.sub(healthS, 1, Index).. "|"
				l = true
			end
		end
	end)
end

hum.Died:Connect(function()
	warningSounds.WarningLow:Stop()
	warningSounds.WarningFatal:Stop()
	
	ts:Create(fanSound, TweenInfo.new(0.5), { Volume = 0 }):Play()
	
	task.delay(0.5, function()
		fanSound:Stop()
		fanSound.Volume = 0.5
	end)

	currentAnimation = -100
end)

hum.HealthChanged:Connect(function(health)
	if fatalErrorState then
		warnMsg.Text = ""
		state = false
		bounceWaitTime = 0.2
		waitTime = originSounds.Warnings.WarningLow.TimeLength
		
		warningSounds.WarningLow:Play()
		warningSounds.WarningFatal:Stop()

		local rndnumber = math.random(1, 2)
		local sound = "Static".. rndnumber
		local sounditem = sounds:FindFirstChild(sound)

		sounditem:Play()
		
		local message = textGlitcher.new(prefix.. "ERR#S", PlaceholderValue, {
			TweenInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		})
		message:GlitchText()

		task.wait(math.random(80, 140) / 100)
		
		local rndnumber = math.random(1, 2)
		local sound = "Error".. rndnumber
		local sounditem = sounds:FindFirstChild(sound)
		
		sounditem:Play()
		
		local message = textGlitcher.new(prefix.. "FTL#s8", PlaceholderValue, {
			TweenInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		})
		message:GlitchText()
		
		return
	end
	
	local CSNSMsg = CSNS.FetchMessage("YOU WERE TOO LATE", "healthPlaceholder", player, {
		IsWarning = false, MessageColor = Color3.fromRGB(0, 0, 0)
	})
	if health <= 35 and health > 10 then
		local first = warnMsg.Text ~= "!"
		
		warnMsg.Text = "!"
		state = true
		bounceWaitTime = 0.2
		waitTime = originSounds.Warnings.WarningLow.TimeLength
		
		if not warningSounds.WarningLow.Playing then
			warningSounds.WarningLow:Play()
		end
		warningSounds.WarningFatal:Stop()
		
		if first then
			CSNSMsg = CSNS.FetchMessage("Target's current state - [CRITICAL].", "state!", player, {
				IsWarning = true, MessageColor = Color3.fromRGB(165, 0, 0)
			})
			CSNSMsg:PushMessage()
		end
		
	elseif health <= 10 and health > 0 then
		local first = warnMsg.Text ~= "!!"
		
		warnMsg.Text = "!!"
		state = true
		bounceWaitTime = 0.3
		waitTime = originSounds.Warnings.WarningFatal.TimeLength / 1.4
		
		if not warningSounds.WarningFatal.Playing then
			warningSounds.WarningFatal:Play()
		end
		warningSounds.WarningLow:Stop()
		
		if first then
			CSNSMsg = CSNS.FetchMessage("Target's current state - [SUPER-CRITICAL].", "state!!", player, {
				IsWarning = true, MessageColor = Color3.fromRGB(140, 0, 0)
			})
			CSNSMsg:PushMessage()
		end
		
	else
		warnMsg.Text = ""
		state = true
		bounceWaitTime = 0
		waitTime = 0
		
		warningSounds.WarningLow:Stop()
		warningSounds.WarningFatal:Stop()
	end
	
	if health ~= currentAnimation then
		if math.floor(health) == lastRecordedHp then return end
		
		lastRecordedHp = math.floor(health)
		currentAnimation = health
		
		fanSound:Play()
		
		local rndnumber = math.random(1, 2)
		local sound = "Error".. rndnumber
		local sounditem = sounds:FindFirstChild(sound)

		sounditem:Play()
		
		local message = textGlitcher.new(prefix.. "ERR#s8", PlaceholderValue, {
			TweenInfo = TweenInfo.new(1, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		})
		message:GlitchText()
		
		ProgressBar:TweenSize(
			UDim2.new(0, 0, ProgressBar.Size.Y.Scale, 0), 
			Enum.EasingDirection.InOut,
			Enum.EasingStyle.Quint,
			1,
			true
		)
		
		task.wait(math.random(60, 120) / 100)
		
		local message = textGlitcher.new(prefix.. "RPR#s8", PlaceholderValue, {
			TweenInfo = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		})
		message:GlitchText()
		
		failsToUpdate += 1
		
		task.wait(math.random(40, 80) / 100)
		
		if failsToUpdate >= deathThreshold then
			if health <= 0 then return end
			fatalErrorState = true
			
			rs.RemoteEvents.CSNS.CSNSSystemDeathEvent:FireServer("#s8")
			
			warnMsg.Text = ""
			state = false
			bounceWaitTime = 0.2
			waitTime = originSounds.Warnings.WarningLow.TimeLength

			warningSounds.WarningLow:Play()
			warningSounds.WarningFatal:Stop()
			
			local rndnumber = math.random(1, 2)
			local sound = "Error".. rndnumber
			local sounditem = sounds:FindFirstChild(sound)
			
			sounditem:Play()
			
			DeadMsg.Visible = true
			
			local message = textGlitcher.new(prefix.. "FTL#s8", PlaceholderValue, {
				TweenInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
				Reversed = false, SingleGlitch = false
			})
			message:GlitchText()
			
			for i = 1, 50, 1 do
				fanSound.Volume -= 0.01
				task.wait(0.01)
			end

			fanSound:Stop()
			fanSound.Volume = 0.5
			
			local CSNSMsg = CSNS.FetchMessage("System #s8 is not supported anymore. Please visit the closest NSRA MC for maintenance.", "#s8Death", player, {
				IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124)
			})
			CSNSMsg:PushMessage()
			
			return
		end
		
		UpdateGraphics(health)
		
		return
	end
	
	currentAnimation = health
	UpdateGraphics(health)
end)

while task.wait(waitTime - bounceWaitTime) do
	if fatalErrorState then
		DeadMsg.Visible = false
		
		task.wait(bounceWaitTime)
		
		DeadMsg.Visible = true
		
		continue
	end
	
	if state == false then
		warnMsg.Visible = false

		continue
	end
	
	warnMsg.Visible = false
	
	task.wait(bounceWaitTime)
	
	warnMsg.Visible = true
end