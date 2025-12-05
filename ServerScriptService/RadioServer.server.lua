local rns = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local HashSet = require(rs.Utilities.HashSet)

local _checker = require(rs.ActionChecker)
local _binder = require(rs.ValueBinder)

local _animlist = require(rs.Animations)
local _animation = require(rs.VisualEffects.AnimatingModule)

local _audio = require(sss.AudioEngine)
local _walk = require(sss.MovementServer.WalkStateManager)

local serverConfig = require(sss.ServerConfig)

local droppedWorkingradios = {}

local sendingRadios = {}
local beepsters = {}

local function getRadioAnimation(player: Player)
	if sendingRadios[player] then
		return { _animlist.GetAnimation("RadioOnIdle"), 1, 0.21 }
	else return { _animlist.GetAnimation("RadioOffIdle"), 1, 0.21 } end
end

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

			if radioAnimations[player] then radioAnimations[player]:Stop(0.34) end
			_animation.new(_animlist.GetAnimation("ChoosingWavelengthPullOut"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					knobConnects[player] = player.Character.Humanoid.Animator.AnimationPlayed:Connect(function(track)
						local id = track.Animation.AnimationId
						if id == _animlist.GetAnimation("ChoosingWavelengthActive") then
							_audio.playOnce(rs.Sounds.Radio, "Knob", player.Character.WalkieTalkie, 0.3)
						end
					end)

					_checker.RemoveBlock(player, "ChangingWavelengthACTUALLY")

					radioAnimations[player] = _animation.new(_animlist.GetAnimation("ChoosingWavelength"), player.Character.Humanoid.Animator,
					{ looped = true, priority = Enum.AnimationPriority.Idle })
					radioAnimations[player]:Play(0.24)
				end
			}):Play(0.34)

			_checker.AddBlock(player, "ChangingWavelength", 2, "RADIO")
			_checker.AddBlock(player, "ChangingWavelengthACTUALLY", 2, "RADIO")

			local oldWv = require(player.PlayerData).RadioWavelength

			local activeWavelengths = fakeWavelengths
			for _, v in ipairs(pl:GetPlayers()) do
				if v == player then continue end
				local playerData = require(v.PlayerData)
				local targetWavelength = playerData.RadioWavelength:gsub("%.", "")

				local present = false
				for ii, vv in pairs(activeWavelengths) do
					if ii - vv < targetWavelength or ii + vv < targetWavelength then present = true break end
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
				task.wait(0.35)
				local wavelength = rs.RemoteEvents.Radio.ChangeWavelengthEvent:InvokeClient(player)
				wavelength = wavelength:gsub("%.", "")
				wavelength = math.clamp(wavelength, serverConfig.MinimalWavelength, serverConfig.MaximumWavelength)
				wavelength = tostring(wavelength)
				wavelength = wavelength:sub(1, #wavelength - 3).. ".".. wavelength:sub(#wavelength - 2)

				require(player.PlayerData).RadioWavelength = wavelength
				sendingRadios[player] = wavelength
			end)

			if radioAnimations[player] then radioAnimations[player]:Stop(0.34) end
			_animation.new(_animlist.GetAnimation("ChoosingWavelengthFinished"), player.Character.Humanoid.Animator, {
				eventCallback = _animation.AnimationEvents.Stopped,
				responseCallback = function()
					local data = getRadioAnimation(player)
					radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator,
					{ looped = true, speed = data[2], priority = Enum.AnimationPriority.Idle })
					radioAnimations[player]:Play(0.24)

					_checker.RemoveBlock(player, "PullingBackRadio")
				end
			}):Play(0.34)

		end
	end,
	["ALT_INTERACT"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		if state ~= "Began" then return end

		_checker.AddBlock(player, "AttemptingPing", 2, "RADIO", true)

		if radioAnimations[player] then radioAnimations[player]:Stop(0.3) end
		_animation.new(_animlist.GetAnimation("AttemptingPingRadio"), player.Character.Humanoid.Animator, {
			eventCallback = _animation.AnimationEvents.Stopped,
			responseCallback = function()
				local data = getRadioAnimation(player)
				radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator,
				{ looped = true, speed = data[2], priority = Enum.AnimationPriority.Idle })
				radioAnimations[player]:Play(0.24)

				_checker.RemoveBlock(player, "AttemptingPing")
			end
		}):Play(0.3)

		task.delay(0.46, function() _audio.playOnce(rs.Sounds.Radio, "Click", player.Character.WalkieTalkie, 1.2) end)

		if tick() >= pingingDebounces[player] then
			pingingDebounces[player] = tick() + 20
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
				sendingRadios[player] = nil

				radioAnimations[player]:Stop(0.34)
				local anim = _animation.new(_animlist.GetAnimation("RadioTurnOffAndPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("RadioPulledBack", player, predictTime)

				anim:Play(0.34)

				_checker.AddBlock(player, "PullingBackRadio", 2, "RADIO", false)
				_checker.RemoveBlock(player, "RadioPulledOut")
			else
				radioAnimations[player]:Stop(0.34)
				local anim = _animation.new(_animlist.GetAnimation("RadioPullBack"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function() _checker.RemoveBlock(player, "PullingBackRadio") end
				})

				local predictTime = anim.animTrack.Length - 0.34
				_binder.tellSomethingPredicted("RadioPulledBack", player, predictTime)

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

					local data = getRadioAnimation(player)
					radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator, { looped = true, speed = data[2] })
					radioAnimations[player]:Play(0.27)
				end
			})

			local predictTime = anim.animTrack.Length - 0.34
			_binder.tellSomethingPredicted("RadioPulledOut", player, predictTime)

			anim:Play(0.34)

			_checker.AddBlock(player, "RadioBeingPulledOut", 2, "RADIO", true)
		end
	end,
	["USE_ITEM"] = function(player, state)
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

					sendingRadios[player] = require(player.PlayerData).RadioWavelength

					local data = getRadioAnimation(player)
					radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator,
					{ looped = true, speed = data[2], priority = Enum.AnimationPriority.Idle })
					radioAnimations[player]:Play(0.24)
				end
			})

			local predictTime = anim.animTrack.Length - 0.34
			_binder.tellSomethingPredicted("RadioPulledOut", player, predictTime)

			anim:Play(0.5 - timePos, timePos)
		else
			if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Running", "Crouching"}, false) then return end
			if _checker.HasBlock(player, "TurningRadio") or not _checker.HasBlock(player, "RadioPulledOut") then return end

			_checker.AddBlock(player, "TurningRadio", 2, "RADIO", false)

			radioAnimations[player]:Stop(0.27)
			if sendingRadios[player] then
				sendingRadios[player] = nil
				_animation.new(_animlist.GetAnimation("RadioTurnOff"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						local data = getRadioAnimation(player)
						radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator,
						{ looped = true, speed = data[2], priority = Enum.AnimationPriority.Idle })
						radioAnimations[player]:Play(0.24)

						_checker.RemoveBlock(player, "TurningRadio")
					end
				}):Play(0.27)
			else
				_animation.new(_animlist.GetAnimation("RadioTurnOn"), player.Character.Humanoid.Animator, {
					eventCallback = _animation.AnimationEvents.Stopped,
					responseCallback = function()
						sendingRadios[player] = require(player.PlayerData).RadioWavelength

						local data = getRadioAnimation(player)
						radioAnimations[player] = _animation.new(data[1], player.Character.Humanoid.Animator,
						{ looped = true, speed = data[2], priority = Enum.AnimationPriority.Idle })
						radioAnimations[player]:Play(0.24)

						_checker.RemoveBlock(player, "TurningRadio")
					end
				}):Play(0.27)
			end
		end
	end,
	["THROW"] = function(player, state)
		if _checker.IsBlockedExceptBatch(player, 2, {"RadioPulledOut", "Crouching"}, false) then return end
		if not _checker.HasBlock(player, "RadioPulledOut") then return end

		if state ~= "Began" then return end

		_checker.AddBlock(player, "Throwing", 3, "RADIO", true)
		_walk.ChangeAdditionalSpeed(player, "Throwing", -5)

		radioAnimations[player]:Stop(0.37)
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
		task.delay(1.24, function()
			local walkieTalkie = player.Character.WalkieTalkie
			local weldPart = walkieTalkie.Weld.Value
			local motor6D = weldPart:FindFirstChild(walkieTalkie.Name)

			walkieTalkie.CanCollide = true
			walkieTalkie.CanTouch = true
			walkieTalkie.CanQuery = true
			walkieTalkie.AudioCanCollide = true

			walkieTalkie.Parent = workspace
			motor6D:Destroy()

			walkieTalkie.CFrame = CFrame.new(walkieTalkie.Position + player.Character["Right Arm"].CFrame.UpVector * -0.4)
			* CFrame.Angles(math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)), math.rad(math.random(-90, 90)))
			walkieTalkie.Velocity = (player.Character["Right Arm"].CFrame.UpVector * -100) + Vector3.new(0, 25, 0)

			walkieTalkie:SetNetworkOwner(player)
		end)
		anim:Play(0.37)
	end
}

rs.RemoteEvents.Controls.ControlsRelay.OnServerEvent:Connect(function(player, state, control)
	if _checker.HasBlockOfGroup(player, "FLASHLIGHT") or not player.Character:FindFirstChild("WalkieTalkie") then return end
	if control.owner ~= "RADIO" then return end

	actions[control.action](player, state)
end)

local function CheckIfParentPresent(originalSounds, clones, senderToCompare)
	for _, v in pairs(clones) do
		for _, vv in pairs(originalSounds) do
			if v.OriginalSound.Value == vv[1] and v.Sender.Value == senderToCompare then
				task.spawn(function()
					v:AddTag("MarkedForPurging")

					ts:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Volume = 0 }):Play()
					task.wait(0.6) v:Destroy()
				end)
			end
		end
	end
end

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
			for _, v in pairs(pl:GetPlayers()) do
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

local destructionConnects = {}
local soundsRetranslated: {Sound} = {}

local tmemoizedSounds = {}
setmetatable(tmemoizedSounds, {__mode = "v"})

local function ReplicateSound(originalSound: Sound): Sound
	if tmemoizedSounds[originalSound.Name] then return tmemoizedSounds[originalSound.Name]:Clone()
	else
		local clone: Sound = originalSound:Clone()
		clone.Looped = originalSound.Looped

		local owner = Instance.new("ObjectValue", clone)
		owner.Name = "OriginalSound"
		owner.Value = originalSound

		for _, v in pairs(originalSound:GetChildren()) do
			local sfxClone = v:Clone()
			sfxClone.Parent = clone
		end

		local effect = Instance.new("DistortionSoundEffect", clone)
		effect.Level = 0.75
		effect.Enabled = true

		if clone.Playing then
			clone:Play()
			clone.TimePosition = originalSound.TimePosition
		end

		tmemoizedSounds[originalSound.Name] = clone
		return clone
	end
end

local function GetOrCreateSoundsFolder(getFrom): Folder
	local function GetFromCharacter(character)
		local newSoundsFolder = nil
		if character:FindFirstChild("RadioInhand") then
			newSoundsFolder = character.RadioInhand:FindFirstChild("RadioSounds")
			if not newSoundsFolder then
				newSoundsFolder = Instance.new("Folder", character.RadioInhand)
				newSoundsFolder.Name = "RadioSounds"
			end
		elseif character:FindFirstChild("RadioYeah") then
			newSoundsFolder = character.Character.RadioYeah:FindFirstChild("RadioSounds")
			if not newSoundsFolder then
				newSoundsFolder = Instance.new("Folder", character.RadioYeah)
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

	local radioNames = {"RadioInhand", "RadioYeah"}
	if getFrom:IsA("Player") then 
		return GetFromPlayer(getFrom)
	elseif radioNames[getFrom.name] then
		return GetFromDropped(getFrom)
	else return GetFromCharacter(getFrom) end
end

local function GetDistance(ogSound, replicatorPos)
	local distanceFormulas = {
		Model = (ogSound.Parent.PrimaryPart.Position - replicatorPos).Magnitude,
		Animation = (ogSound:GetFirstAncestorOfClass("Model").PrimaryPart.Position - replicatorPos).Magnitude,
		Folder = (ogSound.Parent.PrimaryPart.Position - replicatorPos).Magnitude,
		MeshPart = (ogSound.Position - replicatorPos).Magnitude,
	}

	return distanceFormulas[typeof(ogSound.Parent)]
end

local function HandleSoundReplication(sounds, soundsFolder, replicatedWavelength, plrtoReplicateto, plrtoReplicatefrom)
	CheckIfParentPresent(sounds, soundsFolder:GetChildren(), plrtoReplicatefrom)

	local function DestructionConnect(character: Model)
		if not destructionConnects[character] then
			destructionConnects[character] = soundsFolder.Parent.Destroying:Once(function()
				local newSoundsFolder = GetOrCreateSoundsFolder(character)

				destructionConnects[character] = nil
				if newSoundsFolder then
					for _, sender in pairs(pl:GetPlayers()) do
						local senderWavelength = require(sender.PlayerData).RadioWavelength

						local acceptedWavelengths = { senderWavelength, "-00.000" }
						if not acceptedWavelengths[replicatedWavelength] then continue end

						HandleSoundReplication(soundsRetranslated[sender], newSoundsFolder, replicatedWavelength, plrtoReplicateto, sender)
					end
				end
			end)
		end
	end

	if plrtoReplicateto:IsA("Player") then DestructionConnect(plrtoReplicateto) end
	for _, originalSound in pairs(sounds) do
		local clone = ReplicateSound(originalSound)
		clone.Parent = soundsFolder

		local sender = Instance.new("ObjectValue", clone)
		sender.Name = "Sender"
		sender.Value = plrtoReplicatefrom

		local silenced = false
		local connects = HashSet.New()
		connects:Add(rns.Heartbeat:Connect(function()
			if math.random() <= 0.07 then
				clone.Playing = false
				silenced = true
				task.delay(math.random(0.3, 1.7), function() silenced = false end)
			end
			if clone.Playing == false and originalSound.Playing and not silenced then
				clone.Playing = true
				clone.TimePosition = originalSound.TimePosition
			elseif clone.Playing and originalSound.Playing == false then
				clone.Playing = false
				clone.TimePosition = originalSound.TimePosition
			end
		end))

		connects:Add(originalSound.Paused:Connect(function()
			clone:Pause()
		end))

		connects:Add(originalSound.Resumed:Connect(function()
			clone:Resume()
			clone.TimePosition = originalSound.TimePosition
		end))

		connects:Add(originalSound:GetPropertyChangedSignal("PlaybackSpeed"):Connect(function()
			clone.PlaybackSpeed = originalSound.PlaybackSpeed
		end))

		connects:Add(originalSound:GetPropertyChangedSignal("Volume"):Connect(function()
			clone.Volume = originalSound.Volume * math.clamp(0.01 * (70 / GetDistance(originalSound, plrtoReplicatefrom)), 0.02, 0.18)
			if clone:HasTag("MarkedForPurging") then for _, connect in ipairs(connects) do connect:Disconnect() connects:Remove(connect) end end
		end))
	end
end

local function HandleRadioRetranslation(player, sounds, wavelength)
	local allPeople = pl:GetPlayers()
	for _: Player, v in pairs(allPeople) do
		if v == player then continue end

		local targetWavelength = require(v.PlayerData).RadioWavelength
		if targetWavelength ~= wavelength then continue end
	
		local soundsFolder = GetOrCreateSoundsFolder(player)
		if sounds == "RESET" or targetWavelength == "-00.000" then
			for _, vv in pairs(soundsFolder:GetChildren()) do
				if vv.Sender.Value == player then
					task.spawn(function()
						vv:AddTag("MarkedForPurging")

						ts:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Volume = 0 }):Play()
						task.wait(0.6) v:Destroy()
					end)
				end
			end
			continue
		end

		if destructionConnects[v] == nil then
			destructionConnects[v] = soundsFolder.Parent.Destroying:Once(function()
				local newSoundsFolder = GetOrCreateSoundsFolder(v)

				destructionConnects[v] = nil
				if newSoundsFolder then
					for _, sender: Player in pairs(allPeople) do
						local senderWavelength = require(sender.PlayerData).RadioWavelength
						if senderWavelength ~= targetWavelength or senderWavelength == "-00.000" then continue end

						HandleSoundReplication(soundsRetranslated[sender], newSoundsFolder, targetWavelength, v, sender)
					end
				end
			end)
		end
		
		HandleSoundReplication(sounds, soundsFolder, targetWavelength, v, player)
	end

	-- TODO: radio to corpse, radio to radio on land
end

rns.Heartbeat:Connect(function(deltaTime)
	for i, v in pairs(droppedWorkingradios) do
		for _, vv in pairs(workspace:GetDescendants()) do
			if vv:IsA("Sound") then
				if GetDistance(vv, i.Position) < 70 and not v[2]:Find(vv) then
					v[2]:Add(vv)
				elseif GetDistance(vv, i.Position) > 70 and v[2]:Find(vv) then
					v[2]:Remove(vv)
				end
			end
		end

		HandleRadioRetranslation(i, v[2], v[1])
	end

	for i: Player, v: number in pairs(beepsters) do
		beepsters[i] -= deltaTime
		if v <= 0 then
			local char = i.Character
			local radio = nil

			if char:FindFirstChild("RadioInhand") then radio = char.RadioInhand end
			if char:FindFirstChild("RadioYeah") then radio = char.RadioInhand end

			if radio then radio.ListeningLighty.SpotLight.Enabled = not radio.ListeningLighty.SpotLight.Enabled end

			beepsters[i] = 0.4
		end
	end
end)
