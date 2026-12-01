-- STRIKE | Mandatory position selection
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local remote = RS:WaitForChild("STRIKE_Actions")
local gui = Instance.new("ScreenGui")
gui.Name = "STRIKE_PositionSelection"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame")
panel.Size = UDim2.fromScale(.84,.65)
panel.Position = UDim2.fromScale(.5,.5)
panel.AnchorPoint = Vector2.new(.5,.5)
panel.BackgroundColor3 = Color3.fromRGB(15,22,31)
panel.Parent = gui
local corner = Instance.new("UICorner",panel)
corner.CornerRadius = UDim.new(0,12)
local title = Instance.new("TextLabel",panel)
title.Size = UDim2.fromScale(1,.18)
title.BackgroundTransparency = 1
title.Text = "HARDCORE  /  SELECT POSITION"
title.TextColor3 = Color3.new(1,1,1)
title.Font = Enum.Font.GothamBold
title.TextScaled = true
local positions = {{"ST",.5,.28},{"LW",.2,.38},{"RW",.8,.38},{"CM",.5,.49},{"LB",.2,.65},{"CB",.5,.65},{"RB",.8,.65},{"GK",.5,.85}}
local buttons = {}
for _, data in ipairs(positions) do
 local name = data[1]
 local b = Instance.new("TextButton",panel)
 b.AnchorPoint = Vector2.new(.5,.5)
 b.Position = UDim2.fromScale(data[2],data[3])
 b.Size = UDim2.fromScale(.23,.13)
 b.Font = Enum.Font.GothamBold
 b.TextScaled = true
 b.TextColor3 = Color3.new(1,1,1)
 Instance.new("UICorner",b)
 buttons[name] = b
 b.Activated:Connect(function()
  if b.Active then remote:FireServer("Position",name) end
 end)
end
local function refresh()
 gui.Enabled = (player:GetAttribute("STRIKE_Position") or "") == ""
 for name,b in pairs(buttons) do
  local taken = false
  for _, other in ipairs(Players:GetPlayers()) do
   if other ~= player and other.Team == player.Team and other:GetAttribute("STRIKE_Position") == name then taken = true break end
  end
  b.Active = not taken
  b.Text = name .. (taken and " / TAKEN" or "")
  b.BackgroundColor3 = taken and Color3.fromRGB(60,65,73) or Color3.fromRGB(34,110,83)
 end
end
player:GetAttributeChangedSignal("STRIKE_Position"):Connect(refresh)
task.spawn(function() while gui.Parent do refresh() task.wait(.25) end end)
