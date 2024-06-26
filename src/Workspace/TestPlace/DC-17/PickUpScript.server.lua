local Item = script.Parent

local CSNS = require(game:GetService("ReplicatedStorage").CSNSModule)

local sss = game:GetService("ServerScriptService")

Item.ProximityPrompt.Triggered:Connect(function(Player)
	if Player.Inventory:FindFirstChild("DC-17") or Player.InHand:FindFirstChild("DC-17") then
		local msg = CSNS.FetchMessage("Can't carry more than one DC-17.", "DC17Warning", Player, 
			{ IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) })
		msg:PushMessage()

		return
	end

	sss.ServerBindables.ItemPickUpEvent:Fire(Item, Player)
end)