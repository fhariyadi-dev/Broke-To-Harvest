--!strict
-- ReplicatedStorage/Configs/AudioConfig.luau
-- Konfigurasi Audio BGM Ghibli, Ambience Kota, Hujan, dan SFX.
-- CARA ISI AUDIO: Buka Toolbox -> tab Audio di Roblox Studio -> klik kanan audio gratis
-- -> Copy Asset ID -> tempelkan sebagai "rbxassetid://ANGKA_ID" di bawah ini!
-- Selama masih kosong "", AudioController tetap berjalan aman tanpa error di Output.

local AudioConfig = {
	-- BGM Zona (crossfade halus otomatis saat berpindah Kota <-> Desa Harmoni!)
	CityBGM = "",            -- Contoh: "rbxassetid://123456789" (suasana kota / jazz santai)
	GhibliVillageBGM = "",   -- Contoh: "rbxassetid://123456789" (piano/akustik hangat ala Ghibli)
	FestivalEndingBGM = "",  -- Contoh: "rbxassetid://123456789" (musik perayaan hangat)

	-- Ambience Cuaca & Lingkungan
	RainAmbience = "",       -- Suara rintik hujan lembut

	-- SFX Interaksi Singkat
	ClickSFX = "",
	SuccessSFX = "",
	AlertSFX = "",
}

return AudioConfig
