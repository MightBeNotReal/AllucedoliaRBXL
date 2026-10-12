local rs = game:GetService("ReplicatedStorage")
local ds = game:GetService("Debris")

local module = {}
module.__index = module

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.CollisionGroup = "Default"
params.FilterDescendantsInstances = {workspace:WaitForChild("GorDebris")}

local function update(plane, offset, rayRange, rayParams)
	rayParams = rayParams or params

	local size = plane.Size
	local up = plane.CFrame.UpVector
	local down = -up * rayRange
	local upward = up * rayRange
	local topDown = -up * (rayRange * 2)

	local successes = {}
	local failures = {}
	local counts = {}
	local highestPart, highestNum = nil, 0

	for _, bone in ipairs(plane:GetChildren()) do
		if not bone:IsA("Bone") then continue end

		local origPos = bone:GetAttribute("OriginalPosition")
		if origPos == nil then
			origPos = bone.Position / size
			bone:SetAttribute("OriginalPosition", origPos)
		end

		local localPos = origPos * size
		bone.Position = localPos

		local origin = bone.WorldPosition
		local result = workspace:Raycast(origin, down, rayParams)
			or workspace:Raycast(origin, upward, rayParams)
			or workspace:Raycast(origin + upward, topDown, rayParams)

		if result then
			bone.WorldPosition = result.Position + result.Normal * offset
			successes[#successes + 1] = { bone = bone, localPos = localPos, surface = result.Position }

			local inst = result.Instance
			local n = (counts[inst] or 0) + 1
			counts[inst] = n
			if n > highestNum then
				highestNum, highestPart = n, inst
			end
		else
			failures[#failures + 1] = { bone = bone, localPos = localPos, origin = origin }
		end
	end

	if #successes > 0 then
		for _, fail in ipairs(failures) do
			-- Nearest successful bone, measured in the plane's local space.
			local nearest, nearestDistSq = nil, math.huge
			for _, s in ipairs(successes) do
				local d = fail.localPos - s.localPos
				local distSq = d:Dot(d)
				if distSq < nearestDistSq then
					nearestDistSq, nearest = distSq, s
				end
			end

			local toTarget = nearest.surface - fail.origin
			local dist = toTarget.Magnitude
			local result
			if dist > 1e-4 then
				result = workspace:Raycast(fail.origin, toTarget.Unit * (dist + offset * 2 + 0.05), params)
			end

			if result then
				fail.bone.WorldPosition = result.Position + result.Normal * offset
			else
				fail.bone.WorldPosition = nearest.bone.WorldPosition
			end
		end
	end

	return highestPart
end

function module.new(quality)
	local self = setmetatable({
        OverlayInstance = rs.Effects["Overlay_"..quality]:Clone()
    }, module)

	ds:AddItem(self.OverlayInstance, 60)
	return self, self.OverlayInstance
end

function module:Update(offset, rayRange, rayParams) return update(self.OverlayInstance, offset, rayRange, rayParams) end

return module