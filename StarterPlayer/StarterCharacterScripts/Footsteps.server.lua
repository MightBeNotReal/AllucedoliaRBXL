local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local _audio = require(sss.AudioEngine)

local hum = script.Parent.Humanoid

local connection;
local material = "Metal"

local normalVolumeValues = {
    ["Brick"] = 0.7,
    ["Cobblestone"] = 0.7,
    ["Concrete"] = 0.7,
    ["Corroded Metal"] = 0.5,
    ["Diamond"] = 0.7,
    ["Fabric"] = 0.7,
    ["Foil"] = 0.7,
    ["Granite"] = 0.7,
    ["Grass"] = 0.5,
    ["Ice"] = 0.7,
    ["Marble"] = 0.7,
    ["Metal"] = 0.6,
    ["Pebble"] = 0.7,
    ["Sand"] = 0.5,
    ["Splash"] = 0.7,
    ["Tile"] = 0.7,
    ["Wood"] = 0.7,
    ["WoodPlanks"] = 0.7}

local footstepBuffer = nil
hum:GetPropertyChangedSignal("FloorMaterial"):Connect(function()
    material = hum.FloorMaterial.Name

    if not normalVolumeValues[hum.FloorMaterial.Name] then material = "Metal" end
    if footstepBuffer then footstepBuffer:goAway() end

    footstepBuffer = _audio.new(rs.Sounds.Movement.Footsteps, "Clown", 24, 5)
end)

local currentSide = "Right"
local function doWhileRunning()
    while hum.MoveDirection.Magnitude > 0 do
        footstepBuffer:play(script.Parent[currentSide.. " Leg"] , normalVolumeValues[material] * (0.0375 * hum.WalkSpeed))

        if currentSide == "Right" then currentSide = "Left" else currentSide = "Right" end
        local waitTime = math.clamp(0.115 / (0.02 * hum.WalkSpeed), 0.2, 0.9)

        task.wait(waitTime)
    end
end

hum.Running:Connect(function()
    if not connection or coroutine.status(connection) == "dead" then
        if connection then
            if hum.MoveDirection.Magnitude < 0 then
                task.spawn(function()
                    footstepBuffer:play(script.Parent[currentSide.. " Leg"] , normalVolumeValues[material] * (0.0375 * hum.WalkSpeed))
                    if currentSide == "Right" then currentSide = "Left" else currentSide = "Right" end
                end)
            end
            
            coroutine.close(connection)
        end

        for _, v in ipairs(script.Parent["Right Leg"]:GetChildren()) do
            if normalVolumeValues[v.Name] then v.Parent = script.Parent.HumanoidRootPart end
        end

        for _, v in ipairs(script.Parent["Left Leg"]:GetChildren()) do
            if normalVolumeValues[v.Name] then v.Parent = script.Parent.HumanoidRootPart end
        end

        connection = coroutine.create(doWhileRunning)
        coroutine.resume(connection)
    end
end)