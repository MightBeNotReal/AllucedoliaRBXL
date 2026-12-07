local flashlight = {}

flashlight.Enabled = false

flashlight.Charge = 600
flashlight.LowCharge = 210
flashlight.HighCharge = 390

flashlight.MalfunctionChargeLoss = 180
flashlight.MalfunctionImmunity = 120

flashlight.NormalMalfunctionChance = 0
flashlight.MalfunctionChance = 2
flashlight.IsMalfunctioning = false

flashlight.ChargeConnect = nil
flashlight.FlashPredict = nil

flashlight.InnerBrightness = 2.4
flashlight.InnerRange = 40

flashlight.OuterBrightness = 1
flashlight.OuterRange = 40

return flashlight