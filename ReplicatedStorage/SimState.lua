--!native
local rns = game:GetService("RunService")

local SimState = {}

SimState.CAPACITY = 300
SimState.FRAME_RATE = 60
SimState.Enabled = rns:IsClient()

SimState.Frame = 0
SimState.IsReplay = false
SimState.Pass = 0

SimState.Stats = {
    Replays = 0,
    LastReplayDepth = 0,
    LastReplayFrame = 0,
    DuplicateCalls = 0,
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
local highFrame: number? = nil
local lastCallClock = -math.huge
local warnedDuplicate = false

local frameHooks: { () -> () } = {}

local function runFrameHooks()
	for i = 1, #frameHooks do frameHooks[i]() end
end

function SimState.onFrameStart(fn: () -> ()): () -> ()
	table.insert(frameHooks, fn)

	return function()
		local i = table.find(frameHooks, fn)
		if i then table.remove(frameHooks, i) end
	end
end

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
    if not SimState.Enabled then
        runFrameHooks()
        return
    end

    local frame = currentFrame()

    local clock = os.clock()
    if lastFrame ~= nil and frame == lastFrame and clock - lastCallClock < 0.002 then
        SimState.Stats.DuplicateCalls += 1
        if not warnedDuplicate then
            warnedDuplicate = true
            error("SimState.beginFrame() was called more than once in the same simulation step; "
                .. "call it from a single place. Extra calls are ignored.")
        end
        return
    end
    lastCallClock = clock

    SimState.Frame = frame
    SimState.IsReplay = highFrame ~= nil and frame <= highFrame
    SimState.Pass += 1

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
    if highFrame == nil or frame > highFrame then highFrame = frame end

    runFrameHooks()
end

function SimState.reset()
    lastFrame = nil
    highFrame = nil
    SimState.IsReplay = false
    for tracker in trackers do
        table.clear(tracker.tags)
        for i = 1, tracker.capacity do tracker.tags[i] = -1 end
        for _, e in tracker.scalars do e.last = nil end
        for _, e in tracker.maps do e.last = nil end
    end
end

return SimState