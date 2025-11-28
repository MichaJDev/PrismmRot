-- PrismmRot/Core/Database/ProcJson/ProcDB.lua
-- Converted from ProcsPerClassAndSpec.json to a Lua table so the addon can consult proc data at runtime.
-- This file is safe to include in the addon's .toc and exposes PrismmRot.ProcDB.

local PrismmRot = _G.PrismmRot or {}
PrismmRot.ProcDB = {
  version = "5.5.0",
  expansion = "Mists of Pandaria Classic",
  description = "World of Warcraft MoP Classic proc abilities by class and specialization",
  last_updated = "2025-09-16",
  classes = {
    ["Death Knight"] = {
      Blood = {
        procs = {
          {
            name = "Scent of Blood",
            spell_id = "50421",
            trigger_condition = "Taking damage while in combat",
            effect = "Next Death Strike restores 20% more health",
            proc_chance = "Variable based on damage taken",
            use_spell = { "Death Strike" },
            use_spellid = "50421",
          },
          {
            name = "Crimson Scourge",
            spell_id = "81136",
            trigger_condition = "Auto-attacks in Blood Presence",
            effect = "Next Death and Decay costs no runes",
            proc_chance = "10% on auto-attack",
            use_spell = { "Death and Decay" },
            use_spellid = "81136",
          },
        },
      },
      Frost = {
        procs = {
          {
            name = "Killing Machine",
            spell_id = "51124",
            trigger_condition = "Auto-attack critical strikes",
            effect = "Next Obliterate or Frost Strike is a guaranteed critical strike",
            proc_chance = "Progressive: 30%/60%/90%/100% based on consecutive crits",
            use_spell = { "Obliterate", "Frost Strike" },
            use_spellid = { "51124", "51124" },
          },
          {
            name = "Rime",
            spell_id = "59057",
            trigger_condition = "Obliterate casts",
            effect = "Next Howling Blast costs no runes and deals additional damage",
            proc_chance = "45% on Obliterate cast",
            use_spell = { "Howling Blast" },
            use_spellid = "59057",
          },
          {
            name = "Runic Empowerment",
            spell_id = "81229",
            trigger_condition = "Spending Runic Power",
            effect = "45% chance to restore a spent rune",
            proc_chance = "45% when spending 20+ Runic Power",
          },
        },
      },
      Unholy = {
        procs = {
          {
            name = "Sudden Doom",
            spell_id = "49530",
            trigger_condition = "Auto-attacks while diseases are present",
            effect = "Next Death Coil costs no Runic Power and deals double damage",
            proc_chance = "25% per disease on target",
            use_spell = { "Howling Blast" },
            use_spellid = "49530",
          },
          {
            name = "Shadow Infusion",
            spell_id = "91342",
            trigger_condition = "Death Coil casts on enemies",
            effect = "Grants stacking buff to ghoul, consumed for Dark Transformation",
            proc_chance = "100% on Death Coil cast",
          },
        },
      },
    },
    ["Druid"] = {
      Balance = {
        procs = {
          {
            name = "Eclipse",
            spell_id = "48517",
            trigger_condition = "Casting Wrath (toward Solar) or Starfire (toward Lunar)",
            effect = "Solar Eclipse: 25% spell haste. Lunar Eclipse: 25% spell crit chance",
            proc_chance = "Energy bar system - predictable timing",
          },
          {
            name = "Shooting Stars",
            spell_id = "93400",
            trigger_condition = "Moonfire, Sunfire, and Insect Swarm periodic damage",
            effect = "Chance to gain Lunar/Solar energy and reset Starsurge cooldown",
            proc_chance = "Variable based on number of DoTs active",
          },
        },
      },
      Feral = {
        procs = {
          {
            name = "Omen of Clarity",
            spell_id = "16864",
            trigger_condition = "Auto-attacks and certain abilities",
            effect = "Next ability costs no Energy/Rage/Mana",
            proc_chance = "6% on melee hit",
          },
          {
            name = "Predatory Swiftness",
            spell_id = "16974",
            trigger_condition = "Finishing moves (20% chance per combo point used)",
            effect = "Next healing spell or Cyclone is instant cast",
            proc_chance = "20% per combo point spent",
          },
          {
            name = "Fury Swipes",
            spell_id = "80861",
            trigger_condition = "Melee critical strikes",
            effect = "Extra weapon attack",
            proc_chance = "100% on melee crit (with talent)",
          },
        },
      },
      Guardian = {
        procs = {
          {
            name = "Savage Defense",
            spell_id = "62606",
            trigger_condition = "Critical strikes with Mangle, Lacerate, Swipe, and Thrash",
            effect = "Next attack is absorbed",
            proc_chance = "50% on crit with qualifying abilities",
          },
        },
      },
      Restoration = {
        procs = {
          {
            name = "Omen of Clarity",
            spell_id = "113043",
            trigger_condition = "Healing spells and Moonfire",
            effect = "Next Regrowth is instant cast and costs no mana",
            proc_chance = "Variable on spell cast",
            use_spell = { "Regrowth" },
            use_spellid = "113043",
          },
          {
            name = "Living Seed",
            spell_id = "48504",
            trigger_condition = "Swiftmend, Regrowth, and Nourish critical strikes",
            effect = "Places a seed on target that heals when they take damage",
            proc_chance = "100% on crit with qualifying heals",
            use_spell = { "Regrowth", "Swiftmend", "Nourish" },
            use_spellid = { "48504", "48504", "48504" },
          },
        },
      },
    },
    ["Hunter"] = {
      ["Beast Mastery"] = {
        procs = {
          {
            name = "Wild Hunt",
            spell_id = "62762",
            trigger_condition = "Auto-shot critical strikes",
            effect = "Chance to reset Bestial Wrath cooldown",
            proc_chance = "20% on ranged crit",
          },
          {
            name = "Go for the Throat",
            spell_id = "34952",
            trigger_condition = "Ranged critical hits",
            effect = "Pet gains 25 Focus",
            proc_chance = "100% on ranged crit",
          },
        },
      },
      ["Marksmanship"] = {
        procs = {
          {
            name = "Master Marksman",
            spell_id = "82925",
            trigger_condition = "Auto-shot hits",
            effect = "Stacks to reduce Aimed Shot cast time",
            proc_chance = "100% on Auto-shot hit",
          },
          {
            name = "Improved Steady Shot",
            spell_id = "53220",
            trigger_condition = "Two consecutive Steady Shot casts",
            effect = "15% increased damage on next Aimed Shot, Multi-Shot, or Arcane Shot",
            proc_chance = "100% after two Steady Shots",
          },
        },
      },
      Survival = {
        procs = {
          {
            name = "Lock and Load",
            spell_id = "56453",
            trigger_condition = "Auto-shot critical strikes and trap triggers",
            effect = "Next 3 Explosive Shots cost no Focus and have no cooldown",
            proc_chance = "15% on Auto-shot crit, 100% on trap trigger",
          },
          {
            name = "T.N.T.",
            spell_id = "56333",
            trigger_condition = "Immolation Trap, Explosive Trap, and Black Arrow ticks",
            effect = "15% chance to not consume Focus on next Explosive Shot",
            proc_chance = "15% on trap/Black Arrow tick",
          },
        },
      },
    },
    ["Mage"] = {
      Arcane = {
        procs = {
          {
            name = "Arcane Missiles!",
            spell_id = "79683",
            trigger_condition = "Any damaging spell cast",
            effect = "Next Arcane Missiles is instant and costs no mana",
            proc_chance = "30% base, +10% per Arcane Charge (old system)",
            use_spell = { "Arcane Missliles" },
            use_spellid = "79683",
          },
          {
            name = "Arcane Charge",
            spell_id = "36032",
            trigger_condition = "Arcane Blast casts",
            effect = "Stacks up to 4, increases damage and mana cost",
            proc_chance = "100% on Arcane Blast cast",
          },
        },
      },
      Fire = {
        procs = {
          {
            name = "Heating Up",
            spell_id = "48107",
            trigger_condition = "Direct damage spell critical strikes",
            effect = "Sets up for Hot Streak proc on next crit",
            proc_chance = "100% on spell crit",
          },
          {
            name = "Hot Streak",
            spell_id = "48108",
            trigger_condition = "Second consecutive critical strike after Heating Up",
            effect = "Next Pyroblast is instant, costs no mana, deals 25% more damage",
            proc_chance = "100% on second consecutive crit",
            use_spell = { "Pyroblast" },
            use_spellid = "48108",
          },
          {
            name = "Impact",
            spell_id = "64343",
            trigger_condition = "Fire spell critical strikes",
            effect = "Next Fire Blast spreads DoTs to nearby enemies",
            proc_chance = "100% on Fire spell crit (with talent)",
            use_spell = { "Fire Blast" },
            use_spellid = "64343",
          },
          {
            name = "Ignite",
            spell_id = "12654",
            trigger_condition = "Fire spell critical strikes (Mastery)",
            effect = "DoT that deals damage over 4 seconds based on initial crit",
            proc_chance = "100% on Fire spell crit",
          },
        },
      },
      Frost = {
        procs = {
          {
            name = "Fingers of Frost",
            spell_id = "44544",
            trigger_condition = "Frostbolt and Blizzard damage",
            effect = "Next 2 spells treat target as frozen (guaranteed shatter)",
            proc_chance = "15% on Frostbolt hit, higher on Blizzard",
            use_spell = { "Frostbolt" },
            use_spellid = "44544",
          },
          {
            name = "Brain Freeze",
            spell_id = "57761",
            trigger_condition = "Frostbolt critical strikes",
            effect = "Next Fireball is instant and costs no mana",
            proc_chance = "25% on Frostbolt crit",
            use_spell = { "Fireball" },
            use_spellid = "57761",
          },
        },
      },
    },
    ["Monk"] = {
      Brewmaster = {
        procs = {
          {
            name = "Gift of the Ox",
            spell_id = "124507",
            trigger_condition = "Taking damage or using certain abilities",
            effect = "Spawns healing orbs that restore health when walked over",
            proc_chance = "Variable based on damage taken and abilities used",
          },
          {
            name = "Elusive Brew",
            spell_id = "128939",
            trigger_condition = "Critical strikes and dodged attacks",
            effect = "Stacking buff that can be consumed for dodge chance",
            proc_chance = "100% on crit or dodge",
          },
        },
      },
      Mistweaver = {
        procs = {
          {
            name = "Mana Tea",
            spell_id = "123761",
            trigger_condition = "Spending Chi on healing abilities",
            effect = "Stacks that can be consumed to restore mana",
            proc_chance = "100% when spending Chi on heals",
          },
          {
            name = "Surging Mist Glyphed",
            spell_id = "123273",
            trigger_condition = "Surging Mist channel ticks (with glyph)",
            effect = "Each tick increases healing of next Surging Mist",
            proc_chance = "100% per channel tick with glyph",
          },
        },
      },
      Windwalker = {
        procs = {
          {
            name = "Combo Breaker",
            spell_id = "118864",
            trigger_condition = "Jab critical strikes",
            effect = "Next Tiger Palm or Blackout Kick costs no Chi",
            proc_chance = "12% on Jab crit",
            use_spell = { "Tiger Palm", "Blackout Kick" },
            use_spellid = { "118864", "118864" },
          },
          {
            name = "Muscle Memory",
            spell_id = "139597",
            trigger_condition = "Using the same ability twice in a row",
            effect = "Increased chance to trigger Combo Breaker",
            proc_chance = "Progressive increase on repeated ability use",
          },
        },
      },
    },
    ["Paladin"] = {
      Holy = {
        procs = {
          {
            name = "Infusion of Light",
            spell_id = "54149",
            trigger_condition = "Holy Shock critical strikes",
            effect = "Next Flash of Light or Holy Light has 1.5s reduced cast time and 40% more healing",
            proc_chance = "100% on Holy Shock crit",
            use_spell = { "Flash of Light", "Holy Light" },
            use_spellid = { "54149", "54149" },
          },
          {
            name = "Daybreak",
            spell_id = "88821",
            trigger_condition = "Word of Glory critical strikes",
            effect = "Next Holy Shock does not trigger cooldown",
            proc_chance = "100% on Word of Glory crit",
            use_spell = { "Holy Shock" },
            use_spellid = "88821",
          },
        },
      },
      Protection = {
        procs = {
          {
            name = "Grand Crusader",
            spell_id = "85043",
            trigger_condition = "Dodge, parry, or Crusader Strike/Hammer of the Righteous hits",
            effect = "Resets Avenger's Shield cooldown and makes it generate 1 Holy Power",
            proc_chance = "20% on avoidance, 6% on CS/HotR",
          },
          {
            name = "Sacred Duty",
            spell_id = "85433",
            trigger_condition = "Judgement critical strikes",
            effect = "Reduces Word of Glory cooldown by 50%",
            proc_chance = "100% on Judgement crit",
          },
        },
      },
      Retribution = {
        procs = {
          {
            name = "The Art of War",
            spell_id = "53489",
            trigger_condition = "Auto-attacks and certain ability hits",
            effect = "Next Flash of Light or Exorcism is instant and costs no mana",
            proc_chance = "20% on melee hit, higher on abilities",
            use_spell = { "Flash of Light", "Exorcism" },
            use_spellid = { "53489", "53489" },
          },
          {
            name = "Divine Purpose",
            spell_id = "90174",
            trigger_condition = "Spending Holy Power with Templar's Verdict, Divine Storm, or Word of Glory",
            effect = "25% chance to not consume Holy Power",
            proc_chance = "25% on Holy Power spender",
          },
        },
      },
    },
    ["Priest"] = {
      Discipline = {
        procs = {
          {
            name = "Evangelism",
            spell_id = "81661",
            trigger_condition = "Smite and Holy Fire casts",
            effect = "Stacks up to 5, increases damage by 4% per stack, consumed by Archangel",
            proc_chance = "100% on Smite/Holy Fire cast",
          },
          {
            name = "Divine Insight",
            spell_id = "109175",
            trigger_condition = "Penance casts (with talent)",
            effect = "40% chance to reset Penance cooldown",
            proc_chance = "40% on Penance cast",
          },
          {
            name = "Surge of Light",
            spell_id = "114255",
            trigger_condition = "Smite critical strikes",
            effect = "Next Flash Heal is instant and costs no mana",
            proc_chance = "25% on Smite crit",
            use_spell = { "Flash Heal" },
            use_spellid = "114255",
          },
        },
      },
      Holy = {
        procs = {
          {
            name = "Serendipity",
            spell_id = "63730",
            trigger_condition = "Binding Heal and Flash Heal casts",
            effect = "Reduces cast time of Prayer of Healing and Greater Heal by 20% per stack",
            proc_chance = "100% on qualifying spell cast",
          },
          {
            name = "Surge of Light",
            spell_id = "114255",
            trigger_condition = "Healing spells critical strikes",
            effect = "Next Flash Heal is instant and costs no mana",
            proc_chance = "25% on healing spell crit",
            use_spell = { "Flash Heal" },
            use_spellid = "114255",
          },
        },
      },
      Shadow = {
        procs = {
          {
            name = "Shadow Orbs",
            spell_id = "77487",
            trigger_condition = "Mind Blast, Mind Spike, and other Shadow spells",
            effect = "Generates Shadow Orbs (up to 3), consumed by Devouring Plague",
            proc_chance = "100% on Mind Blast cast",
          },
          {
            name = "Surge of Light",
            spell_id = "114255",
            trigger_condition = "Smite critical strikes",
            effect = "Next Flash Heal is instant and costs no mana",
            proc_chance = "25% on Smite crit",
            use_spell = { "Flash Heal" },
            use_spellid = "114255",
          },
          {
            name = "Twist of Fate",
            spell_id = "109142",
            trigger_condition = "Damaging or healing targets below 35% health",
            effect = "15% increased damage and healing for 10 seconds",
            proc_chance = "100% when attacking/healing target below 35% HP",
          },
        },
      },
    },
    ["Rogue"] = {
      Assassination = {
        procs = {
          {
            name = "Seal Fate",
            spell_id = "14189",
            trigger_condition = "Critical strikes with combo point generating abilities",
            effect = "Grants 1 additional combo point",
            proc_chance = "100% on crit with CP generator",
          },
          {
            name = "Cut to the Chase",
            spell_id = "51664",
            trigger_condition = "Eviscerate critical strikes",
            effect = "Refreshes Slice and Dice to 5 combo points duration",
            proc_chance = "100% on Eviscerate crit",
          },
        },
      },
      Combat = {
        procs = {
          {
            name = "Bandit's Guile",
            spell_id = "84654",
            trigger_condition = "Sinister Strike and Revealing Strike casts (4 casts per stage)",
            effect = "Cycles through Shallow Insight (10%), Moderate Insight (20%), Deep Insight (30% damage)",
            proc_chance = "Automatic progression every 4 casts",
          },
          {
            name = "Combat Potency",
            spell_id = "35541",
            trigger_condition = "Off-hand weapon hits and Main Gauche procs",
            effect = "15 Energy gained",
            proc_chance = "20% on off-hand hit",
          },
          {
            name = "Main Gauche",
            spell_id = "86392",
            trigger_condition = "Main-hand weapon attacks",
            effect = "Off-hand weapon attack for 100% weapon damage",
            proc_chance = "Based on Mastery rating",
          },
          {
            name = "Ruthlessness",
            spell_id = "14161",
            trigger_condition = "Finishing moves",
            effect = "20% chance per combo point to gain 1 combo point",
            proc_chance = "20% per CP spent",
          },
        },
      },
      Subtlety = {
        procs = {
          {
            name = "Honor Among Thieves",
            spell_id = "51701",
            trigger_condition = "Party/raid members' critical strikes",
            effect = "2% chance per party member crit to gain 1 combo point",
            proc_chance = "2% per party member crit",
          },
          {
            name = "Shadow Clone",
            spell_id = "91020",
            trigger_condition = "Abilities used from stealth or Shadow Dance",
            effect = "Creates shadow clone that mimics next ability",
            proc_chance = "100% on stealth ability use",
          },
        },
      },
    },
    ["Shaman"] = {
      Elemental = {
        procs = {
          {
            name = "Lightning Shield",
            spell_id = "324",
            trigger_condition = "Being attacked in melee",
            effect = "Discharges lightning damage and is consumed",
            proc_chance = "100% when hit in melee",
          },
          {
            name = "Lava Surge",
            spell_id = "77756",
            trigger_condition = "Flame Shock periodic damage",
            effect = "Next Lava Burst is instant cast and doesn't consume Flame Shock",
            proc_chance = "10% per Flame Shock tick",
            use_spell = { "Lava Burst" },
            use_spellid = "77756",
          },
          {
            name = "Clearcasting",
            spell_id = "16246",
            trigger_condition = "Casting Lightning Bolt, Chain Lightning, and Lava Burst",
            effect = "Next Lightning Bolt, Chain Lightning, or Lava Burst costs no mana",
            proc_chance = "6% on spell cast",
            use_spell = { "Lightning Bolt", "Chain Lightning", "Lava Burst" },
            use_spellid = { "16246", "16246", "16246" },
          },
        },
      },
      Enhancement = {
        procs = {
          {
            name = "Maelstrom Weapon",
            spell_id = "51528",
            trigger_condition = "Melee weapon damage dealt",
            effect = "Stacks to 5, reduces cast time and mana cost of next Lightning Bolt/Chain Lightning",
            proc_chance = "Variable based on weapon damage",
          },
          {
            name = "Windfury",
            spell_id = "8232",
            trigger_condition = "Main-hand weapon attacks",
            effect = "Two additional weapon attacks",
            proc_chance = "20% on main-hand attack",
          },
          {
            name = "Flametongue",
            spell_id = "8024",
            trigger_condition = "Weapon attacks (when Flametongue is applied)",
            effect = "Bonus spell damage based on spell power",
            proc_chance = "100% on weapon hit with FT",
          },
        },
      },
      Restoration = {
        procs = {
          {
            name = "Tidal Waves",
            spell_id = "53390",
            trigger_condition = "Chain Heal and Riptide casts",
            effect = "Next 2 Healing Wave casts are 30% faster or Healing Surge costs 25% less mana",
            proc_chance = "100% on Chain Heal or Riptide cast",
            use_spell = { "Healing Wave", "Healing Surge" },
            use_spellid = { "53390", "53390" },
          },
          {
            name = "Ancestral Awakening",
            spell_id = "51558",
            trigger_condition = "Healing spell critical strikes",
            effect = "Automatically heals another injured party member for 30% of crit amount",
            proc_chance = "100% on healing spell crit",
          },
        },
      },
    },
    ["Warlock"] = {
      Affliction = {
        procs = {
          {
            name = "Nightfall",
            spell_id = "18094",
            trigger_condition = "Corruption periodic damage ticks",
            effect = "Next Shadow Bolt is instant cast",
            proc_chance = "2% per Corruption tick",
            use_spell = { "Shadow Bolt" },
            use_spellid = "18094",
          },
          {
            name = "Eradication",
            spell_id = "47195",
            trigger_condition = "Corruption periodic damage critical strikes",
            effect = "Increases spell haste by 6/12/20% for 10 seconds",
            proc_chance = "6% on Corruption crit",
          },
          {
            name = "Soul Swap Exhale",
            spell_id = "86211",
            trigger_condition = "Using Soul Swap ability",
            effect = "Can transfer all DoTs from one target to another",
            proc_chance = "100% on Soul Swap cast",
          },
        },
      },
      Demonology = {
        procs = {
          {
            name = "Demonic Pact",
            spell_id = "47236",
            trigger_condition = "Pet critical strikes with spells",
            effect = "Increases spell power of party/raid by 10% of pet's spell power",
            proc_chance = "100% on pet spell crit",
          },
          {
            name = "Molten Core",
            spell_id = "71165",
            trigger_condition = "Corruption periodic damage",
            effect = "Next 3 Soul Fires or Incinerates have reduced cast time and increased crit",
            proc_chance = "8% per Corruption tick",
            use_spell = { "Soul Fire", "Incinerate" },
            use_spellid = { "71165", "71165" },
          },
        },
      },
      Destruction = {
        procs = {
          {
            name = "Backdraft",
            spell_id = "54274",
            trigger_condition = "Conflagrate casts",
            effect = "Next 3 Incinerate or Chaos Bolt have 30% reduced cast time",
            proc_chance = "100% on Conflagrate cast",
            use_spell = { "Incinerate", "Chaos Bolt" },
            use_spellid = { "54274", "54274" },
          },
          {
            name = "Empowered Imp",
            spell_id = "47220",
            trigger_condition = "Imp's Firebolt critical strikes",
            effect = "Next Fire spell has 100% spell crit chance",
            proc_chance = "20% on Imp Firebolt crit",
          },
          {
            name = "Burning Embers",
            spell_id = "108683",
            trigger_condition = "Incinerate, Conflagrate, and Fel Flame casts",
            effect = "Generates Burning Embers resource for Chaos Bolt",
            proc_chance = "Variable generation based on spell",
          },
        },
      },
    },
    ["Warrior"] = {
      Arms = {
        procs = {
          {
            name = "Sudden Death",
            spell_id = "29723",
            trigger_condition = "Melee hits have a 3% chance to proc",
            effect = "Next Execute can be used regardless of target health and costs no rage",
            proc_chance = "3% on melee hit",
          },
          {
            name = "Taste for Blood",
            spell_id = "56636",
            trigger_condition = "Target dodges, parries, or blocks attacks",
            effect = "Next Overpower costs no rage and critically hits",
            proc_chance = "100% on dodge/parry/block",
            use_spell = { "Overpower" },
            use_spellid = "56636",
          },
          {
            name = "Bloodsurge",
            spell_id = "46915",
            trigger_condition = "Heroic Strike, Bloodthirst, and Whirlwind hits",
            effect = "Next Slam is instant cast for 6 seconds and deals 20% more damage",
            proc_chance = "20% on qualifying ability hit",
            use_spell = { "Slam" },
            use_spellid = "46915",
          },
        },
      },
      Fury = {
        procs = {
          {
            name = "Bloodsurge",
            spell_id = "46915",
            trigger_condition = "Heroic Strike, Bloodthirst, and Whirlwind hits",
            effect = "Next Slam is instant cast for 6 seconds and deals 20% more damage",
            proc_chance = "20% on qualifying ability hit",
            use_spell = { "Slam" },
            use_spellid = "46915",
          },
          {
            name = "Enrage",
            spell_id = "12880",
            trigger_condition = "Being critically hit or using Berserker Rage",
            effect = "25% increased damage for 12 seconds",
            proc_chance = "100% on being crit",
          },
        },
      },
      Protection = {
        procs = {
          {
            name = "Sword and Board",
            spell_id = "50227",
            trigger_condition = "Devastate and Revenge critical hits",
            effect = "Next Shield Slam costs no rage and has no cooldown",
            proc_chance = "30% on Devastate/Revenge crit",
            use_spell = { "Shield Slam" },
            use_spellid = "50227",
          },
        },
      },
    },
  },
}

return PrismmRot.ProcDB
