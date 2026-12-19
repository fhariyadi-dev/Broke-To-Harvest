--!strict
-- ServerScriptService/Services/WeatherService.luau
-- Mengatur siklus waktu Ghibli (pagi hangat -> sore keemasan) dan cuaca dinamis (Cerah, Berangin, Hujan).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local WeatherConfig = require(ReplicatedStorage.Configs.WeatherConfig)

local WeatherService = {}

local currentWeatherId = "Cerah"
local currentIndex = 1
local remotesFolder: Folder? = nil
local mapBuilderRef: any = nil
local festivalOverride = false

local function applyLightingForWeather(weatherId: string)
	local cfg = WeatherConfig.Weathers[weatherId]
	if not cfg then
		return
	end

	local tweenInfo = TweenInfo.new(3.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

	TweenService:Create(Lighting, tweenInfo, {
		Ambient = cfg.Ambient,
		OutdoorAmbient = cfg.OutdoorAmbient,
		Brightness = cfg.Brightness,
	}):Play()

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		TweenService:Create(atmosphere, tweenInfo, {
			Density = cfg.AtmosphereDensity,
			Offset = cfg.AtmosphereOffset,
			Color = cfg.AtmosphereColor,
			Decay = cfg.AtmosphereDecay,
		}):Play()
	end

	local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if colorCorrection then
		TweenService:Create(colorCorrection, tweenInfo, {
			TintColor = cfg.TintColor,
		}):Play()
	end

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		TweenService:Create(sunRays, tweenInfo, {
			Intensity = cfg.SunRaysIntensity,
		}):Play()
	end
end

local function broadcastWeather()
	if not remotesFolder then
		return
	end
	local weatherRemote = remotesFolder:FindFirstChild("WeatherChanged")
	if weatherRemote and weatherRemote:IsA("RemoteEvent") then
		local cfg = WeatherConfig.Weathers[currentWeatherId]
		weatherRemote:FireAllClients({
			WeatherId = currentWeatherId,
			DisplayName = cfg.DisplayName,
			Icon = cfg.Icon,
			Description = cfg.Description,
			ClockTime = Lighting.ClockTime,
		})
	end
end

function WeatherService.Init(remotes: Folder, mapBuilder: any)
	remotesFolder = remotes
	mapBuilderRef = mapBuilder

	Lighting.ClockTime = 8.25 -- Pagi cerah hangat seperti gambar referensi Ghibli
	applyLightingForWeather(currentWeatherId)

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

	-- Loop waktu lembut: update hanya tiap 20 detik agar Roblox TIDAK me-rebuild lighting/shadow cubemap tiap 2 detik!
	task.spawn(function()
		while true do
			task.wait(20)
			if not festivalOverride then
				local nextClock = Lighting.ClockTime + 0.35
				if nextClock >= 17.8 then
					nextClock = 7.4
				end
				Lighting.ClockTime = nextClock

				-- Nyalakan lampu jalan & lampion otomatis saat sore menjelang petang
				if mapBuilderRef then
					mapBuilderRef.SetLanternsEnabled(nextClock >= 16.4 or nextClock <= 7.5)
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

function WeatherService.SetWeather(weatherId: string)
	if not WeatherConfig.Weathers[weatherId] then
		return
	end
	currentWeatherId = weatherId
	applyLightingForWeather(weatherId)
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
