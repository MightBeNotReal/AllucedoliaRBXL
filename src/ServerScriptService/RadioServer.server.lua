local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local function PlayerAdded(Player)
	local function Chatted(Message, Recipient)
		rs.RemoteEvents.Radio.PlayerSentMessageEvent:FireClient(Player, Message, Recipient)
	end
	Player.Chatted:Connect(Chatted)
end

rs.RemoteEvents.Radio.RadioMessageEvent.OnServerEvent:Connect(function(sender, recipient, message)
	if recipient == "All" then
		rs.RemoteEvents.Radio.RadioMessageEvent:FireAllClients(sender, message)
	else
		rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(recipient, sender, message)
	end
end)

local GetPlayers = pl:GetPlayers()
for i = 1, #GetPlayers do
	local Player = GetPlayers[i]
	coroutine.resume(coroutine.create(function()
		PlayerAdded(Player)
	end))
end
pl.PlayerAdded:Connect(PlayerAdded)