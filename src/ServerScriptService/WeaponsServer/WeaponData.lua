local WeaponData = {} do
    WeaponData.__index = WeaponData

    WeaponData.WeaponType = {
        Secondary = "Secondary",
        Primary = "Primary"
    }
    
    WeaponData.PenetrationPenaltyBodyParts = {
        Head = .25,
        Arm = -.15,
        Leg = -.15,
        Torso = -.25
    }

    WeaponData.GibTresholds = {
        Head = 150,
        Arm = 225,
        Leg = 225,
        Torso = -1
    }

    WeaponData["DC-17"] = {
        WeaponType = WeaponData.WeaponType.Secondary,
        MagCap = 17,
        Damage = 27,
        Range = 600,

        JamChance = 0.08,  
        AddJamChancePerShot = 0.004,

        PenetrationChance = 0.3,

        Animations = {
            Equip = "rbxassetid://16725542792",
            Unequip = "rbxassetid://16723389411",
            Slide = "rbxassetid://16643616095",
            Reload = "rbxassetid://18484878432",
            Inspect = "rbxassetid://16762920486",
            SafetyStart = "rbxassetid://18104633675",
            SafetyEnd = "rbxassetid://17898031675",
            StartAim = "rbxassetid://16643661830",
            StopAim = "rbxassetid://16643667052",
            Fire = "rbxassetid://18261211604"
        }
    }

    WeaponData["MKAR-35"] = {
        WeaponType = WeaponData.WeaponType.Primary,
        MagCap = 35,
        Damage = 46,
        Range = 600,

        JamChance = 0.03,
        AddJamChancePerShot = 0.006,

        PenetrationChance = 0.75,

        Animations = {
            Equip = "rbxassetid://16725542792",
            Unequip = "rbxassetid://16723389411",
            Slide = "rbxassetid://16643616095",
            Reload = "rbxassetid://18484878432",
            Inspect = "rbxassetid://16762920486",
            SafetyStart = "rbxassetid://18104633675",
            SafetyEnd = "rbxassetid://17898031675",
            StartAim = "rbxassetid://16643661830",
            StopAim = "rbxassetid://16643667052",
            Fire = "rbxassetid://18261211604"
        }
    }

    function WeaponData.GetWeaponType(weapon): string
        if WeaponData[weapon] == nil then error("[!> WEAPON DATA ERROR <!]: UNKNOWN ITEM NAME PASSED. DEBUG TRACE: weapon: ".. weapon) end

        return WeaponData[weapon].WeaponType
    end
end

return WeaponData