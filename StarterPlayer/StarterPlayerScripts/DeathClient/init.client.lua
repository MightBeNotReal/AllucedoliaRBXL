-- [[ Services 'nd stuff
local pls = game:GetService("Players")
local sns = game:GetService("SoundService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local sg = game:GetService("StarterGui")
local cs = game:GetService("ContentProvider")

local deathCauses = require(script.DeathCauses)
local typewriter = require(rs.UIEffects.TypewriterEffects)

local coolTypewrite = require(script.CoolTypewriter)
local controlsManager = require(script.ControlsManager)

local _static = require(rs.UIEffects.StaticModule)
local _animList = require(rs.Animations)
-- ]]

-- [[ Player data
local pl = pls.LocalPlayer
local char = nil
-- ]]

-- [[ Sounds
local sounds = rs.Sounds

local windBackground = sounds.Outside.WindSecondary
local backgroundSfx = sounds.Death.BackgroundDeathSound
local deathSfx = sounds.Death.DeathSound
-- ]]

local function Typewrite(causeOfDeath: string, textLabel: TextLabel)
	local textPool = causeOfDeath
	if pl.Character:FindFirstChild("WretchStage") and causeOfDeath ~= "Wretched" and not require(pl.PlayerData).Rogue then textPool = "WretchedFalsely" end

	textLabel.Text = ""

	for i, v in pairs(deathCauses[textPool].ValueModifications) do coolTypewrite.ModifyData(i, v) end

	coolTypewrite.Typewrite(coolTypewrite.GetMood(textPool), textPool) 
end

local function DiedAnimation(deathGui)
	for _, v in pairs(pl.PlayerGui:GetChildren()) do
		if pl.PlayerGui.DeathGUI.MainFrame.CritFrame.Visible and v.Name == "PanicEffect" then continue end
		if v.Name == "DeathGUI" or not v:IsA("ScreenGui") then continue end
		v.Enabled = false
	end

	local ignoreSoundGroups = {"In-gameGui", "DeathSFX"}
	for _, v in pairs(sns:GetChildren()) do
		if v:IsA("SoundGroup") and not ignoreSoundGroups[v.Name] then
			v.Volume = 0
		end
	end

	local deathCause = pl.Character.CauseOfDeath.Value

	local tableC = {
		["TrailStatic"] = 80,
		["GUIJump"] = 20,
		["Blackout"] = 1
	}
	_static.new(200, 30, deathGui.MainFrame, tableC, { updateRate = 5 }):Play()

	deathSfx:Play()
	backgroundSfx:Play()
	windBackground:Play()

	deathGui.Enabled = true
	deathGui.MainFrame.Visible = true

	task.wait(2)

	local staticEffect = ts:Create(backgroundSfx.ReverbSoundEffect, TweenInfo.new(40), { DryLevel = 8 })
	staticEffect:Play()

	Typewrite(deathCause, deathGui.MainFrame.TheCondemned)
end

pl.CharacterAppearanceLoaded:Connect(function(newChar)
	char = newChar

	backgroundSfx:Stop()
	windBackground:Stop()

	for _, v in sns:GetChildren() do
		if v:IsA("SoundGroup") and v.Name ~= "In-gameGUI" then
			v.Volume = 0.5
		end
	end
 	sns.DeathSFX.Volume = 0

	char:WaitForChild("Humanoid").Died:Once(function()
		DiedAnimation(pl.PlayerGui.DeathGUI)
	end)
end)

sg:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
sg:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
sg:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

repeat
	-- sorry, but no, you can't leave now.
    local disabled = pcall(function()
        sg:SetCore("ResetButtonCallback", false)
    end)
    task.wait()
until disabled

print("preloading animations")
for i, v in pairs(_animList) do
	if type(v) ~= "string" then continue end
	if v == "rbxassetid://" then continue end

	local anim = Instance.new("Animation")
	anim.AnimationId = v

	task.spawn(function()
		local success, err = pcall(function()
			cs:PreloadAsync({anim})
		end)
		anim:Destroy()
		if not success then error("Failed loading animation ".. i.. " with id: ".. v.. ". Stack trace: ".. err) end
	end)
end

print("finished preloading animations")

controlsManager.UpdateControls(controlsManager.DefaultKeys)