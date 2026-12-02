local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local gui=Instance.new("ScreenGui")
gui.Name="STRIKE_CareerCards" gui.ResetOnSpawn=false gui.DisplayOrder=155 gui.IgnoreGuiInset=true gui.Parent=player:WaitForChild("PlayerGui")
local holder=Instance.new("Frame",gui)
holder.BackgroundTransparency=1 holder.AnchorPoint=Vector2.new(0,1) holder.Position=UDim2.new(0,20,1,-20) holder.Size=UDim2.fromOffset(390,330)
local scale=Instance.new("UIScale",holder)
local tiers={
 {"BRONZE",0xB67B48,0x43291C},{"SILVER",0xD2DCE7,0x45576A},{"GOLD",0xF6D06A,0x745018},{"PLATINUM",0xA5EEE5,0x285C66},{"DIAMOND",0x8FCAFF,0x263B87},{"WORLD CHAMPION",0xF4CF7B,0x382451},{"TOP 100",0xA9EF68,0x213F28},{"TOP 50",0x62E9FF,0x163D69},{"TOP 25",0xCB9AFF,0x4B2375},{"TOP 10",0xFF8C8C,0x711C37},{"TOP 5",0xFFDA74,0x653715},{"TOP 3",0xFFF0C0,0x44365E}}
local function color(n) return Color3.fromRGB(bit32.rshift(n,16),bit32.band(bit32.rshift(n,8),255),bit32.band(n,255)) end
local function tier(d)
 local r=d.Rank or 0
 if r>0 then for i,n in ipairs({3,5,10,25,50,100}) do if r<=n then return 13-i end end end
 local o=d.OVR
 return o>=95 and 6 or o>=85 and 5 or o>=75 and 4 or o>=65 and 3 or o>=55 and 2 or 1
end
local function label(parent,value,x,y,w,h,size,c)
 local l=Instance.new("TextLabel",parent) l.BackgroundTransparency=1 l.Position=UDim2.fromScale(x,y) l.Size=UDim2.fromScale(w,h) l.Text=tostring(value) l.TextColor3=c l.Font=Enum.Font.GothamBold l.TextScaled=true
 local limit=Instance.new("UITextSizeConstraint",l) limit.MaxTextSize=size
 return l
end
local function card(d,assist)
 local i=tier(d) local t=tiers[i] local accent,base=color(t[2]),color(t[3])
 local f=Instance.new("Frame",holder) f.Size=UDim2.fromOffset(assist and 145 or 220,assist and 225 or 320) f.Position=UDim2.fromOffset(assist and 232 or 0,assist and 95 or 0) f.BackgroundColor3=base f.BorderSizePixel=0 f.ClipsDescendants=true
 local corner=Instance.new("UICorner",f) corner.CornerRadius=UDim.new(0,i>=6 and 18 or 9)
 local stroke=Instance.new("UIStroke",f) stroke.Color=accent stroke.Thickness=i>=7 and 3 or 2
 local grad=Instance.new("UIGradient",f) grad.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(110,110,135)) grad.Rotation=35
 for j=1,i+2 do local line=Instance.new("Frame",f) line.BackgroundColor3=accent line.BackgroundTransparency=.86 line.BorderSizePixel=0 line.Size=UDim2.fromScale(.025,1.5) line.Position=UDim2.fromScale(j/(i+3),-.25) line.Rotation=25+i*2 end
 label(f,assist and "ASSIST" or "GOAL SCORER",.06,.025,.88,.07,15,accent)
 label(f,d.OVR,.04,.12,.32,.18,40,accent)
 label(f,"OVR",.04,.29,.32,.055,12,accent)
 local portrait=Instance.new("ViewportFrame",f) portrait.BackgroundTransparency=1 portrait.Position=UDim2.fromScale(.34,.12) portrait.Size=UDim2.fromScale(.62,.43) portrait.Ambient=Color3.fromRGB(190,190,190) portrait.LightColor=Color3.new(1,1,1)
 local p=Players:GetPlayerByUserId(d.UserId)
 if p and p.Character then
 local char=p.Character local old=char.Archivable char.Archivable=true local clone=char:Clone() char.Archivable=old
 if clone then
 for _,v in ipairs(clone:GetDescendants()) do if v:IsA("LuaSourceContainer") or v:IsA("Humanoid") or v:IsA("BillboardGui") then v:Destroy() elseif v:IsA("BasePart") then v.Anchored=true v.LocalTransparencyModifier=0 end end
 clone.Parent=Instance.new("WorldModel",portrait) clone:PivotTo(CFrame.identity)
 local cf,sz=clone:GetBoundingBox() local cam=Instance.new("Camera",portrait) portrait.CurrentCamera=cam cam.FieldOfView=35 cam.CFrame=CFrame.lookAt(cf.Position+Vector3.new(0,sz.Y*.2,-sz.Y*1.5),cf.Position+Vector3.new(0,sz.Y*.18,0))
 end
 end
 label(f,d.Name,.05,.56,.9,.085,22,Color3.new(1,1,1))
 for j,k in ipairs({"Goals","Assists","Saves","Wins"}) do
 local x=.05+((j-1)%2)*.46 local y=.66+math.floor((j-1)/2)*.115
 label(f,k:upper(),x,y,.44,.045,11,accent) label(f,d[k] or 0,x,y+.045,.44,.065,22,Color3.new(1,1,1))
 end
 label(f,t[1],.03,.91,.94,.07,14,accent)
 local target=f.Position f.Position=target-UDim2.fromOffset(420,0)
 Tween:Create(f,TweenInfo.new(.45,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position=target}):Play()
end
local active
local function clear() active=nil for _,v in ipairs(holder:GetChildren()) do if v:IsA("Frame") then v:Destroy() end end end
RS:WaitForChild("STRIKE_Actions").OnClientEvent:Connect(function(kind,id,frames,scorer,sign,message,now,eligible,scorerCard,assistCard)
 if kind=="ReplayStart" then clear() active=id if scorerCard then card(scorerCard,false) end if assistCard then card(assistCard,true) end task.delay(6,function() if active==id then clear() end end)
 elseif kind=="ReplayEnd" and active==id then clear() end
end)
game:GetService("RunService").RenderStepped:Connect(function()
 local cam=workspace.CurrentCamera if cam then scale.Scale=math.min(.85,cam.ViewportSize.X/1050,cam.ViewportSize.Y/620) end
end)
