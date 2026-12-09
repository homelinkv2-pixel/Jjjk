--[[
    NEXUS | CONTROL SUITE
    Version: 4.0.0
    Platform: Roblox / Delta Executor / Android-first
    Author: NEXUS Project

    Notes:
    - Client-side utility interface and diagnostics.
    - Anti-idle helper uses Roblox's Idled event when available.
    - Theme/config persistence uses executor file APIs when available.
    - No anti-cheat bypass, remote abuse, or unauthorized movement exploits.
    - Fly/Speed are intentionally not implemented for third-party experiences.
]]

repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local VERSION = "4.0.0"
local APP_NAME = "NEXUS"
local CONFIG_FOLDER = "NEXUS"
local CONFIG_FILE = CONFIG_FOLDER .. "/settings.json"

local COLORS = {
    background = Color3.fromRGB(15, 16, 20),
    panel = Color3.fromRGB(22, 24, 29),
    panel2 = Color3.fromRGB(29, 31, 37),
    panel3 = Color3.fromRGB(37, 39, 46),
    text = Color3.fromRGB(235, 237, 242),
    muted = Color3.fromRGB(145, 150, 162),
    accent = Color3.fromRGB(143, 115, 210),
    success = Color3.fromRGB(105, 184, 142),
    warning = Color3.fromRGB(220, 174, 94),
    danger = Color3.fromRGB(205, 105, 112),
}

local DEFAULTS = {
    accent = {143, 115, 210},
    opacity = 0,
    compact = false,
    antiIdle = false,
    showFps = true,
    showCoordinates = true,
    customFov = false,
    fov = 70,
    crosshair = false,
    notifications = true,
    selectedTab = "Overview",
    language = "es",
    favorites = {},
    workspaceLayouts = {},
    workspaceNotes = "",
    themeTransparency = 0,
    windowScale = 1,
    safeMode = false,
}

local Config = {}
for key, value in pairs(DEFAULTS) do
    if type(value) == "table" then
        Config[key] = table.clone(value)
    else
        Config[key] = value
    end
end

local Connections = {}
local Runtime = {
    alive = true,
    antiIdle = false,
    minimized = false,
    activeTab = "Overview",
    fps = 0,
    frameCounter = 0,
    fpsElapsed = 0,
    originalFov = 70,
    colorPickerOpen = false,
}

local function track(connection)
    table.insert(Connections, connection)
    return connection
end

local function disconnectAll()
    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(Connections)
end

Runtime.bindPointerDrag = function(target, onBegin, onMove, onEnd, allowInput)
    local activeInput = nil
    local startPosition = nil
    local lastPosition = nil
    local function isMatchingMove(input)
        if not activeInput then return false end
        if activeInput.UserInputType == Enum.UserInputType.Touch then
            return input == activeInput
        end
        return input.UserInputType == Enum.UserInputType.MouseMovement
            and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
    end
    track(target.InputBegan:Connect(function(input)
        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.Touch and inputType ~= Enum.UserInputType.MouseButton1 then
            return
        end
        if activeInput then return end
        if allowInput and not allowInput(input) then return end
        activeInput = input
        startPosition = Vector2.new(input.Position.X, input.Position.Y)
        lastPosition = startPosition
        if onBegin then onBegin(startPosition, input) end
    end))
    track(UserInputService.InputChanged:Connect(function(input)
        if not isMatchingMove(input) then return end
        lastPosition = Vector2.new(input.Position.X, input.Position.Y)
        if onMove then onMove(lastPosition, lastPosition - startPosition, input) end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if not activeInput then return end
        local matchesEnd = (activeInput.UserInputType == Enum.UserInputType.Touch and input == activeInput)
            or (activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseButton1)
        if not matchesEnd then return end
        local origin = activeInput
        local finishPosition
        if activeInput.UserInputType == Enum.UserInputType.MouseButton1 then
            finishPosition = lastPosition or startPosition
        else
            finishPosition = Vector2.new(input.Position.X, input.Position.Y)
        end
        local delta = finishPosition - startPosition
        local moved = delta.Magnitude >= 6
        activeInput = nil
        startPosition = nil
        lastPosition = nil
        if onEnd then onEnd(finishPosition, delta, origin, moved) end
    end))
end

local function getAccent()
    local c = Config.accent or DEFAULTS.accent
    return Color3.fromRGB(
        math.clamp(tonumber(c[1]) or 143, 0, 255),
        math.clamp(tonumber(c[2]) or 115, 0, 255),
        math.clamp(tonumber(c[3]) or 210, 0, 255)
    )
end

local function notify(title, message, duration)
    if not Config.notifications or not Runtime.alive then return end
    local gui = PlayerGui:FindFirstChild("NEXUS_Control_Suite")
    if not gui then return end
    local toast = Instance.new("Frame")
    toast.Name = "Toast"
    toast.AnchorPoint = Vector2.new(1, 0)
    toast.Position = UDim2.new(1, -16, 0, 16)
    toast.Size = UDim2.fromOffset(245, 68)
    toast.BackgroundColor3 = COLORS.panel2
    toast.BorderSizePixel = 0
    toast.ZIndex = 130
    toast.Parent = gui
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 1, -18)
    bar.Position = UDim2.fromOffset(0, 9)
    bar.BackgroundColor3 = getAccent()
    bar.BorderSizePixel = 0
    bar.ZIndex = 131
    bar.Parent = toast
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
    local titleLabel = Instance.new("TextLabel")
    titleLabel.BackgroundTransparency = 1
    titleLabel.Position = UDim2.fromOffset(14, 9)
    titleLabel.Size = UDim2.new(1, -24, 0, 20)
    titleLabel.Font = Enum.Font.GothamSemibold
    titleLabel.Text = title
    titleLabel.TextSize = 12
    titleLabel.TextColor3 = COLORS.text
    titleLabel.TextXAlignment = Enum.TextXAlignment.Left
    titleLabel.ZIndex = 132
    titleLabel.Parent = toast
    local body = Instance.new("TextLabel")
    body.BackgroundTransparency = 1
    body.Position = UDim2.fromOffset(14, 31)
    body.Size = UDim2.new(1, -24, 0, 25)
    body.Font = Enum.Font.Gotham
    body.Text = message
    body.TextSize = 10
    body.TextWrapped = true
    body.TextColor3 = COLORS.muted
    body.TextXAlignment = Enum.TextXAlignment.Left
    body.ZIndex = 132
    body.Parent = toast
    task.delay(duration or 2.8, function()
        if toast and toast.Parent then
            toast:Destroy()
        end
    end)
end

local function saveConfig()
    if type(writefile) ~= "function" or type(makefolder) ~= "function" then
        notify("Config Manager", "Este entorno no ofrece guardado de archivos.", 3)
        return false
    end
    local ok, err = pcall(function()
        if type(isfolder) ~= "function" or not isfolder(CONFIG_FOLDER) then
            makefolder(CONFIG_FOLDER)
        end
        writefile(CONFIG_FILE, HttpService:JSONEncode(Config))
    end)
    if not ok then
        warn("[NEXUS] No se pudo guardar la configuración: " .. tostring(err))
        notify("Config Manager", "No se pudo guardar la configuración.", 3)
        return false
    end
    notify("Config Manager", "Configuración guardada correctamente.")
    return true
end

local function loadConfig()
    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        return false
    end
    local ok, data = pcall(function()
        if not isfile(CONFIG_FILE) then return nil end
        return HttpService:JSONDecode(readfile(CONFIG_FILE))
    end)
    if not ok or type(data) ~= "table" then return false end
    for key, defaultValue in pairs(DEFAULTS) do
        if data[key] ~= nil then
            if type(defaultValue) == "table" and type(data[key]) == "table" then
                Config[key] = data[key]
            elseif type(defaultValue) == type(data[key]) then
                Config[key] = data[key]
            end
        end
    end
    return true
end

loadConfig()

if type(_G) == "table" and type(_G.NEXUS_ControlSuite) == "table" and type(_G.NEXUS_ControlSuite.Shutdown) == "function" then
    pcall(_G.NEXUS_ControlSuite.Shutdown)
end

local oldGui = PlayerGui:FindFirstChild("NEXUS_Control_Suite")
if oldGui then oldGui:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NEXUS_Control_Suite"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

Runtime.windowZCounter = 70
Runtime.raiseUiWindow = function(targetRoot)
    if not targetRoot or not targetRoot.Parent then return end
    if Runtime.windowZCounter >= 120 then
        local roots = {}
        for _, child in ipairs(ScreenGui:GetChildren()) do
            if child:IsA("GuiObject") then
                local name = child.Name
                if string.sub(name, 1, 12) == "NexusWindow_" or string.sub(name, 1, 14) == "NEXUS3_Window_" then
                    table.insert(roots, child)
                end
            end
        end
        table.sort(roots, function(a, b) return a.ZIndex < b.ZIndex end)
        local base = 70
        for _, root in ipairs(roots) do
            base += 1
            root.ZIndex = base
            for _, descendant in ipairs(root:GetDescendants()) do
                if descendant:IsA("GuiObject") then
                    local depth = 1
                    local ancestor = descendant.Parent
                    while ancestor and ancestor ~= root do
                        if ancestor:IsA("GuiObject") then depth += 1 end
                        ancestor = ancestor.Parent
                    end
                    descendant.ZIndex = base + depth
                end
            end
        end
        Runtime.windowZCounter = base
    end
    Runtime.windowZCounter = math.max(Runtime.windowZCounter or 70, targetRoot.ZIndex) + 1
    local base = Runtime.windowZCounter
    targetRoot.ZIndex = base
    for _, descendant in ipairs(targetRoot:GetDescendants()) do
        if descendant:IsA("GuiObject") then
            local depth = 1
            local ancestor = descendant.Parent
            while ancestor and ancestor ~= targetRoot do
                if ancestor:IsA("GuiObject") then depth += 1 end
                ancestor = ancestor.Parent
            end
            descendant.ZIndex = base + depth
        end
    end
end

local function create(className, properties, parent)
    local object = Instance.new(className)
    local suppliedProperties = properties or {}
    for key, value in pairs(suppliedProperties) do
        object[key] = value
    end
    if object:IsA("GuiObject") then
        if typeof(suppliedProperties.BackgroundColor3) == "Color3" and suppliedProperties.BackgroundColor3 == getAccent() then
            object:SetAttribute("NEXUSAccentBackground", true)
        end
        if typeof(suppliedProperties.TextColor3) == "Color3" and suppliedProperties.TextColor3 == getAccent() then
            object:SetAttribute("NEXUSAccentText", true)
        end
        if typeof(suppliedProperties.ScrollBarImageColor3) == "Color3" and suppliedProperties.ScrollBarImageColor3 == getAccent() then
            object:SetAttribute("NEXUSAccentScrollbar", true)
        end
    end
    if parent and parent:IsA("GuiObject") and object:IsA("GuiObject") and suppliedProperties.ZIndex == nil then
        object.ZIndex = parent.ZIndex + 1
    end
    object.Parent = parent
    return object
end

local function corner(object, radius)
    return create("UICorner", {CornerRadius = UDim.new(0, radius or 9)}, object)
end

local function padding(object, left, right, top, bottom)
    return create("UIPadding", {
        PaddingLeft = UDim.new(0, left or 0),
        PaddingRight = UDim.new(0, right or 0),
        PaddingTop = UDim.new(0, top or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
    }, object)
end

local function label(parent, text, size, color, font)
    return create("TextLabel", {
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or COLORS.text,
        TextSize = size or 12,
        Font = font or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    }, parent)
end

do
    local TweenService = game:GetService("TweenService")
    local overlay = create("Frame", {
        Name = "NEXUSLoadingOverlay",
        BackgroundColor3 = Color3.fromRGB(5, 6, 9),
        BackgroundTransparency = 0.18,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Active = true,
        ZIndex = 200,
    }, ScreenGui)
    local panel = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(320, 194),
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        ZIndex = 201,
    }, overlay)
    corner(panel, 16)
    local logo = create("Frame", {
        Position = UDim2.fromOffset(19, 18),
        Size = UDim2.fromOffset(42, 42),
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        ZIndex = 202,
    }, panel)
    corner(logo, 12)
    local logoText = label(logo, "N", 21, Color3.fromRGB(255, 255, 255), Enum.Font.GothamBlack)
    logoText.Size = UDim2.fromScale(1, 1)
    logoText.TextXAlignment = Enum.TextXAlignment.Center
    logoText.ZIndex = 203
    local titleText = label(panel, "NEXUS", 18, COLORS.text, Enum.Font.GothamBold)
    titleText.Position = UDim2.fromOffset(72, 18)
    titleText.Size = UDim2.new(1, -91, 0, 24)
    titleText.ZIndex = 202
    local subtitleText = label(panel, "CONTROL SUITE  /  MOBILE EDITION", 8, COLORS.muted, Enum.Font.GothamMedium)
    subtitleText.Position = UDim2.fromOffset(73, 43)
    subtitleText.Size = UDim2.new(1, -92, 0, 16)
    subtitleText.ZIndex = 202
    local statusText = label(panel, "Preparando interfaz...", 10, COLORS.muted, Enum.Font.GothamMedium)
    statusText.Position = UDim2.fromOffset(20, 91)
    statusText.Size = UDim2.new(1, -82, 0, 20)
    statusText.ZIndex = 202
    local percentText = label(panel, "08%", 10, getAccent(), Enum.Font.GothamSemibold)
    percentText.AnchorPoint = Vector2.new(1, 0)
    percentText.Position = UDim2.new(1, -20, 0, 91)
    percentText.Size = UDim2.fromOffset(45, 20)
    percentText.TextXAlignment = Enum.TextXAlignment.Right
    percentText.ZIndex = 202
    local progressBack = create("Frame", {
        Position = UDim2.fromOffset(20, 119),
        Size = UDim2.new(1, -40, 0, 7),
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        ZIndex = 202,
    }, panel)
    corner(progressBack, 5)
    local progressFill = create("Frame", {
        Size = UDim2.new(0.08, 0, 1, 0),
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        ZIndex = 203,
    }, progressBack)
    corner(progressFill, 5)
    local footerText = label(panel, "LOCAL INITIALIZATION  •  SECURE UI", 8, COLORS.muted, Enum.Font.GothamMedium)
    footerText.Position = UDim2.fromOffset(20, 146)
    footerText.Size = UDim2.new(1, -40, 0, 18)
    footerText.ZIndex = 202
    Runtime.loadingOverlay = overlay
    Runtime.setLoadingProgress = function(value, message)
        if not overlay.Parent then return end
        local progress = math.clamp(tonumber(value) or 0, 0, 1)
        statusText.Text = message or statusText.Text
        percentText.Text = string.format("%02d%%", math.floor(progress * 100 + 0.5))
        TweenService:Create(progressFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.new(progress, 0, 1, 0),
        }):Play()
    end
    Runtime.finishLoading = function()
        Runtime.setLoadingProgress(1, "Todo listo. Bienvenido.")
        task.delay(0.62, function()
            if not overlay.Parent then return end
            for _, object in ipairs(overlay:GetDescendants()) do
                if object:IsA("TextLabel") or object:IsA("TextButton") then
                    TweenService:Create(object, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
                elseif object:IsA("GuiObject") then
                    TweenService:Create(object, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
                end
            end
            TweenService:Create(overlay, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
            task.delay(0.34, function()
                if overlay.Parent then overlay:Destroy() end
                Runtime.loadingOverlay = nil
            end)
        end)
    end
    task.delay(20, function()
        if overlay.Parent then overlay:Destroy() end
    end)
    task.wait(0.12)
end

local function button(parent, text, callback, height)
    local b = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, height or 38),
        Text = text,
        TextColor3 = COLORS.text,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
    }, parent)
    corner(b, 8)
    track(b.MouseButton1Click:Connect(function()
        if callback then
            local ok, err = pcall(callback)
            if not ok then
                warn("[NEXUS] Acción fallida: " .. tostring(err))
                notify("NEXUS", "La acción no pudo completarse.")
            end
        end
    end))
    return b
end

local function section(parent, title, description)
    local wrap = create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, description and 48 or 27),
    }, parent)
    local titleLabel = label(wrap, title, 13, COLORS.text, Enum.Font.GothamSemibold)
    titleLabel.Size = UDim2.new(1, 0, 0, 22)
    if description then
        local desc = label(wrap, description, 10, COLORS.muted)
        desc.Position = UDim2.fromOffset(0, 23)
        desc.Size = UDim2.new(1, 0, 0, 19)
    end
    return wrap
end

local Main = create("Frame", {
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(570, 390),
    BackgroundColor3 = COLORS.background,
    BorderSizePixel = 0,
}, ScreenGui)
corner(Main, 13)

local Scale = create("UIScale", {Scale = 1}, Main)
local function updateScale()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local viewport = camera.ViewportSize
    if viewport.X < 650 or viewport.Y < 500 then
        Scale.Scale = math.clamp(math.min(viewport.X / 620, viewport.Y / 470), 0.48, 0.92)
    else
        Scale.Scale = 1
    end
end
updateScale()
track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale))
if workspace.CurrentCamera then
    track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

local Header = create("Frame", {
    Name = "Header",
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0,
    Size = UDim2.new(1, 0, 0, 54),
}, Main)
corner(Header, 13)
local HeaderMask = create("Frame", {
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0,
    Position = UDim2.new(0, 0, 1, -12),
    Size = UDim2.new(1, 0, 0, 12),
}, Header)
local Brand = label(Header, "NEXUS", 15, COLORS.text, Enum.Font.GothamBold)
Brand.Position = UDim2.fromOffset(18, 7)
Brand.Size = UDim2.fromOffset(100, 21)
local SubBrand = label(Header, "CONTROL SUITE  /  " .. VERSION, 9, COLORS.muted, Enum.Font.GothamMedium)
SubBrand.Position = UDim2.fromOffset(19, 29)
SubBrand.Size = UDim2.fromOffset(190, 15)
local HeaderDragArea = create("TextButton", {
    Name = "HeaderDragArea",
    AutoButtonColor = false,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, -130, 1, 0),
    Text = "",
    ZIndex = Header.ZIndex + 1,
}, Header)
local MainResizeToggle = create("TextButton", {
    Name = "MainResizeToggle",
    AutoButtonColor = false,
    BackgroundColor3 = COLORS.panel2,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -120, 0, 11),
    Size = UDim2.fromOffset(30, 30),
    Text = "↗",
    TextColor3 = getAccent(),
    TextSize = 12,
    Font = Enum.Font.GothamBold,
}, Header)
corner(MainResizeToggle, 8)
local Minimize = create("TextButton", {
    AutoButtonColor = false,
    BackgroundColor3 = COLORS.panel2,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -82, 0, 11),
    Size = UDim2.fromOffset(30, 30),
    Text = "—",
    TextColor3 = COLORS.text,
    TextSize = 16,
    Font = Enum.Font.GothamMedium,
}, Header)
corner(Minimize, 8)
local Close = create("TextButton", {
    AutoButtonColor = false,
    BackgroundColor3 = COLORS.panel2,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -44, 0, 11),
    Size = UDim2.fromOffset(30, 30),
    Text = "×",
    TextColor3 = COLORS.muted,
    TextSize = 19,
    Font = Enum.Font.Gotham,
}, Header)
corner(Close, 8)

local Sidebar = create("ScrollingFrame", {
    Name = "Sidebar",
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(12, 66),
    Size = UDim2.new(0, 142, 1, -78),
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = getAccent(),
    ScrollingDirection = Enum.ScrollingDirection.Y,
    AutomaticCanvasSize = Enum.AutomaticSize.None,
}, Main)
corner(Sidebar, 10)
padding(Sidebar, 8, 8, 9, 8)
local SideLayout = create("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, Sidebar)

local Content = create("Frame", {
    Name = "Content",
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(164, 66),
    Size = UDim2.new(1, -176, 1, -78),
}, Main)
corner(Content, 10)
local MainResizeGrip = create("TextButton", {
    Name = "MainResizeGrip",
    AutoButtonColor = false,
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -7, 1, -7),
    Size = UDim2.fromOffset(22, 22),
    BackgroundColor3 = COLORS.panel3,
    BorderSizePixel = 0,
    Text = "◢",
    TextColor3 = getAccent(),
    TextSize = 11,
    Font = Enum.Font.GothamBold,
    Visible = false,
    ZIndex = 40,
}, Main)
corner(MainResizeGrip, 6)

local PageHolder = create("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(12, 10),
    Size = UDim2.new(1, -24, 1, -20),
}, Content)

local Pages = {}
local TabButtons = {}
local function createPage(name)
    local page = create("ScrollingFrame", {
        Name = name,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = getAccent(),
        Visible = false,
    }, PageHolder)
    padding(page, 1, 7, 1, 8)
    local layout = create("UIListLayout", {
        Padding = UDim.new(0, 9),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    track(layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        page.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 12)
    end))
    Pages[name] = page
    return page
end

local function makeTab(name, iconText)
    local b = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 37),
        Text = iconText .. "   " .. name,
        TextColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Sidebar)
    padding(b, 10, 5, 0, 0)
    corner(b, 8)
    TabButtons[name] = b
    track(b.MouseButton1Click:Connect(function()
        Runtime.activeTab = name
        for pageName, page in pairs(Pages) do
            page.Visible = pageName == name
        end
        for tabName, tab in pairs(TabButtons) do
            tab.BackgroundColor3 = tabName == name and COLORS.panel3 or COLORS.panel
            tab.TextColor3 = tabName == name and getAccent() or COLORS.muted
        end
    end))
end

local Overview = createPage("Overview")
local Movement = createPage("Movement")
local Visuals = createPage("Visuals")
local Settings = createPage("Settings")
local Credits = createPage("Credits")

makeTab("Overview", "⌂")
makeTab("Movement", "↗")
makeTab("Visuals", "◉")
makeTab("Settings", "⚙")
makeTab("Credits", "i")

local function card(parent, height)
    local frame = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, height),
    }, parent)
    corner(frame, 9)
    padding(frame, 12, 12, 9, 9)
    return frame
end

local function addToggle(parent, title, description, initial, callback)
    local row = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, description and 56 or 44),
    }, parent)
    corner(row, 8)
    local titleLabel = label(row, title, 11, COLORS.text, Enum.Font.GothamMedium)
    titleLabel.Position = UDim2.fromOffset(12, description and 7 or 0)
    titleLabel.Size = UDim2.new(1, -76, 0, description and 20 or 44)
    if description then
        local desc = label(row, description, 9, COLORS.muted)
        desc.Position = UDim2.fromOffset(12, 28)
        desc.Size = UDim2.new(1, -80, 0, 17)
    end
    local toggle = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = initial and getAccent() or COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(42, 23),
        Text = "",
    }, row)
    corner(toggle, 20)
    local knob = create("Frame", {
        BackgroundColor3 = Color3.fromRGB(245, 245, 248),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(17, 17),
        Position = initial and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(3, 3),
    }, toggle)
    corner(knob, 20)
    local value = initial
    local function setValue(nextValue, silent)
        value = nextValue and true or false
        toggle.BackgroundColor3 = value and getAccent() or COLORS.panel3
        knob:TweenPosition(value and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(3, 3), "Out", "Quad", 0.12, true)
        if callback then callback(value) end
    end
    track(toggle.MouseButton1Click:Connect(function() setValue(not value) end))
    return {Set = setValue, Get = function() return value end, Frame = row}
end

local function addAction(parent, title, description, actionText, callback)
    local row = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, description and 62 or 45),
    }, parent)
    corner(row, 8)
    local t = label(row, title, 11, COLORS.text, Enum.Font.GothamMedium)
    t.Position = UDim2.fromOffset(12, description and 7 or 0)
    t.Size = UDim2.new(1, -115, 0, description and 20 or 45)
    if description then
        local d = label(row, description, 9, COLORS.muted)
        d.Position = UDim2.fromOffset(12, 30)
        d.Size = UDim2.new(1, -115, 0, 17)
    end
    local b = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -9, 0.5, 0),
        Size = UDim2.fromOffset(88, 30),
        Text = actionText,
        TextColor3 = COLORS.text,
        TextSize = 9,
        Font = Enum.Font.GothamMedium,
    }, row)
    corner(b, 7)
    track(b.MouseButton1Click:Connect(callback))
    return row
end

local function addSlider(parent, title, minValue, maxValue, initial, callback, suffix)
    local row = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 67),
    }, parent)
    corner(row, 8)
    local titleLabel = label(row, title, 10, COLORS.text, Enum.Font.GothamMedium)
    titleLabel.Position = UDim2.fromOffset(12, 7)
    titleLabel.Size = UDim2.new(1, -70, 0, 18)
    local valueLabel = label(row, tostring(initial) .. (suffix or ""), 10, getAccent(), Enum.Font.GothamSemibold)
    valueLabel.Position = UDim2.new(1, -65, 0, 7)
    valueLabel.Size = UDim2.fromOffset(53, 18)
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    local trackFrame = create("Frame", {
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(12, 39),
        Size = UDim2.new(1, -24, 0, 6),
    }, row)
    corner(trackFrame, 8)
    local ratio = math.clamp((initial - minValue) / (maxValue - minValue), 0, 1)
    local fill = create("Frame", {
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        Size = UDim2.new(ratio, 0, 1, 0),
    }, trackFrame)
    corner(fill, 8)
    local hit = create("TextButton", {
        BackgroundTransparency = 1,
        Text = "",
        Size = UDim2.new(1, 0, 0, 26),
        Position = UDim2.fromOffset(0, -10),
    }, trackFrame)
    local value = initial
    local function setFromX(x)
        local r = math.clamp((x - trackFrame.AbsolutePosition.X) / trackFrame.AbsoluteSize.X, 0, 1)
        local rawValue = minValue + (maxValue - minValue) * r
        if math.abs(maxValue - minValue) < 1 then
            value = math.floor(rawValue * 100 + 0.5) / 100
        else
            value = math.floor(rawValue + 0.5)
        end
        fill.Size = UDim2.new(r, 0, 1, 0)
        valueLabel.Text = tostring(value) .. (suffix or "")
        if callback then callback(value) end
    end
    Runtime.bindPointerDrag(hit, function(position)
        setFromX(position.X)
    end, function(position)
        setFromX(position.X)
    end)
    return {Get = function() return value end, Set = function(v) setFromX(trackFrame.AbsolutePosition.X + ((v-minValue)/(maxValue-minValue))*trackFrame.AbsoluteSize.X) end}
end

-- OVERVIEW
section(Overview, "Overview", "Panel de control y estado de la sesión.")
local statusCard = card(Overview, 88)
local statusTitle = label(statusCard, "SESSION STATUS", 9, COLORS.muted, Enum.Font.GothamSemibold)
statusTitle.Size = UDim2.new(1, 0, 0, 16)
local playerName = label(statusCard, LocalPlayer.DisplayName .. "  (@" .. LocalPlayer.Name .. ")", 13, COLORS.text, Enum.Font.GothamSemibold)
playerName.Position = UDim2.fromOffset(0, 22)
playerName.Size = UDim2.new(1, 0, 0, 22)
local statusLine = label(statusCard, "●  Client connected", 10, COLORS.success)
statusLine.Position = UDim2.fromOffset(0, 51)
statusLine.Size = UDim2.new(1, 0, 0, 18)

local statsCard = card(Overview, 84)
local fpsTitle = label(statsCard, "FPS", 9, COLORS.muted, Enum.Font.GothamMedium)
fpsTitle.Size = UDim2.new(0.33, 0, 0, 16)
local pingTitle = label(statsCard, "PING", 9, COLORS.muted, Enum.Font.GothamMedium)
pingTitle.Position = UDim2.new(0.34, 0, 0, 0)
pingTitle.Size = UDim2.new(0.33, 0, 0, 16)
local placeTitle = label(statsCard, "PLACE ID", 9, COLORS.muted, Enum.Font.GothamMedium)
placeTitle.Position = UDim2.new(0.68, 0, 0, 0)
placeTitle.Size = UDim2.new(0.32, 0, 0, 16)
local fpsValue = label(statsCard, "--", 18, COLORS.text, Enum.Font.GothamSemibold)
fpsValue.Position = UDim2.fromOffset(0, 24)
fpsValue.Size = UDim2.new(0.33, 0, 0, 27)
local pingValue = label(statsCard, "--", 18, COLORS.text, Enum.Font.GothamSemibold)
pingValue.Position = UDim2.new(0.34, 0, 0, 24)
pingValue.Size = UDim2.new(0.33, 0, 0, 27)
local placeValue = label(statsCard, tostring(game.PlaceId), 11, COLORS.text, Enum.Font.GothamSemibold)
placeValue.Position = UDim2.new(0.68, 0, 0, 24)
placeValue.Size = UDim2.new(0.32, 0, 0, 27)

section(Overview, "Quick actions", "Accesos rápidos a utilidades locales.")
addAction(Overview, "Recentrar interfaz", "Devuelve la ventana al centro de la pantalla.", "Recentrar", function()
    Main.Position = UDim2.fromScale(0.5, 0.5)
    notify("NEXUS", "Interfaz recentrada.")
end)
addAction(Overview, "Restablecer cámara", "Restaura el campo de visión predeterminado.", "Restaurar", function()
    local camera = workspace.CurrentCamera
    if camera then camera.FieldOfView = Runtime.originalFov end
    Config.customFov = false
    notify("Visuals", "Campo de visión restaurado.")
end)

-- MOVEMENT
section(Movement, "Movement", "Herramientas informativas y controles autorizados.")
local movementInfo = card(Movement, 86)
local moveTitle = label(movementInfo, "MOVEMENT MODULES", 10, COLORS.text, Enum.Font.GothamSemibold)
moveTitle.Size = UDim2.new(1, 0, 0, 19)
local moveDesc = label(movementInfo, "Fly y Speed no se activan desde un executor en experiencias ajenas. Para tu propio juego, implementa estos controles en un LocalScript autorizado y valida el movimiento en el servidor.", 9, COLORS.muted)
moveDesc.Position = UDim2.fromOffset(0, 23)
moveDesc.Size = UDim2.new(1, 0, 0, 53)
moveDesc.TextWrapped = true
addAction(Movement, "Abrir guía de integración", "Referencia para implementar movimiento en tu propia experiencia.", "Ver nota", function()
    notify("Movement", "Integra Fly/Speed en tu propio juego y valida desde servidor.", 4)
end)

local antiIdleToggle
antiIdleToggle = addToggle(Movement, "Anti-idle", "Evita la señal local de inactividad mientras la sesión está abierta.", Config.antiIdle, function(enabled)
    Config.antiIdle = enabled
    Runtime.antiIdle = enabled
    notify("Anti-idle", enabled and "Activado." or "Desactivado.")
end)

-- VISUALS
section(Visuals, "Visuals", "Ajustes visuales locales de la cámara y la interfaz.")
local fovToggle
fovToggle = addToggle(Visuals, "Custom FOV", "Ajusta el campo de visión de la cámara local.", Config.customFov, function(enabled)
    Config.customFov = enabled
    if not enabled and workspace.CurrentCamera then
        workspace.CurrentCamera.FieldOfView = Runtime.originalFov
    end
end)
addSlider(Visuals, "Field of view", 50, 100, Config.fov, function(value)
    Config.fov = value
    if Config.customFov and workspace.CurrentCamera then
        workspace.CurrentCamera.FieldOfView = value
    end
end, "°")
addToggle(Visuals, "Crosshair", "Muestra un punto discreto en el centro de la pantalla.", Config.crosshair, function(enabled)
    Config.crosshair = enabled
end)
local Crosshair = create("Frame", {
    Name = "NexusCrosshair",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(4, 4),
    BackgroundColor3 = getAccent(),
    BorderSizePixel = 0,
    Visible = Config.crosshair,
    ZIndex = 20,
}, ScreenGui)
corner(Crosshair, 4)
addToggle(Visuals, "FPS counter", "Actualiza los fotogramas por segundo en Overview.", Config.showFps, function(enabled)
    Config.showFps = enabled
    fpsValue.Visible = enabled
end)
addToggle(Visuals, "Coordinate display", "Muestra las coordenadas en la sección Overview.", Config.showCoordinates, function(enabled)
    Config.showCoordinates = enabled
end)

local coordinateCard = card(Visuals, 50)
local coordinateLabel = label(coordinateCard, "POSITION  X: --   Y: --   Z: --", 10, COLORS.muted, Enum.Font.GothamMedium)
coordinateLabel.Size = UDim2.new(1, 0, 1, 0)

-- SETTINGS
section(Settings, "Settings", "Personaliza el aspecto y guarda tus preferencias.")
local themeCard = card(Settings, 105)
local themeTitle = label(themeCard, "ACCENT COLOR", 10, COLORS.text, Enum.Font.GothamSemibold)
themeTitle.Size = UDim2.new(1, 0, 0, 18)
local themePreview = create("Frame", {
    BackgroundColor3 = getAccent(),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 29),
    Size = UDim2.fromOffset(36, 36),
}, themeCard)
corner(themePreview, 8)
local themeHint = label(themeCard, "Elige un tono discreto para los controles.", 9, COLORS.muted)
themeHint.Position = UDim2.fromOffset(47, 29)
themeHint.Size = UDim2.new(1, -50, 0, 36)

local colorPopup = create("Frame", {
    Name = "ColorPopup",
    BackgroundColor3 = COLORS.panel3,
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromOffset(225, 164),
    Visible = false,
    ZIndex = 15,
}, Content)
corner(colorPopup, 10)
padding(colorPopup, 10, 10, 9, 9)
local colorTitle = label(colorPopup, "COLOR PICKER", 10, COLORS.text, Enum.Font.GothamSemibold)
colorTitle.Size = UDim2.new(1, 0, 0, 17)
local hue, saturation, brightness = getAccent():ToHSV()
local colorSliderFills = {}
local function updateTheme()
    local color = Color3.fromHSV(hue, saturation, brightness)
    Config.accent = {
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5),
    }
    themePreview.BackgroundColor3 = color
    Crosshair.BackgroundColor3 = color
    for _, object in ipairs(ScreenGui:GetDescendants()) do
        if object:GetAttribute("NEXUSAccentBackground") and object:IsA("GuiObject") then
            object.BackgroundColor3 = color
        end
        if object:GetAttribute("NEXUSAccentText") and object:IsA("GuiObject") then
            object.TextColor3 = color
        end
        if object:IsA("ScrollingFrame") then
            object.ScrollBarImageColor3 = color
        end
    end
    if colorSliderFills.HUE then colorSliderFills.HUE.Size = UDim2.new(hue, 0, 1, 0) end
    if colorSliderFills.SATURATION then colorSliderFills.SATURATION.Size = UDim2.new(saturation, 0, 1, 0) end
    if colorSliderFills.BRIGHTNESS then colorSliderFills.BRIGHTNESS.Size = UDim2.new(brightness, 0, 1, 0) end
    for tabName, tab in pairs(TabButtons) do
        tab.BackgroundColor3 = tabName == Runtime.activeTab and COLORS.panel3 or COLORS.panel
        tab.TextColor3 = tabName == Runtime.activeTab and color or COLORS.muted
    end
    if Runtime.applyExtendedTheme then
        pcall(Runtime.applyExtendedTheme)
    end
end
local function colorSlider(parent, text, y, initial, callback)
    local l = label(parent, text, 9, COLORS.muted)
    l.Position = UDim2.fromOffset(0, y)
    l.Size = UDim2.new(1, 0, 0, 14)
    local bar = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, y + 17),
        Size = UDim2.new(1, 0, 0, 7),
    }, parent)
    corner(bar, 5)
    local fill = create("Frame", {
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        Size = UDim2.new(initial, 0, 1, 0),
    }, bar)
    corner(fill, 5)
    local hit = create("TextButton", {
        BackgroundTransparency = 1,
        Text = "",
        Size = UDim2.new(1, 0, 0, 22),
        Position = UDim2.fromOffset(0, -7),
    }, bar)
    local function set(x)
        local ratio = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        fill.Size = UDim2.new(ratio, 0, 1, 0)
        callback(ratio)
    end
    Runtime.bindPointerDrag(hit, function(position)
        set(position.X)
    end, function(position)
        set(position.X)
    end)
    return fill
end
colorSliderFills.HUE = colorSlider(colorPopup, "HUE", 29, hue, function(v) hue = v; updateTheme() end)
colorSliderFills.SATURATION = colorSlider(colorPopup, "SATURATION", 68, saturation, function(v) saturation = v; updateTheme() end)
colorSliderFills.BRIGHTNESS = colorSlider(colorPopup, "BRIGHTNESS", 107, brightness, function(v) brightness = v; updateTheme() end)
local pickerButton = button(themeCard, "Open color controls", function()
    colorPopup.Visible = not colorPopup.Visible
    Runtime.colorPickerOpen = colorPopup.Visible
end, 30)
pickerButton.Position = UDim2.new(1, -132, 0, 31)
pickerButton.Size = UDim2.fromOffset(120, 31)

local presets = card(Settings, 83)
local presetTitle = label(presets, "QUICK PRESETS", 9, COLORS.muted, Enum.Font.GothamSemibold)
presetTitle.Size = UDim2.new(1, 0, 0, 16)
local presetNames = {
    {"Violet", Color3.fromRGB(143, 115, 210)},
    {"Blue", Color3.fromRGB(93, 139, 190)},
    {"Teal", Color3.fromRGB(85, 157, 151)},
    {"Rose", Color3.fromRGB(178, 112, 139)},
    {"Amber", Color3.fromRGB(184, 145, 91)},
}
local presetHolder = create("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(0, 27),
    Size = UDim2.new(1, 0, 0, 34),
}, presets)
local presetLayout = create("UIListLayout", {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, presetHolder)
for _, preset in ipairs(presetNames) do
    local p = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = preset[2],
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(34, 30),
        Text = "",
    }, presetHolder)
    corner(p, 8)
    track(p.MouseButton1Click:Connect(function()
        local h, s, v = preset[2]:ToHSV()
        hue, saturation, brightness = h, s, v
        updateTheme()
        notify("Theme", preset[1] .. " aplicado.")
    end))
end

addToggle(Settings, "Compact mode", "Reduce el espacio visual de algunos paneles.", Config.compact, function(enabled)
    Config.compact = enabled
    notify("Settings", enabled and "Modo compacto activado." or "Modo compacto desactivado.")
end)
addToggle(Settings, "Notifications", "Muestra avisos breves de NEXUS.", Config.notifications, function(enabled)
    Config.notifications = enabled
end)
addAction(Settings, "Save configuration", "Guarda tema y preferencias en el entorno local.", "Save", saveConfig)
addAction(Settings, "Load configuration", "Carga la última configuración guardada.", "Load", function()
    if loadConfig() then
        hue, saturation, brightness = getAccent():ToHSV()
        updateTheme()
        notify("Config Manager", "Configuración cargada.")
    else
        notify("Config Manager", "No hay una configuración compatible.")
    end
end)
addAction(Settings, "Reset settings", "Restaura los valores predeterminados.", "Reset", function()
    for key, value in pairs(DEFAULTS) do
        if type(value) == "table" then Config[key] = table.clone(value) else Config[key] = value end
    end
    hue, saturation, brightness = getAccent():ToHSV()
    updateTheme()
    if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = Runtime.originalFov end
    Crosshair.Visible = false
    fpsValue.Visible = true
    notify("Settings", "Preferencias restablecidas.")
end)

-- CREDITS
section(Credits, "Credits", "Información del proyecto.")
local creditsCard = card(Credits, 150)
local creditBrand = label(creditsCard, "NEXUS  /  CONTROL SUITE", 14, COLORS.text, Enum.Font.GothamBold)
creditBrand.Size = UDim2.new(1, 0, 0, 25)
local creditVersion = label(creditsCard, "Version " .. VERSION, 10, getAccent(), Enum.Font.GothamSemibold)
creditVersion.Position = UDim2.fromOffset(0, 29)
creditVersion.Size = UDim2.new(1, 0, 0, 18)
local creditText = label(creditsCard, "Diseño: NEXUS Project\nPlataforma: Roblox Lua\nInterfaz: mobile-first\n\nHerramientas locales y personalización de sesión.", 10, COLORS.muted)
creditText.Position = UDim2.fromOffset(0, 54)
creditText.Size = UDim2.new(1, 0, 0, 85)
creditText.TextYAlignment = Enum.TextYAlignment.Top
creditText.TextWrapped = true

local disclaimer = card(Credits, 72)
local disclaimerText = label(disclaimer, "NEXUS no incluye bypass de anti-cheat ni modificaciones no autorizadas de servidores. Usa herramientas de movimiento únicamente en experiencias propias o con permiso.", 9, COLORS.muted)
disclaimerText.Size = UDim2.new(1, 0, 1, 0)
disclaimerText.TextWrapped = true

-- TAB STATE
local function selectTab(name)
    Runtime.activeTab = name
    for pageName, page in pairs(Pages) do
        page.Visible = pageName == name
    end
    for tabName, tab in pairs(TabButtons) do
        tab.BackgroundColor3 = tabName == name and COLORS.panel3 or COLORS.panel
        tab.TextColor3 = tabName == name and COLORS.text or COLORS.muted
    end
end
selectTab("Overview")

-- Main window drag, minimized status pill and explicit close confirmation.
Runtime.bindPointerDrag(HeaderDragArea, function()
    Runtime.mainDragCenter = Main.AbsolutePosition + Main.AbsoluteSize / 2
end, function(position, delta)
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
    local center = Runtime.mainDragCenter + delta
    center = Vector2.new(
        math.clamp(center.X, 18, math.max(18, viewport.X - 18)),
        math.clamp(center.Y, 18, math.max(18, viewport.Y - 18))
    )
    Main.Position = UDim2.fromOffset(center.X, center.Y)
end)

local RestoreButton = create("TextButton", {
    Name = "NexusRestore",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -18, 1, -90),
    Size = UDim2.fromOffset(176, 44),
    BackgroundColor3 = COLORS.panel2,
    BorderSizePixel = 0,
    Text = "N   -- FPS   ·   -- ms",
    TextColor3 = getAccent(),
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    Visible = false,
    ZIndex = 180,
}, ScreenGui)
corner(RestoreButton, 12)
Runtime.setMinimized = function(minimized)
    Runtime.minimized = minimized == true
    Main.Visible = not Runtime.minimized
    RestoreButton.Visible = Runtime.minimized
end
Runtime.setMainResizeEnabled = function(enabled)
    Runtime.mainResizeEnabled = enabled == true
    MainResizeGrip.Visible = Runtime.mainResizeEnabled
    MainResizeToggle.Text = Runtime.mainResizeEnabled and "✓" or "↗"
    MainResizeToggle.TextColor3 = Runtime.mainResizeEnabled and getAccent() or COLORS.muted
end
Runtime.setMainResizeEnabled(false)
track(MainResizeToggle.MouseButton1Click:Connect(function()
    Runtime.setMainResizeEnabled(not Runtime.mainResizeEnabled)
    notify("NEXUS", Runtime.mainResizeEnabled and "Redimensionamiento principal activado." or "Redimensionamiento bloqueado.", 2)
end))
Runtime.bindPointerDrag(MainResizeGrip, function()
    Runtime.mainResizeStartSize = Main.Size
    Runtime.mainResizeStartScale = math.max(0.1, Scale.Scale)
    Runtime.mainResizeStartCenter = Main.AbsolutePosition + Main.AbsoluteSize / 2
end, function(_, delta)
    if not Runtime.mainResizeEnabled then return end
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
    local scale = Runtime.mainResizeStartScale
    local maxWidth = math.max(360, math.min(760, viewport.X / scale - 24))
    local maxHeight = math.max(260, math.min(560, viewport.Y / scale - 24))
    local width = math.clamp(Runtime.mainResizeStartSize.X.Offset + delta.X / scale, 360, maxWidth)
    local height = math.clamp(Runtime.mainResizeStartSize.Y.Offset + delta.Y / scale, 260, maxHeight)
    Main.Size = UDim2.fromOffset(width, height)
    local actualSize = Main.AbsoluteSize
    local center = Runtime.mainResizeStartCenter
    center = Vector2.new(
        math.clamp(center.X, math.min(actualSize.X / 2, viewport.X / 2), math.max(actualSize.X / 2, viewport.X / 2)),
        math.clamp(center.Y, math.min(actualSize.Y / 2, viewport.Y / 2), math.max(actualSize.Y / 2, viewport.Y / 2))
    )
    Main.Position = UDim2.fromOffset(center.X, center.Y)
end, function()
    Runtime.mainResizeStartSize = nil
end, function() return Runtime.mainResizeEnabled end)
Runtime.bindPointerDrag(RestoreButton, function()
    Runtime.restoreStartPosition = RestoreButton.Position
end, function(position, delta)
    local camera = workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
    local size = RestoreButton.AbsoluteSize
    local x = math.clamp(Runtime.restoreStartPosition.X.Offset + delta.X, size.X - viewport.X + 8, -8)
    local y = math.clamp(Runtime.restoreStartPosition.Y.Offset + delta.Y, size.Y - viewport.Y + 8, -8)
    RestoreButton.Position = UDim2.new(1, x, 1, y)
end, function(_, _, _, moved)
    if not moved then Runtime.setMinimized(false) end
end)
track(Minimize.MouseButton1Click:Connect(function()
    Runtime.setMinimized(true)
end))

Runtime.showCloseConfirmation = function()
    if ScreenGui:FindFirstChild("NEXUSCloseConfirmation") then return end
    local shade = create("Frame", {
        Name = "NEXUSCloseConfirmation",
        BackgroundColor3 = Color3.fromRGB(3, 4, 7),
        BackgroundTransparency = 0.28,
        BorderSizePixel = 0,
        Size = UDim2.fromScale(1, 1),
        Active = true,
        ZIndex = 200,
    }, ScreenGui)
    local dialog = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(290, 166),
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        ZIndex = 201,
    }, shade)
    corner(dialog, 13)
    local heading = label(dialog, "¿Cerrar NEXUS?", 14, COLORS.text, Enum.Font.GothamBold)
    heading.Position = UDim2.fromOffset(17, 15)
    heading.Size = UDim2.new(1, -34, 0, 25)
    heading.ZIndex = 202
    local description = label(dialog, "Se cerrarán las ventanas y se liberarán los recursos de esta sesión.", 10, COLORS.muted)
    description.Position = UDim2.fromOffset(18, 47)
    description.Size = UDim2.new(1, -36, 0, 40)
    description.TextWrapped = true
    description.TextYAlignment = Enum.TextYAlignment.Top
    description.ZIndex = 202
    local cancel = create("TextButton", {
        AutoButtonColor = false,
        Position = UDim2.fromOffset(17, 111),
        Size = UDim2.fromOffset(122, 36),
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Text = "Cancelar",
        TextColor3 = COLORS.text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        ZIndex = 202,
    }, dialog)
    corner(cancel, 8)
    local confirm = create("TextButton", {
        AutoButtonColor = false,
        Position = UDim2.new(1, -139, 0, 111),
        Size = UDim2.fromOffset(122, 36),
        BackgroundColor3 = COLORS.danger,
        BorderSizePixel = 0,
        Text = "Cerrar script",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        ZIndex = 202,
    }, dialog)
    corner(confirm, 8)
    track(cancel.MouseButton1Click:Connect(function()
        if shade.Parent then shade:Destroy() end
    end))
    track(confirm.MouseButton1Click:Connect(function()
        local api = type(_G) == "table" and _G.NEXUS_ControlSuite or nil
        if api and type(api.Shutdown) == "function" then
            pcall(api.Shutdown)
        else
            Runtime.alive = false
            Runtime.antiIdle = false
            if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = Runtime.originalFov end
            disconnectAll()
            if ScreenGui and ScreenGui.Parent then ScreenGui:Destroy() end
        end
    end))
end
track(Close.MouseButton1Click:Connect(Runtime.showCloseConfirmation))

-- ANTI-IDLE: Roblox Idled event. This does not bypass anti-cheat.
if LocalPlayer then
    track(LocalPlayer.Idled:Connect(function()
        if Runtime.antiIdle and Runtime.alive then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new(0, 0))
            end)
        end
    end))
end

-- LIVE SESSION DIAGNOSTICS
track(RunService.RenderStepped:Connect(function(deltaTime)
    if not Runtime.alive then return end
    Runtime.frameCounter += 1
    Runtime.fpsElapsed += deltaTime
    if Runtime.fpsElapsed >= 0.5 then
        Runtime.fps = math.floor(Runtime.frameCounter / Runtime.fpsElapsed + 0.5)
        Runtime.frameCounter = 0
        Runtime.fpsElapsed = 0
        if fpsValue and fpsValue.Parent then
            fpsValue.Text = Config.showFps and tostring(Runtime.fps) or "OFF"
        end
        local ping = "--"
        pcall(function()
            local network = Stats.Network.ServerStatsItem["Data Ping"]
            ping = tostring(math.floor(network:GetValue() + 0.5)) .. " ms"
        end)
        Runtime.lastPing = ping
        if pingValue and pingValue.Parent then pingValue.Text = ping end
        if RestoreButton and RestoreButton.Parent then
            local fpsText = Config.showFps and tostring(Runtime.fps) or "OFF"
            RestoreButton.Text = "N   " .. fpsText .. " FPS   ·   " .. ping
        end
        local character = LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if root and coordinateLabel and coordinateLabel.Parent then
            local p = root.Position
            coordinateLabel.Text = string.format("POSITION  X: %.1f   Y: %.1f   Z: %.1f", p.X, p.Y, p.Z)
        end
        coordinateLabel.Visible = Config.showCoordinates
    end
end))

-- APPLY LOADED SETTINGS
fpsValue.Visible = Config.showFps
Crosshair.Visible = Config.crosshair
if Config.customFov and workspace.CurrentCamera then
    workspace.CurrentCamera.FieldOfView = Config.fov
end
if Config.antiIdle then Runtime.antiIdle = true end
updateTheme()
if Runtime.setLoadingProgress then Runtime.setLoadingProgress(0.34, "Cargando herramientas principales...") end


-- ============================================================================
-- NEXUS 2.0 EXTENSION
-- Profiles, command search, independent utility windows, diagnostics,
-- module registry, hotkeys, color tools, theme import/export and log viewer.
-- ============================================================================

local NEXUS2 = {
    version = "4.0.0",
    profiles = {},
    modules = {},
    windows = {},
    logs = {},
    commands = {},
    hotkeys = {},
    searchResults = {},
    selectedProfile = "Default",
    searchQuery = "",
    diagnostics = {},
    destroyed = false,
}

local function safeString(value, fallback)
    if value == nil then
        return fallback or ""
    end
    local ok, result = pcall(tostring, value)
    if ok then
        return result
    end
    return fallback or ""
end

local function clampNumber(value, minimum, maximum, fallback)
    local number = tonumber(value)
    if not number or number ~= number then
        return fallback or minimum
    end
    return math.clamp(number, minimum, maximum)
end

local function deepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local result = {}
    seen[value] = result
    for key, child in pairs(value) do
        result[deepCopy(key, seen)] = deepCopy(child, seen)
    end
    return result
end

local function tableCount(value)
    local count = 0
    if type(value) ~= "table" then
        return count
    end
    for _ in pairs(value) do
        count += 1
    end
    return count
end

local function sortedKeys(value)
    local result = {}
    if type(value) ~= "table" then
        return result
    end
    for key in pairs(value) do
        table.insert(result, key)
    end
    table.sort(result, function(a, b)
        return safeString(a) < safeString(b)
    end)
    return result
end

local function trimText(value)
    return safeString(value):gsub("^%s+", ""):gsub("%s+$", "")
end

local function normalizeSearch(value)
    local normalized = string.lower(trimText(value))
    normalized = normalized:gsub("[%c%p]", " ")
    normalized = normalized:gsub("%s+", " ")
    return normalized
end

local function startsWith(value, prefix)
    return string.sub(value, 1, #prefix) == prefix
end

local function endsWith(value, suffix)
    if suffix == "" then
        return true
    end
    return string.sub(value, -#suffix) == suffix
end

local function containsText(value, query)
    return string.find(string.lower(safeString(value)), string.lower(safeString(query)), 1, true) ~= nil
end

local function splitWords(value)
    local words = {}
    for word in string.gmatch(normalizeSearch(value), "%S+") do
        table.insert(words, word)
    end
    return words
end

local function uniqueArray(values)
    local output = {}
    local seen = {}
    for _, value in ipairs(values or {}) do
        local key = safeString(value)
        if not seen[key] then
            seen[key] = true
            table.insert(output, value)
        end
    end
    return output
end

local function mergeTables(destination, source)
    for key, value in pairs(source or {}) do
        if type(value) == "table" and type(destination[key]) == "table" then
            mergeTables(destination[key], value)
        else
            destination[key] = deepCopy(value)
        end
    end
    return destination
end

local function isFiniteNumber(value)
    local number = tonumber(value)
    return number ~= nil and number == number and number ~= math.huge and number ~= -math.huge
end

local function rgbToHex(color)
    local r = math.floor(math.clamp(color.R, 0, 1) * 255 + 0.5)
    local g = math.floor(math.clamp(color.G, 0, 1) * 255 + 0.5)
    local b = math.floor(math.clamp(color.B, 0, 1) * 255 + 0.5)
    return string.format("#%02X%02X%02X", r, g, b)
end

local function hexToColor(value)
    local hex = trimText(value):gsub("^#", "")
    if #hex == 3 then
        hex = hex:sub(1,1):rep(2) .. hex:sub(2,2):rep(2) .. hex:sub(3,3):rep(2)
    end
    if #hex ~= 6 or not hex:match("^[%x]+$") then
        return nil
    end
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)
    return Color3.fromRGB(r, g, b)
end

local function colorToArray(color)
    return {
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5),
    }
end

local function arrayToColor(values)
    if type(values) ~= "table" then
        return COLORS.accent
    end
    return Color3.fromRGB(
        clampNumber(values[1], 0, 255, 143),
        clampNumber(values[2], 0, 255, 115),
        clampNumber(values[3], 0, 255, 210)
    )
end

local function logEntry(level, title, message)
    local entry = {
        time = os.date("%H:%M:%S"),
        level = safeString(level, "INFO"),
        title = safeString(title, "NEXUS"),
        message = safeString(message),
    }
    table.insert(NEXUS2.logs, entry)
    while #NEXUS2.logs > 250 do
        table.remove(NEXUS2.logs, 1)
    end
    if level == "ERROR" then
        warn("[NEXUS][" .. entry.level .. "] " .. entry.title .. ": " .. entry.message)
    end
    return entry
end

local function reportError(context, err)
    logEntry("ERROR", context, err)
    notify("NEXUS error", safeString(context) .. ": " .. safeString(err), 4)
end

local function guarded(context, callback, ...)
    local args = table.pack(...)
    local result = table.pack(pcall(function()
        return callback(table.unpack(args, 1, args.n))
    end))
    if not result[1] then
        reportError(context, result[2])
        return false, result[2]
    end
    return true, table.unpack(result, 2, result.n)
end

local function writeJson(path, value)
    if type(writefile) ~= "function" then
        return false, "writefile no disponible"
    end
    local encodedOk, encoded = pcall(function()
        return HttpService:JSONEncode(value)
    end)
    if not encodedOk then
        return false, encoded
    end
    local written, err = pcall(function()
        writefile(path, encoded)
    end)
    return written, err
end

local function readJson(path)
    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        return nil, "API de lectura no disponible"
    end
    local ok, result = pcall(function()
        if not isfile(path) then
            return nil
        end
        return HttpService:JSONDecode(readfile(path))
    end)
    if not ok then
        return nil, result
    end
    return result
end

local function ensureFolder(path)
    if type(makefolder) ~= "function" then
        return false
    end
    local exists = type(isfolder) == "function" and isfolder(path)
    if not exists then
        local ok = pcall(makefolder, path)
        return ok
    end
    return true
end

local PROFILE_FOLDER = "NEXUS/Profiles"
local THEME_FOLDER = "NEXUS/Themes"
local PROFILE_EXTENSION = ".json"
local ACTIVE_PROFILE_PATH = "NEXUS/active_profile.json"

local function validProfileName(name)
    local cleaned = trimText(name)
    if #cleaned < 1 or #cleaned > 32 then
        return false, "El nombre debe tener entre 1 y 32 caracteres."
    end
    if cleaned:find("[/\\:*?\"<>|]") then
        return false, "El nombre contiene caracteres no permitidos."
    end
    if cleaned == "." or cleaned == ".." then
        return false, "Ese nombre está reservado."
    end
    return true, cleaned
end

local function profilePath(name)
    local valid, cleaned = validProfileName(name)
    if not valid then
        return nil
    end
    return PROFILE_FOLDER .. "/" .. cleaned .. PROFILE_EXTENSION
end

local function snapshotConfig()
    return {
        version = NEXUS2.version,
        savedAt = os.time(),
        profile = NEXUS2.selectedProfile,
        settings = deepCopy(Config),
        window = {
            positionXScale = Main.Position.X.Scale,
            positionXOffset = Main.Position.X.Offset,
            positionYScale = Main.Position.Y.Scale,
            positionYOffset = Main.Position.Y.Offset,
            minimized = Runtime.minimized,
        },
    }
end

local function applyConfigSnapshot(snapshot)
    if type(snapshot) ~= "table" or type(snapshot.settings) ~= "table" then
        return false, "Formato de perfil no válido."
    end
    for key, defaultValue in pairs(DEFAULTS) do
        local candidate = snapshot.settings[key]
        if candidate ~= nil then
            if type(defaultValue) == "table" and type(candidate) == "table" then
                Config[key] = deepCopy(candidate)
            elseif type(candidate) == type(defaultValue) then
                Config[key] = candidate
            end
        end
    end
    hue, saturation, brightness = getAccent():ToHSV()
    updateTheme()
    Crosshair.Visible = Config.crosshair == true
    fpsValue.Visible = Config.showFps ~= false
    coordinateLabel.Visible = Config.showCoordinates ~= false
    if workspace.CurrentCamera then
        workspace.CurrentCamera.FieldOfView = Config.customFov and Config.fov or Runtime.originalFov
    end
    if snapshot.window then
        local position = snapshot.window
        Main.Position = UDim2.new(
            clampNumber(position.positionXScale, 0, 1, 0.5),
            clampNumber(position.positionXOffset, -4000, 4000, 0),
            clampNumber(position.positionYScale, 0, 1, 0.5),
            clampNumber(position.positionYOffset, -4000, 4000, 0)
        )
    end
    return true
end

local function saveProfile(name)
    local valid, cleaned = validProfileName(name)
    if not valid then
        return false, cleaned
    end
    if not ensureFolder("NEXUS") or not ensureFolder(PROFILE_FOLDER) then
        return false, "No se pudo crear la carpeta de perfiles."
    end
    local path = profilePath(cleaned)
    local snapshot = snapshotConfig()
    snapshot.profile = cleaned
    local ok, err = writeJson(path, snapshot)
    if not ok then
        return false, safeString(err, "No se pudo escribir el archivo.")
    end
    NEXUS2.selectedProfile = cleaned
    writeJson(ACTIVE_PROFILE_PATH, {name = cleaned, updatedAt = os.time()})
    logEntry("INFO", "Profile saved", cleaned)
    return true, cleaned
end

local function loadProfile(name)
    local valid, cleaned = validProfileName(name)
    if not valid then
        return false, cleaned
    end
    local snapshot, err = readJson(profilePath(cleaned))
    if not snapshot then
        return false, safeString(err, "El perfil no existe.")
    end
    local ok, reason = applyConfigSnapshot(snapshot)
    if not ok then
        return false, reason
    end
    NEXUS2.selectedProfile = cleaned
    logEntry("INFO", "Profile loaded", cleaned)
    return true, cleaned
end

local function deleteProfile(name)
    local valid, cleaned = validProfileName(name)
    if not valid then
        return false, cleaned
    end
    local path = profilePath(cleaned)
    if type(delfile) ~= "function" or type(isfile) ~= "function" then
        return false, "El entorno no permite eliminar archivos."
    end
    if not isfile(path) then
        return false, "El perfil no existe."
    end
    local ok, err = pcall(delfile, path)
    if not ok then
        return false, safeString(err)
    end
    logEntry("INFO", "Profile deleted", cleaned)
    return true
end

local function listProfiles()
    local names = {"Default"}
    if type(listfiles) ~= "function" then
        return names
    end
    local ok, files = pcall(listfiles, PROFILE_FOLDER)
    if not ok or type(files) ~= "table" then
        return names
    end
    for _, path in ipairs(files) do
        local fileName = safeString(path):match("([^/\\]+)%.json$")
        if fileName then
            table.insert(names, fileName)
        end
    end
    return uniqueArray(names)
end

local function exportProfile(name)
    local valid, cleaned = validProfileName(name)
    if not valid then
        return nil, cleaned
    end
    local snapshot = snapshotConfig()
    snapshot.profile = cleaned
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(snapshot)
    end)
    if not ok then
        return nil, encoded
    end
    return encoded
end

local function importProfile(encoded, targetName)
    if type(encoded) ~= "string" or #encoded > 200000 then
        return false, "El texto de importación no es válido o es demasiado grande."
    end
    local decodedOk, snapshot = pcall(function()
        return HttpService:JSONDecode(encoded)
    end)
    if not decodedOk or type(snapshot) ~= "table" then
        return false, "No se pudo interpretar el JSON."
    end
    local valid, cleaned = validProfileName(targetName)
    if not valid then
        return false, cleaned
    end
    snapshot.profile = cleaned
    if not ensureFolder("NEXUS") or not ensureFolder(PROFILE_FOLDER) then
        return false, "No se pudo preparar la carpeta."
    end
    local written, err = writeJson(profilePath(cleaned), snapshot)
    if not written then
        return false, safeString(err)
    end
    return true, cleaned
end

local function createProfilePage()
    local page = createPage("Profiles")
    section(page, "Profile manager", "Guarda y recupera configuraciones completas.")
    local nameBox = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "Nombre del perfil",
        Text = NEXUS2.selectedProfile,
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 38),
    }, page)
    corner(nameBox, 8)
    padding(nameBox, 12, 12, 0, 0)
    addAction(page, "Guardar perfil", "Guarda todos los ajustes actuales.", "Guardar", function()
        local ok, result = saveProfile(nameBox.Text)
        notify("Profiles", ok and ("Guardado: " .. result) or result, 3)
    end)
    addAction(page, "Cargar perfil", "Aplica los ajustes del perfil seleccionado.", "Cargar", function()
        local ok, result = loadProfile(nameBox.Text)
        notify("Profiles", ok and ("Cargado: " .. result) or result, 3)
    end)
    addAction(page, "Eliminar perfil", "Elimina el archivo del perfil seleccionado.", "Eliminar", function()
        local ok, result = deleteProfile(nameBox.Text)
        notify("Profiles", ok and "Perfil eliminado." or result, 3)
    end)
    addAction(page, "Exportar JSON", "Copia una copia portable al portapapeles si está disponible.", "Exportar", function()
        local encoded, err = exportProfile(nameBox.Text)
        if not encoded then
            notify("Profiles", safeString(err), 3)
            return
        end
        if type(setclipboard) == "function" then
            local copied = pcall(setclipboard, encoded)
            notify("Profiles", copied and "JSON copiado." or "No se pudo copiar.", 3)
        else
            notify("Profiles", "Este executor no ofrece portapapeles.", 3)
        end
    end)
    local profileList = card(page, 132)
    local listTitle = label(profileList, "PERFILES DISPONIBLES", 9, COLORS.muted, Enum.Font.GothamSemibold)
    listTitle.Size = UDim2.new(1, 0, 0, 16)
    local listText = label(profileList, "", 9, COLORS.text)
    listText.Position = UDim2.fromOffset(0, 23)
    listText.Size = UDim2.new(1, 0, 1, -23)
    listText.TextYAlignment = Enum.TextYAlignment.Top
    listText.TextWrapped = true
    local function refresh()
        listText.Text = table.concat(listProfiles(), "\n")
    end
    addAction(page, "Actualizar lista", "Vuelve a leer los archivos de perfiles.", "Actualizar", refresh)
    refresh()
    return page
end

local function createSearchPage()
    local page = createPage("Search")
    section(page, "Command search", "Encuentra herramientas y ajustes por nombre.")
    local searchBox = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "Buscar: tema, perfil, diagnóstico...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 40),
    }, page)
    corner(searchBox, 8)
    padding(searchBox, 12, 12, 0, 0)
    local resultCard = card(page, 260)
    local resultTitle = label(resultCard, "RESULTADOS", 9, COLORS.muted, Enum.Font.GothamSemibold)
    resultTitle.Size = UDim2.new(1, 0, 0, 17)
    local resultHolder = create("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 24),
        Size = UDim2.new(1, 0, 1, -24),
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = getAccent(),
    }, resultCard)
    local resultLayout = create("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, resultHolder)
    local function renderResults(query)
        for _, child in ipairs(resultHolder:GetChildren()) do
            if child:IsA("TextButton") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end
        local normalized = normalizeSearch(query)
        local count = 0
        for _, command in ipairs(NEXUS2.commands) do
            local haystack = normalizeSearch(command.name .. " " .. command.description .. " " .. command.category)
            if normalized == "" or containsText(haystack, normalized) then
                count += 1
                local resultButton = create("TextButton", {
                    AutoButtonColor = false,
                    BackgroundColor3 = COLORS.panel3,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, -4, 0, 42),
                    Text = command.name .. "   /   " .. command.category,
                    TextColor3 = COLORS.text,
                    TextSize = 10,
                    Font = Enum.Font.GothamMedium,
                    TextXAlignment = Enum.TextXAlignment.Left,
                }, resultHolder)
                padding(resultButton, 10, 8, 0, 0)
                corner(resultButton, 7)
                track(resultButton.MouseButton1Click:Connect(function()
                    if command.action then
                        guarded("Search/" .. command.name, command.action)
                    end
                end))
            end
        end
        if count == 0 then
            local empty = label(resultHolder, "No se encontraron resultados.", 10, COLORS.muted)
            empty.Size = UDim2.new(1, 0, 0, 30)
        end
        task.defer(function()
            resultHolder.CanvasSize = UDim2.fromOffset(0, resultLayout.AbsoluteContentSize.Y + 8)
        end)
    end
    track(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        renderResults(searchBox.Text)
    end))
    renderResults("")
    return page
end

local function createDiagnosticsPage()
    local page = createPage("Diagnostics")
    section(page, "Diagnostics", "Estado de servicios, interfaz y persistencia.")
    local summary = card(page, 100)
    local summaryTitle = label(summary, "SYSTEM REPORT", 10, COLORS.text, Enum.Font.GothamSemibold)
    summaryTitle.Size = UDim2.new(1, 0, 0, 18)
    local summaryBody = label(summary, "Esperando diagnóstico...", 9, COLORS.muted)
    summaryBody.Position = UDim2.fromOffset(0, 25)
    summaryBody.Size = UDim2.new(1, 0, 0, 65)
    summaryBody.TextWrapped = true
    local checks = {
        {"Player service", function() return Players.LocalPlayer ~= nil end},
        {"Player GUI", function() return PlayerGui ~= nil and PlayerGui.Parent ~= nil end},
        {"Current camera", function() return workspace.CurrentCamera ~= nil end},
        {"RunService", function() return RunService ~= nil end},
        {"Input service", function() return UserInputService ~= nil end},
        {"HTTP service", function() return HttpService ~= nil end},
        {"File read API", function() return type(readfile) == "function" end},
        {"File write API", function() return type(writefile) == "function" end},
        {"Folder API", function() return type(makefolder) == "function" end},
        {"Clipboard API", function() return type(setclipboard) == "function" end},
        {"Touch support", function() return UserInputService.TouchEnabled end},
        {"Keyboard support", function() return UserInputService.KeyboardEnabled end},
    }
    local reportHolder = card(page, 250)
    local reportTitle = label(reportHolder, "CHECKS", 9, COLORS.muted, Enum.Font.GothamSemibold)
    reportTitle.Size = UDim2.new(1, 0, 0, 17)
    local reportText = label(reportHolder, "", 9, COLORS.text)
    reportText.Position = UDim2.fromOffset(0, 23)
    reportText.Size = UDim2.new(1, 0, 1, -23)
    reportText.TextYAlignment = Enum.TextYAlignment.Top
    reportText.TextWrapped = true
    local function runDiagnostics()
        local passed = 0
        local lines = {}
        table.clear(NEXUS2.diagnostics)
        for _, check in ipairs(checks) do
            local ok, result = pcall(check[2])
            local status = ok and result == true
            if status then passed += 1 end
            local record = {
                name = check[1],
                passed = status,
                detail = status and "Available" or (ok and "Not available" or safeString(result)),
            }
            table.insert(NEXUS2.diagnostics, record)
            table.insert(lines, (status and "[OK] " or "[--] ") .. check[1] .. "  |  " .. record.detail)
        end
        summaryBody.Text = tostring(passed) .. " / " .. tostring(#checks) .. " comprobaciones disponibles.\nLua: " .. _VERSION .. "\nPlaceId: " .. tostring(game.PlaceId)
        reportText.Text = table.concat(lines, "\n")
        logEntry("INFO", "Diagnostics", tostring(passed) .. "/" .. tostring(#checks) .. " checks")
    end
    addAction(page, "Ejecutar diagnóstico", "Comprueba las APIs disponibles sin modificarlas.", "Ejecutar", runDiagnostics)
    addAction(page, "Limpiar registros", "Borra el historial local de eventos de NEXUS.", "Limpiar", function()
        table.clear(NEXUS2.logs)
        notify("Diagnostics", "Registros limpiados.")
    end)
    runDiagnostics()
    return page
end

local function createLogPage()
    local page = createPage("Logs")
    section(page, "Event log", "Historial local de eventos y errores.")
    local logCard = card(page, 290)
    local logText = label(logCard, "", 9, COLORS.muted)
    logText.Size = UDim2.new(1, 0, 1, 0)
    logText.TextYAlignment = Enum.TextYAlignment.Top
    logText.TextWrapped = true
    local function refreshLogs()
        local lines = {}
        for index = math.max(1, #NEXUS2.logs - 21), #NEXUS2.logs do
            local item = NEXUS2.logs[index]
            table.insert(lines, string.format("[%s] %s / %s: %s", item.time, item.level, item.title, item.message))
        end
        logText.Text = #lines > 0 and table.concat(lines, "\n") or "Todavía no hay eventos."
    end
    addAction(page, "Actualizar registros", "Muestra los eventos más recientes.", "Actualizar", refreshLogs)
    addAction(page, "Exportar registros", "Copia el historial como texto si el portapapeles existe.", "Copiar", function()
        local lines = {}
        for _, item in ipairs(NEXUS2.logs) do
            table.insert(lines, string.format("[%s] %s | %s | %s", item.time, item.level, item.title, item.message))
        end
        local content = table.concat(lines, "\n")
        if type(setclipboard) == "function" then
            pcall(setclipboard, content)
            notify("Logs", "Historial enviado al portapapeles.")
        else
            notify("Logs", "Portapapeles no disponible.")
        end
    end)
    refreshLogs()
    return page
end

local function registerModule(id, metadata)
    assert(type(id) == "string" and id ~= "", "Module id required")
    assert(type(metadata) == "table", "Module metadata required")
    if NEXUS2.modules[id] then
        return false, "El módulo ya está registrado."
    end
    NEXUS2.modules[id] = {
        id = id,
        name = metadata.name or id,
        description = metadata.description or "",
        category = metadata.category or "General",
        enabled = metadata.enabled == true,
        available = metadata.available ~= false,
        reason = metadata.reason,
        activate = metadata.activate,
        deactivate = metadata.deactivate,
        createdAt = os.clock(),
    }
    return true
end

local function setModuleEnabled(id, enabled)
    local module = NEXUS2.modules[id]
    if not module then
        return false, "Módulo desconocido."
    end
    if not module.available then
        return false, module.reason or "Módulo no disponible."
    end
    if module.enabled == (enabled == true) then
        return true
    end
    local callback = enabled and module.activate or module.deactivate
    if callback then
        local ok, err = guarded("Module/" .. id, callback)
        if not ok then
            return false, safeString(err)
        end
    end
    module.enabled = enabled == true
    logEntry("INFO", "Module state", id .. " = " .. tostring(module.enabled))
    return true
end

local function getModuleState(id)
    local module = NEXUS2.modules[id]
    return module and module.enabled or false
end

local function listModules(category)
    local result = {}
    for _, module in pairs(NEXUS2.modules) do
        if not category or module.category == category then
            table.insert(result, module)
        end
    end
    table.sort(result, function(a, b)
        return a.name < b.name
    end)
    return result
end

local function registerCommand(name, category, description, action, keywords)
    table.insert(NEXUS2.commands, {
        name = name,
        category = category,
        description = description,
        action = action,
        keywords = keywords or {},
    })
end

local function createModulePage()
    local page = createPage("Modules")
    section(page, "Module manager", "Activa o desactiva herramientas locales disponibles.")
    local moduleCard = card(page, 270)
    local moduleTitle = label(moduleCard, "REGISTERED MODULES", 9, COLORS.muted, Enum.Font.GothamSemibold)
    moduleTitle.Size = UDim2.new(1, 0, 0, 17)
    local moduleList = create("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 24),
        Size = UDim2.new(1, 0, 1, -24),
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 3,
    }, moduleCard)
    local moduleLayout = create("UIListLayout", {
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, moduleList)
    local function refresh()
        for _, child in ipairs(moduleList:GetChildren()) do
            if child:IsA("GuiObject") and not child:IsA("UIListLayout") then
                child:Destroy()
            end
        end
        for _, module in ipairs(listModules()) do
            local row = create("TextButton", {
                AutoButtonColor = false,
                BackgroundColor3 = COLORS.panel3,
                BorderSizePixel = 0,
                Size = UDim2.new(1, -4, 0, 43),
                Text = (module.enabled and "●  " or "○  ") .. module.name,
                TextColor3 = module.available and COLORS.text or COLORS.muted,
                TextSize = 10,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
            }, moduleList)
            padding(row, 10, 8, 0, 0)
            corner(row, 7)
            track(row.MouseButton1Click:Connect(function()
                local ok, err = setModuleEnabled(module.id, not module.enabled)
                notify("Modules", ok and (module.name .. (module.enabled and " activado." or " desactivado.")) or err, 3)
                refresh()
            end))
        end
        task.defer(function()
            moduleList.CanvasSize = UDim2.fromOffset(0, moduleLayout.AbsoluteContentSize.Y + 8)
        end)
    end
    addAction(page, "Actualizar módulos", "Reconstruye la lista de módulos.", "Actualizar", refresh)
    refresh()
    return page
end

local function createThemePage()
    local page = createPage("Themes")
    section(page, "Theme studio", "Edita, exporta e importa el color de acento.")
    local hexBox = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "#8F73D2",
        Text = rgbToHex(getAccent()),
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 11,
        Font = Enum.Font.Code,
        Size = UDim2.new(1, 0, 0, 38),
    }, page)
    corner(hexBox, 8)
    padding(hexBox, 12, 12, 0, 0)
    local rgbBox = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "143, 115, 210",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 11,
        Font = Enum.Font.Code,
        Size = UDim2.new(1, 0, 0, 38),
    }, page)
    corner(rgbBox, 8)
    padding(rgbBox, 12, 12, 0, 0)
    local preview = card(page, 56)
    local previewSwatch = create("Frame", {
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(36, 36),
    }, preview)
    corner(previewSwatch, 8)
    local previewLabel = label(preview, rgbToHex(getAccent()), 11, COLORS.text, Enum.Font.Code)
    previewLabel.Position = UDim2.fromOffset(48, 0)
    previewLabel.Size = UDim2.new(1, -48, 1, 0)
    local function applyColor(color)
        local h, s, v = color:ToHSV()
        hue, saturation, brightness = h, s, v
        Config.accent = colorToArray(color)
        updateTheme()
        previewSwatch.BackgroundColor3 = color
        previewLabel.Text = rgbToHex(color)
        hexBox.Text = rgbToHex(color)
        rgbBox.Text = table.concat(colorToArray(color), ", ")
    end
    addAction(page, "Aplicar HEX", "Acepta códigos #RRGGBB y #RGB.", "Aplicar", function()
        local color = hexToColor(hexBox.Text)
        if not color then
            notify("Theme Studio", "Código HEX inválido.")
            return
        end
        applyColor(color)
    end)
    addAction(page, "Aplicar RGB", "Introduce tres valores entre 0 y 255.", "Aplicar", function()
        local parts = {}
        for value in string.gmatch(rgbBox.Text, "%d+") do
            table.insert(parts, tonumber(value))
        end
        if #parts ~= 3 or parts[1] > 255 or parts[2] > 255 or parts[3] > 255 then
            notify("Theme Studio", "Formato RGB inválido.")
            return
        end
        applyColor(Color3.fromRGB(parts[1], parts[2], parts[3]))
    end)
    addAction(page, "Guardar tema", "Guarda el color actual como tema JSON.", "Guardar", function()
        if not ensureFolder("NEXUS") or not ensureFolder(THEME_FOLDER) then
            notify("Theme Studio", "No se pudo crear la carpeta.")
            return
        end
        local path = THEME_FOLDER .. "/Custom.json"
        local ok, err = writeJson(path, {name = "Custom", accent = Config.accent, savedAt = os.time()})
        notify("Theme Studio", ok and "Tema guardado." or safeString(err), 3)
    end)
    addAction(page, "Copiar HEX", "Copia el código del color actual.", "Copiar", function()
        if type(setclipboard) == "function" then
            pcall(setclipboard, rgbToHex(getAccent()))
            notify("Theme Studio", "HEX copiado.")
        else
            notify("Theme Studio", "Portapapeles no disponible.")
        end
    end)
    return page
end

local function createUtilityWindow(name, subtitle, width, height)
    if NEXUS2.windows[name] and NEXUS2.windows[name].root.Parent then
        NEXUS2.windows[name].root.Visible = true
        Runtime.raiseUiWindow(NEXUS2.windows[name].root)
        return NEXUS2.windows[name]
    end
    local camera = workspace.CurrentCamera
    local windowWidth = width or 300
    local windowHeight = height or 230
    if camera then
        windowWidth = math.clamp(windowWidth, 180, math.max(180, camera.ViewportSize.X - 16))
        windowHeight = math.clamp(windowHeight, 120, math.max(120, camera.ViewportSize.Y - 30))
    end
    local root = create("Frame", {
        Name = "NexusWindow_" .. name:gsub("%W", ""),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(windowWidth, windowHeight),
        BackgroundColor3 = COLORS.background,
        BorderSizePixel = 0,
        ZIndex = 40,
    }, ScreenGui)
    corner(root, 11)
    local top = create("Frame", {
        Active = true,
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 42),
        ZIndex = 41,
    }, root)
    corner(top, 11)
    local title = label(top, name, 11, COLORS.text, Enum.Font.GothamSemibold)
    title.Position = UDim2.fromOffset(12, 0)
    title.Size = UDim2.new(1, -55, 1, 0)
    title.ZIndex = 42
    local close = create("TextButton", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -34, 0, 7),
        Size = UDim2.fromOffset(26, 26),
        Text = "×",
        TextColor3 = COLORS.muted,
        TextSize = 16,
        ZIndex = 42,
    }, top)
    corner(close, 7)
    local resizeToggle = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -62, 0, 6),
        Size = UDim2.fromOffset(25, 25),
        Text = "↗",
        TextColor3 = getAccent(),
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        ZIndex = 42,
    }, top)
    corner(resizeToggle, 7)
    local dragHit = create("TextButton", {
        Name = "HeaderDragArea",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -94, 1, 0),
        Text = "",
        ZIndex = 42,
    }, top)
    local body = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(10, 51),
        Size = UDim2.new(1, -20, 1, -61),
        ZIndex = 41,
    }, root)
    track(close.MouseButton1Click:Connect(function()
        root.Visible = false
    end))
    local resizeGrip = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -5, 1, -5),
        Size = UDim2.fromOffset(18, 18),
        Text = "◢",
        TextColor3 = COLORS.muted,
        TextSize = 10,
        Visible = false,
        ZIndex = 43,
    }, root)
    corner(resizeGrip, 5)
    local window = {root = root, body = body, title = title, subtitle = subtitle, resizeToggle = resizeToggle, resizeGrip = resizeGrip, resizeEnabled = false}
    window.setResizeEnabled = function(enabled)
        window.resizeEnabled = enabled == true
        resizeGrip.Visible = window.resizeEnabled
        resizeToggle.Text = window.resizeEnabled and "✓" or "↗"
        resizeToggle.TextColor3 = window.resizeEnabled and getAccent() or COLORS.muted
    end
    window.setResizeEnabled(false)
    track(resizeToggle.MouseButton1Click:Connect(function()
        window.setResizeEnabled(not window.resizeEnabled)
        notify("Workspace", window.resizeEnabled and "Redimensionamiento activado." or "Redimensionamiento bloqueado.", 2)
    end))
    Runtime.bindPointerDrag(resizeGrip, function()
        if not window.resizeEnabled then return end
        window.resizeStartSize = root.Size
        window.resizeStartCenter = root.AbsolutePosition + root.AbsoluteSize / 2
    end, function(_, delta)
        if not window.resizeEnabled or not window.resizeStartSize then return end
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
        local newWidth = math.clamp(window.resizeStartSize.X.Offset + delta.X, 180, math.max(180, viewport.X - 20))
        local newHeight = math.clamp(window.resizeStartSize.Y.Offset + delta.Y, 120, math.max(120, viewport.Y - 30))
        root.Size = UDim2.fromOffset(newWidth, newHeight)
        local center = window.resizeStartCenter
        center = Vector2.new(
            math.clamp(center.X, math.min(newWidth / 2, viewport.X / 2), math.max(newWidth / 2, viewport.X / 2)),
            math.clamp(center.Y, math.min(newHeight / 2, viewport.Y / 2), math.max(newHeight / 2, viewport.Y / 2))
        )
        root.Position = UDim2.fromOffset(center.X, center.Y)
    end, function()
        window.resizeStartSize = nil
        window.resizeStartCenter = nil
    end, function() return window.resizeEnabled end)
    Runtime.bindPointerDrag(dragHit, function()
        Runtime.raiseUiWindow(root)
        window.dragCenter = root.AbsolutePosition + root.AbsoluteSize / 2
    end, function(_, delta)
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
        local size = root.AbsoluteSize
        local center = window.dragCenter + delta
        center = Vector2.new(
            math.clamp(center.X, math.min(size.X / 2, viewport.X / 2), math.max(size.X / 2, viewport.X / 2)),
            math.clamp(center.Y, math.min(size.Y / 2, viewport.Y / 2), math.max(size.Y / 2, viewport.Y / 2))
        )
        root.Position = UDim2.fromOffset(center.X, center.Y)
    end)
    NEXUS2.windows[name] = window
    Runtime.raiseUiWindow(root)
    return window
end

local function openQuickNotes()
    local window = createUtilityWindow("Quick Notes", "Notas locales", 310, 250)
    for _, child in ipairs(window.body:GetChildren()) do
        child:Destroy()
    end
    local note = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        MultiLine = true,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        PlaceholderText = "Escribe una nota local...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 11,
        Font = Enum.Font.Gotham,
        Size = UDim2.fromScale(1, 1),
    }, window.body)
    corner(note, 8)
    padding(note, 10, 10, 9, 9)
    window.root.Visible = true
    return window
end

local function openSessionInfo()
    local window = createUtilityWindow("Session Info", "Información de sesión", 300, 190)
    for _, child in ipairs(window.body:GetChildren()) do
        child:Destroy()
    end
    local info = label(window.body, "", 10, COLORS.muted)
    info.Size = UDim2.fromScale(1, 1)
    info.TextYAlignment = Enum.TextYAlignment.Top
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    info.Text = table.concat({
        "Player: " .. LocalPlayer.Name,
        "Display: " .. LocalPlayer.DisplayName,
        "UserId: " .. tostring(LocalPlayer.UserId),
        "PlaceId: " .. tostring(game.PlaceId),
        "JobId: " .. tostring(game.JobId),
        "Health: " .. tostring(humanoid and math.floor(humanoid.Health) or "N/A"),
        "Position: " .. tostring(rootPart and rootPart.Position or "N/A"),
    }, "\n")
    window.root.Visible = true
    return window
end

local function openColorWheel()
    local window = createUtilityWindow("Color Studio", "Selector HSV", 310, 330)
    for _, child in ipairs(window.body:GetChildren()) do
        child:Destroy()
    end
    local wheel = create("ImageButton", {
        Active = true,
        BackgroundColor3 = Color3.fromRGB(32, 32, 38),
        BorderSizePixel = 0,
        AutoButtonColor = false,
        Image = "",
        Size = UDim2.fromOffset(170, 170),
        Position = UDim2.fromOffset(0, 0),
    }, window.body)
    corner(wheel, 100)
    for index = 1, 32 do
        local angle = ((index - 1) / 32) * math.pi * 2
        local dot = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, math.cos(angle) * 67, 0.5, math.sin(angle) * 67),
            Size = UDim2.fromOffset(14, 14),
            BackgroundColor3 = Color3.fromHSV((index - 1) / 32, 1, 1),
            BorderSizePixel = 0,
        }, wheel)
        corner(dot, 7)
    end
    local wheelHint = label(window.body, "Toca el aro de color para elegir tono y saturación.", 9, COLORS.muted)
    wheelHint.Position = UDim2.fromOffset(0, 176)
    wheelHint.Size = UDim2.new(1, 0, 0, 20)
    local hueBar = create("Frame", {
        Active = true,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 207),
        Size = UDim2.new(1, 0, 0, 8),
    }, window.body)
    corner(hueBar, 5)
    local satBar = create("Frame", {
        Active = true,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 230),
        Size = UDim2.new(1, 0, 0, 8),
    }, window.body)
    corner(satBar, 5)
    local valueBar = create("Frame", {
        Active = true,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 253),
        Size = UDim2.new(1, 0, 0, 8),
    }, window.body)
    corner(valueBar, 5)
    local swatch = create("Frame", {
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        Position = UDim2.new(1, -48, 0, 0),
        Size = UDim2.fromOffset(38, 38),
    }, window.body)
    corner(swatch, 8)
    local function commitHSV()
        local color = Color3.fromHSV(hue, saturation, brightness)
        Config.accent = colorToArray(color)
        updateTheme()
        swatch.BackgroundColor3 = color
    end
    local function addWheelInput(guiObject, callback)
        Runtime.bindPointerDrag(guiObject, function(position)
            callback(position)
        end, function(position)
            callback(position)
        end)
    end
    addWheelInput(wheel, function(position)
        local center = wheel.AbsolutePosition + wheel.AbsoluteSize / 2
        local delta = position - center
        local radius = math.min(wheel.AbsoluteSize.X, wheel.AbsoluteSize.Y) / 2
        local distance = math.min(delta.Magnitude / radius, 1)
        hue = (math.atan2(delta.Y, delta.X) / (math.pi * 2)) % 1
        saturation = distance
        commitHSV()
    end)
    addWheelInput(hueBar, function(position)
        hue = math.clamp((position.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 1)
        commitHSV()
    end)
    addWheelInput(satBar, function(position)
        saturation = math.clamp((position.X - satBar.AbsolutePosition.X) / satBar.AbsoluteSize.X, 0, 1)
        commitHSV()
    end)
    addWheelInput(valueBar, function(position)
        brightness = math.clamp((position.X - valueBar.AbsolutePosition.X) / valueBar.AbsoluteSize.X, 0, 1)
        commitHSV()
    end)
    window.root.Visible = true
    return window
end

local function createHotkeyPage()
    local page = createPage("Hotkeys")
    section(page, "Touch shortcuts", "Atajos configurables para abrir paneles.")
    local shortcutCard = card(page, 90)
    local shortcutText = label(shortcutCard, "Toggle UI: RightControl (teclado)\nMóvil: arrastra la pastilla de estado para restaurar el panel.", 10, COLORS.muted)
    shortcutText.Size = UDim2.fromScale(1, 1)
    addAction(page, "Abrir Quick Notes", "Abre una ventana independiente de notas.", "Abrir", openQuickNotes)
    addAction(page, "Abrir Session Info", "Muestra información de la sesión actual.", "Abrir", openSessionInfo)
    addAction(page, "Abrir Color Studio", "Abre el selector HSV independiente.", "Abrir", openColorWheel)
    return page
end

local function bindKeyboardShortcuts()
    track(UserInputService.InputBegan:Connect(function(input, processed)
        if processed then
            return
        end
        if input.KeyCode == Enum.KeyCode.RightControl then
            Runtime.setMinimized(not Runtime.minimized)
        elseif input.KeyCode == Enum.KeyCode.F6 then
            openQuickNotes()
        elseif input.KeyCode == Enum.KeyCode.F7 then
            openSessionInfo()
        elseif input.KeyCode == Enum.KeyCode.F8 then
            openColorWheel()
        end
    end))
end

local function applyPresetColor(name, color)
    local h, s, v = color:ToHSV()
    hue, saturation, brightness = h, s, v
    Config.accent = colorToArray(color)
    updateTheme()
    logEntry("INFO", "Theme preset", name)
end

local THEME_PRESETS = {
    Graphite = Color3.fromRGB(143, 115, 210),
    Slate = Color3.fromRGB(116, 137, 164),
    Ocean = Color3.fromRGB(84, 132, 178),
    Forest = Color3.fromRGB(91, 145, 119),
    Plum = Color3.fromRGB(151, 111, 170),
    Clay = Color3.fromRGB(174, 119, 101),
    Sand = Color3.fromRGB(173, 151, 112),
    Ice = Color3.fromRGB(119, 164, 177),
    Steel = Color3.fromRGB(128, 139, 151),
    Moss = Color3.fromRGB(133, 145, 94),
    Berry = Color3.fromRGB(170, 103, 132),
    Smoke = Color3.fromRGB(132, 132, 139),
}

local function createPresetPage()
    local page = createPage("Preset Themes")
    section(page, "Theme presets", "Paletas suaves para cambiar el acento.")
    for name, color in pairs(THEME_PRESETS) do
        addAction(page, name, rgbToHex(color), "Aplicar", function()
            applyPresetColor(name, color)
        end)
    end
    return page
end

local function registerBuiltInModules()
    registerModule("anti_idle", {
        name = "Anti-idle",
        category = "Session",
        description = "Responde al evento local de inactividad.",
        enabled = Runtime.antiIdle,
        activate = function() Runtime.antiIdle = true end,
        deactivate = function() Runtime.antiIdle = false end,
    })
    registerModule("fps_counter", {
        name = "FPS counter",
        category = "Diagnostics",
        description = "Muestra FPS en Overview.",
        enabled = Config.showFps,
        activate = function() Config.showFps = true; fpsValue.Visible = true end,
        deactivate = function() Config.showFps = false; fpsValue.Visible = false end,
    })
    registerModule("crosshair", {
        name = "Crosshair",
        category = "Visuals",
        description = "Punto central de pantalla.",
        enabled = Config.crosshair,
        activate = function() Config.crosshair = true; Crosshair.Visible = true end,
        deactivate = function() Config.crosshair = false; Crosshair.Visible = false end,
    })
    registerModule("custom_fov", {
        name = "Custom FOV",
        category = "Visuals",
        description = "Campo de visión local.",
        enabled = Config.customFov,
        activate = function()
            Config.customFov = true
            if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = Config.fov end
        end,
        deactivate = function()
            Config.customFov = false
            if workspace.CurrentCamera then workspace.CurrentCamera.FieldOfView = Runtime.originalFov end
        end,
    })
    registerModule("coordinate_display", {
        name = "Coordinate display",
        category = "Diagnostics",
        description = "Muestra la posición local.",
        enabled = Config.showCoordinates,
        activate = function() Config.showCoordinates = true; coordinateLabel.Visible = true end,
        deactivate = function() Config.showCoordinates = false; coordinateLabel.Visible = false end,
    })
    registerModule("fly", {
        name = "Fly",
        category = "Movement",
        available = false,
        reason = "Disponible únicamente para experiencias propias con implementación autorizada.",
    })
    registerModule("speed", {
        name = "Speed",
        category = "Movement",
        available = false,
        reason = "No modifica la velocidad de personajes en experiencias ajenas.",
    })
end

local function registerBuiltInCommands()
    registerCommand("Open Quick Notes", "Windows", "Abre el bloc de notas local.", openQuickNotes, {"notes", "notas", "memo"})
    registerCommand("Open Session Info", "Windows", "Abre información de la sesión.", openSessionInfo, {"session", "info", "player"})
    registerCommand("Open Color Studio", "Themes", "Abre el selector HSV.", openColorWheel, {"color", "hsv", "picker"})
    registerCommand("Save Default Profile", "Profiles", "Guarda la configuración como Default.", function()
        local ok, err = saveProfile("Default")
        notify("Profiles", ok and "Default guardado." or err)
    end, {"save", "profile", "config"})
    registerCommand("Run Diagnostics", "System", "Ejecuta comprobaciones del entorno.", function()
        notify("Diagnostics", "Abre la pestaña Diagnostics para ver el informe.")
        selectTab("Diagnostics")
    end, {"diagnostics", "check", "system"})
    registerCommand("Reset Camera", "Visuals", "Restaura el campo de visión.", function()
        if workspace.CurrentCamera then
            workspace.CurrentCamera.FieldOfView = Runtime.originalFov
        end
        Config.customFov = false
        notify("Visuals", "Cámara restaurada.")
    end, {"camera", "fov", "reset"})
    registerCommand("Recenter Window", "Interface", "Centra la ventana principal.", function()
        Main.Position = UDim2.fromScale(0.5, 0.5)
    end, {"center", "window", "position"})
end

local function attachPageNavigation(name, symbol, page)
    local b = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 35),
        Text = symbol .. "   " .. name,
        TextColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Sidebar)
    padding(b, 10, 5, 0, 0)
    corner(b, 8)
    TabButtons[name] = b
    track(b.MouseButton1Click:Connect(function()
        Runtime.activeTab = name
        for _, existingPage in pairs(Pages) do
            existingPage.Visible = existingPage == page
        end
        for tabName, tab in pairs(TabButtons) do
            tab.BackgroundColor3 = tabName == name and COLORS.panel3 or COLORS.panel
            tab.TextColor3 = tabName == name and getAccent() or COLORS.muted
        end
    end))
end

local function addSearchButton()
    local searchButton = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 34),
        Text = "⌕   Search",
        TextColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, Sidebar)
    padding(searchButton, 10, 5, 0, 0)
    corner(searchButton, 8)
    track(searchButton.MouseButton1Click:Connect(function()
        selectTab("Search")
    end))
end

local function applyCompactMode()
    local targetHeight = Config.compact and 32 or 37
    for _, tab in pairs(TabButtons) do
        tab.Size = UDim2.new(1, 0, 0, targetHeight)
    end
end

local function validateSettings()
    Config.fov = clampNumber(Config.fov, 50, 100, 70)
    Config.opacity = clampNumber(Config.opacity, 0, 0.6, 0)
    Config.notifications = Config.notifications ~= false
    Config.showFps = Config.showFps ~= false
    Config.showCoordinates = Config.showCoordinates ~= false
    Config.crosshair = Config.crosshair == true
    Config.customFov = Config.customFov == true
    Config.antiIdle = Config.antiIdle == true
    Config.compact = Config.compact == true
    if type(Config.accent) ~= "table" then
        Config.accent = deepCopy(DEFAULTS.accent)
    end
    for index = 1, 3 do
        Config.accent[index] = clampNumber(Config.accent[index], 0, 255, DEFAULTS.accent[index])
    end
    return true
end

local function createAdvancedPages()
    local profiles = createProfilePage()
    local search = createSearchPage()
    local diagnostics = createDiagnosticsPage()
    local logs = createLogPage()
    local modules = createModulePage()
    local themes = createThemePage()
    local hotkeys = createHotkeyPage()
    local presets = createPresetPage()
    attachPageNavigation("Profiles", "▤", profiles)
    attachPageNavigation("Search", "⌕", search)
    attachPageNavigation("Diagnostics", "⌁", diagnostics)
    attachPageNavigation("Logs", "≡", logs)
    attachPageNavigation("Modules", "◈", modules)
    attachPageNavigation("Theme Studio", "◉", themes)
    attachPageNavigation("Hotkeys", "⌨", hotkeys)
    attachPageNavigation("Presets", "◌", presets)
    addSearchButton()
end

local function registerAdvancedLifecycle()
    track(ScreenGui.Destroying:Connect(function()
        NEXUS2.destroyed = true
        for _, window in pairs(NEXUS2.windows) do
            if window.root and window.root.Parent then
                window.root:Destroy()
            end
        end
        table.clear(NEXUS2.windows)
    end))
    track(LocalPlayer.CharacterAdded:Connect(function()
        task.wait(0.5)
        if Config.customFov and workspace.CurrentCamera then
            workspace.CurrentCamera.FieldOfView = Config.fov
        end
        if Config.crosshair and Crosshair.Parent then
            Crosshair.Visible = true
        end
    end))
end

local function initializeNexusTwo()
    validateSettings()
    registerBuiltInModules()
    registerBuiltInCommands()
    createAdvancedPages()
    bindKeyboardShortcuts()
    registerAdvancedLifecycle()
    applyCompactMode()
    logEntry("INFO", "NEXUS 2.0", "Advanced modules initialized.")
    notify("NEXUS", "Módulos avanzados cargados.", 3)
end

initializeNexusTwo()
if Runtime.setLoadingProgress then Runtime.setLoadingProgress(0.62, "Preparando módulos avanzados...") end

-- Keep the extension API in a single local registry for internal diagnostics.
NEXUS2.api = {
    DeepCopy = deepCopy,
    TableCount = tableCount,
    SortedKeys = sortedKeys,
    TrimText = trimText,
    NormalizeSearch = normalizeSearch,
    SplitWords = splitWords,
    UniqueArray = uniqueArray,
    MergeTables = mergeTables,
    IsFiniteNumber = isFiniteNumber,
    RGBToHex = rgbToHex,
    HexToColor = hexToColor,
    ColorToArray = colorToArray,
    ArrayToColor = arrayToColor,
    SaveProfile = saveProfile,
    LoadProfile = loadProfile,
    DeleteProfile = deleteProfile,
    ListProfiles = listProfiles,
    ExportProfile = exportProfile,
    ImportProfile = importProfile,
    RegisterModule = registerModule,
    SetModuleEnabled = setModuleEnabled,
    GetModuleState = getModuleState,
    ListModules = listModules,
    RegisterCommand = registerCommand,
    Log = logEntry,
    Guarded = guarded,
}

logEntry("INFO", "Startup", "NEXUS Control Suite 2.0 ready.")


notify("NEXUS", "Control Suite " .. VERSION .. " iniciado.", 3)
print("[NEXUS] Control Suite " .. VERSION .. " loaded successfully.")

-- Extended swatch catalog used by theme tooling.
local NEXUS_SWATCH_CATALOG = {
    ["Graphite_01"] = Color3.fromRGB(53, 43, 68),
    ["Graphite_02"] = Color3.fromRGB(60, 48, 80),
    ["Graphite_03"] = Color3.fromRGB(67, 52, 92),
    ["Graphite_04"] = Color3.fromRGB(83, 70, 104),
    ["Graphite_05"] = Color3.fromRGB(90, 74, 116),
    ["Graphite_06"] = Color3.fromRGB(96, 77, 128),
    ["Graphite_07"] = Color3.fromRGB(102, 79, 140),
    ["Graphite_08"] = Color3.fromRGB(121, 102, 152),
    ["Graphite_09"] = Color3.fromRGB(127, 105, 164),
    ["Graphite_10"] = Color3.fromRGB(133, 106, 176),
    ["Graphite_11"] = Color3.fromRGB(138, 107, 188),
    ["Graphite_12"] = Color3.fromRGB(159, 134, 200),
    ["Graphite_13"] = Color3.fromRGB(164, 135, 212),
    ["Graphite_14"] = Color3.fromRGB(169, 135, 224),
    ["Graphite_15"] = Color3.fromRGB(173, 134, 236),
    ["Graphite_16"] = Color3.fromRGB(197, 166, 247),
    ["Slate_01"] = Color3.fromRGB(52, 60, 68),
    ["Slate_02"] = Color3.fromRGB(59, 69, 80),
    ["Slate_03"] = Color3.fromRGB(64, 77, 92),
    ["Slate_04"] = Color3.fromRGB(83, 93, 104),
    ["Slate_05"] = Color3.fromRGB(89, 101, 116),
    ["Slate_06"] = Color3.fromRGB(94, 110, 128),
    ["Slate_07"] = Color3.fromRGB(98, 117, 140),
    ["Slate_08"] = Color3.fromRGB(122, 136, 152),
    ["Slate_09"] = Color3.fromRGB(126, 143, 164),
    ["Slate_10"] = Color3.fromRGB(129, 151, 176),
    ["Slate_11"] = Color3.fromRGB(131, 157, 188),
    ["Slate_12"] = Color3.fromRGB(160, 179, 200),
    ["Slate_13"] = Color3.fromRGB(163, 185, 212),
    ["Slate_14"] = Color3.fromRGB(164, 192, 224),
    ["Slate_15"] = Color3.fromRGB(165, 197, 236),
    ["Slate_16"] = Color3.fromRGB(198, 221, 247),
    ["Ocean_01"] = Color3.fromRGB(37, 55, 68),
    ["Ocean_02"] = Color3.fromRGB(40, 63, 80),
    ["Ocean_03"] = Color3.fromRGB(43, 71, 92),
    ["Ocean_04"] = Color3.fromRGB(60, 85, 104),
    ["Ocean_05"] = Color3.fromRGB(62, 93, 116),
    ["Ocean_06"] = Color3.fromRGB(64, 101, 128),
    ["Ocean_07"] = Color3.fromRGB(65, 109, 140),
    ["Ocean_08"] = Color3.fromRGB(87, 125, 152),
    ["Ocean_09"] = Color3.fromRGB(88, 132, 164),
    ["Ocean_10"] = Color3.fromRGB(88, 139, 176),
    ["Ocean_11"] = Color3.fromRGB(88, 146, 188),
    ["Ocean_12"] = Color3.fromRGB(114, 164, 200),
    ["Ocean_13"] = Color3.fromRGB(114, 171, 212),
    ["Ocean_14"] = Color3.fromRGB(113, 177, 224),
    ["Ocean_15"] = Color3.fromRGB(110, 183, 236),
    ["Ocean_16"] = Color3.fromRGB(142, 203, 247),
    ["Forest_01"] = Color3.fromRGB(45, 68, 53),
    ["Forest_02"] = Color3.fromRGB(50, 80, 60),
    ["Forest_03"] = Color3.fromRGB(54, 92, 67),
    ["Forest_04"] = Color3.fromRGB(72, 104, 83),
    ["Forest_05"] = Color3.fromRGB(76, 116, 90),
    ["Forest_06"] = Color3.fromRGB(80, 128, 96),
    ["Forest_07"] = Color3.fromRGB(82, 140, 102),
    ["Forest_08"] = Color3.fromRGB(105, 152, 121),
    ["Forest_09"] = Color3.fromRGB(108, 164, 127),
    ["Forest_10"] = Color3.fromRGB(110, 176, 132),
    ["Forest_11"] = Color3.fromRGB(110, 188, 137),
    ["Forest_12"] = Color3.fromRGB(138, 200, 159),
    ["Forest_13"] = Color3.fromRGB(139, 212, 164),
    ["Forest_14"] = Color3.fromRGB(139, 224, 168),
    ["Forest_15"] = Color3.fromRGB(139, 236, 172),
    ["Forest_16"] = Color3.fromRGB(171, 247, 197),
    ["Plum_01"] = Color3.fromRGB(63, 47, 68),
    ["Plum_02"] = Color3.fromRGB(73, 53, 80),
    ["Plum_03"] = Color3.fromRGB(83, 58, 92),
    ["Plum_04"] = Color3.fromRGB(97, 76, 104),
    ["Plum_05"] = Color3.fromRGB(107, 81, 116),
    ["Plum_06"] = Color3.fromRGB(117, 85, 128),
    ["Plum_07"] = Color3.fromRGB(126, 88, 140),
    ["Plum_08"] = Color3.fromRGB(141, 111, 152),
    ["Plum_09"] = Color3.fromRGB(151, 114, 164),
    ["Plum_10"] = Color3.fromRGB(161, 117, 176),
    ["Plum_11"] = Color3.fromRGB(170, 118, 188),
    ["Plum_12"] = Color3.fromRGB(186, 146, 200),
    ["Plum_13"] = Color3.fromRGB(195, 148, 212),
    ["Plum_14"] = Color3.fromRGB(204, 148, 224),
    ["Plum_15"] = Color3.fromRGB(213, 148, 236),
    ["Plum_16"] = Color3.fromRGB(230, 181, 247),
    ["Rose_01"] = Color3.fromRGB(68, 47, 55),
    ["Rose_02"] = Color3.fromRGB(80, 53, 63),
    ["Rose_03"] = Color3.fromRGB(92, 58, 70),
    ["Rose_04"] = Color3.fromRGB(104, 76, 86),
    ["Rose_05"] = Color3.fromRGB(116, 81, 94),
    ["Rose_06"] = Color3.fromRGB(128, 85, 100),
    ["Rose_07"] = Color3.fromRGB(140, 88, 107),
    ["Rose_08"] = Color3.fromRGB(152, 111, 126),
    ["Rose_09"] = Color3.fromRGB(164, 114, 132),
    ["Rose_10"] = Color3.fromRGB(176, 117, 138),
    ["Rose_11"] = Color3.fromRGB(188, 118, 143),
    ["Rose_12"] = Color3.fromRGB(200, 146, 166),
    ["Rose_13"] = Color3.fromRGB(212, 148, 171),
    ["Rose_14"] = Color3.fromRGB(224, 148, 176),
    ["Rose_15"] = Color3.fromRGB(236, 148, 180),
    ["Rose_16"] = Color3.fromRGB(247, 181, 205),
    ["Clay_01"] = Color3.fromRGB(68, 49, 43),
    ["Clay_02"] = Color3.fromRGB(80, 56, 48),
    ["Clay_03"] = Color3.fromRGB(92, 62, 52),
    ["Clay_04"] = Color3.fromRGB(104, 78, 70),
    ["Clay_05"] = Color3.fromRGB(116, 84, 74),
    ["Clay_06"] = Color3.fromRGB(128, 89, 77),
    ["Clay_07"] = Color3.fromRGB(140, 94, 79),
    ["Clay_08"] = Color3.fromRGB(152, 114, 102),
    ["Clay_09"] = Color3.fromRGB(164, 119, 105),
    ["Clay_10"] = Color3.fromRGB(176, 123, 106),
    ["Clay_11"] = Color3.fromRGB(188, 126, 107),
    ["Clay_12"] = Color3.fromRGB(200, 150, 134),
    ["Clay_13"] = Color3.fromRGB(212, 154, 135),
    ["Clay_14"] = Color3.fromRGB(224, 156, 135),
    ["Clay_15"] = Color3.fromRGB(236, 158, 134),
    ["Clay_16"] = Color3.fromRGB(247, 186, 166),
    ["Sand_01"] = Color3.fromRGB(68, 62, 49),
    ["Sand_02"] = Color3.fromRGB(80, 71, 55),
    ["Sand_03"] = Color3.fromRGB(92, 81, 60),
    ["Sand_04"] = Color3.fromRGB(104, 95, 78),
    ["Sand_05"] = Color3.fromRGB(116, 105, 83),
    ["Sand_06"] = Color3.fromRGB(128, 114, 87),
    ["Sand_07"] = Color3.fromRGB(140, 123, 91),
    ["Sand_08"] = Color3.fromRGB(152, 139, 114),
    ["Sand_09"] = Color3.fromRGB(164, 148, 118),
    ["Sand_10"] = Color3.fromRGB(176, 157, 120),
    ["Sand_11"] = Color3.fromRGB(188, 165, 122),
    ["Sand_12"] = Color3.fromRGB(200, 183, 150),
    ["Sand_13"] = Color3.fromRGB(212, 192, 152),
    ["Sand_14"] = Color3.fromRGB(224, 200, 153),
    ["Sand_15"] = Color3.fromRGB(236, 208, 153),
    ["Sand_16"] = Color3.fromRGB(247, 227, 186),
    ["Teal_01"] = Color3.fromRGB(43, 68, 65),
    ["Teal_02"] = Color3.fromRGB(48, 80, 76),
    ["Teal_03"] = Color3.fromRGB(52, 92, 87),
    ["Teal_04"] = Color3.fromRGB(70, 104, 100),
    ["Teal_05"] = Color3.fromRGB(74, 116, 111),
    ["Teal_06"] = Color3.fromRGB(77, 128, 122),
    ["Teal_07"] = Color3.fromRGB(79, 140, 133),
    ["Teal_08"] = Color3.fromRGB(102, 152, 146),
    ["Teal_09"] = Color3.fromRGB(105, 164, 157),
    ["Teal_10"] = Color3.fromRGB(106, 176, 168),
    ["Teal_11"] = Color3.fromRGB(107, 188, 178),
    ["Teal_12"] = Color3.fromRGB(134, 200, 192),
    ["Teal_13"] = Color3.fromRGB(135, 212, 203),
    ["Teal_14"] = Color3.fromRGB(135, 224, 213),
    ["Teal_15"] = Color3.fromRGB(134, 236, 224),
    ["Teal_16"] = Color3.fromRGB(166, 247, 238),
    ["Steel_01"] = Color3.fromRGB(61, 64, 68),
    ["Steel_02"] = Color3.fromRGB(69, 73, 80),
    ["Steel_03"] = Color3.fromRGB(76, 83, 92),
    ["Steel_04"] = Color3.fromRGB(96, 99, 104),
    ["Steel_05"] = Color3.fromRGB(104, 109, 116),
    ["Steel_06"] = Color3.fromRGB(110, 117, 128),
    ["Steel_07"] = Color3.fromRGB(116, 126, 140),
    ["Steel_08"] = Color3.fromRGB(140, 145, 152),
    ["Steel_09"] = Color3.fromRGB(147, 154, 164),
    ["Steel_10"] = Color3.fromRGB(152, 161, 176),
    ["Steel_11"] = Color3.fromRGB(156, 168, 188),
    ["Steel_12"] = Color3.fromRGB(184, 190, 200),
    ["Steel_13"] = Color3.fromRGB(190, 199, 212),
    ["Steel_14"] = Color3.fromRGB(193, 205, 224),
    ["Steel_15"] = Color3.fromRGB(195, 211, 236),
    ["Steel_16"] = Color3.fromRGB(228, 235, 247),
    ["Moss_01"] = Color3.fromRGB(61, 68, 46),
    ["Moss_02"] = Color3.fromRGB(71, 80, 51),
    ["Moss_03"] = Color3.fromRGB(80, 92, 56),
    ["Moss_04"] = Color3.fromRGB(94, 104, 74),
    ["Moss_05"] = Color3.fromRGB(104, 116, 79),
    ["Moss_06"] = Color3.fromRGB(113, 128, 82),
    ["Moss_07"] = Color3.fromRGB(122, 140, 85),
    ["Moss_08"] = Color3.fromRGB(138, 152, 108),
    ["Moss_09"] = Color3.fromRGB(147, 164, 111),
    ["Moss_10"] = Color3.fromRGB(156, 176, 113),
    ["Moss_11"] = Color3.fromRGB(164, 188, 114),
    ["Moss_12"] = Color3.fromRGB(182, 200, 142),
    ["Moss_13"] = Color3.fromRGB(190, 212, 144),
    ["Moss_14"] = Color3.fromRGB(198, 224, 144),
    ["Moss_15"] = Color3.fromRGB(206, 236, 143),
    ["Moss_16"] = Color3.fromRGB(225, 247, 176),
    ["Berry_01"] = Color3.fromRGB(68, 41, 55),
    ["Berry_02"] = Color3.fromRGB(80, 45, 64),
    ["Berry_03"] = Color3.fromRGB(92, 49, 72),
    ["Berry_04"] = Color3.fromRGB(104, 66, 86),
    ["Berry_05"] = Color3.fromRGB(116, 69, 95),
    ["Berry_06"] = Color3.fromRGB(128, 72, 102),
    ["Berry_07"] = Color3.fromRGB(140, 74, 110),
    ["Berry_08"] = Color3.fromRGB(152, 96, 126),
    ["Berry_09"] = Color3.fromRGB(164, 98, 134),
    ["Berry_10"] = Color3.fromRGB(176, 99, 141),
    ["Berry_11"] = Color3.fromRGB(188, 99, 147),
    ["Berry_12"] = Color3.fromRGB(200, 126, 166),
    ["Berry_13"] = Color3.fromRGB(212, 127, 173),
    ["Berry_14"] = Color3.fromRGB(224, 126, 179),
    ["Berry_15"] = Color3.fromRGB(236, 124, 185),
    ["Berry_16"] = Color3.fromRGB(247, 156, 206),
}
NEXUS2.swatches = NEXUS_SWATCH_CATALOG


-- Searchable help catalog. Entries are metadata consumed by the command finder.
local NEXUS_HELP_CATALOG = {
    ["profile_create"] = {title = "Create a profile", category = "Profiles", description = "Creates a new local settings profile."},
    ["profile_restore"] = {title = "Restore a profile", category = "Profiles", description = "Loads a previously saved settings profile."},
    ["profile_remove"] = {title = "Remove a profile", category = "Profiles", description = "Deletes a selected profile file."},
    ["profile_export"] = {title = "Export profile JSON", category = "Profiles", description = "Copies a portable JSON snapshot."},
    ["profile_import"] = {title = "Import profile JSON", category = "Profiles", description = "Validates and imports a JSON snapshot."},
    ["theme_hex"] = {title = "Apply HEX color", category = "Themes", description = "Applies a six-digit or three-digit HEX color."},
    ["theme_rgb"] = {title = "Apply RGB color", category = "Themes", description = "Applies a red, green and blue color triplet."},
    ["theme_presets"] = {title = "Browse theme presets", category = "Themes", description = "Shows subdued accent color presets."},
    ["diagnostics_run"] = {title = "Run environment diagnostics", category = "System", description = "Checks available client-side APIs."},
    ["logs_review"] = {title = "Review event log", category = "System", description = "Displays recent NEXUS runtime events."},
    ["logs_export"] = {title = "Export event log", category = "System", description = "Copies event records as plain text."},
    ["window_notes"] = {title = "Open quick notes", category = "Windows", description = "Opens a separate local notes window."},
    ["window_session"] = {title = "Open session details", category = "Windows", description = "Shows local player and place information."},
    ["window_color"] = {title = "Open color studio", category = "Themes", description = "Opens the HSV color selection window."},
    ["module_list"] = {title = "Inspect modules", category = "Modules", description = "Lists registered local utility modules."},
    ["module_toggle"] = {title = "Toggle a module", category = "Modules", description = "Changes a module state when available."},
    ["ui_recenter"] = {title = "Recenter main window", category = "Interface", description = "Moves the main interface to screen center."},
    ["ui_minimize"] = {title = "Minimize interface", category = "Interface", description = "Hides the main window and keeps restore control."},
    ["ui_restore"] = {title = "Restore interface", category = "Interface", description = "Restores the main window from minimized state."},
    ["camera_reset"] = {title = "Reset camera FOV", category = "Visuals", description = "Restores the original camera field of view."},
    ["crosshair_toggle"] = {title = "Toggle crosshair", category = "Visuals", description = "Shows or hides the local center marker."},
    ["fps_toggle"] = {title = "Toggle FPS display", category = "Diagnostics", description = "Shows or hides the FPS counter."},
    ["coordinates_toggle"] = {title = "Toggle coordinates", category = "Diagnostics", description = "Shows or hides local position information."},
    ["anti_idle_toggle"] = {title = "Toggle anti-idle", category = "Session", description = "Controls the local idle event helper."},
    ["settings_save"] = {title = "Save current settings", category = "Settings", description = "Writes current settings to local storage."},
    ["settings_load"] = {title = "Load current settings", category = "Settings", description = "Loads the primary settings file."},
    ["settings_reset"] = {title = "Reset current settings", category = "Settings", description = "Restores the default values."},
}
NEXUS2.helpCatalog = NEXUS_HELP_CATALOG


local function createSwatchGalleryPage()
    local page = createPage("Swatch Gallery")
    section(page, "Swatch gallery", "Colección de tonos suaves para el acento.")
    local search = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "Filtrar paleta...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 36),
    }, page)
    corner(search, 8)
    padding(search, 10, 10, 0, 0)
    local gridHolder = create("ScrollingFrame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 250),
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = getAccent(),
    }, page)
    corner(gridHolder, 9)
    padding(gridHolder, 8, 8, 8, 8)
    local grid = create("UIGridLayout", {
        CellSize = UDim2.fromOffset(48, 48),
        CellPadding = UDim2.fromOffset(7, 7),
        SortOrder = Enum.SortOrder.Name,
    }, gridHolder)
    local function rebuild(query)
        for _, child in ipairs(gridHolder:GetChildren()) do
            if child:IsA("TextButton") then
                child:Destroy()
            end
        end
        local filter = normalizeSearch(query)
        for name, color in pairs(NEXUS_SWATCH_CATALOG) do
            if filter == "" or containsText(name, filter) then
                local swatch = create("TextButton", {
                    Name = name,
                    AutoButtonColor = false,
                    BackgroundColor3 = color,
                    BorderSizePixel = 0,
                    Text = "",
                }, gridHolder)
                corner(swatch, 8)
                track(swatch.MouseButton1Click:Connect(function()
                    applyPresetColor(name, color)
                    notify("Swatch Gallery", name .. " aplicado.")
                end))
            end
        end
        task.defer(function()
            gridHolder.CanvasSize = UDim2.fromOffset(0, grid.AbsoluteContentSize.Y + 16)
        end)
    end
    track(search:GetPropertyChangedSignal("Text"):Connect(function()
        rebuild(search.Text)
    end))
    rebuild("")
    return page
end

task.defer(function()
    if Runtime.alive and ScreenGui.Parent then
        local swatchPage = createSwatchGalleryPage()
        attachPageNavigation("Swatches", "▦", swatchPage)
    end
end)


-- ============================================================================
-- NEXUS CONTROL SUITE 3.0
-- Workspace, performance monitor, notification center, recovery vault,
-- command center, session history, per-experience profiles and localization.
-- ============================================================================

local NEXUS3 = {
    version = "4.0.0",
    deviceScale = Scale.Scale,
    notifications = {},
    samples = {},
    sessions = {},
    workspaceWindows = {},
    workspaceFactories = {},
    localizedObjects = {},
    favoriteSet = {},
    safeMode = Config.safeMode == true,
    startedAt = os.time(),
    startedClock = os.clock(),
    lastPersist = 0,
    lastSample = 0,
    sampleInterval = 1,
    maxSamples = 90,
    maxNotifications = 120,
    selectedConsoleLevel = "ALL",
    activeCommandFilter = "ALL",
    currentLanguage = Config.language or "es",
    commandRefreshToken = 0,
    openCount = 0,
    zCounter = 70,
    workspaceEditing = false,
    performanceVisible = true,
    sessionPersistInterval = 25,
}

NEXUS2.version = NEXUS3.version

NEXUS3.n3Text = function(value, fallback)
    if value == nil then
        return fallback or ""
    end
    local ok, output = pcall(tostring, value)
    return ok and output or (fallback or "")
end

NEXUS3.n3Clamp = function(value, low, high, fallback)
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then
        return fallback or low
    end
    return math.clamp(number, low, high)
end

NEXUS3.n3Copy = function(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for key, child in pairs(value) do
        copy[NEXUS3.n3Copy(key, seen)] = NEXUS3.n3Copy(child, seen)
    end
    return copy
end

NEXUS3.n3ArrayContains = function(values, expected)
    for _, value in ipairs(values or {}) do
        if value == expected then
            return true
        end
    end
    return false
end

NEXUS3.n3ArrayRemove = function(values, expected)
    for index = #values, 1, -1 do
        if values[index] == expected then
            table.remove(values, index)
            return true
        end
    end
    return false
end

NEXUS3.n3Round = function(value, places)
    local scale = 10 ^ (places or 0)
    return math.floor((value * scale) + 0.5) / scale
end

NEXUS3.n3FormatDuration = function(seconds)
    local total = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(total / 3600)
    local minutes = math.floor((total % 3600) / 60)
    local remaining = total % 60
    if hours > 0 then
        return string.format("%02d:%02d:%02d", hours, minutes, remaining)
    end
    return string.format("%02d:%02d", minutes, remaining)
end

NEXUS3.n3FormatBytes = function(bytes)
    local amount = math.max(0, tonumber(bytes) or 0)
    if amount < 1024 then
        return string.format("%.0f B", amount)
    end
    if amount < 1024 * 1024 then
        return string.format("%.1f KB", amount / 1024)
    end
    return string.format("%.2f MB", amount / (1024 * 1024))
end

NEXUS3.n3GetPing = function()
    local pingValueLocal
    local ok = pcall(function()
        pingValueLocal = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if not ok or not isFiniteNumber(pingValueLocal) then
        return nil
    end
    return math.max(0, pingValueLocal)
end

NEXUS3.n3GetMemory = function()
    local memory
    local ok = pcall(function()
        memory = Stats:GetTotalMemoryUsageMb()
    end)
    if not ok or not isFiniteNumber(memory) then
        return nil
    end
    return memory
end

NEXUS3.n3GetPlayerState = function()
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local position = root and root.Position or nil
    return {
        character = character,
        humanoid = humanoid,
        root = root,
        health = humanoid and humanoid.Health or nil,
        maxHealth = humanoid and humanoid.MaxHealth or nil,
        position = position,
        moveSpeed = humanoid and humanoid.WalkSpeed or nil,
        jumpPower = humanoid and humanoid.JumpPower or nil,
    }
end

NEXUS3.n3PushLog = function(level, title, message)
    logEntry(level, title, message)
end

NEXUS3.n3SafeCall = function(labelText, callback, ...)
    local parameters = table.pack(...)
    local result = table.pack(pcall(function()
        return callback(table.unpack(parameters, 1, parameters.n))
    end))
    if not result[1] then
        NEXUS3.n3PushLog("ERROR", labelText, result[2])
        return false, result[2]
    end
    return true, table.unpack(result, 2, result.n)
end

NEXUS3.n3EnsureDirectory = function(path)
    if type(makefolder) ~= "function" then
        return false, "La API makefolder no está disponible."
    end
    if type(isfolder) == "function" then
        local ok, exists = pcall(isfolder, path)
        if ok and exists then
            return true
        end
    end
    local created, err = pcall(makefolder, path)
    return created, err
end

NEXUS3.n3SafeWrite = function(path, content)
    if type(writefile) ~= "function" then
        return false, "La API writefile no está disponible."
    end
    local ok, err = pcall(writefile, path, content)
    return ok, err
end

NEXUS3.n3SafeRead = function(path)
    if type(readfile) ~= "function" or type(isfile) ~= "function" then
        return nil, "Las APIs de lectura no están disponibles."
    end
    local ok, data = pcall(function()
        if not isfile(path) then
            return nil
        end
        return readfile(path)
    end)
    if not ok then
        return nil, data
    end
    return data
end

NEXUS3.n3SafeDecode = function(encoded)
    if type(encoded) ~= "string" then
        return nil, "El contenido debe ser texto JSON."
    end
    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(encoded)
    end)
    if not ok or type(decoded) ~= "table" then
        return nil, "El JSON está dañado o no contiene un objeto."
    end
    return decoded
end

NEXUS3.n3Encode = function(value)
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(value)
    end)
    if not ok then
        return nil, encoded
    end
    return encoded
end

NEXUS3.n3WriteJson = function(path, value)
    local encoded, encodeError = NEXUS3.n3Encode(value)
    if not encoded then
        return false, encodeError
    end
    return NEXUS3.n3SafeWrite(path, encoded)
end

NEXUS3.n3ReadJson = function(path)
    local encoded, readError = NEXUS3.n3SafeRead(path)
    if not encoded then
        return nil, readError
    end
    return NEXUS3.n3SafeDecode(encoded)
end

NEXUS3.n3Timestamp = function()
    return os.date("%Y-%m-%d %H:%M:%S")
end

NEXUS3.n3PlaceKey = function()
    return tostring(game.PlaceId)
end

NEXUS3.n3PlaceFolder = function()
    return "NEXUS/Places"
end

NEXUS3.n3BackupFolder = function()
    return "NEXUS/Backups"
end

NEXUS3.n3SessionPath = function()
    return "NEXUS/sessions.json"
end

NEXUS3.n3PlaceConfigPath = function()
    return NEXUS3.n3PlaceFolder() .. "/" .. NEXUS3.n3PlaceKey() .. ".json"
end

NEXUS3.n3BackupPath = function()
    local token = string.sub(HttpService:GenerateGUID(false), 1, 8)
    return NEXUS3.n3BackupFolder() .. "/settings_" .. tostring(os.time()) .. "_" .. token .. ".json"
end

NEXUS3.n3ReadSessionHistory = function()
    local stored = NEXUS3.n3ReadJson(NEXUS3.n3SessionPath())
    if type(stored) == "table" and type(stored.entries) == "table" then
        NEXUS3.sessions = stored.entries
    else
        NEXUS3.sessions = {}
    end
    for _, session in ipairs(NEXUS3.sessions) do
        if session.status == "active" then
            session.status = "interrupted"
            session.endedAt = NEXUS3.n3Timestamp()
            if tonumber(session.startedEpoch) then
                session.durationSeconds = math.max(tonumber(session.durationSeconds) or 0, os.time() - tonumber(session.startedEpoch))
            end
        end
    end
end

NEXUS3.n3PersistSessionHistory = function()
    if not NEXUS3.n3EnsureDirectory("NEXUS") then
        return false
    end
    while #NEXUS3.sessions > 80 do
        table.remove(NEXUS3.sessions, 1)
    end
    return NEXUS3.n3WriteJson(NEXUS3.n3SessionPath(), {
        schema = 1,
        entries = NEXUS3.sessions,
        updatedAt = NEXUS3.n3Timestamp(),
    })
end

NEXUS3.n3BeginSession = function()
    NEXUS3.n3ReadSessionHistory()
    local session = {
        id = HttpService:GenerateGUID(false),
        placeId = game.PlaceId,
        placeName = game.Name,
        jobId = game.JobId,
        startedAt = NEXUS3.n3Timestamp(),
        startedEpoch = os.time(),
        endedAt = nil,
        durationSeconds = 0,
        status = "active",
        fpsAtStart = Runtime.fps or 0,
        mobile = UserInputService.TouchEnabled,
    }
    table.insert(NEXUS3.sessions, session)
    NEXUS3.activeSession = session
    NEXUS3.n3PersistSessionHistory()
    return session
end

NEXUS3.n3UpdateActiveSession = function(status)
    local session = NEXUS3.activeSession
    if not session then
        return false
    end
    session.durationSeconds = math.max(0, os.time() - session.startedEpoch)
    session.lastUpdatedAt = NEXUS3.n3Timestamp()
    if status then
        session.status = status
        session.endedAt = NEXUS3.n3Timestamp()
    end
    return NEXUS3.n3PersistSessionHistory()
end

NEXUS3.n3CloseSession = function()
    if NEXUS3.activeSession then
        NEXUS3.n3UpdateActiveSession("closed")
        NEXUS3.activeSession = nil
    end
end

NEXUS3.n3StartSessionPersistence = function()
    task.spawn(function()
        while Runtime.alive and NEXUS3.activeSession do
            task.wait(NEXUS3.sessionPersistInterval)
            if Runtime.alive and NEXUS3.activeSession then
                NEXUS3.n3UpdateActiveSession(nil)
            end
        end
    end)
end

NEXUS3.n3SavePlaceProfile = function()
    local directoryOk, directoryError = NEXUS3.n3EnsureDirectory("NEXUS")
    if not directoryOk then
        return false, directoryError
    end
    local placeOk, placeError = NEXUS3.n3EnsureDirectory(NEXUS3.n3PlaceFolder())
    if not placeOk then
        return false, placeError
    end
    local snapshot = snapshotConfig()
    snapshot.placeId = game.PlaceId
    snapshot.placeName = game.Name
    snapshot.savedAt = NEXUS3.n3Timestamp()
    return NEXUS3.n3WriteJson(NEXUS3.n3PlaceConfigPath(), snapshot)
end

NEXUS3.n3LoadPlaceProfile = function()
    local snapshot, err = NEXUS3.n3ReadJson(NEXUS3.n3PlaceConfigPath())
    if not snapshot then
        return false, err or "No existe configuración para esta experiencia."
    end
    if snapshot.placeId and tonumber(snapshot.placeId) ~= game.PlaceId then
        return false, "El archivo pertenece a otra experiencia."
    end
    local ok, reason = applyConfigSnapshot(snapshot)
    if not ok then
        return false, reason
    end
    return true, snapshot.placeName or game.Name
end

NEXUS3.n3BackupCurrentConfig = function()
    if not NEXUS3.n3EnsureDirectory("NEXUS") then
        return false, "No se pudo preparar la carpeta NEXUS."
    end
    if not NEXUS3.n3EnsureDirectory(NEXUS3.n3BackupFolder()) then
        return false, "No se pudo preparar la carpeta de respaldos."
    end
    local snapshot = snapshotConfig()
    snapshot.backupCreatedAt = NEXUS3.n3Timestamp()
    snapshot.placeId = game.PlaceId
    local path = NEXUS3.n3BackupPath()
    local ok, err = NEXUS3.n3WriteJson(path, snapshot)
    return ok, ok and path or err
end

NEXUS3.n3ListBackups = function()
    local files = {}
    if type(listfiles) ~= "function" then
        return files
    end
    local ok, results = pcall(listfiles, NEXUS3.n3BackupFolder())
    if not ok or type(results) ~= "table" then
        return files
    end
    for _, filePath in ipairs(results) do
        if NEXUS3.n3Text(filePath):match("%.json$") then
            table.insert(files, filePath)
        end
    end
    table.sort(files, function(a, b)
        return a > b
    end)
    return files
end

NEXUS3.n3RestoreBackup = function(filePath)
    if type(filePath) ~= "string" or not filePath:match("^NEXUS/Backups/[%w_%-]+%.json$") then
        return false, "Ruta de respaldo no válida."
    end
    local backup, err = NEXUS3.n3ReadJson(filePath)
    if not backup then
        return false, err
    end
    if type(backup.settings) ~= "table" and (backup.accent ~= nil or backup.fov ~= nil or backup.notifications ~= nil) then
        backup = {settings = backup}
    end
    local valid, validationError = pcall(function()
        assert(type(backup.settings) == "table", "Falta el objeto settings.")
        assert(type(backup.schema or 1) == "number", "Versión de esquema incorrecta.")
    end)
    if not valid then
        return false, validationError
    end
    local applied, applyError = applyConfigSnapshot(backup)
    if not applied then
        return false, applyError
    end
    return true
end

NEXUS3.n3GetCurrentSettingsSnapshot = function()
    return {
        product = APP_NAME,
        version = NEXUS3.version,
        schema = 3,
        createdAt = NEXUS3.n3Timestamp(),
        place = {
            id = game.PlaceId,
            name = game.Name,
        },
        settings = NEXUS3.n3Copy(Config),
        layout = NEXUS3.n3Copy(Config.workspaceLayouts or {}),
    }
end

NEXUS3.n3ExportCurrentSettings = function()
    return NEXUS3.n3Encode(NEXUS3.n3GetCurrentSettingsSnapshot())
end

NEXUS3.n3ImportSettings = function(encoded, applyImmediately)
    local data, err = NEXUS3.n3SafeDecode(encoded)
    if not data then
        return false, err
    end
    if data.product ~= APP_NAME or type(data.settings) ~= "table" then
        return false, "El archivo no es un paquete de configuración NEXUS válido."
    end
    local snapshot = {settings = data.settings}
    if applyImmediately then
        return applyConfigSnapshot(snapshot)
    end
    local safeName = "NEXUS/Imported_" .. tostring(os.time()) .. ".json"
    if not NEXUS3.n3EnsureDirectory("NEXUS") then
        return false, "No se pudo crear la carpeta NEXUS."
    end
    return NEXUS3.n3WriteJson(safeName, data)
end

NEXUS3.n3SetSafeMode = function(enabled)
    NEXUS3.safeMode = enabled == true
    Config.safeMode = NEXUS3.safeMode
    local path = "NEXUS/safe_mode.json"
    if NEXUS3.n3EnsureDirectory("NEXUS") then
        NEXUS3.n3WriteJson(path, {
            enabled = NEXUS3.safeMode,
            updatedAt = NEXUS3.n3Timestamp(),
        })
    end
    if NEXUS3.safeMode then
        for _, module in ipairs(listModules()) do
            if module.category == "Visuals" and module.available and module.enabled then
                setModuleEnabled(module.id, false)
            end
        end
        notify("Safe Mode", "Los módulos visuales opcionales se han pausado.", 3)
    else
        notify("Safe Mode", "Modo seguro desactivado. Activa manualmente los módulos que necesites.", 3)
    end
    NEXUS3.n3PushLog("INFO", "Safe Mode", tostring(NEXUS3.safeMode))
    return true
end

NEXUS3.n3LoadSafeModeFlag = function()
    local saved = NEXUS3.n3ReadJson("NEXUS/safe_mode.json")
    if type(saved) == "table" and saved.enabled == true then
        NEXUS3.safeMode = true
        Config.safeMode = true
    end
end

NEXUS3.n3SetLanguage = function(language)
    if language ~= "es" and language ~= "en" then
        return false, "Idioma no compatible."
    end
    NEXUS3.currentLanguage = language
    Config.language = language
    for _, entry in ipairs(NEXUS3.localizedObjects) do
        if entry.object and entry.object.Parent then
            entry.object.Text = entry.translate(language)
        end
    end
    return true
end

local NEXUS3_TEXT = {
    es = {
        dashboard = "Panel de control",
        console = "Consola de desarrollo",
        commandCenter = "Centro de comandos",
        notifications = "Notificaciones",
        performance = "Rendimiento",
        workspace = "Espacio de trabajo",
        sessions = "Sesiones",
        recovery = "Recuperación",
        appearance = "Apariencia",
        language = "Idioma",
        search = "Buscar herramientas...",
        favorites = "Favoritos",
        allCommands = "Todos los comandos",
        save = "Guardar",
        load = "Cargar",
        export = "Exportar",
        import = "Importar",
        clear = "Limpiar",
        refresh = "Actualizar",
        close = "Cerrar",
        open = "Abrir",
        safeMode = "Modo seguro",
        fps = "FPS",
        ping = "Ping",
        memory = "Memoria",
        uptime = "Tiempo activo",
        health = "Salud",
        position = "Posición",
        noResults = "No se encontraron resultados.",
        noNotifications = "No hay notificaciones todavía.",
        noSessions = "No hay sesiones guardadas.",
        noFavorites = "Todavía no hay favoritos.",
        layoutSaved = "Distribución guardada.",
        layoutRestored = "Distribución restaurada.",
        profileByPlace = "Perfil de esta experiencia",
        backupCreated = "Respaldo creado correctamente.",
        backupRestored = "Respaldo restaurado correctamente.",
        safeEnabled = "Modo seguro activado.",
        safeDisabled = "Modo seguro desactivado.",
        performanceUnavailable = "Dato no disponible en este entorno.",
        themeApplied = "Tema aplicado.",
        languageChanged = "Idioma actualizado.",
        commandRun = "Comando ejecutado.",
        commandFailed = "No se pudo ejecutar el comando.",
        profileMissing = "No existe un perfil para esta experiencia.",
        sessionCurrent = "Sesión actual",
        sessionHistory = "Historial de sesiones",
        workspaceWindows = "Ventanas disponibles",
        workspaceDescription = "Abre, mueve, cambia el tamaño y guarda tus paneles.",
    },
    en = {
        dashboard = "Dashboard",
        console = "Developer Console",
        commandCenter = "Command Center",
        notifications = "Notifications",
        performance = "Performance",
        workspace = "Workspace",
        sessions = "Sessions",
        recovery = "Recovery",
        appearance = "Appearance",
        language = "Language",
        search = "Search tools...",
        favorites = "Favorites",
        allCommands = "All commands",
        save = "Save",
        load = "Load",
        export = "Export",
        import = "Import",
        clear = "Clear",
        refresh = "Refresh",
        close = "Close",
        open = "Open",
        safeMode = "Safe mode",
        fps = "FPS",
        ping = "Ping",
        memory = "Memory",
        uptime = "Uptime",
        health = "Health",
        position = "Position",
        noResults = "No matching results.",
        noNotifications = "No notifications yet.",
        noSessions = "No saved sessions.",
        noFavorites = "No favorites yet.",
        layoutSaved = "Workspace layout saved.",
        layoutRestored = "Workspace layout restored.",
        profileByPlace = "Profile for this experience",
        backupCreated = "Backup created successfully.",
        backupRestored = "Backup restored successfully.",
        safeEnabled = "Safe mode enabled.",
        safeDisabled = "Safe mode disabled.",
        performanceUnavailable = "Data unavailable in this environment.",
        themeApplied = "Theme applied.",
        languageChanged = "Language updated.",
        commandRun = "Command completed.",
        commandFailed = "Command could not run.",
        profileMissing = "No profile exists for this experience.",
        sessionCurrent = "Current session",
        sessionHistory = "Session history",
        workspaceWindows = "Available windows",
        workspaceDescription = "Open, move, resize and save your panels.",
    },
}

NEXUS3.n3L = function(key)
    local language = NEXUS3_TEXT[NEXUS3.currentLanguage] or NEXUS3_TEXT.es
    return language[key] or NEXUS3_TEXT.es[key] or key
end

NEXUS3.n3LocalizedLabel = function(parent, key, size, color, font)
    local object = label(parent, NEXUS3.n3L(key), size, color, font)
    table.insert(NEXUS3.localizedObjects, {
        object = object,
        translate = function(language)
            local dictionary = NEXUS3_TEXT[language] or NEXUS3_TEXT.es
            return dictionary[key] or NEXUS3_TEXT.es[key] or key
        end,
    })
    return object
end

NEXUS3.n3LocalizedButton = function(parent, key, callback, dimensions)
    local object = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        Size = dimensions or UDim2.new(1, 0, 0, 35),
        Text = NEXUS3.n3L(key),
        TextColor3 = COLORS.text,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
    }, parent)
    corner(object, 8)
    table.insert(NEXUS3.localizedObjects, {
        object = object,
        translate = function(language)
            local dictionary = NEXUS3_TEXT[language] or NEXUS3_TEXT.es
            return dictionary[key] or NEXUS3_TEXT.es[key] or key
        end,
    })
    track(object.MouseButton1Click:Connect(function()
        if callback then
            NEXUS3.n3SafeCall("LocalizedButton/" .. key, callback)
        end
    end))
    return object
end

NEXUS3.n3CreatePage = function(name, titleKey, description)
    local page = createPage(name)
    local heading = section(page, NEXUS3.n3L(titleKey), description)
    local titleObject = heading:FindFirstChildWhichIsA("TextLabel")
    if titleObject then
        table.insert(NEXUS3.localizedObjects, {
            object = titleObject,
            translate = function(language)
                local dictionary = NEXUS3_TEXT[language] or NEXUS3_TEXT.es
                return dictionary[titleKey] or NEXUS3_TEXT.es[titleKey] or titleKey
            end,
        })
    end
    return page
end

NEXUS3.n3AddValueCard = function(parent, title, value, iconText)
    local item = card(parent, 69)
    local icon = label(item, iconText or "•", 13, getAccent(), Enum.Font.GothamSemibold)
    icon.Size = UDim2.fromOffset(22, 25)
    local titleLabel = label(item, title, 9, COLORS.muted, Enum.Font.GothamMedium)
    titleLabel.Position = UDim2.fromOffset(30, 3)
    titleLabel.Size = UDim2.new(1, -34, 0, 17)
    local valueLabel = label(item, value or "--", 15, COLORS.text, Enum.Font.GothamSemibold)
    valueLabel.Position = UDim2.fromOffset(30, 22)
    valueLabel.Size = UDim2.new(1, -34, 0, 27)
    return {
        frame = item,
        title = titleLabel,
        value = valueLabel,
    }
end

NEXUS3.n3AddSectionDivider = function(parent, textValue)
    local wrapper = create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 24),
    }, parent)
    local textLabel = label(wrapper, textValue, 9, COLORS.muted, Enum.Font.GothamSemibold)
    textLabel.Size = UDim2.new(1, 0, 1, 0)
    local line = create("Frame", {
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.new(0.55, 0, 0, 1),
    }, wrapper)
    return wrapper
end

NEXUS3.n3CreateActionRow = function(parent, title, detail, actionText, callback)
    local row = create("Frame", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 56),
    }, parent)
    corner(row, 8)
    local titleLabel = label(row, title, 10, COLORS.text, Enum.Font.GothamMedium)
    titleLabel.Position = UDim2.fromOffset(11, 6)
    titleLabel.Size = UDim2.new(1, -112, 0, 18)
    local detailLabel = label(row, detail or "", 8, COLORS.muted)
    detailLabel.Position = UDim2.fromOffset(11, 27)
    detailLabel.Size = UDim2.new(1, -112, 0, 17)
    local action = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(88, 30),
        Text = actionText or NEXUS3.n3L("open"),
        TextColor3 = COLORS.text,
        TextSize = 9,
        Font = Enum.Font.GothamMedium,
    }, row)
    corner(action, 7)
    track(action.MouseButton1Click:Connect(function()
        NEXUS3.n3SafeCall("ActionRow/" .. title, callback or function() end)
    end))
    return row
end

NEXUS3.n3CreateScroll = function(parent, height)
    local scroll = create("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, height or 220),
        CanvasSize = UDim2.new(),
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = getAccent(),
    }, parent)
    local layout = create("UIListLayout", {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, scroll)
    track(layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 10)
    end))
    return scroll, layout
end

NEXUS3.n3ClearGuiList = function(holder, preserveLayouts)
    for _, child in ipairs(holder:GetChildren()) do
        if child:IsA("GuiObject") then
            child:Destroy()
        elseif not preserveLayouts and child:IsA("UIListLayout") then
            child:Destroy()
        end
    end
end

NEXUS3.n3ScrollToTop = function(scroll)
    scroll.CanvasPosition = Vector2.new(0, 0)
end

NEXUS3.n3BuildMetricGrid = function(parent, columns)
    local holder = create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 150),
    }, parent)
    local grid = create("UIGridLayout", {
        CellPadding = UDim2.fromOffset(8, 8),
        CellSize = UDim2.new(1 / (columns or 2), -8, 0, 69),
        FillDirectionMaxCells = columns or 2,
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, holder)
    track(grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        holder.Size = UDim2.new(1, 0, 0, grid.AbsoluteContentSize.Y)
    end))
    return holder
end

NEXUS3.n3GetSessionUptime = function()
    return math.max(0, os.clock() - NEXUS3.startedClock)
end

NEXUS3.n3CurrentStats = function()
    local playerState = NEXUS3.n3GetPlayerState()
    return {
        fps = Runtime.fps or 0,
        ping = NEXUS3.n3GetPing(),
        memory = NEXUS3.n3GetMemory(),
        uptime = NEXUS3.n3GetSessionUptime(),
        health = playerState.health,
        maxHealth = playerState.maxHealth,
        moveSpeed = playerState.moveSpeed,
        position = playerState.position,
    }
end

NEXUS3.n3AppendSample = function()
    local now = os.clock()
    if now - NEXUS3.lastSample < NEXUS3.sampleInterval then
        return false
    end
    NEXUS3.lastSample = now
    local current = NEXUS3.n3CurrentStats()
    local sample = {
        timestamp = os.time(),
        fps = current.fps,
        ping = current.ping,
        memory = current.memory,
        uptime = current.uptime,
    }
    table.insert(NEXUS3.samples, sample)
    while #NEXUS3.samples > NEXUS3.maxSamples do
        table.remove(NEXUS3.samples, 1)
    end
    return true
end

NEXUS3.n3SeriesAverage = function(key)
    local total = 0
    local count = 0
    for _, sample in ipairs(NEXUS3.samples) do
        local value = sample[key]
        if isFiniteNumber(value) then
            total += value
            count += 1
        end
    end
    if count == 0 then
        return nil
    end
    return total / count
end

NEXUS3.n3SeriesMinimum = function(key)
    local minimum = nil
    for _, sample in ipairs(NEXUS3.samples) do
        local value = sample[key]
        if isFiniteNumber(value) then
            minimum = minimum and math.min(minimum, value) or value
        end
    end
    return minimum
end

NEXUS3.n3SeriesMaximum = function(key)
    local maximum = nil
    for _, sample in ipairs(NEXUS3.samples) do
        local value = sample[key]
        if isFiniteNumber(value) then
            maximum = maximum and math.max(maximum, value) or value
        end
    end
    return maximum
end

NEXUS3.n3PushNotification = function(title, message, level, duration)
    local item = {
        id = HttpService:GenerateGUID(false),
        title = NEXUS3.n3Text(title, "NEXUS"),
        message = NEXUS3.n3Text(message),
        level = level or "INFO",
        createdAt = NEXUS3.n3Timestamp(),
        timestamp = os.time(),
        read = false,
        duration = duration or 3,
    }
    table.insert(NEXUS3.notifications, 1, item)
    while #NEXUS3.notifications > NEXUS3.maxNotifications do
        table.remove(NEXUS3.notifications)
    end
    return item
end

NEXUS3.n3OriginalNotify = notify
notify = function(title, message, duration)
    NEXUS3.n3PushNotification(title, message, NEXUS3.n3NotificationLevelFromTitle(title), duration)
    if NEXUS3.refreshNotifications then
        task.defer(NEXUS3.refreshNotifications)
    end
    return NEXUS3.n3OriginalNotify(title, message, duration)
end

NEXUS3.n3MarkNotificationRead = function(notificationId)
    for _, item in ipairs(NEXUS3.notifications) do
        if item.id == notificationId then
            item.read = true
            return true
        end
    end
    return false
end

NEXUS3.n3UnreadNotifications = function()
    local count = 0
    for _, item in ipairs(NEXUS3.notifications) do
        if not item.read then
            count += 1
        end
    end
    return count
end

NEXUS3.n3ClearNotifications = function(filterLevel)
    if not filterLevel or filterLevel == "ALL" then
        table.clear(NEXUS3.notifications)
        return
    end
    for index = #NEXUS3.notifications, 1, -1 do
        if NEXUS3.notifications[index].level == filterLevel then
            table.remove(NEXUS3.notifications, index)
        end
    end
end

NEXUS3.n3NotificationLevelFromTitle = function(title)
    local normalized = string.lower(NEXUS3.n3Text(title))
    if normalized:find("error", 1, true) or normalized:find("fall", 1, true) then
        return "ERROR"
    end
    if normalized:find("warn", 1, true) or normalized:find("aviso", 1, true) then
        return "WARNING"
    end
    return "INFO"
end

NEXUS3.n3RefreshNotificationCenter = function(holder, filter)
    NEXUS3.n3ClearGuiList(holder, true)
    local count = 0
    for _, item in ipairs(NEXUS3.notifications) do
        if filter == "ALL" or item.level == filter then
            count += 1
            local row = create("TextButton", {
                AutoButtonColor = false,
                BackgroundColor3 = item.read and COLORS.panel2 or COLORS.panel3,
                BorderSizePixel = 0,
                Size = UDim2.new(1, -4, 0, 62),
                Text = "",
            }, holder)
            corner(row, 8)
            local marker = create("Frame", {
                BackgroundColor3 = item.level == "ERROR" and COLORS.danger or item.level == "WARNING" and COLORS.warning or getAccent(),
                BorderSizePixel = 0,
                Position = UDim2.fromOffset(0, 10),
                Size = UDim2.new(0, 3, 1, -20),
            }, row)
            corner(marker, 3)
            local head = label(row, item.title, 10, COLORS.text, Enum.Font.GothamSemibold)
            head.Position = UDim2.fromOffset(11, 6)
            head.Size = UDim2.new(1, -20, 0, 17)
            local body = label(row, item.message, 8, COLORS.muted)
            body.Position = UDim2.fromOffset(11, 25)
            body.Size = UDim2.new(1, -20, 0, 22)
            body.TextWrapped = true
            local stamp = label(row, item.createdAt .. "  ·  " .. item.level, 7, COLORS.muted)
            stamp.Position = UDim2.new(0, 11, 1, -16)
            stamp.Size = UDim2.new(1, -20, 0, 12)
            track(row.MouseButton1Click:Connect(function()
                NEXUS3.n3MarkNotificationRead(item.id)
                row.BackgroundColor3 = COLORS.panel2
            end))
        end
    end
    if count == 0 then
        local empty = label(holder, NEXUS3.n3L("noNotifications"), 9, COLORS.muted)
        empty.Size = UDim2.new(1, 0, 0, 30)
    end
end

NEXUS3.n3GetFavorites = function()
    if type(Config.favorites) ~= "table" then
        Config.favorites = {}
    end
    return Config.favorites
end

NEXUS3.n3PersistFavorites = function()
    if not NEXUS3.n3EnsureDirectory("NEXUS") then
        return false
    end
    return NEXUS3.n3WriteJson("NEXUS/favorites.json", {
        favorites = NEXUS3.n3GetFavorites(),
        updatedAt = NEXUS3.n3Timestamp(),
    })
end

NEXUS3.n3LoadFavorites = function()
    local stored = NEXUS3.n3ReadJson("NEXUS/favorites.json")
    if type(stored) == "table" and type(stored.favorites) == "table" then
        Config.favorites = stored.favorites
    end
end

NEXUS3.n3IsFavorite = function(commandName)
    return NEXUS3.n3ArrayContains(NEXUS3.n3GetFavorites(), commandName)
end

NEXUS3.n3ToggleFavorite = function(commandName)
    local favorites = NEXUS3.n3GetFavorites()
    local selected
    if NEXUS3.n3IsFavorite(commandName) then
        NEXUS3.n3ArrayRemove(favorites, commandName)
        selected = false
    else
        table.insert(favorites, commandName)
        selected = true
    end
    NEXUS3.n3PersistFavorites()
    return selected
end

NEXUS3.n3FindCommand = function(commandName)
    for _, command in ipairs(NEXUS2.commands) do
        if command.name == commandName then
            return command
        end
    end
    return nil
end

NEXUS3.n3RunCommand = function(command)
    if not command then
        return false, "Comando no encontrado."
    end
    if type(command.action) ~= "function" then
        return false, "El comando no tiene una acción válida."
    end
    local ok, err = NEXUS3.n3SafeCall("Command/" .. command.name, command.action)
    if not ok then
        return false, err
    end
    NEXUS3.n3PushLog("INFO", "Command Center", command.name)
    return true
end

NEXUS3.n3RenderCommandResults = function(holder, query, favoritesOnly)
    NEXUS3.n3ClearGuiList(holder, true)
    local normalized = normalizeSearch(query or "")
    local rendered = 0
    for _, command in ipairs(NEXUS2.commands) do
        local isFav = NEXUS3.n3IsFavorite(command.name)
        local searchable = command.name .. " " .. command.category .. " " .. command.description .. " " .. table.concat(command.keywords or {}, " ")
        local matches = normalized == "" or containsText(normalizeSearch(searchable), normalized)
        local include = matches and (not favoritesOnly or isFav)
        if include then
            rendered += 1
            local row = create("Frame", {
                BackgroundColor3 = COLORS.panel2,
                BorderSizePixel = 0,
                Size = UDim2.new(1, -4, 0, 55),
            }, holder)
            corner(row, 8)
            local title = label(row, command.name, 9, COLORS.text, Enum.Font.GothamSemibold)
            title.Position = UDim2.fromOffset(10, 5)
            title.Size = UDim2.new(1, -110, 0, 17)
            local description = label(row, command.description or command.category, 7, COLORS.muted)
            description.Position = UDim2.fromOffset(10, 25)
            description.Size = UDim2.new(1, -110, 0, 16)
            local favorite = create("TextButton", {
                AutoButtonColor = false,
                BackgroundColor3 = COLORS.panel3,
                BorderSizePixel = 0,
                Position = UDim2.new(1, -82, 0.5, -14),
                Size = UDim2.fromOffset(30, 28),
                Text = isFav and "★" or "☆",
                TextColor3 = isFav and getAccent() or COLORS.muted,
                TextSize = 15,
                Font = Enum.Font.Gotham,
            }, row)
            corner(favorite, 7)
            local run = create("TextButton", {
                AutoButtonColor = false,
                BackgroundColor3 = getAccent(),
                BorderSizePixel = 0,
                Position = UDim2.new(1, -46, 0.5, -14),
                Size = UDim2.fromOffset(38, 28),
                Text = "Run",
                TextColor3 = Color3.new(1, 1, 1),
                TextSize = 8,
                Font = Enum.Font.GothamSemibold,
            }, row)
            corner(run, 7)
            track(favorite.MouseButton1Click:Connect(function()
                local newState = NEXUS3.n3ToggleFavorite(command.name)
                favorite.Text = newState and "★" or "☆"
                favorite.TextColor3 = newState and getAccent() or COLORS.muted
                if favoritesOnly and not newState then
                    row:Destroy()
                end
            end))
            track(run.MouseButton1Click:Connect(function()
                local ok, err = NEXUS3.n3RunCommand(command)
                notify("Command Center", ok and NEXUS3.n3L("commandRun") or NEXUS3.n3L("commandFailed") .. " " .. NEXUS3.n3Text(err), 3)
            end))
        end
    end
    if rendered == 0 then
        local empty = label(holder, normalized == "" and NEXUS3.n3L("noFavorites") or NEXUS3.n3L("noResults"), 9, COLORS.muted)
        empty.Size = UDim2.new(1, 0, 0, 28)
    end
end

NEXUS3.n3BuildCommandCenter = function()
    local page = NEXUS3.n3CreatePage("Command Center", "commandCenter", "Busca funciones, fija favoritos y ejecuta herramientas permitidas.")
    local searchBox = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = NEXUS3.n3L("search"),
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 38),
    }, page)
    corner(searchBox, 8)
    padding(searchBox, 10, 10, 0, 0)
    local filters = create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 32),
    }, page)
    local allFilter = button(filters, NEXUS3.n3L("allCommands"), nil, 29)
    allFilter.Size = UDim2.new(0.5, -4, 1, 0)
    allFilter.Position = UDim2.new(0, 0, 0, 0)
    local favoritesFilter = button(filters, NEXUS3.n3L("favorites"), nil, 29)
    favoritesFilter.Size = UDim2.new(0.5, -4, 1, 0)
    favoritesFilter.Position = UDim2.new(0.5, 4, 0, 0)
    local results, resultsLayout = NEXUS3.n3CreateScroll(page, 240)
    local favoritesOnly = false
    local function refresh()
        NEXUS3.n3RenderCommandResults(results, searchBox.Text, favoritesOnly)
    end
    track(searchBox:GetPropertyChangedSignal("Text"):Connect(refresh))
    track(allFilter.MouseButton1Click:Connect(function()
        favoritesOnly = false
        allFilter.BackgroundColor3 = getAccent()
        favoritesFilter.BackgroundColor3 = COLORS.panel2
        refresh()
    end))
    track(favoritesFilter.MouseButton1Click:Connect(function()
        favoritesOnly = true
        favoritesFilter.BackgroundColor3 = getAccent()
        allFilter.BackgroundColor3 = COLORS.panel2
        refresh()
    end))
    allFilter.BackgroundColor3 = getAccent()
    NEXUS3.refreshCommands = refresh
    addAction(page, "Exportar favoritos", "Copia los comandos favoritos como JSON.", "Exportar", function()
        local encoded = NEXUS3.n3Encode(NEXUS3.n3GetFavorites())
        if encoded and type(setclipboard) == "function" then
            pcall(setclipboard, encoded)
            notify("Favorites", "Favoritos copiados.")
        else
            notify("Favorites", "No se pudo acceder al portapapeles.")
        end
    end)
    refresh()
    return page
end

NEXUS3.n3BuildNotificationPage = function()
    local page = NEXUS3.n3CreatePage("Notification Center", "notifications", "Historial local de alertas y eventos.")
    local filterHolder = create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 0, 31),
    }, page)
    local filterScroll = create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 5),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, filterHolder)
    local list, listLayout = NEXUS3.n3CreateScroll(page, 235)
    local selectedFilter = "ALL"
    local filterNames = {"ALL", "INFO", "WARNING", "ERROR"}
    for _, filterName in ipairs(filterNames) do
        local filterButton = create("TextButton", {
            AutoButtonColor = false,
            BackgroundColor3 = filterName == selectedFilter and getAccent() or COLORS.panel2,
            BorderSizePixel = 0,
            Size = UDim2.fromOffset(57, 29),
            Text = filterName,
            TextColor3 = COLORS.text,
            TextSize = 8,
            Font = Enum.Font.GothamSemibold,
        }, filterHolder)
        corner(filterButton, 7)
        track(filterButton.MouseButton1Click:Connect(function()
            selectedFilter = filterName
            for _, sibling in ipairs(filterHolder:GetChildren()) do
                if sibling:IsA("TextButton") then
                    sibling.BackgroundColor3 = sibling == filterButton and getAccent() or COLORS.panel2
                end
            end
            NEXUS3.n3RefreshNotificationCenter(list, selectedFilter)
        end))
    end
    addAction(page, "Marcar todo como leído", "Actualiza el estado de todas las notificaciones.", "Marcar", function()
        for _, item in ipairs(NEXUS3.notifications) do
            item.read = true
        end
        NEXUS3.n3RefreshNotificationCenter(list, selectedFilter)
    end)
    addAction(page, "Limpiar historial", "Elimina las notificaciones de esta sesión.", "Limpiar", function()
        NEXUS3.n3ClearNotifications("ALL")
        NEXUS3.n3RefreshNotificationCenter(list, selectedFilter)
    end)
    NEXUS3.n3RefreshNotificationCenter(list, selectedFilter)
    NEXUS3.refreshNotifications = function()
        NEXUS3.n3RefreshNotificationCenter(list, selectedFilter)
    end
    return page
end

NEXUS3.n3CreateGraph = function(parent, titleText, key, suffix, maxValue)
    local graphCard = card(parent, 112)
    local title = label(graphCard, titleText, 9, COLORS.muted, Enum.Font.GothamSemibold)
    title.Size = UDim2.new(1, 0, 0, 15)
    local currentValue = label(graphCard, "--", 11, COLORS.text, Enum.Font.GothamSemibold)
    currentValue.Position = UDim2.new(1, -70, 0, 0)
    currentValue.Size = UDim2.fromOffset(70, 16)
    currentValue.TextXAlignment = Enum.TextXAlignment.Right
    local barsHolder = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 25),
        Size = UDim2.new(1, 0, 0, 68),
    }, graphCard)
    local bars = {}
    for index = 1, 30 do
        local bar = create("Frame", {
            BackgroundColor3 = getAccent(),
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new((index - 1) / 29, 0, 1, 0),
            Size = UDim2.new(1 / 38, 0, 0, 2),
        }, barsHolder)
        corner(bar, 2)
        bars[index] = bar
    end
    local function update(values)
        local available = {}
        for _, sample in ipairs(values) do
            local value = sample[key]
            if isFiniteNumber(value) then
                table.insert(available, value)
            end
        end
        local current = available[#available]
        currentValue.Text = current and (string.format("%.0f", current) .. (suffix or "")) or "--"
        local ceiling = maxValue or math.max(1, NEXUS3.n3SeriesMaximum(key) or 1)
        for index, bar in ipairs(bars) do
            local value = available[math.max(1, #available - #bars + index)] or 0
            local ratio = math.clamp(value / ceiling, 0.025, 1)
            bar.Size = UDim2.new(1 / 38, 0, 0, math.max(2, 64 * ratio))
            bar.BackgroundColor3 = getAccent()
        end
    end
    return {
        card = graphCard,
        update = update,
        value = currentValue,
        bars = bars,
    }
end

NEXUS3.n3BuildPerformancePage = function()
    local page = NEXUS3.n3CreatePage("Performance Monitor", "performance", "Métricas disponibles en el cliente. Algunas dependen de Roblox y del executor.")
    local grid = NEXUS3.n3BuildMetricGrid(page, 2)
    local fpsMetric = NEXUS3.n3AddValueCard(grid, "FPS", "--", "◷")
    local pingMetric = NEXUS3.n3AddValueCard(grid, "PING", "--", "⇄")
    local memoryMetric = NEXUS3.n3AddValueCard(grid, "MEMORY", "--", "▤")
    local uptimeMetric = NEXUS3.n3AddValueCard(grid, "UPTIME", "--", "◴")
    local averageCard = card(page, 60)
    local averageLabel = label(averageCard, "AVERAGES", 8, COLORS.muted, Enum.Font.GothamSemibold)
    averageLabel.Size = UDim2.new(1, 0, 0, 14)
    local averageValue = label(averageCard, "FPS avg: --     Ping avg: --", 9, COLORS.text)
    averageValue.Position = UDim2.fromOffset(0, 22)
    averageValue.Size = UDim2.new(1, 0, 0, 20)
    local fpsGraph = NEXUS3.n3CreateGraph(page, "FPS HISTORY", "fps", " FPS", 120)
    local pingGraph = NEXUS3.n3CreateGraph(page, "PING HISTORY", "ping", " ms", 250)
    local memoryGraph = NEXUS3.n3CreateGraph(page, "MEMORY HISTORY", "memory", " MB", 1500)
    local playerCard = card(page, 76)
    local playerTitle = label(playerCard, "PLAYER STATE", 8, COLORS.muted, Enum.Font.GothamSemibold)
    playerTitle.Size = UDim2.new(1, 0, 0, 15)
    local playerStateLabel = label(playerCard, "Health: --  |  Speed: --", 9, COLORS.text)
    playerStateLabel.Position = UDim2.fromOffset(0, 22)
    playerStateLabel.Size = UDim2.new(1, 0, 0, 18)
    local coordinates = label(playerCard, "Position: --", 8, COLORS.muted)
    coordinates.Position = UDim2.fromOffset(0, 43)
    coordinates.Size = UDim2.new(1, 0, 0, 17)
    local function refresh()
        local current = NEXUS3.n3CurrentStats()
        fpsMetric.value.Text = tostring(current.fps)
        pingMetric.value.Text = current.ping and (tostring(math.floor(current.ping + 0.5)) .. " ms") or "--"
        memoryMetric.value.Text = current.memory and (string.format("%.0f MB", current.memory)) or "--"
        uptimeMetric.value.Text = NEXUS3.n3FormatDuration(current.uptime)
        local averageFps = NEXUS3.n3SeriesAverage("fps")
        local averagePing = NEXUS3.n3SeriesAverage("ping")
        averageValue.Text = "FPS avg: " .. (averageFps and string.format("%.1f", averageFps) or "--") .. "     Ping avg: " .. (averagePing and string.format("%.0f ms", averagePing) or "--")
        fpsGraph.update(NEXUS3.samples)
        pingGraph.update(NEXUS3.samples)
        memoryGraph.update(NEXUS3.samples)
        local state = NEXUS3.n3GetPlayerState()
        playerStateLabel.Text = "Health: " .. (state.health and string.format("%.0f / %.0f", state.health, state.maxHealth) or "--") .. "  |  Speed: " .. (state.moveSpeed and string.format("%.1f", state.moveSpeed) or "--")
        if state.position then
            coordinates.Text = string.format("Position: %.1f, %.1f, %.1f", state.position.X, state.position.Y, state.position.Z)
        else
            coordinates.Text = "Position: --"
        end
    end
    addAction(page, "Actualizar métricas", "Solicita una actualización de los valores actuales.", "Actualizar", refresh)
    addAction(page, "Limpiar muestras", "Borra el historial gráfico de esta sesión.", "Limpiar", function()
        table.clear(NEXUS3.samples)
        refresh()
    end)
    refresh()
    NEXUS3.refreshPerformance = refresh
    return page
end

NEXUS3.n3BuildDashboardPage = function()
    local page = NEXUS3.n3CreatePage("NEXUS Dashboard", "dashboard", "Resumen de estado y accesos a tus herramientas.")
    local hero = card(page, 78)
    local brand = label(hero, "NEXUS  /  CONTROL SUITE", 14, COLORS.text, Enum.Font.GothamBold)
    brand.Size = UDim2.new(1, 0, 0, 23)
    local sub = label(hero, "Version " .. NEXUS3.version .. "   ·   Android-first", 8, COLORS.muted)
    sub.Position = UDim2.fromOffset(0, 28)
    sub.Size = UDim2.new(1, 0, 0, 16)
    local status = label(hero, NEXUS3.safeMode and "SAFE MODE ACTIVE" or "SYSTEM READY", 8, NEXUS3.safeMode and COLORS.warning or COLORS.success, Enum.Font.GothamSemibold)
    status.Position = UDim2.fromOffset(0, 50)
    status.Size = UDim2.new(1, 0, 0, 14)
    local grid = NEXUS3.n3BuildMetricGrid(page, 2)
    local fps = NEXUS3.n3AddValueCard(grid, "FPS", "--", "◷")
    local ping = NEXUS3.n3AddValueCard(grid, "PING", "--", "⇄")
    local uptime = NEXUS3.n3AddValueCard(grid, "SESSION", "--", "◴")
    local unread = NEXUS3.n3AddValueCard(grid, "UNREAD", "0", "●")
    local place = card(page, 62)
    local placeName = label(place, "EXPERIENCE", 8, COLORS.muted, Enum.Font.GothamSemibold)
    placeName.Size = UDim2.new(1, 0, 0, 14)
    local placeInfo = label(place, game.Name .. "  ·  " .. tostring(game.PlaceId), 9, COLORS.text)
    placeInfo.Position = UDim2.fromOffset(0, 22)
    placeInfo.Size = UDim2.new(1, 0, 0, 18)
    local quick = card(page, 155)
    local quickTitle = label(quick, "QUICK ACCESS", 8, COLORS.muted, Enum.Font.GothamSemibold)
    quickTitle.Size = UDim2.new(1, 0, 0, 15)
    local quickActions = {
        {"Command Center", "⌕", "Command Center"},
        {"Performance Monitor", "◷", "Performance Monitor"},
        {"Workspace", "▦", "Workspace"},
        {"Notification Center", "●", "Notification Center"},
    }
    for index, item in ipairs(quickActions) do
        local action = create("TextButton", {
            AutoButtonColor = false,
            BackgroundColor3 = COLORS.panel3,
            BorderSizePixel = 0,
            Position = UDim2.new(((index - 1) % 2) * 0.5, (index - 1) % 2 == 0 and 0 or 4, 0, 24 + math.floor((index - 1) / 2) * 43),
            Size = UDim2.new(0.5, -4, 0, 35),
            Text = item[2] .. "  " .. item[1],
            TextColor3 = COLORS.text,
            TextSize = 8,
            Font = Enum.Font.GothamMedium,
        }, quick)
        corner(action, 7)
        track(action.MouseButton1Click:Connect(function()
            selectTab(item[3])
        end))
    end
    local function refresh()
        local current = NEXUS3.n3CurrentStats()
        fps.value.Text = tostring(current.fps)
        ping.value.Text = current.ping and (tostring(math.floor(current.ping + 0.5)) .. " ms") or "--"
        uptime.value.Text = NEXUS3.n3FormatDuration(current.uptime)
        unread.value.Text = tostring(NEXUS3.n3UnreadNotifications())
        status.Text = NEXUS3.safeMode and "SAFE MODE ACTIVE" or "SYSTEM READY"
        status.TextColor3 = NEXUS3.safeMode and COLORS.warning or COLORS.success
    end
    refresh()
    NEXUS3.refreshDashboard = refresh
    return page
end

NEXUS3.n3ClampWindowPosition = function(position, size)
    local camera = workspace.CurrentCamera
    if not camera then
        return position
    end
    local viewport = camera.ViewportSize
    local absoluteX = position.X.Scale * viewport.X + position.X.Offset
    local absoluteY = position.Y.Scale * viewport.Y + position.Y.Offset
    local width = size.X.Offset
    local height = size.Y.Offset
    local minX = math.min(width / 2, viewport.X / 2)
    local maxX = math.max(minX, viewport.X - minX)
    local minY = math.min(height / 2, viewport.Y / 2)
    local maxY = math.max(minY, viewport.Y - minY)
    local x = math.clamp(absoluteX, minX, maxX)
    local y = math.clamp(absoluteY, minY, maxY)
    return UDim2.fromOffset(x, y)
end

NEXUS3.n3GetWorkspaceLayout = function(name)
    if type(Config.workspaceLayouts) ~= "table" then
        Config.workspaceLayouts = {}
    end
    return Config.workspaceLayouts[name]
end

NEXUS3.n3SetWorkspaceLayout = function(name, layout)
    if type(Config.workspaceLayouts) ~= "table" then
        Config.workspaceLayouts = {}
    end
    Config.workspaceLayouts[name] = NEXUS3.n3Copy(layout)
end

NEXUS3.n3WindowLayoutSnapshot = function(window)
    return {
        xScale = window.root.Position.X.Scale,
        xOffset = window.root.Position.X.Offset,
        yScale = window.root.Position.Y.Scale,
        yOffset = window.root.Position.Y.Offset,
        width = window.root.Size.X.Offset,
        height = window.root.Size.Y.Offset,
        visible = window.root.Visible,
        dock = window.dock or "free",
        resizeEnabled = window.resizeEnabled == true,
    }
end

NEXUS3.n3ApplyWindowLayout = function(window, layout)
    if type(layout) ~= "table" then
        return false
    end
    local camera = workspace.CurrentCamera
    local maxWidth = camera and math.max(180, camera.ViewportSize.X - 16) or 720
    local maxHeight = camera and math.max(120, camera.ViewportSize.Y - 30) or 650
    local width = NEXUS3.n3Clamp(layout.width, 180, maxWidth, window.defaultWidth)
    local height = NEXUS3.n3Clamp(layout.height, 120, maxHeight, window.defaultHeight)
    window.root.Size = UDim2.fromOffset(width, height)
    window.root.Position = UDim2.new(
        NEXUS3.n3Clamp(layout.xScale, 0, 1, 0.5),
        NEXUS3.n3Clamp(layout.xOffset, -2000, 2000, 0),
        NEXUS3.n3Clamp(layout.yScale, 0, 1, 0.5),
        NEXUS3.n3Clamp(layout.yOffset, -2000, 2000, 0)
    )
    window.root.Position = NEXUS3.n3ClampWindowPosition(window.root.Position, window.root.Size)
    window.root.Visible = layout.visible == true
    window.dock = layout.dock or "free"
    if window.setResizeEnabled then window.setResizeEnabled(layout.resizeEnabled == true) end
    return true
end

NEXUS3.n3DockWindow = function(window, side)
    local camera = workspace.CurrentCamera
    if not camera then
        return false
    end
    local viewport = camera.ViewportSize
    local width = window.root.Size.X.Offset
    local height = window.root.Size.Y.Offset
    local position
    if side == "left" then
        position = UDim2.fromOffset(width / 2 + 8, viewport.Y / 2)
    elseif side == "right" then
        position = UDim2.fromOffset(viewport.X - width / 2 - 8, viewport.Y / 2)
    elseif side == "top" then
        position = UDim2.fromOffset(viewport.X / 2, height / 2 + 8)
    elseif side == "bottom" then
        position = UDim2.fromOffset(viewport.X / 2, viewport.Y - height / 2 - 8)
    else
        window.dock = "free"
        return true
    end
    window.root.Position = NEXUS3.n3ClampWindowPosition(position, window.root.Size)
    window.dock = side
    return true
end

NEXUS3.n3ChooseDock = function(window)
    local camera = workspace.CurrentCamera
    if not camera then
        return "free"
    end
    local viewport = camera.ViewportSize
    local absolute = window.root.AbsolutePosition
    local size = window.root.AbsoluteSize
    local edge = 24
    if absolute.X <= edge then return "left" end
    if absolute.X + size.X >= viewport.X - edge then return "right" end
    if absolute.Y <= edge then return "top" end
    if absolute.Y + size.Y >= viewport.Y - edge then return "bottom" end
    return "free"
end

NEXUS3.n3RaiseWorkspaceWindow = nil

NEXUS3.n3CreateWorkspaceWindow = function(name, titleText, width, height, builder)
    local existing = NEXUS3.workspaceWindows[name]
    if existing and existing.root and existing.root.Parent then
        existing.root.Visible = true
        NEXUS3.n3RaiseWorkspaceWindow(existing)
        return existing
    end
    local defaultWidth = width or 300
    local defaultHeight = height or 230
    local camera = workspace.CurrentCamera
    if camera then
        defaultWidth = math.clamp(defaultWidth, 180, math.max(180, camera.ViewportSize.X - 16))
        defaultHeight = math.clamp(defaultHeight, 120, math.max(120, camera.ViewportSize.Y - 30))
    end
    NEXUS3.zCounter = (NEXUS3.zCounter or 70) + 1
    if NEXUS3.zCounter > 120 then NEXUS3.zCounter = 71 end
    local initialZ = NEXUS3.zCounter
    local root = create("Frame", {
        Name = "NEXUS3_Window_" .. name:gsub("%W", ""),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(defaultWidth, defaultHeight),
        BackgroundColor3 = COLORS.background,
        BackgroundTransparency = Config.themeTransparency or 0,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = initialZ,
    }, ScreenGui)
    corner(root, 11)
    local header = create("Frame", {
        Active = true,
        BackgroundColor3 = COLORS.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 39),
        ZIndex = root.ZIndex + 1,
    }, root)
    corner(header, 11)
    local title = label(header, titleText, 10, COLORS.text, Enum.Font.GothamSemibold)
    title.Position = UDim2.fromOffset(12, 0)
    title.Size = UDim2.new(1, -80, 1, 0)
    title.ZIndex = root.ZIndex + 2
    local close = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -32, 0, 6),
        Size = UDim2.fromOffset(25, 25),
        Text = "×",
        TextColor3 = COLORS.muted,
        TextSize = 15,
        ZIndex = root.ZIndex + 2,
    }, header)
    corner(close, 7)
    local resizeToggle = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -62, 0, 7),
        Size = UDim2.fromOffset(25, 25),
        Text = "↗",
        TextColor3 = getAccent(),
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        ZIndex = root.ZIndex + 2,
    }, header)
    corner(resizeToggle, 7)
    local dragHit = create("TextButton", {
        Name = "HeaderDragArea",
        AutoButtonColor = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, -94, 1, 0),
        Text = "",
        ZIndex = root.ZIndex + 2,
    }, header)
    local body = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(10, 48),
        Size = UDim2.new(1, -20, 1, -58),
        ZIndex = root.ZIndex + 1,
    }, root)
    local resizeGrip = create("TextButton", {
        AutoButtonColor = false,
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -5, 1, -5),
        Size = UDim2.fromOffset(18, 18),
        Text = "◢",
        TextColor3 = COLORS.muted,
        TextSize = 10,
        Visible = false,
        ZIndex = root.ZIndex + 3,
    }, root)
    corner(resizeGrip, 5)
    local window = {
        name = name,
        title = titleText,
        root = root,
        header = header,
        dragHit = dragHit,
        body = body,
        close = close,
        resizeGrip = resizeGrip,
        resizeToggle = resizeToggle,
        resizeEnabled = false,
        defaultWidth = defaultWidth,
        defaultHeight = defaultHeight,
        dock = "free",
        busy = false,
        wasOpened = false,
    }
    NEXUS3.workspaceWindows[name] = window
    window.setResizeEnabled = function(enabled)
        window.resizeEnabled = enabled == true
        resizeGrip.Visible = window.resizeEnabled
        resizeToggle.Text = window.resizeEnabled and "✓" or "↗"
        resizeToggle.TextColor3 = window.resizeEnabled and getAccent() or COLORS.muted
    end
    window.setResizeEnabled(false)
    track(close.MouseButton1Click:Connect(function()
        root.Visible = false
    end))
    track(resizeToggle.MouseButton1Click:Connect(function()
        window.setResizeEnabled(not window.resizeEnabled)
        notify("Workspace", window.resizeEnabled and "Redimensionamiento activado." or "Redimensionamiento bloqueado.", 2)
    end))
    Runtime.bindPointerDrag(dragHit, function()
        NEXUS3.n3RaiseWorkspaceWindow(window)
        window.busy = true
        window.dragCenter = root.AbsolutePosition + root.AbsoluteSize / 2
    end, function(_, delta)
        if not window.busy then return end
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
        local size = root.AbsoluteSize
        local center = window.dragCenter + delta
        center = Vector2.new(
            math.clamp(center.X, math.min(size.X / 2, viewport.X / 2), math.max(size.X / 2, viewport.X / 2)),
            math.clamp(center.Y, math.min(size.Y / 2, viewport.Y / 2), math.max(size.Y / 2, viewport.Y / 2))
        )
        root.Position = NEXUS3.n3ClampWindowPosition(UDim2.fromOffset(center.X, center.Y), root.Size)
    end, function()
        window.busy = false
        window.dock = NEXUS3.n3ChooseDock(window)
        if window.dock ~= "free" then NEXUS3.n3DockWindow(window, window.dock) end
    end)
    Runtime.bindPointerDrag(resizeGrip, function(position)
        if not window.resizeEnabled then return end
        NEXUS3.n3RaiseWorkspaceWindow(window)
        window.resizeStart = position
        window.originalSize = root.Size
    end, function(position, delta)
        if not window.resizeEnabled or not window.originalSize then return end
        local camera = workspace.CurrentCamera
        local maxWidth = camera and math.max(220, camera.ViewportSize.X - 20) or 720
        local maxHeight = camera and math.max(150, camera.ViewportSize.Y - 30) or 650
        local newWidth = math.clamp(window.originalSize.X.Offset + delta.X, 180, maxWidth)
        local newHeight = math.clamp(window.originalSize.Y.Offset + delta.Y, 120, maxHeight)
        root.Size = UDim2.fromOffset(newWidth, newHeight)
        root.Position = NEXUS3.n3ClampWindowPosition(root.Position, root.Size)
    end, function()
        window.originalSize = nil
    end, function() return window.resizeEnabled end)
    if builder then
        NEXUS3.n3SafeCall("WorkspaceBuilder/" .. name, builder, body, window)
    end
    local saved = NEXUS3.n3GetWorkspaceLayout(name)
    if saved then
        NEXUS3.n3ApplyWindowLayout(window, saved)
    end
    return window
end

NEXUS3.n3SaveWorkspaceLayout = function()
    local savedCount = 0
    for name, window in pairs(NEXUS3.workspaceWindows) do
        NEXUS3.n3SetWorkspaceLayout(name, NEXUS3.n3WindowLayoutSnapshot(window))
        savedCount += 1
    end
    local ok, err = saveConfig()
    return ok, savedCount, err
end

NEXUS3.n3RestoreWorkspaceLayout = function()
    local restored = 0
    for name, window in pairs(NEXUS3.workspaceWindows) do
        local layout = NEXUS3.n3GetWorkspaceLayout(name)
        if layout and NEXUS3.n3ApplyWindowLayout(window, layout) then
            restored += 1
        end
    end
    return restored
end

NEXUS3.n3ResetWorkspaceLayout = function()
    for _, window in pairs(NEXUS3.workspaceWindows) do
        window.root.Position = UDim2.fromScale(0.5, 0.5)
        window.root.Size = UDim2.fromOffset(window.defaultWidth, window.defaultHeight)
        window.root.Visible = false
        window.dock = "free"
    end
    Config.workspaceLayouts = {}
    return true
end

NEXUS3.n3WindowQuickNotes = function(body)
    local notes = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        MultiLine = true,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        PlaceholderText = "Notas locales de esta sesión...",
        Text = Config.workspaceNotes or "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        Size = UDim2.fromScale(1, 1),
    }, body)
    corner(notes, 8)
    padding(notes, 10, 10, 8, 8)
    track(notes.FocusLost:Connect(function()
        Config.workspaceNotes = notes.Text
        saveConfig()
    end))
end

NEXUS3.n3WindowSessionSummary = function(body)
    local view = label(body, "", 9, COLORS.muted)
    view.Size = UDim2.fromScale(1, 1)
    view.TextYAlignment = Enum.TextYAlignment.Top
    local function refresh()
        local state = NEXUS3.n3GetPlayerState()
        view.Text = table.concat({
            "PLAYER  " .. LocalPlayer.Name,
            "DISPLAY  " .. LocalPlayer.DisplayName,
            "USER ID  " .. tostring(LocalPlayer.UserId),
            "PLACE  " .. tostring(game.PlaceId),
            "JOB  " .. tostring(game.JobId),
            "SESSION  " .. NEXUS3.n3FormatDuration(NEXUS3.n3GetSessionUptime()),
            "HEALTH  " .. (state.health and string.format("%.0f / %.0f", state.health, state.maxHealth) or "--"),
            "SPEED  " .. (state.moveSpeed and string.format("%.1f", state.moveSpeed) or "--"),
            "POSITION  " .. (state.position and string.format("%.1f, %.1f, %.1f", state.position.X, state.position.Y, state.position.Z) or "--"),
        }, "\n\n")
    end
    refresh()
    local refreshButton = button(body, "Refresh", refresh, 30)
    refreshButton.Position = UDim2.new(1, -85, 1, -33)
    refreshButton.Size = UDim2.fromOffset(80, 28)
end

NEXUS3.n3WindowQuickSettings = function(body)
    local scroll, layout = NEXUS3.n3CreateScroll(body, 205)
    section(scroll, "Quick settings", "Ajustes que puedes cambiar sin abrir una pestaña.")
    addToggle(scroll, "Notifications", "Avisos locales de NEXUS.", Config.notifications, function(value)
        Config.notifications = value
    end)
    addToggle(scroll, "Anti-idle helper", "Control del evento local de inactividad.", Runtime.antiIdle, function(value)
        Runtime.antiIdle = value
        Config.antiIdle = value
    end)
    addToggle(scroll, "FPS label", "Muestra u oculta el contador.", Config.showFps, function(value)
        Config.showFps = value
        fpsValue.Visible = value
    end)
    addToggle(scroll, "Coordinates", "Muestra u oculta la posición local.", Config.showCoordinates, function(value)
        Config.showCoordinates = value
        coordinateLabel.Visible = value
    end)
end

NEXUS3.n3WindowPerformance = function(body)
    local fps = label(body, "FPS  --", 12, COLORS.text, Enum.Font.GothamSemibold)
    fps.Size = UDim2.new(1, 0, 0, 22)
    local ping = label(body, "PING  --", 10, COLORS.muted)
    ping.Position = UDim2.fromOffset(0, 27)
    ping.Size = UDim2.new(1, 0, 0, 18)
    local memory = label(body, "MEMORY  --", 10, COLORS.muted)
    memory.Position = UDim2.fromOffset(0, 50)
    memory.Size = UDim2.new(1, 0, 0, 18)
    local uptime = label(body, "UPTIME  --", 10, COLORS.muted)
    uptime.Position = UDim2.fromOffset(0, 73)
    uptime.Size = UDim2.new(1, 0, 0, 18)
    local function refresh()
        local values = NEXUS3.n3CurrentStats()
        fps.Text = "FPS  " .. tostring(values.fps)
        ping.Text = "PING  " .. (values.ping and string.format("%.0f ms", values.ping) or "--")
        memory.Text = "MEMORY  " .. (values.memory and string.format("%.0f MB", values.memory) or "--")
        uptime.Text = "UPTIME  " .. NEXUS3.n3FormatDuration(values.uptime)
    end
    refresh()
    NEXUS3.windowPerformanceRefresh = refresh
end

NEXUS3.n3WindowNotifications = function(body)
    local scroll, layout = NEXUS3.n3CreateScroll(body, 190)
    local function refresh()
        NEXUS3.n3RefreshNotificationCenter(scroll, "ALL")
    end
    refresh()
    NEXUS3.refreshWindowNotifications = refresh
    local refreshButton = button(body, "Refresh notifications", refresh, 29)
    refreshButton.Position = UDim2.new(1, -120, 1, -30)
    refreshButton.Size = UDim2.fromOffset(115, 25)
end

NEXUS3.n3WindowCommandPalette = function(body)
    local search = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "Type a command...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 35),
    }, body)
    corner(search, 8)
    padding(search, 10, 10, 0, 0)
    local scroll, layout = NEXUS3.n3CreateScroll(body, 145)
    scroll.Position = UDim2.fromOffset(0, 43)
    local function refresh()
        NEXUS3.n3RenderCommandResults(scroll, search.Text, false)
    end
    track(search:GetPropertyChangedSignal("Text"):Connect(refresh))
    refresh()
end

NEXUS3.n3CreateWorkspaceWindows = function()
    NEXUS3.workspaceFactories = {
        {
            name = "Notes",
            title = "Quick Notes",
            width = 280,
            height = 250,
            builder = NEXUS3.n3WindowQuickNotes,
            description = "Bloc de notas local con guardado de sesión.",
        },
        {
            name = "Session",
            title = "Session Summary",
            width = 300,
            height = 230,
            builder = NEXUS3.n3WindowSessionSummary,
            description = "Datos del jugador, experiencia y sesión.",
        },
        {
            name = "Quick Settings",
            title = "Quick Settings",
            width = 290,
            height = 295,
            builder = NEXUS3.n3WindowQuickSettings,
            description = "Interruptores para opciones frecuentes.",
        },
        {
            name = "Performance",
            title = "Performance Widget",
            width = 245,
            height = 175,
            builder = NEXUS3.n3WindowPerformance,
            description = "FPS, ping, memoria y tiempo activo.",
        },
        {
            name = "Notifications",
            title = "Notification Inbox",
            width = 300,
            height = 270,
            builder = NEXUS3.n3WindowNotifications,
            description = "Acceso rápido al historial de alertas.",
        },
        {
            name = "Command Palette",
            title = "Command Palette",
            width = 310,
            height = 245,
            builder = NEXUS3.n3WindowCommandPalette,
            description = "Buscador compacto de comandos.",
        },
    }
    for _, factory in ipairs(NEXUS3.workspaceFactories) do
        NEXUS3.n3CreateWorkspaceWindow(factory.name, factory.title, factory.width, factory.height, factory.builder)
    end
end

NEXUS3.n3RaiseWorkspaceWindow = function(window)
    if not window or not window.root then return end
    Runtime.raiseUiWindow(window.root)
    NEXUS3.zCounter = Runtime.windowZCounter
end

NEXUS3.n3OpenWorkspaceWindow = function(name)
    local window = NEXUS3.workspaceWindows[name]
    if not window then
        return false, "No existe esa ventana."
    end
    if not window.wasOpened and not NEXUS3.n3GetWorkspaceLayout(name) then
        NEXUS3.openCount += 1
        local index = NEXUS3.openCount
        local offset = ((index - 1) % 5) * 28
        window.root.Position = UDim2.fromOffset(
            math.max(window.defaultWidth / 2 + 10, 90 + offset),
            math.max(window.defaultHeight / 2 + 10, 110 + offset)
        )
        window.root.Position = NEXUS3.n3ClampWindowPosition(window.root.Position, window.root.Size)
    end
    window.wasOpened = true
    window.root.Visible = true
    NEXUS3.n3RaiseWorkspaceWindow(window)
    return true
end

NEXUS3.n3ApplyWorkspacePreset = function(presetName)
    local camera = workspace.CurrentCamera
    if not camera then
        return false, "Camera unavailable."
    end
    local viewport = camera.ViewportSize
    local definitions = {
        Focus = {
            {name = "Performance", x = 0.5, y = 0.5, w = 270, h = 190},
        },
        Creator = {
            {name = "Notes", x = 0.28, y = 0.48, w = 285, h = 250},
            {name = "Session", x = 0.74, y = 0.42, w = 300, h = 225},
            {name = "Quick Settings", x = 0.52, y = 0.78, w = 285, h = 295},
        },
        Monitor = {
            {name = "Performance", x = 0.26, y = 0.38, w = 260, h = 190},
            {name = "Notifications", x = 0.74, y = 0.4, w = 300, h = 270},
            {name = "Session", x = 0.5, y = 0.78, w = 300, h = 225},
        },
    }
    local preset = definitions[presetName]
    if not preset then
        return false, "Unknown workspace preset."
    end
    for _, window in pairs(NEXUS3.workspaceWindows) do
        window.root.Visible = false
    end
    for _, definition in ipairs(preset) do
        local window = NEXUS3.workspaceWindows[definition.name]
        if window then
            local maxWidth = math.max(180, viewport.X - 16)
            local maxHeight = math.max(120, viewport.Y - 30)
            window.root.Size = UDim2.fromOffset(
                math.clamp(definition.w, 180, maxWidth),
                math.clamp(definition.h, 120, maxHeight)
            )
            window.root.Position = UDim2.fromOffset(viewport.X * definition.x, viewport.Y * definition.y)
            window.root.Position = NEXUS3.n3ClampWindowPosition(window.root.Position, window.root.Size)
            window.root.Visible = true
            window.dock = "free"
            window.wasOpened = true
        end
    end
    Config.lastWorkspacePreset = presetName
    return true
end

NEXUS3.n3BuildWorkspacePage = function()
    local page = NEXUS3.n3CreatePage("Workspace", "workspace", NEXUS3.n3L("workspaceDescription"))
    local layoutCard = card(page, 76)
    local layoutTitle = label(layoutCard, "WORKSPACE LAYOUT", 8, COLORS.muted, Enum.Font.GothamSemibold)
    layoutTitle.Size = UDim2.new(1, 0, 0, 15)
    local layoutDescription = label(layoutCard, "Guarda posiciones, tamaños, acoplamiento y visibilidad.", 8, COLORS.text)
    layoutDescription.Position = UDim2.fromOffset(0, 22)
    layoutDescription.Size = UDim2.new(1, 0, 0, 16)
    addAction(page, "Guardar distribución", "Guarda la disposición de las ventanas.", "Guardar", function()
        local ok, count, err = NEXUS3.n3SaveWorkspaceLayout()
        notify("Workspace", ok and ("Guardadas " .. tostring(count) .. " ventanas.") or NEXUS3.n3Text(err), 3)
    end)
    addAction(page, "Restaurar distribución", "Recupera la última distribución guardada.", "Restaurar", function()
        local count = NEXUS3.n3RestoreWorkspaceLayout()
        notify("Workspace", NEXUS3.n3L("layoutRestored") .. " " .. tostring(count), 3)
    end)
    addAction(page, "Restablecer distribución", "Regresa las ventanas a su tamaño y posición inicial.", "Restablecer", function()
        NEXUS3.n3ResetWorkspaceLayout()
        notify("Workspace", "Distribución restablecida.")
    end)
    NEXUS3.n3AddSectionDivider(page, "WORKSPACE PRESETS")
    addAction(page, "Focus layout", "Solo monitor de rendimiento.", "Aplicar", function()
        NEXUS3.n3ApplyWorkspacePreset("Focus")
    end)
    addAction(page, "Creator layout", "Notas, sesión y ajustes rápidos.", "Aplicar", function()
        NEXUS3.n3ApplyWorkspacePreset("Creator")
    end)
    addAction(page, "Monitor layout", "Rendimiento, alertas y sesión.", "Aplicar", function()
        NEXUS3.n3ApplyWorkspacePreset("Monitor")
    end)
    NEXUS3.n3AddSectionDivider(page, NEXUS3.n3L("workspaceWindows"))
    for _, factory in ipairs(NEXUS3.workspaceFactories) do
        NEXUS3.n3CreateActionRow(page, factory.title, factory.description, NEXUS3.n3L("open"), function()
            NEXUS3.n3OpenWorkspaceWindow(factory.name)
        end)
    end
    return page
end

NEXUS3.n3BuildSessionPage = function()
    local page = NEXUS3.n3CreatePage("Session Manager", "sessions", "Historial local de visitas y duración de sesión.")
    local current = card(page, 91)
    local currentTitle = label(current, NEXUS3.n3L("sessionCurrent"), 9, COLORS.muted, Enum.Font.GothamSemibold)
    currentTitle.Size = UDim2.new(1, 0, 0, 16)
    local currentPlace = label(current, game.Name .. "  ·  " .. tostring(game.PlaceId), 10, COLORS.text)
    currentPlace.Position = UDim2.fromOffset(0, 24)
    currentPlace.Size = UDim2.new(1, 0, 0, 18)
    local currentTime = label(current, NEXUS3.n3FormatDuration(NEXUS3.n3GetSessionUptime()), 13, getAccent(), Enum.Font.GothamSemibold)
    currentTime.Position = UDim2.fromOffset(0, 49)
    currentTime.Size = UDim2.new(1, 0, 0, 22)
    local history, historyLayout = NEXUS3.n3CreateScroll(page, 230)
    local function refresh()
        currentTime.Text = NEXUS3.n3FormatDuration(NEXUS3.n3GetSessionUptime())
        NEXUS3.n3ClearGuiList(history, true)
        for index = #NEXUS3.sessions, 1, -1 do
            local item = NEXUS3.sessions[index]
            local title = NEXUS3.n3Text(item.placeName, "Unknown experience")
            local duration = NEXUS3.n3FormatDuration(item.durationSeconds or 0)
            local status = NEXUS3.n3Text(item.status, "unknown")
            local row = create("Frame", {
                BackgroundColor3 = COLORS.panel2,
                BorderSizePixel = 0,
                Size = UDim2.new(1, -4, 0, 58),
            }, history)
            corner(row, 8)
            local name = label(row, title, 9, COLORS.text, Enum.Font.GothamMedium)
            name.Position = UDim2.fromOffset(10, 6)
            name.Size = UDim2.new(1, -20, 0, 17)
            local details = label(row, tostring(item.placeId) .. "  ·  " .. duration .. "  ·  " .. status, 8, COLORS.muted)
            details.Position = UDim2.fromOffset(10, 28)
            details.Size = UDim2.new(1, -20, 0, 16)
        end
        if #NEXUS3.sessions == 0 then
            local empty = label(history, NEXUS3.n3L("noSessions"), 9, COLORS.muted)
            empty.Size = UDim2.new(1, 0, 0, 28)
        end
    end
    addAction(page, "Exportar historial", "Copia las sesiones guardadas como JSON.", "Exportar", function()
        local encoded = NEXUS3.n3Encode({sessions = NEXUS3.sessions})
        if encoded and type(setclipboard) == "function" then
            pcall(setclipboard, encoded)
            notify("Sessions", "Historial copiado.")
        else
            notify("Sessions", "No se pudo exportar al portapapeles.")
        end
    end)
    addAction(page, "Limpiar historial", "Elimina el historial de sesiones guardado.", "Limpiar", function()
        table.clear(NEXUS3.sessions)
        NEXUS3.n3PersistSessionHistory()
        refresh()
    end)
    refresh()
    NEXUS3.refreshSessions = refresh
    NEXUS3.refreshSessionClock = function()
        currentTime.Text = NEXUS3.n3FormatDuration(NEXUS3.n3GetSessionUptime())
    end
    return page
end

NEXUS3.n3BuildRecoveryPage = function()
    local page = NEXUS3.n3CreatePage("Recovery Center", "recovery", "Respalda ajustes y recupera configuraciones compatibles.")
    local state = card(page, 72)
    local stateTitle = label(state, "RECOVERY STATUS", 8, COLORS.muted, Enum.Font.GothamSemibold)
    stateTitle.Size = UDim2.new(1, 0, 0, 15)
    local stateText = label(state, NEXUS3.safeMode and "Safe Mode: ON" or "Safe Mode: OFF", 11, NEXUS3.safeMode and COLORS.warning or COLORS.success)
    stateText.Position = UDim2.fromOffset(0, 24)
    stateText.Size = UDim2.new(1, 0, 0, 20)
    addToggle(page, NEXUS3.n3L("safeMode"), "Pausa módulos visuales opcionales al activarse.", NEXUS3.safeMode, function(enabled)
        NEXUS3.n3SetSafeMode(enabled)
        stateText.Text = enabled and "Safe Mode: ON" or "Safe Mode: OFF"
        stateText.TextColor3 = enabled and COLORS.warning or COLORS.success
    end)
    addAction(page, "Crear respaldo", "Genera una copia independiente de tus ajustes actuales.", "Crear", function()
        local ok, result = NEXUS3.n3BackupCurrentConfig()
        notify("Recovery", ok and (NEXUS3.n3L("backupCreated") .. " " .. result) or NEXUS3.n3Text(result), 4)
    end)
    addAction(page, "Cargar perfil de esta experiencia", "Restaura solo los ajustes asociados al PlaceId actual.", "Cargar", function()
        local ok, result = NEXUS3.n3LoadPlaceProfile()
        notify("Recovery", ok and ("Perfil cargado: " .. NEXUS3.n3Text(result)) or NEXUS3.n3Text(result), 4)
    end)
    addAction(page, "Guardar perfil de esta experiencia", "Guarda una configuración independiente para este juego.", "Guardar", function()
        local ok, err = NEXUS3.n3SavePlaceProfile()
        notify("Recovery", ok and "Perfil de experiencia guardado." or NEXUS3.n3Text(err), 4)
    end)
    local backupCard = card(page, 164)
    local backupTitle = label(backupCard, "AVAILABLE BACKUPS", 8, COLORS.muted, Enum.Font.GothamSemibold)
    backupTitle.Size = UDim2.new(1, 0, 0, 16)
    local backupScroll, backupLayout = NEXUS3.n3CreateScroll(backupCard, 128)
    backupScroll.Position = UDim2.fromOffset(0, 24)
    local function refreshBackups()
        NEXUS3.n3ClearGuiList(backupScroll, true)
        local files = NEXUS3.n3ListBackups()
        for _, path in ipairs(files) do
            local fileName = NEXUS3.n3Text(path):match("([^/]+)$") or path
            NEXUS3.n3CreateActionRow(backupScroll, fileName, "Respaldo local", "Restaurar", function()
                local ok, err = NEXUS3.n3RestoreBackup(path)
                notify("Recovery", ok and NEXUS3.n3L("backupRestored") or NEXUS3.n3Text(err), 4)
            end)
        end
        if #files == 0 then
            local empty = label(backupScroll, "No hay respaldos todavía.", 8, COLORS.muted)
            empty.Size = UDim2.new(1, 0, 0, 24)
        end
    end
    addAction(page, "Actualizar respaldos", "Vuelve a leer la carpeta de copias de seguridad.", "Actualizar", refreshBackups)
    addAction(page, "Exportar configuración", "Copia un paquete JSON portable.", "Exportar", function()
        local encoded, err = NEXUS3.n3ExportCurrentSettings()
        if encoded and type(setclipboard) == "function" then
            local ok = pcall(setclipboard, encoded)
            notify("Recovery", ok and "Paquete copiado." or "No se pudo copiar.")
        else
            notify("Recovery", NEXUS3.n3Text(err or "Portapapeles no disponible."))
        end
    end)
    refreshBackups()
    return page
end

NEXUS3.n3ApplyThemeToWorkspace = nil

NEXUS3.n3BuildAppearancePage = function()
    local page = NEXUS3.n3CreatePage("Appearance Studio", "appearance", "Ajusta acento, transparencia, escala y presets de interfaz.")
    local previewCard = card(page, 68)
    local swatch = create("Frame", {
        BackgroundColor3 = getAccent(),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(42, 42),
    }, previewCard)
    corner(swatch, 9)
    local currentHex = label(previewCard, rgbToHex(getAccent()), 12, COLORS.text, Enum.Font.Code)
    currentHex.Position = UDim2.fromOffset(53, 0)
    currentHex.Size = UDim2.new(1, -58, 0, 21)
    local currentRgb = label(previewCard, "RGB " .. table.concat(colorToArray(getAccent()), ", "), 8, COLORS.muted)
    currentRgb.Position = UDim2.fromOffset(53, 25)
    currentRgb.Size = UDim2.new(1, -58, 0, 17)
    local wheelCard = card(page, 220)
    local wheelTitle = label(wheelCard, "HSV COLOR RING", 8, COLORS.muted, Enum.Font.GothamSemibold)
    wheelTitle.Size = UDim2.new(1, 0, 0, 15)
    local wheel = create("Frame", {
        Active = true,
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(0, 22),
        Size = UDim2.fromOffset(164, 164),
    }, wheelCard)
    local ringSegments = {}
    local ringRadius = 65
    for index = 1, 48 do
        local angle = ((index - 1) / 48) * math.pi * 2
        local x = 82 + math.cos(angle) * ringRadius
        local y = 82 + math.sin(angle) * ringRadius
        local segment = create("Frame", {
            BackgroundColor3 = Color3.fromHSV((index - 1) / 48, 0.95, 1),
            BorderSizePixel = 0,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(6, 18),
            Rotation = (index - 1) * 7.5 + 90,
        }, wheel)
        corner(segment, 3)
        ringSegments[index] = segment
    end
    local wheelCenter = create("Frame", {
        BackgroundColor3 = COLORS.panel3,
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(82, 82),
        Size = UDim2.fromOffset(86, 86),
    }, wheel)
    corner(wheelCenter, 50)
    local centerLabel = label(wheelCenter, "N", 17, getAccent(), Enum.Font.GothamBold)
    centerLabel.Size = UDim2.fromScale(1, 1)
    centerLabel.TextXAlignment = Enum.TextXAlignment.Center
    local controls = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(177, 22),
        Size = UDim2.new(1, -177, 0, 164),
    }, wheelCard)
    local function createChannel(title, y, initial, callback)
        local titleObject = label(controls, title, 8, COLORS.muted, Enum.Font.GothamSemibold)
        titleObject.Position = UDim2.fromOffset(0, y)
        titleObject.Size = UDim2.new(1, 0, 0, 16)
        local bar = create("Frame", {
            Active = true,
            BackgroundColor3 = COLORS.panel3,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(0, y + 22),
            Size = UDim2.new(1, -4, 0, 8),
        }, controls)
        corner(bar, 5)
        local fill = create("Frame", {
            BackgroundColor3 = getAccent(),
            BorderSizePixel = 0,
            Size = UDim2.new(initial, 0, 1, 0),
        }, bar)
        corner(fill, 5)
        local function setAt(x)
            local ratio = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
            fill.Size = UDim2.new(ratio, 0, 1, 0)
            callback(ratio)
        end
        Runtime.bindPointerDrag(bar, function(position)
            setAt(position.X)
        end, function(position)
            setAt(position.X)
        end)
        return fill
    end
    local function commitColor()
        local color = Color3.fromHSV(hue, saturation, brightness)
        Config.accent = colorToArray(color)
        updateTheme()
        NEXUS3.n3ApplyThemeToWorkspace()
        swatch.BackgroundColor3 = color
        centerLabel.TextColor3 = color
        currentHex.Text = rgbToHex(color)
        currentRgb.Text = "RGB " .. table.concat(colorToArray(color), ", ")
        for _, segment in ipairs(ringSegments) do
            segment.BackgroundTransparency = 0
        end
    end
    local function setHueAndSaturation(position)
        local center = wheel.AbsolutePosition + wheel.AbsoluteSize / 2
        local delta = position - center
        local distance = delta.Magnitude
        if distance > 79 or distance < 7 then
            return
        end
        hue = (math.atan2(delta.Y, delta.X) / (math.pi * 2)) % 1
        saturation = math.clamp(distance / 79, 0.05, 1)
        commitColor()
    end
    Runtime.bindPointerDrag(wheel, function(position)
        setHueAndSaturation(position)
    end, function(position)
        setHueAndSaturation(position)
    end)
    createChannel("BRIGHTNESS", 0, brightness, function(value)
        brightness = value
        commitColor()
    end)
    createChannel("SATURATION", 48, saturation, function(value)
        saturation = value
        commitColor()
    end)
    createChannel("HUE", 96, hue, function(value)
        hue = value
        commitColor()
    end)
    local hexInput = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "#RRGGBB",
        Text = rgbToHex(getAccent()),
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Code,
        Size = UDim2.new(1, 0, 0, 35),
    }, page)
    corner(hexInput, 8)
    padding(hexInput, 10, 10, 0, 0)
    addAction(page, "Apply HEX", "Aplica el color indicado en el campo.", "Apply", function()
        local chosen = hexToColor(hexInput.Text)
        if not chosen then
            notify("Appearance", "Código HEX inválido.")
            return
        end
        hue, saturation, brightness = chosen:ToHSV()
        commitColor()
    end)
    addSlider(page, "UI transparency", 0, 0.55, Config.themeTransparency or 0, function(value)
        Config.themeTransparency = value
        Main.BackgroundTransparency = value
        Content.BackgroundTransparency = value
        Sidebar.BackgroundTransparency = value
        NEXUS3.n3ApplyThemeToWorkspace()
    end, "")
    addSlider(page, "Window scale", 0.65, 1.1, Config.windowScale or 1, function(value)
        Config.windowScale = value
        Scale.Scale = math.clamp(NEXUS3.deviceScale * value, 0.45, 1.1)
    end, "x")
    local presetsCard = card(page, 120)
    local presetsTitle = label(presetsCard, "INTERFACE PRESETS", 8, COLORS.muted, Enum.Font.GothamSemibold)
    presetsTitle.Size = UDim2.new(1, 0, 0, 15)
    local presetSpecs = {
        {name = "Compact", size = UDim2.fromOffset(520, 350), scale = 0.9},
        {name = "Standard", size = UDim2.fromOffset(570, 390), scale = 1},
        {name = "Wide", size = UDim2.fromOffset(630, 430), scale = 0.95},
    }
    for index, preset in ipairs(presetSpecs) do
        local presetButton = create("TextButton", {
            AutoButtonColor = false,
            BackgroundColor3 = COLORS.panel3,
            BorderSizePixel = 0,
            Position = UDim2.new((index - 1) / 3, (index - 1) * 2, 0, 32),
            Size = UDim2.new(1 / 3, -6, 0, 35),
            Text = preset.name,
            TextColor3 = COLORS.text,
            TextSize = 9,
            Font = Enum.Font.GothamMedium,
        }, presetsCard)
        corner(presetButton, 7)
        track(presetButton.MouseButton1Click:Connect(function()
            Main.Size = preset.size
            Config.windowScale = preset.scale
            Scale.Scale = math.clamp((NEXUS3.deviceScale or 1) * preset.scale, 0.45, 1.1)
            notify("Appearance", preset.name .. " preset applied.")
        end))
    end
    addAction(page, "Export theme", "Copia el tema actual en JSON.", "Export", function()
        local data = NEXUS3.n3Encode({
            product = APP_NAME,
            type = "theme",
            accent = Config.accent,
            transparency = Config.themeTransparency,
            scale = Config.windowScale,
            exportedAt = NEXUS3.n3Timestamp(),
        })
        if data and type(setclipboard) == "function" then
            pcall(setclipboard, data)
            notify("Appearance", "Theme JSON copied.")
        else
            notify("Appearance", "Clipboard not available.")
        end
    end)
    local themeImport = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        MultiLine = true,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        PlaceholderText = "Pega aquí un tema JSON...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 8,
        Font = Enum.Font.Code,
        Size = UDim2.new(1, 0, 0, 60),
    }, page)
    corner(themeImport, 8)
    padding(themeImport, 9, 9, 7, 7)
    addAction(page, "Import theme JSON", "Valida un tema exportado previamente.", "Import", function()
        local data, err = NEXUS3.n3SafeDecode(themeImport.Text)
        if not data or data.product ~= APP_NAME or data.type ~= "theme" then
            notify("Appearance", NEXUS3.n3Text(err or "El JSON no es un tema NEXUS."), 3)
            return
        end
        local newColor = arrayToColor(data.accent)
        hue, saturation, brightness = newColor:ToHSV()
        Config.themeTransparency = NEXUS3.n3Clamp(data.transparency, 0, 0.55, Config.themeTransparency or 0)
        Config.windowScale = NEXUS3.n3Clamp(data.scale, 0.65, 1.1, Config.windowScale or 1)
        commitColor()
        Main.BackgroundTransparency = Config.themeTransparency
        Content.BackgroundTransparency = Config.themeTransparency
        Sidebar.BackgroundTransparency = Config.themeTransparency
        Scale.Scale = math.clamp(NEXUS3.deviceScale * Config.windowScale, 0.45, 1.1)
        NEXUS3.n3ApplyThemeToWorkspace()
        notify("Appearance", NEXUS3.n3L("themeApplied"), 3)
    end)
    addAction(page, "Save appearance", "Guarda el tema en el perfil actual.", "Save", function()
        local ok, err = saveConfig()
        notify("Appearance", ok and "Appearance saved." or NEXUS3.n3Text(err), 3)
    end)
    commitColor()
    return page
end

NEXUS3.n3BuildLanguagePage = function()
    local page = NEXUS3.n3CreatePage("Language", "language", "Selecciona el idioma de las nuevas herramientas de NEXUS.")
    addAction(page, "Español", "Interfaz y textos añadidos en español.", "Seleccionar", function()
        NEXUS3.n3SetLanguage("es")
        notify("Language", NEXUS3.n3L("languageChanged"))
    end)
    addAction(page, "English", "Additional interface text in English.", "Select", function()
        NEXUS3.n3SetLanguage("en")
        notify("Language", NEXUS3.n3L("languageChanged"))
    end)
    local current = card(page, 57)
    local currentLabel = label(current, "CURRENT LANGUAGE  " .. string.upper(NEXUS3.currentLanguage), 10, COLORS.text, Enum.Font.GothamSemibold)
    currentLabel.Size = UDim2.new(1, 0, 1, 0)
    return page
end

NEXUS3.n3BuildConsolePage = function()
    local page = NEXUS3.n3CreatePage("Developer Console", "console", "Inspecciona eventos, errores y cambios de estado locales.")
    local search = create("TextBox", {
        BackgroundColor3 = COLORS.panel2,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = "Filtrar registros...",
        Text = "",
        TextColor3 = COLORS.text,
        PlaceholderColor3 = COLORS.muted,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        Size = UDim2.new(1, 0, 0, 35),
    }, page)
    corner(search, 8)
    padding(search, 10, 10, 0, 0)
    local logScroll, logLayout = NEXUS3.n3CreateScroll(page, 240)
    local function refresh()
        NEXUS3.n3ClearGuiList(logScroll, true)
        local query = normalizeSearch(search.Text)
        local shown = 0
        for index = #NEXUS2.logs, 1, -1 do
            local item = NEXUS2.logs[index]
            local rowText = item.time .. " " .. item.level .. " " .. item.title .. " " .. item.message
            if query == "" or containsText(normalizeSearch(rowText), query) then
                shown += 1
                local row = create("Frame", {
                    BackgroundColor3 = COLORS.panel2,
                    BorderSizePixel = 0,
                    Size = UDim2.new(1, -4, 0, 50),
                }, logScroll)
                corner(row, 7)
                local head = label(row, item.time .. "  ·  " .. item.level .. "  ·  " .. item.title, 8, item.level == "ERROR" and COLORS.danger or COLORS.muted, Enum.Font.GothamSemibold)
                head.Position = UDim2.fromOffset(8, 5)
                head.Size = UDim2.new(1, -16, 0, 15)
                local body = label(row, item.message, 8, COLORS.text)
                body.Position = UDim2.fromOffset(8, 23)
                body.Size = UDim2.new(1, -16, 0, 20)
                body.TextWrapped = true
            end
        end
        if shown == 0 then
            local empty = label(logScroll, "No matching log entries.", 8, COLORS.muted)
            empty.Size = UDim2.new(1, 0, 0, 25)
        end
    end
    track(search:GetPropertyChangedSignal("Text"):Connect(refresh))
    addAction(page, "Export console", "Copia los registros disponibles.", "Export", function()
        local lines = {}
        for _, item in ipairs(NEXUS2.logs) do
            table.insert(lines, string.format("[%s] %s | %s | %s", item.time, item.level, item.title, item.message))
        end
        if type(setclipboard) == "function" then
            pcall(setclipboard, table.concat(lines, "\n"))
            notify("Developer Console", "Logs copied.")
        else
            notify("Developer Console", "Clipboard unavailable.")
        end
    end)
    addAction(page, "Clear console", "Limpia el registro de esta ejecución.", "Clear", function()
        table.clear(NEXUS2.logs)
        refresh()
    end)
    refresh()
    NEXUS3.refreshConsole = refresh
    return page
end

NEXUS3.n3RegisterCommands = function()
    registerCommand("Open Workspace", "Interface", "Abre el espacio de ventanas independientes.", function()
        selectTab("Workspace")
    end, {"workspace", "windows", "paneles"})
    registerCommand("Open Performance Monitor", "Diagnostics", "Muestra métricas locales de rendimiento.", function()
        selectTab("Performance Monitor")
    end, {"fps", "ping", "memory", "rendimiento"})
    registerCommand("Open Notification Center", "System", "Muestra alertas guardadas en esta sesión.", function()
        selectTab("Notification Center")
    end, {"alerts", "notifications", "avisos"})
    registerCommand("Open Recovery Center", "System", "Abre copias de seguridad y restauración.", function()
        selectTab("Recovery Center")
    end, {"backup", "restore", "recovery"})
    registerCommand("Open Session Manager", "Session", "Abre el historial local de sesiones.", function()
        selectTab("Session Manager")
    end, {"history", "session", "historial"})
    registerCommand("Open Appearance Studio", "Themes", "Abre el editor de apariencia avanzado.", function()
        selectTab("Appearance Studio")
    end, {"theme", "color", "scale", "transparency"})
    registerCommand("Open Developer Console", "Diagnostics", "Abre los registros de NEXUS.", function()
        selectTab("Developer Console")
    end, {"logs", "console", "errors"})
    registerCommand("Save Workspace Layout", "Workspace", "Guarda las ventanas abiertas.", function()
        NEXUS3.n3SaveWorkspaceLayout()
        notify("Workspace", NEXUS3.n3L("layoutSaved"))
    end, {"save", "layout", "workspace"})
    registerCommand("Toggle Safe Mode", "System", "Activa o desactiva el modo seguro local.", function()
        NEXUS3.n3SetSafeMode(not NEXUS3.safeMode)
    end, {"safe", "recovery", "mode"})
    registerCommand("Save Place Profile", "Profiles", "Guarda ajustes asociados a esta experiencia.", function()
        local ok, err = NEXUS3.n3SavePlaceProfile()
        notify("Profiles", ok and "Place profile saved." or NEXUS3.n3Text(err))
    end, {"place", "game", "profile"})
    registerCommand("Create Config Backup", "Recovery", "Crea una copia independiente de ajustes.", function()
        local ok, result = NEXUS3.n3BackupCurrentConfig()
        notify("Recovery", ok and "Backup created: " .. result or NEXUS3.n3Text(result))
    end, {"backup", "settings", "copy"})
    registerCommand("Open Quick Notes Window", "Workspace", "Abre el bloc de notas flotante.", function()
        NEXUS3.n3OpenWorkspaceWindow("Notes")
    end, {"notes", "memo", "text"})
    registerCommand("Open Session Window", "Workspace", "Abre el resumen de sesión flotante.", function()
        NEXUS3.n3OpenWorkspaceWindow("Session")
    end, {"player", "session", "info"})
    registerCommand("Open Quick Settings Window", "Workspace", "Abre los ajustes rápidos.", function()
        NEXUS3.n3OpenWorkspaceWindow("Quick Settings")
    end, {"quick", "settings", "toggle"})
    registerCommand("Open Command Palette", "Workspace", "Abre el buscador flotante de comandos.", function()
        NEXUS3.n3OpenWorkspaceWindow("Command Palette")
    end, {"command", "palette", "search"})
end

NEXUS3.n3BuildQuickDock = function()
    NEXUS3.quickDock = nil
    return nil
end

NEXUS3.n3ApplyThemeToWorkspace = function()
    local color = getAccent()
    for _, window in pairs(NEXUS3.workspaceWindows) do
        if window.root and window.root.Parent then
            window.root.BackgroundTransparency = Config.themeTransparency or 0
        end
    end
    for _, window in pairs(NEXUS3.workspaceWindows) do
        if window.root and window.root.Parent then
            for _, child in ipairs(window.root:GetDescendants()) do
                if child:IsA("TextButton") and child.BackgroundColor3 == COLORS.panel3 then
                    child.TextColor3 = color
                end
            end
        end
    end
    for _, child in ipairs(ScreenGui:GetDescendants()) do
        if child:GetAttribute("NEXUSAccentText") and child:IsA("GuiObject") then
            child.TextColor3 = color
        end
    end
end
Runtime.applyExtendedTheme = NEXUS3.n3ApplyThemeToWorkspace

NEXUS3.n3BuildAllPages = function()
    local dashboard = NEXUS3.n3BuildDashboardPage()
    local command = NEXUS3.n3BuildCommandCenter()
    local notifications = NEXUS3.n3BuildNotificationPage()
    local performance = NEXUS3.n3BuildPerformancePage()
    local workspacePage = NEXUS3.n3BuildWorkspacePage()
    local sessions = NEXUS3.n3BuildSessionPage()
    local recovery = NEXUS3.n3BuildRecoveryPage()
    local appearance = NEXUS3.n3BuildAppearancePage()
    local language = NEXUS3.n3BuildLanguagePage()
    local console = NEXUS3.n3BuildConsolePage()
    attachPageNavigation("Dashboard", "⌂", dashboard)
    attachPageNavigation("Command Center", "⌕", command)
    attachPageNavigation("Notification Center", "●", notifications)
    attachPageNavigation("Performance Monitor", "◷", performance)
    attachPageNavigation("Workspace", "▦", workspacePage)
    attachPageNavigation("Session Manager", "◴", sessions)
    attachPageNavigation("Recovery Center", "↺", recovery)
    attachPageNavigation("Appearance Studio", "◉", appearance)
    attachPageNavigation("Language", "文", language)
    attachPageNavigation("Developer Console", "≡", console)
    NEXUS3.pages = {
        dashboard = dashboard,
        command = command,
        notifications = notifications,
        performance = performance,
        workspace = workspacePage,
        sessions = sessions,
        recovery = recovery,
        appearance = appearance,
        language = language,
        console = console,
    }
end

NEXUS3.n3ConfigureNavigation = function()
    if Sidebar:IsA("ScrollingFrame") then
        track(SideLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            Sidebar.CanvasSize = UDim2.fromOffset(0, SideLayout.AbsoluteContentSize.Y + 22)
        end))
        Sidebar.CanvasSize = UDim2.fromOffset(0, SideLayout.AbsoluteContentSize.Y + 22)
        Sidebar.ScrollBarThickness = 2
        Sidebar.ScrollBarImageColor3 = getAccent()
    end
    if Config.selectedTab and Pages[Config.selectedTab] then
        selectTab(Config.selectedTab)
    end
end

NEXUS3.n3PatchNavigationAliases = function()
    local originalSelect = selectTab
    local pageAliases = {
        ["Dashboard"] = "NEXUS Dashboard",
        ["Swatches"] = "Swatch Gallery",
        ["Theme Studio"] = "Themes",
    }
    selectTab = function(name)
        if pageAliases[name] then name = pageAliases[name] end
        if name == "NEXUS Dashboard" then name = "Dashboard" end
        if name == "Performance" then name = "Performance Monitor" end
        if name == "Notifications" then name = "Notification Center" end
        if name == "Workspace Manager" then name = "Workspace" end
        if name == "Appearance" then name = "Appearance Studio" end
        if name == "Recovery" then name = "Recovery Center" end
        if name == "Sessions" then name = "Session Manager" end
        if Pages[name] then
            originalSelect(name)
            Config.selectedTab = name
            return true
        end
        for tabName, buttonObject in pairs(TabButtons) do
            if tabName == name then
                for _, page in pairs(Pages) do
                    page.Visible = false
                end
                for currentName, tabObject in pairs(TabButtons) do
                    tabObject.BackgroundColor3 = currentName == name and COLORS.panel3 or COLORS.panel
                    tabObject.TextColor3 = currentName == name and COLORS.text or COLORS.muted
                end
                Runtime.activeTab = name
                Config.selectedTab = name
                return true
            end
        end
        return false
    end
end

NEXUS3.n3PatchTabButtons = function()
    for tabName, tabObject in pairs(TabButtons) do
        if tabObject and tabObject.Parent then
            tabObject.TextTruncate = Enum.TextTruncate.AtEnd
            tabObject.TextSize = 9
        end
    end
end

NEXUS3.n3AddQuickAccessCommands = function()
    registerCommand("Open Dashboard", "Navigation", "Regresa al panel principal de NEXUS.", function()
        selectTab("Dashboard")
    end, {"home", "dashboard", "inicio"})
    registerCommand("Open Theme Swatches", "Themes", "Abre la galería de tonos disponibles.", function()
        selectTab("Swatches")
    end, {"swatches", "palette", "colors"})
    registerCommand("Open Existing Diagnostics", "System", "Muestra los chequeos de entorno de NEXUS.", function()
        selectTab("Diagnostics")
    end, {"diagnostics", "api", "checks"})
    registerCommand("Open Existing Modules", "Modules", "Abre el registro de módulos de NEXUS.", function()
        selectTab("Modules")
    end, {"modules", "registry", "features"})
    registerCommand("Toggle Main Window", "Interface", "Oculta o muestra la ventana principal.", function()
        Runtime.setMinimized(not Runtime.minimized)
    end, {"hide", "show", "toggle", "main"})
    registerCommand("Center Main Window", "Interface", "Coloca la ventana principal en el centro.", function()
        Main.Position = UDim2.fromScale(0.5, 0.5)
    end, {"center", "recenter", "position"})
end

NEXUS3.n3OriginalApplyConfigSnapshot = applyConfigSnapshot
applyConfigSnapshot = function(snapshot)
    local ok, result = NEXUS3.n3OriginalApplyConfigSnapshot(snapshot)
    if ok then
        Config.themeTransparency = NEXUS3.n3Clamp(Config.themeTransparency, 0, 0.55, 0)
        Config.windowScale = NEXUS3.n3Clamp(Config.windowScale, 0.65, 1.1, 1)
        Main.BackgroundTransparency = Config.themeTransparency
        Content.BackgroundTransparency = Config.themeTransparency
        Sidebar.BackgroundTransparency = Config.themeTransparency
        Scale.Scale = math.clamp(NEXUS3.deviceScale * Config.windowScale, 0.45, 1.1)
        NEXUS3.n3ApplyThemeToWorkspace()
    end
    return ok, result
end

NEXUS3.n3UpdateResponsiveScale = function()
    local camera = workspace.CurrentCamera
    if not camera then
        return
    end
    local viewport = camera.ViewportSize
    if viewport.X < 650 or viewport.Y < 500 then
        NEXUS3.deviceScale = math.clamp(math.min(viewport.X / 620, viewport.Y / 470), 0.48, 0.92)
    else
        NEXUS3.deviceScale = 1
    end
    Scale.Scale = math.clamp(NEXUS3.deviceScale * (Config.windowScale or 1), 0.45, 1.1)
end

NEXUS3.n3Initialize = function()
    Config.language = Config.language or "es"
    Config.favorites = type(Config.favorites) == "table" and Config.favorites or {}
    NEXUS3.n3LoadFavorites()
    Config.workspaceLayouts = type(Config.workspaceLayouts) == "table" and Config.workspaceLayouts or {}
    Config.workspaceNotes = NEXUS3.n3Text(Config.workspaceNotes, "")
    Config.themeTransparency = NEXUS3.n3Clamp(Config.themeTransparency, 0, 0.55, 0)
    Config.windowScale = NEXUS3.n3Clamp(Config.windowScale, 0.65, 1.1, 1)
    Config.safeMode = Config.safeMode == true
    Config.language = Config.language == "en" and "en" or "es"
    NEXUS3.currentLanguage = Config.language
    NEXUS3.n3LoadSafeModeFlag()
    NEXUS3.n3BeginSession()
    NEXUS3.n3CreateWorkspaceWindows()
    NEXUS3.n3BuildAllPages()
    NEXUS3.n3RegisterCommands()
    NEXUS3.n3AddQuickAccessCommands()
    if NEXUS3.refreshCommands then
        NEXUS3.refreshCommands()
    end
    NEXUS3.n3ConfigureNavigation()
    NEXUS3.n3PatchNavigationAliases()
    NEXUS3.n3PatchTabButtons()
    NEXUS3.n3ApplyThemeToWorkspace()
    NEXUS3.n3UpdateResponsiveScale()
    if workspace.CurrentCamera then
        track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(NEXUS3.n3UpdateResponsiveScale))
    end
    track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        task.defer(NEXUS3.n3UpdateResponsiveScale)
    end))
    Scale.Scale = math.clamp(NEXUS3.deviceScale * Config.windowScale, 0.45, 1.1)
    Main.BackgroundTransparency = Config.themeTransparency
    Content.BackgroundTransparency = Config.themeTransparency
    Sidebar.BackgroundTransparency = Config.themeTransparency
    NEXUS3.n3PushLog("INFO", "NEXUS 4.0", "Workspace, performance and recovery systems ready.")
    notify("NEXUS 4.0", "Workspace and advanced systems initialized.", 3)
end

NEXUS3.n3Initialize()
if Runtime.setLoadingProgress then Runtime.setLoadingProgress(0.88, "Aplicando ajustes y ventanas...") end
if Runtime.finishLoading then Runtime.finishLoading() end

-- Persist session state on GUI destruction.
ScreenGui.Destroying:Connect(function()
    NEXUS3.n3CloseSession()
    if Runtime.alive then
        Runtime.alive = false
        Runtime.antiIdle = false
        disconnectAll()
    end
end)

track(RunService.Heartbeat:Connect(function()
    if not Runtime.alive then
        return
    end
    NEXUS3.n3AppendSample()
    local now = os.clock()
    if now - NEXUS3.lastPersist >= NEXUS3.sessionPersistInterval then
        NEXUS3.lastPersist = now
        NEXUS3.n3UpdateActiveSession(nil)
    end
    if NEXUS3.refreshPerformance and now - (NEXUS3.lastUiRefresh or 0) >= 1 then
        NEXUS3.lastUiRefresh = now
        NEXUS3.n3SafeCall("PerformanceRefresh", NEXUS3.refreshPerformance)
    end
    if NEXUS3.refreshDashboard and now - (NEXUS3.lastDashboardRefresh or 0) >= 1.5 then
        NEXUS3.lastDashboardRefresh = now
        NEXUS3.n3SafeCall("DashboardRefresh", NEXUS3.refreshDashboard)
    end
    if NEXUS3.windowPerformanceRefresh and now - (NEXUS3.lastWidgetRefresh or 0) >= 1 then
        NEXUS3.lastWidgetRefresh = now
        NEXUS3.n3SafeCall("PerformanceWidgetRefresh", NEXUS3.windowPerformanceRefresh)
    end
    if NEXUS3.refreshSessionClock and now - (NEXUS3.lastSessionClock or 0) >= 2 then
        NEXUS3.lastSessionClock = now
        NEXUS3.n3SafeCall("SessionClockRefresh", NEXUS3.refreshSessionClock)
    end
    if NEXUS3.refreshWindowNotifications and now - (NEXUS3.lastNotificationWidgetRefresh or 0) >= 2 then
        NEXUS3.lastNotificationWidgetRefresh = now
        local notificationWindow = NEXUS3.workspaceWindows.Notifications
        if notificationWindow and notificationWindow.root.Visible then
            NEXUS3.n3SafeCall("NotificationWidgetRefresh", NEXUS3.refreshWindowNotifications)
        end
    end
    if NEXUS3.refreshConsole and now - (NEXUS3.lastConsoleRefresh or 0) >= 2 then
        NEXUS3.lastConsoleRefresh = now
        local consolePage = NEXUS3.pages and NEXUS3.pages.console
        if consolePage and consolePage.Visible then
            NEXUS3.n3SafeCall("ConsoleRefresh", NEXUS3.refreshConsole)
        end
    end
end))

-- Add new settings to the original persistence flow. Backups are created
-- only when an existing settings file can be read, preventing empty backups.
NEXUS3.n3OriginalSaveConfig = saveConfig
saveConfig = function()
    if type(isfile) == "function" and type(readfile) == "function" then
        local exists = false
        pcall(function()
            exists = isfile(CONFIG_FILE)
        end)
        if exists then
            local previous = NEXUS3.n3SafeRead(CONFIG_FILE)
            if previous and #previous <= 250000 then
                NEXUS3.n3EnsureDirectory("NEXUS")
                NEXUS3.n3EnsureDirectory(NEXUS3.n3BackupFolder())
                NEXUS3.n3SafeWrite(NEXUS3.n3BackupFolder() .. "/pre_save_" .. tostring(os.time()) .. "_" .. string.sub(HttpService:GenerateGUID(false), 1, 8) .. ".json", previous)
            end
        end
    end
    local ok = NEXUS3.n3OriginalSaveConfig()
    if ok then
        NEXUS3.n3SavePlaceProfile()
    end
    return ok
end

-- A safe, explicit API for other local NEXUS modules. It only exposes UI,
-- settings, diagnostics and persistence helpers - never remote exploit calls.
NEXUS3.api = {
    Version = NEXUS3.version,
    GetStats = NEXUS3.n3CurrentStats,
    GetSamples = function() return NEXUS3.n3Copy(NEXUS3.samples) end,
    PushNotification = NEXUS3.n3PushNotification,
    GetUnreadNotifications = NEXUS3.n3UnreadNotifications,
    ClearNotifications = NEXUS3.n3ClearNotifications,
    IsFavorite = NEXUS3.n3IsFavorite,
    ToggleFavorite = NEXUS3.n3ToggleFavorite,
    PersistFavorites = NEXUS3.n3PersistFavorites,
    RunCommand = NEXUS3.n3RunCommand,
    SaveWorkspace = NEXUS3.n3SaveWorkspaceLayout,
    RestoreWorkspace = NEXUS3.n3RestoreWorkspaceLayout,
    ResetWorkspace = NEXUS3.n3ResetWorkspaceLayout,
    ApplyWorkspacePreset = NEXUS3.n3ApplyWorkspacePreset,
    OpenWorkspaceWindow = NEXUS3.n3OpenWorkspaceWindow,
    SavePlaceProfile = NEXUS3.n3SavePlaceProfile,
    LoadPlaceProfile = NEXUS3.n3LoadPlaceProfile,
    CreateBackup = NEXUS3.n3BackupCurrentConfig,
    ListBackups = NEXUS3.n3ListBackups,
    RestoreBackup = NEXUS3.n3RestoreBackup,
    ExportSettings = NEXUS3.n3ExportCurrentSettings,
    ImportSettings = NEXUS3.n3ImportSettings,
    SetSafeMode = NEXUS3.n3SetSafeMode,
    SetLanguage = NEXUS3.n3SetLanguage,
    GetSessionHistory = function() return NEXUS3.n3Copy(NEXUS3.sessions) end,
    FormatDuration = NEXUS3.n3FormatDuration,
}

if type(_G) == "table" then
_G.NEXUS_ControlSuite = {
    Version = NEXUS3.version,
    API = NEXUS3.api,
    Shutdown = function()
        if Runtime.alive then
            Runtime.alive = false
            Runtime.antiIdle = false
            NEXUS3.n3CloseSession()
            if workspace.CurrentCamera then
                workspace.CurrentCamera.FieldOfView = Runtime.originalFov
            end
            disconnectAll()
            if ScreenGui and ScreenGui.Parent then
                ScreenGui:Destroy()
            end
        end
    end,
}
end

NEXUS3.n3PushLog("INFO", "Startup", "NEXUS Control Suite 3.0 ready.")

