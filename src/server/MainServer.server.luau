--!strict
-- ServerScriptService/MainServer.server.luau
-- Entry point utama server game "Desa Harmoni" (PKM Roblox Ghibli Farming).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

-- Matikan Shift Lock bawaan Roblox agar kursor mouse selalu normal & tombol [Shift] 100% dipakai untuk Lari!
StarterPlayer.EnableMouseLockOption = false

-- === MODE SOLO (1 PEMAIN PER SERVER — ANTI TERCAMPUR PEMAIN LAIN!) ===
-- Jika lebih dari 1 pemain masuk ke server yang sama di Roblox Live (bukan Studio),
-- pemain tambahan otomatis dipindahkan ke server Solo pribadinya sendiri.
local soloOwnerUserId: number? = nil
local function enforceSoloServer(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if soloOwnerUserId == nil then
		soloOwnerUserId = player.UserId
		return true
	end
	if player.UserId == soloOwnerUserId then
		return true
	end
	-- Pindahkan pemain kedua ke server Solo miliknya sendiri secara otomatis!
	task.spawn(function()
		local okReserve, accessCode = pcall(function()
			return TeleportService:ReserveServer(game.PlaceId)
		end)
		if okReserve and accessCode then
			local okTp = pcall(function()
				TeleportService:TeleportToPrivateServer(game.PlaceId, accessCode, { player })
			end)
			if okTp then
				return
			end
		end
		pcall(function()
			TeleportService:Teleport(game.PlaceId, player)
		end)
	end)
	return false
end

Players.PlayerRemoving:Connect(function(player)
	if soloOwnerUserId == player.UserId then
		soloOwnerUserId = nil
	end
end)

local Services = script.Parent:WaitForChild("Services")
local PlotNotesConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Configs"):WaitForChild("PlotNotesConfig"))
local WeatherConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Configs"):WaitForChild("WeatherConfig"))
local FishConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Configs"):WaitForChild("FishConfig"))
local DataService = require(Services:WaitForChild("DataService"))
local TerrainBuilder = require(Services:WaitForChild("TerrainBuilder"))
local GhibliMapBuilder = require(Services:WaitForChild("GhibliMapBuilder"))
local WeatherService = require(Services:WaitForChild("WeatherService"))
local EnergyService = require(Services:WaitForChild("EnergyService"))
local FarmService = require(Services:WaitForChild("FarmService"))
local ShopAndQuestService = require(Services:WaitForChild("ShopAndQuestService"))
local VehicleService = require(Services:WaitForChild("VehicleService"))
local TrafficService = require(Services:WaitForChild("TrafficService"))
local ToolVisualService = require(Services:WaitForChild("ToolVisualService"))
local VillageDetailBuilder = require(Services:WaitForChild("VillageDetailBuilder"))
local ResearchTrialService = require(Services:WaitForChild("ResearchTrialService"))
local VillagerRequestService = require(Services:WaitForChild("VillagerRequestService"))
local LivingVillageBuilder = require(Services:WaitForChild("LivingVillageBuilder"))
local GroundCleaner = require(Services:WaitForChild("GroundCleaner"))
local HouseService = require(Services:WaitForChild("HouseService"))
local LivestockService = require(Services:WaitForChild("LivestockService"))
local StoryService = require(Services:WaitForChild("StoryService"))

-- 1. Buat seluruh RemoteEvents komunikasi Client <-> Server
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local remoteNames = {
	"SyncState",
	"RequestInitialSync",
	"NotifyPlayer",
	"WeatherChanged",
	"OpenShopUI",
	"OpenNPCDialog",
	"CloseNPCDialog",
	"ShopAction",
	"UseFood",
	"SelectLoadout",
	"MarkIntroWatched",
	"TriggerEnding",
	"TeleportHome",
	"TeleportResearch",
	"ToggleSprint",
	"SummonMotor",
	"VespaTelemetry",
	"SepedaGerak",
	"SubmitQuiz",
	"QuizResult",
	"OpenDiagnosis",
	"ApplyCure",
	"PlaySleep",
	"PlayRealmTransition",
	"FishingState",
	"DemoAction",
	"FarmActionFX",
	"OpenPlotInspect",
	"PlotAction",
	"TrialUI",
	"TrialAction",
	"VillagerDeliver",
	"ShowNote",
	"OpenKitchen",
	"CookDish",
	"StoryAction",
}

for _, rName in ipairs(remoteNames) do
	if not remotes:FindFirstChild(rName) then
		local ev = Instance.new("RemoteEvent")
		ev.Name = rName
		ev.Parent = remotes
	end
end

-- 2. Bangun Map Desa Harmoni bergaya Studio Ghibli
-- Tahan spawn karakter sampai terrain & map selesai dibangun (anti jatuh ke void)
Players.CharacterAutoLoads = false
GhibliMapBuilder.Build()
do
	local mapRoot = workspace:WaitForChild("DesaHarmoniMap")
	LivingVillageBuilder.Build(mapRoot)
	GroundCleaner.Run(mapRoot) -- terakhir, setelah semua bangunan berdiri
end

-- 3. Inisialisasi seluruh sistem gameplay & kendaraan motor
DataService.Init(remotes)
WeatherService.Init(remotes, GhibliMapBuilder)
EnergyService.Init(DataService, WeatherService, remotes)
ShopAndQuestService.Init(DataService, GhibliMapBuilder, WeatherService, remotes)
VehicleService.Init(remotes)
VillagerRequestService.Init(DataService, ToolVisualService, remotes, function(player, metric, delta)
	ShopAndQuestService.RecordMetric(player, metric, delta)
end)
-- Percakapan warga: permintaan harian lebih dulu, lalu cerita warga
local function decorateDialog(player: Player, payload: any): any
	return StoryService.Decorate(player, VillagerRequestService.Decorate(player, payload))
end
local function registerVillager(name: string, prompt: ProximityPrompt)
	VillagerRequestService.Register(name, prompt)
	StoryService.Register(name, prompt)
end
local function countMetric(player: Player, metric: string, delta: number)
	ShopAndQuestService.RecordMetric(player, metric, delta)
end
TrafficService.SetDialogHooks(decorateDialog, registerVillager)
TrafficService.Init(remotes)
FarmService.Init(
	DataService,
	EnergyService,
	WeatherService,
	GhibliMapBuilder.GetPlotModels(),
	remotes,
	function(player, metric, delta)
		ShopAndQuestService.RecordMetric(player, metric, delta)
	end
)

HouseService.Init(DataService, ToolVisualService, remotes, countMetric)
LivestockService.Init(DataService, EnergyService, ToolVisualService, countMetric)
StoryService.Init(DataService, ToolVisualService, FarmService, remotes, countMetric)

EnergyService.SetFarmService(FarmService)
DataService.SetFarmState({
	Snapshot = FarmService.SnapshotPlots,
	Release = FarmService.ReleasePlots,
})
EnergyService.SetMapBuilder(GhibliMapBuilder)
ToolVisualService.SetRemotes(remotes)
ToolVisualService.Init()

-- 4. Hubungkan ProximityPrompt Toko, Rumah Pemain (Tidur), dan Papan Ekspansi Lahan
local prompts = GhibliMapBuilder.GetPrompts()
local openShopRemote = remotes:WaitForChild("OpenShopUI") :: RemoteEvent
if prompts.TrialStation then
	ResearchTrialService.Init(DataService, ToolVisualService, prompts.TrialStation, remotes)
end

for shopId, prompt in pairs(prompts.Shops) do
	prompt.Triggered:Connect(function(player)
		openShopRemote:FireClient(player, shopId)
	end)
end

if prompts.Bed then
	prompts.Bed.Triggered:Connect(function(player)
		EnergyService.RestAtHome(player)
	end)
end

for areaId, prompt in pairs(prompts.Expansions) do
	prompt.Triggered:Connect(function(player)
		ShopAndQuestService.UnlockArea(player, areaId)
	end)
end

-- Hubungkan interaksi Meja Penelitian Lapangan & 2 Stasiun Pengamatan Kebun Riset (Misi 1: Riset Lapangan 3/3!)
if prompts.ResearchDesk then
	prompts.ResearchDesk.Triggered:Connect(function(player)
		local isNew = DataService.RecordResearchNote(player, "MejaCatatan")
		if isNew then
			DataService.AddXP(player, 20)
			ShopAndQuestService.RecordMetric(player, "ResearchChecks", 0)
		end
		local done = DataService.Get(player).Stats.ResearchChecks or 0
		local nextHint = if done >= 3
			then "Seluruh data riset lengkap (3/3)! Sekarang melangkahlah ke utara menyusuri Jalan Pulang berkabut."
			else ("Data riset tercatat (" .. tostring(done) .. "/3). Periksa juga sampel Tanah Uji & Daun Layu di Kebun Riset!")
		DataService.Notify(player, "Meja Catatan Lapangan", nextHint, "Education")
	end)
end

for _, sampleInfo in ipairs(prompts.ResearchSamples or {}) do
	sampleInfo.Prompt.Triggered:Connect(function(player)
		local isNew = DataService.RecordResearchNote(player, sampleInfo.Id)
		if isNew then
			DataService.AddXP(player, 25)
			ShopAndQuestService.RecordMetric(player, "ResearchChecks", 0)
		end
		local done = DataService.Get(player).Stats.ResearchChecks or 0
		local tag = if isNew then (" (" .. tostring(done) .. "/3 • +25 XP!)") else " (Sudah tercatat)"
		local readyNote = if done >= 3 then " • Riset tuntas! Silakan menuju Jalan Pulang di utara." else ""
		DataService.Notify(player, sampleInfo.Title .. tag, sampleInfo.Note .. readyNote, "Education")
	end)
end

-- Papan petak uji & stasiun cuaca: isinya dibaca di jendela, jadi bisa dibaca pelan-pelan
local showNoteRemote = remotes:WaitForChild("ShowNote") :: RemoteEvent
for _, sign in ipairs(prompts.PlotSigns or {}) do
	sign.Prompt.Triggered:Connect(function(player)
		local note = PlotNotesConfig.Get(sign.Id)
		if not note then
			return
		end
		local isNew, count = DataService.RecordPlotNote(player, note.Id)
		if isNew then
			DataService.AddXP(player, PlotNotesConfig.XP)
		end
		showNoteRemote:FireClient(player, {
			Title = note.Title,
			Subtitle = note.Crop,
			Sections = { { "Yang terlihat", note.Look }, { "Mengapa begitu", note.Why } },
			Footer = "Petak diamati: " .. tostring(count) .. " dari " .. tostring(#PlotNotesConfig.Notes) .. (if isNew then ". Tercatat di Jurnal, +" .. tostring(PlotNotesConfig.XP) .. " XP." else "."),
		})
	end)
end
if prompts.PlantLab then
	prompts.PlantLab.Triggered:Connect(function(player)
		showNoteRemote:FireClient(player, FarmService.GetLabReport(player))
	end)
end

if prompts.WeatherStation then
	prompts.WeatherStation.Triggered:Connect(function(player)
		local r = WeatherService.GetStationReport()
		showNoteRemote:FireClient(player, {
			Title = "Stasiun Cuaca",
			Subtitle = r.Weather .. ", pukul " .. r.Clock .. " (" .. string.lower(r.Phase) .. ")",
			Readings = {
				{ "Suhu", tostring(r.Temp) .. " °C" },
				{ "Kelembapan", tostring(r.Humidity) .. "%" },
				{ "Angin", tostring(r.Wind) .. " km/jam" },
				{ "Hujan", tostring(r.Rain) .. " mm/jam" },
			},
			Sections = {
				{ "Cocok ditanam sekarang", table.concat(r.Crops, ", ") .. "." },
				{ "Cuaca berikutnya: " .. r.Next, r.NextTip },
			},
			Footer = "Angka ini simulasi di dalam game, bukan cuaca sungguhan.",
		})
	end)
end

-- Hubungkan 2 Dermaga Pancing Sungai (Memancing 3D Realistis + Animasi Karakter Halus + Minigame Tarik-Ulur!)
local fishingStateRemote = remotes:WaitForChild("FishingState") :: RemoteEvent
type FishingSession = { StartedAt: number, RodLevel: number, StandPos: Vector3, SecretFish: string? }
local activeFishers: { [number]: FishingSession } = {}
local fishingReadyAt: { [number]: number } = {}

-- Waktu tercepat yang mungkin per level joran: lempar + tunggu sambaran + jumlah tarikan minimum.
-- Dihitung dari FishingController (Lv.1 ~3.1 dtk, Lv.2 ~2.6 dtk, Lv.3 ~2.2 dtk) dengan sedikit kelonggaran.
-- Bila tempo minigame di FishingController diubah, sesuaikan juga angka ini!
local MIN_CATCH_SECONDS = { 2.9, 2.4, 2.0 }
local MAX_FISHING_DISTANCE = 40
local CELEBRATE_SECONDS = 3.4 -- client masih memutar animasi tangkapan; sesi baru belum bisa dimulai

local function releaseFisher(player: Player)
	activeFishers[player.UserId] = nil
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		hum.AutoRotate = true
		hum.JumpPower = 50
	end
	EnergyService.ApplyDefaultSpeed(player)
end

-- Hasil "Great"/"Good" hanya sah bila pemain masih di dermaga dan waktunya masuk akal
local function isPlausibleCatch(player: Player, session: FishingSession): boolean
	local fastest = MIN_CATCH_SECONDS[session.RodLevel] or MIN_CATCH_SECONDS[1]
	if session.SecretFish then
		fastest += FishConfig.SecretTugGap * FishConfig.SecretHitsNeeded -- tarikannya satu per satu, jadi lebih lama
	end
	if os.clock() - session.StartedAt < fastest then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	return (hrp.Position - session.StandPos).Magnitude <= MAX_FISHING_DISTANCE
end

fishingStateRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	local session = activeFishers[player.UserId]
	if not session then
		return -- tidak sedang memancing: abaikan
	end
	if payload.Action == "Cancel" then
		releaseFisher(player)
	elseif payload.Action == "Finish" then
		releaseFisher(player)
		local quality = "Miss"
		if (payload.Quality == "Great" or payload.Quality == "Good") and isPlausibleCatch(player, session) then
			quality = payload.Quality
			fishingReadyAt[player.UserId] = os.clock() + CELEBRATE_SECONDS
		end
		local secretFish: string? = nil
		if session.SecretFish then
			-- Lemparan ini disambar ikan secret: yang menentukan hanya jumlah tarikan yang kena, bukan mutu tarikan biasa
			if quality ~= "Miss" and FishConfig.IsSecretWon(payload.Hits, payload.Tugs) then
				secretFish = session.SecretFish
			else
				quality = "SecretMiss"
			end
		end
		local caughtFish = ShopAndQuestService.CompleteFishing(player, quality, secretFish)
		if caughtFish then
			fishingStateRemote:FireClient(player, {
				Action = "Caught",
				Fish = caughtFish,
			})
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	activeFishers[player.UserId] = nil
	fishingReadyAt[player.UserId] = nil
end)

for _, fSpot in ipairs(VillageDetailBuilder.GetFishingPrompts()) do
	fSpot.Prompt.Triggered:Connect(function(player)
		if activeFishers[player.UserId] or os.clock() < (fishingReadyAt[player.UserId] or 0) then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not char or not hum or not hrp or not hrp:IsA("BasePart") or hum.SeatPart ~= nil then
			return
		end

		-- Lepas alat tani sementara & posisikan avatar berdiri mantap di ujung dermaga menghadap sungai!
		ToolVisualService.SetTool(player, nil)
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.AutoRotate = false
		local footH = hum.HipHeight + hrp.Size.Y * 0.5
		local standCenter = Vector3.new(fSpot.StandPos.X, fSpot.StandPos.Y + footH, fSpot.StandPos.Z)
		local lookTarget = Vector3.new(fSpot.WaterPos.X, standCenter.Y, fSpot.WaterPos.Z)
		char:PivotTo(CFrame.lookAt(standCenter, lookTarget))

		local profile = DataService.Get(player)
		local rodLevel = if profile.ToolLevels then (profile.ToolLevels.Joran or 1) else 1
		local secretFish = FishConfig.RollSecretBite()
		activeFishers[player.UserId] = {
			SecretFish = secretFish,
			StartedAt = os.clock(),
			RodLevel = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 3),
			StandPos = standCenter,
		}

		fishingStateRemote:FireClient(player, {
			Action = "Start",
			SpotName = fSpot.SpotName,
			StandPos = standCenter,
			WaterPos = fSpot.WaterPos,
			RodLevel = rodLevel,
			SecretFish = secretFish,
		})
	end)
end

-- Hubungkan Papan Pesanan Harian Warga di Alun-alun Desa
if prompts.OrderBoard then
	prompts.OrderBoard.Triggered:Connect(function(player)
		openShopRemote:FireClient(player, "DailyOrders")
	end)
end

-- Sumur desa: minum gratis
for _, wellPrompt in ipairs(VillageDetailBuilder.GetWellPrompts()) do
	wellPrompt.Triggered:Connect(function(player)
		EnergyService.DrinkWater(player)
	end)
end

-- Kotak kompos: isinya dari kotoran kandang yang diangkut pemain
local compostPrompt = VillageDetailBuilder.GetCompostPrompt()
if compostPrompt then
	compostPrompt.Triggered:Connect(function(player)
		LivestockService.TakeCompost(player)
	end)
end

-- Hubungkan Interaksi Hewan Ternak (Sapi, Kambing, Domba, Ayam -> +15 XP, hasilnya lebih cepat siap, dan Lencana Sahabat Ternak!)
local animalPetCooldown: { [string]: number } = {}
for _, animalInfo in ipairs(VillageDetailBuilder.GetAnimalPrompts()) do
	animalInfo.Prompt.Triggered:Connect(function(player)
		local cdKey = tostring(player.UserId) .. "_" .. animalInfo.Id
		local now = os.clock()
		local last = animalPetCooldown[cdKey] or 0
		if now - last < 25 then
			local rem = math.ceil(25 - (now - last))
			DataService.Notify(
				player,
				animalInfo.Name .. " Masih Kenyang",
				"Hewan ini baru saja disapa! Tunggu " .. tostring(rem) .. " detik lagi atau sapa hewan ternak lainnya.",
				"Info"
			)
			return
		end
		animalPetCooldown[cdKey] = now

		local pos = animalInfo.Model:GetPivot().Position
		ToolVisualService.Swing(player, "Plant")
		ToolVisualService.FX(pos + Vector3.new(0, 1.4, 0), "Heart", "Senang! +15 XP")
		VillageDetailBuilder.TriggerAnimalPetReaction(animalInfo.Id, player)

		local profile = DataService.Get(player)
		profile.Stats.AnimalsPetted = (profile.Stats.AnimalsPetted or 0) + 1
		LivestockService.Cheer(player, animalInfo.Kind)
		DataService.AddXP(player, 15)
		DataService.Sync(player)
		DataService.Notify(
			player,
			animalInfo.Name .. " Terasa Bahagia!",
			animalInfo.Fact .. " (+15 XP)",
			"Education"
		)
	end)
end

-- Hubungkan Papan Prediksi Cuaca di Tepi Kebun Utama (Rekomendasi Bibit Agronomi!)
local weatherBoardPrompt = VillageDetailBuilder.GetWeatherBoardPrompt()
if weatherBoardPrompt then
	weatherBoardPrompt.Triggered:Connect(function(player)
		local title, tip = WeatherService.GetForecastSummary()
		DataService.Notify(player, title, tip, "Education")
	end)
end

-- Hubungkan interaksi Task Membersihkan Gubuk Tua yang Kotor (5 titik lumut, sarang laba-laba, & kotoran luar-dalam!)
local TOTAL_HUT_DIRT = 5
for _, dustInfo in ipairs(prompts.HutDusts or {}) do
	dustInfo.Prompt.Triggered:Connect(function(player)
		if not dustInfo.Model.Parent then
			return
		end
		local pos = dustInfo.Model:GetPivot().Position
		ToolVisualService.FX(pos, "Cure", "Bersih!")
		dustInfo.Model:Destroy()

		ShopAndQuestService.RecordMetric(player, "HutCleaned", 1)
		local profile = DataService.Get(player)
		local count = math.min(TOTAL_HUT_DIRT, profile.Stats.HutCleaned or 0)
		if count < TOTAL_HUT_DIRT then
			DataService.Notify(
				player,
				"Membersihkan Gubuk (" .. tostring(count) .. "/" .. tostring(TOTAL_HUT_DIRT) .. ")",
				"Kotoran tersapu bersih! Sisa " .. tostring(TOTAL_HUT_DIRT - count) .. " titik kotoran lagi di sekitar teras & dalam gubuk.",
				"Info"
			)
		else
			GhibliMapBuilder.RestoreCleanHutVisuals()
			DataService.Notify(
				player,
				"Gubuk Tua Kini Bersih & Hangat!",
				"Seluruh lumut, lumpur, dan sarang laba-laba telah lenyap! Buka Peti Kayu Tua di sudut dalam gubuk.",
				"Success"
			)
		end
	end)
end

-- Hubungkan interaksi Peti Kayu Tua di dalam Gubuk (Sarung Tangan Pelindung penutup kutukan!)
if prompts.GloveChest then
	local chestData = prompts.GloveChest
	chestData.Prompt.Triggered:Connect(function(player)
		local profile = DataService.Get(player)
		if profile.HasGloves then
			DataService.Notify(
				player,
				"Sarung Tangan Sudah Dipakai",
				"Kamu sudah mengenakan sarung tangan kulit pelindung. Ikuti jalan hutan panjang ke utara menuju Desa Harmoni!",
				"Info"
			)
			return
		end
		local cleaned = profile.Stats.HutCleaned or 0
		if cleaned < TOTAL_HUT_DIRT then
			DataService.Notify(
				player,
				"Gubuk Masih Kotor",
				"Selesaikan dulu tugas membersihkan seluruh kotoran gubuk (" .. tostring(cleaned) .. "/" .. tostring(TOTAL_HUT_DIRT) .. ") sebelum membuka Peti Kayu Tua!",
				"Warning"
			)
			return
		end

		profile.HasGloves = true
		chestData.Lid.CFrame = chestData.OpenCF
		chestData.Prompt.ActionText = "Peti Sudah Dibuka"
		ToolVisualService.FX(chestData.Lid.Position, "Harvest", "Sarung Tangan Pelindung!")
		ToolVisualService.ApplyGloves(player)
		DataService.Notify(
			player,
			"Sarung Tangan Pelindung Ditemukan",
			"Kamu mengenakan sepasang sarung tangan kulit dari dalam peti. Kutukan di tanganmu tertutup — kini kamu siap bertani dan melangkah jauh ke utara menuju Desa Harmoni!",
			"Success"
		)
		ShopAndQuestService.RecordMetric(player, "FoundGloves", 1)
	end)
end

-- Deteksi batas alami Jalan Pulang Berkabut (TANPA PORTAL!):
-- Saat mahasiswa melangkah masuk ke Kabut Jalan Pulang (Z <= 1368 di Zona Penelitian),
-- langsung muncul Loading Screen lalu terbangun TEPAT DI DEPAN KABUT TEPI HUTAN (Z = 636), dekat TANIRO (Z = 610)!
local realmTransitionRemote = remotes:WaitForChild("PlayRealmTransition") :: RemoteEvent
local realmCooldown: { [number]: number } = {}

local tpResReset = remotes:FindFirstChild("TeleportResearch")
if tpResReset and tpResReset:IsA("RemoteEvent") then
	tpResReset.OnServerEvent:Connect(function(player)
		realmCooldown[player.UserId] = 0
	end)
end

task.spawn(function()
	while true do
		task.wait(0.15)
		local now = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			local last = realmCooldown[plr.UserId] or 0
			if now - last < 6 then
				continue
			end
			local char = plr.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				local p = hrp.Position
				if p.Z <= 1783 and p.Z >= 1740 and math.abs(p.X) <= 44 then
					local profCheck = DataService.Get(plr)
					local researchDone = (profCheck and profCheck.Stats and profCheck.Stats.ResearchChecks) or 0
					if researchDone < 3 then
						realmCooldown[plr.UserId] = now - 3.0
						DataService.Notify(
							plr,
							"Selesaikan Riset Lapangan Dulu (" .. tostring(researchDone) .. "/3)",
							"Periksa dulu Meja Catatan, Tanah Uji, & Daun Layu di Kebun Riset Fakultas sebelum berjalan pulang!",
							"Warning"
						)
						if char and char.PrimaryPart then
							char:PivotTo(CFrame.lookAt(Vector3.new(p.X, p.Y, 1806), Vector3.new(0, p.Y, 2080)))
						end
						continue
					end
					realmCooldown[plr.UserId] = now
					realmTransitionRemote:FireClient(plr, {
						Title = "Hujan & Kabut Sore",
						Subtitle = "Langkah pulang terasa semakin berat di tengah kabut... kelopak matamu berkedip sejenak.",
					})
					task.delay(1.35, function()
						local c = plr.Character
						local hum = if c then c:FindFirstChildOfClass("Humanoid") else nil
						if hum and hum.SeatPart then
							hum.Sit = false
							task.wait(0.1)
						end
						if c and c.PrimaryPart then
							local wakePos = TerrainBuilder.GetForestWakePos()
							local taniroPos = TerrainBuilder.GetForestTaniroPos()
							c:PivotTo(CFrame.lookAt(wakePos + Vector3.new(0, 3.2, 0), taniroPos + Vector3.new(0, 3.2, 0)))
							DataService.Get(plr).EnteredForest = true
							task.spawn(DataService.SavePlayer, plr)
						end
					end)
					task.delay(6.5, function()
						DataService.Notify(
							plr,
							"Terbangun di Hutan Belantara",
							"Kabut membawamu ke tepi jalur hutan belantara yang lebat. Sapa TANIRO di depanmu sebelum menyusuri hutan menuju Gubuk Tua!",
							"Success"
						)
					end)
				end
			end
		end
	end
end)

-- Hubungkan seluruh NPC Dialog (TANIRO Sang Petani Agung, Kades, Warga Lembah)
local dialogRemote = remotes:WaitForChild("OpenNPCDialog") :: RemoteEvent
for _, npcInfo in ipairs(prompts.DialogNPCs) do
	registerVillager(npcInfo.Name, npcInfo.Prompt)
	npcInfo.Prompt.Triggered:Connect(function(player)
		local isTaniro = (npcInfo.Name == "TANIRO")
		if isTaniro then
			local profile = DataService.Get(player)
			if (profile.Stats.MetTaniro or 0) <= 0 then
				DataService.Notify(
					player,
					"Tugas Baru: Bersihkan Gubuk Tua",
					"Susuri jalan setapak hutan belantara ke utara menuju Gubuk Tua, lalu bersihkan 5 titik kotoran & sarang laba-labanya!",
					"Success"
				)
				ShopAndQuestService.RecordMetric(player, "MetTaniro", 1)
			end
		end
		dialogRemote:FireClient(player, decorateDialog(player, {
			Name = npcInfo.Name,
			Role = npcInfo.Role,
			Lines = npcInfo.Lines,
			CanOpenQuiz = isTaniro,
		}))
	end)
end

-- Pastikan WalkSpeed open world aktif, posisi spawn sesuai progres cerita, & sarung tangan terpasang ulang tiap karakter spawn
local function isDemoAuthorized(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return game.CreatorId > 0 and player.UserId == game.CreatorId
end

-- MELANJUTKAN PERMAINAN: pemain yang sudah masuk dunia Desa Harmoni selalu muncul di dalam gubuknya.
-- Pemain yang masih riset di kampus tetap di Kebun Riset, karena misi pertamanya hanya ada di sana.
local welcomedBack: { [number]: boolean } = {}
local function getContinueSpawn(profile: any): (CFrame?, boolean)
	local stats = profile.Stats or {}
	local metTaniro = (stats.MetTaniro or 0) > 0 or (stats.HutCleaned or 0) > 0 or profile.HasGloves == true or (profile.ActiveQuestIndex or 1) >= 3
	if metTaniro then
		return GhibliMapBuilder.GetHutSpawnCFrame(), true
	elseif profile.EnteredForest then
		-- Belum sempat menyapa TANIRO: muncul di depannya supaya misinya tidak terlewat
		local wakePos = TerrainBuilder.GetForestWakePos()
		local taniroPos = TerrainBuilder.GetForestTaniroPos()
		return CFrame.lookAt(wakePos + Vector3.new(0, 3.2, 0), taniroPos + Vector3.new(0, 3.2, 0)), false
	end
	return nil, false
end

Players.PlayerRemoving:Connect(function(player)
	welcomedBack[player.UserId] = nil
end)

local function bindPlayerCharacter(player: Player)
	if not enforceSoloServer(player) then
		return
	end
	player.DevEnableMouseLock = false
	player:SetAttribute("CanUseDemoPanel", isDemoAuthorized(player))
	player.CharacterAdded:Connect(function(char)
		task.wait(0.2)
		EnergyService.ApplyDefaultSpeed(player)
		local profile = DataService.Get(player)
		if profile and profile.HasGloves then
			ToolVisualService.ApplyGloves(player)
		end
		if profile and profile.ToolLevels then
			ToolVisualService.SetToolLevels(player, profile.ToolLevels)
		end
		local hrp = char:WaitForChild("HumanoidRootPart", 5)
		local continueCF, atHut = getContinueSpawn(profile)
		if hrp and continueCF then
			char:PivotTo(continueCF)
			-- Roblox kadang memindahkan karakter ke titik spawn sesaat setelah muncul; pastikan tetap di tempat
			task.wait(0.15)
			if char.Parent and hrp:IsA("BasePart") and (hrp.Position - continueCF.Position).Magnitude > 40 then
				char:PivotTo(continueCF)
			end
			if not welcomedBack[player.UserId] then
				welcomedBack[player.UserId] = true
				local message = "Permainanmu dilanjutkan dari tepi hutan. Sapa TANIRO di depanmu untuk meneruskan perjalanan."
				if atHut then
					message = "Permainanmu dilanjutkan dari gubuk. Koin, tas, misi, dan ladangmu masih seperti terakhir kali."
				end
				task.delay(3, function()
					if player.Parent then
						DataService.Notify(
							player,
							"Selamat Datang Kembali — Hari ke-" .. tostring(profile.Day or 1),
							message,
							"Success"
						)
					end
				end)
			end
		elseif hrp and hrp:IsA("BasePart") and hrp.Position.Magnitude < 25 then
			-- Pastikan karakter tidak pernah nyasar di (0,0,0) saat spawn pertama kali
			char:PivotTo(CFrame.lookAt(Vector3.new(0, 3.6, 2112), Vector3.new(0, 3.6, 2065)))
		end
		welcomedBack[player.UserId] = true -- mati/respawn di sesi yang sama tidak perlu disambut lagi
		player:SetAttribute("SpawnReady", true)
	end)
end

Players.PlayerAdded:Connect(bindPlayerCharacter)
for _, existingPlr in ipairs(Players:GetPlayers()) do
	bindPlayerCharacter(existingPlr)
end

-- === MODE DEMO PRESENTASI PKM (KHUSUS AKUN OWNER / ROBLOX STUDIO SAJA!) ===
-- Terverifikasi 100% di Server — pemain publik biasa tidak bisa melihat maupun memanggil perintah ini.
local demoRemote = remotes:WaitForChild("DemoAction") :: RemoteEvent
demoRemote.OnServerEvent:Connect(function(player, payload)
	if not isDemoAuthorized(player) or type(payload) ~= "table" then
		return
	end
	local action = tostring(payload.Action or "")
	local profile = DataService.Get(player)

	if action == "SetWeather" and type(payload.WeatherId) == "string" then
		WeatherService.SetWeather(payload.WeatherId)
		DataService.Notify(player, "Demo Cuaca: " .. payload.WeatherId, "Cuaca & efek visual diubah secara instan untuk presentasi PKM.", "Info")
	elseif action == "SetTime" and type(payload.Hour) == "number" then
		WeatherService.SetClockTime(payload.Hour)
		local label = tostring(payload.Label or (tostring(payload.Hour) .. ":00"))
		DataService.Notify(player, "Demo Waktu: " .. label, "Pencahayaan, bintang langit, lentera, & kunang-kunang langsung disesuaikan.", "Info")
	elseif action == "RipenAll" then
		local count = FarmService.DemoRipenAll(player)
		DataService.Notify(player, "Tanaman Siap Panen (" .. tostring(count) .. " Petak)", "Tanaman matang sempurna & berkilau! Dekati petak di Kebun Utama untuk demo panen.", "Success")
	elseif action == "TriggerDisease" then
		local ok, dName = FarmService.DemoTriggerDisease(player)
		if ok then
			DataService.Notify(player, "Simulasi Penyakit: " .. dName, "Dekati petak sakit di Kebun Utama lalu tekan [E] untuk demo Diagnosis & Pengobatan!", "Warning")
		else
			DataService.Notify(player, "Demo Penyakit", dName, "Info")
		end
	elseif action == "AddMoney" then
		profile.Money = (profile.Money or 0) + 500
		DataService.Sync(player)
		DataService.Notify(player, "Demo +500 Koin", "Saldo saat ini: " .. tostring(profile.Money) .. " Koin.", "Success")
	elseif action == "SetLevel5" then
		if (profile.Level or 1) < 5 then
			profile.Level = 5
		end
		profile.XP = 0
		profile.NextLevelXP = 75 + profile.Level * 30
		profile.FarmerTitle = DataService.GetFarmerTitle(profile.Level)
		DataService.Sync(player)
		DataService.Notify(player, "Demo Level " .. tostring(profile.Level) .. " Aktif!", "Papan Pesanan Harian Warga kini terbuka dan siap didemokan!", "Success")
	elseif action == "UnlockAllAreas" then
		for _, areaId in ipairs({ "KebunTerbengkalai", "AreaEkspansi" }) do
			if not profile.UnlockedAreas[areaId] then
				profile.UnlockedAreas[areaId] = true
				GhibliMapBuilder.UnlockExpansionVisuals(areaId)
			end
		end
		profile.Stats.AreasUnlocked = 2
		DataService.Sync(player)
		DataService.Notify(player, "Seluruh Lahan Dibuka", "Kebun Utama, Kebun Terbengkalai, & Area Ekspansi kini terbuka semua.", "Success")
	elseif action == "GiveGloves" then
		profile.HasGloves = true
		profile.Stats.HutCleaned = TOTAL_HUT_DIRT
		profile.Stats.FoundGloves = math.max(1, profile.Stats.FoundGloves or 0)
		GhibliMapBuilder.RestoreCleanHutVisuals()
		for _, dustInfo in ipairs(prompts.HutDusts or {}) do
			if dustInfo.Model and dustInfo.Model.Parent then
				dustInfo.Model:Destroy()
			end
		end
		ToolVisualService.ApplyGloves(player)
		DataService.Sync(player)
		DataService.Notify(player, "Sarung Tangan Pelindung Terpasang", "Gubuk Tua dibersihkan & sarung tangan langsung terpasang untuk demo bertani.", "Success")
	elseif action == "RefillEnergy" then
		EnergyService.RefillAll(player)
		DataService.Notify(player, "Badan Bugar", "Energi, makan, minum, dan kesehatan dipulihkan penuh.", "Success")
	elseif action == "ToggleFestival" then
		local curOn = Workspace:GetAttribute("MarketFestivalActive") == true
		local nextOn = not curOn
		Workspace:SetAttribute("MarketFestivalActive", nextOn)
		GhibliMapBuilder.SetFestivalMode(nextOn)
		local festTitle = if nextOn then "Festival Hari Pasar Aktif!" else "Festival Hari Pasar Dimatikan"
		local festMsg = if nextOn then "Harga jual panen & ikan +25%! Ubah waktu ke Malam (20:30) untuk melihat Lentera Terbang & Kembang Api di atas Alun-alun!" else "Suasana Desa Harmoni kembali ke hari biasa."
		local festKind = if nextOn then "Success" else "Info"
		DataService.Notify(player, festTitle, festMsg, festKind)
	elseif action == "TeleportSpot" and type(payload.Spot) == "string" then
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and hum.SeatPart then
			hum.Sit = false
			task.wait(0.08)
		end
		if char and char.PrimaryPart then
			local spot = payload.Spot
			local destCF: CFrame? = nil
			if spot == "Riset" then
				realmCooldown[player.UserId] = 0
				destCF = CFrame.lookAt(Vector3.new(0, 3.6, 2112), Vector3.new(0, 3.6, 2065))
			elseif spot == "TANIRO" then
				local wakePos = TerrainBuilder.GetForestWakePos()
				local taniroPos = TerrainBuilder.GetForestTaniroPos()
				destCF = CFrame.lookAt(wakePos + Vector3.new(0, 3.4, 0), taniroPos + Vector3.new(0, 3.4, 0))
			elseif spot == "Gubuk" then
				local hutPos = TerrainBuilder.GetForestHutPos()
				destCF = CFrame.lookAt(hutPos + Vector3.new(-14, 3.4, 8), hutPos + Vector3.new(0, 3.4, 0))
			elseif spot == "AlunAlun" then
				destCF = CFrame.lookAt(Vector3.new(0, 3.6, 6), Vector3.new(0, 3.6, -44))
			elseif spot == "Kebun" then
				destCF = CFrame.lookAt(Vector3.new(-22, 3.6, 54), Vector3.new(-48, 3.6, 54))
			elseif spot == "Dermaga" then
				destCF = CFrame.lookAt(Vector3.new(-122.5, 3.6, -40), Vector3.new(-146, 3.6, -44))
			elseif spot == "Kandang" then
				destCF = CFrame.lookAt(Vector3.new(-76, 3.6, 102), Vector3.new(-102, 3.6, 102))
			end
			if destCF then
				char:PivotTo(destCF)
			end
		end
	end
end)

-- 5. Sinkronisasi aman begitu client selesai memuat MainClient (anti race-condition)
local requestSyncRemote = remotes:WaitForChild("RequestInitialSync") :: RemoteEvent
requestSyncRemote.OnServerEvent:Connect(function(player)
	local profile = DataService.Get(player)
	for areaId, isUnlocked in pairs(profile.UnlockedAreas) do
		if isUnlocked and areaId ~= "KebunUtama" then
			GhibliMapBuilder.UnlockExpansionVisuals(areaId)
		end
	end
	-- Pulihkan tanaman yang tersimpan (hanya untuk pemilik server solo; pemain lain segera dipindahkan)
	if RunService:IsStudio() or player.UserId == soloOwnerUserId then
		local away = DataService.GetOfflineSeconds(player)
		local restored, report = FarmService.RestorePlots(player, DataService.GetSavedPlots(player), away)
		if restored > 0 and report.Grown + report.Ready > 0 then
			local hours, minutes = math.floor(away / 3600), math.floor(away % 3600 / 60)
			local duration = if hours >= 48 then (tostring(math.floor(hours / 24)) .. " hari") elseif hours >= 1 then (tostring(hours) .. " jam") else (tostring(minutes) .. " menit")
			local parts = {}
			if report.Ready > 0 then
				table.insert(parts, tostring(report.Ready) .. " tanaman siap panen")
			end
			if report.Grown > 0 then
				table.insert(parts, tostring(report.Grown) .. " tanaman bertambah besar")
			end
			local dryNote = if report.Dry > 0 then " Tanahnya sudah kering, jangan lupa disiram." else ""
			task.delay(6.5, function() -- setelah sambutan "Selamat Datang Kembali"
				if player.Parent then
					DataService.Notify(player, "Selama Kamu Pergi (" .. duration .. ")", table.concat(parts, " dan ") .. "." .. dryNote, "Success")
				end
			end)
		end
	end
	-- Pulihkan keadaan gubuk: kotoran yang sudah dibersihkan tidak muncul lagi & peti tetap terbuka
	local cleanedDirt = profile.Stats.HutCleaned or 0
	if cleanedDirt > 0 and cleanedDirt < TOTAL_HUT_DIRT then
		local present = 0
		for _, dustInfo in ipairs(prompts.HutDusts or {}) do
			if dustInfo.Model and dustInfo.Model.Parent then
				present += 1
				if present > TOTAL_HUT_DIRT - cleanedDirt then
					dustInfo.Model:Destroy()
				end
			end
		end
	end
	if profile.HasGloves and prompts.GloveChest then
		prompts.GloveChest.Lid.CFrame = prompts.GloveChest.OpenCF
		prompts.GloveChest.Prompt.ActionText = "Peti Sudah Dibuka"
	end
	if (profile.Stats.HutCleaned or 0) >= TOTAL_HUT_DIRT then
		GhibliMapBuilder.RestoreCleanHutVisuals()
		for _, dustInfo in ipairs(prompts.HutDusts or {}) do
			if dustInfo.Model and dustInfo.Model.Parent then
				dustInfo.Model:Destroy()
			end
		end
	end
	local isMarketDay = profile.HasCompletedEnding or ((profile.Day or 1) >= 5 and (profile.Day or 1) % 5 == 0)
	if isMarketDay then
		Workspace:SetAttribute("MarketFestivalActive", true)
		GhibliMapBuilder.SetFestivalMode(true)
	end
	DataService.Sync(player)
	DataService.WarnIfNotSaving(player)
	local weatherRemote = remotes:FindFirstChild("WeatherChanged")
	if weatherRemote and weatherRemote:IsA("RemoteEvent") then
		local cfg = WeatherService.GetWeatherConfig()
		local clk = WeatherService.GetClock()
		weatherRemote:FireClient(player, {
			WeatherId = WeatherService.GetCurrentWeather(),
			DisplayName = cfg.DisplayName,
			Icon = cfg.Icon,
			Description = cfg.Description,
			ClockTime = clk,
			TimePhase = WeatherConfig.PhaseAt(clk),
		})
	end
end)

-- 6. Map siap: izinkan client minta sinkronisasi & spawn karakter (hanya pemilik server Solo!)
ReplicatedStorage:SetAttribute("MapReady", true)
Players.CharacterAutoLoads = true
for _, plr in ipairs(Players:GetPlayers()) do
	if RunService:IsStudio() or soloOwnerUserId == nil or plr.UserId == soloOwnerUserId then
		task.spawn(function()
			DataService.Get(plr) -- tunggu data tersimpan supaya langsung muncul di tempat yang benar
			if plr.Parent then
				plr:LoadCharacter()
			end
		end)
	end
end

print("[Desa Harmoni PKM] Server berhasil diinisialisasi! Selamat bertani di Desa Harmoni.")
