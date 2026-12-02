-- STRIKE | BALL ENGINE V7
-- V6 locked possession + shooting + curves + volleys

local Career=require(script.Parent:WaitForChild("STRIKE_Career"))
local Arena=require(script.Parent:WaitForChild("STRIKE_ArenaRotation"))
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Dive = require(
	RS:WaitForChild("STRIKE_KeeperDive")
)


local Keeper = require(RS:WaitForChild("STRIKE_KeeperPossession"))
local Avatar = require(RS:WaitForChild("STRIKE_Avatar"))
local Rules = require(RS:WaitForChild("STRIKE_MatchRules"))
local Bots = require(RS:WaitForChild("STRIKE_Bots"))

local Physics = require(
	RS:WaitForChild("STRIKE_ShotPhysics")
)

local pitch = workspace:WaitForChild("STRIKE_TestGround")
local floor = pitch:WaitForChild("Pitch")
local ball = pitch:WaitForChild("Football")
local touchLast,touchPrevious,touchTime,touchTeam
local function careerTouch(p)
 if not p or not p.Team then touchLast=nil touchPrevious=nil touchTeam=nil return end
 if touchTeam~=p.Team then touchPrevious=nil touchLast=nil end
 if touchLast~=p then touchPrevious=touchLast touchLast=p touchTime=os.clock() end
 touchTeam=p.Team
end
local function bumpEpoch()
 careerTouch(nil)
 ball:SetAttribute("STRIKE_BallEpoch",(ball:GetAttribute("STRIKE_BallEpoch") or 0)+1)
 Rules.ResetSample()
end
bumpEpoch()

--------------------------------------------------
-- SETTINGS
--------------------------------------------------

local CONFIG = {

	BallSize = 1.15,

	PickupDistance = 3.5,
	MaxPickupSpeed = 43,
	PickupCooldown = 0.55,

	IdleForward = 0.48,
	WalkForward = 0.55,
	RunForward = 0.70,

	SideDistance = 0.34,

	WalkFrequency = 1.20,
	RunFrequency = 1.65,

	TransferSmoothness = 24,

	ShotCooldown = 0.40,
	ShooterPickupDelay = 0.85,

	VolleyDistance = 3.1,
	VolleyHeight = 4.0,
	VolleyWindow = 0.24,

	PointerColor = Color3.fromRGB(255, 221, 65)
}

--------------------------------------------------
-- REMOTE EVENT
--------------------------------------------------

local remote = RS:FindFirstChild("STRIKE_Shoot")

if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "STRIKE_Shoot"
	remote.Parent = RS
end

--------------------------------------------------
-- BALL SETUP
--------------------------------------------------

for _, object in ipairs(ball:GetChildren()) do

	if object.Name:match("^STRIKE_") then
		object:Destroy()
	end
end

ball.Size = Vector3.one * CONFIG.BallSize
ball.Anchored = false
ball.Massless = false
ball.CanCollide = true
ball.CanTouch = true
ball.CanQuery = true
ball.RootPriority = -127

ball.CustomPhysicalProperties =
	PhysicalProperties.new(
		0.65, 0.19, 0.58, 3, 3
	)

ball:SetNetworkOwner(nil)

local radius = ball.Size.Y / 2

local spawnCFrame = ball.CFrame

ball:SetAttribute("OwnerUserId", 0)
ball:SetAttribute("Possessed", false)
ball:SetAttribute("ControlSide", 0)
ball:SetAttribute("ShotTime", 0)
ball:SetAttribute("ShotCurve", 0)

--------------------------------------------------
-- PHYSICAL SHOT FORCE
--------------------------------------------------

local shotAttachment = Instance.new("Attachment")
shotAttachment.Name = "STRIKE_ShotAttachment"
shotAttachment.Parent = ball

local shotForce = Instance.new("VectorForce")
shotForce.Name = "STRIKE_ShotForce"
shotForce.Attachment0 = shotAttachment

shotForce.RelativeTo =
	Enum.ActuatorRelativeTo.World

shotForce.ApplyAtCenterOfMass = true
shotForce.Force = Vector3.zero
shotForce.Enabled = false
shotForce.Parent = ball

--------------------------------------------------
-- STATE
--------------------------------------------------

local owner
local character
local humanoid
local root
local controlWeld
local pendingKick
local keeperMotors
local keeperPickup

local nextPickup = 0

local phase = 0
local sideOffset = 0
local forwardOffset = 0
local movementBlend = 0
local runBlend = 0

local rollingRotation = CFrame.identity

local shotTime
local shotCurve = 0

local charges = {}
local pendingVolleys = {}
local lastShots = {}
local pickupLocks = {}
local lastBegin = {}

--------------------------------------------------
-- UTILITY
--------------------------------------------------

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function damp(a, b, speed, dt)
	return lerp(
		a, b,
		1 - math.exp(-speed * dt)
	)
end

local function smoothstep(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function groundY()
	return floor.Position.Y + floor.Size.Y / 2
end

local function getCharacter(player)

	local char = player.Character

	if not char then return end

	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")

	if not hrp or not hum then return end
	if hum.Health <= 0 or hrp.Anchored then return end
	if char:GetAttribute("STRIKE_Ragdolled") then return end

	return char, hrp, hum
end

--------------------------------------------------
-- POSSESSION POINTER
--------------------------------------------------

local function removePointer(char)

	if not char then return end

	local pointer = char:FindFirstChild(
		"STRIKE_Pointer", true
	)

	if pointer then
		pointer:Destroy()
	end
end

local function createPointer(char)

	removePointer(char)

	local head = char:FindFirstChild("Head")
	if not head then return end

	local gui = Instance.new("BillboardGui")
	gui.Name = "STRIKE_Pointer"
	gui.Adornee = head
	gui.Size = UDim2.fromOffset(26, 22)

	gui.StudsOffsetWorldSpace =
		Vector3.new(0, 1.05, 0)

	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.Parent = head

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "▼"
	label.TextColor3 = CONFIG.PointerColor
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(25, 25, 30)
	stroke.Thickness = 1.5
	stroke.Parent = label
end

--------------------------------------------------
-- STOP SHOT PHYSICS
--------------------------------------------------

local function stopShotPhysics()

	shotTime = nil
	shotCurve = 0

	shotForce.Force = Vector3.zero
	shotForce.Enabled = false

	ball:SetAttribute("ShotTime", 0)
	ball:SetAttribute("ShotCurve", 0)
end

--------------------------------------------------
-- RELEASE POSSESSION
--------------------------------------------------

local function releaseBall(releaseVelocity)
	if character then
		character:SetAttribute("STRIKE_CatchAt", nil)
		character:SetAttribute("STRIKE_PickupAt", nil)
		character:SetAttribute("STRIKE_PickupDirection", nil)
		character:SetAttribute("STRIKE_HoldUntil", nil)
		if pendingKick and pendingKick.Punt then
			character:SetAttribute("STRIKE_PuntAt", nil)
			character:SetAttribute("STRIKE_PuntDirection", nil)
		end
	end
	keeperMotors = nil
	keeperPickup = nil

	if character then

		character:SetAttribute(
			"STRIKE_KeeperHold",
			false
		)
	end


	pendingKick = nil


	local inherited = Vector3.zero
	local previousRoot = root

	if root and root.Parent then
		inherited = flat(
			root.AssemblyLinearVelocity
		)
	end

	if controlWeld then
		controlWeld:Destroy()
		controlWeld = nil
	end

	if character then

		character:SetAttribute(
			"STRIKE_HasBall", false
		)

		removePointer(character)
	end

	owner = nil
	character = nil
	humanoid = nil
	root = nil

	ball.Massless = false
	ball.CanCollide = true
	ball.CanTouch = true

	ball:SetAttribute("OwnerUserId", 0)
	ball:SetAttribute("Possessed", false)
	ball:SetAttribute("ControlSide", 0)

	if previousRoot and previousRoot.Parent then

		pcall(function()
			previousRoot:SetNetworkOwnershipAuto()
		end)
	end

	pcall(function()
		ball:SetNetworkOwner(nil)
	end)

	ball.AssemblyLinearVelocity =
		releaseVelocity or inherited

	ball.AssemblyAngularVelocity =
		Vector3.yAxis:Cross(
			flat(ball.AssemblyLinearVelocity)
		) / radius

	nextPickup = os.clock() + CONFIG.PickupCooldown
end

--------------------------------------------------
-- GIVE POSSESSION
--------------------------------------------------

local function possess(player, initialOffset)

	local char, hrp, hum = getCharacter(player)

	if not char then return end

	stopShotPhysics()

	owner = player
	character = char
	root = hrp
	humanoid = hum

	phase = 0
	movementBlend = 0
	runBlend = 0

	local relative = root.CFrame:PointToObjectSpace(
		ball.Position
	)

	sideOffset = math.clamp(
		relative.X,
		-CONFIG.SideDistance,
		CONFIG.SideDistance
	)

	forwardOffset = CONFIG.IdleForward

	rollingRotation = CFrame.identity

	ball.CanCollide = false
	ball.CanTouch = false
	ball.Massless = true

	local height =
		-humanoid.HipHeight
	-root.Size.Y / 2
		+ radius

	local offset = initialOffset or CFrame.new(
		sideOffset,
		height,
		-forwardOffset
	)

	ball.CFrame = root.CFrame * offset

	controlWeld = Instance.new("Weld")
	controlWeld.Name = "STRIKE_PossessionWeld"

	controlWeld.Part0 = root
	controlWeld.Part1 = ball

	controlWeld.C0 = offset
	controlWeld.C1 = CFrame.identity

	controlWeld.Parent = ball

	pcall(function()
		root:SetNetworkOwner(player)
	end)

	ball:SetAttribute("OwnerUserId", player.UserId)
	ball:SetAttribute("Possessed", true)
	ball:SetAttribute("ControlSide", sideOffset)

	char:SetAttribute("STRIKE_HasBall", true)
	char:SetAttribute("STRIKE_AIProtectedAt",workspace:GetServerTimeNow())
	player:SetAttribute("STRIKE_PassCallUntil",0)

	careerTouch(player)
 ball:SetAttribute("STRIKE_LastTouch",player.UserId)
	ball:SetAttribute("STRIKE_LastTouchTeam",player.Team and player.Team.Name or "")
	ball:SetAttribute("STRIKE_DirectThrow",false)

	createPointer(char)
end


--------------------------------------------------
-- AUTOMATIC BALL COLLECTION
--------------------------------------------------

local function findPlayer()
 if ball:GetAttribute("STRIKE_AIHold") then return end
	if math.abs(ball.Position.X)>=Rules.Touchline+radius or math.abs(ball.Position.Z)>=Rules.GoalLine+radius then return end

	local now = os.clock()

	if now < nextPickup then return end

	if ball.AssemblyLinearVelocity.Magnitude
		> CONFIG.MaxPickupSpeed then

		return
	end

	local closest
	local best = CONFIG.PickupDistance

	for _, player in ipairs(Players:GetPlayers()) do

		if (player:GetAttribute("STRIKE_Position") or "") == "" then continue end
		if now < (pickupLocks[player] or 0) then
			continue
		end

		local char, hrp, hum = getCharacter(player)

		if not char or char:GetAttribute("STRIKE_Diving") then continue end

		if hum.FloorMaterial == Enum.Material.Air then
			continue
		end

		local distance = flat(
			ball.Position - hrp.Position
		).Magnitude

		local footY =
			hrp.Position.Y
		- hum.HipHeight
		- hrp.Size.Y / 2

		local height = ball.Position.Y - footY

		if distance < best
			and height >= -0.2
			and height <= 1.5 then

			closest = player
			best = distance
		end
	end

	return closest
end

--------------------------------------------------
-- V6 FOOT TRANSFER
--------------------------------------------------

local function getSidePosition(cycle)

	cycle %= 1

	local side = CONFIG.SideDistance

	if cycle < 0.32 then

		return side

	elseif cycle < 0.50 then

		return lerp(
			side,
			-side,
			smoothstep((cycle - 0.32) / 0.18)
		)

	elseif cycle < 0.82 then

		return -side

	else

		return lerp(
			-side,
			side,
			smoothstep((cycle - 0.82) / 0.18)
		)
	end
end

--------------------------------------------------
-- V6 POSSESSION MOVEMENT
--------------------------------------------------

local function updatePossession(dt)

	if owner and character
		and root and root.Parent
		and humanoid and humanoid.Health > 0
		and owner.Character == character
		and controlWeld and controlWeld.Parent
		and character:GetAttribute("STRIKE_KeeperHold")
		and not character:GetAttribute("STRIKE_Ragdolled") then
		if keeperPickup then
			local age = workspace:GetServerTimeNow()-keeperPickup.Started
			local offset = Keeper.PickupOffset(keeperMotors,age,keeperPickup.Offset)
			local p = root.CFrame:PointToWorldSpace(offset.Position)
			if p.Y < groundY()+radius then offset = CFrame.new(root.CFrame:PointToObjectSpace(Vector3.new(p.X,groundY()+radius,p.Z))) end
			controlWeld.C0 = offset
			if age >= Keeper.PickupDuration then
				keeperPickup = nil
				character:SetAttribute("STRIKE_PickupAt",nil)
				character:SetAttribute("STRIKE_PickupDirection",nil)
			end
			return
		end
		if not character:GetAttribute("STRIKE_Diving") and not (pendingKick and pendingKick.Punt) then
			keeperMotors = keeperMotors or Dive.GetMotors(character)
			controlWeld.C0 = controlWeld.C0:Lerp(Keeper.HoldOffset(keeperMotors), 1-math.exp(-18*dt))
		end
		return
	end



	if not owner
		or not root
		or not root.Parent
		or not humanoid
		or humanoid.Health <= 0
		or owner.Character ~= character
		or not controlWeld
		or not controlWeld.Parent then

		releaseBall()
		return
	end

	if character:GetAttribute("STRIKE_Ragdolled") then
		releaseBall()
		return
	end

	if humanoid:GetState()
		== Enum.HumanoidStateType.Jumping

		or (
			humanoid.FloorMaterial == Enum.Material.Air
				and math.abs(root.AssemblyLinearVelocity.Y) > 7
		) then

		releaseBall()
		return
	end

	-- Keep the ball under the same foot
	-- during the brief shooting windup.

	if pendingKick
		and pendingKick.Weld == controlWeld then

		return
	end

	if character:GetAttribute("STRIKE_KeeperHold") then
		return
	end

	local trickAt=character:GetAttribute("STRIKE_TrickAt")
 if typeof(trickAt)=="number" then
  local t=(workspace:GetServerTimeNow()-trickAt)/.72
  if t>=0 and t<1 then
   local move=character:GetAttribute("STRIKE_Trick") local side=character:GetAttribute("STRIKE_TrickSide") or 1
   local wave=math.sin(math.pi*t) local x,z,h=side*.45*wave,-.65,0
   if move=="Elastico" then x=side*.85*math.sin(2*math.pi*t) elseif move=="DragBack" then z=-.65+.65*wave elseif move=="Heel" or move=="Nutmeg" then z=-.65-1.1*wave elseif move=="Rainbow" or move=="Sombrero" then h=2.6*wave z=-.65+1.15*math.sin(2*math.pi*t) elseif move=="Juggle" then h=1.25*math.abs(math.sin(3*math.pi*t)) elseif move=="Roulette" or move=="Trickster" then x=.8*math.sin(2*math.pi*t) z=-.65+.65*wave elseif move=="Stepover" then x=.32*math.sin(4*math.pi*t) elseif move=="FakeShot" then z=-.65-.4*wave end
   local target=Vector3.new(x,-humanoid.HipHeight-root.Size.Y/2+radius+h,z)
   controlWeld.C0=CFrame.new(controlWeld.C0.Position:Lerp(target,1-math.exp(-25*dt)))
   return
  end
 end
 local velocity = flat(
		root.AssemblyLinearVelocity
	)

	local speed = velocity.Magnitude

	movementBlend = damp(
		movementBlend,
		math.clamp(speed / 5, 0, 1),
		14, dt
	)

	runBlend = damp(
		runBlend,
		math.clamp((speed - 12) / 9, 0, 1),
		12, dt
	)

	local frequency = lerp(
		CONFIG.WalkFrequency,
		CONFIG.RunFrequency,
		runBlend
	)

	phase = (
		phase + dt * frequency * movementBlend
	) % 1

	local targetSide = lerp(
		CONFIG.SideDistance,
		getSidePosition(phase),
		movementBlend
	)

	local skillUntil =
		character:GetAttribute("STRIKE_SkillUntil")
		or 0

	if workspace:GetServerTimeNow() < skillUntil then

		targetSide =
			character:GetAttribute("STRIKE_SkillSide")
			or targetSide
	end

	local targetForward = lerp(
		CONFIG.IdleForward,
		lerp(
			CONFIG.WalkForward,
			CONFIG.RunForward,
			runBlend
		),
		movementBlend
	)

	local oldSide = sideOffset
	local oldForward = forwardOffset

	sideOffset = damp(
		sideOffset,
		targetSide,
		CONFIG.TransferSmoothness,
		dt
	)

	forwardOffset = damp(
		forwardOffset,
		targetForward,
		CONFIG.TransferSmoothness,
		dt
	)

	sideOffset = math.clamp(
		sideOffset,
		-CONFIG.SideDistance,
		CONFIG.SideDistance
	)

	forwardOffset = math.clamp(
		forwardOffset,
		CONFIG.IdleForward,
		CONFIG.RunForward
	)

	local localVelocity =
		root.CFrame:VectorToObjectSpace(velocity)

	local offsetVelocity = Vector3.new(
		(sideOffset - oldSide) / math.max(dt, 0.001),
		0,
		-(forwardOffset - oldForward)
			/ math.max(dt, 0.001)
	)

	local rollVelocity =
		flat(localVelocity) + offsetVelocity

	local axis =
		Vector3.yAxis:Cross(rollVelocity)

	if axis.Magnitude > 0.01 then

		rollingRotation =
			CFrame.fromAxisAngle(
				axis.Unit,
				axis.Magnitude * dt / radius
			) * rollingRotation
	end

	local height =
		-humanoid.HipHeight
	-root.Size.Y / 2
		+ radius

	controlWeld.C0 =
		CFrame.new(
			sideOffset,
			height,
			-forwardOffset
		) * rollingRotation

	ball:SetAttribute("ControlSide", sideOffset)
end

--------------------------------------------------
-- VOLLEY ELIGIBILITY
--------------------------------------------------

local function canVolley(player)
 if ball:GetAttribute("STRIKE_AIHold") then return false end

	if ball:GetAttribute("STRIKE_MatchLocked") then
		return false
	end


	if owner then return false end

	local char, hrp, hum = getCharacter(player)

	if not char or char:GetAttribute("STRIKE_Diving") then return false end

	local relative = ball.Position - hrp.Position

	local distance = flat(relative).Magnitude

	local footY =
		hrp.Position.Y
	- hum.HipHeight
	- hrp.Size.Y / 2

	local height = ball.Position.Y - footY

	if distance > CONFIG.VolleyDistance then
		return false
	end

	if height < -0.2
		or height > CONFIG.VolleyHeight then

		return false
	end

	-- Prevent volleys through obstacles.

	local params = RaycastParams.new()

	params.FilterType =
		Enum.RaycastFilterType.Exclude

	params.FilterDescendantsInstances = {
		char, ball
	}

	local hit = workspace:Raycast(
		hrp.Position,
		relative,
		params
	)

	if hit and hit.Instance.CanCollide then
		return false
	end

	return true
end

--------------------------------------------------
-- TEMPORARILY IGNORE SHOOTER COLLISIONS
--------------------------------------------------

local function ignoreShooter(char)

	local constraints = {}

	for _, part in ipairs(char:GetDescendants()) do

		if part:IsA("BasePart") then

			local nc = Instance.new(
				"NoCollisionConstraint"
			)

			nc.Name = "STRIKE_KickCollision"
			nc.Part0 = ball
			nc.Part1 = part
			nc.Parent = ball

			table.insert(constraints, nc)
		end
	end

	task.delay(0.30, function()

		for _, nc in ipairs(constraints) do

			if nc.Parent then
				nc:Destroy()
			end
		end
	end)
end

--------------------------------------------------
-- EXECUTE SHOT
--------------------------------------------------

local function shoot(
	player,
	aim,
	power,
	curve,
	animationStart,
	forcedFoot,
	isPunt
)


	local char, hrp, hum = getCharacter(player)

	if not char or char:GetAttribute("STRIKE_Diving") or ball:GetAttribute("STRIKE_MatchLocked") then return false end

	local now = os.clock()

	if now - (lastShots[player] or -100)
		< CONFIG.ShotCooldown then

		return false
	end

	if owner and owner ~= player then
		return false
	end

	local freeStrike = owner == nil

	local isVolley =
		freeStrike
		and ball.Position.Y
			> groundY() + radius + 0.20


	if freeStrike and not canVolley(player) then
		return false
	end

	local relative = hrp.CFrame:PointToObjectSpace(
		ball.Position
	)

	local shootingFoot =
		forcedFoot or (relative.X >= 0 and "Right" or "Left")

	local launchVelocity = Physics.Launch(
		aim,
		power,
		hrp.CFrame.LookVector
	, player:GetAttribute("STRIKE_Style"))

	--------------------------------------------------
	-- DETACH POSSESSION WELD
	--------------------------------------------------

	ignoreShooter(char)

	if owner == player then

		releaseBall(launchVelocity)

	else

		ball.AssemblyLinearVelocity = launchVelocity

		pcall(function()
			ball:SetNetworkOwner(nil)
		end)
	end

	--------------------------------------------------
	-- INITIAL BALL SPIN
	--------------------------------------------------

	local initialSpin = Physics.InitialSpin(
		launchVelocity,
		curve,
		power,
		radius
	, player:GetAttribute("STRIKE_Style"))

	ball.AssemblyAngularVelocity = initialSpin

	--------------------------------------------------


-- ACTIVATE PHYSICAL CURVE
	--------------------------------------------------

	shotTime = workspace:GetServerTimeNow()
	shotCurve = curve

	shotForce.Enabled = true

	ball:SetAttribute("ShotTime", shotTime)
	ball:SetAttribute("ShotCurve", curve)

	lastShots[player] = now

	careerTouch(player)
 ball:SetAttribute("STRIKE_LastTouch",player.UserId)
	ball:SetAttribute("STRIKE_LastTouchTeam",player.Team and player.Team.Name or "")
	ball:SetAttribute("STRIKE_DirectThrow",false)


	pickupLocks[player] =
		now + CONFIG.ShooterPickupDelay

	nextPickup = now + 0.30

	--------------------------------------------------
	-- ANIMATION REPLICATION
	--------------------------------------------------

	if not isPunt then
	char:SetAttribute("STRIKE_ShotFoot", shootingFoot)
	char:SetAttribute("STRIKE_ShotPower", power)
	char:SetAttribute("STRIKE_ShotCurve", curve)
	char:SetAttribute("STRIKE_IsVolley", isVolley)
	char:SetAttribute(
		"STRIKE_ShotAt",
		animationStart
			or (shotTime - Physics.KickWindup)
	)
	end


	remote:FireClient(
		player,
		"ShotConfirmed",
		isVolley
	)

	return true
end

--------------------------------------------------
-- VALIDATE CAMERA DIRECTION
--------------------------------------------------

local function queueKeeperPunt(player, aim, power, curve)
	if pendingKick or keeperPickup or ball:GetAttribute("STRIKE_MatchLocked") then return end
	local char, hrp, hum = getCharacter(player)
	if not char or not controlWeld or owner ~= player or not char:GetAttribute("STRIKE_KeeperHold") or char:GetAttribute("STRIKE_Diving") then return end
	if os.clock() - (lastShots[player] or -100) < CONFIG.ShotCooldown then return end
	local now = workspace:GetServerTimeNow()
	local deadline = char:GetAttribute("STRIKE_HoldUntil") or 0
	if deadline - now < Keeper.ContactTime then return end
	aim = Keeper.Aim(aim)
	pendingKick = {Punt=true, Player=player, Character=char, Weld=controlWeld,
		Aim=aim, Power=Keeper.Power(power), Curve=curve, StartTime=now, StartOffset=controlWeld.C0,
		Motors=Dive.GetMotors(char)}
	char:SetAttribute("STRIKE_ShotAt", nil)
	char:SetAttribute("STRIKE_PuntDirection", aim)
	char:SetAttribute("STRIKE_PuntAt", now)
end

local function stepKeeperPunt()
	local request = pendingKick
	if not request or not request.Punt then return end
	local char, hrp, hum = getCharacter(request.Player)
	if not char or char ~= request.Character or owner ~= request.Player or controlWeld ~= request.Weld or ball:GetAttribute("STRIKE_MatchLocked") then
		releaseBall()
		return
	end
	local age = workspace:GetServerTimeNow() - request.StartTime
	local offset = Keeper.BallOffset(request.Motors,age,radius,request.StartOffset)
	local point = hrp.CFrame:PointToWorldSpace(offset.Position)
	if point.Y < groundY()+radius+.03 then
		point = Vector3.new(point.X,groundY()+radius+.03,point.Z)
		offset = CFrame.new(hrp.CFrame:PointToObjectSpace(point))
	end
	controlWeld.C0 = offset
	if age < Keeper.ContactTime then return end
	-- Detach at the synchronized foot-contact frame.
	pendingKick = nil
	if not shoot(request.Player,request.Aim,request.Power,request.Curve,request.StartTime,"Right",true) then
		char:SetAttribute("STRIKE_PuntAt",nil)
		char:SetAttribute("STRIKE_PuntDirection",nil)
		return
	end
	-- Correct the release position after the weld is removed; the physical shot engine takes over.
	ball.CFrame = CFrame.new(point) * ball.CFrame.Rotation
	task.delay(math.max(0,Keeper.Duration-age),function()
		if char.Parent and char:GetAttribute("STRIKE_PuntAt") == request.StartTime then
			char:SetAttribute("STRIKE_PuntAt",nil)
			char:SetAttribute("STRIKE_PuntDirection",nil)
		end
	end)
end

local function queuePossessedShot(
	player, aim, power, curve
)

	if owner ~= player then return end
	if character and character:GetAttribute("STRIKE_KeeperHold") then
		queueKeeperPunt(player,aim,power,curve)
		return
	end

	if character
		and character:GetAttribute("STRIKE_Diving") then

		return
	end

	if pendingKick then return end


	local char, hrp, hum =
		getCharacter(player)

	if not char then return end

	if os.clock() - (lastShots[player] or -100)
		< CONFIG.ShotCooldown then

		return
	end

	local relative =
		hrp.CFrame:PointToObjectSpace(
			ball.Position
		)

	local foot =
		relative.X >= 0
		and "Right"
		or "Left"

	local startTime =
		workspace:GetServerTimeNow()

	local request = {

		Player = player,
		Character = char,
		Weld = controlWeld,

		Aim = aim,
		Power = power,
		Curve = curve,

		Foot = foot,
		StartTime = startTime
	}

	pendingKick = request

	-- Replicate the windup before the ball leaves.

	char:SetAttribute("STRIKE_ShotFoot", foot)
	char:SetAttribute("STRIKE_ShotPower", power)
	char:SetAttribute("STRIKE_ShotCurve", curve)
	char:SetAttribute("STRIKE_IsVolley", false)
	char:SetAttribute("STRIKE_ShotAt", startTime)

	task.delay(Physics.KickWindup, function()

		if pendingKick ~= request then
			return
		end

		pendingKick = nil

		if owner ~= player
			or player.Character ~= char
			or controlWeld ~= request.Weld then

			return
		end

		local success = shoot(
			player,
			request.Aim,
			request.Power,
			request.Curve,
			request.StartTime,
			request.Foot
		)

		if not success then
			char:SetAttribute(
				"STRIKE_ShotAt",
				nil
			)
		end
	end)
end

--------------------------------------------------
-- VALIDATE CAMERA DIRECTION
--------------------------------------------------

local function validAim(aim)


	if typeof(aim) ~= "Vector3" then
		return false
	end

	for _, n in ipairs({aim.X, aim.Y, aim.Z}) do

		if n ~= n or math.abs(n) > 2 then
			return false
		end
	end

	return aim.Magnitude > 0.5
		and aim.Magnitude < 1.5
end

--------------------------------------------------
-- CHARGING AND SHOOT INPUT
--------------------------------------------------

remote.OnServerEvent:Connect(function(
	player, action, curve, aim
)

	local now = os.clock()
	if action ~= "Cancel" and ((player:GetAttribute("STRIKE_Position") or "") == "" or ball:GetAttribute("STRIKE_MatchLocked")) then return end

	if action == "Begin" then

		local char = getCharacter(player)
		if not char or char:GetAttribute("STRIKE_Diving") or char:GetAttribute("STRIKE_PuntAt") or char:GetAttribute("STRIKE_PickupAt") or ball:GetAttribute("STRIKE_MatchLocked") then return end

		if now - (lastBegin[player] or -100) < 0.10 then
			return
		end

		lastBegin[player] = now
		charges[player] = now
		pendingVolleys[player] = nil

	elseif action == "Cancel" then

		charges[player] = nil
		pendingVolleys[player] = nil

	elseif action == "Release" then

		local started = charges[player]
		charges[player] = nil

		if not started then return end

		if curve ~= -1
			and curve ~= 0
			and curve ~= 1 then

			return
		end

		if not validAim(aim) then return end

		if not getCharacter(player) then return end

		-- The server calculates power.
		-- Clients cannot directly request arbitrary speed.

		local power = math.clamp(
			(now - started) / (Physics.ChargeTime * (player:GetAttribute("STRIKE_Style")=="Finesse Expert" and .88 or player:GetAttribute("STRIKE_Style")=="Power Shot" and 1.08 or 1)),
			0, 1
		)

		aim = aim.Unit

		if owner == player then

			queuePossessedShot(
				player,
				aim,
				power,
				curve
			)

			return
		end

		if shoot(player, aim, power, curve) then

			return
		end

		-- Queue an incoming volley briefly.

		if not owner then

			pendingVolleys[player] = {
				Aim = aim,
				Power = power,
				Curve = curve,

				Expires =
					now + CONFIG.VolleyWindow
			}
		end
	end
end)

--------------------------------------------------
-- ACTIVE SHOT PHYSICS
--------------------------------------------------


local function updateShot(dt)

	if owner then return end

	local velocity =
		ball.AssemblyLinearVelocity

	local spin =
		ball.AssemblyAngularVelocity

	local horizontal = flat(velocity)
	local speed = horizontal.Magnitude

	local surface = groundY() + radius

	local relative =
		floor.CFrame:PointToObjectSpace(
			ball.Position
		)

	local overPitch =
		math.abs(relative.X)
			<= floor.Size.X / 2

		and math.abs(relative.Z)
			<= floor.Size.Z / 2

	if pitch:FindFirstChild("STRIKE_Stadium") then
		overPitch = math.abs(ball.Position.X)<=100 and math.abs(ball.Position.Z)<=184
	end
	local grounded =
		overPitch

		and ball.Position.Y
			<= surface + 0.12

		and ball.Position.Y
			>= surface - 0.18

		and math.abs(velocity.Y) < 4

	--------------------------------------------------
	-- FOOTBALL-SCALED GRAVITY
	--------------------------------------------------

	local gravityCorrection =
		Vector3.new(
			0,
			workspace.Gravity - Physics.Gravity,
			0
		)

	--------------------------------------------------
	-- SETTLE COMPLETELY
	--------------------------------------------------

	if grounded
		and speed < Physics.StopSpeed
		and math.abs(velocity.Y) < 1.4 then

		if speed > 0.001 then

			ball.AssemblyLinearVelocity =
				Vector3.new(
					0,
					velocity.Y,
					0
				)
		end

		if spin.Magnitude > 0.001 then

			ball.AssemblyAngularVelocity =
				Vector3.zero
		end

		if shotTime then
			stopShotPhysics()
		end

		shotForce.Enabled = true

		shotForce.Force =
			gravityCorrection
			* ball.AssemblyMass

		return
	end

	--------------------------------------------------
	-- SPIN DECAY
	--------------------------------------------------

	spin = Physics.SpinStep(
		spin,
		grounded,
		dt
	)

	ball.AssemblyAngularVelocity = spin

	--------------------------------------------------
	-- MAGNUS EFFECT AND AERODYNAMIC DRAG
	--------------------------------------------------

	local age = shotTime
		and workspace:GetServerTimeNow() - shotTime
		or 0

	local acceleration =
		Physics.Acceleration(
			velocity,
			shotCurve,
			age,
			grounded,
			spin
		)

	--------------------------------------------------
	-- APPLY PHYSICAL FORCES
	--------------------------------------------------

	shotForce.Enabled = true

	shotForce.Force =
		(
			acceleration
			+ gravityCorrection
		)
		* ball.AssemblyMass
end

--------------------------------------------------


-- MAIN PHYSICS LOOP
--------------------------------------------------

RunService.PreSimulation:Connect(function(dt)

	dt = math.min(dt, 0.05)
 if ball:GetAttribute("STRIKE_AIHold") then return end

	if not ball:GetAttribute("STRIKE_MatchLocked") and not ball.Anchored and (ball.Position.Y < groundY()-14 or math.abs(ball.Position.X)>Rules.Touchline+32 or math.abs(ball.Position.Z)>Rules.GoalLine+32 or ball.Position.Y>groundY()+85) then

		releaseBall(Vector3.zero)
		stopShotPhysics()

		bumpEpoch()
		careerTouch(nil)
 ball:SetAttribute("STRIKE_LastTouch",0)
		ball:SetAttribute("STRIKE_LastTouchTeam","")
		ball:SetAttribute("STRIKE_DirectThrow",false)
		ball.CFrame = spawnCFrame
		ball.AssemblyLinearVelocity = Vector3.zero
		ball.AssemblyAngularVelocity = Vector3.zero

		table.clear(pendingVolleys)
		table.clear(charges)
		nextPickup = os.clock()+.65

		return
	end

	if ball:GetAttribute("STRIKE_MatchLocked") then
		if not ball.Anchored and not owner then updateShot(dt) end
		return
	end

	if owner then
		stepKeeperPunt()
		if owner then updatePossession(dt) end

	else

		updateShot(dt)

		local now = os.clock()

		for player, request in pairs(pendingVolleys) do

			if now > request.Expires then

				pendingVolleys[player] = nil

			elseif canVolley(player) then

				pendingVolleys[player] = nil

				if shoot(
					player,
					request.Aim,
					request.Power,
					request.Curve
					) then

					break
				end
			end
		end

		local candidate = findPlayer()

		if candidate then
			possess(candidate)
		end
	end
end)

--------------------------------------------------
-- PLAYER DISCONNECTION
--------------------------------------------------

Players.PlayerRemoving:Connect(function(player)

	if player == owner then
		releaseBall()
	end

	charges[player] = nil
	pendingVolleys[player] = nil
	lastShots[player] = nil
	pickupLocks[player] = nil
	lastBegin[player] = nil
end)

print("STRIKE | BALL ENGINE V7 ACTIVE")
print("Locked possession preserved")
print("Shooting, curve and volleys enabled")

--------------------------------------------------
-- STRIKE | COMPETITIVE MATCH ENGINE
--------------------------------------------------

local Teams = game:GetService("Teams")

local MATCH = {

	Duration = 300,

	GoalLine = Rules.GoalLine,
	GoalWidth = Rules.GoalHalfWidth*2,
	GoalHeight = Rules.GoalHeight,

	KeeperAreaStart = 124,
	KeeperAreaWidth = 32,

	GoalPause = 3,
	EndPause = 6,

	HeaderCooldown = 0.8,
	TackleCooldown = 1.25,
	SkillCooldown = 1.1,
	KeeperCooldown = 0.75
}

local STYLES = {

	"Balanced",
	"Finesse Expert",
	"Power Shot",
	"Jester / Skiller",
	"The Wall",
	"Aerial Ace",
	"Sweeper Keeper"
}

--------------------------------------------------
-- REPLICATED MATCH STATE
--------------------------------------------------

local matchState = RS:FindFirstChild("STRIKE_Match")

if not matchState then

	matchState = Instance.new("Folder")
	matchState.Name = "STRIKE_Match"
	matchState.Parent = RS
end

local actionRemote = RS:FindFirstChild(
	"STRIKE_Actions"
)

if not actionRemote then

	actionRemote = Instance.new("RemoteEvent")
	actionRemote.Name = "STRIKE_Actions"
	actionRemote.Parent = RS
end

local scoreBlue = 0
local scoreRed = 0

local matchPhase = "Playing"

local matchEnd =
	workspace:GetServerTimeNow()
	+ MATCH.Duration

local resumeAt = 0
local previousBallPosition = ball.Position
local previousEpoch=ball:GetAttribute("STRIKE_BallEpoch")

local actionCooldowns = {}
local keeperWindows = {}

local keeperHoldUntil = 0
local replayRecorder = Rules.Recorder(ball)
local replay, restart
local pauseAt
local restartId = 0

matchState:SetAttribute("BlueScore", 0)
matchState:SetAttribute("RedScore", 0)
matchState:SetAttribute("Phase", matchPhase)
matchState:SetAttribute("EndTime", matchEnd)
matchState:SetAttribute("Announcement", "")
matchState:SetAttribute("AnnouncementUntil", 0)
matchState:SetAttribute("ArenaReady",false)
local lobbyCenter,lobbySpawn=Arena.BuildLobby(pitch,groundY())
local sceneryOK,sceneryError=pcall(Arena.Rotate,pitch,matchState)
if not sceneryOK then warn("STRIKE scenery fallback",sceneryError) end
matchState:SetAttribute("ArenaReady",true)

--------------------------------------------------
-- TEAM CREATION
--------------------------------------------------

local function createTeam(name, color)

	local team = Teams:FindFirstChild(name)

	if not team then

		team = Instance.new("Team")
		team.Name = name
		team.Parent = Teams
	end

	team.TeamColor = color
	team.AutoAssignable = false

	return team
end

local blue = createTeam(
	"Blue",
	BrickColor.new("Bright blue")
)

local red = createTeam(
	"Red",
	BrickColor.new("Bright red")
)

-- Blue attacks negative Z.
-- Red attacks positive Z.

local function defendSign(player)

	return player.Team == blue and 1 or -1
end

--------------------------------------------------
-- PLAYER STATISTICS
--------------------------------------------------

local function addStat(player,name,amount)
 Career.Add(player,name,amount)
end

local function createStats(player)
 Career.Load(player)

	local stats = player:FindFirstChild(
		"leaderstats"
	)

	if not stats then

		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end

	for _, name in ipairs({

		"Goals",
        "Assists",
		"Saves",
		"Tackles",
		"Headers",
		"Wins",
		"XP"

	}) do

		if not stats:FindFirstChild(name) then

			local value = Instance.new("IntValue")
			value.Name = name
			value.Value = 0
			value.Parent = stats
		end
	end
end

--------------------------------------------------
-- TEAM APPEARANCE
--------------------------------------------------

local function paintCharacter(player, char)
	local color = player:GetAttribute("STRIKE_Role")=="Goalkeeper" and Color3.fromRGB(224,174,55)
		or player.Team == blue and Color3.fromRGB(42,93,225) or Color3.fromRGB(213,54,61)
	Avatar.Apply(char,Avatar.Read(player),color)
end

--------------------------------------------------
-- PLAYER POSITIONING
--------------------------------------------------

local slots = {ST={0,12}, LW={-42,24}, RW={42,24}, CM={0,48}, LB={-38,92}, CB={0,100}, RB={38,92}, GK={0,148}}
local function positionPlayer(player)

	local char, hrp, hum = getCharacter(player)

	if not char then return end
	for _,key in ipairs({"TrickAt","Trick","TrickSide","TrickStart","DiveAt","DiveLevel","DiveSide","CatchAt","PickupAt","PickupDirection","HoldUntil","PuntAt","PuntDirection","ShotAt","ActionAt","ThrowAt","RestartAt","RestartKind","RestartDirection"}) do char:SetAttribute("STRIKE_"..key,nil) end
	char:SetAttribute("STRIKE_Diving",false)
	char:SetAttribute("STRIKE_KeeperHold",false)
	char:SetAttribute("STRIKE_HasBall",false)
	char:SetAttribute("STRIKE_MovementLocked",(player:GetAttribute("STRIKE_Position") or "")=="")
	removePointer(char)
	char:SetAttribute("STRIKE_PuntAt",nil)
	char:SetAttribute("STRIKE_PuntDirection",nil)

	if (player:GetAttribute("STRIKE_Position") or "")=="" then
 local list=Players:GetPlayers() table.sort(list,function(a,b) return a.UserId<b.UserId end)
 local index=((table.find(list,player) or 1)-1)%25
 local pos=lobbyCenter+Vector3.new((index%5-2)*11,hum.HipHeight+hrp.Size.Y/2+.08,(math.floor(index/5)-2)*11)
 char:PivotTo(CFrame.new(pos))
 hrp.AssemblyLinearVelocity=Vector3.zero hrp.AssemblyAngularVelocity=Vector3.zero
 return
 end
 local sign = defendSign(player)

	local teammates = player.Team
		and player.Team:GetPlayers()
		or {}

	table.sort(teammates, function(a, b)

		return a.UserId < b.UserId
	end)

	local index = table.find(
		teammates, player
	) or 1

	local x = (
		(index - 1) % 5 - 2
	) * 10

	local z = sign * (
		20 + math.floor((index - 1) / 5) * 10
	)

	if player:GetAttribute("STRIKE_Role")
		== "Goalkeeper" then

		x = 0
		z = sign * 148
	end

	local slot = slots[player:GetAttribute("STRIKE_Position") or ""]
	if slot then x, z = slot[1], slot[2] * sign end
	local position = Vector3.new(
		x,
		groundY() + hum.HipHeight
			+ hrp.Size.Y / 2 + 0.05,
		z
	)

	char:PivotTo(

		CFrame.lookAt(
			position,
			position + Vector3.new(0, 0, -sign)
		)
	)

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
end

--------------------------------------------------
-- PLAYER SETUP
--------------------------------------------------

local function setupCompetitivePlayer(player)
 player:SetAttribute("STRIKE_ClientReady",false)
 player.RespawnLocation=lobbySpawn
 if workspace.StreamingEnabled then player.ReplicationFocus=floor end

	if #blue:GetPlayers() <= #red:GetPlayers() then

		player.Team = blue

	else

		player.Team = red
	end

	player.Neutral = false

	player:SetAttribute(
		"STRIKE_Style",
		"Balanced"
	)

	player:SetAttribute(
		"STRIKE_Role",
		"Outfield"
	)

	player:SetAttribute("STRIKE_Position", "")
	for key,value in pairs(Avatar.Default) do player:SetAttribute("STRIKE_Avatar"..key,value) end
	createStats(player)

	local function onCharacter(char)

		local hrp = char:WaitForChild(
			"HumanoidRootPart", 10
		)

		if not hrp or player.Character ~= char then
			return
		end

		paintCharacter(player, char)
		char:SetAttribute("STRIKE_MovementLocked", player:GetAttribute("STRIKE_Position") == "")

		task.defer(function()

			if player.Character == char and not char:GetAttribute("STRIKE_RestartAt") then

				positionPlayer(player)
			end
		end)
	end

	player.CharacterAdded:Connect(onCharacter)

	if player.Character then

		task.spawn(onCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(
	setupCompetitivePlayer
)

for _, player in ipairs(Players:GetPlayers()) do

	setupCompetitivePlayer(player)
end

--------------------------------------------------
-- MATCH ANNOUNCEMENTS
--------------------------------------------------

local function announce(text, duration)

	matchState:SetAttribute(
		"Announcement",
		text
	)

	matchState:SetAttribute(
		"AnnouncementUntil",
		workspace:GetServerTimeNow() + duration
	)
end

--------------------------------------------------
-- ACTION COOLDOWNS
--------------------------------------------------

local function useCooldown(player, action, duration)

	local data = actionCooldowns[player]

	if not data then

		data = {}
		actionCooldowns[player] = data
	end

	local now = os.clock()

	if now < (data[action] or 0) then

		return false
	end

	data[action] = now + duration

	return true
end

--------------------------------------------------
-- ACTION ANIMATION REPLICATION
--------------------------------------------------

local function animateAction(char, kind, direction)

	char:SetAttribute(
		"STRIKE_ActionKind",
		kind
	)

	char:SetAttribute(
		"STRIKE_ActionDirection",
		direction or 0
	)

	char:SetAttribute(
		"STRIKE_ActionAt",
		workspace:GetServerTimeNow()
	)
end

--------------------------------------------------
-- INDEPENDENT PHYSICAL BALL STRIKE
--------------------------------------------------

local function freeStrike(player, velocity, spin)
 if ball:GetAttribute("STRIKE_AIHold") then return false end

	local char, hrp = getCharacter(player)

	if not char then return false end

	if owner and owner ~= player then

		return false
	end

	ignoreShooter(char)

	if owner == player then

		releaseBall(velocity)

	else

		ball.AssemblyLinearVelocity = velocity

		pcall(function()
			ball:SetNetworkOwner(nil)
		end)
	end

	ball.AssemblyAngularVelocity =
		spin or Vector3.zero

	shotTime = workspace:GetServerTimeNow()
	shotCurve = 0

	shotForce.Enabled = true

	shotForce.Force = Vector3.zero

	ball:SetAttribute("ShotTime", shotTime)
	ball:SetAttribute("ShotCurve", 0)

	careerTouch(player)
 ball:SetAttribute("STRIKE_LastTouch",player.UserId)
	ball:SetAttribute("STRIKE_LastTouchTeam",player.Team and player.Team.Name or "")
	ball:SetAttribute("STRIKE_DirectThrow",false)

	nextPickup = os.clock() + 0.25

	pickupLocks[player] =
		os.clock() + 0.65

	return true
end

--------------------------------------------------
-- PHYSICAL TACKLING
--------------------------------------------------

local function tackle(player)

	local char, hrp, hum = getCharacter(player)

	if not char then return end

	if owner == player then return end

	if hum.FloorMaterial == Enum.Material.Air then

		return
	end

	if not useCooldown(
		player,
		"Tackle",
		MATCH.TackleCooldown * (player:GetAttribute("STRIKE_Style")=="The Wall" and .82 or 1)
	) then

		return
	end

	animateAction(char, "Tackle")

	local direction = flat(
		hrp.CFrame.LookVector
	).Unit

	-- Short physical forward lunge.

	hrp:ApplyImpulse(
		direction * hrp.AssemblyMass * 7
	)

	local range = player:GetAttribute("STRIKE_Style")
		== "The Wall"
		and 4
		or 3.1

	local delta = flat(
		ball.Position - hrp.Position
	)

	if delta.Magnitude > range then

		return
	end

	if delta.Magnitude > 0.1
		and delta.Unit:Dot(direction) < -0.1 then

		return
	end

	-- Only tackle grounded balls.

	if ball.Position.Y > groundY() + 1.9 then

		return
	end

	if owner then

		if owner.Team == player.Team then

			return
		end

		if character:GetAttribute(
			"STRIKE_KeeperHold"
		) then

			return
		end

		local shieldUntil =
			character:GetAttribute(
				"STRIKE_ShieldUntil"
			) or 0

		if workspace:GetServerTimeNow()
			< shieldUntil then

			return
		end

		local previousOwner = owner

		releaseBall(

			direction * 16
			+ Vector3.new(0, 1.2, 0)
		)

		pickupLocks[previousOwner] =
			os.clock() + 0.9

	else

		if not freeStrike(
			player,
			direction * 15,
			Vector3.zero
		) then

			return
		end
	end

	careerTouch(player)
 ball:SetAttribute("STRIKE_LastTouch",player.UserId)
	ball:SetAttribute("STRIKE_LastTouchTeam",player.Team and player.Team.Name or "")
	ball:SetAttribute("STRIKE_DirectThrow",false)

	nextPickup = os.clock() + 0.15

	addStat(player, "Tackles", 1)
	addStat(player, "XP", 10)

	actionRemote:FireClient(
		player,
		"Notice",
		"CLEAN TACKLE"
	)
end

--------------------------------------------------
-- HEADERS
--------------------------------------------------

local function header(player, aim)

	local char, hrp, hum = getCharacter(player)

	if not char then return end
	if owner then return end
	if not validAim(aim) then return end

	local head = char:FindFirstChild("Head")

	if not head then return end

	local aerial =
		player:GetAttribute("STRIKE_Style")
		== "Aerial Ace"

	local range = aerial and 2.8 or 2.25

	local distance = (
		ball.Position - head.Position
	).Magnitude

	if distance > range then

		return
	end

	if ball.Position.Y < groundY() + 2 then

		return
	end

	if not useCooldown(
		player,
		"Header",
		MATCH.HeaderCooldown * (aerial and .80 or 1)
	) then

		return
	end

	local power = aerial and 0.59 or 0.43

	local velocity = Physics.Launch(

		aim.Unit,
		power,
		hrp.CFrame.LookVector

	) * 0.82

	local vertical =
		math.clamp(velocity.Y, 0, 25)

	-- Aim down for a downward header.

	if aim.Y < -0.3 then

		vertical = -7
	end

	velocity = Vector3.new(
		velocity.X,
		vertical,
		velocity.Z
	)

	if freeStrike(
		player,
		velocity,
		Vector3.zero
	) then

		animateAction(char, "Header")

		addStat(player, "Headers", 1)
		addStat(player, "XP", 6)

		actionRemote:FireClient(
			player,
			"Notice",
			"HEADER!"
		)
	end
end

--------------------------------------------------
-- JESTER / SKILL MOVES
--------------------------------------------------

local function skill(player, move)

	if owner ~= player then return end

	local char, hrp = getCharacter(player)

	if not char then return end

	if char:GetAttribute("STRIKE_KeeperHold") then

		return
	end

	if not useCooldown(
		player,
		"Skill",
		MATCH.SkillCooldown * (player:GetAttribute("STRIKE_Style")=="Jester / Skiller" and .78 or 1)
	) then

		return
	end

	local expert =
		player:GetAttribute("STRIKE_Style")
		== "Jester / Skiller"

	local now = workspace:GetServerTimeNow()

	local side = sideOffset > 0 and -1 or 1
 local moves={Stepover=true,Roulette=true,Elastico=true,Rainbow=true,Heel=true,FakeShot=true,DragBack=true,Croqueta=true,Sombrero=true,Nutmeg=true,Juggle=true,Trickster=true}
 move=typeof(move)=="string" and moves[move] and move or "Croqueta"
 if pendingKick or charges[player] or not controlWeld then return end
 char:SetAttribute("STRIKE_Trick",move)
 char:SetAttribute("STRIKE_TrickAt",now)
 char:SetAttribute("STRIKE_TrickSide",side)
 char:SetAttribute("STRIKE_TrickStart",controlWeld.C0.Position)

	char:SetAttribute(

		"STRIKE_SkillSide",

		side * CONFIG.SideDistance
	)

	char:SetAttribute(

		"STRIKE_SkillUntil",

		now + 0.30
	)

	char:SetAttribute(

		"STRIKE_ShieldUntil",

		now + (expert and 0.55 or 0.20)
	)

	animateAction(
		char,
		"Skill",
		side
	)

	local lateral =
		hrp.CFrame.RightVector * side

	hrp:ApplyImpulse(

		lateral * hrp.AssemblyMass
		* (expert and 7 or 4)
	)

	actionRemote:FireClient(
		player,
		"Notice",
		string.upper(move)
	)
end

--------------------------------------------------
-- GOALKEEPER AREA
--------------------------------------------------

local function inKeeperArea(player, position)

	local sign = defendSign(player)

	return player:GetAttribute(
		"STRIKE_Role"
	) == "Goalkeeper"

		and math.abs(position.X)
			<= MATCH.KeeperAreaWidth

		and position.Z * sign
			>= MATCH.KeeperAreaStart

		and position.Z * sign
			<= MATCH.GoalLine + 1
end

--------------------------------------------------
-- GOALKEEPER DIVE
--------------------------------------------------


--------------------------------------------------
-- STRIKE | ELITE GOALKEEPING ENGINE
--------------------------------------------------

local manualDirections = {

	LowLeft = {"Low", -1},
	LowRight = {"Low", 1},

	MiddleLeft = {"Middle", -1},
	MiddleRight = {"Middle", 1},

	HighLeft = {"High", -1},
	HighRight = {"High", 1}
}

--------------------------------------------------
-- END DIVE AND RESTORE MOVEMENT
--------------------------------------------------

local function finishDive(player)

	local state = keeperWindows[player]

	if not state then return end

	keeperWindows[player] = nil

	if state.Velocity then
		state.Velocity:Destroy()
	end

	if state.Orientation then
		state.Orientation:Destroy()
	end

	if state.Attachment then
		state.Attachment:Destroy()
	end

	local char = state.Character
	local hrp = state.Root

	local hum = state.Humanoid

	if hum and hum.Parent and hum.Health > 0 then

		hum.AutoRotate = state.OriginalAutoRotate
		hum.WalkSpeed = state.OriginalWalkSpeed or 12
	end

	if char and char.Parent then

		char:SetAttribute("STRIKE_Diving", false)
		char:SetAttribute("STRIKE_DiveAt",nil)
	end

	if hrp and hrp.Parent then

		pcall(function()

			hrp:SetNetworkOwnershipAuto()
		end)
	end

	if owner == player
		and character == char
		and controlWeld
		and char:GetAttribute("STRIKE_KeeperHold") then

		keeperMotors = keeperMotors or Dive.GetMotors(char)
		controlWeld.C0 = Keeper.HoldOffset(keeperMotors)
	end
end

local function cancelDives()

	local active = {}

	for player in pairs(keeperWindows) do
		table.insert(active, player)
	end

	for _, player in ipairs(active) do
		finishDive(player)
	end
end

--------------------------------------------------
-- CHOOSE ASSISTED DIVE
--------------------------------------------------

local function assistedDirection(hrp, forward, right)

	local predicted =
		ball.Position
		+ ball.AssemblyLinearVelocity * 0.17

	predicted -= Vector3.new(
		0,
		Physics.Gravity * 0.17^2 / 2,
		0
	)

	local relative = predicted - hrp.Position

	local side = relative:Dot(right) >= 0
		and 1
		or -1

	local height = predicted.Y - groundY()

	local level

	if height < 1.8 then

		level = "Low"

	elseif height < 3.8 then

		level = "Middle"

	else

		level = "High"
	end

	return level, side
end

--------------------------------------------------
-- START PHYSICAL DIVE
--------------------------------------------------

-- Context-sensitive G: convert a reachable ground ball to hand possession.
local function tryKeeperPickup(player)
 if ball:GetAttribute("STRIKE_AIHold") then return false end
	local char, hrp, hum = getCharacter(player)
	if not char or not inKeeperArea(player,hrp.Position) or not inKeeperArea(player,ball.Position) then return false end
	if owner and owner ~= player then return false end
	if keeperPickup or pendingKick or keeperWindows[player] or char:GetAttribute("STRIKE_KeeperHold") or char:GetAttribute("STRIKE_PuntAt") then return false end
	if hum.FloorMaterial == Enum.Material.Air then return false end
	if not owner and (os.clock()<nextPickup or os.clock()<(pickupLocks[player] or 0)) then return false end
	if not owner and ball.AssemblyLinearVelocity.Magnitude > Keeper.PickupMaxSpeed then return false end
	local delta = ball.Position-hrp.Position
	local horizontal = flat(delta)
	if horizontal.Magnitude>Keeper.PickupRange or ball.Position.Y-groundY()>radius+1.2 or ball.Position.Y<groundY()-.1 then return false end
	local params=RaycastParams.new()
	params.FilterType=Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances={char,ball}
	params.RespectCanCollide=true
	if workspace:Raycast(hrp.Position,delta,params) then return false end
	if not useCooldown(player,"Pickup",player:GetAttribute("STRIKE_Style")=="Sweeper Keeper" and .78 or 1.0) then return false end
	local direction=horizontal.Magnitude>.15 and horizontal.Unit or flat(hrp.CFrame.LookVector).Unit
	if horizontal.Magnitude>.4 and direction:Dot(flat(hrp.CFrame.LookVector).Unit)<.35 then
		actionRemote:FireClient(player,"Notice","FACE THE BALL TO COLLECT")
		return true
	end
	local offset=CFrame.new(hrp.CFrame:PointToObjectSpace(ball.Position))
	if owner~=player then possess(player,offset) end
	if owner~=player or not controlWeld then return false end
	keeperMotors=Dive.GetMotors(char)
	local now=workspace:GetServerTimeNow()
	keeperPickup={Started=now,Offset=offset}
	keeperHoldUntil=now+Keeper.PickupDuration+Keeper.HoldSeconds
	charges[player]=nil
	pendingVolleys[player]=nil
	char:SetAttribute("STRIKE_PickupDirection",direction)
	char:SetAttribute("STRIKE_PickupAt",now)
	char:SetAttribute("STRIKE_KeeperHold",true)
	char:SetAttribute("STRIKE_HoldUntil",keeperHoldUntil)
	hum.WalkSpeed=0
	hum.JumpPower=0
	actionRemote:FireClient(player,"Notice","BALL COLLECTED")
	return true
end

local function beginSave(player, requestedDirection)

	local char, hrp, hum = getCharacter(player)

	if not char or char:GetAttribute("STRIKE_PickupAt") or char:GetAttribute("STRIKE_PuntAt") then return end
	if owner then return end

	if keeperWindows[player] then

		local state = keeperWindows[player]

		local age = workspace:GetServerTimeNow()
			- state.Started

		if age >= Dive.Duration - (player:GetAttribute("STRIKE_Style")=="Sweeper Keeper" and .55 or .45) then

			state.BufferedDirection = requestedDirection
			state.Buffered = true
		end

		return
	end


	if not inKeeperArea(player, hrp.Position) then
		return
	end

	if hum.FloorMaterial == Enum.Material.Air
		and math.abs(hrp.AssemblyLinearVelocity.Y) > 8 then

		actionRemote:FireClient(
			player,
			"Notice",
			"LAND BEFORE DIVING"
		)

		return
	end

	local manual = manualDirections[requestedDirection]

	-- G sends a camera Vector3 in the existing client.
	-- All six manual dive buttons send valid strings.

	if typeof(requestedDirection) == "string"
		and not manual
		and requestedDirection ~= "Auto" then

		return
	end

	if not useCooldown(
		player,
		"Keeper",
		1.42
	) then

		return
	end

	--------------------------------------------------
	-- DIVE RELATIVE TO THE DEFENDED GOAL
	--------------------------------------------------

	local sign = defendSign(player)

	local forward = Vector3.new(
		0, 0, -sign
	)

	local right = forward:Cross(
		Vector3.yAxis
	).Unit

	local level
	local side

	if manual then

		level = manual[1]
		side = manual[2]

	else

		level, side = assistedDirection(
			hrp,
			forward,
			right
		)
	end

	local profile = Dive.Profiles[level]

	--------------------------------------------------
	-- SERVER-AUTHORITATIVE DIVE MOVEMENT
	--------------------------------------------------

	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	local originalAutoRotate = hum.AutoRotate
	local originalWalkSpeed = hum.WalkSpeed

	hum.AutoRotate = false
	hum.WalkSpeed = 0

	local attachment = Instance.new("Attachment")
	attachment.Name = "STRIKE_EliteDiveAttachment"
	attachment.Parent = hrp

	--------------------------------------------------
	-- KEEP PHYSICAL ROOT UPRIGHT
	--
	-- The visible rig performs the dive.
	-- The root avoids uncontrolled tumbling.
	--------------------------------------------------

	local orientation = Instance.new("AlignOrientation")

	orientation.Name = "STRIKE_EliteDiveOrientation"

	orientation.Mode =
		Enum.OrientationAlignmentMode.OneAttachment

	orientation.Attachment0 = attachment

	orientation.RigidityEnabled = false
	orientation.Responsiveness = 18
	orientation.MaxTorque = 1000000
	orientation.MaxAngularVelocity = 12

	orientation.CFrame = CFrame.lookAt(
		Vector3.zero,
		forward
	)

	orientation.Parent = hrp

	--------------------------------------------------
	-- DIRECTIONAL LUNGE
	--------------------------------------------------

	local velocity = Instance.new("LinearVelocity")

	velocity.Name = "STRIKE_EliteDiveVelocity"

	velocity.Attachment0 = attachment

	velocity.RelativeTo =
		Enum.ActuatorRelativeTo.World

	velocity.VelocityConstraintMode =
		Enum.VelocityConstraintMode.Plane

	velocity.PrimaryTangentAxis = right
	velocity.SecondaryTangentAxis = forward

	velocity.PlaneVelocity = Vector2.zero

	velocity.ForceLimitsEnabled = true

	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis

	local mass = hrp.AssemblyMass

	velocity.MaxPlanarAxesForce = Vector2.new(
		mass * 145,
		mass * 110
	)

	velocity.Parent = hrp

	local now = workspace:GetServerTimeNow()

	local state = {

		Character = char,
		Root = hrp,
		Humanoid = hum,

		OriginalAutoRotate = originalAutoRotate,
		OriginalWalkSpeed = originalWalkSpeed,

		Motors = Dive.GetMotors(char),

		Attachment = attachment,
		Velocity = velocity,
		Orientation = orientation,

		Level = level,
		Side = side,
		Profile = profile,

		Forward = forward,
		Right = right,

		Started = now,

		Launched = false,
		Saved = false,

		LastBall = ball.Position,
		LastHands = nil
	}

	keeperWindows[player] = state

	char:SetAttribute("STRIKE_DiveLevel", level)
	char:SetAttribute("STRIKE_DiveSide", side)
	char:SetAttribute("STRIKE_DiveAt", now)

	char:SetAttribute("STRIKE_Diving", true)

	actionRemote:FireClient(

		player,

		"Notice",

		string.upper(level)
			.. (side < 0 and " LEFT" or " RIGHT")
	)
end

--------------------------------------------------
-- SWEPT HAND CONTACT
--
-- Checks the relative movement of both the ball
-- and the animated hands between physics frames.
--------------------------------------------------

local function sweptContact(
	previousBall,
	currentBall,
	previousHand,
	currentHand,
	reach
)

	local a = previousBall - previousHand
	local b = currentBall - currentHand

	local difference = b - a

	local lengthSquared = difference:Dot(
		difference
	)

	local t = 0

	if lengthSquared > 0.000001 then

		t = math.clamp(
			-a:Dot(difference) / lengthSquared,
			0,
			1
		)
	end

	local nearest = a + difference * t

	if nearest.Magnitude <= reach then

		return true, t
	end

	return false, t
end

--------------------------------------------------
-- REAL HAND-BASED SAVE DETECTION
--------------------------------------------------

local function attemptSave(player, state, hands)

	if owner or state.Saved or ball:GetAttribute("STRIKE_AIHold") then return false end
	local raw=Rules.RawSample
	if raw and raw.Epoch==ball:GetAttribute("STRIKE_BallEpoch") and math.abs(raw.Position.Z)>=Rules.GoalLine+radius and math.abs(ball.Position.Z)<Rules.GoalLine+radius then return false end

	local hrp = state.Root
	local char = state.Character

	if not inKeeperArea(player, hrp.Position) then
		return false
	end

	if not state.LastHands then
		return false
	end

	local expert =
		player:GetAttribute("STRIKE_Style")
		== "Sweeper Keeper"

	local reach = radius
		+ (expert and 0.55 or 0.37)

	local bestTime = nil

	--------------------------------------------------
	-- CHECK EACH HAND
	--------------------------------------------------

	for _, side in ipairs({"Left", "Right"}) do

		local currentHand = hands[side]
		local previousHand = state.LastHands[side]

		if not currentHand or not previousHand then
			continue
		end

		local hit, t = sweptContact(

			state.LastBall,
			ball.Position,

			previousHand,
			currentHand,

			reach
		)

		if hit and (
			not bestTime or t < bestTime
		) then

			bestTime = t
		end
	end

	if bestTime == nil then
		return false
	end

	local contact = state.LastBall:Lerp(
		ball.Position,
		bestTime
	)

	--------------------------------------------------
	-- DO NOT SAVE AFTER THE BALL CROSSES THE LINE
	--------------------------------------------------

	local sign = defendSign(player)

	if contact.Z * sign
		>= MATCH.GoalLine + radius then

		return false
	end

	if not inKeeperArea(player, contact) then
		return false
	end

	--------------------------------------------------
	-- PREVENT SAVES THROUGH OBSTACLES
	--------------------------------------------------

	local rayParams = RaycastParams.new()

	rayParams.FilterType =
		Enum.RaycastFilterType.Exclude

	rayParams.FilterDescendantsInstances = {
		char,
		ball
	}

	rayParams.RespectCanCollide = true

	local rayOrigin = hrp.Position
	local rayDirection = contact - rayOrigin

	local obstruction = workspace:Raycast(

		rayOrigin,
		rayDirection,
		rayParams
	)

	if obstruction then
		return false
	end

	local speed = ball.AssemblyLinearVelocity.Magnitude

	local catchLimit = expert and 76 or 61

	--------------------------------------------------
	-- CATCH THE BALL
	--------------------------------------------------

	if speed <= catchLimit then

		local catchOffset =
			hrp.CFrame:PointToObjectSpace(
				contact
			)

		possess(player, CFrame.new(catchOffset))

		if owner ~= player or not controlWeld then
			return false
		end

		char:SetAttribute(
			"STRIKE_KeeperHold",
			true
		)

		-- Initially retain the ball near the
		-- point where it touched the hands.

		state.CatchOffset = CFrame.new(
			catchOffset
		)

		controlWeld.C0 = state.CatchOffset

		state.CatchAt = workspace:GetServerTimeNow()
		char:SetAttribute("STRIKE_CatchAt", state.CatchAt)
		keeperMotors = state.Motors
		keeperHoldUntil = state.CatchAt + Keeper.HoldSeconds
		char:SetAttribute("STRIKE_HoldUntil", keeperHoldUntil)

		-- Possession normally returns ownership to
		-- the player. Keep the server in control
		-- until this dive finishes.

		pcall(function()
			hrp:SetNetworkOwner(nil)
		end)

		actionRemote:FireClient(

			player,

			"Notice",

			"CLEAN CATCH!"
		)

	--------------------------------------------------
	-- DEFLECT A POWERFUL SHOT
	--------------------------------------------------

	else

		local incoming = ball.AssemblyLinearVelocity

		local clearanceDirection =
			(
				state.Forward * 0.85
				+ state.Right * state.Side * 0.70
			).Unit

		local parrySpeed = math.clamp(
			speed * 0.52,
			26,
			58
		)

		local lift = math.clamp(
			math.abs(incoming.Y) * 0.25 + 6,
			6,
			18
		)

		-- Correct small frame overshoot so the
		-- deflection begins at the hand contact.

		ball.CFrame =
			CFrame.new(contact)
			* ball.CFrame.Rotation

		local saved = freeStrike(

			player,

			clearanceDirection * parrySpeed
				+ Vector3.new(0, lift, 0),

			Vector3.new(
				0,
				state.Side * 14,
				0
			)
		)

		if not saved then
			return false
		end

		actionRemote:FireClient(

			player,

			"Notice",

			"INCREDIBLE SAVE!"
		)
	end

	state.Saved = true

	addStat(player, "Saves", 1)
	addStat(player, "XP", 15)

	return true
end

--------------------------------------------------
-- UPDATE DIVE PHYSICS AND RECOVERY
--------------------------------------------------

local function stepDives(now)

	local savedThisFrame = false
	local completed = {}

	for player, state in pairs(keeperWindows) do

		local char = state.Character
		local hrp = state.Root
		local hum = state.Humanoid

		if not char.Parent
			or not hrp.Parent
			or hum.Health <= 0
			or player.Character ~= char
			or char:GetAttribute("STRIKE_Ragdolled")
			or player:GetAttribute("STRIKE_Role")
				~= "Goalkeeper" then

			table.insert(completed, player)
			continue
		end

		local age = now - state.Started

		if age >= Dive.Duration then

			table.insert(completed, player)
			continue
		end

		--------------------------------------------------
		-- CONTROLLED ACCELERATION AND DECELERATION
		--------------------------------------------------

		local envelope = Dive.Motion(age)

		state.Velocity.PlaneVelocity =
			Vector2.new(

				state.Side
					* state.Profile.SideSpeed
					* envelope,

				state.Profile.ForwardSpeed
					* envelope
			)

		--------------------------------------------------
		-- PHYSICAL PUSH-OFF
		--------------------------------------------------

		if not state.Launched
			and age >= Dive.LaunchTime then

			state.Launched = true

			local lift = state.Profile.Lift

			local existingY =
				hrp.AssemblyLinearVelocity.Y

			lift = math.max(
				0,
				lift - existingY
			)

			hrp:ApplyImpulse(

				Vector3.new(0, lift, 0)
				* hrp.AssemblyMass
			)
		end

		--------------------------------------------------
		-- COMPUTE ANIMATED HAND POSITIONS
		--------------------------------------------------

		local hands = Dive.Hands(

			hrp.CFrame,

			state.Motors,

			state.Level,
			state.Side,

			age
		)

		if age >= Dive.ContactStart
			and age <= Dive.ContactEnd
			and not savedThisFrame
			and not state.Saved then

			if attemptSave(player, state, hands) then

				savedThisFrame = true
			end
		end

		--------------------------------------------------
		-- SECURE CAUGHT BALL DURING RECOVERY
		--------------------------------------------------

		if state.CatchOffset
			and owner == player
			and controlWeld then

			local catchAge = now - state.CatchAt
			local poses = Dive.Pose(state.Level,state.Side,age)
			local weight = Dive.Weight(age)
			for name,pose in pairs(poses) do poses[name] = CFrame.identity:Lerp(pose,weight) end
			poses = Keeper.CatchPose(poses,catchAge)
			local grip = Keeper.Grip(state.Motors,poses)
			local target = state.CatchOffset:Lerp(grip,Keeper.Ease(catchAge/.16))
			local dt = math.clamp(now - (state.LastCatchUpdate or state.CatchAt),0,.05)
			state.LastCatchUpdate = now
			controlWeld.C0 = controlWeld.C0:Lerp(target,1-math.exp(-28*dt))
		end

		state.LastHands = hands
		state.LastBall = ball.Position
	end

	for _, player in ipairs(completed) do

		local state = keeperWindows[player]

		local buffered = state and state.Buffered
		local direction = state and state.BufferedDirection
		local char = state and state.Character

		finishDive(player)

		if buffered then

			task.defer(function()

				if player.Character == char
					and matchPhase == "Playing"
					and not owner then

					beginSave(player, direction)
				end
			end)
		end
	end

	return savedThisFrame
end

--------------------------------------------------



-- PLAYER ROLE SELECTION
--------------------------------------------------

local function toggleRole(player)

	if keeperWindows[player] then
		return
	end


	if owner == player then return end

	if not useCooldown(
		player, "Role", 2
	) then

		return
	end

	if player:GetAttribute("STRIKE_Role")
		== "Goalkeeper" then

		player:SetAttribute(
			"STRIKE_Role",
			"Outfield"
		)

		return
	end

	if not player.Team then return end

	for _, teammate in ipairs(
		player.Team:GetPlayers()
	) do

		if teammate ~= player
			and teammate:GetAttribute(
				"STRIKE_Role"
			) == "Goalkeeper" then

			actionRemote:FireClient(

				player,
				"Notice",
				"TEAM ALREADY HAS A KEEPER"
			)

			return
		end
	end

	player:SetAttribute(
		"STRIKE_Role",
		"Goalkeeper"
	)

	actionRemote:FireClient(
		player,
		"Notice",
		"RETURN TO YOUR GOAL"
	)
end

--------------------------------------------------
-- PLAYSTYLE SELECTION
--------------------------------------------------

-- DEAD BALL RESTARTS
local function clearRestart()
	if restart and restart.Taker and restart.Taker.Character then
		restart.Taker.Character:SetAttribute("STRIKE_RestartAt",nil)
		restart.Taker.Character:SetAttribute("STRIKE_RestartKind",nil)
		restart.Taker.Character:SetAttribute("STRIKE_RestartDirection",nil)
	end
	restart=nil
	matchState:SetAttribute("RestartKind","")
	matchState:SetAttribute("RestartTaker",0)
	matchState:SetAttribute("RestartDeadline",0)
	matchState:SetAttribute("RestartId",0)
end

local function pauseClock(now)
	pauseAt=now
	matchState:SetAttribute("PauseAt",now)
end
local function resumeClock(now)
	if pauseAt then matchEnd+=math.max(0,now-pauseAt) pauseAt=nil end
	matchState:SetAttribute("PauseAt",0)
	matchState:SetAttribute("EndTime",matchEnd)
end
local function placeRestartTaker(p)
	if not restart then return end
	local r=restart
	if r.Taker and r.Taker.Character then
		r.Taker.Character:SetAttribute("STRIKE_RestartAt",nil)
		r.Taker.Character:SetAttribute("STRIKE_RestartKind",nil)
		r.Taker.Character:SetAttribute("STRIKE_RestartDirection",nil)
	end
	r.Taker=p
	r.Character=p and p.Character or nil
	r.ReadyAt=workspace:GetServerTimeNow()+(r.Kind=="Goal kick" and 2.5 or .65)
	if p then r.Deadline=math.max(r.Deadline,r.ReadyAt+6) matchState:SetAttribute("RestartDeadline",r.Deadline) end
	r.Charge=nil
	matchState:SetAttribute("RestartTaker",p and p.UserId or 0)
	if not p then return end
	local char,hrp,hum=getCharacter(p)
	if not char then return end
	local offset=r.Kind=="Throw-in" and 1.35 or 2.25
	local pos=Vector3.new(r.Point.X,groundY()+hum.HipHeight+hrp.Size.Y/2+.05,r.Point.Z)-r.Inward*offset
	char:PivotTo(CFrame.lookAt(pos,pos+r.Inward))
	hrp.AssemblyLinearVelocity=Vector3.zero
	hrp.AssemblyAngularVelocity=Vector3.zero
	char:SetAttribute("STRIKE_RestartAt",workspace:GetServerTimeNow())
	char:SetAttribute("STRIKE_RestartKind",r.Kind)
	char:SetAttribute("STRIKE_RestartDirection",r.Inward)
end
local function beginRestart(crossing,now)
	if matchPhase~="Playing" then return end
	bumpEpoch()
	cancelDives()
	if owner then releaseBall(Vector3.zero) end
	stopShotPhysics()
	table.clear(charges)
	table.clear(pendingVolleys)
	pendingKick=nil
	local lastTeam=ball:GetAttribute("STRIKE_LastTouchTeam")
	local sign=crossing.Sign
	local defending=sign==1 and blue or red
	local attacking=defending==blue and red or blue
	local kind,team,point,inward
	if crossing.Axis=="X" then
		kind="Throw-in"
		team=lastTeam=="Blue" and red or blue
		point=Vector3.new(sign*Rules.Touchline,groundY()+radius,math.clamp(crossing.Point.Z,-Rules.GoalLine+1,Rules.GoalLine-1))
		inward=Vector3.new(-sign,0,0)
	else
		if lastTeam==defending.Name then
			kind="Corner"
			team=attacking
			local side=crossing.Point.X>=0 and 1 or -1
			point=Vector3.new(side*(Rules.Touchline-.65),groundY()+radius,sign*(Rules.GoalLine-.65))
			inward=Vector3.new(-side,0,-sign).Unit
		else
			kind="Goal kick"
			team=defending
			point=Vector3.new(math.clamp(crossing.Point.X,-15,15),groundY()+radius,sign*147)
			inward=Vector3.new(0,0,-sign)
		end
	end
	restartId+=1
	restart={Id=restartId,Kind=kind,Team=team,Point=point,Inward=inward,Deadline=now+Rules.RestartDuration,ReadyAt=now+.45}
	matchPhase="Restart"
	pauseClock(now)
	matchState:SetAttribute("Phase",matchPhase)
	matchState:SetAttribute("RestartKind",kind)
	matchState:SetAttribute("RestartTeam",team.Name)
	matchState:SetAttribute("RestartDeadline",restart.Deadline)
	matchState:SetAttribute("RestartId",restartId)
	ball:SetAttribute("STRIKE_MatchLocked",true)
	ball.Anchored=true
	ball.CFrame=CFrame.new(point)
	ball.AssemblyLinearVelocity=Vector3.zero
	ball.AssemblyAngularVelocity=Vector3.zero
	placeRestartTaker(Rules.Choose(team,point,kind=="Goal kick"))
	-- Clear the immediate restart area so the taker has room to play.
	for _,p in ipairs(Players:GetPlayers()) do
		if p~=restart.Taker then
			local char,hrp=getCharacter(p)
			if char and flat(hrp.Position-point).Magnitude<5 then
				local away=flat(hrp.Position-point)
				if away.Magnitude<.1 then away=inward end
				local pos=point+away.Unit*5.5
				char:PivotTo(CFrame.lookAt(Vector3.new(pos.X,hrp.Position.Y,pos.Z),Vector3.new(point.X,hrp.Position.Y,point.Z)))
				hrp.AssemblyLinearVelocity=Vector3.zero
			end
		end
	end
	announce(kind:upper().."  /  "..team.Name:upper(),2)
end
local function executeRestart(aim,power,now)
	if not restart or matchPhase~="Restart" then return end
	local r=restart
	local p=r.Taker
	local char,hrp
	if p then char,hrp=getCharacter(p) end
	local direction=Rules.Aim(aim,r.Inward)
	power=math.clamp(power,.12,1)
	local velocity
	if r.Kind=="Throw-in" then
		velocity=direction*(16+power*30)+Vector3.new(0,10+power*10,0)
		-- Launch from just inside the touchline at hand height, not from the ground.
		local pos=r.Point+r.Inward*.9
		ball.CFrame=CFrame.new(pos.X,groundY()+4.2,pos.Z)
	else
		velocity=Physics.Launch((direction+Vector3.new(0,math.clamp(aim.Y,.04,.62),0)).Unit,power, direction,p and p:GetAttribute("STRIKE_Style") or "Balanced")
		ball.CFrame=CFrame.new(r.Point+r.Inward*.12)
	end
	bumpEpoch()
	ball.Anchored=false
	ball:SetAttribute("STRIKE_MatchLocked",false)
	pcall(function() ball:SetNetworkOwner(nil) end)
	if char then
		ignoreShooter(char)
		if r.Kind=="Throw-in" then char:SetAttribute("STRIKE_ThrowAt",now)
		else
			char:SetAttribute("STRIKE_ShotAt",now-Physics.KickWindup)
			char:SetAttribute("STRIKE_ShotFoot","Right")
			char:SetAttribute("STRIKE_ShotPower",power)
			char:SetAttribute("STRIKE_IsVolley",false)
			char:SetAttribute("STRIKE_ShotCurve",0)
		end
	end
	ball.AssemblyLinearVelocity=velocity
	ball.AssemblyAngularVelocity=r.Kind=="Throw-in" and Vector3.zero or Physics.InitialSpin(velocity,0,power,radius,p and p:GetAttribute("STRIKE_Style") or "Balanced")
	shotTime=now shotCurve=0 shotForce.Enabled=true
	ball:SetAttribute("ShotTime",now)
	ball:SetAttribute("ShotCurve",0)
	careerTouch(p)
 ball:SetAttribute("STRIKE_LastTouch",p and p.UserId or 0)
	ball:SetAttribute("STRIKE_LastTouchTeam",r.Team.Name)
	ball:SetAttribute("STRIKE_DirectThrow",r.Kind=="Throw-in")
	if p then pickupLocks[p]=os.clock()+1 end
	clearRestart()
	previousBallPosition=ball.Position
	previousEpoch=ball:GetAttribute("STRIKE_BallEpoch")
	nextPickup=os.clock()+.32
	replayRecorder:Clear()
	matchPhase="Playing"
	resumeClock(now)
	matchState:SetAttribute("Phase","Playing")
end

local function changeStyle(player)

	if owner == player then return end

	if not useCooldown(
		player,
		"Style",
		12
	) then

		return
	end

	local current = player:GetAttribute(
		"STRIKE_Style"
	)

	local index = table.find(
		STYLES,
		current
	) or 1

	repeat
		index = index % #STYLES + 1
	until (player:GetAttribute("STRIKE_Role")=="Goalkeeper" and (STYLES[index]=="Balanced" or STYLES[index]=="Sweeper Keeper")) or (player:GetAttribute("STRIKE_Role")~="Goalkeeper" and STYLES[index]~="Sweeper Keeper")

	player:SetAttribute(
		"STRIKE_Style",
		STYLES[index]
	)
end

--------------------------------------------------
-- VALIDATED ACTION INPUT
--------------------------------------------------

actionRemote.OnServerEvent:Connect(function(
	player, action, aim
)

	if typeof(action) ~= "string" then

		return
	end

	if action == "ClientReady" then
 player:SetAttribute("STRIKE_ClientReady",true)
 return
 end
 if action == "ReplaySkip" then
		if replay and matchPhase=="Goal" and replay.Voters[player.UserId]~=nil and aim==replay.Id then replay.Voters[player.UserId]=true end
		return
	elseif action == "RestartBegin" or action == "RestartRelease" or action == "RestartCancel" then
		local r=restart
		if matchPhase~="Restart" or not r or r.Taker~=player or not getCharacter(player) then return end
		if action=="RestartCancel" then r.Charge=nil return end
		local now=workspace:GetServerTimeNow()
		if now<r.ReadyAt and action~="RestartBegin" then r.Charge=nil return end
		if action=="RestartBegin" then if not r.Charge then r.Charge=now end
		elseif r.Charge and validAim(aim) then executeRestart(aim.Unit,math.clamp((now-r.Charge)/Physics.ChargeTime,.12,1),now) end
		return
	end
	if action == "Avatar" then
		if not useCooldown(player,"AvatarEdit",.4) then return end
		local data=Avatar.Validate(aim)
		if not data then return end
		for key,value in pairs(data) do player:SetAttribute("STRIKE_Avatar"..key,value) end
		if player.Character then paintCharacter(player,player.Character) end
		return
	elseif action == "SelectStyle" then
		if typeof(aim)~="string" or not table.find(STYLES,aim) or owner==player or charges[player] then return end
		local selected=(player:GetAttribute("STRIKE_Position") or "")~=""
		if selected and ((player:GetAttribute("STRIKE_Role")=="Goalkeeper" and aim~="Balanced" and aim~="Sweeper Keeper") or (player:GetAttribute("STRIKE_Role")~="Goalkeeper" and aim=="Sweeper Keeper")) then return end
		if selected and not useCooldown(player,"Style",12) then return end
		player:SetAttribute("STRIKE_Style",aim)
		return
	end
	if action == "Position" then
 if not player:GetAttribute("STRIKE_ClientReady") then actionRemote:FireClient(player,"Notice","STADIUM STILL LOADING") return end
		if matchPhase~="Playing" then return end
		if typeof(aim) ~= "string" or not slots[aim] or not player.Team then return end
		if player:GetAttribute("STRIKE_Position") ~= "" then return end
		for _, teammate in ipairs(player.Team:GetPlayers()) do
			if teammate ~= player and teammate:GetAttribute("STRIKE_Position") == aim then
				actionRemote:FireClient(player, "Notice", "POSITION TAKEN")
				return
			end
		end
		player:SetAttribute("STRIKE_Position", aim)
 if workspace.StreamingEnabled then player.ReplicationFocus=nil end
		player:SetAttribute("STRIKE_Role", aim == "GK" and "Goalkeeper" or "Outfield")
		if aim == "GK" and player:GetAttribute("STRIKE_Style") ~= "Sweeper Keeper" then player:SetAttribute("STRIKE_Style","Balanced") end
		if aim ~= "GK" and player:GetAttribute("STRIKE_Style") == "Sweeper Keeper" then player:SetAttribute("STRIKE_Style","Balanced") end
		if player.Character then paintCharacter(player,player.Character) end
		if player.Character then player.Character:SetAttribute("STRIKE_MovementLocked", false) end
		positionPlayer(player)
		return
	end
	if not slots[player:GetAttribute("STRIKE_Position") or ""] then return end
	if action == "PassCall" then
		if matchPhase=="Playing" and getCharacter(player) and owner~=player and useCooldown(player,"PassCall",2.5) then
			player:SetAttribute("STRIKE_PassCallUntil",workspace:GetServerTimeNow()+4)
		end
		return
	end
	if action == "Role" then return end
	if player:GetAttribute("STRIKE_Role") == "Goalkeeper" then
		if action == "Tackle" or action == "Header" or action == "Skill" then return end
	elseif action == "Keeper" then return end
	if matchPhase ~= "Playing" then return end

	if not useCooldown(
		player,
		"Input",
		0.055
	) then

		return
	end

	if action == "Tackle" then

		tackle(player)

	elseif action == "Header" then

		header(player, aim)

	elseif action == "Skill" then

		skill(player, aim)

	elseif action == "Keeper" then
		local assisted = typeof(aim) ~= "string" or aim == "Auto"
		if assisted and tryKeeperPickup(player) then return end
		beginSave(player, aim)

	elseif action == "Role" then

		toggleRole(player)

	elseif action == "Style" then

		changeStyle(player)
	end
end)

--------------------------------------------------
-- RESET BALL AND PLAYERS
--------------------------------------------------

local bots=Bots.New(pitch,ball,blue,red,groundY,function(b,dir,power,currentOwner,passTarget,mode)
 if mode=="Catch" then
  if owner or ball.Anchored or ball:GetAttribute("STRIKE_MatchLocked") or ball:GetAttribute("STRIKE_AIHold") then return false end
  stopShotPhysics() table.clear(pendingVolleys) table.clear(charges)
  ball:SetAttribute("STRIKE_AIHold",true) ball:SetAttribute("Possessed",true)
  ball.Anchored=true ball.CanCollide=false ball.CanTouch=false
  ball.AssemblyLinearVelocity=Vector3.zero ball.AssemblyAngularVelocity=Vector3.zero
  return true
 elseif mode=="Release" then
  if not ball:GetAttribute("STRIKE_AIHold") then return false end
  ball:SetAttribute("STRIKE_AIHold",false) ball:SetAttribute("Possessed",false)
  ball.Anchored=false ball.CanCollide=true ball.CanTouch=true
  pcall(function() ball:SetNetworkOwner(nil) end)
  nextPickup=os.clock()+.15
  if not dir then return true end
  local velocity=dir
  ignoreShooter(b.Model)
  ball.AssemblyLinearVelocity=velocity ball.AssemblyAngularVelocity=Vector3.zero
  shotTime=workspace:GetServerTimeNow() shotCurve=0 shotForce.Enabled=true
  ball:SetAttribute("ShotTime",shotTime) ball:SetAttribute("ShotCurve",0)
  careerTouch(nil)
 ball:SetAttribute("STRIKE_LastTouch",0) ball:SetAttribute("STRIKE_LastTouchTeam",b.Team.Name) ball:SetAttribute("STRIKE_DirectThrow",false)
  return true
 end
 if ball:GetAttribute("STRIKE_MatchLocked") or ball.Anchored or owner~=currentOwner or os.clock()<nextPickup then return false end
 if owner and character and workspace:GetServerTimeNow()-(character:GetAttribute("STRIKE_AIProtectedAt") or 0)<1.8 then return false end
 if owner and (owner.Team==b.Team or (character and character:GetAttribute("STRIKE_KeeperHold"))) then return false end
 if not owner and ball.AssemblyLinearVelocity.Magnitude>45 and b.Slot~="GK" then return false end
 if math.abs(ball.Position.X)>Rules.Touchline or math.abs(ball.Position.Z)>Rules.GoalLine then return false end
 local velocity=Physics.Launch(Vector3.new(dir.X,.08,dir.Z).Unit,power,dir,"Balanced")
 if not passTarget and b.Slot~="GK" then velocity=velocity*.78 end
 if passTarget then
  local distance=flat(passTarget.Position-ball.Position).Magnitude
  velocity=dir*math.clamp(math.sqrt(2*9*distance)+5,12,34)+Vector3.new(0,.6,0)
 end
 if owner then local old=owner releaseBall(velocity) pickupLocks[old]=os.clock()+.8 else ball.AssemblyLinearVelocity=velocity end
 ignoreShooter(b.Model)
 ball.AssemblyAngularVelocity=Physics.InitialSpin(velocity,0,power,radius,"Balanced")
 shotTime=workspace:GetServerTimeNow() shotCurve=0 shotForce.Enabled=true
 ball:SetAttribute("ShotTime",shotTime) ball:SetAttribute("ShotCurve",0)
 careerTouch(nil)
 ball:SetAttribute("STRIKE_LastTouch",0) ball:SetAttribute("STRIKE_LastTouchTeam",b.Team.Name) ball:SetAttribute("STRIKE_DirectThrow",false)
 nextPickup=os.clock()+.12
 if passTarget then
  local receiver=Players:GetPlayerFromCharacter(passTarget.Parent)
  if receiver then receiver:SetAttribute("STRIKE_PassCallUntil",0) end
 end
 return true
end)
local function kickoff()
 bots:Reset()
	bumpEpoch()
	clearRestart()
	ball.Anchored=false
	replayRecorder:Clear()
	cancelDives()


	releaseBall(Vector3.zero)
	stopShotPhysics()

	table.clear(pendingVolleys)
	table.clear(charges)
	table.clear(keeperWindows)
	table.clear(pickupLocks)
	table.clear(lastShots)
	table.clear(lastBegin)
	table.clear(actionCooldowns)
	keeperHoldUntil=0

	ball.CFrame = CFrame.new(
		0,
		groundY() + radius + 0.04,
		0
	)

	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero

	ball:SetAttribute("STRIKE_LastTouch", 0)
	ball:SetAttribute("STRIKE_LastTouchTeam","")
	ball:SetAttribute("STRIKE_DirectThrow",false)

	for _, player in ipairs(Players:GetPlayers()) do

		player:SetAttribute("STRIKE_PassCallUntil",0)
		positionPlayer(player)
	end

	previousBallPosition = ball.Position
	previousEpoch=ball:GetAttribute("STRIKE_BallEpoch")

	nextPickup = os.clock() + 0.75
end

--------------------------------------------------
-- GOAL SCORING
--------------------------------------------------

local function scoreGoal(team)

	if matchPhase ~= "Playing" then

		return
	end

	local lastTouch = ball:GetAttribute(
		"STRIKE_LastTouch"
	) or 0

	local scorer = Players:GetPlayerByUserId(
		lastTouch
	)

	if team == blue then

		scoreBlue += 1

	else

		scoreRed += 1
	end

	matchState:SetAttribute("BlueScore", scoreBlue)
	matchState:SetAttribute("RedScore", scoreRed)

	local scorerCard,assistCard
 local message = team.Name:upper() .. " GOAL!"

	if scorer then

		if scorer.Team == team then

			message ..= "  •  " .. scorer.DisplayName

			addStat(scorer, "Goals", 1)
			addStat(scorer, "XP", 50)
 scorerCard=Career.Card(scorer)
 if touchLast==scorer and touchPrevious and touchPrevious.Parent==Players and touchPrevious.Team==team and touchTime and os.clock()-touchTime<=15 then
 addStat(touchPrevious,"Assists",1) assistCard=Career.Card(touchPrevious)
 end

		else

			message ..= "  •  OWN GOAL"
		end
	end

	local now=workspace:GetServerTimeNow()
	replayRecorder:Sample(now,true)
	cancelDives()
	announce(message,Rules.ReplayDelay)
	matchPhase="Goal"
	pauseClock(now)
	restartId+=1
	replay={ScorerCard=scorerCard,AssistCard=assistCard,Id=restartId,Voters=Rules.Eligible(),SendAt=now+Rules.ReplayDelay,Sent=false,Message=message,Scorer=scorer and scorer.UserId or 0,Sign=team==blue and -1 or 1}
	resumeAt=now+Rules.ReplayDelay+Rules.ReplayDuration
	matchState:SetAttribute("ReplayId",replay.Id)
	matchState:SetAttribute("ReplayVotes",0)
	local _,total=Rules.Count(replay.Voters)
	matchState:SetAttribute("ReplayTotal",total)

	matchState:SetAttribute("Phase", matchPhase)
	matchState:SetAttribute("EndTime", matchEnd)

	ball:SetAttribute("STRIKE_MatchLocked", true)

	if owner then

		releaseBall(Vector3.zero)
	end

	table.clear(pendingVolleys)
	table.clear(charges)

	nextPickup = os.clock() + MATCH.GoalPause
end

--------------------------------------------------
-- SWEPT GOAL-LINE DETECTION
--
-- The entire ball must cross the goal line.
-- Detects fast shots between physics frames.
--------------------------------------------------

-- FULL TIME
--------------------------------------------------

local function finishMatch()

	pauseClock(workspace:GetServerTimeNow())
	cancelDives()


	matchPhase = "Finished"

	resumeAt =
		workspace:GetServerTimeNow()
		+ MATCH.EndPause

	matchState:SetAttribute("Phase", matchPhase)

	ball:SetAttribute("STRIKE_MatchLocked", true)

	if owner then

		releaseBall(Vector3.zero)
	end

	table.clear(charges)
	table.clear(pendingVolleys)

	if scoreBlue == scoreRed then

		announce(
			"FULL TIME  •  DRAW",
			MATCH.EndPause
		)

	else

		local winner =
			scoreBlue > scoreRed and blue or red

		for _, player in ipairs(
			winner:GetPlayers()
		) do

			if (player:GetAttribute("STRIKE_Position") or "")~="" then
 addStat(player, "Wins", 1)
 addStat(player, "XP", 100)
 end
		end

		announce(

			"FULL TIME  •  "
				.. winner.Name:upper()
				.. " WINS",

			MATCH.EndPause
		)
	end
end

--------------------------------------------------
-- MATCH LOOP
--------------------------------------------------

RunService.Heartbeat:Connect(function()

	local now = workspace:GetServerTimeNow()
	if matchPhase~="Playing" then bots:Step(os.clock(),matchPhase,owner) end

	--------------------------------------------------
	-- MATCH RESETS
	--------------------------------------------------

	if matchPhase=="Restart" then
		local r=restart
		if not r then
			kickoff() resumeClock(now) matchPhase="Playing" matchState:SetAttribute("Phase","Playing") ball:SetAttribute("STRIKE_MatchLocked",false) return
		end
		if r.Taker and (not r.Taker.Parent or not getCharacter(r.Taker) or r.Taker.Character~=r.Character) then placeRestartTaker(Rules.Choose(r.Team,r.Point,r.Kind=="Goal kick")) end
		if r.Kind=="Throw-in" and r.Taker and r.Taker.Character then
			local hrp=r.Taker.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local target=hrp.CFrame*CFrame.new(0,2.25,.12)
				ball.CFrame=ball.CFrame:Lerp(target,.18)
			end
		end
		if not r.Taker and now<r.Deadline-2 then
			local replacement=Rules.Choose(r.Team,r.Point,r.Kind=="Goal kick")
			if replacement then placeRestartTaker(replacement) end
		end
		if not r.Taker and now>=r.ReadyAt+(r.Kind=="Goal kick" and 3.5 or 2.5) then executeRestart(r.Inward,.40,now) return end
		if now>=r.Deadline then executeRestart(r.Inward,.40,now) end
		return
	end
	if matchPhase ~= "Playing" then
		if replay and matchPhase=="Goal" then
			if not replay.Sent then
				replayRecorder:Sample(now,false)
				if now>=replay.SendAt then
					replay.Sent=true
					replayRecorder:Sample(now,true)
					local eligible={}
					for id in pairs(replay.Voters) do table.insert(eligible,id) end
					actionRemote:FireAllClients("ReplayStart",replay.Id,replayRecorder.Frames,replay.Scorer,replay.Sign,replay.Message,now,eligible,replay.ScorerCard,replay.AssistCard)
				end
			end
			local votes,total=Rules.Count(replay.Voters)
			matchState:SetAttribute("ReplayVotes",votes)
			matchState:SetAttribute("ReplayTotal",total)
			if replay.Sent and (total==0 or votes==total) then resumeAt=now end
		end
		nextPickup = os.clock() + 0.25

		if now >= resumeAt then
			if replay then actionRemote:FireAllClients("ReplayEnd",replay.Id) replay=nil matchState:SetAttribute("ReplayId",0) matchState:SetAttribute("ReplayVotes",0) matchState:SetAttribute("ReplayTotal",0) end
			resumeClock(now)
			if matchPhase == "Finished" then
 local ok,err=pcall(Arena.Rotate,pitch,matchState)
 if not ok then warn("STRIKE scenery rotation failed",err) end
				scoreBlue = 0
				scoreRed = 0

				matchEnd = now + MATCH.Duration

				matchState:SetAttribute("BlueScore", 0)
				matchState:SetAttribute("RedScore", 0)
				matchState:SetAttribute("EndTime", matchEnd)
			end

			kickoff()

			matchPhase = "Playing"

			matchState:SetAttribute(
				"Phase",
				matchPhase
			)

			ball:SetAttribute(
				"STRIKE_MatchLocked",
				false
			)

			announce("KICK OFF", 1.25)
		end

		previousBallPosition = ball.Position

		return
	end

	--------------------------------------------------
	-- CLOCK AND GOALS
	--------------------------------------------------

	if now >= matchEnd then

		finishMatch()
		return
	end

	local epoch=ball:GetAttribute("STRIKE_BallEpoch")
	local raw=Rules.RawSample
	local current=ball.Position
	local observed=raw and raw.Epoch==epoch and raw.Position or current
	if previousEpoch~=epoch then
		previousBallPosition=current
		previousEpoch=epoch
		observed=current
	end
	local crossing=not ball:GetAttribute("STRIKE_AIHold") and Rules.Crossing(previousBallPosition,observed,radius) or nil
	-- A legal save may happen before the crossing; the keeper contact test rejects contacts beyond the line.
	local savedThisFrame=false
	if not crossing then savedThisFrame=stepDives(now) end
	Rules.ResetSample()
	replayRecorder:Sample(now,false)
	if not savedThisFrame and crossing then
		if Rules.IsGoal(crossing,groundY(),radius) and not ball:GetAttribute("STRIKE_DirectThrow") then
			scoreGoal(crossing.Sign==-1 and blue or red)
		else
			beginRestart(crossing,now)
		end
	end
	previousBallPosition=ball.Position
	previousEpoch=ball:GetAttribute("STRIKE_BallEpoch")

	if matchPhase ~= "Playing" then return end
	bots:Step(os.clock(),matchPhase,owner)
	previousBallPosition=ball.Position

	--------------------------------------------------
	-- Elite goalkeeper contacts are processed
	-- immediately before goal-line detection.

	--------------------------------------------------


-- KEEPER HAND-POSSESSION LIMIT
	--------------------------------------------------

	if owner and character and root and root.Parent
		and character:GetAttribute(
			"STRIKE_KeeperHold"
		) then

		if now >= keeperHoldUntil
			or not inKeeperArea(owner, root.Position) then

			local previousKeeper = owner

			local velocity =
				flat(root.CFrame.LookVector) * 6

			releaseBall(velocity)

			pickupLocks[previousKeeper] =
				os.clock() + 0.6
		end
	end
end)

--------------------------------------------------
-- CLEANUP
--------------------------------------------------

Players.PlayerRemoving:Connect(function(player)

	actionCooldowns[player] = nil
	finishDive(player)
	if restart and restart.Taker==player then placeRestartTaker(nil) end
	if replay then replay.Voters[player.UserId]=nil end

end)

-- Register actual physical player deflections as last touches, not just intentional shots.
ball.Touched:Connect(function(part)
	if owner or ball.Anchored or ball:GetAttribute("STRIKE_MatchLocked") or matchPhase~="Playing" then return end
	local ancestor=part
	local p
	while ancestor and ancestor~=workspace do
		if ancestor:IsA("Model") then p=Players:GetPlayerFromCharacter(ancestor) if p then break end end
		ancestor=ancestor.Parent
	end
	if not p or (p:GetAttribute("STRIKE_Position") or "")=="" or not p.Team then return end
	if os.clock()<(pickupLocks[p] or 0) and ball:GetAttribute("STRIKE_LastTouch")==p.UserId then return end
	careerTouch(p)
 ball:SetAttribute("STRIKE_LastTouch",p.UserId)
	ball:SetAttribute("STRIKE_LastTouchTeam",p.Team.Name)
	ball:SetAttribute("STRIKE_DirectThrow",false)
end)
local function watchReset(p)
	p.CharacterRemoving:Connect(function(char)
		charges[p]=nil pendingVolleys[p]=nil lastShots[p]=nil lastBegin[p]=nil actionCooldowns[p]=nil
		if owner==p and character==char then releaseBall(Vector3.zero) stopShotPhysics() end
		finishDive(p)
		if restart and restart.Taker==p then placeRestartTaker(nil) end
	end)
end
Players.PlayerAdded:Connect(watchReset)
for _,p in ipairs(Players:GetPlayers()) do watchReset(p) end
ball:SetAttribute("STRIKE_MatchLocked", false)

print("STRIKE | COMPETITIVE ENGINE ACTIVE")
