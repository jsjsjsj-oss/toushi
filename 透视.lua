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
local boneEnabled = false
local box2DEnabled = false
local nameEnabled = false
local highlightEnabled = false
local healthEnabled = false
local lineEnabled = false
local distEnabled = false
local function isAlly(player: Player): boolean
	if player == LocalPlayer then return false end
	if not LocalPlayer.Team or not player.Team then return false end
	if LocalPlayer.Neutral or player.Neutral then return false end
	return player.Team == LocalPlayer.Team
end
local function colorFor(player: Player): Color3
	return isAlly(player) and ALLY_COLOR or ENEMY_COLOR
end
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TeamESP"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 2147483647
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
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
local uiFrame = Instance.new("Frame")
uiFrame.Size = UDim2.fromOffset(150, 120) 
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
scrollFrame.CanvasSize = UDim2.fromOffset(0, 7 * 27)
scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
scrollFrame.Parent = uiFrame
local boneBtn = Instance.new("TextButton")
boneBtn.Size = UDim2.new(0.9, 0, 0, 24)
boneBtn.Position = UDim2.new(0.05, 0, 0, 0)
boneBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
boneBtn.Text = "骨骼透视: 关"
boneBtn.TextColor3 = Color3.new(1, 1, 1)
boneBtn.Font = Enum.Font.GothamBold
boneBtn.TextSize = 12
boneBtn.Parent = scrollFrame
Instance.new("UICorner", boneBtn).CornerRadius = UDim.new(0, 4)
local box2DBtn = Instance.new("TextButton")
box2DBtn.Size = UDim2.new(0.9, 0, 0, 24)
box2DBtn.Position = UDim2.new(0.05, 0, 0, 27)
box2DBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
box2DBtn.Text = "2D方框: 关"
box2DBtn.TextColor3 = Color3.new(1, 1, 1)
box2DBtn.Font = Enum.Font.GothamBold
box2DBtn.TextSize = 12
box2DBtn.Parent = scrollFrame
Instance.new("UICorner", box2DBtn).CornerRadius = UDim.new(0, 4)
local nameBtn = Instance.new("TextButton")
nameBtn.Size = UDim2.new(0.9, 0, 0, 24)
nameBtn.Position = UDim2.new(0.05, 0, 0, 54)
nameBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
nameBtn.Text = "名字显示: 关"
nameBtn.TextColor3 = Color3.new(1, 1, 1)
nameBtn.Font = Enum.Font.GothamBold
nameBtn.TextSize = 12
nameBtn.Parent = scrollFrame
Instance.new("UICorner", nameBtn).CornerRadius = UDim.new(0, 4)
local highlightBtn = Instance.new("TextButton")
highlightBtn.Size = UDim2.new(0.9, 0, 0, 24)
highlightBtn.Position = UDim2.new(0.05, 0, 0, 81)
highlightBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
highlightBtn.Text = "模型高亮: 关"
highlightBtn.TextColor3 = Color3.new(1, 1, 1)
highlightBtn.Font = Enum.Font.GothamBold
highlightBtn.TextSize = 12
highlightBtn.Parent = scrollFrame
Instance.new("UICorner", highlightBtn).CornerRadius = UDim.new(0, 4)
local healthBtn = Instance.new("TextButton")
healthBtn.Size = UDim2.new(0.9, 0, 0, 24)
healthBtn.Position = UDim2.new(0.05, 0, 0, 108)
healthBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
healthBtn.Text = "血条显示: 关"
healthBtn.TextColor3 = Color3.new(1, 1, 1)
healthBtn.Font = Enum.Font.GothamBold
healthBtn.TextSize = 12
healthBtn.Parent = scrollFrame
Instance.new("UICorner", healthBtn).CornerRadius = UDim.new(0, 4)
local lineBtn = Instance.new("TextButton")
lineBtn.Size = UDim2.new(0.9, 0, 0, 24)
lineBtn.Position = UDim2.new(0.05, 0, 0, 135)
lineBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
lineBtn.Text = "天线连线: 关"
lineBtn.TextColor3 = Color3.new(1, 1, 1)
lineBtn.Font = Enum.Font.GothamBold
lineBtn.TextSize = 12
lineBtn.Parent = scrollFrame
Instance.new("UICorner", lineBtn).CornerRadius = UDim.new(0, 4)
local distBtn = Instance.new("TextButton")
distBtn.Size = UDim2.new(0.9, 0, 0, 24)
distBtn.Position = UDim2.new(0.05, 0, 0, 162)
distBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
distBtn.Text = "距离显示: 关"
distBtn.TextColor3 = Color3.new(1, 1, 1)
distBtn.Font = Enum.Font.GothamBold
distBtn.TextSize = 12
distBtn.Parent = scrollFrame
Instance.new("UICorner", distBtn).CornerRadius = UDim.new(0, 4)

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
		uiFrame.Size = UDim2.fromOffset(150, 120)
		scrollFrame.Visible = true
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

box2DBtn.MouseButton1Click:Connect(function()
	box2DEnabled = not box2DEnabled
	box2DBtn.Text = "2D方框: " .. (box2DEnabled and "开" or "关")
	box2DBtn.BackgroundColor3 = box2DEnabled and Color3.fromRGB(200, 100, 255) or Color3.fromRGB(80, 80, 80)
	box2DBtn.TextColor3 = box2DEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

nameBtn.MouseButton1Click:Connect(function()
	nameEnabled = not nameEnabled
	nameBtn.Text = "名字显示: " .. (nameEnabled and "开" or "关")
	nameBtn.BackgroundColor3 = nameEnabled and Color3.fromRGB(255, 255, 100) or Color3.fromRGB(80, 80, 80)
	nameBtn.TextColor3 = nameEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

highlightBtn.MouseButton1Click:Connect(function()
	highlightEnabled = not highlightEnabled
	highlightBtn.Text = "模型高亮: " .. (highlightEnabled and "开" or "关")
	highlightBtn.BackgroundColor3 = highlightEnabled and Color3.fromRGB(255, 200, 50) or Color3.fromRGB(80, 80, 80)
	highlightBtn.TextColor3 = highlightEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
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

distBtn.MouseButton1Click:Connect(function()
	distEnabled = not distEnabled
	distBtn.Text = "距离显示: " .. (distEnabled and "开" or "关")
	distBtn.BackgroundColor3 = distEnabled and Color3.fromRGB(150, 255, 150) or Color3.fromRGB(80, 80, 80)
	distBtn.TextColor3 = distEnabled and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
end)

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
	nameLabel.TextScaled = false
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
	infoLabel.TextScaled = false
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

local function updateBox2D(entry)
	local char = entry.character
	local cam = workspace.CurrentCamera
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
		local screenPos, onScreen = cam:WorldToViewportPoint(worldPos)
		if onScreen then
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
				if entry.highlight then
					entry.highlight.FillColor = newColor
					entry.highlight.OutlineColor = newColor
				end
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

RunService.RenderStepped:Connect(function()
	antennaOrb.Visible = lineEnabled
	
	local myChar = LocalPlayer.Character
	local myHRP = myChar and myChar:FindFirstChild("HumanoidRootPart")
	
	for player, entry in tracked do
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
				if myHRP and entry.character.PrimaryPart then
					local dist = math.floor((entry.character.PrimaryPart.Position - myHRP.Position).Magnitude)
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
