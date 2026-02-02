local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local cs = game:GetService("CollectionService")
local ls = game:GetService("Lighting")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local player = pls.LocalPlayer

local _animlist = require(rs.Animations)
local _anim = require(rs.VisualEffects.AnimatingModule)

local _actions = require(rs.ActionChecker)
local _shake = require(rs.VisualEffects.CameraShake)

local camera = workspace.CurrentCamera

local colorCorrection = Instance.new("ColorCorrectionEffect")
colorCorrection.Brightness = -0.8
colorCorrection.Contrast = 100
colorCorrection.Saturation = -0.2
colorCorrection.Parent = ls

local part = Instance.new("Part")
part.Name = "ContrastPart"
part.Size = Vector3.new(49.15, 32.2, 0.001)
part.Transparency = 1
part.Anchored = true
part.CanCollide = false
part.CastShadow = false
part.CanQuery = false
part.Parent = camera

local surfaceGui = Instance.new("SurfaceGui")
surfaceGui.Face = Enum.NormalId.Back
surfaceGui.LightInfluence = 0
surfaceGui.Adornee = part
surfaceGui.Parent = part
surfaceGui.ZOffset = math.huge

local frame = Instance.new("Frame")
frame.BackgroundColor3 = Color3.fromRGB(128, 128, 128)
frame.BackgroundTransparency = 0.02
frame.Size = UDim2.fromScale(1, 1)
frame.Parent = surfaceGui

local gui = player.PlayerGui
local afterimagesUi = gui:WaitForChild("AfterImages")

local function updatePartSize()
    local viewportSize = camera.ViewportSize
    part.Size = Vector3.new(viewportSize.X / 100, viewportSize.Y / 100, 0.001)
end

task.spawn(function()
    while true do
        local currentLsFogStart = ls.FogStart
        local targetOne = math.clamp(currentLsFogStart + math.random(-30, 30), 0, 75)

        local diff = math.abs(targetOne - currentLsFogStart)
        local waitTime = diff * 0.5

        ts:Create(ls, TweenInfo.new(waitTime), { FogStart = targetOne }):Play()
        task.wait(waitTime)
    end
end)

local randomBlur = Instance.new("BlurEffect", ls)
randomBlur.Enabled = true

local volumetricLightFragmentsAmount = 80
local volumetricLightFragments = {}

local afterImages = {}

print("Preloading ".. volumetricLightFragmentsAmount.. " volumetric light fragments.")

for i = 1, volumetricLightFragmentsAmount do
    local fragment = rs.Effects.VolumetricLightFragment:Clone()
    fragment.Parent = camera

    fragment.Plunge.Size = Vector3.new(32, 1, 1)
    fragment.Source.Size = Vector3.new(32, 1, 1)

    fragment.Effect.Transparency = NumberSequence.new(math.lerp(0.977, 0.973, i / volumetricLightFragmentsAmount))

    table.insert(volumetricLightFragments, fragment)
end

local dustSpawner = rs.Effects.DustSpawner:Clone()
dustSpawner.Parent = workspace

local lightSurfacesTracked = {}
-- TODO: when map manager is implemented, make it grab a preloaded list of these from the map manager, of course

local eyesHurtTime = 0
local eyesHurtingTimer = 0
local blindedAnimation

local afterimageUpdateTime = os.clock()
local afterimageUpdateRate = 1/60

rns.PreRender:Connect(function(deltaTime)
    updatePartSize()

    dustSpawner.Position = camera.CFrame.Position

    part.CFrame = camera.CFrame * CFrame.new(0, 0, -0.101)
    colorCorrection.Brightness = math.random(798, 802) / -1000
    randomBlur.Size = math.random(-6, 6)

    local params = RaycastParams.new()
    params.CollisionGroup = "Light"
    params.RespectCanCollide = true
    params.FilterDescendantsInstances = {player.Character}
    params.FilterType = Enum.RaycastFilterType.Exclude

    for i, v in ipairs(volumetricLightFragments) do
        v.Plunge.Position = Vector3.new(v.PrimaryPart.Position.X, v.PrimaryPart.Position.Y - 100, v.PrimaryPart.Position.Z)
        v.Source.Position = Vector3.new(v.PrimaryPart.Position.X, v.PrimaryPart.Position.Y + 100, v.PrimaryPart.Position.Z)

        local cframe
        if i > 10 then
            cframe = camera.CFrame + camera.CFrame.LookVector * (i + 6)
        else
            cframe = camera.CFrame + camera.CFrame.LookVector * (i * 0.5 + 1)
        end

        v.PrimaryPart.CFrame = cframe

        v.Plunge.Rotation = v.PrimaryPart.Rotation
        v.Source.Rotation = v.PrimaryPart.Rotation
    end

    table.clear(lightSurfacesTracked)
    for _, v in ipairs(cs:GetTagged("LightSurface")) do
        local distance = (camera.CFrame.Position - v.Parent.Position).Magnitude
        if distance < 100 then lightSurfacesTracked[#lightSurfacesTracked+1] = v else v.Enabled = false end
    end

    local eyesHurt = false
    for i, v in ipairs(lightSurfacesTracked) do
        if v.Parent == nil then lightSurfacesTracked[i] = nil continue end

        local targetPos = v.Parent.Position
        local formula = (targetPos - camera.CFrame.Position).Unit * 100

        local rayParams = RaycastParams.new()
        rayParams.FilterDescendantsInstances = {}
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        local unit = ((v.Parent.Position - camera.CFrame.Position) * Vector3.new(1, 0, 1)).Unit
        local lookVector = camera.CFrame.LookVector * Vector3.new(1, 0, 1)

        local raycast = workspace:Raycast(camera.CFrame.Position, formula, rayParams)
        if not raycast.Instance then continue end

        for _, vv in ipairs(v:GetChildren()) do
            vv.Size = UDim2.fromScale(math.clamp(3 * lookVector:Dot(unit), 0.4, 5.4), math.clamp(3 * lookVector:Dot(unit), 0.4, 4))
            vv.Rotation = -54 + 45 * lookVector:Dot(unit)

            if vv.Rotation > -12 then
                if raycast.Instance == v.Parent and raycast.Distance <= 27 then eyesHurt = true end
                if eyesHurtingTimer >= 3 and not afterImages[vv] then
                    local uiPosition = camera:WorldToScreenPoint(v.Parent.Position)
                    local afterImage = vv:Clone()
                    afterImage.Parent = afterimagesUi

                    afterImage.ImageColor3 = Color3.fromRGB(17, 17, 17)
                    afterImage.ImageTransparency = 1

                    ts:Create(afterImage, TweenInfo.new(20), { ImageTransparency = 0.97 }):Play()
                    task.delay(20, function()
                        ts:Create(afterImage, TweenInfo.new(20), { ImageTransparency = 1 }):Play()
                        task.wait(20)
                        afterImages[vv] = nil
                        afterImage:Destroy()
                    end)

                    afterImage.Size = UDim2.fromOffset(vv.AbsoluteSize.X, vv.AbsoluteSize.Y)
                    afterImage.Position = UDim2.fromOffset(uiPosition.X, uiPosition.Y)

                    afterImage:AddTag("WoobleBobble")
                    afterImages[vv] = { afterImage, uiPosition }
                end
            end
        end

        if os.clock() > afterimageUpdateTime then
            afterimageUpdateTime = os.clock() + afterimageUpdateRate
            for _, vv in pairs(afterImages) do
                vv[1]:SetAttribute("BasePosition", UDim2.fromOffset(
                    vv[2].X + math.random(-3, 3),
                    vv[2].Y + math.random(-3, 3)))
            end
        end

        if raycast.Instance == v.Parent then
            v.Enabled = true
            for _, vv in pairs(v:GetChildren()) do
                if vv:IsA("ImageLabel") then
                    ts:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 0.1 }):Play()
                end
            end
        else
            for _, vv in pairs(v:GetChildren()) do
                if vv.ImageTransparency == 1 then v.Enabled = false break end
                if vv:IsA("ImageLabel") then
                    ts:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                end
            end
        end
    end

    if eyesHurt then
        eyesHurtingTimer += deltaTime
        ts:Create(ls.BlindnessColorCorrect, TweenInfo.new(3), { Contrast = -20 - math.clamp(eyesHurtingTimer * 2, 1, 10) }):Play()
        ts:Create(ls.BlindnessBloom, TweenInfo.new(3), { Intensity = 20 + eyesHurtingTimer, Size = 20 + eyesHurtingTimer, Threshold = 0.27 }):Play()
        ts:Create(ls.BlindnessBlur, TweenInfo.new(3), { Size = 5 }):Play()

        if eyesHurtTime == 0 then ts:Create(ls.DarknessEffect, TweenInfo.new(3), { Brightness = 0.07, Saturation = 0.4, Contrast = 2 }):Play() end

        if eyesHurtingTimer >= 3 then
            if not blindedAnimation and player.Character then
                blindedAnimation = _anim.new(_animlist.GetAnimation("Blinded"), player.Character.Humanoid.Animator, {
                    eventCallback = _anim.AnimationEvents.Stopped,
                    responseCallback = function()
                        _actions.RemoveBlock(player, "AimingAnimationLeft")

                        task.wait(2)
                        blindedAnimation = nil
                    end,
                    priority = Enum.AnimationPriority.Action3
                })

                local shakeInst = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
                    camera.CFrame = camera.CFrame * cfShake
                end)

                shakeInst:Start()
                shakeInst:ShakeOnce(1, 0.25, 0.2, 1.8, Vector3.new(0, 0, 0), Vector3.new(2, 1, 1))

                blindedAnimation:Play(0.45)
                _actions.AddBlock(player, "AimingAnimationLeft", 0, "CLIENT", false)
            end
        end
    else
        if eyesHurtTime == 0 then
            eyesHurtTime = eyesHurtingTimer
            task.delay(eyesHurtTime, function() eyesHurtTime = 0 end)
        end

        ts:Create(ls.BlindnessColorCorrect, TweenInfo.new(math.clamp(eyesHurtTime * 4, 0.8, 30)), { Contrast = 0 }):Play()
        ts:Create(ls.BlindnessBloom, TweenInfo.new(math.clamp(eyesHurtTime * 4, 0.8, 30)), { Intensity = 0, Size = 0, Threshold = 0.4 }):Play()
        ts:Create(ls.BlindnessBlur, TweenInfo.new(math.clamp(eyesHurtTime * 4, 0.8, 30)), { Size = 0 }):Play()

        if eyesHurtTime ~= 0 then
            ts:Create(ls.DarknessEffect, TweenInfo.new(2), { Brightness = -0.4, Saturation = -0.4 }):Play()
        else
            ts:Create(ls.DarknessEffect, TweenInfo.new(7), { Brightness = -0.2, Saturation = 0, Contrast = 0 }):Play()
        end

        eyesHurtingTimer = 0
    end
end)