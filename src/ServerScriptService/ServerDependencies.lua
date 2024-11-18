local sss = game:GetService("ServerScriptService")

sharedDependencies = {
    -- Character Related
    WalkStateManager = require(sss.MovementServer.WalkStateManager),
    MobStateHandler = require(sss.MovementServer.MobStateHandler),

    -- Item Related
    ItemHandler = require(sss.ItemServer.ItemHandler),
}

return sharedDependencies