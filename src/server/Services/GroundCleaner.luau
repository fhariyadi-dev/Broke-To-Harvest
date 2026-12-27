--!strict
-- ServerScriptService/Services/GroundCleaner.luau
-- RUMPUT TIDAK MENEMBUS BANGUNAN: rumput 3D tumbuh dari tanah bermaterial Grass, dan menembus lantai mana pun yang
-- berdiri di atasnya. Setelah peta selesai dibangun, tanah di bawah setiap lantai, teras, tiang, pagar, dan perabot
-- diganti menjadi tanah padat. Air, pasir, dan batu tidak ikut berubah karena hanya material Grass yang diganti.

local Workspace = game:GetService("Workspace")

local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))

local GroundCleaner = {}

local CELL = 4 -- ukuran satu kotak tanah Roblox
local MAX_SIZE = 90 -- lebih besar dari ini = tembok batas peta, dilewati
local SKIP = { "Trunk", "Batas", "Jembatan", "Bridge", "Daun", "Awan", "Kabut", "Mist", "Gunung", "Ridge" }

-- Kotak-kotak tanah yang tertutup benda ini. Kunci = "baris" lalu daftar kolom.
function GroundCleaner.CellsUnder(cf: CFrame, size: Vector3, margin: number): { { number } }
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	-- Setengah lebar bayangan benda di sumbu X & Z dunia
	local hx = (math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z) / 2 + margin
	local hz = (math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z) / 2 + margin
	local upright = math.abs(u.Y) > 0.9
	local list = {}
	for cx = math.floor((cf.X - hx) / CELL), math.floor((cf.X + hx) / CELL) do
		for cz = math.floor((cf.Z - hz) / CELL), math.floor((cf.Z + hz) / CELL) do
			local keep = true
			if upright then
				-- Benda serong: lewati kotak di sudut luar yang sebenarnya tidak tertutup
				local dx, dz = (cx + 0.5) * CELL - cf.X, (cz + 0.5) * CELL - cf.Z
				local flatR, flatL = Vector3.new(r.X, 0, r.Z).Unit, Vector3.new(l.X, 0, l.Z).Unit
				keep = math.abs(dx * flatR.X + dz * flatR.Z) <= size.X / 2 + margin + CELL * 0.7
					and math.abs(dx * flatL.X + dz * flatL.Z) <= size.Z / 2 + margin + CELL * 0.7
			end
			if keep then
				table.insert(list, { cx, cz })
			end
		end
	end
	return list
end

local function wanted(part: BasePart): (boolean, number)
	if not part.Anchored or part.Name == "TitikModelDetail" then
		return false, 0
	end
	for _, word in ipairs(SKIP) do
		if string.find(part.Name, word, 1, true) then
			return false, 0
		end
	end
	local size, cf = part.Size, part.CFrame
	if math.max(size.X, size.Y, size.Z) > MAX_SIZE then
		return false, 0
	end
	local tall = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
	local ground = TerrainBuilder.GetGroundY(cf.X, cf.Z)
	if cf.Y - tall > ground + 2.2 or cf.Y + tall < ground - 0.3 then
		return false, 0
	end
	local wide = math.max(size.X, size.Z)
	if wide < 0.9 then
		return false, 0
	end
	-- Lantai & bangunan butuh jarak lebih lebar daripada benda kecil
	return true, if wide > 8 then 2.4 elseif wide > 3 then 1.4 else 0.4
end

function GroundCleaner.Run(root: Instance)
	local rows: { [number]: { [number]: { number } } } = {} -- [cz][cx] = { tinggi tanah }
	for index, item in ipairs(root:GetDescendants()) do
		if item:IsA("BasePart") then
			local ok, margin = wanted(item)
			if ok then
				local ground = TerrainBuilder.GetGroundY(item.Position.X, item.Position.Z)
				for _, cell in ipairs(GroundCleaner.CellsUnder(item.CFrame, item.Size, margin)) do
					local row = rows[cell[2]]
					if not row then
						row = {}
						rows[cell[2]] = row
					end
					local old = row[cell[1]]
					row[cell[1]] = { if old then math.min(old[1], ground) else ground, if old then math.max(old[2], ground) else ground }
				end
			end
		end
		if index % 1500 == 0 then
			task.wait()
		end
	end

	local terrain = Workspace.Terrain
	local count = 0
	for cz, row in pairs(rows) do
		local columns = {}
		for cx in pairs(row) do
			table.insert(columns, cx)
		end
		table.sort(columns)
		local i = 1
		while i <= #columns do
			-- Gabungkan kotak yang berderet menjadi satu perintah
			local first, last = columns[i], columns[i]
			local low, high = row[first][1], row[first][2]
			while columns[i + 1] == last + 1 do
				i += 1
				last = columns[i]
				low, high = math.min(low, row[last][1]), math.max(high, row[last][2])
			end
			local y0, y1 = math.floor((low - 5) / CELL) * CELL, math.ceil((high + 3) / CELL) * CELL
			terrain:ReplaceMaterial(
				Region3.new(Vector3.new(first * CELL, y0, cz * CELL), Vector3.new((last + 1) * CELL, y1, (cz + 1) * CELL)),
				CELL, Enum.Material.Grass, Enum.Material.Ground
			)
			count += last - first + 1
			i += 1
		end
	end
	return count
end

return GroundCleaner
