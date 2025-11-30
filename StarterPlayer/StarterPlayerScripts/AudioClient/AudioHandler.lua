local ts = game:GetService("TweenService")

local module = {}
module.__index = module

export type AudioInstance = {
    ChangeVolume: (self: AudioInstance, volume: number, tweenTime: number) -> (),

    Play: (self: AudioInstance, playOn: BasePart, fadeIn: number) -> (),

    Pause: (self: AudioInstance, fadeOut: number) -> (),
    Resume: (self: AudioInstance, fadeIn: number) -> (),

    Stop: (self: AudioInstance, fadeOut: number) -> (),

    sound: Sound,
    volume: number,
}

function module.new(sound: Sound, volume: number): AudioInstance
    local self = setmetatable({
        sound = sound:Clone(),
        volume = volume
    }, module)

    self.sound.Volume = volume

    return self :: AudioInstance
end

function module:ChangeVolume(volume: number, tweenTime: number): ()
    if tweenTime then
        self.volume = volume
        ts:Create(self.sound, TweenInfo.new(tweenTime), { Volume = volume }):Play()
    else
        self.volume = volume
        self.sound.Volume = volume
    end
end

function module:Play(playOn: BasePart, fadeIn: number): ()
    if playOn then self.sound.Parent = playOn end
    if fadeIn then
        self.sound.Volume = 0
        ts:Create(self.sound, TweenInfo.new(fadeIn), { Volume = self.volume }):Play()

        task.wait(fadeIn)
    end

    self.sound:Play()
end

function module:Pause(fadeOut: number): ()
    if fadeOut then
        local oldVolume = self.volume

        self.volume = 0
        ts:Create(self.sound, TweenInfo.new(fadeOut), { Volume = 0 }):Play()

        task.wait(fadeOut)
        self.volume = oldVolume
    end

    self.sound:Pause()
end

function module:Resume(fadeIn: number): () 
    if fadeIn then
        self.sound.Volume = 0
        ts:Create(self.sound, TweenInfo.new(fadeIn), { Volume = self.volume }):Play()

        task.wait(fadeIn)
    end

    self.sound:Resume() 
end

function module:Stop(fadeOut: number): ()
    if fadeOut then 
        ts:Create(self.sound, TweenInfo.new(fadeOut), { Volume = 0 }):Play()
        task.wait(fadeOut)

        self.sound:Destroy()
    else
        self.sound:Stop()
        self.sound:Destroy()
    end
end

return module