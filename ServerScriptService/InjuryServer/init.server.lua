local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)

local _walkState = require(sss.MovementServer.WalkStateManager)
local _module = require(script.InjuryModule)

local weapons = {"VelesPrecisionRifle"}

_binder.Subscribe("PainChangedOnLimb", function(player, limb, painDelta)
    local hum = limb.Parent.Humanoid
    hum.Health -= painDelta
end, true)