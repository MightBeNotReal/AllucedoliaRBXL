local RNS = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")
local PL:Player = game:GetService("Players").LocalPlayer

local _CSNS = require(rs.CSNSModule)

local animatingModule = require(rs.AnimatingModule)

local playerGui = PL:WaitForChild("PlayerGui")

local ScrollingFrame = script.Parent

local currentMessages = {}

local recordingLength = 0
local recordingDebounce = 0
local jumpjumplabel = 0

local recording = false
local fatalDeathError = false

local recordingDeathThreshold = math.random(3, 7)

local currentStress = 0
local maxStress = 32

local idleAnim = nil

ScrollingFrame.CanvasPosition = Vector2.new(0, ScrollingFrame.AbsoluteCanvasSize.Y)

local function GetMessageCount(): number
	local count = 0
	for _, v in PL.PlayerGui.RadioGUI.MainFrame.List:GetChildren() do
		if v.Name == "MessageExample" or v.Name == "UIListLayout" or v.Name == "Deleting" then continue end
		count += 1
	end

	return count
end

local function GetNonCSNSMsgCount(): number
	local count = 0
	for _, v in PL.PlayerGui.CSNSGUI.YappingFrame:GetChildren() do
		if v.Name == "MessageExample" or v.Name == "UIListLayout" or v.Name == "WoobleBobble" or v.Name == "Deleting" then continue end
		count += 1
	end

	return count
end

local function DestroyMessage(MessageIdentifier)
	local message = ScrollingFrame.List:FindFirstChild(MessageIdentifier)

	if not message then return end

	message.Name = "Deleting"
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

	task.wait(1)

	message:Destroy()
end

local function DestroyFirstMessage(number)
	local currentNumber = number
	if PL.PlayerGui.RadioGUI.MainFrame.List:FindFirstChild(currentNumber) then
		PL.PlayerGui.RadioGUI.MainFrame.List[number]:Destroy()
	else
		DestroyFirstMessage(number + 1)
	end
end

ScrollingFrame.List.ChildAdded:Connect(function(child)
	if not child:IsA("Frame") then return end

	child.Name = GetMessageCount()
	
	currentMessages[child.Name] = 40
	
	rs.Sounds.Radio.Message:Play()
end)

rs.RemoteEvents.Radio.PlayerSentMessageEvent.OnClientEvent:Connect(function(msg, player)
	if recording then
		currentStress += 4
		if player == nil then
			rs.RemoteEvents.Radio.RadioMessageEvent:FireServer("All", msg)
		else
			rs.RemoteEvents.Radio.RadioMessageEvent:FireServer(player, msg)
		end
		
		recordingLength -= 0.8
	else
		rs.RemoteEvents.Radio.RadioMessageEvent:FireServer("Nearest", msg)
	end
end)

rs.RemoteEvents.Radio.RadioMessageEvent.OnClientEvent:Connect(function(sender, messageText, nearestChat)
	if nearestChat then
		_CSNS.FetchNonCSNSMsg(messageText, "<font color='rgb(60,80,190)'>[".. sender.DisplayName.. "]:</font> ", PL):PushMessage(false)
	else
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
		
		message.Parent = playerGui.RadioGUI.MainFrame.List
		message.Visible = true
	end
end)

uis.InputBegan:Connect(function(input, chat)
	if PL.InHand:FindFirstChildOfClass("Model") then return end
	if recordingDebounce > 0 then return end
	if PL.Character.Humanoid.WalkSpeed <= 4 then return end
	if chat and recording then
		if fatalDeathError then return end
		
	elseif not chat and input.KeyCode == Enum.KeyCode.Y then
		if fatalDeathError then return end

		if recording then
			recordingDebounce = 3

			local filler = Instance.new("BoolValue", PL.Character)
			filler.Name = "RadioInhand"

			local responseEvent = Instance.new("BindableEvent", rs.RemoteEvents.Radio.ClientBindables)
			local anim = animatingModule.new("rbxassetid://18859698855", PL.Character:FindFirstChildOfClass("Humanoid").Animator, {
				speed = 1, eventCallback = animatingModule.AnimationEvents.Keyframe, targetKeyframe = "RadioPutBack", callbackEvent = responseEvent, looped = false })
			anim:Play(0.2)

			if idleAnim ~= nil then idleAnim:Stop(0.2) end

			rs.Sounds.Radio.RecordingEnd:Play()
			task.spawn(function()
				ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0 }):Play()
				
				task.wait(1)
				
				rs.Sounds.Radio.Recording:Stop()
				rs.Sounds.Radio.Recording.Volume = 0.05
			end)

			responseEvent.Event:Once(function()
				rs.RemoteEvents.Radio.UpdateAnimations:FireServer("PullBack")

				task.spawn(function()
					ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7}):Play()
					ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5}):Play()
					
					ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1}):Play()
				end)
				
				playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
				playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false
				
				jumpjumplabel = 0
				recording = false

				anim:SubscribeOnEvent(animatingModule.AnimationEvents.None, "NONE", false)
				responseEvent:Destroy()

				filler:Destroy()
			end)
		else
			recordingDebounce = 3

			local filler = Instance.new("BoolValue", PL.Character)
			filler.Name = "RadioInhand"

			local responseEvent = Instance.new("BindableEvent", rs.RemoteEvents.Radio.ClientBindables)
			local anim = animatingModule.new("rbxassetid://18861025096", PL.Character:FindFirstChildOfClass("Humanoid").Animator, {
				speed = 1, eventCallback = animatingModule.AnimationEvents.Keyframe, targetKeyframe = "RadioPullOut", callbackEvent = responseEvent })
			anim:Play(0.2)

			responseEvent.Event:Once(function()
				task.delay(0.47, function()
					rs.Sounds.Radio.RecordingStart:Play()
					rs.Sounds.Radio.Recording:Play()
				end)

				rs.RemoteEvents.Radio.UpdateAnimations:FireServer("PullOut")
				recording = true

				playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = false
				playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = true

				task.spawn(function()
					ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.2}):Play()
					ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0}):Play()
					
					ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 0}):Play()
				end)
				
				jumpjumplabel = 0
				recordingLength = 0

				anim:SubscribeOnEvent(animatingModule.AnimationEvents.Stopped, "NONE", false)
				responseEvent.Event:Once(function()
					idleAnim = animatingModule.new("rbxassetid://18859708188", PL.Character:FindFirstChildOfClass("Humanoid").Animator, { 
						speed = 1, looped = true })
					idleAnim:Play()

					responseEvent:Destroy()
					filler:Destroy()
				end)
			end)
		end
	end
end)

RNS.RenderStepped:Connect(function(deltaTime)
	recordingDebounce = math.clamp(recordingDebounce - deltaTime, 0, 10)
	jumpjumplabel += deltaTime
	
	if recording and recordingDebounce <= 0 then
		recordingLength += deltaTime
		currentStress += deltaTime / 3
		
		if currentStress >= maxStress then
			recordingDebounce = 20
			rs.Sounds.Radio.RecordingDeath:Play()
			
			local responseEvent = Instance.new("BindableEvent", rs.RemoteEvents.Radio.ClientBindables)
			local anim = animatingModule.new("rbxassetid://18859698855", PL.Character:FindFirstChildOfClass("Humanoid").Animator, {
				speed = 1, eventCallback = animatingModule.AnimationEvents.Keyframe, targetKeyframe = "RadioPutBack", callbackEvent = responseEvent, looped = false })
			anim:Play(0.2)

			if idleAnim ~= nil then idleAnim:Stop(0.2) end

			rs.Sounds.Radio.RecordingEnd:Play()
			task.spawn(function()
				ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0 }):Play()
				
				task.wait(1)
				
				rs.Sounds.Radio.Recording:Stop()
				rs.Sounds.Radio.Recording.Volume = 0.05
			end)

			responseEvent.Event:Once(function()
				rs.RemoteEvents.Radio.UpdateAnimations:FireServer("PullBack")

				task.spawn(function()
					ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7}):Play()
					ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5}):Play()
					
					ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1}):Play()
				end)
				
				playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
				playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false
				
				jumpjumplabel = 0
				
				recording = false

				anim:SubscribeOnEvent(animatingModule.AnimationEvents.None, "NONE", false)
				responseEvent:Destroy()

				task.wait(1)
			
				recordingDeathThreshold -= 1
				if recordingDeathThreshold <= 0 then
					fatalDeathError = true
					
					playerGui.RadioGUI.RecordingLabel.Text = "System S38 is dead."
					playerGui.RadioGUI.RecordingLabel.TextColor3 = Color3.fromRGB(140, 0, 0)
					playerGui.RadioGUI.RecordingLabel.TextTransparency = 0
				end
			end)
		end
	else
		currentStress = math.clamp(currentStress - deltaTime, 0, 20)
	end
	
	if jumpjumplabel > 0.7 then
		jumpjumplabel = 0
		
		playerGui.RadioGUI.RecordingLabel.Visible = not playerGui.RadioGUI.RecordingLabel.Visible
	end
end)

RNS.Heartbeat:Connect(function(deltaTime)
	if GetMessageCount() > 9 then
		ScrollingFrame.ScrollingEnabled = true
		ScrollingFrame.ScrollBarImageTransparency = 0.4
	else
		ScrollingFrame.ScrollingEnabled = false
		ScrollingFrame.ScrollBarImageTransparency = 1
	end
	
	for i, v in currentMessages do
		currentMessages[i] = v - deltaTime

		if v <= 0 then
			DestroyMessage(i)
			currentMessages[i] = nil
		end

		if GetMessageCount() > 24 then
			DestroyFirstMessage(0)
			currentMessages[i] = nil
		end
	end

	if GetNonCSNSMsgCount() > 10 then
		PL.PlayerGui.CSNSGUI.YappingFrame:FindFirstChild("Message"):Destroy()
	end
end)
