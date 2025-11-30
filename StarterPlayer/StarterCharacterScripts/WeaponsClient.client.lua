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

local _camera = require(script.Parent:WaitForChild("MovementClient").CameraManager)

local _silly = require(rs.EvenSillierTextGlitchEffect)

local css = nil

local animations = {
	["DC-17"] = {
		Walking = { "rbxassetid://16564703033", "rbxassetid://18142767257" },
		Running = { "rbxassetid://16762336751", "rbxassetid://18134232153" },
		Idle = { "rbxassetid://16762345167" },
		Aiming = { "rbxassetid://16762299008" }

	},
	["MKAR-35"] = {
		Walking = { "rbxassetid://76226472980863", "rbxassetid://118659597947394" },
		Running = { "rbxassetid://98381160976336", "rbxassetid://84712495699240" },
		Idle = { "rbxassetid://116489519355537", "rbxassetid://71322983480282" },
		Aiming = { "rbxassetid://89719349691475" },
		WalkingMelee = { "rbxassetid://132049026056680" },
		RunningMelee = { "rbxassetid://140565554282922" },
		IdleMelee = { "rbxassetid://113243421289811" },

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

local currentPrefferedGrip = "Gun"
local gunningState = "Normal"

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

local magCaps = {["DC-17"] = 12, ["MKAR-35"] = 20, ["'Iron-Fang'"] = 6, ["RVL-12"] = 8}
local weaponTypes = {["DC-17"] = "Secondary", ["'Iron-Fang'"] = "Secondary", ["MKAR-35"] = "Primary", ["RVL-12"] = "Primary"}

local weapons = {"DC-17", "MKAR-35"}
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
		currentEquippedWeapon = child.Name
	elseif weapon == "Primary" then
		primaryWeapon = child.Name
		script:SetAttribute("PrimaryWeapon", primaryWeapon)
		currentEquippedWeapon = child.Name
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

	currentAnimTrack:Stop(0)
	currentAnimPool = "None"

	currentEquippedWeapon = nil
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
		if model:FindFirstChild("SafetyState") then model.SafetyState.SafetyState.Value.Text = '[MODE - "'.. value.. '"]'
		else model.MovingFrame.SafetyState.SafetyState.Value.Text = '[MODE - "'.. value.. '"]' end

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

	trackedBullets[child] = player:DistanceFromCharacter(child.Position)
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

rs.RemoteEvents.Weapons.RecoilEvent.OnClientEvent:Connect(function(intensity, increment, Time, type, direction)
	if type == "Gunbash" then
		if direction == "Right" then
			_camera.new(8, 0.54, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(1), math.rad(math.random(-5, -4)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(15, 27)
				
				rns.RenderStepped:Wait()
			end

			for i = 0, Time / 3, increment do
				local goal = camera.CFrame * CFrame.Angles(0, math.rad(math.random(1, 2)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "Left" then
			_camera.new(8, 0.54, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(1), math.rad(math.random(4, 5)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-27, -15)
				
				rns.RenderStepped:Wait()
			end

			for i = 0, Time / 3, increment do
				local goal = camera.CFrame * CFrame.Angles(0, math.rad(math.random(-2, -1)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		end
	elseif type == "Takedown" then
		if direction == "Left" then
			_camera.new(-14, 1.2, TweenInfo.new(2, Enum.EasingStyle.Exponential)):Play()
			
			local cameraOrigin = camera.CFrame
			for i = 0, Time, increment do
				local pos1 = camera.CFrame * CFrame.Angles(0, math.rad(math.random(-2, -1)), 0)
				local finish = camera.CFrame * CFrame.Angles(math.rad(7), math.rad(math.random(-2, -1)), 0)

				local l1 = camera.CFrame:Lerp(pos1, i)
				local l2 = pos1:Lerp(finish, i)
				camera.CFrame = l1:Lerp(l2, i)
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(15, 27)
				
				rns.RenderStepped:Wait()
			end

			task.wait(0.4)

			for i = 0, 0.8, 0.13 do
				local goal = cameraOrigin * CFrame.Angles(0, math.rad(math.random(2, 3)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF

				rns.RenderStepped:Wait()
			end
		elseif direction == "Right" then
			_camera.new(-14, 1.2, TweenInfo.new(2, Enum.EasingStyle.Exponential)):Play()
			
			local cameraOrigin = camera.CFrame
			for i = 0, Time, increment do
				local pos1 = camera.CFrame * CFrame.Angles(0, math.rad(math.random(1, 2)), 0)
				local finish = camera.CFrame * CFrame.Angles(math.rad(7), math.rad(math.random(1, 2)), 0)

				local l1 = camera.CFrame:Lerp(pos1, i)
				local l2 = pos1:Lerp(finish, i)
				camera.CFrame = l1:Lerp(l2, i)
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-27, 15)
				
				rns.RenderStepped:Wait()
			end

			task.wait(0.4)

			for i = 0, 0.8, 0.13 do
				local goal = cameraOrigin * CFrame.Angles(0, math.rad(math.random(-3, -2)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF

				rns.RenderStepped:Wait()
			end
		end
	elseif type == "HitMelee" then
		if direction == "Right" then
			_camera.new(8, 0.8, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()

			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(-3, 3)), math.rad(math.random(-18, -14)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(15, 27)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(1, 7, 0.05, 0.25, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

			for i = 0, Time * 1.6, increment do
				local goal = camera.CFrame * CFrame.Angles(0, math.rad(1), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "Left" then
			_camera.new(8, 0.8, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(-3, 3)), math.rad(math.random(14, 18)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-27, -15)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(1, 7, 0.05, 0.25, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

			for i = 0, Time * 1.6, increment do
				local goal = camera.CFrame * CFrame.Angles(0, math.rad(-1), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "RightDown" then
			_camera.new(8, 1.2, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(-9, -7)), math.rad(math.random(-9, -7)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(15, 27)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(1, 7, 0.05, 0.25, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

			for i = 0, Time * 1.6, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(1), math.rad(math.random(1, 2)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "LeftDown" then
			_camera.new(8, 1.2, TweenInfo.new(0.46, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(-9, -7)), math.rad(math.random(7, 9)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-27, -15)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(1, 7, 0.05, 0.25, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))

			for i = 0, Time * 1.6, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(1), math.rad(math.random(-2, -1)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "RightUp" then
			_camera.new(17, 1.2, TweenInfo.new(2, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(12, 19)), math.rad(math.random(-9, -7)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-180, 180)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(2, 7, 0.4, 0.7, Vector3.new(0.5, 0.5, 0.5), Vector3.new(4, 4, 4))

			for i = 0, Time * 3, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(-2), math.rad(math.random(1, 2)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		elseif direction == "LeftUp" then
			_camera.new(17, 1.2, TweenInfo.new(2, Enum.EasingStyle.Exponential)):Play()
			
			for i = 0, Time, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(math.random(12, 19)), math.rad(math.random(7, 9)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
		
				player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-180, 180)
				
				rns.RenderStepped:Wait()
			end

			if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
			local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			cs:Start()
			cs:ShakeOnce(2, 7, 0.4, 0.7, Vector3.new(0.5, 0.5, 0.5), Vector3.new(4, 4, 4))

			for i = 0, Time * 3, increment do
				local goal = camera.CFrame * CFrame.Angles(math.rad(-2), math.rad(math.random(-2, -1)), 0)
				local newCF = camera.CFrame:Lerp(goal, i)
				camera.CFrame = newCF
				
				rns.RenderStepped:Wait()
			end
		end
	elseif type == "Shooting" then
		ls.GOINGBALLISTIC.Size = 14
		ts:Create(ls.GOINGBALLISTIC, TweenInfo.new(2, Enum.EasingStyle.Cubic), { Size = 2 }):Play()
	
		ls.DarknessEffect.Saturation = 0
		ts:Create(ls.DarknessEffect, TweenInfo.new(2, Enum.EasingStyle.Cubic), { Saturation = -0.25 }):Play()
	
		if camera.CFrame.LookVector.Unit:Dot(Vector3.new(0, 1, 0)) <= -.53 then return end
		local cs = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
			camera.CFrame = camera.CFrame * cfShake
		end)
	
		cs:Start()
		cs:ShakeOnce(1, 7, 0.05, 0.25, Vector3.new(0.15, 0.15, 0.15), Vector3.new(1, 1, 1))
	
		for i = 0, Time, increment do
			local goal = camera.CFrame * CFrame.Angles(math.rad(intensity), math.rad(math.random(-3, 3)), 0)
			local newCF = camera.CFrame:Lerp(goal, i)
			camera.CFrame = newCF
	
			player.PlayerGui.MouseGUI.Cursor.Crosshair.Rotation = math.random(-45, 45)
			
			rns.RenderStepped:Wait()
		end
	end
end)

local function GetAnimationPool(itemName, animId)
	for i, v in animations[itemName] do if table.find(v, animId) then return i end end
	return "None"
end

local currentAimingConnect = nil

local aimingStart = {"rbxassetid://16643661830", "rbxassetid://92010535223098"}
local aimingStop = {"rbxassetid://16643667052", "rbxassetid://91876386723098", "rbxassetid://122728292859996", "rbxassetid://80395800363847"}
local function UpdateAimingBind()
	for _, v: AnimationTrack in player.Character.Humanoid.Animator:GetPlayingAnimationTracks() do
		if table.find(aimingStart, v.Animation.AnimationId) then
			if currentAimingConnect ~= nil then currentAimingConnect:Disconnect() end
			currentAimingConnect = v.Stopped:Connect(function() aiming = true end)

			return true

		elseif table.find(aimingStop, v.Animation.AnimationId) then
			if currentAimingConnect ~= nil then currentAimingConnect:Disconnect() end
			aiming = false

			return true
		end
	end

	return false
end

local function GetAnimation(itemName)
	local animation = nil
	local transitionTime = nil

	local transitionSkip = UpdateAimingBind()

	local Humanoid = player.Character.Humanoid
	if Humanoid.MoveDirection.Magnitude > 0 then
		if aiming then
			animation = animations[itemName].Aiming[math.random(1, #animations[itemName].Aiming)]
			transitionTime = 0
		else
			if Humanoid.WalkSpeed > 16 then
				if currentPrefferedGrip == "Melee" then
					animation = animations[itemName].RunningMelee[math.random(1, #animations[itemName].RunningMelee)]
					transitionTime = 0.24
				else
					animation = animations[itemName].Running[math.random(1, #animations[itemName].Running)]
					transitionTime = 0.24
				end
			elseif Humanoid.WalkSpeed <= 16 and Humanoid.WalkSpeed > 0 then
				if currentPrefferedGrip == "Melee" then
					animation = animations[itemName].WalkingMelee[math.random(1, #animations[itemName].WalkingMelee)]
					transitionTime = 0.4
				else
					animation = animations[itemName].Walking[math.random(1, #animations[itemName].Walking)]
					transitionTime = 0.4
				end
			end
		end
	else
		if aiming then
			animation = animations[itemName].Aiming[math.random(1, #animations[itemName].Aiming)]
			transitionTime = 0
		else
			if currentPrefferedGrip == "Melee" then
				animation = animations[itemName].IdleMelee[math.random(1, #animations[itemName].IdleMelee)]
				transitionTime = 0.4
			else
				animation = animations[itemName].Idle[math.random(1, #animations[itemName].Idle)]
				transitionTime = 0.4
			end
		end
	end
	
	if itemName == "MKAR-35" then transitionTime *= 1.6 end
	if transitionSkip then transitionTime = 0 end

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
	if task == "ChangeGrip" then
		currentPrefferedGrip = action
		ts:Create(player.Character:FindFirstChildOfClass("Tool"), TweenInfo.new(1.2), { Grip = info }):Play()
	end
	if storedAnimProtos[task] == nil and action ~= "new" then return end

	if action == "new" then storedAnimProtos[task] = _animate.new(info.animationId, info.animator, info)
    elseif action == "Play" then 
		storedAnimProtos[task]:Play(info.transitionTime) 
		blocked = true 
		if currentAnimTrack ~= nil then 
			currentAnimTrack:Stop(info.transitionTime) 
			currentAnimTrack:Destroy() 
		end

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

rs.RemoteEvents.Weapons.UpdateGunningState.OnClientEvent:Connect(function(state) gunningState = state end)

rs.RemoteEvents.Weapons.ClientBindables.SecondaryWeaponSet.Event:Connect(function(pl, itemName, recorded)
	if player ~= pl or recorded ~= true then return end
	
	secondaryWeapon = itemName
end)

rs.RemoteEvents.Weapons.ClientBindables.PrimaryWeaponSet.Event:Connect(function(pl, itemName, recorded)
	if player ~= pl or recorded ~= true then return end
	
	primaryWeapon = itemName
end)

local texts = {
	"[ NOT SO READY HUH? ]",
	"[ IT WON'T HURT ]",
	"[ MISSED? SADLY ]",
	"[ LET EMOTIONS BE FREE ]",
	"[ DON'T YOU FEEL SAD? ]",
	"[ YOU CAN'T DO IT ]",
	"[ JUST GIVE UP ]",
	"[ CAN YOU DO IT? ]",
	"[ YOU DON'T HAVE AN EXIT ]"
}

local endspielNachrichten = {
	"[ AS I EXPECTED ]",
	"[ TRY AGAIN LATER ]",
	"[ NOT SO NERVOUS? ]",
	"[ WE WILL MEET LATER ]",
	"[ I WENT EASY ON YOU ]"
}

local function TransformEnumName(name)
	if name == "One" then name = "1" end
	if name == "Two" then name = "2" end
	if name == "MouseMiddleButton" then name = "M3" end
	if name == "LeftShift" then name = "SHFT" end

	return name
end

local DODGEORDIE = {
	"[ DODGE OR DIE ]",
	"[ MOVE OR DIE ]",
	"[ MOVE MOVE MOVE ]",
	"[ MOVE YOUR GUTS ]",
	"[ IT WILL BE PAINFUL ]",
	"[ IT WILL HURT ]",
	"[ IT'S ABOUT TO HIT YOU ]",
	"[ MOVE YOUR GUTS ]",
	"[ NONONONONONONONONO ]",
	"[ LAST CHANCE TO DODGE ]"
}

local YOUDODGED = {
	"[ GOOD MOVES ]",
	"[ YOU DODGED ]",
	"[ IT'S AWAY ]",
	"[ GRASP THE LIFE ]",
	"[ YOU SURVIVE ]",
	"[ GOOD JOB ]"
}

local YOUGOTSAVED = {
	"[ YOU ARE SAVED ]",
	"[ NOTHING LEFT ]",
	"[ YOU ARE FINE NOW ]",
	"[ NOTHING TO WORRY ABOUT ]",
	"[ LESS ACTION FOR TODAY ]"
}

local currentBeFaster1Connect = nil
local currentInputConnect = nil
local currentSilly = nil
local currentCamEffect = nil

rs.RemoteEvents.Weapons.BEFASTER.OnClientEvent:Connect(function(msg)
	local weaponGui = gui.WeaponRelatedUI
	local whoops = weaponGui.WhoopsFrame

	local currentTargetKey = nil

	local timeRemaining = 0
	local accumulated = 0

	local inputConnect = nil
	local connect1 = nil

	local panicScreen = gui.PanicEffect

	if msg == "Saved" then
		if currentBeFaster1Connect ~= nil then currentBeFaster1Connect:Disconnect() end
		if currentInputConnect ~= nil then currentInputConnect:Disconnect() end

		whoops.haha.Visible = true
		whoops.haha.Text = YOUGOTSAVED[math.random(1, #YOUGOTSAVED)]
		ts:Create(ls.TIMETOSUFFER, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Contrast = 0, Brightness = 0 }):Play()
		if currentCamEffect ~= nil then currentCamEffect:Stop() end
	
		local Horz = panicScreen:FindFirstChild("KillMeHorz")
		local Vert = panicScreen:FindFirstChild("KillMeVert")

		ts:Create(Horz, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
		ts:Create(Vert, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
		task.delay(4, function()
			Horz:Destroy()
			Vert:Destroy()
		end)

		ts:Create(whoops.Base, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
		ts:Create(whoops.Base.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
		ts:Create(whoops.Base.Frame.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
	
		whoops.Progress.Size = UDim2.fromScale(0, 0.464)
		ts:Create(whoops.Progress, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
		ts:Create(whoops.CornerEffects.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
	
		ts:Create(whoops.Frame.ButtonFrame, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
		ts:Create(whoops.Frame.ButtonImage, TweenInfo.new(1, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()

		task.delay(3, function()
			ts:Create(whoops.haha, TweenInfo.new(1, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
			ts:Create(whoops.haha.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
		end)

		ts:Create(rs.Sounds.Death.YOULOOKNERVOUS, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
		task.delay(2, function()
			rs.Sounds.Death.YOULOOKNERVOUS.Volume = 0.5
			rs.Sounds.Death.YOULOOKNERVOUS:Stop()
		end)

		task.delay(7, function() gui.MouseGUI.Enabled = true end)

		task.delay(7, function()
			ts:Create(rs.Sounds.Injuries.Heartbeat, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
			task.delay(4, function()
				rs.Sounds.Injuries.Heartbeat.Volume = 0.5
				rs.Sounds.Injuries.Heartbeat:Stop()
			end)
		end)

		rs.Sounds.Jumpscares.DOIT:Stop()	
		rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Stop()

		rs.RemoteEvents.Death["NoInput?"]:Fire()
		rs.RemoteEvents.Weapons.BEFASTER:FireServer(true)

		if currentSilly ~= nil then currentSilly:Stop() end

		whoops.Frame.ButtonText.Text = ""

		return
	end

	local Horz = panicScreen.PanicEffectHorizontalShoot:Clone()
	local Vert = panicScreen.PanicEffectVerticalShoot:Clone()

	gui.MouseGUI.Enabled = false
	whoops.haha.Visible = true
	whoops.haha.TextTransparency = 0

	Horz.Parent, Vert.Parent = panicScreen, panicScreen
	Horz.Name, Vert.Name = "KillMeHorz", "KillmeVert"

	Horz.ImageTransparency = 1
	Vert.ImageTransparency = 1

	local silly = nil

	local cameraEffect = _camera.new(-12, 9999, TweenInfo.new(10, Enum.EasingStyle.Exponential))
	cameraEffect:Play()

	currentCamEffect = cameraEffect

	currentBeFaster1Connect = rns.Heartbeat:Connect(function(dt)
		accumulated += dt

		if currentTargetKey ~= nil then
			timeRemaining -= dt

			if timeRemaining <= 0 then
				connect1:Disconnect()
				inputConnect:Disconnect()

				Horz.ImageTransparency = 1
				Vert.ImageTransparency = 1
			
				whoops.Base.BackgroundTransparency = 1
				whoops.Base.UIStroke.Transparency = 1
				whoops.Base.Frame.UIStroke.Transparency = 1
			
				whoops.Progress.Size = UDim2.fromScale(0, 0.464)
				whoops.Progress.BackgroundTransparency = 1
				whoops.CornerEffects.UIStroke.Transparency = 1
			
				whoops.Frame.ButtonFrame.BackgroundTransparency = 1
				whoops.Frame.ButtonImage.ImageTransparency = 1

				rs.Sounds.Jumpscares.DOIT:Stop()	
				rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Stop()

				rs.RemoteEvents.Death["NoInput?"]:Fire()
				rs.RemoteEvents.Weapons.BEFASTER:FireServer(false)

				silly:Stop()

				whoops.Frame.ButtonText.Text = ""
				whoops.haha.Text = ""

				ts:Create(ls.TIMETOSUFFER, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Contrast = 0, Brightness = 0 }):Play()
				cameraEffect:Stop()

				ls.GOODREACTION.Contrast = 100
				ls.GOODREACTION.TintColor = Color3.fromRGB(140, 0, 0)
				task.delay(4, function()
					ts:Create(ls.GOODREACTION, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()
				end)

				task.delay(4, function() gui.MouseGUI.Enabled = true end)

				task.delay(7, function()
					ts:Create(rs.Sounds.Injuries.Heartbeat, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.delay(4, function()
						rs.Sounds.Injuries.Heartbeat.Volume = 0.5
						rs.Sounds.Injuries.Heartbeat:Stop()
					end)
				end)

				rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Play()
				task.delay(4, function()
					ts:Create(rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.wait(2)
					rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN.Volume = 0.5
					rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Stop()
				end)

				ts:Create(rs.Sounds.Death.YOULOOKNERVOUS, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
				task.delay(2, function()
					rs.Sounds.Death.YOULOOKNERVOUS.Volume = 0.5
					rs.Sounds.Death.YOULOOKNERVOUS:Stop()
				end)
			end
		end
	end)
	connect1 = currentBeFaster1Connect

	rs.Sounds.Injuries.Heartbeat:Play()

	ts:Create(ls.TIMETOSUFFER, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Contrast = 1, Brightness = 0.4 }):Play()

	Horz.ImageTransparency = 0
	Vert.ImageTransparency = 0

	whoops.haha.Text = DODGEORDIE[math.random(1, #DODGEORDIE)]

	whoops.Base.BackgroundTransparency = 0
	whoops.Base.UIStroke.Transparency = 0
	whoops.Base.Frame.UIStroke.Transparency = 0

	whoops.Progress.Size = UDim2.fromScale(0, 0.464)
	whoops.Progress.BackgroundTransparency = 0
	whoops.CornerEffects.UIStroke.Transparency = 0

	whoops.Frame.ButtonFrame.BackgroundTransparency = 0.5
	whoops.Frame.ButtonImage.ImageTransparency = 0

	rs.Sounds.Death.TIMETOSTART:Play()
	rs.Sounds.Death.YOULOOKNERVOUS:Play()

	rs.RemoteEvents.Death["NoInput?"]:Fire()
	local randomAction: Enum.KeyCode = rs.RemoteEvents.Death.PassRandomKeyData:InvokeServer(player)

	silly = _silly.new(string.upper(TransformEnumName(randomAction.Name)), whoops.Frame.ButtonText, 0.04, {"?"})
	silly:Play()

	currentSilly = silly

	rs.Sounds.Jumpscares.DOIT:Play()	
	rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Play()

	currentTargetKey = randomAction
	timeRemaining = math.random(700, 900) / 1000

	local tween = ts:Create(whoops.Progress, TweenInfo.new(timeRemaining, Enum.EasingStyle.Linear), { 
		Size = UDim2.fromScale(1.376, 0.464), BackgroundColor3 = Color3.fromRGB(140, 0, 0) })
	tween:Play()

	local counter = 0
	inputConnect = uis.InputBegan:Connect(function(input)
		if input.KeyCode == randomAction or (input.UserInputType == Enum.UserInputType.MouseButton3 and randomAction == Enum.KeyCode.MouseMiddleButton) then
			currentTargetKey = nil
			counter += 1

			ls.GOODREACTION.Contrast = 1
			ls.GOODREACTION.TintColor = Color3.fromRGB(140, 0, 0)
			ts:Create(ls.GOODREACTION, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()

			local sound = math.random(1, 3)
			rs.Sounds.Death[sound]:Play()

			local shakeShakey = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			shakeShakey:Start()
		
			local camShakeInst1 = _shake.CameraShakeInstance.new(5, 10, 0, 1.5)
			camShakeInst1.PositionInfluence = Vector3.new(0.25, 0.25, 0.25)
			camShakeInst1.RotationInfluence = Vector3.new(4, 1, 1)
			
			shakeShakey:Shake(camShakeInst1)

			_camera.new(10, 0.4, TweenInfo.new(0.4, Enum.EasingStyle.Exponential)):Play()

			silly:Stop()

			silly = _silly.new("?", whoops.Frame.ButtonText, 0.001, {"!"})
			silly:Play()

			tween:Cancel()

			tween = ts:Create(whoops.Progress, TweenInfo.new(0.4), { Size = UDim2.fromScale(0, 0.464), BackgroundColor3 = Color3.fromRGB(60, 80, 190) })
			tween:Play()

			rs.Sounds.Death.TRYME:Play()
		
			tween = ts:Create(whoops.Progress, TweenInfo.new(timeRemaining, Enum.EasingStyle.Linear), { 
				Size = UDim2.fromScale(1.376, 0.464), BackgroundColor3 = Color3.fromRGB(140, 0, 0) })
			tween:Play()

			if counter > 0 then
				connect1:Disconnect()
				inputConnect:Disconnect()

				whoops.haha.Visible = true
				whoops.haha.Text = YOUDODGED[math.random(1, #YOUDODGED)]
				ts:Create(ls.TIMETOSUFFER, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Contrast = 0, Brightness = 0 }):Play()
				cameraEffect:Stop()
			
				ts:Create(Horz, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				ts:Create(Vert, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				task.delay(4, function()
					Horz:Destroy()
					Vert:Destroy()
				end)

				ts:Create(whoops.Base, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Base.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				ts:Create(whoops.Base.Frame.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				whoops.Progress.Size = UDim2.fromScale(0, 0.464)
				ts:Create(whoops.Progress, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.CornerEffects.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				ts:Create(whoops.Frame.ButtonFrame, TweenInfo.new(1, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Frame.ButtonImage, TweenInfo.new(1, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()

				task.delay(3, function()
					ts:Create(whoops.haha, TweenInfo.new(1, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
					ts:Create(whoops.haha.UIStroke, TweenInfo.new(1, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				end)

				ts:Create(rs.Sounds.Death.YOULOOKNERVOUS, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
				task.delay(2, function()
					rs.Sounds.Death.YOULOOKNERVOUS.Volume = 0.5
					rs.Sounds.Death.YOULOOKNERVOUS:Stop()
				end)

				task.delay(7, function() gui.MouseGUI.Enabled = true end)

				task.delay(7, function()
					ts:Create(rs.Sounds.Injuries.Heartbeat, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.delay(4, function()
						rs.Sounds.Injuries.Heartbeat.Volume = 0.5
						rs.Sounds.Injuries.Heartbeat:Stop()
					end)
				end)

				rs.Sounds.Jumpscares.DOIT:Stop()	
				rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Stop()

				rs.RemoteEvents.Death["NoInput?"]:Fire()
				rs.RemoteEvents.Weapons.BEFASTER:FireServer(true)

				silly:Stop()

				whoops.Frame.ButtonText.Text = ""
			end
		end
	end)
	currentInputConnect = inputConnect
end)

rs.RemoteEvents.Weapons["MINIGAME!MINIGAME!MINIGAME!"].OnClientEvent:Connect(function()
	local weaponGui = gui.WeaponRelatedUI
	local whoops = weaponGui.WhoopsFrame

	gui.MouseGUI.Enabled = false
	whoops.haha.Visible = true
	whoops.haha.TextTransparency = 0

	local currentTargetKey = nil

	local timeRemaining = 0
	local accumulated = 0

	local inputConnect = nil
	local connect1 = nil

	local panicScreen = gui.PanicEffect

	local Horz = panicScreen.PanicEffectHorizontalShoot:Clone()
	local Vert = panicScreen.PanicEffectVerticalShoot:Clone()

	Horz.Parent, Vert.Parent = panicScreen, panicScreen

	Horz.ImageTransparency = 1
	Vert.ImageTransparency = 1

	local silly = nil

	local cameraEffect = _camera.new(-12, 9999, TweenInfo.new(10, Enum.EasingStyle.Exponential))
	cameraEffect:Play()

	connect1 = rns.Heartbeat:Connect(function(dt)
		accumulated += dt
		if accumulated > 0.6 then
			whoops.haha.Visible = not whoops.haha.Visible 

			whoops.haha.Text = texts[math.random(1, #texts)]
			
			accumulated = 0 
		end

		if currentTargetKey ~= nil then
			timeRemaining -= dt

			if timeRemaining <= 0 then
				whoops.haha.Text = endspielNachrichten[math.random(1, #endspielNachrichten)]

				rs.RemoteEvents.Death["NoInput?"]:Fire()
				rs.RemoteEvents.Weapons["MINIGAME!MINIGAME!MINIGAME!"]:FireServer(false)

				connect1:Disconnect()
				inputConnect:Disconnect()

				ts:Create(ls.TIMETOSUFFER, TweenInfo.new(10, Enum.EasingStyle.Exponential), { Contrast = 0, Brightness = 0 }):Play()
				cameraEffect:Stop()
			
				ts:Create(Horz, TweenInfo.new(7, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				ts:Create(Vert, TweenInfo.new(7, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				task.delay(4, function()
					Horz:Destroy()
					Vert:Destroy()
				end)

				ts:Create(whoops.Base, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Base.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				ts:Create(whoops.Base.Frame.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				whoops.Progress.Size = UDim2.fromScale(0, 0.464)
				ts:Create(whoops.Progress, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.CornerEffects.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				ts:Create(whoops.Frame.ButtonFrame, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Frame.ButtonImage, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()

				task.delay(7, function()
					ts:Create(whoops.haha, TweenInfo.new(4, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
					ts:Create(whoops.haha.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				end)

				ts:Create(rs.Sounds.Death.YOULOOKNERVOUS, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
				task.delay(2, function()
					rs.Sounds.Death.YOULOOKNERVOUS.Volume = 0.5
					rs.Sounds.Death.YOULOOKNERVOUS:Stop()
				end)

				task.delay(7, function() gui.MouseGUI.Enabled = true end)

				task.delay(12, function()
					ts:Create(rs.Sounds.Injuries.Heartbeat, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.delay(4, function()
						rs.Sounds.Injuries.Heartbeat.Volume = 0.5
						rs.Sounds.Injuries.Heartbeat:Stop()
					end)
				end)

				silly:Stop()
				whoops.Frame.ButtonText.Text = ""

				rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Stop()
				rs.Sounds.Jumpscares.DOIT:Stop()	
			
				rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Stop()
				rs.Sounds.Death.DOYOUFEELGUILTYET:Stop()

			end
		end
	end)

	rs.Sounds.Injuries.Heartbeat:Play()

	ts:Create(ls.TIMETOSUFFER, TweenInfo.new(10, Enum.EasingStyle.Exponential), { Contrast = 1, Brightness = 0.4 }):Play()

	ts:Create(Horz, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 0 }):Play()
	ts:Create(Vert, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 0 }):Play()

	ts:Create(whoops.Base, TweenInfo.new(2, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0 }):Play()
	ts:Create(whoops.Base.UIStroke, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Transparency = 0 }):Play()
	ts:Create(whoops.Base.Frame.UIStroke, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Transparency = 0 }):Play()

	whoops.Progress.Size = UDim2.fromScale(0, 0.464)
	ts:Create(whoops.Progress, TweenInfo.new(2, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0 }):Play()
	ts:Create(whoops.CornerEffects.UIStroke, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Transparency = 0 }):Play()

	task.wait(1.4)

	ts:Create(whoops.Frame.ButtonFrame, TweenInfo.new(1.7, Enum.EasingStyle.Exponential), { BackgroundTransparency = 0.5 }):Play()
	ts:Create(whoops.Frame.ButtonImage, TweenInfo.new(1.7, Enum.EasingStyle.Exponential), { ImageTransparency = 0 }):Play()

	local shake = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
		camera.CFrame = camera.CFrame * cfShake
	end)

	shake:Start()

	local camShakeInst = _shake.CameraShakeInstance.new(0.4, 40, 4, 20)
	camShakeInst.PositionInfluence = Vector3.new(0.4, 0.4, 0.4)
	camShakeInst.RotationInfluence = Vector3.new(2, 2, 2)
	
	shake:Shake(camShakeInst)

	task.wait(2.4)

	rs.Sounds.Death.TIMETOSTART:Play()
	rs.Sounds.Death.YOULOOKNERVOUS:Play()

	rs.RemoteEvents.Death["NoInput?"]:Fire()
	local randomAction: Enum.KeyCode = rs.RemoteEvents.Death.PassRandomKeyData:InvokeServer(player)

	silly = _silly.new(string.upper(TransformEnumName(randomAction.Name)), whoops.Frame.ButtonText, 0.04, {"?"})
	silly:Play()

	rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Play()
	rs.Sounds.Jumpscares.DOIT:Play()	

	rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Play()
	rs.Sounds.Death.DOYOUFEELGUILTYET:Play()

	currentTargetKey = randomAction
	timeRemaining = math.random(900, 1800) / 1000

	local tween = ts:Create(whoops.Progress, TweenInfo.new(timeRemaining, Enum.EasingStyle.Linear), { 
		Size = UDim2.fromScale(1.376, 0.464), BackgroundColor3 = Color3.fromRGB(140, 0, 0) })
	tween:Play()

	local weStoppingAt = math.random(12, 24)
	local counter = 0
	inputConnect = uis.InputBegan:Connect(function(input)
		if input.KeyCode == randomAction or (input.UserInputType == Enum.UserInputType.MouseButton3 and randomAction == Enum.KeyCode.MouseMiddleButton) then
			currentTargetKey = nil
			counter += 1

			ls.GOODREACTION.Contrast = 1
			ls.GOODREACTION.TintColor = Color3.fromRGB(140, 0, 0)
			ts:Create(ls.GOODREACTION, TweenInfo.new(1.2, Enum.EasingStyle.Exponential), { Contrast = 0, TintColor = Color3.fromRGB(255, 255, 255) }):Play()

			local sound = math.random(1, 3)
			rs.Sounds.Death[sound]:Play()

			local shakeShakey = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)
		
			shakeShakey:Start()
		
			local camShakeInst1 = _shake.CameraShakeInstance.new(5, 10, 0, 1.5)
			camShakeInst1.PositionInfluence = Vector3.new(0.25, 0.25, 0.25)
			camShakeInst1.RotationInfluence = Vector3.new(4, 1, 1)
			
			shakeShakey:Shake(camShakeInst1)

			_camera.new(10, 0.4, TweenInfo.new(0.4, Enum.EasingStyle.Exponential)):Play()

			silly:Stop()

			silly = _silly.new("?", whoops.Frame.ButtonText, 0.001, {"!"})
			silly:Play()

			tween:Cancel()

			tween = ts:Create(whoops.Progress, TweenInfo.new(0.4), { Size = UDim2.fromScale(0, 0.464), BackgroundColor3 = Color3.fromRGB(60, 80, 190) })
			tween:Play()

			task.wait(0.4)

			rs.Sounds.Death.TRYME:Play()

			randomAction = rs.RemoteEvents.Death.PassRandomKeyData:InvokeServer(player)
			silly:Stop()
			
			silly = _silly.new(string.upper(TransformEnumName(randomAction.Name)), whoops.Frame.ButtonText, 0.04, {"?"})
			silly:Play()
		
			currentTargetKey = randomAction
			timeRemaining = math.random(900, 1800) / 1000
		
			tween = ts:Create(whoops.Progress, TweenInfo.new(timeRemaining, Enum.EasingStyle.Linear), { 
				Size = UDim2.fromScale(1.376, 0.464), BackgroundColor3 = Color3.fromRGB(140, 0, 0) })
			tween:Play()

			if counter >= weStoppingAt then
				connect1:Disconnect()
				inputConnect:Disconnect()

				whoops.haha.Visible = true
				whoops.haha.Text = "[ YOU LEAVE VICTORIOUS THIS TIME ]"
				ts:Create(ls.TIMETOSUFFER, TweenInfo.new(10, Enum.EasingStyle.Exponential), { Contrast = 0, Brightness = 0 }):Play()
				cameraEffect:Stop()
			
				ts:Create(Horz, TweenInfo.new(7, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				ts:Create(Vert, TweenInfo.new(7, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()
				task.delay(4, function()
					Horz:Destroy()
					Vert:Destroy()
				end)

				ts:Create(whoops.Base, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Base.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				ts:Create(whoops.Base.Frame.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				whoops.Progress.Size = UDim2.fromScale(0, 0.464)
				ts:Create(whoops.Progress, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.CornerEffects.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
			
				ts:Create(whoops.Frame.ButtonFrame, TweenInfo.new(4, Enum.EasingStyle.Exponential), { BackgroundTransparency = 1 }):Play()
				ts:Create(whoops.Frame.ButtonImage, TweenInfo.new(4, Enum.EasingStyle.Exponential), { ImageTransparency = 1 }):Play()

				task.delay(7, function()
					ts:Create(whoops.haha, TweenInfo.new(4, Enum.EasingStyle.Exponential), { TextTransparency = 1 }):Play()
					ts:Create(whoops.haha.UIStroke, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Transparency = 1 }):Play()
				end)

				ts:Create(rs.Sounds.Death.YOULOOKNERVOUS, TweenInfo.new(2, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
				task.delay(2, function()
					rs.Sounds.Death.YOULOOKNERVOUS.Volume = 0.5
					rs.Sounds.Death.YOULOOKNERVOUS:Stop()
				end)

				task.delay(7, function() gui.MouseGUI.Enabled = true end)

				task.delay(12, function()
					ts:Create(rs.Sounds.Injuries.Heartbeat, TweenInfo.new(4, Enum.EasingStyle.Exponential), { Volume = 0 }):Play()
					task.delay(4, function()
						rs.Sounds.Injuries.Heartbeat.Volume = 0.5
						rs.Sounds.Injuries.Heartbeat:Stop()
					end)
				end)

				rs.Sounds.Injuries.SEEMSLIKEIWONTBESTANDINGUPAGAIN:Stop()
				rs.Sounds.Jumpscares.DOIT:Stop()	
			
				rs.Sounds.Death.MINIGAMEMINIGAMEMINIGAME:Stop()
				rs.Sounds.Death.DOYOUFEELGUILTYET:Stop()

				rs.RemoteEvents.Death["NoInput?"]:Fire()
				rs.RemoteEvents.Weapons["MINIGAME!MINIGAME!MINIGAME!"]:FireServer(true)

				silly:Stop()

				whoops.Frame.ButtonText.Text = ""
			end
		else
			timeRemaining = math.clamp(timeRemaining - math.random(70, 220) / 1000, 0, 3)
			tween:Cancel()

			tween = ts:Create(whoops.Progress, TweenInfo.new(timeRemaining, Enum.EasingStyle.Linear), { 
				Size = UDim2.fromScale(1.376, 0.464), BackgroundColor3 = Color3.fromRGB(140, 0, 0) })
			tween:Play()
			rs.Sounds.Menu.FAILURE:Play()
		end
	end)
end)

rns.Heartbeat:Connect(function(dt)
	if player.Character ~= nil then PlayAnimation() end

	if debounce > 0 then
		debounce -= dt
	end

	if gunningState == "Tough" then
		--! sanity check
		if css ~= nil then
			if css._running then return else
				css = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
					camera.CFrame = camera.CFrame * cfShake
				end)
	
				css:Start()
	
				local camShakeInst = _shake.CameraShakeInstance.new(0.4, 20, 2, 28)
				camShakeInst.PositionInfluence = Vector3.new(0.15, 0.15, 0.15)
				camShakeInst.RotationInfluence = Vector3.new(0.8, 0.8, 0.8)
				
				css:Shake(camShakeInst)
			end
		else
			css = _shake.new(Enum.RenderPriority.Camera.Value, function(cfShake)
				camera.CFrame = camera.CFrame * cfShake
			end)

			css:Start()

			local camShakeInst = _shake.CameraShakeInstance.new(0.4, 20, 2, 28)
			camShakeInst.PositionInfluence = Vector3.new(0.15, 0.15, 0.15)
			camShakeInst.RotationInfluence = Vector3.new(0.8, 0.8, 0.8)
			
			css:Shake(camShakeInst)
		end
	end

	for i, _ in pairs(trackedBullets) do
		if player.Character.Humanoid:GetState() == Enum.HumanoidStateType.Ragdoll then return end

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
			cs:ShakeOnce(2, 6, 0, 0.4, Vector3.new(0.17, 0.17, 0.17), Vector3.new(2, 1, 1))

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