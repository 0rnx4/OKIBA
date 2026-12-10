local Env = (typeof(getgenv) == "function" and getgenv()) or _G
local prevInst = {}
for _, v in pairs(Env) do
	if typeof(v) == "table" and typeof(v.Settings) == "table" and typeof(v.Runtime) == "table" and typeof(v.Key) == "string" and not v.Runtime.dead then
		prevInst[#prevInst + 1] = v
	end
end
for _, v in ipairs(prevInst) do
	if v.Unload then pcall(v.Unload) end
end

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
local HttpService = CRef(game:GetService("HttpService"))
local Stats = CRef(game:GetService("Stats"))
local Workspace = CRef(game:GetService("Workspace"))
local Lighting = CRef(game:GetService("Lighting"))
local ReplicatedStorage = nil
pcall(function() ReplicatedStorage = CRef(game:GetService("ReplicatedStorage")) end)
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)

local LocalPlayer = Players.LocalPlayer
for _ = 1, 150 do
	if LocalPlayer then break end
	task.wait(0.2)
	LocalPlayer = Players.LocalPlayer
end
if not LocalPlayer then return end

local Mouse = nil
pcall(function() Mouse = LocalPlayer:GetMouse() end)

local VERSION = "v23.7"
local CFG_FILE = "settings_cache.json"
local WINDUI_URL = "https://raw.githubusercontent.com/Footagesus/WindUI/d2c9bac5f96f997418d680d19cb759892542e492/dist/main.lua"
local TOUCH_ID_CORNER = 91237
local TOUCH_ID_FIRE = 977001
local GRAV = 196.2

local S = {
	silent = true, silentMouse = true, silentRay = true, silentCamRay = true, fireGate = true,
	weaponMode = "Auto", knifeSpeed = 135, knifeDrop = 45, gunTravel = 0.015,
	priority = "Screen", maxDist = 800, maxBend = 0,
	trigger = false, multiFire = false, triggerDelay = 0, triggerCooldown = 380,
	instantFire = true, triggerRange = 300, triggerThrow = false,
	spinBot = false, spinSpeed = 720, stabRange = 14,
	espRoleColor = true, fov = 140, showFov = true, showLine = false, hitChance = 100,
	prediction = true, predAmount = 0.05, pingComp = true, targetMode = "Closest",
	sticky = false, predSelect = true, ffCheck = true, airTorso = true,
	fitRecent = true, partSurf = true, wallCheck = true, teamCheck = true, resolver = true, aimJitter = 0,
	esp = true, espChams = true, espName = true, espHealth = true, espDistance = true,
	espColor = "Red", espSkeleton = false, espTracer = false, espBoxStyle = "Box",
	espFill = false, espHeadDot = false, espArrows = true, espTargetCol = true,
	espDim = true, espOutline = true, espVisCol = true, espDistFade = true, espHpSmooth = true,
	espSkelMode = "Health", espSkelCol = "White", espSkelOutline = true, espSkelJoints = false,
	espSkelThick = 1, espWeaponName = false, showFpsHud = false, espMaxDist = 800,
	fpsBoost = false, fpsUltra = false, fpsUnlock = false,
	theme = "Dark", guiKey = "RightShift",
}

local R = {
	dead = false, unloading = false, charDead = true,
	target = nil, part = nil, pos = nil, posAt = nil, rawPos = nil, predVel = nil,
	targetSince = 0, targetKey = math.huge, holdUntil = 0,
	warmP = nil, warmTick = nil, multiCurP = nil, multiKeepAt = nil, scanKeepAt = nil,
	multiShotAt = {}, multiSince = nil, posPart = nil,
	aimPoint = Vector2.new(0, 0),
	chanceOk = true, chanceAt = 0,
	inputs = {}, inputDown = false, inputStamp = 0, touchOnly = false,
	myClass = nil, myTeamKey = "",
	classCache = {}, velCache = {}, visCache = {}, bboxCache = {},
	partsCache = {}, teamCache = {}, classTool = {}, className = {},
	rootCache = setmetatable({}, { __mode = "k" }),
	jitter = nil, stickyEnt = {}, emptyParts = {},
	playerList = nil, playerListAt = 0,
	lastTrigger = 0, triggerPulse = 0,
	espFrame = 0, espFailAt = 0, espObjs = {},
	selfRay = false, hookMouse = false, hookRay = false, hasGnc = false,
	conns = {}, charConns = {}, pulsedTools = setmetatable({}, { __mode = "k" }), pulsedConns = setmetatable({}, { __mode = "k" }),
	dtEma = 1 / 60, fpsNow = 60, loadTier = 0, visTtl = 0.1, rayMax = 4, tickId = 0,
	camObj = Workspace.CurrentCamera, spinAng = 0,
	guiSyncFns = nil, windWindow = nil, windUI = nil, windErr = nil, guiOpen = false, guiOk = false,
	colWhite = nil, colGreen = nil, actChildConn = nil, actRemConn = nil, overlay = nil,
	fovRing = nil, fovStroke = nil, lineF = nil,
	myChar = nil, errHudN = 0,
	statusPara = nil, fpsPara = nil, statusText = nil, fpsText = nil, fpsHud = nil, errHud = nil,
	drawText = false, drawLine = false,
	cmpFn = function(a, b) return a.key < b.key end,
}

local ErrState = { streak = 0, pause = 0, log = {}, logAt = {}, last = nil }
local AimState = { pingEma = nil, pingV = 60, pingAt = 0, tsTool = nil, tsVal = nil, hiddenFolder = nil, hiddenAt = 0, bendAt = nil, bendVal = true, throwBackoff = nil, hookRetryAt = 0, lastEspOn = S.esp }
local FpsState = { orig = nil, lit = nil, ter = nil, qual = nil, capPrev = nil, conn = nil, litConn = nil, charSet = nil, charAt = 0, scanGen = 0 }
local TouchState = { pmCache = nil, tgCache = nil, restoreAt = nil, guardStuck = 0 }
local OverlayState = { ringX = nil, ringY = nil, ringF = nil, ringCol = nil }

local RName
do
	local rng = Random.new()
	local chars = "abcdefghijklmnopqrstuvwxyz0123456789"
	function RName()
		local out = table.create(12)
		for i = 1, 12 do
			local n = rng:NextInteger(1, #chars)
			out[i] = string.sub(chars, n, n)
		end
		return table.concat(out)
	end
end

local CTL = { Settings = S, Runtime = R, App = "MVS2", Version = VERSION, Unload = function()
	R.dead = true
	if R.overlay then pcall(function() R.overlay:Destroy() end) R.overlay = nil end
end }
local CTLKey = RName()
CTL.Key = CTLKey
Env[CTLKey] = CTL

local function IsFinite(n)
	return typeof(n) == "number" and n == n and math.abs(n) < 1e9
end

local function Conn(c)
	if c then R.conns[#R.conns + 1] = c end
	return c
end

local function CharConn(p, c)
	if not c then return nil end
	local t = R.charConns[p]
	if not t then
		t = {}
		R.charConns[p] = t
	end
	t[#t + 1] = c
	return c
end

local function Disc(c)
	if c then pcall(function() c:Disconnect() end) end
end

local function DiscAll(t)
	if not t then return end
	for _, c in ipairs(t) do Disc(c) end
end

local function LogErr(tag, err)
	local now = os.clock()
	if now - (ErrState.logAt[tag] or -10) < 1 then return end
	ErrState.logAt[tag] = now
	local log = ErrState.log
	log[#log + 1] = { tag = tag, err = tostring(err), at = now }
	if #log > 32 then table.remove(log, 1) end
	ErrState.last = tag .. ": " .. tostring(err)
end

local function ClearTarget()
	R.target, R.part, R.pos, R.rawPos, R.predVel = nil, nil, nil, nil, nil
	R.targetKey, R.holdUntil, R.warmP, R.warmTick = math.huge, 0, nil, nil
	if R.stickyEnt then R.stickyEnt.p, R.stickyEnt.char, R.stickyEnt.part = nil, nil, nil end
end

local PLAYER_CACHES = {
	"classCache", "velCache", "visCache", "bboxCache",
	"partsCache", "teamCache", "classTool", "className",
}
local function ClearPlayerCaches(p)
	for _, name in ipairs(PLAYER_CACHES) do R[name][p] = nil end
	if R.jitter then R.jitter[p] = nil end
	R.multiShotAt[p] = nil
	local eo = R.espObjs[p]
	if eo then eo.geo, eo.geoChar, eo.hpFrac, eo.alphaCur, eo.arrowAng = nil, nil, nil, nil, nil end
end

local function Cam()
	return Workspace.CurrentCamera
end

local function CharOf(p)
	local ok, c = pcall(function() return p.Character end)
	return ok and c or nil
end

local function HumOf(c)
	return c and c:FindFirstChildOfClass("Humanoid") or nil
end

local function PartOf(c, name)
	if not c then return nil end
	local p = c:FindFirstChild(name)
	return (p and p:IsA("BasePart")) and p or nil
end

local function RootOf(c)
	if not c then return nil end
	local r = R.rootCache[c]
	if r and r.Parent == c then return r end
	r = PartOf(c, "HumanoidRootPart") or PartOf(c, "Torso") or PartOf(c, "Head")
	if r then R.rootCache[c] = r end
	return r
end

local function PlayerList()
	local now = os.clock()
	if R.playerList and now - R.playerListAt < 0.3 then return R.playerList end
	R.playerList = Players:GetPlayers()
	R.playerListAt = now
	return R.playerList
end

local function PingMs()
	local now = os.clock()
	if now - AimState.pingAt < 0.5 then return AimState.pingV end
	AimState.pingAt = now
	local v = nil
	pcall(function() v = LocalPlayer:GetNetworkPing() * 1000 end)
	if not v or v <= 0 then
		pcall(function()
			local item = Stats.Network.ServerStatsItem:FindFirstChild("Data Ping")
			if item then v = item:GetValue() end
		end)
	end
	if v and v > 0 and v < 2000 then
		AimState.pingV = AimState.pingV * 0.6 + v * 0.4
	end
	return AimState.pingV
end

local function InHidden(char)
	if not char then return false end
	local now = os.clock()
	if now - AimState.hiddenAt > 3 then
		AimState.hiddenAt = now
		AimState.hiddenFolder = nil
		if ReplicatedStorage then
			pcall(function() AimState.hiddenFolder = ReplicatedStorage:FindFirstChild("HiddenCharacters") end)
		end
	end
	return AimState.hiddenFolder ~= nil and char:IsDescendantOf(AimState.hiddenFolder)
end

local function HasFF(char)
	return char ~= nil and char:FindFirstChildOfClass("ForceField") ~= nil
end

local function IsAirborne(char)
	local hum = HumOf(char)
	if not hum then return false end
	local ok, st = pcall(function() return hum:GetState() end)
	return ok and (st == Enum.HumanoidStateType.Freefall or st == Enum.HumanoidStateType.Jumping)
end

local function Project(cam, worldPos, aim)
	local sp, on = cam:WorldToViewportPoint(worldPos)
	local dx, dy = sp.X - aim.X, sp.Y - aim.Y
	return sp, on, math.sqrt(dx * dx + dy * dy)
end

local TOOL_WORDS = {
	knife = { "knife", "dagger", "blade", "katana", "sword", "kunai", "scythe", "axe", "shank", "shiv" },
	gun = { "gun", "revolver", "pistol", "sheriff", "blaster", "rifle", "shooter" },
}

local function NameHas(name, words)
	local low = string.lower(name)
	for _, w in ipairs(words) do
		if string.find(low, w, 1, true) then return true end
	end
	return false
end

local function ToolClass(tool)
	if not tool or not tool:IsA("Tool") then return nil end
	if tool.Name == "Knife" then return "Knife" end
	if tool.Name == "Gun" then return "Gun" end
	if NameHas(tool.Name, TOOL_WORDS.knife) then return "Knife" end
	if NameHas(tool.Name, TOOL_WORDS.gun) then return "Gun" end
	for _, ch in ipairs(tool:GetChildren()) do
		if NameHas(ch.Name, TOOL_WORDS.knife) then return "Knife" end
		if NameHas(ch.Name, TOOL_WORDS.gun) then return "Gun" end
	end
	return nil
end

local function TeamFields(pl)
	local team, color, attr, neu = nil, nil, nil, false
	pcall(function()
		team = pl.Team
		color = pl.TeamColor
		attr = pl:GetAttribute("Team")
		neu = pl.Neutral
	end)
	return team, color, attr, neu
end

local function RefreshClasses()
	local lt, lc, la, ln = TeamFields(LocalPlayer)
	local tkey = tostring(lt) .. "/" .. tostring(lc) .. "/" .. tostring(la) .. "/" .. tostring(ln)
	if tkey ~= R.myTeamKey then
		R.myTeamKey = tkey
		R.teamCache = {}
	end
	for _, p in ipairs(PlayerList()) do
		local char = CharOf(p)
		local tool = char and char:FindFirstChildOfClass("Tool") or nil
		local tname = tool and tool.Name or nil
		if R.classTool[p] ~= tool or R.className[p] ~= tname then
			R.classTool[p] = tool
			R.className[p] = tname
			local cls = tool and ToolClass(tool) or nil
			if p == LocalPlayer then R.myClass = cls else R.classCache[p] = cls end
		end
	end
end

local function WeaponClass()
	if S.weaponMode == "Auto" then return R.myClass end
	return S.weaponMode
end

local function IsEnemy(p)
	if p == LocalPlayer then return false end
	if not S.teamCheck then return true end
	local pt, pc2, pa, pneu = TeamFields(p)

	local tc = R.teamCache[p]
	if tc and tc.key == R.myTeamKey and tc.team == pt and tc.color == pc2 and tc.attr == pa and tc.neu == pneu then
		return tc.enemy
	end

	local enemy = true
	local lt, lc, la, lneu = TeamFields(LocalPlayer)

	if lt ~= nil and pt ~= nil then
		enemy = (lt ~= pt)
	elseif la ~= nil and pa ~= nil then
		enemy = (la ~= pa)
	elseif lneu and pneu then
		enemy = true
	elseif lc ~= nil and pc2 ~= nil then
		enemy = (lc ~= pc2)
	end

	R.teamCache[p] = { enemy = enemy, key = R.myTeamKey, team = pt, color = pc2, attr = pa, neu = pneu }
	return enemy
end

local function IsValidTarget(p, checkFF)
	if not p or not IsEnemy(p) then return nil end
	local char = CharOf(p)
	local hum = HumOf(char)
	if not char or not hum or hum.Health <= 0 or InHidden(char) then return nil end
	if checkFF and S.ffCheck and HasFF(char) then return nil end
	return char, hum, RootOf(char)
end

local function VelTrack(p, root)
	local now = os.clock()
	local pos = root.Position
	local raw = Vector3.zero
	pcall(function() raw = root.AssemblyLinearVelocity end)
	if not (IsFinite(raw.X) and IsFinite(raw.Y) and IsFinite(raw.Z)) then raw = Vector3.zero end

	local e = R.velCache[p]
	if not e or e.root ~= root then
		e = {
			root = root, buf = {}, vel = raw, acc = Vector3.zero,
			turnAt = nil, pvx = nil, pvz = nil, fx = nil, fy = nil, fz = nil,
			resid = nil, cacheTick = nil, cacheLast = nil, fitT = nil,
		}
		R.velCache[p] = e
	end

	local buf = e.buf
	local last = buf[#buf]
	if last and (pos - Vector3.new(last.x, last.y, last.z)).Magnitude > 45 then
		e.buf = {}
		buf = e.buf
		last = nil
		e.turnAt, e.pvx, e.pvz, e.fx, e.fy, e.fz, e.resid, e.cacheTick, e.cacheLast, e.fitT = nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
	end

	if e.cacheTick == R.tickId and last ~= nil and last == e.cacheLast and now - last.t < 0.012 then
		return e.vel, e.acc, buf
	end

	if not last or now - last.t >= 0.012 then
		buf[#buf + 1] = { t = now, x = pos.X, y = pos.Y, z = pos.Z }
		if #buf > 28 then table.remove(buf, 1) end
	end

	if #buf < 3 then
		e.vel, e.acc = raw, Vector3.zero
		e.fx, e.fy, e.fz, e.resid = nil, nil, nil, nil
		return raw, e.acc, buf
	end

	local winLen = (e.turnAt and now - e.turnAt < 0.22) and math.max(0.1, now - e.turnAt + 0.06) or 0.35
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
			local w = useW and math.exp(tau / 0.13) or 1
			local t2 = tau * tau
			s0, s1, s2, s3, s4 = s0 + w, s1 + w * tau, s2 + w * t2, s3 + w * t2 * tau, s4 + w * t2 * t2
			tx0, tx1, tx2 = tx0 + w * sm.x, tx1 + w * sm.x * tau, tx2 + w * sm.x * t2
			ty0, ty1, ty2 = ty0 + w * sm.y, ty1 + w * sm.y * tau, ty2 + w * sm.y * t2
			tz0, tz1, tz2 = tz0 + w * sm.z, tz1 + w * sm.z * tau, tz2 + w * sm.z * t2
			cnt = cnt + 1
		end
	end

	if cnt < 3 then
		e.vel, e.acc = raw, Vector3.zero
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

	if not (IsFinite(vx) and IsFinite(vy) and IsFinite(vz) and IsFinite(ax) and IsFinite(ay) and IsFinite(az)) then
		e.vel, e.acc = raw, Vector3.zero
		e.fx, e.fy, e.fz, e.resid = nil, nil, nil, nil
		return raw, e.acc, buf
	end

	if IsFinite(c0x) and IsFinite(c0y) and IsFinite(c0z) then
		e.fx, e.fy, e.fz = c0x, c0y, c0z
	else
		e.fx, e.fy, e.fz = nil, nil, nil
	end

	if useW and e.fx then
		local resSum, resW = 0, 0
		for i = 1, #buf do
			local sm = buf[i]
			if sm.t >= win then
				local tau = sm.t - now
				local w = math.exp(tau / 0.13)
				local dx = sm.x - (c0x + vx * tau + 0.5 * ax * tau * tau)
				local dy = sm.y - (c0y + vy * tau + 0.5 * ay * tau * tau)
				local dz = sm.z - (c0z + vz * tau + 0.5 * az * tau * tau)
				resSum = resSum + w * (dx * dx + dy * dy + dz * dz)
				resW = resW + w
			end
		end
		e.resid = resW > 0 and math.sqrt(resSum / resW) or nil
	else
		e.resid = nil
	end

	local lastSm = buf[#buf]
	if S.resolver and e.pvx and lastSm and e.fitT ~= lastSm.t then
		local pm = math.sqrt(e.pvx * e.pvx + e.pvz * e.pvz)
		local cm = math.sqrt(vx * vx + vz * vz)
		if pm > 4 and cm > 4 and (e.pvx * vx + e.pvz * vz) / (pm * cm) < -0.2 then
			e.turnAt = now
		end
	end
	if lastSm and e.fitT ~= lastSm.t then
		e.fitT = lastSm.t
		e.pvx, e.pvz = vx, vz
	end

	local rawFit = Vector3.new(vx, vy, vz)
	local fitW = (S.resolver and (rawFit - raw).Magnitude > 120) and 0.45 or 0.8
	local vel = rawFit * fitW + raw * (1 - fitW)
	local acc = Vector3.new(ax, ay, az)
	if vel.Magnitude > 320 then vel = raw end
	local hv = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	if hv > 60 then
		local sc = 60 / hv
		vel = Vector3.new(vel.X * sc, vel.Y, vel.Z * sc)
	end
	if acc.Magnitude > 400 then acc = acc.Unit * 400 end
	if S.resolver then
		local rd = vel - e.vel
		if rd.Magnitude > 90 then vel = e.vel + rd * 0.45 end
	end
	if vel.Magnitude < 0.75 then vel = Vector3.zero end

	e.vel, e.acc = vel, acc
	e.cacheTick, e.cacheLast = R.tickId, buf[#buf]
	return vel, acc, buf
end

local function JitterVec(p, part)
	if not (S.aimJitter and S.aimJitter > 0) then return nil end
	if not R.jitter then R.jitter = {} end
	local je = R.jitter[p]
	local jnow = os.clock()
	if not je or je.part ~= part or jnow - je.at > 0.12 then
		local m = part.Size.Magnitude * 0.5 * (S.aimJitter / 100)
		je = {
			at = jnow,
			part = part,
			vec = Vector3.new((math.random() * 2 - 1) * m, (math.random() * 2 - 1) * m * 0.6, (math.random() * 2 - 1) * m),
		}
		R.jitter[p] = je
	end
	return je.vec
end

local function Predict(p, part, char, commit)
	local pos = part.Position
	if not S.prediction then
		if commit then R.predVel = nil end
		local jv0 = JitterVec(p, part)
		local res = jv0 and (pos + jv0) or pos
		return res, res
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
					vel = vel - lat * ((vel.X * lat.X + vel.Z * lat.Z) * 0.65)
					acc = acc - lat * ((acc.X * lat.X + acc.Z * lat.Z) * 0.7)
				end
			end
		end
	end

	local t = S.predAmount
	if S.pingComp then
		local pe = AimState.pingEma or PingMs()
		t = t + (pe / 1000) * 0.5 + math.min(R.dtEma or 0.016, 0.033)
	end

	local cls = WeaponClass()
	local flyT = 0
	if cls == "Knife" then
		local lc = R.myChar or CharOf(LocalPlayer)
		local lroot = lc and RootOf(lc)
		local origin = lroot and lroot.Position or pos
		local spd = S.knifeSpeed
		local ltool = lc and lc:FindFirstChildOfClass("Tool")
		if AimState.tsTool ~= ltool then
			AimState.tsTool = ltool
			AimState.tsVal = nil
			if ltool then
				pcall(function()
					local a = ltool:GetAttribute("ThrowSpeed")
					if typeof(a) == "number" and a >= 20 then AimState.tsVal = a end
				end)
			end
		end
		if AimState.tsVal then spd = AimState.tsVal end
		local denom = math.max(spd, 20)
		flyT = (pos - origin).Magnitude / denom
		flyT = ((pos + vel * flyT) - origin).Magnitude / denom
		t = math.min(t + flyT, 3.0)
	else
		t = math.min(t + S.gunTravel, 0.5)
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
		local corrY = math.clamp(-0.5 * GRAV * t * t - acc.Y * (0.5 * t * t * 0.25 * conf), -80, 0)
		out = out + Vector3.new(0, corrY, 0)
	end
	if commit then R.predVel = vel + acc * (t * conf) end
	local jv = JitterVec(p, part)
	if jv then
		if S.partSurf and R.loadTier < 2 then
			local cf = part.CFrame
			local rv, uv, lv = cf.RightVector, cf.UpVector, cf.LookVector
			local lx = math.clamp(jv:Dot(rv), -part.Size.X * 0.5, part.Size.X * 0.5)
			local ly = math.clamp(jv:Dot(uv), -part.Size.Y * 0.5, part.Size.Y * 0.5)
			local lz = math.clamp(jv:Dot(lv), -part.Size.Z * 0.5, part.Size.Z * 0.5)
			out = out + rv * lx + uv * ly + lv * lz
		else
			out = out + jv
		end
	end
	local flatOut = out
	if cls == "Knife" and flyT > 0.02 then
		out = out + Vector3.new(0, 0.5 * GRAV * flyT * flyT * (S.knifeDrop / 100), 0)
	end
	return out, flatOut
end

local VisParams = RaycastParams.new()
VisParams.FilterType = Enum.RaycastFilterType.Exclude
VisParams.IgnoreWater = true
local VisFilter = { char = nil, cam = nil }

local function SyncVisFilter()
	local lc = R.myChar or CharOf(LocalPlayer)
	local c = Cam()
	if lc == VisFilter.char and c == VisFilter.cam then return end
	VisFilter.char, VisFilter.cam = lc, c
	local filt = {}
	if lc then filt[#filt + 1] = lc end
	if c then filt[#filt + 1] = c end
	VisParams.FilterDescendantsInstances = filt
end

local RayBudget = { n = 0, at = 0 }
local function Visible(p, part, char)
	if not S.wallCheck then return true end
	local now = os.clock()
	if now - RayBudget.at > 0.05 then
		RayBudget.at = now
		RayBudget.n = 0
	end
	local e = R.visCache[p]
	if e and e.part == part and now - e.at < R.visTtl and (part.Position - e.pos).Magnitude < 1.75 then
		return e.v
	end
	if RayBudget.n >= R.rayMax then
		if e and e.part == part and now - e.at < 0.3 then return e.v end
		return false
	end
	local c = Cam()
	if not c then return true end
	SyncVisFilter()
	local origin = c.CFrame.Position
	RayBudget.n = RayBudget.n + 1
	R.selfRay = true
	local okRay, res = pcall(function() return Workspace:Raycast(origin, part.Position - origin, VisParams) end)
	R.selfRay = false
	if not okRay then return true end
	local v = not (res and not (char and res.Instance and res.Instance:IsDescendantOf(char)))
	R.visCache[p] = { v = v, at = now, pos = part.Position, part = part }
	return v
end

local GuiInsetCache = { v = Vector2.zero, at = 0 }
local function AimPoint()
	local c = Cam()
	if R.touchOnly and c then return Vector2.new(c.ViewportSize.X / 2, c.ViewportSize.Y / 2) end
	local ok, p = pcall(function() return UserInputService:GetMouseLocation() end)
	if ok and p then
		local now = os.clock()
		if now - GuiInsetCache.at > 1 then
			GuiInsetCache.at = now
			pcall(function()
				local inset = game:GetService("GuiService"):GetGuiInset()
				if typeof(inset) == "Vector2" then GuiInsetCache.v = inset end
			end)
		end
		return p - GuiInsetCache.v
	end
	if c then return Vector2.new(c.ViewportSize.X / 2, c.ViewportSize.Y / 2) end
	return Vector2.zero
end

local function RollChance()
	local now = os.clock()
	if now - R.chanceAt > 0.15 then
		R.chanceAt = now
		R.chanceOk = (math.random(1, 100) <= S.hitChance)
	end
	return R.chanceOk
end

local CANDS, PART_BONUS = {}, {}
do
	local defs = {
		{ "Head", 0 }, { "UpperTorso", 16 }, { "Torso", 16 },
		{ "HumanoidRootPart", 10 }, { "LowerTorso", 12 },
	}
	for _, d in ipairs(defs) do
		CANDS[#CANDS + 1] = d[1]
		PART_BONUS[d[1]] = d[2]
	end
end
local K = { FAR_DIST = 150, FAR_BONUS = 30, FOV_HOLD = 1.4 }
local function IsTorsoPart(name)
	return name == "UpperTorso" or name == "Torso" or name == "HumanoidRootPart"
end

local function PartsFor(p, char)
	local pc = R.partsCache[p]
	local stale = false
	if pc and pc.char == char then
		for _, pt in ipairs(pc.list) do
			if pt.Parent ~= char then stale = true break end
		end
		if not stale and (#pc.list < 3 or not pc.Head) and os.clock() - (pc.at or 0) > 1.5 then
			stale = true
		end
	end
	if not pc or pc.char ~= char or stale then
		pc = { char = char, at = os.clock(), list = nil, one = nil } -- one は共有バッファ、保持禁止
		local list = {}
		for _, n in ipairs(CANDS) do
			local pt = PartOf(char, n)
			if pt then
				list[#list + 1] = pt
				pc[n] = pt
			end
		end
		if #list < 2 then
			pcall(function()
				for _, d in ipairs(char:GetDescendants()) do
					if #list >= 24 then break end
					if d:IsA("BasePart") and d.Name ~= "Handle" and not pc[d.Name] then
						local ln = string.lower(d.Name)
						if string.find(ln, "torso", 1, true) or string.find(ln, "root", 1, true)
							or string.find(ln, "head", 1, true) or string.find(ln, "arm", 1, true)
							or string.find(ln, "leg", 1, true) or string.find(ln, "body", 1, true) then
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
			pc.one = pc.one or {}
			pc.one[1] = h
			return pc.one
		end
		return R.emptyParts
	elseif S.targetMode == "Torso" then
		local t = pc.UpperTorso or pc.Torso or pc.HumanoidRootPart
		if t then
			pc.one = pc.one or {}
			pc.one[1] = t
			return pc.one
		end
		return R.emptyParts
	end
	return pc.list
end

local function SetTargetState(p, part, predPos, key)
	if R.target ~= p then R.targetSince = os.clock() end
	R.target, R.part = p, part
	R.posPart = part
	R.pos = predPos
	R.posAt = os.clock()
	R.rawPos = part.Position
	if key ~= nil then R.targetKey = key end
	R.warmP, R.warmTick = p, R.tickId
end

local CandBuf = {}
local CommitSt = { c = nil, aim = nil, fovLim = 0, done = false }

local function PushCand(n, pl, char, part, key)
	local e = CandBuf[n] or {}
	CandBuf[n] = e
	e.p, e.char, e.part, e.key = pl, char, part, key
end

local function SortCands(n)
	for i = n + 1, #CandBuf do CandBuf[i] = nil end
	table.sort(CandBuf, R.cmpFn)
end

local function CommitTgt(e, lax)
	local st = CommitSt
	local savedVel = R.predVel
	local pred, fovPos = Predict(e.p, e.part, e.char, true)
	local sp, on, dist = Project(st.c, fovPos, st.aim)
	if sp.Z <= 0 or not on then R.predVel = savedVel return false end
	local lim = lax and (st.fovLim * K.FOV_HOLD) or st.fovLim
	if dist > lim then R.predVel = savedVel return false end
	SetTargetState(e.p, e.part, pred, e.key)
	st.done = true
	return true
end

local function TryCommitVisible(e)
	if Visible(e.p, e.part, e.char) then return CommitTgt(e) end
	local c, aim = CommitSt.c, CommitSt.aim
	if not c or not aim then return false end
	for _, part in ipairs(PartsFor(e.p, e.char)) do
		if part ~= e.part then
			local sp, on, dist = Project(c, part.Position, aim)
			if on and sp.Z > 0 and dist <= CommitSt.fovLim * 1.25 and Visible(e.p, part, e.char) then
				local old = e.part
				e.part = part
				if CommitTgt(e) then return true end
				e.part = old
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
		local char = IsValidTarget(p, true)
		if char then
			local bestPart, bestKey = nil, math.huge
			for _, part in ipairs(PartsFor(p, char)) do
				local sp, on, d = Project(c, part.Position, aim)
				local pdist = (part.Position - camPos).Magnitude
				if on and sp.Z > 0 and d <= wide and pdist <= S.maxDist then
					local key = d - (PART_BONUS[part.Name] or 0) * (pdist > 90 and math.max(90 / pdist, 0.45) or 1) + pdist * 0.001
					if key < bestKey then
						bestKey = key
						bestPart = part
					end
				end
			end
			if bestPart then
				n = n + 1
				PushCand(n, p, char, bestPart, bestKey)
			end
		end
	end
	SortCands(n)
	if n == 0 then return end
	CommitSt.c, CommitSt.aim, CommitSt.fovLim, CommitSt.done = c, aim, wide, false
	for i = 1, n do
		if TryCommitVisible(CandBuf[i]) then return end
	end
end

local function ScorePlayer(p, c, aim, camPos, fovLim, distLim)
	local char, hum, root0 = IsValidTarget(p, true)
	if not char then return nil end
	if root0 and p ~= R.target then
		local rp, ron, rdist = Project(c, root0.Position, aim)
		if not ron or rp.Z <= 0 or rdist > fovLim * 1.25 + 90 then return nil end
	end
	local bestPart, bestKey = nil, math.huge
	local rootDist = root0 and (root0.Position - camPos).Magnitude or 0
	local farB = (rootDist > K.FAR_DIST) and K.FAR_BONUS or 0
	local bonusScale = rootDist > 90 and math.max(90 / rootDist, 0.45) or 1
	local airP = S.airTorso and IsAirborne(char)
	for _, part in ipairs(PartsFor(p, char)) do
		local aimPos = part.Position
		if S.predSelect and S.prediction and R.loadTier < 2 then
			local _, flatAim = Predict(p, part, char, false)
			aimPos = flatAim
		end
		local sp, on, d = Project(c, aimPos, aim)
		if on and sp.Z > 0 and d <= fovLim * 1.25 then
			local key = d - (PART_BONUS[part.Name] or 0) * bonusScale
			if airP and part.Name == "Head" then key = key + 25 end
			if farB > 0 and IsTorsoPart(part.Name) then
				key = key - farB
			end
			if key < bestKey then bestKey, bestPart = key, part end
		end
	end
	if not bestPart then return nil end
	local wd = (bestPart.Position - camPos).Magnitude
	if wd > distLim then return nil end
	local key = bestKey + wd * 0.001
	if S.priority == "Distance" then
		key = wd
	elseif S.priority == "Health" then
		key = (hum.Health / math.max(hum.MaxHealth, 1)) * 1000 + bestKey * 0.1
	end
	if key ~= key then key = math.huge end
	return char, bestPart, key
end

local function TryStickyTarget(c, aim, camPos, distLim)
	local char, _, sroot = IsValidTarget(R.target, true)
	if not char or R.part.Parent ~= char then return false end
	if sroot and (sroot.Position - camPos).Magnitude > distLim then return false end
	local bestPart, bestKey = R.part, math.huge
	local farS = (R.rawPos and (R.rawPos - camPos).Magnitude > K.FAR_DIST)
	for _, part in ipairs(PartsFor(R.target, char)) do
		local sp2, on2, d2 = Project(c, part.Position, aim)
		if on2 and sp2.Z > 0 and d2 <= S.fov * K.FOV_HOLD then
			local pd2 = (part.Position - camPos).Magnitude
			local k2 = d2 - (PART_BONUS[part.Name] or 0) * (pd2 > 90 and math.max(90 / pd2, 0.45) or 1)
			if farS and IsTorsoPart(part.Name) then k2 = k2 - K.FAR_BONUS end
			if k2 < bestKey then bestKey, bestPart = k2, part end
		end
	end
	local sp, on, kd = Project(c, bestPart.Position, aim)
	if on and sp.Z > 0 and kd <= S.fov * K.FOV_HOLD and Visible(R.target, bestPart, char) then
		local e0 = R.stickyEnt
		e0.p, e0.char, e0.part, e0.key = R.target, char, bestPart, R.targetKey
		return CommitTgt(e0, true)
	end
	return false
end

local function SelectTarget()
	local c = Cam()
	if not c or R.charDead then ClearTarget() return end
	local aim, camPos = R.aimPoint, c.CFrame.Position
	local fovLim = S.multiFire and 1e6 or S.fov
	local distLim = S.multiFire and 1e6 or S.maxDist
	local now = os.clock()

	local function KeepCurrent(needVisible)
		if not (R.target and R.part) then return false end
		local kchar = IsValidTarget(R.target, true)
		if kchar and R.part.Parent == kchar and (not needVisible or Visible(R.target, R.part, kchar)) then
			SetTargetState(R.target, R.part, Predict(R.target, R.part, kchar, true), nil)
			return true
		end
		return false
	end
	if S.multiFire and R.multiKeepAt and now - R.multiKeepAt < 0.03 then
		if KeepCurrent(true) then return end
	end
	if not S.multiFire and R.loadTier == 2 and R.scanKeepAt and now - R.scanKeepAt < 0.02 then
		if KeepCurrent(false) then return end
	end
	R.scanKeepAt = now

	local n = 0
	for _, p in ipairs(PlayerList()) do
		local char, bestPart, key = ScorePlayer(p, c, aim, camPos, fovLim, distLim)
		if char then
			n = n + 1
			PushCand(n, p, char, bestPart, key)
		end
	end
	SortCands(n)

	CommitSt.c, CommitSt.aim, CommitSt.fovLim, CommitSt.done = c, aim, fovLim, false

	if not S.multiFire and R.target and R.part and (S.sticky or now < R.holdUntil) then
		if TryStickyTarget(c, aim, camPos, distLim) then return end
	end

	if S.multiFire then
		R.multiKeepAt = now
		if n == 0 then ClearTarget() R.multiCurP = nil return end
		-- 撃つまでは今の敵を固定する（予測を温めたまま撃てる）。0.5秒で諦めて次へ
		if R.multiCurP and R.target == R.multiCurP and R.multiSince
			and (R.multiShotAt[R.multiCurP] or 0) < R.multiSince
			and now - R.multiSince < 0.5 then
			if KeepCurrent(true) then return end
		end
		-- 見えている敵の中で、最後に撃ってから一番時間が経った敵を優先（全員に均等に回る）
		-- 撃てないまま固定が切れた敵は除外して回転を止めない。レイ予算は発射判定用に1つ残す
		local stallP = nil
		if n > 1 and R.multiCurP and R.multiSince and now - R.multiSince >= 0.5
			and (R.multiShotAt[R.multiCurP] or 0) < R.multiSince then
			stallP = R.multiCurP
		end
		local bestE, bestShot = nil, math.huge
		for i = 1, n do
			local e = CandBuf[i]
			local shotAt = R.multiShotAt[e.p] or 0
			if e.p ~= stallP and shotAt < bestShot then
				local ve = R.visCache[e.p]
				local vis = nil
				if ve and ve.part == e.part and now - ve.at < R.visTtl then
					vis = ve.v
				elseif RayBudget.n < R.rayMax - 1 then
					vis = Visible(e.p, e.part, e.char)
				end
				if vis then bestShot, bestE = shotAt, e end
			end
		end
		if bestE and TryCommitVisible(bestE) then
			R.multiSince = now
			R.multiCurP = bestE.p
			return
		end
		local start = 1
		if R.multiCurP then
			for i = 1, n do if CandBuf[i].p == R.multiCurP then start = i + 1 break end end
		end
		for k = 0, n - 1 do
			local e = CandBuf[(start - 1 + k) % n + 1]
			if TryCommitVisible(e) then
				R.multiSince = now
				R.multiCurP = e.p
				return
			end
		end
		ClearTarget()
		return
	end

	local holdT = S.sticky and 0.12 or 0.05
	local holdK = S.sticky and 0.8 or 0.9
	local holdThresh = (R.targetKey > 0) and (R.targetKey * holdK) or (R.targetKey - (S.sticky and 12 or 6))
	for i = 1, n do
		local e = CandBuf[i]
		if not (R.target and e.p ~= R.target and now < R.holdUntil and e.key > holdThresh) then
			if TryCommitVisible(e) then R.holdUntil = now + holdT return end
		end
	end

	if not CommitSt.done and R.target and R.part then
		local char = IsValidTarget(R.target, true)
		if char and R.part.Parent == char and Visible(R.target, R.part, char) then
			local sp, on, fd = Project(c, R.part.Position, aim)
			if on and sp.Z > 0 and fd <= S.fov * K.FOV_HOLD and (R.part.Position - camPos).Magnitude <= distLim then
				SetTargetState(R.target, R.part, Predict(R.target, R.part, char, true), nil)
				return
			end
		end
		ClearTarget()
	end
end

local function IsFiring()
	if os.clock() - R.triggerPulse < 0.3 or R.inputDown then return true end
	local ok1, r1 = pcall(function() return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end)
	if ok1 and r1 == true then return true end
	local ok2, r2 = pcall(function() return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) end)
	return ok2 and r2 == true
end

local BendPos
local function BendAllowed()
	local nowB = os.clock()
	if AimState.bendAt and nowB - AimState.bendAt < 0.008 then return AimState.bendVal end
	local v = true
	if S.maxBend and S.maxBend > 0 and R.pos then
		local c = Cam()
		if c then
			local dir = (BendPos() or R.pos) - c.CFrame.Position
			if dir.Magnitude > 0.01 then
				local ang = math.deg(math.acos(math.clamp(c.CFrame.LookVector:Dot(dir.Unit), -1, 1)))
				if ang > S.maxBend then v = false end
			end
		end
	end
	AimState.bendAt, AimState.bendVal = nowB, v
	return v
end

BendPos = function()
	local p = R.pos
	if not p then return nil end
	if R.predVel and R.posAt and R.posPart == R.part and R.predVel.Magnitude < 120 then
		local dt = os.clock() - R.posAt
		if dt > 0 and dt < 0.06 then return p + R.predVel * dt end
	end
	return p
end

local function SilentReady()
	if R.dead or R.charDead or not S.silent or not R.part or not R.pos then return false end
	if os.clock() <= ErrState.pause then return false end
	if S.wallCheck and R.target then
		local ve = R.visCache[R.target]
		if ve and ve.part == R.part and not ve.v and os.clock() - ve.at < 0.15 and (R.part.Position - ve.pos).Magnitude < 1.75 then return false end
	end
	if S.fireGate and not IsFiring() then return false end
	return BendAllowed() and RollChance()
end

local function OriginNear(origin)
	local c = Cam()
	if c and (origin - c.CFrame.Position).Magnitude <= 30 then return true end
	local root = R.myChar and RootOf(R.myChar)
	return root ~= nil and (origin - root.Position).Magnitude <= 30
end

local function ControlsModule()
	if TouchState.pmCache then return TouchState.pmCache end
	local ok, pm = pcall(function()
		local ps = LocalPlayer:FindFirstChild("PlayerScripts")
		local mod = ps and ps:FindFirstChild("PlayerModule")
		if not mod then return nil end
		local m = require(mod)
		return m and m:GetControls()
	end)
	if ok and pm then
		TouchState.pmCache = pm
		return pm
	end
	return nil
end

local function RestoreTouch(full)
	if not R.touchOnly or R.dead then return end
	local now = os.clock()
	if not full and TouchState.restoreAt and now - TouchState.restoreAt < 0.03 then return end
	TouchState.restoreAt = now

	local cache = TouchState.tgCache
	if not cache or now - cache.at > 1 or (cache.tg and not cache.tg.Parent) then
		cache = { at = now }
		TouchState.tgCache = cache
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
		if cache.tg and cache.tg:IsA("ScreenGui") and not cache.tg.Enabled then cache.tg.Enabled = true end
		if cache.tcf and cache.tcf:IsA("GuiObject") and not cache.tcf.Visible then cache.tcf.Visible = true end
		if cache.controls and cache.controls:IsA("ScreenGui") and not cache.controls.Enabled then cache.controls.Enabled = true end
		if cache.mob and cache.mob:IsA("GuiObject") and not cache.mob.Visible then cache.mob.Visible = true end
	end)

	if full then
		local pm = ControlsModule()
		if pm and not pcall(function() pm:Enable() end) then TouchState.pmCache = nil end
	end
	if VIM then
		pcall(function()
			VIM:SendTouchEvent(TOUCH_ID_CORNER, Enum.UserInputState.Begin.Value, 3, 3)
			VIM:SendTouchEvent(TOUCH_ID_CORNER, Enum.UserInputState.End.Value, 3, 3)
		end)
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

local function MouseIndexHook(self, key, oldIndex)
	if self ~= Mouse or R.dead or not S.silent or not S.silentMouse then return oldIndex(self, key) end
	if R.part and not R.part.Parent then return oldIndex(self, key) end
	if key ~= "Hit" and key ~= "Target" and key ~= "UnitRay" then return oldIndex(self, key) end
	if not CallerIsGame() or not SilentReady() then return oldIndex(self, key) end

	if key == "Target" then return R.part end
	local bp = BendPos() or R.pos
	if not bp then return oldIndex(self, key) end
	if key == "Hit" then
		local orig = oldIndex(self, key)
		if typeof(orig) == "CFrame" then return CFrame.new(bp) * (orig - orig.Position) end
		return CFrame.new(bp)
	end
	local orig = oldIndex(self, key)
	if typeof(orig) == "Ray" then
		local dir = bp - orig.Origin
		if dir.Magnitude > 0.01 then return Ray.new(orig.Origin, dir.Unit) end
	end
	local c = Cam()
	if c then
		local dir = bp - c.CFrame.Position
		if dir.Magnitude > 0.01 then return Ray.new(c.CFrame.Position, dir.Unit) end
	end
	return orig
end

local function NamecallHook(self, oldName, ...)
	if R.dead or R.selfRay or not S.silent then return oldName(self, ...) end
	if R.part and not R.part.Parent then return oldName(self, ...) end
	local isWs = (self == Workspace)
	local isCam = (not isWs) and (self == (R.camObj or Workspace.CurrentCamera))
	if not isWs and not isCam then return oldName(self, ...) end
	if (isWs and not S.silentRay) or (isCam and not S.silentCamRay) then return oldName(self, ...) end

	local method = nil
	if R.hasGnc then
		local okM, m = pcall(getnamecallmethod)
		if okM then method = m end
	end
	if not method then return oldName(self, ...) end

	local isWsRay = isWs and (method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist")
	local isCamRay = isCam and (method == "ScreenPointToRay" or method == "ViewportPointToRay" or method == "ScreenPointToRayWithoutInset" or method == "ViewportPointToRayWithoutInset")
	if (not isWsRay and not isCamRay) or not CallerIsGame() or not SilentReady() then
		return oldName(self, ...)
	end

	local bp = BendPos() or R.pos
	if not bp then return oldName(self, ...) end
	if isCamRay then
		local ray = oldName(self, ...)
		if typeof(ray) == "Ray" then
			local dir = bp - ray.Origin
			if dir.Magnitude > 0.01 then return Ray.new(ray.Origin, dir.Unit * ray.Direction.Magnitude) end
		end
		return ray
	end

	local args = { ... }
	local nargs = select("#", ...)
	if method == "Raycast" and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" and OriginNear(args[1]) then
		local dir = bp - args[1]
		if dir.Magnitude > 0 then args[2] = dir.Unit * args[2].Magnitude end
		return oldName(self, table.unpack(args, 1, nargs))
	elseif method ~= "Raycast" and typeof(args[1]) == "Ray" and OriginNear(args[1].Origin) then
		local r = args[1]
		local dir = bp - r.Origin
		if dir.Magnitude > 0 then dir = dir.Unit * r.Direction.Magnitude end
		args[1] = Ray.new(r.Origin, dir)
		return oldName(self, table.unpack(args, 1, nargs))
	end
	return oldName(self, ...)
end

local function InstallHooks()
	local needMouse, needRay = S.silentMouse, (S.silentRay or S.silentCamRay)
	if (not needMouse or R.hookMouse) and (not needRay or R.hookRay) then return end
	if typeof(hookmetamethod) ~= "function" then return end
	if not Mouse then pcall(function() Mouse = LocalPlayer:GetMouse() end) end
	if not R.camObj then R.camObj = Cam() end
	R.hasGnc = (typeof(getnamecallmethod) == "function")

	if S.silentMouse and Mouse and not R.hookMouse then
		local ok, err = pcall(function()
			local oldIndex
			oldIndex = hookmetamethod(game, "__index", Wrap(function(self, key)
				if typeof(oldIndex) ~= "function" then return nil end
				local okH, resH = pcall(MouseIndexHook, self, key, oldIndex)
				if okH then return resH end
				return oldIndex(self, key)
			end))
			if typeof(oldIndex) ~= "function" then error("hookmetamethod returned no old function") end
			R.hookMouse = true
		end)
		if not ok then R.hookMouse = false LogErr("hookMouse", err) end
	end

	if (S.silentRay or S.silentCamRay) and not R.hookRay then
		local ok, err = pcall(function()
			local oldName
			oldName = hookmetamethod(game, "__namecall", Wrap(function(self, ...)
				if typeof(oldName) ~= "function" then return nil end
				local res = table.pack(pcall(NamecallHook, self, oldName, ...))
				if res[1] then return table.unpack(res, 2, res.n) end
				return oldName(self, ...)
			end))
			if typeof(oldName) ~= "function" then error("hookmetamethod returned no old function") end
			R.hookRay = true
		end)
		if not ok then R.hookRay = false LogErr("hookRay", err) end
	end
end

local ESP_COLORS, COLOR_ENUM, COLOR_OPTS = {}, {}, {}
do
	local defs = {
		{ "Red", "赤", Color3.fromRGB(255, 70, 70) },
		{ "Green", "緑", Color3.fromRGB(70, 255, 120) },
		{ "Blue", "青", Color3.fromRGB(80, 150, 255) },
		{ "Purple", "紫", Color3.fromRGB(190, 110, 255) },
		{ "White", "白", Color3.fromRGB(245, 245, 245) },
		{ "Orange", "橙", Color3.fromRGB(255, 150, 50) },
		{ "Cyan", "水色", Color3.fromRGB(60, 230, 230) },
		{ "Pink", "桃", Color3.fromRGB(255, 110, 190) },
	}
	for _, d in ipairs(defs) do
		ESP_COLORS[d[1]] = d[3]
		COLOR_ENUM[d[1]] = true
		COLOR_OPTS[#COLOR_OPTS + 1] = { d[2], d[1] }
	end
end
local COL = {
	gold = Color3.fromRGB(255, 210, 60),
	skelOut = Color3.fromRGB(5, 5, 8),
	knife = Color3.fromRGB(255, 80, 110),
	gun = Color3.fromRGB(80, 170, 255),
}

local function ShadeCol(c, f) return Color3.new(c.R * f, c.G * f, c.B * f) end
local function DesatCol(c) return Color3.new(c.R * 0.45 + 0.18, c.G * 0.45 + 0.18, c.B * 0.5 + 0.2) end

local DrawingOk = false
pcall(function()
	if typeof(Drawing) == "table" or typeof(Drawing) == "userdata" then
		local p1 = Drawing.new("Square") p1:Remove()
		DrawingOk = true
		pcall(function() local p2 = Drawing.new("Text") p2:Remove() R.drawText = true end)
		pcall(function() local p3 = Drawing.new("Line") p3:Remove() local p4 = Drawing.new("Circle") p4:Remove() R.drawLine = true end)
	end
end)

-- 3番目の true は関節ドットを置く骨（手・足の先端）
local BONES = {
	{ "Head", "UpperTorso", false, 1 }, { "UpperTorso", "LowerTorso", false, 1 },
	{ "UpperTorso", "LeftUpperArm", false, 2 }, { "LeftUpperArm", "LeftLowerArm", false, 2 },
	{ "LeftLowerArm", "LeftHand", true, 3 },
	{ "UpperTorso", "RightUpperArm", false, 2 }, { "RightUpperArm", "RightLowerArm", false, 2 },
	{ "RightLowerArm", "RightHand", true, 3 },
	{ "LowerTorso", "LeftUpperLeg", false, 2 }, { "LeftUpperLeg", "LeftLowerLeg", false, 2 },
	{ "LeftLowerLeg", "LeftFoot", true, 3 },
	{ "LowerTorso", "RightUpperLeg", false, 2 }, { "RightUpperLeg", "RightLowerLeg", false, 2 },
	{ "RightLowerLeg", "RightFoot", true, 3 },
}
local JOINT_BONES = {}
for i, b in ipairs(BONES) do
	if b[3] then JOINT_BONES[#JOINT_BONES + 1] = i end
end

local function ForEachDraw(o, fn)
	for _, d in pairs(o.draws) do
		if type(d) == "table" and getmetatable(d) == nil and rawget(d, 1) ~= nil then
			for _, sd in ipairs(d) do fn(sd) end
		else
			fn(d)
		end
	end
end

-- Drawing への書き込みは変わった時だけ（Delta では書き込み自体が重い）
local DrawCache = setmetatable({}, { __mode = "k" })
local function SetDraw(d, prop, val)
	local c = DrawCache[d]
	if not c then
		c = {}
		DrawCache[d] = c
	end
	local old = c[prop]
	if old ~= nil then
		local tv = typeof(val)
		if tv == "Vector2" then
			if old.X == val.X and old.Y == val.Y then return end
		elseif tv == "Color3" then
			if old.R == val.R and old.G == val.G and old.B == val.B then return end
		elseif old == val then
			return
		end
	end
	c[prop] = val
	d[prop] = val
end

local function ClearESP(p)
	local o = R.espObjs[p]
	if o then
		ForEachDraw(o, function(d) pcall(function() d:Remove() end) end)
		R.espObjs[p] = nil
	end
end

local function HideESP(o)
	if o.hidden then return end
	o.hidden = true
	ForEachDraw(o, function(d) pcall(function() SetDraw(d, "Visible", false) end) end)
end

local function BuildESP(p)
	local made = {}
	local function NewDraw(kind, props)
		local d = Drawing.new(kind)
		made[#made + 1] = d
		for k, v in pairs(props) do d[k] = v end
		return d
	end
	local function DropMade(fromIdx)
		for i = #made, fromIdx, -1 do
			local d = made[i]
			made[i] = nil
			pcall(function() d:Remove() end)
		end
	end

	local ok, o = pcall(function()
		local draws = {
			box = NewDraw("Square", { Thickness = 1, Filled = false, Transparency = 1, ZIndex = 5, Visible = false }),
			fill = NewDraw("Square", { Thickness = 0, Filled = true, Transparency = 0.3, ZIndex = 4, Visible = false }),
			hpBg = NewDraw("Square", { Thickness = 0, Filled = true, Transparency = 0.55, Color = Color3.fromRGB(10, 10, 14), ZIndex = 5, Visible = false }),
			hp = NewDraw("Square", { Thickness = 0, Filled = true, Transparency = 1, ZIndex = 6, Visible = false }),
			boxOut = NewDraw("Square", { Thickness = 2, Filled = false, Transparency = 1, Color = COL.skelOut, ZIndex = 4, Visible = false }),
		}
		if R.drawText then
			draws.name = NewDraw("Text", { Center = true, Outline = true, Size = 13, Transparency = 1, ZIndex = 5, Visible = false })
			draws.info = NewDraw("Text", { Center = true, Outline = true, Size = 12, Transparency = 1, ZIndex = 5, Visible = false })
			pcall(function() draws.name.Font = Drawing.Fonts.UI end)
			pcall(function() draws.info.Font = Drawing.Fonts.UI end)
		end
		if R.drawLine then
			local mark = #made
			local lok = pcall(function()
				draws.tracer = NewDraw("Line", { Thickness = 1, Transparency = 0.7, ZIndex = 4, Visible = false })
				draws.dot = NewDraw("Circle", { Thickness = 1, Filled = true, Transparency = 1, ZIndex = 6, Visible = false })
				draws.skel, draws.skelOut, draws.skelJt, draws.corner = {}, {}, {}, {}
				for i = 1, #BONES do
					draws.skel[i] = NewDraw("Line", { Thickness = 1, Transparency = 1, ZIndex = 5, Visible = false })
					draws.skelOut[i] = NewDraw("Line", { Thickness = 3, Transparency = 1, Color = COL.skelOut, ZIndex = 4, Visible = false })
				end
				for i = 1, 5 do
					draws.skelJt[i] = NewDraw("Circle", { Thickness = 1, Filled = true, Transparency = 1, ZIndex = 6, Visible = false })
				end
				for i = 1, 8 do
					draws.corner[i] = NewDraw("Line", { Thickness = 1, Transparency = 1, ZIndex = 5, Visible = false })
				end
			end)
			if not lok then
				draws.tracer, draws.dot, draws.skel, draws.skelOut, draws.skelJt, draws.corner = nil, nil, nil, nil, nil, nil
				DropMade(mark + 1)
			end
		end
		local amark = #made
		if not pcall(function()
			draws.arrow = NewDraw("Triangle", { Filled = true, Transparency = 0.9, ZIndex = 5, Visible = false })
		end) then
			DropMade(amark + 1)
		end
		return {
			draws = draws, hidden = true, nameKey = false,
			boneChar = nil, boneAt = nil, boneParts = nil, boneList = nil,
			bonePartial = false, headPart = nil, projP = nil, projOn = nil,
			hpFrac = nil, hpCol = nil, hpColF = nil, geo = nil, geoChar = nil, alphaCur = nil, alphaAt = nil, hpAt = nil, arrowAng = nil,
			infoD = nil, infoH = nil, infoSH = nil, infoW = nil, skCache = nil,
		}
	end)

	if ok and o then
		R.espObjs[p] = o
		return o
	end
	DropMade(1)
	R.espFailAt = os.clock()
	return nil
end

local function BaseEspColor(p, isTgt)
	local col = ESP_COLORS[S.espColor] or ESP_COLORS.Red
	local cls = R.classCache[p]
	if S.espRoleColor then
		if cls == "Knife" then col = COL.knife
		elseif cls == "Gun" then col = COL.gun end
	end
	if isTgt and S.espTargetCol then col = COL.gold end
	return col, cls
end

local function DrawArrow(o, cam, root, p, isTgt)
	local tri = o.draws.arrow
	if not tri then return false end
	local spA, onA = cam:WorldToViewportPoint(root.Position)
	local vp = cam.ViewportSize
	if spA.Z > 0 and onA and spA.X >= 0 and spA.Y >= 0 and spA.X <= vp.X and spA.Y <= vp.Y then
		return false
	end
	HideESP(o)
	local ccx, ccy = vp.X / 2, vp.Y / 2
	local dx, dy = spA.X - ccx, spA.Y - ccy
	if spA.Z <= 0 then dx, dy = -dx, -dy end
	local len = math.sqrt(dx * dx + dy * dy)
	if len < 1 then dx, dy, len = 0, -1, 1 end
	dx, dy = dx / len, dy / len
	local ang = math.atan2(dy, dx)
	if o.arrowAng == nil then
		o.arrowAng = ang
	else
		local da = (ang - o.arrowAng + math.pi) % (math.pi * 2) - math.pi
		o.arrowAng = o.arrowAng + da * 0.4
	end
	dx, dy = math.cos(o.arrowAng), math.sin(o.arrowAng)
	local rr = math.min(vp.X, vp.Y) * 0.40
	local ax, ay = ccx + dx * rr, ccy + dy * rr
	local distA = (root.Position - cam.CFrame.Position).Magnitude
	local sf = (1.25 - math.clamp(distA / 800, 0, 1) * 0.55) * ((isTgt and S.espTargetCol) and 1.25 or 1)
	SetDraw(tri, "PointA", Vector2.new(ax + dx * 14 * sf, ay + dy * 14 * sf))
	SetDraw(tri, "PointB", Vector2.new(ax - dx * 7 * sf - dy * 7 * sf, ay - dy * 7 * sf + dx * 7 * sf))
	SetDraw(tri, "PointC", Vector2.new(ax - dx * 7 * sf + dy * 7 * sf, ay - dy * 7 * sf - dx * 7 * sf))
	SetDraw(tri, "Color", BaseEspColor(p, isTgt))
	SetDraw(tri, "Transparency", isTgt and 1 or 0.85)
	SetDraw(tri, "Visible", true)
	o.hidden = false
	return true
end

local function UpdateBoneCache(o, char, now)
	if not (S.espSkeleton or S.espSkelJoints or S.espHeadDot or S.espTargetCol) then return end
	if o.boneChar == char and o.boneParts ~= nil and not (o.bonePartial and now - (o.boneAt or 0) > 1) then return end
	o.boneChar, o.boneAt = char, now
	local bp, bl, seen, partial = {}, {}, {}, false
	for i = 1, #BONES do
		local pa, pb = PartOf(char, BONES[i][1]), PartOf(char, BONES[i][2])
		if not pa or not pb then partial = true end
		bp[i] = { pa, pb }
		if pa and not seen[pa] then seen[pa] = true bl[#bl + 1] = pa end
		if pb and not seen[pb] then seen[pb] = true bl[#bl + 1] = pb end
	end
	o.boneParts, o.boneList, o.bonePartial = bp, bl, partial
	o.projP, o.projOn = {}, {}
	o.headPart = PartOf(char, "Head")
	if not o.projP then o.projP, o.projOn = {}, {} end
end

local function DrawSkeleton(o, cam, char, h, col, alpha, isTgt, visKnown, visOk, hpCol)
	local d = o.draws
	if not d.skel then return end
	local showSkel = S.espSkeleton and R.loadTier < 2 and o.boneParts ~= nil
	local showJoints = S.espSkelJoints and R.loadTier < 2 and o.boneParts ~= nil
	local skC1, skC2, skC3, skTh = col, col, col, 1

	if showSkel or showJoints then
		local skBase = col
		if S.espSkelMode == "Health" then skBase = hpCol
		elseif S.espSkelMode == "Custom" then skBase = ESP_COLORS[S.espSkelCol] or col end
		if S.espSkelMode ~= "Role" then
			if isTgt and S.espTargetCol then skBase = COL.gold end
			if S.espVisCol and visKnown and not visOk then skBase = DesatCol(skBase) end
		end
		local cache = o.skCache
		if not cache or cache.r ~= skBase.R or cache.g ~= skBase.G or cache.b ~= skBase.B then
			cache = {
				r = skBase.R, g = skBase.G, b = skBase.B,
				c1 = skBase, c2 = ShadeCol(skBase, 0.8), c3 = ShadeCol(skBase, 0.62),
			}
			o.skCache = cache
		end
		skC1, skC2, skC3 = cache.c1, cache.c2, cache.c3
		skTh = math.min(math.clamp(math.floor(h / 70 + 0.5), 1, 3) * S.espSkelThick, 4)
		for _, pt in ipairs(o.boneList) do
			if pt.Parent == char then
				o.projP[pt], o.projOn[pt] = cam:WorldToViewportPoint(pt.Position)
			else
				o.projOn[pt] = false
			end
		end
	end

	for i = 1, #BONES do
		local ln, lo = d.skel[i], d.skelOut and d.skelOut[i]
		local vis = false
		if showSkel then
			local bp = o.boneParts[i]
			local pa, pb = bp[1], bp[2]
			if pa and pb and pa.Parent == char and pb.Parent == char then
				local sa, sb = o.projP[pa], o.projP[pb]
				if sa and sb and o.projOn[pa] and o.projOn[pb] and sa.Z > 0 and sb.Z > 0 then
					local tier = BONES[i][4]
					SetDraw(ln, "From", Vector2.new(sa.X, sa.Y))
					SetDraw(ln, "To", Vector2.new(sb.X, sb.Y))
					SetDraw(ln, "Color", tier == 1 and skC1 or (tier == 2 and skC2 or skC3))
					SetDraw(ln, "Transparency", alpha * (tier == 1 and 1 or (tier == 2 and 0.92 or 0.85)))
					SetDraw(ln, "Thickness", (i == 1) and (skTh + 1) or skTh)
					vis = true
					if lo and S.espSkelOutline then
						SetDraw(lo, "From", ln.From)
						SetDraw(lo, "To", ln.To)
						SetDraw(lo, "Thickness", ln.Thickness + 2)
						SetDraw(lo, "Transparency", alpha * 0.9)
					end
				end
			end
		end
		SetDraw(ln, "Visible", vis)
		if lo then SetDraw(lo, "Visible", vis and S.espSkelOutline == true) end
	end

	if d.skelJt then
		local jvis = showJoints
		for j = 1, #d.skelJt do
			local jt = d.skelJt[j]
			local jv = false
			if jvis then
				local jp = (j == 1 and o.headPart) or o.boneParts[JOINT_BONES[j - 1]][2]
				local sp6 = jp and jp.Parent == char and o.projP[jp]
				if sp6 and o.projOn[jp] and sp6.Z > 0 then
					SetDraw(jt, "Position", Vector2.new(sp6.X, sp6.Y))
					SetDraw(jt, "Radius", math.clamp(h * 0.05, 1.5, 5))
					SetDraw(jt, "Color", skC1)
					SetDraw(jt, "Transparency", alpha)
					jv = true
				end
			end
			SetDraw(jt, "Visible", jv)
		end
	end
end

local function DrawBoxElements(d, cx, w, h, bx, by, bw, bh, tspY, bspY, col, alpha, isTgt)
	local cornerMode = S.espBoxStyle == "Corner" and d.corner ~= nil
	if d.fill then
		local fv = S.espChams and S.espFill
		SetDraw(d.fill, "Visible", fv)
		if fv then
			SetDraw(d.fill, "Position", Vector2.new(cx - w / 2, tspY))
			SetDraw(d.fill, "Size", Vector2.new(w, h))
			SetDraw(d.fill, "Color", col)
			SetDraw(d.fill, "Transparency", 0.22 * alpha)
		end
	end
	if d.boxOut then
		local ov = S.espChams and not cornerMode and S.espOutline
		SetDraw(d.boxOut, "Visible", ov)
		if ov then
			SetDraw(d.boxOut, "Position", Vector2.new(bx, by))
			SetDraw(d.boxOut, "Size", Vector2.new(bw, bh))
			SetDraw(d.boxOut, "Transparency", alpha)
		end
	end
	local bv = S.espChams and not cornerMode
	SetDraw(d.box, "Visible", bv)
	if bv then
		SetDraw(d.box, "Position", Vector2.new(bx, by))
		SetDraw(d.box, "Size", Vector2.new(bw, bh))
		SetDraw(d.box, "Color", col)
		SetDraw(d.box, "Transparency", alpha)
		SetDraw(d.box, "Thickness", isTgt and 2 or 1)
	end
	if d.corner then
		local cl = math.min(w, h) * 0.24
		local xl, xr = cx - w / 2, cx + w / 2
		local visC = S.espChams and cornerMode
		for i = 1, #d.corner do
			local ln = d.corner[i]
			SetDraw(ln, "Visible", visC)
			if visC then
				if i == 1 then SetDraw(ln, "From", Vector2.new(xl, tspY)) SetDraw(ln, "To", Vector2.new(xl + cl, tspY))
				elseif i == 2 then SetDraw(ln, "From", Vector2.new(xr, tspY)) SetDraw(ln, "To", Vector2.new(xr - cl, tspY))
				elseif i == 3 then SetDraw(ln, "From", Vector2.new(xl, tspY)) SetDraw(ln, "To", Vector2.new(xl, tspY + cl))
				elseif i == 4 then SetDraw(ln, "From", Vector2.new(xr, tspY)) SetDraw(ln, "To", Vector2.new(xr, tspY + cl))
				elseif i == 5 then SetDraw(ln, "From", Vector2.new(xl, bspY)) SetDraw(ln, "To", Vector2.new(xl + cl, bspY))
				elseif i == 6 then SetDraw(ln, "From", Vector2.new(xr, bspY)) SetDraw(ln, "To", Vector2.new(xr - cl, bspY))
				elseif i == 7 then SetDraw(ln, "From", Vector2.new(xl, bspY)) SetDraw(ln, "To", Vector2.new(xl, bspY - cl))
				else SetDraw(ln, "From", Vector2.new(xr, bspY)) SetDraw(ln, "To", Vector2.new(xr, bspY - cl)) end
				SetDraw(ln, "Color", col)
				SetDraw(ln, "Transparency", alpha)
				SetDraw(ln, "Thickness", isTgt and 2 or 1)
			end
		end
	end
end

local function DrawBarsAndDots(o, c, char, cx, h, tsp, bsp, bx, by, bh, frac, col, alpha, isTgt)
	local d = o.draws
	if d.hpBg then
		SetDraw(d.hpBg, "Visible", S.espHealth)
		if S.espHealth then
			SetDraw(d.hpBg, "Position", Vector2.new(bx - 5, by))
			SetDraw(d.hpBg, "Size", Vector2.new(4, bh))
		end
	end
	SetDraw(d.hp, "Visible", S.espHealth)
	if S.espHealth then
		SetDraw(d.hp, "Position", Vector2.new(bx - 4, by + bh * (1 - frac)))
		SetDraw(d.hp, "Size", Vector2.new(2, bh * frac))
		SetDraw(d.hp, "Color", o.hpCol)
	end
	if d.tracer then
		SetDraw(d.tracer, "Visible", S.espTracer)
		if S.espTracer then
			SetDraw(d.tracer, "From", Vector2.new(c.ViewportSize.X / 2, c.ViewportSize.Y))
			SetDraw(d.tracer, "To", Vector2.new(cx, bsp.Y))
			SetDraw(d.tracer, "Color", col)
			SetDraw(d.tracer, "Transparency", 0.7 * alpha)
		end
	end
	if d.dot then
		local dv = S.espHeadDot or (isTgt and S.espTargetCol)
		SetDraw(d.dot, "Visible", dv)
		if dv then
			local headP = (o.headPart and o.headPart.Parent == char) and o.headPart or PartOf(char, "Head")
			local hsp = headP and c:WorldToViewportPoint(headP.Position) or tsp
			SetDraw(d.dot, "Position", Vector2.new(hsp.X, hsp.Y))
			SetDraw(d.dot, "Radius", math.clamp(h * 0.09, 2, 9) * ((isTgt and S.espTargetCol) and 1.35 or 1))
			SetDraw(d.dot, "Color", col)
			SetDraw(d.dot, "Transparency", alpha)
		end
	end
end

local INFO_COL = {
	near = Color3.fromRGB(255, 120, 120),
	mid = Color3.fromRGB(235, 235, 240),
	far = Color3.fromRGB(170, 180, 200),
}
local function DrawLabels(o, p, pcls, cx, tspY, bspY, col, alpha, distW, hpVal)
	local d = o.draws
	if d.name then
		SetDraw(d.name, "Visible", S.espName)
		if S.espName then
			SetDraw(d.name, "Position", Vector2.new(cx, tspY - 18))
			if o.nameKey ~= pcls then
				o.nameKey = pcls
				SetDraw(d.name, "Text", (pcls == "Knife" and "[刀] " or pcls == "Gun" and "[銃] " or "") .. p.DisplayName)
			end
			SetDraw(d.name, "Color", col)
			SetDraw(d.name, "Transparency", alpha)
		end
	end
	if d.info then
		SetDraw(d.info, "Visible", S.espDistance)
		if S.espDistance then
			SetDraw(d.info, "Position", Vector2.new(cx, bspY + 4))
			local dist = math.floor(distW)
			local hpInt = math.floor(hpVal)
			local wname = S.espWeaponName and R.className[p] or nil
			if o.infoD ~= dist or o.infoH ~= hpInt or o.infoSH ~= S.espHealth or o.infoW ~= wname then
				o.infoD, o.infoH, o.infoSH, o.infoW = dist, hpInt, S.espHealth, wname
				local tx = S.espHealth and string.format("%dm  %d", dist, hpInt) or string.format("%dm", dist)
				if wname then tx = tx .. "  " .. wname end
				SetDraw(d.info, "Text", tx)
			end
			SetDraw(d.info, "Color", dist < 60 and INFO_COL.near or (dist < 200 and INFO_COL.mid or INFO_COL.far))
			SetDraw(d.info, "Transparency", alpha)
		end
	end
end

local BODY_PARTS = {
	"Head", "UpperTorso", "LowerTorso", "HumanoidRootPart",
	"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg",
	"LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
}
local function BodyBox(char, root, now)
	local minY, maxY, found = math.huge, -math.huge, 0
	local minR, maxR, minL, maxL = math.huge, -math.huge, math.huge, -math.huge
	local right, look, rootPos = root.CFrame.RightVector, root.CFrame.LookVector, root.Position
	for _, name in ipairs(BODY_PARTS) do
		local part = char:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local pos, half = part.Position, part.Size.Y / 2
			if pos.Y - half < minY then minY = pos.Y - half end
			if pos.Y + half > maxY then maxY = pos.Y + half end
			local rel = pos - rootPos
			local rx, lz = rel:Dot(right), rel:Dot(look)
			if rx < minR then minR = rx end
			if rx > maxR then maxR = rx end
			if lz < minL then minL = lz end
			if lz > maxL then maxL = lz end
			found = found + 1
		end
	end
	if found < 3 or maxY <= minY then return nil end
	local size = Vector3.new(math.max(maxR - minR + 1, 1.6), maxY - minY, math.max(maxL - minL + 1, 1.2))
	local midR, midL = (minR + maxR) / 2, (minL + maxL) / 2
	local center = Vector3.new(
		rootPos.X + right.X * midR + look.X * midL,
		(minY + maxY) / 2,
		rootPos.Z + right.Z * midR + look.Z * midL)
	return { char = char, size = size, off = root.CFrame:ToObjectSpace(CFrame.new(center)), at = now }
end

local function RenderEspPlayer(p, c, refPos, now)
	local o = R.espObjs[p]
	local char, hum, root = IsValidTarget(p, false)
	local distW = root and (root.Position - refPos).Magnitude or math.huge
	if not char or not root or distW > S.espMaxDist then
		if o then HideESP(o) end
		return
	end

	local isTgt = (p == R.target)
	if S.espArrows then
		if not o and now - R.espFailAt > 2 then o = BuildESP(p) end
		if o and DrawArrow(o, c, root, p, isTgt) then return end
	end

	local bc = R.bboxCache[p]
	if not bc or bc.char ~= char or now - bc.at > 0.35 then
		bc = BodyBox(char, root, now)
		if not bc then
			local okB, cf, size = pcall(function() return char:GetBoundingBox() end)
			bc = (okB and cf) and { char = char, size = size, off = root.CFrame:ToObjectSpace(cf), at = now } or nil
		end
		R.bboxCache[p] = bc
	end
	if not bc then
		if o then HideESP(o) end
		return
	end

	local cf, size = root.CFrame * bc.off, bc.size
	local tsp = c:WorldToViewportPoint((cf * CFrame.new(0, size.Y / 2, 0)).Position)
	local bsp = c:WorldToViewportPoint((cf * CFrame.new(0, -size.Y / 2, 0)).Position)
	if tsp.Z <= 0 or bsp.Z <= 0 or bsp.Y <= tsp.Y or (bsp.Y - tsp.Y) < 6 then
		if o then HideESP(o) end
		return
	end

	if not o and now - R.espFailAt > 2 then o = BuildESP(p) end
	if not o then return end
	o.hidden = false

	local h = bsp.Y - tsp.Y
	local w, cx = h * 0.55, tsp.X
	if R.loadTier < 2 then
		local tlS = c:WorldToViewportPoint((cf * CFrame.new(-size.X / 2, size.Y / 2, 0)).Position)
		local trS = c:WorldToViewportPoint((cf * CFrame.new(size.X / 2, size.Y / 2, 0)).Position)
		if tlS.Z > 0 and trS.Z > 0 then
			local w2 = math.abs(trS.X - tlS.X)
			if w2 >= 8 then w = w2 end
			cx = (tlS.X + trS.X) / 2
		end
	end
	-- 箱の形を滑らかにする（姿勢変化でのガタつき防止）。大きく跳んだら即追従
	local geo = o.geo
	if not geo or o.geoChar ~= char or math.abs(cx - geo.cx) > 140 or math.abs(tsp.Y - geo.top) > 140 then
		geo = { cx = cx, top = tsp.Y, bot = bsp.Y, w = w, at = now }
		o.geo, o.geoChar = geo, char
	else
		local gdt = math.clamp(now - (geo.at or now), 0.001, 0.1)
		geo.at = now
		local k = 1 - math.exp(-gdt * 22)
		geo.cx = geo.cx + (cx - geo.cx) * k
		geo.top = geo.top + (tsp.Y - geo.top) * k
		geo.bot = geo.bot + (bsp.Y - geo.bot) * k
		geo.w = geo.w + (w - geo.w) * k
	end
	cx, w = geo.cx, geo.w
	h = geo.bot - geo.top
	local topY, botY = geo.top, geo.bot

	local col, pcls = BaseEspColor(p, isTgt)
	local ve = R.visCache[p]
	local visKnown = ve ~= nil and (now - ve.at < 0.6)
	local visOk = not visKnown or ve.v
	local alpha = (S.espDim and visKnown and not visOk) and 0.45 or 1
	if S.espDistFade then
		alpha = alpha * math.clamp(1.15 - (distW / math.max(S.espMaxDist, 1)) * 0.55, 0.45, 1)
	end
	if o.alphaCur == nil then
		o.alphaCur = alpha
	else
		local adt = math.clamp(now - (o.alphaAt or now), 0.001, 0.1)
		o.alphaCur = o.alphaCur + (alpha - o.alphaCur) * (1 - math.exp(-adt * 14))
	end
	o.alphaAt = now
	alpha = math.floor(o.alphaCur * 50 + 0.5) / 50
	if S.espVisCol and visKnown and not visOk then col = DesatCol(col) end

	UpdateBoneCache(o, char, now)
	if o.draws.arrow then SetDraw(o.draws.arrow, "Visible", false) end

	local hpVal = IsFinite(hum.Health) and hum.Health or 0
	local maxHp = (IsFinite(hum.MaxHealth) and hum.MaxHealth > 0) and hum.MaxHealth or 0
	local frac = maxHp > 0 and math.clamp(hpVal / maxHp, 0, 1) or 0
	if S.espHpSmooth then
		local pf = o.hpFrac
		if pf == nil or math.abs(frac - pf) > 0.5 then
			pf = frac
		else
			local hdt = math.clamp(now - (o.hpAt or now), 0.001, 0.1)
			pf = pf + (frac - pf) * (1 - math.exp(-hdt * 16))
		end
		o.hpAt = now
		o.hpFrac, frac = pf, pf
	end
	if o.hpCol == nil or math.abs(frac - (o.hpColF or -1)) > 0.02 then
		o.hpColF = frac
		o.hpCol = Color3.fromRGB(255 - math.floor(185 * frac), 60 + math.floor(195 * frac), 70)
	end

	local pad = 2
	local bx, by, bw, bh = cx - w / 2 - pad, topY - pad, w + pad * 2, h + pad * 2
	DrawBoxElements(o.draws, cx, w, h, bx, by, bw, bh, topY, botY, col, alpha, isTgt)
	DrawBarsAndDots(o, c, char, cx, h, tsp, { Y = botY }, bx, by, bh, frac, col, alpha, isTgt)
	DrawSkeleton(o, c, char, h, col, alpha, isTgt, visKnown, visOk, o.hpCol)
	DrawLabels(o, p, pcls, cx, topY, botY, col, alpha, distW, hpVal)
	o.hidden = false
end

local function RefreshESP()
	if not DrawingOk or not S.esp then
		for _, o in pairs(R.espObjs) do HideESP(o) end
		return
	end
	local c = Cam()
	if not c then
		for _, o in pairs(R.espObjs) do HideESP(o) end
		return
	end
	local lroot = R.myChar and RootOf(R.myChar)
	local refPos = lroot and lroot.Position or c.CFrame.Position
	local now = os.clock()
	-- 重い時はプレイヤーをずらして処理し、負荷を平らにして滑らかさを保つ
	local stride = R.loadTier == 2 and 4 or (R.loadTier == 1 and 2 or 1)
	local phase = R.espFrame % stride
	for i, p in ipairs(PlayerList()) do
		if p ~= LocalPlayer and (stride == 1 or (i % stride) == phase) then
			local okP, errP = pcall(RenderEspPlayer, p, c, refPos, now)
			if not okP then
				LogErr("espPlayer", errP)
				local o = R.espObjs[p]
				if o then o.hidden = false HideESP(o) end
			end
		end
	end
end

local function FpsCharSet()
	local now = os.clock()
	if not FpsState.charSet or now - FpsState.charAt > 2 then
		FpsState.charAt = now
		local t = {}
		for _, p in ipairs(PlayerList()) do
			local c = CharOf(p)
			if c then t[c] = true end
		end
		FpsState.charSet = t
	end
	return FpsState.charSet
end

local function FpsIsCharPart(d)
	local set = FpsCharSet()
	local node = d
	for _ = 1, 8 do
		node = node and node.Parent
		if not node then return false end
		if set[node] then return true end
	end
	return false
end

local FPS_CLASSES = {
	fx = { ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true, Sparkles = true },
	dc = { Decal = true, Texture = true },
}

local function FpsTouch(d, ultra)
	local ok, cls = pcall(function() return d.ClassName end)
	if not ok or not cls then return end
	if FPS_CLASSES.fx[cls] then
		if not FpsState.orig[d] then
			local en = true
			pcall(function() en = d.Enabled end)
			FpsState.orig[d] = { k = "fx", e = en }
		end
		pcall(function() d.Enabled = false end)
	elseif FPS_CLASSES.dc[cls] then
		if not FpsState.orig[d] then
			local tr = 0
			pcall(function() tr = d.Transparency end)
			FpsState.orig[d] = { k = "dc", t = tr }
		end
		pcall(function() d.Transparency = 1 end)
	elseif ultra then
		local isPart = false
		pcall(function() isPart = d:IsA("BasePart") end)
		if isPart and not FpsIsCharPart(d) then
			if not FpsState.orig[d] then
				local rec = nil
				pcall(function() rec = { k = "pt", m = d.Material, r = d.Reflectance } end)
				if rec then FpsState.orig[d] = rec end
			end
			pcall(function()
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0
			end)
		end
	end
end

local function FpsRestoreKind(kind)
	if not FpsState.orig then return end
	local keys = {}
	for d, o in pairs(FpsState.orig) do
		if o.k == kind then keys[#keys + 1] = d end
	end
	for _, d in ipairs(keys) do
		local o = FpsState.orig[d]
		if o then
			local okR = false
			if kind == "fx" then okR = pcall(function() d.Enabled = o.e end)
			elseif kind == "dc" then okR = pcall(function() d.Transparency = o.t end)
			elseif kind == "pt" then okR = pcall(function() d.Material = o.m d.Reflectance = o.r end) end
			if okR then FpsState.orig[d] = nil end
		end
	end
end

local function FpsApply()
	local on = S.fpsBoost
	local litOk, terOk, qualOk = false, false, false
	pcall(function()
		if FpsState.lit == nil then
			local fx = {}
			for _, ch in ipairs(Lighting:GetChildren()) do
				if ch:IsA("PostEffect") then fx[ch] = ch.Enabled end
			end
			FpsState.lit = { gs = Lighting.GlobalShadows, fog = Lighting.FogEnd, fx = fx }
		end
		for _, ch in ipairs(Lighting:GetChildren()) do
			if ch:IsA("PostEffect") and FpsState.lit.fx[ch] == nil then
				local en = true
				pcall(function() en = ch.Enabled end)
				FpsState.lit.fx[ch] = en
			end
		end
		if on then
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 100000
			for fxo in pairs(FpsState.lit.fx) do pcall(function() fxo.Enabled = false end) end
		else
			Lighting.GlobalShadows = FpsState.lit.gs
			Lighting.FogEnd = FpsState.lit.fog
			for fxo, en in pairs(FpsState.lit.fx) do pcall(function() fxo.Enabled = en end) end
		end
		litOk = true
	end)

	pcall(function()
		local T = Workspace.Terrain
		if not T then return end
		if FpsState.ter == nil then
			FpsState.ter = { wr = T.WaterReflectivity, ws = T.WaterWaveSize, wsp = T.WaterWaveSpeed, dec = T.Decoration }
		end
		if on then
			T.WaterReflectivity, T.WaterWaveSize, T.WaterWaveSpeed, T.Decoration = 0, 0, 0, false
		else
			T.WaterReflectivity, T.WaterWaveSize, T.WaterWaveSpeed, T.Decoration = FpsState.ter.wr, FpsState.ter.ws, FpsState.ter.wsp, FpsState.ter.dec
		end
		terOk = true
	end)

	pcall(function()
		if on then
			if FpsState.qual == nil then FpsState.qual = settings().Rendering.QualityLevel end
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		elseif FpsState.qual ~= nil then
			settings().Rendering.QualityLevel = FpsState.qual
		end
		qualOk = true
	end)

	if on then
		if not FpsState.orig then FpsState.orig = setmetatable({}, { __mode = "k" }) end
		FpsState.scanGen = (FpsState.scanGen or 0) + 1
		local gen = FpsState.scanGen
		task.spawn(function()
			local okD, descs = pcall(function() return Workspace:GetDescendants() end)
			if not okD or not descs then return end
			for i, d in ipairs(descs) do
				if R.dead or not S.fpsBoost or FpsState.scanGen ~= gen then return end
				pcall(FpsTouch, d, S.fpsUltra)
				if i % 1500 == 0 then task.wait() end
			end
		end)
		if not S.fpsUltra then FpsRestoreKind("pt") end
		if not FpsState.conn then
			FpsState.conn = Workspace.DescendantAdded:Connect(function(d)
				if S.fpsBoost and not R.dead then pcall(FpsTouch, d, S.fpsUltra) end
			end)
		end
		if not FpsState.litConn then
			FpsState.litConn = Lighting.ChildAdded:Connect(function(ch)
				if S.fpsBoost and not R.dead and FpsState.lit then
					pcall(function()
						if ch:IsA("PostEffect") and FpsState.lit.fx[ch] == nil then
							FpsState.lit.fx[ch] = ch.Enabled
							ch.Enabled = false
						end
					end)
				end
			end)
		end
	else
		FpsState.scanGen = (FpsState.scanGen or 0) + 1
		Disc(FpsState.conn) FpsState.conn = nil
		Disc(FpsState.litConn) FpsState.litConn = nil
		FpsRestoreKind("fx")
		FpsRestoreKind("dc")
		FpsRestoreKind("pt")
		if litOk then FpsState.lit = nil end
		if terOk then FpsState.ter = nil end
		if qualOk then FpsState.qual = nil end
	end
end

local function FpsCapApply()
	pcall(function()
		if typeof(setfpscap) ~= "function" then return end
		if S.fpsUnlock then
			if FpsState.capPrev == nil and typeof(getfpscap) == "function" then
				local v = getfpscap()
				if typeof(v) == "number" and v > 0 and v < 1000 then FpsState.capPrev = v end
			end
			setfpscap(1000)
		elseif FpsState.capPrev ~= nil then
			setfpscap(FpsState.capPrev)
			FpsState.capPrev = nil
		end
	end)
end

local GuiParent
do
	pcall(function() if typeof(gethui) == "function" then GuiParent = gethui() end end)
	if not GuiParent then pcall(function() GuiParent = game:GetService("CoreGui") end) end
	if not GuiParent then pcall(function() GuiParent = LocalPlayer:WaitForChild("PlayerGui", 10) end) end
end

local Overlay = Instance.new("ScreenGui")
R.overlay = Overlay
Overlay.Name = RName()
Overlay.ResetOnSpawn = false
Overlay.DisplayOrder = 40 + math.random(0, 8)
Overlay.IgnoreGuiInset = true
if typeof(protectgui) == "function" then pcall(protectgui, Overlay) end
pcall(function() Overlay.Parent = GuiParent end)
if not Overlay.Parent then
	pcall(function() Overlay.Parent = LocalPlayer:WaitForChild("PlayerGui", 5) end)
end
if not Overlay.Parent then
	task.spawn(function()
		local pg = nil
		pcall(function() pg = LocalPlayer:WaitForChild("PlayerGui", 60) end)
		if pg and not R.dead and not Overlay.Parent then
			pcall(function() Overlay.Parent = pg end)
		end
	end)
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
R.fovRing = Mk("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, Overlay)
Mk("UICorner", { CornerRadius = UDim.new(0.5, 0) }, R.fovRing)
R.fovStroke = Mk("UIStroke", { Color = R.colWhite, Thickness = 1.5, Transparency = 0.35 }, R.fovRing)
R.lineF = Mk("Frame", { AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = R.colWhite, BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false, Size = UDim2.new(0, 0, 0, 1) }, Overlay)
R.fpsHud = Mk("TextLabel", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 10, 0, 10), Size = UDim2.new(0, 150, 0, 22), BackgroundTransparency = 1, BorderSizePixel = 0, TextColor3 = R.colWhite, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Text = "" }, Overlay)
pcall(function() R.fpsHud.Font = Enum.Font.SourceSansBold end)
R.errHud = Mk("TextLabel", { AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 10, 0, 36), Size = UDim2.new(0, 420, 0, 22), BackgroundTransparency = 1, BorderSizePixel = 0, TextColor3 = Color3.fromRGB(255, 120, 120), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Text = "" }, Overlay)
pcall(function() R.errHud.Font = Enum.Font.SourceSansBold end)

local WindUI = nil
do
	local src = nil
	for attempt = 1, 3 do
		local okG, resG = pcall(function() return game:HttpGet(WINDUI_URL) end)
		if okG and typeof(resG) == "string" and #resG > 100 and string.find(resG, "CreateWindow", 1, true) then src = resG break end
		R.windErr = tostring(resG)
		if attempt < 3 then task.wait(1) end
	end
	if src and typeof(loadstring) == "function" then
		local okL, fn = pcall(loadstring, src)
		if okL and fn then
			local okR, resR = pcall(fn)
			if okR then WindUI = resR else R.windErr = tostring(resR) end
		else
			R.windErr = tostring(fn)
		end
	end
	if not WindUI then LogErr("windui", R.windErr or "load failed") end
end
R.windUI = WindUI -- 外部（テスト等）参照用

local function Notify(text)
	if WindUI then
		pcall(function() WindUI:Notify({ Title = "MVS2", Content = text, Duration = 3, Icon = "crosshair" }) end)
	elseif R.errHud then
		R.errHud.Text = "MVS2: " .. text
		R.errHud.Visible = true
		R.errHudN = R.errHudN + 1
		local n = R.errHudN
		task.delay(4, function()
			if R.errHud and R.errHudN == n then R.errHud.Visible = false end
		end)
	end
end

local DEFAULTS = {}
for k, v in pairs(S) do DEFAULTS[k] = v end

local CLAMPS = {
	fov = { 40, 400 }, hitChance = { 10, 100 }, predAmount = { 0, 0.3 },
	knifeSpeed = { 60, 300 }, knifeDrop = { 0, 100 }, gunTravel = { 0, 0.15 },
	maxDist = { 100, 1200 }, maxBend = { 0, 120 }, triggerDelay = { 0, 600 },
	triggerCooldown = { 10, 1500 }, triggerRange = { 30, 600 }, stabRange = { 6, 30 },
	spinSpeed = { 180, 3600 }, espMaxDist = { 50, 1500 }, aimJitter = { 0, 50 }, espSkelThick = { 1, 3 },
}
local OPTS = {
	weaponMode = { { "自動", "Auto" }, { "刀", "Knife" }, { "銃", "Gun" } },
	priority = { { "画面", "Screen" }, { "距離", "Distance" }, { "体力", "Health" } },
	targetMode = { { "最も近い", "Closest" }, { "頭", "Head" }, { "胴体", "Torso" } },
	espSkelMode = { { "体力", "Health" }, { "役割", "Role" }, { "固定", "Custom" } },
	espBoxStyle = { { "通常", "Box" }, { "コーナー", "Corner" } },
	theme = {
		{ "Dark", "Dark" }, { "Indigo", "Indigo" }, { "Emerald", "Emerald" }, { "Rose", "Rose" },
		{ "Amber", "Amber" }, { "Sky", "Sky" }, { "Midnight", "Midnight" }, { "Violet", "Violet" },
	},
	guiKey = { { "右Shift", "RightShift" }, { "Insert", "Insert" }, { "左Alt", "LeftAlt" }, { "右Ctrl", "RightControl" } },
}
local function EnumOf(opts)
	local t = {}
	for _, pr in ipairs(opts) do t[pr[2]] = true end
	return t
end
local ENUMS = {
	weaponMode = EnumOf(OPTS.weaponMode),
	priority = EnumOf(OPTS.priority),
	targetMode = EnumOf(OPTS.targetMode),
	espColor = COLOR_ENUM,
	espSkelMode = EnumOf(OPTS.espSkelMode),
	espSkelCol = COLOR_ENUM,
	espBoxStyle = EnumOf(OPTS.espBoxStyle),
	theme = EnumOf(OPTS.theme),
	guiKey = EnumOf(OPTS.guiKey),
}

local function SanitizeConfig()
	for k, range in pairs(CLAMPS) do
		local v = S[k]
		S[k] = (typeof(v) == "number" and v == v) and math.clamp(v, range[1], range[2]) or DEFAULTS[k]
	end
	for k, set in pairs(ENUMS) do
		if typeof(S[k]) ~= "string" or not set[S[k]] then S[k] = DEFAULTS[k] end
	end
	for k in pairs(S) do
		if typeof(S[k]) ~= typeof(DEFAULTS[k]) then S[k] = DEFAULTS[k] end
	end
end

local ApplyGuiKey
local function SyncRuntimeToConfig()
	if R.guiSyncFns then for _, f in ipairs(R.guiSyncFns) do pcall(f) end end
	if WindUI then pcall(function() WindUI:SetTheme(S.theme) end) end
	pcall(FpsApply)
	pcall(FpsCapApply)
	if S.silent then pcall(InstallHooks) end
	ApplyGuiKey(S.guiKey)
end

ApplyGuiKey = function(v)
	if not R.windWindow then return end
	pcall(function()
		local kc = Enum.KeyCode[v]
		if kc and R.windWindow.SetToggleKey then R.windWindow:SetToggleKey(kc) end
	end)
end

local function SaveConfig()
	SanitizeConfig()
	local ok = pcall(function()
		if typeof(writefile) ~= "function" then error("no writefile") end
		local data = {}
		for k, v in pairs(S) do data[k] = v end
		writefile(CFG_FILE, HttpService:JSONEncode(data))
	end)
	Notify(ok and "設定を保存した" or "保存できない環境です")
end

local function LoadConfig(silentLoad)
	local ok = pcall(function()
		if typeof(readfile) ~= "function" then error("no readfile") end
		local raw = readfile(CFG_FILE)
		if typeof(raw) ~= "string" or #raw > 65536 then error("config too large") end
		local data = HttpService:JSONDecode(raw)
		if typeof(data) == "table" then
			for k, v in pairs(data) do
				if S[k] ~= nil and typeof(S[k]) == typeof(v) then S[k] = v end
			end
		end
	end)
	SanitizeConfig()
	if ok then
		if not silentLoad then
			SyncRuntimeToConfig()
			Notify("設定を読み込んだ")
		end
	elseif not silentLoad then
		Notify("保存された設定がありません")
	end
	return ok
end

local function ApplyPreset()
	-- 推奨構成 = 初期値のうち下記を有効化（スケルトンだけ初期値と異なる）
	local P = {}
	for _, k in ipairs({
		"silent", "fireGate", "instantFire", "wallCheck", "teamCheck",
		"prediction", "predSelect", "fitRecent", "partSurf", "resolver",
		"esp", "espChams", "espSkelOutline", "espVisCol",
		"espDim", "espDistFade", "espHpSmooth", "espArrows",
		"espName", "espHealth", "espDistance", "showFov",
	}) do
		P[k] = DEFAULTS[k]
	end
	P.espSkeleton = true
	for k, v in pairs(P) do S[k] = v end
	SanitizeConfig()
	if R.guiSyncFns then for _, f in ipairs(R.guiSyncFns) do pcall(f) end end
	if S.silent then pcall(InstallHooks) end
	Notify("推奨プリセットを適用した")
end

local function ResetConfig()
	for k, v in pairs(DEFAULTS) do S[k] = v end
	SanitizeConfig()
	SyncRuntimeToConfig()
	Notify("初期設定に戻した")
end

local function BuildGuiInner()
	if not WindUI or R.dead then return end
	R.guiSyncFns = {}
	local toggleKey = nil
	pcall(function() toggleKey = Enum.KeyCode[S.guiKey] end)

	local okW, Window = pcall(function()
		return WindUI:CreateWindow({
			Title = "discord@kurudojindegomen",
			Author = "Murderers vs Sheriffs 2",
			Icon = "crosshair",
			Folder = "MVS2",
			Size = UDim2.fromOffset(600, 460),
			MinSize = Vector2.new(520, 360),
			MaxSize = Vector2.new(900, 650),
			Theme = S.theme,
			ToggleKey = toggleKey,
			HideSearchBar = false,
			NewElements = true,
			Topbar = { Height = 44, ButtonsType = "Default" },
			OpenButton = {
				Title = "MVS2", CornerRadius = UDim.new(1, 0), StrokeThickness = 2,
				Enabled = true, Draggable = true, OnlyMobile = false, Scale = 0.5,
			},
		})
	end)
	if not okW or not Window then return end

	R.windWindow = Window
	R.guiOpen = true
	pcall(function() Window:OnOpen(function() R.guiOpen = true end) end)
	pcall(function() Window:OnClose(function() R.guiOpen = false end) end)
	if R.touchOnly then
		pcall(function() Window:Close() end)
		R.guiOpen = false
	end
	pcall(function() Window:Tag({ Title = VERSION, Icon = "flame", Color = Color3.fromHex("#1c1c1c"), Border = true }) end)

	local function RegSync(fn)
		R.guiSyncFns[#R.guiSyncFns + 1] = fn
	end
	local function RunCb(cb, v)
		if cb then
			local okCb, errCb = pcall(cb, v)
			if not okCb then LogErr("guiCb", errCb) end
		end
	end
	local function Tog(sec, title, desc, key, cb)
		local el = sec:Toggle({ Title = title, Desc = desc, Value = S[key], Callback = function(v)
			if typeof(v) ~= "boolean" then return end
			S[key] = v
			RunCb(cb, v)
		end })
		RegSync(function() if el and el.Set then pcall(function() el:Set(S[key], false) end) end end)
		return el
	end
	local function Sli(sec, title, desc, key, min, max, step, cb)
		local range = CLAMPS[key]
		if range then min, max = range[1], range[2] end
		local el = sec:Slider({ Title = title, Desc = desc, Step = step, Value = { Min = min, Max = max, Default = S[key] }, Callback = function(v)
			if not IsFinite(v) then return end
			S[key] = math.clamp(v, min, max)
			RunCb(cb, S[key])
		end })
		RegSync(function() if el and el.Set then pcall(function() el:Set(S[key]) end) end end)
		return el
	end
	local function Drop(sec, title, desc, key, pairsList, cb)
		local dispOf, valOf, values = {}, {}, {}
		for i, pr in ipairs(pairsList) do
			values[i], dispOf[pr[2]], valOf[pr[1]] = pr[1], pr[1], pr[2]
		end
		local el = sec:Dropdown({ Title = title, Desc = desc, Values = values, Value = dispOf[S[key]] or values[1], Callback = function(d)
			local v = valOf[d]
			if v ~= nil then S[key] = v RunCb(cb, v) end
		end })
		RegSync(function()
			if not el then return end
			local disp = dispOf[S[key]] or values[1]
			if el.Select then pcall(function() el:Select(disp) end)
			elseif el.Set then pcall(function() el:Set(disp) end) end
		end)
		return el
	end

	local TabSilent = Window:Tab({ Title = "サイレント", Icon = "crosshair", Border = true })
	local TabTrig = Window:Tab({ Title = "トリガー", Icon = "zap", Border = true })
	local TabESP = Window:Tab({ Title = "ESP", Icon = "eye", Border = true })
	local TabSys = Window:Tab({ Title = "設定", Icon = "settings", Border = true })

	local hookCb = function() pcall(InstallHooks) end
	do
		local sec = TabSilent:Section({ Title = "サイレントエイム" })
		Tog(sec, "有効", "カメラを動かさず弾道だけを敵へ曲げる", "silent", hookCb)
		Tog(sec, "Mouse.Hit / Target 曲げ", "ゲームがマウス座標を読む経路を書き換える（回転は保持）", "silentMouse", hookCb)
		Tog(sec, "Raycast 系 曲げ", "Workspace のレイ判定の向きを書き換える", "silentRay", hookCb)
		Tog(sec, "カメラレイ曲げ", "Camera の ScreenPointToRay 等の向きを書き換える", "silentCamRay", hookCb)
		Tog(sec, "射撃中のみ曲げる", "撃っていない間は照準データを素通しする", "fireGate")

		local sec2 = TabSilent:Section({ Title = "ターゲット" })
		Drop(sec2, "狙う部位", "最も近い部位は大きい部位を少し優先して外しを減らす", "targetMode", OPTS.targetMode)
		Drop(sec2, "優先度", "複数いる時の選び方。体力は瀕死を優先", "priority", OPTS.priority)
		Sli(sec2, "FOV", "この円の中の敵だけを狙う（px）", "fov", 40, 400, 5)
		Sli(sec2, "最大距離", "これより遠い敵は狙わない（m）", "maxDist", 100, 1200, 25)
		Sli(sec2, "命中率", "100 未満では一定割合で曲げない（%）", "hitChance", 10, 100, 5)
		Sli(sec2, "最大偏向角", "カメラ向きから大きく外れた射撃は曲げない（0=無制限）", "maxBend", 0, 120, 5)
		Tog(sec2, "壁チェック", "壁の向こうの敵は狙わない（自分のレイは曲げ対象外）", "wallCheck")
		Tog(sec2, "チームチェック", "味方を狙わない（チーム→色の順で判定）", "teamCheck")
		Tog(sec2, "スティッキー", "一度狙った敵を少し優先し続ける", "sticky")
		Tog(sec2, "保護チェック", "スポーン保護（フォースフィールド）中の敵を狙わない", "ffCheck")

		local sec3 = TabSilent:Section({ Title = "予測" })
		Tog(sec3, "予測", "敵の移動（速度＋加速度＋空中落下）から着弾位置を先読みする", "prediction")
		Tog(sec3, "予測位置で選定", "候補の選定も現在位置ではなく予測位置の画面距離で行う", "predSelect")
		Tog(sec3, "空中は胴体優先", "ジャンプ・落下中の敵は頭より胴体を優先して外しを減らす", "airTorso")
		Tog(sec3, "加重フィット", "直近の動きを重く見て、敵の方向転換への追従と予測の安定を上げる", "fitRecent")
		Tog(sec3, "表面クランプ", "狙う点が部位の外へ出ないよう表面に収めて外しを減らす", "partSurf")
		Sli(sec3, "予測量", "基本の先読み時間（秒）", "predAmount", 0, 0.3, 0.005)
		Tog(sec3, "Ping 補正", "自分の Ping 分だけ予測を自動で伸ばす", "pingComp")
		Tog(sec3, "リゾルバ", "敵の速度が急変したフレームは予測を抑え、ずらし・瞬間移動に外れにくくする", "resolver")
		Sli(sec3, "ヒット位置ばらつき", "狙う点を部位の中で少しばらつかせる（%）", "aimJitter", 0, 50, 1)
		Drop(sec3, "武器種別", "自動は装備中の武器で判定。予測の飛行時間が変わる", "weaponMode", OPTS.weaponMode)
		Sli(sec3, "投げ速度", "刀の投げの速さ（studs/秒）。実測に合わせて調整", "knifeSpeed", 60, 300, 5)
		Sli(sec3, "投げ落下補正", "投げの放物線落下をどれだけ上向きに補正するか（%）", "knifeDrop", 0, 100, 5)
		Sli(sec3, "銃の到達時間", "銃弾の到達遅れとして予測に加える秒数", "gunTravel", 0, 0.15, 0.005)

		local sec4 = TabSilent:Section({ Title = "表示" })
		Tog(sec4, "FOV 円", "有効範囲を画面に表示する", "showFov")
		Tog(sec4, "ターゲット線", "狙っている敵へ線を表示する", "showLine")
	end

	do
		local sec = TabTrig:Section({ Title = "トリガーボット" })
		Tog(sec, "有効", "狙った敵が確定したら自動で攻撃する。サイレント併用が前提", "trigger")
		Tog(sec, "全員オート", "画面に写った敵全員を順番に自動で撃つ。FOV・距離の制限なし（発動遅延も無効）", "multiFire")
		Tog(sec, "即時発射", "敵を認識した瞬間に撃つ。発動遅延を無効化し、認識したフレームで即発射する（敵・生存・壁・保護のチェックは維持）", "instantFire")
		Sli(sec, "発動遅延", "同じ敵を狙い続けてから撃つまでの時間（ms）。即時発射がオンの時は効かない", "triggerDelay", 0, 600, 10)
		Sli(sec, "クールダウン", "発動間隔の下限。武器の実クールダウンに合わせる。全員オートの回転速度もこれ", "triggerCooldown", 10, 1500, 10)
		Sli(sec, "範囲（銃・投げ）", "この距離まで自動発動する（m）", "triggerRange", 30, 600, 10)
		Sli(sec, "斬撃の範囲（刀）", "刀の接近攻撃が届く距離でのみ斬る（m）", "stabRange", 6, 30, 1)
		Tog(sec, "刀の自動投げ", "斬撃範囲の外ではツール内の Throw リモート→キー送信の順で投げる", "triggerThrow")
	end

	do
		local sec = TabESP:Section({ Title = "ESP" })
		Tog(sec, "有効", "敵の情報を壁越しに表示する（外部描画のみ・ゲーム内に何も置かない）", "esp")
		Tog(sec, "ボックス", "体の枠を描く", "espChams")
		Drop(sec, "ボックス形式", "通常は四角、コーナーは四隅だけ", "espBoxStyle", OPTS.espBoxStyle)
		Tog(sec, "塗りつぶし", "ボックス内を薄く塗る", "espFill")
		Tog(sec, "スケルトン", "骨格の線を描く", "espSkeleton")
		Tog(sec, "スケルトン輪郭", "骨格の下に黒い輪郭を引いて、明るい背景でも骨格を見失わない", "espSkelOutline")
		Drop(sec, "スケルトンの色", "体力=体力で色が変化 / 役割=ボックスと同じ色 / 固定=下で選んだ色", "espSkelMode", OPTS.espSkelMode)
		Drop(sec, "スケルトン固定色", "スケルトンの色を「固定」にした時の色", "espSkelCol", COLOR_OPTS)
		Sli(sec, "スケルトンの太さ", "骨格の線の太さの倍率（距離でも自動で変わる）", "espSkelThick", 1, 3, 1)
		Tog(sec, "関節ドット", "頭・両手・両足の関節に点を表示する", "espSkelJoints")
		Tog(sec, "武器名表示", "距離表示に、敵が装備している武器名も出す", "espWeaponName")
		Tog(sec, "トレーサー", "画面下から敵へ線を引く", "espTracer")
		Tog(sec, "頭ドット", "頭の位置に点を表示する", "espHeadDot")
		Tog(sec, "名前＋武器", "頭上に名前と装備武器（刀/銃）を表示する", "espName")
		Tog(sec, "武器で色分け", "刀持ちは赤、銃持ちは青で表示する", "espRoleColor")
		Tog(sec, "体力バー", "左に体力バーを表示する", "espHealth")
		Tog(sec, "距離", "下に距離と体力を表示する", "espDistance")
		Sli(sec, "ESP 距離上限", "これより遠い敵は表示しない（m）", "espMaxDist", 50, 1500, 25)
		Tog(sec, "画面外の矢印", "画面の外や背後にいる敵を、画面端の矢印で示す", "espArrows")
		Tog(sec, "ターゲット強調", "今狙っている敵を金色＋太枠で表示する", "espTargetCol")
		Tog(sec, "壁越し減光", "壁の向こうにいる敵を薄く表示して、見えている敵と見分ける", "espDim")
		Tog(sec, "ボックス輪郭", "ボックスの外側に黒い輪郭を描いて視認性を上げる", "espOutline")
		Tog(sec, "可視で色分け", "見えている敵は通常色、壁越しの敵はくすんだ色で表示する", "espVisCol")
		Tog(sec, "距離フェード", "遠い敵ほど少し薄く表示して近くの敵を目立たせる", "espDistFade")
		Tog(sec, "体力バーの滑らかさ", "体力バーの変化を滑らかにアニメーションする", "espHpSmooth")
		Drop(sec, "ESP の色", "武器色分けがオフの時の色", "espColor", COLOR_OPTS)
	end

	do
		local sec = TabSys:Section({ Title = "状態" })
		R.statusPara = sec:Paragraph({ Title = "状態", Desc = "初期化中" })
		local secF = TabSys:Section({ Title = "FPS ブースト" })
		R.fpsPara = secF:Paragraph({ Title = "現在の FPS", Desc = "計測中" })
		Tog(secF, "FPS ブースト", "影・ポストエフェクト・パーティクル・地形装飾・フォグを切り、画質を最速にする", "fpsBoost", function() FpsApply() end)
		Tog(secF, "超軽量（材質フラット）", "全パーツの材質をフラット化する（キャラのパーツは除外。床の摩擦感が変わることがある）。FPS ブーストと併用する", "fpsUltra", function() FpsApply() end)
		Tog(secF, "FPS 上限解除", "FPS キャップを 1000 に引き上げる（実測は端末性能と画面リフレッシュが上限）", "fpsUnlock", function() FpsCapApply() end)
		Tog(secF, "FPS を画面に表示", "画面左上に現在の FPS を常時表示する", "showFpsHud")
		local secS = TabSys:Section({ Title = "スピンボット" })
		Tog(secS, "スピンボット", "自分の体を高速で回転させ続け、敵の狙いを外れさせる", "spinBot")
		Sli(secS, "回転速度", "1秒あたりの回転角度（度）", "spinSpeed", 180, 3600, 60)
		local sec2 = TabSys:Section({ Title = "テーマ・キー" })
		Drop(sec2, "テーマ", "WindUI の配色テーマ", "theme", OPTS.theme,
			function(v) pcall(function() WindUI:SetTheme(v) end) end)
		Drop(sec2, "GUI 開閉キー", "Insert は常に併用できる", "guiKey", OPTS.guiKey, function(v)
			ApplyGuiKey(v)
		end)
		local sec3 = TabSys:Section({ Title = "設定ファイル" })
		sec3:Button({ Title = "設定を保存", Desc = "今の設定をファイルに保存する（値は自動で検証される）", Callback = SaveConfig })
		sec3:Button({ Title = "設定を読込", Desc = "保存した設定を読み込む", Callback = function() LoadConfig(false) end })
		sec3:Button({ Title = "推奨プリセット", Desc = "サイレント＋ESP の推奨構成を一括で適用する", Callback = ApplyPreset })
		sec3:Button({ Title = "初期設定に戻す", Desc = "全ての設定を初期値に戻す", Callback = ResetConfig })
		sec3:Button({ Title = "アンロード", Desc = "全機能を止めて GUI を消す（フックは無効化される）", Color = Color3.fromHex("#ff4830"), Callback = function() CTL.Unload() end })
	end
	pcall(function() Window:SelectTab(1) end)
end

local function BuildGui()
	local okG, errG = pcall(BuildGuiInner)
	R.guiOk = okG
	if not okG then
		LogErr("buildGui", errG)
		local win = R.windWindow
		R.windWindow, R.guiSyncFns, R.statusPara, R.fpsPara = nil, nil, nil, nil
		if win then pcall(function() win:Destroy() end) end
	end
end

local function UpdateStatus()
	local hookTx
	if typeof(hookmetamethod) ~= "function" then
		hookTx = "フック不可"
	elseif R.hookMouse and R.hookRay then
		hookTx = "フック有効"
	elseif R.hookMouse or R.hookRay then
		hookTx = "フック一部のみ"
	else
		hookTx = "フック未確認"
	end
	local clsTx = R.myClass == "Knife" and "刀" or (R.myClass == "Gun" and "銃" or "素手")
	local stx = hookTx .. "・" .. clsTx
	if ErrState.last then stx = stx .. "・直近エラー: " .. ErrState.last end
	if R.statusText ~= stx then
		R.statusText = stx
		if R.statusPara then pcall(function() R.statusPara:SetDesc(stx) end) end
	end
	local fpsInt = math.floor(R.fpsNow + 0.5)
	local ftx = string.format("現在 %d FPS", fpsInt)
	pcall(function()
		if typeof(getfpscap) == "function" then
			local cap = getfpscap()
			if typeof(cap) == "number" and cap > 0 then ftx = ftx .. string.format("（上限 %d）", math.floor(cap)) end
		end
	end)
	if R.fpsText ~= ftx then
		R.fpsText = ftx
		if R.fpsPara then pcall(function() R.fpsPara:SetDesc(ftx) end) end
	end
	if R.fpsHud then
		local hv = S.showFpsHud == true
		if R.fpsHud.Visible ~= hv then R.fpsHud.Visible = hv end
		if hv and R.fpsHud.Text ~= ftx then R.fpsHud.Text = ftx end
	end
end

local function SpinStep(dt)
	if not S.spinBot or R.charDead then return end
	local char = CharOf(LocalPlayer)
	local hum = HumOf(char)
	local root = RootOf(char)
	if not char or not root or (hum and hum.Sit) then return end
	local sdt = (IsFinite(dt) and dt > 0 and dt < 0.25) and dt or 0.016
	R.spinAng = ((R.spinAng or 0) + math.rad(S.spinSpeed) * sdt) % (math.pi * 2)
	pcall(function() root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, R.spinAng, 0) end)
end

local ToolRemCache = setmetatable({}, { __mode = "k" })
local function FindToolRemote(tool, kind)
	local entry = ToolRemCache[tool]
	if entry and entry[kind] ~= nil then
		local rem = entry[kind]
		if rem and rem.Parent then return rem end
		if rem == false and os.clock() - (entry[kind .. "At"] or 0) < 5 then return nil end
	end
	if not entry then entry = {} ToolRemCache[tool] = entry end
	local found = nil
	pcall(function()
		for _, ch in ipairs(tool:GetDescendants()) do
			if ch:IsA("RemoteEvent") then
				local nm = string.lower(ch.Name)
				if kind == "throw" and string.find(nm, "throw", 1, true) then found = ch return end
				if kind == "shoot" and (string.find(nm, "shoot", 1, true) or string.find(nm, "fire", 1, true)) then found = ch return end
			end
		end
	end)
	entry[kind] = found or false
	entry[kind .. "At"] = os.clock()
	return found
end
local function ThrowKnife(tool, now, markFired)
	if AimState.throwBackoff and now < AimState.throwBackoff then return end
	local remote = FindToolRemote(tool, "throw")
	if remote then
		markFired()
		pcall(function() remote:FireServer() end)
		return
	end
	local kp = typeof(keypress) == "function" and keypress or nil
	if not kp and not VIM then
		AimState.throwBackoff = now + 1
		return
	end
	markFired()
	local hold = 0.025 + math.random() * 0.02
	if kp then
		pcall(function()
			kp(Enum.KeyCode.E.Value)
			task.delay(hold, function() pcall(function() if typeof(keyrelease) == "function" then keyrelease(Enum.KeyCode.E.Value) end end) end)
		end)
	else
		pcall(function()
			VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
			task.delay(hold, function() pcall(function() VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game) end) end)
		end)
	end
end

local function VimClick(ap)
	if not VIM then return end
	pcall(function()
		VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, true, game, 0)
		task.delay(0.03, function() pcall(function() VIM:SendMouseButtonEvent(ap.X, ap.Y, 0, false, game, 0) end) end)
	end)
end

local function TriggerStep()
	if not (S.trigger or S.multiFire) or R.charDead or not R.part or not R.target or not R.rawPos then return end
	if S.silent and not RollChance() then return end
	local c = Cam()
	if not c then return end
	local now = os.clock()

	if not S.multiFire and S.instantFire then
		if R.warmP ~= R.target or R.warmTick == nil or R.tickId - R.warmTick > 1 then return end
		local charT = IsValidTarget(R.target, true)
		if not charT or R.part.Parent ~= charT then return end
		if S.wallCheck and not Visible(R.target, R.part, charT) then return end
	end

	local cls = WeaponClass()
	local char = R.myChar or CharOf(LocalPlayer)
	local tool = char and char:FindFirstChildOfClass("Tool")
	if not tool then return end
	local lroot = RootOf(char)
	local dist = (cls == "Knife" and lroot) and (R.rawPos - lroot.Position).Magnitude or (R.rawPos - c.CFrame.Position).Magnitude

	if not S.multiFire and not S.instantFire and now - R.targetSince < S.triggerDelay / 1000 then return end
	local cdFloor = S.instantFire and 10 or 50
	if now - R.lastTrigger < math.max(S.triggerCooldown, cdFloor) / 1000 then return end

	local function markFired()
		R.lastTrigger = now
		R.triggerPulse = now
		if R.target then R.multiShotAt[R.target] = now end
	end

	if cls == "Knife" and dist > S.stabRange then
		if S.triggerThrow and (S.multiFire or dist <= S.triggerRange) then
			ThrowKnife(tool, now, markFired)
		end
		return
	end
	if not S.multiFire and dist > S.triggerRange then return end

	local okAct = pcall(function() tool:Activate() end)
	if okAct then markFired() end

	if R.touchOnly then
		local ap = R.aimPoint
		local remote = FindToolRemote(tool, "shoot")
		if remote and pcall(function() remote:FireServer() end) then markFired() end
		if VIM then
			local sent = pcall(function() VIM:SendTouchEvent(TOUCH_ID_FIRE, Enum.UserInputState.Begin.Value, ap.X, ap.Y) end)
			if sent then markFired() end
			if sent then
				task.delay(0.03, function()
					if VIM then pcall(function() VIM:SendTouchEvent(TOUCH_ID_FIRE, Enum.UserInputState.End.Value, ap.X, ap.Y) end) end
				end)
			else
				VimClick(ap)
			end
		end
		task.delay(0.02, RestoreTouch)
		return
	end

	if typeof(mouse1press) == "function" and typeof(mouse1release) == "function" then
		markFired()
		pcall(function()
			mouse1press()
			task.delay(0.03, function() pcall(mouse1release) end)
		end)
	elseif typeof(mouse1click) == "function" then
		markFired()
		pcall(mouse1click)
	elseif VIM then
		markFired()
		VimClick(R.aimPoint)
	end
end

local function ClearPulsedTools()
	for _, cn in pairs(R.pulsedConns) do Disc(cn) end
	R.pulsedConns = setmetatable({}, { __mode = "k" })
	R.pulsedTools = setmetatable({}, { __mode = "k" })
end

local function PulseTool(tool)
	if not tool or R.pulsedTools[tool] then return end
	local okT, isTool = pcall(function() return tool:IsA("Tool") end)
	if not okT or not isTool then return end
	local okC, cn = pcall(function()
		return tool.Activated:Connect(function()
			if not R.dead then R.triggerPulse = os.clock() end
		end)
	end)
	if okC and cn then
		R.pulsedTools[tool] = true
		R.pulsedConns[tool] = cn
	end
end

local DiedConn = nil
local function BindLocalCharacter(char)
	R.myChar = char
	ClearTarget()
	VisFilter.char = nil
	Disc(DiedConn) DiedConn = nil
	Disc(R.actChildConn) R.actChildConn = nil
	Disc(R.actRemConn) R.actRemConn = nil
	ClearPulsedTools()

	pcall(function()
		for _, ch in ipairs(char:GetChildren()) do PulseTool(ch) end
		R.actChildConn = char.ChildAdded:Connect(function(ch)
			PulseTool(ch)
			if ch:IsA("Tool") then pcall(RefreshClasses) end
		end)
		R.actRemConn = char.ChildRemoved:Connect(function(ch)
			if ch:IsA("Tool") then pcall(RefreshClasses) end
		end)
	end)

	local hum = HumOf(char)
	if hum then
		R.charDead = hum.Health <= 0
		DiedConn = hum.Died:Connect(function()
			R.charDead = true
			ClearTarget()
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
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Keyboard then
			if R.touchOnly then RestoreTouch(true) end
			R.touchOnly = false
		elseif R.touchOnly and t ~= Enum.UserInputType.Touch then
			RestoreTouch()
		end
	end))
end)

Conn(UserInputService.InputBegan:Connect(function(input, gpe)
	if input.UserInputType == Enum.UserInputType.Touch then R.touchOnly = true end
	if (input.UserInputType == Enum.UserInputType.MouseButton1 and not gpe) or (input.UserInputType == Enum.UserInputType.Touch and gpe) then
		R.inputs[input] = input.UserInputType
		R.inputDown = true
		R.inputStamp = os.clock()
	end
	if not gpe and input.KeyCode == Enum.KeyCode.Insert and S.guiKey ~= "Insert" and R.windWindow then
		pcall(function()
			if R.windWindow.Toggle then R.windWindow:Toggle()
			elseif R.guiOpen then R.windWindow:Close()
			else R.windWindow:Open() end
		end)
	end
end))

local function InputReleased(input)
	if R.inputs[input] then
		R.inputs[input] = nil
		if not next(R.inputs) then R.inputDown = false end
	end
end
Conn(UserInputService.InputEnded:Connect(InputReleased))
pcall(function()
	Conn(UserInputService.InputCancelled:Connect(InputReleased))
end)
pcall(function()
	Conn(UserInputService.WindowFocusReleased:Connect(function()
		R.inputs = {}
		R.inputDown = false
	end))
end)

Conn(RunService.RenderStepped:Connect(function(dt)
	if R.dead then return end
	local okFrame, errFrame = pcall(function()
		R.tickId = R.tickId + 1
		if IsFinite(dt) and dt > 0 and dt < 0.25 then R.dtEma = R.dtEma * 0.95 + dt * 0.05 end
		if IsFinite(dt) and dt > 0.001 then
			local fi = 1 / dt
			if fi < 5000 then R.fpsNow = R.fpsNow * 0.95 + fi * 0.05 end
		end
		R.loadTier = (R.dtEma > 0.028 and 2) or (R.dtEma > 0.02 and 1) or 0
		R.visTtl = 0.1 + R.loadTier * 0.05
		R.rayMax = R.loadTier == 2 and 2 or 4
		R.aimPoint = AimPoint()

		if S.pingComp then
			local pm = PingMs()
			AimState.pingEma = AimState.pingEma and (AimState.pingEma * 0.65 + pm * 0.35) or pm
		end

		if os.clock() > ErrState.pause then
			local okA, errA, okB, errB, okF, errF = true, nil, true, nil, true, nil
			if S.silent or S.trigger or S.showLine or S.multiFire then
				okA, errA = pcall(SelectTarget)
				if not okA then LogErr("select", errA) end
			end
			if okA and not R.target and (S.silent or S.multiFire) and IsFiring() then
				okF, errF = pcall(FireAcquire)
				if not okF then LogErr("fireAcquire", errF) end
			end
			okB, errB = pcall(TriggerStep)
			if not okB then LogErr("trigger", errB) end
			if okA and okB and okF then
				ErrState.streak = 0
			else
				ErrState.streak = ErrState.streak + 1
				if ErrState.streak > 30 then
					ErrState.pause = os.clock() + 2
					ErrState.streak = 0
					ClearTarget()
				end
			end
		end

		local okSpin, errSpin = pcall(SpinStep, dt)
		if not okSpin then LogErr("spin", errSpin) end

		R.espFrame = R.espFrame + 1
		local espToggledOff = AimState.lastEspOn and not S.esp
		AimState.lastEspOn = S.esp
		if espToggledOff or S.esp then
			local okEsp, errEsp = pcall(RefreshESP)
			if not okEsp then
				LogErr("esp", errEsp)
				for _, o in pairs(R.espObjs) do pcall(HideESP, o) end
			end
		end

		local c = Cam()
		R.camObj = c
		R.fovRing.Visible = S.showFov and S.silent
		if R.fovRing.Visible then
			local effFov = S.fov * (R.part and K.FOV_HOLD or 1)
			if OverlayState.ringX ~= R.aimPoint.X or OverlayState.ringY ~= R.aimPoint.Y or OverlayState.ringF ~= effFov then
				OverlayState.ringX, OverlayState.ringY, OverlayState.ringF = R.aimPoint.X, R.aimPoint.Y, effFov
				R.fovRing.Position = UDim2.new(0, R.aimPoint.X, 0, R.aimPoint.Y)
				R.fovRing.Size = UDim2.new(0, effFov * 2, 0, effFov * 2)
			end
			local wantCol = R.part and R.colGreen or R.colWhite
			if OverlayState.ringCol ~= wantCol then
				OverlayState.ringCol = wantCol
				R.fovStroke.Color = wantCol
			end
		end

		if S.showLine and R.part and R.pos and c then
			local sp, on = c:WorldToViewportPoint(R.pos)
			if on and sp.Z > 0 then
				local diff = Vector2.new(sp.X, sp.Y) - R.aimPoint
				R.lineF.Visible = true
				R.lineF.Position = UDim2.new(0, R.aimPoint.X, 0, R.aimPoint.Y)
				R.lineF.Size = UDim2.new(0, diff.Magnitude, 0, 1)
				R.lineF.Rotation = math.deg(math.atan2(diff.Y, diff.X))
			else
				R.lineF.Visible = false
			end
		else
			R.lineF.Visible = false
		end
	end)
	if not okFrame then LogErr("frame", errFrame) end
end))

task.spawn(function()
	local tick = 0
	while not R.dead do
		tick = tick + 1
		local okLoop, errLoop = pcall(function()
			local okS, errS = pcall(UpdateStatus)
			if not okS then LogErr("status", errS) end

			if S.silent and ((S.silentMouse and not R.hookMouse) or ((S.silentRay or S.silentCamRay) and not R.hookRay)) and typeof(hookmetamethod) == "function" and os.clock() - AimState.hookRetryAt > 2 then
				AimState.hookRetryAt = os.clock()
				local okHr, errHr = pcall(InstallHooks)
				if not okHr then LogErr("hookRetry", errHr) end
			end

			if R.touchOnly then
				local okLt, lt = pcall(function() return UserInputService:GetLastInputType() end)
				if okLt and lt ~= nil and lt ~= Enum.UserInputType.Touch then
					TouchState.guardStuck = TouchState.guardStuck + 1
					if TouchState.guardStuck >= 4 then
						TouchState.guardStuck = 2
						task.spawn(function()
							local pm2 = ControlsModule()
							if pm2 then
								pcall(function() pm2:Disable() end)
								task.wait(0.05)
								if not pcall(function() pm2:Enable() end) then TouchState.pmCache = nil end
								if R.dead then return end
							end
							TouchState.restoreAt = nil
							RestoreTouch(true)
						end)
					else
						RestoreTouch(TouchState.guardStuck == 2)
					end
				else
					TouchState.guardStuck = 0
				end
			end

			if R.inputDown then
				local held = os.clock() - R.inputStamp
				local stale = held > 10
				if not stale and held > 3 then
					stale = true
					for _, t in pairs(R.inputs) do
						if t == Enum.UserInputType.Touch then stale = false break end
					end
					if stale then
						local okP, pressed = pcall(function()
							return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
						end)
						if okP and pressed then stale = false R.inputStamp = os.clock() end
					end
				end
				if stale then
					R.inputs = {}
					R.inputDown = false
				end
			end
			if tick % 3 == 0 then
				local okC, errC = pcall(RefreshClasses)
				if not okC then LogErr("classes", errC) end
				if R.charDead and not DiedConn then
					local lc2 = CharOf(LocalPlayer)
					local hum2 = HumOf(lc2)
					if lc2 and hum2 and hum2.Health > 0 then BindLocalCharacter(lc2) end
				end
			end
		end)
		if not okLoop then LogErr("loop", errLoop) end
		task.wait(0.15)
	end
end)

local function WatchPlayer(p)
	if p == LocalPlayer then return end
	CharConn(p, p.CharacterAdded:Connect(function() ClearPlayerCaches(p) FpsState.charAt = 0 end))
end

for _, p in ipairs(Players:GetPlayers()) do WatchPlayer(p) end
Conn(Players.PlayerAdded:Connect(function(p) R.playerList = nil WatchPlayer(p) end))
Conn(Players.PlayerRemoving:Connect(function(p)
	ClearESP(p)
	ClearPlayerCaches(p)
	if R.multiCurP == p then R.multiCurP = nil end
	R.playerList = nil
	local t = R.charConns[p]
	if t then DiscAll(t) R.charConns[p] = nil end
	if R.target == p then ClearTarget() end
end))
pcall(function()
	Conn(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		R.camObj = Workspace.CurrentCamera
		VisFilter.cam = nil
	end))
end)
pcall(function()
	Conn(LocalPlayer.CharacterRemoving:Connect(function()
		R.myChar = nil
		R.charDead = true
		ClearTarget()
	end))
end)
Conn(LocalPlayer.CharacterAdded:Connect(function(char)
	FpsState.charAt = 0
	task.spawn(function()
		task.wait(0.1)
		if not R.dead and CharOf(LocalPlayer) == char then BindLocalCharacter(char) end
	end)
end))

local function Unload()
	if R.unloading then return end
	R.unloading = true
	pcall(function() RestoreTouch(true) end)
	R.dead = true
	if CTL.Key then Env[CTL.Key] = nil end

	S.silent, S.esp, S.spinBot, S.fpsBoost, S.fpsUnlock, S.trigger, S.multiFire = false, false, false, false, false, false, false
	pcall(FpsApply)
	pcall(FpsCapApply)

	pcall(function()
		local espKeys = {}
		for p in pairs(R.espObjs) do espKeys[#espKeys + 1] = p end
		for _, p in ipairs(espKeys) do ClearESP(p) end
	end)
	pcall(ClearPulsedTools)
	pcall(function()
		for _, t in pairs(R.charConns) do DiscAll(t) end
	end)
	R.charConns = {}
	Disc(DiedConn) DiedConn = nil
	Disc(R.actChildConn) R.actChildConn = nil
	Disc(R.actRemConn) R.actRemConn = nil
	pcall(function() DiscAll(R.conns) end)
	R.conns = {}
	Disc(FpsState.conn) FpsState.conn = nil
	Disc(FpsState.litConn) FpsState.litConn = nil
	R.myChar = nil

	ClearTarget()
	R.camObj = nil
	for _, name in ipairs(PLAYER_CACHES) do R[name] = {} end
	R.rootCache = setmetatable({}, { __mode = "k" })
	R.stickyEnt, R.inputs, R.jitter, R.playerList, R.multiCurP = {}, {}, nil, nil, nil
	AimState.tsTool, AimState.hiddenFolder = nil, nil
	TouchState.tgCache, TouchState.pmCache = nil, nil
	FpsState.charSet, FpsState.orig, FpsState.lit, FpsState.ter = nil, nil, nil, nil
	ErrState.log, ErrState.logAt = {}, {}
	local win = R.windWindow
	R.fpsHud, R.errHud, R.windWindow, R.statusPara, R.fpsPara, R.guiSyncFns = nil, nil, nil, nil, nil, nil
	CandBuf, CommitSt = {}, {}
	VisFilter.char, VisFilter.cam = nil, nil
	VisParams.FilterDescendantsInstances = {}

	pcall(function() R.fovRing.Visible = false R.lineF.Visible = false end)
	pcall(function() if win then win:Destroy() end end)
	pcall(function() Overlay:Destroy() end)
	R.overlay = nil
end
CTL.Unload = Unload

local function InitStep(tag, fn)
	local ok, err = pcall(fn)
	if not ok then LogErr(tag, err) end
	return ok
end

if not R.dead then
	InitStep("config", function() LoadConfig(true) end)
	if not R.dead then InitStep("gui", BuildGui) end
	if not R.dead and S.silent then InitStep("hooks", InstallHooks) end
	if not R.dead and S.fpsBoost then InitStep("fps", FpsApply) end
	if not R.dead and S.fpsUnlock then InitStep("fpscap", FpsCapApply) end
	if not R.dead then InitStep("classes", RefreshClasses) end
	if not R.dead then
		InitStep("bind", function()
			local char = CharOf(LocalPlayer)
			if char then BindLocalCharacter(char) end
		end)
	end
	if not R.dead then InitStep("status", UpdateStatus) end
	if not R.dead then
		Notify((WindUI and R.guiOk) and "読み込み完了" or ("GUIを作れなかった（" .. tostring(R.windErr or "作成失敗") .. "）"))
	end
end
