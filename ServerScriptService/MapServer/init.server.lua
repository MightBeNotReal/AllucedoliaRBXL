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

local lastPositions = {}
local timeLimit = {}

pls.PlayerAdded:Connect(function(plr)
	lastPositions[plr] = Vector3.new(0, 0, 0)
	timeLimit[plr] = 0
end)

pls.PlayerRemoving:Connect(function(plr)
	lastPositions[plr] = nil
end)

roomOverlapChecks.FilterType = Enum.RaycastFilterType.Include
rns.Heartbeat:Connect(function(dt)
	local players = pls:GetPlayers()
	for i, v in ipairs(players) do
		if timeLimit[v] > 0 then
			timeLimit[v] -= dt
			table.remove(players, i)
		continue end

		if not v.Character or not v.Character:FindFirstChild(v.Name.. "CharacterBox") then table.remove(players, i) continue end

		local curPos = v.Character.Torso.Position
		local diff = (lastPositions[v] - curPos).Magnitude

		lastPositions[v] = curPos
		if diff < 0.01 then table.remove(players, i) end
	end

    for i, v in ipairs(itemList.MovingLightSurfaces) do
        local item = v[1]
        local lastPos = v[2]
        local lastRoom = v[3]

		if not item.Parent then table.remove(itemList.MovingLightSurfaces, i) continue end

        local partToCheckFor = v[1].Parent
        if (lastPos - partToCheckFor.Position).Magnitude < 0.01 then continue end

        if lastRoom then
			local roomsToCheck = {}
			table.insert(roomsToCheck, lastRoom)

			for _, connectedRoom in ipairs(lastRoom.ConnectedRooms) do
				table.insert(roomsToCheck, rooms[connectedRoom])
			end

			for _, vv in ipairs(roomsToCheck) do
				roomOverlapChecks.FilterDescendantsInstances = {partToCheckFor}

				local parts = workspace:GetPartsInPart(vv.RoomBox, roomOverlapChecks)
				if parts[1] == partToCheckFor then
                    itemList.MovingLightSurfaces[i][3] = vv

                    if lastRoom.Index == vv.Index then break end

                    table.remove(lastRoom.LightSurfaces, table.find(lastRoom.LightSurfaces, item))
                    table.insert(vv.LightSurfaces, item)

                    for _, player in ipairs(pls:GetPlayers()) do
                        local curRoom = require(player.PlayerData).CurrentRoom
                        if not curRoom then continue end

                        if curRoom.Index == vv.Index or table.find(curRoom.ConnectedRooms, vv.Index) then
                            _binder.tellSomething("RoomLightSurfacesChanged", player, vv.Index, vv.LightSurfaces)
                        end
                    end
                    break
                end
			end
        else
            for _, vv in ipairs(rooms) do
                roomOverlapChecks.FilterDescendantsInstances = {partToCheckFor}

                local parts = workspace:GetPartsInPart(vv.RoomBox, roomOverlapChecks)
                if parts[1] == partToCheckFor then
                    itemList.MovingLightSurfaces[i][3] = vv

                    for _, player in ipairs(pls:GetPlayers()) do
                        local curRoom = require(player.PlayerData).CurrentRoom
                        if not curRoom then continue end

                        if curRoom.Index == vv.Index or table.find(curRoom.ConnectedRooms, vv.Index) then
                            _binder.tellSomething("RoomLightSurfacesChanged", player, vv.Index, vv.LightSurfaces)
                        end
                    end
                    break
                end
            end
        end
        itemList.MovingLightSurfaces[i][2] = partToCheckFor.Position
    end

	for playerIndex, vv in ipairs(players) do
		if not vv.Character:FindFirstChild("Torso") then continue end

		local oldRoom = require(vv.PlayerData).CurrentRoom and require(vv.PlayerData).CurrentRoom.Index or 0
		if require(vv.PlayerData).CurrentRoom then
			local roomsToCheck = {}
			table.insert(roomsToCheck, require(vv.PlayerData).CurrentRoom)

			for _, connectedRoom in ipairs(require(vv.PlayerData).CurrentRoom.ConnectedRooms) do
				table.insert(roomsToCheck, rooms[connectedRoom])
			end

			for _, v in ipairs(roomsToCheck) do
				roomOverlapChecks.FilterDescendantsInstances = {vv.Character.Torso}

				local parts = workspace:GetPartsInPart(v.RoomBox, roomOverlapChecks)
				if parts[1] == vv.Character.Torso then
					require(vv.PlayerData).CurrentRoom = v
					table.remove(players, playerIndex)
                    break
				end
			end
		else
			for _, v in ipairs(rooms) do
				roomOverlapChecks.FilterDescendantsInstances = {vv.Character.Torso}

				local parts = workspace:GetPartsInPart(v.RoomBox, roomOverlapChecks)
				if parts[1] == vv.Character.Torso then
					require(vv.PlayerData).CurrentRoom = v
					table.remove(players, playerIndex)
                    break
				end
			end
		end

		if oldRoom ~= require(vv.PlayerData).CurrentRoom.Index then
			local allConnected = {}
			for _, v in ipairs(require(vv.PlayerData).CurrentRoom.ConnectedRooms) do
				table.insert(allConnected, rooms[v])
			end

			_binder.tellSomething("UpdateRoom", vv, require(vv.PlayerData).CurrentRoom, allConnected)
			timeLimit[vv] = 0.2
		end
	end
end)