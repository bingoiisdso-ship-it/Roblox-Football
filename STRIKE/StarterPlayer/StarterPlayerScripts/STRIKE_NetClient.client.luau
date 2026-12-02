-- STRIKE | Client-side elastic net animation
-- Only active sheets are updated. No moving physical parts or replicated knot spam.
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local Net=require(RS:WaitForChild("STRIKE_NetGeometry"))
local remote=RS:WaitForChild("STRIKE_NetImpact")
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local floor=pitch:WaitForChild("Pitch")
local ball=pitch:WaitForChild("Football")
local goals=pitch:WaitForChild(Net.GroupName)
local ground=floor.Position.Y+floor.Size.Y/2
local sheets={}
local function register(model)
 local sign=model:GetAttribute("Sign")
 if sign~=1 and sign~=-1 then return end
 sheets[sign]={}
 for _,face in ipairs(Net.Faces(sign,ground)) do
  local folder=model:WaitForChild(face.Id,10)
  local anchor=folder and folder:WaitForChild("NetAnchor",10)
  if anchor then
   local knots={}
   for _,a in ipairs(anchor:GetChildren()) do
    if a:IsA("Attachment") then
     local rest=a:GetAttribute("Rest")
     local u,v,pin=a:GetAttribute("U"),a:GetAttribute("V"),a:GetAttribute("Pin")
     if typeof(rest)=="Vector3" and type(u)=="number" and type(v)=="number" and type(pin)=="number" and pin>0 then
      knots[#knots+1]={A=a,Rest=rest,U=u,V=v,Pin=pin,Displacement=0,Velocity=0}
     end
    end
   end
   sheets[sign][face.Id]={Face=face,Knots=knots,Waves={},Active=false}
  end
 end
end
for _,model in ipairs(goals:GetChildren()) do register(model) end
remote.OnClientEvent:Connect(function(sign,id,u,v,direction,strength,at)
 local sheet=sheets[sign] and sheets[sign][id]
 if not sheet then return end
 if #sheet.Waves>=4 then table.remove(sheet.Waves,1) end
 sheet.Waves[#sheet.Waves+1]={U=u,V=v,Direction=direction,Strength=strength,At=at}
 sheet.Active=true
end)
local accumulator=0
RunService.RenderStepped:Connect(function(dt)
 accumulator+=dt
 if accumulator<1/30 then return end
 local step=math.min(accumulator,.065)
 accumulator=0
 local now=workspace:GetServerTimeNow()
 for _,faces in pairs(sheets) do
  for _,sheet in pairs(faces) do
   if not sheet.Active then continue end
   local face=sheet.Face
   local active=false
   for i=#sheet.Waves,1,-1 do
    if now-sheet.Waves[i].At>1.55 then table.remove(sheet.Waves,i) end
   end
   local ballU,ballV,ballD=Net.Project(face,ball.Position)
   for _,k in ipairs(sheet.Knots) do
    local target=0
    for _,wave in ipairs(sheet.Waves) do
     local age=math.max(0,now-wave.At)
     local distance=math.sqrt((k.U-wave.U)^2+(k.V-wave.V)^2)
     local travel=distance/22
     local localAge=age-travel
     if localAge>0 then
      local pulse=math.sin(localAge*12)*math.exp(-localAge*5.1)
      local spread=math.exp(-distance*distance/26)
      target+=wave.Direction*wave.Strength*pulse*spread
     end
     -- Follow actual ball pressure while it is deforming this sheet.
     if age<.48 and Net.InBounds(face,ball.Position,.3) and not ball:GetAttribute("Possessed") then
      local depth=math.clamp(ball.Size.Y/2+wave.Direction*ballD,0,Net.MaxStretch)
      if math.abs(ballD)<=Net.MaxStretch then
       local falloff=math.exp(-((k.U-ballU)^2+(k.V-ballV)^2)/5.5)
       target+=wave.Direction*depth*falloff*.72
      end
     end
    end
    target=math.clamp(target,-Net.MaxStretch,Net.MaxStretch)*k.Pin
    -- Critically damped settling, including the tail after the ball leaves.
    k.Displacement+=(target-k.Displacement)*(1-math.exp(-18*step))
    if math.abs(k.Displacement)>.002 or #sheet.Waves>0 then active=true end
    if #sheet.Waves==0 and math.abs(k.Displacement)<=.002 then k.Displacement=0 end
    if k.A.Parent then k.A.Position=k.Rest+face.N*k.Displacement end
   end
   sheet.Active=active
  end
 end
end)
print("STRIKE | ELASTIC NET VISUALS ACTIVE")
