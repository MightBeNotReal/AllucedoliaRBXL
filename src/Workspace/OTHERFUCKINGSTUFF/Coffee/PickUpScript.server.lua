local Item = script.Parent
local sss = game:GetService("ServerScriptService")

Item.ProximityPrompt.Triggered:Connect(function(Player)
	sss.ServerBindables.ItemPickUpEvent:Fire(Item, Player)
end)
