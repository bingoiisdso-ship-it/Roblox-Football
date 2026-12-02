
-- STRIKE | ROLE CONTROLS AND ELITE GOALKEEPING

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer

local remote = RS:WaitForChild("STRIKE_Actions")
local Keeper = require(RS:WaitForChild("STRIKE_KeeperPossession"))
local ball = workspace:WaitForChild("STRIKE_TestGround"):WaitForChild("Football")
local touchBridge = script.Parent:FindFirstChild("STRIKE_KeeperTouch")
if not touchBridge then
	touchBridge = Instance.new("BindableEvent")
	touchBridge.Name = "STRIKE_KeeperTouch"
	touchBridge.Parent = script.Parent
end

local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild(
	"STRIKE_ControlHelp"
)

if existing then
	existing:Destroy()
end

--------------------------------------------------
-- STYLE
--------------------------------------------------

local C = {

	Dark = Color3.fromRGB(12, 19, 25),

	Key = Color3.fromRGB(51, 61, 79),

	White = Color3.fromRGB(245, 247, 250),

	Muted = Color3.fromRGB(175, 186, 205),

	Blue = Color3.fromRGB(105, 159, 255),

	Gold = Color3.fromRGB(193, 243, 87)
}

local gui = Instance.new("ScreenGui")

gui.Name = "STRIKE_ControlHelp"

gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false

gui.DisplayOrder = 24
gui.Parent = playerGui

local function rounded(parent, radius)

	local corner = Instance.new("UICorner")

	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeLabel(parent, text, size, color)

	local label = Instance.new("TextLabel")

	label.BackgroundTransparency = 1

	label.Text = text
	label.TextColor3 = color or C.White

	label.TextSize = size
	label.Font = Enum.Font.GothamMedium

	label.Parent = parent

	return label
end

--------------------------------------------------
-- COMPACT HELP BAR
--------------------------------------------------

local panel = Instance.new("Frame")

panel.Name = "HelpBar"

panel.AnchorPoint = Vector2.new(0.5, 1)

panel.Position = UDim2.new(
	0.5, 0,
	1, -18
)

panel.Size = UDim2.new(
	0.90, 0,
	0, 70
)

panel.BackgroundColor3 = C.Dark
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0

panel.Parent = gui

rounded(panel, 10)

local limit = Instance.new("UISizeConstraint")

limit.MaxSize = Vector2.new(880, 86)
limit.Parent = panel

local stroke = Instance.new("UIStroke")

stroke.Color = Color3.fromRGB(75, 87, 107)
stroke.Transparency = 0.60
stroke.Parent = panel

local title = makeLabel(

	panel,

	"OUTFIELD CONTROLS",

	10,

	C.Blue
)

title.Position = UDim2.fromOffset(12, 6)

title.Size = UDim2.new(
	1, -24,
	0, 15
)

title.TextXAlignment =
	Enum.TextXAlignment.Left

local content = Instance.new("Frame")

content.BackgroundTransparency = 1

content.Position = UDim2.fromOffset(8, 26)

content.Size = UDim2.new(
	1, -16,
	1, -30
)

content.Parent = panel

local grid = Instance.new("UIGridLayout")

grid.CellPadding = UDim2.fromOffset(4, 4)
grid.SortOrder = Enum.SortOrder.LayoutOrder

grid.FillDirection =
	Enum.FillDirection.Horizontal

grid.HorizontalAlignment =
	Enum.HorizontalAlignment.Center

grid.VerticalAlignment =
	Enum.VerticalAlignment.Center

grid.Parent = content

local outfieldControls = {

	{"LMB", "Shoot"},
	{"Q/E", "Curl (holding)"},
	{"F", "Tackle"},
	{"R", "Header"},
	{"Z", "Skill"},
	{"SHIFT", "Sprint"},
	{"SPACE", "Jump"},
	{"B", "Style"},
	{"GK", "Fixed position"}
}

local keeperControls = {

	{"SPACE + Q/E", "High dive"},
	{"Q/E", "Mid dive"},
	{"Z/C", "Low dive"},
	{"G", "Collect / save"},
	{"LMB", "Drop kick"},
	{"Q/E", "Curl"},
	{"SHIFT", "Sprint"},
	{"B", "Style"},
	{"N", "Role"}
}

--------------------------------------------------
-- GENERATE KEY HINTS
--------------------------------------------------

local function addHint(key, description, order)

	local hint = Instance.new("Frame")

	hint.BackgroundTransparency = 1
	hint.LayoutOrder = order
	hint.Parent = content

	local keyLabel = makeLabel(
		hint,
		key,
		10,
		C.White
	)

	keyLabel.BackgroundTransparency = 0
	keyLabel.BackgroundColor3 = C.Key
	keyLabel.Size = UDim2.new(0.42, 0, 0.9, 0)

	keyLabel.Position = UDim2.fromScale(
		0, 0.05
	)

	rounded(keyLabel, 4)

	local name = makeLabel(
		hint,
		description,
		11,
		C.Muted
	)

	name.Position = UDim2.fromScale(
		0.46, 0
	)

	name.Size = UDim2.fromScale(
		0.54, 1
	)

	name.TextXAlignment =
		Enum.TextXAlignment.Left

	name.TextScaled = true

	local fontLimit = Instance.new(
		"UITextSizeConstraint"
	)

	fontLimit.MinTextSize = 8
	fontLimit.MaxTextSize = 11

	fontLimit.Parent = name
end

local function isKeeper()

	return player:GetAttribute("STRIKE_Role")
		== "Goalkeeper"
end

local function rebuildHelp()

	for _, child in ipairs(content:GetChildren()) do

		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local keeper = isKeeper()

	title.Text = keeper
		and "GOALKEEPER  /  LEFT & RIGHT RELATIVE TO THE PITCH"
		or "OUTFIELD CONTROLS"

	title.TextColor3 = keeper and C.Gold or C.Blue

	local controls = keeper
		and keeperControls
		or outfieldControls

	for i, item in ipairs(controls) do

		addHint(
			item[1],
			item[2],
			i
		)
	end
end

--------------------------------------------------
-- MANUAL DIVE CONTROLS
--------------------------------------------------

local function requestDive(diveName)

	if not isKeeper() or player:GetAttribute("STRIKE_MenuOpen") then return end

	if UIS:GetFocusedTextBox()
		or GuiService.MenuIsOpen then

		return
	end

	local char = player.Character

	if not char or char:GetAttribute("STRIKE_KeeperHold") or char:GetAttribute("STRIKE_PuntAt") then return end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	remote:FireServer(
		"Keeper",
		diveName
	)
end

local diveBindings = {
	{Enum.KeyCode.Q, "MiddleLeft", "HighLeft"},
	{Enum.KeyCode.E, "MiddleRight", "HighRight"},
	{Enum.KeyCode.Z, "LowLeft"},
	{Enum.KeyCode.C, "LowRight"}
}
local captured = {}
local function available()
	return isKeeper() and not player:GetAttribute("STRIKE_MenuOpen") and not UIS:GetFocusedTextBox() and not GuiService.MenuIsOpen
end
UIS.WindowFocusReleased:Connect(function() table.clear(captured) end)
player.CharacterAdded:Connect(function() table.clear(captured) end)
CAS:BindActionAtPriority("STRIKE_KeeperHighModifier", function(_, state)
	if available() then return Enum.ContextActionResult.Sink end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value + 100, Enum.KeyCode.Space)
for _, data in ipairs(diveBindings) do
	local key, normal, high = data[1], data[2], data[3]
	CAS:BindActionAtPriority("STRIKE_Dive_" .. normal, function(_, state)
		if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			local was = captured[key]
			captured[key] = nil
			return was and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
		end
		if not available() then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Begin then
			local char = player.Character
			if char and char:GetAttribute("STRIKE_KeeperHold") and high then
				return Enum.ContextActionResult.Pass
			end
			captured[key] = true
			requestDive(high and UIS:IsKeyDown(Enum.KeyCode.Space) and high or normal)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, key)
end

--------------------------------------------------
-- TOUCHSCREEN SIX-DIRECTION DIVE PANEL
--------------------------------------------------

local touchPanel = Instance.new("Frame")
touchPanel.Name = "DiveControls"
touchPanel.AnchorPoint = Vector2.new(1,1)
touchPanel.Position = UDim2.new(1,-16,.73,0)
touchPanel.Size = UDim2.fromOffset(136,200)
touchPanel.BackgroundColor3 = C.Dark
touchPanel.BackgroundTransparency = .24
touchPanel.BorderSizePixel = 0
touchPanel.Visible = false
touchPanel.Parent = gui
rounded(touchPanel,12)
local buttons = Instance.new("Frame")
buttons.BackgroundTransparency = 1
buttons.Position = UDim2.fromOffset(6,6)
buttons.Size = UDim2.new(1,-12,1,-56)
buttons.Parent = touchPanel
local touchGrid = Instance.new("UIGridLayout")
touchGrid.CellSize = UDim2.new(.5,-3,1/3,-4)
touchGrid.CellPadding = UDim2.fromOffset(6,6)
touchGrid.SortOrder = Enum.SortOrder.LayoutOrder
touchGrid.Parent = buttons
local mobileDives = {
 {"↖","HighLeft"},{"↗","HighRight"},
 {"←","MiddleLeft"},{"→","MiddleRight"},
 {"↙","LowLeft"},{"↘","LowRight"}
}
for i,data in ipairs(mobileDives) do
 local b = Instance.new("TextButton")
 b.Name=data[2]
 b.Text=data[1]
 b.TextSize=24
 b.Font=Enum.Font.GothamBold
 b.TextColor3=C.White
 b.BackgroundColor3=C.Key
 b.BackgroundTransparency=.1
 b.BorderSizePixel=0
 b.LayoutOrder=i
 b.Parent=buttons
 rounded(b,8)
 b.Activated:Connect(function() requestDive(data[2]) end)
end
local main = Instance.new("TextButton")
main.Name="ContextAction"
main.AnchorPoint=Vector2.new(.5,1)
main.Position=UDim2.new(.5,0,1,-6)
main.Size=UDim2.new(1,-12,0,42)
main.Text="SAVE"
main.TextSize=13
main.Font=Enum.Font.GothamBold
main.TextColor3=Color3.fromRGB(20,26,35)
main.BackgroundColor3=C.Gold
main.BorderSizePixel=0
main.Parent=touchPanel
rounded(main,8)
local activePuntTouch
local function cancelTouch()
 if activePuntTouch then
  activePuntTouch=nil
  touchBridge:Fire("Cancel")
 end
end
main.InputBegan:Connect(function(input)
 if input.UserInputType~=Enum.UserInputType.Touch or not available() or activePuntTouch then return end
 local char=player.Character
 if not char or char:GetAttribute("STRIKE_PuntAt") or char:GetAttribute("STRIKE_PickupAt") or char:GetAttribute("STRIKE_Diving") then return end
 if char:GetAttribute("STRIKE_KeeperHold") then
  activePuntTouch=input
  touchBridge:Fire("Begin")
 else
  requestDive("Auto")
 end
end)
UIS.InputEnded:Connect(function(input)
 if input==activePuntTouch then
  activePuntTouch=nil
  touchBridge:Fire("End")
 end
end)
UIS.WindowFocusReleased:Connect(cancelTouch)
player.CharacterRemoving:Connect(cancelTouch)
player:GetAttributeChangedSignal("STRIKE_Role"):Connect(cancelTouch)

--------------------------------------------------
-- DIVE COOLDOWN DISPLAY
--------------------------------------------------

local cooldown = Instance.new("Frame")

cooldown.Name = "DiveRecovery"

cooldown.AnchorPoint = Vector2.new(0.5, 0)

cooldown.Position = UDim2.fromScale(
	0.5, 0.84
)

cooldown.Size = UDim2.fromOffset(
	100, 5
)

cooldown.BackgroundColor3 = C.Key
cooldown.BorderSizePixel = 0

cooldown.Visible = false
cooldown.ClipsDescendants = true

cooldown.Parent = gui

rounded(cooldown, 4)

local possessionLabel = makeLabel(gui,"",13,C.White)
possessionLabel.Name = "KeeperPossession"
possessionLabel.AnchorPoint = Vector2.new(.5,1)
possessionLabel.Position = UDim2.fromScale(.5,.833)
possessionLabel.Size = UDim2.fromOffset(260,28)
possessionLabel.BackgroundColor3 = C.Dark
possessionLabel.BackgroundTransparency = .12
possessionLabel.Visible = false
rounded(possessionLabel,6)

local recoveryFill = Instance.new("Frame")

recoveryFill.Size = UDim2.fromScale(1, 1)
recoveryFill.BackgroundColor3 = C.Gold
recoveryFill.BorderSizePixel = 0

recoveryFill.Parent = cooldown

rounded(recoveryFill, 4)

--------------------------------------------------
-- RESPONSIVE LAYOUT
--------------------------------------------------

local function resize()

	local camera = workspace.CurrentCamera

	if not camera then return end

	local width = camera.ViewportSize.X

	local columns = width >= 1050
		and 9
		or width >= 720
			and 5
			or 3

	local rows = math.ceil(9 / columns)

	panel.Size = UDim2.new(

		0.94, 0,

		0, 30 + rows * 24
	)

	grid.CellSize = UDim2.new(

		1 / columns,

		-5,

		0,

		20
	)

	local touch = UIS.TouchEnabled

	-- Touchscreen controls already display labels.
	-- Hide the keyboard help bar on pure-touch devices.

	panel.Visible = not touch

	touchPanel.Visible = touch and isKeeper()

	if width < 600 then

		touchPanel.Size = UDim2.fromOffset(116,190)

	else

		touchPanel.Size = UDim2.fromOffset(136,200)
	end
end

player:GetAttributeChangedSignal(
	"STRIKE_Role"
):Connect(function()

	rebuildHelp()
	resize()
end)

local lastWidth = 0

--------------------------------------------------
-- UI UPDATE
--------------------------------------------------

RunService.RenderStepped:Connect(function()
	local match=RS:FindFirstChild("STRIKE_Match")
	gui.Enabled = not player:GetAttribute("STRIKE_MenuOpen") and (not match or match:GetAttribute("Phase")=="Playing")
	if not gui.Enabled then cancelTouch() return end

	local camera = workspace.CurrentCamera

	if camera
		and camera.ViewportSize.X ~= lastWidth then

		lastWidth = camera.ViewportSize.X

		resize()
	end

	local char = player.Character

	if not char or not isKeeper() then
		possessionLabel.Visible = false
		touchPanel.Visible = false
		cancelTouch()
		cooldown.Visible = false
		return
	end
	local holding = char:GetAttribute("STRIKE_KeeperHold")
	local puntAt = char:GetAttribute("STRIKE_PuntAt")
	local touch = UIS.TouchEnabled
	local pickupAt = char:GetAttribute("STRIKE_PickupAt")
	local recovering = char:GetAttribute("STRIKE_Diving") or pickupAt or puntAt
	touchPanel.Visible = touch and (player:GetAttribute("STRIKE_Position") or "") ~= ""
	buttons.Visible = not holding and not puntAt
	local width = camera and camera.ViewportSize.X or 800
	touchPanel.Size = UDim2.fromOffset(width<600 and 116 or 136,buttons.Visible and (width<600 and 190 or 200) or 54)
	main.AutoButtonColor = not recovering
	main.BackgroundColor3 = recovering and C.Key or C.Gold
	main.TextColor3 = recovering and C.White or Color3.fromRGB(20,26,35)
	local hrp=char:FindFirstChild("HumanoidRootPart")
	local own=ball:GetAttribute("OwnerUserId")==player.UserId
	local close=false
	if hrp then
		local d=ball.Position-hrp.Position
		close=(own or not ball:GetAttribute("Possessed")) and Vector3.new(d.X,0,d.Z).Magnitude<=Keeper.PickupRange
			and (own or ball.AssemblyLinearVelocity.Magnitude<=Keeper.PickupMaxSpeed)
			and d.Y<-.5
	end
	main.Text = recovering and "RECOVERING" or holding and (activePuntTouch and "RELEASE" or "HOLD TO KICK") or close and "COLLECT" or "SAVE"
	if (not holding or not touch or GuiService.MenuIsOpen) and activePuntTouch then cancelTouch() end
	if typeof(puntAt) == "number" then
		possessionLabel.Text = "DROP KICK  /  FOLLOW THROUGH"
		possessionLabel.Visible = true
		cooldown.Visible = false
		return
	elseif holding then
		local remaining = math.max(0,(char:GetAttribute("STRIKE_HoldUntil") or 0)-workspace:GetServerTimeNow())
		local recovering = char:GetAttribute("STRIKE_Diving") or char:GetAttribute("STRIKE_PickupAt")
		possessionLabel.Text = recovering and "SECURING BALL" or (touch and "HOLD TO DROP KICK" or "HOLD LMB TO DROP KICK") .. string.format("  ·  %.1fs",remaining)
		possessionLabel.Visible = true
		cooldown.Visible = true
		recoveryFill.Size = UDim2.fromScale(math.clamp(remaining/6,0,1),1)
		return
	end
	possessionLabel.Visible = false

	local diveAt = char:GetAttribute(
		"STRIKE_DiveAt"
	)

	if typeof(diveAt) ~= "number" then

		cooldown.Visible = false
		return
	end

	local age = workspace:GetServerTimeNow()
		- diveAt

	local progress = math.clamp(
		age / 1.42,
		0,
		1
	)

	cooldown.Visible = age >= 0 and progress < 1

	recoveryFill.Size = UDim2.fromScale(
		progress,
		1
	)
end)

rebuildHelp()
resize()

print("STRIKE | ELITE KEEPER CONTROLS ACTIVE")

