-- STRIKE | Broadcast replay and set-piece controller
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local CAS=game:GetService("ContextActionService")
local GuiService=game:GetService("GuiService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("STRIKE_Actions")
local state=RS:WaitForChild("STRIKE_Match")
local Rules=require(RS:WaitForChild("STRIKE_MatchRules"))
local Physics=require(RS:WaitForChild("STRIKE_ShotPhysics"))
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local ball=pitch:WaitForChild("Football")
local pg=player:WaitForChild("PlayerGui")
local gui=Instance.new("ScreenGui")
gui.Name="STRIKE_Broadcast" gui.ResetOnSpawn=false gui.DisplayOrder=150 gui.Parent=pg
local dark=Color3.fromRGB(12,19,25)
local accent=Color3.fromRGB(193,243,87)
local function round(p,n) local c=Instance.new("UICorner",p) c.CornerRadius=UDim.new(0,n) end
local function label(p,value,size,pos,font,color)
 local t=Instance.new("TextLabel",p)
 t.BackgroundTransparency=1 t.Text=value t.Size=size t.Position=pos t.TextColor3=color or Color3.new(1,1,1)
 t.Font=font or Enum.Font.GothamBold t.TextScaled=true t.TextWrapped=true
 local limit=Instance.new("UITextSizeConstraint",t) limit.MaxTextSize=25 limit.MinTextSize=10
 return t
end
local function panel(p,size,pos)
 local f=Instance.new("Frame",p) f.Size=size f.Position=pos f.BackgroundColor3=dark f.BackgroundTransparency=.12 f.BorderSizePixel=0 round(f,9) return f
end
local function button(p,value,size,pos)
 local b=Instance.new("TextButton",p) b.Size=size b.Position=pos b.BackgroundColor3=accent b.TextColor3=dark b.Text=value b.TextScaled=true b.Font=Enum.Font.GothamBold b.BorderSizePixel=0 round(b,8)
 local c=Instance.new("UITextSizeConstraint",b) c.MaxTextSize=16
 return b
end
local replayPanel=panel(gui,UDim2.fromOffset(285,84),UDim2.new(.5,0,1,-25))
replayPanel.AnchorPoint=Vector2.new(.5,1) replayPanel.Visible=false
local replayTitle=label(replayPanel,"INSTANT REPLAY",UDim2.new(1,-16,0,28),UDim2.fromOffset(8,4),nil,accent)
local skip=button(replayPanel,"SKIP REPLAY  •  0/0",UDim2.new(1,-16,0,38),UDim2.fromOffset(8,35))
local replayTag=panel(gui,UDim2.fromOffset(216,45),UDim2.fromOffset(16,82))
replayTag.Visible=false
local replayInfo=label(replayTag,"GOAL REPLAY",UDim2.fromScale(1,1),UDim2.fromScale(0,0))
local restartPanel=panel(gui,UDim2.fromOffset(286,76),UDim2.new(.5,0,.76,0))
restartPanel.AnchorPoint=Vector2.new(.5,0) restartPanel.Visible=false
local restartTitle=label(restartPanel,"",UDim2.new(1,-12,0,30),UDim2.fromOffset(6,3),nil,accent)
local restartHint=label(restartPanel,"",UDim2.new(1,-12,0,24),UDim2.fromOffset(6,33),Enum.Font.GothamMedium)
local track=panel(restartPanel,UDim2.new(1,-18,0,5),UDim2.fromOffset(9,62))
track.BackgroundColor3=Color3.fromRGB(55,70,78)
local fill=Instance.new("Frame",track) fill.BackgroundColor3=accent fill.BorderSizePixel=0 fill.Size=UDim2.fromScale(0,1) round(fill,3)
local touch=button(gui,"HOLD TO KICK",UDim2.fromOffset(128,55),UDim2.new(1,-18,.74,0))
touch.AnchorPoint=Vector2.new(1,1) touch.Visible=false
local replay
local endedId=0
local voted=false
local chargeAt
local activeTouch
local history={}
local lastScore=""
local lastScoreRefresh=0
local lastSample=0
local function pathOf(obj,root)
 local names={}
 while obj and obj~=root do table.insert(names,1,obj.Name) obj=obj.Parent end
 return table.concat(names,"/")
end
local function record(now)
 if now-lastSample<1/12 then return end
 lastSample=now
 local sample={Time=now,Poses={}}
 for _,p in ipairs(Players:GetPlayers()) do
  local char=p.Character
  local root=char and char:FindFirstChild("HumanoidRootPart")
  if root and (p:GetAttribute("STRIKE_Position") or "")~="" then
   local parts={}
   for _,o in ipairs(char:GetDescendants()) do
    if o:IsA("BasePart") then parts[pathOf(o,char)]=root.CFrame:ToObjectSpace(o.CFrame) end
   end
   sample.Poses[tostring(p.UserId)]=parts
  end
 end
 history[#history+1]=sample
 while #history>1 and history[1].Time<now-6.5 do table.remove(history,1) end
end
local function bracket(frames,t)
 if #frames==0 then return nil end
 for i=2,#frames do
  if frames[i].Time>=t then
   local a,b=frames[i-1],frames[i]
   return a,b,math.clamp((t-a.Time)/math.max(.001,b.Time-a.Time),0,1)
  end
 end
 return frames[#frames],frames[#frames],0
end
local function hideLive(r,object)
 if object:IsA("BasePart") then
  if r.Hidden[object]==nil then r.Hidden[object]=object.LocalTransparencyModifier end
  object.LocalTransparencyModifier=1
 elseif object:IsA("SurfaceGui") or object:IsA("BillboardGui") then
  if r.Guis[object]==nil then r.Guis[object]=object.Enabled end
  object.Enabled=false
 end
end
local function finishReplay()
 local r=replay
 if not r then player:SetAttribute("STRIKE_ReplayActive",false) return end
 endedId=math.max(endedId,r.Id)
 replay=nil
 for o,v in pairs(r.Hidden) do if o.Parent then o.LocalTransparencyModifier=v end end
 for o,v in pairs(r.Guis) do if o.Parent then o.Enabled=v end end
 if r.Folder then r.Folder:Destroy() end
 player:SetAttribute("STRIKE_ReplayActive",false)
 replayPanel.Visible=false replayTag.Visible=false
 table.clear(history)
end
local function startReplay(id,frames,scorer,sign,message,at,eligible)
 if id<=endedId then return end
 finishReplay()
 if type(frames)~="table" or #frames<2 then return end
 local folder=Instance.new("Folder",workspace) folder.Name="STRIKE_LocalReplay"
 local r={Id=id,Frames=frames,History=table.clone(history),Started=at,Sign=sign,Folder=folder,Hidden={},Guis={},Ghosts={}}
 replay=r voted=false
 r.CanVote=type(eligible)=="table" and table.find(eligible,player.UserId)~=nil
 local ghostBall=ball:Clone()
 if not ghostBall then finishReplay() return end
 ghostBall:ClearAllChildren() ghostBall.Anchored=true ghostBall.CanCollide=false ghostBall.CanTouch=false ghostBall.CanQuery=false
 ghostBall.LocalTransparencyModifier=0 ghostBall.Parent=folder r.Ball=ghostBall
 hideLive(r,ball)
 for _,p in ipairs(Players:GetPlayers()) do
  local char=p.Character
  if not char then continue end
  local was=char.Archivable char.Archivable=true
  local ghost=char:Clone() char.Archivable=was
  if not ghost then continue end
  local root=ghost:FindFirstChild("HumanoidRootPart")
  if not root then ghost:Destroy() continue end
  local parts={}
  for _,o in ipairs(ghost:GetDescendants()) do
   if o:IsA("LuaSourceContainer") or o:IsA("Humanoid") or o:IsA("Animator") or o:IsA("Constraint") or o:IsA("JointInstance") or o:IsA("BillboardGui") then o:Destroy()
   elseif o:IsA("BasePart") then
    o.Anchored=true o.CanCollide=false o.CanTouch=false o.CanQuery=false o.LocalTransparencyModifier=0
    parts[pathOf(o,ghost)]={Part=o,Rest=root.CFrame:ToObjectSpace(o.CFrame)}
   end
  end
  ghost.Parent=folder
  r.Ghosts[tostring(p.UserId)]={Model=ghost,Parts=parts}
  for _,o in ipairs(char:GetDescendants()) do hideLive(r,o) end
 end
 player:SetAttribute("STRIKE_ReplayActive",true)
 UIS.MouseBehavior=Enum.MouseBehavior.Default UIS.MouseIconEnabled=true
 replayInfo.Text=message or "GOAL REPLAY"
 replayPanel.Visible=true replayTag.Visible=true
end
remote.OnClientEvent:Connect(function(action,...)
 if action=="ReplayStart" then startReplay(...)
 elseif action=="ReplayEnd" then
  local id=... endedId=math.max(endedId,tonumber(id) or 0)
  if replay and replay.Id==id then finishReplay() end
 end
end)
local function vote()
 if not replay or voted or not replay.CanVote then return end
 voted=true remote:FireServer("ReplaySkip",replay.Id)
end
skip.Activated:Connect(vote)
CAS:BindActionAtPriority("STRIKE_ReplaySkip",function(_,s)
 if not replay then return Enum.ContextActionResult.Pass end
 if s==Enum.UserInputState.Begin then vote() end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+200,Enum.KeyCode.ButtonA,Enum.KeyCode.Return)
local function taker()
 return state:GetAttribute("Phase")=="Restart" and state:GetAttribute("RestartTaker")==player.UserId
end
local function cancel()
 if chargeAt then remote:FireServer("RestartCancel") end
 chargeAt=nil activeTouch=nil
end
local function begin()
 if not taker() or chargeAt or player:GetAttribute("STRIKE_MenuOpen") or GuiService.MenuIsOpen then return end
 chargeAt=workspace:GetServerTimeNow()
 remote:FireServer("RestartBegin")
end
local function release()
 if not chargeAt then return end
 chargeAt=nil
 if not taker() or player:GetAttribute("STRIKE_MenuOpen") or GuiService.MenuIsOpen then remote:FireServer("RestartCancel") return end
 local camera=workspace.CurrentCamera
 if camera then remote:FireServer("RestartRelease",camera.CFrame.LookVector) end
end
CAS:BindActionAtPriority("STRIKE_SetPiece",function(_,s)
 if not taker() then return Enum.ContextActionResult.Pass end
 if player:GetAttribute("STRIKE_MenuOpen") then return Enum.ContextActionResult.Pass end
 if s==Enum.UserInputState.Begin then begin()
 elseif s==Enum.UserInputState.End then release()
 elseif s==Enum.UserInputState.Cancel then cancel() end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+200,Enum.UserInputType.MouseButton1,Enum.KeyCode.ButtonR2)
touch.InputBegan:Connect(function(input)
 if input.UserInputType==Enum.UserInputType.Touch and not activeTouch then activeTouch=input begin() end
end)
UIS.InputEnded:Connect(function(input)
 if input==activeTouch then activeTouch=nil release() end
end)
UIS.WindowFocusReleased:Connect(cancel)
player.CharacterRemoving:Connect(cancel)
player.CharacterAdded:Connect(function() cancel() if not replay then table.clear(history) end end)
state:GetAttributeChangedSignal("RestartId"):Connect(cancel)
state:GetAttributeChangedSignal("RestartTaker"):Connect(cancel)
state:GetAttributeChangedSignal("Phase"):Connect(function()
 if state:GetAttribute("Phase")~="Goal" then finishReplay() end
 if state:GetAttribute("Phase")~="Restart" then cancel() end
end)
Run:BindToRenderStep("STRIKE_BroadcastCamera",Enum.RenderPriority.Camera.Value+20,function(dt)
 local now=workspace:GetServerTimeNow()
 local phase=state:GetAttribute("Phase")
 if now-lastScoreRefresh>=1 then
  lastScoreRefresh=now
  local score="STRIKE   "..tostring(state:GetAttribute("BlueScore") or 0).." — "..tostring(state:GetAttribute("RedScore") or 0)
  if score~=lastScore then lastScore=score end
  local stadium=pitch:FindFirstChild("STRIKE_Stadium")
  local architecture=stadium and stadium:FindFirstChild("BroadcastArchitecture")
  if architecture then
   for _,part in ipairs(architecture:GetChildren()) do
    if part.Name=="ScoreboardScreen" then
     local display=part:FindFirstChild("StadiumScore",true)
     if display and display:IsA("TextLabel") then display.Text=score end
    end
   end
  end
 end
 if not replay and (phase=="Playing" or phase=="Goal") then record(now) end
 local r=replay
 if r and (now-r.Started>Rules.ReplayDuration+1 or (phase~="Goal" and now-r.Started>.5)) then finishReplay() r=nil end
 if r then
  for _,p in ipairs(Players:GetPlayers()) do
   if p.Character then for _,o in ipairs(p.Character:GetDescendants()) do hideLive(r,o) end end
  end
  local elapsed=math.max(0,now-r.Started)
  local progress=math.clamp(elapsed/Rules.ReplayDuration,0,1)
  local t=r.Frames[1].Time+(r.Frames[#r.Frames].Time-r.Frames[1].Time)*progress
  local a,b,f=bracket(r.Frames,t)
  local pa,pb,pf=bracket(r.History,t)
  if a then
   local bc=a.Ball:Lerp(b.Ball,f)
   r.Ball.CFrame=bc
   for id,g in pairs(r.Ghosts) do
    local rootA=a.Roots[id] or b.Roots[id]
    local rootB=b.Roots[id] or rootA
    local root=rootA and rootA:Lerp(rootB,f)
    for key,item in pairs(g.Parts) do
     if item.Part.Parent then
      local poseA=pa and pa.Poses[id] and pa.Poses[id][key]
      local poseB=pb and pb.Poses[id] and pb.Poses[id][key]
      if root then
       item.Part.CFrame=root*((poseA or item.Rest):Lerp(poseB or poseA or item.Rest,pf or 0))
       item.Part.LocalTransparencyModifier=0
      else item.Part.LocalTransparencyModifier=1 end
     end
    end
   end
   local camera=workspace.CurrentCamera
   if camera then
    local target=bc.Position
    local sign=r.Sign or 1
    local angle=(progress-.45)*.9
    local offset=Vector3.new(20*math.cos(angle),9+progress*4,-sign*(22-8*progress))
    local desired=CFrame.lookAt(target+offset,target+Vector3.new(0,1.0,0))
    camera.CameraType=Enum.CameraType.Scriptable
    camera.CFrame=elapsed<.1 and desired or camera.CFrame:Lerp(desired,1-math.exp(-9*dt))
    camera.FieldOfView=58
   end
  end
  skip.Text=(not r.CanVote and "WATCHING" or voted and "VOTED" or "SKIP REPLAY").."  /  "..tostring(state:GetAttribute("ReplayVotes") or 0).."/"..tostring(state:GetAttribute("ReplayTotal") or 0)
  skip.Active=r.CanVote and not voted
 end
 local menu=player:GetAttribute("STRIKE_MenuOpen")
 local isRestart=phase=="Restart"
 local mine=taker()
 restartPanel.Visible=isRestart and not menu and not replay
 touch.Visible=isRestart and mine and UIS.TouchEnabled and not menu and not replay
 if isRestart then
  local kind=state:GetAttribute("RestartKind") or ""
  local team=state:GetAttribute("RestartTeam") or ""
  local remaining=math.max(0,(state:GetAttribute("RestartDeadline") or now)-now)
  restartTitle.Text=string.upper(kind).."  /  "..string.upper(team)
  restartHint.Text=mine and (chargeAt and "RELEASE TO PLAY" or "AIM & HOLD TO PLAY") or "WAITING FOR RESTART"
  restartHint.Text..=string.format("  ·  %.0fs",remaining)
  fill.Size=UDim2.fromScale(chargeAt and math.clamp((now-chargeAt)/Physics.ChargeTime,0,1) or 0,1)
  touch.Text=chargeAt and "RELEASE" or kind=="Throw-in" and "HOLD TO THROW" or "HOLD TO KICK"
 end
 if menu or not mine then if chargeAt then cancel() end end
end)
print("STRIKE | BROADCAST AND SET PIECES ACTIVE")
