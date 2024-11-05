-- [[ Services 'nd stuff
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sns = game:GetService("SoundService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local sg = game:GetService("StarterGui")
local cs = game:GetService("ContentProvider")

local deathCauses = require(rs.DeathCauses)
local typewriter = require(rs.TextGlitchEffect)

local coolTypewrite = require(script.CoolTypewriter)

local _static = require(rs.StaticModule)
-- ]]

-- [[ Player data
local pl = pls.LocalPlayer
local char = pl.Character

local hum = char:WaitForChild("Humanoid")
-- ]]

-- [[ Sounds
local sounds = rs.Sounds

local windBackground = sounds.Outside.WindSecondary
local backgroundSfx = sounds.Death.BackgroundDeathSound
local deathSfx = sounds.Death.DeathSound
-- ]]

-- [[ UI Management stuff
local Textures = {
	268592485,
	268592462,
	268592427,
	268590007,
}
local Frames = {}

local FramesToWait = 3
-- ]]

-- [[ Logic Handling
local goodJob = nil
local loadTask = nil

local skipping = false
-- ]]

local currentInputs = {}

local function UpdateCrewData()
	local deathGui = pl.PlayerGui.DeathGUI

	local list = deathGui.LoadingFrame.CrewData.List
	for _, c in pairs(list:GetChildren()) do
		if c:IsA("Frame") and c.Name ~= "StartingMessage" then c:Destroy() end
	end

	for _, v in pairs(pls:GetPlayers()) do
		local msg = list.StartingMessage:Clone()
	
		msg.Name = v.Name

		if v.Character == nil then
			msg.Placeholder.Text = "[DEAD]"
			msg.Placeholder.TextColor3 = Color3.fromRGB(115, 0, 0)
		elseif v.Character.Humanoid.Health > 0 then
			msg.Placeholder.Text = "[ALIVE]"
			msg.Placeholder.TextColor3 = Color3.fromRGB(38, 157, 42)
		else
			msg.Placeholder.Text = "[DEAD]"
			msg.Placeholder.TextColor3 = Color3.fromRGB(115, 0, 0)
		end
	
		if v.Name == pl.Name then
			msg.Text.Text = "YOU"
		else
			msg.Text.Text = v.DisplayName
		end
	
		msg.Visible = true
		msg.Parent = list
	end
end

local function PushCodeLine(codeList: Frame, placeholder: string, text: string)
	local message = codeList.StartingMessage:Clone()
	message.Parent = codeList
	message.Text.Text = ""
	message.Visible = true

	if string.sub(placeholder, 0, 3) == "nil" then
		task.spawn(function()
			message.Text.TextColor3 = Color3.fromRGB(155, 0, 0)
			message.Placeholder.Text = "> [nil]"
	
			task.wait(0.6)
	
			local msg = typewriter.new("> [RUN]", message.Placeholder, { TweenInfo = TweenInfo.new(0.7) })
			msg:GlitchText()
	
			task.wait(0.7)
	
			local msg = typewriter.new("> [".. string.sub(placeholder, 4, #placeholder).. "]", message.Placeholder, {
				TweenInfo = TweenInfo.new(0.4)
			})
			msg:GlitchText()
		end)
	else
		message.Placeholder.Text = "> [".. placeholder.. "]"
	end

	typewriter.new(text, message.Text, {
        TweenInfo = TweenInfo.new(2, Enum.EasingStyle.Linear), MaintainEndTextAfterGlitch = true
    }):GlitchText("Suffix")

	task.delay(16, function()
		message:Destroy()
	end)
end

local function DoScary(deathGui)
	deathGui.MainFrame.TheCondemned.Text = "you baffoon"
	deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(255, 0, 0)

	deathGui.MainFrame.TheCondemned.Visible = true
	deathGui.MainFrame.TheCondemned.Scary.BackgroundTransparency = 0

	for _, v in pairs(deathGui.LoadingFrame:GetDescendants()) do
		if v:IsA("UIStroke") then
			task.spawn(function()
				v.Transparency = 1
				v:GetPropertyChangedSignal("Transparency"):Connect(function()
					v.Transparency = 1
				end)
			end)
		elseif v:IsA("Frame") then
			v.BackgroundTransparency = 1
			v:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
				v.BackgroundTransparency = 1
			end)
		elseif v:IsA("TextLabel") then
			v.TextTransparency = 1
			v:GetPropertyChangedSignal("TextTransparency"):Connect(function()
				v.TextTransparency = 1
			end)
		elseif v:IsA("ViewportFrame") then
			v.ImageTransparency = 1
			v:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
				v.ImageTransparency = 1
			end)
		elseif v:IsA("TextButton") then
			v.TextTransparency = 1
			v:GetPropertyChangedSignal("TextTransparency"):Connect(function()
				v.TextTransparency = 1
			end)
		end
	end

	ts:Create(deathGui.MainFrame.TheCondemned, TweenInfo.new(3, Enum.EasingStyle.Linear), { TextTransparency = 1 }):Play()
	ts:Create(deathGui.MainFrame.TheCondemned.Scary, TweenInfo.new(3, Enum.EasingStyle.Linear), { BackgroundTransparency = 1 }):Play()

	task.wait(4)

	deathGui.MainFrame.TheCondemned.Visible = false
	deathGui.MainFrame.TheCondemned.TextTransparency = 0
	deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(222, 222, 222)

	ts:Create(deathGui.MainFrame, TweenInfo.new(4, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
	for _, v in pairs(deathGui.MainFrame:GetChildren()) do
		if v:IsA("ImageLabel") then
			ts:Create(v, TweenInfo.new(4, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { ImageTransparency = 1 }):Play()
		end
	end

	task.wait(4)

	deathGui.Enabled = false
	deathGui.MainFrame.TheCondemned.Visible = true

	rs.RemoteEvents.Death.PlayerLoadedIn:FireServer()

	deathGui.MainFrame.BackgroundTransparency = 0.001
	for _, v in pairs(deathGui.MainFrame:GetChildren()) do
		if v:IsA("ImageLabel") then
			v.ImageTransparency = 0.14
		end
	end

	deathGui.LoadingFrame:Destroy()
end

local THEGREATANIMATIONSTABLE = {} 
--! this sucks ass, rewrite later
local function Animation(deathGui: ScreenGui)
	deathGui.Enabled = true

	while deathGui.Enabled do
		local Last = nil
		for _, v in pairs(Frames) do
			if Last ~= nil then Last.Visible = false end
			v.Visible = true
			Last = v
			for _ = 1, FramesToWait do rns.RenderStepped:Wait() end
		end
		if Last ~= nil then
			Last.Visible = false
		end
	end

	local tableS = {
		["TrailStatic"] = 60, -- 60
		["GUIBlink"] = 20, -- 20
		["GUIJump"] = 15, -- 15
		["Blackout"] = 5, -- 5 :t 100
		-- No "ERROR", because 0
	}
	local sef = _static.new(0.7, 120, deathGui.LoadingFrame, tableS, { updateRate = 4 }) 
	sef:Play()

	sounds.Typing.Fan:Play()
	sounds.Typing.Fan.Looped = true

	deathGui.LoadingFrame.SKIP.TextTransparency = 1
	local skipButton = deathGui.LoadingFrame.SKIP

	local connect = nil
	connect = skipButton.MouseButton1Click:Connect(function()
		if skipping then
			task.cancel(loadTask)
			task.cancel(goodJob)

			skipping = false
			connect:Disconnect()

			sef:ModifyLifetime(0)

			sounds.Typing.Fan:Stop()
			sounds.Death.WAKEUP:Play()

			DoScary(deathGui)
		else
			skipping = true
			skipButton.Timer.Visible = true
	
			skipButton.Text = "> SURE? <"
			sounds.Inventory.ClickSound:Play()
	
			ts:Create(skipButton, TweenInfo.new(5, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(155, 0, 0) }):Play()
			ts:Create(skipButton.Timer, TweenInfo.new(5, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(155, 0, 0) }):Play()
	
			goodJob = task.spawn(function()
				task.wait(5)
				skipping = false
	
				skipButton.TextColor3 = Color3.fromRGB(70, 95, 222)
				skipButton.Text = "Good Choice!"
	
				skipButton.Timer.Visible = false
				skipButton.Timer.TextColor3 = Color3.fromRGB(70, 95, 222)

				skipButton.Timer.Text = "5.30"
	
				task.wait(1)
	
				skipButton.Text = "> SKIP <"
			end)
		end
	end)

	loadTask = task.spawn(function()
		local topLine = deathGui.LoadingFrame.TopLine
		topLine.BackgroundTransparency = 1
		topLine.Visible = true
		pl.PlayerGui.MouseGUI.Enabled = false
	
		ts:Create(topLine, TweenInfo.new(3), { BackgroundTransparency = 0 }):Play()
		ts:Create(deathGui.LoadingFrame["Motivation!!!"], TweenInfo.new(3), { TextTransparency = 0.2 }):Play()
	
		task.wait(4)
	
		local header = deathGui.LoadingFrame.Header
		header.TextTransparency = 1
		header.Visible = true
	
		ts:Create(header, TweenInfo.new(1.5), { TextTransparency = 0 }):Play()
	
		local icon = deathGui.LoadingFrame.TheIcon
		icon.BlackFrame.ImageTransparency = 1
		icon.WhiteFrame.ImageTransparency = 1
	
		icon.Visible = true
	
		ts:Create(icon.BlackFrame, TweenInfo.new(1.5), { ImageTransparency = 0.3 }):Play()
		ts:Create(icon.WhiteFrame, TweenInfo.new(1.5), { ImageTransparency = 0.2 }):Play()
	
		task.wait(3)
	
		deathGui.LoadingFrame.CodeList.Visible = true
		PushCodeLine(deathGui.LoadingFrame.CodeList, "1:57", "PUSHING BICS PACKAGE REQUEST.;")
	
		local systemData = deathGui.LoadingFrame.SystemData
		systemData.First.TextTransparency = 1
		systemData.Second.TextTransparency = 1
	
		systemData.Visible = true
	
		local worldsStart = tick()
		ts:Create(systemData.First, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		task.wait(1.2)
	
		ts:Create(systemData.Second, TweenInfo.new(2.6), { TextTransparency = 0 }):Play()
	
		local bicsUi = deathGui.LoadingFrame.DeviceData
		for _, v in pairs(bicsUi:GetChildren()) do
			if v:IsA("TextLabel") then
				v.TextTransparency = 1
			end
		end
	
		bicsUi.Visible = true
	
		ts:Create(deathGui.LoadingFrame.Divider, TweenInfo.new(2), { BackgroundTransparency = 0.2 }):Play()
		ts:Create(deathGui.LoadingFrame.Divider.UIStroke, TweenInfo.new(2), { Transparency = 0 }):Play()
	
		ts:Create(deathGui.LoadingFrame.DeviceData.First, TweenInfo.new(2), { TextTransparency = 0.2 }):Play()
	
		local base_key_data = {
			["INTERACT"] = "F",
			["ALT_INTERACT"] = "Q",
			["PDA"] = "Q",
			["RELOAD"] = "R",
			["SAFETY_KEY"] = "V",
			["INSPECT"] = "K",
			["UNJAM"] = "MouseMiddleButton",
			["PRIMARY_SLOT"] = "One",
			["SECONDARY_SLOT"] = "Two",
			["SPRINT"] = "LeftShift",
			["RADIO"] = "Y",
			["FLASHLIGHT"] = "T"
		} -- TODO: Just make a config table where you get all of that from instead of storing in a function, maybe

		local GetKey, SetKey = rs.RemoteEvents.Death.PassKeyData, rs.RemoteEvents.Death.ChangeKeyData
		for i, v in pairs(base_key_data) do
			local key = GetKey:InvokeServer(i)
			if key == nil then 
				SetKey:InvokeServer(i, v) 
				currentInputs[i] = v
			else currentInputs[i] = key end
		end

		ts:Create(deathGui.LoadingFrame.SKIP, TweenInfo.new(4.7, Enum.EasingStyle.Exponential), { TextTransparency = 0 }):Play()
		skipButton.Visible = true

		pl.PlayerGui.MouseGUI.Enabled = true

		PushCodeLine(deathGui.LoadingFrame.CodeList, "1:62", "BICS MANAGER LAUNCHED IN ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")
	
		ts:Create(bicsUi.Second1, TweenInfo.new(1.7), { TextTransparency = 0.2 }):Play()
		task.wait(1.7)
	
		ts:Create(bicsUi.Second2, TweenInfo.new(1.7), { TextTransparency = 0.2 }):Play()
		task.wait(1.7)
	
		ts:Create(bicsUi.Second3, TweenInfo.new(1.7), { TextTransparency = 0.2 }):Play()
		task.wait(1.7)
	
		ts:Create(bicsUi.Second4, TweenInfo.new(1.7), { TextTransparency = 0.2 }):Play()
		task.wait(1.7)
	
		ts:Create(bicsUi.Second5, TweenInfo.new(1.7), { TextTransparency = 0.2 }):Play()
		task.wait(3.2)
	
		ts:Create(bicsUi.Third, TweenInfo.new(2), { TextTransparency = 0.2 }):Play()
	
		math.randomseed(os.clock())
		PushCodeLine(deathGui.LoadingFrame.CodeList, "1:72", "BICS MANAGER COMPLETED DUTY IN ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")
		
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:18", "WIS SOUND SERVICE LOAD PACKAGES REQUEST PUSHED.;")
		local loadingSoundsStart = tick()
		cs:PreloadAsync({rs.Sounds})
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:26", "WIS SOUND SERVICE LOADED IN ".. string.sub(tostring(math.abs(loadingSoundsStart - tick())), 0, 6).. " s.;")
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:18", "WIS VISUALS SYSTEM LOAD PACKAGES REQUEST PUSHED.;")
		local loadingVisualsStart = tick()
		cs:PreloadAsync({rs.ItemInfo, rs.Effects, rs.InventoryFrames, workspace})
	
		for _, v in pairs(THEGREATANIMATIONSTABLE) do
			local loadAnim = Instance.new("Animation")
			loadAnim.AnimationId = v

			cs:PreloadAsync({loadAnim})
			loadAnim:Destroy()
		end

		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:26", "WIS VISUALS SYSTEM LOADED IN ".. string.sub(tostring(math.abs(loadingVisualsStart - tick())), 0, 6).. " s.;")
	
		cs:PreloadAsync({rs.SchizoItems})
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "nil2:98", "UNKNOWN WIS ERROR DETECTED AT ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:18", "WIS INTERACTION G-SYS LOAD PACKAGES REQUEST PUSHED.;")
		local loadingGuiStart = tick()
		cs:PreloadAsync({pl.PlayerGui})
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:26", "INTERACTION GUI SYSTEM LOADED IN ".. string.sub(tostring(math.abs(loadingGuiStart - tick())), 0, 6).. " s.;")
		PushCodeLine(deathGui.LoadingFrame.CodeList, "2:77", "INTERACTION SET-UP COMPLETE IN ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")

		skipButton.Visible = false
		connect:Disconnect()
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "3:21", "SHOWING UP CREW DATA OF THE [NP-S-01].;")
		UpdateCrewData()
	
		for _, v in pairs(deathGui.LoadingFrame.CrewData:GetDescendants()) do
			if not v:IsA("TextLabel") then continue end
	
			v.TextTransparency = 1
			ts:Create(v, TweenInfo.new(3), { TextTransparency = 0.2 }):Play()
		end
		deathGui.LoadingFrame.CrewData.Visible = true
	
		PushCodeLine(deathGui.LoadingFrame.CodeList, "3:33", "WELCOME TO THE NOVA PRIME. ENJOY YOUR WORK.;")
	
		task.wait(12)
	
		sef:ModifyLifetime(0)
		sef:ModifyIntensity(0)
		
		for _, v in pairs(deathGui.LoadingFrame:GetDescendants()) do
			if v:IsA("UIStroke") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(3), { Transparency = 1 }):Play()
	
					task.wait(10)
					v.Transparency = 0
				end)
			elseif v:IsA("Frame") and v.BackgroundTransparency ~= 1 then
				ts:Create(v, TweenInfo.new(3), { BackgroundTransparency = 1 }):Play()
			elseif v:IsA("TextLabel") then
				ts:Create(v, TweenInfo.new(3), { TextTransparency = 1 }):Play()
			elseif v:IsA("ViewportFrame") then
				ts:Create(v, TweenInfo.new(3), { ImageTransparency = 1 }):Play()
			end
		end
	
		task.wait(4)
	
		ts:Create(deathGui.MainFrame, TweenInfo.new(4, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
		for _, v in pairs(deathGui.MainFrame:GetChildren()) do
			if v:IsA("ImageLabel") then
				ts:Create(v, TweenInfo.new(4, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { ImageTransparency = 1 }):Play()
			end
		end
	
		task.wait(4)

		deathGui.Enabled = false
		rs.RemoteEvents.Death.PlayerLoadedIn:FireServer()
	
		--? deathGui.MainFrame.BackgroundTransparency = 0.001
		for _, v in pairs(deathGui.MainFrame:GetChildren()) do
			if v:IsA("ImageLabel") then
				v.ImageTransparency = 0.14
			end
		end
	
		deathGui.LoadingFrame:Destroy()

		sounds.Typing.Fan:Stop()
	end)
end

local function Typewrite(causeOfDeath: string, textLabel: TextLabel)
	local textPool = causeOfDeath
	if pl.Character:FindFirstChild("WretchStage") and causeOfDeath ~= "Wretched" and not require(pl.PlayerData).Rogue then textPool = "WretchedFalsely" end

	textLabel.Text = ""

	for i, v in deathCauses[textPool].ValueModifications do coolTypewrite.ModifyData(i, v) end

	coolTypewrite.Typewrite(coolTypewrite.GetMood(textPool), textPool) 
end

repeat 
    local disabled = pcall(function() 
        sg:SetCore("ResetButtonCallback", false)
    end)
    task.wait(1)
until disabled 

for _, v in pairs(Textures) do
	local ImageLabel = Instance.new("ImageLabel")
	ImageLabel.Image = "http://www.roblox.com/asset/?id="..v
	ImageLabel.BackgroundTransparency = 1
	ImageLabel.ImageTransparency = 0.14
	ImageLabel.Visible = true
	ImageLabel.ZIndex = 12
	ImageLabel.Size = UDim2.new(1, 0, 1, 0)
	ImageLabel.Parent = pl.PlayerGui.DeathGUI.MainFrame
	Frames[#Frames+1] = ImageLabel
end

task.spawn(function()
	Animation(pl.PlayerGui.DeathGUI)
end)

--! change inputblock to an unreliable event for better netcode speed talk
local inputBlocked = false
rs.RemoteEvents.Death["NoInput?"].Event:Connect(function()
	inputBlocked = not inputBlocked
end)

rs.RemoteEvents.Death.GiveMeKeyQuick.OnInvoke = function(action)
	if inputBlocked then return nil end
	return currentInputs[action]
end

local function DiedAnimation(deathGui)
	for _, v in pairs(pl.PlayerGui:GetChildren()) do
		if pl.PlayerGui.DeathGUI.MainFrame.CritFrame.Visible and v.Name == "PanicEffect" then continue end
		if v.Name == "DeathGUI" or not v:IsA("ScreenGui") then continue end
		v.Enabled = false
	end

local ignoreSoundGroups = {"In-gameGui", "DeathSFX"}
	for _, v in pairs(sns:GetChildren()) do
		if v:IsA("SoundGroup") and not ignoreSoundGroups[v.Name] then
			v.Volume = 0
		end
	end

	local deathCause = pl.Character.CauseOfDeath.Value

	local tableC = {
		["TrailStatic"] = 80,
		["GUIJump"] = 20,
		["Blackout"] = 1
	}
	_static.new(200, 30, deathGui.MainFrame, tableC, { updateRate = 5 }):Play()

	deathSfx:Play()
	backgroundSfx:Play()
	windBackground:Play()

	deathGui.Enabled = true
	deathGui.MainFrame.Visible = true

	while deathGui.Enabled do
		local Last = nil
		for _, v in pairs(Frames) do
			if Last ~= nil then Last.Visible = false end
			v.Visible = true
			Last = v
			for _ = 1, FramesToWait do rns.RenderStepped:Wait() end
		end
		if Last ~= nil then
			Last.Visible = false
		end
	end

	task.wait(2)

	local staticEffect = ts:Create(backgroundSfx.ReverbSoundEffect, TweenInfo.new(40), { DryLevel = 8 })
	staticEffect:Play()

	Typewrite(deathCause, deathGui.MainFrame.TheCondemned)
end

hum.Died:Once(function()
	DiedAnimation(pl.PlayerGui.DeathGUI)
end)

pl.CharacterAdded:Connect(function(char)
	backgroundSfx:Stop()
	windBackground:Stop()

	for _, v in sns:GetChildren() do
		if v:IsA("SoundGroup") and v.Name ~= "In-gameGUI" then
			v.Volume = 0.5
		end
	end
 sns.DeathSFX.Volume = 0

	table.clear(Frames)
	for _, v in pairs(Textures) do
		local ImageLabel = Instance.new("ImageLabel")
		ImageLabel.Image = "http://www.roblox.com/asset/?id="..v
		ImageLabel.BackgroundTransparency = 1
		ImageLabel.ImageTransparency = 0.14
		ImageLabel.Visible = true
		ImageLabel.Size = UDim2.new(1, 0, 1, 0)
		ImageLabel.Parent = pl.PlayerGui:WaitForChild("DeathGUI").MainFrame
		Frames[#Frames+1] = ImageLabel
	end

	char:WaitForChild("Humanoid").Died:Once(function()
		DiedAnimation(pl.PlayerGui.DeathGUI)
	end)
end)

rns.Heartbeat:Connect(function(deltaTime)
	if skipping then
		pl.PlayerGui.DeathGUI.LoadingFrame.SKIP.Timer.Text = 
		string.format("%.2f", tostring(math.clamp(tonumber(pl.PlayerGui.DeathGUI.LoadingFrame.SKIP.Timer.Text) - deltaTime, 0, 5)))
	end
end)