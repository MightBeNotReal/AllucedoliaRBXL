local ManagerItself = {}
ManagerItself.__index = ManagerItself

local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")

export type ControlConnection = {
	action: string,
	control: InputObject,

	holdDuration: number,

	sameKeyPresent: boolean,

	owner: string,

	heldAccumulated: number,
	heldDown: boolean,

	silenced: boolean,

	callback: any,
	releasedCallback: any,
}

ManagerItself.InputTypes = {
	["Began"] = 1,
	["Ended"] = 2,
	["HoldRelease"] = 3,
	["Hold"] = 4,
	["Toggle"] = 5
}

ManagerItself.BeganInputs = { 1, 4, 5 }
ManagerItself.EndedInputs = { 2, 4 }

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
    ["INTERACT"] = "F",
    ["ALT_INTERACT"] = "Q",
    ["INVENTORY"] = "Q",
    ["RELOAD"] = "R",
    ["SAFETY_KEY"] = "V",
    ["INSPECT"] = "K",
    ["UNJAM"] = "MouseMiddleButton",
    ["PRIMARY_SLOT"] = "One",
    ["SECONDARY_SLOT"] = "Two",
    ["SPRINT"] = "LeftShift",
	["CROUCH"] = "LeftControl",
    ["RADIO"] = "Y",
    ["FLASHLIGHT"] = "T",
	["DISCARD"] = "R",
	["THROW"] = "R",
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
	if ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName] then
		keyName = ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName]
	end

	local connect = ManagerItself.CurrentConnects[keyName]
	if connect == nil or #connect == 0 then return end

	for _, v in ipairs(connect) do
		local thing = v.callback
		if thing then thing(v) end

		v.heldDown = true

		if v.sameKeyPresent and v.inputType == ManagerItself.InputTypes.Began then continue end
		if not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
		v:TriggerConnect("Triggered")
	end
end)

uis.InputEnded:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

	local keyName = input.KeyCode.Name
	if ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName] then
		keyName = ManagerItself.KeyboardTranslations[ManagerItself.Keyboard][keyName]
	end

	local connect = ManagerItself.CurrentConnects[keyName]
	if connect == nil or #connect == 0 then return end

	for _, v in ipairs(connect) do
		if v.inputType == ManagerItself.InputTypes.Hold and not v.heldDown then continue end
		v.heldDown = false

		local thing = v.releasedCallback
		if thing then thing(v) end

		if v.sameKeyPresent then
			if v.inputType == ManagerItself.InputTypes.Began then
				v:TriggerConnect("Triggered")
			end
		else
			if table.find(ManagerItself.EndedInputs, v.inputType) then
				v:TriggerConnect("Triggered")
			end
		end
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

		if v.sameKeyPresent and v.inputType == ManagerItself.InputTypes.Began then continue end
		if not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
		v:TriggerConnect("Triggered")
	end
end)

mouse.Button1Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["LeftMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.releasedCallback
		if thing then thing(v) end

		v.heldDown = false

		if v.sameKeyPresent then
			if v.inputType == ManagerItself.InputTypes.Began then
				v:TriggerConnect("Triggered")
			end
		else
			if table.find(ManagerItself.EndedInputs, v.inputType) then
				v:TriggerConnect("Triggered")
			end
		end
	end
end)

mouse.Button2Down:Connect(function()
	local connect = ManagerItself.CurrentConnects["RightMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.callback
		if thing then thing(v) end

		v.heldDown = true

		if v.sameKeyPresent and v.inputType == ManagerItself.InputTypes.Began then continue end
		if not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
		v:TriggerConnect("Triggered")
	end
end)

mouse.Button2Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["RightMouseButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		local thing = v.releasedCallback
		if thing then thing(v) end

		v.heldDown = false

		if v.sameKeyPresent then
			if v.inputType == ManagerItself.InputTypes.Began then
				v:TriggerConnect("Triggered")
			end
		else
			if table.find(ManagerItself.EndedInputs, v.inputType) then
				v:TriggerConnect("Triggered")
			end
		end
	end
end)

uis.WindowFocusReleased:Connect(function()
	for _, v in pairs(ManagerItself.CurrentConnects) do
		for _, vv in pairs(v) do
			if not vv.heldDown then continue end
			if vv.releasedCallback then vv.releasedCallback(vv) end

			if not table.find(ManagerItself.BeganInputs, v.inputType) then continue end
			vv:TriggerConnect("Triggered")
		end
	end
end)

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
				vv:TriggerConnect("Triggered")
			end
		end
	end
end)

function ManagerItself.CreateConnection(action, owner, inputType, holdDuration, callback, releasedCallback): ControlConnection
	repeat task.wait() until not ManagerItself.ConnectsScrapped
	local control = ManagerItself.GetLocalControl(action)

	if not control then warn("No control for this action: ".. action) return end
	local self = setmetatable({
		action = action,
		control = control,

		holdDuration = holdDuration or 0,

		heldAccumulated = 0,
		heldDown = false,

		inputType = inputType or 1,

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

function ManagerItself:TriggerConnect(msg: string)
	if self.silenced then return end

	if rns:IsServer() then error("Can only relay on client!") return end
	rs.RemoteEvents.Controls.ControlsRelay:FireServer(msg, self)
end

function ManagerItself:murder()
	local tableS = ManagerItself.CurrentConnects[self.control]
	for i, v in ipairs(tableS) do
		if v.action == self.action and v.owner == self.owner then table.remove(tableS, i) return end
	end
end

function ManagerItself:silence(time: number)
	self.silenced = true
	task.delay(time, function() self.silenced = false end)
end

function ManagerItself.FindConnect(owner: string, action: string)
	local control = ManagerItself.GetLocalControl(action)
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
	for i, _ in ipairs(ManagerItself.CurrentConnects) do ManagerItself.CurrentConnects[i] = nil end
end

return ManagerItself