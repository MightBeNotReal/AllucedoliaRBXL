local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

export type CameraTask = {
    FOVChange: number,
    Duration: number,

    TweenInfo: TweenInfo,
    Tween: Tween,

    DelayConnection: RBXScriptConnection
}

local currentTasks = {}

local STANDART_FOV = 70

local Manager = {} do
    Manager.__index = Manager

    function Manager.new(FOVChange, Duration, TweenInfo): CameraTask
        if not RunService:IsClient() then return end

        local self = setmetatable({
            FOVChange = FOVChange,
            Duration = Duration,
            
            TweenInfo = TweenInfo,
            Tween = nil,

            DelayConnection = nil
        }, Manager)
    
        return self
    end

    function Manager.FindSimilarTask(fovChange): CameraTask
        for _, v in currentTasks do
            if v.FOVChange == fovChange then return v end
        end
        return nil
    end

    function Manager.SumarizeFov(): number
        local sum = 0
        for _, v in currentTasks do
            sum += v.FOVChange
        end
        return sum
    end

    function Manager.ClearAllTasks(): ()
        table.clear(currentTasks)

        TweenService:Create(workspace.CurrentCamera, TweenInfo.new(2, Enum.EasingStyle.Circular), { FieldOfView = STANDART_FOV }):Play()
    end

    function Manager:Play(): ()
        if Manager.FindSimilarTask(self.FOVChange) == nil then
            table.insert(currentTasks, self)

            self.Tween = TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = STANDART_FOV + Manager.SumarizeFov() })
            self.Tween:Play()

            self.DelayConnection = task.spawn(function()
                task.wait(self.Duration)

                table.remove(currentTasks, table.find(table, self))
                TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = STANDART_FOV + Manager.SumarizeFov() }):Play()
            end)
        end
    end

    function Manager:AdjustDuration(Duration: number): ()
        self.Duration = Duration

        self.DelayConnection:Disconnect()
        self.DelayConnection = task.spawn(function()
            task.wait(Duration)

            table.remove(currentTasks, table.find(table, self))
            TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = STANDART_FOV + Manager.SumarizeFov() }):Play()
        end)
    end

    function Manager:AdjustChange(FOVChange: number): () 
        self.FOVChange = FOVChange

        self.Tween:Cancel()

        self.Tween = TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = STANDART_FOV + Manager.SumarizeFov() })
        self.Tween:Play()
    end

    function Manager:ModifyTweenInfo(TweenInfo: TweenInfo): () self.TweenInfo = TweenInfo end

    function Manager:Stop(): ()
        if self.Tween ~= nil then self.Tween:Cancel() end
        if self.DelayConnection ~= nil then task.cancel(self.DelayConnection) end

        table.remove(currentTasks, table.find(table, self))
        TweenService:Create(workspace.CurrentCamera, self.TweenInfo, { FieldOfView = STANDART_FOV + Manager.SumarizeFov() }):Play()
    end
end

return Manager