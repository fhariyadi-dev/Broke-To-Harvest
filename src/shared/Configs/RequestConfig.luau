--!strict
-- ReplicatedStorage/Configs/RequestConfig.luau
-- Permintaan kecil dari warga: setiap hari ada 3 warga (bertanda seru) yang minta diantarkan
-- hasil panen atau ikan. Nama harus sama dengan nama NPC di GhibliMapBuilder / TrafficService.

local CropConfig = require(script.Parent:WaitForChild("CropConfig"))
local FishConfig = require(script.Parent:WaitForChild("FishConfig"))

export type Request = { Kind: string, Id: string, Qty: number, Ask: string, Thanks: string }

local RequestConfig = {}

RequestConfig.PER_DAY = 3
RequestConfig.REWARD_BONUS = 1.15 -- sedikit di atas harga pasar; Pesanan Harian tetap yang tertinggi (1.25)
RequestConfig.REWARD_XP = 30
RequestConfig.GIFT_EVERY = 3 -- tiap 3 kali membantu warga yang sama dapat oleh-oleh

RequestConfig.Order = {
	"Bu Tini", "Raka", "Mang Ujang", "Bu Endang", "Mbak Wulan", "Pak Slamet", "Bu Lastri", "Pak Karto", "Kang Dadang",
}

RequestConfig.Villagers = {
	["Bu Tini"] = {
		{ Kind = "Panen", Id = "Tomat", Qty = 1, Ask = "Nak, tomat di pekaranganku belum merah. Boleh minta satu untuk sambal hari ini?", Thanks = "Wah, segar sekali! Tomat jangan disimpan di kulkas kalau belum matang benar, nanti rasanya hambar." },
		{ Kind = "Panen", Id = "Cabai", Qty = 2, Ask = "Cabai rawitku habis dimakan ulat. Kamu punya dua?", Thanks = "Terima kasih! Lain kali aku periksa daunnya lebih rajin, biar ulatnya ketahuan sejak awal." },
	},
	["Raka"] = {
		{ Kind = "Ikan", Id = "Nila", Qty = 1, Ask = "Kak, aku ingin lihat Ikan Nila dari dekat. Tolong pancingkan satu, ya!", Thanks = "Keren! Kata Bu Guru, ikan nila tahan hidup di banyak macam air tawar." },
		{ Kind = "Panen", Id = "Stroberi", Qty = 2, Ask = "Aku mau bawa stroberi untuk teman sekelas. Kakak punya dua?", Thanks = "Yeay! Bintik kecil di kulit stroberi itu tempat bijinya, lho." },
	},
	["Mang Ujang"] = {
		{ Kind = "Panen", Id = "Jagung", Qty = 1, Ask = "Ayam-ayam lagi rewel. Ada satu jagung buat selingan pakan?", Thanks = "Mereka langsung berebut! Batang jagungnya jangan dibuang, sapi juga doyan." },
		{ Kind = "Panen", Id = "Kubis", Qty = 1, Ask = "Punya kubis lebih satu? Daun luarnya untuk domba, dalamnya untuk sop.", Thanks = "Tidak ada yang terbuang. Kotoran dombanya nanti jadi kompos lagi." },
	},
	["Bu Endang"] = {
		{ Kind = "Panen", Id = "Tomat", Qty = 2, Ask = "Besok ada kelas gizi di Balai Warga. Boleh minta dua tomat untuk contoh?", Thanks = "Pas sekali. Tomat kaya vitamin C, bagus untuk anak-anak." },
		{ Kind = "Panen", Id = "Kubis", Qty = 1, Ask = "Ibu-ibu mau belajar masak sayur. Bisa bawakan satu kubis?", Thanks = "Terima kasih! Kubis cukup dimasak sebentar supaya vitaminnya tidak banyak hilang." },
	},
	["Mbak Wulan"] = {
		{ Kind = "Panen", Id = "Cabai", Qty = 1, Ask = "Daganganku kurang cabai satu ikat. Kamu bisa bantu?", Thanks = "Laris manis nanti. Cabai yang dipetik pagi lebih tahan lama." },
		{ Kind = "Panen", Id = "Kubis", Qty = 2, Ask = "Pelangganku mencari kubis. Ada dua yang kropnya padat?", Thanks = "Padat dan berat, ini baru kubis bagus!" },
	},
	["Pak Slamet"] = {
		{ Kind = "Ikan", Id = "Mujair", Qty = 1, Ask = "Habis menggergaji kayu enaknya makan ikan. Pancingkan aku satu mujair, ya?", Thanks = "Mantap. Dibakar pakai sisa kayu, wanginya sampai alun-alun." },
		{ Kind = "Panen", Id = "Jagung", Qty = 2, Ask = "Anak-anak minta jagung bakar. Ada dua?", Thanks = "Terima kasih! Jagung paling manis kalau dimasak tidak lama setelah dipetik." },
	},
	["Bu Lastri"] = {
		{ Kind = "Panen", Id = "Padi", Qty = 1, Ask = "Beras untuk jamu beras kencur habis. Boleh minta hasil padimu satu?", Thanks = "Nah, ini wangi. Nanti kubuatkan segelas untukmu." },
		{ Kind = "Panen", Id = "Stroberi", Qty = 1, Ask = "Aku mau coba jamu rasa baru. Bisa minta satu stroberi?", Thanks = "Asam segarnya pas! Jamu juga boleh ikut zaman." },
	},
	["Pak Karto"] = {
		{ Kind = "Panen", Id = "Padi", Qty = 1, Ask = "Aku mau membandingkan padimu dengan padiku. Boleh minta satu?", Thanks = "Bulirnya bernas. Sawah yang diselingi kering sebentar memang akarnya kuat." },
		{ Kind = "Ikan", Id = "Lele", Qty = 1, Ask = "Kolam di samping sawah kosong. Tolong carikan satu lele.", Thanks = "Lele dan padi bisa hidup berdampingan. Namanya mina padi." },
	},
	["Kang Dadang"] = {
		{ Kind = "Panen", Id = "Tomat", Qty = 1, Ask = "Capek angkut kompos, ingin yang segar. Ada satu tomat?", Thanks = "Segar! Kalau tanahmu mulai lelah, beri kompos dulu sebelum menanam lagi." },
		{ Kind = "Panen", Id = "Jagung", Qty = 1, Ask = "Istriku mau bikin perkedel jagung. Punya satu?", Thanks = "Terima kasih! Jangan lupa ganti jenis tanaman di petak bekas jagungnya." },
	},
} :: { [string]: { Request } }

local function getState(profile: any): (any, any)
	local st = if type(profile) == "table" then profile.VillagerRequests else nil
	local done = if type(st) == "table" and type(st.Done) == "table" then st.Done else {}
	local count = if type(st) == "table" and type(st.Count) == "table" then st.Count else {}
	return done, count
end

function RequestConfig.HelpedCount(profile: any, name: string): number
	local _, count = getState(profile)
	return math.max(0, math.floor(tonumber(count[name]) or 0))
end

-- Permintaan milik satu warga. Hasil kedua: apakah sudah dipenuhi hari ini.
function RequestConfig.GetForVillager(profile: any, name: string): (Request?, boolean)
	local list = RequestConfig.Villagers[name]
	if not list then
		return nil, false
	end
	local day = math.max(1, math.floor(tonumber(profile.Day) or 1))
	local total = #RequestConfig.Order
	local active = false
	for k = 0, RequestConfig.PER_DAY - 1 do
		if RequestConfig.Order[((day - 1) * RequestConfig.PER_DAY + k) % total + 1] == name then
			active = true
		end
	end
	if not active then
		return nil, false
	end
	local done = getState(profile)
	local isDone = done[name] == day
	local index = RequestConfig.HelpedCount(profile, name) - (if isDone then 1 else 0)
	return list[math.max(0, index) % #list + 1], isDone
end

function RequestConfig.ItemName(req: Request): string
	if req.Kind == "Ikan" then
		local fish = (FishConfig.Fish :: any)[req.Id]
		return if fish then fish.DisplayName else req.Id
	end
	local crop = (CropConfig.Crops :: any)[req.Id]
	return if crop then crop.DisplayName else req.Id
end

function RequestConfig.Reward(req: Request): number
	local price = 0
	if req.Kind == "Ikan" then
		local fish = (FishConfig.Fish :: any)[req.Id]
		price = if fish then fish.SellPrice else 0
	else
		local crop = (CropConfig.Crops :: any)[req.Id]
		price = if crop then crop.SellPrice else 0
	end
	return math.ceil(price * req.Qty * RequestConfig.REWARD_BONUS / 5) * 5
end

function RequestConfig.HaveCount(profile: any, req: Request): number
	if req.Kind == "Ikan" then
		return tonumber((profile.Fish or {})[req.Id]) or 0
	end
	return (tonumber((profile.Harvests or {})[req.Id]) or 0) + (tonumber((profile.PremiumHarvests or {})[req.Id]) or 0)
end

return RequestConfig
