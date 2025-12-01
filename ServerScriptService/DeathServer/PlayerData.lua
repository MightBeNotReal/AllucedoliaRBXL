export type KillInstance = {
    Target: Player,
    Hits: number,
    TargetRogue: boolean,
    DirectKill: boolean,
    MainCause: string
}

local Info = {}
Info.__index = Info

Info.PlayerIndex = 0

Info.CurrentPrefferedGrip = "Gun"

-- hell yeah!12!!!1
Info.Stamina = 2500
Info.MaxStamina = 2500

Info.WalkStateData = nil

Info.RadioWavelength = "120.000"

-- i hate libersl
Info.Pronouns = "She"
Info.AnotherPronouns = "Her"
Info.CharacterGender = "Female"

Info["Kills"] = {}
Info["HitBy"] = {}

Info.Rogue = false
Info.Role = "NONE"

Info.IsCritted = false
Info.WasCritted = false

Info.Paranoia = false

Info.CauseOfDeath = "Unknown"

Info.AddKill = function(target, hits, targetRogue, directKill, mainCause): ()
    local self = setmetatable({
        Target = target,

        Hits = hits,

        TargetRogue = targetRogue,
        DirectKill = directKill,

        MainCause = mainCause

    }, Info)

    table.insert(Info.Kills, self)
end

Info.CheckForKill = function(target): boolean
    for _, v in pairs(Info.Kills) do
        print(v.Target.Name.. " : ".. target)
        if v.Target.Name == target then return true else continue end
        return false
    end
end

Info.printData = function(): ()
    for i, v in Info.Kills do
        print("KILL #".. i.. ": ".. v.Target.Name)
        print("HITS LANDED - ".. v.Hits)
        print("ROGUE - ".. tostring(v.TargetRogue))
        print("DIRECT KILL - ".. tostring(v.DirectKill))
        print("CAUSE OF DEATH (MAIN) - ".. v.MainCause)
    end

    for i, v in Info.HitBy do print("HIT BY.. ".. i.Name.. " ".. v.. " TIME(s).") end
end

return Info