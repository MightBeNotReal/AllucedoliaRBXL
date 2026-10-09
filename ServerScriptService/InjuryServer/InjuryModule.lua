local sss = game:GetService("ServerScriptService")
local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")
local ss = game:GetService("ServerStorage")

local _config = require(sss.ServerConfig)

local _walkState = require(sss.MovementServer.WalkStateManager)

local _binder = require(rs.ValueBinder)
local _checker = require(rs.ActionChecker)

local corpses = Instance.new("Folder", workspace)
corpses.Name = "Corpses"

local Manager = {}
Manager.__index = Manager

Manager.ActiveInjuries = {}

Manager.InjurableLimbs = {"Head", "Right Arm", "Right Leg", "Torso", "Left Arm", "Left Leg"}
Manager.IntegrityByLimbTypeM = {
    ["Head"] = 50,
    ["Arm"] = 75,
    ["Torso"] = 125,
    ["Leg"] = 90
}

Manager.IntegrityByLimbTypeF = {
    ["Head"] = 45,
    ["Arm"] = 65,
    ["Torso"] = 100,
    ["Leg"] = 85
}

Manager.SpecialZoneTypes = {
    BodyPart = 0,
    Bone = 1,
    Vitals = 2,
    ImmediateVitals = 3
}

Manager.InjuryTypes = {
    Blunt = 0,
    Slash = 1,
    Piercing = 2,
    Internal = 3
}

Manager.IntegrityMultipliers = {
    [0] = 1.5,
    [1] = 0.7,
    [2] = 0.5,
    [3] = 1
}

Manager.PainMultipliers = {
    [0] = 0.7,
    [1] = 1.2,
    [2] = 1,
    [3] = 2.4
}

Manager.BleedingSeverity = {
    [0] = 0.4,
    [1] = 1.2,
    [2] = 0.8,
    [3] = 1,
}

Manager.BleedingTypes = {
    Normal = 0,
    Internal = 1
}

Manager.BleedingPainMultipliers = {
    [0] = 0.5,
    [1] = 1.4
}

export type ConsciousnessData = {
    Player: Player,
    Character: Model,

    MaxConsciousness: number,
    CurrentConsciousness: number,

    ForceConsciousness: boolean,

    IsCritical: boolean,
    ConsciousnessCriticalThreshold: number,

    LimbDatas: {[string]: {LimbData}},
    ConsciousnessModifiers: {[string]: number}
}

export type SpecialZone = {
    ParentLimb: LimbData,
    Hitbox: BasePart,

    MaxIntegrity: number,
    Integrity: number,

    Type: number,
    IsExposed: boolean,

    Injuries: {Injury},
}

export type LimbData = {
    Parent: ConsciousnessData,
    LimbItself: BasePart,

    Type: string,

    MaxIntegrity: number,
    Integrity: number,

    SpecialZones: {SpecialZone},
    Injuries: {Injury},
}

export type Injury = {
    Limb: LimbData,
    Index: number,

    InjuryType: number,
    BleedingType: number,

    Severity: number,

    StartedBleeding: number,
    BleedingEnds: number,

    Bleeds: number,
    UpperBleedsLimit: number,

    AffectedSpecialZones: {SpecialZone},
    InjuryVFX: {BasePart},
}

rns.Heartbeat:Connect(function()
    local consciousnessWithChangedBleeds = {}
    for i, v in ipairs(Manager.ActiveInjuries) do
        local t = (v.BleedingEnds - os.clock()) / (v.BleedingEnds - v.StartedBleeding)
        local newBleeds = math.clamp(math.lerp(0, v.UpperBleedsLimit, t), 0, v.UpperBleedsLimit)

        v.Bleeds = newBleeds
        if v.Bleeds >= v.UpperBleedsLimit then table.remove(Manager.ActiveInjuries, i) end

        local parentConsciousness = v.Limb.Parent
        if parentConsciousness.Character and not table.find(consciousnessWithChangedBleeds, parentConsciousness) then
            table.insert(consciousnessWithChangedBleeds, parentConsciousness)
        else table.remove(Manager.ActiveInjuries, i) end
    end

    for _, v in ipairs(consciousnessWithChangedBleeds) do
        local sum = 0
        for _, vv in pairs(v.LimbDatas) do
            for _, vvv in ipairs(vv.Injuries) do
                sum += vvv.Bleeds * Manager.BleedingPainMultipliers[vvv.BleedingType]
            end
        end

        if sum > 0 then Manager.ChangeConsciousnessModifier(v.Character, "Bloodloss", -sum)
        else Manager.RemoveConsciousnessModifier(v.Character, "Bloodloss") end

        Manager.UpdateConsciousness(v)
    end
end)

Manager.newConsciousnessData = function(player: Player, consciousness: number, critThreshold: number): ConsciousnessData
    if player:IsA("Player") then repeat task.wait() until player.Character end
    local self: ConsciousnessData = setmetatable({
        Player = player,
        Character = player.Character or player,

        MaxConsciousness = consciousness,
        CurrentConsciousness = consciousness,

        ForceConsciousness = false,

        IsCritical = _binder.new("IsCritical", {player}),
        ConsciousnessCriticalThreshold = critThreshold,

        ConsciousnessModifiers = {},
        LimbDatas = {}
    }, Manager)

    require(player.PlayerData).InjuryData = self

    local characterSex = require(player.PlayerData).CharacterGender
    local integrityTable = characterSex:sub(1, 1) == "F" and Manager.IntegrityByLimbTypeF or Manager.IntegrityByLimbTypeM
    for _, v in ipairs(player.Character:GetChildren()) do
        if table.find(Manager.InjurableLimbs, v.Name) then
            local limbType = "Head"
            if string.sub(v.Name, -3) == "Arm" then limbType = "Arm"
            elseif string.sub(v.Name, -3) == "Leg" then limbType = "Leg"
            elseif v.Name == "Torso" then limbType = "Torso" end

            local limbData = Manager.newLimbData(v, limbType, integrityTable[limbType])
            self.LimbDatas[v.Name] = limbData
            limbData.Parent = self

            local specialZonesFolder = Instance.new("Folder", v)
            specialZonesFolder.Name = "SpecialZones"

            local rig = ss.Rigs[characterSex.. "Rig"]
            if not rig[v.Name]:FindFirstChild("SpecialZones") then continue end

            for _, vv in ipairs(rig[v.Name].SpecialZones:GetChildren()) do
                local newSpecial = vv:Clone()

                local weld = Instance.new("Weld", newSpecial)
                weld.Part0 = v
                weld.Part1 = newSpecial

                local offset = rig[v.Name].CFrame:ToObjectSpace(vv.CFrame)
                newSpecial.CFrame = v.CFrame * offset

                weld.C0 = v.CFrame:ToObjectSpace(newSpecial.CFrame)
                newSpecial.Parent = specialZonesFolder

                Manager.newSpecialZone(limbData, newSpecial, Manager.SpecialZoneTypes[vv.Type.Value], vv.Integrity.Value, vv.Exposed.Value)
                print("Done constructing special zone ".. vv.Name.. " for bodyPart ".. v.Name.. " of character ".. player.Character.name)
            end

            print("Done constructing limb data for limb ".. v.Name.. " for character ".. player.Character.Name)
        end
    end

    self.IsCritical:ChangeValue(false)
    print("Injury data constructed for character ".. player.Character.Name)

    return self
end

Manager.newLimbData = function(limb: BasePart, type: string, integrity: number): LimbData
    local self: LimbData = setmetatable({
        LimbItself = limb,
        Type = type,

        MaxIntegrity = integrity,
        Integrity = integrity,

        SpecialZones = {},
        Injuries = {}
    }, Manager)

    return self
end

Manager.newSpecialZone = function(limb: LimbData, hitbox: BasePart, type: number, integrity: number, exposed: boolean): SpecialZone
    local self: LimbData = setmetatable({
        ParentLimb = limb,
        Hitbox = hitbox,

        MaxIntegrity = integrity,
        Integrity = integrity,

        Type = type,
        IsExposed = exposed,

        Injuries = {}
    }, Manager)

    limb.SpecialZones[#limb.SpecialZones+1] = self
    return self
end

Manager.afflictInjury = function(limb: LimbData, injuryType: number, bleedingType: number, severity: number): Injury
    local self: Injury = setmetatable({
        Limb = limb,

        InjuryType = injuryType,
        BleedingType = bleedingType,

        Severity = severity,

        Bleeds = 0,
        UpperBleedsLimit = severity * Manager.BleedingSeverity[injuryType],

        StartedBleeding = os.clock(),
        BleedingEnds = os.clock() + 34 / severity,

        AffectedSpecialZones = {},
        InjuryVFX = {}
    }, Manager)

    local index = #limb.Injuries+1
    self.Index = index

    limb.Injuries[index] = self
    Manager.UpdateLimbState(limb)
    Manager.UpdatePain(limb)

    Manager.ActiveInjuries[#Manager.ActiveInjuries+1] = self
    return self
end

Manager.removeInjury = function(injury: Injury): ()
    for i, v in ipairs(injury.Limb.Injuries) do
        if v == injury then table.remove(injury.Limb.Injuries, i) break end
    end

    for i, v in ipairs(Manager.ActiveInjuries) do
        if v == injury then table.remove(Manager.ActiveInjuries, i) break end
    end

    Manager.UpdateLimbState(injury.Limb)
    Manager.UpdatePain(injury.Limb)
end

Manager.GetLimbData = function(limb: BasePart): ()
    local data = Manager.GetConsciousnessData(limb.Parent)
    return data.LimbDatas[limb.Name]
end

Manager.GetSpecialZoneData = function(limb: BasePart, specialZoneName: BasePart): ()
    local limbData = Manager.GetLimbData(limb)
    for _, v in ipairs(limbData.SpecialZones) do
        if v.Hitbox.Name == specialZoneName then return v end
    end
end

Manager.AffectSpecialZone = function(injury: Injury, target: SpecialZone): ()
    injury.AffectedSpecialZones[#injury.AffectedSpecialZones+1] = target
    target.Injuries[#target.Injuries+1] = injury

    local sum = 0
    for _, v in ipairs(target.Injuries) do sum += v.Severity end

    local oldIntegrity = target.Integrity
    target.Integrity = math.clamp(target.MaxIntegrity - sum, 0, target.MaxIntegrity)

    if oldIntegrity ~= target.Integrity then _binder.tellSomethingBindable("SpecialZoneIntegrityChanged", target.Integrity) end
end

Manager.UpdateLimbState = function(limb: LimbData): ()
    local sum = 0
    for _, v in ipairs(limb.Injuries) do
        sum += v.Severity * Manager.IntegrityMultipliers[v.InjuryType]
    end

    for _, v in ipairs(limb.SpecialZones) do
        if v.Type ~= Manager.SpecialZoneTypes["BodyPart"] then continue end
        sum += v.MaxIntegrity - v.Integrity
    end

    local oldIntegrity = limb.Integrity
    limb.Integrity = math.clamp(limb.MaxIntegrity - sum, 0, limb.MaxIntegrity)

    if oldIntegrity ~= limb.Integrity then _binder.tellSomethingBindable("LimbIntegrityChanged", limb.Integrity, limb.LimbItself) end
end

Manager.Convulse = function(character)
    for _, v in ipairs(character:GetChildren()) do
        if not v:IsA("BasePart") or v.Name == "HumanoidRootPart" then continue end
        if v.Name == "Torso" then
            task.spawn(function()
                for _ = 1, math.random(7, 14) do
                    v:ApplyImpulse(Vector3.new(0, math.random(10, 60), 0))
                    task.wait(math.random(100, 900) / 1000)
                end
            end)
        else
            task.spawn(function()
                for _ = 1, math.random(7, 11) do
                    v:ApplyImpulse((character.Torso.Position - v.Position).Unit * math.random(2, 4) + Vector3.new(0, math.random(5, 10), 0))
                    task.wait(math.random(100, 400) / 1000)
                end
            end)
        end
    end
end

local weapons = {"VelesPrecisionRifle"}
Manager.KillConsciousness = function(consData)
    local owner = consData.Player

    local playerData = require(owner.PlayerData)
    local item = playerData.CurrentItem
    if item then
        if table.find(weapons, item.Name) then
            item.Parent = workspace.DroppedItems
            owner.Character["Right Arm"].WeaponWeld:Destroy()

            if owner:IsA("Player") then _binder.tellSomething("WeaponDiscarded", owner) end

            for _, v in ipairs(item:GetChildren()) do
                if not v:IsA("MeshPart") then continue end
                v.CanCollide = true
                v.CanTouch = true
                v.Massless = false
            end
        end

        task.delay(60, function()
            item:Destroy()
        end)
    end

    local char = owner:IsA("Player") and owner.Character or owner
    owner.PlayerData.Parent = char

    local newPlayerData = sss.DeathServer.PlayerData:Clone()
    newPlayerData.Parent = owner

    require(newPlayerData).PlayerIndex = playerData.PlayerIndex
    require(newPlayerData).Sighting = playerData.Sighting

    _walkState.Ragdoll(owner, char, 0, Vector3.new(math.random(-100, 100), math.random(40, 70), math.random(-100, 100)))
    Manager.Convulse(char)

    char.MovementClient:Destroy()

    task.delay(60, function()
        require(char.PlayerData).InjuryData.Character = nil
        char:Destroy()
    end)

    _binder.tellSomethingBindable("Death", owner)

    if owner:IsA("Player") then
        _binder.tellSomething("Death", owner)
        for _, v in ipairs(_checker.CurrentBlocks[owner]) do
            _checker.RemoveBlock(owner, v.identifier)
        end
    end

    task.delay(3, function()
        for _, v in ipairs(char:GetChildren()) do
            if not v:IsA("LocalScript") or not v:IsA("Script") then continue end
            v:Destroy()
        end

        if owner:IsA("Player") then owner.Character = nil end
        char.Parent = corpses
        if owner:IsA("Player") then owner:LoadCharacterAsync() end
    end)
end

Manager.UpdatePain = function(limb: LimbData): ()
    local sum = 0
    for _, v in ipairs(limb.Injuries) do
        sum += v.Severity * Manager.PainMultipliers[v.InjuryType]
        sum += v.Bleeds * Manager.BleedingPainMultipliers[v.BleedingType]
    end

    local oldPain = limb.Parent.ConsciousnessModifiers[limb.LimbItself.Name.. "Pain"] or 0

    if sum > 0 then limb.Parent.ConsciousnessModifiers[limb.LimbItself.Name.. "Pain"] = sum
    else limb.Parent.ConsciousnessModifiers[limb.LimbItself.Name.. "Pain"] = nil end

    local curPain = (limb.Parent.ConsciousnessModifiers[limb.LimbItself.Name.. "Pain"] or 0)
    if oldPain ~= curPain then
        _binder.tellSomethingBindable("PainChangedOnLimb", limb.Parent.Player, limb.LimbItself, curPain - oldPain) end

    -- keeping this for now
    Manager.UpdateConsciousness(limb.Parent)
    if curPain >= 100 then
        Manager.KillConsciousness(limb.Parent)
    end

    --if curPain >= limb.Parent.MaxConsciousness and not limb.Parent.ForceConsciousness then
    --    Manager.KillConsciousness()
    --end
end

Manager.GetConsciousnessData = function(char: Model): ConsciousnessData
    local potentialPlayerData = char:FindFirstChild("PlayerData")
    if not potentialPlayerData then
        potentialPlayerData = pls:GetPlayerFromCharacter(char):FindFirstChild("PlayerData")
    end

    if not potentialPlayerData then warn("Failed to retrieve player data for ".. char.Name) return end
    local playerData = require(potentialPlayerData)

    return playerData.InjuryData
end

Manager.UpdateConsciousness = function(data: ConsciousnessData): ()
    local consciousnessModSum = 0
    for _, v in pairs(data.ConsciousnessModifiers) do consciousnessModSum += v end

    local oldConsciousness = data.CurrentConsciousness
    data.CurrentConsciousness = math.clamp(data.MaxConsciousness - consciousnessModSum, 0, data.MaxConsciousness)

    if oldConsciousness ~= data.CurrentConsciousness then
        _binder.tellSomethingBindable("ConsciousnessValueChanged", data.CurrentConsciousness) end

    local critical = false
    if not data.ForceConsciousness then
        if data.CurrentConsciousness <= data.ConsciousnessCriticalThreshold then critical = true end
    end

    if data.IsCritical ~= critical then
        data.IsCritical:ChangeValue(critical)
        _binder.tellSomethingBindable("CriticalStateChanged", critical)
    end
end

Manager.ChangeConsciousnessModifier = function(character: Model, identifier: string, value: number): ()
    local data = Manager.GetConsciousnessData(character)
    data.ConsciousnessModifiers[identifier] = value
    Manager.UpdateConsciousness(data)
end

Manager.RemoveConsciousnessModifier = function(character: Model, identifier: string): ()
    local data = Manager.GetConsciousnessData(character)
    data.ConsciousnessModifiers[identifier] = nil
    Manager.UpdateConsciousness(data)
end

return Manager