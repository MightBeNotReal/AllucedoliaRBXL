local pl = game:GetService("Players")
local ris = game:GetService("ReplicatedStorage")

local textGlitcher = require(ris:WaitForChild("TextGlitchEffect"))

local char = script.Parent
local humanoid = char.Humanoid

local player = nil
repeat player = pl:GetPlayerFromCharacter(char) task.wait()
until player ~= nil 

local lowHpColor = Color3.fromRGB(140, 0, 0)
local normalHpColor = Color3.fromRGB(70, 95, 222)

local Gui = script.Information
local healthGui = Gui.MainFrame.HealthBar

local lastRecordedHp = -1

local currentAnimations = {}

local SHARPs8Death = false

Gui.Parent = char.Head

local function GetScaleBasedOnHealth(health)
	if health <= 0 then return UDim2.new(0, 0, healthGui.Progress.Size.Y.Scale, 0) end
	local change = (healthGui.Background.Size.X.Scale / humanoid.MaxHealth) * health

	return UDim2.new(change, 0, healthGui.Progress.Size.Y.Scale, 0)
end

local function UpdateGraphics(health)
	if healthGui:FindFirstChild("Progress") == nil then return end
	healthGui.Progress.BackgroundColor3 = normalHpColor:Lerp(lowHpColor, (humanoid.MaxHealth - health) / humanoid.MaxHealth)
	healthGui.Progress:TweenSize(
		GetScaleBasedOnHealth(health), 
		Enum.EasingDirection.InOut,
		Enum.EasingStyle.Quint,
		health / 50,
		true
	)

	local healthS = string.format("%.1f", health).. "%"
	for i = 1, #healthS do
		if currentAnimations[player.Name] ~= health then return end

		healthGui.HealthState.Text = string.sub(healthS, 1, i)

		task.wait(math.random(40, 100) / 100)
	end
end

if player.Name == "EndTheTrueDemon" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "WLFR"
elseif player.Name == "PlagueDoctorTVINK2" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "| 10H"
elseif player.Name == "Besenfr" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "B.S.N."
elseif player.Name == "jeanmiep" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "JEAN"
elseif player.Name == "igiwar" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "KVASS "
elseif player.Name == "RandomDude_658765" then
	Gui.MainFrame.DisplayName.RankDisplayLabel.Text = "| RND"
end

Gui.MainFrame.DisplayName.DisplayNameLabel.Text = player.DisplayName

currentAnimations[player.Name] = humanoid.MaxHealth
UpdateGraphics(humanoid.MaxHealth)

humanoid.Died:Once(function()
	if healthGui:FindFirstChild("Progress") == nil then return end
	
	textGlitcher.new("> STATE: DEAD <", Gui.MainFrame.State, {
		TweenInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
		Reversed = false, SingleGlitch = false
	}):GlitchText()
	
	ris.RemoteEvents.CSNS.CSNSMassMessageEvent:FireAllClients("CrewmateDeath", player)

	currentAnimations[player.Name] = 0
	UpdateGraphics(0)

	task.wait(2)
	script:Destroy()
end)

humanoid.HealthChanged:Connect(function(health)
	if math.floor(health) == lastRecordedHp or health <= 0 then return end
	if healthGui.HealthState.Text == "[DECOMISSIONED]" then return end

	lastRecordedHp = math.floor(health)

	if SHARPs8Death then
		healthGui.Progress.BackgroundColor3 = normalHpColor:Lerp(lowHpColor, 1)
		healthGui.Progress:TweenSize(
			UDim2.new(healthGui.Background.Size.X.Scale, 0, healthGui.Progress.Size.Y.Scale, 0), 
			Enum.EasingDirection.InOut,
			Enum.EasingStyle.Quint,
			health / 50,
			true
		)
		
		textGlitcher.new("[UNKNOWN]", healthGui.HealthState, {
			TweenInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		}):GlitchText()
		
		return
	end
	
	currentAnimations[player.Name] = health
	UpdateGraphics(health)
end)

ris.RemoteEvents.CSNS.CSNSSystemDeathEvent.OnServerEvent:Connect(function(Player, System)
	if Player ~= player then return end
	
	if System == "#s8" then
		SHARPs8Death = true
	else return end
end)