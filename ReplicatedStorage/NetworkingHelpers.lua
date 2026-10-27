local rns = game:GetService("RunService")

local helpers = {}

function helpers.isSimulated(instance): boolean
    return rns:GetPredictionStatus(instance) ~= Enum.PredictionStatus.None
end

function helpers.networkSafeRange(min: number, max: number, seedReference: any)
    local rng = Random.new(seedReference + time())

	local integer = rng:NextInteger(min, max)
    return integer
end

return helpers