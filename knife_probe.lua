-- knife probe: run while holding the knife. copies what it finds so it can be pasted back.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}

local function add(s) table.insert(out, s) end

local char = LP.Character
local tool = char and char:FindFirstChildOfClass("Tool")
if not tool then
    local bp = LP:FindFirstChildOfClass("Backpack")
    tool = bp and bp:FindFirstChildOfClass("Tool")
end
add("TOOL: " .. (tool and tool.Name or "none"))
if tool then
    add("-- tool inside --")
    for _, d in ipairs(tool:GetDescendants()) do
        add(d.ClassName .. " | " .. d.Name)
    end
    add("-- tool values --")
    for k, v in pairs(tool:GetAttributes()) do
        add("attr " .. tostring(k) .. " = " .. tostring(v))
    end
end

add("-- throw/knife named remotes in ReplicatedStorage --")
local RS = game:GetService("ReplicatedStorage")
for _, d in ipairs(RS:GetDescendants()) do
    if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") or d:IsA("BindableFunction") then
        local n = string.lower(d.Name)
        if string.find(n, "throw", 1, true) or string.find(n, "knife", 1, true) or string.find(n, "stab", 1, true) then
            add(d.ClassName .. " | " .. d:GetFullName())
        end
    end
end

add("-- buttons --")
local pg = LP:FindFirstChildOfClass("PlayerGui")
if pg then
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiButton") then
            local t = ""
            pcall(function() t = d.Text end)
            if t ~= "" then add("BTN " .. d:GetFullName() .. " | " .. t) end
        end
    end
end

local text = table.concat(out, "\n")
local ok = false
pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) ok = true end end)
pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) ok = true end end)

local gui = Instance.new("ScreenGui")
gui.Name = "kp" .. tostring(math.random(1000, 9999))
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
pcall(function() gui.Parent = LP:WaitForChild("PlayerGui") end)
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0.8, 0, 0.6, 0)
lbl.Position = UDim2.new(0.1, 0, 0.2, 0)
lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lbl.BackgroundTransparency = 0.15
lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
lbl.TextSize = 13
lbl.Font = Enum.Font.Code
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextYAlignment = Enum.TextYAlignment.Top
lbl.Text = (ok and "コピーできた。この画面を閉じて貼って\n" or "コピーできなかった。スクショして\n") .. text
lbl.Parent = gui
local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.82, 0)
close.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 15
close.Text = "閉じる"
close.Parent = gui
close.Activated:Connect(function() gui:Destroy() end)
