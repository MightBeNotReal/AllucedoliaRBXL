local textGlitcher = require(script.Parent.TextGlitchEffect)
local ts = game:GetService("TweenService")

export type CSNSMessage = {
	FullString: string,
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
	
	function CSNSAction.DestroyCSNSMessage(Player: Player, MessageIdentifier: string): ()
		local CSNS = Player.PlayerGui:WaitForChild("CSNSGUI").MainFrame.List

		local message = CSNS:FindFirstChild(MessageIdentifier)

		if not message then return warn("It's not an error just hi :D") end

		task.spawn(function()
			ts:Create(message, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
		end)

		for _, v in message:GetDescendants() do
			if v:IsA("Frame") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
				end)
			elseif v:IsA("TextBox") then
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
	
	function CSNSAction:PushMessage(): ()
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
			
			warning.Text = "<"
			warning.TextColor3 = self.MessageColor
			
			warning.BeepBoop:Destroy()
			warning.Visible = true
		end
		
		message.Visible = true
		
		local text = textGlitcher.new(self.FullString, message.MessageText, {
			TweenInfo = TweenInfo.new(1.2, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut),
			Reversed = false, SingleGlitch = false
		})
		text:GlitchText()
	end
	
	function CSNSAction:DestroyMessage(MessageIdentifier: string): ()
		local CSNS = self.Player.PlayerGui:WaitForChild("CSNSGUI").MainFrame.List
		
		local message = CSNS:FindFirstChild(MessageIdentifier)
		
		if not message then return warn("I'm very sorry but it's an error >:") end
		
		task.spawn(function()
			ts:Create(message, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
		end)
		
		for _, v in message:GetDescendants() do
			if v:IsA("Frame") then
				task.spawn(function()
					ts:Create(v, TweenInfo.new(1), { BackgroundTransparency = 1}):Play()
				end)
			elseif v:IsA("TextBox") then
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