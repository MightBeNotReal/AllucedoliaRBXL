local pls = game:GetService("Players")
local rns = game:GetService("RunService")
local ts = game:GetService("TweenService")
local rs = game:GetService("ReplicatedStorage")

local _binder = require(rs.ValueBinder)
local thoughtsTable = require(script.Parent.Thoughts)

local player = pls.LocalPlayer

local thoughtsUi = player.PlayerGui.ChatGUI.Thoughts

local module = {}
module.__index = module

export type Thought = {
	message: string,
	totalTime: number,
	disposeTime: number,

	disposing: boolean,
	disposeConnect: RBXScriptConnection,

	labelInstance: GuiLabel,
}

module.Thoughts = {}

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

local function getSentenceSplits(input)
	local result = {}
	for non_sentence, sentence, final_non_sentence in input:gmatch("([^%.%!%?]*)([^%.%!%?]+)([%.%!%?%s]*)") do
		if non_sentence ~= "" then
			table.insert(result, non_sentence)
		end

		table.insert(result, sentence)

		if final_non_sentence ~= "" then
			table.insert(result, final_non_sentence)
		end
	end

	return result
end

_binder.Subscribe("ThinkCustom", function(message, time, disposeTime, style, playOn, disposeAfter, disposeStyle)
	module.new(message, time, disposeTime):play(style, playOn, disposeAfter, disposeStyle)
end)

_binder.Subscribe("ThinkPreset", function(message, time, disposeTime, style, playOn, disposeAfter, disposeStyle)
	module.new(thoughtsTable.getThought(message), time, disposeTime):play(style, playOn, disposeAfter, disposeStyle)
end)

local lastIndex = 0
local lastTime = os.clock()
local countUpdateTweenTime = 1

rns.PreRender:Connect(function()
	if #module.Thoughts ~= lastIndex then
		lastIndex = #module.Thoughts
		lastTime = os.clock()
	end

	local yAdd = 0
	if lastTime + countUpdateTweenTime > os.clock() then
		yAdd = -0.2
	end

	for _, v in ipairs(module.Thoughts) do
		if v.disposing then continue end
		for _, letter: TextLabel in ipairs(v.labelInstance:GetChildren()) do
			if letter.Name == "" or letter.Name == "LetterLabel" then continue end
			ts:Create(letter, TweenInfo.new(v.currentStyle == "Alert" and 0.8 or 2), {
				Position = UDim2.fromScale(
					letter:GetAttribute("OgPosX") + math.random(-10, 10) / 1000,
					yAdd + math.random(-10, 10) / 1000),
				Rotation = math.random(-20, 20),
				TextTransparency = v.playOn ~= nil and math.random(0, 75) / 100 or math.random(0, 25) / 100,
				TextStrokeTransparency = v.playOn ~= nil and math.random(0, 75) / 100 or math.random(0, 25) / 100
			}):Play()
		end
	end
end)

local styles = {
    ["JustThoughts"] = function(self)
        local words = getStringSplits(self.message)
		if #words == 0 then words = {self.message} end

		local length = string.len(self.message)
		local initPos = (40 - length) / 2 * 0.025

		local position = UDim2.fromScale(initPos, 0)
        for _, v in ipairs(words) do
            for _, letter in ipairs(string.split(v, "")) do
				local letterLabel = self.labelInstance.LetterLabel:Clone()
				letterLabel.Name = letter
				letterLabel.Text = letter

				position = UDim2.fromScale(position.X.Scale + 0.025, 0.4)
				letterLabel.Position = position

				letterLabel:SetAttribute("OgPosX", position.X.Scale)

				letterLabel.Parent = self.labelInstance
				letterLabel.Visible = true
			end
			task.wait(self.totalTime / #words)
        end
    end,
	["Alert"] = function(self)
        local sentences = getSentenceSplits(self.message)
		if #sentences == 0 then sentences = {self.message} end

		local length = string.len(self.message)
		local initPos = (40 - length) / 2 * 0.025

		local position = UDim2.fromScale(initPos, 0)
        for _, v in ipairs(sentences) do
            for _, letter in ipairs(string.split(v, "")) do
				local letterLabel = self.labelInstance.LetterLabel:Clone()
				letterLabel.Name = letter
				letterLabel.Text = letter

				position = UDim2.fromScale(position.X.Scale + 0.025, 0.4)
				letterLabel.Position = position

				letterLabel:SetAttribute("OgPosX", position.X.Scale)

				letterLabel.Parent = self.labelInstance
				letterLabel.Visible = true
			end
			task.wait(self.totalTime / #sentences)
        end
	end
}

local disposeStyles = {
	["Vanish"] = function(self)
		local letters = self.labelInstance:GetChildren()
		for i = #letters, 1, -1 do
			local letter = letters[i]
			if letter.Name == "LetterLabel" then continue end

			local posX = letter:GetAttribute("OgPosX")
			ts:Create(letter, TweenInfo.new(self.disposeTime + math.random(-50, 0) / 100),
			{
				Position = UDim2.fromScale(posX + math.random(-15, 15) / 1000, -1.6 + math.random(-70, 70) / 1000),
				Rotation = math.random(-180, 180),
				TextTransparency = 1,
				TextStrokeTransparency = 1
			}):Play()

			task.wait(self.disposeTime / #letters)
		end

		task.delay(self.disposeTime, function()
			for i = #letters, 1, -1 do
				local letter = letters[i]
				letter:Destroy()
			end

			self.labelInstance:Destroy()
			if self.playOn then self.playOn.ThoughtBillboard:Destroy() end
		end)
	end,
	["EXPLODE"] = function(self)
		local letters = self.labelInstance:GetChildren()
		for i = #letters, 1, -1 do
			local letter = letters[i]
			if letter.Name == "LetterLabel" then continue end

			local posX = letter:GetAttribute("OgPosX")
			ts:Create(letter, TweenInfo.new(self.disposeTime + math.random(-100, 0) / 100),
			{
				Position = UDim2.fromScale(posX + math.random(-5000, 5000) / 1000, math.random(-20000, 20000) / 1000),
				Rotation = math.random(-180, 180),
				TextTransparency = 1,
				TextStrokeTransparency = 1
			}):Play()
		end

		task.delay(self.disposeTime, function()
			for i = #letters, 1, -1 do
				local letter = letters[i]
				letter:Destroy()
			end

			self.labelInstance:Destroy()
			if self.playOn then self.playOn.ThoughtBillboard:Destroy() end
		end)
	end,
	["LetMeForget"] = function(self)
		local letters = self.labelInstance:GetChildren()
		for i = #letters, 1, -1 do
			local letter = letters[i]
			if letter.Name == "LetterLabel" or letter.name == "" then continue end

			local posX = letter:GetAttribute("OgPosX")
			ts:Create(letter, TweenInfo.new(self.disposeTime + 0.4 + math.random(-50, 0) / 100),
			{
				Position = UDim2.fromScale(posX + math.random(-5, 5) / 1000, -1.4),
				Rotation = math.random(-15, 15),
			}):Play()

			task.spawn(function()
				while letter.TextTransparency ~= 1 do
					if math.random() >= 0.5 then letter.Text = "?" else letter.Text = "!" end
					task.wait(math.random(100, 400) / 1000)
				end
			end)

			task.wait(self.disposeTime / #letters)
		end
		task.wait(self.disposeTime / 15)

		for i = #letters, 1, -1 do
			local letter = letters[i]
			if letter.Name == "LetterLabel" then continue end

			ts:Create(letter, TweenInfo.new(self.disposeTime), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end

		task.delay(self.disposeTime, function()
			for i = #letters, 1, -1 do
				local letter = letters[i]
				letter:Destroy()
			end

			self.labelInstance:Destroy()
			if self.playOn then self.playOn.ThoughtBillboard:Destroy() end
		end)
	end
}

function module.new(message: string, totalt: number, disposet): Thought
	local self = setmetatable({
		message = message,
		totalTime = totalt,
		disposeTime = disposet or totalt,

		disposing = false
	}, module)

	return self
end

function module:play(style: string, playOn: BasePart, disposeAfter: number, disposeStyle: string)
	self.currentStyle = style
    if not self.labelInstance or playOn then
		self.playOn = playOn
		if playOn then
			local playOnBillboard = Instance.new("BillboardGui", playOn)
			playOnBillboard.Size = UDim2.fromScale(15, 5)
			playOnBillboard.AlwaysOnTop = false
			playOnBillboard.LightInfluence = 0.7
			playOnBillboard.Name = "ThoughtBillboard"

			local label = thoughtsUi.ThoughtExample:Clone()
			label.Name = self.message
			label.Parent = playOnBillboard
			label.Visible = true
			label.Position = UDim2.fromScale(0, 0.1)

			task.spawn(function()
				while not self.disposing do
					local position = UDim2.fromScale(math.random(-3, 3) / 100, math.random(2, 8) / 100)
					local t = (math.abs(label.Position.X.Scale - position.X.Scale) + math.abs(label.Position.Y.Scale - position.Y.Scale)) * 78

					ts:Create(label, TweenInfo.new(t, Enum.EasingStyle.Linear), { Position = position }):Play()
					task.wait(t)
				end
			end)

			self.labelInstance = label
		else
			local label = thoughtsUi.ThoughtExample:Clone()
			label.Name = self.message
			label.Parent = thoughtsUi
			label.Visible = true

			self.labelInstance = label
		end
    end

	self.disposeConnect = task.delay(disposeAfter or 20, function()
		self:dispose(disposeStyle or "Vanish")
	end)

	task.spawn(styles[style], self)
	table.insert(module.Thoughts, self)
end

function module:dispose(style: string)
	self.disposing = true
	table.remove(module.Thoughts, table.find(module.Thoughts, self))
	task.spawn(disposeStyles[style], self)
end

return module