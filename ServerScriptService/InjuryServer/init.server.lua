local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ds = game:GetService("Debris")

local gorDebris = Instance.new("Folder", workspace)
gorDebris.Name = "GorDebris"

local _binder = require(rs.ValueBinder)
local _audio = require(rs.AudioHandler)

local _overlay = require(rs.VisualEffects.OverlayModule)

local _module = require(script.InjuryModule)
local _blood = require(script.BleedingModule)

_binder.Subscribe("PainChangedOnLimb", function(player, limb, painDelta)
    local hum = limb.Parent.Humanoid
    hum.Health -= painDelta
end, true)

local function clampToSurface(localPos, halfSize, localNormal, margin)
    local nx, ny, nz = math.abs(localNormal.X), math.abs(localNormal.Y), math.abs(localNormal.Z)
    local x, y, z = localPos.X, localPos.Y, localPos.Z

    if nx < 0.9 then
        local limit = math.max(halfSize.X - margin, 0)
        x = math.clamp(x, -limit, limit)
    end
    if ny < 0.9 then
        local limit = math.max(halfSize.Y - margin, 0)
        y = math.clamp(y, -limit, limit)
    end
    if nz < 0.9 then
        local limit = math.max(halfSize.Z - margin, 0)
        z = math.clamp(z, -limit, limit)
    end

    return Vector3.new(x, y, z)
end

local sprayedBloodIds = {
    "rbxassetid://6533576407",
    "rbxassetid://508050994",
    "rbxassetid://508050980",
    "rbxassetid://195871375"
}

local FaceAccessories = {
    Enum.AccessoryType.Face,
    Enum.AccessoryType.Eyebrow,
    Enum.AccessoryType.Eyelash
}

local DecapitatedAccessories = {
    Enum.AccessoryType.Face,
    Enum.AccessoryType.Hair,
    Enum.AccessoryType.Eyebrow,
    Enum.AccessoryType.Eyelash
}

local JawAccessories = {
    Enum.AccessoryType.Face,
    Enum.AccessoryType.Eyebrow,
    Enum.AccessoryType.Eyelash,
    Enum.AccessoryType.Neck
}

local HeadAccessories = {
    Enum.AccessoryType.Hat
}

local overlayParams = RaycastParams.new()
overlayParams.RespectCanCollide = true
overlayParams.CollisionGroup = "GoreEffects"

local GorInteractions = {
    ["NormalMedium"] = function(raycast, injury, data)
        local hit = raycast.Instance

        local localPos = hit.CFrame:PointToObjectSpace(raycast.Position)
        local localNormal = hit.CFrame:VectorToObjectSpace(-raycast.Normal)
        local halfSize = hit.Size / 2

        local clampedLocalPos = clampToSurface(localPos, halfSize, localNormal, 0.2)
        local worldPos = hit.CFrame:PointToWorldSpace(clampedLocalPos)

        local overlay, cutOverlay = _overlay.new("Medium")

        cutOverlay.CFrame = CFrame.lookAt(worldPos + raycast.Normal * 0.2, worldPos + raycast.Normal)
            * CFrame.Angles(math.rad(-90), 0, 0)
        cutOverlay.Size = Vector3.new(math.random(200, 600) / 1000, 0.001, math.random(200, 600) / 1000)
        cutOverlay.Transparency = 1

        task.spawn(function()
            local realisticParent = overlay:Update(0.001, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", realisticParent)
            weld.Part0 = cutOverlay
            weld.Part1 = realisticParent
            cutOverlay.Parent = realisticParent
        end)

        local decal = Instance.new("Decal", cutOverlay)
        decal.Face = Enum.NormalId.Top
        decal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        decal.ZIndex = 2

        local otherDecal = Instance.new("Decal", cutOverlay)
        otherDecal.Face = Enum.NormalId.Bottom
        otherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        otherDecal.ZIndex = 2

        local cutWeld = Instance.new("WeldConstraint", cutOverlay)
        cutWeld.Part0 = cutOverlay
        cutWeld.Part1 = hit

        local bulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        bulletHole.Parent = hit
        bulletHole.CFrame =
            CFrame.new(worldPos - raycast.Normal * 0.11, worldPos + raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        _audio.playOnce(rs.Sounds.Injuries, "Drips", bulletHole, 0.35)

        local bulHoleWeld = Instance.new("WeldConstraint", bulletHole)
        bulHoleWeld.Part0 = hit
        bulHoleWeld.Part1 = bulletHole

        local outOverlay, outInstance = _overlay.new("Medium")

        outInstance.CFrame = CFrame.new(data.CurrentPosition + data.Direction * 0.2, data.CurrentPosition + data.Direction * 5)
            * CFrame.Angles(math.rad(-90), 0, 0)
        outInstance.Size = Vector3.new(math.random(200, 600) / 1000, 0.001, math.random(200, 600) / 1000)
        outInstance.Transparency = 1

        task.spawn(function()
            local realisticParent = outOverlay:Update(0.001, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", outInstance)
            weld.Part0 = outInstance
            weld.Part1 = realisticParent
            outInstance.Parent = realisticParent
        end)

        local anotherDecal = Instance.new("Decal", outInstance)
        anotherDecal.Face = Enum.NormalId.Top
        anotherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        anotherDecal.ZIndex = 2

        local anototherDecal = Instance.new("Decal", outInstance)
        anototherDecal.Face = Enum.NormalId.Bottom
        anototherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        anototherDecal.ZIndex = 2

        local outWeld = Instance.new("WeldConstraint", outInstance)
        outWeld.Part0 = outInstance
        outWeld.Part1 = hit

        local exitBulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        exitBulletHole.Parent = hit

        local exitClamped = clampToSurface(
            hit.CFrame:PointToObjectSpace(data.CurrentPosition),
            halfSize, -hit.CFrame:VectorToObjectSpace(raycast.Normal), 0.2)
        exitClamped = hit.CFrame:PointToWorldSpace(exitClamped)
        exitBulletHole.CFrame =
            CFrame.new(data.CurrentPosition - raycast.Normal * 0.11, data.CurrentPosition - raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        hit.Transparency = 0.001

        local exitBulHoleWeld = Instance.new("WeldConstraint", exitBulletHole)
        exitBulHoleWeld.Part0 = hit
        exitBulHoleWeld.Part1 = exitBulletHole

        _audio.playOnce(rs.Sounds.Injuries, "FleshExplosion", exitBulletHole, 0.6)
        _audio.playOnce(rs.Sounds.Injuries, "BloodSpray", exitBulletHole, 0.4)

        local bloodSpray = rs.Effects.Injuries.BloodSpray:Clone()
        bloodSpray.CFrame = CFrame.new(data.CurrentPosition, data.CurrentPosition + raycast.Normal)
        bloodSpray.Parent = hit

        local params = RaycastParams.new()
        params.RespectCanCollide = true
        params.CollisionGroup = "Default"
        params.FilterDescendantsInstances = {workspace.GorDebris}
        params.FilterType = Enum.RaycastFilterType.Exclude

        local bloodSprayCheck = workspace:Raycast(data.CurrentPosition, data.Direction, params)
        if bloodSprayCheck and (data.CurrentPosition - bloodSprayCheck.Position).Magnitude <= 40 then
            local sprayOverlay, sprayInstance = _overlay.new("Low")

            local pos = bloodSprayCheck.Position
            local norm = bloodSprayCheck.Normal

            sprayInstance.CFrame = CFrame.new(pos + norm * 0.2, pos + norm * 5)
                * CFrame.Angles(math.rad(-90), 0, 0)
            sprayInstance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
            sprayInstance.Transparency = 1

            task.spawn(function()
                local realisticParent = sprayOverlay:Update(0.001, 2, overlayParams)
                local weld = Instance.new("WeldConstraint", sprayInstance)
                weld.Part0 = sprayInstance
                weld.Part1 = realisticParent
                sprayInstance.Parent = realisticParent
            end)
        end

        _blood.throwBlood(math.random(4, 7), data.CurrentPosition, data.CurrentPosition + raycast.Normal, 4, 9)

        local dir = data.Direction.Unit
        local localThrowPos = hit.CFrame:PointToObjectSpace(data.CurrentPosition)
        local localThrowDir = hit.CFrame:VectorToObjectSpace(dir)

        local function getWorld()
            local cf = hit.CFrame
            local pos = cf:PointToWorldSpace(localThrowPos)
            local d = cf:VectorToWorldSpace(localThrowDir)
            return pos, d
        end

        task.spawn(function()
            for _ = 1, math.random(28, 42) do
                if not hit or not hit.Parent then break end

                local pos, d = getWorld()
                _blood.throwBlood(math.random(1, 3), pos + d * 0.5, pos + d, 1, 4)

                task.wait(math.random(120, 300) / 1000)
            end
        end)

        local bloodSprayWeld = Instance.new("WeldConstraint", bloodSpray)
        bloodSprayWeld.Part0 = hit
        bloodSprayWeld.Part1 = bloodSpray

        for _, v in ipairs(bloodSpray:GetChildren()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.4, function() v.Enabled = false end) end
        end
        task.delay(2, function() bloodSpray:Destroy() end)

        injury.InjuryVFX = {bulletHole, exitBulletHole, cutOverlay}
    end,
    ["HeadshotMedium"] = function(raycast, injury, data)
        local hit = raycast.Instance

        local color = hit.Parent["Body Colors"].HeadColor3
        local headGor = rs.Effects.Injuries.GoreModels:FindFirstChild("HeadGorMiddle".. math.random(1, 3)):Clone()
        if headGor:FindFirstChild("Skin") then headGor.Skin.Color = color end

        headGor:PivotTo(hit.CFrame)
        headGor.Parent = hit

        for _, v in pairs(hit.Parent:GetChildren()) do
            if v:IsA("Accessory") then
                if table.find(FaceAccessories, v.AccessoryType) then v:Destroy()
                elseif table.find(HeadAccessories, v.AccessoryType) then
                    v.Parent = gorDebris
                    v.Handle.CanCollide = true
                    v.Handle.Massless = false
                    v.Handle:ApplyImpulse(data.Direction * math.random(6, 17) * v.Handle.Mass)

                    ds:AddItem(v, 60)
                end
            end
        end

        hit.face:Destroy()

        local weldCon = Instance.new("WeldConstraint")
        weldCon.Part0 = headGor.PrimaryPart
        weldCon.Part1 = hit
        weldCon.Parent = headGor

        local overlay, instance = _overlay.new("Medium")

        instance.CFrame = CFrame.new(data.CurrentPosition + data.Direction * 0.2, data.CurrentPosition + data.Direction * 5)
            * CFrame.Angles(math.rad(-90), 0, 0)
        instance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
        instance.Transparency = 1

        _audio.playOnce(rs.Sounds.Injuries, "Drips", instance, 0.35)

        task.spawn(function()
            local realisticParent = overlay:Update(0.1, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", instance)
            weld.Part0 = instance
            weld.Part1 = realisticParent
            instance.Parent = realisticParent
        end)

        local decal = Instance.new("Decal", instance)
        decal.Face = Enum.NormalId.Top
        decal.Texture = _blood.BloodSplatters[math.random(1, #_blood.BloodSplatters)]
        decal.ZIndex = 2

        local anotherDecal = Instance.new("Decal", instance)
        anotherDecal.Face = Enum.NormalId.Bottom
        anotherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        anotherDecal.ZIndex = 2

        local exitBulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        exitBulletHole.Parent = hit

        exitBulletHole.CFrame =
            CFrame.new(data.CurrentPosition - raycast.Normal * 0.062, data.CurrentPosition - raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        local exitBulHoleWeld = Instance.new("WeldConstraint", exitBulletHole)
        exitBulHoleWeld.Part0 = hit
        exitBulHoleWeld.Part1 = exitBulletHole

        _audio.playOnce(rs.Sounds.Injuries, "FleshExplosion", exitBulletHole, 0.55)
        _audio.playOnce(rs.Sounds.Injuries, "BloodSpray", exitBulletHole, 0.45)

        _audio.playOnce(rs.Sounds.Injuries.GoreInteractions, "HeadshotMedium", headGor.PrimaryPart, 0.66)

        hit.Transparency = 1
        hit.CanCollide = false
        hit.CanQuery = false
        hit.CanTouch = false

        local entryBloodVfx = rs.Effects.Injuries.BloodEffect:Clone()
        entryBloodVfx.Position = raycast.Position
        entryBloodVfx.Parent = hit

        local bloodEffectWeld = Instance.new("WeldConstraint")
        bloodEffectWeld.Part0 = hit
        bloodEffectWeld.Part1 = entryBloodVfx
        bloodEffectWeld.Parent = entryBloodVfx

        for _, v in ipairs(entryBloodVfx:GetDescendants()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.25, function() v.Enabled = false end) end
        end
        task.delay(2, function() entryBloodVfx:Destroy() end)

        local bloodSpray = rs.Effects.Injuries.BloodSpray:Clone()
        bloodSpray.CFrame = CFrame.new(data.CurrentPosition, data.CurrentPosition + data.Direction)
        bloodSpray.Parent = hit

        local bloodSprayWeld = Instance.new("WeldConstraint")
        bloodSprayWeld.Part0 = hit
        bloodSprayWeld.Part1 = bloodSpray
        bloodSprayWeld.Parent = bloodSpray

        local params = RaycastParams.new()
        params.RespectCanCollide = true
        params.CollisionGroup = "Default"
        params.FilterDescendantsInstances = {workspace.GorDebris}
        params.FilterType = Enum.RaycastFilterType.Exclude

        local bloodSprayCheck = workspace:Raycast(data.CurrentPosition, data.Direction, params)
        if bloodSprayCheck and (data.CurrentPosition - bloodSprayCheck.Position).Magnitude <= 40 then
            local sprayOverlay, sprayInstance = _overlay.new("Low")

            local pos = bloodSprayCheck.Position
            local norm = bloodSprayCheck.Normal

            sprayInstance.CFrame = CFrame.new(pos + norm * 0.2, pos + norm * 5)
                * CFrame.Angles(math.rad(-90), 0, 0)
            sprayInstance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
            sprayInstance.Transparency = 1

            task.spawn(function()
                local realisticParent = sprayOverlay:Update(0.001, 2, overlayParams)
                local weld = Instance.new("WeldConstraint", sprayInstance)
                weld.Part0 = sprayInstance
                weld.Part1 = realisticParent
                sprayInstance.Parent = realisticParent
            end)
        end

        for _, v in ipairs(bloodSpray:GetChildren()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.4, function() v.Enabled = false end) end
        end
        task.delay(2, function() bloodSpray:Destroy() end)

        local headburstEffect = rs.Effects.Injuries.Debris["Splatter".. math.random(1, 6)]:Clone()
        headburstEffect.Size = Vector3.new(0.02, 0.02, 0.02)
        headburstEffect.Position = data.CurrentPosition

        local burstWeld = Instance.new("WeldConstraint")
        burstWeld.Part0 = hit
        burstWeld.Part1 = headburstEffect
        burstWeld.Parent = headburstEffect

        ts:Create(headburstEffect, TweenInfo.new(0.29, Enum.EasingStyle.Exponential), {
            Size = Vector3.new(0.7, 0.7, 0.7), Color = Color3.fromRGB(120, 40, 40), Transparency = 1 }):Play()
        task.delay(0.29, function() headburstEffect:Destroy() end)

        _blood.throwBlood(math.random(7, 12), data.CurrentPosition + data.Direction * 0.5, data.CurrentPosition + data.Direction, 8, 12)

        local dir = data.Direction.Unit
        local localPos = hit.CFrame:PointToObjectSpace(data.CurrentPosition)
        local localDir = hit.CFrame:VectorToObjectSpace(dir)

        local function getWorld()
            local cf = hit.CFrame
            local pos = cf:PointToWorldSpace(localPos)
            local d = cf:VectorToWorldSpace(localDir)
            return pos, d
        end

        task.spawn(function()
            for _ = 1, math.random(28, 42) do
                if not hit or not hit.Parent then break end

                local pos, d = getWorld()
                _blood.throwBlood(math.random(1, 3), pos + d * 0.5, pos + d, 1, 4)

                task.wait(math.random(50, 200) / 1000)
            end
        end)

        injury.InjuryVFX = {headGor}
    end,
    ["JawShotOffMedium"] = function(raycast, injury, data)
        local hit = raycast.Instance

        for _, v in pairs(hit.Parent:GetChildren()) do
            if v:IsA("Accessory") then
                if table.find(JawAccessories, v.AccessoryType) then v:Destroy()
                elseif table.find(HeadAccessories, v.AccessoryType) then
                    v.Parent = gorDebris
                    v.Handle.CanCollide = true
                    v.Handle.Massless = false
                    v.Handle:ApplyImpulse(data.Direction * math.random(6, 17) * v.Handle.Mass)

                    ds:AddItem(v)
                end
            end
        end

        local color = hit.Parent["Body Colors"].HeadColor3
        local headGor = rs.Effects.Injuries.GoreModels:FindFirstChild("HeadGorJaw" .. math.random(1, 2)):Clone()
        if headGor:FindFirstChild("Skin") then headGor.Skin.Color = color end

        hit.face:Destroy()

        headGor:PivotTo(hit.CFrame)
        headGor.Parent = hit

        _audio.playOnce(rs.Sounds.Injuries, "Drips", headGor.PrimaryPart, 0.35)
        _audio.playOnce(rs.Sounds.Injuries, "BloodSpray", headGor.PrimaryPart, 0.4)

        _audio.playOnce(rs.Sounds.Injuries, "ExtremeBloodloss", headGor.PrimaryPart, 0.65)
        _audio.playOnce(rs.Sounds.Injuries.GoreInteractions, "JawMedium", headGor.PrimaryPart, 0.7)

        local weldCon = Instance.new("WeldConstraint")
        weldCon.Part0 = headGor.PrimaryPart
        weldCon.Part1 = hit
        weldCon.Parent = headGor

        local overlay, cutOverlay = _overlay.new("Low")

        local torsoPosition = hit.Parent.Torso.Position + Vector3.new(0, 0.15, 0)
        cutOverlay.CFrame = CFrame.lookAt(torsoPosition + raycast.Normal * 1.2, torsoPosition)
            * CFrame.Angles(math.rad(-90), 0, 0)
        cutOverlay.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
        cutOverlay.Transparency = 1

        task.spawn(function()
            local realisticParent = overlay:Update(0.001, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", cutOverlay)
            weld.Part0 = cutOverlay
            weld.Part1 = realisticParent
            cutOverlay.Parent = realisticParent
        end)

        local decal = Instance.new("Decal", cutOverlay)
        decal.Face = Enum.NormalId.Top
        decal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        decal.ZIndex = 2

        local otherDecal = Instance.new("Decal", cutOverlay)
        otherDecal.Face = Enum.NormalId.Bottom
        otherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        otherDecal.ZIndex = 2

        local exitBulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        exitBulletHole.Parent = hit

        exitBulletHole.CFrame =
            CFrame.new(data.CurrentPosition - raycast.Normal * 0.062, data.CurrentPosition - raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        local exitBulHoleWeld = Instance.new("WeldConstraint", exitBulletHole)
        exitBulHoleWeld.Part0 = hit
        exitBulHoleWeld.Part1 = exitBulletHole

        local outOverlay, instance = _overlay.new("Medium")

        instance.CFrame = CFrame.new(data.CurrentPosition + data.Direction * 0.2, data.CurrentPosition + data.Direction * 5)
            * CFrame.Angles(math.rad(-90), 0, 0)
        instance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
        instance.Transparency = 1

        task.spawn(function()
            local realisticParent = outOverlay:Update(0.001, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", instance)
            weld.Part0 = instance
            weld.Part1 = realisticParent
            instance.Parent = realisticParent
        end)

        local anotherDecal = Instance.new("Decal", instance)
        anotherDecal.Face = Enum.NormalId.Top
        anotherDecal.Texture = _blood.BloodSplatters[math.random(1, #_blood.BloodSplatters)]
        anotherDecal.ZIndex = 2

        local anototherDecal = Instance.new("Decal", instance)
        anototherDecal.Face = Enum.NormalId.Bottom
        anototherDecal.Texture = sprayedBloodIds[math.random(1, #sprayedBloodIds)]
        anototherDecal.ZIndex = 2

        hit.Transparency = 1
        hit.CanCollide = false
        hit.CanQuery = false
        hit.CanTouch = false

        local entryBloodVfx = rs.Effects.Injuries.BloodEffect:Clone()
        entryBloodVfx.Position = raycast.Position
        entryBloodVfx.Parent = hit

        local bloodEffectWeld = Instance.new("WeldConstraint")
        bloodEffectWeld.Part0 = hit
        bloodEffectWeld.Part1 = entryBloodVfx
        bloodEffectWeld.Parent = entryBloodVfx

        for _, v in ipairs(entryBloodVfx:GetDescendants()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.25, function() v.Enabled = false end) end
        end
        task.delay(2, function() entryBloodVfx:Destroy() end)

        local bloodSpray = rs.Effects.Injuries.BloodSpray:Clone()
        bloodSpray.CFrame = CFrame.new(data.CurrentPosition, data.CurrentPosition + data.Direction)
        bloodSpray.Parent = hit

        local bloodSprayWeld = Instance.new("WeldConstraint")
        bloodSprayWeld.Part0 = hit
        bloodSprayWeld.Part1 = bloodSpray
        bloodSprayWeld.Parent = bloodSpray

        local params = RaycastParams.new()
        params.RespectCanCollide = true
        params.CollisionGroup = "Default"
        params.FilterDescendantsInstances = {workspace.GorDebris}
        params.FilterType = Enum.RaycastFilterType.Exclude

        local bloodSprayCheck = workspace:Raycast(data.CurrentPosition, data.Direction, params)
        if bloodSprayCheck and (data.CurrentPosition - bloodSprayCheck.Position).Magnitude <= 40 then
            local sprayOverlay, sprayInstance = _overlay.new("Medium")

            local pos = bloodSprayCheck.Position
            local norm = bloodSprayCheck.Normal

            sprayInstance.CFrame = CFrame.new(pos + norm * 0.2, pos + norm * 5)
                * CFrame.Angles(math.rad(-90), 0, 0)
            sprayInstance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
            sprayInstance.Transparency = 1

            task.spawn(function()
                local realisticParent = sprayOverlay:Update(0.001, 2, overlayParams)
                local weld = Instance.new("WeldConstraint", sprayInstance)
                weld.Part0 = sprayInstance
                weld.Part1 = realisticParent
                sprayInstance.Parent = realisticParent
            end)
        end

        for _, v in ipairs(bloodSpray:GetChildren()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.4, function() v.Enabled = false end) end
        end
        task.delay(2, function() bloodSpray:Destroy() end)

        local headburstEffect = rs.Effects.Injuries.Debris["Splatter".. math.random(1, 6)]:Clone()
        headburstEffect.Size = Vector3.new(0.02, 0.02, 0.02)
        headburstEffect.Position = data.CurrentPosition

        local burstWeld = Instance.new("WeldConstraint")
        burstWeld.Part0 = hit
        burstWeld.Part1 = headburstEffect
        burstWeld.Parent = headburstEffect

        ts:Create(headburstEffect, TweenInfo.new(0.36, Enum.EasingStyle.Exponential), {
            Size = Vector3.new(0.89, 0.89, 0.89), Color = Color3.fromRGB(120, 40, 40), Transparency = 1 }):Play()
        task.delay(0.36, function() headburstEffect:Destroy() end)

        local actualBurstEffect = rs.Effects.Injuries.BloodExplosion:Clone()
        actualBurstEffect.Position = raycast.Position
        actualBurstEffect.Parent = hit

        local actualBurstWeld = Instance.new("WeldConstraint")
        actualBurstWeld.Part0 = hit
        actualBurstWeld.Part1 = actualBurstEffect
        actualBurstWeld.Parent = actualBurstEffect

        for _, v in ipairs(actualBurstEffect:GetDescendants()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.25, function() v.Enabled = false end) end
        end
        task.delay(2, function() actualBurstEffect:Destroy() end)

        for _ = 1, math.random(2, 4) do
            local chunk = rs.Effects.Injuries.Debris["Chunk".. math.random(1, 5)]:Clone()
            chunk.Position = raycast.Position
            chunk.Parent = gorDebris
            ds:AddItem(chunk, 60)

            local r, g, b = 86 + math.random(-10, 10), 36 + math.random(-10, 10), 36 + math.random(-10, 10)
            chunk.Color = Color3.fromRGB(r, g, b)
        end

        local headPiece = rs.Effects.Injuries.Debris["HeadPiece".. math.random(1, 4)]:Clone()
        headPiece.Position = raycast.Position
        headPiece.Parent = gorDebris
        headPiece.Color = color

        ds:AddItem(headPiece, 60)

        _blood.throwBlood(math.random(11, 19), data.CurrentPosition + data.Direction * 0.5, data.CurrentPosition + data.Direction, 8, 12)

        local dir = data.Direction.Unit
        local localPos = hit.CFrame:PointToObjectSpace(data.CurrentPosition)
        local localDir = hit.CFrame:VectorToObjectSpace(dir)

        local function getWorld()
            local cf = hit.CFrame
            local pos = cf:PointToWorldSpace(localPos)
            local d = cf:VectorToWorldSpace(localDir)
            return pos, d
        end

        task.spawn(function()
            for _ = 1, math.random(17, 29) do
                if not hit or not hit.Parent then break end

                local pos, d = getWorld()
                _blood.throwBlood(math.random(2, 4), pos + d * 0.5, pos + d, 3, 7)

                task.wait(math.random(50, 350) / 1000)
            end
        end)

        injury.InjuryVFX = {headGor}
    end,
    ["DecapitationMedium"] = function(raycast, injury, data)
        local hit = raycast.Instance

        local color = hit.Parent["Body Colors"].HeadColor3
        local headGor = rs.Effects.Injuries.GoreModels["HeadDecapitation"]:Clone()
        if headGor:FindFirstChild("Skin") then headGor.Skin.Color = color end

        for _, v in pairs(hit.Parent:GetChildren()) do
            if v:IsA("Accessory") then
                if table.find(DecapitatedAccessories, v.AccessoryType) then
                    local c0, c1 = v.Handle.AccessoryWeld.C0, v.Handle.AccessoryWeld.C1
                    v.Handle.AccessoryWeld:Destroy()
                    v.Parent = headGor

                    local weld = Instance.new("Weld", v.Handle)
                    weld.Part0 = v.Handle
                    weld.Part1 = headGor.PrimaryPart
                    weld.C0 = c0
                    weld.C1 = c1
                elseif table.find(HeadAccessories, v.AccessoryType) then
                    v.Parent = gorDebris
                    v.Handle.CanCollide = true
                    v.Handle.Massless = false
                    v.Handle:ApplyImpulse(data.Direction * math.random(6, 17) * v.Handle.Mass)

                    ds:AddItem(v, 60)
                elseif v.AccessoryType == Enum.AccessoryType.Neck then v:Destroy() end
            end
        end

        headGor.PrimaryPart:ApplyImpulse(data.Direction * headGor.PrimaryPart.AssemblyMass * math.random(10, 25) + Vector3.new(0, math.random(10, 40), 0))

        hit.face:Destroy()

        headGor:PivotTo(hit.CFrame)
        headGor.Parent = gorDebris
        ds:AddItem(headGor, 60)

        _audio.playOnce(rs.Sounds.Injuries, "FleshExplosion", headGor.PrimaryPart, 0.55)
        _audio.playOnce(rs.Sounds.Injuries, "BloodSpray", headGor.PrimaryPart, 0.45)

        _audio.playOnce(rs.Sounds.Injuries.GoreInteractions, "HeadshotMedium", hit, 0.66)

        _audio.playOnce(rs.Sounds.Injuries, "ExtremeBloodloss", hit, 0.6)
        _audio.playOnce(rs.Sounds.Injuries, "Sadly", hit, 0.6)

        hit.Transparency = 1
        hit.CanCollide = false
        hit.CanQuery = false
        hit.CanTouch = false

        local chopOff = rs.Effects.Injuries.GoreModels.HeadChopOff:Clone()
        chopOff.CFrame = hit.Parent.Torso.CFrame
        chopOff.Parent = hit.Parent.Torso

        local chopWeld = Instance.new("WeldConstraint")
        chopWeld.Part0 = hit.Parent.Torso
        chopWeld.Part1 = chopOff
        chopWeld.Parent = chopOff

        local overlay, cutOverlay = _overlay.new("Low")

        local torsoPosition = hit.Parent.Torso.Position + Vector3.new(0, 0.15, 0)
        cutOverlay.CFrame = CFrame.lookAt(torsoPosition + raycast.Normal * 1.2, torsoPosition)
            * CFrame.Angles(math.rad(-90), 0, 0)
        cutOverlay.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
        cutOverlay.Transparency = 1

        task.spawn(function()
            local realisticParent = overlay:Update(0.001, 2, overlayParams)
            local weld = Instance.new("WeldConstraint", cutOverlay)
            weld.Part0 = cutOverlay
            weld.Part1 = realisticParent
            cutOverlay.Parent = realisticParent
        end)

        local bigBloodStream = rs.Effects.Injuries.BIGBloodStream:Clone()
        bigBloodStream.CFrame = CFrame.new(torsoPosition + Vector3.new(0, 0.4, 0))
        bigBloodStream.Parent = hit.Parent.Torso

        local streamWeld = Instance.new("WeldConstraint")
        streamWeld.Part0 = hit.Parent.Torso
        streamWeld.Part1 = bigBloodStream
        streamWeld.Parent = bigBloodStream

        local params = RaycastParams.new()
        params.RespectCanCollide = true
        params.CollisionGroup = "Default"
        params.FilterDescendantsInstances = {workspace.GorDebris}
        params.FilterType = Enum.RaycastFilterType.Exclude

        local bloodSprayCheck = workspace:Raycast(data.CurrentPosition, data.Direction, params)
        if bloodSprayCheck and (data.CurrentPosition - bloodSprayCheck.Position).Magnitude <= 40 then
            local sprayOverlay, sprayInstance = _overlay.new("Medium")

            local pos = bloodSprayCheck.Position
            local norm = bloodSprayCheck.Normal

            sprayInstance.CFrame = CFrame.new(pos + norm * 0.2, pos + norm * 5)
                * CFrame.Angles(math.rad(-90), 0, 0)
            sprayInstance.Size = Vector3.new(math.random(400, 800) / 1000, 0.001, math.random(400, 800) / 1000)
            sprayInstance.Transparency = 1

            task.spawn(function()
                local realisticParent = sprayOverlay:Update(0.001, 2, overlayParams)
                local weld = Instance.new("WeldConstraint", sprayInstance)
                weld.Part0 = sprayInstance
                weld.Part1 = realisticParent
                sprayInstance.Parent = realisticParent
            end)
        end

        for _, v in ipairs(bigBloodStream:GetDescendants()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.25, function() v.Enabled = false end) end
        end
        task.delay(2, function() bigBloodStream:Destroy() end)

        local headburstEffect = rs.Effects.Injuries.Debris["Splatter".. math.random(1, 6)]:Clone()
        headburstEffect.Size = Vector3.new(0.02, 0.02, 0.02)
        headburstEffect.Position = data.CurrentPosition

        local burstWeld = Instance.new("WeldConstraint")
        burstWeld.Part0 = hit
        burstWeld.Part1 = headburstEffect
        burstWeld.Parent = headburstEffect

        ts:Create(headburstEffect, TweenInfo.new(0.5, Enum.EasingStyle.Exponential), {
            Size = Vector3.new(0.89, 0.89, 0.89), Color = Color3.fromRGB(120, 40, 40), Transparency = 1 }):Play()
        task.delay(0.5, function() headburstEffect:Destroy() end)

        local actualBurstEffect = rs.Effects.Injuries.BloodExplosion:Clone()
        actualBurstEffect.Position = raycast.Position
        actualBurstEffect.Parent = hit

        local actualBurstWeld = Instance.new("WeldConstraint")
        actualBurstWeld.Part0 = hit
        actualBurstWeld.Part1 = actualBurstEffect
        actualBurstWeld.Parent = actualBurstEffect

        for _, v in ipairs(actualBurstEffect:GetDescendants()) do
            if v:IsA("ParticleEmitter") then v.Enabled = true task.delay(0.25, function() v.Enabled = false end) end
        end
        task.delay(2, function() actualBurstEffect:Destroy() end)

        for _ = 1, math.random(2, 4) do
            local chunk = rs.Effects.Injuries.Debris["Chunk".. math.random(1, 5)]:Clone()
            chunk.Position = raycast.Position
            chunk.Parent = gorDebris
            ds:AddItem(chunk, 60)

            local r, g, b = 86 + math.random(-10, 10), 36 + math.random(-10, 10), 36 + math.random(-10, 10)
            chunk.Color = Color3.fromRGB(r, g, b)
        end

        _blood.throwBlood(math.random(4, 12), bigBloodStream.Position, bigBloodStream.CFrame.LookVector * 2, 8, 14)

        local localPos = hit.CFrame:PointToObjectSpace(bigBloodStream.Position)
        local localDir = hit.CFrame:VectorToObjectSpace(bigBloodStream.CFrame.LookVector)

        local function getWorld()
            local cf = hit.CFrame
            local pos = cf:PointToWorldSpace(localPos)
            local d = cf:VectorToWorldSpace(localDir)
            return pos, d
        end

        task.spawn(function()
            for _ = 1, math.random(17, 29) do
                if not hit or not hit.Parent then break end

                local pos, d = getWorld()
                _blood.throwBlood(math.random(2, 4), pos + d * 0.15, pos + d, 4, 12)

                task.wait(math.random(50, 350) / 1000)
            end
        end)

        task.spawn(function()
            for _ = 1, math.random(17, 29) do
                if not headGor or not headGor.Parent then break end

                local pos, d = headGor.PrimaryPart.Position, headGor.PrimaryPart.CFrame.UpVector * -1
                _blood.throwBlood(math.random(2, 4), pos + d * 0.15, pos + d, 4, 12)

                task.wait(math.random(50, 350) / 1000)
            end
        end)

        injury.InjuryVFX = {headGor}
    end,
}

local rayParams = RaycastParams.new()
rayParams.CollisionGroup = "InjuryHitbox"

_binder.Subscribe("GunGoreHandler", function(raycast, injuryIndex, data, degree)
    local injury = _module.GetLimbData(raycast.Instance).Injuries[injuryIndex]

    local hit = raycast.Instance.Name
    local injuryCheckRaycast = workspace:Raycast(raycast.Position - data.Direction, data.Direction * 11, rayParams)
    if injuryCheckRaycast then hit = injuryCheckRaycast.Instance.Name end

    if hit == "Head" then
        GorInteractions["Headshot".. degree](raycast, injury, data)
    elseif hit == "Jaw" then
        GorInteractions["JawShotOff".. degree](raycast, injury, data)
    elseif hit == "Cervix" then
        if data.CurrentPosition.Y >= raycast.Instance.Position.Y + 0.15 then
            GorInteractions["JawShotOff".. degree](raycast, injury, data)
        else
            if math.random() <= 0.25 then
                GorInteractions["Decapitation".. degree](raycast, injury, data)
            else
                -- neck individual animations and actual gore instead of this
                GorInteractions["Headshot".. degree](raycast, injury, data)
            end
        end
    else
        GorInteractions["Normal".. degree](raycast, injury, data)
    end
    _module.AffectSpecialZone(injury, _module.GetSpecialZoneData(raycast.Instance, hit))
end, true)