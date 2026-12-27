--!strict
-- ReplicatedStorage/Configs/StoryConfig.luau
-- CERITA WARGA: kisah pendek 2-3 langkah dari warga desa. Setelah semua langkah beres, kembali ke warganya.
-- Langkah "Titik"  = datangi beberapa tempat dan kerjakan sesuatu di sana.
-- Langkah "Hitung" = kerjakan kegiatan (memasak, memberi pakan, dst.) sejumlah kali sejak langkah itu dimulai.

export type Spot = { At: Vector3, Model: string, Yaw: number? }
export type Step = { Kind: string, Text: string, Target: Vector3, Spots: { Spot }?, Prompt: string?, Hold: number?, Metric: string?, Amount: number?, Lesson: string? }
export type Story = {
	Id: string, Villager: string, Title: string, Picture: string, Offer: string, Accept: string, Waiting: string, Thanks: string,
	Money: number, XP: number, Gift: { Bucket: string, Id: string, Qty: number }?, Steps: { Step },
}

local StoryConfig = {}

StoryConfig.Stories = {
	{
		Id = "Kincir", Villager = "Pak Wahyu", Title = "Air untuk Ladang", Picture = "Kincir",
		Offer = "Dulu air kincir ini sampai ke Kebun Utama lewat saluran batu. Sekarang mampet dan bocor. Mau bantu Bapak memperbaikinya?",
		Accept = "Bagus! Ikuti saluran batu dari bak kincir ke arah ladang. Ada tiga tempat yang rusak: sampah, papan bocor, dan pintu air.",
		Waiting = "Saluran batunya memanjang dari bak kincir sampai pagar Kebun Utama. Periksa tiga titik rusaknya, ya.",
		Thanks = "Airnya mengalir lagi! Mulai sekarang Kebun Utama tersiram sendiri. Inilah irigasi: air dibagi rata tanpa perlu diangkut, dan tidak terbuang di jalan.",
		Money = 150, XP = 80,
		Steps = {
			{
				Kind = "Titik", Text = "Perbaiki saluran air kincir", Target = Vector3.new(-112, 3, 55), Prompt = "Perbaiki", Hold = 1.6,
				Spots = { { At = Vector3.new(-128, 0, 55), Model = "SampahSaluran" }, { At = Vector3.new(-106, 0, 55), Model = "PapanBocor" }, { At = Vector3.new(-84.2, 0, 55), Model = "PintuAirRusak" } },
				Lesson = "Saluran yang bersih dan rapat membuat air sampai ke ujung ladang. Karena itu petani rutin kerja bakti membersihkan irigasi.",
			},
		},
	},
	{
		Id = "Kandang", Villager = "Mang Ujang", Title = "Kandang yang Sehat", Picture = "RumputGajah",
		Offer = "Punggung Mamang lagi pegal, padahal ternak belum makan. Bisa bantu urus kandang hari ini?",
		Accept = "Nuhun! Potong dulu rumput gajah di timur kandang ayam, lalu beri makan ternaknya. Dedak untuk ayam ada di Toko Peralatan.",
		Waiting = "Rumput gajahnya di timur kandang ayam. Kotorannya jangan dibuang, angkut ke kotak kompos.",
		Thanks = "Kandang bersih, ternak kenyang, ladang dapat pupuk. Itu namanya pertanian terpadu: sisa yang satu jadi makanan yang lain.",
		Money = 110, XP = 70, Gift = { Bucket = "Items", Id = "Dedak", Qty = 3 },
		Steps = {
			{ Kind = "Hitung", Text = "Beri makan 2 kandang", Target = Vector3.new(-83, 3, 118), Metric = "PensFed", Amount = 2, Lesson = "Pakan segar dan air bersih setiap hari adalah kunci ternak sehat." },
			{ Kind = "Hitung", Text = "Angkut 2 tumpuk kotoran ternak", Target = Vector3.new(-90, 3, 120), Metric = "DungCleaned", Amount = 2, Lesson = "Kandang kotor mengundang lalat dan penyakit. Kotorannya jadi berguna setelah dikomposkan." },
			{ Kind = "Hitung", Text = "Ambil 1 pupuk dari kotak kompos", Target = Vector3.new(-73.6, 3, 104.6), Metric = "CompostCollected", Amount = 1, Lesson = "Kompos matang tidak berbau dan berwarna cokelat gelap. Yang masih panas belum siap dipakai." },
		},
	},
	{
		Id = "Dapur", Villager = "Bu Endang", Title = "Dapur Posyandu", Picture = "NasiTelur",
		Offer = "Besok ada Posyandu. Ibu butuh contoh masakan bergizi dari hasil desa sendiri. Mau belajar masak bareng?",
		Accept = "Kumpulkan telur dulu di kandang ayam, lalu masak di Dapur Warga, rumah di sebelah barat alun-alun.",
		Waiting = "Dapur Warga ada di sebelah barat alun-alun, pintunya selalu terbuka. Telurnya dari kandang ayam Mang Ujang.",
		Thanks = "Lengkap: ada karbohidrat, protein, dan sayur. Itu yang disebut gizi seimbang, dan semuanya dari desa kita sendiri.",
		Money = 130, XP = 75, Gift = { Bucket = "Items", Id = "Telur", Qty = 2 },
		Steps = {
			{ Kind = "Hitung", Text = "Kumpulkan telur dari kandang ayam", Target = Vector3.new(-68, 3, 110), Metric = "EggsCollected", Amount = 3, Lesson = "Telur segar tenggelam kalau dimasukkan ke air. Yang mengapung sudah lama disimpan." },
			{ Kind = "Hitung", Text = "Masak 2 hidangan di Dapur Warga", Target = Vector3.new(-63, 4, -2), Metric = "DishesCooked", Amount = 2, Lesson = "Cuci bahan sebelum dipotong, bukan sesudahnya, supaya vitaminnya tidak ikut larut." },
		},
	},
	{
		Id = "Buku", Villager = "Raka", Title = "Catatan yang Terbang", Picture = "Jurnal",
		Offer = "Kak, tolong! Catatan IPA-ku tertiup angin, tiga lembar. Besok harus dikumpulkan ke Bu Rini.",
		Accept = "Tadi satu terbang ke alun-alun, satu ke arah sumur dekat kincir, satu lagi ke pos ronda. Makasih ya, Kak!",
		Waiting = "Lembarnya tiga, Kak: alun-alun, sumur dekat kincir, dan pos ronda. Habis itu baca ulang di Rumah Baca, ya.",
		Thanks = "Lengkap! Isinya tentang siklus air: air menguap, jadi awan, turun jadi hujan, lalu kembali ke sungai. Makanya hutan di atas desa harus dijaga.",
		Money = 90, XP = 60, Gift = { Bucket = "Seeds", Id = "Stroberi", Qty = 1 },
		Steps = {
			{
				Kind = "Titik", Text = "Cari 3 lembar catatan Raka", Target = Vector3.new(-20, 3, -30), Prompt = "Ambil catatan", Hold = 0.3,
				Spots = { { At = Vector3.new(17, 0.32, -28), Model = "LembarCatatan", Yaw = 30 }, { At = Vector3.new(-95, 0, 49), Model = "LembarCatatan", Yaw = 200 }, { At = Vector3.new(17, 0, 117), Model = "LembarCatatan", Yaw = 100 } },
				Lesson = "Mencatat pengamatan dengan rapi membuat orang lain bisa memeriksa dan melanjutkannya.",
			},
			{ Kind = "Hitung", Text = "Baca buku di Rumah Baca", Target = Vector3.new(71, 4, -71), Metric = "BooksRead", Amount = 1 },
		},
	},
	{
		Id = "Kain", Villager = "Nek Ijah", Title = "Warna dari Daun", Picture = "Anyaman",
		Offer = "Nenek ingin mengajarkan pewarna alami sebelum lupa. Mau jadi murid Nenek, Nak?",
		Accept = "Petik dulu daun tarum di tiga rumpun. Tumbuhnya di pinggir gang pojok, dekat rumah Nenek. Setelah itu menganyam di Rumah Anyam.",
		Waiting = "Daun tarumnya ada tiga rumpun di pinggir gang pojok. Rumah Anyam di utara alun-alun.",
		Thanks = "Biru dari daun tarum, cokelat dari kulit mahoni. Limbahnya aman untuk sungai, tidak seperti pewarna pabrik. Sekarang ilmunya Nenek titipkan padamu.",
		Money = 120, XP = 70,
		Steps = {
			{
				Kind = "Titik", Text = "Petik daun tarum di 3 rumpun", Target = Vector3.new(-72, 3, -190), Prompt = "Petik daun tarum", Hold = 0.8,
				Spots = { { At = Vector3.new(-74, 0, -166), Model = "RumpunTarum", Yaw = 40 }, { At = Vector3.new(-57, 0, -184), Model = "RumpunTarum", Yaw = 160 }, { At = Vector3.new(-84, 0, -196), Model = "RumpunTarum", Yaw = 280 } },
				Lesson = "Petik daunnya saja, jangan cabut pohonnya. Dua bulan lagi tumbuh kembali.",
			},
			{ Kind = "Hitung", Text = "Menganyam di Rumah Anyam", Target = Vector3.new(-27, 4, -143), Metric = "WovenMats", Amount = 1, Lesson = "Anyaman kepar disusun dua-dua supaya kuat dan lentur." },
		},
	},
} :: { Story }

function StoryConfig.Get(id: any): Story?
	for _, story in ipairs(StoryConfig.Stories) do
		if story.Id == id then
			return story
		end
	end
	return nil
end

function StoryConfig.ForVillager(name: string): Story?
	for _, story in ipairs(StoryConfig.Stories) do
		if story.Villager == name then
			return story
		end
	end
	return nil
end

-- Kemajuan langkah yang sedang berjalan: jumlah sekarang, jumlah target
function StoryConfig.Progress(profile: any, story: Story): (number, number)
	local state = (profile.Stories or {})[story.Id]
	local step = if state then story.Steps[state.Step] else nil
	if not state or not step then
		return 0, 1
	end
	if step.Kind == "Titik" then
		local found = 0
		for _ in pairs(state.Found or {}) do
			found += 1
		end
		return found, #(step.Spots or {})
	end
	local now = tonumber((profile.Stats or {})[step.Metric or ""]) or 0
	return math.clamp(now - (tonumber(state.Base) or 0), 0, step.Amount or 1), step.Amount or 1
end

return StoryConfig
