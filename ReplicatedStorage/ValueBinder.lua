local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local serverConfig = nil
if rns:IsServer() then serverConfig = require(sss.ServerConfig) end

local module = {}
module.__index = module

local replicationEvent = rs.RemoteEvents.ReplicationEvent
local bindableEvent = nil
if rns:IsServer() then
    bindableEvent = sss.ServerBindables.SReplicationEvent
else
    bindableEvent = rs.RemoteEvents.ClientReplicationEvent
end

export type ValueReplicator = {
    playerFilter: {Player},
    identifier: string,

    subscribers: {},

    value: any,
}

module.ClientDelays = {}

if rns:IsServer() then
    rns.Heartbeat:Connect(function()
        for _, v: Player in ipairs(pls:GetPlayers()) do module.ClientDelays[v] = math.clamp(v:GetNetworkPing() * 1000, 0, serverConfig.MaxPredictionBuffer) end
    end)
end

function module.new(identifier: string, players: {Player}): ValueReplicator
    local replicator = setmetatable({}, module)

    replicator.playerFilter = players
    replicator.identifier = identifier

    return replicator
end

function module.tellSomething(identifier: string, player: Player, ...): ()
    local args = table.pack(...)
    replicationEvent:FireClient(player, identifier, table.unpack(args, 1, args.n))
end

function module.tellSomethingBindable(identifier: string, ...): ()
    local args = table.pack(...)
    bindableEvent:Fire(identifier, table.unpack(args, 1, args.n))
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
        local clientPing = module.ClientDelays[player]
        task.wait(math.clamp(remainingTime - clientPing, 0, serverConfig.MaxPredictionBuffer / 1000))
        print("Sending predicted message ".. identifier.. ", predicted client tick: ".. tick() + clientPing)
        replicationEvent:FireClient(player, identifier, table.unpack(args, 1, args.n))
    end)
end

function module.Subscribe(identifier: string, callback, bindable): RBXScriptConnection
    if bindable then
        return bindableEvent.Event:Connect(function(identifierv, value, self)
            if identifier ~= identifierv then return end
            callback(value, self)
        end)
    else
        if not rns:IsClient() then return end
        return replicationEvent.OnClientEvent:Connect(function(identifierv, ...)
            if identifier ~= identifierv then return end
            print("Received server message ".. identifier.. ", client tick: ".. tick())
            callback(...)
        end)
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