-- [[ Services and modules
local sss = game:GetService("ServerScriptService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")
local ts = game:GetService("TweenService")
local ds = game:GetService("Debris")

local _sparkles = require(rs.SparklesModule)
local _injury = require(sss.InjuryServer.InjuryModule)

local _data = require(script.Parent.WeaponData)
local _itemInfo = require(rs.ItemInfo.ItemInfo)

local _walkState = require(sss.MovementServer.WalkStateManager)

local _animate = require(rs.AnimatingModule)
-- ]]

-- [[ Events, etc
local events =               rs.RemoteEvents.Weapons

local WeaponValueChanged =   events.ValueUpdateMessage

local WeaponUIUpdate =       events.GunUIUpdate
local AnimUpdateEv =         events.PlayLocalAnimEvent
local AnimQueueUpd =         events.ClientBindables.UpdateAnimPlay
local RecoilEvent =          events.RecoilEvent

local ServerAimedEv =        sss.ServerBindables.WeaponBeingAimed
-- ]]

-- [[ Task management
local animTasks = {}
local storedGrips = {}
local smokeTasks = {}
local storedSmokes = {}
-- ]]

-- [[ Rigs 'nd stuff
local WeaponsStuffRig = ss.EquipmentRigs.WeaponsStuffRig

local WeaponSounds = rs.Sounds.Weapons

local metalMaterials =
	{Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Plastic, Enum.Material.Plaster, Enum.Material.DiamondPlate, Enum.Material.CorrodedMetal}
-- ]]

local WeaponHelpers = {} do
    -- [[ Model Management
    WeaponHelpers.WeldThing = function(partA, partB, offset): ()
        partA.CFrame = partB.CFrame * offset

        local weldConstraint = Instance.new("WeldConstraint")
        weldConstraint.Name = "Weld"
        weldConstraint.Part0 = partA
        weldConstraint.Part1 = partB
        weldConstraint.Parent = partA
    end

    WeaponHelpers.WeldModel = function(model, partB, offset): ()
        model:SetPrimaryPartCFrame(partB.CFrame * offset)

        local weldConstraint = Instance.new("WeldConstraint")
        weldConstraint.Part0 = model.PrimaryPart
        weldConstraint.Part1 = partB
        weldConstraint.Parent = model.PrimaryPart
    end

    WeaponHelpers.UpdatePhysicalComposition = function(mag, bulletsCount, bulletsCap, reverse: false): ()
        if reverse then
            if bulletsCount <= 0 then
                mag.Bullet.Shell.Transparency = 1
                mag.Bullet.PewPewThing.Transparency = 1
            else
                mag.Bullet.Shell.Transparency = 0
                mag.Bullet.PewPewThing.Transparency = 0
            end
        else
            if bulletsCount < bulletsCap then
                mag.Bullet.Shell.Transparency = 1
                mag.Bullet.PewPewThing.Transparency = 1
            else
                mag.Bullet.Shell.Transparency = 0
                mag.Bullet.PewPewThing.Transparency = 0
            end  
        end
    end

    WeaponHelpers.GetAnimation = function(weapon, action): string
        return _data[weapon].Animations[action]
    end

    WeaponHelpers.TrySimulatePiercing = function(result, origin, direction, weapon, player, char): ()
        if origin == nil then return end

        local weaponData = _data[weapon]
        local limbType = _injury.GetLimbType(result.Instance)
        
        if math.random(0, 100) / 100 <= (weaponData.PenetrationChance + _data.PenetrationPenaltyBodyParts[limbType]) then
            _injury.CreateInjury(_injury.DamageType.NotPiercing, weaponData.Damage, player, result.Instance, false)

            local params = RaycastParams.new()
            params.FilterDescendantsInstances = {result.Instance.Parent}
            params.FilterType = Enum.RaycastFilterType.Exclude

            local raycast = workspace:Raycast(origin, direction, params)
            if raycast == nil then return end

            local sound = rs.Sounds.Injuries["FleshPenetration".. math.random(1, 2)]:Clone()
            sound.Parent = result.Instance
            sound:Play()

            sss.ServerBindables.Injuries.BulletPenetration:Fire(raycast)

            local humanoid = result.Instance.Parent:FindFirstChild("Humanoid")
            if humanoid then
                WeaponHelpers.GenerateSparklesOnImpact(result, nil, nil, player, nil, 6, math.random(1, 2), 0.27, 2, true, char, true)
        
                local causeOfDeath = result.Instance.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath then
                    if char then causeOfDeath.Value = "Why?" else
                        if require(pls:GetPlayerFromCharacter(result.Instance.Parent).PlayerData).Rogue then
                            causeOfDeath.Value = "FriendlyFireRogue"
                        else
                            causeOfDeath.Value = "FriendlyFireRanged"
                        end
                    end
                end
                
                if result.Instance.Name == "Head" then
                    _injury.CreateInjury(_injury.DamageType.Piercing, weaponData.Damage * (math.random(24, 32) / 10), player, result.Instance, true)
                else
                    _injury.CreateInjury(_injury.DamageType.Piercing, weaponData.Damage / 2, player, result.Instance, true)
                end
        
                local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                soundImpact.Parent = result.Instance
                soundImpact:Play()
        
                task.wait(soundImpact.TimeLength + 0.5)
                soundImpact:Destroy()
            else
                WeaponHelpers.GenerateSparklesOnImpact(result, nil, nil, player, nil, 40, 18, 0.1, 1.4, true, char)
        
                -- todo: terrain impact sound
                local soundImpact: Sound = nil
                if table.find(metalMaterials, result.Material) then
                    soundImpact = WeaponSounds["ImpactMetal".. tostring(math.random(1, 4))]:Clone()
                else soundImpact = WeaponSounds.BulletImpact:Clone() end
        
                soundImpact.Parent = result.Instance
                soundImpact:Play()
        
                task.wait(soundImpact.TimeLength + 0.5)
                soundImpact:Destroy()
            end

            sound.Played:Wait()
            sound:Destroy()
        end
    end

    WeaponHelpers.GenerateSparklesOnImpact = function(result, origin, direction, player, weapon, velocity, rate, size, lifetime, collideable, char, humanoid: false): ()
        if humanoid then
            local effect = rs.Effects.Injuries.BloodEffect:Clone()
            effect.CFrame = CFrame.lookAt(result.Position, result.Normal) * CFrame.Angles(0, 0, math.rad(90))
            effect.WeldConstraint.Part1 = result.Instance
    
            effect.Parent = result.Instance
            ds:AddItem(effect, lifetime * 2)
    
            for _, v in pairs(effect:GetDescendants()) do
                if v:IsA("ParticleEmitter") then
                    v:Emit(50)
                end
            end

            local client = player
            if pls:GetPlayerFromCharacter(result.Instance.Parent) ~= nil then
                client = pls:GetPlayerFromCharacter(result.Instance.Parent)
            end

            sss.ServerBindables.Injuries.FunnyDamageEvent:Fire(result.Instance.Parent)
            WeaponHelpers.TrySimulatePiercing(result, origin, direction, weapon, player, char)
            
            _sparkles.new({ Position = result.Position, Normal = result.Normal}, { Xmin = velocity, Xmax = velocity }, 
            { rate = rate, size = size, color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)),
            collideable = collideable, lightEmission = 0, lifetime = lifetime, trailLT = 0.16, client = client, touchedEvent = sss.ServerBindables.Injuries.BloodHitGround }):Emit()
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

            _sparkles.new({ Position = result.Position, Normal = result.Normal}, { Xmin = velocity, Xmax = velocity }, 
            { rate = rate, size = size, color = sparkColor, collideable = collideable, lightEmission = lightEmission, 
            lifetime = lifetime, trailLT = 0.16, client = player }):Emit()
        end
    end
    -- ]]

    -- [[ Weapon State Management
    WeaponHelpers.GetFiringState = function(player, weapon, instance): boolean
        local state = false

        local gunItem = player.Character:FindFirstChild(weapon)
        if gunItem then
            if instance:FindFirstChild("Data") then
                local data = require(instance:FindFirstChild("Data"))
                if data.Feeded and data.Aiming and data.CurrentFiringMode ~= "Safe" and not data.Softblocked and not data.Jammed then state = true end
            else
                error("[!> WEAPON HANDLER ERROR <!]: NO INSTANCE DATA DETECTED. DEBUG TRACE: weapon: ".. weapon.. " | player: ".. player.Name.. " | instance: ".. instance.Name)
            end
        end

        return state
    end

    WeaponHelpers.WeaponBlocked = function(instance): boolean
        local state = true
        if instance:FindFirstChild("Data") then
            local data = require(instance.Data)

            if not data.Aiming and not data.Softblocked then state = false end
        else
            error("[!> WEAPON HANDLER ERROR <!]: NO ITEM DATA DETECTED. DEBUG TRACE: weapon: ".. instance.Name.. " | parentPlayer: ".. instance.Parent.Parent.Name)
        end

        return state
    end
    -- ]]

    -- [[ Sound Management
    WeaponHelpers.PlaySound = function(char, weapon, sound): ()
        local maxVariety = 0
        for _, v in rs.Sounds.Weapons[_data.GetWeaponType(weapon)]:GetChildren() do
            if string.find(v.Name, sound) or v.Name == sound then maxVariety += 1 end
        end

        if maxVariety <= 0 then return end
        local variety = math.random(1, maxVariety)

        local soundItem = nil
        if maxVariety == 1 then
            soundItem = char.PlayedSounds:FindFirstChild(sound)
            if not soundItem then
                soundItem = rs.Sounds.Weapons[_data.GetWeaponType(weapon)][sound]:Clone()
                soundItem.Parent = char.PlayedSounds
            end
        else
            soundItem = char.PlayedSounds:FindFirstChild(sound.. tostring(variety))
            if not soundItem then
                soundItem = rs.Sounds.Weapons[_data.GetWeaponType(weapon)][sound.. tostring(variety)]:Clone()
                soundItem.Parent = char.PlayedSounds
            end
        end

        if soundItem ~= nil then soundItem:Play() end
    end
    -- ]]

    -- [[ Unequip Animations 
    WeaponHelpers["UnequipDC-17"] = function(player): ()
        AnimUpdateEv:FireClient(player, "UnequipDC-17", "new", { 
			animationId = WeaponHelpers.GetAnimation("DC-17", "Unequip"), animator = player.Character.Humanoid.Animator, speed = 1, 
            eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "HideWeapon", responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
		AnimUpdateEv:FireClient(player, "UnequipDC-17", "Play", { transitionTime = 0.2 })
    
        WeaponHelpers.PlaySound(player.Character, "DC-17", "Draw")
    
        coroutine.yield("HideWeapon")

        player.Character.Humanoid:UnequipTools()

        AnimUpdateEv:FireClient(player, "UnequipDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Stopped })
    
        return "Stopped"
    end
    -- ]]

    -- [[ Inspect Animations
    WeaponHelpers["InspectDC-17"] = function(player, weapon): ()
        local gunInHand = player.InHand:FindFirstChild(weapon.Parent.Name)
        if not gunInHand then
            error("[!> WEAPON HANDLER ERROR <!]: NO IN HAND ITEM DETECTED WHEN HANDLING InspectDC-17. DEBUG TRACE: weapon: ".. weapon.Name.. " | player: ".. player.Name)
            return
        end

        WeaponUIUpdate:FireClient(player, weapon.SafetyState.SafetyState, true)

        if require(gunInHand.Data).Jammed then
            WeaponUIUpdate:FireClient(player, weapon.MovingFrame.JammedStateLabel.JammedState, true)
        end
    
        local speedModifier = 1
        if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

        coroutine.yield("FirstSwoosh")
    
        AnimUpdateEv:FireClient(player, "InspectDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "SecondSwoosh", pauseOnTrigger = true })
        AnimUpdateEv:FireClient(player, "InspectDC-17", "Resume", { speed = 0.5 * speedModifier })
    
        local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Inspect")
        if sound then sound:Resume() end
        
        WeaponUIUpdate:FireClient(player, weapon.MovingFrame.FeedingStateLabel.FeedingState, true)

        coroutine.yield("SecondSwoosh")

        AnimUpdateEv:FireClient(player, "InspectDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "MagOut", pauseOnTrigger = true })
        AnimUpdateEv:FireClient(player, "InspectDC-17", "Resume", { speed = 0.5 * speedModifier })
        
        WeaponHelpers.PlaySound(player.Character, "DC-17", "DC-17MagOut")
    
        animTasks[weapon] = task.spawn(function()
            local magWeld = WeaponsStuffRig:FindFirstChild("Mag".. weapon.Parent.Name):Clone()
            local weldPart = player.Character:WaitForChild(magWeld.WeldPart.Value.Name)

            WeaponHelpers.UpdatePhysicalComposition(magWeld, require(gunInHand.Data).Mag, _data[weapon.Parent.Name].MagCap, true)
    
            WeaponHelpers.WeldThing(magWeld, weldPart, magWeld.WeldPart.Value.CFrame:Inverse() * magWeld.CFrame)
            magWeld.Parent = player.Character
    
            local mag = weapon.Mag.MagState
            mag.Parent = magWeld
    
            WeaponUIUpdate:FireClient(player, mag, true)
        end)

        return "MagOut"
    end
    -- ]]

    -- [[ Reload Animations
    WeaponHelpers["ReloadDC-17"] = function(player, tool, usedMag): ()
        WeaponHelpers.PlaySound(player.Character, "DC-17", "DC-17MagOut")

        local magWeld = WeaponsStuffRig:FindFirstChild("ReloadMag".. tool.Name):Clone()
        local weldPart = player.Character:WaitForChild(magWeld.WeldPart.Value.Name)

        local gunInHand = player.InHand:FindFirstChild(tool.Name)
        if gunInHand then
            WeaponHelpers.UpdatePhysicalComposition(magWeld, require(gunInHand.Data).Mag, _data[tool.Name].MagCap, true)
        end

        WeaponHelpers.WeldThing(magWeld, weldPart, magWeld.WeldPart.Value.CFrame:Inverse() * magWeld.CFrame)
        magWeld.Parent = player.Character

        task.delay(1.2, function()
            magWeld.Parent = workspace
            magWeld.Weld:Destroy()
    
            magWeld:SetNetworkOwner(player)
    
            magWeld.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * -20)
            + (player.Character.HumanoidRootPart.CFrame.RightVector * -20) + Vector3.new(0, 15, 0)
    
            local sound = rs.Sounds.Weapons.MagThrown:Clone()
            sound.Parent = magWeld
    
            sound:Play()
    
            magWeld:SetAttribute("Mag", require(gunInHand.Data).Mag)
            magWeld.Name = "Mag".. tool.Name

            if magWeld:GetAttribute("Mag") <= 0 then
                ds:AddItem(magWeld, 30)
            elseif magWeld:GetAttribute("Mag") > 0 then
                local script = rs.ItemInfo["Mag".. tool.Name].PickUpScript:Clone()
                local prompt = rs.ItemInfo["Mag".. tool.Name].ProximityPrompt:Clone()
                local name = rs.ItemInfo["Mag".. tool.Name].NameV:Clone()

                script.Parent, prompt.Parent, name.Parent = magWeld, magWeld, magWeld
            end
        end)

        AnimUpdateEv:FireClient(player, "ReloadDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "MagDraw" })

        coroutine.yield("MagDraw")

        WeaponHelpers.PlaySound(player.Character, "DC-17", "MagPullOut")

        magWeld = WeaponsStuffRig:FindFirstChild("ReloadMag".. tool.Name):Clone()
        weldPart = player.Character:WaitForChild(magWeld.WeldPart.Value.Name)

        WeaponHelpers.WeldThing(magWeld, weldPart, magWeld.WeldPart.Value.CFrame:Inverse() * magWeld.CFrame)
        magWeld.Parent = player.Character

        AnimUpdateEv:FireClient(player, "ReloadDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "MagIn" })

        coroutine.yield("MagIn")

        WeaponHelpers.PlaySound(player.Character, "DC-17", "MagReloadIn")

        require(gunInHand.Data).Mag = usedMag:GetAttribute("Mag")
        magWeld:Destroy()

        AnimUpdateEv:FireClient(player, "ReloadDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "DasEnde" })

        require(gunInHand.Data).Softblocked = false
        usedMag:Destroy()

        return "DasEnde"
    end
     -- ]]
end

local WeaponHandler = {} do
    WeaponHandler.__index = WeaponHandler

    function WeaponHandler.GetGunState(player, weapon, inHand): boolean
        return WeaponHelpers.GetFiringState(player, weapon, inHand)
    end

    function WeaponHandler.HandleEquiping(player, itemName): ()
        if player.Character:FindFirstChildOfClass("Tool") then return end

        local inAnim = Instance.new("BoolValue", player.InHand)
        inAnim.Name = "InventoryAnimation"

		local item = player.Inventory:FindFirstChild(itemName)
		if item then require(item.Data).Aiming = false
        else error("[!> WEAPON HANDLER ERROR <!]: NO ITEM DETECTED IN INVENTORY. DEBUG TRACE: itemName: ".. itemName.. " | player: ".. player.Name) end

        local speedModifier = 1
        if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

        AnimUpdateEv:FireClient(player, "Equip".. itemName, "new", { 
			animationId = WeaponHelpers.GetAnimation(itemName, "Equip"), animator = player.Character.Humanoid.Animator, speed = 1 * speedModifier, 
            eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "ShowWeapon", responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
		AnimUpdateEv:FireClient(player, "Equip".. itemName, "Play", { transitionTime = 0.4 })

        local connection = nil
		connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
			if trigger ~= "Keyframe" or pl ~= player then return end

			WeaponHelpers.PlaySound(player.Character, itemName, "Draw")

			local equipTool = rs.ItemInfo:FindFirstChild(itemName):FindFirstChildOfClass("Tool"):Clone()
			equipTool.Parent = player.Character

			player.Character.Humanoid:EquipTool(equipTool)
            item.Parent = player.InHand

			equipTool.Model.Barrel.MuzzleFlash:Destroy()

            if require(item.Data).Jammed == true then
                local anim: AnimationTrack = equipTool.Model.AnimationController.Animator:LoadAnimation(equipTool.Model.AnimationController.Shooting)
    
                anim:Play()
                anim:AdjustSpeed(0)

                anim.TimePosition = 0.28

                WeaponHelpers.UpdatePhysicalComposition(equipTool.Model.MovingFrame, require(item.Data).Mag, _data[equipTool.Name].MagCap)
            else
                equipTool.Model.MovingFrame.JamShell:Destroy()
            end

			AnimUpdateEv:FireClient(player, "Equip".. itemName, "SubscribeOnEvent", { event = _animate.AnimationEvents.Stopped })

			task.delay(0.2 / speedModifier, function()
				WeaponHelpers.PlaySound(player.Character, itemName, "Swing")
			end)

            local connection2 = nil
			connection2 = AnimUpdateEv.OnServerEvent:Connect(function(pl2, trigger2)
				if trigger2 ~= "Stopped" or pl2 ~= player then return end

				require(item.Data).Softblocked = false

                require(item.Data).AdditionalJamChance = 0
                require(item.Data).AdditionalMuzzleChance = 0

                inAnim:Destroy()

                connection:Disconnect()
                connection2:Disconnect()
			end)
		end)
    end

    function WeaponHandler.HandleUnequiping(player, itemName): ()
        local item = player.InHand:FindFirstChild(itemName)
        if item then
            if WeaponHelpers.WeaponBlocked(item) then return end

            sss.ServerBindables.Inventory.ItemPickUpEvent:Fire(item, player)
            require(item.Data).Softblocked = true
        else
            error("[!> WEAPON HANDLER ERROR <!]: NO IN HAND ITEM DETECTED. DEBUG TRACE: itemName: ".. itemName.. " | player: ".. player.Name)
        end

        WeaponHelpers.PlaySound(player.Character, itemName, "Swing")

        local taskCoro = coroutine.create(WeaponHelpers["Unequip".. itemName])
        coroutine.resume(taskCoro, player)

        local connection = nil
        connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
            if pl ~= player then return end

            coroutine.resume(taskCoro, player)
            if trigger == "Stopped" then
                AnimUpdateEv:FireClient(player, "Unequip"..itemName, "Stop", { transitionTime = 0.2 })

                connection:Disconnect()
            end
        end)
    end

    function WeaponHandler.HandleReloading(player, tool): ()
        local InHandItem = player.InHand:FindFirstChild(tool.Name)
        if not InHandItem then return end

        if not InHandItem:FindFirstChild("Data") then return end
        if WeaponHelpers.WeaponBlocked(InHandItem) then return end

        if require(InHandItem.Data).Mag == _data[tool.Name].MagCap then return end

        local mag = player.Inventory:FindFirstChild("Mag".. tool.Name)
        if not mag then return end

        ServerAimedEv:Fire(player, true)
        require(InHandItem.Data).Softblocked = true

        local speedModifier = 1
        if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

        AnimUpdateEv:FireClient(player, "Reload".. tool.Name, "new", { 
			animationId = WeaponHelpers.GetAnimation(tool.Name, "Reload"), animator = player.Character.Humanoid.Animator, speed = 0.87 * speedModifier, 
            eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "MagOut", responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
		AnimUpdateEv:FireClient(player, "Reload".. tool.Name, "Play", { transitionTime = 0.27 })

        WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")

        local taskCoro = coroutine.create(WeaponHelpers["Reload".. tool.Name])
        coroutine.resume(taskCoro, player, tool, mag)

        local connection = nil
        connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
            if trigger ~= "Keyframe" or pl ~= player then return end
    
            local _, result = coroutine.resume(taskCoro, player, tool, mag)
            if result == "DasEnde" then
                ServerAimedEv:Fire(player, false)
                AnimUpdateEv:FireClient(player, "Reload".. tool.Name , "Stop", { transitionTime = 0.4 })

                connection:Disconnect()
            end
        end)
    end

    function WeaponHandler.HandleInspecting(player, state, tool): ()
        local model = tool.Model
        if state then
            local InHandItem = player.InHand:FindFirstChild(tool.Name)
            if not InHandItem then 
                error("[!> WEAPON HANDLER ERROR <!]: NO IN HAND ITEM DETECTED. DEBUG TRACE: tool: ".. tool.Name.. " | player: ".. player.Name)
                return 
            end

            if not InHandItem:FindFirstChild("Data") then return end
            if WeaponHelpers.WeaponBlocked(InHandItem) then return end

            WeaponValueChanged:FireClient(player, "Mag", require(InHandItem.Data).Mag, model)
            WeaponValueChanged:FireClient(player, "Safety", require(InHandItem.Data).CurrentFiringMode, model)
            WeaponValueChanged:FireClient(player, "Feeded", require(InHandItem.Data).Feeded, model)
                    
            require(InHandItem.Data).Softblocked = true

            local sound = player.Character.PlayedSounds:FindFirstChild("DC-17Inspect")
            if not sound then
                sound = rs.Sounds.Weapons.Secondary["DC-17Inspect"]:Clone()
                sound.Parent = player.Character.PlayedSounds
            end

            ServerAimedEv:Fire(player, true)
    
            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")
            sound:Play()
    
            local speedModifier = 1
            if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

            task.delay(0.5 / speedModifier, function()
                sound:Pause()
            end)

            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "Inspect"), animator = player.Character.Humanoid.Animator, speed = 0.5 * speedModifier, 
                eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "FirstSwoosh", pauseOnTrigger = true, responseEvent = AnimUpdateEv })
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "Play", { transitionTime = 0.4 })
    
            local taskCoro = coroutine.create(WeaponHelpers["Inspect".. tool.Name])
            coroutine.resume(taskCoro, player, model)
    
            local connection = nil
            connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
                if trigger ~= "Keyframe" or pl ~= player then return end
    
                task.wait(0.6 / speedModifier)
        
                local _, result = coroutine.resume(taskCoro, player, model)
                if result == "MagOut" then
                    connection:Disconnect()
                end
            end)
        else
            if animTasks[tool] ~= nil then
                task.cancel(animTasks[tool])
            end

            local speedModifier = 1
            if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "SubscribeOnEvent", { event = _animate.AnimationEvents.Stopped })
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "UpdateClientCallback", { callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "Resume", { speed = 0.5 * speedModifier })
    
            local mag = player.Character:FindFirstChild("Mag".. tool.Name)
    
            WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, false)
            WeaponUIUpdate:FireClient(player, model.MovingFrame.FeedingStateLabel.FeedingState, false)
            WeaponUIUpdate:FireClient(player, model.MovingFrame.JammedStateLabel.JammedState, false)
    
            task.delay(0.2 / speedModifier, function() WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "MagIn") end)
    
            if mag and mag:FindFirstChild("MagState") then
                WeaponUIUpdate:FireClient(player, mag.MagState, false)
                task.delay(0.7, function()
                    if mag:FindFirstChild("MagState") then mag.MagState.Parent = model.Mag end
                    mag:Destroy()
                end)
            elseif mag and not mag:FindFirstChild("MagState") then
                task.delay(0.7, function()
                    mag:Destroy()
                end)
            end
    
            local connection2 = nil
            connection2 = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
                if trigger ~= "Stopped" or pl ~= player then return end
    
                local gunInHand = player.InHand:FindFirstChild(tool.Name)
                if gunInHand then require(gunInHand.Data).Softblocked = false end

                ServerAimedEv:Fire(player, false)
    
                connection2:Disconnect()
            end)
        end
    end

    function WeaponHandler.HandleSafety(player, tool, msg): ()
        local inHandItem = player.InHand:FindFirstChild(tool.Name)
        if not inHandItem then return end

        if not inHandItem:FindFirstChild("Data") then return end
        if require(inHandItem.Data).Softblocked and msg == "SSS" then return end

        for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
            if v.Animation.AnimationId == WeaponHelpers.GetAnimation(tool.Name, "Slide") then return end
        end

        WeaponValueChanged:FireClient(player, "Safety", require(inHandItem.Data).CurrentFiringMode, tool.Model)
        WeaponUIUpdate:FireClient(player, tool.Model.SafetyState.SafetyState, true)

        if msg == "SSS" then
            require(inHandItem.Data).Softblocked = true

            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")

            AnimUpdateEv:FireClient(player, "SafetyStart".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "SafetyStart"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "End", pauseOnTrigger = true, responseEvent = AnimUpdateEv })
            AnimUpdateEv:FireClient(player, "SafetyStart".. tool.Name, "Play", { transitionTime = 0.37 })

            local connection = nil
            connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
                if player ~= pl or trigger ~= "Keyframe" then return end

                AnimUpdateEv:FireClient(player, "SafetyStart".. tool.Name, "Pause")
                connection:Disconnect()
            end)
            
        else
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Safety")

            AnimUpdateEv:FireClient(player, "SafetyStart".. tool.Name, "Stop", { transitionTime = 0 })

            AnimUpdateEv:FireClient(player, "SafetyEnd".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "SafetyEnd"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "SafetyEnd".. tool.Name, "Play", { transitionTime = 0 })

            if table.find(require(inHandItem.Data).PossibleFiringModes, msg) ~= nil then
                require(inHandItem.Data).CurrentFiringMode = msg
            end

            WeaponUIUpdate:FireClient(player, tool.Model.SafetyState.SafetyState, false)

            require(inHandItem.Data).Softblocked = false
        end 
    end

    function WeaponHandler.HandleAiming(player, tool, state): ()
        local inHandItem = player.InHand:FindFirstChild(tool.Name)
        if not inHandItem then return end

        if not inHandItem:FindFirstChild("Data") then
            error("[!> WEAPON HANDLER ERROR <!]: NO IN HAND ITEM DATA DETECTED. DEBUG TRACE: tool: ".. tool.Name.. " | player: ".. player.Name)
            return
        end

        if require(inHandItem.Data).Softblocked then return end

        if state then
            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")
    
            require(inHandItem.Data).Aiming = true
            storedGrips[tool] = tool.Grip
    
            ts:Create(tool, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Grip = WeaponsStuffRig[tool.Name.. "BetterGrip"].Grip}):Play()
    
            AnimUpdateEv:FireClient(player, "StartAim".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "StartAim"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "StartAim".. tool.Name, "Play", { transitionTime = 0.24 })
    
            ServerAimedEv:Fire(player, true)
        else
            task.delay(1, function() require(inHandItem.Data).Aiming = false end)
    
            ts:Create(tool, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
    
            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")
    
            AnimUpdateEv:FireClient(player, "StopAim".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "StopAim"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "StopAim".. tool.Name, "Play", { transitionTime = 0.24 })
    
            ServerAimedEv:Fire(player, false)
        end
    end

    function WeaponHandler.HandleReadyingUp(player, tool): ()
        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        if require(inHandGun.Data).Softblocked then return end

        for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
            if v.Animation.AnimationId == WeaponHelpers.GetAnimation(tool.Name, "Slide") then return end
        end

        if require(inHandGun.Data).Mag > 0 and require(inHandGun.Data).Feeded == false then
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Slide")

            AnimUpdateEv:FireClient(player, "Slide".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "Slide"), animator = player.Character.Humanoid.Animator, speed = 0.7, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "Slide".. tool.Name, "Play", { transitionTime = 0.4 })

            local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.Shooting)
    
            anim:Play()
            anim:AdjustSpeed(2)

            if require(inHandGun.Data).Jammed then
                local jamShell = tool.Model.MovingFrame:FindFirstChild("JamShell")
                if jamShell then jamShell:Destroy() end

                require(inHandGun.Data).Jammed = false

                WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, false, true)

                local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
                casing.PewPewThing:Destroy()
            
                casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
                casing.Parent = workspace
            
                casing:SetNetworkOwner(player)
        
                casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                    + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * -8) + Vector3.new(0, 15, 0)

                player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet

                for _, v in tool.Model.AnimationController.Animator:GetPlayingAnimationTracks() do
                    if v.Animation.AnimationId == "rbxassetid://16703537364" then
                        v:AdjustSpeed(2)
                    end
                end
        
                for _, vv in inHandGun.AnimationController.Animator:GetPlayingAnimationTracks() do
                    if vv.Animation.AnimationId == "rbxassetid://16703537364" then
                        vv:AdjustSpeed(2)
                    end
                end
                inHandGun.JamShell:Destroy()
            end

            require(inHandGun.Data).Feeded = true
            require(inHandGun.Data).Mag -= 1
        end
    end

    function WeaponHandler.HandleShooting(player, tool, mousePos, target, char: false): ()
        local itemInfo = rs.ItemInfo:FindFirstChild(tool.Name)
        if not itemInfo then return end

        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        local data = require(inHandGun:FindFirstChild("Data"))
    
        if data.Shooting or mousePos == nil then return end
        if not data.Feeded then
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "NoFeed")
            return
        end
    
        local damage = _data[tool.Name].Damage
        local range = _data[tool.Name].Range
    
        local bulletSpawnPoint = tool.Model.MovingFrame.BulletSpawnHere
    
        local direction = (mousePos - bulletSpawnPoint.Position) * range
        if player.Character.Humanoid.MoveDirection.Magnitude > 0 then
            local actualPos = mousePos + Vector3.new(math.random(1, 4), math.random(1, 4), math.random(1, 4))

            direction = (actualPos - bulletSpawnPoint.Position) * range
        end
    
        local rayParams = RaycastParams.new()
        rayParams.FilterDescendantsInstances = {player.Character}
        if char then rayParams.FilterType = Enum.RaycastFilterType.Include else rayParams.FilterType = Enum.RaycastFilterType.Exclude end
    
        local result = workspace:Raycast(bulletSpawnPoint.Position, direction, rayParams)
    
        local bullet = itemInfo.Bullet:Clone()
        bullet.CFrame = bulletSpawnPoint.CFrame
        bullet.Owner.Value = player
        bullet.Parent = workspace
    
        local bulletLifeTime = 0.12 * ((direction / range).Magnitude) / 75
    
        local flashCreated = 0.27 + data.AdditionalMuzzleChance >= math.random(0, 100) / 100

        local source = itemInfo:FindFirstChildOfClass("Tool")
        if source and flashCreated then
            local flash = source.Model.Barrel.MuzzleFlash:Clone()
    
            local weldPart = tool.Model:WaitForChild(flash.WeldPart.Value.Name)
    
            flash:PivotTo(flash:GetPivot() * CFrame.Angles(0, 0, math.random(0, 15)))
    
            WeaponHelpers.WeldModel(flash, weldPart, flash.WeldPart.Value.CFrame:Inverse() * flash.PrimaryPart.CFrame)
            flash.Parent = tool.Model.Barrel
    
            flash.WeldPart:Destroy()
        end
    
        if flashCreated then
            for _, v in tool.Model.Barrel.MuzzleFlash:GetChildren() do
                v.Transparency = 0.02
            end
            tool.Model.Barrel.MuzzleFlash.FrontFace.ShootLight.Enabled = true
            tool.Model.Barrel.MuzzleFlash.FrontFace.Attachment.Funny.Enabled = true
        end
    
        local gunSmoke = tool.Model.MovingFrame.BulletSmokeHere.SmokeEffect
        gunSmoke:Emit(70)
        
        if flashCreated then
            task.delay(0.2, function()
                if tool:FindFirstChild("Model") == nil then return end
    
                for _, v in tool.Model.Barrel.MuzzleFlash:GetChildren() do
                    task.spawn(function()
                        ts:Create(v, TweenInfo.new(0.3), { Transparency = 1 }):Play()
                    end)
                end
        
                task.delay(0.14, function()
                    ts:Create(tool.Model.Barrel.MuzzleFlash.FrontFace.ShootLight, TweenInfo.new(0.26), { Brightness = 0 }):Play()
                    ts:Create(tool.Model.Barrel.MuzzleFlash.FrontFace.Attachment.Funny, TweenInfo.new(0.26), { Brightness = 0 }):Play()
                end)
            end)
            data.AdditionalMuzzleChance = math.clamp(data.AdditionalMuzzleChance - 0.12, 0, 1)
        else data.AdditionalMuzzleChance = math.clamp(data.AdditionalMuzzleChance + 0.17, 0, 1) end
    
        WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Shoot")
    
        RecoilEvent:FireClient(player, 5, 0.1, 0.5)
        AnimUpdateEv:FireClient(player, "Fire".. tool.Name, "new", { 
            animationId = WeaponHelpers.GetAnimation(tool.Name, "Fire"), animator = player.Character.Humanoid.Animator, speed = 1, 
            eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
        AnimUpdateEv:FireClient(player, "Fire".. tool.Name, "Play", { transitionTime = 0 })
    
        local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.Shooting)
    
        anim:Play()
        anim:AdjustSpeed(2)
    
        _sparkles.new({ Position = bulletSpawnPoint.Position, CFrame = tool.Model.MovingFrame.EjectionPoint.CFrame}, 
        { Xmin = 40, Xmax = 92, Ymin = -16, Ymax = 16, Zmin = 32, Zmax = 58 }, { rate = math.random(18, 35), size = 0.1, 
        color = ColorSequence.new(Color3.fromRGB(255, 130, 120), Color3.fromRGB(235, 170, 140)),
        collideable = true, lightEmission = 1, lifetime = 1.4, trailLT = 0.04, client = player }):Emit("Shoot")
    
        local jammed = (math.random(0, 100) / 100) <= _data[tool.Name].JamChance + data.AdditionalJamChance
        if not jammed then
            local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
            casing.PewPewThing:Destroy()
        
            casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
            casing.Parent = workspace
        
            casing:SetNetworkOwner(player)
    
            casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * -8) + Vector3.new(0, 15, 0)
    
            player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
    
            ds:AddItem(casing, 18)
            casing.Touched:Once(function()
                local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                casingSound.Parent = casing
        
                casingSound:Play()
            end)
        else
            data.Jammed = true

            data.Mag -= 1
            player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet

            task.delay(0.14, function()
                anim:AdjustSpeed(0)
            end)

            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")

            WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, true, true)

            if source then
                local casing = source.Model.MovingFrame.JamShell:Clone()
        
                local weldPart = tool.Model:WaitForChild(casing.WeldPart.Value.Name)
        
                WeaponHelpers.WeldThing(casing, weldPart, casing.WeldPart.Value.CFrame:Inverse() * casing.CFrame)
                casing.Parent = tool.Model.MovingFrame
        
                casing.WeldPart:Destroy()
            end

            local animationContrl = inHandGun:FindFirstChild("AnimationController")
            if not animationContrl then 
                animationContrl = rs.ItemInfo[tool.Name][tool.Name].Model.AnimationController:Clone()
                animationContrl.Parent = inHandGun
            end

            local Funny = inHandGun:FindFirstChild("HumanoidRootPart")
            if not Funny then
                inHandGun.Handle.Name = "HumanoidRootPart"

                Funny = inHandGun.HumanoidRootPart:Clone()
                Funny.Parent = inHandGun
                Funny.Name = "Handle"

                for _, v in Funny:GetChildren() do v:Destroy() end
                local weldConstraint = Instance.new("WeldConstraint")
                weldConstraint.Part0 = Funny
                weldConstraint.Part1 = inHandGun.HumanoidRootPart
                weldConstraint.Parent = Funny
            end

            local animS = animationContrl.Animator:LoadAnimation(animationContrl.Shooting)

            animS:Play()
            animS:AdjustSpeed(0)

            animS.TimePosition = 0.28

            local partA = rs.ItemInfo[tool.Name][tool.Name].Model.MovingFrame.JamShell:Clone()
            partA.MovingFrame:Destroy()

            local partB = inHandGun:FindFirstChild(partA.WeldPart.Value.Name)

            partA.CFrame = partB.CFrame * (partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)

            local weldConstraint = Instance.new("WeldConstraint")
            weldConstraint.Part0 = partA
            weldConstraint.Part1 = partB
            weldConstraint.Parent = partA

            partA.Parent = inHandGun
        end
    
        data.Feeded = false
        data.Shooting = true
    
        ts:Create(bullet, TweenInfo.new(bulletLifeTime),
            { CFrame = CFrame.new(mousePos) * bulletSpawnPoint.CFrame.Rotation, Size = Vector3.new(bullet.Size.X, bullet.Size.Y, 10) }):Play()

        data.AdditionalJamChance += _data[tool.Name].AddJamChancePerShot
    
        local lifetime = 1
        if not target then
            lifetime = bulletLifeTime
        end
    
        ds:AddItem(bullet, lifetime)
    
        local smoke = tool.Model.MovingFrame.GunSmoke.SmokeEffect
        local chamberSmoke = tool.Model.MovingFrame.AdditionalGunSmoke.SmokeEffect
    
        if smokeTasks[tool] ~= nil then
            task.cancel(smokeTasks[tool])
        end

        smokeTasks[tool] = task.spawn(function()
            local leftoverSmoke = storedSmokes[tool]
            if leftoverSmoke == nil then
                leftoverSmoke = tool.Model.MovingFrame.MuzzleFlash:Clone()
                leftoverSmoke.Anchored = true
                leftoverSmoke.Parent = workspace

                storedSmokes[tool] = leftoverSmoke

                ds:AddItem(leftoverSmoke, 30)
                leftoverSmoke.Destroying:Once(function()
                    storedSmokes[tool] = nil
                    if smokeTasks[tool] ~= nil then task.cancel(smokeTasks[tool]) end
                end)
            else
                ds:AddItem(leftoverSmoke, 30)
            end
            
            leftoverSmoke.Smoke.Enabled = true
            task.wait(2)
    
            smoke.Enabled = true
            chamberSmoke.Enabled = true
    
            task.wait(3)
    
            smoke.Enabled = false
            chamberSmoke.Enabled = false
    
            data.AdditionalJamChance = 0
            data.AdditionalMuzzleChance = 0

            task.wait(7)

            leftoverSmoke.Smoke.Enabled = false

        end)
    
        if data.Mag > 0 and not data.Jammed then
            tool.Model.MovingFrame.Bullet.Shell.Transparency = 0
            tool.Model.MovingFrame.Bullet.PewPewThing.Transparency = 0
    
            task.delay(0.4, function()
                data.Mag -= 1
                data.Feeded = true

                data.Shooting = false
            end)
        else
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")
            
            data.Shooting = false
    
            tool.Model.MovingFrame.Bullet.Shell.Transparency = 1
            tool.Model.MovingFrame.Bullet.PewPewThing.Transparency = 1
    
            if smokeTasks[tool] ~= nil then
                task.cancel(smokeTasks[tool])
            end
    
            smokeTasks[tool] = task.spawn(function()
                local leftoverSmoke = storedSmokes[tool]
                if leftoverSmoke == nil then
                    leftoverSmoke = tool.Model.MovingFrame.MuzzleFlash:Clone()
                    leftoverSmoke.Anchored = true
                    leftoverSmoke.Parent = workspace
    
                    storedSmokes[tool] = leftoverSmoke
    
                    ds:AddItem(leftoverSmoke, 30)
                    leftoverSmoke.Destroying:Once(function()
                        storedSmokes[tool] = nil
                        if smokeTasks[tool] ~= nil then task.cancel(smokeTasks[tool]) end
                    end)
                else
                    ds:AddItem(leftoverSmoke, 30)
                end
                
                leftoverSmoke.Smoke.Enabled = true
        
                smoke.Enabled = true
                chamberSmoke.Enabled = true
        
                task.wait(3)
        
                smoke.Enabled = false
                chamberSmoke.Enabled = false
        
                data.AdditionalJamChance = 0
                data.AdditionalMuzzleChance = 0
    
                task.wait(7)
    
                leftoverSmoke.Smoke.Enabled = false
    
            end)
        end
    
        if flashCreated then
            task.delay(0.7, function()
                if tool:FindFirstChild("Model") then tool.Model.Barrel.MuzzleFlash:Destroy() end
            end)
        end

        if result == nil then return end

        local humanoid = result.Instance.Parent:FindFirstChild("Humanoid")
        if humanoid then
            WeaponHelpers.GenerateSparklesOnImpact(result, bulletSpawnPoint.Position, direction, player, tool.Name, 6, math.random(1, 2), 0.27, 2, true, char, true)
    
            local causeOfDeath = result.Instance.Parent:FindFirstChild("CauseOfDeath")
            if causeOfDeath then
                if char then causeOfDeath.Value = "Why?" else
                    if require(pls:GetPlayerFromCharacter(result.Instance.Parent).PlayerData).Rogue then
                        causeOfDeath.Value = "FriendlyFireRogue"
                    else
                        causeOfDeath.Value = "FriendlyFireRanged"
                    end
                end
            end
            
            local targetPlr = pls:GetPlayerFromCharacter(result.Instance.Parent)
            if targetPlr ~= nil then
                if require(targetPlr.PlayerData).Rogue == false then
                    require(player.PlayerData).Rogue = true
                end
            end

            if result.Instance.Name == "Head" then
                _injury.CreateInjury(_injury.DamageType.Piercing, damage * 5, player, result.Instance, true)
            else
                _injury.CreateInjury(_injury.DamageType.Piercing, damage, player, result.Instance, true)
            end
    
            local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
            soundImpact.Parent = result.Instance
    
            repeat task.wait() until soundImpact.IsLoaded
            soundImpact:Play()
    
            task.wait(soundImpact.TimeLength + 0.5)
            soundImpact:Destroy()
        else
            WeaponHelpers.GenerateSparklesOnImpact(result, bulletSpawnPoint.Position, direction, player, tool.Name, 40, 18, 0.1, 1.4, true, char)
    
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
    end
end

return WeaponHandler