local ManagerItself = {}
ManagerItself.__index = ManagerItself

local rs = game:GetService("ReplicatedStorage")
local uis = game:GetService("UserInputService")

local currentConnects = require(rs.WeLoveTableOptimisation).New()

export type ControlConnection = {
    animationdId: string,
    runEvent: number,

    speed: number,

    currentEvent: RBXScriptConnection,
    currentKeyEvent: RBXScriptConnection,
    
    targetKeyframe: string,

    animator: Animator,

    animInstance: Animation,
    animTrack: AnimationTrack,

    looped: boolean,
    eventCallbackLoop: boolean,
    pauseOnTrigger: boolean,

    responseEvent: RemoteEvent,
    callbackEvent: BindableEvent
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

function ManagerItself.CreateConnectionKeyboard(control): ControlConnection
    
end

function ManagerItself.CreateConnectionMouse(control): ControlConnection
    
end

function ManagerItself:Once()
    
end

function ManagerItself:Connect()
    
end

return ManagerItself