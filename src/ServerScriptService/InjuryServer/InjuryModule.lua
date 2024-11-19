local pls = game:GetService("Players")
local RunService = game:GetService("RunService")
local sss = game:GetService("ServerScriptService")
local rs  = game:GetService("ReplicatedStorage")

local _ = require(rs.TheGreatHandler)
local service = _.RegisterService("Injuries.Handling")

local unpack = task.spawn(_.UnpackService())

local _sparkles = unpack("SparklesFactory")
local HashSet = unpack("HashSet")

local _walkState = unpack("WalkStateManager")
local _itemHandler = unpack("Items")

local _pewpewHandler = unpack("Weapons")

local sounds = rs.Sounds.Injuries

local bleedingCoroutines = {}
local storedLimbDatas: {LimbData} = {}

local canApplyIntegralBleed = {"Torso", "Head"}

local unrogueRoles = {"SEC", "WRT"}

--* Enums here
local DamageTypes = {
    Piercing = 1,
    NotPiercing = 2,
    Bleeding = 3,
    BleedingButInternal = 4
}

export type InjuryProto = {
    damageType: number,
    damage: number,
    bleedingDamage: number,
    bleedingDamageSoft: number,
    plrInflicter: Player,
    target: BasePart,
    targetData: LimbData,
    targetHum: Humanoid,
    targetPlr: Player,
    bleedingStage: number,
    direct: boolean,
    mainCause: boolean
}

export type LimbData = {
    limb: BasePart,
    injuries: {InjuryProto},
    integrity: number,
    gibbed: boolean
}

--#region Animating, Flinching and Death Animations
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

        return lookVec:Dot(inflicterPosition) < -0.17
    end

    LimbHitDebuffs.PlayAnimation = function(self, anim, responseEvent): ()
        local speed = 1
        if string.find(anim, "pain") then speed = 0.24 end

        if LimbHitDebuffs.GetReverseState(self) == true and string.find(anim, "Flinch") then anim = anim.. "Reverse" end

        local animating = rs.RemoteEvents.Animating
        animating.new:FireClient(self.targetPlr, anim, AnimationsTable[anim], self.targetHum.Animator, {
            speed = speed, eventCallback = 1, responseEvent = responseEvent, priority = Enum.AnimationPriority.Action2 })

        animating.Play:FireClient(self.targetPlr, anim, 0.01 / speed)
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
                service:FirePromiseExclusively(self.targetPlr, "FlashlightDropped")
                
            elseif self.targetPlr.Character:FindFirstChild("RadioInhand") then
                thing = self.targetPlr.Character.RadioInhand

                thing.WeldConstraint:Destroy()
                thing.Parent = workspace

                thing.CFrame = self.targetPlr.Character["Left Arm"].CFrame + self.targetPlr.Character["Left Arm"].CFrame.LookVector * -2
                service:FirePromiseExclusively(self.targetPlr, "RadioDropped")
            end
            
            rs.RemoteEvents.Weapons.PlayLocalAnimEvent:FireClient(self.targetPlr, "HandOccupy", "Stop", { transitionTime = 0.4 })
            local weaponInhand = self.targetPlr.InHand:FindFirstChildOfClass("Model")
            if weaponInhand then
                if require(sss.WeaponsServer.WeaponData).GetWeaponType(weaponInhand.Name) ~= nil then
                    task.delay(0.4, function() require(weaponInhand.Data).Softblocked = false end)
                end
            end

            if thing then thing.Velocity = self.targetPlr.Character.HumanoidRootPart.CFrame.RightVector * -7 end

            service:FirePromiseExclusively(self.targetPlr, "Flinch", "LArm")
            LimbHitDebuffs.PlayAnimation(self, "FlinchLeft")
            task.delay(0.8, function() LimbHitDebuffs.PlayAnimation(self, "PainLArm") end)
            
            service:FirePromiseExclusively(self.targetPlr, "GunningStateUpdated", "Tough")

            local model = self.targetPlr.InHand:FindFirstChildOfClass("Model")
            if model then 
                if model:FindFirstChild("Data") == nil then _itemHandler.DropItemsAndReset(self.targetPlr)
                else
                    _pewpewHandler.ResetAnimations(self.targetPlr, self.targetPlr.Character:FindFirstChildOfClass("Tool"))

                    if require(model.Data).Aiming then _pewpewHandler.HandleAiming(self.targetPlr, self.targetPlr.Character:FindFirstChildOfClass("Tool"), false) end

                    require(model.Data).Softblocked = true
                    task.delay(1.8, function() require(model.Data).Softblocked = false end)
                end
            else _itemHandler.DropItemsAndReset(self.targetPlr) end
        else
            _itemHandler.DropItemsAndReset(self.targetPlr)
            service:FirePromiseExclusively(self.targetPlr, "Flinch", "RArm")
            LimbHitDebuffs.PlayAnimation(self, "FlinchRight")
            task.delay(0.8, function() LimbHitDebuffs.PlayAnimation(self, "PainRArm") end)
        end 

        _walkState.AddDebounce(self.targetPlr, 4)
    end

    LimbHitDebuffs["Leg"] = function(self, left): ()
        local coolEvent = Instance.new("RemoteEvent", rs)

        if left then
            service:FirePromiseExclusively(self.targetPlr, "Flinch", "LLeg")
            LimbHitDebuffs.PlayAnimation(self, "FlinchLeft")
            LimbHitDebuffs.PlayAnimation(self, "PainLLeg", coolEvent)
        else
            service:FirePromiseExclusively(self.targetPlr, "Flinch", "RLeg")
            LimbHitDebuffs.PlayAnimation(self, "FlinchRight")
            LimbHitDebuffs.PlayAnimation(self, "PainRLeg", coolEvent)
        end

        coolEvent.OnServerEvent:Once(function(player) _walkState.ChangeWalkSpeed(player, 16) coolEvent:Destroy() end)

        _walkState.ChangeWalkSpeed(self.targetPlr, 0)
        _walkState.AddDebounce(self.targetPlr, 21)
    end

    LimbHitDebuffs["Torso"] = function(self): ()
        if _walkState.GetWalkState(self.targetPlr) == 2 or _walkState.GetWalkState(self.targetPlr) == 3 then _walkState.UpdateRunningState(self.targetPlr) end

        _walkState.AddDebounce(self.targetPlr, 12)
        service:FirePromiseExclusively(self.targetPlr, "Flinch", "Torso")
        LimbHitDebuffs.PlayAnimation(self, "FlinchTorso")
    end
end
--#endregion

--#region Helpers
local InjuriesHelpers = {} do
    function InjuriesHelpers.GetAllDamageForBody(body: Model): number
        if body == nil then return 0 end

        local damage = 0
        for _, v in pairs(body:GetChildren()) do
            damage += InjuriesHelpers.GetAllDamageForLimb(v)
        end

        return damage
    end

    function InjuriesHelpers.GetAllDamageByType(body: Model, type: string) : number
        if body == nil then return 0 end

        local damage = 0
        for _, v in pairs(body:GetChildren()) do
            damage += InjuriesHelpers.GetAllDamageForLimbByType(v, type)
        end

        return damage
    end

    function InjuriesHelpers.GetAllDamageForLimb(limb: BasePart): number
        local damage = 0

        local limbData = storedLimbDatas[limb]
        if not limbData then return 0 end

        for _, vv: InjuryProto in ipairs(limbData.injuries) do
            if vv.damageType == DamageTypes["NotPiercing"] then
                damage += vv.damage * 1.75
            elseif vv.damageType == DamageTypes["Piercing"] then
                damage += vv.damage * 0.8
            else damage += vv.damage end
        end

        return damage
    end

    function InjuriesHelpers.GetAllDamageForLimbByType(limb: BasePart, type: string): number
        local damage = 0

        local limbData = storedLimbDatas[limb]
        if not limbData then return 0 end

        for _, vv: InjuryProto in ipairs(limbData.injuries) do
            if vv.damageType ~= DamageTypes[type] then continue end
            if vv.damageType == DamageTypes["NotPiercing"] then
                damage += vv.damage * 1.75
            elseif vv.damageType == DamageTypes["Piercing"] then
                damage += vv.damage * 0.8
            else damage += vv.damage end
        end

        return damage
    end

    function InjuriesHelpers.GetBleedingForLimb(limb: BasePart): number
        local damage = 0

        local limbData = storedLimbDatas[limb]
        if not limbData then return 0 end

        for _, vv: InjuryProto in ipairs(limbData.injuries) do
            if vv.damageType == DamageTypes["Bleeding"] then
                damage += vv.bleedingDamageSoft
            end
        end
    end

    function InjuriesHelpers.GetInternalBleeding(body: Model): number
        local damage = 0

        local torsoLimbData, headLimbData = storedLimbDatas[body.Torso], storedLimbDatas[body.Head]
        if not torsoLimbData or not headLimbData then return end

        for _, vv: InjuryProto in ipairs(torsoLimbData.injuries) do
            if vv.damageType == DamageTypes["BleedingButInternal"] then
                damage += vv.bleedingDamage
            end 
        end
    end

    function InjuriesHelpers.GetLimbType(limb: BasePart): string
        if string.find(limb.Name, "Leg") then return "Leg" end
        if string.find(limb.Name, "Arm") then return "Arm" end
        if limb.Name == "Head" then return "Head" end
        if limb.Name == "Torso" or limb.Name == "HumanoidRootPart" then return "Torso" end

        return "Torso"
    end

    function InjuriesHelpers.UpdateWoundBleed(injury: InjuryProto)
        bleedingCoroutines[injury] = nil

        injury.bleedingStage += 1
        if injury.damageType == DamageTypes["Bleeding"] and injury.bleedingStage > 4 then return end

        if injury.damageType == DamageTypes["Bleeding"] then
            injury.bleedingDamageSoft += math.random(-(injury.bleedingDamageSoft / 8), injury.bleedingDamageSoft  / 8)
        else injury.bleedingDamage *= math.random(1.1, 1.5) end

        if injury.targetPlr ~= nil then
            rs.RemoteEvents.Injuries.InjuryCreated:FireClient(injury.targetPlr, "Bleeding", { 
                BleedingButInternal = InjuriesHelpers.GetInternalBleeding(injury.targetPlr.Character), 
                Bleeding = InjuriesHelpers.GetAllDamageByType(injury.targetPlr.Character, "Bleeding") })
        end

        if injury.damageType == DamageTypes["Bleeding"] and injury.damage > 7 then
            local velocity = math.clamp(math.floor(injury.damage * 0.75), 4, 11)

            _sparkles.new({ CFrame = injury.target.CFrame }, { Xmin = velocity, Xmax = velocity + math.random(1, 4) }, { 
                rate = math.random(4, math.clamp(injury.damage, 4, 12)), 
                size = 0.07, 
                color = ColorSequence.new(Color3.fromRGB(170, 0, 0),Color3.fromRGB(140, 0, 0)), 
                client = injury.targetPlr,
                collideable = true, 
                trailLT = 0.07, lightEmission = 0, lifetime = 2, 
                touchedEvent = sss.ServerBindables.Injuries.BloodHitGround 
            }):Emit("Spray")

            task.delay(0.8, function()
                local sound = sounds.BleedingDroplets:Clone()
                sound.Parent = injury.target

                sound:Play()

                task.wait(sound.TimeLength + 0.4)

                sound:Destroy()
            end)
        end
        -- TODO: The funny internal bleeding animation

        InjuriesHelpers.UpdateBleeding(injury.target.Parent)
        bleedingCoroutines[injury] = 2.4 * (injury.targetData.integrity / (injury.bleedingDamageSoft + injury.bleedingDamage))
    end

    function InjuriesHelpers.UpdateBleeding(body: Model)
        local bodyBleedingDamage = 0
        local integralBleeding = InjuriesHelpers.GetInternalBleeding(body)

        for _, v in pairs(body:GetChildren()) do bodyBleedingDamage += InjuriesHelpers.GetBleedingForLimb(v) end
        
        local causeOfDeath = body:FindFirstChild("CauseOfDeath")
        if causeOfDeath then
            if integralBleeding > bodyBleedingDamage then 
                causeOfDeath.Value = "IntegralDamage"
            else causeOfDeath.Value = "Bleeding" end
        end

        bodyBleedingDamage += integralBleeding

        if InjuriesHelpers.GetAllDamageForBody(body) >= 100 then InjuriesHelpers.CreditKills(pls:GetPlayerFromCharacter(body)) end
        body.Humanoid.Health = body.Humanoid.MaxHealth - InjuriesHelpers.GetAllDamageForBody(body)
    end

    RunService.Heartbeat:Connect(function(deltaTime)
        for i, v in ipairs(bleedingCoroutines) do
            bleedingCoroutines[i] -= deltaTime
            if v <= 0 then task.spawn(InjuriesHelpers.UpdateWoundBleed(i)) end
        end
    end)

    function InjuriesHelpers.CreateRecentHitBleeding(bleeding): ()
        local bleedsAmount = bleeding.bleedingDamageSoft + bleeding.bleedingDamage
        for _ = bleedsAmount, 0, -1 do
            _sparkles.new({ CFrame = bleeding.target.CFrame }, { Xmin = 7, Xmax = 9 }, { 
                rate = math.random(1, 2), 
                size = 0.07, 
                color = ColorSequence.new(Color3.fromRGB(170, 0, 0), Color3.fromRGB(140, 0, 0)), 
                client = bleeding.targetPlr,
                collideable = true, 
                lightEmission = 0, trailLT = 0.07, lifetime = 2, 
                touchedEvent = sss.ServerBindables.Injuries.BloodHitGround
            }):Emit("Spray")
                
            task.wait(math.clamp(bleedsAmount / (bleeding.targetHum.MaxHealth - bleeding.targetHum.Health), 0.4, 2.7))
        end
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
--#endregion

--#region Damaging, Public API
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
        InjuriesHelpers.CreateRecentHitBleeding(self)

        self.targetData:Add(self)
        self.bleedingStage = 1

        if self.damage > 7 then
            local velocity = math.clamp(math.floor(self.damage * 0.75), 4, 11)

            _sparkles.new({ CFrame = self.target.CFrame }, { Xmin = velocity, Xmax = velocity + math.random(1, 4) }, { 
                rate = math.random(4, math.clamp(self.damage, 4, 12)), 
                size = 0.07, 
                color = ColorSequence.new(Color3.fromRGB(170, 0, 0),Color3.fromRGB(140, 0, 0)), 
                client = self.targetPlr,
                collideable = true, 
                trailLT = 0.07, lightEmission = 0, lifetime = 2, 
                touchedEvent = sss.ServerBindables.Injuries.BloodHitGround 
            }):Emit("Spray")

            task.delay(0.8, function()
                local sound = sounds.BleedingDroplets:Clone()
                sound.Parent = self.target

                sound:Play()

                task.wait(sound.TimeLength + 0.4)

                sound:Destroy()
            end)
        end

        InjuriesHelpers.UpdateBleeding(self.target.Parent)
        bleedingCoroutines[self] = 2.4 * (self.targetData.integrity / (self.bleedingDamageSoft + self.bleedingDamage))
    end

    InjuryApplying[4] = function(self): ()
        InjuriesHelpers.CreateRecentHitBleeding(self)

        self.targetData:Add(self)
        self.bleedingStage = 1

        --! if damage very big make some cool animation where you hurty hurty organ damage yeah COOL VIOLENCE HERE
        -- TODO

        InjuriesHelpers.UpdateBleeding(self.target.Parent)
        bleedingCoroutines[self] = 2.4 * (self.targetData.integrity / (self.bleedingDamageSoft + self.bleedingDamage))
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
        if not target.Parent:FindFirstChildOfClass("Humanoid") then return end

        local self = setmetatable({}, InjuriesActions)

        self.targetHum = target.Parent.Humanoid
        self.targetPlr = pls:GetPlayerFromCharacter(target.Parent)

        self.damage = damage
        self.damageType = damageType or InjuriesActions.DamageType.NotPiercing

        if self.damageType == 3 then self.bleedingDamageSoft = (damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health)
        elseif self.damageType == 4 then self.bleedingDamage = (damage / 5) * (self.targetHum.MaxHealth / self.targetHum.Health) end

        self.plrInflicter = plrInflicter
        self.target = target
        self.targetData = storedLimbDatas[target]
        if not self.targetData then return nil end

        if self.damageType < 3 then self.direct = true else self.direct = false end

        self.mainCause = mainCause

        InjuryApplying[damageType](self)

        return self
    end

    function InjuriesActions.RegisterLimb(limb: BasePart, integrity: number): LimbData
        local self = setmetatable({
            limb = limb,
            
            injuries = HashSet.New(),
            integrity = integrity or 50,

            gibbed = false
        }, InjuriesActions)
        storedLimbDatas[limb] = self

        return self
    end

    function InjuriesActions.BodyFallSound(plrTarget: Player): ()
        local char = plrTarget.Character
        if not char then return end

        local events = HashSet.New()
        for _, v in pairs(char:GetChildren()) do
            if v:IsA("BasePart") then
                events:Add(v.Touched:Connect(function()
                    local sound = rs.Sounds.Injuries.BodyImpact["BodyImpact".. math.random(1, 5)]:Clone()
                    sound.Parent = v

                    sound:Play()

                    for _, vv in ipairs(events) do vv:Disconnect() end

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
--#endregion

service:GivePromise("Flinch")
service:GivePromise("InjuryCreated")

service:Init(InjuriesActions)
return InjuriesActions