local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local serverConfig = nil
if rns:IsServer() then serverConfig = require(sss.ServerConfig) end

local module = {}
module.__index = module

local replicationEvent = rs.RemoteEvents.ReplicationEvent
local replicationAsk = rs.RemoteEvents.ReplicationFunction
local bindableEvent = nil
local bindableAsk = nil

local listenerFolder = Instance.new("Folder")
listenerFolder.Name = "Listeners"

if rns:IsServer() then
    bindableEvent = sss.ServerBindables.SReplicationEvent
    bindableAsk = sss.ServerBindables.SReplicationFunction

    listenerFolder.Parent = sss.ServerBindables
else
    bindableEvent = rs.RemoteEvents.ClientReplicationEvent
    bindableAsk = rs.RemoteEvents.ClientReplicationFunction

    listenerFolder.Parent = rs.RemoteEvents
end

export type ValueReplicator = {
    playerFilter: {Player},
    identifier: string,

    subscribers: {},

    value: any,
}

module.ClientDelays = {}

task.spawn(function()
    if rns:IsServer() then
        if rns:IsStudio() then
            local pingCheck = Instance.new("RemoteFunction", rs)
            pingCheck.Name = "DebugRemote"

            pingCheck.OnServerInvoke = function(player, time)
                local travelTime = tick() - time
                module.ClientDelays[player] = math.clamp(travelTime * 2000, 0, serverConfig.MaxPredictionBuffer)
                return tick()
            end
        else
            rns.Heartbeat:Connect(function()
                for _, v: Player in ipairs(pls:GetPlayers()) do
                    module.ClientDelays[v] = math.clamp(v:GetNetworkPing() * 1000, 0, serverConfig.MaxPredictionBuffer)
                end
            end)
        end
    else
        if rns:IsStudio() then
            local pingCheck = rs:WaitForChild("DebugRemote")
            rns.Heartbeat:Connect(function()
                local arrivalTime = pingCheck:InvokeServer(tick())
                local travelTime = tick() - arrivalTime
                module.ClientDelays = travelTime * 2000
            end)
        else
            local player = game.Players.LocalPlayer
            rns.Heartbeat:Connect(function()
                module.ClientDelays = player:GetNetworkPing() * 1000
            end)
        end
    end
end)

function module.new(identifier: string, players: {Player}): ValueReplicator
    local replicator = setmetatable({}, module)

    replicator.playerFilter = players
    replicator.identifier = identifier

    return replicator
end

function module.tellSomething(identifier: string, player: Player, ...): ()
    if rns:IsServer() then
        local args = table.pack(...)
        replicationEvent:FireClient(player, identifier, table.unpack(args, 1, args.n))
    else
        local args = table.pack(...)
        replicationEvent:FireServer(identifier, table.unpack(args, 1, args.n))
    end

end

function module.askSomething(identifier: string, player: Player, ...): ()
    if not rns:IsServer() then return end
    local args = table.pack(...)

    return replicationAsk:InvokeClient(player, identifier, table.unpack(args, 1, args.n))
end

function module.tellSomethingBindable(identifier: string, ...): ()
    local args = table.pack(...)
    bindableEvent:Fire(identifier, table.unpack(args, 1, args.n))
end

function module.askSomethingBindable(identifier: string, ...): ()
    local args = table.pack(...)

    local question = listenerFolder:FindFirstChild(identifier)
    if not question then error("Unable to find the question for asking identifier: ".. identifier) end

    return question:Invoke(table.unpack(args, 1, args.n))
end

function module.tellSomethingPredicted(identifier: string, player: Player, timeToWait, ...)
    if rns:IsClient() then warn("no HECK you") return end

    -- this works rather easy
    -- let's say, we have time before an action occurs of 1.1 seconds
    -- the max replication buffer is 0.4 seconds, so the waitTime is 0.7 seconds
    -- then, when we reach the optimal time, out of 0.4 seconds, we get the time we actually wait to compensate
    -- if the client's delay, say, is 250, then we wait for 150ms, send the remote and the travel time of 250ms is compensated
    -- as simple as it is, but so effective

    local args = table.pack(...)

    local waitTime = timeToWait - serverConfig.MaxPredictionBuffer / 1000
    return task.delay(waitTime, function()
        local remainingTime = timeToWait - waitTime
        local clientPing = module.ClientDelays[player] / 1000

        task.wait(math.clamp(remainingTime - clientPing, 0, serverConfig.MaxPredictionBuffer / 1000))
        print("Sending predicted message ".. identifier.. ", predicted client tick: ".. tick() + clientPing)
        replicationEvent:FireClient(player, identifier, table.unpack(args, 1, args.n))
    end)
end

function module.Subscribe(identifier: string, callback, bindable): RBXScriptConnection
    if bindable then
        return bindableEvent.Event:Connect(function(identifierv, ...)
            if identifier ~= identifierv then return end
            callback(...)
        end)
    else
        if rns:IsServer() then
            return replicationEvent.OnServerEvent:Connect(function(player, identifierv, ...)
                if identifier ~= identifierv then return end
                print("Received client message (".. player.Name.. "); ".. identifier.. ", server tick: ".. tick())
                callback(player, ...)
            end)
        else
            return replicationEvent.OnClientEvent:Connect(function(identifierv, ...)
                if identifier ~= identifierv then return end
                print("Received server message ".. identifier.. ", client tick: ".. tick())
                callback(...)
            end)
        end
    end
end

function module.answer(identifier: string, callback, bindable): RBXScriptConnection
    if bindable then
        local newListener = bindableAsk:Clone()
        newListener.Name = identifier
        newListener.Parent = listenerFolder

        newListener.OnInvoke = function(...) return callback(...) end
    else
        if not rns:IsClient() then return end
        replicationAsk.OnClientInvoke = function(identifierv, ...)
            if identifier == identifierv then
                print("Received server question ".. identifier.. ", client tick: ".. tick())
                return callback(...)
            end
        end
    end
end

function module:ChangeValue(value: any): ()
    if rns:IsClient() then warn("no HECK you") return end
    if self.value == value then return end

    self.value = value
    if self.playerFilter then
        for _, v in ipairs(self.playerFilter) do replicationEvent:FireClient(v, self.identifier, value) end
    end
    bindableEvent:Fire(self.identifier, value, self)
end

return module