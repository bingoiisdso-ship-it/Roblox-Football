-- STRIKE | Authoritative elastic net physics
-- Two-sided swept sphere contacts, damped membrane force, no rigid net walls.
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local Net=require(RS:WaitForChild("STRIKE_NetGeometry"))
local Rules=require(RS:WaitForChild("STRIKE_MatchRules"))
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local ball=pitch:WaitForChild("Football")
local floor=pitch:WaitForChild("Pitch")
local goals=pitch:WaitForChild(Net.GroupName)
local remote=RS:FindFirstChild("STRIKE_NetImpact")
if not remote then
 remote=Instance.new("RemoteEvent")
 remote.Name="STRIKE_NetImpact"
 remote.Parent=RS
end
local ground=floor.Position.Y+floor.Size.Y/2
local sheets={}
for _,sign in ipairs({-1,1}) do
 for _,face in ipairs(Net.Faces(sign,ground)) do
  face.Sign=sign
  table.insert(sheets,face)
 end
end
local contacts={}
local previous=ball.Position
local function reset()
 table.clear(contacts)
 previous=ball.Position
end
ball:GetAttributeChangedSignal("Possessed"):Connect(reset)
ball:GetAttributeChangedSignal("STRIKE_BallEpoch"):Connect(reset)
RunService.PostSimulation:Connect(function(dt)
 if not ball.Parent or ball.Anchored or ball:GetAttribute("Possessed") then reset() return end
 dt=math.clamp(dt,1/240,1/20)
 local position=ball.Position
 Rules.RawSample={Position=position,Epoch=ball:GetAttribute("STRIKE_BallEpoch") or 0}
 local velocity=ball.AssemblyLinearVelocity
 local radius=ball.Size.Y/2
 if (position-previous).Magnitude>25 or not goals.Parent then reset() return end
 -- Avoid touching the normal pitch / shot system until the ball approaches a goal.
 if math.abs(position.Z)<Net.GoalLine-8 and math.abs(previous.Z)<Net.GoalLine-8 then reset() return end
 local changed=false
 local corrected=false
 for index,face in ipairs(sheets) do
  local _,_,oldD=Net.Project(face,previous)
  local _,_,newD=Net.Project(face,position)
  local side=contacts[index]
  if not side then
   local candidate=oldD>=0 and 1 or -1
   local from,to=candidate*oldD,candidate*newD
   local closing=-velocity:Dot(face.N*candidate)
   if from>=radius-.035 and to<radius and closing>.08 then
    local alpha=math.clamp((from-radius)/math.max(from-to,.00001),0,1)
    local contactPoint=previous:Lerp(position,alpha)
    if Net.InBounds(face,contactPoint,radius*.85) then
     side=candidate
     contacts[index]=side
     local u,v=Net.Project(face,contactPoint)
     u=math.clamp(u,-face.W/2,face.W/2)
     v=math.clamp(v,-face.H/2,face.H/2)
     remote:FireAllClients(face.Sign,face.Id,u,v,-side,math.clamp(closing*.028,.12,Net.MaxStretch),workspace:GetServerTimeNow())
    end
   end
  end
  if side then
   local normal=face.N*side
   local depth=radius-side*newD
   if depth<=0 or not Net.InBounds(face,position,radius+Net.MaxStretch*.2) then
    contacts[index]=nil
   else
    -- The more the net is displaced, the harder it pulls back.
    local normalSpeed=velocity:Dot(normal)
    if depth>Net.MaxStretch then
     position+=normal*(depth-Net.MaxStretch)
     depth=Net.MaxStretch
     corrected=true
     -- Hard safety stop only beyond the elastic travel limit.
     if normalSpeed<0 then
      velocity-=normal*(normalSpeed*.92)
      normalSpeed=velocity:Dot(normal)
      changed=true
     end
    end
    local acceleration=math.max(0,Net.Spring*depth-Net.Damping*normalSpeed)
    local dv=math.min(acceleration*dt,math.max(0,-normalSpeed)+math.sqrt(Net.Spring)*depth)
    if dv>.0001 then
     velocity+=normal*dv
     -- Light tangential friction dissipates spin and sideways motion in the mesh.
     local tangent=velocity-normal*velocity:Dot(normal)
     velocity-=tangent*math.clamp(depth*.9*dt,0,.12)
     changed=true
    end
   end
  end
 end
 if corrected then ball.CFrame=CFrame.new(position)*ball.CFrame.Rotation end
 if changed then
  local delta=velocity-ball.AssemblyLinearVelocity
  ball:ApplyImpulse(delta*ball.AssemblyMass)
  ball.AssemblyAngularVelocity*=math.exp(-2.4*dt)
 end
 previous=ball.Position
end)
print("STRIKE | ELASTIC NET PHYSICS ACTIVE")
