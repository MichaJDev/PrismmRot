-- PrismmRot/Core/UI/AceConfigWithProfiles.lua
-- Tabbed AceGUI configuration window with "General" and "Profiles" tabs.
-- This file overrides PrismmRot:OpenConfigWindow when loaded after PrismmRot.lua.

local PrismmRot = _G.PrismmRot or {}
if not PrismmRot then return end

function PrismmRot:OpenConfigWindow()
  local AceGUI = PrismmRot.GetLibrary and PrismmRot:GetLibrary("AceGUI-3.0", true)
  if not AceGUI then return end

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

  -- TabGroup
  local tabGroup = AceGUI:Create("TabGroup")
  tabGroup:SetLayout("Fill")
  tabGroup:SetTabs({ { text = "General", value = "general" }, { text = "Profiles", value = "profiles" } })
  win:AddChild(tabGroup)

  local function buildGeneral(container)
    -- Clear any children then build the general settings in a scroll frame.
    container:ReleaseChildren()

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    scroll:SetFullWidth(true)
    scroll:SetFullHeight(true)
    container:AddChild(scroll)

    local function addCheck(label, getter, setter)
      local cb = AceGUI:Create("CheckBox")
      cb:SetLabel(label)
      cb:SetValue(getter())
      cb:SetCallback("OnValueChanged", function(_, _, val) setter(val); pcall(function() PrismmRot:Refresh(); PrismmRot:UpdateVisibility() end) end)
      cb:SetFullWidth(true)
      scroll:AddChild(cb)
      return cb
    end

    local function addSlider(label, min, max, step, getter, setter)
      local s = AceGUI:Create("Slider")
      s:SetLabel(label)
      s:SetSliderValues(min, max, step)
      s:SetValue(getter())
      s:SetCallback("OnValueChanged", function(_, _, val) setter(val); pcall(function() PrismmRot:ApplyScaleAlpha(); PrismmRot:RebuildIcons() end) end)
      s:SetFullWidth(true)
      scroll:AddChild(s)
      return s
    end

    -- Core controls: single dropdown for display mode (Always / Combat only)
    local displayList = { always = "Always show overlay", combat = "Show in combat only" }
    local dd = AceGUI:Create("Dropdown")
    dd:SetLabel("Display Mode")
    dd:SetList(displayList)
    dd:SetValue((PrismmRotDB.alwaysShow and "always") or (PrismmRotDB.combatOnly and "combat") or "always")
    dd:SetCallback("OnValueChanged", function(_, _, v)
      PrismmRotDB.alwaysShow = (v == "always")
      PrismmRotDB.combatOnly = (v == "combat")
      pcall(function() PrismmRot:Refresh(); PrismmRot:UpdateVisibility() end)
    end)
    dd:SetFullWidth(true)
    scroll:AddChild(dd)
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
  end

  local function buildProfiles(container)
    container:ReleaseChildren()

    local grp = AceGUI:Create("SimpleGroup")
    grp:SetFullWidth(true)
    grp:SetFullHeight(true)
    grp:SetLayout("Flow")
    container:AddChild(grp)

    -- Profile name input + Save button
    local nameEdit = AceGUI:Create("EditBox")
    nameEdit:SetLabel("Profile name")
    nameEdit:SetFullWidth(false)
    nameEdit:SetWidth(260)
    grp:AddChild(nameEdit)

    local saveBtn = AceGUI:Create("Button-Prismm")
    saveBtn:SetText("Save")
    saveBtn:SetWidth(110)
    grp:AddChild(saveBtn)

    -- Spacer
    local spacer = AceGUI:Create("Label")
    spacer:SetText(" ")
    spacer:SetFullWidth(true)
    grp:AddChild(spacer)

    -- Dropdown of profiles
    local dropdown = AceGUI:Create("Dropdown")
    dropdown:SetLabel("Saved Profiles")
    dropdown:SetFullWidth(true)
    grp:AddChild(dropdown)

    -- Load and Delete buttons
    local loadBtn = AceGUI:Create("Button-Prismm"); loadBtn:SetText("Load"); loadBtn:SetWidth(110); grp:AddChild(loadBtn)
    local deleteBtn = AceGUI:Create("Button-Prismm"); deleteBtn:SetText("Delete"); deleteBtn:SetWidth(110); grp:AddChild(deleteBtn)

    -- Helper to refresh dropdown choices from Profiles module
    local function refreshProfiles()
      if not PrismmRot.Profiles then return end
      local list = PrismmRot.Profiles:List() or {}
      local choices = {}
      for _, v in ipairs(list) do choices[v] = v end
      dropdown:SetList(choices)
      dropdown:SetValue(nil)
    end

    -- Save logic
    saveBtn:SetCallback("OnClick", function()
      local nm = nameEdit:GetText() or ""
      nm = nm:gsub("^%s+", ""):gsub("%s+$", "")
      if nm == "" then Print("Enter a profile name to save.") return end
      local ok, err = PrismmRot.Profiles:Save(nm)
      if ok then
        Print("Saved profile: " .. nm)
        nameEdit:SetText("")
        refreshProfiles()
      else
        Print("Failed saving profile: " .. tostring(err))
      end
    end)

    -- Load logic
    loadBtn:SetCallback("OnClick", function()
      local val = dropdown:GetValue()
      if not val or val == "" then Print("Select a profile to load.") return end
      local ok, err = PrismmRot.Profiles:Load(val)
      if ok then
        Print("Loaded profile: " .. val)
        refreshProfiles()
      else
        Print("Failed loading profile: " .. tostring(err))
      end
    end)

    -- Delete logic with confirmation window
    deleteBtn:SetCallback("OnClick", function()
      local val = dropdown:GetValue()
      if not val or val == "" then Print("Select a profile to delete.") return end

      local cw = AceGUI:Create("Window")
      cw:SetTitle("Confirm Delete")
      cw:SetLayout("Flow")
      cw:SetWidth(340); cw:SetHeight(120)

      local lbl = AceGUI:Create("Label")
      lbl:SetText("Delete profile '"..val.."'?")
      lbl:SetFullWidth(true)
      cw:AddChild(lbl)

      local b1 = AceGUI:Create("Button-Prismm"); b1:SetText("Delete"); b1:SetWidth(120)
      b1:SetCallback("OnClick", function()
        PrismmRot.Profiles:Delete(val)
        cw:Hide()
        refreshProfiles()
      end)
      cw:AddChild(b1)

      local b2 = AceGUI:Create("Button-Prismm"); b2:SetText("Cancel"); b2:SetWidth(120)
      b2:SetCallback("OnClick", function() cw:Hide() end)
      cw:AddChild(b2)
    end)

    -- Ensure at least a default profile exists and populate the list
    if PrismmRot.Profiles and PrismmRot.Profiles.EnsureDefault then PrismmRot.Profiles:EnsureDefault() end
    refreshProfiles()
  end

  tabGroup:SetCallback("OnGroupSelected", function(widget, event, value)
    -- TabGroup will host children directly; clear previous children and rebuild for selected tab
    widget:ReleaseChildren()
    if value == "general" then
      buildGeneral(widget)
    elseif value == "profiles" then
      if PrismmRot.Profiles and PrismmRot.Profiles.EnsureDefault then PrismmRot.Profiles:EnsureDefault() end
      buildProfiles(widget)
    end
  end)

  -- Select initial tab
  tabGroup:SelectTab("general")

  -- Close callback
  win:SetCallback("OnClose", function(widget)
    PrismmRot.aceWindow = nil
    AceGUI:Release(widget)
  end)

  PrismmRot.aceWindow = win
end
