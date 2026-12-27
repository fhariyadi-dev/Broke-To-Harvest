--!nonstrict
-- StarterPlayerScripts/Controllers/AnimalController.luau
-- MENAMPILKAN & MENGGERAKKAN SELURUH HEWAN di layar pemain (60 FPS): sapi, kambing, domba, ayam, ikan sungai, & kupu-kupu.
--   * Server hanya mengirim posisi & perilaku ternak; bentuk 3D dan animasinya dibuat di sini.
--   * Tubuh = ruas-ruas mesh bersendi bulat (data di AnimalMesh*.luau), dibuat lewat EditableMesh lalu
--     digerakkan satu per satu, sehingga kaki, leher, dan ekor pasti ikut bergerak di semua perangkat.
--   * Di game yang SUDAH DIPUBLIKASIKAN, aktifkan Experience Settings -> Security -> Allow Mesh / Image APIs.
--     Bila belum aktif, hewan otomatis memakai bentuk sederhana dengan gerakan yang sama.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))

local MeshBaker = require(script.Parent:WaitForChild("MeshBaker"))
local AnimalMotion = require(script.Parent:WaitForChild("AnimalMotion"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local AnimalController = {}

local LIVESTOCK_TAG = "HewanTernak"
local VIEW_DISTANCE = 190 -- lebih jauh dari ini hewan tidak digerakkan (hemat CPU)
local VIEW_DISTANCE_LOW = 80 -- Mode Grafis Ringan
-- Bulu memakai Plaster (tidak mengilap) supaya warna tiap helainya terlihat apa adanya
local MATERIALS = {
	Cow = Enum.Material.Plaster,
	Goat = Enum.Material.Plaster,
	Sheep = Enum.Material.Plaster,
	Chicken = Enum.Material.Plaster,
}

local folder: Folder
local species: { [string]: any } = {}
local animals: { any } = {}
local started = false

-- ===== Membaca data model =====
local B64 = table.create(256, 0)
for i = 1, 64 do
	B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
end

local function decode(chunks: { string }): buffer
	local text = table.concat(chunks)
	local n = #text
	local out = buffer.create(n // 4 * 3)
	local at = 0
	for i = 1, n, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local v = B64[a + 1] * 262144 + B64[b + 1] * 4096 + B64[c + 1] * 64 + B64[d + 1]
		buffer.writeu8(out, at, v // 65536)
		buffer.writeu8(out, at + 1, v // 256 % 256)
		buffer.writeu8(out, at + 2, v % 256)
		at += 3
	end
	return out
end

-- Bangun satu ruas tubuh (mesh tertutup) dari data biner mulai byte `base`.
local function buildSegment(seg: any, raw: buffer, base: number, variant: number, variantCount: number): MeshPart
	return MeshBaker.Build(function(em: any)
		local n = seg.V
		local oNormal, oColor = base + n * 6, base + n * 9 + (variant - 1) * n * 3
		local oTri = base + n * 9 + variantCount * n * 3
		local scale = seg.S / 32767
		local vertexIds, normalIds, colorIds = table.create(n), table.create(n), table.create(n)
		for i = 0, n - 1 do
			local p, q, r = base + i * 6, oNormal + i * 3, oColor + i * 3
			vertexIds[i + 1] = em:AddVertex(Vector3.new(buffer.readi16(raw, p), buffer.readi16(raw, p + 2), buffer.readi16(raw, p + 4)) * scale)
			local normal = Vector3.new(buffer.readi8(raw, q), buffer.readi8(raw, q + 1), buffer.readi8(raw, q + 2))
			normalIds[i + 1] = em:AddNormal(if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis)
			colorIds[i + 1] = em:AddColor(Color3.fromRGB(buffer.readu8(raw, r), buffer.readu8(raw, r + 1), buffer.readu8(raw, r + 2)), 1)
		end
		for i = 0, seg.T - 1 do
			local p = oTri + i * 6
			local a, b, c = buffer.readu16(raw, p) + 1, buffer.readu16(raw, p + 2) + 1, buffer.readu16(raw, p + 4) + 1
			local face = em:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
			em:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
			em:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
		end
	end)
end

local function preparePart(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
end

local function loadSpecies(kind: string)
	local data = require(script.Parent:WaitForChild("AnimalMesh" .. kind))
	local info = { Data = data, Templates = {}, Ready = false }
	species[kind] = info
	local ok, err = pcall(function()
		local chunks = data.Data
		for k = 2, data.FileCount or 1 do
			local more = require(script.Parent:WaitForChild("AnimalMesh" .. kind .. tostring(k)))
			table.move(more.Data, 1, #more.Data, #chunks + 1, chunks)
			more.Data = nil
		end
		local raw = decode(chunks)
		for v = 1, data.VariantCount do
			local parts, base = {}, 0
			for i, seg in ipairs(data.Segments) do
				local part = buildSegment(seg, raw, base, v, data.VariantCount)
				base += seg.V * 9 + data.VariantCount * seg.V * 3 + seg.T * 6
				preparePart(part)
				part.Name = data.Bones[seg.Bone].Name
				part.Color = Color3.new(1, 1, 1)
				part.Material = MATERIALS[kind] or Enum.Material.SmoothPlastic
				pcall(function()
					(part :: any).DoubleSided = true -- helai bulu & sayap terlihat dari dua sisi
				end)
				part.CastShadow = kind ~= "Fish" and kind ~= "Butterfly"
				parts[i] = part
				if i % 3 == 0 then
					task.wait() -- cicil supaya game tidak tersendat saat memuat
				end
			end
			info.Templates[v] = parts
		end
	end)
	info.Ready = ok
	data.Data = nil -- lepaskan memori teks mentah
	if not ok then
		warn("[AnimalController] Mesh " .. kind .. " memakai bentuk cadangan: " .. tostring(err))
	end
end

-- ===== Satu ekor hewan =====
local function createAnimal(kind: string, variant: number, seed: number, scale: number, tint: Color3?): any
	local info = species[kind]
	local a = {
		Kind = kind, Seed = seed, Scale = scale, Skin = {}, Pieces = {},
		Motion = AnimalMotion.new(kind, info.Data.Bones, seed),
	}
	variant = (variant - 1) % info.Data.VariantCount + 1
	local model = Instance.new("Model")
	model.Name = kind
	if info.Ready then
		for i, template in ipairs(info.Templates[variant]) do
			local seg = info.Data.Segments[i]
			local part = template:Clone()
			part.Size *= scale
			if tint then
				part.Color = tint
			end
			part.Parent = model
			table.insert(a.Pieces, { Part = part, Bone = seg.Bone, Offset = CFrame.new(seg.C) })
		end
	else
		for _, f in ipairs(info.Data.Fallback) do
			local p = Instance.new("Part")
			preparePart(p)
			p.CastShadow = false
			p.Size = f[3] * scale
			p.Color = f[7][variant]
			if tint and f[1] ~= 1 then
				p.Color = tint
			end
			p.Material = MATERIALS[kind] or Enum.Material.SmoothPlastic
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			p.Parent = model
			table.insert(a.Pieces, { Part = p, Bone = f[1], Offset = CFrame.fromMatrix(f[2], f[4], f[5], f[6]) })
		end
	end
	model.Parent = folder
	a.Body = model
	return a
end

-- Terapkan hasil AnimalMotion: tiap ruas tubuh dipindah langsung ke posisinya (tidak bergantung pada tulang mesh).
-- `root` = titik tanah di bawah badan, menghadap -Z.
local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
local function applyPose(a: any, root: CFrame)
	local k = a.Scale
	for _, piece in ipairs(a.Pieces) do
		local m = a.Skin[piece.Bone] * piece.Offset
		table.insert(moveParts, piece.Part)
		table.insert(moveFrames, root * ((m - m.Position) + m.Position * k))
	end
end
local function flushPoses()
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

-- Tinggi permukaan yang benar-benar terlihat di bawah hewan, supaya telapaknya tidak pernah tenggelam
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
local groundListReady = false
local function measureGround(at: Vector3): number?
	if not groundListReady then
		local list: { Instance } = { Workspace.Terrain }
		for _, floor in ipairs(CollectionService:GetTagged("LantaiKandang")) do
			table.insert(list, floor)
			groundListReady = true
		end
		groundParams.FilterDescendantsInstances = list
	end
	local hit = Workspace:Raycast(at + Vector3.new(0, 8, 0), Vector3.new(0, -20, 0), groundParams)
	return if hit then hit.Position.Y else nil
end

local function wrapAngle(x: number): number
	return (x + math.pi) % (2 * math.pi) - math.pi
end

-- ===== Ternak (posisi dari server) =====
local function addLivestock(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local anchor = model.PrimaryPart or model:WaitForChild("Anchor", 10)
	local kind = model:GetAttribute("Species")
	if not anchor or not species[kind] then
		return
	end
	local a = createAnimal(kind, model:GetAttribute("Variant") or 1, model:GetAttribute("Seed") or 1, model:GetAttribute("BodyScale") or 1)
	a.Model, a.Anchor = model, anchor
	a.GroundOffset = model:GetAttribute("GroundOffset") or 0
	local cf = anchor.CFrame
	a.Pos, a.PosFast = cf.Position, cf.Position
	local look = cf.LookVector
	a.Yaw = math.atan2(-look.X, -look.Z)
	a.YawFast = a.Yaw
	a.SpeedNow, a.Happy, a.PetCount = 0, 0, model:GetAttribute("PetCount") or 0
	table.insert(animals, a)
end

local function stepLivestock(a: any, dt: number): CFrame
	-- Dua tahap penghalusan: kiriman server yang putus-putus menjadi lintasan mulus
	local cf = a.Anchor.CFrame
	local k = 1 - math.exp(-11 * dt)
	a.PosFast = a.PosFast:Lerp(cf.Position, k)
	local before = a.Pos
	a.Pos = a.Pos:Lerp(a.PosFast, k)
	local look = cf.LookVector
	a.YawFast += wrapAngle(math.atan2(-look.X, -look.Z) - a.YawFast) * k
	local yawStep = wrapAngle(a.YawFast - a.Yaw) * k
	a.Yaw += yawStep

	local moved = a.Pos - before
	local speed = math.sqrt(moved.X * moved.X + moved.Z * moved.Z) / dt / a.Scale
	a.SpeedNow += (speed - a.SpeedNow) * (1 - math.exp(-12 * dt))

	local pets = a.Model:GetAttribute("PetCount") or 0
	if pets ~= a.PetCount then
		a.PetCount = pets
		a.Happy, a.LookFor = 1, 4.2
	end
	a.Happy = math.max(0, a.Happy - dt / 3.5)
	local lookYaw = nil
	if a.LookFor and a.LookFor > 0 then
		a.LookFor -= dt
		local char = Players.LocalPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root then
			local d = root.Position - a.Pos
			lookYaw = wrapAngle(math.atan2(-d.X, -d.Z) - a.Yaw)
		end
	end
	AnimalMotion.step(a.Motion, dt, {
		Speed = a.SpeedNow, YawRate = yawStep / dt, Mode = a.Model:GetAttribute("Mode") or "Idle", LookYaw = lookYaw, Happy = a.Happy,
	}, a.Skin)
	local floorY = a.Pos.Y - a.GroundOffset
	local waitLeft: number = a.GroundWait or 0
	a.GroundWait = waitLeft - dt
	if waitLeft <= dt then
		a.GroundWait = 0.2
		a.GroundGoal = math.max(measureGround(a.Pos) or floorY, floorY)
	end
	local ground: number = a.GroundNow or a.GroundGoal
	a.GroundNow = ground + (a.GroundGoal - ground) * (1 - math.exp(-9 * dt))
	return CFrame.new(a.Pos.X, a.GroundNow, a.Pos.Z) * CFrame.Angles(0, a.Yaw, 0)
end

-- ===== Ikan sungai & kupu-kupu (sepenuhnya di sisi pemain) =====
local function addFish()
	local specs = {}
	-- Sungai Selatan & Sungai Barat: ikan mengikuti kelokan aliran
	for x = -320, 320, 20 do
		local n = math.abs(x)
		table.insert(specs, { Vector3.new(x, -2.45 - (n % 5) * 0.16, VillageLayout.SouthRiverZ(x) + (((x * 7) % 9) - 4) * 0.6), 15 + n % 7, 7.8 + n % 3, 0.46 + (n % 5) * 0.05, x % 40 == 0, 0.96 + (n % 4) * 0.10 })
	end
	for z = -280, 340, 20 do
		local n = math.abs(z)
		table.insert(specs, { Vector3.new(VillageLayout.WestRiverX(z) + (((z * 5) % 7) - 3) * 0.6, -2.45 - (n % 5) * 0.16, z), 6.4 + (n % 3) * 0.5, 15 + n % 6, 0.48 + (n % 5) * 0.05, z % 40 == 0, 0.96 + (n % 4) * 0.10 })
	end
	-- Kolam air mancur Alun-alun
	for i = 1, 6 do
		table.insert(specs, { Vector3.new(VillageLayout.Plaza.X, 2.5 + (i % 3) * 0.04, VillageLayout.Plaza.Z), 3.1 + (i % 4) * 0.45, 3.1 + (i % 4) * 0.45, 0.74 + (i % 3) * 0.10, false, 0.54 + (i % 3) * 0.04 })
	end
	for i, s in ipairs(specs) do
		local a = createAnimal("Fish", i, i, s[6])
		a.Path = { Center = s[1], RadX = s[2], RadZ = s[3], Speed = s[4] * 0.8, Figure8 = s[5], Dir = if i % 2 == 0 then 1 else -1 }
		a.U = i * 1.37
		a.Pos = s[1]
		table.insert(animals, a)
	end
end

local function fishAt(p: any, u: number, seed: number): Vector3
	local z = if p.Figure8 then math.sin(u * 2) * p.RadZ * 0.65 else math.sin(u) * p.RadZ
	return p.Center + Vector3.new(math.cos(u) * p.RadX, math.sin(u * 1.7 + seed) * 0.12, z)
end

local function stepFish(a: any, dt: number, now: number): CFrame
	local p = a.Path
	-- Ikan sesekali melaju lalu meluncur pelan, bukan berputar dengan kecepatan tetap
	local pace = 0.75 + 0.45 * math.noise(now * 0.35, a.Seed * 3.1) * 2
	a.U += p.Dir * p.Speed * math.max(0.25, pace) * dt
	local pos = fishAt(p, a.U, a.Seed)
	local ahead = fishAt(p, a.U + p.Dir * 0.06, a.Seed)
	local speed = (pos - a.Pos).Magnitude / dt
	a.Pos = pos
	local d = ahead - pos
	local yaw = math.atan2(-d.X, -d.Z)
	local turn = if a.Yaw then wrapAngle(yaw - a.Yaw) / dt else 0
	a.Yaw = yaw
	AnimalMotion.step(a.Motion, dt, { Speed = math.min(speed, 14), YawRate = turn, Mode = "Walk", Happy = 0 }, a.Skin)
	return CFrame.new(pos) * CFrame.Angles(math.clamp(d.Y * 0.5, -0.2, 0.2), yaw, math.clamp(turn, -1, 1) * 0.14)
end

local function addButterflies()
	local specs = {
		{ Vector3.new(-46, 3.6, 54), Color3.fromRGB(252, 206, 78) },
		{ Vector3.new(-58, 4.0, 42), Color3.fromRGB(122, 218, 252) },
		{ Vector3.new(44, 3.8, 36), Color3.fromRGB(252, 148, 178) },
		{ Vector3.new(54, 3.5, 76), Color3.fromRGB(255, 226, 118) },
		{ Vector3.new(26, 4.2, -26), Color3.fromRGB(168, 236, 142) },
		{ Vector3.new(-26, 3.9, -58), Color3.fromRGB(252, 184, 96) },
		{ Vector3.new(-92, 3.8, 86), Color3.fromRGB(244, 166, 248) },
		{ Vector3.new(112, 3.7, 12), Color3.fromRGB(255, 212, 92) },
	}
	for i, s in ipairs(specs) do
		local a = createAnimal("Butterfly", 1, i, 1, s[2])
		a.Home, a.Pos = s[1], s[1]
		table.insert(animals, a)
	end
end

local function stepButterfly(a: any, dt: number, now: number): CFrame
	-- Terbang melayang tak beraturan di sekitar bunga
	local t, s = now * 0.26, a.Seed * 5.3
	local target = a.Home + Vector3.new(math.noise(t, s) * 13, math.noise(t * 1.6, s + 4) * 2.4 + math.sin(now * 5 + s) * 0.10, math.noise(t, s + 9) * 13)
	local d = target - a.Pos
	a.Pos = target
	if math.abs(d.X) + math.abs(d.Z) > 1e-4 then
		local yaw = math.atan2(-d.X, -d.Z)
		a.Yaw = (a.Yaw or yaw) + wrapAngle(yaw - (a.Yaw or yaw)) * (1 - math.exp(-5 * dt))
	end
	AnimalMotion.step(a.Motion, dt, { Speed = 0, YawRate = 0, Mode = "Idle", Happy = 0 }, a.Skin)
	return CFrame.new(a.Pos) * CFrame.Angles(0, a.Yaw or 0, 0) * CFrame.Angles(0.15, 0, math.noise(t * 3, s + 2) * 0.5)
end

local function onRender(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 15)
	local now = os.clock()
	local eye = cam.CFrame.Position
	local limit = if WeatherVFXController.IsLowGraphics() then VIEW_DISTANCE_LOW else VIEW_DISTANCE
	for i = #animals, 1, -1 do
		local a = animals[i]
		if a.Model and not a.Model.Parent then
			a.Body:Destroy()
			table.remove(animals, i)
			continue
		end
		local at = if a.Anchor then a.Anchor.Position elseif a.Path then a.Path.Center else a.Home
		-- Tiap hewan minimal dipasang sekali di tempatnya, walau sedang jauh dari kamera
		if a.Placed and (at - eye).Magnitude > limit then
			a.Asleep = true
			continue
		end
		if a.Asleep and a.Anchor then
			a.Pos, a.PosFast = at, at -- jangan meluncur jauh setelah lama tidak terlihat
		end
		a.Asleep = false
		a.Placed = true
		local root = if a.Anchor then stepLivestock(a, dt) elseif a.Path then stepFish(a, dt, now) else stepButterfly(a, dt, now)
		applyPose(a, root)
	end
	flushPoses()
end

-- Ikan lepas untuk adegan memancing. `Update` dipanggil tiap frame oleh pemakainya.
function AnimalController.SpawnFish(variant: number, scale: number, tint: Color3?): any
	if not species.Fish or not species.Fish.Ready then
		return nil
	end
	local a = createAnimal("Fish", variant, variant, scale, tint)
	return {
		Update = function(cf: CFrame, dt: number, speed: number, turn: number)
			AnimalMotion.step(a.Motion, dt, { Speed = speed, YawRate = turn, Mode = "Walk", Happy = 0 }, a.Skin)
			applyPose(a, cf)
			flushPoses()
		end,
		Destroy = function()
			a.Body:Destroy()
		end,
	}
end

function AnimalController.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		folder = Instance.new("Folder")
		folder.Name = "HewanKlien"
		folder.Parent = Workspace
		-- Dahulukan model di sekitar pemain (lihat ModelController); hewan menyusul
		local waited = os.clock()
		while Players.LocalPlayer:GetAttribute("ModelReady") ~= true and os.clock() - waited < 25 do
			task.wait(0.25)
		end
		for _, kind in ipairs({ "Cow", "Goat", "Sheep", "Chicken", "Butterfly", "Fish" }) do
			loadSpecies(kind)
		end
		for _, model in ipairs(CollectionService:GetTagged(LIVESTOCK_TAG)) do
			task.spawn(addLivestock, model)
		end
		CollectionService:GetInstanceAddedSignal(LIVESTOCK_TAG):Connect(addLivestock)
		addButterflies()
		addFish()
		RunService.RenderStepped:Connect(onRender)
	end)
end

return AnimalController
