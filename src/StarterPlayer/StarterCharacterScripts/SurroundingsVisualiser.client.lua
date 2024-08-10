local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local char = player.Character

local camera = workspace.CurrentCamera

local dustSpawner = ReplicatedStorage.Effects.DustSpawner:Clone()
dustSpawner.Parent = workspace

RunService.Heartbeat:Connect(function(deltaTime)
    dustSpawner.Position = char.Head.Position

    for _, v in CollectionService:GetTagged("LightSurface") do
        local targetPos = v.Parent.Position
        local formula = (targetPos - char.Head.Position).Unit * 600

        local rayParams = RaycastParams.new()
        rayParams.FilterDescendantsInstances = {char}
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        local raycast = workspace:Raycast(char.Head.Position, formula, rayParams)

        if raycast.Instance == v.Parent then
            v.Enabled = true
            for _, vv in v:GetChildren() do
                if vv:IsA("ImageLabel") then
                    TweenService:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 0.1 }):Play()
                end
            end
        else 
            for _, vv in v:GetChildren() do
                if vv:IsA("ImageLabel") then
                    TweenService:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                end
            end
            task.wait(0.4)
            v.Enabled = false
        end
    end
end)