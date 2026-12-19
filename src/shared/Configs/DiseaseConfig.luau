--!strict
-- ReplicatedStorage/Configs/DiseaseConfig.luau
-- Daftar tantangan hama, bakteri, dan penyakit tanaman + obat penyembuh edukatif.

local DiseaseConfig = {}

DiseaseConfig.Diseases = {
	UlatBuah = {
		Id = "UlatBuah",
		DisplayName = "Hama Ulat Buah",
		Category = "Hama",
		Symptom = "Daun dan buah berlubang-lubang, terlihat ulat kecil dan kotoran hitam di sekitar tanaman.",
		CureItemId = "PestisidaNabati",
		CureItemName = "Pestisida Nabati",
		TintColor = Color3.fromRGB(162, 138, 62),
		ParticleColor = Color3.fromRGB(115, 86, 42),
		AlertMessage = "Tanamanmu terserang Hama Ulat Buah! Gunakan Pestisida Nabati untuk menyelamatkannya.",
		EducationNote = "Pestisida nabati (ekstrak daun mimba/bawang putih) efektif mengendalikan ulat tanpa merusak kesuburan tanah.",
	},
	LayuBakteri = {
		Id = "LayuBakteri",
		DisplayName = "Penyakit Layu Bakteri",
		Category = "Bakteri",
		Symptom = "Tanaman layu mendadak walau tanah lembap; bila batang dipotong keluar lendir keruh.",
		CureItemId = "Bakterisida",
		CureItemName = "Bakterisida Hayati",
		TintColor = Color3.fromRGB(145, 118, 72),
		ParticleColor = Color3.fromRGB(184, 196, 72),
		AlertMessage = "Waspada! Terdeteksi Layu Bakteri pada tanaman. Segera semprotkan Bakterisida Hayati!",
		EducationNote = "Layu bakteri disebabkan oleh bakteri Ralstonia solanacearum yang menyumbat pembuluh air tanaman.",
	},
	JamurDaun = {
		Id = "JamurDaun",
		DisplayName = "Bercak Jamur Daun",
		Category = "Penyakit Jamur",
		Symptom = "Muncul bercak putih keabu-abuan pada daun, terutama saat udara lembap atau hujan.",
		CureItemId = "Fungisida",
		CureItemName = "Fungisida Organik",
		TintColor = Color3.fromRGB(186, 176, 148),
		ParticleColor = Color3.fromRGB(220, 224, 210),
		AlertMessage = "Kelembapan memicu Bercak Jamur Daun! Obati tanaman menggunakan Fungisida Organik.",
		EducationNote = "Jamur daun sering muncul saat kelembapan tinggi/musim hujan dan menghambat fotosintesis daun.",
	},
}

return DiseaseConfig
