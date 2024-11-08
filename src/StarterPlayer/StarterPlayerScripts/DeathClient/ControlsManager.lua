local ManagerItself = {}
ManagerItself.__index = ManagerItself

local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")

local currentConnects = require(rs.WeLoveTableOptimisation).New()

export type ControlConnection = {
    control: IForgotTheClassName,

    override: boolean,

    holdable: boolean,
    holdInterval: 1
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

ManagerItself.UpdateControls = function(controls: {}) localKeys = controls end

ManagerItself.DefaultKeys = defaultKeys
ManagerItself.LocalKeys = localKeys

function ManagerItself.CreateConnectionKeyboard(control, override = false): ControlConnection
    
end

function ManagerItself.CreateConnectionMouse(control, override = false): ControlConnection
    
end

function ManagerItself:Once()
    
end

function ManagerItself:Connect()
    
end

return ManagerItself