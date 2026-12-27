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

-- Pagi 5.8-11, Siang 11-16, Senja 16-18.4, Malam sesudahnya
function WeatherConfig.PhaseAt(clock: number): string
	if clock >= 18.4 or clock < 5.8 then
		return "Malam"
	elseif clock >= 16 then
		return "Senja"
	elseif clock >= 11 then
		return "Siang"
	end
	return "Pagi"
end

-- Warna & terang langit untuk satu cuaca pada satu waktu. Dipakai SkyController di layar pemain.
export type Sky = {
	Ambient: Color3, OutdoorAmbient: Color3, Brightness: number, Tint: Color3, SunRays: number,
	Density: number, Offset: number, Color: Color3, Decay: Color3, Fog: Color3,
}
function WeatherConfig.SkyFor(weatherId: string, phase: string): Sky
	local cfg = (WeatherConfig.Weathers :: any)[weatherId] or WeatherConfig.Weathers.Cerah
	local sky: Sky = {
		Ambient = cfg.Ambient, OutdoorAmbient = cfg.OutdoorAmbient, Brightness = cfg.Brightness, Tint = cfg.TintColor, SunRays = cfg.SunRaysIntensity,
		Density = cfg.AtmosphereDensity, Offset = cfg.AtmosphereOffset, Color = cfg.AtmosphereColor, Decay = cfg.AtmosphereDecay,
		-- Kabut asli berwarna abu netral mengikuti cahaya sekitar, bukan biru atau putih menyala
		Fog = Color3.fromRGB(202, 207, 206),
	}
	if phase == "Senja" then
		sky.Ambient = Color3.fromRGB(162, 134, 118)
		sky.OutdoorAmbient = Color3.fromRGB(184, 136, 108)
		sky.Brightness = math.max(1.5, cfg.Brightness * 0.72)
		sky.Tint = Color3.fromRGB(255, 224, 192)
		sky.SunRays = math.max(cfg.SunRaysIntensity, 0.16)
		sky.Color = Color3.fromRGB(246, 186, 146)
		sky.Fog = Color3.fromRGB(206, 194, 180)
		if weatherId == "Hujan" then
			-- Senja saat hujan: mendung kelabu hangat, tanpa sorot matahari
			sky.Ambient = Color3.fromRGB(116, 108, 104)
			sky.OutdoorAmbient = Color3.fromRGB(132, 118, 110)
			sky.Tint = Color3.fromRGB(246, 234, 222)
			sky.SunRays = 0.02
			sky.Color = Color3.fromRGB(196, 184, 176)
		end
	elseif phase == "Malam" then
		sky.Ambient = Color3.fromRGB(78, 92, 128)
		sky.OutdoorAmbient = Color3.fromRGB(64, 78, 116)
		sky.Brightness = 1.05
		sky.Tint = Color3.fromRGB(196, 214, 248)
		sky.SunRays = 0.02
		sky.Color = Color3.fromRGB(72, 92, 138)
		sky.Decay = Color3.fromRGB(48, 62, 98)
		sky.Fog = Color3.fromRGB(84, 94, 110)
	end
	return sky
end

WeatherConfig.Sequence = { "Cerah", "Berangin", "Hujan" }

return WeatherConfig
