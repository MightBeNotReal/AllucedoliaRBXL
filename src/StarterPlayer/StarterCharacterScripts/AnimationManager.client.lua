local ReplicatedStorage = game:GetService("ReplicatedStorage")

local _animate = require(ReplicatedStorage.AnimatingModule)

local storedAnimationsProtos = {}

local animating = ReplicatedStorage.RemoteEvents.Animating
animating.new.OnClientEvent:Connect(function(taskId, animationId, animator, info)
    storedAnimationsProtos[taskId] = _animate.new(animationId, animator, info)
end)

animating.Play.OnClientEvent:Connect(function(taskId, transition, reverse: false)
    if storedAnimationsProtos[taskId] == nil then return end
    storedAnimationsProtos[taskId]:Play(transition, reverse)
end)

animating.Stop.OnClientEvent:Connect(function(taskId, transition)
    if storedAnimationsProtos[taskId] == nil then return end
    storedAnimationsProtos[taskId]:Stop(transition)
end)

animating.SubscribeOnEvent.OnClientEvent:Connect(function(taskId, event, targetKeyframe: "None", pauseOnTrigger: false)
    if storedAnimationsProtos[taskId] == nil then return end 
    storedAnimationsProtos[taskId]:SubscribeOnEvent(event, targetKeyframe, pauseOnTrigger)
end)

animating.Resume.OnClientEvent:Connect(function(taskId, speed)
    if storedAnimationsProtos[taskId] == nil then return end 
    storedAnimationsProtos[taskId]:Resume(speed)
end)

animating.Pause.OnClientEvent:Connect(function(taskId)
    if storedAnimationsProtos[taskId] == nil then return end 
    storedAnimationsProtos[taskId]:Pause()
end)