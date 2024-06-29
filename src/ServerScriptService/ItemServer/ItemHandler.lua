local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemActions = {}
ItemActions.__index = ItemActions

ItemActions["EquipDC-17Manual"] = function(player)
    local hum = player.Character:FindFirstChildOfClass("Humanoid")

    local manual = ReplicatedStorage.ItemInfo["DC-17Manual"]["DC-17Manual"]:Clone()
    manual.Parent = player.Character

    hum:EquipTool(manual)

    task.delay(0.9, function() hum.WalkSpeed = 0 end)
    
    task.wait(3.2)

    manual.Notebook.TextPages.TEXT.DOC.Enabled = true

    local connection = nil
    connection = ReplicatedStorage.ItemInfo["DC-17Manual"].UnfreezeMePlease.OnServerEvent:Connect(function(pl)
        if pl ~= player then return end

        manual:Destroy()
        hum.WalkSpeed = 16

        connection:Disconnect()
    end)
end

return ItemActions