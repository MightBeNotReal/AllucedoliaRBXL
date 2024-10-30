local rs = game:GetService("ReplicatedStorage")

local WeaponEvents = rs.RemoteEvents.Weapons
local InventoryEvents = rs.RemoteEvents.ItemActions

local Info = {}

Info["DC-17"] = {
    Name = "DC-17",
    Description = "Imperial-Issued service pistol DC-17. Handle with care.",

    Weight = 0.74,
    BonusWeightPerBullet = 0.014,

    FallSound = "Gun",
    VarietySoundX = 1,
    VarietySoundY = 3,

    OnlyOne = true,
    OnlyOneMessage = "I don't have space to carry another Secondary.",

    Action1 = { Name = "Equip", Action = WeaponEvents.EquipSecondary, ConsumeItem = true, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = InventoryEvents.DropAction, ConsumeItem = true, DisablesPDA = false },
    Action3 = { Name = "Set as Secondary", Action = WeaponEvents.ClientBindables.SecondaryWeaponSet, ConsumeItem = false, DisablesPDA = false },

    Action4 = nil
}

Info["MKAR-35"] = {
    Name = "MKAR-35",
    Description = "The unmatched assault rifle provided for duties on Nova Prime by Nova Zetan armed forces.",

    Weight = 2.74,
    BonusWeightPerBullet = 0.000, -- 0.027

    FallSound = "Gun",
    VarietySoundX = 1,
    VarietySoundY = 3,

    OnlyOne = true,
    OnlyOneMessage = "I don't have space to carry another Primary.",

    Action1 = { Name = "Equip", Action = WeaponEvents.EquipPrimary, ConsumeItem = true, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = InventoryEvents.DropAction, ConsumeItem = true, DisablesPDA = false },
    Action3 = { Name = "Set as Primary", Action = WeaponEvents.ClientBindables.PrimaryWeaponSet, ConsumeItem = false, DisablesPDA = false },

    Action4 = nil
}

Info["MagDC-17"] = {
    Name = "Mag (DC-17)",
    Description = "A magazine for DC-17, holds 12 bullets. Expansive ammunition.",

    Weight = 0.07,
    BonusWeightPerBullet = 0.014,

    FallSound = "Metal",
    VarietySoundX = 1,
    VarietySoundY = 2,

    OnlyOne = true,
    OnlyOneMessage = "I don't have enough space for more magazines.",

    Action1 = { Name = "Drop", Action = InventoryEvents.DropAction, ConsumeItem = true, DisablesPDA = false },
    
    Action2 = nil,
    Action3 = nil,
    Action4 = nil
}

Info["DC-17Manual"] = {
    Name = "Manual (DC-17)",
    Description = "A documentation about usage of the DC-17. It's heavily recommended to read it before the usage.",

    Weight = 0.11,

    FallSound = "Metal",
    VarietySoundX = 1,
    VarietySoundY = 2,

    OnlyOne = true,
    OnlyOneMessage = "I have to let others know.",

    Action1 = { Name = "Read", Action = InventoryEvents.EquipItemAction, ConsumeItem = false, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = InventoryEvents.DropAction, ConsumeItem = true, DisablesPDA = false },

    Action3 = nil,
    Action4 = nil
}

return Info