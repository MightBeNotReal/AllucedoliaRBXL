local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local _mobState = require(script.Parent:WaitForChild("MobStateHandler"))

export type WalkStateData = {
    Player: Player,

    RawWalkSpeed: number,
    IsCrouched: boolean,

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

Manager.SpeedValues = {
    [0] = 0,
    [1] = 9,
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

local LOW_EXHAUSTION_THRESHOLD = 1400
local LATE_EXHAUSTION_THRESHOLD = 600

local BASE_STAMINA_COST = 3
local BASE_STAMINA_REGEN = 2

Manager.GetWalkState = function(player: Player): number
    if player == nil then return end

    if player.Character == nil then return Manager.SpeedState.Downed end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum == nil then return Manager.SpeedState.Downed end

    if _mobState.GetMobState(player) ~= _mobState.MobState.Alive then return Manager.SpeedState.Downed end

    for i, v in pairs(Manager.SpeedValues) do
        if v >= hum.WalkSpeed then return i end
    end
    return Manager.SpeedState.Downed
end

Manager.GetWalkStateData = function(player: Player): WalkStateData
    local playerData = require(player.PlayerData)

    local data = playerData.WalkStateData
    if not data then
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    return data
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
    if data.AdrenalineRush > 0 then modifierCost -= 3 end

    return BASE_STAMINA_COST - modifierCost
end

Manager.AddDebounce = function(player: Player, debounce: number): ()
    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    data.RunningDebounce += debounce
    if data.RunDebConnection then data.RunDebConnection:Disconnect() end
    data.RunDebConnection = RunService.Heartbeat:Connect(function(deltaTime)
        if data.RunningDebounce > 0 then data.RunningDebounce -= deltaTime end
    end)
end

Manager.GetStaminaRegen = function(player: Player): number
    return math.clamp(BASE_STAMINA_REGEN - Manager.GetWalkStateData(player).HardDamage, 1, 3)
end

Manager.SpeedDebuffs = {}
Manager.ChangeAdditionalSpeed = function(player: Player, identifier: string, amount: number)
    if not Manager.SpeedDebuffs[player] then Manager.SpeedDebuffs[player] = {} end
    Manager.SpeedDebuffs[player][identifier] = amount

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
end

Manager.RemoveAdditionalSpeed = function(player: Player, identifier: string)
    if not Manager.SpeedDebuffs[player] then return end
    Manager.SpeedDebuffs[player][identifier] = nil 

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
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

        AdrenalineRush = 0,
        HardDamage = 0,

        RunningDebounce = 0,

        AdRushRNSConnection = nil,
        RunningConnection = nil,
        RunDebConnection = nil,

        WalkSpeedTween = nil,
        TweenData = {},
    }, Manager)
    Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = self

    return self
end

Manager.ChangeWalkSpeed = function(player: Player, walkSpeed: number, independent: false): ()
    if not player.Character then return end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    data.RawWalkSpeed = walkSpeed

    if independent then hum.WalkSpeed = math.clamp(data.RawWalkSpeed, 0, 32)
    else hum.WalkSpeed = math.clamp(data.RawWalkSpeed, 0, 32) - Manager.GetSpeedLoss(player) end
    
    if not independent then data.CurrentState = Manager.GetWalkState(player) end
end

Manager.UpdateAdrenalineRush = function(player: Player, n: number): ()
    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end

    if data.CurrentState == Manager.SpeedState.Downed then return end

    data.AdrenalineRush += math.clamp(n, 4, 32)

    -- TODO: make an adrenaline rush promise
    ReplicatedStorage.RemoteEvents.Injuries.AdrenalineRush:FireClient(player, true)

    if data.AdRushRNSConnection then data.AdRushRNSConnection:Disconnect() end
    data.AdRushRNSConnection = RunService.Heartbeat:Connect(function(deltaTime)
        _mobState.GetInjuriesMovementDebuff(player)

        data.AdrenalineRush -= deltaTime
        if data.AdrenalineRush <= 0 then ReplicatedStorage.RemoteEvents.Injuries.AdrenalineRush:FireClient(player, false) end
    end)
end

Manager.IsPlayerRunning = function(player: Player): boolean
    local char = player.Character
    if not char then return false end

    local hum = char.Humanoid
    if not hum then return false end

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        table.insert(Manager.CurrentStoredStates, data)
    end

    local compares = {Manager.SpeedState.Running, Manager.SpeedState.RunningLow}
    if compares[data.CurrentState] then return true end

    return false
end

Manager.UpdateRunningState = function(player: Player): ()
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.CurrentStoredStates[#Manager.CurrentStoredStates+1] = data
    end
    
    if data.WalkSpeedTween ~= nil then data.WalkSpeedTween:Cancel() end
    
    if data.CurrentState == Manager.SpeedState.Walking then
        if data.RunningDebounce > 0 then return end

        if _mobState.GetMobState(player) ~= _mobState.MobState.Alive then return end

        local speed = Manager.SpeedValues[Manager.SpeedState.Running]
        local transitionSpeed = 1.5
        if _mobState.Stamina(player) <= LOW_EXHAUSTION_THRESHOLD then 
            speed = Manager.SpeedValues[Manager.SpeedState.RunningLow]
            transitionSpeed = 2.2
        end

        local tweenInstance = Instance.new("NumberValue")
        tweenInstance.Value = data.RawWalkSpeed

        local tween = TweenService:Create(tweenInstance, TweenInfo.new(transitionSpeed, Enum.EasingStyle.Linear), { 
            Value = speed + Manager.GetSpeedLoss(player) })
        
        local connect;
        connect = tweenInstance:GetPropertyChangedSignal("Value"):Connect(function() 
            data.RawWalkSpeed = tweenInstance.Value
            Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
        end)

        if data.TweenData then
            if data.TweenData[1] then data.TweenData[1]:Destroy() end
            if data.TweenData[2] then data.TweenData[2]:Disconnect() end
        end
        
        data.TweenData = { tweenInstance, connect }
        data.WalkSpeedTween = tween

        tween:Play()

        if data.RunningConnection then data.RunningConnection:Disconnect() end
        data.RunningConnection = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
            if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.6 then Manager.UpdateRunningState(player) end
        end)
    else
        if data.RunningConnection then data.RunningConnection:Disconnect() end

        local tweenInstance = Instance.new("NumberValue")
        tweenInstance.Value = data.RawWalkSpeed

        local tween = TweenService:Create(tweenInstance, TweenInfo.new(0.7, Enum.EasingStyle.Linear), { 
            Value = Manager.SpeedValues[Manager.SpeedState.Walking] + Manager.GetSpeedLoss(player) })
        
        local connect;
        connect = tweenInstance:GetPropertyChangedSignal("Value"):Connect(function() 
            data.RawWalkSpeed = tweenInstance.Value
            Manager.ChangeWalkSpeed(player, data.RawWalkSpeed, false)
        end)

        if data.TweenData then
            if data.TweenData[1] then data.TweenData[1]:Destroy() end
            if data.TweenData[2] then data.TweenData[2]:Disconnect() end
        end
        
        data.TweenData = { tweenInstance, connect }
        data.WalkSpeedTween = tween

        tween:Play()

        data.CurrentState = Manager.SpeedState.Walking
    end
end

Players.PlayerRemoving:Connect(function(player)
    for i, v in Manager.CurrentStoredStates do
        if v.Player == player then Manager.CurrentStoredStates[i] = nil end
    end
end)

RunService.Heartbeat:Connect(function()
    for _, v in Manager.CurrentStoredStates do
        local stamina = _mobState.Stamina(v.Player)
        local compares = { Manager.SpeedState.Running, Manager.SpeedState.RunningLow }
        if table.find(compares, v.CurrentState) then
            require(v.Player.PlayerData).Stamina = math.clamp(stamina - Manager.GetStaminaCost(v.Player), 0, 2500)
            if stamina <= LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage + (LATE_EXHAUSTION_THRESHOLD - stamina) / 175, 0, 2) end
            
            if stamina <= LOW_EXHAUSTION_THRESHOLD then
                v.Player.Character.Humanoid.WalkSpeed = Manager.SpeedValues[Manager.SpeedState.RunningLow] - Manager.GetSpeedLoss(v.Player)
                v.CurrentState = Manager.SpeedState.RunningLow
            end

            if stamina <= 0 then Manager.UpdateRunningState(v.Player) end
        else
            if v.RunningDebounce > 0 then return end
            require(v.Player.PlayerData).Stamina = math.clamp(stamina + Manager.GetStaminaRegen(v.Player), 0, 2500)

            if stamina >= LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage - 0.005, 0, 2) end
        end
    end
end)

return Manager