local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")
local pl = game:GetService("Players")
local ts = game:GetService("TweenService")
local is = game:GetService("InsertService")

local _mobState = require(rs.Handlers.MobStateHandler)
local _walkState = require(rs.Handlers.WalkStateHandler)

local _animations = require(rs.VisualEffects.AnimatingModule)

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)
local _animList = require(rs.Animations)
local _audio = require(rs.AudioHandler)

local serverConfig = require(rs.ServerConfig)

local fakePlayerParts = {}

local smoothedPositions: {[Player]: Vector3} = setmetatable({}, {__mode = "k"})
local lastSentCFrames: {[Player]: CFrame} = setmetatable({}, {__mode = "k"})
local lastSentTimes: {[Player]: number} = setmetatable({}, {__mode = "k"})

local peopleHoldingTheirSprintButton = {}
local precachedJointsPerCharacter = {}

local handler = require(rs.Handlers.MovementHandler)
handler.Initialize()

local maxAccessSizes = serverConfig.AccessoriesMaxSize
pl.PlayerAdded:Connect(function(player)
	peopleHoldingTheirSprintButton[player] = false
	precachedJointsPerCharacter[player] = {}

	player.CharacterAppearanceLoaded:Connect(function(character)
		task.spawn(function()
			local thisCache = precachedJointsPerCharacter[player]
			thisCache["C0"] = character:FindFirstChild("Neck", true)
			thisCache["lhC0"] = character:FindFirstChild("Left Hip", true)
			thisCache["rhC0"] = character:FindFirstChild("Right Hip", true)
			thisCache["lC0"] = character:FindFirstChild("Left Shoulder", true)
			thisCache["rC0"] = character:FindFirstChild("Right Shoulder", true)
			thisCache["wtC0"] = character.Torso:WaitForChild("WalkieTalkie")
		end)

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
	end)
end)

pl.PlayerRemoving:Connect(function(p)
	precachedJointsPerCharacter[p] = nil
end)

local MAX_JOINT_OFFSET = 10

rs.RemoteEvents.Movement.CharacterAnimationRequest.OnServerEvent:Connect(function(player, values)
	if not player.Character then return end
	if type(values) ~= "table" then return end

	local playerCache = precachedJointsPerCharacter[player]
	if not playerCache then return end

	for i, v in pairs(values) do
		local joint = playerCache[i]
		if joint and typeof(v) == "CFrame" and v.Position.Magnitude < MAX_JOINT_OFFSET then
			ts:Create(joint, TweenInfo.new(0.16), { C0 = v }):Play()
		end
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

	relatedPosPart.CFrame = hrpCframe

	local result = GetVaultDistance(relatedPosPart, player.Character, 7)
	if result[1] == "FarTooFar" then breakRunVault(player, "Edge") return end
	if result[1] == "TooHigh" then breakRunVault(player, "TooHigh") return end
	if result[1] == "NoReach" then return end

	local side = GetVaultSide(relatedPosPart, char)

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