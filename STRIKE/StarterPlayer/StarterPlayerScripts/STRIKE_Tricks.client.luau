-- STRIKE | Direct Skill Combos V2
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local CAS=game:GetService("ContextActionService")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local Tween=game:GetService("TweenService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("STRIKE_Actions")
local match=RS:WaitForChild("STRIKE_Match")
local K=Enum.KeyCode
local function allowed()
 return (player:GetAttribute("STRIKE_Position") or "")~=""
  and player:GetAttribute("STRIKE_Role")~="Goalkeeper"
  and not player:GetAttribute("STRIKE_MenuOpen")
  and not player:GetAttribute("STRIKE_ReplayActive")
  and not UIS:GetFocusedTextBox() and not GuiService.MenuIsOpen
  and match:GetAttribute("Phase")=="Playing"
end
local function perform(move)
 local c=player.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 if not allowed() or not h or h.Health<=0 or not c:GetAttribute("STRIKE_HasBall") then return end
 remote:FireServer("Skill",move)
end
local function keyboardMove()
 local w,a,s,d=UIS:IsKeyDown(K.W),UIS:IsKeyDown(K.A),UIS:IsKeyDown(K.S),UIS:IsKeyDown(K.D)
 if UIS:IsKeyDown(K.C) then
  if w and not s then return "Sombrero" end
  if s and not w then return "Juggle" end
  return "Rainbow"
 end
 if UIS:IsKeyDown(K.X) then
  if w and not s then return "Nutmeg" end
  if d and not a then return "Trickster" end
  return "Stepover"
 end
 if UIS:IsKeyDown(K.V) then return "FakeShot" end
 if a and not d then return "Roulette" end
 if d and not a then return "Elastico" end
 if w and not s then return "Heel" end
 if s and not w then return "DragBack" end
 return "Croqueta"
end
local function controllerMove(device)
 if UIS:IsGamepadButtonDown(device,K.DPadLeft) then return "Rainbow" end
 if UIS:IsGamepadButtonDown(device,K.DPadRight) then return "Stepover" end
 if UIS:IsGamepadButtonDown(device,K.DPadDown) then return "FakeShot" end
 local x,y=0,0
 for _,input in ipairs(UIS:GetGamepadState(device)) do
  if input.KeyCode==K.Thumbstick1 then x,y=input.Position.X,input.Position.Y break end
 end
 if Vector2.new(x,y).Magnitude<.35 then return "Croqueta" end
 local sector=math.floor((math.atan2(y,x)+math.pi/8)/(math.pi/4))%8
 local sectors={[0]="Elastico",[1]="Sombrero",[2]="Heel",[3]="Nutmeg",[4]="Roulette",[5]="Trickster",[6]="DragBack",[7]="Juggle"}
 return sectors[sector]
end
local captured=false
CAS:BindActionAtPriority("STRIKE_TrickExecute",function(_,state,input)
 if state==Enum.UserInputState.End or state==Enum.UserInputState.Cancel then
  local was=captured captured=false
  return was and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
 end
 if not allowed() then return Enum.ContextActionResult.Pass end
 if state==Enum.UserInputState.Begin then
  captured=true
  perform(input.KeyCode==K.ButtonB and controllerMove(input.UserInputType) or keyboardMove())
 end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+30,K.Z,K.ButtonB)
UIS.WindowFocusReleased:Connect(function() captured=false end)
-- Touch: each button executes directly. No equipped skill or saved selection.
local gui=Instance.new("ScreenGui")
gui.Name="STRIKE_Tricks" gui.ResetOnSpawn=false gui.DisplayOrder=45 gui.Parent=player:WaitForChild("PlayerGui")
local panel=Instance.new("Frame",gui)
panel.AnchorPoint=Vector2.new(.5,0) panel.Position=UDim2.fromScale(.5,.17) panel.Size=UDim2.fromScale(.76,.44)
panel.BackgroundColor3=Color3.fromRGB(13,23,39) panel.Visible=false panel.BorderSizePixel=0
local limit=Instance.new("UISizeConstraint",panel) limit.MaxSize=Vector2.new(480,250)
local corner=Instance.new("UICorner",panel) corner.CornerRadius=UDim.new(0,12)
local stroke=Instance.new("UIStroke",panel) stroke.Color=Color3.fromRGB(76,99,120)
local title=Instance.new("TextLabel",panel)
title.Size=UDim2.fromScale(1,.16) title.BackgroundTransparency=1 title.Text="QUICK TRICKS / TAP TO PERFORM"
title.Font=Enum.Font.GothamBold title.TextScaled=true title.TextColor3=Color3.fromRGB(193,243,87)
local ts=Instance.new("UITextSizeConstraint",title) ts.MaxTextSize=16
local grid=Instance.new("Frame",panel) grid.BackgroundTransparency=1 grid.Position=UDim2.fromScale(.04,.19) grid.Size=UDim2.fromScale(.92,.76)
local layout=Instance.new("UIGridLayout",grid) layout.CellSize=UDim2.fromScale(.32,.23) layout.CellPadding=UDim2.fromScale(.02,.02) layout.SortOrder=Enum.SortOrder.LayoutOrder
local moves={{"Croqueta","Croqueta"},{"Heel","Heel-to-heel"},{"Roulette","Roulette"},{"Elastico","Elastico"},{"DragBack","Drag back"},{"Rainbow","Rainbow"},{"Stepover","Stepovers"},{"FakeShot","Fake shot"},{"Sombrero","Sombrero"},{"Juggle","Keep-ups"},{"Nutmeg","Nutmeg"},{"Trickster","Trickster"}}
for i,m in ipairs(moves) do
 local b=Instance.new("TextButton",grid) b.LayoutOrder=i b.Text=m[2] b.Font=Enum.Font.GothamBold b.TextScaled=true b.TextColor3=Color3.new(1,1,1) b.BackgroundColor3=Color3.fromRGB(35,53,75) b.BorderSizePixel=0
 local size=Instance.new("UITextSizeConstraint",b) size.MaxTextSize=16
 local c=Instance.new("UICorner",b) c.CornerRadius=UDim.new(0,7)
 b.Activated:Connect(function() panel.Visible=false perform(m[1]) end)
end
local function toggle(_,state)
 if not allowed() then return Enum.ContextActionResult.Pass end
 if state==Enum.UserInputState.Begin then panel.Visible=not panel.Visible end
 return Enum.ContextActionResult.Sink
end
-- No keyboard/gamepad binding for this touch-only action.
if UIS.TouchEnabled then
 CAS:BindAction("STRIKE_QuickTricks",toggle,true)
 CAS:SetTitle("STRIKE_QuickTricks","TRICKS")
 CAS:SetPosition("STRIKE_QuickTricks",UDim2.fromScale(.61,.75))
end
local function refresh()
 local c=player.Character
 local show=allowed() and c~=nil and c:GetAttribute("STRIKE_HasBall")==true
 if not show then panel.Visible=false end
 local b=CAS:GetButton("STRIKE_QuickTricks") if b then b.Visible=show end
end
game:GetService("RunService").RenderStepped:Connect(refresh)
print("STRIKE | DIRECT SKILL COMBOS V2 ACTIVE")
