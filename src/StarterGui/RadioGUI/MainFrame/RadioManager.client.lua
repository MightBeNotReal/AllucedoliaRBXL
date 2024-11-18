local RNS = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local uis = game:GetService("UserInputService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")
local PL = game:GetService("Players").LocalPlayer

local _ = require(rs.SharedDependencies)
local _CSNS, animatingModule, HashSet = 
_.CSNS, _.AnimationsFactory, _.HashSet

local playerGui = PL:WaitForChild("PlayerGui")

local ScrollingFrame = script.Parent

local currentMessages = {}

local recordingLength = 0
local recordingDebounce = 0

local peengDebounce = 0

local recording = false
local changingWavelength = false
local beingPinged = false
local sending = false

local currentWaveLength = "70.000"

local recordingDeathThreshold = math.random(3, 7)

local currentStress = 0
local maxStress = 32

local idleAnim = nil

local targettedSounds = HashSet.New()
local retranslatedSounds = HashSet.New()

rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

local radioName = "R_"

--#region Helpers
local function GetMessageCount(): number
	local count = 0 
    local compares = {"MessageExample", "UIListLayout", "Deleting"}
	for _, v in pairs(PL.PlayerGui.RadioGUI.MainFrame.List:GetChildren()) do
		if not compares[v.Name] then count += 1 end
	end

	return count
end

local function GetNonCSNSMsgCount(): number
	local count = 0
    local compares = {"MessageExample", "UIListLayout", "Deleting"}
	for _, v in pairs(PL.PlayerGui.CSNSGUI.YappingFrame:GetChildren()) do
		if not compares[v.Name] then count += 1 end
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

	for _, v in pairs(message:GetDescendants()) do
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
--#endregion

--#region General Handling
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
				retranslatedSounds:Add(v)
			else targettedSounds:Add(v) end
		else
			if PL:DistanceFromCharacter(owner.Position) < 70 then
				retranslatedSounds:Add(v)
			else targettedSounds:Add(v) end
		end
	end
end

local function OnNewMessage(child)
	if not child:IsA("Frame") then return end

	child.Name = GetMessageCount()
	currentMessages[child.Name] = 40
	
	rs.Sounds.Radio.Message:Play()
end

local function OnNewDescendant(child)
	if child:IsA("ProximityPrompt") and (PL:FindFirstChildOfClass("BoolValue") or recording) and not child:HasTag("UnTouchableUIElement") then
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
				retranslatedSounds:Add(child)
			else targettedSounds:Add(child) end
		else
			local dist = PL:DistanceFromCharacter(owner.Position)
			if dist < 70 then
				retranslatedSounds:Add(child)
			else targettedSounds:Add(child) end
		end
	end
end

local function Chatted(msg, player)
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
end

-- TODO: Rework this to be replicated in right place instead of fucking chat
local function ReplicateMessageOnClient(sender, messageText, nearestChat)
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
end
--#endregion

--#region General Controls Managment
local _controls = require(PL.PlayerScripts.DeathClient.ControlsManager)
local function ProcessPinging()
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

	radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING WV_..."

	task.delay(12, function()
		radio = PL.Character:FindFirstChild("RadioInhand")
		if radio then
			recordingDebounce = 2
	
			radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING FINISHED."

			task.wait(2)

			radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING." end
		end
	end)
end

local function UpdateControls(forced)
	local flashlightChecks = {"FlashlightInhand", "FlashlightInhandPending"}
	for _, v in pairs(flashlightChecks) do if PL.Character:FindFirstChild(v) then return end end

	local playerData = require(PL.PlayerData)
	if playerData.IsCritted or PL.Character.Humanoid.WalkSpeed <= 0 then return end

	local function PullBack()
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
			
			recording = false
			sending = false
	
			anim:SubscribeOnEvent(animatingModule.AnimationEvents.None, "NONE", false)
			responseEvent:Destroy()
	
			rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)
			task.wait(1)
		
			if forced then
				recordingDeathThreshold -= 1
				if recordingDeathThreshold <= 0 then
					_controls.ClearUpConnectsByOwner("RADIO")

					--! Make a way to show the thing is dead
				end
				rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)
			end
	
			for _, v in pairs(workspace:GetDescendants()) do
				if v:IsA("ProximityPrompt") and not v:HasTag("UnTouchableUIElement") then
					v.Enabled = true
				end
			end
		end)
	end
	
	local function PullOut()
		recordingDebounce = 3

		_controls.CreateConnection(_controls.GetLocalControl("ALT_INTERACT"), "RADIO", false, 0, ProcessPinging(), nil)
	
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

			local radio = PL.Character:WaitForChild("RadioInhand")
	
			radio.RadioUI.Enabled = true
			if peengDebounce > 20 then radio.RadioUI.PromptFrame.PeengLabel.Text = "PINGING WV_NODES."
			else radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING." end

			if beingPinged then radio.RadioUI.PromptFrame.PeengLabel.Text = "BEING PINGED." end

			if radioName == "R_" then
				local alphabet = string.upper("abcdefghijklmnopqrstuvwxyz")
				if PL.Name == "Prostuuuu" then radioName = radioName.. "ENDY"
				else
					 for _ = 1, 4 do 
						local rng = math.random(1, #alphabet) 
						radioName = radioName.. string.sub(alphabet, rng, rng) 
					end 
				end
				for i, v in pairs(game:GetService("Players"):GetChildren()) do if v == PL then radioName = radioName.. "0".. tostring(i).. "-" end end
				radioName = radioName.. string.upper(string.sub(PL.Name, 1, 3))
			end

			radio.RadioUI.PromptFrame.NameLabel.Text = radioName
			radio.RadioUI.PromptFrame.Wavelength.Text = "WV_LNG ".. tostring(currentWaveLength).. " MHz"

			local connected = rs.RemoteEvents.Radio.GetWavelengthConnected:InvokeServer(currentWaveLength)
			if connected > 2 then radio.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICES"
			else radio.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICE" end

			for _, v in pairs(radio.RadioUI:GetDescendants()) do
				if (v:IsA("Frame") or v:IsA("ImageLabel")) and not v:HasTag("nay") then
					ts:Create(v, TweenInfo.new(2.1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0 }):Play()
				elseif v:IsA("TextLabel") then
					ts:Create(v, TweenInfo.new(2.1, Enum.EasingStyle.Exponential), { TextTransparency = 0 }):Play()
				end
			end
	
			rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)
	
			for _, v in pairs(workspace:GetDescendants()) do
				if v:IsA("ProximityPrompt") and not v:HasTag("UnTouchableUIElement") then
					v.Enabled = false
				end
			end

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

	_controls.KillConnection(_controls.GetLocalControl("RADIO"))
	_controls.CreateConnection(_controls.GetLocalControl("RADIO"), "RADIO", false, 0, function()
		if recordingDebounce > 0 then return end
		if recording then PullBack() else
			local item = PL.InHand:FindFirstChildOfClass("Model")
			if item then
				local check = rs.RemoteEvents.Weapons.GiveMeData:InvokeServer()
				if check("Softblocked", item.Name) then return end
				if check("Aiming", item.Name) then return end
				if check("Grip") == "Melee" then return end

				PullOut()
			end
		end
	end, nil)
end
--#endregion

--#region UIS Managment
local inputs = {
	{Enum.KeyCode.One, "1"},
	{Enum.KeyCode.Two, "2"},
	{Enum.KeyCode.Three, "3"},
	{Enum.KeyCode.Four, "4"},
	{Enum.KeyCode.Five, "5"},
	{Enum.KeyCode.Six, "6"},
	{Enum.KeyCode.Seven, "7"},
	{Enum.KeyCode.Eight, "8"},
	{Enum.KeyCode.Nine, "9"},
	{Enum.KeyCode.Zero, "0"}
}

local numbas = {
	one = "0",
	two = "0",
	three = "0",
	four = "0",
	five = "0"
}

local function GetCurrentChangedWavelengthNumba(string)
	local gui = playerGui.RadioGUI.RadioChangeWVMsg

	if string then
		if gui["1"].Text == "?" then return "one" end
		if gui["2"].Text == "?" then return "two" end
		if gui["3"].Text == "?" then return "three" end
		if gui["4"].Text == "?" then return "four" end
		if gui["5"].Text == "?" then return "five" end
	else
		if gui["1"].Text == "?" then return 1 end
		if gui["2"].Text == "?" then return 2 end
		if gui["3"].Text == "?" then return 3 end
		if gui["4"].Text == "?" then return 4 end
		if gui["5"].Text == "?" then return 5 end
	end

	return 0
end

local function UpdateWavelengthNumbaText(Numba)
	local gui = playerGui.RadioGUI.RadioChangeWVMsg
	local currentNumba = GetCurrentChangedWavelengthNumba()
	local currentNumbaStreeng = GetCurrentChangedWavelengthNumba(true)

	local sound = rs.Sounds.Radio["Click".. tostring(math.random(1, 3))]:Clone()
	sound.Parent = PL.Character.Head
	sound:Play()

	if Numba == "0" then
		ts:Create(gui[tostring(GetCurrentChangedWavelengthNumba())], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
		gui[tostring(GetCurrentChangedWavelengthNumba())].Text = "0"

		if currentNumba == 3 then ts:Create(gui["."], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play() end

		return
	end

	numbas[currentNumbaStreeng] = Numba

	local numVal = Instance.new("NumberValue", workspace)
	numVal.Value = 0

	if Numba == 3 then ts:Create(gui["."], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play() end
	ts:Create(gui[Numba], TweenInfo.new(1.2, Enum.EasingStyle.Linear), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
	ts:Create(numVal, TweenInfo.new(tonumber(Numba) * 0.14, Enum.EasingStyle.Linear), { Value = tonumber(Numba) }):Play()
	numVal.Changed:Connect(function(v) gui[Numba].Text = string.format("%.0f", tostring(v)) end)

	task.delay(1.4, function() numVal:Destroy() end)
end

local function OnInput(input, chat)
	if not changingWavelength or chat then return end

	if inputs[input.KeyCode] then
		if input.KeyCode == Enum.KeyCode.Zero then
			if GetCurrentChangedWavelengthNumba() == 2 then UpdateWavelengthNumbaText("1") else UpdateWavelengthNumbaText("0") end
			return
		end

		UpdateWavelengthNumbaText(inputs[input.KeyCode])
	end
end

local oldSounds = 0
local mouse = PL:GetMouse()
mouse.Button1Down:Connect(function()
	if not recording then return end
	if recordingDebounce > 0 or changingWavelength then return end

	peengDebounce = 1.4
	recordingDebounce = 1.4

	rs.Sounds.Radio.InhandChange:Play()

	sending = not sending
	if not sending then
		rs.RemoteEvents.Radio.HelloIWouldLikeToRetranslateMySoundsThanksBigThanksSir:FireServer("RESET", currentWaveLength)
		rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer({})

		oldSounds = {}
	end
end)

mouse.Button2Down:Connect(function()
	if recordingDebounce > 0 then return end
	if not recording then return end

	if changingWavelength then
		changingWavelength = false
		recordingDebounce = 3.5

		for i, _ in pairs(numbas) do numbas[i] = "0" end

		rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

		task.wait(2)

		local gui = playerGui.RadioGUI.RadioChangeWVMsg
		for _, v in pairs(gui:GetChildren()) do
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
	
		changingWavelength = true
		rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, "-00.000")

		local gui = playerGui.RadioGUI.RadioChangeWVMsg
		for _, v in pairs(gui:GetChildren()) do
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

				currentWaveLength = numbas.one.. numbas.two.. ".".. numbas.three.. numbas.four.. numbas.five
				rs.RemoteEvents.Radio.UpdateAnimations:FireServer(recordingDeathThreshold, currentWaveLength)

				for i, _ in pairs(numbas) do numbas[i] = "0" end

				PL.Character.RadioInhand.RadioUI.PromptFrame.Wavelength.Text = "WV_LNG ".. tostring(currentWaveLength).. " MHz"
				local connected = rs.RemoteEvents.Radio.GetWavelengthConnected:InvokeServer(currentWaveLength)
				if connected > 2 then 
					PL.Character.RadioInhand.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICES"
				else PL.Character.RadioInhand.RadioUI.PromptFrame.Connected.Text = "WV_CON ".. tostring(connected).. " (".. tostring(connected - 1).. ") DEVICE" end

				task.wait(1)

				for _, v in pairs(gui:GetChildren()) do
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
--#endregion

--* Those are used for Netcode Managment
local animations = {
	RadioSwap = function(wavelength)
		UpdateControls()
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
	end,
	Peeng = function()
		beingPinged = not beingPinged
		if beingPinged then
			local radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then
				peengDebounce = 15
				radio.RadioUI.PromptFrame.PeengLabel.Text = "BEING PINGED."
			end
		else
			local radio = PL.Character:FindFirstChild("RadioInhand")
			if radio then
				radio.RadioUI.PromptFrame.PeengLabel.Text = "NO PINGING."
			end
		end
	end,
	RadioDropped = function()
		recording = false
		_controls.ClearUpConnectsByOwner("RADIO")
	
		if idleAnim ~= nil then idleAnim:Stop(0.2) end
	
		task.spawn(function()
			ts:Create(rs.Sounds.Radio.Recording, TweenInfo.new(1), { Volume = 0 }):Play()
			
			task.wait(1)
			
			rs.Sounds.Radio.Recording:Stop()
			rs.Sounds.Radio.Recording.Volume = 0.05
		end)

		for _, v in pairs(workspace:GetDescendants()) do
			if v:IsA("ProximityPrompt") and not v:HasTag("UnTouchableUIElement") then
				v.Enabled = true
			end
		end

		recordingLength = 0
	end
}

--#region Dynamic Connects
RNS.Heartbeat:Connect(function(deltaTime)
	for _, v in ipairs(retranslatedSounds) do
		if not v:IsA("Sound") then retranslatedSounds:Remove(v) continue end

		if v.Parent == nil then retranslatedSounds:Remove(v) continue end
		if v.Parent:IsA("Model") then
			local dist = PL:DistanceFromCharacter(v.Parent.PrimaryPart.Position)
			if dist > 70 then
				retranslatedSounds:Remove(v)
				targettedSounds:Add(v)
			end
		elseif v.Parent:IsA("Folder") then
			local dist = PL:DistanceFromCharacter(v:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if dist > 70 then
				retranslatedSounds:Remove(v)
				targettedSounds:Add(v)
			end
		elseif v.Parent:IsA("Animation") then
			local dist = PL:DistanceFromCharacter(v:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if dist > 70 then
				retranslatedSounds:Remove(v)
				targettedSounds:Add(v)
			end
		else
			local dist = PL:DistanceFromCharacter(v.Parent.Position)
			if dist > 70 then
				retranslatedSounds:Remove(v)
				targettedSounds:Add(v)
			end
		end
	end

	for _, v in ipairs(targettedSounds) do
		if not v:IsA("Sound") then targettedSounds:Remove(v) continue end

		if v.Parent == nil then targettedSounds:Remove(v) continue end
		if v.Parent:IsA("Model") then
			local dist = PL:DistanceFromCharacter(v.Parent.PrimaryPart.Position)
			if dist < 70 then
				targettedSounds:Remove(v)
				retranslatedSounds:Add(v)
			end
		elseif v.Parent:IsA("Folder") then
			local dist = PL:DistanceFromCharacter(v:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if dist < 70 then
				targettedSounds:Remove(v)
				retranslatedSounds:Add(v)
			end
		elseif v.Parent:IsA("Animation") then
			local dist = PL:DistanceFromCharacter(v:FindFirstAncestorOfClass("Model").PrimaryPart.Position)
			if dist < 70 then
				targettedSounds:Remove(v)
				retranslatedSounds:Add(v)
			end
		else
			local dist = PL:DistanceFromCharacter(v.Parent.Position)
			if dist < 70 then
				targettedSounds:Remove(v)
				retranslatedSounds:Add(v)
			end
		end
	end

	if sending and oldSounds ~= #retranslatedSounds then 
		rs.RemoteEvents.Radio.HelloIWouldLikeToRetranslateMySoundsThanksBigThanksSir:FireServer(retranslatedSounds, currentWaveLength)
		rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer(retranslatedSounds)

		oldSounds = #retranslatedSounds
	end
	if peengDebounce > 0 then peengDebounce -= deltaTime end

	recordingDebounce = math.clamp(recordingDebounce - deltaTime, 0, 10)

	if sending and recordingDebounce <= 0 then
		recordingLength += deltaTime
		currentStress += deltaTime / 3

	    PL.Character.RadioInhand.RadioUI.PromptFrame.Stress.Text = "R_ACS ".. string.format("%.2f", tostring(currentStress)).. ".. / 32U"
		
		if currentStress >= maxStress then
			recordingDebounce = 20
			rs.Sounds.Radio.RecordingDeath:Play()

			PL.Character.RadioInhand:SetAttribute("DeathCounter", recordingDeathThreshold)

			UpdateControls(true)
		end
	else
		if recording then return end
		currentStress = math.clamp(currentStress - deltaTime, 0, 20)
	end

	if GetMessageCount() > 9 then
		ScrollingFrame.ScrollingEnabled = true
		ScrollingFrame.ScrollBarImageTransparency = 0.4
	else
		ScrollingFrame.ScrollingEnabled = false
		ScrollingFrame.ScrollBarImageTransparency = 1
	end
	
	for i, v in pairs(currentMessages) do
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
--#endregion

-- Event connections
rs.RemoteEvents.Death.CharInitialised.Event:Connect(UpdateControls)
uis.InputBegan:Connect(OnInput)

ScrollingFrame.List.ChildAdded:Connect(OnNewMessage)
workspace.DescendantAdded:Connect(OnNewDescendant)

--* Netcode
rs.RemoteEvents.Radio.PlayerSentMessageEvent.OnClientEvent:Connect(Chatted)
rs.RemoteEvents.Radio.RadioMessageEvent.OnClientEvent:Connect(ReplicateMessageOnClient)

--* Netcode
rs.RemoteEvents.Radio.UpdateAnimations.OnClientEvent:Connect(function(msg, wavelength) animations[msg](wavelength) end)
