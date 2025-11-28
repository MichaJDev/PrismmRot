-- Compatibility shim: alias the old LibPrismmPlugin to the new LibPrismmUiPlugin
-- This allows other code (or third-party addons) that request "LibPrismmPlugin-1.0"
-- to receive the implementation located at "LibPrismmUiPlugin-1.0".
local LibStub = _G.LibStub
if not LibStub then return end

local OLD = "LibPrismmPlugin-1.0"
local NEW = "LibPrismmUiPlugin-1.0"

-- If the new library exists, register it under the old name in LibStub internals.
local ok, newlib = pcall(LibStub, NEW, true)
if ok and newlib then
  LibStub.libs = LibStub.libs or {}
  LibStub.minors = LibStub.minors or {}
  if not LibStub.libs[OLD] then
    LibStub.libs[OLD] = newlib
    LibStub.minors[OLD] = LibStub.minors[NEW] or 1
  end
  return
end

-- If the new library isn't available, create a benign placeholder under the old name
-- to avoid runtime errors when other code asks for it.
LibStub:NewLibrary(OLD, 1)

