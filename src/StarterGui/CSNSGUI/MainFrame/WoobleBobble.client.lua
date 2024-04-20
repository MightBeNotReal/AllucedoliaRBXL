local userInputService = game:GetService("UserInputService")
local runService = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")

local GUI = script.Parent
local GUIPos = GUI.Position

local player = pl.LocalPlayer
local Humanoid = player.Character:WaitForChild("Humanoid")

function Lerp(a, b, m)
	return a + (b - a) * m
end

local swayX, swayY = 0, 0;
local bobbleX, bobbleY = 0, 0

local SWAY_SPEED = 5
local stateModifier = 7

local stopped = false

local PDA = false
local animBlocked = false

local function checkStopped()
	if PDA == true or animBlocked == true then
		stopped = true
	else
		stopped = false
	end
end

function RenderStep(dt)
	local magnitude = Humanoid.MoveDirection.Magnitude
	
	local currentTime = tick()
	if magnitude > 0 and stopped == false then
		bobbleX = math.cos(currentTime * 10) * stateModifier
		bobbleY = math.abs(math.sin(currentTime * 10)) * stateModifier
	else
		bobbleX = 0
		bobbleY = 0
	end
	
	local delta = userInputService:GetMouseDelta();	

	swayX = Lerp(swayX, (delta.X + bobbleX) * 2, dt * SWAY_SPEED)
	swayY = Lerp(swayY, (delta.Y + bobbleY) * 2, dt * SWAY_SPEED)

	GUI.Position = GUIPos + UDim2.fromOffset(swayX, swayY)
end

runService.RenderStepped:Connect(RenderStep)

rs.RemoteEvents.Movement.BobbleEvent.OnClientEvent:Connect(function(state)
	if state == "Began" then
		stateModifier = 12
	elseif state == "Ended" then
		stateModifier = 7
	end
end)

rs.RemoteEvents.Inventory.ClientBindables.PDAPullOut.Event:Connect(function(Player)
	if player ~= Player then return end
	PDA = not PDA
	checkStopped()
end)

rs.RemoteEvents.Injuries.UpdateUIBobble.OnClientEvent:Connect(function(Player)
	if player ~= Player then return end
	animBlocked = not animBlocked
	checkStopped()
end)