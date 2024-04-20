---[[ Services
local rs =                   game:GetService("ReplicatedStorage")
local sss =                  game:GetService("ServerScriptService")
local pls =                  game:GetService("Players")
local ss =                   game:GetService("ServerStorage")
-- ]]

---[[ Events, etc
local Events = rs.RemoteEvents

local InventoryEvent =       Events.Inventory.InventoryEvent
local PDAPullOutEvent =      Events.Inventory.PDAPullOutEvent

local PickUpEvent =          sss.ServerBindables.ItemPickUpEvent

local DropActionEvent =      Events.ItemActions.DropAction
-- ]]

---[[ Data used for logic
local ItemInfo = rs.ItemInfo

local MaxItems = 16
local MaxWeight = 8
--]]

---[[ References
local ImperialBadge = ss.EquipmentRigs.ImperialBadgeRig
local InventoryPDA = ss.EquipmentRigs.InventoryPDARig
--]]

---[[ Tables
local ImperialBadgeHolders = { "EndTheTrueDemon", "farmerjoe911", "PlagueDoctorTVINK2" }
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
	else
		character.Humanoid.WalkSpeed = 16
	end
end)

sss.ServerBindables.CharacterLoadedFirstTime.Event:Connect(function(player)
	local character = player.Character

	if character:FindFirstChild("InventoryPDA") then return end

	local badgeWeld = ImperialBadge.ImperialBadge:Clone()
	local PDAWeld = InventoryPDA.InventoryPDA:Clone()
	
	local weldPart = character:WaitForChild(badgeWeld.WeldPart.Value.Name)
	local weldPartPDA = character:WaitForChild(PDAWeld.WeldPart.Value.Name)
	
	if table.find(ImperialBadgeHolders, player.Name) then
		WeldThing(badgeWeld.PrimaryPart, weldPart, badgeWeld.WeldPart.Value.CFrame:Inverse() * badgeWeld.PrimaryPart.CFrame)
		badgeWeld.Parent = character
	end
	
	WeldModel(PDAWeld, weldPartPDA, PDAWeld.WeldPart.Value.CFrame:Inverse() * PDAWeld.PrimaryPart.CFrame)
	PDAWeld.Parent = character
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
			
			local itemInfo = ItemInfo:FindFirstChild(item.Name)
			
			local ItemWeight = itemInfo:FindFirstChild("Weight").Value
			local WeightGui = player.PlayerGui.PDAUI.Inventory.WeightLabel
			
			if Items.Value + 1 > MaxItems then
				return
			elseif Weight.Value + ItemWeight > MaxWeight then
				return
			else
				item.Parent = Inventory
				
				Items.Value += 1
				Weight.Value += ItemWeight

				WeightGui.Text = " Weight: ".. string.format("%.3f", Weight.Value).. " kg"
				
				InventoryEvent:FireClient(Player, item.Name)
			end
		end
	end)
	
	DropActionEvent.OnServerEvent:Connect(function(Player, ItemName)
		local SelectedItem = Inventory:FindFirstChild(ItemName)
		if not SelectedItem then return end

		local ItemWeight = rs.ItemInfo:FindFirstChild(ItemName).Weight

		if SelectedItem:IsA("Model") then
			SelectedItem.Parent = game.Workspace
			SelectedItem:SetPrimaryPartCFrame(Player.Character.HumanoidRootPart.CFrame + Vector3.new(0, 0, 2))
		else
			SelectedItem.Parent = game.Workspace
			SelectedItem.CFrame = Player.Character.HumanoidRootPart.CFrame + Vector3.new(0, 0, 2)
		end

		Weight.Value = math.clamp(Weight.Value - ItemWeight.Value, 0, 8)

		Items.Value -= 1

		if Weight.Value == 0 then
			Player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " [No secondary equipment detected]"
		else
			Player.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " Weight: ".. string.format("%.3f", Weight.Value).. " kg"
		end
	end)
	
	Player.CharacterAdded:Connect(function(character)
		if character:FindFirstChild("InventoryPDA") then return end

		local badgeWeld = ImperialBadge.ImperialBadge:Clone()
		local PDAWeld = InventoryPDA.InventoryPDA:Clone()
		
		local weldPart = character:WaitForChild(badgeWeld.WeldPart.Value.Name)
		local weldPartPDA = character:WaitForChild(PDAWeld.WeldPart.Value.Name)
		
		if table.find(ImperialBadgeHolders, Player.Name) then
			WeldThing(badgeWeld.PrimaryPart, weldPart, badgeWeld.WeldPart.Value.CFrame:Inverse() * badgeWeld.PrimaryPart.CFrame)
			badgeWeld.Parent = character
		end
		
		WeldModel(PDAWeld, weldPartPDA, PDAWeld.WeldPart.Value.CFrame:Inverse() * PDAWeld.PrimaryPart.CFrame)
		PDAWeld.Parent = character

		character.Humanoid.Died:Connect(function()
			Player.WeightInt.Value = 0
			Player.Items.Value = 0
		end)
	end)
end)