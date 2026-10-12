local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)

local _anims = require(rs.VisualEffects.AnimatingModule)
local _shake = require(rs.VisualEffects.CameraShake)

local _animList = require(rs.Animations)

local _controls = require(pls.LocalPlayer.PlayerScripts.DeathClient.ControlsManager)
local _camera = require(script.Parent.MovementClient:WaitForChild("CameraManager"))

local contentProvider = game:GetService("ContentProvider")

local plr = pls.LocalPlayer
local char = plr.Character
local hum = char:FindFirstChildOfClass("Humanoid")

local camera = workspace.CurrentCamera

local currentWeapon = nil
local currentWeaponType = nil

local guns = {"VelesPrecisionRifle"}

local weaponAnimations = {
    ["VelesPrecisionRifle"] = {
        ["idle"] = {
            {
                id = _animList.GetAnimation("VelesStandingIdle1")
            },
                        {
                id = _animList.GetAnimation("VelesStandingIdle2")
            },
                        {
                id = _animList.GetAnimation("VelesStandingIdle3")
            },
        },
        ["walking"] = {
            {
                id = _animList.GetAnimation("VelesWalkingIdle1"),
                targetSpeed = 14,
            },
                        {
                id = _animList.GetAnimation("VelesWalkingIdle2"),
                targetSpeed = 14,
            },
                        {
                id = _animList.GetAnimation("VelesWalkingIdle3"),
                targetSpeed = 14,
            },
        },
        ["running"] = {
            {
                id = _animList.GetAnimation("VelesRunningIdle1"),
                targetSpeed = 24,
            },
                        {
                id = _animList.GetAnimation("VelesRunningIdle2"),
                targetSpeed = 24,
            },
                        {
                id = _animList.GetAnimation("VelesRunningIdle3"),
                targetSpeed = 24,
            },
        },
        ["prone"] = {
            {
                id = _animList.GetAnimation("VelesProneIdle1"),
                targetSpeed = 8,
            },
            {
                id = _animList.GetAnimation("VelesProneIdle2"),
                targetSpeed = 8
            },
        },
        ["crawling"] = {
            {
                id = _animList.GetAnimation("VelesCrawlingIdle1"),
                targetSpeed = 8,
            },
            {
                id = _animList.GetAnimation("VelesCrawlingIdle2"),
                targetSpeed = 8,
            },
        },
        ["crawlRight"] = {
            {
                id = _animList.GetAnimation("VelesCrawlingSidewaysRight"),
                targetSpeed = 6,
            },
        },
        ["crawlLeft"] = {
            {
                id = _animList.GetAnimation("VelesCrawlingSidewaysLeft"),
                targetSpeed = 6,
            },
        },
        ["crawlBackwards"] = {
            {
                id = _animList.GetAnimation("VelesCrawlingBackwards"),
                targetSpeed = 6,
            },
        },
        ["shortstock"] = {
            {
                id = _animList.GetAnimation("VelesShortstock"),
                targetSpeed = 19,
            },
        }
    }
}

for _, v in pairs(weaponAnimations) do
    for _, vv in pairs(v) do
        for _, vvv in ipairs(vv) do
            if not vvv.id then continue end
            vvv.anim = Instance.new("Animation")
            vvv.anim.AnimationId = vvv.id

            task.spawn(function() contentProvider:PreloadAsync({vvv.anim}) end)
        end
    end
end

local lastIndex = 1

local currentAnimName = nil
local currentAnimation = nil
local currentAnimationTrack = nil
local curBaseSpeed = 14

local currentFiremode = "Safe"
local firemodesByGun = {
    ["VelesPrecisionRifle"] = {"Safe", "Semi-Auto"}
}

local function updateControlsForGun()
    _controls.CreateConnection("CHAMBER", "WEAPONS", _controls.InputTypes.Began)
    _controls.CreateConnection("FIREMODE", "WEAPONS", _controls.InputTypes.Began, nil, function()
        local avalFiremodes = firemodesByGun[currentWeapon]
        if #avalFiremodes == 2 then
            local finalFiremode = avalFiremodes[1]
            if avalFiremodes[1] == currentFiremode then finalFiremode = avalFiremodes[2] end

            rs.RemoteEvents.Weapons.SafetyChange:FireServer(finalFiremode)
        else
            -- implement stuff when there is a single gun with at least 3 firemodes
        end
    end,
    function()
        -- implement stuff when there is a single gun with at least 3 firemodes
    end)

    _controls.CreateConnection("INSPECT", "WEAPONS", _controls.InputTypes.Hold)
    _controls.CreateConnection("AIM", "WEAPONS", _controls.InputTypes.RealHold)

    _controls.CreateConnection("USE_ITEM", "WEAPONS", _controls.InputTypes.Began)
    _controls.CreateConnection("INTENT", "WEAPONS", _controls.InputTypes.Began)
    _controls.CreateConnection("STYLE", "WEAPONS", _controls.InputTypes.Began)
    _controls.CreateConnection("WEAPON_DISCARD", "WEAPONS", _controls.InputTypes.Began)
    _controls.CreateConnection("ICANTTAKEITANYMORE", "WEAPONS", _controls.InputTypes.Began)
end

local prone = false
_binder.Subscribe("IsProne", function(value) prone = value end)

local cameraTask = nil

local shoulderFiring = false
local currentAlpha = 0

local Y_OFFSET_LOW = -0.5
local Y_OFFSET_HIGH = 0.3

local P_Y_OFFSET_LOW = -0.61
local P_Y_OFFSET_HIGH = 0.19

local C_Y_OFFSET_LOW_L = -0.35
local C_Y_OFFSET_HIGH_L = 0

local C_Y_OFFSET_LOW = -0.67
local C_Y_OFFSET_HIGH = -0.07

local MIN_PITCH = 40
local MAX_PITCH = 80

local function getPitchAlpha(cam)
    local lookVector = cam.CFrame.LookVector
    local pitchDeg = math.deg(math.asin(lookVector.Y))
    local alpha = (pitchDeg - MIN_PITCH) / (MAX_PITCH - MIN_PITCH)
    return math.clamp(alpha, 0, 1)
end

local function playAnimation(animator, state, index, transitionTime)
    local animTable = weaponAnimations[currentWeapon][state]
    if not index then index = math.random(1, #animTable) end

    if currentAnimName == state then return end
    if currentAnimName == "shortstock" then
        transitionTime /= 1.4
        if _checker.HasBlock(nil, "AimingGun") then transitionTime /= 1.75 end
    end

    currentAnimName = state

    local newAnim = animTable[index].anim
    if currentAnimation == newAnim then return end

    lastIndex = index

    if currentAnimationTrack then
        currentAnimationTrack:Stop(transitionTime)
        currentAnimationTrack:Destroy()
    end

    local track = animator:LoadAnimation(newAnim)
    track.Priority = Enum.AnimationPriority.Action

    track:Play(transitionTime)
    track.Looped = true

    currentAnimationTrack = track
    currentAnimation = newAnim

    curBaseSpeed = animTable[index].targetSpeed or 14
end

local rayParams = RaycastParams.new()
rayParams.RespectCanCollide = true
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances =
    {workspace:WaitForChild("DroppedItems"), workspace:WaitForChild("WeaponEffects"), workspace:WaitForChild("ActiveWeapons"), char}

local maxRotation = math.rad(65)
local minRotation = math.rad(-15)

local maxHeightComp = 0.54

local shortstockShapecast = Instance.new("Part", camera)
shortstockShapecast.CanCollide = false
shortstockShapecast.CanQuery = false
shortstockShapecast.CanTouch = false
shortstockShapecast.AudioCanCollide = false
shortstockShapecast.Shape = Enum.PartType.Cylinder
shortstockShapecast.Transparency = 1
shortstockShapecast.Size = Vector3.new(0.65, 0.29, 0.29)

_binder.Subscribe("WeaponEquipped", function(weapon)
    _checker.RemoveBlock(nil, "AimingAnimationRight")
    _checker.RemoveBlock(nil, "AimingAnimationLeft")

    currentWeapon = weapon
    if table.find(guns, weapon) then
        currentWeaponType = "Gun"

        _checker.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)
        _checker.AddBlock(nil, "AimingAnimationLeft", 0, "CLIENT", false)

        updateControlsForGun()
    else
        currentWeaponType = "Melee"
    end

    local function normalAnimCycle()
        if hum.MoveDirection.Magnitude > 0.9 then
            if hum.WalkSpeed > 18 then
                playAnimation(hum.Animator, "running", lastIndex, 0.6)
            else
                if prone then
                    local facingDirection = char.HumanoidRootPart.CFrame.LookVector
                    local moveDirection = hum.MoveDirection.Unit
                    local lookDot = facingDirection:Dot(moveDirection)

                    local moveDir = char.HumanoidRootPart.CFrame:VectorToObjectSpace(hum.MoveDirection)

                    if lookDot >= 0.1 then
                        playAnimation(hum.Animator, "crawling", lastIndex, 0.8)
                    elseif lookDot <= -0.1 then
                        playAnimation(hum.Animator, "crawlBackwards", nil, 0.8)
                    else
                        if moveDir.X >= 0 then
                            playAnimation(hum.Animator, "crawlRight", nil, 0.8)
                        else
                            playAnimation(hum.Animator, "crawlRight", nil, 0.8)
                        end
                    end
                else
                    playAnimation(hum.Animator, "walking", lastIndex, 0.8)
                end
            end
        else
            if prone then playAnimation(hum.Animator, "prone", nil, 0.8) else playAnimation(hum.Animator, "idle", nil, 0.8) end
        end
    end

    local curLeanAnim = nil
    local curLeanSide = "None"

    local function playLeanAnimation(side, ignore)
        if curLeanSide == side and not ignore then return end
        curLeanSide = side

        if curLeanAnim then
            curLeanAnim:Stop(0.4)
            curLeanAnim = nil
        end

        local prefix = ""
        if _checker.HasBlock(nil, "Crouching") then prefix = "Crouched" end

        if side == "Right" then
            curLeanAnim = _anims.new(_animList.GetAnimation(prefix.. "LeanRight"), hum.Animator, {
                looped = true,
                priority = Enum.AnimationPriority.Action3
            })
            curLeanAnim:Play(0.4)
        elseif side == "Left" then
            curLeanAnim = _anims.new(_animList.GetAnimation(prefix.. "LeanLeft"), hum.Animator, {
                looped = true,
                priority = Enum.AnimationPriority.Action3
            })
            curLeanAnim:Play(0.4)
        end
    end

    local lean = "NONE"
    _binder.Subscribe("IsCrouched", function(value) playLeanAnimation(lean, true) end)

    local armLeanAngle = 0
    local armLeanMove = 0

    local latestRightRot = 0
    local latestLeftRot = 0

    local heightComp = 0

    local lastEnvStep = os.clock()
    rns:BindToRenderStep("EnvironmentalWeaponAnimation", Enum.RenderPriority.Character.Value, function()
        local dt = os.clock() - lastEnvStep
        lastEnvStep = os.clock()

        local origin = char.Torso.Position + char.Torso.CFrame.UpVector * (0.65 + heightComp)
        shortstockShapecast.CFrame = CFrame.new(origin, origin + char.Head.CFrame.LookVector * 10) * CFrame.Angles(0, math.rad(90), 0)

        local croolRaycast = workspace:Shapecast(shortstockShapecast, char.Head.CFrame.LookVector * 10, rayParams)
        if croolRaycast and not (prone and hum.MoveDirection.Magnitude > 0.9) then
            local dist = (croolRaycast.Position - origin).Magnitude

            local aiming = _checker.HasBlock(nil, "AimingGun")
            local threshold = aiming and 3.2 or 1.6
            if prone then threshold -= 1.1 end

            if dist < threshold then
                if cameraTask then cameraTask:AdjustChange(-5) end

                playAnimation(hum.Animator, "shortstock", 1, 0.32)
                currentAnimationTrack.Priority = Enum.AnimationPriority.Action3

                local alpha = 1 - (dist / 3.4)
                local effectiveMaxR = aiming and maxRotation + math.rad(20) or maxRotation
                local effectiveMinR = prone and minRotation - math.rad(20) or minRotation
                local rot = effectiveMinR + (effectiveMaxR - effectiveMinR) * alpha

                latestRightRot = latestRightRot + (rot - latestRightRot) * dt * 14
                latestLeftRot = latestLeftRot + (-rot - latestLeftRot) * dt * 14

                if aiming then
                    local comp = 0.05
                    repeat
                        local lastOrigin = char.Torso.Position + char.Torso.CFrame.UpVector * (0.65 + comp)
                        local checkingRay = workspace:Raycast(lastOrigin, char.Head.CFrame.LookVector * 10, rayParams)

                        local producedDist = 100
                        if checkingRay then producedDist = (lastOrigin - checkingRay.Position).Magnitude end

                        comp += 0.05
                    until producedDist > threshold or comp > maxHeightComp
                    heightComp = heightComp + (comp - heightComp) * dt * 4

                    if not prone then
                        local start = origin + char.Torso.CFrame.RightVector * 1.5
                        local rightCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                        if not rightCheck or rightCheck and (start - rightCheck.Position).Magnitude > threshold then
                            lean = "RIGHT"
                        else
                            start = origin + char.Torso.CFrame.RightVector * -1.5
                            local leftCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                            if not leftCheck or leftCheck and (start - leftCheck.Position).Magnitude > threshold then
                                lean = "LEFT"
                            else
                                lean = "NONE"
                            end
                        end
                    end
                end
            else
                normalAnimCycle()
                latestRightRot = latestRightRot + (0 - latestRightRot) * dt * 9
                latestLeftRot = latestLeftRot + (0 - latestLeftRot) * dt * 9
                heightComp = heightComp + (0 - heightComp) * dt * 9

                if _checker.HasBlock(nil, "AimingGun") and not prone then
                    local right = false
                    local left = false

                    local start = origin + char.Torso.CFrame.RightVector * 1.5
                    local rightCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                    if not rightCheck or rightCheck and (start - rightCheck.Position).Magnitude > threshold + 3.4 then
                        lean = "RIGHT"
                        right = true
                    end

                    start = origin + char.Torso.CFrame.RightVector * -1.5
                    local leftCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                    if not leftCheck or leftCheck and (start - leftCheck.Position).Magnitude > threshold + 3.4 then
                        lean = "LEFT"
                        left = true
                    end

                    if left and right then lean = "NONE" end
                end
                if cameraTask then cameraTask:AdjustChange(-25) end
            end
        else
            normalAnimCycle()
            latestRightRot = latestRightRot + (0 - latestRightRot) * dt * 9
            latestLeftRot = latestLeftRot + (0 - latestLeftRot) * dt * 9
            heightComp = heightComp + (0 - heightComp) * dt * 9
            lean = "NONE"

            if _checker.HasBlock(nil, "AimingGun") and not prone then
                local right = false
                local left = false

                local start = origin + char.Torso.CFrame.RightVector * 1.5
                local rightCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                if not rightCheck or rightCheck and (start - rightCheck.Position).Magnitude > 7 then
                    lean = "RIGHT"
                    right = true
                end

                start = origin + char.Torso.CFrame.RightVector * -1.5
                local leftCheck = workspace:Raycast(start, char.Head.CFrame.LookVector * 10, rayParams)
                if not leftCheck or leftCheck and (start - leftCheck.Position).Magnitude > 7 then
                    lean = "LEFT"
                    left = true
                end

                if left and right then lean = "NONE" end
            end
            if cameraTask then cameraTask:AdjustChange(-25) end
        end

        local target = 0
        local angleTarget = 0
        if lean == "RIGHT" then
            target = 0.26
            angleTarget = math.rad(7)

            playLeanAnimation("Right")
        elseif lean == "LEFT" then
            target = -0.26
            angleTarget = math.rad(-7)

            playLeanAnimation("Left")
        else
            playLeanAnimation("None")
        end

        armLeanMove = armLeanMove + (target - armLeanMove) * dt * 14
        armLeanAngle = armLeanAngle + (angleTarget - armLeanAngle) * dt * 14

        currentAnimationTrack:AdjustSpeed(hum.WalkSpeed / curBaseSpeed)
    end)

    _binder.answer("AdditionalRShoulderC0", function(c0)
        return (c0 + Vector3.new(armLeanMove, heightComp, 0))
        * CFrame.Angles(armLeanAngle * 0.4, armLeanAngle, latestRightRot)
    end, true)
    _binder.answer("AdditionalLShoulderC0", function(c0)
        return (c0 + Vector3.new(armLeanMove, heightComp, 0))
        * CFrame.Angles(armLeanAngle * 0.4, armLeanAngle, latestLeftRot)
    end, true)

    local lastAdd = 0
    local lastLeanAngle = 0
    local lastLeanY = 0

    rns:BindToRenderStep("ShoulderFiring", Enum.RenderPriority.Camera.Value + 1, function(dt)
        local target = shoulderFiring and 1 or 0
        currentAlpha += (target - currentAlpha) * (1 - math.exp(-8 * dt))

        if math.abs(currentAlpha - target) < 0.001 then currentAlpha = target end

        local add = 0
        local leanAngle = 0
        local leanY = 0
        if lean == "RIGHT" then
            add = 0.42
            leanAngle = -12
            leanY = -0.1
        elseif lean == "LEFT" then
            add = -0.39
            leanAngle = 17
            leanY = 0
        end

        lastAdd = lastAdd + (add - lastAdd) * dt * 16
        lastLeanAngle = lastLeanAngle + (leanAngle - lastLeanAngle) * dt * 16
        lastLeanY = lastLeanY + (leanY - lastLeanY) * dt * 12

        if currentAlpha > 0.0001 then
            local pitchAlpha = getPitchAlpha(camera)
            local yOffset = Y_OFFSET_LOW + (Y_OFFSET_HIGH - Y_OFFSET_LOW) * pitchAlpha
            local baseXOffset = 0.54

            if _checker.HasBlock(nil, "Prone") then
                yOffset = P_Y_OFFSET_LOW + (P_Y_OFFSET_HIGH - P_Y_OFFSET_LOW) * pitchAlpha
                baseXOffset = 0.31
            elseif _checker.HasBlock(nil, "Crouching") then
                if lean == "NONE" then
                    yOffset = C_Y_OFFSET_LOW + (C_Y_OFFSET_HIGH - C_Y_OFFSET_LOW) * pitchAlpha
                else
                    yOffset = C_Y_OFFSET_LOW_L  + (C_Y_OFFSET_HIGH_L - C_Y_OFFSET_LOW_L) * pitchAlpha
                end
            end

            yOffset += heightComp + lastLeanY

            local xOffset = baseXOffset + lastAdd

            local offset = Vector3.new(xOffset, yOffset, -0.1) * currentAlpha
            local angle = (-5 + lastLeanAngle) * currentAlpha

            camera.CFrame = camera.CFrame
                * CFrame.new(offset)
                * CFrame.Angles(0, 0, math.rad(angle))
        end
    end)
end)

_binder.Subscribe("FiremodeChanged", function(newFiremode)
    currentFiremode = newFiremode
end)

_binder.Subscribe("ShoulderFire", function(state)
    shoulderFiring = state
    if state then
        cameraTask = _camera.new(-25, 9999, TweenInfo.new(0.6))
        cameraTask:Play()
    else
        if cameraTask then cameraTask:Stop() end
    end
end)

_binder.Subscribe("DiscardWeapon", function(gun, direction)
    if char["Right Arm"]:FindFirstChild("WeaponWeld") then char["Right Arm"].WeaponWeld:Destroy() end
    gun.PrimaryPart:ApplyImpulse(direction * math.random(2, 3))
end)

_binder.Subscribe("WeaponDiscarded", function(oldWeapon)
    currentWeapon = nil
    currentWeaponType = nil

    currentAnimation = nil

    currentAnimationTrack:Stop(0.4)
    currentAnimationTrack:Destroy()

    _controls.ClearUpConnectsByOwner("WEAPONS")

    rs.RemoteEvents.Listeners["AdditionalLShoulderC0"].OnInvoke = nil
    rs.RemoteEvents.Listeners["AdditionalRShoulderC0"].OnInvoke = nil

    rns:UnbindFromRenderStep("EnvironmentalWeaponAnimation")
    rns:UnbindFromRenderStep("ShoulderFiring")
end)

_binder.Subscribe("WeaponFiring", function()
    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
    if shoulderFiring then
        cs:ShakeOnce(4, 2.5, 0.1, 0.25, Vector3.new(0.2, 0.25, 0.2), Vector3.new(1, 2, 1))
    else
        cs:ShakeOnce(5, 5, 0.1, 0.35, Vector3.new(0.2, 0.25, 0.2), Vector3.new(1, 2, 1))
    end
end)

_binder.Subscribe("CasingAnimation", function(casingInstance, direction, ogCasing)
    -- TODO: support for different sides
    casingInstance.CFrame = ogCasing.CFrame

    if direction == "Right" then
        casingInstance:ApplyImpulse(char.HumanoidRootPart.CFrame.RightVector * math.random(7, 20) / 100)
    else

    end
end)

local currentVaultIdle = nil
_binder.Subscribe("Vaulting", function()
    if not currentWeapon then return end

    currentAnimationTrack.Priority = Enum.AnimationPriority.Idle
    currentVaultIdle = _anims.new(_animList.GetAnimation(currentWeapon.. "VaultIdle"), char.Humanoid.Animator, {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.8)
end)

_binder.Subscribe("VaultOver", function()
    task.wait(0.8)

    if currentVaultIdle then currentVaultIdle:Stop(0.6) end
    currentAnimationTrack.Priority = Enum.AnimationPriority.Action
end)

_binder.Subscribe("RunVaultConfirmed", function(animName)
    if table.find(animName, "RollOver") then return end
    if not currentWeapon then return end

    currentAnimationTrack.Priority = Enum.AnimationPriority.Idle
    currentVaultIdle = _anims.new(_animList.GetAnimation(currentWeapon.. "RunVaultIdle"), char.Humanoid.Animator, {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.4)
end)

_binder.Subscribe("RunVaultOver", function()
    task.wait(0.4)

    if currentVaultIdle then currentVaultIdle:Stop(0.3) end
    currentAnimationTrack.Priority = Enum.AnimationPriority.Action
end)

_binder.Subscribe("DebreeAnimation", function(debree, direction)
    debree:ApplyImpulse(direction * math.random(7, 20) / 100)
end)

_binder.Subscribe("FoolishAction", function(state)
    _camera.AllowHeadRotation = not state
end)