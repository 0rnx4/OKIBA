-- knife probe 2: run IN A MATCH, knife in hand. copies what it finds so it can be pasted back.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}
local function add(s) table.insert(out, s) end

add("== all remotes in ReplicatedStorage ==")
local RS = game:GetService("ReplicatedStorage")
for _, d in ipairs(RS:GetDescendants()) do
    if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") or d:IsA("BindableFunction") then
        add(d.ClassName .. " | " .. d:GetFullName())
    end
end

add("== scripts with weapon-like names ==")
for _, root in ipairs({ LP:FindFirstChildOfClass("PlayerScripts"), game:GetService("StarterPlayer") }) do
    if root then
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("LocalScript") or d:IsA("ModuleScript") then
                local n = string.lower(d.Name)
                if string.find(n, "weapon", 1, true) or string.find(n, "combat", 1, true) or string.find(n, "knife", 1, true)
                    or string.find(n, "tool", 1, true) or string.find(n, "input", 1, true) or string.find(n, "action", 1, true)
                    or string.find(n, "gun", 1, true) or string.find(n, "melee", 1, true) then
                    add(d.ClassName .. " | " .. d:GetFullName())
                end
            end
        end
    end
end

add("== throw / stab buttons and what they call ==")
local pg = LP:FindFirstChildOfClass("PlayerGui")
local function dumpBtn(b)
    add("BTN | " .. b:GetFullName())
    if typeof(getconnections) == "function" then
        for _, sig in ipairs({ "Activated", "MouseButton1Click", "InputBegan" }) do
            local ev = nil
            pcall(function() ev = b[sig] end)
            if ev then
                local conns = {}
                pcall(function() conns = getconnections(ev) end)
                for _, c in ipairs(conns) do
                    local src = "?"
                    pcall(function()
                        local info = debug.getinfo(c.Function)
                        src = tostring(info and (info.short_src or info.source))
                    end)
                    add("  conn " .. sig .. " -> " .. src)
                end
            end
        end
    else
        add("  (getconnections not available)")
    end
end
if pg then
    for _, d in ipairs(pg:GetDescendants()) do
        local t = nil
        pcall(function() t = d.Text end)
        if t == "投げる" or t == "刺す" then
            dumpBtn(d)
        end
    end
end

add("== knife tool ==")
local char = LP.Character
local tool = char and char:FindFirstChildOfClass("Tool")
add("TOOL: " .. (tool and tool.Name or "none"))
if tool then
    for _, d in ipairs(tool:GetDescendants()) do
        add(d.ClassName .. " | " .. d.Name)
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
lbl.Text = (ok and "コピーできた。閉じてここに貼って\n" or "コピーできなかった。スクショして\n") .. text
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
