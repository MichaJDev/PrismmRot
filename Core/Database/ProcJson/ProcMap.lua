-- PrismmRot/Core/Database/ProcJson/ProcMap.lua
-- Curated, high-confidence proc -> ability mappings used to deterministically
-- promote proc-driven abilities to the top of the queue. This supplements the
-- textual matching in ProcDB and is preferred at runtime when available.
--
-- Structure:
-- PrismmRot.ProcMap = {
--   [<procSpellId>] = { "Ability Name A", "Ability Name B", ... }, -- numeric keys
--   ["<lowercased proc name>"] = { "Ability Name A", ... }          -- name-keyed fallbacks
-- }
--
-- Notes:
-- - Ability names are English/localized spell names as expected by the rest of the addon.
-- - Where a proc can enable multiple possible abilities, list them in order of preference.
-- - This file intentionally contains a conservative curated set — you can extend it later.

local PrismmRot = _G.PrismmRot or {}

PrismmRot.ProcMap = {
  -- Death Knight
  [50421] = { "Death Strike" },             -- Scent of Blood -> Death Strike
  [81136] = { "Death and Decay" },          -- Crimson Scourge -> Death and Decay
  [51124] = { "Obliterate", "Frost Strike" }, -- Killing Machine -> Obliterate / Frost Strike
  [59057] = { "Howling Blast" },            -- Rime -> Howling Blast
  [49530] = { "Death Coil" },               -- Sudden Doom -> Death Coil

  -- Druid
  [93400] = { "Starsurge" },                -- Shooting Stars -> Starsurge

  -- Hunter
  [62762] = { "Bestial Wrath" },            -- Wild Hunt -> Bestial Wrath
  [56453] = { "Explosive Shot" },           -- Lock and Load -> Explosive Shot

  -- Mage
  [79683] = { "Arcane Missiles" },          -- Arcane Missiles! -> Arcane Missiles
  [48108] = { "Pyroblast" },                -- Hot Streak -> Pyroblast
  [57761] = { "Fireball" },                 -- Brain Freeze -> Fireball
  [44544] = { "Ice Lance" },                -- Fingers of Frost -> Ice Lance (common consumer)

  -- Shaman
  [77756] = { "Lava Burst" },               -- Lava Surge -> Lava Burst
  [16246] = { "Lightning Bolt", "Chain Lightning", "Lava Burst" }, -- Clearcasting -> common casters

  -- Warlock
  [18094] = { "Shadow Bolt" },              -- Nightfall -> Shadow Bolt
  [54274] = { "Incinerate", "Chaos Bolt" }, -- Backdraft -> Incinerate/Chaos Bolt

  -- Monk
  [118864] = { "Tiger Palm", "Blackout Kick" }, -- Combo Breaker -> Tiger Palm / Blackout Kick

  -- Warrior
  [29723] = { "Colossus Smash" },           -- Sudden Death -> Colossus Smash
  [46915] = { "Slam" },                     -- Bloodsurge -> Slam

  -- Paladin
  [54149] = { "Flash of Light", "Holy Light" }, -- Infusion of Light -> Flash/Holy Light

  -- Priest
  [114255] = { "Flash Heal" },              -- Surge of Light -> Flash Heal
}

-- Name-keyed fallbacks (lowercased proc names) for robustness when IDs differ
PrismmRot.ProcMap["hot streak"] = { "Pyroblast" }
PrismmRot.ProcMap["killing machine"] = { "Obliterate", "Frost Strike" }
PrismmRot.ProcMap["sudden doom"] = { "Death Coil" }
PrismmRot.ProcMap["lock and load"] = { "Explosive Shot" }
PrismmRot.ProcMap["lava surge"] = { "Lava Burst" }
PrismmRot.ProcMap["arcane missiles!"] = { "Arcane Missiles" }
PrismmRot.ProcMap["omen of clarity"] = nil -- intentionally left nil (broad proc)
PrismmRot.ProcMap["clearcasting"] = { "Lightning Bolt", "Chain Lightning", "Lava Burst" }
PrismmRot.ProcMap["sudden death"] = { "Colossus Smash" }

return PrismmRot.ProcMap
