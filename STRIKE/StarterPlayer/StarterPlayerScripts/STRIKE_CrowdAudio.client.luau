local RS=game:GetService("ReplicatedStorage")
local SS=game:GetService("SoundService")
local Run=game:GetService("RunService")
local Content=game:GetService("ContentProvider")
local match=RS:WaitForChild("STRIKE_Match")
local pitch=workspace:WaitForChild("STRIKE_TestGround")
local folder=Instance.new("Folder")
folder.Name="STRIKE_CrowdAudio"
folder.Parent=SS
local ids={Idle=106375840175257,Attack=136189776585014,Goal=98704234277527,Miss=138577633716389,Save=140209032766008,Kickoff=109210874264269}
local sounds={}
for name,id in pairs(ids) do
 local s=Instance.new("Sound")
 s.Name="Crowd_"..name
 s.SoundId="rbxassetid://"..id
 s.Looped=name=="Idle" or name=="Attack"
 s.Volume=0
 s.Parent=folder
 sounds[name]=s
end
task.spawn(function()
 pcall(function() Content:PreloadAsync({sounds.Goal,sounds.Save}) end)
 pcall(function() Content:PreloadAsync(folder:GetChildren()) end)
end)
sounds.Idle:Play()
sounds.Attack:Play()
local reaction,priority,started=nil,0,0
local function react(name,p)
 if reaction and p<=priority then return end
 if reaction then sounds[reaction]:Stop() sounds[reaction].Volume=0 end
 reaction=name priority=p started=os.clock()
 sounds[name].TimePosition=0
 sounds[name].Volume=name=="Goal" and .85 or .65
 sounds[name]:Play()
end
local b=match:GetAttribute("BlueScore") or 0
local r=match:GetAttribute("RedScore") or 0
local function score()
 local nb=match:GetAttribute("BlueScore") or 0
 local nr=match:GetAttribute("RedScore") or 0
 if nb>b or nr>r then react("Goal",5) end
 b,r=nb,nr
end
match:GetAttributeChangedSignal("BlueScore"):Connect(score)
match:GetAttributeChangedSignal("RedScore"):Connect(score)
local phase=match:GetAttribute("Phase")
match:GetAttributeChangedSignal("Phase"):Connect(function()
 local nextPhase=match:GetAttribute("Phase")
 if nextPhase=="Playing" and (phase=="Goal" or phase=="Waiting" or phase=="Ended" or phase=="Kickoff") then react("Kickoff",2) end
 phase=nextPhase
end)
local function watchPlayer(player)
 task.spawn(function()
 local stats=player:WaitForChild("leaderstats",30)
 local saves=stats and stats:WaitForChild("Saves",30)
 if not saves then return end
 local old=saves.Value
 saves:GetPropertyChangedSignal("Value"):Connect(function()
 if saves.Value>old then react("Save",3) end
 old=saves.Value
 end)
 end)
end
local Players=game:GetService("Players")
for _,p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
Players.PlayerAdded:Connect(watchPlayer)
local watchedBall=pitch:WaitForChild("Football",10) or workspace:FindFirstChild("Football")
if watchedBall then
 watchedBall:GetAttributeChangedSignal("STRIKE_AIHold"):Connect(function()
 if watchedBall:GetAttribute("STRIKE_AIHold")==true then react("Save",3) end
 end)
end
local attack=0
local previous
local lastMiss=0
local lengths={Goal=15,Miss=5,Save=7,Kickoff=10}
Run.Heartbeat:Connect(function(dt)
 local ball=pitch:FindFirstChild("Football") or workspace:FindFirstChild("Football")
 local target=0
 if ball and ball:IsA("BasePart") then
 local pos=ball.Position
 if phase=="Playing" then
 target=math.clamp((math.abs(pos.Z)-85)/65,0,1)*(1-math.clamp((math.abs(pos.X)-25)/55,0,1))
 if previous and math.abs(previous.Z)<158 and math.abs(pos.Z)>=158 and math.abs(pos.X)>13 and math.abs(pos.X)<35 and os.clock()-lastMiss>8 then
 lastMiss=os.clock() react("Miss",2)
 end
 end
 previous=pos
 end
 attack+=(target-attack)*(1-math.exp(-dt/1.1))
 local duck=1
 if reaction then
 local s=sounds[reaction]
 local age=os.clock()-started
 local duration=s.TimeLength>0 and s.TimeLength or lengths[reaction]
 local envelope=math.min(1,age/(reaction=="Goal" and .015 or .06),math.max(0,(duration-age)/1.5))
 s.Volume=(reaction=="Goal" and .85 or .65)*envelope
 duck=1-.88*envelope
 if age>=duration or (age>1 and s.IsLoaded and not s.IsPlaying) then
 s:Stop() s.Volume=0 reaction=nil priority=0
 end
 end
 sounds.Idle.Volume=.38*math.cos(attack*math.pi/2)*duck
 sounds.Attack.Volume=.38*math.sin(attack*math.pi/2)*duck
end)
if phase=="Playing" then react("Kickoff",2) end
