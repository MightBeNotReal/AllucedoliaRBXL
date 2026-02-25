local Players = game:GetService("Players")
local thoughts = {}

thoughts.NoThoughts = {
    Bloodhound = {
        "No point..",
        "Why even..",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Emissary = {
        "These thoughts are subordinate-like! I have to cease this.",
        "I should stop paying attention to so much little things.",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Believer = {
        "I wish we would share thoughts.",
        "No idea what to even say.",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Censor = {
        "It is what it is.",
        "Nothing here.",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Stormfront = {
        "I need to be more intuitive.",
        "Why do I pay so much attention..",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Condemned = {
        "I thought of this already.",
        "They do not like me thinking a lot.",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    },
    Liability = {
        "Why..",
        "Mmm..",
        "Pointless..",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "...",
        "..?",
        "..?",
        "..?",
        "..?",
    }
}

thoughts.TheseThoughtsAreNotMine = {
    Bloodhound = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Emissary = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Believer = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Censor = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Stormfront = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Condemned = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    },
    Liability = {
        "These thoughts are not mine.",
        "These thoughts do not belong to me."
    }
}

thoughts.WalkieTalkieInventoryTip = {
    Bloodhound = {
        "The high hats told me it was 120 kHz by default..",
        "If I remember right from briefing.. It's 120 kHz."
    },
    Emissary = {
        "They informed me it's set to 120.",
        "120.000 is the wavelength. Worth remembering."
    },
    Believer = {
        "Why would they change it to 120?",
        "Last time it was 70 kHz.. not 120."
    },
    Censor = {
        "The factory default is 70 kHz. Why 120?",
        "They changed it to 120 for this mission.."
    },
    Stormfront = {
        "We used 120.000 on Nova Zeta too.",
        "Orders said we use 120 kHz for this mission."
    },
    Condemned = {
        "I already know it's 120 kHz."
    },
    Liability = {
        "It must be 120 kHz.",
        "It's set to 120.",
        "I think.. It is 120."
    }
}

thoughts.FlashlightInventoryTip = {
    Bloodhound = {
        "The grip is very comfortable.. How far can I throw it?",
        "I heard those are very easy to break.",
        "I like the form of this flashlight."
    },
    Emissary = {
        "All that, and they said nothing about flashlights."
    },
    Believer = {
        "The flashlight is still same as the last mission."
    },
    Censor = {
        "Why are they giving us these? Civilian production.",
        "This flashlight will not even last ten minutes."
    },
    Stormfront = {
        "Why not give us military grade flashlights?",
        "Some in my squad used to bring these as a souvenir."
    },
    Condemned = {
        "..."
    },
    Liability = {
        "This reminds me of Gork.",
        "WHY THESE OUT OF ALL?!",
        "They must be kidding me."
    }
}

thoughts.IHaveOneAlready = {
    Bloodhound = {
        "I have one of these already.",
        "No need for anotehr one."
    },
    Emissary = {
        "I already have one issued to me.",
        "I should not waste equipment."
    },
    Believer = {
        "Having more than needed will get me dead.",
        "I will spare this one for the dark."
    },
    Censor = {
        "It's not mine, nor do I need it.."
    },
    Stormfront = {
        "Not apart of my loadout.",
        "This is not what I need."
    },
    Condemned = {
        "I do not require this."
    },
    Liability = {
        "It would be mean to my crew, if I take this.",
        "Do I really need it right now?"
    }
}

thoughts.DroppedWalkieTalkieSelf = {
    Bloodhound = {
        "It did not break? I am surprised.",
        "Still works."
    },
    Emissary = {
        "I should not be dropping equipment.",
    },
    Believer = {
        "They do not like it when I have this.",
        "He does not like it when I have this.",
        "The voices do not want me to have this."
    },
    Censor = {
        "Thank Empress, it is still intact.",
        "If I lose this I will die alone."
    },
    Stormfront = {
        "At last..",
        "If I lost it in combat, I'd be dead.."
    },
    Condemned = {
        "I need to hear everything."
    },
    Liability = {
        "I should not lose it.. They need me..",
        "I cannot trust it.. but.. I need it.."
    }
}

thoughts.DroppedWalkieTalkieSelfBroken = {
    Bloodhound = {
        "Screw this! It's broken!",
        "It's broken!.."
    },
    Emissary = {
        "I should NOT waste my equipment like this!"
    },
    Believer = {
        "Silence. For now..",
        "I am not safe."
    },
    Censor = {
        "I am an idiot!",
        "No.. No, No! This can't be!"
    },
    Stormfront = {
        "Losing equipment is a war imperative.",
        "There is nothing to do about this now."
    },
    Condemned = {
        "I lose yet another part of me.."
    },
    Liability = {
        "Why did I even do this?",
        "This is bad. Very bad."
    }
}

function thoughts.getThought(id: string)
    local sight = require(Players.LocalPlayer.PlayerData).Sighting
    local thought = thoughts[id][sight]

    local thoughtOf = type(thought[#thought]) == "table" and thought[#thought] or {}

    local viableThoughts = {}
    if #thoughtOf ~= #thought then
        for i, v in ipairs(thought) do
            if table.find(thoughtOf, i) then continue end
            viableThoughts[#viableThoughts+1] = v
        end
    end

    if #viableThoughts == 0 then
        return thoughts.NoThoughts[sight][math.random(1, #thoughts.NoThoughts[sight])]
    else
        local willThinkOf = viableThoughts[math.random(1, #viableThoughts)]

        thoughtOf[#thoughtOf+1] = table.find(thoughtOf, willThinkOf)
        return willThinkOf
    end
end

return thoughts