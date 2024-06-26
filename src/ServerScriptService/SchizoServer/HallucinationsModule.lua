local HalluFunctions = {} do
    HalluFunctions[1] = function(self): ()
        
    end
    HalluFunctions[2] = function(self): ()
        
    end
    HalluFunctions[3] = function(self): ()
        
    end
    HalluFunctions[4] = function(self): ()
        
    end
end

local Hallucinations = {} do
    Hallucinations.__index = Hallucinations

    Hallucinations.HalluType = {
        FakeMinorEvent = 1,
        FakeCrewmate = 2,
        FakeMonster = 3,
        BadThoughts = 4
    }

    export type HallucinationsTask = {
        halluType: number,
        player: Player
    }

    -- TODO: Task creation and hallu handling
end

return Hallucinations