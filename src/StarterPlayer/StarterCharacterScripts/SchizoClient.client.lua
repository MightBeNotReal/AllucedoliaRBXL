local RS =      game:GetService("ReplicatedStorage")
local SS =      game:GetService("SoundService")

local sounds =  RS:WaitForChild("SchizoItems"):WaitForChild("StrangeSounds")
local events =  RS:WaitForChild("RemoteEvents")

events.SchizoEvent.OnClientEvent:Connect(function(EventType)
	if EventType == "StrangeSound" then
		local rndnumber = math.random(1, 12)
		local sound = "StrangeSound".. rndnumber
		local sounditem = sounds:FindFirstChild(sound)

		SS:PlayLocalSound(sounditem)
	end
end)