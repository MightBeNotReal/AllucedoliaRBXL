local pls = game:GetService("Players")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local player = pls.LocalPlayer
local mouse = player:GetMouse()

local gun = script.Parent

local activityTask = nil

local gunActive = false
local gunReadyToShoot = false
local beingInspected = false

local aiming = false

local shootDebounce = 0
local aimingDebounce = 0
local safetyDebounce = 0
local inspectionDebounce = 0

local inspectionStop = 0

local ShootEvent = rs.RemoteEvents.Weapons.CoolShootEvent
local InspectEvent = rs.RemoteEvents.Weapons.FirearmInspect
local gunStateChanged = rs.RemoteEvents.Weapons.GunStateChanged
local safetyChanged = rs.RemoteEvents.Weapons.WeaponSafetyChanged
local readyingUpGun = rs.RemoteEvents.Weapons.ReadyUpGunEvent
local aimingWeapon = rs.RemoteEvents.Weapons.AimingWeaponEvent
local aimingWeaponCl = rs.RemoteEvents.Weapons.ClientBindables.AnotherAimingEvent
local combatModeEnter = rs.RemoteEvents.Weapons.ClientBindables.CombatMode

uis.InputBegan:Connect(function(input, chat)
	if chat then return end
	
	local key = input.KeyCode
	if key == Enum.KeyCode.K then
		if not gunActive or inspectionDebounce > 0 or aiming then return end
		
		inspectionDebounce = 2.4
		beingInspected = not beingInspected
		
		if beingInspected then
			inspectionStop = 10
		else
			inspectionStop = 0
			aimingDebounce = 2
		end
		
		InspectEvent:FireServer(beingInspected, gun)
	elseif key == Enum.KeyCode.V then
		local safetyFeeling = player.Character.SafetyClient:GetAttribute("FeelingSafe")
		if not gunActive or safetyFeeling or safetyDebounce > 0 then return end
		
		safetyDebounce = 4
		safetyChanged:FireServer(gun)
	end
	
	if input.UserInputType == Enum.UserInputType.MouseButton3 and aiming then
		readyingUpGun:FireServer(gun)
	end
end)

mouse.Button2Down:Connect(function()
	if player.Character:WaitForChild("Humanoid").WalkSpeed > 16 or aimingDebounce > 0 or beingInspected then return end
	if gunActive and not aiming then
		aimingWeapon:FireServer(gun, true)
		aimingWeaponCl:Fire(true)
		
		aiming = true
	end
end)

mouse.Button2Up:Connect(function()
	if gunActive and aiming then
		aimingWeapon:FireServer(gun, false)
		aimingWeaponCl:Fire(false)
		
		aiming = false
		
		aimingDebounce = 1.6
	end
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

combatModeEnter.Event:Connect(function(pl, state)
	if pl ~= player then return end
	
	if state then
		aimingDebounce = 2
	end
end)

gunStateChanged.OnClientEvent:Connect(function(state, target)
	if target ~= gun then return end
	
	gunReadyToShoot = state
end)

gun.Equipped:Connect(function()
	activityTask = task.delay(1, function()
		gunActive = true
	end)
end)

gun.Unequipped:Connect(function()
	if activityTask ~= nil then
		task.cancel(activityTask)
	end
	gunActive = false
end)

gun.Activated:Connect(function()
	if not aiming or shootDebounce > 0 then return end
	if gunReadyToShoot then
		if mouse.Target ~= nil then
			ShootEvent:FireServer(gun, mouse.Hit.Position, false, true)
			shootDebounce = 0.4
		else
			ShootEvent:FireServer(gun, mouse.Hit.Position, true, true)
			shootDebounce = 0.4
		end
	else
		ShootEvent:FireServer(gun, nil, false, false)
	end
end)