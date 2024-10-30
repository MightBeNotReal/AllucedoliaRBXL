-- [[ Services and modules
local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local ds = game:GetService("Debris")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ss = game:GetService("ServerStorage")
local cs = game:GetService("CollectionService")

local module = require(script:WaitForChild("InjuryModule"))

local _sparkles = require(rs.SparklesModule)
local _animate = require(rs.AnimatingModule)
local _walkState = require(sss.MovementServer.WalkStateManager)
-- ]]

-- [[ References
local InjuriesRig = ss.EquipmentRigs.InjuriesRig
-- ]]

-- [[ Event
local events = rs.RemoteEvents.Injuries
local updateAnimEvent = events.AnimationUpdateEvent
-- ]]

-- [[ Sounds
local sounds = rs.Sounds.Injuries
-- ]]

-- [[ Player management
local bleedDebounce = {}
local altBleedDebounces = {}

local adrenalineRushes = {}
-- ]]

-- [[ Funny decals
local bloodSplatters = {
    "rbxassetid://195871208",
    "rbxassetid://195871375",
    "rbxassetid://6533522632",
    "rbxassetid://6533523200",
    "rbxassetid://6533522408"
}

local minorBloodSplatters = {
    "rbxassetid://6533577611",
    "rbxassetid://6533576652",
    "rbxassetid://6533576407",
    "rbxassetid://6533576652",
    "rbxassetid://508050994",
    "rbxassetid://508050980",
    "rbxassetid://195871375"
}

local sprayedBloodIds = {
    "rbxassetid://10189717077",
    "rbxassetid://2328906097",
    "rbxassetid://423281753"
}
-- ]]

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function bleedingAnimation(player)
    rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Internal", { 
        BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
        Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })

    _walkState.ChangeWalkSpeed(player, 0)
    rs.RemoteEvents.Injuries.UpdateUIBobble:FireClient(player, player)

    coroutine.yield("FirstCough")

    updateAnimEvent:FireClient(player, "BloodCough", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "SecondCough" })
    -- TODO: play cough sound

    task.wait(0.3)
    
    local effect = player.Character.Head.BloodCough
    effect.Attachment.Blood:Emit(95)

    task.wait(0.18)

    rs.Sounds.Injuries.BloodCough:Play()
    effect.Attachment.Blood:Emit(70)

    coroutine.yield("SecondCough")

    updateAnimEvent:FireClient(player, "BloodCough", "SubscribeOnEvent", { event = _animate.AnimationEvents.Keyframe, targetKeyframe = "DasEnde" })
    -- TODO: play cough sound x2

    effect.Attachment.Blood:Emit(120)
end

sss.ServerBindables.Injuries.BloodHitGround.Event:Connect(function(chunk, hit)
    local rayCastParams = RaycastParams.new()
    rayCastParams.FilterDescendantsInstances = { cs:GetTagged("Character") }
    rayCastParams.FilterType = Enum.RaycastFilterType.Exclude

    local rayOrigin = chunk.Position
    local rayDirection = (hit.Position - chunk.Position).Unit * 10
    local raycastResult = workspace:Raycast(rayOrigin, rayDirection, rayCastParams)

    chunk:Destroy()

    if raycastResult == nil then return end

    local position = raycastResult.Position

    local part = Instance.new("Part", raycastResult.Instance)

    part.Size = Vector3.new(math.random(12, 36) / 10, 0.08, math.random(12, 36) / 10)
    part.CFrame = CFrame.lookAt(position + Vector3.new(math.random(-20, 20) / 100, 0, math.random(-20, 20) / 100), part.Position)

    part.Material = Enum.Material.Metal

    part.Anchored = true

    part.Transparency = 1

    part.CanCollide = false
    part.CanQuery = false

    local decal = Instance.new("Decal", part)
    decal.Transparency = -0.5
    decal.Texture = minorBloodSplatters[math.random(1, #minorBloodSplatters)]
    decal.Face = Enum.NormalId.Top

    decal.Color3 = Color3.fromRGB(255, 0, 0)

    local sound = sounds["Bleeding".. tostring(math.random(1, 4))]:Clone()
    sound.Parent = part
    sound:Play()

    ds:AddItem(part, 27)
end)

sss.ServerBindables.Injuries.InjuryCreated.Event:Connect(function(player, damage)
    _walkState.UpdateAdrenalineRush(player, damage)
end)

sss.ServerBindables.Injuries.FunnyDamageEvent.Event:Connect(function(character)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = {character}
    params.FilterType = Enum.RaycastFilterType.Exclude

    local raycast = workspace:Raycast(character.HumanoidRootPart.Position, Vector3.new(0, -10, 0), params)
    if raycast == nil then return end

    local position = raycast.Position
    local part = Instance.new("Part", raycast.Instance)

    part.Size = Vector3.new(math.random(55, 78) / 10, 0.08, math.random(55, 78) / 10)
    part.CFrame = CFrame.lookAt(position + Vector3.new(math.random(-20, 20) / 100, 0, math.random(-20, 20) / 100), part.Position)

    part.Material = Enum.Material.Metal

    part.Anchored = true

    part.Transparency = 1

    part.CanCollide = false
    part.CanQuery = false

    local decal = Instance.new("Decal", part)
    decal.Transparency = -0.5
    decal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
    decal.Face = Enum.NormalId.Top

    decal.Color3 = Color3.fromRGB(125, 0, 0)

    ds:AddItem(part, 48)
end)

sss.ServerBindables.Injuries.BulletPenetration.Event:Connect(function(result: RaycastResult)
    local position, normal = result.Position, result.Normal
    local part = Instance.new("Part", result.Instance)

    part.Size = Vector3.new(math.random(55, 78) / 10, math.random(55, 78) / 10, 0.08)
    part.CFrame = CFrame.lookAt(position, position + normal)

    part.Material = Enum.Material.Metal

    part.Anchored = true

    part.Transparency = 1

    part.CanCollide = false
    part.CanQuery = false

    local decal = Instance.new("Decal", part)
    decal.Transparency = -0.5
    decal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
    decal.Face = Enum.NormalId.Front

    decal.Color3 = Color3.fromRGB(125, 0, 0)

    ds:AddItem(part, 48)

    local sound = sounds["BloodSplash".. math.random(1, 3)]:Clone()
    sound.Parent = part
    sound:Play()

    for _ = math.random(1, 3), 0, -1 do
        local bloodPart = Instance.new("Part", result.Instance)

        bloodPart.Size = Vector3.new(math.random(12, 36) / 10, math.random(12, 36) / 10, 0.08)
        bloodPart.CFrame = CFrame.lookAt(position, position + normal)
    
        bloodPart.Material = Enum.Material.Metal
    
        bloodPart.Anchored = true
    
        bloodPart.Transparency = 1
    
        bloodPart.CanCollide = false
        bloodPart.CanQuery = false
    
        local bloodDecal = Instance.new("Decal", bloodPart)
        bloodDecal.Transparency = -0.5
        bloodDecal.Texture = minorBloodSplatters[math.random(1, #minorBloodSplatters)]
        bloodDecal.Face = Enum.NormalId.Front
    
        bloodDecal.Color3 = Color3.fromRGB(255, 0, 0)
    
        ds:AddItem(bloodPart, 27)
    end
end)

rns.Heartbeat:Connect(function(deltaTime)
    for i, v in pairs(bleedDebounce) do
        if v > 0 then
            bleedDebounce[i] = v - deltaTime
        end
    end

    for i, v in pairs(altBleedDebounces) do
        if v > 0 then
            altBleedDebounces[i] = v - deltaTime
        end
    end

    for i, v in pairs(adrenalineRushes) do
        if v > 0 then
            adrenalineRushes[i] = v - deltaTime
        elseif v <= 0 then
            rs.RemoteEvents.Injuries.AdrenalineRush:FireClient(i, false)
            sss.ServerBindables.Injuries.AdrenalineRush:Fire(i, false)
        end
    end
end)

rs.RemoteEvents.Injuries.CheckForAdrenalineRush.OnInvoke = function(player: Player): boolean
    local data = _walkState.GetWalkStateData(player)
    if data.AdrenalineRush > 0 then return true else return false end
end

pls.PlayerAdded:Connect(function(player)
    player.CharacterAppearanceLoaded:Connect(function(char)
        local hum = char:FindFirstChildOfClass("Humanoid")
        hum.Died:Once(function()
            local params = RaycastParams.new()
            params.FilterDescendantsInstances = {char}
            params.FilterType = Enum.RaycastFilterType.Exclude
        
            local raycast = workspace:Raycast(char.HumanoidRootPart.Position, Vector3.new(0, -10, 0), params)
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
            
                ds:AddItem(part, 60)
            end
        end)

        bleedDebounce[player] = 0
        altBleedDebounces[player] = 0
    
        if not char.Head:FindFirstChild("BloodCough") then
            local weld = InjuriesRig.BloodCough:Clone()
            
            local weldPart = char:WaitForChild(weld.WeldPart.Value.Name)
            
            WeldThing(weld, weldPart, weld.WeldPart.Value.CFrame:Inverse() * weld.CFrame)
            weld.Parent = char.Head
        end
    
        for _, v in char:GetChildren() do
            if not v:IsA("BasePart") or v:FindFirstChild("LimbData") then continue end
    
            local folder = Instance.new("Folder", v)
            folder.Name = "LimbData"
            
            local injuries = Instance.new("Folder", folder)
            injuries.Name = "InjuriesList"
    
            local integrity = Instance.new("NumberValue", folder)
            integrity.Name = "LimbIntegrity"
            integrity.Value = 50
    
            rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Bleeding", { 
                BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
                Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })
    
            injuries.ChildAdded:Connect(function(injury)
                injury.Changed:Connect(function()
                    local value = injury.Value
                    if value <= 0 then
                        injury:Destroy()
                    else
                        if hum.Health <= 0 then ds:AddItem(injury, 20) return end

                        if injury.Name == "BleedingButInternal" then
                            if player.Character ~= nil then
                                rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Bleeding", { 
                                    BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
                                    Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })
                            end

                            if module.GetAllDamageByType(player.Character, "BleedingButInternal") 
                            + module.GetAllDamageByType(player.Character, "Bleeding") >= 24 then require(script.Parent.MovementServer.MobStateHandler).CritEmJohn(player) end
    
                            local damage = module.GetAllDamageByType(char, "BleedingButInternal")
                            if damage > 12  and altBleedDebounces[player] <= 0 then
                                updateAnimEvent:FireClient(player, "BloodCough", "new", { 
                                    animationId = "rbxassetid://17053368055", animator = char.Humanoid.Animator, speed = 1, 
                                    eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "FirstCough" })
                                updateAnimEvent:FireClient(player, "BloodCough", "Play", { transitionTime = 1 })
    
                                local taskCoro = coroutine.create(bleedingAnimation)
                                coroutine.resume(taskCoro, player)

                                require(script.Parent.ItemServer.ItemHandler).DropItemsAndReset(player)
    
                                local connection = nil
                                connection = updateAnimEvent.OnServerEvent:Connect(function(pl, trigger, keyframe)
                                    if trigger ~= "Keyframe" or pl ~= player then return end
    
                                    coroutine.resume(taskCoro, player)
                                    if keyframe == "DasEnde" then
                                        _walkState.ChangeWalkSpeed(player, 16)
                                        rs.RemoteEvents.Injuries.UpdateUIBobble:FireClient(player, player)
    
                                        connection:Disconnect()
                                    end
                                end)
    
                                altBleedDebounces[player] = 24
                            end
                        elseif injury.Name == "Bleeding" then
                            if player.Character ~= nil then
                                rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Bleeding", { 
                                    BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
                                    Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })
                            end

                            if module.GetAllDamageByType(player.Character, "BleedingButInternal") 
                            + module.GetAllDamageByType(player.Character, "Bleeding") >= 24 then require(script.Parent.MovementServer.MobStateHandler).CritEmJohn(player) end

                            if value > 7 then
                                local velocity = math.max(math.floor(value * 0.75))
    
                                _sparkles.new({ CFrame = injuries.Parent.Parent.CFrame }, { Xmin = velocity, Xmax = velocity }, { rate = math.random(1, 2), 
                                size = 0.07, color = ColorSequence.new(Color3.fromRGB(170, 0, 0),Color3.fromRGB(140, 0, 0)), 
                                collideable = true, trailLT = 0.02, lightEmission = 0, lifetime = 2, touchedEvent = sss.ServerBindables.Injuries.BloodHitGround }):Emit("Spray")
    
                                task.delay(0.8, function()
                                    local sound = sounds.BleedingDroplets:Clone()
                                    sound.Parent = char.HumanoidRootPart
    
                                    sound:Play()
    
                                    task.wait(sound.TimeLength + 0.4)
    
                                    sound:Destroy()
                                end)
                            end
                        end
                    end
                end)
            end)
        end
    end)
end)