-- mvs2_probe v4 : Murderers vs Sheriffs 2 内部構造ダンプ
-- 読むだけ。ゲーム側の値は一切書き換えない(リモート監視も素通し)。
-- 使い方: 実行するだけ。自動で全部調べて保存し、監視も始まる。撃つ/投げる等を試したら最新ファイルを送る

local S = {
	lines = {}, spy = false, busy = false, conns = {}, spyConns = {},
	hookInstalled = false, started = os.clock(), counts = {}, alive = true,
	fileName = "mvs2_dump_" .. os.date("%Y%m%d_%H%M%S") .. ".txt",
}
local F = {}

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

-- ---------- 基本 ----------
function F.add(s)
	S.lines[#S.lines + 1] = s
	if #S.lines % 200 == 0 and S.status then
		S.status.Text = "記録 " .. #S.lines .. " 行"
	end
end
function F.sec(t)
	F.add("")
	F.add("==== " .. t .. " ====")
end
function F.num(n)
	if n ~= n then return "NaN" end
	if n == math.huge then return "inf" end
	if n == -math.huge then return "-inf" end
	return string.format("%.9g", n)
end
function F.path(inst)
	local ok, p = pcall(function() return inst:GetFullName() end)
	if ok and p then return p end
	return tostring(inst)
end
function F.fnInfo(fn)
	local parts = {}
	local ok, info = pcall(function() return debug.getinfo(fn, "nSlu") end)
	if ok and type(info) == "table" then
		parts[#parts + 1] = "name=" .. tostring(info.name)
		parts[#parts + 1] = "src=" .. tostring(info.source)
		parts[#parts + 1] = "line=" .. tostring(info.linedefined) .. "-" .. tostring(info.lastlinedefined)
		parts[#parts + 1] = "params=" .. tostring(info.nparams) .. (info.isvararg and "+..." or "")
		parts[#parts + 1] = "upvals=" .. tostring(info.nups)
	end
	local ok2, env = pcall(getfenv, fn)
	if ok2 and type(env) == "table" and rawget(env, "script") then
		parts[#parts + 1] = "script=" .. F.path(rawget(env, "script"))
	end
	if #parts == 0 then return "function" end
	return "function{" .. table.concat(parts, " ") .. "}"
end

-- 値の精密表示(循環・深さ・長さ制限つき)
function F.val(v, depth, seen)
	depth = depth or 0
	local t = typeof(v)
	if v == nil then return "nil" end
	if t == "boolean" then return tostring(v) end
	if t == "number" then return F.num(v) end
	if t == "string" then
		local s = v
		if #s > 400 then s = string.sub(s, 1, 400) .. "...(全" .. #v .. "字)" end
		return string.format("%q", s)
	end
	if t == "Instance" then
		return "<" .. v.ClassName .. " " .. F.path(v) .. ">"
	end
	if t == "Vector3" then
		return string.format("V3(%s,%s,%s)", F.num(v.X), F.num(v.Y), F.num(v.Z))
	end
	if t == "Vector2" then
		return string.format("V2(%s,%s)", F.num(v.X), F.num(v.Y))
	end
	if t == "CFrame" then
		local c = { v:GetComponents() }
		local p = {}
		for i = 1, 12 do p[i] = F.num(c[i]) end
		return "CF(" .. table.concat(p, ",") .. ")"
	end
	if t == "Color3" then
		return string.format("Color3(%s,%s,%s)", F.num(v.R), F.num(v.G), F.num(v.B))
	end
	if t == "UDim2" then
		return string.format("UDim2(%s,%s,%s,%s)", F.num(v.X.Scale), F.num(v.X.Offset), F.num(v.Y.Scale), F.num(v.Y.Offset))
	end
	if t == "EnumItem" then return tostring(v) end
	if t == "function" then return F.fnInfo(v) end
	if t == "table" then
		if depth >= 4 then return "{...深さ制限}" end
		seen = seen or {}
		if seen[v] then return "{循環}" end
		seen[v] = true
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
		local parts, n = {}, 0
		for _, k in ipairs(keys) do
			n = n + 1
			if n > 60 then parts[#parts + 1] = "...他" .. (#keys - 60) .. "件" break end
			local ks = type(k) == "string" and k or ("[" .. F.val(k, depth + 1, seen) .. "]")
			local ok, vv = pcall(function() return v[k] end)
			parts[#parts + 1] = ks .. "=" .. (ok and F.val(vv, depth + 1, seen) or "<読めない>")
		end
		seen[v] = nil
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	local ok, s = pcall(tostring, v)
	return t .. "(" .. (ok and s or "?") .. ")"
end

function F.attrs(inst, indent)
	local ok, a = pcall(function() return inst:GetAttributes() end)
	if ok and type(a) == "table" then
		local keys = {}
		for k in pairs(a) do keys[#keys + 1] = k end
		if #keys > 0 then
			table.sort(keys)
			for _, k in ipairs(keys) do
				F.add(indent .. "  @" .. k .. " = " .. F.val(a[k]))
			end
		end
	end
	local ok2, tags = pcall(function() return inst:GetTags() end)
	if ok2 and type(tags) == "table" and #tags > 0 then
		F.add(indent .. "  tags: " .. table.concat(tags, ","))
	end
end

local PROPS = {
	"Value", "Text", "Image", "Visible", "Enabled", "Health", "MaxHealth",
	"WalkSpeed", "JumpPower", "JumpHeight", "HipHeight", "RigType",
	"ToolTip", "RequiresHandle", "CanBeDropped", "Grip", "Archivable",
	"Position", "Size", "CFrame", "Anchored", "CanCollide", "CanQuery",
	"Transparency", "Material", "Color", "AssemblyLinearVelocity",
	"NetworkOwner", "DisplayName", "TeamColor", "Neutral", "AutoAssignable",
	"AnimationId", "SoundId", "Volume", "Playing", "Looped",
	"Brightness", "ClockTime", "Gravity", "FallenPartsDestroyHeight",
	"CharacterUseJumpPower", "LoadStringEnabled", "StreamingEnabled",
	"PlaceId", "GameId", "JobId", "CreatorId", "MaxPlayers",
	"RespawnTime", "CharacterAutoLoads", "AllowCustomAnimations",
	"AbsolutePosition", "AbsoluteSize", "ZIndex", "Active", "Selectable",
	"TextColor3", "BackgroundColor3", "BackgroundTransparency",
	"Font", "TextSize", "Modal", "ResetOnSpawn", "IgnoreGuiInset",
	"DisplayOrder", "Enabled", "Source", "LinkedSource", "Disabled",
	"RunContext", "ClassName", "Name", "Parent", "Archivable",
}
local PROPSET = {}
for _, p in ipairs(PROPS) do PROPSET[p] = true end

function F.props(inst, indent, full)
	local got = {}
	for _, p in ipairs(PROPS) do
		if p ~= "Name" and p ~= "ClassName" and p ~= "Parent" then
			local ok, v = pcall(function() return inst[p] end)
			if ok and v ~= nil then
				-- 既定っぽい値は省く(full時は全部)
				if full or not (v == false or v == "" or v == 0) then
					got[#got + 1] = p .. "=" .. F.val(v)
				end
			end
		end
	end
	if #got > 0 then
		F.add(indent .. "  " .. table.concat(got, " | "))
	end
end

-- ツリー全表示(反復・件数制限・定期yieldで固まらない)
function F.tree(root, maxNodes, maxDepth, label, skipFn)
	F.sec(label or F.path(root))
	if not root then F.add("(なし)") return 0 end
	local stack = { { inst = root, depth = 0 } }
	local n, truncated = 0, false
	while #stack > 0 do
		local item = table.remove(stack)
		local inst, depth = item.inst, item.depth
		n = n + 1
		if n > maxNodes then truncated = true break end
		if n % 400 == 0 then task.wait() end
		local indent = string.rep("  ", depth)
		F.add(indent .. "[" .. inst.ClassName .. "] " .. inst.Name)
		F.attrs(inst, indent)
		F.props(inst, indent, false)
		if skipFn and depth > 0 and skipFn(inst, depth) then
			local okc, dc = pcall(function() return #inst:GetDescendants() end)
			F.add(indent .. "  (中身は省略: 子孫" .. tostring(okc and dc or "?") .. "件)")
		elseif depth < maxDepth then
			local ok, kids = pcall(function() return inst:GetChildren() end)
			if ok and kids then
				table.sort(kids, function(a, b)
					if a.ClassName ~= b.ClassName then return a.ClassName < b.ClassName end
					return a.Name < b.Name
				end)
				for i = #kids, 1, -1 do
					stack[#stack + 1] = { inst = kids[i], depth = depth + 1 }
				end
			end
		end
	end
	F.add("-- " .. n .. "件" .. (truncated and " (上限で打ち切り)" or ""))
	return n
end

function F.topCounts(root, label)
	F.sec(label)
	if not root then F.add("(なし)") return end
	local ok, kids = pcall(function() return root:GetChildren() end)
	if not ok then F.add("(読めない)") return end
	table.sort(kids, function(a, b) return a.Name < b.Name end)
	for _, k in ipairs(kids) do
		local okc, dc = pcall(function() return #k:GetDescendants() end)
		F.add("[" .. k.ClassName .. "] " .. k.Name .. " 子孫" .. tostring(okc and dc or "?") .. "件")
	end
end

function F.scan(root, classes, label, maxNodes)
	F.sec(label)
	if not root then F.add("(なし)") return end
	local ok, desc = pcall(function() return root:GetDescendants() end)
	if not ok then F.add("(読めない)") return end
	local n = 0
	for _, inst in ipairs(desc) do
		if classes[inst.ClassName] then
			n = n + 1
			if n > (maxNodes or 3000) then F.add("...上限で打ち切り") break end
			if n % 400 == 0 then task.wait() end
			F.add("[" .. inst.ClassName .. "] " .. F.path(inst))
			F.attrs(inst, "")
			F.props(inst, "", false)
		end
	end
	F.add("-- " .. n .. "件 / 全子孫 " .. #desc .. "件")
end

-- ---------- 各部 ----------
function F.env()
	F.sec("環境")
	F.add("PlaceId=" .. game.PlaceId .. " GameId=" .. game.GameId .. " JobId=" .. tostring(game.JobId))
	F.add("PlaceVersion=" .. tostring(game.PlaceVersion) .. " CreatorId=" .. tostring(game.CreatorId))
	local ok, ex = pcall(function() return identifyexecutor and identifyexecutor() end)
	F.add("executor=" .. tostring(ok and ex or "?"))
	for _, name in ipairs({ "hookmetamethod", "getnamecallmethod", "checkcaller", "getcallingscript",
		"getconnections", "getgc", "getsenv", "getupvalues", "getconstants", "writefile",
		"setclipboard", "cloneref", "newcclosure", "gethui", "firetouchinterest" }) do
		F.add("  " .. name .. " = " .. tostring(type(_G[name]) == "function" or type(getgenv and getgenv()[name]) == "function"))
	end
	local cam = workspace.CurrentCamera
	if cam then
		F.add("Camera FOV=" .. F.num(cam.FieldOfView) .. " Viewport=" .. F.val(cam.ViewportSize)
			.. " CFrame=" .. F.val(cam.CFrame) .. " Type=" .. tostring(cam.CameraType))
	end
	local uis = game:GetService("UserInputService")
	F.add("Touch=" .. tostring(uis.TouchEnabled) .. " Keyboard=" .. tostring(uis.KeyboardEnabled)
		.. " Mouse=" .. tostring(uis.MouseEnabled) .. " Gamepad=" .. tostring(uis.GamepadEnabled)
		.. " LastInput=" .. tostring(uis:GetLastInputType()))
	local ok2, ping = pcall(function()
		return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	F.add("Ping=" .. (ok2 and F.num(ping) or "?") .. "ms 時刻=" .. os.date("%Y-%m-%d %H:%M:%S"))
	F.add("自分=" .. LP.Name .. " UserId=" .. LP.UserId .. " Team=" .. tostring(LP.Team and LP.Team.Name))
	F.attrs(LP, "")
end

function F.services()
	F.sec("サービス一覧(件数)")
	for _, name in ipairs({ "ReplicatedStorage", "ReplicatedFirst", "ServerStorage", "StarterPlayer",
		"StarterGui", "StarterPack", "Teams", "Lighting", "SoundService", "Chat",
		"TextChatService", "CollectionService", "TweenService", "PathfindingService",
		"ProximityPromptService", "ContextActionService", "GuiService", "Stats" }) do
		local ok, svc = pcall(function() return game:GetService(name) end)
		if ok and svc then
			local ok2, desc = pcall(function() return svc:GetDescendants() end)
			F.add(name .. " 子孫=" .. (ok2 and #desc or "?") .. " 直下=" .. #svc:GetChildren())
			F.attrs(svc, "")
			F.props(svc, "", false)
		else
			F.add(name .. " (取得不可)")
		end
	end
	local ok, desc = pcall(function() return workspace:GetDescendants() end)
	F.add("Workspace 子孫=" .. (ok and #desc or "?") .. " 直下=" .. #workspace:GetChildren())
	F.props(workspace, "", true)
end

function F.players()
	F.sec("プレイヤー全員")
	for _, plr in ipairs(Players:GetPlayers()) do
		F.add("■ " .. plr.Name .. " UserId=" .. plr.UserId
			.. " Team=" .. tostring(plr.Team and plr.Team.Name)
			.. " TeamColor=" .. tostring(plr.TeamColor))
		F.attrs(plr, "")
		local ls = plr:FindFirstChild("leaderstats")
		if ls then F.tree(ls, 100, 6, " leaderstats: " .. plr.Name) end
		local bp = plr:FindFirstChild("Backpack")
		if bp then F.tree(bp, 300, 8, " Backpack: " .. plr.Name) end
		local ch = plr.Character
		if ch then
			F.tree(ch, 600, 8, " Character: " .. plr.Name)
			local hum = ch:FindFirstChildOfClass("Humanoid")
			if hum then
				F.add(" Humanoid State=" .. tostring(hum:GetState())
					.. " Health=" .. F.num(hum.Health) .. "/" .. F.num(hum.MaxHealth)
					.. " Floor=" .. tostring(hum.FloorMaterial))
				local ok, tracks = pcall(function() return hum:GetPlayingAnimationTracks() end)
				if ok and tracks then
					for _, tr in ipairs(tracks) do
						F.add("  Anim " .. tostring(tr.Animation and tr.Animation.AnimationId)
							.. " name=" .. tr.Name .. " weight=" .. F.num(tr.WeightCurrent)
							.. " speed=" .. F.num(tr.Speed) .. " pos=" .. F.num(tr.TimePosition)
							.. "/" .. F.num(tr.Length) .. " loop=" .. tostring(tr.Looped)
							.. " prio=" .. tostring(tr.Priority))
					end
				end
			end
		else
			F.add(" Characterなし")
		end
	end
	-- 自分だけ深く
	local pg = LP:FindFirstChild("PlayerGui")
	if pg then F.tree(pg, 4000, 14, "自分のPlayerGui全ツリー") end
	local ps = LP:FindFirstChild("PlayerScripts")
	if ps then F.tree(ps, 2000, 12, "自分のPlayerScripts全ツリー") end
end

function F.remotes()
	local classes = { RemoteEvent = true, RemoteFunction = true, UnreliableRemoteEvent = true,
		BindableEvent = true, BindableFunction = true }
	F.scan(RS, classes, "ReplicatedStorage内 リモート全部", 3000)
	F.scan(workspace, classes, "Workspace内 リモート全部", 1000)
	local pg = LP:FindFirstChild("PlayerGui")
	if pg then F.scan(pg, classes, "PlayerGui内 リモート全部", 500) end
	-- 接続先(getconnectionsがあれば)
	if type(getconnections) == "function" then
		F.sec("リモート受信側の接続先")
		local ok, desc = pcall(function() return RS:GetDescendants() end)
		if ok then
			local byScript, noConn, withConn = {}, {}, 0
			for _, inst in ipairs(desc) do
				if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
					local ok2, conns = pcall(getconnections, inst.OnClientEvent)
					if ok2 and conns and #conns > 0 then
						withConn = withConn + 1
						F.add(F.path(inst) .. " 接続" .. #conns .. "件")
						for _, c in ipairs(conns) do
							local ok3, fn = pcall(function() return c.Function end)
							F.add("  " .. (ok3 and fn and F.fnInfo(fn) or "関数不明")
								.. " 有効=" .. tostring(pcall(function() return c.Enabled end) and c.Enabled))
							local src = "不明"
							if ok3 and fn then
								local ok4, info = pcall(debug.info, fn, "s")
								if ok4 and info then src = tostring(info) end
							end
							byScript[src] = (byScript[src] or 0) + 1
						end
					else
						noConn[#noConn + 1] = F.path(inst)
					end
				end
			end
			F.sec("接続先の集計(受け手ごと)")
			local rows = {}
			for src, cnt in pairs(byScript) do rows[#rows + 1] = { src = src, cnt = cnt } end
			table.sort(rows, function(a, b) return a.cnt > b.cnt end)
			for _, r in ipairs(rows) do F.add(r.cnt .. "件  " .. r.src) end
			F.sec("受信接続なしのリモート(送信専用候補) " .. #noConn .. "件 / 接続あり " .. withConn .. "件")
			for _, path in ipairs(noConn) do F.add(path) end
		end
	end
end

function F.interesting()
	local classes = {}
	for _, c in ipairs({ "Tool", "ModuleScript", "LocalScript", "Script", "Animation",
		"IntValue", "NumberValue", "StringValue", "BoolValue", "ObjectValue",
		"CFrameValue", "Vector3Value", "Color3Value", "Humanoid", "SpawnLocation",
		"ProximityPrompt", "ClickDetector", "Attachment", "Motor6D", "Weld",
		"WeldConstraint", "Highlight", "ForceField", "BodyVelocity", "BodyGyro",
		"LinearVelocity", "AngularVelocity", "AlignPosition", "AlignOrientation" }) do
		classes[c] = true
	end
	F.scan(RS, classes, "RS内 重要クラス全部", 6000)
	F.scan(workspace, classes, "Workspace内 重要クラス全部(マップ部品は除く)", 6000)
end

function F.fullDump()
	if S.busy then return end
	S.busy = true
	task.spawn(function()
		local t0 = os.clock()
		F.add("")
		F.add("######## 全ダンプ開始 " .. os.date("%H:%M:%S") .. " ########")
		local steps = {
			F.env, F.services,
			function()
				F.topCounts(RS, "RS直下の内訳(子孫件数)")
				F.tree(RS, 40000, 20, "ReplicatedStorage全ツリー(Content配下は省略)", function(inst, depth)
					return depth == 1 and inst.Name == "Content"
				end)
			end,
			function()
				local rf = game:GetService("ReplicatedFirst")
				F.tree(rf, 5000, 16, "ReplicatedFirst全ツリー")
			end,
			function() F.tree(game:GetService("StarterPlayer"), 5000, 16, "StarterPlayer全ツリー") end,
			function() F.tree(game:GetService("StarterGui"), 5000, 16, "StarterGui全ツリー") end,
			function() F.tree(game:GetService("StarterPack"), 2000, 12, "StarterPack全ツリー") end,
			function() F.tree(game:GetService("Teams"), 500, 8, "Teams全ツリー") end,
			function() F.tree(game:GetService("Lighting"), 1000, 8, "Lighting全ツリー") end,
			function() F.tree(workspace, 3000, 3, "Workspace上位3階層") end,
			F.interesting, F.remotes, F.players,
		}
		for i, step in ipairs(steps) do
			local ok, err = pcall(step)
			if not ok then F.add("!! 手順" .. i .. "失敗: " .. tostring(err)) end
			if S.status then S.status.Text = "ダンプ中 " .. i .. "/" .. #steps end
			task.wait()
		end
		F.add("######## 全ダンプ完了 " .. #S.lines .. "行 / " .. F.num(os.clock() - t0) .. "秒 ########")
		if S.status then S.status.Text = "完了 " .. #S.lines .. "行 → 保存押して" end
		S.busy = false
	end)
end

-- ---------- モジュール解析(任意・別ボタン) ----------
function F.dumpTableKeys(label, tbl, depth)
	F.add(label .. " = " .. F.val(tbl, 4 - (depth or 2)))
end
function F.modules()
	if S.busy then return end
	S.busy = true
	task.spawn(function()
		F.sec("モジュール解析(require結果の中身)")
		F.add("※未読込モジュールはrequireで実行される。壊れたら再参加で戻る")
		local roots = { RS, game:GetService("ReplicatedFirst"), game:GetService("StarterPlayer") }
		local n, okN = 0, 0
		for _, root in ipairs(roots) do
			local ok, desc = pcall(function() return root:GetDescendants() end)
			if ok then
				for _, inst in ipairs(desc) do
					if inst:IsA("ModuleScript") then
						n = n + 1
						if n > 400 then F.add("...400件で打ち切り") break end
						if n % 20 == 0 then task.wait() end
						local ok2, res = pcall(require, inst)
						if ok2 then
							okN = okN + 1
							F.add("■ " .. F.path(inst) .. " → " .. typeof(res))
							if type(res) == "table" or type(res) == "function" then
								F.add("  " .. F.val(res, 2))
							else
								F.add("  " .. F.val(res))
							end
						else
							F.add("■ " .. F.path(inst) .. " → require失敗: " .. tostring(res))
						end
					end
				end
			end
		end
		F.add("-- モジュール " .. n .. "件中 " .. okN .. "件読めた")
		-- 実行中LocalScriptの環境
		if type(getsenv) == "function" then
			F.sec("実行中スクリプトの環境(getsenv)")
			local spots = { LP:FindFirstChild("PlayerGui"), LP:FindFirstChild("PlayerScripts"), LP.Character }
			for _, root in ipairs(spots) do
				if root then
					local ok, desc = pcall(function() return root:GetDescendants() end)
					if ok then
						for _, inst in ipairs(desc) do
							if inst:IsA("LocalScript") then
								local ok2, env = pcall(getsenv, inst)
								if ok2 and type(env) == "table" then
									local keys = {}
									for k, v in pairs(env) do
										if type(k) == "string" then
											keys[#keys + 1] = k .. ":" .. typeof(v)
										end
									end
									if #keys > 0 then
										table.sort(keys)
										F.add("■ " .. F.path(inst))
										F.add("  " .. table.concat(keys, ", "))
									end
								end
							end
						end
					end
				end
			end
		end
		if S.status then S.status.Text = "モジュール完了 → 保存押して" end
		S.busy = false
	end)
end

-- ---------- GC解析(任意・別ボタン) ----------
local KEYWORDS = { "knife", "gun", "throw", "shoot", "fire", "reload", "combat",
	"input", "madwork", "weapon", "damage", "hit", "aim", "trigger", "action",
	"controller", "remote", "packet", "network", "state", "fsm", "cooldown" }
function F.hitKeyword(s)
	s = string.lower(tostring(s))
	for _, k in ipairs(KEYWORDS) do
		if string.find(s, k, 1, true) then return k end
	end
	return nil
end
function F.gc()
	if S.busy then return end
	if type(getgc) ~= "function" then
		F.add("getgcが無い環境。GC解析不可")
		if S.status then S.status.Text = "getgc無し" end
		return
	end
	S.busy = true
	task.spawn(function()
		F.sec("GC解析(キーワード一致の関数/テーブル)")
		local ok, all = pcall(getgc, true)
		if not ok or type(all) ~= "table" then
			ok, all = pcall(getgc)
		end
		if not ok or type(all) ~= "table" then
			F.add("getgc失敗: " .. tostring(all))
			S.busy = false
			return
		end
		F.add("GC総数=" .. #all)
		local hits, scanned = 0, 0
		for _, obj in ipairs(all) do
			scanned = scanned + 1
			if scanned % 5000 == 0 then
				task.wait()
				if S.status then S.status.Text = "GC " .. scanned .. "/" .. #all end
			end
			if hits >= 500 then F.add("...500件で打ち切り") break end
			if type(obj) == "function" then
				local ok2, info = pcall(function() return debug.getinfo(obj, "nS") end)
				if ok2 and type(info) == "table" then
					local kw = F.hitKeyword(info.name or "") or F.hitKeyword(info.source or "")
					if kw then
						hits = hits + 1
						F.add("■関数[" .. kw .. "] " .. F.fnInfo(obj))
						-- 定数
						if type(getconstants) == "function" then
							local ok3, consts = pcall(getconstants, obj)
							if ok3 and type(consts) == "table" and #consts > 0 then
								local p = {}
								for i, c in ipairs(consts) do
									if i > 40 then p[#p + 1] = "..." break end
									p[#p + 1] = F.val(c)
								end
								F.add("  定数: " .. table.concat(p, ", "))
							end
						end
						-- upvalue
						if type(getupvalues) == "function" then
							local ok4, ups = pcall(getupvalues, obj)
							if ok4 and type(ups) == "table" and #ups > 0 then
								local p = {}
								for i, u in ipairs(ups) do
									if i > 20 then p[#p + 1] = "..." break end
									p[#p + 1] = "[" .. i .. "]" .. F.val(u, 3)
								end
								F.add("  upvalue: " .. table.concat(p, ", "))
							end
						end
					end
				end
			elseif type(obj) == "table" then
				local ok2, keys = pcall(function()
					local ks = {}
					for k in pairs(obj) do
						if type(k) == "string" and F.hitKeyword(k) then ks[#ks + 1] = k end
						if #ks >= 12 then break end
					end
					return ks
				end)
				if ok2 and keys and #keys >= 2 then
					hits = hits + 1
					F.add("■テーブル 一致キー: " .. table.concat(keys, ","))
					F.add("  " .. F.val(obj, 3))
				end
			end
		end
		F.add("-- GC走査 " .. scanned .. "件 / 一致 " .. hits .. "件")
		if S.status then S.status.Text = "GC完了 → 保存押して" end
		S.busy = false
	end)
end

-- ---------- リモート監視 ----------
function F.spyLog(dir, inst, method, ...)
	local args = { ... }
	local p = {}
	for i = 1, select("#", ...) do
		p[i] = F.val(args[i])
	end
	local caller = ""
	if type(getcallingscript) == "function" then
		local ok, cs = pcall(getcallingscript)
		if ok and cs then caller = " from=" .. F.path(cs) end
	end
	F.add(string.format("[%s %s] %s:%s(%s)%s",
		os.date("%H:%M:%S"), dir, F.path(inst), method, table.concat(p, ", "), caller))
end
function F.setSpy(on)
	S.spy = on
	if on and not S.hookInstalled then
		if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
			local old
			local wrap = function(self, ...)
				local method = getnamecallmethod()
				if S.spy and (method == "FireServer" or method == "InvokeServer"
					or method == "Fire" or method == "Invoke") then
					local mine = false
					if type(checkcaller) == "function" then
						local ok, c = pcall(checkcaller)
						mine = ok and c
					end
					if not mine then
						pcall(F.spyLog, "送信", self, method, ...)
					end
				end
				return old(self, ...)
			end
			if type(newcclosure) == "function" then wrap = newcclosure(wrap) end
			local ok, res = pcall(hookmetamethod, game, "__namecall", wrap)
			if ok then
				old = res
				S.hookInstalled = true
				F.add("送信監視フック設置OK")
			else
				F.add("送信監視フック失敗: " .. tostring(res))
			end
		else
			F.add("hookmetamethodが無い環境。送信監視不可(受信のみ)")
		end
	end
	-- 受信側
	for _, c in ipairs(S.spyConns) do pcall(function() c:Disconnect() end) end
	S.spyConns = {}
	if on then
		local function watch(inst)
			if inst:IsA("RemoteEvent") or inst:IsA("UnreliableRemoteEvent") then
				local ok, conn = pcall(function()
					return inst.OnClientEvent:Connect(function(...)
						if S.spy then pcall(F.spyLog, "受信", inst, "OnClientEvent", ...) end
					end)
				end)
				if ok and conn then S.spyConns[#S.spyConns + 1] = conn end
			end
		end
		local ok, desc = pcall(function() return RS:GetDescendants() end)
		if ok then for _, inst in ipairs(desc) do watch(inst) end end
		local ok2, conn2 = pcall(function()
			return RS.DescendantAdded:Connect(watch)
		end)
		if ok2 and conn2 then S.spyConns[#S.spyConns + 1] = conn2 end
		F.add("リモート監視ON(受信接続 " .. #S.spyConns .. "件)。撃つ/投げる/リロード等を試して")
	else
		F.add("リモート監視OFF")
	end
	if S.spyBtn then
		S.spyBtn.Text = on and "監視: ON" or "リモート監視"
	end
end

-- ---------- 保存/コピー ----------
function F.save(quiet)
	local text = table.concat(S.lines, "\n")
	local fname = S.fileName
	if type(writefile) == "function" then
		local ok, err = pcall(writefile, fname, text)
		if ok then
			if not quiet then
				if S.status then S.status.Text = "保存OK(Delta/workspace): " .. fname .. " (" .. #text .. "字)" end
				F.add("保存OK: " .. fname)
			end
			return
		end
		F.add("保存失敗: " .. tostring(err))
	end
	if type(setclipboard) == "function" then
		pcall(setclipboard, text)
		if S.status then S.status.Text = "ファイル不可→コピーした" end
	else
		if S.status then S.status.Text = "保存もコピーも不可な環境" end
	end
end
function F.copy()
	local text = table.concat(S.lines, "\n")
	if type(setclipboard) == "function" then
		local ok = pcall(setclipboard, text)
		if S.status then S.status.Text = ok and ("コピーOK " .. #text .. "字") or "コピー失敗" end
	else
		if S.status then S.status.Text = "setclipboard無し" end
	end
end

function F.auto()
	if S.busy then return end
	task.spawn(function()
		local function waitIdle()
			local t0 = os.clock()
			while S.busy and os.clock() - t0 < 900 do task.wait(0.25) end
		end
		F.add("######## 全部自動 開始 " .. os.date("%H:%M:%S") .. " ########")
		if S.status then S.status.Text = "自動実行中…終わるまで待って" end
		F.fullDump() waitIdle()
		F.modules() waitIdle()
		F.gc() waitIdle()
		F.add("######## 全部自動: ダンプ/モジュール/GC完了。保存する ########")
		F.save()
		F.setSpy(true)
		F.add("######## 全部自動 完了。監視ONのまま撃つ/投げる/リロード/武器切替して、最後に保存を押して ########")
		if S.status then S.status.Text = "自動完了・保存済み。監視ON→撃つ/投げる/リロード→最新ファイルを送って" end
		for _ = 1, 90 do
			task.wait(20)
			if not S.alive then break end
			if not S.busy then F.save(true) end
		end
	end)
end

-- ---------- UI ----------
local gui = Instance.new("ScreenGui")
gui.Name = "mvs2probe"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
local parent = nil
pcall(function() parent = LP:WaitForChild("PlayerGui", 5) end)
gui.Parent = parent or game:GetService("CoreGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(300, 238)
frame.Position = UDim2.new(0.5, -150, 0, 70)
frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
frame.BackgroundTransparency = 0.12
frame.BorderSizePixel = 0
frame.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 14)
corner.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "mvs2 probe"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.BuilderSansBold
title.TextSize = 15
title.Parent = frame

S.status = Instance.new("TextLabel")
S.status.Size = UDim2.new(1, -16, 0, 34)
S.status.Position = UDim2.fromOffset(8, 30)
S.status.BackgroundTransparency = 1
S.status.Text = "自動で調べてる…終わるまで待って"
S.status.TextColor3 = Color3.fromRGB(180, 190, 210)
S.status.Font = Enum.Font.BuilderSans
S.status.TextSize = 12
S.status.TextWrapped = true
S.status.Parent = frame

local defs = {
	{ "全部自動", F.auto },
	{ "全ダンプ", F.fullDump },
	{ "リモート監視", function() F.setSpy(not S.spy) end },
	{ "モジュール", F.modules },
	{ "GC解析", F.gc },
	{ "保存", F.save },
	{ "コピー", F.copy },
}
for i, d in ipairs(defs) do
	local b = Instance.new("TextButton")
	local col = (i - 1) % 3
	local row = math.floor((i - 1) / 3)
	b.Size = UDim2.fromOffset(90, 40)
	b.Position = UDim2.fromOffset(8 + col * 96, 70 + row * 48)
	b.BackgroundColor3 = Color3.fromRGB(34, 38, 52)
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.BuilderSansBold
	b.TextSize = 13
	b.Text = d[1]
	b.AutoButtonColor = true
	b.Parent = frame
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	if i == 3 then S.spyBtn = b end
	b.Activated:Connect(function()
		local ok, err = pcall(d[2])
		if not ok then
			F.add("!!ボタン失敗: " .. tostring(err))
			S.status.Text = "失敗: " .. tostring(err)
		end
	end)
end

local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(30, 30)
close.Position = UDim2.new(1, -34, 0, 2)
close.BackgroundTransparency = 1
close.Text = "×"
close.TextColor3 = Color3.fromRGB(255, 255, 255)
close.Font = Enum.Font.BuilderSansBold
close.TextSize = 18
close.Parent = frame
close.Activated:Connect(function()
	S.alive = false
	F.setSpy(false)
	gui:Destroy()
end)

-- ドラッグ(タッチ/マウス両対応)
local dragging, dragStart, frameStart = false, nil, nil
title.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		frameStart = frame.Position
	end
end)
game:GetService("UserInputService").InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local delta = input.Position - dragStart
		frame.Position = UDim2.new(frameStart.X.Scale, frameStart.X.Offset + delta.X,
			frameStart.Y.Scale, frameStart.Y.Offset + delta.Y)
	end
end)
game:GetService("UserInputService").InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
	end
end)
title.Active = true

F.add("mvs2_probe v4 起動 " .. os.date("%Y-%m-%d %H:%M:%S"))
if game.PlaceId ~= 13429790955 then
	F.add("注意: PlaceId=" .. game.PlaceId .. " (本家は13429790955。サブプレイスかも)")
end
pcall(F.env)
pcall(F.remotes)
S.status.Text = "自動で調べてる…終わるまで待って"
F.auto()
