-- knife throw rapid (MVS2)
-- like the video: hold the knife, turn it on, and it keeps throwing.
-- tap the button to start / stop. drag the button to move it.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer

local BURST = 4 -- throws per frame (the game has its own limit, extra ones do nothing)

local WORDS = { "knife", "dagger", "blade", "katana", "sword", "kunai", "scythe", "axe", "shank", "shiv" }

local function isKnife(tool)
    if not tool or not tool:IsA("Tool") then return false end
    local n = string.lower(tool.Name)
    for _, w in ipairs(WORDS) do
        if string.find(n, w, 1, true) then return true end
    end
    return false
end

local function throwRemote(tool)
    local found = nil
    pcall(function()
        for _, ch in ipairs(tool:GetDescendants()) do
            if ch:IsA("RemoteEvent") and string.find(string.lower(ch.Name), "throw", 1, true) then
                found = ch
                return
            end
        end
    end)
    return found
end

local on = false
local dead = false

local gui = Instance.new("ScreenGui")
gui.Name = "kr" .. tostring(math.random(1000, 9999))
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
pcall(function() gui.Parent = LP:WaitForChild("PlayerGui") end)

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
btn.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = btn

local function paint()
    btn.Text = on and "連射 ON" or "連射 OFF"
    btn.BackgroundColor3 = on and Color3.fromRGB(120, 30, 30) or Color3.fromRGB(30, 30, 30)
end

-- drag + tap (tap = short touch without moving)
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
            if isKnife(tool) then
                local remote = throwRemote(tool)
                for _ = 1, BURST do
                    if remote then
                        pcall(function() remote:FireServer() end)
                    else
                        pcall(function() tool:Activate() end)
                    end
                end
            end
            task.wait()
        else
            task.wait(0.15)
        end
    end
end)

paint()
