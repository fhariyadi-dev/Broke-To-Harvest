--!strict
-- ReplicatedStorage/Configs/QuestConfig.luau
-- Alur misi alami mengikuti perjalanan cerita:
-- Kebun Riset -> Hutan & TANIRO -> Bersihkan Gubuk & Sarung Tangan -> Perjalanan ke Desa Harmoni -> Bertani -> Festival Panen.

local QuestConfig = {}

QuestConfig.Quests = {
	{
		Id = 1,
		Title = "Menyusuri Kabut & Sapa TANIRO",
		Description = "Susuri jalan pulang berkabut di utara Kebun Riset hingga tiba di tepi hutan belantara, lalu sapa TANIRO.",
		Metric = "MetTaniro",
		Target = 1,
		RewardMoney = 80,
	},
	{
		Id = 2,
		Title = "Bersihkan Gubuk Tua yang Kotor",
		Description = "Telusuri jalan setapak menembus hutan belantara menuju Gubuk Tua, lalu sapu bersih 5 titik lumut, sarang laba-laba, & kotoran.",
		Metric = "HutCleaned",
		Target = 5,
		RewardMoney = 110,
	},
	{
		Id = 3,
		Title = "Sarung Tangan di Peti Kayu",
		Description = "Setelah gubuk bersih dan hangat kembali, buka Peti Kayu Tua di sudut dalam gubuk untuk memakai sarung tangan pelindung.",
		Metric = "FoundGloves",
		Target = 1,
		RewardMoney = 90,
	},
	{
		Id = 4,
		Title = "Perjalanan ke Desa Harmoni",
		Description = "Susuri jalan panjang hutan ke utara menuju Desa Harmoni, kunjungi Toko Bibit di Alun-alun, dan beli minimal 2 kantong bibit.",
		Metric = "SeedsBought",
		Target = 2,
		RewardMoney = 140,
	},
	{
		Id = 5,
		Title = "Tanam Benih Pertamamu",
		Description = "Dengan sarung tangan pelindungmu, olah petak di Kebun Utama, tanam 2 bibit, lalu siram agar tumbuh subur.",
		Metric = "CropsPlanted",
		Target = 2,
		RewardMoney = 160,
	},
	{
		Id = 6,
		Title = "Panen & Niaga di Pasar Desa",
		Description = "Panen hasil kebunmu yang matang lalu jual minimal 2 hasil panen di Pasar Desa untuk mengumpulkan Koin Emas.",
		Metric = "CropsSold",
		Target = 2,
		RewardMoney = 260,
	},
	{
		Id = 7,
		Title = "Menangani Hama & Penyakit",
		Description = "Sembuhkan 1 tanaman yang terserang hama, bakteri, atau jamur memakai obat yang tepat dari Toko Pestisida.",
		Metric = "DiseasesCured",
		Target = 1,
		RewardMoney = 350,
	},
	{
		Id = 8,
		Title = "Bangkitkan Kebun Terbengkalai",
		Description = "Kumpulkan Koin Emas dan buka lahan Kebun Terbengkalai agar hasil panenmu berlipat ganda.",
		Metric = "AreasUnlocked",
		Target = 1,
		RewardMoney = 500,
	},
	{
		Id = 9,
		Title = "Pewaris Ladang Harmoni",
		Description = "Buka Area Ekspansi dan raih total 6 kali panen untuk meredam kutukan dan merayakan Festival Panen bersama warga desa.",
		Metric = "EndingReady",
		Target = 1,
		RewardMoney = 1000,
		TriggersEnding = true,
	},
}

return QuestConfig
