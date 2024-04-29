local player = game.Players.LocalPlayer
local char = nil

repeat char = player.Character task.wait()
until char ~= nil

local humanoid = char:WaitForChild("Humanoid")
local HumanoidRootPart = char:WaitForChild("HumanoidRootPart")

local RunService = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local gs = game:GetService("GuiService")
local ts = game:GetService("TweenService")

local bobblespeed = .40
local stamina = player:WaitForChild("Stamina")

local currentFades = {}
local cursorClones = {}

local fuckTheseAccessories = 
	{Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, 
	Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash}

local camera = workspace.CurrentCamera

local rate = .01
local runEffectsRate = 3
local clonesCount = 12

local lastUpdate = 0
local lastUpdateRunEffects = 0

local turn = 0

local mouse = player:GetMouse()

local aiming = false
local PDA = false

local softblock = false

local gui = player.PlayerGui.MouseGUI
local cursor = gui:WaitForChild("Cursor")

uis.MouseIconEnabled = false

rs.RemoteEvents.Death.CharacterLoadedFirstTime.OnClientEvent:Connect(function()
	local character = player.Character
	for _, v in character:GetDescendants() do
		if v:IsA("BasePart") then
			if v.Name == "Head" or 
				(v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then continue end

			v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
				v.LocalTransparencyModifier = v.Transparency
			end)

			v.LocalTransparencyModifier = v.Transparency
		end
	end
end)

player.CharacterAppearanceLoaded:Connect(function(character)
	for _, v in character:GetDescendants() do
		if v:IsA("BasePart") then
			if v.Name == "Head" or 
				(v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then continue end

			v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
				v.LocalTransparencyModifier = v.Transparency
			end)

			v.LocalTransparencyModifier = v.Transparency
		end
	end
end)

char.DescendantAdded:Connect(function(v)
	if v:IsA("BasePart") then
		if v.Name == "Head" or 
			(v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then return end

		v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
			v.LocalTransparencyModifier = v.Transparency
		end)

		v.LocalTransparencyModifier = v.Transparency
	end
end)

local function GenerateName(NumberMin, NumberMax, Name)
	local rndnumber = math.random(NumberMin, NumberMax)
	local ToFind = Name.. rndnumber
	
	return ToFind
end

local function FadeCamera(FadeValue, FadeTime)
	if currentFades[FadeValue] then return end
	
	currentFades[FadeValue] = FadeTime
	
	local tween = ts:Create(camera, TweenInfo.new(FadeTime), { FieldOfView = FadeValue})
	
	tween:Play()
	while true do
		if not currentFades[FadeValue] then
			tween:Cancel()
		end
		task.wait()
	end
	
	tween.Completed:Wait()
	
	currentFades[FadeValue] = nil
end

local function UpdateCamera(FadeValue, FadeTime)
	for fade in currentFades do
		currentFades[fade] = nil
	end
	
	FadeCamera(FadeValue, FadeTime)
end

local function PickExhaustedSounds(modifier, minNum, maxNum)
	local soundsTable = {}
	local length = math.random(1, 4)
	
	local sounds = rs:WaitForChild("Sounds").Movement
	for i = 1, length do
		local sound = sounds:FindFirstChild(GenerateName(minNum, maxNum, modifier))
		
		if #soundsTable == 0 then
			soundsTable[sound.Name] = sound
			i += 1
			
		elseif soundsTable[length - 1].Name ~= sound.Name and not sound.Looped then
			soundsTable[sound.Name] = sound
			i += 1
			
		end
	end
	
	return soundsTable
end

uis.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift and humanoid.MoveDirection.Magnitude > 0 then
		rs.RemoteEvents.Movement.SprintEvent:FireServer("Began")
	end
end)

uis.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.LeftShift then
		rs.RemoteEvents.Movement.SprintEvent:FireServer("Ended")
	end
end)

rs.RemoteEvents.Movement.BobbleEvent.OnClientEvent:Connect(function(state)
	if state == "Began" then
		bobblespeed = .80
		
		UpdateCamera(63, 2)
	else
		bobblespeed = .40
		
		UpdateCamera(70, 1.2)
	end
end)

rs.RemoteEvents.Movement.StaminaExhaustion.OnClientEvent:Connect(function(State, state, debounce, debounceTime)
	if not debounce then
		if State == "Early" then
			if state ~= "Ended" then
				FadeCamera(65, 0.4)
			end

			local sounds = PickExhaustedSounds("EarlyExhausted", 1, 9)

			local timeLength = 0
			for sound in sounds do
				timeLength += sounds[sound].TimeLength + 0.5
			end

			rs.RemoteEvents.Movement.StaminaExhaustion:FireServer(nil, true, timeLength)

			for sound in sounds do
				local soundItem = sounds[sound]

				rs.RemoteEvents.Movement.SoundUpdateEvent:FireServer(sound, false)

				task.wait(soundItem.TimeLength + 0.5)
			end

		elseif State == "Late" then
			if state ~= "Ended" then
				FadeCamera(67, 0.4)
			end
			
			local sounds = PickExhaustedSounds("EarlyExhausted", 1, 9)

			local timeLength = 0
			for sound in sounds do
				timeLength += sounds[sound].TimeLength + 0.5
			end

			rs.RemoteEvents.Movement.StaminaExhaustion:FireServer(nil, true, timeLength)

			for sound in sounds do
				local soundItem = sounds[sound]

				rs.RemoteEvents.Movement.SoundUpdateEvent:FireServer(sound, false)

				task.wait(soundItem.TimeLength + 0.5)
			end
		end
	else
		if debounce then
			while debounce do
				if tick() > debounceTime then
					rs.RemoteEvents.Movement.StaminaExhaustion:FireServer(State, false)
				end
				task.wait()
			end
		end
	end
end)

rs.RemoteEvents.Weapons.ClientBindables.AnotherAimingEvent.Event:Connect(function(state)
	aiming = state
end)

rs.RemoteEvents.Death.ClientBindables.PlayerLoading.Event:Connect(function(state)
	rs.RemoteEvents.Movement.StopPlayerFromMoving:FireServer(state)
end)

rs.RemoteEvents.Inventory.ClientBindables.PDAPullOut.Event:Connect(function(pl)
	if pl ~= player then return end

	PDA = not PDA
end)

rs.RemoteEvents.Movement.MessageClientAboutStopping.OnClientEvent:Connect(function(state)
	softblock = state
end)

local neck = char:FindFirstChild("Neck", true)
local lShoulder = char:FindFirstChild("Left Shoulder", true)
local rShoulder = char:FindFirstChild("Right Shoulder", true)

local origLC0 = lShoulder.C0
local origRC0 = rShoulder.C0

local lx, ly, lz = lShoulder.C0.X, lShoulder.C0.Y, lShoulder.C0.Z
local rx, ry, rz = rShoulder.C0.X, rShoulder.C0.Y, rShoulder.C0.Z

local function Lerp(a, b, t)
	return a + (b - a) * t
end

RunService.RenderStepped:Connect(function(step)
	local mouseDelta = uis:GetMouseDelta()
	
	local ray = Ray.new(char.Head.Position, ((char.Head.CFrame + char.Head.CFrame.LookVector * 2) - char.Head.Position).Position.Unit)
	local ignoreList = char:GetChildren()

	local hit, pos = game.Workspace:FindPartOnRayWithIgnoreList(ray, ignoreList)

	if hit then
		char.Humanoid.CameraOffset = Vector3.new(0, 0, -(char.Head.Position - pos).magnitude)
	else
		char.Humanoid.CameraOffset = Vector3.new(0, 0, -1)
	end
	
	turn = Lerp(turn, math.clamp(mouseDelta.X, -6, 6), (6 * step))
	camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, math.rad(turn))

	local currentTime = tick()
	if humanoid.MoveDirection.Magnitude > 0 and humanoid.Health > 0 and softblock == false then
		local bobbleX = math.cos(currentTime * 10) * bobblespeed
		local bobbleY = math.abs(math.sin(currentTime * 10)) * bobblespeed

		local bobble = Vector3.new(bobbleX, bobbleY, 0)

		humanoid.CameraOffset = humanoid.CameraOffset:lerp(bobble, .45)
	else
		humanoid.CameraOffset = humanoid.CameraOffset * .65
	end
	
	if neck then
		local camDirection = HumanoidRootPart.CFrame:ToObjectSpace(camera.CFrame).LookVector

		local changeValue = nil
		if PDA then
			changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi, 0, math.pi) 
			* CFrame.Angles(-math.asin(camDirection.Y) + math.rad(-120), 0, math.rad(37) - math.asin(camDirection.X))
		else
			changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi) 
			* CFrame.Angles(0, 0, 0) * CFrame.Angles(-math.asin(camDirection.Y), 0, 0)
		end
		
		rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(neck, changeValue)
		
		if aiming then
			local changeValueL = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(-90), 0) 
				* CFrame.Angles(math.asin(camDirection.X), 0, -math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, math.rad(turn))

			local changeValueR = CFrame.new(rx, ry, rz) * CFrame.Angles(0, math.rad(90), 0)
				* CFrame.Angles(math.asin(camDirection.X), 0, math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, -math.rad(turn))
			
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL)
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, changeValueR)
			
		elseif (lShoulder.C0 ~= origLC0) and (rShoulder.C0 ~= origRC0) and not aiming then
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, origLC0)
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, origRC0)
			
		end
	end
end)

RunService.PreRender:Connect(function()
	local now = os.clock()
	
	local guiInset = Vector2.zero
	if gui.IgnoreGuiInset then
		guiInset = gs:GetGuiInset()
	end
	
	local mousePos = UDim2.fromOffset(mouse.X + guiInset.X, mouse.Y + guiInset.Y)
	
	cursor.Position = mousePos
	
	if now - lastUpdate >= rate then
		lastUpdate = now
		
		if cursorClones[clonesCount] then
			cursorClones[clonesCount]:Destroy()
			table.remove(cursorClones, clonesCount)
		end
		
		for i, clone in cursorClones do
			clone.BackgroundColor3 = Color3.fromRGB(180, 33, 0):Lerp(Color3.fromRGB(140, 34, 34), i * 0.09)
			
			clone.ZIndex -= 1
			clone.BackgroundTransparency += .07
			clone.Size -= UDim2.fromOffset(1, 1)
		end
		
		local newClone = cursor:Clone()
		newClone.ZIndex = clonesCount - 1
		newClone.BackgroundTransparency = 0.45
		newClone.Parent = gui
		
		table.insert(cursorClones, 1, newClone)
	end
	
	if now - lastUpdateRunEffects >= runEffectsRate then
		local RunBlur = game:GetService("Lighting").RunBlur
		local ColorCorrection = game:GetService("Lighting").RunCorrectionEffects

		local panicEffectGui = player.PlayerGui.PanicEffect

		local panicEffectVert = panicEffectGui.PanicEffectVertical
		local panicEffectHorz = panicEffectGui.PanicEffectHorizontal

		local effectTask = nil
		if stamina.Value < 400 then
			if effectTask ~= nil then
				task.cancel(effectTask)
			end

			effectTask = task.spawn(function()
				ts:Create(panicEffectVert, TweenInfo.new(1.8), { ImageTransparency = 0 }):Play()
				ts:Create(panicEffectHorz, TweenInfo.new(1.8), { ImageTransparency = 0 }):Play()

				ts:Create(ColorCorrection, TweenInfo.new(1.8), { Contrast = 0.4, Saturation = 0.4 }):Play()

				ts:Create(RunBlur, TweenInfo.new(1.8), { Size = 32 }):Play()

			end)

		elseif stamina.Value > 400 then
			if effectTask ~= nil then
				task.wait(0.5)
				task.cancel(effectTask)
			end

			effectTask = task.spawn(function()
				ts:Create(panicEffectVert, TweenInfo.new(3), { ImageTransparency = 1 }):Play()
				ts:Create(panicEffectHorz, TweenInfo.new(3), { ImageTransparency = 1 }):Play()

				ts:Create(ColorCorrection, TweenInfo.new(3), { Contrast = 0, Saturation = 0}):Play()

				ts:Create(RunBlur, TweenInfo.new(4), { Size = 0 }):Play()
			end)
		end
	end
end)