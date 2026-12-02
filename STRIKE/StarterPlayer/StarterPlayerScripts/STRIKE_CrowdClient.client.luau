-- STRIKE | Animated stadium crowd
local RunService=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local match=RS:WaitForChild("STRIKE_Match")
local rng=Random.new(741)
local fans={}
local stadium
local visuals
local function limb(name,size,color,shape)
 local p=Instance.new("Part")
 p.Name=name p.Size=size p.Color=color p.Shape=shape or Enum.PartType.Block
 p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false p.CastShadow=false
 p.Parent=visuals
 return p
end
local function rebuild(model)
 for _,f in ipairs(fans) do
  if f.Body.Parent then f.Body.LocalTransparencyModifier=0 end
  if f.Head.Parent then f.Head.LocalTransparencyModifier=0 end
 end
 if visuals then visuals:Destroy() end
 table.clear(fans)
 stadium=model
 if not model then return end
 local arch=model:FindFirstChild("NightArchitecture")
 if not arch then return end
 visuals=Instance.new("Folder") visuals.Name="STRIKE_LocalCrowd" visuals.Parent=model
 local heads={}
 for _,p in ipairs(arch:GetChildren()) do
  if p.Name=="SpectatorHead" then
   heads[string.format("%.2f:%.2f:%.2f",p.Position.X,p.Position.Y,p.Position.Z)]=p
  end
 end
 for _,p in ipairs(arch:GetChildren()) do
  if p.Name~="Spectator" then continue end
  local q=p.Position
  local head=heads[string.format("%.2f:%.2f:%.2f",q.X,q.Y+.66,q.Z)]
  if not head then continue end
  local frame=CFrame.lookAt(q,q+Vector3.new(-math.sign(q.X),0,0))
  local body=limb("Torso",Vector3.new(.85,.85,.65),p.Color)
  local h=limb("Head",head.Size,head.Color,Enum.PartType.Ball)
  local left=limb("LeftArm",Vector3.new(.23,.72,.23),p.Color)
  local right=limb("RightArm",left.Size,p.Color)
  p.LocalTransparencyModifier=1 head.LocalTransparencyModifier=1
  table.insert(fans,{Body=p,Head=head,Torso=body,H=h,L=left,R=right,Frame=frame,Phase=rng:NextNumber(0,6.28),Rate=rng:NextNumber(.8,1.4),Team=q.Z>=0 and "Blue" or "Red"})
 end
end
local blue=match:GetAttribute("BlueScore") or 0
local red=match:GetAttribute("RedScore") or 0
local celebration=0
local winner
local function score()
 local b=match:GetAttribute("BlueScore") or 0
 local r=match:GetAttribute("RedScore") or 0
 if b>blue or r>red then winner=b>blue and "Blue" or "Red" celebration=os.clock()+6 end
 blue,red=b,r
end
match:GetAttributeChangedSignal("BlueScore"):Connect(score)
match:GetAttributeChangedSignal("RedScore"):Connect(score)
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
 elapsed+=dt
 if elapsed<1/20 then return end
 elapsed=0
 local model=pitch:FindFirstChild("STRIKE_Stadium")
 if model~=stadium then rebuild(model) end
 local now=os.clock()
 local ball=pitch:FindFirstChild("Football") or workspace:FindFirstChild("Football")
 local z=ball and ball.Position.Z or 0
 local phase=match:GetAttribute("Phase")
 local camera=workspace.CurrentCamera
 for _,f in ipairs(fans) do
  local near=not camera or (camera.CFrame.Position-f.Frame.Position).Magnitude<230
  local t=now*f.Rate+f.Phase
  local goal=now<celebration
  local cheer=goal and f.Team==winner
  local sad=goal and f.Team~=winner
  local attack=math.abs(z)>105 and ((z<0 and f.Team=="Blue") or (z>0 and f.Team=="Red"))
  local active=cheer or attack or phase=="Kickoff"
  local bounce=near and (cheer and math.max(0,math.sin(t*7))*.55 or math.sin(t*2)*.035) or 0
  local lean=sad and -.23 or math.sin(t*1.8)*.06
  local cf=f.Frame*CFrame.new(0,bounce,0)*CFrame.Angles(lean,0,math.sin(t)*.04)
  f.Torso.CFrame=cf
  f.H.CFrame=cf*CFrame.new(0,.66,0)
  local wave=active and (2.4+math.sin(t*5)*.45) or (.25+math.max(0,math.sin(t*2))*.7)
  if sad then wave=.12 end
  for _,side in ipairs({-1,1}) do
   local arm=side<0 and f.L or f.R
   local shoulder=cf*CFrame.new(side*.51,.29,0)
   arm.CFrame=shoulder*CFrame.Angles(-wave,0,side*(active and .35 or .12))*CFrame.new(0,-.36,0)
  end
 end
end)
