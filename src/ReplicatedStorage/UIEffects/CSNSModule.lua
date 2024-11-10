local textGlitcher = require(script.Parent.TextGlitchEffect)
local ts = game:GetService("TweenService")

export type CSNSMessage = {
	FullString: string,
	Prefix: string,
	MessageIdentifier: string,
	Player: Player,
	IsWarning: boolean,
	MessageColor: Color3
}

local CSNSAction = {} do
	CSNSAction.__index = CSNSAction
	
	function CSNSAction.FetchMessage(FullString: string, MessageIdentifier: string, Player: Player, info: {}) : CSNSMessage
		if type(FullString) ~= 'string' or type(MessageIdentifier) ~= "string" then
			warn('ERHM MISS WULFI READ THE FUCKING DOCUMENTATION')
		end
		
		local self = setmetatable({}, CSNSAction)

		self.FullString = FullString
		self.MessageIdentifier = MessageIdentifier
		
		self.Player = Player
		
		self.IsWarning = info.IsWarning or false
		
		self.MessageColor = info.MessageColor or Color3.fromRGB(0, 0, 0)

		return self
	end

	function CSNSAction.FetchNonCSNSMsg(FullString: string, prefix: string, Player: Player, messageColor) : CSNSMessage
		local self = setmetatable({}, CSNSAction)

		self.FullString = FullString
		self.Prefix = prefix
		
		self.Player = Player

		self.MessageColor = messageColor or Color3.fromRGB(220, 220, 220)

		return self
	end
	
	function CSNSAction.DestroyCSNSMessage(Player: Player, MessageIdentifier: string): ()
		local CSNS = Player.PlayerGui:WaitForChild("CSNSGUI").MainFrame.List

		local message = CSNS:FindFirstChild(MessageIdentifier)

		if not message then return end

		task.spawn(function()
			ts:Create(message, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
		end)

		message.Name = "Deleting"
		for _, v in message:GetDescendants() do
			if v:IsA("Frame") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
				end)
			elseif v:IsA("TextLabel") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { TextTransparency = 1}):Play()
				end)
			elseif v:IsA("UIStroke") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { Transparency = 1}):Play()
				end)
			end
		end

		task.wait(1)

		message:Destroy()
	end
	
	function CSNSAction:PushMessage(isCSNS: true): ()
		if isCSNS then
			local CSNS = self.Player.PlayerGui:WaitForChild("CSNSGUI").MainFrame.List
		
			local message = CSNS:WaitForChild("MessageExample"):Clone()
			message.Name = self.MessageIdentifier
			message.Parent = CSNS
			
			local cornerEffects = message:WaitForChild("CornerEffects")
			cornerEffects.UIStroke.Color = self.MessageColor
			
			if self.IsWarning then
				message:WaitForChild("WarningText").Text = "!"
			else
				local warning = message:WaitForChild("WarningText")
				
				warning.Text = ">"
				warning.TextColor3 = self.MessageColor
				
				warning.BeepBoop:Destroy()
				warning.Visible = true
			end
			
			message.Visible = true
			
			textGlitcher.new(self.FullString, message.MessageText, {
				TweenInfo = TweenInfo.new(1.4, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
				Reversed = false, SingleGlitch = false }):GlitchText()
		elseif not isCSNS then
			local yapGui = self.Player.PlayerGui.CSNSGUI.YappingFrame

			local message = yapGui.MessageExample:Clone()
			message.Name = "Message"
			message.Parent = yapGui

			message.MessageText.TextColor3 = self.MessageColor

			message.Visible = true

			local stringT = '"'.. self.FullString.. '"'
			textGlitcher.new(stringT, message.MessageText, {
				TweenInfo = TweenInfo.new(2.6, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
				Reversed = true, SingleGlitch = false, Suffix = "-", MaintainEndTextAfterGlitch = true, Prefix = self.Prefix }):GlitchText("Suffix")

			task.delay(13.4, function()
				if message:FindFirstChild("MessageText") == nil then return end

				message.Name = "Deleting"
				ts:Create(message.MessageText, TweenInfo.new(1.4, Enum.EasingStyle.Quint), { TextTransparency = 1 }):Play()
				task.wait(1.4)
				message:Destroy()
			end)
		end
	end
	
	function CSNSAction:DestroyMessage(MessageIdentifier: string): ()
		local CSNS = self.Player.PlayerGui:WaitForChild("CSNSGUI").MainFrame.List
		
		local message = CSNS:FindFirstChild(MessageIdentifier)
		
		if not message then return end
		
		task.spawn(function()
			ts:Create(message, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
		end)
		
		message.Name = "Deleting"
		for _, v in message:GetDescendants() do
			if v:IsA("Frame") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
				end)
			elseif v:IsA("TextLabel") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { TextTransparency = 1}):Play()
				end)
			elseif v:IsA("UIStroke") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { Transparency = 1}):Play()
				end)
			end
		end

		task.wait(1)

		message:Destroy()
	end
end

return CSNSAction