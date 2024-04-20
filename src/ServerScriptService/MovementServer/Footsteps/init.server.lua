game:GetService("ServerScriptService").ServerBindables.CharacterLoadedFirstTime.Event:Connect(function(p)
	local c = p.Character
	local x = script:GetChildren()
	if c:FindFirstChild('Sound') then
		c.Sound:Destroy()
	end
	for i = 1, #x do
		if c.HumanoidRootPart:FindFirstChild(x[i].Name) then continue end
		if x[i]:IsA('Script') then
			local e = x[i]:Clone()
			e.Parent = c.HumanoidRootPart
			e.Enabled = true
		else
			x[i]:Clone().Parent = c.HumanoidRootPart
		end
	end
	local r = c.Head:GetChildren()
	for i = 1,#r do
		if r[i]:IsA('Sound') then
			r[i]:Destroy()
		end
	end
end)

game.Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(function(c)
		local x = script:GetChildren()
		if c:FindFirstChild('Sound') then
			c.Sound:Destroy()
		end
		for i = 1, #x do
			if x[i]:IsA('Script') then
				local e = x[i]:Clone()
				e.Parent = c.HumanoidRootPart
				e.Enabled = true
			else
				x[i]:Clone().Parent = c.HumanoidRootPart
			end
		end
		local r = c.Head:GetChildren()
		for i = 1,#r do
			if r[i]:IsA('Sound') then
				r[i]:Destroy()
			end
		end
	end)
end)