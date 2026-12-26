--!strict
-- ReplicatedStorage/Configs/SoilConfig.luau
-- Kesuburan tanah & rotasi tanaman. Dipakai server (perhitungan) dan client (penjelasan).
-- Rotasi dihitung per KELUARGA tanaman, bukan per jenis: tomat dan cabai sekeluarga (terung-terungan),
-- jadi menanam cabai setelah tomat belum memutus siklus penyakitnya.

local SoilConfig = {}

SoilConfig.START = 80 -- kesuburan awal setiap petak
SoilConfig.MIN = 10
SoilConfig.MAX = 100
SoilConfig.COMPOST_GAIN = 30 -- tambahan dari 1 Pupuk Kompos Organik
SoilConfig.FALLOW_PER_DAY = 6 -- petak yang diistirahatkan pulih sedikit tiap kali tidur
SoilConfig.FALLOW_CAP = 80

-- Use = kesuburan yang terpakai setiap kali panen
SoilConfig.Crops = {
	Tomat = { Family = "Terung-terungan", Use = 18 },
	Cabai = { Family = "Terung-terungan", Use = 16 },
	Kubis = { Family = "Kubis-kubisan", Use = 20 },
	Jagung = { Family = "Rumput-rumputan", Use = 22 },
	Padi = { Family = "Rumput-rumputan", Use = 18 },
	Stroberi = { Family = "Mawar-mawaran", Use = 12 },
} :: { [string]: { Family: string, Use: number } }

function SoilConfig.FamilyOf(cropId: string?): string?
	local entry = if cropId then SoilConfig.Crops[cropId] else nil
	return if entry then entry.Family else nil
end

function SoilConfig.Label(fertility: number): string
	if fertility >= 60 then
		return "Subur"
	elseif fertility >= 30 then
		return "Mulai Lelah"
	end
	return "Miskin Hara"
end

-- Tambahan / pengurangan kecepatan tumbuh akibat kesuburan
function SoilConfig.GrowthBonus(fertility: number): number
	if fertility >= 60 then
		return 0
	elseif fertility >= 30 then
		return -0.15
	end
	return -0.35
end

-- Pengali peluang penyakit: menanam keluarga yang sama berulang menaikkan risiko, rotasi menurunkannya
function SoilConfig.DiseaseFactor(streak: number, rotated: boolean): number
	if streak > 0 then
		return 1 + 0.5 * math.min(streak, 3)
	end
	return if rotated then 0.7 else 1
end

return SoilConfig
