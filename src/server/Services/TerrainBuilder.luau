--!strict
-- ServerScriptService/Services/TerrainBuilder.luau
-- Smooth Terrain Luas (~2200x2400 stud) untuk "Desa Harmoni" (PKM Roblox Semi-Fantasy):
--   * Terrain.Decoration = true -> rerumputan 3D nyata bergoyang di seluruh desa, hutan & bukit!
--   * Zona Naskah Pertama: Lahan Penelitian Kampus & Jalan Pulang Berkabut di Selatan Jauh (Z = 940..1240)
--   * Pegunungan Megah Sebelum Masuk Desa (Z = 520..900) dengan celah lembah berliku
--   * Jalanan lika-liku di hutan & pegunungan (Selatan, Timur, Barat, Utara) terpotong rapi di Terrain
--   * Sungai Barat (X = -144, lebar 28, permukaan air Y = -1.8) & Sungai Selatan (Z = 390)

local Workspace = game:GetService("Workspace")

local TerrainBuilder = {}

local MAP_HALF_X = 2200
local MAP_Z_MIN = -1760
local MAP_Z_MAX = 2480

local function safe(label: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[TerrainBuilder] " .. label .. " gagal: " .. tostring(err))
	end
end

-- === KURVA MATEMATIKA JALAN LIKA-LIKU (dipakai bersama oleh TerrainBuilder & GhibliMapBuilder!) ===
-- Jalan lika-liku utama dari Gerbang Desa (Z = 116) menembus Hutan, Sungai Selatan (Z = 390),
-- dan Celah Pegunungan (Z = 520..920) menuju Zona Penelitian Kampus (Z = 940+)
function TerrainBuilder.GetSouthRoadX(z: number): number
	if z <= 118 then
		return 0
	end
	if z >= 1005 then
		return 0
	end
	-- Ramp halus 0 -> 1 dari gerbang desa (118..175) dan kembali ke 0 di ujung tepi kabut hutan (940..1005)
	local envStart = math.clamp((z - 118) / 57, 0, 1)
	local envEnd = math.clamp((1005 - z) / 65, 0, 1)
	local env = envStart * envEnd
	-- Kurva S berliku-liku alami menembus hutan belantara panjang & celah pegunungan!
	local wave1 = math.sin((z - 118) * 0.0145) * 66
	local wave2 = math.sin((z - 118) * 0.032 + 0.8) * 24
	return (wave1 + wave2) * env
end

-- Jalan hutan lika-liku ke Hutan Timur di luar desa (X = 140..540)
function TerrainBuilder.GetEastTrailZ(x: number): number
	if x <= 140 then
		return -10
	end
	local env = math.clamp((x - 140) / 45, 0, 1)
	return -10 + (math.sin((x - 140) * 0.022) * 58 + math.cos((x - 140) * 0.045) * 18) * env
end

-- Jalan hutan lika-liku ke Hutan Barat di luar desa setelah Jembatan Barat (X = -168..-540)
function TerrainBuilder.GetWestTrailZ(x: number): number
	if x >= -168 then
		return -10
	end
	local dx = -168 - x
	local env = math.clamp(dx / 45, 0, 1)
	return -10 + (math.sin(dx * 0.021 + 0.6) * 62 + math.sin(dx * 0.042) * 16) * env
end

-- Jalan hutan lika-liku ke Bukit & Hutan Utara di luar permukiman (Z = -136..-500)
function TerrainBuilder.GetNorthTrailX(z: number): number
	if z >= -136 then
		return 0
	end
	local dz = -136 - z
	local env = math.clamp(dz / 45, 0, 1)
	return (math.sin(dz * 0.023) * 56 + math.cos(dz * 0.046) * 16) * env
end

-- Lokasi koordinat bersama:
-- Setelah loadscreen pindah alam, pemain bangun TEPAT DI DEPAN KABUT TEPI HUTAN (Z = 958),
-- disambut TANIRO di jalan hutan belantara (Z = 926), lalu menempuh perjalanan hutan belantara yang agak jauh menuju GUBUK TUA KOTOR (Z = 640)!
function TerrainBuilder.GetForestWakePos(): Vector3
	local z = 958
	return Vector3.new(TerrainBuilder.GetSouthRoadX(z), 0, z)
end

function TerrainBuilder.GetForestMistPos(): Vector3
	local z = 975
	return Vector3.new(TerrainBuilder.GetSouthRoadX(z), 0, z)
end

function TerrainBuilder.GetForestTaniroPos(): Vector3
	local z = 926
	return Vector3.new(TerrainBuilder.GetSouthRoadX(z) + 7.5, 0, z)
end

function TerrainBuilder.GetForestHutPos(): Vector3
	local z = 640
	return Vector3.new(TerrainBuilder.GetSouthRoadX(z) + 28, 0, z)
end

-- Raycast tinggi permukaan TERRAIN ASLI saja (tidak pernah mengenai pohon/rumah -> anti rumah di atas pohon!)
function TerrainBuilder.GetGroundY(x: number, z: number, _ignoreList: { Instance }?): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true

	local result = Workspace:Raycast(Vector3.new(x, 260, z), Vector3.new(0, -320, 0), params)
	if result then
		return result.Position.Y
	end
	return 0
end

function TerrainBuilder.Build()
	local terrain = Workspace.Terrain

	safe("Clear", function()
		terrain:Clear()
	end)

	-- Palet warna material Semi-Fantasy Ghibli yang kaya & natural
	safe("MaterialColor", function()
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(112, 168, 86))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(88, 142, 74))
		terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(142, 114, 82))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(204, 182, 138))
		terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(116, 122, 120))
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(108, 86, 64))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(98, 106, 108))
	end)

	safe("Water", function()
		terrain.WaterColor = Color3.fromRGB(72, 168, 198)
		terrain.WaterTransparency = 0.36
		terrain.WaterReflectance = 0.35
		terrain.WaterWaveSize = 0.14
		terrain.WaterWaveSpeed = 8
	end)

	-- AKTIFKAN RERUMPUTAN 3D NYATA BERGOYANG DI SELURUH DESA & HUTAN!
	safe("Decoration", function()
		terrain.Decoration = true
	end)

	-- 1. LAPISAN TANAH DATAR SUPER LUAS (4400 x 4240 stud, top permukaan voxel pas di Y = 0.0 -> anti tenggelam!)
	local chunkDepth = 360
	local zCursor = MAP_Z_MIN
	while zCursor < MAP_Z_MAX do
		local nextZ = math.min(MAP_Z_MAX, zCursor + chunkDepth)
		local depth = nextZ - zCursor
		local zc = (zCursor + nextZ) / 2
		safe("GroundChunk", function()
			terrain:FillBlock(CFrame.new(0, -11, zc), Vector3.new(MAP_HALF_X * 2, 12, depth), Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(0, -3.0, zc), Vector3.new(MAP_HALF_X * 2, 4, depth), Enum.Material.Grass)
			terrain:FillBlock(CFrame.new(0, 2.0, zc), Vector3.new(MAP_HALF_X * 2, 4, depth), Enum.Material.Air)
		end)
		zCursor = nextZ
		task.wait()
	end

	-- 2. PEGUNUNGAN MEGAH MENGAPIT LEMBAH HUTAN BELANTARA (Z = 520..1080) & CAKRAWALA DUNIA LUAS
	-- Diletakkan agak lebar dari koridor lembah (X <= -240 & X >= +265) agar lembah Hutan Belantara luas & rata untuk ratusan pepohonan!
	local entryMountainSpecs = {
		-- Sisi Barat lembah hutan belantara
		{ -265, 540, 126, 1.05 },
		{ -340, 660, 158, 1.15 },
		{ -275, 780, 124, 1.0 },
		{ -335, 900, 152, 1.1 },
		{ -260, 1015, 118, 1.0 },
		{ -520, 620, 195, 1.2 },
		{ -560, 860, 192, 1.18 },
		-- Sisi Timur lembah hutan belantara
		{ 295, 545, 132, 1.05 },
		{ 360, 665, 165, 1.15 },
		{ 295, 790, 126, 1.0 },
		{ 345, 910, 154, 1.1 },
		{ 275, 1020, 118, 1.0 },
		{ 540, 640, 198, 1.2 },
		{ 575, 880, 192, 1.18 },
		-- Barisan pegunungan penutup antara Dunia Semi-Fantasy (Z <= 990) & Dunia Kampus (Z >= 1835) agar terpisah total!
		{ 0, 1430, 245, 1.28 },
		{ -245, 1440, 230, 1.22 },
		{ 245, 1440, 230, 1.22 },
		{ -480, 1450, 220, 1.18 },
		{ 480, 1450, 220, 1.18 },
		-- Pegunungan cakrawala luar untuk peta raksasa yang diperluas!
		{ -1680, -560, 310, 1.28 },
		{ -1740, 280, 320, 1.28 },
		{ -1660, 960, 295, 1.25 },
		{ 1680, -520, 310, 1.28 },
		{ 1740, 300, 320, 1.28 },
		{ 1660, 960, 295, 1.25 },
		{ 0, -1520, 330, 1.3 },
		{ -680, -1480, 290, 1.24 },
		{ 680, -1480, 290, 1.24 },
		{ -1280, -1360, 280, 1.22 },
		{ 1280, -1360, 280, 1.22 },
	}
	for _, m in ipairs(entryMountainSpecs) do
		local x, z, rad, heightMult = m[1], m[2], m[3], m[4]
		safe("EntryMountain", function()
			-- Kaki gunung berumput & hutan
			terrain:FillBall(Vector3.new(x, -rad * 0.62, z), rad * 1.28, Enum.Material.Grass)
			-- Tubuh tebing batu gunung
			terrain:FillBall(Vector3.new(x, -rad * 0.25 * (2 - heightMult), z), rad * 0.95, Enum.Material.Rock)
			-- Puncak batu slate tinggi
			terrain:FillBall(Vector3.new(x, rad * 0.36 * heightMult, z), rad * 0.56, Enum.Material.Slate)
		end)
		task.wait()
	end

	-- 3. PERBUKITAN HIJAU MELENGKUNG DI SEKELILING DESA & HUTAN LUAR
	local foothills = {
		-- Bukit Utara (termasuk bukit Kincir Angin)
		{ -240, -320, 110 },
		{ -60, -310, 108 },
		{ 140, -330, 115 },
		{ 340, -280, 125 },
		{ -380, -260, 120 },
		-- Bukit Timur & Barat luar hutan yang diperluas
		{ 860, -180, 145 },
		{ 920, 140, 150 },
		{ 860, 420, 140 },
		{ -860, -180, 145 },
		{ -920, 160, 150 },
		{ -860, 440, 140 },
		-- Perbukitan lembut jauh di belakang Kabut Jalan Pulang (Z = 1635..1695, agar jalan pulang panjang 265 stud lega!)
		{ -290, 1635, 120 },
		{ 0, 1690, 130 },
		{ 290, 1635, 120 },
	}
	for _, h in ipairs(foothills) do
		safe("Foothill", function()
			terrain:FillBall(Vector3.new(h[1], -h[3] * 0.64, h[2]), h[3], Enum.Material.Grass)
		end)
	end
	task.wait()

	-- 4. PEGUNUNGAN CAKRAWALA RAKSASA MENGELILINGI DUNIA (Skala Open World Megah)
	local horizonMountains = {
		{ -980, -960, 245 },
		{ -360, -1040, 265 },
		{ 290, -1050, 270 },
		{ 960, -950, 245 },
		{ 1240, -320, 255 },
		{ 1280, 280, 260 },
		{ 1180, 820, 250 },
		{ -1240, -320, 255 },
		{ -1280, 280, 260 },
		{ -1180, 820, 250 },
		{ -780, 1520, 230 },
		{ 780, 1520, 230 },
	}
	for _, m in ipairs(horizonMountains) do
		safe("HorizonMountain", function()
			local skirt = m[3] * 1.25
			terrain:FillBall(Vector3.new(m[1], -skirt * 0.78, m[2]), skirt, Enum.Material.Grass)
			terrain:FillBall(Vector3.new(m[1], -m[3] * 0.36, m[2]), m[3], Enum.Material.Rock)
			terrain:FillBall(Vector3.new(m[1], m[3] * 0.30, m[2]), m[3] * 0.52, Enum.Material.Slate)
		end)
		task.wait()
	end

	-- 5. SUNGAI AIR ASLI (Sungai Selatan & Sungai Barat — permukaan air tinggi di Y = -1.8 agar Kincir Air berputar di air!)
	local function carveRiver(cx: number, cz: number, sx: number, sz: number)
		safe("River", function()
			-- Gali saluran bersih
			terrain:FillBlock(CFrame.new(cx, -3.5, cz), Vector3.new(sx, 11, sz), Enum.Material.Air)
			-- Dasar sungai berpasir & batu kali
			terrain:FillBlock(CFrame.new(cx, -8.5, cz), Vector3.new(sx + 4, 3, sz + 4), Enum.Material.Sand)
			-- Air sungai jernih dari Y = -7.0 hingga Y = -1.8!
			terrain:FillBlock(CFrame.new(cx, -4.4, cz), Vector3.new(sx, 5.2, sz), Enum.Material.Water)
		end)
	end

	-- Tepian pasir lembut di sepanjang Sungai Selatan (Z = 390) & Sungai Barat (X = -144)
	safe("Banks", function()
		terrain:FillBlock(CFrame.new(0, -3.0, 368), Vector3.new(MAP_HALF_X * 1.8, 4, 10), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(0, -3.0, 412), Vector3.new(MAP_HALF_X * 1.8, 4, 10), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(-161, -3.0, 40), Vector3.new(8, 4, 680), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(-127, -3.0, 40), Vector3.new(8, 4, 680), Enum.Material.Sand)
	end)

	carveRiver(0, 390, MAP_HALF_X * 1.8, 36)
	carveRiver(-144, 40, 28, 680)
	task.wait()

	-- 6. BERCAK LEAFYGRASS HUTAN UNTUK VARIASI WARNA TANAH ALAMI
	local leafyPatches = {
		{ 195, 45, 42 },
		{ 260, -80, 48 },
		{ -230, 75, 44 },
		{ -280, -110, 46 },
		{ 140, -190, 40 },
		{ -140, -200, 42 },
		{ 95, 240, 45 },
		{ -110, 260, 48 },
		{ 80, 520, 55 },
		{ -95, 580, 58 },
		{ 125, 610, 62 },
		{ -60, 475, 54 },
		{ 40, 690, 58 },
		{ -125, 740, 60 },
		{ 115, 785, 56 },
	}
	for _, p in ipairs(leafyPatches) do
		safe("Leafy", function()
			terrain:FillCylinder(CFrame.new(p[1], -3.0, p[2]), 4, p[3], Enum.Material.LeafyGrass)
		end)
	end

	-- 7. RATAKAN & BERSIHKAN TERRAIN DI BAWAH JALAN, ALUN-ALUN, KEBUN, & JALAN LIKA-LIKU
	-- PENTING: Y = -3.0, H = 4 (rentang -5..-1) menimpa PENUH lapisan Grass agar 0% rumput tumbuh di tengah jalan!
	local function carveUnderRoad(xMin: number, xMax: number, zMin: number, zMax: number, mat: Enum.Material)
		local cx = (xMin + xMax) / 2
		local cz = (zMin + zMax) / 2
		local sx = math.max(4, xMax - xMin)
		local sz = math.max(4, zMax - zMin)
		safe("CarveUnderRoad", function()
			terrain:FillBlock(CFrame.new(cx, -3.0, cz), Vector3.new(sx, 4, sz), mat)
			terrain:FillBlock(CFrame.new(cx, 2.0, cz), Vector3.new(sx, 4, sz), Enum.Material.Air)
		end)
	end

	local function paintGroundNoGrass(xMin: number, xMax: number, zMin: number, zMax: number, mat: Enum.Material)
		local cx = (xMin + xMax) / 2
		local cz = (zMin + zMax) / 2
		local sx = math.max(4, xMax - xMin)
		local sz = math.max(4, zMax - zMin)
		safe("PaintGround", function()
			terrain:FillBlock(CFrame.new(cx, -3.0, cz), Vector3.new(sx, 4, sz), mat)
			terrain:FillBlock(CFrame.new(cx, 2.0, cz), Vector3.new(sx, 4, sz), Enum.Material.Air)
		end)
	end

	-- A. Jalan Paping Semen Utama Desa, Gerbang Desa (Z = 116), Gang Permukiman, Jalur Ladang, & Alun-alun (bebas rumput & 0% tanah coklat!)
	carveUnderRoad(-15, 15, -156, 132, Enum.Material.Concrete)
	carveUnderRoad(-132, 146, -21, 1, Enum.Material.Concrete)
	carveUnderRoad(-106, 106, -98, -82, Enum.Material.Concrete)
	carveUnderRoad(-106, 106, -148, -132, Enum.Material.Concrete)
	carveUnderRoad(-30, 30, -40, 18, Enum.Material.Concrete)
	carveUnderRoad(-108, 92, 8, 18, Enum.Material.Concrete)
	carveUnderRoad(-94, -82, 10, 102, Enum.Material.Concrete)

	-- B. Halaman Bangunan Desa memakai alas batu/semen bersih (BUKAN tanah luas!) & tanah subur HANYA tepat di dalam pagar 3 kebun!
	paintGroundNoGrass(-56, 56, -56, -22, Enum.Material.Concrete)
	paintGroundNoGrass(54, 82, -20, 6, Enum.Material.Concrete)
	paintGroundNoGrass(-88, -60, -46, -20, Enum.Material.Concrete)
	paintGroundNoGrass(-116, -88, 20, 88, Enum.Material.Concrete)
	paintGroundNoGrass(-80, -18, 18, 92, Enum.Material.Ground)
	paintGroundNoGrass(18, 82, 18, 54, Enum.Material.Ground)
	paintGroundNoGrass(18, 82, 64, 108, Enum.Material.Ground)

	-- C. Bersihkan Celah Pegunungan & Koridor Jalur Tanah Lika-Liku Hutan Belantara Selatan (Z = 112..986)
	-- Berhenti di Kabut Tepi Hutan (Z = 985) sehingga tidak pernah tembus ke Kebun Riset!
	for z = 112, 984, 8 do
		if z < 368 or z > 412 then
			local cx = TerrainBuilder.GetSouthRoadX(z)
			safe("CarveSouthWinding", function()
				terrain:FillBlock(CFrame.new(cx, 18, z), Vector3.new(44, 38, 18), Enum.Material.Air)
				terrain:FillBlock(CFrame.new(cx, -3.0, z), Vector3.new(24, 4, 18), Enum.Material.Ground)
				terrain:FillBlock(CFrame.new(cx, 2.0, z), Vector3.new(24, 4, 18), Enum.Material.Air)
			end)
		end
	end
	-- Bersihkan tepian sungai & area pijakan kedua ujung Jembatan Selatan & Barat agar 0% rumput/pasir menembus papan!
	local brNorthX = TerrainBuilder.GetSouthRoadX(362)
	local brSouthX = TerrainBuilder.GetSouthRoadX(418)
	local brCenterX = (brNorthX + brSouthX) / 2
	paintGroundNoGrass(brNorthX - 18, brNorthX + 18, 352, 372, Enum.Material.Ground)
	paintGroundNoGrass(brSouthX - 18, brSouthX + 18, 408, 428, Enum.Material.Ground)
	paintGroundNoGrass(-178, -158, -24, 4, Enum.Material.Ground)
	paintGroundNoGrass(-132, -112, -24, 4, Enum.Material.Ground)
	safe("CarveUnderSouthBridge", function()
		terrain:FillBlock(CFrame.new(brCenterX, -2.5, 390), Vector3.new(32, 8, 36), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(brCenterX, -4.4, 390), Vector3.new(32, 5.2, 36), Enum.Material.Water)
		terrain:FillBlock(CFrame.new(-145, -2.5, -10), Vector3.new(30, 8, 26), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(-145, -4.4, -10), Vector3.new(30, 5.2, 26), Enum.Material.Water)
	end)
	task.wait()

	-- D. Bersihkan Jalan Lika-Liku Hutan Timur (X = 140..780), Barat (X = -168..-780), & Utara (Z = -136..-740)
	for x = 140, 780, 10 do
		local cz = TerrainBuilder.GetEastTrailZ(x)
		safe("CarveEastTrail", function()
			terrain:FillBlock(CFrame.new(x, 12, cz), Vector3.new(18, 26, 26), Enum.Material.Air)
			terrain:FillBlock(CFrame.new(x, -3.0, cz), Vector3.new(18, 4, 22), Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(x, 2.0, cz), Vector3.new(18, 4, 22), Enum.Material.Air)
		end)
	end
	for x = -168, -780, -10 do
		local cz = TerrainBuilder.GetWestTrailZ(x)
		safe("CarveWestTrail", function()
			terrain:FillBlock(CFrame.new(x, 12, cz), Vector3.new(18, 26, 26), Enum.Material.Air)
			terrain:FillBlock(CFrame.new(x, -3.0, cz), Vector3.new(18, 4, 22), Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(x, 2.0, cz), Vector3.new(18, 4, 22), Enum.Material.Air)
		end)
	end
	for z = -136, -740, -10 do
		local cx = TerrainBuilder.GetNorthTrailX(z)
		safe("CarveNorthTrail", function()
			terrain:FillBlock(CFrame.new(cx, 14, z), Vector3.new(26, 30, 18), Enum.Material.Air)
			terrain:FillBlock(CFrame.new(cx, -3.0, z), Vector3.new(22, 4, 18), Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(cx, 2.0, z), Vector3.new(22, 4, 18), Enum.Material.Air)
		end)
	end
	task.wait()

	-- E. Pelataran Alami Gubuk Tua di Tengah Hutan Belantara (Z = 640)
	local hutPos = TerrainBuilder.GetForestHutPos()
	safe("CarveHutGlade", function()
		terrain:FillBlock(CFrame.new(hutPos.X, 20, hutPos.Z), Vector3.new(50, 42, 50), Enum.Material.Air)
	end)
	paintGroundNoGrass(hutPos.X - 18, hutPos.X + 11, hutPos.Z - 11, hutPos.Z + 12, Enum.Material.Mud)

	-- F. ZONA NASKAH PERTAMA (TERPISAH JAUH DI SELATAN Z = 1745..2175 DI BALIK PEGUNUNGAN — JALAN PULANG KE KABUT DIPERPANJANG ~265 STUD!):
	safe("ClearResearchValley", function()
		terrain:FillBlock(CFrame.new(0, 26, 1965), Vector3.new(250, 56, 460), Enum.Material.Air)
	end)
	carveUnderRoad(-14, 14, 1750, 2040, Enum.Material.Mud)
	paintGroundNoGrass(-60, 68, 2038, 2174, Enum.Material.Ground)

	-- Hapus awan volumetrik agar performa tetap lancar bersama Terrain.Decoration
	safe("Clouds", function()
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			clouds:Destroy()
		end
	end)
end

return TerrainBuilder
