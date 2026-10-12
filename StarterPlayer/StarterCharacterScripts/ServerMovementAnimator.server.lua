local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local _audio = require(rs.AudioHandler)
local _animations = require(rs.Animations)

local _walkState = require(rs.Handlers.WalkStateHandler)

local hum = script.Parent.Humanoid

local material = "Metal"

local normalVolumeValues = {
    ["Brick"] = 0.7,
    ["Cobblestone"] = 0.7,
    ["Concrete"] = 0.7,
    ["Corroded Metal"] = 0.5,
    ["Diamond"] = 0.7,
    ["Fabric"] = 0.7,
    ["Foil"] = 0.7,
    ["Granite"] = 0.7,
    ["Grass"] = 0.5,
    ["Ice"] = 0.7,
    ["Marble"] = 0.7,
    ["Metal"] = 0.6,
    ["Pebble"] = 0.7,
    ["Sand"] = 0.5,
    ["Splash"] = 0.7,
    ["Tile"] = 0.7,
    ["Wood"] = 0.7,
    ["WoodPlanks"] = 0.7
}

local scuffsByMaterial = {
    ["Brick"] = "Metal",
    ["Cobblestone"] = "Metal",
    ["Concrete"] = "Metal",
    ["Corroded Metal"] = "Metal",
    ["Diamond"] = "Metal",
    ["Fabric"] = "Metal",
    ["Foil"] = "Metal",
    ["Granite"] = "Metal",
    ["Grass"] = "Metal",
    ["Ice"] = "Metal",
    ["Marble"] = "Metal",
    ["Metal"] = "Metal",
    ["Pebble"] = "Metal",
    ["Sand"] = "Metal",
    ["Splash"] = "Metal",
    ["Tile"] = "Metal",
    ["Wood"] = "Metal",
    ["WoodPlanks"] = "Metal"
}

local connects = {}

local footstepBuffer = nil
hum:GetPropertyChangedSignal("FloorMaterial"):Connect(function()
    material = hum.FloorMaterial.Name

    if not normalVolumeValues[hum.FloorMaterial.Name] then material = "Metal" end
    if footstepBuffer then footstepBuffer:goAway() end

    footstepBuffer = _audio.new(rs.Sounds.Movement.Footsteps, "Metal", 24, 10)
end)

local legAnims = {
    _animations.GetAnimation("WalkFrontwardsRight"), _animations.GetAnimation("WalkFrontwardsLeft"), _animations.GetAnimation("WalkBackwardsRight"),
	_animations.GetAnimation("WalkBackwardsLeft"), _animations.GetAnimation("WalkLeft"), _animations.GetAnimation("WalkRight"),
    _animations.GetAnimation("RunRight"), _animations.GetAnimation("RunLeft"), _animations.GetAnimation("WalkFrontwardsRightCrouched"),
    _animations.GetAnimation("WalkFrontwardsLeftCrouched"), _animations.GetAnimation("WalkBackwardsRightCrouched"),
    _animations.GetAnimation("WalkBackwardsLeftCrouched"), _animations.GetAnimation("WalkLeftCrouched"),
    _animations.GetAnimation("WalkRightCrouched"), _animations.GetAnimation("RunRightCrouched"), _animations.GetAnimation("RunLeftCrouched")}

local proneMoveAnims = {
    _animations.GetAnimation("CrawlFrontwardsRight"), _animations.GetAnimation("CrawlFrontwardsLeft"),
    _animations.GetAnimation("CrawlSidewaysRight"), _animations.GetAnimation("CrawlSidewaysLeft"),
    _animations.GetAnimation("CrawlBackwardsRight"), _animations.GetAnimation("CrawlBackwardsLeft")}

local soundByItem = {
    ["VelesPrecisionRifle"] = {"Weapons", "GunHandling"}
}

local lastAnimId = nil
hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
    local anims = hum.Animator:GetPlayingAnimationTracks()

    local player = pls:GetPlayerFromCharacter(script.Parent)
    if _walkState.IsProne(player) then
        for _, v in ipairs(anims) do
            if v.Animation.AnimationId == lastAnimId then break end
            if table.find(proneMoveAnims, v.Animation.AnimationId) then
                lastAnimId = v.Animation.AnimationId

                task.spawn(function()
                    local thoseToKill = {}
                    for i, vv in ipairs(connects) do thoseToKill[i] = vv end
                    task.wait(0.2)
                    for _, vv in ipairs(thoseToKill) do vv:Disconnect() end
                end)

                connects[1] = v:GetMarkerReachedSignal("leftDown"):Connect(function()
                    footstepBuffer:play(script.Parent["Left Leg"], 0.005)
                    if math.random(0, 100) <= 20 then
                        task.wait(math.random(50, 150) / 100)
                        _audio.playOnce(rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material].. "Scuff", script.Parent["Left Leg"], 0.02)
                    end
                    lastFoot = "Left"
                end)

                connects[2] = v:GetMarkerReachedSignal("leftShrug"):Connect(function()
                    _audio.playOnce(rs.Sounds.Movement, "Crawling", script.Parent["Left Leg"], 0.14)
                    if require(player.PlayerData).CurrentItem ~= "NONE" then
                        local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
                        _audio.playOnce(rs.Sounds[soundData[1]], soundData[2], script.Parent.Torso, 0.35)
                    end
                end)

                connects[3] = v:GetMarkerReachedSignal("rightDown"):Connect(function()
                    footstepBuffer:play(script.Parent["Right Leg"], 0.005)
                    if math.random(0, 100) <= 20 then
                        task.wait(math.random(50, 150) / 100)
                        _audio.playOnce(rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material].. "Scuff", script.Parent["Right Leg"], 0.02)
                    end
                    lastFoot = "Right"
                end)

                connects[4] = v:GetMarkerReachedSignal("rightShrug"):Connect(function()
                    _audio.playOnce(rs.Sounds.Movement, "Crawling", script.Parent["Right Leg"], 0.14)
                    if require(player.PlayerData).CurrentItem ~= "NONE" then
                        local soundData = soundByItem[require(player.PlayerData).CurrentItem.Name]
                        _audio.playOnce(rs.Sounds[soundData[1]], soundData[2], script.Parent.Torso, 0.35)
                    end
                end)

                break
            end
        end
    else
        for _, v in ipairs(anims) do
            if v.Animation.AnimationId == lastAnimId then break end
            if table.find(legAnims, v.Animation.AnimationId) then
                lastAnimId = v.Animation.AnimationId

                task.spawn(function()
                    local thoseToKill = {}
                    for i, vv in ipairs(connects) do thoseToKill[i] = vv end
                    task.wait(0.2)
                    for _, vv in ipairs(thoseToKill) do vv:Disconnect() end
                end)

                connects[1] = v:GetMarkerReachedSignal("leftStep"):Connect(function(loudness)
                    footstepBuffer:play(script.Parent["Left Leg"], normalVolumeValues[material] * loudness)
                    if math.random(0, 100) <= 4 then
                        task.wait(math.random(50, 150) / 100)
                        _audio.playOnce(rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material].. "Scuff", script.Parent["Left Leg"], 0.07)
                    end
                    lastFoot = "Left"
                end)

                connects[2] = v:GetMarkerReachedSignal("rightStep"):Connect(function(loudness)
                    footstepBuffer:play(script.Parent["Right Leg"], normalVolumeValues[material] * loudness)
                    if math.random(0, 100) <= 4 then
                        task.wait(math.random(50, 150) / 100)
                        _audio.playOnce(rs.Sounds.Movement.FootstepScuffs, scuffsByMaterial[material].. "Scuff", script.Parent["Right Leg"], 0.07)
                    end
                    lastFoot = "Right"
                end)

                break
            end
        end
    end
end)