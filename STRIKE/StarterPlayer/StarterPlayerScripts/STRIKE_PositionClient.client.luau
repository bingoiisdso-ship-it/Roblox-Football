-- STRIKE | Clubhouse UI V2
-- Main menu, team formation, athlete preview, style selection and match controls.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local CAS=game:GetService("ContextActionService")
local RunService=game:GetService("RunService")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("STRIKE_Actions")
local Avatar=require(RS:WaitForChild("STRIKE_Avatar"))
local pg=player:WaitForChild("PlayerGui")
local old=pg:FindFirstChild("STRIKE_PositionSelection")
if old then old:Destroy() end
local gui=Instance.new("ScreenGui")
gui.Name="STRIKE_PositionSelection" gui.IgnoreGuiInset=true gui.ScreenInsets=Enum.ScreenInsets.None gui.ResetOnSpawn=false gui.DisplayOrder=110 gui.Parent=pg
local C={BG=Color3.fromRGB(9,15,28),Panel=Color3.fromRGB(18,29,47),Tile=Color3.fromRGB(31,45,66),Text=Color3.fromRGB(240,246,243),Muted=Color3.fromRGB(151,172,177),Accent=Color3.fromRGB(193,243,87)}
local function corner(p,r) local a=Instance.new("UICorner",p) a.CornerRadius=UDim.new(0,r or 8) end
local function frame(p,x,y,w,h,color)
 local a=Instance.new("Frame",p) a.Position=UDim2.fromOffset(x,y) a.Size=UDim2.fromOffset(w,h) a.BackgroundColor3=color or C.Panel a.BorderSizePixel=0 return a
end
local function text(p,value,x,y,w,h,size,color,bold)
 local a=Instance.new("TextLabel",p) a.Position=UDim2.fromOffset(x,y) a.Size=UDim2.fromOffset(w,h) a.BackgroundTransparency=1
 a.Text=value a.TextSize=size a.TextColor3=color or C.Text a.Font=bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
 a.TextXAlignment=Enum.TextXAlignment.Left a.TextWrapped=true return a
end
local function button(p,value,x,y,w,h,callback,accent)
 local a=Instance.new("TextButton",p) a.Position=UDim2.fromOffset(x,y) a.Size=UDim2.fromOffset(w,h) a.BackgroundColor3=accent and C.Accent or C.Tile
 a.TextColor3=accent and C.BG or C.Text a.Text=value a.Font=Enum.Font.GothamBold a.TextSize=16 a.TextWrapped=true a.BorderSizePixel=0 corner(a,8)
 a.AutoButtonColor=false
 local normal=a.BackgroundColor3
 a.MouseEnter:Connect(function() Tween:Create(a,TweenInfo.new(.14),{BackgroundColor3=a.BackgroundColor3:Lerp(Color3.new(1,1,1),.13)}):Play() end)
 a.MouseLeave:Connect(function() Tween:Create(a,TweenInfo.new(.14),{BackgroundColor3=normal}):Play() end)
 a.Activated:Connect(callback)
 return a
end
local shade=Instance.new("Frame",gui) shade.Size=UDim2.fromScale(1,1) shade.BackgroundColor3=C.BG shade.BackgroundTransparency=0 shade.BorderSizePixel=0
local backdrop=Instance.new("UIGradient",shade) backdrop.Color=ColorSequence.new(Color3.fromRGB(255,255,255),Color3.fromRGB(85,110,160)) backdrop.Rotation=25
local base=frame(shade,0,0,920,520,C.BG)
base.AnchorPoint=Vector2.new(.5,.5) base.Position=UDim2.new(.5,0,.5,20) corner(base,4)
local scale=Instance.new("UIScale",base)
local stroke=Instance.new("UIStroke",base) stroke.Color=Color3.fromRGB(51,70,77) stroke.Thickness=1
local sidebar=frame(base,0,0,216,520,C.Panel) corner(sidebar,4)
text(sidebar,"STRIKE",22,20,180,48,39,C.Accent,true)
text(sidebar,"UNSCRIPTED FOOTBALL",23,69,180,20,11,C.Muted,true)
local content=frame(base,230,14,676,492,C.BG)
content.BackgroundTransparency=1
local header=text(content,"",12,0,630,42,28,C.Text,true)
local sub=text(content,"",12,42,640,30,13,C.Muted,false)
local page=frame(content,0,84,676,404,C.BG) page.BackgroundTransparency=1
local stats=text(sidebar,"",22,423,174,75,13,C.Muted,true)
local menuButton=button(gui,"MENU",0,0,90,34,function() end)
menuButton.AnchorPoint=Vector2.new(1,0) menuButton.Position=UDim2.new(1,-14,0,62) menuButton.Visible=false
local opened=true
local current="Home"
local data=Avatar.Read(player)
local preview,viewport
local status,positionButtons
local controls
local function getControls()
 if controls then return controls end
 local pm=player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
 if pm then
  local ok,result=pcall(require,pm)
  if ok and result and result.GetControls then controls=result:GetControls() end
 end
 return controls
end
local function menuState(value)
 opened=value
 player:SetAttribute("STRIKE_MenuOpen",value)
 local replay=player:GetAttribute("STRIKE_ReplayActive")==true
 shade.Visible=value and not replay
 menuButton.Visible=not value and not replay
 local c=getControls()
 if c then if value then c:Disable() else c:Enable() end end
 if value then UIS.MouseBehavior=Enum.MouseBehavior.Default UIS.MouseIconEnabled=true end
end
local function selected() return (player:GetAttribute("STRIKE_Position") or "")~="" end
local function close() if selected() then menuState(false) end end
local function previewAthlete()
 if not viewport or not viewport.Parent then return end
 if preview then preview:Destroy() preview=nil end
 local char=player.Character
 if not char then return end
 local before=char.Archivable char.Archivable=true
 local clone=char:Clone()
 char.Archivable=before
 if not clone then return end
 for _,o in ipairs(clone:GetDescendants()) do
  if o:IsA("LuaSourceContainer") or o:IsA("Humanoid") or o:IsA("Animator") or o:IsA("AlignOrientation") or o:IsA("LinearVelocity") or o:IsA("BillboardGui") then o:Destroy() end
 end
 local team=player.Team and player.Team.Name=="Red" and Color3.fromRGB(213,54,61) or Color3.fromRGB(42,93,225)
 if player:GetAttribute("STRIKE_Role")=="Goalkeeper" then team=Color3.fromRGB(224,174,55) end
 Avatar.Apply(clone,data,team)
 for _,p in ipairs(clone:GetDescendants()) do
  if p:IsA("BasePart") then p.Anchored=true p.CanCollide=false end
 end
 local world=viewport:FindFirstChildOfClass("WorldModel")
 clone.Parent=world
 clone:PivotTo(CFrame.new(0,0,0))
 local cf,sz=clone:GetBoundingBox()
 local camera=viewport.CurrentCamera
 camera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(0,.1,-math.max(sz.Y*1.85,9)),cf.Position)
 preview=clone
end
local function clear()
 if preview then preview:Destroy() preview=nil end
 viewport=nil status=nil positionButtons=nil
 for _,child in ipairs(page:GetChildren()) do child:Destroy() end
end
local show
local function home()
 header.Text="SEASON 01  /  MATCH DAY" sub.Text="STRIKE  •  UNSCRIPTED FOOTBALL"
 local hero=frame(page,12,4,652,286,C.Panel) corner(hero,5) hero.ClipsDescendants=true
 local gradient=Instance.new("UIGradient",hero) gradient.Color=ColorSequence.new(Color3.fromRGB(30,45,67),Color3.fromRGB(105,140,190)) gradient.Rotation=18
 local stripe=frame(hero,400,-65,6,420,C.Accent) stripe.Rotation=-17
 local stripe2=frame(hero,415,-65,2,420,C.Accent) stripe2.Rotation=-17
 viewport=Instance.new("ViewportFrame",hero)
 viewport.Position=UDim2.fromOffset(350,0) viewport.Size=UDim2.fromOffset(302,286)
 viewport.BackgroundTransparency=1 viewport.Ambient=Color3.fromRGB(175,190,215) viewport.LightColor=Color3.fromRGB(255,245,230)
 viewport.LightDirection=Vector3.new(-1,-.7,-1)
 Instance.new("WorldModel",viewport) viewport.CurrentCamera=Instance.new("Camera",viewport)
 viewport.CurrentCamera.FieldOfView=38
 text(hero,"LIVE FOOTBALL",20,15,300,24,12,C.Accent,true)
 local headline=text(hero,"OWN THE\nPITCH.",20,40,335,108,47,C.Text,true)
 headline.Font=Enum.Font.GothamBlack
 text(hero,"Real physics. Real competition.\nEvery touch matters.",22,151,310,48,15,C.Muted,false)
 button(hero,selected() and "RESUME MATCH  >" or "PLAY MATCH  >",22,220,294,48,function() if selected() then close() else show("Positions") end end,true)
 previewAthlete()
 for i,item in ipairs({{"MY ATHLETE","Edit your kit","Athlete"},{"PLAYING STYLES","Find your edge","Styles"},{"CONTROLS","Master the game","Controls"}}) do
  local tile=frame(page,12+(i-1)*220,302,212,87,C.Panel) corner(tile,5)
  text(tile,item[1],12,6,188,24,15,C.Text,true)
  text(tile,item[2],12,30,188,19,12,C.Muted,false)
  button(tile,"OPEN  >",12,53,188,28,function() show(item[3]) end)
 end
end
local function athlete()
 header.Text="ATHLETE LAB" sub.Text="Customize appearance without changing your hitbox or animation rig."
 viewport=Instance.new("ViewportFrame",page)
 viewport.Position=UDim2.fromOffset(12,5) viewport.Size=UDim2.fromOffset(282,378)
 viewport.BackgroundColor3=C.Panel viewport.BorderSizePixel=0 viewport.Ambient=Color3.fromRGB(180,187,190) viewport.LightColor=Color3.new(1,1,1)
 corner(viewport,12)
 local world=Instance.new("WorldModel",viewport) local camera=Instance.new("Camera",viewport) viewport.CurrentCamera=camera
 local values={}
 local function refresh()
  values.Build.Text=Avatar.Builds[data.Build]
  values.Skin.Text="TONE "..data.Skin values.Skin.BackgroundColor3=Avatar.Skins[data.Skin] values.Skin.BackgroundTransparency=.25
  values.Boot.Text="COLOUR "..data.Boot values.Boot.BackgroundColor3=Avatar.Boots[data.Boot] values.Boot.BackgroundTransparency=.25
  values.Number.Text=string.format("%02d",data.Number)
  values.Hair.Text=Avatar.Hairs[data.Hair]
  previewAthlete()
 end
 for i,entry in ipairs({{"Build","BODY BUILD",#Avatar.Builds},{"Skin","SKIN TONE",#Avatar.Skins},{"Boot","BOOTS",#Avatar.Boots},{"Number","SHIRT NUMBER",99},{"Hair","HAIRSTYLE",#Avatar.Hairs}}) do
  local key,name,max=table.unpack(entry)
  local y=5+(i-1)*61
  text(page,name,310,y,344,22,12,C.Muted,true)
  button(page,"−",310,y+20,48,36,function() data[key]=(data[key]-2)%max+1 refresh() end)
  local v=frame(page,364,y+20,242,36,C.Tile) corner(v,7)
  local label=text(v,"",6,0,230,36,17,C.Text,true) label.TextXAlignment=Enum.TextXAlignment.Center
  values[key]=label
  button(page,"+",612,y+20,48,36,function() data[key]=data[key]%max+1 refresh() end)
 end
 status=text(page,"",310,363,350,22,12,C.Muted,false)
 button(page,"APPLY ATHLETE",310,318,350,42,function() remote:FireServer("Avatar",table.clone(data)) status.Text="Applying changes..." end,true)
 refresh()
end
local styleList={
 {"Balanced","Reliable all-round performance."},
 {"Finesse Expert","Stronger curled shots and 12% faster charging."},
 {"Power Shot","Extra shot velocity; 8% longer charge."},
 {"Jester / Skiller","Quick touches, stronger shielding, faster skill recovery."},
 {"The Wall","Longer tackle reach and quicker recovery."},
 {"Aerial Ace","Greater header reach, power and recovery."},
 {"Sweeper Keeper","Extended save reach, stronger catches and quicker collection."}
}
local function styles()
 header.Text="PLAY STYLE" sub.Text="Choose one specialty. All styles are available; no paid advantages."
 local currentStyle=player:GetAttribute("STRIKE_Style") or "Balanced"
 for i,item in ipairs(styleList) do
  local x=12+((i-1)%2)*330 local y=5+math.floor((i-1)/2)*97
  local tile=frame(page,x,y,320,88,C.Panel) corner(tile,9)
  text(tile,item[1],12,7,294,22,16,C.Text,true)
  text(tile,item[2],12,30,205,50,12,C.Muted,false)
  local allowed=not selected() or (player:GetAttribute("STRIKE_Role")=="Goalkeeper" and (item[1]=="Balanced" or item[1]=="Sweeper Keeper")) or (player:GetAttribute("STRIKE_Role")~="Goalkeeper" and item[1]~="Sweeper Keeper")
  local b=button(tile,currentStyle==item[1] and "ACTIVE" or allowed and "SELECT" or "ROLE",222,42,88,34,function() if allowed then remote:FireServer("SelectStyle",item[1]) end end,currentStyle==item[1])
  if not allowed then b.Active=false b.TextColor3=C.Muted end
 end
end
local function positions()
 header.Text="SELECT POSITION" sub.Text="Your team: "..(player.Team and player.Team.Name:upper() or "ASSIGNING").."  /  One player per position."
 local pitch=frame(page,12,5,652,378,Color3.fromRGB(30,78,57)) corner(pitch,12)
 local box=frame(pitch,22,20,608,338,Color3.fromRGB(47,99,72))
 local edge=Instance.new("UIStroke",box) edge.Color=Color3.fromRGB(151,198,166) edge.Thickness=1
 local line=frame(box,0,168,608,1,edge.Color)
 local circle=frame(box,264,129,80,80,box.BackgroundColor3) circle.BackgroundTransparency=1 corner(circle,40)
 local cs=Instance.new("UIStroke",circle) cs.Color=edge.Color cs.Thickness=1
 positionButtons={}
 for _,v in ipairs({{"ST",304,42},{"LW",115,92},{"RW",493,92},{"CM",304,157},{"LB",115,238},{"CB",304,238},{"RB",493,238},{"GK",304,298}}) do
  local name=v[1]
  local b=button(box,name,v[2]-56,v[3]-20,112,40,function() remote:FireServer("Position",name) end)
  positionButtons[name]=b
 end
end
local function help()
 header.Text="MATCH CONTROLS" sub.Text="Keyboard, controller and touch controls are supported."
 local entries={{"MOVEMENT","WASD / left joystick · Shift to sprint"},{"AIM","Mouse / right-side drag · Alt toggles cursor · Scroll zoom"},{"SHOOT","Hold LMB / Shoot, release to strike · Q/E for curl"},{"OUTFIELD","F tackle · R header · Z + WASD / C / X / V for tricks"},{"GOALKEEPER","Q/E middle · Space + Q/E high · Z/C low"},{"COLLECT / CLEAR","G collect or assisted save · Hold LMB to drop-kick"},{"TOUCH / GAMEPAD","Tap TRICKS for instant moves · B + stick or D-pad"}}
 for i,v in ipairs(entries) do
  local y=5+(i-1)*53
  local tile=frame(page,12,y,652,46,C.Panel) corner(tile,7)
  text(tile,v[1],12,0,170,46,12,C.Accent,true)
  text(tile,v[2],184,0,456,46,14,C.Text,false)
 end
end
local function comingSoon(name)
 header.Text=name:upper() sub.Text="IN DEVELOPMENT"
 local tile=frame(page,12,5,652,230,C.Panel) corner(tile,5)
 text(tile,"COMING SOON",24,30,600,60,34,C.Accent,true)
 text(tile,"This feature will be available in a future update.",24,105,600,50,18,C.Text,false)
 button(tile,"RETURN HOME",24,170,220,40,function() show("Home") end,true)
end
local nav={}
show=function(name)
 current=name clear()
 page.Position=UDim2.fromOffset(14,84)
 Tween:Create(page,TweenInfo.new(.24,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Position=UDim2.fromOffset(0,84)}):Play()
 for key,b in pairs(nav) do b.BackgroundColor3=key==name and C.Accent or C.Tile b.TextColor3=key==name and C.BG or C.Text end
 if name=="Home" then home() elseif name=="Athlete" then athlete() elseif name=="Styles" then styles() elseif name=="Positions" then positions() elseif name=="Training" or name=="Settings" then comingSoon(name) else help() end
end
for i,name in ipairs({"Home","Athlete","Styles","Controls","Training","Settings"}) do
 nav[name]=button(sidebar,name:upper(),15,105+(i-1)*38,186,32,function() show(name) end)
end
button(sidebar,"BACK TO MATCH",15,340,186,42,function() if selected() then close() else show("Positions") end end,true)
menuButton.Activated:Connect(function() menuState(true) show("Home") end)
CAS:BindActionAtPriority("STRIKE_MenuToggle",function(_,state)
 if state==Enum.UserInputState.Begin and not UIS:GetFocusedTextBox() then if opened then close() else menuState(true) show("Home") end end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+50,Enum.KeyCode.M)
player:GetAttributeChangedSignal("STRIKE_Position"):Connect(function() if selected() then menuState(false) end end)
player:GetAttributeChangedSignal("STRIKE_Style"):Connect(function() if opened and current=="Styles" then show("Styles") end end)
for key in pairs(Avatar.Default) do player:GetAttributeChangedSignal("STRIKE_Avatar"..key):Connect(function() if status then status.Text="Appearance saved for this session." end end) end
player.CharacterAdded:Connect(function() if opened and (current=="Athlete" or current=="Home") then task.delay(.3,previewAthlete) end menuState(opened or not selected()) end)
local function refresh()
 local cam=workspace.CurrentCamera
 if cam then scale.Scale=math.min(1,cam.ViewportSize.X/950,(cam.ViewportSize.Y-80)/550) end
 local ls=player:FindFirstChild("leaderstats")
 local xp=ls and ls:FindFirstChild("XP")
 local wins=ls and ls:FindFirstChild("Wins")
 stats.Text=string.format("LEVEL %02d  /  %d XP\n%d WINS\n%s",1+math.floor((xp and xp.Value or 0)/100),xp and xp.Value or 0,wins and wins.Value or 0,player:GetAttribute("STRIKE_Style") or "Balanced")
 if positionButtons then
  for name,b in pairs(positionButtons) do
   local taken=false
   for _,p in ipairs(Players:GetPlayers()) do if p~=player and p.Team==player.Team and p:GetAttribute("STRIKE_Position")==name then taken=true break end end
   b.Text=taken and name.." · TAKEN" or name b.Active=not taken b.BackgroundColor3=taken and C.Tile or C.Accent b.TextColor3=taken and C.Muted or C.BG
  end
 end
end
task.spawn(function() while gui.Parent do refresh() task.wait(.2) end end)
RunService.RenderStepped:Connect(function(dt) if opened and preview and preview.Parent then preview:PivotTo(preview:GetPivot()*CFrame.Angles(0,dt*.4,0)) end end)
player:GetAttributeChangedSignal("STRIKE_ReplayActive"):Connect(function()
 if player:GetAttribute("STRIKE_ReplayActive") then shade.Visible=false menuButton.Visible=false
 else shade.Visible=opened menuButton.Visible=not opened end
end)
show("Home")
menuState(true)
print("STRIKE | CINEMATIC MENU V1 ACTIVE")
