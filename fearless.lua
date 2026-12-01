local UNIVERSE_ID = 10768266283
local PLACE_ID = 126053292546368
local PLACE_IDS = { [126053292546368] = true, [131088854031226] = true }
if game.GameId ~= UNIVERSE_ID and not PLACE_IDS[game.PlaceId] then
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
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
	AimFov = 170, AimPart = "頭", AimPred = 10, PredAccel = false,
	TeamCheck = true, WallCheck = true, SpawnGuard = true, FovCircle = true, TargetPriority = "画面中央",
	Silent = false, SilentHit = 90, SilentAngle = 25, SilentAssist = true,
	Trigger = false, TriggerDelay = 30, TriggerRange = 800,
	Rapid = false, RapidRate = 45, RapidAuto = true, NoRecoil = false, NoSpread = false,
	Hitbox = false, HitboxSize = 4, HitboxPart = "頭",
	Knife = false, KnifeRange = 14,
	Esp = false, EspName = true, EspHp = true, EspDist = true, EspWeapon = true, EspDot = true, EspAgent = false,
	EspMax = 900, EspThick = 2, EspColor = Color3.fromRGB(255, 70, 70), EspVisColor = Color3.fromRGB(80, 255, 120),
	InfJump = false,
	Fly = false, FlySpeed = 50, Bhop = false, AntiVoid = false, NoClip = false,
	CamFovOn = false, CamFov = 100, Cross = false, Opt = false, OptLevel = "中", FpsCap = "無制限",
	AutoFire = false, Hitmark = true, EspArrow = false, Status = false,
	Aimbot = false, AimSmooth = 30,
	Target = nil, Locked = nil,
	_errs = {},
}
genv.__FEARLESS = S
local silentHooked = false
local upBtn, downBtn = nil, nil
local fpsCapApply = nil

local function xcall(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then
		local e = tostring(err)
		if #S._errs < 64 and S._errs[#S._errs] ~= e then S._errs[#S._errs + 1] = e end
	end
	return ok
end

local function loadOsage()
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
			return lib
		end
	end
	return nil
end

local OSAGE = loadOsage()
local FALLBACK = not OSAGE

local COL_BLACK = Color3.fromRGB(0, 0, 0)
local COL_WHITE = Color3.fromRGB(255, 255, 255)
local COL_INFO = Color3.fromRGB(230, 230, 230)
local COL_HP_HI = Color3.fromRGB(80, 255, 110)
local COL_HP_MID = Color3.fromRGB(255, 200, 60)
local COL_HP_LOW = Color3.fromRGB(255, 70, 70)
local COL_FOV_GRAY = Color3.fromRGB(150, 150, 150)
local COL_FOV_RED = Color3.fromRGB(255, 60, 60)
local COL_HIT = Color3.fromRGB(255, 70, 70)
local COL_KILL = Color3.fromRGB(255, 30, 30)

local conns = {}
local function conn(sig, fn)
	local c = sig:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local function rootOf(char, hum)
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

local function headOf(char)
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

local function partOf(char, name)
	if not char then return nil end
	local p = char:FindFirstChild(name)
	if p and p:IsA("BasePart") then return p end
	return nil
end

local losClear
local V5 = { los = 0, losB = 0, rot = 0, lockSince = 0, draw = 0, capVim = nil, hookFn = nil, velEma = {}, lastHit = {}, lastDmg = {}, oneShot = 40, rapidWpn = { Classic = 120, Stinger = 70, AK = 90, Phantom = 80, Bulldog = 110 }, partOrder = { "頭", "胸", "中心" }, losFilter = {} }
local function partFor(char, hum, name)
	if name == "頭" then
		return headOf(char) or rootOf(char, hum)
	elseif name == "胸" then
		return partOf(char, "UpperTorso") or partOf(char, "Torso") or partOf(char, "Low_Body03") or rootOf(char, hum)
	else
		return rootOf(char, hum)
	end
end

local function aimPartOf(char, hum)
	return partFor(char, hum, S.AimPart)
end

local function visiblePartOf(char, hum, camPos, full, forceLos, prio)
	local chosen = S.AimPart
	if not forceLos and not S.WallCheck then return partFor(char, hum, chosen), chosen end
	if full == false then
		V5.rot += 1
		local name = V5.partOrder[((V5.rot - 1) % 3) + 1]
		local part = partFor(char, hum, name)
		if part and losClear(camPos, char, part, prio) then return part, name end
		return nil, nil
	end
	local first = partFor(char, hum, chosen)
	if first and losClear(camPos, char, first, prio) then return first, chosen end
	for _, name in ipairs(V5.partOrder) do
		if name ~= chosen then
			local part = partFor(char, hum, name)
			if part and part ~= first and losClear(camPos, char, part, prio) then
				return part, name
			end
		end
	end
	return nil, nil
end
S._partFor = partFor
S._visiblePart = visiblePartOf

local function myChar()
	local c = LP.Character
	if not c then return nil, nil, nil end
	local hum = c:FindFirstChildOfClass("Humanoid")
	local hrp = hum and rootOf(c, hum) or c:FindFirstChild("HumanoidRootPart")
	return c, hum, hrp
end

local function isEnemy(p)
	if not S.TeamCheck then return true end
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
		local distinct = {}
		local n = 0
		for _, q in ipairs(Players:GetPlayers()) do
			local okQ, qc = pcall(function() return q.TeamColor end)
			if okQ and qc ~= nil then
				local key = tostring(qc)
				if not distinct[key] then distinct[key] = true n += 1 end
			end
		end
		if n >= 2 then
			return myCol ~= otCol
		end
	end
	return true
end

local function serverNow()
	local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
	if ok and type(t) == "number" and t > 0 then return t end
	return os.time()
end

local function spawnProtected(char)
	if S.SpawnGuard then
		local sv = char:GetAttribute("SpawnImmuneUntil")
		if type(sv) == "number" and sv > serverNow() then return true end
	end
	local v = char:GetAttribute("ProtectedUntil")
	if type(v) == "number" and v > os.time() then return true end
	if char:GetAttribute("SpawnProtection") == true then return true end
	return false
end

local function alive(p)
	if not p or p == LP or not p.Character then return nil end
	if not isEnemy(p) then return nil end
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	if p:GetAttribute("Alive") == false then return nil end
	if p:GetAttribute("Invincible") == true then return nil end
	local hrp = rootOf(p.Character, hum)
	if not hrp then return nil end
	if spawnProtected(p.Character) then return nil end
	return hum, hrp
end

local function effHpOf(char, hum)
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

local function weaponOf(char)
	if not char then return nil end
	local w = char:GetAttribute("EquippedWeaponId")
	if type(w) == "string" and w ~= "" then return w end
	for _, v in ipairs(char:GetChildren()) do
		if v:IsA("Tool") then return v.Name end
	end
	return nil
end
S._effHp = effHpOf
S._weaponOf = weaponOf
S._isEnemy = isEnemy

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

S._losUsed = function() return V5.los end
S._losBUsed = function() return V5.losB end
S._oneShot = function() return V5.oneShot end
S._lastDmg = V5.lastDmg
S._losReset = function() V5.los = 0 end
losClear = function(fromPos, targetChar, targetPart, prio)
	if prio then
		V5.losB += 1
		if V5.losB > 4 then return false end
	else
		V5.los += 1
		if V5.los > 8 then return false end
	end
	local cam = Workspace.CurrentCamera
	if not cam then return true end
	local origin = cam.CFrame.Position
	local dir = targetPart.Position - origin
	local dist = dir.Magnitude
	if dist < 1 then return true end
	for i = #V5.losFilter, 1, -1 do V5.losFilter[i] = nil end
	local mc = LP.Character
	if mc then V5.losFilter[#V5.losFilter + 1] = mc end
	if targetChar then V5.losFilter[#V5.losFilter + 1] = targetChar end
	rayParams.FilterDescendantsInstances = V5.losFilter
	local ok, hit = pcall(function()
		return Workspace:Raycast(origin, dir.Unit * (dist - 1), rayParams)
	end)
	if not ok then return true end
	return hit == nil
end

local function getPing()
	local now = os.clock()
	if V5.pingCache and now - (V5.pingAt or 0) < 1 then return V5.pingCache end
	V5.pingAt = now
	local okA, pa = pcall(function() return LP:GetAttribute("Ping") end)
	if okA and type(pa) == "number" and pa > 0 and pa < 1000 then V5.pingCache = pa / 1000 return V5.pingCache end
	local ok, v = pcall(function()
		local stats = game:GetService("Stats")
		local item = stats and stats.Network and stats.Network.ServerStatsItem and stats.Network.ServerStatsItem["Data Ping"]
		if item then return item:GetValue() end
		return nil
	end)
	if ok and type(v) == "number" and v > 0 and v < 1000 then V5.pingCache = v / 1000 return V5.pingCache end
	V5.pingCache = 0.08
	return V5.pingCache
end

local insetCache, insetAt = nil, 0
local function getInset()
	local now = os.clock()
	if insetCache and now - insetAt < 1 then return insetCache end
	insetAt = now
	insetCache = Vector2.new(0, 0)
	local ok, ins = pcall(function() return GuiService:GetGuiInset() end)
	if ok and ins then insetCache = ins end
	return insetCache
end
local centerMemoT = {}
local function screenCenter(cam)
	local vp = cam.ViewportSize
	local now = os.clock()
	if centerMemoT.v and centerMemoT.cam == cam and centerMemoT.x == vp.X and centerMemoT.y == vp.Y and now - centerMemoT.at < 1 then
		return centerMemoT.v
	end
	local ins = getInset()
	centerMemoT.v = Vector2.new(vp.X / 2, vp.Y / 2 + ins.Y / 2)
	centerMemoT.cam, centerMemoT.x, centerMemoT.y, centerMemoT.at = cam, vp.X, vp.Y, now
	return centerMemoT.v
end
S._center = screenCenter
S._headOf = headOf
S._rootOf = rootOf

local toolCacheT = {}
local function equippedTool()
	local now = os.clock()
	if toolCacheT.v and now - (toolCacheT.at or 0) < 0.3 then
		local ok, par = pcall(function() return toolCacheT.v.Parent end)
		if ok and par == LP.Character then return toolCacheT.v end
		toolCacheT.v = nil
	end
	toolCacheT.at = now
	local char = LP.Character
	if char then
		for _, v in ipairs(char:GetChildren()) do
			if v:IsA("Tool") then toolCacheT.v = v return v end
		end
	end
	toolCacheT.v = nil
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

local synthAt = -10
local function vimClickCenter()
	local ok = pcall(function()
		local vim = game:GetService("VirtualInputManager")
		local cam = Workspace.CurrentCamera
		local x, y = 0, 0
		if cam then local c = screenCenter(cam) x, y = c.X, c.Y end
		synthAt = os.clock()
		vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
	return ok
end

local function gameAutoFire()
	local ok, v = pcall(function() return LP:GetAttribute("AutoFireActive") end)
	return ok and v == true
end
S._gameAutoFire = gameAutoFire

local lastFireAt = 0
local function fireOnce()
	lastFireAt = os.clock()
	local tool = equippedTool()
	if tool then
		pcall(function() tool:Activate() end)
		return
	end
	vimClickCenter()
end
S._fireOnce = fireOnce

local firing = false
S._isFiring = function() return firing end

local cache = { list = {}, at = 0, fullAt = 0, hp = {} }
local trackDirty = true
local hookedPlayers = {}
local function hookPlayer(p)
	if not p or hookedPlayers[p] then return end
	hookedPlayers[p] = true
	pcall(function()
		if p.CharacterAdded then
			conn(p.CharacterAdded, function() trackDirty = true end)
		end
	end)
end
if Players.PlayerAdded then
	conn(Players.PlayerAdded, function(p)
		trackDirty = true
		hookPlayer(p)
	end)
end

local function noteHp(p, effNow, now)
	local prevHp = cache.hp[p]
	if prevHp and effNow < prevHp - 0.5 and not S._hitConfirmLive and (now - lastFireAt < 0.35 or S.Locked == p) then
		V5.hitmarkKill = false
		V5.hitmarkUntil = now + 0.13
		S._hitmarkAt = now
	end
	cache.hp[p] = effNow
end

local function entryInvalid(e, now)
	local hum, char = e.hum, e.char
	if not hum or not char or hum.Health <= 0 then return true end
	if e.p.Character ~= char then return true end
	if e.p:GetAttribute("Alive") == false then return true end
	if e.p:GetAttribute("Invincible") == true then return true end
	if spawnProtected(char) then return true end
	return false
end

local function refreshCache(force)
	local now = os.clock()
	local full = force or trackDirty or (now - cache.fullAt >= 0.25)
	if not full and now - cache.at < 0.05 then return end
	cache.at = now
	local _, _, myHrp = myChar()
	if not full then
		local list = cache.list
		local pruned = false
		for i = #list, 1, -1 do
			local e = list[i]
			if entryInvalid(e, now) then
				cache.hp[e.p] = nil
				V5.velEma[e.p] = nil
				table.remove(list, i)
				pruned = true
			else
				e.dist = myHrp and (e.hrp.Position - myHrp.Position).Magnitude or 0
				noteHp(e.p, effHpOf(e.char, e.hum), now)
			end
		end
		if pruned then trackDirty = true end
		return
	end
	cache.fullAt = now
	trackDirty = false
	local list = cache.list
	for i = #list, 1, -1 do list[i] = nil end
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
		local hum, hrp = alive(p)
		if hum and hrp then
			noteHp(p, effHpOf(p.Character, hum), now)
			list[#list + 1] = {
				p = p, hum = hum, hrp = hrp, char = p.Character,
				head = headOf(p.Character),
				dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0,
			}
		end
	end
end
S._cache = cache
S._refreshCache = refreshCache
S._markDirty = function() trackDirty = true end

local function leadFor(pingSec, pred)
	local lead = 0.09 + pingSec * 0.5 + (pred - 10) * 0.005
	if lead < 0 then lead = 0 elseif lead > 0.40 then lead = 0.40 end
	return lead
end
S._leadFor = leadFor
local function emaVel(p, raw)
	local e = V5.velEma[p]
	if not e then V5.velEma[p] = { v = raw, at = 0 } return raw end
	local nv = e.v + (raw - e.v) * 0.35
	e.v = nv
	return nv
end
S._emaVel = emaVel
S._velEma = V5.velEma
local function accelUpdate(p, emaNow, dt)
	local e = V5.velEma[p]
	if not e then V5.velEma[p] = { v = emaNow, at = 0, pv = emaNow } return nil end
	if not e.pv then e.pv = emaNow return nil end
	if not dt or dt < 0.004 then return e.acc end
	local ax = (emaNow.X - e.pv.X) / dt
	local ay = (emaNow.Y - e.pv.Y) / dt
	local az = (emaNow.Z - e.pv.Z) / dt
	local am = math.sqrt(ax * ax + ay * ay + az * az)
	if am > 160 then
		local s = 160 / am
		ax, ay, az = ax * s, ay * s, az * s
	end
	if e.acc then
		e.acc = Vector3.new(e.acc.X + (ax - e.acc.X) * 0.25, e.acc.Y + (ay - e.acc.Y) * 0.25, e.acc.Z + (az - e.acc.Z) * 0.25)
	else
		e.acc = Vector3.new(ax, ay, az)
	end
	e.pv = emaNow
	return e.acc
end
S._accelUpdate = accelUpdate
S._accelOf = function(p) local e = V5.velEma[p] return e and e.acc or nil end
local function emaVelFrame(p, raw)
	local now = os.clock()
	local e = V5.velEma[p]
	if e and now - e.at < 0.008 then return e.v end
	local nv = emaVel(p, raw)
	e = V5.velEma[p]
	local dtA = e._lt and (now - e._lt) or 0
	e.at = now
	e._lt = now
	accelUpdate(p, nv, dtA)
	return nv
end
local function predictedPos(part, hum, plr)
	local pos = part.Position
	local vel = part.AssemblyLinearVelocity
	if (not vel) or vel.Magnitude < 0.1 then
		if hum then
			local md = hum.MoveDirection
			if md then vel = md * 16 end
		end
	end
	if vel and vel.Magnitude >= 0.1 then
		if plr then vel = emaVelFrame(plr, vel) end
		local lead = leadFor(getPing(), S.AimPred)
		local base = pos + vel * lead
		if plr and S.PredAccel then
			local e = V5.velEma[plr]
			if e and e.acc then
				local at = e.acc * (0.5 * lead * lead)
				local cap = (vel * lead).Magnitude * 0.3
				if at.Magnitude > cap then at = at.Unit * cap end
				base = base + at
			end
		end
		return base
	end
	return pos
end
S._predict = predictedPos

local function pickTarget()
	local cam = Workspace.CurrentCamera
	if not cam then return nil, nil, nil end
	refreshCache(false)
	local center = screenCenter(cam)
	local camPos = cam.CFrame.Position
	if S.Locked then
		for _, e in ipairs(cache.list) do
			if e.p == S.Locked then
				local base = aimPartOf(e.char, e.hum)
				if base then
					local pos = predictedPos(base, e.hum, e.p)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * 1.35 then
							local part = visiblePartOf(e.char, e.hum, camPos, true)
							if part then return e.p, part, d2 end
						end
					end
				end
				break
			end
		end
	end
	if S.TargetPriority == "とどめ優先" then
		local myW = weaponOf(LP.Character)
		V5.oneShot = (myW and V5.lastDmg[myW]) or 40
	end
	local cand1, cand1Score, cand1D2, cand2, cand2Score, cand2D2 = nil, math.huge, nil, nil, math.huge, nil
	for _, e in ipairs(cache.list) do
		local base = aimPartOf(e.char, e.hum)
		if base then
			local pos = predictedPos(base, e.hum, e.p)
			local sp, onScreen = cam:WorldToViewportPoint(pos)
			if onScreen then
				local dx, dy = sp.X - center.X, sp.Y - center.Y
				local d2 = math.sqrt(dx * dx + dy * dy)
				local radius = S.AimFov
				local score
				if S.TargetPriority == "近い順" then
					score = e.dist
				elseif S.TargetPriority == "体力低い順" then
					score = effHpOf(e.char, e.hum)
				elseif S.TargetPriority == "とどめ優先" then
					if effHpOf(e.char, e.hum) <= V5.oneShot then
						radius = S.AimFov * 1.2
						score = d2 - 1000000
					else
						score = d2
					end
				else
					score = d2
				end
				if d2 <= radius then
					if score < cand1Score then
						cand2, cand2Score, cand2D2 = cand1, cand1Score, cand1D2
						cand1, cand1Score, cand1D2 = e, score, d2
					elseif score < cand2Score then
						cand2, cand2Score, cand2D2 = e, score, d2
					end
				end
			end
		end
	end
	local best, bestPart, bestD2 = nil, nil, nil
	if cand1 then
		local part = visiblePartOf(cand1.char, cand1.hum, camPos, true)
		if part then best, bestPart, bestD2 = cand1.p, part, cand1D2 end
	end
	if not best and cand2 then
		local part = visiblePartOf(cand2.char, cand2.hum, camPos, true)
		if part then best, bestPart, bestD2 = cand2.p, part, cand2D2 end
	end
	if best and S.Locked and best ~= S.Locked and os.clock() - V5.lockSince < 0.12 then
		for _, e in ipairs(cache.list) do
			if e.p == S.Locked then
				local base = aimPartOf(e.char, e.hum)
				if base then
					local pos = predictedPos(base, e.hum, e.p)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * 1.35 then
							local part = visiblePartOf(e.char, e.hum, camPos, true)
							if part then return e.p, part, d2 end
						end
					end
				end
				break
			end
		end
	end
	return best, bestPart, bestD2
end
S._pick = pickTarget

local function cornerSegs(x, y, w, h)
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
S._corner = cornerSegs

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

local fovCircle = nil
local function ensureFov()
	if type(Drawing) ~= "table" then return end
	if not fovCircle then
		local ok, c = pcall(function() return Drawing.new("Circle") end)
		if ok then fovCircle = c end
	end
end

local crossLines = {}
local function ensureCross()
	if type(Drawing) ~= "table" then return end
	if #crossLines == 0 then
		for i = 1, 4 do
			local ok, l = pcall(function() return Drawing.new("Line") end)
			if ok then crossLines[i] = l end
		end
	end
end

local hitLines = {}
local statusText = nil
local lastOverlayAt = 0
local fpsEma = 60
local function drawOverlays()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	if now > lastOverlayAt then
		local dt = now - lastOverlayAt
		if dt > 0 and dt < 1 then fpsEma = fpsEma * 0.9 + (1 / dt) * 0.1 end
	end
	lastOverlayAt = now
	if type(Drawing) == "table" then
		if #hitLines == 0 then
			for i = 1, 4 do
				local ok, l = pcall(function() return Drawing.new("Line") end)
				if ok then hitLines[i] = l end
			end
		end
		if not statusText then
			local ok, t = pcall(function() return Drawing.new("Text") end)
			if ok then statusText = t end
		end
	end
	local showHit = S.Hitmark and now < (V5.hitmarkUntil or 0)
	local ctr = screenCenter(cam)
	local cx, cy = ctr.X, ctr.Y
	for i, l in ipairs(hitLines) do
		l.Visible = showHit
		if showHit then
			local g, len = 7, 9
			if V5.hitmarkKill then g, len = 9, 13 end
			l.Thickness = V5.hitmarkKill and 3 or 2
			l.Color = V5.hitmarkKill and COL_KILL or COL_HIT
			if i == 1 then l.From = Vector2.new(cx - g - len, cy - g - len) l.To = Vector2.new(cx - g, cy - g)
			elseif i == 2 then l.From = Vector2.new(cx + g, cy - g) l.To = Vector2.new(cx + g + len, cy - g - len)
			elseif i == 3 then l.From = Vector2.new(cx - g - len, cy + g + len) l.To = Vector2.new(cx - g, cy + g)
			else l.From = Vector2.new(cx + g, cy + g) l.To = Vector2.new(cx + g + len, cy + g + len) end
		end
	end
	if statusText then
		statusText.Visible = S.Status
		if S.Status then
			refreshCache(false)
			if V5.capVim == nil then
				local okV = pcall(function() return game:GetService("VirtualInputManager") end)
				V5.capVim = okV
			end
			local caps = ("hook:%s VIM:%s Drawing:%s"):format(
				(type(hookmetamethod) == "function" and type(getnamecallmethod) == "function") and "OK" or "NG",
				V5.capVim and "OK" or "NG",
				type(Drawing) == "table" and "OK" or "NG")
			statusText.Text = ("FPS %d  Ping %dms  敵 %d  %s%s"):format(math.floor(fpsEma + 0.5), math.floor(getPing() * 1000), #cache.list, caps, S.Locked and ("  狙ってる敵: " .. S.Locked.DisplayName) or "")
			statusText.Size = 14
			statusText.Outline = true
			statusText.Color = Color3.fromRGB(255, 255, 255)
			statusText.Position = Vector2.new(10, 8 + getInset().Y)
		end
	end
end

local lastAutoFire = 0
local lastTrigger = 0
local TRIGGER_PX = 50
local function bendAngleDeg(a, b)
	if not a or not b then return 0 end
	local am, bm = a.Magnitude, b.Magnitude
	if am < 1e-6 or bm < 1e-6 then return 0 end
	local c = (a.X * b.X + a.Y * b.Y + a.Z * b.Z) / (am * bm)
	if c > 1 then c = 1 elseif c < -1 then c = -1 end
	return math.deg(math.acos(c))
end
S._bendAngle = bendAngleDeg

local function smoothAlpha(dt)
	local s = math.clamp(S.AimSmooth, 0, 100) / 100
	local k = 1.5 + s * 28.5
	return 1 - math.exp(-k * dt)
end
S._smoothAlpha = smoothAlpha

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
S._trigCross = trigCross

local function rotateCamToward(cam, pos, dt)
	local dv = pos - cam.CFrame.Position
	if dv.Magnitude <= 0.1 then return end
	local ang = bendAngleDeg(cam.CFrame.LookVector, dv)
	local maxDeg = math.min(600 * dt, 12)
	if ang > maxDeg then
		local f = maxDeg / ang
		local cur = cam.CFrame.LookVector
		local nd = cur * (1 - f) + dv.Unit * f
		if nd.Magnitude > 1e-4 then
			cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + nd.Unit)
		end
	elseif ang > 0.01 then
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
	end
end
S._rotateCamToward = rotateCamToward

local function assistAcquire(dt, cam)
	refreshCache(false)
	local center = screenCenter(cam)
	local bestP, bestPart, bestD2 = nil, nil, math.huge
	for _, e in ipairs(cache.list) do
		local base = aimPartOf(e.char, e.hum)
		if base then
			local pos = predictedPos(base, e.hum, e.p)
			local sp, onScreen = cam:WorldToViewportPoint(pos)
			if onScreen then
				local dx, dy = sp.X - center.X, sp.Y - center.Y
				local d2 = math.sqrt(dx * dx + dy * dy)
				if d2 <= S.AimFov * 1.35 and d2 < bestD2 then
					bestP, bestPart, bestD2 = e.p, base, d2
				end
			end
		end
	end
	if bestP and bestPart then
		local pos = predictedPos(bestPart, alive(bestP), bestP)
		rotateCamToward(cam, pos, dt)
	end
end
S._assistAcquire = assistAcquire

local function aimStep(dt)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	drawOverlays()
	ensureFov()
	if fovCircle then
		fovCircle.Visible = S.FovCircle
		if S.FovCircle then
			fovCircle.Position = screenCenter(cam)
			fovCircle.Radius = S.AimFov
			fovCircle.NumSides = 48
			fovCircle.Thickness = 1
			fovCircle.Filled = false
			if (S.Silent and not silentHooked) or (not S.Silent and not S.Aimbot and not S.Trigger and not S.AutoFire) then
				fovCircle.Color = COL_FOV_GRAY
			elseif S.Locked then
				fovCircle.Color = COL_FOV_RED
			else
				fovCircle.Color = COL_WHITE
			end
		end
	end
	ensureCross()
	for i, l in ipairs(crossLines) do
		l.Visible = S.Cross
		if S.Cross then
			local ctr = screenCenter(cam)
			local cx, cy = ctr.X, ctr.Y
			local g, len = 6, 11
			l.Thickness = 1
			l.Color = Color3.fromRGB(255, 255, 255)
			if i == 1 then l.From = Vector2.new(cx - g - len, cy) l.To = Vector2.new(cx - g, cy)
			elseif i == 2 then l.From = Vector2.new(cx + g, cy) l.To = Vector2.new(cx + g + len, cy)
			elseif i == 3 then l.From = Vector2.new(cx, cy - g - len) l.To = Vector2.new(cx, cy - g)
			else l.From = Vector2.new(cx, cy + g) l.To = Vector2.new(cx, cy + g + len) end
		end
	end
	if S.CamFovOn then
		if math.abs(cam.FieldOfView - S.CamFov) > 0.5 then cam.FieldOfView = S.CamFov end
	end
	if not S.Silent and not S.Aimbot and not S.Trigger and not S.AutoFire then
		S.Locked = nil
		return
	end
	local p, part, d2 = pickTarget()
	if p and part then
		if p ~= S.Locked then
			if S.Locked then V5.velEma[S.Locked] = nil end
			V5.lockSince = os.clock()
		end
		S.Locked = p
		S.Target = p
		if S.Aimbot and not (S.Silent and S.SilentAssist) then
			local pos = predictedPos(part, alive(p), p)
			local goal = CFrame.lookAt(cam.CFrame.Position, pos)
			cam.CFrame = cam.CFrame:Lerp(goal, smoothAlpha(dt))
		end
		if S.Silent and S.SilentAssist then
			local hum = alive(p)
			if hum then
				local pos = predictedPos(part, hum, p)
				local dv = pos - cam.CFrame.Position
				if dv.Magnitude > 0.1 and bendAngleDeg(cam.CFrame.LookVector, dv) > S.SilentAngle then
					rotateCamToward(cam, pos, dt)
				end
			end
		end
		local nowA = os.clock()
		local gaf = (S.Trigger or S.AutoFire) and gameAutoFire() or false
		if S.Trigger and not gaf then
			local fire = false
			if d2 and d2 <= TRIGGER_PX then
				fire = true
			else
				local cPos = part.Position
				local sp0, on0 = cam:WorldToViewportPoint(cPos)
				if on0 then
					local velW = part.AssemblyLinearVelocity
					if velW and velW.Magnitude >= 0.1 then
						velW = emaVelFrame(p, velW)
						local sp1, on1 = cam:WorldToViewportPoint(cPos + velW * (S.TriggerDelay / 1000))
						if on1 and trigCross(sp0, sp1, screenCenter(cam), TRIGGER_PX) then fire = true end
					end
				end
			end
			if fire then
				local tool = equippedTool()
				if (not tool) or toolIsGun(tool) then
					if nowA - lastTrigger >= (S.TriggerDelay / 1000) then
						lastTrigger = nowA
						fireOnce()
					end
				end
			end
		end
		if S.AutoFire and not gaf then
			if nowA - lastAutoFire >= 0.07 then
				lastAutoFire = nowA
				fireOnce()
			end
		end
	else
		S.Locked = nil
		S.Target = nil
		if S.Silent and S.SilentAssist then
			assistAcquire(dt, cam)
		end
	end
end

local oldNamecall = nil

local fireRemote = nil
local hitConfirmRemote = nil
local hitConfirmConn = nil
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
local remoteDefs = {
	{ name = "Fire", get = function() return fireRemote end, set = function(v) fireRemote = v end },
	{ name = "HitConfirm", get = function() return hitConfirmRemote end, set = function(v) hitConfirmRemote = v end },
}
local function resolveRemotes(useWait)
	local allFound = true
	for _, d in ipairs(remoteDefs) do
		local cur = d.get()
		if cur and cur.Parent == nil then d.set(nil) cur = nil end
		if not cur then allFound = false end
	end
	if allFound then return fireRemote end
	local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
	if not ok or not rs then return fireRemote end
	local remotes = findChild(rs, "Remotes", useWait)
	if not remotes then return fireRemote end
	for _, d in ipairs(remoteDefs) do
		if not d.get() then d.set(findChild(remotes, d.name, useWait)) end
	end
	return fireRemote
end
S._remoteDefs = remoteDefs
local function isFireRemote(inst)
	if not inst then return false end
	if fireRemote and inst == fireRemote then return true end
	local okN, nm = pcall(function() return inst.Name end)
	if not okN or nm ~= "Fire" then return false end
	local okP, path = pcall(function() return inst:GetFullName() end)
	return okP and type(path) == "string" and string.find(path, "Remotes", 1, true) ~= nil
end
local function vec3Like(v)
	if v == nil then return false end
	local ok, x, y, z = pcall(function() return v.X, v.Y, v.Z end)
	return ok and type(x) == "number" and type(y) == "number" and type(z) == "number"
end
local function lastHitFor(p)
	local h = V5.lastHit[p]
	if h and os.clock() - h.at < 1.5 then return h end
	return nil
end
S._lastHitFor = lastHitFor
local function onHitConfirm(data)
	if type(data) ~= "table" then return end
	S._lastHit = data
	local now = os.clock()
	if type(data.damage) == "number" then
		local myW = weaponOf(LP.Character)
		if myW then V5.lastDmg[myW] = data.damage end
	end
	if type(data.damage) == "number" and vec3Like(data.position) then
		local bestP, bestD = nil, 6
		for _, e in ipairs(cache.list) do
			local dd = (e.hrp.Position - data.position).Magnitude
			if dd < bestD then bestD = dd bestP = e.p end
		end
		if bestP then
			V5.lastHit[bestP] = { dmg = data.damage, zone = data.zone, at = now }
		end
	end
	if not S.Hitmark then return end
	local killed = data.killed == true
	V5.hitmarkKill = killed
	V5.hitmarkUntil = now + (killed and 0.32 or 0.13)
	S._hitmarkAt = now
	if killed then S._killmarkAt = now end
end
local function connectHitConfirm()
	if hitConfirmConn then
		if hitConfirmRemote and hitConfirmRemote.Parent ~= nil then return true end
		pcall(function() hitConfirmConn:Disconnect() end)
		hitConfirmConn = nil
		S._hitConfirmLive = false
		hitConfirmRemote = nil
	end
	if not hitConfirmRemote then resolveRemotes(false) end
	if not hitConfirmRemote then return false end
	local ok = pcall(function()
		hitConfirmConn = hitConfirmRemote.OnClientEvent:Connect(onHitConfirm)
	end)
	if ok and hitConfirmConn then
		conns[#conns + 1] = hitConfirmConn
		S._hitConfirmLive = true
		return true
	end
	return false
end
S._resolveRemotes = resolveRemotes
S._fireRemote = function() return fireRemote end
S._onHitConfirm = onHitConfirm
S._connectHitConfirm = connectHitConfirm

local function typeOf(v)
	if type(typeof) == "function" then
		local t = typeof(v)
		if t ~= "table" then return t end
	end
	if type(v) == "table" then
		if v._isInst then return "Instance" end
		if v._px ~= nil then return "CFrame" end
		if type(v.X) == "number" and type(v.Y) == "number" and type(v.Z) == "number" then return "Vector3" end
	end
	return type(v)
end
local function bendFire(self, args)
	if not S.Silent or not S.Locked then return false end
	if not fireRemote then resolveRemotes(false) end
	if not isFireRemote(self) then return false end
	if type(args) ~= "table" then return false end
	local t = args[1]
	if type(t) ~= "table" then return false end
	if typeOf(t.aimDir) ~= "Vector3" or typeOf(t.origin) ~= "Vector3" then return false end
	if math.random(1, 100) > S.SilentHit then return false end
	local hum = alive(S.Locked)
	if not hum then return false end
	V5.losB = 0
	local part = visiblePartOf(S.Locked.Character, hum, nil, true, true, true)
	if not part then return false end
	local pos = predictedPos(part, hum, S.Locked)
	local d = pos - t.origin
	if d.Magnitude < 0.1 then return false end
	local nd = d.Unit
	if bendAngleDeg(t.aimDir, nd) > S.SilentAngle then return false end
	t.aimDir = nd
	S._lastBendAt = os.clock()
	return true
end
S._bendFire = bendFire

local function installSilent()
	if silentHooked then return end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then return end
	local ok = pcall(function()
		local mt = getrawmetatable(game)
		if not mt then return end
		oldNamecall = mt.__namecall
		if not oldNamecall then return end
		setreadonly(mt, false)
		V5.hookFn = newcclosure(function(self, ...)
			local method = getnamecallmethod()
			if (method == "FireServer" or method == "InvokeServer") and S.Running and S.Silent then
				local rargs = { ... }
				local okB, bent = pcall(bendFire, self, rargs)
				if okB and bent then
					return oldNamecall(self, table.unpack(rargs))
				end
			end
			return oldNamecall(self, ...)
		end)
		mt.__namecall = V5.hookFn
		setreadonly(mt, true)
		silentHooked = true
	end)
	if not ok then silentHooked = false end
end
local CFG_FILE = "fearless_config.json"
task.spawn(function()
	resolveRemotes(true)
	connectHitConfirm()
end)

local lastRapid = 0
S._rapidWpn = V5.rapidWpn
local function rapidInterval()
	if S.RapidAuto then
		local w = weaponOf(LP.Character)
		if w and V5.rapidWpn[w] then return V5.rapidWpn[w] / 1000 end
	end
	return S.RapidRate / 1000
end
S._rapidInterval = rapidInterval
local function rapidStep(now)
	if not S.Rapid or not firing then return end
	if gameAutoFire() then return end
	local tool = equippedTool()
	if tool and not toolIsGun(tool) then return end
	if now - lastRapid >= rapidInterval() then
		lastRapid = now
		fireOnce()
	end
end

local recoilSaved = {}
local function recoilApply(on)
	if on then
		local tool = equippedTool()
		if not tool then return end
		for _, v in ipairs(tool:GetDescendants()) do
			if v:IsA("NumberValue") or v:IsA("IntValue") then
				local n = string.lower(v.Name)
				if string.find(n, "recoil", 1, true) or string.find(n, "spread", 1, true) or string.find(n, "kick", 1, true) then
					if not recoilSaved[v] then recoilSaved[v] = v.Value end
					local want = 0
					if math.abs(v.Value - want) > 0.001 then v.Value = want end
				end
			end
		end
		for _, key in ipairs({ "Recoil", "Spread", "CameraKick", "recoil", "spread" }) do
			local ok, val = pcall(function() return tool:GetAttribute(key) end)
			if ok and type(val) == "number" and val ~= 0 then
				local dup = false
				for _, r in ipairs(recoilSaved) do if type(r) == "table" and r.tool == tool and r.key == key then dup = true break end end
				if not dup then recoilSaved[#recoilSaved + 1] = { tool = tool, key = key, val = val } end
				pcall(function() tool:SetAttribute(key, 0) end)
			end
		end
	else
		for k, val in pairs(recoilSaved) do
			if type(val) == "table" and val.tool then
				pcall(function() val.tool:SetAttribute(val.key, val.val) end)
			elseif type(k) ~= "string" and k and k.Parent then
				pcall(function() k.Value = val end)
			end
		end
		recoilSaved = {}
	end
end

local lastCamCF = nil
local function noRecoilCamStep()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if S.NoRecoil and firing then
		if lastCamCF then
			local cur = cam.CFrame
			local lx, ly, lz = lastCamCF.LookVector.X, lastCamCF.LookVector.Y, lastCamCF.LookVector.Z
			local pitchBack = CFrame.lookAt(cur.Position, cur.Position + Vector3.new(lx, ly, lz))
			cam.CFrame = cur:Lerp(pitchBack, 0.35)
		end
	end
	lastCamCF = cam.CFrame
end

local sizeSaved = {}
local function sizeApply(part, size)
	if not part then return end
	if not sizeSaved[part] then
		local rec = { size = part.Size }
		local okM, mv = pcall(function() return part.Massless end)
		if okM then rec.mass = mv end
		local okC, cv = pcall(function() return part.CanCollide end)
		if okC then rec.coll = cv end
		sizeSaved[part] = rec
	end
	local want = Vector3.new(size, size, size)
	if part.Size ~= want then
		part.Size = want
		pcall(function() part.Massless = true end)
		pcall(function() part.CanCollide = false end)
	end
end
local function sizeRestoreAll()
	for part, rec in pairs(sizeSaved) do
		if part and part.Parent then
			pcall(function() part.Size = rec.size end)
			if rec.mass ~= nil then pcall(function() part.Massless = rec.mass end) end
			if rec.coll ~= nil then pcall(function() part.CanCollide = rec.coll end) end
		end
	end
	sizeSaved = {}
end

local function hitboxStep()
	if not S.Hitbox then return end
	refreshCache(false)
	for _, ce in ipairs(cache.list) do
		if S.HitboxPart == "両方" then
			if ce.head then sizeApply(ce.head, S.HitboxSize) end
			sizeApply(ce.hrp, S.HitboxSize)
		elseif S.HitboxPart == "胸" then
			sizeApply(ce.hrp, S.HitboxSize)
		else
			sizeApply(ce.head or ce.hrp, S.HitboxSize)
		end
	end
end

local function knifeEquipped()
	if toolIsKnife(equippedTool()) then return true end
	local char = LP.Character
	if char then
		local okW, w = pcall(function() return char:GetAttribute("EquippedWeaponId") end)
		if okW and w == "Knife" then return true end
	end
	return false
end

local lastKnife = 0
local function knifeStep(now)
	if not S.Knife then return end
	if not knifeEquipped() then return end
	local _, _, myHrp = myChar()
	if not myHrp then return end
	refreshCache(false)
	for _, ce in ipairs(cache.list) do
		if ce.dist <= S.KnifeRange then
			if S.WallCheck and not losClear(myHrp.Position, ce.char, ce.hrp) then continue end
			if now - lastKnife >= 0.28 then
				lastKnife = now
				local cam = Workspace.CurrentCamera
				if cam then
					local goal = CFrame.lookAt(cam.CFrame.Position, ce.hrp.Position)
					cam.CFrame = goal
				end
				fireOnce()
			end
			return
		end
	end
end

local espPool = {}
S._espPool = espPool
S._drawTotal = function() return V5.draw end
local function newDraw(kind)
	local ok, d = pcall(function() return Drawing.new(kind) end)
	if ok and d then V5.draw += 1 return d end
	return nil
end
local function espDeg()
	if V5.draw >= 235 then return 3 end
	if V5.draw >= 210 then return 2 end
	if V5.draw >= 180 then return 1 end
	return 0
end
S._espDeg = espDeg
local function espCreate()
	local deg = espDeg()
	local e = { lines = {}, outlines = {}, texts = {}, deg = deg }
	for i = 1, 8 do e.outlines[i] = newDraw("Line") end
	for i = 1, 8 do e.lines[i] = newDraw("Line") end
	e.hpBg = newDraw("Square")
	e.hpFg = newDraw("Square")
	e.name = newDraw("Text")
	e.info = newDraw("Text")
	e.dot = newDraw("Circle")
	if deg < 1 then e.arrow = newDraw("Triangle") end
	return e
end
local function espHide(e)
	if not e or e._hidden then return end
	e._hidden = true
	e._gx = nil
	for _, l in ipairs(e.outlines) do if l then l.Visible = false end end
	for _, l in ipairs(e.lines) do if l then l.Visible = false end end
	if e.hpBg then e.hpBg.Visible = false end
	if e.hpFg then e.hpFg.Visible = false end
	if e.name then e.name.Visible = false end
	if e.info then e.info.Visible = false end
	if e.dot then e.dot.Visible = false end
	if e.arrow then e.arrow.Visible = false end
end
local function espRemove(p)
	local e = espPool[p]
	if not e then return end
	espPool[p] = nil
	local n = 0
	for _, l in ipairs(e.outlines) do if l then n += 1 end end
	for _, l in ipairs(e.lines) do if l then n += 1 end end
	for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "dot", "arrow" }) do if e[k] then n += 1 end end
	V5.draw = math.max(0, V5.draw - n)
	for _, l in ipairs(e.outlines) do if l then pcall(function() l:Remove() end) end end
	for _, l in ipairs(e.lines) do if l then pcall(function() l:Remove() end) end end
	for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "dot", "arrow" }) do
		if e[k] then pcall(function() e[k]:Remove() end) end
	end
end

local function hpColor(pct)
	if pct > 0.55 then return COL_HP_HI end
	if pct > 0.28 then return COL_HP_MID end
	return COL_HP_LOW
end

local visMap = {}
local function espStep()
	V5.espFrame = (V5.espFrame or 0) + 1
	if not S.Esp then
		if V5.espFrame % 30 == 0 then for _, e in pairs(espPool) do espHide(e) end end
		return
	end
	if V5.espFrame % 2 == 0 then return end
	local textTick = (V5.espFrame % 6 == 1)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	refreshCache(false)
	local vp = cam.ViewportSize
	if #cache.list > 0 then
		for _ = 1, 2 do
			V5.visCursor = ((V5.visCursor or 0) % #cache.list) + 1
			local ce = cache.list[V5.visCursor]
			if ce then visMap[ce.p] = losClear(cam.CFrame.Position, ce.char, ce.head or ce.hrp) end
		end
	end
	local seen = {}
	for _, ce in ipairs(cache.list) do
		local p, hum, hrp = ce.p, ce.hum, ce.hrp
		if ce.dist <= S.EspMax then
			seen[p] = true
			local e = espPool[p]
			if not e and V5.draw + 23 <= 260 then e = espCreate() espPool[p] = e end
			if not e then seen[p] = nil end
			if e then
			local head = ce.head
			local culled = false
			if not S.EspArrow then
				local cp = cam.CFrame.Position
				local lv = cam.CFrame.LookVector
				local dx = hrp.Position.X - cp.X
				local dy = hrp.Position.Y - cp.Y
				local dz = hrp.Position.Z - cp.Z
				culled = (dx * lv.X + dy * lv.Y + dz * lv.Z) < 0
			end
			local top, bot, mid, onTop, onBot = nil, nil, nil, false, false
			if not culled then
				local topPos = head and (head.Position + Vector3.new(0, 0.9, 0)) or (hrp.Position + Vector3.new(0, 3.4, 0))
				local botPos = hrp.Position - Vector3.new(0, 3.1, 0)
				top, onTop = cam:WorldToViewportPoint(topPos)
				bot, onBot = cam:WorldToViewportPoint(botPos)
				if S.EspArrow then mid = cam:WorldToViewportPoint(hrp.Position) end
			end
			local onScreenBox = (not culled) and onTop and onBot and bot.Y > top.Y
			if not onScreenBox and S.EspArrow and e.arrow then
				espHide(e)
				local cx, cy = vp.X / 2, vp.Y / 2
				local dx, dy = mid.X - cx, mid.Y - cy
				local m = math.sqrt(dx * dx + dy * dy)
				if m > 1 then
					local ux, uy = dx / m, dy / m
					local r = math.min(vp.X, vp.Y) * 0.42
					local px, py = cx + ux * r, cy + uy * r
					e.arrow.Visible = true
					e.arrow.Filled = true
					e.arrow.Color = visMap[p] and S.EspVisColor or S.EspColor
					e.arrow.PointA = Vector2.new(px + ux * 15, py + uy * 15)
					e.arrow.PointB = Vector2.new(px - uy * 8, py + ux * 8)
					e.arrow.PointC = Vector2.new(px + uy * 8, py - ux * 8)
				end
			elseif onScreenBox then
				if e.arrow then e.arrow.Visible = false end
				local h = bot.Y - top.Y
				local w = h * 0.52
				local x = top.X - w / 2
				local y = top.Y
				local visible = visMap[p]
				if visible == nil then visible = false end
				local col = visible and S.EspVisColor or S.EspColor
				local effHp, effMax = effHpOf(ce.char, hum)
				local pct = math.clamp(effHp / effMax, 0, 1)
				local visSig = (S.EspHp and 1 or 0) + (S.EspName and 2 or 0) + (S.EspDot and 4 or 0) + ((S.EspDist or S.EspWeapon or S.EspAgent) and 8 or 0)
				local geoSame = e._gx == x and e._gy == y and e._gw == w and e._gh == h and e._gcol == col and e._gthick == S.EspThick and e._gpct == pct and e._gvis == visSig
				if not geoSame then
					e._hidden = false
					e._gx, e._gy, e._gw, e._gh, e._gcol, e._gthick, e._gpct, e._gvis = x, y, w, h, col, S.EspThick, pct, visSig
					local segs = cornerSegsInto(segBuf, x, y, w, h)
					for i = 1, 8 do
						local o, l = e.outlines[i], e.lines[i]
						local sg = segs[i]
						if o then
							o.Visible = true o.Thickness = S.EspThick + 2 o.Color = COL_BLACK o.Transparency = 0.9
							o.From = Vector2.new(sg[1], sg[2]) o.To = Vector2.new(sg[3], sg[4])
						end
						if l then
							l.Visible = true l.Thickness = S.EspThick l.Color = col l.Transparency = 1
							l.From = Vector2.new(sg[1], sg[2]) l.To = Vector2.new(sg[3], sg[4])
						end
					end
					if e.hpBg and S.EspHp then
						e.hpBg.Filled = true e.hpBg.Color = COL_BLACK e.hpBg.Transparency = 0.85
						e.hpBg.Position = Vector2.new(x - 7, y - 1) e.hpBg.Size = Vector2.new(4, h + 2)
					end
					if e.hpFg and S.EspHp then
						local fh = h * pct
						e.hpFg.Filled = true e.hpFg.Color = hpColor(pct) e.hpFg.Transparency = 1
						e.hpFg.Position = Vector2.new(x - 6, y + (h - fh)) e.hpFg.Size = Vector2.new(2, math.max(1, fh))
					end
					if e.name and S.EspName then
						e.name.Size = 13 e.name.Center = true e.name.Outline = true
						e.name.Color = COL_WHITE
						e.name.Position = Vector2.new(x + w / 2, y - 18)
					end
					if e.info and (S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent) then
						e.info.Size = 12 e.info.Center = true e.info.Outline = true
						e.info.Color = COL_INFO
						e.info.Position = Vector2.new(x + w / 2, y + h + 3)
					end
					if e.dot and S.EspDot and head then
						e.dot.Position = Vector2.new(top.X, top.Y + h * 0.15)
						e.dot.Radius = math.max(2, h * 0.035)
						e.dot.Thickness = 1 e.dot.Filled = false
						e.dot.Color = col
					end
				end
				if not geoSame then
					if e.hpBg then e.hpBg.Visible = S.EspHp end
					if e.hpFg then e.hpFg.Visible = S.EspHp end
					if e.name then e.name.Visible = S.EspName end
					if e.info then e.info.Visible = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent end
					if e.dot then e.dot.Visible = S.EspDot and head ~= nil and ce.dist <= 400 end
				end
				if e.name then
					if S.EspName and textTick then e.name.Text = p.DisplayName end
				end
				if e.info then
					local showInfo = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent
					if showInfo and textTick then
						local parts = {}
						local lh = lastHitFor(p)
						if lh then parts[#parts + 1] = "-" .. tostring(math.floor(lh.dmg)) end
						if S.EspHp then parts[#parts + 1] = tostring(math.floor(effHp)) end
						if S.EspDist then parts[#parts + 1] = tostring(math.floor(ce.dist)) .. "m" end
						if S.EspWeapon and ce.dist <= 300 and e.deg < 3 then
							local wname = weaponOf(ce.char)
							if wname then parts[#parts + 1] = wname end
						end
						if S.EspAgent and ce.dist <= 300 and e.deg < 2 then
							local ag = p:GetAttribute("Agent")
							if type(ag) == "string" and ag ~= "" then parts[#parts + 1] = ag end
						end
						e.info.Text = table.concat(parts, "  ")
					end
				end
			else
				espHide(e)
			end
			end
		end
	end
	for p, e in pairs(espPool) do
		if not seen[p] then espHide(e) end
	end
end

local flyUp, flyDown = false, false
local function flySet(on)
	if on then return end
	local _, _, hrp = myChar()
	if hrp then pcall(function() hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end) end
end

local function flyStep()
	if not S.Fly then return end
	local _, hum, hrp = myChar()
	if not hrp or not hum then return end
	local cam = Workspace.CurrentCamera
	local dir = hum.MoveDirection
	local vel = Vector3.new(0, 0, 0)
	if cam and dir and dir.Magnitude > 0.1 then
		local fwd = cam.CFrame.LookVector
		local right = cam.CFrame.RightVector
		local mv = (fwd * -dir.Z) + (right * dir.X)
		if mv.Magnitude > 0.1 then vel = mv.Unit * S.FlySpeed end
	end
	local y = 0
	if flyUp then y += S.FlySpeed * 0.85 end
	if flyDown then y -= S.FlySpeed * 0.85 end
	hrp.AssemblyLinearVelocity = Vector3.new(vel.X, y, vel.Z)
end

local lastSafe = nil
local noclipSaved = {}
local function moveStep(now)
	local _, hum, hrp = myChar()
	if not hum or not hrp then return end
	if S.Bhop and firing then
		local st = nil
		pcall(function() st = hum.FloorMaterial end)
		if st and st ~= Enum.Material.Air then
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
		end
	end
	if hrp.Position.Y > -20 then
		if not lastSafe or (hrp.Position - lastSafe.Position).Magnitude > 4 or hrp.Position.Y > lastSafe.Position.Y then
			lastSafe = hrp.CFrame
		end
	end
	if S.AntiVoid and hrp.Position.Y < -60 and lastSafe then
		hrp.CFrame = lastSafe + Vector3.new(0, 4, 0)
		hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	end
	if S.NoClip then
		local char = LP.Character
		if char then
			for _, v in ipairs(char:GetDescendants()) do
				if v:IsA("BasePart") then
					if noclipSaved[v] == nil then noclipSaved[v] = v.CanCollide end
					if v.CanCollide then v.CanCollide = false end
				end
			end
		end
	elseif next(noclipSaved) ~= nil then
		for part, cv in pairs(noclipSaved) do
			if part and part.Parent then pcall(function() part.CanCollide = cv end) end
		end
		noclipSaved = {}
	end
end

local optSaved = nil
local function optSet(on)
	if on then
		if optSaved then return end
		optSaved = {}
		local function rec(obj, prop)
			local ok, v = pcall(function() return obj[prop] end)
			if ok then optSaved[#optSaved + 1] = { obj, prop, v } end
		end
		rec(Lighting, "GlobalShadows")
		rec(Lighting, "FogEnd")
		rec(Lighting, "Brightness")
		Lighting.GlobalShadows = false
		if S.OptLevel ~= "軽" then
			pcall(function() Lighting.FogEnd = 9e9 end)
			for _, v in ipairs(Workspace:GetDescendants()) do
				if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") then
					rec(v, "Enabled")
					v.Enabled = false
				elseif S.OptLevel == "強" and (v:IsA("Decal") or v:IsA("Texture")) then
					rec(v, "Transparency")
					v.Transparency = 1
				end
			end
		end
		rec(Workspace, "StreamingEnabled")
		pcall(function() Workspace.StreamingEnabled = false end)
	else
		if optSaved then
			for _, r in ipairs(optSaved) do
				pcall(function() r[1][r[2]] = r[3] end)
			end
			optSaved = nil
		end
	end
end

local CFG_KEYS = {
	"AimFov", "AimPart", "AimPred", "PredAccel", "TeamCheck", "WallCheck", "SpawnGuard", "FovCircle", "TargetPriority",
	"Silent", "SilentHit", "SilentAngle", "SilentAssist", "Trigger", "TriggerDelay", "TriggerRange", "Rapid", "RapidRate", "RapidAuto", "NoRecoil", "NoSpread",
	"Hitbox", "HitboxSize", "HitboxPart", "Knife", "KnifeRange", "AutoFire", "Hitmark", "Aimbot", "AimSmooth",
	"Esp", "EspName", "EspHp", "EspDist", "EspWeapon", "EspDot", "EspAgent", "EspArrow", "EspMax", "EspThick",
	"InfJump", "Fly", "FlySpeed", "Bhop", "AntiVoid", "NoClip",
	"CamFovOn", "CamFov", "Cross", "Status", "Opt", "OptLevel", "FpsCap",
}
local CFG_FILE = "fearless_config.json"
local function saveConfig()
	if type(writefile) ~= "function" then return false end
	local data = {}
	for _, k in ipairs(CFG_KEYS) do data[k] = S[k] end
	local ok, json = pcall(function() return game:GetService("HttpService"):JSONEncode(data) end)
	if not ok or not json then return false end
	local ok2 = pcall(function() writefile(CFG_FILE, json) end)
	return ok2
end
local function loadConfig()
	if type(readfile) ~= "function" or type(isfile) ~= "function" then return false end
	local ok, exists = pcall(function() return isfile(CFG_FILE) end)
	if not ok or not exists then return false end
	local ok2, data = pcall(function()
		return game:GetService("HttpService"):JSONDecode(readfile(CFG_FILE))
	end)
	if not ok2 or type(data) ~= "table" then return false end
	for _, k in ipairs(CFG_KEYS) do
		local v = data[k]
		if v ~= nil and type(v) == type(S[k]) then S[k] = v end
	end
	return true
end
S._saveConfig = saveConfig
S._loadConfig = loadConfig

local FLAG2KEY = {
	fc_aim_fov = "AimFov", fc_fovc = "FovCircle", fc_aim_part = "AimPart", fc_aim_prio = "TargetPriority",
	fc_aim_pred = "AimPred", fc_pred_accel = "PredAccel", fc_aimbot = "Aimbot", fc_aim_smooth = "AimSmooth", fc_team = "TeamCheck",
	fc_wall = "WallCheck", fc_spawnguard = "SpawnGuard", fc_silent = "Silent", fc_silent_hit = "SilentHit",
	fc_silent_angle = "SilentAngle", fc_silent_assist = "SilentAssist",
	fc_trigger = "Trigger", fc_trig_delay = "TriggerDelay", fc_autofire = "AutoFire", fc_hitmark = "Hitmark",
	fc_rapid = "Rapid", fc_rapid_rate = "RapidRate", fc_rapid_auto = "RapidAuto", fc_norecoil = "NoRecoil", fc_nospread = "NoSpread",
	fc_hb = "Hitbox", fc_hb_size = "HitboxSize", fc_hb_part = "HitboxPart", fc_knife = "Knife",
	fc_knife_range = "KnifeRange", fc_esp = "Esp", fc_esp_name = "EspName", fc_esp_hp = "EspHp",
	fc_esp_dist = "EspDist", fc_esp_weapon = "EspWeapon", fc_esp_agent = "EspAgent", fc_esp_dot = "EspDot",
	fc_esp_arrow = "EspArrow", fc_esp_thick = "EspThick", fc_esp_max = "EspMax", fc_fly = "Fly",
	fc_fly_speed = "FlySpeed", fc_noclip = "NoClip", fc_infjump = "InfJump", fc_bhop = "Bhop",
	fc_antivoid = "AntiVoid", fc_camfov_on = "CamFovOn", fc_camfov = "CamFov", fc_cross = "Cross",
	fc_status = "Status", fc_opt = "Opt", fc_opt_level = "OptLevel", fc_fpscap = "FpsCap",
}
local elemByFlag = {}
local function regElem(obj, flag)
	if obj and flag then elemByFlag[flag] = obj end
	return obj
end
local function applyLoadedSideEffects()
	if S.Silent then installSilent() end
	if S.Fly then
		flySet(true)
		if upBtn then upBtn.Visible = true end
		if downBtn then downBtn.Visible = true end
	end
	if S.Opt then optSet(true) end
	if fpsCapApply then fpsCapApply() end
end
local function syncConfigUI()
	for flag, key in pairs(FLAG2KEY) do
		local obj = elemByFlag[flag]
		local v = S[key]
		if obj and v ~= nil then
			pcall(function() obj:Set(v, true) end)
		end
	end
	applyLoadedSideEffects()
end
S._syncConfigUI = syncConfigUI
local function loadAndSync()
	if not loadConfig() then return false end
	syncConfigUI()
	return true
end
S._loadAndSync = loadAndSync

fpsCapApply = function()
	if type(setfpscap) ~= "function" then return end
	local map = { ["無制限"] = 999, ["120"] = 120, ["60"] = 60, ["30"] = 30 }
	local v = map[S.FpsCap]
	if v then pcall(function() setfpscap(v) end) end
end

local touchGui = nil
local fbGui = nil
local uiGuiRef = nil
local uiBtn = nil
local function toggleUI()
	if uiGuiRef then
		local ok = pcall(function() uiGuiRef.Enabled = not uiGuiRef.Enabled end)
		if ok then return end
	end
	if fbGui then pcall(function() fbGui.Enabled = not fbGui.Enabled end) end
end
S._toggleUI = toggleUI

local function buildTouch()
	if touchGui then
		local okP, par = pcall(function() return touchGui.Parent end)
		if okP and par then return end
	end
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	touchGui = Instance.new("ScreenGui")
	touchGui.Name = "ag" .. tostring(math.random(10000, 99999))
	touchGui.ResetOnSpawn = false
	touchGui.DisplayOrder = 50
	local function mkBtn(txt, pos, size)
		local b = Instance.new("TextButton")
		b.Text = txt
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
		b.BackgroundTransparency = 0.35
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = 14
		b.AutoButtonColor = true
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		b.Parent = touchGui
		return b
	end
	upBtn = mkBtn("↑", UDim2.new(1, -86, 1, -300), UDim2.new(0, 52, 0, 52))
	downBtn = mkBtn("↓", UDim2.new(1, -160, 1, -210), UDim2.new(0, 52, 0, 52))
	upBtn.Visible = false
	downBtn.Visible = false
	upBtn.InputBegan:Connect(function() flyUp = true end)
	upBtn.InputEnded:Connect(function() flyUp = false end)
	downBtn.InputBegan:Connect(function() flyDown = true end)
	downBtn.InputEnded:Connect(function() flyDown = false end)
	uiBtn = mkBtn("UI", UDim2.new(0, 10, 0.5, -23), UDim2.new(0, 46, 0, 46))
	uiBtn.BackgroundTransparency = 0.25
	S._uiBtn = uiBtn
	local dragIn, dragStartPos, dragStartBtn, dragMoved = nil, nil, nil, false
	uiBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragIn = input
			dragStartPos = input.Position
			dragStartBtn = uiBtn.Position
			dragMoved = false
		end
	end)
	conn(UIS.InputChanged, function(input)
		if dragIn and input == dragIn and dragStartPos then
			local d = input.Position - dragStartPos
			if math.abs(d.X) + math.abs(d.Y) > 10 then dragMoved = true end
			if dragMoved and dragStartBtn then
				uiBtn.Position = UDim2.new(dragStartBtn.X.Scale, dragStartBtn.X.Offset + d.X, dragStartBtn.Y.Scale, dragStartBtn.Y.Offset + d.Y)
			end
		end
	end)
	conn(UIS.InputEnded, function(input)
		if dragIn and input == dragIn then
			if not dragMoved then toggleUI() end
			dragIn = nil
			dragStartPos = nil
			dragStartBtn = nil
		end
	end)
	touchGui.Parent = pg
end
pcall(buildTouch)

local FEAT = {}
local function buildFallbackUI()
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	fbGui = Instance.new("ScreenGui")
	fbGui.Name = "agfb" .. tostring(math.random(10000, 99999))
	fbGui.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 240, 0, 420)
	frame.Position = UDim2.new(0, 12, 0.5, -210)
	frame.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	frame.BackgroundTransparency = 0.12
	frame.Parent = fbGui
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
	local function addToggle(txt, get, set)
		local b = Instance.new("TextButton")
		b.Text = txt .. ": " .. (get() and "ON" or "OFF")
		b.Size = UDim2.new(1, -8, 0, 30)
		b.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = 13
		b.Parent = frame
		b.Activated:Connect(function()
			set(not get())
			b.Text = txt .. ": " .. (get() and "ON" or "OFF")
		end)
		return b
	end
	addToggle("サイレント（弾だけ当てる）", function() return S.Silent end, function(v) S.Silent = v if v then installSilent() end end)
	addToggle("カメラで狙う", function() return S.Aimbot end, function(v) S.Aimbot = v end)
	addToggle("加速も予測する", function() return S.PredAccel end, function(v) S.PredAccel = v end)
	addToggle("照準が合ったら自動で撃つ", function() return S.Trigger end, function(v) S.Trigger = v end)
	addToggle("連射を速くする", function() return S.Rapid end, function(v) S.Rapid = v end)
	addToggle("武器に合わせて自動", function() return S.RapidAuto end, function(v) S.RapidAuto = v end)
	addToggle("撃つ時の反動をなくす", function() return S.NoRecoil end, function(v) S.NoRecoil = v if not v then recoilApply(false) end end)
	addToggle("敵の当たり判定を大きくする", function() return S.Hitbox end, function(v) S.Hitbox = v if not v then sizeRestoreAll() end end)
	addToggle("近くの敵を自動で斬る", function() return S.Knife end, function(v) S.Knife = v end)
	addToggle("敵を表示（ESP）", function() return S.Esp end, function(v) S.Esp = v end)
	addToggle("空を飛ぶ", function() return S.Fly end, function(v) S.Fly = v flySet(v) if upBtn then upBtn.Visible = v end if downBtn then downBtn.Visible = v end end)
	addToggle("壁をすり抜ける", function() return S.NoClip end, function(v) S.NoClip = v end)
	addToggle("ずっとジャンプできる", function() return S.InfJump end, function(v) S.InfJump = v end)
	local ub = Instance.new("TextButton")
	ub.Text = "終了する"
	ub.Size = UDim2.new(1, -8, 0, 30)
	ub.BackgroundColor3 = Color3.fromRGB(90, 30, 30)
	ub.TextColor3 = Color3.fromRGB(255, 255, 255)
	ub.TextSize = 13
	ub.Parent = frame
	ub.Activated:Connect(function() S.Unload() end)
	fbGui.Parent = pg
end

local function buildOsageUI()
	local Window = OSAGE:CreateWindow({ Title = "FEARLESS", Subtitle = "OSAGE UI", ToggleKey = "RightShift" })
	pcall(function() uiGuiRef = Window.Gui end)
	local TabCombat = Window:Tab("戦闘")
	TabCombat:Section("サイレント")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("サイレント（弾だけ当てる）", { Flag = "fc_silent", Default = false, Desc = "カメラを動かさず、撃った弾の向きだけを狙ってる敵に合わせる", Callback = function(v) S.Silent = v if v then installSilent() end end }), "fc_silent")
	regElem(TabCombat:Slider("当てる確率", { Flag = "fc_silent_hit", Min = 10, Max = 100, Default = 90, Suffix = " %", Desc = "弾を敵に合わせる確率。100%で全部合わせる", Callback = function(v) S.SilentHit = v end }), "fc_silent_hit")
	regElem(TabCombat:Slider("曲げる最大の角度", { Flag = "fc_silent_angle", Min = 5, Max = 90, Default = 25, Suffix = "°", Desc = "弾の向きを変える最大の角度。大きくしすぎるとサーバーにバレやすい", Callback = function(v) S.SilentAngle = v end }), "fc_silent_angle")
	regElem(TabCombat:Toggle("角度オーバー時はカメラで寄せる", { Flag = "fc_silent_assist", Default = true, Desc = "敵が遠くて弾だけでは届かない時、カメラを少し動かして近づける", Callback = function(v) S.SilentAssist = v end }), "fc_silent_assist")
	regElem(TabCombat:Slider("狙う範囲", { Flag = "fc_aim_fov", Min = 40, Max = 500, Default = 170, Suffix = " px", Desc = "画面の真ん中からこの範囲にいる敵だけを狙う", Callback = function(v) S.AimFov = v end }), "fc_aim_fov")
	regElem(TabCombat:Toggle("範囲の円を出す", { Flag = "fc_fovc", Default = true, Desc = "円の色で分かる。灰色=この機能が切れてる、白=狙える敵がいない、赤=敵を狙ってる", Callback = function(v) S.FovCircle = v end }), "fc_fovc")
	regElem(TabCombat:Dropdown("狙う場所", { Flag = "fc_aim_part", Options = { "頭", "胸", "中心" }, Default = "頭", Callback = function(v) S.AimPart = v end }), "fc_aim_part")
	regElem(TabCombat:Dropdown("狙う敵の決め方", { Flag = "fc_aim_prio", Options = { "画面中央", "近い順", "体力低い順", "とどめ優先" }, Default = "画面中央", Callback = function(v) S.TargetPriority = v end }), "fc_aim_prio")
	regElem(TabCombat:Slider("移動予測", { Flag = "fc_aim_pred", Min = 0, Max = 30, Default = 10, Desc = "走ってる敵の少し先を狙う強さ", Callback = function(v) S.AimPred = v end }), "fc_aim_pred")
	regElem(TabCombat:Toggle("加速も予測する", { Flag = "fc_pred_accel", Default = false, Desc = "敵が速くなったり遅くなったりする動きも先読みする。よく分からなければ切でいい", Callback = function(v) S.PredAccel = v end }), "fc_pred_accel")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("壁の裏は狙わない", { Flag = "fc_wall", Default = true, Desc = "壁の裏にいる敵は狙わない。狙う場所が壁で隠れてたら別の場所を狙う", Callback = function(v) S.WallCheck = v end }), "fc_wall")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("味方は狙わない", { Flag = "fc_team", Default = true, Desc = "味方を間違えて狙わない", Callback = function(v) S.TeamCheck = v end }), "fc_team")
	regElem(TabCombat:Toggle("生まれた直後の敵は狙わない", { Flag = "fc_spawnguard", Default = true, Desc = "生まれた直後で無敵の敵は狙わない", Callback = function(v) S.SpawnGuard = v end }), "fc_spawnguard")
	TabCombat:Section("カメラエイム")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("カメラで狙う", { Flag = "fc_aimbot", Default = false, Desc = "カメラが自動で敵のほうを向く", Callback = function(v) S.Aimbot = v end }), "fc_aimbot")
	regElem(TabCombat:Slider("カメラの動きの速さ", { Flag = "fc_aim_smooth", Min = 3, Max = 100, Default = 30, Suffix = " %", Desc = "大きいほどカメラが速く敵のほうを向く", Callback = function(v) S.AimSmooth = v end }), "fc_aim_smooth")
	TabCombat:Section("発射")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("照準が合ったら自動で撃つ", { Flag = "fc_trigger", Default = false, Desc = "照準が敵に合った瞬間に自動で撃つ。ゲームの設定でオートファイアが入ってる時はそっちが撃つ", Callback = function(v) S.Trigger = v end }), "fc_trigger")
	regElem(TabCombat:Slider("撃つまでの遅れ", { Flag = "fc_trig_delay", Min = 0, Max = 300, Default = 30, Suffix = " ms", Desc = "照準が合ってから撃つまでの待ち時間", Callback = function(v) S.TriggerDelay = v end }), "fc_trig_delay")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("ロックしたら自動で撃つ", { Flag = "fc_autofire", Default = false, Desc = "狙ってる敵がいる間、自動で撃ち続ける。ゲームのオートファイアが入ってる時はそっちが撃つ", Callback = function(v) S.AutoFire = v end }), "fc_autofire")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("連射を速くする", { Flag = "fc_rapid", Default = false, Desc = "撃つボタンを押してる間、短い間隔で撃ち続ける", Callback = function(v) S.Rapid = v end }), "fc_rapid")
	regElem(TabCombat:Slider("連射の間隔", { Flag = "fc_rapid_rate", Min = 30, Max = 200, Default = 45, Suffix = " ms", Desc = "撃ってから次に撃つまでの間隔。短いほど速い", Callback = function(v) S.RapidRate = v end }), "fc_rapid_rate")
	regElem(TabCombat:Toggle("武器に合わせて自動", { Flag = "fc_rapid_auto", Default = true, Desc = "持ってる武器に合わせて連射の間隔を自動で決める。間隔の数字は目安", Callback = function(v) S.RapidAuto = v end }), "fc_rapid_auto")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("当たったら印を出す", { Flag = "fc_hitmark", Default = true, Desc = "弾が当たった時に照準の所に印を出す。当てた相手が倒れたら赤く大きく出す", Callback = function(v) S.Hitmark = v end }), "fc_hitmark")
	TabCombat:Section("武器")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("撃つ時の反動をなくす", { Flag = "fc_norecoil", Default = false, Desc = "撃った時に銃が跳ねるのをなくす", Callback = function(v) S.NoRecoil = v if not v then recoilApply(false) end end }), "fc_norecoil")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("弾のバラつきをなくす", { Flag = "fc_nospread", Default = false, Desc = "弾がバラバラに飛ぶのをなくす", Callback = function(v) S.NoSpread = v if not v then recoilApply(false) end end }), "fc_nospread")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("敵の当たり判定を大きくする", { Flag = "fc_hb", Default = false, Desc = "敵に弾が当たりやすくなる。ただし大きさはサーバーにも送られるので、バレる可能性があるので注意", Callback = function(v) S.Hitbox = v if not v then sizeRestoreAll() end end }), "fc_hb")
	regElem(TabCombat:Slider("当たり判定の大きさ", { Flag = "fc_hb_size", Min = 2, Max = 10, Default = 4, Decimals = 1, Callback = function(v) S.HitboxSize = v end }), "fc_hb_size")
	regElem(TabCombat:Dropdown("大きくする場所", { Flag = "fc_hb_part", Options = { "頭", "胸", "両方" }, Default = "頭", Callback = function(v) S.HitboxPart = v end }), "fc_hb_part")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("近くの敵を自動で斬る", { Flag = "fc_knife", Default = false, Desc = "ナイフを持ってる時、近くの敵を自動で斬る", Callback = function(v) S.Knife = v end }), "fc_knife")
	regElem(TabCombat:Slider("斬る範囲", { Flag = "fc_knife_range", Min = 6, Max = 25, Default = 14, Suffix = " studs", Desc = "この距離に敵が入ったら斬る", Callback = function(v) S.KnifeRange = v end }), "fc_knife_range")

	local TabEsp = Window:Tab("ESP")
	FEAT[#FEAT + 1] = regElem(TabEsp:Toggle("敵を表示（ESP）", { Flag = "fc_esp", Default = false, Desc = "敵の場所に枠を出す。壁の裏の敵は赤、見えてる敵は緑", Callback = function(v) S.Esp = v if not v then for _, e in pairs(espPool) do espHide(e) end end end }), "fc_esp")
	TabEsp:Section("表示項目")
	regElem(TabEsp:Toggle("名前", { Flag = "fc_esp_name", Default = true, Callback = function(v) S.EspName = v end }), "fc_esp_name")
	regElem(TabEsp:Toggle("体力", { Flag = "fc_esp_hp", Default = true, Desc = "体力のバーと数字を出す。シールド分も入れた数字", Callback = function(v) S.EspHp = v end }), "fc_esp_hp")
	regElem(TabEsp:Toggle("距離", { Flag = "fc_esp_dist", Default = true, Callback = function(v) S.EspDist = v end }), "fc_esp_dist")
	regElem(TabEsp:Toggle("武器名", { Flag = "fc_esp_weapon", Default = true, Callback = function(v) S.EspWeapon = v end }), "fc_esp_weapon")
	regElem(TabEsp:Toggle("エージェント名も出す", { Flag = "fc_esp_agent", Default = false, Callback = function(v) S.EspAgent = v end }), "fc_esp_agent")
	regElem(TabEsp:Toggle("頭に点を出す", { Flag = "fc_esp_dot", Default = true, Callback = function(v) S.EspDot = v end }), "fc_esp_dot")
	FEAT[#FEAT + 1] = regElem(TabEsp:Toggle("画面の外の敵を矢印で出す", { Flag = "fc_esp_arrow", Default = false, Desc = "画面の外にいる敵の方向を、画面のはしに矢印で出す", Callback = function(v) S.EspArrow = v end }), "fc_esp_arrow")
	TabEsp:Section("見た目")
	regElem(TabEsp:Slider("線の太さ", { Flag = "fc_esp_thick", Min = 1, Max = 4, Default = 2, Callback = function(v) S.EspThick = v end }), "fc_esp_thick")
	regElem(TabEsp:Slider("最大距離", { Flag = "fc_esp_max", Min = 100, Max = 2000, Default = 900, Suffix = " studs", Desc = "この距離より遠い敵は出さない", Callback = function(v) S.EspMax = v end }), "fc_esp_max")
	regElem(TabEsp:ColorPicker("壁の裏の時の色", { Flag = "fc_esp_color", Default = Color3.fromRGB(255, 70, 70), Callback = function(v) S.EspColor = v end }), "fc_esp_color")
	regElem(TabEsp:ColorPicker("見えてる時の色", { Flag = "fc_esp_viscolor", Default = Color3.fromRGB(80, 255, 120), Callback = function(v) S.EspVisColor = v end }), "fc_esp_viscolor")

	local TabMove = Window:Tab("移動")
	TabMove:Paragraph("速度とジャンプはこのゲーム専用方式のため変更できない")
	FEAT[#FEAT + 1] = regElem(TabMove:Toggle("空を飛ぶ", { Flag = "fc_fly", Default = false, Desc = "空を飛べる。画面の↑↓ボタンで上下に動く", Callback = function(v) S.Fly = v flySet(v) if upBtn then upBtn.Visible = v end if downBtn then downBtn.Visible = v end end }), "fc_fly")
	regElem(TabMove:Slider("飛ぶ速さ", { Flag = "fc_fly_speed", Min = 10, Max = 110, Default = 50, Callback = function(v) S.FlySpeed = v end }), "fc_fly_speed")
	FEAT[#FEAT + 1] = regElem(TabMove:Toggle("壁をすり抜ける", { Flag = "fc_noclip", Default = false, Desc = "壁や床を通り抜けられる", Callback = function(v) S.NoClip = v end }), "fc_noclip")
	FEAT[#FEAT + 1] = regElem(TabMove:Toggle("ずっとジャンプできる", { Flag = "fc_infjump", Default = false, Desc = "ジャンプボタンを押すたびに何回でも跳べる", Callback = function(v) S.InfJump = v end }), "fc_infjump")
	FEAT[#FEAT + 1] = regElem(TabMove:Toggle("着地で自動ジャンプ", { Flag = "fc_bhop", Default = false, Desc = "撃ちながら着地した瞬間に自動でジャンプする", Callback = function(v) S.Bhop = v end }), "fc_bhop")
	FEAT[#FEAT + 1] = regElem(TabMove:Toggle("落ちたら戻る", { Flag = "fc_antivoid", Default = false, Desc = "マップから落ちたら、落ちる前の場所に戻る", Callback = function(v) S.AntiVoid = v end }), "fc_antivoid")
	local TabSys = Window:Tab("設定")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("見える範囲を広げる", { Flag = "fc_camfov_on", Default = false, Desc = "見える範囲を広げて敵を見つけやすくする", Callback = function(v) S.CamFovOn = v if not v then local c = Workspace.CurrentCamera if c then c.FieldOfView = 70 end end end }), "fc_camfov_on")
	regElem(TabSys:Slider("広さ", { Flag = "fc_camfov", Min = 70, Max = 120, Default = 100, Callback = function(v) S.CamFov = v end }), "fc_camfov")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("照準（クロスヘア）を出す", { Flag = "fc_cross", Default = false, Desc = "画面の真ん中に照準を出す", Callback = function(v) S.Cross = v end }), "fc_cross")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("状態を左上に出す", { Flag = "fc_status", Default = false, Desc = "FPSとPingと敵の数と、今狙ってる相手を左上に出す", Callback = function(v) S.Status = v end }), "fc_status")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("軽くする", { Flag = "fc_opt", Default = false, Desc = "影やエフェクトを切って軽くする。切ると元に戻る", Callback = function(v) S.Opt = v optSet(v) end }), "fc_opt")
	regElem(TabSys:Dropdown("軽くする強さ", { Flag = "fc_opt_level", Options = { "軽", "中", "強" }, Default = "中", Callback = function(v) S.OptLevel = v if S.Opt then optSet(false) optSet(true) end end }), "fc_opt_level")
	regElem(TabSys:Dropdown("FPSの上限", { Flag = "fc_fpscap", Options = { "無制限", "120", "60", "30" }, Default = "無制限", Callback = function(v) S.FpsCap = v if fpsCapApply then fpsCapApply() end end }), "fc_fpscap")
	TabSys:Button("設定を保存", function()
		if saveConfig() then if OSAGE then pcall(function() OSAGE:Notify("保存した") end) end
		elseif OSAGE then pcall(function() OSAGE:Notify("保存できない環境") end) end
	end)
	TabSys:Button("設定を読み込む", function()
		if loadAndSync() then if OSAGE then pcall(function() OSAGE:Notify("読み込んだ") end) end
		elseif OSAGE then pcall(function() OSAGE:Notify("設定ファイルが無い") end) end
	end)
	TabSys:Button("全部OFF", function()
		for _, t in ipairs(FEAT) do pcall(function() t:Set(false) end) end
		S.Locked = nil
		if OSAGE then pcall(function() OSAGE:Notify("全部OFFにした") end) end
	end)
	TabSys:Button("サーバーに入り直す", function() pcall(function() TeleportService:Teleport(PLACE_ID, LP) end) end)
	TabSys:Button("終了する", { DoubleClick = true, Callback = function() S.Unload() end })
	TabSys:Paragraph("Fearless Contract専用。撃った弾の進む向きを、狙ってる敵の方向に少しだけ変える仕組み。向きを大きく変えすぎると、サーバーから見たカメラの向きと合わなくてバレやすい。角度は控えめが安全。")
end
pcall(loadConfig)
local uiOk = false
if not FALLBACK then uiOk = pcall(buildOsageUI) end
if not uiOk then pcall(buildFallbackUI) end
pcall(loadAndSync)

local touchFireInput = nil
conn(UIS.InputBegan, function(input, processed)
	if not S.Running then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if os.clock() - synthAt < 0.05 then return end
		firing = true
	elseif input.UserInputType == Enum.UserInputType.Touch then
		local cam = Workspace.CurrentCamera
		if cam and input.Position and input.Position.X > cam.ViewportSize.X * 0.5 then
			local overBtn = false
			for _, b in ipairs({ upBtn, downBtn }) do
				if b and b.Visible and b.AbsolutePosition and b.AbsoluteSize then
					local ap, as = b.AbsolutePosition, b.AbsoluteSize
					if input.Position.X >= ap.X and input.Position.X <= ap.X + as.X and input.Position.Y >= ap.Y and input.Position.Y <= ap.Y + as.Y then overBtn = true break end
				end
			end
			if not overBtn then
				firing = true
				touchFireInput = input
			end
		end
	end
end)
conn(UIS.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if os.clock() - synthAt < 0.05 then return end
		firing = false
	elseif input.UserInputType == Enum.UserInputType.Touch and input == touchFireInput then
		firing = false
		touchFireInput = nil
	end
end)
conn(UIS.JumpRequest, function()
	if not S.Running or not S.InfJump then return end
	local _, hum = myChar()
	if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end)
conn(Players.PlayerRemoving, function(p)
	trackDirty = true
	hookedPlayers[p] = nil
	espRemove(p)
	cache.hp[p] = nil
	visMap[p] = nil
	V5.lastHit[p] = nil
	V5.velEma[p] = nil
	if S.Locked == p then S.Locked = nil end
	if S.Target == p then S.Target = nil end
end)
conn(LP.CharacterAdded, function()
	task.wait(0.5)
	if not S.Running then return end
	pcall(buildTouch)
	if S.Fly then flySet(true) end
end)

local hbAcc, recAcc = 0, 0
conn(RunService.Heartbeat, function(dt)
	if not S.Running then return end
	local now = os.clock()
	xcall(rapidStep, now)
	xcall(knifeStep, now)
	xcall(moveStep, now)
	hbAcc += dt
	if hbAcc >= 0.25 then
		hbAcc = 0
		if S.Hitbox then xcall(hitboxStep) end
	end
	recAcc += dt
	if recAcc >= 0.5 then
		recAcc = 0
		if S.NoRecoil or S.NoSpread then xcall(recoilApply, true) end
		if S.Silent then installSilent() end
		if not fireRemote then pcall(function() resolveRemotes(false) end) end
		if not S._hitConfirmLive then pcall(connectHitConfirm) end
		if upBtn then
			local want = S.Fly
			if upBtn.Visible ~= want then upBtn.Visible = want end
			if downBtn and downBtn.Visible ~= want then downBtn.Visible = want end
		end
	end
end)

local function mainStep(dt)
	V5.los = 0
	xcall(aimStep, dt)
	xcall(noRecoilCamStep)
	xcall(flyStep)
	xcall(espStep)
end
conn(RunService.RenderStepped, function(dt)
	if not S.Running then return end
	if type(dt) ~= "number" or dt <= 0 or dt > 0.5 then dt = 1 / 60 end
	xcall(mainStep, dt)
end)

function S.Unload()
	S.Running = false
	if V5.hookFn and oldNamecall then
		pcall(function()
			local mt = getrawmetatable(game)
			if mt and mt.__namecall == V5.hookFn then
				setreadonly(mt, false)
				mt.__namecall = oldNamecall
				setreadonly(mt, true)
			end
		end)
		V5.hookFn = nil
	end
	for part, cv in pairs(noclipSaved) do
		if part and part.Parent then pcall(function() part.CanCollide = cv end) end
	end
	noclipSaved = {}
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	flySet(false)
	if S.CamFovOn then
		local c = Workspace.CurrentCamera
		if c then pcall(function() c.FieldOfView = 70 end) end
	end
	sizeRestoreAll()
	recoilApply(false)
	optSet(false)
	for p in pairs(espPool) do espRemove(p) end
	if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
	for _, l in ipairs(crossLines) do pcall(function() l:Remove() end) end
	crossLines = {}
	for _, l in ipairs(hitLines) do pcall(function() l:Remove() end) end
	hitLines = {}
	if statusText then pcall(function() statusText:Remove() end) statusText = nil end
	if touchGui then pcall(function() touchGui:Destroy() end) touchGui = nil end
	if fbGui then pcall(function() fbGui:Destroy() end) fbGui = nil end
	pcall(function() OSAGE:Unload() end)
end

if OSAGE then pcall(function() OSAGE:Notify("FEARLESS 読み込み完了") end) end
