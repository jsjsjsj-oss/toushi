local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local ALLY_COLOR = Color3.fromRGB(40, 255, 90)
local ENEMY_COLOR = Color3.fromRGB(255, 60, 60)
local NPC_COLOR = Color3.fromRGB(255, 255, 0)
local MAX_DISTANCE = 100000
local NPC_MAX_DISTANCE = 500
local ORB_RADIUS = 9
local LINE_THICKNESS = 1
local LINE_TRANSPARENCY = 0.5

local boneEnabled = false
local box2DEnabled = false
local nameEnabled = false
local highlightEnabled = false
local healthEnabled = false
local lineEnabled = false
local distEnabled = false
local npcEnabled = false
local timeEnabled = false

local function isAlly(player)
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local ESP_PALETTE = {
	Ally = ALLY_COLOR,
	Enemy = ENEMY_COLOR,
	NPC = NPC_COLOR,
}

local ESP_GRADIENT = true
local ESP_LITE = false

local function colorFor(player)
	return isAlly(player) and ESP_PALETTE.Ally or ESP_PALETTE.Enemy
end

local function npcColor()
	return ESP_PALETTE.NPC
end

local refreshAllEspColors

local applyToggles
local applyNpcToggle
local refreshNpcAll
local updateFooter
local tracked = {}
local npcRecords = {}
local clearBones
local destroyNpcVisuals
local antennaOrb
local timeFrame

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP_ZAKO"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local connections = {}
local function conn(c)
	connections[#connections + 1] = c
	return c
end

-- ================= 音效 =================
local function playSound(id, volume, speed)
	local s = Instance.new("Sound")
	s.Name = "ESP_UI_SFX"
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	pcall(function() s:Play() end)
	task.delay(3, function()
		if s and s.Parent then s:Destroy() end
	end)
end

local function playToggleSound()
	playSound("rbxasset://sounds/electronicpingshort.wav", 1.65, 1.08)
end

local function playPanelToggleSound(showing)
	playSound("rbxasset://sounds/swoosh.wav", 1.55, showing and 1.25 or 0.9)
end

local function playMinimizeSound(minimizing)
	playSound("rbxasset://sounds/electronicpingshort.wav", 1.5, minimizing and 1.3 or 0.92)
end

local function playStartupSound()
	playSound("rbxasset://sounds/electronicpingshort.wav", 1.8, 1.18)
	task.delay(0.10, function()
		playSound("rbxasset://sounds/electronicpingshort.wav", 1.45, 1.42)
	end)
end

local function playCloseSound()
	playSound("rbxasset://sounds/swoosh.wav", 1.7, 0.82)
	task.delay(0.12, function()
		playSound("rbxasset://sounds/hit.wav", 1.45, 0.72)
	end)
end

-- ================= 主题 =================
local CurrentTheme = {
	Accent = Color3.fromRGB(0, 229, 255),
	Accent2 = Color3.fromRGB(140, 96, 255),
	Bg1 = Color3.fromRGB(16, 22, 38),
	Bg2 = Color3.fromRGB(8, 11, 22),
	Bg3 = Color3.fromRGB(4, 6, 13),
	ToggleOn = Color3.fromRGB(0, 229, 255),
	RowOn = Color3.fromRGB(10, 52, 74),
	Rainbow = false,
}

ESP_PALETTE.Ally = CurrentTheme.Accent:Lerp(Color3.new(1, 1, 1), 0.45)
ESP_PALETTE.Enemy = CurrentTheme.Accent
ESP_PALETTE.NPC = CurrentTheme.Accent:Lerp(Color3.new(1, 1, 1), 0.25)

local RAINBOW_SEQ = (function()
	local keys = {}
	local n = 7
	for i = 0, n - 1 do
		local k = i / (n - 1)
		keys[#keys + 1] = ColorSequenceKeypoint.new(k, Color3.fromHSV(k, 0.82, 1))
	end
	return ColorSequence.new(keys)
end)()

local rainbowGradients = {}
local function trackRainbow(g)
	rainbowGradients[#rainbowGradients + 1] = { grad = g, base = g.Rotation }
end

local function restoreRainbowRotations()
	for _, entry in ipairs(rainbowGradients) do
		if entry.grad and entry.grad.Parent then
			entry.grad.Rotation = entry.base
		end
	end
end

local function accentSeq(t)
	if t.Rainbow then
		return RAINBOW_SEQ
	end
	return ColorSequence.new(t.Accent, t.Accent2)
end

local ThemePresets = {
	{ Name = "霓虹青", Accent = Color3.fromRGB(0, 229, 255), Accent2 = Color3.fromRGB(140, 96, 255) },
	{ Name = "熔岩红", Accent = Color3.fromRGB(255, 74, 92), Accent2 = Color3.fromRGB(255, 160, 60) },
	{ Name = "极光绿", Accent = Color3.fromRGB(38, 232, 160), Accent2 = Color3.fromRGB(120, 235, 255) },
	{ Name = "暗夜紫", Accent = Color3.fromRGB(168, 110, 255), Accent2 = Color3.fromRGB(88, 180, 255) },
	{ Name = "流沙金", Accent = Color3.fromRGB(255, 196, 74), Accent2 = Color3.fromRGB(255, 120, 60) },
	{ Name = "樱粉", Accent = Color3.fromRGB(255, 110, 180), Accent2 = Color3.fromRGB(255, 190, 220) },
	{ Name = "彩虹", Accent = Color3.fromRGB(255, 90, 120), Accent2 = Color3.fromRGB(120, 220, 255), Rainbow = true },
}

local themeUpdaters = {}
local function registerThemeUpdater(fn)
	themeUpdaters[#themeUpdaters + 1] = fn
end

local function applyThemeColors(accent, accent2, rainbow)
	CurrentTheme.Rainbow = rainbow and true or false
	CurrentTheme.Accent = accent
	CurrentTheme.Accent2 = accent2 or accent:Lerp(Color3.new(1, 1, 1), 0.25)
	CurrentTheme.Bg1 = accent:Lerp(Color3.fromRGB(10, 14, 26), 0.80)
	CurrentTheme.Bg2 = accent:Lerp(Color3.fromRGB(6, 8, 16), 0.90)
	CurrentTheme.Bg3 = accent:Lerp(Color3.fromRGB(2, 3, 8), 0.95)
	CurrentTheme.ToggleOn = accent
	CurrentTheme.RowOn = accent:Lerp(Color3.fromRGB(0, 0, 0), 0.62)

	if not CurrentTheme.Rainbow then
		restoreRainbowRotations()
		-- 透视颜色 = 选中的主题主色（敌人为主色，队友提亮，NPC 浅色）
		ESP_PALETTE.Ally = CurrentTheme.Accent:Lerp(Color3.new(1, 1, 1), 0.45)
		ESP_PALETTE.Enemy = CurrentTheme.Accent
		ESP_PALETTE.NPC = CurrentTheme.Accent:Lerp(Color3.new(1, 1, 1), 0.25)
	end

	for _, fn in ipairs(themeUpdaters) do
		pcall(fn, CurrentTheme)
	end

	if typeof(refreshAllEspColors) == "function" then
		refreshAllEspColors()
	end
end

local function disableAllFeatures()
	boneEnabled = false
	box2DEnabled = false
	nameEnabled = false
	highlightEnabled = false
	healthEnabled = false
	lineEnabled = false
	distEnabled = false
	npcEnabled = false
	timeEnabled = false

	if antennaOrb then antennaOrb.Visible = false end
	if timeFrame then timeFrame.Visible = false end

	for player, entry in pairs(tracked) do
		clearBones(entry)
		tracked[player] = nil
	end
	for model in pairs(npcRecords) do
		destroyNpcVisuals(model)
	end
	if typeof(updateFooter) == "function" then updateFooter() end
end

-- ================= 时钟条（默认关闭） =================
timeFrame = Instance.new("Frame")
timeFrame.Name = "ClockFrame"
timeFrame.AnchorPoint = Vector2.new(0.5, 0.5)
timeFrame.Size = UDim2.fromOffset(132, 40)
timeFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
timeFrame.BackgroundColor3 = Color3.fromRGB(10, 14, 26)
timeFrame.BackgroundTransparency = 0.2
timeFrame.BorderSizePixel = 0
timeFrame.Active = true
timeFrame.Visible = false
timeFrame.Parent = screenGui
Instance.new("UICorner", timeFrame).CornerRadius = UDim.new(1, 0)
local timeStroke = Instance.new("UIStroke", timeFrame)
timeStroke.Color = CurrentTheme.Accent
timeStroke.Thickness = 1
timeStroke.Transparency = 0.35

local timeGlow = Instance.new("Frame")
timeGlow.Size = UDim2.fromOffset(46, 4)
timeGlow.AnchorPoint = Vector2.new(0.5, 1)
timeGlow.Position = UDim2.new(0.5, 0, 0, 2)
timeGlow.BackgroundColor3 = CurrentTheme.Accent2
timeGlow.BackgroundTransparency = 0.6
timeGlow.BorderSizePixel = 0
timeGlow.Parent = timeFrame
Instance.new("UICorner", timeGlow).CornerRadius = UDim.new(1, 0)

local timeLabel = Instance.new("TextLabel")
timeLabel.Size = UDim2.new(1, -18, 0, 20)
timeLabel.Position = UDim2.fromOffset(9, 5)
timeLabel.BackgroundTransparency = 1
timeLabel.Text = "00:00:00"
timeLabel.TextColor3 = Color3.fromRGB(232, 244, 255)
timeLabel.Font = Enum.Font.GothamBold
timeLabel.TextSize = 16
timeLabel.TextXAlignment = Enum.TextXAlignment.Center
timeLabel.Parent = timeFrame

local dateLabel = Instance.new("TextLabel")
dateLabel.Size = UDim2.new(1, -18, 0, 11)
dateLabel.Position = UDim2.fromOffset(9, 24)
dateLabel.BackgroundTransparency = 1
dateLabel.Text = "---- / -- / --"
dateLabel.TextColor3 = Color3.fromRGB(132, 148, 178)
dateLabel.Font = Enum.Font.Gotham
dateLabel.TextSize = 9
dateLabel.TextXAlignment = Enum.TextXAlignment.Center
dateLabel.Parent = timeFrame

registerThemeUpdater(function(t)
	timeStroke.Color = t.Accent
	timeGlow.BackgroundColor3 = t.Accent2
end)

do
	local dragging, dragInput, dragStart, startPos
	timeFrame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = timeFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	timeFrame.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			timeFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

task.spawn(function()
	while screenGui.Parent do
		if timeEnabled then
			local now = os.date("*t")
			timeLabel.Text = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
			dateLabel.Text = string.format("%04d / %02d / %02d", now.year, now.month, now.day)
		end
		task.wait(0.25)
	end
end)

-- ================= 左下角提示 =================
local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "NotifyContainer"
notifyContainer.AnchorPoint = Vector2.new(0, 1)
notifyContainer.Position = UDim2.new(0, 12, 1, -12)
notifyContainer.Size = UDim2.fromOffset(160, 180)
notifyContainer.BackgroundTransparency = 1
notifyContainer.ClipsDescendants = false
notifyContainer.Parent = screenGui

local notifyList = Instance.new("UIListLayout")
notifyList.Parent = notifyContainer
notifyList.SortOrder = Enum.SortOrder.LayoutOrder
notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifyList.Padding = UDim.new(0, 4)

local function showNotify(text, color)
	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(158, 24)
	slot.BackgroundTransparency = 1
	slot.Parent = notifyContainer

	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, 0, 1, 0)
	box.Position = UDim2.new(0, -190, 0, 0)
	box.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
	box.BackgroundTransparency = 0.1
	box.BorderSizePixel = 0
	box.Parent = slot
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 7)

	local leftBar = Instance.new("Frame")
	leftBar.Size = UDim2.fromOffset(3, 14)
	leftBar.Position = UDim2.new(0, 7, 0.5, -7)
	leftBar.BackgroundColor3 = color or CurrentTheme.Accent
	leftBar.BorderSizePixel = 0
	leftBar.Parent = box
	Instance.new("UICorner", leftBar).CornerRadius = UDim.new(1, 0)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -24, 1, 0)
	label.Position = UDim2.fromOffset(16, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(230, 236, 248)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = box

	TweenService:Create(box, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	task.delay(1.4, function()
		if not box.Parent then return end
		TweenService:Create(box, TweenInfo.new(0.18), {Position = UDim2.new(0, -190, 0, 0), BackgroundTransparency = 1}):Play()
		TweenService:Create(label, TweenInfo.new(0.18), {TextTransparency = 1}):Play()
		TweenService:Create(leftBar, TweenInfo.new(0.18), {BackgroundTransparency = 1}):Play()
		task.wait(0.2)
		slot:Destroy()
	end)
end

-- ================= 右下角大弹窗 =================
local popupGui = Instance.new("ScreenGui")
popupGui.Name = "NotifyGui"
popupGui.ResetOnSpawn = false
popupGui.IgnoreGuiInset = true
popupGui.DisplayOrder = 2147483646
popupGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local popupContainer = Instance.new("Frame")
popupContainer.AnchorPoint = Vector2.new(1, 1)
popupContainer.Position = UDim2.new(1, -12, 1, -78)
popupContainer.Size = UDim2.fromOffset(252, 300)
popupContainer.BackgroundTransparency = 1
popupContainer.Parent = popupGui

local popupLayout = Instance.new("UIListLayout")
popupLayout.Parent = popupContainer
popupLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
popupLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
popupLayout.Padding = UDim.new(0, 6)

local function notify(title, message, duration, color)
	playStartupSound()
	title = title or "提示"
	message = message or ""
	duration = typeof(duration) == "number" and duration or 3
	color = typeof(color) == "Color3" and color or CurrentTheme.Accent

	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(252, 58)
	slot.BackgroundTransparency = 1
	slot.Parent = popupContainer

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 1, 0)
	card.Position = UDim2.new(1, 44, 0, 0)
	card.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Parent = slot
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 11)

	local cardStroke = Instance.new("UIStroke", card)
	cardStroke.Color = color
	cardStroke.Thickness = 1
	cardStroke.Transparency = 0.45

	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromOffset(58, 58)
	tint.Position = UDim2.fromOffset(0, 0)
	tint.BackgroundColor3 = color
	tint.BackgroundTransparency = 0.9
	tint.BorderSizePixel = 0
	tint.Parent = card
	Instance.new("UICorner", tint).CornerRadius = UDim.new(0, 11)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -26, 0, 18)
	titleLbl.Position = UDim2.fromOffset(14, 10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(242, 246, 255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = card

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Size = UDim2.new(1, -26, 0, 26)
	msgLbl.Position = UDim2.fromOffset(14, 29)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Text = message
	msgLbl.TextColor3 = Color3.fromRGB(158, 168, 190)
	msgLbl.Font = Enum.Font.Gotham
	msgLbl.TextSize = 10
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextWrapped = true
	msgLbl.Parent = card

	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	task.delay(duration, function()
		if not card.Parent then return end
		TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(1, 44, 0, 0)}):Play()
		TweenService:Create(card, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		TweenService:Create(tint, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
		TweenService:Create(msgLbl, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
		TweenService:Create(cardStroke, TweenInfo.new(0.2), {Transparency = 1}):Play()
		task.wait(0.24)
		slot:Destroy()
	end)
end

-- ================= 顶部启动横幅 =================
local splash = Instance.new("Frame")
splash.Name = "Splash"
splash.AnchorPoint = Vector2.new(0.5, 0)
splash.Position = UDim2.new(0.5, 0, 0, -96)
splash.Size = UDim2.fromOffset(208, 40)
splash.BackgroundColor3 = Color3.fromRGB(8, 11, 20)
splash.BackgroundTransparency = 0.05
splash.BorderSizePixel = 0
splash.Parent = screenGui
Instance.new("UICorner", splash).CornerRadius = UDim.new(0, 12)

local splashStroke = Instance.new("UIStroke", splash)
splashStroke.Color = CurrentTheme.Accent
splashStroke.Thickness = 1.2
splashStroke.Transparency = 0.35

local splashLogo = Instance.new("Frame")
splashLogo.Size = UDim2.fromOffset(4, 22)
splashLogo.Position = UDim2.fromOffset(10, 9)
splashLogo.BackgroundColor3 = Color3.new(1, 1, 1)
splashLogo.BorderSizePixel = 0
splashLogo.Parent = splash
Instance.new("UICorner", splashLogo).CornerRadius = UDim.new(1, 0)

local splashLogoGrad = Instance.new("UIGradient", splashLogo)
splashLogoGrad.Rotation = 90
splashLogoGrad.Color = accentSeq(CurrentTheme)
trackRainbow(splashLogoGrad)

local splashTitle = Instance.new("TextLabel")
splashTitle.Size = UDim2.new(1, -70, 1, 0)
splashTitle.Position = UDim2.fromOffset(22, 0)
splashTitle.BackgroundTransparency = 1
splashTitle.Text = "ZAKO  ·  杂鱼透视"
splashTitle.TextColor3 = Color3.fromRGB(238, 244, 255)
splashTitle.Font = Enum.Font.GothamBold
splashTitle.TextSize = 13
splashTitle.TextXAlignment = Enum.TextXAlignment.Left
splashTitle.Parent = splash

local splashStatus = Instance.new("TextLabel")
splashStatus.Size = UDim2.fromOffset(50, 14)
splashStatus.AnchorPoint = Vector2.new(1, 0.5)
splashStatus.Position = UDim2.new(1, -12, 0.5, 0)
splashStatus.BackgroundColor3 = CurrentTheme.RowOn
splashStatus.BackgroundTransparency = 0.2
splashStatus.Text = "OK"
splashStatus.TextColor3 = CurrentTheme.Accent
splashStatus.Font = Enum.Font.GothamBold
splashStatus.TextSize = 9
splashStatus.Parent = splash
Instance.new("UICorner", splashStatus).CornerRadius = UDim.new(1, 0)

registerThemeUpdater(function(t)
	splashStroke.Color = t.Accent
	splashLogoGrad.Color = accentSeq(t)
	splashStatus.BackgroundColor3 = t.RowOn
	splashStatus.TextColor3 = t.Accent
end)

TweenService:Create(splash,
	TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	{Position = UDim2.new(0.5, 0, 0, 64)}):Play()

task.delay(2.1, function()
	TweenService:Create(splash,
		TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{Position = UDim2.new(0.5, 0, 0, -96)}):Play()
end)

playSound("rbxasset://sounds/electronicpingshort.wav", 0.5, 1)

task.delay(0.5, function()
	notify("杂鱼透视", "弹窗加载成功", 3, Color3.fromRGB(52, 211, 153))
end)
task.delay(0.7, function()
	notify("杂鱼透视", "功能加载成功", 3, Color3.fromRGB(52, 211, 153))
end)
task.delay(1, function()
	notify("杂鱼透视", "玩游戏还要开挂zako~那就帮你一回zako~ 粉丝", 3, Color3.fromRGB(52, 211, 153))
end)
task.delay(3, function()
	notify("杂鱼透视", "全部加载成功共三秒", 3, Color3.fromRGB(52, 211, 153))
end)

-- ================= 天线圆点 =================
antennaOrb = Instance.new("Frame")
antennaOrb.Name = "AntennaOrb"
antennaOrb.AnchorPoint = Vector2.new(0.5, 0.5)
antennaOrb.Position = UDim2.new(0.5, 0, 0, ORB_RADIUS)
antennaOrb.Size = UDim2.fromOffset(ORB_RADIUS * 2, ORB_RADIUS * 2)
antennaOrb.BackgroundColor3 = Color3.new(1, 1, 1)
antennaOrb.BorderSizePixel = 0
antennaOrb.ZIndex = 51
antennaOrb.Visible = lineEnabled
antennaOrb.Parent = screenGui
Instance.new("UICorner", antennaOrb).CornerRadius = UDim.new(1, 0)
local oStroke = Instance.new("UIStroke", antennaOrb)
oStroke.Color = Color3.new(1, 1, 1)
oStroke.Thickness = 2

-- ================= 主面板 =================
local PANEL_W = 214
local HEADER_H = 46
local TOOLBAR_H = 24
local LIST_H = 198
local ACTIONS_H = 36
local PANEL_H = HEADER_H + TOOLBAR_H + LIST_H + ACTIONS_H + 8

local uiFrame = Instance.new("Frame")
uiFrame.Name = "Panel"
uiFrame.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
uiFrame.Position = UDim2.new(1, -PANEL_W - 10, 0, 14)
uiFrame.BackgroundColor3 = Color3.fromRGB(6, 8, 16)
uiFrame.BackgroundTransparency = 0.1
uiFrame.BorderSizePixel = 0
uiFrame.Active = true
uiFrame.ClipsDescendants = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0, 16)

local panelGrad = Instance.new("UIGradient", uiFrame)
panelGrad.Rotation = 110
panelGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, CurrentTheme.Bg1),
	ColorSequenceKeypoint.new(0.5, CurrentTheme.Bg2),
	ColorSequenceKeypoint.new(1, CurrentTheme.Bg3),
})

local panelStroke = Instance.new("UIStroke", uiFrame)
panelStroke.Color = CurrentTheme.Accent
panelStroke.Thickness = 1.4
panelStroke.Transparency = 0.2

local panelEdge = Instance.new("Frame")
panelEdge.Size = UDim2.new(0, 2, 0, 60)
panelEdge.Position = UDim2.fromOffset(0, 16)
panelEdge.BackgroundColor3 = Color3.new(1, 1, 1)
panelEdge.BorderSizePixel = 0
panelEdge.Parent = uiFrame
Instance.new("UICorner", panelEdge).CornerRadius = UDim.new(1, 0)
local panelEdgeGrad = Instance.new("UIGradient", panelEdge)
panelEdgeGrad.Rotation = 90
panelEdgeGrad.Color = accentSeq(CurrentTheme)
trackRainbow(panelEdgeGrad)
panelEdgeGrad.Transparency = NumberSequence.new(0.7, 0.6)

registerThemeUpdater(function(t)
	panelGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, t.Bg1),
		ColorSequenceKeypoint.new(0.5, t.Bg2),
		ColorSequenceKeypoint.new(1, t.Bg3),
	})
	panelStroke.Color = t.Accent
	panelEdgeGrad.Color = accentSeq(t)
end)

local uiScale = Instance.new("UIScale", uiFrame)
uiScale.Scale = 0.94
task.defer(function()
	TweenService:Create(uiScale, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Scale = 1}):Play()
	TweenService:Create(uiFrame, TweenInfo.new(0.32), {BackgroundTransparency = 0.04}):Play()
end)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, HEADER_H)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.Parent = uiFrame

local logo = Instance.new("Frame")
logo.Size = UDim2.fromOffset(26, 26)
logo.Position = UDim2.fromOffset(11, 10)
logo.BackgroundColor3 = Color3.new(1, 1, 1)
logo.BorderSizePixel = 0
logo.Parent = titleBar
Instance.new("UICorner", logo).CornerRadius = UDim.new(0, 8)
local logoGrad = Instance.new("UIGradient", logo)
logoGrad.Rotation = 45
logoGrad.Color = accentSeq(CurrentTheme)
trackRainbow(logoGrad)

local logoTxt = Instance.new("TextLabel")
logoTxt.Size = UDim2.fromScale(1, 1)
logoTxt.BackgroundTransparency = 1
logoTxt.Text = "杂"
logoTxt.TextColor3 = Color3.fromRGB(6, 8, 16)
logoTxt.Font = Enum.Font.GothamBlack
logoTxt.TextSize = 13
logoTxt.Parent = logo

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -112, 0, 16)
title.Position = UDim2.fromOffset(45, 8)
title.BackgroundTransparency = 1
title.Text = "ZAKO 12.0"
title.TextColor3 = Color3.fromRGB(240, 245, 255)
title.Font = Enum.Font.GothamBlack
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = titleBar

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(1, -112, 0, 11)
subtitle.Position = UDim2.fromOffset(45, 24)
subtitle.BackgroundTransparency = 1
subtitle.Text = "杂鱼透视 12.0 · 终端面板"
subtitle.TextColor3 = Color3.fromRGB(126, 142, 172)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 8
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = titleBar

registerThemeUpdater(function(t)
	logoGrad.Color = accentSeq(t)
	subtitle.TextColor3 = t.Accent:Lerp(Color3.new(1, 1, 1), 0.25)
end)

local function makeHeaderBtn(text, offset, bg, hoverBg, txt, hoverTxt)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(20, 20)
	b.Position = UDim2.new(1, offset, 0, 12)
	b.BackgroundColor3 = bg
	b.BackgroundTransparency = 0.3
	b.Text = text
	b.TextColor3 = txt
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.AutoButtonColor = false
	b.Parent = titleBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.14), {BackgroundColor3 = hoverBg, BackgroundTransparency = 0, TextColor3 = hoverTxt}):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.14), {BackgroundColor3 = bg, BackgroundTransparency = 0.3, TextColor3 = txt}):Play()
	end)
	return b
end

local minBtn = makeHeaderBtn("–", -50, Color3.fromRGB(34, 40, 60), Color3.fromRGB(60, 72, 100),
	Color3.fromRGB(178, 188, 208), Color3.fromRGB(255, 255, 255))
local closeBtn = makeHeaderBtn("×", -26, Color3.fromRGB(58, 28, 40), Color3.fromRGB(142, 44, 64),
	Color3.fromRGB(236, 122, 140), Color3.fromRGB(255, 255, 255))

-- 顶部工具条：统计 + 一键全关
local toolbar = Instance.new("Frame")
toolbar.Size = UDim2.new(1, -20, 0, TOOLBAR_H - 6)
toolbar.Position = UDim2.fromOffset(10, HEADER_H)
toolbar.BackgroundColor3 = Color3.new(1, 1, 1)
toolbar.BackgroundTransparency = 0.94
toolbar.BorderSizePixel = 0
toolbar.Parent = uiFrame
Instance.new("UICorner", toolbar).CornerRadius = UDim.new(1, 0)

local progressTrack = Instance.new("Frame")
progressTrack.Size = UDim2.new(1, -70, 0, 4)
progressTrack.Position = UDim2.fromOffset(9, 7)
progressTrack.BackgroundColor3 = Color3.fromRGB(32, 38, 56)
progressTrack.BorderSizePixel = 0
progressTrack.Parent = toolbar
Instance.new("UICorner", progressTrack).CornerRadius = UDim.new(1, 0)

local progressFill = Instance.new("Frame")
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = Color3.new(1, 1, 1)
progressFill.BorderSizePixel = 0
progressFill.Parent = progressTrack
Instance.new("UICorner", progressFill).CornerRadius = UDim.new(1, 0)
local progressGrad = Instance.new("UIGradient", progressFill)
progressGrad.Color = accentSeq(CurrentTheme)
trackRainbow(progressGrad)

local progressLabel = Instance.new("TextLabel")
progressLabel.Size = UDim2.fromOffset(46, 12)
progressLabel.AnchorPoint = Vector2.new(1, 0.5)
progressLabel.Position = UDim2.new(1, -10, 0.5, 0)
progressLabel.BackgroundTransparency = 1
progressLabel.Text = "0 / 9"
progressLabel.TextColor3 = Color3.fromRGB(150, 164, 192)
progressLabel.Font = Enum.Font.GothamBold
progressLabel.TextSize = 9
progressLabel.TextXAlignment = Enum.TextXAlignment.Right
progressLabel.Parent = toolbar

registerThemeUpdater(function(t)
	progressGrad.Color = accentSeq(t)
	progressLabel.TextColor3 = t.Rainbow and Color3.fromHSV((os.clock() * 0.22) % 1, 0.82, 1)
		or t.Accent:Lerp(Color3.fromRGB(150, 164, 192), 0.35)
end)

local listFrame = Instance.new("ScrollingFrame")
listFrame.Name = "RowsScroll"
listFrame.Size = UDim2.new(1, -18, 0, LIST_H)
listFrame.Position = UDim2.fromOffset(9, HEADER_H + TOOLBAR_H)
listFrame.BackgroundTransparency = 1
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 2
listFrame.ScrollBarImageColor3 = CurrentTheme.Accent
listFrame.ScrollBarImageTransparency = 0.4
listFrame.CanvasSize = UDim2.new(0, 0, 0, 420)
listFrame.ScrollingDirection = Enum.ScrollingDirection.Y
listFrame.Parent = uiFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Parent = listFrame
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, 3)

registerThemeUpdater(function(t)
	listFrame.ScrollBarImageColor3 = t.Accent
end)

local allSwitches = {}
local orderCounter = 0

local function nextOrder()
	orderCounter = orderCounter + 1
	return orderCounter
end

local function createGroupHeader(text)
	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, -4, 0, 15)
	head.BackgroundTransparency = 1
	head.LayoutOrder = nextOrder()
	head.Parent = listFrame

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(70, 15)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(120, 134, 162)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = head

	local line = Instance.new("Frame")
	line.Size = UDim2.new(1, -80, 0, 1)
	line.Position = UDim2.fromOffset(76, 7)
	line.BackgroundColor3 = Color3.fromRGB(60, 70, 96)
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Parent = head
	local lineGrad = Instance.new("UIGradient", line)
	lineGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})

	registerThemeUpdater(function(t)
		lbl.TextColor3 = t.Accent:Lerp(Color3.fromRGB(120, 134, 162), 0.5)
	end)
end

local function createRow(text, icon, rowOrder, default, callback)
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, -4, 0, 27)
	row.BackgroundColor3 = Color3.new(1, 1, 1)
	row.BackgroundTransparency = 0.95
	row.BorderSizePixel = 0
	row.Text = ""
	row.AutoButtonColor = false
	row.LayoutOrder = rowOrder or nextOrder()
	row.Parent = listFrame
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)

	local rowStroke = Instance.new("UIStroke", row)
	rowStroke.Color = Color3.fromRGB(52, 60, 82)
	rowStroke.Thickness = 1
	rowStroke.Transparency = 0.7

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(2, 12)
	bar.Position = UDim2.new(0, 5, 0.5, -6)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BorderSizePixel = 0
	bar.BackgroundTransparency = 1
	bar.Parent = row
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	local barGrad = Instance.new("UIGradient", bar)
	barGrad.Rotation = 90
	barGrad.Color = accentSeq(CurrentTheme)
	trackRainbow(barGrad)

	local iconBox = Instance.new("Frame")
	iconBox.Size = UDim2.fromOffset(17, 17)
	iconBox.Position = UDim2.fromOffset(10, 5)
	iconBox.BackgroundColor3 = Color3.new(1, 1, 1)
	iconBox.BackgroundTransparency = 0.93
	iconBox.BorderSizePixel = 0
	iconBox.Parent = row
	Instance.new("UICorner", iconBox).CornerRadius = UDim.new(0, 6)

	local iconLbl = Instance.new("TextLabel")
	iconLbl.Size = UDim2.fromScale(1, 1)
	iconLbl.BackgroundTransparency = 1
	iconLbl.Text = icon
	iconLbl.TextColor3 = Color3.fromRGB(140, 152, 178)
	iconLbl.Font = Enum.Font.GothamBold
	iconLbl.TextSize = 10
	iconLbl.Parent = iconBox

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -96, 1, 0)
	nameLbl.Position = UDim2.fromOffset(33, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = text
	nameLbl.TextColor3 = Color3.fromRGB(196, 204, 222)
	nameLbl.Font = Enum.Font.GothamMedium
	nameLbl.TextSize = 11
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = row

	local track = Instance.new("Frame")
	track.Size = UDim2.fromOffset(28, 15)
	track.Position = UDim2.new(1, -37, 0.5, -7.5)
	track.BackgroundColor3 = Color3.fromRGB(28, 34, 50)
	track.BorderSizePixel = 0
	track.Parent = row
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local trackStroke = Instance.new("UIStroke", track)
	trackStroke.Color = Color3.fromRGB(64, 74, 100)
	trackStroke.Thickness = 1
	trackStroke.Transparency = 0.4

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(11, 11)
	knob.Position = UDim2.fromOffset(2, 2)
	knob.BackgroundColor3 = Color3.fromRGB(120, 132, 158)
	knob.BorderSizePixel = 0
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local state = default

	local function applyState(animate)
		local knobPos = state and UDim2.fromOffset(15, 2) or UDim2.fromOffset(2, 2)
		local knobColor = state and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(120, 132, 158)
		local trackColor = state and CurrentTheme.RowOn or Color3.fromRGB(28, 34, 50)
		local trackStrokeColor = state and CurrentTheme.Accent or Color3.fromRGB(64, 74, 100)
		local trackStrokeTrans = state and 0.1 or 0.4
		local barTrans = state and 0 or 1
		local rowColor = state and CurrentTheme.Accent or Color3.new(1, 1, 1)
		local rowTrans = state and 0.9 or 0.95
		local rowStrokeColor = state and CurrentTheme.Accent or Color3.fromRGB(52, 60, 82)
		local rowStrokeTrans = state and 0.55 or 0.7
		local iconColor = state and CurrentTheme.Accent or Color3.new(1, 1, 1)
		local iconTrans = state and 0.82 or 0.93
		local iconTxtColor = state and CurrentTheme.Accent or Color3.fromRGB(140, 152, 178)
		local nameColor = state and Color3.fromRGB(240, 246, 255) or Color3.fromRGB(196, 204, 222)

		if animate then
			local ti = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(knob, ti, {Position = knobPos, BackgroundColor3 = knobColor}):Play()
			TweenService:Create(track, ti, {BackgroundColor3 = trackColor}):Play()
			TweenService:Create(trackStroke, ti, {Color = trackStrokeColor, Transparency = trackStrokeTrans}):Play()
			TweenService:Create(bar, ti, {BackgroundTransparency = barTrans}):Play()
			TweenService:Create(row, ti, {BackgroundColor3 = rowColor, BackgroundTransparency = rowTrans}):Play()
			TweenService:Create(rowStroke, ti, {Color = rowStrokeColor, Transparency = rowStrokeTrans}):Play()
			TweenService:Create(iconBox, ti, {BackgroundColor3 = iconColor, BackgroundTransparency = iconTrans}):Play()
			TweenService:Create(iconLbl, ti, {TextColor3 = iconTxtColor}):Play()
			TweenService:Create(nameLbl, ti, {TextColor3 = nameColor}):Play()
		else
			knob.Position = knobPos
			knob.BackgroundColor3 = knobColor
			track.BackgroundColor3 = trackColor
			trackStroke.Color = trackStrokeColor
			trackStroke.Transparency = trackStrokeTrans
			bar.BackgroundTransparency = barTrans
			row.BackgroundColor3 = rowColor
			row.BackgroundTransparency = rowTrans
			rowStroke.Color = rowStrokeColor
			rowStroke.Transparency = rowStrokeTrans
			iconBox.BackgroundColor3 = iconColor
			iconBox.BackgroundTransparency = iconTrans
			iconLbl.TextColor3 = iconTxtColor
			nameLbl.TextColor3 = nameColor
		end
	end

	registerThemeUpdater(function()
		barGrad.Color = accentSeq(CurrentTheme)
		applyState(false)
	end)

	allSwitches[#allSwitches + 1] = function()
		state = false
		applyState(false)
	end

	row.MouseButton1Click:Connect(function()
		state = not state
		applyState(true)
		playToggleSound()
		callback(state)
		updateFooter()
		showNotify(text .. (state and " 已开启" or " 已关闭"),
			state and CurrentTheme.Accent or Color3.fromRGB(255, 92, 104))
	end)

	row.MouseEnter:Connect(function()
		if not state then
			TweenService:Create(row, TweenInfo.new(0.12), {BackgroundTransparency = 0.9}):Play()
		end
	end)
	row.MouseLeave:Connect(function()
		if not state then
			TweenService:Create(row, TweenInfo.new(0.12), {BackgroundTransparency = 0.95}):Play()
		end
	end)

	applyState(false)
	return row
end

createGroupHeader("视觉透视")
createRow("骨骼透视", "骨", nil, boneEnabled,      function(s) boneEnabled = s applyToggles() end)
createRow("2D 方框",  "框", nil, box2DEnabled,     function(s) box2DEnabled = s applyToggles() end)
createRow("模型高亮", "亮", nil, highlightEnabled, function(s) highlightEnabled = s applyToggles() end)

createGroupHeader("信息显示")
createRow("名字显示", "名", nil, nameEnabled,   function(s) nameEnabled = s applyToggles() end)
createRow("血条显示", "血", nil, healthEnabled, function(s) healthEnabled = s applyToggles() end)
createRow("距离显示", "距", nil, distEnabled,   function(s) distEnabled = s applyToggles() end)

createGroupHeader("扩展工具")
createRow("NPC 透视", "N", nil, npcEnabled,  function(s) npcEnabled = s applyNpcToggle() end)
createRow("天线连线", "线", nil, lineEnabled, function(s) lineEnabled = s antennaOrb.Visible = s applyToggles() end)
createRow("时间显示", "时", nil, timeEnabled, function(s) timeEnabled = s timeFrame.Visible = s end)

task.defer(function()
	listFrame.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 6)
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		listFrame.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 6)
	end)
end)

-- 底部操作按钮
local function createActionBtn(text, xScale, xOffset, wScale, wOffset, normalBg, hoverBg, txtColor)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(wScale, wOffset, 0, 26)
	b.Position = UDim2.new(xScale, xOffset, 1, -32)
	b.BackgroundColor3 = normalBg
	b.BackgroundTransparency = 0.85
	b.Text = text
	b.TextColor3 = txtColor
	b.Font = Enum.Font.GothamBold
	b.TextSize = 10
	b.AutoButtonColor = false
	b.Parent = uiFrame
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
	local bs = Instance.new("UIStroke", b)
	bs.Color = Color3.fromRGB(70, 82, 108)
	bs.Thickness = 1
	bs.Transparency = 0.6
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = hoverBg, BackgroundTransparency = 0.55}):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = normalBg, BackgroundTransparency = 0.85}):Play()
	end)
	return b
end

local allOffBtn = createActionBtn("全部关闭", 0, 9, 0, 46,
	Color3.fromRGB(120, 40, 52), Color3.fromRGB(180, 60, 76), Color3.fromRGB(255, 170, 180))

local themeBtn = createActionBtn("配色", 0, 59, 0, 46,
	Color3.fromRGB(36, 44, 66), Color3.fromRGB(58, 70, 104), Color3.fromRGB(200, 212, 232))

local switchUglyBtn = createActionBtn("1.0 版", 0, 109, 0, 46,
	Color3.fromRGB(72, 46, 96), Color3.fromRGB(112, 70, 152), Color3.fromRGB(232, 208, 255))

local switchLiteBtn = createActionBtn("减轻卡顿", 0, 159, 0, 46,
	Color3.fromRGB(28, 80, 62), Color3.fromRGB(44, 122, 94), Color3.fromRGB(190, 244, 222))

local themeDot = Instance.new("Frame")
themeDot.Size = UDim2.fromOffset(7, 7)
themeDot.AnchorPoint = Vector2.new(1, 0.5)
themeDot.Position = UDim2.new(1, -9, 0.5, 0)
themeDot.BackgroundColor3 = Color3.new(1, 1, 1)
themeDot.BorderSizePixel = 0
themeDot.Parent = themeBtn
Instance.new("UICorner", themeDot).CornerRadius = UDim.new(1, 0)
local themeDotGrad = Instance.new("UIGradient", themeDot)
themeDotGrad.Rotation = 45
themeDotGrad.Color = accentSeq(CurrentTheme)
trackRainbow(themeDotGrad)

-- ================= 配色面板 =================
local colorFrame = Instance.new("Frame")
colorFrame.Name = "ColorPicker"
colorFrame.Size = UDim2.fromOffset(196, 268)
colorFrame.Position = UDim2.new(1, -PANEL_W - 216, 0, 14)
colorFrame.BackgroundColor3 = Color3.fromRGB(7, 10, 20)
colorFrame.BackgroundTransparency = 0.05
colorFrame.BorderSizePixel = 0
colorFrame.Visible = false
colorFrame.Active = true
colorFrame.Parent = screenGui
Instance.new("UICorner", colorFrame).CornerRadius = UDim.new(0, 14)

local cfGrad = Instance.new("UIGradient", colorFrame)
cfGrad.Rotation = 110
cfGrad.Color = ColorSequence.new(CurrentTheme.Bg1, CurrentTheme.Bg3)

local cfStroke = Instance.new("UIStroke", colorFrame)
cfStroke.Color = CurrentTheme.Accent
cfStroke.Thickness = 1.3
cfStroke.Transparency = 0.25

registerThemeUpdater(function(t)
	cfGrad.Color = ColorSequence.new(t.Bg1, t.Bg3)
	cfStroke.Color = t.Accent
	themeDotGrad.Color = accentSeq(t)
end)

local cfTitle = Instance.new("TextLabel")
cfTitle.Size = UDim2.new(1, -42, 0, 22)
cfTitle.Position = UDim2.fromOffset(12, 8)
cfTitle.BackgroundTransparency = 1
cfTitle.Text = "配色主题"
cfTitle.TextColor3 = Color3.fromRGB(238, 244, 255)
cfTitle.Font = Enum.Font.GothamBold
cfTitle.TextSize = 12
cfTitle.TextXAlignment = Enum.TextXAlignment.Left
cfTitle.Parent = colorFrame

local cfClose = Instance.new("TextButton")
cfClose.Size = UDim2.fromOffset(20, 20)
cfClose.Position = UDim2.new(1, -28, 0, 9)
cfClose.BackgroundColor3 = Color3.fromRGB(58, 28, 40)
cfClose.BackgroundTransparency = 0.2
cfClose.Text = "×"
cfClose.TextColor3 = Color3.fromRGB(236, 122, 140)
cfClose.Font = Enum.Font.GothamBold
cfClose.TextSize = 12
cfClose.AutoButtonColor = false
cfClose.Parent = colorFrame
Instance.new("UICorner", cfClose).CornerRadius = UDim.new(0, 7)

cfClose.MouseButton1Click:Connect(function()
	colorFrame.Visible = false
	playToggleSound()
end)

for i, preset in ipairs(ThemePresets) do
	local col = (i - 1) % 3
	local rowIdx = math.floor((i - 1) / 3)

	local swatch = Instance.new("TextButton")
	swatch.Size = UDim2.fromOffset(54, 26)
	swatch.Position = UDim2.fromOffset(12 + col * 58, 36 + rowIdx * 30)
	swatch.BackgroundColor3 = preset.Accent
	swatch.BackgroundTransparency = preset.Rainbow and 0.8 or 0.85
	swatch.Text = ""
	swatch.AutoButtonColor = false
	swatch.Parent = colorFrame
	Instance.new("UICorner", swatch).CornerRadius = UDim.new(0, 8)
	local sStroke = Instance.new("UIStroke", swatch)
	sStroke.Color = preset.Accent
	sStroke.Thickness = 1
	sStroke.Transparency = 0.5

	local swatchGrad = Instance.new("UIGradient", swatch)
	swatchGrad.Rotation = 25
	swatchGrad.Color = preset.Rainbow and RAINBOW_SEQ or ColorSequence.new(preset.Accent, preset.Accent)
	if preset.Rainbow then
		trackRainbow(swatchGrad)
	end

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(8, 8)
	dot.Position = UDim2.fromOffset(7, 9)
	dot.BackgroundColor3 = preset.Accent
	dot.BorderSizePixel = 0
	dot.Parent = swatch
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
	local dotGrad = Instance.new("UIGradient", dot)
	dotGrad.Color = preset.Rainbow and RAINBOW_SEQ or ColorSequence.new(preset.Accent, preset.Accent2)
	if preset.Rainbow then
		trackRainbow(dotGrad)
	end

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -24, 1, 0)
	nameLbl.Position = UDim2.fromOffset(20, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = preset.Name
	nameLbl.TextColor3 = Color3.fromRGB(206, 214, 232)
	nameLbl.Font = Enum.Font.GothamMedium
	nameLbl.TextSize = 9
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = swatch

	swatch.MouseButton1Click:Connect(function()
		applyThemeColors(preset.Accent, preset.Accent2, preset.Rainbow)
		playToggleSound()
		showNotify("主题已切换: " .. preset.Name,
			preset.Rainbow and Color3.fromHSV((os.clock() * 0.4) % 1, 0.8, 1) or preset.Accent)
	end)
end

local rgbValues = { 0, 229, 255 }
local rgbLabels = { "R", "G", "B" }

local function updateCustomFromRGB()
	local c = Color3.fromRGB(rgbValues[1], rgbValues[2], rgbValues[3])
	applyThemeColors(c, c:Lerp(Color3.new(1, 1, 1), 0.35))
end

for i = 1, 3 do
	local rowY = 136 + (i - 1) * 30
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(14, 20)
	lbl.Position = UDim2.fromOffset(12, rowY)
	lbl.BackgroundTransparency = 1
	lbl.Text = rgbLabels[i]
	lbl.TextColor3 = Color3.fromRGB(160, 172, 196)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 10
	lbl.Parent = colorFrame

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.fromOffset(112, 6)
	barBg.Position = UDim2.fromOffset(30, rowY + 7)
	barBg.BackgroundColor3 = Color3.fromRGB(30, 36, 52)
	barBg.BorderSizePixel = 0
	barBg.Parent = colorFrame
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(rgbValues[i] / 255, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local fillGrad = Instance.new("UIGradient", fill)
	fillGrad.Color = accentSeq(CurrentTheme)
	trackRainbow(fillGrad)

	registerThemeUpdater(function(t)
		fillGrad.Color = accentSeq(t)
	end)

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.fromOffset(26, 20)
	valLbl.Position = UDim2.fromOffset(150, rowY)
	valLbl.BackgroundTransparency = 1
	valLbl.Text = tostring(rgbValues[i])
	valLbl.TextColor3 = Color3.fromRGB(196, 204, 224)
	valLbl.Font = Enum.Font.Gotham
	valLbl.TextSize = 9
	valLbl.Parent = colorFrame

	local hit = Instance.new("TextButton")
	hit.Size = UDim2.new(1, 0, 1, 12)
	hit.Position = UDim2.fromOffset(0, -3)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Parent = barBg

	local draggingBar = false
	local function setX(screenX)
		local rel = math.clamp((screenX - barBg.AbsolutePosition.X) / math.max(barBg.AbsoluteSize.X, 1), 0, 1)
		local v = math.floor(rel * 255 + 0.5)
		rgbValues[i] = v
		fill.Size = UDim2.new(rel, 0, 1, 0)
		valLbl.Text = tostring(v)
		updateCustomFromRGB()
	end

	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingBar = true
			setX(input.Position.X)
		end
	end)
	conn(UserInputService.InputChanged:Connect(function(input)
		if draggingBar and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setX(input.Position.X)
		end
	end))
	conn(UserInputService.InputEnded:Connect(function(input)
		if draggingBar and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			draggingBar = false
		end
	end))
end

local resetColorBtn = Instance.new("TextButton")
resetColorBtn.Size = UDim2.new(1, -24, 0, 24)
resetColorBtn.Position = UDim2.fromOffset(12, 234)
resetColorBtn.BackgroundColor3 = Color3.fromRGB(36, 44, 66)
resetColorBtn.BackgroundTransparency = 0.2
resetColorBtn.Text = "恢复默认霓虹青"
resetColorBtn.TextColor3 = Color3.fromRGB(214, 224, 244)
resetColorBtn.Font = Enum.Font.GothamBold
resetColorBtn.TextSize = 9
resetColorBtn.AutoButtonColor = false
resetColorBtn.Parent = colorFrame
Instance.new("UICorner", resetColorBtn).CornerRadius = UDim.new(0, 8)

resetColorBtn.MouseButton1Click:Connect(function()
	applyThemeColors(Color3.fromRGB(0, 229, 255), Color3.fromRGB(140, 96, 255))
	playToggleSound()
end)

-- ================= 状态同步 =================
local lastFooterCount = -1
updateFooter = function()
	local n = 0
	if boneEnabled then n = n + 1 end
	if box2DEnabled then n = n + 1 end
	if nameEnabled then n = n + 1 end
	if highlightEnabled then n = n + 1 end
	if healthEnabled then n = n + 1 end
	if lineEnabled then n = n + 1 end
	if distEnabled then n = n + 1 end
	if npcEnabled then n = n + 1 end
	if timeEnabled then n = n + 1 end
	if n == lastFooterCount then return end
	lastFooterCount = n
	progressLabel.Text = ("%d / 9"):format(n)
	TweenService:Create(progressFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(n / 9, 0, 1, 0),
	}):Play()
end
updateFooter()

-- 每秒同步一次开关数量（兜底：避免任何外部改动导致显示不同步）
task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if typeof(updateFooter) == "function" then
			updateFooter()
		end
	end
end)

-- 彩虹模式：渐变旋转 + 关键描边循环变色
task.spawn(function()
	local hue = 0
	local lastEspHue = -1
	while screenGui.Parent do
		local dt = task.wait(0.05)
		if CurrentTheme.Rainbow then
			hue = (hue + dt * 0.18) % 1
			for _, entry in ipairs(rainbowGradients) do
				local g = entry.grad
				if g and g.Parent then
					g.Rotation = (g.Rotation + dt * 140) % 360
				end
			end
			local c = Color3.fromHSV(hue, 0.82, 1)
			panelStroke.Color = c
			splashStroke.Color = c
			timeStroke.Color = c
			timeGlow.BackgroundColor3 = c
			listFrame.ScrollBarImageColor3 = c
			progressLabel.TextColor3 = c

			-- 彩虹主题：透视统一用彩虹色缓慢循环（队友略亮）
			local diff = math.abs(hue - lastEspHue)
			if lastEspHue < 0 or diff > 0.02 then
				lastEspHue = hue
				local base = Color3.fromHSV(hue, 0.82, 1)
				ESP_PALETTE.Ally = base:Lerp(Color3.new(1, 1, 1), 0.35)
				ESP_PALETTE.Enemy = base
				ESP_PALETTE.NPC = base:Lerp(Color3.new(1, 1, 1), 0.2)
				if typeof(refreshAllEspColors) == "function" then
					refreshAllEspColors()
				end
			end
		else
			lastEspHue = -1
		end
	end
end)

allOffBtn.MouseButton1Click:Connect(function()
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
	playCloseSound()
	showNotify("已全部关闭", Color3.fromRGB(255, 100, 110))
end)

themeBtn.MouseButton1Click:Connect(function()
	colorFrame.Visible = not colorFrame.Visible
	playToggleSound()
end)

-- ================= 悬浮球 =================
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(44, 44)
toggleUiBtn.Position = UDim2.new(1, -56, 0.5, -22)
toggleUiBtn.BackgroundColor3 = Color3.new(1, 1, 1)
toggleUiBtn.Text = "杂"
toggleUiBtn.TextColor3 = Color3.fromRGB(6, 8, 16)
toggleUiBtn.Font = Enum.Font.GothamBlack
toggleUiBtn.TextSize = 15
toggleUiBtn.AutoButtonColor = false
toggleUiBtn.ZIndex = 100
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(0, 14)

local tgGrad = Instance.new("UIGradient", toggleUiBtn)
tgGrad.Rotation = 45
tgGrad.Color = accentSeq(CurrentTheme)
trackRainbow(tgGrad)

local tgStroke = Instance.new("UIStroke", toggleUiBtn)
tgStroke.Color = Color3.new(1, 1, 1)
tgStroke.Thickness = 1.2
tgStroke.Transparency = 0.45

local tgShadow = Instance.new("UIStroke", toggleUiBtn)
tgShadow.Color = CurrentTheme.Accent2
tgShadow.Thickness = 3
tgShadow.Transparency = 0.8

local tgScale = Instance.new("UIScale", toggleUiBtn)

registerThemeUpdater(function(t)
	tgGrad.Color = accentSeq(t)
	tgShadow.Color = t.Accent2
end)

toggleUiBtn.MouseEnter:Connect(function()
	TweenService:Create(tgScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.1}):Play()
end)
toggleUiBtn.MouseLeave:Connect(function()
	TweenService:Create(tgScale, TweenInfo.new(0.15), {Scale = 1}):Play()
end)

local draggingToggle = false
local movedToggle = false
local dragStartToggle, startPosToggle

toggleUiBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingToggle = true
		movedToggle = false
		dragStartToggle = input.Position
		startPosToggle = toggleUiBtn.Position
	end
end)
toggleUiBtn.InputChanged:Connect(function(input)
	if draggingToggle and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStartToggle
		if delta.Magnitude > 4 then
			movedToggle = true
			toggleUiBtn.Position = UDim2.new(startPosToggle.X.Scale, startPosToggle.X.Offset + delta.X, startPosToggle.Y.Scale, startPosToggle.Y.Offset + delta.Y)
		end
	end
end)
toggleUiBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		draggingToggle = false
	end
end)
toggleUiBtn.MouseButton1Click:Connect(function()
	if movedToggle then
		movedToggle = false
		return
	end
	uiFrame.Visible = not uiFrame.Visible
	if not uiFrame.Visible then colorFrame.Visible = false end
	playPanelToggleSound(uiFrame.Visible)
	if uiFrame.Visible then
		uiFrame.BackgroundTransparency = 0.2
		TweenService:Create(uiFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0.04}):Play()
	end
end)

local function makeDraggable(frame, dragArea)
	local dragging, dragInput, dragStart, startPos
	conn(dragArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
		end
	end))
	conn(dragArea.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			dragInput = nil
		end
	end))
	conn(dragArea.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end))
	conn(UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
end

makeDraggable(uiFrame, titleBar)
makeDraggable(colorFrame, cfTitle)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	playMinimizeSound(minimized)
	if minimized then
		listFrame.Visible = false
		toolbar.Visible = false
		allOffBtn.Visible = false
		themeBtn.Visible = false
		switchUglyBtn.Visible = false
		switchLiteBtn.Visible = false
		colorFrame.Visible = false
		TweenService:Create(uiFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(PANEL_W, HEADER_H)}):Play()
		minBtn.Text = "+"
	else
		listFrame.Visible = true
		toolbar.Visible = true
		allOffBtn.Visible = true
		themeBtn.Visible = true
		switchUglyBtn.Visible = true
		switchLiteBtn.Visible = true
		TweenService:Create(uiFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(PANEL_W, PANEL_H)}):Play()
		minBtn.Text = "–"
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
	playCloseSound()
	colorFrame.Visible = false
	TweenService:Create(uiScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.85}):Play()
	TweenService:Create(uiFrame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
	TweenService:Create(panelStroke, TweenInfo.new(0.22), {Transparency = 1}):Play()
	TweenService:Create(toggleUiBtn, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
	TweenService:Create(toggleUiBtn, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
	TweenService:Create(tgStroke, TweenInfo.new(0.22), {Transparency = 1}):Play()
	TweenService:Create(tgShadow, TweenInfo.new(0.22), {Transparency = 1}):Play()
	TweenService:Create(timeFrame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
	TweenService:Create(timeStroke, TweenInfo.new(0.22), {Transparency = 1}):Play()
	TweenService:Create(timeLabel, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
	TweenService:Create(dateLabel, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
	task.delay(0.25, function()
		if rawget(_G, "ZAYU_SHOW_BEST") ~= nil then
			_G.ZAYU_SHOW_BEST = nil
		end
		screenGui:Destroy()
	end)
end)


-- ================= 最好版本 <-> 丑版 1.0 来回切 =================
local function zayuReadSrc(name)
	local v = rawget(_G, name)
	if type(v) == "string" and #v > 1 then return v end
	local ok, sv = pcall(function() return shared[name] end)
	if ok and type(sv) == "string" and #sv > 1 then return sv end
	return nil
end

local function zayuHideBest()
	for _, reset in ipairs(allSwitches) do reset() end
	pcall(disableAllFeatures)
	colorFrame.Visible = false
	playCloseSound()
	screenGui.Enabled = false
	pcall(function() popupGui.Enabled = false end)
end

local function zayuShowBest()
	screenGui.Enabled = true
	pcall(function() popupGui.Enabled = true end)
	updateFooter()
end

-- 丑版点“回到最好版本”时调这个：不重新执行，直接把最好版本显示回来
_G.ZAYU_SHOW_BEST = function()
	zayuShowBest()
end

local zayuSwitching = false
local function zayuSwitchTo(srcName, hookName, failText)
	if zayuSwitching then return end
	zayuSwitching = true

	-- 目标版本已经加载过了：隐藏自己，秒切过去
	local showOther = rawget(_G, hookName)
	if type(showOther) == "function" then
		zayuHideBest()
		local ok = pcall(showOther)
		if ok then
			zayuSwitching = false
			return
		end
		-- 旧的那份已经没了，清掉钩子重新加载
		_G[hookName] = nil
		zayuShowBest()
	end

	local loader = loadstring or load
	local src = loader and zayuReadSrc(srcName) or nil
	local chunk = src and loader(src)
	local ok = false
	if chunk then
		zayuHideBest()
		ok = pcall(chunk)
	end
	if not ok then
		zayuShowBest()
		showNotify(failText, Color3.fromRGB(255, 110, 110))
	end
	zayuSwitching = false
end

switchUglyBtn.MouseButton1Click:Connect(function()
	zayuSwitchTo("ZAYU_UGLY_SRC", "ZAYU_SHOW_UGLY", "1.0 版没加载出来，重开脚本试试")
end)

switchLiteBtn.MouseButton1Click:Connect(function()
	zayuSwitchTo("ZAYU_LITE_SRC", "ZAYU_SHOW_LITE", "减轻卡顿版没加载出来，重开脚本试试")
end)
-- 玩家透视逻辑
local BONE_LINKS = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"}, {"UpperTorso", "LeftUpperArm"},
	{"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"}, {"UpperTorso", "RightUpperArm"},
	{"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"}, {"LowerTorso", "LeftUpperLeg"},
	{"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"}, {"LowerTorso", "RightUpperLeg"},
	{"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"}, {"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"}
}

local function buildActiveLinks(character)
	local links = {}
	for _, link in ipairs(BONE_LINKS) do
		if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
			links[#links + 1] = link
		end
	end
	if #links == 0 then
		links = BONE_LINKS
	end
	return links
end

local function applyTogglesToEntry(entry)
	if entry.billboard then
		entry.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
	end
	if entry.nameLabel then entry.nameLabel.Visible = nameEnabled end
	if entry.infoLabel then entry.infoLabel.Visible = distEnabled end
	if entry.barBack then entry.barBack.Visible = healthEnabled end
	if entry.highlight then entry.highlight.Enabled = highlightEnabled end
	if not boneEnabled then
		for _, line in entry.bones do line.Visible = false end
	end
	if not lineEnabled and entry.pointer then entry.pointer.Visible = false end
	if not box2DEnabled and entry.box2DFrame then entry.box2DFrame.Visible = false end
end

-- ==== 透视渐变色：主题色 -> 浅白 -> 主题色，并且不停旋转 ====
local ESP_GRAD_WHITE = Color3.fromRGB(246, 249, 255)
local ESP_GRAD_SPEED = 120
local espGradList = {}

local function espGradSequence(base)
	local light = base:Lerp(ESP_GRAD_WHITE, 0.85)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, base),
		ColorSequenceKeypoint.new(0.5, light),
		ColorSequenceKeypoint.new(1, base),
	})
end

local function attachEspGrad(obj, base, offset)
	if not obj then return end
	local g = obj:FindFirstChild("ESPGradient")
	if not g then
		g = Instance.new("UIGradient")
		g.Name = "ESPGradient"
		g.Parent = obj
		local off = offset or ((#espGradList * 47) % 360)
		espGradList[#espGradList + 1] = { g = g, off = off }
	end
	g.Color = espGradSequence(base)
end

-- 统一上色：最好版本 = 白底 + 旋转渐变；丑版 = 纯色（ESPGradient 关闭）
local function paintEsp(obj, base, offset)
	if not obj then return end
	if ESP_GRADIENT then
		if obj:IsA("TextLabel") then
			obj.TextColor3 = Color3.new(1, 1, 1)
		elseif obj:IsA("UIStroke") then
			obj.Color = Color3.new(1, 1, 1)
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = Color3.new(1, 1, 1)
		end
		attachEspGrad(obj, base, offset)
	else
		if obj:IsA("TextLabel") then
			obj.TextColor3 = base
		elseif obj:IsA("UIStroke") then
			obj.Color = base
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = base
		end
	end
end

local function refreshEntryColor(entry, player)
	local newColor = colorFor(player)
	if entry.color == newColor then return end
	entry.color = newColor
	if entry.nameLabel then
		entry.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.nameLabel, newColor)
	end
	if entry.infoLabel then
		entry.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.infoLabel, newColor)
	end
	if entry.barFill then
		entry.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.barFill, newColor)
	end
	if entry.highlight then
		entry.highlight.FillColor = newColor
		entry.highlight.OutlineColor = newColor
	end
	if entry.pointer then
		entry.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.pointer, newColor)
	end
	if entry.box2DFrame then
		local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, newColor)
		end
	end
	for _, line in entry.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, newColor)
	end
end

clearBones = function(entry)
	for _, line in entry.bones do line:Destroy() end
	entry.bones = {}
	if entry.pointer then entry.pointer:Destroy() entry.pointer = nil end
	if entry.box2DFrame then entry.box2DFrame:Destroy() entry.box2DFrame = nil end
	if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
	if entry.billboard then entry.billboard:Destroy() entry.billboard = nil end
	if entry.healthConn then entry.healthConn:Disconnect() entry.healthConn = nil end
end

local function createTag(character: Model, player: Player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local head = character:FindFirstChild("Head")
		or character:FindFirstChild("HumanoidRootPart")
		or character:FindFirstChild("Torso")
	if not head then return end

	local activeLinks = buildActiveLinks(character)

	local color = colorFor(player)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TeamTag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = MAX_DISTANCE
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.Position = UDim2.new(0, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, color, 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, color, 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, color, 0)

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamHighlight"
	highlight.FillColor = color
	highlight.FillTransparency = 0.75
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character

	local pointer = Instance.new("Frame")
	pointer.Name = "AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, color, 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, color, 45)

	local entry = {
		character = character,
		head = head,
		billboard = billboard,
		nameLabel = nameLabel,
		infoLabel = infoLabel,
		barBack = barBack,
		barFill = barFill,
		highlight = highlight,
		bones = {},
		links = activeLinks,
		pointer = pointer,
		box2DFrame = box2DFrame,
		color = color,
	}
	tracked[player] = entry

	local function updateHealth()
		local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	entry.healthConn = humanoid.HealthChanged:Connect(updateHealth)

	applyTogglesToEntry(entry)

	if #activeLinks == 0 then
		task.delay(0.5, function()
			if tracked[player] ~= entry then return end
			if not character.Parent then return end
			local newLinks = {}
			for _, link in ipairs(BONE_LINKS) do
				if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
					newLinks[#newLinks + 1] = link
				end
			end
			if #newLinks > 0 then
				entry.links = newLinks
				for _, line in entry.bones do line:Destroy() end
				entry.bones = {}
				entry.boneParts = nil
			end
		end)
	end
end

local function ensureBones(entry)
	local links = entry.links or BONE_LINKS
	while #entry.bones < #links do
		local line = Instance.new("Frame")
		line.Name = "BoneLine"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = LINE_TRANSPARENCY
		line.BorderSizePixel = 0
		line.ZIndex = 10
		line.Visible = false
		line.Parent = screenGui
		paintEsp(line, entry.color)
		entry.bones[#entry.bones + 1] = line
	end
	while #entry.bones > #links do
		local line = table.remove(entry.bones)
		if line then line:Destroy() end
	end
end

local function updatePointer(entry)
	local head = entry.head or entry.anchor
	if not head or not head.Parent then
		head = entry.character:FindFirstChild("Head")
			or entry.character:FindFirstChild("HumanoidRootPart")
		entry.head = head
	end
	if not head or not entry.pointer then return end

	local pos, onScreen = Camera:WorldToViewportPoint(head.Position)
	if not onScreen or pos.Z <= 0 then
		entry.pointer.Visible = false
		return
	end

	local vp = Camera.ViewportSize
	local tip = Vector2.new(vp.X / 2, ORB_RADIUS)
	local target = Vector2.new(pos.X, pos.Y)
	local delta = target - tip
	local len = delta.Magnitude
	if len < 1 then
		entry.pointer.Visible = false
		return
	end
	entry.pointer.Visible = true
	entry.pointer.Position = UDim2.fromOffset((tip.X + target.X) / 2, (tip.Y + target.Y) / 2)
	entry.pointer.Size = UDim2.fromOffset(len, LINE_THICKNESS)
	entry.pointer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
end

local function getCachedBoneParts(entry)
	local char = entry.character
	local links = entry.links or BONE_LINKS
	local cached = entry.boneParts
	local refresh = not cached or #cached ~= #links

	if not refresh then
		for i = 1, #links do
			local pair = cached[i]
			local link = links[i]
			if not pair
				or (pair[1] and pair[1].Parent ~= char)
				or (pair[2] and pair[2].Parent ~= char)
				or (not pair[1] and char:FindFirstChild(link[1]))
				or (not pair[2] and char:FindFirstChild(link[2])) then
				refresh = true
				break
			end
		end
	end

	if refresh then
		cached = table.create(#links)
		for i, link in ipairs(links) do
			cached[i] = {
				char:FindFirstChild(link[1]),
				char:FindFirstChild(link[2]),
			}
		end
		entry.boneParts = cached
	end
	return cached
end

local function updateBones(entry)
	local char = entry.character
	local centerPart = char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Head")
		or char:FindFirstChild("Torso")
		or char.PrimaryPart
	if not centerPart then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local pos = Camera:WorldToViewportPoint(centerPart.Position)
	if pos.Z <= 0 then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local vp = Camera.ViewportSize
	local margin = 200
	if pos.X < -margin or pos.X > vp.X + margin or pos.Y < -margin or pos.Y > vp.Y + margin then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local cachedParts = getCachedBoneParts(entry)
	for i, line in entry.bones do
		local pair = cachedParts[i]
		local a = pair and pair[1]
		local b = pair and pair[2]
		if a and b then
			local pa, onA = Camera:WorldToViewportPoint(a.Position)
			local pb, onB = Camera:WorldToViewportPoint(b.Position)
			if onA and onB then
				line.Visible = true
				local va = Vector2.new(pa.X, pa.Y)
				local vb = Vector2.new(pb.X, pb.Y)
				line.Position = UDim2.fromOffset((va.X + vb.X) / 2, (va.Y + vb.Y) / 2)
				line.Size = UDim2.fromOffset((va - vb).Magnitude, LINE_THICKNESS)
				line.Rotation = math.deg(math.atan2(vb.Y - va.Y, vb.X - va.X))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

local function updateBox2D(entry)
	local char = entry.character
	if not char or not entry.box2DFrame then return end

	local cframe, size = char:GetBoundingBox()
	local localCorners = {
		Vector3.new(size.X/2, size.Y/2, size.Z/2),
		Vector3.new(size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, -size.Z/2),
	}

	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	local visible = false

	for _, localPos in localCorners do
		local worldPos = cframe:PointToWorldSpace(localPos)
		local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
		if onScreen and screenPos.Z > 0 then
			visible = true
			if screenPos.X < minX then minX = screenPos.X end
			if screenPos.X > maxX then maxX = screenPos.X end
			if screenPos.Y < minY then minY = screenPos.Y end
			if screenPos.Y > maxY then maxY = screenPos.Y end
		end
	end

	if visible and maxX > minX and maxY > minY then
		entry.box2DFrame.Visible = true
		entry.box2DFrame.Position = UDim2.fromOffset(minX, minY)
		entry.box2DFrame.Size = UDim2.fromOffset(maxX - minX, maxY - minY)
	else
		entry.box2DFrame.Visible = false
	end
end

applyToggles = function()
	for _, entry in pairs(tracked) do
		applyTogglesToEntry(entry)
	end
	refreshNpcAll()
end

local function onTeamChanged(player)
	if player == LocalPlayer then
		for p, entry in pairs(tracked) do
			refreshEntryColor(entry, p)
		end
	else
		local entry = tracked[player]
		if entry then refreshEntryColor(entry, player) end
	end
end

local function bindTeamSignals(player)
	conn(player:GetPropertyChangedSignal("Team"):Connect(function()
		onTeamChanged(player)
	end))
	conn(player:GetPropertyChangedSignal("Neutral"):Connect(function()
		onTeamChanged(player)
	end))
end
bindTeamSignals(LocalPlayer)

-- NPC 透视逻辑
local NPC_CREATE_DIST = NPC_MAX_DISTANCE
local NPC_REMOVE_DIST = NPC_MAX_DISTANCE + 100
local NPC_CHECK_INTERVAL = 0.15
if ESP_LITE then NPC_CHECK_INTERVAL = 0.35 end
local MAX_HIGHLIGHTS = 30
if ESP_LITE then MAX_HIGHLIGHTS = 10 end
local activeHighlights = 0

local function findNpcAnchor(model)
	local anchor = model:FindFirstChild("Head")
		or model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
	if not anchor then
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") then
				anchor = child
				break
			end
		end
	end
	return anchor
end

destroyNpcVisuals = function(model)
	local rec = npcRecords[model]
	if not rec or not rec.visuals then return end
	for _, line in rec.bones do line:Destroy() end
	rec.bones = {}
	if rec.pointer then rec.pointer:Destroy() rec.pointer = nil end
	if rec.box2DFrame then rec.box2DFrame:Destroy() rec.box2DFrame = nil end
	if rec.highlight then rec.highlight:Destroy() rec.highlight = nil activeHighlights -= 1 end
	if rec.billboard then rec.billboard:Destroy() rec.billboard = nil end
	if rec.healthConn then rec.healthConn:Disconnect() rec.healthConn = nil end
	rec.nameLabel, rec.infoLabel, rec.barBack, rec.barFill = nil, nil, nil, nil
	rec.visuals = false
end

local function destroyNpcRecord(model)
	local rec = npcRecords[model]
	if not rec then return end
	destroyNpcVisuals(model)
	npcRecords[model] = nil
end

local function npcAnyFeatureOn()
	return npcEnabled and (nameEnabled or healthEnabled or distEnabled
		or boneEnabled or box2DEnabled or highlightEnabled or lineEnabled)
end

local function refreshNpcColor(rec)
	local c = npcColor()
	if rec.color == c then return end
	rec.color = c
	if rec.nameLabel then
		rec.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.nameLabel, c, 30)
	end
	if rec.infoLabel then
		rec.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.infoLabel, c, 60)
	end
	if rec.barFill then
		rec.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.barFill, c, 0)
	end
	if rec.pointer then
		rec.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.pointer, c, 90)
	end
	if rec.box2DFrame then
		local stroke = rec.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, c, 45)
		end
	end
	if rec.highlight then
		rec.highlight.FillColor = c
		rec.highlight.OutlineColor = c
	end
	for _, line in rec.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, c)
	end
end

local function applyNpcStaticStates(rec)
	if rec.billboard then
		rec.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
		rec.nameLabel.Visible = nameEnabled
		rec.infoLabel.Visible = distEnabled
		rec.barBack.Visible = healthEnabled
	end
	if not highlightEnabled and rec.highlight then
		rec.highlight:Destroy()
		rec.highlight = nil
		activeHighlights -= 1
	end
	if highlightEnabled and rec.visuals and not rec.highlight and activeHighlights < MAX_HIGHLIGHTS then
		local highlight = Instance.new("Highlight")
		highlight.Name = "NPC_ESP_Highlight"
		highlight.FillColor = npcColor()
		highlight.FillTransparency = 0.75
		highlight.OutlineColor = npcColor()
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = rec.character
		highlight.Parent = rec.character
		rec.highlight = highlight
		activeHighlights += 1
	end
	if not boneEnabled then
		for _, line in rec.bones do line.Visible = false end
	end
	if not lineEnabled and rec.pointer then rec.pointer.Visible = false end
	if not box2DEnabled and rec.box2DFrame then rec.box2DFrame.Visible = false end
end

local function createNpcVisuals(model, rec, anchor)
	if rec.visuals then return end

	local hum = rec.hum

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NPC_ESP_Tag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = NPC_REMOVE_DIST
	billboard.AlwaysOnTop = true
	billboard.Adornee = anchor
	billboard.Parent = anchor

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = model.Name
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, npcColor(), 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, npcColor(), 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, npcColor(), 0)

	local pointer = Instance.new("Frame")
	pointer.Name = "NPC_AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, npcColor(), 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "NPC_Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, npcColor(), 45)

	rec.character = model
	rec.anchor = anchor
	rec.head = model:FindFirstChild("Head") or anchor
	rec.billboard = billboard
	rec.nameLabel = nameLabel
	rec.infoLabel = infoLabel
	rec.barBack = barBack
	rec.barFill = barFill
	rec.pointer = pointer
	rec.box2DFrame = box2DFrame
	rec.bones = {}
	rec.links = buildActiveLinks(model)
	rec.color = npcColor()
	rec.visuals = true

	local function updateHealth()
		local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	rec.healthConn = hum.HealthChanged:Connect(updateHealth)

	applyNpcStaticStates(rec)
end

local function tryRegisterNpc(model, hum)
	if not model or not model:IsA("Model") or not model.Parent then return end
	if not hum or not hum.Parent then return end
	if npcRecords[model] then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return end
	end
	npcRecords[model] = { hum = hum, bones = {}, anchor = findNpcAnchor(model) }
end

local function npcVisibilityPass()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local createSq = NPC_CREATE_DIST * NPC_CREATE_DIST
	local removeSq = NPC_REMOVE_DIST * NPC_REMOVE_DIST
	local anyFeatureOn = npcAnyFeatureOn()

	for model, rec in pairs(npcRecords) do
		local hum = rec.hum
		if not model.Parent or not hum.Parent then
			destroyNpcRecord(model)
		else
			if not rec.anchor or not rec.anchor.Parent then
				rec.anchor = findNpcAnchor(model)
			end
			local anchor = rec.anchor
			if not anchor then
				destroyNpcVisuals(model)
			else
				local d = anchor.Position - camPos
				local distSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
				if rec.visuals then
					if not anyFeatureOn or distSq > removeSq then
						destroyNpcVisuals(model)
					end
				elseif anyFeatureOn and distSq <= createSq then
					createNpcVisuals(model, rec, anchor)
				end
			end
		end
	end
end

refreshNpcAll = function()
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
			applyNpcStaticStates(rec)
		end
	end
	npcVisibilityPass()
end

refreshAllEspColors = function()
	for p, entry in pairs(tracked) do
		refreshEntryColor(entry, p)
	end
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
		end
	end
end
applyNpcToggle = refreshNpcAll

task.spawn(function()
	local list = workspace:GetDescendants()
	for i = 1, #list do
		local obj = list[i]
		if obj:IsA("Humanoid") then
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
end)

conn(workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("Humanoid") then
		task.defer(function()
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end)
	elseif obj:IsA("Model") then
		task.defer(function()
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum then
				tryRegisterNpc(obj, hum)
			end
		end)
	end
end))

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		local cr = workspace:FindFirstChild("CurrentRooms")
		if cr then
			for _, room in ipairs(cr:GetChildren()) do
				for _, obj in ipairs(room:GetChildren()) do
					if obj:IsA("Model") then
						local hum = obj:FindFirstChildOfClass("Humanoid")
						if hum then
							tryRegisterNpc(obj, hum)
						end
					end
				end
			end
		end
	end
end)

local npcCheckAccum = 0
conn(RunService.Heartbeat:Connect(function(dt)
	npcCheckAccum += dt
	if npcCheckAccum < NPC_CHECK_INTERVAL then return end
	npcCheckAccum = 0
	npcVisibilityPass()
end))

-- 统一渲染
local liteFrameAccum = 0
conn(RunService.RenderStepped:Connect(function(dt)
	if not (distEnabled or boneEnabled or lineEnabled or box2DEnabled) then
		return
	end
	if ESP_LITE then
		-- 减轻卡顿版：渲染降到约 20 帧/秒，手机不再每帧硬算
		liteFrameAccum = liteFrameAccum + (dt or 0.016)
		if liteFrameAccum < 0.05 then return end
		liteFrameAccum = 0
	end

	local cam = workspace.CurrentCamera
	if not cam then return end
	Camera = cam

	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for player, entry in pairs(tracked) do
		if not entry.character.Parent then
			clearBones(entry)
			tracked[player] = nil
		else
			if distEnabled then
				local targetPart = entry.character.PrimaryPart or entry.character:FindFirstChild("HumanoidRootPart")
				if myHRP and targetPart then
					local text = tostring(math.floor((targetPart.Position - myHRP.Position).Magnitude)) .. "m"
					if entry.infoLabel.Text ~= text then
						entry.infoLabel.Text = text
					end
				end
			end

			if boneEnabled then
				ensureBones(entry)
				updateBones(entry)
			end
			if lineEnabled then
				updatePointer(entry)
			end
			if box2DEnabled then
				updateBox2D(entry)
			end
		end
	end

	for _, rec in pairs(npcRecords) do
		if rec.visuals and rec.character.Parent then
			if distEnabled and myHRP and rec.anchor then
				local text = tostring(math.floor((rec.anchor.Position - myHRP.Position).Magnitude)) .. "m"
				if rec.infoLabel.Text ~= text then
					rec.infoLabel.Text = text
				end
			end
			if boneEnabled then
				ensureBones(rec)
				updateBones(rec)
			end
			if lineEnabled then
				updatePointer(rec)
			end
			if box2DEnabled then
				updateBox2D(rec)
			end
		end
	end
end))

-- 玩家加载
local function onCharacterAdded(player: Player, character: Model)
	if player == LocalPlayer then return end
	task.defer(function()
		character:WaitForChild("Head", 5)
		if tracked[player] then
			clearBones(tracked[player])
			tracked[player] = nil
		end
		createTag(character, player)
		if not tracked[player] then
			task.delay(1, function()
				if not tracked[player] and character.Parent then
					createTag(character, player)
				end
			end)
		end
	end)
end

local function onPlayerAdded(player: Player)
	bindTeamSignals(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
conn(Players.PlayerAdded:Connect(onPlayerAdded))

-- 每秒兜底刷新：保证每个玩家都有透视（有人刚复活 / 加载慢 / 标签丢了，1 秒内自动补上）
task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if screenGui.Enabled then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local char = plr.Character
					if char and char.Parent then
						local entry = tracked[plr]
						local needFix = false
						if not entry then
							needFix = true
						elseif entry.character ~= char then
							needFix = true
						elseif not entry.billboard or not entry.billboard.Parent then
							needFix = true
						end
						if needFix then
							if char:FindFirstChildOfClass("Humanoid") and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) then
								if entry then
									clearBones(entry)
									tracked[plr] = nil
								end
								local ok, err = pcall(createTag, char, plr)
								if not ok then
									warn("[杂鱼透视] createTag 失败: " .. tostring(err))
								end
							end
						end
						local e2 = tracked[plr]
						if e2 then
							refreshEntryColor(e2, plr)
						end
					end
				end
			end
		end
	end
end)

-- 透视渐变一直旋转：浅白高光在透视线上来回扫
task.spawn(function()
	local angle = 0
	while screenGui.Parent do
		local dt = task.wait(1 / 24)
		if ESP_GRADIENT and screenGui.Enabled then
			angle = (angle + dt * ESP_GRAD_SPEED) % 360
			local i = 1
			while i <= #espGradList do
				local item = espGradList[i]
				local g = item.g
				if g and g.Parent then
					g.Rotation = (angle + item.off) % 360
					i = i + 1
				else
					table.remove(espGradList, i)
				end
			end
		end
	end
end)

conn(Players.PlayerRemoving:Connect(function(player)
	local entry = tracked[player]
	if entry then
		clearBones(entry)
		tracked[player] = nil
	end
end))

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))

-- ================= 内嵌 ZAYU_UGLY_SRC =================
ZAYU_UGLY_SRC = [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- 透视颜色：朴素的绿 / 红 / 黄，不渐变
local ALLY_COLOR = Color3.fromRGB(0, 255, 0)
local ENEMY_COLOR = Color3.fromRGB(255, 0, 0)
local NPC_COLOR = Color3.fromRGB(255, 255, 0)
local MAX_DISTANCE = 100000
local NPC_MAX_DISTANCE = 500
local ORB_RADIUS = 9
local LINE_THICKNESS = 1
local LINE_TRANSPARENCY = 0.5

local boneEnabled = false
local box2DEnabled = false
local nameEnabled = false
local highlightEnabled = false
local healthEnabled = false
local lineEnabled = false
local distEnabled = false
local npcEnabled = false
local timeEnabled = false

local ESP_PALETTE = {
	Ally = ALLY_COLOR,
	Enemy = ENEMY_COLOR,
	NPC = NPC_COLOR,
}

local ESP_GRADIENT = false
local ESP_LITE = false

local function isAlly(player)
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local function colorFor(player)
	return isAlly(player) and ESP_PALETTE.Ally or ESP_PALETTE.Enemy
end

local function npcColor()
	return ESP_PALETTE.NPC
end

local applyToggles
local applyNpcToggle
local refreshNpcAll
local updateFooter
local tracked = {}
local npcRecords = {}
local clearBones
local destroyNpcVisuals
local antennaOrb
local timeFrame
local refreshAllEspColors
local disableAllFeatures

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP_Ugly"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local connections = {}
local function conn(c)
	connections[#connections + 1] = c
	return c
end

-- ================= 1.0 版 UI：只有一个黑色，干净、简单 =================
local BG_COLOR = Color3.fromRGB(8, 8, 8)
local LINE_COLOR = Color3.fromRGB(54, 54, 54)
local FG_COLOR = Color3.fromRGB(240, 240, 240)
local DIM_COLOR = Color3.fromRGB(125, 125, 125)
local ACCENT = Color3.fromRGB(255, 235, 60) -- 甜甜的亮黄色高亮

local PANEL_W = 206
local HEADER_H = 36
local ROW_H = 27
local BTN_H = 26
local PANEL_H = 214

local uiFrame = Instance.new("Frame")
uiFrame.Name = "LegacyPanel"
uiFrame.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
uiFrame.Position = UDim2.new(0, 8, 0, 8)
uiFrame.BackgroundColor3 = BG_COLOR
uiFrame.BorderSizePixel = 1
uiFrame.BorderColor3 = LINE_COLOR
uiFrame.Parent = screenGui

-- 顶栏（可拖动）
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, HEADER_H)
header.BackgroundTransparency = 1
header.BorderSizePixel = 0
header.Parent = uiFrame

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -86, 0, HEADER_H)
title.Position = UDim2.fromOffset(14, 0)
title.BackgroundTransparency = 1
title.Text = "ZAKO 1.0"
title.TextColor3 = ACCENT
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(26, HEADER_H)
minBtn.Position = UDim2.new(1, -58, 0, 0)
minBtn.BackgroundTransparency = 1
minBtn.BorderSizePixel = 0
minBtn.Text = "–"
minBtn.TextColor3 = DIM_COLOR
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.AutoButtonColor = false
minBtn.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(30, HEADER_H)
closeBtn.Position = UDim2.new(1, -32, 0, 0)
closeBtn.BackgroundTransparency = 1
closeBtn.BorderSizePixel = 0
closeBtn.Text = "×"
closeBtn.TextColor3 = DIM_COLOR
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 15
closeBtn.AutoButtonColor = false
closeBtn.Parent = header

local function makeDivider(parent, y)
	local d = Instance.new("Frame")
	d.Size = UDim2.new(1, -28, 0, 1)
	d.Position = UDim2.fromOffset(14, y)
	d.BackgroundColor3 = LINE_COLOR
	d.BorderSizePixel = 0
	d.Parent = parent
	return d
end

local topDivider = makeDivider(uiFrame, HEADER_H)

-- 折叠区（最小化时整块隐藏）
local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, 0, 1, -HEADER_H - 1)
body.Position = UDim2.fromOffset(0, HEADER_H + 1)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Parent = uiFrame

local allSwitches = {}
local rowY = 0

local function createRow(text, callback)
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, 0, 0, ROW_H)
	row.Position = UDim2.fromOffset(0, rowY)
	row.BackgroundColor3 = BG_COLOR
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Text = ""
	row.AutoButtonColor = false
	row.Parent = body
	rowY = rowY + ROW_H

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -64, 0, ROW_H)
	nameLbl.Position = UDim2.fromOffset(14, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = text
	nameLbl.TextColor3 = DIM_COLOR
	nameLbl.Font = Enum.Font.Gotham
	nameLbl.TextSize = 12
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = row

	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(10, 10)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.new(1, -24, 0.5, 0)
	box.BackgroundColor3 = BG_COLOR
	box.BorderSizePixel = 1
	box.BorderColor3 = LINE_COLOR
	box.Parent = row

	local state = false
	local function paint()
		if state then
			nameLbl.TextColor3 = ACCENT
			box.BackgroundColor3 = ACCENT
			box.BorderColor3 = ACCENT
		else
			nameLbl.TextColor3 = DIM_COLOR
			box.BackgroundColor3 = BG_COLOR
			box.BorderColor3 = LINE_COLOR
		end
	end

	allSwitches[#allSwitches + 1] = function()
		state = false
		paint()
	end

	row.MouseButton1Click:Connect(function()
		state = not state
		paint()
		callback(state)
		updateFooter()
	end)

	return row
end

createRow("骨骼透视", function(s) boneEnabled = s applyToggles() end)
createRow("2D 方框", function(s) box2DEnabled = s applyToggles() end)
createRow("名字显示", function(s) nameEnabled = s applyToggles() end)
createRow("距离显示", function(s) distEnabled = s applyToggles() end)

makeDivider(body, rowY)

local footer = Instance.new("TextLabel")
footer.Size = UDim2.new(1, -28, 0, 20)
footer.Position = UDim2.fromOffset(14, rowY + 4)
footer.BackgroundTransparency = 1
footer.Text = "已开 0 / 4"
footer.TextColor3 = DIM_COLOR
footer.Font = Enum.Font.Gotham
footer.TextSize = 10
footer.TextXAlignment = Enum.TextXAlignment.Left
footer.Parent = body

local BTN_W = 85
local allOffBtn = Instance.new("TextButton")
allOffBtn.Size = UDim2.fromOffset(BTN_W, BTN_H)
allOffBtn.Position = UDim2.fromOffset(14, PANEL_H - HEADER_H - 1 - 12 - BTN_H)
allOffBtn.BackgroundColor3 = BG_COLOR
allOffBtn.BorderSizePixel = 1
allOffBtn.BorderColor3 = LINE_COLOR
allOffBtn.Text = "全部关闭"
allOffBtn.TextColor3 = FG_COLOR
allOffBtn.Font = Enum.Font.Gotham
allOffBtn.TextSize = 10
allOffBtn.AutoButtonColor = false
allOffBtn.Parent = body

local bestBtn = Instance.new("TextButton")
bestBtn.Size = UDim2.fromOffset(BTN_W, BTN_H)
bestBtn.Position = UDim2.fromOffset(14 + BTN_W + 8, PANEL_H - HEADER_H - 1 - 12 - BTN_H)
bestBtn.BackgroundColor3 = BG_COLOR
bestBtn.BorderSizePixel = 1
bestBtn.BorderColor3 = LINE_COLOR
bestBtn.Text = "回到 ZAKO 12.0"
bestBtn.TextColor3 = FG_COLOR
bestBtn.Font = Enum.Font.Gotham
bestBtn.TextSize = 10
bestBtn.AutoButtonColor = false
bestBtn.Parent = body

-- 悬浮按钮：黑白方块
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(42, 42)
toggleUiBtn.Position = UDim2.new(1, -54, 0.5, -21)
toggleUiBtn.BackgroundColor3 = ACCENT
toggleUiBtn.BorderSizePixel = 1
toggleUiBtn.BorderColor3 = ACCENT
toggleUiBtn.Text = "1.0"
toggleUiBtn.TextColor3 = BG_COLOR
toggleUiBtn.Font = Enum.Font.GothamBold
toggleUiBtn.TextSize = 11
toggleUiBtn.AutoButtonColor = false
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(0, 12)

toggleUiBtn.MouseButton1Click:Connect(function()
	uiFrame.Visible = not uiFrame.Visible
end)

-- ================= 最好版本 <-> 1.0 版 切换 =================
local function zayuReadSrc(name)
	local v = rawget(_G, name)
	if type(v) == "string" and #v > 1 then return v end
	local ok, sv = pcall(function() return shared[name] end)
	if ok and type(sv) == "string" and #sv > 1 then return sv end
	return nil
end

local function zayuHideUgly()
	for _, reset in ipairs(allSwitches) do reset() end
	pcall(disableAllFeatures)
	screenGui.Enabled = false
end

local function zayuShowUgly()
	screenGui.Enabled = true
	pcall(updateFooter)
end

-- 最好版本点“1.0 版”时会调这个
_G.ZAYU_SHOW_UGLY = function()
	zayuShowUgly()
end

local zayuSwitching = false
local switchToBest
switchToBest = function()
	if zayuSwitching then return end
	zayuSwitching = true

	local showBest = rawget(_G, "ZAYU_SHOW_BEST")
	if type(showBest) == "function" then
		zayuHideUgly()
		local ok = pcall(showBest)
		if ok then
			zayuSwitching = false
			return
		end
		_G.ZAYU_SHOW_BEST = nil
		zayuShowUgly()
	end

	local loader = loadstring or load
	local src = loader and zayuReadSrc("ZAYU_BEST_SRC") or nil
	local chunk = src and loader(src)
	local ok = false
	if chunk then
		zayuHideUgly()
		ok = pcall(chunk)
	end
	if not ok then
		pcall(function()
			local webSrc = game:HttpGet("https://aka.doubaocdn.com/s/jT3gwcEKAO")
			local webChunk = (loadstring or load)(webSrc)
			if webChunk then
				webChunk()
				ok = true
			end
		end)
	end
	if ok then
		zayuSwitching = false
		return
	end
	zayuShowUgly()
	bestBtn.Text = "切不过去，重开脚本"
	zayuSwitching = false
end

bestBtn.MouseButton1Click:Connect(function()
	switchToBest()
end)

closeBtn.MouseButton1Click:Connect(function()
	if type(rawget(_G, "ZAYU_SHOW_BEST")) == "function" then
		-- 从最好版本切过来的：关掉 1.0 版就回到最好版本
		pcall(function() switchToBest() end)
		return
	end
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
	pcall(function() _G.ZAYU_SHOW_UGLY = nil end)
	screenGui:Destroy()
end)

allOffBtn.MouseButton1Click:Connect(function()
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	topDivider.Visible = not minimized
	uiFrame.Size = minimized and UDim2.fromOffset(PANEL_W, HEADER_H) or UDim2.fromOffset(PANEL_W, PANEL_H)
	minBtn.Text = minimized and "+" or "–"
end)

-- 拖动
local dragOn = false
local dragStart, startPos
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragOn = true
		dragStart = input.Position
		startPos = uiFrame.Position
	end
end)
header.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragOn = false
	end
end)
conn(UserInputService.InputChanged:Connect(function(input)
	if dragOn and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragStart
		uiFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end))

-- ================= 时钟（黑底白字，简单） =================
timeFrame = Instance.new("Frame")
timeFrame.Name = "ClockFrame"
timeFrame.AnchorPoint = Vector2.new(0.5, 0)
timeFrame.Size = UDim2.fromOffset(150, 30)
timeFrame.Position = UDim2.new(0.5, 0, 0, 8)
timeFrame.BackgroundColor3 = BG_COLOR
timeFrame.BorderSizePixel = 1
timeFrame.BorderColor3 = LINE_COLOR
timeFrame.Visible = false
timeFrame.Parent = screenGui

local timeLabel = Instance.new("TextLabel")
timeLabel.Size = UDim2.fromOffset(88, 28)
timeLabel.Position = UDim2.fromOffset(10, 1)
timeLabel.BackgroundTransparency = 1
timeLabel.Text = "00:00:00"
timeLabel.TextColor3 = FG_COLOR
timeLabel.Font = Enum.Font.Code
timeLabel.TextSize = 15
timeLabel.TextXAlignment = Enum.TextXAlignment.Left
timeLabel.Parent = timeFrame

local dateLabel = Instance.new("TextLabel")
dateLabel.Size = UDim2.fromOffset(48, 28)
dateLabel.Position = UDim2.fromOffset(98, 1)
dateLabel.BackgroundTransparency = 1
dateLabel.Text = "0000-00"
dateLabel.TextColor3 = DIM_COLOR
dateLabel.Font = Enum.Font.Code
dateLabel.TextSize = 9
dateLabel.TextXAlignment = Enum.TextXAlignment.Right
dateLabel.Parent = timeFrame

task.spawn(function()
	while screenGui.Parent do
		if timeEnabled then
			local now = os.date("*t")
			timeLabel.Text = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
			dateLabel.Text = string.format("%04d-%02d", now.year, now.month)
		end
		task.wait(0.5)
	end
end)

-- ================= 天线端点（白色小圆点） =================
antennaOrb = Instance.new("Frame")
antennaOrb.Name = "AntennaOrb"
antennaOrb.AnchorPoint = Vector2.new(0.5, 0.5)
antennaOrb.Position = UDim2.new(0.5, 0, 0, ORB_RADIUS)
antennaOrb.Size = UDim2.fromOffset(ORB_RADIUS * 2, ORB_RADIUS * 2)
antennaOrb.BackgroundColor3 = FG_COLOR
antennaOrb.BorderSizePixel = 0
antennaOrb.ZIndex = 51
antennaOrb.Visible = lineEnabled
antennaOrb.Parent = screenGui
Instance.new("UICorner", antennaOrb).CornerRadius = UDim.new(1, 0)

-- ================= 状态 & 关闭 =================
local lastCount = -1
updateFooter = function()
	local n = 0
	if boneEnabled then n = n + 1 end
	if box2DEnabled then n = n + 1 end
	if nameEnabled then n = n + 1 end
	if distEnabled then n = n + 1 end
	if n == lastCount then return end
	lastCount = n
	footer.Text = ("已开 %d / 4"):format(n)
	footer.TextColor3 = n > 0 and ACCENT or DIM_COLOR
end
updateFooter()

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if typeof(updateFooter) == "function" then
			updateFooter()
		end
	end
end)

disableAllFeatures = function()
	boneEnabled = false
	box2DEnabled = false
	nameEnabled = false
	highlightEnabled = false
	healthEnabled = false
	lineEnabled = false
	distEnabled = false
	npcEnabled = false
	timeEnabled = false

	if antennaOrb then antennaOrb.Visible = false end
	if timeFrame then timeFrame.Visible = false end

	for player, entry in pairs(tracked) do
		clearBones(entry)
		tracked[player] = nil
	end
	for model in pairs(npcRecords) do
		destroyNpcVisuals(model)
	end
	if typeof(updateFooter) == "function" then updateFooter() end
end

refreshAllEspColors = function()
	for p, entry in pairs(tracked) do
		if entry.character and entry.character.Parent then
			local c = colorFor(p)
			entry.color = c
			if entry.nameLabel then entry.nameLabel.TextColor3 = c end
			if entry.barFill then entry.barFill.BackgroundColor3 = c end
			if entry.pointer then entry.pointer.BackgroundColor3 = c end
			if entry.box2DFrame then
				local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
				if stroke then stroke.Color = c end
			end
			if entry.highlight then
				entry.highlight.FillColor = c
				entry.highlight.OutlineColor = c
			end
			for _, line in entry.bones do
				line.BackgroundColor3 = c
			end
		end
	end
end

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))-- 玩家透视逻辑
local BONE_LINKS = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"}, {"UpperTorso", "LeftUpperArm"},
	{"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"}, {"UpperTorso", "RightUpperArm"},
	{"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"}, {"LowerTorso", "LeftUpperLeg"},
	{"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"}, {"LowerTorso", "RightUpperLeg"},
	{"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"}, {"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"}
}

local function buildActiveLinks(character)
	local links = {}
	for _, link in ipairs(BONE_LINKS) do
		if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
			links[#links + 1] = link
		end
	end
	if #links == 0 then
		links = BONE_LINKS
	end
	return links
end

local function applyTogglesToEntry(entry)
	if entry.billboard then
		entry.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
	end
	if entry.nameLabel then entry.nameLabel.Visible = nameEnabled end
	if entry.infoLabel then entry.infoLabel.Visible = distEnabled end
	if entry.barBack then entry.barBack.Visible = healthEnabled end
	if entry.highlight then entry.highlight.Enabled = highlightEnabled end
	if not boneEnabled then
		for _, line in entry.bones do line.Visible = false end
	end
	if not lineEnabled and entry.pointer then entry.pointer.Visible = false end
	if not box2DEnabled and entry.box2DFrame then entry.box2DFrame.Visible = false end
end

-- ==== 透视渐变色：主题色 -> 浅白 -> 主题色，并且不停旋转 ====
local ESP_GRAD_WHITE = Color3.fromRGB(246, 249, 255)
local ESP_GRAD_SPEED = 120
local espGradList = {}

local function espGradSequence(base)
	local light = base:Lerp(ESP_GRAD_WHITE, 0.85)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, base),
		ColorSequenceKeypoint.new(0.5, light),
		ColorSequenceKeypoint.new(1, base),
	})
end

local function attachEspGrad(obj, base, offset)
	if not obj then return end
	local g = obj:FindFirstChild("ESPGradient")
	if not g then
		g = Instance.new("UIGradient")
		g.Name = "ESPGradient"
		g.Parent = obj
		local off = offset or ((#espGradList * 47) % 360)
		espGradList[#espGradList + 1] = { g = g, off = off }
	end
	g.Color = espGradSequence(base)
end

-- 统一上色：最好版本 = 白底 + 旋转渐变；丑版 = 纯色（ESPGradient 关闭）
local function paintEsp(obj, base, offset)
	if not obj then return end
	if ESP_GRADIENT then
		if obj:IsA("TextLabel") then
			obj.TextColor3 = Color3.new(1, 1, 1)
		elseif obj:IsA("UIStroke") then
			obj.Color = Color3.new(1, 1, 1)
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = Color3.new(1, 1, 1)
		end
		attachEspGrad(obj, base, offset)
	else
		if obj:IsA("TextLabel") then
			obj.TextColor3 = base
		elseif obj:IsA("UIStroke") then
			obj.Color = base
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = base
		end
	end
end

local function refreshEntryColor(entry, player)
	local newColor = colorFor(player)
	if entry.color == newColor then return end
	entry.color = newColor
	if entry.nameLabel then
		entry.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.nameLabel, newColor)
	end
	if entry.infoLabel then
		entry.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.infoLabel, newColor)
	end
	if entry.barFill then
		entry.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.barFill, newColor)
	end
	if entry.highlight then
		entry.highlight.FillColor = newColor
		entry.highlight.OutlineColor = newColor
	end
	if entry.pointer then
		entry.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.pointer, newColor)
	end
	if entry.box2DFrame then
		local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, newColor)
		end
	end
	for _, line in entry.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, newColor)
	end
end

clearBones = function(entry)
	for _, line in entry.bones do line:Destroy() end
	entry.bones = {}
	if entry.pointer then entry.pointer:Destroy() entry.pointer = nil end
	if entry.box2DFrame then entry.box2DFrame:Destroy() entry.box2DFrame = nil end
	if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
	if entry.billboard then entry.billboard:Destroy() entry.billboard = nil end
	if entry.healthConn then entry.healthConn:Disconnect() entry.healthConn = nil end
end

local function createTag(character: Model, player: Player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local head = character:FindFirstChild("Head")
		or character:FindFirstChild("HumanoidRootPart")
		or character:FindFirstChild("Torso")
	if not head then return end

	local activeLinks = buildActiveLinks(character)

	local color = colorFor(player)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TeamTag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = MAX_DISTANCE
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.Position = UDim2.new(0, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, color, 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, color, 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, color, 0)

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamHighlight"
	highlight.FillColor = color
	highlight.FillTransparency = 0.75
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character

	local pointer = Instance.new("Frame")
	pointer.Name = "AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, color, 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, color, 45)

	local entry = {
		character = character,
		head = head,
		billboard = billboard,
		nameLabel = nameLabel,
		infoLabel = infoLabel,
		barBack = barBack,
		barFill = barFill,
		highlight = highlight,
		bones = {},
		links = activeLinks,
		pointer = pointer,
		box2DFrame = box2DFrame,
		color = color,
	}
	tracked[player] = entry

	local function updateHealth()
		local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	entry.healthConn = humanoid.HealthChanged:Connect(updateHealth)

	applyTogglesToEntry(entry)

	if #activeLinks == 0 then
		task.delay(0.5, function()
			if tracked[player] ~= entry then return end
			if not character.Parent then return end
			local newLinks = {}
			for _, link in ipairs(BONE_LINKS) do
				if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
					newLinks[#newLinks + 1] = link
				end
			end
			if #newLinks > 0 then
				entry.links = newLinks
				for _, line in entry.bones do line:Destroy() end
				entry.bones = {}
				entry.boneParts = nil
			end
		end)
	end
end

local function ensureBones(entry)
	local links = entry.links or BONE_LINKS
	while #entry.bones < #links do
		local line = Instance.new("Frame")
		line.Name = "BoneLine"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = LINE_TRANSPARENCY
		line.BorderSizePixel = 0
		line.ZIndex = 10
		line.Visible = false
		line.Parent = screenGui
		paintEsp(line, entry.color)
		entry.bones[#entry.bones + 1] = line
	end
	while #entry.bones > #links do
		local line = table.remove(entry.bones)
		if line then line:Destroy() end
	end
end

local function updatePointer(entry)
	local head = entry.head or entry.anchor
	if not head or not head.Parent then
		head = entry.character:FindFirstChild("Head")
			or entry.character:FindFirstChild("HumanoidRootPart")
		entry.head = head
	end
	if not head or not entry.pointer then return end

	local pos, onScreen = Camera:WorldToViewportPoint(head.Position)
	if not onScreen or pos.Z <= 0 then
		entry.pointer.Visible = false
		return
	end

	local vp = Camera.ViewportSize
	local tip = Vector2.new(vp.X / 2, ORB_RADIUS)
	local target = Vector2.new(pos.X, pos.Y)
	local delta = target - tip
	local len = delta.Magnitude
	if len < 1 then
		entry.pointer.Visible = false
		return
	end
	entry.pointer.Visible = true
	entry.pointer.Position = UDim2.fromOffset((tip.X + target.X) / 2, (tip.Y + target.Y) / 2)
	entry.pointer.Size = UDim2.fromOffset(len, LINE_THICKNESS)
	entry.pointer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
end

local function getCachedBoneParts(entry)
	local char = entry.character
	local links = entry.links or BONE_LINKS
	local cached = entry.boneParts
	local refresh = not cached or #cached ~= #links

	if not refresh then
		for i = 1, #links do
			local pair = cached[i]
			local link = links[i]
			if not pair
				or (pair[1] and pair[1].Parent ~= char)
				or (pair[2] and pair[2].Parent ~= char)
				or (not pair[1] and char:FindFirstChild(link[1]))
				or (not pair[2] and char:FindFirstChild(link[2])) then
				refresh = true
				break
			end
		end
	end

	if refresh then
		cached = table.create(#links)
		for i, link in ipairs(links) do
			cached[i] = {
				char:FindFirstChild(link[1]),
				char:FindFirstChild(link[2]),
			}
		end
		entry.boneParts = cached
	end
	return cached
end

local function updateBones(entry)
	local char = entry.character
	local centerPart = char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Head")
		or char:FindFirstChild("Torso")
		or char.PrimaryPart
	if not centerPart then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local pos = Camera:WorldToViewportPoint(centerPart.Position)
	if pos.Z <= 0 then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local vp = Camera.ViewportSize
	local margin = 200
	if pos.X < -margin or pos.X > vp.X + margin or pos.Y < -margin or pos.Y > vp.Y + margin then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local cachedParts = getCachedBoneParts(entry)
	for i, line in entry.bones do
		local pair = cachedParts[i]
		local a = pair and pair[1]
		local b = pair and pair[2]
		if a and b then
			local pa, onA = Camera:WorldToViewportPoint(a.Position)
			local pb, onB = Camera:WorldToViewportPoint(b.Position)
			if onA and onB then
				line.Visible = true
				local va = Vector2.new(pa.X, pa.Y)
				local vb = Vector2.new(pb.X, pb.Y)
				line.Position = UDim2.fromOffset((va.X + vb.X) / 2, (va.Y + vb.Y) / 2)
				line.Size = UDim2.fromOffset((va - vb).Magnitude, LINE_THICKNESS)
				line.Rotation = math.deg(math.atan2(vb.Y - va.Y, vb.X - va.X))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

local function updateBox2D(entry)
	local char = entry.character
	if not char or not entry.box2DFrame then return end

	local cframe, size = char:GetBoundingBox()
	local localCorners = {
		Vector3.new(size.X/2, size.Y/2, size.Z/2),
		Vector3.new(size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, -size.Z/2),
	}

	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	local visible = false

	for _, localPos in localCorners do
		local worldPos = cframe:PointToWorldSpace(localPos)
		local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
		if onScreen and screenPos.Z > 0 then
			visible = true
			if screenPos.X < minX then minX = screenPos.X end
			if screenPos.X > maxX then maxX = screenPos.X end
			if screenPos.Y < minY then minY = screenPos.Y end
			if screenPos.Y > maxY then maxY = screenPos.Y end
		end
	end

	if visible and maxX > minX and maxY > minY then
		entry.box2DFrame.Visible = true
		entry.box2DFrame.Position = UDim2.fromOffset(minX, minY)
		entry.box2DFrame.Size = UDim2.fromOffset(maxX - minX, maxY - minY)
	else
		entry.box2DFrame.Visible = false
	end
end

applyToggles = function()
	for _, entry in pairs(tracked) do
		applyTogglesToEntry(entry)
	end
	refreshNpcAll()
end

local function onTeamChanged(player)
	if player == LocalPlayer then
		for p, entry in pairs(tracked) do
			refreshEntryColor(entry, p)
		end
	else
		local entry = tracked[player]
		if entry then refreshEntryColor(entry, player) end
	end
end

local function bindTeamSignals(player)
	conn(player:GetPropertyChangedSignal("Team"):Connect(function()
		onTeamChanged(player)
	end))
	conn(player:GetPropertyChangedSignal("Neutral"):Connect(function()
		onTeamChanged(player)
	end))
end
bindTeamSignals(LocalPlayer)

-- NPC 透视逻辑
local NPC_CREATE_DIST = NPC_MAX_DISTANCE
local NPC_REMOVE_DIST = NPC_MAX_DISTANCE + 100
local NPC_CHECK_INTERVAL = 0.15
if ESP_LITE then NPC_CHECK_INTERVAL = 0.35 end
local MAX_HIGHLIGHTS = 30
if ESP_LITE then MAX_HIGHLIGHTS = 10 end
local activeHighlights = 0

local function findNpcAnchor(model)
	local anchor = model:FindFirstChild("Head")
		or model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
	if not anchor then
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") then
				anchor = child
				break
			end
		end
	end
	return anchor
end

destroyNpcVisuals = function(model)
	local rec = npcRecords[model]
	if not rec or not rec.visuals then return end
	for _, line in rec.bones do line:Destroy() end
	rec.bones = {}
	if rec.pointer then rec.pointer:Destroy() rec.pointer = nil end
	if rec.box2DFrame then rec.box2DFrame:Destroy() rec.box2DFrame = nil end
	if rec.highlight then rec.highlight:Destroy() rec.highlight = nil activeHighlights -= 1 end
	if rec.billboard then rec.billboard:Destroy() rec.billboard = nil end
	if rec.healthConn then rec.healthConn:Disconnect() rec.healthConn = nil end
	rec.nameLabel, rec.infoLabel, rec.barBack, rec.barFill = nil, nil, nil, nil
	rec.visuals = false
end

local function destroyNpcRecord(model)
	local rec = npcRecords[model]
	if not rec then return end
	destroyNpcVisuals(model)
	npcRecords[model] = nil
end

local function npcAnyFeatureOn()
	return npcEnabled and (nameEnabled or healthEnabled or distEnabled
		or boneEnabled or box2DEnabled or highlightEnabled or lineEnabled)
end

local function refreshNpcColor(rec)
	local c = npcColor()
	if rec.color == c then return end
	rec.color = c
	if rec.nameLabel then
		rec.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.nameLabel, c, 30)
	end
	if rec.infoLabel then
		rec.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.infoLabel, c, 60)
	end
	if rec.barFill then
		rec.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.barFill, c, 0)
	end
	if rec.pointer then
		rec.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.pointer, c, 90)
	end
	if rec.box2DFrame then
		local stroke = rec.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, c, 45)
		end
	end
	if rec.highlight then
		rec.highlight.FillColor = c
		rec.highlight.OutlineColor = c
	end
	for _, line in rec.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, c)
	end
end

local function applyNpcStaticStates(rec)
	if rec.billboard then
		rec.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
		rec.nameLabel.Visible = nameEnabled
		rec.infoLabel.Visible = distEnabled
		rec.barBack.Visible = healthEnabled
	end
	if not highlightEnabled and rec.highlight then
		rec.highlight:Destroy()
		rec.highlight = nil
		activeHighlights -= 1
	end
	if highlightEnabled and rec.visuals and not rec.highlight and activeHighlights < MAX_HIGHLIGHTS then
		local highlight = Instance.new("Highlight")
		highlight.Name = "NPC_ESP_Highlight"
		highlight.FillColor = npcColor()
		highlight.FillTransparency = 0.75
		highlight.OutlineColor = npcColor()
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = rec.character
		highlight.Parent = rec.character
		rec.highlight = highlight
		activeHighlights += 1
	end
	if not boneEnabled then
		for _, line in rec.bones do line.Visible = false end
	end
	if not lineEnabled and rec.pointer then rec.pointer.Visible = false end
	if not box2DEnabled and rec.box2DFrame then rec.box2DFrame.Visible = false end
end

local function createNpcVisuals(model, rec, anchor)
	if rec.visuals then return end

	local hum = rec.hum

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NPC_ESP_Tag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = NPC_REMOVE_DIST
	billboard.AlwaysOnTop = true
	billboard.Adornee = anchor
	billboard.Parent = anchor

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = model.Name
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, npcColor(), 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, npcColor(), 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, npcColor(), 0)

	local pointer = Instance.new("Frame")
	pointer.Name = "NPC_AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, npcColor(), 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "NPC_Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, npcColor(), 45)

	rec.character = model
	rec.anchor = anchor
	rec.head = model:FindFirstChild("Head") or anchor
	rec.billboard = billboard
	rec.nameLabel = nameLabel
	rec.infoLabel = infoLabel
	rec.barBack = barBack
	rec.barFill = barFill
	rec.pointer = pointer
	rec.box2DFrame = box2DFrame
	rec.bones = {}
	rec.links = buildActiveLinks(model)
	rec.color = npcColor()
	rec.visuals = true

	local function updateHealth()
		local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	rec.healthConn = hum.HealthChanged:Connect(updateHealth)

	applyNpcStaticStates(rec)
end

local function tryRegisterNpc(model, hum)
	if not model or not model:IsA("Model") or not model.Parent then return end
	if not hum or not hum.Parent then return end
	if npcRecords[model] then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return end
	end
	npcRecords[model] = { hum = hum, bones = {}, anchor = findNpcAnchor(model) }
end

local function npcVisibilityPass()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local createSq = NPC_CREATE_DIST * NPC_CREATE_DIST
	local removeSq = NPC_REMOVE_DIST * NPC_REMOVE_DIST
	local anyFeatureOn = npcAnyFeatureOn()

	for model, rec in pairs(npcRecords) do
		local hum = rec.hum
		if not model.Parent or not hum.Parent then
			destroyNpcRecord(model)
		else
			if not rec.anchor or not rec.anchor.Parent then
				rec.anchor = findNpcAnchor(model)
			end
			local anchor = rec.anchor
			if not anchor then
				destroyNpcVisuals(model)
			else
				local d = anchor.Position - camPos
				local distSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
				if rec.visuals then
					if not anyFeatureOn or distSq > removeSq then
						destroyNpcVisuals(model)
					end
				elseif anyFeatureOn and distSq <= createSq then
					createNpcVisuals(model, rec, anchor)
				end
			end
		end
	end
end

refreshNpcAll = function()
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
			applyNpcStaticStates(rec)
		end
	end
	npcVisibilityPass()
end

refreshAllEspColors = function()
	for p, entry in pairs(tracked) do
		refreshEntryColor(entry, p)
	end
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
		end
	end
end
applyNpcToggle = refreshNpcAll

task.spawn(function()
	local list = workspace:GetDescendants()
	for i = 1, #list do
		local obj = list[i]
		if obj:IsA("Humanoid") then
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
end)

conn(workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("Humanoid") then
		task.defer(function()
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end)
	elseif obj:IsA("Model") then
		task.defer(function()
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum then
				tryRegisterNpc(obj, hum)
			end
		end)
	end
end))

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		local cr = workspace:FindFirstChild("CurrentRooms")
		if cr then
			for _, room in ipairs(cr:GetChildren()) do
				for _, obj in ipairs(room:GetChildren()) do
					if obj:IsA("Model") then
						local hum = obj:FindFirstChildOfClass("Humanoid")
						if hum then
							tryRegisterNpc(obj, hum)
						end
					end
				end
			end
		end
	end
end)

local npcCheckAccum = 0
conn(RunService.Heartbeat:Connect(function(dt)
	npcCheckAccum += dt
	if npcCheckAccum < NPC_CHECK_INTERVAL then return end
	npcCheckAccum = 0
	npcVisibilityPass()
end))

-- 统一渲染
local liteFrameAccum = 0
conn(RunService.RenderStepped:Connect(function(dt)
	if not (distEnabled or boneEnabled or lineEnabled or box2DEnabled) then
		return
	end
	if ESP_LITE then
		-- 减轻卡顿版：渲染降到约 20 帧/秒，手机不再每帧硬算
		liteFrameAccum = liteFrameAccum + (dt or 0.016)
		if liteFrameAccum < 0.05 then return end
		liteFrameAccum = 0
	end

	local cam = workspace.CurrentCamera
	if not cam then return end
	Camera = cam

	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for player, entry in pairs(tracked) do
		if not entry.character.Parent then
			clearBones(entry)
			tracked[player] = nil
		else
			if distEnabled then
				local targetPart = entry.character.PrimaryPart or entry.character:FindFirstChild("HumanoidRootPart")
				if myHRP and targetPart then
					local text = tostring(math.floor((targetPart.Position - myHRP.Position).Magnitude)) .. "m"
					if entry.infoLabel.Text ~= text then
						entry.infoLabel.Text = text
					end
				end
			end

			if boneEnabled then
				ensureBones(entry)
				updateBones(entry)
			end
			if lineEnabled then
				updatePointer(entry)
			end
			if box2DEnabled then
				updateBox2D(entry)
			end
		end
	end

	for _, rec in pairs(npcRecords) do
		if rec.visuals and rec.character.Parent then
			if distEnabled and myHRP and rec.anchor then
				local text = tostring(math.floor((rec.anchor.Position - myHRP.Position).Magnitude)) .. "m"
				if rec.infoLabel.Text ~= text then
					rec.infoLabel.Text = text
				end
			end
			if boneEnabled then
				ensureBones(rec)
				updateBones(rec)
			end
			if lineEnabled then
				updatePointer(rec)
			end
			if box2DEnabled then
				updateBox2D(rec)
			end
		end
	end
end))

-- 玩家加载
local function onCharacterAdded(player: Player, character: Model)
	if player == LocalPlayer then return end
	task.defer(function()
		character:WaitForChild("Head", 5)
		if tracked[player] then
			clearBones(tracked[player])
			tracked[player] = nil
		end
		createTag(character, player)
		if not tracked[player] then
			task.delay(1, function()
				if not tracked[player] and character.Parent then
					createTag(character, player)
				end
			end)
		end
	end)
end

local function onPlayerAdded(player: Player)
	bindTeamSignals(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
conn(Players.PlayerAdded:Connect(onPlayerAdded))

-- 每秒兜底刷新：保证每个玩家都有透视（有人刚复活 / 加载慢 / 标签丢了，1 秒内自动补上）
task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if screenGui.Enabled then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local char = plr.Character
					if char and char.Parent then
						local entry = tracked[plr]
						local needFix = false
						if not entry then
							needFix = true
						elseif entry.character ~= char then
							needFix = true
						elseif not entry.billboard or not entry.billboard.Parent then
							needFix = true
						end
						if needFix then
							if char:FindFirstChildOfClass("Humanoid") and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) then
								if entry then
									clearBones(entry)
									tracked[plr] = nil
								end
								local ok, err = pcall(createTag, char, plr)
								if not ok then
									warn("[杂鱼透视] createTag 失败: " .. tostring(err))
								end
							end
						end
						local e2 = tracked[plr]
						if e2 then
							refreshEntryColor(e2, plr)
						end
					end
				end
			end
		end
	end
end)

-- 透视渐变一直旋转：浅白高光在透视线上来回扫
task.spawn(function()
	local angle = 0
	while screenGui.Parent do
		local dt = task.wait(1 / 24)
		if ESP_GRADIENT and screenGui.Enabled then
			angle = (angle + dt * ESP_GRAD_SPEED) % 360
			local i = 1
			while i <= #espGradList do
				local item = espGradList[i]
				local g = item.g
				if g and g.Parent then
					g.Rotation = (angle + item.off) % 360
					i = i + 1
				else
					table.remove(espGradList, i)
				end
			end
		end
	end
end)

conn(Players.PlayerRemoving:Connect(function(player)
	local entry = tracked[player]
	if entry then
		clearBones(entry)
		tracked[player] = nil
	end
end))

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))
]==]

-- ================= 内嵌 ZAYU_LITE_SRC =================
ZAYU_LITE_SRC = [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- 透视颜色：朴素的绿 / 红 / 黄，不渐变
local ALLY_COLOR = Color3.fromRGB(0, 255, 0)
local ENEMY_COLOR = Color3.fromRGB(255, 0, 0)
local NPC_COLOR = Color3.fromRGB(255, 255, 0)
local MAX_DISTANCE = 100000
local NPC_MAX_DISTANCE = 500
local ORB_RADIUS = 9
local LINE_THICKNESS = 1
local LINE_TRANSPARENCY = 0.5

local boneEnabled = false
local box2DEnabled = false
local nameEnabled = false
local highlightEnabled = false
local healthEnabled = false
local lineEnabled = false
local distEnabled = false
local npcEnabled = false
local timeEnabled = false

local ESP_PALETTE = {
	Ally = ALLY_COLOR,
	Enemy = ENEMY_COLOR,
	NPC = NPC_COLOR,
}

local ESP_GRADIENT = false
local ESP_LITE = true

local function isAlly(player)
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local function colorFor(player)
	return isAlly(player) and ESP_PALETTE.Ally or ESP_PALETTE.Enemy
end

local function npcColor()
	return ESP_PALETTE.NPC
end

local applyToggles
local applyNpcToggle
local refreshNpcAll
local updateFooter
local tracked = {}
local npcRecords = {}
local clearBones
local destroyNpcVisuals
local antennaOrb
local timeFrame
local refreshAllEspColors
local disableAllFeatures

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP_Ugly"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local connections = {}
local function conn(c)
	connections[#connections + 1] = c
	return c
end

-- ================= 减轻卡顿版 UI：黑白单色，简单 + 逻辑降频 =================
local BG_COLOR = Color3.fromRGB(8, 8, 8)
local LINE_COLOR = Color3.fromRGB(54, 54, 54)
local FG_COLOR = Color3.fromRGB(240, 240, 240)
local DIM_COLOR = Color3.fromRGB(125, 125, 125)

local PANEL_W = 206
local HEADER_H = 36
local ROW_H = 27
local BTN_H = 26
local PANEL_H = 342

local uiFrame = Instance.new("Frame")
uiFrame.Name = "LitePanel"
uiFrame.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
uiFrame.Position = UDim2.new(0, 8, 0, 8)
uiFrame.BackgroundColor3 = BG_COLOR
uiFrame.BorderSizePixel = 1
uiFrame.BorderColor3 = LINE_COLOR
uiFrame.Parent = screenGui

-- 顶栏（可拖动）
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, HEADER_H)
header.BackgroundTransparency = 1
header.BorderSizePixel = 0
header.Parent = uiFrame

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -72, 0, HEADER_H)
title.Position = UDim2.fromOffset(14, 0)
title.BackgroundTransparency = 1
title.Text = "ZAKO 轻量版"
title.TextColor3 = FG_COLOR
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(26, HEADER_H)
minBtn.Position = UDim2.new(1, -58, 0, 0)
minBtn.BackgroundTransparency = 1
minBtn.BorderSizePixel = 0
minBtn.Text = "–"
minBtn.TextColor3 = DIM_COLOR
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.AutoButtonColor = false
minBtn.Parent = header

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(30, HEADER_H)
closeBtn.Position = UDim2.new(1, -32, 0, 0)
closeBtn.BackgroundTransparency = 1
closeBtn.BorderSizePixel = 0
closeBtn.Text = "×"
closeBtn.TextColor3 = DIM_COLOR
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 15
closeBtn.AutoButtonColor = false
closeBtn.Parent = header

local function makeDivider(parent, y)
	local d = Instance.new("Frame")
	d.Size = UDim2.new(1, -28, 0, 1)
	d.Position = UDim2.fromOffset(14, y)
	d.BackgroundColor3 = LINE_COLOR
	d.BorderSizePixel = 0
	d.Parent = parent
	return d
end

local topDivider = makeDivider(uiFrame, HEADER_H)

-- 折叠区（最小化时整块隐藏）
local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, 0, 1, -HEADER_H - 1)
body.Position = UDim2.fromOffset(0, HEADER_H + 1)
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.Parent = uiFrame

local allSwitches = {}
local rowY = 0

local function createRow(text, callback)
	local row = Instance.new("TextButton")
	row.Size = UDim2.new(1, 0, 0, ROW_H)
	row.Position = UDim2.fromOffset(0, rowY)
	row.BackgroundColor3 = BG_COLOR
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Text = ""
	row.AutoButtonColor = false
	row.Parent = body
	rowY = rowY + ROW_H

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -64, 0, ROW_H)
	nameLbl.Position = UDim2.fromOffset(14, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = text
	nameLbl.TextColor3 = DIM_COLOR
	nameLbl.Font = Enum.Font.Gotham
	nameLbl.TextSize = 12
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = row

	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(10, 10)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.new(1, -24, 0.5, 0)
	box.BackgroundColor3 = BG_COLOR
	box.BorderSizePixel = 1
	box.BorderColor3 = LINE_COLOR
	box.Parent = row

	local state = false
	local function paint()
		if state then
			nameLbl.TextColor3 = FG_COLOR
			box.BackgroundColor3 = FG_COLOR
			box.BorderColor3 = FG_COLOR
		else
			nameLbl.TextColor3 = DIM_COLOR
			box.BackgroundColor3 = BG_COLOR
			box.BorderColor3 = LINE_COLOR
		end
	end

	allSwitches[#allSwitches + 1] = function()
		state = false
		paint()
	end

	row.MouseButton1Click:Connect(function()
		state = not state
		paint()
		callback(state)
		updateFooter()
	end)

	return row
end

createRow("骨骼透视", function(s) boneEnabled = s applyToggles() end)
createRow("2D 方框", function(s) box2DEnabled = s applyToggles() end)
createRow("名字显示", function(s) nameEnabled = s applyToggles() end)
createRow("模型高亮", function(s) highlightEnabled = s applyToggles() end)
createRow("血条显示", function(s) healthEnabled = s applyToggles() end)
createRow("天线连线", function(s) lineEnabled = s antennaOrb.Visible = s applyToggles() end)
createRow("距离显示", function(s) distEnabled = s applyToggles() end)
createRow("NPC 透视", function(s) npcEnabled = s applyNpcToggle() end)
createRow("时间显示", function(s) timeEnabled = s timeFrame.Visible = s end)

makeDivider(body, rowY)

local footer = Instance.new("TextLabel")
footer.Size = UDim2.new(1, -28, 0, 20)
footer.Position = UDim2.fromOffset(14, rowY + 4)
footer.BackgroundTransparency = 1
footer.Text = "已开 0 / 9"
footer.TextColor3 = DIM_COLOR
footer.Font = Enum.Font.Gotham
footer.TextSize = 10
footer.TextXAlignment = Enum.TextXAlignment.Left
footer.Parent = body

local BTN_W = 85
local allOffBtn = Instance.new("TextButton")
allOffBtn.Size = UDim2.fromOffset(BTN_W, BTN_H)
allOffBtn.Position = UDim2.fromOffset(14, PANEL_H - HEADER_H - 1 - 12 - BTN_H)
allOffBtn.BackgroundColor3 = BG_COLOR
allOffBtn.BorderSizePixel = 1
allOffBtn.BorderColor3 = LINE_COLOR
allOffBtn.Text = "全部关闭"
allOffBtn.TextColor3 = FG_COLOR
allOffBtn.Font = Enum.Font.Gotham
allOffBtn.TextSize = 10
allOffBtn.AutoButtonColor = false
allOffBtn.Parent = body

local bestBtn = Instance.new("TextButton")
bestBtn.Size = UDim2.fromOffset(BTN_W, BTN_H)
bestBtn.Position = UDim2.fromOffset(14 + BTN_W + 8, PANEL_H - HEADER_H - 1 - 12 - BTN_H)
bestBtn.BackgroundColor3 = BG_COLOR
bestBtn.BorderSizePixel = 1
bestBtn.BorderColor3 = LINE_COLOR
bestBtn.Text = "回到 ZAKO 12.0"
bestBtn.TextColor3 = FG_COLOR
bestBtn.Font = Enum.Font.Gotham
bestBtn.TextSize = 10
bestBtn.AutoButtonColor = false
bestBtn.Parent = body

-- 悬浮按钮：黑白方块
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(42, 42)
toggleUiBtn.Position = UDim2.new(1, -54, 0.5, -21)
toggleUiBtn.BackgroundColor3 = BG_COLOR
toggleUiBtn.BorderSizePixel = 1
toggleUiBtn.BorderColor3 = LINE_COLOR
toggleUiBtn.Text = "轻"
toggleUiBtn.TextColor3 = FG_COLOR
toggleUiBtn.Font = Enum.Font.GothamBold
toggleUiBtn.TextSize = 11
toggleUiBtn.AutoButtonColor = false
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(0, 12)

toggleUiBtn.MouseButton1Click:Connect(function()
	uiFrame.Visible = not uiFrame.Visible
end)

-- ================= 最好版本 <-> 减轻卡顿版 切换 =================
local function zayuReadSrc(name)
	local v = rawget(_G, name)
	if type(v) == "string" and #v > 1 then return v end
	local ok, sv = pcall(function() return shared[name] end)
	if ok and type(sv) == "string" and #sv > 1 then return sv end
	return nil
end

local function zayuHideUgly()
	for _, reset in ipairs(allSwitches) do reset() end
	pcall(disableAllFeatures)
	screenGui.Enabled = false
end

local function zayuShowUgly()
	screenGui.Enabled = true
	pcall(updateFooter)
end

-- 最好版本点“减轻卡顿”时会调这个
_G.ZAYU_SHOW_LITE = function()
	zayuShowUgly()
end

local zayuSwitching = false
local switchToBest
switchToBest = function()
	if zayuSwitching then return end
	zayuSwitching = true

	local showBest = rawget(_G, "ZAYU_SHOW_BEST")
	if type(showBest) == "function" then
		zayuHideUgly()
		local ok = pcall(showBest)
		if ok then
			zayuSwitching = false
			return
		end
		_G.ZAYU_SHOW_BEST = nil
		zayuShowUgly()
	end

	local loader = loadstring or load
	local src = loader and zayuReadSrc("ZAYU_BEST_SRC") or nil
	local chunk = src and loader(src)
	local ok = false
	if chunk then
		zayuHideUgly()
		ok = pcall(chunk)
	end
	if not ok then
		pcall(function()
			local webSrc = game:HttpGet("https://aka.doubaocdn.com/s/jT3gwcEKAO")
			local webChunk = (loadstring or load)(webSrc)
			if webChunk then
				webChunk()
				ok = true
			end
		end)
	end
	if ok then
		zayuSwitching = false
		return
	end
	zayuShowUgly()
	bestBtn.Text = "切不过去，重开脚本"
	zayuSwitching = false
end

bestBtn.MouseButton1Click:Connect(function()
	switchToBest()
end)

closeBtn.MouseButton1Click:Connect(function()
	if type(rawget(_G, "ZAYU_SHOW_BEST")) == "function" then
		-- 从最好版本切过来的：关掉 1.0 版就回到最好版本
		pcall(function() switchToBest() end)
		return
	end
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
	pcall(function() _G.ZAYU_SHOW_UGLY = nil end)
	screenGui:Destroy()
end)

allOffBtn.MouseButton1Click:Connect(function()
	for _, reset in ipairs(allSwitches) do reset() end
	disableAllFeatures()
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	topDivider.Visible = not minimized
	uiFrame.Size = minimized and UDim2.fromOffset(PANEL_W, HEADER_H) or UDim2.fromOffset(PANEL_W, PANEL_H)
	minBtn.Text = minimized and "+" or "–"
end)

-- 拖动
local dragOn = false
local dragStart, startPos
header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragOn = true
		dragStart = input.Position
		startPos = uiFrame.Position
	end
end)
header.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragOn = false
	end
end)
conn(UserInputService.InputChanged:Connect(function(input)
	if dragOn and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local d = input.Position - dragStart
		uiFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end))

-- ================= 时钟（黑底白字，简单） =================
timeFrame = Instance.new("Frame")
timeFrame.Name = "ClockFrame"
timeFrame.AnchorPoint = Vector2.new(0.5, 0)
timeFrame.Size = UDim2.fromOffset(150, 30)
timeFrame.Position = UDim2.new(0.5, 0, 0, 8)
timeFrame.BackgroundColor3 = BG_COLOR
timeFrame.BorderSizePixel = 1
timeFrame.BorderColor3 = LINE_COLOR
timeFrame.Visible = false
timeFrame.Parent = screenGui

local timeLabel = Instance.new("TextLabel")
timeLabel.Size = UDim2.fromOffset(88, 28)
timeLabel.Position = UDim2.fromOffset(10, 1)
timeLabel.BackgroundTransparency = 1
timeLabel.Text = "00:00:00"
timeLabel.TextColor3 = FG_COLOR
timeLabel.Font = Enum.Font.Code
timeLabel.TextSize = 15
timeLabel.TextXAlignment = Enum.TextXAlignment.Left
timeLabel.Parent = timeFrame

local dateLabel = Instance.new("TextLabel")
dateLabel.Size = UDim2.fromOffset(48, 28)
dateLabel.Position = UDim2.fromOffset(98, 1)
dateLabel.BackgroundTransparency = 1
dateLabel.Text = "0000-00"
dateLabel.TextColor3 = DIM_COLOR
dateLabel.Font = Enum.Font.Code
dateLabel.TextSize = 9
dateLabel.TextXAlignment = Enum.TextXAlignment.Right
dateLabel.Parent = timeFrame

task.spawn(function()
	while screenGui.Parent do
		if timeEnabled then
			local now = os.date("*t")
			timeLabel.Text = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
			dateLabel.Text = string.format("%04d-%02d", now.year, now.month)
		end
		task.wait(0.5)
	end
end)

-- ================= 天线端点（白色小圆点） =================
antennaOrb = Instance.new("Frame")
antennaOrb.Name = "AntennaOrb"
antennaOrb.AnchorPoint = Vector2.new(0.5, 0.5)
antennaOrb.Position = UDim2.new(0.5, 0, 0, ORB_RADIUS)
antennaOrb.Size = UDim2.fromOffset(ORB_RADIUS * 2, ORB_RADIUS * 2)
antennaOrb.BackgroundColor3 = FG_COLOR
antennaOrb.BorderSizePixel = 0
antennaOrb.ZIndex = 51
antennaOrb.Visible = lineEnabled
antennaOrb.Parent = screenGui
Instance.new("UICorner", antennaOrb).CornerRadius = UDim.new(1, 0)

-- ================= 状态 & 关闭 =================
local lastCount = -1
updateFooter = function()
	local n = 0
	if boneEnabled then n = n + 1 end
	if box2DEnabled then n = n + 1 end
	if nameEnabled then n = n + 1 end
	if highlightEnabled then n = n + 1 end
	if healthEnabled then n = n + 1 end
	if lineEnabled then n = n + 1 end
	if distEnabled then n = n + 1 end
	if npcEnabled then n = n + 1 end
	if timeEnabled then n = n + 1 end
	if n == lastCount then return end
	lastCount = n
	footer.Text = ("已开 %d / 9"):format(n)
end
updateFooter()

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if typeof(updateFooter) == "function" then
			updateFooter()
		end
	end
end)

disableAllFeatures = function()
	boneEnabled = false
	box2DEnabled = false
	nameEnabled = false
	highlightEnabled = false
	healthEnabled = false
	lineEnabled = false
	distEnabled = false
	npcEnabled = false
	timeEnabled = false

	if antennaOrb then antennaOrb.Visible = false end
	if timeFrame then timeFrame.Visible = false end

	for player, entry in pairs(tracked) do
		clearBones(entry)
		tracked[player] = nil
	end
	for model in pairs(npcRecords) do
		destroyNpcVisuals(model)
	end
	if typeof(updateFooter) == "function" then updateFooter() end
end

refreshAllEspColors = function()
	for p, entry in pairs(tracked) do
		if entry.character and entry.character.Parent then
			local c = colorFor(p)
			entry.color = c
			if entry.nameLabel then entry.nameLabel.TextColor3 = c end
			if entry.barFill then entry.barFill.BackgroundColor3 = c end
			if entry.pointer then entry.pointer.BackgroundColor3 = c end
			if entry.box2DFrame then
				local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
				if stroke then stroke.Color = c end
			end
			if entry.highlight then
				entry.highlight.FillColor = c
				entry.highlight.OutlineColor = c
			end
			for _, line in entry.bones do
				line.BackgroundColor3 = c
			end
		end
	end
end

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))-- 玩家透视逻辑
local BONE_LINKS = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"}, {"UpperTorso", "LeftUpperArm"},
	{"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"}, {"UpperTorso", "RightUpperArm"},
	{"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"}, {"LowerTorso", "LeftUpperLeg"},
	{"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"}, {"LowerTorso", "RightUpperLeg"},
	{"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"}, {"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"}
}

local function buildActiveLinks(character)
	local links = {}
	for _, link in ipairs(BONE_LINKS) do
		if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
			links[#links + 1] = link
		end
	end
	if #links == 0 then
		links = BONE_LINKS
	end
	return links
end

local function applyTogglesToEntry(entry)
	if entry.billboard then
		entry.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
	end
	if entry.nameLabel then entry.nameLabel.Visible = nameEnabled end
	if entry.infoLabel then entry.infoLabel.Visible = distEnabled end
	if entry.barBack then entry.barBack.Visible = healthEnabled end
	if entry.highlight then entry.highlight.Enabled = highlightEnabled end
	if not boneEnabled then
		for _, line in entry.bones do line.Visible = false end
	end
	if not lineEnabled and entry.pointer then entry.pointer.Visible = false end
	if not box2DEnabled and entry.box2DFrame then entry.box2DFrame.Visible = false end
end

-- ==== 透视渐变色：主题色 -> 浅白 -> 主题色，并且不停旋转 ====
local ESP_GRAD_WHITE = Color3.fromRGB(246, 249, 255)
local ESP_GRAD_SPEED = 120
local espGradList = {}

local function espGradSequence(base)
	local light = base:Lerp(ESP_GRAD_WHITE, 0.85)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, base),
		ColorSequenceKeypoint.new(0.5, light),
		ColorSequenceKeypoint.new(1, base),
	})
end

local function attachEspGrad(obj, base, offset)
	if not obj then return end
	local g = obj:FindFirstChild("ESPGradient")
	if not g then
		g = Instance.new("UIGradient")
		g.Name = "ESPGradient"
		g.Parent = obj
		local off = offset or ((#espGradList * 47) % 360)
		espGradList[#espGradList + 1] = { g = g, off = off }
	end
	g.Color = espGradSequence(base)
end

-- 统一上色：最好版本 = 白底 + 旋转渐变；丑版 = 纯色（ESPGradient 关闭）
local function paintEsp(obj, base, offset)
	if not obj then return end
	if ESP_GRADIENT then
		if obj:IsA("TextLabel") then
			obj.TextColor3 = Color3.new(1, 1, 1)
		elseif obj:IsA("UIStroke") then
			obj.Color = Color3.new(1, 1, 1)
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = Color3.new(1, 1, 1)
		end
		attachEspGrad(obj, base, offset)
	else
		if obj:IsA("TextLabel") then
			obj.TextColor3 = base
		elseif obj:IsA("UIStroke") then
			obj.Color = base
		elseif obj:IsA("Frame") then
			obj.BackgroundColor3 = base
		end
	end
end

local function refreshEntryColor(entry, player)
	local newColor = colorFor(player)
	if entry.color == newColor then return end
	entry.color = newColor
	if entry.nameLabel then
		entry.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.nameLabel, newColor)
	end
	if entry.infoLabel then
		entry.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.infoLabel, newColor)
	end
	if entry.barFill then
		entry.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.barFill, newColor)
	end
	if entry.highlight then
		entry.highlight.FillColor = newColor
		entry.highlight.OutlineColor = newColor
	end
	if entry.pointer then
		entry.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(entry.pointer, newColor)
	end
	if entry.box2DFrame then
		local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, newColor)
		end
	end
	for _, line in entry.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, newColor)
	end
end

clearBones = function(entry)
	for _, line in entry.bones do line:Destroy() end
	entry.bones = {}
	if entry.pointer then entry.pointer:Destroy() entry.pointer = nil end
	if entry.box2DFrame then entry.box2DFrame:Destroy() entry.box2DFrame = nil end
	if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
	if entry.billboard then entry.billboard:Destroy() entry.billboard = nil end
	if entry.healthConn then entry.healthConn:Disconnect() entry.healthConn = nil end
end

local function createTag(character: Model, player: Player)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local head = character:FindFirstChild("Head")
		or character:FindFirstChild("HumanoidRootPart")
		or character:FindFirstChild("Torso")
	if not head then return end

	local activeLinks = buildActiveLinks(character)

	local color = colorFor(player)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TeamTag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = MAX_DISTANCE
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.Position = UDim2.new(0, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, color, 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, color, 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, color, 0)

	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamHighlight"
	highlight.FillColor = color
	highlight.FillTransparency = 0.75
	highlight.OutlineColor = color
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = character
	highlight.Parent = character

	local pointer = Instance.new("Frame")
	pointer.Name = "AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, color, 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, color, 45)

	local entry = {
		character = character,
		head = head,
		billboard = billboard,
		nameLabel = nameLabel,
		infoLabel = infoLabel,
		barBack = barBack,
		barFill = barFill,
		highlight = highlight,
		bones = {},
		links = activeLinks,
		pointer = pointer,
		box2DFrame = box2DFrame,
		color = color,
	}
	tracked[player] = entry

	local function updateHealth()
		local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	entry.healthConn = humanoid.HealthChanged:Connect(updateHealth)

	applyTogglesToEntry(entry)

	if #activeLinks == 0 then
		task.delay(0.5, function()
			if tracked[player] ~= entry then return end
			if not character.Parent then return end
			local newLinks = {}
			for _, link in ipairs(BONE_LINKS) do
				if character:FindFirstChild(link[1]) and character:FindFirstChild(link[2]) then
					newLinks[#newLinks + 1] = link
				end
			end
			if #newLinks > 0 then
				entry.links = newLinks
				for _, line in entry.bones do line:Destroy() end
				entry.bones = {}
				entry.boneParts = nil
			end
		end)
	end
end

local function ensureBones(entry)
	local links = entry.links or BONE_LINKS
	while #entry.bones < #links do
		local line = Instance.new("Frame")
		line.Name = "BoneLine"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BackgroundTransparency = LINE_TRANSPARENCY
		line.BorderSizePixel = 0
		line.ZIndex = 10
		line.Visible = false
		line.Parent = screenGui
		paintEsp(line, entry.color)
		entry.bones[#entry.bones + 1] = line
	end
	while #entry.bones > #links do
		local line = table.remove(entry.bones)
		if line then line:Destroy() end
	end
end

local function updatePointer(entry)
	local head = entry.head or entry.anchor
	if not head or not head.Parent then
		head = entry.character:FindFirstChild("Head")
			or entry.character:FindFirstChild("HumanoidRootPart")
		entry.head = head
	end
	if not head or not entry.pointer then return end

	local pos, onScreen = Camera:WorldToViewportPoint(head.Position)
	if not onScreen or pos.Z <= 0 then
		entry.pointer.Visible = false
		return
	end

	local vp = Camera.ViewportSize
	local tip = Vector2.new(vp.X / 2, ORB_RADIUS)
	local target = Vector2.new(pos.X, pos.Y)
	local delta = target - tip
	local len = delta.Magnitude
	if len < 1 then
		entry.pointer.Visible = false
		return
	end
	entry.pointer.Visible = true
	entry.pointer.Position = UDim2.fromOffset((tip.X + target.X) / 2, (tip.Y + target.Y) / 2)
	entry.pointer.Size = UDim2.fromOffset(len, LINE_THICKNESS)
	entry.pointer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
end

local function getCachedBoneParts(entry)
	local char = entry.character
	local links = entry.links or BONE_LINKS
	local cached = entry.boneParts
	local refresh = not cached or #cached ~= #links

	if not refresh then
		for i = 1, #links do
			local pair = cached[i]
			local link = links[i]
			if not pair
				or (pair[1] and pair[1].Parent ~= char)
				or (pair[2] and pair[2].Parent ~= char)
				or (not pair[1] and char:FindFirstChild(link[1]))
				or (not pair[2] and char:FindFirstChild(link[2])) then
				refresh = true
				break
			end
		end
	end

	if refresh then
		cached = table.create(#links)
		for i, link in ipairs(links) do
			cached[i] = {
				char:FindFirstChild(link[1]),
				char:FindFirstChild(link[2]),
			}
		end
		entry.boneParts = cached
	end
	return cached
end

local function updateBones(entry)
	local char = entry.character
	local centerPart = char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Head")
		or char:FindFirstChild("Torso")
		or char.PrimaryPart
	if not centerPart then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local pos = Camera:WorldToViewportPoint(centerPart.Position)
	if pos.Z <= 0 then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local vp = Camera.ViewportSize
	local margin = 200
	if pos.X < -margin or pos.X > vp.X + margin or pos.Y < -margin or pos.Y > vp.Y + margin then
		for _, line in entry.bones do line.Visible = false end
		return
	end

	local cachedParts = getCachedBoneParts(entry)
	for i, line in entry.bones do
		local pair = cachedParts[i]
		local a = pair and pair[1]
		local b = pair and pair[2]
		if a and b then
			local pa, onA = Camera:WorldToViewportPoint(a.Position)
			local pb, onB = Camera:WorldToViewportPoint(b.Position)
			if onA and onB then
				line.Visible = true
				local va = Vector2.new(pa.X, pa.Y)
				local vb = Vector2.new(pb.X, pb.Y)
				line.Position = UDim2.fromOffset((va.X + vb.X) / 2, (va.Y + vb.Y) / 2)
				line.Size = UDim2.fromOffset((va - vb).Magnitude, LINE_THICKNESS)
				line.Rotation = math.deg(math.atan2(vb.Y - va.Y, vb.X - va.X))
			else
				line.Visible = false
			end
		else
			line.Visible = false
		end
	end
end

local function updateBox2D(entry)
	local char = entry.character
	if not char or not entry.box2DFrame then return end

	local cframe, size = char:GetBoundingBox()
	local localCorners = {
		Vector3.new(size.X/2, size.Y/2, size.Z/2),
		Vector3.new(size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(size.X/2, -size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, size.Y/2, -size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, size.Z/2),
		Vector3.new(-size.X/2, -size.Y/2, -size.Z/2),
	}

	local minX, minY = math.huge, math.huge
	local maxX, maxY = -math.huge, -math.huge
	local visible = false

	for _, localPos in localCorners do
		local worldPos = cframe:PointToWorldSpace(localPos)
		local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
		if onScreen and screenPos.Z > 0 then
			visible = true
			if screenPos.X < minX then minX = screenPos.X end
			if screenPos.X > maxX then maxX = screenPos.X end
			if screenPos.Y < minY then minY = screenPos.Y end
			if screenPos.Y > maxY then maxY = screenPos.Y end
		end
	end

	if visible and maxX > minX and maxY > minY then
		entry.box2DFrame.Visible = true
		entry.box2DFrame.Position = UDim2.fromOffset(minX, minY)
		entry.box2DFrame.Size = UDim2.fromOffset(maxX - minX, maxY - minY)
	else
		entry.box2DFrame.Visible = false
	end
end

applyToggles = function()
	for _, entry in pairs(tracked) do
		applyTogglesToEntry(entry)
	end
	refreshNpcAll()
end

local function onTeamChanged(player)
	if player == LocalPlayer then
		for p, entry in pairs(tracked) do
			refreshEntryColor(entry, p)
		end
	else
		local entry = tracked[player]
		if entry then refreshEntryColor(entry, player) end
	end
end

local function bindTeamSignals(player)
	conn(player:GetPropertyChangedSignal("Team"):Connect(function()
		onTeamChanged(player)
	end))
	conn(player:GetPropertyChangedSignal("Neutral"):Connect(function()
		onTeamChanged(player)
	end))
end
bindTeamSignals(LocalPlayer)

-- NPC 透视逻辑
local NPC_CREATE_DIST = NPC_MAX_DISTANCE
local NPC_REMOVE_DIST = NPC_MAX_DISTANCE + 100
local NPC_CHECK_INTERVAL = 0.15
if ESP_LITE then NPC_CHECK_INTERVAL = 0.35 end
local MAX_HIGHLIGHTS = 30
if ESP_LITE then MAX_HIGHLIGHTS = 10 end
local activeHighlights = 0

local function findNpcAnchor(model)
	local anchor = model:FindFirstChild("Head")
		or model:FindFirstChild("HumanoidRootPart")
		or model.PrimaryPart
	if not anchor then
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") then
				anchor = child
				break
			end
		end
	end
	return anchor
end

destroyNpcVisuals = function(model)
	local rec = npcRecords[model]
	if not rec or not rec.visuals then return end
	for _, line in rec.bones do line:Destroy() end
	rec.bones = {}
	if rec.pointer then rec.pointer:Destroy() rec.pointer = nil end
	if rec.box2DFrame then rec.box2DFrame:Destroy() rec.box2DFrame = nil end
	if rec.highlight then rec.highlight:Destroy() rec.highlight = nil activeHighlights -= 1 end
	if rec.billboard then rec.billboard:Destroy() rec.billboard = nil end
	if rec.healthConn then rec.healthConn:Disconnect() rec.healthConn = nil end
	rec.nameLabel, rec.infoLabel, rec.barBack, rec.barFill = nil, nil, nil, nil
	rec.visuals = false
end

local function destroyNpcRecord(model)
	local rec = npcRecords[model]
	if not rec then return end
	destroyNpcVisuals(model)
	npcRecords[model] = nil
end

local function npcAnyFeatureOn()
	return npcEnabled and (nameEnabled or healthEnabled or distEnabled
		or boneEnabled or box2DEnabled or highlightEnabled or lineEnabled)
end

local function refreshNpcColor(rec)
	local c = npcColor()
	if rec.color == c then return end
	rec.color = c
	if rec.nameLabel then
		rec.nameLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.nameLabel, c, 30)
	end
	if rec.infoLabel then
		rec.infoLabel.TextColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.infoLabel, c, 60)
	end
	if rec.barFill then
		rec.barFill.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.barFill, c, 0)
	end
	if rec.pointer then
		rec.pointer.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(rec.pointer, c, 90)
	end
	if rec.box2DFrame then
		local stroke = rec.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.new(1, 1, 1)
			paintEsp(stroke, c, 45)
		end
	end
	if rec.highlight then
		rec.highlight.FillColor = c
		rec.highlight.OutlineColor = c
	end
	for _, line in rec.bones do
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		paintEsp(line, c)
	end
end

local function applyNpcStaticStates(rec)
	if rec.billboard then
		rec.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
		rec.nameLabel.Visible = nameEnabled
		rec.infoLabel.Visible = distEnabled
		rec.barBack.Visible = healthEnabled
	end
	if not highlightEnabled and rec.highlight then
		rec.highlight:Destroy()
		rec.highlight = nil
		activeHighlights -= 1
	end
	if highlightEnabled and rec.visuals and not rec.highlight and activeHighlights < MAX_HIGHLIGHTS then
		local highlight = Instance.new("Highlight")
		highlight.Name = "NPC_ESP_Highlight"
		highlight.FillColor = npcColor()
		highlight.FillTransparency = 0.75
		highlight.OutlineColor = npcColor()
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = rec.character
		highlight.Parent = rec.character
		rec.highlight = highlight
		activeHighlights += 1
	end
	if not boneEnabled then
		for _, line in rec.bones do line.Visible = false end
	end
	if not lineEnabled and rec.pointer then rec.pointer.Visible = false end
	if not box2DEnabled and rec.box2DFrame then rec.box2DFrame.Visible = false end
end

local function createNpcVisuals(model, rec, anchor)
	if rec.visuals then return end

	local hum = rec.hum

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NPC_ESP_Tag"
	billboard.Size = UDim2.fromOffset(70, 36)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = NPC_REMOVE_DIST
	billboard.AlwaysOnTop = true
	billboard.Adornee = anchor
	billboard.Parent = anchor

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 12)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = model.Name
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard
	paintEsp(nameLabel, npcColor(), 30)

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, 0, 0, 10)
	infoLabel.Position = UDim2.new(0, 0, 0, 12)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Text = ""
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextStrokeTransparency = 0.4
	infoLabel.TextSize = 8
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Visible = false
	infoLabel.Parent = billboard
	paintEsp(infoLabel, npcColor(), 60)

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = Color3.new(1, 1, 1)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack
	paintEsp(barFill, npcColor(), 0)

	local pointer = Instance.new("Frame")
	pointer.Name = "NPC_AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = Color3.new(1, 1, 1)
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui
	paintEsp(pointer, npcColor(), 90)

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "NPC_Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = Color3.new(1, 1, 1)
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2
	paintEsp(boxStroke, npcColor(), 45)

	rec.character = model
	rec.anchor = anchor
	rec.head = model:FindFirstChild("Head") or anchor
	rec.billboard = billboard
	rec.nameLabel = nameLabel
	rec.infoLabel = infoLabel
	rec.barBack = barBack
	rec.barFill = barFill
	rec.pointer = pointer
	rec.box2DFrame = box2DFrame
	rec.bones = {}
	rec.links = buildActiveLinks(model)
	rec.color = npcColor()
	rec.visuals = true

	local function updateHealth()
		local ratio = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
		barFill.Size = UDim2.fromScale(ratio, 1)
	end
	updateHealth()
	rec.healthConn = hum.HealthChanged:Connect(updateHealth)

	applyNpcStaticStates(rec)
end

local function tryRegisterNpc(model, hum)
	if not model or not model:IsA("Model") or not model.Parent then return end
	if not hum or not hum.Parent then return end
	if npcRecords[model] then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == model then return end
	end
	npcRecords[model] = { hum = hum, bones = {}, anchor = findNpcAnchor(model) }
end

local function npcVisibilityPass()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local createSq = NPC_CREATE_DIST * NPC_CREATE_DIST
	local removeSq = NPC_REMOVE_DIST * NPC_REMOVE_DIST
	local anyFeatureOn = npcAnyFeatureOn()

	for model, rec in pairs(npcRecords) do
		local hum = rec.hum
		if not model.Parent or not hum.Parent then
			destroyNpcRecord(model)
		else
			if not rec.anchor or not rec.anchor.Parent then
				rec.anchor = findNpcAnchor(model)
			end
			local anchor = rec.anchor
			if not anchor then
				destroyNpcVisuals(model)
			else
				local d = anchor.Position - camPos
				local distSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
				if rec.visuals then
					if not anyFeatureOn or distSq > removeSq then
						destroyNpcVisuals(model)
					end
				elseif anyFeatureOn and distSq <= createSq then
					createNpcVisuals(model, rec, anchor)
				end
			end
		end
	end
end

refreshNpcAll = function()
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
			applyNpcStaticStates(rec)
		end
	end
	npcVisibilityPass()
end

refreshAllEspColors = function()
	for p, entry in pairs(tracked) do
		refreshEntryColor(entry, p)
	end
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			refreshNpcColor(rec)
		end
	end
end
applyNpcToggle = refreshNpcAll

task.spawn(function()
	local list = workspace:GetDescendants()
	for i = 1, #list do
		local obj = list[i]
		if obj:IsA("Humanoid") then
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
end)

conn(workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("Humanoid") then
		task.defer(function()
			local m = obj.Parent
			if m and m:IsA("Model") then
				tryRegisterNpc(m, obj)
			end
		end)
	elseif obj:IsA("Model") then
		task.defer(function()
			local hum = obj:FindFirstChildOfClass("Humanoid")
			if hum then
				tryRegisterNpc(obj, hum)
			end
		end)
	end
end))

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		local cr = workspace:FindFirstChild("CurrentRooms")
		if cr then
			for _, room in ipairs(cr:GetChildren()) do
				for _, obj in ipairs(room:GetChildren()) do
					if obj:IsA("Model") then
						local hum = obj:FindFirstChildOfClass("Humanoid")
						if hum then
							tryRegisterNpc(obj, hum)
						end
					end
				end
			end
		end
	end
end)

local npcCheckAccum = 0
conn(RunService.Heartbeat:Connect(function(dt)
	npcCheckAccum += dt
	if npcCheckAccum < NPC_CHECK_INTERVAL then return end
	npcCheckAccum = 0
	npcVisibilityPass()
end))

-- 统一渲染
local liteFrameAccum = 0
conn(RunService.RenderStepped:Connect(function(dt)
	if not (distEnabled or boneEnabled or lineEnabled or box2DEnabled) then
		return
	end
	if ESP_LITE then
		-- 减轻卡顿版：渲染降到约 20 帧/秒，手机不再每帧硬算
		liteFrameAccum = liteFrameAccum + (dt or 0.016)
		if liteFrameAccum < 0.05 then return end
		liteFrameAccum = 0
	end

	local cam = workspace.CurrentCamera
	if not cam then return end
	Camera = cam

	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for player, entry in pairs(tracked) do
		if not entry.character.Parent then
			clearBones(entry)
			tracked[player] = nil
		else
			if distEnabled then
				local targetPart = entry.character.PrimaryPart or entry.character:FindFirstChild("HumanoidRootPart")
				if myHRP and targetPart then
					local text = tostring(math.floor((targetPart.Position - myHRP.Position).Magnitude)) .. "m"
					if entry.infoLabel.Text ~= text then
						entry.infoLabel.Text = text
					end
				end
			end

			if boneEnabled then
				ensureBones(entry)
				updateBones(entry)
			end
			if lineEnabled then
				updatePointer(entry)
			end
			if box2DEnabled then
				updateBox2D(entry)
			end
		end
	end

	for _, rec in pairs(npcRecords) do
		if rec.visuals and rec.character.Parent then
			if distEnabled and myHRP and rec.anchor then
				local text = tostring(math.floor((rec.anchor.Position - myHRP.Position).Magnitude)) .. "m"
				if rec.infoLabel.Text ~= text then
					rec.infoLabel.Text = text
				end
			end
			if boneEnabled then
				ensureBones(rec)
				updateBones(rec)
			end
			if lineEnabled then
				updatePointer(rec)
			end
			if box2DEnabled then
				updateBox2D(rec)
			end
		end
	end
end))

-- 玩家加载
local function onCharacterAdded(player: Player, character: Model)
	if player == LocalPlayer then return end
	task.defer(function()
		character:WaitForChild("Head", 5)
		if tracked[player] then
			clearBones(tracked[player])
			tracked[player] = nil
		end
		createTag(character, player)
		if not tracked[player] then
			task.delay(1, function()
				if not tracked[player] and character.Parent then
					createTag(character, player)
				end
			end)
		end
	end)
end

local function onPlayerAdded(player: Player)
	bindTeamSignals(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
conn(Players.PlayerAdded:Connect(onPlayerAdded))

-- 每秒兜底刷新：保证每个玩家都有透视（有人刚复活 / 加载慢 / 标签丢了，1 秒内自动补上）
task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		if screenGui.Enabled then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local char = plr.Character
					if char and char.Parent then
						local entry = tracked[plr]
						local needFix = false
						if not entry then
							needFix = true
						elseif entry.character ~= char then
							needFix = true
						elseif not entry.billboard or not entry.billboard.Parent then
							needFix = true
						end
						if needFix then
							if char:FindFirstChildOfClass("Humanoid") and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")) then
								if entry then
									clearBones(entry)
									tracked[plr] = nil
								end
								local ok, err = pcall(createTag, char, plr)
								if not ok then
									warn("[杂鱼透视] createTag 失败: " .. tostring(err))
								end
							end
						end
						local e2 = tracked[plr]
						if e2 then
							refreshEntryColor(e2, plr)
						end
					end
				end
			end
		end
	end
end)

-- 透视渐变一直旋转：浅白高光在透视线上来回扫
task.spawn(function()
	local angle = 0
	while screenGui.Parent do
		local dt = task.wait(1 / 24)
		if ESP_GRADIENT and screenGui.Enabled then
			angle = (angle + dt * ESP_GRAD_SPEED) % 360
			local i = 1
			while i <= #espGradList do
				local item = espGradList[i]
				local g = item.g
				if g and g.Parent then
					g.Rotation = (angle + item.off) % 360
					i = i + 1
				else
					table.remove(espGradList, i)
				end
			end
		end
	end
end)

conn(Players.PlayerRemoving:Connect(function(player)
	local entry = tracked[player]
	if entry then
		clearBones(entry)
		tracked[player] = nil
	end
end))

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))
]==]
pcall(function()
	shared.ZAYU_UGLY_SRC = ZAYU_UGLY_SRC
	shared.ZAYU_LITE_SRC = ZAYU_LITE_SRC
	_G.ZAYU_UGLY_SRC = ZAYU_UGLY_SRC
	_G.ZAYU_LITE_SRC = ZAYU_LITE_SRC
end)
