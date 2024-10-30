local module = {}

module.FriendlyFireRanged = {
	ValueModifications = {
		Goodness = 1,
		Tiredness = -1,
		Annoyance = -1,
		Evilness = -1
	},

	PossibleStartingMessages = {
		"Oh..",
		"Well..",
		"Ah..",
		"Unlucky.."
	},

	PossibleMoods = {
		"PossiblyWoolfie"
	},

	PossibleTips = {
		[1] = {
			[1] = "However, there is not a lot I can help with,",
			[2] = "I would recommend to not stick out your head out.",
		},
		[2] = {
			[1] = "I can't really tell anything about your death..",
			[2] = "All I can tell.. Do not surrender. Let Her guide you.",
		}
	},

	Texts = {
		[1] = "Death by bullets of a fellow friend of yours.",
		[2] = "Such an unfortunate fate for soul like you.",
		[3] = "You did not do anything, but yet, this world...",
		[4] = "[PAUSE]",
		[5] = "It is very cruel.",
		[6] = "Wake up."
	},

	Questioning = false
}

module.FriendlyFireRogue = {
	ValueModifications = {
		Goodness = -0.4,
		Tiredness = 0,
		Annoyance = 0,
		Evilness = 0.08
	},

	PossibleStartingMessages = {
		"Mhm.",
		"Yeah.",
		"Of course.",
		"I knew."
	},

	PossibleTips = {
		[1] = {
			[1] = "However, there is not a lot I can help with,",
			[2] = "I would recommend to not stick out your head out.",
		},
		[2] = {
			[1] = "I can't really tell anything about your death..",
			[2] = "All I can tell.. Do not surrender. Let Her guide you.",
		}
	},

	PossibleMoods = {
		"Normal",
		"Mad",
		"Tired",
		"Annoyed"
	},

	Texts = {
		[1] = "Your death was predicted. Absolutely.",
		[2] = "You did not serve the Empire of her soul well...",
		[3] = "[PAUSE]",
		[4] = "And it is punishable by her.",
		[5] = {
		InsultMinor = {
			"You had to think twice before killing NAME.", 
			"You weren't in mind while taking away life of NAME."
		}, 
	    InsultMajor = {
			"Are you stupid? How did you manage to fumble so hard?",
			"I can tell you have lesser thinking capabilities.",
			"Even though NAME died, PRONOUN did better.. Idiot."
		}},
		[6] = "Wake up."
	},

	Questioning = true
}

module.Bleeding = {
	ValueModifications = {
		Goodness = -0.2,
		Tiredness = 0,
		Annoyance = 0.4,
		Evilness = 0.04
	},

	PossibleStartingMessages = {
		"Sad.",
		"Boring...",
		"Death.",
		"Slow...",
		"So soon."
	},

	PossibleTips = {
		[1] = {
			[1] = "This is a rookie mistake by itself.. And it is very easy...",
			[2] = "I would recommend to keep bleeding treatment with yourself.",
		},
		[2] = {
			[1] = "You really bled out? How?.. I would recommend...",
			[2] = "I would recommend.. To bring more medicine with you.",
		}
	},

	PossibleMoods = {
		"PossiblyWoolfie",
		"Normal",
		"Mad",
		"Tired",
		"Annoyed"
	},

	Texts = {
		[1] = "You died due to bleeding, slow, huh?",
		[2] = "Really gruesome death, comparatively.",
		[3] = "Slowly your essence leaves you for eternity...",
		[4] = "[PAUSE]",
		[5] = {
			Mad = "CAN YOU PLEASE FOR HER LOVE DON'T DIE FOR ANOTHER 2 YEARS?! IDIOT.",
			Annoyed = "You really died from that? I.. Have no words...",
			Normal = "You will reach the final destination one time.",
			Tired = "You will reach the final destination one time. Maybe...",
			ProbablyWoolfie = "I believe you can get it! Try better!"
		},
		[6] = "Wake up."
	},

	Questioning = false
}

module.MashedToDeath = {
	ValueModifications = {
		Goodness = -0.2,
		Tiredness = 0,
		Annoyance = 0.4,
		Evilness = 0.04
	},

	PossibleStartingMessages = {
		"Wow.",
		"How?",
		"Sad.",
		"Slow...",
		"So soon."
	},

	PossibleTips = {
		[1] = {
			[1] = "This is a rookie mistake by itself.. And it is very easy...",
			[2] = "I would recommend to just keep your distance from gun mashes.",
		},
		[2] = {
			[1] = "You really got killed like that? I would recommend to..",
			[2] = "I would recommend.. To keep your distance from enemies.",
		}
	},

	PossibleMoods = {
		"PossiblyWoolfie",
		"Normal",
		"Mad",
		"Tired",
		"Annoyed"
	},

	Texts = {
		[1] = "You.. Literally, got mashed to death.",
		[2] = "Just beaten to death with a gun.",
		[3] = "Did it hurt? I think it did.",
		[4] = "[PAUSE]",
		[5] = {
			Mad = "I CAN'T DO ANYTHING BUT TELL YOU TO GET BETTER..",
			Annoyed = "You really died from that? I.. Have no words...",
			Normal = "Try to not get in melee range or just.. Shoot them.",
			Tired = "Just NOT get in melee range.",
			ProbablyWoolfie = "I believe you can do it next time! Don't give up!"
		},
		[6] = "Wake up."
	},

	Questioning = false
}

module.Wretched = {
	ValueModifications = {
		Goodness = -0.4,
		Tiredness = 0,
		Annoyance = 0.4,
		Evilness = 0.12
	},

	PossibleStartingMessages = {
		"Sad.",
		"Boring...",
		"Death.",
		"Slow...",
		"So soon..."
	},

	PossibleTips = {
		[1] = {
			[1] = "Pay more attention to CSNS, if you can.. Of course."
		},
		[2] = {
			[1] = 'If you are not blind and have those things called "eyes"...',
			[2] = "You probably can pay more attention to CSNS."
		}
	},

	PossibleMoods = {
		"Normal",
		"Mad",
		"Tired",
		"Annoyed"
	},

	Texts = {
		[1] = "The life and death cycle never breaks.",
		[2] = "You gave your life to a mind parasite...",
		[3] = {
			InsultMinor = {
				"Are you like-- Blind? The CSNS literally screamed at you.", 
				"You would like to pay more attention to CSNS."
			}, 
			InsultMajor = {
				"Are you illiterate? CSNS literally, LITERALLY told you about it...",
				"I can tell you have lesser thinking capabilities.",
				"You should consider being less clumsy, because you attract them."
			}},
		[4] = "I hope you REALLY reconsider your actions...",
		[5] = "Wake up."
	},

	Questioning = false
}

module.WretchedFalsely = {
	ValueModifications = {
		Goodness = 1,
		Tiredness = -1,
		Annoyance = -1,
		Evilness = -1
	},

	PossibleStartingMessages = {
		"Oh...",
		"Well...",
		"Ah...",
		"Unlucky..."
	},

	PossibleTips = {
		[1] = {
			[1] = "However, there is not a lot I can help with,",
			[2] = "I would recommend to keep yourself safe.",
		},
		[2] = {
			[1] = "I can't really tell anything about your death..",
			[2] = "All I can tell.. Do not surrender. Let Her guide you.",
		}
	},

	PossibleMoods = {
		"ProbablyWoolfie"
	},

	Texts = {
		[1] = "The life and death cycle never breaks.",
		[2] = "Your life got stolen by a mind parasite...",
		[3] = "So sad to hear about that early demise of yours...",
		[4] = "Wake up."
	},

	Questioning = false
}

module["Why?"] = {
	ValueModifications = {
		Goodness = 1,
		Tiredness = -1,
		Annoyance = -1,
		Evilness = -1
	},

	PossibleStartingMessages = {
		"Unexpected.",
		"Wow.",
		"Wowie.",
		"Right through.",
		"Why?"
	},

	PossibleTips = { "NONE" },

	PossibleMoods = {
		"ProbablyWoolfie"
	},

	Texts = {
		[1] = "Why you did this?",
		[2] = "You.. You know what you did?",
		[3] = "Please stop being annoying.",
		[4] = "Never do that again. Please.",
		[5] = "Wake up."
	},

	Questioning = true
}

return module