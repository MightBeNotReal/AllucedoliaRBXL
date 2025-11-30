local pls = game:GetService("Players")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _CSNS = require(rs.CSNSModule)

local player = pls.LocalPlayer
local mouse = player:GetMouse()

local gun = script.Parent

local beingInspected = false
local vkeyused = false

local aiming = false

local shootDebounce = 0
local aimingDebounce = 0
local safetyDebounce = 0
local inspectionDebounce = 0
local middleButtonDebounce = 0

local inspectionStop = 0

local accumulatedQ = 0
local connectionQ = nil

local ShootEvent = rs.RemoteEvents.Weapons.CoolShootEvent
local InspectEvent = rs.RemoteEvents.Weapons.FirearmInspect
local gunStateCheck = rs.RemoteEvents.Weapons.GetGunState
local safetyChanged = rs.RemoteEvents.Weapons.WeaponSafetyChanged
local readyingUpGun = rs.RemoteEvents.Weapons.ReadyUpGunEvent
local aimingWeapon = rs.RemoteEvents.Weapons.AimingWeaponEvent
local reloadWeapon = rs.RemoteEvents.Weapons.WeaponReloading
local safetyChangedCl = rs.RemoteEvents.Weapons.ClientBindables.AnotherSafetyEvent

local function GetInput(action) 
	return rs.RemoteEvents.Death.GiveMeKeyQuick:Invoke(action)
end

task.delay(0.4, function()
	local screenGui = Instance.new("ScreenGui", player.PlayerGui)
	local msg = Instance.new("TextLabel", screenGui)
	msg.BackgroundTransparency = 1
	msg.Size = UDim2.fromScale(0.1, 0.035)
	msg.Position = UDim2.fromScale(0.45, 0.6)
	msg.Text = "[ Q TO DISCARD ]"
	msg.TextColor3 = Color3.fromRGB(50, 75, 200)
	msg.TextScaled = true
	msg.TextStrokeTransparency = 0.7

	msg.TextTransparency = 1
	ts:Create(msg, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { TextTransparency = 0 }):Play()

	task.wait(4)

	ts:Create(msg, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play() 
	task.wait(1.2)
	if screenGui:FindFirstChild("TextLabel") then msg:Destroy() end
end)

local IFeelSafe = {
	"I feel safe.",
	"I don't need that.",
	"Why would I do that?",
	"I am not in danger.",
	"I am okay.",
	"I don't want to.",
	"I don't have to.",
	"Why would I need that?",
	"I feel safe.",
	"I don't need that.",
	"Why would I do that?",
	"I am not in danger.",
	"I am okay.",
	"I don't want to.",
	"I don't have to.",
	"Why would I need that?",
	"I feel safe.",
	"I don't need that.",
	"Why would I do that?",
	"I am not in danger.",
	"I am okay.",
	"I don't want to.",
	"I don't have to.",
	"Why would I need that?",
	"Please stop.",
	"We don't need that."
}

uis.InputBegan:Connect(function(input, chat)
	if chat then return end
	
	local key = input.KeyCode
	if key == GetInput("INSPECT") or (input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("INSPECT") == Enum.KeyCode.MouseMiddleButton) then
		if inspectionDebounce > 0 then return end

		beingInspected = not beingInspected
		InspectEvent:FireServer(beingInspected, gun)

		inspectionDebounce = 1.6

		local oldInspect = beingInspected
		task.delay(0.4, function()
			for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
				if v.Animation.AnimationId == "rbxassetid://139137773430552" then
					inspectionDebounce = 3
					
					if beingInspected then inspectionStop = 10
					else inspectionStop = 0 end

					return
				else continue end
			end

			beingInspected = not beingInspected
		end)

		task.delay(1.6, function()
			if oldInspect == beingInspected then return end
			for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
				if v.Animation.AnimationId == "rbxassetid://139137773430552" then
					inspectionDebounce = 3
					
					if beingInspected then inspectionStop = 10
					else inspectionStop = 0 end

					beingInspected = not beingInspected

					return
				else continue end
			end
		end)
		
	elseif key == GetInput("SAFETY_KEY") or (input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("SAFETY_KEY") == Enum.KeyCode.MouseMiddleButton) then
		if safetyDebounce > 0 then return end

		local safetyFeeling = player.Character.Safety:GetAttribute("FeelingSafe")
		if safetyFeeling then 
			safetyChangedCl:Fire(player, gun)
			safetyDebounce += 0.4

			inspectionDebounce = 4
			aimingDebounce = 4

			_CSNS.FetchNonCSNSMsg(IFeelSafe[math.random(1, #IFeelSafe)], "", player):PushMessage(false)

			return 
		end

		vkeyused = true
		safetyDebounce = 99999999999999

		safetyChanged:FireServer(gun, "SSS")

		task.wait(1)

		for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
            if v.Animation.AnimationId == "rbxassetid://100987001599433" then
				player.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.Text = "[3] AUTO"
				player.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.TextColor3 = Color3.fromRGB(45, 75, 202)

				player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

				local connection = nil
				connection = uis.InputBegan:Connect(function(ins)
					if ins.KeyCode == Enum.KeyCode.One then 
						safetyDebounce = 4
						safetyChanged:FireServer(gun, "Safe")
			
						connection:Disconnect()

						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.Text = "[ SAFE ]"
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextColor3 = Color3.fromRGB(45, 75, 202)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = true
						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = false

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame, TweenInfo.new(2), { BackgroundTransparency = 1 }):Play()
						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE, TweenInfo.new(2), { TextTransparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke, TweenInfo.new(2), { Transparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient, TweenInfo.new(2), { Rotation = 18 }):Play()

						vkeyused = false

						task.wait(2)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = false

						player.PlayerGui.WeaponRelatedUI.STATEFrame.BackgroundTransparency = 0.4
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextTransparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke.Transparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient.Rotation = 9

					elseif ins.KeyCode == Enum.KeyCode.Two then 
						safetyDebounce = 4
						safetyChanged:FireServer(gun, "Semi")

						connection:Disconnect() 

						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.Text = "[ SEMI ]"
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextColor3 = Color3.fromRGB(140, 0, 0)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = true
						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = false

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame, TweenInfo.new(2), { BackgroundTransparency = 1 }):Play()
						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE, TweenInfo.new(2), { TextTransparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke, TweenInfo.new(2), { Transparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient, TweenInfo.new(2), { Rotation = 18 }):Play()

						vkeyused = false

						task.wait(2)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = false

						player.PlayerGui.WeaponRelatedUI.STATEFrame.BackgroundTransparency = 0.4
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextTransparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke.Transparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient.Rotation = 9
					elseif ins.KeyCode == Enum.KeyCode.Three then
						safetyDebounce = 4
						safetyChanged:FireServer(gun, "Auto")

						connection:Disconnect() 

						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.Text = "[ AUTO ]"
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextColor3 = Color3.fromRGB(140, 0, 0)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = true
						player.PlayerGui.WeaponRelatedUI.MainFrame.Visible = false

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame, TweenInfo.new(2), { BackgroundTransparency = 1 }):Play()
						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE, TweenInfo.new(2), { TextTransparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke, TweenInfo.new(2), { Transparency = 1 }):Play()

						ts:Create(player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient, TweenInfo.new(2), { Rotation = 18 }):Play()

						vkeyused = false

						task.wait(2)

						player.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = false

						player.PlayerGui.WeaponRelatedUI.STATEFrame.BackgroundTransparency = 0.4
						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextTransparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke.Transparency = 0

						player.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient.Rotation = 9
					end
				end)
				return
			else continue end
        end

		vkeyused = false
		safetyDebounce = 2

	elseif key == GetInput("RELOAD") or 
		(input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("RELOAD") == Enum.KeyCode.MouseMiddleButton) then reloadWeapon:FireServer(gun)
	
	elseif input.KeyCode == GetInput("UNJAM") or 
		(input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("UNJAM") == Enum.KeyCode.MouseMiddleButton) then
		if middleButtonDebounce > 0 then return end

		readyingUpGun:FireServer(gun)
		middleButtonDebounce = 2

	elseif input.KeyCode == GetInput("ALT_INTERACT") or
		(input.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("ALT_INTERACT") == Enum.KeyCode.MouseMiddleButton) then
		connectionQ = rns.Heartbeat:Connect(function(deltaTime)
			accumulatedQ += deltaTime
			if accumulatedQ > 0.7 then
				connectionQ:Disconnect()
				accumulatedQ = 0

				rs.RemoteEvents.Weapons.ChangeGripMode:FireServer(gun)
			end
		end)
	end
end)

mouse.Button2Down:Connect(function()
	if player.Character:WaitForChild("Humanoid").WalkSpeed > 16 or aimingDebounce > 0 or beingInspected or vkeyused then return end

	aimingWeapon:FireServer(gun, true)
		
	aiming = true
end)

mouse.Button2Up:Connect(function()
	if not aiming then return end

	aimingWeapon:FireServer(gun, false)
		
	aiming = false
		
	aimingDebounce = 1.2
end)

rns.Heartbeat:Connect(function(deltaTime)
	if shootDebounce > 0 then
		shootDebounce -= deltaTime
	end

	if inspectionDebounce > 0 then
		inspectionDebounce -= deltaTime
	end
	
	if safetyDebounce > 0 then
		safetyDebounce -= deltaTime
	end
	
	if aimingDebounce > 0 then
		aimingDebounce -= deltaTime
	end

	if middleButtonDebounce > 0 then
		middleButtonDebounce -= deltaTime
	end
	
	if inspectionStop > 0 then
		aimingDebounce = 2
		inspectionStop -= deltaTime
		
		if inspectionStop <= 0 then
			inspectionStop = 0
			
			beingInspected = not beingInspected
			inspectionDebounce = 3
			
			InspectEvent:FireServer(beingInspected, gun)
		end
	end

	if rs.RemoteEvents.Weapons.GiveMeData:InvokeServer("Softblocked", "MKAR-35") then
		aimingDebounce = 2
	end
end)

local holdDown = false
uis.InputBegan:Connect(function(inputObject)
	if inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
		if not aiming or shootDebounce > 0 then return end
		if gunStateCheck:InvokeServer("MKAR-35") and rs.RemoteEvents.Weapons.GiveMeData:InvokeServer("CurrentFiringMode", "MKAR-35") == "Auto" then
			holdDown = true

			local currentAccumulated = 0
			while holdDown do
				local delta = rns.Heartbeat:Wait()
				currentAccumulated += delta

				if currentAccumulated >= 0.24 then
					currentAccumulated = 0
					if mouse.Target ~= nil then
						ShootEvent:FireServer(gun, mouse.Hit.Position, false)
						shootDebounce = 0.24
					else
						ShootEvent:FireServer(gun, mouse.Hit.Position, true)
						shootDebounce = 0.24
					end
				end
			end
		end	
	end
end)

uis.InputEnded:Connect(function(inputObject)
	if inputObject.UserInputType == Enum.UserInputType.MouseButton1 then
		task.wait(0.14)
		holdDown = false
	elseif inputObject.KeyCode == GetInput("ALT_INTERACT") or
		(inputObject.UserInputType == Enum.UserInputType.MouseButton3 and GetInput("ALT_INTERACT") == Enum.KeyCode.MouseMiddleButton) then
		connectionQ:Disconnect()
		if accumulatedQ > 0.7 then return end

		rs.RemoteEvents.Weapons.DiscardLeGun:FireServer(gun)
		accumulatedQ = 0

		local screenGui = player.PlayerGui:FindFirstChild("ScreenGui")
		if screenGui == nil then return end

		local msg = screenGui:FindFirstChildOfClass("TextLabel")
		if msg == nil then return end
	
		ts:Create(msg, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play() 
		task.wait(1.2)
		msg:Destroy()
	end
end)

gun.Activated:Connect(function()
	if not aiming then
		rs.RemoteEvents.Weapons.GunbashPlease:FireServer(gun, mouse.Hit.Position)
	end

	if shootDebounce > 0 then return end
	if gunStateCheck:InvokeServer("MKAR-35") then
		if mouse.Target ~= nil then
			ShootEvent:FireServer(gun, mouse.Hit.Position, false)
			shootDebounce = 0.24
		else
			ShootEvent:FireServer(gun, mouse.Hit.Position, true)
			shootDebounce = 0.24
		end
	else
		ShootEvent:FireServer(gun, nil, false)
	end
end)