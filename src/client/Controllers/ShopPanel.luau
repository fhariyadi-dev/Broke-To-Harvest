--!strict
-- StarterPlayerScripts/Controllers/ShopPanel.luau
-- TOKO BERGAMBAR: kartu barang dengan gambar, manfaat singkat, harga, dan tombol beli. Pasar punya sisi jual & beli.
-- Harga dan syaratnya diperiksa ulang oleh server; panel ini hanya menampilkan.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)

local ShopPanel = {}

type Card = {
	Picture: string, Badge: string?, Shape: string, Name: string, Note: string, Tint: Color3, Price: string?, Tag: string?,
	Button: string, Look: string, Action: (() -> ())?, More: (() -> ())?,
}

local TITLES: { [string]: { string } } = {
	TokoBibit = { "Toko Bibit", "Sesuaikan dengan musimnya" },
	TokoPeralatan = { "Toko Peralatan", "Alat, joran, pupuk, dan pakan ternak" },
	TokoPestisida = { "Toko Obat Tanaman", "Pilih obat sesuai penyebab sakitnya" },
	PasarDesa = { "Pasar Desa", "Jual hasilmu dan beli bekal" },
}
-- Manfaat singkat; keterangan lengkapnya tetap di Kitab Tani & rincian tas
local BENEFITS: { [string]: string } = {
	PupukOrganik = "Tumbuh 35% lebih cepat", PestisidaNabati = "Mengusir ulat dan hama", Bakterisida = "Menyembuhkan layu bakteri", Fungisida = "Membasmi jamur daun",
	CangkulBaja = "Tenaga hemat 50%, tumbuh +20%", CangkulEmas = "Tenaga hemat 70%, tumbuh +40%",
	PenyiramTembaga = "Ikut menyiram 1 petak sebelah", PenyiramEmas = "Ikut menyiram 3 petak sebelah",
	JoranKarbon = "Tarikan +18%, ikan langka 1,6x", JoranEmas = "Tarikan +35%, ikan langka 2,5x", Dedak = "Pakan ayam petelur",
}
local SHORT: { [string]: string } = {
	PupukOrganik = "Pupuk Organik", CangkulEmas = "Cangkul Emas", PenyiramEmas = "Penyiram Emas", JoranKarbon = "Joran Karbon", JoranEmas = "Joran Emas", AirMineral = "Air Pegunungan", NasiLiwet = "Nasi Desa",
}
local ORDER = { "Pupuk", "Pakan", "Obat", "Konsumsi", "Alat" }

local openShop: string? = nil
local openBody: ScrollingFrame? = nil
local redraw: ((any) -> ())? = nil
local quantity = 1
local market = "Jual"

local function festival(profile: any): number
	local day = math.max(1, tonumber(profile.Day) or 1)
	return if Workspace:GetAttribute("MarketFestivalActive") == true or profile.HasCompletedEnding == true or (day >= 5 and day % 5 == 0) then 1.25 else 1
end

local function hotCrop(profile: any): string
	return CropConfig.Order[((math.max(1, tonumber(profile.Day) or 1) - 1) % #CropConfig.Order) + 1]
end

local function foodNote(item: any): string
	local gains = {}
	for _, g in ipairs({ { "HungerRestore", "Makan" }, { "ThirstRestore", "Minum" }, { "EnergyRestore", "Energi" }, { "HealthRestore", "Sehat" } }) do
		if (item[g[1]] or 0) > 0 and #gains < 2 then
			table.insert(gains, g[2] .. " +" .. tostring(item[g[1]]))
		end
	end
	return table.concat(gains, ", ")
end

local function buyCards(shopId: string, profile: any, hooks: any): { Card }
	local list: { Card } = {}
	local money = tonumber(profile.Money) or 0
	if shopId == "TokoBibit" then
		local hot = hotCrop(profile)
		for _, id in ipairs(CropConfig.Order) do
			local crop = CropConfig.Crops[id]
			local price = crop.SeedPrice * quantity
			local sell = if id == hot then math.floor(crop.SellPrice * 1.35) else crop.SellPrice
			table.insert(list, {
				Picture = id, Shape = UITheme.CropIcon(id), Badge = "Bibit" .. id, Name = crop.DisplayName, Note = "Laku " .. tostring(sell) .. ". Musim " .. string.lower(crop.SeasonLabel), Tint = PanelKit.Tints.Green,
				Price = tostring(price), Tag = if id == hot then "Dicari +35%" else nil, Button = if money >= price then "Beli" else "Koin kurang", Look = if money >= price then "utama" else "mati",
				Action = function()
					hooks.Fire("ShopAction", { Action = "BuySeed", Id = id, Qty = quantity })
				end,
				More = function()
					hooks.CropGuide(id)
				end,
			})
		end
		return list
	end
	local ids = {}
	for id, item in pairs(ShopConfig.Items) do
		if (item :: any).Shop == shopId then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ia: any, ib: any = ShopConfig.Items[a], ShopConfig.Items[b]
		local ra, rb = table.find(ORDER, ia.Category) or 9, table.find(ORDER, ib.Category) or 9
		if ra ~= rb then
			return ra < rb
		end
		if ia.Upgrade ~= ib.Upgrade then
			return (ia.Upgrade or "") < (ib.Upgrade or "")
		end
		return ia.Price < ib.Price
	end)
	local levels = profile.ToolLevels or {}
	for _, id in ipairs(ids) do
		local item: any = ShopConfig.Items[id]
		local tool = item.Category == "Alat"
		local count = if tool then 1 else quantity
		local price = item.Price * count
		local button, look = if tool then "Tingkatkan" else "Beli", "utama"
		if tool then
			local now = tonumber(levels[item.Upgrade]) or 1
			if now >= item.Tier then
				button, look = "Sudah punya", "mati"
			elseif now < item.RequiresTier then
				button, look = "Perlu Tk. " .. tostring(item.RequiresTier), "mati"
			end
		end
		if look == "utama" and money < price then
			button, look = "Koin kurang", "mati"
		end
		table.insert(list, {
			Picture = id, Shape = UITheme.ItemIcon(id), Name = SHORT[id] or (string.gsub(item.DisplayName, " %(Lv%. %d%)", "")), Note = BENEFITS[id] or foodNote(item),
			Tint = if tool then PanelKit.Tints.Blue elseif item.Category == "Obat" then PanelKit.Tints.Clay elseif item.Category == "Konsumsi" then PanelKit.Tints.Sand else PanelKit.Tints.Green,
			Price = tostring(price), Tag = if tool then "Tingkat " .. tostring(item.Tier) else nil, Button = button, Look = look,
			Action = function()
				hooks.Fire("ShopAction", { Action = "BuyItem", Id = id, Qty = count })
			end,
			More = nil,
		})
	end
	return list
end

local function sellCards(profile: any, hooks: any): ({ Card }, number, number)
	local list: { Card } = {}
	local bonus, hot = festival(profile), hotCrop(profile)
	local crops, fishes = 0, 0
	for _, premium in ipairs({ true, false }) do
		for _, id in ipairs(CropConfig.Order) do
			local qty = tonumber((profile[if premium then "PremiumHarvests" else "Harvests"] or {})[id]) or 0
			if qty > 0 then
				local crop = CropConfig.Crops[id]
				local each = math.floor(crop.SellPrice * (if premium then 1.25 else 1) * (if id == hot then 1.35 else 1) * bonus)
				crops += each * qty
				table.insert(list, {
					Picture = id, Shape = UITheme.CropIcon(id), Name = crop.DisplayName, Note = tostring(qty) .. " buah, @" .. tostring(each), Tint = PanelKit.Tints.Green,
					Price = tostring(each * qty), Tag = if premium then "Unggul" elseif id == hot then "Dicari +35%" else nil, Button = "", Look = "", Action = nil, More = nil,
				})
			end
		end
	end
	for _, id in ipairs({ "Telur", "Susu" }) do
		local item: any, qty = ShopConfig.Items[id], tonumber((profile.Items or {})[id]) or 0
		if qty > 0 then
			local each = math.floor(item.SellPrice * bonus)
			table.insert(list, {
				Picture = id, Shape = "kotak", Name = item.DisplayName, Note = tostring(qty) .. " buah, @" .. tostring(each), Tint = PanelKit.Tints.Sand,
				Price = tostring(each * qty), Tag = nil, Button = "Jual semua", Look = "kayu",
				Action = function()
					hooks.Fire("ShopAction", { Action = "SellItem", Id = id, Qty = qty })
				end,
				More = nil,
			})
		end
	end
	for _, id in ipairs(FishConfig.Order) do
		local fish, qty = FishConfig.Fish[id], tonumber((profile.Fish or {})[id]) or 0
		if fish and qty > 0 then
			local each = math.floor(fish.SellPrice * bonus)
			local rare = fish.Rarity == "SECRET"
			if not rare then
				fishes += each * qty
			end
			table.insert(list, {
				Picture = id, Shape = "ikan", Name = fish.DisplayName, Note = tostring(qty) .. " ekor, @" .. tostring(each), Tint = PanelKit.Tints.Blue,
				Price = tostring(each), Tag = if rare then "Legendaris" else nil, Button = "Jual 1", Look = "kayu",
				Action = function()
					hooks.Fire("ShopAction", { Action = "SellFish", Id = id })
				end,
				More = nil,
			})
		end
	end
	return list, crops, fishes
end

local function drawCard(parent: Instance, card: Card, x: number, y: number, w: number, h: number, big: number)
	local box = PanelKit.Box(parent, UITheme.Card, 8)
	box.Name = "Kartu" .. card.Picture
	box.Position = UDim2.fromOffset(x, y)
	box.Size = UDim2.fromOffset(w, h)
	local stage = PanelKit.Box(box, card.Tint, 7)
	stage.Position = UDim2.fromOffset(6, 6)
	stage.Size = UDim2.new(1, -12, 0, big + 14)
	PanelKit.Picture(stage, card.Picture, big, UDim2.new(0.5, -big / 2, 0.5, -big / 2), card.Shape)
	if card.Tag then
		local tag = PanelKit.Box(stage, UITheme.Wood, 6)
		tag.Size = UDim2.fromOffset(#card.Tag * 6 + 14, 18)
		tag.AnchorPoint = Vector2.new(0, 1)
		tag.Position = UDim2.new(0, 5, 1, -5)
		local lbl = PanelKit.Text(tag, card.Tag, 11, UITheme.Card, UITheme.Bold)
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.Size = UDim2.fromScale(1, 1)
	end
	if card.Badge then
		-- Kantong bibit kecil di sudut: yang dibeli bibitnya, gambarnya hasil panennya
		PanelKit.Picture(stage, card.Badge, 38, UDim2.new(1, -42, 1, -42), "bibit")
	end
	if card.More then
		local help = PanelKit.Button(stage, "?", "kedua", card.More)
		help.Name = "CaraTanam"
		help.AnchorPoint = Vector2.new(1, 0)
		help.Position = UDim2.new(1, -5, 0, 5)
		help.Size = UDim2.fromOffset(26, 26)
	end
	local top = big + 25
	local name = PanelKit.Text(box, card.Name, 15, UITheme.Ink, UITheme.Bold)
	name.Position = UDim2.fromOffset(10, top)
	name.Size = UDim2.new(1, -20, 0, 18)
	local note = PanelKit.Text(box, card.Note, 13, UITheme.Muted)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top
	note.Position = UDim2.fromOffset(10, top + 19)
	note.Size = UDim2.new(1, -20, 0, 31)
	local bottom = h - 40
	if card.Price then
		PanelKit.Coin(box, card.Price, 15, UDim2.fromOffset(8, bottom + 6), 66)
	end
	if card.Button ~= "" then
		local btn = PanelKit.Button(box, card.Button, card.Look, card.Action)
		btn.TextSize = 13
		btn.AnchorPoint = Vector2.new(1, 0)
		btn.Position = UDim2.new(1, -8, 0, bottom)
		btn.Size = UDim2.new(1, -86, 0, 32)
	end
end

local function chips(parent: Instance, y: number, names: { string }, active: string, wide: number, onPick: (string) -> ())
	for i, name in ipairs(names) do
		local chip = PanelKit.Button(parent, name, if name == active then "utama" else "kedua", function()
			onPick(name)
		end)
		if name ~= active then
			chip.BackgroundColor3 = UITheme.Card
		end
		chip.Position = UDim2.fromOffset((i - 1) * (wide + 6), y)
		chip.Size = UDim2.fromOffset(wide, 32)
	end
end

function ShopPanel.Open(shopId: string, profile: any, hooks: any)
	local meta = TITLES[shopId] or { "Toko Desa", "Silakan berbelanja" }
	local window = PanelKit.Window(meta[1], meta[2], 800, 560, tonumber(profile.Money) or 0)
	openShop, openBody = shopId, window.Body
	local gap = 10
	local inner = window.Width - 24 - 8
	local compact = window.Height < 420 or inner < 520
	local columns, cardW = PanelKit.Columns(inner, if compact then 150 else 180, gap)
	local big = if compact then 66 else 84
	local cardH = big + 25 + 52 + 44

	local function draw(now: any)
		local body = window.Body
		body:ClearAllChildren()
		if window.Money then
			window.Money.Text = tostring(now.Money or 0)
		end
		local y = 0
		local selling = false
		if shopId == "PasarDesa" then
			chips(body, y, { "Jual", "Beli" }, market, 92, function(name)
				market = name
				draw(now)
			end)
			selling = market == "Jual"
		end
		if not selling then
			local lbl = PanelKit.Text(body, "Jumlah", 13, UITheme.Muted, UITheme.Medium)
			lbl.TextXAlignment = Enum.TextXAlignment.Right
			lbl.Position = UDim2.fromOffset(inner - 222, y)
			lbl.Size = UDim2.fromOffset(64, 32)
			for i, amount in ipairs({ 1, 5, 10 }) do
				local chip = PanelKit.Button(body, tostring(amount), if quantity == amount then "utama" else "kedua", function()
					quantity = amount
					draw(now)
				end)
				if quantity ~= amount then
					chip.BackgroundColor3 = UITheme.Card
				end
				chip.Position = UDim2.fromOffset(inner - 150 + (i - 1) * 50, y)
				chip.Size = UDim2.fromOffset(46, 32)
			end
			if shopId == "TokoBibit" then
				local hint = PanelKit.Text(body, "Dicari pasar: " .. CropConfig.Crops[hotCrop(now)].DisplayName, 14, UITheme.Ink, UITheme.Medium)
				hint.Position = UDim2.fromOffset(6, y)
				hint.Size = UDim2.fromOffset(math.max(60, inner - 236), 32)
			end
		end
		y += 42

		local list: { Card } = {}
		if selling then
			local crops, fishes
			list, crops, fishes = sellCards(now, hooks)
			local half = math.floor((inner - gap) / 2)
			for i, sale in ipairs({ { if inner < 420 then "Panen" else "Jual semua panen", crops, "SellAll" }, { if inner < 420 then "Ikan" else "Jual semua ikan", fishes, "SellAllFish" } }) do
				local value: any = sale[2]
				local btn = PanelKit.Button(body, tostring(sale[1]) .. " (" .. tostring(value) .. ")", if value > 0 then "utama" else "mati", function()
					hooks.Fire("ShopAction", { Action = sale[3], IncludeSecret = false })
				end)
				btn.Position = UDim2.fromOffset((i - 1) * (half + gap), y)
				btn.Size = UDim2.fromOffset(half, 40)
			end
			y += 50
			if #list == 0 then
				local empty = PanelKit.Box(body, UITheme.Card, 8)
				empty.Position = UDim2.fromOffset(0, y)
				empty.Size = UDim2.fromOffset(inner, 116)
				PanelKit.Picture(empty, "Panen", 72, UDim2.fromOffset(20, 22), "panen")
				local lbl = PanelKit.Text(empty, "Belum ada yang bisa dijual. Panen ladangmu, pancing ikan, atau ambil telur di kandang ayam.", 15, UITheme.Muted)
				lbl.TextWrapped = true
				lbl.Position = UDim2.fromOffset(110, 20)
				lbl.Size = UDim2.new(1, -130, 0, 76)
				y += 126
			end
		else
			list = buyCards(shopId, now, hooks)
		end
		for index, card in ipairs(list) do
			local col, row = (index - 1) % columns, (index - 1) // columns
			drawCard(body, card, col * (cardW + gap), y + row * (cardH + gap), cardW, cardH, big)
		end
		y += math.ceil(#list / columns) * (cardH + gap)
		PanelKit.Fit(window, y - gap)
	end
	redraw = draw
	draw(profile)
end

-- Dipanggil setiap kali data pemain berubah, supaya koin & tombolnya langsung sesuai
function ShopPanel.Refresh(profile: any)
	if redraw and openBody and openBody.Parent and openBody.Parent.Parent then
		local spot = openBody.CanvasPosition
		redraw(profile)
		openBody.CanvasPosition = spot
	else
		redraw, openBody, openShop = nil, nil, nil
	end
end

return ShopPanel
