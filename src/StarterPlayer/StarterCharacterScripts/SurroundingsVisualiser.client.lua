local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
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

    local eyesHurt = false
    for _, v in CollectionService:GetTagged("LightSurface") do
        if v.Parent == nil then continue end
        local targetPos = v.Parent.Position
        local formula = (targetPos - char.Head.Position).Unit * 600

        local rayParams = RaycastParams.new()
        rayParams.FilterDescendantsInstances = {}
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        local unit = ((v.Parent.Position - char.Head.Position) * Vector3.new(1,0,1)).Unit
		local lookVector = char.Head.CFrame.LookVector * Vector3.new(1,0,1)

        local raycast = workspace:Raycast(char.Head.Position, formula, rayParams)
		for _, vv in v:GetChildren() do
            vv.Size = UDim2.fromScale(math.clamp(3 * lookVector:Dot(unit), 0.4, 5.4), math.clamp(3 * lookVector:Dot(unit), 0.4, 4))
            vv.Rotation = -54 + 45 * lookVector:Dot(unit)
            if vv.Rotation > -12 then
                if raycast.Instance == v.Parent and raycast.Distance <= 20 then eyesHurt = true end
            end
        end
        
        if raycast.Instance == v.Parent then
            v.Enabled = true
            for _, vv in v:GetChildren() do
                if vv:IsA("ImageLabel") then
                    TweenService:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 0.1 }):Play()
                end
            end
        else 
            task.spawn(function()
                for _, vv in v:GetChildren() do
                    if vv:IsA("ImageLabel") then
                        TweenService:Create(vv, TweenInfo.new(0.4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                    end
                end
                task.wait(0.4)
                v.Enabled = false
            end)
        end
    end

    if eyesHurt then
        TweenService:Create(Lighting.OwOwMyFlashy, TweenInfo.new(0.9, Enum.EasingStyle.Exponential), { Contrast = 2 }):Play()
    else
        TweenService:Create(Lighting.OwOwMyFlashy, TweenInfo.new(0.9, Enum.EasingStyle.Exponential), { Contrast = 0 }):Play()
    end
end)