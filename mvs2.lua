local Env = (typeof(getgenv) == "function" and getgenv()) or _G
local function FindCtl()
    for _, v in pairs(Env) do
        if typeof(v) == "table" and typeof(v.Settings) == "table" and typeof(v.Runtime) == "table" and not v.Runtime.dead then return v end
    end
    return nil
end
local PrevCtl = FindCtl()
if PrevCtl and PrevCtl.Unload then pcall(PrevCtl.Unload) end
local function CRef(x)
    if typeof(cloneref) == "function" then
        local ok, r = pcall(cloneref, x)
        if ok and r then return r end
    end
    return x
end
local Players = CRef(game:GetService("Players"))
local RunService = CRef(game:GetService("RunService"))
local UserInputService = CRef(game:GetService("UserInputService"))
local TweenService = CRef(game:GetService("TweenService"))
local HttpService = CRef(game:GetService("HttpService"))
local Stats = CRef(game:GetService("Stats"))
local Workspace = CRef(game:GetService("Workspace"))
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.2)
    LocalPlayer = Players.LocalPlayer
end
local Mouse = nil
pcall(function() Mouse = LocalPlayer:GetMouse() end)
local S = {
    silent = true,
    silentMouse = true,
    silentRay = true,
    silentCamRay = true,
    mouseBend = false,
    fireGate = true,
    weaponMode = "Auto",
    knifeSpeed = 130,
    knifeDrop = 50,
    gunTravel = 0.03,
    priority = "Screen",
    maxDist = 800,
    maxBend = 0,
    trigger = false,
    multiFire = false,
    triggerDelay = 0,
    triggerCooldown = 380,
    instantFire = true,
    triggerRange = 300,
    triggerThrow = false,
    spinBot = false,
    spinSpeed = 720,
    stabRange = 14,
    espRoleColor = true,
    fov = 140,
    showFov = true,
    showLine = false,
    prediction = true,
    predAmount = 0.08,
    pingComp = true,
    targetMode = "Closest",
    sticky = false,
    ffCheck = true,
    airTorso = true,
    fitRecent = true,
    wallCheck = true,
    teamCheck = true,
    resolver = true,
    esp = true,
    espChams = true,
    espName = true,
    espHealth = true,
    espDistance = true,
    espColor = "Red",
    espSkeleton = false,
    espBoxStyle = "Corner",
    espHeadDot = false,
    espArrows = true,
    espTargetCol = true,
    espOutline = true,
    espVisCol = true,
    showFpsHud = false,
    espMaxDist = 800,
    fpsBoost = false,
    guiKey = "RightShift",
}
local R = {
    dead = false,
    charDead = true,
    target = nil,
    part = nil,
    pos = nil,
    rawPos = nil,
    aimPoint = Vector2.new(0, 0),
    inputs = {},
    inputDown = false,
    myClass = nil,
    classCache = {},
    velCache = {},
    visCache = {},
    bboxCache = {},
    targetSince = 0,
    targetKey = math.huge,
    holdUntil = 0,
    lastTrigger = 0,
    triggerPulse = 0,
    espFrame = 0,
    selfRay = false,
    hookMouse = false,
    hookRay = false,
    conns = {},
    charConns = {},
    espObjs = {},
    partsCache = {},
    teamCache = {},
    classTool = {}, classKids = {}, espFailP = {},
    className = {},
    myTeamKey = "",
    rootCache = setmetatable({}, { __mode = "k" }),
    stickyEnt = {},
    emptyParts = {},
    cmpFn = function(a, b) return a.key < b.key end,
    playerList = nil,
    playerListAt = 0,
    dtEma = 1 / 60,
    loadTier = 0,
    visTtl = 0.1,
    rayMax = 3,
}

local NameRng = Random.new()
local NameChars = "abcdefghijklmnopqrstuvwxyz0123456789"
local function RName()
    local out = {}
    for i = 1, 12 do
        local n = NameRng:NextInteger(1, #NameChars)
        out[i] = string.sub(NameChars, n, n)
    end
    return table.concat(out)
end
local CTL = { Settings = S, Runtime = R, Unload = function() R.dead = true end }
local CTLKey = RName()
Env[CTLKey] = CTL
CTL.Key = CTLKey
local function Conn(c)
    R.conns[#R.conns + 1] = c
    return c
end
local function CharConn(p, c)
    local t = R.charConns[p]
    if not t then t = {} R.charConns[p] = t end
    t[#t + 1] = c
    return c
end
local function Cam()
    return Workspace.CurrentCamera
end
local PingCache = { v = 60, at = 0 }
local function PingMs()
    local now = os.clock()
    if now - PingCache.at < 0.5 then return PingCache.v end
    PingCache.at = now
    local v = nil
    pcall(function() v = LocalPlayer:GetNetworkPing() * 1000 end)
    if not v or v <= 0 then
        pcall(function()
            local item = Stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
            if item then v = item:GetValue() end
        end)
    end
    if v and v > 0 and v < 2000 then PingCache.v = PingCache.v * 0.6 + v * 0.4 end
    return PingCache.v
end
local KNIFE_WORDS = { "knife", "dagger", "blade", "katana", "sword", "kunai", "scythe", "axe", "shank", "shiv" }
local GUN_WORDS = { "gun", "revolver", "pistol", "sheriff", "blaster", "rifle", "shooter" }
local function NameHas(n, words)
    local low = string.lower(n)
    for _, w in ipairs(words) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end
local function ToolClass(tool)
    if not tool or not tool:IsA("Tool") then return nil end
    if NameHas(tool.Name, KNIFE_WORDS) then return "Knife" end
    if NameHas(tool.Name, GUN_WORDS) then return "Gun" end
    for _, ch in ipairs(tool:GetChildren()) do
        if NameHas(ch.Name, KNIFE_WORDS) then return "Knife" end
        if NameHas(ch.Name, GUN_WORDS) then return "Gun" end
    end
    return nil
end
local function CharOf(p)
    local ok, c = pcall(function() return p.Character end)
    if ok then return c end
    return nil
end
local function PlayerList()
    local now = os.clock()
    if R.playerList and now - R.playerListAt < 0.3 then return R.playerList end
    R.playerList = Players:GetPlayers()
    R.playerListAt = now
    return R.playerList
end
local function RefreshClasses()
    local lt, lc, la = nil, nil, nil
    pcall(function() lt = LocalPlayer.Team end)
    pcall(function() lc = LocalPlayer.TeamColor end)
    pcall(function() la = LocalPlayer:GetAttribute("Team") end)
    local tkey = tostring(lt) .. "/" .. tostring(lc) .. "/" .. tostring(la)
    if tkey ~= R.myTeamKey then
        R.myTeamKey = tkey
        R.teamCache = {}
    end
    for _, p in ipairs(PlayerList()) do
        local char = CharOf(p)
        local tool = nil
        if char then pcall(function() tool = char:FindFirstChildOfClass("Tool") end) end
        local kids = nil
        if tool then pcall(function()
            local nm = {}
            for _, ch in ipairs(tool:GetChildren()) do nm[#nm + 1] = ch.Name end
            kids = table.concat(nm, "|")
        end) end
        if R.classTool[p] ~= tool or R.className[p] ~= (tool and tool.Name or nil) or R.classKids[p] ~= kids then
            R.classTool[p] = tool
            R.className[p] = tool and tool.Name or nil
            R.classKids[p] = kids
            local cls = tool and ToolClass(tool) or nil
            if p == LocalPlayer then R.myClass = cls else R.classCache[p] = cls end
        end
    end
end
local function IsEnemy(p)
    if p == LocalPlayer then return false end
    if not S.teamCheck then return true end
    local tc = R.teamCache[p]
    if tc and tc.key == R.myTeamKey then
        local vt, vc, va = nil, nil, nil
        pcall(function() vt = p.Team end)
        pcall(function() vc = p.TeamColor end)
        pcall(function() va = p:GetAttribute("Team") end)
        if tc.team == vt and tc.color == vc and tc.attr == va then return tc.enemy end
    end
    local enemy = true
    local lt, pt, pc2, pa = nil, nil, nil, nil
    pcall(function() lt = LocalPlayer.Team end)
    pcall(function() pt = p.Team end)
    pcall(function() pc2 = p.TeamColor end)
    pcall(function() pa = p:GetAttribute("Team") end)
    if lt ~= nil and pt ~= nil then
        enemy = (lt ~= pt)
    else
        local la = nil
        pcall(function() la = LocalPlayer:GetAttribute("Team") end)
        if la ~= nil and pa ~= nil then
            enemy = (la ~= pa)
        else
            local lc = nil
            pcall(function() lc = LocalPlayer.TeamColor end)
            if lc ~= nil and pc2 ~= nil then enemy = (lc ~= pc2) end
        end
    end
    R.teamCache[p] = { enemy = enemy, key = R.myTeamKey, team = pt, color = pc2, attr = pa }
    return enemy
end
local RSRef = nil
local function InHidden(char)
    if not char then return false end
    local now = os.clock()
    if now - (R.hiddenAt or 0) > 3 then
        R.hiddenAt = now
        R.hiddenFolder = nil
        if RSRef == nil then
            local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
            if ok and rs then RSRef = rs end
        end
        if RSRef then pcall(function() R.hiddenFolder = RSRef:FindFirstChild("HiddenCharacters") end) end
    end
    local hc = R.hiddenFolder
    if hc and char:IsDescendantOf(hc) then return true end
    return false
end
local function HasFF(char)
    if not char then return false end
    local ff = nil
    pcall(function() ff = char:FindFirstChildOfClass("ForceField") end)
    return ff ~= nil
end
local function HumOf(c)
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end
local function PartOf(c, name)
    if not c then return nil end
    local p = c:FindFirstChild(name)
    if p and p:IsA("BasePart") then return p end
    return nil
end
local function RootOf(c)
    if not c then return nil end
    local r = R.rootCache[c]
    if r and r.Parent == c then return r end
    r = PartOf(c, "HumanoidRootPart") or PartOf(c, "Torso") or PartOf(c, "Head")
    if r then R.rootCache[c] = r end
    return r
end
local function WeaponClass()
    local cls = S.weaponMode
    if cls == "Auto" then return R.myClass end
    return cls
end
local GRAV = 196.2
local function VelTrack(p, root)
    local now = os.clock()
    local pos = root.Position
    local raw = Vector3.new(0, 0, 0)
    pcall(function() raw = root.AssemblyLinearVelocity end)
    local e = R.velCache[p]
    if not e or e.root ~= root then
        e = { root = root, buf = {}, vel = raw, acc = Vector3.new(0, 0, 0) }
        R.velCache[p] = e
    end
    local buf = e.buf
    local last = buf[#buf]
    if last and (pos - Vector3.new(last.x, last.y, last.z)).Magnitude > 45 then
        e.buf = {}
        buf = e.buf
        last = nil
        e.turnAt, e.pvx, e.pvz, e.fx, e.fy, e.fz, e.resid, e.cacheTick, e.cacheLast = nil, nil, nil, nil, nil, nil, nil, nil, nil
    end
    if e.cacheTick ~= nil and e.cacheTick == (R.tickId or 0) and last ~= nil and last == e.cacheLast and now - last.t < 0.012 then
        return e.vel, e.acc, buf
    end
    if not last or now - last.t >= 0.012 then
        buf[#buf + 1] = { t = now, x = pos.X, y = pos.Y, z = pos.Z }
        if #buf > 28 then table.remove(buf, 1) end
    end
    if #buf < 3 then
        e.vel, e.acc = raw, Vector3.new(0, 0, 0)
        e.fx, e.fy, e.fz, e.resid = nil, nil, nil, nil
        return raw, e.acc, buf
    end
    local winLen = 0.35
    if e.resid and e.resid > 1.0 then winLen = (e.resid > 2.0) and 0.14 or 0.2 end
    if e.turnAt and now - e.turnAt < 0.22 then winLen = math.max(0.1, now - e.turnAt + 0.06) end
    local win = now - winLen
    local useW = S.fitRecent and R.loadTier < 2
    local s0, s1, s2, s3, s4 = 0, 0, 0, 0, 0
    local tx0, tx1, tx2 = 0, 0, 0
    local ty0, ty1, ty2 = 0, 0, 0
    local tz0, tz1, tz2 = 0, 0, 0
    local cnt = 0
    for i = 1, #buf do
        local sm = buf[i]
        if sm.t >= win then
            local tau = sm.t - now
            local w = 1
            if useW then w = math.exp(tau / 0.13) end
            local t2 = tau * tau
            s0 = s0 + w s1 = s1 + w * tau s2 = s2 + w * t2 s3 = s3 + w * t2 * tau s4 = s4 + w * t2 * t2
            tx0 = tx0 + w * sm.x tx1 = tx1 + w * sm.x * tau tx2 = tx2 + w * sm.x * t2
            ty0 = ty0 + w * sm.y ty1 = ty1 + w * sm.y * tau ty2 = ty2 + w * sm.y * t2
            tz0 = tz0 + w * sm.z tz1 = tz1 + w * sm.z * tau tz2 = tz2 + w * sm.z * t2
            cnt = cnt + 1
        end
    end
    if cnt < 3 then
        e.vel, e.acc = raw, Vector3.new(0, 0, 0)
        e.fx, e.fy, e.fz, e.resid = nil, nil, nil, nil
        return raw, e.acc, buf
    end
    local vx, vy, vz, ax, ay, az = nil, nil, nil, 0, 0, 0
    local c0x, c0y, c0z = nil, nil, nil
    local det = s0 * (s2 * s4 - s3 * s3) - s1 * (s1 * s4 - s3 * s2) + s2 * (s1 * s3 - s2 * s2)
    if cnt >= 5 and math.abs(det) > 1e-9 then
        local function coef(t0, t1, t2)
            local da = t0 * (s2 * s4 - s3 * s3) - s1 * (t1 * s4 - s3 * t2) + s2 * (t1 * s3 - t2 * s2)
            local db = s0 * (t1 * s4 - s3 * t2) - t0 * (s1 * s4 - s3 * s2) + s2 * (s1 * t2 - t1 * s2)
            local dc = s0 * (s2 * t2 - t1 * s3) - s1 * (s1 * t2 - t1 * s2) + t0 * (s1 * s3 - s2 * s2)
            return da / det, db / det, 2 * dc / det
        end
        c0x, vx, ax = coef(tx0, tx1, tx2)
        c0y, vy, ay = coef(ty0, ty1, ty2)
        c0z, vz, az = coef(tz0, tz1, tz2)
    else
        local den = s0 * s2 - s1 * s1
        if math.abs(den) > 1e-9 then
            vx = (s0 * tx1 - s1 * tx0) / den
            vy = (s0 * ty1 - s1 * ty0) / den
            vz = (s0 * tz1 - s1 * tz0) / den
        end
    end
    if not vx or vx ~= vx or vy ~= vy or vz ~= vz then
        e.vel, e.acc = raw, Vector3.new(0, 0, 0)
        e.fx, e.fy, e.fz, e.resid = nil, nil, nil, nil
        return raw, e.acc, buf
    end
    if c0x then e.fx, e.fy, e.fz = c0x, c0y, c0z else e.fx, e.fy, e.fz = nil, nil, nil end
    if useW and c0x then
        local resSum, resW = 0, 0
        for i = 1, #buf do
            local sm = buf[i]
            if sm.t >= win then
                local tau = sm.t - now
                local w = math.exp(tau / 0.13)
                local px = c0x + vx * tau + 0.5 * ax * tau * tau
                local py = c0y + vy * tau + 0.5 * ay * tau * tau
                local pz = c0z + vz * tau + 0.5 * az * tau * tau
                local dx, dy, dz = sm.x - px, sm.y - py, sm.z - pz
                resSum = resSum + w * (dx * dx + dy * dy + dz * dz)
                resW = resW + w
            end
        end
        if resW > 0 then e.resid = math.sqrt(resSum / resW) end
    else
        e.resid = nil
    end
    local lastSm = buf[#buf]
    if S.resolver and e.pvx and lastSm and e.fitT ~= lastSm.t then
        local pm = math.sqrt(e.pvx * e.pvx + e.pvz * e.pvz)
        local cm = math.sqrt(vx * vx + vz * vz)
        if pm > 4 and cm > 4 and (e.pvx * vx + e.pvz * vz) / (pm * cm) < -0.2 then e.turnAt = now end
    end
    if lastSm and e.fitT ~= lastSm.t then
        e.fitT = lastSm.t
        e.pvx, e.pvz = vx, vz
    end
    local fitW = 0.8
    if S.resolver and (Vector3.new(vx, vy, vz) - raw).Magnitude > 120 then fitW = 0.45 end
    local vel = Vector3.new(vx, vy, vz) * fitW + raw * (1 - fitW)
    local acc = Vector3.new(ax, ay, az)
    if vel.Magnitude > 320 then vel = raw end
    if acc.Magnitude > 400 then acc = acc.Unit * 400 end
    if S.resolver then
        local rd = vel - e.vel
        if rd.Magnitude > 90 then vel = e.vel + rd * 0.45 end
    end
    if vel.Magnitude < 0.75 then vel = Vector3.new(0, 0, 0) end
    e.vel, e.acc = vel, acc
    e.cacheTick, e.cacheLast = R.tickId or 0, buf[#buf]
    return vel, acc, buf
end
local function IsAirborne(char)
    local hum = HumOf(char)
    if not hum then return false end
    local air = false
    pcall(function()
        local st = hum:GetState()
        if st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping then air = true end
    end)
    return air
end
local function Predict(p, part, char)
    local memo = R.predMemo
    if memo and memo.p == p and memo.part == part and memo.tick == R.tickId then
        R.predVel = memo.vel
        return memo.out
    end
    local pos = part.Position
    if not S.prediction then
        R.predVel = nil
        return pos
    end
    local root = RootOf(char) or part
    local vel, acc, buf = VelTrack(p, root)
    local veA = R.velCache[p]
    if buf and #buf >= 8 then
        local camS = Cam()
        if camS then
            local axisS = pos - camS.CFrame.Position
            axisS = Vector3.new(axisS.X, 0, axisS.Z)
            if axisS.Magnitude > 1 then
                axisS = axisS.Unit
                local lat = Vector3.new(-axisS.Z, 0, axisS.X)
                local flips, prevS = 0, 0
                for i = 2, #buf do
                    local sa, sb = buf[i - 1], buf[i]
                    local dt2 = sb.t - sa.t
                    if dt2 > 0.001 then
                        local sv = ((sb.x - sa.x) * lat.X + (sb.z - sa.z) * lat.Z) / dt2
                        local sg = (sv > 2 and 1) or (sv < -2 and -1) or 0
                        if sg ~= 0 then
                            if prevS ~= 0 and sg ~= prevS then flips = flips + 1 end
                            prevS = sg
                        end
                    end
                end
                if flips >= 2 then
                    local latV = vel.X * lat.X + vel.Z * lat.Z
                    vel = vel - lat * (latV * 0.65)
                    local latA = acc.X * lat.X + acc.Z * lat.Z
                    acc = acc - lat * (latA * 0.7)
                end
            end
        end
    end
    local t = S.predAmount
    if S.pingComp then
        local pm = PingMs()
        R.pingEma = R.pingEma and (R.pingEma * 0.65 + pm * 0.35) or pm
        t = t + (R.pingEma / 1000) * 0.5
        t = t + math.min(R.dtEma or 0.016, 0.033)
    end
    local cls = WeaponClass()
    local flyT = 0
    if cls == "Knife" then
        local lc = CharOf(LocalPlayer)
        local lroot = lc and RootOf(lc)
        local origin = lroot and lroot.Position or pos
        local spd = S.knifeSpeed
        local ltool = lc and lc:FindFirstChildOfClass("Tool")
        if R.tsTool ~= ltool or (ltool and os.clock() - (R.tsAt or 0) > 1) then
            R.tsTool = ltool
            R.tsAt = os.clock()
            R.tsVal = nil
            if ltool then
                pcall(function()
                    local a = ltool:GetAttribute("ThrowSpeed")
                    if typeof(a) == "number" and a >= 20 then R.tsVal = a end
                end)
            end
        end
        if R.tsVal then spd = R.tsVal end
        local dist = (pos - origin).Magnitude
        flyT = dist / math.max(spd, 20)
        local guess = pos + vel * flyT
        flyT = (guess - origin).Magnitude / math.max(spd, 20)
        t = t + flyT
        if t > 3.0 then t = 3.0 end
    else
        t = t + S.gunTravel
        if t > 0.5 then t = 0.5 end
    end
    local conf = 1
    if veA and veA.resid and S.fitRecent and R.loadTier < 2 then
        conf = math.clamp(1.15 - veA.resid * 0.55, 0.55, 1)
    end
    local lead = vel * (t * (0.35 + 0.65 * conf)) + acc * (0.5 * t * t * 0.25 * conf)
    local cap = (cls == "Knife") and 80 or 28
    if lead.Magnitude > cap then lead = lead.Unit * cap end
    local basePos = pos
    if veA and veA.fx and S.fitRecent and R.loadTier < 2 then
        local rp = root.Position
        basePos = Vector3.new(veA.fx + (pos.X - rp.X), veA.fy + (pos.Y - rp.Y), veA.fz + (pos.Z - rp.Z))
    end
    local out = basePos + lead
    if IsAirborne(char) then
        local corrY = -0.5 * GRAV * t * t - acc.Y * (0.5 * t * t * 0.25 * conf)
        if corrY < -80 then corrY = -80 elseif corrY > 0 then corrY = 0 end
        out = out + Vector3.new(0, corrY, 0)
    end
    R.predVel = vel + acc * (t * conf)
    if cls == "Knife" and flyT > 0.02 then
        out = out + Vector3.new(0, 0.5 * GRAV * flyT * flyT * (S.knifeDrop / 100), 0)
    end
    R.predMemo = { p = p, part = part, tick = R.tickId, out = out, vel = R.predVel }
    return out
end
local VisParams = RaycastParams.new()
VisParams.FilterType = Enum.RaycastFilterType.Exclude
VisParams.IgnoreWater = true
local VisFilterChar = nil
local function SyncVisFilter()
    local lc = CharOf(LocalPlayer)
    if lc == VisFilterChar then return end
    VisFilterChar = lc
    local filt = {}
    if lc then filt[#filt + 1] = lc end
    local c = Cam()
    if c then filt[#filt + 1] = c end
    VisParams.FilterDescendantsInstances = filt
end
local RayBudget = { n = 0, at = 0 }
local function Visible(p, part, char)
    if not S.wallCheck then return true end
    local now = os.clock()
    if now - RayBudget.at > 0.05 then RayBudget.at = now RayBudget.n = 0 end
    local e = R.visCache[p]
    if e and now - e.at < R.visTtl and (part.Position - e.pos).Magnitude < 2.5 then return e.v end
    if RayBudget.n >= R.rayMax then
        if e then return e.v end
        return true
    end
    local c = Cam()
    if not c then return true end
    SyncVisFilter()
    local origin = c.CFrame.Position
    RayBudget.n = RayBudget.n + 1
    R.selfRay = true
    local okR, res = pcall(function() return Workspace:Raycast(origin, part.Position - origin, VisParams) end)
    R.selfRay = false
    if not okR then return true end
    local v = true
    if res and not (char and res.Instance and res.Instance:IsDescendantOf(char)) then v = false end
    R.visCache[p] = { v = v, at = now, pos = part.Position }
    return v
end
local function AimPoint()
    local c = Cam()
    if R.touchOnly and c then return Vector2.new(c.ViewportSize.X / 2, c.ViewportSize.Y / 2) end
    local p = nil
    pcall(function() p = UserInputService:GetMouseLocation() end)
    if p then return p end
    if c then return Vector2.new(c.ViewportSize.X / 2, c.ViewportSize.Y / 2) end
    return Vector2.new(0, 0)
end
local CANDS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso" }
local PART_BONUS = { Head = 0, UpperTorso = 16, Torso = 16, HumanoidRootPart = 10, LowerTorso = 12 }
local function PartsFor(p, char)
    local pc = R.partsCache[p]
    local stale = false
    if pc and pc.char == char then
        for _, pt in ipairs(pc.list) do
            if pt.Parent ~= char then stale = true break end
        end
        if not stale and #pc.list < 3 and os.clock() - (pc.at or 0) > 5 then stale = true end
    end
    if not pc or pc.char ~= char or stale then
        pc = { char = char, at = os.clock() }
        local list = {}
        for _, n in ipairs(CANDS) do
            local pt = PartOf(char, n)
            if pt then list[#list + 1] = pt pc[n] = pt end
        end
        if #list < 2 then
            pcall(function()
                for _, d in ipairs(char:GetDescendants()) do
                    if #list >= 24 then break end
                    if d:IsA("BasePart") and d.Name ~= "Handle" and not pc[d.Name] then
                        local ln = string.lower(d.Name)
                        if string.find(ln, "torso", 1, true) or string.find(ln, "root", 1, true) or string.find(ln, "head", 1, true) or string.find(ln, "arm", 1, true) or string.find(ln, "leg", 1, true) or string.find(ln, "body", 1, true) then
                            list[#list + 1] = d
                            pc[d.Name] = d
                        end
                    end
                end
            end)
        end
        pc.list = list
        R.partsCache[p] = pc
    end
    if S.targetMode == "Head" then
        local h = pc.Head or pc.HumanoidRootPart
        if h then
            local o = pc.one
            if not o then o = {} pc.one = o end
            o[1] = h
            return o
        end
        return R.emptyParts
    elseif S.targetMode == "Torso" then
        local t = pc.UpperTorso or pc.Torso or pc.HumanoidRootPart
        if t then
            local o = pc.one
            if not o then o = {} pc.one = o end
            o[1] = t
            return o
        end
        return R.emptyParts
    end
    return pc.list
end
local CandBuf = {}
local CommitSt = { c = nil, aim = nil, fovLim = 0, done = false }
local function CommitTgt(e, lax)
    local st = CommitSt
    local pred = Predict(e.p, e.part, e.char)
    local sp, on = st.c:WorldToViewportPoint(pred)
    local lim = lax and (st.fovLim * 1.4) or st.fovLim
    local cdx, cdy = sp.X - st.aim.X, sp.Y - st.aim.Y
    if on and math.sqrt(cdx * cdx + cdy * cdy) > lim then return false end
    if R.target ~= e.p then R.targetSince = os.clock() end
    R.target, R.part = e.p, e.part
    R.pos = pred
    R.posAt = os.clock()
    R.rawPos = e.part.Position
    R.targetKey = e.key
    R.warmP, R.warmTick = e.p, R.tickId or 0
    st.done = true
    return true
end
local function TryCommitVisible(e)
    if Visible(e.p, e.part, e.char) then return CommitTgt(e) end
    local c, aim = CommitSt.c, CommitSt.aim
    if not c or not aim then return false end
    for _, part in ipairs(PartsFor(e.p, e.char)) do
        if part ~= e.part then
            local sp, on = c:WorldToViewportPoint(part.Position)
            if on and sp.Z > 0 then
                local dx, dy = sp.X - aim.X, sp.Y - aim.Y
                if math.sqrt(dx * dx + dy * dy) <= CommitSt.fovLim * 1.25 and Visible(e.p, part, e.char) then
                    local old = e.part
                    e.part = part
                    if CommitTgt(e) then return true end
                    e.part = old
                end
            end
        end
    end
    return false
end
local function FireAcquire()
    if R.charDead then return end
    local c = Cam()
    if not c then return end
    local aim = R.aimPoint
    local camPos = c.CFrame.Position
    local wide = math.max(S.fov * 3, 300)
    local n = 0
    for _, p in ipairs(PlayerList()) do
        if IsEnemy(p) then
            local char = CharOf(p)
            local hum = HumOf(char)
            if char and hum and hum.Health > 0 and not InHidden(char) and not (S.ffCheck and HasFF(char)) then
                local bestPart, bestKey = nil, math.huge
                for _, part in ipairs(PartsFor(p, char)) do
                    local sp, on = c:WorldToViewportPoint(part.Position)
                    if on and sp.Z > 0 then
                        local dx, dy = sp.X - aim.X, sp.Y - aim.Y
                        local d = math.sqrt(dx * dx + dy * dy)
                        local key = d - (PART_BONUS[part.Name] or 0)
                        if d <= wide and key < bestKey and (part.Position - camPos).Magnitude <= S.maxDist then
                            bestKey = key
                            bestPart = part
                        end
                    end
                end
                if bestPart then
                    n = n + 1
                    local e = CandBuf[n]
                    if not e then e = {} CandBuf[n] = e end
                    e.p, e.char, e.part, e.key = p, char, bestPart, bestKey
                end
            end
        end
    end
    for i = n + 1, #CandBuf do CandBuf[i] = nil end
    if n == 0 then return end
    table.sort(CandBuf, R.cmpFn)
    CommitSt.c, CommitSt.aim, CommitSt.fovLim = c, aim, wide
    for i = 1, n do
        if TryCommitVisible(CandBuf[i]) then return end
    end
end
local function SelectTarget()
    local c = Cam()
    if not c or R.charDead then R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil return end
    local aim = R.aimPoint
    local camPos = c.CFrame.Position
    local fovLim = S.multiFire and 1000000 or S.fov
    local distLim = S.multiFire and 1000000 or S.maxDist
    if S.multiFire and R.multiKeepAt and os.clock() - R.multiKeepAt < 0.03 and R.target and R.part then
        local kchar = CharOf(R.target)
        local khum = HumOf(kchar)
        if kchar and khum and khum.Health > 0 and R.part.Parent == kchar and IsEnemy(R.target) and not InHidden(kchar) and not (S.ffCheck and HasFF(kchar)) then
            R.pos = Predict(R.target, R.part, kchar)
            R.posAt = os.clock()
            R.rawPos = R.part.Position
            R.warmP, R.warmTick = R.target, R.tickId or 0
            return
        end
    end
    if not S.multiFire and R.loadTier == 2 and R.scanKeepAt and os.clock() - R.scanKeepAt < 0.02 and R.target and R.part then
        local kchar = CharOf(R.target)
        local khum = HumOf(kchar)
        if kchar and khum and khum.Health > 0 and R.part.Parent == kchar and IsEnemy(R.target) and not InHidden(kchar) and not (S.ffCheck and HasFF(kchar)) then
            R.pos = Predict(R.target, R.part, kchar)
            R.posAt = os.clock()
            R.rawPos = R.part.Position
            R.warmP, R.warmTick = R.target, R.tickId or 0
            return
        end
    end
    R.scanKeepAt = os.clock()
    local n = 0
    for _, p in ipairs(PlayerList()) do
        if IsEnemy(p) then
            local char = CharOf(p)
            local hum = HumOf(char)
            if char and hum and hum.Health > 0 and not InHidden(char) and not (S.ffCheck and HasFF(char)) then
                local root0 = RootOf(char)
                local skip = false
                if root0 and p ~= R.target then
                    local rp, ron = c:WorldToViewportPoint(root0.Position)
                    local pdx, pdy = rp.X - aim.X, rp.Y - aim.Y
                    if not ron or rp.Z <= 0 or math.sqrt(pdx * pdx + pdy * pdy) > fovLim * 1.25 + 90 then skip = true end
                end
                local bestPart, bestKey = nil, math.huge
                local farB = 0
                if root0 and (root0.Position - camPos).Magnitude > 150 then farB = 30 end
                local airP = S.airTorso and IsAirborne(char)
                if not skip then for _, part in ipairs(PartsFor(p, char)) do
                    local aimPos = part.Position
                    local sp, on = c:WorldToViewportPoint(aimPos)
                    if on and sp.Z > 0 then
                        local sdx, sdy = sp.X - aim.X, sp.Y - aim.Y
                        local d = math.sqrt(sdx * sdx + sdy * sdy)
                        local key = d - (PART_BONUS[part.Name] or 0)
                        if airP and part.Name == "Head" then key = key + 25 end
                        if farB > 0 and (part.Name == "UpperTorso" or part.Name == "Torso" or part.Name == "HumanoidRootPart") then key = key - farB end
                        if d <= fovLim * 1.25 and key < bestKey then bestKey = key bestPart = part end
                    end
                end
                end
                if bestPart then
                    local wd = (bestPart.Position - camPos).Magnitude
                    if wd <= distLim then
                        local key = bestKey
                        if S.priority == "Distance" then key = wd
                        elseif S.priority == "Health" then key = (hum.Health / math.max(hum.MaxHealth, 1)) * 1000 + bestKey * 0.1 end
                        n = n + 1
                        local e = CandBuf[n]
                        if not e then e = {} CandBuf[n] = e end
                        e.p, e.char, e.part, e.key = p, char, bestPart, key
                    end
                end
            end
        end
    end
    for i = n + 1, #CandBuf do CandBuf[i] = nil end
    table.sort(CandBuf, R.cmpFn)
    CommitSt.c, CommitSt.aim, CommitSt.fovLim, CommitSt.done = c, aim, fovLim, false
    local now = os.clock()
    if not S.multiFire and R.target and R.part and (S.sticky or now < R.holdUntil) then
        local char = CharOf(R.target)
        local hum = HumOf(char)
        local stickyOk = char and hum and hum.Health > 0 and R.part.Parent == char and IsEnemy(R.target) and not InHidden(char) and not (S.ffCheck and HasFF(char))
        if stickyOk then
            local sroot = RootOf(char)
            if sroot and (sroot.Position - camPos).Magnitude > distLim then stickyOk = false end
        end
        if stickyOk then
            local bestPart, bestKey = R.part, math.huge
            for _, part in ipairs(PartsFor(R.target, char)) do
                local sp2, on2 = c:WorldToViewportPoint(part.Position)
                if on2 and sp2.Z > 0 then
                    local ddx, ddy = sp2.X - aim.X, sp2.Y - aim.Y
                    local d2 = math.sqrt(ddx * ddx + ddy * ddy)
                    local k2 = d2 - (PART_BONUS[part.Name] or 0)
                    if R.rawPos and (R.rawPos - camPos).Magnitude > 150 and (part.Name == "UpperTorso" or part.Name == "Torso" or part.Name == "HumanoidRootPart") then k2 = k2 - 30 end
                    if d2 <= S.fov * 1.4 and k2 < bestKey then bestKey = k2 bestPart = part end
                end
            end
            local sp, on = c:WorldToViewportPoint(bestPart.Position)
            local kdx, kdy = sp.X - aim.X, sp.Y - aim.Y
            if on and math.sqrt(kdx * kdx + kdy * kdy) <= S.fov * 1.4 and Visible(R.target, bestPart, char) then
                local e0 = R.stickyEnt
                e0.p, e0.char, e0.part, e0.key = R.target, char, bestPart, R.targetKey
                if CommitTgt(e0, true) then return end
            end
        end
    end
    if S.multiFire then
        R.multiKeepAt = os.clock()
        if n == 0 then R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil R.multiCurP = nil return end
        local start = 1
        if R.multiCurP then
            for i = 1, n do
                if CandBuf[i].p == R.multiCurP then start = i + 1 break end
            end
        end
        for k = 0, n - 1 do
            local idx = (start - 1 + k) % n + 1
            local e = CandBuf[idx]
            if TryCommitVisible(e) then
                R.multiCurP = e.p
                return
            end
        end
        R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil
        return
    end
    local holdT = S.sticky and 0.12 or 0.05
    local holdK = S.sticky and 0.8 or 0.9
    for i = 1, n do
        local e = CandBuf[i]
        if R.target and e.p ~= R.target and now < R.holdUntil and e.key > R.targetKey - math.abs(R.targetKey) * (1 - holdK) then
        elseif TryCommitVisible(e) then
            R.holdUntil = now + holdT
            return
        end
    end
    if not CommitSt.done and R.target and R.part then
        local char = CharOf(R.target)
        local hum = HumOf(char)
        local keep = false
        if char and hum and hum.Health > 0 and R.part.Parent == char and IsEnemy(R.target) and not InHidden(char) and not (S.ffCheck and HasFF(char)) then
            local sp, on = c:WorldToViewportPoint(R.part.Position)
            local fdx, fdy = sp.X - aim.X, sp.Y - aim.Y
            if on and math.sqrt(fdx * fdx + fdy * fdy) <= S.fov * 1.4 and (R.part.Position - camPos).Magnitude <= distLim then keep = true end
        end
        if keep then
            R.pos = Predict(R.target, R.part, char)
            R.posAt = os.clock()
            R.rawPos = R.part.Position
            R.warmP, R.warmTick = R.target, R.tickId or 0
        else
            R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil
        end
    end
end
local function IsFiring()
    if os.clock() - (R.inputPulse or 0) < 0.3 then return true end
    if R.inputDown then return true end
    local ok1, r1 = pcall(function() return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end)
    if ok1 and r1 then return true end
    local ok2, r2 = pcall(function() return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end)
    if ok2 and r2 then return true end
    return false
end
local function BendAllowedRaw()
    if S.maxBend and S.maxBend > 0 and R.pos then
        local c = Cam()
        if c then
            local fwd = c.CFrame.LookVector
            local dir = R.pos - c.CFrame.Position
            if dir.Magnitude > 0.01 then
                local ang = math.deg(math.acos(math.clamp(fwd:Dot(dir.Unit), -1, 1)))
                if ang > S.maxBend then return false end
            end
        end
    end
    return true
end
local function BendAllowed()
    local nowB = os.clock()
    if R.bendAt and nowB - R.bendAt < 0.008 then return R.bendVal end
    local v = BendAllowedRaw()
    R.bendAt, R.bendVal = nowB, v
    return v
end
local function BendPos()
    local p = R.pos
    if not p then return nil end
    local v = R.predVel
    if v and R.posAt then
        local dt = os.clock() - R.posAt
        if dt > 0 and dt < 0.06 then return p + v * dt end
    end
    return p
end
local function SilentReady()
    if R.dead or R.charDead or not S.silent then return false end
    if not R.part or not R.pos then return false end
    if R.target and R.part.Parent then
        local tc = CharOf(R.target)
        if tc and R.part:IsDescendantOf(tc) then
            R.predMemo = nil
            local np = Predict(R.target, R.part, tc)
            if np then R.pos = np R.posAt = os.clock() end
        end
    end
    if not R.posAt or os.clock() - R.posAt > 0.1 then return false end
    if S.fireGate and not IsFiring() then return false end
    if not BendAllowed() then return false end
    return true
end
local function OriginNear(origin)
    local c = Cam()
    if c and (origin - c.CFrame.Position).Magnitude <= 30 then return true end
    local lc = CharOf(LocalPlayer)
    local root = lc and RootOf(lc)
    if root and (origin - root.Position).Magnitude <= 30 then return true end
    return false
end
local function BendNote(kind)
    local now = os.clock()
    if now - (R.bendWinT or 0) > 0.5 then R.bendWinT = now R.bendCam = 0 R.bendWs = 0 R.bendTap = 0 end
    if kind == "cam" then R.bendCam = (R.bendCam or 0) + 1 elseif kind == "ws" then R.bendWs = (R.bendWs or 0) + 1 else R.bendTap = (R.bendTap or 0) + 1 end
end
local function RayForwardOk(origin, dir)
    local c = Cam()
    if not c then return true end
    if (origin - c.CFrame.Position).Magnitude > 30 then return true end
    if not dir or dir.Magnitude <= 0 then return false end
    return dir.Unit:Dot(c.CFrame.LookVector) > 0
end
local function ControlsModule()
    if R.pmCache then return R.pmCache end
    local ok, pm = pcall(function()
        local ps = LocalPlayer:FindFirstChild("PlayerScripts")
        local mod = ps and ps:FindFirstChild("PlayerModule")
        if not mod then return nil end
        local m = require(mod)
        return m and m:GetControls()
    end)
    if ok and pm then R.pmCache = pm return pm end
    return nil
end
local function CornerTouch()
    if not VIM then return end
    local id = 91237
    pcall(function()
        local b = Enum.UserInputState.Begin.Value
        VIM:SendTouchEvent(id, b, 3, 3)
        VIM:SendTouchEvent(id, 3, 3, b)
    end)
    pcall(function()
        local e = Enum.UserInputState.End.Value
        VIM:SendTouchEvent(id, e, 3, 3)
        VIM:SendTouchEvent(id, 3, 3, e)
    end)
end
local function RestoreTouch(full)
    if not R.touchOnly or R.dead then return end
    local now = os.clock()
    if R.restoreAt and now - R.restoreAt < 0.03 then return end
    R.restoreAt = now
    local cache = R.tgCache
    if not cache or now - cache.at > 1 or (cache.tg and not cache.tg.Parent) then
        cache = { at = now }
        R.tgCache = cache
        pcall(function()
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            if pg then
                cache.tg = pg:FindFirstChild("TouchGui")
                cache.tcf = cache.tg and cache.tg:FindFirstChild("TouchControlFrame")
                cache.controls = pg:FindFirstChild("Controls")
                cache.mob = cache.controls and cache.controls:FindFirstChild("Mobile")
            end
        end)
    end
    pcall(function()
        local tg = cache.tg
        if tg then
            if tg:IsA("ScreenGui") and not tg.Enabled then tg.Enabled = true end
            local tcf = cache.tcf
            if tcf and tcf:IsA("GuiObject") and not tcf.Visible then tcf.Visible = true end
        end
        local controls = cache.controls
        if controls then
            if controls:IsA("ScreenGui") and not controls.Enabled then controls.Enabled = true end
            local mob = cache.mob
            if mob and mob:IsA("GuiObject") and not mob.Visible then mob.Visible = true end
        end
    end)
    if full then
        local pm = ControlsModule()
        if pm then
            local okE = pcall(function() pm:Enable() end)
            if not okE then R.pmCache = nil end
        end
        if os.clock() - (R.dragAt or 0) > 0.2 then CornerTouch() end
    end
end
local function Wrap(fn)
    if typeof(newcclosure) == "function" then
        local ok, r = pcall(newcclosure, fn)
        if ok and r then return r end
    end
    return fn
end
local function CallerIsGame()
    if typeof(checkcaller) == "function" then
        local ok, r = pcall(checkcaller)
        if ok then return not r end
    end
    return true
end
local function InstallHooks()
    if R.hookMouse and R.hookRay then return end
    if typeof(hookmetamethod) ~= "function" then return end
    R.hasGnc = (typeof(getnamecallmethod) == "function")
    if S.silentMouse and Mouse and not R.hookMouse then
        local ok = pcall(function()
            local oldIndex
            oldIndex = hookmetamethod(game, "__index", Wrap(function(self, key)
                if self ~= Mouse or R.dead or not S.silent or not S.silentMouse then return oldIndex(self, key) end
                local isAimKey = (key == "Hit" or key == "Target" or key == "UnitRay")
                if not S.mouseBend or not isAimKey or not CallerIsGame() or not SilentReady() then
                    return oldIndex(self, key)
                end
                if key == "Hit" then
                    local orig = oldIndex(self, key)
                    local bp = BendPos() or R.pos
                    if typeof(orig) == "CFrame" then
                        return CFrame.new(bp) * (orig - orig.Position)
                    end
                    return CFrame.new(bp)
                elseif key == "Target" then
                    return R.part
                elseif key == "UnitRay" then
                    local orig = oldIndex(self, key)
                    if typeof(orig) == "Ray" then
                        local dir = (BendPos() or R.pos) - orig.Origin
                        if dir.Magnitude > 0.01 then return Ray.new(orig.Origin, dir.Unit) end
                    end
                    local c = Cam()
                    if c then
                        local dir = (BendPos() or R.pos) - c.CFrame.Position
                        if dir.Magnitude > 0.01 then return Ray.new(c.CFrame.Position, dir.Unit) end
                    end
                    return oldIndex(self, key)
                end
                return oldIndex(self, key)
            end))
            R.hookMouse = true
        end)
        if not ok then R.hookMouse = false end
    end
    if (S.silentRay or S.silentCamRay) and not R.hookRay then
    local ok2 = pcall(function()
        local oldName
        oldName = hookmetamethod(game, "__namecall", Wrap(function(self, ...)
            if R.dead or R.selfRay or not S.silent then return oldName(self, ...) end
            local isWs = (self == Workspace)
            local isCam = (not isWs) and (self == R.camObj)
            if not isWs and not isCam then return oldName(self, ...) end
            if isWs and not S.silentRay then return oldName(self, ...) end
            if isCam and not S.silentCamRay then return oldName(self, ...) end
            local method = nil
            if R.hasGnc then
                local okM, m = pcall(getnamecallmethod)
                if okM then method = m end
            end
            if not method then return oldName(self, ...) end
            local isWsRay = isWs and (method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist")
            local isCamRay = isCam and (method == "ScreenPointToRay" or method == "ViewportPointToRay" or method == "ScreenPointToRayWithoutInset" or method == "ViewportPointToRayWithoutInset")
            if not isWsRay and not isCamRay then return oldName(self, ...) end
            if not CallerIsGame() or not SilentReady() then return oldName(self, ...) end
            if isCamRay then
                local ray = oldName(self, ...)
                if typeof(ray) == "Ray" then
                    local dir = (BendPos() or R.pos) - ray.Origin
                    if dir.Magnitude > 0.01 then BendNote("cam") return Ray.new(ray.Origin, dir.Unit * ray.Direction.Magnitude) end
                end
                return ray
            end
            local args = { ... }
            local nargs = select("#", ...)
            if isWsRay then
                if method == "Raycast" and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" and OriginNear(args[1]) and RayForwardOk(args[1], args[2]) then
                    local len = args[2].Magnitude
                    local dir = (BendPos() or R.pos) - args[1]
                    if dir.Magnitude > 0 then BendNote("ws") args[2] = dir.Unit * len end
                    return oldName(self, table.unpack(args, 1, nargs))
                elseif method ~= "Raycast" and typeof(args[1]) == "Ray" and OriginNear(args[1].Origin) and RayForwardOk(args[1].Origin, args[1].Direction) then
                    local r = args[1]
                    local dir = (BendPos() or R.pos) - r.Origin
                    if dir.Magnitude > 0 then dir = dir.Unit * r.Direction.Magnitude end
                    BendNote("ws")
                    args[1] = Ray.new(r.Origin, dir)
                    return oldName(self, table.unpack(args, 1, nargs))
                end
                return oldName(self, ...)
            end
            return oldName(self, ...)
        end))
        R.hookRay = true
    end)
    if not ok2 then R.hookRay = false end
    end
end
local ESP_COLORS = {
    Red = Color3.fromRGB(255, 70, 70),
    Green = Color3.fromRGB(70, 255, 120),
    Blue = Color3.fromRGB(80, 150, 255),
    Purple = Color3.fromRGB(190, 110, 255),
    White = Color3.fromRGB(245, 245, 245),
    Orange = Color3.fromRGB(255, 150, 50),
    Cyan = Color3.fromRGB(60, 230, 230),
    Pink = Color3.fromRGB(255, 110, 190),
}
local GOLD_COL = Color3.fromRGB(255, 210, 60)
local SKEL_OUT_COL = Color3.fromRGB(5, 5, 8)
local function ShadeCol(c, f) return Color3.new(c.R * f, c.G * f, c.B * f) end
local function DesatCol(c) return Color3.new(c.R * 0.45 + 0.18, c.G * 0.45 + 0.18, c.B * 0.5 + 0.2) end
local KNIFE_COL = Color3.fromRGB(255, 80, 110)
local GUN_COL = Color3.fromRGB(80, 170, 255)
local DrawingOk = false
pcall(function()
    if typeof(Drawing) == "table" or typeof(Drawing) == "userdata" then
        local probe = Drawing.new("Square")
        probe:Remove()
        DrawingOk = true
    end
end)
pcall(function()
    if DrawingOk then
        local probe2 = Drawing.new("Text")
        probe2:Remove()
        R.drawText = true
    end
end)
pcall(function()
    if DrawingOk then
        local probe3 = Drawing.new("Line")
        probe3:Remove()
        local probe4 = Drawing.new("Circle")
        probe4:Remove()
        R.drawLine = true
    end
end)
local BONES = {
    { "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
    { "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
    { "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
}
local BONE_TIER = { 1, 1, 2, 2, 3, 2, 2, 3, 2, 2, 3, 2, 2, 3 }
local function ClearESP(p)
    local o = R.espObjs[p]
    if o then
        for _, d in pairs(o.draws) do
            if type(d) == "table" and d[1] ~= nil then
                for _, sd in ipairs(d) do pcall(function() sd:Remove() end) end
            else
                pcall(function() d:Remove() end)
            end
        end
        R.espObjs[p] = nil
    end
end
local function HideESP(o)
    if o.hidden then return end
    o.hidden = true
    for _, d in pairs(o.draws) do
        if type(d) == "table" and d[1] ~= nil then
            for _, sd in ipairs(d) do pcall(function() sd.Visible = false end) end
        else
            pcall(function() d.Visible = false end)
        end
    end
end
local function BuildESP(p)
    local made = {}
    local ok, o = pcall(function()
        local box = Drawing.new("Square") made[#made + 1] = box
        box.Thickness = 1
        box.Filled = false
        box.Transparency = 1
        box.ZIndex = 5
        box.Visible = false
        local hpBg = Drawing.new("Square") made[#made + 1] = hpBg
        hpBg.Thickness = 0
        hpBg.Filled = true
        hpBg.Transparency = 0.55
        hpBg.Color = Color3.fromRGB(10, 10, 14)
        hpBg.ZIndex = 5
        hpBg.Visible = false
        local hp = Drawing.new("Square") made[#made + 1] = hp
        hp.Thickness = 0
        hp.Filled = true
        hp.Transparency = 1
        hp.ZIndex = 6
        hp.Visible = false
        local nameT, infoT = nil, nil
        if R.drawText then
            nameT = Drawing.new("Text") made[#made + 1] = nameT
            nameT.Center = true
            nameT.Outline = true
            nameT.Size = 13
            nameT.Transparency = 1
            nameT.ZIndex = 5
            nameT.Visible = false
            pcall(function() nameT.Font = Drawing.Fonts.UI end)
            infoT = Drawing.new("Text") made[#made + 1] = infoT
            infoT.Center = true
            infoT.Outline = true
            infoT.Size = 12
            infoT.Transparency = 1
            infoT.ZIndex = 5
            infoT.Visible = false
            pcall(function() infoT.Font = Drawing.Fonts.UI end)
        end
        local boxOut = Drawing.new("Square") made[#made + 1] = boxOut
        boxOut.Thickness = 3
        boxOut.Filled = false
        boxOut.Transparency = 1
        boxOut.Color = SKEL_OUT_COL
        boxOut.ZIndex = 4
        boxOut.Visible = false
        local draws = { box = box, hp = hp, hpBg = hpBg, name = nameT, info = infoT, boxOut = boxOut }
        if R.drawLine then
            local lok, lg = pcall(function()
                local dot = Drawing.new("Circle") made[#made + 1] = dot
                dot.Thickness = 1
                dot.Filled = true
                dot.Transparency = 1
                dot.ZIndex = 6
                dot.Visible = false
                return { dot = dot }
            end)
            if lok and lg then
                draws.dot = lg.dot
            end
        end
        local aok, av = pcall(function()
            local tri = Drawing.new("Triangle") made[#made + 1] = tri
            tri.Filled = true
            tri.Transparency = 0.9
            tri.ZIndex = 5
            tri.Visible = false
            return tri
        end)
        if aok and av then draws.arrow = av end
        return { draws = draws, hidden = true, nameKey = false }
    end)
    if ok and o then
        R.espObjs[p] = o
        return o
    end
    for _, d in ipairs(made) do pcall(function() d:Remove() end) end
    if p then R.espFailP[p] = os.clock() end
    return nil
end
local function EnsureSkel(o)
    if o.draws.skel or not R.drawLine then return end
    if o.ensureFailAt and os.clock() - o.ensureFailAt < 2 then return end
    local made = {}
    local ok, skel = pcall(function()
        local t = {}
        for i = 1, #BONES do
            local ln = Drawing.new("Line") made[#made + 1] = ln
            ln.Thickness = 1
            ln.Transparency = 1
            ln.ZIndex = 5
            ln.Visible = false
            t[i] = ln
        end
        return t
    end)
    if ok and skel then o.draws.skel = skel o.ensureFailAt = nil else o.ensureFailAt = os.clock() for _, d in ipairs(made) do pcall(function() d:Remove() end) end end
end
local function EnsureCorner(o)
    if o.draws.corner or not R.drawLine then return end
    if o.ensureFailAt and os.clock() - o.ensureFailAt < 2 then return end
    local made = {}
    local ok, corner = pcall(function()
        local t = {}
        for i = 1, 8 do
            local ln = Drawing.new("Line") made[#made + 1] = ln
            ln.Thickness = 1
            ln.Transparency = 1
            ln.ZIndex = 5
            ln.Visible = false
            t[i] = ln
        end
        return t
    end)
    if ok and corner then o.draws.corner = corner o.ensureFailAt = nil else o.ensureFailAt = os.clock() for _, d in ipairs(made) do pcall(function() d:Remove() end) end end
end
local function RefreshESP()
    if not DrawingOk or not S.esp then
        for p, o in pairs(R.espObjs) do HideESP(o) end
        return
    end
    local c = Cam()
    if not c then return end
    local lc = CharOf(LocalPlayer)
    local lroot = lc and RootOf(lc)
    local now = os.clock()
    for _, p in ipairs(PlayerList()) do
        if p ~= LocalPlayer then
            local o = R.espObjs[p]
            local show = false
            if IsEnemy(p) then
                local char = CharOf(p)
                local hum = HumOf(char)
                local root = char and RootOf(char)
                local distW = root and (root.Position - (lroot and lroot.Position or c.CFrame.Position)).Magnitude or math.huge
                if char and hum and hum.Health > 0 and root and not InHidden(char) and distW <= S.espMaxDist then
                    if S.espArrows then
                        if not o and now - (R.espFailP[p] or -9) > 2 then o = BuildESP(p) end
                        if o and o.draws.arrow then
                            local spA, onA = c:WorldToViewportPoint(root.Position)
                            local vp = c.ViewportSize
                            if spA.Z <= 0 or not onA or spA.X < 0 or spA.Y < 0 or spA.X > vp.X or spA.Y > vp.Y then
                                HideESP(o)
                                local ccx, ccy = vp.X / 2, vp.Y / 2
                                local dx, dy = spA.X - ccx, spA.Y - ccy
                                if spA.Z <= 0 then dx, dy = -dx, -dy end
                                local len = math.sqrt(dx * dx + dy * dy)
                                if len < 1 then dx, dy, len = 0, -1, 1 end
                                dx, dy = dx / len, dy / len
                                local rr = math.min(vp.X, vp.Y) * 0.40
                                local ax, ay = ccx + dx * rr, ccy + dy * rr
                                local distA = (root.Position - c.CFrame.Position).Magnitude
                                local sf = 1.25 - math.clamp(distA / 800, 0, 1) * 0.55
                                local isTgtA = (p == R.target)
                                if isTgtA and S.espTargetCol then sf = sf * 1.25 end
                                local tri = o.draws.arrow
                                tri.PointA = Vector2.new(ax + dx * 16 * sf, ay + dy * 16 * sf)
                                tri.PointB = Vector2.new(ax - dx * 8 * sf - dy * 8 * sf, ay - dy * 8 * sf + dx * 8 * sf)
                                tri.PointC = Vector2.new(ax - dx * 8 * sf + dy * 8 * sf, ay - dy * 8 * sf - dx * 8 * sf)
                                local acol = ESP_COLORS[S.espColor] or ESP_COLORS.Red
                                local acls = R.classCache[p]
                                if S.espRoleColor and acls == "Knife" then acol = KNIFE_COL
                                elseif S.espRoleColor and acls == "Gun" then acol = GUN_COL end
                                if isTgtA and S.espTargetCol then acol = GOLD_COL end
                                tri.Color = acol
                                tri.Transparency = isTgtA and 1 or 0.85
                                tri.Visible = true
                                o.hidden = false
                                show = true
                            end
                        end
                    end
                    local bc = nil
                    if not show then bc = R.bboxCache[p] end
                    if not show and (not bc or bc.char ~= char or now - bc.at > 0.5) then
                        local okB, cf, size = pcall(function() return char:GetBoundingBox() end)
                        if okB and cf then
                            bc = { char = char, size = size, off = root.CFrame:ToObjectSpace(cf), at = now }
                            R.bboxCache[p] = bc
                        else
                            bc = nil
                        end
                    end
                    if bc then
                        local cf, size = root.CFrame * bc.off, bc.size
                        local topW = (cf * CFrame.new(0, size.Y / 2, 0)).Position
                        local botW = (cf * CFrame.new(0, -size.Y / 2, 0)).Position
                        local tsp = c:WorldToViewportPoint(topW)
                        local bsp = c:WorldToViewportPoint(botW)
                        if tsp.Z > 0 and bsp.Z > 0 and bsp.Y > tsp.Y and (bsp.Y - tsp.Y) >= 6 then
                            local rsp = tsp
                            if not o and now - (R.espFailP[p] or -9) > 2 then o = BuildESP(p) end
                            if o then
                                local h = bsp.Y - tsp.Y
                                local w = h * 0.55
                                local tlS = c:WorldToViewportPoint((cf * CFrame.new(-size.X / 2, size.Y / 2, 0)).Position)
                                local trS = c:WorldToViewportPoint((cf * CFrame.new(size.X / 2, size.Y / 2, 0)).Position)
                                local cx = rsp.X
                                if tlS.Z > 0 and trS.Z > 0 then
                                    local w2 = math.abs(trS.X - tlS.X)
                                    if w2 >= 8 then w = w2 end
                                    cx = (tlS.X + trS.X) / 2
                                end
                                local col = ESP_COLORS[S.espColor] or ESP_COLORS.Red
                                local pcls = R.classCache[p]
                                if S.espRoleColor and pcls == "Knife" then col = KNIFE_COL
                                elseif S.espRoleColor and pcls == "Gun" then col = GUN_COL end
                                local isTgt = (p == R.target)
                                if isTgt and S.espTargetCol then col = GOLD_COL end
                                local alpha = 1
                                local visKnown, visOk = false, true
                                do
                                    local ve = R.visCache[p]
                                    if ve and now - ve.at < 0.6 then visKnown, visOk = true, ve.v end
                                end
                                if S.espVisCol and visKnown and not visOk then
                                    col = DesatCol(col)
                                    alpha = 0.45
                                end
                                local d = o.draws
                                if (o.boneChar ~= char or o.boneParts == nil or (o.bonePartial and now - (o.boneAt or 0) > 1)) and (S.espSkeleton or S.espHeadDot or S.espTargetCol) then
                                    o.boneChar = char
                                    o.boneAt = now
                                    local bp, bl, seen, partial = {}, {}, {}, false
                                    for i = 1, #BONES do
                                        local pa, pb = PartOf(char, BONES[i][1]), PartOf(char, BONES[i][2])
                                        if not pa or not pb then partial = true end
                                        bp[i] = { pa, pb }
                                        if pa and not seen[pa] then seen[pa] = true bl[#bl + 1] = pa end
                                        if pb and not seen[pb] then seen[pb] = true bl[#bl + 1] = pb end
                                    end
                                    o.boneParts, o.boneList, o.bonePartial = bp, bl, partial
                                    o.headPart = PartOf(char, "Head")
                                    if not o.projP then o.projP, o.projOn = {}, {} end
                                end
                                if d.arrow then d.arrow.Visible = false end
                                local frac = 0
                                if hum.MaxHealth > 0 then frac = math.clamp(hum.Health / hum.MaxHealth, 0, 1) end
                                if o.hpCol == nil or math.abs(frac - (o.hpColF or -1)) > 0.02 then
                                    o.hpColF = frac
                                    o.hpCol = Color3.fromRGB(255 - math.floor(185 * frac), 60 + math.floor(195 * frac), 70)
                                end
                                local hpCol = o.hpCol
                                local pad = 2
                                local bx, by = cx - w / 2 - pad, tsp.Y - pad
                                local bw, bh = w + pad * 2, h + pad * 2
                                if S.espBoxStyle == "Corner" then EnsureCorner(o) end
                                local cornerMode = S.espBoxStyle == "Corner" and d.corner ~= nil
                                if d.boxOut then
                                    d.boxOut.Visible = S.espChams and not cornerMode and S.espOutline
                                    if d.boxOut.Visible then
                                        d.boxOut.Position = Vector2.new(bx, by)
                                        d.boxOut.Size = Vector2.new(bw, bh)
                                        d.boxOut.Transparency = alpha
                                    end
                                end
                                local boxVis = S.espChams and not cornerMode
                                d.box.Visible = boxVis
                                if boxVis then
                                    local bk = math.floor(bx + 0.5) + math.floor(by + 0.5) * 10000 + math.floor(bw + 0.5) * 100000000 + math.floor(bh + 0.5) * 10000000000
                                    if o.boxKey ~= bk then o.boxKey = bk d.box.Position = Vector2.new(bx, by) d.box.Size = Vector2.new(bw, bh) end
                                    if o.boxCol ~= col then o.boxCol = col d.box.Color = col end
                                    if o.boxA ~= alpha then o.boxA = alpha d.box.Transparency = alpha end
                                    local bth = isTgt and 2 or 1
                                    if o.boxTh ~= bth then o.boxTh = bth d.box.Thickness = bth end
                                end
                                if d.corner then
                                    local cl = math.min(w, h) * 0.28
                                    local xl, xr = cx - w / 2, cx + w / 2
                                    for i = 1, 8 do
                                        local ln = d.corner[i]
                                        ln.Visible = S.espChams and cornerMode
                                        if ln.Visible then
                                            local fx, fy, tx2, ty2
                                            if i == 1 then fx, fy, tx2, ty2 = xl, tsp.Y, xl + cl, tsp.Y
                                            elseif i == 2 then fx, fy, tx2, ty2 = xr, tsp.Y, xr - cl, tsp.Y
                                            elseif i == 3 then fx, fy, tx2, ty2 = xl, tsp.Y, xl, tsp.Y + cl
                                            elseif i == 4 then fx, fy, tx2, ty2 = xr, tsp.Y, xr, tsp.Y + cl
                                            elseif i == 5 then fx, fy, tx2, ty2 = xl, bsp.Y, xl + cl, bsp.Y
                                            elseif i == 6 then fx, fy, tx2, ty2 = xr, bsp.Y, xr - cl, bsp.Y
                                            elseif i == 7 then fx, fy, tx2, ty2 = xl, bsp.Y, xl, bsp.Y - cl
                                            else fx, fy, tx2, ty2 = xr, bsp.Y, xr, bsp.Y - cl end
                                            ln.From = Vector2.new(fx, fy)
                                            ln.To = Vector2.new(tx2, ty2)
                                            ln.Color = col
                                            ln.Transparency = alpha
                                        end
                                    end
                                end
                                if d.hpBg then
                                    d.hpBg.Visible = S.espHealth
                                    if d.hpBg.Visible then
                                        d.hpBg.Position = Vector2.new(bx - 6, by)
                                        d.hpBg.Size = Vector2.new(5, bh)
                                    end
                                end
                                d.hp.Visible = S.espHealth
                                if d.hp.Visible then
                                    d.hp.Position = Vector2.new(bx - 5, by + bh * (1 - frac))
                                    d.hp.Size = Vector2.new(3, bh * frac)
                                    d.hp.Color = hpCol
                                end
                                if d.dot then
                                    d.dot.Visible = S.espHeadDot or (isTgt and S.espTargetCol)
                                    if d.dot.Visible then
                                        local headP = o.headPart
                                        if headP and not headP.Parent then headP = nil o.headPart = nil end
                                        headP = headP or PartOf(char, "Head")
                                        local hsp = headP and c:WorldToViewportPoint(headP.Position) or tsp
                                        d.dot.Position = Vector2.new(hsp.X, hsp.Y)
                                        d.dot.Radius = math.clamp(h * 0.09, 2, 9) * ((isTgt and S.espTargetCol) and 1.35 or 1)
                                        d.dot.Color = col
                                        d.dot.Transparency = alpha
                                    end
                                end
                                if S.espSkeleton then EnsureSkel(o) end
                                if d.skel then
                                    local showSkel = S.espSkeleton and R.loadTier < 2 and o.boneParts ~= nil
                                    local skC1, skC2, skC3 = col, col, col
                                    local skTh = 1
                                    if showSkel then
                                        local skBase = hpCol
                                        if isTgt and S.espTargetCol then skBase = GOLD_COL end
                                        if S.espVisCol and visKnown and not visOk then skBase = DesatCol(skBase) end
                                        skC1 = skBase
                                        skC2 = ShadeCol(skBase, 0.8)
                                        skC3 = ShadeCol(skBase, 0.62)
                                        skTh = math.clamp(math.floor(h / 70 + 0.5), 1, 3)
                                        if skTh > 4 then skTh = 4 end
                                        for _, pt in ipairs(o.boneList) do
                                            local sp5, on5 = c:WorldToViewportPoint(pt.Position)
                                            o.projP[pt] = sp5
                                            o.projOn[pt] = on5
                                        end
                                    end
                                    for i = 1, #BONES do
                                        local ln = d.skel[i]
                                        local lo = nil
                                        local vis = false
                                        if showSkel then
                                            local bp = o.boneParts[i]
                                            local pa, pb = bp[1], bp[2]
                                            if pa and pb then
                                                local sa, sb = o.projP[pa], o.projP[pb]
                                                if sa and sb and o.projOn[pa] and o.projOn[pb] and sa.Z > 0 and sb.Z > 0 then
                                                    local tier = BONE_TIER[i]
                                                    ln.From = Vector2.new(sa.X, sa.Y)
                                                    ln.To = Vector2.new(sb.X, sb.Y)
                                                    ln.Color = tier == 1 and skC1 or tier == 2 and skC2 or skC3
                                                    ln.Transparency = alpha * (tier == 1 and 1 or tier == 2 and 0.92 or 0.85)
                                                    ln.Thickness = (i == 1) and (skTh + 1) or skTh
                                                    vis = true
                                                end
                                            end
                                        end
                                        ln.Visible = vis
                                    end
                                end
                                if d.name then
                                    d.name.Visible = S.espName
                                    if S.espName then
                                        d.name.Position = Vector2.new(cx, tsp.Y - 17)
                                        if o.nameKey ~= pcls then
                                            o.nameKey = pcls
                                            d.name.Text = (pcls == "Knife" and "[刀] " or pcls == "Gun" and "[銃] " or "") .. p.DisplayName
                                        end
                                        d.name.Color = col
                                        d.name.Transparency = alpha
                                    end
                                end
                                if d.info then
                                    d.info.Visible = S.espDistance
                                    if S.espDistance then
                                        d.info.Position = Vector2.new(cx, bsp.Y + 3)
                                        local dist = math.floor(distW)
                                        local ikey = dist * 100000 + math.floor(hum.Health) * 10 + (S.espHealth and 1 or 0)
                                        if o.infoKey ~= ikey then
                                            o.infoKey = ikey
                                            d.info.Text = S.espHealth and string.format("%dm  %d", dist, math.floor(hum.Health)) or string.format("%dm", dist)
                                        end
                                        if dist < 60 then d.info.Color = Color3.fromRGB(255, 120, 120)
                                        elseif dist < 200 then d.info.Color = Color3.fromRGB(235, 235, 240)
                                        else d.info.Color = Color3.fromRGB(170, 180, 200) end
                                        d.info.Transparency = alpha
                                    end
                                end
                                o.hidden = false
                                show = true
                            end
                        end
                    end
                end
            end
            if o and not show then HideESP(o) end
        end
    end
end
local function FpsTouch(d)
    local ok, cls = pcall(function() return d.ClassName end)
    if not ok or not cls then return end
    if cls == "ParticleEmitter" or cls == "Trail" or cls == "Beam" or cls == "Fire" or cls == "Smoke" or cls == "Sparkles" then
        if not R.fpsOrig[d] then
            local en = true
            pcall(function() en = d.Enabled end)
            R.fpsOrig[d] = { k = "fx", e = en }
        end
        pcall(function() d.Enabled = false end)
    elseif cls == "Decal" or cls == "Texture" then
        if not R.fpsOrig[d] then
            local tr = 0
            pcall(function() tr = d.Transparency end)
            R.fpsOrig[d] = { k = "dc", t = tr }
        end
        pcall(function() d.Transparency = 1 end)
    end
end
local function FpsRestoreKind(kind)
    if not R.fpsOrig then return end
    for d, o in pairs(R.fpsOrig) do
        if o.k == kind then
            if kind == "fx" then pcall(function() d.Enabled = o.e end)
            elseif kind == "dc" then pcall(function() d.Transparency = o.t end) end
            R.fpsOrig[d] = nil
        end
    end
end
local function FpsRestoreAll()
    FpsRestoreKind("fx")
    FpsRestoreKind("dc")
end
local function FpsApply()
    local on = S.fpsBoost
    if R.fpsApplied == on then return end
    pcall(function()
        local L = game:GetService("Lighting")
        if R.fpsLit == nil then
            local fx = {}
            for _, ch in ipairs(L:GetChildren()) do
                if ch:IsA("PostEffect") then fx[ch] = ch.Enabled end
            end
            R.fpsLit = { gs = L.GlobalShadows, fog = L.FogEnd, fx = fx }
        end
        for _, ch in ipairs(L:GetChildren()) do
            if ch:IsA("PostEffect") and R.fpsLit.fx[ch] == nil then
                local en2 = true
                pcall(function() en2 = ch.Enabled end)
                R.fpsLit.fx[ch] = en2
            end
        end
        L.GlobalShadows = on and false or R.fpsLit.gs
        if on then L.FogEnd = 100000 else L.FogEnd = R.fpsLit.fog end
        for fxo, en in pairs(R.fpsLit.fx) do pcall(function() fxo.Enabled = on and false or en end) end
    end)
    pcall(function()
        local T = Workspace.Terrain
        if T then
            if R.fpsTer == nil then R.fpsTer = { wr = T.WaterReflectivity, ws = T.WaterWaveSize, wsp = T.WaterWaveSpeed, dec = T.Decoration } end
            if on then
                T.WaterReflectivity = 0
                T.WaterWaveSize = 0
                T.WaterWaveSpeed = 0
                T.Decoration = false
            else
                T.WaterReflectivity = R.fpsTer.wr
                T.WaterWaveSize = R.fpsTer.ws
                T.WaterWaveSpeed = R.fpsTer.wsp
                T.Decoration = R.fpsTer.dec
            end
        end
    end)
    pcall(function()
        if on then
            if R.fpsQual == nil then R.fpsQual = settings().Rendering.QualityLevel end
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        elseif R.fpsQual ~= nil then
            settings().Rendering.QualityLevel = R.fpsQual
        end
    end)
    if on then
        if not R.fpsOrig then R.fpsOrig = setmetatable({}, { __mode = "k" }) end
        pcall(function() for _, d in ipairs(Workspace:GetDescendants()) do pcall(FpsTouch, d) end end)
        if not R.fpsConn then
            R.fpsConn = Workspace.DescendantAdded:Connect(function(d)
                if S.fpsBoost and not R.dead then pcall(FpsTouch, d) end
            end)
        end
        if not R.fpsLitConn then
            pcall(function()
                R.fpsLitConn = game:GetService("Lighting").ChildAdded:Connect(function(ch)
                    if S.fpsBoost and not R.dead and R.fpsLit then
                        pcall(function()
                            if ch:IsA("PostEffect") and R.fpsLit.fx[ch] == nil then
                                R.fpsLit.fx[ch] = ch.Enabled
                                ch.Enabled = false
                            end
                        end)
                    end
                end)
            end)
        end
    else
        if R.fpsConn then pcall(function() R.fpsConn:Disconnect() end) R.fpsConn = nil end
        if R.fpsLitConn then pcall(function() R.fpsLitConn:Disconnect() end) R.fpsLitConn = nil end
        FpsRestoreAll()
        R.fpsLit = nil
        R.fpsTer = nil
        R.fpsQual = nil
    end
    R.fpsApplied = on
end
local GuiParent = nil
pcall(function() if typeof(gethui) == "function" then GuiParent = gethui() end end)
if not GuiParent then pcall(function() GuiParent = game:GetService("CoreGui") end) end
if not GuiParent then GuiParent = LocalPlayer:WaitForChild("PlayerGui") end
local Overlay = Instance.new("ScreenGui")
Overlay.Name = RName()
Overlay.ResetOnSpawn = false
Overlay.DisplayOrder = 40 + math.random(0, 8)
Overlay.IgnoreGuiInset = true
if typeof(protectgui) == "function" then pcall(protectgui, Overlay) end
if not pcall(function() Overlay.Parent = GuiParent end) then
    pcall(function() Overlay.Parent = LocalPlayer:WaitForChild("PlayerGui") end)
end
local function Mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then o[k] = v end
    end
    o.Parent = parent
    return o
end
R.colWhite = Color3.fromRGB(255, 255, 255)
R.colGreen = Color3.fromRGB(52, 211, 153)
local FovRing = Mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, Overlay)
Mk("UICorner", { CornerRadius = UDim.new(0.5, 0) }, FovRing)
local FovStroke = Mk("UIStroke", { Color = R.colWhite, Thickness = 1.5, Transparency = 0.35 }, FovRing)
local LineF = Mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = R.colWhite, BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false, Size = UDim2.new(0, 0, 0, 1) }, Overlay)
local FpsHud = Mk("TextLabel", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 10, 0, 10), Size = UDim2.new(0, 150, 0, 22), BackgroundTransparency = 1, BorderSizePixel = 0, TextColor3 = R.colWhite, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Text = "" }, Overlay)
R.fpsHud = FpsHud
pcall(function() FpsHud.Font = Enum.Font.SourceSansBold end)
local OSAGE = nil
for _ = 1, 3 do
    local src = nil
    pcall(function() src = game:HttpGet("https://raw.githubusercontent.com/0rnx4/OSAGE-UI/main/main.lua") end)
    if src and typeof(loadstring) == "function" then
        local fn = nil
        pcall(function() fn = loadstring(src) end)
        if fn then pcall(function() OSAGE = fn() end) end
    end
    if OSAGE then break end
    task.wait(1)
end
R.osage = OSAGE
local Toast = Mk("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), Size = UDim2.new(0, 320, 0, 24), BackgroundTransparency = 1, BorderSizePixel = 0, TextColor3 = R.colWhite, TextSize = 14, Visible = false, Text = "" }, Overlay)
pcall(function() Toast.Font = Enum.Font.BuilderSans end)
local function Notify(text)
    R.toastGen = (R.toastGen or 0) + 1
    local g = R.toastGen
    Toast.Text = text
    Toast.Visible = true
    task.delay(2.5, function()
        if R.dead or R.toastGen ~= g then return end
        Toast.Visible = false
    end)
end
local DEFAULTS = {}
for k, v in pairs(S) do DEFAULTS[k] = v end
local CLAMPS = {
    fov = { 40, 400 }, predAmount = { 0, 0.3 },
    knifeSpeed = { 60, 300 }, knifeDrop = { 0, 100 }, gunTravel = { 0, 0.15 },
    maxDist = { 100, 1200 }, maxBend = { 0, 120 }, triggerDelay = { 0, 600 },
    triggerCooldown = { 10, 1500 }, triggerRange = { 30, 600 }, stabRange = { 6, 30 },
    spinSpeed = { 180, 3600 },
    espMaxDist = { 50, 1500 },
}
local ENUMS = {
    weaponMode = { Auto = true, Knife = true, Gun = true },
    priority = { Screen = true, Distance = true, Health = true },
    targetMode = { Closest = true, Head = true, Torso = true },
    espColor = { Red = true, Green = true, Blue = true, Purple = true, White = true, Orange = true, Cyan = true, Pink = true },
    espBoxStyle = { Box = true, Corner = true },
    guiKey = { RightShift = true, Insert = true, LeftAlt = true, RightControl = true },
}
local function SanitizeConfig()
    for k, range in pairs(CLAMPS) do
        local v = S[k]
        if typeof(v) ~= "number" or v ~= v then S[k] = DEFAULTS[k]
        else S[k] = math.clamp(v, range[1], range[2]) end
    end
    for k, set in pairs(ENUMS) do
        if typeof(S[k]) ~= "string" or not set[S[k]] then S[k] = DEFAULTS[k] end
    end
    for k in pairs(S) do
        if typeof(S[k]) ~= typeof(DEFAULTS[k]) then S[k] = DEFAULTS[k] end
    end
end
local CFG_FILE = "settings_cache.json"
local function SaveConfig()
    local ok = pcall(function()
        if typeof(writefile) ~= "function" then error("no writefile") end
        local data = {}
        for k, v in pairs(S) do data[k] = v end
        writefile(CFG_FILE, HttpService:JSONEncode(data))
    end)
    if ok then Notify("設定を保存した") else Notify("保存できない環境です") end
end
local function LoadConfig(silentLoad)
    local ok = pcall(function()
        if typeof(readfile) ~= "function" then error("no readfile") end
        local raw = readfile(CFG_FILE)
        local data = HttpService:JSONDecode(raw)
        if typeof(data) == "table" then
            for k, v in pairs(data) do
                if S[k] ~= nil and typeof(S[k]) == typeof(v) then S[k] = v end
            end
        end
    end)
    SanitizeConfig()
    if ok then
        S.espBoxStyle = "Corner"
        if R.guiSyncFns then for _, f in ipairs(R.guiSyncFns) do pcall(f) end end
        if R.osageWindow and R.guiKeyUsed and R.guiKeyUsed ~= S.guiKey and R.buildGuiFn then
            local w = R.osageWindow
            R.osageWindow = nil
            pcall(function() w:Destroy() end)
            pcall(R.buildGuiFn)
        end
        pcall(FpsApply)
        if S.silent then pcall(InstallHooks) end
        if not silentLoad then Notify("設定を読み込んだ") end
    elseif not silentLoad then
        Notify("保存された設定がありません")
    end
    return ok
end
local function ApplyPreset()
    local P = { silent = true, fireGate = true, instantFire = true, wallCheck = true, teamCheck = true, prediction = true, fitRecent = true, resolver = true, esp = true, espChams = true, espSkeleton = true, espVisCol = true, espArrows = true, espName = true, espHealth = true, espDistance = true, showFov = true }
    for k, v in pairs(P) do S[k] = v end
    SanitizeConfig()
    if R.guiSyncFns then for _, f in ipairs(R.guiSyncFns) do pcall(f) end end
    if S.silent then pcall(InstallHooks) end
    Notify("推奨プリセットを適用した")
end
local function ResetConfig()
    for k, v in pairs(DEFAULTS) do S[k] = v end
    SanitizeConfig()
    if R.guiSyncFns then for _, f in ipairs(R.guiSyncFns) do pcall(f) end end
    pcall(FpsApply)
    if S.silent then pcall(InstallHooks) end
    Notify("初期設定に戻した")
end
local function BuildGui()
    if not OSAGE then return end
    R.guiSyncFns = {}
    local okW, Window = pcall(function()
        return OSAGE:CreateWindow({ Title = "mvs2", Subtitle = "v35", Config = "mvs2", ToggleKey = S.guiKey })
    end)
    if not okW or not Window then return end
    R.osageWindow = Window
    R.statusPara = nil
    R.fpsPara = nil
    local building = true
    local function Tog(sec, title, key, cb)
        local el = sec:Toggle(title, { Default = S[key], Callback = function(v)
            S[key] = v
            if cb and not building then cb(v) end
        end })
        R.guiSyncFns[#R.guiSyncFns + 1] = function() if el and el.Set then pcall(function() el:Set(S[key], true) end) end end
        return el
    end
    local function Sli(sec, title, key, min, max, step, dec, cb)
        local el = sec:Slider(title, { Min = min, Max = max, Default = S[key], Step = step, Decimals = dec or 0, Callback = function(v)
            S[key] = v
            if cb and not building then cb(v) end
        end })
        R.guiSyncFns[#R.guiSyncFns + 1] = function() if el and el.Set then pcall(function() el:Set(S[key], true) end) end end
        return el
    end
    local function Drop(sec, title, key, pairsList, cb)
        local dispOf, valOf, values = {}, {}, {}
        for i, pr in ipairs(pairsList) do
            values[i] = pr[1]
            dispOf[pr[2]] = pr[1]
            valOf[pr[1]] = pr[2]
        end
        local el = sec:Dropdown(title, { Options = values, Default = dispOf[S[key]] or values[1], Callback = function(d)
            local v = valOf[d]
            if v ~= nil then
                S[key] = v
                if cb and not building then cb(v) end
            end
        end })
        R.guiSyncFns[#R.guiSyncFns + 1] = function() if el and el.Set then pcall(function() el:Set(dispOf[S[key]] or values[1], true) end) end end
        return el
    end
    local TabSilent = Window:Tab("サイレント")
    local TabTrig = Window:Tab("トリガー")
    local TabESP = Window:Tab("ESP")
    local TabSys = Window:Tab("設定")
    do
        local sec = TabSilent:Section("サイレント")
        Tog(sec, "有効", "silent", function(v) if v then InstallHooks() end end)
        Tog(sec, "Mouse曲げ", "silentMouse", function(v) if v then InstallHooks() end end)
        Tog(sec, "Raycast曲げ", "silentRay", function(v) if v then InstallHooks() end end)
        Tog(sec, "カメラレイ曲げ", "silentCamRay", function(v) if v then InstallHooks() end end)
        Tog(sec, "マウス曲げ", "mouseBend", function(v) if v then InstallHooks() end end)
        Tog(sec, "射撃中のみ", "fireGate")
        local sec2 = TabSilent:Section("ターゲット")
        Drop(sec2, "狙う部位", "targetMode", { { "最も近い", "Closest" }, { "頭", "Head" }, { "胴体", "Torso" } })
        Drop(sec2, "優先度", "priority", { { "画面", "Screen" }, { "距離", "Distance" }, { "体力", "Health" } })
        Sli(sec2, "FOV", "fov", 40, 400, 5)
        Sli(sec2, "最大距離", "maxDist", 100, 1200, 25)
        Sli(sec2, "最大偏向角", "maxBend", 0, 120, 5)
        Tog(sec2, "壁チェック", "wallCheck")
        Tog(sec2, "チームチェック", "teamCheck")
        Tog(sec2, "スティッキー", "sticky")
        Tog(sec2, "保護チェック", "ffCheck")
        local sec3 = TabSilent:Section("予測")
        Tog(sec3, "予測", "prediction")
        Tog(sec3, "空中は胴体", "airTorso")
        Tog(sec3, "加重フィット", "fitRecent")
        Sli(sec3, "予測量", "predAmount", 0, 0.3, 0.005, 3)
        Tog(sec3, "Ping補正", "pingComp")
        Tog(sec3, "リゾルバ", "resolver")
        Drop(sec3, "武器種別", "weaponMode", { { "自動", "Auto" }, { "刀", "Knife" }, { "銃", "Gun" } })
        Sli(sec3, "投げ速度", "knifeSpeed", 60, 300, 5)
        Sli(sec3, "投げ落下補正", "knifeDrop", 0, 100, 5)
        Sli(sec3, "銃の到達時間", "gunTravel", 0, 0.15, 0.005, 3)
        local sec4 = TabSilent:Section("表示")
        Tog(sec4, "FOV円", "showFov")
        Tog(sec4, "ターゲット線", "showLine")
    end
    do
        local sec = TabTrig:Section("トリガー")
        Tog(sec, "有効", "trigger")
        Tog(sec, "全員オート", "multiFire")
        Tog(sec, "即時発射", "instantFire")
        Sli(sec, "発動遅延", "triggerDelay", 0, 600, 10)
        Sli(sec, "クールダウン", "triggerCooldown", 10, 1500, 10)
        Sli(sec, "範囲", "triggerRange", 30, 600, 10)
        Sli(sec, "斬撃範囲", "stabRange", 6, 30, 1)
        Tog(sec, "刀の自動投げ", "triggerThrow")
    end
    do
        local sec = TabESP:Section("ESP")
        Tog(sec, "有効", "esp")
        Tog(sec, "ボックス", "espChams")
        Tog(sec, "スケルトン", "espSkeleton")
        Tog(sec, "頭ドット", "espHeadDot")
        Tog(sec, "名前", "espName")
        Tog(sec, "武器で色分け", "espRoleColor")
        Tog(sec, "体力バー", "espHealth")
        Tog(sec, "距離", "espDistance")
        Sli(sec, "距離上限", "espMaxDist", 50, 1500, 25)
        Tog(sec, "画面外の矢印", "espArrows")
        Tog(sec, "ターゲット強調", "espTargetCol")
        Tog(sec, "ボックス輪郭", "espOutline")
        Tog(sec, "可視で色分け", "espVisCol")
        Drop(sec, "色", "espColor", { { "赤", "Red" }, { "緑", "Green" }, { "青", "Blue" }, { "紫", "Purple" }, { "白", "White" }, { "橙", "Orange" }, { "水色", "Cyan" }, { "桃", "Pink" } })
    end
    do
        local sec = TabSys:Section("状態")
        R.statusPara = sec:Paragraph("…")
        local secF = TabSys:Section("FPS")
        R.fpsPara = secF:Paragraph("…")
        Tog(secF, "FPSブースト", "fpsBoost", function() FpsApply() end)
        Tog(secF, "FPS表示", "showFpsHud")
        local secS = TabSys:Section("スピン")
        Tog(secS, "スピン", "spinBot")
        Sli(secS, "回転速度", "spinSpeed", 180, 3600, 60)
        local sec3 = TabSys:Section("設定ファイル")
        sec3:Button("保存", function() SaveConfig() end)
        sec3:Button("読込", function() LoadConfig(false) end)
        sec3:Button("推奨", function() ApplyPreset() end)
        sec3:Button("初期化", function() ResetConfig() end)
        sec3:Button("アンロード", function() CTL.Unload() end)
    end
    building = false
    R.guiKeyUsed = S.guiKey
end
R.buildGuiFn = BuildGui
Conn(UserInputService.InputBegan:Connect(function(input, gpe)
    if input.UserInputType == Enum.UserInputType.Touch then R.touchOnly = true end
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        R.inputs[input] = true
        R.inputDown = true
        R.inputStamp = os.clock()
    elseif input.UserInputType == Enum.UserInputType.Touch then
        if not R.touchOnly or gpe then
            R.inputs[input] = true
            R.inputDown = true
            R.inputStamp = os.clock()
        end
    end
end))
Conn(UserInputService.InputEnded:Connect(function(input)
    if R.inputs[input] then
        R.inputs[input] = nil
        if not next(R.inputs) then R.inputDown = false end
    end
end))
Conn(UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch then
        local d = nil
        pcall(function() d = input.Delta end)
        if d and (math.abs(d.X) > 0 or math.abs(d.Y) > 0) then
            local pos = nil
            pcall(function() pos = input.Position end)
            if pos and R.vpW and pos.X > R.vpW * 0.45 then
                R.dragAt = os.clock()
                R.winDrag = (R.winDrag or 0) + d.Magnitude
            end
        end
    end
end))
local function SetParaText(fr, text)
    if not fr then return end
    pcall(function()
        local l = fr:FindFirstChildOfClass("TextLabel", true)
        if l then l.Text = text end
    end)
end
local function UpdateStatus()
    local hookOk = R.hookMouse or R.hookRay
    local clsTx = R.myClass == "Knife" and "刀" or R.myClass == "Gun" and "銃" or "素手"
    local camTx = "カメラ未確認"
    pcall(function()
        local c = Cam()
        local char = CharOf(LocalPlayer)
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not c then camTx = "カメラ無し"
        elseif hum and c.CameraSubject == hum then camTx = "カメラ正常"
        elseif c.CameraSubject == nil then camTx = "カメラ相手なし"
        else camTx = "カメラ別物" end
    end)
    local stx = (hookOk and "フック有効" or (typeof(hookmetamethod) == "function" and "フック未確認" or "フック不可")) .. "・" .. clsTx .. "・" .. camTx
    if R.statusText ~= stx then
        R.statusText = stx
        SetParaText(R.statusPara, stx)
    end
    local ftx = string.format("現在 %d FPS", math.floor((R.fpsNow or 0) + 0.5))
    if R.fpsText ~= ftx then
        R.fpsText = ftx
        SetParaText(R.fpsPara, ftx)
    end
    if R.fpsHud then
        local hv = S.showFpsHud == true
        if R.fpsHud.Visible ~= hv then R.fpsHud.Visible = hv end
        if hv and R.fpsHud.Text ~= ftx then R.fpsHud.Text = ftx end
    end
end

local function CamWatch()
    if R.dead or R.charDead then return end
    if R.bindAt and os.clock() - R.bindAt < 2 then return end
    local ok, msg = pcall(function()
        local c = Cam()
        if not c then return nil end
        local char = CharOf(LocalPlayer)
        if not char then return nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum then return nil end
        local subj = c.CameraSubject
        if subj == nil then return "カメラ異常: 相手なし" end
        if subj ~= hum then
            if subj:IsA("Humanoid") then return "カメラ異常: 相手が他人のキャラ" end
            return "カメラ異常: 相手がパーツ"
        end
        if c.CameraType ~= Enum.CameraType.Custom then return "カメラ異常: 固定された種類" end
        local root = RootOf(char)
        if root and (c.CFrame.Position - root.Position).Magnitude > 80 then return "カメラ異常: キャラから遠い" end
        return nil
    end)
    if not ok then return end
    if msg then
        if R.camWatchMsg ~= msg or os.clock() - (R.camWatchAt or 0) > 3 then
            R.camWatchMsg = msg
            R.camWatchAt = os.clock()
            Notify(msg)
        end
    else
        R.camWatchMsg = nil
    end
end
local function SpinStep(dt)
    if not S.spinBot or R.charDead then return end
    local char = CharOf(LocalPlayer)
    local root = RootOf(char)
    if not char or not root then return end
    R.spinAng = (R.spinAng or 0) + math.rad(S.spinSpeed) * (dt or 0.016)
    local pos = root.Position
    local ang = R.spinAng % (math.pi * 2)
    pcall(function()
        root.CFrame = CFrame.new(pos) * CFrame.Angles(0, ang, 0)
    end)
end
local function TriggerStep()
    if not (S.trigger or S.multiFire) or R.charDead then return end
    if not R.part or not R.target or not R.rawPos then return end
    local c = Cam()
    if not c then return end
    local now = os.clock()
    if not S.multiFire and S.instantFire then
        if R.warmP ~= R.target or R.warmTick == nil or (R.tickId or 0) - R.warmTick > 1 then return end
        local charT = CharOf(R.target)
        local humT = HumOf(charT)
        if not charT or not humT or humT.Health <= 0 or R.part.Parent ~= charT or not IsEnemy(R.target) or InHidden(charT) or (S.ffCheck and HasFF(charT)) then return end
        if S.wallCheck and not Visible(R.target, R.part, charT) then return end
    end
    if not S.multiFire and not S.instantFire and S.wallCheck and not Visible(R.target, R.part, CharOf(R.target)) then return end
    local dist = (R.rawPos - c.CFrame.Position).Magnitude
    local cls = WeaponClass()
    local char = CharOf(LocalPlayer)
    local tool = char and char:FindFirstChildOfClass("Tool")
    if not tool then return end
    if not S.multiFire and not S.instantFire and now - (R.targetSince or 0) < S.triggerDelay / 1000 then return end
    local cdFloor = S.instantFire and 10 or 50
    if now - (R.lastTrigger or 0) < math.max(S.triggerCooldown, cdFloor) / 1000 then return end
    local function markFired()
        R.lastTrigger = now
        R.triggerPulse = now
        R.selfFireAt = now
    end
    if cls == "Knife" and dist > S.stabRange then
        if not S.triggerThrow then return end
        if not S.multiFire and dist > S.triggerRange then return end
        if R.throwBackoff and now < R.throwBackoff then return end
        local remote = nil
        pcall(function()
            for _, ch in ipairs(tool:GetChildren()) do
                if ch:IsA("RemoteEvent") and string.find(string.lower(ch.Name), "throw", 1, true) then remote = ch return end
            end
        end)
        if remote then
            markFired()
            pcall(function() remote:FireServer() end)
            return
        end
        local kp = nil
        pcall(function() if typeof(keypress) == "function" then kp = keypress end end)
        if not kp and not VIM then
            R.throwBackoff = now + 1
            return
        end
        markFired()
        local hold = 0.025 + math.random() * 0.02
        if kp then
            task.delay(hold, function() pcall(function() if typeof(keyrelease) == "function" then keyrelease(Enum.KeyCode.E.Value) end end) end)
            pcall(function() kp(Enum.KeyCode.E.Value) end)
        else
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                task.delay(hold, function() pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end) end)
            end)
        end
        return
    end
    if not S.multiFire and dist > S.triggerRange and cls ~= "Knife" then return end
    if not S.multiFire and cls == "Knife" and dist > S.triggerRange then return end
    local hasPress, hasClick = false, false
    if not R.touchOnly then
        pcall(function() hasPress = (typeof(mouse1press) == "function" and typeof(mouse1release) == "function") end)
        pcall(function() hasClick = (typeof(mouse1click) == "function") end)
    end
    markFired()
    pcall(function() tool:Activate() end)
    if R.touchOnly then
        local ap = R.aimPoint
        local remote = nil
        pcall(function()
            for _, ch in ipairs(tool:GetDescendants()) do
                if ch:IsA("RemoteEvent") then
                    local nm = string.lower(ch.Name)
                    if string.find(nm, "shoot", 1, true) or string.find(nm, "fire", 1, true) then remote = ch return end
                end
            end
        end)
        if remote then pcall(function() remote:FireServer() end) end
        local sent = false
        local dragging = os.clock() - (R.dragAt or 0) < 0.2
        if VIM and not dragging then
            pcall(function()
                local bs = Enum.UserInputState.Begin.Value
                VIM:SendTouchEvent(977001, bs, ap.X, ap.Y)
                sent = true
            end)
            pcall(function()
                local bs = Enum.UserInputState.Begin.Value
                VIM:SendTouchEvent(977001, ap.X, ap.Y, bs)
                sent = true
            end)
            if sent then BendNote("tap") end
            if sent then
                task.delay(0.03, function()
                    pcall(function() VIM:SendTouchEvent(977001, Enum.UserInputState.End.Value, ap.X, ap.Y) end)
                    pcall(function() VIM:SendTouchEvent(977001, ap.X, ap.Y, Enum.UserInputState.End.Value) end)
                end)
            end
        end
        if not sent and VIM and not dragging then
            pcall(function()
                VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, true, game, 0)
                task.delay(0.03, function() pcall(function() VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, false, game, 0) end) end)
            end)
        end
        task.delay(0.02, RestoreTouch)
    elseif hasPress then
        pcall(function()
            mouse1press()
            task.delay(0.03, function() pcall(mouse1release) end)
        end)
    elseif hasClick then
        pcall(mouse1click)
    elseif VIM then
        local ap = R.aimPoint
        pcall(function()
            VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, true, game, 0)
            task.delay(0.03, function() pcall(function() VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, false, game, 0) end) end)
        end)
    end
end
local function ClearPulseConns()
    if R.pulseConns then
        for _, cn in ipairs(R.pulseConns) do pcall(function() cn:Disconnect() end) end
    end
    R.pulseConns = {}
    R.pulsedTools = {}
end
local function PulseTool(tool)
    if not tool then return end
    local okT = false
    pcall(function() okT = tool:IsA("Tool") end)
    if not okT then return end
    if not R.pulsedTools then R.pulsedTools = {} end
    if R.pulsedTools[tool] then return end
    R.pulsedTools[tool] = true
    if not R.pulseConns then R.pulseConns = {} end
    pcall(function()
        local cn = tool.Activated:Connect(function()
            local nowP = os.clock()
            R.triggerPulse = nowP
            if nowP - (R.selfFireAt or 0) > 0.05 then R.inputPulse = nowP end
        end)
        R.pulseConns[#R.pulseConns + 1] = cn
    end)
end
local DiedConn = nil
local HealthConn = nil
local function BindLocalCharacter(char)
    R.bindAt = os.clock()
    R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil
    VisFilterChar = nil
    if DiedConn then pcall(function() DiedConn:Disconnect() end) DiedConn = nil end
    if HealthConn then pcall(function() HealthConn:Disconnect() end) HealthConn = nil end
    if R.actChildConn then pcall(function() R.actChildConn:Disconnect() end) R.actChildConn = nil end
    ClearPulseConns()
    pcall(function()
        for _, ch in ipairs(char:GetChildren()) do PulseTool(ch) end
        R.actChildConn = char.ChildAdded:Connect(function(ch) PulseTool(ch) RefreshClasses() end)
    end)
    local hum = HumOf(char)
    if hum then
        R.charDead = hum.Health <= 0
        DiedConn = hum.Died:Connect(function()
            R.charDead = true
            R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil
        end)
        HealthConn = hum.HealthChanged:Connect(function(hp)
            if hp > 0 and R.charDead and CharOf(LocalPlayer) == char then
                R.charDead = false
            end
        end)
    else
        R.charDead = true
        task.spawn(function()
            local h = nil
            pcall(function() h = char:WaitForChild("Humanoid", 5) end)
            if h and not R.dead and CharOf(LocalPlayer) == char then BindLocalCharacter(char) end
        end)
    end
end
pcall(function() R.touchOnly = UserInputService.TouchEnabled end)
pcall(function()
    Conn(UserInputService.LastInputTypeChanged:Connect(function(t)
        if R.touchOnly and t ~= Enum.UserInputType.Touch then RestoreTouch() end
    end))
end)
Conn(RunService.RenderStepped:Connect(function(dt)
    if R.dead then return end
    R.tickId = (R.tickId or 0) + 1
    if dt and dt > 0 and dt < 0.25 then R.dtEma = R.dtEma * 0.95 + dt * 0.05 end
    if dt and dt > 0.001 then local fi = 1 / dt if fi < 5000 then R.fpsNow = (R.fpsNow or 60) * 0.95 + fi * 0.05 end end
    if R.dtEma > 0.028 then R.loadTier = 2 elseif R.dtEma > 0.02 then R.loadTier = 1 else R.loadTier = 0 end
    R.visTtl = 0.1 + R.loadTier * 0.05
    R.rayMax = R.loadTier == 2 and 2 or 3
    R.aimPoint = AimPoint()
    if os.clock() > (R.errPause or 0) then
        local okA, okB = true, true
        if S.silent or S.trigger or S.showLine or S.multiFire then okA = pcall(SelectTarget) end
        if okA and not R.target and (S.silent or S.multiFire) and IsFiring() then pcall(FireAcquire) end
        okB = pcall(TriggerStep)
        if okA and okB then
            R.errStreak = 0
        else
            R.errStreak = (R.errStreak or 0) + 1
            if R.errStreak > 30 then
                R.errPause = os.clock() + 2
                R.errStreak = 0
            end
        end
    end
    pcall(SpinStep, dt)
    R.espFrame = R.espFrame + 1
    local espEvery = R.loadTier == 2 and 8 or (R.loadTier == 1 and 3 or 2)
    if R.espFrame % espEvery == 0 then pcall(RefreshESP) end
    local c = Cam()
    R.camObj = c
    if c then pcall(function() R.vpW = c.ViewportSize.X end) end
    if c and not R.charDead and not (R.bindAt and os.clock() - R.bindAt < 2) then
        local look = nil
        pcall(function() look = c.CFrame.LookVector end)
        if look then
            if R.lastLook then
                local dotv = math.clamp(R.lastLook:Dot(look), -1, 1)
                local deg = math.deg(math.acos(dotv))
                R.winRot = (R.winRot or 0) + deg
                if deg > 3 and os.clock() - (R.dragAt or 0) > 0.1 and os.clock() - (R.anomAt or 0) > 2 then
                    R.anomAt = os.clock()
                    local firing = IsFiring()
                    Notify(string.format("勝手に回転 %d° %s 的%s 曲げカ%d 本%d タ%d", math.floor(deg + 0.5), firing and "発射中" or "静止", R.target and "あり" or "なし", R.bendCam or 0, R.bendWs or 0, R.bendTap or 0))
                end
            end
            R.lastLook = look
        end
    else
        R.lastLook = nil
    end
    if os.clock() - (R.winT or 0) >= 0.3 then
        if (R.winDrag or 0) > 40 and (R.winRot or 0) < 1 and not R.charDead and not R.dead and os.clock() - (R.anomAt2 or 0) > 2 then
            R.anomAt2 = os.clock()
            Notify("ドラッグしても回らない")
        end
        R.winT = os.clock()
        R.winDrag = 0
        R.winRot = 0
    end
    FovRing.Visible = S.showFov and S.silent
    if FovRing.Visible then
        local effFov = S.fov * (R.part and 1.4 or 1)
        if R.ringX ~= R.aimPoint.X or R.ringY ~= R.aimPoint.Y or R.ringF ~= effFov then
            R.ringX, R.ringY, R.ringF = R.aimPoint.X, R.aimPoint.Y, effFov
            FovRing.Position = UDim2.new(0, R.aimPoint.X, 0, R.aimPoint.Y)
            FovRing.Size = UDim2.new(0, effFov * 2, 0, effFov * 2)
        end
        local wantCol = R.part and R.colGreen or R.colWhite
        if R.ringCol ~= wantCol then
            R.ringCol = wantCol
            FovStroke.Color = wantCol
        end
    end
    if S.showLine and R.part and R.pos and c then
        local sp, on = c:WorldToViewportPoint(R.pos)
        if on then
            local from = R.aimPoint
            local to = Vector2.new(sp.X, sp.Y)
            local diff = to - from
            LineF.Visible = true
            LineF.Position = UDim2.new(0, from.X, 0, from.Y)
            LineF.Size = UDim2.new(0, diff.Magnitude, 0, 1)
            LineF.Rotation = math.deg(math.atan2(diff.Y, diff.X))
        else
            LineF.Visible = false
        end
    else
        LineF.Visible = false
    end
end))
task.spawn(function()
    local tick = 0
    while not R.dead do
        tick = tick + 1
        pcall(UpdateStatus)
        if R.touchOnly then
            local lt = nil
            pcall(function() lt = UserInputService:GetLastInputType() end)
            if lt ~= nil and lt ~= Enum.UserInputType.Touch then
                R.guardStuck = (R.guardStuck or 0) + 1
                if R.guardStuck >= 4 then
                    R.guardStuck = 2
                    task.spawn(function()
                        task.wait(0.05)
                        if R.dead then return end
                        R.pmCache = nil
                        local pm2 = ControlsModule()
                        if pm2 then
                            local okE2 = pcall(function() pm2:Enable() end)
                            if not okE2 then R.pmCache = nil end
                        end
                        R.restoreAt = nil
                        RestoreTouch(true)
                    end)
                elseif R.guardStuck == 2 then
                    RestoreTouch(true)
                else
                    RestoreTouch()
                end
            else
                R.guardStuck = 0
            end
        end
        if R.inputDown and os.clock() - (R.inputStamp or 0) > 3 then
            R.inputs = {}
            R.inputDown = false
        end
        if tick % 3 == 0 then pcall(RefreshClasses) end
        if tick % 2 == 0 then pcall(CamWatch) end
        task.wait(0.15)
    end
end)
local function WatchPlayer(p)
    if p == LocalPlayer then return end
    CharConn(p, p.CharacterAdded:Connect(function()
        R.classCache[p] = nil
        R.velCache[p] = nil
        R.visCache[p] = nil
        R.bboxCache[p] = nil
        R.partsCache[p] = nil
        R.teamCache[p] = nil
        R.classTool[p] = nil
        R.className[p] = nil
        R.classKids[p] = nil
        R.espFailP[p] = nil
        local eo = R.espObjs[p]
        if eo then eo.projP, eo.projOn, eo.hpCol, eo.hpColF, eo.infoKey, eo.boneChar, eo.boneParts, eo.boneList = nil, nil, nil, nil, nil, nil, nil, nil eo.nameKey = false end
        if R.target == p then R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil end
    end))
end
for _, p in ipairs(Players:GetPlayers()) do WatchPlayer(p) end
pcall(function()
    Conn(LocalPlayer:GetPropertyChangedSignal("Team"):Connect(function() R.teamCache = {} RefreshClasses() end))
    Conn(LocalPlayer:GetPropertyChangedSignal("TeamColor"):Connect(function() R.teamCache = {} RefreshClasses() end))
end)
Conn(Players.PlayerAdded:Connect(function(p) R.playerList = nil WatchPlayer(p) end))
Conn(Players.PlayerRemoving:Connect(function(p)
    ClearESP(p)
    R.classCache[p] = nil
    R.velCache[p] = nil
    R.visCache[p] = nil
    R.bboxCache[p] = nil
    R.partsCache[p] = nil
    R.teamCache[p] = nil
    R.classTool[p] = nil
    R.className[p] = nil
    R.classKids[p] = nil
    R.espFailP[p] = nil
    if R.multiCurP == p then R.multiCurP = nil end
    R.playerList = nil
    local t = R.charConns[p]
    if t then
        for _, cn in ipairs(t) do pcall(function() cn:Disconnect() end) end
        R.charConns[p] = nil
    end
    if R.target == p then R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil end
end))
Conn(LocalPlayer.CharacterAdded:Connect(function(char)
    task.spawn(function()
        task.wait(0.1)
        if not R.dead and CharOf(LocalPlayer) == char then BindLocalCharacter(char) end
    end)
end))
Conn(LocalPlayer.CharacterRemoving:Connect(function()
    R.charDead = true
    R.target, R.part, R.pos, R.rawPos = nil, nil, nil, nil
end))
local function Unload()
    if R.dead then return end
    R.dead = true
    if VIM then
        local ap = R.aimPoint or Vector2.new(0, 0)
        local ev = Enum.UserInputState.End.Value
        pcall(function() VIM:SendTouchEvent(977001, ev, ap.X, ap.Y) end)
        pcall(function() VIM:SendTouchEvent(977001, ap.X, ap.Y, ev) end)
        pcall(function() VIM:SendTouchEvent(91237, ev, 3, 3) end)
        pcall(function() VIM:SendTouchEvent(91237, 3, 3, ev) end)
        pcall(function() VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, false, game, 0) end)
        pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end)
    end
    if typeof(mouse1release) == "function" then pcall(mouse1release) end
    if typeof(keyrelease) == "function" then pcall(function() keyrelease(Enum.KeyCode.E.Value) end) end
    if CTL.Key then Env[CTL.Key] = nil end
    S.silent = false
    S.esp = false
    S.fpsBoost = false
    pcall(FpsApply)
    for p in pairs(R.espObjs) do ClearESP(p) end
    for _, t in pairs(R.charConns) do
        for _, cn in ipairs(t) do pcall(function() cn:Disconnect() end) end
    end
    R.charConns = {}
    if DiedConn then pcall(function() DiedConn:Disconnect() end) DiedConn = nil end
    if HealthConn then pcall(function() HealthConn:Disconnect() end) HealthConn = nil end
    if R.actChildConn then pcall(function() R.actChildConn:Disconnect() end) R.actChildConn = nil end
    ClearPulseConns()
    for _, c in ipairs(R.conns) do pcall(function() c:Disconnect() end) end
    if R.fpsConn then pcall(function() R.fpsConn:Disconnect() end) R.fpsConn = nil end
    pcall(function() if OSAGE then OSAGE:Unload() end end)
    pcall(function() Overlay:Destroy() end)
end
CTL.Unload = Unload
LoadConfig(true)
S.trigger = false
S.multiFire = false
pcall(BuildGui)
if S.silent then InstallHooks() end
if S.fpsBoost then FpsApply() end
RefreshClasses()
do
    local char = CharOf(LocalPlayer)
    if char then BindLocalCharacter(char) end
end
UpdateStatus()
Notify("読み込み完了")
