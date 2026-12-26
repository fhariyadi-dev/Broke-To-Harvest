--!strict
-- ReplicatedStorage/Configs/AchievementConfig.luau
-- Daftar Lencana Pencapaian (Achievements) Desa Harmoni — Broke To Harvest.
-- Opsional: jika Anda membuat Roblox Badges di Creator Hub, cukup isi RobloxBadgeId > 0!

export type AchievementEntry = {
	Id: string,
	Icon: string,
	Title: string,
	Description: string,
	Target: number,
	Metric: string, -- "CropsPlanted" | "CropsHarvested" | "DiseasesCured" | "FishCaught" | "AnimalsPetted" | "Level" | "Money" | "AreasUnlocked"
	RewardMoney: number,
	RewardXP: number,
	RobloxBadgeId: number,
}

local AchievementConfig: { AchievementEntry } = {
	{
		Id = "FirstPlant",
		Icon = "🌱",
		Title = "Benih Harapan",
		Description = "Tanam bibit pertamamu di lahan subur Desa Harmoni.",
		Target = 1,
		Metric = "CropsPlanted",
		RewardMoney = 40,
		RewardXP = 25,
		RobloxBadgeId = 0,
	},
	{
		Id = "FirstHarvest",
		Icon = "🧺",
		Title = "Panen Perdana",
		Description = "Berhasil memanen hasil kebun pertamamu.",
		Target = 1,
		Metric = "CropsHarvested",
		RewardMoney = 60,
		RewardXP = 30,
		RobloxBadgeId = 0,
	},
	{
		Id = "PlantDoctor",
		Icon = "🩺",
		Title = "Dokter Tanaman",
		Description = "Diagnosa & sembuhkan tanaman yang terserang hama atau penyakit.",
		Target = 1,
		Metric = "DiseasesCured",
		RewardMoney = 80,
		RewardXP = 40,
		RobloxBadgeId = 0,
	},
	{
		Id = "MasterAngler",
		Icon = "🎣",
		Title = "Pemancing Sungai",
		Description = "Tangkap 3 ekor ikan segar di Dermaga Sungai Desa.",
		Target = 3,
		Metric = "FishCaught",
		RewardMoney = 90,
		RewardXP = 45,
		RobloxBadgeId = 0,
	},
	{
		Id = "AnimalFriend",
		Icon = "🐄",
		Title = "Sahabat Ternak",
		Description = "Sapa & beri pakan hewan di Kandang Ternak sebanyak 3 kali.",
		Target = 3,
		Metric = "AnimalsPetted",
		RewardMoney = 75,
		RewardXP = 35,
		RobloxBadgeId = 0,
	},
	{
		Id = "AgronomLv5",
		Icon = "⭐",
		Title = "Agronom Muda Lv.5",
		Description = "Capai Level 5 untuk membuka Papan Pesanan Harian Warga.",
		Target = 5,
		Metric = "Level",
		RewardMoney = 120,
		RewardXP = 50,
		RobloxBadgeId = 0,
	},
	{
		Id = "RichFarmer",
		Icon = "💰",
		Title = "Petani Sejahtera",
		Description = "Kumpulkan saldo minimal 1.000 Koin dari hasil bertani & usaha desa.",
		Target = 1000,
		Metric = "Money",
		RewardMoney = 150,
		RewardXP = 60,
		RobloxBadgeId = 0,
	},
	{
		Id = "VillageSavior",
		Icon = "🏆",
		Title = "Penjaga Desa Harmoni",
		Description = "Buka seluruh lahan ekspansi desa (2 area ekspansi).",
		Target = 2,
		Metric = "AreasUnlocked",
		RewardMoney = 250,
		RewardXP = 100,
		RobloxBadgeId = 0,
	},
}

return AchievementConfig
