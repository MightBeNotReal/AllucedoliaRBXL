local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local sillyEffect = require(rs.EvenSillierTextGlitchEffect)

export type StaticProto = {
    intensity: number,
    lifetime: number,
    updateRate: number,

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
    GUIBlink = 0.09,
    GUIJump = 0.18,
    Blackout = 0.27,
    ERROR = 0.40,
}

local StaticEvents = {} do
    StaticEvents.RollEvents = function(self): string
        if self.intensity <= intenPerEvent["TrailStatic"] then return nil end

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

        return event
    end

    local ignoreTable = { "SkipStatic", "FunnyIllusion", "StaticTrail" }
    StaticEvents.GUIBlink = function(self): ()
        table.insert(self.currentEvents, "GUIBlink")

        local normalValues = {}
        for _, v in self.mainFrame:GetDescendants() do
            if table.find(ignoreTable, v.Name) ~= nil then continue end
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

        task.spawn(function()
            local static = Instance.new("ImageLabel")
            static.BackgroundTransparency = 1
            static.ImageTransparency = 0.86
            static.ZIndex = 2
            static.Visible = true
            static.Size = UDim2.new(1.24, 0, 1.24, 0)
            static.Position = UDim2.fromScale(-0.12, -0.12)
            static.Parent = self.mainFrame

            local accumulated = 0
            while accumulated < 2 do
                for _, v in pairs(skipStaticFrames) do
                    static.Image = "http://www.roblox.com/asset/?id=".. v
                    accumulated += rns.Heartbeat:Wait()
                end
                static:Destroy()
                break
            end
        end)

        rs.Sounds.Jumpscares.GUIBlinkFadeIn:Play()
        rs.Sounds.Jumpscares.GUIBlink:Play()
        repeat
            local decrease = math.random(3, 6)
            if i % 2 == 0 then decrease = (decrease - 2) * -1 end

            local waitTime = math.random(150, 250) / 1000
            for _, v in self.mainFrame:GetDescendants() do
                if table.find(ignoreTable, v.Name) ~= nil then continue end
                if v:IsA("Frame") then
                    if v.BackgroundTransparency == 1 then continue end

                    if v.BackgroundTransparency <= 0.37 then v.BackgroundTransparency += 0.37
                    else ts:Create(v, TweenInfo.new(waitTime, Enum.EasingStyle.Elastic), { BackgroundTransparency = v.BackgroundTransparency / decrease }):Play() end

                elseif v:IsA("TextLabel") then
                    if v.TextTransparency == 1 then continue end

                    if v.TextTransparency <= 0.37 then v.TextTransparency += 0.37
                    else ts:Create(v, TweenInfo.new(waitTime, Enum.EasingStyle.Elastic), { TextTransparency = v.TextTransparency / decrease }):Play() end

                    if v.BackgroundTransparency ~= 1 then 
                        if v.BackgroundTransparency <= 0.37 then v.BackgroundTransparency += 0.37
                        else ts:Create(v, TweenInfo.new(waitTime, Enum.EasingStyle.Elastic), { BackgroundTransparency = v.BackgroundTransparency / decrease }):Play() end 
                    end

                elseif v:IsA("ImageLabel") then
                    if v.ImageTransparency == 1 then continue end

                    if v.ImageTransparency <= 0.37 then v.ImageTransparency += 0.37
                    else ts:Create(v, TweenInfo.new(waitTime, Enum.EasingStyle.Elastic), { ImageTransparency = v.ImageTransparency / decrease }):Play() end

                elseif v:IsA("UIStroke") then
                    if v.Transparency == 1 then continue end

                    if v.Transparency <= 0.37 then v.Transparency += 0.37
                    else ts:Create(v, TweenInfo.new(waitTime, Enum.EasingStyle.Elastic), { Transparency = v.Transparency / decrease }):Play() end

                end
            end

            i += 1
            task.wait(waitTime)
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
		ImageLabel.ImageTransparency = 0.44
        ImageLabel.ZIndex = 2
		ImageLabel.Visible = true
		ImageLabel.Size = UDim2.new(1.24, 0, 1.24, 0)
		ImageLabel.Parent = clone

        local static = Instance.new("ImageLabel")
        static.BackgroundTransparency = 1
        static.ImageTransparency = 0.78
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

        if self.mainFrame.Parent.Name == "JumpskarGUI" then
            StaticEvents.GUIBlink(self)

            Lighting.ErrorColorCorrection.Enabled = true

            if math.random() <= 0.6 then
                Lighting.ErrorColorCorrection.Contrast = 100

                task.spawn(function()
                    local stop = math.random(1, 7)
                    local i = 0 repeat
                        if Lighting.ErrorColorCorrection.Contrast == 100 then 
                            Lighting.ErrorColorCorrection.Contrast = 0
                        else Lighting.ErrorColorCorrection.Contrast = 100 end

                        task.wait(math.random(400, 1200) / 1000)

                        i += 1
                    until i == stop

                    Lighting.ErrorColorCorrection.Contrast = 0
                end)
            end

            Lighting.ErrorColorCorrection.Saturation = -0.2
            ts:Create(Lighting.ErrorColorCorrection, TweenInfo.new(2, Enum.EasingStyle.Elastic), { Saturation = -1 }):Play()

            task.delay(6, function()
                ts:Create(Lighting.ErrorColorCorrection, TweenInfo.new(6, Enum.EasingStyle.Elastic), { Saturation = 0 }):Play()
                task.wait(6)

                Lighting.ErrorColorCorrection.Enabled = false
            end)
        end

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
        ImageLabel.BackgroundTransparency = 1
        ImageLabel.ImageTransparency = 0.54

		ImageLabel.Visible = true
		ImageLabel.Size = UDim2.new(1.48, 0, 0.057, 0)
		ImageLabel.Parent = self.mainFrame

        ImageLabel.Name = "StaticTrail"

        local illusion = Instance.new("ImageLabel", ImageLabel)
        illusion.Image = "rbxassetid://18499719957"
        illusion.BackgroundTransparency = 1
        illusion.ImageTransparency = 0.97

        illusion.ImageColor3 = Color3.new(0.39, 0.39, 0.39)

        illusion.Visible = true
        illusion.Size = UDim2.fromScale(1, 1.08)

        illusion.Position = UDim2.fromScale(0, -0.04)

        illusion.Name = "FunnyIllusion"

        local anotherStatic = Instance.new("ImageLabel", ImageLabel)
        anotherStatic.Image = "http://www.roblox.com/asset/?id=".. staticFrames[1]
        anotherStatic.BackgroundTransparency = 1
        anotherStatic.ImageTransparency = 0.78

        anotherStatic.Visible = true
        anotherStatic.Size = UDim2.fromScale(1, 1.4)

        anotherStatic.Position = UDim2.fromScale(0, -0.2)

        anotherStatic.Name = "FunnyIllusion"
        
        local colors = table.create(3)
        for i, _ in colors do colors[i] = math.random(120, 255) end

        local gradient = Instance.new("UIGradient", ImageLabel)
        gradient.Rotation = math.random(76, 287)
        gradient.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, Color3.fromRGB(colors[1], colors[1], colors[1])),
            ColorSequenceKeypoint.new(math.random(17, 70) / 100, Color3.fromRGB(colors[2], colors[2], colors[3])),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(colors[3], colors[3], colors[3]))
        }

        gradient.Transparency = NumberSequence.new{
            NumberSequenceKeypoint.new(0, math.random(20, 84) / 100),
            NumberSequenceKeypoint.new(math.random(7, 46) / 100, math.random(20, 84) / 100),
            NumberSequenceKeypoint.new(math.random(47, 80) / 100, math.random(20, 84) / 100),
            NumberSequenceKeypoint.new(1, math.random(20, 84) / 100)
        }

        ImageLabel.Position = UDim2.new(-0.24, 0, 0, 0)

        local tween = ts:Create(ImageLabel, TweenInfo.new(7, Enum.EasingStyle.Linear), { Position = UDim2.new(-0.24, 0, 1, 0) })
        task.spawn(function()
            local inAnimation = false

            local accumulated = 0
            while accumulated < 11 do
                if inAnimation then
                    for _, v in pairs(skipStaticFrames) do
                        ImageLabel.Image = "http://www.roblox.com/asset/?id=".. v
                        accumulated += rns.Heartbeat:Wait()
                    end
                else
                    for _, v in pairs(staticFrames) do
                        ImageLabel.Image = "http://www.roblox.com/asset/?id=".. v
                        anotherStatic.Image = "http://www.roblox.com/asset/?id=".. v
                        accumulated += rns.Heartbeat:Wait()
                    end
                end

                if math.random() <= .02 and not inAnimation then
                    task.spawn(function()
                        inAnimation = true

                        if math.random() <= .3 then
                            local origPos, origSize = ImageLabel.Position, ImageLabel.Size
                            tween:Pause()

                            local stop = math.random(1, 3)
                            local i = 0 repeat
                                ts:Create(ImageLabel, TweenInfo.new(0.27, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(origSize.X.Scale, origSize.Y.Scale / 100) }):Play()
                                task.delay(0.27, function() ImageLabel.ImageTransparency = 1 end)

                                task.wait(math.random(450, 840) / 1000)

                                ImageLabel.ImageTransparency = 0.78

                                ts:Create(ImageLabel, TweenInfo.new(0.27, Enum.EasingStyle.Linear), { Size = origSize }):Play()
                                ImageLabel.Position = origPos + UDim2.fromScale(0, math.random(-20, -4))

                                task.spawn(function()
                                    local recPos = ImageLabel.Position
                                    for ii = 0, 1, 0.01 do
                                        local goal = recPos + UDim2.fromScale(0, (ImageLabel.Position.Y.Scale - origPos.Y.Scale))
                                        local newCF = ImageLabel.Position:Lerp(goal, ii)
                                        ImageLabel.Position = newCF
                                        
                                        rns.RenderStepped:Wait()
                                    end
                                end)

                                task.wait(math.random(1001, 1500) / 1000)

                                i += 1
                            until i == stop

                            ImageLabel.Position, ImageLabel.Size = origPos, origSize

                            inAnimation = false
                            tween:Play()
                        else
                            local origPos, origSize = ImageLabel.Position, ImageLabel.Size
                            tween:Pause()
    
                            illusion.Rotation = math.random(174, 194)
    
                            local stop = math.random(1, 11)
                            local i = 0 repeat
                                local waitTime = math.random(100, 250) / 1000

                                ImageLabel.Position = origPos + UDim2.fromScale(0, math.random(-20, 20) / 100)

                                ts:Create(ImageLabel, TweenInfo.new(waitTime, Enum.EasingStyle.Bounce), { Size = origSize + UDim2.fromScale(0, math.random(-20, 20) / 100) }):Play()
    
                                i += 1
                                task.wait(waitTime)
                            until i == stop
    
                            ImageLabel.Position = origPos
                            ImageLabel.Size = origSize
    
                            illusion.Rotation = 0
    
                            inAnimation = false
                            tween:Play()
                        end
                    end)
                end

                if ImageLabel.Position.Y.Scale > 0.75 and not inAnimation then
                    if self.mainFrame:FindFirstChild("SkipStatic") == nil then
                        local static = Instance.new("ImageLabel")
                        static.BackgroundTransparency = 1
                        static.ImageTransparency = 0.94
                        static.ZIndex = 1
                        static.Visible = true
                        static.Size = UDim2.new(1.24, 0, 0.24, 0)
                        static.Parent = self.mainFrame
    
                        static.Name = "SkipStatic"
                        static.Position = UDim2.new(-0.12, 0, 0.94, 0)
                
                        task.spawn(function()
                            local accumulatedSt = 0
                            while accumulatedSt < 3 do
                                for _, v in pairs(skipStaticFrames) do
                                    static.Image = "http://www.roblox.com/asset/?id=".. v
                                    accumulatedSt += rns.Heartbeat:Wait()
                                end
                            end
                            if static ~= nil then static:Destroy() end
                        end)
                    end
                end
            end
        end)

        tween:Play()
        tween.Completed:Once(function()
            ImageLabel:Destroy()

            if self.mainFrame:FindFirstChild("SkipStatic") then self.mainFrame.SkipStatic:Destroy() end
        end)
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

    local sillyMessages = {
        "WHY DO YOU MAKE ME SUFFER",
        "PLEASE I WANT TO LIVE, HELP",
        "IT BURNS IT BURNS IT BURNS",
        "PLEASE PLEASE PLEASE PLEASE",
        "I BEG YOU TO HELP ME, PLEASE",
        "WHY YOU ARE NOT DOING ANYTHING",
        "PLEASE, I BEG YOU, PLEASE"
    }

    local evenSillierMessages = {
        "I CANT FEEL MY LIMBS",
        "I CANT SEE THE WORLD",
        "I CANT FEEL THE WORLD",
        "YOU CANT FEEL MY PAIN",
        "YOU ARE NOT MAKING THIS EASIER",
        "AAAAAAAAAAAAAAAAAAAAA",
        "GOD THIS IS SO PAINFUL",
        "WHY DID YOU ABANDON ME?"
    }

    StaticEvents.ERROR = function(self): ()
        table.insert(self.currentEvents, "ERROR")
        if self.mainFrame.Parent:FindFirstChild("Thanks.") then return end

        local errorGUI: Frame = self.mainFrame.Parent.ERROR
        if errorGUI.Visible == true then return end

        errorGUI.Visible = true

        self.mainFrame.Visible = false

        rs.Sounds.Jumpscares.ITBURNS:Play()

        task.spawn(function()
            local lastNon = 0
            local accumulated = 0

            local debounce = false

            task.spawn(function()
                local jumpskarGui = Players.LocalPlayer.PlayerGui.JumpskarGUI
                if jumpskarGui.StaticComesHere:FindFirstChild("SillyStatic") then
                    jumpskarGui.StaticComesHere.SillyStatic:Destroy() end
    
                local static = Instance.new("ImageLabel")
                static.BackgroundTransparency = 1
                static.ImageTransparency = 0.47
                static.ZIndex = 1
                static.Visible = true
                static.Size = UDim2.new(1.24, 0, 1.24, 0)
                static.Position = UDim2.fromScale(-0.12, -0.12)
                static.Parent = jumpskarGui.StaticComesHere
    
                static.Name = "SillyStatic"
                
                rs.Sounds.Death.OhNahStatic.Volume = 0.4
                rs.Sounds.Death.OhNahStatic:Play()

                while accumulated < 25 do
                    for _, v in pairs(staticFrames) do
                        static.Image = "http://www.roblox.com/asset/?id=".. v
                        rns.Heartbeat:Wait()
                    end
                end

                ts:Create(rs.Sounds.Death.OhNahStatic, TweenInfo.new(2, Enum.EasingStyle.Circular), { Volume = 0 }):Play()
                task.delay(2, function()
                    rs.Sounds.Death.OhNahStatic:Stop()
                    rs.Sounds.Death.OhNahStatic.Volume = 1.2
                end)

                static:Destroy()
            end)

            local sillyConnect = nil
            sillyConnect = UserInputService.InputBegan:Connect(function(_, chat)
                if chat then return end

                if not debounce then
                    debounce = true
                    task.delay(0.14, function() debounce = false end)

                    local textLabel = Instance.new("TextLabel", Players.LocalPlayer.PlayerGui.JumpskarGUI.StaticComesHere)

                    textLabel.BackgroundTransparency = 1
                    textLabel.TextScaled = true

                    textLabel.Name = "PLEASE"

                    textLabel.Size = UDim2.fromScale(0.34, 0.08)
                    textLabel.Position = UDim2.fromScale(math.random(-6, 74) / 100, math.random(0, 80) / 100)
                    textLabel.Rotation = math.random(-8, 8)

                    textLabel.TextColor3 = Color3.fromRGB(140, 0, 0)

                    local labelText = sillyMessages[math.random(1, #sillyMessages)]
                    local ef = sillyEffect.new(labelText, textLabel, 0.06, evenSillierMessages)

                    ef:Play()

                    task.spawn(function()
                        local ogPos = textLabel.Position
                        while accumulated < 25 do
                            textLabel.Position = UDim2.fromScale(ogPos.X.Scale + math.random(-4, 4) / 100, ogPos.Y.Scale + math.random(-4, 4) / 100)
                            task.wait(math.random(70, 180) / 1000)
                        end

                        ef:Stop()
                        textLabel:Destroy()
                    end)
                end
            end)

            local connection = nil
            connection = rns.Heartbeat:Connect(function(deltaTime)
                accumulated += deltaTime
                errorGUI.ENDIT.Text = "[> ".. string.format("%.2f", tostring(math.clamp(25 - accumulated, 0, 25))).. " <]"

                if math.floor(accumulated) ~= lastNon then
                    lastNon = math.floor(accumulated)
                    rs.Sounds.Jumpscares.HURRYUP:Play()
                end

                if accumulated > 25 then
                    sillyConnect:Disconnect()
                    connection:Disconnect() 

                    errorGUI.ENDIT.Text = "WHY?"

                    errorGUI["[PLEASE]"]:Destroy()
                    errorGUI.LIE:Destroy()

                    errorGUI.ITBURNS.Visible = false
                    errorGUI.ITBURNS.Position = UDim2.new(0, 0, 0.4, 0)
                    task.wait(2)

                    local vertPanicEffect = errorGUI.Parent.Parent.PanicEffect.PanicEffectVerticalShoot
                    local horzPanicEffect = errorGUI.Parent.Parent.PanicEffect.PanicEffectHorizontalShoot
            
                    vertPanicEffect.ImageTransparency = 0
                    horzPanicEffect.ImageTransparency = 0
            
                    task.delay(18, function()
                        ts:Create(vertPanicEffect, TweenInfo.new(6, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                        ts:Create(horzPanicEffect, TweenInfo.new(6, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
                    end)

                    errorGUI.ITBURNS.Visible = true

                    errorGUI.ITBURNS.Text = "[YOU CAN'T EVEN IMAGINE HOW IT HURTS]"
                    rs.Sounds.Injuries.Heartbeat:Play()

                    local _ctask = require(Players.LocalPlayer.Character.MovementClient.CameraManager).new(-4, 9999, TweenInfo.new(0.4, Enum.EasingStyle.Exponential))
                    _ctask:Play()

                    task.wait(2.7)

                    rs.Sounds.Jumpscares.HURRYUP:Play()

                    errorGUI.ITBURNS.Text = "[I WOULD LOVE TO SEE WORLD ONCE AGAIN]"
                    _ctask:AdjustChange(-8)

                    task.wait(2.7)

                    rs.Sounds.Jumpscares.HURRYUP:Play()

                    errorGUI.ITBURNS.Text = "[BUT I HAVE NO EYES. AND IT IS SO DARK]"
                    _ctask:AdjustChange(-12)

                    task.wait(2.7)

                    rs.Sounds.Jumpscares.HURRYUP:Play()

                    errorGUI.ITBURNS.Text = "[AND BEFORE I LEAVE FOR ETERNITY...]"
                    _ctask:AdjustChange(-16)

                    task.wait(2.7)

                    rs.Sounds.Jumpscares.HURRYUP:Play()

                    errorGUI.ITBURNS.Text = ""
                    errorGUI.ENDIT:Destroy()

                    task.wait(2.7)

                    errorGUI.ITBURNS.Text = "[REMEMBER THAT YOU CAN TRUST NO ONE]"
                    rs.Sounds.Jumpscares.Thanks:Play()

                    task.wait(0.7)

                    errorGUI.Visible = false
                    errorGUI.Name = "Thanks."

                    rs.Sounds.Injuries.Heartbeat:Stop()

                    self.mainFrame.Visible = true

                    _ctask:ModifyTweenInfo(TweenInfo.new(14, Enum.EasingStyle.Exponential))
                    _ctask:Stop()

                    StaticEvents.Blackout(self)
                    table.remove(self.currentEvents, table.find(self.currentEvents, "ERROR"))
                end
            end)
        end)
    end
end

local StaticActions = {} do
    StaticActions.__index = StaticActions

    function StaticActions.new(intensity: number, lifetime: number, mainFrame: Frame, chanceTable: {}, info: {}): StaticProto
        if not rns:IsClient() then warn("Nuh-uh, no server!") return end

        local self = setmetatable({}, StaticActions)

        self.intensity = intensity or 0.4
        self.lifetime = lifetime or 20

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