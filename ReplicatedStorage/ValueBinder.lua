local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local serverConfig = require(rs.ServerConfig)
local SimState = require(rs.SimState)
local scheduler = require(rs.ActionScheduler)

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

module.ClientDelays = setmetatable({}, {
    __index = function(_, player)
        return module.getClientDelay(player)
    end,
})

if rns:IsServer() then
    pls.PlayerRemoving:Connect(function(player)
        module.ClientDelays[player] = nil
        scheduler.removeOwner(player)
    end)
end

local emitted: { [number]: { [string]: number } } = {}
local lastPrune = 0

local occurrencePass = -1
local occurrences: { [string]: number } = {}

local function pruneEmitted(frame: number)
    if frame - lastPrune < 64 then return end
    lastPrune = frame

    local cutoff = frame - SimState.CAPACITY
    for f in emitted do
        if f < cutoff then emitted[f] = nil end
    end
end

local function eventKey(identifier: string, args): string
    local parts = table.create(args.n + 1)
    parts[1] = identifier
    for i = 1, args.n do parts[i + 1] = tostring(args[i]) end
    return table.concat(parts, "\0")
end

local function alreadySent(identifier: string, args): boolean
    if not SimState.Enabled then return false end

    local frame = SimState.Frame
    local bucket = emitted[frame]
    if not bucket then
        bucket = {}
        emitted[frame] = bucket
        pruneEmitted(frame)
    end

    if SimState.Pass ~= occurrencePass then
        occurrencePass = SimState.Pass
        table.clear(occurrences)
    end

    local key = eventKey(identifier, args)
    local nth = (occurrences[key] or 0) + 1
    occurrences[key] = nth

    local recorded = bucket[key] or 0
    if SimState.IsReplay and nth <= recorded then return true end

    if nth > recorded then bucket[key] = nth end
    return false
end

function module.IsReplay(): boolean
    return SimState.IsReplay
end

local WAIT_HANDLER = "ValueBinder.PredictedWait"
local SEND_HANDLER = "ValueBinder.PredictedSend"
local WAIT_PREFIX = WAIT_HANDLER.. ":"
local SEND_PREFIX = SEND_HANDLER.. ":"

local nextPredictedId = 0

local function maxBuffer(): number
    return serverConfig.MaxPredictionBuffer / 1000
end

function module.getClientDelay(player: Player): number
    local ok, ping = pcall(player.GetNetworkPing, player)
    if not ok or type(ping) ~= "number" then return 0 end

    return math.clamp(ping / 2, 0, maxBuffer())
end

local function getClientPing(player: Player): number
    return module.getClientDelay(player)
end

local function sendPredicted(player: Player, payload)
    local args = payload.args

    print("Sending predicted message ".. payload.identifier.. ", predicted client tick: ".. tick() + getClientPing(player))
    task.defer(function() replicationEvent:FireClient(player, payload.identifier, table.unpack(args, 1, args.n)) end)
end

local function nameFor(prefix: string, payload): string
	if payload.group then return prefix .. payload.group .. "/" .. payload.id end
	return prefix .. payload.id
end

local function advancePredicted(player: Player, payload)
	local waitTime = math.clamp(payload.remaining - getClientPing(player), 0, maxBuffer())
	if waitTime <= 0 then
		sendPredicted(player, payload)
	else
		scheduler.schedule(player, nameFor(SEND_PREFIX, payload), waitTime, { payload = payload })
	end
end

local function predicted(group: string?, identifier: string, player: Player, timeToWait, args)
	if rns:IsClient() then
		if alreadySent(identifier, args) then return end
		module.tellSomethingBindable(identifier, table.unpack(args, 1, args.n))
		return
	end

	timeToWait = math.max(timeToWait or 0, 0)
	local firstWait = math.clamp(timeToWait - maxBuffer(), 0, timeToWait)

	nextPredictedId += 1
	local payload = table.freeze({
		id = tostring(nextPredictedId),
		group = group,
		identifier = identifier,
		args = table.freeze(args),
		remaining = timeToWait - firstWait,
	})

	if firstWait <= 0 then
		advancePredicted(player, payload)
	else
		scheduler.schedule(player, nameFor(WAIT_PREFIX, payload), firstWait, { payload = payload })
	end
	return payload.id
end

function module.tellSomethingPredicted(identifier, player, timeToWait, ...)
	return predicted(nil, identifier, player, timeToWait, table.pack(...))
end

function module.tellSomethingPredictedIn(group: string, identifier, player, timeToWait, ...)
	return predicted(group, identifier, player, timeToWait, table.pack(...))
end

scheduler.register(WAIT_HANDLER, function(player, payload)
    advancePredicted(player, payload)
end)

scheduler.register(SEND_HANDLER, function(player, payload)
    sendPredicted(player, payload)
end)

function module.new(identifier: string, players: {Player}): ValueReplicator
    local replicator = setmetatable({}, module)

    replicator.playerFilter = players
    replicator.identifier = identifier

    return replicator
end

function module.tellSomething(identifier: string, player: Player, ...): ()
    local args = table.pack(...)

    if rns:IsServer() then
        task.defer(function() replicationEvent:FireClient(player, identifier, table.unpack(args, 1, args.n)) end)
    else
        if alreadySent(identifier, args) then return end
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
    local question = listenerFolder:FindFirstChild(identifier)
    if not question then return end

    local args = table.pack(...)
    return question:Invoke(table.unpack(args, 1, args.n))
end

function module.cancelPredicted(player: Player, id: string)
    scheduler.cancel(player, WAIT_PREFIX.. id)
    scheduler.cancel(player, SEND_PREFIX.. id)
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

function module.SubscribePredictable(identifier: string, callback): {RBXScriptConnection}
    local bindableConnect;
    bindableConnect = bindableEvent.Event:Connect(function(identifierv, ...)
        if identifier ~= identifierv then return end
        callback(true, ...)
    end)

    local replicationConnect;
    if rns:IsServer() then
        replicationConnect = replicationEvent.OnServerEvent:Connect(function(player, identifierv, ...)
            if identifier ~= identifierv then return end
            print("Received client message (".. player.Name.. "); ".. identifier.. ", server time: ".. time())
            callback(player, false, ...)
        end)
    else
        replicationConnect = replicationEvent.OnClientEvent:Connect(function(identifierv, ...)
            if identifier ~= identifierv then return end
            print("Received server message ".. identifier.. ", client time: ".. time())
            callback(false, ...)
        end)
    end

    return {bindableConnect, replicationConnect}
end

function module.answer(identifier: string, callback, bindable): RBXScriptConnection
    if bindable then
        local newListener = listenerFolder:FindFirstChild(identifier) or bindableAsk:Clone()
        newListener.Name = identifier
        newListener.Parent = listenerFolder

        newListener.OnInvoke = function(...) return callback(...) end
    else
        replicationAsk.OnClientInvoke = function(identifierv, ...)
            if identifier == identifierv then
                print("Received server question ".. identifier.. ", client tick: ".. tick())
                return callback(...)
            end
        end
    end
end

return module