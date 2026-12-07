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

local _keyframes = require(rs.VisualEffects.KeyframeCache)

local _binder = require(rs.ValueBinder)

local pl = pls.LocalPlayer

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
task.spawn(function()
	local total = 0
	local loaded = 0

	for i, v in pairs(_animList) do
		if type(v) ~= "string" then continue end
		task.spawn(function()
			local anim = Instance.new("Animation")
			anim.AnimationId = v

			local success, err = pcall(function()
				cs:PreloadAsync({anim})
			end)

			anim:Destroy()
			if not success then error("Failed loading animation ".. i.. " with id: ".. v.. ". Stack trace: ".. err) end
			loaded += 1
		end)
		total += 1
	end

	repeat task.wait() until total == loaded

	_keyframes.preloadDescendants(rs.PreloadedAnimations)
	print("finished preloading animations")
end)

local currentGender = "Female"

local deathMessages = {
	"That guy is a BUM!",
	"Holy damn that was insane",
	"MEDAL CLIP THAT!",
	"Gahdamn",
	"W larps",
	"To larp or not to larp?",
	"I want some apple juice",
	"aw mane",
	"gold is fa",
	"ayo blowing yo sh off wasn't required",
	"ran out of ammo eh?",
	"You stained my suit with your insides!"
}

local respawnMessages = {
	"Try again yo!",
	"Schoolshooter's dream",
	"Lock in.",
	"uta you go this!",
	"zora you got this!",
	"Random you got this!",
	"gold you got this!",
	"ciep you got this!",
	"ingwer you got this!",
	"vibe you got this!",
	"overse you got this!"
}

local genderChange = nil
local respawn = nil

controlsManager.UpdateControls(controlsManager.DefaultKeys)
_binder.Subscribe("Death", function(deathCause)
	controlsManager.ClearUpConnections()
	local deathGui = sg.DeathGUI:Clone()
	deathGui.Parent = pl.PlayerGui

	deathGui.DeathFrame.Visible = true

	deathGui.DeathFrame.Placeholder.Visible,
	deathGui.DeathFrame.CauseOfDeath.Visible, deathGui.DeathFrame.RandomMessage.Visible = false, false, false
	task.wait(1)

	deathGui.DeathFrame.Placeholder.Visible,
	deathGui.DeathFrame.CauseOfDeath.Visible, deathGui.DeathFrame.RandomMessage.Visible = true, true, true

	deathGui.DeathFrame.Placeholder.Text = deathMessages[math.random(1, #deathMessages)]
	deathGui.DeathFrame.CauseOfDeath.Text = deathCause

	task.wait(4)

	ts:Create(deathGui.DeathFrame, TweenInfo.new(1), { BackgroundColor3 = Color3.fromRGB(20, 20, 20) }):Play()
	deathGui.DeathFrame.Placeholder.Visible,
	deathGui.DeathFrame.CauseOfDeath.Visible, deathGui.DeathFrame.RandomMessage.Visible = false, false, false

	task.wait(1.5)

	genderChange:Disconnect()
	respawn:Disconnect()

	deathGui.DeathFrame.Visible = false
	deathGui.RespawnFrame.Visible = true
	deathGui.DeathFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

	deathGui.RespawnFrame.LetsLarp.Active = true
	deathGui.RespawnFrame.GenderButton.Active = true

	deathGui.RespawnFrame.Placeholder.Text = respawnMessages[math.random(1, #respawnMessages)]

	if currentGender == "Female" then
		deathGui.RespawnFrame.GenderButton.Text = "FEMALE"
	else
		deathGui.RespawnFrame.GenderButton.Text = "MALE"
	end

	genderChange = deathGui.RespawnFrame.GenderButton.MouseButton1Click:Connect(function()
		if currentGender == "Female" then
			currentGender = "Male"
			deathGui.RespawnFrame.GenderButton.Text = "MALE"
		else
			currentGender = "Female"
			deathGui.RespawnFrame.GenderButton.Text = "FEMALE"
		end
	end)

	respawn = deathGui.RespawnFrame.LetsLarp.MouseButton1Click:Connect(function()
		rs.RemoteEvents.Death.PleaseRespawnMe:FireServer(currentGender)
		deathGui.RespawnFrame.Visible = false

		deathGui.RespawnFrame.LetsLarp.Active = false
		deathGui.RespawnFrame.GenderButton.Active = false
	end)
end)

local deathGui = sg.DeathGUI:Clone()
deathGui.Parent = pl.PlayerGui

deathGui.RespawnFrame.Visible = true

genderChange = deathGui.RespawnFrame.GenderButton.MouseButton1Click:Connect(function()
	if currentGender == "Female" then
		currentGender = "Male"
		deathGui.RespawnFrame.GenderButton.Text = "MALE"
	else
		currentGender = "Female"
		deathGui.RespawnFrame.GenderButton.Text = "FEMALE"
	end
end)

respawn = deathGui.RespawnFrame.LetsLarp.MouseButton1Click:Connect(function()
	rs.RemoteEvents.Death.PleaseRespawnMe:FireServer(currentGender)
	deathGui.RespawnFrame.Visible = false

	deathGui.RespawnFrame.LetsLarp.Active = false
	deathGui.RespawnFrame.GenderButton.Active = false
end)