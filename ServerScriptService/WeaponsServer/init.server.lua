local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")

local _geometry = game:GetService("GeometryService")
local ts = game:GetService("TweenService")

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)
local _injuries = require(sss.InjuryServer.InjuryModule)

local _anims = require(rs.VisualEffects.AnimatingModule)
local _sparkles = require(rs.VisualEffects.SparklesModule)

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)

local _animList = require(rs.Animations)

local _globalGunData = require(script.WeaponData)
local _simulation = require(script.GunSimulation)

local activeWeapons = Instance.new("Folder", workspace)
activeWeapons.Name = "ActiveWeapons"

local weaponEffects = Instance.new("Folder", workspace)
weaponEffects.Name = "WeaponEffects"

local function weld(gun: Model, character: Model)
    local c0 = ss.Rigs.WeaponsRig["Right Arm"][gun.Name].C0

    local motor = Instance.new("Motor6D", character["Right Arm"])
    motor.Part0 = character["Right Arm"]
    motor.Part1 = gun.PrimaryPart
    motor.Name = "WeaponWeld"
    motor.C0 = c0
end

local function ensureGunData(gun: Model, ammoType: string)
    local data = gun:FindFirstChild("GunData")
    if not data then
        data = script.GunData:Clone()
        data.Parent = gun

        local loadWith = ammoType or "AP"

        require(data).GunId = gun.Name
        for i = 1, _globalGunData[gun.Name].MagCap do
            require(data).MagContent[i] = loadWith
        end
    end

    return data
end

local lastActionTasks = {}

local function equipGun(gun: Model, player: Player, character: Model)
    -- TODO: animation

    for _, v in ipairs(gun:GetChildren()) do
        if not v:IsA("BasePart") then continue end
        v.CanCollide = false
        v.CanTouch = false
        v.Massless = true
    end

    weld(gun, character)
    ensureGunData(gun)

    require(player.PlayerData).CurrentItem = gun

    _checker.AddBlock(player, gun.Name.. "Equipped", 3, "Weapon", false)
    _checker.AddBlock(player, "ShoulderAimIntent", 0, "Intents", false)

    task.delay(2, function() _binder.tellSomething("WeaponEquipped", player, gun.Name) end)

    gun.Parent = activeWeapons
end

_binder.answer("PickUpAttemptVelesPrecisionRifle", function(player, gun)
    return true
end, true)

_binder.Subscribe("ItemPickedUp", function(player, item)
    if item.Name == "VelesPrecisionRifle" then equipGun(item, player, player.Character) end
end, true)

local function playRandomSound(playOn, sound, animLength: number)
	local doIwantASound = math.random()
	if doIwantASound > 0 then
		local delay = math.random(0, animLength * 100) / 100
		task.delay(delay, function()
            local dir = rs.Sounds.Weapons
            if sound == "PlasticHandling" then dir = rs.Sounds.Inventory end
            _audio.playOnce(dir, sound, playOn, 0.36)
        end)
	end
end

local activeMeleeHitboxes = {}
local gunHoleSizes = {
    ["VelesPrecisionRifle"] = 0.12
}

local chamberingSpeeds = {
    ["VelesPrecisionRifle"] = 0.8
}

local gunbashPrepTimes = {
    ["VelesPrecisionRifle"] = 0.4
}

local function duplicateAnimToGun(gun: Model, anim, player)
    local newAnim = _anims.new(anim.animationId, gun.AnimationController, {
        speed = anim.speed,
        doNotTriggerSounds = true
    })
    anim.animTrack.Stopped:Once(function()
        newAnim:Stop()
        _binder.tellSomething("GunAnimation", player, false)
    end)
    newAnim:Play()
    _binder.tellSomething("GunAnimation", player, true)
end

local activeDebris = {}
local firingAnimations = {
    ["VelesPrecisionRifle"] = function(player: Player, gun: Model)
        gun.BulletExit.Smoke:Emit(250)
        gun.BoltSmokeExit.LeftoverSmoke.Enabled = true
        gun.ElevatorSmokeExit.LeftoverSmoke.Enabled = true

        local alpha = #require(gun.GunData).MagContent / 20
        local innerVolume = 0.7 * (1 - alpha) + alpha * 0.4
        local outerVolume = 0.8 * (1 - alpha) + alpha * 0.6

        _audio.playOnce(rs.Sounds.Weapons.Veles, "VelesFireInner", gun.BulletExit, innerVolume)
        _audio.playOnce(rs.Sounds.Weapons.Veles, "VelesFireOuter", gun.BulletExit, outerVolume)

        task.delay(0.1, function()
            _audio.playOnce(rs.Sounds.Weapons.Veles, "VelesFireBang", gun.BulletExit, 0.6)
        end)

        task.delay(0.5, function()
            gun.BulletExit.LeftoverSmoke.Enabled = true
            task.wait(1.5)
            gun.BulletExit.LeftoverSmoke.Enabled = false
        end)

        _binder.tellSomething("WeaponFiring", player)

        if require(gun.GunData).AnimationData["CanalStuffed"] then
            local casing = rs.ItemInfo.Veles.Meshes.Casing:Clone()
            casing.Position = Vector3.new(0, 0, 0)
            casing.Parent = weaponEffects
            casing:SetNetworkOwner(player)

            _binder.tellSomethingPredicted("CasingAnimation", player, 0.06, casing, "Right", gun.Casing.Bullet.Casing)

            task.delay(0.06, function()
                task.delay(0.35, function() table.insert(activeDebris, casing) end)

                casing.CanCollide = true
                casing.Massless = false

                casing.Touched:Once(function()
                    _audio.playOnce(rs.Sounds.Weapons, "ShellCasing", casing, 0.3)
                end)
            end)
        else
            require(gun.GunData).AnimationData["CanalStuffed"] = true
        end

        task.delay(0.8, function()
            gun.BoltSmokeExit.LeftoverSmoke.Enabled = false
            gun.ElevatorSmokeExit.LeftoverSmoke.Enabled = false
        end)
    end
}

local discardAnimations = {
    ["VelesPrecisionRifle"] = function(player: Player, gun: Model)
        local hitboxCFrame = player.Character[player.Name.. "CharacterBox"].CFrame
        _binder.tellSomethingPredicted("DiscardWeapon", player, 0.5, gun, hitboxCFrame.LookVector * -25 + hitboxCFrame.UpVector * 6)

        task.delay(0.5, function()
            gun.Parent = workspace.DroppedItems
            player.Character["Right Arm"].WeaponWeld:Destroy()

            for _, v in ipairs(gun:GetChildren()) do
                if not v:IsA("BasePart") then continue end
                v.CanCollide = true
                v.CanTouch = true
                v.Massless = false
            end
        end)
    end,
}

local function UpdatePhysicalComposition(gun: Model)
    local gunGlobalData = _globalGunData[gun.Name]
    local currentGunData = require(gun.GunData)

    local wastedBullets = gunGlobalData.MagCap - #currentGunData.MagContent

    for i = 1, wastedBullets do
        local cartridge = gun.Mag[i]
        cartridge.Bullet.Casing.Transparency = 1
        cartridge.Bullet.Tip.Transparency = 1
    end
end

local FRAGMENT_OPTIONS = {
    CollisionFidelity = Enum.CollisionFidelity.Box,
    RenderFidelity = Enum.RenderFidelity.Performance,
    FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
    SplitApart = true,
}

local headAccessories = {
    Enum.AccessoryType.Eyebrow,
    Enum.AccessoryType.Eyelash,
    Enum.AccessoryType.Hair,
    Enum.AccessoryType.Neck,
    Enum.AccessoryType.Face,
    Enum.AccessoryType.Hat
}

local bloodSplatters = {
    "rbxassetid://195871208",
    "rbxassetid://195871375",
    "rbxassetid://6533522632",
    "rbxassetid://6533523200",
    "rbxassetid://6533522408"
}

local sprayedBloodIds = {
    "rbxassetid://6533576407",
    "rbxassetid://508050994",
    "rbxassetid://508050980",
    "rbxassetid://195871375"
}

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

local bloodSplatterParam = RaycastParams.new()
bloodSplatterParam.CollisionGroup = "Default"
bloodSplatterParam.RespectCanCollide = true
bloodSplatterParam.FilterType = Enum.RaycastFilterType.Exclude

local function humanoidFunction(raycast, data)
    local hit = raycast.Instance
    local gunName = data.gunName

    local bloodSpray = rs.Effects.Injuries.BloodEffect:Clone()
    bloodSpray.Parent = hit
    bloodSpray.CFrame = CFrame.new(raycast.Position, raycast.Position + data.Direction * -1)

    local sprayWeld = Instance.new("WeldConstraint", bloodSpray)
    sprayWeld.Part0 = bloodSpray
    sprayWeld.Part1 = hit

    task.spawn(function()
        for _, v in ipairs(bloodSpray:GetDescendants()) do
            if not v:IsA("ParticleEmitter") then continue end
            v.Enabled = true
            task.delay(0.4, function()
                v.Enabled = false
            end)
        end
        task.wait(2)
        bloodSpray:Destroy()
    end)

    _audio.playOnce(rs.Sounds.Weapons.BulletImpacts, "HumanoidImpact", hit, 0.35)

    local gunDamageProfile = _globalGunData[gunName].DamagePerAmmoType[data.chamberContent]
    if hit.Name == "Head" then
        local injury = _injuries.afflictInjury(
                _injuries.GetLimbData(hit),
                _injuries.InjuryTypes["Piercing"], _injuries.BleedingTypes["Normal"],
                gunDamageProfile["Piercing"] * 5)

        if injury and injury.Limb.Parent then
            hit:ApplyImpulse(data.Direction * data.Velocity)
        end

        local color = hit.Parent["Body Colors"].HeadColor3
        local headGor = rs.Effects.Injuries.GoreModels:FindFirstChild("HeadGor".. math.random(1, 3)):Clone()
        headGor.Color = color
        if headGor:FindFirstChild("Skin") then headGor.Skin.Color = color end

        local splashySound = rs.Sounds.Injuries.Sadly:Clone()
        splashySound.Parent = headGor
        splashySound:Play()

        task.spawn(function()
            local timer = 0
            repeat
                local direction = Vector3.new(math.random(-2, 2), -10, math.random(-2, 2))

                bloodSplatterParam.FilterDescendantsInstances = {hit.Parent, weaponEffects}
                local bloodcast = workspace:Raycast(hit.Position, direction, bloodSplatterParam)
                if bloodcast then
                    local cf = CFrame.new(bloodcast.Position, bloodcast.Position + bloodcast.Normal)

                    local bloodPart = Instance.new("Part", bloodcast.Instance)
                    bloodPart.Size = Vector3.new(math.random(15, 40) / 10, math.random(15, 40) / 10, 0.1)
                    bloodPart.Transparency = 1
                    bloodPart.Name = "BloodSplatter"
                    bloodPart.CFrame = cf
                    bloodPart.CanCollide = false
                    bloodPart.CanQuery = false
                    bloodPart.CanTouch = false
                    bloodPart.AudioCanCollide = false

                    local bloodWeld = Instance.new("WeldConstraint", bloodPart)
                    bloodWeld.Part0 = bloodPart
                    bloodWeld.Part1 = bloodcast.Instance

                    local actualBloodWeld = Instance.new("Decal", bloodPart)
                    actualBloodWeld.ColorMapContent = Content.fromUri(bloodSplatters[math.random(1, #bloodSplatters)])
                    actualBloodWeld.Face = Enum.NormalId.Front
                    actualBloodWeld.ZIndex = 21
                end

                local timeToWait = math.random(200, 500) / 1000
                timer += timeToWait
                task.wait(timeToWait)
            until timer > 12
            ts:Create(splashySound, TweenInfo.new(2), { Volume = 0 }):Play()
            task.wait(2)
            splashySound:Destroy()
        end)

        hit.face:Destroy()

        headGor.CFrame = hit.CFrame
        headGor.Parent = hit

        local weldCon = Instance.new("WeldConstraint", headGor)
        weldCon.Part0 = headGor
        weldCon.Part1 = hit

        local blood = rs.Effects.Injuries.BIGBloodStream:Clone()
        blood.Parent = headGor
        blood.CFrame = headGor.CFrame

        local weldConBlood = Instance.new("WeldConstraint", blood)
        weldConBlood.Part0 = blood
        weldConBlood.Part1 = headGor

        for _, v in ipairs(blood:GetDescendants()) do
            if not v:IsA("ParticleEmitter") then continue end
            v.Enabled = true
        end

        task.delay(12, function()
            for _, v in ipairs(blood:GetDescendants()) do
                if not v:IsA("ParticleEmitter") then continue end
                ts:Create(v, TweenInfo.new(2), { Rate = 0 }):Play()
                task.delay(2, function()
                    v.Enabled = false
                end)
            end
            task.wait(3)
            blood:Destroy()
        end)

        hit.Transparency = 1
        hit.CanCollide = false
        hit.CanQuery = false
        hit.CanTouch = false

        for _, v: Accessory in ipairs(hit.Parent:GetChildren()) do
            if not v:IsA("Accessory") then continue end
            if table.find(headAccessories, v.AccessoryType) then
                v:Destroy()
            end
        end

        injury.InjuryVFX = {headGor}
    else
        local injury = _injuries.afflictInjury(
                _injuries.GetLimbData(hit),
                _injuries.InjuryTypes["Piercing"], _injuries.BleedingTypes["Normal"],
                gunDamageProfile["Piercing"])

        if injury and injury.Limb.Parent then
            hit:ApplyImpulse(data.Direction * data.Velocity)
        end

        local localPos = hit.CFrame:PointToObjectSpace(raycast.Position)
        local localNormal = hit.CFrame:VectorToObjectSpace(-raycast.Normal)
        local halfSize = hit.Size / 2

        local clampedLocalPos = clampToSurface(localPos, halfSize, localNormal, 0.2)
        local worldPos = hit.CFrame:PointToWorldSpace(clampedLocalPos)

        local baseCFrame = CFrame.lookAt(worldPos, worldPos + raycast.Normal)
        local markCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)
        if hit.Name == "Torso" then markCFrame = markCFrame + markCFrame.LookVector * -0.05 end

        task.spawn(function()
            local bloodParticles = rs.Effects.Injuries.BloodStream:Clone()
            bloodParticles.Parent = hit
            bloodParticles.CFrame = CFrame.lookAt(worldPos + Vector3.new(0, -0.2), worldPos + raycast.Normal)

            local bloodPartWeld = Instance.new("WeldConstraint", bloodParticles)
            bloodPartWeld.Part0 = bloodParticles
            bloodPartWeld.Part1 = hit

            for _, v in ipairs(bloodParticles:GetDescendants()) do
                if not v:IsA("ParticleEmitter") then continue end
                v.Enabled = true
            end

            local timer = 0
            repeat
                local direction = Vector3.new(math.random(-2, 2), -10, math.random(-2, 2))

                bloodSplatterParam.FilterDescendantsInstances = {hit.Parent, weaponEffects}
                local bloodcast = workspace:Raycast(hit.Position, direction, bloodSplatterParam)
                if bloodcast then
                    local cf = CFrame.new(bloodcast.Position, bloodcast.Position + bloodcast.Normal)

                    local bloodPart = Instance.new("Part", bloodcast.Instance)
                    bloodPart.Size = Vector3.new(math.random(7, 20) / 10, math.random(7, 20) / 10, 0.1)
                    bloodPart.Transparency = 1
                    bloodPart.Name = "BloodSplatter"
                    bloodPart.CFrame = cf
                    bloodPart.CanCollide = false
                    bloodPart.CanQuery = false
                    bloodPart.CanTouch = false
                    bloodPart.AudioCanCollide = false

                    local bloodWeld = Instance.new("WeldConstraint", bloodPart)
                    bloodWeld.Part0 = bloodPart
                    bloodWeld.Part1 = bloodcast.Instance

                    local actualBloodWeld = Instance.new("Decal", bloodPart)
                    actualBloodWeld.ColorMapContent = Content.fromUri(bloodSplatters[math.random(1, #bloodSplatters)])
                    actualBloodWeld.Face = Enum.NormalId.Front
                    actualBloodWeld.ZIndex = 21
                end

                local timeToWait = math.random(200, 500) / 1000
                timer += timeToWait
                task.wait(timeToWait)
            until timer > 8
            for _, v in ipairs(bloodParticles:GetDescendants()) do
                if not v:IsA("ParticleEmitter") then continue end
                ts:Create(v, TweenInfo.new(0.8), { Rate = 0 }):Play()
            end
            task.wait(1.6)
            bloodParticles:Destroy()
        end)

        local cutMark = Instance.new("Part", hit)
        cutMark.Size = Vector3.new(0.5, 0.5, 0.1)
        cutMark.Transparency = 1
        cutMark.Name = "CutMark"
        cutMark.CFrame = markCFrame
        cutMark.CanCollide = false
        cutMark.CanQuery = false
        cutMark.CanTouch = false
        cutMark.AudioCanCollide = false

        local cutWeld = Instance.new("WeldConstraint", cutMark)
        cutWeld.Part0 = cutMark
        cutWeld.Part1 = hit

        local actualCutMark = Instance.new("Decal", cutMark)
        actualCutMark.ColorMapContent = Content.fromUri(sprayedBloodIds[math.random(1, #sprayedBloodIds)])
        actualCutMark.Face = Enum.NormalId.Front
        actualCutMark.ZIndex = 2

        local bulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        bulletHole.Parent = hit
        bulletHole.CFrame =
            CFrame.new(worldPos + raycast.Normal * -0.1, worldPos + raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        hit.Transparency = 0.001

        local bulHoleWeld = Instance.new("WeldConstraint", bulletHole)
        bulHoleWeld.Part0 = hit
        bulHoleWeld.Part1 = bulletHole

        local exitBulletHole = rs.Effects.Injuries.BulletHoles.SmollGunHoles["Hole".. math.random(1, 4)]:Clone()
        exitBulletHole.Parent = hit

        local exitClamped = clampToSurface(
            hit.CFrame:PointToObjectSpace(data.CurrentPosition),
            halfSize, -hit.CFrame:VectorToObjectSpace(raycast.Normal), 0.2)
        exitClamped = hit.CFrame:PointToWorldSpace(exitClamped)
        exitBulletHole.CFrame =
            CFrame.new(exitClamped + raycast.Normal * 0.11, exitClamped - raycast.Normal)
            * CFrame.Angles(0, math.rad(-90), 0)

        hit.Transparency = 0.001

        local exitBulHoleWeld = Instance.new("WeldConstraint", exitBulletHole)
        exitBulHoleWeld.Part0 = hit
        exitBulHoleWeld.Part1 = exitBulletHole

        injury.InjuryVFX = {bulletHole, exitBulletHole, cutMark}
    end
end

local function stepCompletedCallback(data, raycast)
    if not raycast then return end
    local gunName = data.gunName

    local hit = raycast.Instance
    if hit.Parent:FindFirstChildOfClass("Humanoid") then
        humanoidFunction(raycast, data)
    else
        local direction = raycast.Position - data.CurrentPosition
        local penetrated = direction.Magnitude

        local midpoint = data.CurrentPosition + direction / 2
        local subtractor = Instance.new("Part")
        subtractor.Transparency = 1
        subtractor.CanCollide = false
        subtractor.CanQuery = false
        subtractor.CanTouch = false
        subtractor.AudioCanCollide = false
        subtractor.Anchored = true
        subtractor.Parent = hit

        local size = gunHoleSizes[gunName]
        subtractor.Size = Vector3.new(size, penetrated + 0.06, size)

        subtractor.CFrame = CFrame.new(midpoint, raycast.Position)
            * CFrame.Angles(math.rad(90), math.random() * math.pi * 2, 0)

        local success, newParts = pcall(function()
            return _geometry:SubtractAsync(hit, {subtractor})
        end)
        subtractor:Destroy()

        task.spawn(function()
            local audio = "ImpactConcrete"
            if raycast.Material == Enum.Material.Metal then audio = "ImpactMetal" end

            local vfx = rs.Effects.ConcreteDustParticles:Clone()
            vfx.Parent = weaponEffects
            vfx.CFrame = CFrame.new(data.CurrentPosition, data.CurrentPosition + data.Direction)
            vfx.ParticleEmitter:Emit(30)
            vfx.ParticleEmitter.Color = ColorSequence.new(hit.Color)
            vfx.Anchored = true

            if audio == "ImpactMetal" then
                _sparkles.new(
					{ Position = vfx.Position, CFrame = vfx.CFrame },
					{ Xmin = 12, Xmax = 35, Ymin = 12, Ymax = 35, Zmin = 12, Zmax = 27 }, {
						client = data.Responsible,
						emitter = vfx,
						collideable = true,
						rate = math.random(1, 3),
						color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
						trailLT = 0.12,
						lifetime = 2,
						lightEmission = 1,
						actualLight = true
					}):EmitPredicted(0, "Shoot", { Position = vfx.Position, CFrame = vfx.CFrame })
            end

            _audio.playOnce(rs.Sounds.Weapons.BulletImpacts, audio, vfx, 1 * (data.Velocity / _globalGunData[data.gunName].StudsPerSecond))
            task.delay(4, function() vfx:Destroy() end)
        end)

        if success and newParts then
            for _, newPart in ipairs(newParts) do
                newPart.Parent = hit.Parent
            end

            local partToShatter = newParts[1]
            local sizeSum = partToShatter.Size.X + partToShatter.Size.Y + partToShatter.Size.Z
            if sizeSum > 12 then
                local points = _geometry:GenerateFragmentSites(partToShatter, {
                    Origin = data.CurrentPosition,
                    Radius = size,
                    SiteSpacing = size,
                })

                local fragmentSuccess, fragments = pcall(function()
                    return _geometry:FragmentAsync(partToShatter, points, FRAGMENT_OPTIONS)
                end)

                if fragmentSuccess and fragments then
                    for _, item in ipairs(fragments) do
                        local fragmentSizeSum = item.Instance.Size.X + item.Instance.Size.Y + item.Instance.Size.Z
                        if fragmentSizeSum > 12 then
                            local remeshSuccess, remeshed = pcall(function()
                                return _geometry:UnionAsync(item.Instance, {item.Instance}, {
                                    CollisionFidelity = Enum.CollisionFidelity.Hull,
                                    RenderFidelity = Enum.RenderFidelity.Automatic,
                                    FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
                                    SplitApart = false
                                })
                            end)

                            local instance = item.Instance
                            if remeshSuccess then
                                instance = remeshed[1]
                                item.Instance:Destroy()
                            end

                            instance.Parent = hit.Parent
                            instance.DoubleSided = true
                            instance.EnableFluidForces = false

                            task.spawn(function()
                                for _, v in ipairs(hit:GetChildren()) do
                                    if v:IsA("BasePart") then
                                        v.Parent = partToShatter
                                        continue
                                    elseif v:IsA("WeldConstraint") then
                                        v.Parent = partToShatter
                                        if v.Part0 == hit then v.Part0 = partToShatter end
                                        if v.Part1 == hit then v.Part1 = partToShatter end
                                    end
                                end
                                partToShatter:Destroy()
                            end)
                        else
                            local instance = item.Instance
                            instance.Parent = weaponEffects
                            instance.Anchored = false

                            instance:SetNetworkOwner(data.Responsible)

                            instance.Color = hit.Color
                            instance.EnableFluidForces = false

                            instance.CanTouch = false
                            instance.CanQuery = false
                            instance.AudioCanCollide = false

                            table.insert(activeDebris, instance)
                        end
                    end
                end
            end
            hit:Destroy()
        end
    end
end

local function simulationEndedCallback(data, reason, raycast)
    local gunName = data.gunName
    if reason == "NonPenetration" then
        local hit = raycast.Instance
        if hit.Parent:FindFirstChildOfClass("Humanoid") then
            humanoidFunction(raycast, data)
        else
            local direction = raycast.Position - data.CurrentPosition
            local penetrated = direction.Magnitude

            local midpoint = data.CurrentPosition + direction / 2
            local subtractor = Instance.new("Part")
            subtractor.Transparency = 1
            subtractor.CanCollide = false
            subtractor.CanQuery = false
            subtractor.CanTouch = false
            subtractor.AudioCanCollide = false
            subtractor.Anchored = true
            subtractor.Parent = hit

            local size = gunHoleSizes[gunName]
            subtractor.Size = Vector3.new(size, penetrated + 0.06, size)

            subtractor.CFrame = CFrame.new(midpoint, raycast.Position)
                * CFrame.Angles(math.rad(90), math.random() * math.pi * 2, 0)

            local success, newParts = pcall(function()
                return _geometry:SubtractAsync(hit, {subtractor})
            end)
            subtractor:Destroy()

            task.spawn(function()
                local audio = "ImpactConcrete"
                if raycast.Material == Enum.Material.Metal then audio = "ImpactMetal" end

                local vfx = rs.Effects.ConcreteDustParticles:Clone()
                vfx.Parent = weaponEffects
                vfx.CFrame = CFrame.new(data.CurrentPosition, data.Direction)

                local color: Color3 = hit.Color
                vfx.ParticleEmitter.Color =
                    ColorSequence.new(Color3.fromRGB(math.min(0, color.R - 20), math.min(0, color.G - 20), math.min(0, color.B - 20)),
                    Color3.fromRGB(math.min(0, color.R - 40), math.min(0, color.G - 40), math.min(0, color.B - 40)))
                vfx.Anchored = true
                vfx.ParticleEmitter:Emit(30)

                if audio == "ImpactMetal" then
                    _sparkles.new(
                        { Position = vfx.Position, CFrame = vfx.CFrame },
                        { Xmin = 12, Xmax = 35, Ymin = 12, Ymax = 35, Zmin = 12, Zmax = 27 }, {
                            client = data.Responsible,
                            emitter = vfx,
                            collideable = true,
                            rate = math.random(1, 3),
                            color = ColorSequence.new(Color3.fromRGB(210, 82, 18), Color3.fromRGB(209, 68, 12)),
                            trailLT = 0.12,
                            lifetime = 2,
                            lightEmission = 1,
                            actualLight = true
                        }):EmitPredicted(0, "Shoot", { Position = vfx.Position, CFrame = vfx.CFrame })
                end

                _audio.playOnce(rs.Sounds.Weapons.BulletImpacts, audio, vfx, 1.2 * (data.Velocity / _globalGunData[data.gunName].StudsPerSecond))
                task.delay(4, function() vfx:Destroy() end)
            end)

            if success and newParts then
                for _, newPart in ipairs(newParts) do
                    newPart.Parent = hit.Parent
                end

                local partToShatter = newParts[1]
                local initialSizeSum = partToShatter.Size.X + partToShatter.Size.Y + partToShatter.Size.Z

                if initialSizeSum <= 12 then hit:Destroy() return end

                local points = _geometry:GenerateFragmentSites(partToShatter, {Origin = raycast.Position, Radius = size, SiteSpacing = size})
                local fragmentSuccess, fragments = pcall(function()
                    return _geometry:FragmentAsync(partToShatter, points, FRAGMENT_OPTIONS)
                end)

                if fragmentSuccess and fragments then
                    for _, item in ipairs(fragments) do
                        local sizeSum = item.Instance.Size.X + item.Instance.Size.Y + item.Instance.Size.Z
                        if sizeSum > 12 then
                            local remeshSuccess, remeshed = pcall(function()
                                return _geometry:UnionAsync(item.Instance, {item.Instance}, {
                                    CollisionFidelity = Enum.CollisionFidelity.Hull,
                                    RenderFidelity = Enum.RenderFidelity.Automatic,
                                    FluidFidelity = Enum.FluidFidelity.UseCollisionGeometry,
                                    SplitApart = false
                                })
                            end)

                            local instance = item.Instance
                            if remeshSuccess then
                                instance = remeshed[1]
                                item.Instance:Destroy()
                            end

                            instance.Parent = hit.Parent
                            instance.DoubleSided = true
                            instance.EnableFluidForces = false

                            task.spawn(function()
                                for _, v in ipairs(hit:GetChildren()) do
                                    if v:IsA("BasePart") then
                                        v.Parent = partToShatter
                                        continue
                                    elseif v:IsA("WeldConstraint") then
                                        v.Parent = partToShatter
                                        if v.Part0 == hit then v.Part0 = partToShatter end
                                        if v.Part1 == hit then v.Part1 = partToShatter end
                                    end
                                end
                                partToShatter:Destroy()
                            end)
                        else
                            local instance = item.Instance
                            instance.Parent = weaponEffects
                            instance.Anchored = false

                            instance:SetNetworkOwner(data.Responsible)

                            instance.Color = hit.Color
                            instance.EnableFluidForces = false

                            instance.CanTouch = false
                            instance.CanQuery = false
                            instance.AudioCanCollide = false

                            table.insert(activeDebris, instance)
                        end
                    end
                end
                hit:Destroy()
            end
        end
    end
end

local bruiseImagery = {
	"rbxassetid://16104888941",
	"rbxassetid://16104889998",
	"rbxassetid://16104895123",
	"rbxassetid://16104896428"
}

local bruiseBloodSplatters = {
	"rbxassetid://16104899737",
	"rbxassetid://119272733960545",
	"rbxassetid://133526260794677"
}

rns.Heartbeat:Connect(function()
    for i, v in ipairs(activeDebris) do
        local velocity = v.AssemblyLinearVelocity.Magnitude
        if velocity <= 0.1 then
            v:SetNetworkOwner(nil)
            v.Anchored = true

            v.CastShadow = false

            v.CanCollide = false
            v.CanQuery = false
            v.CanTouch = false
            v.AudioCanCollide = false

            table.remove(activeDebris, i)
        end
    end

    for i, v in ipairs(activeMeleeHitboxes) do
        local meleeOverlapParams = OverlapParams.new()
        meleeOverlapParams.FilterType = Enum.RaycastFilterType.Exclude
        meleeOverlapParams.FilterDescendantsInstances = {v.Parent.Parent}
        meleeOverlapParams.MaxParts = 4
        meleeOverlapParams.RespectCanCollide = true

        local interacting = workspace:GetPartsInPart(v, meleeOverlapParams)
        if #interacting > 0 then
            _audio.playOnce(rs.Sounds.Injuries, "LightBlunt", interacting[1], 0.6)
            for _, vv in ipairs(interacting) do
                local touchingPart = vv
                if touchingPart.Parent:FindFirstChildOfClass("Humanoid") then
                    local gunName = v.Parent.Name
                    local damageProfile = _globalGunData[gunName].GunbashDamage

                    local hit = touchingPart

                    local meleeRaycastParams = RaycastParams.new()
                    meleeRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
                    meleeRaycastParams.FilterDescendantsInstances = {v.Parent.Parent}
                    meleeRaycastParams.RespectCanCollide = true

                    local raycast = workspace:Raycast(v.Position, hit.position - v.Position, meleeRaycastParams)
                    if not raycast then continue end

                    local localPos = hit.CFrame:PointToObjectSpace(raycast.Position)
                    local localNormal = hit.CFrame:VectorToObjectSpace(raycast.Normal)
                    local halfSize = hit.Size / 2

                    local clampedLocalPos = clampToSurface(localPos, halfSize, localNormal, 0.2)
                    local worldPos = hit.CFrame:PointToWorldSpace(clampedLocalPos)

                    local baseCFrame = CFrame.lookAt(worldPos, worldPos + raycast.Normal)
                    local markCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)
                    if hit.Name == "Torso" then markCFrame = markCFrame + markCFrame.LookVector * -0.05 end

                    task.spawn(function()
                        for ii, vvv in pairs(damageProfile) do
                            local injury = _injuries.afflictInjury(
                                _injuries.GetLimbData(pls:GetPlayerFromCharacter(hit.Parent), hit),
                                _injuries.InjuryTypes[ii], _injuries.BleedingTypes["Normal"], vvv)

                            local bruiseMark = Instance.new("Part", hit)
                            bruiseMark.Size = Vector3.new(0.4, 0.4, 0.1)
                            bruiseMark.Transparency = 1
                            bruiseMark.Name = "BruiseMark"
                            bruiseMark.CFrame = markCFrame
                            bruiseMark.CanCollide = false
                            bruiseMark.CanQuery = false
                            bruiseMark.CanTouch = false
                            bruiseMark.AudioCanCollide = false

                            local bruiseWeld = Instance.new("WeldConstraint", bruiseMark)
                            bruiseWeld.Part0 = bruiseMark
                            bruiseWeld.Part1 = hit

                            local actualBruiseMark = Instance.new("Decal", bruiseMark)
                            actualBruiseMark.ColorMapContent = Content.fromUri(bruiseImagery[math.random(1, #bruiseImagery)])
                            actualBruiseMark.Face = Enum.NormalId.Front
                            actualBruiseMark.ZIndex = 2
                            actualBruiseMark.Transparency = 0.1

                            local createdBleedVFX = {}
                            for _ = 1, math.random(1, 2) do
                                local splatterCFrame = baseCFrame * CFrame.Angles(0, 0, math.random() * math.pi * 2)

                                local bloodSplatter = Instance.new("Part", bruiseMark)
                                bloodSplatter.Size = Vector3.new(0.4, 0.4, 0.1)
                                bloodSplatter.Transparency = 1
                                bloodSplatter.Name = "BloodSplatter"
                                bloodSplatter.CFrame = splatterCFrame
                                bloodSplatter.CanCollide = false
                                bloodSplatter.CanQuery = false
                                bloodSplatter.CanTouch = false
                                bloodSplatter.AudioCanCollide = false
                                local splatterWeld = Instance.new("WeldConstraint", bloodSplatter)
                                splatterWeld.Part0 = bruiseMark
                                splatterWeld.Part1 = bloodSplatter

                                local actualBloodSplatter = Instance.new("Decal", bloodSplatter)
                                actualBloodSplatter.ColorMapContent = Content.fromUri(bruiseBloodSplatters[math.random(1, #bruiseBloodSplatters)])
                                actualBloodSplatter.Color3 =
                                    actualBloodSplatter.ColorMap == bruiseBloodSplatters[1] and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(167, 0, 0)
                                actualBloodSplatter.Face = Enum.NormalId.Front
                                actualBloodSplatter.ZIndex = 1
                                actualBloodSplatter.Transparency = math.random(10, 40) / 100

                                createdBleedVFX[#createdBleedVFX+1] = bloodSplatter
                            end

                            injury.InjuryVFX = {bruiseMark, createdBleedVFX}
                        end
                    end)
                end
            end

            activeMeleeHitboxes[i] = nil
        end
    end
end)

local idleGunAnimations = {}
local actions = {
    ["CHAMBER"] = function(player: Player, gun: Model, state)
        if _checker.IsBlockedExceptBatch(player, 3, {gun.Name.. "Equipped"}, false) then return end
        if require(gun.GunData).Fed then return end
        if #require(gun.GunData).MagContent == 0 then return end

        local gunName = gun.Name

        _checker.AddBlock(player, "Chambering".. gunName, 3, "Weapon")
        _walk.ChangeAdditionalSpeed(player, "GunAnimation", -10)

        _binder.tellSomething("InputHandled", player, "CHAMBER", "WEAPONS")

        local anim = _anims.new(_animList.GetAnimation(gunName.. "Chamber"), player.Character.Humanoid.Animator, {
            eventCallback = _anims.AnimationEvents.Stopped,
            responseCallback = function()
                _checker.RemoveBlock(player, "Chambering".. gunName)
                _walk.RemoveAdditionalSpeed(player, "GunAnimation")

                require(gun.GunData).ChamberContent = require(gun.GunData).MagContent[1]
                table.remove(require(gun.GunData).MagContent, 1)

                UpdatePhysicalComposition(gun)

                require(gun.GunData).Fed = true
            end,
            priority = Enum.AnimationPriority.Action3,
            speed = chamberingSpeeds[gun.Name]
        })
        duplicateAnimToGun(gun, anim, player)

        playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.2)
        playRandomSound(gun.PrimaryPart, "GunSound", anim.animTrack.Length - 0.2)
        playRandomSound(gun.PrimaryPart, "GunSound", anim.animTrack.Length - 0.6)

        lastActionTasks[player] = anim
        anim:Play(0.25)
    end,
    ["INSPECT"] = function(player: Player, gun: Model, state)
        if _checker.IsBlockedExceptBatch(player, 3, {gun.Name.. "Equipped", "Inspecting".. gun.Name}, false) then return end

        local gunName = gun.Name
        _binder.tellSomething("InputHandled", player, "INSPECT", "WEAPONS")

        if _checker.HasBlock(player, "Inspecting".. gunName) then
            _checker.AddBlock(player, "CurrentlyInspecting", 3, "Weapon")

            idleGunAnimations[player]:Stop(0.25)

            local anim = _anims.new(_animList.GetAnimation(gunName.. "InspectEnd"), player.Character.Humanoid.Animator, {
                eventCallback = _anims.AnimationEvents.Stopped,
                responseCallback = function()
                    _checker.RemoveBlock(player, "Inspecting".. gunName)
                    _walk.RemoveAdditionalSpeed(player, "GunAnimation")

                    _checker.RemoveBlock(player, "CurrentlyInspecting")
                end,
                priority = Enum.AnimationPriority.Action3
            })
            duplicateAnimToGun(gun, anim, player)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.2)
            playRandomSound(gun.PrimaryPart, "GunSound", anim.animTrack.Length - 0.2)

            lastActionTasks[player] = anim
            anim:Play(0.25)
        else
            _checker.AddBlock(player, "Inspecting".. gunName, 3, "Weapon")
            _walk.ChangeAdditionalSpeed(player, "GunAnimation", -10)

            _checker.AddBlock(player, "CurrentlyInspecting", 3, "Weapon")
            local anim = _anims.new(_animList.GetAnimation(gunName.. "InspectStart"), player.Character.Humanoid.Animator, {
                eventCallback = _anims.AnimationEvents.Stopped,
                responseCallback = function()
                    local idleAnim = _anims.new(_animList.GetAnimation(gunName.. "InspectIdle"), player.Character.Humanoid.Animator, {
                        looped = true,
                        priority = Enum.AnimationPriority.Action3
                    })
                    duplicateAnimToGun(gun, idleAnim, player)

                    idleGunAnimations[player] = idleAnim
                    idleAnim:Play(0.25)

                    _checker.RemoveBlock(player, "CurrentlyInspecting")
                end,
                priority = Enum.AnimationPriority.Action3
            })
            duplicateAnimToGun(gun, anim, player)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.2)
            playRandomSound(gun.PrimaryPart, "GunSound", anim.animTrack.Length - 0.2)

            lastActionTasks[player] = anim
            anim:Play(0.25)
        end
    end,
    ["AIM"] = function(player: Player, gun: Model, state)
        if _checker.IsBlockedExceptBatch(player, 3, {gun.Name.. "Equipped", "AimingGun"}, false) then return end
        if _checker.HasBlock(player, "AimingGun") and state == "Released" then
            _binder.tellSomething("InputHandled", player, "AIM", "WEAPONS")
            local gunName = gun.Name

            local animId = gunName.. "AimLowEnd"
            if _checker.HasBlock(player, "ShoulderAimIntent") then animId = gunName.. "ShoulderAimEnd" end

            idleGunAnimations[player]:Stop(0.2)

            local anim = _anims.new(_animList.GetAnimation(animId), player.Character.Humanoid.Animator, {
                eventCallback = _anims.AnimationEvents.Stopped,
                responseCallback = function()
                    if animId == gunName.. "ShoulderAimEnd" then
                        local nextAnim = _anims.new(_animList.GetAnimation(gunName.. "AimLowEnd"), player.Character.Humanoid.Animator, {
                            eventCallback = _anims.AnimationEvents.Stopped,
                            priority = Enum.AnimationPriority.Action3
                        })

                        duplicateAnimToGun(gun, nextAnim, player)
                        nextAnim:Play(0.1)
                    end

                    _checker.RemoveBlock(player, "AimingGun")
                    _checker.RemoveBlock(player, "StyleIntent")

                    _walk.RemoveAdditionalSpeed(player, "GunAnimation")

                    _checker.RemoveBlock(player, "CurrentlyAiming")
                    _checker.RemoveBlock(player, "BodyAim")
                end,
                priority = Enum.AnimationPriority.Action3
            })
            duplicateAnimToGun(gun, anim, player)

            _binder.tellSomething("ShoulderFire", player, false)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.25)
            playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length - 0.25)

            lastActionTasks[player] = anim
            anim:Play(0.2)
        else
            if state ~= "Held" then return end

            _binder.tellSomething("InputHandled", player, "AIM", "WEAPONS")
            local gunName = gun.Name

            local animId = gunName.. "AimLowStart"
            if _checker.HasBlock(player, "ShoulderAimIntent") then
                animId = gunName.. "ShoulderAimStart"
                _binder.tellSomething("ShoulderFire", player, true)

                _walk.ChangeAdditionalSpeed(player, "GunAnimation", -6)
            else
                _walk.ChangeAdditionalSpeed(player, "GunAnimation", -2)
            end

            if idleGunAnimations[player] then idleGunAnimations[player]:Stop(0.2) end

            local anim = _anims.new(_animList.GetAnimation(animId), player.Character.Humanoid.Animator, {
                eventCallback = _anims.AnimationEvents.Stopped,
                responseCallback = function()
                    local idleId = gunName.. "AimLowIdle"
                    local speed = 1
                    if _checker.HasBlock(player, "ShoulderAimIntent") then
                        idleId = gunName.. "ShoulderAimIdle"
                        speed = 0.65
                    end

                    local idleAnim = _anims.new(_animList.GetAnimation(idleId), player.Character.Humanoid.Animator, {
                        looped = true,
                        priority = Enum.AnimationPriority.Action3,
                        speed = speed
                    })
                    duplicateAnimToGun(gun, idleAnim, player)

                    idleGunAnimations[player] = idleAnim
                    idleAnim:Play(0.2)

                    _checker.RemoveBlock(player, "CurrentlyAiming")
                end,
                priority = Enum.AnimationPriority.Action3
            })
            duplicateAnimToGun(gun, anim, player)

            _checker.AddBlock(player, "AimingGun", 3, "Weapon")
            _checker.AddBlock(player, "BodyAim", 0, "CLIENT", false)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.25)
            playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length - 0.25)

            lastActionTasks[player] = anim
            anim:Play(0.2)
        end

        _checker.AddBlock(player, "CurrentlyAiming", 3, "Weapon")
        _audio.playOnce(rs.Sounds.Weapons, "Aiming", gun.PrimaryPart, 0.4)
    end,
    ["USE_ITEM"] = function(player: Player, gun: Model, state)
        local gunName = gun.Name
        if _checker.HasBlock(player, "AimingGun") then
            if _checker.IsBlockedExceptBatch(player, 3, {"Crouching", gun.Name.. "Equipped", "AimingGun"}, false) then return end

            if require(gun.GunData).FireMode == "Safe" then return end

            _audio.playOnce(rs.Sounds.Weapons, "Trigger", gun.PrimaryPart, 0.3)
            _binder.tellSomething("InputHandled", player, "USE_ITEM", "WEAPONS")

            local animName = gunName.. "Firing"
            if _checker.HasBlock(player, "ShoulderAimIntent") then animName = gunName.. "ShoulderFiring" end

            local anim = _anims.new(_animList.GetAnimation(animName), player.Character.Humanoid.Animator, {
                priority = Enum.AnimationPriority.Action3
            })
            duplicateAnimToGun(gun, anim, player)

            local timePerShot = _globalGunData[gunName].RoundsPerMinute / 3600
            _checker.AddBlock(player, "CurrentlyShooting", 3, "Weapon")

            if require(gun.GunData).Fed then
                local predictedCFrame = player.Character[player.Name.. "CharacterBox"].CFrame
                local believedCFrame = player.Character.HumanoidRootPart.CFrame
                local bulletExitCFrame = gun.BulletExit.CFrame

                local relativeOffset = believedCFrame:ToObjectSpace(bulletExitCFrame)
                bulletExitCFrame = predictedCFrame * relativeOffset

                _simulation.new(
                    bulletExitCFrame.Position,
                    bulletExitCFrame.LookVector,
                    _globalGunData[gunName].StudsPerSecond,
                    _globalGunData[gunName].DragConstant,
                    _globalGunData[gunName].VerticalDragConstant,
                    stepCompletedCallback,
                    simulationEndedCallback,
                    gunName,
                    require(gun.GunData).ChamberContent,
                    player)

                firingAnimations[gunName](player, gun)

                require(gun.GunData).Fed = false
                task.delay(timePerShot, function()
                    if #require(gun.GunData).MagContent ~= 0 then
                        require(gun.GunData).ChamberContent = require(gun.GunData).MagContent[1]
                        table.remove(require(gun.GunData).MagContent, 1)

                        UpdatePhysicalComposition(gun)

                        require(gun.GunData).Fed = true
                    end
                    _checker.RemoveBlock(player, "CurrentlyShooting")
                end)
            else
                task.delay(timePerShot / 1.5, function()
                    _checker.RemoveBlock(player, "CurrentlyShooting")
                end)

                local boltBullet = gun:FindFirstChild("Bolt")
                if boltBullet then
                    boltBullet.Bullet.Casing.Transparency = 1
                    boltBullet.Bullet.Tip.Transparency = 1
                end

                local casing = gun:FindFirstChild("Casing")
                if casing then
                    casing.Bullet.Casing.Transparency = 1
                end
            end

            lastActionTasks[player] = anim
            anim:Play(0.04)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length)
            playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length)
        else
            if _checker.IsBlockedExceptBatch(player, 3, {gun.Name.. "Equipped"}, false) then return end

            _checker.AddBlock(player, "CurrentlyGunbashing", 3, "Weapon")
            _walk.ChangeAdditionalSpeed(player, "GunAnimation", -3)

            _binder.tellSomething("InputHandled", player, "USE_ITEM", "WEAPONS")

            local hitboxIndex = 0
            local anim = _anims.new(_animList.GetAnimation(gunName.. "Gunbash"), player.Character.Humanoid.Animator, {
                eventCallback = _anims.AnimationEvents.Stopped,
                responseCallback = function()
                    _walk.RemoveAdditionalSpeed(player, "GunAnimation")
                    task.delay(0.6, function() _checker.RemoveBlock(player, "CurrentlyGunbashing") end)

                    activeMeleeHitboxes[hitboxIndex] = nil
                end,
                priority = Enum.AnimationPriority.Action3,
                speed = 1.2
            })
            duplicateAnimToGun(gun, anim, player)

            task.delay(gunbashPrepTimes[gunName], function()
                local index = #activeMeleeHitboxes+1

                activeMeleeHitboxes[index] = gun.MeleeHitbox
                hitboxIndex = index
            end)

            playRandomSound(gun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.25)
            playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length - 0.25)

            lastActionTasks[player] = anim
            anim:Play(0.2)
        end
    end,
    ["INTENT"] = function(player: Player, gun: Model, state)
        local gunName = gun.Name
        if _checker.HasBlock(player, "AimingGun") then
            if _checker.IsBlockedExceptBatch(player, 3, {gun.Name.. "Equipped", "CurrentlyAiming", "AimingGun"}, false) then return end

            _binder.tellSomething("InputHandled", player, "INTENT", "WEAPONS")
            if _checker.HasBlock(player, "ShoulderAimIntent") then
                idleGunAnimations[player]:Stop(0.2)

                local anim = _anims.new(_animList.GetAnimation(gunName.. "ShoulderAimEnd"), player.Character.Humanoid.Animator, {
                    eventCallback = _anims.AnimationEvents.Stopped,
                    responseCallback = function()
                        local idleAnim = _anims.new(_animList.GetAnimation(gunName.. "AimLowIdle"), player.Character.Humanoid.Animator, {
                            looped = true,
                            priority = Enum.AnimationPriority.Action3
                        })
                        duplicateAnimToGun(gun, idleAnim, player)

                        idleGunAnimations[player] = idleAnim
                        idleAnim:Play(0.2)

                        _checker.RemoveBlock(player, "CurrentlyLarping")
                    end,
                    priority = Enum.AnimationPriority.Action3
                })
                duplicateAnimToGun(gun, anim, player)
                lastActionTasks[player] = anim

                _checker.RemoveBlock(player, "ShoulderAimIntent")
                _checker.RemoveBlock(player, "StyleIntent")

                _walk.ChangeAdditionalSpeed(player, "GunAnimation", -2)

                _binder.tellSomething("ShoulderFire", player, false)

                playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length)
                anim:Play(0.2)
            else
                idleGunAnimations[player]:Stop(0.2)

                local anim = _anims.new(_animList.GetAnimation(gunName.. "ShoulderAimStart"), player.Character.Humanoid.Animator, {
                    eventCallback = _anims.AnimationEvents.Stopped,
                    responseCallback = function()
                        local idleAnim = _anims.new(_animList.GetAnimation(gunName.. "ShoulderAimIdle"), player.Character.Humanoid.Animator, {
                            looped = true,
                            priority = Enum.AnimationPriority.Action3,
                            speed = 0.65
                        })
                        duplicateAnimToGun(gun, idleAnim, player)

                        idleGunAnimations[player] = idleAnim
                        idleAnim:Play(0.2)

                        _checker.RemoveBlock(player, "CurrentlyLarping")
                    end,
                    priority = Enum.AnimationPriority.Action3
                })
                duplicateAnimToGun(gun, anim, player)
                lastActionTasks[player] = anim

                _checker.AddBlock(player, "ShoulderAimIntent", 0, "Intents", false)
                _binder.tellSomething("ShoulderFire", player, true)

                _walk.ChangeAdditionalSpeed(player, "GunAnimation", -6)

                playRandomSound(gun.PrimaryPart, "GunHandling", anim.animTrack.Length)
                anim:Play(0.2)
            end

            _checker.AddBlock(player, "CurrentlyLarping", 3, "Weapon")
        else
            --_binder.tellSomething("InputHandled", player, "INTENT", "WEAPONS")
            -- TODO: melee intent
        end
    end,
    ["WEAPON_DISCARD"] = function(player: Player, gun: Model, state)
        if _checker.IsBlocked(player, 3, true) then return end

        for _, v in ipairs(_checker.CurrentBlocks[player]) do
            if v.blockGroup == "Weapon" or v.blockGroup == "Intents" then _checker.RemoveBlock(player, v.identifier) end
        end

        if idleGunAnimations[player] then idleGunAnimations[player]:Stop(0.4) end

        _binder.tellSomething("InputHandled", player, "WEAPON_DISCARD", "WEAPONS")
        _checker.AddBlock(player, "DiscardingWeapon", 3, "Weapon")

        local anim = _anims.new(_animList.GetAnimation(gun.Name.. "Discard"), player.Character.Humanoid.Animator, {
            eventCallback = _anims.AnimationEvents.Stopped,
            responseCallback = function()
                _checker.RemoveBlock(player, gun.Name.. "Equipped")
                _checker.RemoveBlock(player, "DiscardingWeapon")

                _checker.RemoveBlock(player, "AimingAnimationRight")
                _checker.RemoveBlock(player, "AimingAnimationLeft")
            end,

            speed = 1.2,
            priority = Enum.AnimationPriority.Action3
        })
        duplicateAnimToGun(gun, anim, player)

        require(player.PlayerData).CurrentItem = "NONE"

        discardAnimations[gun.Name](player, gun)

        _binder.tellSomethingPredicted("WeaponDiscarded", player, (anim.animTrack.Length / 1.2) - 0.4, gun)
        _binder.tellSomething("ShoulderFire", player, false)

        if idleGunAnimations[player] then idleGunAnimations[player]:Stop(0.4) end
        if lastActionTasks[player] then lastActionTasks[player]:Stop(0.4) end
        anim:Play(0.4)
    end,
    ["RELOAD"] = function(player: Player, gun: Model, state)

    end,
    ["STYLE"] = function(player: Player, gun: Model, state)
        if _checker.HasBlock(player, "AimingGun") then
            if not _checker.HasBlock(player, "ShoulderAimIntent") then return end

            local gunName = gun.Name
            if _checker.IsBlockedExceptBatch(player, 3, {gunName.. "Equipped", "AimingGun"}, false) then return end

            local start = os.clock()
            repeat
                if os.clock() >= start + 2 then error(player.Name.. " tried to use style while aiming but failed?") end
                task.wait()
            until idleGunAnimations[player]

            _binder.tellSomething("InputHandled", player, "STYLE", "WEAPONS")
            _checker.AddBlock(player, "StyleChanging", 3, "Weapon")
            task.delay(0.2, function() _checker.RemoveBlock(player, "StyleChanging") end)

            _audio.playOnce(rs.Sounds.Weapons, "Aiming", gun.PrimaryPart, 0.2)

            idleGunAnimations[player]:Stop(0.2)
            if _checker.HasBlock(player, "StyleIntent") then
                local idleAnim = _anims.new(_animList.GetAnimation(gunName.. "ShoulderAimIdle"), player.Character.Humanoid.Animator, {
                    looped = true,
                    priority = Enum.AnimationPriority.Action3,
                    speed = 0.65
                })
                duplicateAnimToGun(gun, idleAnim, player)

                idleGunAnimations[player] = idleAnim
                idleAnim:Play(0.2)

                _checker.RemoveBlock(player, "StyleIntent")
            else
                local idleAnim = _anims.new(_animList.GetAnimation(gunName.. "ShoulderStyleAimIdle"), player.Character.Humanoid.Animator, {
                    looped = true,
                    priority = Enum.AnimationPriority.Action3,
                    speed = 0.55
                })
                duplicateAnimToGun(gun, idleAnim, player)

                idleGunAnimations[player] = idleAnim
                idleAnim:Play(0.2)

                _checker.AddBlock(player, "StyleIntent", 0, "Intents", false)
            end
        end
    end,
}

local weaponSafetyAnimations = {
    ["VelesPrecisionRifle"] = {
        ["Semi-Auto"] = _animList.GetAnimation("VelesStateSemi")
    }
}

local safetyAnimations = {}
rs.RemoteEvents.Weapons.SafetyChange.OnServerEvent:Connect(function(player, firemode)
    local potentialGun = require(player.PlayerData).CurrentItem
	if not potentialGun or not ensureGunData(potentialGun) then return end

    local gunName = potentialGun.Name
    if _checker.IsBlockedExceptBatch(player, 3, {"Crouching", gunName.. "Equipped"}, false) then return end

    local currentIndex = table.find(_globalGunData[gunName].AvailableFiremodes, require(potentialGun.GunData).FireMode)
    local newIndex = table.find(_globalGunData[gunName].AvailableFiremodes, firemode)

    if not newIndex then warn("Invalid firemode by ".. player.Name) return end

    _checker.AddBlock(player, "ChangingSafety", 3, "Weapon")
    _walk.ChangeAdditionalSpeed(player, "GunAnimation", -8)

    local animName = "SafetyForwards"
    if newIndex <= currentIndex then animName = "SafetyBackwards" end

    local anim = _anims.new(_animList.GetAnimation(gunName.. animName), player.Character.Humanoid.Animator, {
        eventCallback = _anims.AnimationEvents.Stopped,
        responseCallback = function()
            _checker.RemoveBlock(player, "ChangingSafety")
            _walk.RemoveAdditionalSpeed(player, "GunAnimation")

            _binder.tellSomething("FiremodeChanged", player, firemode)

            if safetyAnimations[potentialGun] then safetyAnimations[potentialGun]:Stop(0.2) end
            local animId = weaponSafetyAnimations[gunName][firemode]
            if animId then
                safetyAnimations[potentialGun] = _anims.new(animId, potentialGun.AnimationController, {
                    looped = true
                })
                safetyAnimations[potentialGun]:Play(0.2)
            end

            require(potentialGun.GunData).FireMode = firemode
        end,
        priority = Enum.AnimationPriority.Action3
    })

    playRandomSound(potentialGun.PrimaryPart, "PlasticHandling", anim.animTrack.Length - 0.2)
    anim:Play(0.2)
end)

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
    if control.owner ~= "WEAPONS" then return end
    if control.action == "FIREMODE" then return end

    local potentialGun = require(player.PlayerData).CurrentItem
	if potentialGun == "NONE" or not ensureGunData(potentialGun) then return end

	actions[control.action](player, potentialGun, state)
end)

pls.PlayerAdded:Connect(function(player)
    player.CharacterAppearanceLoaded:Connect(function(char)
        if idleGunAnimations[player] then idleGunAnimations[player]:Stop(0.2) idleGunAnimations[player] = nil end
        local newGun = rs.ItemInfo.Veles.Meshes.VelesPrecisionRifle:Clone()

        local ironSights = newGun.IronSights
        local chosenIronSight = newGun.IronSights[math.random(1, #ironSights:GetChildren())]

        chosenIronSight.Name = "IronSights"
        chosenIronSight.Parent = newGun

        ironSights:Destroy()

        local ironsWeld = Instance.new("WeldConstraint", newGun.PrimaryPart)
        ironsWeld.Part0 = chosenIronSight.PrimaryPart
        ironsWeld.Part1 = newGun.PrimaryPart
        ironsWeld.Name = "IronSights"

        for _, v in ipairs(chosenIronSight:GetChildren()) do
            v.Transparency = 0
        end

        equipGun(newGun, player, char)
    end)
end)