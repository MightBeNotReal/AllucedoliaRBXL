local RunService = game:GetService("RunService")
Materials = script.Parent:WaitForChild("Materials")

RunService.Heartbeat:Connect(function()
	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {script.Parent.Parent}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local humPart: Part = script.Parent
	local part = workspace:Raycast(humPart.Position, Vector3.new(0, -20, 0), rayParams)
	
	if part then Materials.Value = part.Material.Name end
end)