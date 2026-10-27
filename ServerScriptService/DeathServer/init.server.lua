local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")

local _walkState = require(rs.Handlers.WalkStateHandler)
--local _injuries = require(sss.InjuryServer.InjuryModule)

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _config = require(rs.ServerConfig)

local pickUpAble = { "WalkieTalkie", "Flashlight" }

local playerIndex = 0
pl.PlayerAdded:Connect(function(player)
	local data = script.PlayerData:Clone()
	data.Parent = player

	playerIndex += 1
	require(data).PlayerIndex = playerIndex

	local inputs = rs.Inputs:Clone()
	inputs.Parent = player
end)

local R6_PARTS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

local function isJoint(inst: Instance): boolean
	return inst:IsA("JointInstance") or inst:IsA("WeldConstraint")
end

local function applyBody(character: Model, rigName: string): boolean
	local rig = ss.Rigs:FindFirstChild(rigName)
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	humanoid:UnequipTools()

	local requiredNeck = humanoid.RequiresNeck
	humanoid.RequiresNeck = false

	local swaps: {[Instance]: BasePart} = {}
	for _, name in R6_PARTS do
		local old = character:FindFirstChild(name)
		local src = rig:FindFirstChild(name)
		if not (old and old:IsA("BasePart") and src and src:IsA("BasePart")) then continue end

		local new = src:Clone()

		for _, child in new:GetChildren() do
			if isJoint(child) then
				child:Destroy()
			end
		end

		for _, att in old:GetChildren() do
			if att:IsA("Attachment") and not new:FindFirstChild(att.Name) then
				att:Clone().Parent = new
			end
		end

		new.Anchored = false
		new.CFrame = old.CFrame
		swaps[old] = new
	end

	for _, new in swaps do
		new.Anchored = true
		new.CanCollide = false
		new.Parent = character
	end

	for _, inst in character:GetChildren() do
		if inst:IsA("CharacterMesh") then
			inst:Destroy()
		end
	end

	local mesh = rig:FindFirstChild("CharacterMesh")
	if mesh then mesh:Clone().Parent = character end

	local player = pl:GetPlayerFromCharacter(character)
	local ping = if player then player:GetNetworkPing() else 0
	task.wait(math.max(0.25, ping * 4))

	if not character.Parent or humanoid.Health <= 0 then
		for _, new in swaps do
			new:Destroy()
		end
		humanoid.RequiresNeck = requiredNeck
		return false
	end

	for old, new in swaps do
		new.CFrame = old.CFrame
	end

	local joints = {}
	for _, inst in character:GetDescendants() do
		if isJoint(inst) then
			table.insert(joints, inst)
		end
	end
	for _, joint in joints do
		local j = joint :: any
		if swaps[j.Part0] then j.Part0 = swaps[j.Part0] end
		if swaps[j.Part1] then j.Part1 = swaps[j.Part1] end

		local newParent = swaps[joint.Parent]
		if newParent then
			joint.Parent = newParent
		end
	end

	for old, new in swaps do
		new.Anchored = false
		old:Destroy()
	end

	task.delay(0.1, function()
		if humanoid.Parent then
			humanoid.RequiresNeck = requiredNeck
		end
	end)

	return true
end

local function prepareCharacter(player, data)
	player:LoadCharacterAsync()
	player.CharacterAppearanceLoaded:Wait()

	local inventoryData = player:FindFirstChild("InventoryData")
	if not inventoryData then
		inventoryData = sss.InventoryServer.InventoryData:Clone()
		inventoryData.Parent = player
	else
		require(inventoryData).HasFlashlight = true
		require(inventoryData).HasRadio = true
	end

	local sex = data.sex
	local character = player.Character

	require(player.PlayerData).CharacterGender = sex

	if true then return end

	applyBody(character, sex.. "Rig")

	local humanoid = character.Humanoid
	humanoid.WalkSpeed = 15

	if _walkState.SpeedDebuffs[player] then
		for i, _ in pairs(_walkState.SpeedDebuffs[player]) do
			_walkState.RemoveAdditionalSpeed(player, i)
		end
	end

	task.spawn(function()
		_walkState.PrepareRagdoll(player)
		print("Constructed ragdoll joints for ".. character.Name)
	end)

	task.spawn(function()
		--_injuries.newConsciousnessData(player, _config.DefaultMaxConsciousness, _config.ConsciousnessCritThreshold)
	end)

	local rig = ss.Rigs[require(player.PlayerData).CharacterGender.. "Rig"]:Clone()
	for _, v in ipairs(rig.Welds:GetChildren()) do
		local partToWeldToR = v.Weld.Value
		local partToWeldToC = character:FindFirstChild(partToWeldToR.Name)
		local motor6D = partToWeldToR:FindFirstChild(v.Name)
		local c0 = motor6D.C0
		local newCf = partToWeldToC.CFrame * c0

		if table.find(pickUpAble, v.Name) then
			local record = Instance.new("StringValue", v)
			record.Name = "OwnerUsername"
			record.Value = player.Name

			local brokenRecord = Instance.new("BoolValue", v)
			brokenRecord.Name = "IsBroken"
			brokenRecord.Value = false
		end

		motor6D:Destroy()
		v.CFrame = newCf

		local newMotor6D = Instance.new("Motor6D")
		newMotor6D.Name = v.Name
		newMotor6D.Part0 = partToWeldToC
		newMotor6D.Part1 = v
		newMotor6D.Parent = partToWeldToC

		newMotor6D.C0 = c0

		if v.Name == "Flashlight" or v.Name == "WalkieTalkie" then
			if v.Name == "Flashlight" then
				local flashData = sss.InventoryServer.FlashlightData:Clone()
				flashData.Parent = v

				v.LightsBlock.LightSurface.PlayerToHideFrom = player
				table.insert(require(sss.MapServer.ItemList).MovingLightSurfaces,
					{ v.LightsBlock.LightSurface, v.LightsBlock.Position, nil })
			end

			local gripMotor = rig["Right Arm"]:FindFirstChild(v.Name)
			local addGripMotor = rig["Left Arm"]:FindFirstChild(v.Name)

			local newGripMotor = Instance.new("Motor6D")
			newGripMotor.Enabled = false

			newGripMotor.Name = v.Name
			newGripMotor.Part0 = character["Right Arm"]
			newGripMotor.Part1 = v
			newGripMotor.Parent = character["Right Arm"]

			local additionalGripMotor = Instance.new("Motor6D")
			additionalGripMotor.Enabled = false

			additionalGripMotor.Name = v.Name
			additionalGripMotor.Part0 = character["Left Arm"]
			additionalGripMotor.Part1 = v
			additionalGripMotor.Parent = character["Left Arm"]

			newGripMotor.C0 = gripMotor.C0
			newGripMotor.C1 = gripMotor.C1

			additionalGripMotor.C0 = addGripMotor.C0
			additionalGripMotor.C1 = addGripMotor.C1
		end

		v.Parent = character
		v.Weld:Destroy()
	end

	rig:Destroy()
	humanoid.BreakJointsOnDeath = false

	_binder.tellSomethingBindable("CharacterSetup", player)
end

rs.RemoteEvents.Death.PleaseRespawnMe.OnServerEvent:Connect(function(player, sex)
	prepareCharacter(player, { sex = sex })
	repeat
		for _, v in ipairs(_checker.CurrentBlocks[player]) do
			_checker.RemoveBlock(player, v.identifier)
		end
		task.wait(0.1)
	until #_checker.CurrentBlocks[player] == 0
end)