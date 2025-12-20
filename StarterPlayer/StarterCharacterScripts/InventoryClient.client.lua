local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local pl = pls.LocalPlayer

local _controls = require(pl.PlayerScripts.DeathClient.ControlsManager)

local _binder = require(rs.ValueBinder)
local _actions = require(rs.ActionChecker)

_controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", false, 0)
_controls.CreateConnection("USE_ITEM", "FLASHLIGHT", false, 0)

_binder.Subscribe("FlashlightPulledOut", function()
    _controls.CreateConnection("THROW", "FLASHLIGHT", true, 0.8)
end)

_binder.Subscribe("FlashlightPulledBack", function()
    _controls.ClearUpConnectsByOwner("FLASHLIGHT")

    _controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", false, 0)
    _controls.CreateConnection("USE_ITEM", "FLASHLIGHT", false, 0)
end)

_binder.Subscribe("FlashlightToggled", function(value)
    if value then
        _actions.AddBlock(nil, "AimingAnimation")
    else

    end
end)
