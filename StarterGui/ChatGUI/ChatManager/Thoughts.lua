local Players = game:GetService("Players")
local thoughts = {}

thoughts.Hello_Fellow_Dataminer_I_Left_All_Of_This_On_The_Client_So_That_You_Could_Have_Fun_With_This_Without_Wasting_Much_Time_exclamation_mark = true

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

thoughts.Concussed = {
    Bloodhound = {
        "Argh!",
        "BASTARD!..",
        "God DAMN it!..",
        "GET UP!..",
        "STOP me?!.."
    },
    Emissary = {
        "What is this feeling?..",
        "I can not hear anything!..",
        "This feels familiar.."
    },
    Believer = {
        "My goddamn ears!..",
        "My fucking ears hurt!..",
        "At least I can still hear him.."
    },
    Censor = {
        "What in hell even went off?!",
        "That was too goddamn loud!",
        "My fucking ears hurt! God dangit!",
        "My ears! Why did they not give us hearing protection?!"
    },
    Stormfront = {
        "My fucking ears!.. My ears..",
        "My goddamn ears!..",
        "The ringing.. I can hear it again..",
        "Not again.. Please..."
    },
    Condemned = {
        "My hearing is impaired.",
        "My ears refuse to listen."
    },
    Liability = {
        "Just a concussion.. Stand up..",
        "I still can help them.. Stand up..",
        "No time to give up.. Stand up..",
        "I need to.. Stand up.."
    },
    doNotIgnore = true,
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
        "Why are they giving us these? And no hearing protection?..",
        "This flashlight is far too dangerous without protection. Why?"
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

thoughts.IHaveOneWalkieTalkieAlready = {
    Bloodhound = {
        "I have one of these radios already.",
        "No need for another talkie."
    },
    Emissary = {
        "I already have one issued for communication.",
        "This is not mine and therefore does not belong to me."
    },
    Believer = {
        "I already can talk with others.. And he is here, too!",
        "I will spare this one for whatever is in the dark.",
        "I already can talk with others."
    },
    Censor = {
        "It's not mine, nor do I need it..",
        "Everyone has their talkies, and this isn't mine."
    },
    Stormfront = {
        "Not apart of my initial loadout.",
        "This is not what I need right now."
    },
    Condemned = {
        "I do not require another way to hear."
    },
    Liability = {
        "It would be mean to my crew, if I take this.",
        "Do I really need just another talkie right now?"
    }
}

thoughts.IHaveOneFlashlightAlready = {
    Bloodhound = {
        "Would be nice to have another one to throw..",
        "I just can't carry more than one.."
    },
    Emissary = {
        "I already have a flashlight!",
        "I should not waste trivial survival equipment."
    },
    Believer = {
        "But I will scare him with this!",
        "He does not like flashlights. Neither do I need another."
    },
    Censor = {
        "I have one flashlight already.",
        "I hope it's doing fine, but I do not need another one."
    },
    Stormfront = {
        "I do not need one more flashlight.",
        "My combat effectiveness won't be impacted by this flashlight."
    },
    Condemned = {
        "I do not require another light source."
    },
    Liability = {
        "It would be mean. What if someone is stranded in the dark?",
        "Do I really need another flashlight?.."
    }
}

thoughts.IHaveOneWalkieTalkieSelfAlready = {
    Bloodhound = {
        "This one is mine!.. I can't carry it though..",
        "I am surprised I even found it again."
    },
    Emissary = {
        "... I should not be wasting equipment like this.",
        "... I am not going to bother. It's not mine anymore."
    },
    Believer = {
        "Guess this was mine before. Does not matter, though.",
        "I do not need it anymore, I have a new one now."
    },
    Censor = {
        "What is it doing here? Oh.. Right. Almost forgot.",
        "Everyone has their talkies, and this is mine."
    },
    Stormfront = {
        "I already have a substitute for my old one..",
        "I do not need another talkie anymore.."
    },
    Condemned = {
        "I have already used this one enough."
    },
    Liability = {
        "I mean.. It's mine, but I already have another one.",
        "Do I really need just another talkie right now?"
    }
}

thoughts.IHaveOneFlashlightSelfAlready = {
    Bloodhound = {
        "Guess I found it again. No need.",
        "I already got another flashlight."
    },
    Emissary = {
        "It's not my problem anymore.",
        "Not my concern at all."
    },
    Believer = {
        "This one belonged to me, I think..",
        "This flashlight is mine?.. I do not need another.."
    },
    Censor = {
        "I found a replacement for this one now.",
        "It is against the rules.. I am not allowed to have another."
    },
    Stormfront = {
        "... I should not waste my equipment like that.",
        "... I mean, It is not as critical.."
    },
    Condemned = {
        "I used this light source sufficiently by now."
    },
    Liability = {
        "It's mine.. But I have a substitution already.",
        "I do not need another flashlight anymore."
    }
}

thoughts.DroppedFlashlightSelf = {
    Bloodhound = {
        "It did not go off in fire? I am surprised.",
        "Still works.",
        "Guess the rumors were wrong."
    },
    Emissary = {
        "I should not be throwing equipment around!..",
    },
    Believer = {
        "They do not like it when I have this.",
        "He does not like it when I have this.",
        "The faces do not want me to have this."
    },
    Censor = {
        "Empress do not let me lose it.",
        "It still works, thankfully."
    },
    Stormfront = {
        "At last.. I have it again.",
        "I should not lose it. That'd be bad."
    },
    Condemned = {
        "I need to see everything."
    },
    Liability = {
        "I should not lose it.. They need me..",
        "I cannot lose this at any time."
    }
}

thoughts.DroppedWalkieTalkieSelf = {
    Bloodhound = {
        "It did not break? Guess it'll serve me for longer.",
        "Still works."
    },
    Emissary = {
        "I should not be throwing equipment around!..",
    },
    Believer = {
        "They do not like it when I have this.",
        "He does not like it when I have this.",
        "The voices do not want me to have this."
    },
    Censor = {
        "Thank Empress, it is working properly.",
        "If I lose this.. Oh Empress, if I lose this.."
    },
    Stormfront = {
        "Hopefully, it's all fine for now.",
        "If I lost it in combat, I'd be dead.."
    },
    Condemned = {
        "I need to hear everything."
    },
    Liability = {
        "I should not lose it.. They need me..",
        "I cannot trust it.. But I need it.."
    }
}

thoughts.DroppedFlashlight = {
    Bloodhound = {
        "I need it more than anyone else right now.",
        "It will be okay if I have it for now."
    },
    Emissary = {
        "Whoever lost it is a damn fool.",
    },
    Believer = {
        "They do not like it when I have this.",
        "He does not like it when I have this.",
        "The faces do not want me to have this."
    },
    Censor = {
        "This isn't mine and me stealing it goes against the rules..",
        "I guess an exception can be made for me, just incase?"
    },
    Stormfront = {
        "I need it desperately.. Sorry.",
        "Whoever lost it, I am sorry."
    },
    Condemned = {
        "This will suffice.",
        "This will suffice for now."
    },
    Liability = {
        "I hope they forgive me... I need it.",
        "Forgive me, whoever this flashlight belongs to.."
    }
}

thoughts.DroppedWalkieTalkie = {
    Bloodhound = {
        "I need to make some calls, right now!",
        "This belongs to me for the time being."
    },
    Emissary = {
        "Lack of communication is not what an officer's quality is.",
        "Whoever lost it is a damn fool."
    },
    Believer = {
        "They do not like it when I have this.",
        "He does not like it when I have this.",
        "The voices do not want me to have this."
    },
    Censor = {
        "It has to be a criminal felony losing this!",
        "Losing talkies is the worst thing I know of."
    },
    Stormfront = {
        "I hope whoever lost it is doing okay.",
        "My squadmates do not treat equipment accordingly.."
    },
    Condemned = {
        "This will suffice.",
        "This will suffice for now."
    },
    Liability = {
        "I hope whoever lost this talkie forgives me..",
        "I am in need of a talkie right now.. Sorry."
    }
}

thoughts.DroppedFlashlightBroken = {
    Bloodhound = {
        "It literally set itself on fire.",
        "Who would have thought!.."
    },
    Emissary = {
        "What a thrill. A burned down flashlight.",
    },
    Believer = {
        "They must be angry.",
        "I hope he isn't too angry.."
    },
    Censor = {
        "A fission-powered flashlight certainly has a downside.",
        "No hearing protection, even though we operate these.."
    },
    Stormfront = {
        "It's a casualty now.",
        "Just a piece of lost equipment."
    },
    Condemned = {
        "This can't help me right now."
    },
    Liability = {
        "I should not concentrate so hard on this."
    }
}

thoughts.DroppedWalkieTalkieBroken = {
    Bloodhound = {
        "Surely this can't be that bad.. Right?..",
        "There is nothing I can do about this."
    },
    Emissary = {
        "This cannot be used efficiently anymore.",
    },
    Believer = {
        "Whatever poor soul that lost this, is probably terrified.",
        "I hope whoever this belongs to is doing okay.."
    },
    Censor = {
        "This can't be used for communication.. Logically.",
        "No point in paying attention to this scrap."
    },
    Stormfront = {
        "This isn't usable.",
        "I cannot use this for myself."
    },
    Condemned = {
        "This can't help me right now."
    },
    Liability = {
        "There is no point in this talkie anymore."
    }
}

thoughts.DroppedFlashlightSelfBroken = {
    Bloodhound = {
        "Maybe the rumors were actually true..",
        "No point in this one anymore.."
    },
    Emissary = {
        "... I will know better next time.",
    },
    Believer = {
        "I hope it didn't scare him away..",
        "It was pretty bad.. Hope it didn't scare him.."
    },
    Censor = {
        "At least I made sure to not kill myself with it.",
        "No need in paying attention now."
    },
    Stormfront = {
        "This oddly much reminds me of grenade handles."
    },
    Condemned = {
        "I cannot use it for myself anymore."
    },
    Liability = {
        "Why do they even DO that?!",
        "Who thought making this flashlight a standard?"
    }
}

thoughts.DroppedWalkieTalkieSelfBroken = {
    Bloodhound = {
        "Screw this! It's broken!",
        "It's broken!.. God damn it.."
    },
    Emissary = {
        "I should NOT waste my equipment like this!",
    },
    Believer = {
        "Silence. For now..",
        "I am safe with him. For now, at least.."
    },
    Censor = {
        "I am an idiot! Should have not done that..",
        "Maybe I will find a substitution soon."
    },
    Stormfront = {
        "Losing equipment is a war imperative.",
        "There is nothing to do about this now."
    },
    Condemned = {
        "I lose yet another part of me.."
    },
    Liability = {
        "Why did I even do this?!",
        "This is bad. Very bad.."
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

    if #viableThoughts == 0 and thoughts[id].doNotIgnore then
        thought[#thought] = {}
        viableThoughts = thought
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