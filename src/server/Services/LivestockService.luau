--!strict
-- ServerScriptService/Services/LivestockService.luau
-- Merawat ternak: beri pakan sekali sehari -> telur/susu -> kotoran diangkut -> pupuk organik.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LivestockConfig = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("LivestockConfig"))
local ShopConfig = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("ShopConfig"))
local Builder = require(script.Parent:WaitForChild("LivingVillageBuilder"))

local LivestockService = {}

local Data: any = nil
local Energy: any = nil
local ToolVisual: any = nil
local record: (Player, string, number) -> ()
local cutAt: { [Instance]: number } = {}

type PenState = { FedDay: number, ReadyAt: number, Pending: number, Dung: number }

local function today(profile: any): number
	return math.max(1, math.floor(tonumber(profile.Day) or 1))
end

function LivestockService.StateOf(profile: any, kind: string): PenState
	local saved = profile.Livestock.Pens[kind]
	if type(saved) ~= "table" then
		saved = { FedDay = 0, ReadyAt = 0, Pending = 0, Dung = 1 }
		profile.Livestock.Pens[kind] = saved
	end
	saved.FedDay = tonumber(saved.FedDay) or 0
	saved.ReadyAt = tonumber(saved.ReadyAt) or 0
	saved.Pending = math.clamp(tonumber(saved.Pending) or 0, 0, 12)
	saved.Dung = math.clamp(tonumber(saved.Dung) or 0, 0, LivestockConfig.DUNG_MAX)
	return saved
end

function LivestockService.Refresh(player: Player)
	local profile = Data.Get(player)
	if not profile or not profile.Livestock then
		return
	end
	local now = os.time()
	for kind, view in pairs(Builder.GetPenViews()) do
		local pen = LivestockConfig.Pens[kind]
		local state = LivestockService.StateOf(profile, kind)
		local fed = state.FedDay >= today(profile)
		local ready = state.Pending > 0 and now >= state.ReadyAt
		view.Feed.Enabled = not fed
		view.Feed.ActionText = "Beri " .. (if pen.Feed == "Dedak" then "dedak" else "rumput") .. " (" .. tostring(pen.FeedQty) .. ")"
		view.Dung.Enabled = state.Dung > 0
		Builder.ShowPenProp(kind .. "Pakan", if pen.Feed == "Dedak" then "PakanDedak" else "PakanRumput", pen.FeedAt, fed)
		if view.Product and pen.ProductAt then
			view.Product.Enabled = ready
			view.Product.ActionText = (pen.ProductLabel or "Ambil") .. " (" .. tostring(state.Pending) .. ")"
			Builder.ShowPenProp(kind .. "Hasil", if pen.Product == "Telur" then "SarangTelur" else "EmberSusu", pen.ProductAt, ready)
		end
		for i = 1, LivestockConfig.DUNG_MAX do
			local shift = Vector3.new((i - 2) * 1.5, 0, (i % 2) * 1.1)
			Builder.ShowPenProp(kind .. "Kotoran" .. tostring(i), "TumpukKotoran", pen.DungAt + shift, state.Dung >= i)
		end
	end
end

local function feed(player: Player, kind: string)
	local pen = LivestockConfig.Pens[kind]
	local profile = Data.Get(player)
	local state = LivestockService.StateOf(profile, kind)
	if state.FedDay >= today(profile) then
		return
	end
	local have = tonumber(profile.Items[pen.Feed]) or 0
	if have < pen.FeedQty then
		local where = if pen.Feed == "Dedak" then "Beli dedak di Toko Peralatan." else "Potong rumput gajah di timur kandang ayam."
		Data.Notify(player, "Pakannya Kurang", "Butuh " .. tostring(pen.FeedQty) .. " " .. ShopConfig.Items[pen.Feed].DisplayName .. ", kamu punya " .. tostring(have) .. ". " .. where, "Warning")
		return
	end
	Data.AddCount(profile.Items, pen.Feed, -pen.FeedQty)
	state.FedDay = today(profile)
	state.Dung = math.min(LivestockConfig.DUNG_MAX, state.Dung + 1)
	if pen.Product then
		-- Hasil kemarin yang belum diambil tidak hilang
		state.Pending = math.min(12, state.Pending + pen.ProductQty)
		state.ReadyAt = os.time() + pen.WaitSeconds
	end
	ToolVisual.Swing(player, "Plant")
	Data.AddXP(player, LivestockConfig.FEED_XP)
	Data.Notify(player, pen.Name .. " Sudah Makan", pen.Fact, "Education")
	record(player, "PensFed", 1)
	LivestockService.Refresh(player)
end

local function collect(player: Player, kind: string)
	local pen = LivestockConfig.Pens[kind]
	local profile = Data.Get(player)
	local state = LivestockService.StateOf(profile, kind)
	if not pen.Product or state.Pending <= 0 or os.time() < state.ReadyAt or not Data.CanStoreItem(player, "Items", pen.Product) then
		return
	end
	local qty = state.Pending
	state.Pending = 0
	Data.AddCount(profile.Items, pen.Product, qty)
	Data.AddXP(player, LivestockConfig.COLLECT_XP)
	Data.Notify(player, "+" .. tostring(qty) .. " " .. ShopConfig.Items[pen.Product].DisplayName, "Pakai untuk memasak di Dapur Warga, atau jual di Pasar Desa.", "Success")
	if pen.Product == "Telur" then
		record(player, "EggsCollected", qty)
	else
		Data.Sync(player)
	end
	LivestockService.Refresh(player)
end

local function clean(player: Player, kind: string)
	local profile = Data.Get(player)
	local state = LivestockService.StateOf(profile, kind)
	if state.Dung <= 0 then
		return
	end
	state.Dung -= 1
	local store = profile.Livestock
	store.Dung = (tonumber(store.Dung) or 0) + 1
	local note = "Satu tumpuk lagi untuk menjadi pupuk."
	if store.Dung >= LivestockConfig.DUNG_PER_FERTILIZER then
		store.Dung -= LivestockConfig.DUNG_PER_FERTILIZER
		store.Compost = (tonumber(store.Compost) or 0) + 1
		note = "Cukup untuk 1 pupuk organik. Ambil di kotak kompos."
	end
	ToolVisual.Swing(player, "Till")
	Data.AddXP(player, LivestockConfig.CLEAN_XP)
	Data.Notify(player, "Kotoran Masuk Kompos", note, "Success")
	record(player, "DungCleaned", 1)
	LivestockService.Refresh(player)
end

function LivestockService.TakeCompost(player: Player)
	local profile = Data.Get(player)
	local store = profile.Livestock
	local ready = tonumber(store.Compost) or 0
	if ready <= 0 then
		Data.Notify(player, "Kompos Belum Ada", "Angkut kotoran dari kandang. Dua tumpuk menjadi 1 pupuk organik.", "Info")
		return
	end
	if not Data.CanStoreItem(player, "Items", "PupukOrganik") then
		return
	end
	store.Compost = ready - 1
	Data.AddCount(profile.Items, "PupukOrganik", 1)
	Data.AddXP(player, 15)
	Data.Notify(player, "+1 Pupuk Organik", "Kompos dari kandang desa. Sisa di kotak: " .. tostring(ready - 1) .. ".", "Success")
	record(player, "CompostCollected", 1)
end

-- Disapa & dielus: hasilnya lebih cepat siap
function LivestockService.Cheer(player: Player, kind: string)
	local profile = Data.Get(player)
	if LivestockConfig.Pens[kind] then
		local state = LivestockService.StateOf(profile, kind)
		state.ReadyAt -= 15
	end
end

local function cut(player: Player, spot: Instance)
	local now = os.clock()
	if now - (cutAt[spot] or -100) < LivestockConfig.GRASS_COOLDOWN then
		Data.Notify(player, "Baru Saja Dipotong", "Tunggu sebentar sampai tumbuh lagi, atau pindah ke rumpun sebelah.", "Info")
		return
	end
	if not Data.CanStoreItem(player, "Items", "RumputGajah") or not Energy.Consume(player, LivestockConfig.GRASS_ENERGY) then
		return
	end
	cutAt[spot] = now
	local profile = Data.Get(player)
	Data.AddCount(profile.Items, "RumputGajah", LivestockConfig.GRASS_PER_CUT)
	ToolVisual.Swing(player, "Harvest")
	Data.Notify(player, "+" .. tostring(LivestockConfig.GRASS_PER_CUT) .. " Rumput Gajah", "Pakan sapi, kambing, dan domba.", "Success")
	Data.Sync(player)
end

function LivestockService.Init(dataService: any, energyService: any, toolVisual: any, onMetric: (Player, string, number) -> ())
	Data, Energy, ToolVisual, record = dataService, energyService, toolVisual, onMetric
	for kind, view in pairs(Builder.GetPenViews()) do
		view.Feed.Triggered:Connect(function(player)
			feed(player, kind)
		end)
		view.Dung.Triggered:Connect(function(player)
			clean(player, kind)
		end)
		if view.Product then
			view.Product.Triggered:Connect(function(player)
				collect(player, kind)
			end)
		end
	end
	for _, spot in ipairs(Builder.GetGrassPrompts()) do
		spot.Prompt.Triggered:Connect(function(player)
			cut(player, spot.Prompt)
		end)
	end
	task.spawn(function()
		while true do
			task.wait(2)
			local player = Players:GetPlayers()[1] -- satu pemain per server
			if player and player:GetAttribute("SpawnReady") == true then
				LivestockService.Refresh(player)
			end
		end
	end)
end

return LivestockService
