local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local netHelpers = require(rs.NetworkingHelpers)

local module = {}
module.__index = module

export type AudioBuffer = {
    audios: {Sound},
    bufferLength: number,

    directory: Folder,
    possibleAudios: {Sound},

    pitchDifference: number,
}

function module.new(directory: Folder, audio: string, bufferLength: number, pitchDifference: number)
    local self = setmetatable({
        audios = {},
        bufferLength = bufferLength,

        directory = directory,
        possibleAudios = {},

        pitchDifference = pitchDifference
    }, module)

    for _, v in ipairs(self.directory:GetChildren()) do
        if string.find(v.Name, audio) then self.possibleAudios[#self.possibleAudios+1] = v end
    end
    if #self.possibleAudios == 0 then error("it seems there's no audios for ".. audio.. " in ".. directory.Name.. " bye") end

    repeat
        self:addAudio()
    until #self.audios == bufferLength

    return self
end

function module.playOnce(directory: Folder, audio: string, playOn: BasePart, volume: number)
    if not volume then volume = 1 end
    if not playOn then return end

    local lastPlayed = directory:GetAttribute("LastPlayed".. audio)
    local audios = {}
    for _, v in ipairs(directory:GetChildren()) do
        if v:IsA("Folder") then continue end
        if string.find(v.Name, audio) and v.Name ~= lastPlayed then audios[#audios+1] = v end
    end
    if #audios == 1 and lastPlayed then audios[#audios+1] = directory[lastPlayed] end

    local toPlay = audios[netHelpers.networkSafeRange(1, #audios, script:GetAttribute("RandomSeed"))]:Clone()
    if #audios ~= 1 then directory:SetAttribute("LastPlayed".. audio, toPlay.Name) end

    local pitchAddition = netHelpers.networkSafeRange(-5, 5, script:GetAttribute("RandomSeed")) / 100
    toPlay.Pitch = toPlay.Pitch + pitchAddition

    toPlay.Parent = playOn

    if toPlay.Volume ~= 0.5 then
        toPlay.Volume = volume - toPlay.Volume
    else toPlay.Volume = volume end
    toPlay:Play()

    local ended;
    local stopped;
    ended = toPlay.Ended:Once(function()
        task.wait(0.1)
        toPlay:Destroy()
        stopped:Disconnect()
    end)

    stopped = toPlay.Stopped:Once(function()
        task.wait(0.1)
        toPlay:Destroy()
        ended:Disconnect()
    end)
end

function module:addAudio(): Sound
    local sound;
    if #self.possibleAudios == 1 then
        sound = self.possibleAudios[1]
    else
        sound = self.possibleAudios[netHelpers.networkSafeRange(1, #self.possibleAudios, script:GetAttribute("RandomSeed"))]
    end

    local clone = sound:Clone()

    self.audios[#self.audios+1] = clone
    return clone
end

function module:play(playOn: BasePart, volume: number)
    if not volume then volume = 1 end
    if not playOn then return end

    local currentIndex = #self.audios
    local soundToPlay = self.audios[#self.audios]
    repeat
        soundToPlay = self.audios[currentIndex]
        currentIndex -= 1

        if currentIndex <= 1 then soundToPlay = self:addAudio() end
    until soundToPlay and not soundToPlay.IsPlaying

    soundToPlay.Parent = playOn

    if soundToPlay.Volume ~= 0.5 then
        soundToPlay.Volume = volume - soundToPlay.Volume
    else soundToPlay.Volume = volume end
    soundToPlay:Play()

    local p = self.pitchDifference
    if p ~= 0 then
        local effect = Instance.new("PitchShiftSoundEffect")
        effect.Octave = (100 + netHelpers.networkSafeRange(-self.pitchDifference, self.pitchDifference, script:GetAttribute("RandomSeed"))) / 100

        ts:Create(effect,
            TweenInfo.new(netHelpers.networkSafeRange(300, 600, script:GetAttribute("RandomSeed")) / 1000), { Octave = 1 }):Play()
    end

    local ended;
    local stopped;
    ended = soundToPlay.Ended:Once(function()
        self.audios[currentIndex+1] = nil
        soundToPlay:Destroy()

        stopped:Disconnect()

        self:addAudio()
    end)

    stopped = soundToPlay.Stopped:Once(function()
        self.audios[currentIndex+1] = nil
        soundToPlay:Destroy()

        ended:Disconnect()

        self:addAudio()
    end)
end

function module:goAway()
    for i, v in ipairs(self.audios) do
        self.audios[i] = nil
        task.spawn(function()
            repeat
                task.wait()
            until not v.IsPlaying
            v:Destroy()
        end)
    end
end

return module