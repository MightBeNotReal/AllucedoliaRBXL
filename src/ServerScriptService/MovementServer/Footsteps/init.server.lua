local pls = game:GetService("Players")

pls.PlayerAdded:Connect(function(p)
	p.CharacterAppearanceLoaded:Connect(function(c)
                -- this does not make any sense
                local clonedInstances = {}
		if c:FindFirstChild('Sound') then
			c.Sound:Destroy() -- do something with this
		end

		for _, v in pairs(script:GetChildren()) do
			if v:IsA('Script') then
				local clone = v:Clone()
				clone.Parent = c.HumanoidRootPart
				clone.Enabled = true
			else
				v:Clone().Parent = c.HumanoidRootPart
			end
		end
		
		for _, v in pairs(c.Head:GetChildren()) do
			if v:IsA('Sound') then
				v:Destroy()
			end
		end
		
		c.Humanoid.Died:Once(function())
			for _, v in pairs(clonedInstances) do
				v:Destroy()
			end
                         clonedInstances = nil
		end)
	end)
end)