local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)

local module = {}

module.CurrentRoom = "NONE"
module.ConnectedRooms = {}

module.CachedLights = {}
module.CachedLightSurfaces = {}
module.CachedReflections = {}

_binder.Subscribe("UpdateRoom", function(room, connectedRooms)
    module.CachedLights = room.Lights
    for _, v in ipairs(connectedRooms) do
        for _, vv in ipairs(v.Lights) do table.insert(module.CachedLights, vv) end
    end

    module.CachedLightSurfaces = room.LightSurfaces
    for _, v in ipairs(connectedRooms) do
        for _, vv in ipairs(v.LightSurfaces) do table.insert(module.CachedLightSurfaces, vv) end
    end

    module.CachedReflections = room.Reflections
    for _, v in ipairs(connectedRooms) do
        for _, vv in ipairs(v.Reflections) do table.insert(module.CachedReflections, vv) end
    end

    module.ConnectedRooms = connectedRooms
    module.CurrentRoom = room
end)

_binder.Subscribe("RoomLightSurfacesChanged", function(roomIndex, newLights)
    if module.CurrentRoom ~= "NONE" then
        if module.CurrentRoom.Index == roomIndex then
            for _, v in ipairs(newLights) do
                if not table.find(module.CurrentRoom.LightSurfaces, v) then table.insert(module.CurrentRoom.LightSurfaces, v) end
            end
        else
            for _, v in ipairs(module.ConnectedRooms) do
                if v.Index == roomIndex then
                    for _, vv in ipairs(newLights) do
                        if not table.find(v, vv) then table.insert(v, vv) end
                    end
                end
            end
        end
    end
end)

module.GetCurrentLights = function()
    return module.CachedLights
end

module.GetCurrentLightSurfaces = function()
    return module.CachedLightSurfaces
end

module.GetCurrentReflections = function()
    return module.CachedReflections
end

return module