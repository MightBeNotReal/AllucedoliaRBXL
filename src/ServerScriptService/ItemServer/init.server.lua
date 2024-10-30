local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local _handler = require(script.ItemHandler)
local _itemInfo = require(rs.ItemInfo.ItemInfo)

local _weaponData = require(script.Parent.WeaponsServer.WeaponData)
local _weaponHandler = require(script.Parent.WeaponsServer.WeaponsHandler)

local _animate = require(rs.AnimatingModule)

local _CSNS = require(rs.CSNSModule)

local events = rs.RemoteEvents
local bindEvents = sss.ServerBindables

local inAnimationTable = {
    "rbxassetid://18189557586"
}

events.ItemActions.EquipItemAction.OnServerEvent:Connect(function(player, itemName) _handler["Equip".. itemName](player) end)

local function FindItemInPlayer(player, itemName): boolean
    if player.InHand:FindFirstChild(itemName) then return true end
    if player.Inventory:FindFirstChild(itemName) then return true end

    return false
end

local callback = bindEvents.Inventory.ItemBeingPickedUp
callback.OnInvoke = function(player: Player, item)
    local itemName = item.Name
    if player.Character:FindFirstChildOfClass("BoolValue") then
        _CSNS.FetchMessage("Can't pick up something while my hands are busy.", "CantPickUpBusy".. itemName, player,
        { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
    return player, false
    end
    if player.Character:FindFirstChild("RadioInhand") then
        _CSNS.FetchMessage("Can't pick up something while I hold a radio.", "CantPickUpRadio".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        return player, false
    end
    if player.Character:FindFirstChild("FlashlightInhand") then 
        _CSNS.FetchMessage("Can't pick up something while I hold a flashlight.", "CantPickUpFlashlight".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        return player, false 
    end

    if player.Character.Humanoid.WalkSpeed <= 0 then return player, false end

    local inHandItem = player.InHand:FindFirstChildOfClass("Model")
    if inHandItem and inHandItem:FindFirstChild("Data") then
        local data = require(inHandItem.Data)
        if data.Aiming or data.Softblocked then return player, false end
    elseif inHandItem ~= nil and inHandItem:FindFirstChild("Data") == nil then
        _CSNS.FetchMessage("Can't pick up something while I have item in hand.", "CantPickUp".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        
        return player, false
    end

    for _, v in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
        if table.find(inAnimationTable, v.Animation.AnimationId) then return player, false end
    end

    if player.InHand:FindFirstChildOfClass("Model") then return player, false end

    if _itemInfo[itemName].OnlyOne and FindItemInPlayer(player, itemName) then 
        _CSNS.FetchMessage(_itemInfo[itemName].OnlyOneMessage, "OnlyOne".. itemName, player,
            { IsWarning = false, MessageColor = Color3.fromRGB(36, 67, 124) }):PushMessage(true)
        
        return player, false
    end

    local animating = rs.RemoteEvents.Animating

    local placeHolder = Instance.new("Model", player.InHand)
    placeHolder.Name = "PickUpPlaceholder"

    animating.new:FireClient(player, "PickUp", "rbxassetid://18391608545", player.Character.Humanoid.Animator, { 
        speed = 1.65, eventCallback = _animate.AnimationEvents.Keyframe, targetKeyframe = "Das Ende", pauseOnTrigger = true })
    animating.Play:FireClient(player, "PickUp", 0.2, false)

    if item:IsA("Model") then rs.RemoteEvents.Inventory.InteractionInterestUpdate:FireClient(player, item.PrimaryPart.Position)
    else rs.RemoteEvents.Inventory.InteractionInterestUpdate:FireClient(player, item.Position) end

    return player, true
end

sss.ServerBindables.Inventory.PrimaryPickUpEvent.Event:Connect(function(player, item)
    if _weaponData[item.Name] == nil or _weaponData.GetWeaponType(item.Name) ~= _weaponData.WeaponType.Primary then return end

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
        _weaponHandler.HandleEquiping(player, item.Name)
    end
end)

rs.RemoteEvents.ItemActions.UpdatePickupAnim.OnServerInvoke = function(player, itemName)
    local evCallback = Instance.new("RemoteEvent", rs)
    _handler["PickUp".. itemName](player, evCallback)

    return evCallback
end