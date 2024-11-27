local AnimationInstance = {}
AnimationInstance.__index = AnimationInstance

local _ = require(game.ReplicatedStorage.TheGreatHandler)
local service = _.RegisterService("Animations")

AnimationInstance.AnimationEvents = {
    None = 0,
    Stopped = 1,
    Ended = 2,
    Keyframe = 3
}

export type AnimationProto = {
    animationdId: string,
    runEvent: number,

    speed: number,

    currentEvent: RBXScriptConnection,
    currentKeyEvent: RBXScriptConnection,
    
    targetKeyframe: string,

    animator: Animator,
    executor: string,

    animInstance: Animation,
    animTrack: AnimationTrack,

    looped: boolean,
    eventCallbackLoop: boolean,
    pauseOnTrigger: boolean,

    responseEvent: string,
}

local animationEvents = {
    [0] = function(self)
		self.animTrack.Stopped:Once(function()
            if self.animInstance and not self.looped then
                if self.responseEvent then service:FirePromiseAuto(self.executor, self.responseEvent) end
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end
		end)
	end,
	[1] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Stopped:Connect(function()
            if self.responseEvent then service:FirePromiseAuto(self.executor, self.responseEvent) end
            if self.animInstance and not self.looped then
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end

            if not self.eventCallbackLoop then self.currentKeyEvent:Disconnect() end
        end)
	end,
	[2] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Ended:Connect(function()
            if self.responseEvent then service:FirePromiseAuto(self.executor, self.responseEvent) end
            if self.animInstance and not self.looped then
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end

            if not self.eventCallbackLoop then self.currentKeyEvent:Disconnect() end
        end)
	end,
	[3] = function(self)
		if self.currentKeyEvent then self.currentKeyEvent:Disconnect() end
		self.currentKeyEvent = self.animTrack.KeyframeReached:Connect(function(keyframeName)
			if keyframeName ~= self.targetKeyframe then return end
			if self.responseEvent then service:FirePromiseAuto(self.executor, self.responseEvent, keyframeName) end

            if self.pauseOnTrigger then self.animTrack:AdjustSpeed(0) end
            if not self.eventCallbackLoop then self.currentKeyEvent:Disconnect() end
		end)
	end
}

function AnimationInstance.new(animationId: string, executor: "Server", animator: Animator, info: {}): AnimationProto
    local self = setmetatable({
        animationdId = animationId,
        animator = animator,

        speed = info.speed or 1,

        runEvent = info.eventCallback or 0,
        targetKeyframe = info.targetKeyframe or "None",

        looped = info.looped or false,
        eventCallbackLoop = info.eventCallbackLoop or false,

        pauseOnTrigger = info.pauseOnTrigger or false,

        responseEvent = info.responseEvent or nil,
        callbackEvent = info.callbackEvent or nil,

        animInstance = Instance.new("Animation"),

        executor = executor
	}, AnimationInstance)
	
    self.animInstance.AnimationId = self.animationdId
    self.animTrack = self.animator:LoadAnimation(self.animInstance)
    self.animTrack.Looped = self.looped
    self.animTrack.Priority = Enum.AnimationPriority.Action or info.priority

	return self
end

function AnimationInstance:Play(transitionTime, startFromTheEnd: false): ()
    if startFromTheEnd then self.animTrack.TimePosition = self.animTrack.Length - .001 end

    self.animTrack:Play(transitionTime)
    self.animTrack:AdjustSpeed(self.speed)

    animationEvents[self.runEvent](self)
end

function AnimationInstance:Stop(transitionTime): ()
    self.animTrack:Stop(transitionTime)

    if self.currentEvent then self.currentEvent:Disconnect() end
    if self.currentKeyEvent then self.currentKeyEvent:Disconnect() end

    if self.responseEvent then service:FirePromiseAuto(self.executor, self.responseEvent) end

    self.animTrack:Destroy()
    self.animInstance:Destroy()
end

function AnimationInstance:SubscribeOnEvent(event: number, targetKeyframe: string, pauseOnTrigger: boolean): ()
    if self.currentEvent ~= nil then self.currentEvent:Disconnect() end
    if self.currentKeyEvent ~= nil then self.currentKeyEvent:Disconnect() end

    self.pauseOnTrigger = pauseOnTrigger

    if targetKeyframe ~= nil then self.targetKeyframe = targetKeyframe end
    animationEvents[event](self)
end

function AnimationInstance:Pause(): () self.animTrack:AdjustSpeed(0) end
function AnimationInstance:Resume(speed): () self.animTrack:AdjustSpeed(speed) end

function AnimationInstance:ChangeSpeed(speed): () self.animTrack:AdjustSpeed(speed) end

function AnimationInstance:EditLoop(looped: boolean): () self.looped = looped end
function AnimationInstance:EditCallbackLoop(looped: boolean): () self.eventCallbackLoop = looped end

service:Init(AnimationInstance)
return AnimationInstance