-- knife probe 11 (range hunt): find every number that could be the distance limit.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}
local function add(s) table.insert(out, s) end

local RS = game:GetService("ReplicatedStorage")

local function isRangeWord(k)
    local s = string.lower(tostring(k))
    return string.find(s, "range", 1, true) or string.find(s, "dist", 1, true)
        or string.find(s, "reach", 1, true) or string.find(s, "target", 1, true)
        or string.find(s, "max", 1, true) or string.find(s, "radius", 1, true)
end

local seen = {}
local function scan(label, v, depth)
    if typeof(v) ~= "table" or seen[v] or depth < 0 then return end
    seen[v] = true
    for k, v2 in pairs(v) do
        local tv = typeof(v2)
        if tv == "number" then
            if isRangeWord(k) or depth <= 1 then
                add(label .. "." .. tostring(k) .. " = " .. tostring(v2))
            end
        elseif tv == "table" then
            scan(label .. "." .. tostring(k), v2, depth - 1)
        elseif tv == "function" and typeof(debug.getupvalues) == "function" then
            local ups = {}
            pcall(function() ups = debug.getupvalues(v2) end)
            for i, u in pairs(ups) do
                if typeof(u) == "number" and isRangeWord(i) then
                    add(label .. "." .. tostring(k) .. " up[" .. tostring(i) .. "] = " .. tostring(u))
                elseif typeof(u) == "table" then
                    scan(label .. "." .. tostring(k) .. " up[" .. tostring(i) .. "]", u, 1)
                end
            end
        end
    end
end

-- the knife tool object, all of it
local bcMod = nil
pcall(function() bcMod = require(RS.Client.Madwork.BackpackClient) end)
local registry = nil
if bcMod and typeof(debug.getupvalues) == "function" then
    for _, v in pairs(bcMod) do
        if typeof(v) == "function" then
            local ups = {}
            pcall(function() ups = debug.getupvalues(v) end)
            for _, u in pairs(ups) do
                if typeof(u) == "table" then
                    for _, item in pairs(u) do
                        if typeof(item) == "table" and rawget(item, "Usage") ~= nil and rawget(item, "Slot") ~= nil then
                            registry = u
                        end
                    end
                end
            end
        end
    end
end
if registry then
    for id, tool in pairs(registry) do
        if typeof(tool) == "table" then
            local usage = rawget(tool, "Usage")
            local st = typeof(usage) == "table" and rawget(usage, "Settings") or nil
            local tag = "tool " .. tostring(id)
            if typeof(st) == "table" and st.ClipSize == 1 then tag = tag .. " (KNIFE)" end
            add("== " .. tag .. " ==")
            scan(tag, tool, 3)
        end
    end
else
    add("registry not found")
end

-- the target / input modules
for _, path in ipairs({
    { "Client", "Modules", "Tool", "TargetInput" },
    { "Client", "Modules", "UI", "PlatformSupport", "MobilePlayerTargets" },
    { "Client", "Modules", "Tool", "FetchToolResources" },
}) do
    local node = RS
    for _, name in ipairs(path) do node = node and node:FindFirstChild(name) end
    if node then
        local mod = nil
        pcall(function() mod = require(node) end)
        if mod then
            add("== " .. node:GetFullName() .. " ==")
            scan(node.Name, mod, 3)
        end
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
