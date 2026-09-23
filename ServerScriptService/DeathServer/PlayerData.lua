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
Info.Sighting = "Stormfront"

Info.CurrentRoom = nil

Info.CurrentItem = "NONE"

Info.Stamina = 2500
Info.MaxStamina = 2500

Info.WalkStateData = nil
Info.InjuryData = nil

Info.Pronouns = "She"
Info.AnotherPronouns = "Her"
Info.CharacterGender = "Female"

Info.Rogue = false
Info.Role = "NONE"

Info.IsCritted = false
Info.WasCritted = false

Info.Paranoia = false

Info.CauseOfDeath = "Unknown"

return Info