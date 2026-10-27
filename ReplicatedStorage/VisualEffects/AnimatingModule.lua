local rns = game:GetService("RunService")
local rs = game:GetService("ReplicatedStorage")
local sp = game:GetService("AnimationClipProvider")

local _list = require(rs.Animations)
local _audio = require(rs.AudioHandler)

local AnimationInstance = {}
AnimationInstance.__index = AnimationInstance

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

    targetKeyframe: string,
    keyframeSounds: {RBXScriptConnection},

    animator: Animator,

    animInstance: Animation,
    animTrack: AnimationTrack,

    looped: boolean,
    eventCallbackLoop: boolean,
    pauseOnTrigger: boolean,

    currentEvent: RBXScriptConnection,
    responseCallback: RBXScriptConnection,
}

local animationEvents = {
    [0] = function(self)
		self.animTrack.Stopped:Once(function()
            if self.animInstance and not self.looped then
                if self.responseCallback then self.responseCallback() end
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end

            table.remove(AnimationInstance.CachedInstances[self.animator], table.find(AnimationInstance.CachedInstances[self.animator], self))
		end)
	end,
	[1] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Stopped:Connect(function()
            if self.responseCallback then self.responseCallback() end
            if self.animInstance and not self.looped then
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end

            table.remove(AnimationInstance.CachedInstances[self.animator], table.find(AnimationInstance.CachedInstances[self.animator], self))
        end)
	end,
	[2] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Ended:Connect(function()
            if self.responseCallback then self.responseCallback() end
            if self.animInstance and not self.looped then
                self.animInstance:Destroy()
                self.animTrack:Destroy()
            end

            table.remove(AnimationInstance.CachedInstances[self.animator], table.find(AnimationInstance.CachedInstances[self.animator], self))
        end)
	end
}

AnimationInstance.CachedInstances = {}
function AnimationInstance.new(animationName: string, animator: Animator, info: {}): AnimationProto
    local self = setmetatable({
        animator = animator,

        speed = info.speed or 1,

        runEvent = info.eventCallback or 0,
        targetKeyframe = info.targetKeyframe or "None",
        keyframeSounds = {},

        priority = info.priority or Enum.AnimationPriority.Action,
        looped = info.looped or false,
        eventCallbackLoop = info.eventCallbackLoop or false,

        pauseOnTrigger = info.pauseOnTrigger or false,

        responseCallback = info.responseCallback,
        doNotTriggerSounds = info.doNotTriggerSounds or false,

        animInstance = _list.GetAnimationInstance(animationName),
	}, AnimationInstance)

    self.animationId = self.animInstance.AnimationId
    self.animTrack = self.animator:LoadAnimation(self.animInstance)
    self.animTrack.Looped = self.looped
    self.animTrack.Priority = self.priority

	return self
end

function AnimationInstance.GetAnimInstById(animator: Animator, animId: string): AnimationProto
    for _, v in ipairs(AnimationInstance.CachedInstances[animator]) do
        if v.animInstance.AnimationId == animId then return v end
    end
    return nil
end

function AnimationInstance:GetNextSoundKeyframeMarkers(): {}
    local markers: table = {}
	local ks: KeyframeSequence = sp:GetAnimationClipAsync(self.animationId)

	local function recurse(parent: Instance): ()
		for _, child in pairs(parent:GetChildren()) do
			if (child:IsA("KeyframeMarker")) then
				table.insert(markers, child)
			end
			if (#child:GetChildren() > 0) then
				recurse(child)
			end
		end
	end

	recurse(ks)
	return markers
end

function AnimationInstance:Play(transitionTime, timePosition, startFromTheEnd): ()
    if startFromTheEnd then
        self.animTrack:Play(transitionTime, 1, self.speed)
    else self.animTrack:Play(transitionTime, 1, self.speed) end

    if rns:IsServer() and not self.doNotTriggerSounds then
        task.defer(function()
            for _, v in ipairs(self:GetNextSoundKeyframeMarkers()) do
                if string.sub(v.Name, 1, 5) == "sound" then
                    local soundName = v.Name:sub(7)
                    self.keyframeSounds[#self.keyframeSounds+1] = self.animTrack:GetMarkerReachedSignal(v.Name):Once(function(params)
                        print("Playing animation event ".. v.Name.. " with params ".. params)
                        local args = {}
                        for vv in params:gmatch("([^,]+)") do
                            table.insert(args, vv:match("^%s*(.-)%s*$"))
                        end

                        local playOn = self.animator:FindFirstAncestorOfClass("Model"):FindFirstChild(args[2])
                        local folders = args[1]:split(".")
                        local folder = nil
                        for _, vv in ipairs(folders) do
                            if not folder then folder = rs.Sounds[vv] else folder = folder[vv] end
                        end

                        _audio.playOnce(folder, soundName, playOn, args[3])
                    end)
                end
            end
        end)
    end

    if timePosition then self.animTrack.TimePosition = timePosition end
    animationEvents[self.runEvent](self)

    if not AnimationInstance.CachedInstances[self.animator] then AnimationInstance.CachedInstances[self.animator] = {} end
    table.insert(AnimationInstance.CachedInstances[self.animator], self)
end

function AnimationInstance:Stop(transitionTime, callback): ()
    self.animTrack:Stop(transitionTime)
    for _, v in ipairs(self.keyframeSounds) do v:Disconnect() end

    if self.responseCallback and callback then self.responseCallback() end
    if not callback and self.currentEvent then self.currentEvent:Disconnect() end

    self.animTrack:Destroy()
    self.animInstance:Destroy()

    table.remove(AnimationInstance.CachedInstances[self.animator], table.find(AnimationInstance.CachedInstances[self.animator], self))
end

function AnimationInstance:UpdateResponse(event: number, responseCallback, pauseOnTrigger: boolean): ()
    self.pauseOnTrigger = pauseOnTrigger
    self.responseCallback = responseCallback

    animationEvents[event](self)
end

function AnimationInstance:Pause() self.animTrack:AdjustSpeed(0) end
function AnimationInstance:Resume(speed) self.animTrack:AdjustSpeed(speed) end

function AnimationInstance:ChangeSpeed(speed) self.animTrack:AdjustSpeed(speed) end

function AnimationInstance:EditLoop(looped: boolean) self.looped = looped end

return AnimationInstance