local ENABLE_DELAY = 1 / 60

local function flashEnd(c): number
	local p = c.params
	local e = c.start + (p.LimbDelay or 0) + p.FlashlightDuration
	return c.stopAt and math.min(e, c.stopAt) or e
end

return {
	blendOut = 0.4,

	apply = function(c)
		local A, B = c.params.MotorA, c.params.MotorB
		if not (A.Parent and B.Parent and B.Part1) then return end

		A.Part1 = B.Part1
		local fe = flashEnd(c)

		if c.now < fe then
			A.Enabled = false
			B.Enabled = true
		else
			B.Enabled = false
			if not c.stopAt then
				local needsDelay = B.Part0.Name == "Right Leg" or B.Part0.Name == "Torso"
				if c.now >= fe + (needsDelay and ENABLE_DELAY or 0) then A.Enabled = true end
			end
		end
	end,

	release = function(p, reason)
		if reason == "Stopped" then return end
		p.MotorB.Enabled = false
		p.MotorA.Enabled = true
	end,

	tracks = {
		{
			motors = function(p) return { p.LimbMotor } end,
			duration = function(p) return p.LimbDuration end,
			pose = function(c)
				local p = c.params
				local limb, B = p.LimbMotor, p.MotorB
				if not B.Part1 then return end

				local rest = c.rest(limb).C1
				local flashlightPos = B.Part1.Position
				local shoulderPos = (limb.Part0.CFrame * limb.C0 * rest:Inverse()).Position

				local add = Vector3.zero
				if p.Crouched then
					add = p.PickUp and Vector3.new(-0.5, 0, 0.4) or Vector3.new(-0.6, 0, 1.2)
				end

				local delta = flashlightPos - shoulderPos
				local extendedCF = CFrame.lookAt(shoulderPos, flashlightPos) + delta * (delta.Magnitude * 0.5)
				local target = extendedCF:Inverse() * limb.Part0.CFrame * limb.C0

				limb.C1 = rest:Lerp(target, 1 - math.exp(-c.t)) + add * math.clamp(c.alpha * 1.5, 0, 1)
			end,
		},
		{
			motors = function(p) return { p.MotorB } end,
			delay = function(p) return p.LimbDelay or 0 end,
			duration = function(p) return p.FlashlightDuration end,
			pose = function(c)
				local p = c.params
				local A, B = p.MotorA, p.MotorB

				local worldPart1 = A.Part0.CFrame * A.C0 * A.Transform * A.C1:Inverse()
				local targetC1 = worldPart1:Inverse() * B.Part0.CFrame * B.C0 * B.Transform

				B.C1 = c.rest(B).C1:Lerp(targetC1, c.alpha)
			end,
		},
	},
}