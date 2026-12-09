-- knife rapid (MVS2)
-- presses the game's own throw/stab button from the inside, over and over.
-- tap the on-screen button to start / stop. drag it to move it.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local WORDS = { "knife", "dagger", "blade", "katana", "sword", "kunai", "scythe", "axe", "shank", "shiv" }

local function isKnife(tool)
    if not tool or not tool:IsA("Tool") then return false end
    local n = string.lower(tool.Name)
    for _, w in ipairs(WORDS) do
        if string.find(n, w, 1, true) then return true end
    end
    return false
end

-- find the function the game's own button calls when pressed.
-- it takes "UseToolBegan" / "UseToolEnded" (found by looking inside the button).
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
local dead = false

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
    while not dead do
        if on then
            local char = LP.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            local fn = isKnife(tool) and findPressFn()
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
