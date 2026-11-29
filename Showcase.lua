-- RenLib V9.1 "Seraph" showcase: every control family in one paste.
local RenLib = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/xsakyx/RobloxUILib/main/RenLibB%C3%AAta.lua"
))()

local Window = RenLib:CreateWindow({
    Name = "RenLib",
    Subtitle = "V9.1 Seraph showcase",
    Theme = "Seraph",
    EnableGlobalSearch = true,
})

-- The native Home tab is created automatically; CreateDashboard adds cards to it.
local Home = Window:CreateDashboard({
    Cards = {
        {Name = "Your script", Side = "Left", Metrics = {{Name = "Status", Value = "Ready", Detail = "Replace with your own numbers"}}},
    },
})

Window:CreateTabCategory("Playground")

--------------------------------------------------------------------------------------------
-- CONTROLS
--------------------------------------------------------------------------------------------
local Controls = Window:CreateTab({Name = "Controls", Icon = "Edit"})
local Core = Controls:CreateSection({Name = "Core", Side = "Left"})
Core:CreateToggle({Name = "Enabled", Flag = "DemoEnabled", Default = true, Tooltip = "Hover help works on desktop and with press-and-hold on touch."})
Core:CreateToggle({Name = "Fly", Flag = "DemoFly", Keybind = {Default = "F", Mode = "Toggle"}, Description = "Key chip: click to rebind, right-click (or hold) for its mode"})
Core:CreateSlider({Name = "Walk speed", Flag = "DemoSpeed", Min = 16, Max = 100, Step = 1, Default = 16, Suffix = " studs"})
Core:CreateDropdown({Name = "Target part", Flag = "DemoPart", Values = {"Head", "Torso", "Random"}, Default = "Head"})
Core:CreateDropdown({Name = "Ignore", Flag = "DemoIgnore", Values = {"Friends", "Team", "Bots"}, Multi = true})
Core:CreateInput({Name = "Message", Flag = "DemoMessage", Placeholder = "Type something"})
Core:CreateButton({Name = "Primary action", Primary = true, Callback = function() RenLib:Notify({Title = "Clicked", Content = "Primary button fired.", Type = "Success"}) end})
Core:CreateButton({Name = "Dangerous action", Confirm = "Click again to confirm", Callback = function() RenLib:Notify({Title = "Confirmed", Type = "Warning"}) end})

local Visual = Controls:CreateSection({Name = "Visual", Side = "Right"})
Visual:CreateKeyPicker({Name = "Hold to zoom", Flag = "DemoZoom", Default = "MB2", Mode = "Hold"})
Visual:CreateColorPicker({Name = "ESP color", Flag = "DemoEsp", Default = Color3.fromRGB(139, 92, 246)})
Visual:CreateColorPicker({Name = "Chams color", Flag = "DemoChams", Default = Color3.fromRGB(34, 211, 238)})
local progress = Visual:CreateProgressBar({Name = "Progress", Default = 0.62})
Visual:CreateSegmented({Name = "Quality", Flag = "DemoQuality", Values = {"Low", "Mid", "High"}, Default = "Mid"})
Visual:CreateCallout({Title = "Heads up", Content = "Callouts come in Info, Success, Warning and Error.", Type = "Info"})
Visual:CreateDivider("Text")
Visual:CreateParagraph({Title = "Paragraph", Content = "Wrapped body text for longer explanations."})

--------------------------------------------------------------------------------------------
-- COMPOSITION
--------------------------------------------------------------------------------------------
local Composition = Window:CreateTab({Name = "Composition", Icon = "Layers"})
Composition:SetBadge("New")
local Groups = Composition:CreateSection({Name = "Groups & tabs", Side = "Left"})
local Group = Groups:CreateGroup({Name = "Collapsible group"})
Group:CreateToggle({Name = "Inside a group"})
Group:CreateSlider({Name = "Nested slider", Min = 0, Max = 10, Default = 5})
local Box = Groups:CreateTabbox({Tabs = {"Aim", "Visuals"}})
Box.Tabs.Aim:CreateToggle({Name = "Aim assist"})
Box.Tabs.Visuals:CreateToggle({Name = "Boxes"})
local Advanced = Groups:CreateToggle({Name = "Show advanced"})
local Depends = Groups:CreateDependencyBox({Toggle = Advanced})
Depends:CreateSlider({Name = "Smoothing", Min = 0, Max = 1, Step = 0.05, Default = 0.3})
Depends:CreateInput({Name = "Advanced note", Placeholder = "Only visible while the toggle is on"})
local Skeleton = Groups:CreateSkeleton({Name = "Loading card", Lines = 3})
task.delay(4, function() Skeleton:SetLoaded(true) end) -- placeholder until "data" arrives

local Data = Composition:CreateSection({Name = "Data", Side = "Right"})
Data:CreatePlayerList({Name = "Players"})
Data:CreateTable({Name = "Stats", Columns = {{Name = "Stat", Key = "K"}, {Name = "Value", Key = "V", Mono = true}},
    Rows = {{K = "Version", V = RenLib.Version}, {K = "Executor", V = RenLib:GetExecutor()}}})
local Console = Data:CreateLogConsole({Name = "Console"})
Console:Success("RenLib " .. RenLib.Version .. " loaded")
Console:Warn("Example warning")
Console:Error("Example error")

--------------------------------------------------------------------------------------------
-- Live demo values
--------------------------------------------------------------------------------------------
task.spawn(function()
    local p = 0
    while not RenLib.Unloaded do
        p = (p + 0.07) % 1
        progress:Set(p)
        task.wait(1)
    end
end)

RenLib:SetWatermarkVisible(true)
