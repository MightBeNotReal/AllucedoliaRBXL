local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local _ = require(ReplicatedStorage.TheGreatHandler)
local service = _.RegisterService("WalkStateManager")

local unpack = task.spawn(_.UnpackService())

local _mobState = unpack("MobStateHandler")

local HashSet = unpack("HashSet")

export type WalkStateData = {
    Player: Player,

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

Manager.currentStoredStates = HashSet.New()

Manager.SpeedState = {
    Downed = 0,
    Walking = 1,
    Running = 2,
    RunningLow = 3
}

Manager.SpeedValues = {
    [0] = 4,
    [1] = 16,
    [2] = 32,
    [3] = 27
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

local LOW_EXHAUSTION_THRESHOLD = 900
local LATE_EXHAUSTION_THRESHOLD = 500

local BASE_STAMINA_COST = 4
local BASE_STAMINA_REGEN = 3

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
    for _, v in ipairs(Manager.currentStoredStates) do
        if v.Player.Name == player.Name then return v end
    end
    return nil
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
        Manager.currentStoredStates:Add(data)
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

Manager.GetSpeedLose = function(player: Player): number
    local modifier = 1
    if Manager.GetWalkStateData(player).AdrenalineRush > 0 then modifier = 2 end

    return Manager.GetClosestThreshold(Manager.WeightStaminaConsumption, _mobState.Weight(player)) / modifier
end

Manager.newStateData = function(player: Player): WalkStateData
    local self: WalkStateData = setmetatable({
        Player = player,

        CurrentState = Manager.GetWalkState(player),

        AdrenalineRush = 0,
        HardDamage = 0,

        RunningDebounce = 0,

        AdRushRNSConnection = nil,
        RunningConnection = nil,
        RunDebConnection = nil,

        WalkSpeedTween = nil
    }, Manager)
    Manager.currentStoredStates:Add(self)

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
        Manager.currentStoredStates:Add(data)
    end

    if independent then hum.WalkSpeed = math.clamp(walkSpeed, 0, 32)
    else hum.WalkSpeed = math.clamp(walkSpeed, 0, 32) - (Manager.GetSpeedLose(player) + _mobState.GetInjuriesMovementDebuff(player)) end
    
    if not independent then data.CurrentState = Manager.GetWalkState(player) end
end

Manager.UpdateAdrenalineRush = function(player: Player, n: number): ()
    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.currentStoredStates:Add(data)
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
    if not player.Character then return false end
    local char = player.Character

    local hum = char.Humanoid
    if not hum then return false end

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        table.insert(Manager.currentStoredStates, data)
    end

    local compares = {Manager.SpeedState.Running, Manager.SpeedState.RunningLow}
    if compares[data.CurrentState] then return true end

    return false
end

Manager.UpdateRunningState = function(player: Player): ()
    if player.Character == nil then return end
    local char = player.Character

    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local data = Manager.GetWalkStateData(player)
    if not data then 
        data = Manager.newStateData(player)
        Manager.currentStoredStates:Add(data)
    end

    if data.RunningDebounce > 0 then return end
    if _mobState.GetMobState(player) ~= _mobState.MobState.Alive then return end

    if data.WalkSpeedTween ~= nil then data.WalkSpeedTween:Cancel() end
    
    if data.CurrentState == Manager.SpeedState.Downed then return
    elseif data.CurrentState == Manager.SpeedState.Walking then
        if _mobState.GetInjuriesMovementDebuff(player) > 7 then return end
        if (player.Character:FindFirstChild("RadioInhand") or player.Character:FindFirstChild("FlashlightInhand")) 
            and player.InHand:FindFirstChildOfClass("Model") then return end

        if player.Stamina.Value <= LOW_EXHAUSTION_THRESHOLD then 
            local tween = TweenService:Create(hum, TweenInfo.new(0.7, Enum.EasingStyle.Exponential), { 
                WalkSpeed = Manager.SpeedValues[Manager.SpeedState.RunningLow] - (_mobState.GetInjuriesMovementDebuff(player) + Manager.GetSpeedLose(player)) })

            data.WalkSpeedTween = tween
            tween:Play()

            data.CurrentState = Manager.SpeedState.RunningLow
        else 
            local tween = TweenService:Create(hum, TweenInfo.new(1.5, Enum.EasingStyle.Exponential), { 
                WalkSpeed = Manager.SpeedValues[Manager.SpeedState.Running] - (_mobState.GetInjuriesMovementDebuff(player) + Manager.GetSpeedLose(player)) })

            data.WalkSpeedTween = tween
            tween:Play()

            data.CurrentState = Manager.SpeedState.Running
        end

        if data.RunningConnection then data.RunningConnection:Disconnect() end
        data.RunningConnection = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
            if hum.MoveDirection:Dot(char.HumanoidRootPart.CFrame.LookVector) < 0.6 then Manager.UpdateRunningState(player) end
        end)
    else
        if data.RunningConnection then data.RunningConnection:Disconnect() end
        local tween = TweenService:Create(hum, TweenInfo.new(1.5, Enum.EasingStyle.Exponential), { 
            WalkSpeed = Manager.SpeedValues[Manager.SpeedState.Walking] - (_mobState.GetInjuriesMovementDebuff(player) + Manager.GetSpeedLose(player)) })

        data.WalkSpeedTween = tween
        tween:Play()

        data.CurrentState = Manager.SpeedState.Walking
    end
end

RunService.Heartbeat:Connect(function()
    for _, v in Manager.currentStoredStates do
        if v.CurrentState == Manager.SpeedState.Running or v.CurrentState == Manager.SpeedState.RunningLow then
            v.Player.Stamina.Value = math.clamp(v.Player.Stamina.Value - Manager.GetStaminaCost(v.Player), 0, 2500)
            if v.Player.Stamina.Value <= LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage + (LATE_EXHAUSTION_THRESHOLD - v.Player.Stamina.Value) / 175, 0, 2) end
            
            if v.Player.Stamina.Value <= LOW_EXHAUSTION_THRESHOLD then
                v.Player.Character.Humanoid.WalkSpeed = Manager.SpeedValues[Manager.SpeedState.RunningLow] - Manager.GetSpeedLose(v.Player)
                v.CurrentState = Manager.SpeedState.RunningLow
            end

            if v.Player.Stamina.Value <= 0 then Manager.UpdateRunningState(v.Player) end
        else
            if v.RunningDebounce > 0 then return end
            v.Player.Stamina.Value = math.clamp(v.Player.Stamina.Value + Manager.GetStaminaRegen(v.Player), 0, 2500)
            if v.Player.Stamina.Value >= LATE_EXHAUSTION_THRESHOLD then v.HardDamage = math.clamp(v.HardDamage - 0.005, 0, 2) end
        end
    end
end)

service:Init(Manager)
return Manager