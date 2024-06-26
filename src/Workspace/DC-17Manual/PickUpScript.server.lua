local Item = script.Parent

local CSNS = require(game:GetService("ReplicatedStorage").CSNSModule)

local sss = game:GetService("ServerScriptService")

Item.ProximityPrompt.Triggered:Connect(function(Player)
	if Player.Inventory:FindFirstChild("DC-17Manual") or Player.InHand:FindFirstChild("DC-17Manual") then
		CSNS.FetchMessage("Let the others know.", "ManualDC-17Warning", Player, 
			{ IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage()

		return
	elseif Player.InHand:FindFirstChild("DC-17") then
		CSNS.FetchMessage("Can't pick up something when item is in hand.", "InHandWarning", Player, 
		{ IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage()
	end

	sss.ServerBindables.ItemPickUpEvent:Fire(Item, Player)
end)