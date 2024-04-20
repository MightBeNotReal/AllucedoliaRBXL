local DECREASE_FREQUENCY = 8
local DECREASE_AMOUNT = 1

-- TODO: MOVE THIS TO THE SHARED SYSTEM!!!!

game.Players.PlayerAdded:Connect(function(Player)
	local GUI = Player.PlayerGui:WaitForChild("Hunger&ThirstyGUI")
	local Hunger = Instance.new("IntValue", Player)
	Hunger.Name = "HungerInt"
	Hunger.Value = 100

	Player.CharacterAdded:Connect(function()
		Hunger.Value = 100
	end)

	while wait(DECREASE_FREQUENCY) do
		if Hunger.Value <= 30 then
			GUI.Enabled = true
			GUI.ImageLabel.ImageTransparency = 0.3
		elseif Hunger.Value <= 20 then
			if Hunger.Value > 10 then
				GUI.ImageLabel.ImageTransparency = 0.4
			else
				GUI.ImageLabel.ImageTransparency = 0.3
			end
		else
			GUI.Enabled = false
			Hunger.Value -= DECREASE_AMOUNT
		end
	end
end)