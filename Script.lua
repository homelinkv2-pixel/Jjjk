--====================================================================
--  AETHER HUB // ROBLOX LUAU SCRIPT (DELTA EXECUTOR)
--  Interfaz sobria, simétrica, sin bordes llamativos ni UIStroke
--  Persistencia local: AetherHub_Config.json
--====================================================================

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CONFIG_FILE = "AetherHub_Config.json"

--====================================================================
--  CONFIGURACIÓN POR DEFECTO Y PERSISTENCIA
--====================================================================
local DefaultConfig = {
	WalkSpeedEnabled = false,
	WalkSpeedValue = 16,
	JumpPowerEnabled = false,
	JumpPowerValue = 50,
	NoclipEnabled = false,
	InfiniteJumpEnabled = false,

	AccentColor = { R = 78, G = 124, B = 214 },
	PanelColor = { R = 22, G = 24, B = 29 },

	SortAscending = true,
	Waypoints = {}
}

local function cloneColorTable(c)
	if type(c) == "table" then
		return {
			R = math.clamp(tonumber(c.R) or 0, 0, 255),
			G = math.clamp(tonumber(c.G) or 0, 0, 255),
			B = math.clamp(tonumber(c.B) or 0, 0, 255),
		}
	end
	return { R = 0, G = 0, B = 0 }
end

local function createFreshConfig()
	return {
		WalkSpeedEnabled = DefaultConfig.WalkSpeedEnabled,
		WalkSpeedValue = DefaultConfig.WalkSpeedValue,
		JumpPowerEnabled = DefaultConfig.JumpPowerEnabled,
		JumpPowerValue = DefaultConfig.JumpPowerValue,
		NoclipEnabled = DefaultConfig.NoclipEnabled,
		InfiniteJumpEnabled = DefaultConfig.InfiniteJumpEnabled,
		AccentColor = cloneColorTable(DefaultConfig.AccentColor),
		PanelColor = cloneColorTable(DefaultConfig.PanelColor),
		SortAscending = DefaultConfig.SortAscending,
		Waypoints = {}
	}
end

local Config = createFreshConfig()

local function canUseFileIO()
	return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

local function saveConfig()
	if not canUseFileIO() then return end

	local payload = {
		WalkSpeedEnabled = Config.WalkSpeedEnabled == true,
		WalkSpeedValue = tonumber(Config.WalkSpeedValue) or DefaultConfig.WalkSpeedValue,
		JumpPowerEnabled = Config.JumpPowerEnabled == true,
		JumpPowerValue = tonumber(Config.JumpPowerValue) or DefaultConfig.JumpPowerValue,
		NoclipEnabled = Config.NoclipEnabled == true,
		InfiniteJumpEnabled = Config.InfiniteJumpEnabled == true,
		AccentColor = cloneColorTable(Config.AccentColor),
		PanelColor = cloneColorTable(Config.PanelColor),
		SortAscending = (Config.SortAscending ~= false),
		Waypoints = {}
	}

	if type(Config.Waypoints) == "table" then
		for _, wp in ipairs(Config.Waypoints) do
			if type(wp) == "table" then
				table.insert(payload.Waypoints, {
					Name = tostring(wp.Name or "Punto"),
					X = tonumber(wp.X) or 0,
					Y = tonumber(wp.Y) or 0,
					Z = tonumber(wp.Z) or 0
				})
			end
		end
	end

	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(payload))
	end)
end

local function loadConfig()
	Config = createFreshConfig()
	if not canUseFileIO() then return end

	local exists = false
	pcall(function()
		exists = isfile(CONFIG_FILE)
	end)
	if not exists then return end

	local raw = nil
	pcall(function()
		raw = readfile(CONFIG_FILE)
	end)
	if type(raw) ~= "string" or raw == "" then return end

	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not ok or type(decoded) ~= "table" then return end

	if type(decoded.WalkSpeedEnabled) == "boolean" then Config.WalkSpeedEnabled = decoded.WalkSpeedEnabled end
	if type(decoded.WalkSpeedValue) == "number" then Config.WalkSpeedValue = math.clamp(decoded.WalkSpeedValue, 8, 250) end
	if type(decoded.JumpPowerEnabled) == "boolean" then Config.JumpPowerEnabled = decoded.JumpPowerEnabled end
	if type(decoded.JumpPowerValue) == "number" then Config.JumpPowerValue = math.clamp(decoded.JumpPowerValue, 10, 300) end
	if type(decoded.NoclipEnabled) == "boolean" then Config.NoclipEnabled = decoded.NoclipEnabled end
	if type(decoded.InfiniteJumpEnabled) == "boolean" then Config.InfiniteJumpEnabled = decoded.InfiniteJumpEnabled end

	if type(decoded.AccentColor) == "table" then
		Config.AccentColor = cloneColorTable(decoded.AccentColor)
	end
	if type(decoded.PanelColor) == "table" then
		Config.PanelColor = cloneColorTable(decoded.PanelColor)
	end

	if type(decoded.SortAscending) == "boolean" then
		Config.SortAscending = decoded.SortAscending
	else
		Config.SortAscending = true
	end

	Config.Waypoints = {}
	if type(decoded.Waypoints) == "table" then
		for _, wp in ipairs(decoded.Waypoints) do
			if type(wp) == "table" and type(wp.X) == "number" and type(wp.Y) == "number" and type(wp.Z) == "number" then
				table.insert(Config.Waypoints, {
					Name = tostring(wp.Name or "Punto"),
					X = math.round(wp.X * 10) / 10,
					Y = math.round(wp.Y * 10) / 10,
					Z = math.round(wp.Z * 10) / 10
				})
			end
		end
	end
end

loadConfig()

--====================================================================
--  UTILIDADES DE PERSONAJE Y TELETRANSPORTE
--====================================================================
local function getCharacter()
	return LocalPlayer.Character
end

local function getHumanoid()
	local char = getCharacter()
	return char and char:FindFirstChildOfClass("Humanoid") or nil
end

local function getHRP()
	local char = getCharacter()
	return char and char:FindFirstChild("HumanoidRootPart") or nil
end

local function teleportToPoint(wp)
	if type(wp) ~= "table" then return end
	local hrp = getHRP()
	if not hrp then return end

	local x = tonumber(wp.X) or 0
	local y = tonumber(wp.Y) or 0
	local z = tonumber(wp.Z) or 0

	pcall(function()
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.CFrame = CFrame.new(x, y + 2, z)
	end)
end

--====================================================================
--  MOTOR DE MOVIMIENTO (WalkSpeed, JumpPower, Noclip, InfJump)
--====================================================================
local originalWalkSpeed = 16
local originalJumpPower = 50
local originalUseJumpPower = true
local noclipSnapshot = {}

local function captureCharacterDefaults(hum)
	if not hum then return end
	originalWalkSpeed = hum.WalkSpeed
	originalUseJumpPower = hum.UseJumpPower
	if hum.UseJumpPower then
		originalJumpPower = hum.JumpPower
	else
		originalJumpPower = hum.JumpHeight
	end
end

local function applyMovementToHumanoid(hum)
	if not hum then return end

	if Config.WalkSpeedEnabled then
		hum.WalkSpeed = tonumber(Config.WalkSpeedValue) or 16
	else
		hum.WalkSpeed = originalWalkSpeed
	end

	if Config.JumpPowerEnabled then
		local val = tonumber(Config.JumpPowerValue) or 50
		if hum.UseJumpPower then
			hum.JumpPower = val
		else
			hum.JumpHeight = math.clamp(val / 3.5, 2, 120)
		end
	else
		if hum.UseJumpPower then
			hum.JumpPower = originalJumpPower
		else
			hum.JumpHeight = originalJumpPower
		end
	end
end

local function restoreNoclipParts()
	local char = getCharacter()
	if char then
		for part, wasCollidable in pairs(noclipSnapshot) do
			if part and part.Parent and part:IsA("BasePart") then
				part.CanCollide = wasCollidable
			end
		end
	end
	table.clear(noclipSnapshot)
end

local function applyNoclipStep()
	local char = getCharacter()
	if not char then return end

	if Config.NoclipEnabled then
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				if noclipSnapshot[desc] == nil then
					noclipSnapshot[desc] = desc.CanCollide
				end
				desc.CanCollide = false
			end
		end
	elseif next(noclipSnapshot) ~= nil then
		restoreNoclipParts()
	end
end

UserInputService.JumpRequest:Connect(function()
	if not Config.InfiniteJumpEnabled then return end
	local hum = getHumanoid()
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

local function bindCharacter(char)
	if not char then return end
	table.clear(noclipSnapshot)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum then
		captureCharacterDefaults(hum)
		applyMovementToHumanoid(hum)
	end
end

if LocalPlayer.Character then
	task.spawn(bindCharacter, LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(bindCharacter)

RunService.Stepped:Connect(function()
	local hum = getHumanoid()
	if hum and hum.Health > 0 then
		applyMovementToHumanoid(hum)
	end
	applyNoclipStep()
end)

--====================================================================
--  PALETA Y SISTEMA DE TEMAS (SIN UISTROKE)
--====================================================================
local function rgbFromTable(tbl)
	return Color3.fromRGB(
		math.clamp(math.floor((tonumber(tbl.R) or 0) + 0.5), 0, 255),
		math.clamp(math.floor((tonumber(tbl.G) or 0) + 0.5), 0, 255),
		math.clamp(math.floor((tonumber(tbl.B) or 0) + 0.5), 0, 255)
	)
end

local function luminance(c)
	return 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
end

local function shiftColor(c, delta)
	return Color3.new(
		math.clamp(c.R + delta, 0, 1),
		math.clamp(c.G + delta, 0, 1),
		math.clamp(c.B + delta, 0, 1)
	)
end

local function getPalette()
	local panel = rgbFromTable(Config.PanelColor)
	local accent = rgbFromTable(Config.AccentColor)
	local isLight = luminance(panel) > 0.45

	local base = isLight and shiftColor(panel, -0.06) or shiftColor(panel, -0.04)
	local card = isLight and shiftColor(panel, -0.04) or shiftColor(panel, 0.045)
	local track = isLight and shiftColor(panel, -0.14) or shiftColor(panel, 0.11)
	local textPrimary = isLight and Color3.fromRGB(24, 27, 33) or Color3.fromRGB(236, 239, 244)
	local textMuted = isLight and Color3.fromRGB(92, 99, 112) or Color3.fromRGB(152, 160, 174)

	return {
		Base = base,
		Panel = panel,
		Card = card,
		Track = track,
		Accent = accent,
		TextPrimary = textPrimary,
		TextMuted = textMuted,
		IsLight = isLight
	}
end

local ThemeBindings = {}
local RowVisualSyncCallbacks = {}
local syncSortButtonLabel = nil
local syncClearAllButton = nil

local function bindTheme(inst, role)
	if not inst then return end
	if not ThemeBindings[inst] then
		ThemeBindings[inst] = {}
	end
	table.insert(ThemeBindings[inst], role)

	local pal = getPalette()
	if role == "Base" then inst.BackgroundColor3 = pal.Base
	elseif role == "Panel" then inst.BackgroundColor3 = pal.Panel
	elseif role == "Card" then inst.BackgroundColor3 = pal.Card
	elseif role == "Accent" then inst.BackgroundColor3 = pal.Accent
	elseif role == "TextPrimary" then inst.TextColor3 = pal.TextPrimary
	elseif role == "TextMuted" then inst.TextColor3 = pal.TextMuted
	end
end

local function applyTheme()
	local pal = getPalette()
	for inst, roles in pairs(ThemeBindings) do
		if inst and inst.Parent then
			for _, role in ipairs(roles) do
				if role == "Base" and inst:IsA("GuiObject") then
					inst.BackgroundColor3 = pal.Base
				elseif role == "Panel" and inst:IsA("GuiObject") then
					inst.BackgroundColor3 = pal.Panel
				elseif role == "Card" and inst:IsA("GuiObject") then
					inst.BackgroundColor3 = pal.Card
				elseif role == "Accent" and inst:IsA("GuiObject") then
					inst.BackgroundColor3 = pal.Accent
				elseif role == "TextPrimary" and (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then
					inst.TextColor3 = pal.TextPrimary
				elseif role == "TextMuted" and (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then
					inst.TextColor3 = pal.TextMuted
				end
			end
		end
	end

	for _, fn in ipairs(RowVisualSyncCallbacks) do
		pcall(fn)
	end

	if type(syncSortButtonLabel) == "function" then
		pcall(syncSortButtonLabel)
	end
	if type(syncClearAllButton) == "function" then
		pcall(syncClearAllButton)
	end
end

local function round(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 8)
	c.Parent = inst
	return c
end

--====================================================================
--  CONSTRUCCIÓN DE GUI PRINCIPAL (AETHER HUB)
--====================================================================
local guiParent = nil
pcall(function()
	if type(gethui) == "function" then
		guiParent = gethui()
	end
end)
if not guiParent then
	guiParent = LocalPlayer:WaitForChild("PlayerGui")
end

local existingGui = guiParent:FindFirstChild("AetherHub_Gui")
if existingGui then
	existingGui:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AetherHub_Gui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = guiParent

local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleButton"
toggleBtn.Size = UDim2.fromOffset(108, 32)
toggleBtn.Position = UDim2.new(0, 18, 0.5, -16)
toggleBtn.BorderSizePixel = 0
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 12
toggleBtn.Text = "Aether Hub"
toggleBtn.Parent = screenGui
round(toggleBtn, 8)
bindTheme(toggleBtn, "Panel")
bindTheme(toggleBtn, "TextPrimary")

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(540, 360)
mainFrame.Position = UDim2.new(0.5, -270, 0.5, -180)
mainFrame.BorderSizePixel = 0
mainFrame.Visible = true
mainFrame.Parent = screenGui
round(mainFrame, 10)
bindTheme(mainFrame, "Base")

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 40)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame
round(topBar, 10)
bindTheme(topBar, "Panel")

local topSquarePatch = Instance.new("Frame")
topSquarePatch.Size = UDim2.new(1, 0, 0, 10)
topSquarePatch.Position = UDim2.new(0, 0, 1, -10)
topSquarePatch.BorderSizePixel = 0
topSquarePatch.Parent = topBar
bindTheme(topSquarePatch, "Panel")

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -110, 1, 0)
titleLbl.Position = UDim2.fromOffset(14, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Text = "Aether Hub"
titleLbl.Parent = topBar
bindTheme(titleLbl, "TextPrimary")

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(64, 24)
minBtn.Position = UDim2.new(1, -76, 0.5, -12)
minBtn.BorderSizePixel = 0
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 11
minBtn.Text = "Ocultar"
minBtn.Parent = topBar
round(minBtn, 6)
bindTheme(minBtn, "Card")
bindTheme(minBtn, "TextMuted")

local function setHubVisible(vis)
	mainFrame.Visible = vis
	toggleBtn.Visible = not vis
end

minBtn.MouseButton1Click:Connect(function()
	setHubVisible(false)
end)

toggleBtn.MouseButton1Click:Connect(function()
	setHubVisible(true)
end)

do
	local dragging = false
	local dragInput = nil
	local dragStart = nil
	local startPos = nil

	topBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position
			dragInput = input

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	topBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			mainFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

local bodyFrame = Instance.new("Frame")
bodyFrame.Size = UDim2.new(1, -16, 1, -54)
bodyFrame.Position = UDim2.fromOffset(8, 46)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Parent = mainFrame

local navFrame = Instance.new("Frame")
navFrame.Size = UDim2.new(0, 134, 1, 0)
navFrame.BorderSizePixel = 0
navFrame.Parent = bodyFrame
round(navFrame, 8)
bindTheme(navFrame, "Panel")

local navLayout = Instance.new("UIListLayout")
navLayout.Padding = UDim.new(0, 6)
navLayout.SortOrder = Enum.SortOrder.LayoutOrder
navLayout.Parent = navFrame

local navPad = Instance.new("UIPadding")
navPad.PaddingTop = UDim.new(0, 8)
navPad.PaddingBottom = UDim.new(0, 8)
navPad.PaddingLeft = UDim.new(0, 8)
navPad.PaddingRight = UDim.new(0, 8)
navPad.Parent = navFrame

local contentArea = Instance.new("Frame")
contentArea.Size = UDim2.new(1, -142, 1, 0)
contentArea.Position = UDim2.fromOffset(142, 0)
contentArea.BackgroundTransparency = 1
contentArea.Parent = bodyFrame

local Pages = {}
local NavButtons = {}
local applySavedWaypointOrder = nil
local rebuildWaypointList = nil
local resetClearAllButton = nil

local function createPage(name, order)
	local page = Instance.new("ScrollingFrame")
	page.Name = name .. "_Page"
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 3
	page.CanvasSize = UDim2.new(0, 0, 0, 0)
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	page.Parent = contentArea
	round(page, 8)
	bindTheme(page, "Panel")

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = page

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = page

	Pages[name] = page

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.LayoutOrder = order
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = name
	btn.Parent = navFrame
	round(btn, 7)
	NavButtons[name] = btn

	return page, btn
end

local function selectPage(name)
	for pName, page in pairs(Pages) do
		page.Visible = (pName == name)
	end

	if type(resetClearAllButton) == "function" then
		resetClearAllButton()
	end

	if name == "Waypoint TP" then
		if type(applySavedWaypointOrder) == "function" then
			applySavedWaypointOrder(false)
		end
		if type(rebuildWaypointList) == "function" then
			rebuildWaypointList()
		end
		if type(syncSortButtonLabel) == "function" then
			syncSortButtonLabel()
		end
		if type(syncClearAllButton) == "function" then
			syncClearAllButton()
		end
	end

	local pal = getPalette()
	for bName, btn in pairs(NavButtons) do
		if bName == name then
			btn.BackgroundColor3 = pal.Accent
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			btn.BackgroundColor3 = pal.Card
			btn.TextColor3 = pal.TextMuted
		end
	end
end

local movPage, movNavBtn = createPage("Movimiento", 1)
local tpPage, tpNavBtn = createPage("Waypoint TP", 2)
local appPage, appNavBtn = createPage("Apariencia", 3)
local utilPage, utilNavBtn = createPage("Utilidades", 4)

for bName, btn in pairs(NavButtons) do
	btn.MouseButton1Click:Connect(function()
		selectPage(bName)
	end)
end

--====================================================================
--  COMPONENTES REUTILIZABLES SINCRONIZADOS (makeToggleRow / makeValueRow)
--====================================================================
local function makeToggleRow(parent, order, titleText, getter, setter)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 38)
	row.LayoutOrder = order
	row.BorderSizePixel = 0
	row.Parent = parent
	round(row, 8)
	bindTheme(row, "Card")

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -78, 1, 0)
	lbl.Position = UDim2.fromOffset(12, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = titleText
	lbl.Parent = row
	bindTheme(lbl, "TextPrimary")

	local pill = Instance.new("TextButton")
	pill.Size = UDim2.fromOffset(52, 24)
	pill.Position = UDim2.new(1, -62, 0.5, -12)
	pill.BorderSizePixel = 0
	pill.Font = Enum.Font.GothamBold
	pill.TextSize = 11
	pill.Parent = row
	round(pill, 6)

	local function syncVisual()
		local active = getter() == true
		local pal = getPalette()
		pill.Text = active and "ON" or "OFF"
		if active then
			pill.BackgroundColor3 = pal.Accent
			pill.TextColor3 = Color3.fromRGB(255, 255, 255)
		else
			pill.BackgroundColor3 = pal.Track
			pill.TextColor3 = pal.TextMuted
		end
	end

	pill.MouseButton1Click:Connect(function()
		setter(not (getter() == true))
		syncVisual()
		saveConfig()
	end)

	table.insert(RowVisualSyncCallbacks, syncVisual)
	syncVisual()

	return row, syncVisual
end

local function makeValueRow(parent, order, titleText, minVal, maxVal, stepVal, getter, setter)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 38)
	row.LayoutOrder = order
	row.BorderSizePixel = 0
	row.Parent = parent
	round(row, 8)
	bindTheme(row, "Card")

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -152, 1, 0)
	lbl.Position = UDim2.fromOffset(12, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = titleText
	lbl.Parent = row
	bindTheme(lbl, "TextPrimary")

	local minusBtn = Instance.new("TextButton")
	minusBtn.Size = UDim2.fromOffset(26, 24)
	minusBtn.Position = UDim2.new(1, -138, 0.5, -12)
	minusBtn.BorderSizePixel = 0
	minusBtn.Font = Enum.Font.GothamBold
	minusBtn.TextSize = 13
	minusBtn.Text = "-"
	minusBtn.Parent = row
	round(minusBtn, 6)
	bindTheme(minusBtn, "Panel")
	bindTheme(minusBtn, "TextPrimary")

	local valBox = Instance.new("TextBox")
	valBox.Size = UDim2.fromOffset(52, 24)
	valBox.Position = UDim2.new(1, -108, 0.5, -12)
	valBox.BorderSizePixel = 0
	valBox.Font = Enum.Font.GothamBold
	valBox.TextSize = 11
	valBox.ClearTextOnFocus = false
	valBox.Parent = row
	round(valBox, 6)
	bindTheme(valBox, "Panel")
	bindTheme(valBox, "TextPrimary")

	local plusBtn = Instance.new("TextButton")
	plusBtn.Size = UDim2.fromOffset(26, 24)
	plusBtn.Position = UDim2.new(1, -52, 0.5, -12)
	plusBtn.BorderSizePixel = 0
	plusBtn.Font = Enum.Font.GothamBold
	plusBtn.TextSize = 13
	plusBtn.Text = "+"
	plusBtn.Parent = row
	round(plusBtn, 6)
	bindTheme(plusBtn, "Panel")
	bindTheme(plusBtn, "TextPrimary")

	local function syncVisual()
		local v = tonumber(getter()) or minVal
		valBox.Text = tostring(math.round(v * 10) / 10)
	end

	local function commitNumber(rawNum)
		local n = tonumber(rawNum)
		if not n then
			syncVisual()
			return
		end
		n = math.clamp(math.round(n / stepVal) * stepVal, minVal, maxVal)
		setter(n)
		syncVisual()
		saveConfig()
	end

	minusBtn.MouseButton1Click:Connect(function()
		commitNumber((tonumber(getter()) or minVal) - stepVal)
	end)

	plusBtn.MouseButton1Click:Connect(function()
		commitNumber((tonumber(getter()) or minVal) + stepVal)
	end)

	valBox.FocusLost:Connect(function(enterPressed)
		if enterPressed or true then
			commitNumber(valBox.Text)
		end
	end)

	table.insert(RowVisualSyncCallbacks, syncVisual)
	syncVisual()

	return row, syncVisual
end

--====================================================================
--  PÁGINA 1: MOVIMIENTO
--====================================================================
makeToggleRow(movPage, 1, "Velocidad personalizada",
	function() return Config.WalkSpeedEnabled end,
	function(v) Config.WalkSpeedEnabled = v end
)

makeValueRow(movPage, 2, "Velocidad (WalkSpeed)", 8, 250, 2,
	function() return Config.WalkSpeedValue end,
	function(v) Config.WalkSpeedValue = v end
)

makeToggleRow(movPage, 3, "Salto personalizado",
	function() return Config.JumpPowerEnabled end,
	function(v) Config.JumpPowerEnabled = v end
)

makeValueRow(movPage, 4, "Potencia de salto", 10, 300, 5,
	function() return Config.JumpPowerValue end,
	function(v) Config.JumpPowerValue = v end
)

makeToggleRow(movPage, 5, "Noclip",
	function() return Config.NoclipEnabled end,
	function(v)
		Config.NoclipEnabled = v
		if not v then
			restoreNoclipParts()
		end
	end
)

makeToggleRow(movPage, 6, "Salto infinito",
	function() return Config.InfiniteJumpEnabled end,
	function(v) Config.InfiniteJumpEnabled = v end
)

--====================================================================
--  PÁGINA 2: WAYPOINT TP (CREAR, RENOMBRAR, ACTUALIZAR, ORDENAR, BORRAR)
--====================================================================
local wpCreateCard = Instance.new("Frame")
wpCreateCard.Size = UDim2.new(1, 0, 0, 44)
wpCreateCard.LayoutOrder = 1
wpCreateCard.BorderSizePixel = 0
wpCreateCard.Parent = tpPage
round(wpCreateCard, 8)
bindTheme(wpCreateCard, "Card")

local wpNameInput = Instance.new("TextBox")
wpNameInput.Size = UDim2.new(1, -104, 0, 28)
wpNameInput.Position = UDim2.fromOffset(8, 8)
wpNameInput.BorderSizePixel = 0
wpNameInput.Font = Enum.Font.GothamMedium
wpNameInput.TextSize = 11
wpNameInput.TextXAlignment = Enum.TextXAlignment.Left
wpNameInput.PlaceholderText = "Nombre del waypoint (opcional)..."
wpNameInput.ClearTextOnFocus = false
wpNameInput.Text = ""
wpNameInput.Parent = wpCreateCard
round(wpNameInput, 6)
bindTheme(wpNameInput, "Panel")
bindTheme(wpNameInput, "TextPrimary")

local saveWpBtn = Instance.new("TextButton")
saveWpBtn.Size = UDim2.fromOffset(86, 28)
saveWpBtn.Position = UDim2.new(1, -94, 0.5, -14)
saveWpBtn.BorderSizePixel = 0
saveWpBtn.Font = Enum.Font.GothamBold
saveWpBtn.TextSize = 11
saveWpBtn.Text = "Guardar"
saveWpBtn.Parent = wpCreateCard
round(saveWpBtn, 6)
bindTheme(saveWpBtn, "Accent")
saveWpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

local function clearWaypointInput()
	if wpNameInput and wpNameInput.Parent then
		wpNameInput.Text = ""
		if wpNameInput:IsFocused() then
			wpNameInput:ReleaseFocus()
		end
	end
end

local function isAutoWaypointName(name)
	if type(name) ~= "string" then return false end
	local numStr = name:match("^Punto%s+(%d+)$")
	if not numStr then return false end
	local n = tonumber(numStr)
	return n ~= nil and n >= 1 and math.floor(n) == n
end

local function nextDefaultWaypointName(ignoreWp)
	local used = {}
	if type(Config.Waypoints) == "table" then
		for _, wp in ipairs(Config.Waypoints) do
			if type(wp) == "table" and wp ~= ignoreWp and type(wp.Name) == "string" then
				used[wp.Name:lower()] = true
			end
		end
	end

	local n = 1
	while used[("punto " .. tostring(n))] do
		n += 1
	end
	return "Punto " .. tostring(n)
end

local function resolveUniqueWaypointName(desiredName, currentWp)
	local cleaned = tostring(desiredName or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if cleaned == "" then
		return nil
	end

	if currentWp and tostring(currentWp.Name or "") == cleaned then
		return cleaned
	end

	local used = {}
	for _, wp in ipairs(Config.Waypoints) do
		if type(wp) == "table" and wp ~= currentWp and type(wp.Name) == "string" then
			used[wp.Name:lower()] = true
		end
	end

	if isAutoWaypointName(cleaned) then
		if not used[cleaned:lower()] then
			return cleaned
		end
		return nextDefaultWaypointName(currentWp)
	end

	if used[cleaned:lower()] then
		local suffix = 2
		while used[(cleaned .. " (" .. tostring(suffix) .. ")"):lower()] do
			suffix += 1
		end
		return cleaned .. " (" .. tostring(suffix) .. ")"
	end

	return cleaned
end

local function renumberAutoWaypoints()
	if type(Config.Waypoints) ~= "table" then return end

	local reservedNames = {}
	for _, wp in ipairs(Config.Waypoints) do
		if type(wp) == "table" and type(wp.Name) == "string" and not isAutoWaypointName(wp.Name) then
			reservedNames[wp.Name:lower()] = true
		end
	end

	local nextNum = 1
	for _, wp in ipairs(Config.Waypoints) do
		if type(wp) == "table" and isAutoWaypointName(wp.Name) then
			while reservedNames[("punto " .. tostring(nextNum))] do
				nextNum += 1
			end
			local newName = "Punto " .. tostring(nextNum)
			wp.Name = newName
			reservedNames[newName:lower()] = true
			nextNum += 1
		end
	end
end

applySavedWaypointOrder = function(shouldRebuild)
	if type(Config.Waypoints) ~= "table" then
		Config.Waypoints = {}
		return
	end

	local ascending = (Config.SortAscending ~= false)

	if #Config.Waypoints > 1 then
		table.sort(Config.Waypoints, function(a, b)
			local rawA = tostring((a and a.Name) or "")
			local rawB = tostring((b and b.Name) or "")
			local lowA = rawA:lower()
			local lowB = rawB:lower()

			if lowA ~= lowB then
				if ascending then
					return lowA < lowB
				else
					return lowA > lowB
				end
			end

			if ascending then
				return rawA < rawB
			else
				return rawA > rawB
			end
		end)
	end

	if shouldRebuild and type(rebuildWaypointList) == "function" then
		rebuildWaypointList()
	end
end

local sortWpRow = Instance.new("Frame")
sortWpRow.Size = UDim2.new(1, 0, 0, 38)
sortWpRow.LayoutOrder = 2
sortWpRow.BorderSizePixel = 0
sortWpRow.Parent = tpPage
round(sortWpRow, 8)
bindTheme(sortWpRow, "Card")

local sortWpLbl = Instance.new("TextLabel")
sortWpLbl.Size = UDim2.new(1, -118, 1, 0)
sortWpLbl.Position = UDim2.fromOffset(12, 0)
sortWpLbl.BackgroundTransparency = 1
sortWpLbl.Font = Enum.Font.GothamMedium
sortWpLbl.TextSize = 12
sortWpLbl.TextXAlignment = Enum.TextXAlignment.Left
sortWpLbl.Text = "Ordenar waypoints"
sortWpLbl.Parent = sortWpRow
bindTheme(sortWpLbl, "TextPrimary")

local sortWpBtn = Instance.new("TextButton")
sortWpBtn.Size = UDim2.fromOffset(92, 24)
sortWpBtn.Position = UDim2.new(1, -102, 0.5, -12)
sortWpBtn.BorderSizePixel = 0
sortWpBtn.Font = Enum.Font.GothamBold
sortWpBtn.TextSize = 11
sortWpBtn.Text = "Ordenar A-Z"
sortWpBtn.Parent = sortWpRow
round(sortWpBtn, 6)
bindTheme(sortWpBtn, "Panel")
bindTheme(sortWpBtn, "TextPrimary")

local function hasEnoughWaypointsToSort()
	return type(Config.Waypoints) == "table" and #Config.Waypoints >= 2
end

syncSortButtonLabel = function()
	if not sortWpBtn or not sortWpBtn.Parent then return end

	local pal = getPalette()
	local canSort = hasEnoughWaypointsToSort()

	sortWpBtn.Text = (Config.SortAscending ~= false) and "Ordenar A-Z" or "Ordenar Z-A"
	sortWpBtn.Active = canSort
	sortWpBtn.AutoButtonColor = false
	sortWpBtn.BackgroundColor3 = pal.Panel
	sortWpBtn.TextColor3 = canSort and pal.TextPrimary or pal.TextMuted
end

sortWpBtn.MouseButton1Click:Connect(function()
	if not hasEnoughWaypointsToSort() then
		syncSortButtonLabel()
		return
	end

	local currentMode = (Config.SortAscending ~= false)
	Config.SortAscending = not currentMode
	applySavedWaypointOrder(false)
	syncSortButtonLabel()
	saveConfig()
	if type(rebuildWaypointList) == "function" then
		rebuildWaypointList()
	end
end)

local clearAllWpRow = Instance.new("Frame")
clearAllWpRow.Size = UDim2.new(1, 0, 0, 38)
clearAllWpRow.LayoutOrder = 3
clearAllWpRow.BorderSizePixel = 0
clearAllWpRow.Parent = tpPage
round(clearAllWpRow, 8)
bindTheme(clearAllWpRow, "Card")

local clearAllWpLbl = Instance.new("TextLabel")
clearAllWpLbl.Size = UDim2.new(1, -176, 1, 0)
clearAllWpLbl.Position = UDim2.fromOffset(12, 0)
clearAllWpLbl.BackgroundTransparency = 1
clearAllWpLbl.Font = Enum.Font.GothamMedium
clearAllWpLbl.TextSize = 12
clearAllWpLbl.TextXAlignment = Enum.TextXAlignment.Left
clearAllWpLbl.TextTruncate = Enum.TextTruncate.AtEnd
clearAllWpLbl.Text = "Vaciar waypoints"
clearAllWpLbl.Parent = clearAllWpRow
bindTheme(clearAllWpLbl, "TextPrimary")

local wpCountLbl = Instance.new("TextLabel")
wpCountLbl.Size = UDim2.fromOffset(46, 24)
wpCountLbl.Position = UDim2.new(1, -164, 0.5, -12)
wpCountLbl.BackgroundTransparency = 1
wpCountLbl.Font = Enum.Font.GothamBold
wpCountLbl.TextSize = 11
wpCountLbl.TextXAlignment = Enum.TextXAlignment.Right
wpCountLbl.Text = "(0)"
wpCountLbl.Parent = clearAllWpRow
bindTheme(wpCountLbl, "TextMuted")

local clearAllWpBtn = Instance.new("TextButton")
clearAllWpBtn.Size = UDim2.fromOffset(102, 24)
clearAllWpBtn.Position = UDim2.new(1, -112, 0.5, -12)
clearAllWpBtn.BorderSizePixel = 0
clearAllWpBtn.Font = Enum.Font.GothamBold
clearAllWpBtn.TextSize = 11
clearAllWpBtn.Text = "Borrar todo"
clearAllWpBtn.Parent = clearAllWpRow
round(clearAllWpBtn, 6)
bindTheme(clearAllWpBtn, "Panel")
bindTheme(clearAllWpBtn, "TextMuted")

local confirmClearAll = false
local clearConfirmToken = 0

local function getWaypointCount()
	if type(Config.Waypoints) ~= "table" then
		return 0
	end
	return #Config.Waypoints
end

local function hasSavedWaypoints()
	return getWaypointCount() > 0
end

syncClearAllButton = function()
	local total = getWaypointCount()

	if wpCountLbl and wpCountLbl.Parent then
		wpCountLbl.Text = "(" .. tostring(total) .. ")"
	end

	if not clearAllWpBtn or not clearAllWpBtn.Parent then return end

	local pal = getPalette()
	local canClear = total > 0

	if not canClear then
		confirmClearAll = false
		clearConfirmToken += 1
		clearAllWpBtn.Text = "Borrar todo"
		clearAllWpBtn.Active = false
		clearAllWpBtn.AutoButtonColor = false
		clearAllWpBtn.BackgroundColor3 = pal.Panel
		clearAllWpBtn.TextColor3 = pal.TextMuted
		return
	end

	clearAllWpBtn.Active = true
	clearAllWpBtn.AutoButtonColor = false

	if confirmClearAll then
		clearAllWpBtn.Text = "¿Confirmar?"
		clearAllWpBtn.BackgroundColor3 = pal.Accent
		clearAllWpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		clearAllWpBtn.Text = "Borrar todo"
		clearAllWpBtn.BackgroundColor3 = pal.Panel
		clearAllWpBtn.TextColor3 = pal.TextPrimary
	end
end

resetClearAllButton = function()
	confirmClearAll = false
	clearConfirmToken += 1
	syncClearAllButton()
end

local lastUpdatedWaypoint = nil

clearAllWpBtn.MouseButton1Click:Connect(function()
	if not hasSavedWaypoints() then
		resetClearAllButton()
		return
	end

	if not confirmClearAll then
		confirmClearAll = true
		clearConfirmToken += 1
		local currentToken = clearConfirmToken
		syncClearAllButton()

		task.delay(3, function()
			if clearConfirmToken == currentToken and confirmClearAll then
				resetClearAllButton()
			end
		end)
		return
	end

	Config.Waypoints = {}
	lastUpdatedWaypoint = nil
	resetClearAllButton()
	clearWaypointInput()
	applySavedWaypointOrder(false)
	saveConfig()

	if type(rebuildWaypointList) == "function" then
		rebuildWaypointList()
	end
	syncSortButtonLabel()
	syncClearAllButton()
end)

local wpListHolder = Instance.new("Frame")
wpListHolder.Name = "WaypointListHolder"
wpListHolder.Size = UDim2.new(1, 0, 0, 0)
wpListHolder.AutomaticSize = Enum.AutomaticSize.Y
wpListHolder.LayoutOrder = 4
wpListHolder.BackgroundTransparency = 1
wpListHolder.Parent = tpPage

local wpListLayout = Instance.new("UIListLayout")
wpListLayout.Padding = UDim.new(0, 6)
wpListLayout.SortOrder = Enum.SortOrder.LayoutOrder
wpListLayout.Parent = wpListHolder

local function findWaypointIndex(targetWp)
	for i, entry in ipairs(Config.Waypoints) do
		if entry == targetWp then
			return i
		end
	end
	return nil
end

local function flashUpdatedButton(btn)
	if not btn or not btn.Parent then return end
	local originalText = btn.Text
	btn.Text = "Listo"

	task.delay(1.1, function()
		if btn and btn.Parent and btn.Text == "Listo" then
			btn.Text = originalText
		end
	end)
end

rebuildWaypointList = function()
	if not wpListHolder or not wpListHolder.Parent then return end

	for _, child in ipairs(wpListHolder:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	if type(Config.Waypoints) ~= "table" or #Config.Waypoints == 0 then
		local emptyCard = Instance.new("Frame")
		emptyCard.Size = UDim2.new(1, 0, 0, 38)
		emptyCard.BorderSizePixel = 0
		emptyCard.Parent = wpListHolder
		round(emptyCard, 8)
		bindTheme(emptyCard, "Card")

		local emptyLbl = Instance.new("TextLabel")
		emptyLbl.Size = UDim2.new(1, -20, 1, 0)
		emptyLbl.Position = UDim2.fromOffset(10, 0)
		emptyLbl.BackgroundTransparency = 1
		emptyLbl.Font = Enum.Font.Gotham
		emptyLbl.TextSize = 11
		emptyLbl.TextXAlignment = Enum.TextXAlignment.Left
		emptyLbl.Text = "Sin waypoints guardados todavía."
		emptyLbl.Parent = emptyCard
		bindTheme(emptyLbl, "TextMuted")

		syncSortButtonLabel()
		syncClearAllButton()
		return
	end

	for idx, wp in ipairs(Config.Waypoints) do
		local itemRow = Instance.new("Frame")
		itemRow.Size = UDim2.new(1, 0, 0, 48)
		itemRow.LayoutOrder = idx
		itemRow.BorderSizePixel = 0
		itemRow.Parent = wpListHolder
		round(itemRow, 8)
		bindTheme(itemRow, "Card")

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -258, 0, 18)
		nameLbl.Position = UDim2.fromOffset(10, 5)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 12
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = tostring(wp.Name or ("Punto " .. idx))
		nameLbl.Parent = itemRow
		bindTheme(nameLbl, "TextPrimary")

		local coordsLbl = Instance.new("TextLabel")
		coordsLbl.Size = UDim2.new(1, -258, 0, 16)
		coordsLbl.Position = UDim2.fromOffset(10, 24)
		coordsLbl.BackgroundTransparency = 1
		coordsLbl.Font = Enum.Font.Gotham
		coordsLbl.TextSize = 10
		coordsLbl.TextXAlignment = Enum.TextXAlignment.Left
		coordsLbl.Text = string.format("%.1f, %.1f, %.1f", wp.X, wp.Y, wp.Z)
		coordsLbl.Parent = itemRow
		bindTheme(coordsLbl, "TextMuted")

		local renameBox = Instance.new("TextBox")
		renameBox.Size = UDim2.new(1, -130, 0, 26)
		renameBox.Position = UDim2.fromOffset(8, 11)
		renameBox.BorderSizePixel = 0
		renameBox.Font = Enum.Font.GothamMedium
		renameBox.TextSize = 11
		renameBox.TextXAlignment = Enum.TextXAlignment.Left
		renameBox.PlaceholderText = "Nuevo nombre..."
		renameBox.ClearTextOnFocus = false
		renameBox.Visible = false
		renameBox.ZIndex = 3
		renameBox.Parent = itemRow
		round(renameBox, 6)
		bindTheme(renameBox, "Panel")
		bindTheme(renameBox, "TextPrimary")

		local confirmRenameBtn = Instance.new("TextButton")
		confirmRenameBtn.Size = UDim2.fromOffset(52, 26)
		confirmRenameBtn.Position = UDim2.new(1, -116, 0.5, -13)
		confirmRenameBtn.BorderSizePixel = 0
		confirmRenameBtn.Font = Enum.Font.GothamBold
		confirmRenameBtn.TextSize = 11
		confirmRenameBtn.Text = "OK"
		confirmRenameBtn.Visible = false
		confirmRenameBtn.ZIndex = 3
		confirmRenameBtn.Parent = itemRow
		round(confirmRenameBtn, 6)
		bindTheme(confirmRenameBtn, "Accent")
		confirmRenameBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

		local cancelRenameBtn = Instance.new("TextButton")
		cancelRenameBtn.Size = UDim2.fromOffset(52, 26)
		cancelRenameBtn.Position = UDim2.new(1, -60, 0.5, -13)
		cancelRenameBtn.BorderSizePixel = 0
		cancelRenameBtn.Font = Enum.Font.GothamBold
		cancelRenameBtn.TextSize = 11
		cancelRenameBtn.Text = "Salir"
		cancelRenameBtn.Visible = false
		cancelRenameBtn.ZIndex = 3
		cancelRenameBtn.Parent = itemRow
		round(cancelRenameBtn, 6)
		bindTheme(cancelRenameBtn, "Panel")
		bindTheme(cancelRenameBtn, "TextMuted")

		local tpBtn = Instance.new("TextButton")
		tpBtn.Size = UDim2.fromOffset(38, 26)
		tpBtn.Position = UDim2.new(1, -248, 0.5, -13)
		tpBtn.BorderSizePixel = 0
		tpBtn.Font = Enum.Font.GothamBold
		tpBtn.TextSize = 11
		tpBtn.Text = "TP"
		tpBtn.Parent = itemRow
		round(tpBtn, 6)
		bindTheme(tpBtn, "Accent")
		tpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

		local renBtn = Instance.new("TextButton")
		renBtn.Size = UDim2.fromOffset(66, 26)
		renBtn.Position = UDim2.new(1, -206, 0.5, -13)
		renBtn.BorderSizePixel = 0
		renBtn.Font = Enum.Font.GothamBold
		renBtn.TextSize = 10
		renBtn.Text = "Renombrar"
		renBtn.Parent = itemRow
		round(renBtn, 6)
		bindTheme(renBtn, "Panel")
		bindTheme(renBtn, "TextPrimary")

		local updBtn = Instance.new("TextButton")
		updBtn.Size = UDim2.fromOffset(66, 26)
		updBtn.Position = UDim2.new(1, -136, 0.5, -13)
		updBtn.BorderSizePixel = 0
		updBtn.Font = Enum.Font.GothamBold
		updBtn.TextSize = 10
		updBtn.Text = "Actualizar"
		updBtn.Parent = itemRow
		round(updBtn, 6)
		bindTheme(updBtn, "Panel")
		bindTheme(updBtn, "TextPrimary")

		local delBtn = Instance.new("TextButton")
		delBtn.Size = UDim2.fromOffset(54, 26)
		delBtn.Position = UDim2.new(1, -64, 0.5, -13)
		delBtn.BorderSizePixel = 0
		delBtn.Font = Enum.Font.GothamBold
		delBtn.TextSize = 11
		delBtn.Text = "Borrar"
		delBtn.Parent = itemRow
		round(delBtn, 6)
		bindTheme(delBtn, "Panel")
		bindTheme(delBtn, "TextMuted")

		if lastUpdatedWaypoint == wp then
			lastUpdatedWaypoint = nil
			task.defer(function()
				flashUpdatedButton(updBtn)
			end)
		end

		local function setRenamingMode(active)
			nameLbl.Visible = not active
			coordsLbl.Visible = not active
			tpBtn.Visible = not active
			renBtn.Visible = not active
			updBtn.Visible = not active
			delBtn.Visible = not active

			renameBox.Visible = active
			confirmRenameBtn.Visible = active
			cancelRenameBtn.Visible = active

			if active then
				local realIdx = findWaypointIndex(wp) or idx
				local currentWp = Config.Waypoints[realIdx] or wp
				renameBox.Text = tostring(currentWp.Name or "")
				renameBox:CaptureFocus()
			end
		end

		local function commitRename()
			local realIdx = findWaypointIndex(wp) or idx
			local target = Config.Waypoints[realIdx] or wp

			local resolvedName = resolveUniqueWaypointName(renameBox.Text, target)
			if resolvedName and target then
				target.Name = resolvedName
				renumberAutoWaypoints()
				applySavedWaypointOrder(false)
				saveConfig()
				rebuildWaypointList()
				syncSortButtonLabel()
				syncClearAllButton()
			else
				setRenamingMode(false)
			end
		end

		tpBtn.MouseButton1Click:Connect(function()
			local realIdx = findWaypointIndex(wp) or idx
			teleportToPoint(Config.Waypoints[realIdx] or wp)
		end)

		renBtn.MouseButton1Click:Connect(function()
			setRenamingMode(true)
		end)

		confirmRenameBtn.MouseButton1Click:Connect(function()
			commitRename()
		end)

		cancelRenameBtn.MouseButton1Click:Connect(function()
			setRenamingMode(false)
		end)

		renameBox.FocusLost:Connect(function(enterPressed)
			if enterPressed then
				commitRename()
			end
		end)

		updBtn.MouseButton1Click:Connect(function()
			local hrp = getHRP()
			if not hrp then return end

			local realIdx = findWaypointIndex(wp) or idx
			local target = Config.Waypoints[realIdx] or wp
			if not target then return end

			target.X = math.round(hrp.Position.X * 10) / 10
			target.Y = math.round(hrp.Position.Y * 10) / 10
			target.Z = math.round(hrp.Position.Z * 10) / 10

			lastUpdatedWaypoint = target
			applySavedWaypointOrder(false)
			saveConfig()
			rebuildWaypointList()
			syncSortButtonLabel()
			syncClearAllButton()
		end)

		delBtn.MouseButton1Click:Connect(function()
			local removeIndex = findWaypointIndex(wp) or (Config.Waypoints[idx] and idx or nil)
			if removeIndex then
				table.remove(Config.Waypoints, removeIndex)
				renumberAutoWaypoints()
				applySavedWaypointOrder(false)
				saveConfig()
				rebuildWaypointList()
				syncSortButtonLabel()
				syncClearAllButton()
			end
		end)
	end

	syncSortButtonLabel()
	syncClearAllButton()
end

local isSavingWaypoint = false

local function createWaypointFromInput()
	if isSavingWaypoint then return end
	isSavingWaypoint = true

	local hrp = getHRP()
	if not hrp then
		isSavingWaypoint = false
		return
	end

	if type(Config.Waypoints) ~= "table" then
		Config.Waypoints = {}
	end

	local rawName = wpNameInput.Text:gsub("^%s+", ""):gsub("%s+$", "")
	local finalName
	if rawName == "" then
		finalName = nextDefaultWaypointName()
	else
		finalName = resolveUniqueWaypointName(rawName, nil) or nextDefaultWaypointName()
	end

	table.insert(Config.Waypoints, {
		Name = finalName,
		X = math.round(hrp.Position.X * 10) / 10,
		Y = math.round(hrp.Position.Y * 10) / 10,
		Z = math.round(hrp.Position.Z * 10) / 10
	})

	resetClearAllButton()
	applySavedWaypointOrder(false)
	clearWaypointInput()
	saveConfig()
	rebuildWaypointList()
	syncSortButtonLabel()
	syncClearAllButton()

	task.defer(function()
		isSavingWaypoint = false
	end)
end

saveWpBtn.MouseButton1Click:Connect(function()
	createWaypointFromInput()
end)

wpNameInput.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		createWaypointFromInput()
	end
end)

--====================================================================
--  PÁGINA 3: APARIENCIA (SELECTORES DUALES SV + HUE + HEX + PRESETS)
--====================================================================
local refreshAppearancePickers = nil

local function rgbToHex(c)
	return string.format("#%02X%02X%02X",
		math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	)
end

local function hexToRgb(str)
	if type(str) ~= "string" then return nil end
	local clean = str:gsub("^%s*#", ""):gsub("%s*$", "")
	if #clean ~= 6 or clean:match("[^0-9A-Fa-f]") then return nil end
	local r = tonumber(clean:sub(1, 2), 16)
	local g = tonumber(clean:sub(3, 4), 16)
	local b = tonumber(clean:sub(5, 6), 16)
	if not r or not g or not b then return nil end
	return Color3.fromRGB(r, g, b)
end

local function createColorPickerCard(order, titleText, defaultColorTbl, getterTbl, setterTbl, presets)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 174)
	card.LayoutOrder = order
	card.BorderSizePixel = 0
	card.Parent = appPage
	round(card, 8)
	bindTheme(card, "Card")

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -135, 0, 20)
	header.Position = UDim2.fromOffset(10, 8)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.TextSize = 12
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Text = titleText
	header.Parent = card
	bindTheme(header, "TextPrimary")

	local resetBtn = Instance.new("TextButton")
	resetBtn.Size = UDim2.fromOffset(72, 20)
	resetBtn.Position = UDim2.new(1, -132, 0, 8)
	resetBtn.BorderSizePixel = 0
	resetBtn.Font = Enum.Font.GothamBold
	resetBtn.TextSize = 10
	resetBtn.Text = "Restablecer"
	resetBtn.Parent = card
	round(resetBtn, 5)
	bindTheme(resetBtn, "Panel")
	bindTheme(resetBtn, "TextMuted")

	local hexBox = Instance.new("TextBox")
	hexBox.Size = UDim2.fromOffset(54, 20)
	hexBox.Position = UDim2.new(1, -56, 0, 8)
	hexBox.BorderSizePixel = 0
	hexBox.Font = Enum.Font.GothamBold
	hexBox.TextSize = 10
	hexBox.ClearTextOnFocus = false
	hexBox.Text = "#000000"
	hexBox.Parent = card
	round(hexBox, 5)
	bindTheme(hexBox, "Panel")
	bindTheme(hexBox, "TextPrimary")

	local svBox = Instance.new("Frame")
	svBox.Size = UDim2.fromOffset(180, 96)
	svBox.Position = UDim2.fromOffset(10, 34)
	svBox.BorderSizePixel = 0
	svBox.Parent = card
	round(svBox, 6)

	local svHueLayer = Instance.new("Frame")
	svHueLayer.Size = UDim2.new(1, 0, 1, 0)
	svHueLayer.BorderSizePixel = 0
	svHueLayer.Parent = svBox
	round(svHueLayer, 6)

	local satGrad = Instance.new("UIGradient")
	satGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1))
	satGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1)
	})
	satGrad.Parent = svHueLayer

	local valLayer = Instance.new("Frame")
	valLayer.Size = UDim2.new(1, 0, 1, 0)
	valLayer.BorderSizePixel = 0
	valLayer.BackgroundColor3 = Color3.new(0, 0, 0)
	valLayer.Parent = svBox
	round(valLayer, 6)

	local valGrad = Instance.new("UIGradient")
	valGrad.Rotation = 90
	valGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0)
	})
	valGrad.Parent = valLayer

	local svCursor = Instance.new("Frame")
	svCursor.Size = UDim2.fromOffset(10, 10)
	svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	svCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	svCursor.BorderSizePixel = 0
	svCursor.ZIndex = 4
	svCursor.Parent = svBox
	round(svCursor, 5)

	local hueBar = Instance.new("Frame")
	hueBar.Size = UDim2.fromOffset(18, 96)
	hueBar.Position = UDim2.fromOffset(198, 34)
	hueBar.BorderSizePixel = 0
	hueBar.Parent = card
	round(hueBar, 6)

	local hueGrad = Instance.new("UIGradient")
	hueGrad.Rotation = 90
	hueGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
		ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0))
	})
	hueGrad.Parent = hueBar

	local hueCursor = Instance.new("Frame")
	hueCursor.Size = UDim2.new(1, 2, 0, 4)
	hueCursor.Position = UDim2.new(0, -1, 0, 0)
	hueCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	hueCursor.BorderSizePixel = 0
	hueCursor.ZIndex = 4
	hueCursor.Parent = hueBar
	round(hueCursor, 2)

	local presetsHolder = Instance.new("Frame")
	presetsHolder.Size = UDim2.new(1, -228, 0, 96)
	presetsHolder.Position = UDim2.fromOffset(224, 34)
	presetsHolder.BackgroundTransparency = 1
	presetsHolder.Parent = card

	local presetGrid = Instance.new("UIGridLayout")
	presetGrid.CellSize = UDim2.fromOffset(26, 26)
	presetGrid.CellPadding = UDim2.fromOffset(6, 6)
	presetGrid.SortOrder = Enum.SortOrder.LayoutOrder
	presetGrid.Parent = presetsHolder

	local h, s, v = 0.6, 0.6, 0.8

	local function syncFromConfig()
		local c = rgbFromTable(getterTbl())
		local ch, cs, cv = Color3.toHSV(c)
		if cs > 0.01 then
			h = ch
		end
		s = cs
		v = cv

		svHueLayer.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.Position = UDim2.new(math.clamp(s, 0, 1), 0, math.clamp(1 - v, 0, 1), 0)
		hueCursor.Position = UDim2.new(0, -1, math.clamp(h, 0, 1), -2)
		hexBox.Text = rgbToHex(c)
	end

	local function commitHSV(persist)
		local finalCol = Color3.fromHSV(
			math.clamp(h, 0, 1),
			math.clamp(s, 0, 1),
			math.clamp(v, 0, 1)
		)
		setterTbl({
			R = math.clamp(math.floor(finalCol.R * 255 + 0.5), 0, 255),
			G = math.clamp(math.floor(finalCol.G * 255 + 0.5), 0, 255),
			B = math.clamp(math.floor(finalCol.B * 255 + 0.5), 0, 255)
		})
		svHueLayer.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.Position = UDim2.new(math.clamp(s, 0, 1), 0, math.clamp(1 - v, 0, 1), 0)
		hueCursor.Position = UDim2.new(0, -1, math.clamp(h, 0, 1), -2)
		hexBox.Text = rgbToHex(finalCol)
		applyTheme()
		if persist then
			saveConfig()
		end
	end

	for i, pCol in ipairs(presets) do
		local pBtn = Instance.new("TextButton")
		pBtn.LayoutOrder = i
		pBtn.Text = ""
		pBtn.BorderSizePixel = 0
		pBtn.BackgroundColor3 = pCol
		pBtn.Parent = presetsHolder
		round(pBtn, 6)

		pBtn.MouseButton1Click:Connect(function()
			local ph, ps, pv = Color3.toHSV(pCol)
			if ps > 0.01 then h = ph end
			s = ps
			v = pv
			commitHSV(true)
		end)
	end

	local draggingSV = false
	local draggingHue = false

	local function updateSVFromPos(pos)
		local relX = math.clamp((pos.X - svBox.AbsolutePosition.X) / math.max(svBox.AbsoluteSize.X, 1), 0, 1)
		local relY = math.clamp((pos.Y - svBox.AbsolutePosition.Y) / math.max(svBox.AbsoluteSize.Y, 1), 0, 1)
		s = relX
		v = 1 - relY
		commitHSV(false)
	end

	local function updateHueFromPos(pos)
		local relY = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(hueBar.AbsoluteSize.Y, 1), 0, 1)
		h = relY
		commitHSV(false)
	end

	svBox.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSV = true
			updateSVFromPos(input.Position)
		end
	end)

	hueBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingHue = true
			updateHueFromPos(input.Position)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if draggingSV then
				updateSVFromPos(input.Position)
			elseif draggingHue then
				updateHueFromPos(input.Position)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if draggingSV then
				draggingSV = false
				commitHSV(true)
			elseif draggingHue then
				draggingHue = false
				commitHSV(true)
			end
		end
	end)

	hexBox.FocusLost:Connect(function()
		local parsed = hexToRgb(hexBox.Text)
		if parsed then
			local ph, ps, pv = Color3.toHSV(parsed)
			if ps > 0.01 then h = ph end
			s = ps
			v = pv
			commitHSV(true)
		else
			syncFromConfig()
		end
	end)

	resetBtn.MouseButton1Click:Connect(function()
		setterTbl(cloneColorTable(defaultColorTbl))
		syncFromConfig()
		applyTheme()
		saveConfig()
	end)

	syncFromConfig()
	return syncFromConfig
end

local syncAccentPicker = createColorPickerCard(
	1,
	"Color de acento",
	DefaultConfig.AccentColor,
	function() return Config.AccentColor end,
	function(v) Config.AccentColor = v end,
	{
		Color3.fromRGB(78, 124, 214),
		Color3.fromRGB(62, 168, 134),
		Color3.fromRGB(142, 104, 214),
		Color3.fromRGB(204, 132, 68),
		Color3.fromRGB(196, 82, 96),
		Color3.fromRGB(112, 132, 158)
	}
)

local syncPanelPicker = createColorPickerCard(
	2,
	"Fondo del panel",
	DefaultConfig.PanelColor,
	function() return Config.PanelColor end,
	function(v) Config.PanelColor = v end,
	{
		Color3.fromRGB(22, 24, 29),
		Color3.fromRGB(28, 30, 36),
		Color3.fromRGB(18, 22, 28),
		Color3.fromRGB(34, 32, 30),
		Color3.fromRGB(238, 240, 244),
		Color3.fromRGB(224, 228, 234)
	}
)

refreshAppearancePickers = function()
	pcall(syncAccentPicker)
	pcall(syncPanelPicker)
end

--====================================================================
--  PÁGINA 4: UTILIDADES (RESETEO GLOBAL SINCRONIZADO)
--====================================================================
local function resetAllConfig()
	Config = createFreshConfig()
	lastUpdatedWaypoint = nil
	clearWaypointInput()
	restoreNoclipParts()

	local hum = getHumanoid()
	if hum then
		applyMovementToHumanoid(hum)
	end

	applySavedWaypointOrder(false)
	saveConfig()
	applyTheme()
	refreshAppearancePickers()
	rebuildWaypointList()
	syncSortButtonLabel()
	syncClearAllButton()
end

local resetRow = Instance.new("Frame")
resetRow.Size = UDim2.new(1, 0, 0, 44)
resetRow.LayoutOrder = 1
resetRow.BorderSizePixel = 0
resetRow.Parent = utilPage
round(resetRow, 8)
bindTheme(resetRow, "Card")

local resetLbl = Instance.new("TextLabel")
resetLbl.Size = UDim2.new(1, -138, 1, 0)
resetLbl.Position = UDim2.fromOffset(12, 0)
resetLbl.BackgroundTransparency = 1
resetLbl.Font = Enum.Font.GothamMedium
resetLbl.TextSize = 12
resetLbl.TextXAlignment = Enum.TextXAlignment.Left
resetLbl.Text = "Restablecer toda la configuración"
resetLbl.Parent = resetRow
bindTheme(resetLbl, "TextPrimary")

local resetAllBtn = Instance.new("TextButton")
resetAllBtn.Size = UDim2.fromOffset(114, 26)
resetAllBtn.Position = UDim2.new(1, -124, 0.5, -13)
resetAllBtn.BorderSizePixel = 0
resetAllBtn.Font = Enum.Font.GothamBold
resetAllBtn.TextSize = 11
resetAllBtn.Text = "Restablecer todo"
resetAllBtn.Parent = resetRow
round(resetAllBtn, 6)
bindTheme(resetAllBtn, "Accent")
resetAllBtn.TextColor3 = Color3.fromRGB(255, 255, 255)

resetAllBtn.MouseButton1Click:Connect(function()
	resetAllConfig()
end)

--====================================================================
--  INICIALIZACIÓN FINAL Y SINCRONIZACIÓN
--====================================================================
applySavedWaypointOrder(false)
applyTheme()
refreshAppearancePickers()
rebuildWaypointList()
syncSortButtonLabel()
syncClearAllButton()
selectPage("Movimiento")
