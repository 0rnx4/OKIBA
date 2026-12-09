-- knife probe 12 (damage watch): records each throw, the distance, and any enemy health drop.
-- run it, then test: (1) close enemy manual throw (2) far enemy manual throw (3) script ON close throw.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}
local t0 = os.clock()
local function add(s) table.insert(out, string.format("%.2f ", os.clock() - t0) .. s) end

local RS = game:GetService("ReplicatedStorage")

-- log every throw (clip use)
local tucMod = nil
pcall(function() tucMod = require(RS.Client.Madwork.ToolUsageClient) end)
if tucMod and typeof(tucMod.NewToolUsage) == "function" and typeof(debug.getupvalues) == "function" then
    local ups = {}
    pcall(function() ups = debug.getupvalues(tucMod.NewToolUsage) end)
    for _, u in pairs(ups) do
        if typeof(u) == "table" and typeof(u.UseClip) == "function" and not u.__kpHooked then
            u.__kpHooked = true
            local orig = u.UseClip
            u.UseClip = function(self, ...)
                add("THROW")
                return orig(self, ...)
            end
        end
    end
end

local function myPos()
    local c = LP.Character
    local hrp = c and c:FindFirstChild("HumanoidRootPart")
    return hrp and hrp.Position or nil
end

local lastHealth = {}
task.spawn(function()
    while true do
        local mp = myPos()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local hum = p.Character:FindFirstChildOfClass("Humanoid")
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hum and hrp then
                    local h = hum.Health
                    local prev = lastHealth[p]
                    if prev ~= nil and h < prev then
                        local d = mp and (hrp.Position - mp).Magnitude or -1
                        add(string.format("DAMAGE %s %d -> %d (distance %.0f)", p.Name, prev, h, d))
                    end
                    lastHealth[p] = h
                end
            end
        end
        task.wait(0.1)
    end
end)

local g2 = Instance.new("ScreenGui")
g2.Name = "kp" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0.8, 0, 0.4, 0)
lbl.Position = UDim2.new(0.1, 0, 0.2, 0)
lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lbl.BackgroundTransparency = 0.15
lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
lbl.TextSize = 13
lbl.Font = Enum.Font.Code
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextYAlignment = Enum.TextYAlignment.Top
lbl.Text = "見てる。テストして：\n1 近くの敵に手で投げる\n2 遠くの敵に手で投げる\n3 連射ONで近くの敵に\n終わったら「終わり」"
lbl.Parent = g2
local done = Instance.new("TextButton")
done.Size = UDim2.new(0, 110, 0, 40)
done.Position = UDim2.new(0.5, -55, 0.62, 0)
done.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
done.TextColor3 = Color3.fromRGB(255, 255, 255)
done.TextSize = 15
done.Font = Enum.Font.BuilderSansBold
done.Text = "終わり"
done.Parent = g2
done.Activated:Connect(function()
    local text = "結果:\n" .. table.concat(out, "\n")
    lbl.Text = text .. "\n\nコピーした。閉じて貼って"
    pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) end end)
    pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) end end)
end)
local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.62, 48)
close.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 14
close.Text = "閉じる"
close.Parent = g2
close.Activated:Connect(function() g2:Destroy() end)
