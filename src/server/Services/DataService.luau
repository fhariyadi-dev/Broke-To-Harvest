--!strict
-- ServerScriptService/Services/DataService.luau
-- Manajemen data pemain (uang, energi, inventaris, area terbuka, quest, statistik)
-- dengan DataStoreService + fallback aman untuk pengujian lokal di Roblox Studio.

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AchievementConfig = require(ReplicatedStorage.Configs.AchievementConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)

local DataService = {}

local DATASTORE_NAME = "DesaHarmoni_PKM_SemiFantasy_v4"
local AUTOSAVE_SECONDS = 120
local CLOSE_TIMEOUT_SECONDS = 25 -- Roblox memberi maksimal 30 detik di BindToClose
local IS_STUDIO = RunService:IsStudio()
-- Jeda antar percobaan ulang DataStore. Di Studio tanpa API Services cukup 1x percobaan.
local RETRY_DELAYS: { number } = if IS_STUDIO then {} else { 1, 2, 4 }

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and result then
		store = result
	end
end

local profiles: { [number]: any } = {}
local savedPlots: { [number]: any } = {} -- isi ladang terakhir; dipisah dari profil agar tidak ikut SyncState
local offlineSeconds: { [number]: number } = {} -- lama pemain pergi sejak simpanan terakhir
local canSave: { [number]: boolean } = {} -- true hanya bila data lama BERHASIL dibaca (termasuk pemain baru)
local loading: { [number]: boolean } = {}
local writing: { [number]: boolean } = {}
local pendingSaves = 0 -- termasuk yang masih mengantre; dipakai BindToClose
local leaving: { [number]: boolean } = {}
local saveFailing: { [number]: boolean } = {}
local departed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local farmState: any = nil -- { Snapshot = (player) -> table?, Release = (player) -> () }
local remotesFolder: Folder? = nil

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function createDefaultProfile()
	return {
		Money = 300,
		Energy = 100,
		MaxEnergy = 100,
		Hunger = 100, -- 100 = kenyang
		Thirst = 100, -- 100 = tidak haus
		Health = 100,
		Day = 1,
		Level = 1,
		XP = 0,
		NextLevelXP = 100,
		FarmerTitle = "Mahasiswa Peneliti",
		DailyHotCrop = "Tomat",
		HasWatchedIntro = false,
		HasCompletedEnding = false,
		HasGloves = false,
		EnteredForest = false, -- sudah menembus kabut; sejak itu permainan dilanjutkan dari gubuk
		QuizBestScore = 0,
		HasClaimedQuizReward = false,
		Upgrades = {
			Cangkul = false,
			Penyiram = false,
		},
		ToolLevels = {
			Cangkul = 1, -- 1 = Kayu, 2 = Baja, 3 = Emas
			Penyiram = 1, -- 1 = Kaleng, 2 = Tembaga, 3 = Emas Embun
			Joran = 1, -- 1 = Bambu, 2 = Karbon, 3 = Emas Harmoni
		},
		Journal = {
			Crops = {}, -- { [cropId]: { Planted = n, Harvested = n } }
			Fish = {}, -- { [fishId]: { Caught = n, BestWeight = kg } }
			Diseases = {}, -- { [diseaseId]: { Seen = true, Cured = n } }
			Weathers = { Cerah = true },
			ResearchNotes = {}, -- { TanahUji = true, TanamanLayu = true, MejaCatatan = true }
			ClaimedIndexMilestones = {}, -- Bonus Ensiklopedia Ikan & Tanaman!
			PlotNotes = {}, -- { [petak]: true } petak uji yang sudah diamati di Kebun Riset
			Trials = {}, -- { [trialId]: { A = cm, B = cm, Runs = n } } percobaan Kebun Riset
		},
		VillagerRequests = {
			Done = {}, -- { [nama warga]: hari terakhir permintaannya dipenuhi }
			Count = {}, -- { [nama warga]: berapa kali dibantu }
		},
		DailyOrder = {
			TemplateIndex = 1,
			DayAssigned = 1,
			Completed = false,
			TotalCompleted = 0,
		},
		ActiveQuestIndex = 1,
		Seeds = {
			Tomat = 1, -- Bonus 1 bibit awal titipan TANIRO
		},
		Items = {
			PupukOrganik = 1,
			AirMineral = 1,
		},
		Harvests = {},
		PremiumHarvests = {},
		Fish = {}, -- Koleksi ikan hasil pancingan (termasuk IKAN SECRET!) tersimpan di Backpack!
		BackpackSlots = 12, -- Awal bermain hanya 12 slot; bertambah via Misi Tas (hingga 36 slot)
		BackpackName = "Kantong Awal",
		UnlockedAreas = {
			KebunUtama = true,
			KebunTerbengkalai = false,
			AreaEkspansi = false,
		},
		Stats = {
			MetTaniro = 0,
			HutCleaned = 0,
			FoundGloves = 0,
			SeedsBought = 0,
			CropsPlanted = 0,
			CropsHarvested = 0,
			CropsSold = 0,
			DiseasesCured = 0,
			AreasUnlocked = 0,
			OrdersCompleted = 0,
			ResearchChecks = 0,
			CompostCollected = 0,
			FishCaught = 0,
			SecretFishCaught = 0,
			AnimalsPetted = 0,
			LeafChecks = 0,
			DiseasesPrevented = 0,
			TrialsDone = 0,
			RequestsDone = 0,
			EndingReady = 0,
			PensFed = 0,
			DungCleaned = 0,
			EggsCollected = 0,
			DishesCooked = 0,
			WovenMats = 0,
			BooksRead = 0,
			SeedsSorted = 0,
			StoriesDone = 0,
		},
		Livestock = {
			Pens = {}, -- { [jenis]: { FedDay = hari, Pending = n, Dung = n } }
			Dung = 0, -- kotoran yang sudah masuk kotak kompos
			Compost = 2, -- pupuk siap ambil
		},
		HouseDays = {}, -- { [rumah]: hari terakhir kegiatannya dikerjakan }
		Stories = {}, -- { [id cerita]: { Step = n, Base = n, Found = {}, Done = bool } }
		ActiveStory = "",
		Irrigation = false, -- saluran kincir sudah diperbaiki
		Achievements = {},
	}
end

local function mergeDefaults(loaded: any, defaults: any): any
	if type(loaded) ~= "table" then
		return deepCopy(defaults)
	end
	local merged = deepCopy(defaults)
	for k, v in pairs(loaded) do
		if type(v) == "table" and type(merged[k]) == "table" then
			for subK, subV in pairs(v) do
				merged[k][subK] = subV
			end
		else
			merged[k] = v
		end
	end
	return merged
end

local function keyFor(userId: number): string
	return "Player_" .. tostring(userId)
end

-- Mengembalikan (berhasil, data). Berhasil dengan data nil = pemain baru, BUKAN kegagalan.
local function readCloud(userId: number, delays: { number }): (boolean, any)
	local ds = store
	if not ds then
		return false, nil
	end
	for attempt = 1, #delays + 1 do
		if attempt > 1 then
			task.wait(delays[attempt - 1])
		end
		local ok, result = pcall(function()
			return ds:GetAsync(keyFor(userId))
		end)
		if ok then
			return true, result
		end
		warn("[DataService] Gagal memuat data " .. keyFor(userId) .. ": " .. tostring(result))
	end
	return false, nil
end

local function writeCloud(userId: number, payload: any): boolean
	local ds = store
	if not ds then
		return false
	end
	for attempt = 1, #RETRY_DELAYS + 1 do
		if attempt > 1 then
			task.wait(RETRY_DELAYS[attempt - 1])
		end
		local ok, err = pcall(function()
			ds:SetAsync(keyFor(userId), payload)
		end)
		if ok then
			return true
		end
		warn("[DataService] Gagal menyimpan data " .. keyFor(userId) .. ": " .. tostring(err))
	end
	return false
end

-- Satu penulisan per pemain pada satu waktu, supaya percobaan ulang data lama tidak menimpa data baru
local function acquireWrite(userId: number)
	while writing[userId] do
		task.wait(0.1)
	end
	writing[userId] = true
end

local function buildPayload(userId: number, profile: any): any
	local payload = table.clone(profile)
	payload.Plots = savedPlots[userId] or {}
	payload.SavedAt = os.time() -- dipakai menghitung pertumbuhan tanaman selama pemain pergi
	return payload
end

local function captureFarm(player: Player)
	if farmState then
		local snapshot = farmState.Snapshot(player)
		if snapshot then
			savedPlots[player.UserId] = snapshot
		end
	end
end

function DataService.SetFarmState(provider: any)
	farmState = provider
end

function DataService.GetSavedPlots(player: Player): any
	return savedPlots[player.UserId]
end

-- Lama pemain tidak bermain (0 untuk pemain baru atau simpanan lama tanpa catatan waktu)
function DataService.GetOfflineSeconds(player: Player): number
	return offlineSeconds[player.UserId] or 0
end

local function handlePlayerRemoving(player: Player)
	local userId = player.UserId
	departed[player] = true
	local profile = profiles[userId]
	if not profile then
		return -- data belum selesai dimuat: tidak ada yang boleh ditulis
	end

	-- Bagian ini sengaja tanpa yield: potret ladang, kosongkan petak, lalu lepas profil
	leaving[userId] = true
	captureFarm(player)
	if farmState then
		farmState.Release(player)
	end
	local allowed = canSave[userId]
	local payload = buildPayload(userId, profile)
	profiles[userId] = nil
	savedPlots[userId] = nil
	offlineSeconds[userId] = nil
	canSave[userId] = nil
	saveFailing[userId] = nil

	if allowed then
		acquireWrite(userId)
		writeCloud(userId, payload)
		writing[userId] = nil
	end
	leaving[userId] = nil
end

-- Dipanggil berkala untuk sesi yang datanya gagal dimuat
local function recheckCloud(player: Player)
	local userId = player.UserId
	if IS_STUDIO or not profiles[userId] or canSave[userId] then
		return
	end
	local ok, data = readCloud(userId, {})
	if departed[player] or not profiles[userId] or canSave[userId] then
		return
	end
	if ok and data == nil then
		-- Pemain baru: tidak ada data lama yang bisa tertimpa, jadi aman mulai menyimpan
		canSave[userId] = true
		DataService.SavePlayer(player)
		DataService.Notify(player, "Penyimpanan Aktif Kembali", "Progresmu sekarang tersimpan otomatis.", "Success")
	elseif ok then
		DataService.Notify(
			player,
			"Data Lamamu Sudah Bisa Dimuat",
			"Keluar lalu masuk lagi untuk melanjutkan progres lamamu. Progres sesi ini tidak ikut tersimpan.",
			"Danger"
		)
	else
		DataService.WarnIfNotSaving(player)
	end
end

-- Beri tahu pemain bila sesi ini tidak akan tersimpan (dulu gagal diam-diam)
function DataService.WarnIfNotSaving(player: Player)
	if canSave[player.UserId] then
		return
	end
	if IS_STUDIO then
		DataService.Notify(
			player,
			"Mode Uji Studio: Tidak Menyimpan",
			"Aktifkan Game Settings → Security → Enable Studio Access to API Services agar progres tersimpan.",
			"Info"
		)
	else
		DataService.Notify(
			player,
			"Data Gagal Dimuat",
			"Progres sesi ini TIDAK akan tersimpan. Data lamamu tetap aman — coba keluar lalu masuk lagi.",
			"Danger"
		)
	end
end

function DataService.Init(remotes: Folder)
	remotesFolder = remotes

	Players.PlayerAdded:Connect(function(player)
		DataService.LoadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(DataService.SavePlayer, player)
		end
		-- Tunggu juga penulisan dari PlayerRemoving. Di mode solo server langsung tutup begitu pemain keluar,
		-- jadi tanpa jeda ini simpanan terakhir bisa terputus.
		local startedAt = os.clock()
		while (pendingSaves > 0 or next(leaving) ~= nil) and os.clock() - startedAt < CLOSE_TIMEOUT_SECONDS do
			task.wait(0.1)
		end
	end)

	-- Tangani pemain yang mungkin sudah masuk sebelum Init selesai
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(DataService.LoadPlayer, player)
	end

	-- Auto-save periodik agar progres panen & koin selalu aman di DataStore Cloud!
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				if canSave[player.UserId] then
					task.spawn(DataService.SavePlayer, player)
				else
					task.spawn(recheckCloud, player)
				end
			end
		end
	end)
end

function DataService.LoadPlayer(player: Player)
	local userId = player.UserId
	-- Tunggu pemuatan lain yang sedang berjalan, atau simpanan sesi sebelumnya yang belum selesai ditulis
	while loading[userId] or leaving[userId] do
		task.wait(0.1)
	end
	if profiles[userId] and not departed[player] then
		return profiles[userId]
	end
	if departed[player] then
		return createDefaultProfile() -- pemain sudah keluar: profil sekali pakai, tidak disimpan
	end

	loading[userId] = true
	local defaultData = createDefaultProfile()
	local loadedOk, loadedData = readCloud(userId, RETRY_DELAYS)
	local loadedPlots: any = nil
	local savedAt: number? = nil
	if type(loadedData) == "table" then
		loadedPlots = loadedData.Plots
		loadedData.Plots = nil
		savedAt = tonumber(loadedData.SavedAt)
		loadedData.SavedAt = nil
	end

	local profile = mergeDefaults(loadedData, defaultData)
	-- Migrasi kompatibel: bila profil lama punya Upgrades boolean, naikkan ToolLevels ke Lv.2
	profile.ToolLevels = profile.ToolLevels or { Cangkul = 1, Penyiram = 1, Joran = 1 }
	profile.ToolLevels.Joran = math.clamp(tonumber(profile.ToolLevels.Joran) or 1, 1, 3)
	if profile.Upgrades and profile.Upgrades.Cangkul == true and (profile.ToolLevels.Cangkul or 1) < 2 then
		profile.ToolLevels.Cangkul = 2
	end
	if profile.Upgrades and profile.Upgrades.Penyiram == true and (profile.ToolLevels.Penyiram or 1) < 2 then
		profile.ToolLevels.Penyiram = 2
	end
	profile.Journal = profile.Journal or { Crops = {}, Fish = {}, Diseases = {}, Weathers = { Cerah = true }, ResearchNotes = {}, ClaimedIndexMilestones = {} }
	profile.Journal.Crops = profile.Journal.Crops or {}
	profile.Journal.Fish = profile.Journal.Fish or {}
	profile.Journal.Diseases = profile.Journal.Diseases or {}
	profile.Journal.Weathers = profile.Journal.Weathers or { Cerah = true }
	profile.Journal.ResearchNotes = profile.Journal.ResearchNotes or {}
	profile.Journal.ClaimedIndexMilestones = profile.Journal.ClaimedIndexMilestones or {}
	profile.DailyOrder = profile.DailyOrder or { TemplateIndex = 1, DayAssigned = profile.Day or 1, Completed = false, TotalCompleted = 0 }
	profile.Level = math.max(1, tonumber(profile.Level) or 1)
	profile.XP = math.max(0, tonumber(profile.XP) or 0)
	profile.NextLevelXP = 75 + profile.Level * 30
	profile.FarmerTitle = DataService.GetFarmerTitle(profile.Level)
	profile.Achievements = profile.Achievements or {}
	profile.Fish = profile.Fish or {}
	profile.BackpackSlots = math.clamp(tonumber(profile.BackpackSlots) or 12, 12, 36)
	profile.BackpackName = if type(profile.BackpackName) == "string" and #profile.BackpackName > 0 then profile.BackpackName else "Kantong Awal"
	profile.Stats.AnimalsPetted = profile.Stats.AnimalsPetted or 0
	profile.Stats.SecretFishCaught = profile.Stats.SecretFishCaught or 0

	loading[userId] = nil
	if departed[player] then
		return profile
	end
	profiles[userId] = profile
	savedPlots[userId] = loadedPlots
	offlineSeconds[userId] = if savedAt then math.max(0, os.time() - savedAt) else 0
	canSave[userId] = loadedOk
	DataService.Sync(player)
	return profile
end

local checkingAchievements: { [number]: boolean } = {}

function DataService.CheckAchievements(player: Player)
	if checkingAchievements[player.UserId] then
		return
	end
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	checkingAchievements[player.UserId] = true
	profile.Achievements = profile.Achievements or {}

	local newlyUnlocked = false
	for _, ach in ipairs(AchievementConfig) do
		if not profile.Achievements[ach.Id] then
			local curVal = 0
			if ach.Metric == "Level" then
				curVal = profile.Level or 1
			elseif ach.Metric == "Money" then
				curVal = profile.Money or 0
			elseif profile.Stats and profile.Stats[ach.Metric] then
				curVal = tonumber(profile.Stats[ach.Metric]) or 0
			end
			if curVal >= ach.Target then
				profile.Achievements[ach.Id] = true
				profile.Money = (profile.Money or 0) + ach.RewardMoney
				newlyUnlocked = true

				-- Jika creator sudah memasang RobloxBadgeId di AchievementConfig, anugerahkan Badge Roblox otomatis!
				if ach.RobloxBadgeId and ach.RobloxBadgeId > 0 then
					task.spawn(function()
						pcall(function()
							if not BadgeService:UserHasBadgeAsync(player.UserId, ach.RobloxBadgeId) then
								BadgeService:AwardBadge(player.UserId, ach.RobloxBadgeId)
							end
						end)
					end)
				end

				DataService.Notify(
					player,
					"Lencana Terbuka: " .. ach.Icon .. " " .. ach.Title,
					ach.Description .. " (+" .. tostring(ach.RewardMoney) .. " Koin • +" .. tostring(ach.RewardXP) .. " XP)",
					"Achievement"
				)
				if ach.RewardXP > 0 then
					profile.XP = (tonumber(profile.XP) or 0) + ach.RewardXP
				end
			end
		end
	end

	checkingAchievements[player.UserId] = nil
	if newlyUnlocked then
		-- Proses kenaikan level bila bonus XP dari lencana cukup menaikkan level!
		DataService.AddXP(player, 0)
		DataService.Sync(player)
	end
end

function DataService.GetFarmerTitle(level: number): string
	if level >= 10 then
		return "Penjaga Desa Harmoni"
	elseif level >= 7 then
		return "Master Tani Lembah"
	elseif level >= 5 then
		return "Agronom Organik"
	elseif level >= 3 then
		return "Petani Muda"
	end
	return "Mahasiswa Peneliti"
end

function DataService.AddXP(player: Player, amount: number)
	if amount < 0 then
		return
	end
	local profile = DataService.Get(player)
	profile.Level = math.max(1, tonumber(profile.Level) or 1)
	profile.XP = (tonumber(profile.XP) or 0) + math.floor(amount)
	profile.NextLevelXP = 75 + profile.Level * 30

	local leveledUp = false
	local unlockedOrdersNow = false
	while profile.XP >= profile.NextLevelXP do
		profile.XP -= profile.NextLevelXP
		profile.Level += 1
		profile.NextLevelXP = 75 + profile.Level * 30
		profile.Energy = math.min(profile.MaxEnergy, (profile.Energy or 100) + 20)
		leveledUp = true
		if profile.Level == 5 then
			unlockedOrdersNow = true
		end
	end

	profile.FarmerTitle = DataService.GetFarmerTitle(profile.Level)
	if leveledUp then
		local extraMsg = if unlockedOrdersNow
			then " Gelar baru: " .. profile.FarmerTitle .. " & fitur Pesanan Harian Warga kini TERBUKA!"
			else " Gelar: " .. profile.FarmerTitle .. " (+20 Energi dipulihkan)!"
		DataService.Notify(player, "Naik ke Level " .. tostring(profile.Level) .. "!", extraMsg, "Success")
	end
	DataService.Sync(player)
end

function DataService.SavePlayer(player: Player)
	local userId = player.UserId
	if not profiles[userId] or not canSave[userId] then
		return
	end
	pendingSaves += 1
	acquireWrite(userId)
	local profile = profiles[userId]
	if not profile or not canSave[userId] or departed[player] then
		pendingSaves -= 1
		writing[userId] = nil -- pemain keluar selagi menunggu; PlayerRemoving yang menulis
		return
	end
	captureFarm(player)
	local ok = writeCloud(userId, buildPayload(userId, profile))
	pendingSaves -= 1
	writing[userId] = nil

	if departed[player] then
		return
	end
	if not ok and not saveFailing[userId] then
		saveFailing[userId] = true
		DataService.Notify(
			player,
			"Progres Belum Tersimpan",
			"Server penyimpanan sedang bermasalah. Game akan mencoba lagi otomatis — sebaiknya jangan keluar dulu.",
			"Danger"
		)
	elseif ok and saveFailing[userId] then
		saveFailing[userId] = nil
		DataService.Notify(player, "Progres Tersimpan Kembali", "Penyimpanan sudah normal dan progresmu aman.", "Success")
	end
end

function DataService.RecordJournalCrop(player: Player, cropId: string, kind: string)
	local profile = DataService.Get(player)
	profile.Journal = profile.Journal or { Crops = {}, Fish = {}, Diseases = {}, Weathers = {}, ResearchNotes = {}, ClaimedIndexMilestones = {} }
	profile.Journal.Crops = profile.Journal.Crops or {}
	profile.Journal.ClaimedIndexMilestones = profile.Journal.ClaimedIndexMilestones or {}
	local entry = profile.Journal.Crops[cropId]
	if not entry then
		entry = { Planted = 0, Harvested = 0 }
		profile.Journal.Crops[cropId] = entry
	end
	if kind == "Planted" then
		entry.Planted = (entry.Planted or 0) + 1
	elseif kind == "Harvested" then
		entry.Harvested = (entry.Harvested or 0) + 1
		local harvestedSpecies = 0
		for _, rec in pairs(profile.Journal.Crops) do
			if type(rec) == "table" and (tonumber(rec.Harvested) or 0) > 0 then
				harvestedSpecies += 1
			end
		end
		if harvestedSpecies >= 6 and not profile.Journal.ClaimedIndexMilestones.CropAll then
			profile.Journal.ClaimedIndexMilestones.CropAll = true
			profile.Money = (profile.Money or 0) + 300
			DataService.Notify(
				player,
				"Ensiklopedia Tanaman 100% Lengkap!",
				"Kamu berhasil memanen seluruh 6 jenis tanaman Desa Harmoni! Hadiah bonus +300 Koin & +120 XP!",
				"Achievement"
			)
			DataService.AddXP(player, 120)
		end
	end
end

-- Catat tangkapan ikan ke Ensiklopedia Ikan + Rekor Berat Terbesar + Bonus Milestone 5/9 & 9/9!
function DataService.RecordJournalFish(player: Player, fishId: string, weightKg: number): (boolean, boolean)
	local profile = DataService.Get(player)
	profile.Journal = profile.Journal or { Crops = {}, Fish = {}, Diseases = {}, Weathers = {}, ResearchNotes = {}, ClaimedIndexMilestones = {} }
	profile.Journal.Fish = profile.Journal.Fish or {}
	profile.Journal.ClaimedIndexMilestones = profile.Journal.ClaimedIndexMilestones or {}

	local entry = profile.Journal.Fish[fishId]
	local isNewSpecies = false
	local isNewRecord = false
	if not entry then
		entry = { Caught = 1, BestWeight = weightKg }
		profile.Journal.Fish[fishId] = entry
		isNewSpecies = true
		isNewRecord = true
	else
		entry.Caught = (tonumber(entry.Caught) or 0) + 1
		if weightKg > (tonumber(entry.BestWeight) or 0) then
			entry.BestWeight = weightKg
			isNewRecord = true
		end
	end

	local discovered = 0
	for _ in pairs(profile.Journal.Fish) do
		discovered += 1
	end
	if discovered >= 5 and not profile.Journal.ClaimedIndexMilestones.FishHalf then
		profile.Journal.ClaimedIndexMilestones.FishHalf = true
		profile.Money = (profile.Money or 0) + 150
		DataService.Notify(
			player,
			"Koleksi ikan: 5 jenis",
			"Hampir setengah koleksi terkumpul. Hadiah +150 Koin dan +60 XP.",
			"Achievement"
		)
		DataService.AddXP(player, 60)
	end
	if discovered >= #FishConfig.Order and not profile.Journal.ClaimedIndexMilestones.FishAll then
		profile.Journal.ClaimedIndexMilestones.FishAll = true
		profile.Money = (profile.Money or 0) + 450
		DataService.Notify(
			player,
			"Koleksi ikan lengkap",
			"Semua jenis ikan, termasuk 4 ikan secret, sudah tercatat. Hadiah +450 Koin dan +150 XP.",
			"Achievement"
		)
		DataService.AddXP(player, 150)
	end
	return isNewSpecies, isNewRecord
end

function DataService.RecordJournalDisease(player: Player, diseaseId: string, cured: boolean)
	local profile = DataService.Get(player)
	profile.Journal = profile.Journal or { Crops = {}, Diseases = {}, Weathers = {}, ResearchNotes = {} }
	profile.Journal.Diseases = profile.Journal.Diseases or {}
	local entry = profile.Journal.Diseases[diseaseId]
	if not entry then
		entry = { Seen = true, Cured = 0 }
		profile.Journal.Diseases[diseaseId] = entry
	end
	entry.Seen = true
	if cured then
		entry.Cured = (entry.Cured or 0) + 1
	end
end

function DataService.RecordJournalWeather(player: Player, weatherId: string)
	local profile = DataService.Get(player)
	profile.Journal = profile.Journal or { Crops = {}, Diseases = {}, Weathers = {}, ResearchNotes = {} }
	profile.Journal.Weathers = profile.Journal.Weathers or {}
	profile.Journal.Weathers[weatherId] = true
end

function DataService.RecordResearchNote(player: Player, noteId: string): boolean
	local profile = DataService.Get(player)
	profile.Journal = profile.Journal or { Crops = {}, Diseases = {}, Weathers = {}, ResearchNotes = {} }
	profile.Journal.ResearchNotes = profile.Journal.ResearchNotes or {}
	if profile.Journal.ResearchNotes[noteId] then
		return false
	end
	profile.Journal.ResearchNotes[noteId] = true
	profile.Stats.ResearchChecks = (profile.Stats.ResearchChecks or 0) + 1
	DataService.Sync(player)
	return true
end

-- Petak uji Kebun Riset. Tidak ikut menghitung Stats.ResearchChecks (itu khusus tiga riset wajib).
function DataService.RecordPlotNote(player: Player, plotId: string): (boolean, number)
	local profile = DataService.Get(player)
	profile.Journal.PlotNotes = profile.Journal.PlotNotes or {}
	local notes = profile.Journal.PlotNotes
	local isNew = notes[plotId] ~= true
	notes[plotId] = true
	local count = 0
	for _ in pairs(notes) do
		count += 1
	end
	if isNew then
		DataService.Sync(player)
	end
	return isNew, count
end

function DataService.Get(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		profile = DataService.LoadPlayer(player)
	end
	return profile
end

function DataService.Sync(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not remotesFolder then
		return
	end
	DataService.CheckAchievements(player)
	local syncRemote = remotesFolder:FindFirstChild("SyncState")
	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote:FireClient(player, profile)
	end
end

function DataService.Notify(player: Player, title: string, message: string, kind: string?)
	if not remotesFolder then
		return
	end
	local notifyRemote = remotesFolder:FindFirstChild("NotifyPlayer")
	if notifyRemote and notifyRemote:IsA("RemoteEvent") then
		notifyRemote:FireClient(player, {
			Title = title,
			Message = message,
			Kind = kind or "Info", -- "Info" | "Success" | "Warning" | "Danger" | "Education"
		})
	end
end

function DataService.AddMoney(player: Player, amount: number)
	local profile = DataService.Get(player)
	profile.Money = math.max(0, profile.Money + math.floor(amount))
	DataService.Sync(player)
end

function DataService.SpendMoney(player: Player, amount: number): boolean
	local profile = DataService.Get(player)
	if profile.Money < amount then
		return false
	end
	profile.Money -= math.floor(amount)
	DataService.Sync(player)
	return true
end

function DataService.AddCount(bucket: { [string]: number }, key: string, delta: number)
	local current = bucket[key] or 0
	local nextVal = current + delta
	if nextVal <= 0 then
		bucket[key] = nil
	else
		bucket[key] = nextVal
	end
end

-- Hitung jumlah kotak slot terpakai di RPG Backpack (tiap jenis barang = 1 slot bertumpuk)
function DataService.GetUsedSlots(profile: any): number
	local used = 0
	local buckets = { profile.Fish, profile.PremiumHarvests, profile.Harvests, profile.Seeds, profile.Items }
	for _, b in ipairs(buckets) do
		if type(b) == "table" then
			for _, qty in pairs(b) do
				if (tonumber(qty) or 0) > 0 then
					used += 1
				end
			end
		end
	end
	return used
end

-- Cek apakah barang baru bisa masuk ke slot tas (menumpuk barang yg sudah ada selalu boleh!)
function DataService.CanStoreItem(player: Player, bucketName: string, itemId: string): boolean
	local profile = DataService.Get(player)
	local bucket = profile[bucketName]
	if type(bucket) == "table" and (tonumber(bucket[itemId]) or 0) > 0 then
		return true
	end
	local maxSlots = math.clamp(tonumber(profile.BackpackSlots) or 12, 12, 36)
	local used = DataService.GetUsedSlots(profile)
	if used < maxSlots then
		return true
	end
	DataService.Notify(
		player,
		"Tas Penuh (" .. tostring(used) .. "/" .. tostring(maxSlots) .. " Slot)!",
		"Jual hasil panen/ikan di Pasar Desa, buang item di Tas, atau kerjakan Misi Tas untuk membuka slot tambahan!",
		"Warning"
	)
	return false
end

-- Tingkatkan kapasitas slot Backpack (siap dipanggil oleh Misi berhadiah Tas baru!)
function DataService.UpgradeBackpack(player: Player, targetSlots: number, bagName: string)
	local profile = DataService.Get(player)
	local cur = math.clamp(tonumber(profile.BackpackSlots) or 12, 12, 36)
	local nextSlots = math.clamp(math.floor(targetSlots), cur, 36)
	if nextSlots <= cur then
		return
	end
	profile.BackpackSlots = nextSlots
	profile.BackpackName = bagName
	DataService.Notify(
		player,
		"Tas Baru Diperoleh: " .. bagName .. "!",
		"Kapasitas Backpack kini meningkat menjadi " .. tostring(nextSlots) .. " Slot!",
		"Achievement"
	)
	DataService.Sync(player)
end

return DataService
