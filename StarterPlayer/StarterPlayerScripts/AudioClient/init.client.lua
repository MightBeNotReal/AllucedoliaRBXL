local rns = game:GetService("RunService")

local camera = workspace.CurrentCamera

local effect = Instance.new("CompressorSoundEffect", script)
effect.Name = "DistanceCompression"
effect.Attack = 0.12
effect.Priority = 2
effect.Release = 0.12
effect.Threshold = -40

local anotherEffect = Instance.new("DistortionSoundEffect", script)
anotherEffect.Name = "DistanceDistortion"
anotherEffect.Priority = 1
anotherEffect.Level = 0.24

local distanceReverb = Instance.new("ReverbSoundEffect", script)
distanceReverb.Name = "DistanceReverb"
distanceReverb.DecayTime = 1.5
distanceReverb.Density = 1
distanceReverb.DryLevel = -100
distanceReverb.Priority = 3

-- TODO: replace this with map manager's local audio sources
local allAudios = {}
local soundsToChange = {}
workspace.DescendantAdded:Connect(function(descendant: Sound)
    if not descendant:IsA("Sound") then return end
    descendant:SetAttribute("BaseVolume", descendant.Volume)
    allAudios[#allAudios+1] = descendant
end)

workspace.DescendantRemoving:Connect(function(descendant)
    if not descendant:IsA("Sound") then return end

    local audio = table.find(allAudios, descendant)
    if audio then table.remove(allAudios, audio) end
end)

rns.Heartbeat:Connect(function()
    for _, v in ipairs(allAudios) do
        if not v:IsA("Sound") then continue end

        if not v:FindFirstAncestorWhichIsA("BasePart") then print(v.Name) print(v.Parent.Name) continue end
        local dist = (camera.CFrame.Position - v:FindFirstAncestorWhichIsA("BasePart").Position).Magnitude
        if dist > 30 and dist < 150 then
            if not soundsToChange[v] then
                local oldVolume = v.Volume

                effect:Clone().Parent = v
                distanceReverb:Clone().Parent = v

                if not v:HasTag("DoNotDistort") then anotherEffect:Clone().Parent = v end
                soundsToChange[v] = v:GetPropertyChangedSignal("Volume"):Connect(function()
                    if math.abs(v.Volume - oldVolume) > 0.1 then v:SetAttribute("BaseVolume", v.Volume) end
                end)
            end
        else
            if soundsToChange[v] then
                if dist < 7 then
                    v.DistanceCompression:Destroy()
                    v.DistanceReverb:Destroy()

                    if not v:HasTag("DoNotDistort") then v.DistanceDistortion:Destroy() end

                    soundsToChange[v]:Disconnect()
                    soundsToChange[v] = nil
                else
                    if not v:HasTag("DoNotDistort") then
                        v.DistanceCompression.Attack = math.lerp(0, 0.12, dist / 150)
                        v.DistanceCompression.Release = math.lerp(0, 0.12, dist / 150)

                        v.DistanceDistortion.Level = math.lerp(0, 0.24, dist / 150)
                    end

                    v.DistanceReverb.DryLevel = math.lerp(0, -100, dist / 150)
                    v.DistanceReverb.WetLevel = math.lerp(0, -4, dist / 150)
                end
            end
        end
    end

    for i, _ in pairs(soundsToChange) do
        if not i:HasTag("DoNotDistort") then
            local volume = i:GetAttribute("BaseVolume") + math.random(-99, 99) / 1000
            i.Volume = volume

            local distSfx = i:FindFirstChild("DistanceDistortion")
            if distSfx then distSfx.Level = math.random(240, 260) / 1000 end
        end
    end
end)
