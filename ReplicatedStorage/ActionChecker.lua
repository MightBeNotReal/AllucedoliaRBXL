local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")

export type BlockInstance = {
    identifier: string,
    priority: number,

    replicator: RBXScriptConnection,

    blockGroup: string,

    blocksSame: boolean,
}

local module = {}

module.CurrentBlocks = {}

if rns:IsServer() then
    pls.PlayerAdded:Connect(function(player)
        module.CurrentBlocks[player] = {}
    end)

    pls.PlayerRemoving:Connect(function(player)
        module.CurrentBlocks[player] = nil
    end)
end

module.AddBlock = function(player: Player, identifier: string, priority: number, blockGroup: string, blocksSame: boolean): ()
    if module.HasBlock(player, identifier) then return end

    local block = setmetatable({
        identifier = identifier,
        priority = priority,

        blockGroup = blockGroup
    }, module)

    if blocksSame == nil then block.blocksSame = true else block.blocksSame = blocksSame end

    if rns:IsServer() then
        table.insert(module.CurrentBlocks[player], block)
    else
        table.insert(module.CurrentBlocks, block)
    end
end

module.RemoveBlock = function(player: Player, identifier: string): ()
    if rns:IsServer() then
        for i, v in pairs(module.CurrentBlocks[player]) do
            if v.identifier == identifier then table.remove(module.CurrentBlocks[player], i) end
        end
    else
        for i, v in pairs(module.CurrentBlocks) do
            if v.identifier == identifier then table.remove(module.CurrentBlocks, i) end
        end
    end
end

module.IsBlocked = function(player: Player, priority: number, allowSame: boolean): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if not allowSame or v.blocksSame then
            if v.priority >= priority then return true end
        else
            if v.priority > priority then return true end
        end
    end

    return false
end

module.IsBlockedExcept = function(player: Player, priority: number, exception: string, allowSame: boolean): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if v.identifier == exception then continue end
        if not allowSame or v.blocksSame then
            if v.priority >= priority then return true end
        else
            if v.priority > priority then return true end
        end
    end

    return false
end

module.IsBlockedExceptBatch = function(player: Player, priority: number, exception: {string}, allowSame: boolean): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if table.find(exception, v.identifier) then continue end
        if not allowSame or v.blocksSame then
            if v.priority >= priority then return true end
        else
            if v.priority > priority then return true end
        end
    end

    return false
end

module.HasBlock = function(player: Player, identifier: string): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if v.identifier == identifier then return true end
    end

    return false
end

module.HasBlockOfGroup = function(player: Player, group: string): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if v.blockGroup == group then return true end
    end

    return false
end

module.HasBlockOfGroupAndName = function(player: Player, identifier: string, group: string): boolean
    local dict = module.CurrentBlocks[player]
    if rns:IsClient() then dict = module.CurrentBlocks end

    for _, v in pairs(dict) do
        if v.blockGroup == group and v.identifier == identifier then return true end
    end

    return false
end

return module