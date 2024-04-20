-- [[ Services and stuff
local sss =                  game:GetService("ServerScriptService")
local pls =                  game:GetService("Players")
local rs =                   game:GetService("ReplicatedStorage")
local ss =                   game:GetService("ServerStorage")
local ts =                   game:GetService("TweenService")
local ds =                   game:GetService("Debris")

local injuryModule =         require(sss.InjuryServer.InjuryModule)
-- ]]

-- [[ Events, etc
local events =               rs.RemoteEvents.Weapons

local EquipSecondaryEvent =  events.EquipSecondary
local InspectWeaponEvent =   events.FirearmInspect
local WeaponUIUpdate =       events.GunUIUpdate
local SafetyChangedEv =      events.WeaponSafetyChanged
local FiringStateChanged =   events.GunStateChanged
local AimingWeaponEvent =    events.AimingWeaponEvent
local ReadyUpWeaponEv =      events.ReadyUpGunEvent
local ShootEvent =           events.CoolShootEvent
local RecoilEvent =          events.RecoilEvent
local AnimUpdateEv =         events.PlayLocalAnimEvent

local ServerAimedEv =        sss.ServerBindables.WeaponBeingAimed
-- ]]

-- [[ References
local HolstersRig =          ss.EquipmentRigs.HolstersRig
local WeaponsStuffRig =      ss.EquipmentRigs.WeaponsStuffRig

local WeaponSounds =         rs.Sounds.Weapons
local SecondarySounds =      rs.Sounds.Weapons["DC-17"]
-- ]]

-- [[ Tables and stuff
local PlayersCombatStates =  {}

local softBlockedWeapons =   {}
local aimingPlayers =        {}

local animTasks =            {}
local smokeTasks =           {}

local currentFeeds =         {}
local storedGrips =          {}

local metalMaterials =
	{Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Plastic, Enum.Material.Plaster, Enum.Material.DiamondPlate, Enum.Material.CorrodedMetal}
-- ]]

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function WeldModel(model, partB, offset)
	model:SetPrimaryPartCFrame(partB.CFrame * offset)

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = model.PrimaryPart
	weldConstraint.Part1 = partB
	weldConstraint.Parent = model.PrimaryPart
end

local function CheckIfReadyToFire(player, weapon)
	if softBlockedWeapons[weapon] ~= nil or aimingPlayers[player.Name] == false then return false end
	if not weapon.Feeded.Value or weapon.Safety.Value then return false end
	
	return true
end

local function UpdateMagPhysicalComposition(mag, bulletsCount, bulletsCap)
	if bulletsCount < bulletsCap then
		mag.Bullet.Shell.Transparency = 1
		mag.Bullet.PewPewThing.Transparency = 1
	else
		mag.Bullet.Shell.Transparency = 0
		mag.Bullet.PewPewThing.Transparency = 0
	end
end

local function GenerateSparklesOnImpact(result: RaycastResult, velocity, rate, size, lifetime, collideable, humanoid: false)
	if humanoid then
		local effect = rs.Effects.Injuries.BloodEffect:Clone()
		effect.CFrame = CFrame.lookAt(result.Position, result.Normal) * CFrame.Angles(0, 0, math.rad(90))
		effect.WeldConstraint.Part1 = result.Instance

		effect.Parent = result.Instance
		ds:AddItem(effect, lifetime * 1.7)

		for i, v in pairs(effect:GetDescendants()) do
			if v:IsA("ParticleEmitter") then
				v:Emit(12)
			end
		end

		for i = rate, 0, -1 do
			local part = Instance.new("Part")
			local trail = Instance.new("Trail")
			local trace0 = Instance.new("Attachment", workspace.Terrain)
			local trace1 = Instance.new("Attachment", workspace.Terrain)
			part.Anchored = false
			part.CanCollide = collideable
			part.CastShadow = false
			part.Locked = true
			part.Massless = true
			part.Transparency = 1
			part.Size = Vector3.new(0.1, 0.1, 0.1)

			part.CFrame = CFrame.lookAt(result.Position, result.Normal) * CFrame.Angles(0, 0, math.rad(90))
				+ Vector3.new(math.random(0, 1) * size, part.Size.Y / 2, math.random(0, 1) * size)
			part.Parent = workspace

			trace0.Parent = part
			trace1.Parent = part
			trace0.Position -= Vector3.new(1, 1, 1) * size
			trace1.Position += Vector3.new(1, 1, 1) * size
			trail.Color = ColorSequence.new(Color3.fromRGB(220, 0, 0), Color3.fromRGB(170, 0, 0))
			trail.Transparency = NumberSequence.new(0, 0.4)
			trail.WidthScale = NumberSequence.new(size)
			trail.FaceCamera = true
			trail.Lifetime = 0.4
			trail.LightEmission = 0
			trail.LightInfluence = 1
			trail.Attachment0 = trace0
			trail.Attachment1 = trace1
			trail.Parent = part

			part.Velocity = Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity))
			ds:AddItem(part, lifetime)
		end
	else
		local sparkColor = nil
		local lightEmission = 0
		if table.find(metalMaterials, result.Material) then
			sparkColor = ColorSequence.new(Color3.fromRGB(228, 255, 187), Color3.fromRGB(234, 255, 194))
			lightEmission = 1
		else
			sparkColor = ColorSequence.new(result.Instance.Color)
			lightEmission = 0
		end

		for i = rate, 0, -1 do
			local part = Instance.new("Part")
			local trail = Instance.new("Trail")
			local trace0 = Instance.new("Attachment", workspace.Terrain)
			local trace1 = Instance.new("Attachment", workspace.Terrain)
			part.Anchored = false
			part.CanCollide = collideable
			part.CastShadow = false
			part.Locked = true
			part.Massless = true
			part.Transparency = 1
			part.Size = Vector3.new(0.1, 0.1, 0.1)

			part.CFrame = CFrame.lookAt(result.Position, result.Normal) * CFrame.Angles(0, 0, math.rad(90))
				+ Vector3.new(math.random(0, 1) * size, part.Size.Y / 2, math.random(0, 1) * size)
			part.Parent = workspace

			trace0.Parent = part
			trace1.Parent = part
			trace0.Position -= Vector3.new(1, 1, 1) * size
			trace1.Position += Vector3.new(1, 1, 1) * size
			trail.Color = sparkColor
			trail.Transparency = NumberSequence.new(0, 0.4)
			trail.WidthScale = NumberSequence.new(size)
			trail.FaceCamera = true
			trail.Lifetime = 0
			trail.LightEmission = lightEmission
			trail.LightInfluence = 1
			trail.Attachment0 = trace0
			trail.Attachment1 = trace1
			trail.Parent = part

			part.Velocity = Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity))
			ds:AddItem(part, lifetime)
		end
	end
end

sss.ServerBindables.CharacterLoadedFirstTime.Event:Connect(function(player)
	local character = player.Character

	if character:FindFirstChild("Leg1") and character:FindFirstChild("Leg2") then return end

	local holsterWeld1 = HolstersRig.HolsterModel["Leg Holster"].Leg1:Clone()
	local holsterWeld2 = HolstersRig.HolsterModel["Leg Holster"].Leg2:Clone()

	local weldPart1 = character:WaitForChild(holsterWeld1.WeldPart.Value.Name)
	local weldPart2 = character:WaitForChild(holsterWeld2.WeldPart.Value.Name)

	WeldModel(holsterWeld1, weldPart1, holsterWeld1.WeldPart.Value.CFrame:Inverse() * holsterWeld1.PrimaryPart.CFrame)
	holsterWeld1.Parent = character

	WeldModel(holsterWeld2, weldPart2, holsterWeld2.WeldPart.Value.CFrame:Inverse() * holsterWeld2.PrimaryPart.CFrame)
	holsterWeld2.Parent = character

	PlayersCombatStates[player] = false

	local playedSounds = character:FindFirstChild("PlayedSounds")
	if not playedSounds then
		playedSounds = Instance.new("Folder", player.Character)
		playedSounds.Name = "PlayedSounds"
	end

	player:WaitForChild("Inventory").ChildAdded:Connect(function(item)
		if item.Name == "DC-17" then
			for _, v in character.Leg2["DC-17Pistol"]:GetDescendants() do
				if v.Name ~= "Handle" and v:IsA("BasePart") then
					v.Transparency = 0
				end
			end
		end
	end)

	player:WaitForChild("Inventory").ChildRemoved:Connect(function(item)
		if item.Name == "DC-17" then
			for _, v in character.Leg2["DC-17Pistol"]:GetDescendants() do
				if v.Name ~= "Handle" and v:IsA("BasePart") then
					v.Transparency = 1
				end
			end
		end
	end)
end)

pls.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		if character:FindFirstChild("Leg1") and character:FindFirstChild("Leg2") then return end

		local holsterWeld1 = HolstersRig.HolsterModel["Leg Holster"].Leg1:Clone()
		local holsterWeld2 = HolstersRig.HolsterModel["Leg Holster"].Leg2:Clone()

		local weldPart1 = character:WaitForChild(holsterWeld1.WeldPart.Value.Name)
		local weldPart2 = character:WaitForChild(holsterWeld2.WeldPart.Value.Name)

		WeldModel(holsterWeld1, weldPart1, holsterWeld1.WeldPart.Value.CFrame:Inverse() * holsterWeld1.PrimaryPart.CFrame)
		holsterWeld1.Parent = character

		WeldModel(holsterWeld2, weldPart2, holsterWeld2.WeldPart.Value.CFrame:Inverse() * holsterWeld2.PrimaryPart.CFrame)
		holsterWeld2.Parent = character

		PlayersCombatStates[player] = false

		local playedSounds = character:FindFirstChild("PlayedSounds")
		if not playedSounds then
			playedSounds = Instance.new("Folder", player.Character)
			playedSounds.Name = "PlayedSounds"
		end

		player:WaitForChild("Inventory").ChildAdded:Connect(function(item)
			if item.Name == "DC-17" then
				for _, v in character.Leg2["DC-17Pistol"]:GetDescendants() do
					if v.Name ~= "Handle" and v:IsA("BasePart") then
						v.Transparency = 0
					end
				end
			end
		end)
	
		player:WaitForChild("Inventory").ChildRemoved:Connect(function(item)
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

local function EquipSecondaryAnimation(player)
	local nmbr = math.random(1, 2)
	local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Draw".. nmbr)
	if not sound then
		sound = SecondarySounds["DC-17Draw".. nmbr]:Clone()
		sound.Parent = player.Character.PlayedSounds
	end

	AnimUpdateEv:FireClient(player, "Play", {
		animationId = script.SecondaryPullOutAlt.AnimationId, speed = 1, trigger = "Keyframe", targetKeyframe = "HideWeapon" })

	sound:Play()
	player.Character.Humanoid:UnequipTools()

	PlayersCombatStates[player] = false

	coroutine.yield("HideWeapon")

	AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "Ended" })

	return "Ended"
end

EquipSecondaryEvent.OnServerEvent:Connect(function(player, itemName)
	if aimingPlayers[player.Name] == true or not rs.ItemInfo:FindFirstChild(itemName) then return end
	if PlayersCombatStates[player] == true then
		local nmbr = math.random(1, 2)
		local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Draw".. nmbr)
		if not sound then
			sound = SecondarySounds["DC-17Draw".. nmbr]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		local anthrnmbr = math.random(1, 2)
		local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17Swing".. anthrnmbr)
		if not sound1 then
			sound1 = SecondarySounds["DC-17Swing".. anthrnmbr]:Clone()
			sound1.Parent = player.Character.PlayedSounds
		end

		local item = player.InHand:FindFirstChild(itemName)
		if item then
			sss.ServerBindables.ItemPickUpEvent:Fire(item, player)

			local gunItem = player.Character:FindFirstChild(itemName)
			if gunItem then
				FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, item), gunItem)
			end
		end

		sound1:Play()

		local taskCoro = coroutine.create(EquipSecondaryAnimation(player))
		coroutine.resume(taskCoro, player)

		local connection = nil
		connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, _)
			if pl ~= player then return end

			local _, result = coroutine.resume(taskCoro, player)
			if result == "Ended" then
				AnimUpdateEv:FireClient(player, "Stop", { transitionTime = 0.2 })
				connection:Disconnect()
			end
		end)
	else
		local nmbr = math.random(1, 2)
		local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Draw".. nmbr)
		if not sound then
			sound = SecondarySounds["DC-17Draw".. nmbr]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		local anthrnmbr = math.random(1, 2)
		local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17Swing".. anthrnmbr)
		if not sound1 then
			sound1 = SecondarySounds["DC-17Swing".. anthrnmbr]:Clone()
			sound1.Parent = player.Character.PlayedSounds
		end

		local item = player.Inventory:FindFirstChild(itemName)
		if item then
			item.Parent = player.InHand

			local gunItem = player.Character:FindFirstChild(itemName)
			if gunItem then
				FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, item), gunItem)
			end
		end

		AnimUpdateEv:FireClient(player, "Play", { 
			animationId = script.SecondaryPullOut.AnimationId, speed = 1, trigger = "Keyframe", targetKeyframe = "ShowWeapon" })

		AnimUpdateEv.OnServerEvent:Once(function(pl, trigger)
			if trigger ~= "Keyframe" or pl ~= player then return end

			sound:Play()

			local equipTool = rs.ItemInfo:FindFirstChild(itemName):FindFirstChildOfClass("Tool"):Clone()
			equipTool.Parent = player.Character

			player.Items.Value -= 1
			player.WeightInt.Value -= rs.ItemInfo:FindFirstChild(itemName).Weight.Value

			rs.RemoteEvents.Inventory.InventoryCleanupEvent:FireClient(player, itemName)

			player.Character.Humanoid:EquipTool(equipTool)
			equipTool.Model.Barrel.MuzzleFlash:Destroy()

			AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "Stopped" })

			task.delay(0.15, function()
				sound1:Play()
			end)

			AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
				if trigger ~= "Stopped" or pl ~= player then return end

				PlayersCombatStates[player] = true
				AnimUpdateEv:FireClient(player, "Stop", { transitionTime = 0.1})
			end)
		end)
	end
end)

local function InspectAnimation(player, model)
	local gunItem = model.Parent
	local sound = player.Character.PlayedSounds:FindFirstChild("DC-17MagOut")
	if not sound then
		sound = SecondarySounds["DC-17MagOut"]:Clone()
		sound.Parent = player.Character.PlayedSounds
	end

	local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17Inspect")
	if not sound1 then
		sound1 = SecondarySounds["DC-17Inspect"]:Clone()
		sound1.Parent = player.Character.PlayedSounds
	end

	WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, true)

	coroutine.yield("FirstSwoosh")

	AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "Keyframe", targetKeyframe = "SecondSwoosh", pauseOnTrigger = true })
	AnimUpdateEv:FireClient(player, "Resume", { speed = 0.5 })

	sound1:Resume()
	WeaponUIUpdate:FireClient(player, model.MovingFrame.FeedingStateLabel.FeedingState, true)

	coroutine.yield("SecondSwoosh")

	AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "Keyframe", targetKeyframe = "MagOut", pauseOnTrigger = true })
	AnimUpdateEv:FireClient(player, "Resume", { speed = 0.5 })
	
	sound:Play()

	animTasks[gunItem] = task.spawn(function()
		local magWeld = WeaponsStuffRig:FindFirstChild("Mag".. gunItem.Name):Clone()
		local weldPart = player.Character:WaitForChild(magWeld.WeldPart.Value.Name)

		local gunInHand = player.InHand:FindFirstChild(gunItem.Name)
		if gunInHand then
			UpdateMagPhysicalComposition(magWeld, gunInHand.Mag.Value, gunInHand.MagCap.Value)

			softBlockedWeapons[gunInHand] = true
			FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, gunInHand), gunItem)
		end

		WeldThing(magWeld, weldPart, magWeld.WeldPart.Value.CFrame:Inverse() * magWeld.CFrame)
		magWeld.Parent = player.Character

		local mag = model.Mag.MagState
		mag.Parent = magWeld

		WeaponUIUpdate:FireClient(player, mag, true)
	end)

	return "MagOut"
end

InspectWeaponEvent.OnServerEvent:Connect(function(player, state, gunItem)
	if aimingPlayers[player.Name] == true then return end
	if state then
		local nmbr = math.random(1, 2)
		local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17Swing".. nmbr)
		if not sound1 then
			sound1 = SecondarySounds["DC-17Swing".. nmbr]:Clone()
			sound1.Parent = player.Character.PlayedSounds
		end

		local sound2 = player.Character.PlayedSounds:FindFirstChild("DC-17Inspect")
		if not sound2 then
			sound2 = SecondarySounds["DC-17Inspect"]:Clone()
			sound2.Parent = player.Character.PlayedSounds
		end

		ServerAimedEv:Fire(player, true)

		sound1:Play()
		sound2:Play()

		task.delay(0.5, function()
			sound2:Pause()
		end)

		local model = gunItem.Model

		AnimUpdateEv:FireClient(player, "Play", { animationId = script.SecondaryInspect.AnimationId, speed = 0.5, 
		transitionTime = 0.3, trigger = "Keyframe", targetKeyframe = "FirstSwoosh", pauseOnTrigger = true })
		AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "None" })

		local taskCoro = coroutine.create(InspectAnimation)
		coroutine.resume(taskCoro, player, model)

		local connection = nil
		connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
			if trigger ~= "Keyframe" or pl ~= player then return end

			task.wait(0.6)

			local _, result = coroutine.resume(taskCoro, player, model)
			if result == "MagOut" then
				connection:Disconnect()
			end
		end)
	else
		local sound = player.Character.PlayedSounds:FindFirstChild("DC-17MagIn")
		if not sound then
			sound = SecondarySounds["DC-17MagIn"]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		if animTasks[gunItem] ~= nil then
			task.cancel(animTasks[gunItem])
		end

		AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "None" })
		AnimUpdateEv:FireClient(player, "SubscribeOnEvent", { trigger = "Stopped" })
		AnimUpdateEv:FireClient(player, "Resume", { speed = 0.5 })

		local model = gunItem.Model
		local mag = player.Character:FindFirstChild("Mag".. gunItem.Name)

		WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, false)
		WeaponUIUpdate:FireClient(player, model.MovingFrame.FeedingStateLabel.FeedingState, false)

		sound:Play()

		if mag and mag:FindFirstChild("MagState") then
			WeaponUIUpdate:FireClient(player, mag.MagState, false)
			task.delay(0.7, function()
				mag.MagState.Parent = model.Mag
				mag:Destroy()
			end)
		elseif mag and not mag:FindFirstChild("MagState") then
			task.delay(0.7, function()
				mag:Destroy()
			end)
		end

		local connection = nil
		connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
			if trigger ~= "Stopped" or pl ~= player then return end

			local gunInHand = player.InHand:FindFirstChild(gunItem.Name)
			if gunInHand then
				softBlockedWeapons[gunInHand] = nil
				FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, gunInHand), gunItem)
			end

			ServerAimedEv:Fire(player, false)

			connection:Disconnect()
		end)
	end
end)

SafetyChangedEv.OnServerEvent:Connect(function(player, gunItem)
	local inHandItem = player.InHand:FindFirstChild(gunItem.Name)
	if not inHandItem then return end

	local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Safety")
	if not sound then
		sound = SecondarySounds["DC-17Safety"]:Clone()
		sound.Parent = player.Character.PlayedSounds
	end

	sound:Play()

	inHandItem.Safety.Value = not inHandItem.Safety.Value

	FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, inHandItem), gunItem)
end)

AimingWeaponEvent.OnServerEvent:Connect(function(player, gun, state)
	local inHandItem = player.InHand:FindFirstChild(gun.Name)
	if not inHandItem then return end

	if state then
		local nmbr = math.random(1, 2)
		local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Swing".. nmbr)
		if not sound then
			sound = SecondarySounds["DC-17Swing".. nmbr]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		aimingPlayers[player.Name] = true
		storedGrips[gun] = gun.Grip

		ts:Create(gun, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = WeaponsStuffRig[gun.Name.. "BetterGrip"].Grip}):Play()

		AnimUpdateEv:FireClient(player, "Play", {
			animationId = script.StartAimSecondary.AnimationId, speed = 1, transitionTime = 0.1, trigger = "None" })

		FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, inHandItem), gun)
		ServerAimedEv:Fire(player, true)
	else
		local nmbr = math.random(1, 2)
		local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Swing".. nmbr)
		if not sound then
			sound = SecondarySounds["DC-17Swing".. nmbr]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		aimingPlayers[player.Name] = false

		ts:Create(gun, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = storedGrips[gun] }):Play()

		sound:Play()

		AnimUpdateEv:FireClient(player, "Play", { 
			animationId = script.StopAimSecondary.AnimationId, speed = 1, transitionTime = 0, trigger = "None" })

		FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, inHandItem), gun)
		ServerAimedEv:Fire(player, false)
	end
end)

ReadyUpWeaponEv.OnServerEvent:Connect(function(player, gun)
	local inHandGun = player.InHand:FindFirstChild(gun.Name)
	if not inHandGun or inHandGun.Feeded.Value or currentFeeds[inHandGun] == true then return end

	if inHandGun.Mag.Value <= 0 then return end
	local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Slide")
	if not sound then
		sound = SecondarySounds["DC-17Slide"]:Clone()
		sound.Parent = player.Character.PlayedSounds
	end

	sound:Play()
	AnimUpdateEv:FireClient(player, "Play", {
		animationId = script.SecondarySlide.AnimationId, speed = 1, transitionTime = 0.1, trigger = "Stopped" })

	AnimUpdateEv.OnServerEvent:Once(function(pl, trigger)
		if trigger ~= "Stopped" or pl ~= player then return end

		inHandGun.Feeded.Value = true
		inHandGun.Mag.Value -= 1

		currentFeeds[inHandGun] = false

		FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, inHandGun), gun)

		AnimUpdateEv:FireClient(player, "Stop", { transitionTime = 0.1 })
	end)
end)

ShootEvent.OnServerEvent:Connect(function(player, gun, mousePos, target, ready)
	local sound = player.Character.PlayedSounds:FindFirstChild("DC-17NoFeed")
	if not sound then
		sound = SecondarySounds["DC-17NoFeed"]:Clone()
		sound.Parent = player.Character.PlayedSounds
	end

	local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17Shoot")
	if not sound1 then
		sound1 = SecondarySounds["DC-17Shoot"]:Clone()
		sound1.Parent = player.Character.PlayedSounds
	end

	local itemInfo = rs.ItemInfo:FindFirstChild(gun.Name)
	if not itemInfo then return end

	local inHandGun = player.InHand:FindFirstChild(gun.Name)
	if not inHandGun then return end

	if currentFeeds[inHandGun] == true then return end
	if not ready then
		sound:Play()
		return
	end
	if mousePos == nil then return end

	local damage = itemInfo.BulletDamage.Value
	local range = itemInfo.ShootRange.Value

	local bulletSpawnPoint = gun.Model.MovingFrame.BulletSpawnHere

	local direction = (mousePos - bulletSpawnPoint.Position) * range

	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {player.Character}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local result = workspace:Raycast(bulletSpawnPoint.Position, direction, rayParams)

	local bullet = itemInfo.Bullet:Clone()
	bullet.CFrame = bulletSpawnPoint.CFrame
	bullet.Owner.Value = player
	bullet.Parent = workspace

	local bulletLifeTime = 0.3 * ((direction / range).Magnitude) / 75

	local muzzleFlash = gun.Model.Barrel:FindFirstChild("MuzzleFlash")
	if not muzzleFlash then
		local source = itemInfo:FindFirstChildOfClass("Tool")
		if source then
			local flash = source.Model.Barrel.MuzzleFlash:Clone()

			local weldPart = gun.Model:WaitForChild(flash.WeldPart.Value.Name)

			-- TODO: RANDOMISE THIS STUFF
			WeldModel(flash, weldPart, flash.WeldPart.Value.CFrame:Inverse() * flash.PrimaryPart.CFrame)
			flash.Parent = gun.Model.Barrel

			flash.WeldPart:Destroy()
		end
	end

	for _, v in gun.Model.Barrel.MuzzleFlash:GetChildren() do
		task.spawn(function()
			ts:Create(v, TweenInfo.new(0.2), { Transparency = math.random(0.02, 0.3) }):Play()
			v.Reflectance = 1
		end)
	end
	gun.Model.Barrel.MuzzleFlash.FrontFace.ShootLight.Enabled = true

	task.delay(0.2, function()
		local gunSmoke = gun.Model.MovingFrame.BulletSmokeHere.SmokeEffect
		gunSmoke:Emit(400)

		for _, v in gun.Model.Barrel.MuzzleFlash:GetChildren() do
			task.spawn(function()
				ts:Create(v, TweenInfo.new(0.15), { Transparency = 1, Reflectance = 0.4 }):Play()
			end)
		end

		ts:Create(gun.Model.Barrel.MuzzleFlash.FrontFace.ShootLight, TweenInfo.new(0.15), { Brightness = 0 }):Play()

		task.wait(0.15)
		gun.Model.Barrel.MuzzleFlash.FrontFace.ShootLight.Enabled = false
		gun.Model.Barrel.MuzzleFlash.FrontFace.ShootLight.Brightness = 30
	end)

	sound1:Play()

	RecoilEvent:FireClient(player, 5, 0.1, 0.5)

	local anim = gun.Model.AnimationController.Animator:LoadAnimation(gun.Model.AnimationController.Shooting)

	anim:Play()
	anim:AdjustSpeed(2)

	local casing = gun.Model.MovingFrame.Bullet.Shell:Clone()
	casing.PewPewThing:Destroy()

	casing.Position = gun.Model.MovingFrame.EjectionPoint.Position
	casing.Parent = workspace

	casing.Velocity = (gun.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
		+ (gun.Model.MovingFrame.EjectionPoint.CFrame.RightVector * -8) + Vector3.new(0, 15, 0)

	ds:AddItem(casing, 18)
	casing.Touched:Once(function()
		local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
		casingSound.Parent = casing

		casingSound:Play()
	end)

	inHandGun.Feeded.Value = false
	FiringStateChanged:FireClient(player, false, gun)

	ts:Create(bullet, TweenInfo.new(bulletLifeTime),
		{ CFrame = CFrame.new(mousePos) * bulletSpawnPoint.CFrame.Rotation, Size = Vector3.new(bullet.Size.X, bullet.Size.Y, 10) }):Play()

	local lifetime = 2
	if not target then
		lifetime = bulletLifeTime
	end

	ds:AddItem(bullet, lifetime)

	local smoke = gun.Model.MovingFrame.GunSmoke.SmokeEffect
	local chamberSmoke = gun.Model.MovingFrame.AdditionalGunSmoke.SmokeEffect
	local realSmoke = gun.Model.MovingFrame.MuzzleFlash.Smoke

	if smokeTasks[gun] ~= nil then
		task.cancel(smokeTasks[gun])
	end

	smokeTasks[gun] = task.spawn(function()
		realSmoke.Enabled = true

		task.wait(4)

		smoke.Enabled = true
		chamberSmoke.Enabled = true

		task.wait(4)

		smoke.Enabled = false
		chamberSmoke.Enabled = false

		realSmoke.Enabled = false
	end)

	if inHandGun.Mag.Value > 0 then
		currentFeeds[inHandGun] = true

		gun.Model.MovingFrame.Bullet.Shell.Transparency = 0
		gun.Model.MovingFrame.Bullet.PewPewThing.Transparency = 0

		task.delay(0.4, function()
			inHandGun.Feeded.Value = true
			inHandGun.Mag.Value -= 1

			currentFeeds[inHandGun] = false
			FiringStateChanged:FireClient(player, CheckIfReadyToFire(player, inHandGun), gun)
		end)
	else
		local sound1 = player.Character.PlayedSounds:FindFirstChild("DC-17ChamberOut")
		if not sound1 then
			sound = SecondarySounds["DC-17ChamberOut"]:Clone()
			sound.Parent = player.Character.PlayedSounds
		end

		sound:Play()
		currentFeeds[inHandGun] = false

		gun.Model.MovingFrame.Bullet.Shell.Transparency = 1
		gun.Model.MovingFrame.Bullet.PewPewThing.Transparency = 1

		local smoke = gun.Model.MovingFrame.GunSmoke.SmokeEffect
		local chamberSmoke = gun.Model.MovingFrame.AdditionalGunSmoke.SmokeEffect
		local realSmoke = gun.Model.MovingFrame.MuzzleFlash.Smoke

		smoke.Enabled = true
		chamberSmoke.Enabled = true

		realSmoke.Enabled = true

		task.delay(5, function()
			chamberSmoke.Enabled = false

			task.wait(3)

			smoke.Enabled = false
			realSmoke.Enabled = false
		end)
	end

	if result == nil then return end
	local humanoid = result.Instance.Parent:FindFirstChild("Humanoid")
	if humanoid then
		GenerateSparklesOnImpact(result, 10, 10, 0.2, 2, true, true)

		local causeOfDeath = result.Instance.Parent:FindFirstChild("CauseOfDeath")
		if causeOfDeath then
			causeOfDeath.Value = "FriendlyFireRanged"
		end
		
		if result.Instance.Name == "Head" then
			injuryModule.CreateInjury(injuryModule.DamageType.Piercing, damage * math.random(1.8, 2.8), player, result.Instance)
		else
			injuryModule.CreateInjury(injuryModule.DamageType.Piercing, damage, player, result.Instance)
		end

		local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
		soundImpact.Parent = result.Instance

		repeat task.wait() until soundImpact.IsLoaded
		soundImpact:Play()

		task.wait(soundImpact.TimeLength + 0.5)
		soundImpact:Destroy()
	else
		GenerateSparklesOnImpact(result, 40, 18, 0.1, 1.4, true)

		-- todo: terrain impact sound
		local soundImpact: Sound = nil
		if table.find(metalMaterials, result.Material) then
			soundImpact = WeaponSounds["ImpactMetal".. tostring(math.random(1, 4))]:Clone()
		else soundImpact = WeaponSounds.BulletImpact:Clone() end

		soundImpact.Parent = result.Instance

		repeat task.wait() until soundImpact.IsLoaded
		soundImpact:Play()

		task.wait(soundImpact.TimeLength + 0.5)
		soundImpact:Destroy()
	end
end)
