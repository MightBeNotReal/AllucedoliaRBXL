local WeaponData = {} do
    WeaponData.__index = WeaponData

    WeaponData.WeaponType = {
        Secondary = "Secondary",
        Primary = "Primary"
    }
    
    WeaponData.PenetrationPenaltyBodyParts = {
        Head = 1,
        Arm = -.15,
        Leg = -.15,
        Torso = -.25
    }

    WeaponData.GibChanceBodyParts = {
        Head = 1,
        Arm = -.22,
        Leg = -.22,
        Torso = -1
    }

    WeaponData.GunBashDamage = {
        Primary = 12,
        Secondary = 7
    }

    WeaponData.GunBashRange = {
        Primary = 8,
        Secondary = 5
    }

    WeaponData["DC-17"] = {
        WeaponType = WeaponData.WeaponType.Secondary,
        MagCap = 12,
        Damage = 27,
        Range = 600,

        EarlyJamChance = 0.2,
        MidJamChamce = 0.2,
        LateJamChance = 0.6,

        GunMovingSpreadPenalty = {1, 4},
        MechanismTime = 0.4,

        EjectType = "Left",
        RecoilStrength = 9,

        JamChance = 0.08,
        AddJamChancePerShot = 0.004,

        PenetrationChance = 0.3,
        GibChance = 0,
        HoleVisuals = "Small",

        Animations = {
            Equip = "rbxassetid://16725542792",
            Unequip = "rbxassetid://16723389411",
            UnJam = "rbxassetid://18982091442",
            ChamberCycle = "rbxassetid://18972202192",
            Reload = "rbxassetid://18484878432",
            Inspect = "rbxassetid://16762920486",
            SafetyStart = "rbxassetid://18104633675",
            SafetyEnd = "rbxassetid://17898031675",
            StartAim = "rbxassetid://16643661830",
            StopAim = "rbxassetid://16643667052",
            Fire = "rbxassetid://74626129174843",
            Gunbash = {"rbxassetid://125151025147878", "rbxassetid://107022745658541"},
            Nervous = {"rbxassetid://94378769532542", "rbxassetid://72101875020803"}
        }
    }

    WeaponData["'Iron-Fang'"] = {
        WeaponType = WeaponData.WeaponType.Secondary,
        MagCap = 6,
        Damage = 32,
        Range = 600,

        JamChance = 0,  
        AddJamChancePerShot = 0,

        PenetrationChance = 0.67,
        HoleVisuals = "Medium",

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
            Fire = "rbxassetid://18261211604",
            Nervous = {"rbxassetid://94378769532542", "rbxassetid://72101875020803"}
        }
    }

    WeaponData["MKAR-35"] = {
        WeaponType = WeaponData.WeaponType.Primary,
        MagCap = 20,
        Damage = 43,
        Range = 600,

        EarlyJamChance = 0.04,
        MidJamChamce = 0.32,
        LateJamChance = 0.64,

        GunMovingSpreadPenalty = {1, 1},
        MechanismTime = 0.17,

        EjectType = "Right",
        RecoilStrength = 7,

        JamChance = 0.03,
        AddJamChancePerShot = 0.006,

        PenetrationChance = 0.82,
        HoleVisuals = "Medium",
        GibChance = 0.47,

        Animations = {
            Equip = "rbxassetid://85427684984715",
            Unequip = "rbxassetid://", --! when rigs are implemented make guns unequipable without throwing them out
            UnJam = "rbxassetid://73544203517780",
            ChamberCycle = "rbxassetid://110913938621771",
            Reload = "rbxassetid://18484878432",
            Inspect = "rbxassetid://139137773430552",
            SafetyStart = "rbxassetid://100987001599433",
            SafetyEnd = "rbxassetid://84181141250516",
            StartAim = "rbxassetid://92010535223098",
            StopAim = "rbxassetid://91876386723098",
            Fire = "rbxassetid://131240619909074",
            Discard = "rbxassetid://82471591859300",
            BetterGunbash = {"rbxassetid://122728292859996", "rbxassetid://80395800363847"},
            Gunbash = {"rbxassetid://125151025147878", "rbxassetid://107022745658541"},
            Nervous = {"rbxassetid://94378769532542", "rbxassetid://72101875020803"}
        }
    }

    function WeaponData.GetWeaponType(weapon): string
        if WeaponData[weapon] == nil then return nil end

        return WeaponData[weapon].WeaponType
    end
end

return WeaponData