local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
if not LP then return end

local genv = (type(getgenv) == "function" and getgenv()) or _G
local prev = genv.__FEARLESS_MINI
if prev and prev.Running then
	prev.Running = false
	if prev.Unload then pcall(prev.Unload) end
end

local M = { Running = true, RemoteCount = {}, Recent = {}, SpyOn = true, SpyHooked = false, SpyNote = "", Dump = "" }
genv.__FEARLESS_MINI = M
local panelBig = false
local PANEL_SMALL = UDim2.new(0.42, 0, 0.5, 0)
local PANEL_BIG = UDim2.new(0.6, 0, 0.66, 0)
local REMOTE_CAP = 80
local GUI_CAP = 30
local AGG_CAP = 20
local RECENT_CAP = 25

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
local function fullName(inst)
	local parts = {}
	local cur = inst
	local guard = 0
	while cur and guard < 14 do
		local ok, n = pcall(function() return cur.Name end)
		if not ok or not n then break end
		table.insert(parts, 1, tostring(n))
		local ok2, par = pcall(function() return cur.Parent end)
		if not ok2 then break end
		cur = par
		guard += 1
	end
	return table.concat(parts, "/")
end
local function recordCall(self, method, args)
	if not M.Running or not M.SpyOn then return end
	local path = fullName(self)
	if path == "" then path = tostring(self) end
	M.RemoteCount[path] = (M.RemoteCount[path] or 0) + 1
	local parts = {}
	for i, a in ipairs(args) do if i <= 6 then parts[#parts + 1] = argStr(a) end end
	table.insert(M.Recent, 1, method .. " " .. path .. " (" .. table.concat(parts, ", ") .. ")")
	while #M.Recent > RECENT_CAP do table.remove(M.Recent) end
end
M.RecordCall = recordCall

local REMOTE_CLASSES = { "RemoteEvent", "RemoteFunction", "UnreliableRemoteEvent", "BindableEvent", "BindableFunction" }
local function isRemote(inst)
	for _, c in ipairs(REMOTE_CLASSES) do
		local ok, r = pcall(function() return inst:IsA(c) end)
		if ok and r then return c end
	end
	return nil
end

local function buildDump()
	local L = {}
	local function add(s) L[#L + 1] = s end
	add("===== MINI =====")
	add(("PlaceId=%s GameId=%s"):format(tostring(game.PlaceId), tostring(game.GameId)))
	local agent = nil
	pcall(function() agent = LP:GetAttribute("Agent") end)
	add(("LP=%s Team=%s Agent=%s"):format(LP.Name, tostring(LP.Team), tostring(agent)))
	add("===== TOOLS =====")
	local tools = {}
	local char = LP.Character
	if char then for _, v in ipairs(char:GetChildren()) do if v:IsA("Tool") then tools[#tools + 1] = v end end end
	local bp = LP:FindFirstChildOfClass("Backpack")
	if bp then for _, v in ipairs(bp:GetChildren()) do if v:IsA("Tool") then tools[#tools + 1] = v end end end
	local names = {}
	for _, t in ipairs(tools) do names[#names + 1] = t.Name end
	add("TOOLS: " .. (#names > 0 and table.concat(names, ", ") or "(なし)"))
	for _, t in ipairs(tools) do
		local kids = {}
		for i, c in ipairs(t:GetChildren()) do
			if i > 8 then break end
			kids[#kids + 1] = c.Name .. "(" .. c.ClassName .. ")"
		end
		add("  " .. t.Name .. " 子: " .. (#kids > 0 and table.concat(kids, ", ") or "(なし)"))
	end
	add("===== REMOTES =====")
	local remoteLines = {}
	local totalRemotes = 0
	local function walkRemotes(node, prefix)
		for _, ch in ipairs(node:GetChildren()) do
			local p = prefix .. "/" .. ch.Name
			local cls = isRemote(ch)
			if cls then
				totalRemotes += 1
				if #remoteLines < REMOTE_CAP then remoteLines[#remoteLines + 1] = p .. " [" .. cls .. "]" end
			end
			walkRemotes(ch, p)
		end
	end
	local svcDefs = {
		{ "ReplicatedStorage", "RS" },
		{ "ReplicatedFirst", "RF" },
		{ "StarterPack", "SP" },
		{ "StarterPlayer", "StarterPlayer" },
	}
	for _, def in ipairs(svcDefs) do
		local ok, svc = pcall(function() return game:GetService(def[1]) end)
		if ok and svc then pcall(function() walkRemotes(svc, def[2]) end) end
	end
	for _, l in ipairs(remoteLines) do add(l) end
	if totalRemotes > #remoteLines then add(("...(リモート %d 件中 %d 件省略)"):format(totalRemotes, totalRemotes - #remoteLines)) end
	if totalRemotes == 0 then add("(リモートなし)") end
	add("===== MODULES(RS) =====")
	local modNames = {}
	local okRS, rs = pcall(function() return game:GetService("ReplicatedStorage") end)
	if okRS and rs then
		pcall(function()
			for _, d in ipairs(rs:GetDescendants()) do
				if d:IsA("ModuleScript") and #modNames < 60 then modNames[#modNames + 1] = d.Name end
			end
		end)
	end
	add(#modNames > 0 and table.concat(modNames, ", ") or "(なし)")
	add("===== GUI BUTTONS =====")
	local btnLines = {}
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if pg then
		local keys = { "fire", "shoot", "ability", "ult", "skill", "reload", "jump", "crouch" }
		local function btnText(b)
			local t = ""
			pcall(function() if b.Text then t = tostring(b.Text) end end)
			if t == "" then
				for _, d in ipairs(b:GetDescendants()) do
					if d:IsA("TextLabel") or d:IsA("TextButton") then
						pcall(function() if d.Text then t = tostring(d.Text) end end)
						if t ~= "" then break end
					end
				end
			end
			return t
		end
		local function walkGui(node, prefix)
			for _, ch in ipairs(node:GetChildren()) do
				local p = prefix .. "/" .. ch.Name
				if ch:IsA("GuiButton") then
					local txt = btnText(ch)
					local hay = string.lower(ch.Name .. " " .. txt)
					for _, k in ipairs(keys) do
						if string.find(hay, k, 1, true) then
							if #btnLines < GUI_CAP then btnLines[#btnLines + 1] = p .. " text=" .. string.sub(txt, 1, 30) end
							break
						end
					end
				end
				walkGui(ch, p)
			end
		end
		pcall(function() walkGui(pg, "PlayerGui") end)
	end
	for _, l in ipairs(btnLines) do add(l) end
	if #btnLines == 0 then add("(該当ボタンなし)") end
	add("===== WORKSPACE =====")
	local wsNames = {}
	pcall(function() for _, c in ipairs(workspace:GetChildren()) do wsNames[#wsNames + 1] = c.Name end end)
	add("WS: " .. (#wsNames > 0 and table.concat(wsNames, ", ") or "(なし)"))
	add("===== SPY =====")
	if M.SpyNote ~= "" then add(M.SpyNote) end
	local rows = {}
	for name, c in pairs(M.RemoteCount) do rows[#rows + 1] = { name, c } end
	table.sort(rows, function(x, y) return x[2] > y[2] end)
	for i, r in ipairs(rows) do
		if i > AGG_CAP then break end
		add(("REMOTE x%d %s"):format(r[2], r[1]))
	end
	if #rows == 0 then add("(まだ発射記録なし。撃つと貯まる)") end
	for _, l in ipairs(M.Recent) do add("LOG " .. l) end
	M.Dump = table.concat(L, "\n")
	return M.Dump
end
M.BuildDump = buildDump

local oldNamecall = nil
local function setSpy(on)
	M.SpyOn = on
	if not on or M.SpyHooked then return end
	if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
		M.SpyNote = "SPY不可: hookmetamethodなし"
		return
	end
	local ok = pcall(function()
		local mt = getrawmetatable(game)
		oldNamecall = mt.__namecall
		setreadonly(mt, false)
		mt.__namecall = newcclosure(function(self, ...)
			local method = getnamecallmethod()
			if method == "FireServer" or method == "InvokeServer" or method == "Fire" or method == "Invoke" then
				local args = { ... }
				pcall(function() recordCall(self, method, args) end)
			end
			return oldNamecall(self, ...)
		end)
		setreadonly(mt, true)
		M.SpyHooked = true
	end)
	if not ok then M.SpyNote = "SPYフック失敗" end
end
M.SetSpy = setSpy
setSpy(true)

local gui, bodyLabel, spyLabel, scrollFrame = nil, nil, nil, nil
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
local function refreshPanel()
	local txt = buildDump()
	if bodyLabel then setBody(txt) end
	return txt
end
M.Refresh = refreshPanel

local function buildPanel()
	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then return end
	gui = Instance.new("ScreenGui")
	gui.Name = "mini" .. tostring(math.random(10000, 99999))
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
	title.Text = "Fearless ミニプローブ（ドラッグで移動）"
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
	sizeBtn.Activated:Connect(function()
		panelBig = not panelBig
		frame.Size = panelBig and PANEL_BIG or PANEL_SMALL
		sizeBtn.Text = panelBig and "－" or "＋"
	end)
	spyLabel = Instance.new("TextLabel")
	spyLabel.Text = "スパイ: ON（撃つだけで記録される）"
	spyLabel.Size = UDim2.new(1, -12, 0, 16)
	spyLabel.Position = UDim2.new(0, 6, 0, 22)
	spyLabel.BackgroundTransparency = 1
	spyLabel.TextColor3 = Color3.fromRGB(255, 210, 120)
	spyLabel.TextSize = 11
	spyLabel.TextXAlignment = Enum.TextXAlignment.Left
	spyLabel.Parent = frame
	scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Size = UDim2.new(1, -10, 1, -108)
	scrollFrame.Position = UDim2.new(0, 5, 0, 40)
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
	local function mkBtn(txt, col, cb)
		local b = Instance.new("TextButton")
		b.Text = txt
		b.Size = UDim2.new(1 / 4, -6, 0, 30)
		b.Position = UDim2.new((col - 1) / 4, 3, 1, -34)
		b.BackgroundColor3 = Color3.fromRGB(40, 40, 58)
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.TextSize = 13
		b.Parent = frame
		b.Activated:Connect(cb)
		return b
	end
	mkBtn("再取得", 1, function() refreshPanel() end)
	mkBtn("スパイON/OFF", 2, function()
		setSpy(not M.SpyOn)
		if spyLabel then spyLabel.Text = "スパイ: " .. (M.SpyOn and "ON（撃つだけで記録される）" or "OFF") end
		refreshPanel()
	end)
	mkBtn("コピー", 3, function()
		local txt = refreshPanel()
		local done = false
		if type(setclipboard) == "function" then done = pcall(function() setclipboard(txt) end) end
		if not done then print(txt) end
		if spyLabel then spyLabel.Text = done and "コピーした（チャットに貼って送って）" or "コンソールに出力した" end
	end)
	mkBtn("終了", 4, function() M.Unload() end)
	gui.Parent = pg
	refreshPanel()
	M.PanelBuilt = true
end
pcall(buildPanel)

function M.Unload()
	M.Running = false
	if gui then pcall(function() gui:Destroy() end) gui = nil end
end

refreshPanel()
pcall(function()
	task.spawn(function()
		while M.Running do
			task.wait(3)
			if M.Running then pcall(refreshPanel) end
		end
	end)
end)
