-- STRIKE | COMPETITIVE CLIENT V1

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer

local remote = RS:WaitForChild("STRIKE_Actions")
local match = RS:WaitForChild("STRIKE_Match")

local playerGui = player:WaitForChild("PlayerGui")

local old = playerGui:FindFirstChild(
	"STRIKE_CompetitiveUI"
)

if old then old:Destroy() end

--------------------------------------------------
-- COLORS
--------------------------------------------------

local C = {

	Blue = Color3.fromRGB(48, 105, 240),
	Red = Color3.fromRGB(235, 67, 78),

	Dark = Color3.fromRGB(12, 19, 25),

	White = Color3.fromRGB(245, 247, 250),
	Muted = Color3.fromRGB(166, 177, 195),

	Gold = Color3.fromRGB(193, 243, 87)
}

--------------------------------------------------
-- UI HELPERS
--------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "STRIKE_CompetitiveUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 25
gui.Parent = playerGui

local function corner(object, radius)

	local c = Instance.new("UICorner")

	c.CornerRadius = UDim.new(0, radius)
	c.Parent = object
end

local function frame(parent, name, size, position, color)

	local f = Instance.new("Frame")

	f.Name = name
	f.Size = size
	f.Position = position

	f.BackgroundColor3 = color
	f.BorderSizePixel = 0

	f.Parent = parent

	return f
end

local function text(
	parent,
	name,
	content,
	size,
	position,
	font,
	color
)

	local t = Instance.new("TextLabel")

	t.Name = name
	t.Size = size
	t.Position = position

	t.BackgroundTransparency = 1

	t.Text = content
	t.TextColor3 = color or C.White

	t.Font = font or Enum.Font.GothamBold
	t.TextScaled = true

	t.Parent = parent

	local constraint = Instance.new(
		"UITextSizeConstraint"
	)

	constraint.MaxTextSize = 30
	constraint.MinTextSize = 9
	constraint.Parent = t

	return t
end

--------------------------------------------------
-- SCOREBOARD
--------------------------------------------------

local scoreboard = frame(

	gui,
	"Scoreboard",

	UDim2.fromScale(0.29, 0.067),
	UDim2.fromScale(0.5, 0.018),

	C.Dark
)

scoreboard.AnchorPoint = Vector2.new(0.5, 0)

scoreboard.BackgroundTransparency = 0.08

corner(scoreboard, 10)

local boardSize = Instance.new("UISizeConstraint")

boardSize.MinSize = Vector2.new(200, 44)
boardSize.MaxSize = Vector2.new(310, 60)

boardSize.Parent = scoreboard

local bluePanel = frame(

	scoreboard,

	"Blue",

	UDim2.fromScale(0.31, 1),
	UDim2.fromScale(0, 0),

	C.Blue
)

corner(bluePanel, 9)

local redPanel = frame(

	scoreboard,

	"Red",

	UDim2.fromScale(0.31, 1),
	UDim2.fromScale(0.69, 0),

	C.Red
)

corner(redPanel, 9)

text(

	bluePanel,

	"Name",
	"BLUE",

	UDim2.fromScale(1, 0.34),
	UDim2.fromScale(0, 0.08),

	Enum.Font.GothamBold
)

text(

	redPanel,

	"Name",
	"RED",

	UDim2.fromScale(1, 0.34),
	UDim2.fromScale(0, 0.08),

	Enum.Font.GothamBold
)

local blueScore = text(

	bluePanel,

	"Score",
	"0",

	UDim2.fromScale(1, 0.52),
	UDim2.fromScale(0, 0.42),

	Enum.Font.GothamBlack
)

local redScore = text(

	redPanel,

	"Score",
	"0",

	UDim2.fromScale(1, 0.52),
	UDim2.fromScale(0, 0.42),

	Enum.Font.GothamBlack
)

local timer = text(

	scoreboard,

	"Timer",
	"05:00",

	UDim2.fromScale(0.38, 0.55),
	UDim2.fromScale(0.31, 0.14),

	Enum.Font.GothamBlack
)

local phaseText = text(

	scoreboard,

	"Phase",
	"STRIKE",

	UDim2.fromScale(0.38, 0.22),
	UDim2.fromScale(0.31, 0.72),

	Enum.Font.GothamMedium,

	C.Muted
)

--------------------------------------------------
-- GOAL AND FULL-TIME ANNOUNCEMENTS
--------------------------------------------------

local announcement = text(

	gui,

	"Announcement",
	"",

	UDim2.fromScale(0.78, 0.11),
	UDim2.fromScale(0.5, 0.25),

	Enum.Font.GothamBlack,

	C.White
)

announcement.AnchorPoint = Vector2.new(0.5, 0.5)
announcement.TextTransparency = 1

local announceStroke = Instance.new("UIStroke")

announceStroke.Color = C.Dark
announceStroke.Thickness = 2
announceStroke.Transparency = 1
announceStroke.Parent = announcement

--------------------------------------------------
-- PLAYSTYLE PANEL
--------------------------------------------------

local stylePanel = frame(

	gui,

	"StylePanel",

	UDim2.fromOffset(190, 70),
	UDim2.new(0, 16, 0, 15),

	C.Dark
)

stylePanel.BackgroundTransparency = 0.18

corner(stylePanel, 9)

local accent = frame(

	stylePanel,

	"Accent",

	UDim2.new(0, 4, 1, 0),
	UDim2.fromScale(0, 0),

	C.Blue
)

corner(accent, 4)

local styleText = text(

	stylePanel,

	"Style",
	"BALANCED",

	UDim2.fromScale(0.88, 0.38),
	UDim2.fromScale(0.06, 0.10),

	Enum.Font.GothamBold
)

local roleText = text(

	stylePanel,

	"Role",
	"OUTFIELD",

	UDim2.fromScale(0.88, 0.24),
	UDim2.fromScale(0.06, 0.48),

	Enum.Font.GothamMedium,

	C.Muted
)

local styleHint = text(

	stylePanel,

	"Hint",
	"B: STYLE   N: ROLE",

	UDim2.fromScale(0.88, 0.19),
	UDim2.fromScale(0.06, 0.76),

	Enum.Font.GothamMedium,

	C.Muted
)

--------------------------------------------------
-- ACTION NOTIFICATIONS
--------------------------------------------------

local notice = text(

	gui,

	"ActionNotice",
	"",

	UDim2.fromScale(0.55, 0.045),
	UDim2.fromScale(0.5, 0.68),

	Enum.Font.GothamBold,

	C.Gold
)

notice.AnchorPoint = Vector2.new(0.5, 0.5)
notice.TextTransparency = 1

local noticeStroke = Instance.new("UIStroke")
noticeStroke.Color = C.Dark
noticeStroke.Thickness = 1.5
noticeStroke.Transparency = 1
noticeStroke.Parent = notice

local noticeUntil = 0

remote.OnClientEvent:Connect(function(
	action, message
)

	if action == "Notice" then

		notice.Text = message

		noticeUntil = os.clock() + 1.6
	end
end)

--------------------------------------------------
-- CONTROLS
--------------------------------------------------

local function bind(
	name, action, title, position, ...
)

	CAS:BindActionAtPriority(

		name,

		function(_, state)

			if UIS:GetFocusedTextBox()
				or GuiService.MenuIsOpen or player:GetAttribute("STRIKE_MenuOpen") then

				return Enum.ContextActionResult.Pass
			end

			if state == Enum.UserInputState.Begin then

				local camera =
					workspace.CurrentCamera

				local aim = camera
					and camera.CFrame.LookVector
					or Vector3.new(0, 0, -1)

				remote:FireServer(
					action,
					aim
				)
			end

			return Enum.ContextActionResult.Sink
		end,

		true,

		Enum.ContextActionPriority.High.Value,

		...
	)

	CAS:SetTitle(name, title)
	CAS:SetPosition(name, position)
end

bind(

	"STRIKE_Tackle",

	"Tackle",

	"TACKLE",

	UDim2.fromScale(0.48, 0.72),

	Enum.KeyCode.F,
	Enum.KeyCode.ButtonX
)

bind(

	"STRIKE_Header",

	"Header",

	"HEADER",

	UDim2.fromScale(0.49, 0.57),

	Enum.KeyCode.R,
	Enum.KeyCode.ButtonY
)

bind(

	"STRIKE_Skill",

	"Skill",

	"SKILL",

	UDim2.fromScale(0.61, 0.75),

	Enum.KeyCode.Z,
	Enum.KeyCode.ButtonB
)

bind(

	"STRIKE_Keeper",

	"Keeper",

	"SAVE",

	UDim2.fromScale(0.45, 0.39),

	Enum.KeyCode.G,
	Enum.KeyCode.ButtonL2
)

-- Role selection is now mandatory and fixed.

bind(

	"STRIKE_ChangeStyle",

	"Style",

	"STYLE",

	UDim2.fromScale(0.07, 0.12),

	Enum.KeyCode.B,
	Enum.KeyCode.DPadUp
)

--------------------------------------------------
-- RESPONSIVE UI
--------------------------------------------------

local function resize()

	local camera = workspace.CurrentCamera

	if not camera then return end

	local width = camera.ViewportSize.X

	if width < 800 then

		stylePanel.Size =
			UDim2.fromOffset(140, 54)

		stylePanel.Position =
			UDim2.fromOffset(8, 85)

		styleHint.Text = "STYLE"

	else

		stylePanel.Size =
			UDim2.fromOffset(190, 70)

		stylePanel.Position =
			UDim2.fromOffset(16, 15)

		styleHint.Text =
			UIS.TouchEnabled

			and "STYLE"

			or "TAB: CLUBHOUSE"
	end
end

--------------------------------------------------
-- UI RENDER
--------------------------------------------------

local function damp(a, b, rate, dt)

	return a + (b - a)
		* (1 - math.exp(-rate * dt))
end

local lastWidth = 0

RunService.RenderStepped:Connect(function(dt)
	local menu = player:GetAttribute("STRIKE_MenuOpen")==true
	gui.Enabled = not menu

	local camera = workspace.CurrentCamera

	if camera
		and camera.ViewportSize.X ~= lastWidth then

		lastWidth = camera.ViewportSize.X

		resize()
	end

	local now = workspace:GetServerTimeNow()

	--------------------------------------------------
	-- SCORE
	--------------------------------------------------

	blueScore.Text = tostring(
		match:GetAttribute("BlueScore") or 0
	)

	redScore.Text = tostring(
		match:GetAttribute("RedScore") or 0
	)

	--------------------------------------------------
	-- MATCH TIME
	--------------------------------------------------

	local remaining = math.max(

		0,

		(match:GetAttribute("EndTime") or now)
		- ((match:GetAttribute("PauseAt") or 0)>0 and match:GetAttribute("PauseAt") or now)
	)

	local seconds = math.ceil(remaining)

	timer.Text = string.format(

		"%02d:%02d",

		math.floor(seconds / 60),

		seconds % 60
	)

	local phase =
		match:GetAttribute("Phase") or "Playing"

	phaseText.Text =

		phase == "Finished" and "FULL TIME"

		or phase == "Goal" and "REPLAY"
		or phase == "Restart" and (match:GetAttribute("RestartKind") or "RESTART"):upper()

		or "STRIKE"

	--------------------------------------------------
	-- TEAM AND ROLE
	--------------------------------------------------

	local style =
		player:GetAttribute("STRIKE_Style")
		or "Balanced"

	local role =
		player:GetAttribute("STRIKE_Role")
		or "Outfield"

	styleText.Text = style:upper()

	roleText.Text =
		(player.Team and player.Team.Name:upper()
			or "")
		.. "  •  "
		.. (player:GetAttribute("STRIKE_Position") or role):upper()

	accent.BackgroundColor3 =
		player.Team and player.Team.Name == "Red"

		and C.Red

		or C.Blue

	--------------------------------------------------
	-- GOALKEEPER MOBILE BUTTON
	--------------------------------------------------

	for _, actionName in ipairs({"STRIKE_Tackle","STRIKE_Header","STRIKE_Skill"}) do
		local button = CAS:GetButton(actionName)
		if button then button.Visible = not menu and phase=="Playing" and role ~= "Goalkeeper" and (player:GetAttribute("STRIKE_Position") or "")~="" end
	end
	local styleButton=CAS:GetButton("STRIKE_ChangeStyle")
	if styleButton then styleButton.Visible=false end
	local keeperButton = CAS:GetButton(
		"STRIKE_Keeper"
	)

	if keeperButton then

		keeperButton.Visible = false
	end

	--------------------------------------------------
	-- MATCH ANNOUNCEMENT
	--------------------------------------------------

	local announceUntil =
		match:GetAttribute("AnnouncementUntil")
		or 0

	announcement.Text =
		match:GetAttribute("Announcement")
		or ""

	local target =
		now < announceUntil and 0 or 1

	announcement.TextTransparency = damp(

		announcement.TextTransparency,

		target,

		12,

		dt
	)

	announceStroke.Transparency =
		announcement.TextTransparency

	--------------------------------------------------
	-- ACTION NOTIFICATIONS
	--------------------------------------------------

	notice.TextTransparency = damp(

		notice.TextTransparency,

		os.clock() < noticeUntil and 0 or 1,

		15,

		dt
	)

	noticeStroke.Transparency =
		notice.TextTransparency
end)

resize()

print("STRIKE | COMPETITIVE CLIENT ACTIVE")
