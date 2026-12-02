local DS=game:GetService("DataStoreService")
local Players=game:GetService("Players")
local store=DS:GetDataStore("STRIKE_Career_V1")
local ordered=DS:GetOrderedDataStore("STRIKE_CareerRating_V1")
local C={}
local keys={"Goals","Assists","Saves","Wins","XP","Tackles","Headers"}
local sessions,ranks={},{}
local function points(d) return d.Goals*5+d.Assists*4+d.Saves*3+d.Wins*12 end
local function rating(d) return math.min(99,40+math.floor(59*(1-math.exp(-points(d)/12000))+.5)) end
local function publish(p,s)
 local d=s.data
 local ls=p:FindFirstChild("leaderstats")
 if ls then for _,k in ipairs(keys) do local v=ls:FindFirstChild(k) if not v then v=Instance.new("IntValue") v.Name=k v.Parent=ls end v.Value=d[k] end end
 p:SetAttribute("STRIKE_OVR",rating(d))
 p:SetAttribute("STRIKE_GlobalRank",(rating(d)>=95 and ranks[tostring(p.UserId)] or 0))
end
function C.Load(p)
 if sessions[p] then return end
 local s={data={},pending={},ready=false,saving=false}
 sessions[p]=s
 for _,k in ipairs(keys) do s.data[k]=0 s.pending[k]=0 end
 task.spawn(function()
  for attempt=1,5 do
   local ok,d=pcall(function() return store:GetAsync(tostring(p.UserId)) end)
   if ok then
    if sessions[p]~=s then return end
    for _,k in ipairs(keys) do s.data[k]=(type(d)=="table" and math.max(0,tonumber(d[k]) or 0) or 0)+s.pending[k] end
    s.ready=true p:SetAttribute("STRIKE_CareerLoaded",true) publish(p,s) return
   end
   task.wait(attempt*2)
  end
  warn("STRIKE career load failed",p.UserId)
 end)
end
function C.Add(p,k,n)
 if not sessions[p] then C.Load(p) end
 local s=sessions[p]
 if not s or s.data[k]==nil then return end
 s.data[k]+=n s.pending[k]+=n publish(p,s)
end
function C.Card(p)
 local s=sessions[p] if not s then return nil end
 local d=s.data
 return {UserId=p.UserId,Name=p.DisplayName,OVR=rating(d),Rank=ranks[tostring(p.UserId)] or 0,Goals=d.Goals,Assists=d.Assists,Saves=d.Saves,Wins=d.Wins}
end
local function save(p)
 local s=sessions[p] if not s or not s.ready or s.saving then return end
 s.saving=true
 local delta=table.clone(s.pending)
 local dirty=false for _,k in ipairs(keys) do if delta[k]~=0 then dirty=true end end
 if dirty then
  local ok,d=pcall(function() return store:UpdateAsync(tostring(p.UserId),function(old)
   old=type(old)=="table" and old or {}
   for _,k in ipairs(keys) do old[k]=math.max(0,tonumber(old[k]) or 0)+delta[k] end
   return old
  end) end)
  if ok then
   for _,k in ipairs(keys) do s.pending[k]-=delta[k] s.data[k]=d[k]+s.pending[k] end
   publish(p,s)
  else warn("STRIKE career save failed",p.UserId) end
 end
 if rating(s.data)>=95 then pcall(function() ordered:UpdateAsync(tostring(p.UserId),function(old) return math.max(old or 0,points(s.data)) end) end) end
 s.saving=false
end
Players.PlayerRemoving:Connect(function(p)
 local s=sessions[p] if not s then return end
 local deadline=os.clock()+15
 while (not s.ready or s.saving) and os.clock()<deadline do task.wait(.2) end
 save(p) sessions[p]=nil
end)
game:BindToClose(function()
 local remaining=0
 for p in pairs(sessions) do remaining+=1 task.spawn(function() local s=sessions[p] while s and s.saving do task.wait(.1) end save(p) remaining-=1 end) end
 local deadline=os.clock()+25 while remaining>0 and os.clock()<deadline do task.wait(.1) end
end)
task.spawn(function()
 while true do
  local ok,pages=pcall(function() return ordered:GetSortedAsync(false,100) end)
  if ok then table.clear(ranks) for i,row in ipairs(pages:GetCurrentPage()) do if row.value>=31000 then ranks[row.key]=i end end for p,s in pairs(sessions) do publish(p,s) end end
  task.wait(90)
 end
end)
task.spawn(function() while true do task.wait(60) for p in pairs(sessions) do task.spawn(save,p) end end end)
return C
