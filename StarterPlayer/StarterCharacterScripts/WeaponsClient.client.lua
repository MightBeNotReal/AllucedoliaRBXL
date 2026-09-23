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
                id = _animList.GetAnimation("VelesWalkingIdle1")
            },
                        {
                id = _animList.GetAnimation("VelesWalkingIdle2")
            },
                        {
                id = _animList.GetAnimation("VelesWalkingIdle3")
            },
        },
        ["running"] = {
            {
                id = _animList.GetAnimation("VelesRunningIdle1")
            },
                        {
                id = _animList.GetAnimation("VelesRunningIdle2")
            },
                        {
                id = _animList.GetAnimation("VelesRunningIdle3")
            },
        },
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
end

_binder.Subscribe("WeaponEquipped", function(weapon)
    currentWeapon = weapon
    if table.find(guns, weapon) then
        currentWeaponType = "Gun"

        _checker.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)
        _checker.AddBlock(nil, "AimingAnimationLeft", 0, "CLIENT", false)

        updateControlsForGun()
    else
        currentWeaponType = "Melee"
    end
end)

_binder.Subscribe("FiremodeChanged", function(newFiremode)
    currentFiremode = newFiremode
end)

local cameraTask = nil

local shoulderFiring = false
local currentAlpha = 0

local Y_OFFSET_LOW = -0.5
local Y_OFFSET_HIGH = 0.3

local MIN_PITCH = 40
local MAX_PITCH = 80

local function getPitchAlpha(cam)
    local lookVector = cam.CFrame.LookVector
    local pitchDeg = math.deg(math.asin(lookVector.Y))
    local alpha = (pitchDeg - MIN_PITCH) / (MAX_PITCH - MIN_PITCH)
    return math.clamp(alpha, 0, 1)
end

rns:BindToRenderStep("ShoulderFiring", Enum.RenderPriority.Camera.Value + 1, function(dt)
    local target = shoulderFiring and 1 or 0
    currentAlpha += (target - currentAlpha) * (1 - math.exp(-8 * dt))

    if math.abs(currentAlpha - target) < 0.001 then currentAlpha = target end

    if currentAlpha > 0.0001 then
        local pitchAlpha = getPitchAlpha(camera)
        local yOffset = Y_OFFSET_LOW + (Y_OFFSET_HIGH - Y_OFFSET_LOW) * pitchAlpha

        local offset = Vector3.new(0.54, yOffset, -0.1) * currentAlpha
        local angle = -5 * currentAlpha

        camera.CFrame = camera.CFrame
            * CFrame.new(offset)
            * CFrame.Angles(0, 0, math.rad(angle))
    end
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
end)

local function playAnimation(animator, state, index, transitionTime)
    local animTable = weaponAnimations[currentWeapon][state]
    if not index then index = math.random(1, #animTable) end

    if currentAnimName == state then return end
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
end

rns.RenderStepped:Connect(function()
    if not currentWeapon then return end
    if hum.MoveDirection.Magnitude > 0.9 then
        if hum.WalkSpeed > 18 then
            playAnimation(hum.Animator, "running", lastIndex, 0.6)
        else
            playAnimation(hum.Animator, "walking", lastIndex, 0.8)
        end
    else
        playAnimation(hum.Animator, "idle", nil, 0.8)
    end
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

_binder.Subscribe("DebreeAnimation", function(debree, direction)
    debree:ApplyImpulse(direction * math.random(7, 20) / 100)
end)