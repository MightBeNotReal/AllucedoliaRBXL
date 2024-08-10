---[[ Services
local rs =                   game:GetService("ReplicatedStorage")
local sss =                  game:GetService("ServerScriptService")
local pls =                  game:GetService("Players")
local ss =                   game:GetService("ServerStorage")
local ts =                   game:GetService("TweenService")

local _itemInfo =            require(rs.ItemInfo.ItemInfo)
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
local ImperialBadgeHolders = { "EndTheTrueDemon", "PlagueDoctorTVINK2", "besenfr", "igiwar", "jeanmiep" }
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

PDAPullOutEvent.OnServerEvent:Connect(function(_, character)
	local WalkSpeed = character.Humanoid.WalkSpeed

	if WalkSpeed > 0 then
		character.Humanoid.WalkSpeed = 0

		character.InventoryPDA.ScreenPart.AUTHORITY.Enabled = true

		task.wait(0.8)
		
		character.InventoryPDA.ScreenPart.Attachment.PointLight.Enabled = true
		ts:Create(character.InventoryPDA.ScreenPart.Attachment.PointLight, TweenInfo.new(1.2, Enum.EasingStyle.Circular), { Brightness = 8 }):Play()
		
	else
		character.Humanoid.WalkSpeed = 16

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
			if item.Parent ~= Player.InHand and #Player.InHand:GetChildren() > 0 then return end
			if player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed <= 0 then return end
			
			local BonusWeight = 0
			if item:GetAttribute("Mag") ~= nil then
				BonusWeight = item:GetAttribute("Mag") * _itemInfo[item.Name].BonusWeightPerBullet
			elseif item:FindFirstChild("Data") then
				BonusWeight = require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet
			end

			local ItemWeight = _itemInfo[item.Name].Weight + BonusWeight
			local WeightGui = player.PlayerGui.PDAUI.Inventory.WeightLabel
			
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
		local PDAWeld = InventoryPDA.InventoryPDA:Clone()
		
		local weldPart = character:WaitForChild(badgeWeld.WeldPart.Value.Name)
		local weldPartPDA = character:WaitForChild(PDAWeld.WeldPart.Value.Name)
		
		if table.find(ImperialBadgeHolders, Player.Name) then
			WeldThing(badgeWeld.PrimaryPart, weldPart, badgeWeld.WeldPart.Value.CFrame:Inverse() * badgeWeld.PrimaryPart.CFrame)
			badgeWeld.Parent = character
		end

		WeldThing(radioWeld, weldPart, radioWeld.WeldPart.Value.CFrame:Inverse() * radioWeld.CFrame)
		radioWeld.Parent = character
		
		WeldModel(PDAWeld, weldPartPDA, PDAWeld.WeldPart.Value.CFrame:Inverse() * PDAWeld.PrimaryPart.CFrame)
		PDAWeld.Parent = character

		character.Humanoid.Died:Connect(function()
			Player.WeightInt.Value = 0
			Player.Items.Value = 0
		end)
	end)
end)