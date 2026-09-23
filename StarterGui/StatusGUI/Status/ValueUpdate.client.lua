local ts = game:GetService("TweenService")

local player = game.Players.LocalPlayer
local character = player.Character
local hum = character:WaitForChild("Humanoid")

local lastHp = 100
local absoluteXFull = script.Parent.Bar.Progress.Size.X.Scale
local y = script.Parent.Bar.Progress.Size.Y.Scale

while true do
	if hum.Health ~= lastHp then
		ts:Create(script.Parent.Bar.Progress, TweenInfo.new(0.8), { Size = UDim2.fromScale(absoluteXFull * hum.Health / 100, y) }):Play()
		script.Parent.Placeholder.Value.Text = string.format(">STATE: %.1f%%", hum.Health)

		lastHp = hum.Health
	end
	task.wait(1)
end