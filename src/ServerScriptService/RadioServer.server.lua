local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local _ = require(rs.TheGreatHandler)
local service = _.RegisterService("RadioServer")
service:WaitForMe()

local unpack = task.spawn(_.UnpackService())

local HashSet = unpack("HashSet")
local _walkState = unpack("WalkStateManager")

-- TODO: Rework rigs when character setup is implemented
local radioRig = game:GetService("ServerStorage").EquipmentRigs.ImperialBadgeRig

local currentlyWorkingRadios = {}
local droppedWorkingradios = {}

local sendingRadios = HashSet.New()
local beepsters = {}

--#region Helpers
local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset
	
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function CheckIfListening(player, wavelength)
	for i, v in pairs(currentlyWorkingRadios) do
		if i == player then continue end
		if v == wavelength and sendingRadios:Find(i) then return true end
	end
	return false
end


local function CheckIfParentPresent(originalSounds, clones, senderToCompare)
	for _, v in pairs(clones) do
		for _, vv in pairs(originalSounds) do
			if v.OriginalSound.Value == vv[1] and v.Sender.Value == senderToCompare then
				task.spawn(function()
					v:AddTag("MarkedForPurging")
		
					TweenService:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Volume = 0 }):Play()
					task.wait(0.6) v:Destroy()
				end)
			end
		end
	end
end
--#endregion

--#region General Event Handling
local function PlayerAdded(Player: Player)
	Player.CharacterAppearanceLoaded:Connect(function(char)
		char.Humanoid.Died:Once(function()
			local child = char:FindFirstChild("RadioYeah")
			if not child then return end
			
			if child:GetAttribute("DeathCounter") <= 0 then Debris:AddItem(child, 60) else
				local prox = child:FindFirstChildOfClass("ProximityPrompt")
				prox.ActionText = child:GetAttribute("CurrentWavelength").. " MHz"
	
				prox:RemoveTag("UnTouchableUIElement")
				prox.Enabled = true
	
				local connect = nil
				connect = prox.Triggered:Connect(function(user)
					if user.Character:FindFirstChild("RadioYeah") then
						local userCharge = user.Character.RadioYeah:GetAttribute("CurrentWavelength")
	
						user.Character.Radio:Destroy()
						service:FirePromise("RadioSwapped", user, child:GetAttribute("CurrentWavelength"))
						
						child:SetAttribute("CurrentWavelength", userCharge)
						
						local partA = radioRig.RadioInhand:Clone()
						local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
					
						WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
						partA.Parent = user.Character
							
						prox.ActionText = child:GetAttribute("CurrentWavelength").. " MHz"
					else
						connect:Disconnect()
	
						local partA = radioRig.RadioInhand:Clone()
						local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
					
						WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
						partA.Parent = user.Character
	
						service:FirePromise("RadioSwapped", user, child:GetAttribute("CurrentWavelength"))
						child:Destroy()
					end
				end)
			end
		end)
	end)

	local function Chatted(Message, Recipient)
		if not Player.Character or Player.Character.Humanoid.Health <= 0 then return end
		service:FirePromise("PlayerChatted", Message, Recipient)
	end
	Player.Chatted:Connect(Chatted)
end

local function GetWavelengthConnected(wavelength)
	for _, v in pairs(currentlyWorkingRadios) do
		if v == wavelength then count += 1 end
	end

	for _, v in pairs(workspace:GetChildren()) do
		if v.Name == "RadioInhand" and v:GetAttribute("CurrentWavelength") == wavelength then count += 1 end
	end

	for _, v in pairs(workspace.Corpses:GetChildren()) do
		local radio = v:FindFirstChild("RadioYeah")
		if radio and radio:GetAttribute("CurrentWavelength") == wavelength then count += 1 end
	end

	return count
end

local function ProcessMessage(sender, recipient, message, wavelength)
	if recipient == "All" then
		for i, v in pairs(currentlyWorkingRadios) do
			local compares = {"-00.000", "-99.999"}
			if compares[v] then continue end
			if v == wavelength then service:FirePromiseExclusively(i, "RadioMessageSent", sender, message) end
		end
	elseif recipient == "Nearest" then
		local charSender = sender.Character
		for _, v in pairs(pl:GetPlayers()) do
			local plChar = v.Character
			local distance = (charSender.HumanoidRootPart.Position - plChar.HumanoidRootPart.Position).Magnitude
			
			if distance <= 70 then
				service:FirePromiseExclusively(v, "RadioMessageSent", sender, message, true)
			end
		end
	else
		service:FirePromiseExclusively(recipient, "RadioMessageSent", sender, message)
	end
end
--#endregion

--#region Sound Replication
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
					for sender: Player, senderWavelength: string in pairs(currentlyWorkingRadios) do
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
		connects:Add(RunService.Heartbeat:Connect(function()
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
	for i: Player, vv in pairs(currentlyWorkingRadios) do
		if i == player then continue end

		local acceptedWavelengths = { wavelength, "-00.000" }
		if not acceptedWavelengths[vv] then continue end
	
		local soundsFolder = GetOrCreateSoundsFolder(player)
		if not soundsFolder then currentlyWorkingRadios[i] = nil continue end
		if sounds == "RESET" or vv == "-00.000" then
			for _, v in pairs(soundsFolder:GetChildren()) do
				if v.Sender.Value == player then
					task.spawn(function()
						v:AddTag("MarkedForPurging")

						TweenService:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Volume = 0 }):Play()
						task.wait(0.6) v:Destroy()
					end)
				end
			end
			continue
		end

		if destructionConnects[i] == nil then
			destructionConnects[i] = soundsFolder.Parent.Destroying:Once(function()
				local newSoundsFolder = GetOrCreateSoundsFolder(i)

				destructionConnects[i] = nil
				if newSoundsFolder then
					for sender: Player, senderWavelength: string in pairs(currentlyWorkingRadios) do
						if senderWavelength ~= vv or senderWavelength == "-00.000" then continue end

						HandleSoundReplication(soundsRetranslated[sender], newSoundsFolder, vv, i, sender)
					end
				end
			end)
		end
		
		HandleSoundReplication(sounds, soundsFolder, vv, i, player)
	end

	for _, v in pairs(workspace:GetChildren()) do
		if v.Name == "RadioInhand" then
			if v == player then continue end

			local radioWavelength = v:GetAttribute("CurrentWavelength")
			for sender: Player, senderWavelength: string in pairs(currentlyWorkingRadios) do
				local acceptedWavelengths = { senderWavelength, "-00.000" }
				if not acceptedWavelengths[radioWavelength] then continue end

				HandleSoundReplication(soundsRetranslated[sender], GetOrCreateSoundsFolder(v), radioWavelength, v, sender)
			end
		end
	end

	for _, v in pairs(workspace.Corpses:GetChildren()) do
		local radio = v:FindFirstChild("RadioYeah")
		if radio then
			local radioWavelength = radio:GetAttribute("CurrentWavelength")
			for sender: Player, senderWavelength: string in pairs(currentlyWorkingRadios) do
				local acceptedWavelengths = { senderWavelength, "-00.000" }
				if not acceptedWavelengths[radioWavelength] then continue end

				HandleSoundReplication(soundsRetranslated[sender], GetOrCreateSoundsFolder(v), radioWavelength, v, sender)
			end
		end
	end
end

local function HandleOnChildAdded(child)
	if child.Name == "RadioInhand" then
		local CurrentWavelength = child:GetAttribute("CurrentWavelength")
		for sender: Player, senderWavelength: string in pairs(currentlyWorkingRadios) do
			local acceptedWavelengths = { senderWavelength, "-00.000" }
			if not acceptedWavelengths[CurrentWavelength] then continue end
			HandleSoundReplication(soundsRetranslated[sender], GetOrCreateSoundsFolder(child), CurrentWavelength, child, sender)
		end
		droppedWorkingradios[child] = {CurrentWavelength, HashSet.New()}
		task.delay(24, function() droppedWorkingradios[child] = nil HandleRadioRetranslation(child, {}, CurrentWavelength) end)

		if child:GetAttribute("DeathCounter") <= 0 then task.delay(60, function() child:Destroy() end) else
			local prox = child:FindFirstChildOfClass("ProximityPrompt")
			prox.ActionText = tostring(child:GetAttribute("CurrentWavelength")).. " MHz"

			prox:RemoveTag("UnTouchableUIElement")
			prox.Enabled = true

			local connect = nil
			connect = prox.Triggered:Connect(function(user)
				if user.Character:FindFirstChild("RadioYeah") then
					local userCharge = user.Character.RadioYeah:GetAttribute("CurrentWavelength")

					user.Character.Radio:Destroy()
					rs.RemoteEvents.Radio.UpdateAnimations:FireClient(user, "RadioSwap", child:GetAttribute("CurrentWavelength"))
					
					child:SetAttribute("CurrentWavelength", userCharge)

					CurrentWavelength = child:GetAttribute("CurrentWavelength")
					droppedWorkingradios[child] = nil
					HandleRadioRetranslation(child, {}, CurrentWavelength) 

					for sender: Player, senderWavelength: string in currentlyWorkingRadios do
						local acceptedWavelengths = { senderWavelength, "-00.000" }
						if not acceptedWavelengths[CurrentWavelength] then continue end
						HandleSoundReplication(soundsRetranslated[sender], GetOrCreateSoundsFolder(child), CurrentWavelength, child, sender)
					end
					
					local partA = radioRig.RadioInhand:Clone()
					local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
				
					WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
					partA.Parent = user.Character
						
					prox.ActionText = tostring(child:GetAttribute("CurrentWavelength")).. " MHz"
				else
					connect:Disconnect()

					local partA = radioRig.RadioInhand:Clone()
					local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
				
					WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
					partA.Parent = user.Character

					rs.RemoteEvents.Radio.UpdateAnimations:FireClient(user, "RadioSwap", child:GetAttribute("CurrentWavelength"))
					child:Destroy()
				end
			end)
		end
	end
end
--#endregion

--* Used for Netcode
local Animations = {
	PullOut = function(player)
		local char = player.Character
		char.RadioYeah:Destroy()

		local partA = radioRig.RadioInhand:Clone()
		local partB = char:FindFirstChild(partA.WeldPart.Value.Name)

		WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
		partA.Parent = char

		local animations = {
			["Primary"] = "rbxassetid://80977820977121",
			["Secondary"] = "rbxassetid://115364846569646"
		}
		local item = player.InHand:FindFirstChildOfClass("Model")
		if item then
			if require(sss.WeaponsServer.WeaponData).GetWeaponType(item.Name) ~= nil then
				_walkState.UpdateRunningState(player)
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "new", { 
					animationId = animations[require(sss.WeaponsServer.WeaponData).GetWeaponType(item.Name)], animator = player.Character.Humanoid.Animator, speed = 0.6, 
					eventCallback = 0, callbackEvent = rs.RemoteEvents.Weapons.ClientBindables.UpdateAnimPlay, priority = Enum.AnimationPriority.Action2, looped = true })
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Play", { transitionTime = 0.8 })

				require(item.Data).Softblocked = true
			end
		end
	end,
	PullBack = function(player)
		local char = player.Character
		if char:FindFirstChild("RadioInhand") then
			char.RadioInhand:Destroy()
		end

		local radioWeld = radioRig.RadioYeah:Clone()
		local weldPart = char:FindFirstChild(radioRig.RadioYeah.WeldPart.Value.Name)

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = char

		local item = player.InHand:FindFirstChildOfClass("Model")
		if item then
			if require(sss.WeaponsServer.WeaponData).GetWeaponType(item.Name) ~= nil then
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Stop", { transitionTime = 0.8 })

				task.delay(0.8, function() require(item.Data).Softblocked = false end)
			end
		end
	end,
	PingEveryone = function(player, wavelength)
		for i, v in pairs(currentlyWorkingRadios) do
			if i == player then continue end
			if i.Character:FindFirstChild("RadioYeah") == nil and i.Character:FindFirstChild("RadioInhand") == nil then currentlyWorkingRadios[i] = nil continue end
			if v ~= wavelength then continue end

			rs.RemoteEvents.Radio.UpdateAnimations:FireClient(i, "Peeng")
			local putBeepingHere = i.Character.HumanoidRootPart

			local beep = rs.Sounds.Radio["Hear!ThePinging!"]:Clone()
			beep.Parent = putBeepingHere
			beep.Looped = true

			beep:Play()
			task.delay(11.6, function()
				TweenService:Create(beep, TweenInfo.new(0.8, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
				rs.RemoteEvents.Radio.UpdateAnimations:FireClient(i, "Peeng")
				task.wait(0.8)
				beep:Destroy()
			end)
		end

		for _, v in pairs(workspace:GetChildren()) do
			if v.Name == "RadioInhand" and v:GetAttribute("CurrentWavelength") == wavelength then
				local putBeepingHere = v

				local beep = rs.Sounds.Radio["Hear!ThePinging!"]:Clone()
				beep.Parent = putBeepingHere
				beep.Looped = true
	
				beep:Play()
				task.delay(11.6, function()
					TweenService:Create(beep, TweenInfo.new(0.8, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.wait(0.8)
					beep:Destroy()
				end)
			end
		end

		for _, v in pairs(workspace.Corpses:GetChildren()) do
			local radio = v:FindFirstChild("RadioYeah")
			if radio and radio:GetAttribute("CurrentWavelength") == wavelength then
				local putBeepingHere = v

				local beep = rs.Sounds.Radio["Hear!ThePinging!"]:Clone()
				beep.Parent = putBeepingHere
				beep.Looped = true
	
				beep:Play()
				task.delay(11.6, function()
					TweenService:Create(beep, TweenInfo.new(0.8, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.wait(0.8)
					beep:Destroy()
				end)
			end
		end
	end,
	Update = function(player, deathCounter, currentWavelength)
		local char = player.Character
		if char:FindFirstChild("RadioInhand") then
			char.RadioInhand:SetAttribute("DeathCounter", deathCounter)
			char.RadioInhand:SetAttribute("CurrentWavelength", currentWavelength)
		end

		if char:FindFirstChild("RadioYeah") then
			char.RadioYeah:SetAttribute("DeathCounter", deathCounter)
			char.RadioYeah:SetAttribute("CurrentWavelength", currentWavelength)
		end

		currentlyWorkingRadios[player] = currentWavelength
	end,
	VisualsUpdate = function(player, sending)
		if sending then
			sendingRadios:Add(player)
			for i, v in pairs(currentlyWorkingRadios) do
				if CheckIfListening(i, v) then
					beepsters[player] = 0.7
				end
			end
		else
			sendingRadios:Remove(player)
			beepsters[player] = nil
		end
	end
}

-- dynamic connects
RunService.Heartbeat:Connect(function(deltaTime)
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

-- initialize
local takePromise = task.spawn(service:TakePromise())

takePromise("RadioSoundRetranslation", HandleRadioRetranslation)

takePromise("UpdateRetranslatedSounds", function(player, soundCollection) soundsRetranslated[player] = soundCollection end)
takePromise("HandleRadioNetcode", function(player, msg, msg1)
	if type(msg) == "string" then Animations[msg](player) else Animations["Update"](player, msg, msg1) end
end)

service:GivePromise("PlayerChatted")
service:GivePromise("RadioSwapped")
service:GivePromise("RadioMessageSent")

workspace.ChildAdded:Connect(HandleOnChildAdded)

local GetPlayers = pl:GetPlayers()
for i = 1, #GetPlayers do
	local Player = GetPlayers[i]
	coroutine.resume(coroutine.create(function()
		PlayerAdded(Player)
	end))
end
pl.PlayerAdded:Connect(PlayerAdded)

service:Init({GetWavelengthConnected, ProcessMessage})
