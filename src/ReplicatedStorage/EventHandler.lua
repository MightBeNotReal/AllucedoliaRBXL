local Module = {}
Module.__index = Module

local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

Module.SharedDependencies = {
    -- Visual Effects Dependencies
    AnimationsFactory = require(rs.VisualEffects.AnimatingModule),
    SparklesFactory = require(rs.VisualEffects.SparklesModule),
    CameraShake = require(rs.VisualEffects.CameraShake),
    
    -- UI Effects Dependecies
    TypewriterEffects = require(rs.UIEffects.TypewriterEffects),
    StaticEffects = require(rs.UIEffects.StaticModule),
    CSNS = require(rs.UIEffects.CSNSModule),

    -- Performance Dependencies
    LightDetector = require(rs.Performance.LightDetectorModule),
    HashSet = require(rs.Performance.WeLoveTableOptimisation),
}

export type Service = {
    serviceName: string,
    owner: string,
    plrOwner: Player,

    handlerFolder: Folder,
    APITable: table,

    givenPromises: table,
    takenPromises: table
}

export type EventPromise = {
    promiseName: string,

    givenBy: Service,
    takenBy: {},

    owner: string
}

export type SEventPromise = {
    promiseName: string,

    givenBy: Service,
    takenBy: {},

    owner: string
}

export type ValuePromise = {
    promiseName: string,

    updatedAt: Service,
    updatedBy: Service,

    updateCallback: any
}

export type SValuePromise = {
    promiseName: string,

    updatedAt: Service,
    updatedBy: Service,

    updateCallback: any
}

local HashSet = Module.SharedDependencies.HashSet

local services: {Service} = HashSet.New()

local promisesFolder = Instance.new("Folder", rs)
promisesFolder.Name = "Promises"

function Module.RegisterClientService(player: Player, serviceName: string, publicAPI: table): Service
    if rns:IsServer() then error("Use Module.RegisterService instead for server services.") end
    if not player then error("Client Service can't be registered without a player specified.") end
    if type(serviceName) ~= "string" then error("Service Name must be a string.") end
    if type(publicAPI) ~= "table" then error("Only tables are allowed to be passed as API.") end

    local folder = Instance.new("Folder", promisesFolder)
    folder.Name = serviceName

    local self = setmetatable({
        serviceName = serviceName,
        owner = player.Name,
        plrOwner = player,

        handlerFolder = folder,
        APITable = publicAPI,

        givenPromises = HashSet.New(),
        takenPromises = HashSet.New(),
    }, Module)

    services:Add(self)

    return self
end

function Module.RegisterService(serviceName: string, publicAPI: table): Service
    if rns:IsClient() then error("Use Module.RegisterClientService instead for client services.") end
    if type(serviceName) ~= "string" then error("Service Name must be a string.") end
    if type(publicAPI) ~= "table" then error("Only tables are allowed to be passed as API.") end

    local folder = Instance.new("Folder", promisesFolder)
    folder.Name = serviceName

    local self = setmetatable({
        serviceName = serviceName,
        owner = "Server",

        handlerFolder = folder,
        APITable = publicAPI,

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

function Module:GivePromise(promiseName: string, owner: "Server"): SEventPromise | EventPromise
    local promise = {
        promiseName = promiseName,
        callback = nil,

        givenBy = self,
        takenBy = HashSet.New(),

        owner = owner
    }

    self.givenPromises:Add(promise)
    return promise
end

function Module:TakeEventPromise(takeFrom: Service | string, promiseName: string)
    if type(takeFrom) == "string" then takeFrom = Module.GetService(takeFrom) end
    if not takeFrom then error("No Service Instance to take a Promise from.") end

    local promise: EventPromise = nil
    for _, v in ipairs(takeFrom.givenPromises) do if v.promiseName == promiseName then promise = v end end
    if not promise then error("No Promise to take.") end

    self.takenPromises:Add(promise)
end

function Module:TakeSEventPromise(): SEventPromise
    
end

function Module:TakeValuePromise(): ValuePromise
    
end

function Module:FirePromise(promiseName: string, ...)
    local promise: EventPromise = nil
    for _, v in ipairs(self.givenPromises) do if v.promiseName == promiseName then promise = v end end
    if not promise then error("No Promise to fire.") end

    for _, callback in pairs(promise.takenBy) do callback(...) end
end

function Module:Connect(promiseName: string, callback)
    local promise: EventPromise = nil
    for _, v in ipairs(self.takenPromises) do if v.promiseName == promiseName then promise = v end end
    if not promise then error("No Promise to execute.") end

    promise.takenBy[self] = callback
end

function Module:kill(promise: string)
    for _, v in ipairs(self.takenPromises) do
        if v.promiseName == promise then
            promise.takenBy[self] = nil
            self.takenPromises:Remove(v)
        end
    end
end

return Module