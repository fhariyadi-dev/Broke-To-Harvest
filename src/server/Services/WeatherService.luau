--!strict
-- ServerScriptService/Services/WeatherService.luau
-- Mengatur jam desa dan cuaca (Cerah, Berangin, Hujan). Server hanya menyimpan jam & cuaca sebagai atribut Workspace
-- ("JamDesa", "CuacaDesa"); warna dan terang langitnya dihaluskan di layar pemain oleh SkyController. Hanya satu pihak
-- yang menulis ke Lighting, jadi langit tidak lagi berkedip karena ditulis bergantian oleh server dan layar pemain.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local WeatherConfig = require(ReplicatedStorage.Configs.WeatherConfig)
local DataService = require(script.Parent:WaitForChild("DataService"))
local VillageDetailBuilder = require(script.Parent:WaitForChild("VillageDetailBuilder"))

local WeatherService = {}

local currentWeatherId = "Cerah"
local currentIndex = 1
local remotesFolder: Folder? = nil
local mapBuilderRef: any = nil
local festivalOverride = false

local clockNow = 8.25 -- jam desa (0..24)

local function getTimePhaseInfo(clockTime: number): (string, boolean)
	local phase = WeatherConfig.PhaseAt(clockTime)
	return phase, phase == "Malam" or phase == "Senja"
end

local function publishSky()
	Workspace:SetAttribute("JamDesa", clockNow)
	Workspace:SetAttribute("CuacaDesa", currentWeatherId)
	if mapBuilderRef and mapBuilderRef.SetLanternsEnabled then
		local _, isDuskOrNight = getTimePhaseInfo(clockNow)
		mapBuilderRef.SetLanternsEnabled(isDuskOrNight)
	end
end

local function getNextWeatherId(): string
	local nextIdx = (currentIndex % #WeatherConfig.Sequence) + 1
	return WeatherConfig.Sequence[nextIdx] or "Cerah"
end

local function getCropAdviceForWeather(wId: string): string
	if wId == "Hujan" then
		return "Rekomendasi: Tanam Padi & Stroberi! Hujan menyiram otomatis, tapi siapkan Fungisida untuk cegah jamur."
	elseif wId == "Berangin" then
		return "Rekomendasi: Tanam Kubis, Stroberi, & Jagung! Angin sejuk mempercepat pertumbuhan & menekan hama."
	end
	return "Rekomendasi: Tanam Tomat, Cabai, & Jagung! Sinar matahari cerah optimal untuk fotosintesis."
end

local function updateForecastBoard()
	local curCfg = WeatherConfig.Weathers[currentWeatherId]
	local nextId = getNextWeatherId()
	local nextCfg = WeatherConfig.Weathers[nextId]
	if curCfg and nextCfg then
		VillageDetailBuilder.UpdateWeatherBoard(
			"Sekarang: " .. curCfg.DisplayName,
			"Berikutnya: " .. nextCfg.DisplayName,
			getCropAdviceForWeather(nextId)
		)
	end
end

local function broadcastWeather()
	updateForecastBoard()
	if not remotesFolder then
		return
	end
	local weatherRemote = remotesFolder:FindFirstChild("WeatherChanged")
	if weatherRemote and weatherRemote:IsA("RemoteEvent") then
		local cfg = WeatherConfig.Weathers[currentWeatherId]
		local nextId = getNextWeatherId()
		local nextCfg = WeatherConfig.Weathers[nextId]
		local phase, _ = getTimePhaseInfo(clockNow)
		weatherRemote:FireAllClients({
			WeatherId = currentWeatherId,
			DisplayName = cfg.DisplayName,
			Icon = cfg.Icon,
			Description = cfg.Description,
			ClockTime = clockNow,
			TimePhase = phase,
			NextWeatherId = nextId,
			NextWeatherName = if nextCfg then nextCfg.DisplayName else nextId,
			NextWeatherIcon = if nextCfg then nextCfg.Icon else "",
			NextWeatherTip = getCropAdviceForWeather(nextId),
		})
	end
end

function WeatherService.Init(remotes: Folder, mapBuilder: any)
	remotesFolder = remotes
	mapBuilderRef = mapBuilder

	publishSky()
	updateForecastBoard()

	Players.PlayerAdded:Connect(function(player)
		task.delay(1.5, function()
			if remotesFolder then
				local weatherRemote = remotesFolder:FindFirstChild("WeatherChanged")
				if weatherRemote and weatherRemote:IsA("RemoteEvent") then
					local cfg = WeatherConfig.Weathers[currentWeatherId]
					weatherRemote:FireClient(player, {
						WeatherId = currentWeatherId,
						DisplayName = cfg.DisplayName,
						Icon = cfg.Icon,
						Description = cfg.Description,
						ClockTime = clockNow,
						TimePhase = getTimePhaseInfo(clockNow),
					})
				end
			end
		end)
	end)

	-- Jam desa maju tiap 14 detik; di layar pemain pergerakannya disambung halus
	local lastPhase = "Pagi"
	task.spawn(function()
		while true do
			task.wait(14)
			if not festivalOverride then
				-- Tengah malam lewat lebih cepat, tetapi tetap berjalan; dulu jamnya melompat dari 22.36 ke 06.36
				local late = clockNow >= 22.6 or clockNow < 5
				clockNow = (clockNow + (if late then 1 else 0.34)) % 24
				publishSky()
				local curPhase = getTimePhaseInfo(clockNow)
				if curPhase ~= lastPhase then
					lastPhase = curPhase
					broadcastWeather()
				end
			end
		end
	end)

	-- Loop pergantian cuaca dinamis
	task.spawn(function()
		while true do
			task.wait(WeatherConfig.CycleDurationSeconds)
			if not festivalOverride then
				WeatherService.SetNextWeather()
			end
		end
	end)
end

function WeatherService.GetClock(): number
	return clockNow
end

function WeatherService.GetCurrentWeather(): string
	return currentWeatherId
end

function WeatherService.GetWeatherConfig()
	return WeatherConfig.Weathers[currentWeatherId]
end

function WeatherService.GetForecastSummary(): (string, string)
	local nextId = getNextWeatherId()
	local nextCfg = WeatherConfig.Weathers[nextId]
	local title = "Prediksi Berikutnya: " .. (if nextCfg then (nextCfg.Icon .. " " .. nextCfg.DisplayName) else nextId)
	return title, getCropAdviceForWeather(nextId)
end

-- Data untuk stasiun cuaca Kebun Riset. Angkanya simulasi, mengikuti cuaca & jam di dalam game.
local STATION_BASE = {
	Cerah = { Temp = 31, Humidity = 62, Wind = 7, Rain = 0 },
	Berangin = { Temp = 27, Humidity = 70, Wind = 21, Rain = 0 },
	Hujan = { Temp = 24, Humidity = 91, Wind = 11, Rain = 6 },
}
function WeatherService.GetStationReport(): any
	local cfg = WeatherConfig.Weathers[currentWeatherId]
	local base = STATION_BASE[currentWeatherId]
	local hour = clockNow
	-- Paling panas sekitar pukul 14, paling sejuk menjelang pagi
	local warm = math.cos((hour - 14) / 24 * 2 * math.pi)
	local phase = getTimePhaseInfo(hour)
	local crops = {}
	for _, cropId in ipairs(CropConfig.Order) do
		local crop = CropConfig.Crops[cropId]
		if crop.PreferredWeather[currentWeatherId] then
			table.insert(crops, crop.DisplayName)
		end
	end
	local nextCfg = WeatherConfig.Weathers[getNextWeatherId()]
	return {
		Weather = cfg.DisplayName,
		Clock = string.format("%02d.%02d", math.floor(hour), math.floor(hour % 1 * 60)),
		Phase = phase,
		Temp = math.floor(base.Temp + warm * 3 + 0.5),
		Humidity = math.floor(base.Humidity - warm * 6 + 0.5),
		Wind = base.Wind,
		Rain = base.Rain,
		Crops = crops,
		Next = nextCfg.DisplayName,
		NextTip = getCropAdviceForWeather(nextCfg.Id),
	}
end

function WeatherService.SetWeather(weatherId: string)
	if not WeatherConfig.Weathers[weatherId] then
		return
	end
	currentWeatherId = weatherId
	for idx, seqId in ipairs(WeatherConfig.Sequence) do
		if seqId == weatherId then
			currentIndex = idx
			break
		end
	end
	publishSky()
	for _, plr in ipairs(Players:GetPlayers()) do
		DataService.RecordJournalWeather(plr, weatherId)
		DataService.Sync(plr)
	end
	broadcastWeather()
end

function WeatherService.SetNextWeather()
	currentIndex = (currentIndex % #WeatherConfig.Sequence) + 1
	local nextId = WeatherConfig.Sequence[currentIndex]
	WeatherService.SetWeather(nextId)
end

function WeatherService.AdvanceWeatherForNewDay()
	clockNow = 7.5
	WeatherService.SetNextWeather()
end

function WeatherService.SetClockTime(hour: number)
	festivalOverride = false
	clockNow = math.clamp(hour, 0, 23.9)
	publishSky()
	broadcastWeather()
end

function WeatherService.SetFestivalGoldenHour(enabled: boolean)
	festivalOverride = enabled
	if enabled then
		clockNow = 17.15 -- sore keemasan
		WeatherService.SetWeather("Cerah")
		if mapBuilderRef then
			mapBuilderRef.SetLanternsEnabled(true)
		end
	end
end

return WeatherService
