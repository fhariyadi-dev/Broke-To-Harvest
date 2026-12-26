--!strict
-- StarterPlayerScripts/Controllers/UIController.luau
-- Membangun seluruh HUD & Modal UI bernuansa Ghibli (Quest Tracker, Saldo, Bar Energi,
-- Kartu Cuaca & Hari, Hotbar 1-5, Toko + Prosedur Edukasi, Buku Edukasi, Inventaris, & Toast Notifikasi).

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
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
local RequestConfig = require(ReplicatedStorage.Configs.RequestConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)
local TrialConfig = require(ReplicatedStorage.Configs.TrialConfig)
local PlotNotesConfig = require(ReplicatedStorage.Configs.PlotNotesConfig)
local AudioController = require(script.Parent:WaitForChild("AudioController"))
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
local questStepBadgeLbl: TextLabel
local questRewardBadgeLbl: TextLabel
local questTitleLbl: TextLabel
local questDescLbl: TextLabel
local questProgFill: Frame
local questProgLbl: TextLabel
local moneyLbl: TextLabel
local energyFill: Frame
local energyLbl: TextLabel
local weatherIconLbl: TextLabel
local weatherDayBadgeLbl: TextLabel
local weatherTitleLbl: TextLabel
local weatherDescLbl: TextLabel
local zoneLbl: TextLabel
local sprintBtn: TextButton
local sprintLabelRef: TextLabel? = nil
local vespaCard: Frame
local vespaSpeedLbl: TextLabel
local isSprinting = false
local hotbarButtons: { Frame } = {}
local hotbarStateHintLbl: TextLabel? = nil
local hotbarHintPillRef: Frame? = nil
local hotbarTrayRef: Frame? = nil
local clearToolSlotRef: TextButton? = nil
local hintHideToken = 0
local seedSlotSubtitle: TextLabel
local modalContainer: Frame
local toastContainer: Frame
local lastMoneyVal: number? = nil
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
	for i, frame in ipairs(hotbarButtons) do
		local toolCfg = TOOLS[i]
		local accent = if toolCfg and toolCfg.Color then toolCfg.Color else Color3.fromRGB(98, 162, 114)
		local stroke = frame:FindFirstChildOfClass("UIStroke")
		local iconWell = frame:FindFirstChild("IconWell") :: Frame?
		local wellStroke = if iconWell then iconWell:FindFirstChildOfClass("UIStroke") else nil
		local activeBar = frame:FindFirstChild("ActiveBar") :: Frame?
		local sc = frame:FindFirstChildOfClass("UIScale")
		local isSelected = (i == selectedToolIndex)
		if isSelected then
			frame.BackgroundColor3 = Color3.fromRGB(66, 92, 62)
			frame.BackgroundTransparency = 0.06
			if iconWell then
				iconWell.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
				iconWell.BackgroundTransparency = 1
			end
			if wellStroke then
				wellStroke.Color = Color3.fromRGB(190, 196, 178)
				wellStroke.Transparency = 0.10
				wellStroke.Thickness = 1.8
			end
			if activeBar then
				activeBar.Visible = true
			end
			if stroke then
				stroke.Color = Color3.fromRGB(190, 196, 178)
				stroke.Transparency = 0.35
				stroke.Thickness = 1
			end
			if sc then
				TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			end
		else
			frame.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
			frame.BackgroundTransparency = 0.14
			if iconWell then
				iconWell.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
				iconWell.BackgroundTransparency = 1
			end
			if wellStroke then
				wellStroke.Color = accent
				wellStroke.Transparency = 0.35
				wellStroke.Thickness = 1.5
			end
			if activeBar then
				activeBar.Visible = false
			end
			if stroke then
				stroke.Color = Color3.fromRGB(190, 196, 178)
				stroke.Transparency = 0.82
				stroke.Thickness = 1
			end
			if sc then
				TweenService:Create(sc, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			end
		end
		for _, child in ipairs(frame:GetChildren()) do
			if child:IsA("TextLabel") and child.Name ~= "Icon" then
				child.TextColor3 = if isSelected then Color3.fromRGB(238, 240, 231) else Color3.fromRGB(238, 240, 231)
			end
		end
	end
	if seedSlotSubtitle then
		local crop = CropConfig.Crops[selectedSeedId]
		seedSlotSubtitle.Text = if crop then crop.Id else selectedSeedId
	end
	-- Tombol "✋ Lepas" otomatis hanya muncul saat karakter sedang memegang alat -> hotbar makin ramping di HP!
	local holdingTool = selectedToolIndex > 0 and TOOLS[selectedToolIndex] ~= nil
	if clearToolSlotRef then
		clearToolSlotRef.Visible = holdingTool
	end
	if hotbarTrayRef then
		-- 1 slot Backpack (🎒 Tas) + 5 slot Alat Tani (+1 slot Lepas saat memegang alat)
		local targetW = if holdingTool then 478 else 414
		TweenService:Create(hotbarTrayRef, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(targetW, 74),
		}):Play()
	end
	if hotbarStateHintLbl and hotbarHintPillRef then
		if holdingTool and TOOLS[selectedToolIndex] then
			hotbarStateHintLbl.Text = "Memegang " .. TOOLS[selectedToolIndex].Label .. "  •  Ketuk Lepas jika selesai"
			hotbarStateHintLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
		else
			hotbarStateHintLbl.Text = "Pilih alat di bawah untuk bertani"
			hotbarStateHintLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
		end
		-- Tampilkan hint singkat 3.2 detik lalu sembunyikan otomatis agar layar bawah tetap lega
		hotbarHintPillRef.Visible = true
		hintHideToken += 1
		local myToken = hintHideToken
		task.delay(3.2, function()
			if hintHideToken == myToken and hotbarHintPillRef and hotbarHintPillRef.Parent then
				hotbarHintPillRef.Visible = false
			end
		end)
	end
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
local inventoryPreviewConn: RBXScriptConnection? = nil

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
	if inventoryPreviewConn then
		inventoryPreviewConn:Disconnect()
		inventoryPreviewConn = nil
	end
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
		"Musik suasana pedesaan & efek hujan lembut.",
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

-- Modal Pesanan Harian Warga Desa (Terbuka saat Level 5!)
-- Permintaan kecil warga hari ini, supaya pemain tahu siapa yang perlu didatangi
local function addVillagerRequests(scroll: Instance, profile: any)
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -12, 0, 26)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.BuilderSansBold
	header.TextSize = 16
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Color3.fromRGB(62, 94, 58)
	header.Text = "Warga yang Butuh Bantuan Hari Ini"
	header.Parent = scroll
	for _, name in ipairs(RequestConfig.Order) do
		local req, isDone = RequestConfig.GetForVillager(profile, name)
		if req then
			local row = Instance.new("TextLabel")
			row.Size = UDim2.new(1, -12, 0, 44)
			row.BackgroundColor3 = if isDone then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
			row.Font = Enum.Font.BuilderSans
			row.TextSize = 15
			row.TextWrapped = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = Color3.fromRGB(40, 47, 40)
			row.Text = if isDone
				then ("✓ " .. name .. ": sudah kamu bantu hari ini")
				else string.format("%s: %d %s (punyamu %d) • %d Koin. Temui dan ajak bicara.", name, req.Qty, RequestConfig.ItemName(req), RequestConfig.HaveCount(profile, req), RequestConfig.Reward(req))
			row.Parent = scroll
			addCorner(row, 10)
			addPadding(row, 8)
		end
	end
end

function UIController.OpenDailyOrders()
	local profile = currentProfile or {}
	local playerLv = profile.Level or 1
	if playerLv < 5 then
		local scroll = createModalWindow(
			"Pesanan Warga (terbuka di Level 5)",
			"Level Petanimu saat ini: Lv. " .. tostring(playerLv) .. " (" .. tostring(profile.FarmerTitle or "Mahasiswa Peneliti") .. ")"
		)
		local lockCard = Instance.new("TextLabel")
		lockCard.Size = UDim2.new(1, -12, 0, 118)
		lockCard.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		lockCard.Font = Enum.Font.BuilderSans
		lockCard.TextSize = 16
		lockCard.TextWrapped = true
		lockCard.TextColor3 = Color3.fromRGB(40, 47, 40)
		lockCard.Text = string.format(
			"Fitur Pesanan Harian Warga baru terbuka setelah mencapai Level 5!\n\nXP Saat Ini: %d / %d (Level %d, Target Level 5)\nTips cepat naik level: tanam & panen kebun, obati penyakit tanaman, selesaikan misi utama, atau memancing santai di dermaga sungai!",
			profile.XP or 0,
			profile.NextLevelXP or 100,
			playerLv
		)
		lockCard.Parent = scroll
		addCorner(lockCard, 12)
		addStroke(lockCard, Color3.fromRGB(207, 210, 196), 1.8)
		addVillagerRequests(scroll, profile)
		return
	end
	local templates = ShopConfig.DailyOrderTemplates or {}
	local orderState = profile.DailyOrder or { TemplateIndex = 1, Completed = false, TotalCompleted = 0 }
	local dayNow = profile.Day or 1
	local idx = math.clamp(orderState.TemplateIndex or 1, 1, math.max(1, #templates))
	if (orderState.DayAssigned or 0) ~= dayNow and #templates > 0 then
		idx = ((dayNow - 1 + (orderState.TotalCompleted or 0)) % #templates) + 1
	end
	local tpl = templates[idx]

	local scroll = createModalWindow(
		"Papan Pesanan Harian Warga, Hari " .. tostring(dayNow),
		"Kirim kombinasi hasil panen segar untuk meraih bonus koin & Pupuk Organik gratis! (Terkirim: "
			.. tostring(orderState.TotalCompleted or 0)
			.. "x)"
	)

	if not tpl then
		return
	end

	local isDone = (orderState.Completed == true and (orderState.DayAssigned or 0) == dayNow)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -12, 0, 126)
	card.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	card.Parent = scroll
	addCorner(card, 12)
	addStroke(card, Color3.fromRGB(207, 210, 196), 2)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -24, 0, 28)
	hdr.Position = UDim2.fromOffset(12, 10)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.BuilderSansBold
	hdr.TextSize = 18
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = Color3.fromRGB(40, 47, 40)
	hdr.Text = tpl.Title .. ", " .. tpl.Requester
	hdr.Parent = card

	local note = Instance.new("TextLabel")
	note.Size = UDim2.new(1, -24, 0, 38)
	note.Position = UDim2.fromOffset(12, 40)
	note.BackgroundTransparency = 1
	note.Font = Enum.Font.BuilderSans
	note.TextSize = 15
	note.TextWrapped = true
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.TextColor3 = Color3.fromRGB(40, 47, 40)
	note.Text = tpl.Note
	note.Parent = card

	local rewardLbl = Instance.new("TextLabel")
	rewardLbl.Size = UDim2.new(1, -24, 0, 26)
	rewardLbl.Position = UDim2.fromOffset(12, 86)
	rewardLbl.BackgroundTransparency = 1
	rewardLbl.Font = Enum.Font.BuilderSansBold
	rewardLbl.TextSize = 15
	rewardLbl.TextXAlignment = Enum.TextXAlignment.Left
	rewardLbl.TextColor3 = Color3.fromRGB(62, 94, 58)
	rewardLbl.Text = "Hadiah: +" .. tostring(tpl.RewardMoney) .. " G  &  +" .. tostring(tpl.BonusPupuk or 0) .. " Pupuk Organik"
	rewardLbl.Parent = card

	local harvests = profile.Harvests or {}
	local premHarvests = profile.PremiumHarvests or {}
	local allReady = true
	for cropId, needQty in pairs(tpl.Requirements) do
		local have = (harvests[cropId] or 0) + (premHarvests[cropId] or 0)
		local okCrop = have >= needQty
		if not okCrop then
			allReady = false
		end
		local crop = CropConfig.Crops[cropId]
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 40)
		row.BackgroundColor3 = if okCrop then Color3.fromRGB(232, 239, 226) else Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSansMedium
		row.TextSize = 15
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if okCrop then Color3.fromRGB(62, 94, 58) else Color3.fromRGB(40, 47, 40)
		row.Text = string.format(
			"   %s %s, Dibutuhkan: %d  (Stok Panenmu: %d)",
			if okCrop then "✓" else "•",
			if crop then crop.DisplayName else cropId,
			needQty,
			have
		)
		row.Parent = scroll
		addCorner(row, 10)
	end

	local claimBtn = Instance.new("TextButton")
	claimBtn.Size = UDim2.new(1, -12, 0, 48)
	claimBtn.BackgroundColor3 = if isDone
		then Color3.fromRGB(150, 154, 143)
		elseif allReady then Color3.fromRGB(78, 116, 72)
		else Color3.fromRGB(128, 98, 64)
	claimBtn.Font = Enum.Font.BuilderSansBold
	claimBtn.TextSize = 16
	claimBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	claimBtn.Text = if isDone
		then "✓ Pesanan Hari Ini Selesai (Tidur untuk Pesanan Baru Besok)"
		elseif allReady then "Kirim Pesanan Warga Sekarang!"
		else "Panen Tanaman yang Dibutuhkan Terlebih Dahulu"
	claimBtn.Parent = scroll
	addCorner(claimBtn, 12)
	if not isDone then
		claimBtn.MouseButton1Click:Connect(function()
			local shopAction = if remotesFolder then remotesFolder:FindFirstChild("ShopAction") else nil
			if shopAction and shopAction:IsA("RemoteEvent") then
				shopAction:FireServer({ Action = "ClaimDailyOrder" })
			end
			closeModal()
		end)
	end
	addVillagerRequests(scroll, profile)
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
function UIController.OpenInventory(initialFilter: string?)
	local profile = currentProfile
	if not profile then
		return
	end
	profile.Fish = profile.Fish or {}
	profile.Seeds = profile.Seeds or {}
	profile.Items = profile.Items or {}
	profile.Harvests = profile.Harvests or {}
	profile.PremiumHarvests = profile.PremiumHarvests or {}

	local maxSlots = math.clamp(tonumber(profile.BackpackSlots) or 12, 12, 36)
	local totalDisplaySlots = 36
	local bagName = if type(profile.BackpackName) == "string" and #profile.BackpackName > 0 then profile.BackpackName else "Kantong Awal"

	-- Kumpulkan seluruh item unik (1 jenis barang = 1 slot kotak bertumpuk)
	type InvEntry = {
		Bucket: string,
		Id: string,
		Category: string,
		Name: string,
		ShortName: string,
		Icon: string,
		Tint: Color3,
		Qty: number,
		Rarity: string,
		Accent: Color3,
		Desc: string,
		SellPrice: number,
		ActionKind: string, -- "Seed" • "Consume" • "SellHint"
	}
	local allEntries: { InvEntry } = {}

	-- 1. Ikan (termasuk IKAN SECRET!)
	for _, fishId in ipairs(FishConfig.Order) do
		local qty = profile.Fish[fishId] or 0
		local fish = FishConfig.Fish[fishId]
		if fish and qty > 0 then
			local isSecret = (fish.Rarity == "SECRET")
			local rCol = if isSecret then UITheme.Wood else (FishConfig.RarityColors[fish.Rarity] or Color3.fromRGB(112, 168, 198))
			table.insert(allEntries, {
				Bucket = "Fish",
				Id = fishId,
				Category = "Ikan",
				Name = fish.DisplayName,
				ShortName = string.gsub(string.gsub(fish.DisplayName, "^Ikan ", ""), " %w+$", ""),
				Icon = "ikan",
				Tint = fish.Color,
				Qty = qty,
				Rarity = if isSecret then "SECRET" else fish.Rarity,
				Accent = rCol,
				Desc = fish.Description .. " • Nilai jual: " .. tostring(fish.SellPrice) .. " G di Pasar Desa.",
				SellPrice = fish.SellPrice,
				ActionKind = "SellHint",
			})
		end
	end

	-- 2. Hasil Panen Unggul (+25%)
	for _, cropId in ipairs(CropConfig.Order) do
		local qty = profile.PremiumHarvests[cropId] or 0
		local crop = CropConfig.Crops[cropId]
		if crop and qty > 0 then
			local premPrice = math.floor(crop.SellPrice * 1.25)
			table.insert(allEntries, {
				Bucket = "PremiumHarvests",
				Id = cropId,
				Category = "Panen",
				Name = crop.DisplayName .. " (Unggul)",
				ShortName = crop.Id .. " +",
				Icon = UITheme.CropIcon(cropId),
				Tint = crop.FruitColor,
				Qty = qty,
				Rarity = "Unggul",
				Accent = Color3.fromRGB(224, 184, 82),
				Desc = "Hasil panen kualitas unggul (+25%) • Jual di Pasar Desa: " .. tostring(premPrice) .. " G/buah.",
				SellPrice = premPrice,
				ActionKind = "SellHint",
			})
		end
	end

	-- 3. Hasil Panen Reguler
	for _, cropId in ipairs(CropConfig.Order) do
		local qty = profile.Harvests[cropId] or 0
		local crop = CropConfig.Crops[cropId]
		if crop and qty > 0 then
			table.insert(allEntries, {
				Bucket = "Harvests",
				Id = cropId,
				Category = "Panen",
				Name = crop.DisplayName,
				ShortName = crop.Id,
				Icon = UITheme.CropIcon(cropId),
				Tint = crop.FruitColor,
				Qty = qty,
				Rarity = "Panen",
				Accent = Color3.fromRGB(196, 132, 74),
				Desc = "Hasil panen segar dari ladang • Jual di Pasar Desa: " .. tostring(crop.SellPrice) .. " G/buah.",
				SellPrice = crop.SellPrice,
				ActionKind = "SellHint",
			})
		end
	end

	-- 4. Bibit Tanaman
	for _, cropId in ipairs(CropConfig.Order) do
		local qty = profile.Seeds[cropId] or 0
		local crop = CropConfig.Crops[cropId]
		if crop and qty > 0 then
			table.insert(allEntries, {
				Bucket = "Seeds",
				Id = cropId,
				Category = "Bibit",
				Name = "Bibit " .. crop.DisplayName,
				ShortName = crop.Id,
				Icon = "bibit",
				Tint = UITheme.Green,
				Qty = qty,
				Rarity = crop.SeasonLabel,
				Accent = Color3.fromRGB(92, 166, 112),
				Desc = "Bibit untuk ditanam di petak kebun (" .. crop.SeasonLabel .. ") • Estimasi panen: " .. tostring(crop.SellPrice) .. " G.",
				SellPrice = crop.SeedPrice,
				ActionKind = "Seed",
			})
		end
	end

	-- 5. Bekal, Pupuk, & Obat Tanaman
	for itemId, qty in pairs(profile.Items) do
		local itemCfg = ShopConfig.Items[itemId]
		if itemCfg and qty > 0 then
			table.insert(allEntries, {
				Bucket = "Items",
				Id = itemId,
				Category = "Bekal",
				Name = itemCfg.DisplayName,
				ShortName = string.match(itemCfg.DisplayName, "^%S+") or itemCfg.DisplayName,
				Icon = UITheme.ItemIcon(itemId),
				Tint = UITheme.Wood,
				Qty = qty,
				Rarity = itemCfg.Category,
				Accent = if itemCfg.Category == "Konsumsi" then Color3.fromRGB(108, 164, 198) else Color3.fromRGB(152, 122, 186),
				Desc = itemCfg.Description,
				SellPrice = itemCfg.Price or 0,
				ActionKind = if itemCfg.Category == "Konsumsi" then "Consume" else "SellHint",
			})
		end
	end

	local usedSlots = #allEntries
	local activeFilter = initialFilter or "Semua"

	local backdrop = beginModal(true)

	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isCompact = vp.X < 680
	local winW = math.clamp(math.floor(vp.X - 24), 340, 756)
	local winH = math.clamp(math.floor(vp.Y - 84), 296, 488)

	local win = Instance.new("TextButton")
	win.AutoButtonColor = false
	win.Text = ""
	win.Size = UDim2.fromOffset(winW, winH)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.BackgroundColor3 = UITheme.Window
	win.BackgroundTransparency = 0
	win.BorderSizePixel = 0
	win.Parent = backdrop
	addCorner(win, 16)
	

	-- Header tipis RPG Inventory
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 48)
	topBar.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	topBar.BackgroundTransparency = 1
	topBar.BorderSizePixel = 0
	topBar.Parent = win
	addCorner(topBar, 16)

	local invTitle = Instance.new("TextLabel")
	invTitle.Size = UDim2.new(1, -180, 1, 0)
	invTitle.Position = UDim2.fromOffset(18, 0)
	invTitle.BackgroundTransparency = 1
	invTitle.Font = Enum.Font.BuilderSansBold
	invTitle.TextSize = 20
	invTitle.TextXAlignment = Enum.TextXAlignment.Left
	invTitle.TextColor3 = Color3.fromRGB(40, 47, 40)
	invTitle.Text = "Tas: " .. bagName
	invTitle.Parent = topBar

	local slotPill = Instance.new("TextLabel")
	slotPill.Size = UDim2.fromOffset(102, 26)
	slotPill.Position = UDim2.new(1, -164, 0.5, -13)
	slotPill.BackgroundColor3 = if usedSlots >= maxSlots then Color3.fromRGB(158, 78, 62) else Color3.fromRGB(236, 237, 228)
	slotPill.Font = Enum.Font.BuilderSansBold
	slotPill.TextSize = 13
	slotPill.TextColor3 = if usedSlots >= maxSlots then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(128, 98, 64)
	slotPill.Text = string.format("%d / %d Slot", usedSlots, maxSlots)
	slotPill.Parent = topBar
	addCorner(slotPill, 9)
	addStroke(slotPill, Color3.fromRGB(207, 210, 196), 1.1)

	addCloseButton(topBar)

	-- Area Konten 2 Kolom (Kiri: Avatar & Perlengkapan; Kanan: Filter + Grid Kotak + Detail)
	local leftW = if isCompact then 0 else 222
	local bodyY = 56
	local bodyH = winH - bodyY - 12

	if not isCompact then
		local leftCol = Instance.new("Frame")
		leftCol.Size = UDim2.fromOffset(leftW, bodyH)
		leftCol.Position = UDim2.fromOffset(12, bodyY)
		leftCol.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		leftCol.BorderSizePixel = 0
		leftCol.ClipsDescendants = true -- layar HP pendek: baris terbawah tidak keluar dari kotak
		leftCol.Parent = win
		addCorner(leftCol, 12)
		addStroke(leftCol, Color3.fromRGB(207, 210, 196), 1.2)

		-- 3 Slot Perlengkapan Kiri (Sarung Tangan, Alat, Tas Aktif — mirip gambar ke-3!)
		local eqList = {
			{ Icon = "sarung", Label = "Tangan", Active = profile.HasGloves == true, Sub = if profile.HasGloves then "Aktif" else "Belum" },
			{ Icon = "cangkul", Label = "Alat", Active = true, Sub = "Lv." .. tostring((profile.ToolLevels and profile.ToolLevels.Cangkul) or 1) },
			{ Icon = "tas", Label = "Tas", Active = true, Sub = tostring(maxSlots) .. " Sl" },
		}
		for idx, eq in ipairs(eqList) do
			local eqSlot = Instance.new("Frame")
			eqSlot.Size = UDim2.fromOffset(50, 52)
			eqSlot.Position = UDim2.fromOffset(10, 12 + (idx - 1) * 58)
			eqSlot.BackgroundColor3 = if eq.Active then Color3.fromRGB(236, 237, 228) else Color3.fromRGB(236, 237, 228)
			eqSlot.BorderSizePixel = 0
			eqSlot.Parent = leftCol
			addCorner(eqSlot, 9)
			addStroke(eqSlot, if eq.Active then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.2)

			local eqIc = Instance.new("Frame")
			eqIc.Size = UDim2.new(1, 0, 0, 30)
			eqIc.Position = UDim2.fromOffset(0, 4)
			eqIc.BackgroundTransparency = 1
			eqIc.Parent = eqSlot
			UITheme.Icon(eqIc, eq.Icon, 22, if eq.Active then UITheme.Ink else UITheme.Muted)

			local eqSub = Instance.new("TextLabel")
			eqSub.Size = UDim2.new(1, -4, 0, 14)
			eqSub.Position = UDim2.new(0, 2, 1, -16)
			eqSub.BackgroundTransparency = 1
			eqSub.Font = Enum.Font.BuilderSansBold
			eqSub.TextSize = 12
			eqSub.TextColor3 = if eq.Active then Color3.fromRGB(128, 98, 64) else Color3.fromRGB(101, 109, 97)
			eqSub.Text = eq.Sub
			eqSub.Parent = eqSlot
		end

		-- Potret Avatar 3D Live (ViewportFrame Karakter Pemain!)
		local portraitBox = Instance.new("Frame")
		portraitBox.Size = UDim2.fromOffset(142, 168)
		portraitBox.Position = UDim2.fromOffset(68, 12)
		portraitBox.BackgroundColor3 = Color3.fromRGB(236, 237, 228)
		portraitBox.BorderSizePixel = 0
		portraitBox.ClipsDescendants = true
		portraitBox.Parent = leftCol
		addCorner(portraitBox, 10)
		addStroke(portraitBox, Color3.fromRGB(207, 210, 196), 1.2)

		local vpFrame = Instance.new("ViewportFrame")
		vpFrame.Size = UDim2.fromScale(1, 1)
		vpFrame.BackgroundTransparency = 1
		vpFrame.Ambient = Color3.fromRGB(210, 214, 204)
		vpFrame.LightColor = Color3.fromRGB(255, 246, 224)
		vpFrame.LightDirection = Vector3.new(-0.5, -0.6, -1)
		vpFrame.Parent = portraitBox

		local previewBuilt = false
		pcall(function()
			local char = localPlayer.Character
			if char then
				local realRoot = char:FindFirstChild("HumanoidRootPart")
				if realRoot and realRoot:IsA("BasePart") then
					local prevArch = char.Archivable
					char.Archivable = true
					local clone = char:Clone()
					char.Archivable = prevArch
					if clone then
						-- Hapus script/suara/motor pada clone agar bisa disinkronkan langsung tiap frame persis pose nyata!
						for _, d in ipairs(clone:GetDescendants()) do
							if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
								d:Destroy()
							elseif d:IsA("BasePart") then
								d.Anchored = true
								d.CanCollide = false
							end
						end

						-- Petakan seluruh part karakter asli -> part clone berdasarkan path hierarki (termasuk tangan, kaki, aksesoris & sarung tangan!)
						local function getRelPath(rootInst: Instance, node: Instance): string
							local parts = {}
							local cur: Instance? = node
							while cur and cur ~= rootInst do
								table.insert(parts, 1, cur.Name)
								cur = cur.Parent
							end
							return table.concat(parts, "/")
						end

						local realMap: { [string]: BasePart } = {}
						for _, rd in ipairs(char:GetDescendants()) do
							if rd:IsA("BasePart") then
								realMap[getRelPath(char, rd)] = rd
							end
						end

						local syncPairs: { { Real: BasePart, Clone: BasePart } } = {}
						for _, cd in ipairs(clone:GetDescendants()) do
							if cd:IsA("BasePart") then
								local match = realMap[getRelPath(clone, cd)]
								if match then
									table.insert(syncPairs, { Real = match, Clone = cd })
								end
							end
						end

						local wm = Instance.new("WorldModel")
						wm.Parent = vpFrame
						clone.Parent = wm

						-- Bingkai seluruh tubuh menghadap kamera + sudut 14 derajat agar gerakan jalan/lari/lompat terlihat persis seperti Minecraft!
						local baseOrigin = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(194), 0)
						local camVp = Instance.new("Camera")
						camVp.FieldOfView = 38
						camVp.CFrame = CFrame.lookAt(Vector3.new(0, 0.35, 7.6), Vector3.new(0, -0.15, 0))
						camVp.Parent = vpFrame
						vpFrame.CurrentCamera = camVp

						local function syncCharacterPose()
							if not char.Parent or not realRoot.Parent or not vpFrame.Parent then
								return
							end
							local rCF = realRoot.CFrame
							-- Gerakan bernapas/berjalan halus mengikuti tinggi lompatan kecil relatif
							for _, pair in ipairs(syncPairs) do
								if pair.Real.Parent and pair.Clone.Parent then
									local rel = rCF:ToObjectSpace(pair.Real.CFrame)
									pair.Clone.CFrame = baseOrigin * rel
								end
							end
						end

						syncCharacterPose()
						if inventoryPreviewConn then
							inventoryPreviewConn:Disconnect()
						end
						inventoryPreviewConn = RunService.RenderStepped:Connect(function()
							if not vpFrame.Parent or not modalContainer.Visible then
								if inventoryPreviewConn then
									inventoryPreviewConn:Disconnect()
									inventoryPreviewConn = nil
								end
								return
							end
							syncCharacterPose()
						end)
						previewBuilt = true
					end
				end
			end
		end)
		if not previewBuilt then
			local fallbackIc = Instance.new("TextLabel")
			fallbackIc.Size = UDim2.fromScale(1, 1)
			fallbackIc.BackgroundTransparency = 1
			fallbackIc.TextSize = 56
			fallbackIc.Text = ""
			fallbackIc.Parent = portraitBox
		end

		-- Statistik Karakter Ringkas di bawah Avatar
		local statsHost = Instance.new("Frame")
		statsHost.Size = UDim2.new(1, -20, 1, -196)
		statsHost.Position = UDim2.fromOffset(10, 188)
		statsHost.BackgroundTransparency = 1
		statsHost.Parent = leftCol

		local stLayout = Instance.new("UIListLayout")
		stLayout.Padding = UDim.new(0, 4)
		stLayout.SortOrder = Enum.SortOrder.LayoutOrder
		stLayout.Parent = statsHost

		local qDone = math.max(0, (profile.ActiveQuestIndex or 1) - 1)
		local statLines = {
			{ Text = string.format("Level %d   •   XP %d / %d", profile.Level or 1, profile.XP or 0, profile.NextLevelXP or 100), Col = Color3.fromRGB(40, 47, 40), Bold = true },
			{ Text = "Koin: " .. tostring(profile.Money or 0) .. " G", Col = Color3.fromRGB(128, 98, 64), Bold = true },
			{ Text = "Misi Tuntas: " .. tostring(qDone) .. " / " .. tostring(#QuestConfig.Quests), Col = Color3.fromRGB(40, 47, 40), Bold = false },
			{ Text = string.format("Tenaga: %d / %d", profile.Energy or 100, profile.MaxEnergy or 100), Col = Color3.fromRGB(101, 109, 97), Bold = false },
			{ Text = "Tas: " .. bagName .. " (" .. tostring(maxSlots) .. " Slot)", Col = Color3.fromRGB(128, 98, 64), Bold = true },
			{ Text = "Slot 13–36 dibuka lewat Misi Tas yang akan datang.", Col = Color3.fromRGB(101, 109, 97), Bold = false },
		}
		for idx, st in ipairs(statLines) do
			local sl = Instance.new("TextLabel")
			sl.LayoutOrder = idx
			sl.Size = UDim2.new(1, 0, 0, if idx == #statLines then 32 else 19)
			sl.BackgroundTransparency = 1
			sl.Font = if st.Bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
			sl.TextSize = if idx == #statLines then 12 else 13
			sl.TextWrapped = true
			sl.TextXAlignment = Enum.TextXAlignment.Left
			sl.TextColor3 = st.Col
			sl.Text = st.Text
			sl.Parent = statsHost
		end
	end

	-- === KOLOM KANAN: FILTER + GRID KOTAK-KOTAK + DETAIL INSPECTOR ===
	local rightX = if isCompact then 12 else (leftW + 22)
	local rightW = winW - rightX - 12

	local rightCol = Instance.new("Frame")
	rightCol.Size = UDim2.fromOffset(rightW, bodyH)
	rightCol.Position = UDim2.fromOffset(rightX, bodyY)
	rightCol.BackgroundTransparency = 1
	rightCol.Parent = win

	-- Baris Filter Rapi
	local filterBar = Instance.new("Frame")
	filterBar.Size = UDim2.new(1, 0, 0, 32)
	filterBar.BackgroundTransparency = 1
	filterBar.Parent = rightCol

	local fLayout = Instance.new("UIListLayout")
	fLayout.FillDirection = Enum.FillDirection.Horizontal
	fLayout.Padding = UDim.new(0, 6)
	fLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fLayout.Parent = filterBar

	local filters = { "Semua", "Ikan", "Panen", "Bibit", "Bekal" }
	for idx, fName in ipairs(filters) do
		local isAct = (activeFilter == fName)
		local fb = Instance.new("TextButton")
		fb.LayoutOrder = idx
		fb.Size = UDim2.new(0.2, -5, 1, 0)
		fb.BackgroundColor3 = if isAct then Color3.fromRGB(78, 116, 72) else Color3.fromRGB(236, 237, 228)
		fb.Font = Enum.Font.BuilderSansBold
		fb.TextSize = 13
		fb.TextColor3 = if isAct then UITheme.Card else Color3.fromRGB(40, 47, 40)
		fb.Text = fName
		fb.Parent = filterBar
		addCorner(fb, 8)
		addStroke(fb, if isAct then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.1)
		fb.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			UIController.OpenInventory(fName)
		end)
	end

	-- Panel Detail Bawah (Inspector — mirip bagian bawah Gambar 3!)
	local detailH = 98
	local detailBox = Instance.new("Frame")
	detailBox.Size = UDim2.new(1, 0, 0, detailH)
	detailBox.Position = UDim2.new(0, 0, 1, -detailH)
	detailBox.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	detailBox.BorderSizePixel = 0
	detailBox.Parent = rightCol
	addCorner(detailBox, 12)
	addStroke(detailBox, Color3.fromRGB(207, 210, 196), 1.2)

	local detIconBox = Instance.new("Frame")
	detIconBox.Size = UDim2.fromOffset(58, 58)
	detIconBox.Position = UDim2.new(0, 12, 0.5, -29)
	detIconBox.BackgroundColor3 = Color3.fromRGB(236, 237, 228)
	detIconBox.BorderSizePixel = 0
	detIconBox.Parent = detailBox
	addCorner(detIconBox, 10)
	local detIconStroke = Instance.new("UIStroke")
	detIconStroke.Color = Color3.fromRGB(207, 210, 196)
	detIconStroke.Thickness = 1.4
	detIconStroke.Parent = detIconBox


	local detTitle = Instance.new("TextLabel")
	detTitle.Size = UDim2.new(1, -206, 0, 20)
	detTitle.Position = UDim2.fromOffset(80, 10)
	detTitle.BackgroundTransparency = 1
	detTitle.Font = Enum.Font.BuilderSansBold
	detTitle.TextSize = 15
	detTitle.TextTruncate = Enum.TextTruncate.AtEnd
	detTitle.TextXAlignment = Enum.TextXAlignment.Left
	detTitle.TextColor3 = Color3.fromRGB(40, 47, 40)
	detTitle.Text = bagName .. " (" .. tostring(usedSlots) .. "/" .. tostring(maxSlots) .. " Slot)"
	detTitle.Parent = detailBox

	local detSub = Instance.new("TextLabel")
	detSub.Size = UDim2.new(1, -206, 0, 16)
	detSub.Position = UDim2.fromOffset(80, 30)
	detSub.BackgroundTransparency = 1
	detSub.Font = Enum.Font.BuilderSansBold
	detSub.TextSize = 12
	detSub.TextXAlignment = Enum.TextXAlignment.Left
	detSub.TextColor3 = Color3.fromRGB(128, 98, 64)
	detSub.Text = "Klik kotak barang di atas untuk melihat detail & aksi"
	detSub.Parent = detailBox

	local detDesc = Instance.new("TextLabel")
	detDesc.Size = UDim2.new(1, -206, 0, 42)
	detDesc.Position = UDim2.fromOffset(80, 48)
	detDesc.BackgroundTransparency = 1
	detDesc.Font = Enum.Font.BuilderSans
	detDesc.TextSize = 12
	detDesc.TextWrapped = true
	detDesc.TextXAlignment = Enum.TextXAlignment.Left
	detDesc.TextYAlignment = Enum.TextYAlignment.Top
	detDesc.TextColor3 = Color3.fromRGB(101, 109, 97)
	detDesc.Text = "Awal bermain tersedia 12 slot aktif. Slot 13–36 yang terkunci dapat dibuka dengan mendapatkan Tas baru dari Misi Desa."
	detDesc.Parent = detailBox

	local primaryActBtn = Instance.new("TextButton")
	primaryActBtn.Size = UDim2.fromOffset(112, 32)
	primaryActBtn.Position = UDim2.new(1, -122, 0, 14)
	primaryActBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	primaryActBtn.Font = Enum.Font.BuilderSansBold
	primaryActBtn.TextSize = 13
	primaryActBtn.TextColor3 = UITheme.Card
	primaryActBtn.Text = "Pakai"
	primaryActBtn.Visible = false
	primaryActBtn.Parent = detailBox
	addCorner(primaryActBtn, 8)

	local discardBtn = Instance.new("TextButton")
	discardBtn.Size = UDim2.fromOffset(112, 28)
	discardBtn.Position = UDim2.new(1, -122, 0, 54)
	discardBtn.BackgroundColor3 = Color3.fromRGB(158, 78, 62)
	discardBtn.Font = Enum.Font.BuilderSansBold
	discardBtn.TextSize = 12
	discardBtn.TextColor3 = UITheme.Card
	discardBtn.Text = "Buang 1"
	discardBtn.Visible = false
	discardBtn.Parent = detailBox
	addCorner(discardBtn, 8)

	local selectedEntry: InvEntry? = nil
	local confirmDiscardSecret = false
	local slotStrokeRefs: { [number]: UIStroke } = {}
	local slotDefaultCols: { [number]: Color3 } = {}
	local selectedSlotIdx = -1

	local function selectInventoryEntry(slotIdx: number, entry: InvEntry?, isLocked: boolean)
		if selectedSlotIdx > 0 and slotStrokeRefs[selectedSlotIdx] then
			slotStrokeRefs[selectedSlotIdx].Color = slotDefaultCols[selectedSlotIdx] or UITheme.Line
			slotStrokeRefs[selectedSlotIdx].Thickness = 1
		end
		selectedSlotIdx = slotIdx
		confirmDiscardSecret = false
		if slotStrokeRefs[slotIdx] then
			slotStrokeRefs[slotIdx].Color = UITheme.Green
			slotStrokeRefs[slotIdx].Thickness = 2
		end

		if isLocked then
			selectedEntry = nil
			UITheme.SetIcon(detIconBox, "gembok", 30, UITheme.Muted)
			detIconStroke.Color = Color3.fromRGB(207, 210, 196)
			detTitle.Text = "Slot #" .. tostring(slotIdx) .. " Terkunci"
			detSub.Text = "Kapasitas Saat Ini: " .. tostring(maxSlots) .. " Slot (" .. bagName .. ")"
			detSub.TextColor3 = Color3.fromRGB(128, 98, 64)
			detDesc.Text = "Slot ini masih terkunci! Kerjakan Misi Tas yang akan hadir di Desa Harmoni untuk mendapatkan ransel berkapasitas lebih besar."
			primaryActBtn.Visible = false
			discardBtn.Visible = false
			return
		end

		if not entry then
			selectedEntry = nil
			UITheme.SetIcon(detIconBox, "kotak", 30, UITheme.Muted)
			detIconStroke.Color = Color3.fromRGB(207, 210, 196)
			detTitle.Text = "Slot Kosong (#" .. tostring(slotIdx) .. ")"
			detSub.Text = "Tersedia untuk menyimpan ikan, panen, bibit, atau bekal"
			detSub.TextColor3 = Color3.fromRGB(101, 109, 97)
			detDesc.Text = "Tangkap ikan di Dermaga Sungai, panen kebun, atau belanja di toko desa untuk mengisi slot ini."
			primaryActBtn.Visible = false
			discardBtn.Visible = false
			return
		end

		selectedEntry = entry
		UITheme.SetIcon(detIconBox, entry.Icon, 34, entry.Tint)
		detIconStroke.Color = UITheme.Line
		detTitle.Text = entry.Name .. "  (x" .. tostring(entry.Qty) .. ")"
		detSub.Text = entry.Category .. "  •  " .. entry.Rarity
		detSub.TextColor3 = UITheme.Muted
		detDesc.Text = entry.Desc

		if entry.ActionKind == "Seed" then
			primaryActBtn.Visible = true
			primaryActBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
			primaryActBtn.Text = if selectedSeedId == entry.Id then "✓ Bibit Aktif" else "Pakai Bibit"
		elseif entry.ActionKind == "Consume" then
			primaryActBtn.Visible = true
			primaryActBtn.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
			primaryActBtn.Text = "Makan / Minum"
		else
			primaryActBtn.Visible = true
			primaryActBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
			primaryActBtn.Text = "Jual di Pasar"
		end

		discardBtn.Visible = true
		discardBtn.Text = if entry.Rarity == "SECRET" then "Buang Secret" else "Buang 1"
	end

	primaryActBtn.MouseButton1Click:Connect(function()
		if not selectedEntry then
			return
		end
		AudioController.PlaySFX("Click")
		if selectedEntry.ActionKind == "Seed" then
			selectedSeedId = selectedEntry.Id
			selectedToolIndex = 3
			refreshHotbarVisuals()
			syncLoadoutToServer()
			UIController.ShowToast({
				Title = "Bibit Dipilih: " .. selectedEntry.ShortName,
				Message = "Dekati petak tanah yang sudah dicangkul lalu tekan E untuk menanam.",
				Kind = "Success",
			})
			closeModal()
		elseif selectedEntry.ActionKind == "Consume" then
			if remotesFolder then
				local useFood = remotesFolder:FindFirstChild("UseFood")
				if useFood and useFood:IsA("RemoteEvent") then
					useFood:FireServer(selectedEntry.Id)
				end
			end
			closeModal()
		else
			UIController.ShowToast({
				Title = "Jual di Pasar Desa",
				Message = "Bawa " .. selectedEntry.Name .. " ke Pasar Desa di Alun-alun untuk dijual (" .. tostring(selectedEntry.SellPrice) .. " G/item)!",
				Kind = "Info",
			})
		end
	end)

	discardBtn.MouseButton1Click:Connect(function()
		if not selectedEntry then
			return
		end
		if selectedEntry.Rarity == "SECRET" and not confirmDiscardSecret then
			confirmDiscardSecret = true
			discardBtn.Text = "Yakin Buang?"
			return
		end
		AudioController.PlaySFX("Click")
		if remotesFolder then
			local shopAction = remotesFolder:FindFirstChild("ShopAction")
			if shopAction and shopAction:IsA("RemoteEvent") then
				shopAction:FireServer({
					Action = "DiscardItem",
					Bucket = selectedEntry.Bucket,
					Id = selectedEntry.Id,
					Qty = 1,
				})
			end
		end
		task.delay(0.18, function()
			if modalContainer.Visible then
				UIController.OpenInventory(activeFilter)
			end
		end)
	end)

	-- Grid Kotak-Kotak Scrollable (36 kotak: 1..maxSlots terbuka, selebihnya terkunci 🔒!)
	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Size = UDim2.new(1, 0, 1, -(detailH + 46))
	gridScroll.Position = UDim2.fromOffset(0, 38)
	gridScroll.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	gridScroll.BorderSizePixel = 0
	gridScroll.CanvasSize = UDim2.fromOffset(0, 0)
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.ScrollBarThickness = 5
	gridScroll.ScrollBarImageColor3 = Color3.fromRGB(168, 154, 114)
	gridScroll.Parent = rightCol
	addCorner(gridScroll, 12)
	addStroke(gridScroll, Color3.fromRGB(207, 210, 196), 1.1)
	addPadding(gridScroll, 8)

	local cellSize = if isCompact then 58 else 68
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(cellSize, cellSize)
	gridLayout.CellPadding = UDim2.fromOffset(7, 7)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridScroll

	-- Filter daftar item yg ditampilkan di kotak terbuka
	local visibleEntries: { InvEntry } = {}
	for _, e in ipairs(allEntries) do
		if activeFilter == "Semua" or e.Category == activeFilter then
			table.insert(visibleEntries, e)
		end
	end

	local firstSelectableSlot = -1
	local firstSelectableEntry: InvEntry? = nil

	for slotIdx = 1, totalDisplaySlots do
		local isLocked = slotIdx > maxSlots
		local entry: InvEntry? = if not isLocked then visibleEntries[slotIdx] else nil

		local cell = Instance.new("TextButton")
		cell.LayoutOrder = slotIdx
		cell.BorderSizePixel = 0
		cell.Text = ""
		cell.Parent = gridScroll
		addCorner(cell, 9)

		local borderCol: Color3
		if isLocked then
			cell.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
			cell.BackgroundTransparency = 0.25
			borderCol = UITheme.Line
		elseif entry then
			cell.BackgroundColor3 = Color3.fromRGB(236, 237, 228)
			cell.BackgroundTransparency = 0.02
			borderCol = UITheme.Line
		else
			cell.BackgroundColor3 = Color3.fromRGB(236, 237, 228)
			cell.BackgroundTransparency = 0.08
			borderCol = UITheme.Line
		end

		local cStroke = Instance.new("UIStroke")
		cStroke.Color = borderCol
		cStroke.Thickness = if entry and entry.Rarity == "SECRET" then 2.0 else 1.2
		cStroke.Transparency = if isLocked then 0.55 elseif entry then 0.15 else 0.45
		cStroke.Parent = cell
		slotStrokeRefs[slotIdx] = cStroke
		slotDefaultCols[slotIdx] = borderCol

		if isLocked then
			local lockIc = Instance.new("Frame")
			lockIc.Size = UDim2.fromScale(1, 1)
			lockIc.BackgroundTransparency = 1
			lockIc.Parent = cell
			UITheme.Icon(lockIc, "gembok", 18, Color3.fromRGB(178, 182, 168))
		elseif entry then
			if firstSelectableSlot == -1 then
				firstSelectableSlot = slotIdx
				firstSelectableEntry = entry
			end

			local icLbl = Instance.new("Frame")
			icLbl.Size = UDim2.new(1, 0, 0, cellSize - 24)
			icLbl.Position = UDim2.fromOffset(0, 6)
			icLbl.BackgroundTransparency = 1
			icLbl.Parent = cell
			UITheme.Icon(icLbl, entry.Icon, if isCompact then 24 else 28, entry.Tint)

			local qtyBadge = Instance.new("TextLabel")
			qtyBadge.Size = UDim2.fromOffset(26, 15)
			qtyBadge.Position = UDim2.new(1, -28, 0, 3)
			qtyBadge.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
			qtyBadge.BackgroundTransparency = 0.18
			qtyBadge.Font = Enum.Font.BuilderSansBold
			qtyBadge.TextSize = 12
			qtyBadge.TextColor3 = Color3.fromRGB(40, 47, 40)
			qtyBadge.Text = "x" .. tostring(entry.Qty)
			qtyBadge.Parent = cell
			addCorner(qtyBadge, 5)

			if entry.Rarity == "SECRET" then
				local secDot = Instance.new("TextLabel")
				secDot.Size = UDim2.fromOffset(16, 15)
				secDot.Position = UDim2.fromOffset(3, 3)
				secDot.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
				secDot.Font = Enum.Font.BuilderSansBold
				secDot.TextSize = 12
				secDot.TextColor3 = UITheme.Card
				secDot.Text = "S"
				secDot.Parent = cell
				addCorner(secDot, 5)
			end

			local shortLbl = Instance.new("TextLabel")
			shortLbl.Size = UDim2.new(1, -6, 0, 14)
			shortLbl.Position = UDim2.new(0, 3, 1, -16)
			shortLbl.BackgroundTransparency = 1
			shortLbl.Font = Enum.Font.BuilderSansMedium
			shortLbl.TextSize = 12
			shortLbl.TextTruncate = Enum.TextTruncate.AtEnd
			shortLbl.TextColor3 = Color3.fromRGB(40, 47, 40)
			shortLbl.TextXAlignment = Enum.TextXAlignment.Center
			shortLbl.Text = entry.ShortName
			shortLbl.Parent = cell
		end

		cell.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			selectInventoryEntry(slotIdx, entry, isLocked)
		end)
	end

	-- Otomatis sorot item pertama jika ada
	if firstSelectableSlot > 0 and firstSelectableEntry then
		selectInventoryEntry(firstSelectableSlot, firstSelectableEntry, false)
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
	local mFish5 = if milestones.FishHalf then "✓ 5/9 Ikan (+150G)" else "5/9 Ikan (+150G)"
	local mFish9 = if milestones.FishAll then "✓ 9/9 Ikan (+450G)" else "9/9 Ikan (+450G)"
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
					UITheme.Icon(iconBox, "ikan", 30, f.Color)
				end

				local badge = Instance.new("TextLabel")
				badge.Size = UDim2.fromOffset(82, 22)
				badge.Position = UDim2.new(1, -94, 0, 10)
				badge.BackgroundColor3 = rCol
				badge.Font = Enum.Font.BuilderSansBold
				badge.TextSize = 12
				badge.TextColor3 = Color3.fromRGB(249, 249, 244)
				badge.Text = if isSecret then "Rahasia" else f.Rarity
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
						then "Ikan legendaris misterius! Tingkatkan Joran ke Lv.2/Lv.3 di Toko Peralatan untuk peluang jauh lebih besar."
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
	local shopAction = if remotesFolder then remotesFolder:FindFirstChild("ShopAction") else nil

	if shopId == "TokoBibit" then
		local dayNum = if currentProfile then (currentProfile.Day or 1) else 1
		local hotCropId = CropConfig.Order[((math.max(1, dayNum) - 1) % #CropConfig.Order) + 1]
		local hotCrop = CropConfig.Crops[hotCropId]
		local scroll = createModalWindow(
			"Toko Bibit Desa Harmoni",
			"Primadona pasar hari ini: " .. (if hotCrop then hotCrop.DisplayName else hotCropId) .. " (+35%)"
		)
		for _, cropId in ipairs(CropConfig.Order) do
			local crop = CropConfig.Crops[cropId]
			local isHot = (cropId == hotCropId)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -12, 0, 76)
			row.BackgroundColor3 = if isHot then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(249, 249, 244)
			row.Parent = scroll
			addCorner(row, 10)
			addStroke(row, if isHot then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), if isHot then 2.2 else 1.5)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, -245, 1, -12)
			lbl.Position = UDim2.fromOffset(12, 6)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.BuilderSans
			lbl.TextSize = 15
			lbl.TextWrapped = true
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextColor3 = Color3.fromRGB(40, 47, 40)
			local hotTag = if isHot then " (+35% di pasar)" else ""
			local displaySell = if isHot then math.floor(crop.SellPrice * 1.35) else crop.SellPrice
			lbl.Text = string.format(
				"%s%s  •  bibit %d G, jual %d G\nMusim %s. %s",
				crop.DisplayName,
				hotTag,
				crop.SeedPrice,
				displaySell,
				crop.SeasonLabel,
				crop.Summary
			)
			lbl.Parent = row

			local eduBtn = Instance.new("TextButton")
			eduBtn.Size = UDim2.fromOffset(102, 36)
			eduBtn.Position = UDim2.new(1, -222, 0.5, -18)
			eduBtn.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
			eduBtn.Font = Enum.Font.BuilderSansBold
			eduBtn.TextSize = 13
			eduBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
			eduBtn.Text = "Cara Tanam"
			eduBtn.Parent = row
			addCorner(eduBtn, 8)
			eduBtn.MouseButton1Click:Connect(function()
				showCropEducationModal(cropId, "TokoBibit")
			end)

			local buyBtn = Instance.new("TextButton")
			buyBtn.Size = UDim2.fromOffset(100, 36)
			buyBtn.Position = UDim2.new(1, -112, 0.5, -18)
			buyBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
			buyBtn.Font = Enum.Font.BuilderSansBold
			buyBtn.TextSize = 14
			buyBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
			buyBtn.Text = "Beli (1x)"
			buyBtn.Parent = row
			addCorner(buyBtn, 8)
			buyBtn.MouseButton1Click:Connect(function()
				if shopAction and shopAction:IsA("RemoteEvent") then
					shopAction:FireServer({ Action = "BuySeed", Id = cropId, Qty = 1 })
				end
			end)
		end
		return
	end

	local titles = {
		TokoPeralatan = { "Toko Peralatan, Joran & Pupuk", "Upgrade Cangkul, Penyiram, & Joran Pancing (Karbon Lv.2 / Emas Lv.3) serta Pupuk Organik!" },
		TokoPestisida = { "Toko Pestisida & Obat Tanaman", "Pilih obat yang tepat untuk Hama, Bakteri, dan Penyakit Jamur!" },
		PasarDesa = { "Pasar Desa Harmoni", "Jual seluruh hasil panen & tangkapan ikanmu di sini, serta beli bekal pemulih energi!" },
	}
	local meta = titles[shopId] or { "Toko Desa", "Silakan berbelanja." }
	local scroll = createModalWindow(meta[1], meta[2])

	-- Khusus Pasar Desa: Banner Komoditas Primadona (+35%) + Hari Pasar (+25%) + tombol Jual Semua Hasil Panen
	if shopId == "PasarDesa" then
		local dayNum = if currentProfile then (currentProfile.Day or 1) else 1
		local hotCropId = CropConfig.Order[((math.max(1, dayNum) - 1) % #CropConfig.Order) + 1]
		local hotCrop = CropConfig.Crops[hotCropId]
		local isFestivalOn = (Workspace:GetAttribute("MarketFestivalActive") == true)
			or (currentProfile ~= nil and (currentProfile.HasCompletedEnding == true or (dayNum >= 5 and dayNum % 5 == 0)))
		local festMult = if isFestivalOn then 1.25 else 1.0

		if isFestivalOn then
			local festBanner = Instance.new("TextLabel")
			festBanner.Size = UDim2.new(1, -12, 0, 38)
			festBanner.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
			festBanner.Font = Enum.Font.BuilderSansBold
			festBanner.TextSize = 15
			festBanner.TextColor3 = Color3.fromRGB(101, 109, 97)
			festBanner.Text = "Hari Pasar: harga jual panen dan ikan naik 25%"
			festBanner.Parent = scroll
			addCorner(festBanner, 10)
			addStroke(festBanner, Color3.fromRGB(207, 210, 196), 1.8)
		end

		local hotBanner = Instance.new("TextLabel")
		hotBanner.Size = UDim2.new(1, -12, 0, 36)
		hotBanner.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		hotBanner.Font = Enum.Font.BuilderSansBold
		hotBanner.TextSize = 15
		hotBanner.TextColor3 = Color3.fromRGB(158, 78, 62)
		hotBanner.Text = "Tanaman Primadona Hari Ini: " .. (if hotCrop then hotCrop.DisplayName else hotCropId) .. " (+35% Harga Jual!)"
		hotBanner.Parent = scroll
		addCorner(hotBanner, 10)
		addStroke(hotBanner, Color3.fromRGB(207, 210, 196), 1.5)

		local totalVal = 0
		if currentProfile then
			for cropId, qty in pairs(currentProfile.Harvests) do
				local c = CropConfig.Crops[cropId]
				if c and qty > 0 then
					local p = if cropId == hotCropId then math.floor(c.SellPrice * 1.35 * festMult) else math.floor(c.SellPrice * festMult)
					totalVal += p * qty
				end
			end
			for cropId, qty in pairs(currentProfile.PremiumHarvests or {}) do
				local c = CropConfig.Crops[cropId]
				if c and qty > 0 then
					local mult = (if cropId == hotCropId then (1.25 * 1.35) else 1.25) * festMult
					totalVal += math.floor(c.SellPrice * mult) * qty
				end
			end
		end

		local sellBtn = Instance.new("TextButton")
		sellBtn.Size = UDim2.new(1, -12, 0, 50)
		sellBtn.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
		sellBtn.Font = Enum.Font.BuilderSansBold
		sellBtn.TextSize = 17
		sellBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		sellBtn.Text = "Jual Semua Hasil Panen (Estimasi: " .. tostring(totalVal) .. " Koin)"
		sellBtn.Parent = scroll
		addCorner(sellBtn, 12)
		sellBtn.MouseButton1Click:Connect(function()
			if shopAction and shopAction:IsA("RemoteEvent") then
				shopAction:FireServer({ Action = "SellAll" })
			end
			closeModal()
		end)

		-- Jual Ikan dari Backpack (Ikan SECRET aman otomatis kecuali dijual manual satu per satu!)
		local fishNormalVal = 0
		if currentProfile and currentProfile.Fish then
			for fishId, qty in pairs(currentProfile.Fish) do
				local f = FishConfig.Fish[fishId]
				if f and qty > 0 and f.Rarity ~= "SECRET" then
					fishNormalVal += math.floor(f.SellPrice * festMult) * qty
				end
			end
		end

		local sellFishBtn = Instance.new("TextButton")
		sellFishBtn.Size = UDim2.new(1, -12, 0, 46)
		sellFishBtn.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
		sellFishBtn.Font = Enum.Font.BuilderSansBold
		sellFishBtn.TextSize = 16
		sellFishBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		sellFishBtn.Text = "Jual Ikan Non-Secret di Backpack (" .. tostring(fishNormalVal) .. " Koin)"
		sellFishBtn.Parent = scroll
		addCorner(sellFishBtn, 12)
		sellFishBtn.MouseButton1Click:Connect(function()
			if shopAction and shopAction:IsA("RemoteEvent") then
				shopAction:FireServer({ Action = "SellAllFish", IncludeSecret = false })
			end
			closeModal()
		end)

		-- Daftar jual satuan tiap ikan di Backpack (termasuk IKAN SECRET bila ingin dijual!)
		if currentProfile and currentProfile.Fish then
			for _, fishId in ipairs(FishConfig.Order) do
				local qty = currentProfile.Fish[fishId] or 0
				local f = FishConfig.Fish[fishId]
				if f and qty > 0 then
					local isSec = (f.Rarity == "SECRET")
					local fRow = Instance.new("Frame")
					fRow.Size = UDim2.new(1, -12, 0, 50)
					fRow.BackgroundColor3 = if isSec then Color3.fromRGB(249, 249, 244) else Color3.fromRGB(232, 239, 226)
					fRow.Parent = scroll
					addCorner(fRow, 10)
					addStroke(fRow, if isSec then Color3.fromRGB(207, 210, 196) else Color3.fromRGB(207, 210, 196), 1.6)

					local fLbl = Instance.new("TextLabel")
					fLbl.Size = UDim2.new(1, -138, 1, 0)
					fLbl.Position = UDim2.fromOffset(12, 0)
					fLbl.BackgroundTransparency = 1
					fLbl.Font = Enum.Font.BuilderSansBold
					fLbl.TextSize = 15
					fLbl.TextXAlignment = Enum.TextXAlignment.Left
					fLbl.TextColor3 = if isSec then Color3.fromRGB(40, 47, 40) else Color3.fromRGB(40, 47, 40)
					fLbl.Text = f.DisplayName .. " [" .. f.Rarity .. "] x" .. tostring(qty)
					fLbl.Parent = fRow

					local fSell = Instance.new("TextButton")
					fSell.Size = UDim2.fromOffset(118, 34)
					fSell.Position = UDim2.new(1, -128, 0.5, -17)
					fSell.BackgroundColor3 = if isSec then Color3.fromRGB(92, 106, 94) else Color3.fromRGB(92, 106, 94)
					fSell.Font = Enum.Font.BuilderSansBold
					fSell.TextSize = 14
					fSell.TextColor3 = Color3.fromRGB(249, 249, 244)
					local eachFishPrice = math.floor(f.SellPrice * festMult)
					fSell.Text = "Jual 1x (+" .. tostring(eachFishPrice) .. " G)"
					fSell.Parent = fRow
					addCorner(fSell, 10)
					fSell.MouseButton1Click:Connect(function()
						if shopAction and shopAction:IsA("RemoteEvent") then
							shopAction:FireServer({ Action = "SellFish", Id = fishId })
						end
						closeModal()
					end)
				end
			end
		end

		local orderBtn = Instance.new("TextButton")
		orderBtn.Size = UDim2.new(1, -12, 0, 44)
		orderBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
		orderBtn.Font = Enum.Font.BuilderSansBold
		orderBtn.TextSize = 15
		orderBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		orderBtn.Text = "Cek Pesanan Harian Warga (Bonus Koin & Pupuk Organik!)"
		orderBtn.Parent = scroll
		addCorner(orderBtn, 12)
		orderBtn.MouseButton1Click:Connect(function()
			UIController.OpenDailyOrders()
		end)
	end

	-- Urutkan item toko rapi (upgrade Lv.2 sebelum Lv.3!)
	local sortedItems: { { Id: string, Item: any } } = {}
	for itemId, item in pairs(ShopConfig.Items) do
		if item.Shop == shopId then
			table.insert(sortedItems, { Id = itemId, Item = item })
		end
	end
	table.sort(sortedItems, function(a, b)
		if a.Item.Category ~= b.Item.Category then
			return a.Item.Category < b.Item.Category
		end
		return (a.Item.Price or 0) < (b.Item.Price or 0)
	end)

	for _, entry in ipairs(sortedItems) do
		local itemId = entry.Id
		local item = entry.Item
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Parent = scroll
		addCorner(row, 10)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1.5)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -135, 1, -10)
		lbl.Position = UDim2.fromOffset(12, 5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(40, 47, 40)
		lbl.Text = item.DisplayName .. ", " .. tostring(item.Price) .. " G\n" .. item.Description
		lbl.Parent = row

		local alreadyOwned = false
		local lockedByTier = false
		if item.Category == "Alat" and currentProfile then
			local tl = currentProfile.ToolLevels or {}
			local up = currentProfile.Upgrades or {}
			local curTier = tl[item.Upgrade] or (if up[item.Upgrade] then 2 else 1)
			local targetTier = item.Tier or 2
			local reqTier = item.RequiresTier or 1
			alreadyOwned = curTier >= targetTier
			lockedByTier = curTier < reqTier
		end

		local buyBtn = Instance.new("TextButton")
		buyBtn.Size = UDim2.fromOffset(106, 36)
		buyBtn.Position = UDim2.new(1, -118, 0.5, -18)
		buyBtn.BackgroundColor3 = if alreadyOwned
			then Color3.fromRGB(150, 154, 143)
			elseif lockedByTier then Color3.fromRGB(150, 154, 143)
			else Color3.fromRGB(78, 116, 72)
		buyBtn.Font = Enum.Font.BuilderSansBold
		buyBtn.TextSize = 13
		buyBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
		buyBtn.Text = if alreadyOwned
			then "Dimiliki ✓"
			elseif lockedByTier then ("Butuh Lv." .. tostring(item.RequiresTier or 2))
			elseif item.Category == "Alat" then ("Upgrade Lv." .. tostring(item.Tier or 2))
			else "Beli (1x)"
		buyBtn.Parent = row
		addCorner(buyBtn, 8)
		if not alreadyOwned and not lockedByTier then
			buyBtn.MouseButton1Click:Connect(function()
				if shopAction and shopAction:IsA("RemoteEvent") then
					shopAction:FireServer({ Action = "BuyItem", Id = itemId, Qty = 1 })
				end
				if item.Category == "Alat" then
					closeModal()
				end
			end)
		end
	end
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
function UIController.OpenNPCDialog(payload: { Name: string, Role: string, Lines: { string }, CanOpenQuiz: boolean?, Request: { Label: string, Ready: boolean }? })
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
	local styles: { [string]: { Accent: Color3, Icon: string } } = {
		Info = { Accent = Color3.fromRGB(112, 146, 150), Icon = "✦" },
		Success = { Accent = Color3.fromRGB(112, 158, 98), Icon = "✓" },
		Warning = { Accent = Color3.fromRGB(200, 158, 84), Icon = "!" },
		Danger = { Accent = Color3.fromRGB(190, 98, 78), Icon = "⚠" },
		Education = { Accent = Color3.fromRGB(150, 160, 112), Icon = "📖" },
	}
	local st = styles[payload.Kind] or styles.Info

	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(400, 72)
	toast.BackgroundColor3 = UITheme.Panel
	toast.BackgroundTransparency = 0.08
	toast.BorderSizePixel = 0
	toast.Parent = toastContainer
	addCorner(toast, 14)

	local ts = Instance.new("UIStroke")
	ts.Color = UITheme.OnDark
	ts.Transparency = 0.85
	ts.Thickness = 1
	ts.Parent = toast

	local tScale = Instance.new("UIScale")
	tScale.Scale = 0.90
	tScale.Parent = toast
	TweenService:Create(tScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	local badge = Instance.new("Frame")
	badge.Size = UDim2.new(0, 4, 1, -20)
	badge.Position = UDim2.fromOffset(12, 10)
	badge.BackgroundColor3 = st.Accent
	badge.BorderSizePixel = 0
	badge.Parent = toast
	addCorner(badge, 16)

	local bIcon = Instance.new("TextLabel")
	bIcon.Size = UDim2.fromScale(1, 1)
	bIcon.BackgroundTransparency = 1
	bIcon.Font = Enum.Font.BuilderSansBold
	bIcon.TextSize = 17
	bIcon.TextColor3 = Color3.fromRGB(14, 24, 20)
	bIcon.Text = ""
	bIcon.Parent = badge

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(1, -38, 0, 20)
	tLbl.Position = UDim2.fromOffset(26, 8)
	tLbl.BackgroundTransparency = 1
	tLbl.Font = Enum.Font.BuilderSansBold
	tLbl.TextSize = 16
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextColor3 = Color3.fromRGB(244, 252, 248)
	tLbl.Text = UITheme.Clean(payload.Title or "Info")
	tLbl.Parent = toast

	local mLbl = Instance.new("TextLabel")
	mLbl.Size = UDim2.new(1, -38, 0, 34)
	mLbl.Position = UDim2.fromOffset(26, 29)
	mLbl.BackgroundTransparency = 1
	mLbl.Font = Enum.Font.BuilderSans
	mLbl.TextSize = 13
	mLbl.TextWrapped = true
	mLbl.TextXAlignment = Enum.TextXAlignment.Left
	mLbl.TextYAlignment = Enum.TextYAlignment.Top
	mLbl.TextColor3 = Color3.fromRGB(206, 222, 216)
	local payloadAny: any = payload
	mLbl.Text = UITheme.Clean(payloadAny.Message or payloadAny.Body or "")
	-- Pesan panjang mendapat baris tambahan supaya tidak terpotong
	local extraLines = math.max(0, math.ceil(#mLbl.Text / 54) - 2)
	toast.Size = UDim2.fromOffset(400, 72 + extraLines * 15)
	mLbl.Size = UDim2.new(1, -38, 0, 34 + extraLines * 15)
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

	-- 1. Saldo Koin Emas + Level Petani + efek denyut halus saat koin bertambah!
	local curMoney = profile.Money or 0
	local curLv = profile.Level or 1
	moneyLbl.Text = tostring(curMoney) .. " Koin  •  Lv." .. tostring(curLv)
	if lastMoneyVal ~= nil and curMoney ~= lastMoneyVal then
		local mScale = moneyLbl:FindFirstChildOfClass("UIScale")
		if mScale then
			mScale.Scale = 1.16
			TweenService:Create(mScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		end
	end
	lastMoneyVal = curMoney

	-- 2. Bar Energi Berkilau
	local energy = math.clamp(profile.Energy or 100, 0, profile.MaxEnergy or 100)
	local maxE = math.max(1, profile.MaxEnergy or 100)
	local ratio = energy / maxE
	TweenService:Create(energyFill, TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.fromScale(ratio, 1) }):Play()
	energyLbl.Text = "Tenaga  " .. tostring(energy) .. " / " .. tostring(maxE)
	if ratio <= 0.2 then
		energyFill.BackgroundColor3 = Color3.fromRGB(112, 62, 50)
	elseif ratio <= 0.5 then
		energyFill.BackgroundColor3 = Color3.fromRGB(176, 142, 82)
	else
		energyFill.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	end

	-- 3. Panel Jurnal Misi Utama + Progress Bar Hidup!
	local qIdx = profile.ActiveQuestIndex or 1
	local totalQuests = #QuestConfig.Quests
	local quest = QuestConfig.Quests[qIdx]
	if quest then
		local cur = math.min(profile.Stats[quest.Metric] or 0, quest.Target)
		local qRatio = math.clamp(cur / math.max(1, quest.Target), 0, 1)
		if questStepBadgeLbl then
			questStepBadgeLbl.Text = "MISI " .. tostring(qIdx) .. " / " .. tostring(totalQuests)
		end
		if questRewardBadgeLbl then
			questRewardBadgeLbl.Text = "+" .. tostring(quest.RewardMoney) .. " Koin"
		end
		questTitleLbl.Text = quest.Title
		questDescLbl.Text = quest.Description
		if questProgFill then
			TweenService:Create(questProgFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(math.max(0.04, qRatio), 1),
			}):Play()
		end
		if questProgLbl then
			questProgLbl.Text = "Progres: " .. tostring(cur) .. " / " .. tostring(quest.Target)
		end
	else
		if questStepBadgeLbl then
			questStepBadgeLbl.Text = "TUNTAS"
		end
		if questRewardBadgeLbl then
			questRewardBadgeLbl.Text = "PELOPOR TANI"
		end
		questTitleLbl.Text = "Seluruh Misi Desa Harmoni Selesai!"
		questDescLbl.Text = "Selamat merawat ladang subur & menikmati suasana damai Desa Harmoni."
		if questProgFill then
			questProgFill.Size = UDim2.fromScale(1, 1)
		end
		if questProgLbl then
			questProgLbl.Text = "100% Selesai"
		end
	end

	-- 4. Perbarui badge Hari di kartu cuaca
	if weatherDayBadgeLbl then
		weatherDayBadgeLbl.Text = "HARI " .. tostring(profile.Day or 1)
	end
end

-- Panduan Kontrol 1 halaman (juga dibuka otomatis setelah prolog selesai)
function UIController.OpenControlsGuide()
	local scroll = createModalWindow(
		"Panduan Bermain",
		"Ringkasan kontrol, dapat dibuka kembali kapan saja lewat tombol Panduan."
	)
	local rows = {
		"Gerak: W A S D  •  Lompat: Space  •  Lari: tahan Shift",
		"Menu: tekan N, atau tombol Menu di kiri. Jendela ditutup dengan N, X, atau Backspace. Pesan yang terlewat bisa dibaca lagi di Jurnal (J).",
		"Mode Layar Bersih: klik tombol Bersih di kanan atas (atau tekan tombol V) untuk menyembunyikan tampilan HUD saat bermain.",
		"Interaksi (warga, toko, kotoran gubuk, peti, kebun, kasur): tekan E",
		"Alat Tani (1–5): tekan angka untuk memilih alat, tekan angka yang sama lagi (atau Q) agar tangan kembali kosong.",
		"Alur Awal: dari Kebun Riset susuri jalan berkabut, sapa TANIRO, telusuri hutan belantara & bersihkan 5 kotoran Gubuk Tua, ambil sarung tangan, menuju Desa Harmoni.",
		"Bertani: Cangkul, Tanam, Siram, (Pupuk), Panen, Jual di Pasar Desa.",
		"Tanaman Sakit: dekati petak, tekan E, lalu pilih obat yang sesuai dengan gejalanya.",
		"Periksa Daun & Tanah: dekati petak lalu tekan R. Cari gejala sejak awal, lihat kesuburan, & ganti keluarga tanaman tiap selesai panen.",
		"Warga bertanda seru minta diantarkan hasil panen atau ikan. Ajak bicara, lalu tekan Berikan.",
		"Sepeda: dekati lalu tekan E • W/S kayuh • A/D belok • Space turun • H bunyikan bel.",
	}
	for _, text in ipairs(rows) do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -12, 0, 46)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Font = Enum.Font.BuilderSans
		row.TextSize = 16
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.fromRGB(40, 47, 40)
		row.Text = text
		row.Parent = scroll
		addCorner(row, 8)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1)
		addPadding(row, 8)
	end

	local okBtn = Instance.new("TextButton")
	okBtn.Size = UDim2.new(1, -12, 0, 44)
	okBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	okBtn.Font = Enum.Font.BuilderSansBold
	okBtn.TextSize = 16
	okBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	okBtn.Text = "Mengerti, Mulai Bertani!"
	okBtn.Parent = scroll
	addCorner(okBtn, 10)
	okBtn.MouseButton1Click:Connect(closeModal)
end

-- Modal Diagnosa Tanaman Sakit: pemain memilih sendiri obat yang tepat (edukatif!)
function UIController.OpenDiagnosis(payload: any)
	local scroll = createModalWindow(
		"Diagnosa: " .. tostring(payload.CropName) .. " terserang " .. tostring(payload.DiseaseName),
		"Kategori: " .. tostring(payload.Category) .. "  •  Kesehatan tanaman: " .. tostring(payload.Health) .. "%"
	)

	local symptomCard = Instance.new("TextLabel")
	symptomCard.Size = UDim2.new(1, -12, 0, 76)
	symptomCard.BackgroundColor3 = Color3.fromRGB(246, 234, 228)
	symptomCard.Font = Enum.Font.BuilderSans
	symptomCard.TextSize = 16
	symptomCard.TextWrapped = true
	symptomCard.TextXAlignment = Enum.TextXAlignment.Left
	symptomCard.TextColor3 = Color3.fromRGB(158, 78, 62)
	symptomCard.Text = "Gejala: " .. tostring(payload.Symptom) .. "\n Segera obati! Kesehatan terus menurun, dan salah obat mengurangi 20%."
	symptomCard.Parent = scroll
	addCorner(symptomCard, 10)
	addStroke(symptomCard, Color3.fromRGB(207, 210, 196), 1.5)
	addPadding(symptomCard, 10)

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -12, 0, 26)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.BuilderSansBold
	hint.TextSize = 16
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextColor3 = Color3.fromRGB(62, 94, 58)
	hint.Text = "Pilih obat yang paling tepat:"
	hint.Parent = scroll

	for _, cure in ipairs(payload.Cures or {}) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 66)
		row.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		row.Parent = scroll
		addCorner(row, 10)
		addStroke(row, Color3.fromRGB(207, 210, 196), 1.5)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -150, 1, -10)
		lbl.Position = UDim2.fromOffset(12, 5)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSans
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = Color3.fromRGB(40, 47, 40)
		lbl.Text = tostring(cure.Name) .. "  (Stok: " .. tostring(cure.Count) .. ")\n" .. tostring(cure.Description)
		lbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(122, 38)
		btn.Position = UDim2.new(1, -134, 0.5, -19)
		btn.Font = Enum.Font.BuilderSansBold
		btn.TextSize = 14
		btn.TextColor3 = Color3.fromRGB(249, 249, 244)
		btn.Parent = row
		addCorner(btn, 8)
		if cure.Count > 0 then
			btn.Text = "Gunakan"
			btn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
			btn.MouseButton1Click:Connect(function()
				if remotesFolder then
					local apply = remotesFolder:FindFirstChild("ApplyCure")
					if apply and apply:IsA("RemoteEvent") then
						apply:FireServer(payload.PlotId, cure.Id)
					end
				end
				closeModal()
			end)
		else
			btn.Text = "Habis"
			btn.BackgroundColor3 = Color3.fromRGB(150, 154, 143)
			btn.Active = false
		end
	end
end

-- Transisi tidur: layar gelap lembut -> "Hari ke-N dimulai"
function UIController.PlaySleepTransition(payload: any)
	task.spawn(function()
		local gui = Instance.new("ScreenGui")
		gui.Name = "SleepTransitionGui"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 90
		gui.Parent = playerGui

		local fade = Instance.new("Frame")
		fade.Size = UDim2.fromScale(1, 1)
		fade.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
		fade.BackgroundTransparency = 1
		fade.BorderSizePixel = 0
		fade.Parent = gui

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.BuilderSansBold
		label.TextSize = 31
		label.TextColor3 = Color3.fromRGB(255, 244, 214)
		label.TextTransparency = 1
		label.TextWrapped = true
		label.Text = "Beristirahat di Gubuk Petani Tua..."
		label.Parent = fade

		TweenService:Create(fade, TweenInfo.new(0.9), { BackgroundTransparency = 0 }):Play()
		TweenService:Create(label, TweenInfo.new(0.9), { TextTransparency = 0 }):Play()
		task.wait(1.9)

		label.Text = "Hari ke-" .. tostring(payload.Day) .. " dimulai!\n" .. tostring(payload.Grown or 0) .. " tanaman tumbuh semalam"
		task.wait(2.1)

		TweenService:Create(fade, TweenInfo.new(1.1), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, TweenInfo.new(1.1), { TextTransparency = 1 }):Play()
		task.wait(1.2)
		gui:Destroy()
	end)
end

-- Loading Screen Transisi Alam Lain — Gaya Sinematik Widescreen Bab Cerita (Letterbox + Camera Blur + Minimalist Bottom Progress!)
function UIController.PlayRealmTransition(payload: any)
	task.spawn(function()
		local existing = playerGui:FindFirstChild("RealmTransitionGui")
		if existing then
			existing:Destroy()
		end
		local oldBlur = Lighting:FindFirstChild("RealmTransitionBlur")
		if oldBlur then
			oldBlur:Destroy()
		end

		local blur = Instance.new("BlurEffect")
		blur.Name = "RealmTransitionBlur"
		blur.Size = 0
		blur.Parent = Lighting

		local gui = Instance.new("ScreenGui")
		gui.Name = "RealmTransitionGui"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 95
		gui.Parent = playerGui

		-- Latar sinematik hangat-gelap penuh (tanpa kotak kartu atau lingkaran besar di tengah!)
		local backdrop = Instance.new("Frame")
		backdrop.Size = UDim2.fromScale(1, 1)
		backdrop.BackgroundColor3 = Color3.fromRGB(15, 16, 14)
		backdrop.BackgroundTransparency = 1
		backdrop.BorderSizePixel = 0
		backdrop.ZIndex = 1
		backdrop.Parent = gui

		local bgGrad = Instance.new("UIGradient")
		bgGrad.Rotation = 90
		bgGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromRGB(12, 14, 15)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(22, 26, 23)),
			ColorSequenceKeypoint.new(1.0, Color3.fromRGB(14, 16, 14)),
		})
		bgGrad.Parent = backdrop

		-- Bar sinematik atas & bawah (Widescreen Cinema Letterbox) yang meluncur halus
		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 62)
		topBar.Position = UDim2.fromOffset(0, -64)
		topBar.BackgroundColor3 = Color3.fromRGB(7, 8, 7)
		topBar.BorderSizePixel = 0
		topBar.ZIndex = 6
		topBar.Parent = gui

		local bottomBar = Instance.new("Frame")
		bottomBar.Size = UDim2.new(1, 0, 0, 62)
		bottomBar.Position = UDim2.new(0, 0, 1, 2)
		bottomBar.BackgroundColor3 = Color3.fromRGB(7, 8, 7)
		bottomBar.BorderSizePixel = 0
		bottomBar.ZIndex = 6
		bottomBar.Parent = gui

		-- Emblem bintang kompas minimalis berputar lembut di atas judul bab
		local emblemHolder = Instance.new("Frame")
		emblemHolder.Size = UDim2.fromOffset(36, 36)
		emblemHolder.Position = UDim2.new(0.5, 0, 0.36, 0)
		emblemHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		emblemHolder.BackgroundTransparency = 1
		emblemHolder.ZIndex = 4
		emblemHolder.Parent = gui

		local needleV = Instance.new("Frame")
		needleV.Size = UDim2.fromOffset(1, 30)
		needleV.Position = UDim2.fromScale(0.5, 0.5)
		needleV.AnchorPoint = Vector2.new(0.5, 0.5)
		needleV.BackgroundColor3 = Color3.fromRGB(218, 192, 134)
		needleV.BackgroundTransparency = 1
		needleV.BorderSizePixel = 0
		needleV.ZIndex = 4
		needleV.Parent = emblemHolder

		local needleH = Instance.new("Frame")
		needleH.Size = UDim2.fromOffset(30, 1)
		needleH.Position = UDim2.fromScale(0.5, 0.5)
		needleH.AnchorPoint = Vector2.new(0.5, 0.5)
		needleH.BackgroundColor3 = Color3.fromRGB(218, 192, 134)
		needleH.BackgroundTransparency = 1
		needleH.BorderSizePixel = 0
		needleH.ZIndex = 4
		needleH.Parent = emblemHolder

		local emblemCore = Instance.new("Frame")
		emblemCore.Size = UDim2.fromOffset(7, 7)
		emblemCore.Position = UDim2.fromScale(0.5, 0.5)
		emblemCore.AnchorPoint = Vector2.new(0.5, 0.5)
		emblemCore.Rotation = 45
		emblemCore.BackgroundColor3 = Color3.fromRGB(244, 222, 162)
		emblemCore.BackgroundTransparency = 1
		emblemCore.BorderSizePixel = 0
		emblemCore.ZIndex = 5
		emblemCore.Parent = emblemHolder

		-- Tipografi Editorial Bab Cerita (tanpa kotak latar di tengah)
		local chapterLbl = Instance.new("TextLabel")
		chapterLbl.Size = UDim2.new(0.8, 0, 0, 22)
		chapterLbl.Position = UDim2.new(0.5, 0, 0.42, 0)
		chapterLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		chapterLbl.BackgroundTransparency = 1
		chapterLbl.Font = Enum.Font.BuilderSansBold
		chapterLbl.TextSize = 14
		chapterLbl.TextColor3 = Color3.fromRGB(196, 176, 128)
		chapterLbl.TextTransparency = 1
		chapterLbl.Text = "BAB I  ,   PERJALANAN KE SEBERANG KABUT"
		chapterLbl.ZIndex = 4
		chapterLbl.Parent = gui

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(0.84, 0, 0, 52)
		titleLbl.Position = UDim2.new(0.5, 0, 0.48, 0)
		titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.BuilderSansBold
		titleLbl.TextSize = 40
		titleLbl.TextColor3 = Color3.fromRGB(250, 244, 228)
		titleLbl.TextTransparency = 1
		titleLbl.Text = tostring(payload.Title or "Hujan & Kabut Sore")
		titleLbl.ZIndex = 4
		titleLbl.Parent = gui

		local hairline = Instance.new("Frame")
		hairline.Size = UDim2.fromOffset(180, 1)
		hairline.Position = UDim2.new(0.5, 0, 0.535, 0)
		hairline.AnchorPoint = Vector2.new(0.5, 0.5)
		hairline.BackgroundColor3 = Color3.fromRGB(184, 162, 114)
		hairline.BackgroundTransparency = 1
		hairline.BorderSizePixel = 0
		hairline.ZIndex = 4
		hairline.Parent = gui

		local quoteLbl = Instance.new("TextLabel")
		quoteLbl.Size = UDim2.new(1, -40, 0, 54)
		local quoteLimit = Instance.new("UISizeConstraint")
		quoteLimit.MaxSize = Vector2.new(640, 54)
		quoteLimit.Parent = quoteLbl
		quoteLbl.Position = UDim2.new(0.5, 0, 0.59, 0)
		quoteLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		quoteLbl.BackgroundTransparency = 1
		quoteLbl.Font = Enum.Font.BuilderSansBold
		quoteLbl.TextSize = 17
		quoteLbl.TextWrapped = true
		quoteLbl.TextColor3 = Color3.fromRGB(214, 212, 202)
		quoteLbl.TextTransparency = 1
		quoteLbl.Text = tostring(payload.Subtitle or "Langkah pulang terasa semakin berat di tengah kabut... kelopak matamu berkedip sejenak.")
		quoteLbl.ZIndex = 4
		quoteLbl.Parent = gui

		-- Area Loading Minimalis di Tepi Bawah Layar (gaya RPG modern: teks tujuan di kiri, persentase di kanan, garis tipis 3px!)
		local destLbl = Instance.new("TextLabel")
		destLbl.Size = UDim2.new(0.65, 0, 0, 22)
		destLbl.Position = UDim2.new(0.07, 0, 1, -112)
		destLbl.BackgroundTransparency = 1
		destLbl.Font = Enum.Font.BuilderSansBold
		destLbl.TextSize = 15
		destLbl.TextXAlignment = Enum.TextXAlignment.Left
		destLbl.TextColor3 = Color3.fromRGB(236, 226, 202)
		destLbl.TextTransparency = 1
		destLbl.Text = "Menuju  •  Jalanan Hutan & Gubuk Petani Tua"
		destLbl.ZIndex = 7
		destLbl.Parent = gui

		local hintLbl = Instance.new("TextLabel")
		hintLbl.Size = UDim2.new(0.68, 0, 0, 18)
		hintLbl.Position = UDim2.new(0.07, 0, 1, -90)
		hintLbl.BackgroundTransparency = 1
		hintLbl.Font = Enum.Font.BuilderSans
		hintLbl.TextSize = 15
		hintLbl.TextXAlignment = Enum.TextXAlignment.Left
		hintLbl.TextColor3 = Color3.fromRGB(164, 168, 158)
		hintLbl.TextTransparency = 1
		hintLbl.Text = "Sapa TANIRO di tepi jalan hutan, lalu bersihkan Gubuk Tua untuk mengambil sarung tangan."
		hintLbl.ZIndex = 7
		hintLbl.Parent = gui

		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.fromOffset(90, 28)
		pctLbl.Position = UDim2.new(0.93, -90, 1, -108)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Font = Enum.Font.BuilderSansBold
		pctLbl.TextSize = 22
		pctLbl.TextXAlignment = Enum.TextXAlignment.Right
		pctLbl.TextColor3 = Color3.fromRGB(236, 208, 140)
		pctLbl.TextTransparency = 1
		pctLbl.Text = "0%"
		pctLbl.ZIndex = 7
		pctLbl.Parent = gui

		local lineTrack = Instance.new("Frame")
		lineTrack.Size = UDim2.new(0.86, 0, 0, 3)
		lineTrack.Position = UDim2.new(0.07, 0, 1, -68)
		lineTrack.BackgroundColor3 = Color3.fromRGB(48, 52, 46)
		lineTrack.BackgroundTransparency = 1
		lineTrack.BorderSizePixel = 0
		lineTrack.ZIndex = 7
		lineTrack.Parent = gui
		addCorner(lineTrack, 2)

		local lineFill = Instance.new("Frame")
		lineFill.Size = UDim2.fromScale(0.02, 1)
		lineFill.BackgroundColor3 = Color3.fromRGB(234, 204, 134)
		lineFill.BackgroundTransparency = 1
		lineFill.BorderSizePixel = 0
		lineFill.ZIndex = 8
		lineFill.Parent = lineTrack
		addCorner(lineFill, 2)

		-- Update angka persentase secara halus mengikuti lebar garis
		local running = true
		task.spawn(function()
			while running and lineFill.Parent do
				local pct = math.clamp(math.floor(lineFill.Size.X.Scale * 100 + 0.5), 0, 100)
				pctLbl.Text = tostring(pct) .. "%"
				emblemHolder.Rotation = (emblemHolder.Rotation + 0.8) % 360
				task.wait(0.03)
			end
		end)

		-- 1. Blur kamera naik + letterbox masuk + layar bab cerita muncul lembut
		TweenService:Create(blur, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = 22 }):Play()
		TweenService:Create(topBar, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
		TweenService:Create(bottomBar, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 1, -62) }):Play()
		TweenService:Create(backdrop, TweenInfo.new(0.6), { BackgroundTransparency = 0 }):Play()
		task.wait(0.45)

		TweenService:Create(needleV, TweenInfo.new(0.45), { BackgroundTransparency = 0.25 }):Play()
		TweenService:Create(needleH, TweenInfo.new(0.45), { BackgroundTransparency = 0.25 }):Play()
		TweenService:Create(emblemCore, TweenInfo.new(0.45), { BackgroundTransparency = 0.05 }):Play()
		TweenService:Create(chapterLbl, TweenInfo.new(0.45), { TextTransparency = 0 }):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
		TweenService:Create(hairline, TweenInfo.new(0.5), { BackgroundTransparency = 0.35 }):Play()
		TweenService:Create(quoteLbl, TweenInfo.new(0.55), { TextTransparency = 0 }):Play()
		TweenService:Create(destLbl, TweenInfo.new(0.45), { TextTransparency = 0 }):Play()
		TweenService:Create(hintLbl, TweenInfo.new(0.5), { TextTransparency = 0 }):Play()
		TweenService:Create(pctLbl, TweenInfo.new(0.45), { TextTransparency = 0 }):Play()
		TweenService:Create(lineTrack, TweenInfo.new(0.45), { BackgroundTransparency = 0.2 }):Play()
		TweenService:Create(lineFill, TweenInfo.new(0.45), { BackgroundTransparency = 0 }):Play()

		-- 2. Kemajuan loading 0% -> 60% -> pergantian judul tempat baru -> 100%
		TweenService:Create(lineFill, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.60, 1) }):Play()
		task.wait(1.15)

		TweenService:Create(titleLbl, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
		TweenService:Create(quoteLbl, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
		task.wait(0.22)
		titleLbl.Text = "Rimba Selatan Desa Harmoni"
		quoteLbl.Text = "Suara hujan menghilang, berganti semilir angin hutan dan cahaya hangat di sela pepohonan."
		TweenService:Create(titleLbl, TweenInfo.new(0.32), { TextTransparency = 0 }):Play()
		TweenService:Create(quoteLbl, TweenInfo.new(0.32), { TextTransparency = 0 }):Play()

		TweenService:Create(lineFill, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Size = UDim2.fromScale(1.0, 1) }):Play()
		task.wait(1.15)
		pctLbl.Text = "100%"
		task.wait(0.35)

		-- 3. Buka tirai sinematik: teks menghilang -> latar & blur pudar -> letterbox bergeser keluar layar!
		running = false
		TweenService:Create(needleV, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(needleH, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(emblemCore, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(chapterLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(titleLbl, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(hairline, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(quoteLbl, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(destLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(hintLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(pctLbl, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
		TweenService:Create(lineTrack, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(lineFill, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
		task.wait(0.25)

		TweenService:Create(backdrop, TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(blur, TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = 0 }):Play()
		TweenService:Create(topBar, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.fromOffset(0, -64) }):Play()
		TweenService:Create(bottomBar, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.new(0, 0, 1, 2) }):Play()
		task.wait(0.9)
		blur:Destroy()
		gui:Destroy()
	end)
end

local isRidingVespa = false

local function honkVespa()
	if not isRidingVespa then
		return
	end
	UIController.ShowToast({
		Title = "Kring, kring!",
		Message = "Bel kuningan Sepeda Desa berdering, santai bersepeda melintasi hutan & pegunungan!",
		Kind = "Info",
	})
end

function UIController.UpdateVespaHUD(riding: boolean, speedKmh: number)
	isRidingVespa = riding
	if not vespaCard then
		return
	end
	vespaCard.Visible = riding and (playerGui:GetAttribute("HideAllHUD") ~= true)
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
	local phaseSuffix = if info.TimePhase then (" • " .. info.TimePhase) else ""
	weatherTitleLbl.Text = info.DisplayName .. phaseSuffix
	if weatherDayBadgeLbl then
		local dayNum = if currentProfile then (currentProfile.Day or 1) else 1
		weatherDayBadgeLbl.Text = "HARI " .. tostring(dayNum)
	end
	weatherDescLbl.Text = info.Description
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
	table.clear(hotbarButtons)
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
	local isQuestFolded = false
	local openPhotoModeFn: (() -> ())? = nil
	local closePhotoModeFn: (() -> ())? = nil

	-- === 1. KIRI ATAS: KARTU TUGAS TENANG & ELEGAN (STUDIO GHIBLI MATTE DARK-SAGE) ===
	local questCard = Instance.new("Frame")
	questCard.Size = UDim2.fromOffset(262, 108)
	questCard.Position = UDim2.fromOffset(12, 10)
	questCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	questCard.BackgroundTransparency = 0.16
	questCard.ClipsDescendants = true
	questCard.BorderSizePixel = 0
	questCard.Parent = mainGui
	attachResponsiveScale(questCard)
	addCorner(questCard, 14)
	addGlassStroke(questCard, Color3.fromRGB(190, 196, 178), 0.50, 1.2)
	table.insert(hideablePanels, questCard)

	local stepBadge = Instance.new("Frame")
	stepBadge.Size = UDim2.fromOffset(88, 20)
	stepBadge.Position = UDim2.fromOffset(10, 8)
	stepBadge.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	stepBadge.BorderSizePixel = 0
	stepBadge.Parent = questCard
	addCorner(stepBadge, 10)

	questStepBadgeLbl = Instance.new("TextLabel")
	questStepBadgeLbl.Size = UDim2.fromScale(1, 1)
	questStepBadgeLbl.BackgroundTransparency = 1
	questStepBadgeLbl.Font = Enum.Font.BuilderSansBold
	questStepBadgeLbl.TextSize = 12
	questStepBadgeLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	questStepBadgeLbl.Text = "MISI 1 / 10"
	questStepBadgeLbl.Parent = stepBadge

	local rewardBadge = Instance.new("Frame")
	rewardBadge.Size = UDim2.fromOffset(78, 20)
	rewardBadge.Position = UDim2.new(1, -118, 0, 8)
	rewardBadge.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
	rewardBadge.BorderSizePixel = 0
	rewardBadge.Parent = questCard
	addCorner(rewardBadge, 10)
	addGlassStroke(rewardBadge, Color3.fromRGB(190, 196, 178), 0.35, 1)

	questRewardBadgeLbl = Instance.new("TextLabel")
	questRewardBadgeLbl.Size = UDim2.fromScale(1, 1)
	questRewardBadgeLbl.BackgroundTransparency = 1
	questRewardBadgeLbl.Font = Enum.Font.BuilderSansBold
	questRewardBadgeLbl.TextSize = 12
	questRewardBadgeLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
	questRewardBadgeLbl.Text = "+70 Koin"
	questRewardBadgeLbl.Parent = rewardBadge

	local foldQuestBtn = Instance.new("TextButton")
	foldQuestBtn.Size = UDim2.fromOffset(24, 22)
	foldQuestBtn.Position = UDim2.new(1, -34, 0, 7)
	foldQuestBtn.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
	foldQuestBtn.Font = Enum.Font.BuilderSansBold
	foldQuestBtn.TextSize = 13
	foldQuestBtn.TextColor3 = Color3.fromRGB(238, 240, 231)
	foldQuestBtn.Text = "–"
	foldQuestBtn.Parent = questCard
	addCorner(foldQuestBtn, 11)

	questTitleLbl = Instance.new("TextLabel")
	questTitleLbl.Size = UDim2.new(1, -20, 0, 20)
	questTitleLbl.Position = UDim2.fromOffset(10, 32)
	questTitleLbl.BackgroundTransparency = 1
	questTitleLbl.Font = Enum.Font.BuilderSansBold
	questTitleLbl.TextSize = 15
	questTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	questTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	questTitleLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	questTitleLbl.Text = "Riset Lapangan Kampus"
	questTitleLbl.Parent = questCard

	questDescLbl = Instance.new("TextLabel")
	questDescLbl.Size = UDim2.new(1, -20, 0, 32)
	questDescLbl.Position = UDim2.fromOffset(10, 52)
	questDescLbl.BackgroundTransparency = 1
	questDescLbl.Font = Enum.Font.BuilderSans
	questDescLbl.TextSize = 13
	questDescLbl.TextWrapped = true
	questDescLbl.TextXAlignment = Enum.TextXAlignment.Left
	questDescLbl.TextYAlignment = Enum.TextYAlignment.Top
	questDescLbl.TextColor3 = Color3.fromRGB(182, 190, 176)
	questDescLbl.Text = "Menyiapkan tugas..."
	questDescLbl.Parent = questCard

	local qBarTrack = Instance.new("Frame")
	qBarTrack.Size = UDim2.new(1, -20, 0, 13)
	qBarTrack.Position = UDim2.fromOffset(10, 88)
	qBarTrack.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
	qBarTrack.BorderSizePixel = 0
	qBarTrack.Parent = questCard
	addCorner(qBarTrack, 6)

	questProgFill = Instance.new("Frame")
	questProgFill.Size = UDim2.fromScale(0.06, 1)
	questProgFill.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	questProgFill.BorderSizePixel = 0
	questProgFill.Parent = qBarTrack
	addCorner(questProgFill, 6)

	questProgLbl = Instance.new("TextLabel")
	questProgLbl.Size = UDim2.fromScale(1, 1)
	questProgLbl.BackgroundTransparency = 1
	questProgLbl.Font = Enum.Font.BuilderSansBold
	questProgLbl.TextSize = 12
	questProgLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	questProgLbl.Text = "Progres: 0 / 3"
	questProgLbl.Parent = qBarTrack

	-- === 2. KIRI: 2 KAPSUL KACA TENANG ("Menu" + "Lari") ===
	local leftActionRow = Instance.new("Frame")
	leftActionRow.Size = UDim2.fromOffset(262, 36)
	leftActionRow.Position = UDim2.fromOffset(12, 124)
	leftActionRow.BackgroundTransparency = 1
	leftActionRow.Parent = mainGui
	attachResponsiveScale(leftActionRow)
	table.insert(hideablePanels, leftActionRow)

	local menuToggleCard = Instance.new("Frame")
	menuToggleCard.Size = UDim2.fromOffset(128, 36)
	menuToggleCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	menuToggleCard.BackgroundTransparency = 0.14
	menuToggleCard.ClipsDescendants = true
	menuToggleCard.BorderSizePixel = 0
	menuToggleCard.Parent = leftActionRow
	addCorner(menuToggleCard, 12)
	addGlassStroke(menuToggleCard, Color3.fromRGB(190, 196, 178), 0.44, 1.2)

	local menuToggleLbl = Instance.new("TextLabel")
	menuToggleLbl.Size = UDim2.fromScale(1, 1)
	menuToggleLbl.BackgroundTransparency = 1
	menuToggleLbl.Font = Enum.Font.BuilderSansBold
	menuToggleLbl.TextSize = 14
	menuToggleLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	menuToggleLbl.Text = if UserInputService.KeyboardEnabled then "Menu [N]" else "Menu"
	menuToggleLbl.Parent = menuToggleCard

	local menuToggleBtn = Instance.new("TextButton")
	menuToggleBtn.Size = UDim2.fromScale(1, 1)
	menuToggleBtn.BackgroundTransparency = 1
	menuToggleBtn.Text = ""
	menuToggleBtn.Parent = menuToggleCard
	attachInteractiveFeel(menuToggleBtn, menuToggleCard, 1.03)

	local sprintCard = Instance.new("Frame")
	sprintCard.Size = UDim2.fromOffset(126, 36)
	sprintCard.Position = UDim2.fromOffset(136, 0)
	sprintCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	sprintCard.BackgroundTransparency = 0.14
	sprintCard.ClipsDescendants = true
	sprintCard.BorderSizePixel = 0
	sprintCard.Parent = leftActionRow
	addCorner(sprintCard, 12)
	local sprintStroke = addGlassStroke(sprintCard, Color3.fromRGB(190, 196, 178), 0.48, 1.2)

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.fromScale(1, 1)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.BuilderSansBold
	sLbl.TextSize = 14
	sLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	sLbl.Text = "Lari [Shift]"
	sLbl.Parent = sprintCard
	sprintLabelRef = sLbl

	local function setSprintState(enabled: boolean)
		isSprinting = enabled
		sprintCard.BackgroundColor3 = if enabled then Color3.fromRGB(66, 92, 62) else Color3.fromRGB(29, 36, 30)
		sprintStroke.Color = if enabled then Color3.fromRGB(190, 196, 178) else Color3.fromRGB(190, 196, 178)
		sprintStroke.Transparency = if enabled then 0.5 else 0.78
		if sprintLabelRef then
			sprintLabelRef.Text = if enabled then "Lari Aktif" else "Lari [Shift]"
			sprintLabelRef.TextColor3 = if enabled then Color3.fromRGB(238, 240, 231) else Color3.fromRGB(238, 240, 231)
		end
		if remotesFolder then
			local sprintRemote = remotesFolder:FindFirstChild("ToggleSprint")
			if sprintRemote and sprintRemote:IsA("RemoteEvent") then
				sprintRemote:FireServer(enabled)
			end
		end
	end

	sprintBtn = Instance.new("TextButton")
	sprintBtn.Size = UDim2.fromScale(1, 1)
	sprintBtn.BackgroundTransparency = 1
	sprintBtn.Text = ""
	sprintBtn.Parent = sprintCard
	attachInteractiveFeel(sprintBtn, sprintCard, 1.03)
	sprintBtn.MouseButton1Click:Connect(function()
		AudioController.PlaySFX("Click")
		setSprintState(not isSprinting)
	end)

	-- Modal Grid "MENU UTAMA" — Estetika Kertas Hangat & Ikon Warna Alam (Rapi, Elegan, Ramah HP!)
	local function openKidFriendlyMainMenu()
		AudioController.PlaySFX("Click")
		local scroll = createModalWindow(
			"Menu",
			"Desa Harmoni"
		)

		local gridHost = Instance.new("Frame")
		gridHost.Size = UDim2.new(1, -6, 0, 0)
		gridHost.AutomaticSize = Enum.AutomaticSize.Y
		gridHost.BackgroundTransparency = 1
		gridHost.Parent = scroll

		local cam = Workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local tileW = if vp.X < 620 then 138 else 190

		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(tileW, 62)
		grid.CellPadding = UDim2.fromOffset(8, 8)
		grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = gridHost

		local menuItems = {
			{ Title = "Tas Bekal", Sub = "Ikan, panen & bibit", Action = function() UIController.OpenInventory() end },
			{ Title = "Koleksi", Sub = "Ikan & tanaman", Action = function() UIController.OpenCollectionIndex("Ikan") end },
			{ Title = "Peta Desa", Sub = "Lihat lokasi [M]", Action = function()
				closeModal()
				if toggleMinimapFn then
					toggleMinimapFn()
				end
			end },
			{ Title = "Mode Foto", Sub = "Kartu pos desa [P]", Action = function()
				closeModal()
				if openPhotoModeFn then
					openPhotoModeFn()
				end
			end },
			{ Title = "Lencana", Sub = "Hadiah & target", Action = function() UIController.OpenAchievements() end },
			{ Title = "Sepeda", Sub = "Naik di desa", Action = function()
				closeModal()
				if remotesFolder then
					local summon = remotesFolder:FindFirstChild("SummonMotor")
					if summon and summon:IsA("RemoteEvent") then summon:FireServer() end
				end
			end },
			{ Title = "Panah Arah", Sub = "Bantu cari jalan", Action = function()
				closeModal()
				local nowOn = WaypointController.ToggleGPS()
				UIController.ShowToast({
					Title = if nowOn then "Panah Arah Aktif" else "Panah Arah Mati",
					Message = if nowOn then "Ikuti panah arah di atas untuk menemukan tujuan tugasmu." else "Panah arah disembunyikan.",
					Kind = "Info",
				})
			end },
			{ Title = "Pesanan Lv.5", Sub = "Kirim hasil tani", Action = function() UIController.OpenDailyOrders() end },
			{ Title = "Jurnal Tani", Sub = "Catatan kebun [J]", Action = function() UIController.OpenAgronomyJournal() end },
			{ Title = "Ke Gubuk", Sub = "Pulang istirahat", Action = function()
				closeModal()
				if remotesFolder then
					local tp = remotesFolder:FindFirstChild("TeleportHome")
					if tp and tp:IsA("RemoteEvent") then tp:FireServer() end
				end
			end },
			{ Title = "Kitab Tani", Sub = "Belajar bertani", Action = function() UIController.OpenEducationBook() end },
			{ Title = "Sertifikat", Sub = "Piagam PKM", Action = function() UIController.OpenPKMCertificate() end },
			{ Title = "Pengaturan", Sub = "Suara & grafis", Action = function() UIController.OpenSettings() end },
		}

		for idx, item in ipairs(menuItems) do
			local tile = Instance.new("TextButton")
			tile.LayoutOrder = idx
			tile.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
			tile.BorderSizePixel = 0
			tile.Text = ""
			tile.Parent = gridHost
			addCorner(tile, 14)
			addStroke(tile, Color3.fromRGB(207, 210, 196), 1.4)
			attachInteractiveFeel(tile, nil, 1.03)

			local tL = Instance.new("TextLabel")
			tL.Size = UDim2.new(1, -28, 0, 22)
			tL.Position = UDim2.fromOffset(14, 10)
			tL.BackgroundTransparency = 1
			tL.Font = Enum.Font.BuilderSansBold
			tL.TextSize = 16
			tL.TextXAlignment = Enum.TextXAlignment.Left
			tL.TextTruncate = Enum.TextTruncate.AtEnd
			tL.TextColor3 = Color3.fromRGB(40, 47, 40)
			tL.Text = item.Title
			tL.Parent = tile

			local sL = Instance.new("TextLabel")
			sL.Size = UDim2.new(1, -28, 0, 18)
			sL.Position = UDim2.fromOffset(14, 32)
			sL.BackgroundTransparency = 1
			sL.Font = Enum.Font.BuilderSans
			sL.TextSize = 13
			sL.TextXAlignment = Enum.TextXAlignment.Left
			sL.TextTruncate = Enum.TextTruncate.AtEnd
			sL.TextColor3 = Color3.fromRGB(101, 109, 97)
			sL.Text = item.Sub
			sL.Parent = tile

			tile.MouseButton1Click:Connect(function()
				AudioController.PlaySFX("Click")
				item.Action()
			end)
		end
	end

	menuToggleBtn.MouseButton1Click:Connect(openKidFriendlyMainMenu)
	openMainMenuFn = openKidFriendlyMainMenu

	local function syncLeftPositions()
		local actionY = if isQuestFolded then 70 else 124
		TweenService:Create(leftActionRow, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromOffset(12, actionY),
		}):Play()
	end

	foldQuestBtn.MouseButton1Click:Connect(function()
		AudioController.PlaySFX("Click")
		isQuestFolded = not isQuestFolded
		foldQuestBtn.Text = if isQuestFolded then "+" else "–"
		questDescLbl.Visible = not isQuestFolded
		qBarTrack.Visible = not isQuestFolded
		TweenService:Create(questCard, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = if isQuestFolded then UDim2.fromOffset(262, 56) else UDim2.fromOffset(262, 108),
		}):Play()
		syncLeftPositions()
	end)

	-- === 3 & 4. KANAN ATAS: TOMBOL KACA MINIMALIS + STATUS KOIN, TENAGA & CUACA ===
	local hideUiCard = Instance.new("Frame")
	hideUiCard.Size = UDim2.fromOffset(88, 32)
	hideUiCard.AnchorPoint = Vector2.new(1, 0)
	hideUiCard.Position = UDim2.new(1, -12, 0, 10)
	hideUiCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	hideUiCard.BackgroundTransparency = 0.16
	hideUiCard.BorderSizePixel = 0
	hideUiCard.ZIndex = 15
	hideUiCard.Parent = mainGui
	attachResponsiveScale(hideUiCard)
	addCorner(hideUiCard, 11)
	local hideUiStroke = addGlassStroke(hideUiCard, Color3.fromRGB(190, 196, 178), 0.52, 1.2)

	local hideUiLbl = Instance.new("TextLabel")
	hideUiLbl.Size = UDim2.fromScale(1, 1)
	hideUiLbl.BackgroundTransparency = 1
	hideUiLbl.Font = Enum.Font.BuilderSansBold
	hideUiLbl.TextSize = 13
	hideUiLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	hideUiLbl.Text = "Bersih"
	hideUiLbl.ZIndex = 16
	hideUiLbl.Parent = hideUiCard

	local hideUiBtn = Instance.new("TextButton")
	hideUiBtn.Size = UDim2.fromScale(1, 1)
	hideUiBtn.BackgroundTransparency = 1
	hideUiBtn.Text = ""
	hideUiBtn.ZIndex = 17
	hideUiBtn.Parent = hideUiCard
	attachInteractiveFeel(hideUiBtn, hideUiCard, 1.03)

	-- Ikon Ringkas 📷 Mode Foto
	local photoPillCard = Instance.new("Frame")
	photoPillCard.Size = UDim2.fromOffset(36, 32)
	photoPillCard.AnchorPoint = Vector2.new(1, 0)
	photoPillCard.Position = UDim2.new(1, -106, 0, 10)
	photoPillCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	photoPillCard.BackgroundTransparency = 0.16
	photoPillCard.BorderSizePixel = 0
	photoPillCard.ZIndex = 15
	photoPillCard.Parent = mainGui
	attachResponsiveScale(photoPillCard)
	addCorner(photoPillCard, 11)
	addGlassStroke(photoPillCard, Color3.fromRGB(190, 196, 178), 0.52, 1.2)
	table.insert(hideablePanels, photoPillCard)

	local photoPillLbl = Instance.new("TextLabel")
	photoPillLbl.Size = UDim2.fromScale(1, 1)
	photoPillLbl.BackgroundTransparency = 1
	photoPillLbl.TextSize = 15
	photoPillLbl.Text = ""
	UITheme.Icon(photoPillLbl, "kamera", 18, UITheme.OnDark)
	photoPillLbl.ZIndex = 16
	photoPillLbl.Parent = photoPillCard

	local photoPillBtn = Instance.new("TextButton")
	photoPillBtn.Size = UDim2.fromScale(1, 1)
	photoPillBtn.BackgroundTransparency = 1
	photoPillBtn.Text = ""
	photoPillBtn.ZIndex = 17
	photoPillBtn.Parent = photoPillCard
	attachInteractiveFeel(photoPillBtn, photoPillCard, 1.05)

	-- Tombol khusus Owner/Studio untuk Mode Demo Presentasi PKM (tersembunyi bagi pemain publik!)
	local demoCard = Instance.new("Frame")
	demoCard.Name = "OwnerDemoPill"
	demoCard.Size = UDim2.fromOffset(82, 32)
	demoCard.AnchorPoint = Vector2.new(1, 0)
	demoCard.Position = UDim2.new(1, -148, 0, 10)
	demoCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	demoCard.BackgroundTransparency = 0.14
	demoCard.BorderSizePixel = 0
	demoCard.ZIndex = 15
	demoCard.Visible = RunService:IsStudio() or (localPlayer:GetAttribute("CanUseDemoPanel") == true)
	demoCard.Parent = mainGui
	attachResponsiveScale(demoCard)
	addCorner(demoCard, 11)
	addGlassStroke(demoCard, Color3.fromRGB(190, 196, 178), 0.36, 1.2)

	local demoLbl = Instance.new("TextLabel")
	demoLbl.Size = UDim2.fromScale(1, 1)
	demoLbl.BackgroundTransparency = 1
	demoLbl.Font = Enum.Font.BuilderSansBold
	demoLbl.TextSize = 13
	demoLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
	demoLbl.Text = "Demo"
	demoLbl.ZIndex = 16
	demoLbl.Parent = demoCard

	local demoBtn = Instance.new("TextButton")
	demoBtn.Size = UDim2.fromScale(1, 1)
	demoBtn.BackgroundTransparency = 1
	demoBtn.Text = ""
	demoBtn.ZIndex = 17
	demoBtn.Parent = demoCard
	attachInteractiveFeel(demoBtn, demoCard, 1.03)
	demoBtn.MouseButton1Click:Connect(function()
		UIController.OpenDemoPanel()
	end)

	localPlayer:GetAttributeChangedSignal("CanUseDemoPanel"):Connect(function()
		local canDemo = RunService:IsStudio() or (localPlayer:GetAttribute("CanUseDemoPanel") == true)
		demoCard.Visible = canDemo and not isHudHidden and not isPhotoMode
	end)

	-- KAPSUL 1: Koin Emas "G" + Level + Hari (Matte Dark-Pine + Brushed Gold)
	local coinCapsule = Instance.new("Frame")
	coinCapsule.Size = UDim2.fromOffset(236, 36)
	coinCapsule.AnchorPoint = Vector2.new(1, 0)
	coinCapsule.Position = UDim2.new(1, -12, 0, 48)
	coinCapsule.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	coinCapsule.BackgroundTransparency = 0.16
	coinCapsule.BorderSizePixel = 0
	coinCapsule.Parent = mainGui
	attachResponsiveScale(coinCapsule)
	addCorner(coinCapsule, 12)
	addGlassStroke(coinCapsule, Color3.fromRGB(190, 196, 178), 0.50, 1.2)
	table.insert(hideablePanels, coinCapsule)

	local coinMedal = Instance.new("Frame")
	coinMedal.Size = UDim2.fromOffset(22, 22)
	coinMedal.Position = UDim2.fromOffset(8, 7)
	coinMedal.BackgroundColor3 = Color3.fromRGB(176, 142, 82)
	coinMedal.BorderSizePixel = 0
	coinMedal.Parent = coinCapsule
	addCorner(coinMedal, 11)
	addStroke(coinMedal, Color3.fromRGB(190, 196, 178), 1.1)

	local coinIcon = Instance.new("TextLabel")
	coinIcon.Size = UDim2.fromScale(1, 1)
	coinIcon.BackgroundTransparency = 1
	coinIcon.Font = Enum.Font.BuilderSansBold
	coinIcon.TextSize = 14
	coinIcon.TextColor3 = Color3.fromRGB(214, 190, 134)
	coinIcon.Text = "G"
	coinIcon.Parent = coinMedal

	moneyLbl = Instance.new("TextLabel")
	moneyLbl.Size = UDim2.new(1, -100, 1, 0)
	moneyLbl.Position = UDim2.fromOffset(37, 0)
	moneyLbl.BackgroundTransparency = 1
	moneyLbl.Font = Enum.Font.BuilderSansBold
	moneyLbl.TextSize = 15
	moneyLbl.TextTruncate = Enum.TextTruncate.AtEnd
	moneyLbl.TextXAlignment = Enum.TextXAlignment.Left
	moneyLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
	moneyLbl.Text = "300 Koin • Lv.1"
	moneyLbl.Parent = coinCapsule
	local moneyScale = Instance.new("UIScale")
	moneyScale.Scale = 1
	moneyScale.Parent = moneyLbl

	local dayPill = Instance.new("Frame")
	dayPill.Size = UDim2.fromOffset(54, 20)
	dayPill.Position = UDim2.new(1, -62, 0.5, -10)
	dayPill.BackgroundColor3 = Color3.fromRGB(66, 92, 62)
	dayPill.BorderSizePixel = 0
	dayPill.Parent = coinCapsule
	addCorner(dayPill, 10)

	weatherDayBadgeLbl = Instance.new("TextLabel")
	weatherDayBadgeLbl.Size = UDim2.fromScale(1, 1)
	weatherDayBadgeLbl.BackgroundTransparency = 1
	weatherDayBadgeLbl.Font = Enum.Font.BuilderSansBold
	weatherDayBadgeLbl.TextSize = 12
	weatherDayBadgeLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	weatherDayBadgeLbl.Text = "HARI 1"
	weatherDayBadgeLbl.Parent = dayPill

	-- KAPSUL 2: Bar Tenaga Tenang (Tenaga 100 / 100)
	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.fromOffset(236, 20)
	barBg.AnchorPoint = Vector2.new(1, 0)
	barBg.Position = UDim2.new(1, -12, 0, 88)
	barBg.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	barBg.BackgroundTransparency = 0.16
	barBg.BorderSizePixel = 0
	barBg.Parent = mainGui
	attachResponsiveScale(barBg)
	addCorner(barBg, 10)
	addGlassStroke(barBg, Color3.fromRGB(190, 196, 178), 0.58, 1.1)
	table.insert(hideablePanels, barBg)

	energyFill = Instance.new("Frame")
	energyFill.Size = UDim2.fromScale(1, 1)
	energyFill.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	energyFill.BorderSizePixel = 0
	energyFill.Parent = barBg
	addCorner(energyFill, 10)

	energyLbl = Instance.new("TextLabel")
	energyLbl.Size = UDim2.fromScale(1, 1)
	energyLbl.BackgroundTransparency = 1
	energyLbl.Font = Enum.Font.BuilderSansBold
	energyLbl.TextSize = 12
	energyLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	energyLbl.TextStrokeColor3 = Color3.fromRGB(18, 26, 22)
	energyLbl.TextStrokeTransparency = 0.35
	energyLbl.Text = "Tenaga  100 / 100"
	energyLbl.Parent = barBg

	-- STRIP 3: Cuaca + Lokasi dalam 1 strip kaca halus
	local weatherCard = Instance.new("Frame")
	weatherCard.Size = UDim2.fromOffset(236, 28)
	weatherCard.AnchorPoint = Vector2.new(1, 0)
	weatherCard.Position = UDim2.new(1, -12, 0, 112)
	weatherCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	weatherCard.BackgroundTransparency = 0.22
	weatherCard.BorderSizePixel = 0
	weatherCard.Parent = mainGui
	attachResponsiveScale(weatherCard)
	addCorner(weatherCard, 11)
	addGlassStroke(weatherCard, Color3.fromRGB(190, 196, 178), 0.62, 1.1)
	table.insert(hideablePanels, weatherCard)

	weatherIconLbl = Instance.new("TextLabel")
	weatherIconLbl.Size = UDim2.fromOffset(22, 24)
	weatherIconLbl.Position = UDim2.fromOffset(7, 2)
	weatherIconLbl.BackgroundTransparency = 1
	weatherIconLbl.TextSize = 14
	weatherIconLbl.Visible = false
	weatherIconLbl.Parent = weatherCard

	weatherTitleLbl = Instance.new("TextLabel")
	weatherTitleLbl.Size = UDim2.fromOffset(136, 24)
	weatherTitleLbl.Position = UDim2.fromOffset(10, 2)
	weatherTitleLbl.BackgroundTransparency = 1
	weatherTitleLbl.Font = Enum.Font.BuilderSansMedium
	weatherTitleLbl.TextSize = 12
	weatherTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	weatherTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	weatherTitleLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	weatherTitleLbl.Text = "Cerah Hangat"
	weatherTitleLbl.Parent = weatherCard

	weatherDescLbl = Instance.new("TextLabel")
	weatherDescLbl.Size = UDim2.fromOffset(0, 0)
	weatherDescLbl.Visible = false
	weatherDescLbl.Parent = weatherCard

	zoneLbl = Instance.new("TextLabel")
	zoneLbl.Size = UDim2.new(1, -156, 0, 24)
	zoneLbl.Position = UDim2.fromOffset(146, 2)
	zoneLbl.BackgroundTransparency = 1
	zoneLbl.Font = Enum.Font.BuilderSansBold
	zoneLbl.TextSize = 12
	zoneLbl.TextTruncate = Enum.TextTruncate.AtEnd
	zoneLbl.TextXAlignment = Enum.TextXAlignment.Right
	zoneLbl.TextColor3 = Color3.fromRGB(182, 190, 176)
	zoneLbl.Text = "Kebun Riset"
	zoneLbl.Parent = weatherCard

	local lastZoneText = zoneLbl.Text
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
			elseif pos.Z > 120 then
				nextZone = "Jalur Hutan"
			elseif pos.Z >= 12 and pos.Z <= 115 and math.abs(pos.X) <= 122 then
				nextZone = "Ladang Desa"
			elseif pos.X > 136 then
				nextZone = "Rimba Timur"
			elseif pos.X < -160 then
				nextZone = "Kali Barat"
			elseif pos.Z < -150 then
				nextZone = "Bukit Kincir"
			elseif pos.Z < -58 then
				nextZone = "Permukiman"
			else
				nextZone = "Alun-alun"
			end
			if nextZone ~= lastZoneText then
				lastZoneText = nextZone
				zoneLbl.TextTransparency = 0.65
				zoneLbl.Text = nextZone
				TweenService:Create(zoneLbl, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
			end
		end
	end)

	-- === 5. TENGAH BAWAH: DOCK HOTBAR MATTE DARK-PINE + BACKPACK (🎒 Tas) + "✋ Lepas" ===
	local hotbarTray = Instance.new("Frame")
	hotbarTray.Size = UDim2.fromOffset(414, 74)
	hotbarTray.AnchorPoint = Vector2.new(0.5, 1)
	hotbarTray.Position = UDim2.new(0.5, 0, 1, -8)
	hotbarTray.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	hotbarTray.BackgroundTransparency = 0.16
	hotbarTray.BorderSizePixel = 0
	hotbarTray.Parent = mainGui
	hotbarTrayRef = hotbarTray
	attachResponsiveScale(hotbarTray)
	addCorner(hotbarTray, 16)
	addGlassStroke(hotbarTray, Color3.fromRGB(190, 196, 178), 0.50, 1.2)
	table.insert(hideablePanels, hotbarTray)

	local hintPill = Instance.new("Frame")
	hintPill.Size = UDim2.fromOffset(268, 22)
	hintPill.AnchorPoint = Vector2.new(0.5, 1)
	hintPill.Position = UDim2.new(0.5, 0, 0, -5)
	hintPill.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	hintPill.BackgroundTransparency = 0.18
	hintPill.BorderSizePixel = 0
	hintPill.Parent = hotbarTray
	hotbarHintPillRef = hintPill
	addCorner(hintPill, 11)
	addGlassStroke(hintPill, Color3.fromRGB(190, 196, 178), 0.55, 1)

	local hStateLbl = Instance.new("TextLabel")
	hStateLbl.Size = UDim2.fromScale(1, 1)
	hStateLbl.BackgroundTransparency = 1
	hStateLbl.Font = Enum.Font.BuilderSansMedium
	hStateLbl.TextSize = 13
	hStateLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	hStateLbl.Text = "Pilih alat di bawah untuk bertani"
	hStateLbl.Parent = hintPill
	hotbarStateHintLbl = hStateLbl

	local hotbar = Instance.new("Frame")
	hotbar.Size = UDim2.new(1, -12, 1, -10)
	hotbar.Position = UDim2.fromOffset(6, 5)
	hotbar.BackgroundTransparency = 1
	hotbar.Parent = hotbarTray

	local hbLayout = Instance.new("UIListLayout")
	hbLayout.FillDirection = Enum.FillDirection.Horizontal
	hbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	hbLayout.Padding = UDim.new(0, 6)
	hbLayout.Parent = hotbar

	-- Tombol BACKPACK (🎒 Tas) permanen — Gaya Kulit Walnut Elegan
	local bagSlot = Instance.new("TextButton")
	bagSlot.Size = UDim2.fromOffset(60, 62)
	bagSlot.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
	bagSlot.BackgroundTransparency = 0.08
	bagSlot.ClipsDescendants = true
	bagSlot.BorderSizePixel = 0
	bagSlot.Text = ""
	bagSlot.Parent = hotbar
	addCorner(bagSlot, 12)
	addGlassStroke(bagSlot, Color3.fromRGB(190, 196, 178), 0.36, 1.3)
	attachInteractiveFeel(bagSlot, nil, 1.04)

	local bagWell = Instance.new("Frame")
	bagWell.Size = UDim2.fromOffset(34, 34)
	bagWell.Position = UDim2.new(0.5, -17, 0, 5)
	bagWell.BackgroundTransparency = 1
	bagWell.Parent = bagSlot
	UITheme.Icon(bagWell, "tas", 24, UITheme.OnDark)

	local bagLbl = Instance.new("TextLabel")
	bagLbl.Size = UDim2.new(1, -4, 0, 15)
	bagLbl.Position = UDim2.new(0, 2, 1, -18)
	bagLbl.BackgroundTransparency = 1
	bagLbl.Font = Enum.Font.BuilderSansBold
	bagLbl.TextSize = 12
	bagLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	bagLbl.Text = "Tas [B]"
	bagLbl.Parent = bagSlot

	bagSlot.MouseButton1Click:Connect(function()
		AudioController.PlaySFX("Click")
		UIController.OpenInventory()
	end)

	for _, tool in ipairs(TOOLS) do
		local slot = Instance.new("Frame")
		slot.Size = UDim2.fromOffset(60, 62)
		slot.BackgroundColor3 = Color3.fromRGB(44, 53, 45)
		slot.BackgroundTransparency = 0.14
		slot.ClipsDescendants = true
		slot.BorderSizePixel = 0
		slot.Parent = hotbar
		addCorner(slot, 12)
		addGlassStroke(slot, Color3.fromRGB(190, 196, 178), 0.68, 1.1)

		local slotScale = Instance.new("UIScale")
		slotScale.Scale = 1.0
		slotScale.Parent = slot

		local activeBar = Instance.new("Frame")
		activeBar.Name = "ActiveBar"
		activeBar.Size = UDim2.fromOffset(26, 3)
		activeBar.Position = UDim2.new(0.5, -13, 1, -4)
		activeBar.BackgroundColor3 = Color3.fromRGB(176, 142, 82)
		activeBar.BorderSizePixel = 0
		activeBar.Visible = false
		activeBar.Parent = slot
		addCorner(activeBar, 2)

		local iconWell = Instance.new("Frame")
		iconWell.Name = "IconWell"
		iconWell.Size = UDim2.fromOffset(34, 34)
		iconWell.Position = UDim2.new(0.5, -17, 0, 5)
		iconWell.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
		iconWell.BackgroundTransparency = 1
		iconWell.BorderSizePixel = 0
		iconWell.Parent = slot

		UITheme.Icon(iconWell, tool.Icon, 24, UITheme.OnDark)

		local numBadge = Instance.new("Frame")
		numBadge.Size = UDim2.fromOffset(15, 15)
		numBadge.Position = UDim2.fromOffset(3, 3)
		numBadge.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
		numBadge.BackgroundTransparency = 0.20
		numBadge.BorderSizePixel = 0
		numBadge.Parent = slot
		addCorner(numBadge, 7)

		local num = Instance.new("TextLabel")
		num.Size = UDim2.fromScale(1, 1)
		num.BackgroundTransparency = 1
		num.Font = Enum.Font.BuilderSansBold
		num.TextSize = 12
		num.TextColor3 = Color3.fromRGB(182, 190, 176)
		num.Text = tostring(tool.Index)
		num.Parent = numBadge

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -4, 0, 15)
		lbl.Position = UDim2.new(0, 2, 1, -18)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansMedium
		lbl.TextSize = 12
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextColor3 = Color3.fromRGB(238, 240, 231)
		lbl.Text = tool.Label
		lbl.Parent = slot
		if tool.Index == 3 then
			seedSlotSubtitle = lbl
		end

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.Parent = slot

		btn.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			if selectedToolIndex == tool.Index then
				selectedToolIndex = 0
			else
				selectedToolIndex = tool.Index
			end
			refreshHotbarVisuals()
			syncLoadoutToServer()
			if selectedToolIndex == 3 then
				UIController.OpenInventory()
			end
		end)

		table.insert(hotbarButtons, slot)
	end

	-- Tombol "✋ Lepas" (otomatis muncul HANYA saat sedang memegang alat!)
	local clearSlot = Instance.new("TextButton")
	clearSlot.Size = UDim2.fromOffset(56, 62)
	clearSlot.BackgroundColor3 = Color3.fromRGB(112, 62, 50)
	clearSlot.BackgroundTransparency = 0.12
	clearSlot.ClipsDescendants = true
	clearSlot.BorderSizePixel = 0
	clearSlot.Text = ""
	clearSlot.Visible = false
	clearSlot.Parent = hotbar
	clearToolSlotRef = clearSlot
	addCorner(clearSlot, 12)
	addGlassStroke(clearSlot, Color3.fromRGB(190, 196, 178), 0.42, 1.2)
	attachInteractiveFeel(clearSlot, nil, 1.04)

	local clearIcon = Instance.new("Frame")
	clearIcon.Size = UDim2.new(1, 0, 0, 34)
	clearIcon.Position = UDim2.fromOffset(0, 5)
	clearIcon.BackgroundTransparency = 1
	clearIcon.Parent = clearSlot
	UITheme.Icon(clearIcon, "lepas", 24, UITheme.OnDark)

	local clearLbl = Instance.new("TextLabel")
	clearLbl.Size = UDim2.new(1, -4, 0, 15)
	clearLbl.Position = UDim2.new(0, 2, 1, -18)
	clearLbl.BackgroundTransparency = 1
	clearLbl.Font = Enum.Font.BuilderSansBold
	clearLbl.TextSize = 12
	clearLbl.TextColor3 = Color3.fromRGB(238, 240, 231)
	clearLbl.Text = "Lepas"
	clearLbl.Parent = clearSlot

	clearSlot.MouseButton1Click:Connect(function()
		AudioController.PlaySFX("Click")
		selectedToolIndex = 0
		refreshHotbarVisuals()
		syncLoadoutToServer()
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
		demoCard.Visible = (not hideAll) and (RunService:IsStudio() or (localPlayer:GetAttribute("CanUseDemoPanel") == true))
		hideUiCard.Visible = not isPhotoMode
		if syncMinimapVisFn then
			syncMinimapVisFn()
		end
		if isHudHidden then
			hideUiLbl.Text = "Tampil"
			hideUiCard.BackgroundTransparency = 0.42
			hideUiStroke.Transparency = 0.65
		else
			hideUiLbl.Text = "Bersih"
			hideUiCard.BackgroundTransparency = 0.16
			hideUiStroke.Transparency = 0.52
		end
	end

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

	photoPillBtn.MouseButton1Click:Connect(function()
		AudioController.PlaySFX("Click")
		if openPhotoModeFn then
			openPhotoModeFn()
		end
	end)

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

	hideUiBtn.MouseButton1Click:Connect(toggleCleanScreenMode)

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
	vespaCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	vespaCard.BackgroundTransparency = 0.16
	vespaCard.BorderSizePixel = 0
	vespaCard.Visible = false
	vespaCard.Parent = mainGui
	attachResponsiveScale(vespaCard)
	addCorner(vespaCard, 14)
	addGlassStroke(vespaCard, Color3.fromRGB(190, 196, 178), 0.50, 1.2)

	vespaSpeedLbl = Instance.new("TextLabel")
	vespaSpeedLbl.Size = UDim2.new(1, -16, 0, 24)
	vespaSpeedLbl.Position = UDim2.fromOffset(8, 7)
	vespaSpeedLbl.BackgroundTransparency = 1
	vespaSpeedLbl.Font = Enum.Font.BuilderSansBold
	vespaSpeedLbl.TextSize = 18
	vespaSpeedLbl.TextColor3 = Color3.fromRGB(214, 190, 134)
	vespaSpeedLbl.Text = "0 km/jam"
	vespaSpeedLbl.Parent = vespaCard

	local vespaHint = Instance.new("TextLabel")
	vespaHint.Size = UDim2.new(1, -16, 0, 16)
	vespaHint.Position = UDim2.fromOffset(8, 32)
	vespaHint.BackgroundTransparency = 1
	vespaHint.Font = Enum.Font.BuilderSans
	vespaHint.TextSize = 12
	vespaHint.TextColor3 = Color3.fromRGB(182, 190, 176)
	vespaHint.Text = "Maju/Belok biasa • Lompat untuk turun"
	vespaHint.Parent = vespaCard

	local honkBtn = Instance.new("TextButton")
	honkBtn.Size = UDim2.new(1, -20, 0, 30)
	honkBtn.Position = UDim2.fromOffset(10, 52)
	honkBtn.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
	honkBtn.Font = Enum.Font.BuilderSansBold
	honkBtn.TextSize = 13
	honkBtn.TextColor3 = Color3.fromRGB(238, 240, 231)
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
	minimapCard.Size = UDim2.fromOffset(236, 272)
	minimapCard.AnchorPoint = Vector2.new(1, 0)
	minimapCard.Position = UDim2.new(1, -12, 0, 146)
	minimapCard.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	minimapCard.BackgroundTransparency = 0.14
	minimapCard.BorderSizePixel = 0
	minimapCard.Visible = false
	minimapCard.Parent = mainGui
	attachResponsiveScale(minimapCard)
	addCorner(minimapCard, 16)
	addGlassStroke(minimapCard, Color3.fromRGB(190, 196, 178), 0.48, 1.3)

	local mapHeader = Instance.new("TextLabel")
	mapHeader.Size = UDim2.new(1, -126, 0, 24)
	mapHeader.Position = UDim2.fromOffset(10, 5)
	mapHeader.BackgroundTransparency = 1
	mapHeader.Font = Enum.Font.BuilderSansBold
	mapHeader.TextSize = 13
	mapHeader.TextXAlignment = Enum.TextXAlignment.Left
	mapHeader.TextColor3 = Color3.fromRGB(238, 240, 231)
	mapHeader.Text = "Radar [M]"
	mapHeader.Parent = minimapCard

	local rotBtn = Instance.new("TextButton")
	rotBtn.Size = UDim2.fromOffset(48, 20)
	rotBtn.Position = UDim2.new(1, -122, 0, 7)
	rotBtn.BackgroundColor3 = Color3.fromRGB(66, 92, 62)
	rotBtn.Font = Enum.Font.BuilderSansBold
	rotBtn.TextSize = 12
	rotBtn.TextColor3 = Color3.fromRGB(238, 240, 231)
	rotBtn.Text = "Putar"
	rotBtn.Parent = minimapCard
	addCorner(rotBtn, 7)

	local zoomBtn = Instance.new("TextButton")
	zoomBtn.Size = UDim2.fromOffset(42, 20)
	zoomBtn.Position = UDim2.new(1, -70, 0, 7)
	zoomBtn.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
	zoomBtn.Font = Enum.Font.BuilderSansBold
	zoomBtn.TextSize = 12
	zoomBtn.TextColor3 = Color3.fromRGB(238, 240, 231)
	zoomBtn.Text = "1x"
	zoomBtn.Parent = minimapCard
	addCorner(zoomBtn, 7)

	local closeMapBtn = Instance.new("TextButton")
	closeMapBtn.Size = UDim2.fromOffset(22, 22)
	closeMapBtn.Position = UDim2.new(1, -26, 0, 6)
	closeMapBtn.BackgroundColor3 = Color3.fromRGB(112, 62, 50)
	closeMapBtn.Font = Enum.Font.BuilderSansBold
	closeMapBtn.TextSize = 14
	closeMapBtn.TextColor3 = Color3.fromRGB(238, 240, 231)
	closeMapBtn.Text = "X"
	closeMapBtn.Parent = minimapCard
	addCorner(closeMapBtn, 11)

	-- Bingkai Radar Bulat Khas GTA San Andreas (tebal gelap + cincin luar)
	local radarHost = Instance.new("Frame")
	radarHost.Size = UDim2.fromOffset(204, 204)
	radarHost.Position = UDim2.new(0.5, -102, 0, 34)
	radarHost.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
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
	mapFooter.TextColor3 = Color3.fromRGB(198, 214, 204)
	mapFooter.Text = "Kebun Riset • X:0 Z:2110"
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

		-- 4. Sungai Barat (X = -144) & Sungai Selatan (Z = 390) + Tepi Pasir Alami
		addFlat(CFrame.new(-144, -3.1, -60), Vector3.new(36, 0.6, 940), Color3.fromRGB(186, 168, 128))
		addFlat(CFrame.new(-144, -2.6, -60), Vector3.new(28, 0.6, 940), Color3.fromRGB(54, 152, 198))
		addFlat(CFrame.new(0, -3.1, 390), Vector3.new(1240, 0.6, 38), Color3.fromRGB(186, 168, 128))
		addFlat(CFrame.new(0, -2.6, 390), Vector3.new(1240, 0.6, 30), Color3.fromRGB(54, 152, 198))

		-- 5. Jalan Paping Desa & Bundaran Alun-Alun (Persis peta asli!)
		addFlat(CFrame.new(0, -2.1, -10), Vector3.new(285, 0.5, 22), Color3.fromRGB(178, 182, 184))
		addFlat(CFrame.new(0, -2.1, -10), Vector3.new(24, 0.5, 278), Color3.fromRGB(178, 182, 184))
		addFlat(CFrame.new(0, -1.9, -10) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.6, 62, 62), Color3.fromRGB(194, 196, 194), Enum.PartType.Cylinder)

		-- Blok Kebun Utama, Ekspansi, & Kandang Ternak
		addFlat(CFrame.new(-48, -2.2, 56), Vector3.new(58, 0.5, 68), Color3.fromRGB(108, 158, 72))
		addFlat(CFrame.new(16, -2.2, 60), Vector3.new(50, 0.5, 76), Color3.fromRGB(98, 146, 68))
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
		{ Label = "Alun-alun", Pos = Vector3.new(0, 0, -10), Col = Color3.fromRGB(96, 186, 224) },
		{ Label = "Kebun", Pos = Vector3.new(-48, 0, 54), Col = Color3.fromRGB(96, 188, 108) },
		{ Label = "R. Kaca", Pos = Vector3.new(-102, 0, 36), Col = Color3.fromRGB(134, 206, 228) },
		{ Label = "Ternak", Pos = Vector3.new(-102, 0, 102), Col = Color3.fromRGB(218, 174, 86) },
		{ Label = "Toko", Pos = Vector3.new(46, 0, -34), Col = Color3.fromRGB(224, 146, 74) },
		{ Label = "Pancing", Pos = Vector3.new(-132, 0, -44), Col = Color3.fromRGB(78, 168, 218) },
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
		[5] = Vector3.new(-66, 4, -42),
		[6] = Vector3.new(-48, 4, 55),
		[7] = Vector3.new(26, 4, -47),
		[8] = Vector3.new(66, 4, -42),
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
		ic.TextSize = 10
		ic.Text = ""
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
			mapFooter.Text = string.format("%s%s", zoneLbl.Text, distStr)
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
