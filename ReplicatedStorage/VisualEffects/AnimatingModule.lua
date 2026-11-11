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
    preserveCFrame: boolean,
    endTransitionTime: number,

    currentEvent: RBXScriptConnection,
    responseCallback: RBXScriptConnection,
}

local function removeCached(self)
    local list = AnimationInstance.CachedInstances[self.animator]
    local idx = list and table.find(list, self)
    if idx then table.remove(list, idx) end
end

local animationEvents = {
    [0] = function(self)
        self.animTrack.Stopped:Once(function()
            if self.animInstance and not self.looped then
                if self.responseCallback then self.responseCallback() end
                self:DestroyTracks()
            end

            removeCached(self)
        end)
    end,
    [1] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Stopped:Connect(function()
            if self.responseCallback then self.responseCallback() end
            if self.animInstance and not self.looped then
                self:DestroyTracks()
            end

            removeCached(self)
        end)
    end,
    [2] = function(self)
        if self.currentEvent then self.currentEvent:Disconnect() end
        self.currentEvent = self.animTrack.Ended:Connect(function()
            if self.responseCallback then self.responseCallback() end
            if self.animInstance and not self.looped then
                self:DestroyTracks()
            end

            removeCached(self)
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

        preserveCFrame = info.preserveCFrame or false,
        endTransitionTime = info.endTransitionTime or 0.1,

        responseCallback = info.responseCallback,
        doNotTriggerSounds = info.doNotTriggerSounds or false,

        animInstance = _list.GetAnimationInstance(animationName),
    }, AnimationInstance)

    self.animationId = self.animInstance.AnimationId
    self.animTrack = self.animator:LoadAnimation(self.animInstance)
    self.animTrack.Looped = self.looped
    self.animTrack.Priority = self.priority

    if self.preserveCFrame then self:GetCharacterParts() end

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

local ATTR_ANIM = "PreserveAnimId"
local ATTR_TORSO = "PreserveTorsoCF"
local ATTR_START = "PreserveStartCF"
local ATTR_FADE = "PreserveFadeTime"
local ATTR_ELAPSED = "PreserveElapsed"
local PRESERVE_ATTRS = {ATTR_ANIM, ATTR_TORSO, ATTR_START, ATTR_FADE, ATTR_ELAPSED}

local activePreserves = setmetatable({}, {__mode = "k"})
local playingPreserves = setmetatable({}, {__mode = "k"})

function AnimationInstance:GetCharacterParts(): ()
    local model = self.animator:FindFirstAncestorOfClass("Model")
    local hrp = model and model:FindFirstChild("HumanoidRootPart")
    local torso = model and model:FindFirstChild("Torso")
    local rootJoint = hrp and hrp:FindFirstChild("RootJoint")

    if not (hrp and torso and rootJoint) then
        warn("preserveCFrame needs an R6 character (HumanoidRootPart, Torso, RootJoint); disabled for this animation")
        self.preserveCFrame = false
        return
    end

    self.hrp, self.torso, self.rootJoint = hrp, torso, rootJoint
end

function AnimationInstance:SetHRP(cf: CFrame): ()
    local p = cf.Position
    self.hrp.CFrame = CFrame.new(p.X, self.hrp.Position.Y, p.Z) * cf.Rotation
end

function AnimationInstance:ComputeFinalHRP(torsoCF: CFrame): CFrame
    local c0, c1 = self.rootJoint.C0, self.rootJoint.C1

    local _, yaw = (torsoCF * c1 * c0:Inverse()):ToOrientation()
    local rot = CFrame.Angles(0, yaw, 0)

    local torsoOffset = c0 * c1:Inverse()
    local p = torsoCF.Position - rot * torsoOffset.Position

    return CFrame.new(p) * rot
end

function AnimationInstance:SnapshotPreserve(fadeTime: number): ()
    if self.preserving or self.hrp:GetAttribute(ATTR_ANIM) then return end
    playingPreserves[self] = nil

    self.hrp:SetAttribute(ATTR_ANIM, self.animationId)
    self.hrp:SetAttribute(ATTR_TORSO, self.torso.CFrame)
    self.hrp:SetAttribute(ATTR_START, self.hrp.CFrame)
    self.hrp:SetAttribute(ATTR_FADE, math.max(fadeTime, 0))
    self.hrp:SetAttribute(ATTR_ELAPSED, 0)

    self.preserving = true
    activePreserves[self.hrp] = self
end

function AnimationInstance:FinishPreserve(): ()
    self.preserving = false

    if self.destroyPending then
        self.destroyPending = false
        self:DestroyTracks()
    end
end

function AnimationInstance:StepPreserve(dt: number): ()
    local hrp = self.hrp

    if not (hrp.Parent and hrp:GetAttribute(ATTR_ANIM)) then
        activePreserves[hrp] = nil
        self:FinishPreserve()
        return
    end

    local fade = hrp:GetAttribute(ATTR_FADE)
    local elapsed = hrp:GetAttribute(ATTR_ELAPSED)
    local finalHRP = self:ComputeFinalHRP(hrp:GetAttribute(ATTR_TORSO))

    if elapsed < fade then
        self:SetHRP(hrp:GetAttribute(ATTR_START):Lerp(finalHRP, elapsed / fade))
        hrp:SetAttribute(ATTR_ELAPSED, elapsed + dt)
    else
        self:SetHRP(finalHRP)
        for _, name in ipairs(PRESERVE_ATTRS) do hrp:SetAttribute(name, nil) end
        activePreserves[hrp] = nil
        self:FinishPreserve()
    end
end

function AnimationInstance:WatchEnd(dt: number): ()
    if self.preserving or self.looped or not self.hrp.Parent then
        playingPreserves[self] = nil
        return
    end

    local track = self.animator:GetTrackByAnimationId(self.animationId)
    if not track then
        playingPreserves[self] = nil
        return
    end
    if not track.IsPlaying or track.Length <= 0 then return end

    local step = dt * track.Speed
    if step > 0 and track.TimePosition + step * 1.5 >= track.Length then
        self:SnapshotPreserve(self.endTransitionTime)
        track:Stop(self.endTransitionTime)
    end
end

rns:BindToSimulation(function(dt)
    for inst in pairs(playingPreserves) do
        inst:WatchEnd(dt)
    end
    for _, inst in pairs(activePreserves) do
        inst:StepPreserve(dt)
    end
end)

function AnimationInstance:DestroyTracks(): ()
    if self.preserveCFrame and self.preserving then
        self.destroyPending = true
        return
    end

    task.defer(function()
        self.animTrack:Destroy()
        self.animInstance:Destroy()
    end)
end

function AnimationInstance:Play(transitionTime, timePosition): ()
    self.animTrack:Play(transitionTime, 1, self.speed)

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

    if self.preserveCFrame then
        if not self.hrp:GetAttribute(ATTR_ANIM) then self.preserving = false end
        if not self.looped then playingPreserves[self] = true end
    end

    if not AnimationInstance.CachedInstances[self.animator] then AnimationInstance.CachedInstances[self.animator] = {} end
    table.insert(AnimationInstance.CachedInstances[self.animator], self)
end

function AnimationInstance:Stop(transitionTime, callback): ()
    if self.preserveCFrame then self:SnapshotPreserve(transitionTime or 0.1) end
    self.animTrack:Stop(transitionTime)
    for _, v in ipairs(self.keyframeSounds) do v:Disconnect() end

    if self.responseCallback and callback then self.responseCallback() end
    if not callback and self.currentEvent then self.currentEvent:Disconnect() end

    self:DestroyTracks()

    removeCached(self)
end

function AnimationInstance:UpdateResponse(event: number, responseCallback, pauseOnTrigger: boolean): ()
    self.pauseOnTrigger = pauseOnTrigger
    self.responseCallback = responseCallback

    animationEvents[event](self)
end

function AnimationInstance:ChangeSpeed(speed) self.animTrack:AdjustSpeed(speed) end

return AnimationInstance