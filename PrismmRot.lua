-- PrismmRot - Rotation/priority helper for WoW Classic (from scratch)
-- Author: Prismm
-- SavedVariables: PrismmRotDB

local ADDON_NAME = ...
local PrismmRot = _G.PrismmRot or {}
_G.PrismmRot = PrismmRot

-- Local references to WoW API globals to satisfy static analysis and avoid undefined-global diagnostics.
-- At runtime these will reference the real API functions; in non-WoW environments they become safe no-op stubs.
local GetSpellInfo = _G.GetSpellInfo or function() return nil end
local GetSpellTexture = _G.GetSpellTexture or function() return nil end
local IsUsableSpell = _G.IsUsableSpell or function() return nil end
local IsSpellInRange = _G.IsSpellInRange or function() return nil end
local UnitBuff = _G.UnitBuff or function() return nil end
local GetSpellCooldown = _G.GetSpellCooldown or function() return 0, 0, 0 end
local IsCurrentSpell = _G.IsCurrentSpell or function() return nil end
local InterfaceOptions_AddCategory = _G.InterfaceOptions_AddCategory or nil
local InterfaceOptionsFrame_OpenToCategory = _G.InterfaceOptionsFrame_OpenToCategory or nil
local InterfaceOptionsFramePanelContainer = _G.InterfaceOptionsFramePanelContainer or nil
local UnitPower = _G.UnitPower or function() return 0 end
local GetComboPoints = _G.GetComboPoints or function() return 0 end
local UnitHealth = _G.UnitHealth or function() return 0 end
local UnitHealthMax = _G.UnitHealthMax or function() return 1 end
local UnitExists = _G.UnitExists or function() return false end
local UnitCanAttack = _G.UnitCanAttack or function() return false end
local UnitIsDeadOrGhost = _G.UnitIsDeadOrGhost or function() return false end
local UIParent = _G.UIParent
local CreateFrame = _G.CreateFrame
local DEFAULT_CHAT_FRAME = _G.DEFAULT_CHAT_FRAME or { AddMessage = function() end }
local tostring = tostring

-- Defaults
local defaults = {
  locked = false,
  paused = false,
  scale = 1.0,
  alpha = 1.0,
  length = 4,            -- number of icons to show in the queue
  combatOnly = false,     -- show only in combat
  alwaysShow = true,     -- show overlay at all times (overrides combatOnly/class)
  hsRage = 50,           -- Heroic Strike filler rage threshold
  executeHP = 20,        -- Execute phase threshold (%)
  aoeCount = 2,          -- minimum number of visible enemies to choose AOE rotation
  pos = { point = "CENTER", x = 0, y = 0 },
  classEnabled = { WARRIOR = true, ROGUE = true, HUNTER = true, MAGE = true, WARLOCK = true, PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true, MONK = true },
  debugQueue = false,
}

local ICON_SIZE = 48
local ICON_GAP = 2
local ICON_BORDER = 1
local RAGE = 1
local ENERGY = 3
local MANA = 0
local ADDON_ICON_DIR = "Interface\\AddOns\\PrismmRot\\Resources\\ICONS_64\\"

-- Cache and probe helper (lazy): at runtime we probe whether a given basename exists
-- inside the addon's Resources/ICONS folder. Probing uses a hidden texture on UIParent
-- and caches results so the check happens only once per basename.
local ICON_EXISTS_CACHE = {}
local _icon_probe = nil
local function ProbeAddonIcon( basename )
  if not basename then return false end
  if ICON_EXISTS_CACHE[ basename ] ~= nil then return ICON_EXISTS_CACHE[ basename ] end

  if not _icon_probe then
    if UIParent and UIParent.CreateTexture then
      _icon_probe = UIParent:CreateTexture( nil, "ARTWORK" )
      _icon_probe:SetSize(1,1)
      _icon_probe:SetAlpha(0)
    else
      ICON_EXISTS_CACHE[ basename ] = false
      return false
    end
  end

  -- Clear and set the texture to the candidate addon path (including extension).
  _icon_probe:SetTexture(nil)
  _icon_probe:SetTexture( ADDON_ICON_DIR .. basename .. ".tga" )

  local got = _icon_probe:GetTexture()
  ICON_EXISTS_CACHE[ basename ] = ( got ~= nil and got ~= "" )
  return ICON_EXISTS_CACHE[ basename ]
end

local QUESTION_MARK = (ProbeAddonIcon("INV_Misc_QuestionMark") and (ADDON_ICON_DIR .. "INV_Misc_QuestionMark.tga") or "Interface\\ICONS\\INV_Misc_QuestionMark")

-- Keybind cache: store resolved keybind strings per-spell to avoid scanning action slots every refresh.
PrismmRot._keybindCache = PrismmRot._keybindCache or {}
function PrismmRot:InvalidateKeybindCache()
  self._keybindCache = {}
end

-- Utilities
local function Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cFF69CCF0PrismmRot|r: " .. tostring(msg))
end

local function CopyDefaults(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      CopyDefaults(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

local function InitDB()
  if type(PrismmRotDB) ~= "table" then PrismmRotDB = {} end
  CopyDefaults(PrismmRotDB, defaults)
  -- Patch older saved variables: ensure overlay is visible by default (one-time)
  if PrismmRotDB.__default_always_show == nil then
    -- Prefer always-show as the default; keep combatOnly false to avoid conflicts
    PrismmRotDB.alwaysShow = true
    PrismmRotDB.combatOnly = false
    PrismmRotDB.__default_always_show = true
  end
end

-- Removed local spell ID table; rotations and spell IDs are sourced from JSON-generated RotationDB.lua.

PrismmRot.spells = {}

-- Minimal built-in priority database (class -> ordered list of spell keys).
-- Keys map to entries in `PrismmRot.spells` (localized names populated in Init).
PrismmRot.priorities = {
  WARRIOR = { "Execute", "Bloodthirst", "Whirlwind", "HeroicStrike" },
  ROGUE   = { "Eviscerate", "SinisterStrike" },
  HUNTER  = { "AimedShot", "MultiShot", "ArcaneShot", "RaptorStrike" },
  MAGE    = { "FireBlast", "Frostbolt", "Fireball" },
  WARLOCK = { "Shadowburn", "ShadowBolt", "SearingPain" },
  PRIEST  = { "MindBlast", "MindFlay", "Smite" },
  PALADIN = { "HammerOfWrath", "Judgement", "Consecration" },
  SHAMAN  = { "ChainLightning", "EarthShock", "LightningBolt" },
  DRUID   = { "Starfire", "Wrath", "Maul", "Claw" },
}

-- Per-action extra conditions (besides IsReady). Each function is called with self.
PrismmRot.priorityConditions = {
  Eviscerate = function(self) return self:GetComboPoints() >= 4 end,
  Execute = function(self) return self:TargetHealthPercent() <= (PrismmRotDB.executeHP or 20) end,
  HeroicStrike = function(self)
    return (self:GetRage() >= (PrismmRotDB.hsRage or 50)) and not self:IsHSQueued()
  end,
}

-- Build a candidate list from a priority list. Accepts:
--  - keys that map to PrismmRot.spells (tokens like "Execute")
--  - localized spell names (strings)
--  - numeric spell IDs
-- New behaviour: by default this function supports an optional second parameter
-- `onlyReady` (boolean). If `onlyReady` is true (default) the list is filtered to
-- only include spells that are currently usable (existing behaviour). If false,
-- the full ordered priority list is returned (useful to display upcoming abilities).
function PrismmRot:QueueFromPriority(list, onlyReady)
  local s = self.spells
  local c = {}
  if not list then return c end

  local requireReady = true
  if onlyReady ~= nil then requireReady = onlyReady end

  for _, key in ipairs(list) do
    local spellName

    if type(key) == "number" then
      spellName = GetSpellInfo(key)
    elseif type(key) == "string" then
      -- Prefer named entries in self.spells (built-in keys)
      if s[key] then
        spellName = s[key]
      else
        -- Try resolving the string via GetSpellInfo (handles tokens or english names).
        -- If the API cannot resolve the string to a real spell, skip it to avoid showing non-spell descriptors.
        local info = GetSpellInfo(key)
        if info and info ~= "" then
          spellName = info
        else
          spellName = nil -- skip non-spell descriptors like "Apply DoTs", "Atonement healing", etc.
        end
      end
    end

    if spellName then
      -- Apply token-based condition if present; skip the entry if the condition fails.
      local cond = PrismmRot.priorityConditions[key]
      if cond and not cond(self) then
        -- skip this entry
      else
        -- If requireReady is true, only include spells that ShouldSuggest returns true for.
        if not requireReady or self:ShouldSuggest(spellName) then
          table.insert(c, spellName)
        end
      end
    end
  end

  return c
end

-- Load imported rotation data (legacy numeric IDs and JSON-derived spell names).
-- This will merge imported priorities into PrismmRot.priorities, overriding built-ins for classes present.
-- Accept both legacy numeric exports, string-based JSON rotations and the generated numeric JSON block.
function PrismmRot:LoadRotationDB()
  if not PrismmRot.RotationDBIDs and not PrismmRot.RotationDB and not PrismmRot.RotationDBNumeric then return end

  local imported = {}

  -- Legacy numeric IDs (MaxDps exported). Preserve existing behaviour but skip obvious forms/stances.
  if PrismmRot.RotationDBIDs then
    for cls, specs in pairs(PrismmRot.RotationDBIDs) do
      local list = {}
      local seen = {}
      -- Concatenate spec lists in file order to produce a single per-class priority list
      for specName, ids in pairs(specs) do
        if type(ids) == "table" then
          for _, id in ipairs(ids) do
            if type(id) == "number" and id > 0 and not seen[id] then
              local name = GetSpellInfo(id)
              if name and name ~= "" then
                local lname = string.lower(name)
                -- Skip obvious forms/stances/stealth entries to avoid adding shapeshift tokens.
                if not (lname:find("form") or lname:find("stance") or lname == "stealth" or lname == "ghost wolf") then
                  table.insert(list, name)
                  seen[id] = true
                end
              end
            end
          end
        end
      end
      if #list > 0 then
        imported[cls] = list
      end
    end
  end

  -- JSON-derived rotations (strings). Expect PrismmRot.RotationDB[class][spec] = { "Spell A", "Spell B", ... }
  if PrismmRot.RotationDB then
    for cls, specs in pairs(PrismmRot.RotationDB) do
      local list = imported[cls] or {}
      -- build a seen map keyed by localized name for deduplication
      local seen = {}
      for _, v in ipairs(list) do seen[v] = true end
      for specName, spells in pairs(specs) do
        if type(spells) == "table" then
          for _, spell in ipairs(spells) do
            if type(spell) == "string" and spell ~= "" then
              local lspell = string.lower(spell)
              -- Skip obvious forms/stances/stealth to avoid suggesting forms (e.g. "Bear Form", "Defensive Stance", "Stealth")
              if not (lspell:find("form") or lspell:find("stance") or lspell == "stealth" or lspell == "ghost wolf") then
                local localized = GetSpellInfo(spell)
                local name = (localized and localized ~= "") and localized or spell
                if not seen[name] then
                  table.insert(list, name)
                  seen[name] = true
                end
              end
            end
          end
        end
      end
      if #list > 0 then imported[cls] = list end
    end
  end

  -- Numeric JSON-derived rotations (generated). PrismmRot.RotationDBNumeric is expected to be a per-class numeric list
  -- with 'single'/'aoe' subtables. Merge them into the imported list while filtering forms/stances.
  if PrismmRot.RotationDBNumeric then
    for cls, variants in pairs(PrismmRot.RotationDBNumeric) do
      local list = imported[cls] or {}
      local seen = {}
      for _, v in ipairs(list) do seen[v] = true end

      -- Concatenate single + aoe variants (preserving order) and import names.
      local concat = {}
      if variants.single and type(variants.single) == "table" then
        for _, id in ipairs(variants.single) do table.insert(concat, id) end
      end
      if variants.aoe and type(variants.aoe) == "table" then
        for _, id in ipairs(variants.aoe) do table.insert(concat, id) end
      end

      for _, id in ipairs(concat) do
        if type(id) == "number" and id > 0 then
          local name = GetSpellInfo(id)
          if name and name ~= "" then
            local lname = string.lower(name)
            if not (lname:find("form") or lname:find("stance") or lname == "stealth" or lname == "ghost wolf") then
              if not seen[name] then
                table.insert(list, name)
                seen[name] = true
              end
            end
          end
        end
      end

      if #list > 0 then imported[cls] = list end
    end
  end

  -- Merge: override per-class priorities with imported lists (localized names)
  local loaded = {}
  for cls, list in pairs(imported) do
    PrismmRot.priorities[cls] = list
    table.insert(loaded, cls)
  end

  if #loaded > 0 then
    Print("Loaded rotation priorities for classes: " .. table.concat(loaded, ", "))
  end
end

function PrismmRot:InitMasque()
  -- Lazy-init LibMasque (Masque) support; safe if LibStub or Masque isn't present.
  local Masque = self:GetLibrary("Masque", true)
  if not Masque then return end
  self.masque = Masque
  self.masqueGroup = Masque:Group("PrismmRot")
  -- If icons already exist, (re-)register them immediately.
  if self.icons then
    PrismmRot:RegisterMasqueButtons()
  end
end

function PrismmRot:RegisterMasqueButtons()
  -- Ensure Masque buttons are registered. Safe to call repeatedly.
  local Masque = self:GetLibrary("Masque", true)
  if not Masque then
    -- Clear any masqued flags so a future registration can re-add them.
    for _, b in ipairs(self.icons or {}) do
      b._masqued = nil
    end
    return
  end

  self.masque = Masque
  self.masqueGroup = self.masqueGroup or Masque:Group("PrismmRot")
  if not self.masqueGroup then return end

  for _, b in ipairs(self.icons or {}) do
    -- Provide expected fields for Masque
    b.Icon = b.tex
    b.Cooldown = b.cd
    if not b._masqued then
      if self.masqueGroup.AddButton then
        self.masqueGroup:AddButton(b)
      elseif self.masqueGroup.Add then
        -- Older Masque API fallback
        self.masqueGroup:Add(b)
      end
      b._masqued = true
    end
  end
end

-- Basic helpers
function PrismmRot:GetRage()
  return UnitPower("player", RAGE) or 0
end

function PrismmRot:GetEnergy()
  return UnitPower("player", ENERGY) or 0
end

function PrismmRot:GetComboPoints()
  local cp = 0
  if GetComboPoints then
    cp = GetComboPoints("player", "target") or 0
  end
  return cp
end

function PrismmRot:PlayerHasTarget()
  return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
end

function PrismmRot:TargetHealthPercent()
  if not UnitExists("target") then return 100 end
  local hp = UnitHealth("target") or 0
  local maxhp = UnitHealthMax("target") or 1
  if maxhp == 0 then return 100 end
  return (hp / maxhp) * 100
end

function PrismmRot:IsReady(spellName)
  if not spellName then return false end
  local usable = IsUsableSpell(spellName)
  if not usable then return false end
  local start, duration, enabled = GetSpellCooldown(spellName)
  if enabled ~= 1 then return false end
  if not start or not duration then return false end
  if duration == 0 then return true end
  return (start + duration - GetTime()) <= 0.1
end

function PrismmRot:IsInRange(spellName)
  if not spellName then return false end
  if not UnitExists("target") then return false end
  local r = IsSpellInRange(spellName, "target")
  if r == nil then return nil end
  return r == 1
end

function PrismmRot:IsSpellActive(spellName)
  -- Return true if the player currently has a buff/aura or an active shapeshift form (stance/form)
  -- with the given spell name. This avoids suggesting forms/stances that are already active.
  if not spellName then return false end

  local lcSpell = string.lower(spellName)

  -- Check buffs/auras first (case-insensitive, allow substring matches)
  local i = 1
  while true do
    local name = UnitBuff("player", i)
    if not name then break end
    local ln = string.lower(name)
    if ln == lcSpell or ln:find(lcSpell, 1, true) or lcSpell:find(ln, 1, true) then
      return true
    end
    i = i + 1
  end

  -- Check shapeshift/stance forms (Druid forms, Warrior stances, etc.)
  if GetNumShapeshiftForms then
    local n = GetNumShapeshiftForms()
    for idx = 1, n do
      -- GetShapeshiftFormInfo may return values in different orders across builds.
      -- Read all returned values and defensively pick the first string as the form name
      -- and the first boolean as the active flag to avoid type errors.
      local info = { GetShapeshiftFormInfo(idx) }
      local formNameFromInfo = nil
      local isActiveFromInfo = nil
      for _, v in ipairs(info) do
        if formNameFromInfo == nil and type(v) == "string" then
          formNameFromInfo = v
        end
        if isActiveFromInfo == nil and type(v) == "boolean" then
          isActiveFromInfo = v
        end
      end

      if isActiveFromInfo and formNameFromInfo and type(formNameFromInfo) == "string" then
        local lf = string.lower(formNameFromInfo)
        if lf == lcSpell or lf:find(lcSpell, 1, true) or lcSpell:find(lf, 1, true) then
          return true
        end
      end
    end
  end

  return false
end

function PrismmRot:ShouldSuggest(spellName)
  -- Central check whether a spell should be suggested:
  --  - do not suggest if the corresponding form/stance buff is already active
  --  - otherwise defer to IsReady (cooldown + usability)
  if not spellName then return false end
  if self:IsSpellActive(spellName) then return false end
  return self:IsReady(spellName)
end

-- Best-effort visible enemy count helper (scans nameplates).
-- This is used to decide whether to pick the AOE rotation or the single-target rotation.
-- Nameplates are the best generic source available in a broad set of WoW environments;
-- this is intentionally conservative and a heuristic — it counts visible hostile nameplates.
function PrismmRot:CountVisibleEnemies()
  local count = 0
  for i = 1, 40 do
    local unit = "nameplate" .. i
    if UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDeadOrGhost(unit) then
      count = count + 1
    end
  end
  return count
end

-- Group-aware enemy count: considers party/raid member targets in addition to nameplates.
function PrismmRot:CountGroupEnemies()
  local count = self:CountVisibleEnemies() or 0
  local seen = {}

  local function addTarget(unitBase)
    local tgt = unitBase .. "target"
    if UnitExists and UnitExists(tgt) and UnitCanAttack and UnitCanAttack("player", tgt) and not UnitIsDeadOrGhost(tgt) then
      local guid = (UnitGUID and UnitGUID(tgt)) or tgt
      if guid and not seen[guid] then
        seen[guid] = true
        count = count + 1
      end
    end
  end

  local isInRaid = _G.IsInRaid and _G.IsInRaid()
  local isInGroup = _G.IsInGroup and _G.IsInGroup()

  if isInRaid then
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    for i = 1, n do addTarget("raid" .. i) end
  elseif isInGroup then
    -- party1..party4 (player is not "party0")
    local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or (GetNumGroupMembers and math.max(0, (GetNumGroupMembers() or 1) - 1)) or 0
    n = math.min(n, 4)
    for i = 1, n do addTarget("party" .. i) end
  end

  return count
end

-- Direct combat-target helpers to detect whether an enemy is actively fighting the player/group.
function PrismmRot:GetCombatTargetUnit(unit)
  if not UnitExists or not UnitExists(unit) then return nil end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return nil end
  local tgt = unit .. "target"
  if UnitExists and UnitExists(tgt) then
    if UnitIsUnit and UnitIsUnit(tgt, "player") then return "player" end
    if UnitIsUnit and UnitIsUnit(tgt, "pet") then return "pet" end
    local inRaid = _G.IsInRaid and _G.IsInRaid()
    local inGroup = _G.IsInGroup and _G.IsInGroup()
    if inRaid then
      local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
      for i = 1, n do
        if UnitIsUnit and UnitIsUnit(tgt, "raid" .. i) then return "raid" .. i end
        if UnitIsUnit and UnitIsUnit(tgt, "raidpet" .. i) then return "raidpet" .. i end
      end
    elseif inGroup then
      local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or (GetNumGroupMembers and math.max(0, (GetNumGroupMembers() or 1) - 1)) or 0
      n = math.min(n, 4)
      for i = 1, n do
        if UnitIsUnit and UnitIsUnit(tgt, "party" .. i) then return "party" .. i end
        if UnitIsUnit and UnitIsUnit(tgt, "partypet" .. i) then return "partypet" .. i end
      end
    end
  end
  return nil
end

-- Returns true if 'unit' is actively fighting 'targetUnit' (by direct target or threat).
function PrismmRot:IsInCombatWith(unit, targetUnit)
  if not unit or not targetUnit then return false end
  if not UnitExists or not UnitExists(unit) then return false end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost(unit) then return false end
  if not UnitCanAttack or not UnitCanAttack("player", unit) then return false end

  -- Direct target check (most reliable across clients).
  local tgt = unit .. "target"
  if UnitExists and UnitExists(tgt) and UnitIsUnit and UnitIsUnit(tgt, targetUnit) then
    return true
  end

  -- Fallback: threat table against the target unit.
  if UnitThreatSituation then
    local th = UnitThreatSituation(targetUnit, unit)
    if th and th > 0 then return true end
  end

  -- Final fallback: GUID compare (some builds support GUIDs on nameplate targets).
  if UnitGUID and UnitExists and UnitExists(tgt) then
    local tg = UnitGUID(tgt)
    local gg = UnitGUID(targetUnit)
    if tg and gg and tg == gg then return true end
  end

  return false
end

-- Counts enemies that are currently targeting the player (and are valid hostiles).
function PrismmRot:CountEnemiesTargetingPlayer()
  local count = 0
  for i = 1, 40 do
    local unit = "nameplate" .. i
    if UnitExists and UnitExists(unit) and UnitCanAttack and UnitCanAttack("player", unit) and not UnitIsDeadOrGhost(unit) then
      if self.IsInCombatWith and self:IsInCombatWith(unit, "player") then
        count = count + 1
      end
    end
  end
  return count
end

-- Count only hostiles engaged with the player/group (on our threat table or targeting a group unit).
function PrismmRot:CountEngagedEnemies()
  if not UnitAffectingCombat or not UnitAffectingCombat("player") then
    return 0
  end

  local engaged = 0
  local groupGuids = {}
  local groupUnits = {}

  local function addGuid(u)
    if UnitExists and UnitExists(u) and UnitAffectingCombat and UnitAffectingCombat(u) then
      local g = UnitGUID and UnitGUID(u)
      if g then
        groupGuids[g] = true
        table.insert(groupUnits, u)
      end
    end
  end

  addGuid("player"); addGuid("pet")

  local inRaid = _G.IsInRaid and _G.IsInRaid()
  local inGroup = _G.IsInGroup and _G.IsInGroup()

  if inRaid then
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    for i = 1, n do addGuid("raid" .. i); addGuid("raidpet" .. i) end
  elseif inGroup then
    local n = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or (GetNumGroupMembers and math.max(0, (GetNumGroupMembers() or 1) - 1)) or 0
    n = math.min(n, 4)
    for i = 1, n do addGuid("party" .. i); addGuid("partypet" .. i) end
  end

  for i = 1, 40 do
    local unit = "nameplate" .. i
    if UnitExists and UnitExists(unit) and UnitCanAttack and UnitCanAttack("player", unit) and not UnitIsDeadOrGhost(unit) then
      local engagedWithPlayer = false

      if UnitThreatSituation then
        local th = UnitThreatSituation("player", unit)
        if th and th > 0 then engagedWithPlayer = true end
      end

    if not engagedWithPlayer then
      local tgt = unit .. "target"
      if UnitExists and UnitExists(tgt) then
        -- Prefer direct target checks to avoid GUID limitations on nameplates.
        if UnitIsUnit and UnitIsUnit(tgt, "player") then
          engagedWithPlayer = true
        elseif UnitIsUnit and #groupUnits > 0 then
          for _, gu in ipairs(groupUnits) do
            if UnitIsUnit(tgt, gu) then engagedWithPlayer = true; break end
          end
        end
        -- Fallback: GUID-based match (some clients support GUIDs on nameplate targets).
        if not engagedWithPlayer then
          local g = UnitGUID and UnitGUID(tgt)
          if g and groupGuids[g] then engagedWithPlayer = true end
        end
      end
    end

      if engagedWithPlayer then
        engaged = engaged + 1
      end
    end
  end

  return engaged
end

function PrismmRot:GetSpellTextureSafe(spellNameOrID)
  -- Try GetSpellTexture first; fall back to the icon returned by GetSpellInfo.
  local tex = GetSpellTexture(spellNameOrID)
  if not tex then
    local _, _, icon = GetSpellInfo(spellNameOrID)
    tex = icon
  end

  if not tex then
    return QUESTION_MARK
  end

  -- If the API returns a non-string (numeric texture id / atlas), return it directly.
  if type(tex) ~= "string" then
    return tex
  end

  -- If tex is a bare basename (no slashes), convert to full game path so SetTexture works reliably.
  if not tex:find("\\") and not tex:find("/") then
    tex = "Interface\\ICONS\\" .. tex
  end

  -- Extract basename (final segment) and strip any extension.
  local basename = tex:match("([^\\\\/]+)$")
  if not basename or basename == "" then
    return tex
  end
  basename = basename:gsub("%.%w+$", "")

  -- Build a small set of candidate names to match filenames in Resources/ICONS.
  local candidates = {}
  local function add(name)
    if name and name ~= "" then candidates[name] = true end
  end

  add(basename)
  -- If the texture name uses a Spell_ prefix, try converting to Ability_ (common in the ICONS list).
  local rest = basename:match("^[sS]pell[_]?(.*)")
  if rest and rest ~= "" then add("Ability_" .. rest) end
  -- If it doesn't already start with Ability_, try prefixing it.
  if not basename:match("^[Aa]bility_") then add("Ability_" .. basename) end
  -- Also try a lowercased variant (some files may differ by case)
  add(basename:lower())

  -- Probe each candidate; if found, return the addon-local path (with extension).
  for cand, _ in pairs(candidates) do
    if ProbeAddonIcon(cand) then
      return ADDON_ICON_DIR .. cand .. ".tga"
    end
  end

  -- No matching addon icon found; fall back to the texture provided by the game.
  return tex
end

-- Robust runtime setter: attempt to set an addon-local texture first (several candidate names),
-- preferring addon-local icons derived from the localized spell name, then game-provided basenames.
-- Uses ProbeAddonIcon (cached probe) so texture existence checks are stable and do not depend
-- on temporary texture-loading race conditions. Falls back to the game's texture or a question mark.
function PrismmRot:TrySetIconTexture(b, spellNameOrID)
  if not b or not b.tex then return false end

  local function sanitize_name(n)
    if not n then return nil end
    n = tostring(n)
    -- remove common punctuation/quotes and convert spaces to underscores
    return n:gsub("[\"'`’]", ""):gsub("[%:%,%.%(%)]", ""):gsub("%s+", "_")
  end

  -- Build candidate list, prioritize localized spell-name variants first (more likely to match addon filenames).
  local candidates = {}
  local function push(v) if v and v ~= "" then candidates[#candidates + 1] = v end end

  local sname
  if type(spellNameOrID) == "number" then
    sname = GetSpellInfo(spellNameOrID)
  elseif type(spellNameOrID) == "string" then
    sname = spellNameOrID
  end

  if sname then
    local sn = sanitize_name(sname)
    push(sn)
    push(sn:lower())
    push("Ability_" .. sn)
    push("ability_" .. sn)
    -- try simple underscored original as well
    push((sname:gsub("%s+", "_")))
  end

  -- If we can obtain a game texture baseline, include its variants (lower priority).
  local tex = GetSpellTexture(spellNameOrID)
  if not tex then
    if type(spellNameOrID) == "number" then
      local _, _, icon = GetSpellInfo(spellNameOrID)
      tex = icon
    else
      local info = GetSpellInfo(spellNameOrID)
      if info then
        local _, _, icon = GetSpellInfo(info)
        tex = icon
      end
    end
  end

  local gamePath
  if tex then
    -- If the texture returned is not a string (numeric/atlas), set it directly and return.
    if type(tex) ~= "string" then
      b.tex:SetTexture(tex)
      return true
    end

    gamePath = tex
    if not gamePath:find("\\") and not gamePath:find("/") then
      gamePath = "Interface\\ICONS\\" .. gamePath
    end

    local basename = gamePath:match("([^\\\\/]+)$")
    if basename then basename = basename:gsub("%.%w+$", "") end
    if basename then
      push(basename)
      push(basename:lower())
      push(sanitize_name(basename))
      local rest = basename:match("^[sS]pell[_]?(.*)")
      if rest and rest ~= "" then
        push("Ability_" .. rest)
        push("ability_" .. rest)
        push("Ability_" .. sanitize_name(rest))
      end
      if not basename:match("^[Aa]bility_") then
        push("Ability_" .. basename)
        push("ability_" .. basename)
        push("Ability_" .. sanitize_name(basename))
      end
      local no_prefix = basename:gsub("^Spell_", ""):gsub("^Ability_", "")
      push(no_prefix)
      push(no_prefix:lower())
      push(sanitize_name(no_prefix))
    end
  end

  -- Try addon-local files via prebuilt IconsIndex (lowercased) first for case-insensitive matching.
  if PrismmRot and PrismmRot.IconsIndex then
    for _, cand in ipairs(candidates) do
      if cand and cand ~= "" then
        local key = string.lower(cand)
        local path = PrismmRot.IconsIndex[key]
        if path then
          b.tex:SetTexture(path)
          if b and b.tex and b.tex.SetTexCoord then
            pcall(function() b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end)
          end
          return true
        end
      end
    end
  end

  -- Fallback: probe known addon directory basenames.
  local seen = {}
  for _, cand in ipairs(candidates) do
    if cand and not seen[cand] then
      seen[cand] = true
      if ProbeAddonIcon(cand) then
        b.tex:SetTexture(ADDON_ICON_DIR .. cand .. ".tga")
        -- Ensure consistent inset for addon-provided icons so they match the overlay inset.
        if b and b.tex and b.tex.SetTexCoord then
          pcall(function() b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end)
        end
        return true
      end
    end
  end

  -- Fallback to the game's texture path if available, otherwise question mark.
  if gamePath then
    b.tex:SetTexture(gamePath)
  else
    b.tex:SetTexture(QUESTION_MARK)
  end

  -- Final safety check: ensure something is set
  local final = b.tex:GetTexture()
  if not final or final == "" then
    Print("PrismmRot: missing icon for " .. tostring(spellNameOrID))
    b.tex:SetTexture(QUESTION_MARK)
  end

  return true
end

-- Check if Heroic Strike is already queued for next swing
-- Short keybinding formatter:
-- Converts raw binding tokens like "CTRL-SHIFT-1", "ALT-BUTTON4", "MOUSEWHEELUP"
-- into compact forms:
--   SHIFT -> S, CTRL/CONTROL -> C, ALT -> A
--   BUTTONn -> Mn (mouse button), MOUSEWHEELUP -> MWU, MOUSEWHEELDOWN -> MWD
--   NUMPADn -> Nn
-- Other tokens (F-keys, letters, digits) are kept as-is.
function PrismmRot:FormatKeybindShort(bk)
  if not bk or bk == "" then return nil end
  local mods = ""
  local key = ""

  for token in string.gmatch(bk, "[^%-]+") do
    local t = string.upper(token)
    if t == "SHIFT" then
      mods = mods .. "S"
    elseif t == "CTRL" or t == "CONTROL" then
      mods = mods .. "C"
    elseif t == "ALT" then
      mods = mods .. "A"
    elseif t:match("^BUTTON%d+$") then
      local n = t:match("^BUTTON(%d+)$")
      key = "M" .. n
    elseif t == "MOUSEWHEELUP" then
      key = "MWU"
    elseif t == "MOUSEWHEELDOWN" then
      key = "MWD"
    elseif t:match("^NUMPAD%d+$") then
      local n = t:match("^NUMPAD(%d+)$")
      key = "N" .. n
    else
      -- Keep letters/digits/F-keys/etc.
      key = (key == "" and t) or (key .. "+" .. t)
    end
  end

  return mods .. key
end

-- Prefer a key that includes a modifier or mouse-specific token, if available.
function PrismmRot:PickPreferredKey(k1, k2)
  local function score(k)
    if not k or k == "" then return -1 end
    local s = 0
    local uk = string.upper(k)
    if uk:find("SHIFT%-", 1, true) then s = s + 4 end
    if uk:find("CTRL%-", 1, true) or uk:find("CONTROL%-", 1, true) then s = s + 4 end
    if uk:find("ALT%-", 1, true) then s = s + 4 end
    if uk:find("BUTTON", 1, true) or uk:find("MOUSEWHEEL", 1, true) then s = s + 2 end
    if uk:find("NUMPAD", 1, true) then s = s + 1 end
    return s
  end
  local s1, s2 = score(k1), score(k2)
  if s1 > s2 then return k1 end
  if s2 > s1 then return k2 end
  return k1 or k2
end

-- Map action slot index (1..120) to a binding command name.
local function BindingNameForSlot(slot)
  local idx = ((slot - 1) % 12) + 1
  if slot >= 1 and slot <= 12 then
    return "ACTIONBUTTON" .. idx
  elseif slot >= 61 and slot <= 72 then
    return "MULTIACTIONBAR1BUTTON" .. idx -- BottomLeft
  elseif slot >= 49 and slot <= 60 then
    return "MULTIACTIONBAR2BUTTON" .. idx -- BottomRight
  elseif slot >= 25 and slot <= 36 then
    return "MULTIACTIONBAR3BUTTON" .. idx -- Right
  elseif slot >= 37 and slot <= 48 then
    return "MULTIACTIONBAR4BUTTON" .. idx -- Right 2
  elseif slot >= 73 and slot <= 84 then
    return "MULTIACTIONBAR5BUTTON" .. idx
  elseif slot >= 85 and slot <= 96 then
    return "MULTIACTIONBAR6BUTTON" .. idx
  elseif slot >= 97 and slot <= 108 then
    return "MULTIACTIONBAR7BUTTON" .. idx
  elseif slot >= 109 and slot <= 120 then
    return "MULTIACTIONBAR8BUTTON" .. idx
  else
    return "ACTIONBUTTON" .. idx
  end
end

-- Click-binding candidates for common action bar providers (Prismm handled separately by index),
-- Bartender4, Dominos and default Blizzard button frames.
local function ClickBindingCandidatesForSlot(slot, idx)
  local t = {}
  local function add(s) if s and s ~= "" then t[#t + 1] = s end end

  -- Bartender4 uses global slot indexing (1..120).
  add("CLICK BT4Button" .. slot .. ":LeftButton")
  -- Dominos commonly indexes by slot as well.
  add("CLICK DominosActionButton" .. slot .. ":LeftButton")

  -- Default Blizzard buttons.
  add("CLICK ActionButton" .. idx .. ":LeftButton")
  if slot >= 49 and slot <= 60 then
    add("CLICK MultiBarBottomRightButton" .. idx .. ":LeftButton")
  elseif slot >= 61 and slot <= 72 then
    add("CLICK MultiBarBottomLeftButton" .. idx .. ":LeftButton")
  elseif slot >= 25 and slot <= 36 then
    add("CLICK MultiBarRightButton" .. idx .. ":LeftButton")
  elseif slot >= 37 and slot <= 48 then
    add("CLICK MultiBarLeftButton" .. idx .. ":LeftButton")
  end

  return t
end

function PrismmRot:GetKeybindForSpell(spellName)
  -- Return a short human-readable keybind string for the provided spell name, if any.
  if not spellName then return nil end

  -- Ensure cache exists
  if not self._keybindCache then self._keybindCache = {} end
  if self._keybindCache[spellName] ~= nil then
    -- return cached value (false means no binding found -> return nil)
    return self._keybindCache[spellName] or nil
  end

  -- Collect best raw key across all sources (prefer ones that include modifiers).
  local bestRaw = nil
  local function consider(k1, k2)
    if not GetBindingKey then return end
    local pick = (self.PickPreferredKey and self:PickPreferredKey(k1, k2)) or (k1 or k2)
    if not pick or pick == "" then return end
    if not bestRaw then
      bestRaw = pick
    else
      bestRaw = (self.PickPreferredKey and self:PickPreferredKey(bestRaw, pick)) or bestRaw
    end
  end

  -- 1) Direct "SPELL <name>" binding (users can bind spells directly).
  if GetBindingKey then
    local k1, k2 = GetBindingKey("SPELL " .. spellName)
    consider(k1, k2)
  end

  -- 2) Scan action bar slots; consider CLICK bindings (Prismm/Bartender/Dominos/Blizzard) and command bindings.
  if GetActionInfo and GetBindingKey then
    for slot = 1, 120 do
      local actionType, actionId = GetActionInfo(slot)

      local matches = false
      local actionName = nil

      if actionType == "spell" and actionId then
        actionName = (type(actionId) == "number") and GetSpellInfo(actionId) or actionId
        matches = (actionName == spellName)
      elseif actionType == "macro" and actionId then
        -- Best effort: if the macro text contains the spell name (localized), treat as a match.
        local _, _, body = GetMacroInfo and GetMacroInfo(actionId)
        if type(body) == "string" and body ~= "" then
          local ls = string.lower(spellName)
          local lb = string.lower(body)
          if lb:find(ls, 1, true) then
            matches = true
          end
        end
      end

      if matches then
        local idx = ((slot - 1) % 12) + 1

        -- Prefer Prismm click-bindings.
        for bar = 1, 10 do
          local clickCmd = "CLICK Prismm_Bar" .. bar .. "Button" .. idx .. ":LeftButton"
          local k1, k2 = GetBindingKey(clickCmd)
          consider(k1, k2)
        end

        -- Other click-binding providers (Bartender4, Dominos, Blizzard).
        local clicks = ClickBindingCandidatesForSlot(slot, idx)
        for _, cmd in ipairs(clicks) do
          local k1, k2 = GetBindingKey(cmd)
          consider(k1, k2)
        end

        -- Command binding for this slot family.
        local bindingName = BindingNameForSlot(slot)
        local k1, k2 = GetBindingKey(bindingName)
        consider(k1, k2)
      end
    end
  end

  local kb = bestRaw and self:FormatKeybindShort(bestRaw) or nil

  -- Cache the result (store false when no binding found to avoid re-scanning).
  self._keybindCache[spellName] = kb or false
  return kb
end

function PrismmRot:IsHSQueued()
  local s = self.spells
  if not s or not s.HeroicStrike then return false end
  if IsCurrentSpell then
    local ok = IsCurrentSpell(s.HeroicStrike)
    if ok then return true end
  end
  return false
end

-- Core rotations per class
function PrismmRot:QueueWarrior()
  local s = self.spells
  local hp = self:TargetHealthPercent()
  local rage = self:GetRage()
  local c = {}
  if hp <= (PrismmRotDB.executeHP or 20) and self:ShouldSuggest(s.Execute) then table.insert(c, s.Execute) end
  if self:ShouldSuggest(s.Bloodthirst) then table.insert(c, s.Bloodthirst) end
  if self:ShouldSuggest(s.Whirlwind) then table.insert(c, s.Whirlwind) end
  if rage >= (PrismmRotDB.hsRage or 50) and s.HeroicStrike and not self:IsHSQueued() and self:ShouldSuggest(s.HeroicStrike) then table.insert(c, s.HeroicStrike) end
  return c
end

function PrismmRot:QueueRogue()
  local s = self.spells
  local c = {}
  local cp = self:GetComboPoints()
  if cp >= 4 and self:ShouldSuggest(s.Eviscerate) then table.insert(c, s.Eviscerate) end
  if self:ShouldSuggest(s.SinisterStrike) then table.insert(c, s.SinisterStrike) end
  return c
end

function PrismmRot:QueueHunter()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.AimedShot) then table.insert(c, s.AimedShot) end
  if self:ShouldSuggest(s.MultiShot) then table.insert(c, s.MultiShot) end
  if self:ShouldSuggest(s.ArcaneShot) then table.insert(c, s.ArcaneShot) end
  if self:ShouldSuggest(s.RaptorStrike) then table.insert(c, s.RaptorStrike) end
  return c
end

function PrismmRot:QueueMage()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.FireBlast) then table.insert(c, s.FireBlast) end
  if self:ShouldSuggest(s.Frostbolt) then table.insert(c, s.Frostbolt) end
  if self:ShouldSuggest(s.Fireball) then table.insert(c, s.Fireball) end
  return c
end

function PrismmRot:QueueWarlock()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.Shadowburn) then table.insert(c, s.Shadowburn) end
  if self:ShouldSuggest(s.ShadowBolt) then table.insert(c, s.ShadowBolt) end
  if self:ShouldSuggest(s.SearingPain) then table.insert(c, s.SearingPain) end
  return c
end

function PrismmRot:QueuePriest()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.MindBlast) then table.insert(c, s.MindBlast) end
  if self:ShouldSuggest(s.MindFlay) then table.insert(c, s.MindFlay) end
  if self:ShouldSuggest(s.Smite) then table.insert(c, s.Smite) end
  return c
end

function PrismmRot:QueuePaladin()
  local s = self.spells
  local c = {}
  if self:TargetHealthPercent() <= (PrismmRotDB.executeHP or 20) and self:ShouldSuggest(s.HammerOfWrath) then table.insert(c, s.HammerOfWrath) end
  if self:ShouldSuggest(s.Judgement) then table.insert(c, s.Judgement) end
  if self:ShouldSuggest(s.Consecration) then table.insert(c, s.Consecration) end
  return c
end

function PrismmRot:QueueShaman()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.EarthShock) then table.insert(c, s.EarthShock) end
  if self:ShouldSuggest(s.ChainLightning) then table.insert(c, s.ChainLightning) end
  if self:ShouldSuggest(s.LightningBolt) then table.insert(c, s.LightningBolt) end
  return c
end

function PrismmRot:QueueDruid()
  local s = self.spells
  local c = {}
  if self:ShouldSuggest(s.Claw) then table.insert(c, s.Claw) end
  if self:ShouldSuggest(s.Maul) then table.insert(c, s.Maul) end
  if self:ShouldSuggest(s.Starfire) then table.insert(c, s.Starfire) end
  if self:ShouldSuggest(s.Wrath) then table.insert(c, s.Wrath) end
  return c
end

function PrismmRot:ComputeQueue()
  local queue = {}

  local _, class = UnitClass("player")
  if not PrismmRotDB.classEnabled[class] then
    return queue
  end

  if PrismmRotDB.combatOnly and not UnitAffectingCombat("player") then
    return queue
  end

  -- Allow showing suggestions even without an active target (mirror Hekili behaviour).
  -- Previously the code returned early when there was no target which left the UI empty.
  -- Do not early-return here; ComputeQueue should still build a candidate list where possible.
  local candidates = {}
  local clsKey = class and string.upper((class or ""):gsub("%s+", "")) or ""
  local suddenDeathActive = false
  local suddenDeathSpellId = 29723

  local function LocalizeSpell(nameOrID)
    if not nameOrID then return nil end
    local lookup = nil
    if type(nameOrID) == "number" then
      lookup = GetSpellInfo(nameOrID)
    elseif type(nameOrID) == "string" then
      local num = tonumber(nameOrID)
      if num then
        lookup = GetSpellInfo(num)
      else
        lookup = GetSpellInfo(nameOrID)
      end
    end
    if lookup and lookup ~= "" then return lookup end
    if type(nameOrID) == "string" and nameOrID ~= "" then return nameOrID end
    return nil
  end

  local function PromoteToFront(nameOrID)
    local localized = LocalizeSpell(nameOrID)
    if not localized then return nil end
    for idx, cand in ipairs(candidates) do
      if cand and string.lower(cand) == string.lower(localized) then
        if idx > 1 then
          table.remove(candidates, idx)
          table.insert(candidates, 1, cand)
        end
        return cand
      end
    end
    table.insert(candidates, 1, localized)
    return localized
  end

  -- Prefer spec-specific rotations when available; fall back to class-level lists.
  do
    local enemyCount = 0
    -- Prefer engaged enemies (on threat or targeting group); then fall back.
    if self.CountEngagedEnemies then
      enemyCount = self:CountEngagedEnemies() or 0
    elseif self.CountGroupEnemies then
      enemyCount = self:CountGroupEnemies() or 0
    elseif self.CountVisibleEnemies then
      enemyCount = self:CountVisibleEnemies() or 0
    end

    -- Hysteresis to avoid flicker: require a bit more to enter AOE than to leave it.
    local base = PrismmRotDB.aoeCount or 2
    -- Enter AoE when enemyCount >= aoeCount by default; allow custom rise/fall if set.
    local rise = (PrismmRotDB.aoeRise and math.max(1, PrismmRotDB.aoeRise)) or base
    local fall = (PrismmRotDB.aoeFall and math.max(1, PrismmRotDB.aoeFall)) or base
    local prevAOE = (self._aoeMode == 'aoe')

    local mode
    if prevAOE then
      mode = (enemyCount >= fall) and 'aoe' or 'single'
    else
      mode = (enemyCount >= rise) and 'aoe' or 'single'
    end
    self._aoeMode = mode

    if PrismmRotDB.debugQueue then
      local now = GetTime and GetTime() or 0
      if (self._lastEnemyCount ~= enemyCount) or (not self._lastEnemyCountTime) or (now - (self._lastEnemyCountTime or 0) >= 5) then
        Print(string.format("Enemies engaged: %d, mode: %s (rise=%d, fall=%d)", enemyCount, tostring(mode), rise, fall))
        self._lastEnemyCount = enemyCount
        self._lastEnemyCountTime = now
      end
    end

    local list = nil

    -- 1) Spec-specific table (by spec index), generated from rotations.json
    if PrismmRot.RotationDBBySpec and PrismmRot.RotationDBBySpec[clsKey] then
      local specIndex = 1
      local LCS = PrismmRot:GetLibrary("LibClassicSpecs-Prismm", true)
      if LCS and LCS.GetSpecialization then
        local idx = LCS:GetSpecialization(false, false)
        if type(idx) == "number" and idx >= 1 then specIndex = idx end
      end
      local specTable = PrismmRot.RotationDBBySpec[clsKey][specIndex]
      if specTable and type(specTable[mode]) == "table" and #specTable[mode] > 0 then
        list = specTable[mode]
      end
    end


    if type(list) == "table" and #list > 0 then
      -- Build full ordered list (no readiness filter) and ready list (usable now).
      local fullAll = self:QueueFromPriority(list, false) or {}
      local readyNow = self:QueueFromPriority(list, true) or {}

      -- Filter out entries that cannot be used due to range and skip active stances for the "ready" list.
      if #readyNow > 0 then
        local filtered = {}
        for _, name in ipairs(readyNow) do
          if not self:IsSpellActive(name) then
            local r = self:IsInRange(name)
            if r == nil or r then
              table.insert(filtered, name)
            end
          end
        end
        readyNow = filtered
      end

      -- Start with ready entries, then fill up to configured length from the full list (preserving order).
      local lengthWanted = math.max(1, math.min(PrismmRotDB.length or 4, 8))
      local seen = {}
      for _, n in ipairs(readyNow) do seen[n] = true end
      candidates = {}
      for _, n in ipairs(readyNow) do table.insert(candidates, n) end
      if #candidates < lengthWanted then
        for _, n in ipairs(fullAll) do
          if not seen[n] then
            table.insert(candidates, n)
            seen[n] = true
            if #candidates >= lengthWanted then break end
          end
        end
      end
    end
  end


  -- Deduplication deferred: keep candidates order for proc-driven duplicate insertion.
  -- We'll apply a controlled dedup later after proc-driven inserts to allow multi-use procs
  -- to appear multiple times. No-op here.

  -- Proc prioritization: when a class/spec-specific proc from ProcDB is active and it refers to
  -- one of the candidate abilities, move that ability to the front so it becomes the top suggestion.
  -- Improved behavior:
  --  - cross-reference active player buffs with ProcDB entries (by spell_id/localized name and proc name)
  --  - ensure the candidate moved to the front is actually usable (off cooldown / ready)
  --  - prefer the first-ready candidate in the existing candidate ordering so priority ordering is preserved
  --  - prefer explicit mappings in PrismmRot.ProcMap when present (deterministic & locale-robust)
  do
    local procDB = PrismmRot.ProcDB
    local procMap = PrismmRot.ProcMap
    if procDB and procDB.classes and UnitClass then
      local _, class = UnitClass("player")
      local classDisplayMap = {
        WARRIOR = "Warrior", ROGUE = "Rogue", HUNTER = "Hunter", MAGE = "Mage",
        WARLOCK = "Warlock", PRIEST = "Priest", PALADIN = "Paladin", SHAMAN = "Shaman",
        DRUID = "Druid", MONK = "Monk", DEATHKNIGHT = "Death Knight", DEMONHUNTER = "Demon Hunter"
      }
      local classDisplay = class and classDisplayMap[class] or nil
      local classEntry = classDisplay and procDB.classes[classDisplay]
      if classEntry then
        -- determine spec name via LibClassicSpecs when available
        local specName
        local LCS = PrismmRot.GetLibrary and PrismmRot:GetLibrary("LibClassicSpecs-Prismm", true)
        if LCS and LCS.GetSpecialization then
          local idx = LCS:GetSpecialization(false, false)
          if type(idx) == "number" and idx >= 1 then
            local sid, sname = LCS:GetSpecializationInfo(idx)
            specName = sname
          end
        end
        -- fallback: pick the first spec entry if none found
        local specEntry = (specName and classEntry[specName]) or nil
        if not specEntry then
          for k, v in pairs(classEntry) do specEntry = v; break end
        end
        if specEntry and specEntry.procs and #specEntry.procs > 0 and candidates and #candidates > 0 then
          -- collect player buffs with counts and spell ids (case-insensitive lookup)
          local buffs = {}
          local bi = 1
          while true do
            -- capture multiple return values; some clients expose spellId as the 10th return
            local bname, _, bcount, _, _, _, _, _, _, bspellid = UnitBuff("player", bi)
            if not bname then break end
            local key = string.lower(bname)
            buffs[key] = { count = (bcount and bcount > 0) and bcount or 1, spellId = bspellid }
            bi = bi + 1
          end

          local allowedCounts = {} -- how many duplicates of each ability we allow (defaults to 1)
          -- initial default: 1 for all existing candidates
          for _, nm in ipairs(candidates) do allowedCounts[nm] = 1 end

          local function EnsureCandidateLocalized(name)
            if not name or name == "" then return nil end
            local localized = tostring(name)
            if GetSpellInfo then
              local info = nil
              local num = tonumber(name)
              if num then
                info = GetSpellInfo(num)
              else
                info = GetSpellInfo(name)
              end
              if info and info ~= "" then localized = info end
            end
            if localized == "" then return nil end
            for _, existing in ipairs(candidates) do
              if existing == localized then return localized end
            end
            table.insert(candidates, 1, localized)
            allowedCounts[localized] = allowedCounts[localized] or 1
            return localized
          end

          local priorityInserts = {} -- list of ability names (may contain duplicates) to prefer at front

          -- Helper: determine uses for a proc entry (prefer buff count, fallback to "next N" in effect text)
          local function proc_uses_for(proc, localizedName)
            -- try buff by localizedName or proc.name
            if localizedName and localizedName ~= "" and buffs[string.lower(localizedName)] then
              return buffs[string.lower(localizedName)].count or 1
            end
            if proc.name and buffs[string.lower(proc.name)] then
              return buffs[string.lower(proc.name)].count or 1
            end
            -- try matching by spellId (some clients expose spellId in UnitBuff)
            local pid = tonumber(proc.spell_id)
            if pid and buffs then
              for _, bv in pairs(buffs) do
                if bv and bv.spellId and bv.spellId == pid then
                  return bv.count or 1
                end
              end
            end
            -- fallback: parse effect text like "Next 3" or "next 3"
            local eff = tostring(proc.effect or proc.trigger_condition or "")
            local n = tonumber(string.match(string.lower(eff), "next%s*(%d+)"))
            if n and n >= 1 then return n end
            -- default single-use
            return 1
          end

          -- 1) Prefer explicit use_spell / use_spellid fields from the ProcDB (if present).
          -- This ensures JSON-declared consumer abilities are promoted deterministically.
          for _, proc in ipairs(specEntry.procs) do
            if proc then
              local pid = tonumber(proc.spell_id)
              local localizedName = nil
              if pid and GetSpellInfo then localizedName = GetSpellInfo(pid) end

              -- Determine whether this proc/buff is active on the player (by name or exposed spellId/count).
              local procActive = false
              if localizedName and localizedName ~= "" and buffs[string.lower(localizedName)] then
                procActive = true
              elseif proc.name and buffs[string.lower(proc.name)] then
                procActive = true
              else
                if pid and buffs then
                  for _, bv in pairs(buffs) do
                    if bv and bv.spellId and bv.spellId == pid then procActive = true; break end
                  end
                end
              end

              if procActive then
                local uses = proc_uses_for(proc, localizedName) or 1
                local handled = false

                -- 1a) If the proc entry declares explicit consumer spells, use them first.
                if proc.use_spell and type(proc.use_spell) == "table" then
                  for _, declared in ipairs(proc.use_spell) do
                    if declared and declared ~= "" then
                      -- Resolve declared to a localized name where possible.
                      local resolved = nil
                      -- If declared looks like a numeric id string, try tonumber -> GetSpellInfo
                      local numeric = tonumber(declared)
                      if numeric and GetSpellInfo then resolved = GetSpellInfo(numeric) end
                      -- If resolution failed, attempt to treat declared as a spell name token and ask the API.
                      if not resolved and GetSpellInfo then
                        local g = GetSpellInfo(declared)
                        if g and g ~= "" then resolved = g end
                      end
                      -- If still unresolved, treat declared as literal name (it may already be localized).
                      if not resolved then resolved = declared end

                      for _, cand in ipairs(candidates) do
                        if cand and string.lower(cand) == string.lower(resolved) and self:ShouldSuggest(cand) then
                          if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                          for i = 1, uses do table.insert(priorityInserts, cand) end
                          handled = true
                          break
                        end
                      end
                      if handled then break end
                    end
                  end
                end

                -- 1b) use_spellid can be a single id or an array of ids.
                if not handled and proc.use_spellid then
                  if type(proc.use_spellid) == "table" then
                    for _, sid in ipairs(proc.use_spellid) do
                      local idn = tonumber(sid)
                      if idn and GetSpellInfo then
                        local pname = GetSpellInfo(idn)
                        if pname and pname ~= "" then
                          for _, cand in ipairs(candidates) do
                            if cand and string.lower(cand) == string.lower(pname) and self:ShouldSuggest(cand) then
                              if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                              for i = 1, uses do table.insert(priorityInserts, cand) end
                              handled = true
                              break
                            end
                          end
                        end
                      end
                      if handled then break end
                    end
                  else
                    local idn = tonumber(proc.use_spellid)
                    if idn and GetSpellInfo then
                      local pname = GetSpellInfo(idn)
                      if pname and pname ~= "" then
                        for _, cand in ipairs(candidates) do
                          if cand and string.lower(cand) == string.lower(pname) and self:ShouldSuggest(cand) then
                            if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                            for i = 1, uses do table.insert(priorityInserts, cand) end
                            handled = true
                            break
                          end
                        end
                      end
                    end
                  end
                end

                -- 1c) If explicit use_* fields did not match, fall back to curated ProcMap (if available).
                if not handled and procMap then
                  local mapped = nil
                  local pid = tonumber(proc.spell_id)
                  if pid and procMap[pid] then mapped = procMap[pid] end
                  if not mapped and proc.name and procMap[string.lower(proc.name)] then mapped = procMap[string.lower(proc.name)] end
                  if mapped then
                    for _, mname in ipairs(mapped) do
                      local lookupName = EnsureCandidateLocalized(mname) or mname
                      for _, cand in ipairs(candidates) do
                        if cand and string.lower(cand) == string.lower(lookupName) and self:ShouldSuggest(cand) then
                          if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                          for i = 1, uses do table.insert(priorityInserts, cand) end
                          handled = true
                          break
                        end
                      end
                      if handled then break end
                    end
                  end
                end

                if handled then
                  -- we found something; prefer this proc (stop scanning other procs for now)
                  break
                end
              end
            end
            if #priorityInserts > 0 then break end
          end

          -- 2) Fallback to textual matching if no explicit mapping matched
          if #priorityInserts == 0 then
            for _, proc in ipairs(specEntry.procs) do
              if proc and proc.name then
                local pid = tonumber(proc.spell_id)
                local localizedName = nil
                if pid and GetSpellInfo then localizedName = GetSpellInfo(pid) end

                local procActive = false
                if localizedName and localizedName ~= "" and buffs[string.lower(localizedName)] then
                  procActive = true
                elseif buffs[string.lower(proc.name or "")] then
                  procActive = true
                else
                  if pid and buffs then
                    for _, bv in pairs(buffs) do if bv and bv.spellId and bv.spellId == pid then procActive = true; break end end
                  end
                end

                if procActive then
                  local uses = proc_uses_for(proc, localizedName) or 1
                  local effectText = string.lower((proc.effect or "") .. " " .. (proc.trigger_condition or "") .. " " .. (proc.name or ""))

                  local matched = false
                  for _, cand in ipairs(candidates) do
                    if cand and string.find(effectText, string.lower(cand), 1, true) and self:ShouldSuggest(cand) then
                      if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                      for i = 1, uses do table.insert(priorityInserts, cand) end
                      matched = true
                      break
                    end
                  end

                  if not matched then
                    for _, cand in ipairs(candidates) do
                      if cand and self:ShouldSuggest(cand) and string.find(string.lower(proc.name or ""), string.lower(cand), 1, true) then
                        if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                        for i = 1, uses do table.insert(priorityInserts, cand) end
                        matched = true
                        break
                      end
                    end
                  end

                  if not matched and pid and GetSpellInfo then
                    local pname = GetSpellInfo(pid)
                    if pname and pname ~= "" then
                      for _, cand in ipairs(candidates) do
                        if cand and string.lower(cand) == string.lower(pname) and self:ShouldSuggest(cand) then
                          if (not allowedCounts[cand]) or (uses > allowedCounts[cand]) then allowedCounts[cand] = uses end
                          for i = 1, uses do table.insert(priorityInserts, cand) end
                          matched = true
                          break
                        end
                      end
                    end
                  end
                end
              end
              if #priorityInserts > 0 then break end
            end
          end

          -- If we collected priority inserts, prepend them while enforcing allowed duplicate counts.
          if #priorityInserts > 0 then
            local combined = {}
            for _, v in ipairs(priorityInserts) do table.insert(combined, v) end
            for _, v in ipairs(candidates) do table.insert(combined, v) end

            -- Controlled dedup: allow each name up to allowedCounts[name] occurrences (defaults to 1).
            local seenCounts = {}
            local final = {}
            for _, nm in ipairs(combined) do
              if nm then
                local allowed = allowedCounts[nm] or 1
                local used = seenCounts[nm] or 0
                if used < allowed then
                  table.insert(final, nm)
                  seenCounts[nm] = used + 1
                end
              end
            end
            candidates = final
          else
            -- No proc-driven duplicates requested: perform simple dedup to keep list compact
            local unique = {}
            local seenNames = {}
            for _, name in ipairs(candidates) do
              if name and not seenNames[name] then
                table.insert(unique, name)
                seenNames[name] = true
              end
            end
            candidates = unique
          end
        end
      end
    end
  end

  local length = math.max(1, math.min(PrismmRotDB.length or 4, 8))
  for i = 1, length do
    -- Do not duplicate the last candidate into empty slots.
    -- If there are fewer candidates than visible slots, leave those slots empty
    -- so the UI shows placeholders instead of repeating the same ability.
    queue[i] = candidates[i]
  end

  return queue
end

-- UI
function PrismmRot:CreateUI()
  if self.frame then return end

  local f = CreateFrame("Frame", "PrismmRotFrame", UIParent)
  self.frame = f
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")

  -- Ensure overlay is visible above most UI but below dialog/modals.
  f:SetFrameStrata("HIGH")
  -- Keep the frame as a top-level so icons and overlays consistently appear above other UI frames.
  f:SetToplevel(true)

  -- No background behind the icon row (match Hekili look).
  f:SetFrameLevel(1)
  f.bg = nil

  -- Always allow moving the frame (config/open) regardless of locked setting.
  f:SetScript("OnDragStart", function(frame)
    frame:StartMoving()
  end)
  f:SetScript("OnDragStop", function(frame)
    frame:StopMovingOrSizing()
    PrismmRot:SavePosition()
  end)

  self:ApplyScaleAlpha()
  self:RestorePosition()
  self:RebuildIcons()

  f.ticker = 0
  f:SetScript("OnUpdate", function(_, elapsed)
    PrismmRot:OnUpdate(elapsed)
  end)

  -- Event handling
  f:RegisterEvent("PLAYER_REGEN_DISABLED")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:RegisterEvent("PLAYER_TARGET_CHANGED")
  f:RegisterEvent("SPELL_UPDATE_COOLDOWN")
  f:RegisterEvent("UNIT_POWER_FREQUENT")
  f:RegisterEvent("UNIT_POWER_UPDATE")
  f:RegisterEvent("UNIT_AURA")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  -- Keep keybinds up-to-date: watch for binding/actionbar changes to invalidate cache.
  f:RegisterEvent("UPDATE_BINDINGS")
  f:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
  f:SetScript("OnEvent", function(_, event, arg1)
    if event == "UPDATE_BINDINGS" or event == "ACTIONBAR_SLOT_CHANGED" then
      PrismmRot:InvalidateKeybindCache()
    end
    if (event == "UNIT_POWER_FREQUENT" or event == "UNIT_POWER_UPDATE" or event == "UNIT_AURA") and arg1 ~= "player" then return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then
      PrismmRot:UpdateVisibility()
      PrismmRot:Refresh()
    else
      PrismmRot:Refresh()
    end
  end)
end

function PrismmRot:ApplyScaleAlpha()
  if not self.frame then return end
  self.frame:SetScale(PrismmRotDB.scale or 1.0)
  self.frame:SetAlpha(PrismmRotDB.alpha or 1.0)
end

function PrismmRot:RestorePosition()
  if not self.frame then return end
  local p = PrismmRotDB.pos or defaults.pos
  self.frame:ClearAllPoints()
  self.frame:SetPoint(p.point or "CENTER", UIParent, p.point or "CENTER", p.x or 0, p.y or 0)
end

function PrismmRot:SavePosition()
  if not self.frame then return end
  local point, _, _, x, y = self.frame:GetPoint()
  PrismmRotDB.pos.point = point
  PrismmRotDB.pos.x = x
  PrismmRotDB.pos.y = y
end

function PrismmRot:RebuildIcons()
  if not self.frame then return end

  -- Clear old
  if self.icons then
    for _, icon in ipairs(self.icons) do
      icon:Hide()
      icon:SetParent(nil)
    end
  end
  self.icons = {}

  local length = math.max(1, math.min(PrismmRotDB.length or 4, 8))
  local totalWidth = (ICON_SIZE * length) + (ICON_GAP * (length - 1))
  self.frame:SetSize(totalWidth, ICON_SIZE)

  local prev
  for i = 1, length do
    local b = CreateFrame("Frame", nil, self.frame)
    b:SetSize(ICON_SIZE, ICON_SIZE)

    if i == 1 then
      b:SetPoint("LEFT", self.frame, "LEFT", 0, 0)
    else
      b:SetPoint("LEFT", prev, "RIGHT", ICON_GAP, 0)
    end
    prev = b
    -- Ensure icon frames sit above the parent frame's background/other children
    b:SetFrameStrata("HIGH")
    b:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 50)

    -- Pure black, crisp 1px border (Hekili-style)
    do
      -- Draw above the icon and cooldown, but below keybind text.
      -- Using OVERLAY sublevel 2 ensures the keybind (sublevel 5) stays on top.
      -- top
      b.borderT = b:CreateTexture(nil, "OVERLAY")
      b.borderT:SetDrawLayer("OVERLAY", 2)
      b.borderT:SetColorTexture(0, 0, 0, 1)
      b.borderT:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
      b.borderT:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
      b.borderT:SetHeight(ICON_BORDER)
      -- bottom
      b.borderB = b:CreateTexture(nil, "OVERLAY")
      b.borderB:SetDrawLayer("OVERLAY", 2)
      b.borderB:SetColorTexture(0, 0, 0, 1)
      b.borderB:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
      b.borderB:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
      b.borderB:SetHeight(ICON_BORDER)
      -- left
      b.borderL = b:CreateTexture(nil, "OVERLAY")
      b.borderL:SetDrawLayer("OVERLAY", 2)
      b.borderL:SetColorTexture(0, 0, 0, 1)
      b.borderL:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
      b.borderL:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
      b.borderL:SetWidth(ICON_BORDER)
      -- right
      b.borderR = b:CreateTexture(nil, "OVERLAY")
      b.borderR:SetDrawLayer("OVERLAY", 2)
      b.borderR:SetColorTexture(0, 0, 0, 1)
      b.borderR:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
      b.borderR:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
      b.borderR:SetWidth(ICON_BORDER)
    end

    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    b.tex:SetTexture(QUESTION_MARK)
    b.tex:SetDrawLayer("ARTWORK", 2)

    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b)
    -- ensure cooldown frame renders above background but below glow
    b.cd:SetFrameLevel((b:GetFrameLevel() or 1) + 1)

    b.oor = nil

    b.glow = nil

    -- Keybind label (bottom-right). Will be populated at runtime in Refresh().
    b.kb = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.kb:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
    b.kb:SetJustifyH("RIGHT")
    b.kb:SetText("")
    b.kb:SetTextColor(1, 1, 1, 0.95)
    b.kb:SetDrawLayer("OVERLAY", 5)

    -- Index label (top-left) to show queue position (Hekili-style)
    b.idx = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.idx:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
    b.idx:SetJustifyH("LEFT")
    b.idx:SetTextColor(1, 0.82, 0, 0.95) -- golden tint
    b.idx:SetText("")
    b.idx:SetDrawLayer("OVERLAY", 6)

    -- Optional: font consistency via UiToolKit (no backdrop/button styling to keep Hekili look)
    if PrismmRot.UiToolKit and PrismmRot.UiToolKit.FontTemplate then
      pcall(function()
        local font = PrismmRot.UiToolKit.media and PrismmRot.UiToolKit.media.normFont or nil
        PrismmRot.UiToolKit.FontTemplate(b.kb, font, 10, "OUTLINE")
      end)
    end

    -- Ensure addon icons are inset consistently (defensive; TrySetIconTexture also sets texcoords).
    if b and b.tex and b.tex.SetTexCoord then
      pcall(function() b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end)
    end

    -- Tooltip and interaction: mimic Hekili behaviour — hover shows spell tooltip; right-click opens config.
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        local sname = self._lastSpell
        local sid = nil
        if sname and PrismmRot.RotationSpellIDs and type(PrismmRot.RotationSpellIDs) == "table" then
          sid = PrismmRot.RotationSpellIDs[sname]
        end
        if sid and type(sid) == "number" and sid > 0 and GameTooltip.SetSpellByID then
          pcall(function() GameTooltip:SetSpellByID(sid) end)
        else
          GameTooltip:ClearLines()
          if sname then GameTooltip:AddLine(sname) end
          local kb = PrismmRot.GetKeybindForSpell and PrismmRot:GetKeybindForSpell(sname) or nil
          if kb and kb ~= "" then GameTooltip:AddLine("Keybind: " .. kb, 0.8, 0.8, 0.8) end
          GameTooltip:Show()
        end
      end
      if self.border then pcall(function() self.border:SetVertexColor(0.15, 0.6, 1, 1) end) end
    end)
    b:SetScript("OnLeave", function(self)
      if GameTooltip then GameTooltip:Hide() end
      if self.border then pcall(function() self.border:SetVertexColor(1, 1, 1, 0.7) end) end
    end)
    b:SetScript("OnMouseUp", function(self, button)
      if button == "RightButton" and PrismmRot.OpenConfigWindow then
        PrismmRot:OpenConfigWindow()
      end
    end)

    self.icons[i] = b
  end

  -- No caption (match Hekili).
  if self.caption then
    self.caption:Hide()
    self.caption = nil
  end

  -- Settings button removed to avoid rendering issues on some clients.
  -- Open the config with the /pr command or by right-clicking an icon.
  -- (If you want a visible button instead, tell me which game icon you'd prefer and I'll re-add it.)

  -- Masque support: register icons with LibMasque if available
  PrismmRot:RegisterMasqueButtons()

  self:UpdateLockState()
  self:Refresh()
  self:UpdateVisibility()
end

function PrismmRot:UpdateLockState()
  if not self.frame then return end
  local locked = PrismmRotDB.locked
  -- Parent receives drag when unlocked
  self.frame:EnableMouse(not locked)
  self.frame:SetMovable(not locked)
  -- When unlocked, disable mouse on child icon frames so dragging works anywhere
  for _, b in ipairs(self.icons or {}) do
    if b.EnableMouse then b:EnableMouse(locked) end
  end
end

function PrismmRot:OnUpdate(elapsed)
  self.frame.ticker = (self.frame.ticker or 0) + elapsed
  if self.frame.ticker >= 0.10 then
    self.frame.ticker = 0
    self:Refresh()
  end
end

function PrismmRot:Refresh()
  if not self.frame or not self.icons then return end
  if PrismmRotDB.paused then
    for _, b in ipairs(self.icons) do b:Hide() end
    return
  end

  local queue = self:ComputeQueue()
  if PrismmRotDB.debugQueue then
    local dbg = {}
    for _, v in ipairs(queue or {}) do if v then table.insert(dbg, v) end end
    local s = (next(dbg) and table.concat(dbg, ", ") or "(empty)")
    -- Print only when queue changes, or at most once every 5 seconds to avoid spamming chat.
    if self._lastPrintedQueue ~= s then
      Print("PrismmRot queue: " .. s)
      self._lastPrintedQueue = s
      self._lastPrintedQueueTime = GetTime()
    else
      if not self._lastPrintedQueueTime or (GetTime() - (self._lastPrintedQueueTime or 0) >= 5) then
        Print("PrismmRot queue: " .. s)
        self._lastPrintedQueueTime = GetTime()
      end
    end
  end
  -- Stabilize the queue to avoid UI blinking: if the computed queue is empty for a short time,
  -- reuse the last non-empty queue (grace period) when alwaysShow is enabled.
  if not queue or next(queue) == nil then
    local now = GetTime()
    if PrismmRotDB.alwaysShow and self._lastQueue and next(self._lastQueue) ~= nil and (now - (self._lastQueueTime or 0) <= 0.5) then
      -- Filter the last queue through ShouldSuggest to avoid re-showing suggestions that are now active.
      local filtered = {}
      for _, s in ipairs(self._lastQueue) do
        if self:ShouldSuggest(s) then
          table.insert(filtered, s)
        end
      end
      if next(filtered) ~= nil then
        queue = filtered
      else
        queue = {}
      end
    else
      queue = {}
    end
  else
    self._lastQueue = queue
    self._lastQueueTime = GetTime()
  end

  -- Update caption (compact mode + visible enemy count)
  if self.caption then
    local enemyCount = 0
    if self.CountEngagedEnemies then
      enemyCount = self:CountEngagedEnemies() or 0
    elseif self.CountVisibleEnemies then
      enemyCount = self:CountVisibleEnemies() or 0
    end
    local modeShort = (self._aoeMode == 'aoe') and "A" or "S"
    self.caption:SetText("[" .. modeShort .. "](" .. tostring(enemyCount) .. ")")
  end
  local length = #self.icons

  for i = 1, length do
    local b = self.icons[i]
    local spellName = queue[i]

    if spellName then
      -- Prefer addon-provided (ICONS_64) textures; TrySetIconTexture will fall back to game textures/question mark.
      -- Avoid re-probing the texture on every update if the spell for this slot hasn't changed.
      if not b._lastSpell or b._lastSpell ~= spellName then
        local sid = nil
        if PrismmRot.RotationSpellIDs and type(PrismmRot.RotationSpellIDs) == "table" then
          sid = PrismmRot.RotationSpellIDs[spellName]
        end
        self:TrySetIconTexture(b, sid or spellName)
        b._lastSpell = spellName
      end

      local start, duration, enabled = GetSpellCooldown(spellName)
      if enabled == 1 and duration and duration > 0 then
        b.cd:Show()
        b.cd:SetCooldown(start or 0, duration or 0)
      else
        b.cd:Hide()
      end

      -- Range / usability coloring & queued-visuals
      local usable = IsUsableSpell(spellName)
      local inRange = self:IsInRange(spellName)
      local ready = self:IsReady(spellName)

      -- Visual style: primary slot is prominent; upcoming slots are dimmed when not ready.
      if i == 1 then
        pcall(function() if b.tex.SetAlpha then b.tex:SetAlpha(1.0) end; if b.tex.SetVertexColor then b.tex:SetVertexColor(1,1,1) end end)
        if b.glow then b.glow:Show() end
      else
        if ready and usable then
          pcall(function() if b.tex.SetAlpha then b.tex:SetAlpha(0.95) end; if b.tex.SetVertexColor then b.tex:SetVertexColor(1,1,1) end end)
        else
          pcall(function() if b.tex.SetAlpha then b.tex:SetAlpha(0.6) end; if b.tex.SetVertexColor then b.tex:SetVertexColor(0.8,0.8,0.8) end end)
        end
        if b.glow then b.glow:Hide() end
      end

      -- Show oor overlay when not usable or out of range (keeps addon icon visible).
      if not usable or inRange == false then
        if b.oor then b.oor:Show() end
      else
        if b.oor then b.oor:Hide() end
      end

      -- No queue index (Hekili look)
      if b.idx then b.idx:SetText("") end

      -- Update keybind label for this ability (if available)
      if b.kb then
        local kb = nil
        if self.GetKeybindForSpell then
          kb = self:GetKeybindForSpell(spellName)
        end
        if kb and kb ~= "" then
          b.kb:SetText(kb)
        else
          b.kb:SetText("")
        end
      end

      if i == 1 and b.glow then
        b.glow:Show()
      elseif b.glow then
        b.glow:Hide()
      end
      b:Show()
      else
      -- No suggestion: show placeholder in every slot so configured length remains visible.
      if b.glow then b.glow:Hide() end
      if b.cd then b.cd:Hide() end
      if b.oor then b.oor:Hide() end
      b._lastSpell = nil
      b.tex:SetTexture(QUESTION_MARK)
      pcall(function() if b.tex.SetAlpha then b.tex:SetAlpha(0.5) end; if b.tex.SetVertexColor then b.tex:SetVertexColor(0.5, 0.5, 0.5) end end)
      if b.kb then b.kb:SetText("") end
      if b.idx then b.idx:SetText("") end
      b:Show()
    end
  end
end

function PrismmRot:UpdateVisibility()
  if not self.frame then return end

  -- Force-visible override (via /pr show)
  if PrismmRotDB and PrismmRotDB.forceVisible then
    if not self.frame:IsShown() then self.frame:Show() end
    return
  end

  -- If paused, always hide the frame.
  if PrismmRotDB.paused then
    if self.frame:IsShown() then self.frame:Hide() end
    return
  end

  -- If alwaysShow is enabled, keep the frame visible and avoid toggling.
  if PrismmRotDB.alwaysShow then
    if not self.frame:IsShown() then self.frame:Show() end
    return
  end

  local _, class = UnitClass("player")
  local show = true
  if not PrismmRotDB.classEnabled[class] then show = false end
  if PrismmRotDB.combatOnly and not UnitAffectingCombat("player") then show = false end

  if show then
    if not self.frame:IsShown() then self.frame:Show() end
  else
    if self.frame:IsShown() then self.frame:Hide() end
  end
end

-- Options Panel
function PrismmRot:CreateOptions()
  if self.options then return end

  local panel = CreateFrame("Frame", "PrismmRotOptionsPanel", InterfaceOptionsFramePanelContainer)
  panel.name = "PrismmRot"
  self.options = panel

  local y = -16

  local function Title(text)
    local fs = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    fs:SetPoint("TOPLEFT", 16, y)
    fs:SetText(text)
    y = y - 24
    return fs
  end

  local function AddCheck(label, tooltip, getter, setter)
    local name = "PrismmRotCB_" .. (label:gsub("%W",""))
    local cb = CreateFrame("CheckButton", name, panel, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y)
    local text = _G[name .. "Text"]
    if text then text:SetText(label) end
    cb.tooltipText = label
    cb.tooltipRequirement = tooltip

    -- helper to set checked state programmatically
    cb._set = function(v) cb:SetChecked(v) end

    -- Robust OnClick: if the control is disabled, revert the visual checked state and show an explanatory tooltip.
    cb:SetScript("OnClick", function(self)
      if not self:IsEnabled() then
        -- revert visual state to the actual getter value
        local ok, val = pcall(getter)
        if ok then self:SetChecked(val) end
        -- show disabled tooltip if helper exists
        if type(ShowDisabledTooltipClassic) == "function" then
          pcall(function() ShowDisabledTooltipClassic(self, "This option is disabled by another setting.") end)
        end
        return
      end
      setter(self:GetChecked() and true or false)
    end)

    y = y - 32
    return cb
  end

  local function AddSlider(label, minV, maxV, step, getter, setter, fmt)
    local name = "PrismmRotSlider_" .. (label:gsub("%W",""))
    local s = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", 16, y)
    s:SetWidth(280)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    _G[name .. "Text"]:SetText(label)
    _G[name .. "Low"]:SetText(tostring(minV))
    _G[name .. "High"]:SetText(tostring(maxV))
    s:SetScript("OnValueChanged", function(self, value)
      setter(tonumber(value))
      if fmt then
        local t = _G[self:GetName() .. "Text"]
        if t then t:SetText(label .. " (" .. string.format(fmt, value) .. ")") end
      end
    end)
    s._set = function(v)
      s:SetValue(v)
      if fmt then
        local t = _G[s:GetName() .. "Text"]
        if t then t:SetText(label .. " (" .. string.format(fmt, v) .. ")") end
      end
    end
    y = y - 48
    return s
  end

  Title("PrismmRot Options")

  -- Display mode dropdown (replace separate checkboxes: Always vs Only in Combat)
  local displayItems = {
    { text = "Always show overlay", value = "always" },
    { text = "Show in combat only", value = "combat" },
  }
  local ddDisplay = CreateFrame("Frame", "PrismmRotDisplayModeDropDown", panel, "UIDropDownMenuTemplate")
  ddDisplay:SetPoint("TOPLEFT", 16, y)
  if UIDropDownMenu_SetWidth then UIDropDownMenu_SetWidth(ddDisplay, 220) end
  UIDropDownMenu_Initialize(ddDisplay, function(self, level)
    for i, item in ipairs(displayItems) do
      local info = UIDropDownMenu_CreateInfo and UIDropDownMenu_CreateInfo() or {}
      info.text = item.text
      info.value = item.value
      info.func = function(_, v)
        PrismmRotDB.alwaysShow = (v == "always")
        PrismmRotDB.combatOnly = (v == "combat")
        -- ensure UI updates immediately
        if UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, item.text) end
        PrismmRot:UpdateVisibility()
      end
      info.arg1 = item.value
      info.checked = ( (item.value == "always" and PrismmRotDB.alwaysShow) or (item.value == "combat" and PrismmRotDB.combatOnly) )
      UIDropDownMenu_AddButton(info)
    end
  end)
  -- Set initial selection text
  local initText = (PrismmRotDB.alwaysShow and "Always show overlay") or (PrismmRotDB.combatOnly and "Show in combat only") or "Always show overlay"
  if UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, initText) end
  y = y - 32

  local cbLock = AddCheck(
    "Locked",
    "Lock the overlay position (disable dragging).",
    function() return PrismmRotDB.locked end,
    function(v) PrismmRotDB.locked = v; PrismmRot:UpdateLockState() end
  )

  local cbPause = AddCheck(
    "Paused",
    "Stop updating and hide icons while paused.",
    function() return PrismmRotDB.paused end,
    function(v) PrismmRotDB.paused = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local sScale = AddSlider("Scale", 0.5, 2.0, 0.05, function() return PrismmRotDB.scale end,
    function(v) PrismmRotDB.scale = v; PrismmRot:ApplyScaleAlpha() end, "%.2f")

  local sAlpha = AddSlider("Opacity", 0.2, 1.0, 0.05, function() return PrismmRotDB.alpha end,
    function(v) PrismmRotDB.alpha = v; PrismmRot:ApplyScaleAlpha() end, "%.2f")

  local sLen = AddSlider("Queue Length", 1, 8, 1, function() return PrismmRotDB.length end,
    function(v) PrismmRotDB.length = math.floor(v + 0.5); PrismmRot:RebuildIcons() end, "%d")

  local sHS = AddSlider("Heroic Strike Rage", 0, 100, 1, function() return PrismmRotDB.hsRage end,
    function(v) PrismmRotDB.hsRage = math.floor(v + 0.5) end, "%d")

  local sExec = AddSlider("Execute Phase HP%", 0, 35, 1, function() return PrismmRotDB.executeHP end,
    function(v) PrismmRotDB.executeHP = math.floor(v + 0.5) end, "%d")

  Title("Class Enablement")

  local cbWARRIOR = AddCheck(
    "Enable Warrior",
    "Enable suggestions for Warrior.",
    function() return PrismmRotDB.classEnabled.WARRIOR end,
    function(v) PrismmRotDB.classEnabled.WARRIOR = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbROGUE = AddCheck(
    "Enable Rogue",
    "Enable suggestions for Rogue.",
    function() return PrismmRotDB.classEnabled.ROGUE end,
    function(v) PrismmRotDB.classEnabled.ROGUE = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbHUNTER = AddCheck(
    "Enable Hunter",
    "Enable suggestions for Hunter.",
    function() return PrismmRotDB.classEnabled.HUNTER end,
    function(v) PrismmRotDB.classEnabled.HUNTER = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbMAGE = AddCheck(
    "Enable Mage",
    "Enable suggestions for Mage.",
    function() return PrismmRotDB.classEnabled.MAGE end,
    function(v) PrismmRotDB.classEnabled.MAGE = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbWARLOCK = AddCheck(
    "Enable Warlock",
    "Enable suggestions for Warlock.",
    function() return PrismmRotDB.classEnabled.WARLOCK end,
    function(v) PrismmRotDB.classEnabled.WARLOCK = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbPRIEST = AddCheck(
    "Enable Priest",
    "Enable suggestions for Priest.",
    function() return PrismmRotDB.classEnabled.PRIEST end,
    function(v) PrismmRotDB.classEnabled.PRIEST = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbPALADIN = AddCheck(
    "Enable Paladin",
    "Enable suggestions for Paladin.",
    function() return PrismmRotDB.classEnabled.PALADIN end,
    function(v) PrismmRotDB.classEnabled.PALADIN = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbSHAMAN = AddCheck(
    "Enable Shaman",
    "Enable suggestions for Shaman.",
    function() return PrismmRotDB.classEnabled.SHAMAN end,
    function(v) PrismmRotDB.classEnabled.SHAMAN = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbMONK = AddCheck(
    "Enable Monk",
    "Enable suggestions for Monk.",
    function() return PrismmRotDB.classEnabled.MONK end,
    function(v) PrismmRotDB.classEnabled.MONK = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbDRUID = AddCheck(
    "Enable Druid",
    "Enable suggestions for Druid.",
    function() return PrismmRotDB.classEnabled.DRUID end,
    function(v) PrismmRotDB.classEnabled.DRUID = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  panel.refresh = function()
    local modeText = (PrismmRotDB.alwaysShow and "Always show overlay") or (PrismmRotDB.combatOnly and "Show in combat only") or "Always show overlay"
    if ddDisplay and UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, modeText) end
    cbLock:_set(PrismmRotDB.locked)
    cbPause:_set(PrismmRotDB.paused)
    sScale:_set(PrismmRotDB.scale)
    sAlpha:_set(PrismmRotDB.alpha)
    sLen:_set(PrismmRotDB.length)
    sHS:_set(PrismmRotDB.hsRage)
    sExec:_set(PrismmRotDB.executeHP)
    if cbWARRIOR then cbWARRIOR:_set(PrismmRotDB.classEnabled.WARRIOR) end
    if cbROGUE then cbROGUE:_set(PrismmRotDB.classEnabled.ROGUE) end
    if cbHUNTER then cbHUNTER:_set(PrismmRotDB.classEnabled.HUNTER) end
    if cbMAGE then cbMAGE:_set(PrismmRotDB.classEnabled.MAGE) end
    if cbWARLOCK then cbWARLOCK:_set(PrismmRotDB.classEnabled.WARLOCK) end
    if cbPRIEST then cbPRIEST:_set(PrismmRotDB.classEnabled.PRIEST) end
    if cbPALADIN then cbPALADIN:_set(PrismmRotDB.classEnabled.PALADIN) end
    if cbSHAMAN then cbSHAMAN:_set(PrismmRotDB.classEnabled.SHAMAN) end
    if cbMONK then cbMONK:_set(PrismmRotDB.classEnabled.MONK) end
    if cbDRUID then cbDRUID:_set(PrismmRotDB.classEnabled.DRUID) end
  end

  if InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
  else
    -- Interface options UI not yet available; panel remains created and can be shown via slash command
    panel:Hide()
  end
end

-- Slash Commands
local function split(msg)
  local t = {}
  for token in string.gmatch(msg or "", "%S+") do t[#t+1] = token end
  return t
end

function PrismmRot:OpenConfigWindow()
  local AceGUI = self:GetLibrary("AceGUI-3.0", true)
  if AceGUI then
    -- If already created and visible, bring to front
    if self.aceWindow and self.aceWindow.frame and self.aceWindow.frame:IsShown() then
      self.aceWindow:Show()
      return
    end

    local win = AceGUI:Create("Window")
    win:SetTitle("PrismmRot — Configuration")
    win:SetLayout("Fill")
    win:SetWidth(520)
    local parentHeight = (UIParent and UIParent.GetHeight) and UIParent:GetHeight() or 768
    local desiredHeight = math.min(720, parentHeight - 120)
    win:SetHeight(desiredHeight)
    win:EnableResize(true)

-- Create main container that holds a scrollable content area and a fixed footer for quick commands.
local container = AceGUI:Create("SimpleGroup")
container:SetFullWidth(true)
container:SetFullHeight(true)
container:SetLayout("Fill")
win:AddChild(container)

local topArea = AceGUI:Create("SimpleGroup")
topArea:SetFullWidth(true)
topArea:SetFullHeight(true)
topArea:SetLayout("Fill")
container:AddChild(topArea)

local bottomArea = AceGUI:Create("SimpleGroup")
bottomArea:SetFullWidth(true)
local footerHeight = 64
bottomArea:SetHeight(footerHeight)
bottomArea:SetLayout("Flow")
container:AddChild(bottomArea)

local scrollGroup = AceGUI:Create("ScrollFrame")
scrollGroup:SetFullWidth(true)
scrollGroup:SetFullHeight(true)
scrollGroup:SetLayout("List")
topArea:AddChild(scrollGroup)

    local function addCheck(label, getter, setter)
      local cb = AceGUI:Create("CheckBox")
      cb:SetLabel(label)
      cb:SetValue(getter())
      cb:SetCallback("OnValueChanged", function(_, _, val) setter(val); PrismmRot:Refresh(); PrismmRot:UpdateVisibility() end)
      cb:SetFullWidth(true)
      scrollGroup:AddChild(cb)
      return cb
    end

    local function addSlider(label, min, max, step, getter, setter)
      local s = AceGUI:Create("Slider")
      s:SetLabel(label)
      s:SetSliderValues(min, max, step)
      s:SetValue(getter())
      s:SetCallback("OnValueChanged", function(_, _, val) setter(val); PrismmRot:ApplyScaleAlpha(); PrismmRot:RebuildIcons() end)
      s:SetFullWidth(true)
      scrollGroup:AddChild(s)
      return s
    end

    -- Core controls: single dropdown for display mode (Always / Combat only)
    local displayList = { always = "Always show overlay", combat = "Show in combat only" }
    local dd = AceGUI:Create("Dropdown")
    dd:SetLabel("Display Mode")
    dd:SetList(displayList)
    dd:SetValue((PrismmRotDB.alwaysShow and "always") or (PrismmRotDB.combatOnly and "combat") or "always")
    dd:SetCallback("OnValueChanged", function(_, _, value)
      PrismmRotDB.alwaysShow = (value == "always")
      PrismmRotDB.combatOnly = (value == "combat")
      PrismmRot:Refresh()
      PrismmRot:UpdateVisibility()
    end)
    dd:SetFullWidth(true)
    scrollGroup:AddChild(dd)

    -- Tooltip helpers for AceGUI widgets: show a short explanation when a checkbox is disabled.
    local function ShowDisabledTooltipAce(widget, text)
      local owner = (widget and widget.frame) or nil
      if owner and GameTooltip then
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
      end
    end

    local function AceWidgetIsDisabled(w)
      if not w then return false end
      if type(w.IsDisabled) == "function" then
        -- AceGUI widget API
        local ok, res = pcall(function() return w:IsDisabled() end)
        if ok and res ~= nil then return res end
      end
    if w.frame and type(w.frame.IsEnabled) == "function" then
      -- fallback to underlying frame's enabled state
      local ok, en = pcall(function() return w.frame:IsEnabled() end)
      if ok and en ~= nil then return not en end
    end
      return false
    end

    -- Attach mouse-enter/leave handlers to show why the control is disabled.
    if cbCombat and cbCombat.frame then
      cbCombat.frame:SetScript("OnEnter", function()
        if AceWidgetIsDisabled(cbCombat) then
          ShowDisabledTooltipAce(cbCombat, "Disabled because 'Always show overlay' is enabled.")
        end
      end)
      cbCombat.frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    else
      -- fallback: use AceGUI callbacks when frame isn't available
      if cbCombat and cbCombat.SetCallback then
        cbCombat:SetCallback("OnEnter", function()
          if AceWidgetIsDisabled(cbCombat) then ShowDisabledTooltipAce(cbCombat, "Disabled because 'Always show overlay' is enabled.") end
        end)
        cbCombat:SetCallback("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      end
    end

    if cbAlways and cbAlways.frame then
      cbAlways.frame:SetScript("OnEnter", function()
        if AceWidgetIsDisabled(cbAlways) then
          ShowDisabledTooltipAce(cbAlways, "Disabled because 'Show in combat only' is enabled.")
        end
      end)
      cbAlways.frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    else
      if cbAlways and cbAlways.SetCallback then
        cbAlways:SetCallback("OnEnter", function()
          if AceWidgetIsDisabled(cbAlways) then ShowDisabledTooltipAce(cbAlways, "Disabled because 'Show in combat only' is enabled.") end
        end)
        cbAlways:SetCallback("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
      end
    end

    addCheck("Locked", function() return PrismmRotDB.locked end, function(v) PrismmRotDB.locked = v; PrismmRot:UpdateLockState() end)
    addCheck("Paused", function() return PrismmRotDB.paused end, function(v) PrismmRotDB.paused = v; PrismmRot:UpdateVisibility() end)

    addSlider("Scale", 0.5, 2.0, 0.01, function() return PrismmRotDB.scale end, function(v) PrismmRotDB.scale = v end)
    addSlider("Opacity", 0.2, 1.0, 0.01, function() return PrismmRotDB.alpha end, function(v) PrismmRotDB.alpha = v end)
    addSlider("Queue Length", 1, 8, 1, function() return PrismmRotDB.length end, function(v) PrismmRotDB.length = math.floor(v + 0.5); PrismmRot:RebuildIcons() end)
    addSlider("AOE Count (nameplate threshold)", 1, 8, 1, function() return PrismmRotDB.aoeCount end, function(v) PrismmRotDB.aoeCount = v end)

    -- Class toggles
    local classes = { "WARRIOR","ROGUE","HUNTER","MAGE","WARLOCK","PRIEST","PALADIN","SHAMAN","DRUID","MONK" }
    for _, cls in ipairs(classes) do
      addCheck("Enable " .. cls, function() return PrismmRotDB.classEnabled[cls] end, function(v) PrismmRotDB.classEnabled[cls] = v; PrismmRot:UpdateVisibility() end)
    end

-- Quick commands footer (fixed at bottom, outside the scrollable content)
local btnGroup = AceGUI:Create("SimpleGroup")
btnGroup:SetLayout("Flow")
btnGroup:SetFullWidth(true)
btnGroup:SetFullHeight(false)
local bLock = AceGUI:Create("Button-Prismm"); bLock:SetText("Lock"); bLock:SetWidth(110)
bLock:SetCallback("OnClick", function() PrismmRotDB.locked = true; PrismmRot:UpdateLockState() end)
btnGroup:AddChild(bLock)
local bUnlock = AceGUI:Create("Button-Prismm"); bUnlock:SetText("Unlock"); bUnlock:SetWidth(110)
bUnlock:SetCallback("OnClick", function() PrismmRotDB.locked = false; PrismmRot:UpdateLockState() end)
btnGroup:AddChild(bUnlock)
local bReset = AceGUI:Create("Button-Prismm"); bReset:SetText("Reset Settings"); bReset:SetWidth(160)
bReset:SetCallback("OnClick", function() SlashCmdList["PRISMMROT"]("reset"); win:ReleaseChildren(); win:Hide() end)
btnGroup:AddChild(bReset)
-- Attach the quick-command group to the fixed bottom area so it remains reachable.
bottomArea:AddChild(btnGroup)

    win:SetCallback("OnClose", function(widget)
      PrismmRot.aceWindow = nil
      AceGUI:Release(widget)
    end)

    PrismmRot.aceWindow = win
    return
  end

  -- Fallback: nothing to do here; openOptions will use existing CreateOptions/CreateModernConfigWindow
end

local function openOptions()
  -- Prefer the modern standalone config window (UI.lua) when available.
  if PrismmRot.OpenConfigWindow then
    PrismmRot:OpenConfigWindow()
    return
  end

  if not PrismmRot.options then
    PrismmRot:CreateOptions()
  end
  if InterfaceOptions_AddCategory and InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(PrismmRot.options)
    InterfaceOptionsFrame_OpenToCategory(PrismmRot.options)
  else
    -- Fallback: show the options panel directly if Interface Options API isn't available
    PrismmRot.options:Show()
    PrismmRot.options:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

SlashCmdList["PRISMMROT"] = function(msg)
  local args = split(msg)
  local cmd = string.lower(args[1] or "")

  -- Only bare /pr opens the config. Any other argument is ignored with a short hint.
  if cmd == "" then
    openOptions()
  else
    Print("use /pr to open config /pr <anything> does nothing")
  end
end
SLASH_PRISMMROT1 = "/pr"
SLASH_PRISMMROT2 = "/prismmrot"

-- Init
function PrismmRot:Init()
  -- No local spell ID bootstrap; rotations (names and IDs) are sourced from RotationDB.lua generated from JSON.

  -- JSON-only mode: rotations loaded from Core/Database/RotationFromJson.lua

  -- Initialize Masque support (if available) before creating UI so icons can be registered
  self:InitMasque()
  self:CreateUI()
  -- Create options only if the Interface Options API is available; otherwise defer until PLAYER_LOGIN
  if InterfaceOptions_AddCategory then
    self:CreateOptions()
  else
    local _opts_loader = CreateFrame("Frame")
    _opts_loader:RegisterEvent("PLAYER_LOGIN")
    _opts_loader:SetScript("OnEvent", function(frame)
      if InterfaceOptions_AddCategory then
        PrismmRot:CreateOptions()
      end
      frame:UnregisterEvent("PLAYER_LOGIN")
      frame:SetScript("OnEvent", nil)
    end)
  end
  self:UpdateLockState()
  self:UpdateVisibility()
  self:Refresh()

  Print("Loaded. Use /pr to configure. Drag when unlocked.")
end

-- Bootstrap on ADDON_LOADED
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name == ADDON_NAME then
    InitDB()
    PrismmRot:Init()
    loader:UnregisterEvent("ADDON_LOADED")
  end
end)

-- Masque loader: if Masque loads after PrismmRot, initialize support and register buttons.
local masqueLoader = CreateFrame("Frame")
masqueLoader:RegisterEvent("ADDON_LOADED")
masqueLoader:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name == "Masque" then
    if PrismmRot:GetLibrary("Masque", true) then
      PrismmRot:InitMasque()
      PrismmRot:RegisterMasqueButtons()
      masqueLoader:UnregisterEvent("ADDON_LOADED")
      masqueLoader:SetScript("OnEvent", nil)
    end
  end
end)

-- Fallback init on PLAYER_LOGIN to guarantee overlay creation even if ADDON_LOADED timing was missed.
local loginLoader = CreateFrame("Frame")
loginLoader:RegisterEvent("PLAYER_LOGIN")
loginLoader:SetScript("OnEvent", function()
  if not PrismmRotDB then
    -- Ensure defaults exist
    pcall(InitDB)
  end
  if not PrismmRot.frame then
    PrismmRot:Init()
  else
    PrismmRot:UpdateVisibility()
    PrismmRot:Refresh()
  end
  loginLoader:UnregisterEvent("PLAYER_LOGIN")
  loginLoader:SetScript("OnEvent", nil)
end)
