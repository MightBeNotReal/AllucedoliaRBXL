-- [[ Services and stuff
local uis = game:GetService("UserInputService")
local pls = game:GetService("Players")
local rns = game:GetService("RunService")

local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
-- ]]

-- [[ Player data
local player = pls.LocalPlayer

local primaryWeapon = nil
local secondaryWeapon = nil

local oldPrimaryWeapon = nil
local oldSecondaryWeapon = nil

local aiming = false
local combatMode = false

local camera = workspace.CurrentCamera
-- ]]

-- [[ Player GUI
local gui = player.PlayerGui
local panicHorz = gui.PanicEffect.PanicEffectHorizontalShoot
local panicVert = gui.PanicEffect.PanicEffectVerticalShoot
-- ]]

-- [[ Time/task management stuff
local debounce = 0

local connection = nil

local safetyUpdateTask = nil
local magUpdateTask = nil
local feedingUpdateTask = nil
-- ]]

-- [[ Animations 'nd stuff
local blockAnims = {
	"rbxassetid://16762920486", "rbxassetid://16725542792", "rbxassetid://16723389411", 
	"rbxassetid://16643616095", "rbxassetid://16643661830", "rbxassetid://16643667052"
}

local currentAnimation: Animation = nil
local currentAnimInstance: Animation = nil
local currentAnimTrack: AnimationTrack = nil
-- ]]

-- [[ Resource management
local trackedBullets = {}
-- ]]

player:WaitForChild("InHand").ChildAdded:Connect(function(child)
	oldPrimaryWeapon = primaryWeapon
	oldSecondaryWeapon = secondaryWeapon
	
	local item = rs.ItemInfo:FindFirstChild(child.Name)
	if item then
		combatMode = not combatMode
		
		rs.RemoteEvents.Weapons.ClientBindables.CombatMode:Fire(player, combatMode)
		
		local weapon = item:FindFirstChild("WeaponType")
		if weapon and weapon.Value == "Secondary" then
			secondaryWeapon = child.Name
			script:SetAttribute("SecondaryWeapon", secondaryWeapon)
		elseif weapon and weapon.Value == "Primary" then
			primaryWeapon = child.Name
			script:SetAttribute("PrimaryWeapon", primaryWeapon)
		end
		
		safetyUpdateTask = child.Safety.Changed:Connect(function(value)
			local modify = player.Character:FindFirstChild(child.Name)
			if modify then
				local text = "ON"
				if value then
					text = "ON"
				else
					text = "OFF"
				end
				
				modify.Model.SafetyState.SafetyState.Value.Text = "[SAFETY - ".. text.. "]"
			end
		end)
		
		magUpdateTask = child.Mag.Changed:Connect(function(value)
			local modify = player.Character:FindFirstChild(child.Name)
			if modify then
				local magCap = child.MagCap.Value
				local text = "[MAG EMPTY]"
				if value == magCap then
					text = "[FULL MAG]"
					
				elseif value > magCap / 1.2 and value ~= magCap then
					text = "[NEARLY FULL]"
					
				elseif value < magCap / 1.2 and value > magCap / 2 then
					text = "[HALFWAY FULL]"
					
				elseif value < magCap / 2 and value > 0 then
					text = "[ALMOST EMPTY]"
					
				elseif value == 0 then
					text = "[MAG EMPTY]"
					
				end
				
				modify.Model.Mag.MagState.Value.Text = text
			end
		end)
		
		feedingUpdateTask = child.Feeded.Changed:Connect(function(value)
			local modify = player.Character:FindFirstChild(child.Name)
			if modify then
				local text = "[NOT FEEDED]"
				if value then
					text = "[CHAMBER FEEDED]"
				else
					text = "[NOT FEEDED]"
				end
				
				modify.Model.MovingFrame.FeedingStateLabel.FeedingState.Value.Text = text
			end
		end)
	end
end)

player:WaitForChild("InHand").ChildRemoved:Connect(function(child)
	local itemInfo = rs.ItemInfo:FindFirstChild(child.Name)
	if not itemInfo then return end

	local weapon = itemInfo:FindFirstChild("WeaponType")
	if not weapon then return end

	primaryWeapon = oldPrimaryWeapon
	script:SetAttribute("PrimaryWeapon", primaryWeapon)
	
	secondaryWeapon = oldSecondaryWeapon
	script:SetAttribute("SecondaryWeapon", secondaryWeapon)
	
	combatMode = not combatMode
	
	rs.RemoteEvents.Weapons.ClientBindables.CombatMode:Fire(player, combatMode)
	
	if safetyUpdateTask ~= nil then
		safetyUpdateTask:Disconnect()
	end
	
	if magUpdateTask ~= nil then
		magUpdateTask:Disconnect()
	end
	
	if feedingUpdateTask ~= nil then
		feedingUpdateTask:Disconnect()
	end
end)

uis.InputBegan:Connect(function(input, Chat)
	if Chat then return end

	local GetKeyCode = input.KeyCode
	if GetKeyCode == Enum.KeyCode.One then
		print("Woops, primary weapons are not invented yet. How unfortunate!")
	elseif GetKeyCode == Enum.KeyCode.Two then
		if debounce > 0 or secondaryWeapon == nil then return end
		
		debounce = 1.7
		
		rs.RemoteEvents.Weapons.EquipSecondary:FireServer(secondaryWeapon)
	end
end)

workspace.ChildAdded:Connect(function(child)
	if child.Name ~= "Bullet" then return end
	if child:WaitForChild("Owner").Value == player then return end

	trackedBullets[child] = {0.4, player:DistanceFromCharacter(child.Position)}
end)

workspace.ChildRemoved:Connect(function(child)
	if child.Name ~= "Bullet" then return end

	if table.find(trackedBullets, child) then
		trackedBullets[child] = nil
	end
end)

rs.RemoteEvents.Weapons.GunUIUpdate.OnClientEvent:Connect(function(GUI, state)
	local fadeValue = 1
	if state then
		fadeValue = 0
	else
		fadeValue = 1
	end
	
	ts:Create(GUI.Value, TweenInfo.new(0.7), { TextTransparency = fadeValue }):Play()
	ts:Create(GUI.Value.CornerEffects.UIStroke, TweenInfo.new(0.7), { Transparency = fadeValue }):Play()
	
	if not state then
		task.wait(0.7)
	end
	GUI.Enabled = state
end)

rs.RemoteEvents.Weapons.RecoilEvent.OnClientEvent:Connect(function(intensity, increment, Time)
	for i = 0, Time, increment do
		local goal = camera.CFrame * CFrame.Angles(math.rad(intensity), math.rad(math.random(-3, 3)), 0)
		local newCF = camera.CFrame:Lerp(goal, i)
		camera.CFrame = newCF
		
		rns.RenderStepped:Wait()
	end
end)

local responseEvent = rs.RemoteEvents.Weapons.PlayLocalAnimEvent
local events = {
	["Stopped"] = function()
		currentAnimTrack.Stopped:Once(function()
			responseEvent:FireServer("Stopped")

			if currentAnimInstance ~= nil then
				currentAnimInstance:Destroy()
			end
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil
		end)
	end,
	["Ended"] = function()
		currentAnimTrack.Ended:Once(function()
			responseEvent:FireServer("Ended")

			if currentAnimInstance ~= nil then
				currentAnimInstance:Destroy()
			end
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil
		end)
	end,
	["Keyframe"] = function(info: {})
		currentAnimTrack.KeyframeReached:Once(function(keyframeName)
			if keyframeName ~= info.targetKeyframe then return end

			responseEvent:FireServer("Keyframe")

			if info.pauseOnTrigger then
				currentAnimTrack:AdjustSpeed(0)
			end
		end)
	end,
	["None"] = function()
		currentAnimTrack.Stopped:Once(function()
			if currentAnimInstance ~= nil then
				currentAnimInstance:Destroy()
			end
			currentAnimation = nil

			currentAnimTrack:Destroy()
			currentAnimTrack = nil

			PlayAnimation(0)
		end)
	end
}

local responseActions = {
	["Play"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:Stop(info.transitionTime)
			currentAnimTrack:Destroy()
		end

		local animation = Instance.new("Animation", workspace)		
		animation.AnimationId = info.animationId

		local anim = player.Character.Humanoid.Animator:LoadAnimation(animation)
		anim.Priority = Enum.AnimationPriority.Action2

		anim:Play(info.transitionTime)
		
		currentAnimation = animation
		currentAnimInstance = animation
		currentAnimTrack = anim

		events[info.trigger](info)
	end,
	["SubscribeOnEvent"] = function(info: {})
		if currentAnimTrack ~= nil then
			events[info.trigger](info)
		end
	end,
	["Pause"] = function()
		if currentAnimTrack ~= nil then
			currentAnimTrack:AdjustSpeed(0)
		end
	end,
	["Resume"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:AdjustSpeed(info.speed)
		end
	end,
	["Stop"] = function(info: {})
		if currentAnimTrack ~= nil then
			currentAnimTrack:Stop(info.transitionTime)
			currentAnimTrack:Destroy()
		end

		if currentAnimInstance ~= nil then
			currentAnimInstance:Destroy()
		end
		currentAnimation = nil
	end
}

rs.RemoteEvents.Weapons.PlayLocalAnimEvent.OnClientEvent:Connect(function(action: string, info: {})
	responseActions[action](info)
end)

rs.RemoteEvents.Weapons.ClientBindables.AnotherAimingEvent.Event:Connect(function(state)
	aiming = state
end)

rs.RemoteEvents.Weapons.ClientBindables.SecondaryWeaponSet.Event:Connect(function(pl, itemName, recorded)
	if player ~= pl or recorded ~= true then return end
	
	secondaryWeapon = itemName
end)

function PlayAnimation(offsetTransition: nil)
	if combatMode then
		local Humanoid = player.Character.Humanoid

		local animation = nil
		local transitionTime = 0.2
		if Humanoid.MoveDirection.Magnitude > 0 then
			if aiming then
				animation = script.AimIdleSecondary
				transitionTime = 0.2
			else
				if Humanoid.WalkSpeed > 16 then
					animation = script.SecondaryRunning
					transitionTime = 0.6
				else
					animation = script.IdleSecondary
					transitionTime = 0.2
				end
			end
		else
			if aiming then
				animation = script.AimIdleSecondary
				transitionTime = 0.2
			else
				animation = script.IdleSecondary
				transitionTime = 0.2
			end
		end

		if offsetTransition ~= nil then
			transitionTime = offsetTransition
		end
		
		if currentAnimation == nil and animation ~= nil then
			if currentAnimTrack ~= nil then
				currentAnimTrack:Stop(transitionTime)
				currentAnimTrack:Destroy()
			end
	
			local anim = player.Character.Humanoid.Animator:LoadAnimation(animation)
			anim.Priority = Enum.AnimationPriority.Action2
			anim.Looped = true
	
			anim:Play(transitionTime)
	
			currentAnimation = animation
			currentAnimTrack = anim
		else
			if animation ~= currentAnimation and table.find(blockAnims, currentAnimation.AnimationId) == nil then
				if currentAnimTrack ~= nil then
					currentAnimTrack:Stop(transitionTime)
					currentAnimTrack:Destroy()
				end
	
				local anim = player.Character.Humanoid.Animator:LoadAnimation(animation)
				anim.Priority = Enum.AnimationPriority.Action2
				anim.Looped = true
	
				anim:Play(transitionTime)
	
				currentAnimation = animation
				currentAnimTrack = anim

				local animator = Humanoid.Animator
				for _, v in animator:GetPlayingAnimationTracks() do
					if v.Animation ~= currentAnimation and table.find({script.IdleSecondary, script.SecondaryRunning, script.AimIdleSecondary}, v.Animation) then
						v:Stop(0.1)
					end
				end
			end
		end
	end
end

rns.Heartbeat:Connect(function(dt)
	PlayAnimation()

	if debounce > 0 then
		debounce -= dt
	end

	for i, _ in pairs(trackedBullets) do
		trackedBullets[i] = player:DistanceFromCharacter(i.Position)
		if trackedBullets[i] <= 28 then
			if connection ~= nil then task.cancel(connection) end

			if not i.WHOOH.Playing then
				i.WHOOH:Play()
			end

			panicHorz.ImageTransparency = 0
			panicVert.ImageTransparency = 0

			connection = task.spawn(function()
				ts:Create(panicHorz, TweenInfo.new(7, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
				ts:Create(panicVert, TweenInfo.new(7, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
			end)

			trackedBullets[i] = nil
		end
	end
end)