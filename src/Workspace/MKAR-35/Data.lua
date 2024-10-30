local Data = {} do
    Data.Feeded = false

    Data.Mag = 2000

    Data.PossibleFiringModes = {
        "Safe",
        "Semi",
        "Auto"
    }

    Data.Softblocked = false
    Data.CurrentFiringMode = "Safe"
    
    Data.Aiming = false
    Data.Shooting = false

    Data.Jammed = false
    Data.JamState = "NONE"

    Data.LastAction = nil

    Data.AdditionalJamChance = 0
    Data.AdditionalMuzzleChance = 0
end

return Data