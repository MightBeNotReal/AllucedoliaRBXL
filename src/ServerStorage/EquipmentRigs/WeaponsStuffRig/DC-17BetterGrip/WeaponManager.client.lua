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

local safetyDebounce = 0

local inspectionDebounce = 0
local inspectionStop = 0

local ShootEvent = rs.RemoteEvents.Weapons.CoolShootEvent
local InspectEvent = rs.RemoteEvents.Weapons.FirearmInspect
local gunStateChanged = rs.RemoteEvents.Weapons.GunStateChanged
local safetyChanged = rs.RemoteEvents.Weapons.WeaponSafetyChanged

uis.InputBegan:Connect(function(input, chat)
	if chat then return end
	
	local key = input.KeyCode
	if key == Enum.KeyCode.K then
		if not gunActive or inspectionDebounce > 0 then return end
		
		inspectionDebounce = 2.4
		beingInspected = not beingInspected
		
		if beingInspected then
			inspectionStop = 10
		else
			inspectionStop = 0
		end
		
		InspectEvent:FireServer(beingInspected, gun)
	elseif key == Enum.KeyCode.V then
		local safetyFeeling = player.Character.SafetyClient:GetAttribute("FeelingSafe")
		if not gunActive or safetyFeeling or safetyDebounce > 0 then return end
		
		safetyDebounce = 4
		safetyChanged:FireServer(gun)
	end
end)

rns.Heartbeat:Connect(function(deltaTime)
	if inspectionDebounce > 0 then
		inspectionDebounce -= deltaTime
	end
	
	if safetyDebounce > 0 then
		safetyDebounce -= deltaTime
	end
	
	if inspectionStop > 0 then
		inspectionStop -= deltaTime
		
		if inspectionStop <= 0 then
			inspectionStop = 0
			
			beingInspected = not beingInspected
			inspectionDebounce = 3
			
			InspectEvent:FireServer(beingInspected, gun)
		end
	end
end)

gunStateChanged.OnClientEvent:Connect(function(state, target)
	if target ~= gun then return end
	
	gunReadyToShoot = state
end)

gun.Equipped:Connect(function()
	local activityTask = task.delay(1, function()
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
	if gunReadyToShoot then
		if mouse.Target ~= nil then
			ShootEvent:FireServer(mouse.Hit.Position, false)
		else
			ShootEvent:FireServer(mouse.Hit.Position, true)
		end
	end
end)