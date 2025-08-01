local ManagerItself = {}
ManagerItself.__index = ManagerItself

local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")
local rns = game:GetService("RunService")

export type ControlConnection = {
	control: InputObject,

	holdable: boolean,
	holdInterval: number,

	owner: string,

	heldAccumulated: number,
	heldDown: boolean,

	killed: boolean,

	callback: any,
	releasedCallback: any,
}

ManagerItself.CurrentConnects = {}

ManagerItself.DefaultKeys = {		
    ["INTERACT"] = "F",
    ["ALT_INTERACT"] = "Q",
    ["PDA"] = "Q",
    ["RELOAD"] = "R",
    ["SAFETY_KEY"] = "V",
    ["INSPECT"] = "K",
    ["UNJAM"] = "MouseMiddleButton",
    ["PRIMARY_SLOT"] = "One",
    ["SECONDARY_SLOT"] = "Two",
    ["SPRINT"] = "LeftShift",
	["CROUCH"] = "LeftControl",
    ["RADIO"] = "Y",
    ["FLASHLIGHT"] = "T"
}
ManagerItself.LocalKeys = {}

ManagerItself.ConnectsScrapped = true
function ManagerItself.UpdateControls(controls)
	ManagerItself.LocalKeys = controls
	ManagerItself.ConnectsScrapped = false
end

uis.InputBegan:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

	local connect = ManagerItself.CurrentConnects[input.KeyCode.Name]
	if connect == nil or #connect == 0 then return end

	for _, v in pairs(connect) do
		print("began: ".. input.KeyCode.Name)
		print("input owner: ".. v.owner)
		v.killed = false
		if v.holdable then v.heldDown = true else
			local thing = v.callback
			if thing ~= nil then thing() end
		end

		v:RelayToServer("Began")
	end
end)

uis.InputEnded:Connect(function(input, gameProcessedEvent)
	if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

	local connect = ManagerItself.CurrentConnects[input.KeyCode.Name]
	if connect == nil or #connect == 0 then return end

	for _, v in pairs(connect) do
		print("ended: ".. input.KeyCode.Name)
		print("input owner: ".. v.owner)
		if v.holdable then v.heldDown = false else
			local thing = v.releasedCallback
			if thing ~= nil then thing() end
		end

		v:RelayToServer("Ended")
	end
end)

local mouse = game:GetService("Players").LocalPlayer:GetMouse()
mouse.Button1Down:Connect(function()
	local connect = ManagerItself.CurrentConnects["MouseLeftButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		v.killed = false
		if v.holdable then v.heldDown = true else
			local thing = v.callback
			if thing ~= nil then thing() end
		end

		v:RelayToServer("Began")
	end
end)

mouse.Button1Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["MouseLeftButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		v.heldDown = false
		v.heldAccumulated = 0

		if v.releasedCallback ~= nil then v.releasedCallback() end

		v:RelayToServer("Ended")
	end
end)

mouse.Button2Down:Connect(function()
	local connect = ManagerItself.CurrentConnects["MouseRightButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		v.killed = false
		if v.holdable then v.heldDown = true else
			local thing = v.callback
			if thing ~= nil then thing() end
		end

		v:RelayToServer("Began")
	end
end)

mouse.Button2Up:Connect(function()
	local connect = ManagerItself.CurrentConnects["MouseRightButton"]
	if not connect or #connect == 0 then return end

	for _, v in pairs(connect) do
		v.heldDown = false
		v.heldAccumulated = 0

		if v.releasedCallback ~= nil then v.releasedCallback() end

		v:RelayToServer("Ended")
	end
end)

uis.WindowFocusReleased:Connect(function()
	for _, v in pairs(ManagerItself.CurrentConnects) do
		for _, vv in pairs(v) do
			if vv.releasedCallback ~= nil then v.releasedCallback() end
			vv:RelayToServer("Ended")
		end
	end
end)

rns.Heartbeat:Connect(function(deltaTime)
	for _, v in pairs(ManagerItself.CurrentConnects) do
		for _, vv in pairs(v) do
			if not vv.holdable or vv.killed then continue end

			if vv.heldDown then vv.heldAccumulated += deltaTime end
			if vv.heldAccumulated > vv.holdDuration then
				vv.heldAccumulated -= vv.holdDuration

				local thingToCall = v.callback
				if thingToCall ~= nil then thingToCall() end

				print("Hold-trigger after ".. vv.heldAccumulated + vv.holdDuration.. " seconds, owner & control: ".. vv.owner.. " & ".. vv.control)

				vv.killed = vv.killAfterTrigger
				vv:RelayToServer("Held")
			end
		end
	end
end)

function ManagerItself.CreateConnection(control, owner, holdable, holdDuration, killAfterTrigger, callback, releasedCallback): ControlConnection
	repeat task.wait() until not ManagerItself.ConnectsScrapped

	if ManagerItself.FindSameByInputKey(control, owner) then warn("Same control (".. control.. ") already existing for owner: ".. owner) return end

	local self = setmetatable({
		control = control,

		holdable = holdable,
		holdDuration = holdDuration or 0,

		heldAccumulated = 0,
		heldDown = false,

		owner = owner,

		callback = callback,
		releasedCallback = releasedCallback
	}, ManagerItself)

	if killAfterTrigger == nil then self.killAfterTrigger = true else self.killAfterTrigger = self.killAfterTrigger end

	if rns:IsStudio() then print("Registering control ".. tostring(control).. " under owner ".. owner) end
	if ManagerItself.CurrentConnects[control] then
		table.insert(ManagerItself.CurrentConnects[control], self)
	else ManagerItself.CurrentConnects[control] = {self} end

	return self
end

function ManagerItself:RelayToServer(msg: string)
	if rns:IsServer() then error("Can only relay on client!") return end
	rs.RemoteEvents.Controls.ControlsRelay:FireServer(msg, self)
end

function ManagerItself.FindSameByInputKey(compare, owner)
	for _, v in pairs(ManagerItself.CurrentConnects) do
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
	for _, v in pairs(ManagerItself.CurrentConnects) do
		v.heldDown = false
		v.heldAccumulated = 0
	end
end

function ManagerItself.ClearUpConnectsByOwner(Owner)
	for i, v in pairs(ManagerItself.CurrentConnects) do if v.owner == Owner then ManagerItself.CurrentConnects[i] = nil end end
end

function ManagerItself.ClearUpConnections()
	for i, _ in pairs(ManagerItself.CurrentConnects) do ManagerItself.CurrentConnects[i] = nil end
end

return ManagerItself