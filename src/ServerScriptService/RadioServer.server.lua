local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local pl = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local _walkState = require(sss.MovementServer.WalkStateManager)

local radioRig = game:GetService("ServerStorage").EquipmentRigs.ImperialBadgeRig
local TweenService = game:GetService("TweenService")

local currentlyWorkingRadios = {}

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset
	
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function PlayerAdded(Player: Player)
	Player.CharacterAppearanceLoaded:Connect(function(char)
		char:FindFirstChildOfClass("Humanoid").Died:Once(function()
			local child = char:FindFirstChild("RadioYeah")
			if not child then return end
			
			if child:GetAttribute("DeathCounter") <= 0 then Debris:AddItem(child, 60) else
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
		end)
	end)

	local function Chatted(Message, Recipient)
		rs.RemoteEvents.Radio.PlayerSentMessageEvent:FireClient(Player, Message, Recipient)
	end
	Player.Chatted:Connect(Chatted)
end

rs.RemoteEvents.Radio.GetWavelengthConnected.OnServerInvoke = function(_, wavelength)
	local count = 0
	for _, v in currentlyWorkingRadios do
		if v == wavelength then count += 1 end
	end

	for _, v in workspace:GetChildren() do
		if v.Name == "RadioInhand" and v:GetAttribute("CurrentWavelength") == wavelength then count += 1 end
	end

	for _, v in workspace.Corpses:GetChildren() do
		local radio = v:FindFirstChild("RadioYeah")
		if radio and radio:GetAttribute("CurrentWavelength") == wavelength then count += 1 end
	end

	return count
end

rs.RemoteEvents.Radio.RadioMessageEvent.OnServerEvent:Connect(function(sender, recipient, message, wavelength)
	if recipient == "All" then
		for i, v in currentlyWorkingRadios do
			if v == "-00.000" or v == "-99.999" then continue end
			if v == wavelength then rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(i, sender, message) end
		end
	elseif recipient == "Nearest" then
		local charSender = sender.Character
		for _, v in pl:GetPlayers() do
			local plChar = v.Character
			local distance = (charSender.HumanoidRootPart.Position - plChar.HumanoidRootPart.Position).Magnitude
			
			if distance <= 70 then
				rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(v, sender, message, true)
			end
		end
	else
		rs.RemoteEvents.Radio.RadioMessageEvent:FireClient(recipient, sender, message)
	end
end)

workspace.ChildAdded:Connect(function(child)
	if child.Name == "RadioInhand" then
		if child:GetAttribute("DeathCounter") <= 0 then Debris:AddItem(child, 60) else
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
end)

local function CheckIfParentPresent(originalSounds, clones, senderToCompare)
	local soundsToPurge = {}
	for _, v in clones do
		local passed = false
		for _, vv in originalSounds do
			if v.OriginalSound.Value == vv[1] and v.Sender.Value == senderToCompare then passed = true end
		end
		if not passed then table.insert(soundsToPurge, v) end
	end
	for _, v in soundsToPurge do
		v:AddTag("MarkedForPurging")

		TweenService:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Volume = 0 }):Play()
		task.wait(0.6) v:Destroy()
	end
end

local destructionConnects = {}
local soundsRetranslated: {Sound} = {}
rs.RemoteEvents.Radio.UpdateRetranslatedSounds.OnServerEvent:Connect(function(player, soundsCollection) soundsRetranslated[player] = soundsCollection end)

local tmemoized = {}
setmetatable(tmemoized, {__mode = "v"})

local function tmemoize(toMemoize, key)
	local function tmemoizeValue(v)
		local indexes = { Player = key, Model = pl:GetPlayerFromCharacter(key) }
		local index = indexes[type(key)]

		if index == nil then error("Memoization Failure: Nil passed to memoize. RADIOSERVER/") return v end
		if tmemoized[index] then return tmemoized[index]
		else
			tmemoized[index] = v
			return v
		end
	end
	
	local function tmemoizeFunc(func)
		return setmetatable({}, {
			__index = function(self, k)
				local v = func(k)
				self[k] = v
				return v;
			end
		});
	end

	if toMemoize:IsA("function") then
		tmemoizeFunc(toMemoize)
	else tmemoizeValue(toMemoize, key) end
end

local function CloneSounds(originalSound)
	
end

local function GetOrCreateSoundsFolder(getFrom): Folder
	local function GetFromCharacter(character)
		local newSoundsFolder = nil
		if character:FindFirstChild("RadioInhand") then
			newSoundsFolder = character.RadioInhand:FindFirstChild("RadioSounds")
			if newSoundsFolder == nil then
				newSoundsFolder = Instance.new("Folder", character.RadioInhand)
				newSoundsFolder.Name = "RadioSounds"
			end
		elseif character:FindFirstChild("RadioYeah") then
			newSoundsFolder = character.Character.RadioYeah:FindFirstChild("RadioSounds")
			if newSoundsFolder == nil then
				newSoundsFolder = Instance.new("Folder", character.RadioYeah)
				newSoundsFolder.Name = "RadioSounds"
			end
		end
		return newSoundsFolder
	end

	local function GetFromPlayer(player)
		if player.Character == nil then return nil end
		return GetFromCharacter(player.Character)
	end

	if getFrom:IsA("Player") then return 
		GetFromPlayer(getFrom)
	else GetFromCharacter(getFrom) end
end

local function HandleSoundReplication(sounds, soundsFolder, replicatedWavelength, plrtoReplicateto, plrtoReplicatefrom)
	CheckIfParentPresent(sounds, soundsFolder:GetChildren(), plrtoReplicatefrom)

	local function DestructionConnect(character: Model)
		if character.Name == "RadioInhand" then
			
		end
		if not destructionConnects[character] then
			destructionConnects[character] = soundsFolder.Parent.Destroying:Once(function()
				local newSoundsFolder = GetOrCreateSoundsFolder(character)
	
				destructionConnects[character] = nil
				if newSoundsFolder then
					for sender: Player, senderWavelength: string in currentlyWorkingRadios do
						if senderWavelength ~= replicatedWavelength or senderWavelength == "-00.000" then continue end
	
						HandleSoundReplication(soundsRetranslated[sender], newSoundsFolder, replicatedWavelength, plrtoReplicateto, sender)
					end
				end
			end)
		end
	end

	local function ReplicateToPlayer()
		DestructionConnect(plrtoReplicateto.Character)
	end

	local function ReplicateToCorpse()
		DestructionConnect(plrtoReplicatefrom)
	end

	local function ReplicateToDropped()
		
	end

	if plrtoReplicateto:IsA("Player") then
		ReplicateToPlayer(plrtoReplicateto)
	else
		if plrtoReplicateto.Name == "RadioInhand" then
			ReplicateToDropped(plrtoReplicateto)
		else ReplicateToCorpse(plrtoReplicateto) end
	end

	for _, v: Sound in pairs(sounds) do
		if v[1] == nil then continue end
		local existant = false
		for _, sound in soundsFolder:GetChildren() do if sound.OriginalSound.Value == v[1] then existant = true break end end
		if existant then continue end

		local clone: Sound = v[1]:Clone()
		clone.Parent = soundsFolder
		clone.Looped = v[1].Looped
		clone.Volume = v[1].Volume * math.clamp((0.01 * (70 / v[2])), 0.02, 0.18)

		local owner = Instance.new("ObjectValue", clone)
		owner.Name = "OriginalSound"
		owner.Value = v[1]

		local sender = Instance.new("ObjectValue", clone)
		sender.Name = "Sender"
		sender.Value = plrtoReplicatefrom

		for _, vvv in v[1]:GetChildren() do
			local sfxClone = vvv:Clone()
			sfxClone.Parent = clone
		end

		local effect = Instance.new("DistortionSoundEffect", clone)
		effect.Level = 0.75
		effect.Enabled = true

		if clone.Playing then
			clone:Play()
			clone.TimePosition = v[1].TimePosition
		end

		local silenced = false
		local connects = {}
		connects[1] = RunService.Heartbeat:Connect(function()
			if math.random() <= 0.07 then
				clone.Playing = false
				silenced = true
				task.delay(math.random(0.3, 1.7), function() silenced = false end)
			end
			if clone.Playing == false and v[1].Playing and not silenced then
				clone.Playing = true
				clone.TimePosition = v[1].TimePosition
			elseif clone.Playing and v[1].Playing == false then
				clone.Playing = false
				clone.TimePosition = v[1].TimePosition
			end
		end)

		connects[2] = v[1].Paused:Connect(function()
			clone:Pause()
		end)

		connects[3] = v[1].Resumed:Connect(function()
			clone:Resume()
			clone.TimePosition = v[1].TimePosition
		end)

		connects[4] = v[1]:GetPropertyChangedSignal("Pitch"):Connect(function()
			clone.Pitch = v[1].Pitch
		end)

		connects[5] = v[1]:GetPropertyChangedSignal("Volume"):Connect(function()
			if clone:HasTag("MarkedForPurging") then for index, connect in connects do connect:Disconnect() connects[index] = nil end end
			clone.Volume = v[1].Volume * math.clamp((0.03 * (70 / v[2])), 0.06, 0.3)
		end)

		v[1].Destroying:Once(function()
			for _, connect in connects do
				clone:Destroy()
				connect:Disconnect()
			end
		end)
	end
end

rs.RemoteEvents.Radio.HelloIWouldLikeToRetranslateMySoundsThanksBigThanksSir.OnServerEvent:Connect(function(player, sounds, wavelength)
	for i: Player, vv in currentlyWorkingRadios do
		if i == player then continue end
		if vv ~= wavelength and vv ~= "-00.000" then continue end
	
		local soundsFolder = GetOrCreateSoundsFolder(player)
		if not soundsFolder then continue end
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
			local radioWavelength = v:GetAttribute("CurrentWavelength")
			for sender: Player, senderWavelength: string in currentlyWorkingRadios do
				if senderWavelength ~= radioWavelength or senderWavelength == "-00.000" then continue end

				HandleSoundReplication(soundsRetranslated[sender], GetOrCreateSoundsFolder(), radioWavelength, nil, sender)
			end
		end
	end
end)

rs.RemoteEvents.Radio.UpdateAnimations.OnServerEvent:Connect(function(player, msg, msg1)
	if msg == "PullOut" then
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
	elseif msg == "PullBack" then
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
	elseif msg == "PingEveryone" then
		for i, v in currentlyWorkingRadios do
			if i == player then continue end
			if i.Character:FindFirstChild("RadioYeah") == nil and i.Character:FindFirstChild("RadioInhand") == nil then continue end
			if v ~= msg1 then continue end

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

		for _, v in workspace:GetChildren() do
			if v.Name == "RadioInhand" and v:GetAttribute("CurrentWavelength") == msg1 then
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

		for _, v in workspace.Corpses:GetChildren() do
			local radio = v:FindFirstChild("RadioYeah")
			if radio and radio:GetAttribute("CurrentWavelength") == msg1 then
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
	else
		local char = player.Character
		if char:FindFirstChild("RadioInhand") then
			if char.RadioInhand:FindFirstChild("RadioSounds") then
				for _, v in char.RadioInhand.RadioSounds:GetChildren() do v:Destroy() end
			end

			char.RadioInhand:SetAttribute("DeathCounter", msg)
			char.RadioInhand:SetAttribute("CurrentWavelength", msg1)
		end

		if char:FindFirstChild("RadioYeah") then
			if char.RadioYeah:FindFirstChild("RadioSounds") then
				for _, v in char.RadioYeah.RadioSounds:GetChildren() do v:Destroy() end
			end
			char.RadioYeah:SetAttribute("DeathCounter", msg)
			char.RadioYeah:SetAttribute("CurrentWavelength", msg1)
		end

		currentlyWorkingRadios[player] = msg1
		currentlyWorkingRadios[player] = msg1
	end
end)

local GetPlayers = pl:GetPlayers()
for i = 1, #GetPlayers do
	local Player = GetPlayers[i]
	coroutine.resume(coroutine.create(function()
		PlayerAdded(Player)
	end))
end
pl.PlayerAdded:Connect(PlayerAdded)