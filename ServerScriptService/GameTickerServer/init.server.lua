local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local cs = game:GetService("ContentProvider")

print("Preloading animations server-side")
for i, v in pairs(require(rs.Animations)) do
    if type(v) ~= "string" then continue end
	if v == "rbxassetid://" then continue end

	local anim = Instance.new("Animation")
	anim.AnimationId = v

	task.spawn(function()
		local success, err = pcall(function()
			cs:PreloadAsync({anim})
		end)
		anim.Parent = rs.PreloadedAnimations
		anim.Name = i
		if not success then error("Failed loading animation ".. i.. " with id: ".. v.. ". Stack trace: ".. err) end
	end)
end

rs.AudioHandler:SetAttribute("RandomSeed", math.random(1, 10000000))
print("finished preloading animations server-side")