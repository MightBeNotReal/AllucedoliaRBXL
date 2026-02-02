local pls = game:GetService("Players")

local module = {}
module.__index = module

export type Thought = {
	message: string,
	totalTime: number,

	labelInstance: GuiLabel,
}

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
    ["JustThoughts"] = function(self)
        local words = getStringSplits(self.message)
        for _, v in ipairs(words) do
            
        end
    end
}

function module.new(message: string, totalt: number): Thought
	local self = setmetatable({
		message = message,
		totalTime = totalt,
	}, module)

	return self
end

function module:play(style: string)
    if not self.labelInstance then
        local label = meow
    end
end

return module