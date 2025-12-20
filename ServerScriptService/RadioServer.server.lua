local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)

local serverConfig = require(sss.ServerConfig)

local droppedSendingRadios = {}
local justDroppedRadios = {}
local sendingRadios = {}

local playerRadioStrength = 2000

local radioDwellerIdentity = {
	usesDots = false,
	usesCommas = true,
	ALWAYSdots = false,
	ALWAYScommas = false,
	usesThreeDots = true,
	capitalizes = 0.5,
	favoriteWord = "friend"
}

local radioDwellerWavelength = 30000
local fakeWavelengths = {
	[220000] = 20000, -- VERY STRONG imperial radar site the outpost uses, haha
	[134000] = 5000, -- periodic radio chatter, empire comms
	[176000] = 500, -- very weak warship comms, but VERY hurtful radio returns
	[radioDwellerWavelength] = 2000, -- radio dweller dwelling radios
}

local pingingDebounces = {}

local radioAnimations = {}
local knobConnects = {}

local function checkForPullOutAnim(player)
	local animator = player.Character.Humanoid.Animator
	local pullOut = _animlist.GetAnimation("RadioPullOut")
	for _, v in ipairs(animator:GetPlayingAnimationTracks()) do
		if v.Animation.AnimationId == pullOut and v.TimePosition <= 0.54 then return true end
	end

	return false
end

local function ApproximateWavelength(wvA, wvB) 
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

local actions = {
	["INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "ChangingWavelength"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		if state == "Began" then
			task.delay(0.26, function()
				_audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2)
				task.wait(0.07)
				_audio.playOnce(rs.Sounds.Radio, "TurnedOff", player.Character.WalkieTalkie, 0.37)

				if player.Character.WalkieTalkie:FindFirstChild("Static") then player.Character.WalkieTalkie.Static:Destroy() end

				local sound = rs.Sounds.Radio.Static:Clone()
				sound.Parent = player.Character.WalkieTalkie
				sound.Volume = 0
				sound:Play()

				ts:Create(sound, TweenInfo.new(0.6, Enum.EasingStyle.Bounce), { Volume = 0.3 }):Play()
			end)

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
					{ looped = true, priority = Enum.AnimationPriority.Idle })
					radioAnimations[player]:Play(0.24)
				end,
				priority = Enum.AnimationPriority.Action2
			})

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "ChangingWavelength", 2, "RADIO")
			_checker.AddBlock(player, "ChangingWavelengthACTUALLY", 2, "RADIO")

			local oldWv = require(player.PlayerData).RadioWavelength

			local activeWavelengths = fakeWavelengths
			for _, v in ipairs(pl:GetPlayers()) do
				if v == player then continue end
				local playerData = require(v.PlayerData)
				local targetWavelength = playerData.RadioWavelength:gsub("%.", "")
				targetWavelength = tonumber(targetWavelength)

				local present = false
				for ii, vv in pairs(activeWavelengths) do
					if ii - vv >= targetWavelength and ii + vv <= targetWavelength then present = true break end
				end
				if present then break end

				activeWavelengths[targetWavelength] = playerRadioStrength
			end

			_binder.tellSomethingPredicted("YouCanDoTheWavelengthAnimNow", player, 0.8, { wavelength = oldWv, trackedWavelengths = activeWavelengths })

			require(player.PlayerData).RadioWavelength = "-00.000"
			sendingRadios[player] = "-00.000"

		else
			if not _checker.HasBlock(player, "ChangingWavelength") then return end

			task.delay(0.28, function()
				_audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2)
				task.wait(0.07)
				_audio.playOnce(rs.Sounds.Radio, "TurnedOn", player.Character.WalkieTalkie, 0.37)

				local sound = player.Character.WalkieTalkie:FindFirstChild("Static")
				if sound then
					ts:Create(sound, TweenInfo.new(0.6, Enum.EasingStyle.Bounce), { Volume = 0 }):Play()
					task.delay(0.6, function() sound:Destroy() end)
				end
			end)

			_checker.RemoveBlock(player, "ChangingWavelength")
			_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO")

			knobConnects[player]:Disconnect()

			task.spawn(function()
				_binder.tellSomethingPredicted("RadioTurned", player, 0.35, true)
				task.wait(0.35)
				local wavelength = rs.RemoteEvents.Radio.ChangeWavelengthEvent:InvokeClient(player)
				wavelength = wavelength:gsub("%.", "")
				wavelength = math.clamp(wavelength, serverConfig.MinimalWavelength, serverConfig.MaximumWavelength)
				wavelength = tostring(wavelength)
				wavelength = wavelength:sub(1, #wavelength - 3).. ".".. wavelength:sub(#wavelength - 2)

				require(player.PlayerData).RadioWavelength = wavelength
				sendingRadios[player] = wavelength

				for _, v in ipairs(pl:GetPlayers()) do
					if not require(player.InventoryData).HasRadio or v == player then continue end
					if require(v.PlayerData).RadioWavelength == wavelength then
						_audio.playOnce(rs.Sounds.Radio, "TunedIn", v.Character.WalkieTalkie, 0.4)
					end
				end
			end)

			radioAnimations[player]:Stop(0.34)
			local anim = _animation.new(_animlist.GetAnimation("ChoosingWavelengthFinished"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
				priority = Enum.AnimationPriority.Action2
			})

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

		end
	end,
	["ALT_INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		if state ~= "Began" then return end

		_checker.AddBlock(player, "AttemptingPing", 2, "RADIO", true)

		local anim = _animation.new(_animlist.GetAnimation("AttemptingPingRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function() _checker.RemoveBlock(player, "AttemptingPing") end,
			priority = Enum.AnimationPriority.Action2
		})

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.46)
		anim:Play(0.3)

		task.delay(0.46, function() _audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2) end)

		if tick() >= pingingDebounces[player] then
			pingingDebounces[player] = tick() + 40
			task.delay(0.5, function() _audio.playOnce(rs.Sounds.Radio, "AttemptingPing", player.Character.WalkieTalkie, 0.6) end)

			local radioWvA = require(player.PlayerData).RadioWavelength
			for _, v in ipairs(pl:GetPlayers()) do
				if v == player then continue end

				local playerData = require(v.PlayerData)
				local wavelength = playerData.RadioWavelength

				local success, distance = ApproximateWavelength(radioWvA, wavelength)
				if success and distance <= 2 then
					task.spawn(function()
						_audio.playOnce(rs.Sounds.Radio, "TurnedOn", v.Character.WalkieTalkie, 0.6)
						task.wait(0.7)
						_audio.playOnce(rs.Sounds.Radio, "Pinged", v.Character.WalkieTalkie, 0.7)
						task.wait(4.5)
						_audio.playOnce(rs.Sounds.Radio, "TurnedOn", v.Character.WalkieTalkie, 0.6)
						task.wait(0.7)
						_audio.playOnce(rs.Sounds.Radio, "Pinged", v.Character.WalkieTalkie, 0.7)
						task.wait(4.5)
						_audio.playOnce(rs.Sounds.Radio, "TurnedOff", v.Character.WalkieTalkie, 0.35)
						task.wait(0.4)
						_audio.playOnce(rs.Sounds.Radio, "PingEnded", v.Character.WalkieTalkie, 0.42)
					end)
				end
			end
		end
	end,
	["RADIO"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
		if state ~= "Began" then return end

		if _checker.HasBlock(player, "RadioPulledOut") then
			if sendingRadios[player] then
				local plrWv = require(player.PlayerData).RadioWavelength

				task.delay(0.4, function()
					sendingRadios[player] = nil
					for _, v in ipairs(pl:GetPlayers()) do
						if not require(v.InventoryData).HasRadio or v == player then continue end
						if require(v.PlayerData).RadioWavelength == plrWv then
							_audio.playOnce(rs.Sounds.Radio, "TunedOut", v.Character.WalkieTalkie, 0.4)
						end
					end
				end)

				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOffAndPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
					priority = Enum.AnimationPriority.Action2
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("RadioPulledBack", player, predictTime)
				_binder.tellSomethingPredicted("RadioTurned", player, predictTime, false)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO", false)
				_checker.RemoveBlock(player, "RadioPulledOut")
			else
				local anim = _animation.new(_animlist.GetAnimation("RadioPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end,
					priority = Enum.AnimationPriority.Action2
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("RadioPulledBack", player, predictTime)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
				anim:Play(0.34)

				_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO", false)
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

			local predictTime = anim.animTrack.Length - 0.34
			_binder.tellSomethingPredicted("RadioPulledOut", player, predictTime)

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.5)
			anim:Play(0.34)

			_checker.AddBlock(player, "RadioBeingPulledOut", 2, "RADIO", true)
		end
	end,
	["USE_ITEM"] = function(player, state)
		if state ~= "Began" then return end
		if _checker.HasBlock(player, "RadioBeingPulledOut") and checkForPullOutAnim(player) then
			local oldPullOut = _animation.GetAnimationById(_animlist.GetAnimation("RadioPullOut"))
			if not oldPullOut then return end

			_checker.AddBlock(player, "TurningRadio", 2, "RADIO", false)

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

			local predictTime = anim.animTrack.Length - 0.55
			task.delay(predictTime, function()
				local plrWv = require(player.PlayerData).RadioWavelength
				sendingRadios[player] = plrWv

				for _, v in ipairs(pl:GetPlayers()) do
					if not require(player.InventoryData).HasRadio or v == player then continue end
					if require(v.PlayerData).RadioWavelength == plrWv then
						_audio.playOnce(rs.Sounds.Radio, "TunedIn", v.Character.WalkieTalkie, 0.4)
					end
				end
			end)

			_binder.tellSomethingPredicted("RadioPulledOut", player, predictTime + 0.2)
			_binder.tellSomethingPredicted("RadioTurned", player, predictTime, true)

			playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - (timePos + 0.3))
			anim:Play(0.5 - timePos, timePos)
		else
			if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
			if _checker.HasBlock(player, "TurningRadio") or not _checker.HasBlock(player, "RadioPulledOut") then return end

			_checker.AddBlock(player, "TurningRadio", 2, "RADIO", false)
			if sendingRadios[player] then
				local plrWv = require(player.PlayerData).RadioWavelength

				task.delay(0.5, function()
					sendingRadios[player] = nil
					for _, v in ipairs(pl:GetPlayers()) do
						if not require(player.InventoryData).HasRadio or v == player then continue end
						if require(v.PlayerData).RadioWavelength == plrWv then
							_audio.playOnce(rs.Sounds.Radio, "TunedOut", v.Character.WalkieTalkie, 0.4)
						end
					end
				end)
				_binder.tellSomethingPredicted("RadioTurned", player, 0.5, false)

				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOff"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "TurningRadio") end,
					priority = Enum.AnimationPriority.Action2
				})

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.43)
				anim:Play(0.27)
			else
				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOn"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "TurningRadio") end,
					priority = Enum.AnimationPriority.Action2
				})

				task.delay(anim.animTrack.Length - 0.4, function()
					local plrWv = require(player.PlayerData).RadioWavelength
					sendingRadios[player] = plrWv
					for _, v in ipairs(pl:GetPlayers()) do
						if not require(player.InventoryData).HasRadio or v == player then continue end
						if require(v.PlayerData).RadioWavelength == plrWv then
							_audio.playOnce(rs.Sounds.Radio, "TunedOut", v.Character.WalkieTalkie, 0.4)
						end
					end
				end)
				_binder.tellSomethingPredicted("RadioTurned", player, anim.animTrack.Length - 0.4, true)

				playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.43)
				anim:Play(0.27)
			end
		end
	end,
	["THROW"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		if state ~= "Began" then return end

		_checker.AddBlock(player, "Throwing", 3, "RADIO", true)
		_walk.ChangeAdditionalSpeed(player, "Throwing", -5)

		local anim = _animation.new(_animlist.GetAnimation("RadioThrow"), player.Character.Humanoid.Animator, {
			speed = 1.2,
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				_checker.RemoveBlock(player, "RadioPulledOut")
				_checker.RemoveBlock(player, "Throwing")
				_walk.RemoveAdditionalSpeed(player, "Throwing")
			end,
			priority = Enum.AnimationPriority.Action2
		})

		_binder.tellSomethingPredicted("RadioThrownOut", player, 1.24)

		local additionalThrowStrength = 0
		task.delay(0.95, function()
			local armDir = player.Character["Right Arm"].CFrame:ToObjectSpace(player.Character.HumanoidRootPart.CFrame).LookVector
			additionalThrowStrength = math.abs(math.asin(armDir.Z))
		end)

		task.delay(1.24, function()
			local walkieTalkie = player.Character.WalkieTalkie
			local weldPart = walkieTalkie.Weld.Value
			local motor6D = weldPart:FindFirstChild(walkieTalkie.Name)

			require(player.InventoryData).HasRadio = false

			walkieTalkie.CanCollide = true
			walkieTalkie.CanTouch = true
			walkieTalkie.CanQuery = true
			walkieTalkie.AudioCanCollide = true

			if sendingRadios[player] then
				droppedSendingRadios[walkieTalkie] = sendingRadios[player]
				sendingRadios[player] = nil

				local sound = rs.Sounds.Radio.Static:Clone()
				sound.Parent = walkieTalkie
				sound.Volume = 0
				sound.Looped = true

				task.delay(2, function()
					ts:Create(sound, TweenInfo.new(2, Enum.EasingStyle.Bounce), { Volume = 0.04 }):Play()
					sound:Play()
				end)
			else
				justDroppedRadios[walkieTalkie] = sendingRadios[player]
			end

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
							soundBrick.Position = raycast.Position
							soundBrick.Parent = hit

							soundPos = soundBrick
							task.delay(10, function() soundBrick:Destroy() end)
						end

						_audio.playOnce(rs.Sounds.Inventory, "PlasticHit", soundPos, 1)
						_audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.5)
					end
					firstHit = false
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

					_audio.playOnce(rs.Sounds.Inventory, "PlasticClang", soundPos, 0.2)
					if math.random() > 0 then _audio.playOnce(rs.Sounds.Inventory, "PlasticHandling", soundPos, 0.35) end
				end
			end)
			walkieTalkie.Destroying:Once(function() touchConnect:Disconnect() end)

			walkieTalkie.Parent = workspace
			motor6D:Destroy()

			local throwStrength = 0.35 + additionalThrowStrength
			print("Throwing item RADIO with throwStrength.. ".. throwStrength)

			walkieTalkie.CFrame = CFrame.new(walkieTalkie.Position + player.Character["Right Arm"].CFrame.UpVector * -0.4)
			* CFrame.Angles(math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)))
			walkieTalkie.Velocity = (player.Character["Right Arm"].CFrame.UpVector * -90 * throwStrength) + Vector3.new(0, 25, 0)

			walkieTalkie:SetNetworkOwner(player)
		end)

		playRandomSound(player.Character.WalkieTalkie, anim.animTrack.Length - 0.53)
		anim:Play(0.37)
	end
}

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if _checker.HasBlockOfGroup(player, "FLASHLIGHT") or not require(player.InventoryData).HasRadio then return end
	if control.owner ~= "RADIO" then return end

	actions[control.action](player, state)
end)

local stillHearableDist = serverConfig.StillAudibleNearest
local actuallyAudibleDist = serverConfig.MaxHearableNearestChat
local noDistortionDist = serverConfig.NoDistortionNearestChat
local distortionPerNStuds = serverConfig.DistortionPerNStuds
local avgMessageSize = serverConfig.AverageMessageSize

local vowels = {"A", "E", "O", "I", "U"}
local function sendNearest(player, message, yelling)
	for _, v in ipairs(pl:GetPlayers()) do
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

pl.PlayerAdded:Connect(function(player)
	pingingDebounces[player] = 0
	player.CharacterAdded:Connect(function(character)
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

		if sendingRadios[player] then
			_audio.playOnce(rs.Sounds.Radio, "Sending", player.Character.WalkieTalkie, 0.27)
			for _, v in ipairs(pl:GetPlayers()) do
				if not require(v.InventoryData).HasRadio then continue end

				local wavelength = require(v.PlayerData).RadioWavelength
				local success, distortion = ApproximateWavelength(sendingRadios[player], wavelength)

				if wavelength and success then
					local distortionAmount = math.ceil(#message * distortion / 10)
					local usedDistortion = 0

					local formattedMessage = ""
					for i = 1, #message do
						-- first letter never gets distorted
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

local function HandleSoundReplication(sounds, soundsFolder, plrtoReplicatefrom)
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
		sender.Value = plrtoReplicatefrom

		local origin = plrtoReplicatefrom.Character.WalkieTalkie or plrtoReplicatefrom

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

local function HandleRadioRetranslation(player, sounds, wavelength)
	for _: Player, v in ipairs(pl:GetPlayers()) do
		if v == player or not require(v.InventoryData).HasRadio then continue end

		local targetWavelength = require(v.PlayerData).RadioWavelength
		if targetWavelength ~= wavelength then continue end

		HandleSoundReplication(sounds, GetOrCreateSoundsFolder(v), player)
	end

	for i, v in pairs(droppedSendingRadios) do
		if v ~= wavelength then continue end
		HandleSoundReplication(sounds, GetOrCreateSoundsFolder(i), player)
	end

	for i, v in pairs(justDroppedRadios) do
		if v ~= wavelength then continue end
		HandleSoundReplication(sounds, GetOrCreateSoundsFolder(i), player)
	end
end

-- TODO: replace this with map manager
local potentialSoundsToRelay = {}
workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("Sound") then table.insert(potentialSoundsToRelay, descendant) end
end)

workspace.DescendantRemoving:Connect(function(descendat)
	table.remove(potentialSoundsToRelay, table.find(potentialSoundsToRelay, descendat))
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

		for _: Player, vv in ipairs(pl:GetPlayers()) do
			if not require(vv.InventoryData).HasRadio then continue end

			local targetWavelength = require(vv.PlayerData).RadioWavelength
			if targetWavelength ~= v then continue end

			HandleSoundReplication(soundsToRelay, GetOrCreateSoundsFolder(vv), i)
		end

		for ii, vv in pairs(droppedSendingRadios) do
			if i == ii then continue end
			if v ~= vv then continue end
			HandleSoundReplication(soundsToRelay, GetOrCreateSoundsFolder(ii), i)
		end

		for ii, vv in pairs(justDroppedRadios) do
			if v ~= vv then continue end
			HandleSoundReplication(soundsToRelay, GetOrCreateSoundsFolder(ii), i)
		end
	end
end)

rs.RemoteEvents.Radio.UpdateRetranslatedSounds.OnServerEvent:Connect(function(player, sounds)
	HandleRadioRetranslation(player, sounds, require(player.PlayerData).RadioWavelength)
end)
