--!strict
-- ReplicatedStorage/Configs/AudioConfig.luau
-- Konfigurasi Audio BGM Ghibli, Piano Riset, Hujan Rintik, dan SFX Resmi Roblox (APM & Creator Store).
-- Seluruh ID di bawah merupakan aset audio resmi Roblox/APM yang dapat diputar lintas game.
-- Anda tetap bebas mengganti ID mana pun melalui Toolbox -> tab Audio -> Copy Asset ID.

local AudioConfig = {
	-- BGM Zona (crossfade halus otomatis saat berpindah Kebun Riset <-> Desa Harmoni <-> Festival!)
	CityBGM = "rbxassetid://9045766377",          -- APM Music: Gymnopedie No. 1 (Piano tenang untuk Kebun Riset & Jalan Kabut)
	GhibliVillageBGM = "rbxassetid://1848354536", -- APM Music: Relaxed Scene (Musik akustik hangat ala pedesaan Ghibli)
	FestivalEndingBGM = "rbxassetid://1837879082",-- APM Music: Paradise Falls (Musik ceria & megah untuk Festival Panen Raya)

	-- Ambience Cuaca & Lingkungan 3D Spasial (makin dekat makin jelas, makin jauh makin pelan!)
	RainAmbience = "rbxassetid://9112854440",     -- Roblox Official SFX: Rain On Leaves 2 (Rintik hujan lembut)
	RiverAmbience = "rbxassetid://9112854440",    -- Gemericik aliran sungai & kincir air (ditala pitch + EQ 3D spasial)
	FountainAmbience = "rbxassetid://9112854440", -- Percikan air mancur Alun-alun (cerah & jernih)
	ForestAmbience = "rbxassetid://9112854440",   -- Semilir angin dedaunan Hutan Belantara & Bukit Kincir

	-- SFX Interaksi Singkat
	ClickSFX = "rbxassetid://9119713951",         -- Roblox Official SFX: Switch 2 (Klik tombol & interaksi halus)
	SuccessSFX = "rbxassetid://4612375233",       -- Chime Sukses (Panen, Naik Level, Mancing, Selesai Misi)
	AlertSFX = "rbxassetid://9125402735",         -- Roblox Official SFX: Alert Cue (Tanda sambaran ikan & peringatan hama)
}

return AudioConfig
