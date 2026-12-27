--!strict
-- StarterPlayerScripts/Controllers/UIController.luau
-- Membangun seluruh HUD & Modal UI bernuansa Ghibli (Quest Tracker, Saldo, Bar Energi,
-- Kartu Cuaca & Hari, Hotbar 1-5, Toko + Prosedur Edukasi, Buku Edukasi, Inventaris, & Toast Notifikasi).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AchievementConfig = require(ReplicatedStorage.Configs.AchievementConfig)
local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local DiseaseConfig = require(ReplicatedStorage.Configs.DiseaseConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)
local QuestConfig = require(ReplicatedStorage.Configs.QuestConfig)
local QuizConfig = require(ReplicatedStorage.Configs.QuizConfig)
local VillageLayout = require(ReplicatedStorage.Configs.VillageLayout)
local TrialConfig = require(ReplicatedStorage.Configs.TrialConfig)
local PlotNotesConfig = require(ReplicatedStorage.Configs.PlotNotesConfig)
local AudioController = require(script.Parent:WaitForChild("AudioController"))
local InventoryPanel = require(script.Parent:WaitForChild("InventoryPanel"))
local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local HudPanel = require(script.Parent:WaitForChild("HudPanel"))
local MenuPanel = require(script.Parent:WaitForChild("MenuPanel"))
local ShopPanel = require(script.Parent:WaitForChild("ShopPanel"))
local CookPanel = require(script.Parent:WaitForChild("CookPanel"))
local StoryPanel = require(script.Parent:WaitForChild("StoryPanel"))
local OrderPanel = require(script.Parent:WaitForChild("OrderPanel"))
local UITheme = require(script.Parent:WaitForChild("UITheme"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))
local WaypointController = require(script.Parent:WaitForChild("WaypointController"))

local UIController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local remotesFolder: Folder? = nil
local currentProfile: any = nil
local selectedToolIndex = 0 -- Mulai dengan TANGAN KOSONG (tidak langsung pegang cangkul!)
local selectedSeedId = "Tomat"

-- Referensi elemen HUD
local mainGui: ScreenGui
local vespaCard: Frame
local vespaSpeedLbl: TextLabel
local isSprinting = false
local modalContainer: Frame
local toastContainer: Frame
local openMainMenuFn: (() -> ())? = nil
local MAX_LESSONS = 8
local recentLessons: { { Title: string, Message: string } } = {} -- pesan pelajaran terakhir, dibaca ulang di Jurnal

local TOOLS = {
	{ Index = 1, Key = "Siram", Icon = "siram", Label = "Siram", Color = Color3.fromRGB(96, 158, 192) },
	{ Index = 2, Key = "Cangkul", Icon = "cangkul", Label = "Cangkul", Color = Color3.fromRGB(186, 130, 78) },
	{ Index = 3, Key = "Bibit", Icon = "bibit", Label = "Bibit", Color = Color3.fromRGB(98, 162, 114) },
	{ Index = 4, Key = "Obat", Icon = "obat", Label = "Obat", Color = Color3.fromRGB(144, 118, 178) },
	{ Index = 5, Key = "Panen", Icon = "panen", Label = "Panen", Color = Color3.fromRGB(198, 162, 78) },
}

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, math.min(radius, 8))
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function addPadding(parent: Instance, pad: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, pad)
	p.PaddingBottom = UDim.new(0, pad)
	p.PaddingLeft = UDim.new(0, pad)
	p.PaddingRight = UDim.new(0, pad)
	p.Parent = parent
end

-- Umpan balik tombol: sedikit menggelap saat disentuh kursor, tanpa memantul
local function attachInteractiveFeel(btn: GuiButton, targetFrame: GuiObject?, _hoverScale: number?)
	local host: GuiObject = targetFrame or btn
	local shade = Instance.new("Frame")
	shade.Name = "Sorot"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.Parent = host
	addCorner(shade, 8)
	local function to(value: number)
		TweenService:Create(shade, TweenInfo.new(0.12), { BackgroundTransparency = value }):Play()
	end
	btn.AutoButtonColor = false
	btn.MouseEnter:Connect(function()
		to(0.92)
	end)
	btn.MouseLeave:Connect(function()
		to(1)
	end)
	btn.MouseButton1Down:Connect(function()
		to(0.84)
	end)
	btn.MouseButton1Up:Connect(function()
		to(0.92)
	end)
end

local function syncLoadoutToServer()
	if not remotesFolder then
		return
	end
	local remote = remotesFolder:FindFirstChild("SelectLoadout")
	if remote and remote:IsA("RemoteEvent") then
		local tool = if selectedToolIndex > 0 then TOOLS[selectedToolIndex] else nil
		remote:FireServer({
			Tool = if tool then tool.Key else "None",
			SeedId = selectedSeedId,
		})
	end
end

local function refreshHotbarVisuals()
	HudPanel.SetTool(selectedToolIndex, selectedSeedId, selectedToolIndex > 0)
end

local isNpcDialogOpen = false
local MODAL_CLOSE_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.R] = true,
	[Enum.KeyCode.X] = true,
	[Enum.KeyCode.E] = true,
	[Enum.KeyCode.B] = true,
	[Enum.KeyCode.J] = true,
	[Enum.KeyCode.N] = true,
	[Enum.KeyCode.Backspace] = true,
	[Enum.KeyCode.ButtonB] = true,
}

local function notifyNpcDialogClosed()
	if isNpcDialogOpen then
		isNpcDialogOpen = false
		if remotesFolder then
			local closeRemote = remotesFolder:FindFirstChild("CloseNPCDialog")
			if closeRemote and closeRemote:IsA("RemoteEvent") then
				closeRemote:FireServer()
			end
		end
	end
end

local function closeModal()
	notifyNpcDialogClosed()
	for _, child in ipairs(modalContainer:GetChildren()) do
		child:Destroy()
	end
	modalContainer.Visible = false
end

-- Lapisan gelap di belakang jendela. Modal = true melepas kursor saat kamera first person;
-- tanpa ini kursor terkunci di tengah layar dan tombol tutup tidak bisa ditekan.
local function beginModal(closeOnOutside: boolean): Frame
	closeModal()
	modalContainer.Visible = true

	local blocker = Instance.new("TextButton")
	blocker.Name = "Tirai"
	blocker.Modal = true
	blocker.AutoButtonColor = false
	blocker.Text = ""
	blocker.Position = UDim2.fromOffset(0, -120)
	blocker.Size = UDim2.new(1, 0, 1, 240) -- ikut menutup bilah atas Roblox
	blocker.BackgroundColor3 = Color3.fromRGB(16, 20, 16)
	blocker.BackgroundTransparency = 0.5
	blocker.BorderSizePixel = 0
	blocker.Parent = modalContainer
	if closeOnOutside then
		blocker.MouseButton1Click:Connect(closeModal)
	end

	local stage = Instance.new("Frame")
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.Parent = modalContainer
	return stage
end

local function addCloseButton(header: Instance): TextButton
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "Tutup"
	closeBtn.Size = UDim2.fromOffset(40, 40)
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -10, 0.5, 0)
	closeBtn.BackgroundColor3 = UITheme.Window
	closeBtn.BorderSizePixel = 0
	closeBtn.Text = ""
	closeBtn.Parent = header
	addCorner(closeBtn, 8)
	UITheme.Icon(closeBtn, "tutup", 22, UITheme.Ink)
	attachInteractiveFeel(closeBtn, nil, 1)
	closeBtn.MouseButton1Click:Connect(closeModal)
	return closeBtn
end

local function createModalWindow(title: string, subtitle: string, keepOpen: boolean?): ScrollingFrame
	local stage = beginModal(keepOpen ~= true)
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local winW = math.clamp(math.floor(vp.X - 24), 300, 640)
	local maxH = math.clamp(math.floor(vp.Y - 84), 230, 500)
	local headerH = 62

	local win = Instance.new("TextButton") -- tombol kosong supaya klik di dalam jendela tidak menutupnya
	win.Name = "Jendela"
	win.AutoButtonColor = false
	win.Text = ""
	win.Size = UDim2.fromOffset(winW, maxH)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.BackgroundColor3 = UITheme.Window
	win.BorderSizePixel = 0
	win.Parent = stage
	addCorner(win, 8)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, headerH)
	header.BackgroundTransparency = 1
	header.Parent = win

	local rule = Instance.new("Frame")
	rule.Size = UDim2.new(1, -36, 0, 1)
	rule.Position = UDim2.new(0, 18, 1, -1)
	rule.BackgroundColor3 = UITheme.Line
	rule.BorderSizePixel = 0
	rule.Parent = header

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -84, 0, 24)
	titleLbl.Position = UDim2.fromOffset(18, 10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Bold
	titleLbl.TextSize = 22
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = UITheme.Ink
	titleLbl.Text = UITheme.Clean(title)
	titleLbl.Parent = header

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -84, 0, 18)
	subLbl.Position = UDim2.fromOffset(18, 35)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = UITheme.Font
	subLbl.TextSize = 15
	subLbl.TextTruncate = Enum.TextTruncate.AtEnd
	subLbl.TextXAlignment = Enum.TextXAlignment.Left
	subLbl.TextColor3 = UITheme.Muted
	subLbl.Text = UITheme.Clean(subtitle)
	subLbl.Parent = header

	addCloseButton(header)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -24, 1, -(headerH + 14))
	scroll.Position = UDim2.fromOffset(12, headerH + 6)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.Muted
	scroll.Parent = win

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll
	addPadding(scroll, 6)

	-- Baris pertama kartu berisi beberapa baris ditebalkan, supaya judul dan isi mudah dibedakan
	scroll.DescendantAdded:Connect(function(obj)
		if obj:IsA("TextLabel") and not obj.RichText and obj:GetAttribute("Polos") ~= true then
			local first, rest = string.match(obj.Text, "^([^\n]+)\n(.+)$")
			if first and rest and #first <= 90 then
				local function safe(raw: string): string
					raw = string.gsub(raw, "&", "&amp;")
					raw = string.gsub(raw, "<", "&lt;")
					raw = string.gsub(raw, ">", "&gt;")
					return raw
				end
				obj.RichText = true
				obj.Text = "<b>" .. safe(first) .. "</b>\n" .. safe(rest)
			end
		end
	end)

	-- Tinggi jendela mengikuti isinya, jadi tidak ada ruang kosong di bawah
	local function fit()
		local wanted = list.AbsoluteContentSize.Y + headerH + 30
		win.Size = UDim2.fromOffset(winW, math.clamp(wanted, 150, maxH))
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	task.defer(fit)
	return scroll
end

-- Dipinjam FieldPanels supaya jendelanya seragam
function UIController.GetKit(): any
	return { Modal = createModalWindow, Close = closeModal, Corner = addCorner, Stroke = addStroke, Padding = addPadding, Feel = attachInteractiveFeel }
end

-- Modal Prosedur Edukasi Cara Menanam untuk satu tanaman tertentu
local function showCropEducationModal(cropId: string, returnShopId: string?)
	local crop = CropConfig.Crops[cropId]
	if not crop then
		return
	end
	local scroll = createModalWindow(
		"Prosedur Menanam: " .. crop.DisplayName,
		"Musim Ideal: " .. crop.SeasonLabel .. " • Harga Bibit: " .. tostring(crop.SeedPrice) .. " G • Jual: " .. tostring(crop.SellPrice) .. " G"
	)

	local summaryCard = Instance.new("TextLabel")
	summaryCard.Size = UDim2.new(1, -12, 0, 52)
	summaryCard.BackgroundColor3 = Color3.fromRGB(232, 239, 226)
	summaryCard.Font = Enum.Font.BuilderSans
	summaryCard.TextSize = 16
	summaryCard.TextWrapped = true
	summaryCard.TextColor3 = Color3.fromRGB(62, 94, 58)
	summaryCard.Text = crop.Summary
	summaryCard.Parent = scroll
	addCorner(summaryCard, 10)
	addPadding(summaryCard, 10)

	for _, stepText in ipairs(crop.EducationSteps) do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 48)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSans
		row.TextSize = 16
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromRGB(40, 47, 40)
		row.Text = stepText
		row.Parent = scroll
		addCorner(row, 8)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1)
		addPadding(row, 10)
	end

	if returnShopId then
		local backBtn = Instance.new("TextButton")
		backBtn.Size = UDim2.new(1, -12, 0, 42)
		backBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
		backBtn.Font = Enum.Font.BuilderSansBold
		backBtn.TextSize = 16
		backBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		backBtn.Text = "Kembali ke Toko"
		backBtn.Parent = scroll
		addCorner(backBtn, 10)
		backBtn.MouseButton1Click:Connect(function()
			UIController.OpenShop(returnShopId)
		end)
	end
end

-- Modal Jurnal Agronomi / Buku Catatan Lapangan Mahasiswa (Ensiklopedia Progresif PKM!)
function UIController.OpenAgronomyJournal()
	local profile = currentProfile or {}
	local journal = profile.Journal or {}
	local jCrops = journal.Crops or {}
	local jDiseases = journal.Diseases or {}
	local jWeathers = journal.Weathers or { Cerah = true }
	local jNotes = journal.ResearchNotes or {}
	local toolLv = profile.ToolLevels or { Cangkul = 1, Penyiram = 1 }

	local cropFound = 0
	for _, cid in ipairs(CropConfig.Order) do
		local e = jCrops[cid]
		if e and ((e.Planted or 0) > 0 or (e.Harvested or 0) > 0) then
			cropFound += 1
		end
	end
	local disFound = 0
	for did, _ in pairs(DiseaseConfig.Diseases) do
		if jDiseases[did] and jDiseases[did].Seen then
			disFound += 1
		end
	end
	local noteFound = 0
	for _, nid in ipairs({ "TanahUji", "TanamanLayu", "MejaCatatan" }) do
		if jNotes[nid] then
			noteFound += 1
		end
	end

	local scroll = createModalWindow(
		"Jurnal Tani, Lv." .. tostring(profile.Level or 1) .. " (" .. tostring(profile.FarmerTitle or "Mahasiswa Peneliti") .. ")",
		string.format(
			"XP %d/%d • Riset %d/3 • Tanaman %d/%d • Penyakit %d/3 • Cangkul Lv.%d • Penyiram Lv.%d",
			profile.XP or 0,
			profile.NextLevelXP or 100,
			noteFound,
			cropFound,
			#CropConfig.Order,
			disFound,
			toolLv.Cangkul or 1,
			toolLv.Penyiram or 1
		)
	)

	local certBtn = Instance.new("TextButton")
	certBtn.Size = UDim2.new(1, -12, 0, 40)
	certBtn.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
	certBtn.Font = Enum.Font.BuilderSansBold
	certBtn.TextSize = 15
	certBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	certBtn.Text = "Lihat Kartu Sertifikat & Laporan Akhir PKM"
	certBtn.Parent = scroll
	addCorner(certBtn, 10)
	certBtn.MouseButton1Click:Connect(function()
		UIController.OpenPKMCertificate()
	end)

	local function sectionTitle(content: string)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -12, 0, 26)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextSize = 16
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(62, 94, 58)
		lbl.Text = content
		lbl.Parent = scroll
	end
	local function flowRow(content: string, done: boolean)
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.BackgroundColor3 = if done then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSans
		row.TextSize = 15
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if done then Color3.fromRGB(62, 94, 58) else Color3.fromRGB(101, 109, 97)
		row.Text = content
		row.Parent = scroll
		addCorner(row, 10)
		addPadding(row, 10)
	end

	if #recentLessons > 0 then
		sectionTitle("Pesan Terakhir")
		for _, lesson in ipairs(recentLessons) do
			flowRow(lesson.Title .. "\n" .. lesson.Message, false)
		end
	end

	-- 1. Bagian Temuan Riset Awal Kampus
	local noteSpecs = {
		{ Id = "TanahUji", Title = "Uji pH & Humus Tanah (pH 6,3)", Desc = "Tanah lempung berhumus dengan pH 6,3 ideal bagi tanaman hortikultura. Kompos organik menyuburkan mikroba." },
		{ Id = "TanamanLayu", Title = "Identifikasi Gejala Daun Layu", Desc = "Bercak cokelat saat lembap/hujan, Jamur Daun (Fungisida); layu mendadak pada batang, Layu Bakteri (Bakterisida)." },
		{ Id = "MejaCatatan", Title = "Ringkasan Pengamatan Lapangan", Desc = "Seluruh data petak uji selesai dirangkum sebelum menyusuri jalan pulang berkabut sore." },
	}
	local sec1 = Instance.new("TextLabel")
	sec1.Size = UDim2.new(1, -12, 0, 26)
	sec1.BackgroundTransparency = 1
	sec1.Font = Enum.Font.BuilderSansBold
	sec1.TextSize = 16
	sec1.TextXAlignment = Enum.TextXAlignment.Left
	sec1.TextColor3 = Color3.fromRGB(62, 94, 58)
	sec1.Text = "Catatan Pengamatan Kebun Riset"
	sec1.Parent = scroll

	for _, ns in ipairs(noteSpecs) do
		local unlocked = jNotes[ns.Id] == true
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -12, 0, 56)
		card.BackgroundColor3 = if unlocked then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, if unlocked then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -20, 1, -8)
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = if unlocked then Color3.fromRGB(62, 94, 58) else Color3.fromRGB(101, 109, 97)
		lbl.Text = if unlocked
			then ("✓ " .. ns.Title .. "\n" .. ns.Desc)
			else (ns.Title .. "\nBelum diamati, periksa stasiun pengamatan di Kebun Riset Fakultas.")
		lbl.Parent = card
	end

	for _, trial in ipairs(TrialConfig.Trials) do
		local rec = if type(journal.Trials) == "table" then journal.Trials[trial.Id] else nil
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 56)
		row.BackgroundColor3 = if rec then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSans
		row.TextSize = 15
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if rec then Color3.fromRGB(62, 94, 58) else Color3.fromRGB(101, 109, 97)
		row.Text = if rec
			then string.format("✓ Percobaan: %s (%dx)\n%s %d cm • %s %d cm", trial.Title, tonumber(rec.Runs) or 1, trial.LabelA, tonumber(rec.A) or 0, trial.LabelB, tonumber(rec.B) or 0)
			else ("Percobaan: " .. trial.Title .. "\nBelum dilakukan. Buka papan Petak Percobaan di Kebun Riset.")
		row.Parent = scroll
		addCorner(row, 10)
		addPadding(row, 8)
	end

	local plotNotes = if type(journal.PlotNotes) == "table" then journal.PlotNotes else {}
	local plotSeen = 0
	for _, note in ipairs(PlotNotesConfig.Notes) do
		if plotNotes[note.Id] then
			plotSeen += 1
		end
	end
	sectionTitle("Petak Uji Kebun Riset (" .. tostring(plotSeen) .. "/" .. tostring(#PlotNotesConfig.Notes) .. ")")
	for _, note in ipairs(PlotNotesConfig.Notes) do
		local seen = plotNotes[note.Id] == true
		flowRow(note.Title .. ", " .. note.Crop .. "\n" .. (if seen then note.Look .. " " .. note.Why else "Belum diamati. Baca papan petaknya di Kebun Riset."), seen)
	end

	-- 2. Katalog Tanaman Agronomi (otomatis terisi saat menanam & memanen!)
	local sec2 = Instance.new("TextLabel")
	sec2.Size = UDim2.new(1, -12, 0, 26)
	sec2.BackgroundTransparency = 1
	sec2.Font = Enum.Font.BuilderSansBold
	sec2.TextSize = 16
	sec2.TextXAlignment = Enum.TextXAlignment.Left
	sec2.TextColor3 = Color3.fromRGB(62, 94, 58)
	sec2.Text = "Katalog Tanaman Budidaya (" .. tostring(cropFound) .. "/" .. tostring(#CropConfig.Order) .. ")"
	sec2.Parent = scroll

	for _, cid in ipairs(CropConfig.Order) do
		local c = CropConfig.Crops[cid]
		local rec = jCrops[cid]
		local planted = if rec then (rec.Planted or 0) else 0
		local harvested = if rec then (rec.Harvested or 0) else 0
		local known = (planted > 0 or harvested > 0)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -12, 0, 62)
		card.BackgroundColor3 = if known then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(249, 249, 244)
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, if known then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -20, 1, -8)
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(40, 47, 40)
		lbl.Text = string.format(
			"%s %s • Musim Optimal: %s • Jual: %d G\nDitanam: %dx  •  Dipanen: %dx  •  %s",
			if known then "✓" else "•",
			c.DisplayName,
			c.SeasonLabel,
			c.SellPrice,
			planted,
			harvested,
			c.Summary
		)
		lbl.Parent = card
	end

	-- 3. Catatan Penyakit & Pengendalian Hama
	local sec3 = Instance.new("TextLabel")
	sec3.Size = UDim2.new(1, -12, 0, 26)
	sec3.BackgroundTransparency = 1
	sec3.Font = Enum.Font.BuilderSansBold
	sec3.TextSize = 16
	sec3.TextXAlignment = Enum.TextXAlignment.Left
	sec3.TextColor3 = Color3.fromRGB(158, 78, 62)
	sec3.Text = "Catatan Hama & Penyakit Tanaman"
	sec3.Parent = scroll

	for did, d in pairs(DiseaseConfig.Diseases) do
		local dRec = jDiseases[did]
		local cured = if dRec then (dRec.Cured or 0) else 0
		local seen = if dRec then (dRec.Seen == true) else false
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -12, 0, 60)
		card.BackgroundColor3 = if seen then Color3.fromRGB(246, 234, 228) else Color3.fromRGB(249, 249, 244)
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, if seen then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.2)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -20, 1, -8)
		lbl.Position = UDim2.fromOffset(10, 4)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(158, 78, 62)
		lbl.Text = string.format(
			"%s %s (%s) • Obat: %s • Disembuhkan: %dx\n%s",
			if cured > 0 then "✓" elseif seen then "" else "•",
			d.DisplayName,
			d.Category,
			d.CureItemName,
			cured,
			d.EducationNote
		)
		lbl.Parent = card
	end

	-- 4. Catatan Pengaruh Cuaca
	local weatherNames = {
		{ Id = "Cerah", Label = "Cerah Hangat, Cocok untuk Tomat, Cabai, & Jagung (+30% tumbuh)." },
		{ Id = "Berangin", Label = "Berangin Sejuk, Cocok untuk Kubis, Stroberi, & Jagung." },
		{ Id = "Hujan", Label = "Hujan Rintik, Menyiram petak otomatis, cocok untuk Padi & Kubis, waspada Jamur Daun." },
	}
	local sec4 = Instance.new("TextLabel")
	sec4.Size = UDim2.new(1, -12, 0, 26)
	sec4.BackgroundTransparency = 1
	sec4.Font = Enum.Font.BuilderSansBold
	sec4.TextSize = 16
	sec4.TextXAlignment = Enum.TextXAlignment.Left
	sec4.TextColor3 = Color3.fromRGB(40, 47, 40)
	sec4.Text = "Pengamatan Cuaca Lembah"
	sec4.Parent = scroll

	for _, wn in ipairs(weatherNames) do
		local okW = jWeathers[wn.Id] == true
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 34)
		row.BackgroundColor3 = if okW then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSans
		row.TextSize = 15
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if okW then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(101, 109, 97)
		row.Text = (if okW then "  ✓ " else " ") .. wn.Label
		row.Parent = scroll
		addCorner(row, 8)
	end
end

-- Modal Kartu Sertifikat & Laporan Akhir PKM (Cocok untuk Screenshot / Presentasi Evaluasi!)
function UIController.OpenPKMCertificate()
	local profile = currentProfile or {}
	local stats = profile.Stats or {}
	local lv = profile.Level or 1
	local title = profile.FarmerTitle or "Mahasiswa Peneliti"
	local toolLv = profile.ToolLevels or { Cangkul = 1, Penyiram = 1 }

	local scroll = createModalWindow(
		"Sertifikat",
		"Desa Harmoni (Broke To Harvest), Pemain: " .. localPlayer.DisplayName
	)

	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, -12, 0, 96)
	banner.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	banner.Parent = scroll
	addCorner(banner, 14)
	addStroke(banner, Color3.fromRGB(207, 210, 196), 2.2)

	local bTitle = Instance.new("TextLabel")
	bTitle.Size = UDim2.new(1, -24, 0, 34)
	bTitle.Position = UDim2.fromOffset(12, 12)
	bTitle.BackgroundTransparency = 1
	bTitle.Font = Enum.Font.BuilderSansBold
	bTitle.TextSize = 22
	bTitle.TextColor3 = Color3.fromRGB(249, 249, 244)
	bTitle.Text = title .. ", Level " .. tostring(lv)
	bTitle.Parent = banner

	local bSub = Instance.new("TextLabel")
	bSub.Size = UDim2.new(1, -24, 0, 38)
	bSub.Position = UDim2.fromOffset(12, 48)
	bSub.BackgroundTransparency = 1
	bSub.Font = Enum.Font.BuilderSans
	bSub.TextSize = 15
	bSub.TextWrapped = true
	bSub.TextColor3 = Color3.fromRGB(249, 249, 244)
	bSub.Text = string.format(
		"Hari ke-%d • Saldo: %d G • Cangkul Lv.%d • Penyiram Lv.%d • Skor Kuis TANIRO: %d%%",
		profile.Day or 1,
		profile.Money or 0,
		toolLv.Cangkul or 1,
		toolLv.Penyiram or 1,
		profile.QuizBestScore or 0
	)
	bSub.Parent = banner

	local metrics = {
		{ "Total Bibit Ditanam", tostring(stats.CropsPlanted or 0) .. " petak" },
		{ "Total Panen Berhasil", tostring(stats.CropsHarvested or 0) .. " hasil panen" },
		{ "Penyakit & Hama Disembuhkan", tostring(stats.DiseasesCured or 0) .. " kasus" },
		{ "Catatan Riset Lapangan", tostring(stats.ResearchChecks or 0) .. " temuan" },
		{ "Pesanan Warga Diselesaikan", tostring(stats.OrdersCompleted or 0) .. " kiriman" },
		{ "Ikan Sungai Dipancing", tostring(stats.FishCaught or 0) .. " ekor" },
		{ "Kompos Ternak Dikumpulkan", tostring(stats.CompostCollected or 0) .. " kali" },
	}
	for _, mt in ipairs(metrics) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 36)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Parent = scroll
		addCorner(row, 8)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1)

		local l1 = Instance.new("TextLabel")
		l1.Size = UDim2.new(0.65, -12, 1, 0)
		l1.Position = UDim2.fromOffset(12, 0)
		l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.BuilderSansMedium
		l1.TextSize = 15
		l1.TextXAlignment = Enum.TextXAlignment.Left
		l1.TextColor3 = Color3.fromRGB(40, 47, 40)
		l1.Text = mt[1]
		l1.Parent = row

		local l2 = Instance.new("TextLabel")
		l2.Size = UDim2.new(0.35, -12, 1, 0)
		l2.Position = UDim2.new(0.65, 0, 0, 0)
		l2.BackgroundTransparency = 1
		l2.Font = Enum.Font.BuilderSansBold
		l2.TextSize = 15
		l2.TextXAlignment = Enum.TextXAlignment.Right
		l2.TextColor3 = Color3.fromRGB(62, 94, 58)
		l2.Text = mt[2]
		l2.Parent = row
	end
end

-- Modal Pengaturan Ringkas (Mute Musik, Mute SFX, & Mode Grafis Ringan Laptop Kentang!)
function UIController.OpenSettings()
	local scroll = createModalWindow(
		"Pengaturan",
		"Sesuaikan musik, efek suara, atau aktifkan Mode Grafis Ringan untuk laptop berspesifikasi rendah."
	)

	local function addToggleRow(title: string, desc: string, isOn: boolean, onLabel: string, offLabel: string, onToggle: () -> boolean)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 62)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Parent = scroll
		addCorner(row, 10)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1.4)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -138, 1, -10)
		lbl.Position = UDim2.fromOffset(12, 5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(40, 47, 40)
		lbl.Text = title .. "\n" .. desc
		lbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(112, 36)
		btn.Position = UDim2.new(1, -124, 0.5, -18)
		btn.Font = Enum.Font.BuilderSansBold
		btn.TextSize = 14
		btn.TextColor3 = Color3.fromRGB(249, 249, 244)
		btn.Parent = row
		addCorner(btn, 9)

		local function paint(active: boolean)
			btn.BackgroundColor3 = if active then Color3.fromRGB(78, 116, 72) else Color3.fromRGB(150, 154, 143)
			btn.Text = if active then onLabel else offLabel
		end
		paint(isOn)
		btn.MouseButton1Click:Connect(function()
			local nextState = onToggle()
			paint(nextState)
			AudioController.PlaySFX("Click")
		end)
	end

	addToggleRow(
		"Musik Latar (BGM)",
		"Musik suasana pedesaan.",
		not AudioController.IsMusicMuted(),
		"Menyala",
		"Mati",
		function()
			local muted = AudioController.SetMusicMuted(not AudioController.IsMusicMuted())
			return not muted
		end
	)
	addToggleRow(
		"Efek Suara (SFX)",
		"Suara interaksi tombol, panen, kompos, memancing, & naik level.",
		not AudioController.IsSfxMuted(),
		"Menyala",
		"Mati",
		function()
			local muted = AudioController.SetSfxMuted(not AudioController.IsSfxMuted())
			return not muted
		end
	)
	addToggleRow(
		"Mode Grafis Ringan",
		"Matikan partikel hujan, kelopak, & kunang-kunang agar FPS mulus di laptop ringan.",
		WeatherVFXController.IsLowGraphics(),
		"RINGAN ON",
		"Mati",
		function()
			return WeatherVFXController.SetLowGraphics(not WeatherVFXController.IsLowGraphics())
		end
	)
end

-- Modal Mini-Game Memancing Santai di Sungai (Timing Bar Interaktif!)
function UIController.OpenFishingMinigame(spotName: string)
	local scroll = createModalWindow(
		"Memancing, " .. spotName,
		"Tekan tombol 'Tarik Pancing!' tepat saat pelampung berada di zona HIJAU atau EMAS!"
	)

	local barCard = Instance.new("Frame")
	barCard.Size = UDim2.new(1, -12, 0, 96)
	barCard.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
	barCard.Parent = scroll
	addCorner(barCard, 12)
	addStroke(barCard, Color3.fromRGB(207, 210, 196), 1.8)

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -36, 0, 28)
	track.Position = UDim2.new(0, 18, 0.5, -14)
	track.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
	track.BorderSizePixel = 0
	track.Parent = barCard
	addCorner(track, 14)

	local greenZone = Instance.new("Frame")
	greenZone.Size = UDim2.fromScale(0.32, 1)
	greenZone.Position = UDim2.fromScale(0.34, 0)
	greenZone.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	greenZone.BorderSizePixel = 0
	greenZone.Parent = track
	addCorner(greenZone, 10)

	local goldZone = Instance.new("Frame")
	goldZone.Size = UDim2.fromScale(0.10, 1)
	goldZone.Position = UDim2.fromScale(0.45, 0)
	goldZone.BackgroundColor3 = Color3.fromRGB(226, 228, 216)
	goldZone.BorderSizePixel = 0
	goldZone.Parent = track
	addCorner(goldZone, 6)

	local bobber = Instance.new("Frame")
	bobber.Size = UDim2.new(0, 12, 1, 10)
	bobber.AnchorPoint = Vector2.new(0.5, 0.5)
	bobber.Position = UDim2.fromScale(0.1, 0.5)
	bobber.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	bobber.BorderSizePixel = 0
	bobber.ZIndex = 5
	bobber.Parent = track
	addCorner(bobber, 6)

	local catchBtn = Instance.new("TextButton")
	catchBtn.Size = UDim2.new(1, -12, 0, 50)
	catchBtn.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
	catchBtn.Font = Enum.Font.BuilderSansBold
	catchBtn.TextSize = 17
	catchBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	catchBtn.Text = "Tarik Pancing"
	catchBtn.Parent = scroll
	addCorner(catchBtn, 12)

	local running = true
	local cursor = 0.08
	local dir = 1
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function(dt)
		if not running or not bobber.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		cursor += dir * dt * 1.15
		if cursor >= 0.94 then
			cursor = 0.94
			dir = -1
		elseif cursor <= 0.06 then
			cursor = 0.06
			dir = 1
		end
		bobber.Position = UDim2.fromScale(cursor, 0.5)
	end)

	catchBtn.MouseButton1Click:Connect(function()
		if not running then
			return
		end
		running = false
		if conn then
			conn:Disconnect()
		end
		local quality = "Miss"
		if cursor >= 0.44 and cursor <= 0.56 then
			quality = "Great"
		elseif cursor >= 0.33 and cursor <= 0.67 then
			quality = "Good"
		end
		if quality == "Miss" then
			AudioController.PlaySFX("Alert")
		else
			AudioController.PlaySFX("FishCatch")
		end
		local shopAction = if remotesFolder then remotesFolder:FindFirstChild("ShopAction") else nil
		if shopAction and shopAction:IsA("RemoteEvent") then
			shopAction:FireServer({ Action = "FinishFishing", Quality = quality })
		end
		closeModal()
	end)
end

-- Pesanan harian & permintaan kecil warga (panelnya di OrderPanel)
function UIController.OpenDailyOrders()
	OrderPanel.Open(currentProfile or {})
end

-- Modal Buku Edukasi Lengkap (Tanaman + Hama/Bakteri/Jamur + Akses Kuis TANIRO)
function UIController.OpenEducationBook()
	local scroll = createModalWindow(
		"Kitab Tani",
		"Pelajari prosedur bertanam musiman, penanganan hama/penyakit, dan uji ilmu lewat Kuis TANIRO!"
	)

	-- Banner Akses Kuis Edukasi Pertanian PKM
	local bestScore = if currentProfile then (currentProfile.QuizBestScore or 0) else 0
	local quizBanner = Instance.new("TextButton")
	quizBanner.Size = UDim2.new(1, -12, 0, 52)
	quizBanner.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
	quizBanner.Font = Enum.Font.BuilderSansBold
	quizBanner.TextSize = 16
	quizBanner.TextColor3 = Color3.fromRGB(249, 249, 244)
	quizBanner.Text = "Ikuti Kuis Ilmu Tani TANIRO (Skor Terbaik: " .. tostring(bestScore) .. "% • Hadiah Koin & Bibit!)"
	quizBanner.Parent = scroll
	addCorner(quizBanner, 12)
	quizBanner.MouseButton1Click:Connect(function()
		UIController.OpenQuiz()
	end)

	-- Bagian 1: Daftar Tanaman
	local sec1 = Instance.new("TextLabel")
	sec1.Size = UDim2.new(1, -12, 0, 28)
	sec1.BackgroundTransparency = 1
	sec1.Font = Enum.Font.BuilderSansBold
	sec1.TextSize = 17
	sec1.TextXAlignment = Enum.TextXAlignment.Left
	sec1.TextColor3 = Color3.fromRGB(62, 94, 58)
	sec1.Text = "Panduan Komoditas & Musim Tanam"
	sec1.Parent = scroll

	for _, cropId in ipairs(CropConfig.Order) do
		local crop = CropConfig.Crops[cropId]
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -12, 0, 68)
		card.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, Color3.fromRGB(207, 210, 196), 1.5)

		local info = Instance.new("TextLabel")
		info.Size = UDim2.new(1, -150, 1, -12)
		info.Position = UDim2.fromOffset(12, 6)
		info.BackgroundTransparency = 1
		info.Font = Enum.Font.BuilderSans
		info.TextSize = 15
		info.TextWrapped = true
		info.TextXAlignment = Enum.TextXAlignment.Left
		info.TextColor3 = Color3.fromRGB(40, 47, 40)
		info.Text = crop.DisplayName .. " (" .. crop.SeasonLabel .. ")\n" .. crop.Summary
		info.Parent = card

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(124, 38)
		btn.Position = UDim2.new(1, -136, 0.5, -19)
		btn.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
		btn.Font = Enum.Font.BuilderSansBold
		btn.TextSize = 14
		btn.TextColor3 = Color3.fromRGB(249, 249, 244)
		btn.Text = "Lihat Prosedur"
		btn.Parent = card
		addCorner(btn, 8)
		btn.MouseButton1Click:Connect(function()
			showCropEducationModal(cropId, nil)
		end)
	end

	-- Bagian: merawat tanah & mencegah penyakit
	local careCards = {
		"Rotasi tanaman\nGanti KELUARGA tanaman setiap habis panen. Tomat dan cabai sekeluarga (terung-terungan), jadi selingi dengan kubis, jagung, padi, atau stroberi.",
		"Kesuburan tanah\nSetiap panen mengambil unsur hara. Tambahkan kompos atau istirahatkan petaknya. Tanah di bawah 60% membuat tanaman tumbuh lebih lambat.",
		"Periksa daun [R]\nUlat dan bercak yang ketahuan sejak awal bisa ditangani tanpa obat. Membersihkan gulma memotong risiko penyakit menjadi setengah.",
		"Cabut yang sakit parah\nTanaman sakit yang dibiarkan bisa menulari petak sebelah. Di lapangan, tanaman yang layu bakteri parah biasanya dicabut dan dibuang jauh dari kebun.",
	}
	local secCare = Instance.new("TextLabel")
	secCare.Size = UDim2.new(1, -12, 0, 28)
	secCare.BackgroundTransparency = 1
	secCare.Font = Enum.Font.BuilderSansBold
	secCare.TextSize = 17
	secCare.TextXAlignment = Enum.TextXAlignment.Left
	secCare.TextColor3 = Color3.fromRGB(40, 47, 40)
	secCare.Text = "Merawat Tanah & Mencegah Penyakit"
	secCare.Parent = scroll
	for _, content in ipairs(careCards) do
		local card = Instance.new("TextLabel")
		card.Size = UDim2.new(1, -12, 0, 82)
		card.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		card.Font = Enum.Font.BuilderSans
		card.TextSize = 15
		card.TextWrapped = true
		card.TextXAlignment = Enum.TextXAlignment.Left
		card.TextColor3 = Color3.fromRGB(40, 47, 40)
		card.Text = content
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, Color3.fromRGB(207, 210, 196), 1.4)
		addPadding(card, 10)
	end

	-- Bagian 2: Panduan Hama, Bakteri & Penyakit
	local sec2 = Instance.new("TextLabel")
	sec2.Size = UDim2.new(1, -12, 0, 28)
	sec2.BackgroundTransparency = 1
	sec2.Font = Enum.Font.BuilderSansBold
	sec2.TextSize = 17
	sec2.TextXAlignment = Enum.TextXAlignment.Left
	sec2.TextColor3 = Color3.fromRGB(158, 78, 62)
	sec2.Text = "Panduan Mengatasi Hama, Bakteri & Penyakit"
	sec2.Parent = scroll

	for _, d in pairs(DiseaseConfig.Diseases) do
		local card = Instance.new("TextLabel")
		card.Size = UDim2.new(1, -12, 0, 74)
		card.BackgroundColor3 = Color3.fromRGB(246, 234, 228)
		card.Font = Enum.Font.BuilderSans
		card.TextSize = 15
		card.TextWrapped = true
		card.TextXAlignment = Enum.TextXAlignment.Left
		card.TextColor3 = Color3.fromRGB(158, 78, 62)
		card.Text = string.format(
			"%s [%s], Obat: %s\n%s",
			d.DisplayName,
			d.Category,
			d.CureItemName,
			d.EducationNote
		)
		card.Parent = scroll
		addCorner(card, 10)
		addStroke(card, Color3.fromRGB(207, 210, 196), 1.5)
		addPadding(card, 10)
	end
end

-- === RPG GRID BACKPACK KOTAK-KOTAK (12 Slot Awal, Slot 13-36 Terkunci via Misi Tas!) ===
-- Jendela Tas & Karakter (isinya di InventoryPanel)
function UIController.OpenInventory(initialFilter: string?)
	if currentProfile then
		InventoryPanel.Open(currentProfile, initialFilter)
	end
end

-- === BUKU ENSIKLOPEDIA / KOLEKSI IKAN & TANAMAN (Fish & Crop Index) ===
function UIController.OpenCollectionIndex(initialTab: string?)
	local activeTab = initialTab or "Ikan"
	local profile = currentProfile
	local fishJournal = if profile and profile.Journal and profile.Journal.Fish then profile.Journal.Fish else {}
	local cropJournal = if profile and profile.Journal and profile.Journal.Crops then profile.Journal.Crops else {}
	local milestones = if profile and profile.Journal and profile.Journal.ClaimedIndexMilestones then profile.Journal.ClaimedIndexMilestones else {}
	local rodLv = if profile and profile.ToolLevels then (profile.ToolLevels.Joran or 1) else 1
	local rodName = if rodLv >= 3 then "Joran Emas Lv.3" elseif rodLv == 2 then "Joran Karbon Lv.2" else "Joran Bambu Lv.1"

	local fishDisc = 0
	for _, fid in ipairs(FishConfig.Order) do
		local entry = fishJournal[fid]
		if entry and (entry.Caught or 0) > 0 then
			fishDisc += 1
		end
	end
	local cropDisc = 0
	for _, cid in ipairs(CropConfig.Order) do
		local entry = cropJournal[cid]
		if entry and (entry.Harvested or 0) > 0 then
			cropDisc += 1
		end
	end

	local scroll = createModalWindow(
		"Koleksi",
		string.format("Ikan: %d/%d • Tanaman: %d/%d • Joran Aktif: %s", fishDisc, #FishConfig.Order, cropDisc, #CropConfig.Order, rodName)
	)

	-- Bar Tab Pemilih: Ikan vs Tanaman
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -12, 0, 42)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = scroll

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.Parent = tabBar

	local tabs = {
		{ Id = "Ikan", Label = string.format("Koleksi Ikan (%d / %d)", fishDisc, #FishConfig.Order), Col = Color3.fromRGB(101, 109, 97) },
		{ Id = "Tanaman", Label = string.format("Koleksi Tanaman (%d / %d)", cropDisc, #CropConfig.Order), Col = Color3.fromRGB(62, 94, 58) },
	}
	for _, t in ipairs(tabs) do
		local isSel = (activeTab == t.Id)
		local tb = Instance.new("TextButton")
		tb.Size = UDim2.new(0.5, -5, 1, 0)
		tb.BackgroundColor3 = if isSel then t.Col else Color3.fromRGB(249, 249, 244)
		tb.Font = Enum.Font.BuilderSansBold
		tb.TextSize = 15
		tb.TextColor3 = if isSel then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(40, 47, 40)
		tb.Text = t.Label
		tb.Parent = tabBar
		addCorner(tb, 11)
		addStroke(tb, if isSel then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), if isSel then 1.8 else 1.2)
		tb.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			UIController.OpenCollectionIndex(t.Id)
		end)
	end

	-- Kartu Target Milestone Bonus Koin & XP
	local mileBox = Instance.new("Frame")
	mileBox.Size = UDim2.new(1, -12, 0, 52)
	mileBox.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	mileBox.Parent = scroll
	addCorner(mileBox, 11)
	addStroke(mileBox, Color3.fromRGB(207, 210, 196), 1.4)

	local mText = Instance.new("TextLabel")
	mText.Size = UDim2.new(1, -20, 1, -8)
	mText.Position = UDim2.fromOffset(10, 4)
	mText.BackgroundTransparency = 1
	mText.Font = Enum.Font.BuilderSansMedium
	mText.TextSize = 13
	mText.TextWrapped = true
	mText.TextXAlignment = Enum.TextXAlignment.Left
	mText.TextColor3 = Color3.fromRGB(40, 47, 40)
	local mFish5 = (if milestones.FishHalf then "✓ " else "") .. string.format("5/%d Ikan (+150G)", #FishConfig.Order)
	local mFish9 = (if milestones.FishAll then "✓ " else "") .. string.format("%d/%d Ikan (+450G)", #FishConfig.Order, #FishConfig.Order)
	local mCrop6 = if milestones.CropAll then "✓ 6/6 Tanaman (+300G)" else "6/6 Tanaman (+300G)"
	mText.Text = "Hadiah koleksi (masuk otomatis)\n" .. mFish5 .. "   •   " .. mFish9 .. "   •   " .. mCrop6
	mText.Parent = mileBox

	if activeTab == "Ikan" then
		for _, fishId in ipairs(FishConfig.Order) do
			local f = FishConfig.Fish[fishId]
			if f then
				local rec = fishJournal[fishId]
				local discovered = (rec ~= nil) and ((rec.Caught or 0) > 0)
				local isSecret = (f.Rarity == "SECRET")
				local rCol = if isSecret then UITheme.Wood else (FishConfig.RarityColors[f.Rarity] or Color3.fromRGB(78, 148, 188))

				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -12, 0, 78)
				card.BackgroundColor3 = if not discovered
					then Color3.fromRGB(228, 230, 219)
					elseif isSecret then Color3.fromRGB(249, 249, 244)
					else Color3.fromRGB(249, 249, 244)
				card.Parent = scroll
				addCorner(card, 12)
				addStroke(card, UITheme.Line, if isSecret and discovered then 2.2 else 1.4)

				local iconBox = Instance.new("Frame")
				iconBox.Size = UDim2.fromOffset(52, 52)
				iconBox.Position = UDim2.new(0, 12, 0.5, -26)
				iconBox.BackgroundColor3 = if discovered then rCol else Color3.fromRGB(228, 230, 219)
				iconBox.BackgroundTransparency = if discovered then 0.82 else 0.15
				iconBox.Parent = card
				addCorner(iconBox, 12)
				addStroke(iconBox, UITheme.Line, 1.2)

				local ic = Instance.new("TextLabel")
				ic.Size = UDim2.fromScale(1, 1)
				ic.BackgroundTransparency = 1
				ic.Font = Enum.Font.BuilderSansBold
				ic.TextSize = if discovered then 28 else 26
				ic.TextColor3 = if discovered then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(101, 109, 97)
				ic.Text = if discovered then "" else "?"
				ic.Parent = iconBox
				if discovered then
					ItemIcons.Put(iconBox, fishId, 50, "ikan", f.Color)
				end

				local badge = Instance.new("TextLabel")
				badge.Size = UDim2.fromOffset(82, 22)
				badge.Position = UDim2.new(1, -94, 0, 10)
				badge.BackgroundColor3 = rCol
				badge.Font = Enum.Font.BuilderSansBold
				badge.TextSize = 12
				badge.TextColor3 = Color3.fromRGB(249, 249, 244)
				badge.Text = if isSecret then "Secret" else f.Rarity
				badge.Parent = card
				addCorner(badge, 8)

				local titleLbl = Instance.new("TextLabel")
				titleLbl.Size = UDim2.new(1, -178, 0, 22)
				titleLbl.Position = UDim2.fromOffset(74, 9)
				titleLbl.BackgroundTransparency = 1
				titleLbl.Font = Enum.Font.BuilderSansBold
				titleLbl.TextSize = 16
				titleLbl.TextXAlignment = Enum.TextXAlignment.Left
				titleLbl.TextColor3 = if discovered then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(101, 109, 97)
				titleLbl.Text = if discovered then f.DisplayName else "Belum ditemukan"
				titleLbl.Parent = card

				local infoLbl = Instance.new("TextLabel")
				infoLbl.Size = UDim2.new(1, -86, 0, 40)
				infoLbl.Position = UDim2.fromOffset(74, 32)
				infoLbl.BackgroundTransparency = 1
				infoLbl.Font = Enum.Font.BuilderSans
				infoLbl.TextSize = 14
				infoLbl.TextWrapped = true
				infoLbl.TextXAlignment = Enum.TextXAlignment.Left
				infoLbl.TextYAlignment = Enum.TextYAlignment.Top
				infoLbl.TextColor3 = if discovered then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(101, 109, 97)
				if discovered then
					infoLbl.Text = string.format(
						"Rekor Berat: %.2f kg • Ditangkap: %dx • Jual: %d G\n%s",
						rec.BestWeight or 0,
						rec.Caught or 0,
						f.SellPrice,
						f.Description
					)
				else
					infoLbl.Text = if isSecret
						then string.format("Ikan secret. Saat ia menyambar, kenai %d dari %d tarikan. Joran yang lebih baik melebarkan bidang tepatnya.", FishConfig.SecretHitsNeeded, FishConfig.SecretTugs)
						else "Memancinglah di Dermaga Sungai Barat atau Sungai Selatan untuk mencatat spesies ini!"
				end
				infoLbl.Parent = card
			end
		end
	else
		for _, cropId in ipairs(CropConfig.Order) do
			local c = CropConfig.Crops[cropId]
			if c then
				local rec = cropJournal[cropId]
				local discovered = (rec ~= nil) and ((rec.Harvested or 0) > 0)
				local accentCol = Color3.fromRGB(72, 142, 86)

				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -12, 0, 78)
				card.BackgroundColor3 = if discovered then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(228, 230, 219)
				card.Parent = scroll
				addCorner(card, 12)
				addStroke(card, if discovered then accentCol else Color3.fromRGB(207, 210, 196), 1.4)

				local iconBox = Instance.new("Frame")
				iconBox.Size = UDim2.fromOffset(52, 52)
				iconBox.Position = UDim2.new(0, 12, 0.5, -26)
				iconBox.BackgroundColor3 = if discovered then accentCol else Color3.fromRGB(228, 230, 219)
				iconBox.BackgroundTransparency = if discovered then 0.82 else 0.15
				iconBox.Parent = card
				addCorner(iconBox, 12)
				addStroke(iconBox, if discovered then accentCol else Color3.fromRGB(207, 210, 196), 1.2)

				local ic = Instance.new("TextLabel")
				ic.Size = UDim2.fromScale(1, 1)
				ic.BackgroundTransparency = 1
				ic.Font = Enum.Font.BuilderSansBold
				ic.TextSize = 26
				ic.TextColor3 = if discovered then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(101, 109, 97)
				ic.Text = if discovered then "" else "?"
				ic.Parent = iconBox
				if discovered then
					UITheme.Icon(iconBox, UITheme.CropIcon(cropId), 28, CropConfig.Crops[cropId].FruitColor)
				end

				local badge = Instance.new("TextLabel")
				badge.Size = UDim2.fromOffset(96, 22)
				badge.Position = UDim2.new(1, -108, 0, 10)
				badge.BackgroundColor3 = if discovered then accentCol else Color3.fromRGB(228, 230, 219)
				badge.Font = Enum.Font.BuilderSansBold
				badge.TextSize = 12
				badge.TextColor3 = Color3.fromRGB(249, 249, 244)
				badge.Text = c.SeasonLabel
				badge.Parent = card
				addCorner(badge, 8)

				local titleLbl = Instance.new("TextLabel")
				titleLbl.Size = UDim2.new(1, -192, 0, 22)
				titleLbl.Position = UDim2.fromOffset(74, 9)
				titleLbl.BackgroundTransparency = 1
				titleLbl.Font = Enum.Font.BuilderSansBold
				titleLbl.TextSize = 16
				titleLbl.TextXAlignment = Enum.TextXAlignment.Left
				titleLbl.TextColor3 = if discovered then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(101, 109, 97)
				titleLbl.Text = if discovered then c.DisplayName else "??? (Belum Pernah Dipanen)"
				titleLbl.Parent = card

				local infoLbl = Instance.new("TextLabel")
				infoLbl.Size = UDim2.new(1, -86, 0, 40)
				infoLbl.Position = UDim2.fromOffset(74, 32)
				infoLbl.BackgroundTransparency = 1
				infoLbl.Font = Enum.Font.BuilderSans
				infoLbl.TextSize = 14
				infoLbl.TextWrapped = true
				infoLbl.TextXAlignment = Enum.TextXAlignment.Left
				infoLbl.TextYAlignment = Enum.TextYAlignment.Top
				infoLbl.TextColor3 = if discovered then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(101, 109, 97)
				if discovered then
					infoLbl.Text = string.format(
						"Total Dipanen: %dx • Unggul: %dx • Harga Jual: %d G\n%s",
						rec.Harvested or 0,
						rec.PremiumCount or 0,
						c.SellPrice,
						c.Summary
					)
				else
					infoLbl.Text = "Beli bibitnya di Toko Bibit, rawat hingga matang di Kebun Utama, lalu panen untuk melengkapi ensiklopedia!"
				end
				infoLbl.Parent = card
			end
		end
	end
end

-- Modal Toko sesuai NPC yang diajak bicara
function UIController.OpenShop(shopId: string)
	ShopPanel.Open(shopId, currentProfile or {}, {
		Fire = PanelKit.Hooks().Fire,
		CropGuide = function(cropId: string)
			showCropEducationModal(cropId, "TokoBibit")
		end,
	})
end

function UIController.OpenKitchen(atStove: boolean)
	CookPanel.Open(currentProfile or {}, atStove, PanelKit.Hooks().Fire)
end

function UIController.OpenStories()
	StoryPanel.Open(currentProfile or {}, function(id: string, target: Vector3?)
		closeModal()
		if target then
			-- Cerita belum dimulai: panah menuju warganya
			WaypointController.SetGuide({ Name = "Temui warga", Pos = target })
		else
			PanelKit.Hooks().Fire("StoryAction", { Action = "Track", Id = id })
		end
		WaypointController.SetEnabled(true)
	end)
end

-- Modal Kuis Edukasi Pertanian Interaktif (5 Soal oleh TANIRO, Sang Petani Agung)
function UIController.OpenQuiz()
	local answers: { [number]: number } = {}
	local qIndex = 1
	local questions = QuizConfig.Questions

	local function renderQuestion()
		local q = questions[qIndex]
		if not q then
			-- Kirim seluruh jawaban ke Server untuk dinilai & diberikan hadiah
			if remotesFolder then
				local submit = remotesFolder:FindFirstChild("SubmitQuiz")
				if submit and submit:IsA("RemoteEvent") then
					submit:FireServer(answers)
				end
			end
			closeModal()
			return
		end

		local scroll = createModalWindow(
			"Ujian Ilmu Tani TANIRO, Soal " .. tostring(qIndex) .. " / " .. tostring(#questions),
			"Jawab minimal 60% benar untuk meraih hadiah +150 G, +2 Pupuk Organik & +1 Bibit Stroberi!",
			true -- jangan tertutup karena klik di luar
		)

		local qCard = Instance.new("TextLabel")
		qCard.Size = UDim2.new(1, -12, 0, 74)
		qCard.BackgroundColor3 = Color3.fromRGB(232, 239, 226)
		qCard.Font = Enum.Font.BuilderSansBold
		qCard.TextSize = 17
		qCard.TextWrapped = true
		qCard.TextXAlignment = Enum.TextXAlignment.Left
		qCard.TextColor3 = Color3.fromRGB(62, 94, 58)
		qCard.Text = q.Question
		qCard.Parent = scroll
		addCorner(qCard, 10)
		addPadding(qCard, 12)

		local feedbackLbl = Instance.new("TextLabel")
		feedbackLbl.Size = UDim2.new(1, -12, 0, 62)
		feedbackLbl.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		feedbackLbl.Font = Enum.Font.BuilderSans
		feedbackLbl.TextSize = 15
		feedbackLbl.TextWrapped = true
		feedbackLbl.TextXAlignment = Enum.TextXAlignment.Left
		feedbackLbl.TextColor3 = Color3.fromRGB(40, 47, 40)
		feedbackLbl.Visible = false
		feedbackLbl.Parent = scroll
		addCorner(feedbackLbl, 10)
		addPadding(feedbackLbl, 10)

		local nextBtn = Instance.new("TextButton")
		nextBtn.Size = UDim2.new(1, -12, 0, 44)
		nextBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
		nextBtn.Font = Enum.Font.BuilderSansBold
		nextBtn.TextSize = 16
		nextBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		nextBtn.Text = if qIndex < #questions then "Soal Berikutnya" else "Lihat Skor & Klaim Hadiah"
		nextBtn.Visible = false
		nextBtn.Parent = scroll
		addCorner(nextBtn, 10)

		local answered = false
		local optionBtns: { TextButton } = {}

		for optIdx, optText in ipairs(q.Options) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, -12, 0, 46)
			btn.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
			btn.Font = Enum.Font.BuilderSans
			btn.TextSize = 16
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.TextColor3 = Color3.fromRGB(40, 47, 40)
			btn.Text = "  " .. optText
			local side = Instance.new("UIPadding")
			side.PaddingLeft = UDim.new(0, 14)
			side.PaddingRight = UDim.new(0, 10)
			side.Parent = btn
			btn.Parent = scroll
			addCorner(btn, 10)
			addStroke(btn, Color3.fromRGB(207, 210, 196), 1.5)
			table.insert(optionBtns, btn)

			btn.MouseButton1Click:Connect(function()
				if answered then
					return
				end
				answered = true
				answers[qIndex] = optIdx
				local isCorrect = (optIdx == q.CorrectIndex)
				btn.BackgroundColor3 = if isCorrect then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(226, 228, 216)
				if not isCorrect and optionBtns[q.CorrectIndex] then
					optionBtns[q.CorrectIndex].BackgroundColor3 = Color3.fromRGB(232, 239, 226)
				end
				feedbackLbl.Text = (if isCorrect then "Benar! " else "Kurang tepat. ") .. q.Explanation
				feedbackLbl.Visible = true
				nextBtn.Visible = true
			end)
		end

		nextBtn.MouseButton1Click:Connect(function()
			qIndex += 1
			renderQuestion()
		end)
	end

	renderQuestion()
end

function UIController.ShowQuizSummary(result: { Correct: number, Total: number, ScorePercent: number, Passed: boolean, RewardGiven: boolean })
	local scroll = createModalWindow(
		"Hasil Kuis Literasi Pertanian",
		"Nilai Evaluasi Edukasi PKM, Desa Harmoni"
	)

	local card = Instance.new("TextLabel")
	card.Size = UDim2.new(1, -12, 0, 180)
	card.BackgroundColor3 = if result.Passed then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(246, 234, 228)
	card.Font = Enum.Font.BuilderSansBold
	card.TextSize = 19
	card.TextWrapped = true
	card.TextColor3 = Color3.fromRGB(40, 47, 40)
	local rewardLine = if result.RewardGiven
		then "\n\n Hadiah TANIRO Diklaim: +150 G, +2 Pupuk Kompos Organik, & +1 Bibit Stroberi!"
		elseif result.Passed then "\n\n Selamat! Pemahaman pertanianmu luar biasa!"
		else "\n\n Pelajari lagi Buku Edukasi lalu coba ulang untuk membuka hadiah!"
	card.Text = string.format(
		"Skor Literasi Pertanianmu: %d%%\n(%d benar dari %d soal)%s",
		result.ScorePercent,
		result.Correct,
		result.Total,
		rewardLine
	)
	card.Parent = scroll
	addCorner(card, 12)
	addPadding(card, 16)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(1, -12, 0, 44)
	closeBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	closeBtn.Font = Enum.Font.BuilderSansBold
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	closeBtn.Text = "Kembali Bertani"
	closeBtn.Parent = scroll
	addCorner(closeBtn, 10)
	closeBtn.MouseButton1Click:Connect(closeModal)
end

-- Dialog Interaktif NPC Bergaya RPG Storybook (Medali Inisial Karakter + Efek Ketik Halus + Bingkai Perkamen Hangat!)
function UIController.OpenNPCDialog(payload: { Name: string, Role: string, Lines: { string }, CanOpenQuiz: boolean?, Request: { Label: string, Ready: boolean }?, Story: { Id: string, Label: string }? })
	local backdrop = beginModal(false)
	isNpcDialogOpen = true

	local box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(664, 236)
	box.Position = UDim2.new(0.5, 0, 1, -142)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	box.BorderSizePixel = 0
	box.Parent = backdrop
	addCorner(box, 20)
	addStroke(box, Color3.fromRGB(207, 210, 196), 3)

	local pop = Instance.new("UIScale")
	pop.Scale = 1
	pop.Parent = box
	-- Perkecil kotak dialog di layar HP yang lebih sempit dari 664 px
	local cam = Workspace.CurrentCamera
	local fitScale = if cam then math.min(1, (cam.ViewportSize.X - 24) / 664) else 1
	pop.Scale = fitScale

	-- Medali lambang karakter di kiri kotak dialog
	local avatarCrest = Instance.new("Frame")
	avatarCrest.Size = UDim2.fromOffset(64, 64)
	avatarCrest.Position = UDim2.fromOffset(20, 20)
	avatarCrest.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	avatarCrest.BorderSizePixel = 0
	avatarCrest.Parent = box
	addCorner(avatarCrest, 32)
	addStroke(avatarCrest, Color3.fromRGB(207, 210, 196), 2.5)

	local avatarInitial = Instance.new("TextLabel")
	avatarInitial.Size = UDim2.fromScale(1, 1)
	avatarInitial.BackgroundTransparency = 1
	avatarInitial.Font = Enum.Font.BuilderSansBold
	avatarInitial.TextSize = 26
	avatarInitial.TextColor3 = Color3.fromRGB(249, 249, 244)
	avatarInitial.Text = string.sub(payload.Name, 1, 1)
	avatarInitial.Parent = avatarCrest

	local speakerBadge = Instance.new("Frame")
	speakerBadge.Size = UDim2.fromOffset(480, 26)
	speakerBadge.Position = UDim2.fromOffset(100, 16)
	speakerBadge.BackgroundTransparency = 1
	speakerBadge.BorderSizePixel = 0
	speakerBadge.Parent = box

	local speakerLbl = Instance.new("TextLabel")
	speakerLbl.Size = UDim2.new(1, -24, 1, 0)
	speakerLbl.Position = UDim2.fromOffset(0, 0)
	speakerLbl.BackgroundTransparency = 1
	speakerLbl.Font = Enum.Font.BuilderSansBold
	speakerLbl.TextSize = 16
	speakerLbl.TextXAlignment = Enum.TextXAlignment.Left
	speakerLbl.TextColor3 = Color3.fromRGB(40, 47, 40)
	speakerLbl.Text = payload.Name .. "  •  " .. payload.Role
	speakerLbl.Parent = speakerBadge

	local textLbl = Instance.new("TextLabel")
	textLbl.Size = UDim2.new(1, -124, 0, 118)
	textLbl.Position = UDim2.fromOffset(100, 46)
	textLbl.BackgroundTransparency = 1
	textLbl.Font = Enum.Font.BuilderSans
	textLbl.TextSize = 20
	textLbl.TextWrapped = true
	textLbl.TextXAlignment = Enum.TextXAlignment.Left
	textLbl.TextYAlignment = Enum.TextYAlignment.Top
	textLbl.TextColor3 = Color3.fromRGB(40, 47, 40)
	textLbl.Parent = box

	local nextBtn = Instance.new("TextButton")
	nextBtn.Size = UDim2.fromOffset(168, 42)
	nextBtn.Position = UDim2.new(1, -188, 1, -56)
	nextBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	nextBtn.Font = Enum.Font.BuilderSansBold
	nextBtn.TextSize = 16
	nextBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	nextBtn.Parent = box
	addCorner(nextBtn, 21)
	addStroke(nextBtn, Color3.fromRGB(207, 210, 196), 1.5)
	attachInteractiveFeel(nextBtn)

	local pageLbl = Instance.new("TextLabel")
	pageLbl.Size = UDim2.fromOffset(140, 30)
	pageLbl.Position = UDim2.new(0, 26, 1, -48)
	pageLbl.BackgroundTransparency = 1
	pageLbl.Font = Enum.Font.BuilderSansBold
	pageLbl.TextSize = 13
	pageLbl.TextXAlignment = Enum.TextXAlignment.Left
	pageLbl.TextColor3 = Color3.fromRGB(101, 109, 97)
	pageLbl.Parent = box

	local lines = payload.Lines
	if not lines or #lines == 0 then
		lines = { "Halo! Senang bertemu denganmu di sini." }
	end
	local idx = 1
	local typingToken = 0

	local function renderLine()
		typingToken += 1
		local myToken = typingToken
		local fullText = UITheme.Clean(lines[idx])
		textLbl.MaxVisibleGraphemes = 0
		textLbl.Text = fullText
		pageLbl.Text = "Percakapan " .. tostring(idx) .. " dari " .. tostring(#lines)
		nextBtn.Text = if idx < #lines then "Lanjut" else "Selesai"

		task.spawn(function()
			local totalLen = string.len(fullText)
			local cur = 0
			while cur < totalLen and typingToken == myToken and textLbl.Parent do
				cur = math.min(totalLen, cur + 3)
				textLbl.MaxVisibleGraphemes = cur
				task.wait(0.015)
			end
			if typingToken == myToken and textLbl.Parent then
				textLbl.MaxVisibleGraphemes = -1
			end
		end)
	end

	if payload.CanOpenQuiz then
		local qb = Instance.new("TextButton")
		qb.Size = UDim2.fromOffset(218, 42)
		qb.Position = UDim2.new(1, -418, 1, -56)
		qb.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
		qb.Font = Enum.Font.BuilderSansBold
		qb.TextSize = 15
		qb.TextColor3 = Color3.fromRGB(249, 249, 244)
		qb.Text = "Kuis Ilmu Tani"
		qb.Parent = box
		addCorner(qb, 21)
		addStroke(qb, Color3.fromRGB(207, 210, 196), 1.5)
		attachInteractiveFeel(qb)
		qb.MouseButton1Click:Connect(function()
			UIController.OpenQuiz()
		end)
	end

	local request = payload.Request
	if request then
		local rb = Instance.new("TextButton")
		rb.Size = UDim2.fromOffset(238, 42)
		rb.Position = UDim2.new(1, -438, 1, -56)
		rb.BackgroundColor3 = if request.Ready then Color3.fromRGB(128, 98, 64) else Color3.fromRGB(150, 154, 143)
		rb.Font = Enum.Font.BuilderSansBold
		rb.TextSize = 14
		rb.TextWrapped = true
		rb.TextColor3 = Color3.fromRGB(249, 249, 244)
		rb.Text = if request.Ready then (request.Label) else "Belum punya barangnya"
		rb.Parent = box
		addCorner(rb, 21)
		if request.Ready then
			attachInteractiveFeel(rb)
			rb.MouseButton1Click:Connect(function()
				closeModal()
				local deliver = if remotesFolder then remotesFolder:FindFirstChild("VillagerDeliver") else nil
				if deliver and deliver:IsA("RemoteEvent") then
					deliver:FireServer(payload.Name)
				end
			end)
		end
	end

	local story = payload.Story
	if story then
		-- Bila warga juga punya permintaan harian, kedua tombol berdampingan
		pageLbl.Visible = request == nil
		local sb = PanelKit.Button(box, story.Label, "kayu", function()
			PanelKit.Hooks().Fire("StoryAction", { Action = "Accept", Id = story.Id })
		end)
		sb.TextSize = 15
		sb.Size = UDim2.fromOffset(if request then 200 else 238, 42)
		sb.Position = if request then UDim2.new(0, 16, 1, -56) else UDim2.new(1, -438, 1, -56)
	end

	-- Tombol tutup supaya percakapan bisa dihentikan kapan saja
	local corner = Instance.new("Frame")
	corner.Size = UDim2.new(1, 0, 0, 56)
	corner.BackgroundTransparency = 1
	corner.Parent = box
	addCloseButton(corner)

	renderLine()
	nextBtn.MouseButton1Click:Connect(function()
		if textLbl.MaxVisibleGraphemes ~= -1 then
			typingToken += 1
			textLbl.MaxVisibleGraphemes = -1
			return
		end
		idx += 1
		if idx > #lines then
			closeModal()
		else
			renderLine()
		end
	end)
end

-- Tampilkan Toast Notifikasi Frosted-Glass Minimalis & Elegan!
function UIController.ShowToast(payload: { Title: string, Message: string, Kind: string })
	local styles: { [string]: { Accent: Color3, Picture: string } } = {
		Info = { Accent = Color3.fromRGB(112, 146, 150), Picture = "Cerita" },
		Success = { Accent = Color3.fromRGB(112, 158, 98), Picture = "Naik" },
		Warning = { Accent = Color3.fromRGB(176, 126, 56), Picture = "" },
		Danger = { Accent = UITheme.Danger, Picture = "" },
		Education = { Accent = Color3.fromRGB(150, 160, 112), Picture = "Kitab" },
	}
	local st = styles[payload.Kind] or styles.Info

	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(400, 72)
	toast.BackgroundColor3 = UITheme.Card
	toast.BackgroundTransparency = 0.03
	toast.BorderSizePixel = 0
	toast.Parent = toastContainer
	addCorner(toast, 14)

	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(196, 200, 184)
	ts.Transparency = 0
	ts.Thickness = 1
	ts.Parent = toast

	local tScale = Instance.new("UIScale")
	tScale.Scale = 0.90
	tScale.Parent = toast
	TweenService:Create(tScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	-- Gambar kecil sesuai jenis pesan: buku = pelajaran, bintang = berhasil, tanda seru = perhatian
	local badge = PanelKit.Box(toast, if payload.Kind == "Warning" or payload.Kind == "Danger" then PanelKit.Tints.Clay else PanelKit.Tints.Sand, 7)
	badge.Size = UDim2.fromOffset(44, 44)
	badge.Position = UDim2.fromOffset(10, 13)
	if st.Picture == "" then
		local mark = PanelKit.Text(badge, "!", 24, st.Accent, UITheme.Bold)
		mark.TextXAlignment = Enum.TextXAlignment.Center
		mark.Size = UDim2.fromScale(1, 1)
	else
		PanelKit.Picture(badge, st.Picture, 38, UDim2.fromOffset(3, 3), "lencana")
	end

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -76, 0, 20)
	tLbl.Position = UDim2.fromOffset(64, 9)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.BuilderSansBold
	tLbl.TextSize = 16
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextColor3 = UITheme.Ink
	tLbl.Text = UITheme.Clean(payload.Title or "Info")
	tLbl.Parent = toast

	local mLbl = Instance.new("TextLabel")
	mLbl.Size = UDim2.new(1, -76, 0, 34)
	mLbl.Position = UDim2.fromOffset(64, 30)
	mLbl.BackgroundTransparency = 1
	mLbl.Font = Enum.Font.BuilderSans
	mLbl.TextSize = 13
	mLbl.TextWrapped = true
	mLbl.TextXAlignment = Enum.TextXAlignment.Left
	mLbl.TextYAlignment = Enum.TextYAlignment.Top
	mLbl.TextColor3 = UITheme.Muted
	local payloadAny: any = payload
	mLbl.Text = UITheme.Clean(payloadAny.Message or payloadAny.Body or "")
	-- Pesan panjang mendapat baris tambahan supaya tidak terpotong
	local extraLines = math.max(0, math.ceil(#mLbl.Text / 48) - 2)
	toast.Size = UDim2.fromOffset(400, 72 + extraLines * 15)
	mLbl.Size = UDim2.new(1, -76, 0, 34 + extraLines * 15)
	mLbl.Parent = toast

	-- Lama tampil mengikuti panjang teks (sekitar 14 huruf per detik); pesan pelajaran 6-9 detik
	local letters = #tLbl.Text + #mLbl.Text
	local isLesson = payload.Kind == "Education"
	local seconds = if isLesson then math.clamp(letters / 14, 6, 9) else math.clamp(letters / 16, 3, 6)
	if isLesson then
		for index, old in ipairs(recentLessons) do
			if old.Title == tLbl.Text and old.Message == mLbl.Text then
				table.remove(recentLessons, index)
				break
			end
		end
		table.insert(recentLessons, 1, { Title = tLbl.Text, Message = mLbl.Text })
		recentLessons[MAX_LESSONS + 1] = nil
	end
	-- Paling banyak 3 pesan sekaligus; yang paling lama mengalah
	local stack = {}
	for _, child in ipairs(toastContainer:GetChildren()) do
		if child:IsA("Frame") and child ~= toast then
			table.insert(stack, child)
		end
	end
	if #stack >= 3 then
		stack[1]:Destroy()
	end
	task.delay(seconds, function()
		if toast and toast.Parent then
			TweenService:Create(tScale, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.90 }):Play()
			TweenService:Create(toast, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
			task.wait(0.25)
			if toast and toast.Parent then
				toast:Destroy()
			end
		end
	end)
end

function UIController.UpdateState(profile: any)
	currentProfile = profile

	-- 1. Layar utama: koin, tingkat, hari, misi, dan cerita yang sedang diikuti
	local used = 0
	for _, bucket in ipairs({ "Fish", "PremiumHarvests", "Harvests", "Seeds", "Items" }) do
		for _, qty in pairs(profile[bucket] or {}) do
			used += if (tonumber(qty) or 0) > 0 then 1 else 0
		end
	end
	local tracker = StoryPanel.Current(profile)
	HudPanel.SetProfile(profile, used, tracker)
	WaypointController.SetGuide(if tracker and tracker.Pos then { Name = tracker.Text, Pos = tracker.Pos } else nil)
	ShopPanel.Refresh(profile)
	CookPanel.Refresh(profile)

	-- 2. Kebutuhan tubuh dibaca VitalBars dari Attribute pemain; isi jendela Tas ikut diperbarui bila sedang terbuka
	InventoryPanel.Refresh(profile)

end

local function honkVespa()
	if not isRidingVespa then
		return
	end
	AudioController.PlayBell()
end

function UIController.UpdateVespaHUD(riding: boolean, speedKmh: number)
	isRidingVespa = riding
	if not vespaCard then
		return
	end
	vespaCard.Visible = riding and (playerGui:GetAttribute("HideAllHUD") ~= true)
	-- Notifikasi turun ke bawah kartu sepeda supaya tidak saling menutupi
	if toastContainer then
		toastContainer.Position = UDim2.new(0.5, 0, 0, if riding then 110 else 54)
	end
	if riding and vespaSpeedLbl then
		vespaSpeedLbl.Text = tostring(speedKmh) .. " km/jam"
	end
	-- Dynamic FOV Kamera: sedikit meluas saat ngebut di jalan raya agar berasa kencang!
	local cam = workspace.CurrentCamera
	if cam then
		local targetFov = if riding then (70 + math.clamp(speedKmh / 6.5, 0, 14)) else 70
		TweenService:Create(cam, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { FieldOfView = targetFov }):Play()
	end
end

function UIController.UpdateWeather(info: { WeatherId: string, DisplayName: string, Icon: string, Description: string, TimePhase: string?, ClockTime: number? })
	HudPanel.SetWeather(info.WeatherId, info.DisplayName, info.TimePhase)
end

function UIController.ShowAchievementUnlock(payload: { Title: string?, Message: string? })
	if not toastContainer then
		return
	end
	local banner = Instance.new("Frame")
	banner.Size = UDim2.new(1, 0, 0, 74)
	banner.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	banner.BackgroundTransparency = 0.06
	banner.BorderSizePixel = 0
	banner.Parent = toastContainer
	addCorner(banner, 14)
	addStroke(banner, Color3.fromRGB(190, 196, 178), 2.2)

	local sc = Instance.new("UIScale")
	sc.Scale = 0.82
	sc.Parent = banner
	TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -24, 0, 24)
	tLbl.Position = UDim2.fromOffset(12, 8)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.BuilderSansBold
	tLbl.TextSize = 16
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
	tLbl.Text = UITheme.Clean(payload.Title or "Lencana Terbuka")
	tLbl.Parent = banner

	local mLbl = Instance.new("TextLabel")
	mLbl.Size = UDim2.new(1, -24, 0, 34)
	mLbl.Position = UDim2.fromOffset(12, 34)
	mLbl.BackgroundTransparency = 1
	mLbl.Font = Enum.Font.BuilderSansMedium
	mLbl.TextSize = 13
	mLbl.TextWrapped = true
	mLbl.TextXAlignment = Enum.TextXAlignment.Left
	mLbl.TextYAlignment = Enum.TextYAlignment.Top
	mLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	mLbl.Text = UITheme.Clean(payload.Message or "")
	mLbl.Parent = banner

	task.delay(4.5, function()
		if banner and banner.Parent then
			local tw = TweenService:Create(banner, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
			tw:Play()
			TweenService:Create(tLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			TweenService:Create(mLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			tw.Completed:Wait()
			if banner.Parent then
				banner:Destroy()
			end
		end
	end)
end

function UIController.OpenAchievements()
	local profile = currentProfile
	local unlockedMap = if profile and profile.Achievements then profile.Achievements else {}
	local unlockedCount = 0
	for _, ach in ipairs(AchievementConfig) do
		if unlockedMap[ach.Id] then
			unlockedCount += 1
		end
	end

	local scroll = createModalWindow(
		"Lencana",
		string.format("Terkumpul %d / %d Lencana • Setiap lencana memberi bonus Koin & XP!", unlockedCount, #AchievementConfig)
	)

	for idx, ach in ipairs(AchievementConfig) do
		local isDone = unlockedMap[ach.Id] == true
		local curVal = 0
		if profile then
			if ach.Metric == "Level" then
				curVal = profile.Level or 1
			elseif ach.Metric == "Money" then
				curVal = profile.Money or 0
			elseif profile.Stats and profile.Stats[ach.Metric] then
				curVal = tonumber(profile.Stats[ach.Metric]) or 0
			end
		end
		local clamped = math.min(ach.Target, curVal)
		local ratio = if isDone then 1 else math.clamp(clamped / math.max(1, ach.Target), 0, 1)

		local card = Instance.new("Frame")
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, -8, 0, 84)
		card.BackgroundColor3 = if isDone then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		card.BorderSizePixel = 0
		card.Parent = scroll
		addCorner(card, 14)
		addStroke(card, if isDone then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.8)

		local iconBox = Instance.new("Frame")
		iconBox.Size = UDim2.fromOffset(54, 54)
		iconBox.Position = UDim2.fromOffset(14, 15)
		iconBox.BackgroundColor3 = if isDone then UITheme.Wood else Color3.fromRGB(150, 154, 143)
		iconBox.BorderSizePixel = 0
		iconBox.Parent = card
		addCorner(iconBox, 27)

		UITheme.Icon(iconBox, if isDone then "lencana" else "gembok", 28, UITheme.Card)

		local titleL = Instance.new("TextLabel")
		titleL.Size = UDim2.new(1, -196, 0, 22)
		titleL.Position = UDim2.fromOffset(80, 10)
		titleL.BackgroundTransparency = 1
		titleL.Font = Enum.Font.BuilderSansBold
		titleL.TextSize = 16
		titleL.TextXAlignment = Enum.TextXAlignment.Left
		titleL.TextColor3 = Color3.fromRGB(40, 47, 40)
		titleL.Text = ach.Title
		titleL.Parent = card

		local statusBadge = Instance.new("TextLabel")
		statusBadge.Size = UDim2.fromOffset(102, 22)
		statusBadge.Position = UDim2.new(1, -114, 0, 10)
		statusBadge.BackgroundColor3 = if isDone then Color3.fromRGB(78, 116, 72) else Color3.fromRGB(128, 98, 64)
		statusBadge.Font = Enum.Font.BuilderSansBold
		statusBadge.TextSize = 12
		statusBadge.TextColor3 = Color3.fromRGB(249, 249, 244)
		statusBadge.Text = if isDone then "Terbuka" else string.format("%d / %d", clamped, ach.Target)
		statusBadge.Parent = card
		addCorner(statusBadge, 11)

		local descL = Instance.new("TextLabel")
		descL.Size = UDim2.new(1, -92, 0, 20)
		descL.Position = UDim2.fromOffset(80, 33)
		descL.BackgroundTransparency = 1
		descL.Font = Enum.Font.BuilderSans
		descL.TextSize = 15
		descL.TextTruncate = Enum.TextTruncate.AtEnd
		descL.TextXAlignment = Enum.TextXAlignment.Left
		descL.TextColor3 = Color3.fromRGB(40, 47, 40)
		descL.Text = ach.Description .. string.format(" (+%d Koin, +%d XP)", ach.RewardMoney, ach.RewardXP)
		descL.Parent = card

		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, -96, 0, 10)
		track.Position = UDim2.fromOffset(80, 62)
		track.BackgroundColor3 = Color3.fromRGB(226, 228, 216)
		track.BorderSizePixel = 0
		track.Parent = card
		addCorner(track, 5)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(math.max(0.03, ratio), 1)
		fill.BackgroundColor3 = if isDone then Color3.fromRGB(78, 116, 72) else Color3.fromRGB(128, 98, 64)
		fill.BorderSizePixel = 0
		fill.Parent = track
		addCorner(fill, 5)
	end
end

function UIController.OpenDemoPanel()
	local allowed = RunService:IsStudio() or (localPlayer:GetAttribute("CanUseDemoPanel") == true)
	if not allowed then
		return
	end
	local scroll = createModalWindow(
		"Mode Demo Presentasi PKM",
		"Khusus Akun Owner & Roblox Studio, Tersembunyi otomatis bagi pemain publik!"
	)

	local function fireDemo(payload: { [string]: any })
		AudioController.PlaySFX("Click")
		if remotesFolder then
			local rem = remotesFolder:FindFirstChild("DemoAction")
			if rem and rem:IsA("RemoteEvent") then
				rem:FireServer(payload)
			end
		end
	end

	local function addSection(order: number, heading: string, buttons: { { Label: string, Color: Color3, Payload: { [string]: any }, CloseAfter: boolean? } })
		local sec = Instance.new("Frame")
		sec.LayoutOrder = order
		sec.Size = UDim2.new(1, -8, 0, 0)
		sec.AutomaticSize = Enum.AutomaticSize.Y
		sec.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		sec.BorderSizePixel = 0
		sec.Parent = scroll
		addCorner(sec, 14)
		addStroke(sec, Color3.fromRGB(207, 210, 196), 1.5)
		addPadding(sec, 10)

		local secLayout = Instance.new("UIListLayout")
		secLayout.Padding = UDim.new(0, 8)
		secLayout.SortOrder = Enum.SortOrder.LayoutOrder
		secLayout.Parent = sec

		local hLbl = Instance.new("TextLabel")
		hLbl.LayoutOrder = 1
		hLbl.Size = UDim2.new(1, 0, 0, 22)
		hLbl.BackgroundTransparency = 1
		hLbl.Font = Enum.Font.BuilderSansBold
		hLbl.TextSize = 16
		hLbl.TextXAlignment = Enum.TextXAlignment.Left
		hLbl.TextColor3 = Color3.fromRGB(62, 94, 58)
		hLbl.Text = heading
		hLbl.Parent = sec

		local gridHost = Instance.new("Frame")
		gridHost.LayoutOrder = 2
		gridHost.Size = UDim2.new(1, 0, 0, 0)
		gridHost.AutomaticSize = Enum.AutomaticSize.Y
		gridHost.BackgroundTransparency = 1
		gridHost.Parent = sec

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(186, 36)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridHost

		for idx, item in ipairs(buttons) do
			local b = Instance.new("TextButton")
			b.LayoutOrder = idx
			b.BackgroundColor3 = item.Color
			b.Font = Enum.Font.BuilderSansBold
			b.TextSize = 14
			b.TextColor3 = Color3.fromRGB(249, 249, 244)
			b.TextWrapped = true
			b.Text = item.Label
			b.Parent = gridHost
			addCorner(b, 10)
			attachInteractiveFeel(b, nil, 1.04)
			b.MouseButton1Click:Connect(function()
				fireDemo(item.Payload)
				if item.CloseAfter then
					closeModal()
				end
			end)
		end
	end

	addSection(1, "Cuaca & Siklus Waktu Real-Time", {
		{ Label = "Cuaca Cerah", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetWeather", WeatherId = "Cerah" } },
		{ Label = "Cuaca Berangin", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetWeather", WeatherId = "Berangin" } },
		{ Label = "Cuaca Hujan + SFX", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetWeather", WeatherId = "Hujan" } },
		{ Label = "Pagi Cerah (08:30)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetTime", Hour = 8.5, Label = "Pagi Cerah" } },
		{ Label = "Siang Terang (13:00)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetTime", Hour = 13.0, Label = "Siang Terang" } },
		{ Label = "Senja (16:50)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetTime", Hour = 16.85, Label = "Senja Golden Hour" } },
		{ Label = "Malam Kunang (20:30)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetTime", Hour = 20.5, Label = "Malam Bintang & Kunang" } },
	})

	addSection(2, "Aksi Kebun & Progres Presentasi Instan", {
		{ Label = "Matangkan Tanaman", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "RipenAll" } },
		{ Label = "Simulasi Penyakit", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TriggerDisease" } },
		{ Label = "Tenaga Penuh (100)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "RefillEnergy" } },
		{ Label = "+500 Koin Demo", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "AddMoney" } },
		{ Label = "Naik Level 5 (Pesanan)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "SetLevel5" } },
		{ Label = "Pasang Sarung Tangan", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "GiveGloves" } },
		{ Label = "Buka Semua Lahan", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "UnlockAllAreas" } },
		{ Label = "Festival & Kembang Api", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "ToggleFestival" } },
	})

	addSection(3, "Lompat Lokasi Presentasi (Khusus Owner)", {
		{ Label = "Kebun Riset Fakultas", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "Riset" }, CloseAfter = true },
		{ Label = "TANIRO (Hutan Kabut)", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "TANIRO" }, CloseAfter = true },
		{ Label = "Gubuk Tua Hutan", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "Gubuk" }, CloseAfter = true },
		{ Label = "Alun-alun Desa", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "AlunAlun" }, CloseAfter = true },
		{ Label = "Ladang Kebun Utama", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "Kebun" }, CloseAfter = true },
		{ Label = "Dermaga Pancing", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "Dermaga" }, CloseAfter = true },
		{ Label = "Kandang Ternak", Color = Color3.fromRGB(92, 106, 94), Payload = { Action = "TeleportSpot", Spot = "Kandang" }, CloseAfter = true },
	})
end

function UIController.Init(remotes: Folder)
	remotesFolder = remotes
	PanelKit.Init({
		BeginModal = beginModal,
		CloseButton = addCloseButton,
		Close = closeModal,
		Corner = addCorner,
		Stroke = addStroke,
		Feel = attachInteractiveFeel,
		Click = function()
			AudioController.PlaySFX("Click")
		end,
		Fire = function(name: string, ...: any)
			local remote = remotes:FindFirstChild(name)
			if remote and remote:IsA("RemoteEvent") then
				remote:FireServer(...)
			end
		end,
	})
	InventoryPanel.Init({
		BeginModal = beginModal,
		CloseButton = addCloseButton,
		Close = closeModal,
		Corner = addCorner,
		Stroke = addStroke,
		Feel = attachInteractiveFeel,
		Fire = function(name: string, ...: any)
			local remote = remotes:FindFirstChild(name)
			if remote and remote:IsA("RemoteEvent") then
				remote:FireServer(...)
			end
		end,
		Toast = function(info: any)
			UIController.ShowToast(info)
		end,
		UseSeed = function(cropId: string)
			selectedSeedId = cropId
			selectedToolIndex = 3
			refreshHotbarVisuals()
			syncLoadoutToServer()
			UIController.ShowToast({ Title = "Bibit " .. cropId .. " Dipilih", Message = "Dekati petak tanah yang sudah dicangkul lalu tekan E untuk menanam.", Kind = "Success" })
		end,
		ActiveSeed = function(): string
			return selectedSeedId
		end,
	})
	task.spawn(function()
		-- Ikon tas dilukis setelah dunia siap, supaya jendela pertama kali terbuka tanpa jeda
		while localPlayer:GetAttribute("ModelReady") ~= true do
			task.wait(1)
		end
		task.wait(4)
		ItemIcons.Preload()
	end)
	local toggleMinimapFn: (() -> ())? = nil
	local syncMinimapVisFn: (() -> ())? = nil

	-- Matikan Backpack bawaan Roblox agar tombol 1-5 hanya dipakai hotbar alat tani kita
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)

	local old = playerGui:FindFirstChild("DesaHarmoniHUD")
	if old then
		old:Destroy()
	end

	mainGui = Instance.new("ScreenGui")
	mainGui.Name = "DesaHarmoniHUD"
	mainGui.ResetOnSpawn = false
	mainGui.Parent = playerGui

	-- Skala HUD Ramah HP & Anak-Anak: JANGAN PERNAH mengecilkan tombol terlalu kecil (batas minimum 0.80x!)
	local responsiveScales: { UIScale } = {}
	local function getResponsiveHudScale(): number
		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		if vp.X >= 1020 and vp.Y >= 560 then
			return 1.0
		end
		if vp.X < 640 then
			return math.clamp(vp.X / 660, 0.5, 0.8) -- layar tegak: kartu kiri & kanan tetap tidak bertumpuk
		end
		return math.clamp(math.min(vp.X / 920, vp.Y / 500), 0.80, 1.0)
	end
	local function attachResponsiveScale(obj: GuiObject)
		local sc = Instance.new("UIScale")
		sc.Name = "ResponsiveHUDScale"
		sc.Scale = getResponsiveHudScale()
		sc.Parent = obj
		table.insert(responsiveScales, sc)
	end
	local function refreshAllResponsiveScales()
		local s = getResponsiveHudScale()
		for _, sc in ipairs(responsiveScales) do
			if sc.Parent then
				sc.Scale = s
			end
		end
	end
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshAllResponsiveScales)
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local cam = Workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshAllResponsiveScales)
			refreshAllResponsiveScales()
		end
	end)

	local function addGlassStroke(parent: Instance, col: Color3?, trans: number?, thick: number?)
		local s = Instance.new("UIStroke")
		s.Color = col or Color3.fromRGB(194, 180, 142)
		s.Transparency = 0.78
		s.Thickness = 1
		s.Parent = parent
		return s
	end

	-- Daftar seluruh panel HUD yang bisa disembunyikan 1 klik (Mode Layar Bersih & Mode Foto!)
	local hideablePanels: { GuiObject } = {}
	local isHudHidden = false
	local isPhotoMode = false
	local openPhotoModeFn: (() -> ())? = nil
	local closePhotoModeFn: (() -> ())? = nil

	-- === LAYAR UTAMA (kiri, kanan, dan bar alat): digambar HudPanel ===
	local function canDemo(): boolean
		return RunService:IsStudio() or localPlayer:GetAttribute("CanUseDemoPanel") == true
	end
	local function fire(name: string, ...: any)
		PanelKit.Hooks().Fire(name, ...)
	end
	local function setSprintState(enabled: boolean)
		isSprinting = enabled
		HudPanel.SetSprint(enabled)
		fire("ToggleSprint", enabled)
	end
	local toggleCleanFn: (() -> ())? = nil

	local function showMap()
		if toggleMinimapFn then
			toggleMinimapFn()
		end
	end
	local menuActions: { [string]: () -> () } = {
		Tas = function()
			UIController.OpenInventory()
		end,
		Peta = function()
			closeModal()
			showMap()
		end,
		Cerita = function()
			UIController.OpenStories()
		end,
		Pesanan = function()
			UIController.OpenDailyOrders()
		end,
		Sepeda = function()
			closeModal()
			fire("SummonMotor")
		end,
		Gubuk = function()
			closeModal()
			fire("TeleportHome")
		end,
		Jurnal = function()
			UIController.OpenAgronomyJournal()
		end,
		Kitab = function()
			UIController.OpenEducationBook()
		end,
		Resep = function()
			UIController.OpenKitchen(false)
		end,
		Koleksi = function()
			UIController.OpenCollectionIndex("Ikan")
		end,
		Lencana = function()
			UIController.OpenAchievements()
		end,
		Sertifikat = function()
			UIController.OpenPKMCertificate()
		end,
		Panah = function()
			closeModal()
			local nowOn = WaypointController.ToggleGPS()
			UIController.ShowToast({
				Title = if nowOn then "Panah Arah Aktif" else "Panah Arah Mati",
				Message = if nowOn then "Ikuti panah di atas untuk menemukan tujuanmu." else "Panah arah disembunyikan.",
				Kind = "Info",
			})
		end,
		Foto = function()
			closeModal()
			if openPhotoModeFn then
				openPhotoModeFn()
			end
		end,
		Pengaturan = function()
			UIController.OpenSettings()
		end,
	}
	openMainMenuFn = function()
		MenuPanel.Open(function(key)
			local action = menuActions[key]
			if action then
				action()
			end
		end)
	end

	local function pickTool(index: number)
		selectedToolIndex = if selectedToolIndex == index then 0 else index
		refreshHotbarVisuals()
		syncLoadoutToServer()
		if selectedToolIndex == 3 then
			UIController.OpenInventory("Bibit")
		end
	end
	HudPanel.Build(mainGui, attachResponsiveScale, {
		Menu = function()
			if openMainMenuFn then
				openMainMenuFn()
			end
		end,
		Map = showMap,
		Story = function()
			UIController.OpenStories()
		end,
		Sprint = function()
			setSprintState(not isSprinting)
		end,
		Photo = function()
			if openPhotoModeFn then
				openPhotoModeFn()
			end
		end,
		Clean = function()
			if toggleCleanFn then
				toggleCleanFn()
			end
		end,
		Demo = function()
			UIController.OpenDemoPanel()
		end,
		Bag = function()
			UIController.OpenInventory()
		end,
		Food = function()
			UIController.OpenInventory("Bekal")
		end,
		Tool = pickTool,
		Release = function()
			selectedToolIndex = 0
			refreshHotbarVisuals()
			syncLoadoutToServer()
		end,
	}, canDemo())

	local lastZoneText = ""
	local zoneAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		zoneAccum += dt
		if zoneAccum < 0.35 then
			return
		end
		zoneAccum = 0
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local pos = hrp.Position
			local nextZone: string
			if pos.Z > 2036 then
				nextZone = "Kebun Riset"
			elseif pos.Z > 1735 then
				nextZone = "Jalan Pulang"
			elseif pos.Z >= 605 and pos.Z <= 675 and pos.X >= 25 and pos.X <= 115 then
				nextZone = "Gubuk Tua"
			elseif pos.Z > 515 then
				nextZone = "Hutan Belantara"
			elseif pos.Z > 200 or (pos.Z > 120 and pos.X < 60) then
				nextZone = "Jalur Hutan"
			elseif pos.Z >= 12 and pos.Z <= 115 and pos.X >= -118 and pos.X <= 92 then
				nextZone = "Ladang Desa"
			elseif (pos.X - VillageLayout.Lab.X) ^ 2 + (pos.Z - VillageLayout.Lab.Z) ^ 2 < 45 ^ 2 then
				nextZone = "Laboratorium"
			elseif (pos.X - VillageLayout.Plaza.X) ^ 2 + (pos.Z - VillageLayout.Plaza.Z) ^ 2 < 52 ^ 2 then
				nextZone = "Alun-alun"
			elseif pos.X > 215 then
				nextZone = "Rimba Timur"
			elseif pos.X < VillageLayout.WestRiverX(pos.Z) + 20 then
				nextZone = "Kali Barat"
			elseif pos.Z < -235 then
				nextZone = "Bukit Kincir"
			else
				nextZone = "Permukiman"
			end
			if nextZone ~= lastZoneText then
				lastZoneText = nextZone
				HudPanel.SetZone(nextZone)
			end
		end
	end)

	-- === 5B. MODE FOTO & KARTU POS DESA ([P] atau Tombol 📷 Foto!) ===
	local photoFrameGui = Instance.new("Frame")
	photoFrameGui.Name = "PostcardFrameOverlay"
	photoFrameGui.Size = UDim2.fromScale(1, 1)
	photoFrameGui.BackgroundTransparency = 1
	photoFrameGui.Visible = false
	photoFrameGui.ZIndex = 12
	photoFrameGui.Parent = mainGui

	-- Bingkai Kartu Pos hangat di keempat tepi layar
	local borderCol = Color3.fromRGB(252, 246, 232)
	local function makeBorderStrip(pos: UDim2, size: UDim2)
		local strip = Instance.new("Frame")
		strip.Position = pos
		strip.Size = size
		strip.BackgroundColor3 = borderCol
		strip.BorderSizePixel = 0
		strip.ZIndex = 12
		strip.Parent = photoFrameGui
	end
	makeBorderStrip(UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 18))
	makeBorderStrip(UDim2.new(0, 0, 1, -46), UDim2.new(1, 0, 0, 46))
	makeBorderStrip(UDim2.fromScale(0, 0), UDim2.new(0, 18, 1, 0))
	makeBorderStrip(UDim2.new(1, -18, 0, 0), UDim2.new(0, 18, 1, 0))

	local stampLbl = Instance.new("TextLabel")
	stampLbl.Size = UDim2.new(1, -48, 0, 34)
	stampLbl.Position = UDim2.new(0, 24, 1, -40)
	stampLbl.BackgroundTransparency = 1
	stampLbl.Font = Enum.Font.BuilderSansBold
	stampLbl.TextSize = 22
	stampLbl.TextColor3 = Color3.fromRGB(182, 190, 176)
	stampLbl.Text = "Broke To Harvest, Desa Harmoni"
	stampLbl.ZIndex = 13
	stampLbl.Parent = photoFrameGui

	local photoControlsBar = Instance.new("Frame")
	photoControlsBar.Name = "PhotoModeBar"
	photoControlsBar.Size = UDim2.fromOffset(476, 52)
	photoControlsBar.AnchorPoint = Vector2.new(0.5, 1)
	photoControlsBar.Position = UDim2.new(0.5, 0, 1, -56)
	photoControlsBar.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	photoControlsBar.BackgroundTransparency = 0.14
	photoControlsBar.Visible = false
	photoControlsBar.BorderSizePixel = 0
	photoControlsBar.ZIndex = 18
	photoControlsBar.Parent = mainGui
	attachResponsiveScale(photoControlsBar)
	addCorner(photoControlsBar, 16)
	addGlassStroke(photoControlsBar, Color3.fromRGB(190, 196, 178), 0.48, 1.2)

	local pcLayout = Instance.new("UIListLayout")
	pcLayout.FillDirection = Enum.FillDirection.Horizontal
	pcLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pcLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pcLayout.Padding = UDim.new(0, 6)
	pcLayout.Parent = photoControlsBar

	local photoFov = 70
	local postcardEnabled = true

	local function makePhotoBtn(width: number, bgCol: Color3, txt: string, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(width, 36)
		b.BackgroundColor3 = bgCol
		b.Font = Enum.Font.BuilderSansBold
		b.TextSize = 13
		b.TextColor3 = Color3.fromRGB(238, 240, 231)
		b.Text = txt
		b.ZIndex = 19
		b.Parent = photoControlsBar
		addCorner(b, 10)
		attachInteractiveFeel(b, nil, 1.04)
		b.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			onClick()
		end)
		return b
	end

	local function applyPhotoFov(target: number)
		photoFov = math.clamp(target, 36, 84)
		local cam = Workspace.CurrentCamera
		if cam then
			TweenService:Create(cam, TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				FieldOfView = photoFov,
			}):Play()
		end
	end

	makePhotoBtn(78, Color3.fromRGB(54, 96, 118), "Zoom", function()
		applyPhotoFov(photoFov + 10)
	end)
	makePhotoBtn(78, Color3.fromRGB(54, 96, 118), "Zoom", function()
		applyPhotoFov(photoFov - 10)
	end)

	local frameToggleBtn: TextButton
	frameToggleBtn = makePhotoBtn(108, Color3.fromRGB(58, 108, 78), "Bingkai: ON", function()
		postcardEnabled = not postcardEnabled
		photoFrameGui.Visible = postcardEnabled
		frameToggleBtn.Text = if postcardEnabled then "Bingkai: ON" else "Bingkai: OFF"
		frameToggleBtn.BackgroundColor3 = if postcardEnabled then Color3.fromRGB(96, 140, 86) else Color3.fromRGB(96, 140, 86)
	end)

	makePhotoBtn(96, Color3.fromRGB(162, 122, 54), "Bersih 4d", function()
		photoControlsBar.Visible = false
		task.delay(4.0, function()
			if isPhotoMode and photoControlsBar.Parent then
				photoControlsBar.Visible = true
			end
		end)
	end)

	makePhotoBtn(82, Color3.fromRGB(158, 62, 56), "X Keluar", function()
		if closePhotoModeFn then
			closePhotoModeFn()
		end
	end)

	local function syncHudVisibility()
		local hideAll = isHudHidden or isPhotoMode
		playerGui:SetAttribute("HideAllHUD", hideAll)
		for _, panel in ipairs(hideablePanels) do
			panel.Visible = not hideAll
		end
		vespaCard.Visible = (not hideAll) and isRidingVespa
		HudPanel.SetVisible(not hideAll, not isPhotoMode, canDemo())
		if syncMinimapVisFn then
			syncMinimapVisFn()
		end
	end
	localPlayer:GetAttributeChangedSignal("CanUseDemoPanel"):Connect(syncHudVisibility)

	openPhotoModeFn = function()
		if isPhotoMode then
			return
		end
		closeModal()
		isPhotoMode = true
		photoFrameGui.Visible = postcardEnabled
		photoControlsBar.Visible = true
		syncHudVisibility()
		UIController.ShowToast({
			Title = "Mode Foto Aktif!",
			Message = "Atur zoom & bingkai, lalu ketuk ' Bersih 4d' untuk ambil screenshot tanpa tombol!",
			Kind = "Info",
		})
	end

	closePhotoModeFn = function()
		if not isPhotoMode then
			return
		end
		isPhotoMode = false
		photoFrameGui.Visible = false
		photoControlsBar.Visible = false
		applyPhotoFov(70)
		syncHudVisibility()
	end

	local function toggleCleanScreenMode()
		if isPhotoMode then
			if closePhotoModeFn then
				closePhotoModeFn()
			end
			return
		end
		isHudHidden = not isHudHidden
		syncHudVisibility()
	end

	toggleCleanFn = toggleCleanScreenMode

	-- Tombol keyboard: Shift lari, V Layar Bersih, P Mode Foto, M Peta Desa, N Menu, J Jurnal, F8 Demo Owner, 1-5 alat tani, Q/0 lepas alat, H bel sepeda
	UserInputService.InputBegan:Connect(function(input, processed)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		-- Tangani Shift SEBELUM cek `processed` agar tidak pernah terblokir input bawaan Roblox!
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			setSprintState(true)
			return
		end
		-- Jendela apa pun bisa ditutup dari keyboard atau gamepad
		if modalContainer.Visible and MODAL_CLOSE_KEYS[input.KeyCode] then
			closeModal()
			return
		end
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.V then
			toggleCleanScreenMode()
			return
		end
		if input.KeyCode == Enum.KeyCode.P then
			if isPhotoMode then
				if closePhotoModeFn then closePhotoModeFn() end
			else
				if openPhotoModeFn then openPhotoModeFn() end
			end
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and isPhotoMode then
			if closePhotoModeFn then closePhotoModeFn() end
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			if toggleMinimapFn then
				toggleMinimapFn()
			end
			return
		end
		if input.KeyCode == Enum.KeyCode.N then
			if openMainMenuFn then
				openMainMenuFn()
			end
			return
		end
		if input.KeyCode == Enum.KeyCode.J then
			UIController.OpenAgronomyJournal()
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			UIController.OpenInventory()
			return
		end
		if input.KeyCode == Enum.KeyCode.F8 then
			UIController.OpenDemoPanel()
			return
		end
		if input.KeyCode == Enum.KeyCode.H then
			honkVespa()
			return
		end
		if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.Zero then
			selectedToolIndex = 0
			refreshHotbarVisuals()
			syncLoadoutToServer()
			return
		end
		local keyMap = {
			[Enum.KeyCode.One] = 1,
			[Enum.KeyCode.Two] = 2,
			[Enum.KeyCode.Three] = 3,
			[Enum.KeyCode.Four] = 4,
			[Enum.KeyCode.Five] = 5,
		}
		local idx = keyMap[input.KeyCode]
		if idx then
			selectedToolIndex = if selectedToolIndex == idx then 0 else idx
			refreshHotbarVisuals()
			syncLoadoutToServer()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			setSprintState(false)
		end
	end)

	-- === 6. Container Toast Notifikasi (Atas Tengah, di bawah Kompas GPS) ===
	toastContainer = Instance.new("Frame")
	toastContainer.Size = UDim2.fromOffset(400, 230)
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.Position = UDim2.new(0.5, 0, 0, 54)
	toastContainer.BackgroundTransparency = 1
	toastContainer.Parent = mainGui
	attachResponsiveScale(toastContainer)

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Parent = toastContainer

	-- === 7. Container Modal ===
	modalContainer = Instance.new("Frame")
	modalContainer.Size = UDim2.fromScale(1, 1)
	modalContainer.BackgroundTransparency = 1
	modalContainer.Visible = false
	modalContainer.ZIndex = 20
	modalContainer.Parent = mainGui

	-- Selama jendela terbuka, tombol E/R di dunia dimatikan supaya jendelanya tidak terbuka ulang
	modalContainer:GetPropertyChangedSignal("Visible"):Connect(function()
		if modalContainer.Visible then
			ProximityPromptService.Enabled = false
		else
			task.delay(0.25, function()
				if not modalContainer.Visible then
					ProximityPromptService.Enabled = true
				end
			end)
		end
	end)

	-- === 8. TENGAH ATAS: Speedometer Sepeda Desa Matte + Bel ===
	vespaCard = Instance.new("Frame")
	vespaCard.Size = UDim2.fromOffset(224, 90)
	vespaCard.AnchorPoint = Vector2.new(0.5, 0)
	vespaCard.Position = UDim2.new(0.5, 0, 0, 10)
	vespaCard.BackgroundColor3 = UITheme.Card
	vespaCard.BackgroundTransparency = 0.04
	vespaCard.BorderSizePixel = 0
	vespaCard.Visible = false
	vespaCard.Parent = mainGui
	attachResponsiveScale(vespaCard)
	addCorner(vespaCard, 14)
	addStroke(vespaCard, Color3.fromRGB(196, 200, 184), 1)

	vespaSpeedLbl = Instance.new("TextLabel")
	vespaSpeedLbl.Size = UDim2.new(1, -16, 0, 24)
	vespaSpeedLbl.Position = UDim2.fromOffset(8, 7)
	vespaSpeedLbl.BackgroundTransparency = 1
	vespaSpeedLbl.Font = Enum.Font.BuilderSansBold
	vespaSpeedLbl.TextSize = 18
	vespaSpeedLbl.TextColor3 = UITheme.Ink
	vespaSpeedLbl.Text = "0 km/jam"
	vespaSpeedLbl.Parent = vespaCard

	local vespaHint = Instance.new("TextLabel")
	vespaHint.Size = UDim2.new(1, -16, 0, 16)
	vespaHint.Position = UDim2.fromOffset(8, 32)
	vespaHint.BackgroundTransparency = 1
	vespaHint.Font = Enum.Font.BuilderSans
	vespaHint.TextSize = 13
	vespaHint.TextColor3 = UITheme.Muted
	vespaHint.Text = "Maju/Belok biasa • Lompat untuk turun"
	vespaHint.Parent = vespaCard

	local honkBtn = Instance.new("TextButton")
	honkBtn.Size = UDim2.new(1, -20, 0, 30)
	honkBtn.Position = UDim2.fromOffset(10, 52)
	honkBtn.BackgroundColor3 = UITheme.Green
	honkBtn.Font = Enum.Font.BuilderSansBold
	honkBtn.TextSize = 13
	honkBtn.TextColor3 = UITheme.Card
	honkBtn.Text = "Bunyikan Bel [H]"
	honkBtn.Parent = vespaCard
	addCorner(honkBtn, 10)
	honkBtn.MouseButton1Click:Connect(honkVespa)

	-- === 9. KANAN: RADAR MINIMAP 3D LIVE GAYA GTA SAN ANDREAS (Visualisasi Map Asli + Putar Kamera + Kompas N/U + Blip Misi!) ===
	local minimapVisible = false
	local radarRotateMode = true -- Default ON: berputar live mengikuti arah kamera seperti GTA SA!
	local radarWideZoom = false -- false = Dekat (radius jalan & bangunan jelas), true = Luas (lembah)
	local radarWorldBuilt = false

	local minimapCard = Instance.new("Frame")
	minimapCard.Name = "MinimapCard"
	minimapCard.Size = UDim2.fromOffset(HudPanel.RightWidth, 276)
	minimapCard.AnchorPoint = Vector2.new(1, 0)
	minimapCard.Position = UDim2.new(1, -12, 0, HudPanel.RightBottom + 4)
	minimapCard.BackgroundColor3 = UITheme.Card
	minimapCard.BackgroundTransparency = 0.04
	minimapCard.BorderSizePixel = 0
	minimapCard.Visible = false
	minimapCard.Parent = mainGui
	attachResponsiveScale(minimapCard)
	addCorner(minimapCard, 16)
	addStroke(minimapCard, Color3.fromRGB(196, 200, 184), 1)

	local mapHeader = Instance.new("TextLabel")
	mapHeader.Size = UDim2.new(1, -126, 0, 24)
	mapHeader.Position = UDim2.fromOffset(10, 5)
	mapHeader.BackgroundTransparency = 1
	mapHeader.Font = Enum.Font.BuilderSansBold
	mapHeader.TextSize = 13
	mapHeader.TextXAlignment = Enum.TextXAlignment.Left
	mapHeader.TextColor3 = UITheme.Ink
	mapHeader.Text = "Peta Desa"
	mapHeader.Parent = minimapCard

	local rotBtn = Instance.new("TextButton")
	rotBtn.Size = UDim2.fromOffset(48, 20)
	rotBtn.Position = UDim2.new(1, -122, 0, 7)
	rotBtn.BackgroundColor3 = UITheme.Green
	rotBtn.Font = Enum.Font.BuilderSansBold
	rotBtn.TextSize = 12
	rotBtn.TextColor3 = UITheme.Card
	rotBtn.Text = "Putar"
	rotBtn.Parent = minimapCard
	addCorner(rotBtn, 7)

	local zoomBtn = Instance.new("TextButton")
	zoomBtn.Size = UDim2.fromOffset(42, 20)
	zoomBtn.Position = UDim2.new(1, -70, 0, 7)
	zoomBtn.BackgroundColor3 = UITheme.Wood
	zoomBtn.Font = Enum.Font.BuilderSansBold
	zoomBtn.TextSize = 12
	zoomBtn.TextColor3 = UITheme.Card
	zoomBtn.Text = "1x"
	zoomBtn.Parent = minimapCard
	addCorner(zoomBtn, 7)

	local closeMapBtn = Instance.new("TextButton")
	closeMapBtn.Size = UDim2.fromOffset(22, 22)
	closeMapBtn.Position = UDim2.new(1, -26, 0, 6)
	closeMapBtn.BackgroundColor3 = UITheme.Danger
	closeMapBtn.Font = Enum.Font.BuilderSansBold
	closeMapBtn.TextSize = 14
	closeMapBtn.TextColor3 = UITheme.Card
	closeMapBtn.Text = "X"
	closeMapBtn.Parent = minimapCard
	addCorner(closeMapBtn, 11)

	-- Bingkai Radar Bulat Khas GTA San Andreas (tebal gelap + cincin luar)
	local radarHost = Instance.new("Frame")
	radarHost.Size = UDim2.fromOffset(204, 204)
	radarHost.Position = UDim2.new(0.5, -102, 0, 34)
	radarHost.BackgroundColor3 = UITheme.Card
	radarHost.BorderSizePixel = 0
	radarHost.Parent = minimapCard
	local radarHostCorner = Instance.new("UICorner")
	radarHostCorner.CornerRadius = UDim.new(0.5, 0)
	radarHostCorner.Parent = radarHost
	addStroke(radarHost, Color3.fromRGB(190, 196, 178), 2.8)

	-- ViewportFrame 3D Live Top-Down (memvisualisasikan MAP ASLI: jalan berliku, sungai, atap rumah, jembatan, pohon, ladang!)
	local radarViewport = Instance.new("ViewportFrame")
	radarViewport.Size = UDim2.new(1, -10, 1, -10)
	radarViewport.Position = UDim2.fromOffset(5, 5)
	radarViewport.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	radarViewport.BorderSizePixel = 0
	radarViewport.ClipsDescendants = true
	radarViewport.Ambient = Color3.fromRGB(218, 226, 210)
	radarViewport.LightColor = Color3.fromRGB(255, 248, 232)
	radarViewport.LightDirection = Vector3.new(-0.35, -1, -0.25)
	radarViewport.ZIndex = 2
	radarViewport.Parent = radarHost
	local vpCorner = Instance.new("UICorner")
	vpCorner.CornerRadius = UDim.new(0.5, 0)
	vpCorner.Parent = radarViewport

	local radarWorldModel = Instance.new("WorldModel")
	radarWorldModel.Parent = radarViewport

	local radarCamera = Instance.new("Camera")
	radarCamera.FieldOfView = 44
	radarCamera.Parent = radarViewport
	radarViewport.CurrentCamera = radarCamera

	-- Lapisan Overlay Radar (tidak terpotong klip agar ikon 'U' Utara & Bintang Misi ★ bisa meluncur di cincin luar seperti GTA SA!)
	local radarOverlay = Instance.new("Frame")
	radarOverlay.Size = UDim2.fromScale(1, 1)
	radarOverlay.BackgroundTransparency = 1
	radarOverlay.ZIndex = 5
	radarOverlay.Parent = radarHost

	-- Garis silang tipis estetika radar di dalam lingkaran
	local crossH = Instance.new("Frame")
	crossH.Size = UDim2.new(0.9, 0, 0, 1)
	crossH.Position = UDim2.fromScale(0.05, 0.5)
	crossH.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	crossH.BackgroundTransparency = 0.86
	crossH.BorderSizePixel = 0
	crossH.ZIndex = 4
	crossH.Parent = radarOverlay

	local crossV = Instance.new("Frame")
	crossV.Size = UDim2.new(0, 1, 0.9, 0)
	crossV.Position = UDim2.fromScale(0.5, 0.05)
	crossV.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	crossV.BackgroundTransparency = 0.86
	crossV.BorderSizePixel = 0
	crossV.ZIndex = 4
	crossV.Parent = radarOverlay

	-- Lencana 'U' (Utara / North) khas GTA San Andreas yang mengorbit tepi lingkaran radar!
	local northRimBadge = Instance.new("TextLabel")
	northRimBadge.Size = UDim2.fromOffset(20, 20)
	northRimBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	northRimBadge.Position = UDim2.fromScale(0.5, 0.03)
	northRimBadge.BackgroundColor3 = Color3.fromRGB(14, 18, 17)
	northRimBadge.Font = Enum.Font.BuilderSansBold
	northRimBadge.TextSize = 13
	northRimBadge.TextColor3 = Color3.fromRGB(246, 214, 118)
	northRimBadge.Text = "U"
	northRimBadge.ZIndex = 10
	northRimBadge.Parent = radarOverlay
	addCorner(northRimBadge, 10)
	addStroke(northRimBadge, Color3.fromRGB(238, 212, 134), 1.4)

	-- Panah Pemain Khas GTA SA tepat di tengah radar
	local playerBlip = Instance.new("TextLabel")
	playerBlip.Size = UDim2.fromOffset(18, 18)
	playerBlip.AnchorPoint = Vector2.new(0.5, 0.5)
	playerBlip.Position = UDim2.fromScale(0.5, 0.5)
	playerBlip.BackgroundTransparency = 1
	playerBlip.TextColor3 = Color3.fromRGB(252, 250, 240)
	playerBlip.TextStrokeColor3 = Color3.fromRGB(10, 14, 12)
	playerBlip.TextStrokeTransparency = 0
	playerBlip.Font = Enum.Font.BuilderSansBold
	playerBlip.TextSize = 18
	playerBlip.Text = "▲"
	playerBlip.ZIndex = 9
	playerBlip.Parent = radarOverlay

	-- Blip Target Misi Aktif (★) yang menempel di lingkar luar radar bila tujuan masih jauh (persis GTA SA!)
	local questBlip = Instance.new("TextLabel")
	questBlip.Size = UDim2.fromOffset(20, 20)
	questBlip.AnchorPoint = Vector2.new(0.5, 0.5)
	questBlip.Position = UDim2.fromScale(0.5, 0.08)
	questBlip.BackgroundColor3 = Color3.fromRGB(238, 184, 46)
	questBlip.Font = Enum.Font.BuilderSansBold
	questBlip.TextSize = 14
	questBlip.TextColor3 = Color3.fromRGB(28, 20, 4)
	questBlip.Text = ""
	questBlip.ZIndex = 9
	questBlip.Parent = radarOverlay
	addCorner(questBlip, 10)
	addStroke(questBlip, Color3.fromRGB(18, 24, 20), 1.6)

	local mapFooter = Instance.new("TextLabel")
	mapFooter.Size = UDim2.new(1, -18, 0, 22)
	mapFooter.Position = UDim2.new(0, 9, 1, -26)
	mapFooter.BackgroundTransparency = 1
	mapFooter.Font = Enum.Font.BuilderSansMedium
	mapFooter.TextSize = 12
	mapFooter.TextTruncate = Enum.TextTruncate.AtEnd
	mapFooter.TextXAlignment = Enum.TextXAlignment.Center
	mapFooter.TextColor3 = UITheme.Muted
	mapFooter.Text = "Kebun Riset"
	mapFooter.Parent = minimapCard

	-- Kurva jalan berliku identik dengan TerrainBuilder agar bentuk jalan & sungai di radar 100% akurat!
	local function radarSouthRoadX(z: number): number
		if z <= 118 or z >= 1005 then
			return 0
		end
		local envStart = math.clamp((z - 118) / 57, 0, 1)
		local envEnd = math.clamp((1005 - z) / 65, 0, 1)
		local env = envStart * envEnd
		return (math.sin((z - 118) * 0.0145) * 66 + math.sin((z - 118) * 0.032 + 0.8) * 24) * env
	end
	local function radarEastTrailZ(x: number): number
		if x <= 140 then
			return -10
		end
		local env = math.clamp((x - 140) / 45, 0, 1)
		return -10 + (math.sin((x - 140) * 0.022) * 58 + math.cos((x - 140) * 0.045) * 18) * env
	end
	local function radarWestTrailZ(x: number): number
		if x >= -168 then
			return -10
		end
		local dx = -168 - x
		local env = math.clamp(dx / 45, 0, 1)
		return -10 + (math.sin(dx * 0.021 + 0.6) * 62 + math.sin(dx * 0.042) * 16) * env
	end
	local function radarNorthTrailX(z: number): number
		if z >= -136 then
			return 0
		end
		local dz = -136 - z
		local env = math.clamp(dz / 45, 0, 1)
		return (math.sin(dz * 0.023) * 56 + math.cos(dz * 0.046) * 16) * env
	end

	-- Bangun lapisan Medan + Clone 3D Bangunan/Jembatan/Pohon Asli dari Workspace (sekali saja saat Radar pertama kali dibuka!)
	local function buildRadar3DWorld()
		if radarWorldBuilt then
			return
		end
		radarWorldBuilt = true

		local function addFlat(cf: CFrame, size: Vector3, col: Color3, shape: Enum.PartType?)
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = col
			p.Size = size
			p.CFrame = cf
			if shape then
				p.Shape = shape
			end
			p.Parent = radarWorldModel
		end

		local function addRoadSegment(p1: Vector3, p2: Vector3, width: number, yPos: number, col: Color3)
			local diff = p2 - p1
			local len = diff.Magnitude
			if len < 0.5 then
				return
			end
			local mid = (p1 + p2) * 0.5
			local cf = CFrame.lookAt(Vector3.new(mid.X, yPos, mid.Z), Vector3.new(p2.X, yPos, p2.Z))
			addFlat(cf, Vector3.new(width, 0.5, len + 2.2), col)
		end

		-- 1. Lantai Dasar Lembah & Hutan (Rumput lembut)
		addFlat(CFrame.new(0, -4.5, 450), Vector3.new(2600, 1, 3500), Color3.fromRGB(78, 124, 66))

		-- 2. Zona Hutan Belantara lebih rimbun di selatan & luar desa
		addFlat(CFrame.new(0, -4.1, 610), Vector3.new(900, 0.6, 860), Color3.fromRGB(62, 106, 56))
		addFlat(CFrame.new(0, -4.1, 1980), Vector3.new(540, 0.6, 540), Color3.fromRGB(84, 132, 72))

		-- 3. Punggungan Gunung Topografi (batu-lumut di sisi lembah & celah pegunungan)
		local ridgeSpots = {
			{ -185, 760, 190, 260 }, { 195, 760, 190, 260 },
			{ -255, 580, 170, 210 }, { 255, 580, 170, 210 },
			{ -380, -60, 190, 440 }, { 380, -60, 190, 440 },
			{ 0, -420, 760, 170 }, { -160, 1960, 160, 440 }, { 160, 1960, 160, 440 },
		}
		for _, r in ipairs(ridgeSpots) do
			addFlat(CFrame.new(r[1], -3.6, r[2]), Vector3.new(r[3], 1.2, r[4]), Color3.fromRGB(92, 102, 96))
		end

		-- 4. Sungai berkelok & tepi pasirnya
		local function riverStrip(from: number, to: number, step: number, at: (number) -> Vector3, half: (number) -> number)
			for t = from, to - step, step do
				local a, b = at(t), at(t + step)
				addRoadSegment(a, b, half(t) * 2 + 9, -3.1, Color3.fromRGB(186, 168, 128))
				addRoadSegment(a, b, half(t) * 2, -2.6, Color3.fromRGB(74, 122, 132))
			end
		end
		riverStrip(-330, 390, 20, function(z)
			return Vector3.new(VillageLayout.WestRiverX(z), 0, z)
		end, VillageLayout.WestRiverHalf)
		riverStrip(-620, 620, 31, function(x)
			return Vector3.new(x, 0, VillageLayout.SouthRiverZ(x))
		end, VillageLayout.SouthRiverHalf)

		-- 5. Gang desa & alun-alun menurut denah
		for _, lane in ipairs(VillageLayout.Lanes) do
			local path = VillageLayout.LanePath(lane.Name)
			for k = 1, #path - 1, 3 do
				addRoadSegment(path[k], path[math.min(#path, k + 3)], lane.Width, -2.1, Color3.fromRGB(176, 170, 156))
			end
		end
		addFlat(CFrame.new(VillageLayout.Plaza.X, -1.9, VillageLayout.Plaza.Z) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.6, VillageLayout.Plaza.Radius * 2, VillageLayout.Plaza.Radius * 2), Color3.fromRGB(194, 188, 174), Enum.PartType.Cylinder)

		-- Blok Kebun Utama, Ekspansi, & Kandang Ternak
		addFlat(CFrame.new(-48, -2.2, 56), Vector3.new(58, 0.5, 68), Color3.fromRGB(108, 158, 72))
		addFlat(CFrame.new(50, -2.2, 62), Vector3.new(66, 0.5, 90), Color3.fromRGB(98, 146, 68))
		addFlat(CFrame.new(-102, -2.2, 102), Vector3.new(44, 0.5, 36), Color3.fromRGB(154, 124, 84))

		-- 6. Jalan Hutan Berliku S-Curve Asli (Selatan, Timur, Barat, Utara)
		local prevS = Vector3.new(radarSouthRoadX(118), 0, 118)
		for z = 140, 1005, 22 do
			local cur = Vector3.new(radarSouthRoadX(z), 0, z)
			addRoadSegment(prevS, cur, 17, -2.1, Color3.fromRGB(156, 126, 88))
			prevS = cur
		end
		local prevE = Vector3.new(140, 0, radarEastTrailZ(140))
		for x = 165, 520, 25 do
			local cur = Vector3.new(x, 0, radarEastTrailZ(x))
			addRoadSegment(prevE, cur, 13, -2.1, Color3.fromRGB(148, 120, 84))
			prevE = cur
		end
		local prevW = Vector3.new(-168, 0, radarWestTrailZ(-168))
		for x = -195, -520, -25 do
			local cur = Vector3.new(x, 0, radarWestTrailZ(x))
			addRoadSegment(prevW, cur, 13, -2.1, Color3.fromRGB(148, 120, 84))
			prevW = cur
		end
		local prevN = Vector3.new(radarNorthTrailX(-136), 0, -136)
		for z = -160, -480, -24 do
			local cur = Vector3.new(radarNorthTrailX(z), 0, z)
			addRoadSegment(prevN, cur, 13, -2.1, Color3.fromRGB(148, 120, 84))
			prevN = cur
		end

		-- 7. Jalan Pulang & Area Kebun Riset Kampus (Z = 1745..2175)
		addFlat(CFrame.new(0, -2.1, 1960), Vector3.new(18, 0.5, 420), Color3.fromRGB(164, 138, 98))
		addFlat(CFrame.new(6, -2.2, 2164), Vector3.new(256, 0.5, 248), Color3.fromRGB(98, 148, 82))

		-- 8. CLONE 3D BANGUNAN, ATAP, JEMBATAN, PETAK KEBUN, & POHON NYATA DARI WORKSPACE!
		local clonedCount = 0
		local maxClones = 950
		local skipPatterns = { "Barrier", "Trigger", "Mist", "Fog", "Curtain", "Hitbox", "Invisible", "Waypoint", "Beacon", "Zone", "Spawn" }
		local function shouldSkipName(n: string): boolean
			for _, pat in ipairs(skipPatterns) do
				if string.find(n, pat, 1, true) then
					return true
				end
			end
			return false
		end

		for _, obj in ipairs(Workspace:GetDescendants()) do
			if clonedCount >= maxClones then
				break
			end
			if obj:IsA("BasePart") and obj.Transparency < 0.80 then
				local sz = obj.Size
				local pos = obj.Position
				if pos.Y >= -6 and pos.Y <= 78 and (sz.X >= 2.2 or sz.Z >= 2.2) then
					local parentModel = obj:FindFirstAncestorOfClass("Model")
					local isPlayerChar = if parentModel then (Players:GetPlayerFromCharacter(parentModel) ~= nil) else false
					if not isPlayerChar and not shouldSkipName(obj.Name) and (not parentModel or not shouldSkipName(parentModel.Name)) then
						local proxy = Instance.new("Part")
						proxy.Anchored = true
						proxy.CanCollide = false
						proxy.Material = Enum.Material.SmoothPlastic
						proxy.Color = obj.Color
						proxy.Transparency = obj.Transparency
						proxy.Size = Vector3.new(math.min(sz.X, 90), math.min(sz.Y, 36), math.min(sz.Z, 90))
						proxy.CFrame = obj.CFrame
						if obj:IsA("Part") then
							proxy.Shape = obj.Shape
						end
						proxy.Parent = radarWorldModel
						clonedCount += 1
					end
				end
			end
		end
	end

	-- Daftar Landmark & Target 10 Misi (persis WaypointController!)
	local radarLandmarks = {
		{ Label = "Alun-alun", Pos = Vector3.new(VillageLayout.Plaza.X, 0, VillageLayout.Plaza.Z), Col = Color3.fromRGB(96, 186, 224) },
		{ Label = "Kebun", Pos = Vector3.new(-48, 0, 54), Col = Color3.fromRGB(96, 188, 108) },
		{ Label = "Lab Tua", Pos = Vector3.new(VillageLayout.Lab.X, 0, VillageLayout.Lab.Z), Col = Color3.fromRGB(134, 206, 228) },
		{ Label = "Ternak", Pos = Vector3.new(-102, 0, 102), Col = Color3.fromRGB(218, 174, 86) },
		{ Label = "Bibit", Pos = Vector3.new(VillageLayout.Shops.TokoBibit.X, 0, VillageLayout.Shops.TokoBibit.Z), Col = Color3.fromRGB(186, 112, 84) },
		{ Label = "Alat", Pos = Vector3.new(VillageLayout.Shops.TokoPeralatan.X, 0, VillageLayout.Shops.TokoPeralatan.Z), Col = Color3.fromRGB(104, 132, 164) },
		{ Label = "Pasar", Pos = Vector3.new(VillageLayout.Shops.PasarDesa.X, 0, VillageLayout.Shops.PasarDesa.Z), Col = Color3.fromRGB(204, 146, 78) },
		{ Label = "Obat", Pos = Vector3.new(VillageLayout.Shops.TokoPestisida.X, 0, VillageLayout.Shops.TokoPestisida.Z), Col = Color3.fromRGB(142, 116, 162) },
		{ Label = "Air", Pos = Vector3.new(VillageLayout.Mill.X, 0, VillageLayout.Mill.Z), Col = Color3.fromRGB(110, 154, 170) },
		{ Label = "Pancing", Pos = Vector3.new(-126, 0, -44), Col = Color3.fromRGB(78, 168, 218) },
		{ Label = "Kincir", Pos = Vector3.new(-85, 0, -210), Col = Color3.fromRGB(224, 210, 172) },
		{ Label = "Gubuk", Pos = Vector3.new(68, 0, 640), Col = Color3.fromRGB(218, 118, 86) },
		{ Label = "TANIRO", Pos = Vector3.new(-19, 0, 926), Col = Color3.fromRGB(238, 198, 72) },
		{ Label = "Riset", Pos = Vector3.new(0, 0, 2110), Col = Color3.fromRGB(118, 204, 152) },
		{ Label = "Kabut", Pos = Vector3.new(0, 0, 1778), Col = Color3.fromRGB(196, 224, 232) },
	}

	local radarQuestPositions: { [number]: Vector3 } = {
		[1] = Vector3.new(0, 4, 2110),
		[2] = Vector3.new(-19, 4, 926),
		[3] = Vector3.new(68, 4, 640),
		[4] = Vector3.new(68, 4, 640),
		[5] = VillageLayout.FrontOf(VillageLayout.Shops.TokoBibit, 9),
		[6] = Vector3.new(-48, 4, 55),
		[7] = VillageLayout.FrontOf(VillageLayout.Shops.PasarDesa, 9),
		[8] = VillageLayout.FrontOf(VillageLayout.Shops.TokoPestisida, 9),
		[9] = Vector3.new(16, 4, 36),
		[10] = Vector3.new(16, 4, 86),
	}

	local landmarkBlipFrames: { { Data: any, Frame: Frame } } = {}
	for _, mk in ipairs(radarLandmarks) do
		local b = Instance.new("Frame")
		b.Size = UDim2.fromOffset(18, 18)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.BackgroundColor3 = mk.Col
		b.BorderSizePixel = 0
		b.Visible = false
		b.ZIndex = 7
		b.Parent = radarOverlay
		addCorner(b, 9)
		addStroke(b, Color3.fromRGB(14, 18, 17), 1.4)

		local ic = Instance.new("TextLabel")
		ic.Size = UDim2.fromScale(1, 1)
		ic.BackgroundTransparency = 1
		ic.Font = Enum.Font.BuilderSansBold
		ic.TextSize = 11
		ic.TextColor3 = Color3.fromRGB(28, 34, 28)
		ic.Text = string.sub(mk.Label, 1, 1)
		ic.ZIndex = 8
		ic.Parent = b

		table.insert(landmarkBlipFrames, { Data = mk, Frame = b })
	end

	rotBtn.MouseButton1Click:Connect(function()
		radarRotateMode = not radarRotateMode
		rotBtn.Text = if radarRotateMode then "Putar" else "Utara"
		rotBtn.BackgroundColor3 = if radarRotateMode then Color3.fromRGB(48, 86, 68) else Color3.fromRGB(64, 72, 68)
		AudioController.PlaySFX("Click")
	end)

	zoomBtn.MouseButton1Click:Connect(function()
		radarWideZoom = not radarWideZoom
		zoomBtn.Text = if radarWideZoom then "Luas" else "1x"
		AudioController.PlaySFX("Click")
	end)

	syncMinimapVisFn = function()
		minimapCard.Visible = minimapVisible and not isHudHidden and not isPhotoMode
	end
	toggleMinimapFn = function()
		minimapVisible = not minimapVisible
		if minimapVisible then
			buildRadar3DWorld()
		end
		minimapCard.Visible = minimapVisible and not isHudHidden and not isPhotoMode
	end
	closeMapBtn.MouseButton1Click:Connect(function()
		minimapVisible = false
		minimapCard.Visible = false
	end)

	-- Update Radar 3D Live mulus di RenderStepped (persis GTA San Andreas: dunia berputar halus di bawah panah pemain!)
	local radarTextAccum = 0
	RunService.RenderStepped:Connect(function(dt)
		if not minimapCard.Visible then
			return
		end
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return
		end

		local p = hrp.Position
		local camHeight = if radarWideZoom then 440 else 210
		local fovDeg = 44
		local worldHalfSpan = camHeight * math.tan(math.rad(fovDeg * 0.5))

		-- Tentukan arah "ATAS" radar: ikuti arah Kamera (GTA SA Mode) atau selalu Utara (0,0,-1)
		local forward = Vector3.new(0, 0, -1)
		if radarRotateMode then
			local liveCam = Workspace.CurrentCamera
			if liveCam then
				local lv = liveCam.CFrame.LookVector
				local flat = Vector3.new(lv.X, 0, lv.Z)
				if flat.Magnitude > 0.01 then
					forward = flat.Unit
				end
			end
		end
		local right = forward:Cross(Vector3.new(0, 1, 0)).Unit

		-- Arahkan kamera 3D ViewportFrame lurus ke bawah tepat di atas karakter
		local eyePos = Vector3.new(p.X, p.Y + camHeight, p.Z)
		local lookTarget = Vector3.new(p.X, p.Y, p.Z)
		radarCamera.CFrame = CFrame.lookAt(eyePos, lookTarget, forward)

		-- Rotasi Panah Pemain relatif terhadap orientasi radar (persis GTA SA!)
		local charLook = hrp.CFrame.LookVector
		local charFlat = Vector3.new(charLook.X, 0, charLook.Z)
		if charFlat.Magnitude > 0.01 then
			charFlat = charFlat.Unit
			local rx = charFlat:Dot(right)
			local ry = charFlat:Dot(forward)
			playerBlip.Rotation = math.deg(math.atan2(rx, ry))
		end

		-- Posisi lencana 'U' (Utara) mengorbit cincin luar radar (radius 0.475)
		local northVec = Vector3.new(0, 0, -1)
		local nRx = northVec:Dot(right)
		local nRy = northVec:Dot(forward)
		northRimBadge.Position = UDim2.fromScale(0.5 + nRx * 0.475, 0.5 - nRy * 0.475)

		-- Proyeksi Blip Landmark pada bidang radar melingkar
		for _, item in ipairs(landmarkBlipFrames) do
			local targetP = item.Data.Pos
			local dx = targetP.X - p.X
			local dz = targetP.Z - p.Z
			local nx = (dx * right.X + dz * right.Z) / worldHalfSpan
			local ny = -(dx * forward.X + dz * forward.Z) / worldHalfSpan
			local distNorm = math.sqrt(nx * nx + ny * ny)
			if distNorm <= 0.90 then
				item.Frame.Visible = true
				item.Frame.Position = UDim2.fromScale(0.5 + nx * 0.46, 0.5 + ny * 0.46)
			else
				item.Frame.Visible = false
			end
		end

		-- Proyeksi Blip Misi Aktif (★) — menempel di lingkar luar jika masih jauh (khas GTA SA!)
		local qIdx = if currentProfile then (currentProfile.ActiveQuestIndex or 1) else 1
		local qTarget = radarQuestPositions[qIdx]
		if qIdx == 2 and p.Z > 1730 then
			qTarget = Vector3.new(0, 4, 1778)
		end
		local distM = 0
		if qTarget then
			questBlip.Visible = true
			local dx = qTarget.X - p.X
			local dz = qTarget.Z - p.Z
			distM = math.floor(math.sqrt(dx * dx + dz * dz))
			local nx = (dx * right.X + dz * right.Z) / worldHalfSpan
			local ny = -(dx * forward.X + dz * forward.Z) / worldHalfSpan
			local distNorm = math.sqrt(nx * nx + ny * ny)
			if distNorm > 0.92 then
				nx = (nx / distNorm) * 0.96
				ny = (ny / distNorm) * 0.96
			end
			questBlip.Position = UDim2.fromScale(0.5 + nx * 0.46, 0.5 + ny * 0.46)
		else
			questBlip.Visible = false
		end

		radarTextAccum += dt
		if radarTextAccum >= 0.25 then
			radarTextAccum = 0
			local distStr = if qTarget then (" • " .. tostring(distM) .. "m") else ""
			mapFooter.Text = string.format("%s%s", HudPanel.GetZone(), distStr)
		end
	end)

	-- === BALON SAPAAN HANGAT NPC DESA & TANIRO (Proximity Ambient Speech Bubbles) ===
	task.spawn(function()
		local npcCooldowns: { [Instance]: number } = {}
		local generalLines = {
			"Selamat datang di Desa Harmoni!",
			"Hari ini udara lembah sejuk sekali ya~",
			"Jangan lupa siram tanamanmu sebelum sore!",
			"Sungai Barat sedang banyak ikan besar hari ini!",
			"Pupuk kompos dari kandang bikin panen unggul!",
		}
		local festivalLines = {
			"Hore! Hari Pasar! Harga jual naik +25%!",
			"Jangan lewatkan Lentera & Kembang Api malam nanti!",
			"Pasar Desa ramai sekali hari ini!",
		}
		local function pickNpcBubbleLine(modelName: string): string
			local isFest = (Workspace:GetAttribute("MarketFestivalActive") == true)
			if isFest and math.random() < 0.55 then
				return festivalLines[math.random(1, #festivalLines)]
			end
			local low = string.lower(modelName)
			if string.find(low, "taniro", 1, true) then
				local opts = { "Kukuruyuk~ Ayo rawat kebunmu dengan sepenuh hati!", "Setiap tanaman punya ilmu tersendiri, sahabat!", "Cek Buku Koleksi untuk mencatat ikan & tanaman!" }
				return opts[math.random(1, #opts)]
			elseif string.find(low, "kades", 1, true) then
				local opts = { "Kerja bagus, Nak! Desa ini makin hidup berkatmu.", "Cek Papan Pesanan Warga saat mencapai Level 5!" }
				return opts[math.random(1, #opts)]
			elseif string.find(low, "bibit", 1, true) or string.find(low, "sari", 1, true) then
				return "Bibit segar baru datang! Cek tanaman primadona hari ini"
			elseif string.find(low, "alat", 1, true) or string.find(low, "budi", 1, true) then
				return "Mau upgrade Joran Karbon atau Joran Emas? Mampir sini!"
			elseif string.find(low, "obat", 1, true) or string.find(low, "rina", 1, true) then
				return "Perhatikan warna daun ya, beda penyakit beda obatnya!"
			elseif string.find(low, "pasar", 1, true) or string.find(low, "doni", 1, true) then
				return "Bawa panen & ikanmu ke Pasar Desa, harga bersahabat!"
			end
			return generalLines[math.random(1, #generalLines)]
		end

		local function showAmbientBubble(anchor: BasePart, text: string)
			if anchor:FindFirstChild("AmbientSpeechBubble") then
				return
			end
			local bb = Instance.new("BillboardGui")
			bb.Name = "AmbientSpeechBubble"
			bb.Size = UDim2.fromOffset(230, 44)
			bb.StudsOffset = Vector3.new(0, 3.6, 0)
			bb.MaxDistance = 42
			bb.AlwaysOnTop = false
			bb.Parent = anchor

			local box = Instance.new("Frame")
			box.Size = UDim2.fromScale(1, 1)
			box.BackgroundColor3 = Color3.fromRGB(252, 247, 234)
			box.BackgroundTransparency = 0.08
			box.BorderSizePixel = 0
			box.Parent = bb
			addCorner(box, 12)
			addStroke(box, Color3.fromRGB(196, 174, 124), 1.4)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -14, 1, -6)
			lbl.Position = UDim2.fromOffset(7, 3)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.BuilderSansMedium
			lbl.TextSize = 13
			lbl.TextWrapped = true
			lbl.TextColor3 = Color3.fromRGB(48, 42, 34)
			lbl.Text = text
			lbl.Parent = box

			Debris:AddItem(bb, 4.0)
		end

		while true do
			task.wait(1.2)
			if modalContainer.Visible then
				continue
			end
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not hrp or not hrp:IsA("BasePart") then
				continue
			end
			local pPos = hrp.Position
			local now = os.clock()

			local scanRoots = { Workspace:FindFirstChild("DesaHarmoniMap"), Workspace:FindFirstChild("VillageWalkers") }
			local shownThisTick = false
			for _, root in ipairs(scanRoots) do
				if not root or shownThisTick then
					continue
				end
				for _, desc in ipairs(root:GetDescendants()) do
					if shownThisTick then
						break
					end
					if desc:IsA("Model") then
						local isNpc = string.find(desc.Name, "NPC_", 1, true) ~= nil
							or string.find(desc.Name, "Warga", 1, true) ~= nil
							or string.find(desc.Name, "TANIRO", 1, true) ~= nil
						if isNpc then
							local last = npcCooldowns[desc] or 0
							if now - last >= 22 then
								local head = desc:FindFirstChild("Head") or desc.PrimaryPart or desc:FindFirstChildWhichIsA("BasePart", true)
								if head and head:IsA("BasePart") then
									local dist = (head.Position - pPos).Magnitude
									if dist <= 16 then
										npcCooldowns[desc] = now
										showAmbientBubble(head, pickNpcBubbleLine(desc.Name))
										shownThisTick = true
									end
								end
							end
						end
					end
				end
			end
		end
	end)

	refreshHotbarVisuals()
end

return UIController
