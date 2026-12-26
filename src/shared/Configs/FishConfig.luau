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
	Umum = Color3.fromRGB(116, 168, 198),
	Langka = Color3.fromRGB(64, 152, 224),
	Epik = Color3.fromRGB(162, 86, 224),
	SECRET = Color3.fromRGB(246, 178, 38),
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
		Color = Color3.fromRGB(92, 184, 212),
		AccentColor = Color3.fromRGB(210, 238, 248),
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
		Color = Color3.fromRGB(116, 162, 134),
		AccentColor = Color3.fromRGB(218, 236, 216),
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
		Color = Color3.fromRGB(82, 92, 108),
		AccentColor = Color3.fromRGB(168, 178, 192),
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
		Color = Color3.fromRGB(244, 122, 46),
		AccentColor = Color3.fromRGB(255, 224, 152),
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
		Color = Color3.fromRGB(186, 134, 72),
		AccentColor = Color3.fromRGB(246, 214, 152),
		ModelScale = 1.35,
		Description = "Gurame sungai berdaging tebal dengan harga jual tinggi di pasar.",
	},
	KoiEmas = {
		Id = "KoiEmas",
		DisplayName = "Koi Emas Ghibli",
		Icon = "✨",
		Rarity = "Epik",
		SellPrice = 180,
		XP = 52,
		WeightMin = 2.5,
		WeightMax = 5.2,
		Color = Color3.fromRGB(255, 206, 52),
		AccentColor = Color3.fromRGB(255, 248, 196),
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
		Color = Color3.fromRGB(154, 112, 246),
		AccentColor = Color3.fromRGB(124, 246, 232),
		ModelScale = 1.60,
		Description = "Sisik pelanginya berkilau saat terkena sinar matahari sore di Sungai Barat.",
	},
	NagaKoiKristal = {
		Id = "NagaKoiKristal",
		DisplayName = "Naga Koi Kristal",
		Icon = "🐉",
		Rarity = "SECRET",
		SellPrice = 620,
		XP = 120,
		WeightMin = 6.5,
		WeightMax = 11.8,
		Color = Color3.fromRGB(184, 78, 255),
		AccentColor = Color3.fromRGB(255, 224, 96),
		ModelScale = 2.05,
		Description = "[IKAN SECRET!] Naga Koi berkilau kristal ungu-emas yang hanya muncul di sungai terdalam Desa Harmoni!",
	},
	IkanDewaHarmoni = {
		Id = "IkanDewaHarmoni",
		DisplayName = "Ikan Dewa Harmoni",
		Icon = "🌟",
		Rarity = "SECRET",
		SellPrice = 850,
		XP = 160,
		WeightMin = 8.0,
		WeightMax = 14.5,
		Color = Color3.fromRGB(255, 214, 62),
		AccentColor = Color3.fromRGB(112, 248, 255),
		ModelScale = 2.25,
		Description = "[IKAN SECRET TERLANGKA!] Penjaga legendaris perairan Desa Harmoni — sangat berharga untuk disimpan di Backpack atau dijual!",
	},
}

local POOLS = {
	Umum = { "Nila", "Mujair", "Lele" },
	Langka = { "IkanMas", "Gurame" },
	Epik = { "KoiEmas", "BelutPelangi" },
	SECRET = { "NagaKoiKristal", "IkanDewaHarmoni" },
}

function FishConfig.RollCatch(quality: string): FishSpec
	local roll = math.random()
	local chosenRarity = "Umum"
	if quality == "Great" then
		-- Tarikan Sempurna / Zona Emas: peluang 12% dapat IKAN SECRET!
		if roll < 0.12 then
			chosenRarity = "SECRET"
		elseif roll < 0.40 then
			chosenRarity = "Epik"
		elseif roll < 0.80 then
			chosenRarity = "Langka"
		else
			chosenRarity = "Umum"
		end
	else
		-- Tarikan Bagus: tetap ada peluang 5% dapat IKAN SECRET!
		if roll < 0.05 then
			chosenRarity = "SECRET"
		elseif roll < 0.20 then
			chosenRarity = "Epik"
		elseif roll < 0.56 then
			chosenRarity = "Langka"
		else
			chosenRarity = "Umum"
		end
	end
	local list = POOLS[chosenRarity] or POOLS.Umum
	local id = list[math.random(1, #list)]
	return FishConfig.Fish[id]
end

return FishConfig
