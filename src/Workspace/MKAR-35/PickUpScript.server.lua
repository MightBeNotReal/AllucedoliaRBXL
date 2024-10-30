local Item = script.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sss = game:GetService("ServerScriptService")

local prompt: ProximityPrompt = Item.ProximityPrompt
prompt.PromptButtonHoldBegan:Connect(function(player)
	local targetPl, canPickUp = sss.ServerBindables.Inventory.ItemBeingPickedUp:Invoke(player, Item)
	if targetPl ~= player or not canPickUp then return end

	prompt.Triggered:Once(function(Player) 
		ReplicatedStorage.RemoteEvents.Animating.Stop:FireClient(Player, "PickUp", 0.2)
		
		sss.ServerBindables.Inventory.PrimaryPickUpEvent:Fire(player, Item)
	end)
	
	prompt.PromptButtonHoldEnded:Once(function(Player)
		ReplicatedStorage.RemoteEvents.Animating.Stop:FireClient(Player, "PickUp", 0.2)
		player.InHand.PickUpPlaceholder:Destroy()
	end)
end)