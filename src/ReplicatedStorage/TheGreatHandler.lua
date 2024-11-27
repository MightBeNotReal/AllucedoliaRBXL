local Module = {}
Module.__index = Module

local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

local HashSet = require(rs.Utilities.WeLoveTableOptimisation)

export type Service = {
    serviceName: string,
    owner: string,
    plrOwner: Player,

    APITable: table,
    Initialised: boolean,

    givenPromises: {EventPromise},
    takenPromises: {EventPromise}
}

export type EventPromise = {
    promiseName: string,
    callback: any,

    owner: string
}

local services: {Service} = HashSet.New()

function Module:Init(resources: {})
    self.APITable = resources
    self.Initialised = true
end

function Module.RegisterClientService(player: Player, serviceName: string): Service
    if rns:IsServer() then error("Use Module.RegisterService instead for server services.") end
    if not player then error("Client Service can't be registered without a player specified.") end
    if type(serviceName) ~= "string" then error("Service Name must be a string.") end

    local self = setmetatable({
        serviceName = serviceName,
        owner = player.Name,
        plrOwner = player,

        APITable = {},

        givenPromises = HashSet.New(),
        takenPromises = HashSet.New(),
    }, Module)

    services:Add(self)

    return self
end

function Module.RegisterService(serviceName: string, children: {string}): Service
    if rns:IsClient() then error("Use Module.RegisterClientService instead for client services.") end
    if type(serviceName) ~= "string" then error("Service Name must be a string.") end

    local self = setmetatable({
        serviceName = serviceName,
        owner = "Server",

        children = children,

        APITable = {},
        Initialised = false,

        givenPromises = HashSet.New(),
        takenPromises = HashSet.New()
    }, Module)

    services:Add(self)

    return self
end

function Module.GetService(serviceName: string, owner: "Server"): Service
    for _, v in ipairs(services) do
        if serviceName == v.serviceName and owner == v.owner then return v end
    end

    warn("No requested Service found. serviceName: ".. serviceName.. " // owner: ".. owner)
    return nil
end

function Module.UnpackService(service: Service | string, owner: "Server"): {}
    for _, v in ipairs(services) do
        local compares = {v.serviceName, v}
        if compares[service] and v.owner == owner then
            if owner == "Server" and not v.Initialised then
                repeat task.wait()
                until v.Initialised
            end 

            local API = HashSet.New()
            for _, vv in v.children do
                for _, vvv in Module.UnpackService(vv) do API:Add(vvv) end
            end     

            for _, vvv in v.APITable do API:Add(vvv) end

            return API
        end
    end

    if type(service) == "string" then warn("No Service found to unpack. serviceName: ".. service.. " // owner: ".. owner)
    else warn("No Service found to unpack. serviceName: ".. service.serviceName.. " // owner: ".. owner) end
    
    return nil
end

function Module:GivePromise(promiseName: string, owner: "Server")
    local promise = {
        promiseName = promiseName,
        callback = nil,

        owner = owner
    }

    self.givenPromises:Add(promise)
end

function Module:TakePromise(promiseName: string, callback)
    for _, v in ipairs(services) do
        if v.owner == "Server" then
            if not v.Initialised then repeat task.wait() until v.Initialised end

            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Add(vv)
                    vv.takenBy[self] = callback
                end
            end
        else
            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Add(vv)
                    vv.takenBy[self] = callback
                end
            end
        end
    end
end

function Module:TakePromiseExclusively(player: Player, promiseName: string, callback)
    for _, v in ipairs(services) do
        if v.plrOwner == player then
            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Add(vv)
                    vv.takenBy[self] = callback
                end
            end
        end
    end
end

function Module:GiveUpPromise(promiseName: string)
    for _, v in ipairs(services) do
        if v.owner == "Server" then
            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Remove(vv)
                    vv.takenBy[self] = nil
                end
            end
        else
            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Remove(vv)
                    vv.takenBy[self] = nil
                end
            end
        end
    end
end

function Module:GiveUpPromiseExclusively(player: Player, promiseName: string)
    for _, v in ipairs(services) do
        if v.plrOwner == player then
            for _, vv in ipairs(v.givenPromises) do
                if vv.promiseName == promiseName then
                    self.takenPromises:Remove(vv)
                    vv.takenBy[self] = nil
                end
            end
        end
    end
end

function Module:FirePromise(promiseName: string, ...)
    for _, v in ipairs(services) do
        for _, vv in ipairs(v.takenPromises) do
            if vv.promiseName == promiseName and vv.callback then vv.callback(...) end
        end 
    end
end

function Module:FirePromiseExclusively(client: Player, promiseName: string, ...)
    for _, v in ipairs(services) do
        if v.plrOwner ~= client then continue end
        for _, vv in ipairs(v.takenPromises) do
            if vv.promiseName == promiseName and vv.callback then vv.callback(...) end
        end
    end
end

function Module.FirePromiseAuto(executor, promiseName: string, ...)
    for _, v in ipairs(services) do
        if v.owner == executor or v.plrOwner == executor then
            for _, vv in ipairs(v.takenPromises) do
                if vv.promiseName == promiseName and vv.callback then vv.callback(...) end
            end
        end
    end
end

-- TODO: Make client auto promise connect when player instance is created because yeah

return Module