local Things = {}

Things.MobState = {
    Dead = 0,
    Crit = 1,
    Shock = 2,
    Alive = 3
}

Things.Stamina = function(player): number return player:WaitForChild("Stamina").Value end
Things.Weight = function(player): number return player:WaitForChild("WeightInt").Value end

Things.GetMobState = function(player): ()
    local char = player.Character
    if char == nil then return Things.MobState.Dead end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum == nil then return Things.MobState.Dead end

    if hum.Health <= 0 then return Things.MobState.Dead end

    if hum.WalkSpeed <= 4 then return Things.MobState.Crit end
    if hum.WalkSpeed <= 0 and hum.Health > 0 then return Things.MobState.Shock end

    return Things.MobState.Alive
end

Things.GetInjuriesMovementDebuff = function(player): number
    return 0
end

return Things