local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")
local ts = game:GetService("TweenService")
local sp = game:GetService("AnimationClipProvider")

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)

local serverConfig = require(sss.ServerConfig)

local playerRadioStrength = 2000

local radioDwellerIdentity = {
	usesDots = false,
	usesCommas = true,
	ALWAYSdots = false,
	ALWAYScommas = false,
	usesThreeDots = true,
	capitalizes = 0.5,
	favouriteWord = "friend",
    currentWavelength = "30.000"
}

local fakeWavelengths = {
	[220000] = 20000, -- VERY STRONG imperial radar site the outpost uses, haha
	[134000] = 5000, -- periodic radio chatter, empire comms
	[176000] = 500, -- very weak warship comms, but VERY hurtful radio returns
	[radioDwellerIdentity.currentWavelength] = 2000, -- radio dweller dwelling radios
}

local devicesByWv = {}
local droppedSendingRadios = {}

local droppedItemConnects = {}

local radioAnimations = {}
local knobConnects = {}

local function toggleRadio(radio)
	local data = require(radio.RadioData)
    if data.Sending then
        for _, v in ipairs(devicesByWv[data.ClosestConnectedWv]) do
			if v == radio then continue end
            _audio.playOnce(rs.Sounds.Radio, "TunedOut", v, 0.4)
        end

		local sound = radio:FindFirstChild("Static")
		if sound then
			ts:Create(sound, TweenInfo.new(0.6), { Volume = 0 }):Play()
			task.delay(0.6, function() sound:Destroy() end)
		end

		if radio:FindFirstChild("RadioSounds") then radio.RadioSounds:Destroy() end
    else
		if data.Broken then data.Sending = false return end
        for _, v in ipairs(devicesByWv[data.ClosestConnectedWv]) do
			if v == radio then continue end
            _audio.playOnce(rs.Sounds.Radio, "TunedIn", v, 0.4)
        end

		local sound = rs.Sounds.Radio.Static:Clone()
		sound.Parent = radio
		sound.Volume = 0
		sound.Looped = true

		task.delay(2, function()
			ts:Create(sound, TweenInfo.new(4, Enum.EasingStyle.Bounce), { Volume = 0.06 }):Play()
			sound:Play()
		end)
    end

    data.Sending = not data.Sending
end

local function radioPing(radio)
	local data = require(radio.RadioData)
	local pingTo = devicesByWv[data.ClosestConnectedWv]
	if not pingTo then warn("Attempted to ping a wavelength, but no devices?") return end

	if os.clock() < data.NextPing then return end

	for _, v in ipairs(pingTo) do
		if v == radio then continue end
		task.spawn(function()
			_audio.playOnce(rs.Sounds.Radio, "TurnedOn", v, 0.6)
			task.wait(0.7)
			_audio.playOnce(rs.Sounds.Radio, "Pinged", v, 0.7)
			task.wait(4.5)
			_audio.playOnce(rs.Sounds.Radio, "TurnedOn", v, 0.6)
			task.wait(0.7)
			_audio.playOnce(rs.Sounds.Radio, "Pinged", v, 0.7)
			task.wait(4.5)
			_audio.playOnce(rs.Sounds.Radio, "TurnedOff", v, 0.35)
			task.wait(0.4)
			_audio.playOnce(rs.Sounds.Radio, "PingEnded", v, 0.42)
		end)
	end

	data.NextPing = os.clock() + 40
end

local function throwRadio(player, walkieTalkie)
	local char = player.Character

	char["Torso"].WalkieTalkie.Part1 = nil
	char["Torso"].WalkieTalkie.Enabled = false
	char["Right Arm"].WalkieTalkie.Part1 = nil
	char["Right Arm"].WalkieTalkie.Enabled = false
	char["Left Arm"].WalkieTalkie.Part1 = nil
	char["Left Arm"].WalkieTalkie.Enabled = false

	local sound = rs.Sounds.Inventory.ThrownItemWind:Clone()
	sound.Parent = walkieTalkie
	sound:Play()

	require(player.InventoryData).HasRadio = false

	walkieTalkie.CanCollide = true
	walkieTalkie.CanTouch = true
	walkieTalkie.CanQuery = true
	walkieTalkie.AudioCanCollide = true

	if require(walkieTalkie.RadioData).Sending then
		droppedSendingRadios[walkieTalkie] = require(walkieTalkie.RadioData).Wavelength
	end

	local connects = {}

	local firstHit = true
	local touchConnect = walkieTalkie.Touched:Connect(function(hit)
		if firstHit then
			if hit.Parent:FindFirstChildOfClass("Humanoid") then
				-- TODO: apply damage if it's a humanoid and play a different sound
			else
				local params = RaycastParams.new()
				params.RespectCanCollide = true

				local soundPos = hit
				local raycast = workspace:Raycast(walkieTalkie.Position, walkieTalkie.Position - hit.Position)
				if raycast then
					local soundBrick = Instance.new("Part")
					soundBrick.Name = "ThrowSoundPos"
					soundBrick.Transparency = 1
					soundBrick.CanCollide = false
					soundBrick.CanTouch = false
					soundBrick.AudioCanCollide = false
					soundBrick.CanQuery = false
					soundBrick.CastShadow = false
					soundBrick.Position = raycast.Position:Lerp(walkieTalkie.Position, 0.7)
					soundBrick.Parent = hit

					soundPos = soundBrick
					task.delay(10, function() soundBrick:Destroy() end)
				end

				_audio.playOnce(rs.Sounds.Inventory, "PlasticHit", soundPos, 1)
				_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.5)
			end

			sound:Stop()
			sound:Destroy()

			firstHit = false

			local chance = math.random(1, 100)
			if chance <= 10 then
				local anotherChance = math.random(1, 10)
				if anotherChance == 1 then
					_audio.playOnce(rs.Sounds.Radio, "RadioBroken", walkieTalkie, 0.2)

					walkieTalkie.IsBroken.Value = true
					task.delay(math.random(30, 90) / 100, function()
						if require(walkieTalkie.RadioData).Sending then toggleRadio(walkieTalkie) end
						require(walkieTalkie.RadioData).Broken = true
					end)
				elseif anotherChance == 2 then
					radioPing(walkieTalkie)
				else
					toggleRadio(walkieTalkie)
				end
			end
		else
			local params = RaycastParams.new()
			params.RespectCanCollide = true

			local soundPos = hit
			local raycast = workspace:Raycast(walkieTalkie.Position, walkieTalkie.Position - hit.Position)
			if raycast then
				local soundBrick = Instance.new("Part")
				soundBrick.Name = "ThrowSoundPos"
				soundBrick.Transparency = 1
				soundBrick.CanCollide = false
				soundBrick.CanTouch = false
				soundBrick.AudioCanCollide = false
				soundBrick.CanQuery = false
				soundBrick.CastShadow = false
				soundBrick.Position = raycast.Position
				soundBrick.Parent = hit

				soundPos = soundBrick
				task.delay(10, function() soundBrick:Destroy() end)
			end

			local chance = math.random(1, 100)
			if chance <= 3 then
				local anotherChance = math.random(1, 10)
				if anotherChance == 1 then
					radioPing(walkieTalkie)
				else
					toggleRadio(walkieTalkie)
				end
			end

			_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
			if math.random() > 0 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
		end
	end)

	connects[1] = touchConnect
	connects[2] = walkieTalkie.Destroying:Once(function() touchConnect:Disconnect() end)
	droppedItemConnects[walkieTalkie] = connects
end

local function checkForPullOutAnim(player)
	local animator = player.Character.Humanoid.Animator
	local pullOut = _animlist.GetAnimation("RadioPullOut")
	for _, v in ipairs(animator:GetPlayingAnimationTracks()) do
		if v.Animation.AnimationId == pullOut and v.TimePosition <= 0.5 then return true end
	end

	return false
end

local function approximateWavelength(wvA, wvB)
	local actualA = wvA:gsub("%.", "")
	local actualB = wvB:gsub("%.", "")

	local diff = math.abs(actualA - actualB)

	return diff < 2, diff
end

local function playRandomSound(playOn, animLength: number)
	local doIwantASound = math.random()
	if doIwantASound > 0 then
		local delay = math.random(0, animLength * 100) / 100
		task.delay(delay, function() _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", playOn, 0.36) end)
	end
end

local function GetOrCreateSoundsFolder(getFrom): Folder
	local function GetFromCharacter(character)
		local newSoundsFolder = nil
		if character:FindFirstChild("WalkieTalkie") then
			newSoundsFolder = character.WalkieTalkie:FindFirstChild("RadioSounds")
			if not newSoundsFolder then
				newSoundsFolder = Instance.new("Folder", character.WalkieTalkie)
				newSoundsFolder.Name = "RadioSounds"
			end
		end
		return newSoundsFolder
	end

	local function GetFromDropped(radio)
		local newSoundsFolder = radio:FindFirstChild("RadioSounds")
		if not newSoundsFolder then
			newSoundsFolder = Instance.new("Folder", radio)
			newSoundsFolder.Name = "RadioSounds"
		end

		return newSoundsFolder
	end

	local function GetFromPlayer(player)
		if not player.Character then return nil end
		return GetFromCharacter(player.Character)
	end

	if getFrom:IsA("Player") then
		return GetFromPlayer(getFrom)
	elseif getFrom.Name == "WalkieTalkie" then
		return GetFromDropped(getFrom)
	else return GetFromCharacter(getFrom) end
end

local lastActionTasks = {}
local function cleanUpOldActionTasks(player)
	for _, v in ipairs(lastActionTasks[player]) do task.cancel(v) end
	table.clear(lastActionTasks[player])
end

local additionalIdles = {}
local function additionalRadio(player)
	cleanUpOldActionTasks(player)
	_binder.tellSomething("InputHandled", player, "RADIO", "RADIO")

	if _checker.HasBlock(player, "RadioAdditional") then
		_checker.RemoveBlock(player, "RadioAdditional")
		_checker.AddBlock(player, "RadioAdditionalPullingBack", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "RadioAdditionalPullingBack", -8)

		local anim = _animation.new(_animlist.GetAnimation("RadioAdditionalPullBack"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				additionalIdles[player][1]:Stop(0.4)

				_checker.RemoveBlock(player, "RadioAdditionalPullingBack")
				_walk.RemoveAdditionalSpeed(player, "RadioAdditionalPullingBack")
			end,
			priority = Enum.AnimationPriority.Action3
		})
		additionalIdles[player][2]:Stop(0.2)

		local char = player.Character
		local leftArmRadio = char["Left Arm"].WalkieTalkie
		local torsoRadio = char["Torso"].WalkieTalkie

		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 0.55,
					torsoRadio, leftArmRadio,
					char.Torso["Left Shoulder"], 0.12, 0.4))
		end

		table.insert(lastActionTasks[player], task.delay(0.12, function()
			toggleRadio(player.Character.WalkieTalkie)
		end))
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioTurned", player, 0.12, false))
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("AdditionalRadio", player, 0.12, false))

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.4)
		anim:Play(0.2)
	else
		_checker.AddBlock(player, "RadioAdditionalPullingOut", 3, "FLASHLIGHT", true)
		_walk.ChangeAdditionalSpeed(player, "RadioAdditionalPullingOut", -8)

		local anim = _animation.new(_animlist.GetAnimation("RadioAdditionalPullOut"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				additionalIdles[player][2] =
					_animation.new(_animlist.GetAnimation("RadioAdditionalIdle"), player.Character.Humanoid.Animator, {
						looped = true,
						priority = Enum.AnimationPriority.Action3
					})
				additionalIdles[player][2]:Play(0.2)

				_checker.AddBlock(player, "RadioAdditional", 3, "FLASHLIGHT", true)
				_checker.RemoveBlock(player, "RadioAdditionalPullingOut")
				_walk.RemoveAdditionalSpeed(player, "RadioAdditionalPullingOut")
			end,
			priority = Enum.AnimationPriority.Action3
		})

		if not additionalIdles[player] then additionalIdles[player] = {} end
		additionalIdles[player][1] =
			_animation.new(_animlist.GetAnimation(require(player.PlayerData).CurrentItem.Name.. "AddItemIdle"), player.Character.Humanoid.Animator, {
				looped = true,
				priority = Enum.AnimationPriority.Action3
			})
		additionalIdles[player][1]:Play(0.6)

		local char = player.Character
		local leftArmRadio = char["Left Arm"].WalkieTalkie
		local torsoRadio = char["Torso"].WalkieTalkie

		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 0.333,
					leftArmRadio, torsoRadio,
					char.Torso["Left Shoulder"], 0.12, 0.4))
		end

		table.insert(lastActionTasks[player], task.delay(0.767, function()
			toggleRadio(player.Character.WalkieTalkie)
		end))
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioTurned", player, 0.767, true))
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("AdditionalRadio", player, 0.767, true))

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.4)
		anim:Play(0.2)
	end
end

local actions = {
	["INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "ChangingWavelength"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		cleanUpOldActionTasks(player)
		_binder.tellSomething("InputHandled", player, "INTERACT", "RADIO")

		if not _checker.HasBlock(player, "ChangingWavelength") then
			table.insert(lastActionTasks[player], task.delay(0.5, function()
				_audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2)
				task.wait(0.07)
				_audio.playOnce(rs.Sounds.Radio, "TurnedOff", player.Character.WalkieTalkie, 0.37)
			end))

			local anim = _animation.new(_animlist.GetAnimation("ChoosingWavelengthPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					knobConnects[player] = player.Character.Humanoid.Animator.AnimationPlayed:Connect(function(track)
						local id = track.Animation.AnimationId
						if id == _animlist.GetAnimation("ChoosingWavelengthActive") then
							if math.random() > 0 then playRandomSound(player.Character.WalkieTalkie, 0.3) end
							_audio.playOnce(rs.Sounds.Radio, "Knob", player.Character.WalkieTalkie, 0.3)
						end
					end)

					_checker.RemoveBlock(player, "ChangingWavelengthACTUALLY")

					radioAnimations[player] = _animation.new(_animlist.GetAnimation("ChoosingWavelength"), player.Character.Humanoid.Animator,
					{ looped = true, priority = Enum.AnimationPriority.Action2 })
					radioAnimations[player]:Play(0.24)
				end,
				priority = Enum.AnimationPriority.Action2
			})

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "ChangingWavelength", 3, "RADIO")
			_checker.AddBlock(player, "ChangingWavelengthACTUALLY", 3, "RADIO")

			local radio = player.Character.WalkieTalkie
			local wv = require(radio.RadioData).Wavelength

			local connectedDevices = devicesByWv[require(radio.RadioData).ClosestConnectedWv]
			if table.remove(connectedDevices, table.find(connectedDevices, radio)) then
				if #connectedDevices == 0 then table.remove(devicesByWv, table.find(devicesByWv, connectedDevices)) end
				print("Player radio (".. player.Name.. ") disconnected from radio node ".. require(radio.RadioData).ClosestConnectedWv)
			else
				warn("Failed to disconnect radio meanwhile changing WV?")
			end

			local activeWavelengths = fakeWavelengths
			for i, v in pairs(devicesByWv) do
				local targetWavelength = i:gsub("%.", "")
				targetWavelength = tonumber(targetWavelength)

				local present = false
				for ii, vv in pairs(activeWavelengths) do
					if ii - vv >= targetWavelength and ii + vv <= targetWavelength then present = true break end
				end
				if present then continue end

				activeWavelengths[i] = v.strength
			end

			table.insert(lastActionTasks[player],
				_binder.tellSomethingPredicted("YouCanDoTheWavelengthAnimNow", player, 0.8, { wavelength = wv, trackedWavelengths = activeWavelengths }))

			require(radio.RadioData).Wavelength = "-00.000"

		else
			table.insert(lastActionTasks[player], task.delay(0.32, function()
				_audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2)
				task.wait(0.07)
				_audio.playOnce(rs.Sounds.Radio, "TurnedOn", player.Character.WalkieTalkie, 0.37)
			end))

			_checker.RemoveBlock(player, "ChangingWavelength")
			_checker.AddBlock(player, "PullingBackRadio", 3, "RADIO")

			knobConnects[player]:Disconnect()

			table.insert(lastActionTasks[player], task.delay(0.35, function()
				local wavelength = rs.RemoteEvents.Radio.ChangeWavelengthEvent:InvokeClient(player)
				wavelength = wavelength:gsub("%.", "")
				wavelength = math.clamp(wavelength, serverConfig.MinimalWavelength, serverConfig.MaximumWavelength)

				local wavelengthNumber = wavelength

				wavelength = tostring(wavelength)
				wavelength = wavelength:sub(1, #wavelength - 3).. ".".. wavelength:sub(#wavelength - 2)

				local radio = player.Character.WalkieTalkie
				local radioData = radio.RadioData
				require(radioData).Wavelength = wavelength

				local devices = nil
				local connected = nil

				for i, v in pairs(devicesByWv) do
					local targetWv = i:gsub("%.", "")
					targetWv = tonumber(targetWv)
					if wavelengthNumber >= targetWv - v.strength and wavelengthNumber <= targetWv + v.strength then devices = v connected = i break end
				end

				if devices then
					require(radioData).ClosestConnectedWv = connected
					table.insert(devices, radio)

					print("Player radio (".. player.Name.. ") connected to wavelength ".. connected)
				else
					require(radioData).ClosestConnectedWv = require(radioData).Wavelength
					devicesByWv[require(radioData).ClosestConnectedWv] = {radio, strength = playerRadioStrength}

					print("New radio node ".. require(radioData).Wavelength.. " has been created for player radio (".. player.Name.. ")")
				end
			end))

			radioAnimations[player]:Stop(0.34)
			local anim = _animation.new(_animlist.GetAnimation("ChoosingWavelengthFinished"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
				priority = Enum.AnimationPriority.Action2,
				speed = 1.2
			})

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

		end
	end,
	["ALT_INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		cleanUpOldActionTasks(player)

		_binder.tellSomething("InputHandled", player, "ALT_INTERACT", "RADIO")
		_checker.AddBlock(player, "AttemptingPing", 2, "RADIO", true)

		local anim = _animation.new(_animlist.GetAnimation("AttemptingPingRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function() _checker.RemoveBlock(player, "AttemptingPing") end,
			priority = Enum.AnimationPriority.Action2
		})

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.46)
		anim:Play(0.3)

		table.insert(lastActionTasks[player], task.delay(0.46, function() _audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2) end))

		table.insert(lastActionTasks[player], task.delay(0.5, function()
			_audio.playOnce(rs.Sounds.Radio, "AttemptingPing", player.Character.WalkieTalkie, 0.6)
			radioPing(player.Character.WalkieTalkie)
		end))
	end,
	["RADIO"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end

		cleanUpOldActionTasks(player)
		_binder.tellSomething("InputHandled", player, "RADIO", "RADIO")

		if _checker.HasBlock(player, "RadioPulledOut") then
			local radio = player.Character.WalkieTalkie
			if require(radio.RadioData).Sending then
				table.insert(lastActionTasks[player], task.delay(0.4, function()
					toggleRadio(radio)
				end))

				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOffAndPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
					priority = Enum.AnimationPriority.Action2,
					speed = 0.87
				})

				local predictTime = anim.animTrack.Length - 0.5
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledBack", player, predictTime))
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioTurned", player, predictTime, false))

				local char = player.Character
				local rightArmRadio = char["Right Arm"].WalkieTalkie
				local torsoRadio = char["Torso"].WalkieTalkie

				for _, v in ipairs(pls:GetPlayers()) do
					table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
							"AnimateFlashlight", v, 0.64,
							torsoRadio, rightArmRadio,
							char.Torso["Right Shoulder"], 0.12, 0.4))
				end

				playRandomSound(radio, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO", true)
				_checker.RemoveBlock(player, "RadioPulledOut")
			else
				local anim = _animation.new(_animlist.GetAnimation("RadioPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
					priority = Enum.AnimationPriority.Action2
				})

				local predictTime = anim.animTrack.Length - 0.34
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledBack", player, predictTime))

				local char = player.Character
				local rightArmRadio = char["Right Arm"].WalkieTalkie
				local torsoRadio = char["Torso"].WalkieTalkie

				for _, v in ipairs(pls:GetPlayers()) do
					table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
							"AnimateFlashlight", v, 0.54,
							torsoRadio, rightArmRadio,
							char.Torso["Right Shoulder"], 0.12, 0.4))
				end

				playRandomSound(radio, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO", true)
				_checker.RemoveBlock(player, "RadioPulledOut")
			end
		else
			local anim = _animation.new(_animlist.GetAnimation("RadioPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.AddBlock(player, "RadioPulledOut", 2, "RADIO", false)
					_checker.RemoveBlock(player, "RadioBeingPulledOut")
				end,
				priority = Enum.AnimationPriority.Action2
			})

			local char = player.Character
			local rightArmRadio = char["Right Arm"].WalkieTalkie
			local torsoRadio = char["Torso"].WalkieTalkie

			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.34,
						rightArmRadio, torsoRadio,
						char.Torso["Right Shoulder"], 0.12, 0.4))
			end

			local predictTime = anim.animTrack.Length - 0.34
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledOut", player, predictTime))

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "RadioBeingPulledOut", 3, "RADIO", true)
		end
	end,
	["USE_ITEM"] = function(player, state)
		if _checker.HasBlock(player, "TurningRadio") then return end
		if _checker.HasBlock(player, "RadioBeingPulledOut") and checkForPullOutAnim(player) then
			local oldPullOut = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("RadioPullOut"))
			if not oldPullOut then return end

			cleanUpOldActionTasks(player)

			_binder.tellSomething("InputHandled", player, "USE_ITEM", "RADIO")
			_checker.AddBlock(player, "TurningRadio", 3, "RADIO", false)

			local timePos = oldPullOut.animTrack.TimePosition
			oldPullOut:Stop(0.5 - timePos, false)
			if radioAnimations[player] then radioAnimations[player]:Stop(0) end

			local anim = _animation.new(_animlist.GetAnimation("RadioPullOutAndOn"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					_checker.AddBlock(player, "RadioPulledOut", 2, "RADIO", false)
					_checker.RemoveBlock(player, "RadioBeingPulledOut")
					_checker.RemoveBlock(player, "TurningRadio")
				end,
				priority = Enum.AnimationPriority.Action2
			})

			local char = player.Character
			local rightArmRadio = char["Right Arm"].WalkieTalkie
			local torsoRadio = char["Torso"].WalkieTalkie

			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
						"AnimateFlashlight", v, 0.34 - timePos,
						rightArmRadio, torsoRadio,
						char.Torso["Right Shoulder"], 0.12, 0.4))
			end

			local predictTime = anim.animTrack.Length - 0.55 - timePos
			table.insert(lastActionTasks[player], task.delay(predictTime, function()
				toggleRadio(player.Character.WalkieTalkie)
			end))

			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledOut", player, predictTime + 0.2))
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioTurned", player, predictTime, true))

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - (timePos + 0.3))
			anim:Play(0.5 - timePos, timePos)
		else
			if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
			if not _checker.HasBlock(player, "RadioPulledOut") then return end

			cleanUpOldActionTasks(player)

			_checker.AddBlock(player, "TurningRadio", 3, "RADIO", false)

			local radio = player.Character.WalkieTalkie
			if require(radio.RadioData).Sending then
				table.insert(lastActionTasks[player], task.delay(0.3, function()
					toggleRadio(radio)
				end))
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioTurned", player, 0.6, false))

				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOff"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "TurningRadio") end,
					priority = Enum.AnimationPriority.Action2,
					speed = 0.87
				})

				playRandomSound(radio, anim.animTrack.Length - 0.2)
				anim:Play(0.34)
			else
				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOn"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "TurningRadio") end,
					priority = Enum.AnimationPriority.Action2,
					speed = 0.87
				})

				table.insert(lastActionTasks[player], task.delay(0.52, function()
					toggleRadio(radio)
				end))
				_binder.tellSomething("RadioTurned", player, true)

				playRandomSound(radio, anim.animTrack.Length - 0.2)
				anim:Play(0.34)
			end
		end
	end,
	["THROW"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		cleanUpOldActionTasks(player)
		_binder.tellSomething("InputHandled", player, "THROW", "RADIO")

		_checker.AddBlock(player, "Throwing", 3, "RADIO", true)
		_checker.RemoveBlock(player, "RadioPulledOut")

		_walk.ChangeAdditionalSpeed(player, "Throwing", -7)

		local anim = _animation.new(_animlist.GetAnimation("RadioPreparingThrow"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				task.spawn(function() player.Character.WalkieTalkie:SetNetworkOwner(player) end)

				local additionalThrowStrength = math.clamp(math.asin(player.Character.Head.CFrame.LookVector.Y), 0, 0.4)
				if additionalThrowStrength < 0.03 then
					additionalThrowStrength = math.abs(additionalThrowStrength)

					_animation.new(_animlist.GetAnimation("RadioUnderhandThrow"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Throwing")
							_walk.RemoveAdditionalSpeed(player, "Throwing")
						end,
						priority = Enum.AnimationPriority.Action2,
						speed = 1.2
					}):Play(0.5)

					local walkieTalkie = player.Character.WalkieTalkie
					walkieTalkie.Parent = workspace.DroppedItems
					task.spawn(function() walkieTalkie:SetNetworkOwner(player) end)

					local throwStrength = 0.35 + additionalThrowStrength
					_binder.tellSomethingPredicted("RadioThrownOut", player, 0.75, walkieTalkie, throwStrength)

					task.delay(0.75, function()
						print("Throwing (UNDERHAND) item RADIO with throwStrength.. ".. throwStrength)
						throwRadio(player, walkieTalkie)

						walkieTalkie.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 15 * throwStrength) + Vector3.new(0, 12, 0)
						task.spawn(function() walkieTalkie:SetNetworkOwner(player) end)

						walkieTalkie:ApplyImpulse(
							((player.Character.HumanoidRootPart.CFrame.LookVector * 15 * throwStrength)
							+ Vector3.new(0, 9 * throwStrength, 0)) * 2)

						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.UpVector * 6)
						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.RightVector * 6)
						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.LookVector * 6)
					end)
				else
					_animation.new(_animlist.GetAnimation("RadioOverhandThrow"), player.Character.Humanoid.Animator, {
						eventCallback = _animation.AnimationEvents.Stopped,
						responseCallback = function()
							_checker.RemoveBlock(player, "Throwing")
							_walk.RemoveAdditionalSpeed(player, "Throwing")
						end,
						priority = Enum.AnimationPriority.Action2,
						speed = 1.2
					}):Play(0.5)

					local walkieTalkie = player.Character.WalkieTalkie
					walkieTalkie.Parent = workspace.DroppedItems
					task.spawn(function() walkieTalkie:SetNetworkOwner(player) end)

					local throwStrength = 0.44 + additionalThrowStrength
					_binder.tellSomethingPredicted("RadioThrownOut", player, 0.75, walkieTalkie, throwStrength)

					task.delay(0.75, function()
						print("Throwing (OVERHAND) item RADIO with throwStrength.. ".. throwStrength)
						throwRadio(player, walkieTalkie)

						walkieTalkie.Velocity = (player.Character.HumanoidRootPart.CFrame.LookVector * 17 * throwStrength) + Vector3.new(0, 16, 0)
						task.spawn(function() walkieTalkie:SetNetworkOwner(player) end)

						walkieTalkie:ApplyImpulse(
							((player.Character.HumanoidRootPart.CFrame.LookVector * 17 * throwStrength)
							+ Vector3.new(0, 8 * throwStrength, 0)) * 3)
						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.UpVector * 24)
						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.RightVector * 9)
						walkieTalkie:ApplyAngularImpulse(walkieTalkie.CFrame.LookVector * 9)
					end)
				end
			end,
			priority = Enum.AnimationPriority.Action2,
			speed = 1.2
		})

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
		anim:Play(0.5)
	end,
	["DISCARD"] = function(player)
		if not _checker.HasBlock(player, "RadioPulledOut") then return end
		if _checker.IsBlocked(player, 3, false) or _checker.HasBlock(player, "Discarding") then return end

		_checker.AddBlock(player, "Discarding", 2, "INVENTORY", false)
		_binder.tellSomething("InputHandled", player, "DISCARD", "RADIO")

		for _, v in ipairs(_checker.CurrentBlocks[player]) do
			if v.blockGroup == "RADIO" then _checker.RemoveBlock(player, v.identifier) end
		end

		for _, v in ipairs(_animation.CachedInstances[player.Character.Humanoid.Animator]) do
			if v.priority ~= Enum.AnimationPriority.Action2 then continue end
			v:Stop(0.25, false)
 		end

		local anim = _animation.new(_animlist.GetAnimation("DiscardRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			priority = Enum.AnimationPriority.Action2,
			speed = 1.32
		})

		local char = player.Character
		local walkieTalkie = char.WalkieTalkie

		local connects = {}
		table.insert(lastActionTasks[player], task.delay(0.81, function()
			char["Torso"].WalkieTalkie.Part1 = nil
			char["Torso"].WalkieTalkie.Enabled = false
			char["Right Arm"].WalkieTalkie.Part1 = nil
			char["Right Arm"].WalkieTalkie.Enabled = false
			char["Left Arm"].WalkieTalkie.Part1 = nil
			char["Left Arm"].WalkieTalkie.Enabled = false

			walkieTalkie.CanCollide = true
			walkieTalkie.CanTouch = true
			walkieTalkie.CanQuery = true
			walkieTalkie.AudioCanCollide = true

			walkieTalkie.Parent = workspace.DroppedItems
			require(player.InventoryData).HasRadio = false

			local touchConnect = walkieTalkie.Touched:Connect(function(hit)
				local params = RaycastParams.new()
				params.RespectCanCollide = true

				local soundPos = hit
				local raycast = workspace:Raycast(walkieTalkie.Position, walkieTalkie.Position - hit.Position)
				if raycast then
					local soundBrick = Instance.new("Part")
					soundBrick.Name = "ThrowSoundPos"
					soundBrick.Transparency = 1
					soundBrick.CanCollide = false
					soundBrick.CanTouch = false
					soundBrick.AudioCanCollide = false
					soundBrick.CanQuery = false
					soundBrick.CastShadow = false
					soundBrick.Position = raycast.Position:Lerp(walkieTalkie.Position, 0.7)
					soundBrick.Parent = hit

					soundPos = soundBrick
					task.delay(10, function() soundBrick:Destroy() end)
				end

				local chance = math.random(1, 100)
				if chance <= 3 then
					local anotherChance = math.random(1, 10)
					if anotherChance == 1 then
						radioPing(walkieTalkie)
					else
						toggleRadio(walkieTalkie)
					end
				end

				_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
				if math.random() > 0.5 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
			end)

			connects[1] = touchConnect
			connects[2] = walkieTalkie.Destroying:Once(function() touchConnect:Disconnect() end)
			droppedItemConnects[walkieTalkie] = connects

			task.spawn(function() walkieTalkie:SetNetworkOwner(player) end)
			walkieTalkie.Velocity = char.HumanoidRootPart.CFrame.LookVector * -40 + Vector3.new(0, 10, 0)
		end))

		table.insert(lastActionTasks[player],
			_binder.tellSomethingPredicted("RadioDiscarded", player, 0.81, walkieTalkie))
		table.insert(lastActionTasks[player], task.delay(anim.animTrack.Length - 0.25, function()
			_checker.RemoveBlock(player, "Discarding")
		end))

		anim:Play(0.25)
	end
}

_binder.Subscribe("PullBackFlashlightPullOutRadio", function(player)
	_checker.AddBlock(player, "RadioBeingPulledOut", 3, "RADIO", true)

	local anim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("PutBackFlashPullOutRadio"))
	if not anim then
		_checker.RemoveBlock(player, "RadioBeingPulledOut")
		return
	end

	local timePos = anim.animTrack.TimePosition

	local predictTime = anim.animTrack.Length - 0.37
	table.insert(lastActionTasks[player], task.delay(predictTime, function()
		_checker.RemoveBlock(player, "RadioBeingPulledOut")
		_checker.AddBlock(player, "RadioPulledOut", 2, "RADIO", false)
	end))

	local char = player.Character
	local torsoRadio = char["Torso"].WalkieTalkie
	local rightArmRadio = char["Right Arm"].WalkieTalkie

	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 1.43 - timePos,
				rightArmRadio, torsoRadio,
				char.Torso["Right Shoulder"], 0.12, 0.4))
	end

	table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledOut", player, predictTime))

	playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
end, true)

local function pullBackRadioPullOutFlash(player)
	if _checker.IsBlockedExceptBatch(player, 2, {"PullingBackRadio", "Crouching"}, false) then return end

	local oldAnim
	local timeLim

	oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("RadioPullBack"))
	timeLim = 0.85
	if not oldAnim then
		oldAnim = _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("RadioTurnOffPullBack"))
		timeLim = 0.9

		if not oldAnim or oldAnim.animTrack.TimePosition < 0.5 then return end
	end

	local timePos = oldAnim.animTrack.TimePosition
	if timePos > timeLim then return end

	if _animation.GetAnimInstById(player.Character.Humanoid.Animator, _animlist.GetAnimation("PutBackRadioPullOutFlash")) then return end

	cleanUpOldActionTasks(player)
	_binder.tellSomething("InputHandled", player, "FLASHLIGHT", "FLASHLIGHT")

	oldAnim:Stop(timeLim + 0.2 - timePos, false)

	local anim =
		_animation.new(_animlist.GetAnimation("PutBackRadioPullOutFlash"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			priority = Enum.AnimationPriority.Action3
		})
	anim:Play(timeLim + 0.2 - timePos, timeLim + 0.2 - timePos)

	local char = player.Character
	local torsoRadio = char["Torso"].WalkieTalkie
	local rightArmRadio = char["Right Arm"].WalkieTalkie

	for _, v in ipairs(pls:GetPlayers()) do
		table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimateFlashlight", v, 0.5 - timePos,
				torsoRadio, rightArmRadio,
				char.Torso["Right Shoulder"], 0.12, 0.4))
	end

	table.insert(lastActionTasks[player], task.delay(0.9 - timePos, function()
		_checker.RemoveBlock(player, "RadioPulledOut")
		_checker.RemoveBlock(player, "PullingBackRadio")
	end))
	table.insert(lastActionTasks[player], _binder.tellSomethingPredicted("RadioPulledBack", player, 0.9 - timePos))

	_binder.tellSomethingBindable("PullBackRadioPullOutFlashlight", player)
end

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if not require(player.InventoryData).HasRadio then return end
	if require(player.PlayerData).CurrentItem ~= "NONE" then
		if _checker.IsBlockedExceptBatch(player, 2, {
			require(player.PlayerData).CurrentItem.Name.. "Equipped",
			"Crouching", "RadioAdditional"}, false) then return end
		if control.action == "RADIO" then additionalRadio(player) end
	end

	if control.action == "FLASHLIGHT" and _checker.HasBlock(player, "PullingBackRadio") then
		pullBackRadioPullOutFlash(player)
		return
	end

	if control.owner ~= "RADIO" then return end
	if _checker.HasBlockOfGroup(player, "FLASHLIGHT") then return end

	actions[control.action](player, state)
end)

local stillHearableDist = serverConfig.StillAudibleNearest
local actuallyAudibleDist = serverConfig.MaxHearableNearestChat
local noDistortionDist = serverConfig.NoDistortionNearestChat
local distortionPerNStuds = serverConfig.DistortionPerNStuds
local avgMessageSize = serverConfig.AverageMessageSize

local vowels = {"A", "E", "O", "I", "U"}
local function sendNearest(player, message, yelling)
	for _, v in ipairs(pls:GetPlayers()) do
		if not v.Character then continue end

		local dist = (v.Character.HumanoidRootPart.Position - player.Character.HumanoidRootPart.Position).Magnitude
		if yelling then dist /= serverConfig.YellDistanceIncrease end

		if dist < actuallyAudibleDist then
			local usedDistortion = 0
			local distortionAmount = math.ceil(dist / distortionPerNStuds * #message / avgMessageSize)
			local formattedMessage = ""

			if dist > noDistortionDist then
				for i = 1, #message do
					-- first letter never gets distorted
					if i == 1 then formattedMessage = formattedMessage.. message:sub(i, i) continue end
					if usedDistortion < distortionAmount and math.random() > distortionAmount / #message then
						usedDistortion += 1
						formattedMessage = formattedMessage.. "-"
					else
						formattedMessage = formattedMessage.. message:sub(i, i)
					end
				end

				if yelling then distortionAmount /= serverConfig.YellHearabilityIncrease end
			else
				formattedMessage = message
			end

			local anyLetterUnformatted = string.match(message, "[%w%s]")
			if not anyLetterUnformatted then
				if math.random() > 0.4 then
					rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player,
					" [UNKNOWN ".. string.upper(require(player.PlayerData).CharacterGender) .."]: [INAUDIBLE]", true, false)
				else
					rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [???]: [INAUDIBLE]", true, false)
				end
				continue
			end

			if #formattedMessage > serverConfig.MaxMessageLength then
				local rest = formattedMessage:sub(serverConfig.MaxMessageLength, serverConfig.MaxHardMessageLength)
				formattedMessage = formattedMessage:sub(1, serverConfig.MaxMessageLength - 1)

				rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. player.DisplayName.. "]: ".. formattedMessage, true, yelling)
				task.delay(8, function()
					rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. player.DisplayName.. "]: ".. rest, true, yelling)
				end)
			else
				rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. player.DisplayName.. "]: ".. formattedMessage, true, yelling)
			end

		elseif dist < stillHearableDist then
			if math.random() > 0.6 then
				rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player,
				" [UNKNOWN ".. string.upper(require(player.PlayerData).CharacterGender) .."]: [INAUDIBLE]", true, false)
			else
				rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [???]: [INAUDIBLE]", true, false)
			end

		end
	end
end

pls.PlayerAdded:Connect(function(player)
	lastActionTasks[player] = {}

	player.CharacterAppearanceLoaded:Connect(function(character)
		task.spawn(function()
			local radio = character:WaitForChild("WalkieTalkie")
			local radioData = script.RadioData:Clone()

			radioData.Parent = radio

			local devices = nil
			local connected = nil
			local currWv = require(radioData).Wavelength:gsub("%.", "")
			currWv = tonumber(currWv)

			for i, v in pairs(devicesByWv) do
				local targetWv = i:gsub("%.", "")
				targetWv = tonumber(targetWv)
				if currWv >= targetWv - v.strength and currWv <= targetWv + v.strength then devices = v connected = i break end
			end

			if devices then
				require(radioData).ClosestConnectedWv = connected
				table.insert(devices, radio)

				print("Player radio (".. player.Name.. ") setup and connected to wavelength ".. connected)
			else
				require(radioData).ClosestConnectedWv = require(radioData).Wavelength
				devicesByWv[require(radioData).ClosestConnectedWv] = {radio, strength = playerRadioStrength}

				print("New radio node ".. require(radioData).Wavelength.. " has been created for player radio (".. player.Name.. ")")
			end
		end)

		local death;
		local destroyed;
		-- TODO: the same for pain
		death = character.Humanoid.Died:Once(function()
			destroyed:Disconnect()

			rs.RemoteEvents.Radio.ChatMessageBrokenEvent:FireAllClients(player)
		end)

		destroyed = character.Destroying:Once(function()
			death:Disconnect()

			rs.RemoteEvents.Radio.ChatMessageBrokenEvent:FireAllClients(player)
		end)
	end)

	player.Chatted:Connect(function(message, recipient)
		if not player.Character then return end

		local onlyLettersAndNumbers = string.match(message, "[%w%s]")
		if not onlyLettersAndNumbers then return end

		local yelling = false

		local checkForYelling = string.match(message, "[%w%s!]+")
		if checkForYelling:sub(#checkForYelling, #checkForYelling) == "!" then yelling = true end

		message = string.match(message, "[%w%s,.!?]+")
		if not message then return end

		if yelling then
			message = string.upper(message)
			local formattedMessage = ""

			for i = 1, #message do
				local symbol = message:sub(i, i)
				if table.find(vowels, symbol) then
					local multiplication = math.random(2, 4)
					formattedMessage = formattedMessage.. string.rep(symbol, multiplication)
				else
					formattedMessage = formattedMessage.. symbol
				end
			end

			message = formattedMessage
		end

		local radio = player.Character:FindFirstChild("WalkieTalkie")
		if radio and require(radio.RadioData).Sending then
			_audio.playOnce(rs.Sounds.Radio, "Sending", player.Character.WalkieTalkie, 0.27)
			for _, v in ipairs(pls:GetPlayers()) do
				if not require(v.InventoryData).HasRadio then continue end

				local wavelength = require(radio.RadioData).Wavelength
				local success, distortion = approximateWavelength(require(radio.RadioData).Wavelength, wavelength)

				if wavelength and success then
					local distortionAmount = math.ceil(#message * distortion / 10)
					local usedDistortion = 0

					local formattedMessage = ""
					for i = 1, #message do
						if i == 1 then formattedMessage = formattedMessage.. message:sub(i, i) continue end
						if usedDistortion < distortionAmount and math.random() > distortionAmount / #message then
							usedDistortion += 1
							formattedMessage = formattedMessage.. "#"
						else
							formattedMessage = formattedMessage.. message:sub(i, i)
						end
					end
					message = formattedMessage

					_audio.playOnce(rs.Sounds.Radio, "Message", v.Character.WalkieTalkie, 0.5)
					-- TODO: check for signal quality and other factors, and apply it to the message, respectively
					if #message > serverConfig.MaxMessageLength then
						local rest = message:sub(serverConfig.MaxMessageLength, serverConfig.MaxHardMessageLength)
						message = message:sub(1, serverConfig.MaxMessageLength - 1)

						rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. wavelength.. "]: ".. message, false, yelling)
						task.delay(8, function()
							rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. wavelength.. "]: ".. rest, false, yelling)
						end)
					else
						rs.RemoteEvents.Radio.ChatMessageSentEvent:FireClient(v, player, " [".. wavelength.. "]: ".. message, false, yelling)
					end

				else
					sendNearest(player, message, yelling)
				end
			end
		else
			sendNearest(player, message, yelling)
		end
	end)
end)

local function ReplicateSound(originalSound: Sound): Sound
	local clone: Sound = originalSound:Clone()
	clone.Looped = originalSound.Looped

	local owner = Instance.new("ObjectValue", clone)
	owner.Name = "OriginalSound"
	owner.Value = originalSound

	for _, v in ipairs(originalSound:GetChildren()) do
		local sfxClone = v:Clone()
		sfxClone.Parent = clone
	end

	local effect = Instance.new("DistortionSoundEffect", clone)
	effect.Level = 0.35
	effect.Enabled = true

	if clone.Playing then
		clone:Play()
		clone.TimePosition = originalSound.TimePosition
	end

	return clone
end

local function HandleSoundReplication(sounds, soundsFolder, radioToReplicateFrom)
	local soundsReplicated = sounds
	for _, v in ipairs(soundsFolder:GetChildren()) do
		local originalSound = v.OriginalSound.Value
		for ii, vv in ipairs(soundsReplicated) do
			if vv == originalSound then table.remove(soundsReplicated, ii) break end
		end
		v:Destroy() -- this sound has no original sound in the replicated pool, therefore isn't heard anymore. get rid of it.
	end

	for _, originalSound in ipairs(soundsReplicated) do
		local clone = ReplicateSound(originalSound)
		clone.Parent = soundsFolder

		local sender = Instance.new("ObjectValue", clone)
		sender.Name = "Sender"
		sender.Value = radioToReplicateFrom

		local origin = radioToReplicateFrom

		local silenced = false
		local connects = {}
		connects[1] = rns.Heartbeat:Connect(function()
			if math.random() < 0.02 then
				clone.Playing = false
				silenced = true
				task.delay(math.random(0.3, 0.6), function() silenced = false end)
			end
			if not clone.Playing and originalSound.Playing and not silenced then
				clone.Playing = true
				clone.TimePosition = originalSound.TimePosition
			elseif clone.Playing and not originalSound.Playing then
				clone.Playing = false
				clone.TimePosition = originalSound.TimePosition
			end

			local soundOrigin = originalSound:FindFirstAncestorWhichIsA("BasePart")
			if not soundOrigin then
				clone:Destroy()
				for _, v in ipairs(connects) do v:Disconnect() end
			else
				clone.Volume = math.clamp(1 / (origin.Position - soundOrigin.Position).Magnitude, 0, 0.2)
			end
		end)

		connects[2] = originalSound:GetPropertyChangedSignal("PlaybackSpeed"):Connect(function() clone.PlaybackSpeed = originalSound.PlaybackSpeed end)
		connects[3] = originalSound.Paused:Connect(function() clone:Pause() end)
		connects[4] = originalSound.Resumed:Connect(function()
			clone:Resume()
			clone.TimePosition = originalSound.TimePosition
		end)

		connects[5] = originalSound.Destroying:Once(function()
			clone:Destroy()
			for _, v in ipairs(connects) do v:Disconnect() end
		end)
	end
end

local function HandleRadioRetranslation(retranslatingRadio, sounds, wavelength)
	local retranslateTo = devicesByWv[wavelength]
	if not retranslateTo then warn("Attempted to retranslate sounds, but wavelength was empty?") return end

	for _, v in ipairs(retranslateTo) do
		if v == retranslatingRadio then continue end
		HandleSoundReplication(sounds, GetOrCreateSoundsFolder(v), retranslatingRadio)
	end
end

local transformByAnimation = {}
local speeds = {
	["WalkieTalkieCrouchedPickUp"] = 1.1,
	["WalkieTalkieCrouchedTurnOffPickUp"] = 1.2,
	["WalkieTalkiePickUp"] = 1,
	["WalkieTalkieTurnOffPickUp"] = 1
}

task.spawn(function()
	local animationsToGrabTransform =
		{"WalkieTalkieCrouchedPickUp", "WalkieTalkieCrouchedTurnOffPickUp", "WalkieTalkiePickUp", "WalkieTalkieTurnOffPickUp"}

	local animRig = ss.Rigs.FemaleRig:Clone()
	animRig.PrimaryPart.Anchored = true
	animRig.PrimaryPart.Position = Vector3.new()
	animRig.Parent = workspace

	for _, v in ipairs(animRig.Welds:GetChildren()) do
		local partToWeldToR = v.Weld.Value
		local partToWeldToC = animRig:FindFirstChild(partToWeldToR.Name)
		local motor6D = partToWeldToR:FindFirstChild(v.Name)
		local c0 = motor6D.C0
		local newCf = partToWeldToC.CFrame * c0

		motor6D:Destroy()
		v.CFrame = newCf

		local newMotor6D = Instance.new("Motor6D")
		newMotor6D.Name = v.Name
		newMotor6D.Part0 = partToWeldToC
		newMotor6D.Part1 = v
		newMotor6D.Parent = partToWeldToC

		newMotor6D.C0 = c0

		v.Parent = animRig
		v.Weld:Destroy()
	end

	for _, v in ipairs(animationsToGrabTransform) do
		local animId = _animlist.GetAnimation(v)
		local sequence = sp:GetAnimationClipAsync(animId)
		local times = {}

		for _, keyframe in ipairs(sequence:GetKeyframes()) do
			for _, descendant in ipairs(keyframe:GetDescendants()) do
				if descendant:IsA("Pose") and descendant.Name == "WalkieTalkie" then
					table.insert(times, keyframe.Time)
					break
				end
			end
		end

		table.sort(times)
		local desiredPosition = 0.6 / speeds[v] or 1
		for _, vv in ipairs(times) do
			if vv ~= 0 then desiredPosition = vv break end
		end

		local anim = Instance.new("Animation")
		anim.AnimationId = animId

		local track = animRig.Humanoid.Animator:LoadAnimation(anim)
		track:Play(0)
		track:AdjustSpeed(0)
		track.TimePosition = desiredPosition

		rns.Heartbeat:Wait()

		transformByAnimation[animId] = {desiredPosition, animRig["Right Arm"].WalkieTalkie.Transform}
		print("Successfully cached Transform data for animation ".. v)

		track:Stop(0)
		anim:Destroy()
		track:Destroy()

		rns.Heartbeat:Wait()
	end

	animRig:Destroy()
	print(transformByAnimation)
	print("Radio pick up animations Transform preloading job done")
end)

local playerPickUpAnims = {}
_binder.Subscribe("PickingUpWalkieTalkie", function(player, walkieTalkie, anim)
	playerPickUpAnims[player] = anim
	local char = player.Character

	local walkieTalkieMotor = player.Character["Right Arm"].WalkieTalkie

	task.delay(0.6, function()
		if not playerPickUpAnims[player] then return end
		walkieTalkie.CanCollide = false
		walkieTalkie.Parent = char

		if droppedItemConnects[walkieTalkie] then
			for _, v in ipairs(droppedItemConnects[walkieTalkie]) do v:Disconnect() end
		end
	end)

	local torsoRadio = char.Torso.WalkieTalkie
	local rightArmRadio = char["Right Arm"].WalkieTalkie

	if require(walkieTalkie.RadioData).Sending then
		task.delay(2.4, function() if not playerPickUpAnims[player] then return end
			require(player.InventoryData).HasRadio = true end)

		local desiredTimePosition, goalTransform = transformByAnimation[anim.animationId][1], transformByAnimation[anim.animationId][2]
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimatePickUp", v, desiredTimePosition - 0.2,
				walkieTalkie, goalTransform, walkieTalkieMotor, char.Torso["Right Shoulder"], 0.2))
		end

		task.delay(1.58, function()
			if not playerPickUpAnims[player] then return end
			toggleRadio(walkieTalkie)
		end)

		task.delay(0.7, function()
			if not playerPickUpAnims[player] then return end

			_binder.tellSomethingPredicted("RadioPickedUp", player, 1.6)
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 1.18,
					torsoRadio, rightArmRadio,
					char.Torso["Right Shoulder"],
					0.12, 0.5))
			end
		end)
	else
		task.delay(1.4, function() if not playerPickUpAnims[player] then return end
			require(player.InventoryData).HasRadio = true end)

		local desiredTimePosition, goalTransform = transformByAnimation[anim.animationId][1], transformByAnimation[anim.animationId][2]
		for _, v in ipairs(pls:GetPlayers()) do
			table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
				"AnimatePickUp", v, desiredTimePosition - 0.2,
				walkieTalkie, goalTransform, walkieTalkieMotor, char.Torso["Right Shoulder"], 0.2
			))
		end

		task.delay(0.7, function()
			if not playerPickUpAnims[player] then return end

			_binder.tellSomethingPredicted("RadioPickedUp", player, 1.08)
			for _, v in ipairs(pls:GetPlayers()) do
				table.insert(lastActionTasks[player], _binder.tellSomethingPredicted(
					"AnimateFlashlight", v, 0.74,
					torsoRadio, rightArmRadio,
					char.Torso["Right Shoulder"],
					0.12, 0.5))
			end
		end)
	end
end, true)

_binder.answer("PickUpAttemptWalkieTalkie", function(player, item)
	if item.IsBroken.Value then return false end
	if require(player.InventoryData).HasRadio then return false end
	return true
end, true)

_binder.Subscribe("BrokeWalkieTalkiePickUp", function(player)
	playerPickUpAnims[player] = nil
	player.Character.Torso.WalkieTalkie.Part1 = nil
	player.Character.Torso.WalkieTalkie.Enabled = false
	player.Character["Right Arm"].WalkieTalkie.Part1 = nil
	player.Character["Right Arm"].WalkieTalkie.Enabled = false
	player.Character["Left Arm"].WalkieTalkie.Part1 = nil
	player.Character["Left Arm"].WalkieTalkie.Enabled = false

	for _, v in ipairs(pls:GetPlayers()) do
		_binder.tellSomething("KillMotors", v, {
			player.Character["Right Arm"].WalkieTalkie,
			player.Character["Left Arm"].WalkieTalkie,
			player.Character.Torso.WalkieTalkie})
	end
end, true)

-- TODO: replace this with map manager
local potentialSoundsToRelay = {}
workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("Sound") then table.insert(potentialSoundsToRelay, descendant) end
end)

workspace.DescendantRemoving:Connect(function(descendant)
	if descendant:IsA("Sound") then
		table.remove(potentialSoundsToRelay, table.find(potentialSoundsToRelay, descendant))
	elseif descendant.Name == "WalkieTalkie" then
		if not descendant:FindFirstChild("RadioData") then return end
		local connected = require(descendant.RadioData).ClosestConnectedWv

		table.remove(devicesByWv[connected], table.find(devicesByWv[connected], descendant))
		if #devicesByWv[connected] == 0 then table.remove(devicesByWv, table.find(devicesByWv, connected)) end
	end
end)

local updateRadiosTime = 0.1
local currentTime = 0
rns.Heartbeat:Connect(function(deltaTime)
	currentTime += deltaTime
	if currentTime < updateRadiosTime then return end

	currentTime -= updateRadiosTime
	for i, v in pairs(droppedSendingRadios) do
		local soundsToRelay = {}
		for _, vv in ipairs(potentialSoundsToRelay) do
			local dist = (i.Position - vv:FindFirstAncestorWhichIsA("BasePart").Position).Magnitude
			if dist >= 50 then return end

			table.insert(soundsToRelay, vv)
		end

		HandleRadioRetranslation(i, soundsToRelay, v)
	end
end)

rs.RemoteEvents.Radio.UpdateRetranslatedSounds.OnServerEvent:Connect(function(player, sounds)
	if not require(player.InventoryData).HasRadio then return end
	local radio = player.Character.WalkieTalkie

	if require(radio.RadioData).Wavelength == "-00.000" then return end

	if not require(radio.RadioData).Sending then return end
	HandleRadioRetranslation(radio, sounds, require(radio.RadioData).Wavelength)
end)
