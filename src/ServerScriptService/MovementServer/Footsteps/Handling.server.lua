local running = true;
local Connection = nil;

local Humanoid = script.Parent.Parent.Humanoid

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

function doWhileRunning()
    Connection:Disconnect();
	running = true;
	
	while (running and Humanoid.Parent.HumanoidRootPart.Velocity.magnitude > 0) do
        task.wait()
		if script.Parent.Materials.Value == "None" then continue end
		
		local sound = script.Parent:FindFirstChild(script.Parent.Materials.Value)
		if not normalVolumeValues[script.Parent.Materials.Value] then continue end

        sound.Volume = normalVolumeValues[script.Parent.Materials.Value] * (0.0375 * Humanoid.WalkSpeed)	
		sound:Play()

        if Humanoid.WalkSpeed == 0 then Connection:Disconnect()
        else task.wait(0.13 / (0.022 * Humanoid.WalkSpeed)) end
	end
	
    running = false;
    Connection = Humanoid.Running:Connect(doWhileRunning);
end

Connection = Humanoid.Running:Connect(doWhileRunning)

Humanoid.Died:Once(function() Connection:Disconnect() end)