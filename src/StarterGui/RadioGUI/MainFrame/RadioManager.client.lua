local RNS = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")
local PL:Player? = game:GetService("Players").LocalPlayer

local playerGui = PL:WaitForChild("PlayerGui")

local Heartbeat = RNS.Heartbeat

local ScrollingFrame = script.Parent

local currentMessages = {MessageCount = 0}

local recordingLength = 0
local recordingDebounce = 0
local jumpjumplabel = 0

local recording = false
local fatalDeathError = false

local recordingDeathThreshold = math.random(2, 5)

local currentStress = 0
local maxStress = 20

ScrollingFrame.CanvasPosition = Vector2.new(0, ScrollingFrame.AbsoluteCanvasSize.Y)

local function DestroyMessage(MessageIdentifier)
	local message = ScrollingFrame.List:FindFirstChild(MessageIdentifier)

	if not message then warn("No radio message to delete found!") return end

	task.spawn(function()
		ts:Create(message, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
	end)

	for _, v in message:GetDescendants() do
		if v:IsA("TextLabel") then
			task.spawn(function()
				ts:Create(v, TweenInfo.new(1), { TextTransparency = 1}):Play()
			end)
		end
	end

	task.wait(0.9)

	message:Destroy()
end

ScrollingFrame.List.ChildAdded:Connect(function(child)
	if not child:IsA("Frame") then return end
		
	currentMessages["MessageCount"] += 1
	child.Name = currentMessages["MessageCount"]
	
	currentMessages[child.Name] = 25
	
	rs.Sounds.Radio.Message:Play()
end)

rs.RemoteEvents.Radio.PlayerSentMessageEvent.OnClientEvent:Connect(function(msg, player)
	if not recording or recordingLength < 0.8 then return end
	
	currentStress += 4
	if player == nil then
		rs.RemoteEvents.Radio.RadioMessageEvent:FireServer("All", msg)
	else
		rs.RemoteEvents.Radio.RadioMessageEvent:FireServer(player, msg)
	end
	
	recordingLength -= 0.8
end)

rs.RemoteEvents.Radio.RadioMessageEvent.OnClientEvent:Connect(function(sender, messageText)
	local message = nil
	if sender == "Madness" then
		message = playerGui.RadioGUI.MainFrame.List.MessageExample:Clone()
		message.Message.Text = '<< ERR [ME?]: '.. messageText

	elseif sender == PL then
		message = playerGui.RadioGUI.MainFrame.List.MessageExample:Clone()
		message.Message.Text = '<< ['.. sender.DisplayName.. ']: "'.. messageText.. '"'

	else
		message = playerGui.RadioGUI.MainFrame.List.MessageExample:Clone()
		message.Message.Text = '>> ['.. sender.DisplayName.. ']: "'.. messageText.. '"'
		
	end
	
	if message == nil then error("Uh-oh! No radio message responded!!!") end
	
	message.Parent = playerGui.RadioGUI.MainFrame.List
	message.Visible = true
end)

uis.InputBegan:Connect(function(input, chat)
	if chat and recording then
		if fatalDeathError then return end
		
		
	elseif not chat and input.KeyCode == Enum.KeyCode.Y and recordingDebounce <= 0 then
		if fatalDeathError then return end
		
		if recording then
			rs.Sounds.Radio.RecordingEnd:Play()
			
			task.spawn(function()
				ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0}):Play()
				
				task.wait(1)
				
				rs.Sounds.Radio.Recording:Stop()
				rs.Sounds.Radio.Recording.Volume = 0.05
			end)
			
			task.spawn(function()
				ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7}):Play()
				ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5}):Play()
				
				ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1}):Play()
			end)
			
			playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
			playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false
			
			jumpjumplabel = 0
			
			recording = false
			recordingDebounce = 2
		else
			rs.Sounds.Radio.RecordingStart:Play()
			rs.Sounds.Radio.Recording:Play()
			
			task.spawn(function()
				ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.2}):Play()
				ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0}):Play()
				
				ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 0}):Play()
			end)

			playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = false
			playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = true
			
			jumpjumplabel = 0
			
			recording = true
			recordingDebounce = 2
			recordingLength = 0
		end
	end
end)

RNS.RenderStepped:Connect(function(deltaTime)
	recordingDebounce = math.clamp(recordingDebounce - deltaTime, 0, 10)
	jumpjumplabel += deltaTime
	
	if recording then
		recordingLength += deltaTime
		currentStress += deltaTime / 3
		
		if currentStress >= maxStress then
			rs.Sounds.Radio.RecordingDeath:Play()
			
			task.spawn(function()
				ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0}):Play()

				task.wait(1)

				rs.Sounds.Radio.Recording:Stop()
				rs.Sounds.Radio.Recording.Volume = 0.05
			end)

			task.spawn(function()
				ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7}):Play()
				ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5}):Play()

				ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1}):Play()
			end)

			playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
			playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false

			jumpjumplabel = 0

			recording = false
			recordingDebounce = 20
			
			task.wait(1)
			
			recordingDeathThreshold -= 1
			if recordingDeathThreshold <= 0 then
				fatalDeathError = true
				
				playerGui.RadioGUI.RecordingLabel.Text = "System S38 is dead."
				playerGui.RadioGUI.RecordingLabel.TextColor3 = Color3.fromRGB(140, 0, 0)
				playerGui.RadioGUI.RecordingLabel.TextTransparency = 0
			end
		end
	else
		currentStress = math.clamp(currentStress - deltaTime, 0, 20)
	end
	
	if jumpjumplabel > 0.7 then
		jumpjumplabel = 0
		
		playerGui.RadioGUI.RecordingLabel.Visible = not playerGui.RadioGUI.RecordingLabel.Visible
	end
end)

while true do
	if currentMessages["MessageCount"]  > 9 then
		ScrollingFrame.ScrollingEnabled = true
		ScrollingFrame.ScrollBarImageTransparency = 0.4
	else
		ScrollingFrame.ScrollingEnabled = false
		ScrollingFrame.ScrollBarImageTransparency = 1
	end
	
	for msg in currentMessages do
		if msg ~= "MessageCount" then
			local deltaTime = Heartbeat:Wait()
			
			currentMessages[msg] -= deltaTime

			if currentMessages[msg] <= 0 then
				DestroyMessage(msg)

				currentMessages["MessageCount"] -= 1
				currentMessages[msg] = nil
			end

			if currentMessages["MessageCount"] > 24 then
				DestroyMessage(25)

				currentMessages["MessageCount"] -= 1
				currentMessages[msg] = nil
			end
		end
	end

	task.wait()
end