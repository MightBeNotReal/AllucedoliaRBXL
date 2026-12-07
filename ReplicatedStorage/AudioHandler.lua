--!native
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")
local ds = game:GetService("Debris")

local simState = require(rs.SimState)

local module = {}
module.__index = module

module.ServerAudio = true
module.ClientPolicy = "None"
module.AvoidRepeat = true
module.DropServerAudioOnOwner = true

export type AudioBuffer = {
    directory: Instance,
    audio: string,
    bufferLength: number,
    pitchDifference: number,

    variants: {Sound},
    pools: { { Sound } },
}

local MOD = 4294967296

local function mul32(a: number, b: number): number
    local bl = b % 65536
    local bh = (b - bl) / 65536
    return (a * bl + ((a * bh) % 65536) * 65536) % MOD
end

local function hashString(s: string): number
    local h = 2166136261
    for i = 1, #s do
        h = mul32(bit32.bxor(h, string.byte(s, i)), 16777619)
    end
    return h
end

local function fmix(h: number): number
    h = bit32.bxor(h, bit32.rshift(h, 16))
    h = mul32(h, 0x85ebca6b)
    h = bit32.bxor(h, bit32.rshift(h, 13))
    h = mul32(h, 0xc2b2ae35)
    return bit32.bxor(h, bit32.rshift(h, 16))
end

local function draw(base: number, k: number): number
    return fmix(bit32.bxor(base, mul32(k, 0x9e3779b1))) / MOD
end

local warnedSeed = false
local function globalSeed(): number
    local seed = script:GetAttribute("RandomSeed")
    if seed == nil then
        if not warnedSeed then
            warnedSeed = true
            warn("AudioHandler: the RandomSeed attribute isn't set on the module; the client and the server "
                .. "may pick different sound variants")
        end
        return 0
    end
    return seed
end

local function currentFrame(): number
    return math.floor(time() * simState.FRAME_RATE + 0.5)
end

local occurrenceFrame, occurrencePass = -1, -1
local occurrences: { [string]: number } = {}

local function nextOccurrence(key: string, frame: number): number
    if frame ~= occurrenceFrame or simState.Pass ~= occurrencePass then
        occurrenceFrame, occurrencePass = frame, simState.Pass
        table.clear(occurrences)
    end

    local n = (occurrences[key] or 0) + 1
    occurrences[key] = n
    return n
end

local sourceNames = setmetatable({}, { __mode = "k" })

local function sourceKey(playOn: Instance): string
    local name = sourceNames[playOn]
    if not name then
        name = playOn:GetFullName()
        sourceNames[playOn] = name
    end
    return name
end

local candidateCache: { [Instance]: { [string]: { Sound } } } = setmetatable({}, { __mode = "k" })

local function candidates(directory: Instance, audio: string): { Sound }
    local byAudio = candidateCache[directory]
    if not byAudio then
        byAudio = {}
        candidateCache[directory] = byAudio

        local function invalidate() table.clear(byAudio) end
        task.defer(function()
            directory.ChildAdded:Connect(invalidate)
            directory.ChildRemoved:Connect(invalidate)
        end)
    end

    local list = byAudio[audio]
    if list then return list end

    list = {}
    for _, child in directory:GetChildren() do
        if child:IsA("Sound") and string.find(child.Name, audio, 1, true) then
            table.insert(list, child)
        end
    end

    table.sort(list, function(a, b)
        if a.Name ~= b.Name then return a.Name < b.Name end
        return a.SoundId < b.SoundId
    end)

    byAudio[audio] = list
    return list
end

local BUCKETS = 256

module.State = { last = {} }
if simState.Enabled then
    simState.track(module.State, { maps = { "last" } })
end

local function decide(key: string, frame: number, count: number): (number, number, number, number)
    local n = nextOccurrence(key, frame)
    local base = hashString(globalSeed() .. "|" .. frame .. "|" .. key .. "|" .. n)

    local index = 1
    if count > 1 then
        local bucket = hashString(key) % BUCKETS + 1
        local last = module.AvoidRepeat and module.State.last[bucket] or nil

        if last and last <= count then
            index = math.floor(draw(base, 1) * (count - 1)) + 1
            if index >= last then index += 1 end
        else
            index = math.floor(draw(base, 1) * count) + 1
        end

        module.State.last[bucket] = index
    end

    return index, draw(base, 2) * 2 - 1, draw(base, 3), n
end

local emitted: { [number]: { [string]: number } } = {}
local lastPrune = 0

local function pruneEmitted(frame: number)
    if frame - lastPrune < 64 then return end
    lastPrune = frame

    local cutoff = frame - simState.CAPACITY
    for f in emitted do
        if f < cutoff then emitted[f] = nil end
    end
end

local function alreadyEmitted(key: string, n: number, frame: number): boolean
    local bucket = emitted[frame]
    if not bucket then
        bucket = {}
        emitted[frame] = bucket
        pruneEmitted(frame)
    end

    local recorded = bucket[key] or 0
    if simState.IsReplay and n <= recorded then return true end

    if n > recorded then bucket[key] = n end
    return false
end

function module.shouldEmit(playOn: Instance): boolean
    if rns:IsServer() then return module.ServerAudio end

    local policy = module.ClientPolicy
    if policy == "All" then return true end
    if policy == "None" then return false end

    local localPlayer = pls.LocalPlayer
    local character = localPlayer and localPlayer.Character
    return character ~= nil and playOn:IsDescendantOf(character)
end

local function resolveVolume(template: Sound, volume: number): number
    if template.Volume ~= 0.5 then return volume - template.Volume end
    return volume
end

local function suppressed(key: string, n: number, frame: number, playOn: Instance): boolean
    local duplicate = alreadyEmitted(key, n, frame)
    local allowed = module.shouldEmit(playOn)

    return duplicate or not allowed
end

if rns:IsClient() then
    local function guard(character: Model)
        character.DescendantAdded:Connect(function(descendant)
            if module.DropServerAudioOnOwner and module.ClientPolicy ~= "None"
                and descendant:IsA("Sound") and descendant:GetAttribute("ServerAudio") then
                descendant:Destroy()
            end
        end)
    end

    local localPlayer = pls.LocalPlayer
    if localPlayer then
        if localPlayer.Character then guard(localPlayer.Character) end
        localPlayer.CharacterAdded:Connect(guard)
    end
end

local warnedMissing: { [string]: boolean } = {}

function module.playOnce(directory: Instance, audio: string, playOn: Instance?, volume: number?): Sound?
    if not playOn then return nil end
    volume = volume or 1

    local list = candidates(directory, audio)
    if #list == 0 then
        local id = directory.Name .. "/" .. audio
        if not warnedMissing[id] then
            warnedMissing[id] = true
            warn("AudioHandler: no sounds for '" .. audio .. "' in " .. directory.Name)
        end
        return nil
    end

    local frame = currentFrame()
    local key = directory.Name .. "/" .. audio .. "|" .. sourceKey(playOn)

    local index, pitchDraw, _, n = decide(key, frame, #list)

    if suppressed(key, n, frame, playOn) then return nil end

    local template = list[index]
    local sound = template:Clone()
    if rns:IsServer() then sound:SetAttribute("ServerAudio", true) end
    sound.PlaybackSpeed += pitchDraw * 0.05
    sound.Volume = resolveVolume(template, volume)
    sound.Parent = playOn

    task.defer(function() sound:Play() end)

    local finished = false
    local onEnded, onStopped

    local function finish()
        if finished then return end
        finished = true

        onEnded:Disconnect()
        onStopped:Disconnect()

        task.delay(0.1, function() sound:Destroy() end)
    end

    task.defer(function()
        onEnded = sound.Ended:Connect(finish)
        onStopped = sound.Stopped:Connect(finish)

        local length = sound.TimeLength
        ds:AddItem(sound, (length > 0 and length / math.max(sound.PlaybackSpeed, 0.1) or 10) + 2)
    end)

    return sound
end

function module.new(directory: Instance, audio: string, bufferLength: number, pitchDifference: number?): AudioBuffer
    local list = candidates(directory, audio)
    if #list == 0 then error("it seems there's no audios for " .. audio .. " in " .. directory.Name .. " bye") end

    local self = setmetatable({
        directory = directory,
        audio = audio,
        bufferLength = bufferLength,
        pitchDifference = pitchDifference or 0,

        variants = list,
        pools = {},
        busy = {},
        temp = {},
        perVariant = math.max(1, math.ceil(bufferLength / #list)),
        gone = false,
    }, module)

    for index = 1, #list do
        local pool = {}
        self.pools[index] = pool
        for _ = 1, self.perVariant do table.insert(pool, self:makeSound(index)) end
    end

    return self
end

function module:makeSound(index: number): Sound
    local sound = self.variants[index]:Clone()
    if rns:IsServer() then sound:SetAttribute("ServerAudio", true) end

    if self.pitchDifference ~= 0 then
        local effect = Instance.new("PitchShiftSoundEffect")
        effect.Octave = 1
        effect.Parent = sound
    end

    return sound
end

function module:addAudio(index: number?): Sound
    local i = index or 1
    local sound = self:makeSound(i)
    table.insert(self.pools[i], sound)
    return sound
end

function module:acquire(index: number): Sound
    local pool = self.pools[index]

    for _, sound in pool do
        if not self.busy[sound] then return sound end
    end

    local sound = self:makeSound(index)
    if #pool < self.perVariant * 2 then
        table.insert(pool, sound)
    else
        self.temp[sound] = true
    end
    return sound
end

function module:play(playOn: Instance?, volume: number?)
    if self.gone or not playOn then return end
    volume = volume or 1

    local frame = currentFrame()
    local key = self.directory.Name .. "/" .. self.audio .. "|" .. sourceKey(playOn)

    local index, pitchDraw, tweenDraw, n = decide(key, frame, #self.variants)

    if suppressed(key, n, frame, playOn) then return end

    local sound = self:acquire(index)
    sound.Volume = resolveVolume(self.variants[index], volume)
    sound.Parent = playOn

    local p = self.pitchDifference
    if p ~= 0 then
        local effect = sound:FindFirstChild("Pitch")
        if effect then
            effect.Octave = (100 + pitchDraw * p) / 100
            ts:Create(effect, TweenInfo.new((300 + tweenDraw * 300) / 1000), { Octave = 1 }):Play()
        end
    end

    self.busy[sound] = true
    sound:Play()

    local released = false
    local onEnded, onStopped

    local function release()
        if released then return end
        released = true

        onEnded:Disconnect()
        onStopped:Disconnect()
        self.busy[sound] = nil

        if self.gone or self.temp[sound] then
            self.temp[sound] = nil
            sound:Destroy()
        else
            sound.Parent = nil
        end
    end

    onEnded = sound.Ended:Connect(release)
    onStopped = sound.Stopped:Connect(release)
end

function module:goAway()
    self.gone = true

    for _, pool in self.pools do
        for i = #pool, 1, -1 do
            local sound = pool[i]
            if not self.busy[sound] then
                sound:Destroy()
                table.remove(pool, i)
            end
        end
    end
end

return module