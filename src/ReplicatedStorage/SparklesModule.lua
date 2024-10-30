local ds = game:GetService("Debris")

local EmitStyles = {} do
    EmitStyles.Area = function(self, part, trace0, trace1, client)
        part.CFrame = CFrame.lookAt(self.posData.Position, self.posData.Normal) * CFrame.Angles(0, 0, math.rad(90)) 
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)
        part.Parent = workspace

        if client ~= nil then
            part:SetNetworkOwner(client)
        end

        trace0.Parent = part
        trace1.Parent = part
        trace0.Position -= Vector3.new(1, 1, 1) * self.size
        trace1.Position += Vector3.new(1, 1, 1) * self.size

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        part.Velocity = Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity))
        ds:AddItem(part, self.lifetime)

        if self.touchedEvent ~= nil then
            part.Touched:Connect(function(hit)
                if hit.Name == "Chunk" then return end
                if hit:HasTag("Character") then return end

                self.touchedEvent:Fire(part, hit)
            end)
        end
    end

    EmitStyles.Spray = function(self, part, trace0, trace1, client)
        part.CFrame = self.posData.CFrame * CFrame.Angles(0, 0, math.rad(90)) 
        + Vector3.new(math.random(0, 1) * self.size, part.Size.Y / 2, math.random(0, 1) * self.size)
        part.Parent = workspace

        if client ~= nil then
            part:SetNetworkOwner(client)
        end

        trace0.Parent = part
        trace1.Parent = part
        trace0.Position -= Vector3.new(1, 1, 1) * self.size
        trace1.Position += Vector3.new(1, 1, 1) * self.size

        local velocity = math.random(self.velocityTable.Xmin, self.velocityTable.Xmax)
        part.Velocity = Vector3.new(math.random(-velocity, velocity), velocity, math.random(-velocity, velocity))
        ds:AddItem(part, self.lifetime)

        if self.touchedEvent ~= nil then
            part.Touched:Connect(function(hit)
                if hit.Name == "Chunk" then return end
                if hit:HasTag("Character") then return end

                self.touchedEvent:Fire(part, hit)
            end)
        end
    end

    EmitStyles.Shoot = function(self, part, trace0, trace1, client)
        part.CFrame = CFrame.new(self.posData.Position)
		part.Parent = workspace

        if client ~= nil then
            part:SetNetworkOwner(client)
        end

		trace0.Parent = part
		trace1.Parent = part
		trace0.Position -= Vector3.new(1, 1, 1) * self.size
		trace1.Position += Vector3.new(1, 1, 1) * self.size

        local velocityX, velocityY, velocityZ = 
        math.random(self.velocityTable.Xmin, self.velocityTable.Xmax),
        math.random(self.velocityTable.Ymin, self.velocityTable.Ymax),
        math.random(self.velocityTable.Zmin, self.velocityTable.Zmax)

		part.Velocity = (self.posData.CFrame.LookVector * velocityX) + (self.posData.CFrame.RightVector * velocityY) + Vector3.new(0, velocityZ, 0)
		ds:AddItem(part, self.lifetime)

        if self.touchedEvent ~= nil then
            part.Touched:Connect(function(hit)
                if hit.Name == "Chunk" then return end
                if hit:HasTag("Character") then return end

                self.touchedEvent:Fire(part, hit)
            end)
        end
    end

    EmitStyles.ShootButNotGeneralized = function(self, part, trace0, trace1, client)
        part.CFrame = CFrame.new(self.posData.Position)
		part.Parent = workspace

        if client ~= nil then
            part:SetNetworkOwner(client)
        end

		trace0.Parent = part
		trace1.Parent = part
		trace0.Position -= Vector3.new(1, 1, 1) * self.size
		trace1.Position += Vector3.new(1, 1, 1) * self.size

		part.Velocity = self.velocityTable.velocity
		ds:AddItem(part, self.lifetime)

        if self.touchedEvent ~= nil then
            part.Touched:Connect(function(hit)
                if hit.Name == "Chunk" then return end
                if hit:HasTag("Character") then return end

                self.touchedEvent:Fire(part, hit)
            end)
        end
    end
end

export type SparklesTask = {
    posData: { Vector3 },
    velocityTable: { number },
    rate: number,
    size: number,
    touchedEvent: BindableEvent,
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

        self.rate = info.rate or 10
        self.size = info.size or 0.1

        self.touchedEvent = info.touchedEvent or nil

        self.lightEmission = info.lightEmission or 0

        self.lifetime = info.lifetime or 2
        self.trailLT = info.trailLT or self.lifetime

        self.color = info.color or ColorSequence.new(Color3.fromRGB(228, 255, 187), Color3.fromRGB(234, 255, 194))
        self.collideable = info.collideable or false

        self.client = info.client or nil

        return self
    end

    function SparklesActions:Emit(style: string?): ()
        for _ = self.rate, 0, -1 do
            local part = Instance.new("Part")
			local trail = Instance.new("Trail")
			local trace0 = Instance.new("Attachment", workspace.Terrain)
			local trace1 = Instance.new("Attachment", workspace.Terrain)
			part.Anchored = false
			part.CanCollide = self.collideable
			part.CastShadow = false
			part.Locked = true
			part.Massless = true
			part.Transparency = 1
			part.Size = Vector3.new(0.1, 0.1, 0.1)

            part.Name = "Chunk"

            local lightInfluence = 1
            if self.lightEmission ~= 0 then
                lightInfluence = 0
            end

			trail.Color = self.color
			trail.Transparency = NumberSequence.new(0, 0.4)
			trail.WidthScale = NumberSequence.new(self.size)
			trail.FaceCamera = true
			trail.Lifetime = self.trailLT
			trail.LightEmission = self.lightEmission
			trail.LightInfluence = lightInfluence
			trail.Attachment0 = trace0
			trail.Attachment1 = trace1
			trail.Parent = part

            if EmitStyles[style] then
                EmitStyles[style](self, part, trace0, trace1, self.client)
                continue
            end

            EmitStyles.Area(self, part, trace0, trace1, self.client)
        end
    end
end

return SparklesActions