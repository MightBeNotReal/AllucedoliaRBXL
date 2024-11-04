local RNS = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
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

local peengDebounce = 0

local recording = false
local fatalDeathError = false

local changingWavelength = false

local beingPinged = false

local sending = false

local noRadio = false
local currentWaveLength = "70.000"

local recordingDeathThreshold = math.random(3, 7)

local currentStress = 0
local maxStress = 32

local idleAnim = nil

local targettedSounds = {}
local retranslatedSounds = {}

ScrollingFrame.CanvasPosition = Vector2.new(0, ScrollingFrame.AbsoluteCanvasSize.Y)

rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

local radioName = "R_"

local function GetMessageCount(): number
	local count = 0 
        local compares = {"MessageExample", "UIListLayout", "Deleting"}
	for _, v in pairs(PL.PlayerGui.RadioGUI.MainFrame.List:GetChildren()) do
		if compares[v.Name] then continue end
		count += 1
	end

	return count
end

local function GetNonCSNSMsgCount(): number
	local count = 0
        local compares = {"MessageExample", "UIListLayout", "Deleting"}
	for _, v in pairs(PL.PlayerGui.CSNSGUI.YappingFrame:GetChildren()) do
		if compares[v.Name] then continue end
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

for _, v in pairs(workspace:GetDescendants()) do
	if v:IsA("Sound") then
		if v.Parent.Name == "RadioSounds" then return end

		local owner = v.Parent
		if v.Parent.Name == "PlayedSounds" then
			owner = v:FindFirstAncestorOfClass("Model")
		end
		if v.Parent:IsA("Animation") then
			local tool = v:FindFirstAncestorOfClass("Tool")
			owner = tool.Parent.HumanoidRootPart
		end

		if owner:IsA("Model") then
			if PL:DistanceFromCharacter(owner.PrimaryPart.Position) < 70 then
				table.insert(retranslatedSounds, { v, PL:DistanceFromCharacter(owner.PrimaryPart.Position) })
			else table.insert(targettedSounds, { v, PL:DistanceFromCharacter(owner.PrimaryPart.Position) }) end
		else
			if PL:DistanceFromCharacter(owner.Position) < 70 then
				table.insert(retranslatedSounds, { v, PL:DistanceFromCharacter(owner.Position) })
			else table.insert(targettedSounds, { v, PL:DistanceFromCharacter(owner.Position) }) end
		end
	end
end

workspace.DescendantAdded:Connect(function(child)
	if child:IsA("ProximityPrompt") and (PL:FindFirstChildOfClass("BoolValue") or recording) and child:HasTag("UnTouchableUIElement") == false then
		child.Enabled = false
	elseif child:IsA("Sound") then
		if child.Parent.Name == "RadioSounds" then return end

		local owner = child.Parent
		if child.Parent.Name == "PlayedSounds" then
			owner = child:FindFirstAncestorOfClass("Model")
		end
		if child.Parent:IsA("Animation") then
			local tool = child:FindFirstAncestorOfClass("Tool")
			owner = tool.Parent.HumanoidRootPart
		end

		if owner:IsA("Model") then
			local dist = PL:DistanceFromCharacter(owner.PrimaryPart.Position)
			if dist < 70 then
				table.insert(retranslatedSounds, { child, dist })
			else table.insert(targettedSounds, { child, dist }) end
		else
			local dist = PL:DistanceFromCharacter(owner.Position)
			if PL:DistanceFromCharacter(owner.Position) < 70 then
				table.insert(retranslatedSounds, { child, dist })
			else table.insert(targettedSounds, { child, dist }) end
		end
	end
end)

rs.RemoteEvents.Radio.PlayerSentMessageEvent.OnClientEvent:Connect(function(msg, player)
	if sending then
		currentStress += 4
		if player == nil then
			rs.RemoteEvents.Radio.RadioMessageEvent:FireServer("All", msg, currentWaveLength)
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

local function GetCurrentChangedWavelengthNumba()
	local gui = playerGui.RadioGUI.RadioChangeWVMsg

	if gui["1"].Text == "?" then return 1 end
	if gui["2"].Text == "?" then return 2 end
	if gui["3"].Text == "?" then return 3 end
	if gui["4"].Text == "?" then return 4 end
	if gui["5"].Text == "?" then return 5 end

	return 0
end

local one, two, three, four, five = "0", "0", "0", "0", "0"
local function UpdateWavelengthNumbaText(Numba)
	local gui = playerGui.RadioGUI.RadioChangeWVMsg
	local currentNumba = GetCurrentChangedWavelengthNumba()

	local random = math.random(1, 3)
	rs.Sounds.Radio["Click".. tostring(random)]:Play()

	if Numba == "0" then
		ts:Create(gui[tostring(GetCurrentChangedWavelengthNumba())], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		gui[tostring(GetCurrentChangedWavelengthNumba())].Text = "0"

		if currentNumba == 3 then ts:Create(gui["."], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play() end

		return
	end

	if currentNumba == 1 then
		one = Numba

		local numVal = Instance.new("NumberValue", workspace)
		numVal.Value = 0

		ts:Create(gui["1"], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
		numVal.Changed:Connect(function(v) gui["1"].Text = string.format("%.0f", tostring(v)) end)

		task.delay(1.4, function() numVal:Destroy() end)

	elseif currentNumba == 2 then
		two = Numba

		local numVal = Instance.new("NumberValue", workspace)
		numVal.Value = 0

		ts:Create(gui["2"], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
		numVal.Changed:Connect(function(v) gui["2"].Text = string.format("%.0f", tostring(v)) end)

		task.delay(1.4, function() numVal:Destroy() end)

	elseif currentNumba == 3 then
		three = Numba

		local numVal = Instance.new("NumberValue", workspace)
		numVal.Value = 0

		ts:Create(gui["."], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(gui["3"], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
		numVal.Changed:Connect(function(v) gui["3"].Text = string.format("%.0f", tostring(v)) end)

		task.delay(1.4, function() numVal:Destroy() end)

	elseif currentNumba == 4 then
		four = Numba

		local numVal = Instance.new("NumberValue", workspace)
		numVal.Value = 0

		ts:Create(gui["4"], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
		numVal.Changed:Connect(function(v) gui["4"].Text = string.format("%.0f", tostring(v)) end)

		task.delay(1.4, function() numVal:Destroy() end)

	elseif currentNumba == 5 then
		five = Numba

		local numVal = Instance.new("NumberValue", workspace)
		numVal.Value = 0

		ts:Create(gui["5"], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
		numVal.Changed:Connect(function(v) gui["5"].Text = string.format("%.0f", tostring(v)) end)

		task.delay(1.4, function() numVal:Destroy() end)

	end
end

uis.InputBegan:Connect(function(input, chat)
	if PL.Character:FindFirstChild("FlashlightInhand") then return end
	if recordingDebounce > 0 then return end
	if PL.Character.Humanoid.WalkSpeed <= 4 then return end
	if chat and recording then
		if fatalDeathError then return end
		
	elseif not chat and input.KeyCode == rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke("RADIO") 
		or (input.UserInputType == Enum.UserInputType.MouseButton3 and rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke("RADIO") == Enum.KeyCode.MouseMiddleButton) then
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
				sending = false

				for _, v in workspace:GetDescendants() do
					if v:IsA("ProximityPrompt") and v:HasTag("UnTouchableUIElement") == false then
						v.Enabled = true
					end
				end

				anim:SubscribeOnEvent(animatingModule.AnimationEvents.None, "NONE", false)
				responseEvent:Destroy()

				filler:Destroy()
			end)
		else
			local item = PL.InHand:FindFirstChildOfClass("Model")
			if item and rs.RemoteEvents.Weapons.GiveMeData:InvokeServer("Softblocked", item.Name) then return end
			if item and rs.RemoteEvents.Weapons.GiveMeData:InvokeServer("Aiming", item.Name) then return end
			if item and rs.RemoteEvents.Weapons.GiveMeData:InvokeServer("Grip") == "Melee" then return end

			if noRadio then return end

			recordingDebounce = 3

			local filler = Instance.new("BoolValue", PL.Character)
			filler.Name = "RadioInhandPending"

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
				sending = true

				task.spawn(function()
					local radio = PL.Character:WaitForChild("RadioInhand")

					radio.RadioUI.Enabled = true
					if peengDebounce > 20 then radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING WV_NODES."
					else radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING." end

					if beingPinged then
						radio.RadioUI.PromptFrame.PeengLabel.Text = "BEING PINGED."

						radio.RadioUI.PromptFrame.RadioStatus.GradientOff.Enabled = false
						radio.RadioUI.PromptFrame.RadioStatus.GradientOn.Enabled = true
					end

					if radioName == "R_" then
						local alphabet = string.upper("abcdefghijklmnopqrstuvwxyz")
						if PL.Name == "Prostuuuu" then 
							radioName = radioName.. "ENDY"
						else
	 						for _ = 1, 4 do 
								local rng = math.random(1, #alphabet) 
								radioName = radioName.. string.sub(alphabet, rng, rng) 
							end 
						end
						for i, v in game.Players:GetChildren() do if v == PL then radioName = radioName.. "0".. tostring(i).. "-" end end
						radioName = radioName.. string.upper(string.sub(PL.Name, 1, 3))
					end

					radio.RadioUI.PromptFrame.NameLabel.Text = radioName
					radio.RadioUI.PromptFrame.Wavelength.Text = "WV_LNG ".. tostring(currentWaveLength).. " MHz"

					local connected = rs.RemoteEvents.Radio.GetWavelengthConnected:InvokeServer(currentWaveLength)
					if connected > 2 then radio.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICES"
					else radio.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICE" end

					for _, v in radio.RadioUI:GetDescendants() do
						if (v:IsA("Frame") or v:IsA("ImageLabel")) and v:HasTag("nay") == false then
							ts:Create(v, TweenInfo.new(2.1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0 }):Play()
						elseif v:IsA("TextLabel") then
							ts:Create(v, TweenInfo.new(2.1, Enum.EasingStyle.Exponential), { TextTransparency = 0 }):Play()
						end
					end
				end)

				rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

				for _, v in workspace:GetDescendants() do
					if v:IsA("ProximityPrompt") and v:HasTag("UnTouchableUIElement") == false then
						v.Enabled = false
					end
				end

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
	elseif recording and input.KeyCode == rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke("ALT_INTERACT") 
		or (input.UserInputType == Enum.UserInputType.MouseButton3 and rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke("ALT_INTERACT") == Enum.KeyCode.MouseMiddleButton) then
		if peengDebounce > 0 or beingPinged or changingWavelength then return end

		peengDebounce = 3.6

		local radio = PL.Character:WaitForChild("RadioInhand")
		SoundService:PlayLocalSound(rs.Sounds.Radio.Peeng)
		radio.RadioUI.PromptFrame.PeengLabel.Text = "SEARCHING WV_..."
		task.wait(0.6)

		if rs.RemoteEvents.Radio.GetWavelengthConnected:InvokeServer(currentWaveLength) <= 1 then
			radio.RadioUI.PromptFrame.PeengLabel.Text = "NO WV_ TO PING."

			task.wait(3)
			
			radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING." end

			return
		end

		rs.RemoteEvents.Radio.UpdateAnimations:FireServer("PingEveryone", currentWaveLength, radioName)
		peengDebounce = 32

		radio.RadioUI.PromptFrame.RadioStatus.GradientOff.Enabled = false
		radio.RadioUI.PromptFrame.RadioStatus.GradientOn.Enabled = true

		radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING WV_..."

		task.delay(12, function()
			radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then
				recordingDebounce = 2
				radio.RadioUI.PromptFrame.RadioStatus.GradientOff.Enabled = true
				radio.RadioUI.PromptFrame.RadioStatus.GradientOn.Enabled = false
		
				radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING FINISHED."

				task.wait(2)

				radio = PL.Character:FindFirstChild("RadioInhand")
				if radio then radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING." end
			end
		end)
	else
		if not changingWavelength then return end

		local keyCode = input.KeyCode
		if keyCode == Enum.KeyCode.One or keyCode == Enum.KeyCode.KeypadOne then
			UpdateWavelengthNumbaText("1")
		elseif keyCode == Enum.KeyCode.Two or keyCode == Enum.KeyCode.KeypadTwo then
			UpdateWavelengthNumbaText("2")
		elseif keyCode == Enum.KeyCode.Three or keyCode == Enum.KeyCode.KeypadThree then
			UpdateWavelengthNumbaText("3")
		elseif keyCode == Enum.KeyCode.Four or keyCode == Enum.KeyCode.KeypadFour then
			UpdateWavelengthNumbaText("4")
		elseif keyCode == Enum.KeyCode.Five or keyCode == Enum.KeyCode.KeypadFive then
			UpdateWavelengthNumbaText("5")
		elseif keyCode == Enum.KeyCode.Six or keyCode == Enum.KeyCode.KeypadSix then
			UpdateWavelengthNumbaText("6")
	    elseif keyCode == Enum.KeyCode.Seven or keyCode == Enum.KeyCode.KeypadSeven then
			UpdateWavelengthNumbaText("7")
		elseif keyCode == Enum.KeyCode.Eight or keyCode == Enum.KeyCode.KeypadEight then
			UpdateWavelengthNumbaText("8")
		elseif keyCode == Enum.KeyCode.Nine or keyCode == Enum.KeyCode.KeypadNine then
			UpdateWavelengthNumbaText("9")
		elseif keyCode == Enum.KeyCode.Zero or keyCode == Enum.KeyCode.KeypadZero then
			if GetCurrentChangedWavelengthNumba() == 2 then
				UpdateWavelengthNumbaText("1")
			else
				UpdateWavelengthNumbaText("0")
			end
		end
	end
end)

local oldSounds = 0
local mouse = PL:GetMouse()
mouse.Button1Down:Connect(function()
	if not recording then return end
	if recordingDebounce > 0 or changingWavelength then return end

	peengDebounce = 1.4
	recordingDebounce = 1.4

	rs.Sounds.Radio.InhandChange:Play()

	sending = not sending
	if sending then
		playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = false
		playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = true

		task.spawn(function()
			ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.2 }):Play()
			ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0 }):Play()
			
			ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 0 }):Play()
		end)
		
	else
		rs.RemoteEvents.Radio.HelloIWouldLikeToRetranslateMySoundsThanksBigThanksSir:FireServer("RESET", currentWaveLength)
		rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer({})

		oldSounds = {}

		playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
		playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false

		task.spawn(function()
			ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7 }):Play()
			ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5 }):Play()
			
			ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1 }):Play()
		end)
	end
end)

mouse.Button2Down:Connect(function()
	if recordingDebounce > 0 then return end
	if not recording then return end

	if changingWavelength then
		changingWavelength = false
		recordingDebounce = 3.5

		one, two, three, four, five = "0", "0", "0", "0", "0"

		rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

		task.wait(2)

		local gui = playerGui.RadioGUI.RadioChangeWVMsg
		for _, v in gui:GetChildren() do
			if v:IsA("TextLabel") and v.Name ~= "." then
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1, TextColor3 = Color3.fromRGB(60, 82, 191) }):Play()
				task.delay(1.4, function()
					v.Text = "?"
				end)
			elseif v:IsA("TextLabel") and v.Name == "." then
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1, TextColor3 = Color3.fromRGB(60, 82, 191) }):Play()
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
			elseif v:IsA("Frame") then
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
			end
		end
	else
		sending = false
		
		playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
		playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false

		task.spawn(function()
			ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7 }):Play()
			ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5 }):Play()
			
			ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1 }):Play()
		end)
	
		changingWavelength = true
		rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, "-00.000")

		local gui = playerGui.RadioGUI.RadioChangeWVMsg
		for _, v in gui:GetChildren() do
			if v:IsA("TextLabel") then
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 0 }):Play()
			else
				ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0.5 }):Play()
			end
		end

		gui["5"]:GetPropertyChangedSignal("Text"):Once(function()
			if gui["5"].Text == "?" then return else
				recordingDebounce = 2.5
				changingWavelength = false

				currentWaveLength = one.. two.. ".".. three.. four.. five
				rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

				one, two, three, four, five = "0", "0", "0", "0", "0"

				PL.Character.RadioInhand.RadioUI.PromptFrame.Wavelength.Text = "WV_LNG ".. tostring(currentWaveLength).. " MHz"
				local connected = rs.RemoteEvents.Radio.GetWavelengthConnected:InvokeServer(currentWaveLength)
				if connected > 2 then 
					PL.Character.RadioInhand.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICES"
				else PL.Character.RadioInhand.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICE" end

				task.wait(1)

				for _, v in gui:GetChildren() do
					if v:IsA("TextLabel") and v.Name ~= "." then
						ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1, TextColor3 = Color3.fromRGB(60, 82, 191) }):Play()
						ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
						task.delay(1.4, function()
							v.Text = "?"
						end)
					elseif v:IsA("TextLabel") and v.Name == "." then
						ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1, TextColor3 = Color3.fromRGB(60, 82, 191) }):Play()
						ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
					elseif v:IsA("Frame") then
						ts:Create(v, TweenInfo.new(1.4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
					end
				end
			end
		end)
	end
end)

rs.RemoteEvents.Radio.UpdateAnimations.OnClientEvent:Connect(function(msg, wavelength)
	if msg == "RadioSwap" then
		noRadio = false
		currentWaveLength = wavelength

		local responseEvent = Instance.new("BindableEvent", rs.RemoteEvents.Radio.ClientBindables)
		local anim = animatingModule.new("rbxassetid://18859698855", PL.Character:FindFirstChildOfClass("Humanoid").Animator, {
			speed = 1, eventCallback = animatingModule.AnimationEvents.Keyframe, targetKeyframe = "RadioPutBack", callbackEvent = responseEvent, looped = false })
		anim:Play(0.2)

		if idleAnim ~= nil then idleAnim:Stop(0.2) end

		responseEvent.Event:Once(function()
			rs.RemoteEvents.Radio.UpdateAnimations:FireServer("PullBack")
			responseEvent:Destroy()
		end)
	elseif msg == "Peeng" then
		beingPinged = not beingPinged
		if beingPinged then
			local radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then
				radio.RadioUI.PromptFrame.RadioStatus.GradientOff.Enabled = false
				radio.RadioUI.PromptFrame.RadioStatus.GradientOn.Enabled = true

				peengDebounce = 15
				radio.RadioUI.PromptFrame.PeengLabel.Text = "BEING PINGED."
			end
		else
			local radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then
				radio.RadioUI.PromptFrame.RadioStatus.GradientOff.Enabled = true
				radio.RadioUI.PromptFrame.RadioStatus.GradientOn.Enabled = false

				radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING."
			end
		end
	else
		recording = false
		noRadio = true
	
		if idleAnim ~= nil then idleAnim:Stop(0.2) end
	
		task.spawn(function()
			ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0 }):Play()
			
			task.wait(1)
			
			rs.Sounds.Radio.Recording:Stop()
			rs.Sounds.Radio.Recording.Volume = 0.05
		end)

		for _, v in workspace:GetDescendants() do
			if v:IsA("ProximityPrompt") and v:HasTag("UnTouchableUIElement") == false then
				v.Enabled = true
			end
		end

		task.spawn(function()
			ts:Create(playerGui.RadioGUI.RadioStatus, TweenInfo.new(1), { BackgroundTransparency = 0.7 }):Play()
			ts:Create(playerGui.RadioGUI.RadioStatus.UIStroke, TweenInfo.new(1), { Transparency = 0.5 }):Play()
			
			ts:Create(playerGui.RadioGUI.RecordingLabel, TweenInfo.new(1), { TextTransparency = 1 }):Play()
		end)
	
		playerGui.RadioGUI.RadioStatus.GradientOff.Enabled = true
		playerGui.RadioGUI.RadioStatus.GradientOn.Enabled = false
		
		jumpjumplabel = 0
		recordingLength = 0
	end
end)

RNS.RenderStepped:Connect(function(deltaTime)
	recordingDebounce = math.clamp(recordingDebounce - deltaTime, 0, 10)
	jumpjumplabel += deltaTime

	if sending and recordingDebounce <= 0 then
		recordingLength += deltaTime
		currentStress += deltaTime / 3

	    PL.Character.RadioInhand.RadioUI.PromptFrame.Stress.Text = "R_ACS ".. string.format("%.2f", tostring(currentStress)).. ".. / 32U"
		
		if currentStress >= maxStress then
			recordingDebounce = 20
			rs.Sounds.Radio.RecordingDeath:Play()

			PL.Character.RadioInhand:SetAttribute("DeathCounter", recordingDeathThreshold)
			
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
				sending = false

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

				rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

				for _, v in workspace:GetDescendants() do
					if v:IsA("ProximityPrompt") and v:HasTag("UnTouchableUIElement") == false then
						v.Enabled = true
					end
				end
			end)
		end
	else
		if recording then return end
		currentStress = math.clamp(currentStress - deltaTime, 0, 20)
	end
	
	if jumpjumplabel > 0.7 then
		jumpjumplabel = 0
		
		playerGui.RadioGUI.RecordingLabel.Visible = not playerGui.RadioGUI.RecordingLabel.Visible
	end
end)

RNS.Heartbeat:Connect(function(deltaTime)
	for i, v in pairs(retranslatedSounds) do
		if v[1].Parent == nil then table.remove(retranslatedSounds, i) continue end
		if v[1].Parent.Name == "RadioSounds" then table.remove(retranslatedSounds, i) continue end
		if v[1].Parent:IsA("Model") then
			v[2] = PL:DistanceFromCharacter(v[1].Parent.PrimaryPart.Position)
			if v[2] > 70 then
				table.remove(retranslatedSounds, i)
				table.insert(targettedSounds, v)
			end
		elseif v[1].Parent:IsA("Folder") then
			v[2] = PL:DistanceFromCharacter(v[1]:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if v[2] > 70 then
				table.remove(retranslatedSounds, i)
				table.insert(targettedSounds, v)
			end
		elseif v[1].Parent:IsA("Animation") then
			v[2] = PL:DistanceFromCharacter(v[1]:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if v[2] > 70 then
				table.remove(retranslatedSounds, i)
				table.insert(targettedSounds, v)
			end
		else
			v[2] = PL:DistanceFromCharacter(v[1].Parent.Position)
			if v[2] > 70 then
				table.remove(retranslatedSounds, i)
				table.insert(targettedSounds, v)
			end
		end
	end

	for i, v in pairs(targettedSounds) do
		if v[1].Parent == nil then table.remove(targettedSounds, i) continue end
		if v[1].Parent.Name == "RadioSounds" then table.remove(targettedSounds, i) continue end
		if v[1].Parent:IsA("Model") then
			v[2] = PL:DistanceFromCharacter(v[1].Parent.PrimaryPart.Position)
			if v[2] < 70 then
				table.remove(targettedSounds, i)
				table.insert(retranslatedSounds, v)
			end
		elseif v[1].Parent:IsA("Folder") then
			v[2] = PL:DistanceFromCharacter(v[1]:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if v[2] < 70 then
				table.remove(targettedSounds, i)
				table.insert(retranslatedSounds, v)
			end
		elseif v[1].Parent:IsA("Animation") then
			v[2] = PL:DistanceFromCharacter(v[1]:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if v[2] < 70 then
				table.remove(targettedSounds, i)
				table.insert(retranslatedSounds, v)
			end
		else
			v[2] = PL:DistanceFromCharacter(v[1].Parent.Position)
			if v[2] < 70 then
				table.remove(targettedSounds, i)
				table.insert(retranslatedSounds, v)
			end
		end
	end

	if sending and oldSounds ~= #retranslatedSounds then 
		rs.RemoteEvents.Radio.HelloIWouldLikeToRetranslateMySoundsThanksBigThanksSir:FireServer(retranslatedSounds, currentWaveLength)
		rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer(retranslatedSounds)

		oldSounds = #retranslatedSounds
	end
	if peengDebounce > 0 then peengDebounce -= deltaTime end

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

	if GetNonCSNSMsgCount() > 14 then
		PL.PlayerGui.CSNSGUI.YappingFrame:FindFirstChild("Message"):Destroy()
	end
end)
