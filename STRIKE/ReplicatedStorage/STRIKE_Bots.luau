-- STRIKE | Server-controlled tactical football squad
local Players=game:GetService("Players")
local StarterPlayer=game:GetService("StarterPlayer")
local Bots={}
local slots={ST={0,12},LW={-42,24},RW={42,24},CM={0,48},LB={-38,92},CB={0,100},RB={38,92},GK={0,148}}
local order={"ST","LW","RW","CM","LB","CB","RB","GK"}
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
  if now<self.NextThink then return end
  self.NextThink=now+.12
  local nearest={}
  local humans={}
  for _,p in ipairs(Players:GetPlayers()) do
   local c=p.Character local h=c and c:FindFirstChildOfClass("Humanoid") local root=c and c:FindFirstChild("HumanoidRootPart")
   if root and h and h.Health>0 and (p:GetAttribute("STRIKE_Position") or "")~="" then table.insert(humans,{Root=root,Team=p.Team}) end
  end
  local humanClose=false
  for _,h in ipairs(humans) do if flat(h.Root.Position-ball.Position).Magnitude<5 then humanClose=true break end end
  local calls={}
  for _,p in ipairs(Players:GetPlayers()) do
   local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
   if root and (p:GetAttribute("STRIKE_Position") or "")~="" and (p:GetAttribute("STRIKE_PassCallUntil") or 0)>workspace:GetServerTimeNow() then calls[p.Team]=root end
  end
  for _,b in pairs(self.List) do
   if b.Slot~="GK" then
    local d=flat(ball.Position-b.Root.Position).Magnitude
    if not nearest[b.Team] or d<nearest[b.Team].D then nearest[b.Team]={Bot=b,D=d} end
   end
  end
  for _,b in pairs(self.List) do
   if phase~="Playing" then b.Hum:Move(Vector3.zero) b.Hum.WalkSpeed=0 continue end
   local pos=b.Root.Position local bp=ball.Position
   local delta=flat(bp-pos) local dist=delta.Magnitude
   local s=slots[b.Slot]
   local target=Vector3.new(s[1]+math.clamp(bp.X*.28,-19,19),pos.Y,b.Sign*s[2]+math.clamp(bp.Z*.45,-65,65))
   local humanNear=false
   for _,p in ipairs(b.Team:GetPlayers()) do
    local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if r and (p:GetAttribute("STRIKE_Position") or "")~="" and flat(r.Position-bp).Magnitude<6 then humanNear=true break end
   end
   local pressing=nearest[b.Team] and nearest[b.Team].Bot==b and (not owner or owner.Team~=b.Team)
   if b.Slot=="GK" then
    target=Vector3.new(math.clamp(bp.X*.55,-11,11),pos.Y,b.Sign*148)
    if bp.Z*b.Sign>126 and math.abs(bp.X)<30 and not owner then target=bp end
   elseif pressing and not (humanNear and not owner) then target=bp+flat(ball.AssemblyLinearVelocity)*.12
   elseif owner and owner.Team==b.Team then target+=Vector3.new(0,0,-b.Sign*18) end
   target=Vector3.new(math.clamp(target.X,-76,76),pos.Y,math.clamp(target.Z,-155,155))
   b.Hum.WalkSpeed=pressing and 16 or 13
   b.Hum:MoveTo(target)
   local eligible=not (humanClose and not owner and b.Slot~="GK") and dist<(owner and 1.65 or 2.4)
   if not eligible then b.ContactSince=nil elseif not b.ContactSince then b.ContactSince=now end
   if eligible and now-(b.ContactSince or now)>=(owner and .65 or .35) and bp.Y-ground()< (b.Slot=="GK" and 5 or 1.9) and now>=b.NextKick and (not owner or owner.Team~=b.Team) then
    local goal=Vector3.new(math.random(-8,8),ground(),-b.Sign*158)
    local aim=goal-bp
    local power=.78
    local requested=calls[b.Team]
    local passTarget=nil
    local function clearLane(target)
     local d=flat(target-bp)
     if d.Magnitude<.1 then return false end
     for _,h in ipairs(humans) do
      if h.Team~=b.Team then local v=flat(h.Root.Position-bp) local t=v:Dot(d)/d:Dot(d) if t>.08 and t<.95 and (v-d*t).Magnitude<2.8 then return false end end
     end
     for _,o in pairs(self.List) do
      if o.Team~=b.Team then
       local v=flat(o.Root.Position-bp) local t=v:Dot(d)/d:Dot(d)
       if t>.08 and t<.95 and (v-d*t).Magnitude<2.8 then return false end
      end
     end
     return true
    end
    if requested and flat(requested.Position-bp).Magnitude>4 and flat(requested.Position-bp).Magnitude<85 and clearLane(requested.Position) then
     passTarget=requested
     aim=requested.Position+flat(requested.AssemblyLinearVelocity)*.35-bp
     power=math.clamp(flat(aim).Magnitude/110,.15,.48)
    elseif math.abs(goal.Z-bp.Z)>48 and (self.PassStreak or 0)<2 then
     local best,score
     for _,p in ipairs(b.Team:GetPlayers()) do
      local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
      if r and (p:GetAttribute("STRIKE_Position") or "")~="" then
       local d=flat(r.Position-bp).Magnitude
       local value=(bp.Z-r.Position.Z)*b.Sign-d*.25
       if d>8 and d<70 and value>0 and clearLane(r.Position) and (not score or value>score) then best,score=r.Position,value end
      end
     end
     for _,other in pairs(self.List) do
      if other~=b and other.Team==b.Team then
       local d=flat(other.Root.Position-bp).Magnitude
       local value=(bp.Z-other.Root.Position.Z)*b.Sign-d*.25
       if d>8 and d<65 and value>0 and clearLane(other.Root.Position) and (not score or value>score) then best,score=other.Root.Position,value end
      end
     end
     if best then aim=best-bp power=math.clamp(flat(aim).Magnitude/85,.25,.55) self.PassStreak=(self.PassStreak or 0)+1 else power=.55 self.PassStreak=0 end
    else self.PassStreak=0
    end
    local dir=flat(aim)
    if dir.Magnitude>.1 and kick(b,dir.Unit,power,owner,passTarget) then b.NextKick=now+3.2 b.ContactSince=nil self.NextThink=now+.22 b.Model:SetAttribute("STRIKE_ShotAt",workspace:GetServerTimeNow()) end
   end
  end
 end
 return self
end
return Bots
