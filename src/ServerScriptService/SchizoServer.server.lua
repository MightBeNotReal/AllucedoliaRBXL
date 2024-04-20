local DECREASE_FREQUENCY = 15

local SS =        game:GetService("ServerStorage")
local RS =        game:GetService("ReplicatedStorage")

local events =    RS.RemoteEvents

local SchizoTable = require(SS:WaitForChild("PercentageTables")).SchizoTable

local Tables = require(SS:WaitForChild("ThresholdsStorage"))
local Phrases = require(SS:WaitForChild("PhrasesStorage"))

local ThirstTable = Tables.ThirstThresholds
local HungerTable = Tables.HungerThresholds

local SchizoPhrases = Phrases.SchizoPhrases
local WretchPhrases = Phrases.WretchPhrases

local RandomHelpers = require(SS:WaitForChild("RandomHelpers"))

function GetMadnessDecreaseAmount(Player)
	local BASE_DECREASE_AMOUNT = 2
	
	local Hunger = Player:WaitForChild("HungerInt").Value
	local Thirst = Player:WaitForChild("ThirstInt").Value
	
	local modifier = 
		RandomHelpers.GetClosestThreshold(ThirstTable, Thirst) + 
		RandomHelpers.GetClosestThreshold(HungerTable, Hunger)
	
	BASE_DECREASE_AMOUNT += modifier
	
	return BASE_DECREASE_AMOUNT
end

game.Players.PlayerAdded:Connect(function(Player)
	local Madness = Instance.new("IntValue", Player)
	
	Madness.Name = "MadnessInt"
	Madness.Value = 300 -- 300
	
	Player.CharacterAdded:Connect(function()
		Madness.Value = 300 -- 300
	end)

	while wait(DECREASE_FREQUENCY) do
		local DECREASE_AMOUNT = GetMadnessDecreaseAmount(Player)
		local event = RandomHelpers.GetRandomValue(SchizoTable)
		
		if Madness.Value <= 175 then
			if event == "AnnoyingFrase" then
				local rndnumber = math.random(1, 8)
				RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])
				
			elseif event == "StrangeSound" then
				events.SchizoEvent:FireClient(Player, "StrangeSound")
				
			elseif event == "SoundAndFrase" then
				local rndnumber = math.random(1, 8)
				RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])
				
				events.SchizoEvent:FireClient(Player, "StrangeSound")
			end
			
			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)
			
		elseif Madness.Value <= 80 then
			-- TODO: More uhh... Bad? madness effects.
			if event == "AnnoyingFrase" then
				local rndnumber = math.random(1, 8)

				RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])

			elseif event == "StrangeSound" then
				events.SchizoEvent:FireClient(Player, "StrangeSound")

			elseif event == "SoundAndFrase" then
				local rndnumber = math.random(1, 8)

				RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])

				events.SchizoEvent:FireClient(Player, "StrangeSound")
			end
			
			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)
			
		else
			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)
		end
	end
end)