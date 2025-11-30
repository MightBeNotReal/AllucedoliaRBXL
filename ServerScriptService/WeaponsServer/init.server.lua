-- [[ Services and stuff
local pls =                  game:GetService("Players")
local rs =                   game:GetService("ReplicatedStorage")
local ss =                   game:GetService("ServerStorage")

local handler =              require(script.WeaponsHandler)
-- ]]

-- [[ Events, etc
local events =               rs.RemoteEvents.Weapons

local EquipSecondaryEvent =  events.EquipSecondary
local InspectWeaponEvent =   events.FirearmInspect
local SafetyChangedEv =      events.WeaponSafetyChanged
local AimingWeaponEvent =    events.AimingWeaponEvent
local ReadyUpWeaponEv =      events.ReadyUpGunEvent
local ShootEvent =           events.CoolShootEvent
local ReloadEvent =          events.WeaponReloading

local GunStateCheck =        events.GetGunState

local HolstersRig =          ss.EquipmentRigs.HolstersRig
-- ]]

local function WeldModel(model, partB, offset)
	model:SetPrimaryPartCFrame(partB.CFrame * offset)

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = model.PrimaryPart
	weldConstraint.Part1 = partB
	weldConstraint.Parent = model.PrimaryPart
end

pls.PlayerAdded:Connect(function(player)
	player.CharacterAppearanceLoaded:Connect(function(character)
		local holsterWeld1 = HolstersRig.HolsterModel["Leg Holster"].Leg1:Clone()
		local holsterWeld2 = HolstersRig.HolsterModel["Leg Holster"].Leg2:Clone()

		local weldPart1 = character:WaitForChild(holsterWeld1.WeldPart.Value.Name)
		local weldPart2 = character:WaitForChild(holsterWeld2.WeldPart.Value.Name)

		WeldModel(holsterWeld1, weldPart1, holsterWeld1.WeldPart.Value.CFrame:Inverse() * holsterWeld1.PrimaryPart.CFrame)
		holsterWeld1.Parent = character

		WeldModel(holsterWeld2, weldPart2, holsterWeld2.WeldPart.Value.CFrame:Inverse() * holsterWeld2.PrimaryPart.CFrame)
		holsterWeld2.Parent = character

		local playedSounds = character:FindFirstChild("PlayedSounds")
		if not playedSounds then
			playedSounds = Instance.new("Folder", player.Character)
			playedSounds.Name = "PlayedSounds"
		end

		local connection1 = nil
		connection1 = player:WaitForChild("Inventory").ChildAdded:Connect(function(item)
			if character:FindFirstChild("Humanoid").Health <= 0 then connection1:Disconnect() return end
			if item.Name == "DC-17" then
				for _, v in character.Leg2["DC-17Pistol"]:GetDescendants() do
					if v.Name ~= "Handle" and v:IsA("BasePart") then
						v.Transparency = 0
					end
				end
			end
		end)
	
		local connection2 = nil
		connection2 = player:WaitForChild("Inventory").ChildRemoved:Connect(function(item)
			if character:FindFirstChild("Humanoid").Health <= 0 then connection2:Disconnect() return end
			if item.Name == "DC-17" then
				for _, v in character.Leg2["DC-17Pistol"]:GetDescendants() do
					if v.Name ~= "Handle" and v:IsA("BasePart") then
						v.Transparency = 1
					end
				end
			end
		end)
	end)
end)

-- [[ Weapon code Handling
EquipSecondaryEvent.OnServerEvent:Connect(function(player, itemName)
	if player.Inventory:FindFirstChild(itemName) then
		handler.HandleEquiping(player, itemName)
	elseif player.InHand:FindFirstChild(itemName) then
		handler.HandleUnequiping(player, itemName)
	end
end)

GunStateCheck.OnServerInvoke = function(player, itemName)
	local InHand = player.InHand:FindFirstChild(itemName)
	if InHand == nil then return false end

	return handler.GetGunState(player, itemName, InHand)
end

rs.RemoteEvents.Weapons.GiveMeData.OnServerInvoke = function(player, dataType, weapon)
	if dataType == "Grip" then return require(player.PlayerData).CurrentPrefferedGrip end
	if weapon == "PickUpPlaceholder" then return false end
	if require(script.WeaponData).GetWeaponType(weapon) == nil then return false end

	local InHand = player.InHand:FindFirstChild(weapon)
	if InHand == nil then return false end

	if dataType == "Softblocked" and InHand:FindFirstChild("Data") == nil then return false end

	local data = require(InHand.Data)
	return data[dataType]
end

rs.RemoteEvents.Weapons.ChangeGripMode.OnServerEvent:Connect(handler.HandleGripMode)
rs.RemoteEvents.Weapons.DiscardLeGun.OnServerEvent:Connect(handler.HandleDiscarding)
rs.RemoteEvents.Weapons.GunbashPlease.OnServerEvent:Connect(handler.HandleMelee)

InspectWeaponEvent.OnServerEvent:Connect(handler.HandleInspecting)
SafetyChangedEv.OnServerEvent:Connect(handler.HandleSafety)
AimingWeaponEvent.OnServerEvent:Connect(handler.HandleAiming)
ReadyUpWeaponEv.OnServerEvent:Connect(handler.HandleReadyingUp)
ShootEvent.OnServerEvent:Connect(handler.HandleShooting)
ReloadEvent.OnServerEvent:Connect(handler.HandleReloading)
-- ]]