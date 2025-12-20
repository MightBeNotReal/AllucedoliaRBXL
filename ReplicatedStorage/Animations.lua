local module = {}

module["LeftTurn"] = "rbxassetid://99686775041694"
module["RightTurn"] = "rbxassetid://134112151946157"

module["ExhaustedOverlay"] = "rbxassetid://78107150074246"
module["FellDownOverlay"] = "rbxassetid://76996079289019"

module["RadioPullOut"] = "rbxassetid://130637718683000"
module["RadioPullOutAndOn"] = "rbxassetid://101066127021857"
module["RadioTurnOn"] = "rbxassetid://83012671016838"
module["RadioOnIdle"] = "rbxassetid://94545693494760"
module["RadioTurnOff"] = "rbxassetid://118920295672176"
module["RadioThrow"] = "rbxassetid://70706386280986"
module["RadioOffIdle"] = "rbxassetid://87428147910743"
module["RadioRun"] = "rbxassetid://81506250752540"
module["RadioWalk"] = "rbxassetid://140577212497889"
module["RadioPullBack"] = "rbxassetid://102702331715159"
module["RadioTurnOffAndPullBack"] = "rbxassetid://131223174413648"

module["ChoosingWavelengthPullOut"] = "rbxassetid://115439018324337"
module["ChoosingWavelength"] = "rbxassetid://96358417275321"
module["ChoosingWavelengthActive"] = "rbxassetid://107046443878132"
module["ChoosingWavelengthFinished"] = "rbxassetid://86452495437696"
module["AttemptingPingRadio"] = "rbxassetid://99302432289770"

module["FlashlightPullOut"] = "rbxassetid://111036211824657"
module["FlashlightTurnOnPullOut"] = "rbxassetid://74565831906180"
module["FlashlightOffIdle"] = "rbxassetid://119038689832427"
module["FlashlightCrouch"] = "rbxassetid://"
module["FlashlightRun"] = "rbxassetid://"
module["FlashlightPullBack"] = "rbxassetid://106790068306139"
module["FlashlightTurnOffPullBack"] = "rbxassetid://"
module["FlashlightTurnOn"] = "rbxassetid://128290087160710"
module["FlashlightOnIdle"] = "rbxassetid://79953985811149"
module["FlashlightTurnOff"] = "rbxassetid://104101907979721"
module["FlashlightThrow"] = "rbxassetid://74832665231392"

module["PutBackRadioPullOutFlash"] = ""
module["PutBackFlashPullOutRadio"] = ""

module.GetAnimation = function(name: string): string
    return module[name]
end

return module