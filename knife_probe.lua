-- knife probe 8: find the live knife state machine and its durations.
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

local RS = game:GetService("ReplicatedStorage")
local toolFolder = RS:FindFirstChild("Client") and RS.Client:FindFirstChild("Modules") and RS.Client.Modules:FindFirstChild("Tool")

local targets = {}
if toolFolder then
    for _, d in ipairs(toolFolder:GetDescendants()) do
        if d:IsA("ModuleScript") then table.insert(targets, d) end
    end
end
local tuc = RS:FindFirstChild("Client") and RS.Client:FindFirstChild("Madwork") and RS.Client.Madwork:FindFirstChild("ToolUsageClient")
if tuc then table.insert(targets, tuc) end

local function dumpDeep(label, v, depth)
    add(label .. " = " .. valStr(v))
    if typeof(v) == "table" then
        for k, v2 in pairs(v) do
            if typeof(v2) == "number" or typeof(v2) == "string" or typeof(v2) == "boolean" then
                add("  " .. label .. "." .. tostring(k) .. " = " .. tostring(v2))
            elseif typeof(v2) == "table" and depth > 0 then
                dumpDeep(label .. "." .. tostring(k), v2, depth - 1)
            end
        end
    end
end

local seen = {}
local function scan(label, t, depth)
    if typeof(t) ~= "table" or seen[t] or depth < 0 then return end
    seen[t] = true
    local sd = nil
    pcall(function() sd = rawget(t, "StateDurations") end)
    if sd ~= nil then
        add("== FSM-like at " .. label .. " ==")
        dumpDeep(label .. ".StateDurations", sd, 1)
        for _, k in ipairs({ "State", "CurrentState", "_state", "Current", "Name" }) do
            local v = nil
            pcall(function() v = rawget(t, k) end)
            if v ~= nil then add("  " .. k .. " = " .. valStr(v)) end
        end
    end
    local ir = nil
    pcall(function() ir = rawget(t, "IsReloading") end)
    if ir ~= nil then
        add("== Usage-like at " .. label .. " IsReloading = " .. tostring(ir))
    end
    for k, v in pairs(t) do
        if typeof(v) == "table" then
            scan(label .. "." .. tostring(k), v, depth - 1)
        end
    end
end

for _, m in ipairs(targets) do
    local okReq, res = pcall(function() return require(m) end)
    if okReq and typeof(res) == "table" then
        add("-- module " .. m:GetFullName())
        scan(m.Name, res, 3)
    end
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
