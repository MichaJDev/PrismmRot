-- PrismmRot/Core/Profiles/Profiles.lua
-- Profiles manager for PrismmRot.
-- Saves and loads user profiles (copies of PrismmRotDB settings).
-- When possible writes a JSON file to Core/Profiles/<name>.json as a developer-friendly export.
-- Defensive: file I/O is attempted only if the environment provides io.open/os.remove.

_G.PrismmRot = _G.PrismmRot or {}
local PrismmRot = _G.PrismmRot
PrismmRot.Profiles = PrismmRot.Profiles or {}
local Profiles = PrismmRot.Profiles

local function Print(msg)
  local df = _G.DEFAULT_CHAT_FRAME or { AddMessage = function() end }
  df:AddMessage("|cFF69CCF0PrismmRot|r: " .. tostring(msg))
end

-- Keys that are considered part of a profile (shallow copy, nested tables copied by value)
local PROFILE_KEYS = {
  "locked","paused","scale","alpha","length","combatOnly","alwaysShow",
  "hsRage","executeHP","aoeCount","pos","classEnabled","debugQueue",
  "aoeRise","aoeFall","forceVisible"
}

-- Deep-copy simple tables (assumes no cycles)
local function deepcopy(src)
  if type(src) ~= "table" then return src end
  local dst = {}
  for k, v in pairs(src) do
    if type(v) == "table" then dst[k] = deepcopy(v) else dst[k] = v end
  end
  return dst
end

-- Minimal JSON encoder suitable for the profile structure we write.
-- Handles numbers, booleans, strings, nil (as null), arrays and objects.
local function escapeString(s)
  s = tostring(s)
  s = s:gsub("\\", "\\\\")
  s = s:gsub("\"", "\\\"")
  s = s:gsub("\b", "\\b")
  s = s:gsub("\f", "\\f")
  s = s:gsub("\n", "\\n")
  s = s:gsub("\r", "\\r")
  s = s:gsub("\t", "\\t")
  return s
end

local function isArray(t)
  if type(t) ~= "table" then return false end
  local i = 0
  for _ in pairs(t) do
    i = i + 1
    if t[i] == nil then return false end
  end
  return true
end

local function encodeValue(v, indent, level)
  indent = indent or "  "
  level = level or 0
  local t = type(v)
  if t == "string" then
    return '"' .. escapeString(v) .. '"'
  elseif t == "number" then
    return tostring(v)
  elseif t == "boolean" then
    return tostring(v)
  elseif t == "nil" then
    return "null"
  elseif t == "table" then
    -- distinguish array vs object
    if isArray(v) then
      local parts = {}
      for i = 1, #v do parts[#parts + 1] = encodeValue(v[i], indent, level + 1) end
      return "[ " .. table.concat(parts, ", ") .. " ]"
    else
      local parts = {}
      for k, val in pairs(v) do
        local key
        if type(k) == "string" and k:match("^[%a_][%w_]*$") then
          key = '"' .. escapeString(k) .. '"'
        else
          key = '"' .. escapeString(k) .. '"'
        end
        parts[#parts + 1] = key .. ": " .. encodeValue(val, indent, level + 1)
      end
      return "{ " .. table.concat(parts, ", ") .. " }"
    end
  else
    return "null"
  end
end

-- Ensure savedProfiles table exists in SavedVariables
function Profiles:Init()
  if type(PrismmRotDB) ~= "table" then PrismmRotDB = {} end
  if type(PrismmRotDB.savedProfiles) ~= "table" then PrismmRotDB.savedProfiles = {} end
  self._profiles = PrismmRotDB.savedProfiles
  -- runtime cache for easier iteration
  self._list = nil
  return true
end

-- Return array of profile names
function Profiles:List()
  if not self._profiles then self:Init() end
  local out = {}
  for name, _ in pairs(self._profiles or {}) do table.insert(out, name) end
  table.sort(out)
  return out
end

-- Internal: build a profile object from current PrismmRotDB by copying PROFILE_KEYS
local function buildCurrentProfile()
  local prof = {}
  for _, k in ipairs(PROFILE_KEYS) do
    local v = PrismmRotDB[k]
    if type(v) == "table" then
      prof[k] = deepcopy(v)
    else
      prof[k] = v
    end
  end
  return prof
end

-- Save current settings as profile 'name'. Overwrites existing profile with same name.
-- Attempts to write JSON to disk at Core/Profiles/<name>.json if possible.
function Profiles:Save(name)
  if not name or name == "" then
    return false, "invalid_name"
  end
  if not self._profiles then self:Init() end
  local prof = buildCurrentProfile()
  self._profiles[name] = prof

  -- Try to write JSON file for convenience (best-effort; may fail in real WoW runtime)
  local ok, err = true, nil
  if io and io.open then
    local path = "Core/Profiles"
    -- Attempt to create directory if it doesn't exist (best-effort; this may be a no-op on some runtimes).
    -- Try platform-agnostic mkdir using os.execute; ignore failures.
    pcall(function()
      if not io.open(path .. "/.touch", "w") then
        -- fallback attempt: try to create directory (Windows and *nix)
        if os.execute then
          if package.config and package.config:sub(1,1) == "\\" then
            -- Windows
            os.execute('mkdir "' .. path .. '" > NUL 2>&1')
          else
            os.execute('mkdir -p "' .. path .. '" >/dev/null 2>&1')
          end
        end
      end
    end)

    local fp, ferr = io.open(path .. "/" .. name .. ".json", "w")
    if fp then
      local json = encodeValue(prof, "  ", 0)
      fp:write(json)
      fp:close()
    else
      ok = false; err = ferr or "io_open_failed"
    end
  end

  return ok, err
end

-- Apply a profile table into PrismmRotDB (shallow keys, nested tables overwritten)
local function applyProfileToDB(profile)
  if type(profile) ~= "table" then return false, "invalid_profile" end
  for _, k in ipairs(PROFILE_KEYS) do
    if profile[k] ~= nil then
      if type(profile[k]) == "table" then
        if type(PrismmRotDB[k]) ~= "table" then PrismmRotDB[k] = {} end
        -- replace table content to match profile
        for pk, pv in pairs(profile[k]) do PrismmRotDB[k][pk] = deepcopy(pv) end
        -- remove any keys that exist in DB but not in profile to keep strict copy
        for dk, _ in pairs(PrismmRotDB[k]) do
          if profile[k][dk] == nil then PrismmRotDB[k][dk] = nil end
        end
      else
        PrismmRotDB[k] = profile[k]
      end
    end
  end
  return true
end

-- Load profile 'name' into PrismmRotDB and apply changes to runtime systems.
function Profiles:Load(name)
  if not name or name == "" then return false, "invalid_name" end
  if not self._profiles then self:Init() end
  local p = self._profiles[name]
  if not p then return false, "not_found" end

  local ok, err = applyProfileToDB(p)
  if not ok then return false, err end

  -- Trigger runtime updates
  if PrismmRot.ApplyScaleAlpha then pcall(function() PrismmRot:ApplyScaleAlpha() end) end
  if PrismmRot.RestorePosition then pcall(function() PrismmRot:RestorePosition() end) end
  if PrismmRot.RebuildIcons then pcall(function() PrismmRot:RebuildIcons() end) end
  if PrismmRot.UpdateVisibility then pcall(function() PrismmRot:UpdateVisibility() end) end
  if PrismmRot.Refresh then pcall(function() PrismmRot:Refresh() end) end

  Print("Loaded profile: " .. name)
  return true
end

-- Delete a saved profile by name (removes SavedVariables entry and attempts to delete JSON file)
function Profiles:Delete(name)
  if not name or name == "" then return false, "invalid_name" end
  if not self._profiles then self:Init() end
  if not self._profiles[name] then return false, "not_found" end
  self._profiles[name] = nil

  if os and os.remove then
    local ok, err = pcall(function()
      os.remove("Core/Profiles/" .. name .. ".json")
    end)
    -- ignore errors; deletion is best-effort
  end

  return true
end

-- Get a copy of a profile (nil if not present)
function Profiles:Get(name)
  if not name or name == "" then return nil end
  if not self._profiles then self:Init() end
  local p = self._profiles[name]
  if not p then return nil end
  return deepcopy(p)
end

-- Simple convenience: save current settings as 'default' if none exist
function Profiles:EnsureDefault()
  if not self._profiles then self:Init() end
  if next(self._profiles) == nil then
    self:Save("Default")
  end
end

-- Initialize automatically when this module is loaded
Profiles:Init()

return Profiles
