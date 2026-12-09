-- knife probe 10 (full analysis): watch the knife's state machine live while you throw.
-- run it, then: throw once by hand, wait until you can throw again, throw once more.
local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local out = {}
local t0 = os.clock()
local function add(s) table.insert(out, string.format("%.2f ", os.clock() - t0) .. s) end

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
local dumped = {}
local function dumpInstance(label, t)
    if dumped[t] then return end
    dumped[t] = true
    add("== " .. label .. " ==")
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

-- 1) hook the knife state machine's state changes
local knifeMod = nil
pcall(function()
    knifeMod = require(RS.Client.Modules.Tool.FSM.KnifeFSM)
end)
local fsmClass = nil
if knifeMod and typeof(knifeMod.NewMadFSM) == "function" and typeof(debug.getupvalues) == "function" then
    local ups = {}
    pcall(function() ups = debug.getupvalues(knifeMod.NewMadFSM) end)
    for _, u in pairs(ups) do
        if typeof(u) == "table" and typeof(u.Set) == "function" and typeof(u.ForceSet) == "function" then
            fsmClass = u
        end
    end
end
if fsmClass then
    add("state machine hooked")
    for _, name in ipairs({ "Set", "ForceSet", "RepeatSet" }) do
        local orig = fsmClass[name]
        if typeof(orig) == "function" then
            fsmClass[name] = function(self, ...)
                local args = {}
                for i, v in ipairs({ ... }) do args[#args + 1] = tostring(v) end
                add("FSM " .. name .. "(" .. table.concat(args, ", ") .. ")")
                dumpInstance("FSM instance", self)
                return orig(self, ...)
            end
        end
    end
else
    add("state machine NOT hooked")
end

-- 2) hook the reload start / complete
local bcMod = nil
pcall(function()
    bcMod = require(RS.Client.Madwork.BackpackClient)
end)
local usageClass = nil
local tucMod = nil
pcall(function()
    tucMod = require(RS.Client.Madwork.ToolUsageClient)
end)
if tucMod and typeof(tucMod.NewToolUsage) == "function" and typeof(debug.getupvalues) == "function" then
    local ups = {}
    pcall(function() ups = debug.getupvalues(tucMod.NewToolUsage) end)
    for _, u in pairs(ups) do
        if typeof(u) == "table" and typeof(u.ReloadStart) == "function" then
            usageClass = u
        end
    end
end
if usageClass then
    add("reload hooked")
    for _, name in ipairs({ "ReloadStart", "ReloadComplete", "ReloadCancel", "UseClip" }) do
        local orig = usageClass[name]
        if typeof(orig) == "function" then
            usageClass[name] = function(self, ...)
                add("Usage " .. name)
                return orig(self, ...)
            end
        end
    end
else
    add("reload NOT hooked")
end

local g2 = Instance.new("ScreenGui")
g2.Name = "kp" .. tostring(math.random(1000, 9999))
g2.ResetOnSpawn = false
g2.DisplayOrder = 999
pcall(function() g2.Parent = LP:WaitForChild("PlayerGui") end)
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0.8, 0, 0.44, 0)
lbl.Position = UDim2.new(0.1, 0, 0.2, 0)
lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
lbl.BackgroundTransparency = 0.15
lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
lbl.TextSize = 13
lbl.Font = Enum.Font.Code
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextYAlignment = Enum.TextYAlignment.Top
lbl.Text = "準備OK。手で1回投げて、投げられるようになったらもう1回投げて。そのあと「終わり」を押して"
lbl.Parent = g2
local done = Instance.new("TextButton")
done.Size = UDim2.new(0, 110, 0, 40)
done.Position = UDim2.new(0.5, -55, 0.66, 0)
done.BackgroundColor3 = Color3.fromRGB(120, 30, 30)
done.TextColor3 = Color3.fromRGB(255, 255, 255)
done.TextSize = 15
done.Font = Enum.Font.BuilderSansBold
done.Text = "終わり"
done.Parent = g2
done.Activated:Connect(function()
    local text = "解析結果:\n" .. table.concat(out, "\n")
    lbl.Text = text .. "\n\nコピーした。閉じて貼って"
    pcall(function() if typeof(setclipboard) == "function" then setclipboard(text) end end)
    pcall(function() if typeof(toclipboard) == "function" then toclipboard(text) end end)
end)
local close = Instance.new("TextButton")
close.Size = UDim2.new(0, 80, 0, 36)
close.Position = UDim2.new(0.5, -40, 0.66, 48)
close.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.TextSize = 14
close.Text = "閉じる"
close.Parent = g2
close.Activated:Connect(function() g2:Destroy() end)
