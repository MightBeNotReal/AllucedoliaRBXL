local rns = game:GetService("RunService")
local tes = game:GetService("TextService")
local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players").LocalPlayer
local ts = game:GetService("TweenService")

local function flickerLerp(instance, property, startValue, endValue, duration)
	local startTime = tick()
	local connection
	connection = rns.Heartbeat:Connect(function()
		local elapsed = tick() - startTime
		local t = math.clamp(elapsed / duration, 0, 1)
		local flicker = math.abs(math.sin(elapsed * 15)) * (0.6 + math.random(-20, 20) / 100)
 		local currentValue = startValue + (endValue - startValue) * math.clamp(t + flicker, 0, 1)
		instance[property] = currentValue
		if t >= 1 then
			instance[property] = endValue
			connection:Disconnect()
		end
	end)
end

local _controls = require(pl.PlayerScripts.DeathClient.ControlsManager)
local _chat = require(script.ChatModule)
local _thoughts = require(script.ThoughtsModule)

local _valueBinder = require(rs.ValueBinder)
local _animation = require(rs.VisualEffects.AnimatingModule)
local _animList = require(rs.Animations)
local _checker = require(rs.ActionChecker)

local _camera = require(pl.Character.MovementClient.CameraManager)
local _shake = require(rs.VisualEffects.CameraShake)

local camera = workspace.CurrentCamera
local mouse = pl:GetMouse()

_chat.PlayerMentions[#_chat.PlayerMentions+1] = string.lower(pl.DisplayName)
-- TODO: custom mentions

local sending = false
local targettedSounds = {}
local retranslatedSounds = {}

local knobAnim;

local lastCachedWavelength = "120.000"
local radioWvLabelGui = pl.PlayerGui.ChatGUI.LiterallyWavelengthLabel

_controls.CreateConnection("RADIO", "RADIO", _controls.InputTypes["Began"])
_controls.CreateConnection("USE_ITEM", "RADIO", _controls.InputTypes["Hold"])

_valueBinder.Subscribe("RadioTurned", function(turned)
	sending = turned
	if not turned then rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer({}) end
end)

_valueBinder.Subscribe("AdditionalRadio", function(state)
	if state then
		radioWvLabelGui.Wavelength.TextTransparency = 1
		radioWvLabelGui.Visible = true
		flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 1, 0, 0.7)

		task.spawn(function()
			while radioWvLabelGui.Visible do
				local actuallWv = lastCachedWavelength:gsub("%.", "") + math.random(-200, 200)
				actuallWv = tostring(actuallWv)
				actuallWv = actuallWv:sub(1, #actuallWv - 3).. ".".. actuallWv:sub(#actuallWv - 2)

				radioWvLabelGui.Wavelength.Text = actuallWv
				task.wait(0.1)
			end
		end)
	else
		flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 0, 1, 0.7)
		task.delay(0.7, function()
			radioWvLabelGui.Visible = false
			radioWvLabelGui.Wavelength.TextTransparency = 0
		end)
	end
end)

_valueBinder.Subscribe("RadioPulledOut", function()
	radioWvLabelGui.Wavelength.TextTransparency = 1
	radioWvLabelGui.Visible = true

	flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 1, 0, 0.7)

	task.spawn(function()
		while radioWvLabelGui.Visible do
			local actuallWv = lastCachedWavelength:gsub("%.", "") + math.random(-200, 200)
			actuallWv = tostring(actuallWv)
			actuallWv = actuallWv:sub(1, #actuallWv - 3).. ".".. actuallWv:sub(#actuallWv - 2)

			radioWvLabelGui.Wavelength.Text = actuallWv
			task.wait(0.1)
		end
	end)

	_controls.CreateConnection("DISCARD", "RADIO", _controls.InputTypes["Began"])
	_controls.CreateConnection("THROW", "RADIO", _controls.InputTypes["HoldRelease"], 0.4, function()
		if _checker.IsBlockedExceptBatch(nil, 2, {"RadioPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(nil, "RadioPulledOut") then return end

		task.delay(0.2, function()
			if not _checker.HasBlock(nil, "Discarding") then
				_checker.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)
				_checker.AddBlock(nil, "BodyAim", 0, "CLIENT", false)
			end
		end)

		local startTime = tick()
		local duration = 0.4
		local appliedOffset = 0
		local connection
		connection = rns.Heartbeat:Connect(function()
			local elapsed = tick() - startTime
			local t = math.clamp(elapsed / duration, 0, 1)
			local targetOffset = math.lerp(0, 1, t)
			local deltaOffset = targetOffset - appliedOffset
			camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(deltaOffset), math.random(-0.5, 0.5), math.random(-0.5, 0.5))
			appliedOffset = targetOffset
			if t >= 1 then
				connection:Disconnect()
			end
		end)

		_camera.new(1.5, 0.3, TweenInfo.new(0.4)):Play()
	end, function()
		_checker.RemoveBlock(nil, "AimingAnimationRight")
		_checker.RemoveBlock(nil, "BodyAim")
	end)

	_controls.CreateConnection("ALT_INTERACT", "RADIO", _controls.InputTypes["Began"])
	_controls.CreateConnection("INTERACT", "RADIO", _controls.InputTypes["Hold"], 0, nil, function()
		if knobAnim then knobAnim:Stop(0.24) end
		knobAnim = nil
	end)
end)

local radioWvGui = pl.PlayerGui.ChatGUI.RadioWavelength

local mousefwConnect;
local mousebwConnect;

local changing = false
_valueBinder.Subscribe("RadioPulledBack", function()
	flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 0, 1, 0.7)
	task.delay(0.5, function()
		radioWvLabelGui.Visible = false
		radioWvLabelGui.Wavelength.TextTransparency = 0
	end)

	_controls.ClearUpConnectsByOwner("RADIO")

	_controls.CreateConnection("RADIO", "RADIO", _controls.InputTypes["Began"])
	_controls.CreateConnection("USE_ITEM", "RADIO", _controls.InputTypes["Hold"])
end)

_valueBinder.Subscribe("RadioThrownOut", function(walkieTalkie, throwStrength)
	_controls.ClearUpConnectsByOwner("RADIO")

	local char = pl.Character

	char["Torso"].WalkieTalkie.Part1 = nil
	char["Torso"].WalkieTalkie.Enabled = false
	char["Right Arm"].WalkieTalkie.Part1 = nil
	char["Right Arm"].WalkieTalkie.Enabled = false
	char["Left Arm"].WalkieTalkie.Part1 = nil
	char["Left Arm"].WalkieTalkie.Enabled = false

	if throwStrength >= 0.38 then
		walkieTalkie:ApplyImpulse(
			((pl.Character.HumanoidRootPart.CFrame.LookVector * 17 * throwStrength)
			+ Vector3.new(0, 8 * throwStrength, 0)) * 3)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.UpVector * 24)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.RightVector * 9)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.LookVector * 9)
	else
		walkieTalkie:ApplyImpulse(
			((pl.Character.HumanoidRootPart.CFrame.LookVector * 15 * throwStrength)
			+ Vector3.new(0, 12 * throwStrength, 0)) * 2)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.UpVector * 6)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.RightVector * 6)
		walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.LookVector * 6)
	end

	local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(2, 6, 0.1, 0.5, Vector3.new(0.2, 0.2, 0.2), Vector3.new(0.6, 1.5, 0.6))

	local startTime = tick()
	local duration = 0.15
	local appliedOffset = 0
	local connection
	connection = rns.Heartbeat:Connect(function()
		local elapsed = tick() - startTime
		local t = math.clamp(elapsed / duration, 0, 1)
		local targetOffset = math.lerp(0, -6, t)
		local deltaOffset = targetOffset - appliedOffset
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(deltaOffset), math.random(-0.5, 0.5), math.random(-0.5, 0.5))
		appliedOffset = targetOffset
		if t >= 1 then
			connection:Disconnect()
		end
	end)

	_checker.RemoveBlock(nil, "AimingAnimationRight")
	_checker.RemoveBlock(nil, "BodyAim")

	flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 0, 1, 0.7)
	task.delay(0.5, function()
		radioWvLabelGui.Visible = false
		radioWvLabelGui.Wavelength.TextTransparency = 0
	end)
end)

_valueBinder.Subscribe("RadioDiscarded", function(radio)
	_controls.ClearUpConnectsByOwner("RADIO")

	local char = pl.Character

	char["Torso"].WalkieTalkie.Part1 = nil
	char["Torso"].WalkieTalkie.Enabled = false
	char["Right Arm"].WalkieTalkie.Part1 = nil
	char["Right Arm"].WalkieTalkie.Enabled = false
	char["Left Arm"].WalkieTalkie.Part1 = nil
	char["Left Arm"].WalkieTalkie.Enabled = false

	radio:ApplyImpulse(char.HumanoidRootPart.CFrame.LookVector * -15 + Vector3.new(0, 6, 0))

    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(1.2, 4, 0.1, 0.5, Vector3.new(0.1, 0.1, 0.1), Vector3.new(0.3, 1, 0.3))

	flickerLerp(radioWvLabelGui.Wavelength, "TextTransparency", 0, 1, 0.7)
	task.delay(0.5, function()
		radioWvLabelGui.Visible = false
		radioWvLabelGui.Wavelength.TextTransparency = 0
	end)

	if mousefwConnect then mousefwConnect:Disconnect() end
	if mousebwConnect then mousebwConnect:Disconnect() end

	task.spawn(function()
		ts:Create(radioWvLabelGui.Wavelength, TweenInfo.new(0.7), { Position = UDim2.fromScale(-0.261, 0.826) }):Play()

		for _, v in pairs(radioWvGui:GetDescendants()) do
			if v.Name == "UIListLayout" then continue end

			if v:IsA("Frame") then
				flickerLerp(v, "BackgroundTransparency", v.BackgroundTransparency, 1, 0.7)
			elseif v:IsA("TextLabel") then
				flickerLerp(v, "TextTransparency", v.TextTransparency, 1, 0.7)
			elseif v:IsA("UIStroke") then
				flickerLerp(v, "Transparency", v.Transparency, 1, 0.7)
			end
		end

		task.wait(0.7)

		radioWvGui.Visible = false
	end)

	task.delay(0.47, function() changing = false end)

	return lastCachedWavelength
end)

_valueBinder.Subscribe("RadioPickedUp", function()
	_controls.CreateConnection("RADIO", "RADIO", _controls.InputTypes["Began"])
	_controls.CreateConnection("USE_ITEM", "RADIO", _controls.InputTypes["Hold"])
end)

local mouseSensitivityWv = 800
local minWv = 30000
local maxWv = 220000
-- don't worry, these are also capped on the server
-- THOUGH ARE NOT synchronised
-- TODO: shared ccvars

local function playKnobAnim(reverse)
	local actualWavelength = lastCachedWavelength:gsub("%.", "")
	if actualWavelength == tostring(minWv) or actualWavelength == tostring(maxWv) then return end

	if not knobAnim then
		knobAnim = _animation.new(_animList.GetAnimation("ChoosingWavelengthActive"), pl.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function() knobAnim = nil end,
			priority = Enum.AnimationPriority.Action3
		})
		knobAnim:Play(0.24, nil, reverse)
	end
end

local baseNoiseLevel = 0.08
_valueBinder.Subscribe("YouCanDoTheWavelengthAnimNow", function(args)
	local wavelength = args.wavelength
	local trackedWavelengths = args.trackedWavelengths

	lastCachedWavelength = wavelength

	local wavelengthToCompare, _ = lastCachedWavelength:gsub("%.", "")
	wavelengthToCompare = tonumber(wavelengthToCompare)

	task.spawn(function()
		ts:Create(radioWvLabelGui.Wavelength, TweenInfo.new(0.7), { Position = UDim2.fromScale(-0.25, 0.94) }):Play()

		local transparencyValues = {}
		for _, v in pairs(radioWvGui:GetDescendants()) do
			if v.Name == "UIListLayout" then continue end

			if v:IsA("Frame") then
				local baseTransparency = v:GetAttribute("BaseTransparency")
				if baseTransparency then transparencyValues[v] = baseTransparency
				else v:SetAttribute("BaseTransparency", v.BackgroundTransparency) transparencyValues[v] = v.BackgroundTransparency end
			elseif v:IsA("TextLabel") then
				local baseTransparency = v:GetAttribute("BaseTransparency")
				if baseTransparency then transparencyValues[v] = baseTransparency
				else v:SetAttribute("BaseTransparency", v.TextTransparency) transparencyValues[v] = v.TextTransparency end
			elseif v:IsA("UIStroke") then
				local baseTransparency = v:GetAttribute("BaseTransparency")
				if baseTransparency then transparencyValues[v] = baseTransparency
				else v:SetAttribute("BaseTransparency", v.Transparency) transparencyValues[v] = v.Transparency end
			end
		end

		radioWvGui.Visible = true
		for i, v in pairs(transparencyValues) do
			if i:IsA("Frame") then
				flickerLerp(i, "BackgroundTransparency", 1, v, 0.7)
			elseif i:IsA("TextLabel") then
				flickerLerp(i, "TextTransparency", 1, v, 0.7)
			elseif i:IsA("UIStroke") then
				flickerLerp(i, "Transparency", 1, v, 0.7)
			end
		end
	end)

	changing = true
	sending = false
	rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer({})

	task.spawn(function()
		while changing do
			local nearbyWavelengths = {}
			local anyWavelengths = false
			for i, v in pairs(trackedWavelengths) do
				local lowerT, upperT = i - v, i + v
				if wavelengthToCompare > lowerT and wavelengthToCompare < upperT then nearbyWavelengths[i] = v anyWavelengths = true end
			end

			for i = -8, 8 do
				local barWv = wavelengthToCompare + i * 500
				local barSize = baseNoiseLevel
				if anyWavelengths then
					for ii, v in pairs(nearbyWavelengths) do
						local lowerT, upperT = ii - v, ii + v
						if barWv < lowerT or barWv > upperT then continue end

						local distanceC = math.abs(barWv - ii)
						local strength = v / distanceC
						barSize = barSize + strength / 30
					end
				end

				barSize = math.clamp(barSize + math.random(-80, 80) / 1000, baseNoiseLevel, 0.97)
				ts:Create(radioWvGui.ActualThings[i], TweenInfo.new(0.47, Enum.EasingStyle.Bounce), { Size = UDim2.fromScale(barSize, 0.055) }):Play()
			end
			task.wait()
		end
	end)

	mousefwConnect = mouse.WheelForward:Connect(function()
		local actualWavelength = lastCachedWavelength:gsub("%.", "")
		actualWavelength = math.clamp(actualWavelength + mouseSensitivityWv + math.random(-200, 200), minWv, maxWv)
		wavelengthToCompare = actualWavelength
		actualWavelength = tostring(actualWavelength)
		lastCachedWavelength = actualWavelength:sub(1, #actualWavelength - 3).. ".".. actualWavelength:sub(#actualWavelength - 2)

		playKnobAnim()
	end)

	mousebwConnect = mouse.WheelBackward:Connect(function()
		local actualWavelength = lastCachedWavelength:gsub("%.", "")
		actualWavelength = math.clamp(actualWavelength - mouseSensitivityWv - math.random(-200, 200), minWv, maxWv)
		wavelengthToCompare = actualWavelength
		actualWavelength = tostring(actualWavelength)
		lastCachedWavelength = actualWavelength:sub(1, #actualWavelength - 3).. ".".. actualWavelength:sub(#actualWavelength - 2)

		playKnobAnim(true)
	end)
end)

rs.RemoteEvents.Radio.ChangeWavelengthEvent.OnClientInvoke = function()
	mousefwConnect:Disconnect()
	mousebwConnect:Disconnect()

	task.spawn(function()
		ts:Create(radioWvLabelGui.Wavelength, TweenInfo.new(0.7), { Position = UDim2.fromScale(-0.261, 0.83) }):Play()

		for _, v in pairs(radioWvGui:GetDescendants()) do
			if v.Name == "UIListLayout" then continue end

			if v:IsA("Frame") then
				flickerLerp(v, "BackgroundTransparency", v.BackgroundTransparency, 1, 0.7)
			elseif v:IsA("TextLabel") then
				flickerLerp(v, "TextTransparency", v.TextTransparency, 1, 0.7)
			elseif v:IsA("UIStroke") then
				flickerLerp(v, "Transparency", v.Transparency, 1, 0.7)
			end
		end

		task.wait(0.7)

		radioWvGui.Visible = false
	end)

	task.delay(0.47, function() changing = false sending = true end)

	return lastCachedWavelength
end

local currentVaultIdle = nil
_valueBinder.Subscribe("Vaulting", function()
    if not _checker.HasBlock(nil, "RadioPulledOut") then return end
    currentVaultIdle = _animation.new(_animList.GetAnimation("WalkieTalkieVaultIdle"), pl.Character.Humanoid.Animator, {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.8)
end)

_valueBinder.Subscribe("VaultOver", function()
    task.wait(1.4)
    if currentVaultIdle then currentVaultIdle:Stop(0.6) end
end)

_valueBinder.Subscribe("RunVaultConfirmed", function(animName)
    if table.find(animName, "RollOver") then return end
   	if not _checker.HasBlock(nil, "RadioPulledOut") then return end

    currentVaultIdle = _animation.new(_animList.GetAnimation("WalkieTalkieVaultIdle"), pl.Character.Humanoid.Animator {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.4)
end)

_valueBinder.Subscribe("RunVaultOver", function()
    task.wait(0.4)
    if currentVaultIdle then currentVaultIdle:Stop(0.3) end
end)

local activeNearestMessages = {}
local activeRadioMessages = {}
local messages = {}

local function cleanUp(messageSize)
	if #messages + messageSize > 10 - _chat.AdditionalSlots then
		repeat
			messages[1]:dispose()
			table.remove(messages, 1)
		until #messages + messageSize < 10 - _chat.AdditionalSlots
	end
end

rs.RemoteEvents.Radio.ChatMessageSentEvent.OnClientEvent:Connect(function(sender, messageText, nearestChat, yelling)
	if nearestChat then
		local style = "Nearest"
		if yelling then style = style.. "Yell" end

		if activeNearestMessages[sender] then
			local msg = activeNearestMessages[sender]

			local remainingSpace = 90 - #msg.message
			local actualText = messageText:sub(1, remainingSpace)

			msg:stop()

			msg:newText(actualText, #actualText * 0.09)
			msg:play(style, function() activeNearestMessages[sender] = nil end, function() table.remove(messages, table.find(messages, msg)) end)

			local textSize = tes:GetTextSize(messageText, msg.labelInstance.Message.TextSize,
			msg.labelInstance.Message.Font, msg.labelInstance.Message.AbsoluteSize)

			if textSize.X > msg.labelInstance.Message.AbsoluteSize.X
			or textSize.Y > msg.labelInstance.Message.AbsoluteSize.Y then cleanUp(1) end

		else
			local msg = _chat.new(messageText, #messageText * 0.08)
			activeNearestMessages[sender] = msg

			msg:play(style, function() activeNearestMessages[sender] = nil end, function() table.remove(messages, table.find(messages, msg)) end)

			local textSize = tes:GetTextSize(messageText, msg.labelInstance.Message.TextSize,
			msg.labelInstance.Message.Font, msg.labelInstance.Message.AbsoluteSize)

			if textSize.X > msg.labelInstance.Message.AbsoluteSize.X
			or textSize.Y > msg.labelInstance.Message.AbsoluteSize.Y then cleanUp(1) else cleanUp(2) end

			table.insert(messages, msg)

		end

	else
		local style = "Radio"
		if yelling then style = style.. "Yell" end

		if activeRadioMessages[sender] then
			local msg = activeRadioMessages[sender]

			local remainingSpace = 90 - #msg.message
			local actualText = messageText:sub(1, remainingSpace)

			msg:stop()

			msg:newText(actualText, #actualText * 0.09)
			msg:play(style, function() activeRadioMessages[sender] = nil end, function() table.remove(messages, table.find(messages, msg)) end)

			local textSize = tes:GetTextSize(messageText, msg.labelInstance.Message.TextSize,
			msg.labelInstance.Message.Font, msg.labelInstance.Message.AbsoluteSize)

			if textSize.X > msg.labelInstance.Message.AbsoluteSize.X
			or textSize.Y > msg.labelInstance.Message.AbsoluteSize.Y then cleanUp(1) end

		else
			local msg = _chat.new(messageText, #messageText * 0.07)
			activeRadioMessages[sender] = msg

			msg:play(style, function() activeRadioMessages[sender] = nil end)

			local textSize = tes:GetTextSize(messageText, msg.labelInstance.Message.TextSize, 
			msg.labelInstance.Message.Font, msg.labelInstance.Message.AbsoluteSize)

			if textSize.X > msg.labelInstance.Message.AbsoluteSize.X 
			or textSize.Y > msg.labelInstance.Message.AbsoluteSize.Y then cleanUp(1) else cleanUp(2) end

			table.insert(messages, msg)

		end

	end
end)

rs.RemoteEvents.Radio.ChatMessageBrokenEvent.OnClientEvent:Connect(function(sender)
	if activeNearestMessages[sender] then activeNearestMessages[sender]:stop() end
	if activeRadioMessages[sender] then activeRadioMessages[sender]:stop() end
end)

local oldSoundsCount = 0
for _, v in pairs(workspace:GetDescendants()) do
	if not v:IsA("Sound") then continue end
	local dist = pl:DistanceFromCharacter(v.Parent.Position)

	if dist < 70 then
		table.insert(retranslatedSounds, v)
	else table.insert(targettedSounds, v) end
end

local soundFolderNames = {"RadioSounds"}
workspace.DescendantAdded:Connect(function(child)
	if not child:IsA("Sound") or not child.Parent then return end
	if table.find(soundFolderNames, child.Parent.Name) then return end

	local dist = pl:DistanceFromCharacter(child.Parent.Position)
	if dist < 70 then
		table.insert(retranslatedSounds, child)
	else table.insert(targettedSounds, child) end
end)

workspace.DescendantRemoving:Connect(function(child)
	if not child:IsA("Sound") then return end

	local posR = table.find(retranslatedSounds, child)
	if posR then table.remove(retranslatedSounds, posR) end

	local posT = table.find(targettedSounds, child)
	if posT then table.remove(targettedSounds, posT) end
end)

rns.Heartbeat:Connect(function(deltaTime)
	if not pl.Character then return end

	local walkieTalkie = pl.Character:FindFirstChild("WalkieTalkie")
	if not walkieTalkie then return end

	for i, v in ipairs(retranslatedSounds) do
		local dist = (walkieTalkie.Position - v:FindFirstAncestorWhichIsA("BasePart").Position).Magnitude
		if dist > 50 then
			table.remove(retranslatedSounds, i)
			table.insert(targettedSounds, v)
		end
	end

	for i, v in ipairs(targettedSounds) do
		local dist = (walkieTalkie.Position - v:FindFirstAncestorWhichIsA("BasePart").Position).Magnitude
		if dist < 50 then
			table.remove(targettedSounds, i)
			table.insert(retranslatedSounds, v)
		end
	end

	if sending and (oldSoundsCount ~= #retranslatedSounds) then
		rs.RemoteEvents.Radio.UpdateRetranslatedSounds:FireServer(retranslatedSounds)
		oldSoundsCount = #retranslatedSounds
	end
end)

