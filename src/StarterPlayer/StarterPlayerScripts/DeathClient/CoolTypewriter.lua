local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local TypewriterMoodData = {
    Evilness = 0,
    Annoyance = 0,
    Tiredness = 0,
    Goodness = 0.7
}

local _deathCause = require(script.Parent.DeathCauses)

local _typewrite = require(ReplicatedStorage.UIEffects.TypewriterEffects)
local sillyEffect = require(ReplicatedStorage.UIEffects.DistortedTextEffect)

local Moods = {
    ["ProbablyWoolfie"] = {
        InsultChance = 0,
        NoteChance = 0.8,
        PauseChance = 0,

        PauseMessages = { "NONE" },
        InsultMessages = { "NONE" },

        Suffix = ".",
        SuffixQ = "?",
        SuffixP = "..",

        TextColor = Color3.fromRGB(45, 75, 202),

        MessageSpeed = 1,
    },

    ["Normal"] = {
        InsultChance = 0,
        NoteChance = 0.34,
        PauseChance = 0.12,

        PauseMessages = { "Eh..", "Eh..", "Well..", "...", "...", "...", "Uh..", "Mhm.." },
        InsultMessages = { "NONE" },

        Suffix = ".",
        SuffixQ = "?",
        SuffixP = "...",

        TextColor = Color3.fromRGB(180, 180, 180),

        MessageSpeed = 1,
    },

    ["Annoyed"] = {
        InsultChance = 0.12,
        NoteChance = 0.2,
        PauseChance = 0.2,

        PauseMessages = { "..", "Buh..", "...", "...", "Mhm..", "Guh.." },
        InsultMessages = { "You annoy me so much.", "You are so annoying...", "You can't imagine how much it annoys me.", "When will you stop dying?" },

        Suffix = "..",
        SuffixQ = "?..",
        SuffixP = ".",

        TextColor = Color3.fromRGB(180, 70, 70),

        MessageSpeed = 1.2,
    },

    ["Mad"] = {
        InsultChance = 0.2,
        NoteChance = 0,
        PauseChance = 0,

        PauseMessages = { "NONE" },
        InsultMessages = { "ARE YOU THAT STUPID?!", "TRY BETTER NEXT TIME!", "DON'T YOU FEEL BAD?!", "YOU FAILED MISERABLY, JUST LIKE OTHERS." },

        Suffix = "!",
        SuffixQ = "?!",
        SuffixP = ".",

        TextColor = Color3.fromRGB(140, 0, 0),

        MessageSpeed = 0.67,
    },

    ["Tired"] = {
        InsultChance = 0.2,
        NoteChance = 0.12,
        PauseChance = 0.2,

        PauseMessages = { "This takes too much...", "Can you just leave?", "I don't want to...", "...", "..." },
        InsultMessages = { "Are you that stupid?", "Try better next time...", "Don't you feel bad?", "Fail one more time, just one more time..." },

        Suffix = "...",
        SuffixQ = "?",
        SuffixP = "...",

        TextColor = Color3.fromRGB(180, 180, 180),

        MessageSpeed = 1.4,
    }
}

local Actions = {}

Actions.GetMoodAllowance = function(mood: string, CauseOfDeath: string): boolean
    if table.find(_deathCause[CauseOfDeath].PossibleMoods, mood) then return true end
    return false
end

Actions.GetMood = function(CauseOfDeath: string): string
    if TypewriterMoodData.Goodness > 0.69 and Actions.GetMoodAllowance("ProbablyWoolfie", CauseOfDeath) then return "ProbablyWoolfie" end
    if TypewriterMoodData.Goodness > 0.47 and TypewriterMoodData.Tiredness < 0.4 then return "Normal" end
    if TypewriterMoodData.Evilness > 0.2 and Actions.GetMoodAllowance("Mad", CauseOfDeath) then return "Mad" end
    if TypewriterMoodData.Annoyance > 0.7 and Actions.GetMoodAllowance("Annoyed", CauseOfDeath) then return "Annoyed" end

    return "Tired"
end

Actions.ModifyData = function(data: string, value: number): ()
    TypewriterMoodData[data] = math.clamp(TypewriterMoodData[data] + value, 0, 1)
end

Actions.SetData = function(data: string, value: number): ()
    TypewriterMoodData[data] = math.clamp(value, 0, 1)
end

Actions.GetRandomKillPlayerData = function(player: Player): (Player, table)
    local attackerData = require(player.PlayerData)
    if #attackerData.Kills == 0 then return nil, nil end

    local poorSoul = attackerData.Kills[math.random(1, #attackerData.Kills)]
    local playerData = require(poorSoul.Target.PlayerData)

    return poorSoul.Target, playerData
end

Actions.FormatMessage = function(mood: string, message: string): string
    local formated = message

    local suffix = Moods[mood].Suffix
    local suffixQ = Moods[mood].SuffixQ
    local suffixP = Moods[mood].SuffixP
    
    if string.sub(message, #message - 2, #message) == "..."  then
        formated = string.reverse(string.gsub(string.reverse(formated), "...", suffixP, 1))
    elseif string.sub(message, #message, #message) == "?" then
        if math.random() <= 0.5 then formated = string.reverse(string.gsub(string.reverse(formated), "?", suffixQ, 1))
        else formated = string.reverse(string.gsub(string.reverse(formated), "?", string.reverse(suffixQ), 1)) end
    elseif string.sub(message, #message, #message) == "." then formated = string.reverse(string.gsub(string.reverse(formated), ".", suffix, 1)) end

    if string.find(message, "NAME") or string.find(message, "PRONOUN") then
        local player, data = Actions.GetRandomKillPlayerData(Players.LocalPlayer)
        if player == nil then
            formated = "How did you manage to kill no one.. But yet get blamed?.."
        else
            formated = string.gsub(formated, "NAME", player.DisplayName)
            formated = string.gsub(formated, "PRONOUN", data.Pronouns)
        end
    end

    if mood == "Mad" then formated = string.upper(formated) end
    return formated
end

Actions.PushMessage = function(text, mood): boolean
    local player = Players.LocalPlayer

    local deathGui = player.PlayerGui.DeathGUI
    local mainFrame = deathGui.MainFrame

    local typewriteLabel = mainFrame.TheCondemned

    TweenService:Create(typewriteLabel, TweenInfo.new(1.4, Enum.EasingStyle.Quint), { TextColor3 = Moods[mood].TextColor }):Play()
    local message = _typewrite.new(text, typewriteLabel, {
        TweenInfo = TweenInfo.new(#text * (Moods[mood].MessageSpeed / 4.8), Enum.EasingStyle.Linear, Enum.EasingDirection.In),
        MaintainEndTextAfterGlitch = true, Suffix = "|"
    })
    message:GlitchText("Suffix")

    task.delay(#text * (Moods[mood].MessageSpeed / 4.8), function() return true end)
end

Actions.Lerp = function(a, b, m)
	return a + (b - a) * m
end

Actions.PushShartingMessage = function(text, mood): ()
    local player = Players.LocalPlayer

    local deathGui = player.PlayerGui.DeathGUI
    local mainFrame = deathGui.MainFrame

    local typewriteLabel = mainFrame.TheCondemned
    local message = typewriteLabel:Clone()

    message.Parent = mainFrame

    message.Size = UDim2.fromScale(0.37, 0.24)
    message.Position = UDim2.fromScale(0.5, 0.4)

    message.Text = text
    message.TextColor3 = Moods[mood].TextColor

    task.spawn(function()
        if mood == "Mad" then
            local accumulated = 0
            while accumulated < 7 do
                message.Position = UDim2.fromScale(0.5 + math.random(-17, 17) / 1000, 0.4 + math.random(-17, 17) / 1000)
                for _ = 1, 2 do accumulated += RunService.RenderStepped:Wait() end
            end
        else
            local swayX, swayY = 0, 0
            local bobbleX, bobbleY = 0, 0
    
            local GUIPos = message.Position
    
            local accumulated = 0
            while accumulated < 7 do
                local dt = RunService.RenderStepped:Wait()
    
                local currentTime = tick()
                bobbleX = math.cos(currentTime * 4)
                bobbleY = math.abs(math.sin(currentTime * 4))
                
                swayX = Actions.Lerp(swayX, bobbleX * 450, dt * 1.4)
                swayY = Actions.Lerp(swayY, bobbleY * 240, dt * 0.85)
    
                message.Position = GUIPos + UDim2.fromOffset(swayX, swayY)
                accumulated += dt
            end
        end
    end)

    task.delay(5, function()
        TweenService:Create(message, TweenInfo.new(2, Enum.EasingStyle.Elastic), { TextTransparency = 1 }):Play()
        task.wait(2)

        message:Destroy()
    end)
end

Actions.NextMessage = function(mood: string): ()
    if mood == "Mad" then
        ReplicatedStorage.Sounds.Death.NextMessageMad:Play()
    elseif mood == "Annoyed" then
        ReplicatedStorage.Sounds.Death.NextMessageAnnoyed:Play()
    elseif mood == "Tired" then
        ReplicatedStorage.Sounds.Death.NextMessageTired:Play()
    else
        ReplicatedStorage.Sounds.Death.NextMessage:Play()
    end
end

local sillyMessages = {
    "Can you just listen?",
    "Stop...",
    "Just listen...",
    "I am trying to help...",
    "Can you stop?",
    "Stop.",
    "I won't ask twice",
    "Just stop...",
    "Are you not smart enough?",
    "Quit annoying me."
}

local evenSillierMessages = {
    "Are you stupid?",
    "Are you braindead?",
    "STOP. DOING THIS...",
    "Can you just STOP?",
    "STOP.",
    "STOP!",
    "HALT.",
    "Stop being annoying."
}

Actions.NextQuestionsCycle = function(player: Player, cycle: number): () --! Make this a pool based thing later
    local questionGUI = player.PlayerGui.DeathGUI.MainFrame.QUESTIONS
    if cycle == 2 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Are you aware of possible consequences?"'
        questionGUI.FirstAnswer.Text = "YES, I AM AWARE."
        questionGUI.SecondAnswer.Text = "NO, I FEEL SAFE."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect = nil
        questionGUI.FirstAnswer.MouseButton1Click:Once(function()
            connect:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.SecondAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 3)
        end)

        local counter = 0
        connect = questionGUI.SecondAnswer.MouseButton1Click:Connect(function()
            ReplicatedStorage.Sounds.Inventory.ClickSound:Play()

            counter += 1
            if counter == 11 then
                questionGUI.SecondAnswer.Text = "I AM NOT SURE."
            end
            if counter > 11 then
                questionGUI.SecondAnswer.Text = "I AM NOT SAFE."
                connect:Disconnect()
            end
        end)
    elseif cycle == 3 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Do you know what you have done?"'
        questionGUI.FirstAnswer.Text = "YES, I KNOW."
        questionGUI.SecondAnswer.Text = "NO, I DO NOT."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect1 = nil
        local connect2 = nil
        connect1 = questionGUI.FirstAnswer.MouseButton1Click:Once(function()
            connect2:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.SecondAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 4)
        end)
        connect2 = questionGUI.SecondAnswer.MouseButton1Click:Once(function()
            connect1:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.FirstAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.SecondAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.SecondAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.34)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 4)
        end)
    elseif cycle == 4 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Have you ever feared the consequences?"'
        questionGUI.FirstAnswer.Text = "YES, I FEAR THEM."
        questionGUI.SecondAnswer.Text = "NO, I AM SAFE."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect = nil
        questionGUI.FirstAnswer.MouseButton1Click:Once(function()
            connect:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.SecondAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 5)
        end)

        local counter = 0
        connect = questionGUI.SecondAnswer.MouseButton1Click:Connect(function()
            ReplicatedStorage.Sounds.Inventory.ClickSound:Play()

            counter += 1
            if counter == 11 then
                questionGUI.SecondAnswer.Text = "I AM NOT SURE."
            end
            if counter > 11 then
                questionGUI.SecondAnswer.Text = "I AM NOT SAFE."
                connect:Disconnect()
            end
        end)
    elseif cycle == 5 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Do you think people will forgive you?"'
        questionGUI.FirstAnswer.Text = "YES, I BELIEVE."
        questionGUI.SecondAnswer.Text = "NO, I DON'T DESERVE IT."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect1 = nil
        local connect2 = nil
        connect1 = questionGUI.FirstAnswer.MouseButton1Click:Once(function()
            connect2:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.SecondAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 6)
        end)
        connect2 = questionGUI.SecondAnswer.MouseButton1Click:Once(function()
            connect1:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.FirstAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.SecondAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.SecondAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.34)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 6)
        end)
    elseif cycle == 6 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Would you forgive yourself for your actions?"'
        questionGUI.FirstAnswer.Text = "YES, I CAN FORGIVE MYSELF."
        questionGUI.SecondAnswer.Text = "NO, I DON'T DESERVE IT."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect1 = nil
        local connect2 = nil
        connect1 = questionGUI.FirstAnswer.MouseButton1Click:Connect(function()
            if questionGUI.FirstAnswer.Text == "YES, I CAN FORGIVE MYSELF." then
                ReplicatedStorage.Sounds.Inventory.ClickSound:Play()
                questionGUI.FirstAnswer.Text = "NO, I DON'T DESERVE IT."
            else
                connect1:Disconnect()
                connect2:Disconnect()
                for _, vv in connects do vv:Disconnect() end

                questionGUI.MainCourse.Visible = false
                questionGUI.SecondAnswer.Visible = false
    
                questionGUI.Dividor.Visible = false
    
                repeat
                    questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                    task.wait()
                until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)
    
                ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()
    
                questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
                questionGUI.Scary.Visible = true 
    
                Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
                task.wait(7)
    
                Actions.NextQuestionsCycle(Players.LocalPlayer, 7)
            end
        end)
        connect2 = questionGUI.SecondAnswer.MouseButton1Click:Once(function()
            connect1:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.FirstAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.SecondAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.SecondAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.34)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(7)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 7)
        end)
    elseif cycle == 7 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)
       
        questionGUI.Scary.Visible = false
        questionGUI.Scary.BackgroundTransparency = 0

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(4)

        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
        ReplicatedStorage.Sounds.Death.ANSWER:Play()

        questionGUI.MainCourse.Visible = true
        questionGUI.Dividor.Visible = true

        questionGUI.FirstAnswer.Visible = true
        questionGUI.SecondAnswer.Visible = true

        questionGUI.Scary.Visible = false

        questionGUI.FirstAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)
        questionGUI.SecondAnswer.TextColor3 = Color3.fromRGB(60, 80, 190)

        questionGUI.MainCourse.Text = '"Are you sure about your choices?"'
        questionGUI.FirstAnswer.Text = "YES, I AM SURE."
        questionGUI.SecondAnswer.Text = "YES, I AM SURE."

        local connects = {}
        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
        end))
        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))
        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
        end))

        local connect1 = nil
        local connect2 = nil
        connect1 = questionGUI.FirstAnswer.MouseButton1Click:Once(function()
            connect2:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.SecondAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(3)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 8)
        end)
        connect2 = questionGUI.SecondAnswer.MouseButton1Click:Once(function()
            connect1:Disconnect()
            for _, vv in connects do vv:Disconnect() end

            questionGUI.MainCourse.Visible = false
            questionGUI.FirstAnswer.Visible = false

            questionGUI.Dividor.Visible = false

            repeat
                questionGUI.SecondAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                task.wait()
            until questionGUI.SecondAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.34)
            questionGUI.Scary.Visible = true 

            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
            task.wait(3)

            Actions.NextQuestionsCycle(Players.LocalPlayer, 8)
        end)
    elseif cycle == 8 then
        TweenService:Create(questionGUI.Scary, TweenInfo.new(2, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
        task.wait(4)

        questionGUI.FirstAnswer.Visible = false
        questionGUI.SecondAnswer.Visible = false

        task.wait(6)
        Actions.PushMessage("Wake up.", "Normal")

        ReplicatedStorage.Sounds.Death.DOYOUFEELGUILTYET:Stop()
        ReplicatedStorage.Sounds.Death.YOUKNOWWHATYOUDID:Stop()

        ReplicatedStorage.Sounds.Death.END:Play()
        task.wait(8)

        ReplicatedStorage.RemoteEvents.Death.DeathAnimationPlayed:FireServer()
    
        Actions.PushMessage("", "Normal")
    
        Players.LocalPlayer.PlayerGui.DeathGUI.Enabled = false
        Players.LocalPlayer.PlayerGui.DeathGUI.MainFrame.Visible = false
    end
end

Actions.Typewrite = function(mood: string, textPool: string): boolean
    local textProto = _deathCause[textPool]

    local startingMessage = textProto.PossibleStartingMessages[math.random(1, #textProto.PossibleStartingMessages)]
    local formatedStartingMessage = Actions.FormatMessage(mood, startingMessage)

    task.wait(math.random(2, 7))

    Actions.PushShartingMessage(formatedStartingMessage, mood)
    ReplicatedStorage.Sounds.Death.Screech:Play()

    task.wait(5)

    local clones = {}

    local typewritinTask = nil
    if TypewriterMoodData.Tiredness > 0.87 then
        mood = "Tired"
    end

    local sillyConnect = nil
    task.spawn(function()
        local player = Players.LocalPlayer

        local deathGui = player.PlayerGui.DeathGUI
        local mainFrame = deathGui.MainFrame
    
        local typewriteLabel = mainFrame.TheCondemned

        if mood == "Mad" then
            local accumulated = 0
            sillyConnect = RunService.RenderStepped:Connect(function(dt)
                accumulated += dt
                if accumulated > 0.07 then
                    accumulated = 0
                    typewriteLabel.Position = UDim2.fromScale(0.5 + math.random(-17, 17) / 1000, 0.58 + math.random(-17, 17) / 1000)
                end
            end)
        else
            local lastUpdate = 0
            local rate = .005

            local swayX, swayY = 0, 0
            local bobbleX, bobbleY = 0, 0
    
            sillyConnect = RunService.RenderStepped:Connect(function(dt)
                local now = os.clock()
                if now - lastUpdate >= rate then
                    lastUpdate = now
                    
                    if clones[4] then
                        clones[4]:Destroy()
                        table.remove(clones, 4)
                    end
                    
                    for _, clone in clones do
                        clone.ZIndex -= 1
                        clone.TextTransparency += 0.07
                    end
                    
                    local newClone = typewriteLabel:Clone()
                    newClone.TextTransparency = 0.42
                    newClone.Parent = typewriteLabel.Parent
                    newClone.Name = "Fade"
                    
                    table.insert(clones, 1, newClone)
                end

                local currentTime = tick()
                bobbleX = math.cos(currentTime * 4)
                bobbleY = math.abs(math.sin(currentTime * 4))
                
                swayX = Actions.Lerp(swayX, bobbleX * 450, dt * 0.12)
                swayY = Actions.Lerp(swayY, bobbleY * 120, dt * 0.12)
    
                typewriteLabel.Position = UDim2.fromScale(0.5, 0.58) + UDim2.fromOffset(swayX, swayY)
            end)
        end
    end)

    local otherSillyConnect = nil
    task.spawn(function()
        local lastNone = 0
        local timer = 0
        otherSillyConnect = RunService.RenderStepped:Connect(function(dt)
            timer += dt
            if math.floor(timer) ~= lastNone then
                ReplicatedStorage.Sounds.Death.THETIMEISGOING:Play()
                lastNone = math.floor(timer)
            end
        end)
    end)

    local debounce = false

    local funnyMessages = {}

    local anotherSillyConnect = nil
    anotherSillyConnect = UserInputService.InputBegan:Connect(function(_, gameProcessedEvent)
        if gameProcessedEvent then return end

        if not debounce and mood ~= "ProbablyWoolfie" then
            debounce = true
            task.delay(0.14, function() debounce = false end)

            local player = Players.LocalPlayer

            local deathGui = player.PlayerGui.DeathGUI
            local mainFrame = deathGui.MainFrame
        
            local typewriteLabel = mainFrame.TheCondemned

            Actions.ModifyData("Annoyance", 0.01)
            if TypewriterMoodData.Annoyance >= 0.7 and mood ~= "Annoyed" then
                task.cancel(typewritinTask)

                mood = "Annoyed"

                Actions.NextMessage(mood)
                Actions.PushMessage("Are you stupid?", "Annoyed")
                task.wait(math.random(2, 4))
                Actions.NextMessage(mood)
                Actions.PushMessage("I told you almost A HUNDRED TIMES...", "Annoyed")
                task.wait(math.random(2, 4))
                Actions.NextMessage(mood)
                Actions.PushMessage("TO JUST STOP.", "Annoyed")
                task.wait(math.random(2, 4))
                Actions.NextMessage(mood)
                Actions.PushMessage("Looks like you don't understand.", "Annoyed")
                task.wait(math.random(2, 4))
                Actions.NextMessage(mood)
                Actions.PushMessage("I wish you the worst possible thing.", "Annoyed")
                task.wait(math.random(2, 4))
                Actions.NextMessage(mood)
                Actions.PushMessage("NOW, WE GET BACK TO YOUR DEAL.", "Annoyed")
                task.wait(math.random(2, 4))

                typewriteLabel.Text = ""

                sillyConnect:Disconnect()
                otherSillyConnect:Disconnect()
                anotherSillyConnect:Disconnect()

                for _, v in pairs(clones) do v:Destroy() end
                local result = Actions.Typewrite("Annoyed", textPool)

                return result
            end

            local textLabel = Instance.new("TextLabel", typewriteLabel.Parent)

            textLabel.BackgroundTransparency = 1
            textLabel.TextScaled = true

            textLabel.Name = "STOP"

            textLabel.Size = UDim2.fromScale(0.34, 0.08)
            textLabel.Position = UDim2.fromScale(math.random(-6, 74) / 100, math.random(0, 80) / 100)
            textLabel.Rotation = math.random(-8, 8)

            textLabel.TextColor3 = Color3.fromRGB(140, 0, 0)

            local labelText = Actions.FormatMessage(mood, sillyMessages[math.random(1, #sillyMessages)])
            sillyEffect.new(labelText, textLabel, 0.08, evenSillierMessages):Play()

            local ogPos = textLabel.Position

            local connect = nil
            task.spawn(function()
                local accumulated = 0
                connect = RunService.Heartbeat:Connect(function(deltaTime)
                    accumulated += deltaTime
                    if accumulated > 0.12 then
                        accumulated = 0
                        textLabel.Position = UDim2.fromScale(ogPos.X.Scale + math.random(-17, 17) / 1000, ogPos.Y.Scale + math.random(-17, 17) / 1000)
                    end
                end)
            end)

            table.insert(funnyMessages, textLabel)
            task.delay(math.random(9, 16), function()
                textLabel:Destroy()
                connect:Disconnect()

                table.remove(funnyMessages, table.find(funnyMessages, textLabel))
            end)
        end
    end)

    if TypewriterMoodData.Tiredness > 0.87 then
        Actions.NextMessage(mood)
        Actions.PushMessage("Does it even matter anymore?..", "Tired")
        task.wait(math.random(2, 4))
        Actions.NextMessage(mood)
        Actions.PushMessage("I keep telling people about death.", "Tired")
        task.wait(math.random(2, 4))
        Actions.NextMessage(mood)
        Actions.PushMessage("But when will I get free from this?", "Tired")
        task.wait(math.random(2, 4))
        Actions.NextMessage(mood)
        Actions.PushMessage("I did nothing but suffered.", "Tired")
        task.wait(math.random(2, 4))
        Actions.NextMessage(mood)
        Actions.PushMessage("Oh, please.. give me eternal peace.", "Tired")
        task.wait(math.random(2, 4))
        Actions.NextMessage(mood)
        Actions.PushMessage("Anyway... Back to your thing...", "Tired")
        task.wait(math.random(2, 4))
    end

    typewritinTask = task.spawn(function()
        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
        for i, v in pairs(textProto.Texts) do
            if Moods[mood].PauseChance > math.random() and Moods[mood].PauseMessages[1] ~= "NONE" then
                ReplicatedStorage.Sounds.Death.PAUSE:Play()
                Actions.PushMessage(Moods[mood].PauseMessages[math.random(1, #Moods[mood].PauseMessages)], mood)
                task.wait(math.random(4, 7))
            end
    
            if Moods[mood].InsultChance > math.random() and Moods[mood].InsultMessages[1] ~= "NONE" then
                ReplicatedStorage.Sounds.Death.IHATEYOU:Play()
                Actions.PushMessage(Moods[mood].InsultMessages[math.random(1, #Moods[mood].InsultMessages)], mood)
                task.wait(math.random(4, 7))
            end
    
            if typeof(v) == "string" then
                if v == "[PAUSE]" then
                    local pauseMessage = Moods[mood].PauseMessages[math.random(1, #Moods[mood].PauseMessages)]
                    if pauseMessage == "NONE" then continue else
                        ReplicatedStorage.Sounds.Death.PAUSE:Play()
                        Actions.PushMessage(pauseMessage, mood)
                        task.wait(math.random(4, 7))
                    end
                end
    
                if i == #textProto.Texts - 1 then
                    if Moods[mood].NoteChance > math.random() and textProto.PossibleTips[1] ~= "NONE" then
                        ReplicatedStorage.Sounds.Death.IWILLHELPYOU:Play()
                        for _, vv in pairs(textProto.PossibleTips[math.random(1, #textProto.PossibleTips)]) do
                            Actions.PushMessage(Actions.FormatMessage(mood, vv), mood)
                            task.wait(math.random(2, 4))
                        end
                    end
    
                    if v ~= "[PAUSE]" then
                        Actions.NextMessage(mood)
                        Actions.PushMessage(Actions.FormatMessage(mood, v), mood)
                        task.wait(math.random(2, 4))
                    end

                    if textProto.Questioning and mood ~= "Mad" then
                        local player = Players.LocalPlayer

                        local deathGui = player.PlayerGui.DeathGUI
                        local mainFrame = deathGui.MainFrame

                        sillyConnect:Disconnect()
                        otherSillyConnect:Disconnect()
                        anotherSillyConnect:Disconnect()

                        local questionGUI = Players.LocalPlayer.PlayerGui.DeathGUI.MainFrame.QUESTIONS

                        ReplicatedStorage.Sounds.Death.DOYOUFEELGUILTYET:Play()
                        ReplicatedStorage.Sounds.Death.YOUKNOWWHATYOUDID:Play()

                        questionGUI.MainCourse.Text = '"Do you feel any guilt accompanied by your actions?"'
                        questionGUI.FirstAnswer.Text = "YES, I FEEL GUILT."
                        questionGUI.SecondAnswer.Text = "NO, I HAVE NONE."

                        local connects = {}
                        table.insert(connects, questionGUI.FirstAnswer.MouseEnter:Connect(function()
                            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
                        end))
                        table.insert(connects, questionGUI.SecondAnswer.MouseEnter:Connect(function()
                            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(140, 0, 0) }):Play()
                        end))
                        table.insert(connects, questionGUI.FirstAnswer.MouseLeave:Connect(function()
                            TweenService:Create(questionGUI.FirstAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
                        end))
                        table.insert(connects, questionGUI.SecondAnswer.MouseLeave:Connect(function()
                            TweenService:Create(questionGUI.SecondAnswer, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { TextColor3 = Color3.fromRGB(60, 80, 190) }):Play()
                        end))

                        Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = true
                        ReplicatedStorage.Sounds.Death.ANSWER:Play()

                        for _, vv in pairs(clones) do vv:Destroy() end
                        mainFrame.TheCondemned.Text = ""

                        local connect1 = nil
                        local connect2 = nil
                        connect1 = questionGUI.FirstAnswer.MouseButton1Click:Once(function()
                            connect2:Disconnect()
                            for _, vv in pairs(connects) do vv:Disconnect() end

                            questionGUI.MainCourse.Visible = false
                            questionGUI.SecondAnswer.Visible = false

                            questionGUI.Dividor.Visible = false

                            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

                            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.2)
                            questionGUI.Scary.Visible = true 
                            
                            repeat
                                questionGUI.FirstAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                                task.wait()
                            until questionGUI.FirstAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

                            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
                            task.wait(7)

                            Actions.NextQuestionsCycle(Players.LocalPlayer, 2)
                        end)
                        connect2 = questionGUI.SecondAnswer.MouseButton1Click:Once(function()
                            connect1:Disconnect()
                            for _, vv in pairs(connects) do vv:Disconnect() end

                            questionGUI.MainCourse.Visible = false
                            questionGUI.FirstAnswer.Visible = false

                            questionGUI.Dividor.Visible = false

                            ReplicatedStorage.Sounds.Death.CHOICESHAVEBEENMADE:Play()

                            questionGUI.Scary.Position = UDim2.fromScale(-0.2, 0.34)
                            questionGUI.Scary.Visible = true

                            repeat
                                questionGUI.SecondAnswer.TextColor3 = Color3.new(0.87, 0.87, 0.87)
                                task.wait()
                            until questionGUI.SecondAnswer.TextColor3 == Color3.new(0.87, 0.87, 0.87)

                            Players.LocalPlayer.PlayerGui.MouseGUI.Enabled = false
                            task.wait(7)

                            Actions.NextQuestionsCycle(Players.LocalPlayer, 2)
                        end)

                        questionGUI.Visible = true
                    end
                elseif i == #textProto.Texts then
                    if textProto.Questioning then continue end
                    if mood == "Mad" then
                        Actions.PushMessage(string.upper(v), mood)
                    else Actions.PushMessage(v, mood) end
    
                    otherSillyConnect:Disconnect()
                    sillyConnect:Disconnect()
                    anotherSillyConnect:Disconnect()
    
                    for _, vv in pairs(funnyMessages) do vv:Destroy() end
    
                    ReplicatedStorage.Sounds.Death.END:Play()
                    
                    task.wait(math.random(8, 16))
                else
                    if v ~= "[PAUSE]" then
                        Actions.NextMessage(mood)
                        Actions.PushMessage(Actions.FormatMessage(mood, v), mood)
                        task.wait(math.random(2, 4))
                    end
                end
            elseif typeof(v) == "table" then
                if v[mood] ~= nil then
                    Actions.NextMessage(mood)
                    Actions.PushMessage(v[mood], mood)
                    task.wait(math.random(2, 4))
                else
                    if v["InsultMinor"] ~= nil and v["InsultMajor"] ~= nil then
                        if mood == "Mad" then
                            if 0.78 >= math.random() then
                                if math.random() <= 0.5 then ReplicatedStorage.Sounds.Death.EerieA:Play() else
                                    ReplicatedStorage.Sounds.Death.EerieB:Play() end
    
                                Actions.PushMessage(Actions.FormatMessage("Mad", v["InsultMajor"][math.random(1, #v["InsultMajor"])]), mood)
    
                                ReplicatedStorage.Sounds.Death.EerieA:Stop()
                                ReplicatedStorage.Sounds.Death.EerieB:Stop()
    
                                ReplicatedStorage.Sounds.Death.IMAYBESORRY:Play()
    
                                task.wait(math.random(4, 7))
                            else
                                ReplicatedStorage.Sounds.Death.IHATEYOU:Play()
                                Actions.PushMessage(Actions.FormatMessage("Mad", v["InsultMinor"][math.random(1, #v["InsultMinor"])]), mood)
                                task.wait(math.random(4, 7))
                            end
                        else
                            if Moods[mood].InsultChance > math.random() then
                                ReplicatedStorage.Sounds.Death.IHATEYOU:Play()
                                Actions.PushMessage(v["InsultMinor"][math.random(1, #v["InsultMinor"])], mood)
                                task.wait(math.random(4, 7))
                            end
                        end
                    end
                end
            end
        end
    
        if not textProto.Questioning and mood ~= "Mad" then
            for _, v in pairs(clones) do v:Destroy() end
            ReplicatedStorage.RemoteEvents.Death.DeathAnimationPlayed:FireServer()
    
            Actions.PushMessage("", "Normal")
        
            Players.LocalPlayer.PlayerGui.DeathGUI.Enabled = false
            Players.LocalPlayer.PlayerGui.DeathGUI.MainFrame.Visible = false
        end
    end)
end

return Actions