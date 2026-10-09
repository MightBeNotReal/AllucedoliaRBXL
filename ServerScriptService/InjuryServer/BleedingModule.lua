local module = {}

local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local _audio = require(sss.AudioEngine)

local _overlay = require(rs.VisualEffects.OverlayModule)

module.BloodSplatters = {
    "rbxassetid://195871375",
    "rbxassetid://6533522632",
    "rbxassetid://83485219216275",
    "rbxassetid://11309086175",
    "rbxassetid://122045576261098",
    "rbxassetid://7717407171"
}

local sprayedBloodIds = {
    "rbxassetid://6533576407",
    "rbxassetid://508050994",
    "rbxassetid://508050980",
    "rbxassetid://195871375"
}

local function randomInCone(dir, maxAngleDeg)
    dir = dir.Unit
    local ref = math.abs(dir.Y) > 0.99 and Vector3.xAxis or Vector3.yAxis
    local right = dir:Cross(ref).Unit
    local up = right:Cross(dir)

    local cosMax = math.cos(math.rad(maxAngleDeg))
    local cosTheta = 1 - math.random() * (1 - cosMax)
    local sinTheta = math.sqrt(1 - cosTheta * cosTheta)
    local phi = math.random() * math.pi * 2

    return (dir * cosTheta + (right * math.cos(phi) + up * math.sin(phi)) * sinTheta).Unit
end

local function sprayDirection(dir, maxAngleDeg, excluded, excludeAngleDeg)
    local limit = excluded and math.cos(math.rad(excludeAngleDeg or 60))
    for _ = 1, 10 do
        local d = randomInCone(dir, maxAngleDeg)
        if not excluded or d:Dot(excluded.Unit) < limit then return d end
    end
    return dir.Unit
end

local params = RaycastParams.new()
params.RespectCanCollide = true
params.CollisionGroup = "GoreEffects"
params.FilterType = Enum.RaycastFilterType.Include

local overlayParams = RaycastParams.new()
overlayParams.RespectCanCollide = true
overlayParams.CollisionGroup = "GoreEffects"

module.throwBlood = function(amount: number, position: Vector3, direction: Vector3, speedMin: number, speedMax: number)
    for _ = 1, amount do
        task.spawn(function()
            local bloodChunk = rs.Effects.Injuries.Debris.BloodChunk:Clone()
            bloodChunk.Position = position
            bloodChunk.Parent = workspace.GorDebris

            local r, g, b = 144 + math.random(-10, 10), 36 + math.random(-10, 10), 36 + math.random(-10, 10)
            bloodChunk.Color = Color3.fromRGB(r, g, b)

            bloodChunk:ApplyImpulse(sprayDirection(direction, 25) * bloodChunk.AssemblyMass * math.random(speedMin, speedMax))
            task.delay(0.1, function()
                bloodChunk.Touched:Once(function(hit)
                    local overlay, instance = _overlay.new("Low")

                    params.FilterDescendantsInstances = {hit}

                    local raycast = workspace:Raycast(bloodChunk.Position, hit.Position - bloodChunk.Position, params)
                    if raycast then
                        local pos = raycast.Position
                        local normal = raycast.Normal

                        instance.CFrame = CFrame.new(pos + normal * 0.2, pos + normal * 5) * CFrame.Angles(math.rad(-90), 0, 0)
                        instance.Size = Vector3.new(math.random(600, 1200) / 1000, 0.001, math.random(600, 1200) / 1000)
                        instance.Transparency = 1

                        task.spawn(function()
                            local realisticParent = overlay:Update(0.001, 2, overlayParams)
                            local weld = Instance.new("WeldConstraint", instance)
                            weld.Part0 = instance
                            weld.Part1 = realisticParent
                            instance.Parent = realisticParent
                        end)

                        _audio.playOnce(rs.Sounds.Injuries, "BloodDrip", instance, math.random(15, 30) / 100)

                        local decal = Instance.new("Decal", instance)
                        decal.Face = Enum.NormalId.Top
                        decal.Texture = module.BloodSplatters[math.random(1, #module.BloodSplatters)]
                    end

                    bloodChunk:Destroy()
                end)
            end)
        end)
    end
end

return module