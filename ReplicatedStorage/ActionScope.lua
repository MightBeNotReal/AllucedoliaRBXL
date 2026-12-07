local rs = game:GetService("ReplicatedStorage")

local scheduler = require(rs.ActionScheduler)
local binder = require(rs.ValueBinder)
local checker = require(rs.ActionChecker)

local scope = {}
scope.__index = scope

function scope.new(owner: Player)
	return setmetatable({
		owner = owner,
		cancels = {} :: { () -> () },
		n = 0,
	}, scope)
end

function scope:delay(handlerName: string, delay: number, payload: any?, mode: string?)
	self.n += 1
	local name = `{handlerName}:{self.owner.UserId}.{self.n}`
	scheduler.schedule(self.owner, name, delay, { payload = payload, mode = mode :: any })

	local owner = self.owner
	table.insert(self.cancels, function() scheduler.cancel(owner, name) end)
end

function scope:predicted(identifier: string, target: Player, timeToWait: number, ...)
	local id = binder.tellSomethingPredicted(identifier, target, timeToWait, ...)
	if id then
		table.insert(self.cancels, function() binder.cancelPredicted(target, id) end)
	end
end

function scope:blockRemoval(identifier: string, delay: number, mode: string?)
	checker.ScheduleBlockRemoval(self.owner, identifier, delay, mode)
	local owner = self.owner
	table.insert(self.cancels, function()
		checker.CancelScheduledBlockRemoval(owner, identifier)
	end)
end

function scope:onCancel(fn: () -> ())
	table.insert(self.cancels, fn)
end

function scope:cancelAll()
	local cancels = self.cancels
	self.cancels = {}
	for _, fn in ipairs(cancels) do fn() end
end

return scope