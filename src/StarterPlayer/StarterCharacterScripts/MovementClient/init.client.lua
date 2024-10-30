local player = game.Players.LocalPlayer
local char = player.Character

local humanoid = char:WaitForChild("Humanoid")
local HumanoidRootPart = char:WaitForChild("HumanoidRootPart")
local Lighting = game:GetService("Lighting")

local RunService = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local gs = game:GetService("GuiService")
local ts = game:GetService("TweenService")

local _shake = require(rs.CameraShake)

local _camera = require(script:WaitForChild("CameraManager"))
local _ctask = nil

local bobblespeed = .40
local stamina = player:WaitForChild("Stamina")

local cursorClones = {}

local fuckTheseAccessories = 
	{Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, 
	Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash}

local aimingAnimations = {
	"rbxassetid://16643661830", --! DC-17
	"rbxassetid://16762299008",
	"rbxassetid://74626129174843",
	"rbxassetid://18972202192",
	"rbxassetid://92010535223098", --! MKAR-35
	"rbxassetid://89719349691475",
	"rbxassetid://131240619909074",
	"rbxassetid://125151025147878",
	"rbxassetid://107022745658541",
	"rbxassetid://122728292859996", 
	"rbxassetid://80395800363847"
}

local animateHandToo = {
	"rbxassetid://89588242489655",
	"rbxassetid://87486688350180"
}

local interactingAnimations = {
	"rbxassetid://18391608545"
}

local camera = workspace.CurrentCamera

local cameraRate = .4
local rate = .005
local runEffectsRate = 3

local clonesCount = 3

local lastUpdateCamera = 0
local lastUpdate = 0
local lastUpdateRunEffects = 0

local turn = 0

local mouse = player:GetMouse()

local gui = player.PlayerGui.MouseGUI
local cursor = gui:WaitForChild("Cursor")

local aiming = false
local interacting = false
local animatingHandToo = false

local interactionInterestPos = nil

uis.MouseIconEnabled = false
for _, v in char:GetDescendants() do
	if v:IsA("BasePart") then
		if v.Name == "Head" or 
			(v.Parent:IsA("Accessory") and table.find(fuckTheseAccessories, v.Parent.AccessoryType) ~= nil) then continue end

		v:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
			v.LocalTransparencyModifier = v.Transparency
		end)

		v.LocalTransparencyModifier = v.Transparency
	end
end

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

local function GetInput(action) 
	return rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke(action)
end
uis.InputBegan:Connect(function(input)
	if input.KeyCode == GetInput("SPRINT") or 
		(input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("SPRINT") == Enum.KeyCode.MouseMiddleButton) and humanoid.MoveDirection.Magnitude > 0 then
		for _, v in humanoid.Animator:GetPlayingAnimationTracks() do
			if table.find(aimingAnimations, v.Animation.AnimationId) or table.find(interactingAnimations, v.Animation.AnimationId) then return end
		end
		rs.RemoteEvents.Movement.SprintEvent:FireServer("Began")
	end
end)

uis.InputEnded:Connect(function(input)
	if input.KeyCode == GetInput("SPRINT") or (input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("SPRINT") == Enum.KeyCode.MouseMiddleButton) then
		rs.RemoteEvents.Movement.SprintEvent:FireServer("Ended")
	end
end)

humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	if humanoid.WalkSpeed > 16 then
		bobblespeed = .80

		_ctask = _camera.new(-7, 3600, TweenInfo.new(2.4, Enum.EasingStyle.Exponential))
		_ctask:Play()
	elseif humanoid.WalkSpeed <= 4 then
		bobblespeed = 0

		if _ctask ~= nil then
			_ctask:ModifyTweenInfo(TweenInfo.new(1.4, Enum.EasingStyle.Exponential))
			_ctask:Stop()
		end
	else
		bobblespeed = .40

		if _ctask ~= nil then
			_ctask:ModifyTweenInfo(TweenInfo.new(1.4, Enum.EasingStyle.Exponential))
			_ctask:Stop()
		end
	end
end)

rs.RemoteEvents.Inventory.InteractionInterestUpdate.OnClientEvent:Connect(function(pos) interactionInterestPos = pos end)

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

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {char}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local result = 
		workspace:Raycast(char.Head.Position, ((char.Head.CFrame + char.Head.CFrame.LookVector * 2) - char.Head.Position).Position.Unit, rayParams)

	if result then
		char.Humanoid.CameraOffset = Vector3.new(0, 0, -(char.Head.Position - result.Position).Magnitude)
	else
		char.Humanoid.CameraOffset = Vector3.new(0, 0, -1)
	end
	
	turn = Lerp(turn, math.clamp(mouseDelta.X, -6, 6), (6 * step))
	camera.CFrame = camera.CFrame * CFrame.Angles(0, 0, math.rad(turn))

	ts:Create(cursor.Crosshair, TweenInfo.new(0.2), { Rotation = turn * 2.7 }):Play()

	if turn < 0 then Lighting.TurnBlur.Size = turn * -2.1
	else Lighting.TurnBlur.Size = turn * 2.1 end
	
	if neck then
		local camDirection = HumanoidRootPart.CFrame:ToObjectSpace(camera.CFrame).LookVector

		local changeValue = nil
		if humanoid.WalkSpeed == 0 and player.InHand:FindFirstChildOfClass("Model") then
			changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi) 
			* CFrame.Angles(-math.asin(camDirection.Y), 0, -math.asin(camDirection.X))

		elseif humanoid.WalkSpeed == 0 and not player.InHand:FindFirstChildOfClass("Model") then
			changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi, 0, math.pi) 
			* CFrame.Angles(math.clamp(-math.asin(camDirection.Y) + math.rad(-140), -1.8, -1), 0, math.clamp(math.rad(37) - math.asin(camDirection.X), 0, 0.7))
			
		else
			changeValue = CFrame.new(0, neck.C0.Y, 0) * CFrame.Angles(3 * math.pi/2, 0, math.pi) 
			* CFrame.Angles(0, 0, 0) * CFrame.Angles(-math.asin(camDirection.Y), 0, 0)

			for _, v in humanoid.Animator:GetPlayingAnimationTracks() do
				if table.find(animateHandToo, v.Animation.AnimationId) then
					animatingHandToo = true

					local changeValueL = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(-90), 0) 
						* CFrame.Angles(math.asin(camDirection.X), 0, -math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, math.rad(turn))
					lShoulder.C0 = changeValueL

					rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)
				end
			end

		end

		rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(neck, changeValue, true)

		for _, v in humanoid.Animator:GetPlayingAnimationTracks() do
			if table.find(aimingAnimations, v.Animation.AnimationId) then aiming = true end
			if table.find(interactingAnimations, v.Animation.AnimationId) then interacting = true end 
		end

		if aiming then
			local changeValueL = CFrame.new(lx, ly, lz) * CFrame.Angles(0, math.rad(-90), 0) 
				* CFrame.Angles(math.clamp(math.asin(camDirection.X), -3, 0.02), 0, -math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, math.rad(turn))

			local changeValueR = CFrame.new(rx, ry, rz) * CFrame.Angles(0, math.rad(90), 0)
				* CFrame.Angles(math.asin(camDirection.X), 0, math.asin(camDirection.Y)) * CFrame.Angles(math.rad(turn), 0, -math.rad(turn))
				
			lShoulder.C0 = changeValueL
			rShoulder.C0 = changeValueR

			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, changeValueR, true)
			
		end

		if aiming and gui.Cursor.Crosshair.ImageTransparency ~= 0 then 
			task.spawn(function()
				ts:Create(gui.Cursor.Crosshair, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { ImageTransparency = 0 }):Play()
				ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Thickness = 0 }):Play()
			end)

		else
			task.spawn(function()
				task.wait(2)
				ts:Create(gui.Cursor.Crosshair, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { ImageTransparency = 1 }):Play()
				ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Thickness = 3 }):Play()
			end)

		end	

		if interacting then
			local interactDirection = HumanoidRootPart.CFrame:ToObjectSpace(CFrame.new(interactionInterestPos)).LookVector
            local changeValueL = (CFrame.new(lx, ly, lz) + HumanoidRootPart.CFrame.RightVector * 0.3) * CFrame.Angles(0, math.rad(-90), 0) 
				* CFrame.Angles(math.asin(interactDirection.X), 0, math.asin(interactDirection.Y))

			lShoulder.C0 = changeValueL
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, changeValueL, true)

		end

		if aiming == false and interacting == false and animatingHandToo == false then
			ts:Create(lShoulder, TweenInfo.new(0.13, Enum.EasingStyle.Linear), { C0 = origLC0 }):Play()
			ts:Create(rShoulder, TweenInfo.new(0.13, Enum.EasingStyle.Linear), { C0 = origRC0 }):Play()

			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(lShoulder, origLC0, true)
			rs.RemoteEvents.Movement.PlayerCameraUpdateEvent:FireServer(rShoulder, origRC0, true)
		end

		animatingHandToo = false
		aiming = false
		interacting = false

		local currentTime = tick()
		if humanoid.MoveDirection.Magnitude > 0 and humanoid.Health > 0 then
			local bobbleX = math.cos(currentTime * 10) * bobblespeed
			local bobbleY = math.abs(math.sin(currentTime * 10)) * bobblespeed
	
			local bobble = Vector3.new(bobbleX, bobbleY, 0)
	
			humanoid.CameraOffset = humanoid.CameraOffset:lerp(bobble, .45)
		else
			humanoid.CameraOffset = humanoid.CameraOffset * .65
		end
	end
end)

rs.RemoteEvents.Weapons.GunUIUpdate.OnClientEvent:Connect(function(guiState, value)
	if guiState.Name == "JammedState" then
		if value then gui.Cursor.Crosshair.ImageColor3 = Color3.fromRGB(90, 0, 0)	
		else gui.Cursor.Crosshair.ImageColor3 = Color3.fromRGB(210, 210, 210) end
	end
end)

mouse.Button1Down:Connect(function()
	ts:Create(gui.Cursor, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { BackgroundColor3 = Color3.fromRGB(90, 0, 0) }):Play()
	ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.34, Enum.EasingStyle.Quint), { Thickness = 0 }):Play()
end)

mouse.Button1Up:Connect(function()
	ts:Create(gui.Cursor, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { BackgroundColor3 = Color3.fromRGB(90, 90, 90) }):Play()
	ts:Create(gui.Cursor.Stroke.UIStroke, TweenInfo.new(0.8, Enum.EasingStyle.Quint), { Thickness = 3 }):Play()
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
			clone.BackgroundColor3 = Color3.fromRGB(180, 33, 0):Lerp(Color3.fromRGB(62, 62, 62), i * 0.09)
			
			clone.ZIndex -= 1
			clone.BackgroundTransparency += 0.016
			clone.Size -= UDim2.fromOffset(1, 1)
		end
		
		local newClone = cursor:Clone()
		newClone.ZIndex = clonesCount - 1
		newClone.BackgroundTransparency = 0.45
		newClone.Parent = gui
		newClone.Crosshair:Destroy()
		newClone.Name = "CursorFade"
		
		table.insert(cursorClones, 1, newClone)
	end
	
	if now - lastUpdateCamera >= cameraRate then
		if humanoid.MoveDirection.Magnitude > 0 and humanoid.WalkSpeed > 0 then
			lastUpdateCamera = now

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)

			cs:Start()
			if humanoid.WalkSpeed > 16 then
				cs:ShakeOnce(1.7, 3, 0.07, 0.17, Vector3.new(0.5, 0, 0.5), Vector3.new(1.7, 0, 1.7))
			else
				cs:ShakeOnce(1, 2, 0.14, 0.26, Vector3.new(0.4, 0, 0.4), Vector3.new(1, 0, 1))
			end
		end
	end

	if now - lastUpdateRunEffects >= runEffectsRate then
		lastUpdateRunEffects = now

		local RunBlur = game:GetService("Lighting").RunBlur
		local ColorCorrection = game:GetService("Lighting").RunCorrectionEffects

		local panicEffectGui = player.PlayerGui.PanicEffect

		local panicEffectVert = panicEffectGui.PanicEffectVertical
		local panicEffectHorz = panicEffectGui.PanicEffectHorizontal

		local effectTask = nil
		if stamina.Value < 500 then
			if effectTask ~= nil then
				task.cancel(effectTask)
			end

			effectTask = task.spawn(function()
				ts:Create(panicEffectVert, TweenInfo.new(1.8), { ImageTransparency = 0 }):Play()
				ts:Create(panicEffectHorz, TweenInfo.new(1.8), { ImageTransparency = 0 }):Play()

				ts:Create(ColorCorrection, TweenInfo.new(1.8), { Contrast = 0.4, Saturation = 0.4 }):Play()

				ts:Create(RunBlur, TweenInfo.new(1.8), { Size = 32 }):Play()

			end)

		elseif stamina.Value > 500 then
			if effectTask ~= nil then
				task.wait(2)
				task.cancel(effectTask)
			end

			task.wait(2)

			effectTask = task.spawn(function()
				ts:Create(panicEffectVert, TweenInfo.new(3), { ImageTransparency = 1 }):Play()
				ts:Create(panicEffectHorz, TweenInfo.new(3), { ImageTransparency = 1 }):Play()

				ts:Create(ColorCorrection, TweenInfo.new(3), { Contrast = 0, Saturation = 0}):Play()

				ts:Create(RunBlur, TweenInfo.new(4), { Size = 0 }):Play()
			end)
		end
	end
end)