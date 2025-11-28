-- PrismmRot/UI.lua
-- Modern configuration window, overlay styling, and Prismm-compatible theming for PrismmRot

local PrismmRot = _G.PrismmRot
if not PrismmRot then return end

-- Internal helper: apply the vendored UiToolKit styling (uses PrismmRot.UiToolKit)
local function ApplyPrismmStyle(frame)
  local toolkit = PrismmRot.UiToolKit
  if not toolkit then return false end

  -- Prefer toolkit.SetTemplate/CreateBackdrop for consistent visuals
  pcall(function() toolkit.SetTemplate(frame, "Transparent") end)
  if frame and frame.SetFrameStrata then frame:SetFrameStrata("DIALOG") end
  if frame and frame.SetToplevel then frame:SetToplevel(true) end

  return true
end

-- Create full-screen modal overlay that blocks interaction outside the config window.
local function CreateModalOverlay(panel)
  if panel._primmodal then return panel._primmodal end

  local overlay = CreateFrame("Frame", "PrismmRotConfigOverlay", UIParent)
  overlay:SetAllPoints(UIParent)
  overlay:EnableMouse(true)          -- block clicks to frames underneath
  overlay:SetFrameStrata("DIALOG")   -- sits on same strata as dialog; we'll adjust framelevels
  overlay:SetToplevel(true)

  -- Darken the screen behind the config window
  local tex = overlay:CreateTexture(nil, "BACKGROUND")
  tex:SetAllPoints(overlay)
  tex:SetColorTexture(0, 0, 0, 0.55)

  -- Ensure overlay is below the panel: set levels when panel is shown
  overlay:SetScript("OnShow", function()
    if panel and panel:GetFrameLevel() then
      local lvl = panel:GetFrameLevel()
      overlay:SetFrameLevel(math.max(0, lvl - 1))
    end
  end)

  overlay:Hide()
  panel._primmodal = overlay
  return overlay
end

-- Modern Config Window
function PrismmRot:CreateModernConfigWindow()
  if self.modernConfig then return end

  local panel = CreateFrame("Frame", "PrismmRotModernConfig", UIParent, "BackdropTemplate")
  panel:SetSize(480, 520)
  panel:SetPoint("CENTER")
  panel:SetFrameStrata("DIALOG")
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetClampedToScreen(true)
  panel:SetToplevel(true)

  -- Make ESC close this frame (matches Blizzard modal behavior)
  if not tContains(UISpecialFrames, panel:GetName()) then
    tinsert(UISpecialFrames, panel:GetName())
  end

  -- Create overlay that blocks outside interaction and dims background
  local overlay = CreateModalOverlay(panel)

  -- Use Prismm styling if available; otherwise fallback to a clean backdrop
  local usedE = ApplyPrismmStyle(panel)
  if not usedE then
    panel:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 16, edgeSize = 16,
      insets = { left = 8, right = 8, top = 8, bottom = 8 },
    })
    panel:SetBackdropColor(0.08, 0.08, 0.09, 0.95)
    panel:SetBackdropBorderColor(0, 0, 0, 1)
  end

  panel:SetScript("OnDragStart", function(self)
    -- Allow moving the config window regardless of the overlay lock state.
    self:StartMoving()
  end)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
  end)

  -- Create a scrollable content area so controls can't fall off the edge.
  -- The ScrollFrame uses the standard UIPanelScrollFrameTemplate to provide
  -- a vertical scrollbar when the content height exceeds the visible area.
  local scroll = CreateFrame("ScrollFrame", "PrismmRotModernConfigScroll", panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -44)
  scroll:SetPoint("BOTTOMRIGHT", -28, 60)
  scroll:SetFrameStrata(panel:GetFrameStrata())

  local content = CreateFrame("Frame", nil, scroll)
  -- Start with a small content frame; the final height will be computed after all controls are laid out.
  content:SetSize(432, 10)
  content:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
  scroll:SetScrollChild(content)

  -- Show/hide overlay alongside the panel to enforce modality
  panel:HookScript("OnShow", function(self)
    if overlay then
      overlay:Show()
      -- ensure overlay sits just under the panel
      overlay:SetFrameLevel(math.max(0, (self:GetFrameLevel() or 200) - 1))
      self:SetFrameLevel((overlay:GetFrameLevel() or 200) + 1)
    end
    if self.refresh then self.refresh() end
  end)
  panel:HookScript("OnHide", function(self)
    if overlay then overlay:Hide() end
  end)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  title:SetPoint("TOPLEFT", 16, -12)
  title:SetText("PrismmRot — Configuration")

  -- Close button: prefer using vendored toolkit close if available; otherwise normal close
  local close
  if usedE and PrismmRot.UiToolKit and PrismmRot.UiToolKit.CreateCloseButton then
    local ok, cb = pcall(PrismmRot.UiToolKit.CreateCloseButton, PrismmRot.UiToolKit, panel, 16, -8, (PrismmRot.UiToolKit.media and PrismmRot.UiToolKit.media.Textures and PrismmRot.UiToolKit.media.Textures.Close) or nil, true)
    if ok and cb then
      close = cb
      close:SetScript("OnClick", function() panel:Hide() end)
    end
  end
  if not close then
    close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetScript("OnClick", function() panel:Hide() end)
  end

  -- Layout cursor (controls are parented to `content` so they will scroll)
  local y = -12

  -- Helper to add a checkbox into the modern panel (reusing InterfaceOptions templates for labels)
  -- Parent is `content` so the checkbox will be inside the scroll area.
  local function AddCheck(label, tooltip, getter, setter)
    local name = "PrismmRotModernCB_" .. (label:gsub("%W", ""))
    local cb = CreateFrame("CheckButton", name, content, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y)
    local text = _G[name .. "Text"]
    if text then text:SetText(label) end
    cb.tooltipText = tooltip
    cb.tooltipRequirement = tooltip
    cb:SetScript("OnClick", function(self)
      setter(self:GetChecked() and true or false)
    end)
    cb._set = function(v) cb:SetChecked(v) end

    -- If vendored toolkit is available, style the checkbox with it
    if PrismmRot.UiToolKit then
      pcall(function() PrismmRot.UiToolKit.StyleButton(cb) end)
      pcall(function() PrismmRot.UiToolKit.CreateBackdrop(cb, nil, true) end)
    end

    y = y - 30
    return cb
  end

  -- Helper to add a slider into the modern panel
  -- Parent is `content` so the slider will be inside the scroll area.
  local function AddSlider(label, minV, maxV, step, getter, setter, fmt)
    local name = "PrismmRotModernSlider_" .. (label:gsub("%W", ""))
    local s = CreateFrame("Slider", name, content, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", 16, y)
    s:SetWidth(320)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    if _G[name .. "Text"] then _G[name .. "Text"]:SetText(label) end
    if _G[name .. "Low"] then _G[name .. "Low"]:SetText(tostring(minV)) end
    if _G[name .. "High"] then _G[name .. "High"]:SetText(tostring(maxV)) end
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

    -- Try to apply vendored toolkit slider styling if available
    if PrismmRot.UiToolKit and PrismmRot.UiToolKit.media then
      pcall(function()
        if s.SetThumbTexture and PrismmRot.UiToolKit.media.blankTex then
          s:SetThumbTexture(PrismmRot.UiToolKit.media.blankTex)
        end
      end)
    end

    y = y - 44
    return s
  end

  -- Core controls: single dropdown for display mode (Always / Combat only)
  local displayItems = {
    { text = "Always show overlay", value = "always" },
    { text = "Show in combat only", value = "combat" },
  }
  local ddDisplay = CreateFrame("Frame", "PrismmRotModernDisplayMode", content, "UIDropDownMenuTemplate")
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
        if UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, item.text) end
        PrismmRot:UpdateVisibility()
      end
      info.arg1 = item.value
      info.checked = ( (item.value == "always" and PrismmRotDB.alwaysShow) or (item.value == "combat" and PrismmRotDB.combatOnly) )
      UIDropDownMenu_AddButton(info)
    end
  end)
  local initText = (PrismmRotDB.alwaysShow and "Always show overlay") or (PrismmRotDB.combatOnly and "Show in combat only") or "Always show overlay"
  if UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, initText) end
  y = y - 32

  local cbLock = AddCheck("Locked", "Lock the overlay position (disable dragging).",
    function() return PrismmRotDB.locked end,
    function(v) PrismmRotDB.locked = v; PrismmRot:UpdateLockState() end
  )

  local cbPause = AddCheck("Paused", "Stop updating and hide icons while paused.",
    function() return PrismmRotDB.paused end,
    function(v) PrismmRotDB.paused = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local sScale = AddSlider("Scale", 0.5, 2.0, 0.01, function() return PrismmRotDB.scale end,
    function(v) PrismmRotDB.scale = tonumber(v) or 1; PrismmRot:ApplyScaleAlpha() end, "%.2f")

  local sAlpha = AddSlider("Opacity", 0.2, 1.0, 0.01, function() return PrismmRotDB.alpha end,
    function(v) PrismmRotDB.alpha = tonumber(v) or 1; PrismmRot:ApplyScaleAlpha() end, "%.2f")

  local sLen = AddSlider("Queue Length", 1, 8, 1, function() return PrismmRotDB.length end,
    function(v) PrismmRotDB.length = math.floor(tonumber(v) + 0.5); PrismmRot:RebuildIcons() end, "%d")

  local sHS = AddSlider("Heroic Strike Rage", 0, 100, 1, function() return PrismmRotDB.hsRage end,
    function(v) PrismmRotDB.hsRage = math.floor(tonumber(v) + 0.5) end, "%d")

  local sExec = AddSlider("Execute Phase HP%", 0, 35, 1, function() return PrismmRotDB.executeHP end,
    function(v) PrismmRotDB.executeHP = math.floor(tonumber(v) + 0.5) end, "%d")

  -- Class enablement header (parented to content so it scrolls)
  local clsTitle = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  clsTitle:SetPoint("TOPLEFT", 16, y - 6)
  clsTitle:SetText("Class Enablement")
  y = y - 28

  local cbWARRIOR = AddCheck("Enable Warrior", "Enable suggestions for Warrior.",
    function() return PrismmRotDB.classEnabled.WARRIOR end,
    function(v) PrismmRotDB.classEnabled.WARRIOR = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbROGUE = AddCheck("Enable Rogue", "Enable suggestions for Rogue.",
    function() return PrismmRotDB.classEnabled.ROGUE end,
    function(v) PrismmRotDB.classEnabled.ROGUE = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbHUNTER = AddCheck("Enable Hunter", "Enable suggestions for Hunter.",
    function() return PrismmRotDB.classEnabled.HUNTER end,
    function(v) PrismmRotDB.classEnabled.HUNTER = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbMAGE = AddCheck("Enable Mage", "Enable suggestions for Mage.",
    function() return PrismmRotDB.classEnabled.MAGE end,
    function(v) PrismmRotDB.classEnabled.MAGE = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbWARLOCK = AddCheck("Enable Warlock", "Enable suggestions for Warlock.",
    function() return PrismmRotDB.classEnabled.WARLOCK end,
    function(v) PrismmRotDB.classEnabled.WARLOCK = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbPRIEST = AddCheck("Enable Priest", "Enable suggestions for Priest.",
    function() return PrismmRotDB.classEnabled.PRIEST end,
    function(v) PrismmRotDB.classEnabled.PRIEST = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbPALADIN = AddCheck("Enable Paladin", "Enable suggestions for Paladin.",
    function() return PrismmRotDB.classEnabled.PALADIN end,
    function(v) PrismmRotDB.classEnabled.PALADIN = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )
  local cbSHAMAN = AddCheck("Enable Shaman", "Enable suggestions for Shaman.",
    function() return PrismmRotDB.classEnabled.SHAMAN end,
    function(v) PrismmRotDB.classEnabled.SHAMAN = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbMONK = AddCheck("Enable Monk", "Enable suggestions for Monk.",
    function() return PrismmRotDB.classEnabled.MONK end,
    function(v) PrismmRotDB.classEnabled.MONK = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  local cbDRUID = AddCheck("Enable Druid", "Enable suggestions for Druid.",
    function() return PrismmRotDB.classEnabled.DRUID end,
    function(v) PrismmRotDB.classEnabled.DRUID = v; PrismmRot:UpdateVisibility(); PrismmRot:Refresh() end
  )

  y = y - 10

  -- Quick Commands
  local cmdTitle = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  cmdTitle:SetPoint("TOPLEFT", 16, y - 6)
  cmdTitle:SetText("Quick Commands")
  y = y - 28

  local btnW, btnH, btnPad = 110, 24, 8

  -- Helper: style buttons to visually match Prismm when available
  local function StyleButton(btn)
    if not btn then return end
    if btn.SetTemplate then
      pcall(function() btn:SetTemplate() end)
    else
      -- fallback: apply a simple backdrop
      if not btn.SetBackdrop then
        btn:EnableMouse(true)
      else
        btn:SetBackdrop({
          bgFile = "Interface\\Buttons\\WHITE8X8",
          edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
          edgeSize = 12,
          insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        btn:SetBackdropColor(0.1, 0.1, 0.1, 1)
        btn:SetBackdropBorderColor(0.2, 0.2, 0.2, 1)
      end
    end
  end

  -- Row 1
  local btnLock = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnLock:SetSize(btnW, btnH)
  btnLock:SetPoint("TOPLEFT", 16, y)
  btnLock:SetText("Lock")
  btnLock:SetScript("OnClick", function()
    PrismmRotDB.locked = true; PrismmRot:UpdateLockState(); if panel.refresh then panel.refresh() end; print("Locked.")
  end)
  StyleButton(btnLock)

  local btnUnlock = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnUnlock:SetSize(btnW, btnH)
  btnUnlock:SetPoint("TOPLEFT", btnLock, "TOPRIGHT", btnPad, 0)
  btnUnlock:SetText("Unlock")
  btnUnlock:SetScript("OnClick", function()
    PrismmRotDB.locked = false; PrismmRot:UpdateLockState(); if panel.refresh then panel.refresh() end; print("Unlocked. Drag with Left-Click.")
  end)
  StyleButton(btnUnlock)

  local btnPause = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnPause:SetSize(btnW, btnH)
  btnPause:SetPoint("TOPLEFT", btnUnlock, "TOPRIGHT", btnPad, 0)
  btnPause:SetText("Pause")
  btnPause:SetScript("OnClick", function()
    PrismmRotDB.paused = true; PrismmRot:UpdateVisibility(); PrismmRot:Refresh(); if panel.refresh then panel.refresh() end; print("Paused.")
  end)
  StyleButton(btnPause)

  y = y - (btnH + 12)

  -- Row 2
  local btnResume = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnResume:SetSize(btnW, btnH)
  btnResume:SetPoint("TOPLEFT", 16, y)
  btnResume:SetText("Resume")
  btnResume:SetScript("OnClick", function()
    PrismmRotDB.paused = false; PrismmRot:UpdateVisibility(); PrismmRot:Refresh(); if panel.refresh then panel.refresh() end; print("Resumed.")
  end)
  StyleButton(btnResume)

  local btnReset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnReset:SetSize(btnW, btnH)
  btnReset:SetPoint("TOPLEFT", btnResume, "TOPRIGHT", btnPad, 0)
  btnReset:SetText("Reset Settings")
  btnReset:SetScript("OnClick", function()
    if SlashCmdList and SlashCmdList["PRISMMROT"] then SlashCmdList["PRISMMROT"]("reset") end
    if panel.refresh then panel.refresh() end
  end)
  StyleButton(btnReset)

  local btnIO = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
  btnIO:SetSize(btnW + 30, btnH)
  btnIO:SetPoint("TOPLEFT", btnReset, "TOPRIGHT", btnPad, 0)
  btnIO:SetText("Interface Options")
  btnIO:SetScript("OnClick", function()
    if InterfaceOptionsFrame_OpenToCategory and PrismmRot.options then
      InterfaceOptionsFrame_OpenToCategory(PrismmRot.options)
      InterfaceOptionsFrame_OpenToCategory(PrismmRot.options)
    end
    panel:Hide()
  end)
  StyleButton(btnIO)

  y = y - (btnH + 16)

  -- Commands help text (list slash commands)
  local help = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  help:SetPoint("TOPLEFT", 16, y)
  help:SetJustifyH("LEFT")
  help:SetWidth(440)
  help:SetText("Slash commands: |cFFFFFFFF/pr|r (open UI), |cFFFFFFFF/pr lock|r, |cFFFFFFFF/pr unlock|r, |cFFFFFFFF/pr pause|r, |cFFFFFFFF/pr resume|r, |cFFFFFFFF/pr scale <num>|r, |cFFFFFFFF/pr alpha <num>|r, |cFFFFFFFF/pr length <n>|r, |cFFFFFFFF/pr combatonly <on/off>|r, |cFFFFFFFF/pr hs <rage>|r, |cFFFFFFFF/pr execute <hp%>|r, |cFFFFFFFF/pr reset|r, |cFFFFFFFF/pr options|r")
  y = y - 64

  -- After laying out controls, compute a dynamic height for the scroll child so controls don't fall off the panel.
  -- Use a minimum visible height and a small padding to avoid clipping the last control.
  local visibleHeight = (panel:GetHeight() or 520) - 44 - 60
  local desiredHeight = math.max(432, -y + 40, visibleHeight)
  content:SetHeight(desiredHeight)

  -- Refresh callback to update controls from current SavedVariables
  panel.refresh = function()
    if not PrismmRotDB then return end
    local modeText = (PrismmRotDB.alwaysShow and "Always show overlay") or (PrismmRotDB.combatOnly and "Show in combat only") or "Always show overlay"
    if ddDisplay and UIDropDownMenu_SetText then UIDropDownMenu_SetText(ddDisplay, modeText) end
    cbLock._set(PrismmRotDB.locked)
    cbPause._set(PrismmRotDB.paused)
    sScale._set(PrismmRotDB.scale)
    sAlpha._set(PrismmRotDB.alpha)
    sLen._set(PrismmRotDB.length)
    sHS._set(PrismmRotDB.hsRage)
    sExec._set(PrismmRotDB.executeHP)
    if cbWARRIOR then cbWARRIOR._set(PrismmRotDB.classEnabled.WARRIOR) end
    if cbROGUE then cbROGUE._set(PrismmRotDB.classEnabled.ROGUE) end
    if cbHUNTER then cbHUNTER._set(PrismmRotDB.classEnabled.HUNTER) end
    if cbMAGE then cbMAGE._set(PrismmRotDB.classEnabled.MAGE) end
    if cbWARLOCK then cbWARLOCK._set(PrismmRotDB.classEnabled.WARLOCK) end
    if cbPRIEST then cbPRIEST._set(PrismmRotDB.classEnabled.PRIEST) end
    if cbPALADIN then cbPALADIN._set(PrismmRotDB.classEnabled.PALADIN) end
    if cbSHAMAN then cbSHAMAN._set(PrismmRotDB.classEnabled.SHAMAN) end
    if cbMONK then cbMONK._set(PrismmRotDB.classEnabled.MONK) end
    if cbDRUID then cbDRUID._set(PrismmRotDB.classEnabled.DRUID) end
  end

  panel:SetScript("OnShow", function() panel.refresh() end)

  self.modernConfig = panel
end

function PrismmRot:OpenConfigWindow()
  if not self.modernConfig then self:CreateModernConfigWindow() end
  if self.modernConfig:IsShown() then
    self.modernConfig:Hide()
  else
    self.modernConfig:Show()
    self.modernConfig:Raise()
  end
end

-- Modern overlay styling (disabled to match Hekili; remove any backdrop and per-icon highlights)
function PrismmRot:StyleOverlayFrame()
  if not self.frame then return end
  local f = self.frame

  -- Remove any previously created modern background
  if f._modernBg then
    pcall(function() f._modernBg:Hide() end)
    f._modernBg:SetParent(nil)
    f._modernBg = nil
  end

  -- Remove per-icon injected backgrounds/borders from this file and ensure icons fill their frames
  for _, b in ipairs(self.icons or {}) do
    if b._icoBg then
      pcall(function() b._icoBg:Hide() end)
    end
    if b._icoBorder then
      pcall(function() b._icoBorder:Hide() end)
    end
    b._icoBg = nil
    b._icoBorder = nil

    if b.tex then
      b.tex:ClearAllPoints()
      b.tex:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
      b.tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
      -- keep a small crop to avoid edge bleeding
      b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
  end

  f._modernStyled = true
end

-- Ensure style is reapplied whenever icons are rebuilt
if PrismmRot.RebuildIcons then
  local _orig_RebuildIcons = PrismmRot.RebuildIcons
  function PrismmRot:RebuildIcons()
    _orig_RebuildIcons(self)
    PrismmRot:StyleOverlayFrame()
  end
end

-- If the overlay frame already exists, style it immediately
if PrismmRot.frame then PrismmRot:StyleOverlayFrame() end
