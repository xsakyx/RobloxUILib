# RenLib V9.2 "Seraph"

RenLib is the single-file UI library behind the RenCore script hub. It runs on desktop, tablet and phone. It has 14 themes, a frosted glass mode, native Home and Settings tabs, a keybind manager, configs, notifications and data controls. Everything is in one file you load with `loadstring`.

```lua
local RenLib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibB%C3%AAta.lua"
))()
```

> The file name has an accent (`RenLibBêta.lua`), so the URL uses `%C3%AA`. Copy the URL as written above.

---

## Quick start

```lua
local RenLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibB%C3%AAta.lua"))()

local Window = RenLib:CreateWindow({
    Name = "My Hub",
    Subtitle = "Blox Fruits",
    Theme = "Seraph",
})

local Main = Window:CreateTab({Name = "Main", Icon = "Play"})
local Farm = Main:CreateSection({Name = "Farming", Side = "Left"})

Farm:CreateToggle({
    Name = "Auto farm",
    Flag = "AutoFarm",                       -- saved in configs
    Keybind = {Default = "F", Mode = "Toggle"},
    Callback = function(on) print("Auto farm:", on) end,
})

Farm:CreateSlider({Name = "Distance", Flag = "Distance", Min = 5, Max = 50, Default = 15, Suffix = " studs"})
```

`Showcase.lua` uses every control. Paste it into the executor to see them all.

---

## What you get without writing anything

| Native piece | What it does |
|---|---|
| **Home tab** | Opens first. Shows a greeting, the game name, live players, FPS, ping and session time. Quick actions: **Reload RenCore**, rejoin, copy server ID, keybind manager, settings. Also shows server details and tips. Turn it off with `Home = false`. |
| **Settings tab** (gear in the sidebar footer) | Four pages: **Appearance** (theme, accent, transparency, scale, font, motion), **Interface** (show/hide key, keybind manager, overlays, notification side), **Configs** (pick a config, then load, overwrite, autoload or delete it; create new ones on the right), **About** (version, executor, diagnostics, unload). |
| **Floating logo** | Appears only while the hub is hidden. Minimizing shrinks the window into it, and tapping it grows the window back. You can drag it. |
| **Watermark** | Pill showing the logo, FPS (with a colored dot), ping and the clock. You can drag it, and it sits *under* the window. |
| **Keybind manager** | Lists every bind with its mode, pin, reset and conflict warnings. |
| **Search** | `Ctrl+F` searches every control on every tab, including Settings. |

---

## Window

```lua
local Window = RenLib:CreateWindow(options)
```

| Option | Default | Notes |
|---|---|---|
| `Name` / `Title` | `"RenLib"` | Sidebar title |
| `Subtitle` | `"RenLib <version>"` | Under the title |
| `Icon` | RenCore logo | Image id. When omitted, the full-color RenCore logo is shown |
| `Theme`, `Accent`, `Font` | saved settings | Only used if the user hasn't saved their own |
| `Width`, `Height` | `800`, `540` | Clamped to the screen |
| `ToggleKey` | `"RightShift"` | Show/hide key. Users can rebind it |
| `Home` | `true` | `false` removes the native Home tab |
| `HomeName` | `"Home"` | Home tab label |
| `BeforeRelaunch` | — | Function run right before Reload RenCore unloads the hub |
| `MobileButton` | `true` | `false` disables the floating logo |
| `EnableGlobalSearch` | `true` | |
| `ShowSettings` | `true` | `false` hides the gear and the Settings tab |
| `ShowUserProfile` | `true` | Avatar card in the sidebar footer |
| `ProfileTitle`, `ProfileSubtitle`, `ProfileImage` | player info | |
| `Resizable` | `true` | Corner grip |
| `ConfirmClose` | `true` | Ask before the × unloads |
| `Folder`, `ConfigFolder` | `"RenLib"`, `"Configs"` | Workspace folders |
| `MaterialMode = "Frosted"`, `MaterialIntensity` | — | Starting transparency (0–60) |

**Methods:** `CreateTab`, `CreateTabCategory`, `CreateDashboard`, `SelectTab`, `SetVisible`, `Toggle`, `Minimize`, `SetMaximized`, `SetSize`, `Center`, `SetTitle`, `SetSubtitle`, `SetIcon`, `SetProfile`, `SetSidebarCompact`, `SetFloatingButton`, `Dialog`, `Prompt`, `Notify`, `ShowKeybindManager`, `SetSearch`, `Close`.

`Window:CreateDashboard({Cards = {...}})` adds cards to the native Home tab, so you don't get a second Home. If you give it a different `Name`, it creates a separate dashboard tab.

---

## Tabs and sections

```lua
Window:CreateTabCategory("Combat")                    -- small sidebar heading
local Tab = Window:CreateTab({Name = "Aim", Icon = "Dashboard", Description = "Shown under the title"})
Tab:SetBadge("New")                                   -- pill next to the tab name
local Section = Tab:CreateSection({Name = "Aimbot", Side = "Left", Icon = "Layers", Collapsed = false})
```

`Side` is `"Left"`, `"Right"`, `"Full"` or `"Auto"`. Windows narrower than about 590 px switch to a single column automatically. Controls created on a tab directly (`Tab:CreateToggle(...)`) go into an implicit full-width section.

Icons accept a number, `"rbxassetid://..."`, or a built-in name: `Settings`, `Search`, `Home`, `Play`, `Palette`, `Dashboard`, `Layers`, `Glass`, `Check`, `Menu`, `Bell`, `Edit`, `Restore`, `Profile`. Use `RenLib:RegisterIcon(name, id)` to add your own.

---

## Controls

Every control accepts `Name`, `Description`, `Tooltip`, `Flag` (saved in configs) and `Callback`. Every returned control has `Set`, `Get`, `SetVisible`, `SetLocked(true, reason)`, `SetLoading(true, text)`, `SetName`, `SetDescription`, `OnChanged(fn)` and `Destroy`.

| Control | Key options | Extra methods |
|---|---|---|
| `CreateButton` | `Primary`, `Confirm = "Click again..."`, `Icon` | `Fire` |
| `CreateToggle` / `CreateCheckbox` | `Default`, `Keybind = {Default, Mode}` | `Toggle`, `AddKeybind` |
| `CreateSlider` | `Min`, `Max`, `Step`, `Default`, `Suffix`, `CallbackMode = "Release"` | |
| `CreateDropdown` | `Values`, `Default`, `Multi`, `AllowNone`, `Placeholder` | `Refresh(values)` |
| `CreateInput` | `Placeholder`, `Numeric`, `MaxLength`, `Finished = false` (live) | |
| `CreateKeyPicker` | `Default` (`"F"`, `"MB2"`...), `Mode` | `GetState`, `SetMode` |
| `CreateColorPicker` | `Default` (Color3) | |
| `CreateSegmented` | `Values`, `Default` | |
| `CreateProgressBar` | `Default` (0–1), `Max` | |
| `CreateMetric` | `Value`, `Detail` | `SetValue`, `SetDetail` |
| `CreateStats` | `Items = {{Name, Value, Detail}}`, `Columns` | `Set(name, value, detail)`, `SetColor`, `Add` |
| `CreateLabel`, `CreateParagraph`, `CreateDivider`, `CreateImage` | | |
| `CreateCallout` / `CreateWarningBox` | `Type` = Info / Success / Warning / Error | |
| `CreateGroup` | collapsible container (`Collapsed`) | holds any control |
| `CreateTabbox` | `Tabs = {"A", "B"}` → `box.Tabs.A:CreateToggle(...)` | `AddTab`, `Select` |
| `CreateDependencyBox` | `Toggle = someToggle` or `Depends = {{ctrl, value}}` | shows only when met |
| `CreateList`, `CreatePlayerList` | `Items`, `Height`, `EmptyText` | `SetItems`, `Add`, `Remove`, `Clear` |
| `CreateTable` | `Columns = {{Name, Key, Mono}}`, `Rows` | `SetRows`, `AddRow` |
| `CreateLogConsole` | `MaxLines` | `Log`, `Info`, `Success`, `Warn`, `Error`, `Clear` |
| `CreateSkeleton` | `Lines` | `SetLoaded(true)` hides it when your data is ready |

Linoria-style aliases also exist (`AddToggle`, `AddSlider`, ...).

### Key chips and modes

Every key chip shows its mode in a small tag (`TGL`, `HOLD`, `TAP`, `ON`) with a caret. The tag tells the user the chip has options:

- **Click** the chip to rebind it. Backspace clears it and Esc cancels.
- **Right-click** the chip (desktop), **press and hold** it (touch), or click the tag to change the mode: Toggle, Hold, Press or Always.

---

## Configs

Configs store every control that has a `Flag`.

```lua
RenLib:SaveConfig("legit")
RenLib:LoadConfig("legit")
RenLib:SetAutoloadConfig("legit")   -- applied as controls are created next launch
RenLib:GetConfigList()
RenLib:DeleteConfig("legit")
```

Files go to `workspace/RenLib/Configs/`. If the executor has no file functions, configs live in memory for the session.

---

## Themes and look

```lua
RenLib:SetTheme("Midnight")      -- Seraph, Midnight, Obsidian, Nebula, Aurora, Sakura, Ember,
                                 -- Ocean, Crimson, Luxe, Matrix, Frost, Latte, Cloud
RenLib:SetAccent(Color3.fromRGB(255, 90, 90))   -- nil resets to the theme's accent
RenLib:SetTransparency(0.3)      -- 0 to 0.6, frosted window
RenLib:SetScale(110)             -- percent, on top of automatic device scaling
RenLib:SetFont("Gotham")
RenLib:RegisterTheme("Mine", {Background = ..., Accent = ...})
```

All appearance settings are saved to `workspace/RenLib/settings.json`.

---

## Notifications, dialogs, overlays

```lua
RenLib:Notify({Title = "Done", Content = "Farm finished", Type = "Success", Duration = 4,
    Actions = {{Name = "Again", Callback = function() end}}})

Window:Dialog({Title = "Sure?", Content = "This cannot be undone.",
    Actions = {{Name = "Cancel"}, {Name = "Delete", Danger = true, Callback = fn}}})

Window:Prompt({Title = "Rename", Placeholder = "New name", Callback = function(text) end})

RenLib:SetWatermarkVisible(true)
RenLib:SetWatermark("My Hub")                 -- rename the pill
RenLib:SetWatermark("{user} · {fps} fps")     -- or use a custom line with tokens
```

---

## Library API

| Function | |
|---|---|
| `RenLib:RelaunchRenCore(fn?)` / `ReloadRenCore` | Downloads and compiles the RenCore loader. Only if that works, it unloads RenLib and starts the loader |
| `RenLib:Rejoin()` | Rejoins the same server |
| `RenLib:Toggle()`, `SetToggleKey(key)` | Shows or hides every window |
| `RenLib:Unload()`, `OnUnload(fn)` | Removes everything: GUI, connections and keybinds |
| `RenLib:GetExecutor()`, `SetClipboard(text)` | |
| `RenLib:RegisterAddon(name, {Init, Start, Stop})` | Addons tied to the RenLib lifecycle (`AutoStart = false` to start disabled) |
| `RenLib:CreateRayfieldAdapter()` | Rayfield-shaped API for porting old scripts |
| `RenLib.Flags[flag]` | Current value of every flagged control |

Running the loadstring again unloads the previous session first, so re-executing is safe.

---

## V9.2 changes

- **Multiple scripts at once.** Opening a RenCore script no longer closes the others. The first time a window opens, RenLib asks the player whether they want this (default: yes). They can change it any time in **Settings > Interface > Scripts**, which also has **Close other scripts**. Each extra window opens slightly offset.
- New API: `RenLib:SetMultipleScripts(bool)`, `RenLib:GetOpenScripts()`, `RenLib:UnloadOtherScripts()`. Pass `AskMultipleScripts = false` to `CreateWindow` to skip the question in a given window.
- **Loaders cleaned up.** `RenCoreLoader` switches between `"Hub"` (FirstStepBêta, no key system, opens the RenCore hub) and `"Maintenance"` (a redesigned DownTimeTaker with live info and a **Check again** button). `TempFirstStep` was removed.

## V9.1 changes

- **Native Home tab** with live session stats, Reload RenCore, rejoin, copy server ID, server details and tips.
- **Settings redesign**: four pages instead of one long scroll. Configs are now "pick from a list, then act", with clear Load, Overwrite, autoload and Delete actions.
- **RenCore logo** everywhere (sidebar, floating button, watermark). It loads from `Assets/Brand/RenCore.png` and is cached locally, with a fallback that is never blank.
- **Maximize button** now draws a real maximize/restore icon. Maximized windows fit the usable screen, so nothing is cut off.
- **Floating logo** only appears while the hub is hidden. Minimizing animates the window into it and back out.
- **Watermark** redesigned, and it now renders under the window.
- **Frosted glass fixed**: the shadow fades with transparency and every layer shares the material. No more dark boxes or hard-edged gradient bands at high transparency.
- **Key chips** show a mode tag. Right-click or long-press opens their options.
- **Tab badges**: the text was invisible on most themes. That's fixed.
- **Skeleton** has a fixed layout (no more giant empty box) and `SetLoaded`.
- New `CreateStats` tile grid.

## Repository layout

| Path | |
|---|---|
| `RenLib.lua`, `RenLibBêta.lua` | The library (V9.2), identical copies |
| `Showcase.lua` | Demo of every control |
| `Loaders/RenCoreLoader` | Chooses the hub (`FirstStepBêta`) or the maintenance screen (`DownTimeTaker`); Reload RenCore runs it |
| `Assets/Brand/` | RenCore logo and thumbnail |
| `RenLibLegacy.lua`, `RenLibTesting.lua` | Older builds kept for reference |
| `docs/`, `tests/` | Notes and test scripts |

## Open source

RenCore is going open source, including its scripts and UNC-S (Unified Naming Convention for Scripts), the convention we made to help you build scripts with this UI library. We are sorting out a few last things before everything is published.
