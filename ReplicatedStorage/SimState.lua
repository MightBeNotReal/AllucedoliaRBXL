--!native
local RunService = game:GetService("RunService")

local SimState = {}

SimState.CAPACITY = 600      -- time it takes to disconnect
SimState.FRAME_RATE = 60     -- must match the fixed simulation rate
SimState.Enabled = RunService:IsClient()

SimState.Stats = {
    Replays = 0,
    LastReplayDepth = 0,
    LastReplayFrame = 0,
}

local NIL = table.freeze({})

type FieldEntry = {
    key: string,
    get: (() -> any)?,
    set: ((any) -> ())?,
    column: { any },
    last: any?,
}

type Tracker = {
    target: any,
    capacity: number,
    tags: { number },
    scalars: { FieldEntry },
    maps: { FieldEntry },
}

local trackers: { [Tracker]: boolean } = {}
local lastFrame: number? = nil

local function currentFrame(): number
    return math.floor(time() * SimState.FRAME_RATE + 0.5)
end

local function shallowEqual(a: any, b: any): boolean
    for k, v in a do
        if b[k] ~= v then return false end
    end
    for k in b do
        if a[k] == nil then return false end
    end
    return true
end

local function buildEntry(raw: any, capacity: number, fill: any): FieldEntry
    local key, get, set
    if type(raw) == "string" then
        key = raw
    else
        key, get, set = raw.key, raw.get, raw.set
        assert(type(key) == "string", "SimState: field entries need a string `key`")
        assert((get == nil) == (set == nil), "SimState: provide both `get` and `set`, or neither")
    end

    return {
        key = key,
        get = get,
        set = set,
        column = table.create(capacity, fill),
        last = nil,
    }
end

function SimState.track(target: any, spec: { fields: { any }?, maps: { any }?, capacity: number? }): Tracker
    local capacity = spec.capacity or SimState.CAPACITY

    local tracker: Tracker = {
        target = target,
        capacity = capacity,
        tags = table.create(capacity, -1),
        scalars = {},
        maps = {},
    }

    for _, raw in spec.fields or {} do
        table.insert(tracker.scalars, buildEntry(raw, capacity, NIL))
    end
    for _, raw in spec.maps or {} do
        table.insert(tracker.maps, buildEntry(raw, capacity, NIL))
    end

    trackers[tracker] = true
    return tracker
end

function SimState.untrack(handle: Tracker?)
    if handle then trackers[handle] = nil end
end

local function capture(tracker: Tracker, frame: number)
    local target = tracker.target
    local idx = frame % tracker.capacity + 1
    tracker.tags[idx] = frame

    for _, e in tracker.scalars do
        local v
        if e.get then v = e.get() else v = target[e.key] end
        if v == nil then v = NIL end
        e.column[idx] = v
    end

    for _, e in tracker.maps do
        local cur
        if e.get then cur = e.get() else cur = target[e.key] end

        local stored
        if cur == nil then
            stored = NIL
        elseif e.last ~= nil and e.last ~= NIL and shallowEqual(cur, e.last) then
            stored = e.last
        else
            stored = table.clone(cur)
        end

        e.last = stored
        e.column[idx] = stored
    end
end

local function restore(tracker: Tracker, frame: number): boolean
    local idx = frame % tracker.capacity + 1
    if tracker.tags[idx] ~= frame then return false end

    local target = tracker.target

    for _, e in tracker.scalars do
        local v = e.column[idx]
        if v == NIL then v = nil end
        if e.set then e.set(v) else target[e.key] = v end
    end

    for _, e in tracker.maps do
        local snap = e.column[idx]
        local value = nil
        if snap ~= NIL then value = table.clone(snap) end
        if e.set then e.set(value) else target[e.key] = value end
        e.last = snap
    end

    return true
end


function SimState.beginFrame()
    if not SimState.Enabled then return end
    local frame = currentFrame()

    if lastFrame ~= nil and frame <= lastFrame then
        for tracker in trackers do
            restore(tracker, frame)
        end

        local stats = SimState.Stats
        stats.Replays += 1
        stats.LastReplayDepth = lastFrame - frame
        stats.LastReplayFrame = frame
    end

    for tracker in trackers do
        capture(tracker, frame)
    end

    lastFrame = frame
end

function SimState.reset()
    lastFrame = nil
    for tracker in trackers do
        table.clear(tracker.tags)
        for i = 1, tracker.capacity do tracker.tags[i] = -1 end
        for _, e in tracker.scalars do e.last = nil end
        for _, e in tracker.maps do e.last = nil end
    end
end

return SimState