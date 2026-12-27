--!strict
-- ServerScriptService/Services/ShopAndQuestService.luau
-- Mengatur transaksi Toko Bibit/Peralatan/Pestisida/Pasar Desa, perbesaran lahan,
-- progres Quest bertahap, serta pemicu Ending Festival Panen Desa Harmoni.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)
local QuestConfig = require(ReplicatedStorage.Configs.QuestConfig)
local QuizConfig = require(ReplicatedStorage.Configs.QuizConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)
local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))
local ToolVisualService = require(script.Parent:WaitForChild("ToolVisualService"))

local ShopAndQuestService = {}

local function getDailyHotCropForDay(dayNum: number): string
	local order = CropConfig.Order
	if not order or #order == 0 then
		return "Tomat"
	end
	return order[((math.max(1, dayNum) - 1) % #order) + 1]
end

local function isMarketFestivalActive(profile: any): boolean
	if Workspace:GetAttribute("MarketFestivalActive") == true then
		return true
	end
	if profile and profile.HasCompletedEnding then
		return true
	end
	local d = if profile then (tonumber(profile.Day) or 1) else 1
	return d >= 5 and (d % 5 == 0)
end

local DataServiceRef: any = nil
local MapBuilderRef: any = nil
local WeatherServiceRef: any = nil
local remotesFolder: Folder? = nil

local function checkQuestProgress(player: Player)
	local profile = DataServiceRef.Get(player)

	-- Cek syarat ending: kedua ekspansi terbuka & total panen >= 6
	if
		profile.UnlockedAreas.KebunTerbengkalai
		and profile.UnlockedAreas.AreaEkspansi
		and (profile.Stats.CropsHarvested or 0) >= 6
	then
		profile.Stats.EndingReady = 1
	end

	local qIdx = profile.ActiveQuestIndex or 1
	local quest = QuestConfig.Quests[qIdx]
	if not quest then
		return
	end

	local currentVal = profile.Stats[quest.Metric] or 0
	if currentVal >= quest.Target then
		-- Quest selesai!
		DataServiceRef.AddMoney(player, quest.RewardMoney)
		profile.ActiveQuestIndex = qIdx + 1
		DataServiceRef.AddXP(player, 60)

		DataServiceRef.Notify(
			player,
			"Misi Selesai: " .. quest.Title,
			"Hadiah +" .. tostring(quest.RewardMoney) .. " G ditambahkan ke kantong koinmu!",
			"Success"
		)

		local questAny: any = quest
		if questAny.RewardBackpackSlots and questAny.RewardBackpackName then
			DataServiceRef.UpgradeBackpack(player, questAny.RewardBackpackSlots, questAny.RewardBackpackName)
		end

		if quest.TriggersEnding and not profile.HasCompletedEnding then
			profile.HasCompletedEnding = true
			if MapBuilderRef then
				MapBuilderRef.SetFestivalMode(true)
			end
			if WeatherServiceRef then
				WeatherServiceRef.SetFestivalGoldenHour(true)
			end
			if remotesFolder then
				local endingRemote = remotesFolder:FindFirstChild("TriggerEnding")
				if endingRemote and endingRemote:IsA("RemoteEvent") then
					endingRemote:FireClient(player, {
						Day = profile.Day,
						Money = profile.Money,
						Stats = profile.Stats,
						QuizBestScore = profile.QuizBestScore or 0,
					})
				end
			end
		end

		DataServiceRef.Sync(player)
		-- Cek berantai kalau quest berikutnya juga sudah memenuhi syarat
		checkQuestProgress(player)
	end
end

function ShopAndQuestService.RecordMetric(player: Player, metric: string, delta: number)
	local profile = DataServiceRef.Get(player)
	profile.Stats[metric] = (profile.Stats[metric] or 0) + delta
	checkQuestProgress(player)
	DataServiceRef.Sync(player)
end

function ShopAndQuestService.BuySeed(player: Player, cropId: string, qty: number)
	local crop = CropConfig.Crops[cropId]
	if not crop then
		return
	end
	local count = math.clamp(math.floor(qty), 1, 20)
	local totalCost = crop.SeedPrice * count

	if not DataServiceRef.CanStoreItem(player, "Seeds", cropId) then
		return
	end

	if not DataServiceRef.SpendMoney(player, totalCost) then
		DataServiceRef.Notify(player, "Koin Tidak Cukup", "Butuh " .. tostring(totalCost) .. " G untuk membeli bibit ini.", "Warning")
		return
	end

	local profile = DataServiceRef.Get(player)
	DataServiceRef.AddCount(profile.Seeds, cropId, count)
	DataServiceRef.Notify(
		player,
		"Pembelian Berhasil",
		"Membeli " .. tostring(count) .. "x Bibit " .. crop.DisplayName .. ". Baca prosedur menanamnya di Buku Edukasi!",
		"Success"
	)
	ShopAndQuestService.RecordMetric(player, "SeedsBought", count)
end

function ShopAndQuestService.BuyItem(player: Player, itemId: string, qty: number)
	local item = ShopConfig.Items[itemId]
	if not item or item.Price <= 0 then
		return -- hasil kandang & masakan tidak dijual di toko
	end
	local count = math.clamp(math.floor(qty), 1, 20)
	local itemAny: any = item
	if item.Category == "Alat" then
		count = 1
		local ownedProfile = DataServiceRef.Get(player)
		ownedProfile.Upgrades = ownedProfile.Upgrades or {}
		ownedProfile.ToolLevels = ownedProfile.ToolLevels or { Cangkul = 1, Penyiram = 1 }
		local upKey = itemAny.Upgrade
		local curTier = ownedProfile.ToolLevels[upKey] or (if ownedProfile.Upgrades[upKey] then 2 else 1)
		local targetTier = itemAny.Tier or 2
		local reqTier = itemAny.RequiresTier or 1
		if curTier >= targetTier then
			DataServiceRef.Notify(player, "Sudah Dimiliki", item.DisplayName .. " sudah kamu miliki dan aktif otomatis.", "Info")
			return
		end
		if curTier < reqTier then
			DataServiceRef.Notify(
				player,
				"Upgrade Bertahap",
				"Miliki dulu alat Lv." .. tostring(reqTier) .. " sebelum meningkatkan ke " .. item.DisplayName .. "!",
				"Warning"
			)
			return
		end
	end
	local totalCost = item.Price * count

	if item.Category ~= "Alat" and not DataServiceRef.CanStoreItem(player, "Items", itemId) then
		return
	end

	if not DataServiceRef.SpendMoney(player, totalCost) then
		DataServiceRef.Notify(player, "Koin Tidak Cukup", "Butuh " .. tostring(totalCost) .. " G untuk membeli " .. item.DisplayName .. ".", "Warning")
		return
	end

	local profile = DataServiceRef.Get(player)
	if item.Category == "Alat" then
		profile.Upgrades = profile.Upgrades or {}
		profile.ToolLevels = profile.ToolLevels or { Cangkul = 1, Penyiram = 1 }
		local upKey = itemAny.Upgrade
		local targetTier = itemAny.Tier or 2
		profile.Upgrades[upKey] = true
		profile.ToolLevels[upKey] = math.max(profile.ToolLevels[upKey] or 1, targetTier)
		ToolVisualService.SetToolLevels(player, profile.ToolLevels)
		DataServiceRef.AddXP(player, 45)
	else
		DataServiceRef.AddCount(profile.Items, itemId, count)
	end
	DataServiceRef.Notify(
		player,
		if item.Category == "Alat" then "Alat Di-Upgrade!" else "Item Dibeli",
		(if item.Category == "Alat" then "Berhasil meningkatkan ke " else ("Membeli " .. tostring(count) .. "x "))
			.. item.DisplayName
			.. " ("
			.. tostring(totalCost)
			.. " G).",
		"Success"
	)
	DataServiceRef.Sync(player)
end

-- === SISTEM PESANAN HARIAN WARGA DESA (DAILY ORDERS) ===
local function getDailyOrderTemplate(profile: any)
	local templates = ShopConfig.DailyOrderTemplates
	if not templates or #templates == 0 then
		return nil
	end
	profile.DailyOrder = profile.DailyOrder or { TemplateIndex = 1, DayAssigned = profile.Day or 1, Completed = false, TotalCompleted = 0 }
	local dayNow = profile.Day or 1
	if (profile.DailyOrder.DayAssigned or 1) ~= dayNow then
		local nextIdx = ((dayNow - 1 + (profile.DailyOrder.TotalCompleted or 0)) % #templates) + 1
		profile.DailyOrder.TemplateIndex = nextIdx
		profile.DailyOrder.DayAssigned = dayNow
		profile.DailyOrder.Completed = false
	end
	local idx = math.clamp(profile.DailyOrder.TemplateIndex or 1, 1, #templates)
	return templates[idx]
end

function ShopAndQuestService.RefreshDailyOrderForNewDay(player: Player)
	local profile = DataServiceRef.Get(player)
	getDailyOrderTemplate(profile)
	DataServiceRef.Sync(player)
end

function ShopAndQuestService.ClaimDailyOrder(player: Player)
	local profile = DataServiceRef.Get(player)
	if (profile.Level or 1) < 5 then
		DataServiceRef.Notify(
			player,
			"Pesanan Warga Terkunci (Butuh Lv. 5)",
			"Capai Level 5 dulu dengan bertani, memancing, & menyelesaikan misi! Levelmu saat ini: Lv. " .. tostring(profile.Level or 1) .. ".",
			"Warning"
		)
		return
	end
	local tpl = getDailyOrderTemplate(profile)
	if not tpl then
		return
	end
	if profile.DailyOrder.Completed then
		DataServiceRef.Notify(
			player,
			"Pesanan Hari Ini Sudah Selesai",
			"Kamu sudah mengirim pesanan warga hari ini. Tidur di gubuk untuk membuka pesanan baru besok!",
			"Info"
		)
		return
	end

	-- Cek kecukupan hasil panen (boleh gabungan panen biasa + panen unggul)
	profile.Harvests = profile.Harvests or {}
	profile.PremiumHarvests = profile.PremiumHarvests or {}
	for cropId, needQty in pairs(tpl.Requirements) do
		local have = (profile.Harvests[cropId] or 0) + (profile.PremiumHarvests[cropId] or 0)
		if have < needQty then
			local crop = CropConfig.Crops[cropId]
			local cname = if crop then crop.DisplayName else cropId
			DataServiceRef.Notify(
				player,
				"Hasil Panen Belum Cukup",
				"Pesanan '" .. tpl.Title .. "' butuh " .. tostring(needQty) .. "x " .. cname .. " (kamu baru punya " .. tostring(have) .. ").",
				"Warning"
			)
			return
		end
	end

	-- Potong dari panen biasa dulu, sisanya dari panen unggul
	for cropId, needQty in pairs(tpl.Requirements) do
		local remaining = needQty
		local normalHave = profile.Harvests[cropId] or 0
		if normalHave > 0 then
			local take = math.min(normalHave, remaining)
			DataServiceRef.AddCount(profile.Harvests, cropId, -take)
			remaining -= take
		end
		if remaining > 0 then
			DataServiceRef.AddCount(profile.PremiumHarvests, cropId, -remaining)
		end
	end

	profile.DailyOrder.Completed = true
	profile.DailyOrder.TotalCompleted = (profile.DailyOrder.TotalCompleted or 0) + 1
	DataServiceRef.AddMoney(player, tpl.RewardMoney)
	if (tpl.BonusPupuk or 0) > 0 then
		DataServiceRef.AddCount(profile.Items, "PupukOrganik", tpl.BonusPupuk)
	end

	DataServiceRef.Notify(
		player,
		"Pesanan Warga Terkirim!",
		tpl.Requester
			.. " sangat senang! Hadiah +"
			.. tostring(tpl.RewardMoney)
			.. " G & +"
			.. tostring(tpl.BonusPupuk or 0)
			.. " Pupuk Organik.",
		"Success"
	)
	ShopAndQuestService.RecordMetric(player, "OrdersCompleted", 1)
	DataServiceRef.AddXP(player, 65)
	DataServiceRef.SavePlayer(player)
end

-- === MINI-GAME MEMANCING 3D DI SUNGAI (Disimpan ke Backpack — BUKAN langsung jadi koin! Termasuk IKAN SECRET!) ===
local fishingCooldown: { [number]: number } = {}
-- `secretId` = ikan secret yang dimenangkan lewat 10 tarikan (sudah diperiksa MainServer); nil = tangkapan biasa
function ShopAndQuestService.CompleteFishing(player: Player, quality: string, secretId: string?): any?
	local now = os.clock()
	if now - (fishingCooldown[player.UserId] or 0) < 1.8 then
		return nil
	end
	fishingCooldown[player.UserId] = now

	if quality == "SecretMiss" then
		DataServiceRef.Notify(
			player,
			"Ikan secret lepas",
			string.format("Kenai minimal %d dari %d tarikan untuk mendapatkannya. Coba lempar lagi.", FishConfig.SecretHitsNeeded, FishConfig.SecretTugs),
			"Warning"
		)
		return nil
	elseif quality == "Miss" then
		DataServiceRef.Notify(player, "Ikan lepas", "Saat ikan menyambar, ketuk tombol Tarik berulang kali.", "Warning")
		return nil
	end

	local profile = DataServiceRef.Get(player)
	profile.Fish = profile.Fish or {}
	local rodLevel = if profile.ToolLevels then (tonumber(profile.ToolLevels.Joran) or 1) else 1
	local fish = if secretId then FishConfig.Fish[secretId] else FishConfig.RollCatch(quality, rodLevel)
	local weightKg = math.floor((fish.WeightMin + math.random() * (fish.WeightMax - fish.WeightMin)) * 10) / 10

	-- Cek slot Backpack (12 slot awal; bisa diperluas lewat Misi Tas!)
	if not DataServiceRef.CanStoreItem(player, "Fish", fish.Id) then
		return nil
	end

	-- Simpan langsung ke Backpack (profile.Fish), TIDAK diubah menjadi koin secara otomatis!
	DataServiceRef.AddCount(profile.Fish, fish.Id, 1)
	profile.Stats.FishCaught = (profile.Stats.FishCaught or 0) + 1
	if fish.Rarity == "SECRET" then
		profile.Stats.SecretFishCaught = (profile.Stats.SecretFishCaught or 0) + 1
	end
	local isNewSpecies, isNewRecord = DataServiceRef.RecordJournalFish(player, fish.Id, weightKg)
	DataServiceRef.AddXP(player, fish.XP)
	DataServiceRef.Sync(player)

	local tagStr = if isNewSpecies then " Jenis baru." elseif isNewRecord then " Rekor berat baru." else ""
	if fish.Rarity == "SECRET" then
		DataServiceRef.Notify(
			player,
			"Ikan secret: " .. fish.DisplayName,
			"Berat " .. tostring(weightKg) .. " kg." .. tagStr .. " Tersimpan di tas, nilai jual " .. tostring(fish.SellPrice) .. " G.",
			"Achievement"
		)
	else
		DataServiceRef.Notify(
			player,
			fish.DisplayName .. " masuk tas",
			fish.Rarity .. ", berat " .. tostring(weightKg) .. " kg." .. tagStr .. " +" .. tostring(fish.XP) .. " XP, nilai jual " .. tostring(fish.SellPrice) .. " G.",
			"Success"
		)
	end

	return {
		Id = fish.Id,
		DisplayName = fish.DisplayName,
		Icon = fish.Icon,
		Rarity = fish.Rarity,
		SellPrice = fish.SellPrice,
		WeightKg = weightKg,
		Color = fish.Color,
		AccentColor = fish.AccentColor,
		ModelScale = fish.ModelScale,
	}
end

function ShopAndQuestService.SellFish(player: Player, fishId: string)
	local profile = DataServiceRef.Get(player)
	profile.Fish = profile.Fish or {}
	local qty = profile.Fish[fishId] or 0
	local fish = FishConfig.Fish[fishId]
	if not fish or qty <= 0 then
		DataServiceRef.Notify(player, "Ikan Tidak Ada", "Kamu tidak memiliki ikan ini di Backpack.", "Warning")
		return
	end
	DataServiceRef.AddCount(profile.Fish, fishId, -1)
	local festActive = isMarketFestivalActive(profile)
	local payout = if festActive then math.floor(fish.SellPrice * 1.25) else fish.SellPrice
	DataServiceRef.AddMoney(player, payout)
	DataServiceRef.AddXP(player, 10)
	local festNote = if festActive then " ( Bonus Hari Pasar +25%!)" else ""
	DataServiceRef.Notify(
		player,
		"Ikan Terjual!",
		"Menjual 1x " .. fish.DisplayName .. " seharga +" .. tostring(payout) .. " Koin!" .. festNote,
		"Success"
	)
end

function ShopAndQuestService.SellAllFish(player: Player, includeSecret: boolean?)
	local profile = DataServiceRef.Get(player)
	profile.Fish = profile.Fish or {}
	local totalEarned = 0
	local totalSold = 0
	local keptSecrets = 0

	for fishId, qty in pairs(profile.Fish) do
		local fish = FishConfig.Fish[fishId]
		if fish and qty > 0 then
			if fish.Rarity == "SECRET" and not includeSecret then
				keptSecrets += qty
			else
				totalEarned += fish.SellPrice * qty
				totalSold += qty
				profile.Fish[fishId] = nil
			end
		end
	end

	if totalSold <= 0 then
		local msg = if keptSecrets > 0
			then "Hanya tersisa " .. tostring(keptSecrets) .. " Ikan SECRET yang disimpan aman! Jual satu per satu di daftar jika ingin menjualnya."
			else "Backpack ikanmu masih kosong. Ayo memancing di Dermaga Sungai!"
		DataServiceRef.Notify(player, "Belum Ada Ikan Dijual", msg, "Warning")
		return
	end

	local festActive = isMarketFestivalActive(profile)
	if festActive then
		totalEarned = math.floor(totalEarned * 1.25)
	end
	DataServiceRef.AddMoney(player, totalEarned)
	DataServiceRef.AddXP(player, math.min(60, totalSold * 8))
	local festNote = if festActive then " ( Bonus Hari Pasar +25%!)" else ""
	local extra = if keptSecrets > 0 then (" (" .. tostring(keptSecrets) .. " Ikan SECRET tetap aman di Backpack!)") else ""
	DataServiceRef.Notify(
		player,
		"Hasil Pancingan Terjual!",
		"Menjual " .. tostring(totalSold) .. " ekor ikan sebesar +" .. tostring(totalEarned) .. " Koin!" .. festNote .. extra,
		"Success"
	)
end

-- Jual hasil kandang (telur, susu) di Pasar Desa
function ShopAndQuestService.SellItem(player: Player, itemId: string, qty: number)
	local item: any = ShopConfig.Items[itemId]
	local profile = DataServiceRef.Get(player)
	local have = if item and item.SellPrice then tonumber(profile.Items[itemId]) or 0 else 0
	local count = math.min(math.max(1, math.floor(qty)), have)
	if count <= 0 then
		return
	end
	local total = math.floor(item.SellPrice * (if isMarketFestivalActive(profile) then 1.25 else 1)) * count
	DataServiceRef.AddCount(profile.Items, itemId, -count)
	DataServiceRef.AddMoney(player, total)
	DataServiceRef.Notify(player, "Terjual", tostring(count) .. " " .. item.DisplayName .. " laku " .. tostring(total) .. " koin.", "Success")
	DataServiceRef.Sync(player)
end

function ShopAndQuestService.SellAllHarvests(player: Player)
	local profile = DataServiceRef.Get(player)
	local hotCropId = getDailyHotCropForDay(profile.Day or 1)
	profile.DailyHotCrop = hotCropId
	local totalEarned = 0
	local totalSold = 0
	local premiumSold = 0
	local hotSold = 0

	for cropId, count in pairs(profile.Harvests) do
		local crop = CropConfig.Crops[cropId]
		if crop and count > 0 then
			local unitPrice = if cropId == hotCropId then math.floor(crop.SellPrice * 1.35) else crop.SellPrice
			totalEarned += unitPrice * count
			totalSold += count
			if cropId == hotCropId then
				hotSold += count
			end
		end
	end

	for cropId, count in pairs(profile.PremiumHarvests or {}) do
		local crop = CropConfig.Crops[cropId]
		if crop and count > 0 then
			local mult = if cropId == hotCropId then (1.25 * 1.35) else 1.25
			local premiumPrice = math.floor(crop.SellPrice * mult)
			totalEarned += premiumPrice * count
			totalSold += count
			premiumSold += count
			if cropId == hotCropId then
				hotSold += count
			end
		end
	end

	if totalSold <= 0 then
		DataServiceRef.Notify(player, "Keranjang Panen Kosong", "Belum ada hasil panen untuk dijual. Panen kebunmu dulu!", "Warning")
		return
	end

	local festActive = isMarketFestivalActive(profile)
	if festActive then
		totalEarned = math.floor(totalEarned * 1.25)
	end
	profile.Harvests = {}
	profile.PremiumHarvests = {}
	DataServiceRef.AddMoney(player, totalEarned)
	local bonusParts: { string } = {}
	if premiumSold > 0 then
		table.insert(bonusParts, tostring(premiumSold) .. "x Unggul +25%")
	end
	if hotSold > 0 then
		table.insert(bonusParts, tostring(hotSold) .. "x Primadona Pasar +35%")
	end
	if festActive then
		table.insert(bonusParts, "Hari Pasar +25%")
	end
	local bonusNote = if #bonusParts > 0 then (" (" .. table.concat(bonusParts, ", ") .. ")") else ""
	DataServiceRef.Notify(
		player,
		"Hasil Panen Terjual!",
		"Menjual " .. tostring(totalSold) .. " hasil panen di Pasar Desa sebesar " .. tostring(totalEarned) .. " G" .. bonusNote,
		"Success"
	)
	ShopAndQuestService.RecordMetric(player, "CropsSold", totalSold)
	DataServiceRef.AddXP(player, math.min(60, totalSold * 8))
end

function ShopAndQuestService.UnlockArea(player: Player, areaId: string)
	local expCfg = ShopConfig.Expansions[areaId]
	if not expCfg then
		return
	end
	local profile = DataServiceRef.Get(player)
	if profile.UnlockedAreas[areaId] then
		return
	end

	if not DataServiceRef.SpendMoney(player, expCfg.Price) then
		DataServiceRef.Notify(
			player,
			"Koin Belum Cukup",
			"Butuh " .. tostring(expCfg.Price) .. " G untuk membuka " .. expCfg.DisplayName .. ".",
			"Warning"
		)
		return
	end

	profile.UnlockedAreas[areaId] = true
	if MapBuilderRef then
		MapBuilderRef.UnlockExpansionVisuals(areaId)
	end

	DataServiceRef.Notify(
		player,
		"Lahan Diperluas!",
		expCfg.DisplayName .. " berhasil dibuka! " .. tostring(expCfg.PlotCount) .. " petak tanam baru siap digunakan.",
		"Success"
	)
	ShopAndQuestService.RecordMetric(player, "AreasUnlocked", 1)
end

function ShopAndQuestService.Init(dataService: any, mapBuilder: any, weatherService: any, remotes: Folder)
	DataServiceRef = dataService
	MapBuilderRef = mapBuilder
	WeatherServiceRef = weatherService
	remotesFolder = remotes

	local shopActionRemote = remotes:FindFirstChild("ShopAction")
	if shopActionRemote and shopActionRemote:IsA("RemoteEvent") then
		shopActionRemote.OnServerEvent:Connect(function(player, payload)
			if type(payload) ~= "table" then
				return
			end
			if payload.Action == "BuySeed" and type(payload.Id) == "string" then
				ShopAndQuestService.BuySeed(player, payload.Id, tonumber(payload.Qty) or 1)
			elseif payload.Action == "BuyItem" and type(payload.Id) == "string" then
				ShopAndQuestService.BuyItem(player, payload.Id, tonumber(payload.Qty) or 1)
			elseif payload.Action == "SellAll" then
				ShopAndQuestService.SellAllHarvests(player)
			elseif payload.Action == "SellFish" and type(payload.Id) == "string" then
				ShopAndQuestService.SellFish(player, payload.Id)
			elseif payload.Action == "SellAllFish" then
				ShopAndQuestService.SellAllFish(player, payload.IncludeSecret == true)
			elseif payload.Action == "SellItem" and type(payload.Id) == "string" then
				local qty = tonumber(payload.Qty) or 1
				if qty == qty then
					ShopAndQuestService.SellItem(player, payload.Id, qty)
				end
			elseif payload.Action == "ClaimDailyOrder" then
				ShopAndQuestService.ClaimDailyOrder(player)
			elseif payload.Action == "DiscardItem" and type(payload.Bucket) == "string" and type(payload.Id) == "string" then
				local allowedBuckets: { [string]: boolean } = {
					Fish = true,
					Harvests = true,
					PremiumHarvests = true,
					Seeds = true,
					Items = true,
				}
				if allowedBuckets[payload.Bucket] then
					local profile = DataServiceRef.Get(player)
					local b = profile[payload.Bucket]
					local removeQty = math.max(1, math.floor(tonumber(payload.Qty) or 1))
					if type(b) == "table" and (tonumber(b[payload.Id]) or 0) > 0 then
						DataServiceRef.AddCount(b, payload.Id, -removeQty)
						DataServiceRef.Notify(player, "Barang Dikeluarkan", "1 slot barang dikurangi dari Backpack.", "Info")
						DataServiceRef.Sync(player)
					end
				end
			end
		end)
	end

	local introDoneRemote = remotes:FindFirstChild("MarkIntroWatched")
	if introDoneRemote and introDoneRemote:IsA("RemoteEvent") then
		introDoneRemote.OnServerEvent:Connect(function(player)
			local profile = DataServiceRef.Get(player)
			profile.HasWatchedIntro = true
			DataServiceRef.Sync(player)
		end)
	end

	local teleportRemote = remotes:FindFirstChild("TeleportHome")
	if teleportRemote and teleportRemote:IsA("RemoteEvent") then
		teleportRemote.OnServerEvent:Connect(function(player)
			local char = player.Character
			if char and char.PrimaryPart then
				local hutPos = TerrainBuilder.GetForestHutPos()
				char:PivotTo(CFrame.lookAt(hutPos + Vector3.new(-16, 3.2, -2), hutPos + Vector3.new(0, 3.5, 0)))
			end
		end)
	end

	local teleportResearchRemote = remotes:FindFirstChild("TeleportResearch")
	if teleportResearchRemote and teleportResearchRemote:IsA("RemoteEvent") then
		teleportResearchRemote.OnServerEvent:Connect(function(player)
			local char = player.Character
			if char and char.PrimaryPart then
				char:PivotTo(CFrame.lookAt(Vector3.new(0, 3.2, 2114), Vector3.new(0, 3.2, 2068)))
			end
		end)
	end

	-- Validasi jawaban Kuis Edukasi Pertanian TANIRO di Server
	local submitQuizRemote = remotes:FindFirstChild("SubmitQuiz")
	local quizResultRemote = remotes:FindFirstChild("QuizResult")
	if submitQuizRemote and submitQuizRemote:IsA("RemoteEvent") then
		submitQuizRemote.OnServerEvent:Connect(function(player, answers)
			if type(answers) ~= "table" then
				return
			end
			local total = #QuizConfig.Questions
			local correct = 0
			for i, q in ipairs(QuizConfig.Questions) do
				if tonumber(answers[i]) == q.CorrectIndex then
					correct += 1
				end
			end
			local scorePct = math.floor((correct / math.max(1, total)) * 100)
			local passed = scorePct >= QuizConfig.PassScorePercent
			local profile = DataServiceRef.Get(player)
			if scorePct > (profile.QuizBestScore or 0) then
				profile.QuizBestScore = scorePct
			end

			local rewardGiven = false
			if passed and not profile.HasClaimedQuizReward then
				profile.HasClaimedQuizReward = true
				rewardGiven = true
				DataServiceRef.AddMoney(player, 150)
				DataServiceRef.AddCount(profile.Items, "PupukOrganik", 2)
				DataServiceRef.AddCount(profile.Seeds, "Stroberi", 1)
				DataServiceRef.Notify(
					player,
					"Lulus Ujian TANIRO (" .. tostring(scorePct) .. "%)!",
					"Hadiah Sang Petani Agung: +150 G, +2 Pupuk Kompos Organik, & +1 Bibit Stroberi!",
					"Success"
				)
			elseif passed then
				DataServiceRef.Notify(
					player,
					"Skor Kuis: " .. tostring(scorePct) .. "%",
					"Hebat! Literasi pertanianmu sangat baik!",
					"Success"
				)
			else
				DataServiceRef.Notify(
					player,
					"Skor Kuis: " .. tostring(scorePct) .. "%",
					"Baca kembali Buku Edukasi lalu coba lagi ya — minimal " .. tostring(QuizConfig.PassScorePercent) .. "% untuk hadiah!",
					"Education"
				)
			end

			DataServiceRef.Sync(player)
			if quizResultRemote and quizResultRemote:IsA("RemoteEvent") then
				quizResultRemote:FireClient(player, {
					Correct = correct,
					Total = total,
					ScorePercent = scorePct,
					Passed = passed,
					RewardGiven = rewardGiven,
				})
			end
		end)
	end
end

return ShopAndQuestService
