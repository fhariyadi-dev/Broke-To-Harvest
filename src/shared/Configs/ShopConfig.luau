--!strict
-- ReplicatedStorage/Configs/ShopConfig.luau
-- Daftar item untuk Toko Bibit, Toko Peralatan, Toko Pestisida, Pasar Desa, dan Ekspansi Lahan.

local CropConfig = require(script.Parent:WaitForChild("CropConfig"))

local ShopConfig = {}

ShopConfig.Items = {
	-- Pupuk & Perawatan (Toko Peralatan)
	PupukOrganik = {
		Id = "PupukOrganik",
		DisplayName = "Pupuk Kompos Organik",
		Category = "Pupuk",
		Shop = "TokoPeralatan",
		Price = 45,
		Description = "Mempercepat pertumbuhan tanaman +35% dan menyehatkan tanah. Prosedur: berikan setelah menanam bibit.",
	},

	-- Obat Hama, Bakteri & Penyakit (Toko Pestisida)
	PestisidaNabati = {
		Id = "PestisidaNabati",
		DisplayName = "Pestisida Nabati",
		Category = "Obat",
		Shop = "TokoPestisida",
		Price = 55,
		Description = "Mengatasi Hama Ulat Buah secara ramah lingkungan.",
	},
	Bakterisida = {
		Id = "Bakterisida",
		DisplayName = "Bakterisida Hayati",
		Category = "Obat",
		Shop = "TokoPestisida",
		Price = 65,
		Description = "Menyembuhkan penyakit Layu Bakteri pada akar & batang tanaman.",
	},
	Fungisida = {
		Id = "Fungisida",
		DisplayName = "Fungisida Organik",
		Category = "Obat",
		Shop = "TokoPestisida",
		Price = 60,
		Description = "Membasmi Bercak Jamur Daun terutama saat musim hujan.",
	},

	-- Upgrade Peralatan Permanen Bertingkat (Lv.2 -> Lv.3) di Toko Peralatan
	CangkulBaja = {
		Id = "CangkulBaja",
		DisplayName = "Cangkul Baja (Lv. 2)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 350,
		Upgrade = "Cangkul",
		Tier = 2,
		RequiresTier = 1,
		Description = "Upgrade Lv.2: energi mencangkul hemat 50% & tanaman di petak tumbuh +20% lebih cepat!",
	},
	CangkulEmas = {
		Id = "CangkulEmas",
		DisplayName = "Cangkul Emas Agronomi (Lv. 3)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 900,
		Upgrade = "Cangkul",
		Tier = 3,
		RequiresTier = 2,
		Description = "Upgrade Lv.3: energi mencangkul hemat 70% & tanaman tumbuh +40% lebih cepat!",
	},
	PenyiramTembaga = {
		Id = "PenyiramTembaga",
		DisplayName = "Penyiram Tembaga (Lv. 2)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 450,
		Upgrade = "Penyiram",
		Tier = 2,
		RequiresTier = 1,
		Description = "Upgrade Lv.2: energi menyiram hemat 50% & otomatis ikut menyiram 1 petak tetangga!",
	},
	PenyiramEmas = {
		Id = "PenyiramEmas",
		DisplayName = "Penyiram Emas Embun (Lv. 3)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 1050,
		Upgrade = "Penyiram",
		Tier = 3,
		RequiresTier = 2,
		Description = "Upgrade Lv.3: energi menyiram hemat 70% & otomatis menyiram hingga 3 petak sekaligus!",
	},
	JoranKarbon = {
		Id = "JoranKarbon",
		DisplayName = "Joran Karbon Sungai (Lv. 2)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 240,
		Upgrade = "Joran",
		Tier = 2,
		RequiresTier = 1,
		Description = "Upgrade Joran Lv.2: tarikan pancing +18% lebih kuat, ikan lebih jarang lepas, & peluang Ikan Langka/SECRET meningkat 1.6x!",
	},
	JoranEmas = {
		Id = "JoranEmas",
		DisplayName = "Joran Emas Harmoni (Lv. 3)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 560,
		Upgrade = "Joran",
		Tier = 3,
		RequiresTier = 2,
		Description = "Upgrade Joran Lv.3: joran emas berkilau, tarikan +35% super mantap, & peluang IKAN SECRET meningkat 2.5x lipat!",
	},

	-- Makanan & Minuman Pemulih Energi (Pasar Desa / Warung Herbal)
	AirMineral = {
		Id = "AirMineral",
		DisplayName = "Air Mata Air Pegunungan",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 25,
		EnergyRestore = 30,
		ThirstRestore = 50,
		Description = "Air jernih dari mata air lembah. Pelepas haus terbaik di tengah kerja ladang.",
	},
	TehHangat = {
		Id = "TehHangat",
		DisplayName = "Teh Herbal Penenang",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 45,
		EnergyRestore = 55,
		ThirstRestore = 35,
		HealthRestore = 10,
		Description = "Seduhan daun herbal hangat resep TANIRO untuk meredakan rasa letih.",
	},
	NasiLiwet = {
		Id = "NasiLiwet",
		DisplayName = "Bekal Sup & Nasi Desa",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 80,
		EnergyRestore = 100,
		HungerRestore = 80,
		ThirstRestore = 10,
		HealthRestore = 20,
		Description = "Hidangan hangat bergizi buatan warga lembah. Paling mengenyangkan.",
	},
	SingkongRebus = {
		Id = "SingkongRebus",
		DisplayName = "Singkong Rebus",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 30,
		EnergyRestore = 15,
		HungerRestore = 40,
		Description = "Singkong kebun warga, direbus dengan sedikit garam. Murah dan mengganjal perut.",
	},
	EsKelapa = {
		Id = "EsKelapa",
		DisplayName = "Es Kelapa Muda",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 40,
		EnergyRestore = 20,
		ThirstRestore = 70,
		Description = "Kelapa muda segar langsung dari batoknya. Mengembalikan cairan tubuh yang hilang.",
	},

	-- Pakan & hasil ternak. SellPrice = harga jual di Pasar Desa.
	Dedak = {
		Id = "Dedak",
		DisplayName = "Dedak Pakan Ayam",
		Category = "Pakan",
		Shop = "TokoPeralatan",
		Price = 12,
		Description = "Kulit ari padi sisa penggilingan. Pakan ayam agar rajin bertelur.",
	},
	RumputGajah = {
		Id = "RumputGajah",
		DisplayName = "Rumput Gajah",
		Category = "Pakan",
		Shop = "Alam",
		Price = 0,
		Description = "Dipotong dari rumpun di timur kandang ayam. Pakan sapi, kambing, dan domba.",
	},
	Telur = {
		Id = "Telur",
		DisplayName = "Telur Ayam Kampung",
		Category = "Bahan",
		Shop = "Alam",
		Price = 0,
		SellPrice = 14,
		Description = "Telur segar dari kandang ayam. Bahan masakan, bisa juga dijual di Pasar Desa.",
	},
	Susu = {
		Id = "Susu",
		DisplayName = "Susu Segar",
		Category = "Bahan",
		Shop = "Alam",
		Price = 0,
		SellPrice = 24,
		Description = "Hasil perahan sapi dan kambing. Bahan minuman, bisa juga dijual di Pasar Desa.",
	},

	-- Masakan sendiri (resepnya di CookConfig). Tidak dijual di toko.
	JagungBakar = {
		Id = "JagungBakar",
		DisplayName = "Jagung Bakar",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 40,
		EnergyRestore = 25,
		Description = "Jagung manis dibakar di atas arang. Hangat dan mengenyangkan.",
	},
	TumisKubis = {
		Id = "TumisKubis",
		DisplayName = "Tumis Kubis Pedas",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 45,
		EnergyRestore = 20,
		HealthRestore = 15,
		Description = "Kubis renyah ditumis cepat dengan cabai rawit.",
	},
	NasiTelur = {
		Id = "NasiTelur",
		DisplayName = "Nasi Telur Ceplok",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 75,
		EnergyRestore = 60,
		Description = "Nasi hangat dari padi sendiri dengan telur kampung. Bekal andalan petani.",
	},
	SupTomat = {
		Id = "SupTomat",
		DisplayName = "Sup Tomat Kubis",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 50,
		ThirstRestore = 30,
		HealthRestore = 30,
		Description = "Kuah segar yang memulihkan badan setelah kehujanan.",
	},
	IkanBakar = {
		Id = "IkanBakar",
		DisplayName = "Ikan Bakar Sambal",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 85,
		EnergyRestore = 45,
		HealthRestore = 10,
		Description = "Ikan sungai dibakar dengan olesan cabai. Paling mengenyangkan.",
	},
	SusuStroberi = {
		Id = "SusuStroberi",
		DisplayName = "Susu Stroberi",
		Category = "Konsumsi",
		Shop = "Dapur",
		Price = 0,
		HungerRestore = 20,
		ThirstRestore = 70,
		HealthRestore = 15,
		Description = "Susu hangat dicampur stroberi dari ladang.",
	},
}

-- Harga dan deskripsi pembukaan/perbesaran lahan
ShopConfig.Expansions = {
	KebunTerbengkalai = {
		Id = "KebunTerbengkalai",
		DisplayName = "Kebun Terbengkalai (Upgrade)",
		Price = 600,
		PlotCount = 12,
		Description = "Bersihkan semak liar dan bangkitkan kembali kebun tua di dekat gubukmu (+12 petak tanam subur).",
	},
	AreaEkspansi = {
		Id = "AreaEkspansi",
		DisplayName = "Area Ekspansi Masa Depan",
		Price = 1500,
		PlotCount = 16,
		Description = "Perluas lahan pertanianmu menjadi ladang legendaris desa (+16 petak tanam berkah).",
	},
}

-- Daftar Pesanan Harian Warga Desa (Daily Orders — bonus koin & pupuk organik!)
-- RewardMoney TIDAK ditulis manual: dihitung di bawah dari harga jual tanaman di CropConfig,
-- supaya pesanan selalu lebih untung daripada menjual barang yang sama di Pasar Desa.
local DAILY_ORDER_BONUS = 1.25 -- 1.25 = 25% di atas harga pasar biasa

local dailyOrderTemplates: { any } = {
	{
		Id = "Order_WarungSari",
		Requester = "Bu Sari (Toko Bibit)",
		Title = "Pesanan Sambal & Sayur Segar",
		Note = "Warga memesan tomat dan cabai sehat bebas hama untuk dapur desa hari ini.",
		Requirements = { Tomat = 2, Cabai = 1 },
		BonusPupuk = 1,
	},
	{
		Id = "Order_KadesDarmo",
		Requester = "Pak Kades Darmo",
		Title = "Jamuan Musyawarah Balai Desa",
		Note = "Balai desa membutuhkan jagung manis dan kubis renyah dari kebun terbaikmu.",
		Requirements = { Jagung = 2, Kubis = 1 },
		BonusPupuk = 1,
	},
	{
		Id = "Order_LumbungBima",
		Requester = "Pak Bima (Lumbung Desa)",
		Title = "Pasokan Beras Lumbung Pangan",
		Note = "Cadangan gabah desa perlu ditambah dari hasil panen padi berkualitas.",
		Requirements = { Padi = 2, Tomat = 1 },
		BonusPupuk = 2,
	},
	{
		Id = "Order_BuRina",
		Requester = "Bu Rina (Warung Herbal)",
		Title = "Manisan Stroberi & Tomat Segar",
		Note = "Minuman buah segar desa sedang laris manis! Butuh stroberi dan tomat matang.",
		Requirements = { Stroberi = 2, Tomat = 1 },
		BonusPupuk = 2,
	},
	{
		Id = "Order_PasarPagi",
		Requester = "Pedagang Pasar Pagi",
		Title = "Keranjang Sayur Pasar Harian",
		Note = "Pasar pagi mencari cabai rawit dan kubis segar hasil budidaya organik.",
		Requirements = { Cabai = 2, Kubis = 2 },
		BonusPupuk = 1,
	},
	{
		Id = "Order_BekalPetani",
		Requester = "Kelompok Tani Lembah",
		Title = "Bekal Panen Gotong Royong",
		Note = "Para petani sedang gotong royong irigasi — butuh pasokan padi dan jagung segar.",
		Requirements = { Padi = 2, Jagung = 2 },
		BonusPupuk = 2,
	},
}

for _, order in ipairs(dailyOrderTemplates) do
	local marketValue = 0
	for cropId, qty in pairs(order.Requirements) do
		local crop = (CropConfig.Crops :: any)[cropId]
		if crop then
			marketValue += crop.SellPrice * qty
		else
			warn("[ShopConfig] Pesanan " .. order.Id .. " meminta tanaman yang tidak ada: " .. tostring(cropId))
		end
	end
	order.RewardMoney = math.ceil(marketValue * DAILY_ORDER_BONUS / 10) * 10 -- dibulatkan ke 10 G
end

ShopConfig.DailyOrderTemplates = dailyOrderTemplates

return ShopConfig
