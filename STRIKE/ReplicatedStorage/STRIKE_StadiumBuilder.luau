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
 -- Broadcast-grade pitch striping, premium concourse, crowd blocks and roof trusses.
 local field=Instance.new("Folder",root) field.Name="PitchFinish"
 for i=0,15 do
  local stripe=part(field,"MownGrass",Vector3.new(160,.008,15),CFrame.new(0,y+.005,-120+7.5+i*15),i%2==0 and Color3.fromRGB(70,123,74) or Color3.fromRGB(61,113,66),Enum.Material.Grass,false)
  stripe.CastShadow=false
 end
 local premium=Instance.new("Folder",root) premium.Name="BroadcastArchitecture"
 local crowd=Instance.new("Folder",root) crowd.Name="CrowdSilhouettes"
 local palette={Color3.fromRGB(202,211,219),Color3.fromRGB(54,91,146),Color3.fromRGB(183,66,71),Color3.fromRGB(36,43,50),Color3.fromRGB(203,179,106),Color3.fromRGB(110,133,152)}
 local function beamBetween(parent,name,a,b,w,h,color)
  local p=part(parent,name,Vector3.new(w,h,(b-a).Magnitude),CFrame.lookAt((a+b)/2,b),color,Enum.Material.Metal,false)
  return p
 end
 local function surface(p,face,value,color,name)
  local sg=Instance.new("SurfaceGui",p) sg.Face=face sg.CanvasSize=Vector2.new(900,220) sg.LightInfluence=.25
  local l=Instance.new("TextLabel",sg) l.Name=name or "Display" l.BackgroundTransparency=1 l.Size=UDim2.fromScale(1,1) l.Text=value l.TextScaled=true l.Font=Enum.Font.GothamBlack l.TextColor3=color
  return l
 end
 for _,sign in ipairs({-1,1}) do
  -- Lower and upper concourse fascia with continuous railings.
  part(premium,"SideConcourse",Vector3.new(5,1.1,252),CFrame.new(sign*103,y+1,0),dark,Enum.Material.Concrete,false)
  part(premium,"EndConcourse",Vector3.new(198,1.1,5),CFrame.new(0,y+1,sign*147),dark,Enum.Material.Concrete,false)
  for _,z in ipairs({-124,-76,-26,26,76,124}) do
   for row=1,8 do
    part(premium,"AisleStep",Vector3.new(3.5,.16,3.1),CFrame.new(sign*(105+row*3.5),y+row*1.55+.12,z),Color3.fromRGB(154,161,164),Enum.Material.Concrete,false)
   end
   beamBetween(premium,"AisleRail",Vector3.new(sign*108,y+2.4,z),Vector3.new(sign*133,y+13.7,z),.11,.11,white)
  end
  for _,x in ipairs({-90,-30,30,90}) do
   for row=1,8 do
    part(premium,"EndAisleStep",Vector3.new(3.2,.16,3.5),CFrame.new(x,y+row*1.55+.12,sign*(149+row*3.5)),Color3.fromRGB(154,161,164),Enum.Material.Concrete,false)
   end
  end
  for z=-120,120,30 do
   local a=Vector3.new(sign*132,y+23,z)
   local b=Vector3.new(sign*106,y+21,z)
   beamBetween(premium,"RoofRib",a,b,.28,.4,steel)
   beamBetween(premium,"DiagonalBrace",Vector3.new(sign*132,y+16.5,z),b,.22,.22,steel)
  end
  for x=-90,90,30 do
   beamBetween(premium,"EndRoofRib",Vector3.new(x,y+23,sign*174),Vector3.new(x,y+21,sign*151),.28,.4,steel)
  end
  local fascia=part(premium,"ArenaFascia",Vector3.new(.35,2.0,252),CFrame.new(sign*105,y+20.9,0),dark,Enum.Material.Metal,false)
  surface(fascia,sign==1 and Enum.NormalId.Left or Enum.NormalId.Right,"S T R I K E     /     U N S C R I P T E D     F O O T B A L L",white)
  local screen=part(premium,"ScoreboardScreen",Vector3.new(27,8,.6),CFrame.new(0,y+19,sign*151),dark,Enum.Material.SmoothPlastic,false)
  surface(screen,sign==1 and Enum.NormalId.Front or Enum.NormalId.Back,"STRIKE   0 — 0",Color3.fromRGB(193,243,87),"StadiumScore")
  local surround=part(premium,"ScoreboardFrame",Vector3.new(28,8.8,.35),CFrame.new(0,y+19,sign*151.5),steel,Enum.Material.Metal,false)
  for _,x in ipairs({-42,42}) do
   local tunnel=part(premium,"TunnelPortal",Vector3.new(12,5.5,.45),CFrame.new(x,y+2.75,sign*148.5),dark,Enum.Material.Concrete,false)
   surface(tunnel,sign==1 and Enum.NormalId.Front or Enum.NormalId.Back,"PLAYERS  /  STAFF",white)
  end
  -- Low-detail spectator silhouettes in clusters, static for mobile performance.
  for row=2,8,2 do
   for section=-2,2 do
    for cluster=-2,2 do
     local x=sign*(105+row*3.5)
     local z=section*50+cluster*8
     local h=rng:NextNumber(.7,1.05)
     local body=part(crowd,"CrowdCluster",Vector3.new(.8,h,5.2),CFrame.new(x,y+row*1.55+.65+h/2,z),palette[rng:NextInteger(1,#palette)],nil,false)
     body.CastShadow=false
     local heads=part(crowd,"CrowdHeadCluster",Vector3.new(.54,.35,4.9),CFrame.new(x,y+row*1.55+.65+h+.15,z),Color3.fromRGB(154,120,98),nil,false)
     heads.CastShadow=false
    end
   end
   for section=-1,1 do
    for cluster=-2,2 do
     local z=sign*(149+row*3.5)
     local x=section*59+cluster*9
     local body=part(crowd,"EndCrowdCluster",Vector3.new(5.5,.85,.8),CFrame.new(x,y+row*1.55+1.05,z),palette[rng:NextInteger(1,#palette)],nil,false) body.CastShadow=false
    end
   end
  end
  for _,z in ipairs({-118,118}) do
   local x=sign*80
   part(field,"CornerFlagPole",Vector3.new(.10,3.8,.10),CFrame.new(x,y+1.9,z),white,Enum.Material.Metal,false)
   part(field,"CornerFlag",Vector3.new(1.25,.68,.065),CFrame.new(x-sign*.62,y+3.35,z),Color3.fromRGB(193,243,87),Enum.Material.Fabric,false)
  end
 end
 -- Detailed technical areas outside touchlines, clear of restart locations.
 for _,sign in ipairs({-1,1}) do
  for _,z in ipairs({-26,26}) do
   local x=sign*94
   part(premium,"DugoutBase",Vector3.new(4.5,.18,17),CFrame.new(x,y+.1,z),steel,Enum.Material.Concrete,false)
   part(premium,"DugoutBench",Vector3.new(1.3,.55,14),CFrame.new(x+sign*.5,y+.65,z),Color3.fromRGB(51,67,86),nil,false)
   part(premium,"DugoutBack",Vector3.new(.2,3.2,16),CFrame.new(x+sign*2,y+1.8,z),steel,Enum.Material.Metal,false)
   part(premium,"DugoutCanopy",Vector3.new(4.6,.22,17),CFrame.new(x,y+3.5,z),dark,Enum.Material.Metal,false)
  end
 end
 -- Restrained sunny broadcast lighting, no heavy post-processing.
 Lighting.ClockTime=16.1 Lighting.Brightness=2.7
 Lighting.Ambient=Color3.fromRGB(125,133,144)
 Lighting.OutdoorAmbient=Color3.fromRGB(155,164,172)
 Lighting.GlobalShadows=true
 local grade=Lighting:FindFirstChild("STRIKE_StadiumGrade") or Instance.new("ColorCorrectionEffect")
 grade.Name="STRIKE_StadiumGrade" grade.Contrast=.065 grade.Saturation=.035 grade.Brightness=.012 grade.Parent=Lighting
 -- Expand the stadium length without stretching the goal mouth.
 local sceneryExtra=Instance.new("Folder",root) sceneryExtra.Name="CityDetail"
 for _,sign in ipairs({-1,1}) do
  for i=-5,5 do
   local x=i*28
   local z=sign*270
   local h=24+((i+7)*13)%37
   local tower=part(sceneryExtra,"GlassTower",Vector3.new(19,h,17),CFrame.new(x,y+h/2,z),Color3.fromRGB(77,102,122),Enum.Material.Glass,false)
   for level=5,h-2,6 do
    part(sceneryExtra,"WindowBand",Vector3.new(18,.35,.2),CFrame.new(x,y+level,z-sign*8.6),Color3.fromRGB(177,207,220),Enum.Material.SmoothPlastic,false)
   end
  end
 end
 for _,p in ipairs(root:GetDescendants()) do
  if p:IsA("BasePart") then
   local cf=p.CFrame
   local z=cf.Position.Z
   local factor=4/3
   p.CFrame=CFrame.new(cf.Position.X,cf.Position.Y,z*factor)*cf.Rotation
   local axis=cf:VectorToObjectSpace(Vector3.zAxis)
   if math.abs(axis.Z)>.99 then p.Size=Vector3.new(p.Size.X,p.Size.Y,p.Size.Z*factor)
   elseif math.abs(axis.X)>.99 then p.Size=Vector3.new(p.Size.X*factor,p.Size.Y,p.Size.Z) end
  end
 end
 -- Night edition: replace repetitive crowd blocks and distant scenery.
 crowd:Destroy()
 local night=Instance.new("Folder",root) night.Name="NightArchitecture"
 local navy=Color3.fromRGB(22,32,49)
 local silver=Color3.fromRGB(165,178,191)
 local lime=Color3.fromRGB(191,235,90)
 for _,p in ipairs(stands:GetChildren()) do
  if p:IsA("BasePart") then
   if p.Name:find("Seats") or p.Name:find("SeatBack") then p.Color=navy:Lerp(silver,rng:NextNumber(0,.22)) end
  end
 end
 for _,sign in ipairs({-1,1}) do
  part(night,"UpperSideFacade",Vector3.new(1.2,15,342),CFrame.new(sign*137,y+17,0),navy,Enum.Material.Metal,false)
  part(night,"UpperEndFacade",Vector3.new(270,15,1.2),CFrame.new(0,y+17,sign*239),navy,Enum.Material.Metal,false)
  for z=-160,160,16 do
   part(night,"FacadeRib",Vector3.new(1.6,18,.45),CFrame.new(sign*136,y+16,z),silver,Enum.Material.Metal,false)
  end
  for x=-128,128,16 do
   part(night,"EndFacadeRib",Vector3.new(.45,18,1.6),CFrame.new(x,y+16,sign*238),silver,Enum.Material.Metal,false)
  end
  for _,z in ipairs({-196,196}) do
   local corner=part(night,"CornerRoof",Vector3.new(44,.8,68),CFrame.new(sign*115,y+23,z),navy,Enum.Material.Metal,false)
  end
  for z=-152,152,19 do
   local rail=part(night,"RoofLightHousing",Vector3.new(1.3,.7,9),CFrame.new(sign*106,y+21.8,z),dark,Enum.Material.Metal,false)
   part(night,"RoofLightLens",Vector3.new(1.1,.15,8.5),rail.CFrame*CFrame.new(0,-.4,0),white,Enum.Material.Neon,false)
   if math.abs(z)%38<1 then
    local light=Instance.new("SpotLight",rail) light.Face=Enum.NormalId.Bottom light.Angle=115 light.Range=60 light.Brightness=2 light.Color=Color3.fromRGB(222,235,255) light.Shadows=false
   end
  end
  for x=-80,80,20 do
   part(night,"EndRoofLight",Vector3.new(10,.25,1),CFrame.new(x,y+21.7,sign*201),white,Enum.Material.Neon,false)
  end
  -- Individual low-cost spectators, distributed in alternating rows.
  for row=2,8,2 do
   for z=-145,145,5 do
    if rng:NextNumber()<.78 then
     local x=sign*(105+row*3.5)
     local base=y+row*1.55+.55
     local body=part(night,"Spectator",Vector3.new(.65,.85,.85),CFrame.new(x,base+.42,z),palette[rng:NextInteger(1,#palette)],nil,false)
     body.CastShadow=false
     local head=part(night,"SpectatorHead",Vector3.new(.48,.48,.48),CFrame.new(x,base+1.08,z),Color3.fromRGB(166,131,105),nil,false)
     head.Shape=Enum.PartType.Ball head.CastShadow=false
    end
   end
  end
  for z=-144,144,16 do
   local board=part(night,"LEDPanel",Vector3.new(.24,2.6,15.6),CFrame.new(sign*87,y+1.3,z),navy,nil,false)
   surface(board,sign==1 and Enum.NormalId.Left or Enum.NormalId.Right, z%32==0 and "STRIKE ARENA" or "UNSCRIPTED FOOTBALL",lime)
  end
 end
 for _,p in ipairs(detail:GetChildren()) do
  if p.Name=="TouchlineBoard" then p:Destroy() end
 end
 for _,p in ipairs(field:GetChildren()) do
  if p.Name=="MownGrass" then p.Color=p.Color:Lerp(Color3.fromRGB(43,101,57),.35) end
 end
 Lighting.ClockTime=19.15
 Lighting.Brightness=2.8
 Lighting.ExposureCompensation=.15
 Lighting.Ambient=Color3.fromRGB(105,113,133)
 Lighting.OutdoorAmbient=Color3.fromRGB(112,124,145)
 Lighting.EnvironmentDiffuseScale=.65
 Lighting.EnvironmentSpecularScale=.8
 grade.Contrast=.09 grade.Saturation=-.035 grade.Brightness=.025
 local atmosphere=Lighting:FindFirstChild("STRIKE_NightAtmosphere") or Instance.new("Atmosphere")
 atmosphere.Name="STRIKE_NightAtmosphere" atmosphere.Density=.19 atmosphere.Offset=.1 atmosphere.Color=Color3.fromRGB(163,181,216) atmosphere.Decay=Color3.fromRGB(61,78,116) atmosphere.Glare=0 atmosphere.Haze=.45 atmosphere.Parent=Lighting
 local bloom=Lighting:FindFirstChild("STRIKE_NightBloom") or Instance.new("BloomEffect")
 bloom.Name="STRIKE_NightBloom" bloom.Intensity=.16 bloom.Size=20 bloom.Threshold=1.6 bloom.Parent=Lighting
 -- Continuous structural infill, using final world dimensions (no scaling pass).
 local structure=Instance.new("Folder",root) structure.Name="ContinuousStructure"
 local concrete=Color3.fromRGB(91,101,116)
 part(structure,"CityGround",Vector3.new(1100,4,1100),CFrame.new(0,y-4.1,0),Color3.fromRGB(55,65,72),Enum.Material.Concrete,true)
 part(structure,"StadiumPlinth",Vector3.new(290,2,500),CFrame.new(0,y-1.12,0),concrete,Enum.Material.Concrete,true)
 for _,sign in ipairs({-1,1}) do
  for row=1,8 do
   local h=row*1.55
   local x=105+row*3.5
   local z=(149+row*3.5)*4/3
   -- Full width structural tiers underneath all aisle gaps.
   part(structure,"SideTierCore",Vector3.new(3.5,h-.05,2*z),CFrame.new(sign*x,y+(h-.05)/2,0),concrete,Enum.Material.Concrete,true)
   part(structure,"EndTierCore",Vector3.new(2*x,h-.05,3.5*4/3),CFrame.new(0,y+(h-.05)/2,sign*z),concrete,Enum.Material.Concrete,true)
   for _,endSign in ipairs({-1,1}) do
    -- Corner terrace bridges from the end of the original side seats to the end stand.
    local startZ=164
    local length=z-startZ+2.33
    part(structure,"CornerSideTerrace",Vector3.new(3.5,h,length),CFrame.new(sign*x,y+h/2,endSign*(startZ+length/2)),concrete,Enum.Material.Concrete,true)
    part(structure,"CornerSideSeat",Vector3.new(1.6,.55,length-.2),CFrame.new(sign*(x+.45),y+h+.26,endSign*(startZ+length/2)),navy,nil,false)
    part(structure,"CornerEndTerrace",Vector3.new(x-86,h,4.65),CFrame.new(sign*(86+(x-86)/2),y+h/2,endSign*z),concrete,Enum.Material.Concrete,true)
    part(structure,"CornerEndSeat",Vector3.new(x-86-.2,.55,2.1),CFrame.new(sign*(86+(x-86)/2),y+h+.26,endSign*(z+.6)),navy,nil,false)
   end
  end
  -- Close the rear wall continuously and connect the roof around the bowl.
  part(structure,"SideRearWall",Vector3.new(1,24,480),CFrame.new(sign*138,y+12,0),navy,Enum.Material.Concrete,true)
  part(structure,"EndRearWall",Vector3.new(276,24,1),CFrame.new(0,y+12,sign*240),navy,Enum.Material.Concrete,true)
  for _,endSign in ipairs({-1,1}) do
   part(structure,"ConnectedCornerCanopy",Vector3.new(32,.8,82),CFrame.new(sign*120,y+23,endSign*209),navy,Enum.Material.Metal,false)
  end
 end
 for _,p in ipairs(night:GetChildren()) do
  if p.Name=="CornerRoof" then p:Destroy() end
 end
 Lighting.Ambient=Color3.fromRGB(145,151,165)
 Lighting.OutdoorAmbient=Color3.fromRGB(145,155,175)
 Lighting.ExposureCompensation=.25
 bloom.Intensity=.07 bloom.Threshold=2.5
 grade.Contrast=.035
 return root
end
return Stadium
