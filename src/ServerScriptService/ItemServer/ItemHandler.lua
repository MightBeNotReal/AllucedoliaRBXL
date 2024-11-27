local ReplicatedStorage = game:GetService("ReplicatedStorage")

local _ = require(ReplicatedStorage.TheGreatHandler)
local service = _.RegisterService("Items.Handling")

local unpack = task.spawn(_.UnpackService())

local HashSet = unpack("HashSet")

local _walkState = unpack("WalkStateManager")
local _itemInfo = unpack("Items.Data")

local ItemActions = {}
ItemActions.__index = ItemActions

ItemActions["EquipDC-17Manual"] = function(player): ()
    local hum = player.Character.Humanoid

    local manual = ReplicatedStorage.ItemInfo["DC-17Manual"]["DC-17Manual"]:Clone()
    manual.Parent = player.Character

    player.Inventory["DC-17Manual"].Parent = player.InHand

    hum:EquipTool(manual)

    task.delay(0.9, function() hum.WalkSpeed = 0 end)
    
    task.wait(3.2)

    manual.Notebook.TextPages.TEXT.DOC.Enabled = true

    service:TakePromiseExclusively(player, "DC-17ManualUnfreezeTask", function()
        manual:Destroy()
        _walkState.ChangeWalkSpeed(player, 16)

        if player.InHand:FindFirstChild("DC-17Manual") then
            player.InHand["DC-17Manual"].Parent = player.Inventory
            service:FirePromiseExclusively(player, "InventoryUIUpdate", "DC-17Manual")
        end
    end)
end

ItemActions["PickUpDC-17Manual"] = function(player): ()
    local tool = ReplicatedStorage.ItemInfo["DC-17Manual"]:FindFirstChildOfClass("Tool"):Clone()
    tool.Parent = player.Character

    for _, v in pairs(tool:GetDescendants()) do
        if v:IsA("BasePart") then
            v.CanCollide = false 
            v.CanQuery = false
        end
    end

    player.Character.Humanoid:EquipTool(tool)
    service:TakePromiseExclusively(player, "DC-17ManualEquipCallback", function()
        task.wait(0.6)

        player.Character.Humanoid:UnequipTools()
        service:GiveUpPromiseExclusively(player, "DC-17ManualEquipCallback")
    end)
end

ItemActions.DropItems = function(player: Player): ()
    local char = player.Character

    local item = player.InHand:FindFirstChildOfClass("Model")
    if not item then return end

    local itemInfo = _itemInfo[item.Name]

    local BonusWeight = 0
    if item:FindFirstChild("Data") then
        BonusWeight = (require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet)
        if require(item.Data).Feeded or require(item.Data).Jammed then BonusWeight += _itemInfo[item.Name].BonusWeightPerBullet end
    end

    player.WeightInt.Value -= _itemInfo[item.Name].Weight + BonusWeight
    player.Items.Value -= 1

    item:SetPrimaryPartCFrame(char.HumanoidRootPart.CFrame + char.HumanoidRootPart.CFrame.LookVector * 2)
    item.Parent = workspace
    
    char.Humanoid:UnequipTools()

    local events = HashSet.New()
    for _, v in pairs(item:GetDescendants()) do
        if v:IsA("BasePart") then
            events:Add(v.Touched:Connect(function()
                local sound = ReplicatedStorage.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                sound.Parent = v

                sound:Play()

                for _, vv in ipairs(events) do vv:Disconnect() events[vv] = nil end

                sound.Played:Wait()
                sound:Destroy()
            end))
        end
    end
end

ItemActions.ResetItems = function(player: Player): ()
    service:FirePromise("ResetItems", player)
end

ItemActions.DropItemsAndReset = function(player: Player): ()
    local char = player.Character

    service:FirePromise("ResetItems", player)

    local item = player.InHand:FindFirstChildOfClass("Model")
    if not item then return end

    local itemInfo = _itemInfo[item.Name]

    local BonusWeight = 0
    if item:FindFirstChild("Data") then
        BonusWeight = (require(item.Data).Mag * _itemInfo[item.Name].BonusWeightPerBullet)
        if require(item.Data).Feeded or require(item.Data).Jammed then BonusWeight += _itemInfo[item.Name].BonusWeightPerBullet end
    end

    player.WeightInt.Value -= _itemInfo[item.Name].Weight + BonusWeight
    player.Items.Value -= 1

    item:SetPrimaryPartCFrame(char.HumanoidRootPart.CFrame + char.HumanoidRootPart.CFrame.LookVector * 2)
    item.Parent = workspace
    
    char.Humanoid:UnequipTools()

    local events = HashSet.New()
    for _, v in pairs(item:GetDescendants()) do
        if v:IsA("BasePart") then
            events:Add(v.Touched:Connect(function()
                local sound = ReplicatedStorage.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                sound.Parent = v

                sound:Play()

                for _, vv in ipairs(events) do vv:Disconnect() events[vv] = nil end

                sound.Played:Wait()
                sound:Destroy()
            end))
        end
    end
end

service:Init(ItemActions)
return ItemActions