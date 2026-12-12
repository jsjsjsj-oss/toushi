-- 机密游戏文件（拆分独立开关：骨骼/名字/血条/连线）
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local ALLY_COLOR = Color3.fromRGB(40, 255, 90)
local ENEMY_COLOR = Color3.fromRGB(255, 60, 60)
local MAX_DISTANCE = 100000
local ORB_RADIUS = 9
local LINE_THICKNESS = 1
local LINE_TRANSPARENCY = 0.5

-- 独立开关状态
local boneEnabled = true
local nameEnabled = true
local healthEnabled = true
local lineEnabled = true

local function isAlly(player: Player): boolean
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end

local function colorFor(player: Player): Color3
	return isAlly(player) and ALLY_COLOR or ENEMY_COLOR
end

-- ================= UI 构建 =================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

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

-- 设置面板 UI
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.fromOffset(150, 140)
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
title.Text = "ESP设置"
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

-- 四个独立开关按钮
local boneBtn = Instance.new("TextButton")
boneBtn.Size = UDim2.new(0.9, 0, 0, 24)
boneBtn.Position = UDim2.new(0.05, 0, 0, 26)
boneBtn.BackgroundColor3 = Color3.fromRGB(255, 150, 50)
boneBtn.Text = "骨骼透视: 开"
boneBtn.TextColor3 = Color3.new(0, 0, 0)
boneBtn.Font = Enum.Font.GothamBold
boneBtn.TextSize = 12
boneBtn.Parent = uiFrame
Instance.new("UICorner", boneBtn).CornerRadius = UDim.new(0, 4)

local nameBtn = Instance.new("TextButton")
nameBtn.Size = UDim2.new(0.9, 0, 0, 24)
nameBtn.Position = UDim2.new(0.05, 0, 0, 53)
nameBtn.BackgroundColor3 = ALLY_COLOR
nameBtn.Text = "名字/高亮: 开"
nameBtn.TextColor3 = Color3.new(0, 0, 0)
nameBtn.Font = Enum.Font.GothamBold
nameBtn.TextSize = 12
nameBtn.Parent = uiFrame
Instance.new("UICorner", nameBtn).CornerRadius = UDim.new(0, 4)

local healthBtn = Instance.new("TextButton")
healthBtn.Size = UDim2.new(0.9, 0, 0, 24)
healthBtn.Position = UDim2.new(0.05, 0, 0, 80)
healthBtn.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
healthBtn.Text = "血条显示: 开"
healthBtn.TextColor3 = Color3.new(0, 0, 0)
healthBtn.Font = Enum.Font.GothamBold
healthBtn.TextSize = 12
healthBtn.Parent = uiFrame
Instance.new("UICorner", healthBtn).CornerRadius = UDim.new(0, 4)

local lineBtn = Instance.new("TextButton")
lineBtn.Size = UDim2.new(0.9, 0, 0, 24)
lineBtn.Position = UDim2.new(0.05, 0, 0, 107)
lineBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 255)
lineBtn.Text = "天线连线: 开"
lineBtn.TextColor3 = Color3.new(0, 0, 0)
lineBtn.Font = Enum.Font.GothamBold
lineBtn.TextSize = 12
lineBtn.Parent = uiFrame
Instance.new("UICorner", lineBtn).CornerRadius = UDim.new(0, 4)

-- UI 交互逻辑
local dragging, dragInput, dragStart, startPos
titleBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = uiFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then dragging = false end
		end)
	end
end)
titleBar.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if input == dragInput and dragging then
		local delta = input.Position - dragStart
		uiFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		uiFrame.Size = UDim2.fromOffset(150, 24)
		boneBtn.Visible = false
		nameBtn.Visible = false
		healthBtn.Visible = false
		lineBtn.Visible = false
		minBtn.Text = "+"
	else
		uiFrame.Size = UDim2.fromOffset(150, 140)
		boneBtn.Visible = true
		nameBtn.Visible = true
		healthBtn.Visible = true
		lineBtn.Visible = true
		minBtn.Text = "-"
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	screenGui:Destroy()
end)

boneBtn.MouseButton1Click:Connect(function()
	boneEnabled = not boneEnabled
	boneBtn.Text = "骨骼透视: " .. (boneEnabled and "开" or "关")
	boneBtn.BackgroundColor3 = boneEnabled and Color3.fromRGB(255, 150, 50) or Color3.fromRGB(80, 80, 80)
	boneBtn.TextColor3 = boneEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

nameBtn.MouseButton1Click:Connect(function()
	nameEnabled = not nameEnabled
	nameBtn.Text = "名字/高亮: " .. (nameEnabled and "开" or "关")
	nameBtn.BackgroundColor3 = nameEnabled and ALLY_COLOR or Color3.fromRGB(80, 80, 80)
	nameBtn.TextColor3 = nameEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

healthBtn.MouseButton1Click:Connect(function()
	healthEnabled = not healthEnabled
	healthBtn.Text = "血条显示: " .. (healthEnabled and "开" or "关")
	healthBtn.BackgroundColor3 = healthEnabled and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(80, 80, 80)
	healthBtn.TextColor3 = healthEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

lineBtn.MouseButton1Click:Connect(function()
	lineEnabled = not lineEnabled
	lineBtn.Text = "天线连线: " .. (lineEnabled and "开" or "关")
	lineBtn.BackgroundColor3 = lineEnabled and Color3.fromRGB(0, 200, 255) or Color3.fromRGB(80, 80, 80)
	lineBtn.TextColor3 = lineEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

-- ================= 核心透视逻辑 =================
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
end

local function createTag(character: Model, player: Player)
	local head = character:FindFirstChild("Head")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid then return end

	local color = colorFor(player)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TeamTag"
	billboard.Size = UDim2.fromOffset(70, 24)
	billboard.StudsOffset = Vector3.new(0, 2.0, 0)
	billboard.MaxDistance = MAX_DISTANCE
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Parent = head

	-- 名字
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.6, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = color
	nameLabel.TextStrokeTransparency = 0.4
	nameLabel.TextScaled = false
	nameLabel.TextSize = 9
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Parent = billboard

	-- 细血条
	local barBack = Instance.new("Frame")
	barBack.Size = UDim2.new(0.7, 0, 0, 2)
	barBack.Position = UDim2.fromScale(0.15, 0.78)
	barBack.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	barBack.BorderSizePixel = 0
	barBack.Parent = billboard

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = color
	barFill.BorderSizePixel = 0
	barFill.Parent = barBack

	-- 穿墙高亮
	local highlight = Instance.new("Highlight")
	highlight.Name = "TeamHighlight"
	highlight.FillColor = color
	highlight.FillTransparency = 0.75
	highlight.OutlineColor = color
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

	local entry = {
		character = character,
		billboard = billboard,
		nameLabel = nameLabel,
		barBack = barBack,
		highlight = highlight,
		bones = {},
		pointer = pointer,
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
	local cam = workspace.CurrentCamera
	if not head or not entry.pointer then return end

	local pos, onScreen = cam:WorldToViewportPoint(head.Position)
	if not onScreen then
		entry.pointer.Visible = false
		return
	end

	local vp = cam.ViewportSize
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
	local cam = workspace.CurrentCamera
	for i, line in entry.bones do
		local link = BONE_LINKS[i]
		local a = char:FindFirstChild(link[1])
		local b = char:FindFirstChild(link[2])
		if a and b then
			local pa, onA = cam:WorldToViewportPoint(a.Position)
			local pb, onB = cam:WorldToViewportPoint(b.Position)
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

RunService.RenderStepped:Connect(function()
	antennaOrb.Visible = lineEnabled
	
	for player, entry in tracked do
		if not entry.character.Parent then
			clearBones(entry)
			tracked[player] = nil
		else
			-- 独立控制名字、血条、模型高亮
			entry.nameLabel.Visible = nameEnabled
			entry.barBack.Visible = healthEnabled
			entry.highlight.Enabled = nameEnabled
			
			-- 独立控制骨骼
			if boneEnabled then
				ensureBones(entry)
				updateBones(entry)
			else
				for _, line in entry.bones do
					line.Visible = false
				end
			end
			
			-- 独立控制天线连线
			if lineEnabled then
				updatePointer(entry)
			else
				if entry.pointer then entry.pointer.Visible = false end
			end
		end
	end
end)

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
		onCharacterAdded(player, player.Character)
	end
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
