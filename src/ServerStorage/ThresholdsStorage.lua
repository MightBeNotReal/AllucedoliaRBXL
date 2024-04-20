local Thresholds = {}

Thresholds.HungerThresholds = {
	[100] = 0, -- 100, 0
	[65] = 0.6, -- 65, 0.6
	[30] = 1, -- 30, 1
	[0] = 1.65 -- 0, 1.65
}

Thresholds.ThirstThresholds = {
	[100] = 0, -- 100, 0
	[65] = 0.7, -- 65, 0.7
	[30] = 1.2, -- 30, 1.2
	[0] = 1.9 -- 0, 1.9
}

Thresholds.WeightThresholds = {
	[0] = 0, -- 0, 0
	[2] = 0.65, -- 2, 0.65
	[4.5] = 1.7, -- 4.5, 1.7
	[7] = 2.5 -- 7, 2.5
}

return Thresholds