local rns = game:GetService("RunService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)

local sparklesFolder = nil
if rns:IsServer() then
    sparklesFolder = Instance.new("Folder", workspace)
    sparklesFolder.Name = "Sparkles"
else
    sparklesFolder = workspace:WaitForChild("Sparkles")
end

local PredictedEmitStyles = {} do
    PredictedEmitStyles.Area = function(self, part)
        part.CFrame = CFrame.lookAt(self.posData.Position, self.posData.Normal) * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        part:ApplyImpulse(Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity)))
    end

    PredictedEmitStyles.Spray = function(self, part)
        part.CFrame = self.posData.CFrame * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        local velocityY = math.random(self.velocityTable.Ymin, self.velocityTable.Ymax)
        part:ApplyImpulse(Vector3.new(math.random(-velocity, velocity), math.random(velocityY, velocityY * 2), math.random(-velocity, velocity)))
    end

    PredictedEmitStyles.SprayWithFunnies = function(self, part)
        part.CFrame = self.posData.CFrame * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        local velocityY = math.random(self.velocityTable.Ymin, self.velocityTable.Ymax)
        part:ApplyImpulse(Vector3.new(math.random(-velocity, velocity), math.random(velocityY, velocityY * 2), math.random(-velocity, velocity)))
    end

    PredictedEmitStyles.Shoot = function(self, part)
        part.CFrame = CFrame.new(self.posData.Position)

        local velocityX, velocityY, velocityZ =
        math.random(self.velocityTable.Xmin, self.velocityTable.Xmax),
        math.random(self.velocityTable.Ymin, self.velocityTable.Ymax),
        math.random(self.velocityTable.Zmin, self.velocityTable.Zmax)

        part:ApplyImpulse(
            (self.posData.CFrame.LookVector * velocityX)
            + (self.posData.CFrame.RightVector * velocityY) + Vector3.new(0, math.random(velocityZ, velocityZ * 2), 0))
    end
end

if rns:IsClient() then
    _binder.Subscribe("Sparkles", function(self, style)
        for _, v in ipairs(self.sparkles) do
            if PredictedEmitStyles[style] then
                PredictedEmitStyles[style](self, v)
                continue
            end

            PredictedEmitStyles.Area(self, v)
        end
    end)
end

local EmitStyles = {} do
    EmitStyles.Area = function(self, part)
        part.CFrame = CFrame.lookAt(self.posData.Position, self.posData.Normal) * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        part.Velocity = Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity))

        task.delay(self.lifetime, function()
            if self.touchedEv then self.touchedEv:Disconnect() end
            part:Destroy()
        end)
    end

    EmitStyles.Spray = function(self, part)
        part.CFrame = self.posData.CFrame * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        local velocityY = math.random(self.velocityTable.Ymin, self.velocityTable.Ymax)
        part.Velocity = Vector3.new(math.random(-velocity, velocity), math.random(velocityY, velocityY * 2), math.random(-velocity, velocity))

        task.delay(self.lifetime, function()
            if self.touchedEv then self.touchedEv:Disconnect() end
            part:Destroy()
        end)
    end

    EmitStyles.SprayWithFunnies = function(self, part)
        part.CFrame = self.posData.CFrame * CFrame.Angles(0, 0, math.rad(90))
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        local velocityY = math.random(self.velocityTable.Ymin, self.velocityTable.Ymax)
        part.Velocity = Vector3.new(math.random(-velocity, velocity), math.random(velocityY, velocityY * 2), math.random(-velocity, velocity))

        local touchConnect
        touchConnect = part.Touched:Once(function()
             for _ = math.random(2, 3), 0, -1 do
                local newPart = Instance.new("Part")
                local trail = Instance.new("Trail")
                local newTrace0 = Instance.new("Attachment", workspace.Terrain)
                local newTrace1 = Instance.new("Attachment", workspace.Terrain)
                newPart.Anchored = false
                newPart.CanCollide = self.collideable
                newPart.CastShadow = false
                newPart.Locked = true
                newPart.Massless = true
                newPart.Transparency = 1
                newPart.Size = Vector3.new(0.1, 0.1, 0.1)

                newPart.Name = "Chunk"

                trail.Color = self.color
                trail.Transparency = NumberSequence.new(0, 1)
                trail.WidthScale = NumberSequence.new(self.size)
                trail.FaceCamera = true
                trail.Lifetime = self.trailLT
                trail.LightEmission = self.lightEmission
                trail.LightInfluence = 1
                trail.Attachment0 = newTrace0
                trail.Attachment1 = newTrace1
                trail.Parent = newPart

                EmitStyles["Spray"](self, newPart)
            end
        end)

        task.delay(self.lifetime, function()
            touchConnect:Disconnect()
            if self.touchedEv then self.touchedEv:Disconnect() end
            part:Destroy()
        end)
    end

    EmitStyles.Shoot = function(self, part)
        part.CFrame = CFrame.new(self.posData.Position)

        local velocityX, velocityY, velocityZ =
        math.random(self.velocityTable.Xmin, self.velocityTable.Xmax),
        math.random(self.velocityTable.Ymin, self.velocityTable.Ymax),
        math.random(self.velocityTable.Zmin, self.velocityTable.Zmax)

        part.Velocity =
            (self.posData.CFrame.LookVector * velocityX)
            + (self.posData.CFrame.RightVector * velocityY) + Vector3.new(0, math.random(velocityZ, velocityZ * 2), 0)

        task.delay(self.lifetime, function()
            if self.touchedEv then self.touchedEv:Disconnect() end
            part:Destroy()
        end)
    end

    EmitStyles.ShootButNotGeneralized = function(self, part)
        part.CFrame = CFrame.new(self.posData.Position)
		part.Velocity = self.velocityTable.velocity

        task.delay(self.lifetime, function()
            if self.touchedEv then self.touchedEv:Disconnect() end
            part:Destroy()
        end)
    end
end

export type SparklesTask = {
    posData: { Vector3 },
    velocityTable: { number },
    rate: number,
    size: number,
    lifetime: number,
    trailLT: number,
    color: NumberSequence,
    collideable: boolean,
    lightEmission: number,
    client: Player
}

local SparklesActions = {} do
    SparklesActions.__index = SparklesActions

    function SparklesActions.new(posData: { Vector3 }, velocityTable: { number }, info: {}): SparklesTask
        local self = setmetatable({}, SparklesActions)

        self.posData = posData
        self.velocityTable = velocityTable

        self.emitter = info.emiter

        self.rate = info.rate or 10
        self.size = info.size or 0.1

        self.lightEmission = info.lightEmission or 0

        self.lifetime = info.lifetime or 2
        self.trailLT = info.trailLT or self.lifetime

        self.actualLight = info.actualLight or false

        self.color = info.color or ColorSequence.new(Color3.fromRGB(228, 255, 187), Color3.fromRGB(234, 255, 194))
        self.collideable = info.collideable or false

        self.client = info.client
        self.collisionCallback = info.collisionCallback
        self.touchedEv = nil

        self.sparkles = {}

        for _ = self.rate, 0, -1 do
            local part = Instance.new("Part")
			local trail = Instance.new("Trail")
			local trace0 = Instance.new("Attachment", workspace.Terrain)
			local trace1 = Instance.new("Attachment", workspace.Terrain)
			part.Anchored = false
			part.CanCollide = false
			part.CastShadow = false
			part.Locked = true
			part.Massless = true
			part.Transparency = 1
			part.Size = Vector3.new(0.1, 0.1, 0.1)

            part.Parent = sparklesFolder
            part.Position = Vector3.new(0, -40, 0)

            if self.client ~= nil then
                part:SetNetworkOwner(self.client)
            end

            part.Anchored = true

            if self.actualLight then
                local light = Instance.new("PointLight", part)
                light.Color = self.color.Keypoints[math.random(1, #self.color.Keypoints)].Value
                light.Brightness = 0.1
                light.Enabled = true
            end

            part.Name = "Chunk"

            if self.collisionCallback then
                self.touchedEv = part.Touched:Connect(function(otherPart)
                    if otherPart.Name == "Chunk" or otherPart == self.emitter then return end
                    self.collisionCallback(part, otherPart)
                end)
            end

			trail.Color = self.color
			trail.Transparency = NumberSequence.new(0, 0.75)
			trail.WidthScale = NumberSequence.new(self.size)
			trail.FaceCamera = true
			trail.Lifetime = self.trailLT
			trail.LightEmission = self.lightEmission
			trail.LightInfluence = 1
			trail.Attachment0 = trace0
			trail.Attachment1 = trace1
			trail.Parent = part

            self.sparkles[#self.sparkles+1] = part
        end

        return self
    end

    function SparklesActions:Emit(style: string?, posData: { Vector3 }): ()
        if posData ~= nil then
            self.posData = posData
        end

        for _, v in ipairs(self.sparkles) do
            v.Anchored = false

            local trail = v.Trail
            local trace0 = trail.Attachment0
            local trace1 = trail.Attachment1

            trace0.Parent = v
            trace1.Parent = v
            trace0.Position -= Vector3.new(1, 1, 1) * self.size
            trace1.Position += Vector3.new(1, 1, 1) * self.size

            if self.actualLight then
                ts:Create(v.PointLight, TweenInfo.new(self.lifetime), { Brightness = 0 }):Play()
            end

            task.delay(0.25, function()
                v.CanCollide = self.collideable
            end)

            if EmitStyles[style] then
                EmitStyles[style](self, v)
                continue
            end

            EmitStyles.Area(self, v)
        end
    end

    function SparklesActions:EmitPredicted(time: number, style: string?, posData: { Vector3 }): ()
        if not rns:IsServer() then warn("Why would you try to predict on client?") return end
        if posData ~= nil then
            self.posData = posData
        end

        task.delay(time, function()
            for _, v in ipairs(self.sparkles) do
                v.Anchored = false

                local trail = v.Trail
                local trace0 = trail.Attachment0
                local trace1 = trail.Attachment1

                trace0.Parent = v
                trace1.Parent = v
                trace0.Position -= Vector3.new(1, 1, 1) * self.size
                trace1.Position += Vector3.new(1, 1, 1) * self.size

                if self.actualLight then
                    ts:Create(v.PointLight, TweenInfo.new(self.lifetime), { Brightness = 0 }):Play()
                end

                if EmitStyles[style] then
                    EmitStyles[style](self, v)
                    continue
                end

                EmitStyles.Area(self, v)
            end
        end)

        _binder.tellSomethingPredicted("Sparkles", self.client, time, self, style)
    end
end

return SparklesActions