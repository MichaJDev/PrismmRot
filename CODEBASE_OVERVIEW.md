# PrismmRot Codebase Overview

## 1. Entry & global plumbing
- `PrismmRot.toc` wires the add-on: it loads `Core/InitGlobals.lua`, every vendored library (Ace3, LibStub, Masque, etc.), internal helpers (`Core/UI/UI.lua`, `Core/Profiles/Profiles.lua`), generated data modules, the runtime `PrismmRot.lua`, and the AceGUI accessor `Core/UI/AceConfigWithProfiles.lua`. It also declares `SavedVariables: PrismmRotDB` and locks the Classic interface version so the other modules know what APIs are available.
- `Core/InitGlobals.lua` ensures `_G.PrismmRot` exists before anything else runs, caches `LibStub` lookups via `PrismmRot:GetLibrary`, offers `PreloadLibraries`, and exposes Prismm/ElvUI skin helpers that the UI modules use.

## 2. Core runtime (`PrismmRot.lua`)

### Defaults, saved data, and priorities
- The top of `PrismmRot.lua` defines the `defaults` table (scale, queue length, combat/always-show, `aoeCount`, execute/rage thresholds, per-class toggles, debug queue, etc.), the `PrismmRotDB` bootstrapper, and built-in `priorities` plus `priorityConditions` that guard spells such as `Execute`, `HeroicStrike`, and `Eviscerate` when generated data is missing.

### Rotation data ingestion & queue assembly
- `QueueFromPriority` (`PrismmRot.lua:158`) resolves tokens or spell IDs into localized names, applies token-specific conditions, and optionally filters to spells that are currently usable.
- `LoadRotationDB` (`PrismmRot.lua:207`) merges legacy numeric exports plus the generated `PrismmRot.RotationDB` and `RotationDBNumeric` blocks so per-class priorities come from JSON wherever possible.
- `ComputeQueue` (`PrismmRot.lua:1143`) orchestrates the suggestion list: it enforces `classEnabled` and `combatOnly`, determines AoE vs single-target via hysteresis, selects spec-specific tables from `PrismmRot.RotationDBBySpec` (produced in `Core/Database/RotationFromJson.lua`), filters for readiness/range, and fills the visible queue up to `PrismmRotDB.length`.
- A proc-aware layer (starting at `PrismmRot.lua:1256`) scans `Core/Database/ProcJson/ProcDB.lua` plus the curated `ProcMap` (`Core/Database/ProcJson/ProcMap.lua`), matches active buffs, honors declared `use_spell`/`use_spellid` overrides, enforces per-spell duplicate limits, and promotes ready consumers to the front before `Refresh` renders the icons.
- Legacy `Queue<Class>` helpers still exist (for example, `QueueWarrior` and `QueueRogue`), but the JSON/spec-driven flow has priority whenever `RotationDBBySpec` provides data.

### Icon handling, keybinds, and overlay
- `ProbeAddonIcon` scans `Resources/ICONS_64` once per basename so `TrySetIconTexture` (`PrismmRot.lua:717`) can prefer addon-rendered textures, fall back to `Resources/IconsIndex.lua`, and ultimately display the game icon or a question mark with consistent texcoords.
- `GetKeybindForSpell` (around `PrismmRot.lua:900`) caches the first binding found on Prismm or Blizzard bars, formats it via `FormatKeybindShort`, and invalidates the cache whenever bindings or action slots change.
- `CreateUI` (`PrismmRot.lua:1572`) builds the overlay frame, registers WoW events (`PLAYER_REGEN_*`, `UNIT_POWER_*`, `SPELL_UPDATE_COOLDOWN`, etc.), hooks Masque via `InitMasque`/`RegisterMasqueButtons`, and drives `RebuildIcons`, `ApplyScaleAlpha`, and `UpdateLockState` so the queue stays draggable and skinned. `Refresh` updates icon textures, cooldown sweeps, out-of-range overlays, glows, and keybind labels.
- `UpdateVisibility` takes `PrismmRotDB.forceVisible`, `paused`, `alwaysShow`, `combatOnly`, and the per-class toggles into account before showing or hiding the frame.

### Configuration, slash commands, and lifecycle
- `CreateOptions` (`PrismmRot.lua:2020`) builds the classic Interface Options panel with display mode, lock/pause controls, scale/opacity/sliders, rage/execute threshold sliders, and per-class toggles; it registers via `InterfaceOptions_AddCategory`.
- `OpenConfigWindow` (`PrismmRot.lua:2267`) prefers AceGUI when it is available, opening a scrollable window that mirrors the same controls plus quick-action buttons; this method is overridden by `Core/UI/UI.lua` and `Core/UI/AceConfigWithProfiles.lua` when those modules load.
- Slash command `/pr` (`SlashCmdList["PRISMMROT"]`, `SLASH_PRISMMROT1`, `SLASH_PRISMMROT2`) opens the config window, while the loaders (`PrismmRot:Init`, the `ADDON_LOADED` frame, the Masque listener, and the `PLAYER_LOGIN` fallback around `PrismmRot.lua:2484`) guarantee that defaults, UI, and Masque hooks are initialized in the correct order.

## 3. Supporting modules
- `Core/UI/UI.lua` renders a modal, Prismm-style configuration panel (`CreateModernConfigWindow`), adds overlay styling helpers (`StyleOverlayFrame`), and keeps the overlay icons consistent with the rest of the skin.
- `Core/UI/AceConfigWithProfiles.lua` replaces `OpenConfigWindow` when AceGUI is present, building a tab group with General and Profiles tabs so the AceGUI window can host the same controls plus profile save/load/delete workflows.
- `Core/Profiles/Profiles.lua` snapshots `PrismmRotDB`, exposes `Save` (with a best-effort JSON dump under `Core/Profiles/`), `Load`, `Delete`, `Get`, and `EnsureDefault`, and triggers UI updates (scale, position, visibility) after applying a profile.

## 4. Data assets
- `Core/Database/RotationFromJson.lua` is generated from `rotations.json` and installs `PrismmRot.RotationDBBySpec` plus `PrismmRot.RotationSpellIDs`, giving the core logic spec-specific single/aoe lists and spell-ID lookups.
- `Core/Database/ProcJson/ProcDB.lua` ships a generated catalog of proc abilities (`version = "5.5.0"`), organized by class and spec, that the proc layer inspects to elevate buffed spells.
- `Core/Database/ProcJson/ProcMap.lua` provides the curated proc-to-ability mappings that `ComputeQueue` prefers before falling back to text heuristics.
- `Resources/IconsIndex.lua` maps lower-case basenames to the matching file under `Resources/ICONS_64`, letting `TrySetIconTexture` resolve addon icons quickly; the actual media assets live in `Resources/ICONS_64` plus the Prismm media folder.

## 5. Third-party libraries
- `Core/Libraries/` contains every dependency listed in the `.toc` (LibStub, Ace3 modules, LibClassicSpecs, LibDualSpec, CallbackHandler, LibSharedMedia, LibDataBroker, LibDeflate, LibTranslit, LibActionButton, LibSimpleSticky, LibPrismmUiPlugin, LibAceConfigHelper, LibAnim, LibCustomGlow, Prismm Ace3 shims, AceGUI-Prismm XML, etc.). `Core/InitGlobals.lua` preloads many of these caches so modules can request them safely.

## 6. Runtime build summary
- The `.toc` loads `InitGlobals`, the vendor libraries, helpers, generated data, `PrismmRot.lua`, and the AceGUI integration in that order. The loaders call `InitDB`, merge rotations, create the UI, set up options, and print the readiness message.
- `ComputeQueue` processes prioritized rotations, injects proc-driven duplicates, and feeds the icon bar; `Refresh` keeps cooldown/keybind/cap data current while `UpdateVisibility` toggles the frame and configuration modules allow adjusting `PrismmRotDB`, which is saved persistently and swap-able via `PrismmRot.Profiles`.
- Every data input is generated: JSON sources produce `RotationFromJson`, `ProcDB`, `ProcMap`, and `IconsIndex`, and the runtime merges them with WoW API info, Masque skinning, and Prismm-friendly styling to deliver the rotation helper overlay.
