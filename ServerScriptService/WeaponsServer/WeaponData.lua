local WeaponData = {}

WeaponData["VelesPrecisionRifle"] = {
    DamagePerAmmoType = {
        ["AP"] = {
            ["Piercing"] = 35
        },
    },

    GunbashDamage = {
        ["Blunt"] = 10.5
    },

    GorStrength = "Medium",

    AvailableFiremodes = {"Safe", "Semi-Auto"},

    RoundsPerMinute = 375,
    MagCap = 20,

    DragConstant = 0.00035,
    VerticalDragConstant = 0.001,
    StudsPerSecond = 4200,

    JamChance = 2,
    AdditionalJamChance = 0.4,

    JamVariations = {
        ["Start"] = 12,
        ["Mid"] = 66,
        ["End"] = 12,
    },

    MuzzleFlashChance = 0
}

return WeaponData