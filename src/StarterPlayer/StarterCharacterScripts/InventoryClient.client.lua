-- Services and systems
local uis =                game:GetService("UserInputService")
local rns =                game:GetService("RunService")
local rs =                 game:GetService("ReplicatedStorage")
local ts =                 game:GetService("TweenService")

local pl =                 game:GetService("Players").LocalPlayer

local TextGlitcher =       require(rs.TextGlitchEffect)
local _itemInfo =          require(rs.ItemInfo.ItemInfo)
local _animate =           require(rs.AnimatingModule)

local _static =            require(rs.StaticModule)
local sef =                nil

-- Inventory data
local sounds =             rs.Sounds.Inventory

local PDAOutState =        false
local animated =           false
local combatMode =         false
local blocked =            false

local orientirLol =        nil

local debounce =           0

local Triggers =           {}

-- Body data
local character =          script.Parent
local Humanoid =           character:WaitForChild("Humanoid")

local mouse =              pl:GetMouse()
local camera =             workspace.CurrentCamera

local originCameraCFrame = nil
local recordedPrimary =    nil
local recordedSecondary =  nil

-- PDA
local PDA =                character:WaitForChild("InventoryPDA")
local PDAScreen =          pl.PlayerGui.PDAUI

local InventoryGUI =       PDAScreen.Inventory
local DataFrame =          InventoryGUI.DataContainer.ActuallyData

local animationTask =      nil

local maxDegree = math.rad(24)

local currentAnimTrack = nil

local animatedItems = {}

-- Events
local InventoryEvent =     rs.RemoteEvents.Inventory.InventoryEvent
local PDAPullOutEvent =    rs.RemoteEvents.Inventory.PDAPullOutEvent

local SecondaryWeaponRec = rs.RemoteEvents.Weapons.ClientBindables.SecondaryWeaponSet

-- Static effect
local Textures = {
	268592485,
	268592462,
	268592427,
	268590007,
}
local Frames = {}

local FramesToWait = 3

for _, v in pairs(Textures) do
	local ImageLabel = Instance.new("ImageLabel")
	ImageLabel.Image = "http://www.roblox.com/asset/?id="..v
	ImageLabel.BackgroundTransparency = 1
	ImageLabel.ImageTransparency = 0.27
	ImageLabel.Visible = true
	ImageLabel.Size = UDim2.new(1, 0, 1, 0)
	ImageLabel.Parent = pl.PlayerGui.PDAUI.CornerEffects
	Frames[#Frames+1] = ImageLabel
end

pl.PlayerGui.PDAUI.Adornee = character:WaitForChild("InventoryPDA").ScreenPart
PDA.ScreenPart.AUTHORITY:Destroy()

local function PlayCameraPullOutTween(cframe, speed, returnValue)
	camera.CameraType = Enum.CameraType.Scriptable
	
	local tween = 
		ts:Create(camera, TweenInfo.new(speed, Enum.EasingStyle.Quad), { CFrame = cframe })
	
	orientirLol = cframe
	tween:Play()

	tween.Completed:Wait()
	
	if returnValue then
		Humanoid.AutoRotate = true
		
		PDAPullOutEvent:FireServer(character)
		
		camera.CameraType = Enum.CameraType.Custom
		
	else
		animated = true

	end
end

local function PlayPDAStartupAnim()
	local targetValues = {}

	for _, v in pairs(PDAScreen:GetDescendants()) do
		if v:IsA("UIStroke") then
			v.Transparency = 1
		elseif v:IsA("Frame") or v:IsA("TextBox") and v.BackgroundTransparency ~= 1 then
			if v.BackgroundColor3 ~= Color3.new(255, 255, 255) then
				targetValues[v] = v.BackgroundTransparency
			end

			v.BackgroundTransparency = 1
		end
	end
	
	PDA.PDAStartup1Sound:Play()
	PDAScreen.Enabled = true
	
	local tableS = {
		["TrailStatic"] = 600, -- 600
		["GUIBlink"] = 120, -- 120
		["GUIJump"] = 100, -- 100
		["Blackout"] = 30, -- 30 
		["ERROR"] = 1 -- 1 :t 851
	}
	sef = _static.new(200, 9999, PDAScreen.Inventory, tableS, { updateRate = 5 }) 
	sef:Play()

	for _, v in pairs(PDAScreen:GetDescendants()) do
		if v:IsA("UIStroke") then
			ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { Transparency = 0 }):Play()
		elseif v:IsA("Frame") or v:IsA("TextBox") or v:IsA("TextLabel") then
			if targetValues[v] ~= nil then
				ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = targetValues[v] }):Play()
			else
				ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = 0 }):Play()
			end
		end
	end

	task.wait(0.8)
	
	PDA.PDAStartup2Sound:Play()
	task.wait(math.random(50, 80) / 100)
	
	pl.PlayerGui.PDAUI.TheIcon.Visible = true
	
	task.wait(math.random(150, 200) / 100)
	
	PDA.PDAStartup3Sound:Play()
	pl.PlayerGui.PDAUI.TheIcon.Visible = false
	
	task.wait(math.random(50, 80) / 100)

	for _, v in pairs(PDAScreen.Inventory:GetDescendants()) do
		if v:IsA("UIStroke") then
			v.Transparency = 1
		elseif v:IsA("Frame") and v.BackgroundTransparency ~= 1 then
			if v.BackgroundColor3 ~= Color3.new(255, 255, 255) then
				targetValues[v] = v.BackgroundTransparency
			end
		
			v.BackgroundTransparency = 1
		elseif (v:IsA("TextLabel") or v:IsA("TextButton")) and v.BackgroundTransparency ~= 1 then
			if v.BackgroundColor3 ~= Color3.new(255, 255, 255) then
				targetValues[v] = v.BackgroundTransparency
			end

			v.BackgroundTransparency = 1
		elseif v:IsA("ViewportFrame") then
			v.ImageTransparency = 1
		end
	end
	
	PDA.PDAWorking:Play()
	
	PDAScreen.Inventory.Visible = true

	for _, v in pairs(PDAScreen.Inventory:GetDescendants()) do
		if v:IsA("UIStroke") then
			ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { Transparency = 0 }):Play()
		elseif v:IsA("Frame") then
			if not v:HasTag("DoNotDoIt") then
				if targetValues[v] ~= nil then
					ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = targetValues[v] }):Play()
				else
					ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = 0 }):Play()
				end
			end
		elseif v:IsA("TextLabel") or v:IsA("TextButton") then
			if not v:HasTag("DoNotDoIt") then
				if targetValues[v] ~= nil then
					ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = targetValues[v] }):Play()
				else
					ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { BackgroundTransparency = 0 }):Play()
				end
			end
		elseif v:IsA("ViewportFrame") then
			ts:Create(v, TweenInfo.new(1, Enum.EasingStyle.Linear), { ImageTransparency = 0 }):Play()
		end
	end
end

local function OnInput(input, Chat)
	if Chat or blocked then return end
	if pl.InHand:FindFirstChildOfClass("Model") ~= nil then return end

	if pl.Character:FindFirstChild("RadioInhand") then return end
	if PDAScreen:FindFirstChild("ERROR") and PDAScreen.ERROR.Visible then return end

	local GetKeyCode = input.KeyCode
	if GetKeyCode == Enum.KeyCode.Q then
		if (not PDAOutState and Humanoid.WalkSpeed == 0) or pl.InHand:FindFirstChildOfClass("BoolValue") then return end
		if 0 < debounce or combatMode then return end
		
		if currentAnimTrack ~= nil then
			currentAnimTrack:Stop(0.3)
			currentAnimTrack:Destroy()
		end
		
		local anim = nil
		if PDAOutState then
			anim = Humanoid.Animator:LoadAnimation(script.PDAPullBack)
			anim.Priority = Enum.AnimationPriority.Action2
			
			currentAnimTrack = anim

			animated = false
			
		else
			anim = Humanoid.Animator:LoadAnimation(script.PDAPullOut)
			anim.Priority = Enum.AnimationPriority.Action2
			
			currentAnimTrack = anim
			
		end
		
		anim:Play(0.3)
		
		PDAOutState = not PDAOutState
		debounce = 1.7
		
		currentAnimTrack.Stopped:Once(function()
			if PDAOutState then
				PDAPullOutEvent:FireServer(character)
				
				recordedSecondary = script.Parent:WaitForChild("WeaponsClient"):GetAttribute("SecondaryWeapon")
				SecondaryWeaponRec:Fire(pl, nil, true)
				
				currentAnimTrack:Play(0, 1, 0)
				currentAnimTrack.TimePosition = currentAnimTrack.Length - 0.0001
				
				task.wait(math.random(30, 40) / 100)
				
				Humanoid.AutoRotate = false
				
				originCameraCFrame = camera.CFrame
				PlayCameraPullOutTween(character.InventoryPDA.Camera.CFrame, 0.4, false)
				
				animationTask = task.spawn(PlayPDAStartupAnim)
				
			else
				SecondaryWeaponRec:Fire(pl, recordedSecondary, true)
				
				if originCameraCFrame ~= nil then
					PlayCameraPullOutTween(originCameraCFrame, 0.4, true)
				end
				
				task.cancel(animationTask)
				sef:ModifyLifetime(0)
				
				PDAScreen.Enabled = false
				PDAScreen.Inventory.Visible = false
				
				pl.PlayerGui.PDAUI.TheIcon.Visible = false

				PDA.PDAStartup2Sound:Stop()
				PDA.PDAStartup3Sound:Stop()

				ts:Create(PDA.PDAWorking, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
				ts:Create(PDA.PDAStartup1Sound, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
	
				task.wait(0.5)

				PDA.PDAWorking:Stop()
				PDA.PDAWorking.Volume = 0.5
				
				PDA.PDAStartup1Sound:Stop()
				PDA.PDAStartup1Sound.Volume = 0.5
			end
		end)
	end
end

local function LoadUpActions(Action, trigger, ItemName)
	local actionEvent = Action.Action

	table.insert(Triggers, trigger:Once(function()
		sounds:WaitForChild("ClickSound"):Play()
		
		if actionEvent:IsA("RemoteEvent") then
			actionEvent:FireServer(ItemName)
		elseif actionEvent:IsA("BindableEvent") then
			actionEvent:Fire(pl, ItemName)
		end

		if Action.ConsumeItem  then
			local itemToDestroy = pl.PlayerGui.PDAUI.Inventory.ItemFrame.ItemList:FindFirstChild(ItemName)
			if itemToDestroy then itemToDestroy:Destroy() end

			UpdateItemInfo("None")
		end

		if Action.DisablesPDA then
			animated = false

			UpdateItemInfo("None")

			PDAOutState = not PDAOutState
			debounce = 1.7
			
			local animation = character:FindFirstChild("PDAPullOut")
			if not animation then
				animation = Instance.new("Animation")
				animation.Name = "PDAPullOut"
				animation.Parent = character

				animation.AnimationId = "rbxassetid://16345519656"
			end

			local anim = Humanoid:WaitForChild("Animator"):LoadAnimation(animation)
			anim.Priority = Enum.AnimationPriority.Action
			
			for _, v in pairs(Humanoid.Animator:GetPlayingAnimationTracks()) do
				v:Stop()
			end

			anim:Play(0, 1, -1)
			
			SecondaryWeaponRec:Fire(pl, recordedSecondary, true)
			
			PlayCameraPullOutTween(originCameraCFrame, 0.4, true)
			sef:ModifyLifetime(0)

			task.cancel(animationTask)

			PDAScreen.Enabled = false
			PDAScreen.Inventory.Visible = false

			pl.PlayerGui.PDAUI.TheIcon.Visible = false

			ts:Create(PDA.PDAWorking, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
			ts:Create(PDA.PDAStartup1Sound, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()

			task.wait(0.5)

			PDA.PDAWorking:Stop()
			PDA.PDAWorking.Volume = 0.5

			PDA.PDAStartup1Sound:Stop()
			PDA.PDAStartup1Sound.Volume = 0.5
		end
	end))
end

function UpdateItemInfo(ItemName, _data)
	if ItemName == "None" then
		task.spawn(function()
			TextGlitcher.new("[UNKNOWN]", DataFrame.ItemName, { TweenInfo = TweenInfo.new(1), 
			Reversed = false, SingleGlitch = false, MaintainEndTextAfterGlitch = true, Suffix = "|" }):GlitchText("Suffix")
		end)

		task.spawn(function()
			TextGlitcher.new("NO OBJECT DATA RECORDED", DataFrame.ItemDesc, {
				TweenInfo = TweenInfo.new(1), Reversed = false, SingleGlitch = false }):GlitchText()
		end)
		
		DataFrame.Action1.Visible = false
		DataFrame.Action1.Text = ""
		
		DataFrame.Action2.Visible = false
		DataFrame.Action2.Text = ""
		
		DataFrame.Action3.Visible = false
		DataFrame.Action3.Text = ""
		
		DataFrame.Action4.Visible = false
		DataFrame.Action4.Text = ""
	else
		task.spawn(function()
			TextGlitcher.new(_data.Name, DataFrame.ItemName, { TweenInfo = TweenInfo.new(1.4), 
			Reversed = false, SingleGlitch = false, MaintainEndTextAfterGlitch = true, Suffix = "|" }):GlitchText("Suffix")
		end)

		task.spawn(function()
			TextGlitcher.new(_data.Description, DataFrame.ItemDesc, { TweenInfo = TweenInfo.new(1.4), 
			Reversed = false, SingleGlitch = false }):GlitchText()
		end)
		
		for i, v in Triggers do
			v:Disconnect()
			Triggers[i] = nil
		end

		local Action1Item = _data["Action1"]
		if Action1Item then
			DataFrame.Action1.Visible = true
			DataFrame.Action1.Active = false

			task.spawn(function()
				TextGlitcher.new(_data.Action1.Name, DataFrame.Action1, {
					TweenInfo = TweenInfo.new(0.8), Reversed = false, SingleGlitch = false }):GlitchText()
				DataFrame.Action1.Active = true
			end)

			LoadUpActions(Action1Item, DataFrame.Action1.MouseButton1Click, ItemName)
		else
			DataFrame.Action1.Visible = false
			DataFrame.Action1.Active = true
		end

		local Action2Item = _data["Action2"]
		if Action2Item then
			DataFrame.Action2.Visible = true
			DataFrame.Action2.Active = false

			task.spawn(function()
				TextGlitcher.new(_data.Action2.Name, DataFrame.Action2, {
					TweenInfo = TweenInfo.new(0.8), Reversed = false, SingleGlitch = false }):GlitchText()
				DataFrame.Action2.Active = true
			end)

			LoadUpActions(Action2Item, DataFrame.Action2.MouseButton1Click, ItemName)
		else
			DataFrame.Action2.Visible = false
			DataFrame.Action2.Active = true
		end

		local Action3Item = _data["Action3"]
		if Action3Item then
			DataFrame.Action3.Visible = true
			DataFrame.Action3.Active = false

			task.spawn(function()
				TextGlitcher.new(_data.Action3.Name, DataFrame.Action3, {
					TweenInfo = TweenInfo.new(0.8), Reversed = false, SingleGlitch = false }):GlitchText()
				DataFrame.Action3.Active = true
			end)

			LoadUpActions(Action3Item, DataFrame.Action3.MouseButton1Click, ItemName)
		else
			DataFrame.Action3.Visible = false
			DataFrame.Action3.Active = true
		end

		local Action4Item = _data["Action4"]
		if Action4Item then
			DataFrame.Action4.Visible = true
			DataFrame.Action4.Active = false

			task.spawn(function()
				TextGlitcher.new(_data.Action4.Name, DataFrame.Action4, {
					TweenInfo = TweenInfo.new(0.8), Reversed = false, SingleGlitch = false }):GlitchText()
				DataFrame.Action4.Active = true
			end)

			LoadUpActions(Action4Item, DataFrame.Action4.MouseButton1Click, ItemName)
		else
			DataFrame.Action4.Visible = false
			DataFrame.Action4.Active = true
		end
	end
end

-- TODO: PRIMARY RECORDING

rs.RemoteEvents.Weapons.ClientBindables.SecondaryWeaponSet.Event:Connect(function(player, itemName, recorded)
	if player ~= pl or recorded == true then return end
	
	recordedSecondary = itemName
end)

PDAPullOutEvent.OnClientEvent:Connect(function()
	if not PDAOutState then return end

	if currentAnimTrack ~= nil then
		currentAnimTrack:Stop(0.3)
		currentAnimTrack:Destroy()
	end

	local anim = Humanoid.Animator:LoadAnimation(script.PDAPullBack)
	anim.Priority = Enum.AnimationPriority.Action2
	
	currentAnimTrack = anim
	animated = false

	anim:Play(0.3)

	SecondaryWeaponRec:Fire(pl, recordedSecondary, true)
				
	if originCameraCFrame ~= nil then
		PlayCameraPullOutTween(originCameraCFrame, 0.4, true)
	end
	
	task.cancel(animationTask)
	sef:ModifyLifetime(0)
	
	PDAScreen.Enabled = false
	PDAScreen.Inventory.Visible = false
	
	pl.PlayerGui.PDAUI.TheIcon.Visible = false

	PDA.PDAStartup2Sound:Stop()
	PDA.PDAStartup3Sound:Stop()

	ts:Create(PDA.PDAWorking, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()
	ts:Create(PDA.PDAStartup1Sound, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()

	task.wait(0.5)

	PDA.PDAWorking:Stop()
	PDA.PDAWorking.Volume = 0.5
	
	PDA.PDAStartup1Sound:Stop()
	PDA.PDAStartup1Sound.Volume = 0.5
end)

InventoryEvent.OnClientEvent:Connect(function(ItemName) 
	local ItemButton = pl.PlayerGui.PDAUI.Inventory.ItemFrame.ItemList:FindFirstChild("Sample"):Clone()
	local ItemFrame = rs.InventoryFrames:FindFirstChild(ItemName):Clone()
	local _data = _itemInfo[ItemName]

	ItemButton.Name = ItemName
	ItemButton.ItemName.Text = _data.Name
	ItemButton.Parent = pl.PlayerGui.PDAUI.Inventory.ItemFrame.ItemList
	ItemFrame.Parent = ItemButton.ViewportFrame
	ItemButton.Visible = true

	ItemButton.MouseEnter:Connect(function()
		ts:Create(ItemButton.ItemName, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { TextTransparency = 0 }):Play()
	end)

	ItemButton.MouseLeave:Connect(function()
		ts:Create(ItemButton.ItemName, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { TextTransparency = 1 }):Play()
	end)

	ItemButton.MouseButton1Click:Connect(function() 
		sounds:WaitForChild("ClickSound"):Play()
		UpdateItemInfo(ItemName, _data)
	end)
end)

uis.InputBegan:Connect(OnInput)

rns.RenderStepped:Connect(function()
	if not animated then return end

	local mp = Vector2.new(mouse.X, mouse.Y)
	local centre = Vector2.new(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2)
	local difference = mp - centre
	
	local outcome = 
		Vector2.new((difference.Y / centre.Y) * maxDegree, (difference.X / centre.X) * maxDegree)
	
	ts:Create(camera, TweenInfo.new(0.1), { CFrame = orientirLol * CFrame.Angles(-outcome.X, -outcome.Y, 0) }):Play()

	orientirLol = character.InventoryPDA.Camera.CFrame
end)

rs.RemoteEvents.Weapons.ClientBindables.CombatMode.Event:Connect(function(player, state)
	if player.Name ~= pl.Name then return end
	
	combatMode = state
end)

pl.Inventory.ChildAdded:Connect(function(child)
	if child.Name == "DC-17Manual" and table.find(animatedItems, "DC-17Manual") == nil then
		table.insert(animatedItems, "DC-17Manual")
		blocked = true

		local callback = Instance.new("BindableEvent")
		_animate.new("rbxassetid://18189557586", character:FindFirstChildOfClass("Humanoid").Animator, { speed = 0.7, eventCallback = _animate.AnimationEvents.Keyframe,
	        targetKeyframe = "PullBack", callbackEvent = callback }):Play(0.6)

		local sCallback = rs.RemoteEvents.ItemActions.UpdatePickupAnim:InvokeServer("DC-17Manual")
		callback.Event:Once(function() 
			blocked = false 
			
			sCallback:FireServer()

			callback:Destroy()
		end)
	end
end)

pl.Inventory.ChildRemoved:Connect(function(child)
	if PDAScreen:FindFirstChild("Inventory") == nil then return end

	local item = PDAScreen.Inventory.ItemFrame.ItemList:FindFirstChild(child.Name)
	if item then
		item:Destroy()
	end
end)

pl.WeightInt.Changed:Connect(function()
	if pl.WeightInt.Value == 0 then
		pl.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " [No secondary equipment detected]"
	else
		pl.PlayerGui.PDAUI.Inventory.WeightLabel.Text = " Weight: ".. string.format("%.3f", pl.WeightInt.Value).. " kg"
	end
end)

Humanoid.Died:Connect(function()
	if originCameraCFrame ~= nil then
		PlayCameraPullOutTween(originCameraCFrame, 0.4, true)
	end
				
	if animationTask ~= nil then task.cancel(animationTask) end
	
	PDAScreen.Enabled = false
	PDAScreen.Inventory.Visible = false
	
	pl.PlayerGui.PDAUI.TheIcon.Visible = false

	PDA.PDAStartup2Sound:Stop()
	PDA.PDAStartup3Sound:Stop()

	ts:Create(PDA.PDAWorking, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Volume = 0 }):Play()

	PDA.PDAWorking:Stop()
	PDA.PDAWorking.Volume = 0.5
	
	PDA.PDAStartup1Sound:Stop()
	PDA.PDAStartup1Sound.Volume = 0.5

	task.wait(0.5)

	PDA.PDAWorking.Volume = 0.5
end)

rns.Heartbeat:Connect(function(deltaTime)
	if debounce > 0 then debounce -= deltaTime end
end)

while true do
	local Last = nil
	for _, v in pairs(Frames) do
		if Last ~= nil then
			Last.Visible = false
		end
		v.Visible = true
		Last = v
		for _ = 1, FramesToWait do rns.RenderStepped:Wait() end
	end
	Last.Visible = false
end