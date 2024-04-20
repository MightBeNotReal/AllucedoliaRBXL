local module = {}

module.DeathCauses = {
	"FriendlyFireRanged",
	"FriendlyFireRogue",
	"Unknown"
}

module.FriendlyFireRanged = {
	[1] = "DEATH BY BULLETS OF A FELLOW CREWMATE?..",
	[2] = "SUCH AN UNFORTUNATE FATE.",
	[3] = "AT LEAST YOU WASN'T THE ONE OF THEM.",
	[4] = "WAKE UP."
}

module.FriendlyFireRogue = {
	[1] = "YOUR DEATH WAS PREDICTED.",
	[2] = "YOU DIDN'T SERVE THE EMPIRE WELL..",
	[3] = "AND IT IS PUNISHABLE BY HER.",
	[4] = "WAKE UP."
}

module.Bleeding = {
	[1] = "YOU DIED DUE TO BLEEDING.",
	[2] = "REALLY GRUESOME DEATH.",
	[3] = "SLOWLY YOUR ESSENCE LEAVES..",
	[4] = "...",
	[5] = "WAKE UP."
}

module.Wretched = {
	[1] = "DEATH CREATES LIFE.",
	[2] = "AND YOU JUST GAVE YOUR LIFE TO A PARASITE.",
	[3] = "NOW YOUR CORPSE WILL STRAY ON THIS EARTH.",
	[4] = "WAKE UP."
}

module.Unknown = {
	[1] = '"..."',
	[2] = '"I am proud."',
	[3] = '"Wake up, my child."'
}

return module