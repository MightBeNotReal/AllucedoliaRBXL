local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

export type CameraTask = {
    FOVChange: number,
    Duration: number,

    TableIndex: number,

    TweenInfo: TweenInfo,
    Tween: Tween,

    DelayConnection: RBXScriptConnection
}

local Manager = {}
Manager.__index = Manager

Manager.CurrentTasks = {}

Manager.STANDART_FOV = 70

Manager.AllowBaseCameraMovement = true
Manager.MaxRotationSpeed = math.rad(500)

Manager.AllowHeadRotation = true
Manager.AllowCharacterMovement = true

Manager.TurningAngle = 0.37
Manager.AnimationTurningAngle = 1.4

Manager.CURRENT_OWNER = "NONE"
Manager.LAST_OWNER_RESET = os.clock()

function Manager.new(FOVChange, Duration, TweenInfo): CameraTask
    if not RunService:IsClient() then return end

    local self = setmetatable({
        FOVChange = FOVChange,
        Duration = Duration,

        TableIndex = 100,

        TweenInfo = TweenInfo,
        Tween = nil,

        DelayConnection = nil
    }, Manager)

    return self
end

function Manager.TakeOwnership(ownerName: string)
    Manager.CURRENT_OWNER = ownerName
end

function Manager.GiveUpOwnership()
    Manager.CURRENT_OWNER = "NONE"
    Manager.LAST_OWNER_RESET = os.clock()

    local char = Players.LocalPlayer.Character
    if char then
        workspace.Camera.CameraSubject = char.Humanoid
    end

    Manager.AllowBaseCameraMovement = true

    Manager.AllowHeadRotation = true
    Manager.AllowCharacterMovement = true

    workspace.Camera.CameraType = Enum.CameraType.Custom
end

function Manager.FindSimilarTask(fovChange): CameraTask
    for _, v in ipairs(Manager.CurrentTasks) do
        if v.FOVChange == fovChange then return v end
    end
    return nil
end

function Manager.SumFov(): number
    local sum = 0
    for _, v in ipairs(Manager.CurrentTasks) do
        sum += v.FOVChange
    end
    return sum
end

function Manager.ClearAllTasks(): ()
    table.clear(Manager.CurrentTasks)

    TweenService:Create(workspace.CurrentCamera, TweenInfo.new(2, Enum.EasingStyle.Circular), { FieldOfView = Manager.STANDART_FOV }):Play()
end

function Manager:Play(): ()
    if Manager.FindSimilarTask(self.FOVChange) == nil then
        local index = #Manager.CurrentTasks+1
        Manager.CurrentTasks[index] = self

        self.TableIndex = index

        self.Tween = TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = Manager.STANDART_FOV + Manager.SumFov() })
        self.Tween:Play()

        self.DelayConnection = task.spawn(function()
            task.wait(self.Duration)

            table.remove(Manager.CurrentTasks, self.TableIndex)
            TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = Manager.STANDART_FOV + Manager.SumFov() }):Play()
        end)
    end
end

function Manager:AdjustDuration(Duration: number): ()
    self.Duration = Duration

    self.DelayConnection:Disconnect()
    self.DelayConnection = task.spawn(function()
        task.wait(Duration)

        table.remove(Manager.CurrentTasks, self.TableIndex)
        TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = Manager.STANDART_FOV + Manager.SumFov() }):Play()
    end)
end

function Manager:AdjustChange(FOVChange: number): () 
    self.FOVChange = FOVChange

    self.Tween:Cancel()

    self.Tween = TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = Manager.STANDART_FOV + Manager.SumFov() })
    self.Tween:Play()
end

function Manager:Stop(): ()
    if self.Tween ~= nil then self.Tween:Cancel() end
    if self.DelayConnection ~= nil then task.cancel(self.DelayConnection) end

    table.remove(Manager.CurrentTasks, self.TableIndex)
    TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = Manager.STANDART_FOV + Manager.SumFov() }):Play()
end

function Manager:ModifyTweenInfo(TweenInfo: TweenInfo): () self.TweenInfo = TweenInfo end

return Manager