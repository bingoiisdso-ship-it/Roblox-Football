-- STRIKE | Movement Server V3
-- Owns movement limits. Never fights the keeper physics constraints.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local remote=RS:FindFirstChild("STRIKE_Sprint")
if not remote then
 remote=Instance.new("RemoteEvent")
 remote.Name="STRIKE_Sprint"
 remote.Parent=RS
end
local states={}
local function setup(player,char)
 local hum=char:WaitForChild("Humanoid",10)
 if not hum or player.Character~=char then return end
 local state={Char=char,Hum=hum,Speed=12,Sprint=false}
 states[player]=state
 hum.UseJumpPower=true
 hum.JumpPower=45
 hum.WalkSpeed=12
 char:SetAttribute("STRIKE_Sprinting",false)
 hum.Died:Connect(function()
  if states[player]==state then states[player]=nil end
 end)
end
local function register(player)
 player.CharacterAdded:Connect(function(char) setup(player,char) end)
 player.CharacterRemoving:Connect(function(char)
  if states[player] and states[player].Char==char then states[player]=nil end
 end)
 if player.Character then task.spawn(setup,player,player.Character) end
end
Players.PlayerAdded:Connect(register)
Players.PlayerRemoving:Connect(function(player) states[player]=nil end)
for _,player in ipairs(Players:GetPlayers()) do register(player) end
remote.OnServerEvent:Connect(function(player,sprint)
 if typeof(sprint)~="boolean" or not states[player] then return end
 states[player].Sprint=sprint
end)
RunService.Heartbeat:Connect(function(dt)
 dt=math.min(dt,.1)
 for player,state in pairs(states) do
  local char,hum=state.Char,state.Hum
  if player.Character~=char or not hum.Parent or hum.Health<=0 then continue end
  local match=RS:FindFirstChild("STRIKE_Match")
  local phase=match and match:GetAttribute("Phase")
  local throwAt=char:GetAttribute("STRIKE_ThrowAt")
  local throwing=typeof(throwAt)=="number" and workspace:GetServerTimeNow()-throwAt<.55
  local locked=phase=="Goal" or phase=="Finished" or char:GetAttribute("STRIKE_RestartAt")~=nil or throwing or char:GetAttribute("STRIKE_MovementLocked") or char:GetAttribute("STRIKE_Diving") or char:GetAttribute("STRIKE_Ragdolled") or char:GetAttribute("STRIKE_PickupAt") ~= nil
  local puntAt=char:GetAttribute("STRIKE_PuntAt")
  local punting=typeof(puntAt)=="number" and workspace:GetServerTimeNow()-puntAt<.84
  local holding=char:GetAttribute("STRIKE_KeeperHold")==true
  local target=locked and 0 or punting and 0 or holding and (state.Sprint and 12 or 9) or (state.Sprint and 21 or 12)
  local delta=target-state.Speed
  state.Speed+=math.clamp(delta,-40*dt,28*dt)
  hum.WalkSpeed=(locked or punting) and 0 or state.Speed
  hum.JumpPower=(locked or punting or holding or player:GetAttribute("STRIKE_Role")=="Goalkeeper") and 0 or 45
  local sprinting=not locked and not punting and not holding and state.Sprint
  if char:GetAttribute("STRIKE_Sprinting")~=sprinting then char:SetAttribute("STRIKE_Sprinting",sprinting) end
 end
end)
print("STRIKE | Keeper-aware movement V3")
