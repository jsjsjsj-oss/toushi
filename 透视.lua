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
local NPC_SCAN_INTERVAL = 0.1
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
local npcEnabled = false -- 默认关闭

local function isAlly(player: Player): boolean
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local function colorFor(player: Player): Color3
	return isAlly(player) and ALLY_COLOR or ENEMY_COLOR
end

-- ================= UI =================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

-- 左下角弹窗容器
local notifyContainer = Instance.new("Frame")
notifyContainer.Name = "NotifyContainer"
notifyContainer.AnchorPoint = Vector2.new(0, 1)
notifyContainer.Position = UDim2.new(0, 10, 1, -10)
notifyContainer.Size = UDim2.fromOffset(150, 200)
notifyContainer.BackgroundTransparency = 1
notifyContainer.Parent = screenGui

local notifyList = Instance.new("UIListLayout")
notifyList.Parent = notifyContainer
notifyList.SortOrder = Enum.SortOrder.LayoutOrder
notifyList.VerticalAlignment = Enum.VerticalAlignment.Bottom
notifyList.Padding = UDim.new(0, 4)

local function playToggleSound()
	local s = Instance.new("Sound")
	s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
	s.Volume = 0.7
	s.Parent = screenGui
	s:Play()
	task.delay(1, function()
		s:Destroy()
	end)
end

local function showNotify(text: string, color: Color3?)
	local notifyGui = Instance.new("Frame")
	notifyGui.Size = UDim2.fromOffset(135, 24)
	notifyGui.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	notifyGui.BackgroundTransparency = 0.2
	notifyGui.BorderSizePixel = 0
	notifyGui.Parent = notifyContainer
	Instance.new("UICorner", notifyGui).CornerRadius = UDim.new(0, 4)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(3, 24)
	bar.BackgroundColor3 = color or Color3.fromRGB(0, 170, 255)
	bar.BorderSizePixel = 0
	bar.Parent = notifyGui

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -12, 1, 0)
	label.Position = UDim2.fromOffset(8, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 10
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = notifyGui

	task.delay(1.6, function()
		TweenService:Create(notifyGui, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
		TweenService:Create(label, TweenInfo.new(0.25), {TextTransparency = 1}):Play()
		TweenService:Create(bar, TweenInfo.new(0.25), {BackgroundTransparency = 1}):Play()
		task.wait(0.25)
		notifyGui:Destroy()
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
antennaOrb.Parent = screenGui
Instance.new("UICorner", antennaOrb).CornerRadius = UDim.new(1, 0)
local oStroke = Instance.new("UIStroke", antennaOrb)
oStroke.Color = Color3.new(1, 1, 1)
oStroke.Thickness = 2

-- 悬浮显示/隐藏按钮
local toggleUiBtn = Instance.new("TextButton")
toggleUiBtn.Size = UDim2.fromOffset(36, 36)
toggleUiBtn.Position = UDim2.new(1, -50, 0, 200)
toggleUiBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
toggleUiBtn.Text = "≡"
toggleUiBtn.TextColor3 = Color3.new(1, 1, 1)
toggleUiBtn.Font = Enum.Font.GothamBold
toggleUiBtn.TextSize = 20
toggleUiBtn.Parent = screenGui
Instance.new("UICorner", toggleUiBtn).CornerRadius = UDim.new(1, 0)
Instance.new("UIStroke", toggleUiBtn).Color = Color3.fromRGB(100, 100, 100)

-- 设置面板
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.fromOffset(150, 240)
uiFrame.Position = UDim2.new(1, -160, 0, 20)
uiFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
uiFrame.BackgroundTransparency = 0.2
uiFrame.BorderSizePixel = 0
uiFrame.Active = true
uiFrame.Parent = screenGui
Instance.new("UICorner", uiFrame).CornerRadius = UDim.new(0, 6)

local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 24)
titleBar.BackgroundTransparency = 1
titleBar.Active = true
titleBar.Parent = uiFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 1, 0)
title.BackgroundTransparency = 1
title.Text = "lll透视"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.TextXAlignment = Enum.TextXAlignment.Left
title.Position = UDim2.new(0, 10, 0, 0)
title.Parent = titleBar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(24, 24)
minBtn.Position = UDim2.new(1, -48, 0, 0)
minBtn.BackgroundTransparency = 1
minBtn.Text = "-"
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 18
minBtn.Parent = titleBar

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(24, 24)
closeBtn.Position = UDim2.new(1, -24, 0, 0)
closeBtn.BackgroundTransparency = 1
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.Parent = titleBar

local scrollFrame = Instance.new("ScrollingFrame")
scrollFrame.Size = UDim2.new(1, 0, 1, -26)
scrollFrame.Position = UDim2.new(0, 0, 0, 26)
scrollFrame.BackgroundTransparency = 1
scrollFrame.BorderSizePixel = 0
scrollFrame.ScrollBarThickness = 2
scrollFrame.ScrollBarImageColor3 = Color3.fromRGB(150, 150, 150)
scrollFrame.CanvasSize = UDim2.fromOffset(0, 8 * 27)
scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
scrollFrame.Parent = uiFrame

local function createToggleBtn(text, y, default, callback)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9, 0, 0, 24)
	btn.Position = UDim2.new(0.05, 0, 0, y)
	btn.BackgroundColor3 = default and Color3.fromRGB(50, 180, 90) or Color3.fromRGB(80, 80, 80)
	btn.Text = text .. ": " .. (default and "开" or "关")
	btn.TextColor3 = default and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Parent = scrollFrame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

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

createToggleBtn("骨骼透视", 0, boneEnabled, function(s) boneEnabled = s end)
createToggleBtn("2D方框", 27, box2DEnabled, function(s) box2DEnabled = s end)
createToggleBtn("名字显示", 54, nameEnabled, function(s) nameEnabled = s end)
createToggleBtn("模型高亮", 81, highlightEnabled, function(s) highlightEnabled = s end)
createToggleBtn("血条显示", 108, healthEnabled, function(s) healthEnabled = s end)
createToggleBtn("天线连线", 135, lineEnabled, function(s) lineEnabled = s end)
createToggleBtn("距离显示", 162, distEnabled, function(s) distEnabled = s end)
createToggleBtn("NPC透视", 189, npcEnabled, function(s) npcEnabled = s end)

toggleUiBtn.MouseButton1Click:Connect(function()
	uiFrame.Visible = not uiFrame.Visible
end)

local function makeDraggable(frame, dragArea)
	local dragging, dragInput, dragStart, startPos
	dragArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	dragArea.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

makeDraggable(uiFrame, titleBar)
makeDraggable(toggleUiBtn, toggleUiBtn)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		uiFrame.Size = UDim2.fromOffset(150, 24)
		scrollFrame.Visible = false
		minBtn.Text = "+"
	else
		uiFrame.Size = UDim2.fromOffset(150, 240)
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

local function clearBones(entry)
	for _, line in entry.bones do line:Destroy() end
	entry.bones = {}
	if entry.pointer then
		entry.pointer:Destroy()
		entry.pointer = nil
	end
	if entry.box2DFrame then
		entry.box2DFrame:Destroy()
		entry.box2DFrame = nil
	end
	if entry.highlight then
		entry.highlight:Destroy()
		entry.highlight = nil
	end
	if entry.billboard then
		entry.billboard:Destroy()
		entry.billboard = nil
	end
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
	billboard.Enabled = nameEnabled or healthEnabled or distEnabled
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
	nameLabel.Visible = nameEnabled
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
	barBack.Visible = healthEnabled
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
	highlight.Enabled = highlightEnabled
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
	humanoid.HealthChanged:Connect(updateHealth)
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

local function updateBones(entry)
	local char = entry.character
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
	if not char or not char.PrimaryPart or not entry.box2DFrame then return end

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

task.spawn(function()
	while screenGui.Parent do
		task.wait(1)
		for player, entry in pairs(tracked) do
			local newColor = colorFor(player)
			if entry.color ~= newColor then
				entry.color = newColor
				entry.nameLabel.TextColor3 = newColor
				entry.barFill.BackgroundColor3 = newColor
				entry.highlight.FillColor = newColor
				entry.highlight.OutlineColor = newColor
				entry.pointer.BackgroundColor3 = newColor
				local stroke = entry.box2DFrame:FindFirstChildOfClass("UIStroke")
				if stroke then stroke.Color = newColor end
				for _, line in entry.bones do
					line.BackgroundColor3 = newColor
				end
			end
		end
	end
end)

-- ================= NPC 透视逻辑（不改底层，小框版） =================
local npcTracked = {}

local function isPlayerCharacter(model: Model): boolean
	for _, plr in Players:GetPlayers() do
		if plr.Character == model then
			return true
		end
	end
	return false
end

local function isNPC(model: Model): boolean
	if not model or not model:IsA("Model") then
		return false
	end
	if isPlayerCharacter(model) then
		return false
	end
	return model:FindFirstChildOfClass("Humanoid") ~= nil
end

local function clearNpcEntry(entry)
	if entry.highlight then
		entry.highlight:Destroy()
	end
	if entry.tag then
		entry.tag:Destroy()
	end
	if entry.boxPart then
		entry.boxPart:Destroy()
	end
end

local function createNpcTag(model: Model)
	local head = model:FindFirstChild("Head")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not head or not hum then
		return
	end

	if npcTracked[model] then
		clearNpcEntry(npcTracked[model])
		npcTracked[model] = nil
	end

	-- 小名字标签
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NPC_ESP_Tag"
	billboard.Size = UDim2.fromOffset(42, 11)
	billboard.StudsOffset = Vector3.new(0, 1.2, 0)
	billboard.MaxDistance = NPC_MAX_DISTANCE
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Enabled = npcEnabled
	billboard.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 1, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = model.Name
	nameLabel.TextColor3 = NPC_COLOR
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextScaled = false
	nameLabel.TextSize = 8
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Parent = billboard

	-- 小框：在头部位置创建一个固定大小的小部件，只框 NPC 体型大小，不框巨大碰撞箱
	local boxPart = Instance.new("Part")
	boxPart.Name = "NPC_ESP_Box"
	boxPart.Size = Vector3.new(3, 5, 2) -- 小框尺寸
	boxPart.Transparency = 1
	boxPart.Anchored = false
	boxPart.CanCollide = false
	boxPart.CanTouch = false
	boxPart.CanQuery = false
	boxPart.Massless = true
	boxPart.CFrame = head.CFrame
	boxPart.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = boxPart
	weld.Parent = boxPart

	local highlight = Instance.new("Highlight")
	highlight.Name = "NPC_ESP_Highlight"
	highlight.FillColor = NPC_COLOR
	highlight.FillTransparency = 0.8
	highlight.OutlineColor = NPC_COLOR
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = boxPart
	highlight.Enabled = npcEnabled
	highlight.Parent = model

	npcTracked[model] = {
		model = model,
		hum = hum,
		tag = billboard,
		highlight = highlight,
		boxPart = boxPart,
	}
end

task.spawn(function()
	while task.wait(NPC_SCAN_INTERVAL) do
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("Model") and isNPC(obj) and not npcTracked[obj] then
				createNpcTag(obj)
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local camPos = Camera.CFrame.Position

	for model, entry in pairs(npcTracked) do
		if not model.Parent then
			clearNpcEntry(entry)
			npcTracked[model] = nil
			continue
		end

		local head = model:FindFirstChild("Head")
		local hum = entry.hum

		if not head or not hum or hum.Health <= 0 or not npcEnabled then
			entry.tag.Enabled = false
			entry.highlight.Enabled = false
		else
			local dist = (head.Position - camPos).Magnitude
			local visible = dist <= NPC_MAX_DISTANCE
			entry.tag.Enabled = visible
			entry.highlight.Enabled = visible
		end
	end
end)

-- ================= 统一渲染（玩家） =================
RunService.RenderStepped:Connect(function()
	antennaOrb.Visible = lineEnabled

	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for player, entry in pairs(tracked) do
		if not entry.character.Parent then
			clearBones(entry)
			tracked[player] = nil
		else
			if entry.billboard then
				entry.billboard.Enabled = nameEnabled or healthEnabled or distEnabled
			end

			entry.nameLabel.Visible = nameEnabled
			entry.barBack.Visible = healthEnabled

			if distEnabled then
				entry.infoLabel.Visible = true
				if myHRP and (entry.character.PrimaryPart or entry.character:FindFirstChild("HumanoidRootPart")) then
					local targetPart = entry.character.PrimaryPart or entry.character:FindFirstChild("HumanoidRootPart")
					local dist = math.floor((targetPart.Position - myHRP.Position).Magnitude)
					entry.infoLabel.Text = tostring(dist) .. "m"
				else
					entry.infoLabel.Text = ""
				end
			else
				entry.infoLabel.Visible = false
			end

			if entry.highlight then
				entry.highlight.Enabled = highlightEnabled
			end

			if boneEnabled then
				ensureBones(entry)
				updateBones(entry)
			else
				for _, line in entry.bones do
					line.Visible = false
				end
			end

			if lineEnabled then
				updatePointer(entry)
			else
				if entry.pointer then entry.pointer.Visible = false end
			end

			if box2DEnabled then
				updateBox2D(entry)
			else
				if entry.box2DFrame then entry.box2DFrame.Visible = false end
			end
		end
	end
end)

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
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onPlayerAdded(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
