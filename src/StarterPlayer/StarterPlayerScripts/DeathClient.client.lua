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
-- ]]

-- [[ Player data
local pl = pls.LocalPlayer
local char = nil

repeat char = pl.Character task.wait()
until char ~= nil

local hum = char:WaitForChild("Humanoid")

local deathGui = pl.PlayerGui:WaitForChild("DeathGUI")
-- ]]

-- [[ Sounds
local sounds = rs.Sounds
local soundsTyping = sounds.Typing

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

local debounce1 = 0
local debounce2 = 0
-- ]]

local function UpdateCrewData()
	deathGui = pl.PlayerGui.DeathGUI

	local list = deathGui.LoadingFrame.CrewData.List
	for _, c in pairs(list:GetChildren()) do
		if c:IsA("Frame") and c.Name ~= "StartingMessage" then c:Destroy() end
	end

	for _, v in pairs(pls:GetPlayers()) do
		local msg = list.StartingMessage:Clone()
	
		msg.Name = v.Name
	
		if v.Character.Humanoid.Health > 0 then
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

local function Animation(deathGui: ScreenGui)
	UpdateCrewData()
	rs.RemoteEvents.Death.ClientBindables.PlayerLoading:Fire(true)

	deathGui.ModalStuff.Visible = true
	deathGui.Enabled = true

	local topLine = deathGui.LoadingFrame.TopLine
	topLine.BackgroundTransparency = 1
	topLine.Visible = true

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

	math.randomseed(os.clock())
	local bicsTime = math.random(1400, 3200) / 1000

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

	task.wait(bicsTime)
	PushCodeLine(deathGui.LoadingFrame.CodeList, "1:62", "BICS MANAGER LAUNCHED IN ".. tostring(bicsTime).. " s.;")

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

	PushCodeLine(deathGui.LoadingFrame.CodeList, "2:26", "WIS VISUALS SYSTEM LOADED IN ".. string.sub(tostring(math.abs(loadingVisualsStart - tick())), 0, 6).. " s.;")

	cs:PreloadAsync({rs.SchizoItems})

	PushCodeLine(deathGui.LoadingFrame.CodeList, "nil2:98", "UNKNOWN WIS ERROR DETECTED AT ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")

	PushCodeLine(deathGui.LoadingFrame.CodeList, "2:18", "WIS INTERACTION G-SYS LOAD PACKAGES REQUEST PUSHED.;")
	local loadingGuiStart = tick()
	cs:PreloadAsync({pl.PlayerGui})

	PushCodeLine(deathGui.LoadingFrame.CodeList, "2:26", "INTERACTION GUI SYSTEM LOADED IN ".. string.sub(tostring(math.abs(loadingGuiStart - tick())), 0, 6).. " s.;")
	PushCodeLine(deathGui.LoadingFrame.CodeList, "2:77", "INTERACTION SET-UP COMPLETE IN ".. string.sub(tostring(math.abs(worldsStart - tick())), 0, 6).. " s.;")

	PushCodeLine(deathGui.LoadingFrame.CodeList, "3:21", "SHOWING UP CREW DATA OF THE [NP-S-01].;")
	UpdateCrewData()

	for _, v in deathGui.LoadingFrame.CrewData:GetDescendants() do
		if not v:IsA("TextLabel") then continue end

		v.TextTransparency = 1
		ts:Create(v, TweenInfo.new(3), { TextTransparency = 0.2 }):Play()
	end
	deathGui.LoadingFrame.CrewData.Visible = true

	PushCodeLine(deathGui.LoadingFrame.CodeList, "3:33", "WELCOME TO THE NOVA PRIME. ENJOY YOUR WORK.;")

	task.wait(12)

	for _, v in deathGui.LoadingFrame:GetDescendants() do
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

	rs.RemoteEvents.Death.ClientBindables.PlayerLoading:Fire(false)

	deathGui.ModalStuff.Visible = false
	deathGui.Enabled = false

	deathGui.MainFrame.BackgroundTransparency = 0.001
	for _, v in pairs(deathGui.MainFrame:GetChildren()) do
		if v:IsA("ImageLabel") then
			v.ImageTransparency = 0.14
		end
	end

	deathGui.LoadingFrame:Destroy()
end

local function Typewrite(causeOfDeath: string, textLabel: TextLabel)
	local phrasesS = deathCauses[causeOfDeath]
	for i = 1, #phrasesS do
		local phraseS = phrasesS[i]
		for ii = 0, #phraseS do
			textLabel.Text = string.sub(phraseS, 1, ii).. "|"

			local rndnumber = math.random(1, 4)
			local sound = "Click".. rndnumber
			local sounditem = soundsTyping:FindFirstChild(sound)
	
			sns:PlayLocalSound(sounditem)

			task.wait(math.random(20, 30) / 100)
	
			if ii == #phraseS then
				textLabel.Text = string.sub(phraseS, 1, ii)
			end
			
			local waitTime = math.random(15, 25) / 100
			if textLabel.Text == "..." then
				waitTime = math.random(70, 120) / 100
			end
			task.wait(waitTime)
		end

		task.wait(math.random(70, 120) / 100)
	end

	task.wait(math.random(70, 80) / 100)

	rs.RemoteEvents.Death.DeathAnimationPlayed:FireServer()

	textLabel.Text = ""

	pl.PlayerGui.DeathGUI.Enabled = false
	pl.PlayerGui.DeathGUI.MainFrame.Visible = false
	pl.PlayerGui.DeathGUI.ModalStuff.Visible = false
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
	ImageLabel.Size = UDim2.new(1, 0, 1, 0)
	ImageLabel.Parent = deathGui.MainFrame
	Frames[#Frames+1] = ImageLabel
end

task.spawn(function()
	Animation(deathGui)
end)

hum.Died:Once(function()
	for _, v in pl.PlayerGui:GetChildren() do
		if v.Name == "DeathGUI" or not v:IsA("ScreenGui") then continue end
		v.Enabled = false
	end

	for _, v in sns:GetChildren() do
		if v:IsA("SoundGroup") and v.Name ~= "In-gameGUI" then
			v.Volume = 0
		end
	end

	deathSfx:Play()
	backgroundSfx:Play()
	windBackground:Play()

	local deathCause = pl.Character.CauseOfDeath.Value
	pl.Character = nil
	char.Parent = workspace

	deathGui.Enabled = true
	deathGui.MainFrame.Visible = true
	deathGui.ModalStuff.Visible = true

	task.wait(2)

	local staticEffect = ts:Create(backgroundSfx.ReverbSoundEffect, TweenInfo.new(24), { DryLevel = 12 })
	staticEffect:Play()

	Typewrite(deathCause, deathGui.MainFrame.TheCondemned)
end)

pl.CharacterAdded:Connect(function(char)
	backgroundSfx:Stop()
	windBackground:Stop()

	for _, v in sns:GetChildren() do
		if v:IsA("SoundGroup") and v.Name ~= "In-gameGUI" then
			v.Volume = 0.5
		end
	end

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
		for _, v in pl.PlayerGui:GetChildren() do
			if v.Name == "DeathGUI" or not v:IsA("ScreenGui") then continue end
			v.Enabled = false
		end
	
		deathSfx:Play()
		backgroundSfx:Play()
		windBackground:Play()
	
		pl.Character = nil
		char.Parent = workspace
	
		pl.PlayerGui.DeathGUI.Enabled = true
		pl.PlayerGui.DeathGUI.ModalStuff.Visible = true
	
		task.wait(2)
	
		local staticEffect = ts:Create(backgroundSfx.ReverbSoundEffect, TweenInfo.new(24), { DryLevel = 12 })
		staticEffect:Play()
	
		Typewrite(char.CauseOfDeath.Value, pl.PlayerGui.DeathGUI.MainFrame.TheCondemned)
	end)
end)

rns.Heartbeat:Connect(function(deltaTime)
	if debounce1 > 0 then
		debounce1 -= deltaTime
	elseif debounce1 <= 0 then
		deathGui.StaticLine1.Position = UDim2.new(0, 0, -0.030, 0)
	
		ts:Create(deathGui.StaticLine1, TweenInfo.new(12, Enum.EasingStyle.Linear), { Position = UDim2.new(0, 0, 1.03, 0)}):Play()

		math.randomseed(tick())
		debounce1 = math.random(14, 28)
	end

	if debounce2 > 0 then
		debounce2 -= deltaTime
	elseif debounce2 <= 0 then
		deathGui.StaticLine2.Position = UDim2.new(0, 0, -0.030, 0)
	
		ts:Create(deathGui.StaticLine2, TweenInfo.new(12, Enum.EasingStyle.Linear), { Position = UDim2.new(0, 0, 1.03, 0)}):Play()

		math.randomseed(tick() + 1)
		debounce2 = math.random(14, 28)
	end
end)

while true do
	local Last = nil
	for _, v in pairs(Frames) do
		if Last ~= nil then
			Last.Visible = false
		end
		v.Visible = true
		deathGui.StaticLine1.Image = v.Image
		deathGui.StaticLine2.Image = v.Image
		Last = v
		for _ = 1, FramesToWait do rns.RenderStepped:Wait() end
	end
	if Last ~= nil then
		Last.Visible = false
	end
end