--!strict
-- ReplicatedStorage/Configs/VillageLayout.luau
-- DENAH DESA HARMONI: satu sumber letak alun-alun, gang, toko, rumah, dan aliran sungai.
-- Dipakai pembuat peta di server serta peta mini, penunjuk arah, dan suara di layar pemain.
-- Sumbu X ke timur, Z ke selatan. Yaw 0 = menghadap utara (-Z), 180 = menghadap selatan.

local VillageLayout = {}

VillageLayout.Plaza = { X = 0, Z = -44, Radius = 42 }

-- ===== SUNGAI BERKELOK =====
-- Di bawah kedua jembatan alirannya lurus sebentar supaya air tepat lewat di tengah jembatan.
function VillageLayout.WestRiverX(z: number): number
	local u = z + 10
	return -146 - 20 * math.sin(0.0215 * u) * (u * u) / (u * u + 2500)
end

function VillageLayout.SouthRiverZ(x: number): number
	local v = x + 49
	return 390 + 24 * math.sin(0.0105 * v) * (v * v) / (v * v + 4900)
end

-- Setengah lebar badan air; melebar dan menyempit pelan seperti sungai sungguhan
function VillageLayout.WestRiverHalf(z: number): number
	local u = z + 10
	return 14 + 2.6 * math.sin(u * 0.047 + 0.6) * (u * u) / (u * u + 1600)
end

function VillageLayout.SouthRiverHalf(x: number): number
	local v = x + 49
	return 18 + 3 * math.sin(v * 0.031) * (v * v) / (v * v + 2500)
end

-- Jarak ke tepi air sungai terdekat (negatif = di dalam air)
function VillageLayout.RiverDistance(x: number, z: number): number
	local best = math.huge
	if z > -330 and z < 410 then
		best = math.abs(x - VillageLayout.WestRiverX(z)) * 0.95 - VillageLayout.WestRiverHalf(z)
	end
	return math.min(best, math.abs(z - VillageLayout.SouthRiverZ(x)) * 0.97 - VillageLayout.SouthRiverHalf(x))
end

-- ===== GANG & JALAN DESA (titik-titik belokan, dihaluskan menjadi lengkung) =====
export type Lane = { Name: string, Width: number, Points: { { number } } }
VillageLayout.Lanes = {
	{ Name = "Barat", Width = 14, Points = { { -38, -34 }, { -64, -24 }, { -92, -14 }, { -123, -10 } } },
	{ Name = "Timur", Width = 14, Points = { { 38, -40 }, { 66, -50 }, { 100, -42 }, { 126, -20 }, { 142, -10 } } },
	{ Name = "Utara", Width = 14, Points = { { 0, -84 }, { 9, -104 }, { -4, -124 }, { 0, -138 } } },
	{ Name = "BaratLaut", Width = 10, Points = { { -27, -76 }, { -46, -102 }, { -44, -130 }, { -70, -154 }, { -104, -152 } } },
	{ Name = "Pojok", Width = 9.0, Points = { { -70, -154 }, { -64, -186 }, { -90, -212 } } },
	{ Name = "TimurLaut", Width = 11.0, Points = { { 2, -120 }, { 34, -134 }, { 66, -126 }, { 94, -140 }, { 126, -134 }, { 150, -110 }, { 156, -76 }, { 144, -42 }, { 134, -16 } } },
	{ Name = "Ujung", Width = 9.0, Points = { { 126, -134 }, { 150, -160 }, { 146, -196 } } },
	{ Name = "Tenggara", Width = 11.0, Points = { { 122, -24 }, { 114, 4 }, { 124, 34 }, { 113, 66 }, { 126, 98 }, { 112, 130 }, { 106, 172 } } },
	{ Name = "Simpang", Width = 9.0, Points = { { 124, 34 }, { 150, 42 }, { 177, 27 } } },
	{ Name = "Selatan", Width = 17, Points = { { 0, -4 }, { 0, 60 }, { 0, 118 } } },
	{ Name = "LadangUtara", Width = 7, Points = { { -88, 12 }, { -40, 11.5 }, { 0, 12 }, { 50, 11.5 }, { 116, 6 } } },
	{ Name = "LadangBarat", Width = 4.6, Points = { { -92, -14 }, { -88, 12 }, { -87.4, 56 }, { -84.9, 82 }, { -84.5, 98 } } },
	{ Name = "Kincir", Width = 5, Points = { { -88, 32 }, { -106, 25 }, { -122, 26 }, { -130, 30 } } },
	{ Name = "Dermaga", Width = 5, Points = { { -117, -12 }, { -122, -26 }, { -123, -45 } } },
	{ Name = "Lab", Width = 7, Points = { { 344, -84 }, { 345, -92 }, { 345, -104 } } },
	{ Name = "LadangSelatan", Width = 7, Points = { { -84, 99 }, { -44, 99.5 }, { 0, 98 } } },
	{ Name = "LadangTimur", Width = 5.5, Points = { { 4, 59 }, { 46, 59 }, { 90, 59 }, { 116, 60 } } },
} :: { Lane }

local function spline(points: { { number } }, step: number): { Vector3 }
	local out = {}
	for i = 1, #points - 1 do
		local a, b = points[math.max(1, i - 1)], points[i]
		local c, d = points[i + 1], points[math.min(#points, i + 2)]
		local count = math.max(1, math.ceil(math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2) / step))
		for k = 0, count - 1 do
			local t = k / count
			local function at(axis: number): number
				return 0.5 * (2 * b[axis] + (c[axis] - a[axis]) * t + (2 * a[axis] - 5 * b[axis] + 4 * c[axis] - d[axis]) * t * t + (3 * b[axis] - a[axis] - 3 * c[axis] + d[axis]) * t * t * t)
			end
			table.insert(out, Vector3.new(at(1), 0, at(2)))
		end
	end
	local last = points[#points]
	table.insert(out, Vector3.new(last[1], 0, last[2]))
	return out
end

local sampled: { [string]: { Vector3 } } = {}
function VillageLayout.LanePath(name: string): { Vector3 }
	if not sampled[name] then
		for _, lane in ipairs(VillageLayout.Lanes) do
			if lane.Name == name then
				sampled[name] = spline(lane.Points, 4)
			end
		end
	end
	return sampled[name] or {}
end

-- Jarak dari tepi jalan desa / alun-alun terdekat (negatif = berdiri di jalan)
function VillageLayout.PathDistance(x: number, z: number): number
	local plaza = VillageLayout.Plaza
	local best = math.sqrt((x - plaza.X) ^ 2 + (z - plaza.Z) ^ 2) - plaza.Radius
	for _, lane in ipairs(VillageLayout.Lanes) do
		local half = lane.Width / 2
		local path = VillageLayout.LanePath(lane.Name)
		for i = 1, #path - 1 do
			local a, b = path[i], path[i + 1]
			local dx, dz = b.X - a.X, b.Z - a.Z
			local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / math.max(1e-6, dx * dx + dz * dz), 0, 1)
			local d = math.sqrt((a.X + dx * t - x) ^ 2 + (a.Z + dz * t - z) ^ 2) - half
			if d < best then
				best = d
			end
		end
	end
	return best
end

-- ===== BANGUNAN =====
export type Place = { X: number, Z: number, Yaw: number, Kind: number?, Inside: string? }
VillageLayout.Shops = {
	TokoBibit = { X = -80, Z = -48, Yaw = 193 },
	TokoPeralatan = { X = 92, Z = -168, Yaw = 180 },
	PasarDesa = { X = 108, Z = -78, Yaw = 167 },
	TokoPestisida = { X = 148, Z = 84, Yaw = 90 },
} :: { [string]: Place }
VillageLayout.Hall = { X = -76, Z = -100, Yaw = 282 } :: Place
-- Rumah penggilingan: rodanya (sisi -X) masuk ke air, badannya sejajar arah aliran sungai
VillageLayout.Mill = { X = -132.4, Z = 40, Yaw = -15 } :: Place
VillageLayout.Lab = { X = 345, Z = -124, Yaw = 180 } :: Place

-- Rumah warga: tersebar di kiri-kanan gang, arah hadapnya tidak seragam. Kind = bentuk rumah (1..5).
VillageLayout.Houses = {
	{ X = -27, Z = -143, Yaw = 235, Kind = 5, Inside = "Anyam" },
	{ X = 202, Z = 69, Yaw = 30, Kind = 1 },
	{ X = 160, Z = -23, Yaw = 74, Kind = 4 },
	{ X = 71, Z = -71, Yaw = 168, Kind = 2, Inside = "Baca" },
	{ X = -90, Z = -135, Yaw = 22, Kind = 2 },
	{ X = 104, Z = 35, Yaw = 260, Kind = 1 },
	{ X = -88, Z = -175, Yaw = 248, Kind = 5 },
	{ X = 124, Z = -161, Yaw = 207, Kind = 3 },
	{ X = 71, Z = -24, Yaw = 346, Kind = 1, Inside = "Benih" },
	{ X = 143, Z = 168, Yaw = 96, Kind = 4 },
	{ X = -72, Z = -223, Yaw = 131, Kind = 1 },
	{ X = 185, Z = -92, Yaw = 82, Kind = 3 },
	{ X = 47, Z = -108, Yaw = 99, Kind = 4 },
	{ X = 142, Z = 20, Yaw = 205, Kind = 2 },
	{ X = 99, Z = -116, Yaw = 13, Kind = 5 },
	{ X = 59, Z = -154, Yaw = 207, Kind = 1 },
	{ X = -23, Z = -111, Yaw = 294, Kind = 3 },
	{ X = 87, Z = 130, Yaw = 274, Kind = 5 },
	{ X = 165, Z = -197, Yaw = 93, Kind = 2 },
	{ X = 96, Z = 96, Yaw = 230, Kind = 4 },
	{ X = -49, Z = -201, Yaw = 138, Kind = 2 },
	{ X = -63, Z = -2, Yaw = 8, Kind = 1, Inside = "Dapur" },
	{ X = 155, Z = -136, Yaw = 36, Kind = 5 },
	{ X = -115, Z = 10, Yaw = 8, Kind = 4 },
	{ X = 128, Z = -108, Yaw = 298, Kind = 1 },
	{ X = 179, Z = -162, Yaw = 86, Kind = 4 },
	{ X = 180, Z = -53, Yaw = 74, Kind = 5 },
	{ X = 176, Z = 52, Yaw = 18, Kind = 3 },
	{ X = -108, Z = -35, Yaw = 200, Kind = 5 },
	{ X = 152, Z = 117, Yaw = 80, Kind = 2 },
	{ X = 78, Z = 161, Yaw = 255, Kind = 3 },
	{ X = 8, Z = -178, Yaw = 209, Kind = 4 },
	{ X = -46, Z = -169, Yaw = 83, Kind = 1 },
	{ X = -106, Z = -201, Yaw = 180, Kind = 3 },
} :: { Place }

function VillageLayout.Frame(place: Place, y: number?): CFrame
	return CFrame.new(place.X, y or 0, place.Z) * CFrame.Angles(0, math.rad(place.Yaw), 0)
end

-- Titik berdiri di depan pintu sebuah bangunan
function VillageLayout.FrontOf(place: Place, distance: number): Vector3
	return (VillageLayout.Frame(place) * CFrame.new(0, 0, -distance)).Position
end

return VillageLayout
