local ManagerItself = {}
ManagerItself.__index = ManagerItself

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")

local currentConnects = {}

export type ControlConnection = {
    control: InputObject,

    holdable: boolean,
    holdInterval: number,

    owner: string,

    heldAccumulated: number,
    heldDown: boolean,

    callback: any,
    releasedCallback: any,
}

local defaultKeys = {			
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
    ["RADIO"] = "Y",
    ["FLASHLIGHT"] = "T"
}
local localKeys = {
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
    ["RADIO"] = "Y",
    ["FLASHLIGHT"] = "T"
}

ManagerItself.ConnectsScrapped = true
ManagerItself.UpdateControls = function(controls)
    localKeys = controls
    ManagerItself.ConnectsScrapped = false

    ReplicatedStorage.RemoteEvents.Death.ControlsInitialised:Fire()
end

ManagerItself.DefaultKeys = defaultKeys
ManagerItself.LocalKeys = localKeys

uis.InputBegan:Connect(function(input, gameProcessedEvent)
    if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

    local connect = currentConnects[input.KeyCode]
    if connect and connect.holdable then connect.heldDown = true else connect.callback() end
end)

uis.InputEnded:Connect(function(input, gameProcessedEvent)
    if gameProcessedEvent or ManagerItself.ConnectsScrapped then return end

    local connect = currentConnects[input.KeyCode]
    if connect then connect.heldDown = false end
end)

local mouse = game:GetService("Players").LocalPlayer:GetMouse()
mouse.Button1Down:Connect(function()
    local connect = currentConnects["MouseLeftButton"]
    if connect and connect.holdable then connect.heldDown = true else connect.callback() end
end)

mouse.Button1Up:Connect(function()
    local connect = currentConnects["MouseLeftButton"]
    if connect then
        connect.heldDown = false
        connect.heldAccumulated = 0

        if connect.releasedCallback ~= nil then connect.releasedCallback() end
    end
end)

mouse.Button2Down:Connect(function()
    local connect = currentConnects["MouseRightButton"]
    if connect and connect.holdable then connect.heldDown = true else connect.callback() end
end)

mouse.Button2Up:Connect(function()
    local connect = currentConnects["MouseRightButton"]
    if connect then
        connect.heldDown = false
        connect.heldAccumulated = 0

        if connect.releasedCallback ~= nil then connect.releasedCallback() end
    end
end)

uis.WindowFocusReleased:Connect(function()
    ManagerItself.ResetAllConnects()
    for _, v in pairs(currentConnects) do if v.releasedCallback ~= nil then v.releasedCallback() end end
end)

game:GetService("RunService").Heartbeat:Connect(function(deltaTime)
    for _, v in pairs(currentConnects) do
        if v.heldDown then v.heldAccumulated += deltaTime end
        if v.heldAccumulated > v.holdDuration then v.callback() end
    end
end)

function ManagerItself.CreateConnection(control, owner, holdable, holdDuration, callback, releasedCallback): ControlConnection
    if ManagerItself.FindSameByInputKey(control) then return end

    local self = setmetatable({
        holdable = holdable,
        holdDuration = holdDuration or 0,

        heldAccumulated = 0,
        heldDown = false,

        owner = owner,

        callback = callback,
        releasedCallback = releasedCallback
    }, ManagerItself)
    currentConnects[control] = self

    return self
end

function ManagerItself.KillConnection(control)
    local connect = currentConnects[control]
    if connect then currentConnects[control] = nil end
end

function ManagerItself.FindSameByInputKey(compare)
    if currentConnects[compare] then return true else return false end
end

function ManagerItself.SetConnects(state: boolean)
    ManagerItself.ConnectsScrapped = state
    ManagerItself.ResetAllConnects()
end
function ManagerItself.ConnectTurn()
    ManagerItself.ConnectsScrapped = not ManagerItself.ConnectsScrapped
    ManagerItself.ResetAllConnects()
end

function ManagerItself.GetLocalControl(action)
    return ManagerItself.LocalKeys[action]
end

function ManagerItself.ResetAllConnects()
    for _, v in pairs(currentConnects) do
        v.heldDown = false
        v.heldAccumulated = 0
    end
end

function ManagerItself.ClearUpConnectsByOwner(Owner)
    for i, v in pairs(currentConnects) do if v.owner == Owner then currentConnects[i] = nil end end
end

function ManagerItself.ClearUpConnections()
    for i, _ in pairs(currentConnects) do currentConnects[i] = nil end
end

return ManagerItself