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
	RiverAmbience = "rbxassetid://9119647236",    -- ProSoundEffects: Stream Small River 1 (aliran sungai di dermaga)
	WaterwheelAmbience = "rbxassetid://9119647238", -- ProSoundEffects: Stream Small River 2 (air di kincir)
	FountainAmbience = "rbxassetid://9120557315", -- ProSoundEffects: Water Fountain 2 (percikan air mancur)
	ForestAmbience = "rbxassetid://9116971178",   -- ProSoundEffects: Morning Forest Birds 3 (kicau burung hutan)
	LeavesAmbience = "rbxassetid://9116258071",   -- ProSoundEffects: Leaves Rustle Wind Blowing Through Trees 1 (daun berdesir)

	-- Suasana malam (menyala pelan saat senja, penuh saat malam)
	CricketAmbience = "rbxassetid://9112764891",  -- ProSoundEffects: Crickets Night 3 (jangkrik malam)
	FrogAmbience = "rbxassetid://9112762877",     -- ProSoundEffects: Crickets And Frogs 3 (kodok & jangkrik di tepi air)

	-- SFX Interaksi Singkat
	ClickSFX = "rbxassetid://9119713951",         -- Roblox Official SFX: Switch 2 (Klik tombol & interaksi halus)
	SuccessSFX = "rbxassetid://4612375233",       -- Chime Sukses (Panen, Naik Level, Mancing, Selesai Misi)
	BicycleBellSFX = "rbxassetid://9125390319",   -- ProSoundEffects: Bicycle Bell Ringing Single Double (bel sepeda)
	AlertSFX = "rbxassetid://9125402735",         -- Roblox Official SFX: Alert Cue (Tanda sambaran ikan & peringatan hama)
}

return AudioConfig
