local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local _walkState = require(ServerScriptService.MovementServer.WalkStateManager)

local ItemActions = {}
ItemActions.__index = ItemActions

ItemActions["EquipDC-17Manual"] = function(player)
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

        player.InHand:FindFirstChild("DC-17Manual").Parent = player.Inventory

        connection:Disconnect()
    end)
end

return ItemActions