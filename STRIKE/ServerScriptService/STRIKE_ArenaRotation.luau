-- STRIKE | Arena rotation and isolated lobby
local Lighting=game:GetService("Lighting")
local Collection=game:GetService("CollectionService")
local R={}
local rng=Random.new()
local packs={
 {Name="METROPOLITAN NIGHT",Time=19.3,Ambient=Color3.fromRGB(140,150,173),Outdoor=Color3.fromRGB(130,143,170),Tint=Color3.fromRGB(223,235,255),Seat=Color3.fromRGB(32,55,88),Trim=Color3.fromRGB(115,178,255),Sky=Color3.fromRGB(156,177,218),Density=.19,Exposure=.2,Mode="City"},
 {Name="SUNSET CLASSIC",Time=17.4,Ambient=Color3.fromRGB(153,133,114),Outdoor=Color3.fromRGB(186,159,135),Tint=Color3.fromRGB(255,233,211),Seat=Color3.fromRGB(110,43,35),Trim=Color3.fromRGB(255,184,91),Sky=Color3.fromRGB(236,188,144),Density=.22,Exposure=.08,Mode="Palms"},
 {Name="ALPINE ARENA",Time=13.1,Ambient=Color3.fromRGB(151,170,183),Outdoor=Color3.fromRGB(172,188,204),Tint=Color3.fromRGB(234,248,255),Seat=Color3.fromRGB(28,83,80),Trim=Color3.fromRGB(133,234,214),Sky=Color3.fromRGB(198,222,239),Density=.14,Exposure=.02,Mode="Mountains"},
 {Name="COASTAL STADIUM",Time=10.2,Ambient=Color3.fromRGB(146,164,177),Outdoor=Color3.fromRGB(177,195,205),Tint=Color3.fromRGB(239,251,255),Seat=Color3.fromRGB(24,89,120),Trim=Color3.fromRGB(104,220,245),Sky=Color3.fromRGB(167,210,235),Density=.12,Exposure=.08,Mode="Coast"},
 {Name="STORM LIGHTS",Time=18.2,Ambient=Color3.fromRGB(113,126,146),Outdoor=Color3.fromRGB(115,133,160),Tint=Color3.fromRGB(207,225,255),Seat=Color3.fromRGB(58,46,91),Trim=Color3.fromRGB(180,153,255),Sky=Color3.fromRGB(121,139,172),Density=.31,Exposure=.24,Mode="Storm"}
}
local previous=0
local function part(parent,name,size,cf,c,mat,solid)
 local p=Instance.new("Part") p.Name=name p.Size=size p.CFrame=cf p.Color=c p.Material=mat or Enum.Material.SmoothPlastic p.Anchored=true p.CanCollide=solid==true p.CanTouch=false p.CanQuery=solid==true p.CastShadow=solid==true p.Parent=parent
 if not solid then Collection:AddTag(p,"STRIKE_CameraIgnore") end
 return p
end
function R.BuildLobby(pitch,y)
 local old=workspace:FindFirstChild("STRIKE_LobbySquare")
 if old then old:Destroy() end
 local m=Instance.new("Model") m.Name="STRIKE_LobbySquare"
 m.ModelStreamingMode=Enum.ModelStreamingMode.Persistent
 local center=Vector3.new(340,y,0)
 local navy=Color3.fromRGB(18,29,44) local lime=Color3.fromRGB(193,243,87)
 part(m,"Foundation",Vector3.new(68,4,68),CFrame.new(center-Vector3.new(0,2,0)),navy,Enum.Material.Concrete,true)
 for _,sign in ipairs({-1,1}) do
  part(m,"Wall",Vector3.new(1,9,68),CFrame.new(center+Vector3.new(sign*33.5,4.5,0)),navy,nil,true)
  part(m,"Wall",Vector3.new(68,9,1),CFrame.new(center+Vector3.new(0,4.5,sign*33.5)),navy,nil,true)
  part(m,"LED",Vector3.new(.15,.15,65),CFrame.new(center+Vector3.new(sign*32.8,1.5,0)),lime,Enum.Material.Neon,false)
  part(m,"LED",Vector3.new(65,.15,.15),CFrame.new(center+Vector3.new(0,1.5,sign*32.8)),lime,Enum.Material.Neon,false)
 end
 for x=-2,2 do for z=-2,2 do
  part(m,"SpawnMark",Vector3.new(6,.04,6),CFrame.new(center+Vector3.new(x*11,.025,z*11)),Color3.fromRGB(35,51,69),nil,false)
 end end
 local spawn=Instance.new("SpawnLocation") spawn.Name="LobbySpawn" spawn.Size=Vector3.new(6,.3,6) spawn.Position=center+Vector3.new(0,.16,0) spawn.Anchored=true spawn.Neutral=true spawn.Duration=0 spawn.Transparency=1 spawn.CanCollide=false spawn.CanTouch=false spawn.Parent=m
 m.Parent=workspace
 return center,spawn
end
function R.Rotate(pitch,match)
 local stadium=pitch:FindFirstChild("STRIKE_Stadium")
 if not stadium then warn("STRIKE scenery: stadium missing") return end
 local floor=pitch:FindFirstChild("Pitch") if not floor then return end
 local y=floor.Position.Y+floor.Size.Y/2
 local n=rng:NextInteger(1,#packs) while n==previous do n=rng:NextInteger(1,#packs) end
 local p=packs[n]
 local scene=Instance.new("Model") scene.Name="STRIKE_SceneryPack"
 local function deco(name,size,pos,c,mat) return part(scene,name,size,CFrame.new(pos),c,mat,false) end
 -- Exterior scenery stays outside the arena and never participates in gameplay physics.
 if p.Mode=="Mountains" then
  for i=1,14 do
   local a=i*math.pi*2/14 local h=rng:NextInteger(85,180)
   local pos=Vector3.new(math.cos(a)*490,y+h/2-2,math.sin(a)*490)
   local mountain=deco("AlpineRidge",Vector3.new(100,h,100),pos,Color3.fromRGB(91,113,133),Enum.Material.Slate)
   mountain.Shape=Enum.PartType.Ball
   local snow=deco("SnowCap",Vector3.new(63,h*.25,63),pos+Vector3.new(0,h*.33,0),Color3.fromRGB(231,239,245),Enum.Material.Snow) snow.Shape=Enum.PartType.Ball
  end
 elseif p.Mode=="Palms" or p.Mode=="Coast" then
  for _,sign in ipairs({-1,1}) do for z=-270,270,54 do
   local x=sign*185
   deco("PalmTrunk",Vector3.new(1.4,15,1.4),Vector3.new(x,y+7.5,z),Color3.fromRGB(119,91,62),Enum.Material.Wood)
   for i=1,6 do local a=i*math.pi/3 local leaf=part(scene,"PalmFrond",Vector3.new(2,.45,9),CFrame.new(x+math.sin(a)*3,y+15,z+math.cos(a)*3)*CFrame.Angles(.22,a,0),Color3.fromRGB(47,120,77),Enum.Material.Grass,false) end
  end end
  if p.Mode=="Coast" then deco("Sea",Vector3.new(220,.4,650),Vector3.new(-440,y-1.7,0),Color3.fromRGB(46,126,160),Enum.Material.Glass) end
 else
  for _,sign in ipairs({-1,1}) do for i=1,9 do
   local h=rng:NextInteger(30,100)
   local x=sign*(215+(i%3)*30) local z=-315+(i-1)*76
   deco("SkylineTower",Vector3.new(24,h,28),Vector3.new(x,y+h/2-2,z),Color3.fromRGB(45,59,77),Enum.Material.Concrete)
   for level=1,math.floor(h/8)-1 do
    deco("WindowStrip",Vector3.new(.16,1.4,23),Vector3.new(x-sign*12.08,y+level*8,z),p.Trim,Enum.Material.Neon)
   end
  end end
 end
 local old=pitch:FindFirstChild(scene.Name)
 scene.Parent=pitch if old then old:Destroy() end
 for _,v in ipairs(stadium:GetDescendants()) do
  if v:IsA("BasePart") then
   if v.Name=="DistantBuilding" or v.Name=="GlassTower" or v.Name=="WindowBand" then
    if v:GetAttribute("STRIKE_OriginalTransparency")==nil then v:SetAttribute("STRIKE_OriginalTransparency",v.Transparency) end
    v.Transparency=(p.Mode=="City" or p.Mode=="Storm") and v:GetAttribute("STRIKE_OriginalTransparency") or 1
   elseif v.Name:find("Seat",1,true) then v.Color=p.Seat
   elseif v.Name=="UpperSideFacade" or v.Name=="UpperEndFacade" or v.Name=="SideRearWall" or v.Name=="EndRearWall" then v.Color=p.Seat:Lerp(Color3.fromRGB(12,17,25),.4)
   elseif v.Name=="FacadeRib" or v.Name=="EndFacadeRib" then v.Color=p.Trim
   end
  elseif v:IsA("SpotLight") then v.Brightness=p.Time>=18 and 2 or .6 v.Color=p.Tint end
 end
 Lighting.ClockTime=p.Time Lighting.Ambient=p.Ambient Lighting.OutdoorAmbient=p.Outdoor Lighting.ExposureCompensation=p.Exposure
 local at=Lighting:FindFirstChild("STRIKE_NightAtmosphere")
 if at and at:IsA("Atmosphere") then at.Color=p.Sky at.Density=p.Density end
 local grade=Lighting:FindFirstChild("STRIKE_StadiumGrade")
 if grade and grade:IsA("ColorCorrectionEffect") then grade.TintColor=p.Tint grade.Contrast=.035 end
 previous=n
 match:SetAttribute("SceneryName",p.Name)
 match:SetAttribute("SceneryRevision",(match:GetAttribute("SceneryRevision") or 0)+1)
end
return R
