local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local _animate = require(rs.AnimatingModule)

local player = pls.LocalPlayer
local char = player.Character

local mouse = player:GetMouse()

local camera = workspace.CurrentCamera

local tool = script.Parent
local cameraTool = tool:WaitForChild("Camera")

local maxDegree = math.rad(24)

for _, v in char:FindFirstChildOfClass("Humanoid").Animator:GetPlayingAnimationTracks() do
	if v.Animation.AnimationId == "rbxassetid://18189557586" then return end
end

local screenGui = Instance.new("ScreenGui", player.PlayerGui)
local testFrame = Instance.new("TextButton", screenGui)
testFrame.TextTransparency = 1
testFrame.BackgroundTransparency = 1
testFrame.Modal = true
testFrame.Active = false

tool.Grip = CFrame.new(-0.83, 0.134, 0.932) * CFrame.Angles(math.rad(43.079), math.rad(-10.489), math.rad(-159.247))

local idle = _animate.new("rbxassetid://18215446273", char:FindFirstChildOfClass("Humanoid").Animator, { speed = 0.7, looped = true })
idle:Play(0.4)

mouse.Button1Down:Connect(function()
	ts:Create(camera, TweenInfo.new(0.8, Enum.EasingStyle.Circular), { FieldOfView = 28 }):Play()
end)

mouse.Button1Up:Connect(function()
	ts:Create(camera, TweenInfo.new(0.8, Enum.EasingStyle.Circular), { FieldOfView = 70 }):Play()
end)

task.wait(1.4)

rs.RemoteEvents.Inventory.ClientBindables.PDAPullOut:Fire(player)
camera.CameraType = Enum.CameraType.Scriptable

local first = true
local accumulated = 0

ts:Create(char["Right Arm"], TweenInfo.new(0.9, Enum.EasingStyle.Quint), { Transparency = 0.75 }):Play()
ts:Create(char["Left Arm"], TweenInfo.new(0.9, Enum.EasingStyle.Quint), { Transparency = 0.75 }):Play()

char.Humanoid.AutoRotate = false
local connection = nil
connection = rns.RenderStepped:Connect(function(delta)
	local mp = Vector2.new(mouse.X, mouse.Y)
	local centre = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local difference = mp - centre

	local outcome = 
		Vector2.new((difference.Y / centre.Y) * maxDegree, (difference.X / centre.X) * maxDegree)

	if first then 
		if accumulated == 0 then ts:Create(camera, TweenInfo.new(0.6), { CFrame = cameraTool.CFrame * CFrame.Angles(-outcome.X, -outcome.Y, 0) }):Play() end
		accumulated += delta
		
		if accumulated >= 0.5 then first = false end
	else 
		ts:Create(camera, TweenInfo.new(0.1), { CFrame = cameraTool.CFrame * CFrame.Angles(-outcome.X, -outcome.Y, 0) }):Play() 
	end

	if screenGui:FindFirstChild("TextLabel") then screenGui.TextLabel.Position = UDim2.fromOffset(mouse.X, mouse.Y) end
end)

task.wait(1.8)

idle:Pause()

local callback = Instance.new("BindableEvent")

_animate.new("rbxassetid://18219606919", char:FindFirstChildOfClass("Humanoid").Animator, { speed = 1.4 }):Play(0)
local page = _animate.new("rbxassetid://18220577617", tool.Notebook.AnimationController.Animator, { 
	speed = 0.7, eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "DasEnde", pauseOnTrigger = true })
page:Play(0.1)

task.delay(2, function() idle:Resume(1) end)

local msg = Instance.new("TextLabel", screenGui)
msg.BackgroundTransparency = 1
msg.Size = UDim2.fromScale(0.1, 0.035)
msg.Position = UDim2.fromOffset(mouse.X, mouse.Y)
msg.Text = "[ Q TO LEAVE ]"
msg.TextColor3 = Color3.fromRGB(50, 75, 200)
msg.TextScaled = true
msg.TextStrokeTransparency = 0.7

task.delay(4, function() 
	ts:Create(msg, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play() 
	task.wait(1.2)
	if screenGui:FindFirstChild("TextLabel") then msg:Destroy() end
end)

task.wait(1.8)

UserInputService.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent then return end

	local done = false
	if input.KeyCode == Enum.KeyCode.Q then
		if done then return end
		done = true

		ts:Create(char["Right Arm"], TweenInfo.new(0.9, Enum.EasingStyle.Quint), { Transparency = 0 }):Play()
        ts:Create(char["Left Arm"], TweenInfo.new(0.9, Enum.EasingStyle.Quint), { Transparency = 0 }):Play()

		idle:Stop(2)

		_animate.new("rbxassetid://18258339301", char:FindFirstChildOfClass("Humanoid").Animator, { 
			speed = 1.24, eventCallback = _animate.AnimationEvents.Stopped, callbackEvent = callback }):Play(0)
		page:ChangeSpeed(-0.7)

		connection:Disconnect()

		ts:Create(camera, TweenInfo.new(0.6), { CFrame = char.Head.CFrame }):Play()
		task.delay(0.7, function() camera.CameraType = Enum.CameraType.Custom end)

		callback.Event:Once(function()
			task.wait(0.2)
			screenGui:Destroy()
	
			rs.RemoteEvents.Inventory.ClientBindables.PDAPullOut:Fire(player)
			rs.ItemInfo["DC-17Manual"].UnfreezeMePlease:FireServer()
	
			char.Humanoid.AutoRotate = true
			char.Humanoid:UnequipTools()

			ts:Create(camera, TweenInfo.new(0.8, Enum.EasingStyle.Circular), { FieldOfView = 70 }):Play()
			tool:Destroy()
		end)
	end
end)
