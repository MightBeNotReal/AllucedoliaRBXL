local rs = game:GetService("ReplicatedStorage")
local cs = game:GetService("ContentProvider")

local _keyframes = require(rs.VisualEffects.KeyframeCache)

print("Preloading animations server-side")
task.spawn(function()
	local _animList = require(rs.Animations)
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
			anim.Parent = rs.PreloadedAnimations
			anim.Name = i
			if not success then error("Failed loading animation ".. i.. " with id: ".. v.. ". Stack trace: ".. err) end
			loaded += 1
		end)
		total += 1
	end

	repeat task.wait() until total == loaded

	_keyframes.preloadDescendants(rs.PreloadedAnimations)
	print("finished preloading animations server-side")
end)
rs.AudioHandler:SetAttribute("RandomSeed", math.random(1, 10000000))