-- STRIKE | SHOOTING AND CAMERA V2
-- Continuous trajectory
-- Over-shoulder camera
-- Floating power indicator
-- Centre-dot aiming
-- Volley tracking

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer

local remote = RS:WaitForChild("STRIKE_Shoot")

local Keeper = require(RS:WaitForChild("STRIKE_KeeperPossession"))

local Physics = require(
	RS:WaitForChild("STRIKE_ShotPhysics")
)

local pitch = workspace:WaitForChild("STRIKE_TestGround")
local floor = pitch:WaitForChild("Pitch")
local ball = pitch:WaitForChild("Football")

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local CONFIG = {

	-- CAMERA

	CameraDistance = 12.5,
	ShoulderOffset = 2.15,
	FocusHeight = 1.60,

	DefaultPitch = -14,

	MinimumPitch = -65,
	MaximumPitch = 58,

	MouseSensitivity = 0.0035,
	TouchSensitivity = 0.005,
	ControllerSensitivity = 2.2,

	CameraRotationSmoothness = 26,
	CameraFollowSmoothness = 20,
	CameraReturnSmoothness = 12,

	-- TRAJECTORY

	TrajectorySegments = 56,
	TrajectoryThickness = 0.30,

	StraightColor = Color3.fromRGB(255, 255, 255),
	LeftColor = Color3.fromRGB(255, 213, 72),
	RightColor = Color3.fromRGB(75, 193, 255),

	LandingColor = Color3.fromRGB(255, 226, 95),

	-- POWER UI

	PowerOffset = Vector3.new(2.65, 0.75, 0)
}

--------------------------------------------------
-- STATE
--------------------------------------------------

local charging = false
local chargeStart = 0
local primaryAction = nil

local curve = 0
local displayedPower = 0

local volleyNoticeUntil = 0

local windowFocused = true

local previewCharacter, previewMotors
local cameraInitialized = false
local lockedCamera = true
local rightMouseHeld = false
local targetDistance, currentDistance = 12.5, 12.5
local shoulder = 2.15

local yaw = 0
local pitchAngle = math.rad(CONFIG.DefaultPitch)

local targetYaw = 0
local targetPitch = pitchAngle

local cameraFocus = nil
local cameraFraction = 1

local activeTouch = nil
local touchPosition = nil

local controllerLook = Vector2.zero

--------------------------------------------------
-- UTILITIES
--------------------------------------------------

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function damp(a, b, speed, dt)
	return a + (b - a)
		* (1 - math.exp(-speed * dt))
end

local function groundY()
	return floor.Position.Y + floor.Size.Y / 2
end

local function getCharacter()

	local char = player.Character

	if not char then return end

	local root = char:FindFirstChild(
		"HumanoidRootPart"
	)

	local hum = char:FindFirstChildOfClass(
		"Humanoid"
	)

	if not root or not hum or hum.Health <= 0 then
		return
	end

	return root, char, hum
end

local function getColor()

	if curve == -1 then
		return CONFIG.LeftColor

	elseif curve == 1 then
		return CONFIG.RightColor
	end

	return CONFIG.StraightColor
end

local function inputAvailable()

	return windowFocused
		and not player:GetAttribute("STRIKE_MenuOpen")
		and not player:GetAttribute("STRIKE_ReplayActive")
		and not GuiService.MenuIsOpen
		and UIS:GetFocusedTextBox() == nil
end

--------------------------------------------------
-- CLEAN PREVIOUS UI
--------------------------------------------------

local playerGui = player:WaitForChild("PlayerGui")

for _, name in ipairs({
	"STRIKE_ShootingUI",
	"STRIKE_FloatingPower",
	"STRIKE_AimingUI"
	}) do

	local old = playerGui:FindFirstChild(name)

	if old then
		old:Destroy()
	end
end

--------------------------------------------------
-- CENTRE DOT CROSSHAIR
--------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "STRIKE_AimingUI"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Parent = playerGui

local crosshair = Instance.new("Frame")
crosshair.Name = "AimDot"
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.fromScale(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(5, 5)
crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
crosshair.BorderSizePixel = 0
crosshair.Parent = gui

local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = crosshair

local dotStroke = Instance.new("UIStroke")
dotStroke.Color = Color3.fromRGB(20, 20, 24)
dotStroke.Transparency = 0.25
dotStroke.Thickness = 1.2
dotStroke.Parent = crosshair

--------------------------------------------------
-- FLOATING POWER BAR
--------------------------------------------------

local powerGui = Instance.new("BillboardGui")

powerGui.Name = "STRIKE_FloatingPower"
powerGui.Size = UDim2.fromOffset(108, 48)
powerGui.StudsOffset = CONFIG.PowerOffset
powerGui.AlwaysOnTop = true
powerGui.LightInfluence = 0
powerGui.MaxDistance = 80
powerGui.Enabled = false
powerGui.Parent = playerGui

local powerBackground = Instance.new("Frame")
powerBackground.Size = UDim2.fromScale(1, 1)
powerBackground.BackgroundTransparency = 1
powerBackground.Parent = powerGui

local powerText = Instance.new("TextLabel")
powerText.Size = UDim2.fromScale(1, 0.40)
powerText.BackgroundTransparency = 1
powerText.Text = "0%"
powerText.TextColor3 = Color3.new(1, 1, 1)
powerText.Font = Enum.Font.GothamBold
powerText.TextSize = 15
powerText.Parent = powerBackground

local textStroke = Instance.new("UIStroke")
textStroke.Color = Color3.fromRGB(20, 20, 24)
textStroke.Thickness = 1.2
textStroke.Parent = powerText

local track = Instance.new("Frame")
track.Position = UDim2.fromScale(0.08, 0.48)
track.Size = UDim2.fromScale(0.84, 0.22)
track.BackgroundColor3 = Color3.fromRGB(25, 28, 34)
track.BackgroundTransparency = 0.1
track.BorderSizePixel = 0
track.ClipsDescendants = true
track.Parent = powerBackground

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = track

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = CONFIG.StraightColor
fill.BorderSizePixel = 0
fill.Parent = track

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = fill

local shotLabel = Instance.new("TextLabel")
shotLabel.Position = UDim2.fromScale(0, 0.76)
shotLabel.Size = UDim2.fromScale(1, 0.24)
shotLabel.BackgroundTransparency = 1
shotLabel.Text = "STRAIGHT"
shotLabel.TextColor3 = Color3.new(1, 1, 1)
shotLabel.Font = Enum.Font.GothamMedium
shotLabel.TextSize = 10
shotLabel.Parent = powerBackground

local shotStroke = Instance.new("UIStroke")
shotStroke.Color = Color3.fromRGB(20, 20, 24)
shotStroke.Thickness = 1
shotStroke.Parent = shotLabel

--------------------------------------------------
-- VOLLEY INDICATOR
--------------------------------------------------

local volleyLabel = Instance.new("TextLabel")
volleyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
volleyLabel.Position = UDim2.fromScale(0.5, 0.76)
volleyLabel.Size = UDim2.fromOffset(180, 28)
volleyLabel.BackgroundTransparency = 1
volleyLabel.Text = "VOLLEY READY"
volleyLabel.TextColor3 = CONFIG.LandingColor
volleyLabel.Font = Enum.Font.GothamBold
volleyLabel.TextSize = 15
volleyLabel.TextTransparency = 1
volleyLabel.Parent = gui

local volleyStroke = Instance.new("UIStroke")
volleyStroke.Color = Color3.fromRGB(20, 20, 24)
volleyStroke.Thickness = 1.4
volleyStroke.Transparency = 1
volleyStroke.Parent = volleyLabel

--------------------------------------------------
-- LOCAL TRAJECTORY OBJECTS
--------------------------------------------------

local oldVisuals = workspace:FindFirstChild(
	"STRIKE_LocalAim_" .. player.UserId
)

if oldVisuals then
	oldVisuals:Destroy()
end

local visuals = Instance.new("Folder")
visuals.Name = "STRIKE_LocalAim_" .. player.UserId
visuals.Parent = workspace

local function visualPart(name)

	local part = Instance.new("Part")

	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false

	part.Material = Enum.Material.Neon
	part.Transparency = 1

	part.Parent = visuals

	return part
end

local segments = {}

for i = 1, CONFIG.TrajectorySegments do

	local segment = visualPart(
		"Trajectory_" .. i
	)

	segment.Size = Vector3.new(
		CONFIG.TrajectoryThickness,
		CONFIG.TrajectoryThickness,
		1
	)

	table.insert(segments, segment)
end

--------------------------------------------------
-- LANDING CROSS MARKER
--------------------------------------------------

local landingX = visualPart("LandingX")
local landingZ = visualPart("LandingZ")

landingX.Size = Vector3.new(1.7, 0.035, 0.16)
landingZ.Size = Vector3.new(0.16, 0.035, 1.7)

--------------------------------------------------
-- TRAJECTORY FUNCTIONS
--------------------------------------------------

local function hideTrajectory()

	for _, segment in ipairs(segments) do
		segment.Transparency = 1
	end
end

local function hideLanding()

	landingX.Transparency = 1
	landingZ.Transparency = 1
end

local function showLanding(position, color)

	local p = Vector3.new(
		position.X,
		groundY() + 0.045,
		position.Z
	)

	local relative =
		floor.CFrame:PointToObjectSpace(p)

	if math.abs(relative.X) > floor.Size.X / 2
		or math.abs(relative.Z) > floor.Size.Z / 2 then

		hideLanding()
		return
	end

	landingX.CFrame = CFrame.new(p)
	landingZ.CFrame = CFrame.new(p)

	landingX.Color = color
	landingZ.Color = color

	landingX.Transparency = 0.08
	landingZ.Transparency = 0.08
end

local function showTrajectory(points, color)

	local count = math.min(
		#points - 1,
		#segments
	)

	if count <= 0 then

		hideTrajectory()
		return
	end

	for i, segment in ipairs(segments) do

		if i > count then

			segment.Transparency = 1
			continue
		end

		local firstIndex = math.floor(
			(i - 1) / count * (#points - 1)
		) + 1

		local lastIndex = math.floor(
			i / count * (#points - 1)
		) + 1

		local a = points[firstIndex]
		local b = points[lastIndex]

		local difference = b - a
		local length = difference.Magnitude

		if length < 0.005 then

			segment.Transparency = 1
			continue
		end

		local progress =
			(i - 1) / math.max(count - 1, 1)

		local thickness =
			CONFIG.TrajectoryThickness
			* (1 - progress * 0.20)

		segment.Size = Vector3.new(
			thickness,
			thickness,
			length + 0.045
		)

		segment.CFrame = CFrame.lookAt(
			(a + b) / 2,
			b
		)

		segment.Color = color

		segment.Transparency =
			0.04 + progress * 0.25
	end
end

--------------------------------------------------
-- CAMERA INPUT
--------------------------------------------------

local function adjustLook(dx, dy, sensitivity)

	targetYaw -= dx * sensitivity

	targetPitch = math.clamp(
		targetPitch - dy * sensitivity,
		math.rad(CONFIG.MinimumPitch),
		math.rad(CONFIG.MaximumPitch)
	)
end

UIS.TouchStarted:Connect(function(input, processed)

	if processed or activeTouch then return end
	if not inputAvailable() then return end

	local camera = workspace.CurrentCamera

	if not camera then return end

	-- Left side remains reserved for movement.

	if input.Position.X
		< camera.ViewportSize.X * 0.45 then

		return
	end

	activeTouch = input
	touchPosition = input.Position
end)

UIS.TouchMoved:Connect(function(input)

	if input ~= activeTouch then return end
	if not touchPosition then return end

	local delta = input.Position - touchPosition

	touchPosition = input.Position

	adjustLook(
		delta.X,
		delta.Y,
		CONFIG.TouchSensitivity
	)
end)

UIS.TouchEnded:Connect(function(input)

	if input == activeTouch then

		activeTouch = nil
		touchPosition = nil

	end
end)

UIS.InputChanged:Connect(function(input)

	if input.KeyCode == Enum.KeyCode.Thumbstick2 then

		controllerLook = Vector2.new(
			input.Position.X,
			input.Position.Y
		)
	end
end)

UIS.InputEnded:Connect(function(input)

	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		controllerLook = Vector2.zero
	end
end)

UIS.GamepadDisconnected:Connect(function()
	controllerLook = Vector2.zero
end)

--------------------------------------------------
-- INITIALISE CAMERA
--------------------------------------------------

local function initialiseCamera(root)

	local forward = flat(
		root.CFrame.LookVector
	)

	if forward.Magnitude < 0.001 then
		forward = Vector3.new(0, 0, -1)
	end

	forward = forward.Unit

	yaw = math.atan2(
		-forward.X,
		-forward.Z
	)

	targetYaw = yaw

	pitchAngle = math.rad(
		CONFIG.DefaultPitch
	)

	targetPitch = pitchAngle

	cameraFocus =
		root.Position
		+ Vector3.new(0, CONFIG.FocusHeight, 0)

	cameraFraction = 1

	cameraInitialized = true
end

--------------------------------------------------
-- OVER-SHOULDER CAMERA ENGINE
--------------------------------------------------

local function updateCamera(root, char, dt)

	local camera = workspace.CurrentCamera

	if not camera then return end

	if not cameraInitialized then
		initialiseCamera(root)
	end

	camera.CameraType = Enum.CameraType.Scriptable

	local active = inputAvailable() and (player:GetAttribute("STRIKE_Position") or "") ~= ""

	--------------------------------------------------
	-- LOCK MOUSE TO CENTRE
	--------------------------------------------------

	if active and UIS.MouseEnabled and (lockedCamera or rightMouseHeld) then

		UIS.MouseBehavior =
			lockedCamera and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.LockCurrentPosition

		UIS.MouseIconEnabled = false

		local delta = UIS:GetMouseDelta()

		adjustLook(
			delta.X,
			delta.Y,
			CONFIG.MouseSensitivity
		)

	else

		UIS.MouseBehavior =
			Enum.MouseBehavior.Default

		UIS.MouseIconEnabled = true
	end

	crosshair.Visible = active and lockedCamera
	player:SetAttribute("STRIKE_MouseLocked", active and lockedCamera)

	--------------------------------------------------
	-- CONTROLLER CAMERA
	--------------------------------------------------

	if active and controllerLook.Magnitude > 0.13 then

		targetYaw -=
			controllerLook.X
			* CONFIG.ControllerSensitivity
			* dt

		targetPitch +=
			controllerLook.Y
			* CONFIG.ControllerSensitivity
			* dt

		targetPitch = math.clamp(
			targetPitch,
			math.rad(CONFIG.MinimumPitch),
			math.rad(CONFIG.MaximumPitch)
		)
	end

	--------------------------------------------------
	-- SMOOTH ROTATION
	--------------------------------------------------

	yaw = damp(
		yaw,
		targetYaw,
		CONFIG.CameraRotationSmoothness,
		dt
	)

	pitchAngle = damp(
		pitchAngle,
		targetPitch,
		CONFIG.CameraRotationSmoothness,
		dt
	)

	local look = Vector3.new(
		-math.sin(yaw) * math.cos(pitchAngle),
		math.sin(pitchAngle),
		-math.cos(yaw) * math.cos(pitchAngle)
	)

	local right = look:Cross(
		Vector3.yAxis
	).Unit

	--------------------------------------------------
	-- SMOOTH PLAYER FOLLOWING
	--------------------------------------------------

	local desiredFocus =
		root.Position
		+ Vector3.new(
			0,
			CONFIG.FocusHeight,
			0
		)

	if (desiredFocus - cameraFocus).Magnitude > 25 then

		cameraFocus = desiredFocus

	else

		cameraFocus = cameraFocus:Lerp(
			desiredFocus,
			1 - math.exp(
				-CONFIG.CameraFollowSmoothness * dt
			)
		)
	end

	--------------------------------------------------
	-- SHOULDER OFFSET
	--------------------------------------------------

	currentDistance = damp(currentDistance, targetDistance, 12, dt)
	shoulder = damp(shoulder, lockedCamera and CONFIG.ShoulderOffset or 0, 14, dt)
	local offset = -look * currentDistance + right * shoulder

	--------------------------------------------------
	-- CAMERA COLLISION
	--------------------------------------------------

	local params = RaycastParams.new()

	params.FilterType =
		Enum.RaycastFilterType.Exclude

	local ignored = {char, ball, visuals}
	for _, object in ipairs(game:GetService("CollectionService"):GetTagged("STRIKE_CameraIgnore")) do
		table.insert(ignored, object)
	end
	params.FilterDescendantsInstances = ignored

	params.RespectCanCollide = true
	params.IgnoreWater = true

	local hit = workspace:Raycast(
		cameraFocus,
		offset,
		params
	)

	local allowedFraction = 1

	if hit then

		allowedFraction = math.clamp(
			(hit.Distance - 0.25)
				/ offset.Magnitude,
			0.01, 1
		)
	end

	if allowedFraction < cameraFraction then

		cameraFraction = allowedFraction

	else

		cameraFraction = damp(
			cameraFraction,
			allowedFraction,
			CONFIG.CameraReturnSmoothness,
			dt
		)
	end

	local cameraPosition =
		cameraFocus
		+ offset * cameraFraction

	camera.CFrame = CFrame.lookAt(
		cameraPosition,
		cameraPosition + look,
		Vector3.yAxis
	)

	camera.Focus = CFrame.new(cameraFocus)
end

--------------------------------------------------
-- POWER RESET
--------------------------------------------------

local function resetPower()

	displayedPower = 0
	chargeStart = 0

	fill.Size = UDim2.fromScale(0, 1)

	powerText.Text = "0%"
	powerGui.Enabled = false

	hideTrajectory()
end

--------------------------------------------------
-- SHOOTING INPUT
--------------------------------------------------

local function beginCharge(actionName, shotCurve)
	if ball:GetAttribute("STRIKE_MatchLocked") then return end

	if not inputAvailable() then return end

	local root = getCharacter()

	if not root then return end
	local char = player.Character
	if not char or char:GetAttribute("STRIKE_Diving") or char:GetAttribute("STRIKE_PuntAt") or char:GetAttribute("STRIKE_PickupAt") then return end

	if charging then

		if shotCurve ~= 0 then
			curve = shotCurve
		end

		return
	end

	resetPower()

	charging = true
	primaryAction = actionName
	curve = shotCurve
	chargeStart = os.clock()

	powerGui.Adornee = root
	powerGui.Enabled = true

	remote:FireServer("Begin")
end

local function releaseCharge(actionName)

	if not charging then return end

	if primaryAction ~= actionName then
		return
	end

	local camera = workspace.CurrentCamera

	if camera then

		remote:FireServer(
			"Release",
			curve,
			Physics.Aim(camera.CFrame, ball.Position)
		)

	else

		remote:FireServer("Cancel")

	end

	charging = false
	primaryAction = nil

	resetPower()
	hideLanding()
end

local function cancelCharge()

	if charging then
		remote:FireServer("Cancel")
	end

	charging = false
	primaryAction = nil

	resetPower()
	hideLanding()
end

--------------------------------------------------
-- INPUT BINDINGS
--------------------------------------------------

UIS.InputBegan:Connect(function(input, processed)
	if processed or not inputAvailable() then return end
	if input.KeyCode == Enum.KeyCode.LeftAlt or input.KeyCode == Enum.KeyCode.RightAlt then
		lockedCamera = not lockedCamera
		player:SetAttribute("STRIKE_MouseLocked", lockedCamera and (player:GetAttribute("STRIKE_Position") or "") ~= "")
		rightMouseHeld = false
		cancelCharge()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		rightMouseHeld = true
	end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then rightMouseHeld = false end
end)
UIS.InputChanged:Connect(function(input, processed)
	if not processed and inputAvailable() and input.UserInputType == Enum.UserInputType.MouseWheel then
		targetDistance = math.clamp(targetDistance - input.Position.Z * 1.8, 6, 28)
	end
end)

-- Local touch bridge: the keeper panel reuses the normal power/aim pipeline.
local touchBridge = script.Parent:FindFirstChild("STRIKE_KeeperTouch")
if not touchBridge then
	touchBridge = Instance.new("BindableEvent")
	touchBridge.Name = "STRIKE_KeeperTouch"
	touchBridge.Parent = script.Parent
end
touchBridge.Event:Connect(function(state)
	if state == "Cancel" then
		if primaryAction == "KeeperTouchPunt" then cancelCharge() end
		return
	end
	if player:GetAttribute("STRIKE_Role") ~= "Goalkeeper" then return end
	local char = player.Character
	if state == "Begin" and char and char:GetAttribute("STRIKE_KeeperHold") and not char:GetAttribute("STRIKE_PickupAt") then
		beginCharge("KeeperTouchPunt",0)
	elseif state == "End" then
		releaseCharge("KeeperTouchPunt")
	end
end)

local function bindShot(
	name,
	shotCurve,
	title,
	position,
	...
)

	CAS:BindActionAtPriority(
		name,

		function(actionName, state)

			if state == Enum.UserInputState.Begin then

				if not inputAvailable() or (player:GetAttribute("STRIKE_Position") or "") == "" or (UIS.MouseEnabled and not lockedCamera) then
					return Enum.ContextActionResult.Pass
				end

				beginCharge(
					actionName,
					shotCurve
				)

			elseif state == Enum.UserInputState.End then

				releaseCharge(actionName)

			elseif state == Enum.UserInputState.Cancel then

				if primaryAction == actionName then
					cancelCharge()
				end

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

bindShot(
	"STRIKE_StraightShot",
	0,
	"SHOOT",
	UDim2.fromScale(0.87, 0.42),
	Enum.UserInputType.MouseButton1,
	Enum.KeyCode.ButtonR2
)

bindShot(
	"STRIKE_LeftCurve",
	-1,
	"Q",
	UDim2.fromScale(0.61, 0.48),
	Enum.KeyCode.Q,
	Enum.KeyCode.ButtonL1
)

bindShot(
	"STRIKE_RightCurve",
	1,
	"E",
	UDim2.fromScale(0.74, 0.33),
	Enum.KeyCode.E,
	Enum.KeyCode.ButtonR1
)

--------------------------------------------------
-- FOCUS AND RESPAWN HANDLING
--------------------------------------------------

UIS.WindowFocusReleased:Connect(function()

	windowFocused = false
	player:SetAttribute("STRIKE_MouseLocked", false)
	rightMouseHeld = false

	cancelCharge()

	UIS.MouseBehavior =
		Enum.MouseBehavior.Default

	UIS.MouseIconEnabled = true

	activeTouch = nil
	touchPosition = nil

	controllerLook = Vector2.zero
end)

UIS.WindowFocused:Connect(function()
	windowFocused = true
end)

player.CharacterRemoving:Connect(function()
	previewCharacter, previewMotors = nil,nil
	player:SetAttribute("STRIKE_MouseLocked", false)
	rightMouseHeld = false
	activeTouch = nil
	touchPosition = nil
	controllerLook = Vector2.zero
	UIS.MouseBehavior = Enum.MouseBehavior.Default
	UIS.MouseIconEnabled = true

	cancelCharge()

	cameraInitialized = false
	cameraFocus = nil

	powerGui.Adornee = nil
end)

player.CharacterAdded:Connect(function()

	cameraInitialized = false
	cameraFocus = nil

	resetPower()
end)

--------------------------------------------------
-- SERVER SHOT CONFIRMATION
--------------------------------------------------

remote.OnClientEvent:Connect(function(action, isVolley)

	if action == "ShotConfirmed" then

		if not charging then
			resetPower()
		end

		if isVolley then

			volleyNoticeUntil =
				os.clock() + 0.65

		end
	end
end)

--------------------------------------------------
-- POWER UI UPDATE
--------------------------------------------------

local function updatePower(root, camera, dt)

	if not charging then
		return 0
	end

	local power = math.clamp(
		(os.clock() - chargeStart)
			/ (Physics.ChargeTime * (player:GetAttribute("STRIKE_Style")=="Finesse Expert" and .88 or player:GetAttribute("STRIKE_Style")=="Power Shot" and 1.08 or 1)),
		0, 1
	)

	displayedPower = damp(
		displayedPower,
		power,
		35,
		dt
	)

	if power >= 1 then
		displayedPower = 1
	end

	powerGui.Adornee = root
	powerGui.Enabled = true

	local color = getColor()

	fill.Size = UDim2.fromScale(
		displayedPower,
		1
	)

	fill.BackgroundColor3 = color

	powerText.Text = string.format(
		"%d%%",
		math.floor(displayedPower * 100 + 0.5)
	)

	powerText.TextColor3 = color

	local holding = player.Character and player.Character:GetAttribute("STRIKE_KeeperHold")
	local name = holding and "DROP KICK" or (curve == -1 and "LEFT CURL" or curve == 1 and "RIGHT CURL" or "STRAIGHT")

	local height = camera.CFrame.LookVector.Y

	local shotHeight =
		height < -0.22 and "LOW"
		or height > 0.20 and "HIGH"
		or "DRIVEN"

	shotLabel.Text =
		name .. " · " .. shotHeight

	return power
end

--------------------------------------------------
-- MAIN RENDER LOOP
--------------------------------------------------

RunService:UnbindFromRenderStep(
	"STRIKE_ShootingCameraV2"
)

RunService:BindToRenderStep(

	"STRIKE_ShootingCameraV2",

	Enum.RenderPriority.Camera.Value + 1,

	function(dt)

		dt = math.min(dt, 0.05)

		local root, char, hum = getCharacter()
		local match=RS:FindFirstChild("STRIKE_Match")
		local phase=match and match:GetAttribute("Phase")
		local replay=player:GetAttribute("STRIKE_ReplayActive")==true
		local menu = player:GetAttribute("STRIKE_MenuOpen")==true or replay
		gui.Enabled = not menu
		if menu then
			rightMouseHeld=false
			activeTouch=nil
			touchPosition=nil
			if charging then cancelCharge() end
		end
		if UIS.TouchEnabled then
			local keeper = player:GetAttribute("STRIKE_Role") == "Goalkeeper"
			for _, name in ipairs({"STRIKE_StraightShot","STRIKE_LeftCurve","STRIKE_RightCurve","STRIKE_SprintAction"}) do
				local button = CAS:GetButton(name)
				if button then button.Visible = not keeper and not menu and phase=="Playing" and (player:GetAttribute("STRIKE_Position") or "")~="" end
			end
		end

		if replay then
			player:SetAttribute("STRIKE_MouseLocked",false)
			UIS.MouseBehavior=Enum.MouseBehavior.Default
			UIS.MouseIconEnabled=true
			hideTrajectory() hideLanding() powerGui.Enabled=false
			cameraInitialized=false
			return
		end
		local camera = workspace.CurrentCamera

		if not root or not camera then
			player:SetAttribute("STRIKE_MouseLocked",false)
			UIS.MouseBehavior=Enum.MouseBehavior.Default
			UIS.MouseIconEnabled=true

			hideTrajectory()
			hideLanding()

			powerGui.Enabled = false
			crosshair.Visible = false

			return
		end

		--------------------------------------------------
		-- CAMERA FIRST
		--------------------------------------------------

		updateCamera(root, char, dt)

		if charging and (ball:GetAttribute("STRIKE_MatchLocked") or not inputAvailable() or char:GetAttribute("STRIKE_PickupAt") or (primaryAction == "KeeperTouchPunt" and not char:GetAttribute("STRIKE_KeeperHold"))) then
			cancelCharge()
		end

		--------------------------------------------------
		-- BALL STATE
		--------------------------------------------------

		local radius = ball.Size.Y / 2

		local hasBall =
			ball:GetAttribute("OwnerUserId")
			== player.UserId

		local freeBall =
			not ball:GetAttribute("Possessed")

		local distance = flat(
			ball.Position - root.Position
		).Magnitude

		local airborne =
			ball.Position.Y
			> groundY() + radius + 0.20

		local footY =
			root.Position.Y
		- hum.HipHeight
		- root.Size.Y / 2

		local relativeHeight =
			ball.Position.Y - footY

		local volleyReady =
			freeBall
			and airborne
			and distance <= 3.1
			and relativeHeight >= -0.2
			and relativeHeight <= 4

		--------------------------------------------------
		-- UPDATE POWER
		--------------------------------------------------

		local power = updatePower(
			root,
			camera,
			dt
		)

		--------------------------------------------------
		-- VOLLEY INDICATOR
		--------------------------------------------------

		local volleyConfirmed =
			os.clock() < volleyNoticeUntil

		volleyLabel.Text = volleyConfirmed
			and "VOLLEY!"
			or "VOLLEY READY"

		local transparency =
			(volleyReady or volleyConfirmed)
			and 0
			or 1

		volleyLabel.TextTransparency = damp(
			volleyLabel.TextTransparency,
			transparency,
			14,
			dt
		)

		volleyStroke.Transparency =
			volleyLabel.TextTransparency

		--------------------------------------------------
		-- LIVE CONTINUOUS TRAJECTORY
		--------------------------------------------------

		if charging and (
			hasBall
				or (freeBall and distance <= 5)
			) then

			local aim = Physics.Aim(camera.CFrame,ball.Position)
			local predictedPower = power
			local origin = ball.Position
			if char:GetAttribute("STRIKE_KeeperHold") then
				aim = Keeper.Aim(aim)
				predictedPower = Keeper.Power(power)
				if previewCharacter ~= char then
					previewCharacter = char
					previewMotors = {}
					for _,joint in ipairs(char:GetDescendants()) do
						if joint:IsA("Motor6D") then previewMotors[joint.Name] = joint end
					end
				end
				origin = root.CFrame:PointToWorldSpace(Keeper.ContactOffset(previewMotors,radius).Position)
				origin = Vector3.new(origin.X,math.max(origin.Y,groundY()+radius+.03),origin.Z)
			end
			local style = player:GetAttribute("STRIKE_Style")
			local velocity = Physics.Launch(aim,predictedPower,root.CFrame.LookVector,style)
			local points, landing = Physics.Trace(origin,velocity,curve,0,groundY(),radius,
				Physics.InitialSpin(velocity,curve,predictedPower,radius,style))


			showTrajectory(
				points,
				getColor()
			)

			showLanding(
				landing,
				getColor()
			)

			--------------------------------------------------
			-- AIRBORNE BALL LANDING TRACKER
			--------------------------------------------------

		elseif freeBall and airborne then

			hideTrajectory()

			local shotTime =
				ball:GetAttribute("ShotTime") or 0

			local activeCurve =
				ball:GetAttribute("ShotCurve") or 0

			local age = 0

			if shotTime > 0 then

				age = math.max(
					0,
					workspace:GetServerTimeNow()
					- shotTime
				)

			else

				activeCurve = 0

			end

			local _, landing, landed =
				Physics.Trace(
					ball.Position,
					ball.AssemblyLinearVelocity,
					activeCurve,
					age,
					groundY(),
					radius,
					ball.AssemblyAngularVelocity
				)


			if landed then

				showLanding(
					landing,
					CONFIG.LandingColor
				)

			else

				hideLanding()

			end

		else

			hideTrajectory()
			hideLanding()

		end
	end
)

print("======================================")
print("STRIKE | SHOOTING V2 ACTIVE")
print("Over-shoulder camera installed")
print("Continuous trajectory installed")
print("Floating power indicator installed")
print("Centre-dot aiming installed")
print("======================================")