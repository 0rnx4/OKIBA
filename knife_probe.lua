-- knife probe 5: list every action name, and look at who receives the attack action.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}
local function add(s) table.insert(out, s) end

local function valStr(v)
    local t = typeof(v)
    if t == "Instance" then
        return "Instance " .. v.ClassName .. " | " .. v:GetFullName()
    elseif t == "function" then
        local src = "?"
        pcall(function() src = tostring(debug.getinfo(v).short_src) end)
        return "function | " .. src
    elseif t == "table" then
        local keys = {}
        pcall(function()
            for k in pairs(v) do table.insert(keys, tostring(k)) end
        end)
        table.sort(keys)
        return "table keys: " .. table.concat(keys, ", ")
    else
        return t .. " | " .. tostring(v)
    end
end

-- reach the actions table through the stab/throw button, same path as before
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

local registry, triggerFn = nil, nil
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
                        triggerFn = u.TriggerAction
                        local tups = {}
                        pcall(function() tups = debug.getupvalues(triggerFn) end)
                        for _, tu in pairs(tups) do
                            if typeof(tu) == "table" and (tu.Primary ~= nil or tu.Use ~= nil) then
                                registry = tu
                            end
                        end
                    end
                end
            end
        end
    end
end

if registry then
    add("== all actions ==")
    local names = {}
    for k in pairs(registry) do table.insert(names, tostring(k)) end
    table.sort(names)
    for _, n in ipairs(names) do add("action: " .. n) end

    add("== attack-like actions, inside ==")
    for _, n in ipairs(names) do
        local ln = string.lower(n)
        if string.find(ln, "primary", 1, true) or string.find(ln, "throw", 1, true) or string.find(ln, "second", 1, true)
            or string.find(ln, "attack", 1, true) or string.find(ln, "fire", 1, true) or string.find(ln, "stab", 1, true) then
            local v = registry[n]
            add(n .. " -> " .. valStr(v))
            if typeof(v) == "table" then
                for k2, v2 in pairs(v) do
                    add("  ." .. tostring(k2) .. " = " .. valStr(v2))
                    if typeof(v2) == "Instance" and v2:IsA("BindableEvent") and typeof(getconnections) == "function" then
                        local conns = {}
                        pcall(function() conns = getconnections(v2.Event) end)
                        for ci, c in ipairs(conns) do
                            local f = c and c.Function
                            if f then
                                add("    recv #" .. ci .. " " .. valStr(f))
                                if typeof(debug.getupvalues) == "function" then
                                    local ups = {}
                                    pcall(function() ups = debug.getupvalues(f) end)
                                    for i, u in pairs(ups) do
                                        add("      up[" .. tostring(i) .. "] " .. valStr(u))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
else
    add("actions table not found")
end

local text = table.concat(out, "\n")
local ok = false
pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) ok = true end end)
pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) ok = true end end)

local g2 = Instance.new("ScreenGui")
g2.Name = "kp" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)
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
lbl.Parent = g2
local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.82, 0)
close.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 15
close.Text = "閉じる"
close.Parent = g2
close.Activated:Connect(function() g2:Destroy() end)
