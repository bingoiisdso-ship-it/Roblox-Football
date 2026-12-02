-- STRIKE | Compact pass request control
local Players=game:GetService("Players")
local CAS=game:GetService("ContextActionService")
local UIS=game:GetService("UserInputService")
local RS=game:GetService("ReplicatedStorage")
local Run=game:GetService("RunService")
local player=Players.LocalPlayer
local remote=RS:WaitForChild("STRIKE_Actions")
local state=RS:WaitForChild("STRIKE_Match")
local gui=Instance.new("ScreenGui")
gui.Name="STRIKE_PassCall" gui.ResetOnSpawn=false gui.DisplayOrder=12 gui.Parent=player:WaitForChild("PlayerGui")
local button=Instance.new("TextButton",gui)
button.AnchorPoint=Vector2.new(.5,1) button.Position=UDim2.new(.5,0,1,-74)
button.Size=UDim2.fromOffset(132,36) button.BackgroundColor3=Color3.fromRGB(20,29,37)
button.BackgroundTransparency=.12 button.TextColor3=Color3.fromRGB(231,244,220)
button.Font=Enum.Font.GothamBold button.TextSize=12 button.AutoButtonColor=false
Instance.new("UICorner",button).CornerRadius=UDim.new(0,9)
local stroke=Instance.new("UIStroke",button) stroke.Color=Color3.fromRGB(123,174,115) stroke.Transparency=.4
local nextCall=0
local function available()
 local c=player.Character local h=c and c:FindFirstChildOfClass("Humanoid")
 return h and h.Health>0 and not c:GetAttribute("STRIKE_HasBall") and (player:GetAttribute("STRIKE_Position") or "")~="" and state:GetAttribute("Phase")=="Playing" and not player:GetAttribute("STRIKE_MenuOpen") and not player:GetAttribute("STRIKE_ReplayActive")
end
local function call()
 if not available() or os.clock()<nextCall then return end
 nextCall=os.clock()+2.5 remote:FireServer("PassCall")
end
CAS:BindActionAtPriority("STRIKE_PassCall",function(_,input)
 if not available() or UIS:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
 if input==Enum.UserInputState.Begin then call() end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+20,Enum.KeyCode.Tab)
button.Activated:Connect(call)
Run.RenderStepped:Connect(function()
 button.Visible=not not available()
 local active=(player:GetAttribute("STRIKE_PassCallUntil") or 0)>workspace:GetServerTimeNow()
 button.Text=active and "CALLING FOR PASS..." or os.clock()<nextCall and "PASS REQUESTED" or UIS.TouchEnabled and "PASS TO ME" or "TAB  ·  PASS TO ME"
 button.BackgroundColor3=active and Color3.fromRGB(42,85,53) or Color3.fromRGB(20,29,37)
end)
