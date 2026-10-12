local Simulation = {}

local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local _walkState = require(rs.Handlers.WalkStateHandler)

local _audio = require(rs.AudioHandler)
local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local serverConfig = require(rs.ServerConfig)

local TURN_BASE_RATE = 5.4
local MAX_TURN_SPEED = math.rad(540)

local actions: { [Player]: { face: InputAction, speed: InputAction } } = {}
local roots: { [Player]: BasePart } = {}

local function flatYaw(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

local function wrapPi(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local fakePlayerParts: { [Player]: Part } = {}

local scuffTimeLimits: { [Player]: number } = {}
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

local soundByItem = {
    ["VelesPrecisionRifle"] = {"Weapons", "GunHandling"}
}

local function track(player: Player)
	task.spawn(function()
		local ctx = player:WaitForChild("InputContexts"):WaitForChild("MovementContext")
		actions[player] = {
			face = ctx:WaitForChild("FaceDirection"),
			speed = ctx:WaitForChild("TurnSpeed"),
		}
	end)

    scuffTimeLimits[player] = time()

	local function onCharacter(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
        local hrp: BasePart = character:WaitForChild("HumanoidRootPart")

		hum.AutoRotate = false
		roots[player] = hrp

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

				if time() >= scuffTimeLimits[player] then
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

					if require(player.PlayerData).CurrentItem ~= "NONE" then
                        local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
                        _audio.playOnce(rs.Sounds[soundData[1]], soundData[2], player.Character.Torso, 0.35)
                    end

					scuffTimeLimits[player] = time() + 0.4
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
							if not checkStart then checkStart = time() end
							if time() > checkStart + 0.4 then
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

					if rns:IsClient() then
                        _binder.tellSomethingBindable("FellDown")
                    end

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
	end

	if player.Character then task.spawn(onCharacter, player.Character) end
	player.CharacterAdded:Connect(onCharacter)
end

local HISTORY_SECONDS = 1
local MAX_REWIND = 0.25

local positionHistory: { [Player]: { { t: number, cf: CFrame } } } = {}
local function recordHistory(rplayer: Player, t: number, cf: CFrame)
	local h = positionHistory[rplayer]
	if not h then
		h = {}
		positionHistory[rplayer] = h
	end
	table.insert(h, { t = t, cf = cf })
	while #h > 0 and t - h[1].t > HISTORY_SECONDS do
		table.remove(h, 1)
	end
end

local function getRewoundCFrame(rplayer: Player, t: number): CFrame?
	local h = positionHistory[rplayer]
	if not h or #h == 0 then return nil end
	if t <= h[1].t then return h[1].cf end
	for i = #h, 2, -1 do
		local a, b = h[i - 1], h[i]
		if t >= a.t then
			local alpha = (t - a.t) / math.max(b.t - a.t, 1e-6)
			return a.cf:Lerp(b.cf, math.clamp(alpha, 0, 1))
		end
	end
	return h[#h].cf
end

local function withRewoundParts(shooter: Player, shotTime: number, callback: () -> any): any
	local now = time()
	local rewindTo = math.clamp(shotTime, now - MAX_REWIND, now)

	local saved: { [Part]: CFrame } = {}
	for rplayer: Player, part: Part in pairs(fakePlayerParts) do
		if rplayer ~= shooter then
			local cf = getRewoundCFrame(rplayer, rewindTo)
			if cf then
				saved[part] = part.CFrame
				part.CFrame = cf
			end
		end
	end

	local ok, result = pcall(callback)

	for part, cf in pairs(saved) do
		part.CFrame = cf
	end

	if not ok then
		warn(result)
		return nil
	end
	return result
end

function Simulation.Initialize()
	for _, p in pls:GetPlayers() do track(p) end
	pls.PlayerAdded:Connect(track)
	pls.PlayerRemoving:Connect(function(p)
		actions[p] = nil
		roots[p] = nil

        fakePlayerParts[p] = nil

        positionHistory[p] = nil
        --smoothedPositions[p] = nil
        --lastSentCFrames[p] = nil
        --lastSentTimes[p] = nil

        scuffTimeLimits[p] = nil
	end)

	rns:BindToSimulation(function(dt: number)
		for player, a in pairs(actions) do
			local hrp = roots[player]
			if not hrp then continue end

			local face: Vector3 = a.face:GetState()
			if face.Magnitude < 0.01 then continue end

			local speed01 = math.clamp(a.speed:GetState(), 0, 1)
			local factor = 0.5 + 2.5 * speed01
			local alpha = 1 - math.exp(-TURN_BASE_RATE * factor * dt)

			local err = wrapPi(flatYaw(face) - flatYaw(hrp.CFrame.LookVector))
			local maxStep = MAX_TURN_SPEED * dt
			local delta = math.clamp(err * alpha, -maxStep, maxStep)

			hrp.CFrame = hrp.CFrame * CFrame.Angles(0, delta, 0)
		end

        local now = time()
        for rplayer: Player, part: Part in pairs(fakePlayerParts) do
            local character = rplayer.Character
            if not character then continue end

            local humanoid = character:FindFirstChildOfClass("Humanoid")
            local hrp = character:FindFirstChild("HumanoidRootPart")

            if not humanoid or not hrp or humanoid.Health <= 0 then continue end

            local cf = hrp.CFrame
            part.CFrame = cf
            recordHistory(rplayer, now, cf)
        end
	end, Enum.StepFrequency.Hz60)
end

return Simulation