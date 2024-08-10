local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rs  = game:GetService("ReplicatedStorage")

local _sparkles = require(rs.SparklesModule)
local _walkState = require(sss.MovementServer.WalkStateManager)

local currentBleedings = {}
local currentMildBleedings = {}

local canApplyIntegralBleed = {"HumanoidRootPart", "Torso", "Head"}

local unrogueRoles = {"SEC", "WRT"}

export type InjuryProto = {
    damageType: number,
    damage: number,
    bleedingDamage: number,
    bleedingDamageSoft: number,
    plrInflicter: Player,
    target: BasePart,
    targetHum: Humanoid,
    targetPlr: Player,
    bleedingStage: number,
    credited: boolean,
    direct: boolean,
    mainCause: boolean
}

local InjuriesHelpers = {} do
    function InjuriesHelpers.GetAllDamageForBody(body: Model): number
        if body == nil then return 0 end

        local damage = 0
        for _, v in pairs(body:GetChildren()) do
            local limbData = v:FindFirstChild("LimbData")
            if not limbData then continue end

            for _, vv in limbData.InjuriesList:GetChildren() do
                damage += vv.Value
            end
        end

        return damage
    end

    function InjuriesHelpers.GetAllDamageByType(body: Model, type: string) : number
        if body == nil then return 0 end

        local damage = 0
        for _, v in pairs(body:GetChildren()) do
            local limbData = v:FindFirstChild("LimbData")
            if not limbData then continue end

            for _, vv in limbData.InjuriesList:GetChildren() do
                if vv.Name ~= type then continue end
                damage += vv.Value
            end
        end

        return damage
    end

    function InjuriesHelpers.GetAllDamageForLimb(limb: BasePart): number
        if limb == nil then return 0 end

        local damage = 0

        local limbData = limb:FindFirstChild("LimbData")
        if not limbData then return 0 end

        for _, vv in limbData.InjuriesList:GetChildren() do
            if vv.Name == "NotPiercing" then
                damage += vv.Value * 1.75
            elseif vv.Name == "Piercing" then
                damage += vv.Value * 0.55
            else continue end
        end

        return damage
    end

    function InjuriesHelpers.GetLimbType(limb: BasePart): string
        if string.find(limb.Name, "Leg") then return "Leg" end
        if string.find(limb.Name, "Arm") then return "Arm" end
        if limb.Name == "Head" then return "Head" end
        if limb.Name == "Torso" or limb.Name == "HumanoidRootPart" then return "Torso" end

        return "Torso"
    end

    function InjuriesHelpers.UpdateBleedingInternalStage(bleeding): ()
        if (bleeding.target == nil or bleeding.targetHum.Health <= 0) and currentBleedings[bleeding] ~= nil then 
            currentBleedings[bleeding] = nil
            return 
        end

        local injuryValue = bleeding.target.LimbData.InjuriesList:FindFirstChild("BleedingButInternal")
        if injuryValue and currentBleedings[bleeding] ~= nil then
            task.cancel(currentBleedings[bleeding])
        end

        currentBleedings[bleeding] = task.spawn(function()
            task.wait(bleeding.target.LimbData.LimbIntegrity.Value / bleeding.damage)

            bleeding.bleedingStage += 1

            local updates = math.random(6, 12)
            for _ = 1, updates do
                if injuryValue == nil then return end

                injuryValue.Value += (bleeding.bleedingDamage / updates) + math.random(-(bleeding.bleedingDamage / (updates * 8)), bleeding.bleedingDamage  / (updates * 8))
        
                local causeOfDeath = bleeding.target.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath then
                    causeOfDeath.Value = "Bleeding"
                end

                if InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent) >= 100 then InjuriesHelpers.CreditKills(bleeding) end
                bleeding.targetHum.Health = bleeding.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent)
    
                task.wait(math.random(4, 8))
            end

            bleeding.bleedingDamage *= 1.4
            InjuriesHelpers.UpdateBleedingInternalStage(bleeding)
        end)
    end

    function InjuriesHelpers.UpdateBleedingStage(bleeding): ()
        if (bleeding.target == nil or bleeding.targetHum.Health <= 0) and currentMildBleedings[bleeding] ~= nil then 
            currentMildBleedings[bleeding] = nil
            return 
        end

        if bleeding.bleedingStage > 4 then
            task.cancel(currentMildBleedings[bleeding])
            currentMildBleedings[bleeding] = nil
            return
        end

        local injuryValue = bleeding.target.LimbData.InjuriesList:FindFirstChild("Bleeding")
        if injuryValue and currentMildBleedings[bleeding] ~= nil then
            task.cancel(currentMildBleedings[bleeding])
        end

        currentMildBleedings[bleeding] = task.spawn(function()
            task.wait(bleeding.target.LimbData.LimbIntegrity.Value / bleeding.damage)
            bleeding.bleedingStage += 1

            local updates = math.random(6, 12)
            for _ = 1, updates do
                if injuryValue == nil then return end

                injuryValue.Value += (bleeding.bleedingDamageSoft / updates) + math.random(-(bleeding.bleedingDamageSoft / (updates * 8)), bleeding.bleedingDamageSoft  / (updates * 8))
        
                local causeOfDeath = bleeding.target.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath then
                    causeOfDeath.Value = "Bleeding"
                end

                if InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent) >= 100 then InjuriesHelpers.CreditKills(bleeding) end
                bleeding.targetHum.Health = bleeding.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent)
    
                task.wait(math.random(6, 12))
            end

            bleeding.bleedingDamageSoft *= math.random(0.87, 1.45)
            InjuriesHelpers.UpdateBleedingStage(bleeding)
        end)
    end

    function InjuriesHelpers.CreateRecentHitBleeding(bleeding): ()
        local bleedsAmount = 0
        if bleeding.bleedingDamageSoft ~= nil then
            bleedsAmount += bleeding.bleedingDamageSoft
        end

        if bleeding.bleedingDamage ~= nil then
            bleedsAmount += bleeding.bleedingDamage
        end

        task.spawn(function()
            for _ = bleedsAmount, 0, -1 do
                _sparkles.new({ CFrame = bleeding.target.CFrame }, { Xmin = 7, Xmax = 9 }, { rate = math.random(1, 2), 
                size = 0.12, color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)), collideable = true, 
                lightEmission = 0, trailLT = 0.07, lifetime = 2, touchedEvent = sss.ServerBindables.Injuries.BloodHitGround, client = bleeding.targetPlr }):Emit("Spray")
                
                task.wait(math.clamp(bleedsAmount / (bleeding.targetHum.MaxHealth - bleeding.targetHum.Health), 0.4, 8))
            end
        end)
    end

    function InjuriesHelpers.CreditKills(cause): ()
        if cause.credited or cause.targetHum.Health <= 0 then return end
        cause.credited = true

        local playerData = require(cause.targetPlr.PlayerData)
        for i, v in playerData.HitBy do
            local attackerData = require(i.PlayerData)
            if cause.targetPlr.Character:FindFirstChild("CauseOfDeath") == nil then continue end

            if cause.direct then attackerData.AddKill(cause.targetPlr, v, playerData.Rogue, cause.plrInflicter == i, cause.targetPlr.Character.CauseOfDeath.Value)
            else attackerData.AddKill(cause.targetPlr, v, playerData.Rogue, false, cause.targetPlr.Character.CauseOfDeath.Value) end
        end
    end
end

local InjuryApplying = {} do
    InjuryApplying[1] = function(self): ()
        local injuryValue = self.target.LimbData.InjuriesList:FindFirstChild("Piercing")
        if not injuryValue then
            injuryValue = Instance.new("NumberValue", self.target.LimbData.InjuriesList)
            injuryValue.Name = "Piercing"
        end

        injuryValue.Value += self.damage

        if InjuriesHelpers.GetAllDamageForBody(self.target.Parent) >= 100 then InjuriesHelpers.CreditKills(self) end
        self.targetHum.Health = self.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(self.target.Parent)
        self.target.LimbData.LimbIntegrity.Value = 100 - InjuriesHelpers.GetAllDamageForLimb(self.target)

        if self.mainCause then
            local playerData = require(self.targetPlr.PlayerData)
            local hitCounter = playerData["HitBy"][self.plrInflicter]
            if hitCounter == nil then playerData.HitBy[self.plrInflicter] = 1
            else playerData.HitBy[self.plrInflicter] += 1 end
        end

        if self.targetPlr ~= nil then
            sss.ServerBindables.Injuries.InjuryCreated:Fire(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent))
            _walkState.UpdateAdrenalineRush(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent))
        end

        if math.random() > 0.5 and table.find(canApplyIntegralBleed, self.target.Name) ~= nil then
            self.bleedingDamage = (self.damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health)
            self.bleedingDamageSoft = 0
            InjuryApplying[4](self)
        else
            self.bleedingDamageSoft = (self.damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health)
            self.bleedingDamage = 0
            InjuryApplying[3](self)
        end
    end

    InjuryApplying[2] = function(self): ()
        local injuryValue = self.target.LimbData.InjuriesList:FindFirstChild("NotPiercing")
        if not injuryValue then
            injuryValue = Instance.new("NumberValue", self.target.LimbData.InjuriesList)
            injuryValue.Name = "NotPiercing"
        end

        injuryValue.Value += self.damage

        if InjuriesHelpers.GetAllDamageForBody(self.target.Parent) >= 100 then InjuriesHelpers.CreditKills(self) end
        self.targetHum.Health = self.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(self.target.Parent)
        self.target.LimbData.LimbIntegrity.Value = 100 - InjuriesHelpers.GetAllDamageForLimb(self.target)

        if self.mainCause then
            local playerData = require(self.targetPlr.PlayerData)
            local hitCounter = playerData["HitBy"][self.plrInflicter]
            if hitCounter == nil then playerData.HitBy[self.plrInflicter] = 1
            else playerData.HitBy[self.plrInflicter] += 1 end
        end

        if self.targetPlr ~= nil then
            sss.ServerBindables.Injuries.InjuryCreated:Fire(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent))
            _walkState.UpdateAdrenalineRush(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent))
        end

        self.bleedingDamageSoft = (self.damage / 3) * (self.targetHum.MaxHealth / self.targetHum.Health)
        self.bleedingDamage = 0

        InjuryApplying[3](self)
    end

    InjuryApplying[3] = function(self): ()
        local modifier = 1
        if currentMildBleedings[self.target] ~= nil then 
            modifier = currentMildBleedings[self.target][1].bleedingStage
            task.cancel(currentMildBleedings[self.target][2])
        end

        InjuriesHelpers.CreateRecentHitBleeding(self)

        currentMildBleedings[self.target] = { self, task.spawn(function()
            self.bleedingStage = 1

            task.wait(2.4)

            local updates = math.random(6, 12)
            for i = 1, updates do
                task.wait(math.random(6, 12))

                local injuryValue = self.target.LimbData.InjuriesList:FindFirstChild("Bleeding")
                if not injuryValue then
                    injuryValue = Instance.new("NumberValue", self.target.LimbData.InjuriesList)
                    injuryValue.Name = "Bleeding"
                end
            
                injuryValue.Value += (self.bleedingDamageSoft / updates) + math.random(-(self.bleedingDamageSoft / (updates * 8)), self.bleedingDamageSoft  / (updates * 8)) * modifier
                
                local causeOfDeath = self.target.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath and i ~= 1 then
                    causeOfDeath.Value = "Bleeding"
                end

                if InjuriesHelpers.GetAllDamageForBody(self.target.Parent) >= 100 then InjuriesHelpers.CreditKills(self) end
                self.targetHum.Health = self.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(self.target.Parent)
            end
        
            InjuriesHelpers.UpdateBleedingStage(self)
        end)}
    end

    InjuryApplying[4] = function(self): ()
        local modifier = 1
        if currentBleedings[self.target] ~= nil then 
            modifier = currentBleedings[self.target][1].bleedingStage
            task.cancel(currentBleedings[self.target][2])
        end

        InjuriesHelpers.CreateRecentHitBleeding(self)

        currentBleedings[self.target] = { self, task.spawn(function()
            task.wait(math.random(6, 12))

            self.bleedingStage = 1  

            local updates = math.random(6, 12)
            for i = 1, updates do
                local injuryValue = self.target.LimbData.InjuriesList:FindFirstChild("BleedingButInternal")
                if not injuryValue then
                    injuryValue = Instance.new("NumberValue", self.target.LimbData.InjuriesList)
                    injuryValue.Name = "BleedingButInternal"
                end
            
                injuryValue.Value += (self.bleedingDamage / updates) + math.random(-(self.bleedingDamage / (updates * 8)), self.bleedingDamage  / (updates * 8)) * modifier
            
                local causeOfDeath = self.target.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath and i ~= 1 then
                    causeOfDeath.Value = "Bleeding"
                end

                if InjuriesHelpers.GetAllDamageForBody(self.target.Parent) >= 100 then InjuriesHelpers.CreditKills(self) end
                self.targetHum.Health = self.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(self.target.Parent)
            end
        
            InjuriesHelpers.UpdateBleedingInternalStage(self)
        end)}
    end
end

local InjuriesActions = {} do
    InjuriesActions.__index = InjuriesActions

    InjuriesActions.DamageType = {
        Piercing = 1,
        NotPiercing = 2,
        Bleeding = 3,
        BleedingButInternal = 4
    }

    function InjuriesActions.CreateInjury(damageType: number, damage: number, plrInflicter: Player, target: BasePart, mainCause): InjuryProto
        if target == nil or not target.Parent:FindFirstChildOfClass("Humanoid") or not target:FindFirstChild("LimbData") then return end

        local self = setmetatable({}, InjuriesActions)

        self.targetHum = target.Parent:FindFirstChildOfClass("Humanoid")
        self.targetPlr = pls:GetPlayerFromCharacter(target.Parent)

        self.damage = damage
        self.damageType = damageType or InjuriesActions.DamageType.NotPiercing

        if self.damageType == 3 then self.bleedingDamageSoft = (damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health)
        elseif self.damageType == 4 then self.bleedingDamage = (damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health) end

        self.plrInflicter = plrInflicter
        self.target = target

        self.bleedingStage = 0

        self.credited = false
        if self.damageType < 3 then self.direct = true else self.direct = false end

        self.mainCause = mainCause

        InjuryApplying[damageType](self)

        return self
    end

    function InjuriesActions.BodyFallSound(plrTarget: Player): ()
        local events = {}

        local char = plrTarget.Character
        if char == nil then return end

        for _, v in char:GetChildren() do
            if v:IsA("BasePart") then
                table.insert(events, v.Touched:Connect(function(_)
                    local sound = rs.Sounds.Injuries.BodyImpact["BodyImpact".. math.random(1, 5)]:Clone()
                    sound.Parent = v

                    sound:Play()

                    for _, vv in events do vv:Disconnect() end

                    sound.Played:Wait()
                    sound:Destroy()
                end))
            end
        end
    end

    function InjuriesActions.GetAllDamageForBody(body: Model) : number
        return InjuriesHelpers.GetAllDamageForBody(body)
    end

    function InjuriesActions.GetAllDamageByType(body: Model, type: string) : number
        return InjuriesHelpers.GetAllDamageByType(body, type)
    end

    function InjuriesActions.GetAllDamageForLimb(limb: BasePart) : number
        return InjuriesHelpers.GetAllDamageForLimb(limb)
    end

    function InjuriesActions.GetLimbType(limb: BasePart) : string
        return InjuriesHelpers.GetLimbType(limb)
    end
end

return InjuriesActions