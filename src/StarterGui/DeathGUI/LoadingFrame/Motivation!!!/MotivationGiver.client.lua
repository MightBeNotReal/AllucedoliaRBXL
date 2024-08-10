local textWriter = require(game:GetService("ReplicatedStorage").TextGlitchEffect)
local TweenService = game:GetService("TweenService")
local motivations = {
    [1] = "Your work today is our future tomorrow!",
    [2] = "Work in Empress' name, make her proud!",
    [3] = "Your hard work guarantees Syndicate's downfall!",
    [4] = "NSRA guarantees psychological safety for you!",
    [5] = "She loves you. Stand proud for your work!",
    [6] = "New researching frontier: Nova Prime!",
    [7] = '"One day, we all will face the stars."',
    [8] = "Let's Work! Let's Research! Let's Explore!",
    [9] = "Your work makes work for them on Nova Zeta easier!",
    [10] = "We can do it! For Her name, and for the Empire!",
    [11] = "Miles of hell to Zeta. Work where you're needed!",
    [12] = "Work for the good of the Empire!",
    [13] = "Enlist in the Empire's Space Navy!",
    [14] = "Sure! We will finish the job for the Empire!"
}

local nopMotivation = {
    [1] = "Are you sure?..",
    [2] = "Everything you will see is snow.",
    [3] = "We wish you goodluck, you will need it.",
    [4] = "The End is Near. You can't outrun it.",
    [5] = "You are Expendable. Unvalued. Not important."
}

while task.wait(7) do
    local motivation = motivations[math.random(1, #motivations)]
    if math.random() <= .04 then
        motivation = nopMotivation[math.random(1, #nopMotivation)]
        TweenService:Create(script.Parent, TweenInfo.new(3, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { TextColor3 = Color3.fromRGB(140, 0, 0)} ):Play()
    else
        TweenService:Create(script.Parent, TweenInfo.new(3, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { TextColor3 = Color3.fromRGB(70, 95, 220)} ):Play()
    end

    if motivation == script.Parent.Text then continue end
    local text = textWriter.new(motivation, script.Parent, {
        TweenInfo = TweenInfo.new(3, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
        MaintainEndTextAfterGlitch = true
    })
    text:GlitchText("Suffix")
end