local DECREASE_FREQUENCY = 6
local DECREASE_AMOUNT = 1

-- TODO: REWORK THIS

game.Players.PlayerAdded:Connect(function(Player)
	local GUI = Player.PlayerGui:WaitForChild("Hunger&ThirstyGUI")
	local Thirst = Instance.new("IntValue", Player)
	
	Thirst.Name = "ThirstInt"
	Thirst.Value = 100

	Player.CharacterAdded:Connect(function()
		Thirst.Value = 100
	end)

	while wait(DECREASE_FREQUENCY) do
		if Thirst.Value <= 10 then
			GUI.Enabled = true
			GUI.ImageLabel.ImageTransparency = 0.3
		elseif Thirst.Value <= 20 then
			if Thirst.Value > 10 then
				GUI.ImageLabel.ImageTransparency = 0.4
			else
				GUI.ImageLabel.ImageTransparency = 0.3
			end
			
		else
			GUI.Enabled = false
			Thirst.Value -= DECREASE_AMOUNT
		end
	end
end)