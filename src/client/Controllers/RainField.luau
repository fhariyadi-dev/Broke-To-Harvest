--!strict
-- StarterPlayerScripts/Controllers/RainField.luau
-- HUJAN YANG BERHENTI DI ATAP. Langit di sekitar kamera dibagi menjadi petak-petak kecil. Tiap petak mencari
-- permukaan teratas di bawahnya (atap, kaca rumah kaca, atau tanah), lalu butir hujannya hilang tepat di sana.
-- Jadi di dalam ruangan tetap kering, sementara hujan di luar jendela tetap terlihat.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local RainField = {}

local CELL = 6 -- lebar satu petak (stud)
local COUNT = 9 -- petak per sisi: 9 x 6 = 54 stud
local DROP_HEIGHT = 15 -- tinggi awal butir di atas kamera; cukup di luar pandangan, tetapi butirnya sempat melintas di depan mata
local PROBE_HEIGHT = 90
local FALL_SPEED = 60 -- semua butir sama cepat, supaya semuanya benar-benar sampai ke tanah
local ALIVE_LIFE = 0.42 -- waktu jatuh saat kamera dekat tanah; dipakai menjaga jumlah butir tetap sama saat kamera tinggi
-- Butir per detik tiap petak menurut jaraknya dari kamera (petak terdekat paling rapat)
local RATE_BY_RING = { [0] = 50, 50, 34, 20, 20 }
local TOTAL_SPLASH = 160
local CACHE_SECONDS = 12

type Tile = { Drop: Part, DropEmitter: ParticleEmitter, Splash: Part, SplashEmitter: ParticleEmitter, X: number, Z: number, Y: number, Top: number, Center: number, Ring: number }

local tiles: { Tile } = {}
local folder: Folder? = nil
local isOn = false
local heights: { [string]: number } = {}
local cacheAge = 0
local refreshAt = 0
-- Layar sentuh memakai butir lebih sedikit
local density = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 0.6 else 1
local probeTop = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

local function makeAnchor(name: string, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function build()
	local root = Instance.new("Folder")
	root.Name = "ClientRainField"
	root.Parent = Workspace
	folder = root
	for _ = 1, COUNT * COUNT do
		local drop = makeAnchor("RainTile", Vector3.new(CELL, 0.5, CELL), root)
		local e = Instance.new("ParticleEmitter")
		e.Name = "RainDrops"
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Color = ColorSequence.new(Color3.fromRGB(224, 240, 255))
		e.LightEmission = 0.30
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(0.2, 0.16),
			NumberSequenceKeypoint.new(1, 0.16),
		})
		e.Size = NumberSequence.new(0.24, 0.22)
		e.Squash = NumberSequence.new(-2.4)
		e.Rate = RATE_BY_RING[4]
		e.Speed = NumberRange.new(FALL_SPEED)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.SpreadAngle = Vector2.new(0, 0)
		e.Enabled = false
		e.Parent = drop

		local splash = makeAnchor("RainSplashTile", Vector3.new(CELL, 0.2, CELL), root)
		local s = Instance.new("ParticleEmitter")
		s.Name = "RainSplash"
		s.Color = ColorSequence.new(Color3.fromRGB(214, 234, 250))
		s.LightEmission = 0.2
		s.Transparency = NumberSequence.new(0.45, 1)
		s.Size = NumberSequence.new(0.12, 0.45)
		s.Lifetime = NumberRange.new(0.18, 0.34)
		s.Rate = TOTAL_SPLASH / (COUNT * COUNT)
		s.Speed = NumberRange.new(2.5, 5.5)
		s.EmissionDirection = Enum.NormalId.Top
		s.SpreadAngle = Vector2.new(45, 45)
		s.Acceleration = Vector3.new(0, -18, 0)
		s.Enabled = false
		s.Parent = splash
		table.insert(tiles, { Drop = drop, DropEmitter = e, Splash = splash, SplashEmitter = s, X = math.huge, Z = math.huge, Y = math.huge, Top = 0, Center = 0, Ring = -1 })
	end
end

-- Benda tak terlihat (penahan, penampung efek) tidak menahan hujan, kecuali lembaran penahan di bawah atap bangunan
local function letsRainThrough(part: Instance): boolean
	if not part:IsA("BasePart") or part.Transparency < 0.95 then
		return false
	end
	local name = part.Name
	return not (string.find(name, "Atap") or string.find(name, "Plafon") or string.find(name, "Kanopi") or string.find(name, "Roof"))
end

local function castSolid(from: Vector3, dir: Vector3): RaycastResult?
	for _ = 1, 12 do
		local hit = Workspace:Raycast(from, dir, params)
		if not hit or not letsRainThrough(hit.Instance) then
			return hit
		end
		params:AddToFilter(hit.Instance) -- diingat, jadi tidak perlu ditembus dua kali
	end
	return nil
end

-- Tinggi permukaan teratas di satu titik; hasilnya diingat sebentar supaya hemat raycast
local function surfaceAt(x: number, z: number): number
	local key = x .. "," .. z
	local known = heights[key]
	if known then
		return known
	end
	local hit = castSolid(Vector3.new(x, probeTop, z), Vector3.new(0, -400, 0))
	local y = if hit then hit.Position.Y else probeTop - 400
	heights[key] = y
	return y
end

function RainField.SetEnabled(on: boolean)
	isOn = on
	if on and not folder then
		build()
	end
	if not on then
		for _, t in ipairs(tiles) do
			t.DropEmitter.Enabled = false
			t.SplashEmitter.Enabled = false
			t.X = math.huge -- dihitung ulang saat hujan berikutnya
		end
		table.clear(heights)
	end
end

function RainField.Update(camPos: Vector3, footY: number, dt: number)
	if not isOn then
		return
	end
	cacheAge += dt
	-- Tinggi permukaan diperiksa ulang satu petak setiap kali, bukan semuanya sekaligus: dulu ratusan sinar ditembakkan
	-- dalam satu frame tiap 12 detik, sehingga hujannya tersendat dan berkedip.
	do
		refreshAt = refreshAt % #tiles + 1
		local t = tiles[refreshAt]
		if t.X ~= math.huge then
			local x0, z0 = t.X * CELL, t.Z * CELL
			for _, key in ipairs({ { x0 + CELL / 2, z0 + CELL / 2 }, { x0, z0 }, { x0 + CELL, z0 }, { x0, z0 + CELL }, { x0 + CELL, z0 + CELL } }) do
				heights[key[1] .. "," .. key[2]] = nil
			end
			t.X = math.huge
		end
	end
	local far = math.abs(camPos.Y + PROBE_HEIGHT - probeTop) > 30
	if cacheAge > CACHE_SECONDS or far then
		cacheAge = 0
		if far then
			table.clear(heights)
			for _, t in ipairs(tiles) do
				t.X = math.huge
			end
			probeTop = camPos.Y + PROBE_HEIGHT
		end
		local ignore: { Instance } = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then
				table.insert(ignore, plr.Character)
			end
		end
		params.FilterDescendantsInstances = ignore
	end

	local spawnY = camPos.Y + DROP_HEIGHT
	local baseX, baseZ = math.floor(camPos.X / CELL) - (COUNT - 1) / 2, math.floor(camPos.Z / CELL) - (COUNT - 1) / 2
	for i = 0, COUNT - 1 do
		for j = 0, COUNT - 1 do
			local cx, cz = baseX + i, baseZ + j
			-- Petak menempel pada dunia; saat kamera berjalan hanya petak di tepi yang berpindah
			local t = tiles[(cx % COUNT) * COUNT + (cz % COUNT) + 1]
			local moved = t.X ~= cx or t.Z ~= cz
			local ring = math.max(math.abs(i - (COUNT - 1) / 2), math.abs(j - (COUNT - 1) / 2))
			if moved then
				t.X, t.Z = cx, cz
				local x0, z0 = cx * CELL, cz * CELL
				t.Center = surfaceAt(x0 + CELL / 2, z0 + CELL / 2)
				-- Ambil titik tertinggi dari tengah dan keempat sudut, supaya tepi atap tidak bocor
				t.Top = math.max(t.Center, surfaceAt(x0, z0), surfaceAt(x0 + CELL, z0), surfaceAt(x0, z0 + CELL), surfaceAt(x0 + CELL, z0 + CELL))
				t.Splash.CFrame = CFrame.new(x0 + CELL / 2, t.Center + 0.15, z0 + CELL / 2)
			end
			if moved or t.Ring ~= ring or math.abs(t.Y - spawnY) > 0.75 then
				t.Ring = ring
				t.Y = spawnY
				t.Drop.CFrame = CFrame.new((cx + 0.5) * CELL, spawnY, (cz + 0.5) * CELL)
				local fall = spawnY - t.Top
				t.DropEmitter.Enabled = fall > 3
				t.DropEmitter.Rate = RATE_BY_RING[ring] * math.clamp(ALIVE_LIFE * FALL_SPEED / math.max(fall, 1), 0.4, 1.2) * density
				if fall > 3 then
					local life = math.min(fall / FALL_SPEED, 1.1)
					t.DropEmitter.Lifetime = NumberRange.new(life)
				end
				t.SplashEmitter.Enabled = math.abs(t.Center - footY) < 26 and t.Center < spawnY
			end
		end
	end
end

-- true bila ada atap di atas titik ini. Tubuh, topi, dan alat pemain sendiri selalu dilewati: karakter yang baru muncul
-- belum tercatat di daftar abaian hujan, dan dulu rambutnya sendiri dikira atap sehingga suara hujannya hampir hilang.
local shelterParams = RaycastParams.new()
shelterParams.FilterType = Enum.RaycastFilterType.Exclude
shelterParams.IgnoreWater = true
function RainField.IsSheltered(pos: Vector3): boolean
	local ignore: { Instance } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(ignore, plr.Character)
		end
	end
	shelterParams.FilterDescendantsInstances = ignore
	-- Harus tertutup di beberapa titik: ranting, papan, atau lampu di atas kepala belum dianggap atap
	local covered = 0
	for _, offset in ipairs({ Vector3.zero, Vector3.new(1.4, 0, 0), Vector3.new(-1.4, 0, 0), Vector3.new(0, 0, 1.4), Vector3.new(0, 0, -1.4) }) do
		for _ = 1, 10 do
			local hit = Workspace:Raycast(pos + offset + Vector3.new(0, 1.2, 0), Vector3.new(0, 45, 0), shelterParams)
			if not hit then
				break
			elseif not letsRainThrough(hit.Instance) then
				covered += 1
				break
			end
			shelterParams:AddToFilter(hit.Instance)
		end
	end
	return covered >= 4
end

return RainField
