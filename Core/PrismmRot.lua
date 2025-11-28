-- PrismmRot/Core/PrismmRot.lua
-- DEPRECATION SHIM: PrismmRot main code moved to top-level "PrismmRot.lua".
-- This shim exists only to provide a clear deprecation message if this file is
-- accidentally loaded. It will NOT override an existing global PrismmRot table.

local DEFAULT_CHAT_FRAME = _G.DEFAULT_CHAT_FRAME or { AddMessage = function() end }

if _G.PrismmRot and type(_G.PrismmRot) == "table" then
  -- The addon main table is already defined by the relocated top-level file.
  return
end

-- If this file is loaded directly, notify the user/developer and exit without
-- creating a partial or incomplete PrismmRot global that might break other code.
DEFAULT_CHAT_FRAME:AddMessage("|cFFFF0000PrismmRot DEPRECATION:|r 'Core/PrismmRot.lua' has moved to 'PrismmRot.lua'. Update the addon's .toc to load the top-level file. This shim provides no functionality.")
return
