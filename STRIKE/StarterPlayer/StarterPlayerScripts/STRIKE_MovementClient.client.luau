-- STRIKE | INTEGRATED MOVEMENT V4
-- Walking, sprinting, jumping and precision foot IK

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer

local Dive = require(
	RS:WaitForChild("STRIKE_KeeperDive")
)

local Keeper = require(RS:WaitForChild("STRIKE_KeeperPossession"))

local remote = RS:WaitForChild("STRIKE_Sprint")

local ball = workspace
	:WaitForChild("STRIKE_TestGround")
	:WaitForChild("Football")

--------------------------------------------------
-- SETTINGS
--------------------------------------------------

local CONFIG = {
	WalkSpeed = 12,
	RunSpeed = 21,

	WalkStride = 0.85,
	RunStride = 1.25,

	WalkLift = 0.18,
	RunLift = 0.38,

	WalkLean = 3,
	RunLean = 9,

	WalkArmSwing = 20,
	RunArmSwing = 35,

	WalkElbow = 12,
	RunElbow = 65,

	BlendSpeed = 22,
	FootBlendSpeed = 28,

	NormalFOV = 70,
	RunFOV = 75,

	-- Boot sole clearance above ball.
	-- Zero means direct visual contact.
	BallClearance = 0
}

local rigs = {}
local sprinting = false

local PI = math.pi
local TAU = PI * 2

local clamp = math.clamp
local sin = math.sin
local cos = math.cos
local rad = math.rad

--------------------------------------------------
-- UTILITIES
--------------------------------------------------

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function damp(a, b, rate, dt)
	return lerp(a, b, 1 - math.exp(-rate * dt))
end

local function angle(x, y, z)
	return CFrame.Angles(
		rad(x or 0),
		rad(y or 0),
		rad(z or 0)
	)
end

local function horizontal(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function smoothstep(t)
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

--------------------------------------------------
-- SPRINT INPUT
--------------------------------------------------

local function setSprint(enabled)
	if player:GetAttribute("STRIKE_MenuOpen") then enabled=false end

	if sprinting == enabled then return end

	sprinting = enabled
	remote:FireServer(enabled)
end

CAS:BindAction(
	"STRIKE_SprintAction",

	function(_, state)

		if state == Enum.UserInputState.Begin then
			setSprint(true)

		elseif state == Enum.UserInputState.End
			or state == Enum.UserInputState.Cancel then

			setSprint(false)
		end

		return Enum.ContextActionResult.Sink
	end,

	true,

	Enum.KeyCode.LeftShift,
	Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonL3
)

CAS:SetTitle("STRIKE_SprintAction", "RUN")

CAS:SetPosition(
	"STRIKE_SprintAction",
	UDim2.fromScale(0.76, 0.68)
)

UIS.WindowFocusReleased:Connect(function()
	setSprint(false)
end)
player:GetAttributeChangedSignal("STRIKE_MenuOpen"):Connect(function()
	if player:GetAttribute("STRIKE_MenuOpen") then setSprint(false) end
end)

--------------------------------------------------
-- REGISTER CUSTOM CHARACTERS
--------------------------------------------------

local function register(char)

	if rigs[char] then return end

	local hum = char:WaitForChild("Humanoid", 10)
	local root = char:WaitForChild("HumanoidRootPart", 10)

	if not hum or not root or not char.Parent then
		return
	end

	local motors = {}

	for _, object in ipairs(char:GetDescendants()) do

		if object:IsA("Motor6D") then
			motors[object.Name] = object
		end
	end

	if not motors.Root or not motors.LeftHip
		or not motors.RightHip then

		return
	end

	local animate = char:FindFirstChild("Animate")

	if animate and animate:IsA("LocalScript") then
		animate.Disabled = true
	end

	local animator = hum:FindFirstChildOfClass("Animator")

	if animator then

		for _, track in ipairs(
			animator:GetPlayingAnimationTracks()
			) do

			track:Stop(0)
		end
	end

	rigs[char] = {
		Humanoid = hum,
		Root = root,
		Motors = motors,

		Phase = 0,
		Time = 0,

		Speed = 0,
		Move = 0,
		Run = 0,
		Air = 0,

		Landing = 0,
		WasAir = false,
		LastY = 0,

		Turn = 0,
		LastLook = root.CFrame.LookVector,

		BallBlend = 0,
		ControlSide = 0.43,

		LeftWeight = 0,
		RightWeight = 0,

		Poses = {}
	}
end

local function setupPlayer(p)

	p.CharacterAdded:Connect(function(char)

		if p == player then
			sprinting = false
			remote:FireServer(false)
		end

		register(char)
	end)

	p.CharacterRemoving:Connect(function(char)
		rigs[char] = nil
	end)

	if p.Character then
		task.spawn(register, p.Character)
	end
end

local pitch=workspace:WaitForChild("STRIKE_TestGround")
local function watchBots(folder)
 folder.ChildAdded:Connect(function(char) if char:IsA("Model") then task.spawn(register,char) end end)
 for _,char in ipairs(folder:GetChildren()) do if char:IsA("Model") then task.spawn(register,char) end end
end
pitch.ChildAdded:Connect(function(o) if o.Name=="STRIKE_Bots" then watchBots(o) end end)
local botFolder=pitch:FindFirstChild("STRIKE_Bots")
if botFolder then watchBots(botFolder) end
Players.PlayerAdded:Connect(setupPlayer)

for _, p in ipairs(Players:GetPlayers()) do
	setupPlayer(p)
end

--------------------------------------------------
-- NORMAL WALKING LEG IK
--------------------------------------------------

local function solveNormalLeg(
	forward, downward, upper, lower
)

	local distance = math.sqrt(
		forward^2 + downward^2
	)

	distance = clamp(
		distance,
		math.abs(upper - lower) + 0.001,
		upper + lower - 0.001
	)

	local bend = math.acos(clamp(
		(distance^2 - upper^2 - lower^2)
			/ (2 * upper * lower),
		-1, 1
		))

	local hip =
		math.atan2(forward, downward)
		+ math.atan2(
			lower * sin(bend),
			upper + lower * cos(bend)
		)

	local knee = -bend

	return hip, knee, -hip - knee
end

local function footTrajectory(
	phase, stride, lift, run
)

	phase %= 1

	local stance = lerp(0.62, 0.46, run)

	if phase < stance then

		local t = phase / stance

		return lerp(stride, -stride, t), 0

	else

		local t =
			(phase - stance) / (1 - stance)

		return
			lerp(-stride, stride, smoothstep(t)),
			sin(t * PI) * lift
	end
end

local function normalLeg(
	rig, poses, side, phase, pelvis
)

	local hip = rig.Motors[side.."Hip"]
	local knee = rig.Motors[side.."Knee"]
	local ankle = rig.Motors[side.."Ankle"]

	if not hip or not knee or not ankle then
		return
	end

	local upper = (
		hip.C1.Position - knee.C0.Position
	).Magnitude

	local lower = (
		knee.C1.Position - ankle.C0.Position
	).Magnitude

	if upper < 0.01 or lower < 0.01 then
		return
	end

	local m = rig.Move
	local r = rig.Run

	local stride = lerp(
		CONFIG.WalkStride,
		CONFIG.RunStride,
		r
	) * m

	local lift = lerp(
		CONFIG.WalkLift,
		CONFIG.RunLift,
		r
	) * m

	local forward, height = footTrajectory(
		phase, stride, lift, r
	)

	local downward =
		upper + lower
	- 0.12 * m
		+ pelvis
	- height

	local h, k, a = solveNormalLeg(
		forward, downward, upper, lower
	)

	poses[side.."Hip"] =
		CFrame.identity:Lerp(
			CFrame.Angles(h, 0, 0), m
		)

	poses[side.."Knee"] =
		CFrame.identity:Lerp(
			CFrame.Angles(k, 0, 0), m
		)

	poses[side.."Ankle"] =
		CFrame.identity:Lerp(
			CFrame.Angles(a, 0, 0), m
		)
end

--------------------------------------------------
-- 3D FOOT-ON-BALL IK
--------------------------------------------------

local function limbRotation(direction)

	local up = -direction.Unit

	local right = Vector3.xAxis

	right -= up * right:Dot(up)

	if right.Magnitude < 0.001 then

		right = Vector3.zAxis
		right -= up * right:Dot(up)
	end

	right = right.Unit

	local back = right:Cross(up).Unit

	return CFrame.fromMatrix(
		Vector3.zero,
		right,
		up,
		back
	)
end

local function solveBallLeg(
	hip, knee, ankle, hipFrame, worldTarget
)

	local target =
		hipFrame:PointToObjectSpace(worldTarget)

	local upper = (
		hip.C1.Position - knee.C0.Position
	).Magnitude

	local lower = (
		knee.C1.Position - ankle.C0.Position
	).Magnitude

	if upper < 0.01 or lower < 0.01 then
		return
	end

	if target.Magnitude < 0.001 then
		return
	end

	local distance = clamp(
		target.Magnitude,
		math.abs(upper - lower) + 0.001,
		upper + lower - 0.001
	)

	local direction = target.Unit

	-- Force the knee to bend forwards.

	local pole = Vector3.new(0, 0, -1)

	pole -= direction * pole:Dot(direction)

	if pole.Magnitude < 0.001 then

		pole = Vector3.xAxis
		pole -= direction * pole:Dot(direction)
	end

	pole = pole.Unit

	local along = (
		upper^2 - lower^2 + distance^2
	) / (2 * distance)

	local height = math.sqrt(
		math.max(0, upper^2 - along^2)
	)

	local kneePosition =
		direction * along + pole * height

	local upperDirection = kneePosition.Unit

	local lowerDirection = (
		direction * distance - kneePosition
	).Unit

	local hipRotation =
		limbRotation(upperDirection)

	local shinRotation =
		limbRotation(lowerDirection)

	local kneeRotation =
		hipRotation:Inverse() * shinRotation

	-- Keep the sole level with the ball.

	local ankleRotation =
		shinRotation:Inverse()

	return hipRotation,
		kneeRotation,
		ankleRotation
end

--------------------------------------------------
-- ACTUAL BOOT CONTACT
--------------------------------------------------

local function applyBallControl(
	char, rig, poses, dt
)

	if char:GetAttribute("STRIKE_KeeperHold") then

		rig.BallBlend = 0
		return
	end


	local hasBall =
		char:GetAttribute("STRIKE_HasBall") == true

	local targetBlend = hasBall
		and (1 - rig.Air)
		or 0

	rig.BallBlend = damp(
		rig.BallBlend,
		targetBlend,
		CONFIG.FootBlendSpeed,
		dt
	)

	if rig.BallBlend < 0.001 then return end

	if not ball.Parent then return end

	local root = rig.Root
	local motors = rig.Motors

	local ballRelative =
		root.CFrame:PointToObjectSpace(
			ball.Position
		)

	-- Use actual ball position, not a fake
	-- animation clock.

	rig.ControlSide = damp(
		rig.ControlSide,
		ballRelative.X,
		30, dt
	)

	local rightWeight = smoothstep(
		(rig.ControlSide + 0.12) / 0.24
	)

	local leftWeight = 1 - rightWeight

	rig.LeftWeight = damp(
		rig.LeftWeight,
		leftWeight * rig.BallBlend,
		35, dt
	)

	rig.RightWeight = damp(
		rig.RightWeight,
		rightWeight * rig.BallBlend,
		35, dt
	)

	--------------------------------------------------
	-- CURRENT PELVIS TRANSFORM
	--------------------------------------------------

	local rootMotor = motors.Root

	if not rootMotor then return end

	local pelvisFrame =
		root.CFrame
		* rootMotor.C0
		* (poses.Root or CFrame.identity)
		* rootMotor.C1:Inverse()

	for _, side in ipairs({"Left", "Right"}) do

		local hip = motors[side.."Hip"]
		local knee = motors[side.."Knee"]
		local ankle = motors[side.."Ankle"]

		if not hip or not knee or not ankle then
			continue
		end

		local weight = side == "Left"
			and rig.LeftWeight
			or rig.RightWeight

		if weight < 0.001 then
			continue
		end

		local foot = ankle.Part1

		if not foot then continue end

		--------------------------------------------------
		-- EXACT SOLE POSITION
		--------------------------------------------------

		local radius = ball.Size.Y / 2

		local footCenter =
			ball.Position
			+ Vector3.new(
				0,
				radius
				+ foot.Size.Y / 2
				+ CONFIG.BallClearance,
				0
			)

		local footOrientation = CFrame.lookAt(
			footCenter,
			footCenter + root.CFrame.LookVector,
			Vector3.yAxis
		)

		local ankleTarget = (
			footOrientation * ankle.C1
		).Position

		local hipFrame =
			pelvisFrame * hip.C0

		local h, k, a = solveBallLeg(
			hip,
			knee,
			ankle,
			hipFrame,
			ankleTarget
		)

		if h then

			poses[side.."Hip"] =
				poses[side.."Hip"]:Lerp(h, weight)

			poses[side.."Knee"] =
				poses[side.."Knee"]:Lerp(k, weight)

			poses[side.."Ankle"] =
				poses[side.."Ankle"]:Lerp(a, weight)
		end
	end
end

--------------------------------------------------
-- MAIN ANIMATION ENGINE
--------------------------------------------------

local function updateRig(char, rig, dt)

	local hum = rig.Humanoid
	local root = rig.Root

	if hum.Health <= 0 or root.Anchored then
		return
	end

	if char:GetAttribute("STRIKE_Ragdolled") then
		return
	end

	rig.Time += dt

	local velocity = root.AssemblyLinearVelocity

	rig.Speed = damp(
		rig.Speed,
		horizontal(velocity).Magnitude,
		15, dt
	)

	rig.Move = damp(
		rig.Move,
		clamp((rig.Speed - 0.3) / 5, 0, 1),
		16, dt
	)

	rig.Run = damp(
		rig.Run,
		clamp(
			(rig.Speed - CONFIG.WalkSpeed)
				/ (CONFIG.RunSpeed - CONFIG.WalkSpeed),
			0, 1
		),
		12, dt
	)

	local m = rig.Move
	local r = rig.Run

	--------------------------------------------------
	-- CONTINUOUS TURNING
	--------------------------------------------------

	local look = root.CFrame.LookVector

	local turnSpeed = clamp(
		rig.LastLook:Cross(look).Y
			/ math.max(dt, 0.001),
		-4, 4
	)

	rig.LastLook = look

	rig.Turn = damp(
		rig.Turn,
		turnSpeed * 1.3 * m,
		10, dt
	)

	--------------------------------------------------
	-- JUMP AND LANDING
	--------------------------------------------------

	local state = hum:GetState()

	local airborne =
		state == Enum.HumanoidStateType.Jumping
		or state == Enum.HumanoidStateType.Freefall

	rig.Air = damp(
		rig.Air,
		airborne and 1 or 0,
		18, dt
	)

	if rig.WasAir and not airborne then

		rig.Landing = clamp(
			-rig.LastY / 45,
			0.2, 1
		)
	end

	rig.WasAir = airborne
	rig.LastY = velocity.Y

	rig.Landing = math.max(
		0, rig.Landing - dt * 5
	)

	--------------------------------------------------
	-- CONTINUOUS GAIT
	--------------------------------------------------

	local stride = lerp(
		CONFIG.WalkStride,
		CONFIG.RunStride,
		r
	)

	local stance = lerp(0.62, 0.46, r)

	local frequency = clamp(
		rig.Speed * stance
			/ math.max(stride * 2, 0.1),
		0, 4
	)

	if not airborne and rig.Speed > 0.3 then

		rig.Phase = (
			rig.Phase + frequency * dt
		) % 1
	end

	local cycle = rig.Phase * TAU
	local swing = sin(cycle)

	local poses = {}

	for name in pairs(rig.Motors) do
		poses[name] = CFrame.identity
	end

	--------------------------------------------------
	-- BODY POSE
	--------------------------------------------------

	local lean = lerp(
		CONFIG.WalkLean,
		CONFIG.RunLean,
		r
	) * m

	local pelvis =
		-0.09 * m
	- cos(cycle * 2) * 0.035 * m
	- rig.Landing * 0.14

	local breathing =
		sin(rig.Time * 2) * 0.008 * (1 - m)

	poses.Root = CFrame.new(
		0, pelvis + breathing, 0
	)

	poses.Waist = angle(
		-lean - rig.Landing * 8,
		swing * lerp(3, 6, r) * m,
		rig.Turn
	)

	poses.Neck = angle(
		lean * 0.65,
		-swing * 2 * m,
		-rig.Turn * 0.5
	)

	--------------------------------------------------
	-- NORMAL LEG MOVEMENT
	--------------------------------------------------

	normalLeg(
		rig, poses, "Left",
		rig.Phase, pelvis
	)

	normalLeg(
		rig, poses, "Right",
		rig.Phase + 0.5, pelvis
	)

	--------------------------------------------------
	-- ARM MOVEMENT
	--------------------------------------------------

	local armSwing = lerp(
		CONFIG.WalkArmSwing,
		CONFIG.RunArmSwing,
		r
	) * m

	local elbow = lerp(
		CONFIG.WalkElbow,
		CONFIG.RunElbow,
		r
	) * m

	local leftForward = footTrajectory(
		rig.Phase, 1, 0, r
	)

	local rightForward = footTrajectory(
		rig.Phase + 0.5, 1, 0, r
	)

	poses.LeftShoulder = angle(
		-leftForward * armSwing - r * 8,
		0, -4
	)

	poses.RightShoulder = angle(
		-rightForward * armSwing - r * 8,
		0, 4
	)

	poses.LeftElbow = angle(
		elbow + math.max(0, -leftForward) * 8 * m,
		0, 0
	)

	poses.RightElbow = angle(
		elbow + math.max(0, -rightForward) * 8 * m,
		0, 0
	)

	--------------------------------------------------
	-- AIR POSES
	--------------------------------------------------

	local rising = clamp(
		(velocity.Y + 10) / 30,
		0, 1
	)

	local air = {

		Root = CFrame.identity,

		Waist = angle(-5 * rising, 0, 0),

		Neck = angle(3 * rising, 0, 0),

		LeftHip = angle(
			lerp(8, 30, rising), 0, 0
		),

		RightHip = angle(
			lerp(8, 18, rising), 0, 0
		),

		LeftKnee = angle(
			-lerp(15, 48, rising), 0, 0
		),

		RightKnee = angle(
			-lerp(15, 32, rising), 0, 0
		),

		LeftAnkle = angle(8, 0, 0),
		RightAnkle = angle(8, 0, 0),

		LeftShoulder = angle(
			lerp(5, 30, rising),
			0, -lerp(25, 10, rising)
		),

		RightShoulder = angle(
			lerp(5, 30, rising),
			0, lerp(25, 10, rising)
		),

		LeftElbow = angle(35, 0, 0),
		RightElbow = angle(35, 0, 0)
	}

	for name, target in pairs(poses) do

		poses[name] = target:Lerp(
			air[name] or CFrame.identity,
			rig.Air
		)
	end

	--------------------------------------------------
	-- SMOOTH BASE ANIMATION
	--------------------------------------------------

	local alpha =
		1 - math.exp(-CONFIG.BlendSpeed * dt)

	local finalPoses = {}

	for name, target in pairs(poses) do

		local previous =
			rig.Poses[name] or CFrame.identity

		local result =
			previous:Lerp(target, alpha)

		rig.Poses[name] = result
		finalPoses[name] = result
	end

	--------------------------------------------------
	-- FOOT IK AFTER BASE ANIMATION
	--
	-- Important: no extra smoothing after IK.
	-- This prevents the controlling boot from
	-- lagging behind the ball.
	--------------------------------------------------

 local trickAt=char:GetAttribute("STRIKE_TrickAt")
 local t=typeof(trickAt)=="number" and (workspace:GetServerTimeNow()-trickAt)/.72 or -1
 if t>=0 and t<1 and char:GetAttribute("STRIKE_HasBall") then
  local move=char:GetAttribute("STRIKE_Trick")
  local side=char:GetAttribute("STRIKE_TrickSide") or 1
  local w=math.sin(math.pi*t)
  local function pose(name,x,y,z)
   finalPoses[name]=(finalPoses[name] or CFrame.identity):Lerp(CFrame.Angles(math.rad(x),math.rad(y),math.rad(z)),w)
  end
  pose("Waist",move=="FakeShot" and -22 or 8,side*25,side*12)
  pose("LeftShoulder",15,0,-35) pose("RightShoulder",-15,0,35)
  if move=="Roulette" or move=="Trickster" then
   finalPoses.Root=(finalPoses.Root or CFrame.identity)*CFrame.Angles(0,side*math.pi*2*t,0)
  end
  local swing=math.sin(t*math.pi*(move=="Stepover" and 4 or move=="Juggle" and 6 or 2))
  pose("LeftHip",25+35*swing,0,-side*12) pose("RightHip",25-35*swing,0,side*12)
  pose("LeftKnee",-35-25*math.max(0,swing),0,0) pose("RightKnee",-35-25*math.max(0,-swing),0,0)
 else
 	applyBallControl(
		char,
		rig,
		finalPoses,
		dt
	)
 end

	--------------------------------------------------
	
	--------------------------------------------------
	-- STRIKE | PROCEDURAL KICK ANIMATION
	--------------------------------------------------

	local shotAt = char:GetAttribute("STRIKE_ShotAt")

	if typeof(shotAt) == "number" then

		local age =
			workspace:GetServerTimeNow() - shotAt

		if age >= 0 and age < 0.48 then

			local foot =
				char:GetAttribute("STRIKE_ShotFoot")
				or "Right"

			if foot ~= "Left" then
				foot = "Right"
			end

			local other = foot == "Left"
				and "Right" or "Left"

			local power =
				char:GetAttribute("STRIKE_ShotPower")
				or 0.5

			local curve =
				char:GetAttribute("STRIKE_ShotCurve")
				or 0

			local volley =
				char:GetAttribute("STRIKE_IsVolley")

			local function ease(t)

				t = math.clamp(t, 0, 1)

				return t * t * (3 - 2 * t)
			end

			local hipAngle
			local kneeAngle
			local ankleAngle

			-- Fast backswing

			if age < 0.075 then

				local t = ease(age / 0.075)

				hipAngle = -28 * t
				kneeAngle = -65 * t
				ankleAngle = 12 * t

			-- Strike and follow through

			elseif age < 0.20 then

				local t = ease(
					(age - 0.075) / 0.125
				)

				hipAngle = -28 + (
					58 + power * 18
				) * t

				kneeAngle = -65 + 60 * t
				ankleAngle = 12 - 28 * t

			-- Recovery

			else

				local t = ease(
					(age - 0.20) / 0.28
				)

				hipAngle =
					(30 + power * 18) * (1 - t)

				kneeAngle = -5 * (1 - t)
				ankleAngle = -16 * (1 - t)
			end

			local weight = math.sin(
				math.pi
				* math.clamp(age / 0.48, 0, 1)
			)

			weight = math.clamp(weight * 1.7, 0, 1)

			if volley then
				hipAngle += 16 * weight
			end

			local kickHip = CFrame.Angles(
				math.rad(hipAngle),
				math.rad(curve * 12 * weight),
				0
			)

			local kickKnee = CFrame.Angles(
				math.rad(kneeAngle), 0, 0
			)

			local kickAnkle = CFrame.Angles(
				math.rad(ankleAngle), 0, 0
			)

			local function blendMotor(name, pose, w)

				if finalPoses[name] then

					finalPoses[name] =
						finalPoses[name]:Lerp(pose, w)
				end
			end

			blendMotor(foot.."Hip", kickHip, weight)
			blendMotor(foot.."Knee", kickKnee, weight)
			blendMotor(foot.."Ankle", kickAnkle, weight)

			-- Support leg remains in motion.

			blendMotor(
				other.."Knee",
				CFrame.Angles(math.rad(-18), 0, 0),
				weight * 0.4
			)

			-- Torso rotates into the shot.

			if finalPoses.Waist then

				finalPoses.Waist *=
					CFrame.Angles(
						math.rad(-5 * weight),
						math.rad(curve * 10 * weight),
						0
					)
			end

			-- Arms spread naturally for balance.

			blendMotor(
				"LeftShoulder",
				CFrame.Angles(
					math.rad(-12),
					0,
					math.rad(-23)
				),
				weight * 0.65
			)

			blendMotor(
				"RightShoulder",
				CFrame.Angles(
					math.rad(12),
					0,
					math.rad(23)
				),
				weight * 0.65
			)
		end
	end

	--------------------------------------------------


	--------------------------------------------------
	-- COMPETITIVE ACTION ANIMATION LAYER
	--------------------------------------------------

	local function actionPose(name, x, y, z, weight)

		if finalPoses[name] then

			finalPoses[name] =
				finalPoses[name]:Lerp(

					CFrame.Angles(
						math.rad(x),
						math.rad(y),
						math.rad(z)
					),

					math.clamp(weight, 0, 1)
				)
		end
	end

	local actionAt =
		char:GetAttribute("STRIKE_ActionAt")

	local actionKind =
		char:GetAttribute("STRIKE_ActionKind")

	if typeof(actionAt) == "number" then

		local age =
			workspace:GetServerTimeNow()
			- actionAt

		local duration = 0.55

		if age >= 0 and age < duration then

			local weight = math.sin(

				math.pi * age / duration
			)

			local side = char:GetAttribute(
				"STRIKE_ActionDirection"
			) or 1

			------------------------------------------
			-- TACKLE
			------------------------------------------

			if actionKind == "Tackle" then

				actionPose(
					"Waist",
					-24, 0, 0,
					weight
				)

				actionPose(
					"RightHip",
					55, 0, 0,
					weight
				)

				actionPose(
					"RightKnee",
					-12, 0, 0,
					weight
				)

				actionPose(
					"LeftHip",
					15, 0, 0,
					weight
				)

				actionPose(
					"LeftKnee",
					-60, 0, 0,
					weight
				)

			------------------------------------------
			-- HEADER
			------------------------------------------

			elseif actionKind == "Header" then

				actionPose(
					"Waist",
					-22, 0, 0,
					weight
				)

				actionPose(
					"Neck",
					-18, 0, 0,
					weight
				)

				actionPose(
					"LeftShoulder",
					-25, 0, -25,
					weight
				)

				actionPose(
					"RightShoulder",
					-25, 0, 25,
					weight
				)

			------------------------------------------
			-- SKILL MOVEMENT
			------------------------------------------

			elseif actionKind == "Skill" then

				actionPose(
					"Waist",
					-5, side * 15, side * 10,
					weight
				)

				actionPose(
					"LeftShoulder",
					-10, 0, -18,
					weight
				)

				actionPose(
					"RightShoulder",
					10, 0, 18,
					weight
				)

			------------------------------------------
			-- GOALKEEPER DIVE
			------------------------------------------

			elseif actionKind == "KeeperDive" and not char:GetAttribute("STRIKE_DiveAt") then

				actionPose(
					"Root",
					0, 0, -side * 65,
					weight
				)

				actionPose(
					"LeftShoulder",
					115, 0, -25,
					weight
				)

				actionPose(
					"RightShoulder",
					115, 0, 25,
					weight
				)

				actionPose(
					"LeftKnee",
					-24, 0, 0,
					weight
				)

				actionPose(
					"RightKnee",
					-24, 0, 0,
					weight
				)
			end
		end
	end

	--------------------------------------------------
	-- GOALKEEPER HOLDING POSE
	--------------------------------------------------

	rig.KeeperBlend = rig.KeeperBlend or 0

	local holding =
		char:GetAttribute("STRIKE_KeeperHold")

	rig.KeeperBlend = damp(
		rig.KeeperBlend,
		holding and 1 or 0,
		18,
		dt
	)

	local keeperWeight = rig.KeeperBlend

	if keeperWeight > 0.001 and not char:GetAttribute("STRIKE_Diving") and not char:GetAttribute("STRIKE_PickupAt") then
		for name,pose in pairs(Keeper.HoldPose()) do
			if finalPoses[name] then finalPoses[name] = finalPoses[name]:Lerp(pose,keeperWeight) end
		end
	end

	--------------------------------------------------



	--------------------------------------------------
	-- STRIKE | ELITE GOALKEEPER ANIMATION
	--------------------------------------------------

	local diveAt = char:GetAttribute(
		"STRIKE_DiveAt"
	)

	if typeof(diveAt) == "number" then

		local age =
			workspace:GetServerTimeNow()
			- diveAt

		local level =
			char:GetAttribute("STRIKE_DiveLevel")
			or "Middle"

		local side =
			char:GetAttribute("STRIKE_DiveSide")
			or 1

		local weight = 0

		if age >= 0 and age <= Dive.Duration then

			weight = Dive.Weight(age)
		end

		if weight > 0.001 then

			local divePoses = Dive.Pose(

				level,
				side,
				age
			)

			for name, pose in pairs(divePoses) do

				if finalPoses[name] then

					finalPoses[name] =
						finalPoses[name]:Lerp(
							pose,
							weight
						)
				end
			end
		end
	end

	--------------------------------------------------


-- Catching: bring both hands around the ball while the existing dive recovers.
	local catchAt = char:GetAttribute("STRIKE_CatchAt")
	if holding and typeof(catchAt) == "number" and char:GetAttribute("STRIKE_Diving") then
		local weight = Keeper.CatchWeight(workspace:GetServerTimeNow()-catchAt)
		for name,pose in pairs(Keeper.HoldPose()) do
			if finalPoses[name] then finalPoses[name] = finalPoses[name]:Lerp(pose,weight) end
		end
	end

	local pickupAt = char:GetAttribute("STRIKE_PickupAt")
	if typeof(pickupAt) == "number" then
		local age = workspace:GetServerTimeNow()-pickupAt
		if age >= 0 and age <= Keeper.PickupDuration then
			local weight = Keeper.Ease(age/.10)
			for name,pose in pairs(Keeper.PickupPose(age)) do
				if finalPoses[name] then finalPoses[name] = finalPoses[name]:Lerp(pose,weight) end
			end
		end
	end

	-- Drop kick: full-body windup, release, kick, follow-through and recovery.
	local puntAt = char:GetAttribute("STRIKE_PuntAt")
	if typeof(puntAt) == "number" then
		local age = workspace:GetServerTimeNow()-puntAt
		if age >= 0 and age <= Keeper.Duration then
			local weight = Keeper.Ease(age/.10)*(1-Keeper.Ease((age-.80)/.22))
			for name,pose in pairs(Keeper.PuntPose(age)) do
				if finalPoses[name] then finalPoses[name] = finalPoses[name]:Lerp(pose,weight) end
			end
		end
	end

-- Overhead two-handed throw-in, smoothly returning to normal movement.
	local throwAt=char:GetAttribute("STRIKE_ThrowAt")
	local throwReady=char:GetAttribute("STRIKE_RestartKind")=="Throw-in"
	local throwAge=typeof(throwAt)=="number" and workspace:GetServerTimeNow()-throwAt or 10
	if throwReady or throwAge<.65 then
		local windup=throwReady and Keeper.Ease((workspace:GetServerTimeNow()-(char:GetAttribute("STRIKE_RestartAt") or 0))/.35) or 1
		local follow=throwReady and 0 or Keeper.Ease(throwAge/.28)
		local weight=windup*(throwReady and 1 or 1-Keeper.Ease((throwAge-.28)/.37))
		for _,side in ipairs({"Left","Right"}) do
			actionPose(side.."Shoulder",166-96*follow,0,side=="Left" and -12 or 12,weight)
			actionPose(side.."Elbow",48-37*follow,0,0,weight)
		end
		actionPose("Waist",-12+27*follow,0,0,weight)
	end

-- APPLY FINAL MOTOR TRANSFORMS
	--------------------------------------------------

	for name, target in pairs(finalPoses) do

		local motor = rig.Motors[name]

		if motor then
			motor.Transform = target
		end
	end
end

--------------------------------------------------
-- UPDATE ALL CHARACTERS
--------------------------------------------------

RunService.PreSimulation:Connect(function(dt)

	dt = math.min(dt, 0.05)

	for char, rig in pairs(rigs) do

		if char.Parent then
			updateRig(char, rig, dt)
		else
			rigs[char] = nil
		end
	end
end)

--------------------------------------------------
-- SPRINT CAMERA
--------------------------------------------------

RunService.RenderStepped:Connect(function(dt)

	if player:GetAttribute("STRIKE_ReplayActive") then return end
	local camera = workspace.CurrentCamera
	local char = player.Character

	if not camera or not char then return end

	local rig = rigs[char]
	if not rig then return end

	local target = lerp(
		CONFIG.NormalFOV,
		CONFIG.RunFOV,
		rig.Run * rig.Move
	)

	camera.FieldOfView = damp(
		camera.FieldOfView,
		target,
		7, dt
	)
end)

print("STRIKE | INTEGRATED MOVEMENT V4 ACTIVE")
