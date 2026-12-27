--!strict
-- StarterPlayerScripts/Controllers/HudPanel.luau
-- LAYAR UTAMA: kartu misi & tombol bergambar di kiri, keadaan pemain di kanan, alat di bawah.
-- Modul ini hanya menggambar; isi dan akibat tombolnya diatur UIController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local VitalBars = require(script.Parent:WaitForChild("VitalBars"))
local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))
local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local QuestConfig = require(ReplicatedStorage.Configs.QuestConfig)

local HudPanel = {}

export type Actions = {
	Menu: () -> (), Map: () -> (), Story: () -> (), Sprint: () -> (), Photo: () -> (), Clean: () -> (), Demo: () -> (),
	Bag: () -> (), Food: () -> (), Tool: (number) -> (), Release: () -> (),
}
export type Tracker = { Title: string, Text: string, Picture: string, Now: number, Goal: number }

HudPanel.Tools = {
	{ Key = "Siram", Picture = "Siram", Shape = "siram", Label = "Siram", Hint = "Siram tanaman yang tanahnya kering" },
	{ Key = "Cangkul", Picture = "Cangkul", Shape = "cangkul", Label = "Cangkul", Hint = "Gemburkan petak yang kosong" },
	{ Key = "Bibit", Picture = "BibitTomat", Shape = "bibit", Label = "Bibit", Hint = "Tanam di petak yang sudah dicangkul" },
	{ Key = "Obat", Picture = "PestisidaNabati", Shape = "obat", Label = "Obat", Hint = "Periksa dan obati tanaman sakit" },
	{ Key = "Panen", Picture = "Panen", Shape = "panen", Label = "Panen", Hint = "Petik tanaman yang sudah matang" },
}
local QUEST_PICTURES = { "Kitab", "Kompas", "Gubuk", "Sarung", "BibitTomat", "Cangkul", "Koin", "PestisidaNabati", "Peta", "Lencana" }
local UPGRADED: { [string]: { string } } = {
	Siram = { "Siram", "PenyiramTembaga", "PenyiramEmas" },
	Cangkul = { "Cangkul", "CangkulBaja", "CangkulEmas" },
}
local EDGE = Color3.fromRGB(196, 200, 184)
local TRACK = Color3.fromRGB(221, 224, 212)
local SOFT = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Slot = { Card: Frame, Label: TextLabel, Stage: Frame, Key: TextLabel?, Picture: string }

local hideables: { GuiObject } = {}
local slots: { Slot } = {}
local quest: { [string]: any } = {}
local status: { [string]: any } = {}
local side: { [string]: any } = {}
local folded = false
local storyShown = false
local lastMoney: number? = nil
local hintToken = 0

local function card(parent: Instance): Frame
	local f = PanelKit.Box(parent, UITheme.Card, 8)
	f.BackgroundTransparency = 0.04
	PanelKit.Hooks().Stroke(f, EDGE, 1)
	return f
end

-- Kotak tombol bergambar: gambar di atas, nama di bawah
local function tile(parent: Instance, picture: string, shape: string, name: string, size: Vector2, pictureSize: number, onClick: () -> ()): (Frame, TextLabel, Frame)
	local f = PanelKit.Box(parent, UITheme.Card, 8)
	f.Name = name
	f.BackgroundTransparency = 0.04
	f.Size = UDim2.fromOffset(size.X, size.Y)
	PanelKit.Hooks().Stroke(f, EDGE, 1)
	local stage = Instance.new("Frame")
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.new(1, 0, 1, -17)
	stage.Parent = f
	PanelKit.Picture(stage, picture, pictureSize, UDim2.new(0.5, -pictureSize / 2, 0.5, -pictureSize / 2 + 1), shape)
	local lbl = PanelKit.Text(f, name, 12, UITheme.Ink, UITheme.Bold)
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.Position = UDim2.new(0, 2, 1, -19)
	lbl.Size = UDim2.new(1, -4, 0, 15)
	local btn = Instance.new("TextButton")
	btn.Text = ""
	btn.BackgroundTransparency = 1
	btn.Size = UDim2.fromScale(1, 1)
	btn.Parent = f
	PanelKit.Hooks().Feel(btn, f)
	btn.MouseButton1Click:Connect(function()
		PanelKit.Hooks().Click()
		onClick()
	end)
	return f, lbl, stage
end

-- ===== KIRI: misi, cerita, dan empat tombol =====
local LEFT_W = 276
local function layoutLeft(animate: boolean)
	local questH = if folded then 62 else 104
	local y = questH + 8
	local function move(obj: GuiObject, goal: { [string]: any })
		if animate then
			TweenService:Create(obj, SOFT, goal):Play()
		else
			for key, value in pairs(goal) do
				(obj :: any)[key] = value
			end
		end
	end
	move(quest.Card, { Size = UDim2.fromOffset(LEFT_W, questH) })
	quest.Desc.Visible = not folded
	quest.Story.Visible = storyShown and quest.Card.Visible
	if storyShown then
		move(quest.Story, { Position = UDim2.fromOffset(0, y) })
		y += 52 + 8
	end
	move(side.Row, { Position = UDim2.fromOffset(0, y) })
end

local function buildLeft(gui: Instance, scale: (GuiObject) -> (), on: Actions)
	-- Satu wadah berskala, jadi jarak antarkartu ikut mengecil di layar HP
	local host = Instance.new("Frame")
	host.Name = "SisiKiri"
	host.BackgroundTransparency = 1
	host.Position = UDim2.fromOffset(12, 10)
	host.Size = UDim2.fromOffset(LEFT_W, 260)
	host.Parent = gui
	scale(host)
	local c = card(host)
	c.Name = "KartuMisi"
	c.Size = UDim2.fromOffset(LEFT_W, 104)
	c.ClipsDescendants = true
	table.insert(hideables, c)
	quest.Card = c
	local stage = PanelKit.Box(c, PanelKit.Tints.Green, 7)
	stage.Position = UDim2.fromOffset(8, 8)
	stage.Size = UDim2.fromOffset(46, 46)
	quest.Stage = stage
	quest.Step = PanelKit.Text(c, "Misi 1 dari 10", 12, UITheme.Muted, UITheme.Medium)
	quest.Step.Position = UDim2.fromOffset(63, 7)
	quest.Step.Size = UDim2.fromOffset(120, 15)
	quest.Reward = PanelKit.Coin(c, "70", 12, UDim2.fromOffset(LEFT_W - 62, 5), 54)
	quest.Title = PanelKit.Text(c, "", 15, UITheme.Ink, UITheme.Bold)
	quest.Title.Position = UDim2.fromOffset(63, 23)
	quest.Title.Size = UDim2.fromOffset(LEFT_W - 72, 18)
	local track = PanelKit.Box(c, TRACK, 3)
	track.Position = UDim2.fromOffset(63, 46)
	track.Size = UDim2.fromOffset(LEFT_W - 63 - 50, 6)
	quest.Fill = PanelKit.Box(track, UITheme.Green, 3)
	quest.Fill.Size = UDim2.fromScale(0.04, 1)
	quest.Count = PanelKit.Text(c, "0/3", 12, UITheme.Ink, UITheme.Bold)
	quest.Count.TextXAlignment = Enum.TextXAlignment.Right
	quest.Count.Position = UDim2.fromOffset(LEFT_W - 48, 41)
	quest.Count.Size = UDim2.fromOffset(38, 15)
	quest.Desc = PanelKit.Text(c, "", 13, UITheme.Muted)
	quest.Desc.TextWrapped = true
	quest.Desc.TextYAlignment = Enum.TextYAlignment.Top
	quest.Desc.Position = UDim2.fromOffset(10, 63)
	quest.Desc.Size = UDim2.fromOffset(LEFT_W - 20, 34)
	local fold = Instance.new("TextButton")
	fold.Name = "LipatMisi"
	fold.Text = ""
	fold.BackgroundTransparency = 1
	fold.Size = UDim2.fromScale(1, 1)
	fold.Parent = c
	PanelKit.Hooks().Feel(fold, c)
	fold.MouseButton1Click:Connect(function()
		PanelKit.Hooks().Click()
		folded = not folded
		layoutLeft(true)
	end)

	local s = card(host)
	s.Name = "KartuCerita"
	s.Size = UDim2.fromOffset(LEFT_W, 52)
	s.Visible = false
	table.insert(hideables, s)
	quest.Story = s
	quest.StoryStage = PanelKit.Box(s, PanelKit.Tints.Sand, 7)
	quest.StoryStage.Position = UDim2.fromOffset(8, 7)
	quest.StoryStage.Size = UDim2.fromOffset(38, 38)
	quest.StoryTitle = PanelKit.Text(s, "", 12, UITheme.Muted, UITheme.Medium)
	quest.StoryTitle.Position = UDim2.fromOffset(55, 8)
	quest.StoryTitle.Size = UDim2.fromOffset(LEFT_W - 104, 15)
	quest.StoryText = PanelKit.Text(s, "", 14, UITheme.Ink, UITheme.Bold)
	quest.StoryText.Position = UDim2.fromOffset(55, 25)
	quest.StoryText.Size = UDim2.fromOffset(LEFT_W - 64, 17)
	quest.StoryCount = PanelKit.Text(s, "", 12, UITheme.Ink, UITheme.Bold)
	quest.StoryCount.TextXAlignment = Enum.TextXAlignment.Right
	quest.StoryCount.Position = UDim2.fromOffset(LEFT_W - 48, 8)
	quest.StoryCount.Size = UDim2.fromOffset(38, 15)
	local open = Instance.new("TextButton")
	open.Text = ""
	open.BackgroundTransparency = 1
	open.Size = UDim2.fromScale(1, 1)
	open.Parent = s
	PanelKit.Hooks().Feel(open, s)
	open.MouseButton1Click:Connect(function()
		PanelKit.Hooks().Click()
		on.Story()
	end)

	local row = Instance.new("Frame")
	row.Name = "TombolKiri"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 112)
	row.Size = UDim2.fromOffset(LEFT_W, 64)
	row.Parent = host
	table.insert(hideables, row)
	side.Row = row
	local each = (LEFT_W - 24) / 4
	for i, item in ipairs({
		{ Picture = "Menu", Act = on.Menu }, { Picture = "Peta", Act = on.Map }, { Picture = "Cerita", Act = on.Story }, { Picture = "Lari", Act = on.Sprint },
	}) do
		local f, lbl = tile(row, item.Picture, "kotak", item.Picture, Vector2.new(each, 64), 38, item.Act)
		f.Position = UDim2.fromOffset((i - 1) * (each + 8), 0)
		if item.Picture == "Lari" then
			side.Sprint, side.SprintLabel = f, lbl
		end
	end
	layoutLeft(false)
end

-- ===== KANAN: koin, tingkat, hari, kebutuhan tubuh, cuaca =====
local RIGHT_W = 262
HudPanel.RightWidth = RIGHT_W
HudPanel.RightBottom = 154 -- batas bawah kartu kanan; peta kecil mulai di sini
local function buildRight(gui: Instance, scale: (GuiObject) -> (), on: Actions, demo: boolean)
	local c = card(gui)
	scale(c)
	c.Name = "KartuPemain"
	c.AnchorPoint = Vector2.new(1, 0)
	c.Position = UDim2.new(1, -12, 0, 10)
	c.Size = UDim2.fromOffset(RIGHT_W, 136)
	table.insert(hideables, c)
	status.Money = PanelKit.Coin(c, "0", 18, UDim2.fromOffset(9, 8), 112)
	local pulse = Instance.new("UIScale")
	pulse.Parent = status.Money
	status.Pulse = pulse
	PanelKit.Picture(c, "Naik", 21, UDim2.fromOffset(126, 9), "lencana")
	status.Level = PanelKit.Text(c, "1", 15, UITheme.Ink, UITheme.Bold)
	status.Level.Position = UDim2.fromOffset(150, 8)
	status.Level.Size = UDim2.fromOffset(28, 24)
	local day = PanelKit.Box(c, PanelKit.Tints.Green, 7)
	day.Position = UDim2.fromOffset(RIGHT_W - 74, 8)
	day.Size = UDim2.fromOffset(66, 24)
	status.Day = PanelKit.Text(day, "Hari 1", 13, UITheme.Ink, UITheme.Bold)
	status.Day.TextXAlignment = Enum.TextXAlignment.Center
	status.Day.Size = UDim2.fromScale(1, 1)
	local xp = PanelKit.Box(c, TRACK, 2)
	xp.Position = UDim2.fromOffset(126, 33)
	xp.Size = UDim2.fromOffset(50, 3)
	status.XP = PanelKit.Box(xp, UITheme.Wood, 2)
	status.XP.Size = UDim2.fromScale(0.02, 1)

	local vitals = Instance.new("Frame")
	vitals.Name = "Kebutuhan"
	vitals.BackgroundTransparency = 1
	vitals.Position = UDim2.fromOffset(9, 43)
	vitals.Size = UDim2.fromOffset(RIGHT_W - 18, 50)
	vitals.Parent = c
	VitalBars.Fill(vitals, true, 8)
	local eat = Instance.new("TextButton")
	eat.Text = ""
	eat.BackgroundTransparency = 1
	eat.Position = vitals.Position
	eat.Size = vitals.Size
	eat.Parent = c
	eat.MouseButton1Click:Connect(function()
		PanelKit.Hooks().Click()
		on.Food()
	end)

	local rule = PanelKit.Box(c, TRACK, 1)
	rule.Position = UDim2.fromOffset(10, 101)
	rule.Size = UDim2.fromOffset(RIGHT_W - 20, 1)
	status.WeatherStage = PanelKit.Picture(c, "Cerah", 24, UDim2.fromOffset(9, 107), "kotak")
	status.Weather = PanelKit.Text(c, "Cerah", 13, UITheme.Ink, UITheme.Medium)
	status.Weather.Position = UDim2.fromOffset(39, 107)
	status.Weather.Size = UDim2.fromOffset(118, 24)
	status.Zone = PanelKit.Text(c, "Kebun Riset", 13, UITheme.Muted, UITheme.Medium)
	status.Zone.TextXAlignment = Enum.TextXAlignment.Right
	status.Zone.Position = UDim2.fromOffset(158, 107)
	status.Zone.Size = UDim2.fromOffset(RIGHT_W - 168, 24)

	-- Tombol kecil di sebelah kiri kartu: foto, sembunyikan tampilan, dan demo (khusus pemilik)
	local column = Instance.new("Frame")
	column.Name = "TombolKecil"
	column.BackgroundTransparency = 1
	column.AnchorPoint = Vector2.new(1, 0)
	column.Size = UDim2.fromOffset(RIGHT_W + 48, 136)
	column.Position = UDim2.new(1, -12, 0, 10)
	column.Parent = gui
	scale(column)
	side.Column = column
	for i, item in ipairs({ { Picture = "Layar", Act = on.Clean, Name = "Bersih" }, { Picture = "Kamera", Act = on.Photo, Name = "Foto" }, { Picture = "Pengaturan", Act = on.Demo, Name = "Demo" } }) do
		local f = PanelKit.Box(column, UITheme.Card, 8)
		f.Name = item.Name
		f.BackgroundTransparency = 0.04
		f.Position = UDim2.fromOffset(0, (i - 1) * 48)
		f.Size = UDim2.fromOffset(40, 40)
		PanelKit.Hooks().Stroke(f, EDGE, 1)
		PanelKit.Picture(f, item.Picture, 28, UDim2.fromOffset(6, 6), "kamera")
		local btn = Instance.new("TextButton")
		btn.Text = ""
		btn.BackgroundTransparency = 1
		btn.Size = UDim2.fromScale(1, 1)
		btn.Parent = f
		PanelKit.Hooks().Feel(btn, f)
		btn.MouseButton1Click:Connect(function()
			PanelKit.Hooks().Click()
			item.Act()
		end)
		side[item.Name] = f
	end
	side.Demo.Visible = demo
end

-- ===== BAWAH: lima alat, tas, dan tombol lepas =====
local SLOT_W, SLOT_H, SLOT_GAP = 66, 72, 7
local function buildBar(gui: Instance, scale: (GuiObject) -> (), on: Actions)
	local bar = Instance.new("Frame")
	bar.Name = "BarAlat"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -10)
	bar.Size = UDim2.fromOffset(6 * SLOT_W + 5 * SLOT_GAP + 10, SLOT_H)
	bar.Parent = gui
	scale(bar)
	table.insert(hideables, bar)
	side.Bar = bar
	local keyboard = UserInputService.KeyboardEnabled
	local function keyTag(f: Instance, key: string): TextLabel?
		if not keyboard then
			return nil
		end
		local lbl = PanelKit.Text(f, key, 11, UITheme.Muted, UITheme.Bold)
		lbl.Position = UDim2.fromOffset(6, 3)
		lbl.Size = UDim2.fromOffset(14, 13)
		return lbl
	end
	for i, tool in ipairs(HudPanel.Tools) do
		local f, lbl, stage = tile(bar, tool.Picture, tool.Shape, tool.Label, Vector2.new(SLOT_W, SLOT_H), 46, function()
			on.Tool(i)
		end)
		f.Position = UDim2.fromOffset((i - 1) * (SLOT_W + SLOT_GAP), 0)
		slots[i] = { Card = f, Label = lbl, Stage = stage, Key = keyTag(f, tostring(i)), Picture = tool.Picture }
	end
	local bag, bagLbl = tile(bar, "Tas", "tas", "Tas", Vector2.new(SLOT_W, SLOT_H), 46, on.Bag)
	bag.Position = UDim2.fromOffset(5 * (SLOT_W + SLOT_GAP) + 10, 0)
	keyTag(bag, "B")
	side.BagLabel = bagLbl

	local release = tile(bar, "TanganKosong", "lepas", "Lepas", Vector2.new(SLOT_W, SLOT_H), 44, on.Release)
	release.Position = UDim2.fromOffset(-(SLOT_W + SLOT_GAP + 10), 0)
	release.Visible = false
	side.Release = release

	local hint = PanelKit.Box(bar, UITheme.Card, 8)
	hint.Name = "KeteranganAlat"
	hint.BackgroundTransparency = 0.04
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 0, -16)
	hint.Size = UDim2.fromOffset(300, 28)
	hint.Visible = false
	PanelKit.Hooks().Stroke(hint, EDGE, 1)
	side.Hint = hint
	side.HintText = PanelKit.Text(hint, "", 14, UITheme.Ink, UITheme.Medium)
	side.HintText.TextXAlignment = Enum.TextXAlignment.Center
	side.HintText.Size = UDim2.fromScale(1, 1)
end

-- ===== Isi yang berubah =====
local function swapPicture(slot: Slot, picture: string, shape: string)
	if slot.Picture ~= picture then
		slot.Picture = picture
		slot.Stage:ClearAllChildren()
		PanelKit.Picture(slot.Stage, picture, 46, UDim2.new(0.5, -23, 0.5, -22), shape)
	end
end

function HudPanel.SetTool(selected: number, seedId: string, announce: boolean)
	for i, slot in ipairs(slots) do
		local on = i == selected
		TweenService:Create(slot.Card, SOFT, {
			Position = UDim2.fromOffset((i - 1) * (SLOT_W + SLOT_GAP), if on then -8 else 0),
			BackgroundColor3 = if on then UITheme.Green else UITheme.Card,
		}):Play()
		slot.Label.TextColor3 = if on then UITheme.Card else UITheme.Ink
		if slot.Key then
			slot.Key.TextColor3 = if on then Color3.fromRGB(206, 220, 200) else UITheme.Muted
		end
	end
	local crop = CropConfig.Crops[seedId]
	if slots[3] and crop then
		slots[3].Label.Text = seedId
		swapPicture(slots[3], "Bibit" .. seedId, "bibit")
	end
	local tool = HudPanel.Tools[selected]
	side.Release.Visible = tool ~= nil
	if announce and tool then
		side.HintText.Text = tool.Hint
		side.Hint.Visible = true
		hintToken += 1
		local mine = hintToken
		task.delay(3, function()
			if mine == hintToken and side.Hint.Parent then
				side.Hint.Visible = false
			end
		end)
	elseif not tool then
		side.Hint.Visible = false
	end
end

local function setQuestPicture(host: Frame, picture: string, size: number)
	if host:GetAttribute("Gambar") ~= picture then
		host:SetAttribute("Gambar", picture)
		for _, child in ipairs(host:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		PanelKit.Picture(host, picture, size, UDim2.new(0.5, -size / 2, 0.5, -size / 2), "kotak")
	end
end

function HudPanel.SetProfile(profile: any, usedSlots: number, tracker: Tracker?)
	local money = tonumber(profile.Money) or 0
	status.Money.Text = tostring(money)
	if lastMoney ~= nil and lastMoney ~= money then
		status.Pulse.Scale = 1.14
		TweenService:Create(status.Pulse, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	lastMoney = money
	status.Level.Text = tostring(profile.Level or 1)
	status.XP.Size = UDim2.fromScale(math.clamp((profile.XP or 0) / math.max(1, profile.NextLevelXP or 100), 0.02, 1), 1)
	status.Day.Text = "Hari " .. tostring(profile.Day or 1)
	side.BagLabel.Text = "Tas " .. tostring(usedSlots) .. "/" .. tostring(profile.BackpackSlots or 12)

	local index = profile.ActiveQuestIndex or 1
	local info = QuestConfig.Quests[index]
	if info then
		local now = math.min(profile.Stats[info.Metric] or 0, info.Target)
		quest.Step.Text = "Misi " .. tostring(index) .. " dari " .. tostring(#QuestConfig.Quests)
		quest.Reward.Text = tostring(info.RewardMoney)
		quest.Title.Text = UITheme.Clean(info.Title)
		quest.Desc.Text = UITheme.Clean(info.Description)
		quest.Count.Text = tostring(now) .. "/" .. tostring(info.Target)
		setQuestPicture(quest.Stage, QUEST_PICTURES[index] or "Kitab", 40)
		TweenService:Create(quest.Fill, SOFT, { Size = UDim2.fromScale(math.max(0.03, now / math.max(1, info.Target)), 1) }):Play()
	else
		quest.Step.Text = "Semua misi selesai"
		quest.Reward.Text = "0"
		quest.Title.Text = "Penjaga Desa Harmoni"
		quest.Desc.Text = "Rawat ladangmu dan bantu cerita warga yang belum selesai."
		quest.Count.Text = ""
		quest.Fill.Size = UDim2.fromScale(1, 1)
		setQuestPicture(quest.Stage, "Sertifikat", 40)
	end

	local levels = profile.ToolLevels or {}
	swapPicture(slots[1], UPGRADED.Siram[levels.Penyiram or 1] or "Siram", "siram")
	swapPicture(slots[2], UPGRADED.Cangkul[levels.Cangkul or 1] or "Cangkul", "cangkul")

	local had = storyShown
	storyShown = tracker ~= nil
	if tracker then
		quest.StoryTitle.Text = tracker.Title
		quest.StoryText.Text = tracker.Text
		quest.StoryCount.Text = tostring(tracker.Now) .. "/" .. tostring(tracker.Goal)
		setQuestPicture(quest.StoryStage, tracker.Picture, 32)
	end
	if had ~= storyShown then
		layoutLeft(true)
	end
end

function HudPanel.SetWeather(weatherId: string, name: string, phase: string?)
	local night = phase ~= nil and string.find(phase, "Malam", 1, true) ~= nil
	local picture = if weatherId == "Hujan" then "Hujan" elseif night then "Malam" elseif weatherId == "Berangin" then "Berawan" else "Cerah"
	ItemIcons.Put(status.WeatherStage, picture, 24, "kotak", UITheme.Muted)
	status.Weather.Text = UITheme.Clean(if phase then weatherId .. ", " .. string.lower(phase) else name)
end

function HudPanel.SetZone(name: string)
	status.Zone.Text = name
end

function HudPanel.GetZone(): string
	return status.Zone.Text
end

function HudPanel.SetSprint(on: boolean)
	side.Sprint.BackgroundColor3 = if on then UITheme.Green else UITheme.Card
	side.SprintLabel.TextColor3 = if on then UITheme.Card else UITheme.Ink
end

-- Mode bersih & mode foto: semua kartu disembunyikan; tombol mata tetap ada agar tampilan bisa dikembalikan
function HudPanel.SetVisible(show: boolean, keepEye: boolean, demo: boolean)
	for _, panel in ipairs(hideables) do
		panel.Visible = show
	end
	quest.Story.Visible = show and storyShown
	side.Foto.Visible = show
	side.Demo.Visible = show and demo
	side.Bersih.Visible = keepEye
	side.Bersih.BackgroundTransparency = if show then 0.04 else 0.45
end

function HudPanel.Build(gui: Instance, scale: (GuiObject) -> (), on: Actions, demo: boolean)
	table.clear(hideables)
	table.clear(slots)
	folded, storyShown, lastMoney = false, false, nil
	buildLeft(gui, scale, on)
	buildRight(gui, scale, on, demo)
	buildBar(gui, scale, on)
	local player = Players.LocalPlayer
	if player:GetAttribute("CanUseDemoPanel") == true then
		side.Demo.Visible = true
	end
end

return HudPanel
