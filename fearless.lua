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
	Aimbot = false, AimSmooth = 70, AimFov = 170, AimPart = "胸", AimPred = 10,
	Trigger = false, TriggerDelay = 30, TrigFov = 60,
	Knife = false, KnifeRange = 14,
	Esp = false, EspName = true, EspHp = true, EspDist = true, EspWeapon = true,
	EspSkeleton = false, EspTracer = false, EspHeadDot = false, EspArrow = false, EspAgent = false, EspMaxDist = 900,
	EspTeam = false, EspDir = false, EspWarn = false, EspTextSize = 13,
	CamFovOn = false, CamFov = 100, Cross = false, Status = false, OptLevel = 0,
	Target = nil, Locked = nil,
	_errs = {},
}
genv.__FEARLESS = S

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
local COL_FOV_RED = Color3.fromRGB(255, 60, 60)
local ESP_COL = Color3.fromRGB(255, 70, 70)
local ESP_VIS_COL = Color3.fromRGB(80, 255, 120)
local ESP_THICK = 2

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

local V5 = { los = 0, losA = 0, lockSince = 0, lockSeen = 0, draw = 0, velTrack = {}, lastHit = {}, partOrder = { "頭", "胸", "中心" }, losFilter = {}, smokeF = nil, hitFor = nil, teamCol = Color3.fromRGB(100, 190, 255) }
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

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function smokeFolder()
	local f = V5.smokeF
	if f and f.Parent == Workspace then return f end
	local nf = Workspace:FindFirstChild("Smokes")
	V5.smokeF = nf
	return nf
end

local function isSmokeHit(inst)
	if not inst then return false end
	local sf = V5.smokeF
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

local function losClear(fromPos, targetChar, targetPart, aimPrio)
	if aimPrio then
		V5.losA += 1
		if V5.losA > 10 then return false end
	else
		V5.los += 1
		if V5.los > 8 then return false end
	end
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
	for i = #V5.losFilter, 1, -1 do V5.losFilter[i] = nil end
	local mc = LP.Character
	if mc then V5.losFilter[#V5.losFilter + 1] = mc end
	if targetChar then V5.losFilter[#V5.losFilter + 1] = targetChar end
	local sf = smokeFolder()
	if sf then V5.losFilter[#V5.losFilter + 1] = sf end
	rayParams.FilterDescendantsInstances = V5.losFilter
	local cur = origin
	local remain = dist - 1
	for skip = 0, 3 do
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
S._losClear = losClear
S._smokeFolder = smokeFolder
S._losAUsed = function() return V5.losA end
S._losReset = function() V5.los = 0 V5.losA = 0 end

local function visiblePartOf(char, hum)
	local chosen = S.AimPart
	local first = partFor(char, hum, chosen)
	if first and losClear(nil, char, first, true) then return first, chosen end
	for _, name in ipairs(V5.partOrder) do
		if name ~= chosen then
			local part = partFor(char, hum, name)
			if part and part ~= first and losClear(nil, char, part, true) then
				return part, name
			end
		end
	end
	return nil, nil
end
S._visiblePart = visiblePartOf

local function myChar()
	local c = LP.Character
	if not c then return nil, nil, nil end
	local hum = c:FindFirstChildOfClass("Humanoid")
	local hrp = hum and rootOf(c, hum) or c:FindFirstChild("HumanoidRootPart")
	return c, hum, hrp
end

local function isEnemy(p)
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
	local sv = char:GetAttribute("SpawnImmuneUntil")
	if type(sv) == "number" and sv > serverNow() then return true end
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
	if centerMemoT.v and centerMemoT.cam == cam and centerMemoT.x == vp.X and centerMemoT.y == vp.Y then
		return centerMemoT.v
	end
	centerMemoT.v = Vector2.new(vp.X / 2, vp.Y / 2)
	centerMemoT.cam, centerMemoT.x, centerMemoT.y = cam, vp.X, vp.Y
	return centerMemoT.v
end
S._screenCenter = screenCenter
local function clickCenter(cam)
	local c = screenCenter(cam)
	local ins = getInset()
	return Vector2.new(c.X + ins.X, c.Y + ins.Y)
end
S._clickCenter = clickCenter
S._headOf = headOf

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

local function vimClickCenter()
	local ok = pcall(function()
		local vim = game:GetService("VirtualInputManager")
		local cam = Workspace.CurrentCamera
		local x, y = 0, 0
		if cam then local c = clickCenter(cam) x, y = c.X, c.Y end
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
		V5.firePath = "tool"
		pcall(function() tool:Activate() end)
		return "tool"
	end
	if type(mouse1press) == "function" and type(mouse1release) == "function" then
		V5.firePath = "mouse1"
		pcall(function() mouse1press() mouse1release() end)
		return "mouse1"
	end
	V5.firePath = "vim"
	vimClickCenter()
	return "vim"
end
S._firePath = function() return V5.firePath end
S._fireOnce = fireOnce

local cache = { list = {}, at = 0, fullAt = 0 }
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

local function sampleVel(p, root)
	if not p or not root then return nil end
	local pos = root.Position
	local now = os.clock()
	local st = V5.velTrack[p]
	if not st then
		st = { buf = {}, v = Vector3.new(0, 0, 0), seeded = false, cad = 0, lt = now, lx = pos.X, ly = pos.Y, lz = pos.Z, cx = pos.X, cy = pos.Y, cz = pos.Z, ct = now, px = nil, py = nil, pz = nil, pt = nil }
		st.buf[1] = { x = pos.X, y = pos.Y, z = pos.Z, at = now }
		V5.velTrack[p] = st
		return st.v
	end
	local dx, dy, dz = pos.X - st.lx, pos.Y - st.ly, pos.Z - st.lz
	local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
	st.lx, st.ly, st.lz = pos.X, pos.Y, pos.Z
	st.buf[#st.buf + 1] = { x = pos.X, y = pos.Y, z = pos.Z, at = now }
	if #st.buf > 5 then table.remove(st.buf, 1) end
	if dist > 60 then
		st.buf = { { x = pos.X, y = pos.Y, z = pos.Z, at = now } }
		st.v = Vector3.new(0, 0, 0)
		st.seeded = false
		st.cad = 0
		st.lt = now
		st.ox, st.oy, st.oz, st.otm = nil, nil, nil, nil
		st.cx, st.cy, st.cz, st.ct = pos.X, pos.Y, pos.Z, now
		st.px, st.py, st.pz, st.pt = nil, nil, nil, nil
		return st.v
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
			local raw = Vector3.new((st.cx - st.px) / idt, (st.cy - st.py) / idt, (st.cz - st.pz) / idt)
			if raw.Magnitude > 90 then raw = raw.Unit * 90 end
			if not st.seeded then
				st.v = raw
				st.seeded = true
			else
				local nv = st.v + (raw - st.v) * 0.3
				if nv.Magnitude > 90 then nv = nv.Unit * 90 end
				st.v = nv
			end
		end
	else
		local idleFor = now - st.ct
		local cad = st.cad > 0 and st.cad or 0.08
		local hold = math.max(0.08, math.min(cad * 1.5, 0.375))
		if idleFor > hold then
			local dtc = now - (st.lt or now)
			if dtc > 0 then st.v = st.v * math.exp(-dtc / 0.12) end
		end
	end
	st.lt = now
	return st.v
end
S._sampleVel = sampleVel
S._velTrack = V5.velTrack
S._velOf = function(p) local st = V5.velTrack[p] return st and st.v or nil end
S._cadenceOf = function(p) local st = V5.velTrack[p] return st and st.cad or nil end

local function entryInvalid(e)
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
			if entryInvalid(e) then
				V5.velTrack[e.p] = nil
				table.remove(list, i)
				pruned = true
			else
				e.dist = myHrp and (e.hrp.Position - myHrp.Position).Magnitude or 0
				sampleVel(e.p, e.hrp)
			end
		end
		if pruned then trackDirty = true end
		if cache.tlist then
			for i = #cache.tlist, 1, -1 do
				local e = cache.tlist[i]
				if not e.hum or e.hum.Health <= 0 or e.p.Character ~= e.char then
					table.remove(cache.tlist, i)
				else
					e.dist = myHrp and (e.hrp.Position - myHrp.Position).Magnitude or 0
				end
			end
		end
		return
	end
	cache.fullAt = now
	trackDirty = false
	local list = cache.list
	for i = #list, 1, -1 do list[i] = nil end
	local present = {}
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
		local hum, hrp = alive(p)
		if hum and hrp then
			present[p] = true
			sampleVel(p, hrp)
			list[#list + 1] = {
				p = p, hum = hum, hrp = hrp, char = p.Character,
				head = headOf(p.Character),
				dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0,
			}
		end
	end
	local tlist = cache.tlist
	if not tlist then tlist = {} cache.tlist = tlist end
	for i = #tlist, 1, -1 do tlist[i] = nil end
	if S.EspTeam then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP and not isEnemy(p) then
				local char = p.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 and p:GetAttribute("Alive") ~= false then
					local hrp = rootOf(char, hum)
					if hrp then
						tlist[#tlist + 1] = {
							p = p, hum = hum, hrp = hrp, char = char, team = true,
							head = headOf(char),
							dist = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0,
						}
					end
				end
			end
		end
	end
	for p in pairs(V5.velTrack) do
		if not present[p] then V5.velTrack[p] = nil end
	end
end
S._cache = cache
S._refreshCache = refreshCache
S._markDirty = function() trackDirty = true end

local function leadFor(pred)
	local lead = pred * 0.006
	if lead < 0 then lead = 0 elseif lead > 0.15 then lead = 0.15 end
	return lead
end
S._leadFor = leadFor

local PRED_OFF_CAP = 2.5
local PRED_SMOOTH_TAU = 0.04
local function predictedPos(part, plr)
	local pos = part.Position
	local st = plr and V5.velTrack[plr]
	if st and st.v.Magnitude >= 0.1 then
		local off = st.v * leadFor(S.AimPred)
		local om = off.Magnitude
		if om > PRED_OFF_CAP then off = off * (PRED_OFF_CAP / om) end
		local now = os.clock()
		if st.ox then
			local dt = now - (st.otm or now)
			if dt > 0 then
				local a = 1 - math.exp(-dt / PRED_SMOOTH_TAU)
				st.ox = st.ox + (off.X - st.ox) * a
				st.oy = st.oy + (off.Y - st.oy) * a
				st.oz = st.oz + (off.Z - st.oz) * a
			end
		else
			st.ox, st.oy, st.oz = off.X, off.Y, off.Z
		end
		st.otm = now
		return Vector3.new(pos.X + st.ox, pos.Y + st.oy, pos.Z + st.oz)
	end
	if st then st.ox, st.oy, st.oz, st.otm = nil, nil, nil, nil end
	return pos
end
S._predict = predictedPos

local function pickTarget()
	local cam = Workspace.CurrentCamera
	if not cam then return nil, nil, nil end
	refreshCache(false)
	local center = screenCenter(cam)
	if S.Locked then
		for _, e in ipairs(cache.list) do
			if e.p == S.Locked then
				local base = aimPartOf(e.char, e.hum)
				if base then
					local pos = predictedPos(base, e.p)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * 1.35 then
							local part = visiblePartOf(e.char, e.hum)
							if part then return e.p, part, d2 end
						end
					end
				end
				break
			end
		end
	end
	local cand1, cand1D2, cand2, cand2D2 = nil, nil, nil, nil
	for _, e in ipairs(cache.list) do
		local base = aimPartOf(e.char, e.hum)
		if base then
			local pos = predictedPos(base, e.p)
			local sp, onScreen = cam:WorldToViewportPoint(pos)
			if onScreen then
				local dx, dy = sp.X - center.X, sp.Y - center.Y
				local d2 = math.sqrt(dx * dx + dy * dy)
				if d2 <= S.AimFov then
					if not cand1D2 or d2 < cand1D2 then
						cand2, cand2D2 = cand1, cand1D2
						cand1, cand1D2 = e, d2
					elseif not cand2D2 or d2 < cand2D2 then
						cand2, cand2D2 = e, d2
					end
				end
			end
		end
	end
	local best, bestPart, bestD2 = nil, nil, nil
	if cand1 then
		local part = visiblePartOf(cand1.char, cand1.hum)
		if part then best, bestPart, bestD2 = cand1.p, part, cand1D2 end
	end
	if not best and cand2 then
		local part = visiblePartOf(cand2.char, cand2.hum)
		if part then best, bestPart, bestD2 = cand2.p, part, cand2D2 end
	end
	if best and S.Locked and best ~= S.Locked and os.clock() - V5.lockSince < 0.12 then
		for _, e in ipairs(cache.list) do
			if e.p == S.Locked then
				local base = aimPartOf(e.char, e.hum)
				if base then
					local pos = predictedPos(base, e.p)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * 1.35 then
							local part = visiblePartOf(e.char, e.hum)
							if part then return e.p, part, d2 end
						end
					end
				end
				break
			end
		end
	end
	if not best and S.Locked and os.clock() - (V5.lockSeen or 0) < 0.12 then
		for _, e in ipairs(cache.list) do
			if e.p == S.Locked then
				local base = aimPartOf(e.char, e.hum)
				if base then
					local pos = predictedPos(base, e.p)
					local sp, onScreen = cam:WorldToViewportPoint(pos)
					if onScreen then
						local dx, dy = sp.X - center.X, sp.Y - center.Y
						local d2 = math.sqrt(dx * dx + dy * dy)
						if d2 <= S.AimFov * 1.35 then return e.p, base, d2 end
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
S._fovCircle = function() return fovCircle end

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

local statusText = nil
local wmText = nil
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
		wmText.Text = WM_STR
		wmText.Size = 13
		wmText.Outline = true
		wmText.Color = COL_WHITE
		wmText.Position = Vector2.new(10, 8)
		wmText.Visible = true
	end
	if not statusText then
		local ok, t = pcall(function() return Drawing.new("Text") end)
		if ok then statusText = t end
	end
	if statusText then
		statusText.Visible = S.Status
		if S.Status then
			statusText.Text = ("%d FPS / %d ms"):format(math.floor(fpsEma + 0.5), math.floor(getPing() * 1000))
			statusText.Size = 13
			statusText.Outline = true
			statusText.Color = COL_WHITE
			statusText.Position = Vector2.new(10, 25)
		end
	end
end
S._wmText = function() return wmText end
S._statusText = function() return statusText end

local lastTrigger = 0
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

local function aimStep(dt)
	drawOverlays()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	ensureFov()
	if fovCircle then
		local aimOn = S.Aimbot or S.Trigger
		fovCircle.Visible = aimOn
		if aimOn then
			fovCircle.Position = screenCenter(cam)
			fovCircle.Radius = S.AimFov
			fovCircle.NumSides = 48
			fovCircle.Thickness = 1
			fovCircle.Filled = false
			fovCircle.Color = S.Locked and COL_FOV_RED or COL_WHITE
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
	if not S.Aimbot and not S.Trigger then
		S.Locked = nil
		S.Target = nil
		return
	end
	refreshCache(false)
	for _, e in ipairs(cache.list) do sampleVel(e.p, e.hrp) end
	local p, part = pickTarget()
	if p and part then
		local nowA = os.clock()
		if p ~= S.Locked then V5.lockSince = nowA end
		V5.lockSeen = nowA
		S.Locked = p
		S.Target = p
		aimRotate(cam, predictedPos(part, p), dt)
		if S.Trigger and not gameAutoFire() then
			local center = screenCenter(cam)
			local fire = false
			local posP = predictedPos(part, p)
			local spN, onN = cam:WorldToViewportPoint(posP)
			if onN then
				local dx, dy = spN.X - center.X, spN.Y - center.Y
				if math.sqrt(dx * dx + dy * dy) <= S.TrigFov then fire = true end
			end
			if not fire then
				local st = V5.velTrack[p]
				if st and st.v.Magnitude >= 0.1 then
					local sp0, on0 = cam:WorldToViewportPoint(part.Position)
					local sp1, on1 = cam:WorldToViewportPoint(part.Position + st.v * (S.TriggerDelay / 1000))
					if on0 and on1 and trigCross(sp0, sp1, center, S.TrigFov) then fire = true end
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
	else
		S.Locked = nil
		S.Target = nil
	end
end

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
local function resolveRemotes(useWait)
	if hitConfirmRemote and hitConfirmRemote.Parent ~= nil then return hitConfirmRemote end
	hitConfirmRemote = nil
	local ok, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
	if not ok or not rs then return nil end
	local remotes = findChild(rs, "Remotes", useWait)
	if not remotes then return nil end
	hitConfirmRemote = findChild(remotes, "HitConfirm", useWait)
	return hitConfirmRemote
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
end
local function connectHitConfirm()
	if hitConfirmConn then
		if hitConfirmRemote and hitConfirmRemote.Parent ~= nil and V5.hitFor == hitConfirmRemote then return true end
		pcall(function() hitConfirmConn:Disconnect() end)
		hitConfirmConn = nil
		S._hitConfirmLive = false
		V5.hitFor = nil
		hitConfirmRemote = nil
	end
	if not hitConfirmRemote then resolveRemotes(false) end
	if not hitConfirmRemote then return false end
	local ok = pcall(function()
		hitConfirmConn = hitConfirmRemote.OnClientEvent:Connect(onHitConfirm)
	end)
	if ok and hitConfirmConn then
		conns[#conns + 1] = hitConfirmConn
		V5.hitFor = hitConfirmRemote
		S._hitConfirmLive = true
		return true
	end
	return false
end
S._resolveRemotes = resolveRemotes
S._hitConfirmRemote = function() return hitConfirmRemote end
S._onHitConfirm = onHitConfirm
S._connectHitConfirm = connectHitConfirm
task.spawn(function()
	resolveRemotes(true)
	connectHitConfirm()
end)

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
			if not losClear(myHrp.Position, ce.char, ce.hrp) then continue end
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
S._warnText = function() return V5.warnText end
S._drawTotal = function() return V5.draw end
local ESP_CAP = 420
local function newDraw(kind)
	local ok, d = pcall(function() return Drawing.new(kind) end)
	if ok and d then V5.draw += 1 return d end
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
	if e.headDot == nil and V5.draw + 1 <= ESP_CAP then e.headDot = newDraw("Circle") or false end
end
local function ensureTracer(e)
	if e.tracer == nil and V5.draw + 1 <= ESP_CAP then e.tracer = newDraw("Line") or false end
end
local function ensureArrow(e)
	if e.arrow == nil and V5.draw + 1 <= ESP_CAP then e.arrow = newDraw("Triangle") or false end
end
local function ensureDir(e)
	if e.dirLine == nil and V5.draw + 1 <= ESP_CAP then e.dirLine = newDraw("Line") or false end
end
local function ensureSkel(e)
	if e.skel ~= nil then return end
	if V5.draw + #SKEL_PAIRS > ESP_CAP then return end
	local made = {}
	for i = 1, #SKEL_PAIRS do
		local d = newDraw("Line")
		if d then made[#made + 1] = d end
	end
	if #made == #SKEL_PAIRS then
		e.skel = made
	else
		for _, d in ipairs(made) do
			V5.draw = math.max(0, V5.draw - 1)
			pcall(function() d:Remove() end)
		end
		e.skel = false
	end
end
local function skelPartsOf(e, char)
	if e._skelChar ~= char then
		e._skelChar = char
		e._skelParts = {}
		for i, pr in ipairs(SKEL_PAIRS) do
			local a = partOf(char, pr[1])
			local b = partOf(char, pr[2])
			e._skelParts[i] = (a and b) and { a, b } or false
		end
	end
	return e._skelParts
end
local function espCreate()
	local e = { lines = {}, outlines = {}, texts = {} }
	for i = 1, 8 do e.outlines[i] = newDraw("Line") end
	for i = 1, 8 do e.lines[i] = newDraw("Line") end
	e.hpBg = newDraw("Square")
	e.hpFg = newDraw("Square")
	e.name = newDraw("Text")
	e.info = newDraw("Text")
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
	if e.headDot then e.headDot.Visible = false end
	if e.tracer then e.tracer.Visible = false end
	if e.arrow then e.arrow.Visible = false end
	if e.dirLine then e.dirLine.Visible = false end
	if e.skel then for _, l in ipairs(e.skel) do if l then l.Visible = false end end end
end
local function espRemove(p)
	local e = espPool[p]
	if not e then return end
	espPool[p] = nil
	local n = 0
	for _, l in ipairs(e.outlines) do if l then n += 1 end end
	for _, l in ipairs(e.lines) do if l then n += 1 end end
	for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "headDot", "tracer", "arrow", "dirLine" }) do if e[k] then n += 1 end end
	if e.skel then for _, l in ipairs(e.skel) do if l then n += 1 end end end
	V5.draw = math.max(0, V5.draw - n)
	for _, l in ipairs(e.outlines) do if l then pcall(function() l:Remove() end) end end
	for _, l in ipairs(e.lines) do if l then pcall(function() l:Remove() end) end end
	for _, k in ipairs({ "hpBg", "hpFg", "name", "info", "headDot", "tracer", "arrow", "dirLine" }) do
		if e[k] then pcall(function() e[k]:Remove() end) end
	end
	if e.skel then for _, l in ipairs(e.skel) do if l then pcall(function() l:Remove() end) end end end
end

local function hpColor(pct)
	if pct > 0.55 then return COL_HP_HI end
	if pct > 0.28 then return COL_HP_MID end
	return COL_HP_LOW
end

local espRen, espOff = {}, {}
local espRenN, espOffN = 0, 0
local visMap = {}
local function espStep()
	V5.espFrame = (V5.espFrame or 0) + 1
	if not S.Esp then
		if V5.warnText then V5.warnText.Visible = false end
		if V5.espFrame % 30 == 0 then for _, e in pairs(espPool) do espHide(e) end end
		return
	end
	if V5.espFrame % 2 == 0 then return end
	local textTick = (V5.espFrame % 6 == 1)
	local cam = Workspace.CurrentCamera
	if not cam then return end
	refreshCache(false)
	if #cache.list > 0 then
		for _ = 1, 2 do
			V5.visCursor = ((V5.visCursor or 0) % #cache.list) + 1
			local ce = cache.list[V5.visCursor]
			if ce then visMap[ce.p] = losClear(cam.CFrame.Position, ce.char, ce.head or ce.hrp) end
		end
	end
	if V5.warnText then V5.warnText.Visible = false end
	if S.EspWarn then
		local _, _, myHrpW = myChar()
		if myHrpW then
			if type(Drawing) == "table" and not V5.warnText then
				local okW, wt = pcall(function() return Drawing.new("Text") end)
				if okW then V5.warnText = wt end
			end
			local myPos = myHrpW.Position
			local warn = false
			for _, ce in ipairs(cache.list) do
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
			if V5.warnText and warn then
				V5.warnText.Text = "狙われてる！"
				V5.warnText.Size = 16
				V5.warnText.Center = true
				V5.warnText.Outline = true
				V5.warnText.Color = COL_FOV_RED
				V5.warnText.Position = Vector2.new(cam.ViewportSize.X / 2, 44)
				V5.warnText.Visible = true
			end
		end
	end
	espRenN = 0
	espOffN = 0
	local seen = {}
	local nE = #cache.list
	local nT = (S.EspTeam and cache.tlist) and #cache.tlist or 0
	for idx = 1, nT + nE do
		local ce = idx <= nT and cache.tlist[idx] or cache.list[idx - nT]
		local p, hum, hrp = ce.p, ce.hum, ce.hrp
		local isTeam = ce.team == true
		if ce.dist <= S.EspMaxDist then
			seen[p] = true
			local e = espPool[p]
			if not e and V5.draw + 20 <= ESP_CAP then e = espCreate() espPool[p] = e end
			if not e then seen[p] = nil end
			if e then
			local head = ce.head
			local hpPos = hrp.Position
			local headPos = head and head.Position or hpPos
			local visible0 = visMap[p]
			if visible0 == nil then visible0 = false end
			local col0 = isTeam and V5.teamCol or (visible0 and ESP_VIS_COL or ESP_COL)
			local effHp0, effMax0 = effHpOf(ce.char, hum)
			local pct0 = math.clamp(effHp0 / effMax0, 0, 1)
			local visSig0 = (S.EspHp and 1 or 0) + (S.EspName and 2 or 0) + ((S.EspDist or S.EspWeapon or S.EspAgent) and 8 or 0) + S.EspTextSize * 32
			local memoHit = e._svOk and not e._hidden and e._mHp == hpPos and e._mHead == headPos and e._mCam == cam.CFrame and e._gpct == pct0 and e._gvis == visSig0 and e._gcol == col0
			local top, bot, onTop, onBot = nil, nil, false, false
			if memoHit then
				top, bot, onTop, onBot = e._svTop, e._svBot, true, true
			else
				local cp = cam.CFrame.Position
				local lv = cam.CFrame.LookVector
				local dx = hpPos.X - cp.X
				local dy = hpPos.Y - cp.Y
				local dz = hpPos.Z - cp.Z
				local culled0 = (dx * lv.X + dy * lv.Y + dz * lv.Z) < 0
				if not culled0 then
					local topPos = head and (headPos + Vector3.new(0, 0.9, 0)) or (hpPos + Vector3.new(0, 3.4, 0))
					local botPos = hpPos - Vector3.new(0, 3.1, 0)
					top, onTop = cam:WorldToViewportPoint(topPos)
					bot, onBot = cam:WorldToViewportPoint(botPos)
				end
				if onTop and onBot and bot.Y > top.Y then
					e._svTop, e._svBot = top, bot
					e._mHp, e._mHead, e._mCam = hpPos, headPos, cam.CFrame
					e._svOk = true
				else
					e._svOk = false
				end
			end
			local culled = not (onTop and onBot)
			local onScreenBox = (not culled) and onTop and onBot and bot.Y > top.Y
			if onScreenBox then
				local h = bot.Y - top.Y
				local w = h * 0.52
				local x = top.X - w / 2
				local y = top.Y
				local visible = visMap[p]
				if visible == nil then visible = false end
				local col = isTeam and V5.teamCol or (visible and ESP_VIS_COL or ESP_COL)
				local effHp, effMax = effHpOf(ce.char, hum)
				local pct = math.clamp(effHp / effMax, 0, 1)
				local visSig = (S.EspHp and 1 or 0) + (S.EspName and 2 or 0) + ((S.EspDist or S.EspWeapon or S.EspAgent) and 8 or 0) + S.EspTextSize * 32
				local geoSame = e._gx == x and e._gy == y and e._gw == w and e._gh == h and e._gcol == col and e._gpct == pct and e._gvis == visSig
				if not geoSame then
					e._hidden = false
					e._gx, e._gy, e._gw, e._gh, e._gcol, e._gpct, e._gvis = x, y, w, h, col, pct, visSig
					local segs = cornerSegsInto(segBuf, x, y, w, h)
					for i = 1, 8 do
						local o, l = e.outlines[i], e.lines[i]
						local sg = segs[i]
						if o then
							o.Visible = true o.Thickness = ESP_THICK + 2 o.Color = COL_BLACK o.Transparency = 0.9
							o.From = Vector2.new(sg[1], sg[2]) o.To = Vector2.new(sg[3], sg[4])
						end
						if l then
							l.Visible = true l.Thickness = ESP_THICK l.Color = col l.Transparency = 1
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
						e.name.Size = S.EspTextSize e.name.Center = true e.name.Outline = true
						e.name.Color = COL_WHITE
						e.name.Position = Vector2.new(x + w / 2, y - 18)
					end
					if e.info and (S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent) then
						e.info.Size = math.max(8, S.EspTextSize - 1) e.info.Center = true e.info.Outline = true
						e.info.Color = COL_INFO
						e.info.Position = Vector2.new(x + w / 2, y + h + 3)
					end
				end
				if not geoSame then
					if e.hpBg then e.hpBg.Visible = S.EspHp end
					if e.hpFg then e.hpFg.Visible = S.EspHp end
					if e.name then e.name.Visible = S.EspName end
					if e.info then e.info.Visible = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent end
				end
				if e.name then
					if S.EspName and textTick then e.name.Text = p.DisplayName end
				end
				if e.info then
					local showInfo = S.EspDist or S.EspWeapon or S.EspHp or S.EspAgent
					if showInfo and textTick then
						local parts = {}
						local lh = (not isTeam) and lastHitFor(p) or nil
						if lh then parts[#parts + 1] = "-" .. tostring(math.floor(lh.dmg)) end
						if S.EspHp then parts[#parts + 1] = tostring(math.floor(effHp)) end
						if S.EspDist then parts[#parts + 1] = tostring(math.floor(ce.dist)) .. "m" end
						if S.EspAgent and ce.dist <= 300 then
							local ag = p:GetAttribute("Agent")
							if type(ag) == "string" and ag ~= "" then parts[#parts + 1] = ag end
						end
						if S.EspWeapon and ce.dist <= 300 then
							local wname = weaponOf(ce.char)
							if wname then parts[#parts + 1] = wname end
						end
						e.info.Text = table.concat(parts, "  ")
					end
				end
				if e.arrow then e.arrow.Visible = false end
				espRenN += 1
				local rr = espRen[espRenN]
				if not rr then rr = {} espRen[espRenN] = rr end
				rr.e, rr.col, rr.headPos, rr.bot, rr.char = e, col, headPos, bot, ce.char
				rr.team, rr.head, rr.hrp, rr.rootPos = isTeam, head, hrp, hpPos
			else
				espHide(e)
				espOffN += 1
				local oo = espOff[espOffN]
				if not oo then oo = {} espOff[espOffN] = oo end
				oo.e, oo.hrp, oo.col, oo.team = e, hrp, col0, isTeam
			end
			end
		end
	end
	for i = 1, espRenN do
		local rr = espRen[i]
		local e = rr.e
		if S.EspHeadDot then ensureDot(e) end
		if e.headDot then
			if S.EspHeadDot then
				local hs, hon = cam:WorldToViewportPoint(rr.headPos)
				if hon then
					e.headDot.Visible = true
					e.headDot.Position = Vector2.new(hs.X, hs.Y)
					e.headDot.Radius = 3
					e.headDot.Filled = true
					e.headDot.Color = rr.col
					e.headDot.Transparency = 1
				else
					e.headDot.Visible = false
				end
			else
				e.headDot.Visible = false
			end
		end
	end
	for i = 1, espRenN do
		local rr = espRen[i]
		local e = rr.e
		if S.EspTracer then ensureTracer(e) end
		if e.tracer then
			if S.EspTracer then
				e.tracer.Visible = true
				e.tracer.Thickness = 1
				e.tracer.Color = rr.col
				e.tracer.Transparency = 1
				e.tracer.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
				e.tracer.To = Vector2.new(rr.bot.X, rr.bot.Y)
			else
				e.tracer.Visible = false
			end
		end
	end
	for i = 1, espRenN do
		local rr = espRen[i]
		local e = rr.e
		if S.EspDir then ensureDir(e) end
		if e.dirLine then
			local drawn = false
			if S.EspDir then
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
							e.dirLine.Visible = true
							e.dirLine.Thickness = 2
							e.dirLine.Color = rr.col
							e.dirLine.Transparency = 1
							e.dirLine.From = Vector2.new(sa.X, sa.Y)
							e.dirLine.To = Vector2.new(sb.X, sb.Y)
							drawn = true
						end
					end
				end
			end
			if not drawn then e.dirLine.Visible = false end
		end
	end
	for i = 1, espOffN do
		local oo = espOff[i]
		local e = oo.e
		if S.EspArrow then
			ensureArrow(e)
			if e.arrow then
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
				e.arrow.PointA = Vector2.new(px + dx * 14, py + dy * 14)
				e.arrow.PointB = Vector2.new(px - dx * 10 - dy * 7, py - dy * 10 + dx * 7)
				e.arrow.PointC = Vector2.new(px - dx * 10 + dy * 7, py - dy * 10 - dx * 7)
				e.arrow.Color = oo.col
				e.arrow.Filled = true
				e.arrow.Transparency = 1
				e.arrow.Visible = true
				e._hidden = false
			end
		end
	end
	for i = 1, espRenN do
		local rr = espRen[i]
		local e = rr.e
		if S.EspSkeleton then ensureSkel(e) end
		if e.skel then
			if S.EspSkeleton then
				local parts2 = skelPartsOf(e, rr.char)
				for j = 1, #SKEL_PAIRS do
					local ln = e.skel[j]
					local pr = parts2[j]
					if ln then
						if pr and pr[1].Parent == rr.char and pr[2].Parent == rr.char then
							local sa, oa = cam:WorldToViewportPoint(pr[1].Position)
							local sb, ob = cam:WorldToViewportPoint(pr[2].Position)
							if oa and ob then
								ln.Visible = true
								ln.Thickness = 1
								ln.Color = rr.col
								ln.Transparency = 1
								ln.From = Vector2.new(sa.X, sa.Y)
								ln.To = Vector2.new(sb.X, sb.Y)
							else
								ln.Visible = false
							end
						else
							ln.Visible = false
							if pr then e._skelChar = nil end
						end
					end
				end
			else
				for _, ln in ipairs(e.skel) do if ln then ln.Visible = false end end
			end
		end
	end
	for p, e in pairs(espPool) do
		if not seen[p] then espHide(e) end
	end
end

local optLevel = 0
local optApplied = { false, false, false }
local optSnaps = {
	setmetatable({}, { __mode = "k" }),
	setmetatable({}, { __mode = "k" }),
	setmetatable({}, { __mode = "k" }),
}
local optLightOrig = nil
local optTerrOrig = nil
local optQualOrig, optQualStuck = nil, false
local optConnWs, optConnLight = nil, nil
local optStripQueue = {}
local function optSnap(snap, obj, prop)
	local t = snap[obj]
	if not t then t = {} snap[obj] = t end
	if t[prop] == nil then
		local ok, v = pcall(function() return obj[prop] end)
		if ok then t[prop] = v end
	end
end
local function optWrite(snap, obj, prop, val)
	optSnap(snap, obj, prop)
	pcall(function() obj[prop] = val end)
end
local function optExcluded(inst)
	local sf = smokeFolder()
	local okH, hg = pcall(function() return Workspace:FindFirstChild("HeldGuns") end)
	if not okH then hg = nil end
	local cur = inst
	for _ = 1, 16 do
		if not cur then return false end
		if sf and cur == sf then return true end
		if hg and cur == hg then return true end
		local okM, isModel = pcall(function() return cur:IsA("Model") end)
		if okM and isModel then
			local okHm, hum = pcall(function() return cur:FindFirstChildOfClass("Humanoid") end)
			if okHm and hum then return true end
		end
		local okP, par = pcall(function() return cur.Parent end)
		if not okP then return false end
		cur = par
	end
	return false
end
local function optInMap(inst)
	local okM, mf = pcall(function() return Workspace:FindFirstChild("Map") end)
	if not okM or not mf then return false end
	local cur = inst
	for _ = 1, 24 do
		if not cur then return false end
		if cur == mf then return true end
		local okP, par = pcall(function() return cur.Parent end)
		if not okP then return false end
		cur = par
	end
	return false
end
local function optApplyCoreInst(inst)
	local hit = false
	local okA = pcall(function() hit = inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") end)
	if okA and hit and not optExcluded(inst) then optWrite(optSnaps[1], inst, "Enabled", false) end
end
local OPT_POSTFX = { BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, BlurEffect = true }
local function optApplyExtInst(inst)
	local okN, cn = pcall(function() return inst.ClassName end)
	if okN and OPT_POSTFX[cn] then
		optWrite(optSnaps[2], inst, "Enabled", false)
		return
	end
	local okAt, isAt = pcall(function() return inst:IsA("Atmosphere") end)
	if okAt and isAt then
		optWrite(optSnaps[2], inst, "Density", 0)
		optWrite(optSnaps[2], inst, "Offset", 0)
	end
end
local function optStripInst(inst)
	if optExcluded(inst) then return end
	local okM, isMesh = pcall(function() return inst:IsA("MeshPart") end)
	if okM and isMesh then
		optWrite(optSnaps[3], inst, "TextureID", "")
		local okE, rf = pcall(function() return Enum.RenderFidelity.Performance end)
		if okE and rf ~= nil then optWrite(optSnaps[3], inst, "RenderFidelity", rf) end
		local okE2, sm = pcall(function() return Enum.Material.SmoothPlastic end)
		if okE2 and sm ~= nil then optWrite(optSnaps[3], inst, "Material", sm) end
		return
	end
	local okB, isPart = pcall(function() return inst:IsA("BasePart") end)
	if okB and isPart then
		local okE2, sm = pcall(function() return Enum.Material.SmoothPlastic end)
		if okE2 and sm ~= nil then optWrite(optSnaps[3], inst, "Material", sm) end
	end
end
local function optScanCore()
	for _, v in ipairs(Workspace:GetDescendants()) do optApplyCoreInst(v) end
	local okL, des = pcall(function() return Lighting:GetDescendants() end)
	if okL and des then for _, v in ipairs(des) do optApplyCoreInst(v) end end
end
local function optScanFx()
	local okL, des = pcall(function() return Lighting:GetDescendants() end)
	if okL and des then for _, v in ipairs(des) do optApplyExtInst(v) end end
	local okC = pcall(function()
		local cam = Workspace.CurrentCamera
		if cam then for _, v in ipairs(cam:GetDescendants()) do optApplyExtInst(v) end end
	end)
end
local function optQueueStrip()
	local okM, mf = pcall(function() return Workspace:FindFirstChild("Map") end)
	if okM and mf then
		for _, v in ipairs(mf:GetDescendants()) do optStripQueue[#optStripQueue + 1] = v end
	end
end
local function optApplyTerrain()
	local okT, terr = pcall(function() return Workspace:FindFirstChildOfClass("Terrain") end)
	if not okT or not terr then return end
	if not optTerrOrig then
		optTerrOrig = { _inst = terr }
		for _, pr in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "Decoration" }) do
			local ok, v = pcall(function() return terr[pr] end)
			if ok then optTerrOrig[pr] = v end
		end
	end
	pcall(function() terr.WaterWaveSize = 0 end)
	pcall(function() terr.WaterWaveSpeed = 0 end)
	pcall(function() terr.WaterReflectance = 0 end)
	pcall(function() terr.Decoration = false end)
	local okR, rv = pcall(function() return terr.Decoration end)
	V5.optTerrainDeco = (okR and rv == false) or false
end
local function optApplyQuality()
	local okS, rend = pcall(function() return settings().Rendering end)
	if not okS or not rend then return end
	local okR, cur = pcall(function() return rend.QualityLevel end)
	if not okR then return end
	if optQualOrig == nil then optQualOrig = cur end
	local target = "Level01"
	local okE, ev = pcall(function() return Enum.QualityLevel.Level01 end)
	if okE and ev ~= nil then target = ev end
	pcall(function() rend.QualityLevel = target end)
	local okR2, back = pcall(function() return rend.QualityLevel end)
	optQualStuck = (okR2 and back == target) or false
	V5.optQualityStuck = optQualStuck
end
local function optEnsureConns()
	if not optConnWs then
		local ok, c = pcall(function()
			return Workspace.DescendantAdded:Connect(function(inst)
				if optApplied[1] then optApplyCoreInst(inst) end
				if optApplied[2] then optApplyExtInst(inst) end
				if optApplied[3] and optInMap(inst) then optStripInst(inst) end
			end)
		end)
		if ok then optConnWs = c end
	end
	if not optConnLight then
		local ok, c = pcall(function()
			return Lighting.DescendantAdded:Connect(function(inst)
				if optApplied[1] then optApplyCoreInst(inst) end
				if optApplied[2] then optApplyExtInst(inst) end
			end)
		end)
		if ok then optConnLight = c end
	end
end
local function optRestoreSnap(snap)
	local mism = 0
	local keys = {}
	for obj in pairs(snap) do keys[#keys + 1] = obj end
	for _, obj in ipairs(keys) do
		local props = snap[obj]
		if props then
			for prop, val in pairs(props) do
				pcall(function() obj[prop] = val end)
				local ok, cur = pcall(function() return obj[prop] end)
				if not ok or cur ~= val then mism += 1 end
			end
		end
		snap[obj] = nil
	end
	return mism
end
local function optRefresh()
	local want1 = optLevel >= 1
	local want2 = optLevel >= 2
	local want3 = optLevel >= 3
	if not want1 and not want2 and not want3 then
		if optConnWs then pcall(function() optConnWs:Disconnect() end) optConnWs = nil end
		if optConnLight then pcall(function() optConnLight:Disconnect() end) optConnLight = nil end
		optStripQueue = {}
	end
	if want1 and not optApplied[1] then
		optApplied[1] = true
		local okG, gs = pcall(function() return Lighting.GlobalShadows end)
		if okG and optLightOrig == nil then optLightOrig = gs end
		pcall(function() Lighting.GlobalShadows = false end)
		optScanCore()
	end
	if want2 and not optApplied[2] then
		optApplied[2] = true
		optScanFx()
		optApplyTerrain()
	end
	if want3 and not optApplied[3] then
		optApplied[3] = true
		optQueueStrip()
		optApplyQuality()
		if type(setfpscap) == "function" then pcall(function() setfpscap(60) end) end
	end
	if want1 or want2 or want3 then optEnsureConns() end
	local restored = nil
	if not want3 and optApplied[3] then
		optApplied[3] = false
		optStripQueue = {}
		restored = (restored or 0) + optRestoreSnap(optSnaps[3])
		if optQualOrig ~= nil then
			if optQualStuck then pcall(function() settings().Rendering.QualityLevel = optQualOrig end) end
			optQualOrig = nil
			optQualStuck = false
		end
	end
	if not want2 and optApplied[2] then
		optApplied[2] = false
		restored = (restored or 0) + optRestoreSnap(optSnaps[2])
		if optTerrOrig then
			local terr = optTerrOrig._inst
			if terr then
				for _, pr in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "Decoration" }) do
					if optTerrOrig[pr] ~= nil then pcall(function() terr[pr] = optTerrOrig[pr] end) end
				end
			end
			optTerrOrig = nil
		end
	end
	if not want1 and optApplied[1] then
		optApplied[1] = false
		restored = (restored or 0) + optRestoreSnap(optSnaps[1])
		if optLightOrig ~= nil then
			pcall(function() Lighting.GlobalShadows = optLightOrig end)
			optLightOrig = nil
		end
	end
	if restored ~= nil then V5.optMismatch = restored end
end
local function optSetLevel(lv)
	lv = math.floor(tonumber(lv) or 0)
	if lv < 0 then lv = 0 elseif lv > 3 then lv = 3 end
	optLevel = lv
	S.OptLevel = lv
	optRefresh()
end
local function optSet(on) optSetLevel(on and 1 or 0) end
local function optSetExtreme(on) optSetLevel(on and 3 or 0) end
S._optSet = optSet
S._optSetExtreme = optSetExtreme
S._optSetLevel = optSetLevel
S._optLevel = function() return optLevel end
S._optMismatch = function() return V5.optMismatch or 0 end
S._optQualityStuck = function() return optQualStuck end
local function optSlice()
	local n = #optStripQueue
	if n == 0 then return end
	local take = math.min(n, 250)
	for i = 1, take do
		local inst = optStripQueue[i]
		if inst and optApplied[3] then optStripInst(inst) end
	end
	local rest = {}
	for i = take + 1, n do rest[#rest + 1] = optStripQueue[i] end
	optStripQueue = rest
end

local CFG_KEYS = {
	"Aimbot", "AimSmooth", "AimFov", "AimPart", "AimPred",
	"Trigger", "TriggerDelay", "TrigFov", "Knife", "KnifeRange",
	"Esp", "EspName", "EspHp", "EspDist", "EspWeapon",
	"EspSkeleton", "EspTracer", "EspHeadDot", "EspArrow", "EspAgent", "EspMaxDist",
	"EspTeam", "EspDir", "EspWarn", "EspTextSize",
	"CamFovOn", "CamFov", "Cross", "Status", "OptLevel",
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
	if data.OptLevel == nil then
		if data.OptExtreme == true then S.OptLevel = 3
		elseif data.Opt == true then S.OptLevel = 1 end
	end
	if S.AimPart ~= "頭" and S.AimPart ~= "胸" and S.AimPart ~= "中心" then S.AimPart = "胸" end
	S.AimSmooth = math.clamp(S.AimSmooth, 3, 100)
	S.AimFov = math.clamp(S.AimFov, 40, 500)
	S.AimPred = math.clamp(S.AimPred, 0, 20)
	S.TriggerDelay = math.clamp(S.TriggerDelay, 0, 300)
	S.TrigFov = math.clamp(S.TrigFov, 10, 300)
	S.KnifeRange = math.clamp(S.KnifeRange, 6, 25)
	S.CamFov = math.clamp(S.CamFov, 70, 120)
	S.EspMaxDist = math.clamp(S.EspMaxDist, 100, 2000)
	S.EspTextSize = math.clamp(math.floor(S.EspTextSize), 10, 20)
	S.OptLevel = math.clamp(math.floor(S.OptLevel or 0), 0, 3)
	return true
end
S._saveConfig = saveConfig
S._loadConfig = loadConfig

local FLAG2KEY = {
	fc_aimbot = "Aimbot", fc_aim_smooth = "AimSmooth", fc_aim_fov = "AimFov", fc_aim_part = "AimPart", fc_aim_pred = "AimPred",
	fc_trigger = "Trigger", fc_trig_delay = "TriggerDelay", fc_trig_fov = "TrigFov",
	fc_knife = "Knife", fc_knife_range = "KnifeRange",
	fc_esp = "Esp", fc_esp_name = "EspName", fc_esp_hp = "EspHp", fc_esp_dist = "EspDist", fc_esp_weapon = "EspWeapon",
	fc_esp_skeleton = "EspSkeleton", fc_esp_tracer = "EspTracer", fc_esp_headdot = "EspHeadDot",
	fc_esp_arrow = "EspArrow", fc_esp_agent = "EspAgent", fc_esp_maxdist = "EspMaxDist",
	fc_esp_team = "EspTeam", fc_esp_dir = "EspDir", fc_esp_warn = "EspWarn", fc_esp_textsize = "EspTextSize",
	fc_camfov_on = "CamFovOn", fc_camfov = "CamFov", fc_cross = "Cross", fc_status = "Status", fc_opt_level = "OptLevel",
}
local elemByFlag = {}
local function regElem(obj, flag)
	if obj and flag then elemByFlag[flag] = obj end
	return obj
end
local function applyLoadedSideEffects()
	optSetLevel(S.OptLevel or 0)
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
local function loadAndSync()
	if not loadConfig() then return false end
	syncConfigUI()
	return true
end

local fbGui = nil
local FEAT = {}
local function buildFallbackUI()
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	fbGui = Instance.new("ScreenGui")
	fbGui.Name = "agfb" .. tostring(math.random(10000, 99999))
	fbGui.ResetOnSpawn = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 240, 0, 512)
	frame.Position = UDim2.new(0, 12, 0.5, -256)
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
	addToggle("カメラで狙う", function() return S.Aimbot end, function(v) S.Aimbot = v end)
	addToggle("照準が合ったら自動で撃つ", function() return S.Trigger end, function(v) S.Trigger = v end)
	addToggle("近くの敵を自動で斬る", function() return S.Knife end, function(v) S.Knife = v end)
	addToggle("敵を表示（ESP）", function() return S.Esp end, function(v) S.Esp = v end)
	addToggle("骨格を表示", function() return S.EspSkeleton end, function(v) S.EspSkeleton = v end)
	addToggle("足元から線", function() return S.EspTracer end, function(v) S.EspTracer = v end)
	addToggle("頭に点", function() return S.EspHeadDot end, function(v) S.EspHeadDot = v end)
	addToggle("画面外の敵を矢印で", function() return S.EspArrow end, function(v) S.EspArrow = v end)
	addToggle("エージェント名", function() return S.EspAgent end, function(v) S.EspAgent = v end)
	addToggle("味方も表示", function() return S.EspTeam end, function(v) S.EspTeam = v end)
	addToggle("敵の向き", function() return S.EspDir end, function(v) S.EspDir = v end)
	addToggle("狙われてる警告", function() return S.EspWarn end, function(v) S.EspWarn = v end)
	local optBtn = Instance.new("TextButton")
	optBtn.Size = UDim2.new(1, -8, 0, 30)
	optBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 38)
	optBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	optBtn.TextSize = 13
	optBtn.Parent = frame
	local OPT_LV_TXT = { [0] = "切", [1] = "軽い", [2] = "強い", [3] = "限界" }
	local function optBtnTxt() return "軽くする強さ: " .. (OPT_LV_TXT[S.OptLevel] or "切") end
	optBtn.Text = optBtnTxt()
	optBtn.Activated:Connect(function()
		optSetLevel((S.OptLevel + 1) % 4)
		optBtn.Text = optBtnTxt()
	end)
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
	local TabCombat = Window:Tab("戦闘")
	TabCombat:Section("カメラエイム")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("カメラで狙う", { Flag = "fc_aimbot", Default = false, Desc = "カメラが自動で敵のほうを向く", Callback = function(v) S.Aimbot = v end }), "fc_aimbot")
	regElem(TabCombat:Slider("速さ", { Flag = "fc_aim_smooth", Min = 3, Max = 100, Default = 70, Suffix = " %", Desc = "大きいほどカメラが速く敵に吸着する", Callback = function(v) S.AimSmooth = v end }), "fc_aim_smooth")
	regElem(TabCombat:Slider("狙う範囲", { Flag = "fc_aim_fov", Min = 40, Max = 500, Default = 170, Suffix = " px", Desc = "画面の真ん中からこの範囲にいる敵だけを狙う", Callback = function(v) S.AimFov = v end }), "fc_aim_fov")
	regElem(TabCombat:Dropdown("狙う場所", { Flag = "fc_aim_part", Options = { "頭", "胸", "中心" }, Default = "胸", Callback = function(v) S.AimPart = v end }), "fc_aim_part")
	regElem(TabCombat:Slider("移動予測の強さ", { Flag = "fc_aim_pred", Min = 0, Max = 20, Default = 10, Desc = "走ってる敵の少し先を狙う強さ", Callback = function(v) S.AimPred = v end }), "fc_aim_pred")
	TabCombat:Section("発射")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("照準が合ったら自動で撃つ", { Flag = "fc_trigger", Default = false, Desc = "敵に吸着して、照準が合った瞬間に自動で撃つ。ゲームのオートファイアが入ってる時はそっちが撃つ", Callback = function(v) S.Trigger = v end }), "fc_trigger")
	regElem(TabCombat:Slider("自動で撃つ範囲", { Flag = "fc_trig_fov", Min = 10, Max = 300, Default = 60, Suffix = " px", Desc = "照準の真ん中からこの範囲に敵が入ったら撃つ", Callback = function(v) S.TrigFov = v end }), "fc_trig_fov")
	regElem(TabCombat:Slider("撃つまでの遅れ", { Flag = "fc_trig_delay", Min = 0, Max = 300, Default = 30, Suffix = " ms", Desc = "照準が合ってから撃つまでの待ち時間", Callback = function(v) S.TriggerDelay = v end }), "fc_trig_delay")
	TabCombat:Section("近接")
	FEAT[#FEAT + 1] = regElem(TabCombat:Toggle("近くの敵を自動で斬る", { Flag = "fc_knife", Default = false, Desc = "ナイフを持ってる時、近くの敵を自動で斬る", Callback = function(v) S.Knife = v end }), "fc_knife")
	regElem(TabCombat:Slider("斬る範囲", { Flag = "fc_knife_range", Min = 6, Max = 25, Default = 14, Suffix = " studs", Desc = "この距離に敵が入ったら斬る", Callback = function(v) S.KnifeRange = v end }), "fc_knife_range")

	local TabEsp = Window:Tab("ESP")
	FEAT[#FEAT + 1] = regElem(TabEsp:Toggle("敵を表示（ESP）", { Flag = "fc_esp", Default = false, Desc = "敵の場所に枠を出す。壁の裏の敵は赤、見えてる敵は緑", Callback = function(v) S.Esp = v if not v then for _, e in pairs(espPool) do espHide(e) end end end }), "fc_esp")
	TabEsp:Section("表示項目")
	regElem(TabEsp:Toggle("名前", { Flag = "fc_esp_name", Default = true, Callback = function(v) S.EspName = v end }), "fc_esp_name")
	regElem(TabEsp:Toggle("体力", { Flag = "fc_esp_hp", Default = true, Desc = "体力のバーと数字を出す。シールド分も入れた数字", Callback = function(v) S.EspHp = v end }), "fc_esp_hp")
	regElem(TabEsp:Toggle("距離", { Flag = "fc_esp_dist", Default = true, Callback = function(v) S.EspDist = v end }), "fc_esp_dist")
	regElem(TabEsp:Toggle("武器名", { Flag = "fc_esp_weapon", Default = true, Callback = function(v) S.EspWeapon = v end }), "fc_esp_weapon")
	TabEsp:Section("追加表示")
	regElem(TabEsp:Toggle("骨格を表示", { Flag = "fc_esp_skeleton", Default = false, Desc = "敵の骨格を線で出す", Callback = function(v) S.EspSkeleton = v end }), "fc_esp_skeleton")
	regElem(TabEsp:Toggle("足元から線", { Flag = "fc_esp_tracer", Default = false, Desc = "画面の下から敵まで線を引く", Callback = function(v) S.EspTracer = v end }), "fc_esp_tracer")
	regElem(TabEsp:Toggle("頭に点", { Flag = "fc_esp_headdot", Default = false, Desc = "敵の頭に点を出す", Callback = function(v) S.EspHeadDot = v end }), "fc_esp_headdot")
	regElem(TabEsp:Toggle("画面外の敵を矢印で", { Flag = "fc_esp_arrow", Default = false, Desc = "画面の外にいる敵の方向を矢印で出す", Callback = function(v) S.EspArrow = v end }), "fc_esp_arrow")
	regElem(TabEsp:Toggle("エージェント名", { Flag = "fc_esp_agent", Default = false, Desc = "敵のエージェント名も出す", Callback = function(v) S.EspAgent = v end }), "fc_esp_agent")
	regElem(TabEsp:Toggle("味方も表示", { Flag = "fc_esp_team", Default = false, Desc = "味方も薄い青で表示する", Callback = function(v) S.EspTeam = v end }), "fc_esp_team")
	regElem(TabEsp:Toggle("敵の向き", { Flag = "fc_esp_dir", Default = false, Desc = "敵が向いている方向を短い線で出す", Callback = function(v) S.EspDir = v end }), "fc_esp_dir")
	regElem(TabEsp:Toggle("狙われてる警告", { Flag = "fc_esp_warn", Default = false, Desc = "敵に狙われていたら画面の上に警告を出す", Callback = function(v) S.EspWarn = v end }), "fc_esp_warn")
	regElem(TabEsp:Slider("表示の距離", { Flag = "fc_esp_maxdist", Min = 100, Max = 2000, Default = 900, Suffix = " studs", Desc = "この距離までの敵を表示する", Callback = function(v) S.EspMaxDist = v end }), "fc_esp_maxdist")
	regElem(TabEsp:Slider("文字の大きさ", { Flag = "fc_esp_textsize", Min = 10, Max = 20, Default = 13, Callback = function(v) S.EspTextSize = math.floor(v) end }), "fc_esp_textsize")

	local TabSys = Window:Tab("設定")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("見える範囲を広げる", { Flag = "fc_camfov_on", Default = false, Desc = "見える範囲を広げて敵を見つけやすくする", Callback = function(v) S.CamFovOn = v if not v then local c = Workspace.CurrentCamera if c then c.FieldOfView = 70 end end end }), "fc_camfov_on")
	regElem(TabSys:Slider("広さ", { Flag = "fc_camfov", Min = 70, Max = 120, Default = 100, Callback = function(v) S.CamFov = v end }), "fc_camfov")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("照準（クロスヘア）を出す", { Flag = "fc_cross", Default = false, Desc = "画面の真ん中に照準を出す", Callback = function(v) S.Cross = v end }), "fc_cross")
	FEAT[#FEAT + 1] = regElem(TabSys:Toggle("状態を左上に出す", { Flag = "fc_status", Default = false, Desc = "FPSとPingを左上に出す", Callback = function(v) S.Status = v end }), "fc_status")
	local optLevelElem = regElem(TabSys:Slider("軽くする強さ", { Flag = "fc_opt_level", Min = 0, Max = 3, Default = 0, Desc = "0=切、1=軽い、2=強い、3=限界まで軽くする。スモークと敵の見た目は守る。切ると元に戻る", Callback = function(v) S.OptLevel = math.floor(v) optSetLevel(v) end }), "fc_opt_level")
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
		pcall(function() optLevelElem:Set(0) end)
		S.Locked = nil
		if OSAGE then pcall(function() OSAGE:Notify("全部OFFにした") end) end
	end)
	TabSys:Button("サーバーに入り直す", function() pcall(function() TeleportService:Teleport(PLACE_ID, LP) end) end)
	TabSys:Button("終了する", { DoubleClick = true, Callback = function() S.Unload() end })
end
pcall(loadConfig)
local uiOk = false
if not FALLBACK then uiOk = pcall(buildOsageUI) end
if not uiOk then pcall(buildFallbackUI) end
pcall(loadAndSync)

conn(Players.PlayerRemoving, function(p)
	trackDirty = true
	hookedPlayers[p] = nil
	espRemove(p)
	visMap[p] = nil
	V5.lastHit[p] = nil
	V5.velTrack[p] = nil
	if S.Locked == p then S.Locked = nil end
	if S.Target == p then S.Target = nil end
end)

local maintAcc = 0
conn(RunService.Heartbeat, function(dt)
	if not S.Running then return end
	local now = os.clock()
	xcall(knifeStep, now)
	maintAcc += dt
	if maintAcc >= 0.5 then
		maintAcc = 0
		if not hitConfirmRemote or hitConfirmRemote.Parent == nil then pcall(function() resolveRemotes(false) end) end
		if not S._hitConfirmLive or V5.hitFor ~= hitConfirmRemote then pcall(connectHitConfirm) end
		if not fbGui and not uiOk then pcall(buildFallbackUI) end
	end
end)

local function mainStep(dt)
	V5.los = 0
	V5.losA = 0
	xcall(aimStep, dt)
	xcall(espStep)
	xcall(optSlice)
end
local renderBindName = "rs" .. tostring(math.random(100000, 999999))
local renderPrio = 2001
local renderBound = false
local function renderFn(dt)
	if not S.Running then return end
	if type(dt) ~= "number" or dt <= 0 or dt > 0.5 then dt = 1 / 60 end
	xcall(mainStep, dt)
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
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if S.CamFovOn then
		local c = Workspace.CurrentCamera
		if c then pcall(function() c.FieldOfView = 70 end) end
	end
	optSetLevel(0)
	for p in pairs(espPool) do espRemove(p) end
	if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
	for _, l in ipairs(crossLines) do pcall(function() l:Remove() end) end
	crossLines = {}
	if statusText then pcall(function() statusText:Remove() end) statusText = nil end
	if wmText then pcall(function() wmText:Remove() end) wmText = nil end
	if V5.warnText then pcall(function() V5.warnText:Remove() end) V5.warnText = nil end
	if fbGui then pcall(function() fbGui:Destroy() end) fbGui = nil end
	pcall(function() OSAGE:Unload() end)
end

if OSAGE then pcall(function() OSAGE:Notify("FEARLESS 読み込み完了") end) end
