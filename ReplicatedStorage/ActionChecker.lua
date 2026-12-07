--!native
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)
local SimState = require(rs.SimState)
local Scheduler = require(rs.ActionScheduler)

local IS_SERVER = rns:IsServer()

export type BlockInstance = {
    identifier: string,
    priority: number,
    blockGroup: string?,
    blocksSame: boolean,
}

type Index = {
    source: { BlockInstance }?,
    dirty: boolean,
    ver: number,

    byId: { [string]: BlockInstance },
    groupCount: { [string]: number },
    groupMap: { [string]: string }?,

    maxAll: number,
    maxSame: number,
    maxNonSame: number,

    batch: { [any]: any },
    except: { [string]: any },
}

local module = {}

module.CurrentBlocks = {}

local CLIENT_KEY = {}
local indexes: { [any]: Index } = {}

local EMPTY_MAP = table.freeze({})
local EMPTY_LIST = table.freeze({})

local REMOVE_HANDLER = "ActionChecker.RemoveBlock"
local ADD_HANDLER = "ActionChecker.AddBlock"
local REMOVE_PREFIX = REMOVE_HANDLER .. ":"
local ADD_PREFIX = ADD_HANDLER .. ":"

local NEG_INF = -math.huge

local function getBlocks(player: Player): { BlockInstance }?
    if IS_SERVER then return module.CurrentBlocks[player] end
    return module.CurrentBlocks
end

local function newIndex(): Index
    return {
        source = nil,
        dirty = true,
        ver = 0,

        byId = {},
        groupCount = {},
        groupMap = nil,

        maxAll = NEG_INF,
        maxSame = NEG_INF,
        maxNonSame = NEG_INF,

        batch = setmetatable({}, { __mode = "k" }),
        except = {},
    }
end

local function rebuild(index: Index, blocks: { BlockInstance })
    table.clear(index.byId)
    table.clear(index.groupCount)
    index.groupMap = nil

    local byId, groupCount = index.byId, index.groupCount
    local maxAll, maxSame, maxNonSame = NEG_INF, NEG_INF, NEG_INF

    for i = 1, #blocks do
        local b = blocks[i]
        byId[b.identifier] = b

        local g = b.blockGroup
        if g then groupCount[g] = (groupCount[g] or 0) + 1 end

        local p = b.priority
        if p > maxAll then maxAll = p end
        if b.blocksSame then
            if p > maxSame then maxSame = p end
        else
            if p > maxNonSame then maxNonSame = p end
        end
    end

    index.maxAll, index.maxSame, index.maxNonSame = maxAll, maxSame, maxNonSame
    index.source = blocks
    index.dirty = false
    index.ver += 1
end

local function getIndex(player: Player): Index?
    local blocks = getBlocks(player)
    if not blocks then return nil end

    local key = IS_SERVER and player or CLIENT_KEY
    local index = indexes[key]
    if not index then
        index = newIndex()
        indexes[key] = index
    end

    if index.dirty or index.source ~= blocks then rebuild(index, blocks) end
    return index
end

local function indexAdd(index: Index, b: BlockInstance)
    index.byId[b.identifier] = b

    local g = b.blockGroup
    if g then index.groupCount[g] = (index.groupCount[g] or 0) + 1 end

    local p = b.priority
    if p > index.maxAll then index.maxAll = p end
    if b.blocksSame then
        if p > index.maxSame then index.maxSame = p end
    else
        if p > index.maxNonSame then index.maxNonSame = p end
    end

    index.groupMap = nil
    index.ver += 1
end

if IS_SERVER then
    local function register(player: Player)
        module.CurrentBlocks[player] = module.CurrentBlocks[player] or {}
        Scheduler.addOwner(player)
    end

    pls.PlayerAdded:Connect(register)
    for _, player in ipairs(pls:GetPlayers()) do register(player) end

    pls.PlayerRemoving:Connect(function(player)
        module.CurrentBlocks[player] = nil
        indexes[player] = nil
        Scheduler.removeOwner(player)
    end)
else
    if SimState.Enabled then
        module.SimHandle = SimState.track(module, { maps = { "CurrentBlocks" } })
    end

    local localPlayer = pls.LocalPlayer
    if localPlayer then Scheduler.addOwner(localPlayer) end
end

local function stops(v: BlockInstance, priority: number, allowSame: boolean?): boolean
    if not allowSame or v.blocksSame then
        return v.priority >= priority
    end
    return v.priority > priority
end

local function blockedByPriority(index: Index, priority: number, allowSame: boolean?): boolean
    if not allowSame then return index.maxAll >= priority end
    return index.maxSame >= priority or index.maxNonSame > priority
end

local function scan(blocks: { BlockInstance }, priority: number, allowSame: boolean?,
    exception: string?, exceptions: { string }?): boolean

    for i = 1, #blocks do
        local v = blocks[i]
        local id = v.identifier

        if exception and id == exception then continue end
        if exceptions and table.find(exceptions, id) then continue end

        if stops(v, priority, allowSame) then return true end
    end

    return false
end

local function bucket(store: { [any]: any }, key: any, index: Index, now: number): { [any]: any }
    local inner = store[key]
    if not inner then
        inner = { tick = now, ver = index.ver }
        store[key] = inner
    elseif inner.tick ~= now or inner.ver ~= index.ver then
        table.clear(inner)
        inner.tick = now
        inner.ver = index.ver
    end
    return inner
end

local function insert(player: Player, index: Index, block: BlockInstance)
    table.insert(index.source :: { BlockInstance }, block)
    indexAdd(index, block)

    if IS_SERVER then
        task.defer(function() _binder.tellSomething("BlockAdded", player, block.identifier) end)
    end
end

module.AddBlock = function(player: Player, identifier: string, priority: number, blockGroup: string?, blocksSame: boolean?): ()
    local index = getIndex(player)
    if not index or index.byId[identifier] then return end

    insert(player, index, table.freeze({
        identifier = identifier,
        priority = priority,
        blockGroup = blockGroup,
        blocksSame = if blocksSame == nil then true else blocksSame,
    }))
end

module.RemoveBlock = function(player: Player, identifier: string): ()
    local index = getIndex(player)
    if not index or not index.byId[identifier] then return end

    local blocks = index.source :: { BlockInstance }
    for i = 1, #blocks do
        if blocks[i].identifier == identifier then
            table.remove(blocks, i)
            break
        end
    end

    index.dirty = true

    if IS_SERVER then
        task.defer(function() _binder.tellSomething("BlockRemoved", player, identifier) end)
    end
end

module.HasBlock = function(player: Player, identifier: string): boolean
    local index = getIndex(player)
    return index ~= nil and index.byId[identifier] ~= nil
end

module.HasBlockOfGroup = function(player: Player, group: string): boolean
    local index = getIndex(player)
    return index ~= nil and index.groupCount[group] ~= nil
end

module.HasBlockOfGroupAndName = function(player: Player, identifier: string, group: string): boolean
    local index = getIndex(player)
    if not index then return false end

    local block = index.byId[identifier]
    return block ~= nil and block.blockGroup == group
end

module.IsBlocked = function(player: Player, priority: number, allowSame: boolean?): boolean
    local index = getIndex(player)
    if not index then return false end

    return blockedByPriority(index, priority, allowSame)
end

module.IsBlockedExcept = function(player: Player, priority: number, exception: string, allowSame: boolean?): boolean
    local index = getIndex(player)
    if not index then return false end

    if not index.byId[exception] then return blockedByPriority(index, priority, allowSame) end

    local cacheable = priority % 1 == 0
    local inner, key
    if cacheable then
        inner = bucket(index.except, exception, index, time())
        key = priority * 2 + (allowSame and 1 or 0)

        local hit = inner[key]
        if hit ~= nil then return hit end
    end

    local result = scan(index.source :: { BlockInstance }, priority, allowSame, exception, nil)
    if cacheable then inner[key] = result end
    return result
end

module.IsBlockedExceptBatch = function(player: Player, priority: number, exception: { string }, allowSame: boolean?): boolean
    local index = getIndex(player)
    if not index then return false end

    local byId = index.byId
    local present, only = 0, nil
    for i = 1, #exception do
        local id = exception[i]
        if byId[id] then
            present += 1
            only = id
        end
    end

    if present == 0 then return blockedByPriority(index, priority, allowSame) end

    local cacheable = priority % 1 == 0 and table.isfrozen(exception)
    local inner, key
    if cacheable then
        inner = bucket(index.batch, exception, index, time())
        key = priority * 2 + (allowSame and 1 or 0)

        local hit = inner[key]
        if hit ~= nil then return hit end
    end

    local blocks = index.source :: { BlockInstance }
    local result
    if present == 1 then
        result = scan(blocks, priority, allowSame, only, nil)
    else
        result = scan(blocks, priority, allowSame, nil, exception)
    end

    if cacheable then inner[key] = result end
    return result
end

local exceptionSets: { [string]: { string } } = {}
module.Exceptions = function(...: string): { string }
    local list = { ... }
    table.sort(list)

    local key = table.concat(list, "\0")
    local set = exceptionSets[key]
    if not set then
        set = table.freeze(list)
        exceptionSets[key] = set
    end

    return set
end

module.GetBlocks = function(player: Player): { BlockInstance }
    return getBlocks(player) or EMPTY_LIST
end

module.GetGroupMap = function(player: Player): { [string]: string }
    local index = getIndex(player)
    if not index then return EMPTY_MAP end

    local map = index.groupMap
    if not map then
        local m = {}
        local blocks = index.source :: { BlockInstance }
        for i = 1, #blocks do
            local b = blocks[i]
            m[b.identifier] = b.blockGroup
        end

        map = table.freeze(m)
        index.groupMap = map
    end

    return map
end

Scheduler.register(REMOVE_HANDLER, function(player, _, name)
    module.RemoveBlock(player, string.sub(name, #REMOVE_PREFIX + 1))
end)

Scheduler.register(ADD_HANDLER, function(player, definition)
    local index = getIndex(player)
    if not index or index.byId[definition.identifier] then return end

    insert(player, index, definition)
end)

module.ScheduleBlockRemoval = function(player: Player, identifier: string, delay: number, mode: string?)
    Scheduler.schedule(player, REMOVE_PREFIX .. identifier, delay, { mode = mode :: any })
end

module.ScheduleBlockAdded = function(player: Player, identifier: string, delay: number,
    priority: number, blockGroup: string?, blocksSame: boolean?, mode: string?)

    local definition = table.freeze({
        identifier = identifier,
        priority = priority,
        blockGroup = blockGroup,
        blocksSame = if blocksSame == nil then true else blocksSame,
    })

    Scheduler.schedule(player, ADD_PREFIX .. identifier, delay, { payload = definition, mode = mode :: any })
end

module.CancelScheduledBlockRemoval = function(player: Player, identifier: string)
    Scheduler.cancel(player, REMOVE_PREFIX .. identifier)
end

module.CancelScheduledBlockAdd = function(player: Player, identifier: string)
    Scheduler.cancel(player, ADD_PREFIX .. identifier)
end

return module