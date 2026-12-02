-- STRIKE Presentation V1
local Players=game:GetService("Players")
local Tween=game:GetService("TweenService")
local Run=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local pg=Players.LocalPlayer:WaitForChild("PlayerGui")
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local match=RS:WaitForChild("STRIKE_Match")
local lime=Color3.fromRGB(193,243,87)
local navy=Color3.fromRGB(12,21,36)
local white=Color3.fromRGB(245,249,255)
local ads={{"STRIKE ARENA",lime,navy},{"UNSCRIPTED FOOTBALL",white,Color3.fromRGB(24,45,78)},{"OWN THE PITCH",navy,lime},{"EVERY TOUCH MATTERS",white,Color3.fromRGB(35,52,70)}}
local boards={}
local function board(p)
 if not p:IsA("BasePart") or p.Name~="LEDPanel" or boards[p] then return end
 local sg=p:FindFirstChildOfClass("SurfaceGui") if not sg then return end
 sg.CanvasSize=Vector2.new(1560,260) sg.LightInfluence=0 sg.AlwaysOnTop=false
 for _,v in ipairs(sg:GetChildren()) do v:Destroy() end
 local bg=Instance.new("Frame",sg) bg.Size=UDim2.fromScale(1,1) bg.BorderSizePixel=0 bg.ClipsDescendants=true
 local label=Instance.new("TextLabel",bg) label.Size=UDim2.fromScale(.94,.82) label.Position=UDim2.fromScale(.03,.09) label.BackgroundTransparency=1 label.Font=Enum.Font.GothamBlack label.TextScaled=true
 local bar=Instance.new("Frame",bg) bar.BorderSizePixel=0 bar.Size=UDim2.fromScale(.12,.035) bar.Position=UDim2.fromScale(0,.94)
 local line=Instance.new("Frame",bg) line.BorderSizePixel=0 line.Size=UDim2.fromScale(1,.025) line.Position=UDim2.fromScale(0,.02)
 boards[p]={bg=bg,label=label,bar=bar,line=line,index=0}
end
for _,p in ipairs(pitch:GetDescendants()) do board(p) end
pitch.DescendantAdded:Connect(function(p) if p:IsA("SurfaceGui") then task.defer(board,p.Parent) elseif p:IsA("BasePart") then task.defer(board,p) end end)
local function tween(o,d,props) return Tween:Create(o,TweenInfo.new(d,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),props) end
local roots={STRIKE_PositionSelection=true,STRIKE_CompetitiveUI=true,STRIKE_AimingUI=true,STRIKE_ControlHelp=true,STRIKE_Broadcast=true,STRIKE_CareerCards=true,STRIKE_FloatingPower=true}
local seen=setmetatable({},{__mode="k"})
local function pulse(o)
 if not o.Parent then return end
 local sc=o:FindFirstChild("STRIKE_Pulse")
 if not sc then sc=Instance.new("UIScale",o) sc.Name="STRIKE_Pulse" end
 sc.Scale=1.09 tween(sc,.28,{Scale=1}):Play()
end
local function decorate(o)
 if seen[o] then return end seen[o]=true
 if o:IsA("GuiButton") then
  local sc=Instance.new("UIScale",o) sc.Name="STRIKE_Feedback"
  o.MouseEnter:Connect(function() tween(sc,.15,{Scale=1.025}):Play() end)
  o.MouseLeave:Connect(function() tween(sc,.18,{Scale=1}):Play() end)
  o.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then tween(sc,.09,{Scale=.96}):Play() end end)
  o.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.Touch or i.UserInputType==Enum.UserInputType.MouseButton1 then tween(sc,.2,{Scale=1}):Play() end end)
  o.Activated:Connect(function() tween(sc,.2,{Scale=1}):Play() end)
 elseif o:IsA("TextLabel") and (o.Name=="BlueScore" or o.Name=="RedScore" or o.Name=="Announcement") then
  o:GetPropertyChangedSignal("Text"):Connect(function() pulse(o) end)
 end
end
local function attach(g)
 if not roots[g.Name] or seen[g] then return end seen[g]=true
 for _,o in ipairs(g:GetDescendants()) do decorate(o) end
 g.DescendantAdded:Connect(decorate)
end
for _,g in ipairs(pg:GetChildren()) do attach(g) end
pg.ChildAdded:Connect(attach)
local elapsed=0
Run.Heartbeat:Connect(function(dt)
 elapsed+=dt if elapsed<.05 then return end elapsed=0
 local time=workspace:GetServerTimeNow()
 local goal=match:GetAttribute("Phase")=="Goal"
 local index=math.floor(time/7)%#ads+1
 local progress=time%7/7
 for p,b in pairs(boards) do
  if not p.Parent or not b.bg.Parent then boards[p]=nil continue end
  local key=goal and -1 or index
  if b.index~=key then
   b.index=key local a=goal and {"GOAL!",navy,lime} or ads[index]
   b.bg.BackgroundColor3=a[3] b.label.Text=a[1] b.label.TextColor3=a[2] b.bar.BackgroundColor3=a[2] b.line.BackgroundColor3=a[2]
   b.label.Position=UDim2.fromScale(.16,.09) b.label.TextTransparency=1
   tween(b.label,.45,{Position=UDim2.fromScale(.03,.09),TextTransparency=0}):Play()
  end
  b.bar.Position=UDim2.fromScale(progress*.88,.94)
 end
end)
