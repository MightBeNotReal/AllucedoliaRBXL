local ts = game:GetService("TweenService")

local hum = script.Parent.Parent.Humanoid

local connection;
local material = "heh"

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
    ["Metal"] = 0.5, 
    ["Pebble"] = 0.7, 
    ["Plastic"] = 0.7, 
    ["Sand"] = 0.5, 
    ["Splash"] = 0.7, 
    ["Tile"] = 0.7, 
    ["Wood"] = 0.7, 
    ["WoodPlanks"] = 0.7}

Humanoid:GetPropertyChangedSignal("FloorMaterial"):Connect(function(value)) material = Humanoid.FloorMaterial.Name end)

function doWhileRunning()
    while Humanoid.MoveDirection.Magnitude > 0 do
        if not normalVolumeValues[material] then break end
		
        local sound = script.Parent:FindFirstChild(material)
        sound.Volume = normalVolumeValues[material] * (0.0375 * Humanoid.WalkSpeed)	
        sound:Play()
        
        -- TODO: this should change depending on speed and exhaustion
        local waitTime = math.random(100, 400) / 1000
        ts:Create(sound, TweenInfo.new(waitTime, Enum.EasingStyle.Exponential)), { Pitch = math.random(80, 120) / 100 }):Play()

        task.delay(waitTime, function()
            ts:Create(sound, TweenInfo.new(0.2)), { Pitch = 1 }):Play()
        end)

        if Humanoid.WalkSpeed == 0 then Connection:Disconnect()
        else task.wait(0.13 / (0.022 * Humanoid.WalkSpeed)) end
    end

    Connection = Humanoid.Running:Connect(doWhileRunning)
end