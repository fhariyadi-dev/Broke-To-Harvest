--!strict
-- ReplicatedStorage/Configs/FishConfig.luau
-- Daftar spesies ikan sungai Desa Harmoni (Umum, Langka, Epik, & SECRET!) yang disimpan di Backpack.

export type FishSpec = {
	Id: string,
	DisplayName: string,
	Icon: string,
	Rarity: string, -- "Umum" | "Langka" | "Epik" | "SECRET"
	SellPrice: number,
	XP: number,
	WeightMin: number,
	WeightMax: number,
	Color: Color3,
	AccentColor: Color3,
	ModelScale: number,
	Description: string,
}

local FishConfig = {}

FishConfig.Order = {
	"ArwanaSuperRed",
	"BelidaLopis",
	"IkanDewaHarmoni",
	"NagaKoiKristal",
	"BelutPelangi",
	"KoiEmas",
	"Gurame",
	"IkanMas",
	"Lele",
	"Mujair",
	"Nila",
}

FishConfig.RarityColors = {
	Umum = Color3.fromRGB(116, 132, 122),
	Langka = Color3.fromRGB(74, 112, 128),
	Epik = Color3.fromRGB(118, 90, 122),
	SECRET = Color3.fromRGB(168, 128, 64),
}

FishConfig.Fish = {
	Nila = {
		Id = "Nila",
		DisplayName = "Ikan Nila Sungai",
		Icon = "🐟",
		Rarity = "Umum",
		SellPrice = 30,
		XP = 18,
		WeightMin = 0.6,
		WeightMax = 1.6,
		Color = Color3.fromRGB(150, 154, 142),
		AccentColor = Color3.fromRGB(150, 126, 112),
		ModelScale = 1.0,
		Description = "Ikan air tawar segar yang ramah hidup di sungai jernih Desa Harmoni.",
	},
	Mujair = {
		Id = "Mujair",
		DisplayName = "Ikan Mujair Desa",
		Icon = "🐟",
		Rarity = "Umum",
		SellPrice = 36,
		XP = 20,
		WeightMin = 0.7,
		WeightMax = 1.8,
		Color = Color3.fromRGB(104, 112, 96),
		AccentColor = Color3.fromRGB(156, 92, 72),
		ModelScale = 1.05,
		Description = "Ikan tangkapan favorit warga desa untuk lauk makan malam hangat.",
	},
	Lele = {
		Id = "Lele",
		DisplayName = "Ikan Lele Lembah",
		Icon = "🐡",
		Rarity = "Umum",
		SellPrice = 42,
		XP = 22,
		WeightMin = 1.0,
		WeightMax = 2.4,
		Color = Color3.fromRGB(92, 92, 88),
		AccentColor = Color3.fromRGB(190, 184, 168),
		ModelScale = 1.15,
		Description = "Ikan berkumis yang lincah berenang di dasar sungai yang dalam.",
	},
	IkanMas = {
		Id = "IkanMas",
		DisplayName = "Ikan Mas Oranye",
		Icon = "🐠",
		Rarity = "Langka",
		SellPrice = 78,
		XP = 32,
		WeightMin = 1.4,
		WeightMax = 3.2,
		Color = Color3.fromRGB(214, 110, 44),
		AccentColor = Color3.fromRGB(226, 140, 74),
		ModelScale = 1.25,
		Description = "Ikan mas cerah yang disukai pedagang Pasar Desa Harmoni.",
	},
	Gurame = {
		Id = "Gurame",
		DisplayName = "Ikan Gurame Besar",
		Icon = "🐠",
		Rarity = "Langka",
		SellPrice = 95,
		XP = 36,
		WeightMin = 2.0,
		WeightMax = 4.5,
		Color = Color3.fromRGB(146, 120, 82),
		AccentColor = Color3.fromRGB(206, 184, 136),
		ModelScale = 1.35,
		Description = "Gurame sungai berdaging tebal dengan harga jual tinggi di pasar.",
	},
	KoiEmas = {
		Id = "KoiEmas",
		DisplayName = "Koi Emas",
		Icon = "✨",
		Rarity = "Epik",
		SellPrice = 180,
		XP = 52,
		WeightMin = 2.5,
		WeightMax = 5.2,
		Color = Color3.fromRGB(222, 172, 60),
		AccentColor = Color3.fromRGB(244, 226, 178),
		ModelScale = 1.55,
		Description = "Koi keemasan langka yang konon membawa panen melimpah bagi pemancingnya.",
	},
	BelutPelangi = {
		Id = "BelutPelangi",
		DisplayName = "Belut Pelangi Lembah",
		Icon = "🌈",
		Rarity = "Epik",
		SellPrice = 220,
		XP = 58,
		WeightMin = 2.2,
		WeightMax = 4.8,
		Color = Color3.fromRGB(74, 112, 108),
		AccentColor = Color3.fromRGB(112, 92, 132),
		ModelScale = 1.60,
		Description = "Sisik pelanginya berkilau saat terkena sinar matahari sore di Sungai Barat.",
	},
	NagaKoiKristal = {
		Id = "NagaKoiKristal",
		DisplayName = "Naga Koi Kristal",
		Icon = "🐉",
		Rarity = "SECRET",
		SellPrice = 210,
		XP = 70,
		WeightMin = 6.5,
		WeightMax = 11.8,
		Color = Color3.fromRGB(142, 116, 170),
		AccentColor = Color3.fromRGB(236, 232, 230),
		ModelScale = 2.05,
		Description = "Koi kupu-kupu bersirip panjang dengan corak ungu dan emas. Pemalu, hanya menyambar umpan yang tenang.",
	},
	IkanDewaHarmoni = {
		Id = "IkanDewaHarmoni",
		DisplayName = "Ikan Dewa Harmoni",
		Icon = "🌟",
		Rarity = "SECRET",
		SellPrice = 260,
		XP = 90,
		WeightMin = 8.0,
		WeightMax = 14.5,
		Color = Color3.fromRGB(188, 142, 62),
		AccentColor = Color3.fromRGB(232, 214, 160),
		ModelScale = 2.25,
		Description = "Ikan dewa bersisik besar keemasan. Di banyak desa ikan ini dijaga dan dianggap tanda air sungai yang bersih.",
	},
	ArwanaSuperRed = {
		Id = "ArwanaSuperRed",
		DisplayName = "Arwana Super Red",
		Icon = "🐟",
		Rarity = "SECRET",
		SellPrice = 240,
		XP = 85,
		WeightMin = 3.5,
		WeightMax = 7.0,
		Color = Color3.fromRGB(186, 58, 40),
		AccentColor = Color3.fromRGB(216, 172, 104),
		ModelScale = 2.1,
		Description = "Arwana merah dari sungai Kalimantan. Sisiknya lebar dan sungutnya mengarah ke depan.",
	},
	BelidaLopis = {
		Id = "BelidaLopis",
		DisplayName = "Belida Lopis",
		Icon = "🐟",
		Rarity = "SECRET",
		SellPrice = 200,
		XP = 70,
		WeightMin = 3.0,
		WeightMax = 6.5,
		Color = Color3.fromRGB(166, 170, 164),
		AccentColor = Color3.fromRGB(232, 230, 220),
		ModelScale = 2.0,
		Description = "Belida berpunggung bungkuk dengan sirip perut panjang. Di alam liar jumlahnya makin sedikit.",
	},
}

local POOLS = {
	Umum = { "Nila", "Mujair", "Lele" },
	Langka = { "IkanMas", "Gurame" },
	Epik = { "KoiEmas", "BelutPelangi" },
	SECRET = { "NagaKoiKristal", "IkanDewaHarmoni", "ArwanaSuperRed", "BelidaLopis" },
}

-- ===== IKAN SECRET =====
-- Dua syarat "5 banding 10":
--   1. Setiap lemparan punya peluang 5 dari 10 disambar ikan secret (diacak server saat kail dilempar).
--   2. Ikan secret melawan dalam 10 tarikan; pemain harus mengenai minimal 5 di antaranya supaya ikannya didapat.
FishConfig.SecretChance = 5 / 10
FishConfig.SecretTugs = 10
FishConfig.SecretHitsNeeded = 5
FishConfig.SecretTugGap = 0.35 -- jeda antar tarikan (detik); server memakainya untuk memeriksa waktu yang masuk akal

function FishConfig.RollSecretBite(): string?
	if math.random() >= FishConfig.SecretChance then
		return nil
	end
	return POOLS.SECRET[math.random(1, #POOLS.SECRET)]
end

-- Hasil tarikan sah bila jumlahnya bulat, tidak lebih dari 10, dan sesuai dengan syarat menang
function FishConfig.IsSecretWon(hits: any, tugs: any): boolean
	if type(hits) ~= "number" or type(tugs) ~= "number" or hits % 1 ~= 0 or tugs % 1 ~= 0 then
		return false
	end
	return hits >= FishConfig.SecretHitsNeeded and hits <= tugs and tugs <= FishConfig.SecretTugs
end

-- Peluang tangkapan biasa. Sisanya otomatis menjadi ikan "Umum".
-- Patokan keseimbangan: karena ikan secret kini sering muncul, harganya dibuat hanya sedikit di atas ikan Epik.
-- Rata-rata satu lemparan sekitar 100-140 G dengan 15-25 detik per lemparan, sedangkan satu kali panen
-- mencakup banyak petak sekaligus, jadi bertani tetap sumber koin utama.
local CATCH_ODDS = {
	Great = { Epik = 0.07, Langka = 0.26 },
	Good = { Epik = 0.03, Langka = 0.18 },
}
-- Bonus per level joran (Lv.1 Bambu, Lv.2 Karbon, Lv.3 Emas)
local ROD_EPIC_BONUS = { 0, 0.03, 0.06 }

function FishConfig.RollCatch(quality: string, rodLevel: number?): FishSpec
	local lv = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 3)
	local odds = if quality == "Great" then CATCH_ODDS.Great else CATCH_ODDS.Good

	local pEpic = odds.Epik + ROD_EPIC_BONUS[lv]
	local pLangka = pEpic + odds.Langka

	local roll = math.random()
	local chosenRarity = "Umum"
	if roll < pEpic then
		chosenRarity = "Epik"
	elseif roll < pLangka then
		chosenRarity = "Langka"
	end
	local list = POOLS[chosenRarity] or POOLS.Umum
	local id = list[math.random(1, #list)]
	return FishConfig.Fish[id]
end

return FishConfig
