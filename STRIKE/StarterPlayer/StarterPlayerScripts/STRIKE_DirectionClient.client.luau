-- STRIKE | Unified direction controller
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local connection
local function setup(char)
 if connection then connection:Disconnect() connection = nil end
 local root = char:WaitForChild("HumanoidRootPart",10)
 local hum = char:WaitForChild("Humanoid",10)
 if not root or not hum or player.Character ~= char then return end
 for _, name in ipairs({"STRIKE_TurnOrientation","STRIKE_TurnAttachment"}) do
  local old = root:FindFirstChild(name)
  if old then old:Destroy() end
 end
 hum.AutoRotate = false
 local attachment = Instance.new("Attachment")
 attachment.Name = "STRIKE_TurnAttachment"
 attachment.Parent = root
 local align = Instance.new("AlignOrientation")
 align.Name = "STRIKE_TurnOrientation"
 align.Mode = Enum.OrientationAlignmentMode.OneAttachment
 align.Attachment0 = attachment
 align.Responsiveness = 35
 align.MaxTorque = 1000000
 align.MaxAngularVelocity = 25
 align.Parent = root
 local function flat(v) return Vector3.new(v.X,0,v.Z) end
 local direction = flat(root.CFrame.LookVector).Unit
 local wasDisabled = true
 connection = RunService.PreSimulation:Connect(function(dt)
  if player.Character ~= char or not root.Parent then return end
  local disabled = player:GetAttribute("STRIKE_ReplayActive") or hum.Health <= 0 or root.Anchored or char:GetAttribute("STRIKE_Diving") or char:GetAttribute("STRIKE_Ragdolled") or char:GetAttribute("STRIKE_MovementLocked")
  if disabled then align.Enabled = false wasDisabled = true return end
  hum.AutoRotate = false
  if wasDisabled then
   local facing = flat(root.CFrame.LookVector)
   if facing.Magnitude > .001 then direction = facing.Unit end
   wasDisabled = false
  end
  local camera = workspace.CurrentCamera
  local locked = player:GetAttribute("STRIKE_MouseLocked") == true and not UIS:GetFocusedTextBox()
  local desired = locked and camera and flat(camera.CFrame.LookVector) or flat(hum.MoveDirection)
  local restartDirection=char:GetAttribute("STRIKE_RestartDirection")
  if typeof(restartDirection)=="Vector3" then desired=flat(restartDirection) end
  local pickupDirection = char:GetAttribute("STRIKE_PickupDirection")
  if char:GetAttribute("STRIKE_PickupAt") and typeof(pickupDirection)=="Vector3" then desired=flat(pickupDirection) end
  local puntAt = char:GetAttribute("STRIKE_PuntAt")
  local puntDirection = char:GetAttribute("STRIKE_PuntDirection")
  if typeof(puntAt)=="number" and workspace:GetServerTimeNow()-puntAt<.84 and typeof(puntDirection)=="Vector3" then desired=flat(puntDirection) end
  if desired.Magnitude > .001 then
   desired = desired.Unit
   local angle = math.atan2(direction:Cross(desired).Y,direction:Dot(desired))
   direction = CFrame.fromAxisAngle(Vector3.yAxis,angle*(1-math.exp(-(locked and 24 or 14)*dt))):VectorToWorldSpace(direction)
  end
  align.CFrame = CFrame.lookAt(Vector3.zero,direction)
  align.Enabled = true
 end)
end
player.CharacterRemoving:Connect(function()
 if connection then connection:Disconnect() connection = nil end
end)
player.CharacterAdded:Connect(setup)
if player.Character then task.spawn(setup,player.Character) end
