local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local cs = game:GetService("CollectionService")
local rs = game:GetService("ReplicatedStorage")
local ls = game:GetService("Lighting")
local ts = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local _lightDetect = require(rs.LightDetectorModule)

local pl = pls.LocalPlayer
local char = pl.Character

local gui = pl.PlayerGui

local deathGui = gui.DeathGUI
local jumpskarGui = gui.JumpskarGUI

local proximityPrompts = {}
local trackedWeapons = {}

local funnyCounter = 0

local currentCamera = workspace.CurrentCamera

local _camera = require(script.Parent:WaitForChild("MovementClient").CameraManager) 
local ctask = nil

local errorColorCorrect = ls.ErrorColorCorrection
local scaryDarkEffect = ls.SCARYDARKEFFECT
local blur = ls.GOINGBALLISTIC

local weaponNames = {
    "DC-17",
    "MKAR-35"
}

local safeWeaponTexts = {
    "Grab?..",
    "Pick up?..",
    "I don't need it.",
    "Why?",
    "No need.",
    "I am safe.",
    "I don't have to."
}

local unsafeWeaponNames = {
    "SAFETY",
    "PEACE",
    "HER GIFT",
    "[SAFETY]",
    "THE WAY OUT",
    "THE WANTED"
}

local unsafeWeaponTexts = {
    "I NEED IT",
    "GET IT",
    "GRAB IT",
    "THE ONLY WAY",
    "I AM NOT SAFE",
    "USE IT",
    "PICK IT UP"
}

workspace.DescendantAdded:Connect(function(v)
    if v:HasTag("Prompt") then
        if v:IsA("ProximityPrompt") then
            table.insert(proximityPrompts, v)
            if v:HasTag("WeaponPrompt") then 
                if table.find(weaponNames, v.Name) then table.insert(trackedWeapons, v.Parent) end

                if script:GetAttribute("FeelingSafe") == true then
                    v:SetAttribute("Theme", "WeaponSafe")
                    
                    if v.Parent:FindFirstChild("NameV") then
                        v.ObjectText = v.Parent.NameV.Value
                    else v.ObjectText = v.Parent.Name end
    
                    v.ActionText = safeWeaponTexts[math.random(1, #safeWeaponTexts)]
                else
                    v:SetAttribute("Theme", "WeaponUnsafe")
                    v.ObjectText = unsafeWeaponNames[math.random(1, #unsafeWeaponNames)]
                    v.ActionText = unsafeWeaponTexts[math.random(1, #unsafeWeaponTexts)]
                end
            else return end
        end
    end
end)

workspace.DescendantRemoving:Connect(function(descendant)
    if descendant:HasTag("Prompt") then
        table.remove(proximityPrompts, table.find(table, descendant))
    end
end)

for _, v in pairs(cs:GetTagged("Prompt")) do
    if v:IsA("ProximityPrompt") then
        table.insert(proximityPrompts, v)
        if v:HasTag("WeaponPrompt") and table.find(weaponNames, v.Name) then table.insert(trackedWeapons, v.Parent) else continue end
    end
end

script:GetAttributeChangedSignal("FeelingSafe"):Connect(function()
    -- TODO: implement sanity check

    for _, v in pairs(proximityPrompts) do
        if v:HasTag("WeaponPrompt") and v:HasTag("ItemPrompt") == false then
            if script:GetAttribute("FeelingSafe") == true then
                v:SetAttribute("Theme", "WeaponSafe")
                
                if v.Parent:FindFirstChild("NameV") then
                    v.ObjectText = v.Parent.NameV.Value
                else v.ObjectText = v.Parent.Name end

                v.ActionText = safeWeaponTexts[math.random(1, #safeWeaponTexts)]
            else
                v:SetAttribute("Theme", "WeaponUnsafe")
                v.ObjectText = unsafeWeaponNames[math.random(1, #unsafeWeaponNames)]
                v.ActionText = unsafeWeaponTexts[math.random(1, #unsafeWeaponTexts)]
            end
        end
    end
end)

local function DONOT(volume)
    local sound = rs.Sounds.Weapons.DONOT:Clone()
    sound.Parent = pl.Character.Head
    sound.Volume = volume

    sound:Play()

    task.wait(0.5)

    sound:Destroy()
end

local function Goobery(text, tool)
    deathGui.MainFrame.BackgroundTransparency = 1
    deathGui.Enabled = true

    deathGui.MainFrame.TheCondemned.Text = text
    deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(140, 0, 0)

    task.spawn(function()
        jumpskarGui.Static2.Visible = true
		ts:Create(jumpskarGui.Static2, TweenInfo.new(1, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(0, 0) }):Play()

        local R00, R11, R22 = 0.12, 0.12, 0.06

		errorColorCorrect.Enabled = true
		currentCamera.CameraType = Enum.CameraType.Scriptable
		local i = 0
		repeat 
			i += 1 
			
			jumpskarGui.Static1.Visible = not jumpskarGui.Static1.Visible
			errorColorCorrect.Enabled = not errorColorCorrect.Enabled

			currentCamera.CFrame = currentCamera.CFrame * CFrame.new(math.random(100, 250) / 1000, math.random(100, 250) / 1000, math.random(100, 250) / 1000, R00, 0, 0, 0, R11, 0, 0, 0, R22)
			R00 -= 0.04
			R11 -= 0.04
			R22 += 0.08

			task.wait(0.125)
		until i == 3
		currentCamera.CameraType = Enum.CameraType.Custom
        jumpskarGui.Static1.Visible = false
		jumpskarGui.Static2.Visible = false

		jumpskarGui.Static2.Position = UDim2.fromScale(0, -0.5)
    end)

    task.wait(0.4)

    if funnyCounter == 13 then
        deathGui.MainFrame.TheCondemned.Text = "JUST STOP."

        task.wait(0.4)

        rs.Sounds.Death.StaticAndGlitching:Pause()

        deathGui.Enabled = false

        deathGui.MainFrame.TheCondemned.Text = ""
        deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(222, 222, 222)

        deathGui.MainFrame.BackgroundTransparency = 0.001

    elseif funnyCounter == 14 then
        rs.RemoteEvents.Safety.ModsCensorThisGuy:FireServer(tool, "BadThoughts")

        require(pl.PlayerScripts.DeathClient.CoolTypewriter).ModifyData("Goodness", -1)
        require(pl.PlayerScripts.DeathClient.CoolTypewriter).ModifyData("Tiredness", 1)

        deathGui.MainFrame.TheCondemned.Text = "YOU REALLY WANT IT?"

        task.wait(0.4)

        pl.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.Text = "[0] NONE"
        pl.PlayerGui.WeaponRelatedUI.MainFrame.TEXT.AUTO.TextColor3 = Color3.fromRGB(140, 0, 0)
        pl.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

        rs.Sounds.Death.StaticAndGlitching:Pause()

        deathGui.Enabled = false

        deathGui.MainFrame.TheCondemned.Text = ""
        deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(222, 222, 222)

        deathGui.MainFrame.BackgroundTransparency = 0.001

        local animation = Instance.new("Animation", workspace)		
		animation.AnimationId = "rbxassetid://71948354547440"

		local anim = pl.Character.Humanoid.Animator:LoadAnimation(animation)
		anim.Priority = Enum.AnimationPriority.Action4

        anim:Play()
        anim:AdjustSpeed(0.78)

        anim.Stopped:Once(function()
            anim:Play(0, 1, 0)
            anim.TimePosition = anim.Length - .0001
        end)

        task.wait(1.4)

        local lookVector = currentCamera.CFrame.LookVector.Unit:Dot(Vector3.new(0, -1, 0))
        local change = lookVector * 78

        currentCamera.CameraType = Enum.CameraType.Scriptable
        ts:Create(currentCamera, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { 
            CFrame = currentCamera.CFrame * CFrame.Angles(math.rad(50 + change), 0, 0) }):Play()
        
        pl.PlayerGui.WeaponRelatedUI.MainFrame.Visible = true

        pl.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.Text = "[ SEMI ]"
        pl.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.TextColor3 = Color3.fromRGB(140, 0, 0)

        pl.PlayerGui.WeaponRelatedUI.STATEFrame.Visible = true
        pl.PlayerGui.WeaponRelatedUI.MainFrame.Visible = false

        ts:Create(pl.PlayerGui.WeaponRelatedUI.STATEFrame, TweenInfo.new(2), { BackgroundTransparency = 1 }):Play()
        ts:Create(pl.PlayerGui.WeaponRelatedUI.STATEFrame.STATE, TweenInfo.new(2), { TextTransparency = 1 }):Play()

        ts:Create(pl.PlayerGui.WeaponRelatedUI.STATEFrame.STATE.UIStroke, TweenInfo.new(2), { Transparency = 1 }):Play()

        ts:Create(pl.PlayerGui.WeaponRelatedUI.STATEFrame.UIGradient, TweenInfo.new(2), { Rotation = 18 }):Play()

        task.wait(5)
        
        currentCamera.CameraType = Enum.CameraType.Custom

    else
        rs.Sounds.Death.StaticAndGlitching:Pause()

        deathGui.Enabled = false

        deathGui.MainFrame.TheCondemned.Text = ""
        deathGui.MainFrame.TheCondemned.TextColor3 = Color3.fromRGB(222, 222, 222)

        deathGui.MainFrame.BackgroundTransparency = 0.001

    end
end

local funnyTexts = {
    "DO NOT.",
    "WHY?",
    "REALLY?",
    "OF COURSE.",
    "YOU CAN'T.",
    "YOU WON'T.",
    "NOT SO."
}

local funnierTexts = {
    "STOP TRYING.",
    "IT WON'T DO.",
    "WON'T HELP.",
    "YOU ARE SAFE.",
    "SCARED?",
    "AFRAID?"
}

local lastTexts = {
    "LAST CHANCE.",
    "LAST WARNING.",
    "TRY AGAIN?..",
    "IT WON'T HELP.",
    "ONE MORE TIME."
}

rs.RemoteEvents.Weapons.ClientBindables.AnotherSafetyEvent.Event:Connect(function(player, tool)
    if player ~= pl then return end

    funnyCounter += 1
    if funnyCounter == 4 then

        rs.Sounds.Death.StaticAndGlitching:Play()
        rs.Sounds.Death.StaticAndGlitching.TimePosition = math.random(1000, 16000) / 1000

        task.spawn(function() DONOT(0.7) end)
        Goobery(funnyTexts[math.random(1, 6)])

    elseif funnyCounter == 9 then

        rs.Sounds.Death.StaticAndGlitching:Play()
        rs.Sounds.Death.StaticAndGlitching.TimePosition = math.random(1000, 16000) / 1000

        task.spawn(function() DONOT(1.1) end)
        Goobery(funnierTexts[math.random(1, 5)])

    elseif funnyCounter == 13 then

        rs.Sounds.Death.StaticAndGlitching:Play()
        rs.Sounds.Death.StaticAndGlitching.TimePosition = math.random(1000, 16000) / 1000

        task.spawn(function() DONOT(1.47) end)
        Goobery(lastTexts[math.random(1, 5)])

    elseif funnyCounter == 14 then

        rs.Sounds.Death.StaticAndGlitching:Play()
        rs.Sounds.Death.StaticAndGlitching.TimePosition = math.random(1000, 16000) / 1000

        task.spawn(function() DONOT(2) end)
        Goobery("...", tool)

    end
end)

local TEXTS = {
    "[SAFETY]",
    "[SAVIOR]",
    "[WANTED]",
    "[NEEDED]",
    "[THEONE]",
    "[ONLYIT]",
    "[PLEASE]",
    "[YOUCAN]",
    "[THEWAY]",
    "[ISHERE]",
    "[ISNEAR]"
}

local function EvenlyDistributeVectors(n, centre, radiusR)
	if n == 0 then return {} end
	if n == 1 then return { centre } end
	local vecs = table.create(n)
	local phi = math.pi * (3 - math.sqrt(5))
	
	for i = 0, n - 1 do
		local y = 1 - (i / (n - 1)) * 2
		local radius = math.sqrt(1 - y * y) * radiusR
		
		local theta = phi * i
		vecs[i+1] = Vector3.new(
			(math.cos(theta) * radius) + centre.X,
			y + centre.Y,
			(math.sin(theta) * radius) + centre.Z
		)
	end
	return vecs
end

rns.Heartbeat:Connect(function()
    for _, v in pairs(trackedWeapons) do
        if script:GetAttribute("FeelingSafe") == true then return end

        local unit = ((v.Handle.Position - char.Head.Position) * Vector3.new(1,0,1)).Unit
		local lookVector = char.Head.CFrame.LookVector * Vector3.new(1,0,1)

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {char, cs:GetTagged("IgnoreRaycast_Weapon")}

		local result = workspace:Raycast(char.Head.Position, (v.Handle.Position - char.Head.Position).Unit * 24, params)
		local passed = false

		if result ~= nil then 
			passed = result.Instance.Name == "Handle" 
		end

		if lookVector:Dot(unit) > 0.68 and passed then
            table.clear(trackedWeapons)
            if true then return end --! Remove when released

            scaryDarkEffect.Enabled = true
            blur.Size = 8

            rs.Sounds.Jumpscares.SafetyIn:Play()
            rs.Sounds.Jumpscares.DOIT:Play()
            rs.Sounds.Jumpscares.SAFETY:Play()

            local models = {}
            local scaryConnect = nil
            task.spawn(function()
                local vectors = EvenlyDistributeVectors(math.random(30, 44), char.Head.Position, 47)
                for i = 1, #vectors do
                    local targetPos = vectors[i]
                    if (char.Head.Position - targetPos).Magnitude < 10 then continue end
                    
                    local light = _lightDetect.DetectLightAtPoint(targetPos)

                    if light.LightLevel > 2 then continue end

                    local scary: Model  = rs.Effects.Scary.Funny:Clone()
                    scary.PrimaryPart.CFrame = CFrame.lookAt(targetPos, char.Head.Position)
                    scary.Parent = Workspace

                    table.insert(models, scary)
                end

                scaryConnect = rns.Heartbeat:Connect(function()
                    for _, vv in models do vv.PrimaryPart.CFrame = CFrame.lookAt(vv.PrimaryPart.Position, char.Head.Position) end
                end)
            end)

			task.spawn(function()
				for ii = 0, 1.2, 0.12 do
					local goal = CFrame.lookAt(currentCamera.CFrame.Position, v.Handle.Position)
					local newCF = currentCamera.CFrame:Lerp(goal, ii)
					currentCamera.CFrame = newCF
					
					rns.RenderStepped:Wait()
				end
			end)
            ctask = _camera.new(-30, 7, TweenInfo.new(1.2, Enum.EasingStyle.Quint)):Play()
            task.delay(2, function() ctask:ModifyTweenInfo(TweenInfo.new(6, Enum.EasingStyle.Linear)) end)

            task.spawn(function()
                jumpskarGui.Static2.Visible = true
        
                local i = 0
                repeat 
                    i += 1 
                    
                    jumpskarGui.Static1.Visible = not jumpskarGui.Static1.Visible

                    jumpskarGui.SAFETY.Text = TEXTS[math.random(1, #TEXTS)]
        
                    task.wait(.25)
                until i == 24

                jumpskarGui.Static1.Visible = false
                jumpskarGui.Static2.Visible = false
        
                jumpskarGui.Static2.Position = UDim2.fromScale(0, -0.5)
            end)

            jumpskarGui.DOIT.TextTransparency = 0
            ts:Create(jumpskarGui.DOIT, TweenInfo.new(6, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(-1, 0.429) }):Play()

            jumpskarGui.SAFETY.TextTransparency = 0

            task.delay(5.9, function() 
                rs.Sounds.Jumpscares.SafetyBreak:Play()

                rs.Sounds.Jumpscares.DOIT:Stop()
                rs.Sounds.Jumpscares.SAFETY:Stop()

                ts:Create(blur, TweenInfo.new(5, Enum.EasingStyle.Circular), { Size = 2 }):Play() 

                jumpskarGui.DOIT.TextTransparency = 1
                jumpskarGui.SAFETY.TextTransparency = 1

                scaryDarkEffect.Enabled = false

                scaryConnect:Disconnect()
                for _, vvv in models do vvv:Destroy() end
            end)
		end
    end
end)