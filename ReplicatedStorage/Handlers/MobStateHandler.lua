local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

local Handler = {}

Handler.MobState = {
    Dead = 0,
    Crit = 1,
    Alive = 2
}

Handler.Stamina = function(player): number
    return require(player.PlayerData).Stamina
end
-- TODO: fix this
Handler.Weight = function(player): number
    return 0 --[[require(player.InventoryData).Weight]]
end

Handler.GetMobState = function(player): ()
    local char = player.Character
    if char == nil then return Handler.MobState.Dead end
    local hum: Humanoid = char:FindFirstChildOfClass("Humanoid")
    if hum == nil then return Handler.MobState.Dead end

    if hum.Health <= 0 then return Handler.MobState.Dead end

    if hum.WalkSpeed <= 0 and require(player.PlayerData).IsCritted then return Handler.MobState.Crit end

    return Handler.MobState.Alive
end

Handler.GetInjuriesMovementDebuff = function(player: Player): number
    local char = player.Character
    local hum = char:FindFirstChildOfClass("Humanoid")

    local value = 0
    if hum.Health <= 60 then value += 3 end

    -- TODO: these should work
    --if _injury.GetAllDamageForLimb(char['Right Leg']) > 16 then value += 2.5 end
    --if _injury.GetAllDamageForLimb(char['Left Leg']) > 16 then value += 2.5 end

    --if _injury.GetAllDamageForLimb(char['Right Leg']) > 39 then value += 4 end
    --if _injury.GetAllDamageForLimb(char['Left Leg']) > 39 then value += 4 end

    if rs.RemoteEvents.Injuries.CheckForAdrenalineRush:Invoke(player) then value /= 2 end
    if value > 8 then Handler.CritEmJohn(player) end

    return value
end

Handler.CritEmJohn = function(player: Player): ()
    if Handler.GetMobState(player) ~= Handler.MobState.Alive then return end

    --_item.DropItemsAndReset(player)
    local char = player.Character

    require(player.PlayerData).IsCritted = true
    require(player.PlayerData).WasCritted = true

    char.Humanoid.WalkSpeed = 0
    char.Humanoid.AutoRotate = false
    rs.RemoteEvents.Injuries.HelloSirCritPlease:FireClient(player)

    if char.Head:FindFirstChild("Information") then
		local info = char.Head.Information
        info.MainFrame.State.Text = "> STATE: CRIT <"

        info.MainFrame.HealthBar.HealthState.Text = "[DECOMISSIONED]"
        ts:Create(info.MainFrame.HealthBar.Progress, TweenInfo.new(1.4, Enum.EasingStyle.Quart), { BackgroundColor3 = Color3.fromRGB(140, 0, 0) }):Play()
	end

    char.Torso:ApplyImpulse(Vector3.new(math.random(-100, 100), 250, math.random(-100, 100)))
    for _, joint in pairs(char:GetDescendants()) do
        if joint:IsA('Motor6D') then
            local socket = Instance.new('BallSocketConstraint')
            local a1 = Instance.new('Attachment')
            local a2 = Instance.new('Attachment')

            a1.Parent = joint.Part0
            a2.Parent = joint.Part1

            socket.Parent = joint.Parent

            socket.Attachment0 = a1
            socket.Attachment1 = a2

            a1.CFrame = joint.C0
            a2.CFrame = joint.C1

            socket.LimitsEnabled = true
            socket.TwistLimitsEnabled = true

            joint.Enabled = false
        end
    end
    require(script.Parent.WalkStateManager).ChangeWalkSpeed(player, 0)
end

return Handler