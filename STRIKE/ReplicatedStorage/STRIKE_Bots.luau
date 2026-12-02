-- STRIKE | Server-controlled tactical football squad
local Players=game:GetService("Players")
local StarterPlayer=game:GetService("StarterPlayer")
local Bots={}
local Dive=require(script.Parent:WaitForChild("STRIKE_KeeperDive"))
local Keeper=require(script.Parent:WaitForChild("STRIKE_KeeperPossession"))
local Net=require(script.Parent:WaitForChild("STRIKE_NetGeometry"))
local Physics=require(script.Parent:WaitForChild("STRIKE_ShotPhysics"))
local line=Net.GoalLine
local plane=line-3.5
local rng=Random.new()
local function chance(x,y,speed)
 local corner=math.clamp(math.abs(x)/Net.HalfWidth,0,1)
 local high=math.clamp(y/Net.Height,0,1)
 return math.clamp(.82-.30*corner-.19*high-.23*math.clamp((speed-20)/65,0,1),.20,.80)
end
local slots={ST={0,12},LW={-42,24},RW={42,24},CM={0,48},LB={-38,92},CB={0,100},RB={38,92},GK={0,plane}}
local order={"GK"}
local function flat(v) return Vector3.new(v.X,0,v.Z) end
-- Continuous segment versus expanded keeper-local box.
local function sweptBox(a,b,half)
 local lo,hi=0,1
 for _,axis in ipairs({"X","Y","Z"}) do
  local d=b[axis]-a[axis]
  if math.abs(d)<.00001 then
   if math.abs(a[axis])>half[axis] then return false end
  else
   local t1=(-half[axis]-a[axis])/d
   local t2=(half[axis]-a[axis])/d
   lo=math.max(lo,math.min(t1,t2))
   hi=math.min(hi,math.max(t1,t2))
   if lo>hi then return false end
  end
 end
 return true
end
function Bots.New(pitch,ball,blue,red,ground,kick)
 local old=pitch:FindFirstChild("STRIKE_Bots") if old then old:Destroy() end
 local folder=Instance.new("Folder",pitch) folder.Name="STRIKE_Bots"
 local self={List={},NextRoster=0,NextThink=0,Folder=folder}
 local template=StarterPlayer:FindFirstChild("StarterCharacter")
 local function spawn(team,slot)
  if not template then return end
  local model=template:Clone()
  model.Name=team.Name.."_"..slot.."_AI"
  for _,o in ipairs(model:GetDescendants()) do
   if o:IsA("LuaSourceContainer") then o:Destroy()
   elseif o:IsA("BasePart") then o.Anchored=false
    if o.Name:find("Torso") or o.Name:find("UpperArm") then o.Color=slot=="GK" and Color3.fromRGB(225,180,55) or team==blue and Color3.fromRGB(42,93,225) or Color3.fromRGB(213,54,61) end
   end
  end
  local root=model:FindFirstChild("HumanoidRootPart")
  local hum=model:FindFirstChildOfClass("Humanoid")
  if not root or not hum then model:Destroy() return end
  model:SetAttribute("STRIKE_Bot",true) model:SetAttribute("STRIKE_Team",team.Name)
  hum.DisplayName=slot.." · AI" hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.Viewer hum.NameDisplayDistance=35
  hum.WalkSpeed=17 hum.AutoRotate=true
  model.Parent=folder
  pcall(function() root:SetNetworkOwner(nil) end)
  local b={Model=model,Root=root,Hum=hum,Team=team,Slot=slot,Sign=team==blue and 1 or -1,NextKick=0,Phase=0}
  self.List[team.Name..slot]=b
  self:Place(b)
 end
 local function release(b,velocity)
  if self.Holder~=b then return end
  kick(b,velocity,0,nil,nil,"Release") self.Holder=nil b.Held=nil b.Punt=nil
  b.Model:SetAttribute("STRIKE_KeeperHold",false)
 end
 local function catch(b,now)
  if self.Holder or not kick(b,nil,0,nil,nil,"Catch") then return false end
  self.Holder=b b.Held=now b.Motors=Dive.GetMotors(b.Model)
  b.Model:SetAttribute("STRIKE_KeeperHold",true) b.Model:SetAttribute("STRIKE_CatchAt",workspace:GetServerTimeNow())
  return true
 end
 function self:Place(b)
  release(b,nil)
  local s=slots[b.Slot]
  local p=Vector3.new(s[1],ground()+b.Hum.HipHeight+b.Root.Size.Y/2+.1,s[2]*b.Sign)
  b.Model:PivotTo(CFrame.lookAt(p,p+Vector3.new(0,0,-b.Sign)))
  b.Root.AssemblyLinearVelocity=Vector3.zero b.Root.AssemblyAngularVelocity=Vector3.zero
  b.Hum:Move(Vector3.zero) b.NextKick=os.clock()+.8
  b.Dive=nil b.Plan=nil b.Roll=nil b.PreviousBall=nil b.PreviousRoot=nil b.Hum.AutoRotate=true b.Model:SetAttribute("STRIKE_Diving",false) b.Model:SetAttribute("STRIKE_DiveAt",nil)
 end
 function self:Reset() self.PassStreak=0 for _,b in pairs(self.List) do self:Place(b) end end
 function self:Step(now,phase,owner,dt)
  if now>=self.NextRoster then
   self.NextRoster=now+1
   local active=false
   for _,p in ipairs(Players:GetPlayers()) do if (p:GetAttribute("STRIKE_Position") or "")~="" then active=true break end end
   for _,team in ipairs({blue,red}) do
    local occupied={}
    for _,p in ipairs(team:GetPlayers()) do occupied[p:GetAttribute("STRIKE_Position") or ""]=true end
    for _,slot in ipairs(order) do
     local key=team.Name..slot local b=self.List[key]
     if not active or occupied[slot] or (b and (not b.Model.Parent or b.Hum.Health<=0)) then
      if b then release(b,nil) b.Model:Destroy() self.List[key]=nil end
     elseif not b then spawn(team,slot) end
    end
   end
  end
  for _,b in pairs(self.List) do
   local root,hum=b.Root,b.Hum
   local pos=root.Position
   if phase~="Playing" then
    release(b,nil)
    b.Dive=nil b.Plan=nil b.Roll=nil hum.AutoRotate=true b.Model:SetAttribute("STRIKE_Diving",false)
    hum.WalkSpeed=0 hum:Move(Vector3.zero)
    continue
   end
   local bp,v=ball.Position,ball.AssemblyLinearVelocity
   local previousBall=b.PreviousBall or bp
   local previousRoot=b.PreviousRoot or pos
   b.PreviousBall=bp b.PreviousRoot=pos
   local shot=ball:GetAttribute("ShotTime") or 0
   if owner or (b.Roll and b.Roll.Shot~=shot) or v.Z*b.Sign< -2 then b.Roll=nil end
   if not owner and v.Z*b.Sign>3 and not b.Roll then
    local time=math.max(0,(plane-bp.Z*b.Sign)/v.Z/b.Sign)
    if time<1.65 then
     local predicted=bp+v*time
     if bp.Y>ground()+ball.Size.Y/2+.18 or math.abs(v.Y)>=4 then predicted-=Vector3.yAxis*(Physics.Gravity*.5*time*time) end
     local probability=chance(predicted.X,math.max(0,predicted.Y-ground()),v.Magnitude)
     b.Roll={Shot=shot,Allowed=rng:NextNumber()<probability}
     b.Model:SetAttribute("STRIKE_SaveChance",probability)
    end
   end
   local forward=Vector3.new(0,0,-b.Sign)
   local facing=CFrame.lookAt(pos,pos+forward)
   local right=facing.RightVector
   if self.Holder and self.Holder~=b then continue end
   if self.Holder==b then
    hum.WalkSpeed=0 hum:Move(Vector3.zero)
    if b.Dive and now-b.Dive.Start>=Dive.Duration then b.Dive=nil b.Model:SetAttribute("STRIKE_Diving",false) end
    local offset=Keeper.HoldOffset(b.Motors)
    if b.Dive then
     local age=now-b.Dive.Start
     offset=Keeper.Grip(b.Motors,Keeper.CatchPose(Dive.Pose(b.Dive.Level,b.Dive.Side,age),now-b.Held))
    end
    if not b.Dive and not b.Punt and now-b.Held>2.1 then
     local best,score
     for _,p in ipairs(b.Team:GetPlayers()) do
      local c=p.Character local rr=c and c:FindFirstChild("HumanoidRootPart") local h=c and c:FindFirstChildOfClass("Humanoid")
      if rr and h and h.Health>0 and (p:GetAttribute("STRIKE_Position") or "")~="" then
       local value=(p:GetAttribute("STRIKE_PassCallUntil") or 0)>workspace:GetServerTimeNow() and 1000 or 0
       value+=math.clamp((pos.Z-rr.Position.Z)*b.Sign,0,150)-flat(rr.Position-pos).Magnitude*.3
       if not score or value>score then best,score=p,value end
      end
     end
     local rr=best and best.Character and best.Character:FindFirstChild("HumanoidRootPart")
     local target=rr and rr.Position+flat(rr.AssemblyLinearVelocity)*.55+forward*7 or pos+forward*65
     target=Vector3.new(math.clamp(target.X,-70,70),ground(),math.clamp(target.Z,-line+8,line-8))
     local delta=flat(target-pos) if delta.Magnitude<5 then delta=forward*15 end
     local dir=delta.Unit
     root.CFrame=CFrame.lookAt(pos,pos+dir)
     local flight=math.clamp(delta.Magnitude/48,.65,2.8)
     b.Punt={At=now,Velocity=dir*math.clamp(delta.Magnitude/flight,18,70)+Vector3.yAxis*math.clamp(Physics.Gravity*flight*.5,12,52),Start=offset,Direction=dir}
     b.Model:SetAttribute("STRIKE_PuntAt",workspace:GetServerTimeNow()) b.Model:SetAttribute("STRIKE_PuntDirection",dir)
     if best then best:SetAttribute("STRIKE_PassCallUntil",0) end
    end
    if b.Punt then
     local p=b.Punt local age=now-p.At
     root.CFrame=CFrame.lookAt(root.Position,root.Position+p.Direction)
     offset=Keeper.BallOffset(b.Motors,age,ball.Size.X/2,p.Start)
     ball.CFrame=root.CFrame*offset
     if age>=Keeper.ContactTime then release(b,p.Velocity) b.NextKick=now+1.2 end
    else ball.CFrame=root.CFrame*offset end
    continue
   end
   -- Check the entire lower body before the animation-only hand test.
   -- A missed probability roll still permits a goal.
   if not owner and not ball.Anchored and b.Roll and b.Roll.Allowed and v.Z*b.Sign>0 and bp.Z*b.Sign<line then
    local rad=ball.Size.X/2
    local center=Vector3.new(pos.X,ground()+1.25,pos.Z)
    local oldCenter=Vector3.new(previousRoot.X,ground()+1.25,previousRoot.Z)
    local width=b.Dive and 2.5 or 1.65
    local hit=sweptBox(previousBall-oldCenter,bp-center,Vector3.new(width+rad,1.25+rad,1.35+rad))
    if hit and catch(b,now) then
     b.Plan=nil
     if b.Dive then b.Dive.Saved=true end
     ball.CFrame=root.CFrame*Keeper.HoldOffset(b.Motors)
     continue
    end
   end
   if b.Dive then
    local d=b.Dive local age=now-d.Start
    hum.WalkSpeed=0 hum:Move(Vector3.zero)
    if age>=Dive.Duration then
     b.Dive=nil hum.AutoRotate=true b.Model:SetAttribute("STRIKE_Diving",false) b.NextKick=now+.7
    else
     local speed=Dive.Motion(age)*d.Profile.SideSpeed*1.18
     local current=root.AssemblyLinearVelocity
     root.CFrame=CFrame.lookAt(root.Position,root.Position+forward)
     root.AssemblyAngularVelocity=Vector3.zero
     local remaining=(d.TargetX-root.Position.X)*d.Direction.X
     local lateralSpeed=math.min(speed,math.max(0,remaining)*12)
     root.AssemblyLinearVelocity=d.Direction*lateralSpeed+forward*2+Vector3.new(0,current.Y,0)
     if not d.Launched and age<Dive.LaunchTime then
      local eta=math.clamp((plane-bp.Z*b.Sign)/math.max(v.Z*b.Sign,1),0,.6)
      d.TargetX=math.clamp(bp.X+v.X*eta,-Net.HalfWidth,Net.HalfWidth)
      local dx=d.TargetX-root.Position.X
      if math.abs(dx)>.15 then
       d.Direction=Vector3.new(math.sign(dx),0,0)
       d.Side=d.Direction:Dot(right)<0 and -1 or 1
       b.Model:SetAttribute("STRIKE_DiveSide",d.Side)
      end
     end
     if not d.Launched and age>=Dive.LaunchTime then
      d.Launched=true root:ApplyImpulse(Vector3.yAxis*root.AssemblyMass*d.Profile.Lift)
     end
     if not owner and b.Roll and b.Roll.Allowed and not d.Saved and age>=Dive.ContactStart and age<=Dive.ContactEnd then
      local hands=Dive.Hands(root.CFrame,d.Motors,d.Level,d.Side,age)
      local previous=d.LastHands or hands
      local lastBall=d.LastBall or bp
      d.LastHands=hands d.LastBall=bp
      for name,hand in pairs(hands) do
       local a=(previous[name] or hand)-lastBall local z=hand-bp local delta=z-a
       local t=math.clamp(-a:Dot(delta)/math.max(delta:Dot(delta),.0001),0,1)
       if (a+delta*t).Magnitude<=ball.Size.X/2+1.35 and bp.Z*b.Sign<line then
        if catch(b,now) then d.Saved=true end
        break
       end
      end
     end
    end
    continue
   end
   local target=Vector3.new(math.clamp(bp.X*.38,-7,7),pos.Y,b.Sign*plane)
   hum.WalkSpeed=11
   hum.AutoRotate=false
   root.CFrame=CFrame.lookAt(pos,pos+forward)
   hum:MoveTo(target)
   if owner or now<b.NextKick then b.Plan=nil continue end
   if v.Z*b.Sign>3 and bp.Z*b.Sign<line and math.abs(bp.Z-pos.Z)<1.5 and math.abs(bp.X-pos.X)<1.15 and bp.Y-ground()<4.5 and b.Roll and b.Roll.Allowed then
    if catch(b,now) then b.Plan=nil continue end
   end
   local toward=v.Z*b.Sign
   local t=(plane-bp.Z*b.Sign)/math.max(toward,.01)
   if toward>5 and t>0 and t<1.65 then
    local predicted=bp+v*t
    local grounded=bp.Y<=ground()+ball.Size.Y/2+.18 and math.abs(v.Y)<4
    if not grounded then predicted-=Vector3.yAxis*(Physics.Gravity*.5*t*t) end
    predicted=Vector3.new(predicted.X,math.max(ground()+ball.Size.Y/2,predicted.Y),predicted.Z)
    if math.abs(predicted.X)<13 and predicted.Y-ground()<9 and predicted.Y-ground()>-.5 then
     if not b.Plan then b.Plan={At=now+.12+math.random()*.10,Miss=not (b.Roll and b.Roll.Allowed)} end
     if not b.Plan.Miss and t>.18 then hum:MoveTo(Vector3.new(math.clamp(predicted.X,-8,8),pos.Y,b.Sign*plane)) end
     if now>=b.Plan.At and not b.Plan.Miss and t<=.58 then
      local contactX=predicted.X
      local lateral=contactX-root.Position.X
      local height=predicted.Y-ground()
      local level=height<2.3 and "Low" or height<5.1 and "Middle" or "High"
      local side=lateral*right.X<0 and -1 or 1
      local profile=Dive.Profiles[level]
      if profile then
       hum.AutoRotate=false
       root.CFrame=CFrame.lookAt(pos,pos+forward)
       b.Dive={Start=now,Level=level,Side=side,Direction=Vector3.new(math.sign(lateral),0,0),TargetX=contactX,Profile=profile,Motors=Dive.GetMotors(b.Model)}
       b.Model:SetAttribute("STRIKE_DiveLevel",level)
       b.Model:SetAttribute("STRIKE_DiveSide",side)
       b.Model:SetAttribute("STRIKE_DiveTargetX",contactX)
       b.Model:SetAttribute("STRIKE_DiveAt",workspace:GetServerTimeNow())
       b.Model:SetAttribute("STRIKE_Diving",true)
       b.Plan=nil
      end
     end
    else b.Plan=nil end
   else
    b.Plan=nil
    if flat(bp-pos).Magnitude<2.1 and v.Magnitude<12 and bp.Y-ground()<1.8 then
     if catch(b,now) then b.Plan=nil end
    end
   end
  end
 end
 return self
end
return Bots
