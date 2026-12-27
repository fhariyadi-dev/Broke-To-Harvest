--!strict
-- ServerScriptService/Services/TerrainBuilder.luau
-- Smooth Terrain Luas (~2200x2400 stud) untuk "Desa Harmoni" (PKM Roblox Semi-Fantasy):
--   * Terrain.Decoration = true -> rerumputan 3D nyata bergoyang di seluruh desa, hutan & bukit!
--   * Zona Naskah Pertama: Lahan Penelitian Kampus & Jalan Pulang Berkabut di Selatan Jauh (Z = 940..1240)
--   * Pegunungan Megah Sebelum Masuk Desa (Z = 520..900) dengan celah lembah berliku
--   * Jalanan lika-liku di hutan & pegunungan (Selatan, Timur, Barat, Utara) terpotong rapi di Terrain
--   * Sungai Barat & Sungai Selatan yang berkelok (alirannya di VillageLayout; permukaan air Y = -1.8)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))

local TerrainBuilder = {}

local MAP_HALF_X = 1500
local MAP_Z_MIN = -1320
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

-- Jarak dari tepi jalan terdekat (jalan hutan maupun gang desa). Negatif berarti berdiri di badan jalan.
local TRAILS: { { From: number, To: number, Half: number, At: (number) -> Vector3 } } = {
	{ From = 112, To = 984, Half = 8.8, At = function(z) return Vector3.new(TerrainBuilder.GetSouthRoadX(z), 0, z) end },
	{ From = 140, To = 770, Half = 6.8, At = function(x) return Vector3.new(x, 0, TerrainBuilder.GetEastTrailZ(x)) end },
	{ From = -770, To = -168, Half = 6.8, At = function(x) return Vector3.new(x, 0, TerrainBuilder.GetWestTrailZ(x)) end },
	{ From = -730, To = -136, Half = 6.6, At = function(z) return Vector3.new(TerrainBuilder.GetNorthTrailX(z), 0, z) end },
}
function TerrainBuilder.RoadDistance(x: number, z: number): number
	local best = math.huge
	if x > -190 and x < 370 and z > -240 and z < 200 then
		best = VillageLayout.PathDistance(x, z)
	end
	for index, trail in ipairs(TRAILS) do
		local along = if index == 2 or index == 3 then x else z
		if along < trail.From - 24 or along > trail.To + 24 then
			continue
		end
		local a = trail.At(math.clamp(along - 24, trail.From, trail.To))
		for step = -20, 24, 4 do
			local b = trail.At(math.clamp(along + step, trail.From, trail.To))
			local dx, dz = b.X - a.X, b.Z - a.Z
			local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / math.max(1e-6, dx * dx + dz * dz), 0, 1)
			best = math.min(best, math.sqrt((a.X + dx * t - x) ^ 2 + (a.Z + dz * t - z) ^ 2) - trail.Half)
			a = b
		end
	end
	return best
end

-- Titik terdekat dari (x, z) yang bebas dari badan jalan sejauh "gap" dan tidak di sungai.
-- Semua papan, lampu, dan warga di pinggir jalan ditaruh lewat sini supaya tidak menghalangi pemain.
function TerrainBuilder.ClearSpot(x: number, z: number, gap: number): Vector3
	for ring = 0, 24 do
		local radius = ring * 1.2
		for k = 0, if ring == 0 then 0 else 11 do
			local a = k * math.pi / 6 + ring * 0.4
			local px, pz = x + math.cos(a) * radius, z + math.sin(a) * radius
			if TerrainBuilder.RoadDistance(px, pz) >= gap and VillageLayout.RiverDistance(px, pz) >= 1.5 then
				return Vector3.new(px, 0, pz)
			end
		end
	end
	return Vector3.new(x, 0, z)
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
		terrain:SetMaterialColor(Enum.Material.Cobblestone, Color3.fromRGB(142, 134, 120))
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(108, 86, 64))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(98, 106, 108))
	end)

	safe("Water", function()
		terrain.WaterColor = Color3.fromRGB(70, 112, 104)
		terrain.WaterTransparency = 0.62
		terrain.WaterReflectance = 0.18
		terrain.WaterWaveSize = 0.1
		terrain.WaterWaveSpeed = 6
	end)

	-- AKTIFKAN RERUMPUTAN 3D NYATA BERGOYANG DI SELURUH DESA & HUTAN!
	safe("Decoration", function()
		terrain.Decoration = true
	end)
	pcall(function()
		(terrain :: any).GrassLength = 0.3 -- rumput pendek seperti halaman yang dirawat
	end)

	-- 1. LAPISAN TANAH DATAR LUAS & RINGAN (3000 x 3640 stud, top permukaan voxel pas di Y = 0.0 -> anti tenggelam & 60 FPS!)
	local chunkDepth = 520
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

	-- 2. PEGUNUNGAN SMOOTH TERRAIN REALISTIS BERBASIS MULTI-OCTAVE PERLIN NOISE (WriteVoxels — 0% kotak, 0% bola bulat, 100% alami!)
	-- Membuat punggungan gunung bergerigi alami bertekstur Grass -> LeafyGrass -> Rock -> Slate di sekeliling lembah & cakrawala!
	local function sculptRealisticMountainRange(cx: number, cz: number, halfX: number, halfZ: number, maxH: number, seedOffset: number)
		safe("PerlinMountain", function()
			local res = 4
			local x0 = math.floor((cx - halfX) / res) * res
			local z0 = math.floor((cz - halfZ) / res) * res
			local x1 = math.ceil((cx + halfX) / res) * res
			local z1 = math.ceil((cz + halfZ) / res) * res
			local y0 = -4
			local y1 = math.ceil((maxH + 12) / res) * res

			local reg = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)):ExpandToGrid(res)
			local matGrid, occGrid = terrain:ReadVoxels(reg, res)
			local sz = matGrid.Size
			local sx, sy, szLen = sz.X, sz.Y, sz.Z

			for ix = 1, sx do
				local wx = x0 + (ix - 0.5) * res
				local nx = (wx - cx) / halfX
				for iz = 1, szLen do
					local wz = z0 + (iz - 0.5) * res
					local nz = (wz - cz) / halfZ

					-- Jangan pernah menyentuh jalur sungai
					if VillageLayout.RiverDistance(wx, wz) < 20 then
						continue
					end

					local distSq = nx * nx + nz * nz
					if distSq >= 1.0 then
						continue
					end

					-- Masker tepi halus + 3-octave ridged noise untuk puncak gunung bergerigi alami!
					local falloff = (1.0 - distSq)
					falloff = falloff * falloff

					local n1 = 1.0 - math.abs(math.noise(wx * 0.0055 + seedOffset, wz * 0.0055 - seedOffset))
					local n2 = 1.0 - math.abs(math.noise(wx * 0.013 - seedOffset * 1.7, wz * 0.013 + seedOffset))
					local n3 = (math.noise(wx * 0.028 + seedOffset * 0.5, wz * 0.028) + 1.0) * 0.5
					local ridge = (n1 * 0.58 + n2 * 0.28 + n3 * 0.14)
					ridge = ridge * ridge * 1.25

					local surfaceH = maxH * falloff * ridge
					if surfaceH < 2.0 then
						continue
					end

					local maxIy = math.min(sy, math.ceil((surfaceH - y0) / res) + 1)
					for iy = 1, maxIy do
						local wy = y0 + (iy - 0.5) * res
						if wy <= surfaceH then
							local diff = surfaceH - wy
							local occ = math.clamp(diff / res + 0.5, 0, 1)
							if occ > occGrid[ix][iy][iz] then
								occGrid[ix][iy][iz] = occ
								if wy > maxH * 0.56 then
									matGrid[ix][iy][iz] = Enum.Material.Slate
								elseif wy > maxH * 0.30 then
									matGrid[ix][iy][iz] = Enum.Material.Rock
								elseif wy > maxH * 0.14 then
									matGrid[ix][iy][iz] = Enum.Material.LeafyGrass
								else
									matGrid[ix][iy][iz] = Enum.Material.Grass
								end
							end
						end
					end
				end
			end

			terrain:WriteVoxels(reg, res, matGrid, occGrid)
		end)
	end

	-- Barisan pegunungan alami bergerigi mengapit Lembah Hutan Belantara, pemisah dua alam, & cakrawala!
	local mountainRanges = {
		-- Sisi Barat & Timur Lembah Hutan Belantara (sebelum masuk desa!)
		{ -420, 740, 210, 290, 165, 1.3 },
		{ 450, 745, 215, 290, 170, 2.7 },
		-- Pegunungan Pemisah Dunia Kampus & Hutan Belantara (di balik kabut tebal Jalan Pulang!)
		{ 0, 1380, 560, 220, 210, 4.1 },
		-- Pegunungan Cakrawala Utara (di belakang Kincir Angin & Desa Harmoni)
		{ -480, -860, 460, 220, 195, 5.9 },
		{ 480, -860, 460, 220, 195, 7.2 },
		-- Bukit hijau lembut di utara desa (tempat Kincir Angin)
		{ -140, -340, 240, 120, 42, 8.8 },
		{ 220, -340, 220, 115, 40, 9.4 },
		-- Pegunungan Cakrawala Timur & Barat jauh
		{ 1060, 40, 220, 560, 190, 10.6 },
		{ -1060, 40, 220, 560, 190, 12.1 },
	}
	for rIdx, mr in ipairs(mountainRanges) do
		sculptRealisticMountainRange(mr[1], mr[2], mr[3], mr[4], mr[5], mr[6])
		if rIdx % 2 == 0 then
			task.wait()
		end
	end
	task.wait()

	-- 3. BERCAK LEAFYGRASS HUTAN (Dijalankan SEBELUM gali sungai & dijauhkan dari X=-144 dan Z=390 agar 0% dataran menutupi sungai!)
	local leafyPatches = {
		{ 195, 45, 42 },
		{ 260, -80, 48 },
		{ -245, 75, 42 },
		{ -285, -110, 44 },
		{ 140, -190, 40 },
		{ -245, -210, 38 },
		{ 95, 240, 44 },
		{ -45, 250, 40 },
		{ 80, 520, 52 },
		{ -95, 580, 54 },
		{ 125, 610, 58 },
		{ -60, 475, 50 },
		{ 40, 690, 54 },
		{ -125, 740, 56 },
		{ 115, 785, 52 },
	}
	for _, p in ipairs(leafyPatches) do
		safe("Leafy", function()
			terrain:FillCylinder(CFrame.new(p[1], -3.0, p[2]), 4, p[3], Enum.Material.LeafyGrass)
		end)
	end
	task.wait()

	-- 4. SUNGAI BERKELOK: palung dalam di tengah, tepian landai berpasir, lebarnya berubah-ubah.
	--    Dikerjakan berlapis di sepanjang aliran (tepian, dasar, galian, lalu air) supaya sambungannya mulus.
	local course: { { X: number, Z: number, R: number } } = {}
	for z = -326, 396, 6 do
		table.insert(course, { X = VillageLayout.WestRiverX(z), Z = z, R = VillageLayout.WestRiverHalf(z) })
	end
	for x = -MAP_HALF_X * 0.9, MAP_HALF_X * 0.9, 8 do
		table.insert(course, { X = x, Z = VillageLayout.SouthRiverZ(x), R = VillageLayout.SouthRiverHalf(x) })
	end
	local function riverPass(y: number, height: number, extra: number, material: Enum.Material)
		for i, c in ipairs(course) do
			terrain:FillCylinder(CFrame.new(c.X, y, c.Z), height, c.R + extra, material)
			if i % 90 == 0 then
				task.wait()
			end
		end
	end
	safe("River", function()
		riverPass(-3.0, 4, 8.5, Enum.Material.Sand) -- pasir tepian
		riverPass(-10.5, 13.5, 4, Enum.Material.Mud) -- dinding & dasar palung
		riverPass(1.9, 8.8, 2.6, Enum.Material.Air) -- tepian landai
		riverPass(-4.5, 21, 0, Enum.Material.Air) -- palung
		riverPass(-2.15, 0.7, 2.6, Enum.Material.Water)
		riverPass(-7.9, 12.2, 0, Enum.Material.Water)
	end)
	task.wait()

	-- 7. RATAKAN & BERSIHKAN TERRAIN DI BAWAH JALAN, ALUN-ALUN, KEBUN, & JALAN LIKA-LIKU
	-- PENTING: Y = -3.0, H = 4 (rentang -5..-1) menimpa PENUH lapisan Grass agar 0% rumput tumbuh di tengah jalan!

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

	-- A. Alun-alun, halaman toko, & gang desa: tanah padat dan batu, tanpa rumput. Rumput hanya ada di pekarangan warga.
	local function disc(x: number, z: number, radius: number, material: Enum.Material)
		terrain:FillCylinder(CFrame.new(x, -3.0, z), 4, radius, material)
		terrain:FillCylinder(CFrame.new(x, 2.0, z), 4, radius, Enum.Material.Air)
	end
	safe("PaintVillage", function()
		local plaza = VillageLayout.Plaza
		disc(plaza.X, plaza.Z, plaza.Radius + 13, Enum.Material.Ground)
		for _, place in pairs(VillageLayout.Shops) do
			disc(place.X, place.Z, 15, Enum.Material.Ground)
			local front = VillageLayout.FrontOf(place, 14)
			disc(front.X, front.Z, 10, Enum.Material.Ground)
		end
		for _, place in ipairs({ VillageLayout.Hall, VillageLayout.Lab }) do
			disc(place.X, place.Z, 19, Enum.Material.Ground)
		end
		disc(VillageLayout.Mill.X + 2, VillageLayout.Mill.Z + 4, 9, Enum.Material.Ground)
		for _, house in ipairs(VillageLayout.Houses) do
			local door = VillageLayout.FrontOf(house, 13) -- tanah terinjak di depan pintu
			disc(door.X, door.Z, 3.4, Enum.Material.Ground)
		end
	end)

	-- B. Kebun, lumbung, & kandang memakai tanah rata bebas rumput
	paintGroundNoGrass(-116, -88, 62, 88, Enum.Material.Ground)
	paintGroundNoGrass(-128, -76, 78, 128, Enum.Material.Ground)
	paintGroundNoGrass(-110, -61, 103, 153, Enum.Material.Ground) -- kandang kambing, domba, ayam, & jalan setapaknya
	paintGroundNoGrass(-80, -18, 18, 92, Enum.Material.Ground)
	paintGroundNoGrass(18, 82, 18, 54, Enum.Material.Ground)
	paintGroundNoGrass(18, 82, 64, 108, Enum.Material.Ground)

	-- Gang desa dari batu kali yang ditata, bahu jalannya tanah padat
	safe("PaintLanes", function()
		-- Jalan tanah kecil lebih dulu, lalu gang batu di atasnya, supaya persimpangannya tidak terputus
		for _, stone in ipairs({ false, true }) do
			for _, extra in ipairs({ 1.6, -0.4 }) do
				for _, lane in ipairs(VillageLayout.Lanes) do
					local small = string.sub(lane.Name, 1, 6) == "Ladang" or lane.Name == "Kincir" or lane.Name == "Dermaga"
					if small == stone then
						continue
					end
					for _, p in ipairs(VillageLayout.LanePath(lane.Name)) do
						disc(p.X, p.Z, lane.Width / 2 + extra, if small or extra > 0 then Enum.Material.Ground else Enum.Material.Cobblestone)
					end
				end
				task.wait()
			end
		end
		disc(VillageLayout.Plaza.X, VillageLayout.Plaza.Z, VillageLayout.Plaza.Radius + 1, Enum.Material.Cobblestone)
	end)

	-- C. Bersihkan Celah Pegunungan & Koridor Jalur Tanah Lika-Liku Hutan Belantara Selatan (Z = 112..986)
	-- Berhenti di Kabut Tepi Hutan (Z = 985) sehingga tidak pernah tembus ke Kebun Riset!
	for z = 112, 984, 8 do
		if z < 366 or z > 414 then
			local cx = TerrainBuilder.GetSouthRoadX(z)
			safe("CarveSouthWinding", function()
				terrain:FillBlock(CFrame.new(cx, 18, z), Vector3.new(44, 38, 18), Enum.Material.Air)
				terrain:FillCylinder(CFrame.new(cx, -3.0, z), 4, 11.5, Enum.Material.Ground)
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
		terrain:FillBlock(CFrame.new(brCenterX, -6.5, 390), Vector3.new(32, 16, 36), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(brCenterX, -7.9, 390), Vector3.new(32, 12.2, 36), Enum.Material.Water)
		terrain:FillBlock(CFrame.new(-145, -6.5, -10), Vector3.new(30, 16, 26), Enum.Material.Air)
		terrain:FillBlock(CFrame.new(-145, -7.9, -10), Vector3.new(30, 12.2, 26), Enum.Material.Water)
	end)
	task.wait()

	-- D. Bersihkan Jalan Lika-Liku Hutan Timur (X = 140..780), Barat (X = -168..-780), & Utara (Z = -136..-740)
	for x = 140, 780, 7 do
		local cz = TerrainBuilder.GetEastTrailZ(x)
		safe("CarveEastTrail", function()
			terrain:FillBlock(CFrame.new(x, 12, cz), Vector3.new(18, 26, 26), Enum.Material.Air)
			terrain:FillCylinder(CFrame.new(x, -3.0, cz), 4, 9.6, Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(x, 2.0, cz), Vector3.new(18, 4, 22), Enum.Material.Air)
		end)
	end
	for x = -168, -780, -7 do
		local cz = TerrainBuilder.GetWestTrailZ(x)
		safe("CarveWestTrail", function()
			terrain:FillBlock(CFrame.new(x, 12, cz), Vector3.new(18, 26, 26), Enum.Material.Air)
			terrain:FillCylinder(CFrame.new(x, -3.0, cz), 4, 9.6, Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(x, 2.0, cz), Vector3.new(18, 4, 22), Enum.Material.Air)
		end)
	end
	for z = -136, -740, -7 do
		local cx = TerrainBuilder.GetNorthTrailX(z)
		safe("CarveNorthTrail", function()
			terrain:FillBlock(CFrame.new(cx, 14, z), Vector3.new(26, 30, 18), Enum.Material.Air)
			terrain:FillCylinder(CFrame.new(cx, -3.0, z), 4, 9.6, Enum.Material.Ground)
			terrain:FillBlock(CFrame.new(cx, 2.0, z), Vector3.new(22, 4, 18), Enum.Material.Air)
		end)
	end
	task.wait()

	-- E. Pelataran Alami Gubuk Tua di Tengah Hutan Belantara (Z = 640)
	local hutPos = TerrainBuilder.GetForestHutPos()
	safe("CarveHutGlade", function()
		terrain:FillBlock(CFrame.new(hutPos.X, 20, hutPos.Z), Vector3.new(50, 42, 50), Enum.Material.Air)
	end)
	paintGroundNoGrass(hutPos.X - 18, hutPos.X + 11, hutPos.Z - 11, hutPos.Z + 20, Enum.Material.Mud)

	-- F. ZONA NASKAH PERTAMA (TERPISAH JAUH DI SELATAN Z = 1745..2288 DI BALIK PEGUNUNGAN — JALAN PULANG KE KABUT DIPERPANJANG ~265 STUD!):
	safe("ClearResearchValley", function()
		terrain:FillBlock(CFrame.new(0, 26, 2045), Vector3.new(400, 56, 620), Enum.Material.Air)
	end)
	paintGroundNoGrass(-14, 14, 1750, 2040, Enum.Material.Mud)
	-- Halaman kebun riset: tanah garapan per blok, dipisah jalur rumput alami & jalan setapak
	paintGroundNoGrass(-12, 12, 2036, 2284, Enum.Material.Mud)
	paintGroundNoGrass(-116, -20, 2044, 2084, Enum.Material.Ground)
	paintGroundNoGrass(-116, -20, 2088, 2120, Enum.Material.Ground)
	paintGroundNoGrass(20, 128, 2044, 2084, Enum.Material.Ground)
	paintGroundNoGrass(20, 128, 2092, 2160, Enum.Material.Ground)
	paintGroundNoGrass(20, 128, 2164, 2204, Enum.Material.Ground)
	paintGroundNoGrass(-96, -12, 2124, 2160, Enum.Material.Ground)
	paintGroundNoGrass(-120, -16, 2164, 2212, Enum.Material.Ground)
	paintGroundNoGrass(-120, 132, 2212, 2220, Enum.Material.Mud)
	paintGroundNoGrass(-24, 24, 2086, 2146, Enum.Material.Ground)

	-- Hapus awan volumetrik agar performa tetap lancar bersama Terrain.Decoration
	safe("Clouds", function()
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			clouds:Destroy()
		end
	end)
end

return TerrainBuilder
