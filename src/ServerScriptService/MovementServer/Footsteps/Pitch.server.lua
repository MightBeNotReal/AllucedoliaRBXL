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
	if script.Parent.IsRunning.Value then
		waitTime = .15
	else
		waitTime = .3
	end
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