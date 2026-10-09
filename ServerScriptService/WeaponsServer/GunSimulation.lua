local rns = game:GetService("RunService")

export type SimulationInstance = {
    Velocity: number,

    CurrentPosition: Vector3,
    Direction: Vector3,

    Drag: number,
    VerticalDrag: number,

    stepCompletedCallback: RemoteFunction,
    simulationEndedCallback: RemoteFunction,

    gunName: string
}

local Simulation = {}
Simulation.__index = Simulation

Simulation.CurrentSimulations = {}

Simulation.DecayConstantsPerMaterial = {
    Humanoid = 1.1,
    Wood = 0.5,
    Plastic = 1,
    Metal = 1.5,
    Concrete = 1.5
}

local params = RaycastParams.new()
params.RespectCanCollide = true
params.CollisionGroup = "Default"
params.FilterDescendantsInstances = {workspace:WaitForChild("GorDebris")}
params.FilterType = Enum.RaycastFilterType.Exclude

local checkParams = RaycastParams.new()
checkParams.RespectCanCollide = true
checkParams.CollisionGroup = "Default"
checkParams.FilterType = Enum.RaycastFilterType.Include

rns.Heartbeat:Connect(function(dt)
    for i, v in ipairs(Simulation.CurrentSimulations) do
        if v.steps > 12 then table.remove(Simulation.CurrentSimulations, i) end

        local travelAmount = v.Velocity * dt
        local vectorTravel = v.Direction * travelAmount
        local verticalDrag = workspace.Gravity * Vector3.new(0, -v.VerticalDrag, 0)
        local nextStep = v.CurrentPosition + vectorTravel + verticalDrag

        local remainingRange = travelAmount
        repeat
            local beforeTravel = v.CurrentPosition

            local raycast = workspace:Raycast(v.CurrentPosition, nextStep - v.CurrentPosition, params)
            if raycast then
                local hitPart = raycast.Instance
                local travelledBeforeHit = (v.CurrentPosition - raycast.Position).Magnitude

                v.Velocity = Simulation.velocityAfterFlight(v.Velocity, travelledBeforeHit, v.Drag)
                v.CurrentPosition = raycast.Position

                local decayConstant = 0
                if hitPart.Parent:FindFirstChildOfClass("Humanoid") then
                    decayConstant = Simulation.DecayConstantsPerMaterial["Humanoid"]
                else decayConstant = Simulation.DecayConstantsPerMaterial[hitPart.Material.Name] or 0.5 end

                local maxPen = Simulation.maxPenetration(v.Velocity, 150, decayConstant)
                local checkPos = raycast.Position + v.Direction * maxPen

                checkParams.FilterDescendantsInstances = {hitPart}

                local checkRaycast = workspace:Raycast(checkPos, -v.Direction * maxPen, checkParams)
                if checkRaycast then
                    local penetrationDist = (v.CurrentPosition - checkRaycast.Position).Magnitude
                    v.Velocity = Simulation.velocityAtDepth(v.Velocity, penetrationDist, decayConstant)
                    v.CurrentPosition = v.CurrentPosition + v.Direction * penetrationDist
                else
                    v.CurrentPosition = v.CurrentPosition + v.Direction * maxPen
                    if v.simulationEndedCallback then task.spawn(function() v.simulationEndedCallback(v, "NonPenetration", raycast) end) end

                    table.remove(Simulation.CurrentSimulations, i)
                    break
                end

                if v.stepCompletedCallback then task.spawn(function() v.stepCompletedCallback(v, raycast) end) end
            else
                nextStep = v.CurrentPosition + v.Direction * (v.Velocity * dt) + verticalDrag

                v.Velocity = Simulation.velocityAfterFlight(v.Velocity, travelAmount, v.Drag)
                v.CurrentPosition = nextStep

                if v.stepCompletedCallback then task.spawn(function() v.stepCompletedCallback(v) end) end
            end

            remainingRange -= (v.CurrentPosition - beforeTravel).Magnitude
            v.steps += 1

            if v.Velocity < 100 then
                if v.simulationEndedCallback then task.spawn(function() v.simulationEndedCallback(v, "VelocityLoss", raycast) end) end
                table.remove(Simulation.CurrentSimulations, i)
                break
            end
        until remainingRange <= 0.1
    end
end)

function Simulation.velocityAfterFlight(v0, distance, dragConstant): number
    return v0 * math.exp(-dragConstant * distance)
end

function Simulation.velocityAtDepth(v0, depth, decayConstant): number
    return v0 * math.exp(-decayConstant * depth)
end

function Simulation.maxPenetration(v0, vMin, decayConstant): number
    return math.log(v0 / vMin) / decayConstant
end

function Simulation.new(
    origin: Vector3,
    direction: Vector3,
    velocity: number,
    drag: number,
    verticalDrag: number,
    stepCompletedCallback,
    simulationEndedCallback,
    gunName: string,
    chamberContent: {},
    responsible: Player): SimulationInstance

    local self: SimulationInstance = setmetatable({
        Velocity = velocity,

        CurrentPosition = origin,
        Direction = direction,

        Drag = drag,
        VerticalDrag = verticalDrag,

        stepCompletedCallback = stepCompletedCallback,
        simulationEndedCallback = simulationEndedCallback,

        gunName = gunName,
        chamberContent = chamberContent,
        Responsible = responsible,

        steps = 1
    }, Simulation)

    table.insert(Simulation.CurrentSimulations, self)
    return self
end

return Simulation