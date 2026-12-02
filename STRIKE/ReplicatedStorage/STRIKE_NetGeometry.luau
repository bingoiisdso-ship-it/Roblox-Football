-- STRIKE | Goal geometry and elastic net configuration
local Net = {}
Net.GoalLine = 158
Net.HalfWidth = 13
Net.Height = 9
Net.Depth = 6
Net.Spacing = 1.15
Net.Spring = 195
Net.Damping = 23
Net.MaxStretch = 2.35
Net.GroupName = "STRIKE_ElasticGoals"

function Net.Faces(sign, ground)
 local back = sign*(Net.GoalLine+Net.Depth)
 local middle = sign*(Net.GoalLine+Net.Depth/2)
 return {
  {Id="Back",Center=Vector3.new(0,ground+Net.Height/2,back),U=Vector3.xAxis,V=Vector3.yAxis,N=Vector3.new(0,0,sign),W=Net.HalfWidth*2,H=Net.Height},
  {Id="Left",Center=Vector3.new(-Net.HalfWidth,ground+Net.Height/2,middle),U=Vector3.new(0,0,sign),V=Vector3.yAxis,N=-Vector3.xAxis,W=Net.Depth,H=Net.Height},
  {Id="Right",Center=Vector3.new(Net.HalfWidth,ground+Net.Height/2,middle),U=Vector3.new(0,0,sign),V=Vector3.yAxis,N=Vector3.xAxis,W=Net.Depth,H=Net.Height},
  {Id="Roof",Center=Vector3.new(0,ground+Net.Height,middle),U=Vector3.xAxis,V=Vector3.new(0,0,sign),N=Vector3.yAxis,W=Net.HalfWidth*2,H=Net.Depth}
 }
end

function Net.Project(face,point)
 local delta=point-face.Center
 return delta:Dot(face.U),delta:Dot(face.V),delta:Dot(face.N)
end

function Net.InBounds(face,point,margin)
 local u,v=Net.Project(face,point)
 return math.abs(u)<=face.W/2+margin and math.abs(v)<=face.H/2+margin
end

function Net.Point(face,u,v)
 return face.Center+face.U*u+face.V*v
end

local function part(parent,name,size,cf,color,material,collide)
 local p=Instance.new("Part")
 p.Name=name
 p.Anchored=true
 p.Size=size
 p.CFrame=cf
 p.Color=color
 p.Material=material
 p.CanCollide=collide
 p.CanTouch=false
 p.CanQuery=collide
 p.CastShadow=false
 p.TopSurface=Enum.SurfaceType.Smooth
 p.BottomSurface=Enum.SurfaceType.Smooth
 p.Parent=parent
 return p
end

local function strand(parent,a,b)
 local beam=Instance.new("Beam")
 beam.Name="Cord"
 beam.Attachment0=a
 beam.Attachment1=b
 beam.Width0=.044
 beam.Width1=.044
 beam.Color=ColorSequence.new(Color3.fromRGB(232,237,233))
 beam.Transparency=NumberSequence.new(.14)
 beam.FaceCamera=true
 beam.LightEmission=.12
 beam.LightInfluence=.85
 beam.Segments=1
 beam.Parent=parent
end

local function buildFace(model,face)
 local f=Instance.new("Folder")
 f.Name=face.Id
 f.Parent=model
 local anchor=part(f,"NetAnchor",Vector3.new(.1,.1,.1),CFrame.new(face.Center),Color3.new(1,1,1),Enum.Material.SmoothPlastic,false)
 anchor.Transparency=1
 local nu=math.ceil(face.W/Net.Spacing)
 local nv=math.ceil(face.H/Net.Spacing)
 local grid={}
 for i=0,nu do
  grid[i]={}
  for j=0,nv do
   local u=(i/nu-.5)*face.W
   local v=(j/nv-.5)*face.H
   local a=Instance.new("Attachment")
   a.Name=string.format("Knot_%02d_%02d",i,j)
   a.Position=face.U*u+face.V*v
   a:SetAttribute("Rest",a.Position)
   a:SetAttribute("U",u)
   a:SetAttribute("V",v)
   -- Edges remain attached to the frame / neighboring sheet.
   a:SetAttribute("Pin",math.clamp(math.min(i,nu-i,j,nv-j),0,1))
   a.Parent=anchor
   grid[i][j]=a
   if i>0 then strand(f,grid[i-1][j],a) end
   if j>0 then strand(f,grid[i][j-1],a) end
  end
 end
end

function Net.Build(pitch)
 local floor=pitch:WaitForChild("Pitch")
 local ground=floor.Position.Y+floor.Size.Y/2
 local old=pitch:FindFirstChild(Net.GroupName)
 if old then old:Destroy() end
 local folder=Instance.new("Folder")
 folder.Name=Net.GroupName
 folder.Parent=pitch
 local tags=game:GetService("CollectionService")
 for _,sign in ipairs({-1,1}) do
  local model=Instance.new("Model")
  model.Name=sign==1 and "NorthGoalNet" or "SouthGoalNet"
  model:SetAttribute("Sign",sign)
  model.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
  model.Parent=folder
  tags:AddTag(model,"STRIKE_CameraIgnore")
  for _,face in ipairs(Net.Faces(sign,ground)) do buildFace(model,face) end
  -- Discreet rear net support uprights and top rail, independent of the goal mouth.
  local rear=sign*(Net.GoalLine+Net.Depth)
  local supportColor=Color3.fromRGB(195,205,200)
  for _,x in ipairs({-Net.HalfWidth,Net.HalfWidth}) do
   part(model,"RearNetSupport",Vector3.new(.13,Net.Height,.13),CFrame.new(x,ground+Net.Height/2,rear),supportColor,Enum.Material.Metal,false)
  end
  part(model,"RearNetRail",Vector3.new(Net.HalfWidth*2,.13,.13),CFrame.new(0,ground+Net.Height,rear),supportColor,Enum.Material.Metal,false)
  -- The original pitch ends at Z=120. Extend the ground beneath the net.
  local edge=math.abs(floor.Position.Z)+floor.Size.Z/2
  local far=Net.GoalLine+Net.Depth+Net.MaxStretch+1
  if far>edge then
   local apron=part(folder,"GoalGroundExtension_"..sign,Vector3.new(Net.HalfWidth*2+7,floor.Size.Y,far-edge),CFrame.new(0,floor.Position.Y,sign*(far+edge)/2),floor.Color,floor.Material,true)
   apron.CastShadow=floor.CastShadow
  end
 end
 return folder
end

-- Scaled football penalty arcs: only the portion outside the penalty box.
function Net.BuildMarkings(pitch,addBoxes)
 local floor=pitch:WaitForChild("Pitch")
 local ground=floor.Position.Y+floor.Size.Y/2
 local old=pitch:FindFirstChild("STRIKE_PenaltyArcs")
 if old then old:Destroy() end
 local folder=Instance.new("Folder")
 folder.Name="STRIKE_PenaltyArcs"
 folder.Parent=pitch
 local color=Color3.fromRGB(245,245,240)
 local y=ground+.031
 local width=.24
 local front=124
 local spotZ=136
 local radius=18.3
 local theta=math.acos((spotZ-front)/radius)
 local function line(parent,name,a,b)
  local size=Vector3.new(width,.022,(b-a).Magnitude+.015)
  return part(parent,name,size,CFrame.lookAt((a+b)/2,b),color,Enum.Material.SmoothPlastic,false)
 end
 local function point(x,z)
  return Vector3.new(x,y,z)
 end
 for _,sign in ipairs({-1,1}) do
  local side=Instance.new("Folder")
  side.Name=sign==1 and "North" or "South"
  side.Parent=folder
  local segments=64
  local previous=nil
  for i=0,segments do
   local a=-theta+2*theta*i/segments
   local p=point(radius*math.sin(a),sign*(spotZ-radius*math.cos(a)))
   if previous then line(side,"PenaltyD",previous,p) end
   previous=p
  end
  if addBoxes then
   -- 64-wide penalty box aligned to the server's keeper area, and a smaller goal area.
   for _,box in ipairs({{Half=32,Front=front},{Half=19,Front=147}}) do
    line(side,"BoxFront",point(-box.Half,sign*box.Front),point(box.Half,sign*box.Front))
    line(side,"BoxSide",point(-box.Half,sign*box.Front),point(-box.Half,sign*Net.GoalLine))
    line(side,"BoxSide",point(box.Half,sign*box.Front),point(box.Half,sign*Net.GoalLine))
   end
   local mark=part(side,"PenaltySpot",Vector3.new(.022,.55,.55),CFrame.new(0,y,sign*spotZ)*CFrame.Angles(0,0,math.pi/2),color,Enum.Material.SmoothPlastic,false)
   mark.Shape=Enum.PartType.Cylinder
  end
 end
 return folder
end

return Net
