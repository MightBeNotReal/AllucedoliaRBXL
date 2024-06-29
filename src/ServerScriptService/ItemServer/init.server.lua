local sss = game:GetService("ServerScriptService")
local rs = game:GetService("ReplicatedStorage")

local _handler = require(script.ItemHandler)

local events = rs.RemoteEvents
local inventoryEvents = events.Inventory

local bindEvents = sss.ServerBindables

events.ItemActions.EquipItemAction.OnServerEvent:Connect(function(player, itemName) _handler["Equip".. itemName](player) end)