local rns = game:GetService("RunService")
local pls = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)

local CHUNK_TARGET = 4

local function computeChunkSizes(length: number, target: number): { number }
	local divisions = math.max(1, math.floor(length / target + 0.5))
	local chunkSize = length / divisions
	local sizes = table.create(divisions, chunkSize)
	return sizes
end

local function computeOffsets(chunkSizes: { number }): { number }
	local total = 0
	for _, c in chunkSizes do
		total += c
	end

	local offsets = table.create(#chunkSizes)
	local cursor = -total / 2
	for _, c in chunkSizes do
		table.insert(offsets, cursor + c / 2)
		cursor += c
	end
	return offsets
end

local function getSmallestAxis(size: Vector3): string
	local axes = { "X", "Y", "Z" }
	local smallest = axes[1]
	for _, axis in axes do
		if (size :: any)[axis] < (size :: any)[smallest] then
			smallest = axis
		end
	end
	return smallest
end

local function voxelizePart(part: BasePart, axisMode: { [string]: string }): { BasePart }
	local size = part.Size
	local chunkSizes: { [string]: { number } } = {}

	for _, axis in { "X", "Y", "Z" } do
		local length = (size :: any)[axis]
		if axisMode[axis] == "divide" then
			chunkSizes[axis] = computeChunkSizes(length, CHUNK_TARGET)
		else
			chunkSizes[axis] = { length }
		end
	end

	local xOffsets = computeOffsets(chunkSizes.X)
	local yOffsets = computeOffsets(chunkSizes.Y)
	local zOffsets = computeOffsets(chunkSizes.Z)

	local newParts: { BasePart } = {}
	local originalCFrame = part.CFrame
	local parent = part.Parent

	for xi, xSize in chunkSizes.X do
		for yi, ySize in chunkSizes.Y do
			for zi, zSize in chunkSizes.Z do
				local voxel = part:Clone()
				if voxel:HasTag("ReflectionSurface") then
					voxel:RemoveTag("ReflectionSurface")
					voxel:SetAttribute("ReflectionDirection", nil)
					voxel:SetAttribute("ReflectionStrength", nil)
				end

				voxel.Size = Vector3.new(xSize, ySize, zSize)
				voxel.CFrame = originalCFrame * CFrame.new(xOffsets[xi], yOffsets[yi], zOffsets[zi])
				voxel.Parent = parent
				table.insert(newParts, voxel)
			end
		end
	end

	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = true
	part.CanTouch = false
	part.AudioCanCollide = false
	part.CastShadow = false
	part.EnableFluidForces = false

	return newParts
end

local function voxelizeWall(part: BasePart): { BasePart }
	local smallestAxis = getSmallestAxis(part.Size)
	local axisMode: { [string]: string } = {}
	for _, axis in { "X", "Y", "Z" } do
		axisMode[axis] = if axis == smallestAxis then "fixed" else "divide"
	end
	return voxelizePart(part, axisMode)
end

local function voxelizeFloor(part: BasePart): { BasePart }
	return voxelizePart(part, { X = "divide", Y = "fixed", Z = "divide" })
end

for _, wall in ipairs(workspace.Map.Wallz:GetChildren()) do
    if not wall:IsA("Part") then continue end
	voxelizeWall(wall)
end

for _, floor in ipairs(workspace.Map.Floor:GetChildren()) do
    if not floor:IsA("Part") then continue end
	voxelizeFloor(floor)
end

local roomOverlapChecks = OverlapParams.new()
roomOverlapChecks.FilterType = Enum.RaycastFilterType.Exclude

local itemList = require(script.ItemList)
workspace.DescendantRemoving:Connect(function(child)
    if child.Name == "LightSurface" then
        local index = table.find(itemList.MovingLightSurfaces, child)
        if index then table.remove(itemList.MovingLightSurfaces, index) end
    end
end)

local rooms = {}
for i, room in ipairs(workspace.Rooms:GetChildren()) do
	local roomData = {}
	roomData.RoomBox = room

	roomData.Walls = {}
	roomData.Floors = {}
	roomData.Lights = {}
	roomData.Reflections = {}
	roomData.LightSurfaces = {}
	roomData.Index = i
	roomData.InverseCFrame = room.CFrame:Inverse()
	roomData.HalfSize = room.Size / 2

	roomOverlapChecks.FilterDescendantsInstances = {room}
	local allParts = workspace:GetPartsInPart(room, roomOverlapChecks)

	for _, v in ipairs(allParts) do
		for _, child in ipairs(v:GetDescendants()) do
			if child:IsA("Light") then
				table.insert(roomData.Lights, child)
			end
		end
		if v.Parent.Name == "Wallz" then table.insert(roomData.Walls, v) elseif v.Parent.Name == "Floor" then table.insert(roomData.Floors, v) end
		if v:HasTag("ReflectionSurface") then
			table.insert(roomData.Reflections, v)
			v.CanQuery = false
		end

		local lightSurf = v:FindFirstChild("LightSurface")
		if lightSurf then table.insert(roomData.LightSurfaces, lightSurf) end
	end

	table.insert(rooms, roomData)
end

for _, room in ipairs(workspace.Rooms:GetChildren()) do
	local thisRoom = nil
	for _, v in ipairs(rooms) do
		if v.RoomBox == room then thisRoom = v break end
	end

	thisRoom.ConnectedRooms = {}
	for _, v in ipairs(room.ConnectedRooms:GetChildren()) do
		local roomObject = v.Value
		for roomIndex, vv in ipairs(rooms) do
			if vv.RoomBox == roomObject then table.insert(thisRoom.ConnectedRooms, roomIndex) break end
		end
	end
end

local CHECK_INTERVAL = 0.05
local MOVE_THRESHOLD = 0.01
local ROOM_COOLDOWN = 0.2

local lastPositions: { [Player]: Vector3 } = {}
local timeLimit: { [Player]: number } = {}
local playerDataCache = {}

local function getPlayerData(plr: Player)
	local data = playerDataCache[plr]
	if not data then
			local module = plr:FindFirstChild("PlayerData")
			if not module then return nil end
			data = require(module)
			playerDataCache[plr] = data
	end
	return data
end

local function registerPlayer(plr: Player)
	lastPositions[plr] = Vector3.zero
	timeLimit[plr] = 0
end

pls.PlayerAdded:Connect(registerPlayer)
for _, plr in pls:GetPlayers() do registerPlayer(plr) end

pls.PlayerRemoving:Connect(function(plr)
	lastPositions[plr] = nil
	timeLimit[plr] = nil
	playerDataCache[plr] = nil
end)

local function isInRoom(roomData, position: Vector3): boolean
	local p = roomData.InverseCFrame * position
	local h = roomData.HalfSize
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function findRoom(position: Vector3, current)
	if current then
		if isInRoom(current, position) then return current end
		for _, idx in current.ConnectedRooms do
				local r = rooms[idx]
				if isInRoom(r, position) then return r end
		end
	else
		for _, r in rooms do
				if isInRoom(r, position) then return r end
		end
	end
	return nil
end

local function broadcastLightSurfaces(room)
	for _, player in pls:GetPlayers() do
		local data = getPlayerData(player)
		local cur = data and data.CurrentRoom
		if cur and (cur.Index == room.Index or table.find(cur.ConnectedRooms, room.Index)) then
				_binder.tellSomething("RoomLightSurfacesChanged", player, room.Index, room.LightSurfaces)
		end
	end
end

local function updateMovingLightSurfaces()
	local moving = itemList.MovingLightSurfaces
	for i = #moving, 1, -1 do
		local entry = moving[i]
		local item = entry[1]
		local part = item.Parent
		if not part then
			table.remove(moving, i)
			continue
		end

		local pos = part.Position
		if (entry[2] - pos).Magnitude < MOVE_THRESHOLD then continue end
		entry[2] = pos

		local lastRoom = entry[3]
		local newRoom = findRoom(pos, lastRoom)
		if newRoom and newRoom ~= lastRoom then
			entry[3] = newRoom
			if lastRoom then
					local idx = table.find(lastRoom.LightSurfaces, item)
					if idx then table.remove(lastRoom.LightSurfaces, idx) end
					table.insert(newRoom.LightSurfaces, item)
			end
			broadcastLightSurfaces(newRoom)
		end
	end
end

local function updatePlayerRooms(step: number)
	for _, plr in pls:GetPlayers() do
		local cooldown = timeLimit[plr]
		if not cooldown then continue end
		if cooldown > 0 then
			timeLimit[plr] = cooldown - step
			continue
		end

		local char = plr.Character
		if not char or not char:FindFirstChild(plr.Name .. "CharacterBox") then continue end
		local torso = char:FindFirstChild("Torso")
		if not torso then continue end

		local pos = torso.Position
		local moved = (lastPositions[plr] - pos).Magnitude >= MOVE_THRESHOLD
		lastPositions[plr] = pos
		if not moved then continue end

		local data = getPlayerData(plr)
		if not data then continue end

		local oldRoom = data.CurrentRoom
		local newRoom = findRoom(pos, oldRoom)
		if newRoom and newRoom ~= oldRoom then
			data.CurrentRoom = newRoom

			local allConnected = {}
			for _, idx in newRoom.ConnectedRooms do
					table.insert(allConnected, rooms[idx])
			end

			_binder.tellSomething("UpdateRoom", plr, newRoom, allConnected)
			timeLimit[plr] = ROOM_COOLDOWN
		end
	end
end

local accumulator = 0
rns.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < CHECK_INTERVAL then return end
	local step = accumulator
	accumulator = 0

	updateMovingLightSurfaces()
	updatePlayerRooms(step)
end)