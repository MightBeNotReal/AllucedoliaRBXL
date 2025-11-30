-- Gradually regenerates the Humanoid's Health over time.

local REGEN_RATE = 10 
local REGEN_STEP = 1 

--------------------------------------------------------------------------------

local Character = script.Parent
local Humanoid = Character:WaitForChild'Humanoid'

--------------------------------------------------------------------------------

while true do
	while Humanoid.Health < Humanoid.MaxHealth do
		task.wait(REGEN_RATE)
		
		if Humanoid.Health >= Humanoid.MaxHealth * 0.9 then
			Humanoid.Health = math.min(Humanoid.Health + REGEN_STEP, Humanoid.MaxHealth)
		end
	end
	
	Humanoid.HealthChanged:Wait()
end