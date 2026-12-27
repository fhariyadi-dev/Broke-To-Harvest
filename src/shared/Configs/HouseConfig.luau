--!strict
-- ReplicatedStorage/Configs/HouseConfig.luau
-- RUMAH YANG BISA DIMASUKI: empat rumah di sekitar alun-alun, masing-masing dengan isi dan kegiatan sendiri.
-- Kunci "Inside" pada VillageLayout.Houses menunjuk ke sini. Letak benda dihitung dari tengah rumah (pintu = -Z).

export type House = {
	Name: string, Sign: string, Model: string, Prompt: string, Hold: number, PromptAt: Vector3,
	Solids: { { number } }, Metric: string?, Money: number, XP: number, Lessons: { { string } },
}

local HouseConfig = {}

HouseConfig.Houses = {
	Dapur = {
		Name = "Dapur Warga", Sign = "DAPUR WARGA", Model = "IsiDapur", Prompt = "Masak", Hold = 0, PromptAt = Vector3.new(-4.2, 3.6, 4.6),
		-- x, y, z, lebar, tinggi, dalam
		Solids = { { -4.2, 2.3, 5.9, 5.6, 2.4, 2.2 }, { 3.6, 2.7, 6.4, 6.4, 3.2, 1.4 }, { 4.6, 2.2, 0.4, 3.6, 2.2, 5.4 }, { -7.4, 2.2, 0.6, 1.4, 2.2, 3.6 } },
		Metric = nil, Money = 0, XP = 0, Lessons = {},
	},
	Anyam = {
		Name = "Rumah Anyam", Sign = "RUMAH ANYAM", Model = "IsiAnyam", Prompt = "Menganyam", Hold = 2.6, PromptAt = Vector3.new(0, 3.0, 2.2),
		Solids = { { -5.2, 2.6, 4.6, 3.0, 3.6, 2.8 }, { 5.6, 2.0, 4.6, 2.4, 2.4, 3.6 }, { 5.8, 1.5, -1.0, 1.8, 1.4, 3.0 } },
		Metric = "WovenMats", Money = 45, XP = 25,
		Lessons = {
			{ "Anyaman Kepar", "Bilah bambu dianyam dua-dua, bergeser satu tiap baris. Pola miringnya membuat anyaman lentur dan kuat." },
			{ "Kenapa Bambu?", "Bambu siap dipanen dalam 3 sampai 5 tahun dan tumbuh lagi dari akarnya. Itu jauh lebih cepat daripada kayu." },
			{ "Bambu Diawetkan", "Bambu direndam di air mengalir beberapa minggu supaya zat gulanya hilang. Hasilnya tidak mudah dimakan bubuk." },
			{ "Besek Pengganti Plastik", "Besek bambu bisa dipakai membungkus panen. Setelah rusak, ia terurai menjadi tanah." },
		},
	},
	Baca = {
		Name = "Rumah Baca", Sign = "RUMAH BACA", Model = "IsiBaca", Prompt = "Baca buku", Hold = 1.6, PromptAt = Vector3.new(0, 3.4, 5.4),
		Solids = { { 0, 4.0, 6.6, 13.6, 5.8, 1.0 }, { -4.6, 2.0, 0.6, 3.2, 1.8, 5.0 }, { 5.0, 1.7, 0.4, 3.6, 1.2, 3.6 } },
		Metric = "BooksRead", Money = 0, XP = 35,
		Lessons = {
			{ "Unsur Hara Tanah", "Nitrogen untuk daun, fosfor untuk akar dan bunga, kalium untuk buah dan daya tahan. Itulah arti NPK." },
			{ "Rotasi Tanaman", "Menanam jenis berbeda secara bergiliran memutus hidup hama dan menjaga unsur hara tidak habis di satu tempat." },
			{ "Musuh Alami", "Kepik memakan kutu daun, laba-laba memakan wereng. Semprotan berlebihan ikut membunuh para penolong ini." },
			{ "pH Tanah", "Kebanyakan sayuran suka tanah dengan pH 6 sampai 7. Tanah terlalu asam bisa ditaburi kapur dolomit." },
			{ "Mulsa", "Menutup tanah dengan jerami menahan air, menekan gulma, dan menjaga suhu akar tetap sejuk." },
		},
	},
	Benih = {
		Name = "Rumah Benih", Sign = "RUMAH BENIH", Model = "IsiBenih", Prompt = "Pilih benih bagus", Hold = 2.0, PromptAt = Vector3.new(0, 3.2, 2.6),
		Solids = { { 0, 2.1, 1.0, 5.6, 2.0, 2.6 }, { 0, 3.9, 6.6, 14.0, 5.6, 1.0 }, { -7.0, 1.9, 1.6, 1.8, 1.8, 4.6 }, { 7.0, 1.9, 1.6, 1.8, 1.8, 4.6 } },
		Metric = "SeedsSorted", Money = 0, XP = 25,
		Lessons = {
			{ "Uji Rendam", "Rendam benih di air garam. Yang tenggelam berisi penuh dan bagus ditanam, yang mengapung biasanya kopong." },
			{ "Simpan yang Kering", "Benih disimpan di wadah tertutup dan kering. Benih lembap mudah berjamur dan mati sebelum ditanam." },
			{ "Pilih Induk Terbaik", "Benih diambil dari tanaman yang sehat dan berbuah lebat, karena sifat induk menurun ke anaknya." },
			{ "Daya Kecambah", "Semai 10 benih di kapas basah. Kalau 8 atau lebih tumbuh, benihnya layak dipakai di ladang." },
		},
	},
} :: { [string]: House }

return HouseConfig
