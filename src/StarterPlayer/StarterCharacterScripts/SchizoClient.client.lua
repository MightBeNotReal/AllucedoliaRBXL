local rns =     game:GetService("RunService")
local pls =     game:GetService("Players")
local RS =      game:GetService("ReplicatedStorage")
local SS =      game:GetService("SoundService")
local ts =      game:GetService("TweenService")
local cs =      game:GetService("CollectionService")

local player =  pls.LocalPlayer
local char =    player.Character

local currentCamera = workspace.CurrentCamera

local sounds =  RS:WaitForChild("SchizoItems"):WaitForChild("StrangeSounds")
local events =  RS:WaitForChild("RemoteEvents")

local corpseJumpskarDebounce = 0
local corpsesToTrack = {}

local angle = 0.68

local gui = player.PlayerGui
local panicScreen = gui.PanicEffect

events.Schizo.SchizoEvent.OnClientEvent:Connect(function(EventType)
	if EventType == "StrangeSound" then
		local rndnumber = math.random(1, 12)
		local sound = "StrangeSound".. rndnumber
		local sounditem = sounds:FindFirstChild(sound)

		SS:PlayLocalSound(sounditem)
	end
end)

events.CSNS.CSNSMassMessageEvent.OnClientEvent:Connect(function(messageType, target: Player)
	if messageType == "CrewmateDeath" then
		if target.Character == nil then return end

		corpsesToTrack[target] = target.Character

		for _, v in target.Character:GetDescendants() do
			if v:IsA("BasePart") and v.Name ~= "Torso" then
				cs:AddTag(v, "IgnoreRaycast_Corpse")
			end
		end
	end
end)

rns.Heartbeat:Connect(function(deltaTime)
	if corpseJumpskarDebounce > 0 then
		corpseJumpskarDebounce -= deltaTime
	end

	for i, corpse in pairs(corpsesToTrack) do
		local unit = ((corpse.HumanoidRootPart.Position - char.Head.Position) * Vector3.new(1,0,1)).Unit
		local lookVector = char.Head.CFrame.LookVector * Vector3.new(1,0,1)

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = {char, cs:GetTagged("IgnoreRaycast_Corpse")}

		local result = workspace:Raycast(char.Head.Position, (corpse.Torso.Position - char.Head.Position).Unit * 24, params)
		local passed = false

		if result ~= nil then 
			passed = result.Instance.Name == "Torso" 
		end
		
		if lookVector:Dot(unit) > angle and passed then
			RS.RemoteEvents.Schizo.CorpseSpotted:FireServer()

			corpseJumpskarDebounce = 12
			corpsesToTrack[i] = nil

			task.spawn(function()
				for ii = 0, 1.2, 0.12 do
					local goal = CFrame.lookAt(currentCamera.CFrame.Position, corpse.HumanoidRootPart.Position)
					local newCF = currentCamera.CFrame:Lerp(goal, ii)
					currentCamera.CFrame = newCF
					
					rns.RenderStepped:Wait()
				end
			end)
			ts:Create(currentCamera, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { FieldOfView = 57 }):Play()

			local vertPanicEffect = panicScreen.PanicEffectVerticalShoot
			local horzPanicEffect = panicScreen.PanicEffectHorizontalShoot
	
			vertPanicEffect.ImageTransparency = 0
			horzPanicEffect.ImageTransparency = 0
	
			task.delay(3, function()
				ts:Create(vertPanicEffect, TweenInfo.new(6, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				ts:Create(horzPanicEffect, TweenInfo.new(6, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				
				ts:Create(currentCamera, TweenInfo.new(6, Enum.EasingStyle.Exponential), { FieldOfView = 70 }):Play()
			end)
		end
	end
end)