--[[
	▄▀█ █▀▀ ▀█▀ █░█ █▀▀ █▀█
	█▀█ ██▄ ░█░ █▀█ ██▄ █▀▄
	AETHER HUB  ·  v1.0  ·  Delta / Luau
	Estilo: neón oscuro, acento dinámico, re-tematizable en caliente
]]

if getgenv().AetherHubUnload then pcall(getgenv().AetherHubUnload) end

local Players       = game:GetService("Players")
local UIS           = game:GetService("UserInputService")
local Tween         = game:GetService("TweenService")
local RunService    = game:GetService("RunService")
local Lighting      = game:GetService("Lighting")
local VirtualUser   = game:GetService("VirtualUser")
local HttpService   = game:GetService("HttpService")
local Teleport      = game:GetService("TeleportService")

local LP            = Players.LocalPlayer
local CONFIG_PATH   = "AetherHub/config.json"
local Conns         = {}
local ThemeTargets  = {}
local AlphaTargets  = {}
local Setters       = {}
local HIGHLIGHTS    = {}

local Theme = {
	accent      = Color3.fromRGB(150, 100, 255),
	bg          = Color3.fromRGB(12, 12, 16),
	panel       = Color3.fromRGB(19, 19, 25),
	panel2      = Color3.fromRGB(26, 26, 34),
	stroke      = Color3.fromRGB(44, 44, 58),
	text        = Color3.fromRGB(238, 238, 246),
	dim         = Color3.fromRGB(138, 138, 160),
	danger      = Color3.fromRGB(255, 88, 88),
	transparency = 0.04,
}

local State = {
	fly = false, flySpeed = 60, speed = 16, jump = 50,
	infJump = false, noclip = false, antiAfk = false,
	fullbright = false, esp = false, fov = 70,
	accent = "#9664FF", transparency = 0.04,
}

local function cn(sig, fn)
	local c = sig:Connect(fn); Conns[#Conns + 1] = c; return c
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do if k ~= "Parent" then o[k] = v end end
	if parent then o.Parent = parent end
	return o
end

local function theme(obj, prop, key)
	ThemeTargets[#ThemeTargets + 1] = { obj = obj, prop = prop, key = key }
	obj[prop] = Theme[key]
end

local function alpha(obj, prop, base)
	AlphaTargets[#AlphaTargets + 1] = { obj = obj, prop = prop, base = base }
	obj[prop] = math.clamp(base + Theme.transparency * (1 - base), 0, 1)
end

local function ApplyTheme()
	for _, t in ipairs(ThemeTargets) do pcall(function() t.obj[t.prop] = Theme[t.key] end) end
	for _, a in ipairs(AlphaTargets) do
		pcall(function() a.obj[a.prop] = math.clamp(a.base + Theme.transparency * (1 - a.base), 0, 1) end)
	end
	for _, h in pairs(HIGHLIGHTS) do pcall(function() h.FillColor = Theme.accent end) end
end

local function corner(obj, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, obj) end
local function stroke(obj, key, th)
	local s = new("UIStroke", { Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, obj)
	theme(s, "Color", key or "stroke"); return s
end

---------------------------------------------------------------------
-- GUI raíz
---------------------------------------------------------------------
local Gui = new("ScreenGui", {
	Name = "AetherHub", ResetOnSpawn = false, IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
})
local okGui = pcall(function()
	Gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
end)
if not okGui then Gui.Parent = LP:WaitForChild("PlayerGui") end

---------------------------------------------------------------------
-- Notificaciones
---------------------------------------------------------------------
local NotifHolder = new("Frame", {
	Size = UDim2.new(0, 250, 0, 400), Position = UDim2.new(1, -266, 1, -420),
	BackgroundTransparency = 1, ZIndex = 500,
}, Gui)
new("UIListLayout", { Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }, NotifHolder)

local function notify(title, body)
	local card = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1 }, NotifHolder)
	corner(card, 10)
	local bg = new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0.06 }, card)
	corner(bg, 10); alpha(bg, "BackgroundTransparency", 0.06); stroke(bg, "stroke")
	local bar = new("Frame", { Size = UDim2.new(0, 3, 0.7, 0), Position = UDim2.new(0, 8, 0.15, 0) }, card)
	corner(bar, 2); theme(bar, "BackgroundColor3", "accent")
	local t = new("TextLabel", {
		Size = UDim2.new(1, -24, 0, 18), Position = UDim2.new(0, 18, 0, 8),
		BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left, Text = title,
	}, card)
	theme(t, "TextColor", "accent")
	local b = new("TextLabel", {
		Size = UDim2.new(1, -24, 0, 22), Position = UDim2.new(0, 18, 0, 26),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Text = body,
	}, card)
	theme(b, "TextColor", "dim")
	card.Position = UDim2.new(1, 40, 0, 0)
	Tween:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 0) }):Play()
	task.delay(4, function()
		Tween:Create(card, TweenInfo.new(0.25), { Position = UDim2.new(1, 40, 0, 0) }):Play()
		task.wait(0.3); card:Destroy()
	end)
end

---------------------------------------------------------------------
-- Factores de UI
---------------------------------------------------------------------
local function makeToggle(parent, default, callback)
	local state = default
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 }, parent)
	local pill = new("Frame", { Size = UDim2.new(0, 44, 0, 22), Position = UDim2.new(1, -48, 0.5, -11) }, row)
	corner(pill, 11); stroke(pill, "stroke", 1)
	local knob = new("Frame", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(0, 2, 0.5, -9) }, pill)
	corner(knob, 9); knob.BackgroundColor3 = Color3.fromRGB(235, 235, 240)

	local function render(anim)
		local goal = state and UDim2.new(0, 22, 0, 2) or UDim2.new(0, 22, 0, 2)
		local target = state and UDim2.new(0, 22, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
		local col = state and Theme.accent or Theme.panel2
		if anim then
			Tween:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = target }):Play()
			Tween:Create(pill, TweenInfo.new(0.18), { BackgroundColor3 = col }):Play()
		else
			knob.Position = target; pill.BackgroundColor3 = col
		end
	end

	pill.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			state = not state; render(true); callback(state)
		end
	end)
	render(false)
	return { set = function(v) state = v; render(true); callback(v) end, get = function() return state end }
end

local function makeSlider(parent, min, max, default, suffix, callback)
	local val = default
	local row = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 }, parent)
	local label = new("TextLabel", {
		Size = UDim2.new(1, -56, 0, 16), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}, row)
	theme(label, "TextColor", "dim")
	local read = new("TextLabel", {
		Size = UDim2.new(0, 50, 0, 16), Position = UDim2.new(1, -50, 0, 0), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	theme(read, "TextColor", "accent")

	local track = new("Frame", { Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 0, 26) }, row)
	corner(track, 3); alpha(track, "BackgroundTransparency", 0.5)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, 0) }, track)
	corner(fill, 3); theme(fill, "BackgroundColor3", "accent")
	local hit = new("Frame", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0.5, -9), BackgroundTransparency = 1 }, row)

	local function render()
		local p = (val - min) / (max - min)
		fill.Size = UDim2.new(p, 0, 1, 0)
		read.Text = tostring(math.floor(val * 10) / 10) .. (suffix or "")
	end

	local dragging = false
	local function apply(input)
		local rel = math.clamp((input.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		val = min + (max - min) * rel
		render(); callback(val)
	end
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true; apply(i)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then apply(i) end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	render()
	return { set = function(v) val = v; render(); callback(v) end, get = function() return val end }
end

local function makeSection(parent, title)
	local l = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 10, Text = string.upper(title),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	theme(l, "TextColor", "accent")
	return l
end

local function makeButton(parent, text, danger, callback)
	local b = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 0.85, AutoButtonColor = false,
		Font = Enum.Font.GothamMedium, TextSize = 12, Text = text, TextColor3 = Theme.text,
	}, parent)
	corner(b, 8); stroke(b, danger and "danger" or "stroke")
	if danger then theme(b, "TextColor", "danger") else theme(b, "TextColor", "text") end
	alpha(b, "BackgroundTransparency", 0.85)
	b.MouseEnter:Connect(function()
		Tween:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 0.7 }):Play()
	end)
	b.MouseLeave:Connect(function()
		Tween:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 0.85 }):Play()
	end)
	b.MouseButton1Click:Connect(callback)
	return b
end

---------------------------------------------------------------------
-- Ventana principal
---------------------------------------------------------------------
local Main = new("Frame", {
	Size = UDim2.new(0, 640, 0, 420), Position = UDim2.new(0.5, -320, 0.5, -210),
	BackgroundTransparency = 0.04, ClipsDescendants = true, Visible = false,
}, Gui)
corner(Main, 14); stroke(Main, "stroke"); alpha(Main, "BackgroundTransparency", 0.04)
theme(Main, "BackgroundColor3", "bg")

local Glow = new("Frame", {
	Size = UDim2.new(0, 320, 0, 320), Position = UDim2.new(0, -120, 0, -160),
	BackgroundTransparency = 1, ZIndex = 0,
}, Main)
corner(Glow, 160)
local GlowGrad = new("UIGradient", {
	Color = ColorSequence.new(Theme.accent, Theme.bg),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 1) }),
	Rotation = 45,
}, Glow)

-- Header
local Header = new("Frame", {
	Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1,
}, Main)
new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0.75 }, Header)
new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0.75 }, Header).BackgroundColor3 = Theme.stroke

local Title = new("TextLabel", {
	Size = UDim2.new(0, 260, 0, 20), Position = UDim2.new(0, 20, 0, 10), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack, TextSize = 15, Text = "AETHER", TextXAlignment = Enum.TextXAlignment.Left,
}, Header)
theme(Title, "TextColor", "accent")
local Sub = new("TextLabel", {
	Size = UDim2.new(0, 260, 0, 12), Position = UDim2.new(0, 21, 0, 28), BackgroundTransparency = 1,
	Font = Enum.Font.Gotham, TextSize = 10, Text = "hub · v1.0 · delta", TextXAlignment = Enum.TextXAlignment.Left,
}, Header)
theme(Sub, "TextColor", "dim")

local function headerBtn(x, glyph, cb)
	local b = new("TextButton", {
		Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0, 11), BackgroundTransparency = 0.9,
		Font = Enum.Font.GothamBold, TextSize = 13, Text = glyph, TextColor3 = Theme.dim,
	}, Header)
	corner(b, 7); stroke(b, "stroke"); alpha(b, "BackgroundTransparency", 0.9); theme(b, "TextColor", "dim")
	b.MouseEnter:Connect(function() Tween:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 0.7 }):Play() end)
	b.MouseLeave:Connect(function() Tween:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 0.9 }):Play() end)
	b.MouseButton1Click:Connect(cb)
	return b
end

-- Body: sidebar + contenido
local Sidebar = new("Frame", {
	Size = UDim2.new(0, 148, 1, -48), Position = UDim2.new(0, 0, 0, 48),
	BackgroundTransparency = 1,
}, Main)
new("Frame", { Size = UDim2.new(0, 1, 1, -24), Position = UDim2.new(0, 148, 0, 12), BackgroundTransparency = 0.8 }, Sidebar).BackgroundColor3 = Theme.stroke
local TabList = new("Frame", { Size = UDim2.new(1, -16, 1, -16), Position = UDim2.new(0, 8, 0, 8), BackgroundTransparency = 1 }, Sidebar)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, TabList)

local Content = new("ScrollingFrame", {
	Size = UDim2.new(1, -168, 1, -64), Position = UDim2.new(0, 160, 0, 56),
	BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.accent,
	CanvasSize = UDim2.new(0, 0, 0, 0), BorderSizePixel = 0,
}, Main)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, Content)
Content.ChildAdded:Connect(function() task.defer(function()
	Content.CanvasSize = UDim2.new(0, 0, 0, Content.UIListLayout.AbsoluteContentSize.Y + 20)
end) end)

local Tabs, ActiveTab = {}, nil
local function makeTab(name, order)
	local btn = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, AutoButtonColor = false,
		Font = Enum.Font.GothamMedium, TextSize = 12, Text = name,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.dim,
	}, TabList)
	btn.LayoutOrder = order
	local pad = new("Frame", { Size = UDim2.new(0, 3, 0, 0), BackgroundTransparency = 1 }, btn)
	local marker = new("Frame", { Size = UDim2.new(0, 3, 0, 0), Position = UDim2.new(0, 0, 0.5, 0) }, btn)
	corner(marker, 2); theme(marker, "BackgroundColor3", "accent")
	new("UIPadding", { PaddingLeft = UDim.new(0, 12) }, btn)
	theme(btn, "TextColor", "dim")

	local page = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, Visible = false }, Content)
	new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	local pg = new("UISizeConstraint", {}, page)

	Tabs[name] = { btn = btn, page = page, marker = marker }

	btn.MouseEnter:Connect(function()
		if ActiveTab ~= name then Tween:Create(btn, TweenInfo.new(0.12), { TextColor3 = Theme.text }):Play() end
	end)
	btn.MouseLeave:Connect(function()
		if ActiveTab ~= name then Tween:Create(btn, TweenInfo.new(0.12), { TextColor3 = Theme.dim }):Play() end
	end)
	btn.MouseButton1Click:Connect(function() SelectTab(name) end)
	return page
end

function SelectTab(name)
	ActiveTab = name
	for n, t in pairs(Tabs) do
		local on = n == name
		t.page.Visible = on
		t.marker.Size = on and UDim2.new(0, 3, 0, 18) or UDim2.new(0, 3, 0, 0)
		Tween:Create(t.btn, TweenInfo.new(0.12), { TextColor3 = on and Theme.accent or Theme.dim }):Play()
		t.btn.BackgroundTransparency = on and 0.9 or 1
	end
end

---------------------------------------------------------------------
-- Pestañas
---------------------------------------------------------------------
local pMovement = makeTab("Movimiento", 1)
local pPlayer   = makeTab("Jugador", 2)
local pVisual   = makeTab("Visuales", 3)
local pWorld    = makeTab("Mundo", 4)
local pCredits  = makeTab("Créditos", 5)
local pSettings = makeTab("Ajustes", 6)

---------------------------------------------------------------------
-- Fly
---------------------------------------------------------------------
local Fly = { on = false, bv = nil, bg = nil, conn = nil }
local function stopFly()
	Fly.on = false
	if Fly.conn then Fly.conn:Disconnect(); Fly.conn = nil end
	if Fly.bv then Fly.bv:Destroy(); Fly.bv = nil end
	if Fly.bg then Fly.bg:Destroy(); Fly.bg = nil end
	local ch = LP.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if hum then hum.PlatformStand = false end
end

local function startFly()
	local ch = LP.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end
	Fly.on = true
	hum.PlatformStand = true
	local bv = new("BodyVelocity", { MaxForce = Vector3.new(1e5, 1e5, 1e5), P = 1500, Velocity = Vector3.zero }, hrp)
	local bg = new("BodyGyro", { MaxTorque = Vector3.new(1e5, 1e5, 1e5), P = 1500, D = 100, CFrame = hrp.CFrame }, hrp)
	Fly.bv, Fly.bg = bv, bg
	Fly.conn = RunService.RenderStepped:Connect(function()
		if not hrp.Parent then stopFly(); return end
		local cam = workspace.CurrentCamera
		local dir = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.new(0, 1, 0) end
		bv.Velocity = dir.Magnitude > 0 and dir.Unit * State.flySpeed or Vector3.zero
		bg.CFrame = cam.CFrame
	end)
end

---------------------------------------------------------------------
-- Fullbright / ESP / Anti-AFK
---------------------------------------------------------------------
local LightBackup = nil
local function setFullbright(on)
	if on then
		LightBackup = {
			Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
			Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
			GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd,
		}
		Lighting.Brightness = 2.4; Lighting.ClockTime = 14
		Lighting.Ambient = Color3.fromRGB(150, 150, 165)
		Lighting.OutdoorAmbient = Color3.fromRGB(160, 160, 180)
		Lighting.GlobalShadows = false; Lighting.FogEnd = 1e6
	elseif LightBackup then
		for k, v in pairs(LightBackup) do pcall(function() Lighting[k] = v end) end
		LightBackup = nil
	end
end

local function clearESP()
	for _, h in pairs(HIGHLIGHTS) do pcall(function() h:Destroy() end) end
	HIGHLIGHTS = {}
end

local function refreshESP()
	clearESP()
	if not State.esp then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP and plr.Character then
			local hl = Instance.new("Highlight")
			hl.FillColor = Theme.accent; hl.FillTransparency = 0.6
			hl.OutlineColor = Theme.accent; hl.OutlineTransparency = 0
			hl.Adornee = plr.Character; hl.Parent = plr.Character
			HIGHLIGHTS[plr.UserId] = hl
		end
	end
end

local noclipConn
local function setNoclip(on)
	if on then
		noclipConn = RunService.Stepped:Connect(function()
			local ch = LP.Character
			if ch then
				for _, p in ipairs(ch:GetDescendants()) do
					if p:IsA("BasePart") then p.CanCollide = false end
				end
			end
		end)
	elseif noclipConn then noclipConn:Disconnect(); noclipConn = nil end
end

local function applyChar(ch)
	local hum = ch:WaitForChild("Humanoid", 5)
	if not hum then return end
	hum.WalkSpeed = State.speed
	hum.JumpPower = State.jump
	hum.UseJumpPower = true
	if State.esp then task.delay(0.4, refreshESP) end
end

cn(LP.CharacterAdded, function(ch) task.delay(0.6, function() applyChar(ch) end) end)

cn(UIS.JumpRequest, function()
	if State.infJump then
		local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end)

cn(LP.Idled, function()
	if State.antiAfk then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end)

cn(Players.PlayerAdded, function() if State.esp then task.delay(1, refreshESP) end end)
cn(Players.PlayerRemoving, function(p)
	if HIGHLIGHTS[p.UserId] then HIGHLIGHTS[p.UserId]:Destroy(); HIGHLIGHTS[p.UserId] = nil end
end)

---------------------------------------------------------------------
-- Contenido: Movimiento
---------------------------------------------------------------------
makeSection(pMovement, "Vuelo")
makeToggle(pMovement, false, function(v)
	if v then startFly() else stopFly() end
	State.fly = v
	notify("Vuelo", v and "Activado" or "Desactivado")
end)
makeSlider(pMovement, 10, 400, 60, " u/s", function(v) State.flySpeed = v end)

makeSection(pMovement, "Velocidad")
local speedSlider = makeSlider(pMovement, 16, 350, 16, " ws", function(v)
	State.speed = v
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = v end
end)

makeSection(pMovement, "Salto")
local jumpSlider = makeSlider(pMovement, 50, 500, 50, " jp", function(v)
	State.jump = v
	local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.JumpPower = v; hum.UseJumpPower = true end
end)

makeToggle(pMovement, false, function(v)
	State.infJump = v
	if v then notify("Salto infinito", "Activado") end
end)

makeToggle(pMovement, false, function(v)
	State.noclip = v; setNoclip(v)
end)

---------------------------------------------------------------------
-- Contenido: Jugador
---------------------------------------------------------------------
makeSection(pPlayer, "Anti-AFK")
makeToggle(pPlayer, false, function(v)
	State.antiAfk = v
	notify("Anti-AFK", v and "Bypass activo" or "Desactivado")
end)

makeSection(pPlayer, "Acciones")
makeButton(pPlayer, "Reaparecer", false, function()
	local ch = LP.Character
	if ch and ch:FindFirstChildOfClass("Humanoid") then ch:FindFirstChildOfClass("Humanoid"):TakeDamage(0) end
	notify("Personaje", "Reapareciendo")
end)

makeButton(pPlayer, "Congelar / Descongelar", false, function()
	local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = not hrp.Anchored
		notify("Físicas", hrp.Anchored and "Congelado" or "Libre")
	end
end)

makeButton(pPlayer, "Rejoin al servidor", false, function()
	notify("Servidor", "Reconectando…")
	task.wait(0.6)
	pcall(function() Teleport:Teleport(game.PlaceId, LP) end)
end)

---------------------------------------------------------------------
-- Contenido: Visuales
---------------------------------------------------------------------
makeSection(pVisual, "Iluminación")
makeToggle(pVisual, false, function(v)
	State.fullbright = v; setFullbright(v)
end)

makeSection(pVisual, "Jugadores")
makeToggle(pVisual, false, function(v)
	State.esp = v; refreshESP()
	notify("ESP", v and "Resaltado activo" or "Apagado")
end)

makeSection(pVisual, "Cámara")
makeSlider(pVisual, 40, 120, 70, "°", function(v)
	State.fov = v
	local cam = workspace.CurrentCamera
	if cam then cam.FieldOfView = v end
end)

---------------------------------------------------------------------
-- Contenido: Mundo
---------------------------------------------------------------------
makeSection(pWorld, "Teleport")
makeButton(pWorld, "Ir al spawn", false, function()
	local ch = LP.Character
	if not ch then return end
	local sp = workspace:FindFirstChildOfClass("SpawnLocation")
	local cf = sp and (sp.CFrame + Vector3.new(0, 4, 0)) or CFrame.new(0, 60, 0)
	ch:PivotTo(cf)
	notify("Teleport", "Spawn")
end)

local PlayerList = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 }, pWorld)
new("UIListLayout", { Padding = UDim.new(0, 6) }, PlayerList)
PlayerList.ChildAdded:Connect(function() task.defer(function()
	PlayerList.Size = UDim2.new(1, 0, 0, PlayerList.UIListLayout.AbsoluteContentSize.Y)
end) end)

local function renderPlayerList()
	for _, c in ipairs(PlayerList:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LP then
			local b = new("TextButton", {
				Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 0.9, AutoButtonColor = false,
				Font = Enum.Font.Gotham, TextSize = 11, Text = "→  " .. plr.Name,
				TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme.text,
			}, PlayerList)
			corner(b, 7); stroke(b, "stroke"); alpha(b, "BackgroundTransparency", 0.9)
			new("UIPadding", { PaddingLeft = UDim.new(0, 10) }, b)
			b.MouseButton1Click:Connect(function()
				local ch = plr.Character
				local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
				local my = LP.Character
				if hrp and my then my:PivotTo(hrp.CFrame + Vector3.new(0, 3, 0)); notify("Teleport", plr.Name) end
			end)
		end
	end
	PlayerList.Size = UDim2.new(1, 0, 0, PlayerList.UIListLayout.AbsoluteContentSize.Y)
end

makeSection(pWorld, "Lista de jugadores")
renderPlayerList()
makeButton(pWorld, "Actualizar lista", false, renderPlayerList)

---------------------------------------------------------------------
-- Contenido: Créditos
---------------------------------------------------------------------
local CreditBox = new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 0.9 }, pCredits)
corner(CreditBox, 10); stroke(CreditBox, "stroke"); alpha(CreditBox, "BackgroundTransparency", 0.9)
local CredTitle = new("TextLabel", {
	Size = UDim2.new(1, -24, 0, 22), Position = UDim2.new(0, 14, 0, 12), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack, TextSize = 14, Text = "AETHER HUB", TextXAlignment = Enum.TextXAlignment.Left,
}, CreditBox)
theme(CredTitle, "TextColor", "accent")
local CredBody = new("TextLabel", {
	Size = UDim2.new(1, -28, 0, 90), Position = UDim2.new(0, 14, 0, 40), BackgroundTransparency = 1,
	Font = Enum.Font.Gotham, TextSize = 11, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Framework de UI + suite de funciones escrita a mano.\nEstilo neón, tema en caliente, config persistente.\nHecho para Delta · Luau.",
}, CreditBox)
theme(CredBody, "TextColor", "dim")

makeButton(pCredits, "Copiar discord del hub", false, function()
	pcall(function() setclipboard("discord.gg/aetherhub") end)
	notify("Portapapeles", "discord.gg/aetherhub")
end)

makeButton(pCredits, "Copiar versión", false, function()
	pcall(function() setclipboard("AetherHub v1.0") end)
	notify("Portapapeles", "AetherHub v1.0")
end)

---------------------------------------------------------------------
-- Contenido: Ajustes
---------------------------------------------------------------------
makeSection(pSettings, "Acento")

local Presets = {
	"#9664FF", "#4FC3FF", "#3DFFA8", "#FFD166",
	"#FF6B9D", "#FF4D4D", "#B4B4C8", "#00E5C0",
}

local PresetGrid = new("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1 }, pSettings)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, PresetGrid)

for _, hex in ipairs(Presets) do
	local c = Color3.fromHex(hex)
	local b = new("TextButton", { Size = UDim2.new(0, 26, 0, 26), BackgroundColor3 = c, Text = "" }, PresetGrid)
	corner(b, 8); stroke(b, "stroke")
	b.MouseButton1Click:Connect(function()
		Theme.accent = c; State.accent = hex; ApplyTheme()
		notify("Tema", hex)
	end)
end

local HexRow = new("Frame", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1 }, pSettings)
local HexBox = new("TextBox", {
	Size = UDim2.new(0, 110, 1, 0), BackgroundTransparency = 0.88, PlaceholderText = "#RRGGBB",
	Font = Enum.Font.Code, TextSize = 12, Text = "", ClearTextOnFocus = false, TextColor3 = Theme.text,
}, HexRow)
corner(HexBox, 8); stroke(HexBox, "stroke"); alpha(HexBox, "BackgroundTransparency", 0.88)
HexBox.FocusLost:Connect(function()
	local h = HexBox.Text:gsub("%s", "")
	if #h == 6 or #h == 7 then
		pcall(function()
			local col = Color3.fromHex(h:sub(1, 1) == "#" and h or "#" .. h)
			Theme.accent = col; State.accent = h; ApplyTheme(); notify("Tema", "Acento aplicado")
		end)
	end
end)

makeSection(pSettings, "Interfaz")
makeSlider(pSettings, 0, 0.85, 0.04, "", function(v)
	Theme.transparency = v; State.transparency = v; ApplyTheme()
end)

makeSection(pSettings, "Configuración")
makeButton(pSettings, "Guardar configuración", false, function()
	local data = HttpService:JSONEncode(State)
	local ok = pcall(function() writefile(CONFIG_PATH, data) end)
	notify("Config", ok and "Guardada en disco" or "Sin acceso a disco")
end)

makeButton(pSettings, "Cargar configuración", false, function()
	local ok, raw = pcall(function() return readfile(CONFIG_PATH) end)
	if not ok or not raw then return notify("Config", "No existe archivo") end
	local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not ok2 or type(data) ~= "table" then return notify("Config", "Archivo inválido") end
	for k, v in pairs(data) do
		if Setters[k] then pcall(Setters[k], v) end
	end
	notify("Config", "Cargada")
end)

makeButton(pSettings, "Restablecer", true, function()
	pcall(function() delfile(CONFIG_PATH) end)
	State.speed = 16; State.jump = 50; State.flySpeed = 60; State.fov = 70
	State.accent = "#9664FF"; State.transparency = 0.04
	Theme.accent = Color3.fromHex("#9664FF"); Theme.transparency = 0.04
	ApplyTheme()
	speedSlider.set(16); jumpSlider.set(50)
	local cam = workspace.CurrentCamera
	if cam then cam.FieldOfView = 70 end
	notify("Config", "Restablecida")
end)

makeButton(pSettings, "Desvincular script", true, function()
	if getgenv().AetherHubUnload then getgenv().AetherHubUnload() end
end)

---------------------------------------------------------------------
-- Setters para carga de config
---------------------------------------------------------------------
Setters.speed = function(v) speedSlider.set(v) end
Setters.jump = function(v) jumpSlider.set(v) end
Setters.flySpeed = function(v) State.flySpeed = v end
Setters.accent = function(v)
	pcall(function()
		Theme.accent = Color3.fromHex(v); ApplyTheme()
	end)
end
Setters.transparency = function(v) Theme.transparency = v; ApplyTheme() end

---------------------------------------------------------------------
-- Minimizar / cerrar
---------------------------------------------------------------------
local Pill = new("TextButton", {
	Size = UDim2.new(0, 128, 0, 34), Position = UDim2.new(0, 20, 0, 20),
	BackgroundTransparency = 0.05, Visible = false, AutoButtonColor = false,
	Font = Enum.Font.GothamBold, TextSize = 12, Text = "AETHER  ▸",
}, Gui)
corner(Pill, 10); stroke(Pill, "stroke"); alpha(Pill, "BackgroundTransparency", 0.05)
theme(Pill, "BackgroundColor3", "panel"); theme(Pill, "TextColor", "accent")

Pill.MouseButton1Click:Connect(function()
	Pill.Visible = false
	Main.Visible = true
	Main.Size = UDim2.new(0, 600, 0, 380)
	Tween:Create(Main, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 640, 0, 420),
	}):Play()
end)

headerBtn(-34, "—", function()
	Main.Visible = false
	Pill.Visible = true
end)
headerBtn(-66, "✕", function()
	if getgenv().AetherHubUnload then getgenv().AetherHubUnload() end
end)

-- Drag
do
	local dragging, startPos, startInput
	Header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true; startInput = i.Position; startPos = Main.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
end

---------------------------------------------------------------------
-- Keybind (RightShift)
---------------------------------------------------------------------
cn(UIS.InputBegan, function(i, gp)
	if gp then return end
	if i.KeyCode == Enum.KeyCode.RightShift then
		if Main.Visible then
			Main.Visible = false; Pill.Visible = true
		else
			Pill.Visible = false; Main.Visible = true
		end
	end
end)

---------------------------------------------------------------------
-- Unload
---------------------------------------------------------------------
local function Unload()
	pcall(stopFly)
	pcall(function() setNoclip(false) end)
	pcall(function() setFullbright(false) end)
	pcall(clearESP)
	for _, c in ipairs(Conns) do pcall(function() c:Disconnect() end) end
	Conns = {}
	pcall(function() Gui:Destroy() end)
	getgenv().AetherHubUnload = nil
end
getgenv().AetherHubUnload = Unload

---------------------------------------------------------------------
-- Autocarga de config
---------------------------------------------------------------------
task.spawn(function()
	local ok, raw = pcall(function() return readfile(CONFIG_PATH) end)
	if ok and raw then
		local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
		if ok2 and type(data) == "table" then
			for k, v in pairs(data) do
				if Setters[k] then pcall(Setters[k], v) end
			end
		end
	end
end)

---------------------------------------------------------------------
-- Pantalla de carga
---------------------------------------------------------------------
local Splash = new("Frame", {
	Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0, ZIndex = 900,
}, Gui)
theme(Splash, "BackgroundColor3", "bg")

local SplashBox = new("Frame", {
	Size = UDim2.new(0, 380, 0, 120), Position = UDim2.new(0.5, -190, 0.5, -60),
	BackgroundTransparency = 1,
}, Splash)

local SplashTitle = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack, TextSize = 34, Text = "",
}, SplashBox)
theme(SplashTitle, "TextColor", "accent")

local SplashSub = new("TextLabel", {
	Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 0, 44), BackgroundTransparency = 1,
	Font = Enum.Font.Gotham, TextSize = 11, Text = "inicializando módulos", TextTransparency = 0.3,
}, SplashBox)
theme(SplashSub, "TextColor", "dim")

local BarBg = new("Frame", {
	Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 0, 74), BackgroundTransparency = 0.75,
}, SplashBox)
corner(BarBg, 2)
local BarFill = new("Frame", { Size = UDim2.new(0, 0, 1, 0) }, BarBg)
corner(BarFill, 2); theme(BarFill, "BackgroundColor3", "accent")

local Word = "AETHER"
task.spawn(function()
	for i = 1, #Word do
		SplashTitle.Text = Word:sub(1, i) .. (i % 2 == 0 and "_" or "")
		task.wait(0.08)
	end
	SplashTitle.Text = Word
end)

Tween:Create(BarFill, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
	Size = UDim2.new(1, 0, 1, 0),
}):Play()
Tween:Create(SplashSub, TweenInfo.new(1.6), { TextTransparency = 0.75 }):Play()

task.delay(1.8, function()
	Tween:Create(Splash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	for _, d in ipairs(Splash:GetDescendants()) do
		if d:IsA("TextLabel") then Tween:Create(d, TweenInfo.new(0.3), { TextTransparency = 1 }):Play() end
		if d:IsA("Frame") then Tween:Create(d, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play() end
	end
	task.wait(0.4)
	Splash:Destroy()

	Main.Visible = true
	Main.Size = UDim2.new(0, 580, 0, 380)
	Tween:Create(Main, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 640, 0, 420),
	}):Play()
	SelectTab("Movimiento")
	notify("Aether", "Listo. RightShift para ocultar.")
end)
