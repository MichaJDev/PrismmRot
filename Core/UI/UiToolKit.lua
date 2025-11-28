-- PrismmRot/Core/UI/UiToolKit.lua
-- DEPRECATION SHIM: UiToolKit moved to Core/Libraries/UiToolKit.lua
-- This shim preserves compatibility for any code that may still reference the old path.
-- It aliases PrismmRot.UiToolKit to the relocated library when available, otherwise
-- supplies a lightweight placeholder to avoid nil-index errors.

local PrismmRot = _G.PrismmRot
if not PrismmRot then
  PrismmRot = {}
  _G.PrismmRot = PrismmRot
end

-- If the relocated toolkit has already been loaded, alias it here.
if PrismmRot.UiToolKit and type(PrismmRot.UiToolKit) == "table" then
  -- already set by relocated file
  return
end

-- Otherwise create a minimal placeholder table so other code can safely index it.
PrismmRot.UiToolKit = PrismmRot.UiToolKit or {}
