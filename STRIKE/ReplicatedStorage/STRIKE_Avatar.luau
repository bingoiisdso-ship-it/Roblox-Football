-- STRIKE | Athlete appearance
-- Cosmetic shells leave all original collision, joint lengths and IK geometry intact.
local Avatar={}
Avatar.Skins={Color3.fromRGB(235,196,160),Color3.fromRGB(201,151,111),Color3.fromRGB(163,111,77),Color3.fromRGB(105,70,52),Color3.fromRGB(76,50,38)}
Avatar.Boots={Color3.fromRGB(30,34,40),Color3.fromRGB(245,245,238),Color3.fromRGB(196,250,73),Color3.fromRGB(245,103,65),Color3.fromRGB(92,153,246)}
Avatar.Builds={"Slim","Classic","Athletic","Broad"}
Avatar.Default={Skin=2,Boot=1,Build=2,Number=10}
local scales={.88,1,1.07,1.15}
function Avatar.Validate(data)
 if type(data)~="table" then return nil end
 local result={}
 for key,max in pairs({Skin=#Avatar.Skins,Boot=#Avatar.Boots,Build=#Avatar.Builds,Number=99}) do
  local v=data[key]
  if typeof(v)~="number" or v~=v or v<1 or v>max or v%1~=0 then return nil end
  result[key]=v
 end
 return result
end
function Avatar.Read(player)
 local result={}
 for key,value in pairs(Avatar.Default) do result[key]=player:GetAttribute("STRIKE_Avatar"..key) or value end
 return Avatar.Validate(result) or table.clone(Avatar.Default)
end
function Avatar.Apply(character,data,teamColor)
 if not character or not Avatar.Validate(data) then return end
 teamColor=teamColor or Color3.fromRGB(42,93,225)
 local old=character:FindFirstChild("STRIKE_AvatarVisuals")
 if old then old:Destroy() end
 local folder=Instance.new("Folder")
 folder.Name="STRIKE_AvatarVisuals"
 folder.Parent=character
 for _,p in ipairs(character:GetChildren()) do
  if not p:IsA("BasePart") or p.Name=="HumanoidRootPart" then continue end
  if p.Name=="Head" then p.Color=Avatar.Skins[data.Skin] continue end
  local torso=p.Name=="UpperTorso" or p.Name=="LowerTorso"
  local jersey=torso or p.Name:find("UpperArm")
  local shorts=p.Name:find("UpperLeg")
  local boot=p.Name:find("Foot")
  local color=jersey and teamColor or shorts and Color3.fromRGB(31,35,44) or boot and Avatar.Boots[data.Boot] or Avatar.Skins[data.Skin]
  local base=p:GetAttribute("STRIKE_OriginalTransparency")
  if base==nil then base=p.Transparency p:SetAttribute("STRIKE_OriginalTransparency",base) end
  p.Color=color
  if base>=.95 then continue end
  local shell=Instance.new("Part")
  shell.Name=p.Name.."Visual"
  shell.Size=Vector3.new(p.Size.X*scales[data.Build],p.Size.Y,p.Size.Z*(torso and scales[data.Build] or 1))
  shell.CFrame=p.CFrame
  shell.Color=color
  shell.Material=Enum.Material.SmoothPlastic
  shell.Transparency=base
  shell.CanCollide=false shell.CanTouch=false shell.CanQuery=false shell.Massless=true
  shell.CastShadow=true
  shell.TopSurface=Enum.SurfaceType.Smooth shell.BottomSurface=Enum.SurfaceType.Smooth
  shell.Parent=folder
  local weld=Instance.new("WeldConstraint")
  weld.Part0=p weld.Part1=shell weld.Parent=shell
  p.Transparency=1
  if p.Name=="UpperTorso" then
   for _,face in ipairs({Enum.NormalId.Front,Enum.NormalId.Back}) do
    local sg=Instance.new("SurfaceGui")
    sg.Face=face sg.CanvasSize=Vector2.new(200,200) sg.LightInfluence=1 sg.Parent=shell
    local label=Instance.new("TextLabel")
    label.BackgroundTransparency=1 label.Size=UDim2.fromScale(1,.72) label.Position=UDim2.fromScale(0,.15)
    label.Text=tostring(data.Number) label.TextScaled=true label.Font=Enum.Font.GothamBold
    label.TextColor3=Color3.fromRGB(245,245,245) label.Parent=sg
   end
  end
 end
end
return Avatar
