--!strict
-- StarterPlayerScripts/Controllers/InventoryPanel.luau
-- JENDELA TAS & KARAKTER. Kiri: karakter pemain (bisa diputar), level, kebutuhan tubuh, dan alat.
-- Kanan: isi tas bergambar dengan saringan, lalu rincian barang yang dipilih beserta tombol pakainya.
-- Bingkai & tirainya dipinjam dari UIController (kit) supaya sama dengan jendela lain.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))
local VitalBars = require(script.Parent:WaitForChild("VitalBars"))
local AudioController = require(script.Parent:WaitForChild("AudioController"))
local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)

local InventoryPanel = {}

export type Hooks = {
	BeginModal: (boolean) -> Frame,
	CloseButton: (Instance) -> TextButton,
	Close: () -> (),
	Corner: (Instance, number) -> (),
	Stroke: (Instance, Color3, number?) -> (),
	Feel: (GuiButton, GuiObject?, number?) -> (),
	Fire: (string, ...any) -> (),
	Toast: (any) -> (),
	UseSeed: (string) -> (),
	ActiveSeed: () -> string,
}

type Entry = {
	Bucket: string, Id: string, Tab: string, Name: string, Picture: string, Shape: string, Tint: Color3,
	Qty: number, Kind: string, Note: string, Desc: string, Action: string, Tag: Color3?,
}

local hooks: Hooks
local localPlayer = Players.LocalPlayer
local TOTAL_SLOTS = 36
local TABS = { "Semua", "Ikan", "Panen", "Bibit", "Bekal" }
local TOOL_NAMES: { [string]: { string } } = {
	Cangkul = { "Kayu", "Baja", "Emas" },
	Penyiram = { "Kaleng", "Tembaga", "Emas" },
	Joran = { "Bambu", "Karbon", "Emas" },
}
-- Nama pendek untuk kotak kecil; nama lengkapnya tampil di rincian
local SHORT: { [string]: string } = {
	AirMineral = "Air Minum", TehHangat = "Teh Herbal", NasiLiwet = "Nasi Desa", SingkongRebus = "Singkong", EsKelapa = "Es Kelapa",
	PupukOrganik = "Kompos", PestisidaNabati = "Pestisida", NagaKoiKristal = "Naga Koi", IkanDewaHarmoni = "Ikan Dewa", ArwanaSuperRed = "Arwana", BelidaLopis = "Belida", BelutPelangi = "Belut Pelangi",
}
local PORTRAIT = Color3.fromRGB(214, 221, 203)
local CELL = Color3.fromRGB(243, 243, 236)

local openWindow: GuiObject? = nil
local refreshOpen: ((any) -> ())? = nil
local activeTab = "Semua"
local chosen: string? = nil -- "Bucket/Id" barang yang sedang dilihat

function InventoryPanel.Init(kit: Hooks)
	hooks = kit
end

local function label(parent: Instance, content: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = font or UITheme.Font
	lbl.TextSize = size
	lbl.TextColor3 = color
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = UITheme.Clean(content)
	lbl.Parent = parent
	return lbl
end

local function box(parent: Instance, color: Color3, radius: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	hooks.Corner(f, radius)
	return f
end

-- ===== Isi tas =====
local function collect(profile: any): { Entry }
	local list: { Entry } = {}
	for _, id in ipairs(FishConfig.Order) do
		local fish, qty = FishConfig.Fish[id], (profile.Fish or {})[id] or 0
		if fish and qty > 0 then
			local rare = fish.Rarity ~= "Umum"
			table.insert(list, {
				Bucket = "Fish", Id = id, Tab = "Ikan", Name = fish.DisplayName, Picture = id, Shape = "ikan", Tint = fish.Color, Qty = qty,
				Kind = "Ikan " .. (if fish.Rarity == "SECRET" then "secret" else string.lower(fish.Rarity)),
				Note = "Harga jual " .. tostring(fish.SellPrice) .. " koin", Desc = fish.Description, Action = "Sell",
				Tag = if rare then (if fish.Rarity == "SECRET" then Color3.fromRGB(142, 106, 164) elseif fish.Rarity == "Epik" then Color3.fromRGB(186, 146, 74) else Color3.fromRGB(96, 142, 158)) else nil,
			})
		end
	end
	for _, premium in ipairs({ true, false }) do
		local bucket = if premium then "PremiumHarvests" else "Harvests"
		for _, id in ipairs(CropConfig.Order) do
			local crop, qty = CropConfig.Crops[id], (profile[bucket] or {})[id] or 0
			if crop and qty > 0 then
				local price = if premium then math.floor(crop.SellPrice * 1.25) else crop.SellPrice
				table.insert(list, {
					Bucket = bucket, Id = id, Tab = "Panen", Name = crop.DisplayName .. (if premium then " Unggul" else ""), Picture = id, Shape = UITheme.CropIcon(id), Tint = crop.FruitColor, Qty = qty,
					Kind = if premium then "Hasil panen unggul" else "Hasil panen", Note = "Harga jual " .. tostring(price) .. " koin",
					Desc = if premium then "Tanamannya dirawat dengan baik, jadi mutunya di atas rata-rata dan harganya 25% lebih tinggi." else "Hasil panen segar dari ladangmu.",
					Action = "Sell", Tag = if premium then Color3.fromRGB(186, 146, 74) else nil,
				})
			end
		end
	end
	for _, id in ipairs(CropConfig.Order) do
		local crop, qty = CropConfig.Crops[id], (profile.Seeds or {})[id] or 0
		if crop and qty > 0 then
			table.insert(list, {
				Bucket = "Seeds", Id = id, Tab = "Bibit", Name = "Bibit " .. crop.DisplayName, Picture = "Bibit" .. id, Shape = "bibit", Tint = UITheme.Green, Qty = qty,
				Kind = "Bibit", Note = "Musim cocok: " .. tostring(crop.SeasonLabel), Desc = "Tanam di petak yang sudah dicangkul. Panennya laku " .. tostring(crop.SellPrice) .. " koin.",
				Action = "Seed", Tag = nil,
			})
		end
	end
	local ids = {}
	for id, qty in pairs(profile.Items or {}) do
		if ShopConfig.Items[id] and qty > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ia, ib = ShopConfig.Items[a], ShopConfig.Items[b]
		if ia.Category ~= ib.Category then
			return ia.Category == "Konsumsi" or (ib.Category ~= "Konsumsi" and ia.Category < ib.Category)
		end
		return ia.Price < ib.Price
	end)
	for _, id in ipairs(ids) do
		local item: any = ShopConfig.Items[id]
		local food = item.Category == "Konsumsi"
		local gains = {}
		for _, g in ipairs({ { "HungerRestore", "Makan" }, { "ThirstRestore", "Minum" }, { "EnergyRestore", "Energi" }, { "HealthRestore", "Kesehatan" } }) do
			if food and (item[g[1]] or 0) > 0 then
				table.insert(gains, g[2] .. " +" .. tostring(item[g[1]]))
			end
		end
		table.insert(list, {
			Bucket = "Items", Id = id, Tab = "Bekal", Name = item.DisplayName, Picture = id, Shape = UITheme.ItemIcon(id), Tint = UITheme.Wood, Qty = profile.Items[id],
			Kind = if food then "Makanan & minuman" else item.Category, Note = if food then table.concat(gains, "   ") elseif item.Category == "Pakan" then "Diberikan di kandang" elseif item.Category == "Bahan" then "Bahan masak, laku " .. tostring(item.SellPrice) .. " koin" else "Dipakai di petak ladang",
			Desc = item.Description, Action = if food then "Eat" elseif item.Category == "Pakan" or item.Category == "Bahan" then "Info" else "Field", Tag = nil,
		})
	end
	return list
end

-- ===== Karakter =====
-- Salinan karakter mengikuti gerak aslinya tiap frame; pemain bisa memutarnya dengan menggeser.
local function buildPortrait(host: Frame)
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(172, 176, 164)
	view.LightColor = Color3.fromRGB(255, 244, 222)
	view.LightDirection = Vector3.new(-0.6, -0.8, -1)
	view.Parent = host

	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not root or not root:IsA("BasePart") then
		return
	end
	local world = Instance.new("WorldModel")
	world.Parent = view
	local wasArchivable = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = wasArchivable
	if not copy then
		return
	end
	-- Pasangkan tiap bagian asli dengan salinannya; anak-anaknya berurutan sama karena disalin utuh
	local pairsList: { { Real: BasePart, Copy: BasePart } } = {}
	local function match(real: Instance, twin: Instance)
		local a, b = {}, twin:GetChildren()
		for _, child in ipairs(real:GetChildren()) do
			if child.Archivable then
				table.insert(a, child)
			end
		end
		for index, child in ipairs(a) do
			local other: Instance? = b[index]
			if not other or other.Name ~= child.Name or other.ClassName ~= child.ClassName then
				other = twin:FindFirstChild(child.Name)
			end
			if other then
				if child:IsA("BasePart") and other:IsA("BasePart") then
					table.insert(pairsList, { Real = child, Copy = other })
				end
				match(child, other)
			end
		end
	end
	match(char, copy)
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("Animator") or d:IsA("BillboardGui") or d:IsA("Light") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("Humanoid") then
			d.EvaluateStateMachine = false
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	copy.Parent = world

	local ground = Instance.new("Part")
	ground.Shape = Enum.PartType.Cylinder
	ground.Size = Vector3.new(0.12, 5.2, 5.2)
	ground.Color = Color3.fromRGB(176, 188, 158)
	ground.Material = Enum.Material.SmoothPlastic
	ground.Anchored = true
	ground.CFrame = CFrame.new(0, -3.05, 0) * CFrame.Angles(0, 0, math.rad(90))
	ground.Parent = world

	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.7, 12), Vector3.new(0, -0.25, 0))
	camera.Parent = view
	view.CurrentCamera = camera

	local turn, target = math.rad(196), math.rad(196)
	local dragging: InputObject? = nil
	local lastX = 0
	local grab = Instance.new("TextButton")
	grab.Name = "PutarKarakter"
	grab.BackgroundTransparency = 1
	grab.Text = ""
	grab.Size = UDim2.fromScale(1, 1)
	grab.Parent = host
	grab.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, lastX = input, input.Position.X
		end
	end)
	local links: { RBXScriptConnection } = {}
	table.insert(links, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			target += (input.Position.X - lastX) * 0.012
			lastX = input.Position.X
		end
	end))
	table.insert(links, UserInputService.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
	end))
	table.insert(links, RunService.RenderStepped:Connect(function(dt)
		if not root.Parent then
			return
		end
		turn += (target - turn) * (1 - math.exp(-14 * dt))
		local base = CFrame.Angles(0, turn, 0) * root.CFrame:Inverse()
		for _, pair in ipairs(pairsList) do
			if pair.Real.Parent then
				pair.Copy.CFrame = base * pair.Real.CFrame
			end
		end
	end))
	view.Destroying:Connect(function()
		for _, link in ipairs(links) do
			link:Disconnect()
		end
	end)
end

local function buildCharacterSide(parent: Frame, profile: any, height: number)
	local roomy = height >= 420
	local name = label(parent, localPlayer.DisplayName, 18, UITheme.Ink, UITheme.Bold)
	name.Size = UDim2.new(1, -92, 0, 20)
	name.Position = UDim2.fromOffset(16, 13)
	local title = label(parent, tostring(profile.FarmerTitle or "Petani"), 14, UITheme.Muted)
	title.Size = UDim2.new(1, -92, 0, 17)
	title.Position = UDim2.fromOffset(16, 33)
	local level = box(parent, UITheme.Green, 8)
	level.Size = UDim2.fromOffset(66, 26)
	level.AnchorPoint = Vector2.new(1, 0)
	level.Position = UDim2.new(1, -14, 0, 16)
	local levelText = label(level, "Level " .. tostring(profile.Level or 1), 14, UITheme.Card, UITheme.Bold)
	levelText.Size = UDim2.fromScale(1, 1)
	levelText.TextXAlignment = Enum.TextXAlignment.Center

	local xp = box(parent, Color3.fromRGB(222, 224, 213), 3)
	xp.Size = UDim2.new(1, -32, 0, 5)
	xp.Position = UDim2.fromOffset(16, 58)
	local xpFill = box(xp, UITheme.Green, 3)
	xpFill.Size = UDim2.fromScale(math.clamp((profile.XP or 0) / math.max(1, profile.NextLevelXP or 100), 0.01, 1), 1)

	local toolsH = if roomy then 66 else 0
	local vitalsH = 84
	local stage = box(parent, PORTRAIT, 8)
	stage.Position = UDim2.fromOffset(14, 74)
	stage.Size = UDim2.new(1, -28, 1, -(74 + vitalsH + toolsH + 26))
	stage.ClipsDescendants = true
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(226, 230, 214))
	shade.Parent = stage
	buildPortrait(stage)

	local vitals = Instance.new("Frame")
	vitals.BackgroundTransparency = 1
	vitals.Position = UDim2.new(0, 16, 1, -(vitalsH + toolsH + 12))
	vitals.Size = UDim2.new(1, -32, 0, vitalsH - 8)
	vitals.Parent = parent
	VitalBars.Fill(vitals, false, 14, not roomy)

	if not roomy then
		return
	end
	local levels = profile.ToolLevels or {}
	local tools = {
		{ Picture = "Sarung", Shape = "sarung", Name = "Sarung", Sub = if profile.HasGloves then "Dipakai" else "Belum ada", On = profile.HasGloves == true },
		{ Picture = ({ "Cangkul", "CangkulBaja", "CangkulEmas" })[levels.Cangkul or 1] or "Cangkul", Shape = "cangkul", Name = "Cangkul", Sub = TOOL_NAMES.Cangkul[levels.Cangkul or 1] or "Kayu", On = true },
		{ Picture = ({ "Siram", "PenyiramTembaga", "PenyiramEmas" })[levels.Penyiram or 1] or "Siram", Shape = "siram", Name = "Penyiram", Sub = TOOL_NAMES.Penyiram[levels.Penyiram or 1] or "Kaleng", On = true },
		{ Picture = ({ "Joran", "JoranKarbon", "JoranEmas" })[levels.Joran or 1] or "Joran", Shape = "ikan", Name = "Joran", Sub = TOOL_NAMES.Joran[levels.Joran or 1] or "Bambu", On = true },
	}
	for i, tool in ipairs(tools) do
		local slot = box(parent, CELL, 8)
		slot.Size = UDim2.new(0.25, -13, 0, 58)
		slot.Position = UDim2.new((i - 1) * 0.25, 14 - (i - 1) * 5, 1, -72)
		local picture = Instance.new("Frame")
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.new(1, 0, 0, 40)
		picture.Parent = slot
		local icon = ItemIcons.Put(picture, tool.Picture, 36, tool.Shape, UITheme.Muted)
		if not tool.On then
			icon.Visible = false
			UITheme.Icon(picture, "gembok", 16, Color3.fromRGB(170, 175, 160))
		end
		local sub = label(slot, tool.Sub, 12, UITheme.Muted, UITheme.Medium)
		sub.Size = UDim2.new(1, -4, 0, 14)
		sub.Position = UDim2.new(0, 2, 1, -17)
		sub.TextXAlignment = Enum.TextXAlignment.Center
	end
end

-- ===== Jendela =====
function InventoryPanel.Open(profile: any, tab: string?)
	if tab and table.find(TABS, tab) then
		activeTab = tab
	end
	local stage = hooks.BeginModal(true)
	local camera = Workspace.CurrentCamera
	local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local winW = math.clamp(math.floor(vp.X - 24), 320, 960)
	local winH = math.clamp(math.floor(vp.Y - 72), 280, 580)
	local sideW = if winW < 620 then 0 elseif winH < 420 then 236 else 292
	local pad = 12

	local win = Instance.new("TextButton") -- tombol kosong supaya klik di dalam jendela tidak menutupnya
	win.Name = "JendelaTas"
	win.AutoButtonColor = false
	win.Text = ""
	win.Size = UDim2.fromOffset(winW, winH)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.BackgroundColor3 = UITheme.Window
	win.BorderSizePixel = 0
	win.Parent = stage
	hooks.Corner(win, 8)
	openWindow = win

	if sideW > 0 then
		local side = box(win, UITheme.Card, 8)
		side.Position = UDim2.fromOffset(pad, pad)
		side.Size = UDim2.new(0, sideW, 1, -pad * 2)
		buildCharacterSide(side, profile, winH)
	end

	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	local rightX = if sideW > 0 then sideW + pad * 2 else pad
	right.Position = UDim2.fromOffset(rightX, 0)
	right.Size = UDim2.new(1, -(rightX + pad), 1, 0)
	right.Parent = win

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 58)
	header.Parent = right
	local heading = label(header, "Tas", 22, UITheme.Ink, UITheme.Bold)
	heading.Size = UDim2.new(1, -170, 0, 24)
	heading.Position = UDim2.fromOffset(4, 9)
	local capacity = label(header, "", 14, UITheme.Muted)
	capacity.Size = UDim2.new(1, -170, 0, 17)
	capacity.Position = UDim2.fromOffset(4, 33)
	local purse = box(header, UITheme.Card, 8)
	purse.AnchorPoint = Vector2.new(1, 0.5)
	purse.Position = UDim2.new(1, -56, 0.5, 0)
	purse.Size = UDim2.fromOffset(98, 34)
	local coin = Instance.new("Frame")
	coin.BackgroundTransparency = 1
	coin.Size = UDim2.new(0, 34, 1, 0)
	coin.Parent = purse
	ItemIcons.Put(coin, "Koin", 24, "karung", UITheme.Wood)
	local money = label(purse, "", 15, UITheme.Wood, UITheme.Bold)
	money.Size = UDim2.new(1, -42, 1, 0)
	money.Position = UDim2.fromOffset(34, 0)
	hooks.CloseButton(header).Position = UDim2.new(1, 0, 0.5, 0)

	local top = 58
	if sideW == 0 then
		local strip = box(right, UITheme.Card, 8)
		strip.Position = UDim2.fromOffset(0, top)
		strip.Size = UDim2.new(1, 0, 0, 78)
		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.Position = UDim2.fromOffset(12, 8)
		inner.Size = UDim2.new(1, -24, 1, -14)
		inner.Parent = strip
		VitalBars.Fill(inner, false, 10)
		top += 86
	end

	-- Saringan
	local tabs = box(right, UITheme.Card, 8)
	tabs.Position = UDim2.fromOffset(0, top)
	tabs.Size = UDim2.new(1, 0, 0, 38)
	local tabButtons: { [string]: { Button: TextButton, Text: TextLabel } } = {}
	for i, tabName in ipairs(TABS) do
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundColor3 = UITheme.Green
		b.Size = UDim2.new(1 / #TABS, -6, 1, -8)
		b.Position = UDim2.new((i - 1) / #TABS, 3, 0, 4)
		b.Parent = tabs
		hooks.Corner(b, 6)
		local t = label(b, tabName, 14, UITheme.Ink, UITheme.Bold)
		t.Size = UDim2.fromScale(1, 1)
		t.TextXAlignment = Enum.TextXAlignment.Center
		tabButtons[tabName] = { Button = b, Text = t }
	end

	-- Rincian barang
	local narrow = winW - rightX - pad < 460 -- HP tegak: tombol pindah ke bawah teks
	local detailH = if narrow then 168 elseif winH < 420 then 92 else 124
	local detail = box(right, UITheme.Card, 8)
	detail.AnchorPoint = Vector2.new(0, 1)
	detail.Position = UDim2.new(0, 0, 1, -pad)
	detail.Size = UDim2.new(1, 0, 0, detailH)
	local pictureSize = if narrow then 66 else detailH - 24
	local pictureBox = box(detail, CELL, 8)
	pictureBox.Position = UDim2.fromOffset(12, 12)
	pictureBox.Size = UDim2.fromOffset(pictureSize, pictureSize)
	local textX = pictureSize + 26
	local buttonW = 126
	local textTrim = if narrow then textX + 12 else textX + buttonW + 22
	local dName = label(detail, "", 17, UITheme.Ink, UITheme.Bold)
	dName.Position = UDim2.fromOffset(textX, 11)
	dName.Size = UDim2.new(1, -textTrim, 0, 20)
	local dKind = label(detail, "", 13, UITheme.Wood, UITheme.Medium)
	dKind.Position = UDim2.fromOffset(textX, 32)
	dKind.Size = UDim2.new(1, -textTrim, 0, 16)
	local dDesc = label(detail, "", 13, UITheme.Muted)
	dDesc.Position = UDim2.fromOffset(textX, 51)
	dDesc.Size = UDim2.new(1, -textTrim, 1, if narrow then -104 else -58)
	dDesc.TextWrapped = true
	dDesc.TextYAlignment = Enum.TextYAlignment.Top

	local function button(color: Color3, textColor: Color3, y: number, h: number): TextButton
		local b = Instance.new("TextButton")
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.BackgroundColor3 = color
		b.TextColor3 = textColor
		b.Font = UITheme.Bold
		b.TextSize = 14
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -12, 0, y)
		b.Size = UDim2.fromOffset(buttonW, h)
		b.Parent = detail
		hooks.Corner(b, 8)
		hooks.Feel(b, nil, 1)
		return b
	end
	local useBtn = button(UITheme.Green, UITheme.Card, 14, if winH < 420 then 34 else 42)
	local dropBtn = button(UITheme.Card, UITheme.Danger, if winH < 420 then 54 else 66, if winH < 420 then 26 else 32)
	hooks.Stroke(dropBtn, UITheme.Line, 1)
	if narrow then
		for i, b in ipairs({ useBtn, dropBtn }) do
			b.AnchorPoint = Vector2.new(0, 1)
			b.Position = UDim2.new((i - 1) * 0.5, if i == 1 then 12 else 4, 1, -10)
			b.Size = UDim2.new(0.5, -16, 0, 34)
		end
	end

	-- Kisi barang
	local gridTop = top + 46
	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(0, gridTop)
	grid.Size = UDim2.new(1, 0, 1, -(gridTop + detailH + pad + 8))
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollBarThickness = 5
	grid.ScrollBarImageColor3 = Color3.fromRGB(168, 172, 156)
	grid.Parent = right
	local innerW = winW - rightX - pad - 8
	local columns = math.max(3, math.floor(innerW / 98))
	local cell = math.floor((innerW - (columns - 1) * 8) / columns)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell, math.min(cell, 104))
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local current: any = profile
	local entries: { Entry } = {}
	local strokes: { [string]: UIStroke } = {}
	local selected: Entry? = nil
	local sureToDrop = false

	local function showDetail(entry: Entry?)
		for key, stroke in pairs(strokes) do
			local on = entry ~= nil and key == entry.Bucket .. "/" .. entry.Id
			stroke.Color = if on then UITheme.Green else UITheme.Line
			stroke.Thickness = if on then 2 else 1
		end
		selected = entry
		sureToDrop = false
		useBtn.Visible, dropBtn.Visible = entry ~= nil, entry ~= nil
		if not entry then
			chosen = nil
			ItemIcons.Put(pictureBox, "Tas", pictureSize - 14, "tas", UITheme.Muted)
			dName.Text = if activeTab == "Semua" then "Tasmu masih kosong" else "Belum ada " .. string.lower(activeTab)
			dKind.Text = "Bibit dan bekal dijual di toko desa"
			dDesc.Text = "Hasil panen, ikan tangkapan, bibit, dan bekal akan muncul di sini."
			return
		end
		chosen = entry.Bucket .. "/" .. entry.Id
		ItemIcons.Put(pictureBox, entry.Picture, pictureSize - 10, entry.Shape, entry.Tint)
		dName.Text = entry.Name
		dKind.Text = if narrow then entry.Note else entry.Kind .. "  •  " .. entry.Note
		dDesc.Text = UITheme.Clean(string.gsub(entry.Desc, "^%[IKAN SECRET!%]%s*", ""))
		useBtn.Text = if entry.Action == "Seed" then (if hooks.ActiveSeed() == entry.Id then "Sedang Dipakai" else "Pakai Bibit") elseif entry.Action == "Eat" then "Santap" elseif entry.Action == "Field" then "Cara Pakai" elseif entry.Action == "Info" then "Kegunaan" else "Cara Menjual"
		dropBtn.Text = "Buang 1"
	end

	local function render()
		entries = collect(current)
		local slots = math.clamp(tonumber(current.BackpackSlots) or 12, 12, TOTAL_SLOTS)
		local bag = if type(current.BackpackName) == "string" and #current.BackpackName > 0 then current.BackpackName else "Kantong Awal"
		capacity.Text = if narrow then string.format("%d dari %d tempat terisi", #entries, slots) else string.format("%s  •  %d dari %d tempat terisi", bag, #entries, slots)
		capacity.TextColor3 = if #entries >= slots then UITheme.Danger else UITheme.Muted
		money.Text = tostring(current.Money or 0)
		for name, item in pairs(tabButtons) do
			local on = name == activeTab
			item.Button.BackgroundTransparency = if on then 0 else 1
			item.Text.TextColor3 = if on then UITheme.Card else UITheme.Ink
		end
		for _, child in ipairs(grid:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(strokes)

		local shown: { Entry } = {}
		for _, entry in ipairs(entries) do
			if activeTab == "Semua" or entry.Tab == activeTab then
				table.insert(shown, entry)
			end
		end
		local keep: Entry? = nil
		for i, entry in ipairs(shown) do
			local key = entry.Bucket .. "/" .. entry.Id
			local c = Instance.new("TextButton")
			c.Name = entry.Id
			c.LayoutOrder = i
			c.AutoButtonColor = false
			c.BorderSizePixel = 0
			c.BackgroundColor3 = UITheme.Card
			c.Text = ""
			c.Parent = grid
			hooks.Corner(c, 8)
			hooks.Feel(c, nil, 1)
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Color = UITheme.Line
			stroke.Parent = c
			strokes[key] = stroke
			local picture = Instance.new("Frame")
			picture.BackgroundTransparency = 1
			picture.Position = UDim2.fromOffset(0, 5)
			picture.Size = UDim2.new(1, 0, 1, -29)
			picture.Parent = c
			ItemIcons.Put(picture, entry.Picture, math.min(cell, 104) - 34, entry.Shape, entry.Tint)
			local caption = label(c, if SHORT[entry.Id] then SHORT[entry.Id] elseif entry.Tab == "Ikan" then (string.gsub(entry.Name, "^Ikan ", "")) else entry.Id, 13, UITheme.Ink, UITheme.Medium)
			caption.AnchorPoint = Vector2.new(0, 1)
			caption.Position = UDim2.new(0, 6, 1, -5)
			caption.Size = UDim2.new(1, -12, 0, 16)
			caption.TextXAlignment = Enum.TextXAlignment.Center
			if entry.Qty > 1 then
				local qty = label(c, "x" .. tostring(entry.Qty), 13, UITheme.Ink, UITheme.Bold)
				qty.AnchorPoint = Vector2.new(1, 0)
				qty.Position = UDim2.new(1, -7, 0, 5)
				qty.Size = UDim2.fromOffset(40, 15)
				qty.TextXAlignment = Enum.TextXAlignment.Right
			end
			if entry.Tag then
				local mark = box(c, entry.Tag, 4)
				mark.Position = UDim2.fromOffset(8, 9)
				mark.Size = UDim2.fromOffset(8, 8)
			end
			c.MouseButton1Click:Connect(function()
				AudioController.PlaySFX("Click")
				showDetail(entry)
			end)
			if chosen == key then
				keep = entry
			end
		end
		if activeTab == "Semua" then
			for i = #shown + 1, slots do
				local empty = box(grid, CELL, 8)
				empty.LayoutOrder = i
				empty.BackgroundTransparency = 0.35
			end
			if slots < TOTAL_SLOTS then
				local locked = box(grid, CELL, 8)
				locked.LayoutOrder = slots + 1
				locked.BackgroundTransparency = 0.35
				local lock = Instance.new("Frame")
				lock.BackgroundTransparency = 1
				lock.Size = UDim2.new(1, 0, 1, -26)
				lock.Parent = locked
				UITheme.Icon(lock, "gembok", 20, Color3.fromRGB(170, 175, 160))
				local more = label(locked, "+" .. tostring(TOTAL_SLOTS - slots) .. " lewat misi", 12, UITheme.Muted)
				more.AnchorPoint = Vector2.new(0, 1)
				more.Position = UDim2.new(0, 3, 1, -7)
				more.Size = UDim2.new(1, -6, 0, 15)
				more.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
		showDetail(keep or shown[1])
	end

	for name, item in pairs(tabButtons) do
		item.Button.MouseButton1Click:Connect(function()
			AudioController.PlaySFX("Click")
			activeTab = name
			grid.CanvasPosition = Vector2.zero
			render()
		end)
	end

	useBtn.MouseButton1Click:Connect(function()
		local entry = selected
		if not entry then
			return
		end
		AudioController.PlaySFX("Click")
		if entry.Action == "Seed" then
			hooks.UseSeed(entry.Id)
			hooks.Close()
		elseif entry.Action == "Eat" then
			hooks.Fire("UseFood", entry.Id) -- jendela tetap terbuka supaya bilahnya terlihat terisi
		elseif entry.Action == "Field" then
			hooks.Toast({ Title = "Cara Memakai " .. entry.Name, Message = "Dekati petak ladang yang membutuhkannya, lalu tekan E dan pilih barang ini.", Kind = "Info" })
		elseif entry.Action == "Info" then
			hooks.Toast({ Title = entry.Name, Message = entry.Desc, Kind = "Info" })
		else
			hooks.Toast({ Title = "Dijual di Pasar Desa", Message = "Bawa " .. entry.Name .. " ke Pasar Desa di gang timur. " .. entry.Note .. ".", Kind = "Info" })
		end
	end)
	dropBtn.MouseButton1Click:Connect(function()
		local entry = selected
		if not entry then
			return
		end
		if not sureToDrop then
			sureToDrop = true
			dropBtn.Text = "Yakin buang?"
			return
		end
		AudioController.PlaySFX("Click")
		hooks.Fire("ShopAction", { Action = "DiscardItem", Bucket = entry.Bucket, Id = entry.Id, Qty = 1 })
	end)

	refreshOpen = function(nextProfile: any)
		current = nextProfile
		render()
	end
	win.Destroying:Connect(function()
		if openWindow == win then
			openWindow, refreshOpen = nil, nil
		end
	end)
	render()

	-- Muncul lembut: sedikit naik, tanpa memantul
	win.Position = UDim2.new(0.5, 0, 0.5, 10)
	TweenService:Create(win, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
end

-- Data pemain berubah (makan, buang, beli): isi jendela ikut diperbarui tanpa menutupnya
function InventoryPanel.Refresh(profile: any)
	if openWindow and openWindow.Parent and refreshOpen then
		refreshOpen(profile)
	end
end

return InventoryPanel
