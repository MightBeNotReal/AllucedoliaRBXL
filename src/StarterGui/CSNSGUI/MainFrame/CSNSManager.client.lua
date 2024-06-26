local RNS = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local PL = game:GetService("Players")

local Heartbeat = RNS.Heartbeat

local player = PL.LocalPlayer
if not player then return end

local CSNS = require(RS.CSNSModule)

local currentMessages = {MessageCount = 0}

script.Parent.List.ChildAdded:Connect(function(child)
	currentMessages[child.Name] = 12
	currentMessages["MessageCount"] += 1
end)

RS.RemoteEvents.CSNS.CSNSMassMessageEvent.OnClientEvent:Connect(function(MessageType, Target: Player)
	local important = Target.Name ~= "jeanmiep" --! I'm feeling so silly :3
	
	if MessageType == "CrewmateDeath" then
		local msg = CSNS.FetchMessage("New ALCS notification detected. Crewmate ".. Target.DisplayName.. " just perished.", 
			Target.Name.. "Death", player, { IsWarning = important, MessageColor = Color3.fromRGB(36, 67, 124) })
		msg:PushMessage()
	else
		return
	end
end)

while true do
	for msg in currentMessages do
		if msg ~= "MessageCount" then
			local deltaTime = Heartbeat:Wait()

			currentMessages[msg] -= deltaTime

			if currentMessages[msg] <= 0 then
				CSNS.DestroyCSNSMessage(player, msg)

				currentMessages["MessageCount"] -= 1
				currentMessages[msg] = nil
			end

			if currentMessages["MessageCount"] > 9 then
				CSNS.DestroyCSNSMessage(player, msg)

				currentMessages["MessageCount"] -= 1
				currentMessages[msg] = nil
			end
		end
	end
	
	task.wait()
end