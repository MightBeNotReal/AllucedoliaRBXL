local rs = game:GetService("ReplicatedStorage")

sharedDependencies = {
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

return sharedDependencies