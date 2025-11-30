local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _mobState = require(script.Parent:WaitForChild("MobStateHandler"))

local _checker = require(rs.ActionChecker)
local _audio = require(sss.AudioEngine)

local valueBinder = require(rs.ValueBinder)

export type WalkStateData = {
    Player: Player,

    RawWalkSpeed: number,

    IsCrouched: boolean,
    IsRunning: boolean,

    ExhaustionStage: number,

    CurrentState: number,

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
    Running = 2,
    RunningLow = 3
}

Manager.ExhaustionStage = {
    None = 0,
    Low = 1,
    Late = 2
}

Manager.SpeedValues = {
    [0] = 0,
    [1] = 16,
    [2] = 28,
    [3] = 22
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

Manager.BASE_STAMINA_COST = 2
Manager.BASE_STAMINA_REGEN = 1.2

Manager.GetWalkState = function(player: Player): number
    if player == nil then return end

    if player.Character == nil then return Manager.SpeedState.Downed end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum == nil then return Manager.SpeedState.Downed end

    local isCrouched = Manager.GetWalkStateData(player).IsCrouched.value

    for i, v in pairs(Manager.SpeedValues) do
        local comparer = v
        if isCrouched then comparer -= 6 end

        if comparer >= hum.WalkSpeed then return i end
    end
    return Manager.SpeedState.Downed
end

Manager.GetWalkStateData = function(player: Player): WalkStateData
    local playerData = require(player.PlayerData)

    local data = playerData.WalkStateData
    if not data then data = Manager.newStateData(player) end

    return data
end

Manager.IsRunning = function(player: Player): boolean
    local data = Manager.GetWalkStateData(player)
    return data.IsRunning.value
end

Manager.IsCrouching = function(player: Player): boolean
    local data = Manager.GetWalkStateData(player)
    return data.IsCrouched.value
end

Manager.GetExhaustionStage = function(player: Player): boolean
    local data = Manager.GetWalkStateData(player)
    return data.ExhaustionStage.value
end

Manager.GetClosestThreshold = function(table, value): number
    for i, v in pairs(table) do
        if i >= value then return v end
    end
    return 0
end

Manager.GetStaminaCost = function(player: Player): number
    local data = Manager.GetWalkStateData(player)

    local modifierCost = Manager.GetClosestThreshold(Manager.WeightStaminaConsumption, _mobState.Weight(player))
    if data.AdrenalineRush > 0 then modifierCost -= 1 end

    return Manager.BASE_STAMINA_COST - modifierCost
end

Manager.AddDebounce = function(player: Player, debounce: number): ()
    local data = Manager.GetWalkStateData(player)

    data.RunningDebounce += debounce
    if data.RunDebConnection then data.RunDebConnection:Disconnect() end
    data.RunDebConnection = rns.Heartbeat:Connect(function(deltaTime)
        if data.RunningDebounce > 0 then data.RunningDebounce -= deltaTime end
    end)
end

Manager.GetStaminaRegen = function(player: Player): number
    return math.clamp(Manager.BASE_STAMINA_REGEN - Manager.GetWalkStateData(player).HardDamage, 0.4, 1.2)
end

Manager.SpeedDebuffs = {}
Manager.ChangeAdditionalSpeed = function(player: Player, identifier: string, amount: number)
    if not Manager.SpeedDebuffs[player] then Manager.SpeedDebuffs[player] = {} end
    Manager.SpeedDebuffs[player][identifier] = amount

    local data = Manager.GetWalkStateData(player)

    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, true)
end

Manager.RemoveAdditionalSpeed = function(player: Player, identifier: string)
    if not Manager.SpeedDebuffs[player] then return end
    Manager.SpeedDebuffs[player][identifier] = nil 

    local data = Manager.GetWalkStateData(player)

    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, true)
end

Manager.GetSpeedLoss = function(player: Player): number
    local modifier = 1
    if Manager.GetWalkStateData(player).AdrenalineRush > 0 then modifier = 2 end

    local change = Manager.GetClosestThreshold(Manager.WeightStaminaConsumption, _mobState.Weight(player)) / modifier
    if Manager.SpeedDebuffs[player] then
        for _, v in pairs(Manager.SpeedDebuffs[player]) do change += v end
    end

    return -change
end

Manager.newStateData = function(player: Player): WalkStateData
    local self: WalkStateData = setmetatable({
        Player = player,

        CurrentState = Manager.GetWalkState(player),
        RawWalkSpeed = 16,

        IsCrouched = valueBinder.new("IsCrouched", {player}),
        IsRunning = valueBinder.new("IsRunning", {player}),

        ExhaustionStage = valueBinder.new("ExhaustionStage", {player}),

        AdrenalineRush = 0,
        HardDamage = 0,

        RunningDebounce = 0,

        AdRushRNSConnection = nil,
        RunningConnection = nil,
        RunDebConnection = nil,

        WalkSpeedTween = nil,
        TweenData = {},
    }, Manager)

    self.IsCrouched:ChangeValue(false)

    require(player.PlayerData).WalkStateData = self
    Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = self

    return self
end

Manager.ChangeWalkSpeed = function(player: Player, walkSpeed: number, independent: false): ()
    if not player.Character then return end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    data.RawWalkSpeed = walkSpeed

    hum.WalkSpeed = math.clamp(walkSpeed, 0, 32) - Manager.GetSpeedLoss(player)
    if not independent then data.CurrentState = Manager.GetWalkState(player) end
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

Manager.UpdateRunningState = function(player: Player): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    
    if data.WalkSpeedTween ~= nil then data.WalkSpeedTween:Cancel() end
    if data.TweenData then
        if data.TweenData[1] then data.TweenData[1]:Destroy() end
        if data.TweenData[2] then data.TweenData[2]:Disconnect() end
    end
    
    if data.CurrentState == Manager.SpeedState.Walking then
        if data.RunningDebounce > 0 or _mobState.Stamina(player) < 300 then return end

        local speed = Manager.SpeedValues[Manager.SpeedState.Running]
        local transitionSpeed = 1.5

        if _mobState.Stamina(player) <= Manager.LOW_EXHAUSTION_THRESHOLD then
            speed = Manager.SpeedValues[Manager.SpeedState.RunningLow]
            transitionSpeed = 2.2
        end

        if data.IsCrouched.value then transitionSpeed *= 2 end

        local tweenInstance = Instance.new("NumberValue")
        tweenInstance.Value = data.RawWalkSpeed

        local tween = ts:Create(tweenInstance, TweenInfo.new(transitionSpeed, Enum.EasingStyle.Linear), { Value = speed })
        
        local connect;
        connect = tweenInstance:GetPropertyChangedSignal("Value"):Connect(function()
            data.RawWalkSpeed = tweenInstance.Value
            Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
        end)
        
        data.TweenData = { tweenInstance, connect }
        data.WalkSpeedTween = tween

        tween:Play()

        _checker.AddBlock(player, "Running", 2)
        data.IsRunning:ChangeValue(true)

        if data.RunningConnection then data.RunningConnection:Disconnect() end
        data.RunningConnection = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
            if _mobState.Stamina(player) <= Manager.LOW_EXHAUSTION_THRESHOLD then
                if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.7 then Manager.UpdateRunningState(player) end
            else
                if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.6 then Manager.UpdateRunningState(player) end
            end
        end)

        data.CurrentState = Manager.SpeedState.Running
    else
        if data.RunningConnection then data.RunningConnection:Disconnect() end

        local tweenInstance = Instance.new("NumberValue")
        tweenInstance.Value = data.RawWalkSpeed

        local tween = ts:Create(tweenInstance, TweenInfo.new(0.7, Enum.EasingStyle.Linear), { 
            Value = Manager.SpeedValues[Manager.SpeedState.Walking] })
        
        local connect;
        connect = tweenInstance:GetPropertyChangedSignal("Value"):Connect(function() 
            data.RawWalkSpeed = tweenInstance.Value
            Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
        end)
        
        data.TweenData = { tweenInstance, connect }
        data.WalkSpeedTween = tween

        tween:Play()

        _checker.RemoveBlock(player, "Running")
        data.IsRunning:ChangeValue(false)

        data.CurrentState = Manager.SpeedState.Walking
    end
end

Manager.UpdateCrouchingState = function(player: Player): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)

    local IsCrouched = not data.IsCrouched.value
    data.IsCrouched:ChangeValue(IsCrouched)

    _audio.playOnce(rs.Sounds.Movement.JustSounds, "Movement", char.HumanoidRootPart)

    if IsCrouched then
        _checker.AddBlock(player, "Crouching", 2)

        _checker.AddBlock(player, "RecentlyCrouched", 2)
        task.delay(1, function() _checker.RemoveBlock(player, "RecentlyCrouched") end)

        Manager.ChangeAdditionalSpeed(player, "Crouching", -9)
    else
        _checker.RemoveBlock(player, "Crouching")
        Manager.RemoveAdditionalSpeed(player, "Crouching")
    end
end

pls.PlayerRemoving:Connect(function(player)
    for i, v in Manager.CurrentStoredStates do
        if v.Player == player then Manager.CurrentStoredStates[i] = nil end
    end
end)

rns.Heartbeat:Connect(function()
    for _, v in ipairs(Manager.CurrentStoredStates) do
        local stamina = _mobState.Stamina(v.Player)

        local exhaustion = Manager.ExhaustionStage.None
        if stamina <= Manager.LOW_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Low end
        if stamina <= Manager.LATE_EXHAUSTION_THRESHOLD then exhaustion = Manager.ExhaustionStage.Late end

        local compares = { Manager.SpeedState.Running, Manager.SpeedState.RunningLow }
        if table.find(compares, v.CurrentState) then
            require(v.Player.PlayerData).Stamina = math.clamp(stamina - Manager.GetStaminaCost(v.Player), 0, require(v.Player.PlayerData).MaxStamina)
            
            if exhaustion == Manager.ExhaustionStage.Low then
                v.Player.Character.Humanoid.WalkSpeed = Manager.SpeedValues[Manager.SpeedState.RunningLow] - Manager.GetSpeedLoss(v.Player)
                v.CurrentState = Manager.SpeedState.RunningLow
            end

            if exhaustion == Manager.ExhaustionStage.Late then 
                v.HardDamage = math.clamp(v.HardDamage + (Manager.LATE_EXHAUSTION_THRESHOLD - stamina) / 175, 0, 2)
            end

            if stamina <= 0 then Manager.UpdateRunningState(v.Player) end
        else
            if v.RunningDebounce > 0 then return end
            require(v.Player.PlayerData).Stamina = math.clamp(stamina + Manager.GetStaminaRegen(v.Player), 0, require(v.Player.PlayerData).MaxStamina)

            if stamina >= Manager.LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage - 0.005, 0, 2) end
        end

        v.ExhaustionStage:ChangeValue(exhaustion)
    end
end)

return Manager