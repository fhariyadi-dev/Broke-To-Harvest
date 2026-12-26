--!strict
-- ReplicatedStorage/Configs/WeatherConfig.luau
-- Siklus cuaca dinamis & palet atmosfer bernuansa Studio Ghibli.

local WeatherConfig = {}

WeatherConfig.CycleDurationSeconds = 95

WeatherConfig.Weathers = {
	Cerah = {
		Id = "Cerah",
		DisplayName = "Cerah Hangat",
		Icon = "☀️",
		Description = "Sinar matahari lembut menyinari desa. Cocok untuk Tomat, Cabai, dan Jagung!",
		AutoWater = false,
		DiseaseMultiplier = 1.0,
		AtmosphereDensity = 0.28,
		AtmosphereOffset = 0.25,
		AtmosphereColor = Color3.fromRGB(216, 222, 226),
		AtmosphereDecay = Color3.fromRGB(238, 226, 198),
		Ambient = Color3.fromRGB(124, 120, 110),
		OutdoorAmbient = Color3.fromRGB(146, 140, 126),
		TintColor = Color3.fromRGB(255, 249, 236),
		Brightness = 2.4,
		SunRaysIntensity = 0.14,
	},
	Berangin = {
		Id = "Berangin",
		DisplayName = "Sejuk Berangin",
		Icon = "🍃",
		Description = "Angin semilir membawa kabut tipis dari perbukitan. Ideal untuk Stroberi & Jagung!",
		AutoWater = false,
		DiseaseMultiplier = 0.85,
		AtmosphereDensity = 0.36,
		AtmosphereOffset = 0.30,
		AtmosphereColor = Color3.fromRGB(208, 216, 222),
		AtmosphereDecay = Color3.fromRGB(198, 220, 215),
		Ambient = Color3.fromRGB(118, 117, 112),
		OutdoorAmbient = Color3.fromRGB(138, 136, 128),
		TintColor = Color3.fromRGB(255, 251, 243),
		Brightness = 2.0,
		SunRaysIntensity = 0.10,
	},
	Hujan = {
		Id = "Hujan",
		DisplayName = "Hujan Rintik",
		Icon = "🌧️",
		Description = "Hujan otomatis menyiram semua petak! Padi & Stroberi tumbuh cepat, tapi waspadai Jamur/Bakteri.",
		AutoWater = true,
		DiseaseMultiplier = 1.6,
		AtmosphereDensity = 0.45,
		AtmosphereOffset = 0.18,
		AtmosphereColor = Color3.fromRGB(182, 206, 214),
		AtmosphereDecay = Color3.fromRGB(154, 174, 188),
		Ambient = Color3.fromRGB(102, 106, 110),
		OutdoorAmbient = Color3.fromRGB(118, 122, 126),
		TintColor = Color3.fromRGB(232, 242, 250),
		Brightness = 1.45,
		SunRaysIntensity = 0.02,
	},
}

WeatherConfig.Sequence = { "Cerah", "Berangin", "Hujan" }

return WeatherConfig
