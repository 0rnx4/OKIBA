local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
if not LP then return end

local genv = (type(getgenv) == "function" and getgenv()) or _G
local prev = genv.__FEARLESS_PROBE
if prev and prev.Running then
	prev.Running = false
	if prev.Unload then pcall(prev.Unload) end
end

local P = { Running = true, Lines = {}, RemoteLog = {}, RemoteCount = {}, InputLog = {}, SpyOn = false }
genv.__FEARLESS_PROBE = P
local panelBig = false
local PANEL_SMALL = UDim2.new(0.42, 0, 0.5, 0)
local PANEL_BIG = UDim2.new(0.6, 0, 0.66, 0)

local function add(fmt, ...)
	local ok, line = pcall(string.format, fmt, ...)
	P.Lines[#P.Lines + 1] = ok and line or tostring(fmt)
end
local function argStr(v)
	local t = type(v)
	if t == "string" then return '"' .. string.sub(v, 1, 40) .. '"'
	elseif t == "number" or t == "boolean" then return tostring(v)
	elseif t == "table" then return "{table}"
	else
		local ok, n = pcall(function() return v.Name end)
		if ok and n then return typeof(v) .. ":" .. tostring(n) end
		return t
	end
end
local function dumpAttrs(obj, label)
	local ok, attrs = pcall(function() return obj:GetAttributes() end)
	if ok and attrs then
		for k, v in pairs(attrs) do add("  ATTR %s.%s = %s", label, tostring(k), argStr(v)) end
	end
end
local function dumpTree(root, maxDepth, cap)
	if not root then add("(なし)") return end
	local count = 0
	local function walk(node, depth, prefix)
		if count >= cap then return end
		for _, ch in ipairs(node:GetChildren()) do
			count += 1
			local extra = ""
			if ch:IsA("RemoteEvent") or ch:IsA("RemoteFunction") or ch:IsA("UnreliableRemoteEvent") or ch:IsA("BindableEvent") or ch:IsA("BindableFunction") then
				extra = " ★REMOTE:" .. ch.ClassName
			elseif ch:IsA("BasePart") then
				local ok, sz = pcall(function() return ch.Size end)
				if ok and sz then extra = (" size=(%.1f,%.1f,%.1f)"):format(sz.X, sz.Y, sz.Z) end
			elseif ch:IsA("NumberValue") or ch:IsA("IntValue") then
				extra = " value=" .. tostring(ch.Value)
			elseif ch:IsA("StringValue") then
				extra = " value=" .. string.sub(tostring(ch.Value), 1, 40)
			elseif ch:IsA("BoolValue") then
				extra = " value=" .. tostring(ch.Value)
			end
			add("%s%s [%s]%s", prefix, ch.Name, ch.ClassName, extra)
			if depth < maxDepth then walk(ch, depth + 1, prefix .. "  ") end
			if count >= cap then add("  ...(上限で打ち切り)") return end
		end
	end
	walk(root, 1, "")
end

local function sectionBasic()
	add("===== 基本情報 =====")
	add("PlaceId=%s GameId(Universe)=%s JobId=%s", tostring(game.PlaceId), tostring(game.GameId), tostring(game.JobId))
	add("LP=%s UserId=%s Team=%s", LP.Name, tostring(LP.UserId), tostring(LP.Team))
	dumpAttrs(LP, "LP")
	local cam = workspace.CurrentCamera
	if cam then
		add("ViewportSize=(%d,%d) FOV=%s CameraType=%s", cam.ViewportSize.X, cam.ViewportSize.Y, tostring(cam.FieldOfView), tostring(cam.CameraType))
	end
	local okI, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	if okI and inset then add("GuiInset=(%d,%d)", inset.X, inset.Y) end
	local okM, ml = pcall(function() return UIS:GetMouseLocation() end)
	if okM and ml then add("MouseLocation=(%d,%d)", ml.X, ml.Y) end
	add("TouchEnabled=%s MouseEnabled=%s", tostring(UIS.TouchEnabled), tostring(UIS.MouseEnabled))
	add("PlaceId一致=%s (期待126053292546368)", tostring(game.PlaceId == 126053292546368))
	local okS, subj = pcall(function() return cam and cam.CameraSubject end)
	if okS and subj then add("CameraSubject=%s", tostring(subj)) end
end

local function sectionTeams()
	add("===== チーム構成 =====")
	local okT, teams = pcall(function() return game:GetService("Teams") end)
	if okT and teams then
		for _, t in ipairs(teams:GetChildren()) do
			add("TEAM %s color=%s members:", tostring(t.Name), tostring(t.TeamColor))
			for _, p in ipairs(Players:GetPlayers()) do
				local okP, pt = pcall(function() return p.Team end)
				if okP and pt == t then add("  - %s", p.Name) end
			end
		end
	else
		add("(Teamsサービスなし)")
	end
	for _, p in ipairs(Players:GetPlayers()) do
		add("PLAYER %s Team=%s TeamColor=%s", p.Name, tostring(p.Team), tostring(p.TeamColor))
		dumpAttrs(p, p.Name)
	end
end

local function sectionChar()
	add("===== 自キャラ構造 =====")
	local char = LP.Character
	if not char then add("(キャラなし)") return end
	dumpAttrs(char, "char")
	dumpTree(char, 3, 300)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then add("Humanoid Health=%s MaxHealth=%s WalkSpeed=%s RigType=%s", tostring(hum.Health), tostring(hum.MaxHealth), tostring(hum.WalkSpeed), tostring(hum.RigType)) end
	add("===== 他プレイヤー (最大4人) =====")
	local n = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character and n < 4 then
			n += 1
			add("-- %s Team=%s", p.Name, tostring(p.Team))
			dumpAttrs(p.Character, p.Name)
			local parts = {}
			for _, ch in ipairs(p.Character:GetChildren()) do parts[#parts + 1] = ch.Name .. "[" .. ch.ClassName .. "]" end
			add("  parts: %s", table.concat(parts, ", "))
			local h2 = p.Character:FindFirstChildOfClass("Humanoid")
			if h2 then add("  Health=%s", tostring(h2.Health)) end
		end
	end
end

local function sectionTools()
	add("===== ツール (キャラ+バックパック) =====")
	local function dumpTool(t)
		add("-- Tool: %s", t.Name)
		dumpAttrs(t, t.Name)
		dumpTree(t, 3, 120)
	end
	local char = LP.Character
	if char then for _, v in ipairs(char:GetChildren()) do if v:IsA("Tool") then dumpTool(v) end end end
	local bp = LP:FindFirstChildOfClass("Backpack")
	if bp then for _, v in ipairs(bp:GetChildren()) do if v:IsA("Tool") then dumpTool(v) end end end
end

local function sectionStorage()
	add("===== ReplicatedStorage =====")
	dumpTree(game:GetService("ReplicatedStorage"), 3, 500)
	add("===== ReplicatedFirst =====")
	pcall(function() dumpTree(game:GetService("ReplicatedFirst"), 2, 100) end)
	add("===== StarterPack =====")
	pcall(function() dumpTree(game:GetService("StarterPack"), 2, 100) end)
end

local function sectionScripts()
	add("===== PlayerScripts / StarterPlayerScripts =====")
	local ps = LP:FindFirstChild("PlayerScripts")
	if ps then dumpTree(ps, 3, 300) end
	pcall(function() dumpTree(game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"), 2, 150) end)
	pcall(function() dumpTree(game:GetService("StarterPlayer"):FindFirstChild("StarterCharacterScripts"), 2, 80) end)
end

local function sectionGui()
	add("===== PlayerGui (ボタン一覧) =====")
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then add("(PlayerGuiなし)") return end
	local tops = {}
	for _, v in ipairs(pg:GetChildren()) do tops[#tops + 1] = v.Name .. "[" .. v.ClassName .. "]" end
	add("TOP: %s", table.concat(tops, ", "))
	for _, v in ipairs(pg:GetDescendants()) do
		if v:IsA("GuiButton") then
			local txt = ""
			for _, c in ipairs(v:GetDescendants()) do
				if c:IsA("TextLabel") or c:IsA("TextButton") then txt = txt .. " " .. tostring(c.Text) end
			end
			local okP, pos = pcall(function() return v.AbsolutePosition end)
			local okS, sz = pcall(function() return v.AbsoluteSize end)
			local hay = string.lower(v.Name .. " " .. txt)
			local tag = ""
			if string.find(hay, "ability", 1, true) or string.find(hay, "skill", 1, true) or string.find(hay, "アビリティ", 1, true) or string.find(hay, "スキル", 1, true) or string.find(hay, "smoke", 1, true) or string.find(hay, "flash", 1, true) or string.find(hay, "スモーク", 1, true) or string.find(hay, "フラッシュ", 1, true) then tag = " ABILITY?" end
			if string.find(hay, "fire", 1, true) or string.find(hay, "shoot", 1, true) or string.find(hay, "発射", 1, true) or string.find(hay, "射撃", 1, true) then tag = tag .. " FIRE?" end
			add("BTN%s %s text=%q pos=%s size=%s visible=%s", tag, v.Name, string.sub(txt, 1, 40), okP and ("(%d,%d)"):format(pos.X, pos.Y) or "?", okS and ("(%d,%d)"):format(sz.X, sz.Y) or "?", tostring(v.Visible))
		end
	end
	add("===== PlayerGui ツリー =====")
	dumpTree(pg, 2, 250)
end

local function sectionWorkspace()
	add("===== Workspace 直下 =====")
	for _, ch in ipairs(workspace:GetChildren()) do
		add("%s [%s] 子=%d", ch.Name, ch.ClassName, #ch:GetChildren())
	end
end

local function sectionRemote()
	add("===== リモート集計 (スパイONで撃つと貯まる) =====")
	local rows = {}
	for name, c in pairs(P.RemoteCount) do rows[#rows + 1] = { name, c } end
	table.sort(rows, function(x, y) return x[2] > y[2] end)
	for i, r in ipairs(rows) do
		if i > 30 then break end
		add("REMOTE x%d %s", r[2], r[1])
	end
	for i, l in ipairs(P.RemoteLog) do
		if i > 40 then break end
		add("LOG %s", l)
	end
	add("===== 入力ログ (直近) =====")
	for _, l in ipairs(P.InputLog) do add("IN %s", l) end
end

local SECTION_DEFS = nil
local function buildReport()
	if not SECTION_DEFS then
		SECTION_DEFS = {
			{ "基本", function() sectionBasic() sectionTeams() end },
			{ "キャラ", sectionChar },
			{ "武器", sectionTools },
			{ "保管庫", function() sectionStorage() sectionScripts() end },
			{ "ボタン", sectionGui },
			{ "他", function() sectionWorkspace() sectionRemote() end },
		}
	end
	P.Sections = {}
	local parts = {}
	for _, def in ipairs(SECTION_DEFS) do
		P.Lines = {}
		pcall(def[2])
		local txt = table.concat(P.Lines, "\n")
		P.Sections[def[1]] = txt
		parts[#parts + 1] = txt
	end
	P.Lines = {}
	return table.concat(parts, "\n\n")
end
P.BuildReport = buildReport
P.PanelBig = function() return panelBig end
local sizeBtnRef = nil
P.TogglePanelSize = function()
	if sizeBtnRef then sizeBtnRef.Activated:Fire() end
end

local oldNamecall = nil
local spyHooked = false
local function setSpy(on)
	P.SpyOn = on
	if not on or spyHooked then return end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
		add("SPY不可: hookmetamethodなし")
		return
	end
	local ok = pcall(function()
		local mt = getrawmetatable(game)
		oldNamecall = mt.__namecall
		setreadonly(mt, false)
		mt.__namecall = newcclosure(function(self, ...)
			local method = getnamecallmethod()
			if P.Running and P.SpyOn and (method == "FireServer" or method == "InvokeServer") then
				local path = tostring(self)
				pcall(function() path = self:GetFullName() end)
				P.RemoteCount[path] = (P.RemoteCount[path] or 0) + 1
				if #P.RemoteLog < 200 then
					local args = { ... }
					local parts = {}
					for i, a in ipairs(args) do if i <= 6 then parts[#parts + 1] = argStr(a) end end
					table.insert(P.RemoteLog, 1, method .. " " .. path .. " (" .. table.concat(parts, ", ") .. ")")
				end
			end
			return oldNamecall(self, ...)
		end)
		setreadonly(mt, true)
		spyHooked = true
	end)
	if not ok then add("SPYフック失敗") end
end
P.SetSpy = setSpy

local conns = {}
local function conn(sig, fn)
	local ok, c = pcall(function() return sig:Connect(fn) end)
	if ok and c then conns[#conns + 1] = c end
	return c
end
conn(UIS.InputBegan, function(input)
	if #P.InputLog >= 20 then table.remove(P.InputLog) end
	local kc = ""
	pcall(function() kc = tostring(input.KeyCode) end)
	table.insert(P.InputLog, 1, ("%s %s pos=(%d,%d)"):format(tostring(input.UserInputType), kc, input.Position and input.Position.X or -1, input.Position and input.Position.Y or -1))
end)

local centerDraws = {}
local centerOn = false
local function setCenter(on)
	centerOn = on
	if type(Drawing) ~= "table" then return end
	if on and #centerDraws == 0 then
		local ok1, c = pcall(function() return Drawing.new("Circle") end)
		if ok1 then centerDraws[#centerDraws + 1] = c end
		for _ = 1, 4 do
			local ok2, l = pcall(function() return Drawing.new("Line") end)
			if ok2 then centerDraws[#centerDraws + 1] = l end
		end
		local ok3, t = pcall(function() return Drawing.new("Text") end)
		if ok3 then centerDraws[#centerDraws + 1] = t end
	end
	for _, d in ipairs(centerDraws) do d.Visible = on end
end
conn(RunService.RenderStepped, function()
	if not P.Running or not centerOn then return end
	local cam = workspace.CurrentCamera
	if not cam or #centerDraws == 0 then return end
	local vp = cam.ViewportSize
	local cx, cy = vp.X / 2, vp.Y / 2
	local circ = centerDraws[1]
	if circ then
		pcall(function()
			circ.Position = Vector2.new(cx, cy)
			circ.Radius = 120
			circ.NumSides = 48
			circ.Thickness = 2
			circ.Filled = false
			circ.Color = Color3.fromRGB(255, 255, 0)
			circ.Visible = true
		end)
	end
	for i = 2, 5 do
		local l = centerDraws[i]
		if l then
			pcall(function()
				l.Thickness = 2
				l.Color = Color3.fromRGB(255, 255, 0)
				l.Visible = true
				local g, len = 4, 14
				if i == 2 then l.From = Vector2.new(cx - g - len, cy) l.To = Vector2.new(cx - g, cy)
				elseif i == 3 then l.From = Vector2.new(cx + g, cy) l.To = Vector2.new(cx + g + len, cy)
				elseif i == 4 then l.From = Vector2.new(cx, cy - g - len) l.To = Vector2.new(cx, cy - g)
				else l.From = Vector2.new(cx, cy + g) l.To = Vector2.new(cx, cy + g + len) end
			end)
		end
	end
	local t = centerDraws[6]
	if t then
		pcall(function()
			t.Text = "中心テスト: 黄丸が照準と重なるか見て"
			t.Size = 16
			t.Center = true
			t.Outline = true
			t.Color = Color3.fromRGB(255, 255, 0)
			t.Position = Vector2.new(cx, cy - 150)
			t.Visible = true
		end)
	end
end)

local gui, bodyLabel, spyLabel, scrollFrame = nil, nil, nil, nil
local curSection = "基本"
local function setBody(txt)
	if not bodyLabel then return end
	bodyLabel.Text = txt
	local w = 640
	pcall(function() if scrollFrame and scrollFrame.AbsoluteSize.X > 40 then w = scrollFrame.AbsoluteSize.X - 16 end end)
	local h = 4200
	local ok, sz = pcall(function()
		return game:GetService("TextService"):GetTextSize(txt, 12, Enum.Font.Code, Vector2.new(w, 100000))
	end)
	if ok and sz then h = sz.Y + 24 end
	bodyLabel.Size = UDim2.new(1, -6, 0, h)
	if scrollFrame then scrollFrame.CanvasSize = UDim2.new(0, 0, 0, h + 12) end
end
local function showSection(name)
	curSection = name
	if P.Sections and P.Sections[name] then setBody(P.Sections[name]) end
end
local function refreshPanel()
	local txt = buildReport()
	print(txt)
	if bodyLabel then showSection(curSection) end
	return txt
end
local function buildPanel()
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	gui = Instance.new("ScreenGui")
	gui.Name = "probe" .. tostring(math.random(10000, 99999))
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	local frame = Instance.new("Frame")
	frame.Size = PANEL_SMALL
	frame.Position = UDim2.new(0.02, 0, 0.05, 0)
	frame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
	frame.BackgroundTransparency = 0.05
	frame.Active = true
	frame.Draggable = true
	frame.Parent = gui
	local title = Instance.new("TextLabel")
	title.Text = "Fearless 丸裸プローブ（ドラッグで移動）"
	title.Size = UDim2.new(1, -30, 0, 22)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.new(0, 6, 0, 0)
	title.Parent = frame
	local sizeBtn = Instance.new("TextButton")
	sizeBtn.Text = "＋"
	sizeBtn.Size = UDim2.new(0, 26, 0, 22)
	sizeBtn.Position = UDim2.new(1, -28, 0, 0)
	sizeBtn.BackgroundColor3 = Color3.fromRGB(44, 44, 62)
	sizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	sizeBtn.TextSize = 14
	sizeBtn.Parent = frame
	sizeBtnRef = sizeBtn
	sizeBtn.Activated:Connect(function()
		panelBig = not panelBig
		frame.Size = panelBig and PANEL_BIG or PANEL_SMALL
		sizeBtn.Text = panelBig and "－" or "＋"
	end)
	spyLabel = Instance.new("TextLabel")
	spyLabel.Text = "スパイ: OFF（ONにして撃つとリモートが見える）"
	spyLabel.Size = UDim2.new(1, -12, 0, 16)
	spyLabel.Position = UDim2.new(0, 6, 0, 22)
	spyLabel.BackgroundTransparency = 1
	spyLabel.TextColor3 = Color3.fromRGB(255, 210, 120)
	spyLabel.TextSize = 11
	spyLabel.TextXAlignment = Enum.TextXAlignment.Left
	spyLabel.Parent = frame
	local tabNames = { "基本", "キャラ", "武器", "保管庫", "ボタン", "他" }
	for i, name in ipairs(tabNames) do
		local tb = Instance.new("TextButton")
		tb.Text = name
		tb.Size = UDim2.new(1 / #tabNames, -4, 0, 26)
		tb.Position = UDim2.new((i - 1) / #tabNames, 2, 0, 40)
		tb.BackgroundColor3 = Color3.fromRGB(44, 44, 62)
		tb.TextColor3 = Color3.fromRGB(255, 255, 255)
		tb.TextSize = 13
		tb.Parent = frame
		tb.Activated:Connect(function() showSection(name) end)
	end
	scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Size = UDim2.new(1, -10, 1, -136)
	scrollFrame.Position = UDim2.new(0, 5, 0, 68)
	scrollFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 4200)
	scrollFrame.ScrollBarThickness = 8
	scrollFrame.Parent = frame
	bodyLabel = Instance.new("TextLabel")
	bodyLabel.Size = UDim2.new(1, -6, 0, 4200)
	bodyLabel.BackgroundTransparency = 1
	bodyLabel.TextColor3 = Color3.fromRGB(225, 225, 225)
	bodyLabel.TextSize = 12
	pcall(function() bodyLabel.Font = Enum.Font.Code end)
	bodyLabel.TextXAlignment = Enum.TextXAlignment.Left
	bodyLabel.TextYAlignment = Enum.TextYAlignment.Top
	bodyLabel.Text = "読み込み中..."
	bodyLabel.Parent = scrollFrame
	local function mkBtn(txt, col, row, ncols, cb)
		local b = Instance.new("TextButton")
		b.Text = txt
		b.Size = UDim2.new(1 / ncols, -6, 0, 30)
		b.Position = UDim2.new((col - 1) / ncols, 3, 1, row == 1 and -66 or -34)
		b.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = 13
		b.Parent = frame
		b.Activated:Connect(cb)
		return b
	end
	mkBtn("再集計", 1, 1, 4, function() refreshPanel() end)
	mkBtn("スパイON/OFF", 2, 1, 4, function()
		setSpy(not P.SpyOn)
		if spyLabel then spyLabel.Text = "スパイ: " .. (P.SpyOn and "ON（撃ってみて）" or "OFF") end
	end)
	mkBtn("中心テスト", 3, 1, 4, function() setCenter(not centerOn) end)
	mkBtn("閉じる", 4, 1, 4, function()
		frame.Visible = false
		if gui then
			local rb = gui:FindFirstChild("ReopenBtn")
			if rb then rb.Visible = true end
		end
	end)
	mkBtn("タブコピー", 1, 2, 4, function()
		refreshPanel()
		local txt = (P.Sections and P.Sections[curSection]) or ""
		if type(setclipboard) == "function" then pcall(function() setclipboard(txt) end) end
		if spyLabel then spyLabel.Text = curSection .. "タブだけコピーした（これを貼って）" end
	end)
	mkBtn("全文コピー", 2, 2, 4, function()
		local txt = refreshPanel()
		if type(setclipboard) == "function" then pcall(function() setclipboard(txt) end) end
		if spyLabel then spyLabel.Text = "コピーした（チャットに貼って送って）" end
	end)
	mkBtn("ファイル保存", 3, 2, 4, function()
		local txt = refreshPanel()
		if type(writefile) == "function" then pcall(function() writefile("fearless_probe_result.txt", txt) end) end
		if spyLabel then spyLabel.Text = "fearless_probe_result.txt に保存した" end
	end)
	mkBtn("終了", 4, 2, 4, function() P.Unload() end)
	local reopen = Instance.new("TextButton")
	reopen.Name = "ReopenBtn"
	reopen.Text = "探"
	reopen.Size = UDim2.new(0, 40, 0, 40)
	reopen.Position = UDim2.new(0, 8, 0, 76)
	reopen.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
	reopen.TextColor3 = Color3.fromRGB(255, 255, 255)
	reopen.TextSize = 16
	reopen.Visible = false
	reopen.Parent = gui
	reopen.Activated:Connect(function()
		frame.Visible = true
		reopen.Visible = false
	end)
	gui.Parent = pg
	refreshPanel()
	P.PanelBuilt = true
end
pcall(buildPanel)

function P.Unload()
	P.Running = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	for _, d in ipairs(centerDraws) do pcall(function() d:Remove() end) end
	centerDraws = {}
	if gui then pcall(function() gui:Destroy() end) gui = nil end
end

P.Refresh = refreshPanel
refreshPanel()
