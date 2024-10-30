---[[ Services
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local rs =                   game:GetService("ReplicatedStorage")
local sss =                  game:GetService("ServerScriptService")
local pls =                  game:GetService("Players")
local ss =                   game:GetService("ServerStorage")
local ts =                   game:GetService("TweenService")

local _itemInfo =            require(rs.ItemInfo.ItemInfo)
local _walkState =           require(sss.MovementServer.WalkStateManager)
-- ]]

---[[ Events, etc
local Events = rs.RemoteEvents

local InventoryEvent =       Events.Inventory.InventoryEvent
local PDAPullOutEvent =      Events.Inventory.PDAPullOutEvent

local PickUpEvent =          sss.ServerBindables.Inventory.ItemPickUpEvent

local DropActionEvent =      Events.ItemActions.DropAction
-- ]]

---[[ Data used for logic
local MaxItems = 16
local MaxWeight = 8
--]]

---[[ References
local ImperialBadge = ss.EquipmentRigs.ImperialBadgeRig
local InventoryPDA = ss.EquipmentRigs.InventoryPDARig
--]]

---[[ Tables
local ImperialBadgeHolders = { "EndTheTrueDemon", "PlagueDoctorTVINK2", "besenfr", "igiwar", "jeanmiep", "farmerjoe911" }
--]]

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

local fullCharge = {
	"It's fully charged.",
	"Full on charge.",
	"It's charged fully.",
	"It's full.",
	"it's full of energy."
}

local charged = {
	"It's charged.",
	"Less than full.",
	"Almost full.",
}

local almostDead = {
	"I fear it's almost out.",
	"There's almost nothing.",
	"It's kinda dead.",
	"Almost no energy left."
}

local deadLol = {
	"I don't even have to try.",
	"It's dead.",
	"No power left.",
	"It will last for mere 10 seconds."
}

local function GetFlashlightChargeText(flashlightitself)
	local charge = 420 - flashlightitself:GetAttribute("Accumulated")

	if charge >= 360 then return fullCharge[math.random(1, #fullCharge)] end
	if charge < 360 and charge >= 180 then return charged[math.random(1, #charged)] end
	if charge <= 180 and charge > 40 then return almostDead[math.random(1, #almostDead)]  end
	if charge <= 40 then return deadLol[math.random(1, #deadLol)] end
end

workspace.ChildAdded:Connect(function(child)
	if child.Name == "FlashlightInhand" then
		if child.Light.Attachment.Light.Enabled then
			task.delay(4, function()
				ts:Create(child.Light.Attachment.Light, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.In), { Brightness = 0 }):Play()
				for _, v in child.LightsBlock.LightSurface:GetChildren() do
					ts:Create(v, TweenInfo.new(3, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { ImageTransparency = 1 }):Play()
				end

				task.wait(3)

				child.Light.Attachment.Light.Enabled = false
				child.LightsBlock.LightSurface:Destroy()
			end)
		end

		local Accumulated = child:GetAttribute("Accumulated")
		if (420 - Accumulated) > 0 then
			local prox = child:FindFirstChildOfClass("ProximityPrompt")
			prox.ActionText = GetFlashlightChargeText(child)

			prox:RemoveTag("UnTouchableUIElement")
			prox.Enabled = true
			
			local connect = nil
			connect = prox.Triggered:Connect(function(user)
				if user.Character:FindFirstChild("Flashlight") then
					local userCharge = user.Character.InventoryClient:GetAttribute("Accumulated")

					user.Character.Flashlight:Destroy()
					rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", Accumulated)
					
					child:SetAttribute("Accumulated", userCharge)
					
					local partA = ImperialBadge.FlashlightInhand:Clone()
					local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
				
					WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
					partA.Parent = user.Character
						
					prox.ActionText = GetFlashlightChargeText(child)
				else
					connect:Disconnect()

					local partA = ImperialBadge.FlashlightInhand:Clone()
					local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
				
					WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
					partA.Parent = user.Character

					rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", Accumulated)
					child:Destroy()
				end
			end)
		else Debris:AddItem(child, 60) end
	end
end)

PDAPullOutEvent.OnServerEvent:Connect(function(player, character)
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
end)

pls.PlayerAdded:Connect(function(Player)
	local Inventory =  Instance.new("Folder", Player)
	Inventory.Name = "Inventory"
	
	local Inhand =  Instance.new("Folder", Player)
	Inhand.Name = "InHand"
	
	local Weight = Instance.new("NumberValue", Player)
	Weight.Name = "WeightInt"
	Weight.Value = 0
	
	local Items = Instance.new("IntValue", Player)
	Items.Name = "Items"
	Items.Value = 0

	PickUpEvent.Event:Connect(function(item, player)
		if Player == player then
			if player.InHand:FindFirstChild("PickUpPlaceholder") then player.InHand.PickUpPlaceholder:Destroy() end
			if item.Parent ~= Player.InHand and #Player.InHand:GetChildren() > 0 then return end
			if player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed <= 0 then return end
			
			local BonusWeight = 0
			if item:GetAttribute("Mag") ~= nil then
				BonusWeight = item:GetAttribute("Mag") * _itemInfo[item.Name].BonusWeightPerBullet
			elseif item:FindFirstChild("Data") then
				BonusWeight = require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet
			end

			local ItemWeight = _itemInfo[item.Name].Weight + BonusWeight
			if Items.Value + 1 > MaxItems then
				return
			elseif Weight.Value + ItemWeight > MaxWeight then
				return
			else
				Items.Value += 1
				if item.Parent ~= player.InHand then
					Weight.Value += ItemWeight
				end

				item.Parent = Inventory
				
				InventoryEvent:FireClient(Player, item.Name)
			end
		end
	end)
	
	DropActionEvent.OnServerEvent:Connect(function(Player, ItemName)
		local SelectedItem = Inventory:FindFirstChild(ItemName)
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

			local events = {}
			for _, v in SelectedItem:GetDescendants() do
				if v:IsA("BasePart") then
					table.insert(events, v.Touched:Connect(function()
						local sound = rs.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
						sound.Parent = v
		
						sound:Play()
		
						for _, vv in events do vv:Disconnect() end
		
						sound.Played:Wait()
						sound:Destroy()
					end))
				end
			end
		else
			SelectedItem.Parent = game.Workspace
			SelectedItem.CFrame = Player.Character.HumanoidRootPart.CFrame + Vector3.new(0, 0, 2)

			SelectedItem.Touched:Once(function()
				local sound = rs.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
				sound.Parent = SelectedItem

				sound:Play()

				sound.Played:Wait()
				sound:Destroy()
			end)
		end

		Weight.Value = math.clamp(Weight.Value - ItemWeight, 0, 8)

		Items.Value -= 1

		if Weight.Value == 0 then
			Player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " [No secondary equipment detected]"
		else
			Player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " Weight: ".. string.format("%.3f", Weight.Value).. " kg"
		end
	end)
	
	Player.CharacterAppearanceLoaded:Connect(function(character)
		local badgeWeld = ImperialBadge.ImperialBadge:Clone()
		local radioWeld = ImperialBadge.RadioYeah:Clone()
		local flashlightWeld = ImperialBadge.Flashlight:Clone()
		local PDAWeld = InventoryPDA.InventoryPDA:Clone()

		character:WaitForChild("InventoryClient"):SetAttribute("Accumulated", 0)
		
		local weldPart = character:WaitForChild(badgeWeld.WeldPart.Value.Name)
		local weldPartFlash = character:WaitForChild(flashlightWeld.WeldPart.Value.Name)
		local weldPartPDA = character:WaitForChild(PDAWeld.WeldPart.Value.Name)
		
		if table.find(ImperialBadgeHolders, Player.Name) then
			WeldThing(badgeWeld.PrimaryPart, weldPart, badgeWeld.WeldPart.Value.CFrame:Inverse() * badgeWeld.PrimaryPart.CFrame)
			badgeWeld.Parent = character
		end

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = character

		WeldThing(flashlightWeld, weldPartFlash, flashlightWeld.WeldPart.Value.CFrame:Inverse() * flashlightWeld.CFrame)
		flashlightWeld.Parent = character
		
		WeldModel(PDAWeld, weldPartPDA, PDAWeld.WeldPart.Value.CFrame:Inverse() * PDAWeld.PrimaryPart.CFrame)
		PDAWeld.Parent = character

		character.Humanoid.Died:Once(function()
			Player.WeightInt.Value = 0
			Player.Items.Value = 0

			if character:FindFirstChild("Flashlight") then
				if 420 - character.InventoryClient:GetAttribute("Accumulated") > 0 then
					local prompt = ImperialBadge.FlashlightInhand.ProximityPrompt:Clone()
					prompt.Parent = character.Flashlight

					local name = string.split(string.lower(Player.Name), "")
					if name[#name] == "s" then
						prompt.ObjectText = Player.Name.. "' Flashlight"
					else prompt.ObjectText = Player.Name.. "'s Flashlight" end
					prompt.ActionText = GetFlashlightChargeText(character.InventoryClient)

					prompt:RemoveTag("UnTouchableUIElement")
					prompt.Enabled = true

					character.Flashlight:SetAttribute("Accumulated", character.InventoryClient:GetAttribute("Accumulated"))
					local corpseCharge = character.InventoryClient:GetAttribute("Accumulated")
				
					local connect = nil
					connect = prompt.Triggered:Connect(function(user)
				    	if user.Character:FindFirstChild("Flashlight") then
							local userCharge = user.Character.InventoryClient:GetAttribute("Accumulated")

							user.Character.Flashlight:Destroy()
							rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)
							
							character.Flashlight:SetAttribute("Accumulated", userCharge)
							corpseCharge = userCharge
							
							local partA = ImperialBadge.FlashlightInhand:Clone()
							local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
						
							WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
							partA.Parent = user.Character
								
							prompt.ActionText = GetFlashlightChargeText(character.InventoryClient)
						else
							connect:Disconnect()

							local partA = ImperialBadge.FlashlightInhand:Clone()
							local partB = user.Character:FindFirstChild(partA.WeldPart.Value.Name)
						
							WeldThing(partA, partB, partA.WeldPart.Value.CFrame:Inverse() * partA.CFrame)
							partA.Parent = user.Character

							rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(user, "FlashlightUpdate", corpseCharge)
							character.Flashlight:Destroy()
						end
					end)
				end
			end
		end)
	end)
end)

local currentLightRights = {}
local moreLightRights = {}

rs.RemoteEvents.ItemActions.FlashLightAnimation.OnServerEvent:Connect(function(player, msg)
	if msg == "WeldFlashlightPls" then
		local char = player.Character
		char.Flashlight:Destroy()

		local partA = ImperialBadge.FlashlightInhand:Clone()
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

	elseif msg == "UnWeldFlashlightPls" then
		local char = player.Character

		if currentLightRights[char.FlashlightInhand] ~= nil then currentLightRights[char.FlashlightInhand]:Disconnect() end
		if moreLightRights[char.FlashlightInhand] ~= nil then moreLightRights[char.FlashlightInhand]:Disconnect() end
		
		if char:FindFirstChild("FlashlightInhand") then
			char.FlashlightInhand:Destroy()
		end

		local radioWeld = ImperialBadge.Flashlight:Clone()
		local weldPart = char:FindFirstChild(radioWeld.WeldPart.Value.Name)

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = char

		local item = player.InHand:FindFirstChildOfClass("Model")
		if item then
			if require(sss.WeaponsServer.WeaponData).GetWeaponType(item.Name) ~= nil then
				rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Stop", { transitionTime = 0.8 })

				task.delay(0.8, function() require(item.Data).Softblocked = false end)
			end
		end

	elseif msg == "KILLTHISLIGHT" then
		local char = player.Character

		CollectionService:RemoveTag(char.FlashlightInhand.LightsBlock.LightSurface, "LightSurface")

		char.FlashlightInhand.Light.Attachment.Light.Enabled = false
		char.FlashlightInhand.LightsBlock.LightSurface.Enabled = false

		local sound = rs.Sounds.Menu.FlashlightLol:Clone()
		sound.Parent = char
		sound:Play()

		task.delay(2, function() sound:Destroy() end)

	elseif msg == "LIVETHISLIGHT" then
		local char = player.Character
		char.FlashlightInhand.Light.Attachment.Light.Enabled = true

		char.FlashlightInhand.LightsBlock.LightSurface.Enabled = true
		char.FlashlightInhand.LightsBlock.LightSurface.PlayerToHideFrom = player

		CollectionService:AddTag(char.FlashlightInhand.LightsBlock.LightSurface, "LightSurface")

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

	elseif msg == "StutterLight" then
		local char = player.Character
		if char:FindFirstChild("FlashlightInhand") then
			local change = math.random(0, 70) / 10
			ts:Create(char.FlashlightInhand.Light.Attachment.Light, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Brightness = 14 - change }):Play()

			for _, v in char.FlashlightInhand.LightsBlock.LightSurface:GetChildren() do
				ts:Create(v, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { ImageTransparency = 0.1 + change / 10 }):Play()
			end
		end

	elseif msg == "LightDeath" then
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
				if require(sss.WeaponsServer.WeaponData).GetWeaponType(item.Name) ~= nil then
					rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(player, "HandOccupy", "Stop", { transitionTime = 0.8 })
	
					task.delay(0.8, function() require(item.Data).Softblocked = false end)
				end
			end
		end)

		currentLightRights[char.FlashlightInhand]:Disconnect()
		moreLightRights[char.FlashlightInhand]:Disconnect()

	elseif msg == "TOSSITOUTLOL" then
		local char = player.Character
		local flash = char.FlashlightInhand

		flash.WeldConstraint:Destroy()
		flash.CanCollide = true

		flash.Velocity = (char.HumanoidRootPart.CFrame.LookVector * -8)
		+ (char.HumanoidRootPart.CFrame.RightVector * -2) + Vector3.new(0, 15, 0)

		flash.Parent = workspace

	else
		local char = player.Character
		local flash = char:FindFirstChild("FlashlightInhand")

		if flash then flash:SetAttribute("Accumulated", msg) end
		char.InventoryClient:SetAttribute("Accumulated", msg)
	end
end)