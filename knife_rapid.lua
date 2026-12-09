-- rapid (MVS2) : knife + gun
-- analysis result: after a shot / throw, the tool's state machine stays in
-- "Fire" / "Throw" for a while, and that wait is the real speed limit.
-- this sets those waits to 0 (and the written reload time too) and keeps pressing.
-- phone: tap the button to start / stop. drag it to move it.

local Players = game:GetService("Players")
local LP = Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

-- 1) capture the tools' state machines by watching their state changes.
-- a new one is made for every match / respawn, so keep them all.
local knifeFSMs, gunFSMs = {}, {}
local latestFSM = nil
local function hookModule(modName, store, sigA, sigB)
    local mod = nil
    pcall(function() mod = require(RS.Client.Modules.Tool.FSM[modName]) end)
    if not mod or typeof(mod.NewMadFSM) ~= "function" or typeof(debug.getupvalues) ~= "function" then return end
    local cls = nil
    local ups = {}
    pcall(function() ups = debug.getupvalues(mod.NewMadFSM) end)
    for _, u in pairs(ups) do
        if typeof(u) == "table" and typeof(u.Set) == "function" and typeof(u.ForceSet) == "function" then
            cls = u
        end
    end
    if not cls or cls.__krHooked then return end
    cls.__krHooked = true
    for _, name in ipairs({ "Set", "ForceSet", "RepeatSet" }) do
        local orig = cls[name]
        if typeof(orig) == "function" then
            cls[name] = function(self, ...)
                if typeof(self) == "table" then
                    local states = rawget(self, "_states")
                    if typeof(states) == "table" and states[sigA] ~= nil and states[sigB] ~= nil then
                        store[self] = true
                        latestFSM = self
                    end
                end
                return orig(self, ...)
            end
        end
    end
end

-- set the wait of one state to 0, wherever it is stored
local function zeroState(states, name)
    local def = states[name]
    if typeof(def) ~= "table" then return end
    if typeof(rawget(def, "Duration")) == "number" then
        def.Duration = 0
        return
    end
    for _, sub in pairs(def) do
        if typeof(sub) == "table" and typeof(rawget(sub, "Duration")) == "number" then
            sub.Duration = 0
        end
    end
end

local function readStateDuration(states, name)
    local def = states[name]
    if typeof(def) ~= "table" then return nil end
    if typeof(rawget(def, "Duration")) == "number" then return def.Duration end
    for _, sub in pairs(def) do
        if typeof(sub) == "table" and typeof(rawget(sub, "Duration")) == "number" then
            return sub.Duration
        end
    end
    return nil
end

local function patchFSMs()
    for fsm in pairs(knifeFSMs) do
        local states = rawget(fsm, "_states")
        if typeof(states) == "table" then
            zeroState(states, "Throw")
            zeroState(states, "Charge")
            zeroState(states, "ChargeHold")
            zeroState(states, "Fire")
            zeroState(states, "Equip")
        end
        local st = rawget(fsm, "State")
        if st == "Throw" or st == "Charge" or st == "ChargeHold" or st == "Fire" then
            pcall(function() fsm.Duration = 0 end)
            pcall(function() fsm.Progress = 1 end)
        end
    end
    for fsm in pairs(gunFSMs) do
        local states = rawget(fsm, "_states")
        if typeof(states) == "table" then
            zeroState(states, "Fire")
            zeroState(states, "Reload")
            zeroState(states, "Equip")
        end
        local st = rawget(fsm, "State")
        if st == "Fire" or st == "Reload" then
            pcall(function() fsm.Duration = 0 end)
            pcall(function() fsm.Progress = 1 end)
        end
    end
end

-- 2) zero the written reload / fire times in every tool's settings, and refill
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

local function patchSettings()
    local reg = findRegistry()
    if not reg then return end
    for _, tool in pairs(reg) do
        if typeof(tool) == "table" then
            local usage = rawget(tool, "Usage")
            if typeof(usage) == "table" then
                local st = rawget(usage, "Settings")
                if typeof(st) == "table" then
                    st.ReloadTime = 0
                    st.FireTime = 0
                    st.EquipTime = 0
                    if rawget(usage, "IsReloading") then
                        pcall(function() usage:ReloadComplete() end)
                        pcall(function() usage.IsReloading = false end)
                    end
                    local clip = rawget(usage, "Clip")
                    local size = st.ClipSize
                    if typeof(clip) == "number" and typeof(size) == "number" and clip < size then
                        pcall(function() usage:SetClipAndAmmo(size, rawget(usage, "Ammo")) end)
                        pcall(function() usage.Clip = size end)
                    end
                end
            end
        end
    end
end

-- 3) the function the game's own button calls when pressed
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
status.Size = UDim2.new(0, 210, 0, 54)
status.Position = UDim2.new(1, -222, 0.5, 30)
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
            status.Position = UDim2.new(btn.Position.X.Scale, btn.Position.X.Offset - 100, btn.Position.Y.Scale, btn.Position.Y.Offset + 54)
        end
    end
end)
UIS.InputEnded:Connect(function(io)
    if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

hookModule("KnifeFSM", knifeFSMs, "Throw", "ChargeHold")
hookModule("GunFSM", gunFSMs, "Fire", "Reload")

task.spawn(function()
    while true do
        if not latestFSM then
            status.Text = "武器の仕組みはまだ捕まってない（武器を出し直すと捕まる）"
        else
            local states = rawget(latestFSM, "_states")
            local line = "状態 " .. tostring(rawget(latestFSM, "State"))
            if typeof(states) == "table" then
                local d1 = readStateDuration(states, "Throw")
                local d2 = readStateDuration(states, "Fire")
                if d1 ~= nil then line = line .. " / 投げの待ち " .. tostring(d1) .. "秒" end
                if d2 ~= nil then line = line .. " / 撃ちの待ち " .. tostring(d2) .. "秒" end
            end
            status.Text = line
        end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while true do
        if on then
            patchFSMs()
            patchSettings()
            local fn = findPressFn()
            if fn then
                pcall(function() fn("UseToolBegan") end)
                task.wait(0.03)
                pcall(function() fn("UseToolEnded") end)
                task.wait(0.03)
            else
                task.wait(0.2)
            end
        else
            task.wait(0.15)
        end
    end
end)

paint()
