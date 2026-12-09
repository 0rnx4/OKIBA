-- knife test: try each way of throwing, one at a time. watch which one throws.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local UIS = game:GetService("UserInputService")

local pg = LP:FindFirstChildOfClass("PlayerGui")

-- gather everything first
local btn2, dispatchFn, actions = nil, nil, nil
do
    local gui = pg and pg:FindFirstChild("MobileButtonsGUI")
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
    if btn2 and typeof(getconnections) == "function" and typeof(debug.getupvalues) == "function" then
        local ev = nil
        pcall(function() ev = btn2.MouseButton1Click end)
        if ev then
            local conns = {}
            pcall(function() conns = getconnections(ev) end)
            for _, c in ipairs(conns) do
                local f = c and c.Function
                if f then
                    local ups = {}
                    pcall(function() ups = debug.getupvalues(f) end)
                    for _, u in pairs(ups) do
                        if typeof(u) == "table" then
                            if typeof(u.TriggerAction) == "function" and not actions then actions = u end
                            if u.GuiButton ~= nil and typeof(u.OnClick) == "function" then
                                local cups = {}
                                pcall(function() cups = debug.getupvalues(u.OnClick) end)
                                for _, cu in pairs(cups) do
                                    if typeof(cu) == "function" then
                                        local src = ""
                                        pcall(function() src = tostring(debug.getinfo(cu).short_src) end)
                                        if string.find(src, "MobileButtonsGui", 1, true) then dispatchFn = cu end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

local methods = {}

methods.A = function()
    if btn2 and typeof(firesignal) == "function" then
        for _ = 1, 30 do firesignal(btn2, "MouseButton1Click") task.wait(0.05) end
        return true
    end
    return false
end

methods.B = function()
    if dispatchFn then
        for _ = 1, 30 do
            pcall(function() dispatchFn("UseToolBegan") end)
            task.wait(0.03)
            pcall(function() dispatchFn("UseToolEnded") end)
            task.wait(0.03)
        end
        return true
    end
    return false
end

methods.C = function()
    if actions and typeof(actions.TriggerAction) == "function" then
        for _ = 1, 30 do pcall(function() actions.TriggerAction("UseTool") end) task.wait(0.05) end
        return true
    end
    return false
end

methods.D = function()
    if actions and typeof(actions.ToggleAction) == "function" then
        for _ = 1, 15 do
            pcall(function() actions.ToggleAction("UseTool", true) end)
            task.wait(0.05)
            pcall(function() actions.ToggleAction("UseTool", false) end)
            task.wait(0.05)
        end
        return true
    end
    return false
end

methods.E = function()
    local char = LP.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        for _ = 1, 30 do pcall(function() tool:Activate() end) task.wait(0.05) end
        return true
    end
    return false
end

local g2 = Instance.new("ScreenGui")
g2.Name = "kt" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(0, 300, 0, 34)
title.Position = UDim2.new(0.5, -150, 0.16, 0)
title.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
title.BackgroundTransparency = 0.15
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 15
title.Font = Enum.Font.BuilderSansBold
title.Text = "ナイフを持って、Aから順に押して"
title.Parent = g2

local names = { A = "A ボタン直接", B = "B 合図", C = "C 使う合図", D = "D 切替合図", E = "E 道具そのまま" }
local order = { "A", "B", "C", "D", "E" }
local busy = false
for i, k in ipairs(order) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 140, 0, 40)
    b.Position = UDim2.new(0.5, -70, 0.16, 44 + (i - 1) * 48)
    b.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.TextSize = 15
    b.Font = Enum.Font.BuilderSansBold
    b.Text = names[k]
    b.Parent = g2
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = b
    b.Activated:Connect(function()
        if busy then return end
        busy = true
        b.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
        local okRun = false
        pcall(function() okRun = methods[k]() end)
        b.Text = names[k] .. (okRun and " 終わり" or " できず")
        b.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
        busy = false
    end)
end

local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.16, 44 + 5 * 48)
close.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 15
close.Text = "閉じる"
close.Parent = g2
close.Activated:Connect(function() g2:Destroy() end)
