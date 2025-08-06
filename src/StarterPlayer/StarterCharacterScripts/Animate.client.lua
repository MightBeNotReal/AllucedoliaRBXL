local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
-- humanoidAnimatePlayEmote.lua

local Figure = script.Parent
local Humanoid = Figure:WaitForChild("Humanoid")
local pose = "Standing"

local _camera = require(script.Parent:WaitForChild("MovementClient").CameraManager)

local userAnimateScaleRunSuccess, userAnimateScaleRunValue = pcall(function() return UserSettings():IsUserFeatureEnabled("UserAnimateScaleRun") end)
local userAnimateScaleRun = userAnimateScaleRunSuccess and userAnimateScaleRunValue

local function getRigScale()
	if userAnimateScaleRun then
		return Figure:GetScale()
	else
		return 1
	end
end

-- TODO: TODO: very TODO: we need strafing anims

local lastAnim = ""
local currentAnimInstance: Animation = nil
local currentAnimTrack: AnimationTrack = nil
local currentAnimKeyframeHandler = nil

local currentStrafeAnim: Animation = nil
local currentStrafeTrack: AnimationTrack = nil

-- TODO: there should be a framework that allows to change animation sets
local specialBreakoutAnim = "rbxassetid://92576716611428"
local animNames = {
	idle = 	{	
		        { id = "rbxassetid://102589776866126", weight = 20 },
				{ id = "rbxassetid://121471317635604", weight = 14 },
				{ id = "rbxassetid://73256303743378", weight = 6 },
				{ id = "rbxassetid://101736146642258", weight = 3, special = true },

				transitionTime = 0.7,
			},
	walk = 	{ 	
		        { id = "rbxassetid://87432220688072", weight = 10 },
          
          strafing = true,
				-- TODO: Idle special walking animations cuz yeah
	        }, 
    -- TODO: redo this animation
    walkInjuryR = { 	
				{ id = "rbxassetid://71264780700073", weight = 10, speed = 0.75 } 
			}, 
	walkInjuryL = { 	
				{ id = "rbxassetid://126908891590392", weight = 10, speed = 0.75 } 
			}, 
	sideR = {
		        { id = "rbxassetid://113295559071769", weight = 10, speed = 0.85 }
          strafing = true,
	        },
	sideL = {
		        { id = "rbxassetid://83682862412543", weight = 10, speed = 0.85 }
          strafing = true,
	        },
	backw = {
		        { id = "rbxassetid://116416462715132", weight = 10, speed = 0.75 }
          strafing = true
	        },
	runr =  {
		        { id = "rbxassetid://16477379478", weight = 10 }	
	        },
}

local nonuniqueAnimsSinceLastSpecial = 0
local nonuniqueAnimReqForASpecial = 5

local animator = if Humanoid then Humanoid:FindFirstChildOfClass("Animator") else nil
if animator then
	local animTracks = animator:GetPlayingAnimationTracks()
	for _, track in ipairs(animTracks) do
		track:Stop(0)
		track:Destroy()
	end
end

for i, v in animNames do
	local totalWeight = 0
	for _, vv in v do
		if typeof(vv) ~= "table" then continue end

		totalWeight += vv.weight

		local anim = Instance.new("Animation")
		anim.AnimationId = vv.id

		vv.anim = anim 
	end

	if totalWeight == 0 then error("No animations in.. ".. i) end
	v.totalWeight = totalWeight
end

local camera = workspace.CurrentCamera
local specialAnimations = {
	-- idle special animation
	[animNames.idle[4].id] = function()
		_camera.TakeOwnership("IdleAnimator")
		camera.CameraType = Enum.CameraType.Scriptable

		task.delay(0.4, function()
			RunService:BindToRenderStep("CameraFollow", Enum.RenderPriority.Camera.Value, function()
				camera.CFrame = Figure.CameraPart.CFrame
			end)

			currentAnimTrack.Stopped:Once(function()
    			RunService:UnbindFromRenderStep("CameraFollow")

				local anim = Instance.new("Animation")
				anim.AnimationId = specialBreakoutAnim

				local breakOutTrack = animator:LoadAnimation(anim)
				breakOutTrack.Priority = Enum.AnimationPriority.Action
		 
				breakOutTrack:Play(0.2)

				breakOutTrack.Stopped:Once(function()
					anim:Destroy()
					breakOutTrack:Destroy()
				end)

				_camera.GiveUpOwnership()
			end)
		end)
	end
}

local function playAnimation(animName, transitionTime, humanoid) 
	local roll = math.random(1, animNames[animName].totalWeight) 
	local idx = 1

	local isSpecial = false
	while roll > animNames[animName][idx].weight do
		roll = roll - animNames[animName][idx].weight
		idx += 1

		if animNames[animName][idx].special then
			if nonuniqueAnimsSinceLastSpecial < nonuniqueAnimReqForASpecial then idx -= 1 break end

			isSpecial = true
			nonuniqueAnimsSinceLastSpecial = 0
			break
		end
	end

	local anim = animNames[animName][idx].anim
	if anim ~= currentAnimInstance then
  local strafing = animNames[lastAnim].strafing == true 

		if lastAnim ~= animName then nonuniqueAnimsSinceLastSpecial = 0 end
		lastAnim = animName

		nonuniqueAnimsSinceLastSpecial += 1

  if strafing then
    if currentStrafeTrack ~= nil then
			   currentStrafeTrack:Stop(transitionTime)
			   currentStrafeTrack:Destroy()
		  end
  else
		  if currentAnimTrack ~= nil then
			   currentAnimTrack:Stop(transitionTime)
			   currentAnimTrack:Destroy()
    end
		end

		local speed = animNames[animName][idx].speed or 1
	
		local track = animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Idle
		track.Looped = true
		 
		track:Play(transitionTime)
  if strafing then
     currentStrafeTrack = track 
  else 
     currentAnimTrack = track 
     currentAnimInstance = anim
  end

		track:AdjustSpeed(speed)

		if currentAnimKeyframeHandler then currentAnimKeyframeHandler:Disconnect() end
		currentAnimKeyframeHandler = currentAnimTrack.DidLoop:Connect(function()
			playAnimation(animName, animNames[animName].transitionTime or 0.5, humanoid)
		end)
	end

	if isSpecial then
		if specialAnimations[animNames[animName][idx].id] then
			specialAnimations[animNames[animName][idx].id]()

			-- TODO: maybe customize transition time?
			TweenService:Create(camera, TweenInfo.new(0.4), { CFrame = Figure.CameraPart.CFrame }):Play()
		end 
	end
end

local function onRunning(speed)
	speed /= getRigScale()
	
	if speed > 0.01 then
		local direction = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.LookVector)
		local sideDirection = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.RightVector)
		if sideDirection < -0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("sideL", 0.4, Humanoid)
			end

		elseif sideDirection > 0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("sideR", 0.4, Humanoid)
			end

		elseif direction > 0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("walk", 0.4, Humanoid)
			end

		elseif direction < -0.7 then
			playAnimation("backw", 0.4, Humanoid)

		end
		
		pose = "Running"
	else
		playAnimation("idle", 0.7, Humanoid)
		pose = "Standing"
	end
end

local function move()
	if (pose == "Running") then
		local direction = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.LookVector)
		local sideDirection = Humanoid.MoveDirection:Dot(Figure:WaitForChild("HumanoidRootPart").CFrame.RightVector)
		if sideDirection < -0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("sideL", 0.4, Humanoid)
			end
	
		elseif sideDirection > 0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("sideR", 0.4, Humanoid)
			end
		elseif direction > 0.7 then
			if Humanoid.WalkSpeed > 21 then
				playAnimation("runr", 0.1, Humanoid)
			else
				playAnimation("walk", 0.4, Humanoid)
			end
	
		elseif direction < -0.7 then
			playAnimation("backw", 0.4, Humanoid)
	
		end
	end
end

Humanoid.Running:connect(onRunning)

-- initialize to idle
playAnimation("idle", 0, Humanoid)
pose = "Standing"

while Figure.Parent ~= nil do
	move()
	task.wait()
end