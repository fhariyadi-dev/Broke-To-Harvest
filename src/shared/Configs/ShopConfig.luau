--!strict
-- ReplicatedStorage/Configs/ShopConfig.luau
-- Daftar item untuk Toko Bibit, Toko Peralatan, Toko Pestisida, Pasar Desa, dan Ekspansi Lahan.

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

	-- Upgrade Peralatan Permanen (Toko Peralatan) — sekali beli, berlaku selamanya
	CangkulBaja = {
		Id = "CangkulBaja",
		DisplayName = "Cangkul Baja (Upgrade)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 450,
		Upgrade = "Cangkul",
		Description = "Upgrade permanen: energi untuk mencangkul berkurang 50%.",
	},
	PenyiramOtomatis = {
		Id = "PenyiramOtomatis",
		DisplayName = "Penyiram Otomatis (Upgrade)",
		Category = "Alat",
		Shop = "TokoPeralatan",
		Price = 750,
		Upgrade = "Penyiram",
		Description = "Upgrade permanen: menyiram hanya memakai 40% energi.",
	},

	-- Makanan & Minuman Pemulih Energi (Pasar Desa / Warung Herbal)
	AirMineral = {
		Id = "AirMineral",
		DisplayName = "Air Mata Air Pegunungan",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 25,
		EnergyRestore = 30,
		Description = "Air jernih dari mata air lembah yang menenangkan tubuh dari lelah. Memulihkan +30 Energi.",
	},
	TehHangat = {
		Id = "TehHangat",
		DisplayName = "Teh Herbal Penenang",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 45,
		EnergyRestore = 55,
		Description = "Seduhan daun herbal hangat resep TANIRO untuk meredakan rasa letih. Memulihkan +55 Energi.",
	},
	NasiLiwet = {
		Id = "NasiLiwet",
		DisplayName = "Bekal Sup & Nasi Desa",
		Category = "Konsumsi",
		Shop = "PasarDesa",
		Price = 80,
		EnergyRestore = 100,
		Description = "Hidangan hangat bergizi buatan warga lembah. Memulihkan 100% Energi!",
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

return ShopConfig
