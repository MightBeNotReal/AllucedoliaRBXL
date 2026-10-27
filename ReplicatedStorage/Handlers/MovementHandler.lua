--!native
local Simulation = {}

local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local _walkState = require(rs.Handlers.WalkStateHandler)

local _audio = require(rs.AudioHandler)
local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)
local _animList = require(rs.Animations)
local _animations = require(rs.VisualEffects.AnimatingModule)

local serverConfig = require(rs.ServerConfig)
local netHelpers = require(rs.NetworkingHelpers)

local _shake = require(rs.VisualEffects.CameraShake)

local TURN_BASE_RATE = 5.4
local HEAD_MAX_VERT_ROT = 30

local activeCharacters: { [Player]: Part } = {}
local characterTurnAnimData = {}

local playerInputs: { [Player]: {InputAction} } = {}
local playersHoldingSprint: { [Player]: {boolean} }  = {}
local roots: { [Player]: BasePart } = {}

local movementRayParams = RaycastParams.new()
movementRayParams.RespectCanCollide = true
movementRayParams.FilterType = Enum.RaycastFilterType.Exclude

local idleAnims = {
	["standing"] = {
		{
			anim = _animList.GetAnimationInstance("IdleStanding"),
		},
		{
			anim = _animList.GetAnimationInstance("IdleStandingArms"),
		},
		{
			anim = _animList.GetAnimationInstance("IdleStandingArmsBehind"),
		},
	},
	["walking"] = {
		{
			anim = _animList.GetAnimationInstance("IdleWalkingArmsFree"),
			speed = 17.5
		},
		{
			anim = _animList.GetAnimationInstance("IdleWalkingBothArms"),
			speed = 17.5
		},
		{
			anim = _animList.GetAnimationInstance("IdleWalking"),
			speed = 17.5
		},
	},
	["running"] = {
		{
			anim = _animList.GetAnimationInstance("IdleRunning"),
			speed = 16
		},
	},
	["sideStepping"] = {
		{
			anim = _animList.GetAnimationInstance("IdleSidestepping"),
			speed = 22
		},
	},
	["backtrack"] = {
		{
			anim = _animList.GetAnimationInstance("IdleBacktracking"),
			speed = 19
		},
	},
	["prone"] = {
		{
			anim = _animList.GetAnimationInstance("IdleProne"),
			speed = 8
		},
		{
			anim = _animList.GetAnimationInstance("IdleProneArms"),
			speed = 8
		},
	}
}

local legAnims = {
	["walkFrontRight"] = {
		anim = _animList.GetAnimationInstance("WalkFrontwardsRight"),
		producesFootsteps = true,
		speed = 14
	},
	["walkFrontLeft"] = {
		anim = _animList.GetAnimationInstance("WalkFrontwardsLeft"),
		producesFootsteps = true,
		speed = 14
	},
	["walkBackRight"] = {
		anim = _animList.GetAnimationInstance("WalkBackwardsRight"),
		producesFootsteps = true,
		speed = 14
	},
	["walkBackLeft"] = {
		anim = _animList.GetAnimationInstance("WalkBackwardsLeft"),
		producesFootsteps = true,
		speed = 14
	},
	["walkLeft"] = {
		anim = _animList.GetAnimationInstance("WalkLeft"),
		producesFootsteps = true,
		speed = 11.5
	},
	["walkRight"] = {
		anim = _animList.GetAnimationInstance("WalkRight"),
		producesFootsteps = true,
		speed = 11.5
	},
	["runRight"] = {
		anim = _animList.GetAnimationInstance("RunRight"),
		producesFootsteps = true,
		speed = 15.5
	},
	["runLeft"] = {
		anim = _animList.GetAnimationInstance("RunLeft"),
		producesFootsteps = true,
		speed = 15.5
	},
}

local crouchAnims = {
	["crouching"] = {
		{
			anim = _animList.GetAnimationInstance("IdleStandingCrouched"),
		},
		{
			anim = _animList.GetAnimationInstance("IdleStandingArmsCrouched"),
		},
	},
	["walking"] = {
		{
			anim = _animList.GetAnimationInstance("IdleWalkingCrouched"),
			speed = 16
		},
		{
			anim = _animList.GetAnimationInstance("IdleWalkingArmsCrouched"),
			speed = 16
		},
	},
	["backtrack"] = {
		{
			anim = _animList.GetAnimationInstance("IdleBacktrackingCrouched"),
			speed = 12
		},
	},
	["sidestepping"] = {
		{
			anim = _animList.GetAnimationInstance("IdleSidesteppingCrouched"),
			speed = 15
		},
	},
	["run"] = {
		{
			anim = _animList.GetAnimationInstance("CoverRunningIdle"),
			speed = 14
		},
	}
}

local crouchLegAnims = {
	["walkFrontRight"] = {
		anim = _animList.GetAnimationInstance("WalkFrontwardsRightCrouched"),
		producesFootsteps = true,
		speed = 16
	},
	["walkFrontLeft"] = {
		anim = _animList.GetAnimationInstance("WalkFrontwardsLeftCrouched"),
		producesFootsteps = true,
		speed = 16
	},
	["walkBackRight"] = {
		anim = _animList.GetAnimationInstance("WalkBackwardsRightCrouched"),
		producesFootsteps = true,
		speed = 18
	},
	["walkBackLeft"] = {
		anim = _animList.GetAnimationInstance("WalkBackwardsLeftCrouched"),
		producesFootsteps = true,
		speed = 18
	},
	["walkLeft"] = {
		anim = _animList.GetAnimationInstance("WalkLeftCrouched"),
		producesFootsteps = true,
		speed = 12
	},
	["walkRight"] = {
		anim = _animList.GetAnimationInstance("WalkRightCrouched"),
		producesFootsteps = true,
		speed = 12
	},
	["runRight"] = {
		anim = _animList.GetAnimationInstance("RunRightCrouched"),
		producesFootsteps = true,
		speed = 12
	},
	["runLeft"] = {
		anim = _animList.GetAnimationInstance("RunLeftCrouched"),
		producesFootsteps = true,
		speed = 12
	},
}

local proneAnims = {
	["crawlFrontwardsRight"] = {
		anim = _animList.GetAnimationInstance("CrawlFrontwardsRight"),
		producesFootsteps = true,
		speed = 10
	},
	["crawlFrontwardsLeft"] = {
		anim = _animList.GetAnimationInstance("CrawlFrontwardsLeft"),
		producesFootsteps = true,
		speed = 10
	},
	["crawlSidewaysRight"] = {
		anim = _animList.GetAnimationInstance("CrawlSidewaysRight"),
		producesFootsteps = true,
		speed = 8
	},
	["crawlSidewaysLeft"] = {
		anim = _animList.GetAnimationInstance("CrawlSidewaysLeft"),
		producesFootsteps = true,
		speed = 8
	},
	["crawlBackwardsRight"] = {
		anim = _animList.GetAnimationInstance("CrawlBackwardsRight"),
		producesFootsteps = true,
		speed = 6.5
	},
	["crawlBackwardsLeft"] = {
		anim = _animList.GetAnimationInstance("CrawlBackwardsLeft"),
		producesFootsteps = true,
		speed = 6.5
	},
}

local Angles = CFrame.Angles

local function flatYaw(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function wrapPi(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local scuffTimeLimits: { [Player]: number } = {}
local scuffsByMaterial = {
    ["Brick"] = "Metal",
    ["Cobblestone"] = "Metal",
    ["Concrete"] = "Metal",
    ["Corroded Metal"] = "Metal",
    ["Diamond"] = "Metal",
    ["Fabric"] = "Metal",
    ["Foil"] = "Metal",
    ["Granite"] = "Metal",
    ["Grass"] = "Metal",
    ["Ice"] = "Metal",
    ["Marble"] = "Metal",
    ["Metal"] = "Metal",
    ["Pebble"] = "Metal",
    ["Sand"] = "Metal",
    ["Splash"] = "Metal",
    ["Tile"] = "Metal",
    ["Wood"] = "Metal",
    ["WoodPlanks"] = "Metal"
}

local normalVolumeValues = {
    ["Brick"] = 0.7,
    ["Cobblestone"] = 0.7,
    ["Concrete"] = 0.7,
    ["Corroded Metal"] = 0.5,
    ["Diamond"] = 0.7,
    ["Fabric"] = 0.7,
    ["Foil"] = 0.7,
    ["Granite"] = 0.7,
    ["Grass"] = 0.5,
    ["Ice"] = 0.7,
    ["Marble"] = 0.7,
    ["Metal"] = 0.6,
    ["Pebble"] = 0.7,
    ["Sand"] = 0.5,
    ["Splash"] = 0.7,
    ["Tile"] = 0.7,
    ["Wood"] = 0.7,
    ["WoodPlanks"] = 0.7
}

local soundByItem = {
    ["VelesPrecisionRifle"] = {"Weapons", "GunHandling"}
}

Simulation.CharacterOpts = {}
Simulation.CharacterLegStates = {}
Simulation.CharacterLimbData = {}
Simulation.CharacterAnimations = {}

local MAX_LEG_TILT   = math.rad(30)
local MAX_LEG_OFFSET = 1.2
local LEG_LERP_SPEED = 1.4

local ARM_FACTOR_X = 0.3
local ARM_FACTOR_Z = 0.07

local function safeRandom(character, min, max)
	local characterSeed = character.HumanoidRootPart:GetAttribute("AnimationSeed")
    return netHelpers.networkSafeRange(min, max, characterSeed)
end

local function getAnimationTrack(character, id)
	local anim = Simulation.CharacterAnimations[character][id]
	if not anim then return end
	return character.Humanoid.Animator:GetTrackByAnimationId(anim.anim.AnimationId)
end

local function playAnimation(character, id, name, animName, transitionTime)
	local anim = Simulation.CharacterAnimations[character][id]
	if not anim then
		Simulation.CharacterAnimations[character][id] = {}
		anim = Simulation.CharacterAnimations[character][id]
	end

	if name == anim.name then return end
	if anim.anim then
		local track = anim.track or getAnimationTrack(character, id)
		if track then
			track:Stop(transitionTime)
			task.delay(transitionTime, function() track:Destroy() end)
			if id == "main" then
				local lastFoot = "Right"
				if characterTurnAnimData[character]["LastFoot"] == "Right" then lastFoot = "Left" end
				characterTurnAnimData[character]["LastFoot"] = lastFoot
			end
		end
	end

	if animName["speed"] then
		anim.baseSpeed = id == "main" and animName.speed or animName.speed - 2.5
	end

	anim.name = name
	anim.anim = animName.anim

	local newTrack: AnimationTrack = character.Humanoid.Animator:LoadAnimation(anim.anim)
	anim.track = newTrack

	local priority = Enum.AnimationPriority.Idle
	if id == "tool" then
		priority = Enum.AnimationPriority.Action
	elseif _walkState.IsCrouching(character) and id == "idle" then
		priority = Enum.AnimationPriority.Movement
	end

	newTrack.Priority = priority
	newTrack.Looped = true
	newTrack:Play(transitionTime)

	if _walkState.IsProne(character) then
		task.defer(function()
			if id == "main" and animName.producesFootsteps then
				local connects = Simulation.CharacterAnimations[character]["FootstepConnects"]
				if not connects then
					connects = {}
					Simulation.CharacterAnimations[character]["FootstepConnects"] = connects
				end

				task.spawn(function()
					local thoseToKill = {}
					for i, vv in ipairs(connects) do thoseToKill[i] = vv end
					task.wait(0.4)
					for _, vv in ipairs(thoseToKill) do vv:Disconnect() end
				end)

				local player = pls:GetPlayerFromCharacter(character)
				connects[1] = newTrack:GetMarkerReachedSignal("leftDown"):Connect(function()
					if rns:IsServer() then
						Simulation.CharacterAnimations[character]["FootstepBuffer"]:play(character["Left Leg"], 0.005)
						if safeRandom(character, 0, 100) <= 24 then
							task.delay(safeRandom(character, 50, 150) / 100,
								_audio.playOnce, rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material] or "Metal".. "Scuff", character["Left Leg"], 0.02)
						end
					end
					characterTurnAnimData[character]["LastFoot"] = "Left"
				end)

				connects[2] = newTrack:GetMarkerReachedSignal("leftShrug"):Connect(function()
					if rns:IsServer() then
						_audio.playOnce(rs.Sounds.Movement, "Crawling", character["Left Leg"], 0.14)
						if require(player.PlayerData).CurrentItem ~= "NONE" then
							local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
							_audio.playOnce(rs.Sounds[soundData[1]], soundData[2], character.Torso, 0.35)
						end
					end
				end)

				connects[3] = newTrack:GetMarkerReachedSignal("rightDown"):Connect(function()
					if rns:IsServer() then
						Simulation.CharacterAnimations[character]["FootstepBuffer"]:play(character["Right Leg"], 0.005)
						if safeRandom(character, 0, 100) <= 24 then
							task.delay(safeRandom(character, 50, 150) / 100,
								_audio.playOnce, rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material] or "Metal".. "Scuff", character["Right Leg"], 0.02)
						end
					end
					characterTurnAnimData[character]["LastFoot"] = "Right"
				end)

				connects[4] = newTrack:GetMarkerReachedSignal("rightShrug"):Connect(function()
					if rns:IsServer() then
						_audio.playOnce(rs.Sounds.Movement, "Crawling", character["Right Leg"], 0.14)
						if require(player.PlayerData).CurrentItem ~= "NONE" then
							local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
							_audio.playOnce(rs.Sounds[soundData[1]], soundData[2], character.Torso, 0.35)
						end
					end
				end)
			end
		end)
	else
		task.defer(function()
			if id == "main" and animName.producesFootsteps then
				local connects = Simulation.CharacterAnimations[character]["FootstepConnects"]
				if not connects then
					connects = {}
					Simulation.CharacterAnimations[character]["FootstepConnects"] = connects
				end

				task.spawn(function()
					local thoseToKill = {}
					for i, vv in ipairs(connects) do thoseToKill[i] = vv end
					task.wait(0.4)
					for _, vv in ipairs(thoseToKill) do vv:Disconnect() end
				end)

				connects[1] = newTrack:GetMarkerReachedSignal("leftStep"):Connect(function(loudness)
					local material = character.Humanoid.FloorMaterial.Name
					local materialVolume = normalVolumeValues[material] or 0.6

					if rns:IsServer() then
						Simulation.CharacterAnimations[character]["FootstepBuffer"]:play(character["Left Leg"], materialVolume * loudness)
						if safeRandom(character, 0, 100) <= 9 then
							task.delay(safeRandom(character, 50, 150) / 100,
								_audio.playOnce, rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material] or "Metal".. "Scuff", character["Left Leg"], 0.07)
						end
					end
					characterTurnAnimData[character]["LastFoot"] = "Left"
				end)

				connects[2] = newTrack:GetMarkerReachedSignal("rightStep"):Connect(function(loudness)
					local material = character.Humanoid.FloorMaterial.Name
					local materialVolume = normalVolumeValues[material] or 0.6

					if rns:IsServer() then
						Simulation.CharacterAnimations[character]["FootstepBuffer"]:play(character["Right Leg"], materialVolume * loudness)
						if safeRandom(character, 0, 100) <= 9 then
							task.delay(safeRandom(character, 50, 150) / 100,
								_audio.playOnce, rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material] or "Metal".. "Scuff", character["Right Leg"], 0.07)
						end
					end
					characterTurnAnimData[character]["LastFoot"] = "Right"
				end)
			end
		end)
	end
end

local function killAnim(character, id, transitionTime)
	local anim = Simulation.CharacterAnimations[character][id]
	if not anim then return end

	local track = anim.track or getAnimationTrack(character, id)

	if track then track:Stop(transitionTime) task.delay(transitionTime, function() track:Destroy() end) end
	Simulation.CharacterAnimations[character][id] = nil
end

local HISTORY_SECONDS = 1
local MAX_REWIND = 0.25

local positionHistory: { [Player]: { { t: number, cf: CFrame } } } = {}
local function recordHistory(rplayer: Player, t: number, cf: CFrame)
	local h = positionHistory[rplayer]
	if not h then
		h = {}
		positionHistory[rplayer] = h
	end
	table.insert(h, { t = t, cf = cf })
	while #h > 0 and t - h[1].t > HISTORY_SECONDS do
		table.remove(h, 1)
	end
end

local function getRewoundCFrame(rplayer: Player, t: number): CFrame?
	local h = positionHistory[rplayer]
	if not h or #h == 0 then return nil end
	if t <= h[1].t then return h[1].cf end
	for i = #h, 2, -1 do
		local a, b = h[i - 1], h[i]
		if t >= a.t then
			local alpha = (t - a.t) / math.max(b.t - a.t, 1e-6)
			return a.cf:Lerp(b.cf, math.clamp(alpha, 0, 1))
		end
	end
	return h[#h].cf
end

local function withRewoundParts(shooter: Player, shotTime: number, callback: () -> any): any
	local now = time()
	local rewindTo = math.clamp(shotTime, now - MAX_REWIND, now)

	local saved: { [Part]: CFrame } = {}
	for rplayer: Player, part: Part in pairs(activeCharacters) do
		if rplayer ~= shooter then
			local cf = getRewoundCFrame(rplayer, rewindTo)
			if cf then
				saved[part] = part.CFrame
				part.CFrame = cf
			end
		end
	end

	local ok, result = pcall(callback)

	for part, cf in pairs(saved) do
		part.CFrame = cf
	end

	if not ok then
		warn(result)
		return nil
	end
	return result
end

local function Lerp(a, b, t)
	return a + (b - a) * t
end

local function handlePredicting(player: Player, networkPart: Part)
	return networkPart.CFrame
end

local function lerpHRPRotation(hrp: BasePart, targetCf: CFrame, alpha: number)
    local position = hrp.Position
    local targetRotation = targetCf.Rotation
    local currentRotation = hrp.CFrame.Rotation

    hrp.CFrame = CFrame.new(position) * currentRotation:Lerp(targetRotation, alpha)
end

local legRaycastParams = RaycastParams.new()
legRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

local function stepCharacter(rplayer, dt, networkPart)
	local character = rplayer.Character
	if not character then return end

	local humanoid = character.Humanoid
	local hrp = roots[rplayer]

	if not hrp or not humanoid or humanoid.Health <= 0 then return end

	local cameraData = rplayer:GetCameraState()

	local cameraCFrame = cameraData.CFrame
	if rns:IsClient() then cameraCFrame = workspace.CurrentCamera.CFrame end

	local hrpLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit
	local camLook = Vector3.new(cameraCFrame.LookVector.X, 0, cameraCFrame.LookVector.Z).Unit

	local dot = hrpLook:Dot(camLook)
	local angle = math.acos(math.clamp(dot, -1, 1))

	local camDirection = hrp.CFrame:ToObjectSpace(cameraCFrame).LookVector

	local targetLeft = CFrame.new()
	local targetRight = CFrame.new()

	local allTheBlocks = {}
	for _, v in ipairs(rns:IsClient() and _checker.CurrentBlocks or _checker.CurrentBlocks[rplayer]) do allTheBlocks[v.identifier] = v.blockGroup end

	local aimingRight = allTheBlocks["AimingAnimationRight"]
	local additionals = false
	local weaponItem = false
	local aiming = false

	local limbData = Simulation.CharacterLimbData[character]

	for i, v in pairs(Simulation.CharacterAnimations[character]["LastLimbCFrames"]) do
		local lastSound, cf = v[1], v[2]
		if lastSound + 0.7 > time() then continue end

		local part = character[i]
		local torso = character["Torso"]

		local currentCFrame = torso.CFrame:ToObjectSpace(part.CFrame)
		local lastCFrame = torso.CFrame:ToObjectSpace(cf)

		local difference = (currentCFrame.Position - lastCFrame.Position).Magnitude
		Simulation.CharacterAnimations[character]["LastLimbCFrames"][i] = {time(), part.CFrame}

		if difference >= 6 then
			task.defer(function() _audio.playOnce(rs.Sounds.Movement, "SmallMovement", part, difference / 96) end)
		end
	end

	local originalTransformR = limbData["RShoulder"].origC0
	if aimingRight then
		allTheBlocks["AimingAnimationRight"] = nil

		for i, v in pairs(allTheBlocks) do
			if i == "AimingGun" then aiming = true end

			if v == "Weapon" then
				weaponItem = true
				allTheBlocks[i] = nil
			end

			if aiming and weaponItem then break end
		end

		local proneFactor = allTheBlocks["Prone"] and weaponItem and 90 or 0
		local rotation
		if weaponItem and not aiming then
			if proneFactor ~= 0 then
				rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * 0.25,
						0, math.asin(camDirection.Y) * ARM_FACTOR_Z * 0.25)
			else
				rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * 0.5, 0,
						math.asin(camDirection.Y) * ARM_FACTOR_Z * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4
			rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * xFactor, 0,
					math.clamp(math.asin(camDirection.Y) * ARM_FACTOR_Z * 14, -0.95, 0.95) + math.rad(proneFactor))
		end

		targetRight = originalTransformR * rotation
	else
		targetRight = originalTransformR * Angles(math.asin(camDirection.X) * ARM_FACTOR_X, 0, math.asin(camDirection.Y) * ARM_FACTOR_Z * 0.4)
	end

	local originalTransformL = limbData["LShoulder"].origC0

	local aimingLeft = allTheBlocks["AimingAnimationLeft"]
	if aimingLeft and not allTheBlocks["RadioAdditional"] then
		allTheBlocks["AimingAnimationLeft"] = nil

		for i, _ in pairs(allTheBlocks) do
			if i == "AddFlashEnabled" then
				additionals = true
				allTheBlocks[i] = nil
			end
			if additionals then break end
		end

		local proneFactor = allTheBlocks["Prone"] and weaponItem and -85 or 0
		local rotation
		if weaponItem and not aiming and not additionals then
			if proneFactor ~= 0 then
				rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * 0.25,
						0, math.asin(camDirection.Y) * -ARM_FACTOR_Z * 0.25)
			else
				rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * 0.5, 0,
						math.asin(camDirection.Y) * -ARM_FACTOR_Z * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4
			rotation = Angles(math.asin(camDirection.X) * ARM_FACTOR_X * xFactor, 0,
					math.clamp(math.asin(camDirection.Y) * -ARM_FACTOR_Z * 14, -0.95, 0.95) + math.rad(proneFactor))
		end

		targetLeft = originalTransformL * rotation
	else
		targetLeft = originalTransformL * Angles(math.asin(camDirection.X) * ARM_FACTOR_X, 0, math.asin(camDirection.Y) * -ARM_FACTOR_Z * 0.4)
	end

	local neckC0 = limbData["Neck"].lastC0
	local neck = limbData["Neck"].joint
	if Simulation.CharacterOpts[character]["AllowHeadRotation"] then
		local proneFactor =
			allTheBlocks["Prone"]
			and weaponItem
			and aiming
			and allTheBlocks["ShoulderAimIntent"]
			and -90
			or 0

		neckC0 = CFrame.new(0, neck.C0.Y, 0) * Angles(3 * math.pi/2, 0, math.pi)
			* Angles(0, 0, -math.asin(camDirection.X))
			* Angles(math.clamp(-math.asin(camDirection.Y) + math.rad(proneFactor),
			math.rad(-HEAD_MAX_VERT_ROT + proneFactor), math.rad(HEAD_MAX_VERT_ROT)), 0, 0)
	end

	limbData["Neck"].lastC0 = neckC0

	local lerpAlpha = math.clamp(dt * 5, 0, 1)

	local attemptL = _binder.askSomethingBindable("AdditionalLShoulderTransform", targetLeft)
	if attemptL then targetLeft = attemptL end

	local attemptR = _binder.askSomethingBindable("AdditionalRShoulderTransform", targetRight)
	if attemptR then targetRight = attemptR end

	local lastLShoulderTrans, lastRShoulderTrans = limbData["LShoulder"].lastC0, limbData["RShoulder"].lastC0

	local changeValueL = lastLShoulderTrans:Lerp(targetLeft, lerpAlpha)
	local changeValueR = lastRShoulderTrans:Lerp(targetRight, lerpAlpha)

	limbData["LShoulder"].lastC0 = changeValueL
	limbData["RShoulder"].lastC0 = changeValueR

	local moveDirection = humanoid.MoveDirection

	local targetCf = hrp.CFrame

	local lookVector = cameraCFrame.LookVector
	local direction = Vector3.new(lookVector.X, 0, lookVector.Z)

	if direction.Magnitude > 1e-5 then
		direction = direction.Unit
		targetCf = CFrame.lookAt(hrp.Position, hrp.Position + direction)
	end

	if Simulation.CharacterOpts[character]["AllowCharacterMovement"] then
		local ikAlpha = 1 - math.exp(-LEG_LERP_SPEED * dt)

		local function applyRot(c0: CFrame, rot: CFrame): CFrame
			local p = c0.Position
			return CFrame.new(p) * rot * CFrame.new(-p) * c0
		end

		local function solveLeg(origC0: CFrame, state): CFrame
			local torsoCF = character.HumanoidRootPart.CFrame
			local leg: BasePart = state.leg
			local joint: Motor6D = state.joint
			local c1Inv = joint.C1:Inverse()

			local animCF = torsoCF * origC0 * joint.Transform * c1Inv
			local legCF = torsoCF * applyRot(origC0, state.rot) * joint.Transform * c1Inv

			legRaycastParams.FilterDescendantsInstances = {character, workspace.WeaponEffects, workspace.ActiveWeapons, workspace.DroppedItems}
			local result = workspace:Spherecast(legCF.Position + Vector3.yAxis * 3, 0.6,
				Vector3.new(0, -(3 + MAX_LEG_OFFSET), 0), legRaycastParams)

			local targetOffset = Vector3.zero
			local targetRot = CFrame.identity

			if result then
				local normal = result.Normal
				if normal.Y < 0.5 then normal = Vector3.yAxis end

				local up = animCF.UpVector
				local angle = math.min(math.acos(math.clamp(up:Dot(normal), -1, 1)), MAX_LEG_TILT)
				local axis = up:Cross(normal)
				if angle > 1e-4 and axis.Magnitude > 1e-4 then
					targetRot = CFrame.fromAxisAngle(torsoCF:VectorToObjectSpace(axis.Unit), angle)
				end

				local hit = result.Position
				local hs = leg.Size / 2
				local dy = -math.huge
				for _, sx in {-1, 1} do
					for _, sy in {-1, 1} do
						for _, sz in {-1, 1} do
							local p = legCF:PointToWorldSpace(Vector3.new(sx * hs.X, sy * hs.Y, sz * hs.Z))
							local planeY = hit.Y - ((p.X - hit.X) * normal.X + (p.Z - hit.Z) * normal.Z) / normal.Y
							dy = math.max(dy, planeY - p.Y)
						end
					end
				end

				targetOffset = torsoCF:VectorToObjectSpace(Vector3.new(0, dy, 0))
				if targetOffset.Magnitude > MAX_LEG_OFFSET then
					targetOffset = targetOffset.Unit * MAX_LEG_OFFSET
				end
			end

			state.offset = state.offset:Lerp(targetOffset, ikAlpha)
			state.rot = state.rot:Lerp(targetRot, ikAlpha)

			return CFrame.new(state.offset) * applyRot(origC0, state.rot)
		end

		local origLHipTrans, origRHipTrans = limbData["LHip"].origC0, limbData["RHip"].origC0

		local lOffset = solveLeg(origLHipTrans, Simulation.CharacterLegStates[character]["Left"])
		local rOffset = solveLeg(origRHipTrans, Simulation.CharacterLegStates[character]["Right"])

		local turnAnimData = characterTurnAnimData[character]

		if allTheBlocks["BodyAim"] then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local adjustedMovementSpeed = TURN_BASE_RATE * angleFactor
			lerpAlpha = math.clamp(dt * adjustedMovementSpeed, 0, 1)
			lerpHRPRotation(hrp, targetCf, lerpAlpha)

			local camForwardFlat = Vector3.new(cameraCFrame.LookVector.X, 0, cameraCFrame.LookVector.Z).Unit
			local hrpForwardFlat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit

			local camDot = hrpForwardFlat:Dot(camForwardFlat)
			local cross = hrpForwardFlat:Cross(camForwardFlat).Y

			local limit = 0
			if humanoid.WalkSpeed > 18 then limit = 0.27
			elseif humanoid.WalkSpeed < 10 then limit = 0.08
			else limit = 0.15 end

			local targetAngle = math.clamp(math.atan2(cross, camDot), -limit, limit)
			turnAnimData["CurrentAngle"] = turnAnimData["CurrentAngle"] + (targetAngle - turnAnimData["CurrentAngle"]) * lerpAlpha

			limbData["LHip"].lastC0 = lOffset * Angles(0, turnAnimData["CurrentAngle"], 0)
			limbData["RHip"].lastC0 = rOffset * Angles(0, turnAnimData["CurrentAngle"], 0)
		elseif moveDirection.Magnitude > 0 then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local adjustedMovementSpeed = TURN_BASE_RATE * angleFactor
			lerpAlpha = math.clamp(dt * adjustedMovementSpeed, 0, 1)
			lerpHRPRotation(hrp, targetCf, lerpAlpha)

			local moveDirFlat = Vector3.new(moveDirection.X, 0, moveDirection.Z).Unit
			local hrpForwardFlat = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z).Unit

			local moveDirDot = hrpForwardFlat:Dot(moveDirFlat)
			local cross = hrpForwardFlat:Cross(moveDirFlat).Y

			local limit = 0
			if humanoid.WalkSpeed > 18 then limit = 0.27
			elseif humanoid.WalkSpeed < 10 then limit = 0.08
			else limit = 0.15 end

			local targetAngle = math.clamp(math.atan2(cross, moveDirDot), -limit, limit)
			turnAnimData["CurrentAngle"] = turnAnimData["CurrentAngle"] + (targetAngle - turnAnimData["CurrentAngle"]) * lerpAlpha

			limbData["LHip"].lastC0 = lOffset * Angles(0, turnAnimData["CurrentAngle"], 0)
			limbData["RHip"].lastC0 = rOffset * Angles(0, turnAnimData["CurrentAngle"], 0)
		else
			limbData["LHip"].lastC0 = lOffset
			limbData["RHip"].lastC0 = rOffset

			if angle > Simulation.CharacterOpts[character]["TurningAngle"] or aimingRight or aimingLeft then
				local angleFactor = math.clamp(math.min(angle, 0.4) / math.rad(45), 0.5, 3)
				local adjustedMovementSpeed = TURN_BASE_RATE * angleFactor
				lerpAlpha = math.clamp(dt * adjustedMovementSpeed, 0, 1)
				lerpHRPRotation(hrp, targetCf, lerpAlpha)
			end

			if rns:IsClient() then
				if angle > Simulation.CharacterOpts[character]["TurningAngle"] + 0.63 then
					local cs = _shake.new(function(cfShake)
						workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame * cfShake
					end)

					cs:Start()
					cs:ShakeOnce(1, 2, 0.15, 0.45, Vector3.new(0, 0, 0), Vector3.new(1, 1, 1))
				end
			end
		end

		local turnSpeed = math.clamp(angle / math.rad(45), 0.5, 2)
		if angle > Simulation.CharacterOpts[character]["AnimationTurningAngle"] and not allTheBlocks["Prone"] then
			local cross = hrpLook:Cross(camLook)
			local right = cross.Y < 0

			if not latestTurnAnimTrack then
				local prefix = ""
				if allTheBlocks["Crouching"] then prefix = "Crouched" end

				local anim = nil
				if right then
					anim = _animList.GetAnimationInstance(prefix.. "RightTurn")
				else anim = _animList.GetAnimationInstance(prefix.. "LeftTurn") end

				turnAnimData.latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle
				track.Looped = false

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)

			elseif latestTurnAnimTrack and not latestTurnAnimTrack.IsPlaying then
				task.defer(function() latestTurnAnimTrack:Destroy() end)

				local prefix = ""
				if allTheBlocks["Crouching"] then prefix = "Crouched" end

				local anim = nil
				if right then
					anim = _animList.GetAnimationInstance(prefix.. "RightTurn")
				else anim = _animList.GetAnimationInstance(prefix.. "LeftTurn") end

				turnAnimData.latestTurnAnimInst = anim

				local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
				track.Priority = Enum.AnimationPriority.Idle
				track.Looped = false

				latestTurnAnimTrack = track
				track:Play()
				track:AdjustSpeed(turnSpeed)
			end
		end

		if latestTurnAnimTrack then
			latestTurnAnimTrack:AdjustSpeed(turnSpeed)
		end

		if angle <= Simulation.CharacterOpts[character]["AnimationTurningAngle"] / 2
			and latestTurnAnimTrack and latestTurnAnimTrack.IsPlaying then
			latestTurnAnimTrack:Stop(0.6)
			task.delay(0.6, function() latestTurnAnimTrack:Destroy() end)
		end
	end

	local now = time()

	networkPart.CFrame = targetCf
	recordHistory(rplayer, now, networkPart.CFrame)
end

local function stepAnimations(player, character)
	local hrp = character.HumanoidRootPart
	local hum = character.Humanoid

	if not netHelpers.isSimulated(hrp) or not netHelpers.isSimulated(hum.Animator) then return end

	local bodyState = _walkState.GetWalkStateData(player).BodyState
	if hum.MoveDirection.Magnitude >= 0.9 then
		local lookDot = hrp.CFrame.LookVector:Dot(hum.MoveDirection.Unit)
		local moveDir = hrp.CFrame:VectorToObjectSpace(hum.MoveDirection)

		local lastFoot = characterTurnAnimData[character]["LastFoot"]
		if bodyState == "Standing" then
			if lookDot >= 0.1 then
				if hum.WalkSpeed >= 18 then
					playAnimation(character, "main", "run", legAnims["run".. lastFoot], 0.6)
					playAnimation(character, "idle", "running", idleAnims["running"][safeRandom(character, 1, #idleAnims["running"])], 0.6)

					--playToolAnimation(0.6)
				else
					playAnimation(character, "main", "walkFront", legAnims["walkFront".. lastFoot], 0.4)
					playAnimation(character, "idle", "walking", idleAnims["walking"][safeRandom(character, 1, #idleAnims["walking"])], 0.7)
					if moveDir.X >= 0.2 then
						playAnimation(character, "strafe", "walkRight", legAnims["walkRight"], 0.4)
						local targetTrack = getAnimationTrack(character, "strafe")
						if targetTrack then targetTrack:AdjustWeight(0.75) end
					elseif moveDir.X <= -0.2 then
						playAnimation(character, "strafe", "walkLeft", legAnims["walkLeft"], 0.4)
						local targetTrack = getAnimationTrack(character, "strafe")
						if targetTrack then targetTrack:AdjustWeight(0.75) end
					else
						killAnim(character, "strafe", 0.4)
					end
				end
			elseif lookDot <= -0.1 then
				playAnimation(character, "main", "walkBack", legAnims["walkBack".. lastFoot], 0.4)
				playAnimation(character, "idle", "backtrack", idleAnims["backtrack"][safeRandom(character, 1, #idleAnims["backtrack"])], 0.7)
				if moveDir.X >= 0.2 then
					playAnimation(character, "strafe", "walkRight", legAnims["walkRight"], 0.4)
					local targetTrack = getAnimationTrack(character, "strafe")
					if targetTrack then targetTrack:AdjustWeight(0.75) end
				elseif moveDir.X <= -0.2 then
					playAnimation(character, "strafe", "walkLeft", legAnims["walkLeft"], 0.4)
					local targetTrack = getAnimationTrack(character, "strafe")
					if targetTrack then targetTrack:AdjustWeight(0.75) end
				else
					killAnim(character, "strafe", 0.4)
				end
			else
				playAnimation(character, "idle", "sidestep", idleAnims["sideStepping"][safeRandom(character, 1, #idleAnims["sideStepping"])], 0.7)
				if moveDir.X >= 0.1 then
					playAnimation(character, "main", "walkRight", legAnims["walkRight"], 0.4)
				elseif moveDir.X <= -0.1 then
					playAnimation(character, "main", "walkLeft", legAnims["walkLeft"], 0.4)
				end

				killAnim(character, "strafe", 0.4)
			end
			--playToolAnimation(0.4)
		elseif bodyState == "Crouched" then
			if lookDot >= 0.1 then
				if hum.WalkSpeed >= 12 then
					playAnimation(character, "main", "run", crouchLegAnims["run".. lastFoot], 0.8)
					playAnimation(character, "idle", "running", crouchAnims["run"][math.random(1, #crouchAnims["run"])], 0.8)
					--playToolAnimation(0.8)
				else
					playAnimation(character, "main", "walkFront", crouchLegAnims["walkFront".. lastFoot], 0.6)
					playAnimation(character, "idle", "walking", crouchAnims["walking"][math.random(1, #crouchAnims["walking"])], 0.6)
					if moveDir.X >= 0.2 then
						playAnimation(character, "strafe", "walkRight", crouchLegAnims["walkRight"], 0.6)
						local targetTrack = getAnimationTrack(character, "strafe")
						if targetTrack then targetTrack:AdjustWeight(0.75) end
					elseif moveDir.X <= -0.2 then
						playAnimation(character, "strafe", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
						local targetTrack = getAnimationTrack(character, "strafe")
						if targetTrack then targetTrack:AdjustWeight(0.75) end
					else
						killAnim(character, "strafe", 0.6)
					end
				end
			elseif lookDot <= -0.1 then
				playAnimation(character, "main", "walkBack", crouchLegAnims["walkBack".. lastFoot], 0.6)
				playAnimation(character, "idle", "backtrack", crouchAnims["backtrack"][math.random(1, #crouchAnims["backtrack"])], 0.6)
				if moveDir.X >= 0.2 then
					playAnimation(character, "strafe", "walkRight", crouchLegAnims["walkRight"], 0.6)
					local targetTrack = getAnimationTrack(character, "strafe")
					if targetTrack then targetTrack:AdjustWeight(0.75) end
				elseif moveDir.X <= -0.2 then
					playAnimation(character, "strafe", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
					local targetTrack = getAnimationTrack(character, "strafe")
					if targetTrack then targetTrack:AdjustWeight(0.75) end
				else
					killAnim(character, "strafe", 0.6)
				end
			else
				playAnimation(character, "idle", "sidestep", crouchAnims["sidestepping"][math.random(1, #crouchAnims["sidestepping"])], 0.6)
				if moveDir.X >= 0.1 then
					playAnimation(character, "main", "walkRight", crouchLegAnims["walkRight"], 0.6)
				elseif moveDir.X <= -0.1 then
					playAnimation(character, "main", "walkLeft", crouchLegAnims["walkLeft"], 0.6)
				end
			end
			--playToolAnimation(0.6)
		elseif bodyState == "Prone" then
			if lookDot >= 0.1 then
				playAnimation(character, "main", "crawlFrontwards", proneAnims["crawlFrontwards".. lastFoot], 0.5)
			elseif lookDot <= -0.1 then
				playAnimation(character, "main", "crawlBackwards", proneAnims["crawlBackwards".. lastFoot], 0.3)
			else
				if moveDir.X >= 0.1 then
					playAnimation(character, "main", "crawlRight", proneAnims["crawlSidewaysRight"], 0.4)
				elseif moveDir.X <= -0.1 then
					playAnimation(character, "main", "crawlLeft", proneAnims["crawlSidewaysLeft"], 0.4)
				end
			end

			killAnim(character, "idle", 0.6)
			killAnim(character, "strafe", 0.6)
			--playToolAnimation(0.6)
		end
	else
		if bodyState == "Crouched" then
			playAnimation(character, "main", "crouching", crouchAnims["crouching"][safeRandom(character, 1, #crouchAnims["crouching"])], 0.7)
			--playToolAnimation(0.7)
		elseif bodyState == "Prone" then
			playAnimation(character, "main", "prone", idleAnims["prone"][safeRandom(character, 1, #idleAnims["prone"])], 0.7)
			--playToolAnimation(0.7)
		elseif bodyState == "Standing" then
			playAnimation(character, "main", "standing", idleAnims["standing"][safeRandom(character, 1, #idleAnims["standing"])], 0.7)
			--playToolAnimation(0.7)
		end

		killAnim(character, "idle", 0.7)
		killAnim(character, "strafe", 0.4)
	end

	for _, v in pairs(Simulation.CharacterAnimations[character]) do
		if not v.baseSpeed then continue end

		local animSpeed = hum.WalkSpeed / v.baseSpeed
		v.track:AdjustSpeed(animSpeed)
	end
end

local unragdollConnects = {}
local currentlyVulnerableToRagdoll = {}

local function unragdoll(player)
	if unragdollConnects[player] then return end

	movementRayParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

	local unragdollStart;
	unragdollConnects[player] = rns:BindToSimulation(function()
		local raycast = workspace:Spherecast(player.Character.Torso.Position, 0.5, Vector3.new(0, -50, 0), movementRayParams)
		if not raycast then return end

		local distance = (raycast.Position - player.Character.Torso.Position).Magnitude
		if distance < 1 then
			if not unragdollStart then unragdollStart = time() end
			if time() > unragdollStart + 0.2 then
				_walkState.Unragdoll(player, 0.2)
				unragdollConnects[player]:Disconnect()
				unragdollConnects[player] = nil

				task.wait(0.25)

				local upY = player.Character.Torso.CFrame.UpVector.Y
				if upY > 0.5 then
					local oldSide = "Left"
					local cameraDirection = player.Character.HumanoidRootPart.CFrame.LookVector
					local torsoRight = player.Character.Torso.CFrame.RightVector

					local dotProduct = cameraDirection:Dot(torsoRight)

					if dotProduct > 0 then
						oldSide = "Right"
					end
					local side = math.random() >= 0.5 and "Right" or "Left"

					_animations.new(_animList.GetAnimation("GetOffBack".. oldSide.. side), player.Character.Humanoid.Animator, {
						eventCallback = _animations.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "RollingOntoTheBack")
							_checker.RemoveBlock(player, "OnTheBack")

							_walkState.RemoveAdditionalSpeed(player, "OnTheBack")

							if idleAnims[player] then idleAnims[player]:Stop(0.2) idleAnims[player] = nil end
						end,
						speed = 0.75,
						priority = Enum.AnimationPriority.Action2
					}):Play(0.2)
				else
					if idleAnims[player] then idleAnims[player]:Stop(0.2) idleAnims[player] = nil end
					print("Getting up while facing down")
				end

				_checker.AddBlock(player, "GettingUpFromRagdoll", 4, "Movement", true)
				task.delay(1.4, function()
					_checker.RemoveBlock(player, "GettingUpFromRagdoll")
				end)
			end
		else
			unragdollStart = nil
		end
	end, Enum.StepFrequency.Hz60, 1500)
end

local function movementRagdoll(player, time, unragdollAfter, range)
	local assumedPos =
		getRewoundCFrame(player, time() - _binder.ClientDelays[player] or _binder.ClientDelays) or player.Character.HumanoidRootPart.CFrame
	local pushForce = assumedPos.LookVector * range * 50

	local ragdolled = false

	local fallPoint = assumedPos + assumedPos.LookVector * range
	currentlyVulnerableToRagdoll[player] = fallPoint

	movementRayParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

	local fallResult = workspace:Spherecast(fallPoint, 0.5, Vector3.new(0, -50, 0), movementRayParams)
	if fallResult then
		local distance = (fallPoint - fallResult.Position).Magnitude
		if distance > 4 then
			ragdolled = true
			_walkState.Ragdoll(player, player.Character, time, pushForce)
		end
	else
		ragdolled = true
		_walkState.Ragdoll(player, player.Character, time, pushForce)
	end

	if not ragdolled then currentlyVulnerableToRagdoll[player] = nil return end
	task.delay(unragdollAfter, function()
		unragdoll(player)
	end)
end

local actions = {
	["CROUCH"] = function(player, state, additionalCheckToIgnore)
		if _walkState.IsProne(player) then
			if _checker.IsBlockedExceptBatch(player, 3,
				{additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}) then return end
		else
			if _checker.IsBlockedExceptBatch(player, 3,
				{"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional", "AimingGun"}) then return end
		end

		_binder.tellSomethingPredicted("InputHandled", player, 0, "CROUCH", "CROUCH")
		if _walkState.IsCrouching(player) then
			_walkState.UpdateBodyState(player, "Standing")
			_animations.new("CrouchUp", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):Play(0.4)
			stepAnimations(player, player.Character)
		else
			_walkState.UpdateBodyState(player, "Crouched")

			local animId = "CrouchDown"
			local speed = 1
			if _walkState.IsProne(player) then
				animId = "GetUpProne"
				speed = 0.76
			end

			_animations.new(animId, player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action,
				speed = speed
			}):Play(0.4)
			stepAnimations(player, player.Character)
		end
	end,
	["PRONE"] = function(player, state, additionalCheckToIgnore)
		if _checker.HasBlock(player, "RecentlyCrouched") then return end
		if _checker.IsBlockedExceptBatch(player, 3, {"Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}) then return end

		_binder.tellSomethingPredicted("InputHandled", player, 0, "PRONE", "PRONE")
		if _walkState.IsCrouching(player) then
			_walkState.UpdateBodyState(player, "Prone")
			_animations.new("GoProne", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):Play(0.4)
			stepAnimations(player, player.Character)
		else
			_walkState.UpdateBodyState(player, "Crouched")
			_animations.new("GetUpProne", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):Play(0.6)
			stepAnimations(player, player.Character)
		end
	end,
	["SPRINT"] = function(player, state, additionalCheckToIgnore)
		playersHoldingSprint[player] = state
		if playersHoldingSprint[player] then
            if _checker.IsBlockedExceptBatch(player, 3, {additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			local humanoid = player.Character.Humanoid

			if humanoid.MoveDirection.Magnitude <= 0 or
				humanoid.MoveDirection:Dot(player.Character.HumanoidRootPart.CFrame.LookVector) < 0.7 then return end

			_binder.tellSomethingPredicted("InputHandled", player, 0, "SPRINT", "SPRINT")
			_walkState.UpdateRunningState(player)
		else
			_binder.tellSomethingPredicted("InputHandled", player, 0, "SPRINT", "SPRINT")
			if not _checker.HasBlock(player, "Running") then return end

			_walkState.UpdateRunningState(player)
		end
	end,
	["PANIC"] = function(player, state, additionalCheckToIgnore)
		if _checker.HasBlock(player, "Crouching") then return end

		local playerData = require(player.PlayerData)
		if _checker.HasBlock(player, "Prone") then
			if _checker.IsBlockedExceptBatch(player, 3, {"Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			local humanoid = player.Character.Humanoid

			_binder.tellSomethingPredicted("InputHandled", player, 0, "PANIC", "PANIC")

			if playerData.Stamina <= 800 then playerData.Stamina = 0 else
				local available = playerData.MaxStamina - playerData.Stamina
				local alpha = available / 1700
				local amount = 200 * (1 - alpha) + alpha * 600

				playerData.Stamina -= amount
			end

			_walkState.ChangeAdditionalSpeed(player, "GettingUp", -12)
			_checker.AddBlock(player, "GettingUp", 4, "Movement", false)

			-- TODO: ENVIRONMENTAL!!!!!!!
			_animations.new("QuickGetUp".. safeRandom(player.Character, 1, 2), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "GettingUp")
					_checker.RemoveBlock(player, "GettingUp")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					task.delay(1.2, function()
						_checker.RemoveBlock(player, "RecentlyProned")
					end)
				end,
				priority = Enum.AnimationPriority.Action2
			}):Play(0.35)

			_walkState.UpdateBodyState(player, "Standing")
			_binder.tellSomethingPredicted("GettingUp", player, 0)
		else
			if _checker.IsBlockedExceptBatch(player, 3, {"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			if playerData.Stamina <= 500 then playerData.Stamina = 0 else playerData.Stamina -= 200 end

			local humanoid = player.Character.Humanoid

			local relatedCFrame =
				getRewoundCFrame(player, time() - _binder.ClientDelays[player] or _binder.ClientDelays) or player.Character.HumanoidRootPart.CFrame

			movementRayParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}
			local shapecast: RaycastResult =
				workspace:Blockcast(relatedCFrame - relatedCFrame.LookVector * 1.5,
				Vector3.new(3.5, 2.9, 1), relatedCFrame.LookVector * 6.5, movementRayParams)

			if shapecast and shapecast.Instance then return end

			local speed = 1.64
			if _checker.HasBlock(player, "Running") then
				speed = 2.3
				_walkState.UpdateRunningState(player)
			end

			_walkState.ChangeAdditionalSpeed(player, "PanicFalling", -500)
			_checker.AddBlock(player, "PanicFalling", 4, "Movement", false)

			_binder.tellSomethingPredicted("InputHandled", player, 0, "PANIC", "PANIC")

			local anim = _animations.new("PanicFall".. safeRandom(player.Character, 1, 2), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "PanicFalling")
					_checker.RemoveBlock(player, "PanicFalling")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					task.delay(1.2, function()
						_checker.RemoveBlock(player, "RecentlyProned")
					end)
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = speed
			})

			if require(player.PlayerData).CurrentItem ~= "NONE" then
				_animations.new(_animList.GetAnimation(require(player.PlayerData).CurrentItem.Name.. "PanicFallIdle"),
				humanoid.Animator, { speed = speed, priority = Enum.AnimationPriority.Action3 }):Play(0.25)
			end

			movementRagdoll(player, (anim.animTrack.Length - 0.6) / speed, 0.7, 5.5)

			anim:Play(0.25)

			_binder.tellSomethingPredicted("PanicFalling", player, 0)
			_walkState.UpdateBodyState(player, "Prone")
		end
	end,
	["VAULT"] = function(player, state, additionalCheckToIgnore)

	end,
}

local function track(player: Player)
    scuffTimeLimits[player] = time()
	task.spawn(function()
		repeat task.wait() until player:FindFirstChild("PlayerData")
		_walkState.newStateData(player)
	end)

	task.spawn(function()
		local movementContext = player:WaitForChild("Inputs").Movement
		playerInputs[player] = {}
		for _, v in ipairs(movementContext:GetChildren()) do
			table.insert(playerInputs, v.StateChanged:Connect(function(state)
				local additionalCheckToIgnore = ""
				if require(player.PlayerData).CurrentItem ~= "NONE" then
					additionalCheckToIgnore = require(player.PlayerData).CurrentItem.Name.. "Equipped"
				end
				actions[v.Name](player, state, additionalCheckToIgnore)
			end))
		end
	end)

	local function onCharacter(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
        local hrp: BasePart = character:WaitForChild("HumanoidRootPart")

		if rns:IsClient() then rns:SetPredictionMode(hum.Animator, Enum.PredictionMode.On) end

		characterTurnAnimData[character] = {
			["LastTurnAngle"] = 0,
			["CurrentAngle"] = 0,
			["LastFoot"] = "Right"
		}

		Simulation.CharacterOpts[character] = {
			["AllowHeadRotation"] = true,
			["AllowCharacterMovement"] = true,
			["TurningAngle"] = 0.37,
			["AnimationTurningAngle"] = 1.4,
		}

		local neck = character["Torso"]["Neck"]
		local lShoulder, rShoulder = character["Torso"]["Left Shoulder"], character["Torso"]["Right Shoulder"]
		local lHip, rHip = character["Torso"]["Left Hip"], character["Torso"]["Right Hip"]

		Simulation.CharacterLimbData[character] = {
			["Neck"] = { joint = neck, origC0 = neck.C0, lastC0 = neck.C0 },
			["LShoulder"] = { joint = lShoulder, origC0 = lShoulder.C0, lastC0 = lShoulder.C0 },
			["RShoulder"] = { joint = rShoulder, origC0 = rShoulder.C0, lastC0 = rShoulder.C0 },
			["LHip"] = { joint = lHip, origC0 = lHip.C0, lastC0 = lHip.C0 },
			["RHip"] = { joint = rHip, origC0 = rHip.C0, lastC0 = rHip.C0 },
		}

		Simulation.CharacterLegStates[character] = {
			["Left"] = { rot = CFrame.identity, offset = Vector3.zero, leg = character["Left Leg"], joint = lHip },
			["Right"] = { rot = CFrame.identity, offset = Vector3.zero, leg = character["Right Leg"], joint = rHip },
		}

		Simulation.CharacterAnimations[character] = {}
		Simulation.CharacterAnimations[character]["LastLimbCFrames"] = {}
		for _, v in ipairs(character:GetChildren()) do
			if not v:IsA("BasePart") or v.Name == "HumanoidRootPart" or v.Name == "Torso" then continue end
			Simulation.CharacterAnimations[character]["LastLimbCFrames"][v.Name] = {time(), v.CFrame}
		end

		if not hrp:GetAttribute("AnimationSeed") then
			hrp:SetAttribute("AnimationSeed", math.random(1, 10000000))
		end

		hum.AutoRotate = false
		roots[player] = hrp

		hrp.CanQuery = false
		hrp.CanCollide = false
		hrp.CanTouch = false

		local playerToPlayerHitbox = Instance.new("Part")
		playerToPlayerHitbox.CollisionGroup = "Character"
		playerToPlayerHitbox.Size = Vector3.new(4.5, 4.5, 2)
		playerToPlayerHitbox.CanQuery = false
		playerToPlayerHitbox.CanTouch = false
		playerToPlayerHitbox.AudioCanCollide = false
		playerToPlayerHitbox.Transparency = 1
		playerToPlayerHitbox.Anchored = true
		playerToPlayerHitbox.Name = player.Name.. "CharacterBox"
		playerToPlayerHitbox.Parent = character

		if rns:IsClient() then rns:SetPredictionMode(playerToPlayerHitbox, Enum.PredictionMode.On) end

		local logicConnect;
		local animConnect;

		logicConnect = rns:BindToSimulation(function(dt: number) stepCharacter(player, dt, playerToPlayerHitbox) end, Enum.StepFrequency.Hz60)
		animConnect = rns:BindToAnimation(function(_) stepAnimations(player, character) end, Enum.StepFrequency.Hz60)

		activeCharacters[player] = {playerToPlayerHitbox, logicConnect, animConnect}

		local footsteps;
		local function updateFootsteps()
			material = hum.FloorMaterial.Name

			local footstepBuffer = Simulation.CharacterAnimations[character]["FootstepBuffer"]

			if not normalVolumeValues[hum.FloorMaterial.Name] then material = "Metal" end
			if footstepBuffer then footstepBuffer:goAway() end

			Simulation.CharacterAnimations[character]["FootstepBuffer"] = _audio.new(rs.Sounds.Movement.Footsteps, material, 24, 10)
		end

		footsteps =  hum:GetPropertyChangedSignal("FloorMaterial"):Connect(function() updateFootsteps() end)
		updateFootsteps()

		local changeConnect;
		local sideChangeConnect;
		local backwardsChangeConnect;
		local fellDownConnect;

		local sideDebuffTweenValue = Instance.new("NumberValue")
		sideDebuffTweenValue.Value = 0

		local backwardsDebuffTween = Instance.new("NumberValue")
		backwardsDebuffTween.Value = 0

		local walkSpeedTweenValue = Instance.new("NumberValue")
		walkSpeedTweenValue.Value = 0

		local fellDownTweenValue = Instance.new("NumberValue")
		fellDownTweenValue.Value = 0

		local lastDir = 0
		local movDirConnect;
		movDirConnect = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			local backDir = hrp.CFrame:VectorToObjectSpace(hum.MoveDirection)

			local movingX = false
			local backwards = false

			local walkData = _walkState.GetWalkStateData(player)
			if backDir.Z > 0.1 then
				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				movingX = true
				backwards = true

				local debuff = -5
				if walkData.BodyState == "Crouched" then
					debuff = -2.5
				elseif walkData.BodyState == "Prone" then
					debuff = -3
				end

				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
				ts:Create(backwardsDebuffTween, TweenInfo.new(1.2), { Value = debuff }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == debuff then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			else
				if backDir.Z < -0.1 then movingX = true end

				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
				ts:Create(backwardsDebuffTween, TweenInfo.new(2.4), { Value = 0 }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == 0 then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			end

			local sideDebuff = -6
			if walkData.bodyState == "Standing" then
				if backwards then sideDebuff = -2 end
			elseif walkData.bodyState == "Crouched" then
				sideDebuff = -2.5
			else
				sideDebuff = -3
			end

			local sideDir = hum.MoveDirection:Dot(hrp.CFrame.RightVector)
			if sideDir > 0.1 or sideDir < -0.1 then
				if walkData.BodyState == "Prone" and movingX then
					_walkState.ChangeAdditionalSpeed(player, "CantDiagonalProne", -10)
				else _walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne") end

				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(0.65), { Value = sideDebuff }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == sideDebuff then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			else
				_walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne")

				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(1.2), { Value = 0 }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == 0 then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			end

			local dir = hum.MoveDirection:Dot(hrp.CFrame.LookVector)
			local diff = lastDir - dir

			lastDir = dir
			if math.abs(diff) > 0.06 then
				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				local change = math.clamp(60 / hum.WalkSpeed, 2, 4)

				_walkState.ChangeAdditionalSpeed(player, "RapidTurn", -change)
				walkSpeedTweenValue.Value = -change

				if time() >= scuffTimeLimits[player] then
					-- TODO predict this too one day
					if rns:IsServer() then
						local loudnessMultiplier = 1

						local state = _walkState.GetWalkStateData(player)
						if state.BodyState == "Crouched" then
							loudnessMultiplier = 0.4
						elseif state.BodyState == "Prone" then
							loudnessMultiplier = 0.25
						end

						local material = scuffsByMaterial[hum.FloorMaterial.Name]
						if material then
							_audio.playOnce(rs.Sounds.Movement.FootstepScuffs, material.. "Scuff", character.HumanoidRootPart, 0.12 * loudnessMultiplier)
						end
						_audio.playOnce(rs.Sounds.Movement, "RapidTurn", character.HumanoidRootPart, 0.27 * loudnessMultiplier)
						_audio.playOnce(rs.Sounds.Movement, "EquipmentMovement", character.HumanoidRootPart, 0.13 * loudnessMultiplier)

						if require(player.PlayerData).CurrentItem ~= "NONE" then
							local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
							_audio.playOnce(rs.Sounds[soundData[1]], soundData[2], player.Character.Torso, 0.35)
						end

						scuffTimeLimits[player] = time() + 0.4
					end
				end

				ts:Create(walkSpeedTweenValue, TweenInfo.new(change / 2), { Value = 0 }):Play()

				changeConnect = walkSpeedTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "RapidTurn", walkSpeedTweenValue.Value)
					if walkSpeedTweenValue.Value == 0 then
						changeConnect:Disconnect()
						walkSpeedTweenValue:Destroy()

						_walkState.RemoveAdditionalSpeed(player, "RapidTurn")
					end
				end)
			end
		end)

        local stateChangedConnect;
		local lastPosition = hrp.Position;

		local ihatecheaters;
		local ragdollConnect;
		local lastFreeFallCF;
		stateChangedConnect = hum.StateChanged:Connect(function(old, new)
			if new == Enum.HumanoidStateType.Freefall then
				lastFreeFallCF = hrp.CFrame
				ragdollConnect = task.spawn(function()
					task.wait(0.8)

					_walkState.Ragdoll(player, character, 0, Vector3.new(safeRandom(character, -100, 100), -100, safeRandom(character, -100, 100)))

					local floorConnect;
					local checkStart;
					floorConnect = rns.Heartbeat:Connect(function()
						local params = RaycastParams.new()
						params.RespectCanCollide = true
						params.FilterDescendantsInstances = {character}
						params.FilterType = Enum.RaycastFilterType.Exclude

						local raycast = workspace:Raycast(character.Torso.Position, hrp.CFrame.UpVector * -5, params)
						if not raycast then return end

						if (raycast.Position - character.Torso.Position).Magnitude < 0.7 then
							if not checkStart then checkStart = time() end
							if time() > checkStart + 0.4 then
								_walkState.Unragdoll(player, 0.2)
								floorConnect:Disconnect()
							end
						else
							checkStart = nil
						end
					end)
				end)

				ihatecheaters = task.spawn(function()
					task.wait(serverConfig.FreeFallTimeLimit)
					character:PivotTo(lastFreeFallCF)
				end)
			end

			if old == Enum.HumanoidStateType.Freefall then
				task.cancel(ihatecheaters)
				task.cancel(ragdollConnect)

				if _checker.HasBlock(player, "RAGDOLLED") then _walkState.Unragdoll(player, 0.4) end

				local curPosition = hrp.Position
				local diff = (curPosition - lastPosition).Magnitude

				if diff > 2.4 then
					_audio.playOnce(rs.Sounds.Movement, "FallDown", hrp, 1.2)
					task.delay(0.4, function()
						_audio.playOnce(rs.Sounds.Movement, "Movement", hrp, 0.7)
					end)

					_audio.playOnce(rs.Sounds.Movement, "RapidTurn", character.HumanoidRootPart, 0.4)
					_audio.playOnce(rs.Sounds.Movement, "EquipmentMovement", character.HumanoidRootPart, 0.4)

					if _walkState.IsRunning(player) then
						_walkState.UpdateRunningState(player)
						_walkState.AddDebounce(player, 2)
					end

                    _binder.tellSomethingPredicted("FellDown", player, 0)

					_walkState.ChangeAdditionalSpeed(player, "FellDown", -6)
					fellDownTweenValue.Value = -6

					ts:Create(fellDownTweenValue, TweenInfo.new(2), { Value = 0 }):Play()

					fellDownConnect = fellDownTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
						_walkState.ChangeAdditionalSpeed(player, "FellDown", fellDownTweenValue.Value)
						if fellDownTweenValue.Value == 0 then
							fellDownConnect:Disconnect()
							fellDownTweenValue:Destroy()

							_walkState.RemoveAdditionalSpeed(player, "FellDown")
						end
					end)
				end
			else
				lastPosition = hrp.Position
			end
		end)

        local theInevitable;
        local charDestroyal;
        charDestroyal = character.Destroying:Once(function()
            activeCharacters[player][1]:Destroy()
			activeCharacters[player][2]:Disconnect()
			activeCharacters[player][3]:Disconnect()

            activeCharacters[player] = nil

			Simulation.CharacterAnimations[character] = nil
			Simulation.CharacterLegStates[character] = nil
			Simulation.CharacterLimbData[character] = nil
			Simulation.CharacterOpts[character] = nil

			characterTurnAnimData[character] = nil

			footsteps:Disconnect()
            movDirConnect:Disconnect()
            stateChangedConnect:Disconnect()
            theInevitable:Disconnect()

            sideDebuffTweenValue:Destroy()
            walkSpeedTweenValue:Destroy()
            backwardsDebuffTween:Destroy()
            fellDownTweenValue:Destroy()

            if changeConnect then changeConnect:Disconnect() end
            if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
            if sideChangeConnect then sideChangeConnect:Disconnect() end
            if fellDownConnect then fellDownConnect:Disconnect() end
        end)

        theInevitable = hum.Died:Once(function()
            activeCharacters[player][1]:Destroy()
			activeCharacters[player][2]:Disconnect()
			activeCharacters[player][3]:Disconnect()

            activeCharacters[player] = nil

			Simulation.CharacterAnimations[character] = nil
			Simulation.CharacterLegStates[character] = nil
			Simulation.CharacterLimbData[character] = nil
			Simulation.CharacterOpts[character] = nil

			characterTurnAnimData[character] = nil

			footsteps:Disconnect()
            charDestroyal:Disconnect()
            movDirConnect:Disconnect()
            stateChangedConnect:Disconnect()

            sideDebuffTweenValue:Destroy()
            walkSpeedTweenValue:Destroy()
            backwardsDebuffTween:Destroy()
            fellDownTweenValue:Destroy()

            if changeConnect then changeConnect:Disconnect() end
            if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
            if sideChangeConnect then sideChangeConnect:Disconnect() end
            if fellDownConnect then fellDownConnect:Disconnect() end
        end)
	end

	if player.Character then task.spawn(onCharacter, player.Character) end
	player.CharacterAdded:Connect(onCharacter)
end

function Simulation.Initialize()
	_walkState.Initialize()

	for _, p in pls:GetPlayers() do track(p) end
	pls.PlayerAdded:Connect(track)
	pls.PlayerRemoving:Connect(function(p)
		roots[p] = nil

		for _, v in playerInputs[p] do v:Disconnect() end
		playerInputs[p] = nil

        positionHistory[p] = nil

        --smoothedPositions[p] = nil
        --lastSentCFrames[p] = nil
        --lastSentTimes[p] = nil

        scuffTimeLimits[p] = nil
	end)

	rns.PreAnimation:Connect(function(dt)
		for rplayer: Player, _ in pairs(activeCharacters) do
			for _, v in Simulation.CharacterLimbData[rplayer.Character] do
				if type(v) ~= "table" then continue end
				ts:Create(v.joint, TweenInfo.new(dt), { C0 = v.lastC0 }):Play()
			end
		end
	end)
end

return Simulation