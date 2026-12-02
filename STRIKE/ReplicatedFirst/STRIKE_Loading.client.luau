-- STRIKE | Loading sequence V1
local RF=game:GetService("ReplicatedFirst")
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Content=game:GetService("ContentProvider")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local gui=Instance.new("ScreenGui") gui.Name="STRIKE_Loading" gui.IgnoreGuiInset=true gui.ScreenInsets=Enum.ScreenInsets.None gui.ResetOnSpawn=false gui.DisplayOrder=1000 gui.Parent=pg
local navy=Color3.fromRGB(9,15,28) local lime=Color3.fromRGB(193,243,87)
local bg=Instance.new("Frame",gui) bg.Size=UDim2.fromScale(1,1) bg.BackgroundColor3=navy bg.BorderSizePixel=0
local gradient=Instance.new("UIGradient",bg) gradient.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(100,139,180)) gradient.Rotation=25
local group=Instance.new("CanvasGroup",bg) group.BackgroundTransparency=1 group.Size=UDim2.fromScale(1,1)
local function label(value,y,h,size,c,font)
 local t=Instance.new("TextLabel",group) t.AnchorPoint=Vector2.new(.5,.5) t.Position=UDim2.fromScale(.5,y) t.Size=UDim2.fromScale(.84,h) t.BackgroundTransparency=1 t.Text=value t.TextColor3=c t.Font=font or Enum.Font.GothamBold t.TextScaled=true t.TextWrapped=true
 local limit=Instance.new("UITextSizeConstraint",t) limit.MaxTextSize=size return t
end
local logo=label("STRIKE",.36,.15,86,lime,Enum.Font.GothamBlack)
label("U N S C R I P T E D   F O O T B A L L",.46,.06,16,Color3.fromRGB(221,233,249))
local stage=label("CONNECTING TO ARENA",.64,.06,18,Color3.new(1,1,1))
local count=label("0%",.75,.045,14,lime)
local tip=label("Every touch matters.",.89,.06,15,Color3.fromRGB(153,173,197))
local track=Instance.new("Frame",group) track.AnchorPoint=Vector2.new(.5,.5) track.Position=UDim2.fromScale(.5,.70) track.Size=UDim2.fromScale(.6,.012) track.BackgroundColor3=Color3.fromRGB(42,57,77) track.BorderSizePixel=0
local fill=Instance.new("Frame",track) fill.Size=UDim2.fromScale(0,1) fill.BackgroundColor3=lime fill.BorderSizePixel=0
for _,f in ipairs({track,fill}) do local c=Instance.new("UICorner",f) c.CornerRadius=UDim.new(1,0) end
local function update(n,message)
 stage.Text=message count.Text=tostring(n).."%"
 Tween:Create(fill,TweenInfo.new(.35,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Size=UDim2.fromScale(n/100,1)}):Play()
end
RF:RemoveDefaultLoadingScreen()
local function await(getter,message)
 local start=os.clock()
 while true do
  local value=getter() if value then return value end
  if os.clock()-start>20 then stage.Text=message.." • RETRYING" tip.Text="Waiting for essential game objects. Check the connection if this persists." end
  task.wait(.2)
 end
end
if not game:IsLoaded() then game.Loaded:Wait() end
update(12,"CONNECTING TO MATCH SERVER")
local match=await(function() return RS:FindFirstChild("STRIKE_Match") end,"MATCH SERVER")
local remote=await(function() return RS:FindFirstChild("STRIKE_Actions") end,"MATCH CONTROLS")
await(function() return match:GetAttribute("ArenaReady")==true end,"ARENA SETUP")
update(28,"LOADING LOBBY AND STADIUM")
local lobby=await(function() local m=workspace:FindFirstChild("STRIKE_LobbySquare") return m and m:FindFirstChild("Foundation") and m end,"LOBBY")
local streamDone=false
if workspace.StreamingEnabled then
 task.spawn(function() pcall(function() player:RequestStreamAroundAsync(Vector3.new(0,lobby.Foundation.Position.Y+2,0),12) end) streamDone=true end)
else streamDone=true end
local pitch=await(function() return workspace:FindFirstChild("STRIKE_TestGround") end,"PITCH")
local field=await(function() return pitch:FindFirstChild("Pitch") end,"PLAYING SURFACE")
local ball=await(function() return pitch:FindFirstChild("Football") end,"FOOTBALL")
local char=await(function() local c=player.Character return c and c:FindFirstChild("HumanoidRootPart") and c:FindFirstChildOfClass("Humanoid") and c end,"ATHLETE")
update(48,"PREPARING ATHLETE AND MENU")
await(function() return pg:FindFirstChild("STRIKE_PositionSelection") end,"MAIN MENU")
local list={}
for _,root in ipairs({pitch,char,pg}) do
 for _,o in ipairs(root:GetDescendants()) do
  if o:IsA("MeshPart") or o:IsA("SpecialMesh") or o:IsA("Decal") or o:IsA("Texture") or o:IsA("Sound") or o:IsA("ImageLabel") or o:IsA("ImageButton") or o:IsA("Animation") or o:IsA("SurfaceAppearance") then table.insert(list,o) end
 end
end
-- Only content-backed instances need PreloadAsync; ordinary Parts replicate as geometry.
local soundIds={106375840175257,136189776585014,98704234277527,138577633716389,140209032766008,109210874264269}
local temp=Instance.new("Folder",gui)
for _,id in ipairs(soundIds) do local sound=Instance.new("Sound",temp) sound.SoundId="rbxassetid://"..id table.insert(list,sound) end
update(62,"PRELOADING TEXTURES AND AUDIO")
local done=false local completed=0 local failed=0
task.spawn(function()
 for i=1,#list,25 do
  local batch={} for j=i,math.min(i+24,#list) do table.insert(batch,list[j]) end
  local ok=pcall(function() Content:PreloadAsync(batch,function(_,status) if status~=Enum.AssetFetchStatus.Success then failed+=1 end end) end)
  if not ok then failed+=1 end
  completed=math.min(i+24,#list)
 end
 done=true
end)
local deadline=os.clock()+15
while not done and os.clock()<deadline do update(62+math.floor(25*completed/math.max(#list,1)),"PRELOADING TEXTURES AND AUDIO") task.wait(.35) end
if not done or failed>0 or not streamDone then tip.Text="Some optional assets may finish streaming in the background." end
update(90,"FINALIZING MATCH CONNECTION")
while player:GetAttribute("STRIKE_ClientReady")~=true do remote:FireServer("ClientReady") task.wait(.5) end
update(100,match:GetAttribute("SceneryName") or "WELCOME TO STRIKE")
task.wait(.65)
Tween:Create(group,TweenInfo.new(.5),{GroupTransparency=1}):Play()
Tween:Create(bg,TweenInfo.new(.65),{BackgroundTransparency=1}):Play()
task.wait(.7)
gui:Destroy()
