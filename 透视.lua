local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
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

-- 前置声明（按钮回调里会调用）
local applyToggles
local applyNpcToggle
local refreshNpcAll

-- ================= UI =================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

-- 连接集中管理，关闭UI时统一断开
local connections = {}
local function conn(c)
	connections[#connections + 1] = c
	return c
end

-- 左下角弹窗容器
local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "NotifyContainer"
notifyContainer.AnchorPoint = Vector2.new(0, 1)
notifyContainer.Position = UDim2.new(0, 10, 1, -10)
notifyContainer.Size = UDim2.fromOffset(110, 150)
notifyContainer.BackgroundTransparency = 1
notifyContainer.ClipsDescendants = false
notifyContainer.Parent = screenGui

local notifyList = Instance.new("UIListLayout")
notifyList.Parent = notifyContainer
notifyList.SortOrder = Enum.SortOrder.LayoutOrder
notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifyList.Padding = UDim.new(0, 3)

local function playToggleSound()
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = 0.7
	s.PlayOnRemove = true
	s.Parent = screenGui
	s:Destroy()
end

-- 弹窗：从左向右滑入，消失时向左滑出
local function showNotify(text: string, color: Color3?)
	-- 外层占位槽由 UIListLayout 管理，内层负责动画
	local slot = Instance.new("Frame")
	slot.Size = UDim2.fromOffset(100, 18)
	slot.BackgroundTransparency = 1
	slot.Parent = notifyContainer

	local notifyGui = Instance.new("Frame")
	notifyGui.Size = UDim2.new(1, 0, 1, 0)
	notifyGui.Position = UDim2.new(0, -120, 0, 0)  -- 初始在屏幕左侧外
	notifyGui.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	notifyGui.BackgroundTransparency = 0.2
	notifyGui.BorderSizePixel = 0
	notifyGui.Parent = slot
	Instance.new("UICorner", notifyGui).CornerRadius = UDim.new(0, 3)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(2, 18)
	bar.BackgroundColor3 = color or Color3.fromRGB(0, 170, 255)
	bar.BorderSizePixel = 0
	bar.Parent = notifyGui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -8, 1, 0)
	label.Position = UDim2.fromOffset(5, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 8
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = notifyGui

	-- 从左往右滑入就位
	TweenService:Create(notifyGui, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.new(0, 0, 0, 0)}):Play()

	task.delay(1.5, function()
		TweenService:Create(notifyGui, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		TweenService:Create(label, TweenInfo.new(0.2), {TextTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		-- 向左滑出
		TweenService:Create(notifyGui, TweenInfo.new(0.2), {Position = UDim2.new(0, -120, 0, 0)}):Play()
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

-- 悬浮显示/隐藏按钮
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(40, 40)
toggleUiBtn.Position = UDim2.new(1, -50, 0, 170)
toggleUiBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
toggleUiBtn.Text = "≡"
toggleUiBtn.TextColor3 = Color3.new(1, 1, 1)
toggleUiBtn.Font = Enum.Font.GothamBold
toggleUiBtn.TextSize = 22
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(1, 0)
Instance.new("UIStroke", toggleUiBtn).Color = Color3.fromRGB(100, 100, 100)

-- 设置面板：两列布局
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.fromOffset(170, 105)
uiFrame.Position = UDim2.new(1, -178, 0, 15)
uiFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
uiFrame.BackgroundTransparency = 0.2
uiFrame.BorderSizePixel = 0
uiFrame.Active = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0, 5)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 18)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.Parent = uiFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 1, 0)
title.BackgroundTransparency = 1
title.Text = "lll透视"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 10
title.TextXAlignment = Enum.TextXAlignment.Left
title.Position = UDim2.new(0, 6, 0, 0)
title.Parent = titleBar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(16, 16)
minBtn.Position = UDim2.new(1, -34, 0, 1)
minBtn.BackgroundTransparency = 1
minBtn.Text = "-"
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.Parent = titleBar

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(16, 16)
closeBtn.Position = UDim2.new(1, -18, 0, 1)
closeBtn.BackgroundTransparency = 1
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 10
closeBtn.Parent = titleBar

local scrollFrame = Instance.new("ScrollingFrame")
scrollFrame.Size = UDim2.new(1, 0, 1, -18)
scrollFrame.Position = UDim2.new(0, 0, 0, 18)
scrollFrame.BackgroundTransparency = 1
scrollFrame.BorderSizePixel = 0
scrollFrame.ScrollBarThickness = 1
scrollFrame.ScrollBarImageColor3 = Color3.fromRGB(150, 150, 150)
scrollFrame.CanvasSize = UDim2.fromOffset(0, 4 * 20)
scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
scrollFrame.Parent = uiFrame

-- 两列按钮：col=0 左列，col=1 右列
local function createToggleBtn(text, col, row, default, callback)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.47, 0, 0, 18)
	btn.Position = UDim2.new(col == 0 and 0.03 or 0.5, 0, 0, row * 20)
	btn.BackgroundColor3 = default and Color3.fromRGB(50, 180, 90) or Color3.fromRGB(80, 80, 80)
	btn.Text = text .. ": " .. (default and "开" or "关")
	btn.TextColor3 = default and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 10
	btn.Parent = scrollFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 3)

	local state = default
	btn.MouseButton1Click:Connect(function()
		state = not state
		btn.Text = text .. ": " .. (state and "开" or "关")
		btn.BackgroundColor3 = state and Color3.fromRGB(50, 180, 90) or Color3.fromRGB(80, 80, 80)
		btn.TextColor3 = state and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		playToggleSound()
		showNotify(text .. (state and " 已开启" or " 已关闭"), state and Color3.fromRGB(50, 200, 100) or Color3.fromRGB(255, 80, 80))
		callback(state)
	end)
	return btn
end

createToggleBtn("骨骼透视", 0, 0, boneEnabled,      function(s) boneEnabled = s applyToggles() end)
createToggleBtn("2D方框",   1, 0, box2DEnabled,     function(s) box2DEnabled = s applyToggles() end)
createToggleBtn("名字显示", 0, 1, nameEnabled,      function(s) nameEnabled = s applyToggles() end)
createToggleBtn("模型高亮", 1, 1, highlightEnabled, function(s) highlightEnabled = s applyToggles() end)
createToggleBtn("血条显示", 0, 2, healthEnabled,     function(s) healthEnabled = s applyToggles() end)
createToggleBtn("天线连线", 1, 2, lineEnabled,       function(s) lineEnabled = s antennaOrb.Visible = s applyToggles() end)
createToggleBtn("距离显示", 0, 3, distEnabled,       function(s) distEnabled = s applyToggles() end)
createToggleBtn("NPC透视",  1, 3, npcEnabled,        function(s) npcEnabled = s applyNpcToggle() end)

toggleUiBtn.MouseButton1Click:Connect(function()
	uiFrame.Visible = not uiFrame.Visible
end)

-- 拖拽：InputEnded 复位，避免每次拖动累积 input.Changed 连接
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

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		uiFrame.Size = UDim2.fromOffset(170, 18)
		scrollFrame.Visible = false
		minBtn.Text = "+"
	else
		uiFrame.Size = UDim2.fromOffset(170, 105)
		scrollFrame.Visible = true
		minBtn.Text = "-"
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	screenGui:Destroy()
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

local tracked = {}

-- 开关变化时一次性应用到玩家条目（同时刷新NPC对应功能）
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

local function clearBones(entry)
	for _, line in entry.bones do line:Destroy() end
	entry.bones = {}
	if entry.pointer then entry.pointer:Destroy() entry.pointer = nil end
	if entry.box2DFrame then entry.box2DFrame:Destroy() entry.box2DFrame = nil end
	if entry.highlight then entry.highlight:Destroy() entry.highlight = nil end
	if entry.billboard then entry.billboard:Destroy() entry.billboard = nil end
	if entry.healthConn then entry.healthConn:Disconnect() entry.healthConn = nil end
end

local function createTag(character: Model, player: Player)
	local head = character:FindFirstChild("Head")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid then return end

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
	local head = entry.character:FindFirstChild("Head")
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

-- 屏幕外剔除：离屏较远时跳过全部骨骼投影计算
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

	for i, line in entry.bones do
		local link = BONE_LINKS[i]
		local a = char:FindFirstChild(link[1])
		local b = char:FindFirstChild(link[2])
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

-- 队伍/中立变化即时换色（事件驱动）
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

-- ================= NPC 透视逻辑（NPC镜像玩家功能开关） =================
local NPC_CREATE_DIST = NPC_MAX_DISTANCE          -- 500：进入即创建
local NPC_REMOVE_DIST = NPC_MAX_DISTANCE + 100   -- 600：超出才销毁（滞回防抖）
local NPC_CHECK_INTERVAL = 0.15
local MAX_HIGHLIGHTS = 30                        -- Highlight 渲染上限以内

-- 记录结构与玩家 entry 字段一致，直接复用 updateBones/updatePointer/updateBox2D
local npcRecords = {}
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

local function destroyNpcVisuals(model)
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

-- 是否需要NPC可视化：必须NPC透视开 且 至少一个玩家功能开
local function npcAnyFeatureOn()
	return npcEnabled and (nameEnabled or healthEnabled or distEnabled
		or boneEnabled or box2DEnabled or highlightEnabled or lineEnabled)
end

-- 按当前各功能开关设置NPC已有实例的静态可见性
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

-- 单次可见性检查：需要显示且在范围内→创建；不需要或超范围→销毁
local function npcVisibilityPass()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local createSq = NPC_CREATE_DIST * NPC_CREATE_DIST
	local removeSq = NPC_REMOVE_DIST * NPC_REMOVE_DIST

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
					if not npcAnyFeatureOn() or distSq > removeSq then
						destroyNpcVisuals(model)
					end
				elseif npcAnyFeatureOn() and distSq <= createSq then
					createNpcVisuals(model, rec, anchor)
				end
			end
		end
	end
end

-- 任何开关变化：更新NPC已有实例 + 立即创建/销毁范围内NPC
refreshNpcAll = function()
	for _, rec in pairs(npcRecords) do
		if rec.visuals then
			applyNpcStaticStates(rec)
		end
	end
	npcVisibilityPass()
end
applyNpcToggle = refreshNpcAll

-- 初始扫描：只找 Humanoid，分片执行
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

-- 新增 Humanoid / 带Humanoid的Model 即登记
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

-- 定时补充：CurrentRooms 房间内容（实体按房间加载）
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

-- 节流循环：玩家移动时按需创建/销毁
local npcCheckAccum = 0
conn(RunService.Heartbeat:Connect(function(dt)
	npcCheckAccum += dt
	if npcCheckAccum < NPC_CHECK_INTERVAL then return end
	npcCheckAccum = 0
	npcVisibilityPass()
end))

-- ================= 统一渲染（玩家 + NPC） =================
conn(RunService.RenderStepped:Connect(function()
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

	-- NPC 动态渲染：复用玩家同一套函数，NPC透视关则全部跳过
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

-- 玩家离开时清理，防止条目残留
conn(Players.PlayerRemoving:Connect(function(player)
	local entry = tracked[player]
	if entry then
		clearBones(entry)
		tracked[player] = nil
	end
end))

-- 关闭UI时统一断开全部连接
conn(screenGui.Destroying:Connect(function()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
end))
