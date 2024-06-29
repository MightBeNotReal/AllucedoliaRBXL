local DECREASE_FREQUENCY = 15

local sss =       game:GetService("ServerScriptService")
local pls =       game:GetService("Players")
local rns =       game:GetService("RunService")
local SS =        game:GetService("ServerStorage")
local RS =        game:GetService("ReplicatedStorage")

local _wretch =   require(script.WretchModule)
local _hallu =    require(script.HallucinationsModule)

local _injury =   require(script.Parent.InjuryServer.InjuryModule)

local _CSNS =     require(RS.CSNSModule)

local events =    RS.RemoteEvents

local SchizoTable = require(SS:WaitForChild("PercentageTables")).SchizoTable

local Phrases = require(SS:WaitForChild("PhrasesStorage"))

local SchizoPhrases = Phrases.SchizoPhrases

local currentWretchInfections = {}

local minorEvents = { "AnnoyingFrase, StrangeSound, SoundAndFrase" }

local RandomHelpers = require(SS:WaitForChild("RandomHelpers"))

function GetMadnessDecreaseAmount(Player)
	local BASE_DECREASE_AMOUNT = 2
	
	return BASE_DECREASE_AMOUNT
end

local function RollSmallEvents(event, Player)
	if event == "AnnoyingFrase" then
		local rndnumber = math.random(1, #SchizoPhrases)

		RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])

	elseif event == "StrangeSound" then
		events.Schizo.SchizoEvent:FireClient(Player, "StrangeSound")

	elseif event == "SoundAndFrase" then
		local rndnumber = math.random(1, #SchizoPhrases)

		RS.RemoteEvents.Radio.RadioMessageEvent:FireClient(Player, "Madness", SchizoPhrases[rndnumber])

		events.Schizo.SchizoEvent:FireClient(Player, "StrangeSound")
	end
end

game.Players.PlayerAdded:Connect(function(Player)
	local Madness = Instance.new("IntValue", Player)
	Madness.Name = "MadnessInt"
	Madness.Value = 300 -- 300
	
	Player.CharacterAppearanceLoaded:Connect(function(char)
		Madness.Value = 300 -- 300

		char:FindFirstChildOfClass("Humanoid").Died:Connect(function()
			local wretchValue = char:FindFirstChild("WretchStage")
			if wretchValue then
				if wretchValue.Value ~= 4 then
					wretchValue.Value = 3

					currentWretchInfections[char] = 300
				end
			end
		end)
	end)

	while task.wait(DECREASE_FREQUENCY) do
		local DECREASE_AMOUNT = GetMadnessDecreaseAmount(Player)
		local event = RandomHelpers.GetRandomValue(SchizoTable)
		
		if Madness.Value <= 175 then
			RollSmallEvents(event, Player)
			
			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)
			
		elseif Madness.Value <= 80 then
			if table.find(minorEvents, event) then
				RollSmallEvents(event, Player)
			end
			
			if event == "1stPhaseOfWretch" then
				if Player.Character == nil then return end

				local wretchValue = Player.Character:FindFirstChild("WretchStage")
				if not wretchValue then
					wretchValue = Instance.new("IntValue", Player.Character)
					wretchValue.Name = "WretchStage"
					wretchValue.Value = 1

					currentWretchInfections[Player.Character] = 120
				end
			elseif event == "NilCreature" then
				-- TODO: Nil creature, Creature of Null
			elseif event == "Hallucinations" then
				-- TODO: Hallucinations manager and handling
			end

			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)

		else
			Madness.Value = math.clamp(Madness.Value - DECREASE_AMOUNT, 0, 300)
		end
	end
end)

events.Schizo.CorpseSpotted.OnServerEvent:Connect(function(player)
	player.MadnessInt.Value = math.clamp(player.MadnessInt.Value - 75, 0, 300)
end)

events.Safety.ModsCensorThisGuy.OnServerEvent:Connect(function(player, item)
	sss.ServerBindables.StopPlayerFromMoving:Fire(player, true)

	require(player.InHand[item.Name].Data).Softblocked = true

	task.wait(1.8)

	local censorship = RS.Effects.YOUCANTSEEIT:Clone()
	censorship.Parent = player.Character

	censorship.MainFrame.Nothing.Text = 'THERE IS NO "'.. player.DisplayName.. '"'

	player.Character.Head.Information:Destroy()
	player.Character.CSNSShowGUI:Destroy()

	censorship.PlayerToHideFrom = player

	require(script.Parent.WeaponsServer.WeaponsHandler).HandleSafety(player, item, "Semi")
	require(player.InHand[item.Name].Data).Feeded = true

	task.wait(2.4)

	require(script.Parent.WeaponsServer.WeaponsHandler).HandleShooting(player, item, player.Character.Head.Position, false, true)

	task.wait(4)

	if player.Character ~= nil then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum.Health > 0 then hum.Health = 0 end
	end

	task.wait(12)

	censorship:Destroy()

end)

rns.Heartbeat:Connect(function(deltaTime)
	for i, v in pairs(currentWretchInfections) do
		currentWretchInfections[i] = v - deltaTime
		if currentWretchInfections[i] <= 0 then
			local stage = i:FindFirstChild("WretchStage")
			if not stage then
				currentWretchInfections[i] = nil
				continue
			end

			stage.Value += 1
			currentWretchInfections[i] = 120 + stage.Value * 60

			local value = stage.Value
			if value == 2 then
				_injury.CreateInjury(_injury.DamageType.BleedingButInternal, 12, nil, i.HumanoidRootPart)
				_CSNS.FetchMessage("Minor skin infestation detected. It is recommended to take action.", "minorWretch", pls:GetPlayerFromCharacter(i), {
					IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage()
			elseif value == 3 then
				_injury.CreateInjury(_injury.DamageType.BleedingButInternal, 18, nil, i.HumanoidRootPart)
				_CSNS.FetchMessage("Serious parasitic infection detected. Take action immediately.", "seriousWretch", pls:GetPlayerFromCharacter(i), {
					IsWarning = true, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage()
			elseif value == 4 then
				currentWretchInfections[i] = nil

				local causeOfDeath = i:FindFirstChild("CauseOfDeath")
				if causeOfDeath then
					causeOfDeath.Value = "Wretched"
				end
				i:FindFirstChildOfClass("Humanoid").Health = 0

				-- TODO: Das Ende, Transformation
			end
		end
	end
end)