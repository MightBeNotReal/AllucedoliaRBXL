local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local ts = game:GetService("TweenService")
local is = game:GetService("InsertService")
local ps = game:GetService("PhysicsService")

local _mobState = require(script.MobStateHandler)
local _walkState = require(script.WalkStateManager)

local _animations = require(rs.VisualEffects.AnimatingModule)

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)
local _animList = require(rs.Animations)

local _audio = require(sss.AudioEngine)

local serverConfig = require(sss.ServerConfig)

local fakePlayerParts = {}
local playerForgivenessBuffer = {}

local latestCframes = {}
local latestWalkspeeds = {}
local latestMoveDirs = {}
local lastTimeReplicated = {}

local peopleHoldingTheirSprintButton = {}

local movementReplicator = rs.RemoteEvents.Movement.MovementReplicator

local precachedJointsPerCharacter = {}
local scuffTimeLimits = {}

local scuffsByMaterial = {
    ["Brick"] = "Metal",
    ["Cobblestone"] = "Metal",
    ["Concrete"] = "Metal",
    ["Corroded Metal"] = "Metal",
    ["Diamond"] = "Metal",
    ["Fabric"] = "Metal",
    ["Foil"] = "Metal",
    ["Granite"] = "Metal",
    ["Grass"] = "Metal",
    ["Ice"] = "Metal",
    ["Marble"] = "Metal",
    ["Metal"] = "Metal",
    ["Pebble"] = "Metal",
    ["Sand"] = "Metal",
    ["Splash"] = "Metal",
    ["Tile"] = "Metal",
    ["Wood"] = "Metal",
    ["WoodPlanks"] = "Metal"
}

local maxAccessSizes = serverConfig.AccessoriesMaxSize
pl.PlayerAdded:Connect(function(player)
	precachedJointsPerCharacter[player] = {}
	scuffTimeLimits[player] = os.clock() + 0.2

	peopleHoldingTheirSprintButton[player] = false
	playerForgivenessBuffer[player] = 20

	lastTimeReplicated[player] = tick()
	latestWalkspeeds[player] = 16
	latestMoveDirs[player] = Vector3.new()

	player.CharacterAppearanceLoaded:Connect(function(character)
		for _, v in pairs(character:GetDescendants()) do
			if v:IsA("BasePart") then v.EnableFluidForces = false v:AddTag("Character") end
			if v:IsA("Accessory") then
				local part = v.Handle

				task.spawn(function()
					local partToCheck = is:CreateMeshPartAsync(part:FindFirstChildOfClass("SpecialMesh").MeshId,
					Enum.CollisionFidelity.PreciseConvexDecomposition, Enum.RenderFidelity.Performance)
					local size = partToCheck.MeshSize

					if size.X > maxAccessSizes.X
					or size.Y > maxAccessSizes.Y
					or size.Z > maxAccessSizes.Z then
						warn(v.Name.. " hasn't passed size checks, removing")
						v:Destroy()
					else
						v.Handle.CanQuery = false
						v.Handle.CanCollide = false
						v.Handle.CanTouch = false
					end

					partToCheck:Destroy()
				end)
			end
		end

		task.spawn(function()
			local thisCache = precachedJointsPerCharacter[player]
			thisCache["C0"] = character:FindFirstChild("Neck", true)
			thisCache["lhC0"] = character:FindFirstChild("Left Hip", true)
			thisCache["rhC0"] = character:FindFirstChild("Right Hip", true)
			thisCache["lC0"] = character:FindFirstChild("Left Shoulder", true)
			thisCache["rC0"] = character:FindFirstChild("Right Shoulder", true)
			thisCache["wtC0"] = character.Torso:WaitForChild("WalkieTalkie")
		end)

		local hum: Humanoid = character.Humanoid
		local hrp: BasePart = character.HumanoidRootPart

		hrp.CanQuery = false
		hrp.CanCollide = false
		hrp.CanTouch = false

		local playerToPlayerHitbox = Instance.new("Part")
		playerToPlayerHitbox.CollisionGroup = "Character"
		playerToPlayerHitbox.Size = Vector3.new(4.5, 4.5, 2)
		playerToPlayerHitbox.CanQuery = false
		playerToPlayerHitbox.CanTouch = false
		playerToPlayerHitbox.AudioCanCollide = false
		playerToPlayerHitbox.Transparency = 1
		playerToPlayerHitbox.Anchored = true
		playerToPlayerHitbox.Name = player.Name.. "CharacterBox"
		playerToPlayerHitbox.Parent = character

		fakePlayerParts[player] = playerToPlayerHitbox

		local changeConnect;
		local sideChangeConnect;
		local backwardsChangeConnect;
		local fellDownConnect;

		local sideDebuffTweenValue = Instance.new("NumberValue")
		sideDebuffTweenValue.Value = 0

		local backwardsDebuffTween = Instance.new("NumberValue")
		backwardsDebuffTween.Value = 0

		local walkSpeedTweenValue = Instance.new("NumberValue")
		walkSpeedTweenValue.Value = 0

		local fellDownTweenValue = Instance.new("NumberValue")
		fellDownTweenValue.Value = 0

		local lastDir = 0
		local movDirConnect;
		movDirConnect = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
			local backDir = hrp.CFrame:VectorToObjectSpace(hum.MoveDirection)

			local movingX = false
			local backwards = false

			local walkData = _walkState.GetWalkStateData(player)
			if backDir.Z > 0.67 then
				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				movingX = true
				backwards = true

				local debuff = -5
				if walkData.BodyState == "Crouched" then
					debuff = -2.5
				elseif walkData.BodyState == "Prone" then
					debuff = -3
				end

				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
				ts:Create(backwardsDebuffTween, TweenInfo.new(1.2), { Value = debuff }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == debuff then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			else
				if backDir.Z < -0.67 then movingX = true end

				if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
				ts:Create(backwardsDebuffTween, TweenInfo.new(2.4), { Value = 0 }):Play()

				backwardsChangeConnect = backwardsDebuffTween:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "MovingBackwards", backwardsDebuffTween.Value)
					if backwardsDebuffTween.Value == 0 then
						backwardsChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "MovingBackwards")
					end
				end)
			end

			local sideDebuff = -6
			if walkData.bodyState == "Standing" then
				if backwards then sideDebuff = -2 end
			elseif walkData.bodyState == "Crouched" then
				sideDebuff = -2.5
			else
				sideDebuff = -3
			end

			local sideDir = hum.MoveDirection:Dot(hrp.CFrame.RightVector)
			if sideDir > 0.5 or sideDir < -0.5 then
				if walkData.BodyState == "Prone" and movingX then
					_walkState.ChangeAdditionalSpeed(player, "CantDiagonalProne", -10)
				else _walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne") end

				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(0.65), { Value = sideDebuff }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == sideDebuff then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			else
				_walkState.RemoveAdditionalSpeed(player, "CantDiagonalProne")

				if sideChangeConnect then sideChangeConnect:Disconnect() end
				ts:Create(sideDebuffTweenValue, TweenInfo.new(1.2), { Value = 0 }):Play()

				sideChangeConnect = sideDebuffTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "SideMovement", sideDebuffTweenValue.Value)
					if sideDebuffTweenValue.Value == 0 then
						sideChangeConnect:Disconnect()
						_walkState.RemoveAdditionalSpeed(player, "SideMovement")
					end
				end)
			end

			local dir = hum.MoveDirection:Dot(hrp.CFrame.LookVector)
			local diff = lastDir - dir

			lastDir = dir
			if math.abs(diff) > 0.06 then
				_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")

				local change = math.clamp(60 / hum.WalkSpeed, 2, 4)

				_walkState.ChangeAdditionalSpeed(player, "RapidTurn", -change)
				walkSpeedTweenValue.Value = -change

				if os.clock() >= scuffTimeLimits[player] then
					local loudnessMultiplier = 1

					local state = _walkState.GetWalkStateData(player)
					if state.BodyState == "Crouched" then
						loudnessMultiplier = 0.4
					elseif state.BodyState == "Prone" then
						loudnessMultiplier = 0.25
					end

					local material = scuffsByMaterial[hum.FloorMaterial.Name]
					if material then
						_audio.playOnce(rs.Sounds.Movement.FootstepScuffs, material.. "Scuff", character.HumanoidRootPart, 0.12 * loudnessMultiplier)
					end
					_audio.playOnce(rs.Sounds.Movement, "RapidTurn", character.HumanoidRootPart, 0.27 * loudnessMultiplier)

					scuffTimeLimits[player] = os.clock() + 0.4
				end

				ts:Create(walkSpeedTweenValue, TweenInfo.new(change / 2), { Value = 0 }):Play()

				changeConnect = walkSpeedTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
					_walkState.ChangeAdditionalSpeed(player, "RapidTurn", walkSpeedTweenValue.Value)
					if walkSpeedTweenValue.Value == 0 then
						changeConnect:Disconnect()
						walkSpeedTweenValue:Destroy()

						_walkState.RemoveAdditionalSpeed(player, "RapidTurn")
					end
				end)
			end
		end)

		local stateChangedConnect;
		local lastPosition = hrp.Position;

		local ihatecheaters;
		local ragdollConnect;
		local lastFreeFallCF;
		stateChangedConnect = hum.StateChanged:Connect(function(old, new)
			if new == Enum.HumanoidStateType.Freefall then
				lastFreeFallCF = hrp.CFrame
				ragdollConnect = task.spawn(function()
					task.wait(0.8)
					print("Ragdolling ".. player.Name.. " for freefalling for 0.8 seconds")

					_walkState.Ragdoll(player, character, 0, Vector3.new(math.random(-100, 100), -100, math.random(-100, 100)))

					local floorConnect;
					local checkStart;
					floorConnect = rns.Heartbeat:Connect(function()
						local params = RaycastParams.new()
						params.RespectCanCollide = true
						params.FilterDescendantsInstances = {character}
						params.FilterType = Enum.RaycastFilterType.Exclude

						local raycast = workspace:Raycast(character.Torso.Position, hrp.CFrame.UpVector * -5, params)
						if not raycast then return end

						if (raycast.Position - character.Torso.Position).Magnitude < 0.7 then
							if not checkStart then checkStart = os.clock() end
							if os.clock() > checkStart + 0.4 then
								_walkState.Unragdoll(player, 0.2)
								floorConnect:Disconnect()
							end
						else
							checkStart = nil
						end
					end)
				end)

				ihatecheaters = task.spawn(function()
					task.wait(serverConfig.FreeFallTimeLimit)
					warn(player.Name.. " exceeded the time limit for freefalling. sorry bud")

					hrp:SetNetworkOwner(nil)
					character:PivotTo(lastFreeFallCF)
				end)
			end

			if old == Enum.HumanoidStateType.Freefall then
				task.cancel(ihatecheaters)
				task.cancel(ragdollConnect)

				if _checker.HasBlock(player, "RAGDOLLED") then _walkState.Unragdoll(player, 0.4) end

				local curPosition = hrp.Position
				local diff = (curPosition - lastPosition).Magnitude

				if diff > 2.4 then
					_audio.playOnce(rs.Sounds.Movement, "FallDown", hrp, 1.2)
					task.delay(0.4, function()
						_audio.playOnce(rs.Sounds.Movement, "Movement", hrp, 0.7)
					end)

					if _walkState.IsRunning(player) then
						_walkState.UpdateRunningState(player)
						_walkState.AddDebounce(player, 2)
					end

					_binder.tellSomething("FellDown", player)

					_walkState.ChangeAdditionalSpeed(player, "FellDown", -6)
					fellDownTweenValue.Value = -6

					ts:Create(fellDownTweenValue, TweenInfo.new(2), { Value = 0 }):Play()

					fellDownConnect = fellDownTweenValue:GetPropertyChangedSignal("Value"):Connect(function()
						_walkState.ChangeAdditionalSpeed(player, "FellDown", fellDownTweenValue.Value)
						if fellDownTweenValue.Value == 0 then
							fellDownConnect:Disconnect()
							fellDownTweenValue:Destroy()

							_walkState.RemoveAdditionalSpeed(player, "FellDown")
						end
					end)
				end
			else
				lastPosition = hrp.Position
			end
		end)

		local theInevitable;
		local charDestroyal;
		charDestroyal = character.Destroying:Once(function()
			fakePlayerParts[player]:Destroy()
			fakePlayerParts[player] = nil

			movDirConnect:Disconnect()
			stateChangedConnect:Disconnect()
			theInevitable:Disconnect()

			sideDebuffTweenValue:Destroy()
			walkSpeedTweenValue:Destroy()
			backwardsDebuffTween:Destroy()
			fellDownTweenValue:Destroy()

			if changeConnect then changeConnect:Disconnect() end
			if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
			if sideChangeConnect then sideChangeConnect:Disconnect() end
			if fellDownConnect then fellDownConnect:Disconnect() end
		end)

		theInevitable = hum.Died:Once(function()
			fakePlayerParts[player]:Destroy()
			fakePlayerParts[player] = nil

			charDestroyal:Disconnect()
			movDirConnect:Disconnect()
			stateChangedConnect:Disconnect()

			sideDebuffTweenValue:Destroy()
			walkSpeedTweenValue:Destroy()
			backwardsDebuffTween:Destroy()
			fellDownTweenValue:Destroy()

			if changeConnect then changeConnect:Disconnect() end
			if backwardsChangeConnect then backwardsChangeConnect:Disconnect() end
			if sideChangeConnect then sideChangeConnect:Disconnect() end
			if fellDownConnect then fellDownConnect:Disconnect() end
		end)
	end)
end)

pl.PlayerRemoving:Connect(function(player)
	precachedJointsPerCharacter[player] = nil
	scuffTimeLimits[player] = nil

	if fakePlayerParts[player] then fakePlayerParts[player]:Destroy() end
	fakePlayerParts[player] = nil

	playerForgivenessBuffer[player] = nil

	latestCframes[player] = nil
	lastTimeReplicated[player] = nil
	latestWalkspeeds[player] = nil
	latestMoveDirs[player] = nil
end)

local playerForgivenessAmount = serverConfig.PlayerForgivenessAmount
local walkSpeedForgiveness = serverConfig.WalkSpeedDiffForgiveness

local clientsListening = {}
_binder.Subscribe("ClientListening", function(player)
	if not table.find(clientsListening, player) then table.insert(clientsListening, player) end
end)
_binder.Subscribe("Death", function(dead)
	if dead:IsA("Player") then table.remove(clientsListening, table.find(clientsListening, dead)) end
end, true)

rns.Heartbeat:Connect(function(deltaTime)
	for rplayer: Player, part: Part in pairs(fakePlayerParts) do
		local latestCframe: CFrame = latestCframes[rplayer]
		if not latestCframe then continue end

		if not rplayer.Character then continue end
		local scaler = math.clamp(deltaTime, 0, 1)

		local curWalkspeed = rplayer.Character.Humanoid.WalkSpeed
		local lastWalkspeed = latestWalkspeeds[rplayer]

		local walkspeedDiff = math.abs(lastWalkspeed - curWalkspeed)
		latestWalkspeeds[rplayer] = curWalkspeed

		local moveDirection = rplayer.Character.Humanoid.MoveDirection
		local lerpedPos = part.CFrame:Lerp(latestCframe, scaler).Position

		local assumedMoveDir = latestMoveDirs[rplayer]:Lerp(moveDirection, scaler)
		latestMoveDirs[rplayer] = assumedMoveDir

		lerpedPos = lerpedPos + assumedMoveDir * (_binder.ClientDelays[rplayer] / 2000 * curWalkspeed)

		local finalCFrame = CFrame.new(lerpedPos) * (latestCframe - latestCframe.Position)

		local hrp = rplayer.Character.HumanoidRootPart
		if tick() - lastTimeReplicated[rplayer] > 0.5 then
			hrp.Anchored = false
			hrp:SetNetworkOwner(nil)

			playerForgivenessBuffer[rplayer] = 0.9
		else
			if not hrp.Anchored and hrp:GetNetworkOwner() ~= rplayer then
				finalCFrame = latestCframe
				hrp.CFrame = latestCframe

				hrp:SetNetworkOwner(rplayer)
			end

			local diff = 0
			if rplayer.Character.Humanoid:GetState() == Enum.HumanoidStateType.Freefall then
				diff = (Vector3.new(latestCframe.Position.X, 0, latestCframe.Position.Z)
				- Vector3.new(finalCFrame.Position.X, 0, finalCFrame.Position.Z)).Magnitude
				/ rplayer.Character.Humanoid.WalkSpeed
			else
				diff = (latestCframe.Position - finalCFrame.Position).Magnitude / rplayer.Character.Humanoid.WalkSpeed
			end

			if diff > playerForgivenessAmount + walkspeedDiff * walkSpeedForgiveness then
				playerForgivenessBuffer[rplayer] = math.clamp(playerForgivenessBuffer[rplayer] - diff - playerForgivenessAmount, -0.2, 0.9)
			elseif diff >= 0.02 and diff <= playerForgivenessAmount then
				playerForgivenessBuffer[rplayer] = math.clamp(playerForgivenessBuffer[rplayer] + playerForgivenessAmount - diff, -0.2, 0.9)
			end

			if playerForgivenessBuffer[rplayer] < 0 then
				--warn(rplayer.Name.. " has exceeded the forgiveness buffer. No replication punishment authorised.")
			end
		end

		part.CFrame = finalCFrame
		for _, v in ipairs(clientsListening) do
			movementReplicator:FireClient(v, rplayer, finalCFrame)
		end
	end
end)

movementReplicator.OnServerEvent:Connect(function(playerReplicated, data)
	local cframe
	if typeof(data) == "CFrame" then
		cframe = data
	else
		local position = data.position
		local yaw = data.yaw
		cframe = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
	end

	if not latestCframes[playerReplicated] then
		latestCframes[playerReplicated] = cframe
		return
	end

	latestCframes[playerReplicated] = cframe
	lastTimeReplicated[playerReplicated] = tick()
end)

rs.RemoteEvents.Movement.CharacterAnimationRequest.OnServerEvent:Connect(function(player, values)
	if not player.Character then return end

	local playerCache = precachedJointsPerCharacter[player]
	for i, v in pairs(values) do
		ts:Create(playerCache[i], TweenInfo.new(0.13), { C0 = v }):Play()
	end
end)

local peopleWhoDontWantToAutorun = {} -- TODO: support for disabling autorun
_binder.Subscribe("IsRunning", function(value, self)
	if not value then
		if peopleWhoDontWantToAutorun[self.playerFilter[1]] then return end
		for _ = 1, 7 do
			task.wait(0.2)

			if _walkState.IsRunning(self.playerFilter[1]) then break end
			local thePersonNotRunning = self.playerFilter[1]

			local humanoid = thePersonNotRunning.Character.Humanoid
			if peopleHoldingTheirSprintButton[thePersonNotRunning] then
				if _checker.IsBlockedExceptBatch(thePersonNotRunning, 3, {}, false) then continue end

				if humanoid.MoveDirection.Magnitude <= 0 or
					humanoid.MoveDirection:Dot(thePersonNotRunning.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 then continue end
				if _mobState.Stamina(thePersonNotRunning) <= _walkState.LATE_EXHAUSTION_THRESHOLD then continue end

				_walkState.UpdateRunningState(thePersonNotRunning)
			end
		end
	end
end)

local vaultParams = RaycastParams.new()
vaultParams.RespectCanCollide = true
vaultParams.FilterType = Enum.RaycastFilterType.Exclude

local function GetVaultDistance(char: Part, exclude: Model, distanceToVault: number)
	vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons}

	local distance = 0
	local start = 0
	local heightDiff = 0

	local raycast = workspace:Blockcast(char.CFrame + Vector3.new(0, 1.2, 0), Vector3.new(2, 2, 2), char.CFrame.LookVector * 12, vaultParams)
	if raycast and (char.Position - raycast.Position).Magnitude <= 2 then return {"TooHigh"}
	else
		repeat
			distance += 0.05

			local vaultCheckpos = char.Position + Vector3.new(0, 0.5, 0) + char.CFrame.LookVector * (distance - start)
			local vaultRaycast = workspace:Raycast(vaultCheckpos, char.CFrame.UpVector * -100, vaultParams)

			if vaultRaycast then
				local height = (vaultCheckpos - vaultRaycast.Position).Magnitude
				if distance < 2.05 then
					if height > 1.4 then
						if distance > 2 then return {"NoReach"} end
					else
						start = 2 - distance
						distance = 2
					end
				else
					if heightDiff == 0 then heightDiff = 0.235 - height end
					if height > 1.4 then return {"LowThreshold", start, distance, heightDiff} end
				end
			else return {"FarTooFar"} end
		until distance > distanceToVault
		return {"VaultOnto", start, distance, heightDiff}
	end
end

local function GetVaultSide(char: Part, exclude)
	vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, exclude}

	local left = false
	local right = false

	local leftRaycast =
		workspace:Blockcast(char.CFrame + char.CFrame.RightVector * -2.5, Vector3.new(2, 2, 2), char.CFrame.LookVector * 4, vaultParams)
	if leftRaycast and ((char.CFrame + char.CFrame.RightVector * -2.5).Position - leftRaycast.Position).Magnitude <= 4 then left = true end
	local rightRaycast =
		workspace:Blockcast(char.CFrame + char.CFrame.RightVector * 2.5, Vector3.new(2, 2, 2), char.CFrame.LookVector * 4, vaultParams)
	if rightRaycast and ((char.CFrame + char.CFrame.RightVector * 2.5).Position - rightRaycast.Position).Magnitude <= 4 then right = true end

	if left and right then
		return math.random() >= 0.5 and "Right" or "Left"
	else
		return left and "Left" or "Right"
	end
end

local function breakRunVault(player, reason)
	_binder.tellSomething("RunVaultBroken", player, reason)
end

local idleAnims = {}
local lastBackSides = {}

local function RollOnTheBack(player, side)
	if _checker.IsBlockedExceptBatch(player, 2, {"Prone", "OnTheBack"}, false) then return end
	if not _checker.HasBlock(player, "Prone") then return end

	if _checker.HasBlock(player, "OnTheBack") then
		_checker.AddBlock(player, "RollingOntoTheBack", 3, "Movement", true)

		local char = player.Character
		local hum = char.Humanoid

		_binder.tellSomething("RollingOntoTheBack", player, false)

		local oldSide = lastBackSides[player]
		_animations.new(_animList.GetAnimation("GetOffBack".. oldSide.. side), hum.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "RollingOntoTheBack")
				_checker.RemoveBlock(player, "OnTheBack")

				_walkState.RemoveAdditionalSpeed(player, "OnTheBack")

				if idleAnims[player] then idleAnims[player]:Stop(0.1) idleAnims[player] = nil end
			end,
			speed = 0.75,
			priority = Enum.AnimationPriority.Action2
		}):Play(0.2)
	else
		_walkState.ChangeAdditionalSpeed(player, "OnTheBack", -500)

		_checker.AddBlock(player, "RollingOntoTheBack", 3, "Movement", true)
		_checker.AddBlock(player, "OnTheBack", 2, "Movement", true)

		local char = player.Character
		local hum = char.Humanoid

		_binder.tellSomething("RollingOntoTheBack", player, true)

		if idleAnims[player] then idleAnims[player]:Stop(0) idleAnims[player] = nil end
		_animations.new(_animList.GetAnimation("GetOnBack".. side), hum.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "RollingOntoTheBack")

				local idle = _animations.new(_animList.GetAnimation("OnBackIdle".. side), hum.Animator, {
					priority = Enum.AnimationPriority.Action,
					looped = true
				})

				idleAnims[player] = idle
				idle:Play(0)
			end,
			priority = Enum.AnimationPriority.Action2
		}):Play(0.2)
		lastBackSides[player] = side
	end
end

local unragdollConnects = {}
local function unragdoll(player)
	if unragdollConnects[player] then return end

	vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

	local unragdollStart;
	unragdollConnects[player] = rns.Heartbeat:Connect(function()
		local raycast = workspace:Raycast(player.Character.Torso.Position, Vector3.new(0, -50, 0), vaultParams)
		if not raycast then return end

		local distance = (raycast.Position - player.Character.Torso.Position).Magnitude
		if distance < 1 then
			if not unragdollStart then unragdollStart = os.clock() end
			if os.clock() > unragdollStart + 0.2 then
				_walkState.Unragdoll(player, 0.2)
				unragdollConnects[player]:Disconnect()
				unragdollConnects[player] = nil

				task.wait(0.25)

				local upY = player.Character.Torso.CFrame.UpVector.Y
				if upY > 0.5 then
					local oldSide = "Left"
					local cameraDirection = player.Character.HumanoidRootPart.CFrame.LookVector
					local torsoRight = player.Character.Torso.CFrame.RightVector

					local dotProduct = cameraDirection:Dot(torsoRight)

					if dotProduct > 0 then
						oldSide = "Right"
					end
					local side = math.random() >= 0.5 and "Right" or "Left"

					_animations.new(_animList.GetAnimation("GetOffBack".. oldSide.. side), player.Character.Humanoid.Animator, {
						eventCallback = _animations.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "RollingOntoTheBack")
							_checker.RemoveBlock(player, "OnTheBack")

							_walkState.RemoveAdditionalSpeed(player, "OnTheBack")

							if idleAnims[player] then idleAnims[player]:Stop(0.2) idleAnims[player] = nil end
						end,
						speed = 0.75,
						priority = Enum.AnimationPriority.Action2
					}):Play(0.2)
				else
					if idleAnims[player] then idleAnims[player]:Stop(0.2) idleAnims[player] = nil end
					print("Getting up while facing down")
				end

				_checker.AddBlock(player, "GettingUpFromRagdoll", 4, "Movement", true)
				task.delay(1.4, function()
					_checker.RemoveBlock(player, "GettingUpFromRagdoll")
				end)
			end
		else
			unragdollStart = nil
		end
	end)
end

local currentlyVulnerableToRagdoll = {}
_binder.Subscribe("PainChangedOnLimb", function(player, limb, painDelta)
	if painDelta < 12 then return end

	if _walkState.IsRunning(player) then
		_walkState.UpdateRunningState(player)
	end

	local fallPoint = currentlyVulnerableToRagdoll[player]
	if not fallPoint then return end

	local assumedPos = fakePlayerParts[player].Position

	local hrp = player.Character.HumanoidRootPart
	local pushForce = hrp.CFrame.LookVector * (assumedPos - fallPoint).Magnitude * 50

	_walkState.Ragdoll(player, player.Character, 0.2, pushForce)

	unragdoll(player)
	currentlyVulnerableToRagdoll[player] = nil
end, true)

local function movementRagdoll(player, time, unragdollAfter, range)
	local assumedPos = fakePlayerParts[player].Position
	local hrp = player.Character.HumanoidRootPart
	local pushForce = hrp.CFrame.LookVector * range * 50

	local ragdolled = false

	local fallPoint = assumedPos + hrp.CFrame.LookVector * range
	currentlyVulnerableToRagdoll[player] = fallPoint

	vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

	local fallResult = workspace:Raycast(fallPoint, Vector3.new(0, -50, 0), vaultParams)
	if fallResult then
		local distance = (fallPoint - fallResult.Position).Magnitude
		if distance > 4 then
			ragdolled = true
			_walkState.Ragdoll(player, player.Character, time, pushForce)
		end
	else
		ragdolled = true
		_walkState.Ragdoll(player, player.Character, time, pushForce)
	end

	if not ragdolled then currentlyVulnerableToRagdoll[player] = nil return end
	task.delay(unragdollAfter, function()
		unragdoll(player)
	end)
end

_binder.Subscribe("RunVaulting", function(player, hrpCframe)
	local additionalCheckToIgnore = ""
	if require(player.PlayerData).CurrentItem ~= "NONE" then
		additionalCheckToIgnore = require(player.PlayerData).CurrentItem.Name.. "Equipped"
	end

	if _checker.IsBlockedExceptBatch(player, 3, {"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end

	local char = player.Character
	local humanoid = char.Humanoid

	if humanoid.WalkSpeed <= 20 then return end

	local playerData = require(player.PlayerData)
	if playerData.Stamina <= 700 then breakRunVault(player, "Stamina") return end

	local relatedPosPart = fakePlayerParts[player]

	latestCframes[player] = hrpCframe
	relatedPosPart.CFrame = hrpCframe

	local result = GetVaultDistance(relatedPosPart, player.Character, 7)
	if result[1] == "FarTooFar" then breakRunVault(player, "Edge") return end
	if result[1] == "TooHigh" then breakRunVault(player, "TooHigh") return end
	if result[1] == "NoReach" then return end

	local side = GetVaultSide(relatedPosPart, char)
	player.Character.HumanoidRootPart:SetNetworkOwner(player)

	_walkState.UpdateRunningState(player)

	_checker.AddBlock(player, "Vaulting", 3, "Movement", true)
	_walkState.ChangeAdditionalSpeed(player, "Vaulting", -500)

	if result[1] == "VaultOnto" then
		if playerData.Stamina <= 700 then playerData.Stamina = 0 else playerData.Stamina -= 400 end

		_binder.tellSomething("RunVaultConfirmed", player, "JumpOnto".. side)

		local anim = _animations.new(_animList.GetAnimation("JumpOnto".. side), humanoid.Animator, {
			eventCallback = _animations.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "Vaulting")
				_walkState.RemoveAdditionalSpeed(player, "Vaulting")

				_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6)

				local start = os.clock()

				local connect;
				connect = rns.Heartbeat:Connect(function()
					local alpha = math.clamp((os.clock() - start) / 1.2, 0, 1)
					_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6 * (1 - alpha))

					if alpha == 1 then
						_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")
						connect:Disconnect()
					end
				end)
			end,
			priority = Enum.AnimationPriority.Action2,
			speed = 1.2
		})

		anim:Play(0.2)
		task.spawn(function()
			_binder.tellSomethingPredicted("RunVaultOver", player, anim.animTrack.Length - 0.4, "JumpOnto".. side)
		end)

		return
	else
		if result[3] > 5.2 then
			if playerData.Stamina <= 900 then playerData.Stamina = 0 else playerData.Stamina -= 650 end

			_binder.tellSomething("RunVaultConfirmed", player, "RollOver".. side)

			local anim = _animations.new(_animList.GetAnimation("RollOver".. side), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_animations.new(_animList.GetAnimation("RollOff".. side), humanoid.Animator, {
						eventCallback = _animations.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Vaulting")
							_walkState.RemoveAdditionalSpeed(player, "Vaulting")

							_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6)
							movementRagdoll(player, 0.2, 0.9, 4)

							local start = os.clock()

							local connect;
							connect = rns.Heartbeat:Connect(function()
								local alpha = math.clamp((os.clock() - start) / 0.8, 0, 1)
								_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6 * (1 - alpha))

								if alpha == 1 then
									_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")
									connect:Disconnect()
								end
							end)
						end,
						priority = Enum.AnimationPriority.Action2,
						speed = 1.2
					}):Play(0.2)
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = 1.5
			})

			_binder.tellSomethingPredicted("RunVaultOver", player, anim.animTrack.Length - 0.4, "RollOver".. side)
			anim:Play(0.2)
		else
			if playerData.Stamina <= 700 then playerData.Stamina = 0 else playerData.Stamina -= 400 end

			_binder.tellSomething("RunVaultConfirmed", player, "SlideOver".. side)

			local anim = _animations.new(_animList.GetAnimation("SlideOver".. side), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.RemoveBlock(player, "Vaulting")
					_walkState.RemoveAdditionalSpeed(player, "Vaulting")

					_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6)
					movementRagdoll(player, 0.2, 0.6, 2)

					local start = os.clock()

					local connect;
					connect = rns.Heartbeat:Connect(function()
						local alpha = math.clamp((os.clock() - start) / 1.6, 0, 1)
						_walkState.ChangeAdditionalSpeed(player, "RecentlyRunVaulted", 6 * (1 - alpha))

						if alpha == 1 then
							_walkState.RemoveAdditionalSpeed(player, "RecentlyRunVaulted")
							connect:Disconnect()
						end
					end)
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = 1.4
			})

			_binder.tellSomethingPredicted("RunVaultOver", player, anim.animTrack.Length - 0.4, "SlideOver".. side)
			anim:Play(0.2)
		end
	end
end)

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, message, control)
	local additionalCheckToIgnore = ""
	if require(player.PlayerData).CurrentItem ~= "NONE" then
		additionalCheckToIgnore = require(player.PlayerData).CurrentItem.Name.. "Equipped"
	end

	if control.owner == "VAULT" then
		local playerData = require(player.PlayerData)
		if playerData.Stamina <= 500 then return end

		if not _checker.IsBlockedExceptBatch(player, 3, {additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false)
			and not _checker.HasBlockOfGroup(player, "Movement") then

			local hrp = player.Character.HumanoidRootPart
			local torso = player.Character.Torso
			local humanoid = player.Character.Humanoid

			vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

			local relatedPosPart = fakePlayerParts[player]

			local shapecast: RaycastResult =
				workspace:Blockcast(relatedPosPart.CFrame + relatedPosPart.CFrame.UpVector * 4.5 - relatedPosPart.CFrame.LookVector * 1.5,
				Vector3.new(2, 2, 1), relatedPosPart.CFrame.LookVector * 6.5, vaultParams)

			if shapecast and shapecast.Instance then return end

			local result = GetVaultDistance(relatedPosPart, player.Character, 6.4)
			if result[1] ~= "FarTooFar" then
				if result[1] == "TooHigh" or result[1] == "NoReach" then return end

				hrp:SetNetworkOwner(player)

				_binder.tellSomething("Vaulting", player, -result[2], result[4])
				_binder.tellSomething("InputHandled", player, "VAULT", "VAULT")

				_checker.AddBlock(player, "Vaulting", 3, "Movement", true)
				_walkState.ChangeAdditionalSpeed(player, "Vaulting", -500)

				if result[1] == "VaultOnto" then
					if playerData.Stamina <= 700 then playerData.Stamina = 0 else playerData.Stamina -= 500 end

					local side = GetVaultSide(relatedPosPart, hrp.Parent)
					local anim = _animations.new(_animList.GetAnimation("VaultOnto".. side), humanoid.Animator, {
						eventCallback = _animations.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Vaulting")
							_walkState.RemoveAdditionalSpeed(player, "Vaulting")

							_walkState.ChangeAdditionalSpeed(player, "RecentlyVaulted", -4)
							_walkState.AddDebounce(player, 1.2)
							task.delay(0.6, function()
								_walkState.RemoveAdditionalSpeed(player, "RecentlyVaulted")
							end)
						end,
						priority = Enum.AnimationPriority.Action2
					})

					anim:Play(0.2)
					task.delay(0.4, function()
						_binder.tellSomething("VaultOver", player, "VaultOnto".. side)
					end)

					return
				else
					if playerData.Stamina <= 700 then playerData.Stamina = 0 else playerData.Stamina -= 450 end

					_checker.AddBlock(player, "Vaulting", 3, "Movement", true)
					_walkState.ChangeAdditionalSpeed(player, "Vaulting", -500)

					local side = GetVaultSide(relatedPosPart, hrp.Parent)
					local anim = _animations.new(_animList.GetAnimation("VaultOver".. side), humanoid.Animator, {
						eventCallback = _animations.AnimationEvents.Stopped,
						priority = Enum.AnimationPriority.Action2
					})

					if result[3] > 3 then
						anim:UpdateResponse(_animations.AnimationEvents.Stopped, function()
							local moveAnim = _animations.new(_animList.GetAnimation("VaultOverMove".. side), humanoid.Animator, {
								priority = Enum.AnimationPriority.Action2
							})

							vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, torso.Parent}

							local function getAudio(folder, name)
								for _, v in ipairs(folder:GetChildren()) do
									if not v:IsA("Sound") then continue end
									if string.find(v.Name, name.Value) then return name end
								end
								return "Metal"
							end

							local connects = {}
							connects[1] = moveAnim.animTrack:GetMarkerReachedSignal("leftStep"):Connect(function()
								local material
									= workspace:Raycast(torso.Position, torso.CFrame.UpVector * -100, vaultParams).Material or humanoid.FloorMaterial
								_audio.playOnce(rs.Sounds.Movement.Footsteps,
									getAudio(rs.Sounds.Movement.Footsteps, material), player.Character["Left Leg"], 0.27)
							end)
							connects[2] = moveAnim.animTrack:GetMarkerReachedSignal("rightStep"):Connect(function()
								local material
									= workspace:Raycast(torso.Position, torso.CFrame.UpVector * -100, vaultParams).Material or humanoid.FloorMaterial
								_audio.playOnce(rs.Sounds.Movement.Footsteps,
									getAudio(rs.Sounds.Movement.Footsteps, material), player.Character["Right Leg"], 0.27)
							end)
							connects[3] = moveAnim.animTrack:GetMarkerReachedSignal("leftScuff"):Connect(function()
								local material
									= workspace:Raycast(torso.Position, torso.CFrame.UpVector * -100, vaultParams).Material or humanoid.FloorMaterial
								_audio.playOnce(rs.Sounds.Movement.FootstepScuffs,
									getAudio(rs.Sounds.Movement.FootstepScuffs, material), player.Character["Left Leg"], 0.13)
							end)
							connects[4] = moveAnim.animTrack:GetMarkerReachedSignal("rightScuff"):Connect(function()
								local material
									= workspace:Raycast(torso.Position, torso.CFrame.UpVector * -100, vaultParams).Material or humanoid.FloorMaterial
								_audio.playOnce(rs.Sounds.Movement.FootstepScuffs,
									getAudio(rs.Sounds.Movement.FootstepScuffs, material), player.Character["Right Leg"], 0.13)
							end)

							if playerData.Stamina <= 500 then playerData.Stamina = 0 else playerData.Stamina -= 250 end

							moveAnim:Play(0.2)

							local totalTravel = 6.4
							local waitTime = result[3] / totalTravel

							task.delay(0.4, function()
								_binder.tellSomething("VaultOver", player, "VaultOverMove".. side)
							end)

							movementRagdoll(player, 0.2, 0.4, 1.5)
							task.delay(waitTime, function()
								for _, v in ipairs(connects) do v:Disconnect() end
								moveAnim:Stop(0.2)

								_animations.new(_animList.GetAnimation("VaultGetOff"), player.Character.Humanoid.Animator, {
									priority = Enum.AnimationPriority.Action2,
									speed = 0.67
								}):Play(0.2)

								_checker.RemoveBlock(player, "Vaulting")
								_walkState.RemoveAdditionalSpeed(player, "Vaulting")

								_walkState.ChangeAdditionalSpeed(player, "RecentlyVaulted", -4)
								_walkState.AddDebounce(player, 1.2)
								task.delay(0.6, function()
									_walkState.RemoveAdditionalSpeed(player, "RecentlyVaulted")
								end)
							end)
						end, false)
					else
						task.spawn(function()
							_binder.tellSomethingPredicted("VaultOver", player, anim.animTrack.Length - 0.4, "VaultOver".. side)
						end)

						anim:UpdateResponse(_animations.AnimationEvents.Stopped, function()
							_animations.new(_animList.GetAnimation("VaultGetOff"), player.Character.Humanoid.Animator, {
								priority = Enum.AnimationPriority.Action2,
								speed = 0.87
							}):Play(0.2)

							movementRagdoll(player, 0.2, 0.4, 1.5)

							_checker.RemoveBlock(player, "Vaulting")
							_walkState.RemoveAdditionalSpeed(player, "Vaulting")

							_walkState.ChangeAdditionalSpeed(player, "RecentlyVaulted", -4)
							_walkState.AddDebounce(player, 1.2)
							task.delay(0.6, function()
								_walkState.RemoveAdditionalSpeed(player, "RecentlyVaulted")
							end)
						end)
					end

					anim:Play(0.4)
					anim.animTrack:AdjustSpeed(0.1)

					task.wait(0.2)

					anim.animTrack:AdjustSpeed(1)
					return
				end
			end
		end
	end

	if control.owner == "FALL" then
		if _checker.HasBlock(player, "Crouching") then return end

		local playerData = require(player.PlayerData)
		if _checker.HasBlock(player, "Prone") then
			if _checker.IsBlockedExceptBatch(player, 3, {"Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			local humanoid = player.Character.Humanoid

			_binder.tellSomething("InputHandled", player, "FALL", "FALL")

			if playerData.Stamina <= 800 then playerData.Stamina = 0 else
				local available = playerData.MaxStamina - playerData.Stamina
				local alpha = available / 1700
				local amount = 200 * (1 - alpha) + alpha * 600

				playerData.Stamina -= amount
			end

			_walkState.ChangeAdditionalSpeed(player, "GettingUp", -12)
			_checker.AddBlock(player, "GettingUp", 4, "Movement", false)

			_animations.new(_animList.GetAnimation("QuickGetUp".. math.random(1, 2)), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "GettingUp")
					_checker.RemoveBlock(player, "GettingUp")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					task.delay(1.2, function()
						_checker.RemoveBlock(player, "RecentlyProned")
					end)
				end,
				priority = Enum.AnimationPriority.Action2
			}):Play(0.35)

			_walkState.UpdateBodyState(player, "Standing")
			_binder.tellSomething("GettingUp", player)
		else
			if _checker.IsBlockedExceptBatch(player, 3, {"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			if playerData.Stamina <= 500 then playerData.Stamina = 0 else playerData.Stamina -= 200 end

			local humanoid = player.Character.Humanoid

			vaultParams.FilterDescendantsInstances = {workspace.DroppedItems, workspace.WeaponEffects, workspace.ActiveWeapons, player.Character}

			local relatedPosPart = fakePlayerParts[player]

			local shapecast: RaycastResult =
				workspace:Blockcast(relatedPosPart.CFrame - relatedPosPart.CFrame.LookVector * 1.5,
				Vector3.new(3.5, 2.9, 1), relatedPosPart.CFrame.LookVector * 6.5, vaultParams)

			if shapecast and shapecast.Instance then return end

			local speed = 1.64
			if _checker.HasBlock(player, "Running") then
				speed = 2.3
				_walkState.UpdateRunningState(player)
			end

			_walkState.ChangeAdditionalSpeed(player, "PanicFalling", -500)
			_checker.AddBlock(player, "PanicFalling", 4, "Movement", false)

			_binder.tellSomething("InputHandled", player, "FALL", "FALL")

			local anim = _animations.new(_animList.GetAnimation("PanicFall".. math.random(1, 2)), humanoid.Animator, {
				eventCallback = _animations.AnimationEvents.Stopped,
				responseCallback = function()
					_walkState.RemoveAdditionalSpeed(player, "PanicFalling")
					_checker.RemoveBlock(player, "PanicFalling")

					_checker.AddBlock(player, "RecentlyProned", 3, "Movement", false)
					task.delay(1.2, function()
						_checker.RemoveBlock(player, "RecentlyProned")
					end)
				end,
				priority = Enum.AnimationPriority.Action2,
				speed = speed
			})

			if require(player.PlayerData).CurrentItem ~= "NONE" then
				_animations.new(_animList.GetAnimation(require(player.PlayerData).CurrentItem.Name.. "PanicFallIdle"),
				humanoid.Animator, { speed = speed, priority = Enum.AnimationPriority.Action3 }):Play(0.25)
			end

			movementRagdoll(player, (anim.animTrack.Length - 0.6) / speed, 0.7, 5.5)

			anim:Play(0.25)

			_binder.tellSomething("PanicFalling", player)
			_walkState.UpdateBodyState(player, "Prone")
		end
	end

	if control.owner == "SPRINT" then
		peopleHoldingTheirSprintButton[player] = not peopleHoldingTheirSprintButton[player]
		if peopleHoldingTheirSprintButton[player] then
            if _checker.IsBlockedExceptBatch(player, 3, {additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}, false) then return end
			local humanoid = player.Character.Humanoid

			_binder.tellSomething("InputHandled", player, "SPRINT", "SPRINT")
			if humanoid.MoveDirection.Magnitude <= 0 or
				humanoid.MoveDirection:Dot(player.Character.HumanoidRootPart.CFrame.LookVector) < 0.6 then return end

			_walkState.UpdateRunningState(player)
		else
			_binder.tellSomething("InputHandled", player, "SPRINT", "SPRINT")
			if not _checker.HasBlock(player, "Running") then return end
			_walkState.UpdateRunningState(player)
		end
	elseif control.owner == "CROUCH" then
		if _walkState.IsProne(player) then
			if _checker.IsBlockedExceptBatch(player, 3,
				{additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}) then return end
		else
			if _checker.IsBlockedExceptBatch(player, 3,
				{"Running", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional", "AimingGun"}) then return end
		end

		_binder.tellSomething("InputHandled", player, "CROUCH", "CROUCH")
		if _walkState.IsCrouching(player) then _walkState.UpdateBodyState(player, "Standing") else _walkState.UpdateBodyState(player, "Crouched") end
	elseif control.owner == "PRONE" then
		if _checker.HasBlock(player, "RecentlyCrouched") then return end
		if _checker.IsBlockedExceptBatch(player, 3, {"Prone", additionalCheckToIgnore, "FlashlightAdditional", "RadioAdditional"}) then return end

		_binder.tellSomething("InputHandled", player, "PRONE", "PRONE")
		if _walkState.IsCrouching(player) then _walkState.UpdateBodyState(player, "Prone") else _walkState.UpdateBodyState(player, "Crouched") end
	end
end)

_binder.Subscribe("RollOnTheBack", function(player, side) RollOnTheBack(player, side) end)