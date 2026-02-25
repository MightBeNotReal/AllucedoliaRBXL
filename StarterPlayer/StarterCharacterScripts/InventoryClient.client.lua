local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ls = game:GetService("Lighting")
local ts = game:GetService("TweenService")

local pl = pls.LocalPlayer

local _controls = require(pl.PlayerScripts.DeathClient.ControlsManager)

local _shake = require(rs.VisualEffects.CameraShake)
local _camera = require(pl.Character.MovementClient.CameraManager)

local _animation = require(rs.VisualEffects.AnimatingModule)
local _animList = require(rs.Animations)

local _binder = require(rs.ValueBinder)
local _actions = require(rs.ActionChecker)

local _thoughtPusher = require(pl.PlayerGui.ChatGUI.ChatManager.ThoughtsModule)
local _thoughts = require(pl.PlayerGui.ChatGUI.ChatManager.Thoughts)

local camera = workspace.CurrentCamera

local hrp = pl.Character:WaitForChild("HumanoidRootPart")

local curItem
local curAnim

local inventory = false
local inventoryIdle

local items = { "Flashlight", "WalkieTalkie" }
local itemInteractions = {
	["Flashlight"] = "FLASHLIGHT",
	["WalkieTalkie"] = "RADIO"
}

local thoughtOf = {}

local curOffset = Vector3.new()

local inventoryConnect
local interactionConnect

local invDebounce = os.clock()

_controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", _controls.InputTypes["Began"])
_controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Began"])

local inventoryInterests = {}

local invConnect
local function inventoryOut()
	if curAnim then curAnim:Stop(0.4, false) end
	if not inventory then return end

	inventory = false
	curItem = nil

	if inventoryIdle then inventoryIdle:Stop(0.6) end

	_camera.MaxRotationSpeed = math.rad(500)
	_camera.TurningAngle = 0.37
	_camera.AnimationTurningAngle = 1.4

	for _, v in ipairs(items) do
		local item = pl.Character:FindFirstChild(v)
		if not item then continue end

		local interest = item.InventoryInterest
		table.remove(inventoryInterests, table.find(inventoryInterests, interest))

		interest:Destroy()
	end

	local value = Instance.new("Vector3Value")
	value.Value = curOffset

	local tween = value:GetPropertyChangedSignal("Value"):Connect(function()
		curOffset = value.Value
	end)

	ts:Create(value, TweenInfo.new(0.8), { Value = Vector3.new() }):Play()
	task.delay(0.8, function() inventoryConnect:Disconnect() tween:Disconnect() value:Destroy() end)

	invConnect.heldDown = false
	invDebounce = os.clock() + 0.81

	interactionConnect:murder()
end

invConnect = _controls.CreateConnection("INVENTORY", "INVENTORY", _controls.InputTypes["Hold"], nil, function()
	if invDebounce > os.clock() then return end
	if _actions.IsBlockedExcept(nil, 2, "Crouching", false) then return end

	inventory = true

	_camera.MaxRotationSpeed = math.rad(340)
	_camera.TurningAngle = 1.4
	_camera.AnimationTurningAngle = 2

	for _, v in ipairs(items) do
		local item = pl.Character:FindFirstChild(v)
		if not item then continue end

		local inventoryInterest = Instance.new("Part")
		inventoryInterest.Transparency = 1
		inventoryInterest.CanCollide = false
		inventoryInterest.CanQuery = true
		inventoryInterest.CanTouch = false
		inventoryInterest.AudioCanCollide = false
		inventoryInterest.Size = item.Size + Vector3.new(0.2, 0.1, 0.2)
		inventoryInterest.Parent = item
		inventoryInterest.Position = item.Position + hrp.CFrame.LookVector * 0.4
		inventoryInterest.Name = "InventoryInterest"

		inventoryInterests[#inventoryInterests+1] = inventoryInterest

		local weld = Instance.new("WeldConstraint", inventoryInterest)
		weld.Part0 = item
		weld.Part1 = inventoryInterest
	end

	local params = RaycastParams.new()
	params.FilterDescendantsInstances = inventoryInterests
	params.FilterType = Enum.RaycastFilterType.Include

	inventoryConnect = rns.RenderStepped:Connect(function()
		local rootLook = hrp.CFrame.LookVector
		local camLook = camera.CFrame.LookVector

		rootLook = Vector3.new(rootLook.X, 0, rootLook.Z).Unit
		camLook = Vector3.new(camLook.X, 0, camLook.Z).Unit

		local downSide = camera.CFrame.LookVector.Y
		local sideAmount = rootLook:Cross(camLook).Y
		local offset = hrp.CFrame.RightVector * sideAmount * (downSide < -0.7 and downSide or 0)

		curOffset = curOffset:Lerp(offset, 0.1)
		camera.CFrame = camera.CFrame + curOffset

		if downSide < -0.7 then
			if not inventoryIdle and inventory then
				inventoryIdle = _animation.new(_animList.GetAnimation("InventoryIdle"), pl.Character.Humanoid.Animator,
					{ priority = Enum.AnimationPriority.Action3, looped = true })
				inventoryIdle:Play(0.5)
			end
		else
			if inventoryIdle then inventoryIdle:Stop(0.5) end
			inventoryIdle = nil
		end

		local raycast = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 10, params)
		if not raycast then return end

		if raycast.Distance > 5 then
			local control = _controls.FindConnect("INVENTORY", "INTERACT")
			if control then control:murder() end

			return
		end

		local potentialChar = raycast.Instance:FindFirstAncestorOfClass("Model")
		if potentialChar and potentialChar == pl.Character then
			local control = _controls.FindConnect("INVENTORY", "INTERACT")
			if control then control:murder() end

			if raycast.Instance.Parent.Name ~= curItem then
				curItem = raycast.Instance.Parent.Name

				if curAnim then curAnim:Stop(0.4, false) end
				curAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Interact"), pl.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						curAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Idle"),
							pl.Character.Humanoid.Animator, { priority = Enum.AnimationPriority.Action4, looped = true })
						curAnim:Play(0.25)
					end,
					priority = Enum.AnimationPriority.Action4
				})

				curAnim:Play(0.6)
			end

			if not table.find(thoughtOf, curItem) then
				local actualItem = curItem
				task.delay(math.random(1, 15) / 10, function()
					_thoughtPusher.new(_thoughts.getThought(actualItem.. "InventoryTip"), 1.5):play("JustThoughts")
				end)

				thoughtOf[#thoughtOf+1] = curItem
				task.delay(300, function() table.remove(thoughtOf, table.find(thoughtOf, actualItem)) end)
			end
		else
			if not _controls.FindConnect("INVENTORY", "INTERACT") then
				_controls.CreateConnection("INTERACT", "INVENTORY", _controls.InputTypes.Hold, 0, function()
					rs.RemoteEvents.Inventory.ItemPickUp:FireServer(raycast.Instance, true)
				end, function()
					rs.RemoteEvents.Inventory.ItemPickUp:FireServer(raycast.Instance, false)
				end)
			end
		end
	end)

	interactionConnect = _controls.CreateConnection("USE_ITEM", "INVENTORY", _controls.InputTypes.Began, 0, function()
		_controls.FindConnect("INVENTORY", "INVENTORY"):TriggerConnect("Triggered")

		local actualItem = curItem
		task.delay(0.2, function()
			_controls.FindConnect(itemInteractions[actualItem], itemInteractions[actualItem]):TriggerConnect("Triggered")
		end)

		inventoryOut()
	end)
end, inventoryOut)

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
		local final = animatedLimbC1 * delta

		animatedLimbC1 = oldLimbBC1:Lerp(final, tL)

		oldLimbBC1 = animatedLimbC1
		--oldLimbC1 = limbMotorA.C1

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

_binder.Subscribe("AnimatePickUp", function(flashlightMotorA, flashlightMotorB, duration)
	local startTime = os.clock()

	local ogItemC1 = flashlightMotorB.C1
	local oldItemC1 = flashlightMotorB.C1

	local conn
	conn = rns.RenderStepped:Connect(function()
		local t = (os.clock() - startTime) / duration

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
			flashlightMotorB.C1 = oldItemC1:Lerp(final, t)
			oldItemC1 = flashlightMotorB.C1
		end

		if t >= 1 then
			ts:Create(flashlightMotorB, TweenInfo.new(0.4), { C1 = ogItemC1 }):Play()
		end

		if t >= 1 then conn:Disconnect() end
	end)
end)

local mousefwConnect
local mousebwConnect

local wasAiming = false

_binder.Subscribe("FlashlightPulledOut", function()
	_controls.CreateConnection("INTERACT", "FLASHLIGHT", _controls.InputTypes["Hold"], 0, nil, function()
		if _actions.IsBlockedExceptBatch(nil, 2, {"FlashlightPulledOut", "TighteningFlashlight", "Crouching"}, false) then return end
		if not _actions.HasBlock(nil, "FlashlightPulledOut") or not _actions.HasBlock(nil, "TighteningFlashlight") then return end

		if wasAiming then
			_actions.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)
			wasAiming = false
		end

		if mousefwConnect then mousefwConnect:Disconnect() end
		if mousebwConnect then mousebwConnect:Disconnect() end
	end)
	_controls.CreateConnection("DISCARD", "FLASHLIGHT", _controls.InputTypes["Began"])
    _controls.CreateConnection("THROW", "FLASHLIGHT", _controls.InputTypes["HoldRelease"], 0.4, function()
        if _actions.IsBlockedExceptBatch(nil, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end
		if not _actions.HasBlock(nil, "FlashlightPulledOut") then return end

		_actions.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)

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

local mouse = pl:GetMouse()
local knobAnim

local function playKnobAnim(reverse)
	if not knobAnim then
		knobAnim = _animation.new(_animList.GetAnimation("FlashlightTightenActive"), pl.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function() knobAnim = nil end,
			priority = Enum.AnimationPriority.Action3
		})
		knobAnim:Play(0.24, nil, reverse)
	end
end

local currChange = 0

_binder.Subscribe("TightenFlashlight", function(change)
	if _actions.HasBlock(nil, "AimingAnimationRight") then
		_actions.RemoveBlock(nil, "AimingAnimationRight")
		wasAiming = true
	end

	currChange = change

	mousefwConnect = mouse.WheelForward:Connect(function()
		if currChange == 15 then return end
		currChange += 1

		rs.RemoteEvents.Inventory.FlashlightTightenInput:FireServer(currChange)

		playKnobAnim()
	end)

	mousebwConnect = mouse.WheelBackward:Connect(function()
		if currChange == -15 then return end
		currChange -= 1

		rs.RemoteEvents.Inventory.FlashlightTightenInput:FireServer(currChange)

		playKnobAnim(true)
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

    _actions.RemoveBlock(nil, "AimingAnimationRight")

    ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
    { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
end)

_binder.Subscribe("FlashlightDiscarded", function()
	_controls.ClearUpConnectsByOwner("FLASHLIGHT")

    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	if mousefwConnect then mousefwConnect:Disconnect() end
	if mousebwConnect then mousebwConnect:Disconnect() end

	cs:Start()
	cs:ShakeOnce(1.2, 4, 0.1, 0.5, Vector3.new(0.1, 0.1, 0.1), Vector3.new(0.3, 1, 0.3))

	ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
    { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
end)

_binder.Subscribe("FlashlightToggled", function(value)
    if value then
        _actions.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)

		_actions.AddBlock(nil, "AimingAnimationLeft", 0, "CLIENT", false)
		task.delay(0.4, function() _actions.RemoveBlock(nil, "AimingAnimationLeft") end)

        ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
        { Brightness = -0.04, Contrast = -4, TintColor = Color3.fromRGB(201, 211, 231) }):Play()
    else
        _actions.RemoveBlock(nil, "AimingAnimationRight")

        ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
        { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
    end
end)