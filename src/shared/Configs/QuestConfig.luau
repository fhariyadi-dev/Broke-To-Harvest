--!strict
-- ReplicatedStorage/Configs/QuestConfig.luau
-- Alur misi alami mengikuti perjalanan cerita:
-- Kebun Riset -> Hutan & TANIRO -> Bersihkan Gubuk & Sarung Tangan -> Perjalanan ke Desa Harmoni -> Bertani -> Festival Panen.

local QuestConfig = {}

QuestConfig.Quests = {
	{
		Id = 1,
		Title = "Riset Lapangan Kampus",
		Description = "Periksa 3 titik riset di Kebun Fakultas (Meja Catatan, Tanah Uji, & Daun Layu).",
		Metric = "ResearchChecks",
		Target = 3,
		RewardMoney = 70,
	},
	{
		Id = 2,
		Title = "Menembus Kabut & Sapa TANIRO",
		Description = "Riset selesai! Susuri Jalan Pulang berkabut ke utara, lalu sapa TANIRO.",
		Metric = "MetTaniro",
		Target = 1,
		RewardMoney = 80,
	},
	{
		Id = 3,
		Title = "Bersihkan Gubuk Tua",
		Description = "Ikuti jalan hutan ke Gubuk Tua & sapu bersih 5 titik kotoran.",
		Metric = "HutCleaned",
		Target = 5,
		RewardMoney = 110,
	},
	{
		Id = 4,
		Title = "Ambil Sarung Tangan",
		Description = "Buka Peti Kayu di dalam gubuk & pakai sarung tangan pelindung.",
		Metric = "FoundGloves",
		Target = 1,
		RewardMoney = 90,
	},
	{
		Id = 5,
		Title = "Beli Bibit di Desa",
		Description = "Pergi ke Desa Harmoni & beli 2 bibit di Toko Bibit, di gang barat dekat alun-alun.",
		Metric = "SeedsBought",
		Target = 2,
		RewardMoney = 140,
	},
	{
		Id = 6,
		Title = "Tanam Benih Pertama",
		Description = "Cangkul tanah di Kebun Utama, tanam 2 bibit & siram!",
		Metric = "CropsPlanted",
		Target = 2,
		RewardMoney = 160,
	},
	{
		Id = 7,
		Title = "Panen & Jual di Pasar",
		Description = "Panen tanaman matang lalu jual 2 hasil di Pasar Desa.",
		Metric = "CropsSold",
		Target = 2,
		RewardMoney = 260,
	},
	{
		Id = 8,
		Title = "Obati Tanaman Sakit",
		Description = "Sembuhkan 1 tanaman sakit memakai obat yang tepat.",
		Metric = "DiseasesCured",
		Target = 1,
		RewardMoney = 350,
	},
	{
		Id = 9,
		Title = "Buka Kebun Baru",
		Description = "Kumpulkan koin & buka lahan Kebun Terbengkalai.",
		Metric = "AreasUnlocked",
		Target = 1,
		RewardMoney = 500,
	},
	{
		Id = 10,
		Title = "Festival Panen Raya",
		Description = "Buka Area Ekspansi & raih 6 panen untuk Festival Desa!",
		Metric = "EndingReady",
		Target = 1,
		RewardMoney = 1000,
		TriggersEnding = true,
	},
}

return QuestConfig
