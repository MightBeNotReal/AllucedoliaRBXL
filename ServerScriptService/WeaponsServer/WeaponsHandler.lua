-- [[ Services and modules
local RunService = game:GetService("RunService")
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
local _item = require(sss.ItemServer.ItemHandler)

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

local bloodSplatters = {
    "rbxassetid://195871208",
    "rbxassetid://195871375",
    "rbxassetid://6533522632",
    "rbxassetid://6533523200",
    "rbxassetid://6533522408"
}

local sprayedBloodIds = {
    "rbxassetid://6533577611",
    "rbxassetid://6533576652",
    "rbxassetid://6533576407",
    "rbxassetid://6533576652",
    "rbxassetid://508050994",
    "rbxassetid://508050980",
    "rbxassetid://195871375"
}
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
        if type(_data[weapon].Animations[action]) == "string" then
            return _data[weapon].Animations[action]
        elseif type(_data[weapon].Animations[action]) == "table" then
            return _data[weapon].Animations[action][math.random(1, #_data[weapon].Animations[action])]
        end
    end

    WeaponHelpers.TrySimulatePiercing = function(result: RaycastResult, origin, direction, weapon, player, char): ()
        if origin == nil then return end

        local weaponData = _data[weapon]
        local limbType = _injury.GetLimbType(result.Instance)

        if math.random(0, 100) / 100 <= (weaponData.PenetrationChance + _data.PenetrationPenaltyBodyParts[limbType]) then
            _injury.CreateInjury(_injury.DamageType.NotPiercing, weaponData.Damage, player, result.Instance, false)

            if result.Instance.Name ~= "Head" then
                local params1 = RaycastParams.new()
                params1.FilterDescendantsInstances = {result.Instance.Parent}
                params1.FilterType = Enum.RaycastFilterType.Include
    
                local originNew = result.Position + player.Character.Head.CFrame.LookVector * 2
                local visualiseRay = workspace:Raycast(originNew, -player.Character.Head.CFrame.LookVector * 20, params1)
                WeaponHelpers.VisualiseBulletHole(visualiseRay, player, weapon)
            end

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
                WeaponHelpers.GenerateEffectsOnImpact(result, nil, nil, player, weapon, 6, math.random(1, 2), 0.27, 2, true, char, true)
        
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
                    _injury.CreateInjury(_injury.DamageType.Piercing, 120, player, result.Instance, true)
                else
                    _injury.CreateInjury(_injury.DamageType.Piercing, weaponData.Damage / 2, player, result.Instance, true)
                end
        
                local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                soundImpact.Parent = result.Instance
                soundImpact:Play()
        
                task.wait(soundImpact.TimeLength + 0.5)
                soundImpact:Destroy()
            else
                WeaponHelpers.GenerateEffectsOnImpact(result, nil, nil, player, weapon, 40, 18, 0.1, 1.4, true, char)
        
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

    WeaponHelpers.VisualiseBulletHole = function(result: RaycastResult, player: Player, weapon): ()
        local weaponData = _data[weapon]

        if weaponData.HoleVisuals == "Small" then
            if result.Instance.Name == "Head" then
                result.Instance.Transparency = 1
                result.Instance.face:Destroy()

                result.Instance.CollisionGroup = "NoGunRaycast"

                for _ = 0, math.random(4, 9) do
                    local gut = rs.Effects.Injuries.Guts["Meat".. math.random(1, 3)]:Clone()
                    gut.Position = result.Position
                    gut.Parent = workspace

                    gut.Size = gut.Size * math.random(1.2, 2.4)
    
                    gut:ApplyImpulse(Vector3.new(math.random(-2, 2), 3, math.random(-2, 2)))
                    ds:AddItem(gut, math.random(12, 20))
                end

                local gorModel = rs.Effects.Injuries.GoreModels["HeadGor".. math.random(1, 3)]:Clone()
                gorModel.CFrame = result.Instance.CFrame
                gorModel.Parent = result.Instance.Parent

                local bloodEffect = rs.Effects.Injuries.BIGBloodStream:Clone()
                bloodEffect.CFrame = result.Instance.CFrame * CFrame.Angles(0, 0, math.rad(-90))
                bloodEffect.Parent = gorModel

                local sound = rs.Sounds.Injuries.Sadly:Clone()
                sound.Parent = bloodEffect
                sound:Play()

                task.delay(32, function()
                    bloodEffect.Attachment.bloodParticle_1.Enabled = false
                    bloodEffect.Attachment.bloodParticle_2.Enabled = false

                    sound:Stop()

                    task.wait(4)
                    bloodEffect:Destroy()
                end)

                task.spawn(function()
                    local accumulated = 0
                    local nextStop = 1.2
    
                    local connect = nil
                    connect = RunService.Heartbeat:Connect(function(deltaTime)
                        accumulated += deltaTime
                        if accumulated > nextStop then
                            nextStop = math.random(400, 1200) / 1000
                            accumulated = 0
    
                            local params = RaycastParams.new()
                            params.FilterDescendantsInstances = {result.Instance.Parent}
                            params.FilterType = Enum.RaycastFilterType.Exclude
                        
                            local raycast = workspace:Raycast(result.Instance.Position, Vector3.new(0, -10, 0), params)
                            if raycast == nil then return end
                
                            local position = raycast.Position
                            for _ = math.random(1, 4), 0, -1 do
                                local part = Instance.new("Part", raycast.Instance)
                            
                                part.Size = Vector3.new(math.random(36, 48) / 10, 0.08, math.random(36, 48) / 10)
                                part.CFrame = CFrame.lookAt(position + Vector3.new(math.random(9, 27) / 10, 0, math.random(9, 27) / 10), part.Position)
                            
                                part.Material = Enum.Material.Metal
                            
                                part.Anchored = true
                            
                                part.Transparency = 1
                            
                                part.CanCollide = false
                                part.CanQuery = false
                            
                                local decal = Instance.new("Decal", part)
                                decal.Transparency = -0.5
                                decal.Texture = bloodSplatters[math.random(1, #bloodSplatters)]
                                decal.Face = Enum.NormalId.Top
                            
                                decal.Color3 = Color3.fromRGB(255, 0, 0)
                            
                                ds:AddItem(part, 24)
                            end
                        end
                    end)
    
                    task.delay(math.random(32), function() connect:Disconnect() end)
                end)

                local skinColor = result.Instance.Parent.Humanoid.HumanoidDescription.HeadColor
                if gorModel:FindFirstChild("Skin") then
                    gorModel.Skin.Color = skinColor
                else gorModel.Color = skinColor end
                
                local weldConstraint = Instance.new("WeldConstraint")
                weldConstraint.Name = "Weld"
                weldConstraint.Part0 = result.Instance
                weldConstraint.Part1 = gorModel
                weldConstraint.Parent = gorModel

                local weldConstraint2 = Instance.new("WeldConstraint")
                weldConstraint2.Name = "Weld"
                weldConstraint2.Part0 = gorModel
                weldConstraint2.Part1 = bloodEffect
                weldConstraint2.Parent = bloodEffect

                local fuckTheseAccessories = { 
                    Enum.AccessoryType.Hat, Enum.AccessoryType.Face, Enum.AccessoryType.Hair, 
	                Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash }
                for _, v in result.Instance.Parent:GetChildren() do
                    if v:IsA("Accessory") then
                        if table.find(fuckTheseAccessories, v.AccessoryType) then v:Destroy() end
                    end
                end
            else
                if result.Instance.Name ~= "HumanoidRootPart" then result.Instance.Transparency = 0.001 end

                local effect = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
                local weldConstraint = Instance.new("WeldConstraint")
                weldConstraint.Name = "Weld"
                weldConstraint.Part0 = result.Instance
                weldConstraint.Part1 = effect
                weldConstraint.Parent = effect

                effect.CFrame = CFrame.new(result.Position, result.Position + result.Normal) * CFrame.Angles(0, math.rad(-90), 0)
                effect.CFrame = effect.CFrame + effect.CFrame.RightVector * 0.094

                effect.Parent = workspace

                local edgeCheckBox = result.Instance:Clone()
                edgeCheckBox.Parent = result.Instance
                edgeCheckBox.Name = result.Instance.Name.. " [EdgeCheck]"
                edgeCheckBox.Size = Vector3.new(edgeCheckBox.Size.X - 0.33, edgeCheckBox.Size.Y - 0.33, edgeCheckBox.Size.Z - 0.33)
                edgeCheckBox.Position = result.Instance.Position

                local params = OverlapParams.new()
                params.FilterDescendantsInstances = {result.Instance.Parent}
                params.FilterType = Enum.RaycastFilterType.Exclude

                local delayS = math.random(21, 32)

                local names = { "Hole1", "Hole2", "Hole3", "Hole4" }
                for _, v in workspace:GetPartsInPart(edgeCheckBox, params) do
                    if table.find(names, v.Name) then
                        effect.Parent = result.Instance 

                        local bloodEffect = rs.Effects.Injuries.BloodStream:Clone()
                        local weldConstraint2 = Instance.new("WeldConstraint")
                        weldConstraint2.Name = "Weld"
                        weldConstraint2.Part0 = result.Instance
                        weldConstraint2.Part1 = bloodEffect
                        weldConstraint2.Parent = bloodEffect

                        bloodEffect.CFrame = CFrame.new(result.Position, result.Position + result.Normal) * CFrame.Angles(0, math.rad(-90), 0)
                        bloodEffect.Parent = result.Instance

                        task.delay(delayS, function() bloodEffect:Destroy() end)
                    else effect:Destroy() end
                end
                edgeCheckBox:Destroy()

                for _ = 0, math.random(1, 2) do
                    local gut = rs.Effects.Injuries.Guts["Meat".. math.random(1, 3)]:Clone()
                    gut.Position = result.Position
                    gut.Parent = workspace
    
                    gut:ApplyImpulse(Vector3.new(math.random(-2, 2), 3, math.random(-2, 2)))
                    ds:AddItem(gut, math.random(12, 20))
                end
                
                task.spawn(function()
                    local accumulated = 0
                    local nextStop = 1.2
    
                    local connect = nil
                    connect = RunService.Heartbeat:Connect(function(deltaTime)
                        accumulated += deltaTime
                        if accumulated > nextStop then
                            nextStop = math.random(400, 1200) / 1000
                            accumulated = 0
    
                            local params = RaycastParams.new()
                            params.FilterDescendantsInstances = {result.Instance.Parent}
                            params.FilterType = Enum.RaycastFilterType.Exclude
                        
                            local raycast = workspace:Raycast(result.Instance.Position, Vector3.new(0, -10, 0), params)
                            if raycast == nil then return end
                        
                            local position = raycast.Position
                            local part = Instance.new("Part", raycast.Instance)
                        
                            part.Size = Vector3.new(math.random(120, 210) / 100, 0.08, math.random(120, 210) / 100)
                            part.CFrame = CFrame.lookAt(position + Vector3.new(math.random(1, 3) / 10, 0, math.random(1, 3) / 10), part.Position)
                        
                            part.Material = Enum.Material.Metal
                        
                            part.Anchored = true
                        
                            part.Transparency = 1
                        
                            part.CanCollide = false
                            part.CanQuery = false
                        
                            local decal = Instance.new("Decal", part)
                            decal.Transparency = -0.78
                            decal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
                            decal.Face = Enum.NormalId.Top
                        
                            decal.Color3 = Color3.fromRGB(125, 0, 0)
                        
                            ds:AddItem(part, 48)
                        end
                    end)
    
                    task.delay(delayS, function() connect:Disconnect() end)
                end)
            end
        end
    end

    WeaponHelpers.GenerateMeleeEffects = function(result: RaycastResult, origin: CFrame, right: boolean, player: Player)
        local client = player
        if pls:GetPlayerFromCharacter(result.Instance.Parent) ~= nil then
            client = pls:GetPlayerFromCharacter(result.Instance.Parent)
        end
        
        local velocityTable = Vector3.new(0, 0, 0)
        if right then velocityTable = origin.RightVector * math.random(24, 40) else velocityTable = origin.RightVector *-math.random(-40, -24) end

        sss.ServerBindables.Injuries.FunnyDamageEvent:Fire(result.Instance.Parent)
        _sparkles.new({ Position = result.Position, Normal = result.Normal }, { velocity = velocityTable }, { rate = math.random(3, 4), 
        size = 0.2, color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)), collideable = false, 
        lightEmission = 0, lifetime = 6, trailLT = 0.04, client = client, touchedEvent = sss.ServerBindables.Injuries.BloodHitGround }):Emit("ShootButNotGeneralized")
    end

    WeaponHelpers.DrawBlood = function()
        -- yea funny
    end

    WeaponHelpers.GetJamType = function(weapon): string
        local data = _data[weapon]

        local count = 0
        local num = math.random()
        for i, v in { data.EarlyJamChance, data.MidJamChamce, data.LateJamChance } do
            count += v
            if num <= count then return i end
        end
    end

    WeaponHelpers.GenerateEffectsOnImpact = function(result, origin, direction, player, weapon, velocity, rate, size, lifetime, collideable, char, humanoid: false): ()
        if humanoid then
            local effect = rs.Effects.Injuries.BloodEffect:Clone()
            effect.CFrame = CFrame.lookAt(result.Position, result.Normal)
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

            WeaponHelpers.VisualiseBulletHole(result, player, weapon)
            
            _sparkles.new({ Position = result.Position, Normal = result.Normal}, { Xmin = velocity, Xmax = velocity }, 
            { rate = rate, size = size, color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)),
            collideable = collideable, lightEmission = 0, lifetime = lifetime, trailLT = 0.08, client = client, touchedEvent = sss.ServerBindables.Injuries.BloodHitGround }):Emit()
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
            lifetime = lifetime, trailLT = 0.08, client = player }):Emit()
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

    WeaponHelpers.CheckForStress = function(player, weapon): ()
        local inhandGun = player.InHand:FindFirstChild(weapon)
        if inhandGun == nil then return end

        local data = inhandGun:FindFirstChild("Data")
        if data == nil then return end

        if require(data).Softblocked then return end

        local chance = 0
        if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then chance += 0.25 end
        if player.Character.Safety:GetAttribute("FeelingSafe") == false then chance += 0.05 end
        
        if chance >= math.random() then
            local tool = player.Character:FindFirstChildOfClass("Tool")
            WeaponHelpers.ResetAnimations(player, tool)

            require(data).Softblocked = true
            ServerAimedEv:Fire(player, true)

            AnimUpdateEv:FireClient(player, "Nervous".. weapon, "new", { 
                animationId = WeaponHelpers.GetAnimation(weapon, "Nervous"), animator = player.Character.Humanoid.Animator, speed = 0.87, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "Nervous".. weapon, "Play", { transitionTime = 0.2 })
    
            local connect = nil
            rs.RemoteEvents.Weapons["MINIGAME!MINIGAME!MINIGAME!"]:FireClient(player)
            connect = rs.RemoteEvents.Weapons["MINIGAME!MINIGAME!MINIGAME!"].OnServerEvent:Connect(function(pl, success)
                if pl ~= player then return end
    
                if not success then
                    require(data).Jammed = true
                    WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, true, true)

                    require(data).JamState = "Mid"
        
                    WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")

                    task.delay(10, function() require(data).Softblocked = false end)
                else
                    require(data).Softblocked = false
                end
    
                ServerAimedEv:Fire(player, false)
                AnimUpdateEv:FireClient(player, "Nervous".. weapon, "Stop", { transitionTime = 0.2 })
    
                connect:Disconnect()
            end)
        end
    end

    WeaponHelpers.BreakMeleeDuel = function(attacker: Player, target: Player, winner)
        if winner == "Attacker" then
            _walkState.ChangeWalkSpeed(attacker, 16)

            AnimUpdateEv:FireClient(attacker, "TakedownPerform", "Stop", { transitionTime = 0.04 })
            AnimUpdateEv:FireClient(attacker, "HeadbashDownPerform", "Stop", { transitionTime = 0.04 })

        elseif winner == "Target" then
            _walkState.ChangeWalkSpeed(target, 16)

            AnimUpdateEv:FireClient(attacker, "Takedown", "Stop", { transitionTime = 0.04 })
            AnimUpdateEv:FireClient(attacker, "HeadbashDown", "Stop", { transitionTime = 0.04 })

        end
    end

    WeaponHelpers.ResetAnimations = function(player: Player, tool: Tool): ()
        local weaponName = tool.Name

        local animationBath = _data[weaponName].Animations
        for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
            if table.find(animationBath, v.Animation.AnimationId) then v:Stop() end
        end

        local inHandItem = player.InHand:FindFirstChild(tool.Name)
        if inHandItem ~= nil then
            if inHandItem:FindFirstChild("Data") then
                if require(inHandItem.Data).LastAction ~= nil then coroutine.close(require(inHandItem.Data).LastAction) end

                ts:Create(tool, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
                ServerAimedEv:Fire(player, false)

                require(inHandItem.Data).Aiming = false
                require(inHandItem.Data).Softblocked = false
            end
        end
        if storedGrips[tool] ~= nil then tool.Grip = storedGrips[tool] end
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
    WeaponHelpers["UnequipDC-17"] = function(player, event): ()
        AnimUpdateEv:FireClient(player, "UnequipDC-17", "new", { 
			animationId = WeaponHelpers.GetAnimation("DC-17", "Unequip"), animator = player.Character.Humanoid.Animator, speed = 1, 
            eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "HideWeapon", responseEvent = event })
		AnimUpdateEv:FireClient(player, "UnequipDC-17", "Play", { transitionTime = 0 })
    
        WeaponHelpers.PlaySound(player.Character, "DC-17", "Draw")
    
        coroutine.yield("HideWeapon")

        player.Character.Humanoid:UnequipTools()

        AnimUpdateEv:FireClient(player, "UnequipDC-17", "SubscribeOnEvent", { event = _animate.AnimationEvents.Stopped, callbackEvent = AnimQueueUpd })
    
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

    WeaponHelpers["InspectMKAR-35"] = function(player, weapon): ()
        local gunInHand = player.InHand:FindFirstChild(weapon.Parent.Name)
        if not gunInHand then
            error("[!> WEAPON HANDLER ERROR <!]: NO IN HAND ITEM DETECTED WHEN HANDLING InspectMKAR-35. DEBUG TRACE: weapon: ".. weapon.Name.. " | player: ".. player.Name)
            return
        end

        WeaponUIUpdate:FireClient(player, weapon.MovingFrame.SafetyState.SafetyState, true)

        local speedModifier = 1
        if _walkState.GetWalkStateData(player).AdrenalineRush > 0 then speedModifier = 2 end

        local anim = weapon.AnimationController.Animator:LoadAnimation(weapon.AnimationController.Inspect)
        anim:Play()
        anim:AdjustSpeed(0.5 * speedModifier)

        if require(gunInHand.Data).Jammed then
            WeaponUIUpdate:FireClient(player, weapon.MovingFrame.JammedStateLabel.JammedState, true)
        end
        
        coroutine.yield("FirstSwoosh")
    
        AnimUpdateEv:FireClient(player, "InspectMKAR-35", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "SecondSwoosh", pauseOnTrigger = true })
        AnimUpdateEv:FireClient(player, "InspectMKAR-35", "Resume", { speed = 1 * speedModifier })

        anim:AdjustSpeed(speedModifier)
    
        local sound = player.Character.PlayedSounds:FindFirstChild("MKAR-35Inspect")
        if sound then sound:Resume() end
        
        WeaponUIUpdate:FireClient(player, weapon.MovingFrame.FeedingStateLabel.FeedingState, true)

        coroutine.yield("SecondSwoosh")

        AnimUpdateEv:FireClient(player, "InspectMKAR-35", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "MagOut", pauseOnTrigger = true })
        AnimUpdateEv:FireClient(player, "InspectMKAR-35", "Resume", { speed = 1 * speedModifier })
        
        WeaponHelpers.PlaySound(player.Character, "MKAR-35", "MKAR-35MagOut")

        if require(gunInHand.Data).Mag <= 0 then
            for _, v in weapon.Mag.Bullets:GetChildren() do
                if v:IsA("BasePart") then v.Transparency = 1 else v.Transparency = 0 end
            end
        end

        local mag = weapon.Mag.MagState
        WeaponUIUpdate:FireClient(player, mag, true)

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

        if _data.GetWeaponType(itemName) == _data.WeaponType.Primary then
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
    
                    connection:Disconnect()
                    connection2:Disconnect()
                end)
            end)
        else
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
    
                    connection:Disconnect()
                    connection2:Disconnect()
                end)
            end)
        end
    end

    function WeaponHandler.HandleUnequiping(player, itemName): ()
        local item = player.InHand:FindFirstChild(itemName)
        if not item then return end

        if require(item.Data).Softblocked == true or require(item.Data).Aiming == true then return end

        sss.ServerBindables.Inventory.ItemPickUpEvent:Fire(item, player)
        require(item.Data).Softblocked = true

        WeaponHelpers.PlaySound(player.Character, itemName, "Swing")

        local actionEvent = Instance.new("RemoteEvent", rs.RemoteEvents)

        local taskCoro = coroutine.create(WeaponHelpers["Unequip".. itemName])
        coroutine.resume(taskCoro, player, actionEvent)

        local connection = nil
        connection = actionEvent.OnServerEvent:Connect(function(pl, trigger)
            if pl ~= player then return end

            coroutine.resume(taskCoro, player)
            if trigger == "Stopped" then
                actionEvent:FireClient(player, "Unequip".. itemName, "Stop", { transitionTime = 0.2 })

                actionEvent:Destroy()
                connection:Disconnect()
            end
        end)
    end

    function WeaponHandler.HandleReloading(player, tool): ()
        local InHandItem = player.InHand:FindFirstChild(tool.Name)
        if not InHandItem then return end

        if not InHandItem:FindFirstChild("Data") then return end
        if require(InHandItem.Data).Softblocked == true or require(InHandItem.Data).Aiming == true then return end

        if require(InHandItem.Data).Mag == _data[tool.Name].MagCap then return end

        local mag = player.Inventory:FindFirstChild("Mag".. tool.Name)
        if not mag then return end

        if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
            WeaponHandler.HandleGripMode(player, tool)
            task.wait(1.2)
        end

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

        require(InHandItem.Data).LastAction = taskCoro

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
            if require(InHandItem.Data).Softblocked == true or require(InHandItem.Data).Aiming == true then return end

            if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
                WeaponHandler.HandleGripMode(player, tool)
                task.wait(0.9)
            end

            WeaponValueChanged:FireClient(player, "Mag", require(InHandItem.Data).Mag, model)
            WeaponValueChanged:FireClient(player, "Safety", require(InHandItem.Data).CurrentFiringMode, model)
            WeaponValueChanged:FireClient(player, "Feeded", require(InHandItem.Data).Feeded, model)

            require(InHandItem.Data).Softblocked = true

            local sound = player.Character.PlayedSounds:FindFirstChild(tool.Name.. "Inspect")
            if not sound then
                sound = rs.Sounds.Weapons[_data.GetWeaponType(tool.Name)][tool.Name.. "Inspect"]:Clone()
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
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "Play", { transitionTime = 0.1 })
    
            local taskCoro = coroutine.create(WeaponHelpers["Inspect".. tool.Name])
            coroutine.resume(taskCoro, player, model)

            require(InHandItem.Data).LastAction = taskCoro
    
            local connection = nil
            connection = AnimUpdateEv.OnServerEvent:Connect(function(pl, trigger)
                if trigger ~= "Keyframe" or pl ~= player then return end

                if tool.Name == "DC-17" then task.wait(0.6) end

                local _, result = coroutine.resume(taskCoro, player, model)
                if result == "MagOut" then
                    connection:Disconnect()

                    task.wait(0.38)
                    for _, v in tool.Model.AnimationController.Animator:GetPlayingAnimationTracks() do v:AdjustSpeed(0) end
                end
            end)
        else
            if animTasks[tool] ~= nil then
                task.cancel(animTasks[tool])
            end

            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "SubscribeOnEvent", { event = _animate.AnimationEvents.Stopped })
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "UpdateClientCallback", { callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "Inspect".. tool.Name, "Resume", { speed = 0.5 })
    
            local mag = player.Character:FindFirstChild("Mag".. tool.Name)
    
            if model:FindFirstChild("SafetyState") then WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, false)
            else WeaponUIUpdate:FireClient(player, model.MovingFrame.SafetyState.SafetyState, false) end
            
            WeaponUIUpdate:FireClient(player, model.MovingFrame.FeedingStateLabel.FeedingState, false)
            WeaponUIUpdate:FireClient(player, model.MovingFrame.JammedStateLabel.JammedState, false)
    
            task.delay(0.2, function() WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "MagIn") end)
    
            if mag and mag:FindFirstChild("MagState") then
                WeaponUIUpdate:FireClient(player, mag.MagState, false)
                task.delay(0.7, function()
                    if mag:FindFirstChild("MagState") then mag.MagState.Parent = model.Mag end
                    mag:Destroy()
                end)
            elseif mag and not mag:FindFirstChild("MagState") then
                WeaponUIUpdate:FireClient(player, mag.MagState, false)
                task.delay(0.7, function()
                    mag:Destroy()
                end)
            else
                WeaponUIUpdate:FireClient(player, tool.Model.Mag.MagState, false)
            end
    
            for _, v in tool.Model.AnimationController.Animator:GetPlayingAnimationTracks() do v:AdjustSpeed(0.5) end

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

        WeaponHelpers.CheckForStress(player, tool.Name)

        if not inHandItem:FindFirstChild("Data") then return end
        if require(inHandItem.Data).Softblocked and msg == "SSS" then return end
        if require(inHandItem.Data).Aiming then return end

        WeaponHandler.ResetAnimations(player, tool)

        WeaponValueChanged:FireClient(player, "Safety", require(inHandItem.Data).CurrentFiringMode, tool.Model)

        if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
            WeaponHandler.HandleGripMode(player, tool)
            task.wait(0.9)
        end

        local model = tool.Model
        if model:FindFirstChild("SafetyState") then WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, false)
        else WeaponUIUpdate:FireClient(player, model.MovingFrame.SafetyState.SafetyState, false) end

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

            if model:FindFirstChild("SafetyState") then WeaponUIUpdate:FireClient(player, model.SafetyState.SafetyState, false)
            else WeaponUIUpdate:FireClient(player, model.MovingFrame.SafetyState.SafetyState, false) end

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
            if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
                WeaponHandler.HandleGripMode(player, tool)
                task.wait(0.9)
            end

            WeaponHelpers.ResetAnimations(player, tool)
            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")
    
            local animationTimeLength = 0.47
            local preloadAnim = Instance.new("Animation")
            preloadAnim.AnimationId = WeaponHelpers.GetAnimation(tool.Name, "StartAim")
            
            local preloadTrack = player.Character.Humanoid.Animator:LoadAnimation(preloadAnim)
            animationTimeLength = preloadTrack.Length

            preloadAnim:Destroy()
            preloadTrack:Destroy()

            require(inHandItem.Data).LastAction = task.spawn(function()
                task.wait(animationTimeLength)
                require(inHandItem.Data).Aiming = true
            end)
            
            storedGrips[tool] = tool.Grip

            ts:Create(tool, TweenInfo.new(animationTimeLength, Enum.EasingStyle.Quad), { Grip = WeaponsStuffRig[tool.Name.. "BetterGrip"].Grip }):Play()
    
            AnimUpdateEv:FireClient(player, "StartAim".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "StartAim"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.Stopped, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
            AnimUpdateEv:FireClient(player, "StartAim".. tool.Name, "Play", { transitionTime = 0 })
    
            ServerAimedEv:Fire(player, true)
        else
            WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing")

            local animationTimeLength = 0.47
            local preloadAnim = Instance.new("Animation")
            preloadAnim.AnimationId = WeaponHelpers.GetAnimation(tool.Name, "StopAim")

            local preloadTrack = player.Character.Humanoid.Animator:LoadAnimation(preloadAnim)
            animationTimeLength = preloadTrack.Length

            preloadAnim:Destroy()
            preloadTrack:Destroy()

            require(inHandItem.Data).Aiming = false
            require(inHandItem.Data).Softblocked = true
            task.delay(animationTimeLength, function() require(inHandItem.Data).Softblocked = false end)

            ts:Create(tool, TweenInfo.new(animationTimeLength, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
    
            AnimUpdateEv:FireClient(player, "StartAim".. tool.Name, "Stop", { transitionTime = 0.08 })
            AnimUpdateEv:FireClient(player, "StopAim".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "StopAim"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.Stopped, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "StopAim".. tool.Name, "Play", { transitionTime = 0.24 })
    
            ServerAimedEv:Fire(player, false)
        end
    end

    function WeaponHandler.HandleDiscarding(player: Player, tool: Tool): ()
        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        if require(inHandGun.Data).Softblocked then return end
        
        if player.Character.Humanoid.WalkSpeed > 16 then return end

        AnimUpdateEv:FireClient(player, "Discard".. tool.Name, "new", { 
            animationId = WeaponHelpers.GetAnimation(tool.Name, "Discard"), animator = player.Character.Humanoid.Animator, speed = 1, priority = Enum.AnimationPriority.Action3 })
        AnimUpdateEv:FireClient(player, "Discard".. tool.Name, "Play", { transitionTime = 0.08 })

        task.delay(0.7, function()
            inHandGun.Parent = workspace
            inHandGun.PrimaryPart.CFrame = player.Character["Right Arm"].CFrame + player.Character["Right Arm"].CFrame.LookVector * -1

            inHandGun.PrimaryPart.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * -50)
                + (player.Character.HumanoidRootPart.CFrame.RightVector * 8) + Vector3.new(0, 15, 0)

            if player.Character:FindFirstChildOfClass("Tool") then player.Character:FindFirstChildOfClass("Tool"):Destroy() end
            player.Character.Humanoid:UnequipTools()

            require(player.PlayerData).CurrentPrefferedGrip = "Gun"
            AnimUpdateEv:FireClient(player, "ChangeGrip", "Gun")

            local BonusWeight = 0
            if inHandGun:GetAttribute("Mag") ~= nil then
                BonusWeight = inHandGun:GetAttribute("Mag") * _itemInfo[tool.Name].BonusWeightPerBullet
            elseif inHandGun:FindFirstChild("Data") then
                BonusWeight = (require(inHandGun.Data).Mag * _itemInfo[tool.Name].BonusWeightPerBullet)
                if require(inHandGun.Data).Feeded or require(inHandGun.Data).Jammed then BonusWeight += _itemInfo[tool.Name].BonusWeightPerBullet end
            end
    
            local ItemWeight = _itemInfo[tool.Name].Weight + BonusWeight

            local Weight = player.WeightInt
            local Items = player.Items
            Weight.Value = math.clamp(Weight.Value - ItemWeight, 0, 8)

            Items.Value -= 1
    
            if Weight.Value == 0 then
                player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " [No secondary equipment detected]"
            else
                player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " Weight: ".. string.format("%.3f", Weight.Value).. " kg"
            end

            local itemInfo = _itemInfo[tool.Name]
            local evnts = {}
            for _, v in inHandGun:GetDescendants() do
                if v:IsA("BasePart") then
                    table.insert(evnts, v.Touched:Connect(function()
                        local sound = rs.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                        sound.Parent = v
        
                        sound:Play()
        
                        for _, vv in evnts do vv:Disconnect() end
        
                        sound.Played:Wait()
                        sound:Destroy()
                    end))
                end
            end
        end)
    end

    function WeaponHandler.HandleGripMode(player: Player, tool: Tool)
        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        if require(inHandGun.Data).Softblocked then return end
        
        if player.Character.Humanoid.WalkSpeed > 16 then return end

        require(inHandGun.Data).Softblocked = true
        task.delay(1.7, function() require(inHandGun.Data).Softblocked = false end)

        local playerData = require(player.PlayerData)
        if tool.Grip ~= ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "MeleeGrip"].Grip then
            storedGrips[tool] = ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "MeleeGrip"].Grip

            ts:Create(tool, TweenInfo.new(1.2), { Grip = ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "MeleeGrip"].Grip }):Play()
            playerData.CurrentPrefferedGrip = "Melee"

            AnimUpdateEv:FireClient(player, "ChangeGrip", "Melee", ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "MeleeGrip"].Grip)
        else
            storedGrips[tool] = ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "BetterGrip"].Grip

            ts:Create(tool, TweenInfo.new(1.2), { Grip = ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "BetterGrip"].Grip }):Play()
            playerData.CurrentPrefferedGrip = "Gun"

            AnimUpdateEv:FireClient(player, "ChangeGrip", "Gun", ss.EquipmentRigs.WeaponsStuffRig[tool.Name.. "BetterGrip"].Grip)
        end
    end

    function WeaponHandler.HandleReadyingUp(player, tool): ()
        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        if require(inHandGun.Data).Softblocked then return end

        if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
            WeaponHandler.HandleGripMode(player, tool)
            task.wait(0.9)
        end

        require(inHandGun.Data).Softblocked = true

        if require(inHandGun.Data).Mag <= 0 then return end
        if require(inHandGun.Data).Jammed then
            if require(inHandGun.Data).JamState == "Early" then
                AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "new", { 
                    animationId = WeaponHelpers.GetAnimation(tool.Name, "ChamberCycle"), animator = player.Character.Humanoid.Animator, speed = 0.84, 
                    eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
                AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "Play", { transitionTime = 0.27 })

                task.delay(1.4, function() require(inHandGun.Data).Softblocked = false end)

                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Slide")
                
                local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.ChamberCycle)
                anim:Play(1)
    
                require(inHandGun.Data).Jammed = false
    
                WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, false, true)
    
                if _data[tool.Name].EjectType == "Left" then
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
                elseif _data[tool.Name].EjectType == "Right" then
                    task.wait(0.9)
                    local casing = tool.Model.MovingFrame.Bullet:Clone()
                    casing.PewPewThing:Destroy()
                    casing.PrimerThing:Destroy()
                
                    casing.Shell.Position = tool.Model.MovingFrame.EjectionPoint.Position
                    casing.Parent = workspace
                
                    casing.Shell:SetNetworkOwner(player)
        
                    casing.Shell.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                        + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * 8) + Vector3.new(0, 15, 0)
            
                    player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
            
                    ds:AddItem(casing, 18)
                    casing.Shell.Touched:Once(function()
                        local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                        casingSound.Parent = casing
                
                        casingSound:Play()
                    end)
                end
    
                player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
    
                require(inHandGun.Data).Feeded = true
                require(inHandGun.Data).Mag -= 1
            elseif require(inHandGun.Data).JamState == "Mid" then
                AnimUpdateEv:FireClient(player, "UnJam".. tool.Name, "new", { 
                    animationId = WeaponHelpers.GetAnimation(tool.Name, "UnJam"), animator = player.Character.Humanoid.Animator, speed = 1, 
                    eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
                AnimUpdateEv:FireClient(player, "UnJam".. tool.Name, "Play", { transitionTime = 0.2 })

                task.delay(3.2, function() require(inHandGun.Data).Softblocked = false end)

                local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.UnJam)
                anim:Play(1)

                task.delay(0.3, function()
                    local sound = tool.Model.AnimationController.UnJam.Start:Clone()
                    sound.Parent = player.Character.Head
    
                    sound:Play()
                    sound.Played:Once(function() sound:Destroy() end)
                end)

                task.delay(0.54, function() WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Slide") end)

                require(inHandGun.Data).Jammed = false

                WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, false, true)
    
                task.delay(1.7, function()
                    if _data[tool.Name].EjectType == "Left" then
                        local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
                        casing.PewPewThing:Destroy()
                    
                        casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
                        casing.Parent = workspace
                    
                        casing:SetNetworkOwner(player)
            
                        casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                            + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * -2) + Vector3.new(0, 15, 0)
                
                        player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
                
                        ds:AddItem(casing, 18)
                        casing.Touched:Once(function()
                            local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                            casingSound.Parent = casing
                    
                            casingSound:Play()
                        end)
                    elseif _data[tool.Name].EjectType == "Right" then
                        task.wait(0.5)
                        local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
                        casing.PewPewThing:Destroy()
                        casing.PrimerThing:Destroy()
                    
                        casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
                        casing.Parent = workspace
                    
                        casing:SetNetworkOwner(player)
            
                        casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                            + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * 2) + Vector3.new(0, 15, 0)
                
                        player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
                
                        ds:AddItem(casing, 18)
                        casing.Touched:Once(function()
                            local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                            casingSound.Parent = casing
                    
                            casingSound:Play()
                        end)
                    end
                end)
    
                player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
    
                require(inHandGun.Data).Feeded = true
                require(inHandGun.Data).Mag -= 1
            else
                AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "new", { 
                    animationId = WeaponHelpers.GetAnimation(tool.Name, "ChamberCycle"), animator = player.Character.Humanoid.Animator, speed = 0.84, 
                    eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
                AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "Play", { transitionTime = 0.27 })

                task.delay(1.4, function() require(inHandGun.Data).Softblocked = false end)

                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Slide")
                
                local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.ChamberCycle)
                anim:Play(1)
    
                require(inHandGun.Data).Jammed = false
    
                WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, false, true)
    
                task.delay(0.6, function()
                    if _data[tool.Name].EjectType == "Left" then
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
                    elseif _data[tool.Name].EjectType == "Right" then
                        local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
                        casing.PewPewThing:Destroy()
                        casing.PrimerThing:Destroy()
                    
                        casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
                        casing.Parent = workspace
                    
                        casing:SetNetworkOwner(player)
            
                        casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                            + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * 24) + Vector3.new(0, 15, 0)
                
                        player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
                
                        ds:AddItem(casing, 18)
                        casing.Touched:Once(function()
                            local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                            casingSound.Parent = casing
                    
                            casingSound:Play()
                        end)
                    end
                end)
            end
        end

        if not require(inHandGun.Data).Feeded then
            AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "ChamberCycle"), animator = player.Character.Humanoid.Animator, speed = 0.84, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd })
            AnimUpdateEv:FireClient(player, "ChamberCycle".. tool.Name, "Play", { transitionTime = 0.27 })

            task.delay(1.4, function() require(inHandGun.Data).Softblocked = false end)

            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Slide")
            
            local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.ChamberCycle)
            anim:Play(1)

            require(inHandGun.Data).Feeded = true
            require(inHandGun.Data).Mag -= 1
        end
    end

    local animations = {
        DisarmRight = "rbxassetid://91488810267736",
        DisarmLeft = "rbxassetid://83680190216809",
        HeadbashWindRight = "rbxassetid://109138996829526",
        HeadbashWindLeft = "rbxassetid://131263643707981",
        HeadbashDownRight = "rbxassetid://110545696599776",
        HeadbashDownLeft = "rbxassetid://111361113083816",
        HeadbashDownPerformRight = "rbxassetid://81380792709504",
        HeadbashDownPerformLeft = "rbxassetid://139696154834043",
        HeadbashDodgeRight = "rbxassetid://131423802628492",
        HeadbashDodgeLeft = "rbxassetid://133142275030704",
        TakedownRight = "rbxassetid://117009007167735",
        TakedownLeft = "rbxassetid://101337254018404",
        TakedownDodgeRight = "rbxassetid://127708052150482",
        TakedownDodgeLeft = "rbxassetid://112341594800036",
        TakedownPerformRight = "rbxassetid://75857403256161",
        TakedownPerformLeft = "rbxassetid://123488714272388",
        OcciputRight = "rbxassetid://123277125162120",
        OcciputLeft = "rbxassetid://81310627309054",
    }

    local rightHit = { "rbxassetid://125151025147878", "rbxassetid://122728292859996" }
    function WeaponHandler.HandleMelee(player, tool, mousePos)
        local itemInfo = rs.ItemInfo:FindFirstChild(tool.Name)
        if not itemInfo then return end

        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        local data = require(inHandGun:FindFirstChild("Data"))

        if data.Softblocked or data.Aiming then return end
        if mousePos == nil then return end

        if player.Character.Humanoid.WalkSpeed > 16 then return end

        local stamina = player.Stamina
        if stamina.Value <= 1300 then return end

        require(script.Parent.Parent.MovementServer.WalkStateManager).AddDebounce(player, 2)

        local staminaMultiplier = 1
        if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then staminaMultiplier = 0.4 end
        stamina.Value = stamina.Value - 300 * staminaMultiplier

        data.Softblocked = true
        local unblockConnect = task.spawn(function() task.wait(1.4) data.Softblocked = false end)
        
        local animation = nil
        if require(player.PlayerData).CurrentPrefferedGrip == "Melee" then
            animation = WeaponHelpers.GetAnimation(tool.Name, "BetterGunbash")
        else animation = WeaponHelpers.GetAnimation(tool.Name, "Gunbash") end
        AnimUpdateEv:FireClient(player, "Gunbash".. tool.Name, "new", { 
            animationId = animation, animator = player.Character.Humanoid.Animator, speed = 1, 
            eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action4 })
        AnimUpdateEv:FireClient(player, "Gunbash".. tool.Name, "Play", { transitionTime = 0.04 })
        
        WeaponHelpers.PlaySound(player.Character, tool.Name, "GunBash")

        local damage = _data.GunBashDamage[_data.GetWeaponType(tool.Name)]
        local range = _data.GunBashRange[_data.GetWeaponType(tool.Name)]

        local direction = (mousePos - player.Character.HumanoidRootPart.Position) * range

        local rayParams = RaycastParams.new()
        rayParams.CollisionGroup = "Default"
        rayParams.FilterDescendantsInstances = {player.Character}
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        local result = workspace:Raycast(player.Character.HumanoidRootPart.Position, direction, rayParams)
        if result == nil then
            if table.find(rightHit, animation) then
                RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Right")
            else RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Left") end
            return
        end

        if result.Distance > range then
            if table.find(rightHit, animation) then
                RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Right")
            else RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Left") end
            return
        end
        task.cancel(unblockConnect)

        result.Instance:ApplyImpulse(player.Character.HumanoidRootPart.CFrame.LookVector * 20)
        if result.Instance.Parent:FindFirstChildOfClass("Humanoid") then
            WeaponHelpers.GenerateMeleeEffects(result, player.Character.HumanoidRootPart.CFrame, rightHit, player)
            local target = game.Players:GetPlayerFromCharacter(result.Instance.Parent)
            if not target then _injury.CreateInjury(_injury.DamageType.NotPiercing, damage, player, result.Instance, true) end
            --! NPC damage handling for melee will go here

            if result.Instance.Parent.Humanoid.Health <= 0 or require(target.PlayerData).IsCritted then
                _injury.CreateInjury(_injury.DamageType.NotPiercing, damage, player, result.Instance, true)
                task.delay(1.7, function() data.Softblocked = false end)
                return
            end

            local causeOfDeath = result.Instance.Parent:FindFirstChild("CauseOfDeath")
            if causeOfDeath then causeOfDeath.Value = "MashedToDeath" end

            local unit = ((player.Character.HumanoidRootPart.Position - result.Instance.Parent.HumanoidRootPart.Position) * Vector3.new(1, 0, 1)).Unit
            local lookVector = result.Instance.Parent.HumanoidRootPart.CFrame.LookVector * Vector3.new(1, 0, 1)

            if result.Instance.Parent.Humanoid.WalkSpeed <= 0 then
                local passed = false
                for _, v in target.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
                    if table.find(animations, v.Animation.AnimationId) then passed = true end
                end
                if passed then
                    _injury.CreateInjury(_injury.DamageType.NotPiercing, damage, player, result.Instance, true)
                    return
                end
            end

            if lookVector:Dot(unit) < .24 then
                if target then
                    if table.find(rightHit, animation) then 
                        RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "RightDown")
                        RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Right")
                    else
                        RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "LeftDown")
                        RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Left")
                    end

                    _walkState.AddDebounce(target, 6)
                    _walkState.ChangeWalkSpeed(target, 0)

                    task.delay(0.84, function() data.Softblocked = false end)
                    task.delay(0.54, function() _walkState.ChangeWalkSpeed(target, 16) end)
    
                    if _walkState.GetWalkState(target) == _walkState.SpeedState.Running or _walkState.SpeedState.RunningLow then _walkState.UpdateRunningState(target) end

                    _item.ResetItems(target)
                    if table.find(rightHit, animation) then 
                        AnimUpdateEv:FireClient(target, "Occiput", "new", { 
                            animationId = animations["OcciputRight"], animator = target.Character.Humanoid.Animator, speed = 1, 
                            eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, priority = Enum.AnimationPriority.Action2 })
                        AnimUpdateEv:FireClient(target, "Occiput", "Play", { transitionTime = 0.04 })
                    else
                        AnimUpdateEv:FireClient(target, "Occiput", "new", { 
                            animationId = animations["OcciputLeft"], animator = target.Character.Humanoid.Animator, speed = 1, 
                            eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, priority = Enum.AnimationPriority.Action2 })
                        AnimUpdateEv:FireClient(target, "Occiput", "Play", { transitionTime = 0.04 })
                    end

                    _injury.CreateInjury(_injury.DamageType.NotPiercing, damage, player, result.Instance, true)

                    local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                    soundImpact.Parent = result.Instance
            
                    repeat task.wait() until soundImpact.IsLoaded
                    soundImpact:Play()
            
                    task.wait(soundImpact.TimeLength + 0.5)
                    soundImpact:Destroy()
                    
                    return
                end
            end

            local limbType = _injury.GetLimbType(result.Instance)
            if limbType == "Arm" then
                WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")

                task.delay(0.8, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)

                task.delay(1.2, function() data.Softblocked = false end)
                _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 0.7, player, result.Instance, true)

                _item.ResetItems(target)

                stamina.Value = stamina.Value - 300 * staminaMultiplier
                if target then
                    if result.Instance.Name == "Left Arm" then
                        local thing = nil
                        if target.Character:FindFirstChild("FlashlightInhand") then
                            thing = target.Character.FlashlightInhand

                            thing.WeldConstraint:Destroy()
                            thing.Parent = workspace

                            thing.CanCollide = true
                            thing.CFrame = target.Character["Left Arm"].CFrame + target.Character["Left Arm"].CFrame.LookVector * -2
                            rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(target)
                            
                        elseif target.Character:FindFirstChild("RadioInhand") then
                            thing = target.Character.RadioInhand

                            thing.WeldConstraint:Destroy()
                            thing.Parent = workspace

                            thing.CFrame = target.Character["Left Arm"].CFrame + target.Character["Left Arm"].CFrame.LookVector * -2
                            rs.RemoteEvents.Radio.UpdateAnimations:FireClient(target, "RadioDropped")
                        end
                        
                        rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(target, "HandOccupy", "Stop", { transitionTime = 0.4 })
                        local weaponInhand = target.InHand:FindFirstChildOfClass("Model")
                        if weaponInhand then
                            if require(sss.WeaponsServer.WeaponData).GetWeaponType(weaponInhand.Name) ~= nil then
                                task.delay(0.4, function() require(weaponInhand.Data).Softblocked = false end)
                            end
                        end

                        if thing then
                            if table.find(rightHit, animation) then
                                thing.Velocity = target.Character.HumanoidRootPart.CFrame.RightVector * 7
                            else
                                thing.Velocity = target.Character.HumanoidRootPart.CFrame.RightVector * -7
                            end

                            _walkState.AddDebounce(target, 6)
                            if _walkState.GetWalkState(target) == _walkState.SpeedState.Running or _walkState.SpeedState.RunningLow then _walkState.UpdateRunningState(target) end

                            local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                            soundImpact.Parent = result.Instance
                    
                            repeat task.wait() until soundImpact.IsLoaded
                            soundImpact:Play()
                    
                            task.wait(soundImpact.TimeLength + 0.5)
                            soundImpact:Destroy()

                            return
                        end
                    end

                    local targetTool = target.Character:FindFirstChildOfClass("Tool")
                    if targetTool and _data[targetTool.Name] ~= nil then
                        local item = target.InHand:FindFirstChildOfClass("Model")
                        if require(target.PlayerData).CurrentPrefferedGrip ~= "Melee" then
                            WeaponHelpers.ResetAnimations(target, targetTool)

                            target.Character.Humanoid:UnequipTools()
                            if item then item.Parent = workspace end
    
                            local info = _itemInfo[item.Name]
                            local evnts = {}
                            for _, v in item:GetDescendants() do
                                if v:IsA("BasePart") then
                                    table.insert(evnts, v.Touched:Connect(function()
                                        local sound = rs.Sounds.Inventory.ItemFallSFX[info.FallSound.. math.random(info.VarietySoundX, info.VarietySoundY)]:Clone()
                                        sound.Parent = v
                        
                                        sound:Play()
                        
                                        for _, vv in evnts do vv:Disconnect() end
                        
                                        sound.Played:Wait()
                                        sound:Destroy()
                                    end))
                                end
                            end
                        end

                        if table.find(rightHit, animation) then
                            RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "Left")
                            RecoilEvent:FireClient(player, nil, 0.24, 0.9, "Gunbash", "Right")
                        else 
                            RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "Right")
                            RecoilEvent:FireClient(player, nil, 0.24, 0.9, "Gunbash", "Left")
                        end

                        if require(target.PlayerData).CurrentPrefferedGrip ~= "Melee" then
                            if table.find(rightHit, animation) then 
                                AnimUpdateEv:FireClient(target, "Disarm", "new", { 
                                    animationId = animations["DisarmRight"], animator = target.Character.Humanoid.Animator, speed = 1, 
                                    eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, priority = Enum.AnimationPriority.Action2 })
                                AnimUpdateEv:FireClient(target, "Disarm", "Play", { transitionTime = 0.04 })
                                
                                if item then
                                    item.PrimaryPart.CFrame = target.Character["Right Arm"].CFrame + target.Character["Right Arm"].CFrame.LookVector * 2
                                    item.PrimaryPart.Velocity = player.Character.HumanoidRootPart.CFrame.RightVector * 20
                                end
                            else
                                AnimUpdateEv:FireClient(target, "Disarm", "new", { 
                                    animationId = animations["DisarmLeft"], animator = target.Character.Humanoid.Animator, speed = 1, 
                                    eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, priority = Enum.AnimationPriority.Action2 })
                                AnimUpdateEv:FireClient(target, "Disarm", "Play", { transitionTime = 0.04 })
    
                                if item then
                                    item.PrimaryPart.CFrame = target.Character["Left Arm"].CFrame + target.Character["Left Arm"].CFrame.LookVector * 2
                                    item.PrimaryPart.Velocity = player.Character.HumanoidRootPart.CFrame.RightVector * -20
                                end
                            end
                        else
                            if item:FindFirstChild("Data") then
                                require(item.Data).Softblocked = true
                                task.delay(1.4, function() require(item.Data).Softblocked = false end)
                            end
                        end

                        local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                        soundImpact.Parent = result.Instance
                
                        repeat task.wait() until soundImpact.IsLoaded
                        soundImpact:Play()
                
                        task.wait(soundImpact.TimeLength + 0.5)
                        soundImpact:Destroy()
                    end

                    _walkState.AddDebounce(target, 6)
                    if _walkState.GetWalkState(target) == _walkState.SpeedState.Running or _walkState.SpeedState.RunningLow then _walkState.UpdateRunningState(target) end
                end
    
            elseif limbType == "Leg" then
                stamina.Value = stamina.Value - 400 * staminaMultiplier

                AnimUpdateEv:FireClient(player, "Gunbash".. tool.Name, "Stop", { transitionTime = 0 })

                if table.find(rightHit, animation) then
                    RecoilEvent:FireClient(player, nil, 0.09, 1.2, "Takedown", "Right")
                else RecoilEvent:FireClient(player, nil, 0.09, 1.2, "Takedown", "Left") end

                local targetCritConnection = nil
                local attackerCritConnection = nil

                local targetDeathConnection = nil
                local attackerDeathConncetion = nil

                local connection = nil
                targetCritConnection = target.Character.Humanoid.StateChanged:Connect(function(_, new)
                    if new == Enum.HumanoidStateType.Ragdoll then
                        WeaponHelpers.BreakMeleeDuel(player, target, "Attacker")

                        connection:Disconnect()
                        connection = nil

                        targetCritConnection:Disconnect()
                        attackerCritConnection:Disconnect()
                        targetDeathConnection:Disconnect()
                        attackerDeathConncetion:Disconnect()
                    end
                end)
                attackerCritConnection = player.Character.Humanoid.StateChanged:Connect(function(_, new)
                    if new == Enum.HumanoidStateType.Ragdoll then                    
                        WeaponHelpers.BreakMeleeDuel(player, target, "Target")

                        connection:Disconnect()
                        connection = nil

                        rs.RemoteEvents.Weapons.BEFASTER:FireClient(target, "Saved")

                        targetCritConnection:Disconnect()
                        attackerCritConnection:Disconnect()
                        targetDeathConnection:Disconnect()
                        attackerDeathConncetion:Disconnect()
                    end
                end)

                targetDeathConnection = target.Character.Humanoid.Died:Once(function()
                    WeaponHelpers.BreakMeleeDuel(player, target, "Attacker")

                    connection:Disconnect()
                    connection = nil

                    targetCritConnection:Disconnect()
                    attackerCritConnection:Disconnect()
                    targetDeathConnection:Disconnect()
                    attackerDeathConncetion:Disconnect()
                end)
                attackerDeathConncetion = player.Character.Humanoid.Died:Once(function()
                    WeaponHelpers.BreakMeleeDuel(player, target, "Target")

                    connection:Disconnect()
                    connection = nil

                    rs.RemoteEvents.Weapons.BEFASTER:FireClient(target, "Saved")

                    targetCritConnection:Disconnect()
                    attackerCritConnection:Disconnect()
                    targetDeathConnection:Disconnect()
                    attackerDeathConncetion:Disconnect()
                end)
                
                task.delay(1.2, function()
                    if connection ~= nil then connection:Disconnect() connection = nil else return end

                    targetCritConnection:Disconnect()
                    attackerCritConnection:Disconnect()

                    targetDeathConnection:Disconnect()
                    attackerDeathConncetion:Disconnect()

                    WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                    _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 0.7, player, result.Instance, true)

                    _walkState.AddDebounce(target, 21)

                    if table.find(rightHit, animation) then
                        RecoilEvent:FireClient(player, nil, 0.2, 0.9, "HitMelee", "LeftUp")
                    else RecoilEvent:FireClient(player, nil, 0.2, 0.9, "HitMelee", "RightUp") end

                    _walkState.ChangeWalkSpeed(player, 16)
                    task.delay(2.7, function() _walkState.ChangeWalkSpeed(target, 16) end)

                    task.delay(0.47, function()
                        ts:Create(tool, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
                    end)

                    task.delay(0.3, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                    task.delay(1.27, function() data.Softblocked = false end)

                    task.spawn(function()
                        local soundImpact = WeaponSounds.Parent.Injuries["FleshPenetration".. tostring(math.random(1, 2))]:Clone()
                        soundImpact.Parent = result.Instance
                
                        repeat task.wait() until soundImpact.IsLoaded
                        soundImpact:Play()
                
                        task.wait(soundImpact.TimeLength + 0.5)
                        soundImpact:Destroy()
                    end)

                    local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                    soundImpact.Parent = result.Instance
                    soundImpact.Volume = 1.4
            
                    repeat task.wait() until soundImpact.IsLoaded
                    soundImpact:Play()
            
                    task.wait(soundImpact.TimeLength + 0.5)
                    soundImpact:Destroy()
                end)
                
                rs.RemoteEvents.Weapons.BEFASTER:FireClient(target)
                connection = rs.RemoteEvents.Weapons.BEFASTER.OnServerEvent:Connect(function(pl, succeed)
                    if pl ~= target then return end

                    targetCritConnection:Disconnect()
                    attackerCritConnection:Disconnect()

                    targetDeathConnection:Disconnect()
                    attackerDeathConncetion:Disconnect()

                    if connection ~= nil then connection:Disconnect() connection = nil end
                    if succeed then
                        if table.find(rightHit, animation) then 
                            AnimUpdateEv:FireClient(target, "Takedown", "Stop", { transitionTime = 0.04 })
                            AnimUpdateEv:FireClient(target, "TakedownDodge", "new", { 
                                animationId = animations["TakedownDodgeLeft"], animator = target.Character.Humanoid.Animator, speed = 1.4, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(target, "TakedownDodge", "Play", { transitionTime = 0.04 })
                        else
                            AnimUpdateEv:FireClient(target, "Takedown", "Stop", { transitionTime = 0.04 })
                            AnimUpdateEv:FireClient(target, "TakedownDodge", "new", { 
                                animationId = animations["TakedownDodgeRight"], animator = target.Character.Humanoid.Animator, speed = 1.4, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(target, "TakedownDodge", "Play", { transitionTime = 0.04 })
                        end

                        stamina.Value = stamina.Value - 300 * staminaMultiplier

                        task.delay(0.7, function()
                            _walkState.ChangeWalkSpeed(target, 16)
                            _walkState.ChangeWalkSpeed(player, 16)

                            ts:Create(tool, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
                        end)

                        task.delay(0.9, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                        task.delay(2.4, function() data.Softblocked = false end)

                    else
                        WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                        _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 0.7, player, result.Instance, true)

                        _walkState.AddDebounce(target, 21)

                        if table.find(rightHit, animation) then
                            RecoilEvent:FireClient(player, nil, 0.2, 0.9, "HitMelee", "LeftUp")
                        else RecoilEvent:FireClient(player, nil, 0.2, 0.9, "HitMelee", "RightUp") end

                        _walkState.ChangeWalkSpeed(player, 16)
                        task.delay(2.7, function() _walkState.ChangeWalkSpeed(target, 16) end)

                        task.delay(0.8, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                        task.delay(0.8, function() data.Softblocked = false end)

                        task.spawn(function()
                            local soundImpact = WeaponSounds.Parent.Injuries["FleshPenetration".. tostring(math.random(1, 2))]:Clone()
                            soundImpact.Parent = result.Instance
                    
                            repeat task.wait() until soundImpact.IsLoaded
                            soundImpact:Play()
                    
                            task.wait(soundImpact.TimeLength + 0.5)
                            soundImpact:Destroy()
                        end)

                        local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                        soundImpact.Parent = result.Instance
                        soundImpact.Volume = 1.4
                
                        repeat task.wait() until soundImpact.IsLoaded
                        soundImpact:Play()
                
                        task.wait(soundImpact.TimeLength + 0.5)
                        soundImpact:Destroy()
                    end
                end)

                _walkState.ChangeWalkSpeed(target, 0)
                if _walkState.GetWalkState(target) == _walkState.SpeedState.Running or _walkState.SpeedState.RunningLow then _walkState.UpdateRunningState(target) end

                _walkState.ChangeWalkSpeed(player, 0)

                task.delay(0.7, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "AboutToHitYou") end)
                if table.find(rightHit, animation) then 
                    AnimUpdateEv:FireClient(player, "TakedownPerform", "new", { 
                        animationId = animations["TakedownPerformRight"], animator = player.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                    AnimUpdateEv:FireClient(player, "TakedownPerform", "Play", { transitionTime = 0.04 })

                    storedGrips[tool] = tool.Grip

                    local rightHitGrip = ss.EquipmentRigs.WeaponsStuffRig:FindFirstChild(tool.Name.. "RightBash").Grip
                    ts:Create(tool, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = rightHitGrip }):Play()

                    AnimUpdateEv:FireClient(target, "Takedown", "new", { 
                        animationId = animations["TakedownRight"], animator = target.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                    AnimUpdateEv:FireClient(target, "Takedown", "Play", { transitionTime = 0.04 })
                else
                    AnimUpdateEv:FireClient(player, "TakedownPerform", "new", { 
                        animationId = animations["TakedownPerformLeft"], animator = player.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                    AnimUpdateEv:FireClient(player, "TakedownPerform", "Play", { transitionTime = 0.04 })

                    storedGrips[tool] = tool.Grip

                    local leftHitGrip = ss.EquipmentRigs.WeaponsStuffRig:FindFirstChild(tool.Name.. "LeftBash").Grip
                    ts:Create(tool, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = leftHitGrip }):Play()

                    AnimUpdateEv:FireClient(target, "Takedown", "new", { 
                        animationId = animations["TakedownLeft"], animator = target.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                    AnimUpdateEv:FireClient(target, "Takedown", "Play", { transitionTime = 0.04 })
                end
            
            elseif limbType == "Head" then 
                stamina.Value = stamina.Value - 200 * staminaMultiplier

                WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 1.54, player, result.Instance, true)

                task.delay(0.9, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)

                if target then
                    if target.Character.Humanoid.WalkSpeed <= 0 then
                        local passed = false
                        for _, v in target.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
                            if v.Animation.AnimationId == animations["HeadbashDownLeft"] or v.Animation.AnimationId == animations["HeadbashDownRight"] then passed = true end
                        end
                        if not passed then return end

                        _walkState.ChangeWalkSpeed(player, 0)

                        _walkState.ChangeWalkSpeed(target, 0)
                        _walkState.AddDebounce(target, 6)

                        local connect = nil
                        connect = target.Character.Humanoid:GetPropertyChangedSignal("WalkSpeed"):Once(function()
                            _walkState.ChangeWalkSpeed(target, 0)
                        end)

                        local targetCritConnection = nil
                        local attackerCritConnection = nil

                        local targetDeathConnection = nil
                        local attackerDeathConncetion = nil

                        local connection = nil
                        targetCritConnection = target.Character.Humanoid.StateChanged:Connect(function(_, new)
                            if new == Enum.HumanoidStateType.Ragdoll then
                                WeaponHelpers.BreakMeleeDuel(player, target, "Attacker")

                                connection:Disconnect()
                                connection = nil

                                targetCritConnection:Disconnect()
                                attackerCritConnection:Disconnect()
                                targetDeathConnection:Disconnect()
                                attackerDeathConncetion:Disconnect()
                            end
                        end)
                        attackerCritConnection = player.Character.Humanoid.StateChanged:Connect(function(_, new)
                            if new == Enum.HumanoidStateType.Ragdoll then
                                connect:Disconnect() 
                                WeaponHelpers.BreakMeleeDuel(player, target, "Target")

                                connection:Disconnect()
                                connection = nil

                                rs.RemoteEvents.Weapons.BEFASTER:FireClient(target, "Saved")

                                targetCritConnection:Disconnect()
                                attackerCritConnection:Disconnect()
                                targetDeathConnection:Disconnect()
                                attackerDeathConncetion:Disconnect()
                            end
                        end)
        
                        targetDeathConnection = target.Character.Humanoid.Died:Once(function()
                            WeaponHelpers.BreakMeleeDuel(player, target, "Attacker")

                            connection:Disconnect()
                            connection = nil

                            targetCritConnection:Disconnect()
                            attackerCritConnection:Disconnect()
                            targetDeathConnection:Disconnect()
                            attackerDeathConncetion:Disconnect()
                        end)
                        attackerDeathConncetion = player.Character.Humanoid.Died:Once(function()
                            connect:Disconnect() 
                            WeaponHelpers.BreakMeleeDuel(player, target, "Target")

                            connection:Disconnect()
                            connection = nil

                            rs.RemoteEvents.Weapons.BEFASTER:FireClient(target, "Saved")

                            targetCritConnection:Disconnect()
                            attackerCritConnection:Disconnect()
                            targetDeathConnection:Disconnect()
                            attackerDeathConncetion:Disconnect()
                        end)

                        task.delay(0.7, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "AboutToHitYou") end)
                        if table.find(rightHit, animations) then
                            AnimUpdateEv:FireClient(player, "HeadbashDownPerform", "new", { 
                                animationId = animations["HeadbashDownPerformRight"], animator = player.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(player, "HeadbashDownPerform", "Play", { transitionTime = 0.04 })
        
                            storedGrips[tool] = tool.Grip
        
                            local rightHitGrip = ss.EquipmentRigs.WeaponsStuffRig:FindFirstChild(tool.Name.. "RightHeadbash").Grip
                            ts:Create(tool, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = rightHitGrip }):Play()
                        else
                            AnimUpdateEv:FireClient(player, "HeadbashDownPerform", "new", { 
                                animationId = animations["HeadbashDownPerformLeft"], animator = player.Character.Humanoid.Animator, speed = 0.64, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(player, "HeadbashDownPerform", "Play", { transitionTime = 0.04 })
        
                            storedGrips[tool] = tool.Grip
        
                            local leftHitGrip = ss.EquipmentRigs.WeaponsStuffRig:FindFirstChild(tool.Name.. "LeftHeadbash").Grip
                            ts:Create(tool, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Grip = leftHitGrip }):Play()
                        end

                        task.delay(1.04, function()
                            if connection ~= nil then connection:Disconnect() connection = nil else return end

                            targetCritConnection:Disconnect()
                            attackerCritConnection:Disconnect()
        
                            targetDeathConnection:Disconnect()
                            attackerDeathConncetion:Disconnect()

                            WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                            _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 1.54, player, result.Instance, true)
    
                            _walkState.AddDebounce(target, 21)
    
                            if table.find(rightHit, animation) then 
                                AnimUpdateEv:FireClient(target, "HeadbashDown", "new", { 
                                    animationId = animations["HeadbashDownLeft"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                    _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                AnimUpdateEv:FireClient(target, "HeadbashDown", "Play", { transitionTime = 0.04 })
                            else
                                AnimUpdateEv:FireClient(target, "HeadbashDown", "new", { 
                                    animationId = animations["HeadbashDownRight"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                    _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                AnimUpdateEv:FireClient(target, "HeadbashDown", "Play", { transitionTime = 0.04 })
                            end

                            stamina.Value = stamina.Value - 200 * staminaMultiplier

                            if table.find(rightHit, animation) then
                                RecoilEvent:FireClient(target, nil, 0.2, 0.9, "HitMelee", "LeftUp")
                            else RecoilEvent:FireClient(target, nil, 0.2, 0.9, "HitMelee", "RightUp") end
    
                            _walkState.ChangeWalkSpeed(player, 16)
                            task.delay(2.14, function()
                                _walkState.ChangeWalkSpeed(target, 16)
                                connect:Disconnect()
                            end)
    
                            task.delay(0.8, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                            task.delay(0.8, function() data.Softblocked = false end)
    
                            task.spawn(function()
                                local soundImpact = WeaponSounds.Parent.Injuries["FleshPenetration".. tostring(math.random(1, 2))]:Clone()
                                soundImpact.Parent = result.Instance
                        
                                repeat task.wait() until soundImpact.IsLoaded
                                soundImpact:Play()
                        
                                task.wait(soundImpact.TimeLength + 0.5)
                                soundImpact:Destroy()
                            end)
    
                            local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                            soundImpact.Parent = result.Instance
                            soundImpact.Volume = 1.4
                    
                            repeat task.wait() until soundImpact.IsLoaded
                            soundImpact:Play()
                    
                            task.wait(soundImpact.TimeLength + 0.5)
                            soundImpact:Destroy()
                        end)

                        rs.RemoteEvents.Weapons.BEFASTER:FireClient(target)
                        connection = rs.RemoteEvents.Weapons.BEFASTER.OnServerEvent:Connect(function(pl, succeed)
                            if pl ~= target then return end

                            targetCritConnection:Disconnect()
                            attackerCritConnection:Disconnect()
        
                            targetDeathConnection:Disconnect()
                            attackerDeathConncetion:Disconnect()
        
                            if connection ~= nil then connection:Disconnect() connection = nil end
                            if succeed then
                                if table.find(rightHit, animation) then 
                                    AnimUpdateEv:FireClient(target, "HeadbashDodge", "new", { 
                                        animationId = animations["HeadbashDodgeLeft"], animator = target.Character.Humanoid.Animator, speed = 1.4, eventCallback = 
                                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                    AnimUpdateEv:FireClient(target, "HeadbashDodge", "Play", { transitionTime = 0.04 })
                                else
                                    AnimUpdateEv:FireClient(target, "HeadbashDodge", "new", { 
                                        animationId = animations["HeadbashDodgeRight"], animator = target.Character.Humanoid.Animator, speed = 1.4, eventCallback = 
                                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                    AnimUpdateEv:FireClient(target, "HeadbashDodge", "Play", { transitionTime = 0.04 })
                                end
        
                                stamina.Value = stamina.Value - 300 * staminaMultiplier
        
                                task.delay(0.7, function()
                                    _walkState.ChangeWalkSpeed(target, 16)
                                    _walkState.ChangeWalkSpeed(player, 16)

                                    ts:Create(tool, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Grip = storedGrips[tool] }):Play()
                                end)
        
                                task.delay(0.9, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                                task.delay(1.6, function() data.Softblocked = false end)
        
                            else
                                WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                                _injury.CreateInjury(_injury.DamageType.NotPiercing, damage * 1.54, player, result.Instance, true)
        
                                _walkState.AddDebounce(target, 21)
        
                                if table.find(rightHit, animation) then 
                                    AnimUpdateEv:FireClient(target, "HeadbashDown", "new", { 
                                        animationId = animations["HeadbashDownLeft"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                    AnimUpdateEv:FireClient(target, "HeadbashDown", "Play", { transitionTime = 0.04 })
                                else
                                    AnimUpdateEv:FireClient(target, "HeadbashDown", "new", { 
                                        animationId = animations["HeadbashDownRight"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                        _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                                    AnimUpdateEv:FireClient(target, "HeadbashDown", "Play", { transitionTime = 0.04 })
                                end

                                stamina.Value = stamina.Value - 200 * staminaMultiplier

                                if table.find(rightHit, animation) then
                                    RecoilEvent:FireClient(target, nil, 0.2, 0.9, "HitMelee", "LeftUp")
                                else RecoilEvent:FireClient(target, nil, 0.2, 0.9, "HitMelee", "RightUp") end
        
                                _walkState.ChangeWalkSpeed(player, 16)
                                task.delay(2.14, function()
                                    _walkState.ChangeWalkSpeed(target, 16)
                                    connect:Disconnect()
                                end)
        
                                task.delay(0.8, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)
                                task.delay(0.8, function() data.Softblocked = false end)
        
                                task.spawn(function()
                                    local soundImpact = WeaponSounds.Parent.Injuries["FleshPenetration".. tostring(math.random(1, 2))]:Clone()
                                    soundImpact.Parent = result.Instance
                            
                                    repeat task.wait() until soundImpact.IsLoaded
                                    soundImpact:Play()
                            
                                    task.wait(soundImpact.TimeLength + 0.5)
                                    soundImpact:Destroy()
                                end)
        
                                local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                                soundImpact.Parent = result.Instance
                                soundImpact.Volume = 1.4
                        
                                repeat task.wait() until soundImpact.IsLoaded
                                soundImpact:Play()
                        
                                task.wait(soundImpact.TimeLength + 0.5)
                                soundImpact:Destroy()
                            end
                        end)
                    else
                        _walkState.AddDebounce(target, 4)
                        if _walkState.GetWalkState(target) == _walkState.SpeedState.Running or _walkState.SpeedState.RunningLow then _walkState.UpdateRunningState(target) end
    
                        _walkState.ChangeWalkSpeed(target, 0)
                        task.delay(1, function() _walkState.ChangeWalkSpeed(target, 16) end)
    
                        task.delay(0.67, function() data.Softblocked = false end)
                        if table.find(rightHit, animation) then 
                            RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "Left")
                            AnimUpdateEv:FireClient(target, "HeadbashWind", "new", { 
                                animationId = animations["HeadbashWindLeft"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(target, "HeadbashWind", "Play", { transitionTime = 0.04 })
                        else
                            RecoilEvent:FireClient(target, nil, 0.15, 0.7, "HitMelee", "Right")
                            AnimUpdateEv:FireClient(target, "HeadbashWind", "new", { 
                                animationId = animations["HeadbashWindRight"], animator = target.Character.Humanoid.Animator, speed = 1, eventCallback = 
                                _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action2 })
                            AnimUpdateEv:FireClient(target, "HeadbashWind", "Play", { transitionTime = 0.04 })
                        end

                        _item.ResetItems(target)

                        local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                        soundImpact.Parent = result.Instance
                        soundImpact.Volume = 1.4
                
                        repeat task.wait() until soundImpact.IsLoaded
                        soundImpact:Play()
                
                        task.wait(soundImpact.TimeLength + 0.5)
                        soundImpact:Destroy()
                    end
                end

            else 
                WeaponHelpers.PlaySound(player.Character, tool.Name, "BashHit")
                task.delay(0.5, function() WeaponHelpers.PlaySound(player.Character, tool.Name, "Swing") end)

                task.delay(0.8, function() data.Softblocked = false end)
                _injury.CreateInjury(_injury.DamageType.NotPiercing, damage, player, result.Instance, true)

                local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                soundImpact.Parent = result.Instance
        
                repeat task.wait() until soundImpact.IsLoaded
                soundImpact:Play()
        
                task.wait(soundImpact.TimeLength + 0.5)
                soundImpact:Destroy()
            end
        else
            task.delay(1.4, function() data.Softblocked = false end)

            if table.find(rightHit, animation) then 
                RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Right")
            else RecoilEvent:FireClient(player, nil, 0.2, 0.9, "Gunbash", "Left") end

            local soundImpact = nil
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

    function WeaponHandler.HandleShooting(player, tool, mousePos, target, char: false): ()
        local itemInfo = rs.ItemInfo:FindFirstChild(tool.Name)
        if not itemInfo then return end

        local inHandGun = player.InHand:FindFirstChild(tool.Name)
        if not inHandGun then return end

        if not inHandGun:FindFirstChild("Data") then return end
        local data = require(inHandGun:FindFirstChild("Data"))

        if mousePos == nil then return end
        if not data.Feeded and not data.Shooting then
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "NoFeed")
            return
        end
    
        local damage = _data[tool.Name].Damage
        local range = _data[tool.Name].Range
    
        local bulletSpawnPoint = tool.Model.MovingFrame.BulletSpawnHere
    
        local direction = (mousePos - bulletSpawnPoint.Position) * range
        if player.Character.Humanoid.MoveDirection.Magnitude > 0 then
            local spreadMin = _data[tool.Name].GunMovingSpreadPenalty[1]
            local spreadMax = _data[tool.Name].GunMovingSpreadPenalty[2]
            local actualPos = mousePos + Vector3.new(math.random(spreadMin, spreadMax), math.random(spreadMin, spreadMax), math.random(spreadMin, spreadMax))

            direction = (actualPos - bulletSpawnPoint.Position) * range
        end
    
        local shooty = true
        local jammed = (math.random(0, 100) / 100) <= _data[tool.Name].JamChance + data.AdditionalJamChance
        if not jammed then
            if _data[tool.Name].EjectType == "Left" then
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
            elseif _data[tool.Name].EjectType == "Right" then
                local casing = tool.Model.MovingFrame.Bullet.Shell:Clone()
                casing.PewPewThing:Destroy()
                casing.PrimerThing:Destroy()
            
                casing.Position = tool.Model.MovingFrame.EjectionPoint.Position
                casing.Parent = workspace
            
                casing:SetNetworkOwner(player)
    
                casing.Velocity = (tool.Model.MovingFrame.EjectionPoint.CFrame.LookVector * 8)
                    + (tool.Model.MovingFrame.EjectionPoint.CFrame.RightVector * 8) + Vector3.new(0, 15, 0)
        
                player.WeightInt.Value -= _itemInfo[tool.Name].BonusWeightPerBullet
        
                ds:AddItem(casing, 18)
                casing.Touched:Once(function()
                    local casingSound = WeaponSounds["ShellCasing".. tostring(math.random(1, 4))]:Clone()
                    casingSound.Parent = casing
            
                    casingSound:Play()
                end)
            end
        else
            data.Jammed = true
            WeaponUIUpdate:FireClient(player, tool.Model.MovingFrame.JammedStateLabel.JammedState, true, true)

            local jamType = WeaponHelpers.GetJamType(tool.Name)
            if jamType == 1 then
                data.JamState = "Early"

                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")
                shooty = false
                
            elseif jamType == 2 then
                data.JamState = "Mid"

                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")

            elseif jamType == 3 then
                data.JamState = "Late"

                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOwch")

            end
        end

        if char then shooty = true end
        if shooty then
            local source = itemInfo:FindFirstChildOfClass("Tool")
            local rayParams = RaycastParams.new()
            rayParams.CollisionGroup = "Default"
            rayParams.FilterDescendantsInstances = {player.Character}
            if char then rayParams.FilterType = Enum.RaycastFilterType.Include else rayParams.FilterType = Enum.RaycastFilterType.Exclude end
        
            local result = workspace:Raycast(bulletSpawnPoint.Position, direction, rayParams)
        
            local bullet = itemInfo.Bullet:Clone()
            bullet.CFrame = bulletSpawnPoint.CFrame
            bullet.Owner.Value = player
            bullet.Parent = workspace
        
            local bulletLifeTime = 0.12 * ((direction / range).Magnitude) / 75
        
            local flash = nil
            local flashCreated = 0.27 + data.AdditionalMuzzleChance >= math.random(0, 100) / 100
            if source and flashCreated then
                flash = source.Model.Barrel.MuzzleFlash:Clone()
        
                local weldPart = tool.Model:WaitForChild(flash.WeldPart.Value.Name)
        
                flash:PivotTo(flash:GetPivot() * CFrame.Angles(0, 0, math.random(0, 15)))
        
                WeaponHelpers.WeldModel(flash, weldPart, flash.WeldPart.Value.CFrame:Inverse() * flash.PrimaryPart.CFrame)
                flash.Parent = tool.Model.Barrel
        
                flash.WeldPart:Destroy()
            end
        
            if flashCreated then
                for _, v in flash:GetChildren() do
                    v.Transparency = 0.01
                end
                flash.FrontFace.ShootLight.Enabled = true
                flash.FrontFace.Attachment.Funny.Enabled = true
            end
        
            local gunSmoke = tool.Model.MovingFrame.BulletSmokeHere.SmokeEffect
            gunSmoke:Emit(70)
            local gunSmoke2 = tool.Model.MovingFrame.BulletSmokeHere.SmokeEffect2
            gunSmoke2:Emit(70)
            
            if flashCreated then
                if tool:FindFirstChild("Model") ~= nil then
                    for _, vv in flash:GetChildren() do
                        task.spawn(function()
                            ts:Create(vv, TweenInfo.new(0.3), { Transparency = 1 }):Play()
                        end)
                    end

                    task.delay(0.14, function()
                        ts:Create(flash.FrontFace.ShootLight, TweenInfo.new(0.26), { Brightness = 0 }):Play()
                        ts:Create(flash.FrontFace.Attachment.Funny, TweenInfo.new(0.26), { Brightness = 0 }):Play()
                    end)
    
                    _sparkles.new({ Position = bulletSpawnPoint.Position, CFrame = tool.Model.MovingFrame.EjectionPoint.CFrame}, 
                    { Xmin = 40, Xmax = 92, Ymin = -16, Ymax = 16, Zmin = 32, Zmax = 58 }, { rate = math.random(18, 35), size = 0.1, 
                    color = ColorSequence.new(Color3.fromRGB(255, 130, 120), Color3.fromRGB(235, 170, 140)),
                    collideable = true, lightEmission = 1, lifetime = 1.4, trailLT = 0.04, client = player }):Emit("Shoot")
    
                    data.AdditionalMuzzleChance = math.clamp(data.AdditionalMuzzleChance - 0.12, 0, 1)
                end
            else data.AdditionalMuzzleChance = math.clamp(data.AdditionalMuzzleChance + 0.17, 0, 1) end
        
            WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "Shoot")
        
            RecoilEvent:FireClient(player, _data[tool.Name].RecoilStrength, 0.1, 0.5, "Shooting")
            AnimUpdateEv:FireClient(player, "Fire".. tool.Name, "new", { 
                animationId = WeaponHelpers.GetAnimation(tool.Name, "Fire"), animator = player.Character.Humanoid.Animator, speed = 1, 
                eventCallback = _animate.AnimationEvents.None, responseEvent = AnimUpdateEv, callbackEvent = AnimQueueUpd, priority = Enum.AnimationPriority.Action })
            AnimUpdateEv:FireClient(player, "Fire".. tool.Name, "Play", { transitionTime = 0 })
        
            local anim = tool.Model.AnimationController.Animator:LoadAnimation(tool.Model.AnimationController.Shooting)
            anim:Play()
            anim:AdjustSpeed(2)
        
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

                task.delay(_data[tool.Name].MechanismTime, function()
                    data.Mag -= 1
                    data.Feeded = true
    
                    data.Shooting = false
                end)
            else
                WeaponHelpers.PlaySound(player.Character, tool.Name, tool.Name.. "ChamberOut")
                
                data.Shooting = false
        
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
    
                WeaponHelpers.GenerateEffectsOnImpact(result, bulletSpawnPoint.Position, direction, player, tool.Name, 6, math.random(1, 2), 0.27, 2, true, char, true)
                
                local targetPlr = pls:GetPlayerFromCharacter(result.Instance.Parent)
                if targetPlr ~= nil then
                    if require(targetPlr.PlayerData).Rogue == false then
                        require(player.PlayerData).Rogue = true
                    end
                end
    
                if result.Instance.Name == "Head" then
                    _injury.CreateInjury(_injury.DamageType.Piercing, 120, player, result.Instance, true)
                else
                    _injury.CreateInjury(_injury.DamageType.Piercing, damage, player, result.Instance, true)
                end
                result.Instance:ApplyImpulse(tool.Model.Barrel.CFrame.LookVector * 120)
        
                local soundImpact = WeaponSounds.Parent.Injuries["FleshImpact".. tostring(math.random(1, 5))]:Clone()
                soundImpact.Parent = result.Instance
        
                repeat task.wait() until soundImpact.IsLoaded
                soundImpact:Play()
        
                task.wait(soundImpact.TimeLength + 0.5)
                soundImpact:Destroy()
            else
                WeaponHelpers.GenerateEffectsOnImpact(result, bulletSpawnPoint.Position, direction, player, tool.Name, 40, 18, 0.1, 1.4, true, char)
                result.Instance:ApplyImpulse(tool.Model.Barrel.CFrame.LookVector * 20)
        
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

    function WeaponHandler.ResetAnimations(player: Player, tool: Tool): ()
        WeaponHelpers.ResetAnimations(player, tool)
    end
end

return WeaponHandler