-- [[ Services and modules
local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local ds = game:GetService("Debris")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ss = game:GetService("ServerStorage")

local module = require(script:WaitForChild("InjuryModule"))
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

local storedPuddles = {}
-- ]]

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function SpawnSplatter(position)
    local splatter = rs.Effects.Injuries.BloodPuddle:Clone()

    splatter.CFrame = CFrame.new(position) * CFrame.Angles(0, math.random(30, 360), 0)

    splatter.Anchored = true
    splatter.CanCollide = false

    splatter.Parent = workspace
    ts:Create(splatter, TweenInfo.new(2.7, Enum.EasingStyle.Circular), { Size = Vector3.new(math.random(1080, 1640) / 1000, 0.07, math.random(780, 1320) / 1000) }):Play()

    storedPuddles[splatter] = 25
end

local function GenerateBleedingEffect(cframe, velocity, rate, size, lifetime, collideable)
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

		part.CFrame = cframe * CFrame.Angles(0, 0, math.rad(90)) + Vector3.new(math.random(0, 1) * size, part.Size.Y / 2, math.random(0, 1) * size)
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
end

local function bleedingAnimation(player)
    rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Internal", { 
        BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
        Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })

    sss.ServerBindables.StopPlayerFromMoving:Fire(player, true)
    rs.RemoteEvents.Injuries.UpdateUIBobble:FireClient(player, player)

    coroutine.yield("FirstCough")

    updateAnimEvent:FireClient(player, "SubscribeOnEvent", { trigger = "Keyframe", targetKeyframe = "SecondCough" })
    -- play cough sound

    task.wait(0.3)
    
    local effect = player.Character.Head.BloodCough
    effect.Attachment.Blood:Emit(95)

    task.wait(0.18)

    rs.Sounds.Injuries.BloodCough:Play()
    effect.Attachment.Blood:Emit(70)

    coroutine.yield("SecondCough")

    updateAnimEvent:FireClient(player, "SubscribeOnEvent", { trigger = "Keyframe", targetKeyframe = "DasEnde" })
    -- play cough sound x2

    effect.Attachment.Blood:Emit(120)
end

local function OnCharacterAdded(char)
    local player = pls:GetPlayerFromCharacter(char)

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
        integrity.Value = 100

        rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Bleeding", { 
            BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
            Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })

        injuries.ChildAdded:Connect(function(injury)
            injury.Changed:Connect(function()
                local value = injury.Value
                if value <= 0 then
                    injury:Destroy()
                else
                    if injury.Name == "BleedingButInternal" then
                        local hum = injury.Parent.Parent.Parent.Parent:FindFirstChildOfClass("Humanoid")
                        if not hum or hum.Health <= 0 then return end

                        local damage = module.GetAllDamageByType(char, "BleedingButInternal")
                        if damage > 17  and altBleedDebounces[player] <= 0 then
                            updateAnimEvent:FireClient(player, "Play", { 
                                animationId = "rbxassetid://17053368055", speed = 1, transitionTime = 1, trigger = "Keyframe", targetKeyframe = "FirstCough" })

                            local taskCoro = coroutine.create(bleedingAnimation)
                            coroutine.resume(taskCoro, player)

                            local connection = nil
                            connection = updateAnimEvent.OnServerEvent:Connect(function(pl, trigger, keyframe)
                                if trigger ~= "Keyframe" or pl ~= player then return end

                                coroutine.resume(taskCoro, player)
                                if keyframe == "DasEnde" then
                                    sss.ServerBindables.StopPlayerFromMoving:Fire(player, false)
                                    rs.RemoteEvents.Injuries.UpdateUIBobble:FireClient(player, player)

                                    connection:Disconnect()
                                end
                            end)

                            altBleedDebounces[player] = 24
                        end
                    elseif injury.Name == "Bleeding" then
                        rs.RemoteEvents.Injuries.InjuryCreated:FireClient(player, "Bleeding", { 
                            BleedingButInternal = module.GetAllDamageByType(player.Character, "BleedingButInternal"), 
                            Bleeding = module.GetAllDamageByType(player.Character, "Bleeding") })

                        if value > 4 then
                            GenerateBleedingEffect(injuries.Parent.Parent.CFrame, math.max(value / 1.5, 12), math.max(value * 0.75, 24), math.max(0.02 * value, 0.2), 2, false)

                            task.delay(0.8, function()
                                local sound = sounds.BleedingDroplets:Clone()
                                sound.Parent = char.HumanoidRootPart

                                sound:Play()

                                task.wait(sound.TimeLength + 0.4)

                                sound:Destroy()
                            end)
                        end

                        local damage = module.GetAllDamageByType(char, "Bleeding")
                        if damage < 12 or bleedDebounce[player] > 0 then return end

                        local params = RaycastParams.new()
                        params.FilterDescendantsInstances = {char}
                        params.FilterType = Enum.RaycastFilterType.Exclude

                        local result = workspace:Raycast(char.HumanoidRootPart.Position, Vector3.new(0, -10, 0), params)

                        if result == nil then return end

                        task.wait(0.6)

                        local sound = sounds["Bleeding".. tostring(math.random(1, 4))]:Clone()
                        sound.Parent = char.HumanoidRootPart
                        sound:Play()

                        task.wait(0.8)

                        if result.Instance.Name ~= "BloodPuddle" then
                            SpawnSplatter(result.Position + Vector3.new(math.random(-0.5, 0.5), 0, math.random(-0.5, 0.5)))
                        else
                            if not table.find(storedPuddles, result.Instance) then return end

                            ts:Create(result.Instance, TweenInfo.new(2.5), { Size = result.Instance.Size + Vector3.new(0.4, 0, 0.45) }):Play()

                            storedPuddles[result.Instance] = 25
                        end

                        bleedDebounce[player] = 12

                        task.wait(sound.TimeLength)

                        sound:Destroy()
                    end
                end
            end)
        end)
    end
end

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

    for i, v in pairs(storedPuddles) do
        if v > 0 then
            storedPuddles[i] = v - deltaTime
        elseif v <= 0 then
            storedPuddles[i] = nil

            ts:Create(i, TweenInfo.new(3), { Transparency = 1 }):Play()
            task.wait(3.1)

            i:Destroy()
        end
    end
end)

sss.ServerBindables.CharacterLoadedFirstTime.Event:Connect(function(player)
    OnCharacterAdded(player.Character)
end)

pls.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(OnCharacterAdded)
end)