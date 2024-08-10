-- [[ Services and stuff
local uis = game:GetService("UserInputService")
local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local sns = game:GetService("SoundService")

local rs = game:GetService("ReplicatedStorage")
local ts = game:GetService("TweenService")
local ls = game:GetService("Lighting")

local _shake = require(rs.CameraShake)
local _animate = require(rs.AnimatingModule)

local animations = {
	["DC-17"] = {
		Walking = { "rbxassetid://16564703033", "rbxassetid://18142767257" },
		Running = { "rbxassetid://16762336751", "rbxassetid://18134232153" },
		Idle = { "rbxassetid://16762345167" },
		Aiming = { "rbxassetid://16762299008" }

	},
	["MKAR-35"] = {
		-- nothing there yet
	}
}
-- ]]

-- [[ Player data
local player = pls.LocalPlayer

local primaryWeapon = nil
local secondaryWeapon = nil

local oldPrimaryWeapon = nil
local oldSecondaryWeapon = nil

local aiming = false
local combatMode = false

local blocked = false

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
-- ]]

-- [[ Animations 'nd stuff
local previousAnimPool: string = nil
local currentAnimPool: string = nil

local currentAnimTrack: AnimationTrack = nil

local storedAnimProtos = {}
-- ]]

-- [[ Resource management
local trackedBullets = {}

local magCaps = {["DC-17"] = 17, ["MKAR-35"] = 35}
local weaponTypes = {["DC-17"] = "Secondary", ["MKAR-35"] = "Primary"}

local weapons = {"DC-17"}
-- ]]

player:WaitForChild("InHand").ChildAdded:Connect(function(child)
	if table.find(weapons, child.Name) == nil then return end

	oldPrimaryWeapon = primaryWeapon
	oldSecondaryWeapon = secondaryWeapon
	
	combatMode = true
		
	rs.RemoteEvents.Weapons.ClientBindables.CombatMode:Fire(player, combatMode)
		
	local weapon = weaponTypes[child.Name]
	if weapon == "Secondary" then
		secondaryWeapon = child.Name
		script:SetAttribute("SecondaryWeapon", secondaryWeapon)
	elseif weapon == "Primary" then
		primaryWeapon = child.Name
		script:SetAttribute("PrimaryWeapon", primaryWeapon)
	end
end)

player:WaitForChild("InHand").ChildRemoved:Connect(function(child)
	if table.find(weapons, child.Name) == nil then return end

	primaryWeapon = oldPrimaryWeapon
	script:SetAttribute("PrimaryWeapon", primaryWeapon)
	
	secondaryWeapon = oldSecondaryWeapon
	script:SetAttribute("SecondaryWeapon", secondaryWeapon)
	
	combatMode = false
	
	rs.RemoteEvents.Weapons.ClientBindables.CombatMode:Fire(player, combatMode)

	currentAnimTrack:Stop(0.4)
	currentAnimPool = "None"
end)

rs.RemoteEvents.Weapons.ValueUpdateMessage.OnClientEvent:Connect(function(task, value, model)
	if task == "Mag" then
		local magCap = magCaps[model.Parent.Name]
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
		
		model.Mag.MagState.Value.Text = text
	elseif task == "Safety" then
		model.SafetyState.SafetyState.Value.Text = '[MODE - "'.. value.. '"]'

	elseif task == "Feeded" then
		local text = "[NOT FEEDED]"
		if value then
			text = "[CHAMBER FEEDED]"
		else
			text = "[NOT FEEDED]"
		end
			
		model.MovingFrame.FeedingStateLabel.FeedingState.Value.Text = text
	end
end)

uis.InputBegan:Connect(function(input, Chat)
	if Chat then return end
	if gui.WeaponRelatedUI.MainFrame.Visible == true or gui.WeaponRelatedUI.STATEFrame.Visible == true then return end

	local GetKeyCode = input.KeyCode
	if GetKeyCode == Enum.KeyCode.One then
		print("Whoops, primary weapons are not invented yet. How unfortunate!")
	elseif GetKeyCode == Enum.KeyCode.Two then
		if debounce > 0 or secondaryWeapon == nil then return end
		
		debounce = 1.7
		
		rs.RemoteEvents.Weapons.EquipSecondary:FireServer(secondaryWeapon)
	end
end)

workspace.ChildAdded:Connect(function(child)
	if child.Name ~= "Bullet" then return end
	if child:WaitForChild("Owner").Value == player then return end

	trackedBullets[child] = {0.1, player:DistanceFromCharacter(child.Position)}
end)

workspace.ChildRemoved:Connect(function(child)
	if child.Name ~= "Bullet" then return end

	if table.find(trackedBullets, child) then
		trackedBullets[child] = nil
	end
end)

rs.RemoteEvents.Weapons.GunUIUpdate.OnClientEvent:Connect(function(GUI, state, silenced)
	if silenced then return end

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
	ls.GOINGBALLISTIC.Size = 14
	ts:Create(ls.GOINGBALLISTIC, TweenInfo.new(2, Enum.EasingStyle.Cubic), { Size = 2 }):Play()

	ls.DarknessEffect.Saturation = 0
	ts:Create(ls.DarknessEffect, TweenInfo.new(2, Enum.EasingStyle.Cubic), { Saturation = -0.25 }):Play()

	for i = 0, Time, increment do
		local goal = camera.CFrame * CFrame.Angles(math.rad(intensity), math.rad(math.random(-3, 3)), 0)
		local newCF = camera.CFrame:Lerp(goal, i)
		camera.CFrame = newCF

		player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-27, 27)
		
		rns.RenderStepped:Wait()
	end
end)

local function GetAnimationPool(itemName, animId)
	for i, v in animations[itemName] do if table.find(v, animId) then return i end end
	return "None"
end

local function GetAnimation(itemName)
	local animation = nil
	local transitionTime = nil

	local Humanoid = player.Character.Humanoid
	if Humanoid.MoveDirection.Magnitude > 0 then
		if aiming then
			animation = animations[itemName].Aiming[math.random(1, #animations[itemName].Aiming)]
			transitionTime = 0.2
		else
			if Humanoid.WalkSpeed > 16 then
				animation = animations[itemName].Running[math.random(1, #animations[itemName].Running)]
				transitionTime = 0.24
			elseif Humanoid.WalkSpeed <= 16 and Humanoid.WalkSpeed > 0 then
				animation = animations[itemName].Walking[math.random(1, #animations[itemName].Walking)]
				transitionTime = 0.4
			end
		end
	else
		if aiming then
			animation = animations[itemName].Aiming[math.random(1, #animations[itemName].Aiming)]
			transitionTime = 0.2
		else
			animation = animations[itemName].Idle[math.random(1, #animations[itemName].Idle)]
			transitionTime = 0.3
		end
	end

	return animation, transitionTime
end

local function PlayAnimation()
	if combatMode then
		local Humanoid = player.Character.Humanoid
		local animator = Humanoid.Animator

		if player.Character.Humanoid.WalkSpeed <= 4 then return end

		local itemName = player.InHand:FindFirstChildOfClass("Model").Name
		local animationId, transitionTime = GetAnimation(itemName)

		local animation = Instance.new("Animation")
		animation.AnimationId = animationId

		previousAnimPool = currentAnimPool
		currentAnimPool = GetAnimationPool(itemName, animationId)
		if currentAnimPool ~= previousAnimPool then
			if currentAnimTrack ~= nil then
				currentAnimTrack:Stop(transitionTime)
				currentAnimTrack:Destroy()
			end

			if blocked then return end

			local anim = animator:LoadAnimation(animation)
			anim.Priority = Enum.AnimationPriority.Action
			anim.Looped = true
			anim:Play(transitionTime)

			currentAnimTrack = anim
		end
	end
end

rs.RemoteEvents.Weapons.PlayLocalAnimEvent.OnClientEvent:Connect(function(task: string, action: string, info: {}) 
	if storedAnimProtos[task] == nil and action ~= "new" then return end

	if action == "new" then storedAnimProtos[task] = _animate.new(info.animationId, info.animator, info)
    elseif action == "Play" then storedAnimProtos[task]:Play(info.transitionTime) 
	blocked = true if currentAnimTrack ~= nil then currentAnimTrack:Stop(info.transitionTime) currentAnimTrack:Destroy() end
    elseif action == "Stop" then storedAnimProtos[task]:Stop(info.transitionTime)
    elseif action == "SubscribeOnEvent" then storedAnimProtos[task]:SubscribeOnEvent(info.event, info.targetKeyframe, info.pauseOnTrigger)
    elseif action == "UpdateClientCallback" then storedAnimProtos[task]:UpdateClientCallback(info.callbackEvent)
    elseif action == "Pause" then storedAnimProtos[task]:Pause() 
    elseif action == "Resume" then storedAnimProtos[task]:Resume(info.speed)
    elseif action == "EditLoop" then storedAnimProtos[task]:EditLoop(info.looped)
    elseif action == "EditCallbackLoop" then storedAnimProtos[task]:EditCallbackLoop(info.looped) end
end)

rs.RemoteEvents.Weapons.ClientBindables.UpdateAnimPlay.Event:Connect(function() 
	blocked = false 
	currentAnimPool = nil

	PlayAnimation()
end)

rs.RemoteEvents.Weapons.ClientBindables.AnotherAimingEvent.Event:Connect(function(state) aiming = state end)
rs.RemoteEvents.Weapons.ClientBindables.SecondaryWeaponSet.Event:Connect(function(pl, itemName, recorded)
	if player ~= pl or recorded ~= true then return end
	
	secondaryWeapon = itemName
end)

rns.Heartbeat:Connect(function(dt)
	if player.Character ~= nil then PlayAnimation() end

	if debounce > 0 then
		debounce -= dt
	end

	for i, _ in pairs(trackedBullets) do
		trackedBullets[i] = player:DistanceFromCharacter(i.Position)
		if trackedBullets[i] <= 28 then
			if connection ~= nil then task.cancel(connection) end

			local name = "WHOOH".. tostring(math.random(1, 4))
			if i:FindFirstChild(name) then
				sns:PlayLocalSound(i[name])
			end

			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
			cs:Start()
			cs:ShakeOnce(5, 10, 0, 0.8, Vector3.new(0.17, 0.17, 0.17), Vector3.new(4, 2, 2))

			ls.GOINGBALLISTIC.Size = 14
			ts:Create(ls.GOINGBALLISTIC, TweenInfo.new(2, Enum.EasingStyle.Cubic), { Size = 2 }):Play()

			panicHorz.ImageTransparency = 0
			panicVert.ImageTransparency = 0

			local effect = ls.UnderFireEffect
			effect.Brightness, effect.Contrast, effect.Saturation = -0.1, 0.2, -0.2

			connection = task.spawn(function()
				ts:Create(panicHorz, TweenInfo.new(7, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
				ts:Create(panicVert, TweenInfo.new(7, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()

				ts:Create(effect, TweenInfo.new(7, Enum.EasingStyle.Cubic, Enum.EasingDirection.In), { Brightness = 0, Contrast = 0, Saturation = 0 }):Play()
			end)

			trackedBullets[i] = nil
		end
	end
end)