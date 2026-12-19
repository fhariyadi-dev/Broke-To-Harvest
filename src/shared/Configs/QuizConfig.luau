--!strict
-- ReplicatedStorage/Configs/QuizConfig.luau
-- 5 Soal Kuis Edukasi Pertanian oleh TANIRO (Sang Petani Agung)
-- untuk mengukur literasi pertanian PKM & memberi hadiah bibit/pupuk!

local QuizConfig = {}

QuizConfig.PassScorePercent = 60

QuizConfig.Questions = {
	{
		Id = 1,
		Question = "Tanaman musiman manakah yang tumbuh paling cepat dan subur saat cuaca Hujan?",
		Options = {
			"A. Cabai Rawit",
			"B. Padi Organik",
			"C. Tomat Merah",
			"D. Semuanya tidak suka hujan",
		},
		CorrectIndex = 2,
		Explanation = "Padi Organik menyukai ketersediaan air melimpah saat musim hujan, sehingga kecepatan tumbuhnya meningkat drastis!",
	},
	{
		Id = 2,
		Question = "Jika muncul notifikasi tanaman terserang 'Penyakit Layu Bakteri', obat manakah yang paling tepat?",
		Options = {
			"A. Pupuk Kompos Organik",
			"B. Pestisida Nabati",
			"C. Bakterisida Hayati",
			"D. Air Pegunungan",
		},
		CorrectIndex = 3,
		Explanation = "Layu Bakteri disebabkan oleh bakteri Ralstonia solanacearum, sehingga harus ditangani dengan Bakterisida Hayati.",
	},
	{
		Id = 3,
		Question = "Apa manfaat utama memberikan Pupuk Kompos Organik setelah menanam bibit?",
		Options = {
			"A. Mempercepat pertumbuhan +35% dan menyehatkan struktur tanah",
			"B. Membuat cuaca langsung berubah menjadi hujan",
			"C. Membuka Area Ekspansi secara gratis",
			"D. Menghilangkan kebutuhan menyiram selamanya",
		},
		CorrectIndex = 1,
		Explanation = "Pupuk Kompos Organik menambah unsur hara alami, mempercepat pertumbuhan tanaman +35%, dan menjaga kesuburan tanah.",
	},
	{
		Id = 4,
		Question = "Kelembapan tinggi saat musim hujan sering memicu 'Bercak Jamur Daun'. Bagaimana cara mengatasinya?",
		Options = {
			"A. Semprotkan Fungisida Organik dari Toko Pestisida",
			"B. Cabut semua pagar kebun",
			"C. Gunakan Pestisida Nabati khusus ulat",
			"D. Biarkan saja sampai tanaman mati",
		},
		CorrectIndex = 1,
		Explanation = "Penyakit akibat jamur daun (fungi) ditangani secara spesifik menggunakan Fungisida Organik.",
	},
	{
		Id = 5,
		Question = "Apa yang harus dilakukan jika bar Energi menipis (<15%) saat sedang giat bertani?",
		Options = {
			"A. Memaksa mencangkul sampai energi 0%",
			"B. Mengonsumsi bekal makanan/minuman dari Inventaris atau beristirahat di Gubuk Petani Tua",
			"C. Menjual seluruh bibit di Pasar Desa",
			"D. Meninggalkan Sepeda Desa di tepi sungai",
		},
		CorrectIndex = 2,
		Explanation = "Menjaga kesehatan & energi tubuh petani tua penting agar kutukan tidak kambuh! Makan/minum bekal memulihkan energi instan, dan tidur di Gubuk Petani Tua memulihkan 100% energi + memulai hari baru.",
	},
}

return QuizConfig
