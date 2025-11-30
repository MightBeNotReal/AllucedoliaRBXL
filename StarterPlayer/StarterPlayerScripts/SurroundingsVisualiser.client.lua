local rns = game:GetService("RunService")
local cs = game:GetService("CollectionService")
local ls = game:GetService("Lighting")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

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

rns.PreRender:Connect(function()
    updatePartSize()

    part.CFrame = camera.CFrame * CFrame.new(0, 0, -0.101)
    colorCorrection.Brightness = math.random(798, 802) / -1000
    randomBlur.Size = math.random(-6, 6)
end)

local dustSpawner = rs.Effects.DustSpawner:Clone()
dustSpawner.Parent = workspace

local volumetricLight = rs.Effects.VolumetricLight:Clone()
volumetricLight.Parent = camera

local wallsTracked = {}
local wallAnimations = {}
local lightSurfacesTracked = {}
-- TODO: when map manager is implemented, make it grab a preloaded list of these from the map manager, of course

rns.RenderStepped:Connect(function()
    dustSpawner.Position = camera.CFrame.Position
    volumetricLight:PivotTo(camera.CFrame)

    table.clear(lightSurfacesTracked)
    for _, v in ipairs(cs:GetTagged("LightSurface")) do
        local distance = (camera.CFrame.Position - v.Parent.Position).Magnitude
        if distance < 100 then lightSurfacesTracked[#lightSurfacesTracked+1] = v else v.Enabled = false end
    end

    for v, _ in pairs(wallsTracked) do
        local distance = (camera.CFrame.Position - v.Position).Magnitude
        if distance >= 50 then
            wallsTracked[v] = nil
            if wallAnimations[v] then
                wallAnimations[v].running = false
                if wallAnimations[v].tween then wallAnimations[v].tween:Cancel() end
            end
            ts:Create(v, TweenInfo.new(7), { Position = v:GetAttribute("BasePosition") }):Play()
        end
    end

    for _, v in ipairs(cs:GetTagged("Wall")) do
        local distance = (camera.CFrame.Position - v.Position).Magnitude
        if not v:GetAttribute("BasePosition") then v:SetAttribute("BasePosition", v.Position) end

        if distance < 50 then wallsTracked[v] = true end
    end

    for v, _ in pairs(wallsTracked) do
        if not wallAnimations[v] then
            wallAnimations[v] = {running = true, tween = nil}
            task.spawn(function()
                local originalPos = v:GetAttribute("BasePosition")
                local originalSize = v.Size
                while wallAnimations[v] and wallAnimations[v].running and wallsTracked[v] do
                    local dir = (originalPos - camera.CFrame.Position).Unit
                    local distance = 1

                    local outwardPos = originalPos + dir * distance
                    local inwardPos = originalPos
                    local outwardSize = originalSize + dir * distance * 2
                    local inwardSize = originalSize

                    local tweenOut = ts:Create(v, TweenInfo.new(20, Enum.EasingStyle.Back), {Position = outwardPos, Size = outwardSize})
                    wallAnimations[v].tween = tweenOut
                    tweenOut:Play()
                    tweenOut.Completed:Wait()

                    if not (wallAnimations[v] and wallAnimations[v].running and wallsTracked[v]) then break end

                    local tweenIn = ts:Create(v, TweenInfo.new(20, Enum.EasingStyle.Back), {Position = inwardPos, Size = inwardSize})
                    wallAnimations[v].tween = tweenIn
                    tweenIn:Play()
                    tweenIn.Completed:Wait()
                end
                wallAnimations[v] = nil
            end)
        end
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
                if raycast.Instance == v.Parent and raycast.Distance <= 20 then eyesHurt = true end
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
            task.spawn(function()
                for _, vv in pairs(v:GetChildren()) do
                    if vv:IsA("ImageLabel") then
                        ts:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                    end
                end

                task.wait(0.4)
                v.Enabled = false
            end)
        end
    end

    if eyesHurt then
        ts:Create(ls.OwOwMyFlashy, TweenInfo.new(0.6, Enum.EasingStyle.Exponential), { Contrast = -30 }):Play()
    else
        ts:Create(ls.OwOwMyFlashy, TweenInfo.new(0.6, Enum.EasingStyle.Exponential), { Contrast = 0 }):Play()
    end
end)