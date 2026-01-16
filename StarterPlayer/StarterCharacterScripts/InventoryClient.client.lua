local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ls = game:GetService("Lighting")
local ts = game:GetService("TweenService")

local pl = pls.LocalPlayer

local _controls = require(pl.PlayerScripts.DeathClient.ControlsManager)

local _shake = require(rs.VisualEffects.CameraShake)
local _camera = require(pl.Character.MovementClient.CameraManager)

local _binder = require(rs.ValueBinder)
local _actions = require(rs.ActionChecker)

_controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", _controls.InputTypes["Began"])
_controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Began"])

local camera = workspace.CurrentCamera

local flashlightEffect = Instance.new("ColorCorrectionEffect", ls)
flashlightEffect.Name = "FlashlightCCEffect"
flashlightEffect.Enabled = true

_binder.Subscribe("AnimateFlashlight", function(flashlightMotorA, flashlightMotorB, limbMotorA, limbMotorB, flashlightDuration, limbDuration, crouchBinder)
	local startTime = os.clock()

	local ogFlashlightC1 = flashlightMotorB.C1
	local oldFlashlightC1 = flashlightMotorB.C1

	local ogLimbC1 = limbMotorB.C1
	local oldLimbBC1 = limbMotorB.C1

	local animatedLimbC1 = limbMotorB.C1

	local oldLimbC1 = limbMotorA.C1

	local conn
	conn = rns.RenderStepped:Connect(function()
		local tF = (os.clock() - startTime) / flashlightDuration
		local tL = (os.clock() - startTime) / limbDuration

		if os.clock() + 0.05 > startTime then
			local targetPart1 =
				flashlightMotorA.Part0.CFrame
				* flashlightMotorA.C0
				* flashlightMotorA.Transform
				* flashlightMotorA.C1:Inverse()

			local final =
				targetPart1:Inverse()
				* flashlightMotorB.Part0.CFrame
				* flashlightMotorB.C0
				* flashlightMotorB.Transform
			flashlightMotorB.C1 = oldFlashlightC1:Lerp(final, tL)
			oldFlashlightC1 = flashlightMotorB.C1
		end

		local delta = oldLimbC1:Inverse() * limbMotorA.C1
		local final = animatedLimbC1* delta

		animatedLimbC1 = oldLimbBC1:Lerp(final, tL)

		oldLimbBC1 = animatedLimbC1
		oldLimbC1 = limbMotorA.C1

		if crouchBinder.value and tL < 0.5 then
			local crouchAlpha = math.clamp((os.clock() - startTime) / limbDuration / 2, 0, 1)
			limbMotorB.C1 = animatedLimbC1 * CFrame.new(-0.65 * crouchAlpha, 0, 0)
		elseif crouchBinder.value and tL >= 0.5 then
			local crouchAlpha = math.clamp((startTime + limbDuration - os.clock()) / limbDuration / 2, 0, 1)
			limbMotorB.C1 = animatedLimbC1 * CFrame.new(-0.65 * crouchAlpha, 0, 0)
		else
			limbMotorB.C1 = animatedLimbC1
		end

		if tF >= 1 then
			ts:Create(flashlightMotorB, TweenInfo.new(0.4), { C1 = ogFlashlightC1 }):Play()
		end

		if tL >= 1 then
			ts:Create(limbMotorB, TweenInfo.new(0.4), { C1 = ogLimbC1 }):Play()
		end

		if tF >= 1 and tL >= 1 then conn:Disconnect() end
	end)
end)

_binder.Subscribe("FlashlightPulledOut", function()
	_controls.CreateConnection("DISCARD", "FLASHLIGHT", _controls.InputTypes["Began"])
    _controls.CreateConnection("THROW", "FLASHLIGHT", _controls.InputTypes["HoldRelease"], 0.4, function()
        if _actions.IsBlockedExceptBatch(nil, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end
		if not _actions.HasBlock(nil, "FlashlightPulledOut") then return end

		_actions.AddBlock(nil, "AimingAnimation", 0, "CLIENT", false)

		local startTime = tick()
		local duration = 0.4
		local appliedOffset = 0
		local connection
		connection = rns.Heartbeat:Connect(function()
			local elapsed = tick() - startTime
			local t = math.clamp(elapsed / duration, 0, 1)
			local targetOffset = math.lerp(0, 1, t)
			local deltaOffset = targetOffset - appliedOffset
			camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(deltaOffset), math.random(-0.5, 0.5), math.random(-0.5, 0.5))
			appliedOffset = targetOffset
			if t >= 1 then
				connection:Disconnect()
			end
		end)

		_camera.new(1.5, 0.3, TweenInfo.new(0.4)):Play()
    end)
end)

_binder.Subscribe("FlashlightPulledBack", function()
    _controls.ClearUpConnectsByOwner("FLASHLIGHT")

    _controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", _controls.InputTypes["Began"])
    _controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Began"])
end)

_binder.Subscribe("FlashlightThrownOut", function()
    _controls.ClearUpConnectsByOwner("FLASHLIGHT")

    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(2, 6, 0.1, 0.5, Vector3.new(0.2, 0.2, 0.2), Vector3.new(0.6, 1.5, 0.6))

	local startTime = tick()
	local duration = 0.15
	local appliedOffset = 0
	local connection
	connection = rns.Heartbeat:Connect(function()
		local elapsed = tick() - startTime
		local t = math.clamp(elapsed / duration, 0, 1)
		local targetOffset = math.lerp(0, -6, t)
		local deltaOffset = targetOffset - appliedOffset
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad(deltaOffset), math.random(-0.5, 0.5), math.random(-0.5, 0.5))
		appliedOffset = targetOffset
		if t >= 1 then
			connection:Disconnect()
		end
	end)

    _actions.RemoveBlock(nil, "AimingAnimation")

    ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
    { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
end)

_binder.Subscribe("FlashlightDiscarded", function()
	_controls.ClearUpConnectsByOwner("FLASHLIGHT")

    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	cs:Start()
	cs:ShakeOnce(1.2, 4, 0.1, 0.5, Vector3.new(0.1, 0.1, 0.1), Vector3.new(0.3, 1, 0.3))

	ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
    { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
end)

_binder.Subscribe("FlashlightToggled", function(value)
    if value then
        _actions.AddBlock(nil, "AimingAnimation", 0, "CLIENT", false)

        ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
        { Brightness = -0.01, Contrast = -2, TintColor = Color3.fromRGB(221, 221, 231) }):Play()
    else
        _actions.RemoveBlock(nil, "AimingAnimation")

        ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
        { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
    end
end)
