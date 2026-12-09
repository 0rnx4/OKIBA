-- knife probe 9: the state machine is held inside function memory. scan there.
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

local found = {}
local function dumpInstance(label, t)
    if found[t] then return end
    found[t] = true
    add("== FOUND at " .. label .. " ==")
    add("  " .. valStr(t))
    for k, v in pairs(t) do
        local tv = typeof(v)
        if tv == "number" or tv == "string" or tv == "boolean" then
            add("  ." .. tostring(k) .. " = " .. tostring(v))
        elseif tv == "table" then
            add("  ." .. tostring(k) .. " = " .. valStr(v))
            for k2, v2 in pairs(v) do
                if typeof(v2) == "number" or typeof(v2) == "string" or typeof(v2) == "boolean" then
                    add("    ." .. tostring(k) .. "." .. tostring(k2) .. " = " .. tostring(v2))
                end
            end
        elseif tv == "Instance" then
            add("  ." .. tostring(k) .. " = " .. valStr(v))
        end
    end
end

local seenT, seenF = {}, {}
local function scanValue(label, v, depth)
    local tv = typeof(v)
    if tv == "table" then
        if seenT[v] then return end
        seenT[v] = true
        local sd, ir = nil, nil
        pcall(function() sd = rawget(v, "StateDurations") end)
        pcall(function() ir = rawget(v, "IsReloading") end)
        if sd ~= nil then dumpInstance(label .. " (FSM)", v) end
        if ir ~= nil then dumpInstance(label .. " (Usage)", v) end
        if depth > 0 then
            for k, v2 in pairs(v) do
                scanValue(label .. "." .. tostring(k), v2, depth - 1)
            end
        end
    elseif tv == "function" then
        if seenF[v] then return end
        seenF[v] = true
        if typeof(debug.getupvalues) == "function" then
            local ups = {}
            pcall(function() ups = debug.getupvalues(v) end)
            for i, u in pairs(ups) do
                scanValue(label .. " up[" .. tostring(i) .. "]", u, 2)
            end
        end
    end
end

local RS = game:GetService("ReplicatedStorage")
local client = RS:FindFirstChild("Client")
local mods = {}
if client then
    for _, d in ipairs(client:GetDescendants()) do
        if d:IsA("ModuleScript") then table.insert(mods, d) end
    end
end
for _, m in ipairs(mods) do
    local okReq, res = pcall(function() return require(m) end)
    if okReq then scanValue(m.Name, res, 3) end
end
add("== done ==")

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
