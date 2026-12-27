--!strict
-- ReplicatedStorage/Configs/LivestockConfig.luau
-- Merawat ternak: tiap kandang diberi pakan sekali sehari, lalu hasilnya bisa diambil. Kotorannya diangkut ke kotak
-- kompos dan menjadi pupuk organik untuk ladang.

export type Pen = {
	Name: string, Feed: string, FeedQty: number, Product: string?, ProductQty: number, WaitSeconds: number,
	FeedAt: Vector3, ProductAt: Vector3?, DungAt: Vector3, ProductLabel: string?, Fact: string,
}

local LivestockConfig = {}

LivestockConfig.DUNG_MAX = 3 -- tumpukan kotoran terbanyak di satu kandang
LivestockConfig.DUNG_PER_FERTILIZER = 2
LivestockConfig.GRASS_PER_CUT = 2
LivestockConfig.GRASS_COOLDOWN = 12
LivestockConfig.GRASS_ENERGY = 2
LivestockConfig.FEED_XP = 12
LivestockConfig.COLLECT_XP = 15
LivestockConfig.CLEAN_XP = 12

-- Titik rumput gajah di sebelah timur kandang ayam
LivestockConfig.GrassSpots = { Vector3.new(-58, 0, 118), Vector3.new(-57, 0, 127), Vector3.new(-66, 0, 131) }

LivestockConfig.Order = { "Chicken", "Cow", "Goat", "Sheep" }
LivestockConfig.Pens = {
	Chicken = {
		Name = "Kandang Ayam", Feed = "Dedak", FeedQty = 1, Product = "Telur", ProductQty = 3, WaitSeconds = 45,
		FeedAt = Vector3.new(-75.4, 0.6, 118.6), ProductAt = Vector3.new(-65.6, 0.6, 114.4), DungAt = Vector3.new(-66.4, 0.6, 118.2),
		ProductLabel = "Ambil telur", Fact = "Dedak ditambah sisa sayur membuat ayam rajin bertelur. Telur dikumpulkan tiap hari supaya tidak pecah atau dierami.",
	},
	Cow = {
		Name = "Kandang Sapi", Feed = "RumputGajah", FeedQty = 2, Product = "Susu", ProductQty = 2, WaitSeconds = 60,
		FeedAt = Vector3.new(-112, 0.6, 94.2), ProductAt = Vector3.new(-99.4, 0.6, 96.4), DungAt = Vector3.new(-93.6, 0.6, 106.4),
		ProductLabel = "Ambil susu", Fact = "Sapi makan rumput sekitar 10% dari berat badannya tiap hari. Pakan cukup dan air bersih menentukan banyaknya susu.",
	},
	Goat = {
		Name = "Kandang Kambing", Feed = "RumputGajah", FeedQty = 1, Product = "Susu", ProductQty = 1, WaitSeconds = 60,
		FeedAt = Vector3.new(-98.4, 0.6, 118.8), ProductAt = Vector3.new(-94.6, 0.6, 116.4), DungAt = Vector3.new(-90.4, 0.6, 127.6),
		ProductLabel = "Ambil susu", Fact = "Kandang panggung menjaga kambing tetap kering. Kotorannya jatuh ke bawah dan mudah dikumpulkan.",
	},
	Sheep = {
		Name = "Kandang Domba", Feed = "RumputGajah", FeedQty = 1, Product = nil, ProductQty = 0, WaitSeconds = 0,
		FeedAt = Vector3.new(-101, 0.6, 137.2), ProductAt = nil, DungAt = Vector3.new(-91.6, 0.6, 146.4),
		ProductLabel = nil, Fact = "Kotoran domba kaya nitrogen. Setelah dikomposkan, pupuknya bagus untuk sayuran daun.",
	},
} :: { [string]: Pen }

return LivestockConfig
