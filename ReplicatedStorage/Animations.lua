local module = {}

module["LeftTurn"] = "rbxassetid://99686775041694"
module["RightTurn"] = "rbxassetid://134112151946157"

module["ExhaustedOverlay"] = "rbxassetid://78107150074246"
module["FellDownOverlay"] = "rbxassetid://76996079289019"

module["Blinded"] = "rbxassetid://139568736564561"

module["RadioPullOut"] = "rbxassetid://130637718683000"
module["RadioPullOutAndOn"] = "rbxassetid://101066127021857"
module["RadioTurnOn"] = "rbxassetid://83012671016838"
module["RadioTurnOff"] = "rbxassetid://118920295672176"
module["RadioThrow"] = "rbxassetid://96054651232956"
module["RadioPullBack"] = "rbxassetid://102702331715159"
module["RadioTurnOffAndPullBack"] = "rbxassetid://131223174413648"

module["ChoosingWavelengthPullOut"] = "rbxassetid://115439018324337"
module["ChoosingWavelength"] = "rbxassetid://96358417275321"
module["ChoosingWavelengthActive"] = "rbxassetid://107046443878132"
module["ChoosingWavelengthFinished"] = "rbxassetid://86452495437696"
module["AttemptingPingRadio"] = "rbxassetid://99302432289770"

module["FlashlightPullOut"] = "rbxassetid://128133779675961"
module["FlashlightTurnOnPullOut"] = "rbxassetid://111264894616513"
module["FlashlightPullBack"] = "rbxassetid://115564218904051"
module["FlashlightTurnOffPullBack"] = "rbxassetid://99993267112558"
module["FlashlightTurnOn"] = "rbxassetid://139582923728401"
module["FlashlightTurnOff"] = "rbxassetid://104101907979721"
module["FlashlightThrow"] = "rbxassetid://118603257405104"

module["FlashlightTightenPullOut"] = "rbxassetid://107520524569213"
module["FlashlightTightenIdle"] = "rbxassetid://103342267587256"
module["FlashlightTightenActive"] = "rbxassetid://87500163935733"

module["RadioOnIdle"] = "rbxassetid://94545693494760"
module["RadioOffIdle"] = "rbxassetid://87428147910743"
module["RadioRun"] = "rbxassetid://81506250752540"
module["RadioWalk"] = "rbxassetid://140577212497889"

module["FlashlightOnIdle"] = "rbxassetid://118283632662942"
module["FlashlightOffIdle"] = "rbxassetid://83578969071783"
module["FlashlightOnRun"] = "rbxassetid://100133183417725"
module["FlashlightOffRun"] = "rbxassetid://136776243848506"
module["FlashlightOnWalk"] = "rbxassetid://109682558873882"
module["FlashlightOffWalk"] = "rbxassetid://134932903079149"

module["PutBackRadioPullOutFlash"] = "rbxassetid://103890649711925"
module["PutBackFlashPullOutRadio"] = "rbxassetid://130384176633395"
module["DiscardRadio"] = "rbxassetid://101331560360719"
module["DiscardFlashlight"] = "rbxassetid://98785138965311"

module["FlashlightCrouchedPickUp"] = "rbxassetid://"
module["WalkieTalkieCrouchedPickUp"] = "rbxassetid://"

module["InventoryIdle"] = "rbxassetid://116683261380190"
module["InventoryWalkieTalkieInteract"] = "rbxassetid://118086085200278"
module["InventoryWalkieTalkieIdle"] = "rbxassetid://130695119718409"

module["InventoryFlashlightInteract"] = "rbxassetid://112931153343276"
module["InventoryFlashlightIdle"] = "rbxassetid://134921355131085"

module.GetAnimation = function(name: string): string
    return module[name]
end

return module