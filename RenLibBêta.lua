--[[
    ██████╗ ███████╗███╗   ██╗██╗     ██╗██████╗
    ██╔══██╗██╔════╝████╗  ██║██║     ██║██╔══██╗
    ██████╔╝█████╗  ██╔██╗ ██║██║     ██║██████╔╝
    ██╔══██╗██╔══╝  ██║╚██╗██║██║     ██║██╔══██╗
    ██║  ██║███████╗██║ ╚████║███████╗██║██████╔╝
    ╚═╝  ╚═╝╚══════╝╚═╝  ╚═══╝╚══════╝╚═╝╚═════╝   V9.1 "Seraph"

    Single-file Roblox UI library. Desktop, tablet and phone.
    local RenLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibB%C3%AAta.lua"))()
]]

--// SERVICES ------------------------------------------------------------------
local cloneref = (type(cloneref) == "function" and cloneref) or function(o) return o end
local function Service(name)
    return cloneref(game:GetService(name))
end

local Players = Service("Players")
local UserInputService = Service("UserInputService")
local TweenService = Service("TweenService")
local RunService = Service("RunService")
local HttpService = Service("HttpService")
local GuiService = Service("GuiService")
local CoreGui = Service("CoreGui")

local LocalPlayer = Players.LocalPlayer

--// ENVIRONMENT ---------------------------------------------------------------
local Env = shared
do
    local ok, genv = pcall(function() return getgenv() end)
    if ok and type(genv) == "table" then Env = genv end
end

local SESSION_KEY = "__RenLibSession"
local SESSIONS_KEY = "__RenLibSessions"

-- Several RenCore scripts can run side by side (Settings > Interface > Scripts). The choice is
-- read before anything is built so "one at a time" users keep the old behaviour: a new script
-- replaces the previous one.
local function StoredMultipleScripts()
    local ok, raw = pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile("RenLib/settings.json") then
            return readfile("RenLib/settings.json")
        end
        return nil
    end)
    return not (ok and type(raw) == "string" and raw:find('"MultipleScripts"%s*:%s*false') ~= nil)
end

do
    local live = {}
    for _, lib in ipairs(type(Env[SESSIONS_KEY]) == "table" and Env[SESSIONS_KEY] or {}) do
        if type(lib) == "table" and not lib.Unloaded then live[#live + 1] = lib end
    end
    Env[SESSIONS_KEY] = live
    if not StoredMultipleScripts() then
        for _, lib in ipairs(table.clone(live)) do pcall(lib.Unload, lib) end
        if type(Env[SESSION_KEY]) == "table" and type(Env[SESSION_KEY].Unload) == "function" then
            pcall(Env[SESSION_KEY].Unload, Env[SESSION_KEY])
        end
    end
end

local function capture(...)
    for i = 1, select("#", ...) do
        local f = select(i, ...)
        if type(f) == "function" then return f end
    end
    return nil
end

local FS = {
    isfolder = capture(isfolder),
    makefolder = capture(makefolder),
    isfile = capture(isfile),
    readfile = capture(readfile),
    writefile = capture(writefile),
    delfile = capture(delfile),
    listfiles = capture(listfiles),
}
local GetCustomAsset = capture(getcustomasset, getsynasset)
local SetClipboard = capture(setclipboard, toclipboard, set_clipboard)
local GetHui = capture(gethui, get_hidden_gui)
local ProtectGui = capture(syn and syn.protect_gui, protectgui)
local IdentifyExecutor = capture(identifyexecutor, getexecutorname)

--// LIBRARY ROOT --------------------------------------------------------------
local Library = {
    Version = "9.2.1",
    Codename = "Seraph",
    Name = "RenLib",
    Flags = {},
    Options = {},
    Windows = {},
    Addons = {},
    AddonOrder = {},
    Unloaded = false,
    ReducedMotion = false,
    AutoScale = true,
    UserScale = 1,
    Scale = 1,
    Transparency = 0,
    ThemeName = "Seraph",
    AccentOverride = nil,
    FontName = "Builder Sans",
    FontFamily = "rbxasset://fonts/families/BuilderSans.json",
    ToggleKey = "RightShift",
    Folder = "RenLib",
    NotifySide = "Right",
    PendingAutoload = {},
    OnUnloadCallbacks = {},
    MultipleScripts = true,
    MultipleScriptsAsked = false,
}
Env[SESSION_KEY] = Library
table.insert(Env[SESSIONS_KEY], Library)
Library.StackIndex = #Env[SESSIONS_KEY] - 1

Library.IsTouch = UserInputService.TouchEnabled
Library.TouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

Library.Icons = {
    Settings = "rbxassetid://6031280882",
    Search = "rbxassetid://6031154871",
    Close = "rbxassetid://6031094678",
    Minimize = "rbxassetid://6026568240",
    ChevronDown = "rbxassetid://6034818372",
    ChevronRight = "rbxassetid://6034818365",
    Home = "rbxassetid://9080449299",
    Profile = "rbxassetid://6022668898",
    Play = "rbxassetid://6026663699",
    Palette = "rbxassetid://6034316009",
    Restore = "rbxassetid://6031260800",
    Dashboard = "rbxassetid://6034287594",
    Layers = "rbxassetid://6034328955",
    Glass = "rbxassetid://6034925618",
    Check = "rbxassetid://6031094667",
    Menu = "rbxassetid://6031091002",
    Bell = "rbxassetid://6034304908",
    Edit = "rbxassetid://6031068426",
    Brand = "rbxassetid://84928996923191",
}

--// CONNECTIONS ---------------------------------------------------------------
local Connections = {}
local function Connect(signal, fn)
    local c = signal:Connect(fn)
    Connections[#Connections + 1] = c
    return c
end

--// HELPERS -------------------------------------------------------------------
local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return end
    local args = table.pack(...)
    task.spawn(function()
        local ok, err = pcall(fn, table.unpack(args, 1, args.n))
        if not ok then
            warn("[RenLib] Callback error: " .. tostring(err))
            if not Library.Unloaded and Library.Notify then
                Library:Notify({Title = "Callback error", Content = tostring(err), Type = "Error", Duration = 6})
            end
        end
    end)
end

local function Clamp(n, a, b)
    if n < a then return a end
    if n > b then return b end
    return n
end

local function RoundTo(n, step)
    if not step or step <= 0 then return n end
    return math.floor(n / step + 0.5) * step
end

local function DecimalsOf(step)
    local s = tostring(step)
    local dot = string.find(s, ".", 1, true)
    if not dot then return 0 end
    return #s - dot
end

local function FormatNumber(n, decimals)
    if decimals and decimals > 0 then
        return string.format("%." .. decimals .. "f", n)
    end
    return tostring(math.floor(n + 0.5))
end

local function ImageId(v)
    if v == nil or v == false or v == 0 or v == "0" or v == "" then return nil end
    if type(v) == "number" then return "rbxassetid://" .. tostring(v) end
    if type(v) == "string" then
        if Library.Icons[v] then return Library.Icons[v] end
        if string.match(v, "^%d+$") then return "rbxassetid://" .. v end
        return v
    end
    return nil
end

local function Lighten(c, amount)
    return c:Lerp(Color3.new(1, 1, 1), amount)
end

local function Darken(c, amount)
    return c:Lerp(Color3.new(0, 0, 0), amount)
end

local function Luminance(c)
    return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

local function ShallowCopy(t)
    local r = {}
    for k, v in pairs(t) do r[k] = v end
    return r
end

-- The usable area is the ScreenGui itself (it already excludes the Roblox top bar inset);
-- the camera viewport is only a fallback before the ScreenGui exists.
local GuiRoot = nil
local function Viewport()
    if GuiRoot then
        local size = GuiRoot.AbsoluteSize
        if size.X > 0 and size.Y > 0 then return size end
    end
    local cam = workspace.CurrentCamera
    return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local function V2(p)
    return Vector2.new(p.X, p.Y)
end

local function IsPress(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch
end

local function IsMove(input)
    local t = input.UserInputType
    return t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch
end

local function MouseLocation()
    local m = UserInputService:GetMouseLocation()
    local inset = GuiService:GetGuiInset()
    return Vector2.new(m.X - inset.X, m.Y - inset.Y)
end

--// THEMES --------------------------------------------------------------------
local H = Color3.fromHex
local DefaultTokens = {
    Background = H("#0b0c12"), Sidebar = H("#10111a"), Panel = H("#13141e"),
    Element = H("#191a26"), ElementHover = H("#20212f"), Field = H("#0e0f17"),
    Stroke = H("#2a2c3d"), StrokeSoft = H("#1d1f2c"),
    Text = H("#f2f3f8"), SubText = H("#9a9cb3"), Muted = H("#5f6178"),
    Accent = H("#8b5cf6"), Accent2 = H("#22d3ee"), AccentText = H("#ffffff"),
    Success = H("#22c55e"), Warning = H("#f59e0b"), Error = H("#ef4444"), Info = H("#3b82f6"),
    Shadow = H("#000000"),
}

local function MakeTheme(t)
    local theme = ShallowCopy(DefaultTokens)
    for k, v in pairs(t) do theme[k] = v end
    return theme
end

Library.Themes = {
    Seraph = MakeTheme({}),
    Midnight = MakeTheme({
        Background = H("#0a0f1a"), Sidebar = H("#0e1422"), Panel = H("#111827"), Element = H("#172033"),
        ElementHover = H("#1e293b"), Field = H("#0b1220"), Stroke = H("#26324a"), StrokeSoft = H("#1a2336"),
        Text = H("#e8edf7"), SubText = H("#94a3b8"), Muted = H("#5b6b86"), Accent = H("#3b82f6"), Accent2 = H("#60a5fa"),
    }),
    Obsidian = MakeTheme({
        Background = H("#09090b"), Sidebar = H("#0f0f12"), Panel = H("#121215"), Element = H("#18181b"),
        ElementHover = H("#222226"), Field = H("#0c0c0e"), Stroke = H("#2e2e33"), StrokeSoft = H("#1f1f23"),
        Text = H("#fafafa"), SubText = H("#a1a1aa"), Muted = H("#63636b"), Accent = H("#fafafa"), Accent2 = H("#a1a1aa"),
        AccentText = H("#09090b"),
    }),
    Nebula = MakeTheme({
        Background = H("#0f0a17"), Sidebar = H("#150d20"), Panel = H("#1a1127"), Element = H("#221632"),
        ElementHover = H("#2b1c3f"), Field = H("#120c1c"), Stroke = H("#3a2754"), StrokeSoft = H("#261a38"),
        Text = H("#f5f0ff"), SubText = H("#b3a3cc"), Muted = H("#725f8f"), Accent = H("#d946ef"), Accent2 = H("#8b5cf6"),
    }),
    Aurora = MakeTheme({
        Background = H("#07110f"), Sidebar = H("#0b1715"), Panel = H("#0e1c19"), Element = H("#132522"),
        ElementHover = H("#19302c"), Field = H("#091412"), Stroke = H("#22413b"), StrokeSoft = H("#17302b"),
        Text = H("#ecfdf5"), SubText = H("#9ccbbd"), Muted = H("#5b8a7d"), Accent = H("#10b981"), Accent2 = H("#22d3ee"),
    }),
    Sakura = MakeTheme({
        Background = H("#140b10"), Sidebar = H("#1a0f15"), Panel = H("#1f121a"), Element = H("#281722"),
        ElementHover = H("#331d2b"), Field = H("#170d13"), Stroke = H("#4a2a3c"), StrokeSoft = H("#321c29"),
        Text = H("#fff1f6"), SubText = H("#d4a5b9"), Muted = H("#8f6478"), Accent = H("#f472b6"), Accent2 = H("#fb7185"),
    }),
    Ember = MakeTheme({
        Background = H("#120b08"), Sidebar = H("#180f0b"), Panel = H("#1d120d"), Element = H("#261811"),
        ElementHover = H("#311f16"), Field = H("#150d09"), Stroke = H("#47301f"), StrokeSoft = H("#301f15"),
        Text = H("#fff5ed"), SubText = H("#d1ab90"), Muted = H("#8a6a55"), Accent = H("#f97316"), Accent2 = H("#ef4444"),
    }),
    Ocean = MakeTheme({
        Background = H("#06101a"), Sidebar = H("#091624"), Panel = H("#0c1b2c"), Element = H("#102438"),
        ElementHover = H("#152d45"), Field = H("#08131f"), Stroke = H("#1f3d5c"), StrokeSoft = H("#152b42"),
        Text = H("#eaf6ff"), SubText = H("#93b4cf"), Muted = H("#56758f"), Accent = H("#0ea5e9"), Accent2 = H("#2dd4bf"),
    }),
    Crimson = MakeTheme({
        Background = H("#110809"), Sidebar = H("#170b0d"), Panel = H("#1c0d10"), Element = H("#251216"),
        ElementHover = H("#30171c"), Field = H("#140a0c"), Stroke = H("#4a1f27"), StrokeSoft = H("#2f151a"),
        Text = H("#fff0f1"), SubText = H("#d19ca3"), Muted = H("#8a5a61"), Accent = H("#e11d48"), Accent2 = H("#f43f5e"),
    }),
    Luxe = MakeTheme({
        Background = H("#0c0b08"), Sidebar = H("#12100b"), Panel = H("#16130d"), Element = H("#1e1a11"),
        ElementHover = H("#272116"), Field = H("#0f0d09"), Stroke = H("#3d3420"), StrokeSoft = H("#282216"),
        Text = H("#fbf6e9"), SubText = H("#c9b98f"), Muted = H("#85785a"), Accent = H("#eab308"), Accent2 = H("#f59e0b"),
        AccentText = H("#1a1400"),
    }),
    Matrix = MakeTheme({
        Background = H("#050a06"), Sidebar = H("#08100a"), Panel = H("#0a140c"), Element = H("#0e1b11"),
        ElementHover = H("#132417"), Field = H("#060c07"), Stroke = H("#1c3a22"), StrokeSoft = H("#132a18"),
        Text = H("#dcfce7"), SubText = H("#86c79a"), Muted = H("#4f7d5c"), Accent = H("#22c55e"), Accent2 = H("#84cc16"),
        AccentText = H("#03140a"),
    }),
    Frost = MakeTheme({
        Background = H("#f4f6fb"), Sidebar = H("#eceff7"), Panel = H("#ffffff"), Element = H("#f3f5fa"),
        ElementHover = H("#e8ebf4"), Field = H("#eef1f7"), Stroke = H("#d5dae6"), StrokeSoft = H("#e3e7f0"),
        Text = H("#111827"), SubText = H("#4b5563"), Muted = H("#9aa3b2"), Accent = H("#4f46e5"), Accent2 = H("#06b6d4"),
        Shadow = H("#7080a0"),
    }),
    Latte = MakeTheme({
        Background = H("#f6f1ea"), Sidebar = H("#efe7dc"), Panel = H("#fffaf3"), Element = H("#f4ece1"),
        ElementHover = H("#ebe1d3"), Field = H("#efe6da"), Stroke = H("#dccdb9"), StrokeSoft = H("#e8dccc"),
        Text = H("#3b2a1e"), SubText = H("#6f5848"), Muted = H("#a89483"), Accent = H("#b45309"), Accent2 = H("#d97706"),
        Shadow = H("#8a7055"),
    }),
    Cloud = MakeTheme({
        Background = H("#fafafa"), Sidebar = H("#f4f4f5"), Panel = H("#ffffff"), Element = H("#f4f4f5"),
        ElementHover = H("#e9e9ec"), Field = H("#f0f0f2"), Stroke = H("#dcdce0"), StrokeSoft = H("#e7e7ea"),
        Text = H("#18181b"), SubText = H("#52525b"), Muted = H("#a1a1aa"), Accent = H("#18181b"), Accent2 = H("#52525b"),
        Shadow = H("#808088"),
    }),
}
Library.ThemeOrder = {"Seraph", "Midnight", "Obsidian", "Nebula", "Aurora", "Sakura", "Ember", "Ocean", "Crimson", "Luxe", "Matrix", "Frost", "Latte", "Cloud"}
Library.ThemePresets = Library.Themes

-- Legacy V7 token names map onto V9 tokens.
local LegacyTokens = {
    Main = "Background", Secondary = "Sidebar", Surface = "Panel", SurfaceAlt = "Element",
    Divider = "StrokeSoft", Hover = "ElementHover", Click = "ElementHover", Accent3 = "Accent2", Warn = "Warning",
}

Library.Fonts = {
    ["Builder Sans"] = "rbxasset://fonts/families/BuilderSans.json",
    ["Gotham"] = "rbxasset://fonts/families/GothamSSm.json",
    ["Montserrat"] = "rbxasset://fonts/families/Montserrat.json",
    ["Nunito"] = "rbxasset://fonts/families/Nunito.json",
    ["Ubuntu"] = "rbxasset://fonts/families/Ubuntu.json",
    ["Roboto"] = "rbxasset://fonts/families/Roboto.json",
    ["Titillium"] = "rbxasset://fonts/families/TitilliumWeb.json",
    ["Michroma"] = "rbxasset://fonts/families/Michroma.json",
}
Library.FontOrder = {"Builder Sans", "Gotham", "Montserrat", "Nunito", "Ubuntu", "Roboto", "Titillium", "Michroma"}
local MONO_FONT = "rbxasset://fonts/families/RobotoMono.json"

local Theme = ShallowCopy(DefaultTokens)
Library.Theme = Theme

--// INSTANCE FACTORY + THEME BINDING -------------------------------------------
local ThemeRegistry = {}
local FontRegistry = {}
local ScaleRegistry = {}

local function ResolveToken(token)
    if type(token) == "function" then return token(Theme) end
    return Theme[token]
end

local function Bind(inst, prop, token)
    ThemeRegistry[#ThemeRegistry + 1] = {inst, prop, token}
    local ok, v = pcall(ResolveToken, token)
    if ok and v ~= nil then inst[prop] = v end
end

-- Material layering. Every layer gets a share of the window transparency so stacked
-- surfaces never turn into a dark box: main 100%, sidebar 85%, cards 70%, rows 50%.
local function SurfaceAlpha() return Library.Transparency * 0.5 end
local function SidebarAlpha() return Library.Transparency * 0.85 end
local function CardAlpha() return Library.Transparency * 0.7 end

local function GetFont(weight, mono)
    return Font.new(mono and MONO_FONT or Library.FontFamily, weight or Enum.FontWeight.Regular)
end

local WEIGHTS = {
    Regular = Enum.FontWeight.Regular, Medium = Enum.FontWeight.Medium,
    SemiBold = Enum.FontWeight.SemiBold, Bold = Enum.FontWeight.Bold, Heavy = Enum.FontWeight.Heavy,
}

local function New(class, props, children)
    local inst = Instance.new(class)
    if inst:IsA("GuiObject") then
        inst.BorderSizePixel = 0
    end
    if inst:IsA("GuiButton") then
        inst.AutoButtonColor = false
    end
    if class == "TextButton" or class == "TextLabel" or class == "TextBox" then
        inst.Text = ""
        inst.RichText = false
    end
    local parent, weight, mono, theme
    if props then
        for k, v in pairs(props) do
            if k == "Parent" then
                parent = v
            elseif k == "Theme" then
                theme = v
            elseif k == "Weight" then
                weight = v
            elseif k == "Mono" then
                mono = v
            else
                inst[k] = v
            end
        end
    end
    if theme then
        -- Element / Field surfaces follow the window material so a translucent window
        -- reads as one frosted sheet instead of opaque slabs floating on glass.
        local bg = theme.BackgroundColor3
        if (bg == "Element" or bg == "Field") and theme.BackgroundTransparency == nil and props.BackgroundTransparency == nil then
            theme.BackgroundTransparency = SurfaceAlpha
        end
        for p, t in pairs(theme) do Bind(inst, p, t) end
    end
    if weight or mono then
        local w = WEIGHTS[weight or "Regular"] or Enum.FontWeight.Regular
        FontRegistry[#FontRegistry + 1] = {inst, w, mono}
        inst.FontFace = GetFont(w, mono)
    end
    if children then
        for _, child in ipairs(children) do child.Parent = inst end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function Corner(radius, parent)
    return New("UICorner", {CornerRadius = (type(radius) == "number" and UDim.new(0, radius)) or radius, Parent = parent})
end

local function Stroke(token, parent, thickness, transparency)
    return New("UIStroke", {
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        Theme = {Color = token},
        Parent = parent,
    })
end

local function Padding(parent, t, r, b, l)
    return New("UIPadding", {
        PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or t or 0),
        PaddingBottom = UDim.new(0, b or t or 0), PaddingLeft = UDim.new(0, l or r or t or 0),
        Parent = parent,
    })
end

local function List(parent, padding, direction, halign, valign)
    return New("UIListLayout", {
        Padding = UDim.new(0, padding or 0),
        FillDirection = direction or Enum.FillDirection.Vertical,
        HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
        VerticalAlignment = valign or Enum.VerticalAlignment.Top,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = parent,
    })
end

local function AccentGradient(parent, rotation)
    return New("UIGradient", {
        Rotation = rotation or 0,
        Theme = {Color = function(t) return ColorSequence.new(t.Accent, t.Accent2) end},
        Parent = parent,
    })
end

local function Label(props)
    props.BackgroundTransparency = 1
    if props.TextXAlignment == nil then props.TextXAlignment = Enum.TextXAlignment.Left end
    if props.Weight == nil and not props.Mono then props.Weight = "Medium" end
    if props.TextSize == nil then props.TextSize = 14 end
    if props.Theme == nil then props.Theme = {TextColor3 = "Text"} end
    if props.TextTruncate == nil and not props.TextWrapped then props.TextTruncate = Enum.TextTruncate.AtEnd end
    return New("TextLabel", props)
end

local function Hitbox(parent, z)
    return New("TextButton", {
        Name = "Hitbox", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
        ZIndex = z or 5, Parent = parent,
    })
end

local function ScaleObject(parent)
    local s = New("UIScale", {Scale = Library.Scale, Parent = parent})
    ScaleRegistry[#ScaleRegistry + 1] = s
    return s
end

local function Tween(inst, props, time, style, direction)
    if Library.ReducedMotion or time == 0 then
        for k, v in pairs(props) do inst[k] = v end
        return nil
    end
    local tw = TweenService:Create(inst, TweenInfo.new(time or 0.22, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function RefreshTheme(animate)
    local alive = {}
    for _, entry in ipairs(ThemeRegistry) do
        local inst = entry[1]
        if inst.Parent ~= nil then
            alive[#alive + 1] = entry
            local ok, v = pcall(ResolveToken, entry[3])
            if ok and v ~= nil then
                if animate and typeof(v) == "Color3" and not Library.ReducedMotion then
                    TweenService:Create(inst, TweenInfo.new(0.35, Enum.EasingStyle.Quint), {[entry[2]] = v}):Play()
                else
                    pcall(function() inst[entry[2]] = v end)
                end
            end
        end
    end
    ThemeRegistry = alive
    Library.ThemeEntries = #alive
end

local function RefreshFonts()
    local alive = {}
    for _, entry in ipairs(FontRegistry) do
        if entry[1].Parent ~= nil then
            alive[#alive + 1] = entry
            entry[1].FontFace = GetFont(entry[2], entry[3])
        end
    end
    FontRegistry = alive
end

local function ComputeScale()
    local auto = 1
    if Library.AutoScale then
        local vp = Viewport()
        auto = Clamp(math.min(vp.X / 820, vp.Y / 560), 0.6, 1)
    end
    return Clamp(auto * Library.UserScale, 0.4, 2)
end

local function ApplyScale()
    Library.Scale = ComputeScale()
    local alive = {}
    for _, s in ipairs(ScaleRegistry) do
        if s.Parent ~= nil then
            alive[#alive + 1] = s
            s.Scale = Library.Scale
        end
    end
    ScaleRegistry = alive
    for _, w in ipairs(Library.Windows) do
        if w._onViewport and w.Host and w.Host.Parent then w:_onViewport() end
    end
end
Library.Scale = ComputeScale()

--// SCREEN GUI ----------------------------------------------------------------
local ScreenGui = New("ScreenGui", {
    Name = string.sub(HttpService:GenerateGUID(false), 1, 12),
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 9999,
    IgnoreGuiInset = false,
})
do
    local parented = false
    if GetHui then
        parented = pcall(function() ScreenGui.Parent = GetHui() end)
    end
    if not parented and ProtectGui then
        pcall(ProtectGui, ScreenGui)
    end
    if not parented then
        parented = pcall(function() ScreenGui.Parent = CoreGui end)
    end
    if not parented then
        ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end
Library.ScreenGui = ScreenGui
GuiRoot = ScreenGui

--// POINTER DISPATCH (one global listener for every drag in the library) ------
local ActiveDrag = nil
local PointerListeners = {}

local function BeginDrag(onMove, onEnd)
    ActiveDrag = {Move = onMove, End = onEnd}
end

Connect(UserInputService.InputChanged, function(input)
    if not IsMove(input) then return end
    local p = V2(input.Position)
    if ActiveDrag and ActiveDrag.Move then
        ActiveDrag.Move(p)
    end
    for _, fn in pairs(PointerListeners) do fn(p) end
end)

--// TOOLTIP -------------------------------------------------------------------
local Tooltip = {}
do
    local frame = New("Frame", {
        Name = "Tooltip", Visible = false, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0),
        ZIndex = 200, Theme = {BackgroundColor3 = "Panel"}, Parent = ScreenGui,
    })
    Corner(7, frame)
    Stroke("Stroke", frame)
    Padding(frame, 6, 9, 6, 9)
    ScaleObject(frame)
    local text = Label({
        AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextWrapped = true, TextSize = 13,
        Weight = "Regular", ZIndex = 201, Theme = {TextColor3 = "SubText"}, Parent = frame,
    })
    New("UISizeConstraint", {MaxSize = Vector2.new(260, 4000), Parent = text})
    Tooltip.Frame = frame
    Tooltip.Text = text
    Tooltip.Token = 0

    local function place(p)
        local vp = Viewport()
        local size = frame.AbsoluteSize
        local x = Clamp(p.X + 14, 4, vp.X - size.X - 4)
        local y = p.Y + 20
        if y + size.Y > vp.Y - 4 then y = p.Y - size.Y - 10 end
        frame.Position = UDim2.fromOffset(x, y)
    end

    function Tooltip:Show(content)
        self.Token = self.Token + 1
        local token = self.Token
        task.delay(0.35, function()
            if token ~= self.Token or Library.Unloaded then return end
            text.Text = content
            frame.Visible = true
            place(MouseLocation())
            PointerListeners.Tooltip = place
        end)
    end

    function Tooltip:Hide()
        self.Token = self.Token + 1
        frame.Visible = false
        PointerListeners.Tooltip = nil
    end

    function Tooltip:Attach(target, getText)
        local holdToken = 0
        target.MouseEnter:Connect(function()
            local t = getText()
            if t and t ~= "" and not Library.TouchOnly then Tooltip:Show(t) end
        end)
        target.MouseLeave:Connect(function()
            Tooltip:Hide()
        end)
        target.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch then
                holdToken = holdToken + 1
                local my = holdToken
                task.delay(0.5, function()
                    local t = getText()
                    if my == holdToken and t and t ~= "" then
                        text.Text = t
                        frame.Visible = true
                        place(V2(input.Position))
                        task.delay(2.5, function()
                            if my == holdToken then Tooltip:Hide() end
                        end)
                    end
                end)
            end
        end)
        target.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch then holdToken = holdToken + 1 end
        end)
    end
end
Library.Tooltip = Tooltip

--// SPINNER ------------------------------------------------------------------
local function Spinner(parent, size, z)
    local ring = New("Frame", {
        Name = "Spinner", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size or 18, size or 18), ZIndex = z or 10, Parent = parent,
    })
    Corner(UDim.new(1, 0), ring)
    local stroke = Stroke("Accent", ring, 2)
    New("UIGradient", {
        Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1)}),
        Parent = stroke,
    })
    local tw = TweenService:Create(ring, TweenInfo.new(0.8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), {Rotation = 360})
    tw:Play()
    ring.Destroying:Connect(function() tw:Cancel() end)
    return ring
end

--// SMALL BUILDING BLOCKS -------------------------------------------------------
local function HoverColor(target, normal, hover)
    target.MouseEnter:Connect(function()
        Tween(target, {BackgroundColor3 = Theme[hover]}, 0.15)
    end)
    target.MouseLeave:Connect(function()
        Tween(target, {BackgroundColor3 = Theme[normal]}, 0.2)
    end)
end

-- Pill / chip button used by dialogs, notifications, managers and settings.
local function ActionButton(props)
    local primary = props.Primary
    local danger = props.Danger
    local b = New("TextButton", {
        Name = props.Name or "Action",
        Size = props.Size or UDim2.fromOffset(0, props.Height or 30),
        AutomaticSize = props.Size and Enum.AutomaticSize.None or Enum.AutomaticSize.X,
        Position = props.Position, AnchorPoint = props.AnchorPoint, LayoutOrder = props.LayoutOrder,
        ZIndex = props.ZIndex or 1,
        BackgroundColor3 = Color3.new(1, 1, 1),
        Theme = (not primary) and {BackgroundColor3 = danger and "Error" or "Element"} or nil,
        BackgroundTransparency = danger and 0.82 or 0,
        Parent = props.Parent,
    })
    Corner(7, b)
    if primary then
        AccentGradient(b, 0)
    else
        Stroke(danger and "Error" or "Stroke", b, 1, danger and 0.5 or 0)
    end
    Padding(b, 0, 12, 0, 12)
    local label = Label({
        Text = props.Text or "Button", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
        TextXAlignment = Enum.TextXAlignment.Center, Weight = "SemiBold", TextSize = props.TextSize or 13,
        ZIndex = (props.ZIndex or 1) + 1, TextTruncate = Enum.TextTruncate.None,
        Theme = {TextColor3 = primary and "AccentText" or (danger and "Error" or "Text")}, Parent = b,
    })
    if props.Size then label.Size = UDim2.fromScale(1, 1); label.AutomaticSize = Enum.AutomaticSize.None end
    if primary or danger then
        local base = b.BackgroundTransparency
        b.MouseEnter:Connect(function() Tween(b, {BackgroundTransparency = math.max(base - 0.12, 0)}, 0.15) end)
        b.MouseLeave:Connect(function() Tween(b, {BackgroundTransparency = base}, 0.2) end)
    else
        HoverColor(b, "Element", "ElementHover")
    end
    if props.Callback then
        b.MouseButton1Click:Connect(function() SafeCall(props.Callback) end)
    end
    return b, label
end

--// STORAGE -----------------------------------------------------------------------
local Storage = {Memory = Env.__RenLibMemory or {}}
Env.__RenLibMemory = Storage.Memory
Storage.Persistent = (FS.writefile and FS.readfile and FS.isfile) and true or false

local function EnsureFolder(path)
    if not (FS.isfolder and FS.makefolder) then return end
    local acc = ""
    for part in string.gmatch(path, "[^/]+") do
        acc = (acc == "") and part or (acc .. "/" .. part)
        local ok, exists = pcall(FS.isfolder, acc)
        if not (ok and exists) then pcall(FS.makefolder, acc) end
    end
end

function Storage:Write(path, content)
    if self.Persistent then
        local dir = string.match(path, "^(.*)/[^/]+$")
        if dir then EnsureFolder(dir) end
        if pcall(FS.writefile, path, content) then return true end
        self.Persistent = false
    end
    self.Memory[path] = content
    return true
end

function Storage:Read(path)
    if self.Persistent then
        local okE, exists = pcall(FS.isfile, path)
        if okE and exists then
            local ok, data = pcall(FS.readfile, path)
            if ok then return data end
        end
    end
    return self.Memory[path]
end

function Storage:Delete(path)
    self.Memory[path] = nil
    if self.Persistent and FS.delfile then pcall(FS.delfile, path) end
end

function Storage:List(dir, ext)
    local out, seen = {}, {}
    local pattern = "([^/\\]+)%" .. ext .. "$"
    if self.Persistent and FS.listfiles then
        local ok, files = pcall(FS.listfiles, dir)
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local name = string.match(tostring(f), pattern)
                if name and not seen[name] then seen[name] = true; out[#out + 1] = name end
            end
        end
    end
    for path in pairs(self.Memory) do
        if string.sub(path, 1, #dir + 1) == dir .. "/" then
            local name = string.match(path, pattern)
            if name and not seen[name] then seen[name] = true; out[#out + 1] = name end
        end
    end
    table.sort(out)
    return out
end
Library.Storage = Storage

local function JSONEncode(t)
    local ok, r = pcall(HttpService.JSONEncode, HttpService, t)
    return ok and r or nil
end

local function JSONDecode(s)
    if type(s) ~= "string" or s == "" then return nil end
    local ok, r = pcall(HttpService.JSONDecode, HttpService, s)
    return ok and r or nil
end

local function CleanName(name)
    name = tostring(name or "")
    name = string.gsub(name, "[^%w%s%-_%.]", "")
    name = string.gsub(name, "^%s+", "")
    name = string.gsub(name, "%s+$", "")
    if name == "" or #name > 48 then return nil end
    return name
end

local function ConfigDir()
    return Library.Folder .. "/" .. (Library.ConfigFolder or "Configs")
end

local function SettingsPath()
    return Library.Folder .. "/settings.json"
end

--// BRAND LOGO ------------------------------------------------------------------------------------
-- The RenCore logo ships in the repository (Assets/Brand/RenCore.png). Executors with
-- getcustomasset download it once, cache it next to the settings file, and every brand
-- slot swaps to it. Without file access the uploaded asset is used, and an "R" mark sits
-- underneath both so the slot is never an empty coloured square.
local BRAND_URL = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/Assets/Brand/RenCore.png"
local Brand = {Image = nil, Slots = {}, Loading = false}
Library.Brand = Brand

function Brand:_apply()
    local alive = {}
    for _, img in ipairs(self.Slots) do
        if img.Parent then
            alive[#alive + 1] = img
            img.Image = self.Image
        end
    end
    self.Slots = alive
end

function Brand:Load()
    if self.Loading or self.Image or not GetCustomAsset or not FS.writefile or not FS.isfile then return end
    self.Loading = true
    task.spawn(function()
        local path = Library.Folder .. "/Assets/RenCore.png"
        local okE, exists = pcall(FS.isfile, path)
        if not (okE and exists) then
            local got, data = pcall(function() return game:HttpGet(BRAND_URL) end)
            if not got or type(data) ~= "string" or #data < 1024 or string.sub(data, 2, 4) ~= "PNG" then
                self.Loading = false
                return
            end
            EnsureFolder(Library.Folder .. "/Assets")
            if not pcall(FS.writefile, path, data) then
                self.Loading = false
                return
            end
        end
        local okA, asset = pcall(GetCustomAsset, path)
        if okA and type(asset) == "string" and asset ~= "" and not Library.Unloaded then
            self.Image = asset
            self:_apply()
        end
        self.Loading = false
    end)
end

-- Builds a logo tile. `custom` is a user icon (tinted on the accent tile); without it
-- the full-colour RenCore logo fills the tile.
function Brand:Slot(parent, size, z, custom, radius)
    local tile = New("Frame", {Name = "Logo", Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = z, Parent = parent})
    Corner(radius or math.floor(size * 0.28 + 0.5), tile)
    AccentGradient(tile, 45)
    local img
    if custom then
        img = New("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.66, 0.66),
            BackgroundTransparency = 1, Image = custom, ZIndex = z + 2, Theme = {ImageColor3 = "AccentText"}, Parent = tile})
    else
        local mark = Label({Text = "R", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Weight = "Heavy", TextSize = math.floor(size * 0.56),
            TextTruncate = Enum.TextTruncate.None, ZIndex = z + 1, Theme = {TextColor3 = "AccentText"}, Parent = tile})
        img = New("ImageLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = self.Image or Library.Icons.Brand,
            ScaleType = Enum.ScaleType.Fit, ZIndex = z + 2, Parent = tile})
        -- Once a real logo has loaded, the fallback tile and mark step aside.
        local function sync()
            local okL, isLoaded = pcall(function() return img.IsLoaded end)
            local loaded = okL and isLoaded == true and img.Image ~= ""
            tile.BackgroundTransparency = loaded and 1 or 0
            mark.Visible = not loaded
        end
        pcall(function() img:GetPropertyChangedSignal("IsLoaded"):Connect(sync) end)
        img:GetPropertyChangedSignal("Image"):Connect(sync)
        sync()
        table.insert(self.Slots, img)
    end
    return tile, img
end

--// THEME API -----------------------------------------------------------------------
local ThemeListeners = {}

local function ApplyAccentOverride()
    local c = Library.AccentOverride
    if typeof(c) ~= "Color3" then return end
    local h, s, v = Color3.toHSV(c)
    Theme.Accent = c
    Theme.Accent2 = Color3.fromHSV((h + 0.08) % 1, s * 0.9, math.min(1, v * 1.05))
    Theme.AccentText = Luminance(c) > 0.62 and Color3.fromRGB(12, 12, 16) or Color3.new(1, 1, 1)
end

local ThemeAliases = {["Prism Frost"] = "Frost", ["Moss Archive"] = "Aurora", ["Velvet Latte"] = "Latte", Celestial = "Seraph", Rose = "Sakura", Default = "Seraph"}

function Library:SetTheme(input)
    if type(input) == "string" and not self.Themes[input] and ThemeAliases[input] then input = ThemeAliases[input] end
    if type(input) == "string" then
        local preset = self.Themes[input]
        if not preset then return false, "Unknown theme" end
        self.ThemeName = input
        for k, v in pairs(preset) do Theme[k] = v end
    elseif type(input) == "table" then
        for k, v in pairs(input) do
            local key = LegacyTokens[k] or k
            if typeof(v) == "Color3" then Theme[key] = v end
        end
    else
        return false, "Invalid theme"
    end
    ApplyAccentOverride()
    RefreshTheme(true)
    for _, fn in ipairs(ThemeListeners) do SafeCall(fn, self.ThemeName) end
    self:SaveSettings()
    return true
end

function Library:ApplyThemePreset(name) return self:SetTheme(name) end
function Library:GetThemes() return self.ThemeOrder end
function Library:OnThemeChanged(fn) ThemeListeners[#ThemeListeners + 1] = fn end

function Library:RegisterTheme(name, tokens)
    local mapped = {}
    for k, v in pairs(tokens or {}) do mapped[LegacyTokens[k] or k] = v end
    self.Themes[name] = MakeTheme(mapped)
    local exists = false
    for _, n in ipairs(self.ThemeOrder) do if n == name then exists = true end end
    if not exists then table.insert(self.ThemeOrder, name) end
    return self.Themes[name]
end

function Library:SetAccent(color)
    if typeof(color) == "Color3" then
        self.AccentOverride = color
    else
        self.AccentOverride = nil
        local preset = self.Themes[self.ThemeName] or DefaultTokens
        Theme.Accent, Theme.Accent2, Theme.AccentText = preset.Accent, preset.Accent2, preset.AccentText
    end
    ApplyAccentOverride()
    RefreshTheme(true)
    self:SaveSettings()
end

function Library:SetTransparency(value)
    self.Transparency = Clamp(tonumber(value) or 0, 0, 0.6)
    RefreshTheme(false)
    self:SaveSettings()
end

function Library:SetMaterialMode(mode)
    self:SetTransparency(mode == "Frosted" and 0.12 or 0)
end
function Library:SetMaterialIntensity(v) self:SetTransparency((tonumber(v) or 0) / 100) end

function Library:SetFont(name)
    local family = self.Fonts[name]
    if not family then return false end
    self.FontName = name
    self.FontFamily = family
    RefreshFonts()
    self:SaveSettings()
    return true
end

function Library:SetScale(percent)
    self.UserScale = Clamp((tonumber(percent) or 100) / 100, 0.5, 1.6)
    ApplyScale()
    self:SaveSettings()
end
function Library:SetDPIScale(p) self:SetScale(p) end
function Library:PreviewDPIScale(p) self:SetScale(p) end

function Library:SetAutoScale(enabled)
    self.AutoScale = enabled ~= false
    ApplyScale()
    self:SaveSettings()
end

function Library:SetReducedMotion(enabled)
    self.ReducedMotion = enabled == true
    self:SaveSettings()
end
function Library:SetMotionScale() end

local ViewportConn
local function WatchCamera()
    if ViewportConn then ViewportConn:Disconnect() end
    local cam = workspace.CurrentCamera
    if cam then ViewportConn = Connect(cam:GetPropertyChangedSignal("ViewportSize"), ApplyScale) end
    ApplyScale()
end
Connect(workspace:GetPropertyChangedSignal("CurrentCamera"), function() task.defer(WatchCamera) end)
WatchCamera()

--// KEYBIND MANAGER (native) ----------------------------------------------------------
local Keybinds = {List = {}, HUDVisible = false, Listening = nil, Pins = {}, PinButtons = {}, Listeners = {}}
Library.KeybindManager = Keybinds
Library.Keybinds = Keybinds.List
Keybinds.Modes = {"Toggle", "Hold", "Press", "Always"}

local KEY_ALIASES = {
    LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
    LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Backspace = "Bksp", CapsLock = "Caps",
    One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
    Insert = "Ins", Delete = "Del", PageUp = "PgUp", PageDown = "PgDn", Escape = "Esc", Backquote = "`",
    Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'",
    Comma = ",", Period = ".", Slash = "/", BackSlash = "\\", LeftSuper = "Win", RightSuper = "Win",
}
local DIGIT_NAMES = {["0"] = "Zero", ["1"] = "One", ["2"] = "Two", ["3"] = "Three", ["4"] = "Four",
    ["5"] = "Five", ["6"] = "Six", ["7"] = "Seven", ["8"] = "Eight", ["9"] = "Nine"}

function Keybinds.Display(key)
    if not key or key == "None" then return "None" end
    return KEY_ALIASES[key] or key
end

local function NormalizeKey(k)
    if k == nil or k == false then return "None" end
    if typeof(k) == "EnumItem" then
        if k == Enum.UserInputType.MouseButton1 then return "MB1" end
        if k == Enum.UserInputType.MouseButton2 then return "MB2" end
        if k == Enum.UserInputType.MouseButton3 then return "MB3" end
        if k.EnumType == Enum.KeyCode then return k.Name end
        return "None"
    end
    k = tostring(k)
    if k == "" or k == "None" or k == "MB1" or k == "MB2" or k == "MB3" then return (k == "" and "None") or k end
    if k == "MouseButton1" then return "MB1" end
    if k == "MouseButton2" then return "MB2" end
    if k == "MouseButton3" then return "MB3" end
    if DIGIT_NAMES[k] then return DIGIT_NAMES[k] end
    local ok, item = pcall(function() return Enum.KeyCode[k] end)
    if ok and item then return item.Name end
    local ok2, item2 = pcall(function() return Enum.KeyCode[string.upper(k)] end)
    if ok2 and item2 then return item2.Name end
    return "None"
end
Keybinds.Normalize = NormalizeKey

local function InputToKey(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.Keyboard then
        if input.KeyCode ~= Enum.KeyCode.Unknown then return input.KeyCode.Name end
    elseif t == Enum.UserInputType.MouseButton1 then
        return "MB1"
    elseif t == Enum.UserInputType.MouseButton2 then
        return "MB2"
    elseif t == Enum.UserInputType.MouseButton3 then
        return "MB3"
    end
    return nil
end

-- Every common key, used by the touch-friendly key list.
Keybinds.KeyList = {"None"}
do
    for c = string.byte("A"), string.byte("Z") do table.insert(Keybinds.KeyList, string.char(c)) end
    for _, d in ipairs({"One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero"}) do table.insert(Keybinds.KeyList, d) end
    for i = 1, 12 do table.insert(Keybinds.KeyList, "F" .. i) end
    for _, k in ipairs({"LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt", "RightAlt", "Tab", "CapsLock",
        "Space", "Return", "Backspace", "Insert", "Delete", "Home", "End", "PageUp", "PageDown", "Up", "Down", "Left", "Right",
        "MB2", "MB3"}) do
        table.insert(Keybinds.KeyList, k)
    end
end

function Keybinds:OnChanged(fn)
    self.Listeners[#self.Listeners + 1] = fn
    return fn
end

function Keybinds:_changed()
    if self._queued then return end
    self._queued = true
    task.defer(function()
        self._queued = false
        if Library.Unloaded then return end
        if self._refreshHUD then self:_refreshHUD() end
        for _, btn in pairs(self.PinButtons) do
            if btn.Refresh then btn.Refresh() end
        end
        for _, fn in ipairs(self.Listeners) do pcall(fn) end
    end)
end

function Keybinds:Register(opts)
    local key = NormalizeKey(opts.Key or opts.Default)
    local bind = {
        Id = tostring(opts.Id or opts.Flag or opts.Name or HttpService:GenerateGUID(false)),
        Name = opts.Name or "Keybind",
        Key = key,
        Default = NormalizeKey(opts.Default or opts.Key),
        Mode = opts.Mode or "Toggle",
        State = false,
        Path = opts.Path,
        System = opts.System,
        Hidden = opts.Hidden,
        OnPress = opts.OnPress,
        OnState = opts.OnState,
        OnKeyChanged = opts.OnKeyChanged,
        OnModeChanged = opts.OnModeChanged,
    }
    if bind.Mode == "Always" then bind.State = true end
    table.insert(self.List, bind)
    local pin = self.Pins[bind.Id]
    if pin and pin.On then
        task.defer(function() if not Library.Unloaded then self:SetPinned(bind, true) end end)
    end
    self:_changed()
    return bind
end

function Keybinds:Unregister(bind)
    for i, b in ipairs(self.List) do
        if b == bind then table.remove(self.List, i) break end
    end
    if self.PinButtons[bind.Id] then
        self.PinButtons[bind.Id].Frame:Destroy()
        self.PinButtons[bind.Id] = nil
    end
    self:_changed()
end

function Keybinds:Find(id)
    for _, b in ipairs(self.List) do
        if b.Id == id or b.Name == id then return b end
    end
    return nil
end

function Keybinds:GetConflicts(bind)
    local out = {}
    if bind.Key == "None" then return out end
    for _, b in ipairs(self.List) do
        if b ~= bind and b.Key == bind.Key then out[#out + 1] = b end
    end
    return out
end

function Keybinds:SetState(bind, state)
    state = state == true
    if bind.State == state then return end
    bind.State = state
    if bind.OnState then SafeCall(bind.OnState, state) end
    self:_changed()
end

function Keybinds:SetKey(bind, key, notify)
    key = NormalizeKey(key)
    if bind.Mode == "Hold" and bind.State then self:SetState(bind, false) end
    bind.Key = key
    if bind.OnKeyChanged then SafeCall(bind.OnKeyChanged, key) end
    if notify ~= false then
        local conflicts = self:GetConflicts(bind)
        if #conflicts > 0 then
            Library:Notify({
                Title = "Keybind conflict",
                Content = string.format("%s is also used by %s.", Keybinds.Display(key), conflicts[1].Name),
                Type = "Warning", Duration = 4,
            })
        end
    end
    self:_changed()
end

function Keybinds:SetMode(bind, mode)
    local valid = false
    for _, m in ipairs(self.Modes) do if m == mode then valid = true end end
    if not valid then return end
    bind.Mode = mode
    if mode == "Always" then
        self:SetState(bind, true)
    elseif mode ~= "Toggle" and bind.State then
        self:SetState(bind, false)
    end
    if bind.OnModeChanged then SafeCall(bind.OnModeChanged, mode) end
    self:_changed()
end

function Keybinds:CycleMode(bind)
    for i, m in ipairs(self.Modes) do
        if m == bind.Mode then
            self:SetMode(bind, self.Modes[(i % #self.Modes) + 1])
            return
        end
    end
    self:SetMode(bind, "Toggle")
end

function Keybinds:Press(bind)
    if bind.Locked then return end
    if bind.Mode == "Toggle" then
        self:SetState(bind, not bind.State)
    elseif bind.Mode == "Hold" then
        self:SetState(bind, true)
    elseif bind.Mode == "Press" then
        if bind.OnPress then SafeCall(bind.OnPress) end
        bind.Flash = os.clock()
        self:_changed()
    end
end

function Keybinds:Release(bind)
    if bind.Mode == "Hold" then self:SetState(bind, false) end
end

function Keybinds:Reset(bind) self:SetKey(bind, bind.Default, false) end

function Keybinds:ResetAll()
    for _, b in ipairs(self.List) do self:SetKey(b, b.Default, false) end
end

function Keybinds:ClearAll()
    for _, b in ipairs(self.List) do
        if not b.System then self:SetKey(b, "None", false) end
    end
end

function Keybinds:GetBinds() return self.List end

function Keybinds:Listen(callback)
    self.Listening = callback
end

function Keybinds:CancelListen()
    local cb = self.Listening
    self.Listening = nil
    if cb then pcall(cb, nil) end
end

-- Shortcut without a visible control (the script reads the key itself). It shows up in the
-- Keybind Manager, can be rebound there and is saved in configs under its Flag.
--   local bind = Library:RegisterKeybind({Name, Flag, Default = "F", Mode = "Press", OnPress, OnState, OnChanged})
--   bind:Get() / bind:GetKey() -> "F"   bind:Set("G")
function Library:RegisterKeybind(options)
    options = options or {}
    local flag = tostring(options.Flag or options.Name or "Shortcut")
    local existing = Keybinds:Find(flag)
    if existing then Keybinds:Unregister(existing) end
    local bind = Keybinds:Register({
        Id = flag, Name = tostring(options.Name or flag), Default = options.Default, Mode = options.Mode or "Press",
        OnPress = options.OnPress, OnState = options.OnState,
        OnKeyChanged = function(key)
            Library.Flags[flag] = key
            if type(options.OnChanged) == "function" then SafeCall(options.OnChanged, key) end
        end,
    })
    Library.Flags[flag] = bind.Key
    local controller = {Type = "RegisteredKeybind", Name = bind.Name, Flag = flag, Bind = bind}
    function controller:Get() return bind.Key end
    function controller:GetKey() return bind.Key end
    function controller:Set(key) Keybinds:SetKey(bind, key, false) return self end
    controller._serialize = function() return {Key = bind.Key, Mode = bind.Mode} end
    controller._deserialize = function(_, v)
        if type(v) == "table" then
            if v.Mode then Keybinds:SetMode(bind, v.Mode) end
            Keybinds:SetKey(bind, v.Key, false)
        elseif type(v) == "string" then
            Keybinds:SetKey(bind, v, false)
        end
    end
    Library:RegisterOption(flag, controller)
    return controller
end

-- True while the player is choosing a new key (scripts ignore their own shortcuts meanwhile).
function Library:IsCapturingKeybind() return Keybinds.Listening ~= nil end

Connect(UserInputService.InputBegan, function(input, gameProcessed)
    if Library.Unloaded then return end
    if Keybinds.Listening then
        local key = InputToKey(input)
        if key or input.UserInputType == Enum.UserInputType.Touch then
            local cb = Keybinds.Listening
            Keybinds.Listening = nil
            pcall(cb, key, input)
        end
        return
    end
    if UserInputService:GetFocusedTextBox() then return end
    local key = InputToKey(input)
    if not key then return end
    if gameProcessed and input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    for _, bind in ipairs(table.clone(Keybinds.List)) do
        if bind.Key == key then Keybinds:Press(bind) end
    end
end)

Connect(UserInputService.InputEnded, function(input)
    if ActiveDrag and IsPress(input) then
        local d = ActiveDrag
        ActiveDrag = nil
        if d.End then pcall(d.End, V2(input.Position)) end
    end
    local key = InputToKey(input)
    if key then
        for _, bind in ipairs(table.clone(Keybinds.List)) do
            if bind.Key == key then Keybinds:Release(bind) end
        end
    end
end)

-- Makes any ScreenGui-level frame draggable from a handle, with tap detection.
local function MakeFloatingDraggable(handle, frame, onTap, onMoved)
    handle.InputBegan:Connect(function(input)
        if not IsPress(input) then return end
        local start = V2(input.Position)
        local startPos = frame.Position
        local moved = false
        BeginDrag(function(p)
            local delta = p - start
            if not moved and delta.Magnitude > 7 then moved = true end
            if moved then
                local vp = Viewport()
                local size = frame.AbsoluteSize
                local x = Clamp(startPos.X.Offset + delta.X, -startPos.X.Scale * vp.X, vp.X * (1 - startPos.X.Scale) - size.X)
                local y = Clamp(startPos.Y.Offset + delta.Y, -startPos.Y.Scale * vp.Y, vp.Y * (1 - startPos.Y.Scale) - size.Y)
                frame.Position = UDim2.new(startPos.X.Scale, x, startPos.Y.Scale, y)
            end
        end, function()
            if moved then
                if onMoved then onMoved(frame.Position) end
            elseif onTap then
                onTap()
            end
        end)
    end)
end

--// KEYBIND HUD --------------------------------------------------------------------------
do
    local hud = New("Frame", {
        Name = "KeybindHUD", Visible = false, Position = UDim2.new(0, 16, 0.32, 0), Size = UDim2.fromOffset(200, 0),
        AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 120, Theme = {BackgroundColor3 = "Panel"}, Parent = ScreenGui,
    })
    Corner(10, hud)
    Stroke("StrokeSoft", hud)
    ScaleObject(hud)
    Padding(hud, 10, 12, 10, 12)
    List(hud, 6)
    local header = New("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 121, Parent = hud})
    local dot = New("Frame", {Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 0, 0.5, -3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 122, Parent = header})
    Corner(UDim.new(1, 0), dot)
    AccentGradient(dot, 45)
    Label({Text = "Keybinds", Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -14, 1, 0), Weight = "Bold", TextSize = 13, ZIndex = 122, Parent = header})
    local drag = Hitbox(header, 123)
    local rows = New("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 121, Parent = hud})
    List(rows, 4)
    local empty = Label({Text = "No keybinds assigned", Size = UDim2.new(1, 0, 0, 16), TextSize = 12, Weight = "Regular", ZIndex = 122, Theme = {TextColor3 = "Muted"}, Parent = rows})
    MakeFloatingDraggable(drag, hud, nil, function(pos)
        Keybinds.HUDPosition = {pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset}
        Library:SaveSettings()
    end)
    Keybinds.HUD = hud

    local pool = {}
    function Keybinds:_refreshHUD()
        if not hud.Visible then return end
        local shown = 0
        for _, bind in ipairs(self.List) do
            if bind.Key ~= "None" and not bind.Hidden then
                shown = shown + 1
                local row = pool[shown]
                if not row then
                    row = New("Frame", {Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, ZIndex = 122, Parent = rows})
                    row:SetAttribute("i", shown)
                    local n = Label({Name = "N", Size = UDim2.new(1, -60, 1, 0), TextSize = 12, ZIndex = 122, Parent = row})
                    local k = Label({Name = "K", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 60, 1, 0),
                        TextXAlignment = Enum.TextXAlignment.Right, TextSize = 11, Mono = true, ZIndex = 122, Parent = row})
                    pool[shown] = {Frame = row, N = n, K = k}
                    row = pool[shown]
                end
                row.Frame.Visible = true
                row.Frame.LayoutOrder = shown
                row.N.Text = bind.Name
                row.K.Text = "[" .. Keybinds.Display(bind.Key) .. "]"
                local active = bind.State or (bind.Flash and os.clock() - bind.Flash < 0.25)
                row.N.TextColor3 = active and Theme.Accent or Theme.SubText
                row.K.TextColor3 = active and Theme.Accent or Theme.Muted
            end
        end
        for i = shown + 1, #pool do pool[i].Frame.Visible = false end
        empty.Visible = shown == 0
    end

    function Keybinds:SetHUDVisible(visible)
        self.HUDVisible = visible == true
        hud.Visible = self.HUDVisible
        self:_refreshHUD()
        Library:SaveSettings()
    end
end

--// TOUCH PINS (on-screen buttons for keybinds) ---------------------------------------------
function Keybinds:SetPinned(bind, pinned)
    local existing = self.PinButtons[bind.Id]
    local record = self.Pins[bind.Id] or {}
    self.Pins[bind.Id] = record
    record.On = pinned == true
    if not pinned then
        if existing then existing.Frame:Destroy() end
        self.PinButtons[bind.Id] = nil
        self:_changed()
        Library:SaveSettings()
        return
    end
    if existing then return end
    local index = 0
    for _ in pairs(self.PinButtons) do index = index + 1 end
    local pos = record.Pos and UDim2.new(record.Pos[1], record.Pos[2], record.Pos[3], record.Pos[4])
        or UDim2.new(1, -150, 0.45, index * 52)
    local frame = New("Frame", {
        Name = "Pin_" .. bind.Name, Position = pos, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X,
        ZIndex = 140, Theme = {BackgroundColor3 = "Panel"}, BackgroundTransparency = 0.05, Parent = ScreenGui,
    })
    Corner(UDim.new(1, 0), frame)
    local stroke = Stroke("Stroke", frame, 1.5)
    ScaleObject(frame)
    Padding(frame, 0, 18, 0, 18)
    local text = Label({Text = bind.Name, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Weight = "SemiBold", TextSize = 14,
        TextTruncate = Enum.TextTruncate.None, ZIndex = 141, Parent = frame})
    local hit = Hitbox(frame, 142)
    local entry = {Frame = frame}
    function entry.Refresh()
        text.Text = bind.Name .. ((bind.Mode == "Toggle" or bind.Mode == "Always") and (bind.State and "  •" or "") or "")
        stroke.Color = bind.State and Theme.Accent or Theme.Stroke
        text.TextColor3 = bind.State and Theme.Accent or Theme.Text
    end
    hit.InputBegan:Connect(function(input)
        if IsPress(input) and bind.Mode == "Hold" then self:Press(bind) end
    end)
    MakeFloatingDraggable(hit, frame, function()
        if bind.Mode == "Hold" then
            self:Release(bind)
        else
            self:Press(bind)
        end
    end, function(p)
        if bind.Mode == "Hold" then self:Release(bind) end
        record.Pos = {p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset}
        Library:SaveSettings()
    end)
    self.PinButtons[bind.Id] = entry
    entry.Refresh()
    Library:SaveSettings()
end

function Keybinds:IsPinned(bind)
    return self.PinButtons[bind.Id] ~= nil
end

--// NOTIFICATIONS ----------------------------------------------------------------------------
local ToastHolder = New("Frame", {
    Name = "Toasts", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -14, 1, -14), Size = UDim2.new(0, 320, 1, -28),
    BackgroundTransparency = 1, ZIndex = 180, Parent = ScreenGui,
})
ScaleObject(ToastHolder)
local ToastLayout = List(ToastHolder, 8, nil, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Bottom)
local ToastCounter = 0

function Library:SetNotificationSide(side)
    self.NotifySide = (side == "Left") and "Left" or "Right"
    local left = self.NotifySide == "Left"
    ToastHolder.AnchorPoint = Vector2.new(left and 0 or 1, 1)
    ToastHolder.Position = left and UDim2.new(0, 14, 1, -14) or UDim2.new(1, -14, 1, -14)
    ToastLayout.HorizontalAlignment = left and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Right
    self:SaveSettings()
end

local TOAST_TYPES = {Info = "Accent", Success = "Success", Warning = "Warning", Warn = "Warning", Error = "Error"}

function Library:Notify(opts, content, duration)
    if self.Unloaded then return nil end
    if type(opts) == "string" then opts = {Title = opts, Content = content, Duration = duration} end
    opts = opts or {}
    local token = TOAST_TYPES[opts.Type or "Info"] or "Accent"
    local life = tonumber(opts.Duration or opts.Time) or 5
    local offscreen = (self.NotifySide == "Left") and -360 or 360
    ToastCounter = ToastCounter + 1

    local wrapper = New("Frame", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = ToastCounter, ZIndex = 180, Parent = ToastHolder,
    })
    local card = New("Frame", {
        Position = UDim2.fromOffset(offscreen, 0), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 181, Theme = {BackgroundColor3 = "Panel"}, Parent = wrapper,
    })
    Corner(10, card)
    Stroke("StrokeSoft", card)
    Padding(card, 12, 14, 12, 14)
    List(card, 6)

    local header = New("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 182, Parent = card})
    local dot = New("Frame", {Size = UDim2.fromOffset(8, 8), Position = UDim2.new(0, 0, 0.5, -4), ZIndex = 183, Theme = {BackgroundColor3 = token}, Parent = header})
    Corner(UDim.new(1, 0), dot)
    New("UIStroke", {Thickness = 3, Transparency = 0.75, Theme = {Color = token}, Parent = dot})
    local title = Label({Text = opts.Title or "Notification", Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -40, 1, 0),
        Weight = "Bold", TextSize = 14, ZIndex = 183, Parent = header})
    local closeBtn = New("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1, Text = "×", TextSize = 18, Weight = "Medium", ZIndex = 184, Theme = {TextColor3 = "Muted"}, Parent = header})

    local body = Label({Text = opts.Content or opts.Text or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        Weight = "Regular", TextSize = 13, LayoutOrder = 2, ZIndex = 182, Theme = {TextColor3 = "SubText"}, Parent = card})
    body.Visible = body.Text ~= ""

    local toast = {Closed = false}

    if opts.Actions and #opts.Actions > 0 then
        local row = New("Frame", {Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = 3, ZIndex = 182, Parent = card})
        List(row, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
        for i, action in ipairs(opts.Actions) do
            local b = ActionButton({Text = action.Name or action.Title or "OK", Height = 28, Primary = action.Primary or i == #opts.Actions,
                LayoutOrder = i, ZIndex = 183, Parent = row})
            b.MouseButton1Click:Connect(function()
                SafeCall(action.Callback)
                if action.Close ~= false then toast:Close() end
            end)
        end
    end

    local track = New("Frame", {Size = UDim2.new(1, 0, 0, 2), LayoutOrder = 4, ZIndex = 182, Theme = {BackgroundColor3 = "StrokeSoft"}, Parent = card})
    Corner(UDim.new(1, 0), track)
    local fill = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 183, Parent = track})
    Corner(UDim.new(1, 0), fill)
    AccentGradient(fill)
    local timer

    function toast:Close()
        if self.Closed then return end
        self.Closed = true
        if timer then timer:Cancel() end
        Tween(card, {Position = UDim2.fromOffset(offscreen, 0)}, 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.delay(0.28, function()
            if not wrapper.Parent then return end
            local h = wrapper.AbsoluteSize.Y / math.max(Library.Scale, 0.01)
            wrapper.AutomaticSize = Enum.AutomaticSize.None
            wrapper.Size = UDim2.new(1, 0, 0, h)
            Tween(wrapper, {Size = UDim2.new(1, 0, 0, 0)}, 0.2)
            task.delay(0.22, function() wrapper:Destroy() end)
        end)
        if opts.OnClose then SafeCall(opts.OnClose) end
    end
    function toast:SetTitle(t) title.Text = tostring(t) end
    function toast:SetContent(t) body.Text = tostring(t); body.Visible = body.Text ~= "" end
    function toast:SetProgress(p)
        if timer then timer:Cancel(); timer = nil end
        Tween(fill, {Size = UDim2.fromScale(Clamp(tonumber(p) or 0, 0, 1), 1)}, 0.2)
    end
    function toast:Update(o)
        if o.Title then self:SetTitle(o.Title) end
        if o.Content then self:SetContent(o.Content) end
        if o.Progress then self:SetProgress(o.Progress) end
    end

    closeBtn.MouseButton1Click:Connect(function() toast:Close() end)
    Tween(card, {Position = UDim2.fromOffset(0, 0)}, 0.45, Enum.EasingStyle.Quint)
    if life > 0 and life < math.huge then
        timer = TweenService:Create(fill, TweenInfo.new(life, Enum.EasingStyle.Linear), {Size = UDim2.fromScale(0, 1)})
        timer:Play()
        timer.Completed:Connect(function(state)
            if state == Enum.PlaybackState.Completed then toast:Close() end
        end)
    elseif opts.Progress then
        fill.Size = UDim2.fromScale(Clamp(opts.Progress, 0, 1), 1)
    end
    return toast
end

--// WATERMARK --------------------------------------------------------------------------------
-- A slim pill: logo, name, then live fps / ping / clock. It renders beneath every window
-- (lower ZIndex) so a maximized window is never covered, and its counter only runs while shown.
do
    local wm = New("Frame", {
        Name = "Watermark", Visible = false, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(0, 30),
        AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4,
        Theme = {BackgroundColor3 = "Panel", BackgroundTransparency = function() return 0.06 + Library.Transparency * 0.5 end},
        Parent = ScreenGui,
    })
    Corner(UDim.new(1, 0), wm)
    Stroke("Stroke", wm, 1, 0.4)
    ScaleObject(wm)
    Padding(wm, 0, 13, 0, 5)
    List(wm, 9, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

    local logo = Brand:Slot(wm, 20, 5, nil, 10)
    logo.LayoutOrder = 1
    local title = Label({Text = "RenLib", Size = UDim2.new(0, 0, 0, 30), AutomaticSize = Enum.AutomaticSize.X, TextSize = 13, Weight = "Bold",
        TextTruncate = Enum.TextTruncate.None, LayoutOrder = 2, ZIndex = 5, Parent = wm})
    local custom = Label({Text = "", Size = UDim2.new(0, 0, 0, 30), AutomaticSize = Enum.AutomaticSize.X, TextSize = 12, Weight = "Medium",
        TextTruncate = Enum.TextTruncate.None, Visible = false, LayoutOrder = 3, ZIndex = 5, Theme = {TextColor3 = "SubText"}, Parent = wm})

    local parts = {}
    local function separator(order)
        local s = New("Frame", {Size = UDim2.fromOffset(1, 12), LayoutOrder = order, ZIndex = 5, Theme = {BackgroundColor3 = "Stroke"}, Parent = wm})
        parts[#parts + 1] = s
    end
    local function stat(order, unit)
        local holder = New("Frame", {Size = UDim2.new(0, 0, 0, 30), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = order,
            ZIndex = 5, Parent = wm})
        List(holder, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
        local value = Label({Text = "--", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 12, Mono = true,
            TextTruncate = Enum.TextTruncate.None, LayoutOrder = 2, ZIndex = 5, Parent = holder})
        if unit then
            Label({Text = unit, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Weight = "Medium",
                TextTruncate = Enum.TextTruncate.None, LayoutOrder = 3, ZIndex = 5, Theme = {TextColor3 = "Muted"}, Parent = holder})
        end
        parts[#parts + 1] = holder
        return holder, value
    end
    separator(10)
    local fpsHolder, fpsValue = stat(11, "fps")
    local fpsDot = New("Frame", {Size = UDim2.fromOffset(6, 6), LayoutOrder = 1, ZIndex = 5, BackgroundColor3 = Theme.Success, Parent = fpsHolder})
    Corner(UDim.new(1, 0), fpsDot)
    separator(12)
    local _, pingValue = stat(13, "ms")
    separator(14)
    local _, clockValue = stat(15, nil)

    MakeFloatingDraggable(wm, wm)
    local format = nil -- legacy single-line format string, e.g. "{user} · {fps} fps"
    local loop
    local lastFps = 60

    local function render(fps)
        lastFps = fps
        local ping = 0
        pcall(function() ping = math.floor(LocalPlayer:GetNetworkPing() * 1000) end)
        if format then
            local s = format
            s = string.gsub(s, "{fps}", tostring(fps))
            s = string.gsub(s, "{ping}", tostring(ping))
            s = string.gsub(s, "{time}", os.date("%H:%M"))
            s = string.gsub(s, "{user}", LocalPlayer.DisplayName)
            custom.Text = s
            return
        end
        fpsValue.Text = tostring(fps)
        pingValue.Text = tostring(ping)
        clockValue.Text = os.date("%H:%M")
        fpsDot.BackgroundColor3 = (fps >= 50 and Theme.Success) or (fps >= 30 and Theme.Warning) or Theme.Error
    end
    Library:OnThemeChanged(function() render(lastFps) end)

    -- SetWatermark("My Hub") renames the pill; a string with {fps}/{ping}/{time}/{user}
    -- tokens switches to a single custom line.
    function Library:SetWatermark(text)
        if type(text) == "string" then
            if string.find(text, "{", 1, true) then
                format = text
            else
                format = nil
                title.Text = text
            end
        end
        custom.Visible = format ~= nil
        for _, p in ipairs(parts) do p.Visible = format == nil end
        render(lastFps)
    end

    function Library:SetWatermarkVisible(visible)
        self.WatermarkVisible = visible == true
        wm.Visible = self.WatermarkVisible
        if self.WatermarkVisible and not loop then
            local frames, elapsed = 0, 0
            loop = Connect(RunService.Heartbeat, function(dt)
                frames = frames + 1
                elapsed = elapsed + dt
                if elapsed >= 1 then
                    render(math.floor(frames / elapsed + 0.5))
                    frames, elapsed = 0, 0
                end
            end)
            render(lastFps)
        elseif not self.WatermarkVisible and loop then
            loop:Disconnect()
            loop = nil
        end
        self:SaveSettings()
    end
    Library.WatermarkFrame = wm
end

--// SETTINGS PERSISTENCE -----------------------------------------------------------------------
local SettingsQueued = false
function Library:SaveSettings()
    if not self._settingsReady or SettingsQueued or self.Unloaded then return end
    SettingsQueued = true
    task.delay(0.75, function()
        SettingsQueued = false
        if self.Unloaded then return end
        local pins = {}
        for id, rec in pairs(Keybinds.Pins) do pins[id] = rec end
        local data = {
            Theme = self.ThemeName,
            Accent = self.AccentOverride and self.AccentOverride:ToHex() or nil,
            Transparency = self.Transparency,
            Font = self.FontName,
            Scale = self.UserScale,
            AutoScale = self.AutoScale,
            ReducedMotion = self.ReducedMotion,
            ToggleKey = self.ToggleKey,
            HUD = Keybinds.HUDVisible,
            HUDPosition = Keybinds.HUDPosition,
            Watermark = self.WatermarkVisible,
            NotifySide = self.NotifySide,
            Pins = pins,
            MultipleScripts = self.MultipleScripts,
            MultipleScriptsAsked = self.MultipleScriptsAsked or nil,
        }
        local json = JSONEncode(data)
        if json then Storage:Write(SettingsPath(), json) end
    end)
end

function Library:LoadSettings()
    local data = JSONDecode(Storage:Read(SettingsPath()))
    if type(data) ~= "table" then return false end
    if type(data.Accent) == "string" then
        local ok, c = pcall(Color3.fromHex, data.Accent)
        if ok then self.AccentOverride = c end
    end
    if type(data.Theme) == "string" and self.Themes[data.Theme] then
        self.ThemeName = data.Theme
        for k, v in pairs(self.Themes[data.Theme]) do Theme[k] = v end
    end
    ApplyAccentOverride()
    if type(data.Transparency) == "number" then self.Transparency = Clamp(data.Transparency, 0, 0.6) end
    if type(data.Font) == "string" and self.Fonts[data.Font] then
        self.FontName = data.Font
        self.FontFamily = self.Fonts[data.Font]
    end
    if type(data.Scale) == "number" then self.UserScale = Clamp(data.Scale, 0.5, 1.6) end
    if type(data.AutoScale) == "boolean" then self.AutoScale = data.AutoScale end
    if type(data.ReducedMotion) == "boolean" then self.ReducedMotion = data.ReducedMotion end
    if type(data.ToggleKey) == "string" then self.ToggleKey = NormalizeKey(data.ToggleKey) end
    if type(data.MultipleScripts) == "boolean" then self.MultipleScripts = data.MultipleScripts end
    if data.MultipleScriptsAsked == true then self.MultipleScriptsAsked = true end
    if type(data.Pins) == "table" then Keybinds.Pins = data.Pins end
    if type(data.HUDPosition) == "table" and #data.HUDPosition == 4 then
        local p = data.HUDPosition
        Keybinds.HUDPosition = p
        Keybinds.HUD.Position = UDim2.new(p[1], p[2], p[3], p[4])
    end
    if data.NotifySide == "Left" then self:SetNotificationSide("Left") end
    if data.HUD == true then
        Keybinds.HUDVisible = true
        Keybinds.HUD.Visible = true
        Keybinds:_changed()
    end
    if data.Watermark == true then self:SetWatermarkVisible(true) end
    self._loadedSettings = data
    ApplyScale()
    RefreshTheme(false)
    RefreshFonts()
    return true
end

--// CONFIGS -----------------------------------------------------------------------------------
function Library:RegisterOption(flag, controller)
    if not flag then return end
    self.Options[flag] = controller
    local pending = self.PendingAutoload[flag]
    if pending ~= nil then
        self.PendingAutoload[flag] = nil
        task.defer(function()
            if controller._deserialize then pcall(controller._deserialize, controller, pending) end
        end)
    end
end

function Library:SaveConfig(name)
    name = CleanName(name)
    if not name then return false, "Invalid config name" end
    local data = {Version = self.Version, Flags = {}}
    for flag, opt in pairs(self.Options) do
        if opt._serialize and not opt.IgnoreConfig then
            local ok, v = pcall(opt._serialize, opt)
            if ok and v ~= nil then data.Flags[flag] = v end
        end
    end
    local json = JSONEncode(data)
    if not json then return false, "Could not encode config" end
    Storage:Write(ConfigDir() .. "/" .. name .. ".json", json)
    return true
end

function Library:LoadConfig(name)
    name = CleanName(name)
    if not name then return false, "Invalid config name" end
    local data = JSONDecode(Storage:Read(ConfigDir() .. "/" .. name .. ".json"))
    if type(data) ~= "table" or type(data.Flags) ~= "table" then return false, "Config not found" end
    for flag, value in pairs(data.Flags) do
        local opt = self.Options[flag]
        if opt and opt._deserialize then pcall(opt._deserialize, opt, value) end
    end
    return true
end

function Library:DeleteConfig(name)
    name = CleanName(name)
    if not name then return false, "Invalid config name" end
    Storage:Delete(ConfigDir() .. "/" .. name .. ".json")
    if self:GetAutoloadConfigName() == name then self:ClearAutoloadConfig() end
    return true
end

function Library:RenameConfig(old, new)
    old, new = CleanName(old), CleanName(new)
    if not old or not new then return false, "Invalid config name" end
    local content = Storage:Read(ConfigDir() .. "/" .. old .. ".json")
    if not content then return false, "Config not found" end
    Storage:Write(ConfigDir() .. "/" .. new .. ".json", content)
    Storage:Delete(ConfigDir() .. "/" .. old .. ".json")
    if self:GetAutoloadConfigName() == old then self:SetAutoloadConfig(new) end
    return true
end

function Library:GetConfigList()
    return Storage:List(ConfigDir(), ".json")
end

function Library:GetAutoloadConfigName()
    local n = Storage:Read(ConfigDir() .. "/autoload.txt")
    if type(n) == "string" and n ~= "" then return n end
    return nil
end

function Library:SetAutoloadConfig(name)
    name = CleanName(name)
    if not name then return false, "Invalid config name" end
    Storage:Write(ConfigDir() .. "/autoload.txt", name)
    return true
end

function Library:ClearAutoloadConfig()
    Storage:Write(ConfigDir() .. "/autoload.txt", "")
    return true
end

function Library:LoadAutoloadConfig()
    local name = self:GetAutoloadConfigName()
    if not name then return false, "No autoload config" end
    return self:LoadConfig(name)
end

function Library:PrepareAutoloadConfig()
    local name = self:GetAutoloadConfigName()
    if not name then return end
    local data = JSONDecode(Storage:Read(ConfigDir() .. "/" .. name .. ".json"))
    if type(data) == "table" and type(data.Flags) == "table" then
        self.PendingAutoload = data.Flags
    end
end

--// ICONS + ADDONS -----------------------------------------------------------------------------
function Library:RegisterIcon(name, asset)
    self.Icons[name] = ImageId(asset) or asset
    return self.Icons[name]
end

function Library:GetIcon(name, fallback)
    return self.Icons[name] or ImageId(name) or fallback
end

function Library:RegisterAddon(name, addon)
    if type(addon) ~= "table" then return false end
    addon.Name = name
    addon.Enabled = false
    self.Addons[name] = addon
    table.insert(self.AddonOrder, name)
    if addon.Init then pcall(addon.Init, addon, self) end
    if addon.AutoStart ~= false then self:EnableAddon(name) end
    return addon
end

function Library:GetAddon(name) return self.Addons[name] end

function Library:EnableAddon(name)
    local a = self.Addons[name]
    if not a or a.Enabled then return false end
    a.Enabled = true
    if a.Start then pcall(a.Start, a, self) end
    return true
end

function Library:DisableAddon(name)
    local a = self.Addons[name]
    if not a or not a.Enabled then return false end
    a.Enabled = false
    if a.Stop then pcall(a.Stop, a, self) end
    return true
end

function Library:UnregisterAddon(name)
    local a = self.Addons[name]
    if not a then return false end
    self:DisableAddon(name)
    if a.Unload then pcall(a.Unload, a, self) end
    self.Addons[name] = nil
    for i, n in ipairs(self.AddonOrder) do
        if n == name then table.remove(self.AddonOrder, i) break end
    end
    return true
end

function Library:GetExecutor()
    if IdentifyExecutor then
        local ok, name, version = pcall(IdentifyExecutor)
        if ok and name then return tostring(name) .. (version and (" " .. tostring(version)) or "") end
    end
    return "RenCore executor"
end

function Library:SetClipboard(text)
    if SetClipboard then return pcall(SetClipboard, tostring(text)) end
    return false
end

-- RenCore relaunch: fetch the official selector loader, compile it, and only then unload
-- this session and run it, so a network or compile failure leaves the UI untouched.
Library.RenCoreLoaderUrl = "https://raw.githubusercontent.com/xsakyx/RobloxUILib/refs/heads/main/Loaders/RenCoreLoader"
function Library:RelaunchRenCore(beforeRelaunch)
    if type(loadstring) ~= "function" then
        self:Notify({Title = "RenCore unavailable", Content = "This executor does not expose loadstring.", Type = "Error"})
        return false, "loadstring is unavailable"
    end
    local ok, source = pcall(function() return game:HttpGet(self.RenCoreLoaderUrl) end)
    if not ok or type(source) ~= "string" or source == "" then
        self:Notify({Title = "RenCore failed to download", Content = tostring(source), Type = "Error", Duration = 6})
        return false, source
    end
    if string.sub(source, 1, 3) == "\239\187\191" then source = string.sub(source, 4) end
    local chunk, compileError = loadstring(source)
    if not chunk then
        self:Notify({Title = "RenCore failed to compile", Content = tostring(compileError), Type = "Error", Duration = 6})
        return false, compileError
    end
    if type(beforeRelaunch) == "function" then pcall(beforeRelaunch) end
    self:Unload()
    task.defer(function()
        local ran, err = pcall(chunk)
        if not ran then warn("[RenLib] RenCore relaunch failed: " .. tostring(err)) end
    end)
    return true
end
Library.ReloadRenCore = Library.RelaunchRenCore

function Library:Rejoin()
    local TeleportService = Service("TeleportService")
    local ok = pcall(function()
        if #Players:GetPlayers() <= 1 then
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        else
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
        end
    end)
    if not ok then self:Notify({Title = "Rejoin failed", Content = "Teleport was refused by the server.", Type = "Error"}) end
    return ok
end

--// WINDOW ------------------------------------------------------------------------------------
local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab
local Container = {}
Container.__index = Container
local Control = {}
Control.__index = Control

local SIDEBAR_W, SIDEBAR_COMPACT, TOPBAR_H = 214, 60, 44
local SHADOW_IMAGE = "rbxassetid://6014261993"

local function IconButton(parent, icon, size, z, danger)
    local b = New("TextButton", {Size = UDim2.fromOffset(size, size), ZIndex = z, Theme = {BackgroundColor3 = "Element"}, Parent = parent})
    Corner(8, b)
    Stroke("StrokeSoft", b)
    local img = New("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1, Image = icon or "", ZIndex = z + 1, Theme = {ImageColor3 = "SubText"}, Parent = b,
    })
    b.MouseEnter:Connect(function()
        Tween(b, {BackgroundColor3 = danger and Theme.Error or Theme.ElementHover}, 0.15)
        Tween(img, {ImageColor3 = danger and Color3.new(1, 1, 1) or Theme.Text}, 0.15)
    end)
    b.MouseLeave:Connect(function()
        Tween(b, {BackgroundColor3 = Theme.Element}, 0.2)
        Tween(img, {ImageColor3 = Theme.SubText}, 0.2)
    end)
    return b, img
end

-- Multiple scripts at once: applies to every open RenLib copy and to the next scripts opened.
function Library:SetMultipleScripts(enabled)
    enabled = enabled ~= false
    for _, lib in ipairs(Env[SESSIONS_KEY] or {}) do
        if type(lib) == "table" and not lib.Unloaded then
            lib.MultipleScripts, lib.MultipleScriptsAsked = enabled, true
        end
    end
    self.MultipleScripts, self.MultipleScriptsAsked = enabled, true
    self:SaveSettings()
    return enabled
end

function Library:GetOpenScripts()
    local list = {}
    for _, lib in ipairs(Env[SESSIONS_KEY] or {}) do
        if type(lib) == "table" and not lib.Unloaded then list[#list + 1] = lib end
    end
    return list
end

function Library:UnloadOtherScripts()
    local count = 0
    for _, lib in ipairs(self:GetOpenScripts()) do
        if lib ~= self then pcall(lib.Unload, lib) count = count + 1 end
    end
    return count
end

-- Asked once per player; waits until no other dialog is open so it never hides a script's own prompt.
function Window:_askMultipleScripts()
    if Library.MultipleScriptsAsked or Env.__RenLibAskingMultiple then return end
    Env.__RenLibAskingMultiple = true
    task.delay(2, function()
        local started = os.clock()
        while self.ActiveDialog and not self.ActiveDialog.Closed and os.clock() - started < 90 do task.wait(0.5) end
        if Library.Unloaded or Library.MultipleScriptsAsked then Env.__RenLibAskingMultiple = nil return end
        self:Dialog({
            Title = "Open several scripts at once?",
            Content = "Do you want to be able to open as many RenCore scripts as you like at the same time? "
                .. "You can change this any time in Settings > Interface.",
            Actions = {
                {Name = "One at a time", Callback = function() Library:SetMultipleScripts(false) end},
                {Name = "Yes", Primary = true, Callback = function() Library:SetMultipleScripts(true) end},
            },
            OnClose = function() Env.__RenLibAskingMultiple = nil end,
        })
    end)
end

function Library:CreateWindow(options)
    options = options or {}
    if options.ConfigFolder then self.ConfigFolder = CleanName(options.ConfigFolder) or self.ConfigFolder end
    if options.Folder then self.Folder = CleanName(options.Folder) or self.Folder end
    if not self._settingsLoaded then
        self._settingsLoaded = true
        self:LoadSettings()
        local saved = self._loadedSettings or {}
        if options.Theme and not saved.Theme then self:SetTheme(options.Theme) end
        if options.Accent and not saved.Accent then self.AccentOverride = options.Accent; ApplyAccentOverride(); RefreshTheme(false) end
        if options.Font and not saved.Font then self:SetFont(options.Font) end
        if options.MaterialMode == "Frosted" and saved.Transparency == nil then
            self.Transparency = Clamp((options.MaterialIntensity or 12) / 100, 0, 0.6)
        end
        if options.ToggleKey and not saved.ToggleKey then self.ToggleKey = NormalizeKey(options.ToggleKey) end
    end
    self:PrepareAutoloadConfig()

    local win = setmetatable({
        Options = options,
        Name = options.Name or options.Title or "RenLib",
        Tabs = {},
        SearchIndex = {},
        TabListeners = {},
        OrderCounter = 0,
        Compact = false,
        Visible = true,
        Maximized = false,
    }, Window)
    Brand:Load()
    win:_build()
    table.insert(self.Windows, win)
    self.Window = self.Window or win
    win:_createHomeTab()
    win:_createSettingsTab()
    self._settingsReady = true
    task.defer(function()
        if Library.Unloaded then return end
        win:_layout()
        if not win.ActiveTab and win.Tabs[1] then win:SelectTab(win.Tabs[1]) end
    end)
    if options.AskMultipleScripts ~= false then win:_askMultipleScripts() end
    return win
end

function Window:_order()
    self.OrderCounter = self.OrderCounter + 1
    return self.OrderCounter
end

function Window:_build()
    local o = self.Options
    local vp = Viewport()
    local s = math.max(Library.Scale, 0.01)
    local w = o.Width or (typeof(o.Size) == "UDim2" and o.Size.X.Offset) or 800
    local h = o.Height or (typeof(o.Size) == "UDim2" and o.Size.Y.Offset) or 540
    w = math.min(w, vp.X / s - 20)
    h = math.min(h, vp.Y / s - 20)
    self.Size = Vector2.new(w, h)

    -- Each extra script opens slightly offset so windows never sit exactly on top of each other.
    local stack = math.min(Library.StackIndex or 0, 6) * 28
    local host = New("Frame", {
        Name = "RenLibWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, stack, 0.5, stack),
        Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = 10, Parent = ScreenGui,
    })
    self.Host = host
    self.UIScale = ScaleObject(host)

    self.Shadow = New("ImageLabel", {
        Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.new(1, 80, 1, 80),
        BackgroundTransparency = 1, Image = SHADOW_IMAGE, ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450), ZIndex = 1,
        -- The shadow's slice centre is solid, so it fades out as the window turns translucent;
        -- otherwise it shows through the glass as a dark box.
        Theme = {ImageColor3 = "Shadow", ImageTransparency = function() return math.min(1, 0.3 + Library.Transparency * 1.2) end},
        Parent = host,
    })

    local main = New("Frame", {
        Name = "Main", Size = UDim2.fromScale(1, 1), ZIndex = 2,
        Theme = {BackgroundColor3 = "Background", BackgroundTransparency = function() return Library.Transparency end},
        Parent = host,
    })
    Corner(14, main)
    Stroke("Stroke", main, 1, 0.3)
    self.Main = main

    -- Accent wash: scales with the window and fades to nothing vertically, so there is no
    -- hard bottom edge (the old fixed 220px band read as a box once the window was translucent).
    local glow = New("Frame", {Name = "Glow", Size = UDim2.new(1, 0, 0.55, 0), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 1, Parent = main})
    Corner(14, glow)
    New("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.88), NumberSequenceKeypoint.new(0.45, 0.96), NumberSequenceKeypoint.new(1, 1)}),
        Theme = {Color = function(t) return ColorSequence.new(t.Accent, t.Accent2) end},
        Parent = glow,
    })

    -- Sidebar ------------------------------------------------------------
    local sidebar = New("Frame", {
        Name = "Sidebar", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(0, SIDEBAR_W, 1, -16), ZIndex = 3,
        Theme = {BackgroundColor3 = "Sidebar", BackgroundTransparency = SidebarAlpha},
        Parent = main,
    })
    Corner(10, sidebar)
    Stroke("StrokeSoft", sidebar)
    self.Sidebar = sidebar

    local brand = New("Frame", {Name = "Brand", Size = UDim2.new(1, 0, 0, 54), BackgroundTransparency = 1, ZIndex = 2, Parent = sidebar})
    local logoBack, logo = Brand:Slot(brand, 32, 3, ImageId(o.Icon), 9)
    logoBack.Position = UDim2.new(0, 13, 0.5, -16)
    self.LogoTile, self.Logo = logoBack, logo
    self.BrandTitle = Label({Text = self.Name, Position = UDim2.fromOffset(54, 10), Size = UDim2.new(1, -62, 0, 18), Weight = "Bold", TextSize = 15, ZIndex = 3, Parent = brand})
    self.BrandSub = Label({Text = o.Subtitle or ("RenLib " .. Library.Version), Position = UDim2.fromOffset(54, 28), Size = UDim2.new(1, -62, 0, 15),
        TextSize = 12, Weight = "Regular", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = brand})
    New("Frame", {Position = UDim2.new(0, 12, 0, 54), Size = UDim2.new(1, -24, 0, 1), ZIndex = 2, Theme = {BackgroundColor3 = "StrokeSoft"}, Parent = sidebar})

    local footerH = (o.ShowUserProfile == false) and 52 or 62
    local scroll = New("ScrollingFrame", {
        Name = "TabScroll", Position = UDim2.fromOffset(0, 61), Size = UDim2.new(1, 0, 1, -61 - footerH),
        BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 2, Parent = sidebar,
    })
    self.TabScroll = scroll
    local selector = New("Frame", {Name = "Selector", Size = UDim2.new(1, -16, 0, 36), Position = UDim2.fromOffset(8, 0), Visible = false, ZIndex = 1,
        Theme = {BackgroundColor3 = "Element"}, Parent = scroll})
    Corner(8, selector)
    Stroke("StrokeSoft", selector)
    local pill = New("Frame", {Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 4, 0.5, -8), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = selector})
    Corner(UDim.new(1, 0), pill)
    AccentGradient(pill, 90)
    self.Selector = selector
    local tabList = New("Frame", {Name = "List", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 2, Parent = scroll})
    Padding(tabList, 2, 8, 8, 8)
    List(tabList, 3)
    self.TabList = tabList

    local footer = New("Frame", {Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, footerH),
        BackgroundTransparency = 1, ZIndex = 2, Parent = sidebar})
    New("Frame", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 0, 1), ZIndex = 2, Theme = {BackgroundColor3 = "StrokeSoft"}, Parent = footer})
    self.Footer = footer
    if o.ShowUserProfile ~= false then
        local uid = o.ProfileUserId or LocalPlayer.UserId
        local avatar = New("ImageLabel", {
            Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 13, 0.5, -17), ZIndex = 3,
            Image = ImageId(o.ProfileImage) or ("rbxthumb://type=AvatarHeadShot&id=" .. tostring(uid) .. "&w=150&h=150"),
            Theme = {BackgroundColor3 = "Element"}, Parent = footer,
        })
        Corner(UDim.new(1, 0), avatar)
        Stroke("Accent", avatar, 1.5, 0.35)
        local status = New("Frame", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 1, 1, 1), Size = UDim2.fromOffset(10, 10), ZIndex = 4, Theme = {BackgroundColor3 = "Success"}, Parent = avatar})
        Corner(UDim.new(1, 0), status)
        Stroke("Sidebar", status, 2)
        self.Avatar = avatar
        self.ProfileName = Label({Text = o.ProfileTitle or LocalPlayer.DisplayName, Position = UDim2.fromOffset(56, 14), Size = UDim2.new(1, -104, 0, 16),
            Weight = "SemiBold", TextSize = 13, ZIndex = 3, Parent = footer})
        self.ProfileSub = Label({Text = o.ProfileSubtitle or ("@" .. LocalPlayer.Name), Position = UDim2.fromOffset(56, 31), Size = UDim2.new(1, -104, 0, 14),
            TextSize = 11, Weight = "Regular", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = footer})
    end
    local gear, gearImg = IconButton(footer, ImageId(o.SettingsIcon) or Library.Icons.Settings, 32, 3)
    gear.AnchorPoint = Vector2.new(1, 0.5)
    gear.Position = UDim2.new(1, -10, 0.5, 0)
    self.Gear, self.GearImg = gear, gearImg
    gear.MouseButton1Click:Connect(function()
        if self.SettingsTab then self:SelectTab(self.SettingsTab) end
    end)

    -- Content -------------------------------------------------------------
    local content = New("Frame", {Name = "Content", Position = UDim2.fromOffset(SIDEBAR_W + 18, 8), Size = UDim2.new(1, -(SIDEBAR_W + 26), 1, -16),
        BackgroundTransparency = 1, ZIndex = 3, Parent = main})
    self.Content = content
    local topbar = New("Frame", {Name = "Topbar", Size = UDim2.new(1, 0, 0, TOPBAR_H), BackgroundTransparency = 1, ZIndex = 2, Parent = content})
    self.Topbar = topbar
    local menuBtn = IconButton(topbar, Library.Icons.Menu, 32, 3)
    menuBtn.Position = UDim2.new(0, 0, 0.5, -16)
    menuBtn.MouseButton1Click:Connect(function() self:SetSidebarCompact(not self.Compact) end)
    self.MenuButton = menuBtn

    self.TitleLabel = Label({Text = self.Name, Position = UDim2.fromOffset(44, 4), Size = UDim2.new(1, -44, 0, 20), Weight = "Bold", TextSize = 17, ZIndex = 3, Parent = topbar})
    self.PathLabel = Label({Text = "", Position = UDim2.fromOffset(44, 24), Size = UDim2.new(1, -44, 0, 15), TextSize = 12, Weight = "Regular",
        ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = topbar})
    local dragZone = New("Frame", {Name = "DragZone", Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1, ZIndex = 4, Parent = topbar})
    self.DragZone = dragZone

    local cluster = New("Frame", {Name = "Actions", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(0, 32),
        AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 4, Parent = topbar})
    List(cluster, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
    self.Cluster = cluster

    local search = New("Frame", {Name = "Search", Size = UDim2.fromOffset(220, 32), LayoutOrder = 1, ZIndex = 4, Theme = {BackgroundColor3 = "Field"}, Parent = cluster})
    Corner(8, search)
    local searchStroke = Stroke("StrokeSoft", search)
    New("ImageLabel", {Size = UDim2.fromOffset(14, 14), Position = UDim2.new(0, 10, 0.5, -7), BackgroundTransparency = 1, Image = Library.Icons.Search,
        ZIndex = 5, Theme = {ImageColor3 = "Muted"}, Parent = search})
    local searchBox = New("TextBox", {
        Position = UDim2.fromOffset(32, 0), Size = UDim2.new(1, -40, 1, 0), BackgroundTransparency = 1, ClearTextOnFocus = false,
        PlaceholderText = Library.TouchOnly and "Search" or "Search  ·  Ctrl+F", TextSize = 13, Weight = "Medium", TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 5, Theme = {TextColor3 = "Text", PlaceholderColor3 = "Muted"}, Parent = search,
    })
    self.SearchFrame, self.SearchBox = search, searchBox
    search.Visible = o.EnableGlobalSearch ~= false
    searchBox.Focused:Connect(function() Tween(searchStroke, {Color = Theme.Accent}, 0.15) end)
    searchBox.FocusLost:Connect(function(enter)
        Tween(searchStroke, {Color = Theme.StrokeSoft}, 0.2)
        if enter and self.SearchResults and self.SearchResults[1] then
            self:FocusSearchResult(1)
        end
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        self:_runSearch(searchBox.Text)
    end)

    local minBtn = IconButton(cluster, Library.Icons.Minimize, 32, 4)
    minBtn.LayoutOrder = 2
    minBtn.MouseButton1Click:Connect(function() self:Minimize() end)
    -- Maximize / restore glyph is drawn from frames: one square, or two offset squares
    -- once maximized. No asset id to break.
    local maxBtn, maxImg = IconButton(cluster, nil, 32, 4)
    maxBtn.LayoutOrder = 3
    maxImg.Visible = false
    local function glyphSquare(pos, size)
        local sq = New("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1, ZIndex = 5, Parent = maxBtn})
        Corner(2, sq)
        local st = New("UIStroke", {Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Theme = {Color = "SubText"}, Parent = sq})
        return sq, st
    end
    local frontSq, frontStroke = glyphSquare(UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(11, 11))
    local backSq, backStroke = glyphSquare(UDim2.new(0.5, 2, 0.5, -2), UDim2.fromOffset(9, 9))
    backSq.Visible = false
    frontSq.ZIndex = 6
    -- The front square gets a solid fill in "restore" mode so it hides the back square's corner.
    frontSq.BackgroundTransparency = 1
    Bind(frontSq, "BackgroundColor3", "Element")
    self.MaxGlyph = {Front = frontSq, Back = backSq}
    maxBtn.MouseEnter:Connect(function()
        Tween(frontStroke, {Color = Theme.Text}, 0.15)
        Tween(backStroke, {Color = Theme.Text}, 0.15)
        Tween(frontSq, {BackgroundColor3 = Theme.ElementHover}, 0.15)
    end)
    maxBtn.MouseLeave:Connect(function()
        Tween(frontStroke, {Color = Theme.SubText}, 0.2)
        Tween(backStroke, {Color = Theme.SubText}, 0.2)
        Tween(frontSq, {BackgroundColor3 = Theme.Element}, 0.2)
    end)
    Tooltip:Attach(maxBtn, function() return self.Maximized and "Restore size" or "Maximize" end)
    maxBtn.MouseButton1Click:Connect(function() self:SetMaximized(not self.Maximized) end)
    self.MaxButton = maxBtn
    local closeBtn = IconButton(cluster, Library.Icons.Close, 32, 4, true)
    closeBtn.LayoutOrder = 4
    closeBtn.MouseButton1Click:Connect(function()
        if o.ConfirmClose == false then return self:Close() end
        self:Dialog({
            Title = "Close " .. self.Name .. "?",
            Content = "The interface will unload and every keybind and connection it owns will be released.",
            Actions = {{Name = "Cancel"}, {Name = "Unload", Danger = true, Callback = function() self:Close() end}},
        })
    end)

    local pages = New("Frame", {Name = "Pages", Position = UDim2.fromOffset(0, TOPBAR_H + 8), Size = UDim2.new(1, 0, 1, -(TOPBAR_H + 8)),
        BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 2, Parent = content})
    self.Pages = pages

    -- Overlay (popups, dialogs) --------------------------------------------
    local overlay = New("Frame", {Name = "Overlay", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = main})
    self.Overlay = overlay
    local dim = New("TextButton", {Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
        Visible = false, ZIndex = 5, Parent = overlay})
    Corner(14, dim)
    self.Dim = dim
    dim.MouseButton1Click:Connect(function()
        local d = self.ActiveDialog
        if d and d.Dismissible and not d.Closed then d:Close() end
    end)
    local backdrop = New("TextButton", {Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 7, Parent = overlay})
    backdrop.MouseButton1Click:Connect(function() self:ClosePopup() end)
    self.Backdrop = backdrop

    -- Resize grip --------------------------------------------------------
    local grip = New("TextButton", {Name = "Resize", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1, ZIndex = 15, Parent = main})
    for i, p in ipairs({{12, 4}, {8, 8}, {12, 8}, {4, 12}, {8, 12}, {12, 12}}) do
        local d = New("Frame", {Position = UDim2.fromOffset(p[1], p[2]), Size = UDim2.fromOffset(2, 2), ZIndex = 16, Theme = {BackgroundColor3 = "Muted"}, Parent = grip})
        Corner(UDim.new(1, 0), d)
        d.Name = "Dot" .. i
    end
    grip.Visible = o.Resizable ~= false
    self.Grip = grip
    grip.InputBegan:Connect(function(input)
        if not IsPress(input) or self.Maximized then return end
        local start = V2(input.Position)
        local startSize = self.Size
        local startPos = host.Position
        self:ClosePopup()
        BeginDrag(function(p)
            local sc = math.max(Library.Scale, 0.01)
            local d = (p - start) / sc
            local vpNow = Viewport()
            local nw = Clamp(startSize.X + d.X, 520, vpNow.X / sc - 10)
            local nh = Clamp(startSize.Y + d.Y, 360, vpNow.Y / sc - 10)
            self.Size = Vector2.new(nw, nh)
            host.Size = UDim2.fromOffset(nw, nh)
            -- keep the top-left corner pinned while the anchor is centered
            host.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + (nw - startSize.X) * sc / 2, startPos.Y.Scale, startPos.Y.Offset + (nh - startSize.Y) * sc / 2)
        end, function() self:_clamp() end)
    end)

    -- Dragging -------------------------------------------------------------
    local function attachDrag(handle)
        handle.InputBegan:Connect(function(input)
            if not IsPress(input) or self.Maximized then return end
            local start = V2(input.Position)
            local startPos = host.Position
            self:ClosePopup()
            BeginDrag(function(p)
                local d = p - start
                host.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end, function() self:_clamp() end)
        end)
    end
    attachDrag(dragZone)
    attachDrag(brand)

    -- Floating restore button ----------------------------------------------------------
    -- Only shown while the window is hidden, so it never sits on top of the sidebar.
    -- Minimizing shrinks the window into it; tapping it grows the window back out of it.
    self.FloatEnabled = o.MobileButton ~= false
    local mobile = New("Frame", {Name = "RenLibToggle", Position = UDim2.new(0, 16, 0.5, -26), Size = UDim2.fromOffset(52, 52), BackgroundTransparency = 1,
        ZIndex = 160, Visible = false, Parent = ScreenGui})
    ScaleObject(mobile)
    local floatTile = Brand:Slot(mobile, 52, 161, ImageId(o.Icon), 15)
    New("UIStroke", {Thickness = 1.5, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Theme = {Color = "Stroke"}, Parent = floatTile})
    self.FloatPop = New("UIScale", {Scale = 1, Parent = floatTile})
    local floatHit = Hitbox(mobile, 165)
    floatHit.MouseEnter:Connect(function() if self.FloatPop then Tween(self.FloatPop, {Scale = 1.08}, 0.2, Enum.EasingStyle.Back) end end)
    floatHit.MouseLeave:Connect(function() if self.FloatPop then Tween(self.FloatPop, {Scale = 1}, 0.2) end end)
    MakeFloatingDraggable(floatHit, mobile, function() self:Toggle() end)
    self.MobileButton = mobile

    -- Toggle-UI keybind (native, editable in the manager) ----------------------------
    if not Library._toggleBind then
        Library._toggleBind = Keybinds:Register({
            Id = "__ToggleUI", Name = "Toggle interface", Key = Library.ToggleKey, Default = o.ToggleKey or "RightShift",
            Mode = "Press", System = true, Path = "Interface",
            OnPress = function()
                for _, w in ipairs(Library.Windows) do w:Toggle() end
            end,
            OnKeyChanged = function(k)
                Library.ToggleKey = k
                Library:SaveSettings()
            end,
        })
    end

    -- Ctrl+F focuses search ---------------------------------------------------
    Connect(UserInputService.InputBegan, function(input)
        if input.KeyCode == Enum.KeyCode.F and self.Visible and search.Visible
            and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)) then
            task.defer(function() searchBox:CaptureFocus() end)
        end
    end)

    content:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() self:_layout() end)
    self:_onViewport()
    -- entrance
    self.UIScale.Scale = Library.Scale * 0.94
    Tween(self.UIScale, {Scale = Library.Scale}, 0.45, Enum.EasingStyle.Back)
end

function Window:_clamp()
    local host = self.Host
    local vp = Viewport()
    local pos, size = host.AbsolutePosition, host.AbsoluteSize
    local dx, dy = 0, 0
    local margin = 60
    if pos.X + size.X < margin then dx = margin - (pos.X + size.X) end
    if pos.X > vp.X - margin then dx = (vp.X - margin) - pos.X end
    if pos.Y < 0 then dy = -pos.Y end
    if pos.Y > vp.Y - margin then dy = (vp.Y - margin) - pos.Y end
    if dx ~= 0 or dy ~= 0 then
        local p = host.Position
        Tween(host, {Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)}, 0.25)
    end
end

function Window:_onViewport()
    local vp = Viewport()
    local s = math.max(Library.Scale, 0.01)
    if self.Maximized then
        self.Host.Size = UDim2.fromOffset(vp.X / s - 24, vp.Y / s - 24)
    else
        local w = math.min(self.Size.X, vp.X / s - 16)
        local h = math.min(self.Size.Y, vp.Y / s - 16)
        self.Host.Size = UDim2.fromOffset(w, h)
    end
    local narrow = (vp.X / s) < 700
    if narrow and not self.Compact and not self._userExpanded then
        self:SetSidebarCompact(true, true)
    end
    task.defer(function() if self.Host.Parent then self:_clamp() end end)
end

function Window:_layout()
    if not self.Content.Parent then return end
    local s = math.max(Library.Scale, 0.01)
    local width = self.Content.AbsoluteSize.X / s
    local single = width < 590
    if single ~= self.SingleColumn then
        self.SingleColumn = single
        for _, tab in ipairs(self.Tabs) do tab:_applyColumns(single) end
        if self.SettingsTab then self.SettingsTab:_applyColumns(single) end
    end
    if self.Options.EnableGlobalSearch ~= false then
        self.SearchFrame.Visible = width > 360
        self.SearchFrame.Size = UDim2.fromOffset(math.floor(Clamp(width * 0.34, 130, 250)), 32)
    end
    self.MaxButton.Visible = width > 430
    self.PathLabel.Visible = width > 400
    local clusterW = self.Cluster.AbsoluteSize.X / s
    self.DragZone.Size = UDim2.new(1, -(40 + clusterW + 8), 1, 0)
    self.TitleLabel.Size = UDim2.new(1, -(44 + clusterW + 10), 0, 20)
    self.PathLabel.Size = UDim2.new(1, -(44 + clusterW + 10), 0, 15)
    if self.ActiveTab then task.defer(function() self:_moveSelector(self.ActiveTab, true) end) end
end

function Window:SetSidebarCompact(compact, instant)
    self.Compact = compact == true
    if not instant then self._userExpanded = not self.Compact end
    local w = self.Compact and SIDEBAR_COMPACT or SIDEBAR_W
    local t = instant and 0 or 0.32
    Tween(self.Sidebar, {Size = UDim2.new(0, w, 1, -16)}, t)
    Tween(self.Content, {Position = UDim2.fromOffset(w + 18, 8), Size = UDim2.new(1, -(w + 26), 1, -16)}, t)
    local showText = not self.Compact
    self.BrandTitle.Visible = showText
    self.BrandSub.Visible = showText
    if self.ProfileName then
        self.ProfileName.Visible = showText
        self.ProfileSub.Visible = showText
        self.Avatar.Visible = showText
    end
    self.Gear.AnchorPoint = self.Compact and Vector2.new(0.5, 0.5) or Vector2.new(1, 0.5)
    self.Gear.Position = self.Compact and UDim2.fromScale(0.5, 0.5) or UDim2.new(1, -10, 0.5, 0)
    for _, tab in ipairs(self.Tabs) do tab:_applyCompact(self.Compact) end
    for _, cat in ipairs(self.Categories or {}) do cat.Visible = showText end
    task.delay(t + 0.02, function()
        if self.ActiveTab and self.Host.Parent then self:_moveSelector(self.ActiveTab, true) end
    end)
end

function Window:SetSidebarMode(mode)
    self:SetSidebarCompact(mode == "Compact")
end

function Window:_moveSelector(tab, instant)
    local sel = self.Selector
    local btn = tab and tab.Button
    if not btn or not btn.Parent or not btn.Visible then
        sel.Visible = false
        return
    end
    local s = math.max(Library.Scale, 0.01)
    local y = (btn.AbsolutePosition.Y - self.TabList.AbsolutePosition.Y) / s
    local h = btn.AbsoluteSize.Y / s
    local target = UDim2.fromOffset(8, y)
    if not sel.Visible or instant then
        sel.Visible = true
        sel.Position = target
        sel.Size = UDim2.new(1, -16, 0, h)
    else
        Tween(sel, {Position = target, Size = UDim2.new(1, -16, 0, h)}, 0.35, Enum.EasingStyle.Quint)
    end
end

function Window:CreateTabCategory(name)
    self.Categories = self.Categories or {}
    local cat = Label({
        Name = "Category", Text = string.upper(tostring(name)), Size = UDim2.new(1, 0, 0, 26), TextSize = 11, Weight = "Bold",
        TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = self:_order(), ZIndex = 3, Theme = {TextColor3 = "Muted"}, Parent = self.TabList,
    })
    Padding(cat, 0, 0, 4, 10)
    cat.Visible = not self.Compact
    table.insert(self.Categories, cat)
    return cat
end
Window.CreateCategory = Window.CreateTabCategory

function Window:OnTabChanged(fn)
    table.insert(self.TabListeners, fn)
end

function Window:SelectTab(tab)
    if type(tab) == "string" then
        for _, t in ipairs(self.Tabs) do if t.Name == tab then tab = t break end end
    elseif type(tab) == "number" then
        tab = self.Tabs[tab]
    end
    if type(tab) ~= "table" or tab.Window ~= self then return false end
    if self.ActiveTab == tab then return true end
    local prev = self.ActiveTab
    self:ClosePopup()
    if prev then
        prev.Page.Visible = false
        prev:_setActive(false)
    end
    self.ActiveTab = tab
    tab.Page.Visible = true
    tab.Page.Position = UDim2.fromOffset(0, 16)
    Tween(tab.Page, {Position = UDim2.fromOffset(0, 0)}, 0.4, Enum.EasingStyle.Quint)
    tab:_setActive(true)
    self.TitleLabel.Text = tab.Name
    self.PathLabel.Text = tab.Description or (self.Name .. "  ›  " .. tab.Name)
    if tab.Button then
        self:_moveSelector(tab, prev == nil)
        if prev == nil then
            task.delay(0.1, function() if self.ActiveTab == tab then self:_moveSelector(tab, true) end end)
        end
    else
        self.Selector.Visible = false
    end
    local settingsActive = tab == self.SettingsTab
    Tween(self.GearImg, {ImageColor3 = settingsActive and Theme.Accent or Theme.SubText}, 0.2)
    for _, fn in ipairs(self.TabListeners) do SafeCall(fn, tab, prev) end
    return true
end

--// POPUPS -----------------------------------------------------------------------------------
function Window:OpenPopup(frame, anchor, opts)
    opts = opts or {}
    if self.Popup and self.Popup.Frame ~= frame then self:ClosePopup() end
    local fresh = self.Popup == nil
    frame.Parent = self.Overlay
    frame.ZIndex = 8
    frame.Visible = true
    self.Backdrop.Visible = true
    self.Popup = {Frame = frame, OnClose = opts.OnClose, DestroyOnClose = opts.DestroyOnClose}
    local s = math.max(Library.Scale, 0.01)
    local mainPos = self.Main.AbsolutePosition
    local mainSize = self.Main.AbsoluteSize / s
    local ap = (anchor.AbsolutePosition - mainPos) / s
    local as = anchor.AbsoluteSize / s
    local width = opts.Width or math.max(as.X, 190)
    width = math.min(width, mainSize.X - 16)
    local height = math.min(opts.Height or frame.Size.Y.Offset, mainSize.Y - 16)
    frame.Size = UDim2.fromOffset(width, height)
    local x = opts.AlignLeft and ap.X or (ap.X + as.X - width)
    x = Clamp(x, 8, mainSize.X - width - 8)
    local y = ap.Y + as.Y + 6
    if y + height > mainSize.Y - 8 then
        local up = ap.Y - height - 6
        y = (up >= 8) and up or Clamp(y, 8, mainSize.Y - height - 8)
    end
    if fresh then
        frame.Position = UDim2.fromOffset(x, y - 6)
        Tween(frame, {Position = UDim2.fromOffset(x, y)}, 0.25)
    else
        frame.Position = UDim2.fromOffset(x, y)
    end
    return frame
end

function Window:ClosePopup()
    local p = self.Popup
    if not p then return end
    self.Popup = nil
    self.Backdrop.Visible = false
    if p.Frame.Parent then p.Frame.Visible = false end
    if p.OnClose then pcall(p.OnClose) end
    if p.DestroyOnClose then p.Frame:Destroy() end
end

local function PopupFrame(height)
    local f = New("Frame", {Name = "Popup", Size = UDim2.fromOffset(200, height or 200), Visible = false, ZIndex = 8, Theme = {BackgroundColor3 = "Panel"}})
    Corner(10, f)
    Stroke("Stroke", f)
    return f
end

-- Generic searchable list popup (dropdowns, key lists, mode lists).
function Window:ListPopup(anchor, opts)
    local values = opts.Values or {}
    local multi = opts.Multi
    local selected = opts.Selected or {}
    local searchable = opts.Searchable
    if searchable == nil then searchable = #values > 7 end
    local rowH = Library.TouchOnly and 34 or 30
    local listH = math.min(#values, opts.MaxRows or 7) * (rowH + 2) + 8
    if #values == 0 then listH = 40 end
    local height = listH + (searchable and 42 or 0)
    local frame = PopupFrame(height)
    local scroll = New("ScrollingFrame", {
        Position = UDim2.fromOffset(0, searchable and 40 or 0), Size = UDim2.new(1, 0, 1, searchable and -40 or 0),
        BackgroundTransparency = 1, ScrollBarThickness = 3, Theme = {ScrollBarImageColor3 = "Stroke"}, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 9, Parent = frame,
    })
    Padding(scroll, 4, 6, 4, 4)
    List(scroll, 2)
    local rows = {}
    local function isSelected(v)
        if multi then return selected[v] == true end
        return selected == v
    end
    local function paint(row)
        local on = isSelected(row.Value)
        row.Label.TextColor3 = on and Theme.Text or Theme.SubText
        row.Check.Visible = on
        row.Frame.BackgroundTransparency = on and 0 or 1
    end
    for i, v in ipairs(values) do
        local display = opts.Display and opts.Display(v) or tostring(v)
        local row = New("TextButton", {Size = UDim2.new(1, 0, 0, rowH), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 10,
            Theme = {BackgroundColor3 = "Element"}, Parent = scroll})
        Corner(6, row)
        local lbl = Label({Text = display, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -36, 1, 0), TextSize = 13, ZIndex = 11, Parent = row})
        local check = New("ImageLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1, Image = Library.Icons.Check, ZIndex = 11, Theme = {ImageColor3 = "Accent"}, Parent = row})
        local r = {Frame = row, Label = lbl, Check = check, Value = v, Text = string.lower(display)}
        rows[#rows + 1] = r
        paint(r)
        row.MouseEnter:Connect(function() if not isSelected(v) then Tween(row, {BackgroundTransparency = 0.5}, 0.12) end end)
        row.MouseLeave:Connect(function() if not isSelected(v) then Tween(row, {BackgroundTransparency = 1}, 0.15) end end)
        row.MouseButton1Click:Connect(function()
            if multi then
                selected[v] = not selected[v] or nil
                for _, rr in ipairs(rows) do paint(rr) end
                if opts.OnPick then opts.OnPick(v, selected) end
            else
                selected = v
                if opts.OnPick then opts.OnPick(v) end
                self:ClosePopup()
            end
        end)
    end
    if #values == 0 then
        Label({Text = opts.EmptyText or "Nothing here yet", Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center,
            TextSize = 13, ZIndex = 10, Theme = {TextColor3 = "Muted"}, Parent = scroll})
    end
    if searchable then
        local box = New("Frame", {Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 30), ZIndex = 9, Theme = {BackgroundColor3 = "Field"}, Parent = frame})
        Corner(7, box)
        Stroke("StrokeSoft", box)
        local input = New("TextBox", {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), BackgroundTransparency = 1, ClearTextOnFocus = false,
            PlaceholderText = "Search...", TextSize = 13, Weight = "Medium", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10,
            Theme = {TextColor3 = "Text", PlaceholderColor3 = "Muted"}, Parent = box})
        input:GetPropertyChangedSignal("Text"):Connect(function()
            local q = string.lower(input.Text)
            for _, r in ipairs(rows) do r.Frame.Visible = q == "" or string.find(r.Text, q, 1, true) ~= nil end
        end)
        if not Library.TouchOnly then task.defer(function() if input.Parent then input:CaptureFocus() end end) end
    end
    self:OpenPopup(frame, anchor, {Width = opts.Width, Height = height, DestroyOnClose = true, OnClose = opts.OnClose})
    return frame
end

--// DIALOGS ----------------------------------------------------------------------------------
function Window:Dialog(o)
    o = o or {}
    self:ClosePopup()
    if self.ActiveDialog then self.ActiveDialog:Close(true) end
    local dim = self.Dim
    dim.Visible = true
    Tween(dim, {BackgroundTransparency = 0.45}, 0.25)
    local s = math.max(Library.Scale, 0.01)
    local maxW = self.Main.AbsoluteSize.X / s - 40
    local card = New("Frame", {
        Name = "Dialog", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(math.min(o.Width or 400, maxW), 0), AutomaticSize = Enum.AutomaticSize.Y,
        ZIndex = 6, Theme = {BackgroundColor3 = "Panel"}, Parent = self.Overlay,
    })
    Corner(12, card)
    Stroke("Stroke", card)
    local pop = New("UIScale", {Scale = 0.92, Parent = card})
    Tween(pop, {Scale = 1}, 0.35, Enum.EasingStyle.Back)
    Padding(card, 18, 18, 16, 18)
    List(card, 10)
    Label({Text = o.Title or "Confirm", Size = UDim2.new(1, 0, 0, 22), Weight = "Bold", TextSize = 17, LayoutOrder = 1, ZIndex = 7, Parent = card})
    if o.Content and o.Content ~= "" then
        Label({Text = o.Content, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Weight = "Regular",
            TextSize = 14, LayoutOrder = 2, ZIndex = 7, Theme = {TextColor3 = "SubText"}, Parent = card})
    end
    local dialog = {Card = card, Closed = false}
    local body = New("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3, ZIndex = 7, Parent = card})
    List(body, 8)
    dialog.Body = body
    if o.Build then o.Build(body, dialog) end

    function dialog:Close(immediate)
        if self.Closed then return end
        self.Closed = true
        if o.OnClose then SafeCall(o.OnClose) end
        local winSelf = o.__window
        if winSelf and winSelf.ActiveDialog == self then winSelf.ActiveDialog = nil end
        if immediate then
            card:Destroy()
            return
        end
        Tween(pop, {Scale = 0.95}, 0.15)
        Tween(dim, {BackgroundTransparency = 1}, 0.2)
        task.delay(0.16, function() card:Destroy() end)
        task.delay(0.2, function()
            if winSelf and not winSelf.ActiveDialog then dim.Visible = false end
        end)
    end
    o.__window = self

    local actions = o.Actions or {{Name = "OK", Primary = true}}
    if #actions > 0 then
        local row = New("Frame", {Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, LayoutOrder = 4, ZIndex = 7, Parent = card})
        List(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
        for i, a in ipairs(actions) do
            local b = ActionButton({Text = a.Name or a.Title or "OK", Height = 32, Primary = a.Primary, Danger = a.Danger, LayoutOrder = i, ZIndex = 8, Parent = row})
            b.MouseButton1Click:Connect(function()
                if a.Validate then
                    local ok = a.Validate()
                    if not ok then return end
                end
                SafeCall(a.Callback)
                if a.Close ~= false then dialog:Close() end
            end)
        end
    end
    dialog.Dismissible = o.Dismissible ~= false
    self.ActiveDialog = dialog
    return dialog
end

function Window:Prompt(o)
    o = o or {}
    local box, err
    local function submit()
        local value = box.Text
        if o.Validate then
            local ok, msg = o.Validate(value)
            if not ok then
                err.Text = msg or "Invalid value"
                err.Visible = true
                return false
            end
        end
        SafeCall(o.Callback, value)
        return true
    end
    local dialog
    dialog = self:Dialog({
        Title = o.Title or "Enter a value",
        Content = o.Content,
        Width = o.Width,
        Build = function(body)
            local field = New("Frame", {Size = UDim2.new(1, 0, 0, 36), ZIndex = 8, Theme = {BackgroundColor3 = "Field"}, Parent = body})
            Corner(8, field)
            local st = Stroke("Stroke", field)
            box = New("TextBox", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, ClearTextOnFocus = false,
                Text = o.Default or "", PlaceholderText = o.Placeholder or "", TextSize = 14, Weight = "Medium", TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 9, Theme = {TextColor3 = "Text", PlaceholderColor3 = "Muted"}, Parent = field})
            box.Focused:Connect(function() Tween(st, {Color = Theme.Accent}, 0.15) end)
            box.FocusLost:Connect(function(enter)
                Tween(st, {Color = Theme.Stroke}, 0.2)
                if enter and submit() then dialog:Close() end
            end)
            err = Label({Text = "", Size = UDim2.new(1, 0, 0, 16), TextSize = 12, Visible = false, ZIndex = 8, Theme = {TextColor3 = "Error"}, Parent = body})
            if not Library.TouchOnly then task.defer(function() if box.Parent then box:CaptureFocus() end end) end
        end,
        Actions = {
            {Name = o.CancelText or "Cancel"},
            {Name = o.ConfirmText or "Confirm", Primary = true, Validate = submit},
        },
    })
    return dialog
end

function Window:Notify(o, c, d) return Library:Notify(o, c, d) end

--// VISIBILITY ----------------------------------------------------------------------------------
-- Centre of the floating button in ScreenGui space (what a Position offset means).
function Window:_floatCenter()
    local b = self.MobileButton
    if not (b and b.Parent and self.FloatEnabled) then return nil end
    local p = b.AbsolutePosition + b.AbsoluteSize / 2 - ScreenGui.AbsolutePosition
    return p
end

function Window:_showFloat(show)
    local b, pop = self.MobileButton, self.FloatPop
    if not b then return end
    self._floatToken = (self._floatToken or 0) + 1
    local token = self._floatToken
    if show and self.FloatEnabled then
        b.Visible = true
        pop.Scale = 0.3
        Tween(pop, {Scale = 1}, 0.4, Enum.EasingStyle.Back)
    elseif b.Visible then
        Tween(pop, {Scale = 0.3}, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        task.delay(0.16, function()
            if self._floatToken == token then b.Visible = false; pop.Scale = 1 end
        end)
    end
end

function Window:SetFloatingButton(enabled)
    self.FloatEnabled = enabled ~= false
    if not self.Visible then self:_showFloat(self.FloatEnabled) end
end

function Window:SetVisible(visible)
    visible = visible ~= false
    if visible == self.Visible then return end
    self.Visible = visible
    self._visToken = (self._visToken or 0) + 1
    local token = self._visToken
    local host, scale = self.Host, self.UIScale
    if visible then
        local from = self._shrunkToFloat and self:_floatCenter()
        local to = self._restorePos or host.Position
        host.Visible = true
        if from and not Library.ReducedMotion then
            -- grow back out of the floating button
            host.Position = UDim2.fromOffset(from.X, from.Y)
            scale.Scale = Library.Scale * 0.06
            Tween(host, {Position = to}, 0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            Tween(scale, {Scale = Library.Scale}, 0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        else
            host.Position = to
            scale.Scale = Library.Scale * 0.96
            Tween(scale, {Scale = Library.Scale}, 0.28, Enum.EasingStyle.Quint)
        end
        self._shrunkToFloat = false
        self:_showFloat(false)
    else
        self:ClosePopup()
        Tooltip:Hide()
        self._restorePos = host.Position
        local target = self:_floatCenter()
        local duration = 0.16
        if target and not Library.ReducedMotion then
            -- shrink into the floating button
            duration = 0.3
            self._shrunkToFloat = true
            Tween(host, {Position = UDim2.fromOffset(target.X, target.Y)}, duration, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
            Tween(scale, {Scale = Library.Scale * 0.06}, duration, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        else
            self._shrunkToFloat = target ~= nil
            Tween(scale, {Scale = Library.Scale * 0.96}, duration, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
        end
        if self.FloatEnabled then
            task.delay(duration * 0.55, function()
                if self._visToken == token then self:_showFloat(true) end
            end)
        end
        task.delay(duration, function()
            if self._visToken ~= token then return end
            host.Visible = false
            scale.Scale = Library.Scale
            host.Position = self._restorePos
        end)
    end
end

function Window:Toggle() self:SetVisible(not self.Visible) end
function Window:Restore() self:SetVisible(true) end

function Window:Minimize()
    self:SetVisible(false)
    if not self._minimizeHinted then
        self._minimizeHinted = true
        local key = Library._toggleBind and Keybinds.Display(Library._toggleBind.Key) or "RightShift"
        local content
        if self.FloatEnabled then
            content = (Library.IsTouch and "Tap" or "Click") .. " the floating button" .. (Library.TouchOnly and "" or (" or press " .. key)) .. " to bring it back."
        else
            content = "Press " .. key .. " to bring it back."
        end
        Library:Notify({Title = "Interface hidden", Content = content, Duration = 4})
    end
end

function Window:_maxSize()
    local vp = Viewport()
    local s = math.max(Library.Scale, 0.01)
    return UDim2.fromOffset(vp.X / s - 24, vp.Y / s - 24)
end

function Window:SetMaximized(maximized)
    maximized = maximized == true
    if maximized == self.Maximized then return end
    self:ClosePopup()
    self.Maximized = maximized
    if maximized then
        self._restore = {Position = self.Host.Position}
        Tween(self.Host, {Position = UDim2.fromScale(0.5, 0.5), Size = self:_maxSize()}, 0.35)
    else
        local r = self._restore or {Position = UDim2.fromScale(0.5, 0.5)}
        Tween(self.Host, {Position = r.Position, Size = UDim2.fromOffset(self.Size.X, self.Size.Y)}, 0.35)
        task.delay(0.36, function() if not self.Maximized and self.Host.Parent then self:_clamp() end end)
    end
    if self.Grip then self.Grip.Visible = (not maximized) and self.Options.Resizable ~= false end
    if self.MaxGlyph then
        local g = self.MaxGlyph
        g.Back.Visible = maximized
        g.Front.Size = maximized and UDim2.fromOffset(9, 9) or UDim2.fromOffset(11, 11)
        g.Front.Position = maximized and UDim2.new(0.5, -2, 0.5, 2) or UDim2.fromScale(0.5, 0.5)
        g.Front.BackgroundTransparency = maximized and SurfaceAlpha() or 1
    end
end

function Window:SetSize(w, h)
    if typeof(w) == "Vector2" then w, h = w.X, w.Y elseif typeof(w) == "UDim2" then w, h = w.X.Offset, w.Y.Offset end
    self.Size = Vector2.new(w, h)
    self:_onViewport()
end

function Window:Center() Tween(self.Host, {Position = UDim2.fromScale(0.5, 0.5)}, 0.3) end

function Window:SetTitle(t)
    self.Name = tostring(t)
    self.BrandTitle.Text = self.Name
    if self.ActiveTab then self.PathLabel.Text = self.ActiveTab.Description or (self.Name .. "  ›  " .. self.ActiveTab.Name) end
end
function Window:SetSubtitle(t) self.BrandSub.Text = tostring(t) end
function Window:SetIcon(icon)
    local id = ImageId(icon)
    local old = self.LogoTile
    local tile, logo = Brand:Slot(old.Parent, 32, 3, id, 9)
    tile.Position = old.Position
    old:Destroy()
    self.LogoTile, self.Logo = tile, logo
end

function Window:SetProfile(o)
    o = o or {}
    if self.ProfileName then
        if o.Title then self.ProfileName.Text = tostring(o.Title) end
        if o.Subtitle then self.ProfileSub.Text = tostring(o.Subtitle) end
        if o.Avatar then self.Avatar.Image = ImageId(o.Avatar) or self.Avatar.Image end
    end
end

function Window:GetLayoutDiagnostics() return true, {} end
function Window:ShowKeybindManager() Keybinds:Show(self) end

function Window:Close()
    Library:Unload()
end
Window.Destroy = Window.Close

--// SEARCH ---------------------------------------------------------------------------------------
function Window:_index(entry)
    table.insert(self.SearchIndex, entry)
end

function Window:_runSearch(text)
    local q = string.lower((string.gsub(text or "", "^%s+", "")))
    q = string.gsub(q, "%s+$", "")
    if q == "" then
        self.SearchResults = nil
        if self.Popup and self.Popup.Frame == self.SearchPopup then self:ClosePopup() end
        return
    end
    local results = {}
    local alive = {}
    for _, e in ipairs(self.SearchIndex) do
        if e.Holder and e.Holder.Parent then
            alive[#alive + 1] = e
            if #results < 8 then
                local hay = string.lower(e.Name .. " " .. (e.Description or "") .. " " .. (e.Section or "") .. " " .. (e.Tab and e.Tab.Name or ""))
                if string.find(hay, q, 1, true) then results[#results + 1] = e end
            end
        end
    end
    self.SearchIndex = alive
    self.SearchResults = results
    self:_showSearchResults(results)
end

function Window:_showSearchResults(results)
    local popup = self.SearchPopup
    if not popup then
        popup = PopupFrame(100)
        local scroll = New("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 9, Parent = popup})
        Padding(scroll, 5, 5, 5, 5)
        List(scroll, 2)
        popup:SetAttribute("Search", true)
        self.SearchPopup = popup
        self.SearchScroll = scroll
    end
    for _, c in ipairs(self.SearchScroll:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    local rowH = 42
    if #results == 0 then
        Label({Text = "No matching controls", Size = UDim2.new(1, 0, 0, 34), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13,
            ZIndex = 10, Theme = {TextColor3 = "Muted"}, Parent = self.SearchScroll})
    end
    for i, e in ipairs(results) do
        local row = New("TextButton", {Size = UDim2.new(1, 0, 0, rowH), BackgroundTransparency = i == 1 and 0.4 or 1, LayoutOrder = i, ZIndex = 10,
            Theme = {BackgroundColor3 = "Element"}, Parent = self.SearchScroll})
        Corner(7, row)
        Label({Text = e.Name, Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 17), Weight = "SemiBold", TextSize = 13, ZIndex = 11, Parent = row})
        Label({Text = (e.Tab and e.Tab.Name or "") .. "  ›  " .. (e.Section or "") .. "  ·  " .. (e.Kind or ""), Position = UDim2.fromOffset(10, 22),
            Size = UDim2.new(1, -20, 0, 14), TextSize = 11, Weight = "Regular", ZIndex = 11, Theme = {TextColor3 = "SubText"}, Parent = row})
        row.MouseEnter:Connect(function() Tween(row, {BackgroundTransparency = 0}, 0.12) end)
        row.MouseLeave:Connect(function() Tween(row, {BackgroundTransparency = i == 1 and 0.4 or 1}, 0.15) end)
        row.MouseButton1Click:Connect(function() self:FocusSearchResult(i) end)
    end
    local height = math.max(#results, 1) * (rowH + 2) + 10
    self:OpenPopup(popup, self.SearchFrame, {Width = 320, Height = math.min(height, 300)})
end

function Window:SetSearch(text)
    self.SearchBox.Text = tostring(text or "")
end

function Window:ClearSearch()
    self.SearchBox.Text = ""
end

function Window:FocusSearchResult(index)
    local e = self.SearchResults and self.SearchResults[index or 1]
    if not e then return false end
    self:ClosePopup()
    self:SelectTab(e.Tab)
    if e.Reveal then e.Reveal() end
    task.delay(0.05, function()
        local holder = e.Holder
        if not holder.Parent then return end
        local page = e.Tab.Page
        local s = math.max(Library.Scale, 0.01)
        local y = (holder.AbsolutePosition.Y - page.AbsolutePosition.Y) / s + page.CanvasPosition.Y - 24
        local maxY = math.max(page.AbsoluteCanvasSize.Y / s - page.AbsoluteSize.Y / s, 0)
        Tween(page, {CanvasPosition = Vector2.new(0, Clamp(y, 0, maxY))}, 0.45)
        local target = e.Row or holder
        local glow = New("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Thickness = 2, Theme = {Color = "Accent"}, Parent = target})
        task.delay(0.5, function()
            Tween(glow, {Transparency = 1}, 1.2)
            task.delay(1.25, function() glow:Destroy() end)
        end)
    end)
    return true
end

--// TABS -------------------------------------------------------------------------------------------
function Window:CreateTab(a, b)
    local o = type(a) == "table" and a or {Name = tostring(a or "Tab"), Icon = b}
    local tab = setmetatable({
        Window = self, Name = o.Name or o.Title or "Tab", Icon = ImageId(o.Icon), Description = o.Description,
        Sections = {}, System = o.System,
    }, Tab)

    if not o.NoButton then
        local btn = New("Frame", {Name = tab.Name, Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, LayoutOrder = self:_order(), ZIndex = 3, Parent = self.TabList})
        tab.Button = btn
        if tab.Icon then
            tab.IconLabel = New("ImageLabel", {Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, 13, 0.5, -9), BackgroundTransparency = 1, Image = tab.Icon,
                ZIndex = 4, Theme = {ImageColor3 = "SubText"}, Parent = btn})
        else
            tab.IconLabel = Label({Text = string.upper(string.sub(tab.Name, 1, 1)), Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0, 13, 0.5, -9),
                TextXAlignment = Enum.TextXAlignment.Center, Weight = "Bold", TextSize = 14, ZIndex = 4, Theme = {TextColor3 = "SubText"}, Parent = btn})
        end
        tab.TextLabel = Label({Text = tab.Name, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -50, 1, 0), TextSize = 14, ZIndex = 4,
            Theme = {TextColor3 = "SubText"}, Parent = btn})
        local hit = Hitbox(btn, 6)
        Tooltip:Attach(hit, function() return self.Compact and tab.Name or nil end)
        hit.MouseEnter:Connect(function()
            if self.ActiveTab ~= tab then Tween(tab.TextLabel, {TextColor3 = Theme.Text}, 0.15) end
        end)
        hit.MouseLeave:Connect(function()
            if self.ActiveTab ~= tab then Tween(tab.TextLabel, {TextColor3 = Theme.SubText}, 0.2) end
        end)
        hit.MouseButton1Click:Connect(function() self:SelectTab(tab) end)
        tab:_applyCompact(self.Compact)
    end

    local page = New("ScrollingFrame", {
        Name = tab.Name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageTransparency = 0.2,
        Theme = {ScrollBarImageColor3 = "Stroke"}, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, ZIndex = 2, Parent = self.Pages,
    })
    Padding(page, 2, 10, 14, 2)
    List(page, 10)
    tab.Page = page
    tab.Full = New("Frame", {Name = "Full", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 2, Parent = page})
    List(tab.Full, 10)
    tab.Columns = New("Frame", {Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 2, Parent = page})
    tab.ColumnLayout = List(tab.Columns, 10, Enum.FillDirection.Horizontal)
    tab.Left = New("Frame", {Name = "Left", Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 2, Parent = tab.Columns})
    List(tab.Left, 10)
    tab.Right = New("Frame", {Name = "Right", Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 2, Parent = tab.Columns})
    List(tab.Right, 10)
    tab.LeftCount, tab.RightCount = 0, 0
    tab:_applyColumns(self.SingleColumn)
    page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
        if self.Popup and self.Popup.Frame ~= self.SearchPopup then self:ClosePopup() end
    end)

    if not o.System then
        table.insert(self.Tabs, tab)
        if not self.ActiveTab then task.defer(function() if not self.ActiveTab then self:SelectTab(tab) end end) end
    end
    return tab
end

function Tab:_applyColumns(single)
    if single then
        self.ColumnLayout.FillDirection = Enum.FillDirection.Vertical
        self.Left.Size = UDim2.new(1, 0, 0, 0)
        self.Right.Size = UDim2.new(1, 0, 0, 0)
    else
        self.ColumnLayout.FillDirection = Enum.FillDirection.Horizontal
        self.Left.Size = UDim2.new(0.5, -5, 0, 0)
        self.Right.Size = UDim2.new(0.5, -5, 0, 0)
    end
    self.Right.Visible = self.RightCount > 0 or not single
    self.Columns.Visible = (self.LeftCount + self.RightCount) > 0
end

function Tab:_applyCompact(compact)
    if not self.Button then return end
    self.TextLabel.Visible = not compact
    if self.Badge then self.Badge.Visible = not compact and self.Badge:GetAttribute("On") == true end
    self.IconLabel.Position = compact and UDim2.new(0.5, -9, 0.5, -9) or UDim2.new(0, 13, 0.5, -9)
end

function Tab:_setActive(active)
    if self.TextLabel then
        Tween(self.TextLabel, {TextColor3 = active and Theme.Text or Theme.SubText}, 0.2)
        local prop = self.IconLabel:IsA("ImageLabel") and "ImageColor3" or "TextColor3"
        Tween(self.IconLabel, {[prop] = active and Theme.Accent or Theme.SubText}, 0.2)
    end
end

function Tab:Select() return self.Window:SelectTab(self) end
Tab.Activate = Tab.Select

function Tab:SetName(name)
    self.Name = tostring(name)
    if self.TextLabel then self.TextLabel.Text = self.Name end
    if self.Window.ActiveTab == self then self.Window.TitleLabel.Text = self.Name end
end

function Tab:SetIcon(icon)
    local id = ImageId(icon)
    if id and self.IconLabel and self.IconLabel:IsA("ImageLabel") then self.IconLabel.Image = id end
end

function Tab:SetBadge(text)
    if not self.Button then return end
    if not self.Badge then
        -- The gradient lives on the pill frame only. (A UIGradient on a TextLabel also tints
        -- its text, which made the badge text vanish into the pill.)
        self.Badge = New("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(0, 18),
            AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = self.Button})
        Corner(UDim.new(1, 0), self.Badge)
        AccentGradient(self.Badge)
        Padding(self.Badge, 0, 7, 0, 7)
        self.BadgeText = Label({Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 10, Weight = "Bold",
            TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.None, ZIndex = 6, Theme = {TextColor3 = "AccentText"}, Parent = self.Badge})
    end
    local on = text ~= nil and text ~= false and tostring(text) ~= ""
    self.Badge:SetAttribute("On", on)
    self.BadgeText.Text = on and string.upper(tostring(text)) or ""
    self.Badge.Visible = on and not self.Window.Compact
end

function Tab:SetVisible(visible)
    if self.Button then self.Button.Visible = visible ~= false end
    if visible == false and self.Window.ActiveTab == self then
        for _, t in ipairs(self.Window.Tabs) do
            if t ~= self and (not t.Button or t.Button.Visible) then self.Window:SelectTab(t) break end
        end
    end
end

function Tab:Destroy()
    self:SetVisible(false)
    if self.Button then self.Button:Destroy() end
    self.Page:Destroy()
    for i, t in ipairs(self.Window.Tabs) do
        if t == self then table.remove(self.Window.Tabs, i) break end
    end
end

--// SECTIONS + CONTAINERS -------------------------------------------------------------------------
local ROW_H = Library.TouchOnly and 40 or 36
local Section = setmetatable({}, {__index = Container})
Section.__index = Section

local function NestSetVisibility(ctrl)
    if not ctrl.Nest then return end
    if ctrl.NestOverride ~= nil then
        ctrl.Nest.Visible = ctrl.NestOverride
    elseif ctrl.Kind == "Toggle" then
        ctrl.Nest.Visible = ctrl.Value == true
    else
        ctrl.Nest.Visible = true
    end
end

function Tab:CreateSection(a)
    local o = type(a) == "table" and a or {Name = a}
    local win = self.Window
    local side = o.Side or o.Column or "Auto"
    if side == 1 then side = "Left" elseif side == 2 then side = "Right" end
    local column
    if side == "Full" then
        column = self.Full
    elseif side == "Right" then
        column = self.Right
        self.RightCount = self.RightCount + 1
    elseif side == "Left" then
        column = self.Left
        self.LeftCount = self.LeftCount + 1
    elseif self.LeftCount <= self.RightCount then
        column = self.Left
        self.LeftCount = self.LeftCount + 1
    else
        column = self.Right
        self.RightCount = self.RightCount + 1
    end
    self:_applyColumns(win.SingleColumn)

    local card = New("Frame", {
        Name = o.Name or "Section", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = win:_order(), ZIndex = 2,
        Theme = {BackgroundColor3 = "Panel", BackgroundTransparency = CardAlpha}, Parent = column,
    })
    Corner(10, card)
    Stroke("StrokeSoft", card)
    Padding(card, 12, 12, 12, 12)
    List(card, 10)

    local section = setmetatable({
        Window = win, Tab = self, Card = card, Name = o.Name or "", SectionName = (o.Name ~= nil and o.Name ~= "") and o.Name or self.Name, Collapsed = false,
    }, Section)

    if o.Name and o.Name ~= "" then
        local header = New("Frame", {Name = "Header", Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 3, Parent = card})
        local x = 0
        local icon = ImageId(o.Icon)
        if icon then
            New("ImageLabel", {Size = UDim2.fromOffset(16, 16), Position = UDim2.new(0, 0, 0.5, -8), BackgroundTransparency = 1, Image = icon,
                ZIndex = 4, Theme = {ImageColor3 = "Accent"}, Parent = header})
            x = 24
        else
            local bar = New("Frame", {Size = UDim2.fromOffset(3, 14), Position = UDim2.new(0, 0, 0.5, -7), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = header})
            Corner(UDim.new(1, 0), bar)
            AccentGradient(bar, 90)
            x = 11
        end
        section.TitleLabel = Label({Text = o.Name, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -(x + 26), 1, 0), Weight = "Bold", TextSize = 14, ZIndex = 4, Parent = header})
        if o.Collapsible ~= false then
            local chevron = New("ImageLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1, Image = Library.Icons.ChevronDown, ZIndex = 4, Theme = {ImageColor3 = "Muted"}, Parent = header})
            section.Chevron = chevron
            local hit = Hitbox(header, 5)
            hit.MouseButton1Click:Connect(function() section:SetCollapsed(not section.Collapsed) end)
            hit.MouseEnter:Connect(function() Tween(chevron, {ImageColor3 = Theme.Text}, 0.15) end)
            hit.MouseLeave:Connect(function() Tween(chevron, {ImageColor3 = Theme.Muted}, 0.2) end)
        end
        if o.Description then
            Label({Text = o.Description, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 12,
                Weight = "Regular", LayoutOrder = 1, ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = card})
        end
    end

    local content = New("Frame", {Name = "Content", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = 2, ZIndex = 2, Parent = card})
    List(content, 6)
    section.Content = content
    table.insert(self.Sections, section)
    if o.Collapsed then section:SetCollapsed(true, true) end
    return section
end
Tab.AddSection = Tab.CreateSection

-- Controls created straight on a tab land in an implicit full-width section.
local function implicitSection(tab)
    if not tab._implicit then tab._implicit = tab:CreateSection({Side = "Full", Name = ""}) end
    return tab._implicit
end

function Section:SetCollapsed(collapsed, instant)
    self.Collapsed = collapsed == true
    self.Content.Visible = not self.Collapsed
    if self.Chevron then Tween(self.Chevron, {Rotation = self.Collapsed and -90 or 0}, instant and 0 or 0.25) end
end
function Section:Collapse() self:SetCollapsed(true) end
function Section:Expand() self:SetCollapsed(false) end
function Section:SetName(n) if self.TitleLabel then self.TitleLabel.Text = tostring(n) end end
function Section:SetVisible(v) self.Card.Visible = v ~= false end
function Section:Destroy() self.Card:Destroy() end
function Section:_reveal() if self.Collapsed then self:SetCollapsed(false) end end

function Container:_reveal()
    if self.Parent and self.Parent._reveal then self.Parent:_reveal() end
end

--// CONTROL BASE --------------------------------------------------------------------------------------
function Container:_holder(kind, o)
    local holder = New("Frame", {
        Name = tostring(o.Name or o.Title or kind), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = self.Window:_order(), ZIndex = 2, Parent = self.Content,
    })
    List(holder, 6)
    return setmetatable({
        Kind = kind, Window = self.Window, Tab = self.Tab, Container = self, Holder = holder,
        Name = tostring(o.Name or o.Title or o.Text or kind), Description = o.Description or o.Desc, Flag = o.Flag,
        ChangedListeners = {}, Locked = false, Visible = true, TooltipText = o.Tooltip, IgnoreConfig = o.IgnoreConfig or o.NoSave,
    }, Control)
end

function Container:_register(ctrl)
    local container = self
    self.Window:_index({
        Name = ctrl.Name, Description = ctrl.Description, Section = self.SectionName, Tab = self.Tab, Holder = ctrl.Holder,
        Row = ctrl.Row, Kind = ctrl.Kind, Reveal = function() container:_reveal() end,
    })
    if ctrl.Flag then
        Library.Flags[ctrl.Flag] = (ctrl.Get and ctrl:Get()) or ctrl.Value
        Library:RegisterOption(ctrl.Flag, ctrl)
    end
    return ctrl
end

-- Standard row: title + optional description on the left, a widget area on the right.
function Container:_row(ctrl, opts)
    opts = opts or {}
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = ctrl.Holder})
    Corner(8, row)
    ctrl.RowStroke = Stroke("StrokeSoft", row)
    Padding(row, 0, 12, opts.Bottom or 0, 12)
    local minH = opts.Height or ROW_H
    local rs, rw = opts.RightScale or 0, opts.RightWidth or 0
    local text = New("Frame", {Name = "Text", Size = UDim2.new(1 - rs, -(rw + ((rw > 0 or rs > 0) and 10 or 0)), 0, minH), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = row})
    Padding(text, 8, 0, 8, 0)
    List(text, 2, nil, nil, Enum.VerticalAlignment.Center)
    ctrl.TitleLabel = Label({Text = ctrl.Name, Size = UDim2.new(1, 0, 0, 17), TextSize = 14, LayoutOrder = 1, ZIndex = 3, Parent = text})
    ctrl.DescLabel = Label({Text = ctrl.Description or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        TextSize = 12, Weight = "Regular", LayoutOrder = 2, Visible = (ctrl.Description or "") ~= "", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = text})
    ctrl.Row, ctrl.TextFrame = row, text
    ctrl.RowRight = {Scale = rs, Width = rw}
    return row
end

function Container:_hover(ctrl, target)
    target = target or ctrl.Row
    Tooltip:Attach(target, function() return ctrl.TooltipText end)
    target.MouseEnter:Connect(function()
        if not ctrl.Locked and not ctrl.Primary then Tween(ctrl.Row, {BackgroundColor3 = Theme.ElementHover}, 0.15) end
    end)
    target.MouseLeave:Connect(function()
        if not ctrl.Primary then Tween(ctrl.Row, {BackgroundColor3 = Theme.Element}, 0.2) end
    end)
end

local function RowHit(row)
    local hit = Hitbox(row, 6)
    hit.Size = UDim2.new(1, 24, 1, 0)
    hit.Position = UDim2.fromOffset(-12, 0)
    return hit
end

local function Overlay(ctrl, name)
    local parent = ctrl.Row or ctrl.Holder
    local ov = New("TextButton", {Name = name, Size = UDim2.new(1, 24, 1, 0), Position = UDim2.fromOffset(-12, 0), Visible = false, ZIndex = 30,
        BackgroundTransparency = 0.3, Theme = {BackgroundColor3 = "Panel"}, Parent = parent})
    Corner(8, ov)
    local text = Label({Name = "Text", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(1, -24, 0, 16),
        TextXAlignment = Enum.TextXAlignment.Right, TextSize = 12, Weight = "SemiBold", ZIndex = 31, Theme = {TextColor3 = "SubText"}, Parent = ov})
    return ov, text
end

function Control:SetVisible(v)
    self.Visible = v ~= false
    self.Holder.Visible = self.Visible
    return self
end

function Control:SetLocked(locked, reason)
    self.Locked = locked == true
    if not self.LockOverlay then self.LockOverlay, self.LockText = Overlay(self, "Lock") end
    self.LockText.Text = "Locked" .. (reason and ("  ·  " .. tostring(reason)) or "")
    self.LockOverlay.Visible = self.Locked
    if self.Bind then self.Bind.Locked = self.Locked end
    return self
end
function Control:Lock(reason) return self:SetLocked(true, reason) end
function Control:Unlock() return self:SetLocked(false) end

function Control:SetLoading(loading, message)
    self.Loading = loading == true
    if not self.LoadOverlay then self.LoadOverlay, self.LoadText = Overlay(self, "Loading") end
    self.LoadOverlay.Visible = self.Loading
    self.LoadText.Text = message or "Loading..."
    if self.Loading and not self.SpinnerObj then
        self.SpinnerObj = Spinner(self.LoadOverlay, 16, 32)
        self.SpinnerObj.AnchorPoint = Vector2.new(0, 0.5)
        self.SpinnerObj.Position = UDim2.new(0, 14, 0.5, 0)
    elseif not self.Loading and self.SpinnerObj then
        self.SpinnerObj:Destroy()
        self.SpinnerObj = nil
    end
    return self
end

function Control:SetTooltip(t) self.TooltipText = t; return self end
function Control:SetName(t)
    self.Name = tostring(t)
    if self.TitleLabel then self.TitleLabel.Text = self.Name end
    return self
end
Control.SetTitle = Control.SetName
function Control:SetDescription(t)
    self.Description = t
    if self.DescLabel then
        self.DescLabel.Text = tostring(t or "")
        self.DescLabel.Visible = (t or "") ~= ""
    end
    return self
end

function Control:OnChanged(fn)
    table.insert(self.ChangedListeners, fn)
    return self
end

function Control:_emit(...)
    for _, fn in ipairs(self.ChangedListeners) do SafeCall(fn, ...) end
end

function Control:_flag(value)
    if self.Flag then Library.Flags[self.Flag] = value end
end

function Control:AddNested(other)
    if type(other) ~= "table" or not other.Holder then return self end
    if not self.Nest then
        self.Nest = New("Frame", {Name = "Nested", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
            LayoutOrder = 5, ZIndex = 2, Parent = self.Holder})
        local guide = New("Frame", {Name = "Guide", Position = UDim2.new(0, 6, 0, 2), Size = UDim2.new(0, 2, 1, -4), ZIndex = 2,
            Theme = {BackgroundColor3 = "StrokeSoft"}, Parent = self.Nest})
        Corner(UDim.new(1, 0), guide)
        self.NestItems = New("Frame", {Name = "Items", Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -16, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 2, Parent = self.Nest})
        List(self.NestItems, 6)
    end
    other.Holder.Parent = self.NestItems
    other.Holder.LayoutOrder = self.Window:_order()
    other.ParentControl = self
    NestSetVisibility(self)
    return self
end

function Control:SetNestedVisible(v)
    self.NestOverride = v
    NestSetVisibility(self)
    return self
end

function Control:Destroy()
    if self.Bind then Keybinds:Unregister(self.Bind) end
    if self.Flag and Library.Options[self.Flag] == self then
        Library.Options[self.Flag] = nil
        Library.Flags[self.Flag] = nil
    end
    self.Holder:Destroy()
end

--// KEY CHIP (shared by keypickers, toggle keybinds and the manager) ----------------------------------
local function StartRebind(window, chip, label, bind, stroke)
    if Library.TouchOnly or not UserInputService.KeyboardEnabled then
        window:ListPopup(chip, {
            Values = Keybinds.KeyList, Selected = bind.Key, Display = Keybinds.Display, Searchable = true, Width = 190,
            OnPick = function(k) Keybinds:SetKey(bind, k) end,
        })
        return
    end
    label.Text = "..."
    if stroke then Tween(stroke, {Color = Theme.Accent}, 0.15) end
    Keybinds:Listen(function(key)
        if stroke then Tween(stroke, {Color = Theme.StrokeSoft}, 0.2) end
        if key == "Backspace" or key == "Delete" then
            Keybinds:SetKey(bind, "None")
        elseif key and key ~= "Escape" and key ~= "MB1" then
            Keybinds:SetKey(bind, key)
        end
        label.Text = Keybinds.Display(bind.Key)
    end)
end

local function KeyChip(parent, z)
    z = z or 7
    local chip = New("TextButton", {Name = "Key", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(0, 26),
        AutomaticSize = Enum.AutomaticSize.X, ZIndex = z, Theme = {BackgroundColor3 = "Field"}, Parent = parent})
    Corner(7, chip)
    local stroke = Stroke("StrokeSoft", chip)
    Padding(chip, 0, 10, 0, 10)
    List(chip, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
    New("UISizeConstraint", {MinSize = Vector2.new(42, 0), Parent = chip})
    local label = Label({Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12,
        Mono = true, TextTruncate = Enum.TextTruncate.None, LayoutOrder = 1, ZIndex = z + 1, Theme = {TextColor3 = "SubText"}, Parent = chip})
    chip.MouseEnter:Connect(function() Tween(chip, {BackgroundColor3 = Theme.ElementHover}, 0.15) end)
    chip.MouseLeave:Connect(function() Tween(chip, {BackgroundColor3 = Theme.Field}, 0.2) end)
    return chip, label, stroke
end

local MODE_SHORT = {Toggle = "TGL", Hold = "HOLD", Press = "TAP", Always = "ON"}

local function ModePopup(window, anchor, bind)
    window:ListPopup(anchor, {Values = Keybinds.Modes, Selected = bind.Mode, Width = 150, Searchable = false,
        OnPick = function(m) Keybinds:SetMode(bind, m) end})
end

-- Makes a key chip advertise its secondary menu: a small mode tag with a caret sits in the
-- chip, right-click (desktop) or press-and-hold (touch) opens the mode menu, and clicking
-- the tag opens it too. Returns a function the chip's normal click handler must call first:
-- it returns true when the click was really the end of a long press and should be ignored.
local function AttachModeMenu(window, chip, bind, z)
    z = (z or chip.ZIndex) + 1
    local tag = New("TextButton", {Name = "Mode", Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, ZIndex = z,
        BackgroundTransparency = 0.82, Theme = {BackgroundColor3 = "Accent"}, Parent = chip})
    Corner(4, tag)
    Padding(tag, 0, 3, 0, 5)
    List(tag, 2, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
    local modeText = Label({Text = MODE_SHORT[bind.Mode] or bind.Mode, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 9,
        Weight = "Bold", TextTruncate = Enum.TextTruncate.None, LayoutOrder = 1, ZIndex = z + 1, Theme = {TextColor3 = "Accent"}, Parent = tag})
    New("ImageLabel", {Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, Image = Library.Icons.ChevronDown, LayoutOrder = 2, ZIndex = z + 1,
        Theme = {ImageColor3 = "Accent"}, Parent = tag})
    local function open() ModePopup(window, chip, bind) end
    tag.MouseButton1Click:Connect(open)
    chip.MouseButton2Click:Connect(open)
    Keybinds:OnChanged(function() if tag.Parent then modeText.Text = MODE_SHORT[bind.Mode] or bind.Mode end end)

    local held = false
    local holdToken = 0
    chip.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.Touch then return end
        holdToken = holdToken + 1
        local my = holdToken
        task.delay(0.45, function()
            if my == holdToken then
                held = true
                open()
            end
        end)
    end)
    chip.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch then holdToken = holdToken + 1 end
    end)
    return function()
        if held then
            held = false
            return true
        end
        return false
    end
end

--// BUTTON ---------------------------------------------------------------------------------------------
function Container:CreateButton(o, cb)
    if type(o) == "string" then o = {Name = o, Callback = cb} end
    o = o or {}
    local c = self:_holder("Button", o)
    c.Callback = o.Callback
    c.Primary = o.Primary or o.Style == "Primary"
    local row = self:_row(c, {RightWidth = 20})
    local icon = New("ImageLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundTransparency = 1,
        Image = ImageId(o.Icon) or Library.Icons.ChevronRight, ZIndex = 4, Theme = {ImageColor3 = c.Primary and "AccentText" or "SubText"}, Parent = row})
    if c.Primary then
        row.BackgroundColor3 = Color3.new(1, 1, 1)
        ThemeRegistry[#ThemeRegistry + 1] = {row, "BackgroundColor3", function() return Color3.new(1, 1, 1) end}
        AccentGradient(row, 0)
        c.RowStroke.Enabled = false
        c.TitleLabel.TextColor3 = Theme.AccentText
        Bind(c.TitleLabel, "TextColor3", "AccentText")
        Bind(c.DescLabel, "TextColor3", "AccentText")
        c.DescLabel.TextTransparency = 0.2
    end
    local hit = RowHit(row)
    self:_hover(c, hit)
    local armed = false
    hit.MouseEnter:Connect(function() Tween(icon, {Position = UDim2.new(1, 3, 0.5, 0)}, 0.2) end)
    hit.MouseLeave:Connect(function() Tween(icon, {Position = UDim2.new(1, 0, 0.5, 0)}, 0.2) end)
    hit.MouseButton1Click:Connect(function()
        if c.Locked or c.Loading then return end
        if o.Confirm and not armed then
            armed = true
            c.TitleLabel.Text = (type(o.Confirm) == "string" and o.Confirm) or "Click again to confirm"
            Tween(c.TitleLabel, {TextColor3 = Theme.Warning}, 0.15)
            task.delay(2.5, function()
                if armed then
                    armed = false
                    c.TitleLabel.Text = c.Name
                    Tween(c.TitleLabel, {TextColor3 = c.Primary and Theme.AccentText or Theme.Text}, 0.2)
                end
            end)
            return
        end
        if armed then
            armed = false
            c.TitleLabel.Text = c.Name
            c.TitleLabel.TextColor3 = c.Primary and Theme.AccentText or Theme.Text
        end
        if not c.Primary then
            row.BackgroundColor3 = Theme.ElementHover:Lerp(Theme.Accent, 0.22)
            Tween(row, {BackgroundColor3 = Theme.ElementHover}, 0.35)
        end
        SafeCall(c.Callback)
        c:_emit()
    end)
    function c:Fire() SafeCall(self.Callback) end
    function c:SetCallback(fn) self.Callback = fn end
    return self:_register(c)
end

--// TOGGLE ---------------------------------------------------------------------------------------------
function Container:CreateToggle(o, default, cb)
    if type(o) == "string" then o = {Name = o, Default = default, Callback = cb} end
    o = o or {}
    local c = self:_holder("Toggle", o)
    c.Callback = o.Callback
    c.Value = (o.Default == true) or (o.CurrentValue == true) or (o.Value == true)
    local checkbox = o.Style == "Checkbox"
    local tw = checkbox and 22 or 42
    local row = self:_row(c, {RightWidth = tw})
    local track = New("Frame", {Name = "Switch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(tw, 22), ZIndex = 4, Theme = {BackgroundColor3 = "Field"}, Parent = row})
    Corner(checkbox and UDim.new(0, 6) or UDim.new(1, 0), track)
    local trackStroke = Stroke("Stroke", track)
    local fill = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = track})
    Corner(checkbox and UDim.new(0, 6) or UDim.new(1, 0), fill)
    AccentGradient(fill, 0)
    local knob, check
    if checkbox then
        check = New("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1,
            Image = Library.Icons.Check, ImageTransparency = 1, ZIndex = 6, Theme = {ImageColor3 = "AccentText"}, Parent = track})
    else
        knob = New("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 6, Parent = track})
        Corner(UDim.new(1, 0), knob)
        Bind(knob, "BackgroundColor3", function(t) return c.Value and t.AccentText or t.SubText end)
    end

    local function render(instant)
        local t = instant and 0 or 0.28
        Tween(fill, {BackgroundTransparency = c.Value and 0 or 1}, t)
        Tween(trackStroke, {Transparency = c.Value and 1 or 0}, t)
        if knob then
            Tween(knob, {
                AnchorPoint = c.Value and Vector2.new(1, 0.5) or Vector2.new(0, 0.5),
                Position = c.Value and UDim2.new(1, -3, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
                BackgroundColor3 = c.Value and Theme.AccentText or Theme.SubText,
            }, t, Enum.EasingStyle.Back)
        else
            Tween(check, {ImageTransparency = c.Value and 0 or 1}, t)
        end
        NestSetVisibility(c)
    end
    render(true)

    local hit = RowHit(row)
    self:_hover(c, hit)
    if knob then
        hit.InputBegan:Connect(function(input)
            if IsPress(input) and not c.Locked then Tween(knob, {Size = UDim2.fromOffset(21, 16)}, 0.15) end
        end)
        hit.InputEnded:Connect(function(input)
            if IsPress(input) then Tween(knob, {Size = UDim2.fromOffset(16, 16)}, 0.2) end
        end)
    end
    hit.MouseButton1Click:Connect(function()
        if c.Locked or c.Loading then return end
        c:Set(not c.Value)
    end)

    function c:Set(v, silent)
        v = v == true
        if v == self.Value then return self end
        self.Value = v
        self:_flag(v)
        render()
        if self.Bind and (self.Bind.Mode == "Toggle" or self.Bind.Mode == "Hold") and self.Bind.State ~= v then
            self.Bind.State = v
            Keybinds:_changed()
        end
        if not silent then
            SafeCall(self.Callback, v)
            self:_emit(v)
        end
        return self
    end
    function c:Get() return self.Value end
    function c:Toggle() return self:Set(not self.Value) end
    function c:SetCallback(fn) self.Callback = fn end
    function c:_serialize() return self.Value end
    function c:_deserialize(v) self:Set(v == true) end

    function c:AddKeybind(ko)
        if self.Bind then return self end
        if type(ko) ~= "table" then ko = {Default = ko} end
        local chip, label, stroke = KeyChip(row, 7)
        chip.Position = UDim2.new(1, -(tw + 8), 0.5, 0)
        self.TextFrame.Size = UDim2.new(1, -(tw + 118), 0, ROW_H)
        local control = self
        local bind
        bind = Keybinds:Register({
            Id = ko.Flag or ((o.Flag or self.Name) .. "::Key"), Name = self.Name, Key = ko.Default or ko.Key, Default = ko.Default or ko.Key,
            Mode = ko.Mode or "Toggle", Path = (self.Tab and self.Tab.Name or "") .. "  ›  " .. tostring(self.Container.SectionName or ""),
            OnState = function(state) control:Set(state) end,
            OnPress = function() control:Set(not control.Value) end,
            OnKeyChanged = function(k)
                label.Text = Keybinds.Display(k)
                if ko.ChangedCallback then SafeCall(ko.ChangedCallback, k) end
            end,
        })
        bind.State = self.Value
        label.Text = Keybinds.Display(bind.Key)
        self.Bind = bind
        local wasHold = AttachModeMenu(control.Window, chip, bind)
        chip.MouseButton1Click:Connect(function()
            if wasHold() or control.Locked then return end
            StartRebind(control.Window, chip, label, bind, stroke)
        end)
        Tooltip:Attach(chip, function()
            return "Keybind  ·  " .. bind.Mode .. (Library.TouchOnly and "  ·  hold for options" or "  ·  click to rebind, right-click for options")
        end)
        local flag = ko.Flag or (o.Flag and (o.Flag .. "_Keybind"))
        if flag then
            Library:RegisterOption(flag, {
                Kind = "ToggleKeybind",
                _serialize = function() return {Key = bind.Key, Mode = bind.Mode} end,
                _deserialize = function(_, v)
                    if type(v) == "table" then
                        if v.Mode then Keybinds:SetMode(bind, v.Mode) end
                        Keybinds:SetKey(bind, v.Key, false)
                    elseif type(v) == "string" then
                        Keybinds:SetKey(bind, v, false)
                    end
                end,
            })
        end
        return self
    end
    if o.Keybind then c:AddKeybind(o.Keybind) end
    return self:_register(c)
end
Container.CreateCheckbox = function(self, o, ...)
    if type(o) == "table" then o.Style = "Checkbox" end
    return self:CreateToggle(o, ...)
end

--// SLIDER ---------------------------------------------------------------------------------------------
function Container:CreateSlider(o)
    o = o or {}
    local c = self:_holder("Slider", o)
    c.Callback = o.Callback
    local min = tonumber(o.Min or (o.Range and o.Range[1])) or 0
    local max = tonumber(o.Max or (o.Range and o.Range[2])) or 100
    if max <= min then max = min + 1 end
    local step = tonumber(o.Step or o.Increment) or (o.Rounding and 10 ^ -o.Rounding) or 1
    local decimals = o.Decimals or (o.Rounding) or DecimalsOf(step)
    local prefix, suffix = o.Prefix or "", o.Suffix or ""
    local releaseOnly = o.CallbackMode == "Release"
    c.Min, c.Max, c.Step = min, max, step
    c.Value = Clamp(tonumber(o.Default or o.CurrentValue or o.Value) or min, min, max)

    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    c.RowStroke = Stroke("StrokeSoft", row)
    Padding(row, 9, 12, 11, 12)
    List(row, 7)
    c.Row = row
    local head = New("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = row})
    c.TitleLabel = Label({Text = c.Name, Size = UDim2.new(1, -90, 1, 0), TextSize = 14, ZIndex = 3, Parent = head})
    local valueBox = New("TextBox", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(84, 20),
        BackgroundTransparency = 1, ClearTextOnFocus = false, TextSize = 13, Weight = "SemiBold", TextXAlignment = Enum.TextXAlignment.Right,
        ZIndex = 4, Theme = {TextColor3 = "Accent"}, Parent = head})
    c.DescLabel = Label({Text = c.Description or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 12,
        Weight = "Regular", LayoutOrder = 2, Visible = (c.Description or "") ~= "", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = row})
    local area = New("Frame", {Size = UDim2.new(1, 0, 0, Library.TouchOnly and 22 or 16), BackgroundTransparency = 1, LayoutOrder = 3, ZIndex = 3, Parent = row})
    local track = New("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6), ZIndex = 4,
        Theme = {BackgroundColor3 = "Field"}, Parent = area})
    Corner(UDim.new(1, 0), track)
    Stroke("StrokeSoft", track)
    local fill = New("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = track})
    Corner(UDim.new(1, 0), fill)
    AccentGradient(fill, 0)
    local knob = New("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6, Parent = track})
    Corner(UDim.new(1, 0), knob)
    local ring = New("UIStroke", {Thickness = 3, Transparency = 0.65, Theme = {Color = "Accent"}, Parent = knob})

    local function display(v)
        return prefix .. FormatNumber(v, decimals) .. suffix
    end
    local function render(instant)
        local pct = (c.Value - min) / (max - min)
        local t = instant and 0 or 0.12
        Tween(fill, {Size = UDim2.fromScale(pct, 1)}, t)
        Tween(knob, {Position = UDim2.fromScale(pct, 0.5)}, t)
        valueBox.Text = display(c.Value)
    end
    render(true)

    local function snap(v)
        v = Clamp(tonumber(v) or min, min, max)
        v = min + RoundTo(v - min, step)
        v = Clamp(v, min, max)
        if decimals > 0 then v = tonumber(string.format("%." .. decimals .. "f", v)) else v = math.floor(v + 0.5) end
        return v
    end

    function c:Set(v, silent)
        v = snap(v)
        local changed = v ~= self.Value
        self.Value = v
        self:_flag(v)
        render()
        if changed and not silent then
            SafeCall(self.Callback, v)
            self:_emit(v)
        end
        return self
    end
    function c:Get() return self.Value end
    function c:SetMin(v) min = tonumber(v) or min; self.Min = min; self:Set(self.Value, true) end
    function c:SetMax(v) max = tonumber(v) or max; self.Max = max; self:Set(self.Value, true) end
    function c:SetCallback(fn) self.Callback = fn end
    function c:_serialize() return self.Value end
    function c:_deserialize(v) self:Set(v) end

    local dragging = false
    local function fromX(x)
        local pct = Clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        local v = snap(min + pct * (max - min))
        if v ~= c.Value then
            c.Value = v
            c:_flag(v)
            render()
            if not releaseOnly then
                SafeCall(c.Callback, v)
                c:_emit(v)
            end
        end
    end
    local hit = Hitbox(area, 7)
    hit.Size = UDim2.new(1, 12, 1, 8)
    hit.Position = UDim2.fromOffset(-6, -4)
    hit.InputBegan:Connect(function(input)
        if not IsPress(input) or c.Locked or c.Loading then return end
        dragging = true
        Tween(knob, {Size = UDim2.fromOffset(18, 18)}, 0.15)
        Tween(ring, {Transparency = 0.45}, 0.15)
        fromX(input.Position.X)
        BeginDrag(function(p) fromX(p.X) end, function()
            dragging = false
            Tween(knob, {Size = UDim2.fromOffset(14, 14)}, 0.2)
            Tween(ring, {Transparency = 0.65}, 0.2)
            if releaseOnly then
                SafeCall(c.Callback, c.Value)
                c:_emit(c.Value)
            end
        end)
    end)
    hit.MouseEnter:Connect(function() if not dragging then Tween(knob, {Size = UDim2.fromOffset(16, 16)}, 0.15) end end)
    hit.MouseLeave:Connect(function() if not dragging then Tween(knob, {Size = UDim2.fromOffset(14, 14)}, 0.2) end end)
    valueBox.Focused:Connect(function() valueBox.Text = FormatNumber(c.Value, decimals) end)
    valueBox.FocusLost:Connect(function()
        local n = tonumber((string.gsub(valueBox.Text, "[^%d%.%-]", "")))
        if n then c:Set(n) else render() end
    end)
    self:_hover(c, row)
    return self:_register(c)
end

--// DROPDOWN -------------------------------------------------------------------------------------------
function Container:CreateDropdown(o)
    o = o or {}
    local c = self:_holder("Dropdown", o)
    c.Callback = o.Callback
    c.Multi = o.Multi or o.MultipleOptions or false
    c.Values = {}
    for _, v in ipairs(o.Values or o.Options or o.List or {}) do table.insert(c.Values, v) end
    local function toDict(v)
        local d = {}
        if type(v) == "table" then
            for k, val in pairs(v) do
                if type(k) == "number" then d[val] = true elseif val then d[k] = true end
            end
        elseif v ~= nil then
            d[v] = true
        end
        return d
    end
    local default = o.Default
    if default == nil then default = o.CurrentOption end
    if c.Multi then
        c.Value = toDict(default)
    else
        if type(default) == "table" then default = default[1] end
        if type(default) == "number" and c.Values[default] ~= nil and not table.find(c.Values, default) then default = c.Values[default] end
        if default == nil and not o.AllowNone then default = c.Values[1] end
        c.Value = default
    end

    local row = self:_row(c, {RightScale = 0.45})
    local chip = New("Frame", {Name = "Value", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0.45, 0, 0, 28),
        ZIndex = 4, Theme = {BackgroundColor3 = "Field"}, Parent = row})
    Corner(7, chip)
    local chipStroke = Stroke("StrokeSoft", chip)
    local valueLabel = Label({Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -32, 1, 0), TextSize = 13, ZIndex = 5, Theme = {TextColor3 = "SubText"}, Parent = chip})
    local chevron = New("ImageLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1, Image = Library.Icons.ChevronDown, ZIndex = 5, Theme = {ImageColor3 = "Muted"}, Parent = chip})

    function c:GetList()
        if not self.Multi then return {self.Value} end
        local out = {}
        for _, v in ipairs(self.Values) do if self.Value[v] then out[#out + 1] = v end end
        for v in pairs(self.Value) do if not table.find(out, v) then out[#out + 1] = v end end
        return out
    end
    function c:GetDict()
        if self.Multi then return ShallowCopy(self.Value) end
        return self.Value ~= nil and {[self.Value] = true} or {}
    end
    function c:Get()
        if self.Multi then return self:GetList() end
        return self.Value
    end
    local function render()
        local text
        if c.Multi then
            local list = c:GetList()
            local parts = {}
            for _, v in ipairs(list) do parts[#parts + 1] = tostring(v) end
            text = #parts > 0 and table.concat(parts, ", ") or (o.Placeholder or "None")
        else
            text = c.Value ~= nil and tostring(c.Value) or (o.Placeholder or "None")
        end
        valueLabel.Text = text
        local empty = (c.Multi and next(c.Value) == nil) or (not c.Multi and c.Value == nil)
        valueLabel.TextColor3 = empty and Theme.Muted or Theme.Text
    end
    render()
    Library:OnThemeChanged(render)

    local function fire()
        local v = c:Get()
        c:_flag(v)
        SafeCall(c.Callback, v)
        c:_emit(v)
    end

    function c:Set(v, silent)
        if self.Multi then
            self.Value = toDict(v)
        else
            if type(v) == "table" then v = v[1] end
            self.Value = v
        end
        render()
        if silent then self:_flag(self:Get()) else fire() end
        return self
    end
    function c:Refresh(values, selection)
        self.Values = {}
        for _, v in ipairs(values or {}) do table.insert(self.Values, v) end
        if selection ~= nil and selection ~= true then
            self:Set(selection, true)
        elseif self.Multi then
            for k in pairs(self.Value) do if not table.find(self.Values, k) then self.Value[k] = nil end end
        elseif self.Value ~= nil and not table.find(self.Values, self.Value) then
            self.Value = (not o.AllowNone) and self.Values[1] or nil
        end
        render()
        self:_flag(self:Get())
        return self
    end
    c.SetValues = c.Refresh
    c.SetOptions = c.Refresh
    function c:Add(v)
        if not table.find(self.Values, v) then table.insert(self.Values, v) end
        return self
    end
    function c:Remove(v)
        local i = table.find(self.Values, v)
        if i then table.remove(self.Values, i) end
        return self:Refresh(self.Values, true)
    end
    function c:Clear()
        if self.Multi then self:Set({}) else self:Set(nil) end
        return self
    end
    function c:SetCallback(fn) self.Callback = fn end
    function c:_serialize()
        if self.Multi then return self:GetList() end
        return self.Value
    end
    function c:_deserialize(v) self:Set(v) end

    local hit = RowHit(row)
    self:_hover(c, hit)
    hit.MouseButton1Click:Connect(function()
        if c.Locked or c.Loading then return end
        Tween(chevron, {Rotation = 180}, 0.2)
        Tween(chipStroke, {Color = Theme.Accent}, 0.15)
        local selected = c.Multi and ShallowCopy(c.Value) or c.Value
        c.Window:ListPopup(chip, {
            Values = c.Values, Multi = c.Multi, Selected = selected, Searchable = o.Searchable,
            Display = o.Display, Width = math.max(chip.AbsoluteSize.X / math.max(Library.Scale, 0.01), 200),
            OnPick = function(v, dict)
                if c.Multi then
                    c.Value = ShallowCopy(dict)
                    render()
                    fire()
                else
                    if c.Value == v and o.AllowNone then c.Value = nil else c.Value = v end
                    render()
                    fire()
                end
            end,
            OnClose = function()
                Tween(chevron, {Rotation = 0}, 0.2)
                Tween(chipStroke, {Color = Theme.StrokeSoft}, 0.2)
            end,
        })
    end)
    return self:_register(c)
end

function Container:CreateMultiDropdown(o)
    o = o or {}
    o.Multi = true
    return self:CreateDropdown(o)
end

--// INPUT ------------------------------------------------------------------------------------------------
function Container:CreateInput(o)
    o = o or {}
    local c = self:_holder("Input", o)
    c.Callback = o.Callback
    c.Value = tostring(o.Default or o.Text or o.CurrentValue or "")
    local multiline = o.MultiLine == true
    local row, field
    if multiline then
        row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
            Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
        Corner(8, row)
        c.RowStroke = Stroke("StrokeSoft", row)
        Padding(row, 9, 12, 12, 12)
        List(row, 7)
        c.Row = row
        c.TitleLabel = Label({Text = c.Name, Size = UDim2.new(1, 0, 0, 18), TextSize = 14, LayoutOrder = 1, ZIndex = 3, Parent = row})
        c.DescLabel = Label({Text = c.Description or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 12,
            Weight = "Regular", LayoutOrder = 2, Visible = (c.Description or "") ~= "", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = row})
        field = New("Frame", {Size = UDim2.new(1, 0, 0, o.Height or 86), LayoutOrder = 3, ZIndex = 4, Theme = {BackgroundColor3 = "Field"}, Parent = row})
    else
        row = self:_row(c, {RightScale = 0.48})
        field = New("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.new(0.48, 0, 0, 28), ZIndex = 4,
            Theme = {BackgroundColor3 = "Field"}, Parent = row})
    end
    Corner(7, field)
    local st = Stroke("StrokeSoft", field)
    local box = New("TextBox", {
        Position = UDim2.fromOffset(10, multiline and 8 or 0), Size = UDim2.new(1, -20, 1, multiline and -16 or 0), BackgroundTransparency = 1,
        Text = c.Value, PlaceholderText = o.Placeholder or o.PlaceholderText or "Type here...", ClearTextOnFocus = o.ClearOnFocus == true or o.RemoveTextAfterFocusLost == true,
        MultiLine = multiline, TextWrapped = multiline, TextSize = 13, Weight = "Medium", TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center, ClipsDescendants = true,
        ZIndex = 5, Theme = {TextColor3 = "Text", PlaceholderColor3 = "Muted"}, Parent = field,
    })
    c.Box = box
    local live = o.Finished == false
    local internal = false
    local function commit()
        local text = box.Text
        if text == c.Value then return end
        c.Value = text
        c:_flag(text)
        SafeCall(c.Callback, text)
        c:_emit(text)
    end
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if internal then return end
        local text = box.Text
        if o.Numeric then
            local cleaned = string.gsub(text, "[^%d%.%-]", "")
            if cleaned ~= text then internal = true; box.Text = cleaned; internal = false; text = cleaned end
        end
        if o.MaxLength and #text > o.MaxLength then
            internal = true
            box.Text = string.sub(text, 1, o.MaxLength)
            internal = false
        end
        if live then commit() end
    end)
    box.Focused:Connect(function() Tween(st, {Color = Theme.Accent}, 0.15) end)
    box.FocusLost:Connect(function()
        Tween(st, {Color = Theme.StrokeSoft}, 0.2)
        if c.Locked then box.Text = c.Value return end
        commit()
        if o.ClearOnFocus or o.RemoveTextAfterFocusLost then
            internal = true
            box.Text = ""
            internal = false
            c.Value = ""
        end
    end)
    function c:Set(v, silent)
        v = tostring(v or "")
        internal = true
        box.Text = v
        internal = false
        self.Value = v
        self:_flag(v)
        if not silent then SafeCall(self.Callback, v); self:_emit(v) end
        return self
    end
    function c:Get() return self.Value end
    function c:SetPlaceholder(t) box.PlaceholderText = tostring(t) end
    function c:SetCallback(fn) self.Callback = fn end
    function c:_serialize() return self.Value end
    function c:_deserialize(v) self:Set(v) end
    self:_hover(c, row)
    return self:_register(c)
end
Container.CreateTextbox = Container.CreateInput
Container.CreateTextBox = Container.CreateInput

--// KEYPICKER ---------------------------------------------------------------------------------------------
function Container:CreateKeyPicker(o)
    o = o or {}
    local c = self:_holder("Keybind", o)
    c.Callback = o.Callback
    local row = self:_row(c, {RightWidth = 132})
    local chip, label, stroke = KeyChip(row, 7)
    local control = c
    local default = o.Default or o.CurrentKeybind or o.Key
    local bind
    bind = Keybinds:Register({
        Id = o.Flag or o.Name, Name = c.Name, Key = default, Default = default, Mode = (o.HoldToInteract and "Hold") or o.Mode or "Toggle",
        Path = (self.Tab and self.Tab.Name or "") .. "  ›  " .. tostring(self.SectionName or ""),
        OnState = function(state)
            SafeCall(o.Callback, bind.Key, state)
            control:_emit(bind.Key, state)
        end,
        OnPress = function()
            SafeCall(o.Callback, bind.Key, true)
            control:_emit(bind.Key, true)
        end,
        OnKeyChanged = function(k)
            label.Text = Keybinds.Display(k)
            control.Value = k
            control:_flag(k)
            if o.ChangedCallback then SafeCall(o.ChangedCallback, k) end
        end,
    })
    c.Bind = bind
    c.Value = bind.Key
    label.Text = Keybinds.Display(bind.Key)
    local wasHold = AttachModeMenu(c.Window, chip, bind)
    chip.MouseButton1Click:Connect(function()
        if wasHold() or c.Locked then return end
        StartRebind(c.Window, chip, label, bind, stroke)
    end)
    Tooltip:Attach(chip, function()
        return "Mode: " .. bind.Mode .. (Library.TouchOnly and "  ·  hold for options" or "  ·  click to rebind, right-click for options, Backspace clears")
    end)

    function c:Set(k) Keybinds:SetKey(bind, k, false); return self end
    function c:Get() return bind.Key end
    function c:GetState() return bind.State end
    function c:SetMode(m) Keybinds:SetMode(bind, m); return self end
    function c:GetMode() return bind.Mode end
    function c:SetCallback(fn) o.Callback = fn end
    function c:_serialize() return {Key = bind.Key, Mode = bind.Mode} end
    function c:_deserialize(v)
        if type(v) == "table" then
            if v.Mode then Keybinds:SetMode(bind, v.Mode) end
            Keybinds:SetKey(bind, v.Key, false)
        else
            Keybinds:SetKey(bind, v, false)
        end
    end
    self:_hover(c, row)
    return self:_register(c)
end
Container.CreateKeybind = Container.CreateKeyPicker
Container.CreateBind = Container.CreateKeyPicker

--// COLOR PICKER -------------------------------------------------------------------------------------------
local RainbowPickers = {}
local RainbowConn = nil
local function UpdateRainbowLoop()
    local any = next(RainbowPickers) ~= nil
    if any and not RainbowConn then
        local acc = 0
        RainbowConn = Connect(RunService.Heartbeat, function(dt)
            acc = acc + dt
            if acc < 1 / 30 then return end
            acc = 0
            local h = (os.clock() * 0.12) % 1
            for picker in pairs(RainbowPickers) do
                if picker.Holder.Parent then
                    picker:_setHSV(h, math.max(picker.S, 0.6), math.max(picker.V, 0.8), true)
                else
                    RainbowPickers[picker] = nil
                end
            end
        end)
    elseif not any and RainbowConn then
        RainbowConn:Disconnect()
        RainbowConn = nil
    end
end

local HUE_SEQUENCE = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)), ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
    ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)), ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
    ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)), ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
    ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
})

function Container:CreateColorPicker(o)
    o = o or {}
    local c = self:_holder("ColorPicker", o)
    c.Callback = o.Callback
    c.Value = o.Default or o.Color or o.CurrentColor or o.Value or Color3.fromRGB(255, 255, 255)
    c.Transparency = tonumber(o.Transparency)
    c.H, c.S, c.V = Color3.toHSV(c.Value)
    local hasAlpha = c.Transparency ~= nil
    local row = self:_row(c, {RightWidth = 44})
    local swatch = New("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(42, 24),
        BackgroundColor3 = c.Value, ZIndex = 4, Parent = row})
    Corner(7, swatch)
    Stroke("Stroke", swatch)

    local popup, sv, svCursor, hueCursor, alphaBar, alphaCursor, hexBox, rainbowLabel
    local function render()
        swatch.BackgroundColor3 = c.Value
        swatch.BackgroundTransparency = c.Transparency or 0
        if not popup then return end
        sv.BackgroundColor3 = Color3.fromHSV(c.H, 1, 1)
        svCursor.Position = UDim2.fromScale(c.S, 1 - c.V)
        svCursor.BackgroundColor3 = c.Value
        hueCursor.Position = UDim2.new(0.5, 0, c.H, 0)
        if alphaBar then
            alphaBar.BackgroundColor3 = c.Value
            alphaCursor.Position = UDim2.new(c.Transparency or 0, 0, 0.5, 0)
        end
        if not hexBox:IsFocused() then hexBox.Text = "#" .. string.upper(c.Value:ToHex()) end
        rainbowLabel.TextColor3 = c.Rainbow and Theme.Accent or Theme.SubText
    end

    local function fire()
        c:_flag(c.Value)
        SafeCall(c.Callback, c.Value, c.Transparency)
        c:_emit(c.Value, c.Transparency)
    end

    function c:_setHSV(h, s, v, keepRainbow)
        if not keepRainbow and self.Rainbow then
            self.Rainbow = false
            RainbowPickers[self] = nil
            UpdateRainbowLoop()
        end
        self.H, self.S, self.V = Clamp(h, 0, 1), Clamp(s, 0, 1), Clamp(v, 0, 1)
        self.Value = Color3.fromHSV(self.H, self.S, self.V)
        render()
        fire()
    end

    function c:Set(color, transparency, silent)
        if typeof(color) == "string" then
            local ok, col = pcall(Color3.fromHex, color)
            color = ok and col or self.Value
        end
        if typeof(color) ~= "Color3" then return self end
        self.Value = color
        self.H, self.S, self.V = Color3.toHSV(color)
        if transparency ~= nil and hasAlpha then self.Transparency = Clamp(tonumber(transparency) or 0, 0, 1) end
        render()
        if silent then self:_flag(color) else fire() end
        return self
    end
    c.SetValueRGB = c.Set
    function c:Get() return self.Value, self.Transparency end
    function c:SetRainbow(on)
        self.Rainbow = on == true
        RainbowPickers[self] = self.Rainbow or nil
        UpdateRainbowLoop()
        render()
    end
    function c:SetCallback(fn) self.Callback = fn end
    function c:_serialize() return {Hex = self.Value:ToHex(), Alpha = self.Transparency, Rainbow = self.Rainbow} end
    function c:_deserialize(v)
        if type(v) == "table" then
            self:Set(v.Hex or "#ffffff", v.Alpha)
            if v.Rainbow then self:SetRainbow(true) end
        elseif type(v) == "string" then
            self:Set(v)
        end
    end

    local function buildPopup()
        local width = 244
        local bottomY = hasAlpha and 190 or 168
        local height = bottomY + 30 + 8 + 22 + 12
        popup = New("Frame", {Name = "ColorPopup", Size = UDim2.fromOffset(width, height), Visible = false, ZIndex = 8, Theme = {BackgroundColor3 = "Panel"}, Parent = c.Window.Overlay})
        Corner(10, popup)
        Stroke("Stroke", popup)
        sv = New("Frame", {Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -54, 0, 148), ZIndex = 9, Parent = popup})
        Corner(7, sv)
        local white = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10, Parent = sv})
        Corner(7, white)
        New("UIGradient", {Transparency = NumberSequence.new(0, 1), Parent = white})
        local black = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 11, Parent = sv})
        Corner(7, black)
        New("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black})
        svCursor = New("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), ZIndex = 13, Parent = sv})
        Corner(UDim.new(1, 0), svCursor)
        New("UIStroke", {Thickness = 2, Color = Color3.new(1, 1, 1), Parent = svCursor})
        local svHit = Hitbox(sv, 14)

        local hue = New("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(18, 148),
            BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 9, Parent = popup})
        Corner(6, hue)
        New("UIGradient", {Rotation = 90, Color = HUE_SEQUENCE, Parent = hue})
        hueCursor = New("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(1, 6, 0, 6), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10, Parent = hue})
        Corner(UDim.new(1, 0), hueCursor)
        New("UIStroke", {Thickness = 1.5, Color = Color3.fromRGB(20, 20, 24), Transparency = 0.3, Parent = hueCursor})
        local hueHit = Hitbox(hue, 11)

        if hasAlpha then
            alphaBar = New("Frame", {Position = UDim2.fromOffset(12, 170), Size = UDim2.new(1, -24, 0, 12), ZIndex = 9, Parent = popup})
            Corner(UDim.new(1, 0), alphaBar)
            New("UIGradient", {Transparency = NumberSequence.new(0, 1), Parent = alphaBar})
            Stroke("StrokeSoft", alphaBar)
            alphaCursor = New("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 10, Parent = alphaBar})
            Corner(UDim.new(1, 0), alphaCursor)
            Stroke("Stroke", alphaCursor, 1.5)
            local aHit = Hitbox(alphaBar, 11)
            aHit.InputBegan:Connect(function(input)
                if not IsPress(input) then return end
                local function upd(x)
                    c.Transparency = Clamp((x - alphaBar.AbsolutePosition.X) / math.max(alphaBar.AbsoluteSize.X, 1), 0, 1)
                    render()
                    fire()
                end
                upd(input.Position.X)
                BeginDrag(function(p) upd(p.X) end)
            end)
        end

        local function svUpdate(p)
            local rel = (p - sv.AbsolutePosition) / sv.AbsoluteSize
            c:_setHSV(c.H, Clamp(rel.X, 0, 1), 1 - Clamp(rel.Y, 0, 1))
        end
        svHit.InputBegan:Connect(function(input)
            if not IsPress(input) then return end
            svUpdate(V2(input.Position))
            BeginDrag(svUpdate)
        end)
        local function hueUpdate(p)
            local rel = (p.Y - hue.AbsolutePosition.Y) / math.max(hue.AbsoluteSize.Y, 1)
            c:_setHSV(Clamp(rel, 0, 0.9999), c.S, c.V)
        end
        hueHit.InputBegan:Connect(function(input)
            if not IsPress(input) then return end
            hueUpdate(V2(input.Position))
            BeginDrag(hueUpdate)
        end)

        local bar = New("Frame", {Position = UDim2.fromOffset(12, bottomY), Size = UDim2.new(1, -24, 0, 28), BackgroundTransparency = 1, ZIndex = 9, Parent = popup})
        List(bar, 5, Enum.FillDirection.Horizontal)
        local hexField = New("Frame", {Size = UDim2.new(1, -125, 1, 0), LayoutOrder = 1, ZIndex = 9, Theme = {BackgroundColor3 = "Field"}, Parent = bar})
        Corner(7, hexField)
        Stroke("StrokeSoft", hexField)
        hexBox = New("TextBox", {Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), BackgroundTransparency = 1, ClearTextOnFocus = false,
            TextSize = 12, Mono = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10, Theme = {TextColor3 = "Text"}, Parent = hexField})
        hexBox.FocusLost:Connect(function()
            local text = string.gsub(hexBox.Text, "[^%x]", "")
            if #text == 6 then c:Set("#" .. text) else render() end
        end)
        local function chip(text, order, fn)
            local b = New("TextButton", {Size = UDim2.fromOffset(38, 28), LayoutOrder = order, ZIndex = 9, Theme = {BackgroundColor3 = "Element"}, Parent = bar})
            Corner(7, b)
            Stroke("StrokeSoft", b)
            local l = Label({Text = text, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 11, Weight = "Bold", ZIndex = 10,
                Theme = {TextColor3 = "SubText"}, Parent = b})
            HoverColor(b, "Element", "ElementHover")
            b.MouseButton1Click:Connect(fn)
            return b, l
        end
        local _, rl = chip("RGB", 2, function() c:SetRainbow(not c.Rainbow) end)
        rainbowLabel = rl
        chip("Copy", 3, function()
            Library._colorClipboard = {c.Value, c.Transparency}
            Library:SetClipboard("#" .. c.Value:ToHex())
        end)
        chip("Paste", 4, function()
            local clip = Library._colorClipboard
            if clip then c:Set(clip[1], clip[2]) end
        end)

        local swatches = New("Frame", {Position = UDim2.fromOffset(12, bottomY + 36), Size = UDim2.new(1, -24, 0, 22), BackgroundTransparency = 1, ZIndex = 9, Parent = popup})
        List(swatches, 4, Enum.FillDirection.Horizontal)
        local presets = {
            function() return Theme.Accent end, function() return Theme.Accent2 end,
            function() return Color3.fromRGB(239, 68, 68) end, function() return Color3.fromRGB(249, 115, 22) end,
            function() return Color3.fromRGB(234, 179, 8) end, function() return Color3.fromRGB(34, 197, 94) end,
            function() return Color3.fromRGB(6, 182, 212) end, function() return Color3.fromRGB(59, 130, 246) end,
            function() return Color3.fromRGB(168, 85, 247) end, function() return Color3.fromRGB(255, 255, 255) end,
        }
        for i, getColor in ipairs(presets) do
            local sw = New("TextButton", {Size = UDim2.fromOffset(18, 18), LayoutOrder = i, ZIndex = 10, Parent = swatches})
            Corner(5, sw)
            Stroke("StrokeSoft", sw)
            Bind(sw, "BackgroundColor3", function() return getColor() end)
            sw.MouseButton1Click:Connect(function() c:Set(getColor()) end)
        end
        render()
    end

    local hit = RowHit(row)
    self:_hover(c, hit)
    hit.MouseButton1Click:Connect(function()
        if c.Locked or c.Loading then return end
        if not popup then buildPopup() end
        c.Window:OpenPopup(popup, swatch, {Width = 244, Height = popup.Size.Y.Offset})
        render()
    end)
    render()
    return self:_register(c)
end
Container.CreateColorpicker = Container.CreateColorPicker

--// TEXT CONTENT ------------------------------------------------------------------------------------------
function Container:CreateLabel(o, extra)
    if type(o) ~= "table" then o = {Text = tostring(o or ""), Color = typeof(extra) == "Color3" and extra or nil} end
    local text = o.Text or o.Name or o.Title or ""
    local c = self:_holder("Label", {Name = text, Tooltip = o.Tooltip})
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 2, Parent = c.Holder})
    Padding(row, 3, 4, 3, 4)
    c.Row = row
    c.TitleLabel = Label({Text = text, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, RichText = o.RichText == true,
        TextSize = o.TextSize or 13, Weight = o.Bold and "SemiBold" or "Regular", ZIndex = 3,
        Theme = o.Color and {} or {TextColor3 = "SubText"}, Parent = row})
    if o.Color then c.TitleLabel.TextColor3 = o.Color end
    Tooltip:Attach(row, function() return c.TooltipText end)
    function c:Set(t) self.Name = tostring(t); self.TitleLabel.Text = self.Name; return self end
    c.SetText = c.Set
    function c:SetColor(col) self.TitleLabel.TextColor3 = col end
    return self:_register(c)
end

function Container:CreateParagraph(o, content)
    if type(o) ~= "table" then o = {Title = tostring(o or ""), Content = content} end
    local c = self:_holder("Paragraph", {Name = o.Title or o.Name, Description = o.Content, Tooltip = o.Tooltip})
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    Stroke("StrokeSoft", row)
    Padding(row, 10, 12, 11, 12)
    List(row, 4)
    c.Row = row
    c.TitleLabel = Label({Text = o.Title or o.Name or "", Size = UDim2.new(1, 0, 0, 18), Weight = "SemiBold", TextSize = 14, LayoutOrder = 1, ZIndex = 3, Parent = row})
    c.TitleLabel.Visible = c.TitleLabel.Text ~= ""
    c.ContentLabel = Label({Text = o.Content or o.Text or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        RichText = o.RichText == true, Weight = "Regular", TextSize = 13, LayoutOrder = 2, ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = row})
    Tooltip:Attach(row, function() return c.TooltipText end)
    function c:SetTitle(t) self.TitleLabel.Text = tostring(t); self.TitleLabel.Visible = self.TitleLabel.Text ~= "" end
    function c:SetContent(t) self.ContentLabel.Text = tostring(t) end
    function c:Set(a, b)
        if type(a) == "table" then
            if a.Title then self:SetTitle(a.Title) end
            if a.Content then self:SetContent(a.Content) end
        elseif b ~= nil then
            self:SetTitle(a)
            self:SetContent(b)
        else
            self:SetContent(a)
        end
        return self
    end
    return self:_register(c)
end

function Container:CreateDivider(o)
    local text = (type(o) == "string" and o) or (type(o) == "table" and (o.Text or o.Name)) or nil
    local c = self:_holder("Divider", {Name = text or "Divider"})
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, text and 20 or 9), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 2, Parent = c.Holder})
    c.Row = row
    New("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 1), ZIndex = 2,
        Theme = {BackgroundColor3 = "StrokeSoft"}, Parent = row})
    if text then
        local l = Label({Text = string.upper(text), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Weight = "Bold", TextTruncate = Enum.TextTruncate.None, BackgroundTransparency = 0,
            ZIndex = 3, Theme = {TextColor3 = "Muted", BackgroundColor3 = "Panel"}, Parent = row})
        l.BackgroundTransparency = 0
        Padding(l, 0, 8, 0, 8)
        c.TitleLabel = l
    end
    return c
end
Container.CreateSeparator = Container.CreateDivider

function Container:CreateImage(o)
    if type(o) ~= "table" then o = {Image = o} end
    local c = self:_holder("Image", {Name = o.Name or "Image", Tooltip = o.Tooltip})
    local img = New("ImageLabel", {Name = "Row", Size = UDim2.new(1, 0, 0, o.Height or 150), Image = ImageId(o.Image or o.Id or o.Asset) or "",
        ScaleType = o.ScaleType or Enum.ScaleType.Crop, LayoutOrder = 1, ZIndex = 3, Theme = {BackgroundColor3 = "Field"}, Parent = c.Holder})
    Corner(8, img)
    Stroke("StrokeSoft", img)
    c.Row = img
    function c:SetImage(id) img.Image = ImageId(id) or "" end
    function c:SetHeight(h) img.Size = UDim2.new(1, 0, 0, h) end
    return c
end

local CALLOUT_TOKENS = {Info = "Info", Success = "Success", Warning = "Warning", Warn = "Warning", Error = "Error", Danger = "Error", Accent = "Accent"}
function Container:CreateCallout(o, kind)
    if type(o) ~= "table" then o = {Content = tostring(o or ""), Type = kind} end
    local token = CALLOUT_TOKENS[o.Type or "Info"] or "Info"
    local c = self:_holder("Callout", {Name = o.Title or o.Content or "Callout", Tooltip = o.Tooltip})
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.88, LayoutOrder = 1,
        ZIndex = 2, Theme = {BackgroundColor3 = token}, Parent = c.Holder})
    Corner(8, row)
    Stroke(token, row, 1, 0.55)
    Padding(row, 10, 12, 11, 30)
    List(row, 3)
    c.Row = row
    local dotHolder = New("Frame", {Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 3, Parent = row})
    local dot = New("Frame", {Position = UDim2.fromOffset(-18, 2), Size = UDim2.fromOffset(8, 8), ZIndex = 3, Theme = {BackgroundColor3 = token}, Parent = dotHolder})
    Corner(UDim.new(1, 0), dot)
    New("UIStroke", {Thickness = 3, Transparency = 0.75, Theme = {Color = token}, Parent = dot})
    if o.Title then
        c.TitleLabel = Label({Text = o.Title, Size = UDim2.new(1, 0, 0, 18), Weight = "Bold", TextSize = 13, LayoutOrder = 1, ZIndex = 3, Theme = {TextColor3 = token}, Parent = row})
    end
    c.ContentLabel = Label({Text = o.Content or o.Text or "", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
        RichText = o.RichText == true, Weight = "Regular", TextSize = 13, LayoutOrder = 2, ZIndex = 3, Parent = row})
    function c:SetContent(t) self.ContentLabel.Text = tostring(t) end
    c.Set = c.SetContent
    c.SetText = c.SetContent
    function c:SetTitle(t) if self.TitleLabel then self.TitleLabel.Text = tostring(t) end end
    return self:_register(c)
end

function Container:CreateWarningBox(o)
    if type(o) ~= "table" then o = {Content = tostring(o or "")} end
    o.Type = o.Type or "Warning"
    return self:CreateCallout(o)
end

function Container:CreateMetric(o)
    o = o or {}
    local c = self:_holder("Metric", o)
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    Stroke("StrokeSoft", row)
    Padding(row, 10, 12, 11, 12)
    List(row, 2)
    c.Row = row
    c.TitleLabel = Label({Text = c.Name, Size = UDim2.new(1, 0, 0, 15), TextSize = 12, Weight = "SemiBold", LayoutOrder = 1, ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = row})
    c.ValueLabel = Label({Text = tostring(o.Value or "—"), Size = UDim2.new(1, 0, 0, 28), TextSize = 24, Weight = "Bold", LayoutOrder = 2, ZIndex = 3, Parent = row})
    c.DetailLabel = Label({Text = o.Detail or "", Size = UDim2.new(1, 0, 0, 15), TextSize = 12, Weight = "Regular", LayoutOrder = 3, ZIndex = 3,
        Visible = (o.Detail or "") ~= "", Theme = {TextColor3 = "Muted"}, Parent = row})
    function c:SetValue(v, detail)
        self.ValueLabel.Text = tostring(v)
        if detail ~= nil then self:SetDetail(detail) end
        return self
    end
    c.Set = c.SetValue
    function c:SetDetail(d) self.DetailLabel.Text = tostring(d); self.DetailLabel.Visible = self.DetailLabel.Text ~= "" end
    return self:_register(c)
end

-- Grid of small stat tiles. Items = {{Name, Value, Detail}}; update with :Set(name, value, detail).
function Container:CreateStats(o)
    o = o or {}
    local c = self:_holder("Stats", {Name = o.Name or "Stats", Tooltip = o.Tooltip})
    local cols = math.max(1, math.floor(tonumber(o.Columns) or 2))
    local grid = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1,
        ZIndex = 2, Parent = c.Holder})
    New("UIGridLayout", {CellSize = UDim2.new(1 / cols, -math.floor(6 * (cols - 1) / cols + 0.5), 0, o.TileHeight or 64), CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid})
    c.Row = grid
    c.Tiles = {}
    function c:Add(item)
        item = item or {}
        local name = tostring(item.Name or ("Stat " .. (#grid:GetChildren())))
        local tile = New("Frame", {Name = name, LayoutOrder = #grid:GetChildren(), ZIndex = 3, Theme = {BackgroundColor3 = "Element"}, Parent = grid})
        Corner(8, tile)
        Stroke("StrokeSoft", tile)
        Padding(tile, 9, 11, 9, 11)
        local title = Label({Text = string.upper(name), Size = UDim2.new(1, 0, 0, 13), TextSize = 10, Weight = "Bold", ZIndex = 4, Theme = {TextColor3 = "Muted"}, Parent = tile})
        local value = Label({Text = tostring(item.Value == nil and "—" or item.Value), Position = UDim2.fromOffset(0, 15), Size = UDim2.new(1, 0, 0, 24),
            TextSize = 20, Weight = "Bold", ZIndex = 4, Parent = tile})
        local detail = Label({Text = tostring(item.Detail or ""), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 13),
            TextSize = 11, Weight = "Regular", ZIndex = 4, Theme = {TextColor3 = "SubText"}, Parent = tile})
        detail.Visible = detail.Text ~= ""
        self.Tiles[name] = {Frame = tile, Title = title, Value = value, Detail = detail}
        return self
    end
    function c:Set(name, v, d)
        local t = self.Tiles[tostring(name)]
        if not t then return self end
        if v ~= nil then t.Value.Text = tostring(v) end
        if d ~= nil then
            t.Detail.Text = tostring(d)
            t.Detail.Visible = t.Detail.Text ~= ""
        end
        return self
    end
    function c:SetColor(name, color)
        local t = self.Tiles[tostring(name)]
        if t then t.Value.TextColor3 = color end
        return self
    end
    for _, item in ipairs(o.Items or {}) do c:Add(item) end
    return self:_register(c)
end
Container.CreateStatGrid = Container.CreateStats

function Container:CreateProgressBar(o)
    o = o or {}
    local c = self:_holder("Progress", o)
    local maxValue = o.Max or 1
    c.Value = Clamp(tonumber(o.Default or o.Value) or 0, 0, maxValue)
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    Stroke("StrokeSoft", row)
    Padding(row, 9, 12, 11, 12)
    List(row, 7)
    c.Row = row
    local head = New("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = row})
    c.TitleLabel = Label({Text = c.Name, Size = UDim2.new(1, -60, 1, 0), TextSize = 14, ZIndex = 3, Parent = head})
    local pct = Label({AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 60, 1, 0), TextXAlignment = Enum.TextXAlignment.Right,
        TextSize = 13, Weight = "SemiBold", ZIndex = 3, Theme = {TextColor3 = "Accent"}, Parent = head})
    local track = New("Frame", {Size = UDim2.new(1, 0, 0, 8), LayoutOrder = 2, ZIndex = 3, Theme = {BackgroundColor3 = "Field"}, Parent = row})
    Corner(UDim.new(1, 0), track)
    local fill = New("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = track})
    Corner(UDim.new(1, 0), fill)
    AccentGradient(fill)
    function c:Set(v)
        self.Value = Clamp(tonumber(v) or 0, 0, maxValue)
        local p = self.Value / maxValue
        Tween(fill, {Size = UDim2.fromScale(p, 1)}, 0.3)
        pct.Text = math.floor(p * 100 + 0.5) .. "%"
        return self
    end
    function c:Get() return self.Value end
    c:Set(c.Value)
    return self:_register(c)
end

function Container:CreateSegmented(o)
    o = o or {}
    local c = self:_holder("Segmented", o)
    c.Callback = o.Callback
    c.Values = o.Values or o.Options or {"One", "Two"}
    c.Value = o.Default or c.Values[1]
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    c.RowStroke = Stroke("StrokeSoft", row)
    Padding(row, 9, 12, 10, 12)
    List(row, 7)
    c.Row = row
    c.TitleLabel = Label({Text = c.Name, Size = UDim2.new(1, 0, 0, 18), TextSize = 14, LayoutOrder = 1, ZIndex = 3, Parent = row})
    local bar = New("Frame", {Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2, ZIndex = 3, Theme = {BackgroundColor3 = "Field"}, Parent = row})
    Corner(8, bar)
    Stroke("StrokeSoft", bar)
    local n = #c.Values
    local highlight = New("Frame", {Size = UDim2.new(1 / n, -4, 1, -4), Position = UDim2.new(0, 2, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = bar})
    Corner(6, highlight)
    AccentGradient(highlight)
    local labels = {}
    for i, v in ipairs(c.Values) do
        local b = New("TextButton", {Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.new(1 / n, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 5, Parent = bar})
        labels[i] = Label({Text = tostring(v), Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Weight = "SemiBold",
            ZIndex = 6, Theme = {}, Parent = b})
        b.MouseButton1Click:Connect(function() if not c.Locked then c:Set(v) end end)
    end
    local function render(instant)
        local idx = table.find(c.Values, c.Value) or 1
        Tween(highlight, {Position = UDim2.new((idx - 1) / n, 2, 0, 2)}, instant and 0 or 0.3)
        for i, l in ipairs(labels) do l.TextColor3 = (i == idx) and Theme.AccentText or Theme.SubText end
    end
    render(true)
    Library:OnThemeChanged(function() render(true) end)
    function c:Set(v, silent)
        if not table.find(self.Values, v) then return self end
        local changed = v ~= self.Value
        self.Value = v
        self:_flag(v)
        render()
        if changed and not silent then SafeCall(self.Callback, v); self:_emit(v) end
        return self
    end
    function c:Get() return self.Value end
    function c:_serialize() return self.Value end
    function c:_deserialize(v) self:Set(v) end
    return self:_register(c)
end

--// COMPOSITION: GROUPS, DEPENDENCY BOXES, TABBOXES -----------------------------------------------------------
function Container:CreateGroup(o)
    if type(o) ~= "table" then o = {Name = tostring(o or "Group")} end
    local frame = New("Frame", {Name = o.Name or "Group", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.Window:_order(),
        ZIndex = 2, BackgroundTransparency = 0.4, Theme = {BackgroundColor3 = "Field"}, Parent = self.Content})
    Corner(9, frame)
    Stroke("StrokeSoft", frame)
    List(frame, 0)
    local header = New("Frame", {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = frame})
    local title = Label({Text = o.Name or "Group", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -40, 1, 0), Weight = "SemiBold", TextSize = 13, ZIndex = 4, Parent = header})
    local chevron = New("ImageLabel", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1,
        Image = Library.Icons.ChevronDown, ZIndex = 4, Theme = {ImageColor3 = "Muted"}, Parent = header})
    local content = New("Frame", {Name = "Content", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 2, Parent = frame})
    Padding(content, 0, 8, 8, 8)
    List(content, 6)
    local group = setmetatable({
        Window = self.Window, Tab = self.Tab, Content = content, Holder = frame, Parent = self,
        SectionName = tostring(self.SectionName or "") .. "  ›  " .. (o.Name or "Group"), Collapsed = false, TooltipText = o.Tooltip,
    }, Container)
    function group:SetCollapsed(v)
        self.Collapsed = v == true
        content.Visible = not self.Collapsed
        Tween(chevron, {Rotation = self.Collapsed and -90 or 0}, 0.25)
    end
    function group:SetName(t) title.Text = tostring(t) end
    function group:SetVisible(v) frame.Visible = v ~= false end
    function group:Destroy() frame:Destroy() end
    function group:_reveal()
        if self.Collapsed then self:SetCollapsed(false) end
        if self.Parent._reveal then self.Parent:_reveal() end
    end
    local hit = Hitbox(header, 5)
    Tooltip:Attach(hit, function() return group.TooltipText end)
    hit.MouseButton1Click:Connect(function() group:SetCollapsed(not group.Collapsed) end)
    if o.Expanded == false or o.Collapsed then group:SetCollapsed(true) end
    return group
end

function Container:CreateDependencyBox(o)
    o = o or {}
    local frame = New("Frame", {Name = "Depends", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        LayoutOrder = self.Window:_order(), ZIndex = 2, Parent = self.Content})
    List(frame, 6)
    local box = setmetatable({Window = self.Window, Tab = self.Tab, Content = frame, Holder = frame, Parent = self, SectionName = self.SectionName, Deps = {}}, Container)
    function box:Update()
        local ok = true
        for _, dep in ipairs(self.Deps) do
            local ctrl, want = dep[1], dep[2]
            if want == nil then want = true end
            local value = ctrl and ctrl.Value
            if type(want) == "function" then
                if not want(value) then ok = false end
            elseif value ~= want then
                ok = false
            end
        end
        frame.Visible = ok
    end
    function box:SetupDependencies(deps)
        self.Deps = deps or {}
        for _, dep in ipairs(self.Deps) do
            if type(dep[1]) == "table" and dep[1].OnChanged then dep[1]:OnChanged(function() box:Update() end) end
        end
        self:Update()
        return self
    end
    if o.Depends then box:SetupDependencies(o.Depends) end
    if o.Toggle then box:SetupDependencies({{o.Toggle, o.Value == nil and true or o.Value}}) end
    return box
end
Container.AddDependencyBox = Container.CreateDependencyBox

function Container:CreateTabbox(o)
    o = o or {}
    local frame = New("Frame", {Name = "Tabbox", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = self.Window:_order(),
        ZIndex = 2, BackgroundTransparency = 0.4, Theme = {BackgroundColor3 = "Field"}, Parent = self.Content})
    Corner(9, frame)
    Stroke("StrokeSoft", frame)
    List(frame, 0)
    local bar = New("Frame", {Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = frame})
    Padding(bar, 4, 4, 0, 4)
    List(bar, 4, Enum.FillDirection.Horizontal)
    local pages = New("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 2, Parent = frame})
    local tb = {Tabs = {}, Active = nil, Holder = frame}
    local parent = self
    function tb:Select(name)
        local target = self.Tabs[name] or name
        if type(target) ~= "table" then return end
        for _, t in pairs(self.Tabs) do
            local on = t == target
            t.Page.Visible = on
            Tween(t.Label, {TextColor3 = on and Theme.Text or Theme.SubText}, 0.2)
            Tween(t.Underline, {BackgroundTransparency = on and 0 or 1}, 0.2)
        end
        self.Active = target
    end
    function tb:AddTab(name)
        name = tostring(name)
        local btn = New("TextButton", {Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, LayoutOrder = parent.Window:_order(), ZIndex = 4, Parent = bar})
        Padding(btn, 0, 10, 0, 10)
        local lbl = Label({Text = name, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 13, Weight = "SemiBold",
            TextTruncate = Enum.TextTruncate.None, ZIndex = 5, Theme = {TextColor3 = "SubText"}, Parent = btn})
        local underline = New("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 0, 0, 2),
            BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = btn})
        Corner(UDim.new(1, 0), underline)
        AccentGradient(underline)
        local page = New("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = pages})
        Padding(page, 8, 8, 8, 8)
        List(page, 6)
        local sub = setmetatable({Window = parent.Window, Tab = parent.Tab, Content = page, Holder = page, Parent = parent,
            SectionName = tostring(parent.SectionName or "") .. "  ›  " .. name, Page = page, Label = lbl, Underline = underline}, Container)
        function sub:_reveal()
            tb:Select(sub)
            if parent._reveal then parent:_reveal() end
        end
        self.Tabs[name] = sub
        btn.MouseButton1Click:Connect(function() tb:Select(sub) end)
        if not self.Active then self:Select(sub) end
        return sub
    end
    tb.CreateTab = tb.AddTab
    for _, name in ipairs(o.Tabs or {}) do tb:AddTab(name) end
    return tb
end
Container.CreateTabBox = Container.CreateTabbox

--// DATA CONTROLS ------------------------------------------------------------------------------------------------
local function DataShell(container, kind, o, height)
    local c = container:_holder(kind, o)
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, ZIndex = 2,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    Stroke("StrokeSoft", row)
    Padding(row, 9, 10, 10, 10)
    List(row, 7)
    c.Row = row
    local head = New("Frame", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 3, Parent = row})
    c.TitleLabel = Label({Text = c.Name, Position = UDim2.fromOffset(2, 0), Size = UDim2.new(1, -120, 1, 0), TextSize = 14, ZIndex = 3, Parent = head})
    local tools = New("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1, ZIndex = 3, Parent = head})
    List(tools, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right)
    local scroll = New("ScrollingFrame", {Size = UDim2.new(1, 0, 0, height), LayoutOrder = 2, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3, Theme = {BackgroundColor3 = "Field", ScrollBarImageColor3 = "Stroke"}, Parent = row})
    Corner(7, scroll)
    Padding(scroll, 4, 6, 4, 4)
    List(scroll, 2)
    c.Scroll = scroll
    function c:AddTool(text, fn)
        local b = New("TextButton", {Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 4, Theme = {BackgroundColor3 = "Field"}, Parent = tools})
        Corner(5, b)
        Padding(b, 0, 7, 0, 7)
        Label({Text = text, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Weight = "Bold", TextTruncate = Enum.TextTruncate.None,
            ZIndex = 5, Theme = {TextColor3 = "SubText"}, Parent = b})
        HoverColor(b, "Field", "ElementHover")
        b.MouseButton1Click:Connect(fn)
        return b
    end
    return c
end

function Container:CreateList(o)
    o = o or {}
    local c = DataShell(self, "List", o, o.Height or 160)
    c.Callback = o.Callback
    c.Items = {}
    c.Rows = {}
    local function paint()
        for _, r in ipairs(c.Rows) do
            local on = c.Value ~= nil and r.Item.Value == c.Value
            r.Frame.BackgroundTransparency = on and 0 or 1
            r.Title.TextColor3 = on and Theme.Accent or Theme.Text
        end
    end
    local function build()
        for _, r in ipairs(c.Rows) do r.Frame:Destroy() end
        c.Rows = {}
        for i, item in ipairs(c.Items) do
            if type(item) ~= "table" then item = {Label = tostring(item), Value = item}; c.Items[i] = item end
            if item.Value == nil then item.Value = item.Label end
            local hasDesc = item.Description ~= nil and item.Description ~= ""
            local icon = ImageId(item.Icon)
            local f = New("TextButton", {Size = UDim2.new(1, 0, 0, hasDesc and 42 or 32), BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 4,
                Theme = {BackgroundColor3 = "Element"}, Parent = c.Scroll})
            Corner(6, f)
            local x = 10
            if icon then
                local im = New("ImageLabel", {Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 8, 0.5, -12), Image = icon, ZIndex = 5,
                    Theme = {BackgroundColor3 = "Element"}, Parent = f})
                Corner(item.Round and UDim.new(1, 0) or UDim.new(0, 6), im)
                x = 40
            end
            local t = Label({Text = tostring(item.Label or item.Value), Position = UDim2.fromOffset(x, hasDesc and 5 or 0), Size = UDim2.new(1, -(x + 10), 0, hasDesc and 18 or 32),
                TextSize = 13, Weight = "SemiBold", ZIndex = 5, Parent = f})
            if hasDesc then
                Label({Text = item.Description, Position = UDim2.fromOffset(x, 22), Size = UDim2.new(1, -(x + 10), 0, 15), TextSize = 11, Weight = "Regular", ZIndex = 5,
                    Theme = {TextColor3 = "SubText"}, Parent = f})
            end
            local r = {Frame = f, Title = t, Item = item}
            c.Rows[#c.Rows + 1] = r
            f.MouseEnter:Connect(function() if c.Value ~= item.Value then Tween(f, {BackgroundTransparency = 0.5}, 0.12) end end)
            f.MouseLeave:Connect(function() if c.Value ~= item.Value then Tween(f, {BackgroundTransparency = 1}, 0.15) end end)
            f.MouseButton1Click:Connect(function()
                if c.Locked then return end
                c.Value = item.Value
                c:_flag(item.Value)
                paint()
                SafeCall(c.Callback, item.Value, item)
                c:_emit(item.Value, item)
            end)
        end
        if #c.Items == 0 then
            local empty = Label({Text = o.EmptyText or "Nothing to show", Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12,
                ZIndex = 4, Theme = {TextColor3 = "Muted"}, Parent = c.Scroll})
            c.Rows[1] = {Frame = empty, Title = empty, Item = {}}
        end
        paint()
    end
    function c:SetItems(items)
        self.Items = {}
        for _, it in ipairs(items or {}) do table.insert(self.Items, it) end
        build()
        return self
    end
    function c:Add(item) table.insert(self.Items, item); build(); return self end
    function c:Remove(value)
        for i, it in ipairs(self.Items) do
            if it == value or (type(it) == "table" and it.Value == value) then table.remove(self.Items, i) break end
        end
        if self.Value == value then self.Value = nil end
        build()
        return self
    end
    function c:Clear() self.Items = {}; self.Value = nil; build(); return self end
    function c:Get() return self.Value end
    function c:Set(v) self.Value = v; self:_flag(v); paint(); return self end
    c:SetItems(o.Items or {})
    Library:OnThemeChanged(paint)
    return self:_register(c)
end

function Container:CreatePlayerList(o)
    o = o or {}
    o.EmptyText = o.EmptyText or "No other players"
    local userCallback = o.Callback
    o.Callback = nil
    local list = self:CreateList(o)
    local function refresh()
        local items = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if o.IncludeLocal ~= false or p ~= LocalPlayer then
                table.insert(items, {
                    Label = p.DisplayName, Description = "@" .. p.Name .. (p == LocalPlayer and "  ·  you" or ""), Value = p,
                    Icon = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=48&h=48", Round = true,
                })
            end
        end
        table.sort(items, function(a, b) return a.Label:lower() < b.Label:lower() end)
        list:SetItems(items)
    end
    list.Callback = function(p) SafeCall(userCallback, p) end
    list.Refresh = refresh
    list:AddTool("Refresh", refresh)
    refresh()
    Connect(Players.PlayerAdded, function() if list.Holder.Parent then refresh() end end)
    Connect(Players.PlayerRemoving, function(p)
        task.defer(function() if list.Holder.Parent then refresh() end end)
        if list.Value == p then list.Value = nil end
    end)
    return list
end

function Container:CreateTable(o)
    o = o or {}
    local c = DataShell(self, "Table", o, o.Height or 170)
    c.Columns = o.Columns or {}
    c.RowsData = {}
    local headRow
    local function cellRow(values, header, order)
        local f = New("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = (header or order % 2 == 1) and 1 or 0.55, LayoutOrder = order, ZIndex = 4,
            Theme = {BackgroundColor3 = "Element"}, Parent = c.Scroll})
        Corner(5, f)
        local n = math.max(#c.Columns, 1)
        for i, col in ipairs(c.Columns) do
            Label({Text = tostring(values[i] == nil and "" or values[i]), Position = UDim2.new((i - 1) / n, 8, 0, 0), Size = UDim2.new(1 / n, -12, 1, 0),
                TextSize = header and 11 or 12, Weight = header and "Bold" or "Regular", ZIndex = 5, Mono = (not header) and col.Mono or nil,
                Theme = {TextColor3 = header and "Muted" or "Text"}, Parent = f})
        end
        return f
    end
    local function build()
        for _, ch in ipairs(c.Scroll:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end
        local names = {}
        for i, col in ipairs(c.Columns) do names[i] = string.upper(col.Name or col.Key or "") end
        headRow = cellRow(names, true, 0)
        for r, data in ipairs(c.RowsData) do
            local values = {}
            for i, col in ipairs(c.Columns) do values[i] = data[col.Key] end
            cellRow(values, false, r)
        end
    end
    function c:SetRows(rows) self.RowsData = rows or {}; build(); return self end
    function c:AddRow(row) table.insert(self.RowsData, row); build(); return self end
    function c:Clear() self.RowsData = {}; build(); return self end
    function c:SetColumns(cols) self.Columns = cols or {}; build(); return self end
    c:SetRows(o.Rows or {})
    return self:_register(c)
end

function Container:CreateLogConsole(o)
    o = o or {}
    local c = DataShell(self, "Console", o, o.Height or 170)
    local maxLines = o.MaxLines or 120
    c.Lines = {}
    local counter = 0
    local LEVELS = {Log = "SubText", Info = "Info", Success = "Success", Warn = "Warning", Error = "Error"}
    local function push(level, ...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        local msg = table.concat(parts, " ")
        counter = counter + 1
        local line = Label({Text = os.date("%H:%M:%S") .. "  " .. msg, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
            TextSize = 12, Mono = true, LayoutOrder = counter, ZIndex = 4, Theme = {TextColor3 = LEVELS[level] or "SubText"}, Parent = c.Scroll})
        table.insert(c.Lines, {Level = level, Text = msg, Label = line})
        while #c.Lines > maxLines do
            local old = table.remove(c.Lines, 1)
            old.Label:Destroy()
        end
        task.defer(function()
            if c.Scroll.Parent then c.Scroll.CanvasPosition = Vector2.new(0, c.Scroll.AbsoluteCanvasSize.Y) end
        end)
        return c
    end
    function c:Log(...) return push("Log", ...) end
    function c:Info(...) return push("Info", ...) end
    function c:Success(...) return push("Success", ...) end
    function c:Warn(...) return push("Warn", ...) end
    function c:Error(...) return push("Error", ...) end
    function c:Clear()
        for _, l in ipairs(self.Lines) do l.Label:Destroy() end
        self.Lines = {}
        return self
    end
    function c:GetText()
        local out = {}
        for _, l in ipairs(self.Lines) do out[#out + 1] = "[" .. l.Level .. "] " .. l.Text end
        return table.concat(out, "\n")
    end
    c:AddTool("Copy", function() Library:SetClipboard(c:GetText()) end)
    c:AddTool("Clear", function() c:Clear() end)
    return self:_register(c)
end
Container.CreateConsole = Container.CreateLogConsole

function Container:CreateSkeleton(o)
    o = o or {}
    -- Fixed geometry (no AutomaticSize): an avatar dot plus text lines. Earlier builds let
    -- the bars size against an auto-sized parent, which could balloon into one huge pill.
    local c = self:_holder("Skeleton", {Name = o.Name or "Loading"})
    local lines = math.clamp(math.floor(tonumber(o.Lines) or 3), 1, 6)
    local height = 16 + 14 + (lines - 1) * 16 + 14
    local row = New("Frame", {Name = "Row", Size = UDim2.new(1, 0, 0, math.max(height, 58)), LayoutOrder = 1, ZIndex = 2, ClipsDescendants = true,
        Theme = {BackgroundColor3 = "Element"}, Parent = c.Holder})
    Corner(8, row)
    Stroke("StrokeSoft", row)
    c.Row = row
    local tweens = {}
    local function shimmer(frame)
        local g = New("UIGradient", {
            Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 0)}),
            Offset = Vector2.new(-1, 0), Parent = frame,
        })
        if not Library.ReducedMotion then
            local t = TweenService:Create(g, TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1), {Offset = Vector2.new(1, 0)})
            t:Play()
            tweens[#tweens + 1] = t
        end
    end
    local avatar = New("Frame", {Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(30, 30), ZIndex = 3, BackgroundColor3 = Color3.new(1, 1, 1), Parent = row})
    Bind(avatar, "BackgroundColor3", "Field")
    Corner(UDim.new(1, 0), avatar)
    shimmer(avatar)
    local widths = {0.42, 0.78, 0.6, 0.7, 0.5, 0.66}
    for i = 1, lines do
        local h = i == 1 and 12 or 9
        local y = 16 + (i == 1 and 0 or (14 + (i - 2) * 16 + 4))
        local bar = New("Frame", {Position = UDim2.fromOffset(56, y), Size = UDim2.new(widths[i], -56, 0, h), ZIndex = 3, BackgroundColor3 = Color3.new(1, 1, 1), Parent = row})
        Bind(bar, "BackgroundColor3", "Field")
        Corner(UDim.new(1, 0), bar)
        shimmer(bar)
    end
    row.Destroying:Connect(function() for _, t in ipairs(tweens) do t:Cancel() end end)
    -- Hide the placeholder once real content is ready.
    function c:SetLoaded(loaded)
        self:SetVisible(loaded ~= true)
        for _, t in ipairs(tweens) do
            if loaded then t:Pause() elseif not Library.ReducedMotion then t:Play() end
        end
        return self
    end
    function c:Finish() return self:SetLoaded(true) end
    return c
end

-- Linoria-style aliases (AddToggle, AddSlider...) and tab-level shortcuts.
do
    local names = {}
    for k, v in pairs(Container) do
        if type(v) == "function" and string.sub(k, 1, 6) == "Create" then names[k] = v end
    end
    for k, v in pairs(names) do
        local suffix = string.sub(k, 7)
        if Container["Add" .. suffix] == nil then Container["Add" .. suffix] = v end
        if Tab[k] == nil then
            Tab[k] = function(self, ...)
                local section = implicitSection(self)
                return section[k](section, ...)
            end
        end
    end
end

--// DASHBOARD -----------------------------------------------------------------------------------------------------
function Window:CreateDashboard(o)
    o = o or {}
    -- A dashboard named like the native Home tab extends it instead of adding a second Home.
    if self.HomeDash and (o.Name == nil or o.Name == self.HomeTab.Name) then
        local dash = self.HomeDash
        if o.Greeting then dash:SetGreeting(o.Greeting) end
        if o.Subtitle then dash:SetSubtitle(o.Subtitle) end
        for _, card in ipairs(o.Cards or {}) do dash:AddCard(card) end
        return dash
    end
    local tab = self:CreateTab({Name = o.Name or "Home", Icon = o.Icon or Library.Icons.Home, Description = o.Description})
    local hero = New("Frame", {Name = "Hero", Size = UDim2.new(1, 0, 0, 112), LayoutOrder = 0, ZIndex = 2,
        Theme = {BackgroundColor3 = "Panel", BackgroundTransparency = CardAlpha}, Parent = tab.Full})
    Corner(12, hero)
    Stroke("StrokeSoft", hero)
    local wash = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = hero})
    Corner(12, wash)
    New("UIGradient", {
        Rotation = 0, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.78), NumberSequenceKeypoint.new(0.7, 0.96), NumberSequenceKeypoint.new(1, 1)}),
        Theme = {Color = function(t) return ColorSequence.new(t.Accent, t.Accent2) end}, Parent = wash,
    })
    local avatar = New("ImageLabel", {Size = UDim2.fromOffset(64, 64), Position = UDim2.new(0, 20, 0.5, -32), ZIndex = 3,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", Theme = {BackgroundColor3 = "Element"}, Parent = hero})
    Corner(UDim.new(1, 0), avatar)
    Stroke("Accent", avatar, 2, 0.2)
    local greeting = Label({Text = o.Greeting or ("Welcome back, " .. LocalPlayer.DisplayName), Position = UDim2.fromOffset(100, 28), Size = UDim2.new(1, -120, 0, 28),
        Weight = "Bold", TextSize = 22, ZIndex = 3, Parent = hero})
    local subtitle = Label({Text = o.Subtitle or (Library:GetExecutor() .. "  ·  " .. #Players:GetPlayers() .. " players in server"), Position = UDim2.fromOffset(100, 58),
        Size = UDim2.new(1, -120, 0, 18), TextSize = 13, Weight = "Regular", ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = hero})
    local dash = {Tab = tab, Hero = hero, Cards = {}}
    function dash:SetGreeting(t) greeting.Text = tostring(t) end
    function dash:SetSubtitle(t) subtitle.Text = tostring(t) end
    function dash:AddCard(card)
        card = card or {}
        local section = tab:CreateSection({Name = card.Name or "Card", Side = card.Side or "Auto", Icon = card.Icon, Description = card.Description})
        for _, m in ipairs(card.Metrics or {}) do section:CreateMetric(m) end
        table.insert(self.Cards, section)
        return section
    end
    for _, card in ipairs(o.Cards or {}) do dash:AddCard(card) end
    return dash
end

--// NATIVE HOME TAB ---------------------------------------------------------------------------------------------
-- Every window opens on a native Home: greeting, live session stats, quick actions (with
-- Reload RenCore), server info and tips. Disable with CreateWindow({Home = false}).
local function Greeting()
    local hour = tonumber(os.date("%H")) or 12
    if hour < 5 then return "Good night" elseif hour < 12 then return "Good morning" elseif hour < 18 then return "Good afternoon" end
    return "Good evening"
end

local function FormatDuration(seconds)
    seconds = math.floor(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end

function Window:_createHomeTab()
    local o = self.Options
    if o.Home == false or o.NativeHome == false then return end
    local win = self
    local tab = self:CreateTab({Name = o.HomeName or "Home", Icon = Library.Icons.Home, Description = "Session overview and quick actions"})
    tab.Native = true
    self.HomeTab = tab
    local started = os.clock()

    -- Hero -------------------------------------------------------------------------------
    local hero = New("Frame", {Name = "Hero", Size = UDim2.new(1, 0, 0, 120), LayoutOrder = 0, ZIndex = 2, ClipsDescendants = true,
        Theme = {BackgroundColor3 = "Panel", BackgroundTransparency = CardAlpha}, Parent = tab.Full})
    Corner(12, hero)
    Stroke("StrokeSoft", hero)
    local wash = New("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 2, Parent = hero})
    Corner(12, wash)
    New("UIGradient", {
        Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.65, 0.96), NumberSequenceKeypoint.new(1, 1)}),
        Theme = {Color = function(t) return ColorSequence.new(t.Accent, t.Accent2) end}, Parent = wash,
    })
    local avatar = New("ImageLabel", {Size = UDim2.fromOffset(68, 68), Position = UDim2.new(0, 22, 0.5, -34), ZIndex = 3,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", Theme = {BackgroundColor3 = "Element"}, Parent = hero})
    Corner(UDim.new(1, 0), avatar)
    Stroke("Accent", avatar, 2, 0.15)
    local textBox = New("Frame", {Position = UDim2.fromOffset(108, 0), Size = UDim2.new(1, -128, 1, 0), BackgroundTransparency = 1, ZIndex = 3, Parent = hero})
    local greeting = Label({Text = Greeting() .. ", " .. LocalPlayer.DisplayName, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 28),
        Weight = "Bold", TextSize = 22, ZIndex = 3, Parent = textBox})
    local subtitle = Label({Text = "Loading game info...", Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 17), TextSize = 13, Weight = "Regular",
        ZIndex = 3, Theme = {TextColor3 = "SubText"}, Parent = textBox})
    local chips = New("Frame", {Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, ZIndex = 3, Parent = textBox})
    List(chips, 6, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
    local function chip(text, order, dotToken)
        local f = New("Frame", {Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, ZIndex = 4,
            Theme = {BackgroundColor3 = "Element"}, Parent = chips})
        Corner(UDim.new(1, 0), f)
        Stroke("StrokeSoft", f)
        Padding(f, 0, 9, 0, dotToken and 7 or 9)
        List(f, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
        if dotToken then
            local d = New("Frame", {Size = UDim2.fromOffset(6, 6), LayoutOrder = 1, ZIndex = 5, Theme = {BackgroundColor3 = dotToken}, Parent = f})
            Corner(UDim.new(1, 0), d)
        end
        local l = Label({Text = text, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Weight = "SemiBold",
            TextTruncate = Enum.TextTruncate.None, LayoutOrder = 2, ZIndex = 5, Theme = {TextColor3 = "SubText"}, Parent = f})
        return l
    end
    local playersChip = chip(#Players:GetPlayers() .. " in server", 1, "Success")
    chip(Library:GetExecutor(), 2)
    chip("RenLib " .. Library.Version, 3)

    local reloadHero = ActionButton({Text = "Reload RenCore", Primary = true, Height = 34, AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -20, 0.5, 0), ZIndex = 4, Parent = hero})
    local function confirmReload()
        win:Dialog({
            Title = "Reload RenCore?",
            Content = "This interface unloads, then the official RenCore selector starts again. Unsaved changes to configs are lost.",
            Actions = {{Name = "Cancel"}, {Name = "Reload", Primary = true, Callback = function() Library:RelaunchRenCore(o.BeforeRelaunch) end}},
        })
    end
    reloadHero.MouseButton1Click:Connect(confirmReload)
    -- Keep the hero text clear of the button; on narrow windows the button folds away
    -- (Quick actions below still has it).
    local function fitHero()
        local s = math.max(Library.Scale, 0.01)
        local wide = hero.AbsoluteSize.X / s >= 600
        reloadHero.Visible = wide
        textBox.Size = UDim2.new(1, wide and -(128 + reloadHero.AbsoluteSize.X / s + 16) or -128, 1, 0)
    end
    hero:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHero)
    task.defer(fitHero)

    task.spawn(function()
        local name
        pcall(function() name = Service("MarketplaceService"):GetProductInfo(game.PlaceId).Name end)
        if hero.Parent then subtitle.Text = (name or "Unknown experience") .. "  ·  place " .. tostring(game.PlaceId) end
    end)

    -- Session stats ------------------------------------------------------------------------
    local session = tab:CreateSection({Name = "Session", Side = "Left", Icon = Library.Icons.Dashboard})
    local stats = session:CreateStats({Columns = 2, Items = {
        {Name = "Players", Value = #Players:GetPlayers(), Detail = "In this server"},
        {Name = "Frame rate", Value = "--", Detail = "Frames per second"},
        {Name = "Ping", Value = "--", Detail = "Round trip"},
        {Name = "Session", Value = "0:00", Detail = "Since RenLib loaded"},
    }})

    -- Quick actions --------------------------------------------------------------------------
    local actions = tab:CreateSection({Name = "Quick actions", Side = "Right", Icon = Library.Icons.Play})
    actions:CreateButton({Name = "Reload RenCore", Description = "Unload this hub and reopen the RenCore selector", Primary = true, Icon = Library.Icons.Restore,
        Callback = confirmReload})
    actions:CreateButton({Name = "Rejoin server", Description = "Reconnect to this same server", Confirm = "Click again to rejoin",
        Callback = function() Library:Rejoin() end})
    actions:CreateButton({Name = "Copy server ID", Description = "JobId, for joining friends or bug reports", Callback = function()
        local ok = Library:SetClipboard(game.JobId)
        Library:Notify({Title = ok and "Copied" or "Clipboard unavailable", Content = ok and "Server ID is on your clipboard." or game.JobId,
            Type = ok and "Success" or "Warning", Duration = 3})
    end})
    actions:CreateButton({Name = "Keybind manager", Description = "Rebind, pin and reset every shortcut", Icon = Library.Icons.Edit,
        Callback = function() Keybinds:Show(win) end})
    actions:CreateButton({Name = "Interface settings", Description = "Themes, scale, overlays and configs", Icon = Library.Icons.Settings,
        Callback = function() if win.SettingsTab then win:SelectTab(win.SettingsTab) end end})

    -- Server info --------------------------------------------------------------------------------
    local server = tab:CreateSection({Name = "Server", Side = "Left", Icon = Library.Icons.Layers})
    local info = server:CreateTable({Name = "Details", Height = 5 * 28 + 30, Columns = {{Name = "Field", Key = "K"}, {Name = "Value", Key = "V", Mono = true}}})
    local function serverRows()
        local job = tostring(game.JobId)
        info:SetRows({
            {K = "Place ID", V = tostring(game.PlaceId)},
            {K = "Server", V = job ~= "" and (string.sub(job, 1, 8) .. "...") or "Studio"},
            {K = "Server age", V = FormatDuration(workspace.DistributedGameTime)},
            {K = "Executor", V = Library:GetExecutor()},
            {K = "Library", V = "RenLib " .. Library.Version .. " " .. Library.Codename},
        })
    end
    serverRows()

    -- Tips -------------------------------------------------------------------------------------------
    local tips = tab:CreateSection({Name = "Tips", Side = "Right", Icon = Library.Icons.Bell})
    local key = Library._toggleBind and Keybinds.Display(Library._toggleBind.Key) or "RightShift"
    tips:CreateParagraph({Title = "Getting around", Content = table.concat({
        "•  " .. (Library.TouchOnly and "Use the minimize button; the floating logo brings the hub back." or ("Press " .. key .. " to hide or show the hub.")),
        "•  " .. (Library.TouchOnly and "Search finds any option across every tab." or "Ctrl+F searches every option across every tab."),
        "•  Key chips with a small mode tag have options: " .. (Library.TouchOnly and "press and hold them." or "right-click them."),
        "•  Save your setup in Settings › Configs and mark it to autoload.",
    }, "\n")})

    -- Live values: one Heartbeat counter, text only refreshed once per second while Home is on screen.
    local frames, elapsed, serverTick = 0, 0, 0
    Connect(RunService.Heartbeat, function(dt)
        frames = frames + 1
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        local fps = math.floor(frames / elapsed + 0.5)
        frames, elapsed = 0, 0
        if not (win.Visible and win.ActiveTab == tab and hero.Parent) then return end
        local ping = 0
        pcall(function() ping = math.floor(LocalPlayer:GetNetworkPing() * 1000) end)
        stats:Set("Frame rate", fps)
        stats:SetColor("Frame rate", (fps >= 50 and Theme.Text) or (fps >= 30 and Theme.Warning) or Theme.Error)
        stats:Set("Ping", ping .. " ms")
        stats:Set("Session", FormatDuration(os.clock() - started))
        serverTick = serverTick + 1
        if serverTick >= 10 then serverTick = 0; serverRows() end
    end)
    local function playersChanged()
        task.defer(function()
            if not hero.Parent then return end
            local n = #Players:GetPlayers()
            playersChip.Text = n .. " in server"
            stats:Set("Players", n)
        end)
    end
    Connect(Players.PlayerAdded, playersChanged)
    Connect(Players.PlayerRemoving, playersChanged)

    -- Dashboard API on top of the native Home --------------------------------------------------------
    local dash = {Tab = tab, Hero = hero, Cards = {}, Stats = stats}
    function dash:SetGreeting(t) greeting.Text = tostring(t) end
    function dash:SetSubtitle(t) subtitle.Text = tostring(t) end
    function dash:AddCard(card)
        card = card or {}
        local section = tab:CreateSection({Name = card.Name or "Card", Side = card.Side or "Auto", Icon = card.Icon, Description = card.Description})
        for _, m in ipairs(card.Metrics or {}) do section:CreateMetric(m) end
        table.insert(self.Cards, section)
        return section
    end
    self.HomeDash = dash
    return tab
end

--// NATIVE BIND ROW (used by settings) ------------------------------------------------------------------------
function Container:CreateBindRow(bind, o)
    o = o or {}
    local c = self:_holder("Keybind", {Name = o.Name or bind.Name, Description = o.Description, Tooltip = o.Tooltip})
    local row = self:_row(c, {RightWidth = 96})
    local chip, label, stroke = KeyChip(row, 7)
    label.Text = Keybinds.Display(bind.Key)
    chip.MouseButton1Click:Connect(function() StartRebind(c.Window, chip, label, bind, stroke) end)
    Keybinds:OnChanged(function() if chip.Parent then label.Text = Keybinds.Display(bind.Key) end end)
    self:_hover(c, row)
    return self:_register(c)
end

--// KEYBIND MANAGER UI -----------------------------------------------------------------------------------------
function Keybinds:Show(win)
    win = win or Library.Window
    if not win then return end
    if not win.Visible then win:SetVisible(true) end
    local listener
    local query = ""
    local scroll
    local function refresh()
        if not scroll or not scroll.Parent then return end
        for _, ch in ipairs(scroll:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
        local shown = 0
        for i, bind in ipairs(Keybinds.List) do
            local hay = string.lower(bind.Name .. " " .. (bind.Path or "") .. " " .. bind.Key)
            if not bind.Hidden and (query == "" or string.find(hay, query, 1, true)) then
                shown = shown + 1
                local conflicts = Keybinds:GetConflicts(bind)
                local row = New("Frame", {Size = UDim2.new(1, 0, 0, 46), LayoutOrder = i, ZIndex = 9, Theme = {BackgroundColor3 = "Element"}, Parent = scroll})
                Corner(8, row)
                Stroke(#conflicts > 0 and "Warning" or "StrokeSoft", row, 1, #conflicts > 0 and 0.3 or 0)
                Label({Text = bind.Name, Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -250, 0, 17), Weight = "SemiBold", TextSize = 13, ZIndex = 10, Parent = row})
                local sub = bind.Path or (bind.System and "Interface" or "")
                if #conflicts > 0 then sub = "Conflicts with " .. conflicts[1].Name end
                Label({Text = sub, Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -250, 0, 14), TextSize = 11, Weight = "Regular", ZIndex = 10,
                    Theme = {TextColor3 = #conflicts > 0 and "Warning" or "SubText"}, Parent = row})
                local tools = New("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(0, 28),
                    AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, ZIndex = 10, Parent = row})
                List(tools, 5, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
                local function tool(text, order, fn, accent)
                    local b = New("TextButton", {Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, ZIndex = 11,
                        Theme = {BackgroundColor3 = "Field"}, Parent = tools})
                    Corner(7, b)
                    Stroke(accent and "Accent" or "StrokeSoft", b, 1, accent and 0.4 or 0)
                    Padding(b, 0, 9, 0, 9)
                    local l = Label({Text = text, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 11, Weight = "Bold",
                        TextTruncate = Enum.TextTruncate.None, ZIndex = 12, Theme = {TextColor3 = accent and "Accent" or "SubText"}, Parent = b})
                    HoverColor(b, "Field", "ElementHover")
                    b.MouseButton1Click:Connect(function() fn(b, l) end)
                    return b, l
                end
                if not bind.System then
                    tool(bind.Mode, 1, function(b) ModePopup(win, b, bind) end)
                end
                local keyBtn, keyLabel = tool(Keybinds.Display(bind.Key), 2, function(b, l) StartRebind(win, b, l, bind) end)
                keyLabel.FontFace = GetFont(Enum.FontWeight.Bold, true)
                keyBtn.MouseButton2Click:Connect(function() if not bind.System then ModePopup(win, keyBtn, bind) end end)
                tool(Keybinds:IsPinned(bind) and "Unpin" or "Pin", 3, function() Keybinds:SetPinned(bind, not Keybinds:IsPinned(bind)) end, Keybinds:IsPinned(bind))
                tool("Reset", 4, function() Keybinds:Reset(bind) end)
            end
        end
        if shown == 0 then
            Label({Text = "No keybinds match", Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, ZIndex = 9,
                Theme = {TextColor3 = "Muted"}, Parent = scroll})
        end
    end
    local s = math.max(Library.Scale, 0.01)
    local listHeight = math.clamp(win.Main.AbsoluteSize.Y / s - 260, 120, 320)
    local dialog = win:Dialog({
        Title = "Keybind manager",
        Content = Library.TouchOnly and "Tap a key to choose a new one. Pin a bind to get a draggable on-screen button for it."
            or "Click a key, then press the new one. Backspace clears, Esc cancels. Pin a bind to get an on-screen button.",
        Width = 560,
        Build = function(body)
            local field = New("Frame", {Size = UDim2.new(1, 0, 0, 32), ZIndex = 8, Theme = {BackgroundColor3 = "Field"}, Parent = body})
            Corner(8, field)
            Stroke("StrokeSoft", field)
            local box = New("TextBox", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), BackgroundTransparency = 1, ClearTextOnFocus = false,
                PlaceholderText = "Filter keybinds...", TextSize = 13, Weight = "Medium", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
                Theme = {TextColor3 = "Text", PlaceholderColor3 = "Muted"}, Parent = field})
            box:GetPropertyChangedSignal("Text"):Connect(function()
                query = string.lower(box.Text)
                refresh()
            end)
            scroll = New("ScrollingFrame", {Size = UDim2.new(1, 0, 0, listHeight), BackgroundTransparency = 1, ScrollBarThickness = 3, CanvasSize = UDim2.new(),
                AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 8, Theme = {ScrollBarImageColor3 = "Stroke"}, Parent = body})
            Padding(scroll, 0, 6, 0, 0)
            List(scroll, 5)
        end,
        OnClose = function()
            for i, fn in ipairs(Keybinds.Listeners) do
                if fn == listener then table.remove(Keybinds.Listeners, i) break end
            end
            Keybinds.ActiveDialog = nil
        end,
        Actions = {
            {Name = "Clear all", Close = false, Callback = function() Keybinds:ClearAll() end},
            {Name = "Reset all", Close = false, Callback = function() Keybinds:ResetAll() end},
            {Name = "Done", Primary = true},
        },
    })
    listener = Keybinds:OnChanged(refresh)
    Keybinds.ActiveDialog = dialog
    refresh()
    return dialog
end

function Keybinds:Hide()
    if self.ActiveDialog then self.ActiveDialog:Close() end
end

function Keybinds:Toggle(win)
    if self.ActiveDialog then self:Hide() else self:Show(win) end
end

Library:OnThemeChanged(function() Keybinds:_changed() end)

--// SETTINGS TAB -------------------------------------------------------------------------------------------------
local function Throttle(delay, fn)
    local pending, scheduled = nil, false
    return function(...)
        pending = table.pack(...)
        if scheduled then return end
        scheduled = true
        task.delay(delay, function()
            scheduled = false
            fn(table.unpack(pending, 1, pending.n))
        end)
    end
end

function Window:_createSettingsTab()
    if self.Options.ShowSettings == false then
        self.Gear.Visible = false
        return
    end
    local win = self
    local tab = self:CreateTab({Name = "Settings", Icon = Library.Icons.Settings, System = true, NoButton = true,
        Description = "Look, interface, configs and system"})
    self.SettingsTab = tab

    -- Page switcher: four short pages instead of one long wall of options. -------------------
    local PAGES = {"Appearance", "Interface", "Configs", "About"}
    local groups, labels = {}, {}
    local currentPage
    local nav = New("Frame", {Name = "SettingsNav", Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 0, ZIndex = 2, Theme = {BackgroundColor3 = "Field"}, Parent = tab.Full})
    Corner(10, nav)
    Stroke("StrokeSoft", nav)
    local highlight = New("Frame", {Size = UDim2.new(1 / #PAGES, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = nav})
    Corner(8, highlight)
    AccentGradient(highlight)
    local function selectPage(page, instant)
        currentPage = page
        local index = table.find(PAGES, page) or 1
        Tween(highlight, {Position = UDim2.new((index - 1) / #PAGES, 3, 0, 3)}, instant and 0 or 0.3)
        for name, l in pairs(labels) do l.TextColor3 = (name == page) and Theme.AccentText or Theme.SubText end
        for name, cards in pairs(groups) do
            for _, card in ipairs(cards) do card.Visible = name == page end
        end
        tab.Page.CanvasPosition = Vector2.zero
    end
    for i, page in ipairs(PAGES) do
        local b = New("TextButton", {Position = UDim2.fromScale((i - 1) / #PAGES, 0), Size = UDim2.fromScale(1 / #PAGES, 1), BackgroundTransparency = 1, ZIndex = 4, Parent = nav})
        labels[page] = Label({Text = page, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, Weight = "SemiBold",
            ZIndex = 5, Theme = {}, Parent = b})
        b.MouseButton1Click:Connect(function() selectPage(page) end)
    end
    Library:OnThemeChanged(function() if currentPage then selectPage(currentPage, true) end end)

    local function section(page, opts)
        local s = tab:CreateSection(opts)
        groups[page] = groups[page] or {}
        table.insert(groups[page], s.Card)
        -- search results inside settings switch to the right page first
        function s:_reveal()
            if currentPage ~= page then selectPage(page, true) end
            Section._reveal(self)
        end
        return s
    end

    ---------------------------------------------------------------------------------------------
    -- APPEARANCE
    ---------------------------------------------------------------------------------------------
    local look = section("Appearance", {Name = "Theme", Side = "Left", Icon = Library.Icons.Palette})
    do
        local holder = New("Frame", {Name = "Themes", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
            LayoutOrder = self:_order(), ZIndex = 2, Parent = look.Content})
        New("UIGridLayout", {CellSize = UDim2.new(1 / 3, -4, 0, 48), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder})
        local cards = {}
        local function paint()
            for name, card in pairs(cards) do
                local on = Library.ThemeName == name
                card.Stroke.Color = on and Theme.Accent or card.Base
                card.Stroke.Thickness = on and 2 or 1
            end
        end
        for i, name in ipairs(Library.ThemeOrder) do
            local t = Library.Themes[name]
            local card = New("TextButton", {Name = name, LayoutOrder = i, BackgroundColor3 = t.Panel, ZIndex = 3, Parent = holder})
            Corner(8, card)
            local st = New("UIStroke", {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.Stroke, Parent = card})
            Label({Text = name, Position = UDim2.fromOffset(9, 7), Size = UDim2.new(1, -18, 0, 16), TextSize = 12, Weight = "Bold", ZIndex = 4,
                Theme = {}, TextColor3 = t.Text, Parent = card})
            local bar = New("Frame", {Position = UDim2.new(0, 9, 1, -15), Size = UDim2.new(1, -18, 0, 5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = card})
            Corner(UDim.new(1, 0), bar)
            New("UIGradient", {Color = ColorSequence.new(t.Accent, t.Accent2), Parent = bar})
            cards[name] = {Stroke = st, Base = t.Stroke}
            card.MouseButton1Click:Connect(function()
                Library.AccentOverride = nil
                Library:SetTheme(name)
            end)
        end
        paint()
        Library:OnThemeChanged(paint)
        self:_index({Name = "Theme", Description = "Presets", Section = "Theme", Tab = tab, Holder = holder, Kind = "Theme", Reveal = function() look:_reveal() end})
    end
    local applyAccent = Throttle(0.08, function(color) Library:SetAccent(color) end)
    local accentPicker = look:CreateColorPicker({Name = "Accent color", Description = "Overrides the theme's accent", Default = Theme.Accent,
        Callback = function(color) applyAccent(color) end})
    Library:OnThemeChanged(function() accentPicker:Set(Theme.Accent, nil, true) end)
    look:CreateButton({Name = "Reset accent", Icon = Library.Icons.Restore, Callback = function()
        Library:SetAccent(nil)
        accentPicker:Set(Theme.Accent, nil, true)
    end})

    local windowSec = section("Appearance", {Name = "Window", Side = "Right", Icon = Library.Icons.Glass})
    local applyTransparency = Throttle(0.06, function(v) Library:SetTransparency(v / 100) end)
    windowSec:CreateSlider({Name = "Transparency", Min = 0, Max = 60, Step = 1, Suffix = "%", Default = math.floor(Library.Transparency * 100 + 0.5),
        Callback = function(v) applyTransparency(v) end})
    windowSec:CreateSlider({Name = "Interface scale", Min = 50, Max = 160, Step = 5, Suffix = "%", Default = math.floor(Library.UserScale * 100 + 0.5),
        CallbackMode = "Release", Callback = function(v) Library:SetScale(v) end})
    windowSec:CreateDropdown({Name = "Font", Values = Library.FontOrder, Default = Library.FontName, Callback = function(v) Library:SetFont(v) end})
    windowSec:CreateToggle({Name = "Fit to small screens", Description = "Shrinks the hub on phones and small windows", Default = Library.AutoScale,
        Callback = function(v) Library:SetAutoScale(v) end})
    windowSec:CreateToggle({Name = "Compact sidebar", Default = self.Compact, Callback = function(v) win:SetSidebarCompact(v) end})
    windowSec:CreateToggle({Name = "Reduced motion", Default = Library.ReducedMotion, Callback = function(v) Library:SetReducedMotion(v) end})

    ---------------------------------------------------------------------------------------------
    -- INTERFACE
    ---------------------------------------------------------------------------------------------
    local keys = section("Interface", {Name = "Keybinds", Side = "Left", Icon = Library.Icons.Edit})
    if Library._toggleBind then
        keys:CreateBindRow(Library._toggleBind, {Name = "Show / hide key", Description = "Opens and closes the hub"})
    end
    keys:CreateButton({Name = "Keybind manager", Description = "Rebind, pin and reset every shortcut", Primary = true, Icon = Library.Icons.Edit,
        Callback = function() Keybinds:Show(win) end})
    keys:CreateToggle({Name = "Keybind list on screen", Description = "Small overlay with every bound key and its state", Default = Keybinds.HUDVisible,
        Callback = function(v) Keybinds:SetHUDVisible(v) end})

    local scripts = section("Interface", {Name = "Scripts", Side = "Left", Icon = Library.Icons.Layers})
    local multiple = scripts:CreateToggle({Name = "Multiple scripts at once", Default = Library.MultipleScripts ~= false,
        Description = "On: opening a RenCore script keeps the others running. Off: a new script replaces the old one",
        Callback = function(v) Library:SetMultipleScripts(v) end})
    scripts:CreateButton({Name = "Close other scripts", Description = "Unloads every other open RenCore script",
        Callback = function()
            local count = Library:UnloadOtherScripts()
            Library:Notify({Title = "Scripts", Content = count == 0 and "No other script is open" or (count .. " script(s) closed"), Duration = 3})
        end})
    task.spawn(function()
        while not Library.Unloaded and not Library.MultipleScriptsAsked do task.wait(1) end
        if not Library.Unloaded and multiple:Get() ~= Library.MultipleScripts then multiple:Set(Library.MultipleScripts, true) end
    end)

    local overlays = section("Interface", {Name = "Overlays", Side = "Right", Icon = Library.Icons.Layers})
    overlays:CreateToggle({Name = "Watermark", Description = "FPS, ping and clock in a draggable pill", Default = Library.WatermarkVisible == true,
        Callback = function(v) Library:SetWatermarkVisible(v) end})
    overlays:CreateToggle({Name = "Floating logo", Description = "Appears while the hub is hidden; tap it to reopen", Default = self.FloatEnabled,
        Callback = function(v) win:SetFloatingButton(v) end})
    overlays:CreateSegmented({Name = "Notifications", Values = {"Left", "Right"}, Default = Library.NotifySide,
        Callback = function(v) Library:SetNotificationSide(v) end})
    overlays:CreateButton({Name = "Send a test notification", Icon = Library.Icons.Bell, Callback = function()
        Library:Notify({Title = "Looking good", Content = "Notifications follow your theme and stack neatly.", Type = "Success", Duration = 4})
    end})

    ---------------------------------------------------------------------------------------------
    -- CONFIGS: pick a config on the left, act on it; create new ones on the right.
    ---------------------------------------------------------------------------------------------
    local saved = section("Configs", {Name = "Saved configs", Side = "Left", Icon = Library.Icons.Dashboard})
    local create = section("Configs", {Name = "New config", Side = "Right", Icon = Library.Icons.Check})
    local list, loadBtn, overwriteBtn, autoToggle, deleteBtn
    local actionControls = {}

    local function selected() return list and list:Get() end
    local function syncActions()
        local sel = selected()
        for _, ctrl in ipairs(actionControls) do ctrl:SetLocked(sel == nil, "pick a config above") end
        if autoToggle then autoToggle:Set(sel ~= nil and Library:GetAutoloadConfigName() == sel, true) end
    end
    local function refresh(select)
        local auto = Library:GetAutoloadConfigName()
        local items = {}
        for _, name in ipairs(Library:GetConfigList()) do
            items[#items + 1] = {Label = name, Value = name, Description = (name == auto) and "Loads on startup" or "Saved config"}
        end
        local keep = select or selected()
        list:SetItems(items)
        if keep and table.find(Library:GetConfigList(), keep) then list:Set(keep) else list:Set(nil) end
        syncActions()
    end

    list = saved:CreateList({Name = "Your configs", Height = 150, EmptyText = "No configs yet. Create one on the right.", Callback = function() syncActions() end})
    loadBtn = saved:CreateButton({Name = "Load", Description = "Apply the selected config", Primary = true, Icon = Library.Icons.Play, Callback = function()
        local name = selected()
        if not name then return end
        local ok, err = Library:LoadConfig(name)
        Library:Notify({Title = ok and "Config loaded" or "Load failed", Content = ok and name or tostring(err), Type = ok and "Success" or "Error", Duration = 3})
    end})
    overwriteBtn = saved:CreateButton({Name = "Overwrite with current settings", Confirm = "Click again to overwrite", Icon = Library.Icons.Check, Callback = function()
        local name = selected()
        if not name then return end
        local ok, err = Library:SaveConfig(name)
        Library:Notify({Title = ok and "Config updated" or "Save failed", Content = ok and name or tostring(err), Type = ok and "Success" or "Error", Duration = 3})
    end})
    autoToggle = saved:CreateToggle({Name = "Load on startup", Description = "Only one config can autoload", Callback = function(v)
        local name = selected()
        if not name then return end
        if v then
            Library:SetAutoloadConfig(name)
        elseif Library:GetAutoloadConfigName() == name then
            Library:ClearAutoloadConfig()
        end
        refresh(name)
    end})
    deleteBtn = saved:CreateButton({Name = "Delete", Confirm = "Click again to delete", Icon = Library.Icons.Close, Callback = function()
        local name = selected()
        if not name then return end
        Library:DeleteConfig(name)
        Library:Notify({Title = "Config deleted", Content = name, Duration = 3})
        refresh()
    end})
    actionControls = {loadBtn, overwriteBtn, autoToggle, deleteBtn}

    local nameInput = create:CreateInput({Name = "Name", Placeholder = "e.g. legit, rage, farming"})
    create:CreateButton({Name = "Save as new config", Description = "Stores every option that has a flag", Primary = true, Icon = Library.Icons.Check,
        Callback = function()
            local name = CleanName(nameInput.Box.Text)
            if not name then
                return Library:Notify({Title = "Name needed", Content = "Letters, numbers, spaces, - and _ only.", Type = "Warning", Duration = 3})
            end
            local ok, err = Library:SaveConfig(name)
            Library:Notify({Title = ok and "Config saved" or "Save failed", Content = ok and name or tostring(err), Type = ok and "Success" or "Error", Duration = 3})
            if ok then nameInput:Set("", true) end
            refresh(name)
        end})
    create:CreateParagraph({Title = "How configs work", Content = "Save your current options under a name, then pick it on the left to load it later, "
        .. "overwrite it, or have it load automatically every time.\nStored in " .. (Storage.Persistent and ("workspace/" .. ConfigDir()) or "memory (this session only)") .. "."})
    refresh()

    ---------------------------------------------------------------------------------------------
    -- ABOUT
    ---------------------------------------------------------------------------------------------
    local about = section("About", {Name = "RenLib " .. Library.Version, Side = "Left", Icon = Library.Icons.Dashboard})
    about:CreateStats({Columns = 2, Items = {
        {Name = "Version", Value = Library.Version, Detail = Library.Codename},
        {Name = "Device", Value = Library.TouchOnly and "Touch" or "Desktop", Detail = "Scale " .. math.floor(Library.Scale * 100 + 0.5) .. "%"},
        {Name = "Executor", Value = Library:GetExecutor(), Detail = Storage.Persistent and "File storage" or "Memory storage"},
        {Name = "Place", Value = tostring(game.PlaceId), Detail = "Current experience"},
    }})
    local system = section("About", {Name = "System", Side = "Right", Icon = Library.Icons.Layers})
    system:CreateButton({Name = "Reload RenCore", Description = "Unload this hub and reopen the RenCore selector", Primary = true, Icon = Library.Icons.Restore,
        Callback = function()
            win:Dialog({Title = "Reload RenCore?", Content = "This interface unloads, then the official RenCore selector starts again.",
                Actions = {{Name = "Cancel"}, {Name = "Reload", Primary = true, Callback = function() Library:RelaunchRenCore(win.Options.BeforeRelaunch) end}}})
        end})
    system:CreateButton({Name = "Copy diagnostics", Description = "Version, executor and device, for bug reports", Callback = function()
        local text = table.concat({
            "RenLib " .. Library.Version .. " " .. Library.Codename,
            "Executor: " .. Library:GetExecutor(),
            "Device: " .. (Library.TouchOnly and "Touch" or "Desktop") .. ", scale " .. math.floor(Library.Scale * 100 + 0.5) .. "%",
            "Theme: " .. tostring(Library.ThemeName) .. ", transparency " .. math.floor(Library.Transparency * 100 + 0.5) .. "%",
            "Storage: " .. (Storage.Persistent and "files" or "memory"),
            "Place: " .. tostring(game.PlaceId) .. ", job " .. tostring(game.JobId),
        }, "\n")
        local ok = Library:SetClipboard(text)
        Library:Notify({Title = ok and "Diagnostics copied" or "Clipboard unavailable", Content = ok and "Paste it in your bug report." or text, Type = ok and "Success" or "Warning"})
    end})
    system:CreateButton({Name = "Unload interface", Description = "Removes the hub and releases every keybind and connection", Confirm = "Click again to unload",
        Icon = Library.Icons.Close, Callback = function() Library:Unload() end})

    selectPage("Appearance", true)
end

--// RAYFIELD COMPATIBILITY ------------------------------------------------------------------------------------------
function Library:CreateRayfieldAdapter()
    local lib = self
    local adapter = {Flags = lib.Flags}
    function adapter:Notify(o)
        o = o or {}
        return lib:Notify({Title = o.Title, Content = o.Content, Duration = o.Duration})
    end
    function adapter:LoadConfiguration() return lib:LoadAutoloadConfig() end
    function adapter:Destroy() lib:Unload() end
    function adapter:SetVisibility(v) for _, w in ipairs(lib.Windows) do w:SetVisible(v) end end
    function adapter:IsVisible() return lib.Window ~= nil and lib.Window.Visible end
    function adapter:CreateWindow(o)
        o = o or {}
        local cs = o.ConfigurationSaving
        local win = lib:CreateWindow({
            Name = o.Name, Subtitle = o.LoadingSubtitle, Icon = (o.Icon ~= 0) and o.Icon or nil,
            ConfigFolder = type(cs) == "table" and cs.FolderName or nil, ToggleKey = o.ToggleUIKeybind,
        })
        local w = {Window = win}
        function w:CreateTab(name, icon)
            local tab = win:CreateTab({Name = name, Icon = (icon ~= 0) and icon or nil})
            local current
            local function sec()
                if not current then current = tab:CreateSection({Name = "", Side = "Full"}) end
                return current
            end
            local t = {Tab = tab}
            function t:CreateSection(n)
                current = tab:CreateSection({Name = n, Side = "Full"})
                local s = current
                return {Set = function(_, x) s:SetName(x) end}
            end
            function t:CreateDivider() return sec():CreateDivider() end
            function t:CreateButton(x) return sec():CreateButton({Name = x.Name, Callback = x.Callback}) end
            function t:CreateToggle(x) return sec():CreateToggle({Name = x.Name, Default = x.CurrentValue, Flag = x.Flag, Callback = x.Callback}) end
            function t:CreateSlider(x)
                local r = x.Range or {0, 100}
                return sec():CreateSlider({Name = x.Name, Min = r[1], Max = r[2], Step = x.Increment or 1, Suffix = x.Suffix and (" " .. x.Suffix) or nil,
                    Default = x.CurrentValue, Flag = x.Flag, Callback = x.Callback})
            end
            function t:CreateDropdown(x)
                local multi = x.MultipleOptions == true
                return sec():CreateDropdown({Name = x.Name, Values = x.Options, Default = x.CurrentOption, Multi = multi, Flag = x.Flag,
                    Callback = function(v)
                        if x.Callback then x.Callback(multi and v or {v}) end
                    end})
            end
            function t:CreateInput(x)
                return sec():CreateInput({Name = x.Name, Placeholder = x.PlaceholderText, Default = x.CurrentValue,
                    ClearOnFocus = x.RemoveTextAfterFocusLost, Flag = x.Flag, Callback = x.Callback})
            end
            function t:CreateKeybind(x)
                return sec():CreateKeyPicker({Name = x.Name, Default = x.CurrentKeybind, Mode = x.HoldToInteract and "Hold" or "Press", Flag = x.Flag,
                    Callback = function(_, state) if x.Callback then x.Callback(state) end end})
            end
            function t:CreateColorPicker(x)
                return sec():CreateColorPicker({Name = x.Name, Default = x.Color, Flag = x.Flag, Callback = x.Callback})
            end
            function t:CreateLabel(text, _, color) return sec():CreateLabel({Text = text, Color = color}) end
            function t:CreateParagraph(x) return sec():CreateParagraph({Title = x.Title, Content = x.Content}) end
            return t
        end
        function w:Notify(x) return adapter:Notify(x) end
        return w
    end
    return adapter
end

--// LIFECYCLE ----------------------------------------------------------------------------------------------------------
function Library:Toggle()
    for _, w in ipairs(self.Windows) do w:Toggle() end
end

function Library:SetToggleKey(key)
    if self._toggleBind then Keybinds:SetKey(self._toggleBind, key, false) else self.ToggleKey = NormalizeKey(key) end
end

function Library:OnUnload(fn)
    table.insert(self.OnUnloadCallbacks, fn)
end

function Library:Unload()
    if self.Unloaded then return end
    for _, name in ipairs(table.clone(self.AddonOrder)) do pcall(self.UnregisterAddon, self, name) end
    self.Unloaded = true
    for _, fn in ipairs(self.OnUnloadCallbacks) do pcall(fn) end
    Keybinds.Listening = nil
    ActiveDrag = nil
    for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    table.clear(Connections)
    table.clear(RainbowPickers)
    RainbowConn = nil
    table.clear(Keybinds.List)
    table.clear(Keybinds.PinButtons)
    Tooltip.Token = Tooltip.Token + 1
    pcall(function() ScreenGui:Destroy() end)
    ThemeRegistry = {}
    FontRegistry = {}
    ScaleRegistry = {}
    if Env[SESSION_KEY] == self then Env[SESSION_KEY] = nil end
    local sessions = Env[SESSIONS_KEY]
    if type(sessions) == "table" then
        for i = #sessions, 1, -1 do if sessions[i] == self then table.remove(sessions, i) end end
    end
end
Library.Destroy = Library.Unload

return Library
