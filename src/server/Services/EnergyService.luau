--!strict
-- ServerScriptService/Services/EnergyService.luau
-- Sistem stamina/energi: aktivitas bertani menguras energi tubuh petani tua, kelelahan memperlambat langkah,
-- makan/minum & tidur di Gubuk Petani Tua memulihkan energi & meredam rasa letih kutukan.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)

local EnergyService = {}
local DataServiceRef: any = nil
local WeatherServiceRef: any = nil
local FarmServiceRef: any = nil
local MapBuilderRef: any = nil
local RemotesRef: Folder? = nil

local NORMAL_WALK_SPEED = 20
local SPRINT_WALK_SPEED = 32
local TIRED_WALK_SPEED = 11

local sprintingState: { [number]: boolean } = {}

local function updateWalkSpeed(player: Player, energy: number)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if energy <= 15 then
		sprintingState[player.UserId] = false
		humanoid.WalkSpeed = TIRED_WALK_SPEED
	elseif sprintingState[player.UserId] then
		humanoid.WalkSpeed = SPRINT_WALK_SPEED
	else
		humanoid.WalkSpeed = NORMAL_WALK_SPEED
	end
end

function EnergyService.SetSprinting(player: Player, enabled: boolean)
	local profile = DataServiceRef.Get(player)
	sprintingState[player.UserId] = enabled and (profile.Energy > 15)
	updateWalkSpeed(player, profile.Energy)
end

function EnergyService.SetFarmService(farmService: any)
	FarmServiceRef = farmService
end

function EnergyService.SetMapBuilder(mapBuilder: any)
	MapBuilderRef = mapBuilder
end

function EnergyService.ApplyDefaultSpeed(player: Player)
	local profile = DataServiceRef.Get(player)
	updateWalkSpeed(player, profile.Energy)
end

function EnergyService.Init(dataService: any, weatherService: any, remotes: Folder)
	DataServiceRef = dataService
	WeatherServiceRef = weatherService
	RemotesRef = remotes

	local useFoodRemote = remotes:FindFirstChild("UseFood")
	if useFoodRemote and useFoodRemote:IsA("RemoteEvent") then
		useFoodRemote.OnServerEvent:Connect(function(player, itemId)
			if type(itemId) == "string" then
				EnergyService.ConsumeFood(player, itemId)
			end
		end)
	end

	local sprintRemote = remotes:FindFirstChild("ToggleSprint")
	if sprintRemote and sprintRemote:IsA("RemoteEvent") then
		sprintRemote.OnServerEvent:Connect(function(player, enabled)
			EnergyService.SetSprinting(player, enabled == true)
		end)
	end
end

function EnergyService.Consume(player: Player, amount: number): boolean
	local profile = DataServiceRef.Get(player)
	if profile.Energy <= 0 or profile.Energy < amount then
		updateWalkSpeed(player, profile.Energy)
		DataServiceRef.Notify(
			player,
			"Tubuh Tua Kelelahan!",
			"Energimu habis dan rasa letih kutukan terasa berat! Minum/makan bekal dari Inventaris atau istirahat di Gubuk Petani Tua.",
			"Warning"
		)
		return false
	end

	profile.Energy = math.max(0, profile.Energy - amount)
	updateWalkSpeed(player, profile.Energy)

	if profile.Energy <= 15 and profile.Energy > 0 then
		DataServiceRef.Notify(
			player,
			"Energi Menipis (" .. tostring(profile.Energy) .. "%)",
			"Tubuhmu mulai lemah. Segera makan/minum bekal atau beristirahat di Gubuk Petani Tua.",
			"Warning"
		)
	end

	DataServiceRef.Sync(player)
	return true
end

function EnergyService.ConsumeFood(player: Player, itemId: string)
	local itemInfo = ShopConfig.Items[itemId]
	if not itemInfo or itemInfo.Category ~= "Konsumsi" then
		return
	end

	local profile = DataServiceRef.Get(player)
	local owned = profile.Items[itemId] or 0
	if owned <= 0 then
		DataServiceRef.Notify(player, "Stok Kosong", "Kamu belum punya " .. itemInfo.DisplayName .. ". Beli dulu di Pasar Desa!", "Warning")
		return
	end

	if profile.Energy >= profile.MaxEnergy then
		DataServiceRef.Notify(player, "Energi Sudah Penuh", "Energimu masih 100%, simpan bekalmu untuk nanti!", "Info")
		return
	end

	DataServiceRef.AddCount(profile.Items, itemId, -1)
	local restore = itemInfo.EnergyRestore or 30
	profile.Energy = math.min(profile.MaxEnergy, profile.Energy + restore)
	updateWalkSpeed(player, profile.Energy)

	DataServiceRef.Notify(
		player,
		"Segar Kembali!",
		"Mengonsumsi " .. itemInfo.DisplayName .. " (+" .. tostring(restore) .. " Energi).",
		"Success"
	)
	DataServiceRef.Sync(player)
end

function EnergyService.RestAtHome(player: Player)
	local profile = DataServiceRef.Get(player)
	profile.Energy = profile.MaxEnergy
	profile.Day += 1
	updateWalkSpeed(player, profile.Energy)

	if WeatherServiceRef then
		WeatherServiceRef.AdvanceWeatherForNewDay()
	end

	local grownCount = 0
	if FarmServiceRef then
		grownCount = FarmServiceRef.AdvanceDay()
	end
	-- Segarkan Pesanan Harian Warga untuk hari baru & simpan progres ke DataStore
	if profile.DailyOrder then
		profile.DailyOrder.DayAssigned = 0
	end
	task.spawn(DataServiceRef.SavePlayer, player) -- jangan menahan layar tidur bila DataStore lambat
	if RemotesRef then
		local sleepRemote = RemotesRef:FindFirstChild("PlaySleep")
		if sleepRemote and sleepRemote:IsA("RemoteEvent") then
			sleepRemote:FireClient(player, { Day = profile.Day, Grown = grownCount })
		end
	end

	-- Mini-Event Hari Pasar / Festival Panen otomatis setiap kelipatan Hari ke-5 (atau setelah Ending)!
	local isFestivalDay = profile.HasCompletedEnding or (profile.Day >= 5 and profile.Day % 5 == 0)
	Workspace:SetAttribute("MarketFestivalActive", isFestivalDay)
	if MapBuilderRef and MapBuilderRef.SetFestivalMode then
		MapBuilderRef.SetFestivalMode(isFestivalDay)
	end

	local wakeTitle = if isFestivalDay then ("🏮 Hari Pasar! — Hari ke-" .. tostring(profile.Day)) else ("Selamat Pagi — Hari ke-" .. tostring(profile.Day))
	local wakeBody = if isFestivalDay then ("Festival Hari Pasar Desa Harmoni tiba! Semua harga jual panen & ikan +25%, energi pulih 100%, " .. tostring(grownCount) .. " tanaman tumbuh semalam, dan malam nanti ada Lentera Terbang & Kembang Api di Alun-alun!") else ("Kamu beristirahat pulas di Gubuk Petani Tua. Kutukan terasa sedikit mereda, energi pulih 100%, dan " .. tostring(grownCount) .. " tanaman yang sudah disiram tumbuh semalam!")
	DataServiceRef.Notify(player, wakeTitle, wakeBody, "Success")
	DataServiceRef.Sync(player)
end

return EnergyService
