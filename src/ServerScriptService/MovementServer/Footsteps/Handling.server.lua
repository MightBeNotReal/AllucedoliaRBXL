local running = true;
local Connection = nil;

local Humanoid = script.Parent.Parent.Humanoid

local pl = game:GetService("Players"):GetPlayerFromCharacter(script.Parent.Parent)
local sss = game:GetService("ServerScriptService")

local _walk = require(sss.MovementServer.WalkStateManager)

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
local waitTime = 0.351

function doWhileRunning()
    Connection:Disconnect();
	running = true;
	
	while (running and Humanoid.Parent.HumanoidRootPart.Velocity.magnitude > 0) do
        task.wait()
		if script.Parent.Materials.Value == "None" then continue end
		
		local sound = script.Parent:FindFirstChild(script.Parent.Materials.Value)
		if not normalVolumeValues[script.Parent.Materials.Value] then continue end

        local walkState = _walk.GetWalkState(pl)
        if walkState == _walk.SpeedState.Running then sound.Volume = normalVolumeValues[script.Parent.Materials.Value] * 1.2
        elseif walkState == _walk.SpeedState.RunningLow then sound.Volume = normalVolumeValues[script.Parent.Materials.Value] * 1.57
        else sound.Volume = normalVolumeValues[script.Parent.Materials.Value] * 0.6 end
		
		sound:Play()
		
        if walkState == _walk.SpeedState.Running then task.wait(waitTime / 1.5)
        elseif walkState == _walk.SpeedState.RunningLow then task.wait(waitTime / 1.34)
        else task.wait(waitTime) end
	end
	
    running = false;
    Connection = Humanoid.Running:Connect(doWhileRunning);
end

Connection = Humanoid.Running:Connect(doWhileRunning)

Humanoid.Died:Once(function() Connection:Disconnect() end)