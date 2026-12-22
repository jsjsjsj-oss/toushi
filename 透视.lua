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

local function isAlly(player: Player): boolean
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local function colorFor(player: Player): Color3
	return isAlly(player) and ALLY_COLOR or ENEMY_COLOR
end

-- 前置声明
local applyToggles
local applyNpcToggle
local refreshNpcAll
local updateFooter
local tracked = {}
local npcRecords = {}
local clearBones
local destroyNpcVisuals

-- ================= UI =================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP"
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

-- ============ UI 音效（本地播放）============
local function playSound(id, volume, speed)
	local s = Instance.new("Sound")
	s.Name = "ESP_UI_SFX"
	s.SoundId = id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	SoundService:PlayLocalSound(s)
	s.Ended:Connect(function()
		if s.Parent then s:Destroy() end
	end)
	task.delay(3, function()
		if s.Parent then s:Destroy() end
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
	-- 执行成功/弹窗出现时使用更清晰的双段提示音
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

-- 关闭前：把所有功能全部关掉并清干净
local function disableAllFeatures()
	boneEnabled = false
	box2DEnabled = false
	nameEnabled = false
	highlightEnabled = false
	healthEnabled = false
	lineEnabled = false
	distEnabled = false
	npcEnabled = false

	if antennaOrb then antennaOrb.Visible = false end

	-- 清玩家身上的全部可视化
	for player, entry in pairs(tracked) do
		clearBones(entry)
		tracked[player] = nil
	end
	-- 清 NPC 身上的全部可视化
	for model in pairs(npcRecords) do
		destroyNpcVisuals(model)
	end
	if typeof(updateFooter) == "function" then updateFooter() end
end

-- ============ 左下角弹窗 ============
local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "NotifyContainer"
notifyContainer.AnchorPoint = Vector2.new(0, 1)
notifyContainer.Position = UDim2.new(0, 10, 1, -10)
notifyContainer.Size = UDim2.fromOffset(120, 150)
notifyContainer.BackgroundTransparency = 1
notifyContainer.ClipsDescendants = false
notifyContainer.Parent = screenGui

local notifyList = Instance.new("UIListLayout")
notifyList.Parent = notifyContainer
notifyList.SortOrder = Enum.SortOrder.LayoutOrder
notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifyList.Padding = UDim.new(0, 4)

local function showNotify(text: string, color: Color3?)
	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(150, 26)
	slot.BackgroundTransparency = 1
	slot.Parent = notifyContainer

	local notifyGui = Instance.new("Frame")
	notifyGui.Size = UDim2.new(1, 0, 1, 0)
	notifyGui.Position = UDim2.new(0, -170, 0, 0)
	notifyGui.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
	notifyGui.BackgroundTransparency = 0.15
	notifyGui.BorderSizePixel = 0
	notifyGui.Parent = slot
	Instance.new("UICorner", notifyGui).CornerRadius = UDim.new(0, 6)
	local nStroke = Instance.new("UIStroke", notifyGui)
	nStroke.Color = Color3.fromRGB(80, 90, 120)
	nStroke.Thickness = 1
	nStroke.Transparency = 0.55

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(4, 26)
	bar.BackgroundColor3 = color or Color3.fromRGB(0, 170, 255)
	bar.BorderSizePixel = 0
	bar.Parent = notifyGui
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -10, 1, 0)
	label.Position = UDim2.fromOffset(7, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.fromRGB(235, 238, 248)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 11
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = notifyGui

	TweenService:Create(notifyGui, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	task.delay(1.5, function()
		TweenService:Create(notifyGui, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		TweenService:Create(label, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		TweenService:Create(nStroke, TweenInfo.new(0.2), {Transparency = 1}):Play()
		TweenService:Create(notifyGui, TweenInfo.new(0.2), {Position = UDim2.new(0, -170, 0, 0)}):Play()
		task.wait(0.2)
		slot:Destroy()
	end)
end

-- 顶部中央圆球
local antennaOrb = Instance.new("Frame")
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

-- ============ 主面板 ============
local PANEL_W = 218
local HEADER_H = 46
local ROW_H = 32
local ROWS = 8
local PANEL_H = HEADER_H + ROWS * ROW_H + 30

local uiFrame = Instance.new("Frame")
uiFrame.Name = "Panel"
uiFrame.Size = UDim2.fromOffset(PANEL_W, PANEL_H)
uiFrame.Position = UDim2.new(1, -PANEL_W - 10, 0, 14)
uiFrame.BackgroundColor3 = Color3.fromRGB(7, 9, 20)
uiFrame.BackgroundTransparency = 0.12
uiFrame.BorderSizePixel = 0
uiFrame.Active = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0, 18)

local panelGrad = Instance.new("UIGradient", uiFrame)
panelGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(27, 24, 57)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(12, 14, 32)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 7, 17)),
})
panelGrad.Rotation = 105

local panelStroke = Instance.new("UIStroke", uiFrame)
panelStroke.Color = Color3.fromRGB(116, 91, 255)
panelStroke.Thickness = 1.7
panelStroke.Transparency = 0.08

local uiScale = Instance.new("UIScale", uiFrame)
uiScale.Scale = 0.95
task.defer(function()
	TweenService:Create(uiScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	TweenService:Create(uiFrame, TweenInfo.new(0.32), {BackgroundTransparency = 0.04}):Play()
end)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, HEADER_H)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.Parent = uiFrame

local accent = Instance.new("Frame")
accent.Size = UDim2.fromOffset(4, 19)
accent.Position = UDim2.fromOffset(12, 14)
accent.BackgroundColor3 = Color3.fromRGB(155, 104, 255)
accent.BorderSizePixel = 0
accent.Parent = titleBar
Instance.new("UICorner", accent).CornerRadius = UDim.new(1, 0)
local accGrad = Instance.new("UIGradient", accent)
accGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(155, 104, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 210, 255)),
})
accGrad.Rotation = 90

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -82, 1, 0)
title.Position = UDim2.fromOffset(24, 1)
title.BackgroundTransparency = 1
title.Text = "♡ FSWGGG  |  筷子透视"
title.TextColor3 = Color3.fromRGB(240, 243, 252)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = titleBar

local subtitle = Instance.new("TextLabel")
subtitle.Size = UDim2.new(1, -82, 0, 11)
subtitle.Position = UDim2.fromOffset(24, 27)
subtitle.BackgroundTransparency = 1
subtitle.Text = "筷 子  少 羽 E S P"
subtitle.TextColor3 = Color3.fromRGB(127, 151, 205)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 8
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = titleBar

local function makeHeaderBtn(text, offset, normalBg, hoverBg, normalTxt, hoverTxt)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(20, 20)
	b.Position = UDim2.new(1, offset, 0, 9)
	b.BackgroundColor3 = normalBg
	b.Text = text
	b.TextColor3 = normalTxt
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.AutoButtonColor = false
	b.Parent = titleBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
	b.MouseEnter:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.14), {BackgroundColor3 = hoverBg, TextColor3 = hoverTxt}):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(b, TweenInfo.new(0.14), {BackgroundColor3 = normalBg, TextColor3 = normalTxt}):Play()
	end)
	return b
end

local minBtn = makeHeaderBtn("–", -48, Color3.fromRGB(25, 25, 60), Color3.fromRGB(66, 76, 100),
	Color3.fromRGB(180, 190, 210), Color3.fromRGB(255, 255, 255))
local closeBtn = makeHeaderBtn("×", -26, Color3.fromRGB(56, 30, 38), Color3.fromRGB(128, 42, 58),
	Color3.fromRGB(238, 128, 144), Color3.fromRGB(255, 255, 255))

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -20, 0, 1)
divider.Position = UDim2.new(0, 10, 0, HEADER_H)
divider.BackgroundColor3 = Color3.fromRGB(142, 105, 255)
divider.BackgroundTransparency = 0.6
divider.BorderSizePixel = 0
divider.Parent = uiFrame
local divGrad = Instance.new("UIGradient", divider)
divGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.3),
	NumberSequenceKeypoint.new(1, 1),
})

local rowsFrame = Instance.new("Frame")
rowsFrame.Size = UDim2.new(1, 0, 1, -(HEADER_H + 22))
rowsFrame.Position = UDim2.new(0, 0, 0, HEADER_H + 4)
rowsFrame.BackgroundTransparency = 1
rowsFrame.Parent = uiFrame

-- 记录所有开关的“复位”函数，关闭时用来把 UI 也复位（视觉一致）
local allSwitches = {}

local function createToggleBtn(text, row, default, callback)
	local rowBtn = Instance.new("TextButton")
	rowBtn.Size = UDim2.new(1, -16, 0, 24)
	rowBtn.Position = UDim2.new(0, 8, 0, row * ROW_H)
	rowBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	rowBtn.BackgroundTransparency = 0.91
	rowBtn.BorderSizePixel = 0
	rowBtn.Text = ""
	rowBtn.AutoButtonColor = false
	rowBtn.Parent = rowsFrame
	Instance.new("UICorner", rowBtn).CornerRadius = UDim.new(0, 7)

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(6, 6)
	dot.Position = UDim2.new(0, 9, 0.5, -3)
	dot.BackgroundColor3 = Color3.fromRGB(90, 98, 118)
	dot.BorderSizePixel = 0
	dot.Parent = rowBtn
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -62, 1, 0)
	nameLbl.Position = UDim2.fromOffset(22, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = text
	nameLbl.TextColor3 = Color3.fromRGB(200, 208, 224)
	nameLbl.Font = Enum.Font.GothamMedium
	nameLbl.TextSize = 12
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = rowBtn

	local track = Instance.new("Frame")
	track.Size = UDim2.fromOffset(36, 18)
	track.Position = UDim2.new(1, -46, 0.5, -9)
	track.BackgroundColor3 = Color3.fromRGB(56, 62, 82)
	track.BorderSizePixel = 0
	track.Parent = rowBtn
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
	local trackStroke = Instance.new("UIStroke", track)
	trackStroke.Color = Color3.fromRGB(88, 96, 124)
	trackStroke.Thickness = 1
	trackStroke.Transparency = 0.5

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(14, 14)
	knob.Position = UDim2.fromOffset(2, 2)
	knob.BackgroundColor3 = Color3.fromRGB(190, 196, 214)
	knob.BorderSizePixel = 0
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
	local knobStroke = Instance.new("UIStroke", knob)
	knobStroke.Color = Color3.fromRGB(255, 255, 255)
	knobStroke.Thickness = 1
	knobStroke.Transparency = 0.65

	local state = default
	local ON = Color3.fromRGB(75, 205, 255)
	local OFF_TRACK = Color3.fromRGB(35, 35, 62)
	local ON_TRACK = Color3.fromRGB(57, 40, 115)

	local function applyState(animate)
		local ti = animate and TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) or TweenInfo.new(0)
		TweenService:Create(knob, ti, {
			Position = state and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2),
			BackgroundColor3 = state and Color3.fromRGB(240, 255, 248) or Color3.fromRGB(190, 196, 214),
		}):Play()
		TweenService:Create(track, ti, {BackgroundColor3 = state and ON_TRACK or OFF_TRACK}):Play()
		TweenService:Create(trackStroke, ti, {Color = state and ON or Color3.fromRGB(88, 96, 124)}):Play()
		TweenService:Create(dot, ti, {BackgroundColor3 = state and ON or Color3.fromRGB(90, 98, 118)}):Play()
		TweenService:Create(nameLbl, ti, {
			TextColor3 = state and Color3.fromRGB(236, 245, 240) or Color3.fromRGB(200, 208, 224),
		}):Play()
		TweenService:Create(rowBtn, ti, {
			BackgroundColor3 = state and Color3.fromRGB(48, 38, 103) or Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = state and 0.78 or 0.91,
		}):Play()
	end

	allSwitches[#allSwitches + 1] = function()
		state = false
		applyState(false)
	end

	rowBtn.MouseButton1Click:Connect(function()
		state = not state
		applyState(true)
		playToggleSound()
		showNotify(text .. (state and " 已开启" or " 已关闭"), state and ON or Color3.fromRGB(255, 90, 100))
		callback(state)
		updateFooter()
	end)

	rowBtn.MouseEnter:Connect(function()
		TweenService:Create(rowBtn, TweenInfo.new(0.12), {BackgroundTransparency = 0.88}):Play()
	end)
	rowBtn.MouseLeave:Connect(function()
		TweenService:Create(rowBtn, TweenInfo.new(0.12), {BackgroundTransparency = state and 0.78 or 0.91}):Play()
	end)

	applyState(false)
	return rowBtn
end

createToggleBtn("骨骼透视", 0, boneEnabled,      function(s) boneEnabled = s applyToggles() end)
createToggleBtn("2D 方框",  1, box2DEnabled,     function(s) box2DEnabled = s applyToggles() end)
createToggleBtn("名字显示", 2, nameEnabled,      function(s) nameEnabled = s applyToggles() end)
createToggleBtn("血条显示", 3, healthEnabled,    function(s) healthEnabled = s applyToggles() end)
createToggleBtn("模型高亮", 4, highlightEnabled, function(s) highlightEnabled = s applyToggles() end)
createToggleBtn("天线连线", 5, lineEnabled,       function(s) lineEnabled = s antennaOrb.Visible = s applyToggles() end)
createToggleBtn("距离显示", 6, distEnabled,       function(s) distEnabled = s applyToggles() end)
createToggleBtn("NPC 透视",  7, npcEnabled,       function(s) npcEnabled = s applyNpcToggle() end)

local footer = Instance.new("TextLabel")
footer.Size = UDim2.new(1, -20, 0, 14)
footer.Position = UDim2.new(0, 10, 1, -20)
footer.BackgroundTransparency = 1
footer.Text = ""
footer.TextColor3 = Color3.fromRGB(120, 132, 155)
footer.Font = Enum.Font.Gotham
footer.TextSize = 10
footer.TextXAlignment = Enum.TextXAlignment.Left
footer.Parent = uiFrame

updateFooter = function()
	local n = 0
	if boneEnabled then n += 1 end
	if box2DEnabled then n += 1 end
	if nameEnabled then n += 1 end
	if highlightEnabled then n += 1 end
	if healthEnabled then n += 1 end
	if lineEnabled then n += 1 end
	if distEnabled then n += 1 end
	if npcEnabled then n += 1 end
	footer.Text = ("已开启 %d / 8"):format(n)
end
updateFooter()

-- 悬浮按钮
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(48, 48)
toggleUiBtn.Position = UDim2.new(1, -54, 0, PANEL_H + 30)
toggleUiBtn.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
toggleUiBtn.Text = "ESP"
toggleUiBtn.TextColor3 = Color3.fromRGB(174, 154, 255)
toggleUiBtn.Font = Enum.Font.GothamBold
toggleUiBtn.TextSize = 14
toggleUiBtn.AutoButtonColor = false
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(1, 0)
local tgStroke = Instance.new("UIStroke", toggleUiBtn)
tgStroke.Color = Color3.fromRGB(142, 105, 255)
tgStroke.Thickness = 1.5
tgStroke.Transparency = 0.35
local tgGrad = Instance.new("UIGradient", toggleUiBtn)
tgGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(45, 34, 86)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 10, 22)),
})
tgGrad.Rotation = 90
local tgScale = Instance.new("UIScale", toggleUiBtn)

toggleUiBtn.MouseEnter:Connect(function()
	TweenService:Create(tgScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.08}):Play()
end)
toggleUiBtn.MouseLeave:Connect(function()
	TweenService:Create(tgScale, TweenInfo.new(0.15), {Scale = 1}):Play()
end)

toggleUiBtn.MouseButton1Click:Connect(function()
	uiFrame.Visible = not uiFrame.Visible
	playPanelToggleSound(uiFrame.Visible)
	if uiFrame.Visible then
		uiFrame.BackgroundTransparency = 0.12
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
makeDraggable(toggleUiBtn, toggleUiBtn)

-- 最小化：带音效
local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	playMinimizeSound(minimized)
	if minimized then
		rowsFrame.Visible = false
		footer.Visible = false
		TweenService:Create(uiFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(PANEL_W, HEADER_H)}):Play()
		minBtn.Text = "+"
	else
		rowsFrame.Visible = true
		footer.Visible = true
		TweenService:Create(uiFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(PANEL_W, PANEL_H)}):Play()
		minBtn.Text = "–"
	end
end)

-- 关闭：先关掉全部功能 + 清场，再放关闭音效并销毁 UI
closeBtn.MouseButton1Click:Connect(function()
	for _, reset in ipairs(allSwitches) do
		reset()
	end
	disableAllFeatures()
	playCloseSound()
	TweenService:Create(uiScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0.8}):Play()
	TweenService:Create(uiFrame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
	TweenService:Create(panelStroke, TweenInfo.new(0.22), {Transparency = 1}):Play()
	task.delay(0.28, function()
		screenGui:Destroy()
	end)
end)

-- ================= 玩家透视逻辑 =================
local BONE_LINKS = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"}, {"UpperTorso", "LeftUpperArm"},
	{"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"}, {"UpperTorso", "RightUpperArm"},
	{"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"}, {"LowerTorso", "LeftUpperLeg"},
	{"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"}, {"LowerTorso", "RightUpperLeg"},
	{"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"}, {"Head", "Torso"},
	{"Torso", "Left Arm"}, {"Torso", "Right Arm"}, {"Torso", "Left Leg"}, {"Torso", "Right Leg"}
}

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

local function refreshEntryColor(entry, player)
	local newColor = colorFor(player)
	if entry.color == newColor then return end
	entry.color = newColor
	if entry.nameLabel then entry.nameLabel.TextColor3 = newColor end
	if entry.barFill then entry.barFill.BackgroundColor3 = newColor end
	if entry.highlight then
		entry.highlight.FillColor = newColor
		entry.highlight.OutlineColor = newColor
	end
	if entry.pointer then entry.pointer.BackgroundColor3 = newColor end
	if entry.box2DFrame then
		local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
		if stroke then stroke.Color = newColor end
	end
	for _, line in entry.bones do
		line.BackgroundColor3 = newColor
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
	nameLabel.TextColor3 = color
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard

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

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = color
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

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
	pointer.BackgroundColor3 = color
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = color
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2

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
end

local function ensureBones(entry)
	while #entry.bones < #BONE_LINKS do
		local line = Instance.new("Frame")
		line.Name = "BoneLine"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = entry.color
		line.BackgroundTransparency = LINE_TRANSPARENCY
		line.BorderSizePixel = 0
		line.ZIndex = 10
		line.Visible = false
		line.Parent = screenGui
		entry.bones[#entry.bones + 1] = line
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
	local cached = entry.boneParts
	local refresh = not cached or #cached ~= #BONE_LINKS

	if not refresh then
		for i = 1, #BONE_LINKS do
			local pair = cached[i]
			local link = BONE_LINKS[i]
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
		cached = table.create(#BONE_LINKS)
		for i, link in ipairs(BONE_LINKS) do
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

-- ================= NPC 透视逻辑 =================
local NPC_CREATE_DIST = NPC_MAX_DISTANCE
local NPC_REMOVE_DIST = NPC_MAX_DISTANCE + 100
local NPC_CHECK_INTERVAL = 0.15
local MAX_HIGHLIGHTS = 30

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
		highlight.FillColor = NPC_COLOR
		highlight.FillTransparency = 0.75
		highlight.OutlineColor = NPC_COLOR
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
	nameLabel.TextColor3 = NPC_COLOR
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard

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

	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.new(0.15, 0, 0, 24)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = NPC_COLOR
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	local pointer = Instance.new("Frame")
	pointer.Name = "NPC_AntennaLine"
	pointer.AnchorPoint = Vector2.new(0.5, 0.5)
	pointer.BackgroundColor3 = NPC_COLOR
	pointer.BackgroundTransparency = LINE_TRANSPARENCY
	pointer.BorderSizePixel = 0
	pointer.ZIndex = 40
	pointer.Visible = false
	pointer.Parent = screenGui

	local box2DFrame = Instance.new("Frame")
	box2DFrame.Name = "NPC_Box2DFrame"
	box2DFrame.BackgroundTransparency = 1
	box2DFrame.BorderSizePixel = 0
	box2DFrame.ZIndex = 5
	box2DFrame.Visible = false
	box2DFrame.Parent = screenGui

	local boxStroke = Instance.new("UIStroke", box2DFrame)
	boxStroke.Color = NPC_COLOR
	boxStroke.Thickness = 1
	boxStroke.Transparency = 0.2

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
	rec.color = NPC_COLOR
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
			applyNpcStaticStates(rec)
		end
	end
	npcVisibilityPass()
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

-- ================= 统一渲染 =================
conn(RunService.RenderStepped:Connect(function()
	if not (distEnabled or boneEnabled or lineEnabled or box2DEnabled) then
		return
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

-- ================= 玩家加载 =================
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

conn(Players.PlayerRemoving:Connect(function(player)
	local entry = tracked[player]
	if entry then
		clearBones(entry)
		tracked[player] = nil
	end
end))

task.delay(3, function()
	local n = 0
	for _ in pairs(tracked) do n += 1 end
	print("[筷子透视] 追踪玩家数:", n, "| 名字:", nameEnabled, "| 血条:", healthEnabled)
end)

conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))
-- ================= 通知弹窗 =================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NotifyGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.AnchorPoint = Vector2.new(1, 1)
container.Position = UDim2.new(1, -12, 1, -75)   -- 右下角
container.Size = UDim2.fromOffset(250, 300)
container.BackgroundTransparency = 1
container.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Parent = container
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 6)

local function notify(title, message, duration, color)
	playStartupSound()
	title = title or "提示"
	message = message or ""
	duration = duration or 3
	color = color or Color3.fromRGB(142, 105, 255)

	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(250, 56)
	slot.BackgroundTransparency = 1
	slot.Parent = container

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(1, 40, 0, 0)   -- 初始在屏幕右侧外
	frame.BackgroundColor3 = Color3.fromRGB(9, 11, 25)
	frame.BorderSizePixel = 0
	frame.Parent = slot
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local popupStroke = Instance.new("UIStroke", frame)
	popupStroke.Color = Color3.fromRGB(125, 100, 255)
	popupStroke.Thickness = 1
	popupStroke.Transparency = 0.3

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 1, -10)
	bar.Position = UDim2.new(0, 5, 0, 5)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = frame
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -24, 0, 18)
	titleLbl.Position = UDim2.fromOffset(16, 9)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240, 243, 250)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = frame

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Size = UDim2.new(1, -24, 0, 24)
	msgLbl.Position = UDim2.fromOffset(16, 28)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Text = message
	msgLbl.TextColor3 = Color3.fromRGB(165, 172, 188)
	msgLbl.Font = Enum.Font.Gotham
	msgLbl.TextSize = 10
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextWrapped = true
	msgLbl.Parent = frame

	-- 从右滑入
	TweenService:Create(frame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	-- 到时间滑走 + 淡出
	task.delay(duration, function()
		TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(1, 40, 0, 0)}):Play()
		TweenService:Create(frame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		TweenService:Create(msgLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		task.wait(0.25)
		slot:Destroy()
	end)
end

-- ============ 演示：执行后 1 秒弹出 ============
task.delay(0.5, function()
	notify("筷子透视", "弹窗加载成功", 3, Color3.fromRGB(52, 211, 153))
end)
-- ================= 通知弹窗 =================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NotifyGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.AnchorPoint = Vector2.new(1, 1)
container.Position = UDim2.new(1, -12, 1, -180)   -- 右下角
container.Size = UDim2.fromOffset(250, 300)
container.BackgroundTransparency = 1
container.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Parent = container
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 6)

local function notify(title, message, duration, color)
	playStartupSound()
	title = title or "提示"
	message = message or ""
	duration = duration or 3
	color = color or Color3.fromRGB(142, 105, 255)

	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(250, 56)
	slot.BackgroundTransparency = 1
	slot.Parent = container

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(1, 40, 0, 0)   -- 初始在屏幕右侧外
	frame.BackgroundColor3 = Color3.fromRGB(9, 11, 25)
	frame.BorderSizePixel = 0
	frame.Parent = slot
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local popupStroke = Instance.new("UIStroke", frame)
	popupStroke.Color = Color3.fromRGB(125, 100, 255)
	popupStroke.Thickness = 1
	popupStroke.Transparency = 0.3

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 1, -10)
	bar.Position = UDim2.new(0, 5, 0, 5)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = frame
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -24, 0, 18)
	titleLbl.Position = UDim2.fromOffset(16, 9)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240, 243, 250)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = frame

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Size = UDim2.new(1, -24, 0, 24)
	msgLbl.Position = UDim2.fromOffset(16, 28)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Text = message
	msgLbl.TextColor3 = Color3.fromRGB(165, 172, 188)
	msgLbl.Font = Enum.Font.Gotham
	msgLbl.TextSize = 10
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextWrapped = true
	msgLbl.Parent = frame

	-- 从右滑入
	TweenService:Create(frame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	-- 到时间滑走 + 淡出
	task.delay(duration, function()
		TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(1, 40, 0, 0)}):Play()
		TweenService:Create(frame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		TweenService:Create(msgLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		task.wait(0.25)
		slot:Destroy()
	end)
end

task.delay(1, function()
	notify("OCTD分区已上传至服务器请加频道获取", "开挂就要坐牢哪有小孩天天哭哪有努力天天输明天的太阳照样升起生活还是要继续加油努力干我们的生活会不一般", 3, Color3.fromRGB(52, 211, 153))
end)
-- ================= 通知弹窗 =================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NotifyGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.AnchorPoint = Vector2.new(1, 1)
container.Position = UDim2.new(1, -12, 1, -128)   -- 右下角
container.Size = UDim2.fromOffset(250, 300)
container.BackgroundTransparency = 1
container.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Parent = container
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 6)

local function notify(title, message, duration, color)
	playStartupSound()
	title = title or "提示"
	message = message or ""
	duration = duration or 3
	color = color or Color3.fromRGB(142, 105, 255)

	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(250, 56)
	slot.BackgroundTransparency = 1
	slot.Parent = container

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(1, 40, 0, 0)   -- 初始在屏幕右侧外
	frame.BackgroundColor3 = Color3.fromRGB(9, 11, 25)
	frame.BorderSizePixel = 0
	frame.Parent = slot
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local popupStroke = Instance.new("UIStroke", frame)
	popupStroke.Color = Color3.fromRGB(125, 100, 255)
	popupStroke.Thickness = 1
	popupStroke.Transparency = 0.3

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 1, -10)
	bar.Position = UDim2.new(0, 5, 0, 5)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = frame
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -24, 0, 18)
	titleLbl.Position = UDim2.fromOffset(16, 9)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240, 243, 250)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = frame

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Size = UDim2.new(1, -24, 0, 24)
	msgLbl.Position = UDim2.fromOffset(16, 28)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Text = message
	msgLbl.TextColor3 = Color3.fromRGB(165, 172, 188)
	msgLbl.Font = Enum.Font.Gotham
	msgLbl.TextSize = 10
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextWrapped = true
	msgLbl.Parent = frame

	-- 从右滑入
	TweenService:Create(frame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	-- 到时间滑走 + 淡出
	task.delay(duration, function()
		TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(1, 40, 0, 0)}):Play()
		TweenService:Create(frame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		TweenService:Create(msgLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		task.wait(0.25)
		slot:Destroy()
	end)
end

-- ============ 演示：执行后 0.5 秒弹出 ============
task.delay(0.7, function()
	notify("筷子透视", "功能加载成功", 3, Color3.fromRGB(52, 211, 153))
end)
-- ================= 通知弹窗 =================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NotifyGui"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local container = Instance.new("Frame")
container.AnchorPoint = Vector2.new(1, 1)
container.Position = UDim2.new(1, -12, 1, -232)   -- 右下角
container.Size = UDim2.fromOffset(250, 300)
container.BackgroundTransparency = 1
container.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Parent = container
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Padding = UDim.new(0, 6)

local function notify(title, message, duration, color)
	playStartupSound()
	title = title or "提示"
	message = message or ""
	duration = duration or 3
	color = color or Color3.fromRGB(142, 105, 255)

	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(250, 56)
	slot.BackgroundTransparency = 1
	slot.Parent = container

	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.Position = UDim2.new(1, 40, 0, 0)   -- 初始在屏幕右侧外
	frame.BackgroundColor3 = Color3.fromRGB(9, 11, 25)
	frame.BorderSizePixel = 0
	frame.Parent = slot
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
	local popupStroke = Instance.new("UIStroke", frame)
	popupStroke.Color = Color3.fromRGB(125, 100, 255)
	popupStroke.Thickness = 1
	popupStroke.Transparency = 0.3

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 3, 1, -10)
	bar.Position = UDim2.new(0, 5, 0, 5)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = frame
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -24, 0, 18)
	titleLbl.Position = UDim2.fromOffset(16, 9)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240, 243, 250)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 12
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Parent = frame

	local msgLbl = Instance.new("TextLabel")
	msgLbl.Size = UDim2.new(1, -24, 0, 24)
	msgLbl.Position = UDim2.fromOffset(16, 28)
	msgLbl.BackgroundTransparency = 1
	msgLbl.Text = message
	msgLbl.TextColor3 = Color3.fromRGB(165, 172, 188)
	msgLbl.Font = Enum.Font.Gotham
	msgLbl.TextSize = 10
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextYAlignment = Enum.TextYAlignment.Top
	msgLbl.TextWrapped = true
	msgLbl.Parent = frame

	-- 从右滑入
	TweenService:Create(frame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	-- 到时间滑走 + 淡出
	task.delay(duration, function()
		TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = UDim2.new(1, 40, 0, 0)}):Play()
		TweenService:Create(frame, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.22), {BackgroundTransparency = 1}):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		TweenService:Create(msgLbl, TweenInfo.new(0.22), {TextTransparency = 1}):Play()
		task.wait(0.25)
		slot:Destroy()
	end)
end

-- ============ 演示：执行后 3秒弹出 ============
task.delay(3, function()
	notify("筷子透视", "全部加载成功共三秒", 3, Color3.fromRGB(52, 211, 153))
end)
