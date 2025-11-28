-- PrismmRot/Core/Libraries/UiToolKit.lua
-- Minimal, vendored subset of Prismm's Toolkit used by PrismmRot to reproduce Prismm styling.
-- This is intentionally small and safe: it implements SetTemplate/CreateBackdrop/StyleButton/CreateCloseButton
-- and a media table referencing shipped game textures so PrismmRot can have an Prismm-like look without depending on Prismm.

local PrismmRot = _G.PrismmRot
if not PrismmRot then return end

local UIParent = _G.UIParent

local toolkit = {}

-- Media probing: prefer a Prismm-branded media folder but fall back to the existing Prismm_Media folder.
local MEDIA_PRISMM = "Interface\\AddOns\\PrismmRot\\Resources\\Prismm_Media\\"
local MEDIA_Prismm = "Interface\\AddOns\\PrismmRot\\Resources\\Prismm_Media\\"

local _media_probe = nil
local MEDIA_CACHE = {}

local function probe_file(path)
  if not _media_probe and UIParent and UIParent.CreateTexture then
    _media_probe = UIParent:CreateTexture(nil, "ARTWORK")
    _media_probe:SetSize(1,1)
    _media_probe:SetAlpha(0)
  end
  if not _media_probe then return false end
  _media_probe:SetTexture(nil)
  _media_probe:SetTexture(path)
  local got = _media_probe:GetTexture()
  return (got ~= nil and got ~= "")
end

local function MediaPath(filename)
  if not filename then return nil end
  if MEDIA_CACHE[filename] ~= nil then return MEDIA_CACHE[filename] end

  local p = MEDIA_PRISMM .. filename
  if probe_file(p) then MEDIA_CACHE[filename] = p; return p end

  p = MEDIA_Prismm .. filename
  if probe_file(p) then MEDIA_CACHE[filename] = p; return p end

  MEDIA_CACHE[filename] = nil
  return nil
end

local function MediaOrDefault(filename, default)
  local p = MediaPath(filename)
  if p then return p end
  return default
end

-- Defaults and resolved media paths
local DEFAULT_BLANK = "Interface\\Buttons\\WHITE8X8"
local blankTex = MediaOrDefault("White8x8.tga", DEFAULT_BLANK)
local glossTex = MediaOrDefault("NormTex.tga", blankTex)

toolkit.media = {
  blankTex = blankTex,
  glossTex = glossTex,
  normFont = "Fonts\\FRIZQT__.TTF",
  rgbvaluecolor = { 0.9137, 0.6823, 0.8470 }, -- soft Prismm-like tint (approx)
  backdropcolor = { 0.06, 0.06, 0.06 },
  bordercolor = { 0, 0, 0 },
  backdropfadecolor = { 0.06, 0.06, 0.06, 0.8 },
  Textures = {
    Close = MediaOrDefault("Close.tga", blankTex),
    ArrowUp = MediaOrDefault("ArrowUp.tga", blankTex),
    Arrow = MediaOrDefault("Arrow.tga", blankTex),
    ArrowRight = MediaOrDefault("ArrowRight.tga", blankTex),
    GlowTex = MediaOrDefault("GlowTex.tga", blankTex),
    LogoTopSmall = MediaOrDefault("LogoTopSmall.tga", blankTex),
    LogoBottomSmall = MediaOrDefault("LogoBottomSmall.tga", blankTex),
    Resize = MediaOrDefault("Resize.tga", blankTex),
    Resize2 = MediaOrDefault("Resize2.tga", blankTex),
    White8x8 = MediaOrDefault("White8x8.tga", DEFAULT_BLANK),
  },
}

-- Safe scale helper (very small subset)
local function Scale(n)
  return n -- keep 1:1, WoW handles UI scaling; change if you want to scale elements
end

-- SetTemplate: apply a simple backdrop and border to frame
local function SetTemplate(frame, template, glossTexArg, ignoreUpdates, forcePixelMode, isUnitFrameElement, isNamePlateElement, noScale)
  if not frame or not frame.SetBackdrop then
    if frame and frame.GetObjectType and frame.GetObjectType(frame) == "Button" then
      -- Buttons sometimes don't have BackdropTemplate; avoid errors
    end
  end

  local bg = toolkit.media.backdropcolor
  local border = toolkit.media.bordercolor
  local alpha = 1.0
  if template == "Transparent" then
    alpha = 0.85
  elseif template == "NoBackdrop" then
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    return
  end

  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = toolkit.media.glossTex,
      edgeFile = toolkit.media.blankTex,
      tile = true, tileSize = Scale(16), edgeSize = Scale(1),
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], alpha)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], 1)
  else
    -- fallback: create a background texture
    if not frame.__pr_backdrop then
      local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
      tex:SetAllPoints(frame)
      tex:SetTexture(toolkit.media.glossTex)
      tex:SetVertexColor(bg[1], bg[2], bg[3], alpha)
      frame.__pr_backdrop = tex
    else
      frame.__pr_backdrop:SetTexture(toolkit.media.glossTex)
      frame.__pr_backdrop:SetVertexColor(bg[1], bg[2], bg[3], alpha)
    end
  end
end

-- CreateBackdrop: convenience wrapper that creates a child frame to host the backdrop
local function CreateBackdrop(frame, template, glossTex, ignoreUpdates, forcePixelMode, isUnitFrameElement, isNamePlateElement, noScale, allPoints, frameLevel)
  if not frame then return end
  local parent = (frame.IsObjectType and frame:IsObjectType('Texture') and frame:GetParent()) or frame
  local backdrop = frame.backdrop or CreateFrame("Frame", nil, parent, "BackdropTemplate")
  frame.backdrop = backdrop
  if backdrop.SetTemplate then
    backdrop.SetTemplate = SetTemplate -- ensure method exists
  end
  SetTemplate(backdrop, template, glossTex, ignoreUpdates, forcePixelMode, isUnitFrameElement, isNamePlateElement, noScale)

  if allPoints then
    if allPoints == true then
      backdrop:SetAllPoints()
    else
      backdrop:SetAllPoints(allPoints)
    end
  else
    backdrop:SetPoint("TOPLEFT", frame, -3, 3)
    backdrop:SetPoint("BOTTOMRIGHT", frame, 3, -3)
  end

  if frameLevel then
    if frameLevel == true then
      backdrop:SetFrameLevel(parent:GetFrameLevel())
    else
      backdrop:SetFrameLevel(frameLevel)
    end
  else
    local level = parent:GetFrameLevel()
    if level and (level - 1) >= 0 then
      backdrop:SetFrameLevel(level - 1)
    else
      backdrop:SetFrameLevel(0)
    end
  end

  return backdrop
end

-- StyleButton: add hover/pushed/checked textures and ensure cooldown inset
local function StyleButton(button, noHover, noPushed, noChecked)
  if not button then return end
  if button.SetHighlightTexture and not button.__pr_hover and not noHover then
    button:SetHighlightTexture(toolkit.media.blankTex)
    local hover = button:GetHighlightTexture()
    hover:SetAllPoints()
    hover:SetBlendMode("ADD")
    hover:SetVertexColor(1,1,1,0.3)
    button.__pr_hover = hover
  end

  if button.SetPushedTexture and not button.__pr_pushed and not noPushed then
    button:SetPushedTexture(toolkit.media.blankTex)
    local pushed = button:GetPushedTexture()
    pushed:SetAllPoints()
    pushed:SetBlendMode("ADD")
    pushed:SetVertexColor(0.9,0.8,0.1,0.3)
    button.__pr_pushed = pushed
  end

  if button.SetCheckedTexture and not button.__pr_checked and not noChecked then
    button:SetCheckedTexture(toolkit.media.blankTex)
    local checked = button:GetCheckedTexture()
    checked:SetAllPoints()
    checked:SetBlendMode("ADD")
    checked:SetVertexColor(1,1,1,0.3)
    button.__pr_checked = checked
  end

  if button.cooldown and button.cooldown.SetDrawEdge then
    pcall(function() button.cooldown:SetDrawEdge(false) end)
  end
end

-- CreateCloseButton: small close button with a texture
local function CreateCloseButton(frame, size, offset, texture, backdrop)
  if frame.CloseButton then return frame.CloseButton end

  local CloseButton = CreateFrame('Button', nil, frame)
  CloseButton:SetSize(size or 16, size or 16)
  CloseButton:SetPoint('TOPRIGHT', frame, offset or -6, offset or -6)

  if backdrop then
    CreateBackdrop(CloseButton, nil, true)
  end

  local tex = CloseButton:CreateTexture(nil, 'OVERLAY')
  tex:SetAllPoints()
  tex:SetTexture(texture or toolkit.media.Textures.Close)
  CloseButton.Texture = tex

  CloseButton:SetScript('OnClick', function(btn) btn:GetParent():Hide() end)
  CloseButton:SetScript('OnEnter', function(btn) if btn.Texture then btn.Texture:SetVertexColor(unpack(toolkit.media.rgbvaluecolor)) end end)
  CloseButton:SetScript('OnLeave', function(btn) if btn.Texture then btn.Texture:SetVertexColor(1,1,1) end end)

  frame.CloseButton = CloseButton
  return CloseButton
end

-- FontTemplate: apply the toolkit font and shadow settings
local function FontTemplate(fs, font, size, style, skip)
  if not fs then return end
  font = font or toolkit.media.normFont
  fs:SetFont(font, size or 12, style or "")
  if style and style:find("OUTLINE") then
    fs:SetShadowColor(0,0,0,0.6)
    fs:SetShadowOffset(1, -1)
  else
    fs:SetShadowColor(0,0,0,0)
    fs:SetShadowOffset(0, 0)
  end
end

-- Expose toolkit on PrismmRot namespace
toolkit.SetTemplate = SetTemplate
toolkit.CreateBackdrop = CreateBackdrop
toolkit.StyleButton = StyleButton
toolkit.CreateCloseButton = CreateCloseButton
toolkit.CreateShadow = function() end -- no-op placeholder
toolkit.FontTemplate = FontTemplate

PrismmRot.UiToolKit = toolkit
PrismmRot.UiToolKit.media = toolkit.media

