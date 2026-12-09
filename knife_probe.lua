-- knife probe 7 (deep scan): find the code that receives UseTool, and what it holds.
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
local client = RS:FindFirstChild("Client")
add("== modules under Client ==")
local mods = {}
if client then
    for _, d in ipairs(client:GetDescendants()) do
        if d:IsA("ModuleScript") then
            table.insert(mods, d)
            add(d:GetFullName())
        end
    end
end

local function scanFn(label, f)
    if typeof(getconstants) ~= "function" then return end
    local cs = {}
    pcall(function() cs = getconstants(f) end)
    local hit = false
    for _, cv in pairs(cs) do
        if typeof(cv) == "string" and (string.find(cv, "UseTool", 1, true) or string.find(cv, "Throw", 1, true) or string.find(cv, "Reload", 1, true)) then
            hit = true
        end
    end
    if not hit then return end
    add("== HIT " .. label .. " " .. valStr(f))
    for i, cv in pairs(cs) do
        if typeof(cv) == "string" or typeof(cv) == "number" then
            add("  const[" .. tostring(i) .. "] " .. typeof(cv) .. " | " .. tostring(cv))
        end
    end
    if typeof(debug.getupvalues) == "function" then
        local ups = {}
        pcall(function() ups = debug.getupvalues(f) end)
        for i, u in pairs(ups) do
            add("  up[" .. tostring(i) .. "] " .. valStr(u))
        end
    end
end

local function scanTable(label, t, depth, seen)
    if typeof(t) ~= "table" or seen[t] then return end
    seen[t] = true
    for k, v in pairs(t) do
        if typeof(v) == "function" then
            scanFn(label .. "." .. tostring(k), v)
        elseif typeof(v) == "table" and depth > 0 then
            scanTable(label .. "." .. tostring(k), v, depth - 1, seen)
        end
    end
end

add("== scanning module code (takes a few seconds) ==")
for _, m in ipairs(mods) do
    local okReq, res = pcall(function() return require(m) end)
    if okReq and typeof(res) == "table" then
        scanTable(m:GetFullName(), res, 1, {})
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
