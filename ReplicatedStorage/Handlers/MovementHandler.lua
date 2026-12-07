--!native
local Simulation = {}

local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ds = game:GetService("Debris")

local _walkState = require(rs.Handlers.WalkStateHandler)

local _audio = require(rs.AudioHandler)
local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)
local _animList = require(rs.Animations)
local _animations = require(rs.VisualEffects.AnimatingModule)
local _keyframes = require(rs.VisualEffects.KeyframeCache)

local netHelpers = require(rs.NetworkingHelpers)
local simState = require(rs.SimState)
local scheduler = require(rs.ActionScheduler)

local _shake = require(rs.VisualEffects.CameraShake)

local TURN_BASE_RATE = 5.4
local HEAD_MAX_VERT_ROT = 30

local HIP_YAW_RATE = 8
local IDLE_GRACE = 0.12
local STRAFE_WEIGHT = 0.75
local ANIM_SPEED_SMOOTH_RATE = 10

local FORWARD = Vector3.new(0, 0, -1)

local ACTIVE_START, ACTIVE_END = "activeStart", "activeEnd"
local PRONE_ENVELOPE = {
	attack = 0.2,
	release = 0.2,
	releaseFraction = 0.75
}

local playerSim: { [Player]: any } = {}

local activeCharacters: { [Player]: Part } = {}

local characterTurnAnimData = {}
local activeIdleAnims = {}

local gaits: { [Model]: any } = {}
local movementInputs: { [Player]: any } = {}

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

local STAND_LOCO = {
	legs = legAnims,
	runKey = "RunAnimStand", runEnter = 18, runExit = 17,
	runIdle = idleAnims["running"], walkIdle = idleAnims["walking"],
	backIdle = idleAnims["backtrack"], sideIdle = idleAnims["sideStepping"],
	runMainT = 0.6, runIdleT = 0.6,
	walkMainT = 0.4, walkIdleT = 0.7,
	backMainT = 0.4, backIdleT = 0.7,
	sideMainT = 0.4, sideIdleT = 0.7,
	strafeT = 0.4,
}

local CROUCH_LOCO = {
	legs = crouchLegAnims,
	runKey = "RunAnimCrouch", runEnter = 12, runExit = 11,
	runIdle = crouchAnims["run"], walkIdle = crouchAnims["walking"],
	backIdle = crouchAnims["backtrack"], sideIdle = crouchAnims["sidestepping"],
	runMainT = 0.8, runIdleT = 0.8,
	walkMainT = 0.6, walkIdleT = 0.6,
	backMainT = 0.6, backIdleT = 0.6,
	sideMainT = 0.6, sideIdleT = 0.6,
	strafeT = 0.6,
}

local LOCO_ENTER = 0.5
local LOCO_EXIT = 0.35
local ANIM_SLOTS = { "main", "idle", "strafe", "tool" }

local Angles = CFrame.Angles

local function safeAsin(x: number): number
	return math.asin(math.clamp(x, -1, 1))
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude < 1e-4 then return fallback end
	return flat.Unit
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

local MAX_LEG_TILT = math.rad(37)
local MAX_LEG_OFFSET = 0.65
local LEG_LERP_SPEED = 1.4

local ARM_FACTOR_X = 0.3
local ARM_FACTOR_Z = 0.07

local function safeRandom(character, min, max)
	local characterSeed = character.HumanoidRootPart:GetAttribute("AnimationSeed")
    return netHelpers.networkSafeRange(min, max, characterSeed)
end

local function playItemHandlingSound(player: Player, torso: BasePart, volume: number)
	local item = require(player.PlayerData).CurrentItem
	if item == "NONE" then return end

	local soundData = soundByItem[item.Name]
	if soundData then
		_audio.playOnce(rs.Sounds[soundData[1]], soundData[2], torso, volume)
	end
end

local function slotOf(character, id)
	local animations = Simulation.CharacterAnimations[character]
	return animations and animations[id]
end

local function animatorOf(character: Model): Animator?
	local hum = character:FindFirstChildOfClass("Humanoid")
	return hum and hum:FindFirstChildOfClass("Animator")
end

local function startTrack(character, animator: Animator, slot, id: string, transitionTime, weight)
	local track = animator:LoadAnimation(slot.anim)

	local priority = Enum.AnimationPriority.Idle
	if id == "tool" then
		priority = Enum.AnimationPriority.Action
	elseif _walkState.IsCrouching(character) and id == "idle" then
		priority = Enum.AnimationPriority.Movement
	end

	track.Priority = priority
	track.Looped = true
	track:Play(transitionTime, weight or 1)

	local gait = gaits[character]
	if id == "main" and gait and gait.name == slot.name and gait.phase > 0 then
		track.TimePosition = gait.phase
	end
end

local function ensureTrack(character, animator: Animator, slot, id: string, transitionTime, weight)
	local track = animator:GetTrackByAnimationId(slot.id)
	if track and track.IsPlaying then return end
	startTrack(character, animator, slot, id, transitionTime, weight)
end

local function idUsedByOtherSlot(character, slotId: string, animId: string): boolean
	for _, other in ANIM_SLOTS do
		if other ~= slotId then
			local s = slotOf(character, other)
			if s and s.id == animId then return true end
		end
	end
	return false
end

local function playAnimation(character, id, name, entry, transitionTime, weight)
	local slot, animator = slotOf(character, id), animatorOf(character)
	if not slot or not animator then return end

	if slot.name ~= name then
		local newId = entry.anim.AnimationId

		if slot.id then
			if not idUsedByOtherSlot(character, id, slot.id) and slot.id ~= newId then
				local old = animator:GetTrackByAnimationId(slot.id)
				if old then
					old:Stop(transitionTime)
					task.defer(function() ds:AddItem(old, transitionTime) end)
				end
			end

			if id == "main" then
				local data = characterTurnAnimData[character]
				if data then data["LastFoot"] = data["LastFoot"] == "Right" and "Left" or "Right" end
			end
		end

		slot.name = name
		slot.id = newId
		slot.anim = entry.anim
		slot.baseSpeed = entry.speed and (id == "main" and entry.speed or entry.speed - 2.5) or nil
		slot.speedScale = nil
	end

	ensureTrack(character, animator, slot, id, transitionTime, weight)
end

local function killAnim(character, id, transitionTime)
	local slot, animator = slotOf(character, id), animatorOf(character)
	if not slot or not slot.id or not animator then return end

	if not idUsedByOtherSlot(character, id, slot.id) then
		local track = animator:GetTrackByAnimationId(slot.id)
		if track then
			track:Stop(transitionTime)
			task.defer(function() ds:AddItem(track, transitionTime) end)
		end
	end

	slot.id, slot.name, slot.anim, slot.baseSpeed, slot.speedScale = nil, nil, nil, nil, nil
end

local function playVariant(character, id, name, list, transitionTime, weight)
	local slot, animator = slotOf(character, id), animatorOf(character)
	if not slot or not animator then return end

	if slot.id and slot.name == name then
		ensureTrack(character, animator, slot, id, transitionTime, weight)
		return
	end

	playAnimation(character, id, name, list[safeRandom(character, 1, #list)], transitionTime, weight)
end

local CARRY_MIN_TIME = 0.06
local CARRY_MAX_TIME = 0.6
local CARRY_DECAY = 0.3
local CARRY_INTENT = 0.1
local CARRY_BODY_STATES = { Standing = true, Crouched = true }

local crossed = {}

local function setGait(character, name: string?, entry)
	local gait = gaits[character]
	if not gait or gait.name == name then return end

	gait.name = name
	gait.phase = 0
	gait.scale = nil

	if not entry then gait.key, gait.baseSpeed = nil, nil return end
	gait.key, gait.baseSpeed = entry.anim.AnimationId, entry.speed or 1
end

local function playMain(character, name, entry, transitionTime)
	setGait(character, name, entry)
	playAnimation(character, "main", name, entry, transitionTime)
end

local function playMainVariant(character, name, list, transitionTime)
	setGait(character, name, nil)
	playVariant(character, "main", name, list, transitionTime)
end

local footstepSides = {
	leftStep = "Left", rightStep = "Right",
	leftDown = "Left", rightDown = "Right",
	leftShrug = "Left", rightShrug = "Right",
}

local footstepIsPlanted = {
	leftStep = true, rightStep = true,
	leftDown = true, rightDown = true,
}

export type Marker = _keyframes.Marker
export type Entry = _keyframes.Entry

local function advance(entry: Entry, phase: number, delta: number, out: { Marker }): (number, number)
	local newPhase, count = _keyframes.advance(entry, phase, delta, true, out, footstepSides)
	return newPhase, count
end

local function timeToNextStep(entry: Entry, phase: number, scale: number): number?
	return _keyframes.timeUntil(entry, phase, footstepIsPlanted, true, scale)
end

local function emitFootEvent(player: Player, character: Model, hum: Humanoid, marker)
	local name = marker.name
	local side = footstepSides[name]
	local leg = character:FindFirstChild(side.. " Leg")

	if footstepIsPlanted[name] then
		local turnData = characterTurnAnimData[character]
		if turnData then turnData.LastFoot = side end
	end

	local material = hum.FloorMaterial.Name
	if not normalVolumeValues[material] then material = "Metal" end

	if name == "leftStep" or name == "rightStep" then
		local volume = normalVolumeValues[material] * (tonumber(marker.value) or 1)
		local scuff = safeRandom(character, 0, 100) <= 9
		local delayT = safeRandom(character, 50, 150) / 1000

		if leg then _audio.playOnce(rs.Sounds.Movement.Footsteps, material, leg, volume) end
		if scuff then
			scheduler.schedule(player, "FootstepScuff:" .. side, delayT,
				{ payload = table.freeze({ material = material, volume = 0.07 }) })
		end
	elseif name == "leftDown" or name == "rightDown" then
		local scuff = safeRandom(character, 0, 100) <= 24
		local delayT = safeRandom(character, 50, 150) / 1000

		if leg then _audio.playOnce(rs.Sounds.Movement.Footsteps, material, leg, 0.005) end
		if scuff then
			scheduler.schedule(player, "FootstepScuff:" .. side, delayT,
				{ payload = table.freeze({ material = material, volume = 0.02 }) })
		end
	elseif leg then
		_audio.playOnce(rs.Sounds.Movement, "Crawling", leg, 0.14)
		playItemHandlingSound(player, character.Torso, 0.35)
	end
end

scheduler.register("FootstepScuff", function(player, payload, name)
	if not payload then return end

	local character = player.Character
	local leg = character and character:FindFirstChild(string.sub(name, #"FootstepScuff:" + 1) .. " Leg")
	if not leg then return end

	_audio.playOnce(rs.Sounds.Movement.FootstepScuffs,
		(scuffsByMaterial[payload.material] or "Metal") .. "Scuff", leg, payload.volume)
end)

local function readMoveIntent(player: Player, hum: Humanoid, carrying: boolean): Vector3
	local action = player.InputContexts.CharacterContext.MoveAction
	if action then
		local state = action:GetState()
		if typeof(state) ~= "Vector2" or state.Magnitude < 1e-3 then return Vector3.zero end

		local world = player:GetCameraState().CFrame:VectorToWorldSpace(Vector3.new(state.X, 0, -state.Y))
		local flat = Vector3.new(world.X, 0, world.Z)
		if flat.Magnitude < 1e-3 then return Vector3.zero end
		return flat.Unit * math.min(state.Magnitude, 1)
	end

	if carrying then return Vector3.zero end
	return hum.MoveDirection
end

local function stepFootsteps(player: Player, character: Model, dt: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local gait = gaits[character]
	if not hum or not gait then return end

	local walkData = _walkState.GetWalkStateData(player)
	if not walkData then return end

	local entry = gait.key and _keyframes.get(gait.key)
	if entry and gait.baseSpeed then
		local speed = hum.WalkSpeed
		if walkData.SpeedBase and not walkData.FreeMove then speed = walkData.SpeedBase end
		local target = speed / gait.baseSpeed

		if gait.scale == nil then
			gait.scale = target
		else
			gait.scale += (target - gait.scale) * math.clamp(dt * ANIM_SPEED_SMOOTH_RATE, 0, 1)
		end

		local phase, count = advance(entry, gait.phase, math.min(dt, 0.1) * gait.scale, crossed)
		gait.phase = phase

		for i = 1, count do emitFootEvent(player, character, hum, crossed[i]) end
	end

	local freeMove = walkData.FreeMove
	local carrying = freeMove and freeMove.Tag == "Momentum"

	local intent = readMoveIntent(player, hum, carrying)
	local moving = intent.Magnitude >= CARRY_INTENT

	if carrying and moving then
		_walkState.StopFreeMovement(player, "Input")
		carrying, freeMove = false, nil
	end

	if moving then
		local flat = Vector3.new(intent.X, 0, intent.Z)
		if flat.Magnitude > 1e-3 then gait.carryDir = flat.Unit end
	elseif gait.prevMoving and freeMove == nil and entry and gait.scale
		and CARRY_BODY_STATES[walkData.BodyState]
		and not _checker.HasBlock(player, "RAGDOLLED")
		and gait.carryDir.Magnitude > 0.5 then

		local untilStep = timeToNextStep(entry, gait.phase, gait.scale)
		if untilStep and untilStep >= CARRY_MIN_TIME and untilStep <= CARRY_MAX_TIME then
			local speed = hum.WalkSpeed
			_walkState.StartFreeMovement(player, {
				Tag = "Momentum",
				Mode = "Velocity",
				Velocity = gait.carryDir * speed,
				Friction = speed * CARRY_DECAY / untilStep,
				Duration = untilStep,
				Turn = "Auto",
				StopRunning = false,
				BlockPriority = 0,
			})
		end
	end

	gait.prevMoving = moving
end

local function stepActiveMovement(player: Player, character: Model)
	local walkData = _walkState.GetWalkStateData(player)
	local gait = gaits[character]
	if not walkData or not gait then return end

	local factor = 1

	-- in the future this will be probably used for something else mechanically
	if walkData.BodyState == "Prone" and gait.key then
		local entry = _keyframes.get(gait.key)
		if entry then
			factor = _keyframes.windowEnvelope(entry, gait.phase, ACTIVE_START, ACTIVE_END, PRONE_ENVELOPE)
		end
	end

	walkData.SpeedFactor = factor
end

local HISTORY_SECONDS = 1

local positionHistory: { [Player]: { { t: number, cf: CFrame } } } = {}
local function recordHistory(rplayer: Player, t: number, cf: CFrame)
	local h = positionHistory[rplayer]
	if not h then
		h = {}
		positionHistory[rplayer] = h
	end

	while #h > 0 and h[#h].t >= t do table.remove(h) end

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

local function getRewindTime(player: Player): number
	local delays = _binder.ClientDelays
	local delayT = type(delays) == "number" and delays or (delays and delays[player]) or 0
	return time() - delayT
end

local function lerpHRPRotation(hrp: BasePart, targetCf: CFrame, alpha: number)
    local position = hrp.Position
    local targetRotation = targetCf.Rotation
    local currentRotation = hrp.CFrame.Rotation

    hrp.CFrame = CFrame.new(position) * currentRotation:Lerp(targetRotation, alpha)
end

local legRaycastParams = RaycastParams.new()
legRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

local SIGNS = { -1, 1 }

local function applyRot(c0: CFrame, rot: CFrame): CFrame
	local p = c0.Position
	return CFrame.new(p) * rot * CFrame.new(-p) * c0
end

local function solveLeg(character: Model, origC0: CFrame, state, ikAlpha: number): CFrame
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
		for _, sx in SIGNS do
			for _, sy in SIGNS do
				for _, sz in SIGNS do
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

local function startTurnAnim(humanoid: Humanoid, turnAnimData, right: boolean, crouching: boolean, turnSpeed: number)
	local prefix = crouching and "Crouched" or ""
	local anim = _animList.GetAnimationInstance(prefix .. (right and "RightTurn" or "LeftTurn"))

	turnAnimData.latestTurnAnimInst = anim

	local track = humanoid.Animator:LoadAnimation(anim) :: AnimationTrack
	track.Priority = Enum.AnimationPriority.Idle
	track.Looped = false

	turnAnimData.LatestTurnTrack = track
	track:Play(0.15)
	track:AdjustSpeed(turnSpeed)
end

local function backRoll(player, side)
	local exceptions = _checker.Exceptions("Prone", "OnTheBack")
	if _checker.IsBlockedExceptBatch(player, 2, exceptions, false) then return end
	if not _checker.HasBlock(player, "Prone") then return end

	if _checker.HasBlock(player, "OnTheBack") then
		_checker.AddBlock(player, "RollingOntoTheBack", 3, "Movement", true)

		local char = player.Character
		local hum = char.Humanoid

		if rns:IsServer() then task.defer(function() _binder.tellSomething("RollingOntoTheBack", player, false) end) end

		local oldSide = playerSim[player].lastBackSide
		_animations.new("GetOffBack".. oldSide.. side, hum.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.ScheduleBlockRemoval(player, "RollingOntoTheBack", 0.8)
				_checker.RemoveBlock(player, "OnTheBack")
				_walkState.RemoveAdditionalSpeed(player, "OnTheBack")
				if activeIdleAnims[player] then activeIdleAnims[player]:Stop(0.2) activeIdleAnims[player] = nil end
				scheduler.schedule(player, "BackRollReenable", 0.5)
			end,
			speed = 0.75,
			priority = Enum.AnimationPriority.Action2,
			preserveCFrame = true,
		}):play(0.2)
	else
		_walkState.ChangeAdditionalSpeed(player, "OnTheBack", -500)

		_checker.AddBlock(player, "RollingOntoTheBack", 3, "Movement", true)
		_checker.AddBlock(player, "OnTheBack", 2, "Movement", true)

		local char = player.Character
		local hum = char.Humanoid

		if rns:IsServer() then task.defer(function() _binder.tellSomething("RollingOntoTheBack", player, true) end) end

		player.Character.HumanoidRootPart.Anchored = true

		Simulation.CharacterOpts[player.Character]["AllowCharacterMovement"] = false
		Simulation.CharacterOpts[player.Character]["TurningAngle"] = 999

		if activeIdleAnims[player] then activeIdleAnims[player]:Stop(0) activeIdleAnims[player] = nil end
		_animations.new("GetOnBack".. side, hum.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.ScheduleBlockRemoval(player, "RollingOntoTheBack", 0.8)

				local idle = _animations.new("OnBackIdle".. side, hum.Animator, {
					priority = Enum.AnimationPriority.Action,
					looped = true
				})

				activeIdleAnims[player] = idle
				idle:play(0)
			end,
			priority = Enum.AnimationPriority.Action2,
			preserveCFrame = true,
		}):play(0.2)
		playerSim[player].lastBackSide = side
	end
end

local function stepCharacter(rplayer: Player, character: Model, hrp: BasePart, dt: number, networkPart: Part)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	local limbData = Simulation.CharacterLimbData[character]
	local animations = Simulation.CharacterAnimations[character]
	local opts = Simulation.CharacterOpts[character]
	local legStates = Simulation.CharacterLegStates[character]
	local turnAnimData = characterTurnAnimData[character]
	local torso = character:FindFirstChild("Torso")
	if not (limbData and animations and opts and legStates and turnAnimData and torso) then return end

	local walkState = _walkState.GetWalkStateData(rplayer)
	if not walkState then return end

	local freeMove = walkState.FreeMove
	local freeTurn = freeMove and freeMove.Turn ~= "Auto"

	local cameraData = rplayer:GetCameraState()
	local cameraCFrame = cameraData.CFrame

	local hrpLook = flatUnit(hrp.CFrame.LookVector, FORWARD)
	local camLook = flatUnit(cameraCFrame.LookVector, hrpLook)

	local dot = hrpLook:Dot(camLook)
	local angle = math.acos(math.clamp(dot, -1, 1))

	local camDirection = hrp.CFrame:ToObjectSpace(cameraCFrame).LookVector
	local camX = safeAsin(camDirection.X)
	local camY = safeAsin(camDirection.Y)

	local targetLeft = CFrame.new()
	local targetRight = CFrame.new()

	local yaw = math.atan2(camDirection.X, -camDirection.Z)
	if walkState.BodyState == "Prone" and math.abs(yaw) > 0.8 then
		if not _checker.IsBlockedExceptBatch(rplayer, 2, {"Prone", "OnTheBack"}, false) then
			local side = yaw < 0 and "Left" or "Right"
			backRoll(rplayer, side)
		end
	end

	local additionals = _checker.HasBlock(rplayer, "AddFlashEnabled")
	local weaponItem = _checker.HasBlockOfGroup(rplayer, "Weapon")
	local aiming = _checker.HasBlock(rplayer, "AimingGun")

	local lastLimbCFrames = animations["LastLimbCFrames"]
	local sampleTime = time()
	for name, entry in pairs(lastLimbCFrames) do
		if entry[1] + 1.15 > sampleTime then continue end

		local part = character:FindFirstChild(name)
		if not part then continue end

		local currentCFrame = torso.CFrame:ToObjectSpace(part.CFrame)
		local lastCFrame = torso.CFrame:ToObjectSpace(entry[2])

		local difference = (currentCFrame.Position - lastCFrame.Position).Magnitude
		lastLimbCFrames[name] = { sampleTime, part.CFrame }

		if difference >= 12 then
			_audio.playOnce(rs.Sounds.Movement, "SmallMovement", part, difference / 96)
		end
	end

	local originalTransformR = limbData["RShoulder"].origC0
	local aimingRight = _checker.HasBlock(rplayer, "AimingAnimationRight")
	if aimingRight then
		local proneFactor = walkState.BodyState == "Prone" and weaponItem and 90 or 0
		local rotation
		if weaponItem and not aiming then
			if proneFactor ~= 0 then
				rotation = Angles(camX * ARM_FACTOR_X * 0.25, 0, camY * ARM_FACTOR_Z * 0.25)
			else
				rotation = Angles(camX * ARM_FACTOR_X * 0.5, 0, camY * ARM_FACTOR_Z * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4
			rotation = Angles(camX * ARM_FACTOR_X * xFactor, 0,
					math.clamp(camY * ARM_FACTOR_Z * 14, -0.95, 0.95) + math.rad(proneFactor))
		end

		targetRight = originalTransformR * rotation
	else
		targetRight = originalTransformR * Angles(camX * ARM_FACTOR_X, 0, camY * ARM_FACTOR_Z * 0.4)
	end

	local originalTransformL = limbData["LShoulder"].origC0

	local aimingLeft = _checker.HasBlock(rplayer, "AimingAnimationLeft")
	if aimingLeft and not _checker.HasBlock(rplayer, "RadioAdditional") then
		local proneFactor = walkState.BodyState == "Prone" and weaponItem and -85 or 0
		local rotation
		if weaponItem and not aiming and not additionals then
			if proneFactor ~= 0 then
				rotation = Angles(camX * ARM_FACTOR_X * 0.25, 0, camY * -ARM_FACTOR_Z * 0.25)
			else
				rotation = Angles(camX * ARM_FACTOR_X * 0.5, 0, camY * -ARM_FACTOR_Z * 4.2)
			end
		else
			local xFactor = weaponItem and 0.4 or 4
			rotation = Angles(camX * ARM_FACTOR_X * xFactor, 0,
					math.clamp(camY * -ARM_FACTOR_Z * 14, -0.95, 0.95) + math.rad(proneFactor))
		end

		targetLeft = originalTransformL * rotation
	else
		targetLeft = originalTransformL * Angles(camX * ARM_FACTOR_X, 0, camY * -ARM_FACTOR_Z * 0.4)
	end

	local neckData = limbData["Neck"]
	local neckC0 = neckData.lastC0
	if opts["AllowHeadRotation"] then
		local proneFactor =
			walkState.BodyState == "Prone"
			and weaponItem
			and aiming
			and _checker.HasBlock(rplayer, "ShoulderAimIntent")
			and -90
			or 0

		neckC0 = CFrame.new(0, neckData.joint.C0.Y, 0) * Angles(3 * math.pi/2, 0, math.pi)
			* Angles(0, 0, -camX)
			* Angles(math.clamp(-camY + math.rad(proneFactor),
			math.rad(-HEAD_MAX_VERT_ROT + proneFactor), math.rad(HEAD_MAX_VERT_ROT)), 0, 0)
	end

	neckData.lastC0 = neckC0

	local lerpAlpha = math.clamp(dt * 5, 0, 1)

	local attemptL = _binder.askSomethingBindable("AdditionalLShoulderTransform", targetLeft)
	if attemptL then targetLeft = attemptL end

	local attemptR = _binder.askSomethingBindable("AdditionalRShoulderTransform", targetRight)
	if attemptR then targetRight = attemptR end

	local lastLShoulderTrans, lastRShoulderTrans = limbData["LShoulder"].lastC0, limbData["RShoulder"].lastC0

	limbData["LShoulder"].lastC0 = lastLShoulderTrans:Lerp(targetLeft, lerpAlpha)
	limbData["RShoulder"].lastC0 = lastRShoulderTrans:Lerp(targetRight, lerpAlpha)

	local moveDirection = walkState.MoveModLastVec

	local targetCf = hrp.CFrame

	local lookVector = cameraCFrame.LookVector
	local direction = Vector3.new(lookVector.X, 0, lookVector.Z)

	if direction.Magnitude > 1e-5 then
		direction = direction.Unit
		targetCf = CFrame.lookAt(hrp.Position, hrp.Position + direction)
	end

	if opts["AllowCharacterMovement"] then
		local ikAlpha = 1 - math.exp(-LEG_LERP_SPEED * dt)

		local origLHipTrans, origRHipTrans = limbData["LHip"].origC0, limbData["RHip"].origC0

		local lOffset = solveLeg(character, origLHipTrans, legStates["Left"], ikAlpha)
		local rOffset = solveLeg(character, origRHipTrans, legStates["Right"], ikAlpha)

		local walkSpeed = humanoid.WalkSpeed
		local yawLimit = 0.15
		if walkSpeed > 18 then yawLimit = 0.27
		elseif walkSpeed < 10 then yawLimit = 0.08 end

		local hipTargetAngle = 0

		if _checker.HasBlock(rplayer, "BodyAim") then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local rotAlpha = math.clamp(dt * TURN_BASE_RATE * angleFactor, 0, 1)
			if not freeTurn then lerpHRPRotation(hrp, targetCf, rotAlpha) end

			local hrpForwardFlat = flatUnit(hrp.CFrame.LookVector, hrpLook)
			local camDot = hrpForwardFlat:Dot(camLook)
			local cross = hrpForwardFlat:Cross(camLook).Y

			hipTargetAngle = math.clamp(math.atan2(cross, camDot), -yawLimit, yawLimit)
		elseif moveDirection.Magnitude > 0 then
			local angleFactor = math.clamp(angle / math.rad(70), 0.5, 3)
			local rotAlpha = math.clamp(dt * TURN_BASE_RATE * angleFactor, 0, 1)
			if not freeTurn then lerpHRPRotation(hrp, targetCf, rotAlpha) end

			local hrpForwardFlat = flatUnit(hrp.CFrame.LookVector, hrpLook)
			local moveDirFlat = flatUnit(moveDirection, hrpForwardFlat)

			local moveDirDot = hrpForwardFlat:Dot(moveDirFlat)
			local cross = hrpForwardFlat:Cross(moveDirFlat).Y

			if moveDirDot < 0 then
				moveDirDot, cross = -moveDirDot, -cross
			end

			hipTargetAngle = math.clamp(math.atan2(cross, moveDirDot), -yawLimit, yawLimit)
		else
			if (angle > opts["TurningAngle"] or aimingRight or aimingLeft) and not freeTurn then
				local angleFactor = math.clamp(math.min(angle, 0.4) / math.rad(45), 0.5, 3)
				local rotAlpha = math.clamp(dt * TURN_BASE_RATE * angleFactor, 0, 1)
				lerpHRPRotation(hrp, targetCf, rotAlpha)
			end

			if rns:IsClient() then
				if angle > opts["TurningAngle"] + 0.63 then
					local cs = _shake.new(function(cfShake)
						workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame * cfShake
					end)

					cs:Start()
					cs:ShakeOnce(1, 2, 0.15, 0.45, Vector3.new(0, 0, 0), Vector3.new(1, 1, 1))
				end
			end
		end

		local hipAlpha = math.clamp(dt * HIP_YAW_RATE, 0, 1)
		turnAnimData["CurrentAngle"] += (hipTargetAngle - turnAnimData["CurrentAngle"]) * hipAlpha

		local hipYaw = Angles(0, turnAnimData["CurrentAngle"], 0)
		limbData["LHip"].lastC0 = lOffset * hipYaw
		limbData["RHip"].lastC0 = rOffset * hipYaw

		local turnSpeed = math.clamp(angle / math.rad(45), 0.5, 2)
		local turnTrack: AnimationTrack? = turnAnimData.LatestTurnTrack

		if angle > opts["AnimationTurningAngle"] and walkState.BodyState == "Prone" then
			local right = hrpLook:Cross(camLook).Y < 0
			local crouching = walkState.BodyState == "Crouching"

			if not turnTrack then
				startTurnAnim(humanoid, turnAnimData, right, crouching, turnSpeed)
			elseif not turnTrack.IsPlaying then
				local finished = turnTrack
				task.defer(function() finished:Destroy() end)
				startTurnAnim(humanoid, turnAnimData, right, crouching, turnSpeed)
			end

			turnTrack = turnAnimData.LatestTurnTrack
		end

		if turnTrack then
			turnTrack:AdjustSpeed(turnSpeed)

			if angle <= opts["AnimationTurningAngle"] / 2 then
				local finished = turnTrack
				turnAnimData.LatestTurnTrack = nil

				if finished.IsPlaying then
					finished:Stop(0.6)
					task.delay(0.6, function() finished:Destroy() end)
				else
					task.defer(function() finished:Destroy() end)
				end
			end
		end
	end

	networkPart.CFrame = hrp.CFrame
	recordHistory(rplayer, time(), networkPart.CFrame)
end

local function resolveLocoDir(data, lookDot: number)
	local current = data.LocoDir

	if current == "front" then
		if lookDot < LOCO_EXIT then current = lookDot <= -LOCO_ENTER and "back" or "side" end
	elseif current == "back" then
		if lookDot > -LOCO_EXIT then current = lookDot >= LOCO_ENTER and "front" or "side" end
	else
		if lookDot >= LOCO_ENTER then current = "front"
		elseif lookDot <= -LOCO_ENTER then current = "back"
		else current = "side" end
	end

	data.LocoDir = current
	return current
end

local function resolveStrafe(data, x: number)
	local current = data.StrafeDir

	if current == "Right" then
		if x < 0.1 then current = nil end
	elseif current == "Left" then
		if x > -0.1 then current = nil end
	end

	if not current then
		if x >= 0.25 then current = "Right"
		elseif x <= -0.25 then current = "Left" end
	end

	data.StrafeDir = current
	return current
end

local function atLeastWithHysteresis(data, key: string, value: number, enter: number, exit: number)
	local state = data[key]

	if state then
		if value < exit then state = false end
	elseif value >= enter then
		state = true
	end

	data[key] = state
	return state
end

local function updateStrafe(character, data, legs, tag: string, x: number, transitionTime: number)
	local strafe = resolveStrafe(data, x)

	if strafe == "Right" then
		playAnimation(character, "strafe", tag.. "walkRight", legs["walkRight"], transitionTime, STRAFE_WEIGHT)
	elseif strafe == "Left" then
		playAnimation(character, "strafe", tag.. "walkLeft", legs["walkLeft"], transitionTime, STRAFE_WEIGHT)
	else
		killAnim(character, "strafe", transitionTime)
	end
end

local function wantsRunAnim(player: Player, bodyState: string, data, cfg, walkSpeed: number)
	if bodyState == "Standing" then
		return _walkState.IsRunning(player) and true or false
	end

	return atLeastWithHysteresis(data, cfg.runKey, walkSpeed, cfg.runEnter, cfg.runExit)
end

local function stepAnimations(player: Player, character: Model, dt: number?)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local animations = Simulation.CharacterAnimations[character]
	local data = characterTurnAnimData[character]
	if not hrp or not hum or not animations or not data then return end

	if not netHelpers.isSimulated(hrp) or not netHelpers.isSimulated(hum.Animator) then return end

	local walkData = _walkState.GetWalkStateData(player)
	if not walkData then return end

	local bodyState = walkData.BodyState
	local tag = bodyState == "Crouched" and "C_" or (bodyState == "Prone" and "P_" or "")

	local now = time()
	local moveVector = walkData.MoveModLastVec
	local walkSpeed = hum.WalkSpeed

	if moveVector.Magnitude >= 0.9 then
		data.LastMoveTime = now

		local lookDot = hrp.CFrame.LookVector:Dot(moveVector.Unit)
		local moveDir = hrp.CFrame:VectorToObjectSpace(moveVector)

		local lastFoot = data["LastFoot"]
		local dir = resolveLocoDir(data, lookDot)

		if bodyState == "Prone" then
			if dir == "front" then
				playMain(character, tag.. "crawlFrontwards", proneAnims["crawlFrontwards" .. lastFoot], 0.5)
			elseif dir == "back" then
				playMain(character, tag.. "crawlBackwards", proneAnims["crawlBackwards" .. lastFoot], 0.3)
			else
				if moveDir.X >= 0.1 then
					playMain(character, tag.. "crawlRight", proneAnims["crawlSidewaysRight"], 0.4)
				elseif moveDir.X <= -0.1 then
					playMain(character, tag.. "crawlLeft", proneAnims["crawlSidewaysLeft"], 0.4)
				end
			end

			killAnim(character, "idle", 0.6)
			killAnim(character, "strafe", 0.6)
		else
			local cfg = bodyState == "Crouched" and CROUCH_LOCO or STAND_LOCO
			local legs = cfg.legs

			if dir == "front" then
				if wantsRunAnim(player, bodyState, data, cfg, walkSpeed) then
					killAnim(character, "strafe", cfg.strafeT)
					playMain(character, tag.. "run", legs["run" .. lastFoot], cfg.runMainT)
					playVariant(character, "idle", tag.. "running", cfg.runIdle, cfg.runIdleT)
				else
					playMain(character, tag.. "walkFront", legs["walkFront" .. lastFoot], cfg.walkMainT)
					playVariant(character, "idle", tag.. "walking", cfg.walkIdle, cfg.walkIdleT)
					updateStrafe(character, data, legs, tag, moveDir.X, cfg.strafeT)
				end
			elseif dir == "back" then
				playMain(character, tag.. "walkBack", legs["walkBack" .. lastFoot], cfg.backMainT)
				playVariant(character, "idle", tag.. "backtrack", cfg.backIdle, cfg.backIdleT)
				updateStrafe(character, data, legs, tag, moveDir.X, cfg.strafeT)
			else
				playVariant(character, "idle", tag.. "sidestep", cfg.sideIdle, cfg.sideIdleT)

				if moveDir.X >= 0.1 then
					playMain(character, tag.. "walkRight", legs["walkRight"], cfg.sideMainT)
				elseif moveDir.X <= -0.1 then
					playMain(character, tag.. "walkLeft", legs["walkLeft"], cfg.sideMainT)
				end

				killAnim(character, "strafe", cfg.strafeT)
			end
		end
	elseif now - (data.LastMoveTime or 0) < IDLE_GRACE then
		-- input briefly dropped to zero (switching keys, analog dip): keep the current animations
	else
		if bodyState == "Crouched" then
			playMainVariant(character, tag .. "crouching", crouchAnims["crouching"], 0.7)
		elseif bodyState == "Prone" then
			playMainVariant(character, tag .. "prone", idleAnims["prone"], 0.7)
		elseif bodyState == "Standing" then
			playMainVariant(character, tag .. "standing", idleAnims["standing"], 0.7)
		end

		killAnim(character, "idle", 0.7)
		killAnim(character, "strafe", 0.4)
	end

	local gait = gaits[character]
	local smoothAlpha = math.clamp((dt or 0) * ANIM_SPEED_SMOOTH_RATE, 0, 1)

	for _, id in ipairs(ANIM_SLOTS) do
		local slot = animations[id]
		if not slot or not slot.id or not slot.baseSpeed then continue end

		local scale
		if id == "main" and gait and gait.scale then
			scale = gait.scale
		else
			local target = walkSpeed / slot.baseSpeed
			scale = slot.speedScale
			if scale then scale += (target - scale) * smoothAlpha else scale = target end
			slot.speedScale = scale
		end

		local track = hum.Animator:GetTrackByAnimationId(slot.id)
		if track and track.Speed ~= scale then track:AdjustSpeed(scale) end
	end
end

local function newSpeedTweener(player: Player, id: string)
	local function current(): number
		local t = _walkState.SpeedDebuffs[player]
		return t and t[id] or 0
	end

	local function apply(v: number)
		if v == 0 then
			_walkState.RemoveAdditionalSpeed(player, id)
		else
			_walkState.ChangeAdditionalSpeed(player, id, v)
		end
	end

	local tweener = {}

	function tweener.To(newTarget: number, duration: number, startFrom: number?)
		local d = _walkState.GetWalkStateData(player)
		if not d then return end

		local target = d.TweenTargets[id] or 0
		if startFrom == nil and newTarget == target then return end

		d.TweenTargets[id] = newTarget

		local value = current()
		if startFrom ~= nil then
			value = startFrom
			apply(value)
		end

		d.TweenRates[id] = math.abs(newTarget - value) / math.max(duration, 1e-3)
	end

	function tweener.Step(dt: number)
		local d = _walkState.GetWalkStateData(player)
		if not d then return end

		local target = d.TweenTargets[id]
		if target == nil then return end

		local value = current()
		if value == target then return end

		local step = (d.TweenRates[id] or 0) * dt
		if math.abs(target - value) <= step then
			value = target
		else
			value += math.sign(target - value) * step
		end
		apply(value)
	end

	function tweener.Destroy() end

	return tweener
end

scheduler.register("BackRollReenable", function(player)
	local char = player.Character
	if not char then return end
	char.HumanoidRootPart.Anchored = false

	local opts = Simulation.CharacterOpts[char]
	if opts then
		opts.AllowCharacterMovement = true
		opts.TurningAngle = 0.25
	end
end)

scheduler.register("PanicFallReenable", function(player)
	local opts = player.Character and Simulation.CharacterOpts[player.Character]
	if opts then
		opts.AllowCharacterMovement = true
		opts.TurningAngle = 0.25
		opts.AnimationTurningAngle = 999
	end
end)

scheduler.register("StartUnragdollWatch", function(player)
	local ps = playerSim[player]
	if not ps or ps.unragdollWatch then return end
	ps.unragdollWatch = true
	ps.unragdollStart = nil
end)

scheduler.register("FinishUnragdoll", function(player)
	local character = player.Character
	if not character or not character.Parent then return end

	local torso = character:FindFirstChild("Torso")
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not torso or not hrp or not humanoid then return end

	local upY = torso.CFrame.UpVector.Y
	if upY > 0.5 then
		local oldSide = "Left"
		local cameraDirection = hrp.CFrame.LookVector
		local torsoRight = torso.CFrame.RightVector

		local dotProduct = cameraDirection:Dot(torsoRight)

		if dotProduct > 0 then
			oldSide = "Right"
		end
		local side = safeRandom(character, 1, 2) == 1 and "Right" or "Left"

		_animations.new(_animList.GetAnimationInstance("GetOffBack".. oldSide.. side), humanoid.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "RollingOntoTheBack")
				_checker.RemoveBlock(player, "OnTheBack")

				_walkState.RemoveAdditionalSpeed(player, "OnTheBack")
			end,
			speed = 0.75,
			priority = Enum.AnimationPriority.Action2
		}):play(0.2)
	else
		print("Getting up while facing down")
	end

	_checker.AddBlock(player, "GettingUpFromRagdoll", 4, "Movement", true)
	_checker.ScheduleBlockRemoval(player, "GettingUpFromRagdoll", 1.4)
end)

scheduler.register("FreefallRagdoll", function(player)
	local character, ps = player.Character, playerSim[player]
	if not character or not ps then return end

	_walkState.Ragdoll(player, character, 0,
		Vector3.new(safeRandom(character, -100, 100), -100, safeRandom(character, -100, 100)))

	ps.floorWatch = true
	ps.floorStart = nil
end)

local function movementRagdoll(player: Player, ragdollTime: number, unragdollAfter: number, range: number)
	local character = player.Character
	if not character then return end

	local assumedPos = getRewoundCFrame(player, getRewindTime(player)) or character.HumanoidRootPart.CFrame
	local pushForce = assumedPos.LookVector * range * 50

	local fallPoint = assumedPos.Position + assumedPos.LookVector * range
	movementRayParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, character}

	local ragdolled = false
	local fallResult = workspace:Spherecast(fallPoint, 0.5, Vector3.new(0, -50, 0), movementRayParams)
	if fallResult then
		local distance = (fallPoint - fallResult.Position).Magnitude
		if distance > 4 then ragdolled = true end
	else
		ragdolled = true
	end

	if not ragdolled then return end

	_walkState.Ragdoll(player, character, ragdollTime, pushForce)
	scheduler.schedule(player, "StartUnragdollWatch", unragdollAfter)
end

local function movementIgnore(player: Player): string
	local playerData = player:FindFirstChild("PlayerData")
	local item = playerData and require(playerData).CurrentItem
	if item and item ~= "NONE" then return item.Name .. "Equipped" end
	return ""
end

local function canStartSprint(player: Player, additionalCheckToIgnore: string): boolean
	if _checker.HasBlock(player, "FreeMovement") then return false end

	local exceptions = _checker.Exceptions(additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional")
	if _checker.IsBlockedExceptBatch(player, 3, exceptions, false) then return false end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then return false end

	local moveDirection = humanoid.MoveDirection
	return moveDirection.Magnitude > 0 and moveDirection:Dot(hrp.CFrame.LookVector) >= 0.7
end

local function retrySprint(player: Player, ps)
	if not ps.holdingSprint then return end

	local walkData = _walkState.GetWalkStateData(player)
	if not walkData or walkData.IsRunning then return end

	if not canStartSprint(player, movementIgnore(player)) then return end
	_walkState.UpdateRunningState(player)
end

local actions = {
	["CROUCH"] = function(player, state, additionalCheckToIgnore)
		if _walkState.IsProne(player) then
			local exceptions = _checker.Exceptions(additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional")
			if _checker.IsBlockedExceptBatch(player, 3, exceptions) then return end

			Simulation.CharacterOpts[player.Character]["TurningAngle"] = 0.37
			Simulation.CharacterOpts[player.Character]["AnimationTurningAngle"] = 1.4
		else
			local exceptions = _checker.Exceptions("Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional", "AimingGun")
			if _checker.IsBlockedExceptBatch(player, 3, exceptions) then return end
		end

		_binder.tellSomethingPredicted("InputHandled", player, 0, "CROUCH", "CROUCH")
		if _walkState.IsCrouching(player) then
			_walkState.UpdateBodyState(player, "Standing")
			_animations.new("CrouchUp", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):play(0.4)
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
			}):play(0.4)
			stepAnimations(player, player.Character)
		end
	end,
	["PRONE"] = function(player, state, additionalCheckToIgnore)
		if _checker.HasBlock(player, "RecentlyCrouched") then return end

		local exceptions = _checker.Exceptions("Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional")
		if _checker.IsBlockedExceptBatch(player, 3, exceptions) then return end

		_binder.tellSomethingPredicted("InputHandled", player, 0, "PRONE", "PRONE")
		if _walkState.IsCrouching(player) then
			_walkState.UpdateBodyState(player, "Prone")
			_animations.new("GoProne", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):play(0.4)
			stepAnimations(player, player.Character)

			Simulation.CharacterOpts[player.Character]["TurningAngle"] = 0.25
			Simulation.CharacterOpts[player.Character]["AnimationTurningAngle"] = 999
		else
			_walkState.UpdateBodyState(player, "Crouched")
			_animations.new("GetUpProne", player.Character.Humanoid.Animator, {
				priority = Enum.AnimationPriority.Action }):play(0.6)
			stepAnimations(player, player.Character)

			Simulation.CharacterOpts[player.Character]["TurningAngle"] = 0.37
			Simulation.CharacterOpts[player.Character]["AnimationTurningAngle"] = 1.4
		end
	end,
	["SPRINT"] = function(player, state, additionalCheckToIgnore)
		local ps = playerSim[player]
		if ps then ps.holdingSprint = state end

		if state then
			if not canStartSprint(player, additionalCheckToIgnore) then return end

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
			local exceptions = _checker.Exceptions("Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional")
			if _checker.IsBlockedExceptBatch(player, 3, exceptions, false) then return end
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

			Simulation.CharacterOpts[player.Character]["AllowCharacterMovement"] = false

			-- TODO: ENVIRONMENTAL!!!!!!!
			_animations.new("QuickGetUp".. safeRandom(player.Character, 1, 2), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "GettingUp")
					_checker.RemoveBlock(player, "GettingUp")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					_checker.ScheduleBlockRemoval(player, "RecentlyProned", 1.2)

					Simulation.CharacterOpts[player.Character]["AllowCharacterMovement"] = true
					Simulation.CharacterOpts[player.Character]["TurningAngle"] = 0.37
					Simulation.CharacterOpts[player.Character]["AnimationTurningAngle"] = 1.4
				end,
				priority = Enum.AnimationPriority.Action2,
				preserveCFrame = true,
			}):play(0.35)

			_walkState.UpdateBodyState(player, "Standing")
			_binder.tellSomethingPredicted("GettingUp", player, 0)
		else
			if _checker.IsBlockedExceptBatch(player, 3, {"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			if playerData.Stamina <= 500 then playerData.Stamina = 0 else playerData.Stamina -= 200 end

			local humanoid = player.Character.Humanoid

			local relatedCFrame =
				getRewoundCFrame(player, getRewindTime(player)) or player.Character.HumanoidRootPart.CFrame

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

			Simulation.CharacterOpts[player.Character]["AllowCharacterMovement"] = false

			_binder.tellSomethingPredicted("InputHandled", player, 0, "PANIC", "PANIC")

			local anim = _animations.new("PanicFall".. safeRandom(player.Character, 1, 2), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "PanicFalling")
					_checker.RemoveBlock(player, "PanicFalling")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					_checker.ScheduleBlockRemoval(player, "RecentlyProned", 0.95)
					scheduler.schedule(player, "PanicFallReenable", 0.4)
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = speed,
				preserveCFrame = true,
			})

			if playerData.CurrentItem ~= "NONE" then
				_animations.new(_animList.GetAnimationInstance(playerData.CurrentItem.Name.. "PanicFallIdle"),
				humanoid.Animator, { speed = speed, priority = Enum.AnimationPriority.Action3 }):play(0.25)
			end

			movementRagdoll(player, (anim:getLength() - 0.6) / speed, 0.7, 5.5)
			anim:Play(0.25)

			_binder.tellSomethingPredicted("PanicFalling", player, 0)
			_walkState.UpdateBodyState(player, "Prone")
		end
	end,
	["VAULT"] = function(player, state, additionalCheckToIgnore)

	end,
}

local function pollMovementInputs()
	for player, entry in pairs(movementInputs) do
		local prev = entry.prev

		for _, input in entry.list do
			local name = input.name
			local state = input.action:GetState()

			if state ~= prev[name] then
				prev[name] = state

				local handler = actions[name]
				if handler then
					local additionalCheckToIgnore = ""
					local equipped = require(player.PlayerData).CurrentItem
					if equipped ~= "NONE" then additionalCheckToIgnore = equipped.Name .. "Equipped" end

					handler(player, state, additionalCheckToIgnore)
				end
			end
		end
	end
end

local function track(player: Player)
    scuffTimeLimits[player] = time()

	local ps = {
		Scheduled = {},
		unragdollWatch = false,
		floorWatch = false,
		sprinting = false
	}
	playerSim[player] = ps

	if simState.Enabled then
		ps.SimHandle = simState.track(ps, {
			fields = { "lastBackSide", "unragdollWatch", "unragdollStart", "floorWatch", "floorStart", "sprinting" },
		})
	end

	scheduler.removeOwner(player)

	task.spawn(function()
		repeat task.wait() until player:FindFirstChild("PlayerData") or not player.Parent
		if not player.Parent then return end
		_walkState.newStateData(player)
	end)

	task.spawn(function()
		local movementContext = player:WaitForChild("Inputs"):WaitForChild("Movement")
		if not player.Parent then return end

		local list, prev = {}, {}
		for _, action in ipairs(movementContext:GetChildren()) do
			if action:IsA("InputAction") then
				table.insert(list, { name = action.Name, action = action })
				prev[action.Name] = action:GetState()
			end
		end

		table.sort(list, function(a, b) return a.name < b.name end)

		local entry = { list = list, prev = prev }
		if simState.Enabled then
			entry.SimHandle = simState.track(entry, { maps = { "prev" } })
		end

		movementInputs[player] = entry
	end)

	local function onCharacter(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
        local hrp: BasePart = character:WaitForChild("HumanoidRootPart")

		if rns:IsClient() then
			rns:SetPredictionMode(hum, Enum.PredictionMode.On)
			rns:SetPredictionMode(hum.Animator, Enum.PredictionMode.On)
		end

		task.spawn(function()
			_walkState.PrepareRagdoll(character)
			print("Constructed ragdoll joints for ".. character.Name)
		end)

		characterTurnAnimData[character] = {
			["LastTurnAngle"] = 0,
			["CurrentAngle"] = 0,
			["LastFoot"] = "Right",
			["LastMoveTime"] = 0,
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

		gaits[character] = { name = nil, key = nil, phase = 0, scale = nil, baseSpeed = nil,
			prevMoving = false, carryDir = Vector3.zero }

		Simulation.CharacterAnimations[character] = {}
		Simulation.CharacterAnimations[character]["LastLimbCFrames"] = {}
		for _, id in ipairs(ANIM_SLOTS) do
			Simulation.CharacterAnimations[character][id] = {}
		end

		for _, v in ipairs(character:GetChildren()) do
			if not v:IsA("BasePart") or v.Name == "HumanoidRootPart" or v.Name == "Torso" then continue end
			Simulation.CharacterAnimations[character]["LastLimbCFrames"][v.Name] = {time(), v.CFrame}
		end

		if rns:IsServer() then hrp:SetAttribute("AnimationSeed", math.random(1, 10000000)) end

		hum.AutoRotate = false

		hrp.CanQuery = false
		hrp.CanCollide = false
		hrp.CanTouch = false

		local playerToPlayerHitbox = character:FindFirstChild(player.Name.. "CharacterBox")
		if not playerToPlayerHitbox then
			playerToPlayerHitbox = Instance.new("Part")
			playerToPlayerHitbox.CollisionGroup = "Character"
			playerToPlayerHitbox.Size = Vector3.new(4.5, 4.5, 2)
			playerToPlayerHitbox.CanQuery = false
			playerToPlayerHitbox.CanTouch = false
			playerToPlayerHitbox.AudioCanCollide = false
			playerToPlayerHitbox.Transparency = 1
			playerToPlayerHitbox.Anchored = true
			playerToPlayerHitbox.Name = player.Name.. "CharacterBox"
			playerToPlayerHitbox.Parent = character
		end

		local simHandles = {}
		if simState.Enabled then
			local limbData, legStates = Simulation.CharacterLimbData[character], Simulation.CharacterLegStates[character]

			for _, id in ipairs(ANIM_SLOTS) do
				table.insert(simHandles, simState.track(Simulation.CharacterAnimations[character][id], {
					fields = { "id", "name", "anim", "baseSpeed", "speedScale" },
				}))
			end
			table.insert(simHandles, simState.track(characterTurnAnimData[character], {
				fields = { "CurrentAngle", "LastFoot", "LastMoveTime", "LocoDir",
					"StrafeDir", "RunAnimStand", "RunAnimCrouch", "LastAnimTime" },
			}))
			table.insert(simHandles, simState.track(Simulation.CharacterOpts[character], {
				fields = { "AllowHeadRotation", "AllowCharacterMovement", "TurningAngle", "AnimationTurningAngle" },
			}))
			table.insert(simHandles, simState.track(gaits[character], {
				fields = { "name", "key", "phase", "scale", "baseSpeed", "prevMoving", "carryDir" },
			}))

			for _, name in { "Neck", "LShoulder", "RShoulder", "LHip", "RHip" } do
				table.insert(simHandles, simState.track(limbData[name], { fields = { "lastC0" } }))
			end
			for _, side in { "Left", "Right" } do
				table.insert(simHandles, simState.track(legStates[side], { fields = { "rot", "offset" } }))
			end
		end

		if rns:IsClient() then
			rns:SetPredictionMode(playerToPlayerHitbox, Enum.PredictionMode.On)
			rns:SetPredictionMode(hum, Enum.PredictionMode.On)
		end

		local updateMovementModifiers = nil
		local logicConnect = rns:BindToSimulation(function(dt: number)
			stepCharacter(player, character, hrp, dt, playerToPlayerHitbox)
			if updateMovementModifiers then updateMovementModifiers(dt) end
			stepAnimations(player, character, dt)
			stepFootsteps(player, character, dt)
			stepActiveMovement(player, character)
		end, Enum.StepFrequency.Hz60, 2200)

		activeCharacters[player] = playerToPlayerHitbox

		local function updateFootsteps()
			local animations = Simulation.CharacterAnimations[character]
			if not animations then return end

			local material = hum.FloorMaterial.Name
			if not normalVolumeValues[material] then material = "Metal" end

			local footstepBuffer = animations["FootstepBuffer"]
			if footstepBuffer then footstepBuffer:goAway() end

			animations["FootstepBuffer"] = _audio.new(rs.Sounds.Movement.Footsteps, material, 24, 10)
		end

		local footsteps = hum:GetPropertyChangedSignal("FloorMaterial"):Connect(updateFootsteps)
		updateFootsteps()

		local backwardsTweener = newSpeedTweener(player, "MovingBackwards")
		local sideTweener = newSpeedTweener(player, "SideMovement")
		local rapidTurnTweener = newSpeedTweener(player, "RapidTurn")
		local fellDownTweener = newSpeedTweener(player, "FellDown")

		updateMovementModifiers = function(dt: number)
			local moveDirection = hum.MoveDirection

			local walkData = _walkState.GetWalkStateData(player)
			if not walkData then return end

			if moveDirection ~= walkData.MoveModLastVec then
				walkData.MoveModLastVec = moveDirection

				local localMove = hrp.CFrame:VectorToObjectSpace(moveDirection)

				local movingAlongZ = false
				local backwards = false

				if localMove.Z > 0.1 then
					_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

					movingAlongZ = true
					backwards = true

					local debuff = -5
					if walkData.BodyState == "Crouched" then
						debuff = -2.5
					elseif walkData.BodyState == "Prone" then
						debuff = -3
					end

					backwardsTweener.To(debuff, 0.6)
				else
					if localMove.Z < -0.1 then movingAlongZ = true end

					backwardsTweener.To(0, 0.9)
				end

				local sideDebuff = -6
				if walkData.BodyState == "Standing" then
					if backwards then sideDebuff = -2 end
				elseif walkData.BodyState == "Crouched" then
					sideDebuff = -2.5
				else
					sideDebuff = -3
				end

				local sideDir = moveDirection:Dot(hrp.CFrame.RightVector)
				if sideDir > 0.1 or sideDir < -0.1 then
					if walkData.BodyState == "Prone" and movingAlongZ then
						_walkState.ChangeAdditionalSpeed(player, "CantDiagonalProne", -10)
					else _walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne") end

					_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

					sideTweener.To(sideDebuff, 0.45)
				else
					_walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne")

					sideTweener.To(0, 0.9)
				end

				local forward = moveDirection:Dot(hrp.CFrame.LookVector)
				local dir = Vector2.new(sideDir, forward)

				local last = walkData.MoveModLastDir or Vector2.zero
				local diff = dir - last

				walkData.MoveModLastDir = dir
				if diff.Magnitude > 0.06 then
					_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

					local change = math.clamp(diff.Magnitude * 9, 1, 5)
					rapidTurnTweener.To(0, change / 2, -change)

					if time() >= (scuffTimeLimits[player] or 0) then
						local loudnessMultiplier = 1

						if walkData.BodyState == "Crouched" then
							loudnessMultiplier = 0.4
						elseif walkData.BodyState == "Prone" then
							loudnessMultiplier = 0.25
						end

						local material = scuffsByMaterial[hum.FloorMaterial.Name]
						if material then
							_audio.playOnce(rs.Sounds.Movement.FootstepScuffs, material.. "Scuff", character.HumanoidRootPart, 0.12 * loudnessMultiplier)
						end
						_audio.playOnce(rs.Sounds.Movement, "RapidTurn", character.HumanoidRootPart, 0.27 * loudnessMultiplier)
						_audio.playOnce(rs.Sounds.Movement, "EquipmentMovement", character.HumanoidRootPart, 0.13 * loudnessMultiplier)

						playItemHandlingSound(player, character.Torso, 0.35)

						scuffTimeLimits[player] = time() + 0.4
					end
				end
			end

			backwardsTweener.Step(dt)
			sideTweener.Step(dt)
			rapidTurnTweener.Step(dt)
			fellDownTweener.Step(dt)
		end

		local lastPosition = hrp.Position

		local stateChangedConnect = hum.StateChanged:Connect(function(old, new)
			if new == Enum.HumanoidStateType.Freefall then
				scheduler.schedule(player, "FreefallRagdoll", 0.8)
			end

			if old == Enum.HumanoidStateType.Freefall then
				scheduler.cancel(player, "FreefallRagdoll")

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

					fellDownTweener.To(0, 2, -6)
				end
			else
				lastPosition = hrp.Position
			end
		end)

		local cleanedUp = false
		local charDestroyal = nil
		local theInevitable = nil

		local function cleanup()
			if cleanedUp then return end
			cleanedUp = true

			for _, h in simHandles do simState.untrack(h) end

			activeCharacters[player] = nil
			positionHistory[player] = nil

			logicConnect:Disconnect()
			playerToPlayerHitbox:Destroy()

			gaits[character] = nil

			local animations = Simulation.CharacterAnimations[character]
			if animations then
				local buffer = animations["FootstepBuffer"]
				if buffer then buffer:goAway() end

				local connects = animations["FootstepConnects"]
				if connects then
					for _, connection in connects do connection:Disconnect() end
				end
			end

			local turnData = characterTurnAnimData[character]
			if turnData and turnData.LatestTurnTrack then
				turnData.LatestTurnTrack:Destroy()
			end

			Simulation.CharacterAnimations[character] = nil
			Simulation.CharacterLegStates[character] = nil
			Simulation.CharacterLimbData[character] = nil
			Simulation.CharacterOpts[character] = nil
			characterTurnAnimData[character] = nil

			footsteps:Disconnect()
			stateChangedConnect:Disconnect()
			if charDestroyal then charDestroyal:Disconnect() end
			if theInevitable then theInevitable:Disconnect() end

			scheduler.cancel(player, "FreefallRagdoll")
			ps.floorWatch = false
			ps.floorStart = nil

			backwardsTweener.Destroy()
			sideTweener.Destroy()
			rapidTurnTweener.Destroy()
			fellDownTweener.Destroy()
		end

		charDestroyal = character.Destroying:Once(cleanup)
		theInevitable = hum.Died:Once(cleanup)
	end

	if player.Character then task.spawn(onCharacter, player.Character) end
	player.CharacterAdded:Connect(onCharacter)
end

local floorParams = RaycastParams.new()
floorParams.RespectCanCollide = true
floorParams.FilterType = Enum.RaycastFilterType.Exclude

function Simulation.Initialize()
	-- I'm lazy to create a separate file now but this has to be within idk CLIENT GAME MANAGER NOT THE MOVEMENT SCRIPT!!!!!!!!!!
	rns:BindToSimulation(function() simState.beginFrame() end, Enum.StepFrequency.Hz60, 500)
	scheduler.start(500)

	simState.onFrameStart(pollMovementInputs)
	_walkState.Initialize()

	local function stepUnragdollWatch(player, ps)
		local character = player.Character
		local torso = character and character:FindFirstChild("Torso")
		if not torso or not character.Parent then
			ps.unragdollWatch, ps.unragdollStart = false, nil
			return
		end

		movementRayParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, character}
		local raycast = workspace:Spherecast(torso.Position, 0.5, Vector3.new(0, -50, 0), movementRayParams)
		if not raycast then return end

		if (raycast.Position - torso.Position).Magnitude < 1 then
			local now = time()
			if not ps.unragdollStart then ps.unragdollStart = now end
			if now > ps.unragdollStart + 0.2 then
				ps.unragdollWatch, ps.unragdollStart = false, nil
				_walkState.Unragdoll(player, 0.2)
				scheduler.schedule(player, "FinishUnragdoll", 0.25)
			end
		else
			ps.unragdollStart = nil
		end
	end

	local function stepFloorWatch(player, ps)
		local character = player.Character
		local torso = character and character:FindFirstChild("Torso")
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if not torso or not hrp then return end

		floorParams.FilterDescendantsInstances = {character}
		local raycast = workspace:Raycast(torso.Position, hrp.CFrame.UpVector * -5, floorParams)
		if not raycast then return end

		if (raycast.Position - torso.Position).Magnitude < 0.7 then
			local now = time()
			if not ps.floorStart then ps.floorStart = now end
			if now > ps.floorStart + 0.4 then
				ps.floorWatch, ps.floorStart = false, nil
				_walkState.Unragdoll(player, 0.2)
			end
		else
			ps.floorStart = nil
		end
	end

	rns:BindToSimulation(function()
		for player, ps in pairs(playerSim) do retrySprint(player, ps) end
	end, Enum.StepFrequency.Hz60, 2500)

	rns:BindToSimulation(function()
		for player, ps in pairs(playerSim) do
			if not _checker.HasBlock(player, "RAGDOLLED") then continue end
			if ps.unragdollWatch then stepUnragdollWatch(player, ps) end
			if ps.floorWatch then stepFloorWatch(player, ps) end
		end
	end, Enum.StepFrequency.Hz60, 2100)

	for _, p in ipairs(pls:GetPlayers()) do track(p) end
	pls.PlayerAdded:Connect(track)

	pls.PlayerRemoving:Connect(function(p)
		local entry = movementInputs[p]
		if entry then simState.untrack(entry.SimHandle) end
		movementInputs[p] = nil

		local ps = playerSim[p]
		if ps then simState.untrack(ps.SimHandle) end
		playerSim[p] = nil

		scheduler.removeOwner(p)

        positionHistory[p] = nil
        scuffTimeLimits[p] = nil
	end)

	rns.PreAnimation:Connect(function(_)
		for rplayer in pairs(activeCharacters) do
			local character = rplayer.Character
			local limbData = character and Simulation.CharacterLimbData[character]
			if not limbData then continue end

			for _, v in limbData do
				if type(v) ~= "table" then continue end
				v.joint.C0 = v.lastC0
			end
		end
	end)
end

return Simulation