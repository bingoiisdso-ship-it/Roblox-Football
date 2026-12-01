-- STRIKE | Keeper possession & drop-kick V1
-- One shared timeline for server ball contact and client rig animation.
local Keeper = {}
Keeper.ReleaseTime = 0.18
Keeper.ContactTime = 0.44
Keeper.Duration = 1.02
Keeper.HoldSeconds = 6

function Keeper.Ease(t)
 t = math.clamp(t,0,1)
 return t*t*(3-2*t)
end

local function rot(x,y,z)
 return CFrame.Angles(math.rad(x),math.rad(y),math.rad(z))
end

function Keeper.HoldPose()
 return {
  LeftShoulder=rot(64,0,17), RightShoulder=rot(64,0,-17),
  LeftElbow=rot(48,0,0), RightElbow=rot(48,0,0),
  LeftWrist=rot(-12,0,0), RightWrist=rot(-12,0,0)
 }
end

local hold = Keeper.HoldPose()
local extend = {
 Root=CFrame.new(0,-.08,0), Waist=rot(-8,0,0),
 LeftShoulder=rot(84,0,14), RightShoulder=rot(84,0,-14),
 LeftElbow=rot(12,0,0), RightElbow=rot(12,0,0),
 RightHip=rot(-15,0,0), RightKnee=rot(-35,0,0),
 LeftHip=rot(10,0,0), LeftKnee=rot(-18,0,0)
}
local load = {
 Root=CFrame.new(0,-.11,0), Waist=rot(-9,-12,0),
 LeftShoulder=rot(45,0,-32), RightShoulder=rot(-18,0,18),
 LeftElbow=rot(30,0,0), RightElbow=rot(45,0,0),
 RightHip=rot(-35,0,0), RightKnee=rot(-78,0,0), RightAnkle=rot(12,0,0),
 LeftHip=rot(10,0,0), LeftKnee=rot(-22,0,0), LeftAnkle=rot(10,0,0)
}
local strike = {
 Root=CFrame.new(0,.03,0), Waist=rot(7,12,-4),
 LeftShoulder=rot(-8,0,-38), RightShoulder=rot(-32,0,25),
 LeftElbow=rot(28,0,0), RightElbow=rot(38,0,0),
 RightHip=rot(43,0,0), RightKnee=rot(-6,0,0), RightAnkle=rot(-15,0,0),
 LeftHip=rot(5,0,0), LeftKnee=rot(-10,0,0)
}
local follow = {
 Waist=rot(12,19,-6), LeftShoulder=rot(-20,0,-28), RightShoulder=rot(-42,0,22),
 LeftElbow=rot(30,0,0), RightElbow=rot(28,0,0),
 RightHip=rot(68,0,0), RightKnee=rot(-25,0,0), RightAnkle=rot(-10,0,0),
 LeftHip=rot(8,0,0), LeftKnee=rot(-14,0,0)
}
local frames = {{0,hold},{.18,extend},{.30,load},{.44,strike},{.61,follow},{.84,{}},{1.02,{}}}
function Keeper.PuntPose(age)
 age = math.clamp(age,0,Keeper.Duration)
 for i=1,#frames-1 do
  local a,b=frames[i],frames[i+1]
  if age<=b[1] then
   local t=Keeper.Ease((age-a[1])/(b[1]-a[1]))
   local result={}
   for name,pose in pairs(a[2]) do result[name]=pose:Lerp(b[2][name] or CFrame.identity,t) end
   for name,pose in pairs(b[2]) do if not result[name] then result[name]=CFrame.identity:Lerp(pose,t) end end
   return result
  end
 end
 return {}
end

local function followMotor(parent,motors,poses,name)
 local joint=motors[name]
 if not parent or not joint then return nil end
 return parent*joint.C0*(poses[name] or CFrame.identity)*joint.C1:Inverse()
end

function Keeper.Grip(motors,poses)
 local pelvis=followMotor(CFrame.identity,motors,poses,"Root")
 local torso=followMotor(pelvis,motors,poses,"Waist")
 local hands={}
 for _,side in ipairs({"Left","Right"}) do
  local upper=followMotor(torso,motors,poses,side.."Shoulder")
  local lower=followMotor(upper,motors,poses,side.."Elbow")
  local hand=followMotor(lower,motors,poses,side.."Wrist")
  if hand then table.insert(hands,hand.Position) end
 end
 if #hands==2 then return CFrame.new((hands[1]+hands[2])/2+Vector3.new(0,0,-.12)) end
 return CFrame.new(0,.55,-1.02)
end

function Keeper.HoldOffset(motors)
 return Keeper.Grip(motors,hold)
end

function Keeper.CatchWeight(age)
 return Keeper.Ease(age/.23)
end

function Keeper.CatchPose(poses,age)
 local result=table.clone(poses)
 local weight=Keeper.CatchWeight(age)
 for name,pose in pairs(hold) do
  result[name]=(result[name] or CFrame.identity):Lerp(pose,weight)
 end
 return result
end

function Keeper.ContactOffset(motors,radius)
 local pelvis=followMotor(CFrame.identity,motors,strike,"Root")
 local upper=followMotor(pelvis,motors,strike,"RightHip")
 local lower=followMotor(upper,motors,strike,"RightKnee")
 local foot=followMotor(lower,motors,strike,"RightAnkle")
 if foot then
  return CFrame.new(foot.Position+Vector3.new(0,.12,-radius*.75))
 end
 return CFrame.new(.45,-1.3,-1.8)
end

function Keeper.BallOffset(motors,age,radius,start)
 if age<=Keeper.ReleaseTime then
  return start:Lerp(Keeper.Grip(motors,extend),Keeper.Ease(age/Keeper.ReleaseTime))
 end
 local t=math.clamp((age-Keeper.ReleaseTime)/(Keeper.ContactTime-Keeper.ReleaseTime),0,1)
 local from=Keeper.Grip(motors,extend).Position
 local to=Keeper.ContactOffset(motors,radius).Position
 local p=Vector3.new(from.X+(to.X-from.X)*t,from.Y+(to.Y-from.Y)*t*t,from.Z+(to.Z-from.Z)*t)
 return CFrame.new(p)
end

function Keeper.Aim(aim)
 local flat=Vector3.new(aim.X,0,aim.Z)
 if flat.Magnitude<.001 then return aim end
 return (flat.Unit*math.sqrt(1-math.clamp(aim.Y,-.12,.66)^2)+Vector3.new(0,math.clamp(aim.Y,-.12,.66),0)).Unit
end

function Keeper.Power(power)
 return .28+.72*math.clamp(power,0,1)
end

-- Ground collection: shared pose and reach-to-grip timeline.
Keeper.PickupDuration = .88
Keeper.PickupContact = .34
Keeper.PickupRange = 2.8
Keeper.PickupMaxSpeed = 17
local scoop = {
 Root=CFrame.new(0,-1.02,-.10),
 Waist=rot(24,0,0), Neck=rot(-18,0,0),
 LeftHip=rot(45,0,-6), RightHip=rot(45,0,6),
 LeftKnee=rot(-80,0,0), RightKnee=rot(-80,0,0),
 LeftAnkle=rot(35,0,0), RightAnkle=rot(35,0,0),
 LeftShoulder=rot(29,0,12), RightShoulder=rot(29,0,-12),
 LeftElbow=rot(10,0,0), RightElbow=rot(10,0,0)
}
function Keeper.PickupPose(age)
 local t=age<=Keeper.PickupContact and Keeper.Ease(age/Keeper.PickupContact)
  or (1-Keeper.Ease((age-Keeper.PickupContact)/(Keeper.PickupDuration-Keeper.PickupContact)))
 local result={}
 for name,pose in pairs(scoop) do
  local target=age<=Keeper.PickupContact and CFrame.identity or hold[name] or CFrame.identity
  result[name]=target:Lerp(pose,t)
 end
 for name,pose in pairs(hold) do
  if not result[name] then result[name]=CFrame.identity:Lerp(pose,age<=Keeper.PickupContact and 0 or 1-t) end
 end
 return result
end
function Keeper.PickupOffset(motors,age,initial)
 if age<=Keeper.PickupContact then return initial end
 local alpha=Keeper.Ease((age-Keeper.PickupContact)/.19)
 return initial:Lerp(Keeper.Grip(motors,Keeper.PickupPose(age)),alpha)
end

return Keeper
