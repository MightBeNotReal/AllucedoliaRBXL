local pls = game:GetService("Players")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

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

local ShootEvent = rs.RemoteEvents.Weapons.CoolShootEvent
local InspectEvent = rs.RemoteEvents.Weapons.FirearmInspect
local gunStateCheck = rs.RemoteEvents.Weapons.GetGunState
local safetyChanged = rs.RemoteEvents.Weapons.WeaponSafetyChanged
local readyingUpGun = rs.RemoteEvents.Weapons.ReadyUpGunEvent
local aimingWeapon = rs.RemoteEvents.Weapons.AimingWeaponEvent
local reloadWeapon = rs.RemoteEvents.Weapons.WeaponReloading
local aimingWeaponCl = rs.RemoteEvents.Weapons.ClientBindables.AnotherAimingEvent
local safetyChangedCl = rs.RemoteEvents.Weapons.ClientBindables.AnotherSafetyEvent

uis.InputBegan:Connect(function(input, chat)
	if chat then return end
	
	local key = input.KeyCode
	if key == Enum.KeyCode.K then
		if inspectionDebounce > 0 then return end

		beingInspected = not beingInspected
		InspectEvent:FireServer(beingInspected, gun)

		inspectionDebounce = 1.6

		task.delay(0.4, function()
			for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
				if v.Animation.AnimationId == "rbxassetid://16762920486" then
					inspectionDebounce = 3
					
					if beingInspected then inspectionStop = 10
					else inspectionStop = 0 end

					return
				else continue end
			end

			beingInspected = not beingInspected
		end)
		
	elseif key == Enum.KeyCode.V then
		if safetyDebounce > 0 then return end

		local safetyFeeling = player.Character.Safety:GetAttribute("FeelingSafe")
		if safetyFeeling then 
			safetyChangedCl:Fire(player, gun)
			safetyDebounce += 0.4

			inspectionDebounce = 4
			aimingDebounce = 4

			return 
		end

		vkeyused = true
		safetyDebounce = 99999999999999

		safetyChanged:FireServer(gun, "SSS")

		task.wait(0.8)

		for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
            if v.Animation.AnimationId == "rbxassetid://18104633675" then
				player.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.Text = "[0] NONE"
				player.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.TextColor3 = Color3.fromRGB(140, 0, 0)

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
					end
				end)
				return
			else continue end
        end

		vkeyused = false
		safetyDebounce = 2

	elseif key == Enum.KeyCode.R then reloadWeapon:FireServer(gun) end
	
	if input.UserInputType == Enum.UserInputType.MouseButton3 then
		if middleButtonDebounce > 0 then return end

		readyingUpGun:FireServer(gun)
		middleButtonDebounce = 2
	end
end)

mouse.Button2Down:Connect(function()
	if player.Character:WaitForChild("Humanoid").WalkSpeed > 16 or aimingDebounce > 0 or beingInspected or vkeyused then return end

	aimingWeapon:FireServer(gun, true)
	aimingWeaponCl:Fire(true)
		
	aiming = true
end)

mouse.Button2Up:Connect(function()
	if not aiming then return end

	aimingWeapon:FireServer(gun, false)
	aimingWeaponCl:Fire(false)
		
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
end)

gun.Activated:Connect(function()
	if not aiming or shootDebounce > 0 then return end
	if gunStateCheck:InvokeServer("DC-17") then
		if mouse.Target ~= nil then
			ShootEvent:FireServer(gun, mouse.Hit.Position, false)
			shootDebounce = 0.4
		else
			ShootEvent:FireServer(gun, mouse.Hit.Position, true)
			shootDebounce = 0.4
		end
	else
		ShootEvent:FireServer(gun, nil, false)
	end
end)