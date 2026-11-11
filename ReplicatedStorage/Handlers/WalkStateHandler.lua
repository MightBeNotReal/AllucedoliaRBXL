--!native
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local _mobState = require(script.Parent.MobStateHandler)

local _checker = require(rs.ActionChecker)
local _audio = require(rs.AudioHandler)

local valueBinder = require(rs.ValueBinder)

export type WalkStateData = {
    Player: Player,

    RawWalkSpeed: number,
    TargetWalkSpeed: number?,

    BodyState: string,
    IsRunning: boolean,

    ExhaustionStage: number,

    AdrenalineRush: number,
    HardDamage: number,

    RunningDebounce: number,

    AdRushRNSConnection: RBXScriptConnection,
    RunningConnection: RBXScriptConnection,
    RunDebConnection: RBXScriptConnection,

    WalkSpeedTween: Tween,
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
    if data.RunDebConnection then data.RunDebConnection:Disconnect() end
    data.RunDebConnection = rns.Heartbeat:Connect(function(deltaTime)
        if data.RunningDebounce > 0 then data.RunningDebounce -= deltaTime end
    end)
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

        ExhaustionStage = valueBinder.new("ExhaustionStage", {player}),

        AdrenalineRush = 0,
        HardDamage = 0,

        RunningDebounce = 0,

        AdRushRNSConnection = nil,
        RunningConnection = nil,
        RunDebConnection = nil,

        runStart = 0,
        runDuration = 1,
        targetRunSpeed = rawWalkSpeed or 16,

        TimedSpeeds = {},

        WalkSpeedTween = nil,
        TweenData = {},
    }, Manager)

    require(player.PlayerData).WalkStateData = self

    for i = #Manager.CurrentStoredStates, 1, -1 do
        if Manager.CurrentStoredStates[i].Player == player then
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
        if hum.WalkSpeed ~= 0 then hum.WalkSpeed = 0 end
        return
    end

    local current = hum.WalkSpeed
    if current == target then return end

    local maxDelta = (target > current and Manager.WALKSPEED_ACCEL or Manager.WALKSPEED_DECEL) * dt
    hum.WalkSpeed = current + math.clamp(target - current, -maxDelta, maxDelta)
end

local function runAlpha(data: WalkStateData): number
    return math.clamp((time() - data.runStart) / data.runDuration, 0, 1)
end

Manager.UpdateAdrenalineRush = function(player: Player, n: number): ()
    local data = Manager.GetWalkStateData(player)

    if data.CurrentState == Manager.SpeedState.Downed then return end

    data.AdrenalineRush += math.clamp(n, 4, 32)
    rs.RemoteEvents.Injuries.AdrenalineRush:FireClient(player, true)

    if data.AdRushRNSConnection then data.AdRushRNSConnection:Disconnect() end
    data.AdRushRNSConnection = rns.Heartbeat:Connect(function(deltaTime)
        _mobState.GetInjuriesMovementDebuff(player)

        data.AdrenalineRush -= deltaTime
        if data.AdrenalineRush <= 0 then rs.RemoteEvents.Injuries.AdrenalineRush:FireClient(player, false) end
    end)
end

Manager.BuiltRagdolls = {}
Manager.RagdollSoundConnects = {}

local activeGetupBlends = {}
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

Manager.Ragdoll = function(player: Player, char: Model, timeToWait, pushForce): ()
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if _checker.HasBlock(player, "RAGDOLLED") then return end

    local motors = Manager.BuiltRagdolls[char]
    if not motors then return end

    task.delay(timeToWait or 0, function()
        for _, bodyPart in ipairs(char:GetChildren()) do
            if not bodyPart:IsA("Part") then continue end
            if bodyPart.Name == "HumanoidRootPart" then continue end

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

                    _audio.playOnce(rs.Sounds.Movement, "BodyFall", soundPos, 0.67)
                    _audio.playOnce(rs.Sounds.Movement, "FallDown", soundPos, 0.34)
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

                    _audio.playOnce(rs.Sounds.Movement, "LimbImpact", soundPos, 0.14)
                end)
            end

            local weld = Instance.new("WeldConstraint", ragdollPart)
            weld.Part0 = bodyPart
            weld.Part1 = ragdollPart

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
    end)

    valueBinder.tellSomethingPredicted("Ragdolled", player, timeToWait or 0, true)
end

Manager.Unragdoll = function(player: Player, timeToWait): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local motors = Manager.BuiltRagdolls[char]
    if not motors then return end

    task.delay(timeToWait or 0, function()
        for _, bodyPart in ipairs(char:GetDescendants()) do
            if not bodyPart:IsA("Part") then continue end
            if bodyPart.Name == "HumanoidRootPart" then continue end

            if bodyPart.CollisionGroup == "RagdolledCharacter" then
                bodyPart.CollisionGroup = "Default"
                bodyPart.RagdollPart:Destroy()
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

        if activeGetupBlends[char] then
            activeGetupBlends[char]:Disconnect()
            activeGetupBlends[char] = nil
        end

        local elapsed = 0
        activeGetupBlends[char] = rns:BindToSimulation(function(dt)
            elapsed += dt
            local alpha = math.clamp(elapsed / GETUP_BLEND_DURATION, 0, 1)

            for _, motor in ipairs(motors) do
                local startTransform = startTransforms[motor]
                if not startTransform then continue end
                local liveTarget = motor.Transform
                motor.Transform = startTransform:Lerp(liveTarget, alpha)
            end

            if alpha >= 1 and activeGetupBlends[char] then
                activeGetupBlends[char]:Disconnect()
                activeGetupBlends[char] = nil
            end
        end, Enum.StepFrequency.Hz60, 1500)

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
    end)

    valueBinder.tellSomethingPredicted("Ragdolled", player, timeToWait or 0, false)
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

        if data.RunningConnection then data.RunningConnection:Disconnect() end
        if hum then
            data.RunningConnection = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
                if _mobState.Stamina(player) <= Manager.LOW_EXHAUSTION_THRESHOLD then
                    if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.7 then Manager.UpdateRunningState(player) end
                else
                    if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.6 then Manager.UpdateRunningState(player) end
                end
            end)
        end

        data.CurrentState = Manager.SpeedState.Running
        data.IsRunning = true
    else
        if data.RunningConnection then data.RunningConnection:Disconnect() end

        data.runStart = time()
        data.runDuration = 0.7
        data.targetRunSpeed = hum and hum.WalkSpeed or data.RawWalkSpeed

        _checker.RemoveBlock(player, "Running")
        valueBinder.tellSomethingPredicted("IsRunning", player, 0, false)

        if hum and hum.WalkSpeed > 20 then
            task.defer(function()
                local final = os.clock() + hum.WalkSpeed / 60
                while os.clock() < final do
                    hum:Move(char.HumanoidRootPart.CFrame.LookVector)
                    task.wait()
                end
            end)
        end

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

    local oldState = data.BodyState
    data.BodyState = newState

    _audio.playOnce(rs.Sounds.Movement, "Movement", char.Torso)

    if oldState == "Standing" then
        valueBinder.tellSomethingPredicted("IsStanding", player, 0, false)
    elseif oldState == "Crouched" then
        _checker.AddBlock(player, "RecentlyCrouched", 3)
        task.delay(0.4, function()
            _checker.RemoveBlock(player, "RecentlyCrouched")
        end)

        _checker.RemoveBlock(player, "Crouching")
        Manager.RemoveAdditionalSpeed(player, "Crouching")

        valueBinder.tellSomethingPredicted("IsCrouched", player, 0, false)
    else
        _checker.AddBlock(player, "RecentlyProned", 3)
        task.delay(0.8, function() _checker.RemoveBlock(player, "RecentlyProned") end)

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
            task.delay(1.2, function() _checker.RemoveBlock(player, "RecentlyProned") end)
        else
            _checker.AddBlock(player, "RecentlyCrouched", 3)
            task.delay(0.4, function() _checker.RemoveBlock(player, "RecentlyCrouched") end)
        end

        _checker.AddBlock(player, "Crouching", 2, "Movement")
        Manager.ChangeAdditionalSpeed(player, "Crouching", -7.5)

        valueBinder.tellSomethingPredicted("IsCrouched", player, 0, true)
    else
        if oldState == "Crouched" then
            _checker.AddBlock(player, "RecentlyProned", 3)
            task.delay(1, function() _checker.RemoveBlock(player, "RecentlyProned") end)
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
                data.SpeedHumanoid = nil
                data.TargetWalkSpeed = nil
                data.RawWalkSpeed = Manager.SpeedValues[Manager.SpeedState.Walking]
            end
        end)
    end

    for _, player in ipairs(pls:GetPlayers()) do resetOnRespawn(player) end
    pls.PlayerAdded:Connect(resetOnRespawn)

    pls.PlayerRemoving:Connect(function(player)
        local states = Manager.CurrentStoredStates
        for i = #states, 1, -1 do
            if states[i].Player == player then table.remove(states, i) end
        end

        Manager.SpeedDebuffs[player] = nil
    end)

    rns:BindToSimulation(function(dt: number)
        for _, v in ipairs(Manager.CurrentStoredStates) do
            if v.TimedSpeeds then
                for identifier, remaining in v.TimedSpeeds do
                    remaining -= dt
                    if remaining <= 0 then
                        v.TimedSpeeds[identifier] = nil
                        Manager.RemoveAdditionalSpeed(v.Player, identifier)
                    else
                        v.TimedSpeeds[identifier] = remaining
                    end
                end
            end

            stepWalkSpeed(v, dt)

            local stamina = _mobState.Stamina(v.Player)

            local exhaustion = Manager.ExhaustionStage.None
            if stamina <= Manager.LOW_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Low end
            if stamina <= Manager.LATE_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Late end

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

                if exhaustion ~= Manager.ExhaustionStage.None then Manager.ChangeWalkSpeed(v.Player, v.RawWalkSpeed) end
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
    end, Enum.StepFrequency.Hz60)
end

return Manager