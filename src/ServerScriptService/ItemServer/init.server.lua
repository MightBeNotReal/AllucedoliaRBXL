local pls = game:GetService("Players")
local ss = game:GetService("ServerStorage")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local cs = game:GetService("CollectionService")

local _ = require(rs.TheGreatHandler)
local service = _.RegisterService("Items", {"Items.Handling", "Items.Data"})

local unpack = task.spawn(_.UnpackService())

local _handling = unpack("Items.Handling")
local _itemInfo = unpack("Items.Data")

local _walkState = unpack("WalkStateManager")

local _weapons = unpack("Weapons")
local _animate = unpack("Animations")

local HashSet = unpack("HashSet")

local _CSNS = unpack("CSNS")

local MaxItems = 16
local MaxWeight = 10
-- TODO: Would be cool to unhardcode this

local inAnimationTable = {
    "rbxassetid://18189557586"
}

--#region Public API
local function FindItemInPlayer(player, itemName): boolean
    if player.InHand:FindFirstChild(itemName) then return true end
    if player.Inventory:FindFirstChild(itemName) then return true end

    return false
end

local function PickUpItemCheck(player: Player, item)
    local itemName = item.Name
    if player.Character:FindFirstChildOfClass("BoolValue") then
        _CSNS.FetchMessage("Can't pick up something while my hands are busy.", "CantPickUpBusy".. itemName, player,
        { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        return false
    end
    if player.Character:FindFirstChild("RadioInhand") then
        _CSNS.FetchMessage("Can't pick up something while I hold a radio.", "CantPickUpRadio".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        return false
    end
    if player.Character:FindFirstChild("FlashlightInhand") then 
        _CSNS.FetchMessage("Can't pick up something while I hold a flashlight.", "CantPickUpFlashlight".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        return false 
    end

    if player.Character.Humanoid.WalkSpeed <= 0 then return false end

    local inHandItem = player.InHand:FindFirstChildOfClass("Model")
    if inHandItem ~= nil then
        _CSNS.FetchMessage("Can't pick up something while I have item in hand.", "CantPickUp".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        
        return false
    end

    for _, v in pairs(player.Character.Humanoid.Animator:GetPlayingAnimationTracks()) do
        if inAnimationTable[v.Animation.AnimationId] then return false end
    end

    if _itemInfo[itemName].OnlyOne and FindItemInPlayer(player, itemName) then 
        _CSNS.FetchMessage(_itemInfo[itemName].OnlyOneMessage, "OnlyOne".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        
        return false
    end

    -- TODO rework FUCKING animations module if this shit one more time breaks I will kill everything
    local animating = rs.RemoteEvents.Animating

    local placeHolder = Instance.new("Model", player.InHand)
    placeHolder.Name = "PickUpPlaceholder"

    animating.new:FireClient(player, "PickUp", "rbxassetid://18391608545", player.Character.Humanoid.Animator, { 
        speed = 1.65, eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "Das Ende", pauseOnTrigger = true })
    animating.Play:FireClient(player, "PickUp", 0.2, false)

    if item:IsA("Model") then 
        service:FirePromiseExclusively(player, "InteractionInterestPos", item.PrimaryPart.Position)
    else service:FirePromiseExclusively(player, "InteractionInterestPos", item.Position) end

    return true
end

local function PickUpItem(player, item)
    local BonusWeight = 0
    if item:GetAttribute("Mag") ~= nil then
        BonusWeight = item:GetAttribute("Mag") * _itemInfo[item.Name].BonusWeightPerBullet
    elseif item:FindFirstChild("Data") then
        BonusWeight = require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet
    end

    local itemData = require(player.InventoryData)

    local ItemWeight = _itemInfo[item.Name].Weight + BonusWeight
    if itemData.Items + 1 > MaxItems then return end
    if itemData.Weight + ItemWeight > MaxWeight then return end

    itemData.Items += 1
    itemData.Weight += ItemWeight

    item.Parent = player.Inventory
        
    -- todo: when the inventory client is rewritten replace this with a promise
    service:FirePromiseExclusively("") 
end

local function PickUpPrimary(player, item)
    if _weapons[item.Name] == nil or _weapons.GetWeaponType(item.Name) ~= _weapons.WeaponType.Primary then return end

    local Items = player.Items
    local Weight = player.WeightInt

    local BonusWeight = 0
    if item:GetAttribute("Mag") ~= nil then
        BonusWeight = item:GetAttribute("Mag") * _itemInfo[item.Name].BonusWeightPerBullet
    elseif item:FindFirstChild("Data") then
        BonusWeight = require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet
    end

    local ItemWeight = _itemInfo[item.Name].Weight + BonusWeight
    
    if Items.Value + 1 > 16 then
        return
    elseif Weight.Value + ItemWeight > 8 then
        return
    else
        Items.Value += 1
        if item.Parent ~= player.InHand then
            Weight.Value += ItemWeight
        end

        item.Parent = player.Inventory

        rs.RemoteEvents.Inventory.InventoryEvent:FireClient(player, item.Name)
        _weapons.HandleEquiping(player, item.Name)
    end
end

local function DropItem(Player: Player, ItemName)
    local SelectedItem = Player.Inventory:FindFirstChild(ItemName)
    if not SelectedItem then return end

    local itemInfo = _itemInfo[ItemName]

    local BonusWeight = 0
    if SelectedItem:GetAttribute("Mag") ~= nil then
        BonusWeight = SelectedItem:GetAttribute("Mag") * _itemInfo[ItemName].BonusWeightPerBullet
    elseif SelectedItem:FindFirstChild("Data") then
        BonusWeight = (require(SelectedItem.Data).Mag * _itemInfo[ItemName].BonusWeightPerBullet)
        if require(SelectedItem.Data).Feeded or require(SelectedItem.Data).Jammed then BonusWeight += _itemInfo[ItemName].BonusWeightPerBullet end
    end

    local ItemWeight = _itemInfo[ItemName].Weight + BonusWeight

    if SelectedItem:IsA("Model") then
        SelectedItem.Parent = game.Workspace
        SelectedItem:SetPrimaryPartCFrame(Player.Character.HumanoidRootPart.CFrame + Player.Character.HumanoidRootPart.CFrame.LookVector * 2)

        local events = HashSet.New()
        for _, v in pairs(SelectedItem:GetDescendants()) do
            if v:IsA("BasePart") then
                events:Add(v.Touched:Connect(function()
                    local sound = rs.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                    sound.Parent = v
    
                    sound:Play()
    
                    for _, vv in ipairs(events) do vv:Disconnect() events[vv] = nil end
    
                    sound.Played:Wait()
                    sound:Destroy()
                end))
            end
        end
    else
        SelectedItem.Parent = game.Workspace
        SelectedItem.CFrame = Player.Character.HumanoidRootPart.CFrame + Player.Character.HumanoidRootPart.CFrame.LookVector * 2

        SelectedItem.Touched:Once(function()
            local sound = rs.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
            sound.Parent = SelectedItem

            sound:Play()

            sound.Played:Wait()
            sound:Destroy()
        end)
    end
end
--#endregion

--#region Proximity Prompt Handling
local function UpdateProximityPrompt(prompt: ProximityPrompt)
    prompt.HoldDuration = _itemInfo[prompt.Name].PickupTime
    prompt.MaxActivationDistance = _itemInfo[prompt.Name].MaxPickupDistance

    prompt.PromptButtonHoldBegan:Connect(function(player)
        if not PickUpItemCheck(player, prompt.Parent.Name) then return end

        prompt.Triggered:Once(function()
            _animate.RemoteStop(player, "PickUp", 0.2)
            if _weapons.GetWeaponType(prompt.Parent.Name) == _weapons.WeaponType.Primary then
                PickUpPrimary(player, prompt.Parent)
            else PickUpItem(player, prompt.Parent) end

            player.InHand.PickUpPlaceholder:Destroy()
        end)

        prompt.PromptButtonHoldEnded:Once(function()
            _animate.RemoteStop(player, "PickUp", 0.2)
            player.InHand.PickUpPlaceholder:Destroy()
        end)
    end)
end

for _, v in pairs(workspace:GetDescendants()) do
    if v:IsA("ProximityPrompt") and v:HasTag("PickupPrompt") then UpdateProximityPrompt(v) end
end

workspace.DescendantAdded:Connect(function(descendant)
    if descendant:IsA("ProximityPrompt") and descendant:HasTag("PickupPrompt") then UpdateProximityPrompt(descendant) end
end)
--#endregion

--#region Flashlight Handling (and a bit of radio)
local messages = {
    FullCharge = {
        "It's fully charged.",
        "Full on charge.",
        "It's charged fully.",
        "It's full.",
        "it's full of energy."
    },
    
    Charged = {
        "It's charged.",
        "Less than full.",
        "Almost full.",
    },
    
    AlmostDead = {
        "I fear it's almost out.",
        "There's almost nothing.",
        "It's kinda dead.",
        "Almost no energy left."
    },
    
    DeadLol = {
        "I don't even have to try.",
        "It's dead.",
        "No power left.",
        "It will last for mere 10 seconds."
    }
}

local function GetFlashlightChargeText(charge)
	if charge >= 360 then return messages.FullCharge[math.random(1, #messages.FullCharge)] end
	if charge < 360 and charge >= 180 then return messages.Charged[math.random(1, #messages.Charged)] end
	if charge <= 180 and charge > 40 then return messages.AlmostDead[math.random(1, #messages.AlmostDead)]  end
	if charge <= 40 then return messages.DeadLol[math.random(1, #messages.DeadLol)] end
end

local function WeldThing(partA, partB, offset)
	partA.CFrame = partB.CFrame * offset
	
	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = partA
	weldConstraint.Part1 = partB
	weldConstraint.Parent = partA
end

local function WeldModel(model, partB, offset)
	model:SetPrimaryPartCFrame(partB.CFrame * offset)

	local weldConstraint = Instance.new("WeldConstraint")
	weldConstraint.Part0 = model.PrimaryPart
	weldConstraint.Part1 = partB
	weldConstraint.Parent = model.PrimaryPart
end

local function OnFlashlightDropped(holder: Player, flashlight: BasePart)
    if flashlight.Light.Attachment.Light.Enabled then
        task.delay(4, function()
            ts:Create(flashlight.Light.Attachment.Light, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.In), { Brightness = 0 }):Play()
            for _, v in pairs(flashlight.LightsBlock.LightSurface:GetChildren()) do
                ts:Create(v, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { ImageTransparency = 1 }):Play()
            end

            task.wait(3)

            flashlight.Light.Attachment.Light.Enabled = false
            flashlight.LightsBlock.LightSurface:Destroy()
        end)
    end

    local holderData = require(holder.InventoryData)

    if holderData.FlashlightPowerLeft > 0 then
        local prox = flashlight.ProximityPrompt
        prox.ActionText = GetFlashlightChargeText(holderData.FlashlightPowerLeft)

        prox:RemoveTag("UnTouchableUIElement")
        prox.Enabled = true

        local corpseCharge = holderData.FlashlightPowerLeft

        local connect = nil
        connect = prox.Triggered:Connect(function(user)
            local userPlrData = require(user.PlayerData)
            local userData = require(user.InventoryData)

            if user.Character:FindFirstChild("Flashlight") then
                local userCharge = userData.FlashlightPowerLeft

                user.Character.Flashlight:Destroy()
                --Todo: replace this with a promise
                rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)

                corpseCharge = userData.FlashlightPowerLeft
                userData.FlashlightPowerLeft = userCharge
                
                local partA = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
                local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
            
                WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
                partA.Parent = user.Character
                    
                prox.ActionText = GetFlashlightChargeText(corpseCharge)
            else
                connect:Disconnect()

                local partA = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
                local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
            
                WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
                partA.Parent = user.Character

                flashlight:Destroy()
                -- TODO: Replace this with a promise
                rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)
            end
         end)
    else task.delay(60, function() flashlight:Destroy() end) end
end

local currentLightRights = {}
local moreLightRights = {}

local FlashlightYummers = {
    WeldFlashlight = function(player)
        local char = player.Character
		char.Flashlight:Destroy()

        local userPlrData = require(player.PlayerData)
		local partA = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
		local partB = char:FindFirstChild(partA.WeldPart.Value.Name)

		WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
		partA.Parent = char

		local animations = {
			["Primary"] = "rbxassetid://80977820977121",
			["Secondary"] = "rbxassetid://115364846569646"
		}
		local item = player.InHand:FindFirstChildOfClass("Model")
		if item then
			if _weapons.GetWeaponType(item.Name) ~= nil then
				_walkState.UpdateRunningState(player)
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "new", { 
					animationId = animations[_weapons.GetWeaponType(item.Name)], animator = player.Character.Humanoid.Animator, speed = 0.6, 
					eventCallback = 0, callbackEvent = rs.RemoteEvents.Weapons.ClientBindables.UpdateAnimPlay, priority = Enum.AnimationPriority.Action2, looped = true })
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Play", { transitionTime = 0.8 })

				require(item.Data).Softblocked = true
			end
		end
    end,
    UnweldFlashlight = function(player)
        local char = player.Character

		if currentLightRights[char.FlashlightInhand] then currentLightRights[char.FlashlightInhand]:Disconnect() end
		if moreLightRights[char.FlashlightInhand] then moreLightRights[char.FlashlightInhand]:Disconnect() end
		
		if char:FindFirstChild("FlashlightInhand") then
			char.FlashlightInhand:Destroy()
		end

        local userPlrData = require(player.PlayerData)
		local radioWeld = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
		local weldPart = char:FindFirstChild(radioWeld.WeldPart.Value.Name)

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = char

		local item = player.InHand:FindFirstChildOfClass("Model")
		if item then
			if _weapons.GetWeaponType(item.Name) ~= nil then
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Stop", { transitionTime = 0.8 })

				task.delay(0.8, function() require(item.Data).Softblocked = false end)
			end
		end
    end,
    KillTheLight = function(player)
        local char = player.Character

		cs:RemoveTag(char.FlashlightInhand.LightsBlock.LightSurface, "LightSurface")

		char.FlashlightInhand.Light.Attachment.Light.Enabled = false
		char.FlashlightInhand.LightsBlock.LightSurface.Enabled = false

		local sound = rs.Sounds.Menu.FlashlightLol:Clone()
		sound.Parent = char
		sound:Play()

		task.delay(2, function() sound:Destroy() end)
    end,
    LiveThisLight = function(player)
        local char = player.Character
		char.FlashlightInhand.Light.Attachment.Light.Enabled = true

		char.FlashlightInhand.LightsBlock.LightSurface.Enabled = true
		char.FlashlightInhand.LightsBlock.LightSurface.PlayerToHideFrom = player

		cs:AddTag(char.FlashlightInhand.LightsBlock.LightSurface, "LightSurface")

		currentLightRights[char.FlashlightInhand] = char.Humanoid.Died:Once(function()
			char.FlashlightInhand.WeldConstraint:Destroy()
			char.FlashlightInhand.CanCollide = true

			char.FlashlightInhand.Parent = workspace
		end)
		moreLightRights[char.FlashlightInhand] = char.Humanoid.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Ragdoll then
				char.FlashlightInhand.WeldConstraint:Destroy()
				char.FlashlightInhand.CanCollide = true

				moreLightRights[char.FlashlightInhand]:Disconnect()
				char.FlashlightInhand.Parent = workspace
			end
		end)

		local sound = rs.Sounds.Menu.FlashlightLol:Clone()
		sound.Parent = char
		sound:Play()

		task.delay(2, function() sound:Destroy() end)
    end,
    StutterLight = function(player)
        local char = player.Character
		if char:FindFirstChild("FlashlightInhand") then
			local change = math.random(0, 70) / 10
			ts:Create(char.FlashlightInhand.Light.Attachment.Light, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Brightness = 14 - change }):Play()

			for _, v in char.FlashlightInhand.LightsBlock.LightSurface:GetChildren() do
				ts:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { ImageTransparency = 0.1 + change / 10 }):Play()
			end
		end
    end,
    LightDeath = function(player)
        local char = player.Character

		ts:Create(char.FlashlightInhand.Light.Attachment.Light, TweenInfo.new(0.84, Enum.EasingStyle.Bounce), { Brightness = 0 }):Play()
		task.delay(0.84, function() char.FlashlightInhand.Light.Attachment.Light.Enabled = false end)

		for _, v in char.FlashlightInhand.LightsBlock.LightSurface:GetChildren() do
			ts:Create(v, TweenInfo.new(0.84, Enum.EasingStyle.Elastic), { ImageTransparency = 1 }):Play()
		end
		task.delay(0.84, function() char.FlashlightInhand.LightsBlock.LightSurface.Enabled = false end)

		task.delay(4.2, function()
			local item = player.InHand:FindFirstChildOfClass("Model")
			if item then
				if _weapons.GetWeaponType(item.Name) ~= nil then
					rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Stop", { transitionTime = 0.8 })
	
					task.delay(0.8, function() require(item.Data).Softblocked = false end)
				end
			end
		end)

		currentLightRights[char.FlashlightInhand]:Disconnect()
		moreLightRights[char.FlashlightInhand]:Disconnect()
    end,
    TossOut = function(player)
        local char = player.Character
		local flash = char.FlashlightInhand

		flash.WeldConstraint:Destroy()
		flash.CanCollide = true

		flash.Velocity = (char.HumanoidRootPart.CFrame.LookVector * -8)
		+ (char.HumanoidRootPart.CFrame.RightVector * -2) + Vector3.new(0, 15, 0)

		flash.Parent = workspace
    end
}

local function OnRadioDropped(holder: Player, radio: BasePart)
    -- there must be some function I did not make yet
end
--#endregion

--#region Character Managment
local ImperialBadgeHolders = { 
    "EndTheTrueDemon", 
    "PlagueDoctorTVINK2", 
    "besenfr", 
    "igiwar", 
    "jeanmiep"
}

local function GlueEquipmentToTheCharacter(character, gender)
    local rig = ss.EquipmentRigs[gender.. "EquipmentRig"]
    for _, v in pairs(rig.Welds:GetChildren()) do
        local weldPart = character:WaitForChild(v.WeldPart.Value.Name)

        if v:IsA("Model") then
            if v.Name == "ImperialBadge" and not ImperialBadgeHolders[character.Name] then continue end

            WeldModel(v, weldPart, v.WeldPart.Value.CFrame:Inverse() * v.PrimaryPart.CFrame)
            v.Parent = character
        else
            WeldThing(v, weldPart, v.WeldPart.Value.CFrame:Inverse() * v.CFrame)
            v.Parent = character
        end
    end
end

local function OnPDAPullOut(player, character)
    local WalkSpeed = character.Humanoid.WalkSpeed

	if WalkSpeed > 0 then
		_walkState.ChangeWalkSpeed(player, 0)

		character.InventoryPDA.ScreenPart.AUTHORITY.Enabled = true

		task.wait(0.8)
		
		character.InventoryPDA.ScreenPart.Attachment.PointLight.Enabled = true
		ts:Create(character.InventoryPDA.ScreenPart.Attachment.PointLight, TweenInfo.new(1.2, Enum.EasingStyle.Circular), { Brightness = 8 }):Play()
		
	else
		_walkState.ChangeWalkSpeed(player, 16)

		character.InventoryPDA.ScreenPart.AUTHORITY.Enabled = false

		ts:Create(character.InventoryPDA.ScreenPart.Attachment.PointLight, TweenInfo.new(1.2, Enum.EasingStyle.Circular), { Brightness = 0 }):Play()
		task.delay(1.2, function() character.InventoryPDA.ScreenPart.Attachment.PointLight.Enabled = false end)

	end
end

pls.PlayerAdded:Connect(function(player)
    local inventoryData = script.InventoryData:Clone()
    inventoryData.Parent = player

    player.CharacterAppearanceLoaded:Connect(function(character)
        --! replace all of this with singular rig when character setup is invented
        --* guess what? Invent character setup later
        local playerData = require(player:WaitForChild("PlayerData"))
        GlueEquipmentToTheCharacter(character, playerData.CharacterGender)

		character.Humanoid.Died:Once(function()
            local data = require(inventoryData)

            data.Weight, data.Items = 0, 0

            data.FlashlightAccumulated, data.FlashlightPowerLeft = 0, 420

            data.HasFlashlight, data.HasRadio = true, true
            data.RadioDead, data.CurrentWavelength = false, "70.000"

            data.RadioDeathThreshold = math.random(4, 8)

			if character:FindFirstChild("Flashlight") then
                if data.FlashlightPowerLeft > 0 then
                    local prompt = ss.EquipmentRigs.FemaleEquipmentRig.FlashlightInhand.ProximityPrompt:Clone()
				
					prompt.Parent = character.Flashlight

					local name = string.split(string.lower(player.DisplayName), "")
					if name[#name] == "s" then
						prompt.ObjectText = player.DisplayName.. "' Flashlight"
					else prompt.ObjectText = player.DisplayName.. "'s Flashlight" end
					prompt.ActionText = GetFlashlightChargeText(data.FlashlightPowerLeft)

					prompt:RemoveTag("UnTouchableUIElement")
					prompt.Enabled = true
                    
					local corpseCharge = data.FlashlightPowerLeft
				
					local connect = nil
					connect = prompt.Triggered:Connect(function(user)
                        local userPlrData = require(user.PlayerData)
                        local userData = require(user.InventoryData)

				    	if user.Character:FindFirstChild("Flashlight") then
							local userCharge = userData.FlashlightPowerLeft

							user.Character.Flashlight:Destroy()
                            --Todo: replace this with a promise
							rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)

							corpseCharge = userData.FlashlightPowerLeft
							userData.FlashlightPowerLeft = userCharge
							
							local partA = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
							local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
						
							WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
							partA.Parent = user.Character
								
							prompt.ActionText = GetFlashlightChargeText(corpseCharge)
						else
							connect:Disconnect()

							local partA = ss.EquipmentRigs[userPlrData.CharacterGender.. "EquipmentRig"].FlashlightInhand:Clone()
							local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
						
							WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
							partA.Parent = user.Character

                            character.Flashlight:Destroy()
                            -- TODO: Replace this with a promise
							rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)
						end
					end)
				end
			end
        end)
    end)
end)
--#endregion

-- yummer init
local takePromise = task.spawn(service:TakePromise())

takePromise("EquipItem", function(player, itemName) _handling["Equip".. itemName](player) end)
takePromise("FlashlightNetcode", function(player, task) FlashlightYummers[task](player) end)

takePromise("FlashlightDropped", OnFlashlightDropped)
takePromise("RadioDropped", OnRadioDropped)

takePromise("PDAPullOut", OnPDAPullOut)

service:GivePromise("FlashlightDropped")
service:GivePromise("RadioDropped")

service:GivePromise("ResetItems")
service:GivePromise("ItemEquipped")

service:Init({PickUpItemCheck, PickUpPrimary, DropItem})