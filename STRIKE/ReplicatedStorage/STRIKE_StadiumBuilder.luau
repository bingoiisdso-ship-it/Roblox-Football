-- STRIKE | Arena environment builder
-- Preserve existing pitch, goals, lines and net physics. All dimensions in studs.
local Stadium={}
local CS=game:GetService("CollectionService")
local Lighting=game:GetService("Lighting")
local function part(parent,name,size,cf,color,material,collide,transparent)
 local p=Instance.new("Part")
 p.Name=name p.Anchored=true p.Size=size p.CFrame=cf p.Color=color
 p.Material=material or Enum.Material.SmoothPlastic
 p.CanCollide=collide==true p.CanTouch=false p.CanQuery=collide==true
 p.Transparency=transparent or 0
 p.TopSurface=Enum.SurfaceType.Smooth p.BottomSurface=Enum.SurfaceType.Smooth
 p.CastShadow=not (transparent==1)
 p.Parent=parent
 return p
end
local dark=Color3.fromRGB(25,34,42)
local steel=Color3.fromRGB(74,87,96)
local white=Color3.fromRGB(224,232,235)
function Stadium.Build(pitch)
 local old=pitch:FindFirstChild("STRIKE_Stadium")
 if old then old:Destroy() end
 local floor=pitch:WaitForChild("Pitch")
 local y=floor.Position.Y+floor.Size.Y/2
 local root=Instance.new("Model") root.Name="STRIKE_Stadium" root.Parent=pitch
 local ground=Instance.new("Folder",root) ground.Name="Runoff"
 local safe=Instance.new("Folder",root) safe.Name="BallSafety"
 local stands=Instance.new("Folder",root) stands.Name="Grandstands"
 local detail=Instance.new("Folder",root) detail.Name="Architecture"
 -- continuous safety platform just below the playing surface; no coplanar grass.
 part(ground,"ArenaFoundation",Vector3.new(202,2,290),CFrame.new(0,y-1.07,0),Color3.fromRGB(61,104,68),Enum.Material.Grass,true)
 -- perimeter walls are outside the runoff and behind the elastic nets.
 for _,sign in ipairs({-1,1}) do
  for _,spec in ipairs({
   {Vector3.new(1,68,290),Vector3.new(sign*101,y+33,0)},
   {Vector3.new(202,68,1),Vector3.new(0,y+33,sign*145)}
  }) do
   local p=part(safe,"InvisibleSafetyWall",spec[1],CFrame.new(spec[2]),dark,nil,true,1)
   CS:AddTag(p,"STRIKE_CameraIgnore")
   p.CustomPhysicalProperties=PhysicalProperties.new(.7,.25,.35,1,1)
  end
 end
 local roof=part(safe,"HighBallSafetyCeiling",Vector3.new(202,1,290),CFrame.new(0,y+67.5,0),dark,nil,true,1)
 CS:AddTag(roof,"STRIKE_CameraIgnore")
 -- Recessed stands outside the safety walls. Seat blocks avoid thousands of seat parts.
 for _,sign in ipairs({-1,1}) do
  for row=1,8 do
   local height=row*1.55
   local color=row%3==0 and Color3.fromRGB(64,95,126) or row%3==1 and Color3.fromRGB(40,59,79) or Color3.fromRGB(52,75,101)
   for section=-2,2 do
    local z=section*50
    local x=sign*(105+row*3.5)
    part(stands,"SideTerrace",Vector3.new(3.6,height,46),CFrame.new(x,y+height/2,z),steel,nil,true)
    part(stands,"SideSeats",Vector3.new(1.6,.55,46),CFrame.new(x+sign*.45,y+height+.26,z),color,nil,false)
    part(stands,"SideSeatBack",Vector3.new(.30,.85,46),CFrame.new(x+sign*1.12,y+height+.71,z),color,nil,false)
   end
   for section=-1,1 do
    local x=section*59
    local z=sign*(149+row*3.5)
    part(stands,"EndTerrace",Vector3.new(55,height,3.6),CFrame.new(x,y+height/2,z),steel,nil,true)
    part(stands,"EndSeats",Vector3.new(55,.55,1.6),CFrame.new(x,y+height+.26,z+sign*.45),color,nil,false)
    part(stands,"EndSeatBack",Vector3.new(55,.85,.3),CFrame.new(x,y+height+.71,z+sign*1.12),color,nil,false)
   end
  end
  for _,z in ipairs({-115,-55,0,55,115}) do
   part(detail,"RoofColumn",Vector3.new(1.2,23,1.2),CFrame.new(sign*132,y+11.5,z),dark,Enum.Material.Metal,true)
  end
  part(detail,"SideCanopy",Vector3.new(28,.7,254),CFrame.new(sign*119,y+23,0)*CFrame.Angles(0,0,math.rad(-sign*4)),dark,Enum.Material.Metal,false)
  part(detail,"EndCanopy",Vector3.new(184,.7,22),CFrame.new(0,y+23,sign*163)*CFrame.Angles(math.rad(sign*4),0,0),dark,Enum.Material.Metal,false)
  for z=-100,100,25 do
   part(detail,"CanopyLighting",Vector3.new(.22,.22,11),CFrame.new(sign*108,y+22.1,z),white,Enum.Material.Neon,false)
  end
  -- perimeter advertising outside field lines, not in the goal mouth.
  for z=-102,102,12 do
   local board=part(detail,"TouchlineBoard",Vector3.new(.35,1.6,11.6),CFrame.new(sign*88,y+.8,z),dark,nil,false)
   local gui=Instance.new("SurfaceGui") gui.Face=sign==1 and Enum.NormalId.Left or Enum.NormalId.Right gui.CanvasSize=Vector2.new(400,64) gui.LightInfluence=.4 gui.Parent=board
   local text=Instance.new("TextLabel",gui) text.Size=UDim2.fromScale(1,1) text.BackgroundTransparency=1 text.Text="STRIKE  /  UNSCRIPTED" text.Font=Enum.Font.GothamBold text.TextScaled=true text.TextColor3=white
  end
 end
 for _,x in ipairs({-99,99}) do
  for _,z in ipairs({-141,141}) do
   part(detail,"FloodlightTower",Vector3.new(1.4,32,1.4),CFrame.new(x,y+16,z),steel,Enum.Material.Metal,false)
   local target=Vector3.new(0,y+4,0)
   local pos=Vector3.new(x,y+32,z)
   local head=part(detail,"FloodlightArray",Vector3.new(7,2.8,.75),CFrame.lookAt(pos,target),dark,Enum.Material.Metal,false)
   for i=-2,2 do
    part(detail,"FloodlightLens",Vector3.new(1.15,2.1,.1),head.CFrame*CFrame.new(i*1.3,0,-.44),white,Enum.Material.Neon,false)
   end
  end
 end
 -- Low-poly landscaping outside the covered stands, no gameplay colliders.
 local scenery=Instance.new("Folder",root) scenery.Name="Surroundings"
 local rng=Random.new(117)
 for _,sign in ipairs({-1,1}) do
  for i=-4,4 do
   local x=sign*149
   local z=i*35
   part(scenery,"TreeTrunk",Vector3.new(.85,7,.85),CFrame.new(x,y+3.5,z),Color3.fromRGB(105,81,61),Enum.Material.Wood,false)
   local crown=part(scenery,"TreeCrown",Vector3.new(6.2,8.5,6.2),CFrame.new(x,y+8,z),Color3.fromRGB(50,104,70),Enum.Material.Grass,false)
   crown.Shape=Enum.PartType.Ball
  end
  for i=-4,4 do
   local h=rng:NextNumber(18,43)
   local x=i*35
   local z=sign*(211+rng:NextNumber(0,20))
   part(scenery,"DistantBuilding",Vector3.new(rng:NextNumber(14,25),h,rng:NextNumber(15,25)),CFrame.new(x,y+h/2,z),Color3.fromRGB(99,121,135),Enum.Material.SmoothPlastic,false)
  end
 end
 -- Restrained sunny broadcast lighting, no heavy post-processing.
 Lighting.ClockTime=15.2 Lighting.Brightness=2.4
 Lighting.Ambient=Color3.fromRGB(125,133,144)
 Lighting.OutdoorAmbient=Color3.fromRGB(155,164,172)
 Lighting.GlobalShadows=true
 local grade=Lighting:FindFirstChild("STRIKE_StadiumGrade") or Instance.new("ColorCorrectionEffect")
 grade.Name="STRIKE_StadiumGrade" grade.Contrast=.035 grade.Saturation=.025 grade.Brightness=.015 grade.Parent=Lighting
 return root
end
return Stadium
