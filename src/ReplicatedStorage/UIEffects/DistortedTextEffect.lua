local RunService = game:GetService("RunService")

export type StaticProto = {
    updateRate: number,
    accumulated: number,

    displayLabel: TextLabel,

    fullString: string,
    glitchedString: string,

    scaryTexts: {string},

    normalTextColor: Color3,

    connection: RBXScriptConnection
}

local StaticActions = {} do
    StaticActions.__index = StaticActions

    function StaticActions.new(string: string, label: TextLabel, updateRate: number, scaryTexts: {string}): StaticProto
        local self = setmetatable({}, StaticActions)

        self.updateRate = updateRate

        self.displayLabel = label

        self.fullString = string
        self.scaryTexts = scaryTexts

        return self
    end

    function StaticActions:Play():()
        if self.connection ~= nil then self.connection:Disconnect() end

        self.normalTextColor = self.displayLabel.TextColor3

        self.accumulated = 0
        self.connection = RunService.Heartbeat:Connect(function(deltaTime)
            self.accumulated += deltaTime
            if self.accumulated >= self.updateRate then 
                self.accumulated = 0

                local fullString = ""
                if math.random() < .02 then
                    self.updateRate = self.updateRate * 4
                    fullString = self.scaryTexts[math.random(1, #self.scaryTexts)]

                    self.displayLabel.TextColor3 = Color3.fromRGB(120, 0, 0)

                    task.delay(self.updateRate, function()
                        self.updateRate = self.updateRate / 4
                    end)
                else
                    for _, v in string.split(self.fullString, "") do
                        if math.random() < 0.07 then
                            local alphabet = "abcdefghijklmnopqrstuvwxyz"
    
                            local randomValue = math.random(1, #alphabet)
                            local letter = string.sub(alphabet, randomValue, randomValue)
    
                            if math.random() <= 0.5 then fullString = fullString.. string.upper(letter)
                            else fullString = fullString.. letter end
                        else fullString = fullString.. v end
                    end
    
                    self.displayLabel.TextColor3 = self.normalTextColor

                    if math.random() < .07 then fullString = string.reverse(fullString) end
                    if math.random() < .07 then fullString = string.upper(fullString) end
                end

                if self.displayLabel ~= nil then
                    self.displayLabel.Text = fullString
                end
            end
        end)
    end

    function StaticActions:ModifyText(string) self.fullString = string end

    function StaticActions:Stop() self.connection:Disconnect() end
end

return StaticActions