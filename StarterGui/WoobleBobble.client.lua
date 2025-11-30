local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local cs = game:GetService("CollectionService")
local rs = game:GetService("ReplicatedStorage")

local camera = workspace.CurrentCamera
local player = pls.LocalPlayer

local valueBinder = require(rs.ValueBinder)

local character = player.Character or player.CharacterAdded:Wait()
local humanoidRootPart = character:WaitForChild("HumanoidRootPart")

local baseWobbleIntensity = 0.5
local baseWobbleDamping = 8
local baseWobbleSpeed = 16

local wobbleIntensity = baseWobbleIntensity
local wobbleDamping = baseWobbleDamping
local wobbleSpeed = baseWobbleSpeed

local wobbleLimit = 0.1
local recoilIntensity = 0.6
local recoilDamping = 1

local softLimitFactor = 0.8

local wobbleVelocity = Vector2.new(0, 0)
local wobblePosition = Vector2.new(0, 0)

local recoilActive = false
local recoilTimer = 0

local lastCameraCFrame = camera.CFrame

local function getHorizontalVelocityMagnitude()
    if humanoidRootPart then
        local velocity = humanoidRootPart.AssemblyLinearVelocity
        return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
    end
    return 0
end

local crouching = false
valueBinder.Subscribe("IsCrouched", function(value) crouching = value end)

rns.PreRender:Connect(function(deltaTime)
    local uiToWooble = cs:GetTagged("WoobleBobble")

    local velocityMagnitude = getHorizontalVelocityMagnitude()
    wobbleIntensity = baseWobbleIntensity * (1 + velocityMagnitude)
    
    if crouching then
        wobbleDamping = baseWobbleDamping * 1.4
        wobbleSpeed = baseWobbleSpeed * 0.6
    else
        wobbleDamping = baseWobbleDamping
        wobbleSpeed = baseWobbleSpeed
    end

    local currentCameraCFrame = camera.CFrame
    local deltaCFrame = lastCameraCFrame:ToObjectSpace(currentCameraCFrame)

    local rotationDelta = Vector2.new(
        math.asin(deltaCFrame.LookVector.Y),
        math.asin(-deltaCFrame.LookVector.X)
    )

    local targetWobble = Vector2.new(-rotationDelta.Y, -rotationDelta.X) * wobbleIntensity
    
    local currentDamping = wobbleDamping
    if recoilActive then
        currentDamping = wobbleDamping * recoilDamping
        recoilTimer = recoilTimer - deltaTime
        if recoilTimer <= 0 then
            recoilActive = false
        end
    end
    
    local acceleration = (targetWobble - wobblePosition) * wobbleSpeed - wobbleVelocity * currentDamping
    wobbleVelocity = wobbleVelocity + acceleration * deltaTime

    wobbleVelocity = Vector2.new(
        math.clamp(wobbleVelocity.X, -wobbleLimit * 10, wobbleLimit * 10),
        math.clamp(wobbleVelocity.Y, -wobbleLimit * 10, wobbleLimit * 10)
    )

    wobblePosition = wobblePosition + wobbleVelocity * deltaTime
    
    if math.abs(wobblePosition.X) >= wobbleLimit then
        if not recoilActive then
            wobbleVelocity = Vector2.new(
                -math.sign(wobblePosition.X) * math.abs(wobbleVelocity.X) * recoilIntensity,
                wobbleVelocity.Y
            )
            recoilActive = true
            recoilTimer = 0.07
        end
    end
    
    if math.abs(wobblePosition.Y) >= wobbleLimit then
        if not recoilActive then
            wobbleVelocity = Vector2.new(
                wobbleVelocity.X,
                -math.sign(wobblePosition.Y) * math.abs(wobbleVelocity.Y) * recoilIntensity
            )
            recoilActive = true
            recoilTimer = 0.07
        end
    end
    
    if math.abs(wobblePosition.X) > wobbleLimit * softLimitFactor then
        local overLimit = math.abs(wobblePosition.X) - (wobbleLimit * softLimitFactor)
        local resistance = overLimit * 5.0
        wobbleVelocity = Vector2.new(
            wobbleVelocity.X - math.sign(wobblePosition.X) * resistance * deltaTime,
            wobbleVelocity.Y
        )
    end
    
    if math.abs(wobblePosition.Y) > wobbleLimit * softLimitFactor then
        local overLimit = math.abs(wobblePosition.Y) - (wobbleLimit * softLimitFactor)
        local resistance = overLimit * 5.0
        wobbleVelocity = Vector2.new(
            wobbleVelocity.X,
            wobbleVelocity.Y - math.sign(wobblePosition.Y) * resistance * deltaTime
        )
    end
    
    wobblePosition = Vector2.new(
        math.clamp(wobblePosition.X, -wobbleLimit, wobbleLimit),
        math.clamp(wobblePosition.Y, -wobbleLimit, wobbleLimit)
    )

    for _, uiElement in ipairs(uiToWooble) do
        local basePosition = uiElement:GetAttribute("BasePosition")
        if not basePosition then
            basePosition = uiElement.Position
            uiElement:SetAttribute("BasePosition", basePosition)
        end

        local offset = UDim2.new(0, wobblePosition.X * uiElement.AbsoluteSize.X, 0, wobblePosition.Y * uiElement.AbsoluteSize.Y)
        uiElement.Position = basePosition + offset
    end

    lastCameraCFrame = currentCameraCFrame
end)
