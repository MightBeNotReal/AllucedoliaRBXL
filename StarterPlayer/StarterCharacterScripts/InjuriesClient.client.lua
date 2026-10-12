local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sns = game:GetService("SoundService")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")
local rs = game:GetService("ReplicatedStorage")

local _capture = game:GetService("CaptureService")

local plr = pls.LocalPlayer

local _binder = require(rs.ValueBinder)

local _shake = require(rs.VisualEffects.CameraShake)
local _camera = require(plr.Character.MovementClient.CameraManager)

local _audio = require(plr.PlayerScripts.AudioClient.AudioHandler)

local camera = workspace.CurrentCamera

local healthConnect = nil

local OPEN_SIZE = 1.1
local CLOSED_MILD, CLOSED_SEVERE = 1.05, 1
local PERIOD_CALM, PERIOD_PANIC = 1.5, 0.65
local JITTER_TIME, JITTER_AMOUNT = 0.12, 0.012
local BASE_PULSE_TRANSPARENCY = 0.98
local LINGER = 0.25
local BEAT_DECAY = 0.75
local MIN_HIT = 0.4
local STOP_THRESHOLD = 0.02

local BLOOD_BRIGHT = Color3.fromRGB(255, 40, 40)
local BLOOD_DARK = Color3.fromRGB(110, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local PAIN_TINT = Color3.fromRGB(255, 170, 170)

local BEAT_TIME = 4
local SETTLE_TIME = 4
local REST_BEAT = 0.5

local function easeOutCubic(t)
    return 1 - (1 - t) ^ 3
end

local function easeOutBack(t)
    local c1, c3 = 1.70158, 2.70158
    return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function thump(x, len)
    if x < 0 then return 0 end
    return 1 - easeOutCubic(math.clamp(x / len, 0, 1))
end

local severity = 0
local hitStrength = 0
local phase = 0
local jitterLeft = 0
local nextFlicker = 0
local beatTimeLeft = 0
local settle = 0
local running = false
local lingering = false

local ui;
local colorFx = ls.InjuryColor
local blurFx = ls.InjuryBlur

local function flicker(image)
    ts:Create(image, TweenInfo.new(math.random(1500, 3200) / 1000), {
        ImageTransparency = math.clamp(BASE_PULSE_TRANSPARENCY + math.random(-50, 100) / 1000, 0, 1),
        Position = UDim2.fromScale(0.5 + math.random(-10, 10) / 1000, 0.5 + math.random(-10, 10) / 1000)
    }):Play()
end

local function stop()
    if not running then return end
    running = false
    rns:UnbindFromRenderStep("InjuryEffects")

    colorFx.Saturation, colorFx.TintColor, blurFx.Size = 0, WHITE, 0
    ui.InjuryVignette.Position = UDim2.fromScale(0.5, 0.5)
    ui.InjuryVignette.ImageTransparency = 1
    ui.AnotherInjuryVignette.ImageTransparency = 1
    for _, image in { ui.InjuryEffectBackground, ui.Pulse } do
        ts:Create(image, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
    end
end

local function step(dt)
    if severity <= 0 and beatTimeLeft > 0 then
        beatTimeLeft = math.max(0, beatTimeLeft - dt)
    end

    local settleTarget = (severity <= 0 and beatTimeLeft <= 0) and 1 or 0
    local rate = settleTarget == 1 and (1 / SETTLE_TIME) or (1 / 0.15)
    settle = math.clamp(settle + math.sign(settleTarget - settle) * rate * dt, 0, 1)

    local floor = lingering and LINGER or 0
    local raw = math.max(severity + hitStrength, floor)
    local intensity = math.clamp(raw + (floor - raw) * settle, 0, 1)

    if intensity < STOP_THRESHOLD then
        stop()
        return
    end

    local period = PERIOD_CALM + (PERIOD_PANIC - PERIOD_CALM) * intensity
    local lastPhase = phase
    phase += dt / period
    if math.floor(phase) > math.floor(lastPhase) then
        jitterLeft = JITTER_TIME
        hitStrength *= BEAT_DECAY
    end
    local t = phase % 1

    local beat = math.max(thump(t, 0.35), thump(t - 0.28, 0.3) * 0.6)
    local beat2 = 1 - easeOutBack(math.clamp(t / 0.6, 0, 1))

    beat += (REST_BEAT - beat) * settle
    beat2 += (REST_BEAT - beat2) * settle

    local closed = CLOSED_MILD + (CLOSED_SEVERE - CLOSED_MILD) * intensity
    local size1 = OPEN_SIZE + (closed - OPEN_SIZE) * beat
    local size2 = OPEN_SIZE + (closed - 0.05 - OPEN_SIZE) * beat2
    ui.InjuryVignette.Size = UDim2.fromScale(size1, size1)
    ui.AnotherInjuryVignette.Size = UDim2.fromScale(size2, size2)

    local fade = math.clamp(intensity * 6, 0, 1)
    local restVis = 0.65 * intensity
    local vis1 = (restVis + (1 - restVis) * 0.6 * beat) * fade
    local vis2 = (restVis * 0.7 + 0.3 * math.clamp(beat2, 0, 1) * intensity) * fade
    ui.InjuryVignette.ImageTransparency = 1 - vis1
    ui.AnotherInjuryVignette.ImageTransparency = 1 - vis2

    ui.InjuryVignette.ImageColor3 = BLOOD_DARK:Lerp(BLOOD_BRIGHT, beat)

    ui.AnotherInjuryVignette.Rotation = math.sin(os.clock() * 0.7) * 15 * intensity * (1 - settle)

    local punch = beat * intensity
    colorFx.Saturation = -0.6 * punch
    colorFx.TintColor = WHITE:Lerp(PAIN_TINT, punch)
    blurFx.Size = 10 * punch * (1 - settle)

    if jitterLeft > 0 and settle < 1 then
        jitterLeft = math.max(0, jitterLeft - dt)
        local amp = (jitterLeft / JITTER_TIME) * JITTER_AMOUNT * (0.4 + intensity) * (1 - settle)
        ui.InjuryVignette.Position = UDim2.fromScale(
            0.5 + (math.random() - 0.5) * 2 * amp,
            0.5 + (math.random() - 0.5) * 2 * amp
        )
    else
        jitterLeft = 0
        ui.InjuryVignette.Position = UDim2.fromScale(0.5, 0.5)
    end

    nextFlicker -= dt
    if nextFlicker <= 0 then
        nextFlicker = math.random(1500, 3200) / 1000
        flicker(ui.InjuryEffectBackground)
        flicker(ui.Pulse)
    end
end

local function start()
    if running then return end
    running = true
    colorFx.Enabled = true
    blurFx.Enabled = true
    rns:BindToRenderStep("InjuryEffects", Enum.RenderPriority.Camera.Value + 1, step)
end

local function setSeverity(s)
    severity = math.clamp(s, 0, 1)
    if severity > 0 then start() end
end

local function hit(damage, maxHealth)
    local d = math.clamp(damage / (maxHealth or 100), 0, 1)
    hitStrength = math.max(hitStrength, d, MIN_HIT)
    lingering = true
    beatTimeLeft = BEAT_TIME
    phase = 0
    jitterLeft = JITTER_TIME
    start()
end

local function clear()
    lingering = false
    hitStrength = 0
    severity = 0
    beatTimeLeft = 0
    settle = 0
    stop()
end

plr.CharacterAppearanceLoaded:Connect(function(char)
    if healthConnect then healthConnect:Disconnect() end

    local humanoid = char.Humanoid
    local lastHealth = humanoid.MaxHealth

    healthConnect = humanoid.HealthChanged:Connect(function(health)
        ui = plr.PlayerGui.InjuryGUI

        if health < lastHealth then
            hit(lastHealth - health, humanoid.MaxHealth)
        end

        task.spawn(function()
            local nextTake = os.clock()
            local period = 2
            while humanoid.Health == health and health <= 40 do
                task.wait()
                if os.clock() <= nextTake then continue end
                nextTake = os.clock() + period

                task.spawn(function()
                    local beUI = plr.PlayerGui.BeforeEffects
                    _capture:CaptureScreenshot(function(content)
                        local newBeforeEffect = beUI.Example:Clone()
                        newBeforeEffect.Parent = beUI
                        newBeforeEffect.Image = content
                        newBeforeEffect.ImageTransparency = 1
                        newBeforeEffect:AddTag("WoobleBobble")
                        newBeforeEffect.Rotation = math.random(-7, 7)

                        ts:Create(newBeforeEffect, TweenInfo.new(period), { ImageTransparency = math.random(75, 95) / 100 }):Play()
                        task.wait(period)

                        ts:Create(newBeforeEffect, TweenInfo.new(33), { ImageTransparency = 1 }):Play()
                        task.delay(33, function() newBeforeEffect:Destroy() end)
                    end)
                end)
            end
        end)

        lastHealth = health
        setSeverity((0.5 - health / humanoid.MaxHealth) / 0.5)
        if health >= humanoid.MaxHealth then clear() end
    end)
end)

local heartbeatSound = _audio.new(rs.Sounds.Injuries.Heartbeat, 0.34)

local concussionLevel = "NONE"
local concussionCumulated = 0

local soundsConnect;

local affectedSounds = {}
local currentConcussionTask = nil

local function updateBeforeEffect(length, period)
    local theEnd = os.clock() + length
    local nextTake = os.clock()
    while os.clock() < theEnd do
        task.wait()
        if os.clock() <= nextTake then continue end
        nextTake = os.clock() + period

        task.spawn(function()
            local beUI = plr.PlayerGui.BeforeEffects
            _capture:CaptureScreenshot(function(content)
                local newBeforeEffect = beUI.Example:Clone()
                newBeforeEffect.Parent = beUI
                newBeforeEffect.Image = content
                newBeforeEffect.ImageTransparency = 1
                newBeforeEffect:AddTag("WoobleBobble")
                newBeforeEffect.Rotation = math.random(-7, 7)

                ts:Create(newBeforeEffect, TweenInfo.new(period), { ImageTransparency = math.random(75, 95) / 100 }):Play()
                task.wait(period)

                ts:Create(newBeforeEffect, TweenInfo.new(length - period), { ImageTransparency = 1 }):Play()
                task.delay(length - period, function() newBeforeEffect:Destroy() end)
            end)
        end)
    end
end

_binder.Subscribe("UpdateConcussion", function(degree, length)
    if degree == concussionLevel then concussionCumulated += length else concussionCumulated = length end
    concussionLevel = degree

    if soundsConnect then soundsConnect:Disconnect() end
    if currentConcussionTask then task.cancel(currentConcussionTask) end

    if degree == "Major" then
        currentConcussionTask = task.spawn(function()
            local concussionBlur = ls:FindFirstChild("ConcussionBlur") or Instance.new("BlurEffect", ls)
            concussionBlur.Name = "ConcussionBlur"
            concussionBlur.Size = 4
            concussionBlur.Enabled = true

            local concussionBloom = ls:FindFirstChild("ConcussionBloom") or Instance.new("BloomEffect", ls)
            concussionBloom.Name = "ConcussionBloom"
            concussionBloom.Intensity = 1.2
            concussionBloom.Size = 0.5
            concussionBloom.Threshold = 1

            ts:Create(concussionBlur, TweenInfo.new(0.8), { Size = 12 }):Play()
            task.delay(2.7, function()
                ts:Create(concussionBlur, TweenInfo.new(concussionCumulated), { Size = 0 }):Play()
                ts:Create(concussionBloom, TweenInfo.new(concussionCumulated), { Intensity = 0, Size = 0 }):Play()
                task.wait(concussionCumulated)
                concussionBlur:Destroy()
                concussionBloom:Destroy()
            end)

            task.spawn(function() updateBeforeEffect(length, 3) end)

            local tinnitusSetIn = rs.Sounds.Ambient.TinnitusSetIn:Clone()
            tinnitusSetIn.Parent = plr.Character.Head

            tinnitusSetIn.Volume = 0
            tinnitusSetIn:Play()

            ts:Create(sns.Effects, TweenInfo.new(1.2), { Volume = 0.02 }):Play()
            ts:Create(tinnitusSetIn, TweenInfo.new(0.6), { Volume = 0.4 }):Play()

            task.delay(0.2, function()
                for _, v in ipairs(workspace:GetDescendants()) do
                    if not v:IsA("Sound") then continue end
                    if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

                    local effect = Instance.new("CompressorSoundEffect", v)
                    effect.Name = "ExhaustionCompression"
                    effect.Attack = 0
                    effect.GainMakeup = 0
                    effect.Priority = 10
                    effect.Release = 0
                    effect.Threshold = 0

                    ts:Create(effect, TweenInfo.new(1.6), {
                        Attack = 0.24,
                        GainMakeup = -7,
                        Release = 0.2,
                        Threshold = -27
                    }):Play()

                    affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
                end

                soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
                    if not child:IsA("Sound") then return end

                    local effect = Instance.new("CompressorSoundEffect", child)
                    effect.Name = "ExplosionCompression"
                    effect.Attack = 0.5
                    effect.GainMakeup = -7
                    effect.Priority = 10
                    effect.Release = 0.2
                    effect.Threshold = -12

                    affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
                end)

                heartbeatSound:Play(plr.Character.Head, 2.4)
            end)

            local sfx = rs.Sounds.Ambient.TinnitusShort:Clone()
            sfx.Parent = plr.Character.Head

            task.delay(7, function()
                sfx.Volume = 0
                sfx:Play()

                ts:Create(sfx, TweenInfo.new(0.6), { Volume = 0.35 }):Play()
                task.delay(2.5, function()
                    ts:Create(tinnitusSetIn, TweenInfo.new(1.5), { Volume = 0 }):Play()
                end)

                task.wait(2.5)

                local anotherTinnitus = rs.Sounds.Ambient.Tinnitus:Clone()
                anotherTinnitus.Parent = plr.Character.Head

                anotherTinnitus.Volume = 0
                ts:Create(anotherTinnitus, TweenInfo.new(2), { Volume = 0.4 }):Play()

                anotherTinnitus:Play()

                task.delay(concussionCumulated - 5, function()
                    ts:Create(anotherTinnitus, TweenInfo.new(4), { Volume = 0 }):Play()
                    task.wait(4)
                    anotherTinnitus:Destroy()
                end)

                task.wait(2.8)
                while anotherTinnitus.Playing do
                    if anotherTinnitus.TimePosition >= anotherTinnitus.TimeLength - 4 then break end
                    local curVolume = anotherTinnitus.Volume
                    local targetVolume = math.random(20, 60) / 100

                    local time = math.abs(targetVolume - curVolume) * 5

                    ts:Create(anotherTinnitus, TweenInfo.new(time), { Volume = targetVolume }):Play()
                    task.wait(math.random(500, 1200) / 1000)
                end
            end)

            task.delay(concussionCumulated, function()
                task.delay(4.5, function()
                    ts:Create(sfx, TweenInfo.new(1.5), { Volume = 0 }):Play()
                    ts:Create(sns.Effects, TweenInfo.new(2), { Volume = 0.5 }):Play()

                    soundsConnect:Disconnect()

                    for sound, connect in pairs(affectedSounds) do
                        if connect then connect:Disconnect() end

                        local effect = sound:FindFirstChild("ExplosionCompression")
                        if not effect then
                            affectedSounds[sound] = nil
                            continue
                        end

                        ts:Create(effect, TweenInfo.new(1.8), {
                            Attack = 0,
                            GainMakeup = 0,
                            Release = 0,
                            Threshold = 0
                        }):Play()

                        task.delay(1.8, function()
                            effect:Destroy()
                            affectedSounds[sound] = nil
                        end)
                    end

                    heartbeatSound:Pause(8)
                end)
            end)

            tinnitusSetIn.Played:Once(function() tinnitusSetIn:Destroy() end)
            sfx.Played:Once(function() sfx:Destroy() end)

            _camera.AllowBaseCameraMovement = false
            _camera.AllowCharacterMovement = false
            _camera.AnimationTurningAngle = 500
            _camera.TurningAngle = 500
            _camera.TakeOwnership("ConcussionAnimation")
            _camera.MaxRotationSpeed = math.rad(60)
            camera.CameraType = Enum.CameraType.Scriptable

            local relation = plr.Character.Head.CFrame:ToObjectSpace(camera.CFrame)
            rns:BindToRenderStep("ConcussionCameraAnimation", Enum.RenderPriority.Camera.Value, function()
                camera.CFrame = camera.CFrame:Lerp(plr.Character.Head.CFrame:ToWorldSpace(relation), 0.25)
            end)

            local anotherShakeInst = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
                camera.CFrame = camera.CFrame * cfShake
            end)

            anotherShakeInst:Start()
            anotherShakeInst:ShakeOnce(5, 10, 0, 0.75, Vector3.new(0.25, 0.25, 0.25), Vector3.new(1, 1, 4))
        end)

        task.delay(4.2, function()
            _camera.AnimationTurningAngle = 1.4
            _camera.TurningAngle = 0.37
            _camera.MaxRotationSpeed = math.rad(500)
            _camera.GiveUpOwnership(camera.CFrame)

            rns:UnbindFromRenderStep("ConcussionCameraAnimation")
        end)

    elseif degree == "Medium" then
        currentConcussionTask = task.spawn(function()
            local concussionBlur = ls:FindFirstChild("ConcussionBlur") or Instance.new("BlurEffect", ls)
            concussionBlur.Name = "ConcussionBlur"
            concussionBlur.Size = 2
            concussionBlur.Enabled = true

            local concussionBloom = ls:FindFirstChild("ConcussionBloom") or Instance.new("BloomEffect", ls)
            concussionBloom.Name = "ConcussionBloom"
            concussionBloom.Intensity = 1.2
            concussionBloom.Size = 0.5
            concussionBloom.Threshold = 1

            ts:Create(concussionBlur, TweenInfo.new(0.8), { Size = 12 }):Play()
            task.delay(1.8, function()
                ts:Create(concussionBlur, TweenInfo.new(concussionCumulated), { Size = 0 }):Play()
                ts:Create(concussionBloom, TweenInfo.new(concussionCumulated), { Intensity = 0, Size = 0 }):Play()
                task.wait(concussionCumulated)
                concussionBlur:Destroy()
                concussionBloom:Destroy()
            end)

            task.spawn(function() updateBeforeEffect(length, 2) end)

            local tinnitusSetIn = rs.Sounds.Ambient.TinnitusSetIn:Clone()
            tinnitusSetIn.Parent = plr.Character.Head

            tinnitusSetIn.Volume = 0
            tinnitusSetIn:Play()

            ts:Create(sns.Effects, TweenInfo.new(1.2), { Volume = 0.1 }):Play()
            ts:Create(tinnitusSetIn, TweenInfo.new(0.6), { Volume = 0.4 }):Play()

            task.delay(0.2, function()
                for _, v in ipairs(workspace:GetDescendants()) do
                    if not v:IsA("Sound") then continue end
                    if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

                    local effect = Instance.new("CompressorSoundEffect", v)
                    effect.Name = "ExhaustionCompression"
                    effect.Attack = 0
                    effect.GainMakeup = 0
                    effect.Priority = 10
                    effect.Release = 0
                    effect.Threshold = 0

                    ts:Create(effect, TweenInfo.new(1.6), {
                        Attack = 0.24,
                        GainMakeup = -7,
                        Release = 0.2,
                        Threshold = -27
                    }):Play()

                    affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
                end

                soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
                    if not child:IsA("Sound") then return end

                    local effect = Instance.new("CompressorSoundEffect", child)
                    effect.Name = "ExplosionCompression"
                    effect.Attack = 0.24
                    effect.GainMakeup = -7
                    effect.Priority = 10
                    effect.Release = 0.2
                    effect.Threshold = -27

                    affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
                end)

                heartbeatSound:Play(plr.Character.Head, 2.4)
            end)

            local sfx = rs.Sounds.Ambient.TinnitusShort:Clone()
            sfx.Parent = plr.Character.Head

            task.delay(7, function()
                sfx.Volume = 0
                sfx:Play()

                ts:Create(sfx, TweenInfo.new(0.6), { Volume = 0.35 }):Play()
                task.delay(2.5, function()
                    ts:Create(tinnitusSetIn, TweenInfo.new(1.5), { Volume = 0 }):Play()
                end)
                task.delay(concussionCumulated - 7, function()
                    ts:Create(sfx, TweenInfo.new(1.5), { Volume = 0 }):Play()
                    ts:Create(sns.Effects, TweenInfo.new(2), { Volume = 0.5 }):Play()

                    soundsConnect:Disconnect()

                    for sound, connect in pairs(affectedSounds) do
                        if connect then connect:Disconnect() end

                        local effect = sound:FindFirstChild("ExplosionCompression")
                        if not effect then
                            affectedSounds[sound] = nil
                            continue
                        end

                        ts:Create(effect, TweenInfo.new(1.8), {
                            Attack = 0,
                            GainMakeup = 0,
                            Release = 0,
                            Threshold = 0
                        }):Play()

                        task.delay(1.8, function()
                            effect:Destroy()
                            affectedSounds[sound] = nil
                        end)
                    end

                    heartbeatSound:Pause(8)
                end)
            end)

            tinnitusSetIn.Played:Once(function() tinnitusSetIn:Destroy() end)
            sfx.Played:Once(function() sfx:Destroy() end)
        end)
    else
        currentConcussionTask = task.spawn(function()
            local tinnitusSetIn = rs.Sounds.Ambient.TinnitusSetIn:Clone()
            tinnitusSetIn.Parent = plr.Character.Head

            tinnitusSetIn.Volume = 0
            tinnitusSetIn:Play()

            ts:Create(sns.Effects, TweenInfo.new(1.2), { Volume = 0.35 }):Play()
            ts:Create(tinnitusSetIn, TweenInfo.new(0.6), { Volume = 0.2 }):Play()

            task.delay(0.2, function()
                for _, v in ipairs(workspace:GetDescendants()) do
                    if not v:IsA("Sound") then continue end
                    if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

                    local effect = Instance.new("CompressorSoundEffect", v)
                    effect.Name = "ExhaustionCompression"
                    effect.Attack = 0.24
                    effect.GainMakeup = -7
                    effect.Priority = 10
                    effect.Release = 0.2
                    effect.Threshold = -27

                    ts:Create(effect, TweenInfo.new(1.6), {
                        Attack = 0.24,
                        GainMakeup = -7,
                        Release = 0.2,
                        Threshold = -27
                    }):Play()

                    affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
                end

                soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
                    if not child:IsA("Sound") then return end

                    local effect = Instance.new("CompressorSoundEffect", child)
                    effect.Name = "ExplosionCompression"
                    effect.Attack = 0.24
                    effect.GainMakeup = -7
                    effect.Priority = 10
                    effect.Release = 0.2
                    effect.Threshold = -27

                    affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
                end)

                heartbeatSound:Play(plr.Character.Head, 2.4)
            end)
            task.delay(concussionCumulated, function()
                task.delay(2.5, function()
                    ts:Create(tinnitusSetIn, TweenInfo.new(1.5), { Volume = 0 }):Play()
                end)
                task.delay(3.5, function()
                    ts:Create(sns.Effects, TweenInfo.new(2), { Volume = 0.5 }):Play()

                    soundsConnect:Disconnect()

                    for sound, connect in pairs(affectedSounds) do
                        if connect then connect:Disconnect() end

                        local effect = sound:FindFirstChild("ExplosionCompression")
                        if not effect then
                            affectedSounds[sound] = nil
                            continue
                        end

                        ts:Create(effect, TweenInfo.new(1.8), {
                            Attack = 0,
                            GainMakeup = 0,
                            Release = 0,
                            Threshold = 0
                        }):Play()

                        task.delay(1.8, function()
                            effect:Destroy()
                            affectedSounds[sound] = nil
                        end)
                    end

                    heartbeatSound:Pause(8)
                end)
            end)

            tinnitusSetIn.Played:Once(function() tinnitusSetIn:Destroy() end)
        end)
    end
end, true)

_binder.Subscribe("GunConcussion", function(distance)
    local duration = math.min(80 / distance, 4)
    if concussionCumulated + duration >= 20 then
        _binder.tellSomethingBindable("UpdateConcussion", "Medium", (concussionCumulated + duration) / 2)
    else
        task.wait(4)
        _binder.tellSomethingBindable("UpdateConcussion", "Minor", duration)
    end
end)