local RNS = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local PL = game:GetService("Players")

local player = PL.LocalPlayer
if not player then return end

local CSNS = require(RS.CSNSModule)

local currentMessages = {}

local function GetMessageCount(): number
	local count = 0
	for _, v in player.PlayerGui.CSNSGUI.MainFrame.List:GetChildren() do
		if v.Name == "MessageExample" or v.Name == "UIListLayout" or v.Name == "Deleting" then continue end
		count += 1
	end

	return count
end

script.Parent.List.ChildAdded:Connect(function(child)
	currentMessages[child.Name] = 24
end)

RS.RemoteEvents.CSNS.CSNSMassMessageEvent.OnClientEvent:Connect(function(MessageType, Target: Player)
	if MessageType == "CrewmateDeath" then
		CSNS.FetchMessage("New ALCS notification detected. Crewmate ".. Target.DisplayName.. " just perished.", 
			Target.Name.. "Death", player, { IsWarning = true, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
	end
end)

RNS.Heartbeat:Connect(function(deltaTime)
	for i, v in currentMessages do
		currentMessages[i] = v - deltaTime

		if v <= 0 then
			CSNS.DestroyCSNSMessage(player, i)
			currentMessages[i] = nil
		end

		if GetMessageCount() > 12 then
			CSNS.DestroyCSNSMessage(player, i)
			currentMessages[i] = nil
		end
	end
end)