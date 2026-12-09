-- knife rapid (MVS2)
-- the knife has 1 throw, then a 1.5s reload written in its own settings.
-- this sets that reload time to 0 and keeps pressing for you.
-- phone: tap the button to start / stop. drag it to move it.
-- the small text under the button shows what is happening inside.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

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

local function knifeTool()
    local reg = findRegistry()
    if not reg then return nil end
    local equipped, knife = nil, nil
    for _, tool in pairs(reg) do
        if typeof(tool) == "table" then
            local usage = rawget(tool, "Usage")
            if typeof(usage) == "table" then
                local st = rawget(usage, "Settings")
                if typeof(st) == "table" and st.ClipSize == 1 then knife = tool end
            end
            if rawget(tool, "Equipped") then equipped = tool end
        end
    end
    return equipped or knife, knife
end

-- remove the reload, refill, and end any reload already running
local function patchTool(tool)
    if typeof(tool) ~= "table" then return end
    local usage = rawget(tool, "Usage")
    if typeof(usage) ~= "table" then return end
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
    local clip = rawget(usage, "Clip")
    local size = typeof(st) == "table" and st.ClipSize or nil
    if typeof(clip) == "number" and typeof(size) == "number" and clip < size then
        local ammo = rawget(usage, "Ammo")
        pcall(function() usage:SetClipAndAmmo(size, ammo) end)
        pcall(function() usage.Clip = size end)
    end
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
btn.Size = UDim2.new(0, 110, 0, 48)
btn.Position = UDim2.new(1, -122, 0.5, -24)
btn.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
btn.BackgroundTransparency = 0.2
btn.TextColor3 = Color3.fromRGB(255, 255, 255)
btn.TextSize = 17
btn.Font = Enum.Font.BuilderSansBold
btn.Text = "連射 OFF"
btn.Active = true
btn.AutoButtonColor = true
btn.Parent = gui2
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = btn

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 190, 0, 54)
status.Position = UDim2.new(1, -202, 0.5, 30)
status.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
status.BackgroundTransparency = 0.35
status.TextColor3 = Color3.fromRGB(255, 255, 255)
status.TextSize = 13
status.Font = Enum.Font.BuilderSans
status.TextWrapped = true
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "…"
status.Parent = gui2
local corner2 = Instance.new("UICorner")
corner2.CornerRadius = UDim.new(0, 8)
corner2.Parent = status

local function paint()
    btn.Text = on and "連射 ON" or "連射 OFF"
    btn.BackgroundColor3 = on and Color3.fromRGB(120, 30, 30) or Color3.fromRGB(30, 30, 30)
end

btn.Activated:Connect(function()
    on = not on
    paint()
end)

local dragging, dragStart, btnStart, moved = false, nil, nil, false
btn.InputBegan:Connect(function(io)
    if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging, moved = true, false
        dragStart, btnStart = io.Position, btn.Position
    end
end)
UIS.InputChanged:Connect(function(io)
    if dragging and (io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = io.Position - dragStart
        if math.abs(d.X) > 8 or math.abs(d.Y) > 8 then moved = true end
        if moved then
            btn.Position = UDim2.new(btnStart.X.Scale, btnStart.X.Offset + d.X, btnStart.Y.Scale, btnStart.Y.Offset + d.Y)
            status.Position = UDim2.new(btn.Position.X.Scale, btn.Position.X.Offset - 80, btn.Position.Y.Scale, btn.Position.Y.Offset + 54)
        end
    end
end)
UIS.InputEnded:Connect(function(io)
    if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

-- status line: always shows what the knife's numbers are right now
task.spawn(function()
    while true do
        local tool, knife = knifeTool()
        local target = knife or tool
        if not target then
            status.Text = "道具が見つからない（試合中・ナイフ持ちで）"
        else
            local usage = rawget(target, "Usage")
            local st = typeof(usage) == "table" and rawget(usage, "Settings") or nil
            if typeof(st) == "table" then
                status.Text = string.format("リロード %s秒 / 残り %s / リロード中 %s",
                    tostring(st.ReloadTime), tostring(rawget(usage, "Clip")),
                    rawget(usage, "IsReloading") and "はい" or "いいえ")
            else
                status.Text = "ナイフの設定がまだ出てない"
            end
        end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while true do
        if on then
            local tool, knife = knifeTool()
            patchTool(knife)
            patchTool(tool)
            local fn = findPressFn()
            if fn then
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
