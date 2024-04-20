local Helpers = {}

function Helpers.GetClosestThreshold(Table, Value)
	for TableThreshold, TableIndex in pairs(Table) do
		if TableThreshold >= Value then
			return TableIndex
		end
	end
end

function Helpers.GetRandomValue(Table)
	local Sum = 0

	for EventName, Chance in pairs(Table) do
		Sum += Chance
	end

	local rnd = math.random(Sum)
	for EventName, Chance in pairs(Table) do
		if rnd <= Chance then
			return EventName
		else
			rnd -= Chance
		end
	end
end

return Helpers