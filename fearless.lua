local UNIVERSE_ID = 10768266283
local PLACE_ID = 126053292546368
local PLACE_IDS = { [126053292546368] = true, [131088854031226] = true }
if game.GameId ~= UNIVERSE_ID and not PLACE_IDS[game.PlaceId] then
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local Workspace = workspace

local LP = Players.LocalPlayer
if not LP then return end

local genv = (type(getgenv) == "function" and getgenv()) or _G
local prev = genv.__FEARLESS
if prev and prev.Running then
	prev.Running = false
	if prev.Unload then pcall(prev.Unload) end
end

local S = {
	Running = true,
	Target = nil, Locked = nil,
	_errs = {},
}
genv.__FEARLESS = S

local Core = {}
do
	local errs = S._errs
	Core.guard = function(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then
			local e = tostring(err)
			if #errs < 64 and errs[#errs] ~= e then errs[#errs + 1] = e end
		end
		return ok
	end
	local reg = { conns = {}, cleanups = {} }
	Core.reg = reg
	Core.conn = function(sig, fn)
		local c = sig:Connect(fn)
		reg.conns[#reg.conns + 1] = c
		return c
	end
	Core.connObj = function(c)
		if c then reg.conns[#reg.conns + 1] = c end
		return c
	end
	Core.cleanup = function(fn)
		reg.cleanups[#reg.cleanups + 1] = fn
	end
	Core.drainConns = function()
		for _, c in ipairs(reg.conns) do pcall(function() c:Disconnect() end) end
	end
	Core.drainCleanups = function()
		for i = #reg.cleanups, 1, -1 do pcall(reg.cleanups[i]) end
	end
end
local guard = Core.guard
local conn = Core.conn

local Sys = {
	lib = { pingCache = nil, pingAt = 0, insetCache = nil, insetAt = 0, centerMemo = {} },
	los = { aim = 0, norm = 0, filter = {}, smokeF = nil },
	inp = { firePath = nil, toolCache = {} },
	cache = { list = {}, alist = {}, tlist = {}, at = 0, fullAt = 0, dirty = true, hooked = {}, tcDistinct = nil },
	aim = { lockSince = 0, lockSeen = 0, velTrack = {}, partOrder = { "頭", "胸", "中心" }, lastTrigger = 0, lastTrigFire = 0, lastKnife = 0, pickP = nil, pickPart = nil },
	net = { remote = nil, conn = nil, hitFor = nil, lastHit = {} },
	esp = { pool = {}, draw = 0, frame = 0, stepN = 0, itemOff = {}, visCursor = 0, visMap = {}, warnText = nil, warnShown = false, warnInit = false, warnVpX = nil, ren = {}, off = {}, renN = 0, offN = 0, teamCol = Color3.fromRGB(100, 190, 255), scanAt = 0, pickItems = {}, objItems = {}, pickDraws = {}, pickVis = {}, pickF = nil, objF = nil },
	lm = { orig = nil },
	opt = { level = 0, applied = { false, false, false, false },
		orig = setmetatable({}, { __mode = "k" }), claim = setmetatable({}, { __mode = "k" }),
		mem = { setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" }) },
		terrOrig = nil, qualOrig = nil, qualStuck = false, connWs = nil, connLight = nil, trigWs = nil, trigLight = nil, trigMap = nil, mapRef = nil, pend = {}, pendHead = 1, pendSet = {}, cov = { enq = 0, done = 0, cbA = 0, cbC = 0, cbM = 0, seen = { 0, 0, 0, 0 }, wrote = { 0, 0, 0, 0 } }, bulk = false, restoreSkipped = 0, mismatch = nil, terrainDeco = false },
	mov = { flyAtt = nil, flyLv = nil, flyAo = nil, flyHrp = nil, up = false, down = false, noclipOrig = {}, noclipOn = false, aimHeld = false, holdGui = nil, flyGui = nil, lastAfk = 0, afkCount = 0 },
	ui = { fbGui = nil, elemByFlag = {}, built = false, osageOk = false, ov = nil },
}
local CACHE = Sys.cache
local AIM = Sys.aim
local ESP = Sys.esp
local OPT = Sys.opt
local MOV = Sys.mov
local NET = Sys.net
local UI = Sys.ui

local OSAGE = nil
do
	local urls = {
		"https://raw.githubusercontent.com/0rnx4/OSAGE-UI/main/standalone.lua",
		"https://cdn.jsdelivr.net/gh/0rnx4/OSAGE-UI@main/standalone.lua",
		"https://raw.githubusercontent.com/0rnx4/OSAGE-UI/main/main.lua",
		"https://cdn.jsdelivr.net/gh/0rnx4/OSAGE-UI@main/main.lua",
	}
	for _, u in ipairs(urls) do
		local ok, lib = pcall(function()
			local src = game:HttpGet(u)
			local fn = loadstring(src)
			if not fn then error("loadstring") end
			return fn()
		end)
		if ok and type(lib) == "table" and type(lib.CreateWindow) == "function" then
			OSAGE = lib
			break
		end
	end
end
local FALLBACK = not OSAGE

local COL = {
	BLACK = Color3.fromRGB(0, 0, 0),
	WHITE = Color3.fromRGB(255, 255, 255),
	INFO = Color3.fromRGB(230, 230, 230),
	HP_HI = Color3.fromRGB(80, 255, 110),
	HP_MID = Color3.fromRGB(255, 200, 60),
	HP_LOW = Color3.fromRGB(255, 70, 70),
	FOV_RED = Color3.fromRGB(255, 60, 60),
	ESP = Color3.fromRGB(255, 70, 70),
	ESP_VIS = Color3.fromRGB(80, 255, 120),
	THICK = 2,
}

local Lib = {}
do
	local L = Lib
	local st = Sys.lib
	function L.rootOf(char, hum)
		local rp = char:FindFirstChild("HumanoidRootPart")
		if rp and rp:IsA("BasePart") then return rp end
		if hum then
			local ok, hr = pcall(function() return hum.RootPart end)
			if ok and hr and hr:IsA("BasePart") then return hr end
		end
		local rp2 = char:FindFirstChild("RootPart")
		if rp2 and rp2:IsA("BasePart") then return rp2 end
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("BasePart") and string.find(string.lower(ch.Name), "root", 1, true) then return ch end
		end
		for _, n in ipairs({ "Gf2Root", "CodBodyRoot", "CodMotionRoot" }) do
			local p = char:FindFirstChild(n)
			if p and p:IsA("BasePart") then return p end
		end
		return nil
	end
	function L.headOf(char)
		if not char then return nil end
		local p = char:FindFirstChild("Head")
		if p and p:IsA("BasePart") and not p:IsA("MeshPart") then return p end
		local p2 = char:FindFirstChild("Low_Head01")
		if p2 and p2:IsA("BasePart") then return p2 end
		local best, bestVol = nil, math.huge
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("BasePart") and not ch:IsA("MeshPart") and string.find(string.lower(ch.Name), "head", 1, true) then
				local vol = ch.Size.X * ch.Size.Y * ch.Size.Z
				if vol > 0 and vol < bestVol then best, bestVol = ch, vol end
			end
		end
		if best then return best end
		if p and p:IsA("BasePart") then return p end
		local ut = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if ut and ut:IsA("BasePart") then return ut end
		return nil
	end
	function L.partOf(char, name)
		if not char then return nil end
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then return p end
		return nil
	end
	function L.partFor(char, hum, name)
		if name == "頭" then
			return L.headOf(char) or L.rootOf(char, hum)
		elseif name == "胸" then
			return L.partOf(char, "UpperTorso") or L.partOf(char, "Torso") or L.partOf(char, "Low_Body03") or L.rootOf(char, hum)
		else
			return L.rootOf(char, hum)
		end
	end
	function L.myChar()
		local c = LP.Character
		if not c then return nil, nil, nil end
		local hum = c:FindFirstChildOfClass("Humanoid")
		local hrp = hum and L.rootOf(c, hum) or c:FindFirstChild("HumanoidRootPart")
		return c, hum, hrp
	end
	function L.computeTcDistinct()
		local distinct = {}
		local n = 0
		for _, q in ipairs(Players:GetPlayers()) do
			local okQ, qc = pcall(function() return q.TeamColor end)
			if okQ and qc ~= nil then
				local key = tostring(qc)
				if not distinct[key] then distinct[key] = true n += 1 end
			end
		end
		return n >= 2
	end
	function L.isEnemy(p)
		local okT, myTeam = pcall(function() return LP.Team end)
		local okT2, otTeam = pcall(function() return p.Team end)
		if okT and okT2 and myTeam ~= nil and otTeam ~= nil then
			return myTeam ~= otTeam
		end
		local okA, myTA = pcall(function() return LP:GetAttribute("Team") end)
		local okA2, otTA = pcall(function() return p:GetAttribute("Team") end)
		if okA and okA2 and myTA ~= nil and otTA ~= nil then
			return myTA ~= otTA
		end
		local okS, mySq = pcall(function() return LP:GetAttribute("Squad") end)
		local okS2, otSq = pcall(function() return p:GetAttribute("Squad") end)
		if okS and okS2 and type(mySq) == "string" and type(otSq) == "string" and mySq ~= "" and otSq ~= "" then
			return mySq ~= otSq
		end
		local okC, myCol = pcall(function() return LP.TeamColor end)
		local okC2, otCol = pcall(function() return p.TeamColor end)
		if okC and okC2 and myCol ~= nil and otCol ~= nil then
			local distinct2 = CACHE.tcDistinct
			if distinct2 == nil then
				distinct2 = L.computeTcDistinct()
				CACHE.tcDistinct = distinct2
			end
			if distinct2 then
				return myCol ~= otCol
			end
		end
		return true
	end
	function L.serverNow()
		local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
		if ok and type(t) == "number" and t > 0 then return t end
		return os.time()
	end
	function L.spawnProtected(char, srvNow)
		local sv = char:GetAttribute("SpawnImmuneUntil")
		if type(sv) == "number" and sv > (srvNow or L.serverNow()) then return true end
		local v = char:GetAttribute("ProtectedUntil")
		if type(v) == "number" and v > os.time() then return true end
		if char:GetAttribute("SpawnProtection") == true then return true end
		return false
	end
	function L.baseValid(p)
		if not p or p == LP or not p.Character then return nil end
		local hum = p.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return nil end
		if p:GetAttribute("Alive") == false then return nil end
		if p:GetAttribute("Invincible") == true then return nil end
		local hrp = L.rootOf(p.Character, hum)
		if not hrp then return nil end
		return hum, hrp
	end
	function L.effHpOf(char, hum)
		local hp = hum and hum.Health or 0
		local mx = hum and hum.MaxHealth or 0
		if char then
			local sh = char:GetAttribute("Shield")
			if type(sh) == "number" and sh > 0 then hp += sh end
			local sm = char:GetAttribute("ShieldMax")
			if type(sm) == "number" and sm > 0 then mx += sm end
		end
		return hp, math.max(1, mx)
	end
	function L.weaponOf(char)
		if not char then return nil end
		local w = char:GetAttribute("EquippedWeaponId")
		if type(w) == "string" and w ~= "" then return w end
		for _, v in ipairs(char:GetChildren()) do
			if v:IsA("Tool") then return v.Name end
		end
		return nil
	end
	function L.getPing()
		local now = os.clock()
		if st.pingCache and now - st.pingAt < 1 then return st.pingCache end
		st.pingAt = now
		local okA, pa = pcall(function() return LP:GetAttribute("Ping") end)
		if okA and type(pa) == "number" and pa > 0 and pa < 1000 then st.pingCache = pa / 1000 return st.pingCache end
		local ok, v = pcall(function()
			local stats = game:GetService("Stats")
			local item = stats and stats.Network and stats.Network.ServerStatsItem and stats.Network.ServerStatsItem["Data Ping"]
			if item then return item:GetValue() end
			return nil
		end)
		if ok and type(v) == "number" and v > 0 and v < 1000 then st.pingCache = v / 1000 return st.pingCache end
		st.pingCache = 0.08
		return st.pingCache
	end
	function L.getInset()
		local now = os.clock()
		if st.insetCache and now - st.insetAt < 1 then return st.insetCache end
		st.insetAt = now
		st.insetCache = Vector2.new(0, 0)
		local ok, ins = pcall(function() return GuiService:GetGuiInset() end)
		if ok and ins then st.insetCache = ins end
		return st.insetCache
	end
	function L.screenCenter(cam)
		local vp = cam.ViewportSize
		local m = st.centerMemo
		if m.v and m.cam == cam and m.x == vp.X and m.y == vp.Y then
			return m.v
		end
		m.v = Vector2.new(vp.X / 2, vp.Y / 2)
		m.cam, m.x, m.y = cam, vp.X, vp.Y
		return m.v
	end
	function L.clickCenter(cam)
		local c = L.screenCenter(cam)
		local ins = L.getInset()
		return Vector2.new(c.X + ins.X, c.Y + ins.Y)
	end
	function L.cornerSegs(x, y, w, h)
		local lx = math.max(6, w * 0.26)
		local ly = math.max(6, h * 0.20)
		if lx * 2 > w then lx = w / 2 end
		if ly * 2 > h then ly = h / 2 end
		return {
			{ x, y, x + lx, y }, { x, y, x, y + ly },
			{ x + w - lx, y, x + w, y }, { x + w, y, x + w, y + ly },
			{ x, y + h, x + lx, y + h }, { x, y + h - ly, x, y + h },
			{ x + w - lx, y + h, x + w, y + h }, { x + w, y + h - ly, x + w, y + h },
		}
	end
	S._effHp = L.effHpOf
	S._weaponOf = L.weaponOf
	S._isEnemy = L.isEnemy
	S._screenCenter = L.screenCenter
	S._clickCenter = L.clickCenter
	S._headOf = L.headOf
	S._corner = L.cornerSegs
end

local Los = {}
do
	local st = Sys.los
	st.rays = 0
	st.cache = {}
	local RAY_CAP = 40
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local function smokeFolder()
		local f = st.smokeF
		if f and f.Parent == Workspace then return f end
		local nf = Workspace:FindFirstChild("Smokes")
		st.smokeF = nf
		return nf
	end
	local function isSmokeHit(inst)
		if not inst then return false end
		local sf = st.smokeF
		local cur = inst
		for _ = 1, 12 do
			if not cur then break end
			if sf and cur == sf then return true end
			local okP, par = pcall(function() return cur.Parent end)
			if not okP then break end
			cur = par
		end
		local okN, nm = pcall(function() return inst.Name end)
		if okN and type(nm) == "string" and string.find(string.lower(nm), "smoke", 1, true) then return true end
		return false
	end
	local function losCompute(fromPos, targetChar, targetPart)
		local cam = Workspace.CurrentCamera
		local origin = fromPos
		if not origin then
			if not cam then return true end
			origin = cam.CFrame.Position
		end
		local dir = targetPart.Position - origin
		local dist = dir.Magnitude
		if dist < 1 then return true end
		local unit = dir.Unit
		for i = #st.filter, 1, -1 do st.filter[i] = nil end
		local mc = LP.Character
		if mc then st.filter[#st.filter + 1] = mc end
		if targetChar then st.filter[#st.filter + 1] = targetChar end
		local sf = smokeFolder()
		if sf then st.filter[#st.filter + 1] = sf end
		rayParams.FilterDescendantsInstances = st.filter
		local cur = origin
		local remain = dist - 1
		for skip = 0, 3 do
			if st.rays >= RAY_CAP then return false end
			st.rays += 1
			local ok, hit = pcall(function()
				return Workspace:Raycast(cur, unit * remain, rayParams)
			end)
			if not ok then return true end
			if not hit then return true end
			if skip < 3 and hit.Position and isSmokeHit(hit.Instance) then
				local adv = (hit.Position - cur).Magnitude + 0.15
				if adv >= remain then return true end
				cur = hit.Position + unit * 0.15
				remain -= adv
			else
				return false
			end
		end
		return false
	end
	local function losClear(fromPos, targetChar, targetPart, aimPrio)
		if aimPrio then
			st.aim += 1
			if st.aim > 10 then return false end
		else
			st.norm += 1
			if st.norm > 8 then return false end
		end
		if targetPart then
			local origin = fromPos
			if not origin then
				local cam = Workspace.CurrentCamera
				if cam then origin = cam.CFrame.Position end
			end
			if origin then
				local ce = st.cache[targetPart]
				if ce and ce.o == origin then return ce.r end
				local res = losCompute(fromPos, targetChar, targetPart)
				if ce then
					ce.o = origin ce.r = res
				else
					st.cache[targetPart] = { o = origin, r = res }
				end
				return res
			end
		end
		return losCompute(fromPos, targetChar, targetPart)
	end
	local function visiblePart(char, hum)
		local chosen = S.AimPart
		local first = Lib.partFor(char, hum, chosen)
		if not first then return nil, nil end
		if not S.WallCheck then return first, chosen end
		if losClear(nil, char, first, true) then return first, chosen end
		for _, name in ipairs(AIM.partOrder) do
			if name ~= chosen then
				local part = Lib.partFor(char, hum, name)
				if part and part ~= first and losClear(nil, char, part, true) then
					return part, name
				end
			end
		end
		return nil, nil
	end
	Los.clear = losClear
	Los.smokeFolder = smokeFolder
	Los.visiblePart = visiblePart
	Los.clearCache = function()
		for k in pairs(st.cache) do st.cache[k] = nil end
	end
	Los.resetBudgets = function()
		st.aim = 0 st.norm = 0 st.rays = 0
		Los.clearCache()
	end
	S._losClear = losClear
	S._smokeFolder = smokeFolder
	S._visiblePart = visiblePart
	S._losAUsed = function() return st.aim end
	S._losRays = function() return st.rays end
	S._losReset = Los.resetBudgets
end

local Inp = {}
do
	local st = Sys.inp
	local tc = st.toolCache
	local function equippedTool()
		local now = os.clock()
		if tc.v and now - (tc.at or 0) < 0.3 then
			local ok, par = pcall(function() return tc.v.Parent end)
			if ok and par == LP.Character then return tc.v end
			tc.v = nil
		end
		tc.at = now
		local char = LP.Character
		if char then
			for _, v in ipairs(char:GetChildren()) do
				if v:IsA("Tool") then tc.v = v return v end
			end
		end
		tc.v = nil
		return nil
	end
	local function toolIsKnife(tool)
		if not tool then return false end
		local n = string.lower(tool.Name)
		return string.find(n, "knife", 1, true) or string.find(n, "karambit", 1, true) or string.find(n, "melee", 1, true) or string.find(n, "sword", 1, true) or string.find(n, "dagger", 1, true) or string.find(n, "ナイフ", 1, true) or string.find(n, "近接", 1, true)
	end
	local function toolIsGun(tool)
		if not tool then return false end
		if toolIsKnife(tool) then return false end
		return true
	end
	local function vimClickCenter()
		local ok = pcall(function()
			local vim = game:GetService("VirtualInputManager")
			local cam = Workspace.CurrentCamera
			local x, y = 0, 0
			if cam then local c = Lib.clickCenter(cam) x, y = c.X, c.Y end
			vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
			vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
		return ok
	end
	local function gameAutoFire()
		local ok, v = pcall(function() return LP:GetAttribute("AutoFireActive") end)
		return ok and v == true
	end
	local function fireOnce()
		local tool = equippedTool()
		if tool then
			st.firePath = "tool"
			pcall(function() tool:Activate() end)
			return "tool"
		end
		if type(mouse1press) == "function" and type(mouse1release) == "function" then
			st.firePath = "mouse1"
			pcall(function() mouse1press() mouse1release() end)
			return "mouse1"
		end
		st.firePath = "vim"
		vimClickCenter()
		return "vim"
	end
	Inp.equippedTool = equippedTool
	Inp.toolIsKnife = toolIsKnife
	Inp.toolIsGun = toolIsGun
	Inp.gameAutoFire = gameAutoFire
	Inp.fireOnce = fireOnce
	S._firePath = function() return st.firePath end
	S._fireOnce = fireOnce
end

local CacheSys = {}
do
	local myCharF, rootOfF, headOfF, isEnemyF = Lib.myChar, Lib.rootOf, Lib.headOf, Lib.isEnemy
	local function hookPlayer(p)
		if not p or CACHE.hooked[p] then return end
		CACHE.hooked[p] = true
		local okC, c = pcall(function()
			if p.CharacterAdded then
				return conn(p.CharacterAdded, function() CACHE.dirty = true end)
			end
			return nil
		end)
		if okC and c then CACHE.hooked[p] = c end
	end
	if Players.PlayerAdded then
		conn(Players.PlayerAdded, function(p)
			CACHE.dirty = true
			hookPlayer(p)
		end)
	end
	local function sampleVel(p, root)
		if not p or not root then return nil end
		local pos = root.Position
		local now = os.clock()
		local st = AIM.velTrack[p]
		if not st then
			st = { vx = 0, vy = 0, vz = 0, seeded = false, cad = 0, lt = now, lx = pos.X, ly = pos.Y, lz = pos.Z, cx = pos.X, cy = pos.Y, cz = pos.Z, ct = now, px = nil, py = nil, pz = nil, pt = nil }
			AIM.velTrack[p] = st
			return nil
		end
		if st.v and st.vx == nil then
			st.vx, st.vy, st.vz = st.v.X, st.v.Y, st.v.Z
			st.v = nil
		end
		local dx, dy, dz = pos.X - st.lx, pos.Y - st.ly, pos.Z - st.lz
		local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
		st.lx, st.ly, st.lz = pos.X, pos.Y, pos.Z
		if dist > 60 then
			st.vx, st.vy, st.vz = 0, 0, 0
			st.seeded = false
			st.cad = 0
			st.lt = now
			st.ox, st.oy, st.oz, st.otm = nil, nil, nil, nil
			st.cx, st.cy, st.cz, st.ct = pos.X, pos.Y, pos.Z, now
			st.px, st.py, st.pz, st.pt = nil, nil, nil, nil
			return nil
		end
		local cdx, cdy, cdz = pos.X - st.cx, pos.Y - st.cy, pos.Z - st.cz
		local cdist = math.sqrt(cdx * cdx + cdy * cdy + cdz * cdz)
		if cdist > 0.02 then
			local iv = now - st.ct
			if iv > 0.004 and iv < 1 then
				if st.cad > 0 then st.cad = st.cad + (iv - st.cad) * 0.5 else st.cad = iv end
				if st.cad > 0.25 then st.cad = 0.25 end
			end
			st.px, st.py, st.pz, st.pt = st.cx, st.cy, st.cz, st.ct
			st.cx, st.cy, st.cz, st.ct = pos.X, pos.Y, pos.Z, now
			local idt = st.pt and (st.ct - st.pt) or 0
			if idt > 0.004 then
				local rx, ry, rz = (st.cx - st.px) / idt, (st.cy - st.py) / idt, (st.cz - st.pz) / idt
				local rm = math.sqrt(rx * rx + ry * ry + rz * rz)
				if rm > 90 then local sc = 90 / rm rx, ry, rz = rx * sc, ry * sc, rz * sc end
				if not st.seeded then
					st.vx, st.vy, st.vz = rx, ry, rz
					st.seeded = true
				else
					local nx, ny, nz = st.vx + (rx - st.vx) * 0.3, st.vy + (ry - st.vy) * 0.3, st.vz + (rz - st.vz) * 0.3
					local nm = math.sqrt(nx * nx + ny * ny + nz * nz)
					if nm > 90 then local sc = 90 / nm nx, ny, nz = nx * sc, ny * sc, nz * sc end
					st.vx, st.vy, st.vz = nx, ny, nz
				end
			end
		else
			local idleFor = now - st.ct
			local cad = st.cad > 0 and st.cad or 0.08
			local hold = math.max(0.08, math.min(cad * 1.5, 0.375))
			if idleFor > hold then
				local dtc = now - (st.lt or now)
				if dtc > 0 then
					local f = math.exp(-dtc / 0.12)
					st.vx *= f st.vy *= f st.vz *= f
				end
			end
		end
		st.lt = now
		return nil
	end
	local function entryInvalid(e, srvNow)
		local hum, char = e.hum, e.char
		if not hum or not char or hum.Health <= 0 then return true end
		if e.p.Character ~= char then return true end
		if e.p:GetAttribute("Alive") == false then return true end
		if e.p:GetAttribute("Invincible") == true then return true end
		if S.SpawnCheck and Lib.spawnProtected(char, srvNow) then return true end
		if e.foe and S.TeamCheck and not Lib.isEnemy(e.p) then return true end
		if not e.foe and S.TeamCheck then return true end
		return false
	end
	local function distOf(a, b)
		if not a or not b then return 0 end
		local ap, bp = a.Position, b.Position
		local dx, dy, dz = ap.X - bp.X, ap.Y - bp.Y, ap.Z - bp.Z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	local function refreshCache(force)
		local now = os.clock()
		local full = force or CACHE.dirty or (now - CACHE.fullAt >= 0.25)
		if not full and now - CACHE.at < 0.05 then return end
		CACHE.at = now
		local _, _, myHrp = Lib.myChar()
		local srvNow = Lib.serverNow()
		if not full then
			local pruned = false
			for _, lst in ipairs({ CACHE.alist, CACHE.list }) do
				for i = #lst, 1, -1 do
					local e = lst[i]
					if entryInvalid(e, srvNow) then
						table.remove(lst, i)
						pruned = true
					else
						e.dist = distOf(e.hrp, myHrp)
					end
				end
			end
			local seenV = {}
			for _, e in ipairs(CACHE.alist) do seenV[e.p] = true end
			for p in pairs(AIM.velTrack) do
				if not seenV[p] then AIM.velTrack[p] = nil end
			end
			if pruned then CACHE.dirty = true end
			if CACHE.tlist then
				for i = #CACHE.tlist, 1, -1 do
					local e = CACHE.tlist[i]
					if not e.hum or e.hum.Health <= 0 or e.p.Character ~= e.char then
						table.remove(CACHE.tlist, i)
					else
						e.dist = distOf(e.hrp, myHrp)
					end
				end
			end
			return
		end
		CACHE.fullAt = now
		CACHE.dirty = false
		local list, alist = CACHE.list, CACHE.alist
		for i = #list, 1, -1 do list[i] = nil end
		for i = #alist, 1, -1 do alist[i] = nil end
		local present = {}
		local byP = CACHE.byP
		if not byP then byP = {} CACHE.byP = byP end
		local byT = CACHE.byT
		if not byT then byT = {} CACHE.byT = byT end
		CACHE.tcDistinct = Lib.computeTcDistinct()
		for _, p in ipairs(Players:GetPlayers()) do
			hookPlayer(p)
			local hum, hrp = Lib.baseValid(p)
			if hum and hrp then
				local char = p.Character
				local foe = Lib.isEnemy(p)
				local prot = Lib.spawnProtected(char, srvNow)
				local targetOk = (foe or not S.TeamCheck) and (not prot or not S.SpawnCheck)
				local espOk = foe and (not prot or not S.SpawnCheck)
				if targetOk then
					present[p] = true
					sampleVel(p, hrp)
					local e = byP[p]
					if e and e.char == char then
						e.hum, e.hrp, e.foe = hum, hrp, foe
						e.head = Lib.headOf(char)
						e.chest = Lib.partFor(char, hum, "胸")
						e.root = hrp
						e.dist = distOf(hrp, myHrp)
					else
						e = {
							p = p, hum = hum, hrp = hrp, char = char, foe = foe,
							head = Lib.headOf(char),
							chest = Lib.partFor(char, hum, "胸"),
							root = hrp,
							dist = distOf(hrp, myHrp),
						}
						byP[p] = e
					end
					alist[#alist + 1] = e
					if espOk then list[#list + 1] = e end
				end
			end
		end
		for p in pairs(byP) do
			if not present[p] then byP[p] = nil end
		end
		local tlist = CACHE.tlist
		for i = #tlist, 1, -1 do tlist[i] = nil end
		local tPresent = {}
		if S.EspTeam then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LP and not Lib.isEnemy(p) then
					local char = p.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum and hum.Health > 0 and p:GetAttribute("Alive") ~= false then
						local hrp = Lib.rootOf(char, hum)
						if hrp then
							tPresent[p] = true
							local e = byT[p]
							if e and e.char == char then
								e.hum, e.hrp = hum, hrp
								e.head = Lib.headOf(char)
								e.dist = distOf(hrp, myHrp)
							else
								e = {
									p = p, hum = hum, hrp = hrp, char = char, team = true,
									head = Lib.headOf(char),
									dist = distOf(hrp, myHrp),
								}
								byT[p] = e
							end
							tlist[#tlist + 1] = e
						end
					end
				end
			end
		end
		for p in pairs(byT) do
			if not tPresent[p] then byT[p] = nil end
		end
		for p in pairs(AIM.velTrack) do
			if not present[p] then AIM.velTrack[p] = nil end
		end
	end
	CacheSys.refresh = refreshCache
	CacheSys.sampleVel = sampleVel
	CacheSys.hookPlayer = hookPlayer
	CACHE.refresh = refreshCache
	CACHE.sampleVel = sampleVel
	S._cache = CACHE
	S._refreshCache = refreshCache
	S._markDirty = function() CACHE.dirty = true end
	S._sampleVel = sampleVel
	S._velTrack = AIM.velTrack
	S._velOf = function(p)
		local st = AIM.velTrack[p]
		if not st then return nil end
		if st.v then return st.v end
		return Vector3.new(st.vx, st.vy, st.vz)
	end
	S._cadenceOf = function(p) local st = AIM.velTrack[p] return st and st.cad or nil end
end

local Target = {}
do
	local LEAD_BUFFER = 0.10
	local function leadFor(pred)
		local scale = (tonumber(pred) or 0) / 10
		if scale < 0 then scale = 0 end
		local lead = (LEAD_BUFFER + Lib.getPing() * 0.5) * scale
		if lead < 0 then lead = 0 elseif lead > 0.20 then lead = 0.20 end
		return lead
	end
	local PRED_OFF_CAP = 2.5
	local PRED_SMOOTH_TAU = 0.04
	local function predictedPos(part, plr)
		local fm = AIM.framePred
		if fm then
			local mv = fm[part]
			if mv then return mv end
		end
		local pos = part.Position
		local st = plr and AIM.velTrack[plr]
		local res = pos
		if st then
			local vx, vy, vz = st.vx, st.vy, st.vz
			if st.v then vx, vy, vz = st.v.X, st.v.Y, st.v.Z end
			if vx and vx * vx + vy * vy + vz * vz >= 0.01 then
				local lead = leadFor(S.AimPred)
				local ox, oy, oz = vx * lead, vy * lead, vz * lead
				local om = math.sqrt(ox * ox + oy * oy + oz * oz)
				if om > PRED_OFF_CAP then
					local sc = PRED_OFF_CAP / om
					ox, oy, oz = ox * sc, oy * sc, oz * sc
				end
				local now = os.clock()
				if st.ox then
					local dt = now - (st.otm or now)
					if dt > 0 then
						local a = 1 - math.exp(-dt / PRED_SMOOTH_TAU)
						st.ox = st.ox + (ox - st.ox) * a
						st.oy = st.oy + (oy - st.oy) * a
						st.oz = st.oz + (oz - st.oz) * a
					end
				else
					st.ox, st.oy, st.oz = ox, oy, oz
				end
				st.otm = now
				res = Vector3.new(pos.X + st.ox, pos.Y + st.oy, pos.Z + st.oz)
			else
				st.ox, st.oy, st.oz, st.otm = nil, nil, nil, nil
			end
		end
		if fm then fm[part] = res end
		return res
	end
	local function pickScore(e, d2)
		if S.AimPriority == "距離が近い" then
			return e.dist
		elseif S.AimPriority == "体力が低い" then
			local hp = Lib.effHpOf(e.char, e.hum)
			return hp
		end
		return d2
	end
	local function partForEntry(e, name)
		local p
		if name == "頭" then p = e.head or e.root
		elseif name == "胸" then p = e.chest
		else p = e.root end
		if p then return p end
		return Lib.partFor(e.char, e.hum, name)
	end
	local function visiblePartEntry(e)
		local chosen = S.AimPart
		local first = partForEntry(e, chosen)
		if not first then return nil, nil end
		if not S.WallCheck then return first, chosen end
		if Los.clear(nil, e.char, first, true) then return first, chosen end
		for _, name in ipairs(AIM.partOrder) do
			if name ~= chosen then
				local part = partForEntry(e, name)
				if part and part ~= first and Los.clear(nil, e.char, part, true) then
					return part, name
				end
			end
		end
		return nil, nil
	end
	local function predOf(memo, e, base)
		local v = memo[e]
		if v == nil then
			v = predictedPos(base, e.p)
			memo[e] = v
		end
		return v
	end
	local function lockedVisible(cam, center, memo, fovMul, needPart)
		for _, e in ipairs(CACHE.alist) do
			if e.p == S.Locked then
				local base = partForEntry(e, S.AimPart)
				if base then
					local pos = predOf(memo, e, base)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * fovMul then
							if not needPart then return e.p, base, d2 end
							local part = visiblePartEntry(e)
							if part then return e.p, part, d2 end
						end
					end
				end
				break
			end
		end
		return nil, nil, nil
	end
	local pickCands = {}
	local pickCandPool = {}
	local function pickTarget()
		local cam = Workspace.CurrentCamera
		if not cam then return nil, nil, nil end
		CacheSys.refresh(false)
		Los.clearCache()
		local center = Lib.screenCenter(cam)
		local predMemo = {}
		if S.Locked then
			local p, part, d2 = lockedVisible(cam, center, predMemo, 1.35, true)
			if p then return p, part, d2 end
		end
		local nC = 0
		for _, e in ipairs(CACHE.alist) do
			local base = partForEntry(e, S.AimPart)
			if base then
				local pos = predOf(predMemo, e, base)
				local sp, onScreen = cam:WorldToViewportPoint(pos)
				if onScreen then
					local dx, dy = sp.X - center.X, sp.Y - center.Y
					local d2 = math.sqrt(dx * dx + dy * dy)
					if d2 <= S.AimFov then
						nC += 1
						local c = pickCandPool[nC]
						if not c then c = {} pickCandPool[nC] = c end
						c.e, c.d2, c.score = e, d2, pickScore(e, d2)
						pickCands[nC] = c
					end
				end
			end
		end
		for i = nC + 1, #pickCands do pickCands[i] = nil end
		table.sort(pickCands, function(a, b) return a.score < b.score end)
		local best, bestPart, bestD2 = nil, nil, nil
		for _, c in ipairs(pickCands) do
			local part = visiblePartEntry(c.e)
			if part then best, bestPart, bestD2 = c.e.p, part, c.d2 break end
		end
		if best and S.Locked and best ~= S.Locked and os.clock() - AIM.lockSince < 0.12 then
			local p, part, d2 = lockedVisible(cam, center, predMemo, 1.35, true)
			if p then return p, part, d2 end
		end
		if not best and S.Locked and os.clock() - (AIM.lockSeen or 0) < 0.12 then
			local p, part, d2 = lockedVisible(cam, center, predMemo, 1.35, false)
			if p then return p, part, d2 end
		end
		return best, bestPart, bestD2
	end
	Target.leadFor = leadFor
	Target.predict = predictedPos
	Target.pick = pickTarget
	Target.visiblePartEntry = visiblePartEntry
	S._leadFor = leadFor
	S._predict = predictedPos
	S._pick = pickTarget
end

local AimSys = {}
do
	local function bendAngleDeg(a, b)
		if not a or not b then return 0 end
		local am, bm = a.Magnitude, b.Magnitude
		if am < 1e-6 or bm < 1e-6 then return 0 end
		local c = (a.X * b.X + a.Y * b.Y + a.Z * b.Z) / (am * bm)
		if c > 1 then c = 1 elseif c < -1 then c = -1 end
		return math.deg(math.acos(c))
	end
	local function smoothAlpha(dt)
		local s = math.clamp(S.AimSmooth, 0, 100) / 100
		local k = 1.5 + s * 28.5
		return 1 - math.exp(-k * dt)
	end
	local function trigCross(p0, p1, c, r)
		local dx, dy = p1.X - p0.X, p1.Y - p0.Y
		local fx, fy = p0.X - c.X, p0.Y - c.Y
		local a = dx * dx + dy * dy
		if a < 1e-9 then return (fx * fx + fy * fy) <= r * r end
		local t = -(fx * dx + fy * dy) / a
		if t < 0 then t = 0 elseif t > 1 then t = 1 end
		local px, py = fx + dx * t, fy + dy * t
		return (px * px + py * py) <= r * r
	end
	local function aimRotate(cam, pos, dt)
		local dv = pos - cam.CFrame.Position
		if dv.Magnitude <= 0.1 then return end
		local cur = cam.CFrame.LookVector
		local ang = bendAngleDeg(cur, dv)
		if ang < 0.3 then return end
		if ang < 2 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
			return
		end
		local a = smoothAlpha(dt)
		if ang < 6 then a = a + (1 - a) * (1 - ang / 6) end
		local step = ang * a
		local maxStep = 1200 * dt
		if step > maxStep then step = maxStep end
		if step >= ang - 1e-6 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
		else
			local f = step / ang
			local nd = cur * (1 - f) + dv.Unit * f
			if nd.Magnitude > 1e-4 then
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + nd.Unit)
			end
		end
	end
	local function triggerStep(cam, p, part)
		if not S.Trigger then return end
		if Inp.gameAutoFire() then return end
		local nowA = os.clock()
		local center = Lib.screenCenter(cam)
		local fire = false
		local posP = Target.predict(part, p)
		local spN, onN = cam:WorldToViewportPoint(posP)
		if onN then
			local dx, dy = spN.X - center.X, spN.Y - center.Y
			if math.sqrt(dx * dx + dy * dy) <= S.TrigFov then fire = true end
		end
		if not fire then
			local vv = S._velOf(p)
			if vv and vv.Magnitude >= 0.1 then
				local sp0, on0 = cam:WorldToViewportPoint(part.Position)
				local pp = part.Position
				local dts = S.TriggerDelay / 1000
				local sp1, on1 = cam:WorldToViewportPoint(Vector3.new(pp.X + vv.X * dts, pp.Y + vv.Y * dts, pp.Z + vv.Z * dts))
				if on0 and on1 and trigCross(sp0, sp1, center, S.TrigFov) then fire = true end
			end
		end
		if fire then
			local tool = Inp.equippedTool()
			if (not tool) or Inp.toolIsGun(tool) then
				if nowA - AIM.lastTrigger >= (S.TriggerDelay / 1000) and nowA - AIM.lastTrigFire >= (S.TrigInterval / 1000) then
					AIM.lastTrigger = nowA
					AIM.lastTrigFire = nowA
					Inp.fireOnce()
				end
			end
		end
	end
	AimSys.rotate = aimRotate
	AimSys.triggerStep = triggerStep
	S._bendAngle = bendAngleDeg
	S._smoothAlpha = smoothAlpha
	S._trigCross = trigCross
end

local NetSys = {}
do
	local function findChild(parent, name, useWait)
		if not parent then return nil end
		if useWait then
			local okW, resW = pcall(function() return parent:WaitForChild(name, 2) end)
			if okW and resW then return resW end
		end
		local okF, resF = pcall(function() return parent:FindFirstChild(name) end)
		if okF and resF then return resF end
		return nil
	end
	local function resolveRemotes(useWait)
		if NET.remote and NET.remote.Parent ~= nil then return NET.remote end
		NET.remote = nil
		local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
		if not ok or not rs then return nil end
		local remotes = findChild(rs, "Remotes", useWait)
		if not remotes then return nil end
		NET.remote = findChild(remotes, "HitConfirm", useWait)
		return NET.remote
	end
	local function vec3Like(v)
		if v == nil then return false end
		local ok, x, y, z = pcall(function() return v.X, v.Y, v.Z end)
		return ok and type(x) == "number" and type(y) == "number" and type(z) == "number"
	end
	local function lastHitFor(p)
		local h = NET.lastHit[p]
		if h and os.clock() - h.at < 1.5 then return h end
		return nil
	end
	local function onHitConfirm(data)
		if type(data) ~= "table" then return end
		S._lastHit = data
		local now = os.clock()
		if type(data.damage) == "number" and vec3Like(data.position) then
			local bestP, bestD = nil, 6
			for _, e in ipairs(CACHE.list) do
				local dd = (e.hrp.Position - data.position).Magnitude
				if dd < bestD then bestD = dd bestP = e.p end
			end
			if bestP then
				NET.lastHit[bestP] = { dmg = data.damage, zone = data.zone, at = now }
			end
		end
	end
	local function connectHitConfirm()
		if not S.Running then return false end
		if NET.conn then
			if NET.remote and NET.remote.Parent ~= nil and NET.hitFor == NET.remote then return true end
			pcall(function() NET.conn:Disconnect() end)
			NET.conn = nil
			S._hitConfirmLive = false
			NET.hitFor = nil
			NET.remote = nil
		end
		if not NET.remote then resolveRemotes(false) end
		if not NET.remote then return false end
		local ok = pcall(function()
			NET.conn = NET.remote.OnClientEvent:Connect(onHitConfirm)
		end)
		if ok and NET.conn then
			Core.connObj(NET.conn)
			NET.hitFor = NET.remote
			S._hitConfirmLive = true
			return true
		end
		return false
	end
	NetSys.resolve = resolveRemotes
	NetSys.connect = connectHitConfirm
	NetSys.lastHitFor = lastHitFor
	S._resolveRemotes = resolveRemotes
	S._hitConfirmRemote = function() return NET.remote end
	S._onHitConfirm = onHitConfirm
	S._connectHitConfirm = connectHitConfirm
	S._lastHitFor = lastHitFor
	task.spawn(function()
		resolveRemotes(true)
		connectHitConfirm()
	end)
end

local KnifeSys = {}
do
	local function knifeEquipped()
		if Inp.toolIsKnife(Inp.equippedTool()) then return true end
		local char = LP.Character
		if char then
			local okW, w = pcall(function() return char:GetAttribute("EquippedWeaponId") end)
			if okW and w == "Knife" then return true end
		end
		return false
	end
	local function knifeStep(now)
		if not S.Knife then return end
		if not knifeEquipped() then return end
		local _, _, myHrp = Lib.myChar()
		if not myHrp then return end
		CacheSys.refresh(false)
		local best, bestDist = nil, math.huge
		for _, ce in ipairs(CACHE.alist) do
			if ce.dist <= S.KnifeRange and ce.dist < bestDist then
				if S.WallCheck and not Los.clear(myHrp.Position, ce.char, ce.hrp) then continue end
				if S.KnifeFront then
					local lv = myHrp.CFrame.LookVector
					local dx, dz = ce.hrp.Position.X - myHrp.Position.X, ce.hrp.Position.Z - myHrp.Position.Z
					local dm = math.sqrt(dx * dx + dz * dz)
					local lm = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
					if dm > 0.01 and lm > 0.01 then
						local dot = (dx * lv.X + dz * lv.Z) / (dm * lm)
						if dot < 0.5 then continue end
					end
				end
				best, bestDist = ce, ce.dist
			end
		end
		if best and now - AIM.lastKnife >= 0.28 then
			AIM.lastKnife = now
			local cam = Workspace.CurrentCamera
			if cam then
				local goal = CFrame.lookAt(cam.CFrame.Position, best.hrp.Position)
				cam.CFrame = goal
			end
			Inp.fireOnce()
		end
	end
	KnifeSys.step = knifeStep
	KnifeSys.equipped = knifeEquipped
end

local EspSys = {}
do
	local ESP_CAP = 420
	local ESP_ITEM_CAP = ESP_CAP - 20
	local function q5(v) return math.floor(v * 2 + 0.5) * 0.5 end
	local function q1(v) return math.floor(v + 0.5) end
	local segBuf = {}
	for i = 1, 8 do segBuf[i] = { 0, 0, 0, 0 } end
	local function cornerSegsInto(buf, x, y, w, h)
		local lx = math.max(6, w * 0.26)
		local ly = math.max(6, h * 0.20)
		if lx * 2 > w then lx = w / 2 end
		if ly * 2 > h then ly = h / 2 end
		local s
		s = buf[1] s[1], s[2], s[3], s[4] = x, y, x + lx, y
		s = buf[2] s[1], s[2], s[3], s[4] = x, y, x, y + ly
		s = buf[3] s[1], s[2], s[3], s[4] = x + w - lx, y, x + w, y
		s = buf[4] s[1], s[2], s[3], s[4] = x + w, y, x + w, y + ly
		s = buf[5] s[1], s[2], s[3], s[4] = x, y + h, x + lx, y + h
		s = buf[6] s[1], s[2], s[3], s[4] = x, y + h - ly, x, y + h
		s = buf[7] s[1], s[2], s[3], s[4] = x + w - lx, y + h, x + w, y + h
		s = buf[8] s[1], s[2], s[3], s[4] = x + w, y + h - ly, x + w, y + h
		return buf
	end
	local espPhaseCtr = 0
	local infoParts = {}
	local seenScratch = {}
	local seenList = {}
	local pickMemo = {}
	local trFromV, trFromX, trFromY = nil, nil, nil
	local function tracerFrom(cam)
		local vp = cam.ViewportSize
		if trFromV and trFromX == vp.X and trFromY == vp.Y then return trFromV end
		trFromX, trFromY = vp.X, vp.Y
		trFromV = Vector2.new(vp.X / 2, vp.Y)
		return trFromV
	end
	local function newDraw(kind)
		local ok, d = pcall(function() return Drawing.new(kind) end)
		if ok and d then ESP.draw += 1 return d end
		return nil
	end
	local SKEL_PAIRS = {
		{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
		{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" }, { "LeftLowerArm", "LeftHand" },
		{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" }, { "RightLowerArm", "RightHand" },
		{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" }, { "LeftLowerLeg", "LeftFoot" },
		{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" }, { "RightLowerLeg", "RightFoot" },
	}
	local function ensureDot(e)
		if e.headDot == nil and ESP.draw + 1 <= ESP_ITEM_CAP then e.headDot = newDraw("Circle") end
	end
	local function ensureTracer(e)
		if e.tracer == nil and ESP.draw + 1 <= ESP_ITEM_CAP then e.tracer = newDraw("Line") end
	end
	local function ensureArrow(e)
		if e.arrow == nil and ESP.draw + 1 <= ESP_ITEM_CAP then e.arrow = newDraw("Triangle") end
	end
	local function ensureArrowText(e)
		if e.arrowText == nil and ESP.draw + 1 <= ESP_ITEM_CAP then e.arrowText = newDraw("Text") end
	end
	local function ensureDir(e)
		if e.dirLine == nil and ESP.draw + 1 <= ESP_ITEM_CAP then e.dirLine = newDraw("Line") end
	end
	local function ensureSkel(e)
		if type(e.skel) == "table" then return end
		if ESP.draw + #SKEL_PAIRS > ESP_ITEM_CAP then e.skel = nil return end
		e.skel = nil
		e._skCol = nil
		e._skelDrawn = false
		e._skG = {}
		e._skV = {}
		local made = {}
		for i = 1, #SKEL_PAIRS do
			local d = newDraw("Line")
			if d then made[#made + 1] = d end
		end
		if #made == #SKEL_PAIRS then
			e.skel = made
		else
			for _, d in ipairs(made) do
				ESP.draw = math.max(0, ESP.draw - 1)
				pcall(function() d:Remove() end)
			end
			e.skel = nil
		end
	end
	local function skelPartsOf(e, char)
		if e._skelChar ~= char then
			e._skelChar = char
			e._skelParts = {}
			for i, pr in ipairs(SKEL_PAIRS) do
				local a = Lib.partOf(char, pr[1])
				local b = Lib.partOf(char, pr[2])
				e._skelParts[i] = (a and b) and { a, b } or false
			end
		end
		return e._skelParts
	end
	local function espBaseCost()
		return (S.EspBox and 16 or 0) + 4
	end
	local function espCreate()
		espPhaseCtr = (espPhaseCtr + 1) % 3
		local e = { lines = {}, outlines = {}, texts = {}, boxOn = false, _phase = espPhaseCtr }
		if S.EspBox then
			for i = 1, 8 do e.outlines[i] = newDraw("Line") end
			for i = 1, 8 do e.lines[i] = newDraw("Line") end
			e.boxOn = true
		end
		e.hpBg = newDraw("Square")
		e.hpFg = newDraw("Square")
		e.name = newDraw("Text")
		e.info = newDraw("Text")
		return e
	end
	local function espSyncBox(e)
		if e.boxOn and not S.EspBox then
			local n = 0
			for _, l in ipairs(e.outlines) do if l then n += 1 pcall(function() l:Remove() end) end end
			for _, l in ipairs(e.lines) do if l then n += 1 pcall(function() l:Remove() end) end end
			ESP.draw = math.max(0, ESP.draw - n)
			e.outlines = {}
			e.lines = {}
			e.boxOn = false
			e._gx = nil
			e._boxVis = false
			e._boxInit = false
		elseif not e.boxOn and S.EspBox then
			if ESP.draw + 16 <= ESP_CAP then
				for i = 1, 8 do e.outlines[i] = newDraw("Line") end
				for i = 1, 8 do e.lines[i] = newDraw("Line") end
				e.boxOn = true
				e._gx = nil
				e._boxVis = false
				e._boxInit = false
			end
		end
	end
	local function espHideRen(e)
		if not e or e._renHidden then return end
		e._renHidden = true
		e._gx = nil
		e._boxVis = false
		e._trVis = false
		e._hdVis = false
		e._dirVis = false
		if e._skV then for j in pairs(e._skV) do e._skV[j] = false end end
		for _, l in ipairs(e.outlines) do if l then l.Visible = false end end
		for _, l in ipairs(e.lines) do if l then l.Visible = false end end
		if e.hpBg then e.hpBg.Visible = false end
		if e.hpFg then e.hpFg.Visible = false end
		if e.name then e.name.Visible = false end
		if e.info then e.info.Visible = false end
		if e.headDot then e.headDot.Visible = false end
		if e.tracer then e.tracer.Visible = false end
		if e.dirLine then e.dirLine.Visible = false end
		if e.skel then for _, l in ipairs(e.skel) do if l then l.Visible = false end end end
	end
	local function espHide(e)
		if not e or e._hidden then return end
		e._hidden = true
		e._renHidden = true
		e._gx = nil
		e._boxVis = false
		e._trVis = false
		e._hdVis = false
		e._dirVis = false
		e._arVis = false
		e._adtVis = false
		if e._skV then for j in pairs(e._skV) do e._skV[j] = false end end
		for _, l in ipairs(e.outlines) do if l then l.Visible = false end end
		for _, l in ipairs(e.lines) do if l then l.Visible = false end end
		if e.hpBg then e.hpBg.Visible = false end
		if e.hpFg then e.hpFg.Visible = false end
		if e.name then e.name.Visible = false end
		if e.info then e.info.Visible = false end
		if e.headDot then e.headDot.Visible = false end
		if e.tracer then e.tracer.Visible = false end
		if e.arrow then e.arrow.Visible = false end
		if e.arrowText then e.arrowText.Visible = false end
		if e.dirLine then e.dirLine.Visible = false end
		if e.skel then for _, l in ipairs(e.skel) do if l then l.Visible = false end end end
	end
	local function espRemove(p)
		local e = ESP.pool[p]
		if not e then return end
		ESP.pool[p] = nil
		local n = 0
		for _, l in ipairs(e.outlines) do if l then n += 1 end end
		for _, l in ipairs(e.lines) do if l then n += 1 end end
		for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "headDot", "tracer", "arrow", "arrowText", "dirLine" }) do if e[k] then n += 1 end end
		if e.skel then for _, l in ipairs(e.skel) do if l then n += 1 end end end
		ESP.draw = math.max(0, ESP.draw - n)
		for _, l in ipairs(e.outlines) do if l then pcall(function() l:Remove() end) end end
		for _, l in ipairs(e.lines) do if l then pcall(function() l:Remove() end) end end
		for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "headDot", "tracer", "arrow", "arrowText", "dirLine" }) do
			if e[k] then pcall(function() e[k]:Remove() end) end
		end
		if e.skel then for _, l in ipairs(e.skel) do if l then pcall(function() l:Remove() end) end end end
	end
	local function hpColor(pct)
		if pct > 0.55 then return COL.HP_HI end
		if pct > 0.28 then return COL.HP_MID end
		return COL.HP_LOW
	end
	local HP_GRAD = {}
	local function hpGradColor(pct)
		local step = math.floor(math.clamp(pct, 0, 1) * 20 + 0.5)
		local c = HP_GRAD[step]
		if c then return c end
		local t = step / 20
		local r, g, b
		if t < 0.5 then
			local u = t * 2
			r = 255 g = 70 + (200 - 70) * u b = 70 + (60 - 70) * u
		else
			local u = (t - 0.5) * 2
			r = 255 + (80 - 255) * u g = 200 + (255 - 200) * u b = 60 + (110 - 60) * u
		end
		c = Color3.fromRGB(math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5))
		HP_GRAD[step] = c
		return c
	end
	local function espColFor(isTeam, visible, pct)
		if isTeam then return ESP.teamCol end
		if S.EspHpColor then return hpGradColor(pct) end
		return visible and COL.ESP_VIS or COL.ESP
	end
	local function folderCached(name, key)
		local f = ESP[key]
		if f and f.Parent == Workspace then return f end
		local nf = Workspace:FindFirstChild(name)
		ESP[key] = nf
		return nf
	end
	local function scanItems(folder, out)
		for i = #out, 1, -1 do out[i] = nil end
		if not folder then return end
		for _, ch in ipairs(folder:GetChildren()) do
			if #out >= 20 then break end
			local pos = nil
			local okB, isPart = pcall(function() return ch:IsA("BasePart") end)
			if okB and isPart then
				pos = ch.Position
			else
				local okP, piv = pcall(function() return ch:GetPivot() end)
				if okP and piv then pos = piv.Position end
			end
			if pos then out[#out + 1] = { inst = ch, name = ch.Name, pos = pos } end
		end
	end
	local function drawPickups(cam)
		local n = 0
		local camPosP = cam.CFrame.Position
		local function renderList(items)
			for _, it in ipairs(items) do
				n += 1
				local d = ESP.pickDraws[n]
				if not d then
					if ESP.draw + 1 > ESP_ITEM_CAP then return end
					d = newDraw("Text")
					if not d then return end
					ESP.pickDraws[n] = d
				end
				local dist = (it.pos - camPosP).Magnitude
				local sp, on = cam:WorldToViewportPoint(it.pos)
				if on and dist <= S.EspMaxDist then
					if not ESP.pickVis[n] then ESP.pickVis[n] = true d.Visible = true end
					local pm = pickMemo[n]
					if not pm then pm = {} pickMemo[n] = pm end
					local txt = it.name .. " " .. tostring(math.floor(dist)) .. "m"
					if pm.txt ~= txt or pm.sz ~= S.EspTextSize then
						pm.txt, pm.sz = txt, S.EspTextSize
						d.Text = txt
						d.Size = math.max(8, S.EspTextSize - 1)
						d.Center = true
						d.Outline = true
						d.Color = COL.INFO
					end
					if not pm.x or math.abs(sp.X - pm.x) >= 0.5 or math.abs(sp.Y - pm.y) >= 0.5 then
						pm.x, pm.y = sp.X, sp.Y
						d.Position = Vector2.new(sp.X, sp.Y)
					end
				else
					if ESP.pickVis[n] then ESP.pickVis[n] = false d.Visible = false end
				end
			end
		end
		if S.EspPickups then renderList(ESP.pickItems) end
		if S.EspObjective then renderList(ESP.objItems) end
		for i = n + 1, #ESP.pickDraws do
			if ESP.pickDraws[i] and ESP.pickVis[i] then ESP.pickVis[i] = false ESP.pickDraws[i].Visible = false end
		end
	end
	local ITEMS = {
		{ id = "headdot", key = "EspHeadDot", list = "ren", rate = 2, ensure = ensureDot, draw = function(cam, rr)
			local e = rr.e
			if not e.headDot then return end
			local hs, hon = cam:WorldToViewportPoint(rr.headPos)
			if hon then
				if not e._hdVis then e._hdVis = true e.headDot.Visible = true end
				local qx, qy = q5(hs.X), q5(hs.Y)
				if e._hdX ~= qx or e._hdY ~= qy then
					e._hdX, e._hdY = qx, qy
					e.headDot.Position = Vector2.new(qx, qy)
				end
				if not e._hdInit then
					e._hdInit = true
					e.headDot.Radius = 3
					e.headDot.Filled = true
					e.headDot.Transparency = 1
				end
				if e._hdCol ~= rr.col then e._hdCol = rr.col e.headDot.Color = rr.col end
			else
				if e._hdVis then e._hdVis = false e.headDot.Visible = false end
			end
		end },
		{ id = "tracer", key = "EspTracer", list = "ren", rate = 2, ensure = ensureTracer, draw = function(cam, rr)
			local e = rr.e
			if not e.tracer then return end
			if not e._trVis then e._trVis = true e.tracer.Visible = true end
			if not e._trInit then
				e._trInit = true
				e.tracer.Thickness = 1
				e.tracer.Transparency = 1
			end
			if e._trCol ~= rr.col then e._trCol = rr.col e.tracer.Color = rr.col end
			local from = tracerFrom(cam)
			if e._trFx ~= from.X or e._trFy ~= from.Y then
				e._trFx, e._trFy = from.X, from.Y
				e.tracer.From = from
			end
			local tx, ty = q5(rr.bot.X), q5(rr.bot.Y)
			if e._trTx ~= tx or e._trTy ~= ty then
				e._trTx, e._trTy = tx, ty
				e.tracer.To = Vector2.new(tx, ty)
			end
		end },
		{ id = "dir", key = "EspDir", list = "ren", rate = 2, ensure = ensureDir, draw = function(cam, rr)
			local e = rr.e
			if not e.dirLine then return end
			local drawn = false
			local src = rr.head or rr.hrp
			local lv = src and src.CFrame and src.CFrame.LookVector
			if lv then
				local hx, hz = lv.X, lv.Z
				local hm = math.sqrt(hx * hx + hz * hz)
				if hm > 0.05 then
					local tip = Vector3.new(rr.rootPos.X + hx / hm * 6, rr.rootPos.Y, rr.rootPos.Z + hz / hm * 6)
					local sa, oa = cam:WorldToViewportPoint(rr.rootPos)
					local sb, ob = cam:WorldToViewportPoint(tip)
					if oa and ob then
						if not e._dirVis then e._dirVis = true e.dirLine.Visible = true end
						if not e._dirInit then
							e._dirInit = true
							e.dirLine.Thickness = 2
							e.dirLine.Transparency = 1
						end
						if e._dirCol ~= rr.col then e._dirCol = rr.col e.dirLine.Color = rr.col end
						local x1, y1, x2, y2 = q5(sa.X), q5(sa.Y), q5(sb.X), q5(sb.Y)
						local g = e._dirG
						if not g then g = {} e._dirG = g end
						if g[1] ~= x1 or g[2] ~= y1 or g[3] ~= x2 or g[4] ~= y2 then
							g[1], g[2], g[3], g[4] = x1, y1, x2, y2
							e.dirLine.From = Vector2.new(x1, y1)
							e.dirLine.To = Vector2.new(x2, y2)
						end
						drawn = true
					end
				end
			end
			if not drawn and e._dirVis then e._dirVis = false e.dirLine.Visible = false end
		end },
		{ id = "arrow", key = "EspArrow", list = "off", ensure = ensureArrow, draw = function(cam, oo)
			local e = oo.e
			if not e.arrow then return end
			local rel = oo.hrp.Position - cam.CFrame.Position
			local right = cam.CFrame.RightVector
			local up = cam.CFrame.UpVector
			local dx = rel.X * right.X + rel.Y * right.Y + rel.Z * right.Z
			local dy = -(rel.X * up.X + rel.Y * up.Y + rel.Z * up.Z)
			if math.abs(dx) < 1e-4 and math.abs(dy) < 1e-4 then dx, dy = 0, 1 end
			local m = math.sqrt(dx * dx + dy * dy)
			dx, dy = dx / m, dy / m
			local vp = cam.ViewportSize
			local cx, cy = vp.X / 2, vp.Y / 2
			local margin = 30
			local tx = (vp.X / 2 - margin) / math.max(math.abs(dx), 1e-6)
			local ty = (vp.Y / 2 - margin) / math.max(math.abs(dy), 1e-6)
			local t = math.min(tx, ty)
			local px, py = cx + dx * t, cy + dy * t
			local ax, ay = q1(px + dx * 14), q1(py + dy * 14)
			local bx, by = q1(px - dx * 10 - dy * 7), q1(py - dy * 10 + dx * 7)
			local cx2, cy2 = q1(px - dx * 10 + dy * 7), q1(py - dy * 10 - dx * 7)
			local g = e._arG
			if not g then g = {} e._arG = g end
			if g[1] ~= ax or g[2] ~= ay then g[1], g[2] = ax, ay e.arrow.PointA = Vector2.new(ax, ay) end
			if g[3] ~= bx or g[4] ~= by then g[3], g[4] = bx, by e.arrow.PointB = Vector2.new(bx, by) end
			if g[5] ~= cx2 or g[6] ~= cy2 then g[5], g[6] = cx2, cy2 e.arrow.PointC = Vector2.new(cx2, cy2) end
			if not e._arInit then
				e._arInit = true
				e.arrow.Filled = true
				e.arrow.Transparency = 1
			end
			if e._arCol ~= oo.col then e._arCol = oo.col e.arrow.Color = oo.col end
			if not e._arVis then e._arVis = true e.arrow.Visible = true end
			e._arrowX, e._arrowY = px, py
			e._hidden = false
		end },
		{ id = "arrowdist", key = "EspArrowDist", list = "off", ensure = ensureArrowText, draw = function(cam, oo)
			local e = oo.e
			if not e.arrowText then return end
			if e.arrow and e._arrowX then
				if not e._adtVis then e._adtVis = true e.arrowText.Visible = true end
				local txt = tostring(math.floor(oo.dist)) .. "m"
				local sz = math.max(8, S.EspTextSize - 1)
				if e._adTxt ~= txt or e._adSz ~= sz then
					e._adTxt, e._adSz = txt, sz
					e.arrowText.Text = txt
					e.arrowText.Size = sz
					e.arrowText.Center = true
					e.arrowText.Outline = true
					e.arrowText.Color = COL.INFO
				end
				if e._adX ~= e._arrowX or e._adY ~= e._arrowY then
					e._adX, e._adY = e._arrowX, e._arrowY
					e.arrowText.Position = Vector2.new(e._arrowX, e._arrowY + 16)
				end
			else
				if e._adtVis then e._adtVis = false e.arrowText.Visible = false end
			end
		end },
		{ id = "skeleton", key = "EspSkeleton", list = "ren", rate = 2, ensure = ensureSkel, draw = function(cam, rr)
			local e = rr.e
			if not e.skel then return end
			if rr.dist > 150 then
				if e._skelDrawn and (ESP.stepN + (e._phase or 0)) % 3 ~= 0 then return end
				e._skelDrawn = true
			end
			if e._skCol ~= rr.col then
				e._skCol = rr.col
				for j = 1, #SKEL_PAIRS do
					local ln0 = e.skel[j]
					if ln0 then
						ln0.Thickness = 1
						ln0.Color = rr.col
						ln0.Transparency = 1
					end
				end
			end
			local parts2 = skelPartsOf(e, rr.char)
			if not e._skG then e._skG = {} end
			if not e._skV then e._skV = {} end
			for j = 1, #SKEL_PAIRS do
				local ln = e.skel[j]
				local pr = parts2[j]
				if ln then
					if pr and pr[1].Parent == rr.char and pr[2].Parent == rr.char then
						local sa, oa = cam:WorldToViewportPoint(pr[1].Position)
						local sb, ob = cam:WorldToViewportPoint(pr[2].Position)
						if oa and ob then
							if not e._skV[j] then e._skV[j] = true ln.Visible = true end
							local x1, y1, x2, y2 = q5(sa.X), q5(sa.Y), q5(sb.X), q5(sb.Y)
							local g = e._skG[j]
							if not g then g = {} e._skG[j] = g end
							if g[1] ~= x1 or g[2] ~= y1 or g[3] ~= x2 or g[4] ~= y2 then
								g[1], g[2], g[3], g[4] = x1, y1, x2, y2
								ln.From = Vector2.new(x1, y1)
								ln.To = Vector2.new(x2, y2)
							end
						else
							if e._skV[j] then e._skV[j] = false ln.Visible = false end
						end
					else
						if e._skV[j] then e._skV[j] = false ln.Visible = false end
						if pr then e._skelChar = nil end
					end
				end
			end
		end },
	}
	local function espItemOff(item, entry)
		local e = entry.e
		if item.id == "headdot" and e.headDot then e.headDot.Visible = false e._hdVis = false end
		if item.id == "tracer" and e.tracer then e.tracer.Visible = false e._trVis = false end
		if item.id == "dir" and e.dirLine then e.dirLine.Visible = false e._dirVis = false end
		if item.id == "arrow" and e.arrow then e.arrow.Visible = false e._arrowX = nil e._arVis = false end
		if item.id == "arrowdist" and e.arrowText then e.arrowText.Visible = false e._adtVis = false end
		if item.id == "skeleton" and e.skel then
			for _, ln in ipairs(e.skel) do if ln then ln.Visible = false end end
			if e._skV then for j in pairs(e._skV) do e._skV[j] = false end end
		end
	end
	local function warnHide()
		if ESP.warnText and ESP.warnShown then
			ESP.warnShown = false
			ESP.warnText.Visible = false
		end
	end
	local function espStep()
		ESP.frame += 1
		if not S.Esp then
			warnHide()
			if ESP.frame % 30 == 0 then
				for _, e in pairs(ESP.pool) do espHide(e) end
				for i, d in ipairs(ESP.pickDraws) do if d and ESP.pickVis[i] then ESP.pickVis[i] = false d.Visible = false end end
			end
			return
		end
		if ESP.frame % 2 == 0 then return end
		ESP.stepN += 1
		local textTick = (ESP.frame % 6 == 1)
		local cam = Workspace.CurrentCamera
		if not cam then return end
		CacheSys.refresh(false)
		if #CACHE.list > 0 then
			for _ = 1, 2 do
				ESP.visCursor = (ESP.visCursor % #CACHE.list) + 1
				local ce = CACHE.list[ESP.visCursor]
				if ce then ESP.visMap[ce.p] = Los.clear(cam.CFrame.Position, ce.char, ce.head or ce.hrp) end
			end
		end
		warnHide()
		if S.EspWarn then
			local _, _, myHrpW = Lib.myChar()
			if myHrpW then
				if type(Drawing) == "table" and not ESP.warnText then
					local okW, wt = pcall(function() return Drawing.new("Text") end)
					if okW then ESP.warnText = wt end
				end
				local myPos = myHrpW.Position
				local warn = false
				for _, ce in ipairs(CACHE.list) do
					local hd = ce.head
					if hd and ce.dist <= 150 then
						local lv = hd.CFrame.LookVector
						local tx, ty, tz = myPos.X - hd.Position.X, myPos.Y - hd.Position.Y, myPos.Z - hd.Position.Z
						local t = tx * lv.X + ty * lv.Y + tz * lv.Z
						if t > 0 then
							local qx, qy, qz = hd.Position.X + lv.X * t - myPos.X, hd.Position.Y + lv.Y * t - myPos.Y, hd.Position.Z + lv.Z * t - myPos.Z
							if qx * qx + qy * qy + qz * qz <= 9 then warn = true break end
						end
					end
				end
				if ESP.warnText and warn then
					if not ESP.warnInit then
						ESP.warnInit = true
						ESP.warnText.Text = "狙われてる！"
						ESP.warnText.Size = 16
						ESP.warnText.Center = true
						ESP.warnText.Outline = true
						ESP.warnText.Color = COL.FOV_RED
					end
					local vpXW = cam.ViewportSize.X
					if ESP.warnVpX ~= vpXW then
						ESP.warnVpX = vpXW
						ESP.warnText.Position = Vector2.new(vpXW / 2, 44)
					end
					if not ESP.warnShown then
						ESP.warnShown = true
						ESP.warnText.Visible = true
					end
				end
			end
		end
		ESP.renN = 0
		ESP.offN = 0
		local seen = seenScratch
		local nSeen = 0
		local camCF = cam.CFrame
		local camPos = camCF.Position
		local vpX, vpY = cam.ViewportSize.X, cam.ViewportSize.Y
		local visSig0 = (S.EspHp and 1 or 0) + (S.EspName and 2 or 0) + ((S.EspDist or S.EspWeapon or S.EspAgent) and 8 or 0) + S.EspTextSize * 32 + (S.EspBox and 256 or 0) + (S.EspHpColor and 512 or 0)
		local nE = #CACHE.list
		local nT = (S.EspTeam and CACHE.tlist) and #CACHE.tlist or 0
		for idx = 1, nE + nT do
			local ce = idx <= nE and CACHE.list[idx] or CACHE.tlist[idx - nE]
			local p, hum, hrp = ce.p, ce.hum, ce.hrp
			local isTeam = ce.team == true
			if ce.dist <= S.EspMaxDist then
				if not seen[p] then
					seen[p] = true
					nSeen += 1
					seenList[nSeen] = p
				end
				local e = ESP.pool[p]
				if not e and ESP.draw + espBaseCost() <= ESP_CAP then e = espCreate() ESP.pool[p] = e end
				if e then
				espSyncBox(e)
				local head = ce.head
				local hpPos = hrp.Position
				local headPos = head and head.Position or hpPos
				local visible0 = ESP.visMap[p]
				if visible0 == nil then visible0 = false end
				local effHp0, effMax0 = Lib.effHpOf(ce.char, hum)
				local pct0 = math.clamp(effHp0 / effMax0, 0, 1)
				local col0 = espColFor(isTeam, visible0, pct0)
				local memoHit = e._svOk and not e._hidden and e._mHp == hpPos and e._mHead == headPos and e._mCam == camCF and e._mVpX == vpX and e._mVpY == vpY and e._gpct == pct0 and e._gvis == visSig0 and e._gcol == col0
				local top, bot, onTop, onBot = nil, nil, false, false
				if memoHit then
					top, bot, onTop, onBot = e._svTop, e._svBot, true, true
				else
					local lv = camCF.LookVector
					local dx = hpPos.X - camPos.X
					local dy = hpPos.Y - camPos.Y
					local dz = hpPos.Z - camPos.Z
					local culled0 = (dx * lv.X + dy * lv.Y + dz * lv.Z) < 0
					if not culled0 then
						local topPos = head and (headPos + Vector3.new(0, 0.9, 0)) or (hpPos + Vector3.new(0, 3.4, 0))
						local botPos = hpPos - Vector3.new(0, 3.1, 0)
						top, onTop = cam:WorldToViewportPoint(topPos)
						bot, onBot = cam:WorldToViewportPoint(botPos)
					end
					if onTop and onBot and bot.Y > top.Y then
						e._svTop, e._svBot = top, bot
						e._mHp, e._mHead, e._mCam = hpPos, headPos, camCF
						e._mVpX, e._mVpY = vpX, vpY
						e._svOk = true
					else
						e._svOk = false
					end
				end
				local culled = not (onTop and onBot)
				local onScreenBox = (not culled) and onTop and onBot and bot.Y > top.Y
				if onScreenBox then
					local h = q5(bot.Y - top.Y)
					local w = h * 0.52
					local x = q5(top.X - w / 2)
					local y = q5(top.Y)
					local pct = pct0
					local col = col0
					local visSig = visSig0
					local geoSame = e._gx == x and e._gy == y and e._gw == w and e._gh == h and e._gcol == col and e._gpct == pct and e._gvis == visSig
					local visDirty = false
					if not geoSame then
						e._hidden = false
						e._renHidden = false
						e._gx, e._gy, e._gw, e._gh, e._gcol, e._gpct, e._gvis = x, y, w, h, col, pct, visSig
						local segs = cornerSegsInto(segBuf, x, y, w, h)
						local propsDirty = not e._boxInit or e._boxCol ~= col
						visDirty = not e._boxVis or propsDirty or e._gvisW ~= visSig
						for i = 1, 8 do
							local o, l = e.outlines[i], e.lines[i]
							local sg = segs[i]
							if o then
								if visDirty then o.Visible = true end
								if propsDirty then o.Thickness = COL.THICK + 2 o.Color = COL.BLACK o.Transparency = 0.9 end
								o.From = Vector2.new(sg[1], sg[2]) o.To = Vector2.new(sg[3], sg[4])
							end
							if l then
								if visDirty then l.Visible = true end
								if propsDirty then l.Thickness = COL.THICK l.Color = col l.Transparency = 1 end
								l.From = Vector2.new(sg[1], sg[2]) l.To = Vector2.new(sg[3], sg[4])
							end
						end
						if propsDirty then e._boxInit = true e._boxCol = col end
						if e.hpBg and S.EspHp then
							if not e._hpInit then
								e._hpInit = true
								e.hpBg.Filled = true e.hpBg.Color = COL.BLACK e.hpBg.Transparency = 0.85
								if e.hpFg then e.hpFg.Filled = true e.hpFg.Transparency = 1 end
							end
							e.hpBg.Position = Vector2.new(x - 7, y - 1) e.hpBg.Size = Vector2.new(4, h + 2)
						end
						if e.hpFg and S.EspHp then
							local fh = h * pct
							local hpc = hpColor(pct)
							if e._hpFgCol ~= hpc then e._hpFgCol = hpc e.hpFg.Color = hpc end
							e.hpFg.Position = Vector2.new(x - 6, y + (h - fh)) e.hpFg.Size = Vector2.new(2, math.max(1, fh))
						end
						if e.name and S.EspName then
							if e._nameSz ~= S.EspTextSize then
								e._nameSz = S.EspTextSize
								e.name.Size = S.EspTextSize e.name.Center = true e.name.Outline = true
								e.name.Color = COL.WHITE
							end
							e.name.Position = Vector2.new(x + w / 2, y - 18)
						end
						if e.info and (S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent) then
							if e._infoSz ~= S.EspTextSize then
								e._infoSz = S.EspTextSize
								e.info.Size = math.max(8, S.EspTextSize - 1) e.info.Center = true e.info.Outline = true
								e.info.Color = COL.INFO
							end
							e.info.Position = Vector2.new(x + w / 2, y + h + 3)
						end
					end
					if not geoSame and visDirty then
						if e.hpBg then e.hpBg.Visible = S.EspHp end
						if e.hpFg then e.hpFg.Visible = S.EspHp end
						if e.name then e.name.Visible = S.EspName end
						if e.info then e.info.Visible = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent end
						e._boxVis = true
						e._gvisW = visSig
					end
					if e.name then
						if S.EspName and textTick then
							local dn = p.DisplayName
							if e._nameTxt ~= dn then e._nameTxt = dn e.name.Text = dn end
						end
					end
					if e.info then
						local showInfo = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent
						if showInfo and textTick then
							local farSkip = ce.dist > 150 and e._infoBuilt and (ESP.stepN + (e._phase or 0)) % 3 ~= 0
							if not farSkip then
								local parts = infoParts
								for i = #parts, 1, -1 do parts[i] = nil end
								local lh = (not isTeam) and NetSys.lastHitFor(p) or nil
								if lh then parts[#parts + 1] = "-" .. tostring(math.floor(lh.dmg)) end
								if S.EspHp then parts[#parts + 1] = tostring(math.floor(effHp0)) end
								if S.EspDist then parts[#parts + 1] = tostring(math.floor(ce.dist)) .. "m" end
								if S.EspAgent and ce.dist <= 300 then
									local ag = p:GetAttribute("Agent")
									if type(ag) == "string" and ag ~= "" then parts[#parts + 1] = ag end
								end
								if S.EspWeapon and ce.dist <= 300 then
									local wname = Lib.weaponOf(ce.char)
									if wname then parts[#parts + 1] = wname end
								end
								local built = table.concat(parts, "  ")
								if e._infoTxt ~= built then
									e._infoTxt = built
									e.info.Text = built
								end
								e._infoBuilt = true
							end
						end
					end
					if e.arrow then e.arrow.Visible = false end
					if e.arrowText then e.arrowText.Visible = false end
					ESP.renN += 1
					local rr = ESP.ren[ESP.renN]
					if not rr then rr = {} ESP.ren[ESP.renN] = rr end
					rr.e, rr.col, rr.headPos, rr.bot, rr.char = e, col, headPos, bot, ce.char
					rr.team, rr.head, rr.hrp, rr.rootPos, rr.dist = isTeam, head, hrp, hpPos, ce.dist
				else
					espHideRen(e)
					ESP.offN += 1
					local oo = ESP.off[ESP.offN]
					if not oo then oo = {} ESP.off[ESP.offN] = oo end
					oo.e, oo.hrp, oo.col, oo.team, oo.dist = e, hrp, col0, isTeam, ce.dist
				end
				end
			end
		end
		for _, item in ipairs(ITEMS) do
			local on = S[item.key]
			local lst = item.list == "ren" and ESP.ren or ESP.off
			local n = item.list == "ren" and ESP.renN or ESP.offN
			if on then
				ESP.itemOff[item.id] = nil
				if not item.rate or (ESP.stepN % item.rate) == 0 then
					for i = 1, n do
						local entry = lst[i]
						item.ensure(entry.e)
						item.draw(cam, entry)
					end
				end
			elseif not ESP.itemOff[item.id] then
				ESP.itemOff[item.id] = true
				for i = 1, n do
					espItemOff(item, lst[i])
				end
			end
		end
		if S.EspPickups or S.EspObjective then
			if os.clock() >= ESP.scanAt then
				ESP.scanAt = os.clock() + 1
				if S.EspPickups then scanItems(folderCached("Pickups", "pickF"), ESP.pickItems) end
				if S.EspObjective then scanItems(folderCached("Objective", "objF"), ESP.objItems) end
			end
			drawPickups(cam)
		else
			for i, d in ipairs(ESP.pickDraws) do if d and ESP.pickVis[i] then ESP.pickVis[i] = false d.Visible = false end end
		end
		for p, e in pairs(ESP.pool) do
			if not seen[p] then espHide(e) end
		end
		for i = 1, nSeen do
			seen[seenList[i]] = nil
			seenList[i] = nil
		end
	end
	EspSys.step = espStep
	EspSys.hide = espHide
	EspSys.remove = espRemove
	EspSys.syncBox = espSyncBox
	EspSys.folderCached = folderCached
	EspSys.items = ITEMS
	S._espPool = ESP.pool
	S._warnText = function() return ESP.warnText end
	S._drawTotal = function() return ESP.draw end
	S._espSyncBox = espSyncBox
	S._hpGrad = hpGradColor
	S._pickItems = function() return ESP.pickItems end
	S._objItems = function() return ESP.objItems end
	S._pickDraws = function() return ESP.pickDraws end
	Core.cleanup(function()
		for p in pairs(ESP.pool) do espRemove(p) end
		for _, d in ipairs(ESP.pickDraws) do if d then pcall(function() d:Remove() end) end end
		ESP.pickDraws = {}
		ESP.pickVis = {}
		if ESP.warnText then pcall(function() ESP.warnText:Remove() end) ESP.warnText = nil end
		if S.CamFovOn then
			local c = Workspace.CurrentCamera
			if c then pcall(function() c.FieldOfView = 70 end) end
		end
	end)
end

local LightSys = {}
do
	local LM = Sys.lm
	local function lmApply()
		local wantGS = OPT.level >= 1
		local wantFB = S.Fullbright
		local wantFog = S.NoFog
		if not LM.orig then
			if not (wantGS or wantFB or wantFog) then return end
			local o = {}
			for _, pr in ipairs({ "GlobalShadows", "Brightness", "Ambient", "OutdoorAmbient", "FogEnd" }) do
				local ok, v = pcall(function() return Lighting[pr] end)
				if ok then o[pr] = v end
			end
			LM.orig = o
		end
		local o = LM.orig
		local function put(prop, active, activeVal)
			if active then
				pcall(function() Lighting[prop] = activeVal end)
			elseif o[prop] ~= nil then
				pcall(function() Lighting[prop] = o[prop] end)
			end
		end
		put("GlobalShadows", wantGS, false)
		put("Brightness", wantFB, 2)
		put("Ambient", wantFB, COL.WHITE)
		put("OutdoorAmbient", wantFB, COL.WHITE)
		put("FogEnd", wantFog, 1e6)
		if not (wantGS or wantFB or wantFog) then LM.orig = nil end
	end
	local function lmRestore()
		if not LM.orig then return end
		local o = LM.orig
		LM.orig = nil
		for _, pr in ipairs({ "GlobalShadows", "Brightness", "Ambient", "OutdoorAmbient", "FogEnd" }) do
			if o[pr] ~= nil then pcall(function() Lighting[pr] = o[pr] end) end
		end
	end
	LightSys.apply = lmApply
	LightSys.restore = lmRestore
	S._lmApply = lmApply
	S._lmOrig = function() return LM.orig end
	Core.cleanup(lmRestore)
end

local OptSys = {}
do
	local OPT_BUDGET_S = 0.0012
	local OPT_MAX_PER_FRAME = 400
	local OPT_MIN_PER_FRAME = 24
	local heldGunsF, mapFRef = nil, nil
	local function heldGunsFolder()
		local f = heldGunsF
		if f and f.Parent == Workspace then return f end
		local nf = Workspace:FindFirstChild("HeldGuns")
		heldGunsF = nf
		return nf
	end
	local function mapFolder()
		local f = mapFRef
		if f and f.Parent == Workspace then return f end
		local nf = Workspace:FindFirstChild("Map")
		mapFRef = nf
		return nf
	end
	local function optClaimWrite(cat, obj, prop, val)
		local o = OPT.orig[obj]
		if not o then o = {} OPT.orig[obj] = o end
		local fresh = o[prop] == nil
		local cur = nil
		if fresh then
			local ok, v = pcall(function() return obj[prop] end)
			if ok then o[prop] = v cur = v end
		end
		local m = OPT.mem[cat][obj]
		if not m then m = {} OPT.mem[cat][obj] = m end
		local c = OPT.claim[obj]
		if not c then c = {} OPT.claim[obj] = c end
		local held = c[prop] or 0
		if not m[prop] then
			m[prop] = true
			held += 1
			c[prop] = held
		end
		if held > 1 then return true end
		if fresh and cur ~= nil and cur == val then return true end
		pcall(function() obj[prop] = val end)
		return true
	end
	local function optReleaseCat(cat, obj)
		local m = OPT.mem[cat][obj]
		if not m then return 0 end
		OPT.mem[cat][obj] = nil
		local mism = 0
		local c = OPT.claim[obj]
		local o = OPT.orig[obj]
		for prop in pairs(m) do
			if c and c[prop] then
				c[prop] -= 1
				if c[prop] <= 0 then
					c[prop] = nil
					if o and o[prop] ~= nil then
						local okW = pcall(function() obj[prop] = o[prop] end)
						local ok, cur = pcall(function() return obj[prop] end)
						if ok and cur ~= o[prop] then
							mism += 1
						elseif not ok and not okW then
							OPT.restoreSkipped += 1
						end
						o[prop] = nil
					end
				end
			end
		end
		if o and not next(o) then OPT.orig[obj] = nil end
		if c and not next(c) then OPT.claim[obj] = nil end
		return mism
	end
	local function optReleaseAll(cat)
		local mism = 0
		local keys = {}
		for obj in pairs(OPT.mem[cat]) do keys[#keys + 1] = obj end
		for _, obj in ipairs(keys) do mism += optReleaseCat(cat, obj) end
		return mism
	end
	local camRef = nil
	local function optCamera()
		local c = camRef
		if c and c.Parent == Workspace then return c end
		local nc = Workspace.CurrentCamera
		camRef = nc
		return nc
	end
	local function optClassifyInner(inst)
		local sf = Los.smokeFolder()
		local hg = heldGunsFolder()
		local mf = mapFolder()
		local pf = EspSys.folderCached("Pickups", "pickF")
		local of = EspSys.folderCached("Objective", "objF")
		local cam = optCamera()
		local excl, inMap = false, false
		local cur = inst
		for _ = 1, 64 do
			if not cur then break end
			if cur == sf or cur == hg or (pf and cur == pf) or (of and cur == of) or (cam and cur == cam) then excl = true end
			if mf and cur == mf then inMap = true end
			if excl and inMap then break end
			if cur == Workspace then break end
			if not excl then
				local nm = cur.Name
				if type(nm) == "string" then
					local low = string.lower(nm)
					if string.find(low, "smoke", 1, true) or low == "heldguns" then excl = true end
				end
			end
			if not excl and cur:IsA("Model") then
				if cur:FindFirstChildOfClass("Humanoid") then excl = true end
			end
			cur = cur.Parent
		end
		return excl, inMap
	end
	local function optClassify(inst)
		local ok, excl, inMap = pcall(optClassifyInner, inst)
		if ok then return excl, inMap end
		return true, false
	end
	local function optApplyCoreInst(inst, excl)
		if excl then return false end
		local hit = false
		local okA = pcall(function() hit = inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") end)
		if okA and hit then return optClaimWrite(1, inst, "Enabled", false) end
		return false
	end
	local OPT_POSTFX = { BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, BlurEffect = true }
	local function optApplyExtInst(inst)
		local okN, cn = pcall(function() return inst.ClassName end)
		if okN and OPT_POSTFX[cn] then
			return optClaimWrite(2, inst, "Enabled", false)
		end
		local okAt, isAt = pcall(function() return inst:IsA("Atmosphere") end)
		if okAt and isAt then
			local w = optClaimWrite(2, inst, "Density", 0)
			optClaimWrite(2, inst, "Offset", 0)
			return w
		end
		return false
	end
	local function optStripLike(cat, inst)
		local wrote = false
		local okM, isMesh = pcall(function() return inst:IsA("MeshPart") end)
		if okM and isMesh then
			if optClaimWrite(cat, inst, "TextureID", "") then wrote = true end
			if cat ~= 4 then
				local okE, rf = pcall(function() return Enum.RenderFidelity.Performance end)
				if okE and rf ~= nil and optClaimWrite(cat, inst, "RenderFidelity", rf) then wrote = true end
			end
			local okE2, sm = pcall(function() return Enum.Material.SmoothPlastic end)
			if okE2 and sm ~= nil and optClaimWrite(cat, inst, "Material", sm) then wrote = true end
			if optClaimWrite(cat, inst, "CastShadow", false) then wrote = true end
			return wrote
		end
		local okB, isPart = pcall(function() return inst:IsA("BasePart") end)
		if okB and isPart then
			local okE2, sm = pcall(function() return Enum.Material.SmoothPlastic end)
			if okE2 and sm ~= nil and optClaimWrite(cat, inst, "Material", sm) then wrote = true end
			if optClaimWrite(cat, inst, "CastShadow", false) then wrote = true end
			return wrote
		end
		local okS, isSM = pcall(function() return inst:IsA("SpecialMesh") end)
		if okS and isSM then
			if optClaimWrite(cat, inst, "TextureId", "") then wrote = true end
			return wrote
		end
		local okC, cn = pcall(function() return inst.ClassName end)
		if okC and (cn == "Texture" or cn == "Decal") then
			if optClaimWrite(cat, inst, "Texture", "") then wrote = true end
			return wrote
		end
		if okC and cn == "SurfaceAppearance" then
			if optClaimWrite(cat, inst, "ColorMap", "") then wrote = true end
		end
		return wrote
	end
	local function optStripInst(inst, excl)
		if excl then return false end
		return optStripLike(3, inst)
	end
	local function flatScopeCls(inst, excl)
		if excl then return false end
		local okT, isTerr = pcall(function() return inst:IsA("Terrain") end)
		if okT and isTerr then return false end
		return true
	end
	local function optFlatInst(inst, excl)
		if not flatScopeCls(inst, excl) then return false end
		return optStripLike(4, inst)
	end
	local function optProcessInst(inst)
		local excl, inMap = optClassify(inst)
		if excl then
			optReleaseCat(1, inst)
			optReleaseCat(2, inst)
			optReleaseCat(3, inst)
			optReleaseCat(4, inst)
			return
		end
		if OPT.applied[1] then
			OPT.cov.seen[1] += 1
			if not OPT.mem[1][inst] and optApplyCoreInst(inst, excl) then OPT.cov.wrote[1] += 1 end
		else
			optReleaseCat(1, inst)
		end
		if OPT.applied[2] then
			OPT.cov.seen[2] += 1
			if not OPT.mem[2][inst] and optApplyExtInst(inst) then OPT.cov.wrote[2] += 1 end
		else
			optReleaseCat(2, inst)
		end
		if OPT.applied[3] and inMap then
			OPT.cov.seen[3] += 1
			if not OPT.mem[3][inst] and optStripInst(inst, excl) then OPT.cov.wrote[3] += 1 end
		else
			optReleaseCat(3, inst)
		end
		if OPT.applied[4] then
			OPT.cov.seen[4] += 1
			if not OPT.mem[4][inst] and optFlatInst(inst, excl) then OPT.cov.wrote[4] += 1 end
		else
			optReleaseCat(4, inst)
		end
	end
	local function optEnqueue(inst)
		if not inst then return end
		if OPT.pendSet[inst] then return end
		OPT.pendSet[inst] = true
		OPT.pend[#OPT.pend + 1] = inst
		OPT.cov.enq += 1
	end
	local optRelevant
	local function optEnqueueScan(list, filtered)
		if not list then return end
		OPT.bulk = true
		local cam = Workspace.CurrentCamera
		local cp = nil
		if cam then
			local okC, p = pcall(function() return cam.CFrame.Position end)
			if okC then cp = p end
		end
		local parts = nil
		for _, v in ipairs(list) do
			if filtered and not optRelevant(v) then
				-- skip: トリガー経由の投入では無関係なクラスをキューに入れない
			else
				local okB, isPart = pcall(function() return v:IsA("BasePart") end)
				if okB and isPart and cp then
					if not parts then parts = {} end
					local okP, pos = pcall(function() return v.Position end)
					local d = 0
					if okP and pos then
						local dx, dy, dz = pos.X - cp.X, pos.Y - cp.Y, pos.Z - cp.Z
						d = dx * dx + dy * dy + dz * dz
					end
					parts[#parts + 1] = { v = v, d = d }
				else
					optEnqueue(v)
				end
			end
		end
		if parts then
			table.sort(parts, function(a, b) return a.d < b.d end)
			for _, it in ipairs(parts) do optEnqueue(it.v) end
		end
	end
	local function optPending()
		return #OPT.pend - OPT.pendHead + 1
	end
	local function optScanWorkspace()
		local okD, des = pcall(function() return Workspace:GetDescendants() end)
		if okD then optEnqueueScan(des) end
	end
	local function optScanLighting()
		local okD, des = pcall(function() return Lighting:GetDescendants() end)
		if okD then optEnqueueScan(des) end
	end
	local function optScanCamera()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		local okD, des = pcall(function() return cam:GetDescendants() end)
		if okD then optEnqueueScan(des) end
	end
	local function optApplyTerrain()
		local okT, terr = pcall(function() return Workspace:FindFirstChildOfClass("Terrain") end)
		if not okT or not terr then return end
		if not OPT.terrOrig then
			OPT.terrOrig = { _inst = terr }
			for _, pr in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "Decoration" }) do
				local ok, v = pcall(function() return terr[pr] end)
				if ok then OPT.terrOrig[pr] = v end
			end
		end
		pcall(function() terr.WaterWaveSize = 0 end)
		pcall(function() terr.WaterWaveSpeed = 0 end)
		pcall(function() terr.WaterReflectance = 0 end)
		pcall(function() terr.Decoration = false end)
		local okR, rv = pcall(function() return terr.Decoration end)
		OPT.terrainDeco = (okR and rv == false) or false
	end
	local function optApplyQuality()
		local okS, rend = pcall(function() return settings().Rendering end)
		if not okS or not rend then return end
		local okR, cur = pcall(function() return rend.QualityLevel end)
		if not okR then return end
		if OPT.qualOrig == nil then OPT.qualOrig = cur end
		local target = "Level01"
		local okE, ev = pcall(function() return Enum.QualityLevel.Level01 end)
		if okE and ev ~= nil then target = ev end
		pcall(function() rend.QualityLevel = target end)
		local okR2, back = pcall(function() return rend.QualityLevel end)
		OPT.qualStuck = (okR2 and back == target) or false
	end
	local OPT_HOT_CLASS = { ParticleEmitter = true, Trail = true, Beam = true, Atmosphere = true, Decal = true, Texture = true, SurfaceAppearance = true, SpecialMesh = true, BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, BlurEffect = true }
	optRelevant = function(inst)
		local ok, r = pcall(function()
			if inst:IsA("BasePart") then return true end
			return OPT_HOT_CLASS[inst.ClassName] == true
		end)
		return ok and r == true
	end
	local function optArmDeep()
		if not OPT.connWs then
			local ok, c = pcall(function()
				return Workspace.DescendantAdded:Connect(function(inst)
					OPT.cov.cbA += 1
					if OPT.level > 0 and optRelevant(inst) then optEnqueue(inst) end
				end)
			end)
			if ok then OPT.connWs = c end
		end
		if not OPT.connLight then
			local ok, c = pcall(function()
				return Lighting.DescendantAdded:Connect(function(inst)
					OPT.cov.cbA += 1
					if OPT.level > 0 and optRelevant(inst) then optEnqueue(inst) end
				end)
			end)
			if ok then OPT.connLight = c end
		end
	end
	local function optDisarmDeep()
		if OPT.connWs then pcall(function() OPT.connWs:Disconnect() end) OPT.connWs = nil end
		if OPT.connLight then pcall(function() OPT.connLight:Disconnect() end) OPT.connLight = nil end
	end
	local function optSyncMapWatch()
		local mf = mapFolder()
		if mf == OPT.mapRef then return end
		if OPT.trigMap then pcall(function() OPT.trigMap:Disconnect() end) OPT.trigMap = nil end
		OPT.mapRef = mf
		if mf and OPT.level > 0 then
			local ok, c = pcall(function()
				return mf.DescendantAdded:Connect(function(inst)
					OPT.cov.cbM += 1
					if OPT.level > 0 and optRelevant(inst) then optEnqueue(inst) end
				end)
			end)
			if ok then OPT.trigMap = c end
		end
	end
	local function optOnTopChild(inst)
		if OPT.level <= 0 or not inst then return end
		local okN, nm = pcall(function() return inst.Name end)
		if okN and nm == "Map" then optSyncMapWatch() end
		if inst == LP.Character then return end
		local okH, hasHum = pcall(function() return inst:FindFirstChildOfClass("Humanoid") ~= nil end)
		if okH and hasHum then return end
		local list = { inst }
		local okD, des = pcall(function() return inst:GetDescendants() end)
		if okD and des then for _, d in ipairs(des) do list[#list + 1] = d end end
		optEnqueueScan(list, true)
	end
	local function optArmTriggers()
		if not OPT.trigWs then
			local ok, c = pcall(function()
				return Workspace.ChildAdded:Connect(function(inst)
					OPT.cov.cbC += 1
					guard(optOnTopChild, inst)
				end)
			end)
			if ok then OPT.trigWs = c end
		end
		if not OPT.trigLight then
			local ok, c = pcall(function()
				return Lighting.ChildAdded:Connect(function(inst)
					OPT.cov.cbC += 1
					if OPT.level > 0 and optRelevant(inst) then optEnqueue(inst) end
				end)
			end)
			if ok then OPT.trigLight = c end
		end
		optSyncMapWatch()
	end
	local function optDisarmAll()
		optDisarmDeep()
		if OPT.trigWs then pcall(function() OPT.trigWs:Disconnect() end) OPT.trigWs = nil end
		if OPT.trigLight then pcall(function() OPT.trigLight:Disconnect() end) OPT.trigLight = nil end
		if OPT.trigMap then pcall(function() OPT.trigMap:Disconnect() end) OPT.trigMap = nil end
		OPT.mapRef = nil
	end
	local function optRefresh()
		local want1 = OPT.level >= 1
		local want2 = OPT.level >= 2
		local want3 = OPT.level >= 3
		local want4 = OPT.level >= 4
		if not want1 and not want2 and not want3 and not want4 then
			optDisarmAll()
			OPT.pend = {}
			OPT.pendHead = 1
			OPT.pendSet = {}
			OPT.bulk = false
		end
		local scanned = false
		if want1 and not OPT.applied[1] then
			OPT.applied[1] = true
			scanned = true
			optScanWorkspace()
			optScanLighting()
		end
		if want2 and not OPT.applied[2] then
			OPT.applied[2] = true
			scanned = true
			optScanLighting()
			optScanCamera()
			optApplyTerrain()
		end
		if want3 and not OPT.applied[3] then
			OPT.applied[3] = true
			scanned = true
			optScanWorkspace()
			optApplyQuality()
		end
		if want4 and not OPT.applied[4] then
			OPT.applied[4] = true
			scanned = true
			optScanWorkspace()
		end
		if want1 or want2 or want3 or want4 then
			optArmTriggers()
			if scanned then optArmDeep() end
		end
		local restored = nil
		if not want4 and OPT.applied[4] then
			OPT.applied[4] = false
			restored = (restored or 0) + optReleaseAll(4)
		end
		if not want3 and OPT.applied[3] then
			OPT.applied[3] = false
			restored = (restored or 0) + optReleaseAll(3)
			if OPT.qualOrig ~= nil then
				if OPT.qualStuck then pcall(function() settings().Rendering.QualityLevel = OPT.qualOrig end) end
				OPT.qualOrig = nil
				OPT.qualStuck = false
			end
		end
		if not want2 and OPT.applied[2] then
			OPT.applied[2] = false
			restored = (restored or 0) + optReleaseAll(2)
			if OPT.terrOrig then
				local terr = OPT.terrOrig._inst
				if terr then
					for _, pr in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "Decoration" }) do
						if OPT.terrOrig[pr] ~= nil then pcall(function() terr[pr] = OPT.terrOrig[pr] end) end
					end
				end
				OPT.terrOrig = nil
			end
		end
		if not want1 and OPT.applied[1] then
			OPT.applied[1] = false
			restored = (restored or 0) + optReleaseAll(1)
		end
		if restored ~= nil then OPT.mismatch = restored end
		LightSys.apply()
	end
	local function optSetLevel(lv)
		lv = math.floor(tonumber(lv) or 0)
		if lv < 0 then lv = 0 elseif lv > 4 then lv = 4 end
		OPT.level = lv
		S.OptLevel = lv
		optRefresh()
	end
	local function optSlice()
		if OPT.pendHead > #OPT.pend then
			if #OPT.pend > 0 then
				OPT.pend = {}
				OPT.pendHead = 1
				OPT.pendSet = {}
				OPT.bulk = false
				optDisarmDeep()
			end
			return
		end
		local t0 = os.clock()
		local n = 0
		local floorN = OPT.bulk and OPT_MIN_PER_FRAME or 4
		while OPT.pendHead <= #OPT.pend do
			local inst = OPT.pend[OPT.pendHead]
			OPT.pend[OPT.pendHead] = nil
			OPT.pendHead += 1
			if inst then
				OPT.pendSet[inst] = nil
				guard(optProcessInst, inst)
				OPT.cov.done += 1
			end
			n += 1
			if n >= OPT_MAX_PER_FRAME then break end
			if n >= floorN and n % 4 == 0 and os.clock() - t0 >= OPT_BUDGET_S then break end
		end
		if OPT.pendHead > #OPT.pend then
			OPT.pend = {}
			OPT.pendHead = 1
			OPT.pendSet = {}
			OPT.bulk = false
			optDisarmDeep()
		elseif OPT.pendHead > 512 then
			local last = #OPT.pend
			table.move(OPT.pend, OPT.pendHead, last, 1)
			for i = last - OPT.pendHead + 2, last do OPT.pend[i] = nil end
			OPT.pendHead = 1
		end
	end
	OptSys.setLevel = optSetLevel
	OptSys.slice = optSlice
	OptSys.classify = optClassify
	if LP and LP.CharacterAdded then
		local respawnConn = nil
		local okRC = pcall(function()
			respawnConn = LP.CharacterAdded:Connect(function()
				if OPT.level > 0 then
					optScanWorkspace()
					optScanLighting()
					optArmDeep()
				end
			end)
		end)
		if okRC and respawnConn then Core.connObj(respawnConn) end
	end
	S._optSet = function(on) optSetLevel(on and 1 or 0) end
	S._optSetExtreme = function(on) optSetLevel(on and 3 or 0) end
	S._optSetLevel = optSetLevel
	S._optLevel = function() return OPT.level end
	S._optMismatch = function() return OPT.mismatch or 0 end
	S._optQualityStuck = function() return OPT.qualStuck end
	S._optState = function() return OPT end
	S._optCoverage = function()
		return {
			pending = optPending(),
			enq = OPT.cov.enq,
			done = OPT.cov.done,
			cbA = OPT.cov.cbA,
			cbC = OPT.cov.cbC,
			cbM = OPT.cov.cbM,
			seen = OPT.cov.seen,
			wrote = OPT.cov.wrote,
			skipped = OPT.restoreSkipped,
		}
	end
	S._optSettled = function() return optPending() == 0 end
	S._flatScope = function(inst) local e = optClassify(inst) return flatScopeCls(inst, e) end
	S._optFlatInst = function(inst) local e = optClassify(inst) return optFlatInst(inst, e) end
	Core.cleanup(function() optSetLevel(0) end)
end

local MoveSys = {}
do
	local function playerGui()
		local ok, pg = pcall(function() return LP:FindFirstChildOfClass("PlayerGui") end)
		if ok then return pg end
		return nil
	end
	MoveSys.playerGui = playerGui
	local function makeHoldGui(name, buttons)
		local pg = playerGui()
		if not pg then return nil end
		local gui = Instance.new("ScreenGui")
		gui.Name = name .. tostring(math.random(10000, 99999))
		gui.ResetOnSpawn = false
		for _, bd in ipairs(buttons) do
			local b = Instance.new("TextButton")
			b.Text = bd.text
			b.Size = UDim2.new(0, 64, 0, 64)
			b.Position = bd.pos
			b.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
			b.BackgroundTransparency = 0.35
			b.TextColor3 = Color3.fromRGB(255, 255, 255)
			b.TextSize = 15
			b.Parent = gui
			b.InputBegan:Connect(function(inp)
				local t = inp and inp.UserInputType
				if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then bd.set(true) end
			end)
			b.InputEnded:Connect(function(inp)
				local t = inp and inp.UserInputType
				if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then bd.set(false) end
			end)
		end
		gui.Parent = pg
		return gui
	end
	local function destroyGui(g)
		if g then pcall(function() g:Destroy() end) end
	end
	local function syncHoldBtn()
		if MOV.holdGui and MOV.holdGui.Parent == nil then
			MOV.holdGui = nil
			MOV.aimHeld = false
		end
		local want = S.AimMode == "ボタンを押してる間"
		if want and not MOV.holdGui then
			MOV.holdGui = makeHoldGui("fh", {
				{ text = "エイム", pos = UDim2.new(1, -84, 1, -160), set = function(v) MOV.aimHeld = v end },
			})
		elseif not want and MOV.holdGui then
			destroyGui(MOV.holdGui)
			MOV.holdGui = nil
			MOV.aimHeld = false
		end
	end
	local function syncFlyBtns()
		if MOV.flyGui and MOV.flyGui.Parent == nil then
			MOV.flyGui = nil
			MOV.up = false
			MOV.down = false
		end
		if S.Fly and not MOV.flyGui then
			MOV.flyGui = makeHoldGui("ff", {
				{ text = "↑", pos = UDim2.new(1, -84, 1, -248), set = function(v) MOV.up = v end },
				{ text = "↓", pos = UDim2.new(1, -160, 1, -248), set = function(v) MOV.down = v end },
			})
		elseif not S.Fly and MOV.flyGui then
			destroyGui(MOV.flyGui)
			MOV.flyGui = nil
			MOV.up = false
			MOV.down = false
		end
	end
	local function destroyFly()
		for _, k in ipairs({ "flyLv", "flyAo", "flyAtt" }) do
			if MOV[k] then pcall(function() MOV[k]:Destroy() end) MOV[k] = nil end
		end
		MOV.flyHrp = nil
		MOV.flyVx, MOV.flyVy, MOV.flyVz, MOV.flySpd = nil, nil, nil, nil
	end
	local function ensureFly(hrp)
		if MOV.flyLv and MOV.flyHrp == hrp and MOV.flyLv.Parent ~= nil then return true end
		destroyFly()
		local ok = pcall(function()
			local att = Instance.new("Attachment")
			att.Name = "fa"
			att.Parent = hrp
			local lv = Instance.new("LinearVelocity")
			lv.Name = "fv"
			lv.Attachment0 = att
			lv.MaxForce = 1e6
			lv.VectorVelocity = Vector3.new(0, 0, 0)
			pcall(function() lv.RelativeTo = Enum.AttachmentRelativeTo.World end)
			lv.Parent = hrp
			local ao = Instance.new("AlignOrientation")
			ao.Name = "fo"
			ao.Attachment0 = att
			ao.MaxTorque = 1e6
			ao.Responsiveness = 200
			pcall(function() ao.Mode = Enum.OrientationAlignmentMode.OneAttachment end)
			ao.CFrame = hrp.CFrame
			ao.Parent = hrp
			MOV.flyAtt, MOV.flyLv, MOV.flyAo = att, lv, ao
			MOV.flyHrp = hrp
		end)
		return ok and MOV.flyLv ~= nil
	end
	local function noclipRestore()
		for part, v in pairs(MOV.noclipOrig) do
			pcall(function() part.CanCollide = v end)
		end
		MOV.noclipOrig = {}
		MOV.noclipOn = false
		MOV.ncParts = nil
		MOV.ncChar = nil
		MOV.ncAge = nil
	end
	local function moveStep()
		if S.Fly then
			local _, hum, hrp = Lib.myChar()
			local cam = Workspace.CurrentCamera
			if hrp and hum and cam then
				if ensureFly(hrp) then
					local md = hum.MoveDirection
					local vert = (MOV.up and 1 or 0) - (MOV.down and 1 or 0)
					if MOV.flyVx ~= md.X or MOV.flyVy ~= vert or MOV.flyVz ~= md.Z or MOV.flySpd ~= S.FlySpeed then
						MOV.flyVx, MOV.flyVy, MOV.flyVz, MOV.flySpd = md.X, vert, md.Z, S.FlySpeed
						local vel = Vector3.new(md.X * S.FlySpeed, vert * S.FlySpeed, md.Z * S.FlySpeed)
						pcall(function() MOV.flyLv.VectorVelocity = vel end)
					end
					local lv = cam.CFrame.LookVector
					local hm = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
					if hm > 0.05 then
						local flat = Vector3.new(lv.X / hm, 0, lv.Z / hm)
						pcall(function() MOV.flyAo.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat) end)
					end
				end
			else
				destroyFly()
			end
		else
			if MOV.flyLv then destroyFly() end
		end
		syncFlyBtns()
		if S.NoClip then
			local char = LP.Character
			if char then
				MOV.noclipOn = true
				MOV.ncAge = (MOV.ncAge or 0) + 1
				if MOV.ncChar ~= char or not MOV.ncParts or MOV.ncAge > 45 then
					MOV.ncChar = char
					MOV.ncAge = 0
					local parts = {}
					for _, part in ipairs(char:GetDescendants()) do
						local okB, isPart = pcall(function() return part:IsA("BasePart") end)
						if okB and isPart then parts[#parts + 1] = part end
					end
					MOV.ncParts = parts
				end
				for _, part in ipairs(MOV.ncParts) do
					if MOV.noclipOrig[part] == nil then
						local okC, cc = pcall(function() return part.CanCollide end)
						if okC then
							MOV.noclipOrig[part] = cc
							if cc then pcall(function() part.CanCollide = false end) end
						end
					else
						local okC, cc = pcall(function() return part.CanCollide end)
						if okC and cc then pcall(function() part.CanCollide = false end) end
					end
				end
			end
		elseif MOV.noclipOn then
			noclipRestore()
		end
		if S.Bhop and not S.Fly then
			local _, hum = Lib.myChar()
			if hum then
				local okM, md = pcall(function() return hum.MoveDirection end)
				if okM and md and md.Magnitude > 0.1 then
					local okF, fm = pcall(function() return hum.FloorMaterial end)
					if okF and fm ~= Enum.Material.Air then
						pcall(function() hum.Jump = true end)
					end
				end
			end
		end
	end
	local function afkTick(now)
		if not S.AntiAfk then return end
		if now - MOV.lastAfk < 240 then return end
		MOV.lastAfk = now
		local ok, vu = pcall(function() return game:GetService("VirtualUser") end)
		if not ok or not vu then return end
		local cam = Workspace.CurrentCamera
		local cf = cam and cam.CFrame or CFrame.new()
		pcall(function() vu:Button2Down(Vector2.new(0, 0), cf) end)
		pcall(function() vu:Button2Up(Vector2.new(0, 0), cf) end)
		MOV.afkCount += 1
	end
	MoveSys.step = moveStep
	MoveSys.destroyFly = destroyFly
	MoveSys.syncHoldBtn = syncHoldBtn
	MoveSys.syncFlyBtns = syncFlyBtns
	MoveSys.noclipRestore = noclipRestore
	MoveSys.afkTick = afkTick
	S._holdGui = function() return MOV.holdGui end
	S._flyGui = function() return MOV.flyGui end
	S._aimHeld = function() return MOV.aimHeld end
	S._flyObjs = function() return MOV.flyAtt, MOV.flyLv, MOV.flyAo end
	S._moveState = function() return MOV end
	S._afkTick = afkTick
	S._afkCount = function() return MOV.afkCount end
	if UIS and UIS.JumpRequest then
		conn(UIS.JumpRequest, function()
			guard(function()
				if not S.Running then return end
				if S.InfJump and not S.Fly then
					local _, hum = Lib.myChar()
					if hum then pcall(function() hum.Jump = true end) end
				end
			end)
		end)
	end
	Core.cleanup(function()
		destroyFly()
		noclipRestore()
		destroyGui(MOV.holdGui) MOV.holdGui = nil
		destroyGui(MOV.flyGui) MOV.flyGui = nil
		MOV.aimHeld = false MOV.up = false MOV.down = false
	end)
end

local CfgSys = {}
do
	local function notify(msg)
		if OSAGE then pcall(function() OSAGE:Notify(msg) end) end
	end
	local saveConfig, loadConfig, loadAndSync, applyLoadedSideEffects
	local DEFS = {
		{ flag = "fc_aimbot", key = "Aimbot", kind = "toggle", tab = "戦闘", section = "エイムボット", label = "エイムボット", def = false, desc = "カメラが自動で敵を狙い続ける" },
		{ flag = "fc_aim_mode", key = "AimMode", kind = "dropdown", tab = "戦闘", section = "エイムボット", label = "有効条件", def = "常時", options = { "常時", "ボタンを押してる間" }, desc = "ボタンを押してる間は、画面に出るボタンを押している時だけエイムする", onSet = function() MoveSys.syncHoldBtn() end },
		{ flag = "fc_aim_smooth", key = "AimSmooth", kind = "slider", tab = "戦闘", section = "エイムボット", label = "エイムの速さ", def = 70, min = 3, max = 100, suffix = " %", desc = "大きいほどカメラが速く敵に吸着する" },
		{ flag = "fc_aim_fov", key = "AimFov", kind = "slider", tab = "戦闘", section = "エイムボット", label = "エイム範囲", def = 170, min = 40, max = 500, suffix = " px", desc = "画面の真ん中からこの範囲にいる敵だけを狙う" },
		{ flag = "fc_aim_part", key = "AimPart", kind = "dropdown", tab = "戦闘", section = "エイムボット", label = "狙う部位", def = "胸", options = { "頭", "胸", "中心" } },
		{ flag = "fc_aim_priority", key = "AimPriority", kind = "dropdown", tab = "戦闘", section = "エイムボット", label = "狙う優先", def = "照準に近い", options = { "照準に近い", "距離が近い", "体力が低い" }, desc = "複数の敵がいる時にどれを先に狙うか" },
		{ flag = "fc_aim_pred", key = "AimPred", kind = "slider", tab = "戦闘", section = "エイムボット", label = "移動予測", def = 10, min = 0, max = 20, desc = "10が標準（敵の表示遅れ+通信遅れ分だけ先を狙う）。走ってる敵に当たらない時は上げる、外す時は下げる" },
		{ flag = "fc_trigger", key = "Trigger", kind = "toggle", tab = "戦闘", section = "トリガーボット", label = "トリガーボット", def = false, desc = "照準が合った瞬間に自動で撃つ。ゲームのオートファイアが入ってる時はそっちが撃つ" },
		{ flag = "fc_trig_fov", key = "TrigFov", kind = "slider", tab = "戦闘", section = "トリガーボット", label = "トリガー範囲", def = 60, min = 10, max = 300, suffix = " px", desc = "照準の真ん中からこの範囲に敵が入ったら撃つ" },
		{ flag = "fc_trig_delay", key = "TriggerDelay", kind = "slider", tab = "戦闘", section = "トリガーボット", label = "トリガーの遅れ", def = 30, min = 0, max = 300, suffix = " ms", desc = "照準が合ってから撃つまでの待ち時間" },
		{ flag = "fc_trig_interval", key = "TrigInterval", kind = "slider", tab = "戦闘", section = "トリガーボット", label = "発射の間隔", def = 0, min = 0, max = 300, suffix = " ms", desc = "撃ってから次に撃つまでの最小の間隔。0は制限なし" },
		{ flag = "fc_knife", key = "Knife", kind = "toggle", tab = "戦闘", section = "キルオーラ", label = "キルオーラ", def = false, desc = "ナイフを持ってる時、近くの敵を自動で斬る" },
		{ flag = "fc_knife_range", key = "KnifeRange", kind = "slider", tab = "戦闘", section = "キルオーラ", label = "オーラ範囲", def = 14, min = 6, max = 25, suffix = " studs", desc = "この距離に敵が入ったら斬る" },
		{ flag = "fc_knife_dir", key = "KnifeFront", kind = "toggle", tab = "戦闘", section = "キルオーラ", label = "正面チェック", def = false, desc = "敵が自分の正面120°にいる時だけ斬る" },
		{ flag = "fc_wallcheck", key = "WallCheck", kind = "toggle", tab = "戦闘", section = "チェック", label = "壁チェック", def = true, desc = "切ると壁越しでも狙って撃つ。スモークは壁として数えない" },
		{ flag = "fc_teamcheck", key = "TeamCheck", kind = "toggle", tab = "戦闘", section = "チェック", label = "チームチェック", def = true, desc = "切ると味方も狙う" },
		{ flag = "fc_spawncheck", key = "SpawnCheck", kind = "toggle", tab = "戦闘", section = "チェック", label = "スポーン保護チェック", def = true, desc = "切るとスポーン直後の無敵時間中の敵も狙う" },
		{ flag = "fc_fly", key = "Fly", kind = "toggle", tab = "移動", section = "移動", label = "フライ", def = false, desc = "空を飛ぶ。画面の↑↓ボタンで上下", onSet = function(v) if not v then MoveSys.destroyFly() end MoveSys.syncFlyBtns() end },
		{ flag = "fc_fly_speed", key = "FlySpeed", kind = "slider", tab = "移動", section = "移動", label = "フライの速さ", def = 50, min = 20, max = 110, desc = "フライの移動速度" },
		{ flag = "fc_noclip", key = "NoClip", kind = "toggle", tab = "移動", section = "移動", label = "ノークリップ", def = false, desc = "壁をすり抜ける", onSet = function(v) if not v then MoveSys.noclipRestore() end end },
		{ flag = "fc_infjump", key = "InfJump", kind = "toggle", tab = "移動", section = "移動", label = "無限ジャンプ", def = false, desc = "ジャンプボタンを押すたびに空中でもジャンプできる" },
		{ flag = "fc_bhop", key = "Bhop", kind = "toggle", tab = "移動", section = "移動", label = "バニーホップ", def = false, desc = "移動中に着地した瞬間またジャンプする" },
		{ flag = "fc_esp", key = "Esp", kind = "toggle", tab = "ESP", label = "ESP", def = false, desc = "敵の場所に枠を出す。壁の裏の敵は赤、見えてる敵は緑", onSet = function(v) if not v then for _, e in pairs(ESP.pool) do EspSys.hide(e) end end end },
		{ flag = "fc_esp_box", key = "EspBox", kind = "toggle", tab = "ESP", section = "基本", label = "ボックス", def = true, desc = "敵を囲むコーナー枠" },
		{ flag = "fc_esp_name", key = "EspName", kind = "toggle", tab = "ESP", section = "基本", label = "名前", def = true },
		{ flag = "fc_esp_hp", key = "EspHp", kind = "toggle", tab = "ESP", section = "基本", label = "体力", def = true, desc = "体力のバーと数字を出す。シールド分も入れた数字" },
		{ flag = "fc_esp_dist", key = "EspDist", kind = "toggle", tab = "ESP", section = "基本", label = "距離", def = true },
		{ flag = "fc_esp_weapon", key = "EspWeapon", kind = "toggle", tab = "ESP", section = "基本", label = "武器名", def = true },
		{ flag = "fc_esp_skeleton", key = "EspSkeleton", kind = "toggle", tab = "ESP", section = "追加表示", label = "スケルトン", def = false, desc = "敵の骨格を線で出す" },
		{ flag = "fc_esp_tracer", key = "EspTracer", kind = "toggle", tab = "ESP", section = "追加表示", label = "トレーサー", def = false, desc = "画面の下から敵まで線を引く" },
		{ flag = "fc_esp_headdot", key = "EspHeadDot", kind = "toggle", tab = "ESP", section = "追加表示", label = "頭ドット", def = false, desc = "敵の頭に点を出す" },
		{ flag = "fc_esp_arrow", key = "EspArrow", kind = "toggle", tab = "ESP", section = "追加表示", label = "画面外矢印", def = false, desc = "画面の外にいる敵の方向を矢印で出す" },
		{ flag = "fc_esp_arrow_dist", key = "EspArrowDist", kind = "toggle", tab = "ESP", section = "追加表示", label = "矢印に距離", def = false, desc = "画面外矢印のそばに距離も出す" },
		{ flag = "fc_esp_dir", key = "EspDir", kind = "toggle", tab = "ESP", section = "追加表示", label = "敵の向き", def = false, desc = "敵が向いている方向を短い線で出す" },
		{ flag = "fc_esp_warn", key = "EspWarn", kind = "toggle", tab = "ESP", section = "追加表示", label = "狙われ警告", def = false, desc = "敵に狙われていたら画面の上に警告を出す" },
		{ flag = "fc_esp_agent", key = "EspAgent", kind = "toggle", tab = "ESP", section = "追加表示", label = "エージェント名", def = false, desc = "敵のエージェント名も出す" },
		{ flag = "fc_esp_team", key = "EspTeam", kind = "toggle", tab = "ESP", section = "追加表示", label = "味方表示", def = false, desc = "味方も薄い青で表示する", onSet = function() CACHE.dirty = true end },
		{ flag = "fc_esp_hpcol", key = "EspHpColor", kind = "toggle", tab = "ESP", section = "追加表示", label = "体力で色変化", def = false, desc = "敵の枠の色が体力の割合で緑から赤に変わる" },
		{ flag = "fc_esp_pickups", key = "EspPickups", kind = "toggle", tab = "ESP", section = "追加表示", label = "落ちてる武器", def = false, desc = "落ちている武器やアイテムの場所と名前を出す" },
		{ flag = "fc_esp_objective", key = "EspObjective", kind = "toggle", tab = "ESP", section = "追加表示", label = "目標物", def = false, desc = "目標物の場所と名前を出す" },
		{ flag = "fc_esp_maxdist", key = "EspMaxDist", kind = "slider", tab = "ESP", section = "追加表示", label = "表示の距離", def = 900, min = 100, max = 2000, suffix = " studs", desc = "この距離までの敵を表示する" },
		{ flag = "fc_esp_textsize", key = "EspTextSize", kind = "slider", tab = "ESP", section = "追加表示", label = "文字の大きさ", def = 13, min = 10, max = 20, int = true },
		{ flag = "fc_camfov_on", key = "CamFovOn", kind = "toggle", tab = "設定", section = "表示", label = "視野角を広げる", def = false, desc = "見える範囲を広げて敵を見つけやすくする", onSet = function(v) if not v then local c = Workspace.CurrentCamera if c then pcall(function() c.FieldOfView = 70 end) end end end },
		{ flag = "fc_camfov", key = "CamFov", kind = "slider", tab = "設定", section = "表示", label = "視野角", def = 100, min = 70, max = 120 },
		{ flag = "fc_cross", key = "Cross", kind = "toggle", tab = "設定", section = "表示", label = "クロスヘア", def = false, desc = "画面の真ん中に照準を出す" },
		{ flag = "fc_cross_shape", key = "CrossShape", kind = "dropdown", tab = "設定", section = "表示", label = "クロスヘアの形", def = "十字", options = { "十字", "点", "円" } },
		{ flag = "fc_cross_size", key = "CrossSize", kind = "slider", tab = "設定", section = "表示", label = "クロスヘアの大きさ", def = 11, min = 4, max = 20 },
		{ flag = "fc_fov_thick", key = "FovThick", kind = "slider", tab = "設定", section = "表示", label = "FOV円の太さ", def = 1, min = 1, max = 3, int = true },
		{ flag = "fc_status", key = "Status", kind = "toggle", tab = "設定", section = "表示", label = "ステータス表示", def = false, desc = "FPSとPingを左上に出す" },
		{ flag = "fc_fullbright", key = "Fullbright", kind = "toggle", tab = "設定", section = "表示", label = "フルブライト", def = false, desc = "画面全体を明るくして暗い場所でも敵を見やすくする", onSet = function() LightSys.apply() end },
		{ flag = "fc_nofog", key = "NoFog", kind = "toggle", tab = "設定", section = "表示", label = "霧を消す", def = false, desc = "霧を消して遠くまで見えるようにする", onSet = function() LightSys.apply() end },
		{ flag = "fc_opt_level", key = "OptLevel", kind = "slider", tab = "設定", section = "軽量化", label = "軽量化", def = 0, min = 0, max = 4, int = true, desc = "0=切、1=軽い、2=強い、3=限界、4=フラット。スモークと敵の見た目は守る。切ると元に戻る", onSet = function(v) OptSys.setLevel(v) end },
		{ flag = "fc_antiafk", key = "AntiAfk", kind = "toggle", tab = "設定", section = "その他", label = "放置防止", def = false, desc = "放置で落とされないように定期的に入力を送る" },
		{ kind = "button", tab = "設定", section = "その他", label = "設定を保存", action = function()
			if saveConfig() then notify("保存した") else notify("保存できない環境") end
		end },
		{ kind = "button", tab = "設定", section = "その他", label = "設定を読み込む", action = function()
			if loadAndSync() then notify("読み込んだ") else notify("設定ファイルが無い") end
		end },
		{ kind = "button", tab = "設定", section = "その他", label = "全部OFF", action = function()
			for _, d in ipairs(DEFS) do
				if d.kind == "toggle" and d.flag then
					local el = UI.elemByFlag[d.flag]
					if el then pcall(function() el:Set(false) end) end
				end
			end
			local oe = UI.elemByFlag["fc_opt_level"]
			if oe then pcall(function() oe:Set(0) end) end
			S.Locked = nil
			notify("全部OFFにした")
		end },
		{ kind = "button", tab = "設定", section = "その他", label = "サーバーに入り直す", action = function()
			pcall(function() TeleportService:Teleport(PLACE_ID, LP) end)
		end },
		{ kind = "button", tab = "設定", section = "その他", label = "終了する", double = true, action = function()
			S.Unload()
		end },
	}
	local defByKey = {}
	local defByFlag = {}
	for _, d in ipairs(DEFS) do
		if d.key then
			defByKey[d.key] = d
			S[d.key] = d.def
		end
		if d.flag then defByFlag[d.flag] = d end
	end
	local function validValue(d, v)
		if type(v) ~= type(d.def) then return nil end
		if d.kind == "slider" then
			v = math.clamp(v, d.min, d.max)
			if d.int then v = math.floor(v) end
			return v
		elseif d.kind == "dropdown" then
			for _, o in ipairs(d.options) do if o == v then return v end end
			return nil
		end
		return v
	end
	local function setSetting(key, v)
		local d = defByKey[key]
		if not d then S[key] = v return end
		local nv = validValue(d, v)
		if nv == nil then return end
		S[key] = nv
		if d.onSet then pcall(d.onSet, nv) end
	end
	local CFG_FILE = "fearless_config.json"
	saveConfig = function()
		if type(writefile) ~= "function" then return false end
		local data = {}
		for _, d in ipairs(DEFS) do
			if d.key then data[d.key] = S[d.key] end
		end
		local ok, json = pcall(function() return game:GetService("HttpService"):JSONEncode(data) end)
		if not ok or not json then return false end
		local ok2 = pcall(function() writefile(CFG_FILE, json) end)
		return ok2
	end
	loadConfig = function()
		if type(readfile) ~= "function" or type(isfile) ~= "function" then return false end
		local ok, exists = pcall(function() return isfile(CFG_FILE) end)
		if not ok or not exists then return false end
		local ok2, data = pcall(function()
			return game:GetService("HttpService"):JSONDecode(readfile(CFG_FILE))
		end)
		if not ok2 or type(data) ~= "table" then return false end
		for _, d in ipairs(DEFS) do
			if d.key then
				local v = data[d.key]
				if v ~= nil then
					local nv = validValue(d, v)
					if nv ~= nil then S[d.key] = nv end
				end
			end
		end
		if data.OptLevel == nil then
			if data.OptExtreme == true then S.OptLevel = 3
			elseif data.Opt == true then S.OptLevel = 1 end
		end
		if applyLoadedSideEffects then applyLoadedSideEffects() end
		return true
	end
	applyLoadedSideEffects = function()
		for _, d in ipairs(DEFS) do
			if d.key and d.onSet then pcall(d.onSet, S[d.key]) end
		end
	end
	local function syncConfigUI()
		for _, d in ipairs(DEFS) do
			if d.flag and d.key then
				local obj = UI.elemByFlag[d.flag]
				local v = S[d.key]
				if obj and v ~= nil then
					pcall(function() obj:Set(v, true) end)
				end
			end
		end
	end
	loadAndSync = function()
		if not loadConfig() then return false end
		syncConfigUI()
		return true
	end
	CfgSys.defs = DEFS
	CfgSys.setSetting = setSetting
	CfgSys.validValue = validValue
	CfgSys.save = saveConfig
	CfgSys.load = loadConfig
	CfgSys.loadAndSync = loadAndSync
	CfgSys.notify = notify
	S._defs = DEFS
	S._setSetting = setSetting
	S._saveConfig = saveConfig
	S._loadConfig = loadConfig
end

local UiSys = {}
do
	local fovCircle = nil
	local function ensureFov()
		if type(Drawing) ~= "table" then return end
		if not fovCircle then
			local ok, c = pcall(function() return Drawing.new("Circle") end)
			if ok then fovCircle = c end
		end
	end
	local crossLines = {}
	local crossDot = nil
	local crossCirc = nil
	local crossTried = false
	local function ensureCross()
		if type(Drawing) ~= "table" then return end
		if not crossTried then
			crossTried = true
			for i = 1, 4 do
				local ok, l = pcall(function() return Drawing.new("Line") end)
				if ok then crossLines[i] = l end
			end
		end
		if not crossDot then
			local ok, c = pcall(function() return Drawing.new("Circle") end)
			if ok then crossDot = c end
		end
		if not crossCirc then
			local ok, c = pcall(function() return Drawing.new("Circle") end)
			if ok then crossCirc = c end
		end
	end
	local statusText = nil
	local wmText = nil
	local wmInit = false
	local wmVis = false
	local lastStatusVis = nil
	local lastStatusStr = nil
	local lastOverlayAt = 0
	local fpsEma = 60
	local WM_STR = "discord@kurudojindegomen"
	local function drawOverlays()
		local now = os.clock()
		if now > lastOverlayAt then
			local dt = now - lastOverlayAt
			if dt > 0 and dt < 1 then fpsEma = fpsEma * 0.9 + (1 / dt) * 0.1 end
		end
		lastOverlayAt = now
		if type(Drawing) ~= "table" then return end
		if not wmText then
			local ok, t = pcall(function() return Drawing.new("Text") end)
			if ok then wmText = t end
		end
		if wmText then
			if not wmInit then
				wmInit = true
				wmText.Text = WM_STR
				wmText.Size = 13
				wmText.Outline = true
				wmText.Color = COL.WHITE
				wmText.Position = Vector2.new(10, 8)
			end
			if not wmVis then wmVis = true wmText.Visible = true end
		end
		if not statusText then
			local ok, t = pcall(function() return Drawing.new("Text") end)
			if ok then statusText = t end
		end
		if statusText then
			if lastStatusVis ~= S.Status then
				lastStatusVis = S.Status
				statusText.Visible = S.Status
			end
			if S.Status then
				local str = ("%d FPS / %d ms"):format(math.floor(fpsEma + 0.5), math.floor(Lib.getPing() * 1000))
				if str ~= lastStatusStr then
					lastStatusStr = str
					statusText.Text = str
					statusText.Size = 13
					statusText.Outline = true
					statusText.Color = COL.WHITE
					statusText.Position = Vector2.new(10, 25)
				end
			end
		end
	end
	local function overlayStep()
		drawOverlays()
		local cam = Workspace.CurrentCamera
		if not cam then return end
		ensureFov()
		local ov = UI.ov
		if not ov then ov = { lvis = {} } UI.ov = ov end
		if fovCircle then
			local aimOn = S.Aimbot or S.Trigger
			if ov.fVis ~= aimOn then ov.fVis = aimOn fovCircle.Visible = aimOn end
			if aimOn then
				local ctr = Lib.screenCenter(cam)
				if ov.fX ~= ctr.X or ov.fY ~= ctr.Y then
					ov.fX, ov.fY = ctr.X, ctr.Y
					fovCircle.Position = ctr
				end
				if ov.fR ~= S.AimFov then ov.fR = S.AimFov fovCircle.Radius = S.AimFov end
				if ov.fT ~= S.FovThick then ov.fT = S.FovThick fovCircle.Thickness = S.FovThick end
				local col = S.Locked and COL.FOV_RED or COL.WHITE
				if ov.fC ~= col then ov.fC = col fovCircle.Color = col end
				if not ov.fInit then ov.fInit = true fovCircle.NumSides = 48 fovCircle.Filled = false end
			end
		end
		ensureCross()
		local shape = S.CrossShape
		local ctrC = nil
		for i = 1, 4 do
			local l = crossLines[i]
			if l then
			local show = S.Cross and shape == "十字"
			if ov.lvis[i] ~= show then ov.lvis[i] = show l.Visible = show end
			if show then
				if not ctrC then ctrC = Lib.screenCenter(cam) end
				local cx, cy = ctrC.X, ctrC.Y
				local len = S.CrossSize
				if ov.gx ~= cx or ov.gy ~= cy or ov.glen ~= len then
					local g = math.max(2, math.floor(len / 2))
					l.Thickness = 1
					l.Color = COL.WHITE
					if i == 1 then l.From = Vector2.new(cx - g - len, cy) l.To = Vector2.new(cx - g, cy)
					elseif i == 2 then l.From = Vector2.new(cx + g, cy) l.To = Vector2.new(cx + g + len, cy)
					elseif i == 3 then l.From = Vector2.new(cx, cy - g - len) l.To = Vector2.new(cx, cy - g)
					else l.From = Vector2.new(cx, cy + g) l.To = Vector2.new(cx, cy + g + len) end
				end
			end
			end
		end
		if S.Cross and shape == "十字" and ctrC then
			ov.gx, ov.gy, ov.glen = ctrC.X, ctrC.Y, S.CrossSize
		end
		if crossDot then
			local show = S.Cross and shape == "点"
			if ov.dVis ~= show then ov.dVis = show crossDot.Visible = show end
			if show then
				if not ctrC then ctrC = Lib.screenCenter(cam) end
				if ov.dX ~= ctrC.X or ov.dY ~= ctrC.Y then
					ov.dX, ov.dY = ctrC.X, ctrC.Y
					crossDot.Position = ctrC
				end
				local r = math.max(1, math.floor(S.CrossSize / 5))
				if ov.dR ~= r then ov.dR = r crossDot.Radius = r end
				if not ov.dInit then
					ov.dInit = true
					crossDot.Filled = true
					crossDot.Color = COL.WHITE
					crossDot.Transparency = 1
				end
			end
		end
		if crossCirc then
			local show = S.Cross and shape == "円"
			if ov.cVis ~= show then ov.cVis = show crossCirc.Visible = show end
			if show then
				if not ctrC then ctrC = Lib.screenCenter(cam) end
				if ov.cX ~= ctrC.X or ov.cY ~= ctrC.Y then
					ov.cX, ov.cY = ctrC.X, ctrC.Y
					crossCirc.Position = ctrC
				end
				if ov.cR ~= S.CrossSize then ov.cR = S.CrossSize crossCirc.Radius = S.CrossSize end
				if not ov.cInit then
					ov.cInit = true
					crossCirc.Filled = false
					crossCirc.Thickness = 1
					crossCirc.Color = COL.WHITE
					crossCirc.Transparency = 1
				end
			end
		end
		if S.CamFovOn then
			if math.abs(cam.FieldOfView - S.CamFov) > 0.5 then cam.FieldOfView = S.CamFov end
		end
	end
	local TAB_ORDER = { "戦闘", "移動", "ESP", "設定" }
	local DEFS = CfgSys.defs
	local function buildOsageUI()
		local Window = OSAGE:CreateWindow({ Title = "FEARLESS", Subtitle = "OSAGE UI", ToggleKey = "RightShift" })
		local tabs = {}
		for _, tn in ipairs(TAB_ORDER) do tabs[tn] = Window:Tab(tn) end
		local curSec = {}
		for _, d in ipairs(DEFS) do
			local tab = tabs[d.tab]
			if tab then
				if d.section and curSec[d.tab] ~= d.section then
					tab:Section(d.section)
					curSec[d.tab] = d.section
				end
				local el = nil
				if d.kind == "toggle" then
					el = tab:Toggle(d.label, { Flag = d.flag, Default = d.def, Desc = d.desc, Callback = function(v) CfgSys.setSetting(d.key, v) end })
				elseif d.kind == "slider" then
					el = tab:Slider(d.label, { Flag = d.flag, Min = d.min, Max = d.max, Default = d.def, Suffix = d.suffix, Desc = d.desc, Callback = function(v) CfgSys.setSetting(d.key, v) end })
				elseif d.kind == "dropdown" then
					el = tab:Dropdown(d.label, { Flag = d.flag, Options = d.options, Default = d.def, Desc = d.desc, Callback = function(v) CfgSys.setSetting(d.key, v) end })
				elseif d.kind == "button" then
					if d.double then
						el = tab:Button(d.label, { DoubleClick = true, Callback = d.action })
					else
						el = tab:Button(d.label, d.action)
					end
				end
				if el and d.flag then UI.elemByFlag[d.flag] = el end
			end
		end
		UI.built = true
		UI.osageOk = true
	end
	local function buildFallbackUI()
		if UI.fbGui then return end
		local pg = MoveSys.playerGui()
		if not pg then return end
		local gui = Instance.new("ScreenGui")
		gui.Name = "agfb" .. tostring(math.random(10000, 99999))
		gui.ResetOnSpawn = false
		local frame = Instance.new("ScrollingFrame")
		frame.Size = UDim2.new(0, 250, 0, 560)
		frame.Position = UDim2.new(0, 12, 0.5, -280)
		frame.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
		frame.BackgroundTransparency = 0.12
		frame.Parent = gui
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 4)
		layout.Parent = frame
		local title = Instance.new("TextLabel")
		title.Text = "FEARLESS"
		title.Size = UDim2.new(1, 0, 0, 28)
		title.BackgroundTransparency = 1
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.TextSize = 16
		title.Parent = frame
		local function addLabel(txt, h)
			local l = Instance.new("TextLabel")
			l.Text = txt
			l.Size = UDim2.new(1, 0, 0, h or 22)
			l.BackgroundTransparency = 1
			l.TextColor3 = Color3.fromRGB(170, 170, 190)
			l.TextSize = 13
			l.Parent = frame
			return l
		end
		local function addBtn()
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(1, -8, 0, 30)
			b.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
			b.TextColor3 = Color3.fromRGB(255, 255, 255)
			b.TextSize = 13
			b.Parent = frame
			return b
		end
		local curSec = {}
		for _, tn in ipairs(TAB_ORDER) do
			addLabel("== " .. tn .. " ==", 26)
			for _, d in ipairs(DEFS) do
				if d.tab == tn then
					if d.section and curSec[tn] ~= d.section then
						addLabel(d.section, 20)
						curSec[tn] = d.section
					end
					if d.kind == "toggle" then
						local b = addBtn()
						local function txt() return d.label .. ": " .. (S[d.key] and "ON" or "OFF") end
						b.Text = txt()
						local wrap = {}
						function wrap:Set(v, silent)
							if not silent then CfgSys.setSetting(d.key, v) end
							b.Text = txt()
						end
						function wrap:Get() return S[d.key] end
						UI.elemByFlag[d.flag] = wrap
						b.Activated:Connect(function()
							CfgSys.setSetting(d.key, not S[d.key])
							b.Text = txt()
						end)
					elseif d.kind == "slider" then
						local b = addBtn()
						local function txt() return d.label .. ": " .. tostring(S[d.key]) end
						b.Text = txt()
						local wrap = {}
						function wrap:Set(v, silent)
							if not silent then CfgSys.setSetting(d.key, v) end
							b.Text = txt()
						end
						function wrap:Get() return S[d.key] end
						UI.elemByFlag[d.flag] = wrap
						b.Activated:Connect(function()
							local span = d.max - d.min
							local step = math.max(1, math.floor(span / 4))
							local nv = S[d.key] + step
							if nv > d.max then nv = d.min end
							CfgSys.setSetting(d.key, nv)
							b.Text = txt()
						end)
					elseif d.kind == "dropdown" then
						local b = addBtn()
						local function txt() return d.label .. ": " .. tostring(S[d.key]) end
						b.Text = txt()
						local wrap = {}
						function wrap:Set(v, silent)
							if not silent then CfgSys.setSetting(d.key, v) end
							b.Text = txt()
						end
						function wrap:Get() return S[d.key] end
						UI.elemByFlag[d.flag] = wrap
						b.Activated:Connect(function()
							local idx = 1
							for i, o in ipairs(d.options) do if o == S[d.key] then idx = i break end end
							local nv = d.options[idx % #d.options + 1]
							CfgSys.setSetting(d.key, nv)
							b.Text = txt()
						end)
					elseif d.kind == "button" then
						local b = addBtn()
						b.Text = d.label
						b.Activated:Connect(function() d.action() end)
					end
				end
			end
		end
		pcall(function() frame.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 40) end)
		gui.Parent = pg
		UI.fbGui = gui
		UI.built = true
	end
	UiSys.drawOverlays = drawOverlays
	UiSys.overlayStep = overlayStep
	UiSys.buildOsage = buildOsageUI
	UiSys.buildFallback = buildFallbackUI
	UiSys.ensureFov = ensureFov
	UiSys.ensureCross = ensureCross
	S._fovCircle = function() return fovCircle end
	S._crossDraws = function() return crossLines, crossDot, crossCirc end
	S._wmText = function() return wmText end
	S._statusText = function() return statusText end
	Core.cleanup(function()
		if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
		for i = 1, 4 do local l = crossLines[i] if l then pcall(function() l:Remove() end) end crossLines[i] = nil end
		if crossDot then pcall(function() crossDot:Remove() end) crossDot = nil end
		if crossCirc then pcall(function() crossCirc:Remove() end) crossCirc = nil end
		if statusText then pcall(function() statusText:Remove() end) statusText = nil end
		if wmText then pcall(function() wmText:Remove() end) wmText = nil end
	end)
	Core.cleanup(function()
		if UI.fbGui then pcall(function() UI.fbGui:Destroy() end) UI.fbGui = nil end
	end)
end

do
	pcall(CfgSys.load)
	local uiOk = false
	if not FALLBACK then uiOk = pcall(UiSys.buildOsage) end
	if not uiOk then pcall(UiSys.buildFallback) end
	pcall(CfgSys.loadAndSync)

	conn(Players.PlayerRemoving, function(p)
		CACHE.dirty = true
		local hc = CACHE.hooked[p]
		if hc and hc ~= true then pcall(function() hc:Disconnect() end) end
		CACHE.hooked[p] = nil
		EspSys.remove(p)
		ESP.visMap[p] = nil
		NET.lastHit[p] = nil
		AIM.velTrack[p] = nil
		if S.Locked == p then S.Locked = nil end
		if S.Target == p then S.Target = nil end
	end)

	local maintAcc = 0
	conn(RunService.Heartbeat, function(dt)
		if not S.Running then return end
		local now = os.clock()
		guard(KnifeSys.step, now)
		guard(MoveSys.afkTick, now)
		maintAcc += dt
		if maintAcc >= 0.5 then
			maintAcc = 0
			if not NET.remote or NET.remote.Parent == nil then pcall(function() NetSys.resolve(false) end) end
			if not S._hitConfirmLive or NET.hitFor ~= NET.remote then pcall(NetSys.connect) end
			if not UI.built then pcall(UiSys.buildFallback) end
			MoveSys.syncHoldBtn()
		end
	end)

	local phaseErrs = {}
	local refreshF, sampleVelF = CacheSys.refresh, CacheSys.sampleVel
	local pickF, predictF = Target.pick, Target.predict
	local rotateF, triggerStepF = AimSys.rotate, AimSys.triggerStep
	local moveStepF, espStepF, overlayStepF, optSliceF = MoveSys.step, EspSys.step, UiSys.overlayStep, OptSys.slice
	local resetBudgetsF = Los.resetBudgets
	local function phaseInput(dt)
		if MOV.holdGui and MOV.holdGui.Parent == nil then MOV.aimHeld = false end
		MoveSys.syncHoldBtn()
	end
	local function phaseCache(dt)
		refreshF(false)
		for _, e in ipairs(CACHE.alist) do sampleVelF(e.p, e.hrp) end
	end
	local function phasePick(dt)
		AIM.pickP, AIM.pickPart = nil, nil
		AIM.framePred = {}
		if not S.Aimbot and not S.Trigger then
			S.Locked = nil
			S.Target = nil
			return
		end
		local p, part = pickF()
		if p and part then
			local nowA = os.clock()
			if p ~= S.Locked then AIM.lockSince = nowA end
			AIM.lockSeen = nowA
			S.Locked = p
			S.Target = p
			AIM.pickP, AIM.pickPart = p, part
		else
			S.Locked = nil
			S.Target = nil
		end
	end
	local function phaseAim(dt)
		local cam = Workspace.CurrentCamera
		if not cam or not AIM.pickP or not AIM.pickPart then return end
		local aimWanted = S.Aimbot and (S.AimMode == "常時" or MOV.aimHeld)
		local trigStick = S.Trigger and not S.Aimbot
		if not (aimWanted or trigStick) then return end
		rotateF(cam, predictF(AIM.pickPart, AIM.pickP), dt)
	end
	local function phaseFire(dt)
		local cam = Workspace.CurrentCamera
		if cam and AIM.pickP and AIM.pickPart then
			triggerStepF(cam, AIM.pickP, AIM.pickPart)
		end
		AIM.framePred = nil
	end
	local function phaseMove(dt)
		moveStepF()
	end
	local function phaseEsp(dt)
		espStepF()
	end
	local function phaseOverlay(dt)
		overlayStepF()
	end
	local function phaseHouse(dt)
		optSliceF()
	end
	local PHASES = {
		{ name = "input", fn = phaseInput },
		{ name = "cache", fn = phaseCache },
		{ name = "pick", fn = phasePick },
		{ name = "aim", fn = phaseAim },
		{ name = "fire", fn = phaseFire },
		{ name = "move", fn = phaseMove },
		{ name = "esp", fn = phaseEsp },
		{ name = "overlay", fn = phaseOverlay },
		{ name = "house", fn = phaseHouse },
	}
	local PHASE_ORDER = {}
	local PHASE_FNS = {}
	for i, ph in ipairs(PHASES) do
		PHASE_ORDER[i] = ph.name
		PHASE_FNS[ph.name] = ph.fn
		phaseErrs[ph.name] = 0
	end
	local function runPhase(ph, dt)
		local ok = guard(ph.fn, dt)
		if not ok then phaseErrs[ph.name] += 1 end
	end
	local function mainStep(dt)
		resetBudgetsF()
		AIM.framePred = nil
		for _, ph in ipairs(PHASES) do
			ph.fn = PHASE_FNS[ph.name]
			runPhase(ph, dt)
		end
	end
	S._phases = PHASE_ORDER
	S._phaseFns = PHASE_FNS
	S._phaseErrs = function() return phaseErrs end

	local renderBindName = "rs" .. tostring(math.random(100000, 999999))
	local renderPrio = 2001
	local renderBound = false
	local function renderFn(dt)
		if not S.Running then return end
		if type(dt) ~= "number" or dt <= 0 or dt > 0.5 then dt = 1 / 60 end
		guard(mainStep, dt)
	end
	if type(RunService.BindToRenderStep) == "function" then
		local okE, pv = pcall(function() return Enum.RenderPriority.Camera.Value end)
		if okE and type(pv) == "number" then renderPrio = pv + 1 end
		renderBound = pcall(function() RunService:BindToRenderStep(renderBindName, renderPrio, renderFn) end)
	end
	if not renderBound then
		conn(RunService.RenderStepped, renderFn)
	end
	S._renderBindName = renderBindName
	S._renderPrio = renderPrio
	S._renderBound = function() return renderBound end

	function S.Unload()
		S.Running = false
		if renderBound then pcall(function() RunService:UnbindFromRenderStep(renderBindName) end) end
		Core.drainConns()
		Core.drainCleanups()
		pcall(function() OSAGE:Unload() end)
	end

	if OSAGE then pcall(function() OSAGE:Notify("FEARLESS 読み込み完了") end) end
end
