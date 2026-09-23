local config = {}

-- General
config.MaxPredictionBuffer = 400
config.PredictionRateUpdateTime = 0.1

-- Movement
config.PlayerForgivenessAmount = 0.0551
config.WalkSpeedDiffForgiveness = 1.2

config.FreeFallTimeLimit = 2

-- Character
config.AccessoriesMaxSize = Vector3.new(3, 4, 3)

-- Chat
config.MaxMessageLength = 90
config.MaxHardMessageLength = 180

config.YellHearabilityIncrease = 2
config.YellDistanceIncrease = 0.7

config.MaxHearableNearestChat = 35
config.NoDistortionNearestChat = 15
config.StillAudibleNearest = 50
config.DistortionPerNStuds = 5

config.AverageMessageSize = 24

-- Injuries
config.DefaultMaxConsciousness = 150
config.ConsciousnessCritThreshold = 50

-- Radio
config.MinimalWavelength = 30000
config.MaximumWavelength = 220000

-- Flashlight
config.DefaultInnerRange = 40
config.DefaultOuterRange = 40

config.DefaultInnerAngle = 80
config.DefaultOuterAngle = 90

config.RangeChangeMax = 15
config.AngleChangeMax = 30

return config