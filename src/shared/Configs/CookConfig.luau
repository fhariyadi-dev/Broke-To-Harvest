--!strict
-- ReplicatedStorage/Configs/CookConfig.luau
-- RESEP MASAKAN: bahan dari ladang, sungai, dan kandang. Hasilnya masuk tas sebagai bekal (lihat ShopConfig.Items).
-- Bahan "Panen" boleh memakai hasil biasa maupun Unggul; "IkanApaSaja" = ikan mana pun kecuali yang legendaris.

export type Ingredient = { Kind: string, Id: string, Qty: number }
export type Recipe = { Id: string, Needs: { Ingredient }, Fact: string }

local CookConfig = {}

CookConfig.REACH = 16 -- jarak terjauh dari tungku
CookConfig.COOK_XP = 18
CookConfig.COOK_SECONDS = 1.8

CookConfig.Recipes = {
	{
		Id = "JagungBakar",
		Needs = { { Kind = "Panen", Id = "Jagung", Qty = 1 } },
		Fact = "Jagung mengandung karbohidrat dan serat, jadi kenyangnya lebih awet daripada camilan manis.",
	},
	{
		Id = "TumisKubis",
		Needs = { { Kind = "Panen", Id = "Kubis", Qty = 1 }, { Kind = "Panen", Id = "Cabai", Qty = 1 } },
		Fact = "Sayur cukup ditumis sebentar dengan api besar. Terlalu lama dimasak membuat vitamin C-nya banyak hilang.",
	},
	{
		Id = "NasiTelur",
		Needs = { { Kind = "Panen", Id = "Padi", Qty = 1 }, { Kind = "Barang", Id = "Telur", Qty = 1 } },
		Fact = "Nasi memberi tenaga, telur memberi protein. Dua-duanya dibutuhkan badan yang bekerja di ladang.",
	},
	{
		Id = "SupTomat",
		Needs = { { Kind = "Panen", Id = "Tomat", Qty = 2 }, { Kind = "Panen", Id = "Kubis", Qty = 1 } },
		Fact = "Tomat yang dimasak justru lebih mudah diserap likopennya, zat merah yang baik untuk kesehatan.",
	},
	{
		Id = "IkanBakar",
		Needs = { { Kind = "IkanApaSaja", Id = "Ikan", Qty = 1 }, { Kind = "Panen", Id = "Cabai", Qty = 1 } },
		Fact = "Ikan air tawar adalah sumber protein yang murah. Bakar sampai matang supaya kumannya mati.",
	},
	{
		Id = "SusuStroberi",
		Needs = { { Kind = "Barang", Id = "Susu", Qty = 1 }, { Kind = "Panen", Id = "Stroberi", Qty = 1 } },
		Fact = "Susu segar perlu dipanaskan dulu sebelum diminum. Proses itu membunuh bakteri berbahaya.",
	},
} :: { Recipe }

function CookConfig.Get(id: any): Recipe?
	for _, recipe in ipairs(CookConfig.Recipes) do
		if recipe.Id == id then
			return recipe
		end
	end
	return nil
end

-- Berapa bahan ini yang dimiliki pemain. `fish` = FishConfig.Fish (dipakai untuk melewati ikan legendaris).
function CookConfig.Have(profile: any, need: Ingredient, fish: any): number
	if need.Kind == "Panen" then
		return (tonumber((profile.Harvests or {})[need.Id]) or 0) + (tonumber((profile.PremiumHarvests or {})[need.Id]) or 0)
	elseif need.Kind == "Barang" then
		return tonumber((profile.Items or {})[need.Id]) or 0
	end
	local total = 0
	for id, qty in pairs(profile.Fish or {}) do
		if fish[id] and fish[id].Rarity ~= "SECRET" then
			total += tonumber(qty) or 0
		end
	end
	return total
end

function CookConfig.CanCook(profile: any, recipe: Recipe, fish: any): boolean
	for _, need in ipairs(recipe.Needs) do
		if CookConfig.Have(profile, need, fish) < need.Qty then
			return false
		end
	end
	return true
end

return CookConfig
