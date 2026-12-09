-- knife spy: press the throw button once, and this shows exactly what the game calls.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local pg = LP:FindFirstChildOfClass("PlayerGui")
local gui = pg and pg:FindFirstChild("MobileButtonsGUI")
local btn2 = nil
if gui then
    for _, d in ipairs(gui:GetDescendants()) do
        if d.Name == "ButtonText" then
            local t = nil
            pcall(function() t = d.Text end)
            if t == "投げる" or t == "刺す" then
                local b = d
                for _ = 1, 4 do
                    b = b and b.Parent
                    if b and b:IsA("GuiButton") then break end
                end
                btn2 = b
            end
        end
    end
end

local actions = nil
if btn2 and typeof(getconnections) == "function" then
    local ev = nil
    pcall(function() ev = btn2.MouseButton1Click end)
    if ev then
        local conns = {}
        pcall(function() conns = getconnections(ev) end)
        for _, c in ipairs(conns) do
            local f = c and c.Function
            if f and typeof(debug.getupvalues) == "function" then
                local ups = {}
                pcall(function() ups = debug.getupvalues(f) end)
                for _, u in pairs(ups) do
                    if typeof(u) == "table" and typeof(u.TriggerAction) == "function" then
                        actions = u
                    end
                end
            end
        end
    end
end

local g2 = Instance.new("ScreenGui")
g2.Name = "ks" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0.84, 0, 0.5, 0)
lbl.Position = UDim2.new(0.08, 0, 0.22, 0)
lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lbl.BackgroundTransparency = 0.1
lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
lbl.TextSize = 16
lbl.Font = Enum.Font.BuilderSansBold
lbl.TextWrapped = true
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextYAlignment = Enum.TextYAlignment.Top
lbl.Parent = g2
local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.74, 0)
close.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 15
close.Text = "閉じる"
close.Parent = g2
close.Activated:Connect(function() g2:Destroy() end)

if not actions then
    lbl.Text = "失敗：ボタンの中身に届かなかった。試合中・ナイフ持ちか確認して"
else
    local log = {}
    local function wrap(name)
        local orig = actions[name]
        if typeof(orig) ~= "function" then return end
        actions[name] = function(...)
            local parts = {}
            for i, v in ipairs({ ... }) do
                parts[#parts + 1] = tostring(v)
            end
            table.insert(log, name .. "(" .. table.concat(parts, ", ") .. ")")
            return orig(...)
        end
    end
    wrap("TriggerAction")
    wrap("ToggleAction")
    lbl.Text = "準備OK。「投げる」ボタンを1回押して"
    task.spawn(function()
        while #log == 0 and g2.Parent do task.wait(0.2) end
        if not g2.Parent then return end
        local text = "押した結果:\n" .. table.concat(log, "\n")
        lbl.Text = text .. "\n\nコピーしたから、閉じてここに貼って"
        pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) end end)
        pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) end end)
    end)
end
