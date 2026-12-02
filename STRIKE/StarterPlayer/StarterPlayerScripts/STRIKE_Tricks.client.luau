-- STRIKE Trick selector
local P=game:GetService("Players").LocalPlayer
local RS=game:GetService("ReplicatedStorage")
local CAS=game:GetService("ContextActionService")
local UIS=game:GetService("UserInputService")
local remote=RS:WaitForChild("STRIKE_Actions")
local gui=Instance.new("ScreenGui") gui.Name="STRIKE_Tricks" gui.ResetOnSpawn=false gui.DisplayOrder=45 gui.Parent=P:WaitForChild("PlayerGui")
local panel=Instance.new("Frame",gui) panel.AnchorPoint=Vector2.new(.5,.5) panel.Position=UDim2.fromScale(.5,.48) panel.Size=UDim2.fromScale(.8,.62) panel.BackgroundColor3=Color3.fromRGB(13,23,39) panel.Visible=false
local limit=Instance.new("UISizeConstraint",panel) limit.MaxSize=Vector2.new(560,330)
local corner=Instance.new("UICorner",panel) corner.CornerRadius=UDim.new(0,12)
local title=Instance.new("TextLabel",panel) title.Size=UDim2.fromScale(1,.16) title.BackgroundTransparency=1 title.Text="STRIKE / SKILL LAB" title.Font=Enum.Font.GothamBlack title.TextScaled=true title.TextColor3=Color3.fromRGB(193,243,87)
local grid=Instance.new("Frame",panel) grid.BackgroundTransparency=1 grid.Position=UDim2.fromScale(.04,.19) grid.Size=UDim2.fromScale(.92,.76)
local layout=Instance.new("UIGridLayout",grid) layout.CellSize=UDim2.fromScale(.32,.23) layout.CellPadding=UDim2.fromScale(.02,.02)
local moves={{"Stepover","Stepovers"},{"Roulette","Roulette"},{"Elastico","Elastico"},{"Rainbow","Rainbow flick"},{"Heel","Heel-to-heel"},{"FakeShot","Fake shot"},{"DragBack","Drag back"},{"Croqueta","La croqueta"},{"Sombrero","Sombrero"},{"Nutmeg","Nutmeg"},{"Juggle","Keep-ups"},{"Trickster","Trickster spin"}}
local chosen="Croqueta"
local function allowed() return P:GetAttribute("STRIKE_Position")~="" and P:GetAttribute("STRIKE_Position")~=nil and P:GetAttribute("STRIKE_Role")~="Goalkeeper" and not P:GetAttribute("STRIKE_MenuOpen") and not P:GetAttribute("STRIKE_ReplayActive") end
for _,m in ipairs(moves) do
 local b=Instance.new("TextButton",grid) b.Text=m[2] b.Font=Enum.Font.GothamBold b.TextScaled=true b.TextColor3=Color3.new(1,1,1) b.BackgroundColor3=Color3.fromRGB(35,53,75)
 local c=Instance.new("UICorner",b) c.CornerRadius=UDim.new(0,7)
 b.Activated:Connect(function() chosen=m[1] panel.Visible=false title.Text="STRIKE / "..m[2]:upper() end)
end
local function toggle(_,state) if state==Enum.UserInputState.Begin and allowed() then panel.Visible=not panel.Visible end return Enum.ContextActionResult.Sink end
CAS:BindActionAtPriority("STRIKE_TrickSelect",toggle,true,Enum.ContextActionPriority.High.Value+30,Enum.KeyCode.X,Enum.KeyCode.DPadLeft)
CAS:SetTitle("STRIKE_TrickSelect","TRICKS") CAS:SetPosition("STRIKE_TrickSelect",UDim2.fromScale(.48,.64))
CAS:BindActionAtPriority("STRIKE_TrickExecute",function(_,state)
 if not allowed() then return Enum.ContextActionResult.Pass end
 if state==Enum.UserInputState.Begin and not panel.Visible then remote:FireServer("Skill",chosen) end
 return Enum.ContextActionResult.Sink
end,false,Enum.ContextActionPriority.High.Value+30,Enum.KeyCode.Z,Enum.KeyCode.ButtonB)
game:GetService("RunService").RenderStepped:Connect(function()
 local ok=allowed() if not ok then panel.Visible=false end
 local b=CAS:GetButton("STRIKE_TrickSelect") if b then b.Visible=ok end
end)
