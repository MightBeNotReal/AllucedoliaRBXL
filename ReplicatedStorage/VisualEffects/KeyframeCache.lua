--!native
local ksp = game:GetService("KeyframeSequenceProvider")

export type Marker = { t: number, name: string, value: string }
export type Keyframe = { t: number, name: string }
export type NameSet = { [string]: any }
export type Window = { s: number, e: number }

export type Entry = {
	id: string,
	length: number,
	markers: { Marker },
	keyframes: { Keyframe },
	markersByName: { [string]: { Marker } },
	keyframeTimes: { [string]: { number } },
	loopMarkers: { Marker }?,
}

export type Playhead = {
	key: string?,
	phase: number,
	speed: number,
	looped: boolean,
}

local cache = {}

local LOOP_EPS = 1e-3
local AFTER_EPS = 1e-4
local MAX_LOOPS = 64
local PRELOAD_TIMEOUT = 30

local entries: { [string]: Entry | false } = {}
local inflight: { [string]: boolean } = {}

local EMPTY = table.freeze({})

local function markerLess(a: Marker, b: Marker): boolean
	if a.t ~= b.t then return a.t < b.t end
	if a.name ~= b.name then return a.name < b.name end
	return a.value < b.value
end

local function finish(id: string, length: number, rawMarkers: { Marker }?, rawKeyframes: { Keyframe }?): Entry
	local markers, keyframes = {}, {}
	local markersByName, keyframeTimes = {}, {}

	for _, m in rawMarkers or EMPTY do
		table.insert(markers, { t = m.t, name = m.name, value = m.value or "" })
		length = math.max(length, m.t)
	end
	table.sort(markers, markerLess)

	for _, m in markers do
		local list = markersByName[m.name]
		if not list then
			list = {}
			markersByName[m.name] = list
		end
		table.insert(list, m)
	end

	for _, k in rawKeyframes or EMPTY do
		table.insert(keyframes, { t = k.t, name = k.name })
		length = math.max(length, k.t)
	end
	table.sort(keyframes, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.name < b.name
	end)

	for _, k in keyframes do
		local list = keyframeTimes[k.name]
		if not list then
			list = {}
			keyframeTimes[k.name] = list
		end
		table.insert(list, k.t)
	end

	return {
		id = id,
		length = length,
		markers = markers,
		keyframes = keyframes,
		markersByName = markersByName,
		keyframeTimes = keyframeTimes,
		loopMarkers = nil,
	}
end

local function loopList(entry: Entry): { Marker }
	local list = entry.loopMarkers
	if list then return list end

	local length = entry.length
	local out, seen = {}, {}

	for _, m in entry.markers do
		local t = m.t
		if length > 0 and t >= length - LOOP_EPS then t = 0 end

		local key = m.name .. "@" .. string.format("%.4f", t) .. "@" .. m.value
		if not seen[key] then
			seen[key] = true
			table.insert(out, { t = t, name = m.name, value = m.value })
		end
	end

	table.sort(out, markerLess)
	entry.loopMarkers = out
	return out
end

local function listFor(entry: Entry, looped: boolean): { Marker }
	if looped then return loopList(entry) end
	return entry.markers
end

function cache.register(animationId: string, length: number, markers: { Marker }?, keyframes: { Keyframe }?)
	entries[animationId] = finish(animationId, length, markers, keyframes)
end

local function build(animation: Animation)
	local id = animation.AnimationId

	local ok, result = pcall(function()
		local sequence = ksp:GetKeyframeSequenceAsync(id)
		if not sequence then error("no sequence returned") end

		local length, markers, keyframes = 0, {}, {}
		for _, keyframe in sequence:GetChildren() do
			if not keyframe:IsA("Keyframe") then continue end

			length = math.max(length, keyframe.Time)
			if keyframe.Name ~= "Keyframe" then
				table.insert(keyframes, { t = keyframe.Time, name = keyframe.Name })
			end

			for _, child in keyframe:GetChildren() do
				if child:IsA("KeyframeMarker") then
					table.insert(markers, { t = keyframe.Time, name = child.Name, value = child.Value })
				end
			end
		end
		sequence:Destroy()

		return finish(id, length, markers, keyframes)
	end)

	if ok then
		entries[id] = result
	else
		entries[id] = false
		warn("KeyframeCache: couldn't read the keyframes of " .. animation.Name .. " (" .. id .. "): "
			.. tostring(result) .. ". Register it by hand with Keyframes.Register.")
	end
end

function cache.preload(animations: { Animation })
	local ids = {}

	for _, animation in animations do
		local id = animation.AnimationId
		if id == "" or entries[id] ~= nil then continue end

		table.insert(ids, id)
		if not inflight[id] then
			inflight[id] = true
			task.spawn(function()
				build(animation)
				inflight[id] = nil
			end)
		end
	end

	local deadline = os.clock() + PRELOAD_TIMEOUT
	while os.clock() < deadline do
		local done = true
		for _, id in ids do
			if entries[id] == nil then
				done = false
				break
			end
		end
		if done then return end
		task.wait()
	end

	warn("KeyframeCache: preload timed out")
end

function cache.preloadTables(tables: { { [any]: any } })
	local list = {}
	for _, group in tables do
		for _, item in group do
			if typeof(item) == "table" and typeof(item.anim) == "Instance" and item.anim:IsA("Animation") then
				table.insert(list, item.anim)
			end
		end
	end
	cache.preload(list)
end

function cache.preloadDescendants(root: Instance)
	local list = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Animation") then table.insert(list, descendant) end
	end
	cache.preload(list)
end

function cache.isReady(): boolean
	return next(inflight) == nil
end

function cache.waitUntilReady()
	local deadline = os.clock() + PRELOAD_TIMEOUT
	while next(inflight) ~= nil and os.clock() < deadline do task.wait() end
end

function cache.get(animation: Animation | string): Entry?
	local id = if typeof(animation) == "string" then animation else animation.AnimationId
	local entry = entries[id]
	return entry or nil
end

function cache.keyframeTime(entry: Entry, name: string, index: number?): number?
	local times = entry.keyframeTimes[name]
	return times and times[index or 1]
end

function cache.keyframeTimes(entry: Entry, name: string): { number }
	return entry.keyframeTimes[name] or EMPTY
end

function cache.markerTimes(entry: Entry, name: string): { Marker }
	return entry.markersByName[name] or EMPTY
end

function cache.findMarker(entry: Entry, name: string, after: number?): Marker?
	local list = entry.markersByName[name]
	if not list then return nil end

	for _, m in list do
		if after == nil or m.t > after then return m end
	end
	return nil
end

function cache.markerNumber(marker: Marker, default: number?): number
	return tonumber(marker.value) or default or 0
end

function cache.nextMarker(entry: Entry, phase: number, names: NameSet?, looped: boolean): (Marker?, number?)
	local markers = listFor(entry, looped)

	for i = 1, #markers do
		local m = markers[i]
		if m.t > phase + AFTER_EPS and (not names or names[m.name]) then
			return m, m.t - phase
		end
	end

	if looped and entry.length > 0 then
		for i = 1, #markers do
			local m = markers[i]
			if not names or names[m.name] then return m, (entry.length - phase) + m.t end
		end
	end

	return nil, nil
end

function cache.prevMarker(entry: Entry, phase: number, names: NameSet?, looped: boolean): (Marker?, number?)
	local markers = listFor(entry, looped)

	for i = #markers, 1, -1 do
		local m = markers[i]
		if m.t <= phase and (not names or names[m.name]) then
			return m, phase - m.t
		end
	end

	if looped and entry.length > 0 then
		for i = #markers, 1, -1 do
			local m = markers[i]
			if not names or names[m.name] then return m, phase + (entry.length - m.t) end
		end
	end

	return nil, nil
end

function cache.timeUntil(entry: Entry, phase: number, names: NameSet?, looped: boolean, speed: number): number?
	if speed <= 1e-3 then return nil end

	local _, delta = cache.nextMarker(entry, phase, names, looped)
	if not delta then return nil end

	return delta / speed
end

function cache.namesWithPrefix(entry: Entry, prefix: string): NameSet
	local sets = entry.prefixSets
	if not sets then
		sets = {}
		entry.prefixSets = sets
	end

	local set = sets[prefix]
	if set then return set end

	local built = {}
	for _, m in entry.markers do
		if string.sub(m.name, 1, #prefix) == prefix then built[m.name] = true end
	end

	set = table.freeze(built)
	sets[prefix] = set
	return set
end

function cache.crossedKeyframe(entry: Entry, name: string, phase: number, delta: number, looped: boolean): number
	local times = entry.keyframeTimes[name]
	local length = entry.length
	if not times or length <= 0 or delta <= 0 then return 0 end

	local count = 0

	if not looped then
		local stop = math.min(phase + delta, length)
		for i = 1, #times do
			local t = times[i]
			if t > stop then break end
			if t > phase then count += 1 end
		end
		return count
	end

	local from, remaining = phase, delta

	for _ = 1, MAX_LOOPS do
		local room = length - from
		local to = if remaining < room then from + remaining else length

		for i = 1, #times do
			local t = times[i]
			if t > to then break end
			if t > from then count += 1 end
		end

		if remaining < room then return count end

		remaining -= room
		from = 0

		for i = 1, #times do
			if times[i] > 0 then break end
			count += 1
		end
	end

	return count
end

function cache.getWindows(entry: Entry, startName: string, endName: string): { Window }
	local all = entry.windows
	if not all then
		all = {}
		entry.windows = all
	end

	local key = startName .. "|" .. endName
	local windows = all[key]
	if windows then return windows end

	windows = {}

	local starts = entry.markersByName[startName]
	local ends = entry.markersByName[endName]

	if starts and ends and #ends > 0 then
		for _, s in starts do
			local e
			for _, candidate in ends do
				if candidate.t > s.t + AFTER_EPS then
					e = candidate.t
					break
				end
			end

			if not e then e = ends[1].t + entry.length end
			table.insert(windows, { s = s.t, e = e })
		end
	end

	all[key] = windows
	return windows
end

function cache.windowEnvelope(entry: Entry, phase: number, startName: string, endName: string,
	params: { attack: number, release: number, releaseFraction: number }): number?

	local windows = cache.getWindows(entry, startName, endName)
	if #windows == 0 then return nil end

	local length = entry.length

	for _, w in windows do
		local p = phase
		if p < w.s and w.e > length then p += length end

		if p >= w.s and p < w.e then
			local total = w.e - w.s
			local elapsed = p - w.s

			local a = math.clamp(elapsed / math.max(params.attack, 1e-3), 0, 1)
			local factor = 1 - (1 - a) ^ 3

			local release = math.min(params.release, total * params.releaseFraction)
			local left = total - elapsed
			if release > 1e-3 and left < release then
				local r = left / release
				factor = math.min(factor, r * r * (3 - 2 * r))
			end

			return factor
		end
	end

	return 0
end

local function collect(markers: { Marker }, a: number, b: number, out: { Marker }, count: number, names: NameSet?): number
	for i = 1, #markers do
		local m = markers[i]
		if m.t > b then break end
		if m.t > a and (not names or names[m.name]) then
			count += 1
			out[count] = m
		end
	end
	return count
end

local function collectZero(markers: { Marker }, out: { Marker }, count: number, names: NameSet?): number
	for i = 1, #markers do
		local m = markers[i]
		if m.t > 0 then break end
		if not names or names[m.name] then
			count += 1
			out[count] = m
		end
	end
	return count
end

function cache.advance(entry: Entry, phase: number, delta: number, looped: boolean,
	out: { Marker }, names: NameSet?): (number, number, boolean)

	local length = entry.length
	if length <= 0 or delta <= 0 then return phase, 0, false end

	local markers = listFor(entry, looped)
	local count = 0

	if not looped then
		local target = phase + delta
		count = collect(markers, phase, math.min(target, length), out, count, names)

		if target >= length then return length, count, true end
		return target, count, false
	end

	local from, remaining = phase, delta

	for _ = 1, MAX_LOOPS do
		local room = length - from

		if remaining < room then
			count = collect(markers, from, from + remaining, out, count, names)
			return from + remaining, count, false
		end

		count = collect(markers, from, length, out, count, names)
		remaining -= room
		from = 0
		count = collectZero(markers, out, count, names)
	end

	return 0, count, false
end

function cache.phasefromTime(entry: Entry, startTime: number, now: number, speed: number, looped: boolean): number
	local phase = math.max(now - startTime, 0) * speed

	if looped then
		if entry.length > 0 then phase %= entry.length end
	else
		phase = math.min(phase, entry.length)
	end

	return phase
end

function cache.crossedBetweenTimes(entry: Entry, startTime: number, speed: number, t0: number, t1: number,
	looped: boolean, out: { Marker }, names: NameSet?): (number, boolean)

	local from = math.max(t0, startTime)
	if t1 <= from then return 0, false end

	local phase = cache.phasefromTime(entry, startTime, from, speed, looped)
	local _, count, finished = cache.advance(entry, phase, (t1 - from) * speed, looped, out, names)
	return count, finished
end

function cache.new(): Playhead
	return { key = nil, phase = 0, speed = 1, looped = true }
end

function cache.seek(head: Playhead, animation: Animation | string | nil, looped: boolean?, phase: number?)
	if animation == nil then
		head.key = nil
	else
		head.key = if typeof(animation) == "string" then animation else animation.AnimationId
	end

	head.phase = phase or 0
	if looped then head.looped = looped end
end

function cache.step(head: Playhead, dt: number, out: { Marker }, names: NameSet?): (number, boolean)
	local entry = head.key and cache.get(head.key)
	if not entry then return 0, false end

	local phase, count, finished = cache.advance(entry, head.phase, dt * head.speed, head.looped, out, names)
	head.phase = phase
	return count, finished
end

function cache.dump(animation: Animation | string)
	local entry = cache.get(animation)
	if not entry then print("KeyframeCache: nothing cached") return end

	print(string.format("%s: length %.3f s, %d markers, %d named keyframes",
		entry.id, entry.length, #entry.markers, #entry.keyframes))

	for _, m in entry.markers do
		print(string.format("  marker   %.3f  %s  %s", m.t, m.name, m.value))
	end
	for _, k in entry.keyframes do
		print(string.format("  keyframe %.3f  %s", k.t, k.name))
	end
end

return cache