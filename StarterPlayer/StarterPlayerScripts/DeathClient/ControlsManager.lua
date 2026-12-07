local ManagerItself = {}
ManagerItself.__index = ManagerItself

local pls = game:GetService("Players")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)

export type ControlConnection = {
	action: string,
	control: InputObject,

	holdDuration: number,

	sameKeyPresent: boolean,

	owner: string,

	heldAccumulated: number,
	heldDown: boolean,

	lastInput: number,
	lastConnectTriggered: boolean,

	silenced: boolean,

	callback: any,
	releasedCallback: any,
}

ManagerItself.TriggerDebt = {}
ManagerItself.InputTypes = {
	["Began"] = 1,
	["Ended"] = 2,
	["HoldRelease"] = 3,
	["Hold"] = 4,
	["RealHold"] = 5
}

ManagerItself.BeganInputs = { 1, 4, 5 }
ManagerItself.EndedInputs = { 2, 4, 5 }

ManagerItself.CurrentConnects = {}

ManagerItself.KeyboardTranslations = {
	["QWERTY"] = { ":}" },
	["QWERTZ"] = {
		["Y"] = "Z",
		["Z"] = "Y"
	},
	["AZERTY"] = {
		["A"] = "Q",
		["Q"] = "A",
		["W"] = "Z",
		["Z"] = "W"
	}
}

ManagerItself.Keyboard = "QWERTY"
ManagerItself.DefaultKeys = {
	["USE_ITEM"] = "LeftMouseButton",
	["AIM"] = "RightMouseButton",
	["PANIC"] = "Space",
	["VAULT"] = "Space",
    ["INTERACT"] = "F",
    ["ALT_INTERACT"] = "Q",
    ["INVENTORY"] = "Q",
    ["INSPECT"] = "R",
	["RELOAD"] = "R",
	["FIREMODE"] = "V",
    ["CHAMBER"] = "MouseMiddleButton",
	["WEAPON_DISCARD"] = "L",
	["INTENT"] = "Q",
	["STYLE"] = "G",
	["DISPLACE"] = "G",
    ["PRIMARY_SLOT"] = "One",
    ["SECONDARY_SLOT"] = "Two",
    ["SPRINT"] = "LeftShift",
	["CROUCH"] = "LeftControl",
	["PRONE"] = "LeftAlt",
    ["RADIO"] = "Y",
    ["FLASHLIGHT"] = "T",
	["DISCARD"] = "R",
	["THROW"] = "R",
	["ICANTTAKEITANYMORE"] = "H"
}
ManagerItself.LocalKeys = {}

ManagerItself.ConnectsScrapped = true
function ManagerItself.UpdateControls(controls)
	ManagerItself.LocalKeys = controls
	ManagerItself.ConnectsScrapped = false
end

uis.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

	local keyName = input.KeyCode.Name
	if input.UserInputType == Enum.UserInputType.MouseButton3 then
		keyName = "MouseMiddleButton"
	else
		if ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName] then
			keyName = ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName]
		end
	end

	local connect = ManagerItself.CurrentConnects[keyName]
	if not connect or #connect == 0 then return end

	for _, v in ipairs(connect) do
		if v.inputType == ManagerItself.InputTypes.Hold and v.heldDown then
			local thing = v.releasedCallback
			if thing then thing(v) end

			v.heldDown = false

			if not v.lastConnectTriggered then continue end

			v:TriggerConnect("Released", false)
			v.lastConnectTriggered = true
		else
			v.heldDown = true

			local thing = v.callback
			if thing then thing(v) end

			if v.sameKeyPresent or not table.find(ManagerItself.BeganInputs, v.inputType) then continue end

			v:TriggerConnect("Held", true)
			v.lastConnectTriggered = true
		end

		v.lastInput = os.clock()
	end
end)

uis.InputEnded:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

	local keyName = input.KeyCode.Name
	if input.UserInputType == Enum.UserInputType.MouseButton3 then
		keyName = "MouseMiddleButton"
	else
		if ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName] then
			keyName = ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName]
		end
	end

	local connect = ManagerItself.CurrentConnects[keyName]
	if not connect or #connect == 0 then return end

	for _, v in ipairs(connect) do
		if not v.heldDown then continue end
		if v.inputType == ManagerItself.InputTypes.Hold then
			if os.clock() >= v.lastInput + 0.12 then
				local thing = v.releasedCallback
				if thing then thing(v) end

				v.heldDown = false

				v:TriggerConnect("Released", false)
				v.lastConnectTriggered = true
			end
		else
			v.heldDown = false

			local thing = v.releasedCallback
			if thing then thing(v) end

			if not (v.sameKeyPresent and table.find(ManagerItself.BeganInputs, v.inputType))
			and not table.find(ManagerItself.EndedInputs, v.inputType) then continue end

			v:TriggerConnect("Released", false)
			v.lastConnectTriggered = true
		end

		v.lastInput = os.clock()
	end
end)

local mouse = game:GetService("Players").LocalPlayer:GetMouse()
mouse.Button1Down:Connect(function()
	local connect = ManagerItself.CurrentConnects["LeftMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.callback
		if thing then thing(v) end

		v.heldDown = true

		if v.sameKeyPresent or not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
		v:TriggerConnect("Held", true)
	end
end)

mouse.Button1Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["LeftMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.releasedCallback
		if thing then thing(v) end

		v.heldDown = false

		if not (v.sameKeyPresent and table.find(ManagerItself.BeganInputs, v.inputType))
		and not table.find(ManagerItself.EndedInputs, v.inputType) then continue end
		v:TriggerConnect("Released", false)
	end
end)

mouse.Button2Down:Connect(function()
	local connect = ManagerItself.CurrentConnects["RightMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.callback
		if thing then thing(v) end

		v.heldDown = true

		if v.sameKeyPresent or not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
		v:TriggerConnect("Held", true)
	end
end)

mouse.Button2Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["RightMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.releasedCallback
		if thing then thing(v) end

		v.heldDown = false

		if not (v.sameKeyPresent and table.find(ManagerItself.BeganInputs, v.inputType))
		and not table.find(ManagerItself.EndedInputs, v.inputType) then continue end
		v:TriggerConnect("Released", false)
	end
end)

uis.WindowFocusReleased:Connect(function()
	for _, v in pairs(ManagerItself.CurrentConnects) do
		for _, vv in pairs(v) do
			if not vv.heldDown then continue end

			local thing = vv.releasedCallback
			if thing then thing(vv) end

			if not vv.lastConnectTriggered then continue end

			if not table.find(ManagerItself.EndedInputs, vv.inputType) then continue end
			vv:TriggerConnect("Released", false)
		end
	end
end)

local function tryResolveDebt()
	for _, v in ipairs(ManagerItself.TriggerDebt) do
		rs.RemoteEvents.Controls.ControlsRelay:FireServer(v.lastMessage, v)
	end
end

_binder.Subscribe("BlockRemoved", function(identifier) tryResolveDebt() end)
_binder.Subscribe("BlockAdded", function(identifier) tryResolveDebt() end)

rns.Heartbeat:Connect(function(deltaTime)
	for _, v in pairs(ManagerItself.CurrentConnects) do
		for _, vv in pairs(v) do
			if vv.inputType ~= ManagerItself.InputTypes["HoldRelease"] then continue end

			if vv.heldDown then vv.heldAccumulated += deltaTime else vv.heldAccumulated = 0 end
			if vv.heldAccumulated > vv.holdDuration then
				vv.heldAccumulated -= vv.holdDuration

				local thingToCall = v.callback
				if thingToCall then thingToCall() end

				vv.silenced = vv.killAfterTrigger
				vv:TriggerConnect("Triggered", false)
			end
		end
	end

	for i, v in ipairs(ManagerItself.TriggerDebt) do
		if not v.awaitingHandling then table.remove(ManagerItself.TriggerDebt, i) continue end
		if v.deadlineThreshold and os.clock() < v.handlingRequested + v.deadlineThreshold then
			v.awaitingHandling = false
			table.remove(ManagerItself.TriggerDebt, i)
			continue
		end

		if os.clock() > v.handlingDeadline then
			v.awaitingHandling = false
			table.remove(ManagerItself.TriggerDebt, i)

			print("Indebted trigger ".. v.action.. " under owner ".. v.owner.. " dropped via deadline")
		end
	end
end)

function ManagerItself.CreateConnection(action, owner, inputType, holdDuration, callback, releasedCallback): ControlConnection
	repeat task.wait() until not ManagerItself.ConnectsScrapped
	local control = ManagerItself.GetLocalControl(action)

	local actionFolder = pls.LocalPlayer.Inputs
	local actionInstance = actionFolder:FindFirstChild(action, true)

	if not control or not actionInstance then warn("No control for this action: ".. action) return end
	local self = setmetatable({
		action = action,
		control = control,

		holdDuration = holdDuration or 0,

		heldAccumulated = 0,
		heldDown = false,

		lastInput = os.clock(),
		handlingRequested = os.clock(),
		handlingDeadline = os.clock(),

		inputType = inputType or 1,
		actionInstance = actionInstance,

		sameKeyPresent = false,

		owner = owner,

		callback = callback,
		releasedCallback = releasedCallback
	}, ManagerItself)

	if ManagerItself.CurrentConnects[control] and #ManagerItself.CurrentConnects[control] > 0 then
		self.sameKeyPresent = true
		for _, v in ipairs(ManagerItself.CurrentConnects[control]) do v.sameKeyPresent = true end
	end

	print("Registering control ".. tostring(control).. " under owner ".. owner)
	if ManagerItself.CurrentConnects[control] then
		table.insert(ManagerItself.CurrentConnects[control], self)
	else ManagerItself.CurrentConnects[control] = {self} end

	return self
end

function ManagerItself:TriggerConnect(msg: string, state)
	if self.silenced then return end
	if self.awaitingHandling then return end

	rs.RemoteEvents.Controls.ControlsRelay:FireServer(msg, self)

	self.awaitingHandling = true
	self.handlingRequested = os.clock()
	self.handlingDeadline = os.clock() + 0.4 + _binder.ClientDelays[game.Players.LocalPlayer]
	self.actionInstance.InputBinding:Fire(state)

	self.lastMessage = msg
	table.insert(ManagerItself.TriggerDebt, self)
end

function ManagerItself:murder()
	local tableS = ManagerItself.CurrentConnects[self.control]
	for i, v in ipairs(tableS) do
		if v.action == self.action and v.owner == self.owner then table.remove(tableS, i) return end
	end
end

function ManagerItself:silence()
	self.silenced = not self.silenced
end

function ManagerItself.FindConnect(owner: string, action: string)
	local control = ManagerItself.GetLocalControl(action)
	if not ManagerItself.CurrentConnects[control] then return nil end

	for _, v in ipairs(ManagerItself.CurrentConnects[control]) do
		if v.owner == owner then return v end
	end
end

function ManagerItself.FindSameByInputKey(compare, owner)
	for _, v in ipairs(ManagerItself.CurrentConnects) do
		if v.owner == owner and v.control == compare then
			return true
		end
	end

	return false
end

function ManagerItself.ToggleConnects(state: boolean)
	ManagerItself.ConnectsScrapped = state
	ManagerItself.ResetAllConnects()
end

function ManagerItself.GetLocalControl(action)
	repeat task.wait() until not ManagerItself.ConnectsScrapped
	return ManagerItself.LocalKeys[action]
end

function ManagerItself.ResetAllConnects()
	for _, v in ipairs(ManagerItself.CurrentConnects) do
		v.heldDown = false
		v.heldAccumulated = 0
	end
end

function ManagerItself.ClearUpConnectsByOwner(Owner)
	for i, v in pairs(ManagerItself.CurrentConnects) do
		for ii, vv in ipairs(v) do if vv.owner == Owner then ManagerItself.CurrentConnects[i][ii] = nil end end
		if #ManagerItself.CurrentConnects[i] == 1 then
			for _, vv in ipairs(v) do vv.sameKeyPresent = false end
		end
	end
end

function ManagerItself.ClearUpConnections()
	for i, _ in pairs(ManagerItself.CurrentConnects) do ManagerItself.CurrentConnects[i] = nil end
end

local latestHandles = {}
_binder.Subscribe("InputHandled", function(action, owner)
	if not latestHandles[owner] then latestHandles[owner] = {} end
	latestHandles[owner][action] = os.clock()

	local connect = ManagerItself.FindConnect(owner, action)
	if not connect then
		print("Connect ".. action.. " under owner ".. owner.. " handled, but no connect existed?")
	else
		connect.awaitingHandling = false
		table.remove(ManagerItself.TriggerDebt, table.find(ManagerItself.TriggerDebt, connect))

		for _, v in ipairs(ManagerItself.CurrentConnects[connect.control]) do
			if v.owner == owner then continue end
			if not v.awaitingHandling then continue end

			v.awaitingHandling = false
			table.remove(ManagerItself.TriggerDebt, table.find(ManagerItself.TriggerDebt, v))
		end

		local handlingRequest = connect.handlingRequested
		local handlingTime = os.clock() - handlingRequest

		print("Connect ".. action.. " under owner ".. owner.. " handled within ".. handlingTime.. " (".. _binder.ClientDelays[game.Players.LocalPlayer].. "ms DELAY)")
	end
end)

return ManagerItself