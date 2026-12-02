-- STRIKE | Server-controlled tactical football squad
local Players=game:GetService("Players")
local StarterPlayer=game:GetService("StarterPlayer")
local Bots={}
local Dive=require(script.Parent:WaitForChild("STRIKE_KeeperDive"))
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
 function self:Place(b)
  local s=slots[b.Slot]
  local p=Vector3.new(s[1],ground()+b.Hum.HipHeight+b.Root.Size.Y/2+.1,s[2]*b.Sign)
  b.Model:PivotTo(CFrame.lookAt(p,p+Vector3.new(0,0,-b.Sign)))
  b.Root.AssemblyLinearVelocity=Vector3.zero b.Root.AssemblyAngularVelocity=Vector3.zero
  b.Hum:Move(Vector3.zero) b.NextKick=os.clock()+.8
  b.Dive=nil b.Plan=nil b.Roll=nil b.Hum.AutoRotate=true b.Model:SetAttribute("STRIKE_Diving",false) b.Model:SetAttribute("STRIKE_DiveAt",nil)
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
      if b then b.Model:Destroy() self.List[key]=nil end
     elseif not b then spawn(team,slot) end
    end
   end
  end
  for _,b in pairs(self.List) do
   local root,hum=b.Root,b.Hum
   local pos=root.Position
   if phase~="Playing" then
    b.Dive=nil b.Plan=nil b.Roll=nil hum.AutoRotate=true b.Model:SetAttribute("STRIKE_Diving",false)
    hum.WalkSpeed=0 hum:Move(Vector3.zero)
    continue
   end
   local bp,v=ball.Position,ball.AssemblyLinearVelocity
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
       if (a+delta*t).Magnitude<=ball.Size.X/2+.85 and bp.Z*b.Sign<line then
        if kick(b,(forward+right*d.Side*.65).Unit,.32,nil,nil) then d.Saved=true end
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
    if kick(b,forward,.28,nil,nil) then b.NextKick=now+1.1 b.Plan=nil continue end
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
     if kick(b,forward,.38,nil,nil) then b.NextKick=now+2 end
    end
   end
  end
 end
 return self
end
return Bots
