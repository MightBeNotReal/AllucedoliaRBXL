local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local cs = game:GetService("CollectionService")
local ls = game:GetService("Lighting")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local gs = game:GetService("GuiService")

local player = pls.LocalPlayer

local _animlist = require(rs.Animations)
local _anim = require(rs.VisualEffects.AnimatingModule)

local _actions = require(rs.ActionChecker)
local _shake = require(rs.VisualEffects.CameraShake)

local _mapComp = require(rs.MapModule)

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
local onScreenReflections = gui:WaitForChild("OnScreenReflections")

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

    fragment.Effect.Width0 = math.lerp(200, 50, i / volumetricLightFragmentsAmount)
    fragment.Effect.Width1 = math.lerp(200, 50, i / volumetricLightFragmentsAmount)
    fragment.Effect.Transparency = NumberSequence.new(math.lerp(0.98, 0.97, i / volumetricLightFragmentsAmount))

    table.insert(volumetricLightFragments, fragment)
end

local dustSpawner = rs.Effects.DustSpawner:Clone()
dustSpawner.Parent = workspace

local fogSpawner = rs.Effects.FogEmitter:Clone()
fogSpawner.Parent = workspace

local lightSurfacesTracked = {}
local trackedReflectiveSurfaces = {}

local fullLightDecal = "rbxassetid://15049808173"
local halfLightDecal = "rbxassetid://4086700118"

local onScreenReflection = "rbxassetid://5538771868"
local smallerReflection = "rbxassetid://6673021984"

local additionalLightDecals = {
    "rbxassetid://1847258023",
    "rbxassetid://4662388553"
}

local additionalEffectsAmount = {
    [0.5] = 1,
    [0.7] = 2,
    [0.85] = 3,
    [0.95] = 4
}

local eyesHurtTime = 0
local eyesHurtingTimer = 0
local blindedAnimation

local afterimageUpdateTime = os.clock()
local afterimageUpdateRate = 1/60

local function createReflectiveSurface(originalPart)
    local reflectionDirString = originalPart:GetAttribute("ReflectionDirection")
    local faceNormalId = Enum.NormalId[reflectionDirString]

    local thickness = 0.001
    local gap = -0.002
    local reduceAmount = gap + thickness

    local originalSize = originalPart.Size
    local originalCFrame = originalPart.CFrame
    local halfSize = originalSize / 2

    local normalVector = Vector3.FromNormalId(faceNormalId)
    local absNormal = Vector3.new(math.abs(normalVector.X), math.abs(normalVector.Y), math.abs(normalVector.Z))

    local halfAlongNormal = absNormal.X * halfSize.X + absNormal.Y * halfSize.Y + absNormal.Z * halfSize.Z

    local surfaceSize = Vector3.new(
        absNormal.X > 0.5 and thickness or originalSize.X,
        absNormal.Y > 0.5 and thickness or originalSize.Y,
        absNormal.Z > 0.5 and thickness or originalSize.Z
    )

    local surfaceCenterOffset = normalVector * (halfAlongNormal - gap - thickness / 2)
    local surfaceCFrame = originalCFrame * CFrame.new(surfaceCenterOffset)

    local surfacePart = Instance.new("Part", originalPart)
    surfacePart.Size = surfaceSize
    surfacePart.Name = "ReflectionPart"
    surfacePart.CFrame = surfaceCFrame
    surfacePart.Anchored = true
    surfacePart.CanCollide = false
    surfacePart.CanTouch = false
    surfacePart.CanQuery = false
    surfacePart.AudioCanCollide = false
    surfacePart.CastShadow = false
    surfacePart.EnableFluidForces = false
    surfacePart.Material = Enum.Material.Glass
    surfacePart.Transparency = originalPart:GetAttribute("ReflectionStrength")

    surfacePart:SetAttribute("ReflectiveSurface", reflectionDirString)

    Instance.new("Highlight", surfacePart).Enabled = false

    local newOriginalSize = originalSize - absNormal * reduceAmount
    local newOriginalCFrame = originalCFrame * CFrame.new(-normalVector * (reduceAmount / 2))

    originalPart.Size = newOriginalSize
    originalPart.CFrame = newOriginalCFrame

    return surfacePart
end

local function killReflection(reflectionSurface)
    if reflectionSurface:FindFirstChild("ReflectionPart") then
        table.remove(trackedReflectiveSurfaces, table.find(trackedReflectiveSurfaces, reflectionSurface.ReflectionPart))
        reflectionSurface.ReflectionPart:Destroy()
    end
end

local wasPresent = false

local lastRecordedRoom = "NONE"

local colParams = RaycastParams.new()
colParams.RespectCanCollide = true
colParams.FilterType = Enum.RaycastFilterType.Exclude

local params = RaycastParams.new()
params.CollisionGroup = "Light"
params.RespectCanCollide = true
params.FilterType = Enum.RaycastFilterType.Exclude

local rayParams = RaycastParams.new()
rayParams.FilterDescendantsInstances = {}
rayParams.FilterType = Enum.RaycastFilterType.Exclude

rns.RenderStepped:Connect(function(deltaTime)
    updatePartSize()

    dustSpawner.Position = camera.CFrame.Position

    colParams.FilterDescendantsInstances = {player.Character}
    local raycast = workspace:Raycast(camera.CFrame.Position, Vector3.new(0, -10, 0), colParams)
    if raycast then fogSpawner.Position = raycast.Position end

    part.CFrame = camera.CFrame * CFrame.new(0, 0, -0.101)
    colorCorrection.Brightness = math.random(798, 802) / -1000
    randomBlur.Size = math.random(-4, 4)

    if _mapComp.CurrentRoom ~= lastRecordedRoom then
        for i, v in ipairs(lightSurfacesTracked) do
            if not table.find(_mapComp.GetCurrentLightSurfaces(), v) then
                v.Enabled = false
                table.remove(lightSurfacesTracked, i)

                local attachment = v.Parent
                local volumetric = attachment:FindFirstChild("VolumetricPart")
                if volumetric then volumetric:Destroy() end
            end
        end

        for _, v in ipairs(_mapComp.GetCurrentLightSurfaces()) do
            if not table.find(lightSurfacesTracked, v) then
                table.insert(lightSurfacesTracked, v)

                if v.Parent.Parent.Name ~= "LightAttach" then
                    local attachment = v.Parent
                    local volumetric = rs.Effects.VolumetricPart:Clone()
                    volumetric.Transparency = 0.999
                    volumetric.Color = Color3.fromRGB(255, 255, 255)
                    volumetric.Anchored = true

                    local attachmentCFrame = attachment.CFrame
                    local pos = attachmentCFrame.Position + attachmentCFrame.LookVector * volumetric.Size.X / 2.5

                    volumetric.CFrame = CFrame.new(pos, pos + attachmentCFrame.LookVector) * CFrame.Angles(0, math.rad(90), 0)
                    volumetric.Parent = attachment
                end
            end
        end

        for i, v in ipairs(trackedReflectiveSurfaces) do
            if not table.find(_mapComp.GetCurrentReflections(), v.Parent) then killReflection(v) table.remove(trackedReflectiveSurfaces, i) end
        end

        for _, v in ipairs(_mapComp.GetCurrentReflections()) do
            if not v:FindFirstChild("ReflectionPart") then createReflectiveSurface(v) end
            if not table.find(trackedReflectiveSurfaces, v.ReflectionPart) then table.insert(trackedReflectiveSurfaces, v.ReflectionPart) end
        end
        lastRecordedRoom = _mapComp.CurrentRoom
    end

    task.spawn(function()
        for i, v in ipairs(volumetricLightFragments) do
            v.Plunge.Position = Vector3.new(v.PrimaryPart.Position.X, v.PrimaryPart.Position.Y - 100, v.PrimaryPart.Position.Z)
            v.Source.Position = Vector3.new(v.PrimaryPart.Position.X, v.PrimaryPart.Position.Y + 100, v.PrimaryPart.Position.Z)

            local cframe
            if i > 10 then
                cframe = camera.CFrame + camera.CFrame.LookVector * (i * 1 + 5)
            else
                cframe = camera.CFrame + camera.CFrame.LookVector * (i * 0.25 + 0.5)
            end

            v.PrimaryPart.CFrame = cframe

            v.Plunge.Rotation = v.PrimaryPart.Rotation
            v.Source.Rotation = v.PrimaryPart.Rotation
        end
    end)

    task.spawn(function()
        for _, v in ipairs(trackedReflectiveSurfaces) do
            local reflectionDirString = v:GetAttribute("ReflectiveSurface")
            local faceNormalId = Enum.NormalId[reflectionDirString]

            local originalTransparency = v:GetAttribute("OriginalTransparency")
            if not originalTransparency then
                originalTransparency = v.Transparency
                v:SetAttribute("OriginalTransparency", originalTransparency)
            end

            local partPos = v.Position
            local toCam = camera.CFrame.Position - partPos
            toCam = Vector3.new(toCam.X, 0, toCam.Z)

            if toCam.Magnitude < 0.001 then continue end

            local localNormal = Vector3.FromNormalId(faceNormalId)
            local worldNormal = v.CFrame:VectorToWorldSpace(localNormal)

            local alignment = math.clamp((-camera.CFrame.LookVector):Dot(worldNormal), 0, 1)
            alignment = alignment ^ 1

            local boostedTransparency = math.clamp(originalTransparency * 1.35, 0, 1)
            local lerpedTransparency = originalTransparency + (boostedTransparency - originalTransparency) * alignment

            v.Transparency = lerpedTransparency
        end
    end)

    task.spawn(function()
        local eyesHurt = false
        for i, v in ipairs(lightSurfacesTracked) do
            if not v.Parent then table.remove(lightSurfacesTracked, i) continue end
            v.ZIndexBehavior = Enum.ZIndexBehavior.Global

            local dist = (v.Parent.Position - camera.CFrame.Position).Magnitude
            if dist > 80 then
                ts:Create(v.Parent.VolumetricPart, TweenInfo.new(0.4), { Transparency = 1 }):Play()
            else
                ts:Create(v.Parent.VolumetricPart, TweenInfo.new(0.6), { Transparency = 0.999 }):Play()
            end

            local targetPos = v.Parent.Position
            local formula = targetPos - camera.CFrame.Position

            local unit = ((v.Parent.Position - camera.CFrame.Position) * Vector3.new(1, 0, 1)).Unit
            local lookVector = camera.CFrame.LookVector * Vector3.new(1, 0, 1)

            local raycast = workspace:Raycast(camera.CFrame.Position, formula, rayParams)
            if not raycast then continue end

            local additionalEffects = v:FindFirstChild("AdditionalEffects") or Instance.new("Folder", v)
            additionalEffects.Name = "AdditionalEffects"

            local dotUnit = lookVector:Dot(unit)

            local effectsAmount = 0
            for ii, vv in pairs(additionalEffectsAmount) do
                if dotUnit >= ii then effectsAmount = vv else break end
            end

            local effectsThemselves = additionalEffects:GetChildren()
            if #effectsThemselves < effectsAmount then
                local effectsToAdd = effectsAmount - #effectsThemselves
                for ii = 1, effectsToAdd do
                    local effect = Instance.new("ImageLabel", additionalEffects)
                    effect.Size = UDim2.fromScale(math.clamp(8 * dotUnit, 0.4, 8), math.clamp(8 * dotUnit, 0.4, 8))
                    effect.AnchorPoint = Vector2.new(0.5, 0.5)
                    effect.Position = UDim2.fromScale(0.5, 0.5)
                    effect.ZIndex = 1

                    effect.Image = additionalLightDecals[math.random(1, #additionalLightDecals)]
                    effect.Name = tostring(#effectsThemselves + ii)
                    effect.BackgroundTransparency = 1
                    effect.ImageTransparency = 1
                    ts:Create(effect, TweenInfo.new(0.8), { ImageTransparency = 0.5 }):Play()

                    effect:SetAttribute("RotationOffset", math.random(-90, 90))
                    effect.Rotation = effect:GetAttribute("RotationOffset") + 180 * dotUnit
                end
            elseif #effectsThemselves > effectsAmount then
                local lastEffect = #effectsThemselves
                repeat
                    ts:Create(effectsThemselves[lastEffect], TweenInfo.new(0.4), { ImageTransparency = 1 }):Play()
                    if effectsThemselves[lastEffect].ImageTransparency == 1 then effectsThemselves[lastEffect]:Destroy() end

                    lastEffect -= 1
                until lastEffect == effectsAmount
            end

            for _, vv in ipairs(additionalEffects:GetChildren()) do
                vv.Size = UDim2.fromScale(math.clamp(8 * dotUnit, 0, 8), math.clamp(8 * dotUnit, 0, 8))
                vv.Rotation = vv:GetAttribute("RotationOffset") + 180 * dotUnit

                if raycast.Instance == v.Parent then
                    if #effectsThemselves == effectsAmount then continue end
                vv.ImageTransparency = math.clamp(dotUnit / 2, 0, 1)
                else
                    ts:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                    if vv.ImageTransparency == 1 then vv:Destroy() end
                end
            end

            local reflectionInstValue = v:FindFirstChild("ReflectionInstance") or Instance.new("ObjectValue", v)
            reflectionInstValue.Name = "ReflectionInstance"

            local imageIcons = v:GetChildren()
            if imageIcons[1].Rotation > -12 and raycast.Instance == v.Parent then
                local uiPosition = camera:WorldToScreenPoint(v.Parent.Position)

                local bigReflect = reflectionInstValue.Value
                if not bigReflect then
                    bigReflect = Instance.new("ImageLabel", onScreenReflections)
                    bigReflect.BackgroundTransparency = 1
                    bigReflect.Image = onScreenReflection

                    bigReflect.AnchorPoint = Vector2.new(0.5, 0.5)

                    reflectionInstValue.Value = bigReflect
                end

                local screenCentre = camera.ViewportSize / 2

                local offsetX = (screenCentre.X - uiPosition.X) * math.clamp(uiPosition.Z, 4, 20) / 2
                local offsetY = (screenCentre.Y - uiPosition.Y) * math.clamp(uiPosition.Z, 4, 20) / 2

                bigReflect.Size = UDim2.fromOffset(imageIcons[1].AbsoluteSize.X / 2, imageIcons[1].AbsoluteSize.Y / 2)
                bigReflect.Position = UDim2.fromOffset(uiPosition.X + offsetX, uiPosition.Y + offsetY)

                bigReflect.ImageTransparency =
                    math.clamp((screenCentre - Vector2.new(bigReflect.Position.X.Offset, bigReflect.Position.Y.Offset)).Magnitude / screenCentre.X, 0.4, 1)

                local smallReflect = bigReflect:FindFirstChild("ChildReflect")
                if not smallReflect then
                    smallReflect = Instance.new("ImageLabel", bigReflect)
                    smallReflect.BackgroundTransparency = 1
                    smallReflect.Image = smallerReflection
                    smallReflect.Name = "ChildReflect"

                    smallReflect.AnchorPoint = Vector2.new(0.5, 0.5)
                end

                smallReflect.Size = UDim2.fromOffset(bigReflect.Size.X.Offset / 1.5, bigReflect.Size.Y.Offset / 1.5)
                smallReflect.Position =UDim2.fromScale(
                    bigReflect.Position.X.Offset / camera.ViewportSize.X,
                    bigReflect.Position.Y.Offset / camera.ViewportSize.Y)

                smallReflect.ImageTransparency = bigReflect.ImageTransparency / 1.5

                if eyesHurtingTimer >= 3 and not afterImages[imageIcons[1]] then
                    local afterImage = imageIcons[1]:Clone()
                    afterImage.Parent = afterimagesUi

                    afterImage.ImageColor3 = Color3.fromRGB(17, 17, 17)
                    afterImage.ImageTransparency = 1

                    ts:Create(afterImage, TweenInfo.new(20), { ImageTransparency = 0.87 }):Play()
                    task.delay(20, function()
                        ts:Create(afterImage, TweenInfo.new(20), { ImageTransparency = 1 }):Play()
                        task.wait(20)
                        afterImages[imageIcons[1]] = nil
                        afterImage:Destroy()
                    end)

                    afterImage.Size = UDim2.fromOffset(imageIcons[1].AbsoluteSize.X, imageIcons[1].AbsoluteSize.Y)
                    afterImage.Position = UDim2.fromOffset(uiPosition.X, uiPosition.Y)

                    afterImage:AddTag("WoobleBobble")
                    afterImages[imageIcons[1]] = { afterImage, uiPosition }
                end
            else
                if reflectionInstValue.Value then
                    reflectionInstValue.Value:Destroy()
                    reflectionInstValue.Value = nil
                end
            end

            for _, vv in ipairs(imageIcons) do
                if not vv:IsA("ImageLabel") then continue end

                vv.Size = UDim2.fromScale(math.clamp(3 * dotUnit, 0.4, 5.4), math.clamp(3 * dotUnit, 0.4, 4))
                vv.Rotation = -54 + 45 * dotUnit
                vv.ZIndex = 2

                if vv.Rotation > -12 then
                    if raycast.Instance == v.Parent and raycast.Distance <= 27 then eyesHurt = true end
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
                    if vv:IsA("ImageLabel") then
                        if vv.ImageTransparency == 1 then v.Enabled = false break end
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
                            if not wasPresent then
                                _actions.RemoveBlock(player, "AimingAnimationLeft")
                            end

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

                    wasPresent = _actions.HasBlock(nil, "AimingAnimationLeft")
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
end)