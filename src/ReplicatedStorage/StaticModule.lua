local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")

export type StaticProto = {
    intensity: number,
    lifetime: number,
    updateRate: number,

    backgroundColor: Color3,

    accumulated: number,

    mainFrame: Frame,

    chanceTable: {},
    currentEvents: {},

    connection: RBXScriptConnection,
    delayConn: RBXScriptConnection,
}

local staticFrames = {
    268592485,
	268592462,
	268592427,
	268590007,
}

local skipStaticFrames = {
    17858470531,
    17858470887,
    17858471166,
    17858471408,
    17858471780,
    17858472141,
    17858472404,
    17858472730
}

local intenPerEvent = {
    TrailStatic = 0.02,
    GUIBlink = 0.04,
    GUIJump = 0.07,
    Blackout = 0.2,
    ERROR = 0.27,
}

local StaticEvents = {} do
    StaticEvents.RollEvents = function(self): string
        if self.intensity <= 0 then return nil end

        local event = nil
        repeat
            local Sum = 0
            for _, Chance in pairs(self.chanceTable) do Sum += Chance end

            local num = math.random(Sum)
            local count = 0 
            for i, v in pairs(self.chanceTable) do
                count += v
                if num <= count then 
                    event = i
                    break
                end
            end
            if table.find(self.currentEvents, event) or event == "NONE" then return end
        until intenPerEvent[event] <= self.intensity

        self.intensity -= intenPerEvent[event]
        intenPerEvent[event] += (intenPerEvent[event] / 5)

        for i, v in pairs(intenPerEvent) do
            if i == event then continue end
            intenPerEvent[i] = v / 1.1
        end

        return event
    end

    StaticEvents.GUIBlink = function(self): ()
        table.insert(self.currentEvents, "GUIBlink")

        local normalValues = {}
        for _, v in self.mainFrame:GetDescendants() do
            if v:IsA("Frame") then
                if v.BackgroundTransparency == 1 then continue end
                if v.BackgroundTransparency > 0.7 then normalValues[v] = 0 continue end
                normalValues[v] = v.BackgroundTransparency

            elseif v:IsA("TextLabel") then
                if v.TextTransparency == 1 then continue end
                if v.TextTransparency > 0.7 then normalValues[v] = { 0, v.BackgroundTransparency } continue end
                normalValues[v] = { v.TextTransparency, v.BackgroundTransparency }

            elseif v:IsA("ImageLabel") then
                if v.ImageTransparency == 1 then continue end
                if v.ImageTransparency > 0.7 then normalValues[v] = 0 continue end
                normalValues[v] = v.ImageTransparency

            elseif v:IsA("UIStroke") then
                if v.Transparency == 1 then continue end
                if v.Transparency > 0.7 then normalValues[v] = 0 continue end
                normalValues[v] = v.Transparency

            end
        end

        local i = 1
        local stop = math.random(7, 12)

        rs.Sounds.Jumpscares.GUIBlinkFadeIn:Play()
        rs.Sounds.Jumpscares.GUIBlink:Play()
        repeat
            local decrease = math.random(3, 6)
            if i % 2 == 0 then decrease = (decrease - 2) * -1 end
            for _, v in self.mainFrame:GetDescendants() do
                if v:IsA("Frame") then
                    if v.BackgroundTransparency == 1 then continue end

                    if v.BackgroundTransparency == 0 then v.BackgroundTransparency += 0.37
                    else v.BackgroundTransparency += v.BackgroundTransparency / decrease end

                elseif v:IsA("TextLabel") then
                    if v.TextTransparency == 1 then continue end

                    if v.TextTransparency == 0 then v.TextTransparency += 0.37
                    else v.TextTransparency += v.TextTransparency / decrease end

                    if v.BackgroundTransparency ~= 1 then 
                        if v.BackgroundTransparency == 0 then v.BackgroundTransparency += 0.37
                        else v.BackgroundTransparency += v.BackgroundTransparency / decrease end 
                    end

                elseif v:IsA("ImageLabel") then
                    if v.ImageTransparency == 1 then continue end

                    if v.ImageTransparency == 0 then v.ImageTransparency += 0.37
                    else v.ImageTransparency += v.ImageTransparency / decrease end

                elseif v:IsA("UIStroke") then
                    if v.Transparency == 1 then continue end

                    if v.Transparency == 0 then v.Transparency += 0.37
                    else v.Transparency += v.Transparency / decrease end

                end
            end

            i += 1
            task.wait(math.random(150, 250) / 1000)
        until i == stop

        rs.Sounds.Jumpscares.GUIBlink:Stop()
        rs.Sounds.Jumpscares.GUIBlinkLoadOut:Play()
        ts:Create(rs.Sounds.Jumpscares.GUIBlinkLoadOut, TweenInfo.new(2, Enum.EasingStyle.Back), { Volume = 0 }):Play()

        task.delay(2, function()
            rs.Sounds.Jumpscares.GUIBlinkLoadOut:Stop()
            rs.Sounds.Jumpscares.GUIBlinkLoadOut.Volume = 0.1
        end)

        for ii, v in pairs(normalValues) do
            task.spawn(function()
                if ii:IsA("Frame") then
                    ts:Create(ii, TweenInfo.new(2, Enum.EasingStyle.Linear), { BackgroundTransparency = v }):Play() 

                elseif ii:IsA("TextLabel") then
                    ts:Create(ii, TweenInfo.new(2, Enum.EasingStyle.Linear), { TextTransparency = v[1] }):Play() 
                    ts:Create(ii, TweenInfo.new(2, Enum.EasingStyle.Linear), { BackgroundTransparency = v[2] }):Play() 

                elseif ii:IsA("ImageLabel") then
                    ts:Create(ii, TweenInfo.new(2, Enum.EasingStyle.Linear), { ImageTransparency = v }):Play() 

                elseif ii:IsA("UIStroke") then
                    ts:Create(ii, TweenInfo.new(2, Enum.EasingStyle.Linear), { Transparency = v }):Play() 

                end
            end)
        end

        task.wait(2)

        table.remove(self.currentEvents, table.find(self.currentEvents, "GUIBlink"))
    end

    StaticEvents.GUIJump = function(self): ()
        table.insert(self.currentEvents, "GUIJump")

        local clone = self.mainFrame:Clone()
        clone.Parent = self.mainFrame.Parent
        clone.Name = "Clone"
        for _, v in clone:GetDescendants() do v:Destroy() end

        rs.Sounds.Jumpscares.GUIJump:Play()

        local ImageLabel = Instance.new("ImageLabel")
		ImageLabel.Image = "rbxassetid://17845990597"
		ImageLabel.BackgroundTransparency = 1
		ImageLabel.ImageTransparency = 0.86
        ImageLabel.ImageColor3 = self.backgroundColor
        ImageLabel.ZIndex = 2
		ImageLabel.Visible = true
		ImageLabel.Size = UDim2.new(1.24, 0, 1.24, 0)
		ImageLabel.Parent = clone

        local static = Instance.new("ImageLabel")
        static.BackgroundTransparency = 1
        static.ImageTransparency = 0.78
        static.ImageColor3 = self.backgroundColor
        static.ZIndex = 1
        static.Visible = true
        static.Size = UDim2.new(1.24, 0, 0.24, 0)
		static.Parent = clone

        task.spawn(function()
            local accumulated = 0
            while accumulated < 2 do
                for _, v in pairs(skipStaticFrames) do
                    static.Image = "http://www.roblox.com/asset/?id=".. v
                    accumulated += rns.Heartbeat:Wait()
                end
            end
        end)

        ImageLabel.Position = UDim2.new(-0.12, 0, -0.12, 0)
        static.Position = UDim2.new(-0.12, 0, -0.12, 0)

        task.spawn(function()
            ts:Create(rs.Sounds.Jumpscares.GUIJump, TweenInfo.new(1.4, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
            task.wait(1.4)

            rs.Sounds.Jumpscares.GUIJump:Stop()
            rs.Sounds.Jumpscares.GUIJump.Volume = 0.5
        end)

        local i = 1
        repeat
            local modifier = 1
            if i % 2 == 0 then modifier = -1 end

            self.mainFrame.Position += UDim2.fromScale(math.random(-15, 15) / 1000, math.random(-100, 45) * modifier / 1000)
            task.wait(math.random(200, 375) / 1000)

            i += 1
        until i == 4

        self.mainFrame.Position = clone.Position

        ImageLabel.Parent = self.mainFrame
        task.spawn(function()
            ts:Create(ImageLabel, TweenInfo.new(1.4, Enum.EasingStyle.Linear), { ImageTransparency = 1 }):Play()
            task.wait(1.4)

            ImageLabel:Destroy()
        end)

        clone:Destroy()
        table.remove(self.currentEvents, table.find(self.currentEvents, "GUIJump"))
    end

    StaticEvents.TrailStatic = function(self): ()
        local ImageLabel = Instance.new("ImageLabel")
		ImageLabel.Image = "http://www.roblox.com/asset/?id=".. staticFrames[1]
        if self.backgroundColor ~= Color3.new(1, 1, 1) then
            ImageLabel.BackgroundTransparency = 0.81
            ImageLabel.ImageTransparency = 0.64

            ImageLabel.BackgroundColor3 = self.backgroundColor
            ImageLabel.ImageColor3 = self.backgroundColor
        else
            ImageLabel.BackgroundTransparency = 0.77
            ImageLabel.ImageTransparency = 0.34
        end

		ImageLabel.Visible = true
		ImageLabel.Size = UDim2.new(1.48, 0, 0.057, 0)
		ImageLabel.Parent = self.mainFrame

        ImageLabel.ResampleMode = Enum.ResamplerMode.Pixelated

        local gradient = Instance.new("UIGradient", ImageLabel)
        gradient.Rotation = 90
        gradient.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, Color3.fromRGB(78, 78, 78)),
            ColorSequenceKeypoint.new(0.27, Color3.fromRGB(35, 35, 35)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 12, 12))
        }

        gradient.Transparency = NumberSequence.new{
            NumberSequenceKeypoint.new(0, 0.4),
            NumberSequenceKeypoint.new(0.27, 0.1),
            NumberSequenceKeypoint.new(0.7, 0.7),
            NumberSequenceKeypoint.new(1, 0.4)
        }

        ImageLabel.Position = UDim2.new(-0.24, 0, 0, 0)

        task.spawn(function()
            local accumulated = 0
            while accumulated < 7 do
                for _, v in pairs(staticFrames) do
                    ImageLabel.Image = "http://www.roblox.com/asset/?id=".. v
                    for _ = 1, 2 do accumulated += rns.Heartbeat:Wait() end
                end
            end
        end)

        ts:Create(ImageLabel, TweenInfo.new(7, Enum.EasingStyle.Linear), { Position = UDim2.new(-0.24, 0, 1, 0) }):Play()
        task.delay(7, function() ImageLabel:Destroy() end)
    end

    StaticEvents.Blackout = function(self): ()
        table.insert(self.currentEvents, "Blackout")

        task.spawn(function() StaticEvents.GUIJump(self) end)
        local i = 0 repeat
            local static = Instance.new("Frame")
            static.BackgroundTransparency = 0
            static.BackgroundColor3 = Color3.new(0, 0, 0)
            static.BorderColor3 = Color3.new(0, 0, 0)
            static.ZIndex = 2
            static.Visible = true
            static.Size = UDim2.new(math.random(13, 34) / 100, 0, math.random(13, 34) / 100, 0)
            static.Parent = self.mainFrame

            static.Position = UDim2.fromScale(math.random(-10, 110) / 100, math.random(-10, 110) / 100)

            task.spawn(function()
                local stop = math.random(1, 4)
                local ii = 0 repeat
                    static.Size = UDim2.new(math.random(13, 34) / 100, 0, math.random(13, 34) / 100, 0)
                    static.Position = UDim2.fromScale(math.random(-10, 110) / 100, math.random(-10, 110) / 100)
    
                    task.wait(math.random(100, 300) / 1000)
                    ii += 1
                until ii == stop
            end)

            i += 1
        until i == 12

        task.wait(0.75)

        for _, v in self.mainFrame:GetChildren() do
            if v.Name == "Frame" then task.spawn(function()
                ts:Create(v, TweenInfo.new(0.8, Enum.EasingStyle.Bounce, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
                task.wait(0.8)

                v:Destroy()
            end) else continue end
            task.wait(math.random(100, 300) / 1000)
        end

        table.remove(self.currentEvents, table.find(self.currentEvents, "Blackout"))
    end

    StaticEvents.ERROR = function(self): ()
        
    end
end

local StaticActions = {} do
    StaticActions.__index = StaticActions

    function StaticActions.new(intensity: number, lifetime: number, mainFrame: Frame, chanceTable: {}, info: {}): StaticProto
        if not rns:IsClient() then warn("Nuh-uh, no server!") return end

        local self = setmetatable({}, StaticActions)

        self.intensity = intensity or 0.4
        self.lifetime = lifetime or 20

        self.backgroundColor = info.backgroundColor or Color3.new(1, 1, 1)

        self.updateRate = info.updateRate or 2

        self.mainFrame = mainFrame

        self.chanceTable = chanceTable
        self.currentEvents = {}

        return self
    end

    function StaticActions:Play():()
        if self.delayConn ~= nil then task.cancel(self.delayConn) end
        if self.connection ~= nil then self.connection:Disconnect() end

        self.accumulated = 0

        self.delayConn = task.delay(self.lifetime, function() self.connection:Disconnect() end)
        self.connection = rns.Heartbeat:Connect(function(deltaTime)
            self.accumulated += deltaTime
            if self.accumulated >= self.updateRate then 
                self.accumulated = 0
                self.intensity += 0.004 
                
                local event = StaticEvents.RollEvents(self)
                if event ~= nil then StaticEvents[event](self) end
            end
        end)
    end

    function StaticActions:ModifyIntensity(intensity: number) self.intensity = intensity end
    function StaticActions:ModifyLifetime(lifetime: number) self.lifetime = lifetime self:Play() end
end

return StaticActions