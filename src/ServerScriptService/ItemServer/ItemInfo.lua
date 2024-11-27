local rs = game:GetService("ReplicatedStorage")

local _ = require(rs.TheGreatHandler)
local service = _.RegisterService("Items.Data")

local Info = {}

Info["DC-17"] = {
    Name = "DC-17",
    Description = "Imperial-Issued service pistol DC-17. Handle with care.",

    Weight = 0.74,
    BonusWeightPerBullet = 0.014,

    FallSound = "Gun",
    VarietySoundX = 1,
    VarietySoundY = 3,

    PickupTime = 2.4,
    MaxPickupDistance = 7,

    OnlyOne = true,
    OnlyOneMessage = "I don't have space to carry another Secondary.",

    Action1 = { Name = "Equip", Action = "EquipSecondary", ConsumeItem = true, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = "DropItem", ConsumeItem = true, DisablesPDA = false },
    Action3 = { Name = "Set as Secondary", Action = "ExclusivelySetSecondary", ConsumeItem = false, DisablesPDA = false },

    Action4 = nil
}

Info["MKAR-35"] = {
    Name = "MKAR-35",
    Description = "it shoots bullets, i think",

    Weight = 2.74,
    BonusWeightPerBullet = 0.000, -- 0.027

    FallSound = "Gun",
    VarietySoundX = 1,
    VarietySoundY = 3,

    PickupTime = 5,
    MaxPickupDistance = 7,

    OnlyOne = true,
    OnlyOneMessage = "I don't have space to carry another Primary.",

    Action1 = { Name = "Equip", Action = "EquipPrimary", ConsumeItem = true, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = "DropItem", ConsumeItem = true, DisablesPDA = false },
    Action3 = { Name = "Set as Primary", Action = "ExclusivelySetPrimary", ConsumeItem = false, DisablesPDA = false },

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

    PickupTime = 1.7,
    MaxPickupDistance = 7,

    OnlyOne = true,
    OnlyOneMessage = "I don't have enough space for more magazines.",

    Action1 = { Name = "Drop", Action = "DropItem", ConsumeItem = true, DisablesPDA = false },
    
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

    PickupTime = 2,
    MaxPickupDistance = 7,

    Action1 = { Name = "Read", Action = "EquipItem", ConsumeItem = false, DisablesPDA = true },
    Action2 = { Name = "Drop", Action = "DropItem", ConsumeItem = true, DisablesPDA = false },

    Action3 = nil,
    Action4 = nil
}

service:Init(Info)
return Info