local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local radioRig = game:GetService("ServerStorage").EquipmentRigs.ImperialBadgeRig

local function PlayerAdded(Player)
	local function Chatted(Message, Recipient)
		rs.RemoteEvents.Radio.PlayerSentMessageEvent:FireClient(Player, Message, Recipient)
	end
	Player.Chatted:Connect(Chatted)
end

rs.RemoteEvents.Radio.RadioMessageEvent.OnServerEvent:Connect(function(sender, recipient, message)
	if recipient == "All" then
		rs.RemoteEvents.Radio.RadioMessageEvent:FireAllClients(sender, message)
	elseif recipient == "Nearest" then
		local charSender = sender.Character
		for _, v in pl:GetPlayers() do
			local plChar = v.Character
			local distance = (charSender.HumanoidRootPart.Position - plChar.HumanoidRootPart.Position).Magnitude
			
			if distance <= 70 then
				rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(v, sender, message, true)
			end
		end
	else
		rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(recipient, sender, message)
	end
end)

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset
	
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

rs.RemoteEvents.Radio.UpdateAnimations.OnServerEvent:Connect(function(player, msg)
	if msg == "PullOut" then
		local char = player.Character
		char.RadioYeah:Destroy()

		local partA = radioRig.RadioInhand:Clone()
		local partB = char:FindFirstChild(partA.WeldPart.Value.Name)

		WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
		partA.Parent = char
	else
		local char = player.Character
		if char:FindFirstChild("RadioInhand") then
			char.RadioInhand:Destroy()
		end

		local radioWeld = radioRig.RadioYeah:Clone()
		local weldPart = char:FindFirstChild(radioRig.RadioYeah.WeldPart.Value.Name)

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = char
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