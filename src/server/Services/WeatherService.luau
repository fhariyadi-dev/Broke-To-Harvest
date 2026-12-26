--!strict
-- ServerScriptService/Services/WeatherService.luau
-- Mengatur siklus waktu Ghibli (pagi hangat -> sore keemasan) dan cuaca dinamis (Cerah, Berangin, Hujan).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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

local function getTimePhaseInfo(clockTime: number): (string, boolean)
	if clockTime >= 18.4 or clockTime < 5.8 then
		return "Malam", true
	elseif clockTime >= 16.0 then
		return "Senja", true
	elseif clockTime >= 11.0 then
		return "Siang", false
	end
	return "Pagi", false
end

local function applyLightingForWeather(weatherId: string)
	local cfg = WeatherConfig.Weathers[weatherId]
	if not cfg then
		return
	end

	local clockTime = Lighting.ClockTime
	local phase, isDuskOrNight = getTimePhaseInfo(clockTime)

	local targetAmbient = cfg.Ambient
	local targetOutdoor = cfg.OutdoorAmbient
	local targetBrightness = cfg.Brightness
	local targetTint = cfg.TintColor
	local targetSunRays = cfg.SunRaysIntensity

	if phase == "Senja" then
		-- Golden Hour Senja Ghibli hangat keemasan!
		targetAmbient = Color3.fromRGB(162, 134, 118)
		targetOutdoor = Color3.fromRGB(184, 136, 108)
		targetBrightness = math.max(1.5, cfg.Brightness * 0.72)
		targetTint = Color3.fromRGB(255, 224, 192)
		targetSunRays = math.max(cfg.SunRaysIntensity, 0.16)
	elseif phase == "Malam" then
		-- Malam Pedesaan Ghibli biru indigo lembut + terang hangat (tetap jelas terlihat + kunang-kunang menyala!)
		targetAmbient = Color3.fromRGB(78, 92, 128)
		targetOutdoor = Color3.fromRGB(64, 78, 116)
		targetBrightness = 1.05
		targetTint = Color3.fromRGB(196, 214, 248)
		targetSunRays = 0.02
	end

	local tweenInfo = TweenInfo.new(3.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

	TweenService:Create(Lighting, tweenInfo, {
		Ambient = targetAmbient,
		OutdoorAmbient = targetOutdoor,
		Brightness = targetBrightness,
	}):Play()

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, tweenInfo, {
			Density = cfg.AtmosphereDensity,
			Offset = cfg.AtmosphereOffset,
			Color = if phase == "Malam" then Color3.fromRGB(72, 92, 138) elseif phase == "Senja" then Color3.fromRGB(246, 186, 146) else cfg.AtmosphereColor,
			Decay = if phase == "Malam" then Color3.fromRGB(48, 62, 98) else cfg.AtmosphereDecay,
		}):Play()
	end

	local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if colorCorrection then
		TweenService:Create(colorCorrection, tweenInfo, {
			TintColor = targetTint,
		}):Play()
	end

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		TweenService:Create(sunRays, tweenInfo, {
			Intensity = targetSunRays,
		}):Play()
	end

	if mapBuilderRef and mapBuilderRef.SetLanternsEnabled then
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
			"Sekarang: " .. curCfg.Icon .. " " .. curCfg.DisplayName,
			"Prediksi Berikutnya: " .. nextCfg.Icon .. " " .. nextCfg.DisplayName,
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
		local phase, _ = getTimePhaseInfo(Lighting.ClockTime)
		weatherRemote:FireAllClients({
			WeatherId = currentWeatherId,
			DisplayName = cfg.DisplayName,
			Icon = cfg.Icon,
			Description = cfg.Description,
			ClockTime = Lighting.ClockTime,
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

	Lighting.ClockTime = 8.25 -- Pagi cerah hangat seperti gambar referensi Ghibli
	applyLightingForWeather(currentWeatherId)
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
						ClockTime = Lighting.ClockTime,
					})
				end
			end
		end)
	end)

	-- Loop waktu Siang -> Sore Keemasan -> Malam Berkunang-kunang -> Pagi (update tiap 14 detik, 0 lag lighting!)
	local lastPhase = "Pagi"
	task.spawn(function()
		while true do
			task.wait(14)
			if not festivalOverride then
				local nextClock = Lighting.ClockTime + 0.34
				if nextClock >= 22.6 then
					nextClock = 6.6
				end
				Lighting.ClockTime = nextClock

				local curPhase, isDuskOrNight = getTimePhaseInfo(nextClock)
				if curPhase ~= lastPhase then
					lastPhase = curPhase
					applyLightingForWeather(currentWeatherId)
					broadcastWeather()
				elseif mapBuilderRef and mapBuilderRef.SetLanternsEnabled then
					mapBuilderRef.SetLanternsEnabled(isDuskOrNight)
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
	local hour = Lighting.ClockTime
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
	applyLightingForWeather(weatherId)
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
	Lighting.ClockTime = 7.5
	WeatherService.SetNextWeather()
end

function WeatherService.SetClockTime(hour: number)
	festivalOverride = false
	Lighting.ClockTime = math.clamp(hour, 0, 23.9)
	applyLightingForWeather(currentWeatherId)
	broadcastWeather()
end

function WeatherService.SetFestivalGoldenHour(enabled: boolean)
	festivalOverride = enabled
	if enabled then
		Lighting.ClockTime = 17.15 -- Golden hour sore Ghibli!
		WeatherService.SetWeather("Cerah")
		if mapBuilderRef then
			mapBuilderRef.SetLanternsEnabled(true)
		end
	end
end

return WeatherService
