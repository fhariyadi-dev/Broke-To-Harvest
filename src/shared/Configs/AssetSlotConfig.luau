--!strict
-- ReplicatedStorage/Configs/AssetSlotConfig.luau
-- SLOT ASET 3D CUSTOM — ganti objek bawaan dengan model 3D realistis tanpa tembok transparan!
--
-- Cara pakai (bisa dipakai bersamaan):
--   CARA 1 (Paling mudah di Studio): Taruh Model 3D dari Toolbox ke ServerStorage > CustomAssets
--     dengan nama slot di bawah ini (atau biarkan sementara di Workspace — script akan otomatis
--     menyerapnya ke CustomAssets agar tidak mengganggu tengah kebun & tidak membuat tembok transparan!).
--   CARA 2 (Asset ID): Tempel Asset ID model gratis dari Creator Store di AssetIds di bawah.
--
-- Slot yang tersedia:
--   Pohon            -> Pohon daun lebar / Oak realistis (mis. Realistic Tree)
--   PohonCemara      -> Pohon cemara / pinus hutan & gunung (mis. Mesh_AlpTrees4 / Realistic Trees)
--   Jembatan         -> Model 3D jembatan kayu/batu realistis
--   SarungTangan     -> Model 3D sarung tangan kulit berkebun
--   TANIRO           -> Maskot Ayam 3D TANIRO (otomatis pakai Telamon's Chicken Suit atau model Shedletsky/Chicken!)
--   Tanaman_Tomat    -> Model 3D tanaman Tomat realistis
--   Tanaman_Cabai    -> Model 3D tanaman Cabai realistis
--   Tanaman_Jagung   -> Model 3D tanaman Jagung realistis
--   Tanaman_Kubis    -> Model 3D tanaman Kubis / Sawi realistis
--   Tanaman_Padi     -> Model 3D tanaman Padi realistis
--   Tanaman_Stroberi -> Model 3D tanaman Stroberi realistis
--   Hama             -> Model 3D serangga/ulat (mis. Larval Insect / Insect) saat tanaman terserang hama!
--   RumahWarga       -> Model 3D rumah warga desa

local AssetSlotConfig = {
	Enabled = true,

	AssetIds = {
		Pohon = "",
		PohonCemara = "",
		Jembatan = "",
		SarungTangan = "",
		TANIRO = "85186816465420",
		KincirAngin = "",
		AirMancur = "",
		BatuAlam = "",
		SemakHutan = "",
		TongKayu = "",
		PetiKayu = "",
		GerobakKayu = "",
		BangkuTaman = "",
		Tanaman_Tomat = "",
		Tanaman_Cabai = "",
		Tanaman_Jagung = "",
		Tanaman_Kubis = "",
		Tanaman_Padi = "",
		Tanaman_Stroberi = "",
		Hama = "",
		RumahWarga = "",
	},
}

return AssetSlotConfig
