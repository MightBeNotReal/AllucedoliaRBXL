local rns = game:GetService("RunService")
local tes = game:GetService("TextService")
local ts = game:GetService("TweenService")

export type ChatMessage = {
	message: string,
	totalTime: number,

	labelInstance: GuiLabel,
	basePosition: UDim2,

	currentAnimation: RBXScriptConnection,

	finishCallback: RBXScriptConnection,
	finishCallback: RBXScriptConnection,

	disposeConnect: RBXScriptConnection,
}

local chatGui = script:FindFirstAncestorOfClass("ScreenGui")

local module = {}
module.__index = module

module.AdditionalSlots = 0

module.PrefixNearestWrapper = '<font color="#465fde">x</font>'
module.PlayerMentionWrapper = '<font color="#465fde">x</font>'

module.MultiLineLimit = 53
module.Symbols = {" ", ".", "!", "?"}

module.PlayerMentions = {}

local function getStringSplits(input)
	local result = {}
	for non_word, word, final_non_word in input:gmatch("([^%w]*)(%w+)([^%w]*)") do
		if non_word ~= "" then
			table.insert(result, non_word)
		end

		table.insert(result, word)
		if final_non_word ~= "" then
			table.insert(result, final_non_word)
		end
	end
	return result
end

local styles = {
	["Nearest"] = function(self)
		local prefix, actualMessageText = self.message:match("(.+):(.+)")
		local totalSymbols = #prefix + #actualMessageText

		if module.CurrentRenderEffects[self] then module.CurrentRenderEffects[self] = 5000 end

		local formattedText = ""
		for _, v in getStringSplits(actualMessageText) do
			if table.find(module.PlayerMentions, string.lower(v)) then
				formattedText = formattedText.. "<mention>".. v.. "<mention/>"
			else
				formattedText = formattedText.. v
			end
		end

		local actualLengthMessage = formattedText
		actualLengthMessage:gsub("<mention>", "", 999)
		actualLengthMessage:gsub("<mention>/", "", 999)

		local completeLengthMessage = actualLengthMessage

		local label = self.labelInstance
		if label.Message.Text ~= "" then
			local presentMessage = " ".. label.Message.Text:match(":(.+)"):match("^%s*(.*)")
			totalSymbols += #presentMessage

			completeLengthMessage = " ".. label.Message.ContentText:match(":(.+)"):match("^%s*(.*)").. completeLengthMessage
			actualMessageText = presentMessage
		else actualMessageText = "" end

		local timePerChar = self.totalTime / #self.message

		local brokenThrough;

		local lastMentionIndexes = {0, 0}
		local lastMention = ""
		local lastMentionStart = 0
		local lastMentionEnd = 0
		for i = 1, #actualLengthMessage do
			local symbol = formattedText:sub(i, i)
			if lastMentionIndexes[2] < i then
				local _, iiStart = string.find(formattedText, "<mention>", i)
				local jjEnd, _ = string.find(formattedText, "<mention/>", i)

				formattedText = string.gsub(formattedText, "<mention>", "", 1)
				formattedText = string.gsub(formattedText, "<mention/>", "", 1)

				if iiStart and jjEnd then
					lastMentionIndexes = {iiStart - 9, jjEnd - 10}

					local firstLetter = formattedText:sub(iiStart - 8, iiStart - 8)
					formattedText = formattedText:sub(1, iiStart - 9).. string.upper(firstLetter).. formattedText:sub(iiStart - 7)
				end
			end
			
			if i > lastMentionIndexes[1] and i <= lastMentionIndexes[2] then
				if i == lastMentionIndexes[1] + 1 then
					lastMention = symbol

					local wrappedText = string.gsub(module.PlayerMentionWrapper, "x", lastMention)
					actualMessageText = actualMessageText.. wrappedText

					lastMentionStart, lastMentionEnd = string.find(actualMessageText, wrappedText, lastMentionStart)
				else
					lastMention = lastMention.. symbol

					local wrappedText = string.gsub(module.PlayerMentionWrapper, "x", lastMention)
					actualMessageText = 
						actualMessageText:sub(1, lastMentionStart - 1)..
						wrappedText.. actualMessageText:sub(lastMentionEnd + 1)

					lastMentionStart, lastMentionEnd = string.find(actualMessageText, wrappedText, lastMentionStart - 1)
				end
			else
				actualMessageText = actualMessageText.. symbol
			end

			local size = tes:GetTextSize(label.Message.ContentText, label.Message.TextSize, label.Message.Font, label.Message.AbsoluteSize)
			if size.X > label.Message.AbsoluteSize.X - 15 then
				label.Message.TextWrapped = true
				ts:Create(label, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.9, 0.2) }):Play()
				if not brokenThrough then
					actualMessageText = actualMessageText.. "-  "
					brokenThrough = true
				end 
			end

			if i < #actualLengthMessage and not table.find(module.Symbols, symbol)
			and not table.find(module.Symbols, formattedText:sub(i + 1, i + 1)) then
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. actualMessageText.. "-"
			else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. actualMessageText end

			if table.find(module.Symbols, symbol) then
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.5)
			else
				task.wait(timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2))
			end
			
			if i == #actualLengthMessage then self.finishedCallback() end
		end
	end,
	["NearestYell"] = function(self)
		local prefix, actualMessageText = self.message:match("(.+):(.+)")
		module.CurrentRenderEffects[self] = 700

		local formattedText = ""
		local totalSymbols = #prefix + #actualMessageText
		
		for _, v in getStringSplits(actualMessageText) do
			if table.find(module.PlayerMentions, string.lower(v)) then
				formattedText = formattedText.. "<mention>".. v.. "<mention/>"
			else
				formattedText = formattedText.. v
			end
		end

		local completeLengthMessage = formattedText
		completeLengthMessage:gsub("<mention>", "", 999)
		completeLengthMessage:gsub("<mention>/", "", 999)

		local currentText = ""

		local label = self.labelInstance
		if label.Message.Text ~= "" then
			currentText = " ".. label.Message.Text:match(":(.+)"):match("^%s*(.*)")
			totalSymbols += #currentText

			completeLengthMessage = " ".. label.Message.ContentText:match(":(.+)"):match("^%s*(.*)").. completeLengthMessage
		end

		local brokenThrough;

		local timePerChar = self.totalTime / #self.message
		for i = 1, #formattedText do
			local symbol = formattedText:sub(i, i)
			currentText = currentText.. symbol

			local size = tes:GetTextSize(label.Message.ContentText, label.Message.TextSize, label.Message.Font, label.Message.AbsoluteSize)
			if size.X > label.Message.AbsoluteSize.X - 15 then
				label.Message.TextWrapped = true
				ts:Create(label, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.9, 0.2) }):Play()
				if not brokenThrough then
					actualMessageText = actualMessageText.. "-  "
					brokenThrough = true
				end 
			end

			if i < #actualMessageText and not table.find(module.Symbols, symbol)
			and not table.find(module.Symbols, actualMessageText:sub(i + 1, i + 1)) then
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. "-"
			else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText end

			if math.random() > 0.75 then
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) / 2.5)
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText:sub(1, #currentText - 1)
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.4)

				if i < #formattedText and not table.find(module.Symbols, symbol)
				and not table.find(module.Symbols, formattedText:sub(i + 1, i + 1)) then
					label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. symbol.. "--"
				else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. symbol end
				
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) / 2)	

			else
				if table.find(module.Symbols, symbol) then
					task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.2)
				else
					task.wait(timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2))
				end
			end

			if i == #actualMessageText then
				module.CurrentRenderEffects[self] = 1700
				self.finishedCallback()
			end
		end
	end,
	["Radio"] = function(self)
		local prefix, actualMessageText = self.message:match("(.+):(.+)")
		local totalSymbols = #prefix + #actualMessageText

		if module.CurrentRenderEffects[self] then module.CurrentRenderEffects[self] = 5000 end

		local formattedText = ""
		for _, v in getStringSplits(actualMessageText) do
			if table.find(module.PlayerMentions, string.lower(v)) then
				formattedText = formattedText.. "<mention>".. v.. "<mention/>"
			else
				formattedText = formattedText.. v
			end
		end

		local actualLengthMessage = formattedText
		actualLengthMessage:gsub("<mention>", "", 999)
		actualLengthMessage:gsub("<mention>/", "", 999)

		local completeLengthMessage = actualLengthMessage

		local label = self.labelInstance
		if label.Message.Text ~= "" then
			local presentMessage = " ".. label.Message.Text:match(":(.+)"):match("^%s*(.*)")
			totalSymbols += #presentMessage

			completeLengthMessage = " ".. label.Message.ContentText:match(":(.+)"):match("^%s*(.*)").. completeLengthMessage
			actualMessageText = presentMessage
		else actualMessageText = "" end

		local timePerChar = self.totalTime / #self.message

		local brokenThrough;

		local lastMentionIndexes = {0, 0}
		local lastMention = ""
		local lastMentionStart = 0
		local lastMentionEnd = 0
		for i = 1, #actualLengthMessage do
			local symbol = formattedText:sub(i, i)
			if lastMentionIndexes[2] < i then
				local _, iiStart = string.find(formattedText, "<mention>", i)
				local jjEnd, _ = string.find(formattedText, "<mention/>", i)

				formattedText = string.gsub(formattedText, "<mention>", "", 1)
				formattedText = string.gsub(formattedText, "<mention/>", "", 1)

				if iiStart and jjEnd then
					lastMentionIndexes = {iiStart - 9, jjEnd - 10}

					local firstLetter = formattedText:sub(iiStart - 8, iiStart - 8)
					formattedText = formattedText:sub(1, iiStart - 9).. string.upper(firstLetter).. formattedText:sub(iiStart - 7)
				end
			end
			
			if i > lastMentionIndexes[1] and i <= lastMentionIndexes[2] then
				if i == lastMentionIndexes[1] + 1 then
					lastMention = symbol

					local wrappedText = string.gsub(module.PlayerMentionWrapper, "x", lastMention)
					actualMessageText = actualMessageText.. wrappedText

					lastMentionStart, lastMentionEnd = string.find(actualMessageText, wrappedText, lastMentionStart)
				else
					lastMention = lastMention.. symbol

					local wrappedText = string.gsub(module.PlayerMentionWrapper, "x", lastMention)
					actualMessageText = 
						actualMessageText:sub(1, lastMentionStart - 1)..
						wrappedText.. actualMessageText:sub(lastMentionEnd + 1)

					lastMentionStart, lastMentionEnd = string.find(actualMessageText, wrappedText, lastMentionStart - 1)
				end
			else
				actualMessageText = actualMessageText.. symbol
			end

			local size = tes:GetTextSize(label.Message.ContentText, label.Message.TextSize, label.Message.Font, label.Message.AbsoluteSize)
			if size.X > label.Message.AbsoluteSize.X - 15 then
				label.Message.TextWrapped = true
				ts:Create(label, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.9, 0.2) }):Play()
				ts:Create(label.SignalIcon, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.07, 0.6) }):Play()
				if not brokenThrough then
					actualMessageText = actualMessageText.. "-  "
					brokenThrough = true
				end 
			end

			if i < #actualLengthMessage and not table.find(module.Symbols, symbol)
			and not table.find(module.Symbols, formattedText:sub(i + 1, i + 1)) then
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. actualMessageText.. "-"
			else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. actualMessageText end

			if table.find(module.Symbols, symbol) then
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.5)
			else
				task.wait(timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2))
			end
			
			if i == #actualLengthMessage then self.finishedCallback() end
		end
	end,
	["RadioYell"] = function(self)
		local prefix, actualMessageText = self.message:match("(.+):(.+)")
		module.CurrentRenderEffects[self] = 700

		local formattedText = ""
		local totalSymbols = #prefix + #actualMessageText
		
		for _, v in getStringSplits(actualMessageText) do
			if table.find(module.PlayerMentions, string.lower(v)) then
				formattedText = formattedText.. "<mention>".. v.. "<mention/>"
			else
				formattedText = formattedText.. v
			end
		end

		local completeLengthMessage = formattedText
		completeLengthMessage:gsub("<mention>", "", 999)
		completeLengthMessage:gsub("<mention>/", "", 999)

		local currentText = ""

		local brokenThrough;

		local label = self.labelInstance
		if label.Message.Text ~= "" then
			currentText = " ".. label.Message.Text:match(":(.+)"):match("^%s*(.*)")
			totalSymbols += #currentText

			completeLengthMessage = " ".. label.Message.ContentText:match(":(.+)"):match("^%s*(.*)").. completeLengthMessage
		end

		local timePerChar = self.totalTime / #self.message
		for i = 1, #formattedText do
			local symbol = formattedText:sub(i, i)
			currentText = currentText.. symbol

			local size = tes:GetTextSize(label.Message.ContentText, label.Message.TextSize, label.Message.Font, label.Message.AbsoluteSize)
			if size.X > label.Message.AbsoluteSize.X - 15 then
				label.Message.TextWrapped = true
				ts:Create(label, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.9, 0.2) }):Play()
				ts:Create(label.SignalIcon, TweenInfo.new(timePerChar * 2), { Size = UDim2.fromScale(0.07, 0.6) }):Play()
				if not brokenThrough then
					actualMessageText = actualMessageText.. "-  "
					brokenThrough = true
				end 
			end

			if i < #actualMessageText and not table.find(module.Symbols, symbol)
			and not table.find(module.Symbols, actualMessageText:sub(i + 1, i + 1)) then
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. "-"
			else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText end

			if math.random() > 0.75 then
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) / 2.5)
				label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText:sub(1, #currentText - 1)
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.4)

				if i < #formattedText and not table.find(module.Symbols, symbol)
				and not table.find(module.Symbols, formattedText:sub(i + 1, i + 1)) then
					label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. symbol.. "--"
				else label.Message.Text = string.gsub(module.PrefixNearestWrapper, "x", prefix).. ": ".. currentText.. symbol end
				
				task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) / 2)	

			else
				if table.find(module.Symbols, symbol) then
					task.wait((timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2)) * 1.2)
				else
					task.wait(timePerChar + math.random(-timePerChar * 0.2, timePerChar * 0.2))
				end
			end

			if i == #actualMessageText then
				module.CurrentRenderEffects[self] = 1700
				self.finishedCallback()
			end
		end
	end,
	["Thoughts"] = function(self)
		
	end,
}

module.CurrentRenderEffects = {}
rns.PreRender:Connect(function(deltaTimeRender)
	for i, v in pairs(module.CurrentRenderEffects) do
		i.labelInstance.Message.Position = i.basePosition + UDim2.fromScale(math.random(-10, 10) / v, math.random(-10, 10) / v)
	end
end)

function module.new(message: string, totalt: number): ChatMessage
	local self = setmetatable({
		message = message,
		totalTime = totalt,
	}, module)

	return self
end

function module:newText(message: string, totalT: number): ()
	if self.labelInstance then
		self.labelInstance.Message.Text = string.gsub(self.labelInstance.Message.Text, "%s+$", "") .. "- "

		if self.stretchy then
			local textSize = tes:GetTextSize(self.labelInstance.Message.ContentText.. message, self.labelInstance.Message.TextSize, 
			self.labelInstance.Message.Font, self.labelInstance.Message.AbsoluteSize)

			if textSize.X < self.labelInstance.Message.AbsoluteSize.X 
			and textSize.Y < self.labelInstance.Message.AbsoluteSize.Y then module.AdditionalSlots -= 1 end
		end
	end

	self.message = message
	self.totalTime = totalT
end

function module:play(style: string, callback, disposeCallback, disposeAfter: number): ()
	if not disposeAfter then disposeAfter = 120 end

	if self.disposeConnect then task.cancel(self.disposeConnect) end
	self.disposeConnect = task.spawn(function()
		task.wait(disposeAfter)
		self:dispose()

		if self.disposedCallback then self.disposedCallback() end
	end)

	if not self.labelInstance then
		local label;
		if string.sub(style, 1, 5) == "Radio" then
			label = chatGui.ChatFrame.MessageExampleRadio:Clone()
		else label = chatGui.ChatFrame.MessageExample:Clone() end

		label.Parent = chatGui.ChatFrame
		label.Name = style
		label.Message.Text = ""
		label.Visible = true

		self.labelInstance = label
		self.basePosition = self.labelInstance.Message.Position
	end

	local textSize = tes:GetTextSize(self.message, self.labelInstance.Message.TextSize, 
	self.labelInstance.Message.Font, self.labelInstance.Message.AbsoluteSize)

	if textSize.X > self.labelInstance.Message.AbsoluteSize.X 
	or textSize.Y > self.labelInstance.Message.AbsoluteSize.Y then
		module.AdditionalSlots += 1
		self.stretchy = true
	end

	self.disposedCallback = disposeCallback
	self.finishedCallback = callback
	self.currentAnimation = task.spawn(function() styles[style](self) end)
end

function module:stop(): ()
	if self.currentAnimation then task.cancel(self.currentAnimation) end
end

function module:dispose(): ()
	self:stop()
	module.CurrentRenderEffects[self] = nil

	if self.stretchy then module.AdditionalSlots -= 1 end

	self.labelInstance:Destroy()
end

return module