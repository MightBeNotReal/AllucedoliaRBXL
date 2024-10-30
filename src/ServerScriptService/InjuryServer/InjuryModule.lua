local pls = game:GetService("Players")
local sss = game:GetService("ServerScriptService")
local rs  = game:GetService("ReplicatedStorage")

local _sparkles = require(rs.SparklesModule)
local _walkState = require(sss.MovementServer.WalkStateManager)

local _itemHandler = require(sss.ItemServer.ItemHandler)

local currentBleedings = {}
local currentMildBleedings = {}

local canApplyIntegralBleed = {"Torso", "Head"}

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

local AnimationsTable = {
    FlinchLeft = "rbxassetid://19002848037",
    FlinchRight = "rbxassetid://19003415837",
    FlinchTorso = "rbxassetid://19005254037",
    FlinchLeftReverse = "rbxassetid://112193004732106",
    FlinchRightReverse = "rbxassetid://128022139290347",
    FlinchTorsoReverse = "rbxassetid://111223890031621",
    PainLArm = "rbxassetid://19004067769",
    PainRArm = "rbxassetid://19004114467",
    PainLLeg = "rbxassetid://19004833021",
    PainRLeg = "rbxassetid://19005000702",
}

local LimbHitDebuffs = {} do
    LimbHitDebuffs.GetReverseState = function(self): boolean
        if self.plrInflicter == nil then return true end

        local lookVec = self.targetHum.Parent.HumanoidRootPart.CFrame.LookVector
        local inflicterPosition = self.plrInflicter.Character.HumanoidRootPart.Position

        if lookVec:Dot(inflicterPosition) < -0.17 then return true else return false end
    end

    LimbHitDebuffs.PlayAnimation = function(self, anim, responseEvent): ()
        local speed = 1
        if string.find(anim, "pain") then speed = 0.24 end

        if LimbHitDebuffs.GetReverseState(self) == true and string.find(anim, "Flinch") then anim = anim.. "Reverse" end

        local animating = rs.RemoteEvents.Animating
        animating.new:FireClient(self.targetPlr, anim, AnimationsTable[anim], self.targetHum.Animator, {
            speed = speed, eventCallback = 1, responseEvent = responseEvent, priority = Enum.AnimationPriority.Action2 })

        animating.Play:FireClient(self.targetPlr, anim, 0)
    end

    LimbHitDebuffs["Arm"] = function(self, left): ()
        if _walkState.GetWalkState(self.targetPlr) == 2 or _walkState.GetWalkState(self.targetPlr) == 3 then _walkState.UpdateRunningState(self.targetPlr) end
        if left then
            local thing = nil
            if self.targetPlr.Character:FindFirstChild("FlashlightInhand") then
                thing = self.targetPlr.Character.FlashlightInhand

                thing.WeldConstraint:Destroy()
                thing.Parent = workspace

                thing.CanCollide = true
                thing.CFrame = self.targetPlr.Character["Left Arm"].CFrame + self.targetPlr.Character["Left Arm"].CFrame.LookVector * -2
                rs.RemoteEvents.ItemActions.FlashLightAnimation:FireClient(self.targetPlr)
                
            elseif self.targetPlr.Character:FindFirstChild("RadioInhand") then
                thing = self.targetPlr.Character.RadioInhand

                thing.WeldConstraint:Destroy()
                thing.Parent = workspace

                thing.CFrame = self.targetPlr.Character["Left Arm"].CFrame + self.targetPlr.Character["Left Arm"].CFrame.LookVector * -2
                rs.RemoteEvents.Radio.UpdateAnimations:FireClient(self.targetPlr)
            end
            
            rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(self.targetPlr, "HandOccupy", "Stop", { transitionTime = 0.4 })
            local weaponInhand = self.targetPlr.InHand:FindFirstChildOfClass("Model")
            if weaponInhand then
                if require(sss.WeaponsServer.WeaponData).GetWeaponType(weaponInhand.Name) ~= nil then
                    task.delay(0.4, function() require(weaponInhand.Data).Softblocked = false end)
                end
            end

            if thing then thing.Velocity = self.targetPlr.Character.HumanoidRootPart.CFrame.RightVector * -7 end

            LimbHitDebuffs.PlayAnimation(self, "FlinchLeft")
            task.delay(0.8, function() LimbHitDebuffs.PlayAnimation(self, "PainLArm") end)

            rs.RemoteEvents.Weapons.UpdateGunningState:FireClient(self.targetPlr, "Tough")

            local model = self.targetPlr.InHand:FindFirstChildOfClass("Model")
            if model then 
                if model:FindFirstChild("Data") == nil then _itemHandler.DropItemsAndReset(self.targetPlr)
                else
                    local _pewpewHandler = require(sss.WeaponsServer.WeaponsHandler)
                    _pewpewHandler.ResetAnimations(self.targetPlr, self.targetPlr.Character:FindFirstChildOfClass("Tool"))

                    if require(model.Data).Aiming then _pewpewHandler.HandleAiming(self.targetPlr, self.targetPlr.Character:FindFirstChildOfClass("Tool"), false) end

                    require(model.Data).Softblocked = true
                    task.delay(1.8, function() require(model.Data).Softblocked = false end)
                end
            else _itemHandler.DropItemsAndReset(self.targetPlr) end
        else
            _itemHandler.DropItemsAndReset(self.targetPlr)
            LimbHitDebuffs.PlayAnimation(self, "FlinchRight")
            task.delay(0.8, function() LimbHitDebuffs.PlayAnimation(self, "PainRArm") end)
        end 

        _walkState.AddDebounce(self.targetPlr, 4)
    end

    LimbHitDebuffs["Leg"] = function(self, left): ()
        local coolEvent = Instance.new("RemoteEvent", rs)

        if left then
            LimbHitDebuffs.PlayAnimation(self, "FlinchLeft")
            LimbHitDebuffs.PlayAnimation(self, "PainLLeg", coolEvent)
        else
            LimbHitDebuffs.PlayAnimation(self, "FlinchRight")
            LimbHitDebuffs.PlayAnimation(self, "PainRLeg", coolEvent)
        end

        coolEvent.OnServerEvent:Once(function(player) _walkState.ChangeWalkSpeed(player, 16) end)

        _walkState.ChangeWalkSpeed(self.targetPlr, 0)
        _walkState.AddDebounce(self.targetPlr, 21)
    end

    LimbHitDebuffs["Torso"] = function(self): ()
        if _walkState.GetWalkState(self.targetPlr) == 2 or _walkState.GetWalkState(self.targetPlr) == 3 then _walkState.UpdateRunningState(self.targetPlr) end

        _walkState.AddDebounce(self.targetPlr, 12)
        LimbHitDebuffs.PlayAnimation(self, "FlinchTorso")
    end
end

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
        local damage = 0

        local limbData = limb:FindFirstChild("LimbData")
        if not limbData then return 0 end

        for _, vv in limbData.InjuriesList:GetChildren() do
            if vv.Name == "NotPiercing" then
                damage += vv.Value * 1.75
            elseif vv.Name == "Piercing" then
                damage += vv.Value * 0.8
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
    
                task.wait(math.random(5, 14))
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
        currentMildBleedings[bleeding] = task.spawn(function()
            task.wait(bleeding.target.LimbData.LimbIntegrity.Value / bleeding.damage)
            bleeding.bleedingStage += 1

            local updates = math.random(6, 12)
            for _ = 1, updates do
                if injuryValue == nil then break end

                injuryValue.Value += (bleeding.bleedingDamageSoft / updates) + math.random(-(bleeding.bleedingDamageSoft / (updates * 8)), bleeding.bleedingDamageSoft  / (updates * 8))
        
                local causeOfDeath = bleeding.target.Parent:FindFirstChild("CauseOfDeath")
                if causeOfDeath then
                    causeOfDeath.Value = "Bleeding"
                end

                if InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent) >= 100 then InjuriesHelpers.CreditKills(bleeding) end
                bleeding.targetHum.Health = bleeding.targetHum.MaxHealth - InjuriesHelpers.GetAllDamageForBody(bleeding.target.Parent)
    
                task.wait(math.random(5, 14))
            end

            bleeding.bleedingDamageSoft *= math.random(0.67, 1.32)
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
                size = 0.07, color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)), collideable = true, 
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

    function InjuriesHelpers.ApplyLimbDebuff(self): ()
        if self.targetPlr == nil then return end
        if self.damage <= 24 then return end

        local model = self.targetPlr.InHand:FindFirstChildOfClass("Model")
        if model then 
            if model:FindFirstChild("Data") ~= nil then
                require(model.Data).Softblocked = true
                task.delay(0.8, function() require(model.Data).Softblocked = false end)
            end
        else _itemHandler.DropItemsAndReset(self.targetPlr) end

        if rs.RemoteEvents.Injuries.CheckForAdrenalineRush:Invoke(self.targetPlr) == true then
            if string.find(self.target.Name, "Left") then LimbHitDebuffs.PlayAnimation(self, "FlinchLeft")
            elseif string.find(self.target.Name, "Right") then LimbHitDebuffs.PlayAnimation(self, "FlinchRight")
            else LimbHitDebuffs.PlayAnimation(self, "FlinchTorso") end
        else
            if string.find(self.target.Name, "Left") then LimbHitDebuffs[InjuriesHelpers.GetLimbType(self.target)](self, true)
            elseif string.find(self.target.Name, "Right") then LimbHitDebuffs[InjuriesHelpers.GetLimbType(self.target)](self, false)
            else LimbHitDebuffs["Torso"](self) end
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

        InjuriesHelpers.ApplyLimbDebuff(self)

        if self.mainCause then
            local playerData = require(self.targetPlr.PlayerData)
            local hitCounter = playerData["HitBy"][self.plrInflicter]
            if hitCounter == nil then playerData.HitBy[self.plrInflicter] = 1
            else playerData.HitBy[self.plrInflicter] += 1 end
        end

        if self.targetPlr ~= nil then sss.ServerBindables.Injuries.InjuryCreated:Fire(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent)) end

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

        InjuriesHelpers.ApplyLimbDebuff(self)

        if self.targetPlr ~= nil then sss.ServerBindables.Injuries.InjuryCreated:Fire(self.targetPlr, InjuriesHelpers.GetAllDamageForBody(self.target.Parent)) end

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