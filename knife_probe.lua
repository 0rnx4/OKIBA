-- knife probe 4: dig one level deeper into the stab/throw button handler.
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
            local n = 0
            for k in pairs(v) do
                n = n + 1
                if n <= 16 then table.insert(keys, tostring(k)) end
            end
        end)
        return "table keys: " .. table.concat(keys, ", ")
    else
        return t .. " | " .. tostring(v)
    end
end

local function dumpFn(label, f, depth)
    if typeof(f) ~= "function" then add(label .. " is " .. typeof(f)) return end
    local src = "?"
    pcall(function() src = tostring(debug.getinfo(f).short_src) end)
    add(label .. " fn | " .. src)
    if typeof(debug.getupvalues) ~= "function" then return end
    local ups = {}
    pcall(function() ups = debug.getupvalues(f) end)
    for i, u in pairs(ups) do
        add("  up[" .. tostring(i) .. "] " .. valStr(u))
        if depth > 0 and typeof(u) == "function" then
            dumpFn("    sub " .. label .. ".up[" .. tostring(i) .. "]", u, depth - 1)
        end
    end
end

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
                add("button label now: " .. tostring(t) .. " -> " .. (b and b:GetFullName() or "?"))
            end
        end
    end
end

if btn2 and typeof(getconnections) == "function" then
    for _, sig in ipairs({ "MouseButton1Click", "Activated", "InputBegan" }) do
        local ev = nil
        pcall(function() ev = btn2[sig] end)
        if ev then
            local conns = {}
            pcall(function() conns = getconnections(ev) end)
            for ci, c in ipairs(conns) do
                local f = c and c.Function
                if f then
                    add("== " .. sig .. " #" .. ci .. " ==")
                    local ups = {}
                    if typeof(debug.getupvalues) == "function" then
                        pcall(function() ups = debug.getupvalues(f) end)
                    end
                    for i, u in pairs(ups) do
                        add("up[" .. tostring(i) .. "] " .. valStr(u))
                        if typeof(u) == "table" then
                            for _, key in ipairs({ "OnDown", "OnUp", "OnEnter", "_fn_leave", "TriggerAction", "ToggleAction" }) do
                                local v = nil
                                pcall(function() v = u[key] end)
                                if typeof(v) == "function" then
                                    dumpFn("  " .. key, v, 1)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
else
    add("button or getconnections missing")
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
