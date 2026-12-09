-- knife watch: run it, then throw ONCE by hand.
-- it records everything that changes after the throw, so the reload's hiding place shows up.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local log = {}
local t0 = os.clock()
local function stamp()
    return string.format("%.2f", os.clock() - t0)
end
local function add(s) table.insert(log, stamp() .. " " .. s) end

local function snapAttrs(inst, label, store)
    if not inst then return end
    local attrs = {}
    pcall(function() attrs = inst:GetAttributes() end)
    for k, v in pairs(attrs) do
        local key = label .. " attr " .. tostring(k)
        local val = tostring(v)
        if store[key] ~= val then
            if store[key] ~= nil then add(key .. ": " .. store[key] .. " -> " .. val) end
            store[key] = val
        end
    end
    for key in pairs(store) do
        if string.sub(key, 1, #label) == label and attrs[string.sub(key, #label + 7)] == nil then
            -- removed attribute
        end
    end
end

local function snapKids(inst, label, store)
    if not inst then return end
    local now = {}
    for _, c in ipairs(inst:GetChildren()) do
        now[c.Name .. "|" .. c.ClassName] = true
    end
    for k in pairs(now) do
        if not store[k] then add(label .. " + " .. k) end
    end
    for k in pairs(store) do
        if not now[k] then add(label .. " - " .. k) end
    end
    return now
end

local g2 = Instance.new("ScreenGui")
g2.Name = "kw" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0.84, 0, 0.5, 0)
lbl.Position = UDim2.new(0.08, 0, 0.22, 0)
lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lbl.BackgroundTransparency = 0.1
lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
lbl.TextSize = 15
lbl.Font = Enum.Font.BuilderSansBold
lbl.TextWrapped = true
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextYAlignment = Enum.TextYAlignment.Top
lbl.Text = "見てる。今すぐ投げるボタンを1回押して（8秒間）"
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

task.spawn(function()
    local store = {}
    local kidsChar, kidsTool = {}, {}
    local char = LP.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    snapAttrs(LP, "player", store)
    snapAttrs(char, "char", store)
    snapAttrs(tool, "tool", store)
    snapAttrs(hum, "hum", store)
    kidsChar = snapKids(char, "char", kidsChar) or {}
    kidsTool = snapKids(tool, "tool", kidsTool) or {}
    local endAt = os.clock() + 8
    while os.clock() < endAt and g2.Parent do
        char = LP.Character
        tool = char and char:FindFirstChildOfClass("Tool")
        hum = char and char:FindFirstChildOfClass("Humanoid")
        snapAttrs(LP, "player", store)
        snapAttrs(char, "char", store)
        snapAttrs(tool, "tool", store)
        snapAttrs(hum, "hum", store)
        kidsChar = snapKids(char, "char", kidsChar) or kidsChar
        kidsTool = snapKids(tool, "tool", kidsTool) or kidsTool
        task.wait(0.05)
    end
    if not g2.Parent then return end
    if #log == 0 then table.insert(log, "(no changes seen)") end
    local text = "投げた後の変化:\n" .. table.concat(log, "\n")
    lbl.Text = text .. "\n\nコピーした。閉じて貼って"
    pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) end end)
    pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) end end)
end)
