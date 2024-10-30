local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local _walkState = require(ServerScriptService.MovementServer.WalkStateManager)

local _itemInfo = require(ReplicatedStorage.ItemInfo.ItemInfo)

local ItemActions = {}
ItemActions.__index = ItemActions

ItemActions["EquipDC-17Manual"] = function(player): ()
    local hum = player.Character:FindFirstChildOfClass("Humanoid")

    local manual = ReplicatedStorage.ItemInfo["DC-17Manual"]["DC-17Manual"]:Clone()
    manual.Parent = player.Character

    player.Inventory:FindFirstChild("DC-17Manual").Parent = player.InHand

    hum:EquipTool(manual)

    task.delay(0.9, function() hum.WalkSpeed = 0 end)
    
    task.wait(3.2)

    manual.Notebook.TextPages.TEXT.DOC.Enabled = true

    local connection = nil
    connection = ReplicatedStorage.ItemInfo["DC-17Manual"].UnfreezeMePlease.OnServerEvent:Connect(function(pl)
        if pl ~= player then return end

        manual:Destroy()
        _walkState.ChangeWalkSpeed(player, 16)

        if player.InHand:FindFirstChild("DC-17Manual") then
            player.InHand["DC-17Manual"].Parent = player.Inventory
            ReplicatedStorage.RemoteEvents.Inventory.InventoryEvent:FireClient(player, "DC-17Manual")
        end

        connection:Disconnect()
    end)
end

ItemActions["PickUpDC-17Manual"] = function(player, callback): ()
    local tool = ReplicatedStorage.ItemInfo["DC-17Manual"]:FindFirstChildOfClass("Tool"):Clone()
    tool.Parent = player.Character

    for _, v in tool:GetDescendants() do
        if v:IsA("BasePart") then
            v.CanCollide = false 
            v.CanQuery = false
        end
    end

    player.Character:FindFirstChildOfClass("Humanoid"):EquipTool(tool)
    callback.OnServerEvent:Once(function()
        task.wait(0.6)

        player.Character:FindFirstChildOfClass("Humanoid"):UnequipTools()
        callback:Destroy()
    end)
end

ItemActions.DropItems = function(player: Player): ()
    local char = player.Character
    if char == nil then return end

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
    
    char:FindFirstChildOfClass("Humanoid"):UnequipTools()

    local events = {}
    for _, v in item:GetDescendants() do
        if v:IsA("BasePart") then
            table.insert(events, v.Touched:Connect(function()
                local sound = ReplicatedStorage.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                sound.Parent = v

                sound:Play()

                for _, vv in events do vv:Disconnect() end

                sound.Played:Wait()
                sound:Destroy()
            end))
        end
    end
    
end

ItemActions.ResetItems = function(player: Player): ()
    ReplicatedStorage.RemoteEvents.Inventory.PDAPullOutEvent:FireClient(player)
end

ItemActions.DropItemsAndReset = function(player: Player): ()
    local char = player.Character
    if char == nil then return end

    ReplicatedStorage.RemoteEvents.Inventory.PDAPullOutEvent:FireClient(player)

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
    
    char:FindFirstChildOfClass("Humanoid"):UnequipTools()

    local events = {}
    for _, v in item:GetDescendants() do
        if v:IsA("BasePart") then
            table.insert(events, v.Touched:Connect(function()
                local sound = ReplicatedStorage.Sounds.Inventory.ItemFallSFX[itemInfo.FallSound.. math.random(itemInfo.VarietySoundX, itemInfo.VarietySoundY)]:Clone()
                sound.Parent = v

                sound:Play()

                for _, vv in events do vv:Disconnect() end

                sound.Played:Wait()
                sound:Destroy()
            end))
        end
    end
end

return ItemActions