--!native
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local simState = require(rs.SimState)

export type Handler = (owner: any, payload: any, name: string) -> ()
export type Mode = "earliest" | "latest" | "keep"
export type Options = { payload: any?, mode: Mode? }

type OwnerState = {
	Scheduled: { [string]: number },
	Payloads: { [string]: any },
	Handle: any?,
}

local Scheduler = {}

local handlers: { [string]: Handler } = {}
local owners: { [any]: OwnerState } = setmetatable({}, { __mode = "k" })
local bound = false

local dueOwners: { any } = {}
local dueNames: { string } = {}
local scratch: { string } = {}
local groupScratch: { string } = {}

local function getState(owner: any): OwnerState
	local state = owners[owner]
	if state then return state end

	state = { Scheduled = {}, Payloads = {} }
	if simState.Enabled then
		state.Handle = simState.track(state, { maps = { "Scheduled", "Payloads" } })
	end

	owners[owner] = state
	return state
end

local function handlerNameOf(name: string): string
	return string.match(name, "^([^:]*)") :: string
end

function Scheduler.register(name: string, handler: Handler)
	assert(type(name) == "string" and not string.find(name, ":", 1, true), "SimScheduler: handler names can't contain ':'")
	handlers[name] = handler
end

function Scheduler.addOwner(owner: any)
	getState(owner)
end

function Scheduler.removeOwner(owner: any)
	local state = owners[owner]
	if not state then return end

	simState.untrack(state.Handle)
	owners[owner] = nil
end

function Scheduler.schedule(owner: any, name: string, delay: number, options: Options?)
	local state = getState(owner)
	local at = time() + math.max(delay, 0)

	local mode = options and options.mode or "earliest"
	local existing = state.Scheduled[name]

	if existing then
		if mode == "keep" then return end
		if mode == "earliest" and existing <= at then return end
	end

	state.Scheduled[name] = at
	state.Payloads[name] = options and options.payload or nil
end

function Scheduler.cancel(owner: any, name: string)
	local state = owners[owner]
	if not state then return end

	state.Scheduled[name] = nil
	state.Payloads[name] = nil
end

function Scheduler.cancelAll(owner: any)
	local state = owners[owner]
	if not state then return end

	table.clear(state.Scheduled)
	table.clear(state.Payloads)
end

function Scheduler.cancelGroup(group: string)
	local needle = ":" .. group .. "/"
	for _, state in owners do
		local k = 0
		for name in state.Scheduled do
			if string.find(name, needle, 1, true) then
				k += 1
				groupScratch[k] = name
			end
		end
		for i = 1, k do
			local name = groupScratch[i]
			state.Scheduled[name] = nil
			state.Payloads[name] = nil
			groupScratch[i] = nil
		end
	end
end

function Scheduler.isScheduled(owner: any, name: string): boolean
	local state = owners[owner]
	return state ~= nil and state.Scheduled[name] ~= nil
end

function Scheduler.timeLeft(owner: any, name: string): number?
	local state = owners[owner]
	local at = state and state.Scheduled[name]
	if not at then return nil end

	return math.max(at - time(), 0)
end

function Scheduler.step()
	local now = time()
	local count = 0

	for owner, state in owners do
		local scheduled = state.Scheduled
		if next(scheduled) == nil then continue end

		local k = 0
		for name, at in scheduled do
			if now >= at then
				k += 1
				scratch[k] = name
			end
		end

		if k > 0 then
			if k > 1 then
				table.sort(scratch, function(a, b)
					local ta, tb = scheduled[a], scheduled[b]
					if ta ~= tb then return ta < tb end
					return a < b
				end)
			end

			for i = 1, k do
				count += 1
				dueOwners[count] = owner
				dueNames[count] = scratch[i]
				scratch[i] = nil
			end
		end
	end

	for i = 1, count do
		local owner, name = dueOwners[i], dueNames[i]
		dueOwners[i], dueNames[i] = nil, nil

		local state = owners[owner]
		local at = state and state.Scheduled[name]

		if at and now >= at then
			local payload = state.Payloads[name]
			state.Scheduled[name] = nil
			state.Payloads[name] = nil

			local handler = handlers[handlerNameOf(name)]
			if handler then
				local ok, err = pcall(handler, owner, payload, name)
				if not ok then warn("SimScheduler: handler '" .. name .. "' errored: " .. tostring(err)) end
			else
				warn("SimScheduler: no handler registered for '" .. name .. "'")
			end
		end
	end
end

function Scheduler.start(priority: number?)
	if bound then return end
	bound = true

	local function pump() Scheduler.step() end

	if priority then
		rns:BindToSimulation(pump, Enum.StepFrequency.Hz60, priority)
	else
		rns:BindToSimulation(pump, Enum.StepFrequency.Hz60)
	end
end

return Scheduler