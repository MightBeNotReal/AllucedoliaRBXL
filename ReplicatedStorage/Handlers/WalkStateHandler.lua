--!native
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local _mobState = require(script.Parent.MobStateHandler)

local _checker = require(rs.ActionChecker)
local _audio = require(rs.AudioHandler)

local _anim = require(rs.VisualEffects.AnimatingModule)

local valueBinder = require(rs.ValueBinder)
local simState = require(rs.SimState)

export type WalkStateData = {
    Player: Player,

    RawWalkSpeed: number,
    TargetWalkSpeed: number?,

    SpeedBase: number?,
    SpeedFactor: number?,

    BodyState: string,
    IsRunning: boolean,

    ExhaustionStage: number,

    AdrenalineRush: number,
    HardDamage: number,

    RunningDebounce: number,

    runStart: number,
    runDuration: number,
    targetRunSpeed: number,
    CurrentState: number?,
    lastMoveDir: Vector3?,

    FreeMove: any?,
    FreeDriveDir: Vector3?,
    FreeDriveSpeed: number?,

    TimedSpeeds: { [string]: number },
    RagdollAt: number?,
    UnragdollAt: number?,
    GetupStart: number?,
    GetupTransforms: { [Instance]: CFrame }?,

    ScheduledSpeeds: { [string]: ScheduledSpeed },

    TweenTargets: { [string]: number },
    TweenRates: { [string]: number },
    MoveModLastDir: Vector2,
    MoveModLastVec: Vector3,

    SimHandle: any,
}

export type ScheduledSpeed = {
    identifier: string,
    kind: string,
    at: number,
    amount: number?,
    duration: number?,
}

local Manager = {}
Manager.__index = Manager

Manager.CurrentStoredStates = {}

Manager.SpeedState = {
    Downed = 0,
    Walking = 1,
    Running = 2
}

Manager.ExhaustionStage = {
    None = 0,
    Low = 1,
    Late = 2
}

Manager.SpeedValues = {
    [0] = 0,
    [1] = 16,
    [2] = 28
}

Manager.WeightStaminaConsumption = {
    [0] = 0, -- 0, 0
    [2] = 0.65, -- 2, 0.65
    [4.5] = 1.7, -- 4.5, 1.7
    [7] = 2.5 -- 7, 2.5
}

Manager.WeightSpeedDecrease = {
    [0] = 0, -- 0, 0
    [2] = 1, -- 2, 1
    [4] = 2, -- 4, 2
    [7] = 3 -- 7, 3
}

Manager.LOW_EXHAUSTION_THRESHOLD = 1200
Manager.LATE_EXHAUSTION_THRESHOLD = 600

Manager.MAX_EXHAUSTION_SLOWDOWN = 6

Manager.BASE_STAMINA_COST = 2
Manager.BASE_STAMINA_REGEN = 1.2

Manager.WALKSPEED_ACCEL = 35
Manager.WALKSPEED_DECEL = 45

Manager.FREE_MOVE_ARRIVE_RADIUS = 0.35
Manager.FREE_MOVE_ARRIVE_GAIN = 25
Manager.FREE_MOVE_DEFAULT_TURN_RATE = 14
Manager.FREE_MOVE_END_SPEED = 0.5

Manager.GetWalkStateData = function(owner: any): WalkStateData?
    local player = owner:IsA("Player") and owner or pls:GetPlayerFromCharacter(owner)
    if not player then return end

    local playerData = player:FindFirstChild("PlayerData")
    if not playerData then return end

    return require(playerData).WalkStateData
end

Manager.IsRunning = function(character: Model): boolean
    local data = Manager.GetWalkStateData(character)
    return data.IsRunning
end

Manager.IsStanding = function(character: Model): boolean
    local data = Manager.GetWalkStateData(character)
    if not data then return true end
    return data.BodyState == "Standing"
end

Manager.IsCrouching = function(character: Model): boolean
    local data = Manager.GetWalkStateData(character)
    if not data then return false end
    return data.BodyState == "Crouched"
end

Manager.IsProne = function(character: Model): boolean
    local data = Manager.GetWalkStateData(character)
    if not data then return false end
    return data.BodyState == "Prone"
end

Manager.GetExhaustionStage = function(character: Model): boolean
    local data = Manager.GetWalkStateData(character)
    return data.ExhaustionStage
end

Manager.GetClosestThreshold = function(table, value): number
    for i, v in pairs(table) do
        if i >= value then return v end
    end
    return 0
end

Manager.GetStaminaCost = function(character: Model): number
    local data = Manager.GetWalkStateData(character)

    local modifierCost = Manager.GetClosestThreshold(Manager.WeightStaminaConsumption, _mobState.Weight(character))
    if data.AdrenalineRush > 0 then modifierCost -= 1 end

    return Manager.BASE_STAMINA_COST - modifierCost
end

Manager.AddDebounce = function(character: Model, debounce: number): ()
    local data = Manager.GetWalkStateData(character)
    data.RunningDebounce += debounce
end

Manager.GetStaminaRegen = function(character: Model): number
    return math.clamp(Manager.BASE_STAMINA_REGEN - Manager.GetWalkStateData(character).HardDamage, 0.4, 1.2)
end

Manager.SpeedDebuffs = {}
Manager.ChangeAdditionalSpeed = function(player: Player, identifier: string, amount: number)
    if not Manager.SpeedDebuffs[player] then Manager.SpeedDebuffs[player] = {} end
    Manager.SpeedDebuffs[player][identifier] = amount

    local data = Manager.GetWalkStateData(player)
    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed)
end

Manager.RemoveAdditionalSpeed = function(player: Player, identifier: string)
    if not Manager.SpeedDebuffs[player] then return end
    Manager.SpeedDebuffs[player][identifier] = nil

    local data = Manager.GetWalkStateData(player)
    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed)
end

local APPLY_SUFFIX, REMOVE_SUFFIX = "#Apply", "#Remove"

Manager.ScheduleAdditionalSpeed = function(player: Player, identifier: string, delay: number, amount: number, duration: number?)
    local data = Manager.GetWalkStateData(player)
    if not data then return end

    local key = identifier .. APPLY_SUFFIX
    if delay <= 0 then
        data.ScheduledSpeeds[key] = nil
        if duration then
            Manager.AddTimedSpeed(player, identifier, amount, duration)
        else
            Manager.ChangeAdditionalSpeed(player, identifier, amount)
        end
        return
    end

    data.ScheduledSpeeds[key] = table.freeze({
        identifier = identifier,
        kind = "Apply",
        at = time() + delay,
        amount = amount,
        duration = duration,
    })
end

Manager.ScheduleRemoveAdditionalSpeed = function(player: Player, identifier: string, delay: number)
    local data = Manager.GetWalkStateData(player)
    if not data then return end

    local key = identifier .. REMOVE_SUFFIX
    if delay <= 0 then
        data.ScheduledSpeeds[key] = nil
        data.TimedSpeeds[identifier] = nil
        Manager.RemoveAdditionalSpeed(player, identifier)
        return
    end

    data.ScheduledSpeeds[key] = table.freeze({
        identifier = identifier,
        kind = "Remove",
        at = time() + delay,
    })
end

Manager.CancelScheduledSpeed = function(player: Player, identifier: string, alsoRemove: boolean?)
    local data = Manager.GetWalkStateData(player)
    if not data then return end

    data.ScheduledSpeeds[identifier .. APPLY_SUFFIX] = nil
    data.ScheduledSpeeds[identifier .. REMOVE_SUFFIX] = nil

    if alsoRemove then
        data.TimedSpeeds[identifier] = nil
        Manager.RemoveAdditionalSpeed(player, identifier)
    end
end

Manager.CancelScheduledSpeeds = function(player: Player, prefix: string?)
    local data = Manager.GetWalkStateData(player)
    if not data then return end

    if not prefix then
        table.clear(data.ScheduledSpeeds)
        return
    end

    local scheduled = data.ScheduledSpeeds
    local doomed = {}
    for key, entry in scheduled do
        if string.sub(entry.identifier, 1, #prefix) == prefix then
            doomed[#doomed + 1] = key
        end
    end
    for _, key in ipairs(doomed) do scheduled[key] = nil end
end

Manager.IsSpeedScheduled = function(player: Player, identifier: string): boolean
    local data = Manager.GetWalkStateData(player)
    if not data then return false end

    return data.ScheduledSpeeds[identifier .. APPLY_SUFFIX] ~= nil
        or data.ScheduledSpeeds[identifier .. REMOVE_SUFFIX] ~= nil
end

Manager.AddTimedSpeed = function(player: Player, identifier: string, amount: number, duration: number)
    local data = Manager.GetWalkStateData(player)
    data.TimedSpeeds[identifier] = duration

    Manager.ChangeAdditionalSpeed(player, identifier, amount)
end

Manager.GetSpeedLoss = function(player: Player): number
    local modifier = 1
    if Manager.GetWalkStateData(player).AdrenalineRush > 0 then modifier = 2 end

    local change = Manager.GetClosestThreshold(Manager.WeightStaminaConsumption, _mobState.Weight(player)) / modifier
    if Manager.SpeedDebuffs[player] then
        for _, v in pairs(Manager.SpeedDebuffs[player]) do change += v end
    end

    local stamina = _mobState.Stamina(player)
    if stamina <= Manager.LOW_EXHAUSTION_THRESHOLD and Manager.IsRunning(player.Character) then
        local alpha = math.clamp(
            (Manager.LOW_EXHAUSTION_THRESHOLD - stamina) / Manager.LOW_EXHAUSTION_THRESHOLD, 0, 1)
        change += Manager.MAX_EXHAUSTION_SLOWDOWN * alpha
    end

    return -change
end

Manager.newStateData = function(player: Player, rawWalkSpeed: number): WalkStateData
    local self: WalkStateData = setmetatable({
        Player = player,

        RawWalkSpeed = rawWalkSpeed or 16,
        TargetWalkSpeed = nil,

        BodyState = "Standing",
        IsRunning = false,

        ExhaustionStage = 0,

        AdrenalineRush = 0,
        HardDamage = 0,

        RunningDebounce = 0,

        runStart = 0,
        runDuration = 1,
        targetRunSpeed = rawWalkSpeed or 16,

        TimedSpeeds = {},
        ScheduledSpeeds = {},

        TweenTargets = {},
        TweenRates = {},
        MoveModLastDir = Vector2.zero,
        MoveModLastVec = Vector3.zero,
    }, Manager)

    require(player.PlayerData).WalkStateData = self

    if simState.Enabled then
        self.SimHandle = simState.track(self, {
            fields = {
                "IsRunning", "CurrentState", "BodyState",
                "RawWalkSpeed", "TargetWalkSpeed",
                "SpeedBase", "SpeedFactor", "ExhaustionStage",
                "MoveModLastDir", "MoveModLastVec",
                "runStart", "runDuration", "targetRunSpeed",
                "HardDamage", "AdrenalineRush", "RunningDebounce", "lastMoveDir",
                "RagdollAt", "UnragdollAt", "GetupStart",
                "FreeMove", "FreeDriveDir", "FreeDriveSpeed",
                {
                    key = "Stamina",
                    get = function() return require(player.PlayerData).Stamina end,
                    set = function(v) require(player.PlayerData).Stamina = v end,
                },
            },
            maps = {
                "TimedSpeeds",
                "ScheduledSpeeds",
                "GetupTransforms",
                "TweenTargets",
                "TweenRates",
                {
                    key = "SpeedDebuffs",
                    get = function() return Manager.SpeedDebuffs[player] end,
                    set = function(v) Manager.SpeedDebuffs[player] = v end,
                },
            },
        })
    end

    for i = #Manager.CurrentStoredStates, 1, -1 do
        if Manager.CurrentStoredStates[i].Player == player then
            simState.untrack(Manager.CurrentStoredStates[i].SimHandle)
            table.remove(Manager.CurrentStoredStates, i)
        end
    end
    Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = self

    return self
end

Manager.ChangeWalkSpeed = function(player: Player, walkSpeed: number): ()
    if not player.Character then return end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    data.RawWalkSpeed = walkSpeed

    local target = math.max(0, math.clamp(walkSpeed, 0, 32) - Manager.GetSpeedLoss(player))
    data.TargetWalkSpeed = target
end

local function stepWalkSpeed(data: WalkStateData, dt: number)
    local target = data.TargetWalkSpeed
    if not target then return end

    local char = data.Player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if data.SpeedHumanoid ~= hum then
        data.SpeedHumanoid = hum
        hum.WalkSpeed = target
        return
    end

    if target <= 0.001 then
        data.SpeedBase = 0
        if hum.WalkSpeed ~= 0 then hum.WalkSpeed = 0 end
        return
    end

    local factor = data.SpeedFactor
    local base = data.SpeedBase or hum.WalkSpeed
    if base ~= target then
        local maxDelta = (target > base and Manager.WALKSPEED_ACCEL or Manager.WALKSPEED_DECEL) * dt
        base += math.clamp(target - base, -maxDelta, maxDelta)
    end
    data.SpeedBase = base

    local final = base * factor
    if hum.WalkSpeed ~= final then hum.WalkSpeed = final end
end

local function runAlpha(data: WalkStateData): number
    return math.clamp((time() - data.runStart) / data.runDuration, 0, 1)
end

local function flatYaw(v: Vector3): number return math.atan2(-v.X, -v.Z) end
local function wrapPi(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end

local freeMoveEndHandlers: { [string]: (Player, string) -> () } = {}
Manager.OnFreeMovementEnd = function(tag: string, fn: (Player, string) -> ()) freeMoveEndHandlers[tag] = fn end

Manager.IsFreeMoving = function(player: Player, tag: string?): boolean
	local data = Manager.GetWalkStateData(player)
	local fm = data and data.FreeMove
	return fm ~= nil and (tag == nil or fm.Tag == tag)
end

local function endFreeMovement(player: Player, data, reason: string)
	local fm = data.FreeMove
	if not fm then return end
	data.FreeMove = nil
    data.FreeDriveDir, data.FreeDriveSpeed = nil, nil

	if fm.BlockPriority then _checker.RemoveBlock(player, "FreeMovement") end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then hum:Move(Vector3.zero, false) end

	Manager.ChangeWalkSpeed(player, data.RawWalkSpeed)

	local handler = fm.Tag and freeMoveEndHandlers[fm.Tag]
	if handler then handler(player, reason) end
end

Manager.StopFreeMovement = function(player: Player, reason: string?)
	local data = Manager.GetWalkStateData(player)
	if data then endFreeMovement(player, data, reason or "Stopped") end
end

Manager.StartFreeMovement = function(player: Player, opts: { [string]: any })
	local data = Manager.GetWalkStateData(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not data or not hrp then return end

	local mode = opts.Mode or (opts.Target and "Point" or "Velocity")

	local fm = {
		Mode = mode,
		Tag = opts.Tag,
		Start = time(),
		Turn = opts.Turn or "Auto",
		FacePoint = opts.FacePoint,
		FaceDir = opts.FaceDirection,
		TurnRate = opts.TurnRate or Manager.FREE_MOVE_DEFAULT_TURN_RATE,
		BlockPriority = opts.BlockPriority,
	}

	if mode == "Point" then
		local target = opts.Target
		assert(typeof(target) == "Vector3", "StartFreeMovement: point needs a Vector3 bro")

		local speed = opts.Speed or 24
		local dist = Vector3.new(target.X - hrp.Position.X, 0, target.Z - hrp.Position.Z).Magnitude

		fm.Target = target
		fm.Speed = speed
		fm.Duration = opts.Duration or (dist / speed * 2 + 0.25)
	else
		local velocity = opts.Velocity
		if not velocity or velocity == "Current" then velocity = hrp.AssemblyLinearVelocity end
		velocity = Vector3.new(velocity.X, 0, velocity.Z)

		local speed = velocity.Magnitude
		local duration = opts.Duration
		local friction = opts.Friction
		if not friction then friction = (duration and duration > 0) and speed / duration or 40 end
		if not duration then duration = friction > 0 and speed / friction or 0 end

		fm.Speed = speed
		fm.Dir = speed > 1e-3 and velocity / speed or Vector3.zero
		fm.Friction = friction
		fm.Duration = duration
	end

	if data.FreeMove then endFreeMovement(player, data, "Interrupted") end
	data.FreeMove = table.freeze(fm)

	if opts.StopRunning ~= false and data.IsRunning then Manager.UpdateRunningState(player) end
	if fm.BlockPriority then _checker.AddBlock(player, "FreeMovement", fm.BlockPriority, "Movement", false) end
end

local function stepFreeTurn(fm, hrp: BasePart, moveDir: Vector3, dt: number)
	local want
	if fm.Turn == "Movement" then
		want = moveDir
	elseif fm.Turn == "Face" then
		want = fm.FacePoint and (fm.FacePoint - hrp.Position) or fm.FaceDir
	end
	if not want then return end

	local flat = Vector3.new(want.X, 0, want.Z)
	if flat.Magnitude < 1e-3 then return end

	local current = flatYaw(hrp.CFrame.LookVector)
	local maxStep = fm.TurnRate * dt
	local step = math.clamp(wrapPi(flatYaw(flat) - current), -maxStep, maxStep)

	hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, current + step, 0)
end

local function stepFreeMovement(data: WalkStateData, dt: number, now: number): boolean
	local fm = data.FreeMove
	if not fm then return false end

	local player = data.Player
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp then
		endFreeMovement(player, data, "HardInterrupt")
		return false
	end

	local elapsed = now - fm.Start
	local finished = elapsed >= fm.Duration
	local dir, speed = Vector3.zero, 0

	if fm.Mode == "Point" then
		local pos = hrp.Position
		local toTarget = Vector3.new(fm.Target.X - pos.X, 0, fm.Target.Z - pos.Z)
		local dist = toTarget.Magnitude

		if dist <= Manager.FREE_MOVE_ARRIVE_RADIUS then
			finished = true
		else
			dir = toTarget / dist
			speed = math.min(fm.Speed, dist * Manager.FREE_MOVE_ARRIVE_GAIN, dist / dt)
		end
	else
		speed = math.max(fm.Speed - fm.Friction * elapsed, 0)
		dir = fm.Dir
		if fm.Speed > 0 and speed <= Manager.FREE_MOVE_END_SPEED then finished = true end
	end

	if finished then
		endFreeMovement(player, data, "Finished")
		return false
	end

	hum.WalkSpeed = speed
	hum:Move(dir, false)

    data.FreeDriveDir, data.FreeDriveSpeed = dir, speed

	if fm.Turn ~= "Auto" and fm.Turn ~= "Lock" then stepFreeTurn(fm, hrp, dir, dt) end
	return true
end

Manager.UpdateAdrenalineRush = function(player: Player, n: number): ()
    local data = Manager.GetWalkStateData(player)

    if data.CurrentState == Manager.SpeedState.Downed then return end

    data.AdrenalineRush += math.clamp(n, 4, 32)
    if rns:IsServer() then
        rs.RemoteEvents.Injuries.AdrenalineRush:FireClient(player, true)
    end
end

Manager.BuiltRagdolls = {}
Manager.RagdollSoundConnects = {}

local GETUP_BLEND_DURATION = 0.25

Manager.PrepareRagdoll = function(char: Model): ()
    if not char then return end
    if Manager.BuiltRagdolls[char] then return end

    local motors = {}
    for _, descendant in ipairs(char:GetDescendants()) do
        if descendant:IsA("Motor6D") then
            local motor = descendant
            local part0, part1 = motor.Part0, motor.Part1
            if not part0 or not part1 then continue end

            if not (part0:FindFirstChild("RagdollA0") and part1:FindFirstChild("RagdollA1")) then
                local a0 = Instance.new("Attachment")
                a0.CFrame = motor.C0
                a0.Name = "RagdollA0"
                a0.Parent = part0

                local a1 = Instance.new("Attachment")
                a1.CFrame = motor.C1
                a1.Name = "RagdollA1"
                a1.Parent = part1

                part1.CanCollide = true

                local socket = Instance.new("BallSocketConstraint")
                socket.Name = "RagdollConstraint"
                socket.Attachment0 = a0
                socket.Attachment1 = a1
                socket.LimitsEnabled = true
                socket.TwistLimitsEnabled = true
                socket.UpperAngle = 45
                socket.TwistUpperAngle = 45
                socket.TwistLowerAngle = -45
                socket.Enabled = false
                socket.Parent = motor

                if motor.Name == "Neck" then
                    socket.TwistUpperAngle = 30
                    socket.TwistLowerAngle = -30
                elseif motor.Name == "Left Shoulder" or motor.Name == "Right Shoulder" then
                    socket.UpperAngle = 120
                    socket.TwistUpperAngle = 120
                    socket.TwistLowerAngle = -120
                elseif motor.Name == "Left Hip" or motor.Name == "Right Hip" then
                    socket.UpperAngle = 60
                    socket.TwistUpperAngle = 60
                    socket.TwistLowerAngle = -60
                end
            end

            table.insert(motors, motor)
        end
    end

    Manager.RagdollSoundConnects[char] = {}
    Manager.BuiltRagdolls[char] = motors
end

local function applyRagdoll(player: Player)
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local motors = Manager.BuiltRagdolls[char]
    if not hum or not motors then return end

    if _checker.HasBlock(player, "RAGDOLLED") then return end

    for _, bodyPart in ipairs(char:GetChildren()) do
        if not bodyPart:IsA("Part") then continue end
        if bodyPart.Name == "HumanoidRootPart" then continue end

        if not bodyPart:FindFirstChild("RagdollPart") then
            local ragdollPart = Instance.new("Part", bodyPart)
            ragdollPart.Size = bodyPart.Size / 1.65
            ragdollPart.CanCollide = true
            ragdollPart.CollisionGroup = "Ragdoll"
            ragdollPart.CanQuery = false
            ragdollPart.CanTouch = true
            ragdollPart.AudioCanCollide = false
            ragdollPart.Massless = true
            ragdollPart.CFrame = bodyPart.CFrame
            ragdollPart.Transparency = 1
            ragdollPart.Name = "RagdollPart"

            local soundConnects = Manager.RagdollSoundConnects[char]

            local params = RaycastParams.new()
            params.RespectCanCollide = true
            params.FilterDescendantsInstances = {char}
            params.FilterType = Enum.RaycastFilterType.Exclude

            if bodyPart.Name == "Torso" then
                local lastHit = 0
                soundConnects[#soundConnects+1] = ragdollPart.Touched:Connect(function(hit)
                    if os.clock() <= lastHit + 0.2 then return end
                    lastHit = os.clock()

                    if hit.Name == "RagdollPart" then return end

                    local soundPos = ragdollPart
                    local raycast = workspace:Raycast(soundPos.Position, soundPos.Position - hit.Position, params)
                    if raycast then
                        local soundBrick = Instance.new("Part")
                        soundBrick.Name = "BodyHitSoundPos"
                        soundBrick.Transparency = 1
                        soundBrick.CanCollide = false
                        soundBrick.CanTouch = false
                        soundBrick.AudioCanCollide = false
                        soundBrick.CanQuery = false
                        soundBrick.CastShadow = false
                        soundBrick.Position = raycast.Position:Lerp(soundPos.Position, 0.7)
                        soundBrick.Parent = hit

                        soundPos = soundBrick
                        task.delay(10, function() soundBrick:Destroy() end)
                    end

                    task.defer(function()
                        if simState.IsReplay then return end
                        _audio.playOnce(rs.Sounds.Movement, "BodyFall", soundPos, 0.67)
                        _audio.playOnce(rs.Sounds.Movement, "FallDown", soundPos, 0.34)
                    end)
                end)
            else
                local lastHit = 0
                soundConnects[#soundConnects+1] = ragdollPart.Touched:Connect(function(hit)
                    if os.clock() <= lastHit + 0.2 then return end
                    lastHit = os.clock()

                    local soundPos = ragdollPart
                    local raycast = workspace:Raycast(soundPos.Position, soundPos.Position - hit.Position, params)
                    if raycast then
                        local soundBrick = Instance.new("Part")
                        soundBrick.Name = "BodyHitSoundPos"
                        soundBrick.Transparency = 1
                        soundBrick.CanCollide = false
                        soundBrick.CanTouch = false
                        soundBrick.AudioCanCollide = false
                        soundBrick.CanQuery = false
                        soundBrick.CastShadow = false
                        soundBrick.Position = raycast.Position:Lerp(soundPos.Position, 0.7)
                        soundBrick.Parent = hit

                        soundPos = soundBrick
                        task.delay(10, function() soundBrick:Destroy() end)
                    end

                    task.defer(function()
                        if simState.IsReplay then return end
                        _audio.playOnce(rs.Sounds.Movement, "LimbImpact", soundPos, 0.14)
                    end)
                end)
            end

            local weld = Instance.new("WeldConstraint", ragdollPart)
            weld.Part0 = bodyPart
            weld.Part1 = ragdollPart
        end

        bodyPart.CollisionGroup = "RagdolledCharacter"
    end

    for _, v in ipairs(char:GetDescendants()) do
        if not v:IsA("BasePart") then continue end
        if not v.Parent:IsA("Accessory") then
            v.Massless = true
        else
            v.CanCollide = true
            v.CollisionGroup = "RagdolledCharacter"
        end
    end

    for _, motor in ipairs(motors) do
        local part0, part1 = motor.Part0, motor.Part1
        if part0 and part1 then
            local a1 = part1:FindFirstChild("RagdollA1")
            if a1 then
                a1.CFrame = part1.CFrame:ToObjectSpace(part0.CFrame * motor.C0)
            end
        end

        motor.Enabled = false
        local socket = motor:FindFirstChild("RagdollConstraint")
        if socket then socket.Enabled = true end
    end

    char.HumanoidRootPart.Massless = true
    char.HumanoidRootPart.CanCollide = false
    hum.PlatformStand = true

    hum:ChangeState(Enum.HumanoidStateType.Ragdoll)
    hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)

    Manager.ChangeAdditionalSpeed(player, "RAGDOLLED", -500)
    _checker.AddBlock(player, "RAGDOLLED", 4, "RAGDOLL", true)
end

local function applyUnragdoll(player: Player)
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local motors = Manager.BuiltRagdolls[char]
    local data = Manager.GetWalkStateData(player)
    if not hum or not motors or not data then return end

    for _, bodyPart in ipairs(char:GetDescendants()) do
        if not bodyPart:IsA("Part") then continue end
        if bodyPart.Name == "HumanoidRootPart" then continue end

        if bodyPart.CollisionGroup == "RagdolledCharacter" then
            bodyPart.CollisionGroup = "Default"

            local ragdollPart = bodyPart:FindFirstChild("RagdollPart")
            if ragdollPart then ragdollPart:Destroy() end
        else
            bodyPart.Massless = false
        end
    end

    local startTransforms = {}
    for _, motor in ipairs(motors) do
        local part0, part1 = motor.Part0, motor.Part1
        if part0 and part1 then
            startTransforms[motor] = motor.C0:Inverse() * part0.CFrame:Inverse() * part1.CFrame * motor.C1
        end
    end

    for _, motor in ipairs(motors) do
        motor.Enabled = true
        local socket = motor:FindFirstChild("RagdollConstraint")
        if socket then socket.Enabled = false end

        local startTransform = startTransforms[motor]
        if startTransform then
            motor.Transform = startTransform
        end
    end

    data.GetupStart = time()
    data.GetupTransforms = startTransforms

    local soundConnects = Manager.RagdollSoundConnects[char]
    for _, v in ipairs(soundConnects) do v:Disconnect() end
    table.clear(soundConnects)

    hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)

    hum:ChangeState(Enum.HumanoidStateType.GettingUp)

    char.HumanoidRootPart.Massless = false
    char.HumanoidRootPart.CanCollide = true
    hum.PlatformStand = false

    local torso = char.Torso
    local rootPart = char.HumanoidRootPart
    local flatLook = Vector3.new(torso.CFrame.LookVector.X, 0, torso.CFrame.LookVector.Z)
    if flatLook.Magnitude < 0.05 then
        flatLook = Vector3.new(torso.CFrame.UpVector.X, 0, torso.CFrame.UpVector.Z)
    end
    if flatLook.Magnitude > 0.05 then
        flatLook = flatLook.Unit
        rootPart.CFrame = CFrame.lookAt(torso.Position, torso.Position + flatLook)
        rootPart.AssemblyLinearVelocity = Vector3.zero
        rootPart.AssemblyAngularVelocity = Vector3.zero
    end

    Manager.RemoveAdditionalSpeed(player, "RAGDOLLED")
    _checker.RemoveBlock(player, "RAGDOLLED")
end

local function stepGetupBlends()
    local now = time()

    for _, v in ipairs(Manager.CurrentStoredStates) do
        local start = v.GetupStart
        local transforms = v.GetupTransforms
        if not start or not transforms then continue end

        local char = v.Player.Character
        local motors = char and Manager.BuiltRagdolls[char]
        if not motors then continue end

        local alpha = math.clamp((now - start) / GETUP_BLEND_DURATION, 0, 1)

        for _, motor in ipairs(motors) do
            local startTransform = transforms[motor]
            if not startTransform then continue end
            motor.Transform = startTransform:Lerp(motor.Transform, alpha)
        end
    end
end

Manager.Ragdoll = function(player: Player, char: Model, timeToWait, pushForce): ()
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if _checker.HasBlock(player, "RAGDOLLED") then return end
    if not Manager.BuiltRagdolls[char] then return end

    local data = Manager.GetWalkStateData(player)
    if not data then return end

    local at = time() + (timeToWait or 0)
    data.RagdollAt = data.RagdollAt and math.min(data.RagdollAt, at) or at

    valueBinder.tellSomethingPredicted("Ragdolled", player, timeToWait or 0, true)
end

Manager.Unragdoll = function(player: Player, timeToWait): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if not Manager.BuiltRagdolls[char] then return end

    local data = Manager.GetWalkStateData(player)
    if not data then return end

    local at = time() + (timeToWait or 0)
    data.UnragdollAt = data.UnragdollAt and math.min(data.UnragdollAt, at) or at

    valueBinder.tellSomethingPredicted("Ragdolled", player, timeToWait or 0, false)
end

local dueScratch: { string } = {}

local function stepScheduledSpeeds(data: WalkStateData, now: number)
    local scheduled = data.ScheduledSpeeds
    if not scheduled or next(scheduled) == nil then return end

    local k = 0
    for key, entry in scheduled do
        if now >= entry.at then
            k += 1
            dueScratch[k] = key
        end
    end
    if k == 0 then return end

    if k > 1 then
        table.sort(dueScratch, function(a, b)
            local ea, eb = scheduled[a], scheduled[b]
            if ea.at ~= eb.at then return ea.at < eb.at end
            return a < b
        end)
    end

    for i = 1, k do
        local key = dueScratch[i]
        dueScratch[i] = nil

        local entry = scheduled[key]
        if not entry then continue end
        scheduled[key] = nil

        if entry.kind == "Apply" then
            if entry.duration then
                Manager.AddTimedSpeed(data.Player, entry.identifier, entry.amount, entry.duration)
            else
                Manager.ChangeAdditionalSpeed(data.Player, entry.identifier, entry.amount)
            end
        else
            data.TimedSpeeds[entry.identifier] = nil
            Manager.RemoveAdditionalSpeed(data.Player, entry.identifier)
        end
    end
end

Manager.UpdateRunningState = function(player: Player): ()
    local data = Manager.GetWalkStateData(player)
    if not data then return end

    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if not Manager.IsRunning(player) then
        if data.RunningDebounce > 0 or _mobState.Stamina(player) < 300 then return end

        local speed = Manager.SpeedValues[Manager.SpeedState.Running]
        local transitionSpeed = 1.5

        if _mobState.Stamina(player) <= Manager.LOW_EXHAUSTION_THRESHOLD then transitionSpeed = 2.2 end
        if Manager.IsCrouching(player) then transitionSpeed *= 2 end

        data.runStart = time()
        data.runDuration = transitionSpeed
        data.targetRunSpeed = speed

        _checker.AddBlock(player, "Running", 3, "Movement")
        valueBinder.tellSomethingPredicted("IsRunning", player, 0, true)

        data.lastMoveDir = hum and hum.MoveDirection or nil

        data.CurrentState = Manager.SpeedState.Running
        data.IsRunning = true
    else
        data.runStart = time()
        data.runDuration = 0.7
        data.targetRunSpeed = hum and hum.WalkSpeed or data.RawWalkSpeed

        if data.lastMoveDir.Magnitude <= 0.1 then
            local duration = hum.WalkSpeed / 50
            Manager.StartFreeMovement(player, {
				Tag = "Overrun",
				Mode = "Velocity",
				Velocity = char.HumanoidRootPart.CFrame.LookVector * hum.WalkSpeed * duration,
				Friction = hum.WalkSpeed * 0.3 / duration,
				Duration = duration,
				Turn = "Auto",
				StopRunning = false,
				BlockPriority = 0,
			})
        end

        _checker.RemoveBlock(player, "Running")
        valueBinder.tellSomethingPredicted("IsRunning", player, 0, false)

        data.CurrentState = Manager.SpeedState.Walking
        data.IsRunning = false
    end
end

Manager.UpdateBodyState = function(player: Player, newState: string): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    if data.BodyState == newState then return end

    local oldState = data.BodyState
    data.BodyState = newState

    _audio.playOnce(rs.Sounds.Movement, "Movement", char.Torso)

    if oldState == "Standing" then
        valueBinder.tellSomethingPredicted("IsStanding", player, 0, false)
    elseif oldState == "Crouched" then
        _checker.AddBlock(player, "RecentlyCrouched", 3)
        _checker.ScheduleBlockRemoval(player, "RecentlyCrouched", 0.4)

        _checker.RemoveBlock(player, "Crouching")
        Manager.RemoveAdditionalSpeed(player, "Crouching")

        valueBinder.tellSomethingPredicted("IsCrouched", player, 0, false)
    else
        _checker.AddBlock(player, "RecentlyProned", 3)
        _checker.ScheduleBlockRemoval(player, "RecentlyProned", 0.8)

        _checker.RemoveBlock(player, "Prone")
        Manager.RemoveAdditionalSpeed(player, "Prone")

        valueBinder.tellSomethingPredicted("IsProne", player, 0, false)
    end

    if Manager.IsRunning(player) then
        Manager.AddTimedSpeed(player, "BodyStateChange", -4, 0.4)
    else
        Manager.AddTimedSpeed(player, "BodyStateChange", -14, 0.85)
    end

    if data.BodyState == "Standing" then
        valueBinder.tellSomethingPredicted("IsStanding", player, 0, true)
    elseif data.BodyState == "Crouched" then
        if oldState == "Prone" then
            _checker.AddBlock(player, "RecentlyProned", 3)
            _checker.ScheduleBlockRemoval(player, "RecentlyProned", 1.2)
        else
            _checker.AddBlock(player, "RecentlyCrouched", 3)
            _checker.ScheduleBlockRemoval(player, "RecentlyCrouched", 0.4)
        end

        _checker.AddBlock(player, "Crouching", 2, "Movement")
        Manager.ChangeAdditionalSpeed(player, "Crouching", -7.5)

        valueBinder.tellSomethingPredicted("IsCrouched", player, 0, true)
    else
        if oldState == "Crouched" then
            _checker.AddBlock(player, "RecentlyProned", 3)
            _checker.ScheduleBlockRemoval(player, "RecentlyProned", 1)
        end

        _checker.AddBlock(player, "Prone", 3, "Movement")
        Manager.ChangeAdditionalSpeed(player, "Prone", -10)

        valueBinder.tellSomethingPredicted("IsProne", player, 0, true)
    end
end

function Manager.Initialize()
    local function resetOnRespawn(player: Player)
        player.CharacterAdded:Connect(function()
            Manager.SpeedDebuffs[player] = nil

            local playerData = player:FindFirstChild("PlayerData")
            local data = playerData and require(playerData).WalkStateData
            if data then
                table.clear(data.TimedSpeeds)
                table.clear(data.ScheduledSpeeds)

                data.SpeedHumanoid = nil
                data.TargetWalkSpeed = nil
                data.RawWalkSpeed = Manager.SpeedValues[Manager.SpeedState.Walking]

                data.ExhaustionStage = 0

                data.SpeedBase = nil
                data.SpeedFactor = 1

                data.RagdollAt = nil
                data.UnragdollAt = nil
                data.GetupStart = nil
                data.GetupTransforms = nil

                data.FreeMove = nil
                data.FreeDriveDir = nil
                data.FreeDriveSpeed = nil

                table.clear(data.TweenTargets)
                table.clear(data.TweenRates)
                data.MoveModLastDir = Vector2.zero
                data.MoveModLastVec = Vector3.zero
            end
        end)
    end

    for _, player in ipairs(pls:GetPlayers()) do resetOnRespawn(player) end
    pls.PlayerAdded:Connect(resetOnRespawn)

    pls.PlayerRemoving:Connect(function(player)
        local states = Manager.CurrentStoredStates
        for i = #states, 1, -1 do
            if states[i].Player == player then
                simState.untrack(states[i].SimHandle)
                table.remove(states, i)
            end
        end

        Manager.SpeedDebuffs[player] = nil
    end)
    rns:BindToSimulation(stepGetupBlends, Enum.StepFrequency.Hz60, 2500)

    rns:BindToSimulation(function(dt: number)
        local now = time()

        for _, v in ipairs(Manager.CurrentStoredStates) do
            if v.RagdollAt and now >= v.RagdollAt then
                v.RagdollAt = nil
                applyRagdoll(v.Player)
            end

            if v.UnragdollAt and now >= v.UnragdollAt then
                v.UnragdollAt = nil
                v.RagdollAt = nil
                applyUnragdoll(v.Player)
            end

            if v.GetupStart and now - v.GetupStart >= GETUP_BLEND_DURATION then
                v.GetupStart = nil
                v.GetupTransforms = nil
            end

            if v.RunningDebounce > 0 then v.RunningDebounce -= dt end
            if v.AdrenalineRush > 0 then
                _mobState.GetInjuriesMovementDebuff(v.Player)

                v.AdrenalineRush -= dt
                if v.AdrenalineRush <= 0 then
                    v.AdrenalineRush = 0
                    _mobState.GetInjuriesMovementDebuff(v.Player)

                    if rns:IsServer() then
                        rs.RemoteEvents.Injuries.AdrenalineRush:FireClient(v.Player, false)
                    end
                end
            end

            stepScheduledSpeeds(v, now)

            if v.TimedSpeeds then
                for identifier, remaining in pairs(v.TimedSpeeds) do
                    remaining -= dt
                    if remaining <= 0 then
                        v.TimedSpeeds[identifier] = nil
                        Manager.RemoveAdditionalSpeed(v.Player, identifier)
                    else
                        v.TimedSpeeds[identifier] = remaining
                    end
                end
            end

            local freeMoving = stepFreeMovement(v, dt, now)
            if not freeMoving then stepWalkSpeed(v, dt) end

            local stamina = _mobState.Stamina(v.Player)

            local exhaustion = Manager.ExhaustionStage.None
            if stamina <= Manager.LOW_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Low end
            if stamina <= Manager.LATE_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Late end

            if v.ExhaustionStage ~= exhaustion then
                valueBinder.tellSomethingPredicted("ExhaustionStage", v.Player, 0, exhaustion)
                v.ExhaustionStage = exhaustion
            end

            if v.IsRunning then
                local char = v.Player.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")

                if hum and root then
                    local moveDir = hum.MoveDirection
                    if moveDir ~= v.lastMoveDir then
                        v.lastMoveDir = moveDir

                        local dotProduct = moveDir:Dot(root.CFrame.LookVector)
                        if dotProduct < 0.64 then
                            if dotProduct > 0.1 and hum.WalkSpeed > 21 then
                                require(v.Player.PlayerData).Stamina =
                                    math.clamp(stamina - 150, 0, require(v.Player.PlayerData).MaxStamina)

                                local side = moveDir:Dot(root.CFrame.RightVector) > 0 and "Right" or "Left"
                                _anim.new("Highstop".. side, hum.Animator, { priority = Enum.AnimationPriority.Action }):play(0.08)

                                Manager.AddTimedSpeed(v.Player, "OverrunSlide", -14, 0.7)
                                Manager.StartFreeMovement(v.Player, {
                                    Tag = "OverrunSlide",
                                    Mode = "Velocity",
                                    Velocity = moveDir * hum.WalkSpeed * 0.07,
                                    Friction = hum.WalkSpeed * 7,
                                    Duration = 0.2,
                                    Turn = "Auto",
                                    StopRunning = false,
                                    BlockPriority = 0,
                                })

                                _audio.playOnce(rs.Sounds.Movement.SpecialMovement, "OverrunSlide", char[side.. " Leg"], 0.6)
                                Manager.AddDebounce(v.Player.Character, 1.3)
                            end
                            Manager.UpdateRunningState(v.Player)
                            Manager.AddDebounce(v.Player.Character, 0.7)
                        end
                    end
                end
            end

            if v.IsRunning then
                require(v.Player.PlayerData).Stamina = math.clamp(stamina - Manager.GetStaminaCost(v.Player), 0, require(v.Player.PlayerData).MaxStamina)

                if exhaustion == Manager.ExhaustionStage.Late then
                    v.HardDamage = math.clamp(v.HardDamage + (Manager.LATE_EXHAUSTION_THRESHOLD - stamina) / 175, 0, 2)
                end

                if v.RawWalkSpeed < v.targetRunSpeed then
                    local alpha = runAlpha(v)

                    local lerpedSpeed = Manager.SpeedValues[Manager.SpeedState.Walking]
                        + (v.targetRunSpeed - Manager.SpeedValues[Manager.SpeedState.Walking]) * alpha
                    Manager.ChangeWalkSpeed(v.Player, lerpedSpeed)
                end

                if stamina <= 0 then Manager.UpdateRunningState(v.Player) end
            else
                if v.RunningDebounce > 0 then continue end
                require(v.Player.PlayerData).Stamina = math.clamp(stamina + Manager.GetStaminaRegen(v.Player), 0, require(v.Player.PlayerData).MaxStamina)

                if Manager.SpeedValues[Manager.SpeedState.Walking] < v.RawWalkSpeed then
                    local alpha = runAlpha(v)

                    local lerpedSpeed = v.targetRunSpeed + (Manager.SpeedValues[Manager.SpeedState.Walking] - v.targetRunSpeed) * alpha
                    Manager.ChangeWalkSpeed(v.Player, lerpedSpeed)
                end

                if stamina >= Manager.LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage - 0.005, 0, 2) end
            end
        end
    end, Enum.StepFrequency.Hz60, 2100)
end

return Manager