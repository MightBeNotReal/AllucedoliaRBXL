local pl = game:GetService("Players"):GetPlayerFromCharacter(script.Parent.Parent)
local sss = game:GetService("ServerScriptService")

local _walk = require(sss.MovementServer.WalkStateManager)

local waitTime = .3

local function UpdateSoundsPitch(Change)
	local sound = script.Parent:FindFirstChild(script.Parent.Materials.Value)
	if not sound then return end
	
	if Change == "Default" then
		sound.Pitch = 1
	else
		sound.Pitch += Change
	end
end

local function UpdateWaitTime()
	local walkState = _walk.GetWalkState(pl)
	if walkState == _walk.SpeedState.Running then waitTime = .15
	elseif walkState == _walk.SpeedState.RunningLow then waitTime = .21
	else waitTime = .3 end
end

while task.wait(waitTime) do
	UpdateSoundsPitch("Default")

	UpdateSoundsPitch(-0.1)
	UpdateWaitTime()
	
	task.wait(waitTime)
	
	UpdateSoundsPitch(-0.1)
	UpdateWaitTime()
	
	task.wait(waitTime)
	
	UpdateSoundsPitch(0.2)
	UpdateWaitTime()
	
	task.wait(waitTime)
	
	UpdateSoundsPitch(-0.1)
	UpdateWaitTime()
	
	task.wait(waitTime)
	
	UpdateSoundsPitch(0.1)
	UpdateWaitTime()
end