--!native
local rs = game:GetService("ReplicatedStorage")

local _list = require(rs.Animations)
local _audio = require(rs.AudioHandler)

local simState = require(rs.SimState)
local keyframes = require(rs.VisualEffects.KeyframeCache)

local AnimationInstance = {}

AnimationInstance.AnimationEvents = {
    None = 0,
    Stopped = 1,
    Ended = 2,
    Keyframe = 3
}
local EVENTS = AnimationInstance.AnimationEvents

AnimationInstance.GRACE_FRAMES = simState.CAPACITY + 8

AnimationInstance.CachedInstances = setmetatable({}, { __mode = "k" })

export type AnimationProto = {
    animationId: string,
    animationName: string,

    speed: number,
    targetKeyframe: string,

    animator: Animator,
    animInstance: Animation,

    runEvent: number,
    looped: boolean,
    eventCallbackLoop: boolean,
    pauseOnTrigger: boolean,
    preserveCFrame: boolean,
    endTransitionTime: number,

    responseCallback: (() -> ())?,
}

AnimationInstance.__index = function(self, key)
    if key == "animTrack" then return AnimationInstance.getTrack(self, true) end
    return AnimationInstance[key]
end

local registry: { [Animator]: { [string]: any } } = setmetatable({}, { __mode = "k" })
local all: { any } = {}

local animatorIds = setmetatable({}, { __mode = "k" })
local nextAnimatorId = 0

local occurrencePass, occurrenceFrame = -1, -1
local occurrences: { [string]: number } = {}

local requested: { [string]: boolean } = {}

local function currentFrame(): number
    return math.floor(time() * simState.FRAME_RATE + 0.5)
end

local function animatorId(animator: Animator): number
    local id = animatorIds[animator]
    if not id then
        nextAnimatorId += 1
        id = nextAnimatorId
        animatorIds[animator] = id
    end
    return id
end

local function instanceKey(animator: Animator, name: string, frame: number): string
    if frame ~= occurrenceFrame or simState.Pass ~= occurrencePass then
        occurrenceFrame, occurrencePass = frame, simState.Pass
        table.clear(occurrences)
    end

    local counterKey = animatorId(animator).. "|".. name
    local n = (occurrences[counterKey] or 0) + 1
    occurrences[counterKey] = n

    return string.format("%s@%d#%d", name, frame, n)
end

local function invoke(self)
    local callback = self.responseCallback
    if not callback then return end

    local ok, err = pcall(callback)
    if not ok then warn("AnimatingModule: callback of ".. self.animationName.. " errored: ".. tostring(err)) end
end

function AnimationInstance:configure(info: {})
    self.speed = info.speed or 1
    self.runEvent = info.eventCallback or EVENTS.None
    self.targetKeyframe = info.targetKeyframe or "None"

    self.priority = info.priority or Enum.AnimationPriority.Action
    self.looped = info.looped or false
    self.eventCallbackLoop = info.eventCallbackLoop or false
    self.pauseOnTrigger = info.pauseOnTrigger or false

    self.preserveCFrame = info.preserveCFrame or false
    self.endTransitionTime = info.endTransitionTime or 0.1

    self.responseCallback = info.responseCallback
    self.doNotTriggerSounds = info.doNotTriggerSounds or false

    self.eventNamesEntry = nil

    if self.preserveCFrame and not self.hrp then self:getCharacterParts() end
end

function AnimationInstance.new(animationName: string, animator: Animator, info: {}?): AnimationProto
    info = info or {}

    local frame = currentFrame()
    local key = instanceKey(animator, animationName, frame)

    local byAnimator = registry[animator]
    if not byAnimator then
        byAnimator = {}
        registry[animator] = byAnimator
    end

    local existing = byAnimator[key]
    if existing and not existing.destroyed then
        existing:configure(info)
        return existing
    end

    local self = setmetatable({
        animator = animator,
        key = key,
        animationName = animationName,
        animInstance = _list.GetAnimationInstance(animationName),

        state = {
            active = false,
            phase = 0,
            speed = 1,
            paused = false,
            fired = false,
            stopped = false,
            endAt = nil,
            endFire = false,
        },

        startFrame = math.huge,
        lastActive = frame,
        destroyed = false,
        fadeIn = nil,
    }, AnimationInstance)

    self.animationId = self.animInstance.AnimationId
    self:configure(info)
    self.state.speed = self.speed

    if simState.Enabled then
        self.simHandle = simState.track(self.state, {
            fields = { "active", "phase", "speed", "paused", "fired", "stopped", "endAt", "endFire" },
        })
    end

    byAnimator[key] = self
    table.insert(all, self)

    if not keyframes.get(self.animationId) and not requested[self.animationId] then
        requested[self.animationId] = true
        task.spawn(keyframes.preload, { self.animInstance })
    end

    return self
end

function AnimationInstance.getAnimInstById(animator: Animator, animId: string): AnimationProto?
    local list = AnimationInstance.CachedInstances[animator]
    if not list then return nil end

    for _, v in ipairs(list) do
        if v.animationId == animId then return v end
    end
    return nil
end

function AnimationInstance:getEntry()
    return keyframes.get(self.animationId)
end

function AnimationInstance:getTrack(load: boolean?): AnimationTrack?
    if self.destroyed then return nil end

    local track = self.animator:GetTrackByAnimationId(self.animationId)
    if not track and load then
        track = self.animator:LoadAnimation(self.animInstance)
        track.Looped = self.looped
        track.Priority = self.priority
    end
    return track
end

function AnimationInstance:getLength(): number
    local entry = self:getEntry()
    if entry then return entry.length end

    local track = self:getTrack(true)
    return track and track.Length or 0
end

function AnimationInstance:ensureTrack(): AnimationTrack?
    if self.destroyed then return nil end

    local st = self.state
    local speed = if st.paused then 0 else st.speed

    local track = self.animator:GetTrackByAnimationId(self.animationId)

    if not track then
        track = self.animator:LoadAnimation(self.animInstance)
        track.Looped = self.looped
        track.Priority = self.priority
        track:Play(self.fadeIn, 1, speed)
        if st.phase > 0 then track.TimePosition = st.phase end
    elseif not track.IsPlaying then
        track.Looped = self.looped
        track.Priority = self.priority
        track:Play(self.fadeIn, 1, speed)
        if st.phase > 0 then track.TimePosition = st.phase end
    elseif track.Speed ~= speed then
        track:AdjustSpeed(speed)
    end

    return track
end


local ATTR_ANIM = "PreserveAnimId"
local ATTR_TORSO = "PreserveTorsoCF"
local ATTR_START = "PreserveStartCF"
local ATTR_FADE = "PreserveFadeTime"
local ATTR_ELAPSED = "PreserveElapsed"
local PRESERVE_ATTRS = {ATTR_ANIM, ATTR_TORSO, ATTR_START, ATTR_FADE, ATTR_ELAPSED}

function AnimationInstance:getCharacterParts(): ()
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

function AnimationInstance:setHrp(cf: CFrame): ()
    local p = cf.Position
    self.hrp.CFrame = CFrame.new(p.X, self.hrp.Position.Y, p.Z) * cf.Rotation
end

function AnimationInstance:getFinalHRP(torsoCF: CFrame): CFrame
    local c0, c1 = self.rootJoint.C0, self.rootJoint.C1

    local _, yaw = (torsoCF * c1 * c0:Inverse()):ToOrientation()
    local rot = CFrame.Angles(0, yaw, 0)

    local torsoOffset = c0 * c1:Inverse()
    local p = torsoCF.Position - rot * torsoOffset.Position

    return CFrame.new(p) * rot
end

function AnimationInstance:isPreserving(): boolean
    return self.preserveCFrame and self.hrp ~= nil and self.hrp:GetAttribute(ATTR_ANIM) == self.animationId
end

function AnimationInstance:snapshotPreserve(fadeTime: number): ()
    if not self.preserveCFrame or self.hrp:GetAttribute(ATTR_ANIM) then return end

    self.hrp:SetAttribute(ATTR_ANIM, self.animationId)
    self.hrp:SetAttribute(ATTR_TORSO, self.torso.CFrame)
    self.hrp:SetAttribute(ATTR_START, self.hrp.CFrame)
    self.hrp:SetAttribute(ATTR_FADE, math.max(fadeTime, 0))
    self.hrp:SetAttribute(ATTR_ELAPSED, 0)
end

function AnimationInstance:stepPreserve(dt: number): ()
    local hrp = self.hrp

    if not (hrp.Parent and hrp:GetAttribute(ATTR_ANIM) == self.animationId) then return end

    local fade = hrp:GetAttribute(ATTR_FADE)
    local elapsed = hrp:GetAttribute(ATTR_ELAPSED)
    local finalHRP = self:getFinalHRP(hrp:GetAttribute(ATTR_TORSO))

    if elapsed < fade then
        self:setHrp(hrp:GetAttribute(ATTR_START):Lerp(finalHRP, elapsed / fade))
        hrp:SetAttribute(ATTR_ELAPSED, elapsed + dt)
    else
        self:setHrp(finalHRP)
        for _, name in ipairs(PRESERVE_ATTRS) do hrp:SetAttribute(name, nil) end
    end
end

local function finish(self, explicit: boolean, withCallback: boolean, fade: number)
    local st = self.state
    if st.stopped then return end

    st.stopped = true
    st.active = false

    local run = not explicit or withCallback

    if self.runEvent == EVENTS.Stopped or (self.runEvent == EVENTS.None and not self.looped) then
        if run then invoke(self) end
    elseif self.runEvent == EVENTS.Ended then
        st.endAt = time() + fade
        st.endFire = run
    end
end

local function trigger(self)
    local st = self.state
    if st.fired and not self.eventCallbackLoop then return end

    st.fired = true
    invoke(self)

    if self.pauseOnTrigger then st.paused = true end
end

local soundParams = setmetatable({}, { __mode = "k" })

local function parseSound(marker)
    local parsed = soundParams[marker]
    if parsed ~= nil then return parsed or nil end

    local args = {}
    for part in string.gmatch(marker.value, "([^,]+)") do
        table.insert(args, (string.match(part, "^%s*(.-)%s*$")))
    end

    if #args < 2 then
        soundParams[marker] = false
        return nil
    end

    parsed = {
        path = string.split(args[1], "."),
        part = args[2],
        volume = tonumber(args[3]),
        name = string.sub(marker.name, 7),
    }
    soundParams[marker] = parsed
    return parsed
end

local function fireSound(self, marker)
    if self.doNotTriggerSounds then return end

    local parsed = parseSound(marker)
    if not parsed then return end

    local model = self.animator:FindFirstAncestorOfClass("Model")
    local playOn = model and model:FindFirstChild(parsed.part)

    local folder = rs:FindFirstChild("Sounds")
    for _, name in parsed.path do folder = folder and folder:FindFirstChild(name) end

    if not (playOn and folder) then return end

    print("Playing animation event ".. marker.name .. " with params ".. marker.value)
    _audio.playOnce(folder, parsed.name, playOn, parsed.volume)
end

local EMPTY_SET = table.freeze({})

local function eventNames(self, entry)
    if self.eventNamesEntry == entry then return self.eventNames end

    local names
    if not self.doNotTriggerSounds then
        names = table.clone(keyframes.namesWithPrefix(entry, "sound"))
    end

    if self.runEvent == EVENTS.Keyframe and self.targetKeyframe ~= "None" then
        names = names or {}
        names[self.targetKeyframe] = true
    end

    self.eventNames = names or EMPTY_SET
    self.eventNamesEntry = entry
    return self.eventNames
end

local crossed = {}

local function handleMarker(self, marker)
    if string.sub(marker.name, 1, 5) == "sound" then fireSound(self, marker) end

    if self.runEvent == EVENTS.Keyframe and marker.name == self.targetKeyframe then trigger(self) end
end

local function dispatch(self, count: number)
    if count == 0 then return end

    local batch = table.move(crossed, 1, count, 1, table.create(count))
    for i = 1, count do handleMarker(self, batch[i]) end
end

function AnimationInstance:play(transitionTime: number?, timePosition: number?): ()
    if self.destroyed then return end

    local st = self.state

    self.fadeIn = transitionTime
    self.startFrame = currentFrame()
    self.lastActive = self.startFrame

    st.active = true
    st.phase = timePosition or 0
    st.speed = self.speed
    st.paused = false
    st.fired = false
    st.stopped = false
    st.endAt = nil
    st.endFire = false

    self:ensureTrack()

    local entry = self:getEntry()
    if entry and not timePosition then
        local _, count = keyframes.advance(entry, -1e-3, 1e-3, self.looped, crossed, eventNames(self, entry))
        dispatch(self, count)
    end

    local list = AnimationInstance.CachedInstances[self.animator]
    if not list then
        list = {}
        AnimationInstance.CachedInstances[self.animator] = list
    end
    if not table.find(list, self) then table.insert(list, self) end
end

function AnimationInstance:stop(transitionTime: number?, callback: boolean?): ()
    if self.destroyed then return end

    if self.preserveCFrame then self:snapshotPreserve(transitionTime or 0.1) end

    local track = self.animator:GetTrackByAnimationId(self.animationId)
    if track then track:Stop(transitionTime) end

    finish(self, true, callback == true, transitionTime or self.endTransitionTime)
    self.state.active = false
end

function AnimationInstance:updateCallback(event: number, responseCallback, pauseOnTrigger: boolean?): ()
    self.runEvent = event
    self.responseCallback = responseCallback
    self.pauseOnTrigger = pauseOnTrigger or false
    self.eventNamesEntry = nil
end

function AnimationInstance:changeSpeed(speed: number): ()
    self.speed = speed
    self.state.speed = speed

    local track = self.animator:GetTrackByAnimationId(self.animationId)
    if track and not self.state.paused then track:AdjustSpeed(speed) end
end

function AnimationInstance:resume(): ()
    self.state.paused = false

    local track = self.animator:GetTrackByAnimationId(self.animationId)
    if track then track:AdjustSpeed(self.state.speed) end
end

local function stepInstance(self, frame: number, dt: number)
    local st = self.state

    if self.preserveCFrame then self:stepPreserve(dt) end

    local endAt = st.endAt
    if endAt and time() >= endAt then
        st.endAt = nil
        if st.endFire then invoke(self) end
    end

    if not st.active then return end
    if frame < self.startFrame then return end

    local track = self:ensureTrack()
    if not track or st.paused then return end

    local entry = self:getEntry()
    local advance = dt * st.speed

    if self.preserveCFrame and not self.looped and entry and not self.hrp:GetAttribute(ATTR_ANIM)
        and st.phase + advance * 1.5 >= entry.length then

        self:snapshotPreserve(self.endTransitionTime)
        track:Stop(self.endTransitionTime)
        finish(self, false, true, self.endTransitionTime)
        return
    end

    local finished = false

    if entry then
        local before = st.phase
        local phase, count, done = keyframes.advance(entry, before, advance, self.looped, crossed, eventNames(self, entry))
        st.phase = phase
        finished = done

        dispatch(self, count)

        if self.runEvent == EVENTS.Keyframe and self.targetKeyframe ~= "None" and not st.paused then
            local hits = keyframes.crossedKeyframe(entry, self.targetKeyframe, before, advance, self.looped)
            for _ = 1, hits do
                trigger(self)
                if st.paused then break end
            end
        end
    else
        st.phase = track.TimePosition
        if not self.looped and not track.IsPlaying and st.phase > 0 then finished = true end
    end

    if finished and st.active then
        finish(self, false, true, self.endTransitionTime)
    end
end

local function shouldPrune(self, frame: number): boolean
    local st = self.state

    if st.active or st.endAt or self:isPreserving() then
        self.lastActive = frame
        return false
    end

    return frame - self.lastActive > AnimationInstance.GRACE_FRAMES
end

local function destroyInstance(self)
    self.destroyed = true
    simState.untrack(self.simHandle)

    task.defer(function()
        pcall(function()
            local track = self.animator:GetTrackByAnimationId(self.animationId)
            if track and not track.IsPlaying then track:Destroy() end
        end)
        self.animInstance:Destroy()
    end)

    local byAnimator = registry[self.animator]
    if byAnimator then byAnimator[self.key] = nil end
end

local function refreshCached()
    for _, list in pairs(AnimationInstance.CachedInstances) do table.clear(list) end

    for _, inst in ipairs(all) do
        if inst.state.active then
            local list = AnimationInstance.CachedInstances[inst.animator]
            if not list then
                list = {}
                AnimationInstance.CachedInstances[inst.animator] = list
            end
            table.insert(list, inst)
        end
    end
end

local function stepAll()
    local frame = currentFrame()
    local dt = 1 / simState.FRAME_RATE

    local i = 1
    while i <= #all do
        local inst = all[i]

        if inst.destroyed then
            table.remove(all, i)
        else
            stepInstance(inst, frame, dt)

            if shouldPrune(inst, frame) then
                destroyInstance(inst)
                table.remove(all, i)
            else
                i += 1
            end
        end
    end

    refreshCached()
end

simState.onFrameStart(stepAll)
return AnimationInstance