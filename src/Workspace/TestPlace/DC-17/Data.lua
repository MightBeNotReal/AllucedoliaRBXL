local Data = {} do
    Data.Feeded = false

    Data.Mag = 17

    Data.PossibleFiringModes = {
        "Safe",
        "Semi"
    }

    Data.Softblocked = false
    Data.CurrentFiringMode = "Safe"
    
    Data.Aiming = false
    Data.Shooting = false

    Data.Jammed = false

    Data.AdditionalJamChance = 0
    Data.AdditionalMuzzleChance = 0
end

return Data