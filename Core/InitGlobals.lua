-- Ensure global PrismmRot table exists early so files loaded from the TOC
-- (like RotationDB.lua) can safely attach data at load-time before the main
-- bootstrap (PrismmRot.lua) runs.
if not _G.PrismmRot then
  _G.PrismmRot = {}
end

local PrismmRot = _G.PrismmRot

-- Library cache used by the addon to avoid repeated LibStub lookups.
PrismmRot._libs = PrismmRot._libs or {}

-- GetLibrary(name, silent)
-- Safe wrapper around LibStub that caches results on PrismmRot._libs.
-- Returns the library table or nil.
function PrismmRot:GetLibrary(name, silent)
  if not name then return nil end
  if self._libs[name] then return self._libs[name] end
  local stub = _G.LibStub
  if not stub then return nil end
  local ok, lib = pcall(stub, name, silent)
  if ok and lib then
    self._libs[name] = lib
    return lib
  end
  return nil
end

-- HasLibrary(name)
-- Convenience: returns true if the library is cached or LibStub can provide it.
function PrismmRot:HasLibrary(name)
  if not name then return false end
  if self._libs[name] then return true end
  local stub = _G.LibStub
  if not stub then return false end
  local ok, lib = pcall(stub, name, true)
  return ok and (lib ~= nil)
end

-- PreloadLibraries()
-- Best-effort caching of commonly used libraries. Safe to call when the
-- ADDON_LOADED bootstrap runs (libraries listed in the .toc will be available).
function PrismmRot:PreloadLibraries()
  local names = {
    "LibClassicSpecs-Prismm",
    "CallbackHandler-1.0",
    "LibSharedMedia-3.0",
    "LibDataBroker-1.1",
    "LibDeflate",
    "LibTranslit-1.0",
    "LibDualSpec-1.0",
    "LibActionButton-1.0",
    "LibSimpleSticky-1.0",
    "LibPrismmUiPlugin-1.0",
    "AceGUI-3.0",
    "Masque",
  }
  for _, n in ipairs(names) do
    pcall(function()
      local lib = self:GetLibrary(n, true)
      if lib then
        self._libs[n] = lib
      end
    end)
  end
end

-- Prismm soft-dependency helpers
-- These let the addon detect and use Prismm features when available
-- while remaining fully functional when Prismm is absent.

PrismmRot._elv = PrismmRot._elv or nil
PrismmRot._elv_checked = PrismmRot._elv_checked or false

-- GetElv(): cached getter for the global Prismm table (returns nil if not present)
function PrismmRot:GetElv()
  if self._elv_checked then return self._elv end
  self._elv_checked = true
  local ok, elv = pcall(function() return _G.Prismm end)
  if ok and type(elv) == "table" then
    self._elv = elv
  else
    self._elv = nil
  end
  return self._elv
end

-- GetElvModule(name): safe accessor for Prismm modules (returns nil if not available)
function PrismmRot:GetElvModule(name)
  if not name then return nil end
  local elv = self:GetElv()
  if not elv or not elv[1] then return nil end
  local ok, mod = pcall(function() return elv[1]:GetModule(name) end)
  if ok and mod then return mod end
  return nil
end

-- IsPrismmSkinningEnabled(): returns true if Prismm is present and ace3 skinning is enabled
function PrismmRot:IsPrismmSkinningEnabled()
  local elv = self:GetElv()
  if not elv or not elv[1] then return false end
  local ok, enabled = pcall(function() return elv[1].private and elv[1].private.skins and elv[1].private.skins.ace3Enable end)
  return ok and (enabled == true)
end

-- ApplyElvSkinToButton(btn): convenience wrapper to apply Prismm skin to a button if possible
function PrismmRot:ApplyElvSkinToButton(btn)
  if not btn then return false end
  local skins = self:GetElvModule("Skins")
  if skins and skins.HandleButton then
    pcall(skins.HandleButton, skins, btn)
    return true
  end
  return false
end

-- Backwards-compatibility: provide a global Print() function for legacy code that
-- uses a capitalized Print() call. Do not overwrite an existing global Print.
if not _G.Print then
  function _G.Print(msg)
    local df = _G.DEFAULT_CHAT_FRAME
    if df and df.AddMessage then
      df:AddMessage("|cFF69CCF0PrismmRot|r: " .. tostring(msg))
    else
      -- Fallback to the built-in lowercase print if chat frame unavailable
      print("|cFF69CCF0PrismmRot|r: " .. tostring(msg))
    end
  end
end
