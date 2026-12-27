--!strict
-- ServerScriptService/Services/EnergyService.luau
-- KEBUTUHAN TUBUH: energi terpakai saat bertani & berlari, perut lapar dan haus seiring waktu, kesehatan turun bila
-- keduanya dibiarkan kosong. Makan, minum, dan tidur memulihkannya. Hitungannya ada di VitalsConfig.
-- Nilai terbaru dikirim lewat Attribute pemain (Vital...), jadi tidak perlu mengirim seluruh data tiap 5 detik.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)
local VitalsConfig = require(ReplicatedStorage.Configs.VitalsConfig)

local EnergyService = {}
local DataServiceRef: any = nil
local WeatherServiceRef: any = nil
local FarmServiceRef: any = nil
local MapBuilderRef: any = nil
local RemotesRef: Folder? = nil

local NORMAL_WALK_SPEED = 20
local SPRINT_WALK_SPEED = 26
local TIRED_WALK_SPEED = 11

local sprintingState: { [number]: boolean } = {}

local warned: { [number]: { [string]: boolean } } = {} -- peringatan yang sudah tampil, supaya tidak berulang
local lastDrink: { [number]: number } = {}

local function percent(value: any): number
	return math.clamp(tonumber(value) or 100, 0, 100)
end

local function publish(player: Player, profile: any)
	player:SetAttribute("VitalHealth", math.ceil(percent(profile.Health)))
	player:SetAttribute("VitalEnergy", math.ceil(math.clamp(tonumber(profile.Energy) or 100, 0, profile.MaxEnergy or 100)))
	player:SetAttribute("VitalHunger", math.ceil(percent(profile.Hunger)))
	player:SetAttribute("VitalThirst", math.ceil(percent(profile.Thirst)))
end

-- Lapar & haus baru berjalan setelah pemain tiba di dunia Desa Harmoni (bertemu TANIRO); selama riset di kampus tidak.
local function needsFood(profile: any): boolean
	local stats = profile.Stats or {}
	return profile.HasGloves == true or (stats.HutCleaned or 0) > 0 or (stats.MetTaniro or 0) > 0
end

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
	publish(player, profile)
end

local WARNINGS = {
	Hunger = { "Perut Mulai Lapar", "Makan bekal dari Tas, atau beli Singkong Rebus dan Nasi di Pasar Desa." },
	Thirst = { "Tenggorokan Kering", "Minum bekal dari Tas, atau timba air di sumur desa. Gratis." },
	Health = { "Badan Terasa Lemah", "Segera makan dan minum. Bila kesehatan habis, kamu akan pingsan." },
}

local function warnOnce(player: Player, profile: any)
	local seen = warned[player.UserId] or {}
	warned[player.UserId] = seen
	for name, message in pairs(WARNINGS) do
		local value = percent(profile[name])
		if value <= VitalsConfig.LOW and not seen[name] then
			seen[name] = true
			DataServiceRef.Notify(player, message[1], message[2], "Warning")
		elseif value > VitalsConfig.LOW + 15 then
			seen[name] = false
		end
	end
end

-- Kesehatan habis: warga menggotong pemain ke gubuknya. Tidak ada barang atau koin yang hilang.
local function faint(player: Player, profile: any)
	for name, value in pairs(VitalsConfig.FAINT) do
		profile[name] = value
	end
	local character = player.Character
	local home = if MapBuilderRef and MapBuilderRef.GetHutSpawnCFrame then MapBuilderRef.GetHutSpawnCFrame() else nil
	if character and home then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.SeatPart then
			humanoid.Sit = false
			task.wait(0.15)
		end
		character:PivotTo(home)
	end
	DataServiceRef.Notify(player, "Kamu Sempat Pingsan", "Warga menggotongmu ke gubuk dan memberi makan serta minum. Barang dan koinmu tetap utuh. Jangan lupa bekal, ya.", "Warning")
	DataServiceRef.Sync(player)
end

local function stepPlayer(player: Player)
	local profile = DataServiceRef.Get(player)
	if not profile or not needsFood(profile) then
		publish(player, profile or {})
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local running = sprintingState[player.UserId] == true and humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1 and humanoid.SeatPart == nil
	local nextVitals = VitalsConfig.Step({
		Hunger = percent(profile.Hunger), Thirst = percent(profile.Thirst), Health = percent(profile.Health), Energy = percent(profile.Energy),
	}, running)
	profile.Hunger, profile.Thirst, profile.Health = nextVitals.Hunger, nextVitals.Thirst, nextVitals.Health
	local before = profile.Energy
	profile.Energy = nextVitals.Energy
	if (before <= 15) ~= (profile.Energy <= 15) then
		updateWalkSpeed(player, profile.Energy)
	end
	if profile.Health <= 0 then
		faint(player, profile)
	else
		warnOnce(player, profile)
	end
	publish(player, profile)
end

-- Minum air sumur: gratis, dengan jeda sebentar
function EnergyService.DrinkWater(player: Player)
	local now = os.clock()
	if now - (lastDrink[player.UserId] or 0) < 3 then
		return
	end
	lastDrink[player.UserId] = now
	local profile = DataServiceRef.Get(player)
	if percent(profile.Thirst) >= 97 then
		DataServiceRef.Notify(player, "Belum Haus", "Air sumurnya segar, tapi kamu masih cukup minum.", "Info")
		return
	end
	profile.Thirst = math.min(100, percent(profile.Thirst) + VitalsConfig.WELL_DRINK)
	publish(player, profile)
	DataServiceRef.Notify(player, "Segarnya!", "Air sumur desa menghilangkan hausmu.", "Success")
	DataServiceRef.Sync(player)
end

function EnergyService.RefillAll(player: Player)
	local profile = DataServiceRef.Get(player)
	profile.Energy, profile.Hunger, profile.Thirst, profile.Health = profile.MaxEnergy or 100, 100, 100, 100
	updateWalkSpeed(player, profile.Energy)
	publish(player, profile)
	DataServiceRef.Sync(player)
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

	Players.PlayerRemoving:Connect(function(player)
		warned[player.UserId], lastDrink[player.UserId], sprintingState[player.UserId] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(VitalsConfig.TICK_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				if player:GetAttribute("SpawnReady") == true then
					local ok, err = pcall(stepPlayer, player)
					if not ok then
						warn("[EnergyService] " .. tostring(err))
					end
				end
			end
		end
	end)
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
			"Energi Menipis (" .. tostring(math.ceil(profile.Energy)) .. "%)",
			"Tubuhmu mulai lemah. Segera makan/minum bekal atau beristirahat di Gubuk Petani Tua.",
			"Warning"
		)
	end

	publish(player, profile)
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

	-- Yang dipulihkan bekal ini, dan apakah masih ada gunanya dimakan sekarang
	local gains = {
		{ Key = "Hunger", Label = "Makan", Amount = itemInfo.HungerRestore or 0, Max = 100 },
		{ Key = "Thirst", Label = "Minum", Amount = itemInfo.ThirstRestore or 0, Max = 100 },
		{ Key = "Energy", Label = "Energi", Amount = itemInfo.EnergyRestore or 0, Max = profile.MaxEnergy or 100 },
		{ Key = "Health", Label = "Kesehatan", Amount = itemInfo.HealthRestore or 0, Max = 100 },
	}
	local useful = false
	for _, gain in ipairs(gains) do
		if gain.Amount > 0 and (tonumber(profile[gain.Key]) or 100) < gain.Max - 2 then
			useful = true
		end
	end
	if not useful then
		DataServiceRef.Notify(player, "Belum Perlu", "Badanmu masih segar. Simpan " .. itemInfo.DisplayName .. " untuk nanti.", "Info")
		return
	end

	DataServiceRef.AddCount(profile.Items, itemId, -1)
	local summary = {}
	for _, gain in ipairs(gains) do
		if gain.Amount > 0 then
			profile[gain.Key] = math.min(gain.Max, (tonumber(profile[gain.Key]) or 100) + gain.Amount)
			table.insert(summary, gain.Label .. " +" .. tostring(gain.Amount))
		end
	end
	updateWalkSpeed(player, profile.Energy)
	publish(player, profile)
	DataServiceRef.Notify(player, itemInfo.DisplayName .. " Dinikmati", table.concat(summary, "  •  "), "Success")
	DataServiceRef.Sync(player)
end

function EnergyService.RestAtHome(player: Player)
	local profile = DataServiceRef.Get(player)
	profile.Energy = profile.MaxEnergy
	profile.Health = 100
	-- Bangun pagi: badan bugar, tetapi perut mulai kosong
	profile.Hunger = math.max(20, percent(profile.Hunger) - 12)
	profile.Thirst = math.max(20, percent(profile.Thirst) - 12)
	profile.Day += 1
	updateWalkSpeed(player, profile.Energy)
	publish(player, profile)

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

	local wakeTitle = if isFestivalDay then ("Hari Pasar! — Hari ke-" .. tostring(profile.Day)) else ("Selamat Pagi — Hari ke-" .. tostring(profile.Day))
	local wakeBody = if isFestivalDay then ("Festival Hari Pasar Desa Harmoni tiba! Semua harga jual panen & ikan +25%, energi pulih 100%, " .. tostring(grownCount) .. " tanaman tumbuh semalam, dan malam nanti ada Lentera Terbang & Kembang Api di Alun-alun!") else ("Kamu beristirahat pulas di Gubuk Petani Tua. Kutukan terasa sedikit mereda, energi pulih 100%, dan " .. tostring(grownCount) .. " tanaman yang sudah disiram tumbuh semalam!")
	DataServiceRef.Notify(player, wakeTitle, wakeBody, "Success")
	DataServiceRef.Sync(player)
end

return EnergyService
