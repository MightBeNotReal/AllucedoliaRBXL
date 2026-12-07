local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local scheduler = require(rs.ActionScheduler)
local simState = require(rs.SimState)
local binder = require(rs.ValueBinder)

local IS_SERVER = rns:IsServer()
local LOCAL = pls.LocalPlayer

local DEFAULT_PROPS = table.freeze({ "C1" })
local DEFAULT_BLEND = 0.4
local FRAME = 1 / 60
local DEFS = script:FindFirstChild("Animations")

export type Ctx = {
	params: any,
	now: number,
	start: number,
	stopAt: number?,
	t: number,
	duration: number,
	alpha: number,
	rest: (Motor6D) -> { [string]: any },
}

export type Track = {
	motors: (params: any) -> { Motor6D },
	duration: (params: any) -> number,
	delay: ((params: any) -> number)?,
	pose: (c: Ctx) -> (),
}

export type Def = {
	tracks: { Track },
	props: { string }?,
	blendOut: number?,
	ease: ((number) -> number)?,
	server: boolean?,
	apply: ((c: Ctx) -> ())?,
	release: ((params: any, reason: string) -> ())?,
}

local Animator = {}

local defs: { [string]: Def } = {}
function Animator.Define(name: string, def: Def) defs[name] = def end

local function getDef(name: string): Def?
	local def = defs[name]
	if def then return def end

	local module = DEFS and DEFS:FindFirstChild(name)
	if module then
		def = require(module)
		defs[name] = def
	end
	return def
end

local sim = { Active = {} }
if simState.Enabled then
	simState.track(sim, { maps = { "Active" } })
end

local remote = {}
local posedSim, posedRemote = {}, {}
local infos = setmetatable({}, { __mode = "k" })
local channels: { [Player]: { [string]: boolean } } = {}

local function quadOut(t: number): number return t * (2 - t) end
local function keyOf(player: Player, channel: string): string return player.UserId .. "/" .. channel end
local function groupOf(player: Player, channel: string): string return `Anim.{player.UserId}.{channel}` end

local function mapFor(player: Player)
	if IS_SERVER or player == LOCAL then return sim.Active, posedSim end
	return remote, posedRemote
end

local function frozen(t: any): any
	if table.isfrozen(t) then return t end
	return table.freeze(table.clone(t))
end

local function restoreRest(r, props)
	if not r.motor.Parent then return end
	for _, prop in props do r.motor[prop] = r[prop] end
end

local function finish(e, reason: string)
	local def = getDef(e.def)
	if not def then return end

	local props = def.props or DEFAULT_PROPS
	for _, r in e.rest do restoreRest(r, props) end

	if def.release then
		local ok, err = pcall(def.release, e.params, reason)
		if not ok then warn("ProcAnimator release '" .. e.def .. "': " .. tostring(err)) end
	end
	infos[e] = nil
end

local function window(e, p, track: Track): (number?, number?)
	local s = e.start + (track.delay and track.delay(p) or 0)
	local en = s + track.duration(p)

	local stop = e.stopAt
	if stop then
		if s >= stop then return nil, nil end
		en = math.min(en, stop)
	end
	return s, en
end

local function finishTime(e, def: Def): number
	local last = e.start
	for _, track in def.tracks do
		local _, en = window(e, e.params, track)
		if en and en > last then last = en end
	end
	return last + (def.blendOut or DEFAULT_BLEND) + FRAME
end

local function infoFor(e, def: Def)
	local info = infos[e]
	if info then return info end

	info = { motors = {}, lookup = {}, ctx = { params = e.params, now = 0, start = e.start, t = 0, duration = 0, alpha = 0 } }
	for _, r in e.rest do info.lookup[r.motor] = r end
	for i, track in def.tracks do info.motors[i] = track.motors(e.params) end

	local lookup = info.lookup
	info.ctx.rest = function(m) return lookup[m] end

	infos[e] = info
	return info
end

local function runEntry(e, now: number)
	local def = getDef(e.def)
	if not def then return end

	local p = e.params
	local info = infoFor(e, def)
	local ctx = info.ctx
	ctx.now, ctx.start, ctx.stopAt, ctx.t = now, e.start, e.stopAt, now - e.start

	if def.apply then def.apply(ctx) end

	local props = def.props or DEFAULT_PROPS
	local blendOut = def.blendOut or DEFAULT_BLEND
	local ease = def.ease or quadOut

	for i, track in def.tracks do
		local s, en = window(e, p, track)
		if not s or not en or now < s then continue end

		local motors = info.motors[i]
		local alive = true
		for _, m in motors do
			if not m.Parent then alive = false break end
		end
		if not alive then continue end

		local full = track.duration(p)
		ctx.duration = full
		ctx.t = math.min(now, en) - s
		ctx.alpha = full > 0 and math.clamp(ctx.t / full, 0, 1) or 1

		track.pose(ctx)

		if now > en then
			local a = ease(math.clamp((now - en) / blendOut, 0, 1))
			for _, m in motors do
				local r = info.lookup[m]
				if not r then continue end
				for _, prop in props do m[prop] = m[prop]:Lerp(r[prop], a) end
			end
		end
	end
end

function Animator.Start(player: Player, name: string, params: any, channel: string?)
	local def = getDef(name)
	if not def then warn("ProcAnimator: no definition '" .. name .. "'") return end
	if IS_SERVER and not def.server then return end

	channel = channel or name
	local key = keyOf(player, channel :: string)
	local map = mapFor(player)
	local p = frozen(params or {})
	local props = def.props or DEFAULT_PROPS

	local list, seen = {}, {}
	for _, track in def.tracks do
		for _, m in track.motors(p) do
			if not seen[m] then
				seen[m] = true
				list[#list + 1] = m
			end
		end
	end

	local oldRest = {}
	local old = map[key]
	if old then
		local oldDef = getDef(old.def)
		local oldProps = oldDef and oldDef.props or DEFAULT_PROPS
		local identical = old.def == name

		for _, r in old.rest do
			oldRest[r.motor] = r
			if not seen[r.motor] then
				restoreRest(r, oldProps)
				identical = false
			end
		end

		if not identical and oldDef and oldDef.release then
			pcall(oldDef.release, old.params, "Replaced")
		end
	end

	local rest = table.create(#list)
	for i, m in list do
		local r = oldRest[m]
		if not r then
			r = { motor = m }
			for _, prop in props do r[prop] = m[prop] end
			table.freeze(r)
		end
		rest[i] = r
	end

	map[key] = table.freeze({
		def = name,
		params = p,
		start = time(),
		rest = table.freeze(rest),
	})
end

function Animator.Stop(player: Player, channel: string)
	if IS_SERVER then
		for _, v in ipairs(pls:GetPlayers()) do
			if v ~= player then binder.tellSomething("Animator.Stop", v, player, channel) end
		end
	end

	local map = mapFor(player)
	local key = keyOf(player, channel)
	local e = map[key]
	if not e or e.stopAt then return end

	local copy = table.clone(e)
	copy.stopAt = time()
	map[key] = table.freeze(copy)
end

function Animator.StopAll(player: Player)
	if IS_SERVER then
		for _, v in ipairs(pls:GetPlayers()) do
			if v ~= player then binder.tellSomething("Animator.StopAll", v, player) end
		end
	end

	local map = mapFor(player)
	local prefix = player.UserId .. "/"
	local now = time()
	for key, e in map do
		if string.sub(key, 1, #prefix) == prefix and not e.stopAt then
			local copy = table.clone(e)
			copy.stopAt = now
			map[key] = table.freeze(copy)
		end
	end
end

function Animator.IsPlaying(player: Player, channel: string): boolean
	local e = (mapFor(player))[keyOf(player, channel)]
	return e ~= nil and e.stopAt == nil
end

function Animator.Play(owner: Player, name: string, params: any, opts: { delay: number?, channel: string?, observers: boolean? }?)
	opts = opts or {}
	local channel = opts.channel or name
	local delay = opts.delay or 0
	local group = groupOf(owner, channel)
	local p = frozen(params or {})

	channels[owner] = channels[owner] or {}
	channels[owner][channel] = true

	scheduler.schedule(owner, `Animator.Start:{group}/1`, delay, {
		payload = { name = name, params = p, channel = channel },
		mode = "latest",
	})

	if IS_SERVER and opts.observers ~= false then
		for _, v in ipairs(pls:GetPlayers()) do
			if v ~= owner then
				binder.tellSomethingPredictedIn(group, "Animator.Start", v, delay, owner, name, p, channel)
			end
		end
	end
end

-- cancels animations that were scheduled but haven't started yet
function Animator.CancelPending(owner: Player, channel: string?)
	if channel then
		scheduler.cancelGroup(groupOf(owner, channel))
		return
	end

	local set = channels[owner]
	if set then
		for ch in set do scheduler.cancelGroup(groupOf(owner, ch)) end
	end
end

scheduler.register("Animator.Start", function(owner, payload)
	Animator.Start(owner, payload.name, payload.params, payload.channel)
end)

local function drive(map, posed, now: number)
	for key, e in map do
		posed[key] = e
		local ok, err = pcall(runEntry, e, now)
		if not ok then warn("ProcAnimator: " .. tostring(err)) end
	end

	for key, e in posed do
		if map[key] == nil then
			posed[key] = nil
			finish(e, "Rollback")
		end
	end
end

local doomed = {}
local function prune(map, posed, now: number)
	local n = 0
	for key, e in map do
		local def = getDef(e.def)
		if not def or now >= finishTime(e, def) then
			n += 1
			doomed[n] = key
		end
	end

	if n > 1 then table.sort(doomed) end
	for i = 1, n do
		local key = doomed[i]
		doomed[i] = nil

		local e = map[key]
		map[key] = nil
		posed[key] = nil
		finish(e, e.stopAt and "Stopped" or "Finished")
	end
end

rns.PreAnimation:Connect(function()
	local now = time()
	drive(sim.Active, posedSim, now)
	drive(remote, posedRemote, now)
end)

rns:BindToSimulation(function()
	local now = time()
	prune(sim.Active, posedSim, now)
	prune(remote, posedRemote, now)
end, Enum.StepFrequency.Hz60, 2600)

pls.PlayerRemoving:Connect(function(player)
	local prefix = player.UserId .. "/"
	for _, pair in { { sim.Active, posedSim }, { remote, posedRemote } } do
		local map, posed = pair[1], pair[2]
		for key in map do
			if string.sub(key, 1, #prefix) == prefix then
				map[key] = nil
				posed[key] = nil
			end
		end
	end
	channels[player] = nil
end)

if not IS_SERVER then
	binder.Subscribe("Animator.Start", function(owner, name, params, channel)
		if owner and owner ~= LOCAL then Animator.Start(owner, name, params, channel) end
	end)
	binder.Subscribe("Animator.Stop", function(owner, channel)
		if owner and owner ~= LOCAL then Animator.Stop(owner, channel) end
	end)
	binder.Subscribe("Animator.StopAll", function(owner)
		if owner and owner ~= LOCAL then Animator.StopAll(owner) end
	end)
end

return Animator