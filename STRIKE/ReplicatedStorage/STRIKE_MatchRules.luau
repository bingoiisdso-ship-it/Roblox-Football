-- STRIKE | Match rules & replay recorder
local Players=game:GetService("Players")
local Net=require(script.Parent:WaitForChild("STRIKE_NetGeometry"))
local Rules={}
Rules.ReplayLead=4
Rules.ReplayDuration=5.6
Rules.ReplayDelay=.7
Rules.RestartDuration=9
Rules.Touchline=80
Rules.GoalLine=Net.GoalLine
Rules.GoalHalfWidth=Net.HalfWidth
Rules.GoalHeight=Net.Height
Rules.PostHalfThickness=.225
-- Shared server-only observation, captured before the elastic net corrects the ball.
Rules.RawSample=nil
function Rules.IsGoal(crossing,ground,radius)
 if not crossing or crossing.Axis~="Z" then return false end
 local p=crossing.Point
 return math.abs(p.X)+radius<=Rules.GoalHalfWidth-Rules.PostHalfThickness+.001
  and p.Y-radius>=ground-.15
  and p.Y+radius<=ground+Rules.GoalHeight-Rules.PostHalfThickness+.001
end
function Rules.ResetSample() Rules.RawSample=nil end
function Rules.Crossing(previous,current,radius)
 local best
 for _,axis in ipairs({"X","Z"}) do
  local limit=(axis=="X" and Rules.Touchline or Rules.GoalLine)+radius
  for _,sign in ipairs({-1,1}) do
   local a=previous[axis]*sign
   local b=current[axis]*sign
   if a<limit and b>=limit and b>a then
    local t=(limit-a)/(b-a)
    if not best or t<best.T then best={Axis=axis,Sign=sign,T=t,Point=previous:Lerp(current,t)} end
   end
  end
 end
 return best
end
function Rules.Recorder(ball)
 local self={Frames={},Last=0}
 function self:Sample(now,force)
  if not force and now-self.Last<1/15 then return end
  self.Last=now
  local roots={}
  for _,p in ipairs(Players:GetPlayers()) do
   local root=p.Character and p.Character:FindFirstChild("HumanoidRootPart")
   if root and (p:GetAttribute("STRIKE_Position") or "")~="" then roots[tostring(p.UserId)]=root.CFrame end
  end
  table.insert(self.Frames,{Time=now,Ball=ball.CFrame,Roots=roots})
  while #self.Frames>1 and self.Frames[1].Time<now-Rules.ReplayLead-.8 do table.remove(self.Frames,1) end
 end
 function self:Clear() table.clear(self.Frames) self.Last=0 end
 return self
end
function Rules.Eligible()
 local voters={}
 for _,p in ipairs(Players:GetPlayers()) do if (p:GetAttribute("STRIKE_Position") or "")~="" then voters[p.UserId]=false end end
 return voters
end
function Rules.Count(voters)
 local count,total=0,0
 for id,v in pairs(voters) do
  if not Players:GetPlayerByUserId(id) then voters[id]=nil
  else total+=1 if v then count+=1 end end
 end
 return count,total
end
function Rules.Choose(team,point,preferKeeper)
 local best,bestScore
 for _,p in ipairs(team:GetPlayers()) do
  local char=p.Character
  local root=char and char:FindFirstChild("HumanoidRootPart")
  local hum=char and char:FindFirstChildOfClass("Humanoid")
  if root and hum and hum.Health>0 and (p:GetAttribute("STRIKE_Position") or "")~="" then
   local score=(root.Position-point).Magnitude
   if preferKeeper and p:GetAttribute("STRIKE_Role")=="Goalkeeper" then score-=1000 end
   if not best or score<bestScore then best,bestScore=p,score end
  end
 end
 return best
end
function Rules.Aim(aim,inward)
 local planar=Vector3.new(aim.X,0,aim.Z)
 planar=planar.Magnitude>.001 and planar.Unit or inward
 local dot=planar:Dot(inward)
 if dot<.22 then
  local side=planar-inward*dot
  planar=(inward*.42+(side.Magnitude>.001 and side.Unit or Vector3.zero)).Unit
 end
 return planar
end
return Rules
