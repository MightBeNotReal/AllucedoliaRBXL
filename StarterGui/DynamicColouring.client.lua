local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local cs = game:GetService("CollectionService")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local camera = workspace.CurrentCamera

local _light = require(rs.Utilities.LightDetectorModule)
local _map = require(rs.MapModule)

local colours = {
    ["BasicBackground"] = Color3.fromRGB(68, 68, 68),
    ["FillerBackground"] = Color3.fromRGB(44, 76, 124),
    ["FillerColour"] = Color3.fromRGB(70, 95, 222),
    ["PlainWhite"] = Color3.fromRGB(255, 255, 255),
    ["GrayText"] = Color3.fromRGB(170, 170, 170),
}

local darkerUiTheme = Color3.fromRGB(50, 50, 50)
local brighterUiTheme = Color3.fromRGB(255, 255, 255)

local inLightEffect = ls:FindFirstChild("InLightCCE") or Instance.new("ColorCorrectionEffect", ls)
inLightEffect.TintColor = Color3.fromRGB(255, 255, 255)
inLightEffect.Enabled = true
inLightEffect.Name = "InLightCCE"

rns.RenderStepped:Connect(function(dt)
    if _map.CurrentRoom == "NONE" then return end
    local lightDiff = _light.DetectLightAtPoint(camera.CFrame.Position, _map.CurrentRoom)

    local precomputedColours = {}
    for i, v in pairs(colours) do
        if lightDiff.InLight then
            ts:Create(inLightEffect, TweenInfo.new(0.4), { Brightness = 0.12 }):Play()
            ts:Create(ls, TweenInfo.new(0.4), { Ambient = Color3.fromRGB(0, 0, 0) }):Play()

            local lightColour = brighterUiTheme
            for _, vv: Light in ipairs(lightDiff.Lights) do
                inLightEffect.TintColor = inLightEffect.TintColor:Lerp(vv.Color, 0.4)
                lightColour = lightColour:Lerp(vv.Color, 0.2)
            end

            precomputedColours[i] = v:Lerp(lightColour, lightDiff.LightLevel / 70)
        else
            ts:Create(inLightEffect, TweenInfo.new(0.4), { Brightness = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
            ts:Create(ls, TweenInfo.new(0.4), { Ambient = Color3.fromRGB(37, 37, 37) }):Play()

            precomputedColours[i] = v:Lerp(darkerUiTheme, 0.2)
        end
    end

    local guisToColour = cs:GetTagged("DynamicColouring")
    for _, v in ipairs(guisToColour) do
        local ogColour = v:GetAttribute("DynamicColour")
        if not ogColour or not colours[ogColour] then warn("UI element ".. v.Name.. " has poor dynamic colour formatting.") continue end

        if v:IsA("Frame") then
            ts:Create(v, TweenInfo.new(0.8), { BackgroundColor3 = precomputedColours[ogColour] }):Play()
        elseif v:IsA("TextLabel") then
            ts:Create(v, TweenInfo.new(0.8), { TextColor3 = precomputedColours[ogColour] }):Play()
        end
    end

    local uiGlow = cs:GetTagged("UIGlow")
    for _, v in ipairs(uiGlow) do
        local theGlow = v:FindFirstChildOfClass("ImageLabel")
        if lightDiff.InLight then
            ts:Create(theGlow, TweenInfo.new(0.8), { ImageTransparency = 0.9 + math.random(-10, 10) / 10 }):Play()
        else
            ts:Create(theGlow, TweenInfo.new(0.8),
            { ImageTransparency = 0.2 + math.random(-10, 10) / 10, ImageColor3 = precomputedColours[theGlow:GetAttribute("DynamicColour")] }):Play()
        end
    end
end)