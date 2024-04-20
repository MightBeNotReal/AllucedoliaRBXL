local textWriter = require(game:GetService("ReplicatedStorage").TextGlitchEffect)
local motivations = {
    [1] = "Your work today is our future tomorrow!",
    [2] = "Work in Empress's name, make her proud!",
    [3] = "Your hard work guarantees Syndicate's downfall.",
    [4] = "NSRA guarantees psychological safety for you.",
    [5] = "She loves you. Stand proud for your work!",
    [6] = "New researching frontier: Nova Prime!",
    [7] = '"One day, we all will face the stars."',
    [8] = "Let's Work! Let's Research! Let's Explore!",
    [9] = "Your work makes work for them on Nova Zeta easier.",
    [10] = "We can do it! For Her name, and for the Empire!",
    [11] = "Miles of hell to Zeta. Work where you're needed!",
    [12] = "Work for the good of the Empire!",
    [13] = "Enlist in the Empire's Space Navy!",
    [14] = "Sure! We will finish the job for the Empire!"
}

while task.wait(7) do
    local motivation = motivations[math.floor(math.random(4, 56) / 4)]

    if motivation == script.Parent.Text then continue end
    local text = textWriter.new(motivation, script.Parent, {
        TweenInfo = TweenInfo.new(3, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
        MaintainEndTextAfterGlitch = true
    })
    text:GlitchText("Suffix")
end