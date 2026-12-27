--!strict
-- ServerScriptService/Services/MountainTerrain.luau
-- PIJAKAN PEGUNUNGAN: membaca peta ketinggian hasil simulasi erosi (MountainMap1) lalu menuliskannya ke Smooth Terrain.
-- Permukaannya sengaja sedikit di bawah mesh Gunung<n> yang tampil di layar pemain, jadi pemain tetap bisa mendaki
-- dan gunungnya tetap ada walau mesh gagal dibuat. Memakai LeafyGrass, bukan Grass, supaya rumput 3D tidak menembus mesh.

local Workspace = game:GetService("Workspace")
local MapData = require(script.Parent:WaitForChild("MountainMap1")) :: any

local MountainTerrain = {}

local RES = 4
local CHUNK = 128
local BASE_Y = -4

local WIDTH: number = MapData.Width
local HEIGHT: number = MapData.Height
local STEP: number = MapData.Step
local X0: number = MapData.X0
local Z0: number = MapData.Z0

local grid: buffer? = nil

local function decode(): buffer
	local lookup = table.create(256, 0)
	for i = 1, 64 do
		lookup[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
	end
	local out = buffer.create(WIDTH * HEIGHT)
	local at = 0
	local pendingZero = false
	-- Deret nol dipadatkan menjadi pasangan (0, jumlah)
	local function push(value: number)
		if pendingZero then
			at += value
			pendingZero = false
		elseif value == 0 then
			pendingZero = true
		else
			buffer.writeu8(out, at, value)
			at += 1
		end
	end
	for _, text in ipairs(MapData.Data :: { string }) do
		for i = 1, #text, 4 do
			local a, b, c, d = string.byte(text, i, i + 3)
			local v = lookup[a + 1] * 262144 + lookup[b + 1] * 4096 + lookup[c + 1] * 64 + lookup[d + 1]
			push(v // 65536)
			if c ~= 61 then
				push(v // 256 % 256)
			end
			if d ~= 61 then
				push(v % 256)
			end
		end
	end
	return out
end

-- Ketinggian lereng di (x, z); 0 berarti tanah datar
function MountainTerrain.HeightAt(x: number, z: number): number
	local data = grid
	if not data then
		data = decode()
		grid = data
	end
	local cells = data :: buffer
	local gx, gz = (x - X0) / STEP, (z - Z0) / STEP
	local ix, iz = math.floor(gx), math.floor(gz)
	if ix < 0 or iz < 0 or ix >= WIDTH - 1 or iz >= HEIGHT - 1 then
		return 0
	end
	local fx, fz = gx - ix, gz - iz
	local function at(px: number, pz: number): number
		return (buffer.readu8(cells, pz * WIDTH + px) / 255) ^ 2 * MapData.Peak
	end
	return (at(ix, iz) * (1 - fx) + at(ix + 1, iz) * fx) * (1 - fz) + (at(ix, iz + 1) * (1 - fx) + at(ix + 1, iz + 1) * fx) * fz
end

local function writeChunk(terrain: Terrain, x0: number, z0: number)
	local n = CHUNK / RES
	local heights = table.create(n * n, 0)
	local peak = 0
	for ix = 0, n - 1 do
		for iz = 0, n - 1 do
			local h = MountainTerrain.HeightAt(x0 + (ix + 0.5) * RES, z0 + (iz + 0.5) * RES)
			heights[ix * n + iz + 1] = h
			peak = math.max(peak, h)
		end
	end
	if peak < 0.4 then
		return
	end
	local layers = math.ceil((peak - BASE_Y) / RES) + 1
	local region = Region3.new(Vector3.new(x0, BASE_Y, z0), Vector3.new(x0 + CHUNK, BASE_Y + layers * RES, z0 + CHUNK))
	local materials, occupancy = terrain:ReadVoxels(region, RES)
	for ix = 1, n do
		for iz = 1, n do
			local h = heights[(ix - 1) * n + iz]
			if h < 0.4 then
				continue
			end
			local x, z = x0 + (ix - 0.5) * RES, z0 + (iz - 0.5) * RES
			local slope = math.max(
				math.abs(MountainTerrain.HeightAt(x + 6, z) - MountainTerrain.HeightAt(x - 6, z)),
				math.abs(MountainTerrain.HeightAt(x, z + 6) - MountainTerrain.HeightAt(x, z - 6))
			) / 12
			local skin = if slope > 1.45 or h > 215 then Enum.Material.Rock else Enum.Material.LeafyGrass
			for iy = 1, layers do
				local fill = math.clamp((h - (BASE_Y + (iy - 1) * RES)) / RES, 0, 1)
				if fill <= 0 then
					break
				end
				if fill > occupancy[ix][iy][iz] or iy == 1 then
					occupancy[ix][iy][iz] = math.max(fill, occupancy[ix][iy][iz])
					materials[ix][iy][iz] = skin
				end
			end
		end
	end
	terrain:WriteVoxels(region, RES, materials, occupancy)
end

function MountainTerrain.Build()
	local terrain = Workspace.Terrain
	local xEnd, zEnd = X0 + (WIDTH - 1) * STEP, Z0 + (HEIGHT - 1) * STEP
	local clock = os.clock()
	for x = math.floor(X0 / CHUNK) * CHUNK, xEnd, CHUNK do
		for z = math.floor(Z0 / CHUNK) * CHUNK, zEnd, CHUNK do
			writeChunk(terrain, x, z)
			if os.clock() - clock > 0.03 then
				task.wait()
				clock = os.clock()
			end
		end
	end
	grid = nil -- lepaskan memori; dibaca ulang bila diperlukan
end

return MountainTerrain
