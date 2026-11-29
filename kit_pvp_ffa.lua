local PLACE_ID = 75260404327641
if game.PlaceId ~= PLACE_ID then
	local lp0 = game:GetService("Players").LocalPlayer
	if lp0 then lp0:Kick("Kit PVP FFA専用") end
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local Workspace = workspace

local LP = Players.LocalPlayer
if not LP then return end

local genv = (type(getgenv) == "function" and getgenv()) or _G
local prev = genv.__KITPVP
if prev and prev.Running then
	prev.Running = false
	if prev.Unload then pcall(prev.Unload) end
end

local S = {
	Running = true,
	Aura = false, AuraRange = 18, AuraInterval = 420, AuraMode = "近い順", Finisher = true,
	FaceTarget = true, AutoCrit = true,
	Hitbox = false, HitboxSize = 5,
	Aim = false, AimFov = 150, AimSmooth = 18, AimPart = "頭", AimPred = 8, FovCircle = true,
	AutoUse = false, UseHp = 40,
	AutoPearl = false, PearlHp = 25,
	AutoGuard = false,
	AutoKit = false, KitName = "Sword",
	Bridge = false,
	Esp = false, EspBox = true, EspName = true, EspHp = true, EspDist = true, EspTracer = false, EspMax = 600,
	EspColor = Color3.fromRGB(255, 70, 70),
	SpeedOn = false, SpeedVal = 24,
	JumpOn = false, JumpVal = 60,
	InfJump = false,
	Fly = false, FlySpeed = 50,
	AntiKb = false, AntiKbVal = 50,
	AntiVoid = false,
	Opt = false,
	Target = nil,
	WallCheck = true, Rage = false, Chain = false, Strafe = false, Bots = false,
	CritHop = true,
	MaceAura = false, MaceMinFall = 18, MaceBoost = true,
	CrystalAura = false, CrystalRange = 18,
	WindOpener = false,
	AutoRocket = false,
	NoSlow = false,
	CamFovOn = false, CamFov = 90, CamDistOn = false, CamDist = 24,
	BountyFirst = false,
	AtkMode = "両方", Chase = true, ChaseRange = 60,
	OptLevel = "中", FpsCap = "無制限",
	ReachMode = "ヒットボックス", FastHit = false, CamFace = true, MinCharge = 90, Trigger = false, TriggerRange = 24, JumpReset = false, MaceSwap = true, Brute = false, BruteRange = 30,
}
genv.__KITPVP = S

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

local conns = {}
local function conn(sig, fn)
	local c = sig:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local function rootOf(char, hum)
	if hum then
		local ok, rp = pcall(function() return hum.RootPart end)
		if ok and rp then return rp end
	end
	local rp = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("RootPart")
	if rp then return rp end
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("BasePart") and string.find(string.lower(ch.Name), "root", 1, true) then return ch end
	end
	return nil
end

local function spawnProtected(char)
	for _, ch in ipairs(char:GetChildren()) do
		if ch:IsA("Highlight") and string.find(string.lower(ch.Name), "spawn", 1, true) then return true end
	end
	local ok, v = pcall(function() return char:GetAttribute("ProtectedUntil") end)
	if ok and type(v) == "number" and v > os.time() then return true end
	return false
end

local function myChar()
	local c = LP.Character
	if not c then return nil, nil, nil end
	local hum = c:FindFirstChildOfClass("Humanoid")
	local hrp = hum and rootOf(c, hum) or c:FindFirstChild("HumanoidRootPart")
	return c, hum, hrp
end

local function alive(p)
	if not p or p == LP or not p.Character then return nil end
	local hum = p.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end
	local hrp = rootOf(p.Character, hum)
	if not hrp then return nil end
	if spawnProtected(p.Character) then return nil end
	return hum, hrp
end

local function toolOf(char)
	if not char then return nil end
	for _, v in ipairs(char:GetChildren()) do
		if v:IsA("Tool") then return v end
	end
	return nil
end

local WEAPON_KEYS = { "sword", "mace", "spear", "axe", "trident", "bow", "knife" }
local function weaponOf(char)
	if not char then return nil end
	for _, v in ipairs(char:GetChildren()) do
		if v:IsA("Tool") then
			local n = string.lower(v.Name)
			for _, k in ipairs(WEAPON_KEYS) do
				if string.find(n, k, 1, true) then return v end
			end
		end
	end
	return nil
end

local function findBackpackTool(keys)
	local bp = LP:FindFirstChildOfClass("Backpack")
	local char = LP.Character
	local function scan(parent)
		if not parent then return nil end
		for _, v in ipairs(parent:GetChildren()) do
			if v:IsA("Tool") then
				local n = string.lower(v.Name)
				for _, k in ipairs(keys) do
					if string.find(n, k, 1, true) then return v end
				end
			end
		end
		return nil
	end
	return scan(char) or scan(bp)
end

local function clickInput()
	if type(mouse1press) == "function" and type(mouse1release) == "function" then
		pcall(function()
			mouse1press()
			task.wait(0.03)
			mouse1release()
		end)
		return true
	end
	local ok = pcall(function()
		local vim = game:GetService("VirtualInputManager")
		local cam = Workspace.CurrentCamera
		local x, y = 0, 0
		if cam then x, y = cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2 end
		vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
		vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
	return ok
end

local atkBtn, atkBtnAt = nil, 0
local function findAtkBtn()
	local now = os.clock()
	if now - atkBtnAt < 2 then return atkBtn end
	atkBtnAt = now
	atkBtn = nil
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return nil end
	for _, v in ipairs(pg:GetDescendants()) do
		if v:IsA("GuiButton") and v.Visible and v.AbsoluteSize.X >= 30 then
			local label = string.lower(v.Name)
			for _, c in ipairs(v:GetDescendants()) do
				if c:IsA("TextLabel") or c:IsA("TextButton") then
					label = label .. " " .. string.lower(c.Text)
				end
			end
			if string.find(label, "attack", 1, true) or string.find(label, "swing", 1, true) or string.find(label, "攻撃", 1, true) then
				atkBtn = v
				return v
			end
		end
	end
	return nil
end

local function clickAtkBtn()
	local b = findAtkBtn()
	if not b then return false end
	if type(firesignal) == "function" then
		pcall(function() firesignal(b.MouseButton1Click) end)
		return true
	end
	local ok = pcall(function()
		local vim = game:GetService("VirtualInputManager")
		local cx = b.AbsolutePosition.X + b.AbsoluteSize.X / 2
		local cy = b.AbsolutePosition.Y + b.AbsoluteSize.Y / 2
		vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
		vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
	end)
	return ok
end

local function swingTool(tool)
	local mode = S.AtkMode
	if tool and mode ~= "クリックのみ" then
		pcall(function() tool:Activate() end)
	end
	if mode ~= "Activateのみ" then
		clickInput()
		clickAtkBtn()
	end
	if S.FastHit then
		task.spawn(function()
			task.wait(0.02)
			if tool and mode ~= "クリックのみ" then pcall(function() tool:Activate() end) end
			if mode ~= "Activateのみ" then clickInput() end
		end)
	end
	return true
end

local function equipAndUse(tool)
	if not tool then return false end
	local _, hum = myChar()
	if not hum then return false end
	if tool.Parent ~= LP.Character then
		pcall(function() hum:EquipTool(tool) end)
		task.wait(0.08)
	end
	if tool.Parent == LP.Character then
		pcall(function() tool:Activate() end)
		return true
	end
	return false
end

local function hasBounty(p)
	if not p or type(p.GetAttributes) ~= "function" then return false end
	local ok, attrs = pcall(function() return p:GetAttributes() end)
	if not ok or type(attrs) ~= "table" then return false end
	for k, v in pairs(attrs) do
		if string.find(string.lower(tostring(k)), "bounty", 1, true) and v ~= false and v ~= 0 and v ~= nil then
			return true
		end
	end
	return false
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function losClear(fromPos, toPos, targetChar)
	if not S.WallCheck then return true end
	local excl = {}
	local c = LP.Character
	if c then excl[#excl + 1] = c end
	if targetChar then excl[#excl + 1] = targetChar end
	rayParams.FilterDescendantsInstances = excl
	local dir = toPos - fromPos
	if dir.Magnitude < 0.1 then return true end
	local hit = Workspace:Raycast(fromPos, dir, rayParams)
	if not hit then return true end
	if hit.Distance >= dir.Magnitude - 1.5 then return true end
	local up = Vector3.new(0, 1.4, 0)
	local dir2 = (toPos + up) - (fromPos + up)
	local hit2 = Workspace:Raycast(fromPos + up, dir2, rayParams)
	if not hit2 then return true end
	return hit2.Distance >= dir2.Magnitude - 1.5
end

local function scoreTarget(mode, cam, hum, hrp, d, myPos)
	if not losClear(myPos, hrp.Position, hrp.Parent) then return math.huge end
	local score
	if mode == "体力低い順" then
		score = hum.Health + d * 0.01
	elseif mode == "画面中央" and cam then
		local sp, on = cam:WorldToViewportPoint(hrp.Position)
		if not on then return math.huge end
		local cx, cy = cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2
		score = (Vector2.new(sp.X, sp.Y) - Vector2.new(cx, cy)).Magnitude
	else
		score = d
	end
	if S.Finisher and hum.Health / math.max(1, hum.MaxHealth) <= 0.3 then
		score = score * 0.3
	end
	return score
end

local function targetParts(t)
	if not t then return nil, nil end
	if type(t) == "table" and t.IsA and t:IsA("Player") then
		return alive(t)
	end
	if typeof(t) == "Instance" and t:IsA("Model") then
		local hum = t:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			local hrp = rootOf(t, hum)
			if hrp then return hum, hrp end
		end
	end
	return nil, nil
end

local botCache, botScanAt = {}, 0
local function scanBots(now)
	if now - botScanAt > 1.5 then
		botScanAt = now
		botCache = {}
		for _, m in ipairs(Workspace:GetChildren()) do
			if m:IsA("Model") and m ~= LP.Character then
				local hum = m:FindFirstChildOfClass("Humanoid")
				local hrp = m:FindFirstChild("HumanoidRootPart")
				local isPlayerChar = false
				if hum and hrp then
					for _, p in ipairs(Players:GetPlayers()) do
						if p.Character == m then isPlayerChar = true break end
					end
				end
				if hum and hrp and not isPlayerChar then
					botCache[#botCache + 1] = m
				end
			end
		end
	end
end

local tcCache = { at = 0, key = "", val = nil }
local function pickTarget(range, mode)
	local _, _, myHrp = myChar()
	if not myHrp then return nil end
	local tcKey = range .. "|" .. mode .. "|" .. (S.Bots and "1" or "0") .. (S.BountyFirst and "1" or "0") .. (S.WallCheck and "1" or "0")
	local tcNow = os.clock()
	if tcNow - tcCache.at < 0.08 and tcCache.key == tcKey then
		if tcCache.val == nil or targetParts(tcCache.val) then return tcCache.val end
	end
	local cam = Workspace.CurrentCamera
	local best, bestScore = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		local hum, hrp = alive(p)
		if hum and hrp then
			local d = (hrp.Position - myHrp.Position).Magnitude
			if d <= range then
				local score = scoreTarget(mode, cam, hum, hrp, d, myHrp.Position)
				if S.BountyFirst and hasBounty(p) then score = score - 10000 end
				if score < bestScore then bestScore, best = score, p end
			end
		end
	end
	if best then
		tcCache.at, tcCache.key, tcCache.val = tcNow, tcKey, best
		return best
	end
	if S.Bots then
		scanBots(os.clock())
		for _, m in ipairs(botCache) do
			local hum, hrp = targetParts(m)
			if hum and hrp then
				local d = (hrp.Position - myHrp.Position).Magnitude
				if d <= range then
					local score = scoreTarget(mode, cam, hum, hrp, d, myHrp.Position)
					if score < bestScore then bestScore, best = score, m end
				end
			end
		end
	end
	tcCache.at, tcCache.key, tcCache.val = tcNow, tcKey, best
	return best
end

local lastAttack = 0
local auraWaitStart = 0
local lastWind, windTarget = 0, nil
local lastChainTarget = nil
local lastSeenHp, hurtAt = math.huge, 0
local function weaponCd(tool)
	if not tool then return 620 end
	local n = string.lower(tool.Name)
	if string.find(n, "mace", 1, true) then return 1600 end
	if string.find(n, "axe", 1, true) then return 900 end
	if string.find(n, "trident", 1, true) then return 900 end
	if string.find(n, "spear", 1, true) then return 800 end
	return 620
end
local lastChase = 0
local swingTgt, swingHp, swingCount, swingCheck = nil, 0, 0, 0
local waitTarget = nil
local sizeStore = {}
local toolCache, toolCacheAt = nil, 0
local function getWeapon(char, now)
	if toolCache and toolCache.Parent == char and (now - toolCacheAt) < 0.35 then return toolCache end
	local t = weaponOf(char) or findBackpackTool(WEAPON_KEYS)
	toolCache, toolCacheAt = t, now
	return t
end

local function sizeApply(hrp, size, owner)
	local e = sizeStore[hrp]
	if not e then
		e = { Size = hrp.Size, Trans = hrp.Transparency, Collide = hrp.CanCollide, Owners = {} }
		sizeStore[hrp] = e
	end
	e.Owners[owner] = size
	local best = 0
	for _, v in pairs(e.Owners) do if v > best then best = v end end
	hrp.Size = Vector3.new(best, best, best)
	hrp.Transparency = 0.75
	hrp.CanCollide = false
end

local function sizeRelease(hrp, owner)
	local e = hrp and sizeStore[hrp]
	if not e then return end
	e.Owners[owner] = nil
	local best = nil
	for _, v in pairs(e.Owners) do if not best or v > best then best = v end end
	if best then
		hrp.Size = Vector3.new(best, best, best)
	elseif hrp.Parent then
		hrp.Size = e.Size
		hrp.Transparency = e.Trans
		hrp.CanCollide = e.Collide
		sizeStore[hrp] = nil
	else
		sizeStore[hrp] = nil
	end
end

local function sizeRestoreAll()
	for hrp, e in pairs(sizeStore) do
		if hrp.Parent then
			hrp.Size = e.Size
			hrp.Transparency = e.Trans
			hrp.CanCollide = e.Collide
		end
	end
	sizeStore = {}
end

local reachHrp = nil
local function reachRestore()
	if reachHrp then
		sizeRelease(reachHrp, "reach")
		reachHrp = nil
	end
end

local function reachApply(hrp, size)
	if reachHrp and reachHrp ~= hrp then reachRestore() end
	reachHrp = hrp
	sizeApply(hrp, size, "reach")
end


local lastBrute = 0
local bruteHrp = nil
local function bruteStep(now)
	if not S.Brute then
		if bruteHrp then sizeRelease(bruteHrp, "brute") bruteHrp = nil end
		return
	end
	if (now - lastBrute) < 0.03 then return end
	lastBrute = now
	local char, hum, myHrp = myChar()
	if not char or not hum or not myHrp or hum.Health <= 0 then return end
	local target = pickTarget(S.BruteRange, "近い順")
	if not target then
		if bruteHrp then sizeRelease(bruteHrp, "brute") bruteHrp = nil end
		return
	end
	local tHum, tHrp = targetParts(target)
	if not tHum or not tHrp then return end
	if bruteHrp and bruteHrp ~= tHrp then sizeRelease(bruteHrp, "brute") end
	bruteHrp = tHrp
	sizeApply(tHrp, math.max(S.HitboxSize, 12), "brute")
	local back = -tHrp.CFrame.LookVector * 3.2
	local pos = tHrp.Position + back + Vector3.new(0, 0.5, 0)
	myHrp.CFrame = CFrame.lookAt(pos, tHrp.Position + Vector3.new(0, 1, 0))
	local tool = getWeapon(char, now)
	if tool and tool.Parent ~= char then pcall(function() hum:EquipTool(tool) end) end
	if tool then pcall(function() tool:Activate() end) end
	clickInput()
	clickAtkBtn()
	lastAttack = now
end

local function auraStep(now)
	if not S.Aura then return end
	local char, hum, myHrp = myChar()
	if not char or not hum or not myHrp or hum.Health <= 0 then return end
	if S.MaceAura and myHrp.AssemblyLinearVelocity.Y < -12 then return end
	local pickRange = (S.Chase and S.ChaseRange) or S.AuraRange
	local target = (S.Target and targetParts(S.Target) and S.Target) or pickTarget(pickRange, S.AuraMode)
	if S.Chain and target and target == lastChainTarget then
		local alt = nil
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= target then
				local h2, r2 = alive(p)
				if h2 and r2 and (r2.Position - myHrp.Position).Magnitude <= S.AuraRange then alt = p break end
			end
		end
		if alt then target = alt end
	end
	if not target then auraWaitStart = 0 return end
	local tHum, tHrp = targetParts(target)
	if not tHum then return end
	local dist = (tHrp.Position - myHrp.Position).Magnitude
	if dist > S.AuraRange then
		if S.Chase then
			local look = Vector3.new(tHrp.Position.X, myHrp.Position.Y, tHrp.Position.Z)
			myHrp.CFrame = CFrame.lookAt(myHrp.Position, look)
			if now - lastChase > 0.15 then
				lastChase = now
				pcall(function() hum:MoveTo(tHrp.Position) end)
			end
		end
		auraWaitStart = 0
		return
	end
	if S.WindOpener and target ~= windTarget and dist >= 12 and (now - lastWind) > 6 then
		local wind = findBackpackTool({ "wind" })
		if wind then
			local look = Vector3.new(tHrp.Position.X, myHrp.Position.Y, tHrp.Position.Z)
			myHrp.CFrame = CFrame.lookAt(myHrp.Position, look)
			if equipAndUse(wind) then lastWind, windTarget = now, target end
		end
	end
	if S.FaceTarget then
		local look = Vector3.new(tHrp.Position.X, myHrp.Position.Y, tHrp.Position.Z)
		myHrp.CFrame = CFrame.lookAt(myHrp.Position, look)
	end
	local earlyTool = getWeapon(char, now)
	local interval = math.max(S.AuraInterval, weaponCd(earlyTool) * S.MinCharge / 100)
	if S.Rage then interval = math.max(60, weaponCd(earlyTool) * 0.45) end
	if S.FastHit then interval = 45 end
	if (now - lastAttack) * 1000 < interval then return end
	if swingTgt == target and not S.FastHit then
		if tHum.Health < lastSeenHp then hurtAt = now end
		if hurtAt > 0 and (now - hurtAt) < 0.48 then return end
	end
	lastSeenHp = tHum.Health
	if S.AutoCrit then
		local vy = myHrp.AssemblyLinearVelocity.Y
		if vy >= -2 then
			if S.CritHop and hum.FloorMaterial ~= Enum.Material.Air then
				pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
			end
			if waitTarget ~= target then
				waitTarget = target
				auraWaitStart = now
			elseif (now - auraWaitStart) * 1000 < interval * 2.5 then
				return
			end
		end
	end
	if target ~= swingTgt then
		swingTgt, swingHp, swingCount, swingCheck = target, tHum.Health, 0, now
	end
	local tool = earlyTool
	if tool and tool.Parent ~= char then
		pcall(function() hum:EquipTool(tool) end)
		task.wait(0.05)
	end
	if S.ReachMode == "ヒットボックス" then
		reachApply(tHrp, math.clamp(dist + 6, 8, 24))
	else
		reachRestore()
	end
	local tpBack = nil
	if S.ReachMode == "テレポート" and dist > 10 then
		local back = tHrp.CFrame.LookVector
		local dest = tHrp.Position - Vector3.new(back.X, 0, back.Z) * 5
		tpBack = myHrp.Position
		myHrp.CFrame = CFrame.lookAt(Vector3.new(dest.X, tHrp.Position.Y + 1, dest.Z), tHrp.Position)
	end
	if S.CamFace then
		local cam = Workspace.CurrentCamera
		if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, tHrp.Position + Vector3.new(0, 1, 0)) end
	end
	swingTool(tool)
	lastAttack = now
	auraWaitStart = 0
	lastChainTarget = target
	swingCount = swingCount + 1
	if tpBack then
		local retPos = tpBack
		task.spawn(function()
			task.wait(0.07)
			local _, _, hrp2 = myChar()
			if hrp2 and (hrp2.Position - tHrp.Position).Magnitude < 9 then
				hrp2.CFrame = CFrame.new(retPos)
			end
		end)
	end
	if now - swingCheck > 2.5 then
		if tHum.Health >= swingHp and swingCount >= 4 then
			local modes = { "両方", "クリックのみ", "Activateのみ" }
			local idx = 1
			for i, m in ipairs(modes) do if m == S.AtkMode then idx = i end end
			S.AtkMode = modes[(idx % #modes) + 1]
			pcall(function() OSAGE:Notify("当たってないので攻撃方式を「" .. S.AtkMode .. "」に切替") end)
		end
		swingHp, swingCount, swingCheck = tHum.Health, 0, now
	end
end

local strafeFlip, strafeDir = 0, 1
local function strafeStep(now)
	if not (S.Aura and S.Strafe) then return end
	local _, hum, myHrp = myChar()
	if not hum or not myHrp then return end
	local target = pickTarget(S.AuraRange * 1.3, "近い順")
	if not target then return end
	local _, tHrp = targetParts(target)
	if not tHrp then return end
	if now - strafeFlip > 1.2 then strafeFlip, strafeDir = now, -strafeDir end
	local to = Vector3.new(tHrp.Position.X - myHrp.Position.X, 0, tHrp.Position.Z - myHrp.Position.Z)
	if to.Magnitude < 0.5 then return end
	local tangent = Vector3.new(-to.Z, 0, to.X).Unit * strafeDir
	local inward = to.Unit * 0.25
	pcall(function() hum:Move(tangent + inward, false) end)
end

local lastMace = 0
local function maceStep(now)
	if not S.MaceAura then return end
	if (now - lastMace) < 0.3 then return end
	local char, hum, myHrp = myChar()
	if not char or not hum or not myHrp then return end
	local tool = nil
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") and string.find(string.lower(t.Name), "mace", 1, true) then tool = t break end
	end
	local swappedFrom = nil
	if not tool and S.MaceSwap then
		tool = findBackpackTool({ "mace" })
		if tool then
			swappedFrom = weaponOf(char) or toolOf(char)
			pcall(function() hum:EquipTool(tool) end)
		end
	end
	if not tool then return end
	local vy = myHrp.AssemblyLinearVelocity.Y
	if vy > -S.MaceMinFall then return end
	if S.MaceBoost then
		local v = myHrp.AssemblyLinearVelocity
		myHrp.AssemblyLinearVelocity = Vector3.new(v.X, math.min(v.Y, -40), v.Z)
	end
	local target = pickTarget(30, "近い順")
	if not target then return end
	local _, tHrp = targetParts(target)
	if not tHrp then return end
	local flat = (Vector3.new(tHrp.Position.X, 0, tHrp.Position.Z) - Vector3.new(myHrp.Position.X, 0, myHrp.Position.Z)).Magnitude
	local above = myHrp.Position.Y - tHrp.Position.Y
	if flat <= 9 and above >= 3 then
		myHrp.CFrame = CFrame.lookAt(myHrp.Position, tHrp.Position)
		swingTool(tool)
		lastMace = now
		if swappedFrom then
			local back = swappedFrom
			task.spawn(function()
				task.wait(0.12)
				local _, hum2 = myChar()
				if hum2 and back.Parent and back.Parent ~= LP.Character then
					pcall(function() hum2:EquipTool(back) end)
				end
			end)
		end
	end
end

local lastCrystal, crystalScanAt, crystalCache = 0, 0, {}
local function crystalStep(now)
	if not S.CrystalAura then return end
	if (now - lastCrystal) < 0.35 then return end
	local char, hum, myHrp = myChar()
	if not char or not hum or not myHrp then return end
	if now - crystalScanAt > 1 then
		crystalScanAt = now
		crystalCache = {}
		for _, m in ipairs(Workspace:GetChildren()) do
			local n = string.lower(m.Name)
			if string.find(n, "crystal", 1, true) and (m:IsA("Model") or m:IsA("BasePart")) then
				crystalCache[#crystalCache + 1] = m
			end
		end
	end
	local tool = weaponOf(char) or toolOf(char)
	for _, c in ipairs(crystalCache) do
		local cPos = nil
		pcall(function()
			if c:IsA("Model") then cPos = c:GetPivot().Position else cPos = c.Position end
		end)
		if cPos and (cPos - myHrp.Position).Magnitude <= S.CrystalRange then
			local enemy = pickTarget(S.CrystalRange + 10, "近い順")
			if enemy then
				local _, eHrp = targetParts(enemy)
				if eHrp and (eHrp.Position - cPos).Magnitude <= 8 then
					myHrp.CFrame = CFrame.lookAt(myHrp.Position, cPos)
					swingTool(tool)
					lastCrystal = now
					return
				end
			end
		end
	end
end

local lastRocket = 0
local lastMyHp, lastJumpReset = math.huge, 0

local lastTrigger = 0
local function triggerStep(now)
	if not S.Trigger then return end
	if (now - lastTrigger) < 0.25 then return end
	if (now - lastAttack) < 0.2 then return end
	local char, hum, myHrp = myChar()
	if not char or not hum or not myHrp or hum.Health <= 0 then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	rayParams.FilterDescendantsInstances = { char }
	local params = rayParams
	local hit = Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * S.TriggerRange, params)
	if not hit or not hit.Instance then return end
	local model = hit.Instance
	while model and not model:IsA("Model") do model = model.Parent end
	if not model or model == char then return end
	local tHum = model:FindFirstChildOfClass("Humanoid")
	local tHrp = model:FindFirstChild("HumanoidRootPart")
	if not tHum or not tHrp or tHum.Health <= 0 then return end
	if model:FindFirstChildOfClass("ForceField") then return end
	local tool = getWeapon(char, now)
	if tool and tool.Parent ~= char then
		pcall(function() hum:EquipTool(tool) end)
		task.wait(0.05)
	end
	local look = Vector3.new(tHrp.Position.X, myHrp.Position.Y, tHrp.Position.Z)
	myHrp.CFrame = CFrame.lookAt(myHrp.Position, look)
	swingTool(tool)
	lastTrigger = now
	lastAttack = now
end

local function rocketStep(now)
	if not (S.AutoRocket and S.Fly) then return end
	if (now - lastRocket) < 1.6 then return end
	local rocket = findBackpackTool({ "rocket", "firework" })
	if rocket and equipAndUse(rocket) then lastRocket = now end
end

local lastUse = 0
local function autoStep(now)
	local char, hum = myChar()
	if not char or not hum or hum.Health <= 0 then return end
	if (now - lastUse) < 0.6 then return end
	local hpPct = hum.Health / math.max(1, hum.MaxHealth) * 100
	if S.AutoPearl and hpPct <= S.PearlHp then
		local pearl = findBackpackTool({ "pearl" })
		if pearl then
			local enemy = pickTarget(40, "近い順")
			local _, _, myHrp = myChar()
			if enemy and myHrp then
				local _, eHrp = alive(enemy)
				if eHrp then
					local away = (myHrp.Position - eHrp.Position)
					away = Vector3.new(away.X, 0, away.Z)
					if away.Magnitude > 0.1 then
						myHrp.CFrame = CFrame.lookAt(myHrp.Position, myHrp.Position + away.Unit + Vector3.new(0, 0.35, 0))
					end
				end
			end
			if equipAndUse(pearl) then lastUse = now return end
		end
	end
	if S.AutoUse then
		local item = nil
		if hpPct <= 25 then item = findBackpackTool({ "totem" }) end
		if not item and hpPct <= S.UseHp then item = findBackpackTool({ "apple", "golden", "gapple" }) end
		if item and equipAndUse(item) then lastUse = now return end
	end
	if S.AutoGuard and hpPct <= 55 then
		local shield = findBackpackTool({ "shield" })
		if shield and shield.Parent ~= char then
			pcall(function() hum:EquipTool(shield) end)
			lastUse = now
		end
	end
end

local function hitboxStep()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				if S.Hitbox then sizeApply(hrp, S.HitboxSize, "hb")
				else sizeRelease(hrp, "hb") end
			end
		end
	end
end

local function clearHitbox()
	local keys = {}
	for hrp, e in pairs(sizeStore) do if e.Owners.hb then keys[#keys + 1] = hrp end end
	for _, hrp in ipairs(keys) do sizeRelease(hrp, "hb") end
end

local hasDrawing = (type(Drawing) == "table" or type(Drawing) == "userdata") and type(Drawing.new) == "function"
local espPool = {}
local fovCircle = nil
if hasDrawing then
	pcall(function()
		fovCircle = Drawing.new("Circle")
		fovCircle.Thickness = 1
		fovCircle.NumSides = 48
		fovCircle.Filled = false
		fovCircle.Transparency = 0.7
		fovCircle.Color = Color3.fromRGB(255, 255, 255)
		fovCircle.Visible = false
	end)
end

local function espEntry(p)
	local e = espPool[p]
	if e then return e end
	if not hasDrawing then return nil end
	e = {}
	pcall(function()
		for i = 1, 8 do
			local ln = Drawing.new("Line")
			ln.Thickness = 1
			e["L" .. i] = ln
		end
		e.Name = Drawing.new("Text")
		e.Name.Size = 13
		e.Name.Center = true
		e.Name.Outline = true
		e.Hp = Drawing.new("Line")
		e.Hp.Thickness = 3
		e.Tracer = Drawing.new("Line")
		e.Tracer.Thickness = 1
	end)
	if not e.L1 then return nil end
	espPool[p] = e
	return e
end

local function espHide(e)
	if not e then return end
	for _, d in pairs(e) do pcall(function() d.Visible = false end) end
end

local function espRemove(p)
	local e = espPool[p]
	if e then
		for _, d in pairs(e) do pcall(function() d:Remove() end) end
		espPool[p] = nil
	end
end

local function espDrawOne(e, charM, hum, hrp, dispName)
	local cam = Workspace.CurrentCamera
	if not cam then return end
		local dist = (hrp.Position - cam.CFrame.Position).Magnitude
		if dist > S.EspMax then espHide(e) return end
		local head = charM:FindFirstChild("Head")
		local topPos = head and (head.Position + Vector3.new(0, 0.7, 0)) or (hrp.Position + Vector3.new(0, 2.6, 0))
		local botPos = hrp.Position - Vector3.new(0, 3, 0)
		local top, onTop = cam:WorldToViewportPoint(topPos)
		local bot, onBot = cam:WorldToViewportPoint(botPos)
		if not onTop and not onBot then espHide(e) return end
		local h = math.abs(top.Y - bot.Y)
		local w = h * 0.55
		local x, y = top.X - w / 2, top.Y
		local col = S.EspColor
		if S.EspBox and e.L1 then
			local len = math.min(w, h) * 0.3
			local segs = {
				{ x, y, x + len, y }, { x, y, x, y + len },
				{ x + w - len, y, x + w, y }, { x + w, y, x + w, y + len },
				{ x, y + h - len, x, y + h }, { x, y + h, x + len, y + h },
				{ x + w, y + h - len, x + w, y + h }, { x + w - len, y + h, x + w, y + h },
			}
			for i = 1, 8 do
				local ln = e["L" .. i]
				local sg = segs[i]
				ln.Visible = true
				ln.From = Vector2.new(sg[1], sg[2])
				ln.To = Vector2.new(sg[3], sg[4])
				ln.Color = col
			end
		elseif e.L1 then
			for i = 1, 8 do e["L" .. i].Visible = false end
		end
		if S.EspName and e.Name then
			e.Name.Visible = true
			local txt = dispName
			if S.EspDist then txt = txt .. " [" .. math.floor(dist) .. "]" end
			e.Name.Text = txt
			e.Name.Position = Vector2.new(top.X, y - 16)
			e.Name.Color = Color3.fromRGB(255, 255, 255)
		elseif e.Name then e.Name.Visible = false end
		if S.EspHp and e.Hp then
			local f = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			e.Hp.Visible = true
			e.Hp.From = Vector2.new(x - 5, y + h)
			e.Hp.To = Vector2.new(x - 5, y + h * (1 - f))
			e.Hp.Color = Color3.fromRGB(255 * (1 - f), 255 * f, 40)
		elseif e.Hp then e.Hp.Visible = false end
		if S.EspTracer and e.Tracer then
			e.Tracer.Visible = true
			e.Tracer.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
			e.Tracer.To = Vector2.new(bot.X, bot.Y)
			e.Tracer.Color = col
		elseif e.Tracer then e.Tracer.Visible = false end
end

local espTick = 0
local function espStep()
	espTick += 1
	if espTick % 2 == 0 and S.Esp then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if fovCircle then
		if S.Aim and S.FovCircle then
			fovCircle.Visible = true
			fovCircle.Radius = S.AimFov
			fovCircle.Position = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		else
			fovCircle.Visible = false
		end
	end
	if not hasDrawing then return end
	for _, p in ipairs(Players:GetPlayers()) do
		if p == LP then continue end
		local e = espEntry(p)
		if not e then continue end
		local hum, hrp = nil, nil
		if S.Esp then hum, hrp = alive(p) end
		if not hum or not hrp then espHide(e) continue end
		espDrawOne(e, p.Character, hum, hrp, p.DisplayName)
	end
	if S.Esp and S.Bots and hasDrawing then
		scanBots(os.clock())
		for _, m in ipairs(botCache) do
			local e = espEntry(m)
			if e then
				local hum, hrp = targetParts(m)
				if hum and hrp then
					espDrawOne(e, m, hum, hrp, m.Name)
				else
					espHide(e)
				end
			end
		end
	end
end

local function aimStep()
	if not S.Aim then return end
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local target = (S.Target and targetParts(S.Target) and S.Target) or pickTarget(1000, "画面中央")
	if not target then return end
	local hum, hrp = targetParts(target)
	if not hum then return end
	local tChar = (typeof(target) == "Instance" and target:IsA("Player")) and target.Character or target
	local part = hrp
	if S.AimPart == "頭" then
		part = tChar:FindFirstChild("Head") or hrp
	elseif S.AimPart == "胴" then
		part = tChar:FindFirstChild("UpperTorso") or tChar:FindFirstChild("Torso") or hrp
	end
	local sp, on = cam:WorldToViewportPoint(part.Position)
	if not on then return end
	local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
	if (Vector2.new(sp.X, sp.Y) - center).Magnitude > S.AimFov then return end
	local aimPos = part.Position + hrp.AssemblyLinearVelocity * (S.AimPred / 100)
	local alpha = math.clamp(S.AimSmooth / 100, 0.02, 1)
	cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, aimPos), alpha)
end

local flyVel, flyGyro = nil, nil
local function flySet(on)
	local char, hum, hrp = myChar()
	if not char or not hrp then return end
	if on then
		if not flyVel then
			flyVel = Instance.new("BodyVelocity")
			flyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
			flyVel.P = 1200
		end
		if not flyGyro then
			flyGyro = Instance.new("BodyGyro")
			flyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
			flyGyro.P = 3000
		end
		flyVel.Parent = hrp
		flyGyro.Parent = hrp
		if hum then hum.PlatformStand = false end
	else
		if flyVel then flyVel.Parent = nil end
		if flyGyro then flyGyro.Parent = nil end
	end
end

local function flyStep()
	if not S.Fly then return end
	local char, hum, hrp = myChar()
	if not char or not hum or not hrp then return end
	if not flyVel or flyVel.Parent ~= hrp then flySet(true) end
	local cam = Workspace.CurrentCamera
	if not cam or not flyVel or not flyGyro then return end
	local move = hum.MoveDirection
	local vel = Vector3.new()
	if move.Magnitude > 0.05 then
		local look = cam.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		local fwd = 0
		if flatLook.Magnitude > 0.01 then fwd = move:Dot(flatLook.Unit) end
		vel = Vector3.new(move.X, look.Y * fwd, move.Z)
		if vel.Magnitude > 0 then vel = vel.Unit * S.FlySpeed end
	end
	if hum.Jump then vel = vel + Vector3.new(0, S.FlySpeed * 0.8, 0) end
	flyVel.Velocity = vel
	flyGyro.CFrame = cam.CFrame
end

local safePos, lastSafe = nil, 0
local function moveStep(now)
	local char, hum, hrp = myChar()
	if not char or not hum or not hrp then return end
	if S.JumpReset and hum.Health < lastMyHp and (now - lastJumpReset) > 0.6 and hum.FloorMaterial ~= Enum.Material.Air then
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
		lastJumpReset = now
	end
	lastMyHp = hum.Health
	if S.SpeedOn then hum.WalkSpeed = S.SpeedVal end
	if S.JumpOn then
		pcall(function() hum.JumpPower = S.JumpVal end)
		pcall(function() hum.JumpHeight = S.JumpVal / 5 end)
	end
	if S.NoSlow then
		local want = S.SpeedOn and S.SpeedVal or 16
		if hum.WalkSpeed < want then hum.WalkSpeed = want end
	end
	if S.CamFovOn then
		local cam = Workspace.CurrentCamera
		if cam then cam.FieldOfView = S.CamFov end
	end
	if S.CamDistOn then
		pcall(function()
			LP.CameraMaxZoomDistance = S.CamDist
			LP.CameraMinZoomDistance = 0.5
		end)
	end
	if S.AntiKb and not S.Fly then
		local v = hrp.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local limit = math.max(hum.WalkSpeed * 1.6, 26)
		if flat.Magnitude > limit then
			local keep = 1 - (S.AntiKbVal / 100)
			local nv = flat.Unit * (limit + (flat.Magnitude - limit) * keep)
			hrp.AssemblyLinearVelocity = Vector3.new(nv.X, v.Y, nv.Z)
		end
	end
	if S.AntiVoid then
		if hum.FloorMaterial ~= Enum.Material.Air then
			if now - lastSafe > 1 then safePos, lastSafe = hrp.Position, now end
		end
		if safePos and (hrp.Position.Y < safePos.Y - 25 or hrp.Position.Y < -30) then
			hrp.CFrame = CFrame.new(safePos + Vector3.new(0, 3, 0))
			hrp.AssemblyLinearVelocity = Vector3.new()
		end
	end
end

local lastBridge = 0
local function bridgeStep(now)
	if not S.Bridge then return end
	if (now - lastBridge) < 0.18 then return end
	local char, hum, hrp = myChar()
	if not char or not hum or not hrp then return end
	if hum.MoveDirection.Magnitude < 0.1 then return end
	local blockKeys = { "block", "wool", "plank", "cobble", "dirt", "obsidian" }
	local block = nil
	for _, t in ipairs(char:GetChildren()) do
		if t:IsA("Tool") then
			local n = string.lower(t.Name)
			for _, k in ipairs(blockKeys) do
				if string.find(n, k, 1, true) then block = t break end
			end
			if block then break end
		end
	end
	block = block or findBackpackTool(blockKeys)
	if not block then return end
	if block.Parent ~= char then pcall(function() hum:EquipTool(block) end) return end
	local cam = Workspace.CurrentCamera
	if cam then
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + Vector3.new(cam.CFrame.LookVector.X, -2.2, cam.CFrame.LookVector.Z))
	end
	pcall(function() block:Activate() end)
	lastBridge = now
end

local function clickKit(name)
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return false end
	local want = string.lower(name)
	for _, v in ipairs(pg:GetDescendants()) do
		if v:IsA("GuiButton") and v.Visible then
			local label = string.lower(v.Name)
			for _, c in ipairs(v:GetDescendants()) do
				if c:IsA("TextLabel") or c:IsA("TextButton") then
					label = label .. " " .. string.lower(c.Text)
				end
			end
			if string.find(label, want, 1, true) then
				if type(firesignal) == "function" then
					pcall(function() firesignal(v.MouseButton1Click) end)
					return true
				end
				local clicked = pcall(function()
					local vim = game:GetService("VirtualInputManager")
					local cx = v.AbsolutePosition.X + v.AbsoluteSize.X / 2
					local cy = v.AbsolutePosition.Y + v.AbsoluteSize.Y / 2
					vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
					vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
				end)
				return clicked
			end
		end
	end
	return false
end

local optStore = {}
local optActive = false
local function optPut(inst, prop, val)
	if not inst then return end
	local rec = optStore[inst]
	if not rec then rec = {} optStore[inst] = rec end
	if rec[prop] == nil then
		local ok, cur = pcall(function() return inst[prop] end)
		if ok then rec[prop] = cur end
	end
	pcall(function() inst[prop] = val end)
end

local function optApply()
	local level = (S.OptLevel == "強" and 3) or (S.OptLevel == "軽" and 1) or 2
	local charSet = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then charSet[pl.Character] = true end
	end
	optPut(Lighting, "GlobalShadows", false)
	optPut(Lighting, "FogEnd", 1e5)
	for _, v in ipairs(Lighting:GetChildren()) do
		if v:IsA("PostEffect") then optPut(v, "Enabled", false) end
	end
	pcall(function()
		local t = Workspace:FindFirstChildOfClass("Terrain")
		if t then
			optPut(t, "WaterWaveSize", 0)
			optPut(t, "WaterWaveSpeed", 0)
			optPut(t, "WaterReflectance", 0)
			optPut(t, "WaterTransparency", 0.7)
			optPut(t, "Decoration", false)
		end
	end)
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	for _, v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Beam") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles") then
			optPut(v, "Enabled", false)
		elseif level >= 2 and (v:IsA("Decal") or v:IsA("Texture")) then
			optPut(v, "Transparency", 1)
		elseif level >= 2 and v:IsA("BasePart") then
			optPut(v, "CastShadow", false)
		end
		if level >= 3 and v:IsA("MeshPart") then
			local inChar = false
			local anc = v.Parent
			while anc do
				if charSet[anc] then inChar = true break end
				anc = anc.Parent
			end
			if not inChar then optPut(v, "TextureID", "") end
		end
	end
	if level >= 3 then
		for _, v in ipairs(Workspace:GetDescendants()) do
			if v:IsA("BasePart") then
				local inChar = false
				local anc = v.Parent
				while anc do
					if charSet[anc] or anc == LP.Character then inChar = true break end
					anc = anc.Parent
				end
				if not inChar then optPut(v, "Material", Enum.Material.SmoothPlastic) end
			end
		end
	end
	optActive = true
end

local function optRestore()
	for inst, rec in pairs(optStore) do
		for prop, val in pairs(rec) do
			pcall(function() inst[prop] = val end)
		end
	end
	optStore = {}
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic end)
	optActive = false
end

local function optSet(on)
	if on then
		if optActive then optRestore() end
		optApply()
	else
		if optActive then optRestore() end
	end
end

local function fpsCapApply()
	if type(setfpscap) ~= "function" then return end
	local caps = { ["30"] = 30, ["60"] = 60, ["120"] = 120, ["無制限"] = 999 }
	local v = caps[S.FpsCap]
	if v then pcall(function() setfpscap(v) end) end
end

local FEAT = {}
local fbGui = nil
local function buildFallbackUI()
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then
		task.delay(2, function() if S.Running and not fbGui then buildFallbackUI() end end)
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "KitPvPMin"
	gui.ResetOnSpawn = false
	gui.Parent = pg
	fbGui = gui
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 210, 0, 452)
	frame.Position = UDim2.new(0, 12, 0.5, -226)
	frame.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
	frame.BorderSizePixel = 0
	frame.Active = true
	frame.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
	title.BorderSizePixel = 0
	title.Text = "Kit PVP 簡易UI"
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.Font = Enum.Font.BuilderSansBold
	title.TextSize = 14
	title.Parent = frame
	pcall(function()
		local dragging, dragStart, frameStart = false, nil, nil
		title.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging, dragStart, frameStart = true, input.Position, frame.Position
			end
		end)
		title.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
		end)
		title.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
				local d = input.Position - dragStart
				frame.Position = UDim2.new(frameStart.X.Scale, frameStart.X.Offset + d.X, frameStart.Y.Scale, frameStart.Y.Offset + d.Y)
			end
		end)
	end)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, 0, 1, -32)
	list.Position = UDim2.new(0, 0, 0, 32)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 3
	list.CanvasSize = UDim2.new(0, 0, 0, 0)
	list.Parent = frame
	local renders = {}
	local y = 4
	local function baseBtn()
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -12, 0, 30)
		b.Position = UDim2.new(0, 6, 0, y)
		y += 34
		list.CanvasSize = UDim2.new(0, 0, 0, y)
		b.BackgroundColor3 = Color3.fromRGB(30, 30, 34)
		b.BorderSizePixel = 0
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.BuilderSansBold
		b.TextSize = 13
		b.Parent = list
		return b
	end
	local function row(label, get, set)
		local b = baseBtn()
		local function render() b.Text = label .. (get() and " : ON" or " : OFF") end
		render()
		renders[#renders + 1] = render
		b.Activated:Connect(function() set(not get()) render() end)
	end
	row("キルオーラ", function() return S.Aura end, function(v) S.Aura = v end)
	row("ゴリ押し", function() return S.Brute end, function(v) S.Brute = v end)
	row("高速殴り", function() return S.FastHit end, function(v) S.FastHit = v end)
	row("レイジ", function() return S.Rage end, function(v) S.Rage = v end)
	row("チェイン", function() return S.Chain end, function(v) S.Chain = v end)
	row("ボットも対象", function() return S.Bots end, function(v) S.Bots = v end)
	row("メイスオーラ", function() return S.MaceAura end, function(v) S.MaceAura = v end)
	row("メイススワップ", function() return S.MaceSwap end, function(v) S.MaceSwap = v end)
	row("クリスタル", function() return S.CrystalAura end, function(v) S.CrystalAura = v end)
	row("ウィンド", function() return S.WindOpener end, function(v) S.WindOpener = v end)
	row("ロケット", function() return S.AutoRocket end, function(v) S.AutoRocket = v end)
	row("トリガー", function() return S.Trigger end, function(v) S.Trigger = v end)
	row("ノックバック軽減", function() return S.AntiKb end, function(v) S.AntiKb = v end)
	row("ジャンプリセット", function() return S.JumpReset end, function(v) S.JumpReset = v end)
	row("無限ジャンプ", function() return S.InfJump end, function(v) S.InfJump = v end)
	do
		local b = baseBtn()
		local modes = { "ヒットボックス", "テレポート", "なし" }
		local function render() b.Text = "リーチ : " .. S.ReachMode end
		render()
		renders[#renders + 1] = render
		b.Activated:Connect(function()
			local idx = 1
			for i, m in ipairs(modes) do if m == S.ReachMode then idx = i end end
			S.ReachMode = modes[(idx % #modes) + 1]
			if S.ReachMode ~= "ヒットボックス" then reachRestore() end
			render()
		end)
	end
	row("ヒットボックス", function() return S.Hitbox end, function(v) S.Hitbox = v if not v then clearHitbox() end end)
	row("ESP", function() return S.Esp end, function(v) S.Esp = v end)
	row("エイム", function() return S.Aim end, function(v) S.Aim = v end)
	row("フライ", function() return S.Fly end, function(v) S.Fly = v flySet(v) end)
	row("スピード", function() return S.SpeedOn end, function(v) S.SpeedOn = v end)
	row("自動トーテム・リンゴ", function() return S.AutoUse end, function(v) S.AutoUse = v end)
	row("最適化", function() return S.Opt end, function(v) S.Opt = v optSet(v) end)
	do
		local b = baseBtn()
		b.Text = "全機能OFF"
		b.Activated:Connect(function()
			S.Aura, S.FastHit, S.Hitbox, S.Esp, S.Aim, S.SpeedOn, S.AutoUse, S.Opt = false, false, false, false, false, false, false, false
			S.Rage, S.Chain, S.Bots, S.MaceAura, S.CrystalAura, S.WindOpener, S.AutoRocket, S.Trigger, S.AntiKb, S.JumpReset, S.InfJump, S.Brute = false, false, false, false, false, false, false, false, false, false, false, false
			S.Fly = false
			flySet(false)
			optSet(false)
			clearHitbox()
			reachRestore()
			for _, r in ipairs(renders) do r() end
		end)
	end
	do
		local b = baseBtn()
		b.Text = "終了"
		b.Activated:Connect(function() S.Unload() end)
	end
end

local function buildOsageUI()
local Window = OSAGE:CreateWindow({ Title = "Kit PVP FFA", Subtitle = "OSAGE UI", ToggleKey = "RightShift" })

local TabCombat = Window:Tab("戦闘")
FEAT[#FEAT + 1] = TabCombat:Toggle("キルオーラ", { Flag = "kp_aura", Default = false, Callback = function(v) S.Aura = v end })
TabCombat:Dropdown("リーチ延長", { Flag = "kp_reach", Options = { "ヒットボックス", "テレポート", "なし" }, Default = "ヒットボックス", Desc = "遠くの敵の当たり判定を広げる／背後に回って殴る", Callback = function(v) S.ReachMode = v if v ~= "ヒットボックス" then reachRestore() end end })
TabCombat:Toggle("高速殴り", { Flag = "kp_fasthit", Default = false, Desc = "45ms間隔＋追い打ち。クールダウン制のゲームでは1発が軽くなる場合あり", Callback = function(v) S.FastHit = v end })
TabCombat:Toggle("攻撃時にカメラも向ける", { Flag = "kp_camface", Default = true, Desc = "クリック判定はカメラ向きで決まるゲーム用", Callback = function(v) S.CamFace = v end })
TabCombat:Toggle("とどめ優先", { Flag = "kp_finisher", Default = true, Desc = "体力3割以下の敵を距離より優先して倒し切る", Callback = function(v) S.Finisher = v end })
TabCombat:Dropdown("攻撃方式", { Flag = "kp_atkmode", Options = { "両方", "Activateのみ", "クリックのみ" }, Default = "両方", Desc = "武器の仕様に合わせて両経路で殴る", Callback = function(v) S.AtkMode = v end })
TabCombat:Toggle("対象を追跡", { Flag = "kp_chase", Default = true, Desc = "届かない敵には自動で近づく", Callback = function(v) S.Chase = v end })
TabCombat:Slider("追跡の範囲", { Flag = "kp_chase_range", Min = 15, Max = 120, Default = 60, Suffix = " studs", Callback = function(v) S.ChaseRange = v end })
TabCombat:Slider("オーラ範囲", { Flag = "kp_aura_range", Min = 8, Max = 60, Default = 18, Suffix = " studs", Callback = function(v) S.AuraRange = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("ゴリ押しモード", { Flag = "kp_brute", Default = false, Desc = "敵の背後に張り付いて全攻撃経路を連打する最終手段", Callback = function(v) S.Brute = v end })
TabCombat:Slider("ゴリ押しの範囲", { Flag = "kp_brute_range", Min = 8, Max = 60, Default = 30, Suffix = " studs", Callback = function(v) S.BruteRange = v end })
TabCombat:Slider("最低チャージ", { Flag = "kp_charge", Min = 50, Max = 100, Default = 90, Suffix = " %", Desc = "武器の溜めがこの割合を超えてから殴る。1発の威力が最大化される", Callback = function(v) S.MinCharge = v end })
TabCombat:Slider("攻撃間隔", { Flag = "kp_aura_int", Min = 30, Max = 1000, Default = 420, Suffix = " ms", Desc = "1.21の攻撃クールダウン意識", Callback = function(v) S.AuraInterval = v end })
TabCombat:Dropdown("対象の選び方", { Flag = "kp_aura_mode", Options = { "近い順", "体力低い順", "画面中央" }, Default = "近い順", Callback = function(v) S.AuraMode = v end })
TabCombat:Toggle("攻撃時に相手を向く", { Flag = "kp_face", Default = true, Callback = function(v) S.FaceTarget = v end })
TabCombat:Toggle("自動クリティカル", { Flag = "kp_crit", Default = true, Desc = "落下中の攻撃を優先、詰まったら通常攻撃", Callback = function(v) S.AutoCrit = v end })
TabCombat:Toggle("跳んでクリティカル", { Flag = "kp_crithop", Default = true, Desc = "平地では自動で跳んで落下攻撃を作る", Callback = function(v) S.CritHop = v end })
TabCombat:Toggle("壁チェック", { Flag = "kp_wall", Default = true, Desc = "壁の向こうの敵は殴らない", Callback = function(v) S.WallCheck = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("レイジ", { Flag = "kp_rage", Default = false, Desc = "攻撃間隔を半分以下にする。1発の威力は落ちる場合あり", Callback = function(v) S.Rage = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("チェイン", { Flag = "kp_chain", Default = false, Desc = "複数敵を交互に殴る", Callback = function(v) S.Chain = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("自動ストレイフ", { Flag = "kp_strafe", Default = false, Desc = "対象の周りを回りながら戦う", Callback = function(v) S.Strafe = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("ボットも対象", { Flag = "kp_bots", Default = false, Callback = function(v) S.Bots = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("賞金首を優先", { Flag = "kp_bounty", Default = false, Callback = function(v) S.BountyFirst = v end })
FEAT[#FEAT + 1] = TabCombat:Toggle("ヒットボックス拡大", { Flag = "kp_hb", Default = false, Callback = function(v) S.Hitbox = v if not v then clearHitbox() end end })
TabCombat:Slider("ヒットボックスの大きさ", { Flag = "kp_hb_size", Min = 2, Max = 12, Default = 5, Decimals = 1, Callback = function(v) S.HitboxSize = v end })

local TabAim = Window:Tab("エイム")
FEAT[#FEAT + 1] = TabAim:Toggle("エイムボット", { Flag = "kp_aim", Default = false, Callback = function(v) S.Aim = v end })
TabAim:Slider("エイム範囲", { Flag = "kp_aim_fov", Min = 40, Max = 400, Default = 150, Suffix = " px", Callback = function(v) S.AimFov = v end })
TabAim:Toggle("範囲の円を表示", { Flag = "kp_fovc", Default = true, Callback = function(v) S.FovCircle = v end })
TabAim:Slider("滑らかさ", { Flag = "kp_aim_smooth", Min = 2, Max = 100, Default = 18, Desc = "大きいほど速く吸着", Callback = function(v) S.AimSmooth = v end })
TabAim:Dropdown("狙う部位", { Flag = "kp_aim_part", Options = { "頭", "胴", "中心" }, Default = "頭", Callback = function(v) S.AimPart = v end })
TabAim:Slider("予測", { Flag = "kp_aim_pred", Min = 0, Max = 30, Default = 8, Callback = function(v) S.AimPred = v end })
TabAim:Button("次の対象に切替", function()
	local cur = S.Target
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do if alive(p) then list[#list + 1] = p end end
	if #list == 0 then OSAGE:Notify("対象がいない") return end
	local idx = 0
	for i, p in ipairs(list) do if p == cur then idx = i end end
	S.Target = list[(idx % #list) + 1]
	OSAGE:Notify("対象: " .. S.Target.DisplayName)
end)
TabAim:Button("対象を解除", function() S.Target = nil end)
TabAim:Section("視点")
FEAT[#FEAT + 1] = TabAim:Toggle("視野角を変更", { Flag = "kp_camfov_on", Default = false, Callback = function(v) S.CamFovOn = v if not v then local c = Workspace.CurrentCamera if c then c.FieldOfView = 70 end end end })
TabAim:Slider("視野角", { Flag = "kp_camfov", Min = 70, Max = 120, Default = 90, Callback = function(v) S.CamFov = v end })
FEAT[#FEAT + 1] = TabAim:Toggle("三人称の距離を変更", { Flag = "kp_camdist_on", Default = false, Callback = function(v) S.CamDistOn = v if not v then pcall(function() LP.CameraMaxZoomDistance = 128 LP.CameraMinZoomDistance = 0.5 end) end end })
TabAim:Slider("三人称の距離", { Flag = "kp_camdist", Min = 8, Max = 80, Default = 24, Callback = function(v) S.CamDist = v end })

local TabSpecial = Window:Tab("特殊")
FEAT[#FEAT + 1] = TabSpecial:Toggle("メイス自動スワップ", { Flag = "kp_maceswap", Default = true, Desc = "落下攻撃の瞬間だけメイスに持ち替えて、殴ったら元の武器に戻す", Callback = function(v) S.MaceSwap = v end })
FEAT[#FEAT + 1] = TabSpecial:Toggle("メイス落下加速", { Flag = "kp_macebook", Default = true, Desc = "落下攻撃の直前に落下速度を上げてメイスの火力を伸ばす", Callback = function(v) S.MaceBoost = v end })
FEAT[#FEAT + 1] = TabSpecial:Toggle("メイスオーラ", { Flag = "kp_mace", Default = false, Desc = "メイス持ちで敵の真上から落下攻撃した瞬間に殴る", Callback = function(v) S.MaceAura = v end })
TabSpecial:Slider("メイスの最低落下速度", { Flag = "kp_mace_fall", Min = 5, Max = 60, Default = 18, Callback = function(v) S.MaceMinFall = v end })
FEAT[#FEAT + 1] = TabSpecial:Toggle("クリスタルオーラ", { Flag = "kp_crystal", Default = false, Desc = "敵の近くのエンドクリスタルを殴って起爆", Callback = function(v) S.CrystalAura = v end })
TabSpecial:Slider("クリスタルの範囲", { Flag = "kp_crystal_range", Min = 8, Max = 30, Default = 18, Suffix = " studs", Callback = function(v) S.CrystalRange = v end })
FEAT[#FEAT + 1] = TabSpecial:Toggle("ウィンドオープナー", { Flag = "kp_wind", Default = false, Desc = "戦闘開始時にウィンドチャージで詰める", Callback = function(v) S.WindOpener = v end })
TabSpecial:Paragraph("特殊タブはキット依存。メイスはメイス系、クリスタルはEnd Crystalsキットで真価を発揮する。")

local TabAuto = Window:Tab("自動")
FEAT[#FEAT + 1] = TabAuto:Toggle("自動トーテム・金リンゴ", { Flag = "kp_autouse", Default = false, Callback = function(v) S.AutoUse = v end })
TabAuto:Slider("使う体力", { Flag = "kp_usehp", Min = 10, Max = 90, Default = 40, Suffix = " %以下", Callback = function(v) S.UseHp = v end })
FEAT[#FEAT + 1] = TabAuto:Toggle("自動パール脱出", { Flag = "kp_pearl", Default = false, Desc = "体力が減ったら敵と逆方向へ投げる", Callback = function(v) S.AutoPearl = v end })
TabAuto:Slider("パールを使う体力", { Flag = "kp_pearlhp", Min = 5, Max = 60, Default = 25, Suffix = " %以下", Callback = function(v) S.PearlHp = v end })
FEAT[#FEAT + 1] = TabAuto:Toggle("自動シールド持ち替え", { Flag = "kp_guard", Default = false, Callback = function(v) S.AutoGuard = v end })
TabAuto:Section("キット")
TabAuto:Dropdown("キット", { Flag = "kp_kit", Options = { "Sword", "Mace", "Mace & Spear", "Elytra & Rockets", "TNT", "End Crystals", "Archer", "Orbital Strike" }, Default = "Sword", Callback = function(v) S.KitName = v end })
TabAuto:Button("このキットを選ぶ", function()
	if clickKit(S.KitName) then OSAGE:Notify("キット選択: " .. S.KitName) else OSAGE:Notify("キットボタンが見つからない") end
end)
FEAT[#FEAT + 1] = TabAuto:Toggle("出現時に自動でキット選択", { Flag = "kp_autokit", Default = false, Callback = function(v) S.AutoKit = v end })

local TabEsp = Window:Tab("ESP")
FEAT[#FEAT + 1] = TabEsp:Toggle("ESP", { Flag = "kp_esp", Default = false, Callback = function(v) S.Esp = v if not v then for p in pairs(espPool) do espHide(espPool[p]) end end end })
TabEsp:Toggle("ボックス", { Flag = "kp_esp_box", Default = true, Callback = function(v) S.EspBox = v end })
TabEsp:Toggle("名前", { Flag = "kp_esp_name", Default = true, Callback = function(v) S.EspName = v end })
TabEsp:Toggle("体力バー", { Flag = "kp_esp_hp", Default = true, Callback = function(v) S.EspHp = v end })
TabEsp:Toggle("距離", { Flag = "kp_esp_dist", Default = true, Callback = function(v) S.EspDist = v end })
TabEsp:Toggle("トレーサー", { Flag = "kp_esp_tracer", Default = false, Callback = function(v) S.EspTracer = v end })
TabEsp:Slider("最大距離", { Flag = "kp_esp_max", Min = 100, Max = 2000, Default = 600, Suffix = " studs", Callback = function(v) S.EspMax = v end })
TabEsp:ColorPicker("敵の色", { Flag = "kp_esp_color", Default = Color3.fromRGB(255, 70, 70), Callback = function(v) S.EspColor = v end })

local TabMove = Window:Tab("移動")
FEAT[#FEAT + 1] = TabMove:Toggle("速度変更", { Flag = "kp_speed_on", Default = false, Callback = function(v) S.SpeedOn = v if not v then local _, h = myChar() if h then h.WalkSpeed = 16 end end end })
TabMove:Slider("速度", { Flag = "kp_speed", Min = 16, Max = 80, Default = 24, Callback = function(v) S.SpeedVal = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("ジャンプ力変更", { Flag = "kp_jump_on", Default = false, Callback = function(v) S.JumpOn = v if not v then local _, h = myChar() if h then pcall(function() h.JumpPower = 50 end) pcall(function() h.JumpHeight = 7.2 end) end end end })
TabMove:Slider("ジャンプ力", { Flag = "kp_jump", Min = 50, Max = 150, Default = 60, Callback = function(v) S.JumpVal = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("無限ジャンプ", { Flag = "kp_infjump", Default = false, Desc = "ジャンプボタンの連打で空中でも跳べる", Callback = function(v) S.InfJump = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("フライ", { Flag = "kp_fly", Default = false, Callback = function(v) S.Fly = v flySet(v) end })
TabMove:Slider("フライ速度", { Flag = "kp_fly_speed", Min = 10, Max = 200, Default = 50, Callback = function(v) S.FlySpeed = v end })
FEAT[#FEAT + 1] = TabAim:Toggle("トリガーボット", { Flag = "kp_trigger", Default = false, Desc = "照準が敵に合った瞬間に殴る", Callback = function(v) S.Trigger = v end })
TabAim:Slider("トリガーの範囲", { Flag = "kp_trig_range", Min = 10, Max = 40, Default = 24, Suffix = " studs", Callback = function(v) S.TriggerRange = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("ジャンプリセット", { Flag = "kp_jumpreset", Default = false, Desc = "被弾した瞬間に跳んでノックバックを減らす", Callback = function(v) S.JumpReset = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("ノックバック軽減", { Flag = "kp_antikb", Default = false, Callback = function(v) S.AntiKb = v end })
TabMove:Slider("軽減率", { Flag = "kp_antikb_val", Min = 10, Max = 100, Default = 50, Suffix = " %", Callback = function(v) S.AntiKbVal = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("落下したら戻る", { Flag = "kp_antivoid", Default = false, Callback = function(v) S.AntiVoid = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("自動ブリッジ", { Flag = "kp_bridge", Default = false, Desc = "ブロック系を持って移動中、下向きに自動設置", Callback = function(v) S.Bridge = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("ノースロー", { Flag = "kp_noslow", Default = false, Desc = "アイテム使用や被弾で歩速が落ちないよう維持", Callback = function(v) S.NoSlow = v end })
FEAT[#FEAT + 1] = TabMove:Toggle("フライ中にロケット自動使用", { Flag = "kp_rocket", Default = false, Desc = "Elytraキット用。ロケット系アイテムを定期使用", Callback = function(v) S.AutoRocket = v end })

local TabOpt = Window:Tab("軽量化")
FEAT[#FEAT + 1] = TabOpt:Toggle("FPS最適化", { Flag = "kp_opt", Default = false, Desc = "切った物は全部記録して、OFFで完全に戻す", Callback = function(v) S.Opt = v optSet(v) end })
TabOpt:Dropdown("最適化の強さ", { Flag = "kp_opt_level", Options = { "軽", "中", "強" }, Default = "中", Desc = "軽=影・水・エフェクト / 中=+デカール・影付け / 強=+テクスチャ・材質", Callback = function(v) S.OptLevel = v if S.Opt then optSet(true) end end })
TabOpt:Dropdown("FPS上限", { Flag = "kp_fpscap", Options = { "無制限", "120", "60", "30" }, Default = "無制限", Desc = "executorが対応してる時だけ効く", Callback = function(v) S.FpsCap = v fpsCapApply() end })
TabOpt:Button("メモリ掃除", function()
	pcall(function() collectgarbage("collect") end)
	botCache, crystalCache = {}, {}
	OSAGE:Notify("掃除した")
end)
TabOpt:Paragraph("最適化は元の値を全部記録してから変えるので、OFFにすれば完全復元する。強は見た目が一番荒くなる代わりに一番軽い。")
TabOpt:Button("全機能OFF", function()
	for _, t in ipairs(FEAT) do
		pcall(function() t:Set(false) end)
	end
	S.Target = nil
	OSAGE:Notify("全機能OFF")
end)

local TabSys = Window:Tab("設定")
TabSys:Paragraph("Kit PVP FFA専用。PlaceIdで判定してるので他のゲームでは動かない。キット・武器のリモートは公開情報が無いため、攻撃は手持ちツールのActivate方式（実機の仕様に依存しない汎用方式）。")
TabSys:Button("再参加", function() pcall(function() TeleportService:Teleport(PLACE_ID, LP) end) end)
TabSys:Button("サーバー移動", function()
	local ok = pcall(function()
		local HttpService = game:GetService("HttpService")
		local url = "https://games.roblox.com/v1/games/" .. PLACE_ID .. "/servers/Public?sortOrder=Desc&limit=100"
		local data = HttpService:JSONDecode(game:HttpGet(url))
		for _, srv in ipairs(data.data) do
			if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
				TeleportService:TeleportToPlaceInstance(PLACE_ID, srv.id, LP)
				return
			end
		end
		error("no server")
	end)
	if not ok then OSAGE:Notify("空きサーバーが見つからない") end
end)
TabSys:Button("アンロード", { DoubleClick = true, Callback = function() S.Unload() end })
end

local uiOk = false
if not FALLBACK then uiOk = pcall(buildOsageUI) end
if not uiOk then buildFallbackUI() end

conn(UIS.JumpRequest, function()
	if not S.Running or not S.InfJump then return end
	local _, hum = myChar()
	if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end)

conn(Players.PlayerRemoving, function(p)
	espRemove(p)
	if p.Character then
		local hrp = p.Character:FindFirstChild("HumanoidRootPart")
		if hrp then sizeRelease(hrp, "hb") sizeRelease(hrp, "reach") end
	end
	if S.Target == p then S.Target = nil end
end)

conn(LP.CharacterAdded, function()
	task.wait(0.6)
	if not S.Running then return end
	if S.AutoKit then clickKit(S.KitName) end
	if S.Fly then flySet(true) end
end)

local acc = 0
conn(RunService.Heartbeat, function(dt)
	if not S.Running then return end
	local now = os.clock()
	pcall(bruteStep, now)
	pcall(auraStep, now)
	if not S.Aura then reachRestore() end
	pcall(autoStep, now)
	pcall(moveStep, now)
	pcall(bridgeStep, now)
	pcall(strafeStep, now)
	pcall(maceStep, now)
	pcall(crystalStep, now)
	pcall(rocketStep, now)
	pcall(triggerStep, now)
	acc = acc + dt
	if acc >= 0.25 then
		acc = 0
		if S.Hitbox then pcall(hitboxStep) end
	end
end)

conn(RunService.RenderStepped, function()
	if not S.Running then return end
	pcall(aimStep)
	pcall(flyStep)
	pcall(espStep)
end)

function S.Unload()
	S.Running = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	flySet(false)
	reachRestore()
	if flyVel then pcall(function() flyVel:Destroy() end) flyVel = nil end
	if flyGyro then pcall(function() flyGyro:Destroy() end) flyGyro = nil end
	sizeRestoreAll()
	bruteHrp = nil
	optSet(false)
	for p in pairs(espPool) do espRemove(p) end
	if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
	if fbGui then pcall(function() fbGui:Destroy() end) fbGui = nil end
	pcall(function() OSAGE:Unload() end)
end

if OSAGE then pcall(function() OSAGE:Notify("Kit PVP FFA 読み込み完了") end) end
