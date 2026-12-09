-- knife rapid (MVS2)
-- the knife has 1 throw, then a 1.5s reload written in its own settings.
-- this sets that reload time to 0 and keeps pressing for you.
-- tap the on-screen button to start / stop. drag it to move it.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")

-- find the game's tool list (every tool, with its reload settings inside)
local registry = nil
local function findRegistry()
    if registry then return registry end
    local bc = RS:FindFirstChild("Client") and RS.Client:FindFirstChild("Madwork") and RS.Client.Madwork:FindFirstChild("BackpackClient")
    if not bc or typeof(debug.getupvalues) ~= "function" then return nil end
    local mod = nil
    pcall(function() mod = require(bc) end)
    if typeof(mod) ~= "table" then return nil end
    for _, v in pairs(mod) do
        if typeof(v) == "function" then
            local ups = {}
            pcall(function() ups = debug.getupvalues(v) end)
            for _, u in pairs(ups) do
                if typeof(u) == "table" then
                    for _, item in pairs(u) do
                        if typeof(item) == "table" and rawget(item, "Usage") ~= nil and rawget(item, "Slot") ~= nil then
                            registry = u
                            return registry
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- remove the reload from every tool that has one, and refill the one in hand
local function patchTools()
    local reg = findRegistry()
    if not reg then return nil end
    local equipped = nil
    for _, tool in pairs(reg) do
        if typeof(tool) == "table" then
            local usage = rawget(tool, "Usage")
            if typeof(usage) == "table" then
                local st = rawget(usage, "Settings")
                if typeof(st) == "table" then
                    st.ReloadTime = 0
                    st.FireTime = 0
                    st.EquipTime = 0
                end
                if rawget(usage, "IsReloading") then
                    pcall(function() usage:ReloadComplete() end)
                    pcall(function() usage.IsReloading = false end)
                end
                local clip, size = rawget(usage, "Clip"), nil
                if typeof(st) == "table" then size = st.ClipSize end
                if typeof(clip) == "number" and typeof(size) == "number" and clip < size then
                    pcall(function() usage.Clip = size end)
                end
            end
            if rawget(tool, "Equipped") then equipped = tool end
        end
    end
    return equipped
end

-- find the function the game's own button calls when pressed
local pressFn = nil
local function findPressFn()
    if pressFn then return pressFn end
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local gui = pg and pg:FindFirstChild("MobileButtonsGUI")
    if not gui then return nil end
    local btn = nil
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
                btn = b
            end
        end
    end
    if not btn or typeof(getconnections) ~= "function" or typeof(debug.getupvalues) ~= "function" then return nil end
    local ev = nil
    pcall(function() ev = btn.MouseButton1Click end)
    if not ev then return nil end
    local conns = {}
    pcall(function() conns = getconnections(ev) end)
    for _, c in ipairs(conns) do
        local f = c and c.Function
        if f then
            local ups = {}
            pcall(function() ups = debug.getupvalues(f) end)
            for _, u in pairs(ups) do
                if typeof(u) == "table" and u.GuiButton ~= nil and typeof(u.OnClick) == "function" then
                    local cups = {}
                    pcall(function() cups = debug.getupvalues(u.OnClick) end)
                    for _, cu in pairs(cups) do
                        if typeof(cu) == "function" then
                            local src = ""
                            pcall(function() src = tostring(debug.getinfo(cu).short_src) end)
                            if string.find(src, "MobileButtonsGui", 1, true) then
                                pressFn = cu
                                return pressFn
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local on = false

local gui2 = Instance.new("ScreenGui")
gui2.Name = "kr" .. tostring(math.random(1000, 9999))
gui2.ResetOnSpawn = false
gui2.DisplayOrder = 999
pcall(function() gui2.Parent = LP:WaitForChild("PlayerGui") end)

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 92, 0, 44)
btn.Position = UDim2.new(1, -104, 0.5, -22)
btn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
btn.BackgroundTransparency = 0.25
btn.TextColor3 = Color3.fromRGB(255, 255, 255)
btn.TextSize = 15
btn.Font = Enum.Font.BuilderSansBold
btn.Text = "連射 OFF"
btn.AutoButtonColor = true
btn.Parent = gui2
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = btn

local function paint()
    btn.Text = on and "連射 ON" or "連射 OFF"
    btn.BackgroundColor3 = on and Color3.fromRGB(120, 30, 30) or Color3.fromRGB(30, 30, 30)
end

local dragging, dragStart, btnStart, moved = false, nil, nil, false
btn.InputBegan:Connect(function(io)
    if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging, moved = true, false
        dragStart, btnStart = io.Position, btn.Position
        io.Changed:Connect(function()
            if io.UserInputState == Enum.UserInputState.End then
                dragging = false
                if not moved then
                    on = not on
                    paint()
                end
            end
        end)
    end
end)
game:GetService("UserInputService").InputChanged:Connect(function(io)
    if dragging and (io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = io.Position - dragStart
        if math.abs(d.X) > 6 or math.abs(d.Y) > 6 then moved = true end
        if moved then
            btn.Position = UDim2.new(btnStart.X.Scale, btnStart.X.Offset + d.X, btnStart.Y.Scale, btnStart.Y.Offset + d.Y)
        end
    end
end)

task.spawn(function()
    while true do
        if on then
            local tool = patchTools()
            local fn = findPressFn()
            if tool and fn then
                pcall(function() fn("UseToolBegan") end)
                task.wait(0.03)
                pcall(function() fn("UseToolEnded") end)
                task.wait(0.03)
            else
                task.wait(0.25)
            end
        else
            task.wait(0.15)
        end
    end
end)

paint()
