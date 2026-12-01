-- STRIKE | NATURAL GOALKEEPING V3
-- Shared procedural animation and physics engine

local Dive = {}

Dive.Duration = 1.42
Dive.LaunchTime = 0.085
Dive.ContactStart = 0.13
Dive.ContactEnd = 0.64

Dive.Profiles = {

	Low = {
		SideSpeed = 17,
		ForwardSpeed = 6,
		Lift = 5,

		BodyTilt = 88,
		PelvisDrop = 1.45,
		Shoulder = 164
	},

	Middle = {
		SideSpeed = 21,
		ForwardSpeed = 6.5,
		Lift = 23,

		BodyTilt = 76,
		PelvisDrop = 0.65,
		Shoulder = 172
	},

	High = {
		SideSpeed = 19,
		ForwardSpeed = 7,
		Lift = 36,

		BodyTilt = 57,
		PelvisDrop = 0.1,
		Shoulder = 178
	}
}

--------------------------------------------------
-- INTERPOLATION
--------------------------------------------------

local function smooth(t)

	t = math.clamp(t, 0, 1)

	return t * t * t * (t * (t * 6 - 15) + 10)
end

local function angles(x, y, z)

	return CFrame.Angles(
		math.rad(x),
		math.rad(y),
		math.rad(z)
	)
end

local function blend(a, b, t)

	local result = {}

	for name, pose in pairs(a) do

		result[name] = pose:Lerp(
			b[name] or CFrame.identity,
			t
		)
	end

	for name, pose in pairs(b) do

		if not result[name] then

			result[name] = CFrame.identity:Lerp(
				pose,
				t
			)
		end
	end

	return result
end

--------------------------------------------------
-- NATURAL ACCELERATION
--------------------------------------------------


function Dive.Motion(age)

	if age < 0 or age > 0.95 then
		return 0
	end

	local rise = math.clamp(
		(age - 0.025) / 0.19,
		0,
		1
	)

	local fall = math.clamp(
		(age - 0.28) / 0.67,
		0,
		1
	)

	rise = rise * rise * (3 - 2 * rise)
	fall = fall * fall * (3 - 2 * fall)

	return rise * (1 - fall)
end

function Dive.Weight(age)

	if age < 0 or age >= Dive.Duration then

		return 0
	end

	local enter = smooth(age / 0.12)

	local exit = 1 - smooth(
		(age - 1.18) / 0.24
	)

	return enter * exit
end

--------------------------------------------------
-- BUILD ANATOMICAL KEYFRAMES
--------------------------------------------------

local function buildFrames(level, side)

	local p = Dive.Profiles[level]
		or Dive.Profiles.Middle

	local near = side < 0 and "Left" or "Right"
	local far = side < 0 and "Right" or "Left"

	local nearSign = side
	local farSign = -side

	--------------------------------------------------
	-- READY STANCE
	--------------------------------------------------

	local ready = {

		Root = CFrame.new(0, -0.18, 0),

		Waist = angles(-12, 0, 0),
		Neck = angles(8, 0, 0),

		LeftHip = angles(17, 0, -7),
		RightHip = angles(17, 0, 7),

		LeftKnee = angles(-28, 0, 0),
		RightKnee = angles(-28, 0, 0),

		LeftAnkle = angles(11, 0, 0),
		RightAnkle = angles(11, 0, 0),

		LeftShoulder = angles(28, 0, -20),
		RightShoulder = angles(28, 0, 20),

		LeftElbow = angles(52, 0, 0),
		RightElbow = angles(52, 0, 0)
	}

	--------------------------------------------------
	-- LOAD WEIGHT ONTO PUSHING LEG
	--------------------------------------------------

	local load = {

		Root = CFrame.new(
			-side * 0.18,
			-0.48,
			0.08
		) * angles(-8, 0, side * 10),

		Waist = angles(-18, side * 12, -side * 8),
		Neck = angles(12, -side * 12, side * 6)
	}

	load[near.."Hip"] = angles(30, 0, nearSign * 12)
	load[far.."Hip"] = angles(45, 0, farSign * 9)

	load[near.."Knee"] = angles(-52, 0, 0)
	load[far.."Knee"] = angles(-78, 0, 0)

	load[near.."Ankle"] = angles(22, 0, 0)
	load[far.."Ankle"] = angles(30, 0, 0)

	load[near.."Shoulder"] = angles(45, 0, nearSign * 20)
	load[far.."Shoulder"] = angles(-24, 0, farSign * 14)

	load[near.."Elbow"] = angles(65, 0, 0)
	load[far.."Elbow"] = angles(35, 0, 0)

	--------------------------------------------------
	-- EXPLOSIVE PUSH OFF
	--------------------------------------------------

	local launch = {

		Root = CFrame.new(
			side * 0.10,
			-0.12,
			-0.10
		) * angles(-8, side * 8, -side * 35),

		Waist = angles(-9, side * 12, -side * 8),
		Neck = angles(3, -side * 12, side * 10)
	}

	launch[near.."Hip"] = angles(18, 0, nearSign * 10)
	launch[far.."Hip"] = angles(-22, 0, farSign * 8)

	launch[near.."Knee"] = angles(-30, 0, 0)
	launch[far.."Knee"] = angles(-8, 0, 0)

	launch[near.."Ankle"] = angles(12, 0, 0)
	launch[far.."Ankle"] = angles(-18, 0, 0)

	launch[near.."Shoulder"] = angles(125, 0, nearSign * 12)
	launch[far.."Shoulder"] = angles(85, 0, farSign * 18)

	launch[near.."Elbow"] = angles(25, 0, 0)
	launch[far.."Elbow"] = angles(55, 0, 0)

	--------------------------------------------------
	-- FULL EXTENSION
	--------------------------------------------------

	local extend = {

		Root = CFrame.new(
			side * 0.16,
			-p.PelvisDrop,
			-0.18
		) * angles(
			-6,
			side * 12,
			-side * p.BodyTilt
		),

		Waist = angles(-7, side * 9, -side * 5),
		Neck = angles(-5, -side * 14, side * 13)
	}

	extend[near.."Shoulder"] = angles(
		p.Shoulder,
		0,
		nearSign * 8
	)

	extend[far.."Shoulder"] = angles(
		p.Shoulder - 19,
		0,
		farSign * 17
	)

	extend[near.."Elbow"] = angles(7, 0, 0)
	extend[far.."Elbow"] = angles(21, 0, 0)

	extend[near.."Wrist"] = angles(8, 0, 0)
	extend[far.."Wrist"] = angles(14, 0, 0)

	extend[near.."Hip"] = angles(12, 0, nearSign * 7)
	extend[far.."Hip"] = angles(-15, 0, farSign * 12)

	extend[near.."Knee"] = angles(-17, 0, 0)
	extend[far.."Knee"] = angles(-35, 0, 0)

	extend[near.."Ankle"] = angles(-12, 0, 0)
	extend[far.."Ankle"] = angles(-18, 0, 0)

	--------------------------------------------------
	-- TRAILING LIMBS AND FOLLOW THROUGH
	--------------------------------------------------

	local follow = table.clone(extend)

	follow.Root = CFrame.new(
		side * 0.23,
		-math.max(p.PelvisDrop, 0.65),
		-0.22
	) * angles(-12, side * 18, -side * 84)

	follow[near.."Shoulder"] = angles(158, 0, nearSign * 12)
	follow[far.."Shoulder"] = angles(133, 0, farSign * 22)

	follow[near.."Elbow"] = angles(19, 0, 0)
	follow[far.."Elbow"] = angles(38, 0, 0)

	follow[near.."Knee"] = angles(-35, 0, 0)
	follow[far.."Knee"] = angles(-55, 0, 0)

	--------------------------------------------------
	-- LANDING AND IMPACT ABSORPTION
	--------------------------------------------------

	local land = {

		Root = CFrame.new(
			side * 0.18,
			-1.75,
			-0.20
		) * angles(-10, side * 20, -side * 88),

		Waist = angles(12, side * 12, side * 8),
		Neck = angles(18, -side * 10, side * 14)
	}

	land[near.."Shoulder"] = angles(112, 0, nearSign * 18)
	land[far.."Shoulder"] = angles(80, 0, farSign * 24)

	land[near.."Elbow"] = angles(55, 0, 0)
	land[far.."Elbow"] = angles(88, 0, 0)

	land[near.."Hip"] = angles(30, 0, nearSign * 8)
	land[far.."Hip"] = angles(45, 0, farSign * 12)

	land[near.."Knee"] = angles(-65, 0, 0)
	land[far.."Knee"] = angles(-90, 0, 0)

	--------------------------------------------------
	-- PLANT HAND AND BEGIN GETTING UP
	--------------------------------------------------

	local recover = {

		Root = CFrame.new(
			side * 0.08,
			-0.95,
			-0.10
		) * angles(-20, side * 12, -side * 38),

		Waist = angles(-22, side * 8, -side * 5),
		Neck = angles(15, -side * 8, side * 8)
	}

	recover[near.."Shoulder"] = angles(15, 0, nearSign * 30)
	recover[far.."Shoulder"] = angles(48, 0, farSign * 18)

	recover[near.."Elbow"] = angles(15, 0, 0)
	recover[far.."Elbow"] = angles(65, 0, 0)

	recover[near.."Hip"] = angles(45, 0, nearSign * 8)
	recover[far.."Hip"] = angles(65, 0, farSign * 12)

	recover[near.."Knee"] = angles(-85, 0, 0)
	recover[far.."Knee"] = angles(-105, 0, 0)

	--------------------------------------------------
	-- TIMELINE
	--------------------------------------------------

	return {

		{0.00, ready},
		{0.085, load},
		{0.19, launch},
		{0.32, extend},
		{0.60, follow},
		{0.80, land},
		{1.06, recover},
		{1.25, ready},
		{1.42, {}}
	}
end

--------------------------------------------------
-- CACHE ALL SIX ANIMATIONS
--------------------------------------------------

local animations = {}

for level in pairs(Dive.Profiles) do

	animations[level] = {

		[-1] = buildFrames(level, -1),
		[1] = buildFrames(level, 1)
	}
end

--------------------------------------------------
-- SAMPLE CONNECTED ANIMATION
--------------------------------------------------

function Dive.Pose(level, side, age)

	level = animations[level] and level or "Middle"
	side = side < 0 and -1 or 1

	local frames = animations[level][side]

	age = math.clamp(age, 0, Dive.Duration)

	for i = 1, #frames - 1 do

		local a = frames[i]
		local b = frames[i + 1]

		if age <= b[1] then

			local t = smooth(
				(age - a[1]) / (b[1] - a[1])
			)

			return blend(a[2], b[2], t)
		end
	end

	return {}
end

--------------------------------------------------
-- MOTOR CACHE
--------------------------------------------------

function Dive.GetMotors(character)

	local motors = {}

	for _, object in ipairs(character:GetDescendants()) do

		if object:IsA("Motor6D") then

			motors[object.Name] = object
		end
	end

	return motors
end

--------------------------------------------------
-- SERVER-SIDE HAND KINEMATICS
--------------------------------------------------

function Dive.Hands(rootFrame, motors, level, side, age)

	local poses = Dive.Pose(level, side, age)
	local weight = Dive.Weight(age)

	local function follow(parentFrame, name)

		local motor = motors[name]

		if not motor or not parentFrame then

			return nil
		end

		local pose = CFrame.identity:Lerp(
			poses[name] or CFrame.identity,
			weight
		)

		return parentFrame
			* motor.C0
			* pose
			* motor.C1:Inverse()
	end

	local pelvis = follow(rootFrame, "Root")
	local torso = follow(pelvis, "Waist")

	local hands = {}

	for _, limb in ipairs({"Left", "Right"}) do

		local upper = follow(
			torso,
			limb.."Shoulder"
		)

		local lower = follow(
			upper,
			limb.."Elbow"
		)

		local hand = follow(
			lower,
			limb.."Wrist"
		)

		if hand then

			hands[limb] = hand.Position
		end
	end

	return hands
end

return Dive