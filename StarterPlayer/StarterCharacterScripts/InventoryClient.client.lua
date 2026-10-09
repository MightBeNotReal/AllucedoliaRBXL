local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sns = game:GetService("SoundService")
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

local _thoughtPusher = require(pl.PlayerGui:WaitForChild("ChatGUI").ChatManager.ThoughtsModule)
local _thoughts = require(pl.PlayerGui:WaitForChild("ChatGUI").ChatManager.Thoughts)

local _audio = require(pl.PlayerScripts.AudioClient.AudioHandler)

local camera = workspace.CurrentCamera

local hrp = pl.Character:WaitForChild("HumanoidRootPart")

local curItem
local curAnim
local curIdleAnim

local inventory = false
local inventoryIdle

local items = { "Flashlight", "WalkieTalkie", "VelesPrecisionRifle" }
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
_controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Hold"])

local inventoryInterests = {}
local deniedItems = {}

workspace.DroppedItems.ChildAdded:Connect(function(child)
	if table.find(items, child.Name) then
		local inventoryInterest = Instance.new("Part")
		inventoryInterest.Transparency = 1
		inventoryInterest.CanCollide = false
		inventoryInterest.CanQuery = true
		inventoryInterest.CanTouch = false
		inventoryInterest.AudioCanCollide = false
		inventoryInterest.Massless = true
		inventoryInterest.Size = child:IsA("Model") and child:GetExtentsSize() or child.Size + Vector3.new(0.2, 0.1, 0.2)
		inventoryInterest.Parent = child
		inventoryInterest.Position = child:IsA("Model") and child.PrimaryPart.Position or child.Position
		inventoryInterest.Name = "InventoryInterest"

		local weld = Instance.new("WeldConstraint", inventoryInterest)
		weld.Part0 = child:IsA("Model") and child.PrimaryPart or child
		weld.Part1 = inventoryInterest

		inventoryInterests[#inventoryInterests+1] = inventoryInterest
	end
end)

workspace.DroppedItems.ChildRemoved:Connect(function(child)
	local interest = child:FindFirstChild("InventoryInterest")
	if interest then
		table.remove(inventoryInterests, table.find(inventoryInterests, interest))
	end
end)

local dotStates = {
	"rbxassetid://94276874450718",
	"rbxassetid://119793428068797",
	"rbxassetid://98924375975929",
	"rbxassetid://119504306516264",
	"rbxassetid://106536041666974",
	"rbxassetid://110541755506283"
}

local pickUpState = "rbxassetid://114558176248293"
local questionState = "rbxassetid://106926959431908"
local exclamationState = "rbxassetid://112506709680554"

local currentInventoryCursor = "NONE"

local invConnect
local function inventoryOut()
	if curAnim then curAnim:Stop(0.4, false) end
	if curIdleAnim then curIdleAnim:Stop(0.4) end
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
		if not interest then return end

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

	currentInventoryCursor = "NONE"

	invConnect.heldDown = false
	invDebounce = os.clock() + 0.8

	interactionConnect:murder()

	local control = _controls.FindConnect("INVENTORY", "INTERACT")
	if control then control:murder() end
end

local cursorConnect
invConnect = _controls.CreateConnection("INVENTORY", "INVENTORY", _controls.InputTypes["Hold"], nil, function()
	if invDebounce > os.clock() then return end
	if _actions.IsBlockedExcept(nil, 2, "Crouching", false) then return end

	inventory = true
	currentInventoryCursor = "Dot"

	_camera.MaxRotationSpeed = math.rad(340)
	_camera.TurningAngle = 1.4
	_camera.AnimationTurningAngle = 2

	for _, v in ipairs(items) do
		local item = pl.Character:FindFirstChild(v)
		if not item then continue end

		local inventoryInterest = Instance.new("Part")
		inventoryInterest.CanCollide = false
		inventoryInterest.CanQuery = true
		inventoryInterest.CanTouch = false
		inventoryInterest.AudioCanCollide = false
		inventoryInterest.Massless = true
		inventoryInterest.Transparency = 1
		inventoryInterest.Size = item.Size + Vector3.new(0.2, 0.1, 0.2)
		inventoryInterest.Parent = item
		inventoryInterest.Position = item.Position + hrp.CFrame.LookVector * 0.3
		inventoryInterest.Name = "InventoryInterest"

		inventoryInterests[#inventoryInterests+1] = inventoryInterest

		local weld = Instance.new("WeldConstraint", inventoryInterest)
		weld.Part0 = item
		weld.Part1 = inventoryInterest
	end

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

		local params = RaycastParams.new()
		params.FilterDescendantsInstances = inventoryInterests
		params.FilterType = Enum.RaycastFilterType.Include

		local raycast = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 10, params)
		if not raycast then
			if curAnim then curAnim:Stop(0.4, false) end
			if curIdleAnim then curIdleAnim:Stop(0.5) end
			curItem = nil

			if currentInventoryCursor == "Question" then
				task.delay(2, function() if inventory then currentInventoryCursor = "Dot" end end)
			else cursorConnect = task.delay(0.3, function() if inventory then currentInventoryCursor = "Dot" end end) end
			return
		end

		if raycast.Distance > 4.2 then
			local control = _controls.FindConnect("INVENTORY", "INTERACT")
			if control then
				_camera.MaxRotationSpeed = math.rad(340)
				_camera.TurningAngle = 1.4
				_camera.AnimationTurningAngle = 2

				cursorConnect = task.delay(0.3, function() if inventory then currentInventoryCursor = "Dot" end end)
				task.delay(0.3, function() control:murder() end)
			end

			return
		end

		local potentialChar = raycast.Instance.Parent:FindFirstAncestorOfClass("Model")
		if potentialChar and potentialChar == pl.Character then
			if _controls.FindConnect("INVENTORY", "INTERACT") then return end

			if raycast.Instance.Parent and raycast.Instance.Parent.Name ~= curItem then
				curItem = raycast.Instance.Parent.Name

				if curAnim then curAnim:Stop(0.6, false) end
				if curIdleAnim then curIdleAnim:Stop(0.6) end

				curAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Interact"), pl.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						curIdleAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Idle"),
							pl.Character.Humanoid.Animator, { priority = Enum.AnimationPriority.Action4, looped = true })
						curIdleAnim:Play(0.25)
					end,
					priority = Enum.AnimationPriority.Action4
				})

				curAnim:Play(0.6)
			end

			if curItem ~= nil and not table.find(thoughtOf, curItem) then
				currentInventoryCursor = "Question"

				local actualItem = curItem
				task.delay(math.random(1, 15) / 10, function()
					task.delay(1.8, function() if inventory then currentInventoryCursor = "Dot" end end)
					_thoughtPusher.new(_thoughts.getThought(actualItem.. "InventoryTip"), 1.5, 1.5):play("JustThoughts")
				end)

				thoughtOf[#thoughtOf+1] = curItem
				task.delay(300, function() table.remove(thoughtOf, table.find(thoughtOf, actualItem)) end)
			end
		else
			local part = raycast.Instance.Parent:IsA("Model") and raycast.Instance.Parent.PrimaryPart or raycast.Instance.Parent
			if (part.Position - pl.Character.Head.Position).Magnitude > 5 then return end

			if curAnim then curAnim:Stop(0.4, false) end
			if curIdleAnim then curIdleAnim:Stop(0.5) end
			curItem = nil

			if cursorConnect then task.cancel(cursorConnect) end
			currentInventoryCursor = "PickUp"

			if not _controls.FindConnect("INVENTORY", "INTERACT") then
				local instance = raycast.Instance
				local instanceParent = raycast.Instance.Parent
				_controls.CreateConnection("INTERACT", "INVENTORY", _controls.InputTypes.Hold, 0, function()
					if pl.Character:FindFirstChild(instanceParent.Name) then
						local message = "IHaveOne".. instanceParent.Name.. "Already"
						if instanceParent.OwnerUsername.Value == pl.Name and math.random() >= 0.1 then
							message = "IHaveOne".. instanceParent.Name.. "SelfAlready" end

						_thoughtPusher.new(_thoughts.getThought(message), 2, 2):play("JustThoughts", nil, 12, "Vanish")

						table.remove(inventoryInterests, inventoryInterests[table.find(inventoryInterests, instance)])
						deniedItems[#deniedItems+1] = instance

						return
					end

					if instanceParent:FindFirstChild("IsBroken") and instanceParent.IsBroken.Value then
						local message = "Dropped".. instanceParent.Name.. "Broken"
						if instanceParent.OwnerUsername.Value == pl.Name then message = "Dropped".. instanceParent.Name.. "SelfBroken" end

						_thoughtPusher.new(_thoughts.getThought(message), 1.4, 2):play("Alert", nil, 12, math.random() >= 0.04 and "Vanish" or "LetMeForget")

						table.remove(inventoryInterests, inventoryInterests[table.find(inventoryInterests, instance)])
						instance:Destroy()

						return
					end

					_camera.MaxRotationSpeed = math.rad(500)
					_camera.TurningAngle = 0.1
					_camera.AnimationTurningAngle = 0.1

					local size = instance.Size
					instance.Size = Vector3.new(size.X * 2, size.Y * 2, size.Z * 2)

					local weld = instance:FindFirstChildWhichIsA("WeldConstraint", true)
					if weld then weld.Part0 = nil end

					instance.Anchored = true

					rs.RemoteEvents.Inventory.ItemPickUp:FireServer(instanceParent, true)
				end, function()
					if inventory then
						_camera.MaxRotationSpeed = math.rad(340)
						_camera.TurningAngle = 1.4
						_camera.AnimationTurningAngle = 2
					else
						_camera.MaxRotationSpeed = math.rad(500)
						_camera.TurningAngle = 0.37
						_camera.AnimationTurningAngle = 1.4
					end

					local size = instance.Size
					instance.Size = Vector3.new(size.X / 2, size.Y / 2, size.Z / 2)

					instance.Anchored = false
					instance.CFrame = instanceParent:IsA("Model") and instanceParent.PrimaryPart.CFrame or instanceParent.CFrame

					local weld = instance:FindFirstChildWhichIsA("WeldConstraint", true)
					if weld then weld.Part0 = instanceParent:IsA("Model") and instanceParent.PrimaryPart or instanceParent end

					rs.RemoteEvents.Inventory.ItemPickUp:FireServer(instanceParent, false)
				end)
			end
		end
	end)

	interactionConnect = _controls.CreateConnection("USE_ITEM", "INVENTORY", _controls.InputTypes.Began, 0, function()
		if not curItem then return end
		_controls.FindConnect("INVENTORY", "INVENTORY"):TriggerConnect("Triggered")

		local actualItem = curItem
		task.delay(0.2, function()
			local interact = _controls.FindConnect(itemInteractions[actualItem], itemInteractions[actualItem])
			if interact then interact:TriggerConnect("Triggered") end
		end)

		currentInventoryCursor = "NONE"
		if cursorConnect then task.cancel(cursorConnect) end

		inventoryOut()
	end)
end, function() inventoryOut() end)

_binder.Subscribe("RollingOntoTheBack", function(state)
	if state then
		task.wait(0.9)
		currentInventoryCursor = "Dot"

		task.wait(0.2)
		inventory = true

		for _, v in ipairs(items) do
			local item = pl.Character:FindFirstChild(v)
			if not item then continue end

			local inventoryInterest = Instance.new("Part")
			inventoryInterest.CanCollide = false
			inventoryInterest.CanQuery = true
			inventoryInterest.CanTouch = false
			inventoryInterest.AudioCanCollide = false
			inventoryInterest.Massless = true
			inventoryInterest.Transparency = 1
			inventoryInterest.Size = item.Size + Vector3.new(0.2, 0.1, 0.2)
			inventoryInterest.Parent = item
			inventoryInterest.Position = item.Position + hrp.CFrame.LookVector * 0.3
			inventoryInterest.Name = "InventoryInterest"

			inventoryInterests[#inventoryInterests+1] = inventoryInterest

			local weld = Instance.new("WeldConstraint", inventoryInterest)
			weld.Part0 = item
			weld.Part1 = inventoryInterest
		end

		inventoryConnect = rns.RenderStepped:Connect(function()
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = inventoryInterests
			params.FilterType = Enum.RaycastFilterType.Include

			local raycast = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 10, params)
			if not raycast then
				if curAnim then curAnim:Stop(0.4, false) end
				if curIdleAnim then curIdleAnim:Stop(0.5) end
				curItem = nil

				if currentInventoryCursor == "Question" then
					task.delay(2, function() if inventory then currentInventoryCursor = "Dot" end end)
				else cursorConnect = task.delay(0.3, function() if inventory then currentInventoryCursor = "Dot" end end) end
				return
			end

			if raycast.Distance > 4.2 then
				local control = _controls.FindConnect("INVENTORY", "INTERACT")
				if control then
					cursorConnect = task.delay(0.3, function() if inventory then currentInventoryCursor = "Dot" end end)
					task.delay(0.3, function() control:murder() end)
				end

				return
			end

			local potentialChar = raycast.Instance.Parent:FindFirstAncestorOfClass("Model")
			if potentialChar and potentialChar == pl.Character then
				if _controls.FindConnect("INVENTORY", "INTERACT") then return end

				if raycast.Instance.Parent and raycast.Instance.Parent.Name ~= curItem then
					curItem = raycast.Instance.Parent.Name

					if curAnim then curAnim:Stop(0.6, false) end
					if curIdleAnim then curIdleAnim:Stop(0.6) end

					curAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Interact"), pl.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							curIdleAnim = _animation.new(_animList.GetAnimation("Inventory".. curItem.. "Idle"),
								pl.Character.Humanoid.Animator, { priority = Enum.AnimationPriority.Action4, looped = true })
							curIdleAnim:Play(0.25)
						end,
						priority = Enum.AnimationPriority.Action4
					})

					curAnim:Play(0.6)
				end

				if curItem ~= nil and not table.find(thoughtOf, curItem) then
					currentInventoryCursor = "Question"

					local actualItem = curItem
					task.delay(math.random(1, 15) / 10, function()
						task.delay(1.8, function() if inventory then currentInventoryCursor = "Dot" end end)
						_thoughtPusher.new(_thoughts.getThought(actualItem.. "InventoryTip"), 1.5, 1.5):play("JustThoughts")
					end)

					thoughtOf[#thoughtOf+1] = curItem
					task.delay(300, function() table.remove(thoughtOf, table.find(thoughtOf, actualItem)) end)
				end
			end
		end)

		interactionConnect = _controls.CreateConnection("USE_ITEM", "INVENTORY", _controls.InputTypes.Began, 0, function()
			if not curItem then return end
			_controls.FindConnect("INVENTORY", "INVENTORY"):TriggerConnect("Triggered")

			local actualItem = curItem
			task.delay(0.2, function()
				print(actualItem)
				local interact = _controls.FindConnect(itemInteractions[actualItem], itemInteractions[actualItem])
				if interact then interact:TriggerConnect("Triggered") end
			end)

			currentInventoryCursor = "NONE"
			if cursorConnect then task.cancel(cursorConnect) end

			inventoryOut()
		end)
	else
		if curAnim then curAnim:Stop(0.4, false) end
		if curIdleAnim then curIdleAnim:Stop(0.4) end

		inventory = false
		curItem = nil

		if inventoryIdle then inventoryIdle:Stop(0.6) end

		for _, v in ipairs(items) do
			local item = pl.Character:FindFirstChild(v)
			if not item then continue end

			local interest = item.InventoryInterest
			if not interest then return end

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

		currentInventoryCursor = "NONE"

		invConnect.heldDown = false
		invDebounce = os.clock() + 0.8

		interactionConnect:murder()

		local control = _controls.FindConnect("INVENTORY", "INTERACT")
		if control then control:murder() end
	end
end)

local flashlightEffect = Instance.new("ColorCorrectionEffect", ls)
flashlightEffect.Name = "FlashlightCCEffect"
flashlightEffect.Enabled = true

local rightShoulderThis = pl.Character.Torso:WaitForChild("Right Shoulder")
local baseRightShoulder = rightShoulderThis.C1

local leftShoulderThis = pl.Character.Torso:WaitForChild("Left Shoulder")
local baseLeftShoulder = leftShoulderThis.C1

_binder.Subscribe("AnimateFlashlight", function(
	flashlightMotorA, flashlightMotorB, limbMotorToPoint, flashlightDuration, limbDuration, crouched, limbDelay, pickUp)

	local limbStart = os.clock()
	local flashStart = limbDelay and os.clock() + limbDelay or os.clock()

	local ogFlashlightC1 = flashlightMotorB.C1

	flashlightMotorA.Part1 = flashlightMotorB.Part1
	flashlightMotorA.Enabled = false
	flashlightMotorB.Enabled = true

	local lastLimbC1 = limbMotorToPoint.C1
	local currentAdd = Vector3.new(0, 0, 0)

	local conn
	conn = rns.RenderStepped:Connect(function(dt)
		local tF = math.clamp((os.clock() - flashStart) / flashlightDuration, 0, 1)
		local tL = math.clamp((os.clock() - limbStart) / limbDuration, 0, 1)

		if not flashlightMotorB.Enabled then
			ts:Create(limbMotorToPoint, TweenInfo.new(0.4), {
				C1 = limbMotorToPoint.Name == "Right Shoulder" and baseRightShoulder or baseLeftShoulder }):Play()
			ts:Create(flashlightMotorB, TweenInfo.new(0.4), { C1 = ogFlashlightC1 }):Play()
			conn:Disconnect()

			return
		end

		if tL <= 1 then
			local flashlightPos = flashlightMotorB.Part1.Position

			local shoulderWorld =
				limbMotorToPoint.Part0.CFrame
				* limbMotorToPoint.C0
				* limbMotorToPoint.C1:Inverse()

			local add = Vector3.new(0, 0, 0)
			if crouched then
				add = Vector3.new(-0.6, 0, 1.2)
				if pickUp then add = Vector3.new(-0.5, 0, 0.4) end
			end

			local shoulderWorldPos = shoulderWorld.Position
			local lookCF = CFrame.lookAt(shoulderWorldPos, flashlightPos)

			local distance = (flashlightPos - shoulderWorldPos).Magnitude * 0.5
			local extendedCF = lookCF + Vector3.new((flashlightPos - shoulderWorldPos) * distance)

			local alpha = 1 - math.exp(-1 * dt)
			local newC1 =
				lastLimbC1:Lerp(extendedCF:Inverse()
				* limbMotorToPoint.Part0.CFrame
				* limbMotorToPoint.C0, alpha)

			currentAdd = currentAdd:Lerp(add, math.clamp(tL * 1.5, 0, 1))
			limbMotorToPoint.C1 = newC1 + currentAdd
			lastLimbC1 = newC1
		end

		if tF ~= 0 and tF <= 1 then
			local worldPart1 =
				flashlightMotorA.Part0.CFrame
				* flashlightMotorA.C0
				* flashlightMotorA.Transform
				* flashlightMotorA.C1:Inverse()

			local targetC1 =
				worldPart1:Inverse()
				* flashlightMotorB.Part0.CFrame
				* flashlightMotorB.C0
				* flashlightMotorB.Transform

			flashlightMotorB.C1 = flashlightMotorB.C1:Lerp(targetC1, tF)
		end

		if tF >= 1 then
			task.spawn(function()
				flashlightMotorB.Enabled = false
				if flashlightMotorB.Part0.Name == "Right Leg" or flashlightMotorB.Part0.Name == "Torso" then rns.Stepped:Wait() end
				flashlightMotorA.Enabled = true
			end)

			ts:Create(flashlightMotorB, TweenInfo.new(0.4), { C1 = ogFlashlightC1 }):Play()
		end

		if tL >= 1 then
			ts:Create(limbMotorToPoint, TweenInfo.new(0.4), {
				C1 = limbMotorToPoint.Name == "Right Shoulder" and baseRightShoulder or baseLeftShoulder }):Play()
		end

		if tF >= 1 and tL >= 1 then conn:Disconnect() end
	end)
end)

_binder.Subscribe("AnimatePickUp", function(part1, goalTransform, motor, rightShoulder, duration)
	local startTime = os.clock()

	local startingCFrame = part1.CFrame
	local startingPos = startingCFrame.Position

	local oldC0 = motor.C0

	motor.Part1 = part1
	motor.Enabled = true

	local conn;
	conn = rns.RenderStepped:Connect(function(dt)
		local t = math.clamp((os.clock() - startTime) / duration, 0, 1)
		local qT = 1 - (1 - t) * (1 - t)

		if not motor.Enabled then
			ts:Create(rightShoulder, TweenInfo.new(0.4), { C1 = baseRightShoulder }):Play()
			ts:Create(motor, TweenInfo.new(0.4), { C0 = oldC0 }):Play()

			conn:Disconnect()
			return
		end

		local startC0 = motor.Part0.CFrame:Inverse() * startingCFrame * motor.Transform:Inverse()
		local finalC0 = motor.Part0.CFrame:Inverse() * part1.CFrame * goalTransform:Inverse()
		motor.C0 = startC0:Lerp(finalC0, qT)

		local shoulderWorldPos =
			rightShoulder.Part0.CFrame
			* rightShoulder.C0
			* rightShoulder.C1:Inverse()

		local lookCF = CFrame.lookAt(shoulderWorldPos.Position, startingPos)

		local newC1 =
			(rightShoulder.Part0.CFrame * rightShoulder.C0):Inverse() * lookCF

		local alpha = 1 - math.exp(-1 * dt)
		rightShoulder.C1 = rightShoulder.C1:Lerp(newC1, alpha)

		if t >= 1 then
			ts:Create(rightShoulder, TweenInfo.new(0.4), { C1 = baseRightShoulder }):Play()
			ts:Create(motor, TweenInfo.new(0.4), { C0 = oldC0 }):Play()

			conn:Disconnect()
		end
	end)
end)

_binder.Subscribe("KillMotors", function(motors)
	for _, v in ipairs(motors) do
		v.Part1 = nil
		v.Enabled = false
	end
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
			_actions.AddBlock(nil, "BodyAim", 0, "CLIENT", false)
			wasAiming = false
		end

		if mousefwConnect then mousefwConnect:Disconnect() end
		if mousebwConnect then mousebwConnect:Disconnect() end
	end)

	_controls.CreateConnection("DISCARD", "FLASHLIGHT", _controls.InputTypes["Began"])
    _controls.CreateConnection("THROW", "FLASHLIGHT", _controls.InputTypes["HoldRelease"], 0.4, function()
		task.delay(_binder.ClientDelays, function()
			if _actions.IsBlockedExceptBatch(nil, 2, {"FlashlightPulledOut", "Crouching"}, false) then return end
			if not _actions.HasBlock(nil, "FlashlightPulledOut") then return end

			_actions.AddBlock(nil, "AimingAnimationRight", 0, "CLIENT", false)
			_actions.AddBlock(nil, "BodyAim", 0, "CLIENT", false)

			local startTime = tick()
			local duration = 1.2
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

			_camera.new(1.5, 0.8, TweenInfo.new(0.8)):Play()
		end)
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
    _controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Hold"])
end)

_binder.Subscribe("FlashlightThrownOut", function(flashlight, throwStrength)
    _controls.ClearUpConnectsByOwner("FLASHLIGHT")

	local char = pl.Character

	char["Right Leg"].Flashlight.Part1 = nil
	char["Right Leg"].Flashlight.Enabled = false
	char["Right Arm"].Flashlight.Part1 = nil
	char["Right Arm"].Flashlight.Enabled = false
	char["Left Arm"].Flashlight.Part1 = nil
	char["Left Arm"].Flashlight.Enabled = false
	flashlight.LightsBlock.LightSurface.PlayerToHideFrom = nil

	if throwStrength >= 0.38 then
		flashlight:ApplyImpulse(
			((pl.Character.HumanoidRootPart.CFrame.LookVector * 150 * throwStrength)
			+ Vector3.new(0, 80 * throwStrength, 0)) * 5)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.UpVector * 200)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.RightVector * 77)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.LookVector * 77)
	else
		flashlight:ApplyImpulse(
			((pl.Character.HumanoidRootPart.CFrame.LookVector * 90 * throwStrength)
			+ Vector3.new(0, 40 * throwStrength, 0)) * 2)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.UpVector * 77)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.RightVector * 77)
		flashlight:ApplyAngularImpulse(flashlight.CFrame.LookVector * 77)
	end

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
	_actions.RemoveBlock(nil, "BodyAim")

    ts:Create(flashlightEffect, TweenInfo.new(20, Enum.EasingStyle.Quad),
    { Brightness = 0, Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
end)

_binder.Subscribe("FlashlightDiscarded", function(flashlight)
	_controls.ClearUpConnectsByOwner("FLASHLIGHT")

	local char = pl.Character

	char["Right Leg"].Flashlight.Part1 = nil
	char["Right Leg"].Flashlight.Enabled = false
	char["Right Arm"].Flashlight.Part1 = nil
	char["Right Arm"].Flashlight.Enabled = false
	char["Left Arm"].Flashlight.Part1 = nil
	char["Left Arm"].Flashlight.Enabled = false
	flashlight.LightsBlock.LightSurface.PlayerToHideFrom = nil

	flashlight:ApplyImpulse(char.HumanoidRootPart.CFrame.LookVector * -20 + Vector3.new(0, 10, 0))

    local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	if mousefwConnect then mousefwConnect:Disconnect() end
	if mousebwConnect then mousebwConnect:Disconnect() end

	cs:Start()
	cs:ShakeOnce(1.2, 4, 0.1, 0.5, Vector3.new(0.1, 0.1, 0.1), Vector3.new(0.3, 1, 0.3))

	_actions.RemoveBlock(nil, "AimingAnimationRight")
	_actions.RemoveBlock(nil, "BodyAim")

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

_binder.Subscribe("FlashlightPickedUp", function()
	_controls.CreateConnection("FLASHLIGHT", "FLASHLIGHT", _controls.InputTypes["Began"])
	_controls.CreateConnection("USE_ITEM", "FLASHLIGHT", _controls.InputTypes["Hold"])
end)

pl.Character.ChildRemoved:Connect(function(child)
	if table.find(itemInteractions, child.Name) then
		for i, v in ipairs(deniedItems) do
			if v.Name == child.Name then
				inventoryInterests[#inventoryInterests+1] = v
				deniedItems[i] = nil
			end
		end
	end
end)

local function isOnScreen(object)
	local isObfuscated = #camera:GetPartsObscuringTarget({object.Position},
		{ object, pl.Character, camera.ContrastPart, table.unpack(workspace.Sparkles:GetChildren()) }) == 0
	local _, onScreen = camera:WorldToScreenPoint(object.Position)
	return onScreen and isObfuscated
end

local heartbeatSound = _audio.new(rs.Sounds.Injuries.Heartbeat, 0.34)
local soundsConnect = nil

local affectedSounds = {}

local function concussThisGuy()
	local explosionBlur = Instance.new("BlurEffect", ls)
	explosionBlur.Name = "ExplosionBlur"
	explosionBlur.Size = 2
	explosionBlur.Enabled = true

	local explosionBloom = Instance.new("BloomEffect", ls)
	explosionBloom.Name = "ExplosionBloom"
	explosionBloom.Intensity = 1.2
	explosionBloom.Size = 0.5
	explosionBloom.Threshold = 1

	ts:Create(explosionBlur, TweenInfo.new(0.8), { Size = 12 }):Play()
	task.delay(1.8, function()
		ts:Create(explosionBlur, TweenInfo.new(16), { Size = 0 }):Play()
		ts:Create(explosionBloom, TweenInfo.new(16), { Intensity = 0, Size = 0 }):Play()
		task.wait(16)
		explosionBlur:Destroy()
		explosionBloom:Destroy()
	end)

	local tinnitusSetIn = rs.Sounds.Ambient.TinnitusSetIn:Clone()
	tinnitusSetIn.Parent = pl.Character.Head

	tinnitusSetIn.Volume = 0
	tinnitusSetIn:Play()

	ts:Create(sns.Effects, TweenInfo.new(1.2), { Volume = 0.1 }):Play()
	ts:Create(tinnitusSetIn, TweenInfo.new(0.6), { Volume = 0.4 }):Play()

	task.delay(0.2, function()
		for _, v in ipairs(workspace:GetDescendants()) do
			if not v:IsA("Sound") then continue end
			if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

			local effect = Instance.new("CompressorSoundEffect", v)
			effect.Name = "ExhaustionCompression"
			effect.Attack = 0
			effect.GainMakeup = 0
			effect.Priority = 10
			effect.Release = 0
			effect.Threshold = 0

			ts:Create(effect, TweenInfo.new(1.6), {
				Attack = 0.24,
				GainMakeup = -7,
				Release = 0.2,
				Threshold = -27
			}):Play()

			affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
		end

		soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
			if not child:IsA("Sound") then return end

			local effect = Instance.new("CompressorSoundEffect", child)
			effect.Name = "ExplosionCompression"
			effect.Attack = 0.24
			effect.GainMakeup = -7
			effect.Priority = 10
			effect.Release = 0.2
			effect.Threshold = -27

			affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
		end)

		heartbeatSound:Play(pl.Character.Head, 2.4)
	end)

	local sfx = rs.Sounds.Ambient.TinnitusShort:Clone()
	sfx.Parent = pl.Character.Head

	task.delay(7, function()
		sfx.Volume = 0
		sfx:Play()

		ts:Create(sfx, TweenInfo.new(0.6), { Volume = 0.35 }):Play()
		task.delay(2.5, function()
			ts:Create(tinnitusSetIn, TweenInfo.new(1.5), { Volume = 0 }):Play()
		end)
		task.delay(9, function()
			ts:Create(sfx, TweenInfo.new(1.5), { Volume = 0 }):Play()
			ts:Create(sns.Effects, TweenInfo.new(2), { Volume = 0.5 }):Play()

			soundsConnect:Disconnect()

			for sound, connect in pairs(affectedSounds) do
				if connect then connect:Disconnect() end

				local effect = sound:FindFirstChild("ExplosionCompression")
				if not effect then
					affectedSounds[sound] = nil
					continue
				end

				ts:Create(effect, TweenInfo.new(1.8), {
					Attack = 0,
					GainMakeup = 0,
					Release = 0,
					Threshold = 0
				}):Play()

				task.delay(1.8, function()
					effect:Destroy()
					affectedSounds[sound] = nil
				end)
			end

			heartbeatSound:Pause(8)
		end)
	end)

	tinnitusSetIn.Played:Once(function() tinnitusSetIn:Destroy() end)
	sfx.Played:Once(function() sfx:Destroy() end)
end

_binder.Subscribe("FlashlightExplosion", function(theCulprit, severity)
	if severity == "Major" then
		local explosionBlur = Instance.new("BlurEffect", ls)
		explosionBlur.Name = "ExplosionBlur"
		explosionBlur.Size = 4
		explosionBlur.Enabled = true

		local explosionBloom = Instance.new("BloomEffect", ls)
		explosionBloom.Name = "ExplosionBloom"
		explosionBloom.Intensity = 1.2
		explosionBloom.Size = 0.5
		explosionBloom.Threshold = 1

		ts:Create(explosionBlur, TweenInfo.new(0.8), { Size = 12 }):Play()
		task.delay(2.7, function()
			ts:Create(explosionBlur, TweenInfo.new(30), { Size = 0 }):Play()
			ts:Create(explosionBloom, TweenInfo.new(30), { Intensity = 0, Size = 0 }):Play()
			task.wait(30)
			explosionBlur:Destroy()
			explosionBloom:Destroy()
		end)

		local tinnitusSetIn = rs.Sounds.Ambient.TinnitusSetIn:Clone()
		tinnitusSetIn.Parent = pl.Character.Head

		tinnitusSetIn.Volume = 0
		tinnitusSetIn:Play()

		ts:Create(sns.Effects, TweenInfo.new(1.2), { Volume = 0.02 }):Play()
		ts:Create(tinnitusSetIn, TweenInfo.new(0.6), { Volume = 0.4 }):Play()

		task.delay(0.2, function()
			for _, v in ipairs(workspace:GetDescendants()) do
				if not v:IsA("Sound") then continue end
				if v:FindFirstChild("ExhaustionCompression") then v.ExhaustionCompression:Destroy() end

				local effect = Instance.new("CompressorSoundEffect", v)
				effect.Name = "ExhaustionCompression"
				effect.Attack = 0
				effect.GainMakeup = 0
				effect.Priority = 10
				effect.Release = 0
				effect.Threshold = 0

				ts:Create(effect, TweenInfo.new(1.6), {
					Attack = 0.24,
					GainMakeup = -7,
					Release = 0.2,
					Threshold = -27
				}):Play()

				affectedSounds[v] = v.Destroying:Once(function() affectedSounds[v] = nil end)
			end

			soundsConnect = workspace.DescendantAdded:Connect(function(child: Sound)
				if not child:IsA("Sound") then return end

				local effect = Instance.new("CompressorSoundEffect", child)
				effect.Name = "ExplosionCompression"
				effect.Attack = 0.5
				effect.GainMakeup = -7
				effect.Priority = 10
				effect.Release = 0.2
				effect.Threshold = -12

				affectedSounds[child] = child.Destroying:Once(function() affectedSounds[child] = nil end)
			end)

			heartbeatSound:Play(pl.Character.Head, 2.4)
		end)

		local sfx = rs.Sounds.Ambient.TinnitusShort:Clone()
		sfx.Parent = pl.Character.Head

		task.delay(7, function()
			sfx.Volume = 0
			sfx:Play()

			ts:Create(sfx, TweenInfo.new(0.6), { Volume = 0.35 }):Play()
			task.delay(2.5, function()
				ts:Create(tinnitusSetIn, TweenInfo.new(1.5), { Volume = 0 }):Play()
			end)

			task.wait(2.5)

			local anotherTinnitus = rs.Sounds.Ambient.Tinnitus:Clone()
			anotherTinnitus.Parent = pl.Character.Head

			anotherTinnitus.Volume = 0
			ts:Create(anotherTinnitus, TweenInfo.new(2), { Volume = 0.4 }):Play()

			anotherTinnitus:Play()

			task.delay(16, function()
				ts:Create(anotherTinnitus, TweenInfo.new(4), { Volume = 0 }):Play()
				task.wait(4)
				anotherTinnitus:Destroy()
			end)

			task.wait(2.8)
			while anotherTinnitus.Playing do
				if anotherTinnitus.TimePosition >= anotherTinnitus.TimeLength - 4 then break end
				local curVolume = anotherTinnitus.Volume
				local targetVolume = math.random(20, 60) / 100

				local time = math.abs(targetVolume - curVolume) * 5

				ts:Create(anotherTinnitus, TweenInfo.new(time), { Volume = targetVolume }):Play()
				task.wait(math.random(500, 1200) / 1000)
			end
		end)

		task.delay(25, function()
			task.delay(4.5, function()
				ts:Create(sfx, TweenInfo.new(1.5), { Volume = 0 }):Play()
				ts:Create(sns.Effects, TweenInfo.new(2), { Volume = 0.5 }):Play()

				soundsConnect:Disconnect()

				for sound, connect in pairs(affectedSounds) do
					if connect then connect:Disconnect() end

					local effect = sound:FindFirstChild("ExplosionCompression")
					if not effect then
						affectedSounds[sound] = nil
						continue
					end

					ts:Create(effect, TweenInfo.new(1.8), {
						Attack = 0,
						GainMakeup = 0,
						Release = 0,
						Threshold = 0
					}):Play()

					task.delay(1.8, function()
						effect:Destroy()
						affectedSounds[sound] = nil
					end)
				end

				heartbeatSound:Pause(8)
			end)
		end)

		tinnitusSetIn.Played:Once(function() tinnitusSetIn:Destroy() end)
		sfx.Played:Once(function() sfx:Destroy() end)

		_camera.AllowBaseCameraMovement = false
		_camera.AllowCharacterMovement = false
		_camera.AnimationTurningAngle = 500
		_camera.TurningAngle = 500
		_camera.TakeOwnership("ConcussionAnimation")
		_camera.MaxRotationSpeed = math.rad(60)
		camera.CameraType = Enum.CameraType.Scriptable

		local relation = pl.Character.Head.CFrame:ToObjectSpace(camera.CFrame)
		rns:BindToRenderStep("ConcussionCameraAnimation", Enum.RenderPriority.Camera.Value, function()
			camera.CFrame = camera.CFrame:Lerp(pl.Character.Head.CFrame:ToWorldSpace(relation), 0.25)
		end)

		task.delay(4.2, function()
			_camera.AnimationTurningAngle = 1.4
			_camera.TurningAngle = 0.37
			_camera.MaxRotationSpeed = math.rad(500)
			_camera.GiveUpOwnership(camera.CFrame)

			rns:UnbindFromRenderStep("ConcussionCameraAnimation")
		end)

		local anotherShakeInst = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		anotherShakeInst:Start()
		anotherShakeInst:ShakeOnce(5, 10, 0, 0.75, Vector3.new(0.25, 0.25, 0.25), Vector3.new(1, 1, 4))
	elseif severity == "Minor" then
		if not isOnScreen(theCulprit) then return end

		concussThisGuy()

		local blindedAnimation;
		blindedAnimation = _animation.new(_animList.GetAnimation("Blinded"), pl.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				_actions.RemoveBlock(pl, "AimingAnimationLeft")

				task.wait(2)
				blindedAnimation = nil
			end,
			priority = Enum.AnimationPriority.Action3
		})

		local shakeInst = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		shakeInst:Start()
		shakeInst:ShakeOnce(1, 0.25, 0.2, 1.8, Vector3.new(0, 0, 0), Vector3.new(2, 1, 1))

		local anotherShakeInst = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)

		anotherShakeInst:Start()
		anotherShakeInst:ShakeOnce(5, 10, 0, 1.5, Vector3.new(0.25, 0.25, 0.25), Vector3.new(1, 1, 4))

		blindedAnimation:Play(0.45)
		_actions.AddBlock(pl, "AimingAnimationLeft", 0, "CLIENT", false)
	end
end)

local currentVaultIdle = nil
_binder.Subscribe("Vaulting", function()
    if not _actions.HasBlock(nil, "FlashlightPulledOut") then return end
    currentVaultIdle = _animation.new(_animList.GetAnimation("FlashlightVaultIdle"), pl.Character.Humanoid.Animator, {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.8)
end)

_binder.Subscribe("VaultOver", function()
    task.wait(1.4)
    if currentVaultIdle then currentVaultIdle:Stop(0.6) end
end)

_binder.Subscribe("RunVaultConfirmed", function(animName)
    if table.find(animName, "RollOver") then return end
   	if not _actions.HasBlock(nil, "FlashlightPulledOut") then return end

    currentVaultIdle = _animation.new(_animList.GetAnimation("FlashlightVaultIdle"), pl.Character.Humanoid.Animator {
        looped = true,
        priority = Enum.AnimationPriority.Action3
    })
    currentVaultIdle:Play(0.4)
end)

_binder.Subscribe("RunVaultOver", function()
    task.wait(0.4)
    if currentVaultIdle then currentVaultIdle:Stop(0.3) end
end)

local cursor = pl.PlayerGui.MouseGUI.DotCursor

local dotUpdateTime = 0.27
local accumulatedDotUpdateTime = 0

local dotStateIndex = 1
local lastCursorState = "NONE"
local cursorStateChangedAt = os.clock()

rns.RenderStepped:Connect(function(deltaTimeRender)
	if currentInventoryCursor == "NONE" then
		accumulatedDotUpdateTime = 0
		dotStateIndex = 1

		for _, v in ipairs(cursor:GetChildren()) do
			ts:Create(v, TweenInfo.new(1.2, Enum.EasingStyle.Linear), { ImageTransparency = 1 }):Play()
			task.delay(1.2, function() v:Destroy() end)
		end

		cursorStateChangedAt = os.clock()
		lastCursorState = "NONE"

		return
	end

	if currentInventoryCursor ~= lastCursorState then
		for _, v in ipairs(cursor:GetChildren()) do
			ts:Create(v, TweenInfo.new(1.2, Enum.EasingStyle.Linear), { ImageTransparency = 1 }):Play()
			task.delay(1.2, function() v:Destroy() end)
		end

		if currentInventoryCursor == "Dot" then
			for i = 1, #dotStates do
				local image = Instance.new("ImageLabel")
				image.Size = UDim2.fromScale(1, 1)
				image.ImageTransparency = 1
				image.BackgroundTransparency = 1
				image.Image = dotStates[i]
				image.Size = UDim2.fromScale(0.5, 0.5)
				image.AnchorPoint = Vector2.new(0.5, 0.5)
				image.Position = UDim2.fromScale(0.5, 0.5)
				image.ImageColor3 = Color3.fromRGB(7, 7, 7)
				image.Name = i
				image.ResampleMode = Enum.ResamplerMode.Default

				image.Parent = cursor
			end
		elseif currentInventoryCursor == "PickUp" then
			local image = Instance.new("ImageLabel")
			image.Size = UDim2.fromScale(1, 1)
			image.BackgroundTransparency = 1
			image.ImageTransparency = 1
			image.Image = pickUpState
			image.Position = UDim2.fromScale(0, -0.2)
			image.Name = "PickUp"
			image.ImageColor3 = Color3.fromRGB(7, 7, 7)
			image.ResampleMode = Enum.ResamplerMode.Pixelated

			image.Parent = cursor
			ts:Create(image, TweenInfo.new(0.9), { ImageTransparency = 0.2, Position = UDim2.fromScale(0, 0) }):Play()
		elseif currentInventoryCursor == "Question" then
			local image = Instance.new("ImageLabel")
			image.Size = UDim2.fromScale(1, 1)
			image.BackgroundTransparency = 1
			image.ImageTransparency = 1
			image.Image = questionState
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.Size = UDim2.fromScale(0.7, 0.7)
			image.Position = UDim2.fromScale(0.5, -0.5)
			image.Rotation = math.random(-24, 24)
			image.Name = "Question"
			image.ImageColor3 = Color3.fromRGB(7, 7, 7)
			image.ResampleMode = Enum.ResamplerMode.Pixelated

			image.Parent = cursor
			ts:Create(image, TweenInfo.new(1.5), { ImageTransparency = 0.35, Position = UDim2.fromScale(0.5, 0.2), Rotation = 0 }):Play()
		elseif currentInventoryCursor == "Exclamation" then
			local image = Instance.new("ImageLabel")
			image.Size = UDim2.fromScale(1, 1)
			image.BackgroundTransparency = 1
			image.ImageTransparency = 1
			image.Image = exclamationState
			image.AnchorPoint = Vector2.new(0.5, 0.5)
			image.Size = UDim2.fromScale(0.7, 0.7)
			image.Position = UDim2.fromScale(0.3, -0.4)
			image.Rotation = math.random(-24, 24)
			image.Name = "Exclamation"
			image.ImageColor3 = Color3.fromRGB(7, 7, 7)
			image.ResampleMode = Enum.ResamplerMode.Pixelated

			image.Parent = cursor
			ts:Create(image, TweenInfo.new(1.5), { ImageTransparency = 0.35, Position = UDim2.fromScale(0.3, 0.3), Rotation = 0 }):Play()
		end

		lastCursorState = currentInventoryCursor
		cursorStateChangedAt = os.clock()
	end

	if currentInventoryCursor == "Dot" then
		accumulatedDotUpdateTime += deltaTimeRender
		if accumulatedDotUpdateTime >= dotUpdateTime then
			accumulatedDotUpdateTime -= dotUpdateTime

			ts:Create(cursor[dotStateIndex], TweenInfo.new(dotUpdateTime), { ImageTransparency = 1 }):Play()

			dotStateIndex = math.random(1, #dotStates)

			ts:Create(cursor[dotStateIndex], TweenInfo.new(dotUpdateTime), { ImageTransparency = 0.5 }):Play()
		end
	else
		dotStateIndex = 1
		accumulatedDotUpdateTime = 0
	end

	if cursorStateChangedAt + 1.5 < os.clock() then
		for _, v in ipairs(cursor:GetChildren()) do
			if currentInventoryCursor == "Dot" then
				local names = { "1", "2", "3", "4", "5", "6"}
				if table.find(names, v.Name) then
					ts:Create(v, TweenInfo.new(2), {
						Position = UDim2.fromScale(0.5 + math.random(-10, 10) / 1000, 0.5 + math.random(-10, 10) / 1000),
						Rotation = math.random(-10, 10)
					}):Play()
				end
			else
				if currentInventoryCursor ~= v.Name then continue end

				local position = UDim2.fromScale(math.random(-10, 10) / 1000, math.random(-10, 10) / 1000)
				if v.Name == "Question" or v.Name == "Exclamation" then
					position = UDim2.fromScale(0.5 + math.random(-40, 40) / 1000, 0.5 + math.random(-40, 40) / 1000)
				end

				ts:Create(v, TweenInfo.new(2), {
					Position = position,
					Rotation = math.random(-20, 20),
					ImageTransparency = math.random(0, 25) / 100,
				}):Play()
			end
		end
	end

end)