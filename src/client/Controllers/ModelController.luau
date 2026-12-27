--!nonstrict
-- StarterPlayerScripts/Controllers/ModelController.luau
-- MENAMPILKAN MODEL 3D DETAIL di layar pemain: maskot TANIRO (model Meshy), bangku taman, serta isi kebun riset
-- (tanaman, pohon buah, laboratorium, rumah kaca, meja catatan, alat uji pH, & spesimen daun).
--   * Server hanya menaruh titik penanda (tag "ModelDetail") + tabrakan + tempat duduk; bentuknya dibuat di sini.
--   * Data bentuk ada di <Nama>Mesh*.luau. Depan model = -Z, telapak kaki di Y = 0.
--   * Tanaman & pohon punya beberapa versi: <Nama>Dekat (rinci), <Nama> (ringan), <Nama>Jauh (jauh), dan <Nama>Siluet
--     (sangat jauh, pohon saja). Pegunungan & rumpun hutan (ForestController) memakai aturan yang sama lewat AddStatic.
--   * Atribut titik penanda: Model, Cadangan, Skala (angka, opsional), Warna (Color3 untuk daun, opsional),
--     WarnaSemua (Color3 untuk seluruh model, opsional, boleh diubah kapan saja).
--   * Di game yang SUDAH DIPUBLIKASIKAN, aktifkan Experience Settings -> Security -> Allow Mesh / Image APIs.
--     Bila belum aktif, otomatis dipakai model cadangan dari ReplicatedStorage/ModelCadangan.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local MeshBaker = require(script.Parent:WaitForChild("MeshBaker"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local ModelController = {}

local TAG = "ModelDetail"
local ANIMATE_DISTANCE = 170
local LOW_GRAPHICS = 0.5 -- Mode Grafis Ringan: jarak tampil dipotong setengah & versi rinci tidak dipakai
local UNLOAD_DISTANCE = 900 -- model kebun riset dilepas dari memori setelah pemain pulang ke desa

-- Far = jarak tampil, Near = jarak pergantian ke versi <Nama>Dekat, Mid = jarak pergantian ke versi <Nama>Jauh, Sil = ke versi <Nama>Siluet, Late = dimuat paling akhir tanpa menahan layar muat, Always = dimuat sejak awal & tidak pernah dilepas
type Rule = { Far: number, Near: number?, Mid: number?, Sil: number?, Late: boolean?, Always: boolean?, Shared: boolean?, Tree: boolean? }
local RULES: { [string]: Rule } = {
	Taniro = { Far = 330, Always = true },
	Bangku = { Far = 330, Always = true },
	LabRinci = { Far = 330 },
	RumahKacaRinci = { Far = 330 },
	PosCatatan = { Far = 330 },
	GubukTua = { Far = 330 },
	GubukLumut = { Far = 220 },
	GapuraDesa = { Far = 480 },
	KandangSapi = { Far = 300 },
	KandangKambing = { Far = 300 },
	KandangDomba = { Far = 300 },
	KandangAyam = { Far = 300 },
	-- Rumah warga: versi Jauh memakai susunan, warna, dan jumlah genteng yang sama, hanya lengkungnya lebih sederhana
	RumahWarga1 = { Far = 410, Mid = 80 },
	RumahWarga2 = { Far = 410, Mid = 80 },
	RumahWarga3 = { Far = 410, Mid = 80 },
	RumahWarga4 = { Far = 410, Mid = 80 },
	RumahWarga5 = { Far = 410, Mid = 80 },
	RumahWarga1Buka = { Far = 410, Mid = 80 },
	RumahWarga2Buka = { Far = 410, Mid = 80 },
	RumahWarga5Buka = { Far = 410, Mid = 80 },
	IsiDapur = { Far = 75 },
	IsiAnyam = { Far = 75 },
	IsiBaca = { Far = 75 },
	IsiBenih = { Far = 75 },
	TungkuLuar = { Far = 170, Shared = true },
	TumpukKotoran = { Far = 120, Shared = true },
	SarangTelur = { Far = 110, Shared = true },
	EmberSusu = { Far = 110, Shared = true },
	PakanRumput = { Far = 120, Shared = true },
	PakanDedak = { Far = 110, Shared = true },
	RumpunGajah = { Far = 220, Shared = true },
	SampahSaluran = { Far = 160, Shared = true },
	PapanBocor = { Far = 160, Shared = true },
	PintuAirRusak = { Far = 160, Shared = true },
	LembarCatatan = { Far = 120, Shared = true },
	RumpunTarum = { Far = 170, Shared = true },
	KincirRumah = { Far = 420 },
	BakPohon = { Far = 240 },
	PagarBambu = { Far = 170, Shared = true },
	JemuranBaju = { Far = 170, Shared = true },
	BatuKali = { Far = 190, Shared = true },
	RumputAir = { Far = 170, Shared = true },
	DermagaPancing = { Far = 420 },
	PosRonda = { Far = 420 },
	PapanJalan = { Far = 300, Shared = true },
	PapanPetak = { Far = 220, Shared = true },
	PapanNama = { Far = 260, Shared = true },
	PapanPengumuman = { Far = 280, Shared = true },
	TiangArah = { Far = 280, Shared = true },
	BilahPapan = { Far = 280, Shared = true },
	BalaiDesa = { Far = 420 },
	TokoDesa = { Far = 420 },
	IsiTokoBibit = { Far = 150 },
	IsiTokoAlat = { Far = 150 },
	IsiTokoPasar = { Far = 150 },
	IsiTokoObat = { Far = 150 },
	LabTua = { Far = 420 },
	GapuraKayu = { Far = 480 },
	AirMancur = { Far = 380 },
	LantaiAlun = { Far = 330 },
	BakBunga = { Far = 220 },
	GerobakJamu = { Far = 220 },
	GerobakSayur = { Far = 220 },
	LampuJalan = { Far = 260, Shared = true },
	BungaAster = { Far = 100, Shared = true },
	BungaKenikir = { Far = 100, Shared = true },
	BungaTapakDara = { Far = 100, Shared = true },
	SemakPakis = { Far = 85, Shared = true },
	SemakDaun = { Far = 95, Shared = true },
	SemakTalas = { Far = 85, Shared = true },
	MejaRiset = { Far = 170 },
	AlatPH = { Far = 170 },
	SpesimenDaun = { Far = 170 },
	TomatMuda = { Far = 150, Shared = true },
	TomatRemaja = { Far = 150, Shared = true },
	TomatBuah = { Far = 150, Shared = true },
}
for _, crop in ipairs({ "Jagung", "Kubis", "Cabai", "Padi", "Stroberi", "Tomat" }) do
	RULES["Baris" .. crop] = { Far = 165, Near = 27, Shared = true }
end
-- Pohon: versi yang lebih jauh memakai batang, dahan, dan daun yang sama persis dengan versi dekat (jumlah daunnya
-- dikurangi, masing-masing lebih lebar), jadi bentuk & warnanya tidak berubah saat kamera menjauh atau mendekat.
for _, tree in ipairs({ "Mangga", "Jambu", "Trembesi", "Randu", "Mahoni", "Beringin", "Pinus", "Cemara" }) do
	RULES["Pohon" .. tree] = { Far = 1400, Near = 65, Mid = 165, Sil = 520, Shared = true, Tree = true }
end
for _, tree in ipairs({ "Pisang", "Kelapa", "Pepaya" }) do
	RULES["Pohon" .. tree] = { Far = 1400, Mid = 130, Shared = true, Tree = true }
end

-- Rumpun hutan di luar area yang biasa didatangi, dan pegunungan (versi Dekat = lereng yang lebih rinci)
for n = 1, 3 do
	RULES["Hutan" .. n] = { Far = 1050, Mid = 230, Late = true, Shared = true, Tree = true }
end
for n = 1, 15 do
	RULES["Gunung" .. n] = { Far = 3200, Near = 620, Late = true, Shared = true, Tree = true }
end

local localPlayer = Players.LocalPlayer
local folder: Folder
local templates: { [string]: any } = {} -- nama model -> { Parts, Bones } atau false (pakai cadangan)
local shown: { [any]: any } = {} -- titik penanda -> model yang terpasang di sana
local taniros: { any } = {}
local statics: { [string]: { any } } = {} -- letak model yang diatur di layar pemain sendiri (hutan & gunung), tanpa titik penanda
local placed: { any } = {} -- semua model terpasang; yang jauh dari pemain dilepas dulu agar ringan
local started = false

local B64 = table.create(256, 0)
for i = 1, 64 do
	B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
end

-- Beri giliran ke game bila sudah bekerja cukup lama. Selama layar muat tampil, porsinya dibesarkan supaya cepat selesai.
local hurry = true
local sliceStart = os.clock()
local function breathe()
	local budget = if hurry then 0.045 else 0.006
	if os.clock() - sliceStart > budget then
		task.wait()
		sliceStart = os.clock()
	end
end

local function decode(chunks: { string }): buffer
	local total = 0
	for _, text in ipairs(chunks) do
		total += #text // 4 * 3
	end
	local out = buffer.create(total)
	local at = 0
	for index, text in ipairs(chunks) do
		for i = 1, #text, 4 do
			local a, b, c, d = string.byte(text, i, i + 3)
			local v = B64[a + 1] * 262144 + B64[b + 1] * 4096 + B64[c + 1] * 64 + B64[d + 1]
			buffer.writeu8(out, at, v // 65536)
			buffer.writeu8(out, at + 1, v // 256 % 256)
			buffer.writeu8(out, at + 2, v % 256)
			at += 3
		end
		if index % 4 == 0 then
			breathe()
		end
	end
	return out
end

local function buildMesh(info: any, raw: buffer, base: number, bones: { string }): MeshPart
	return MeshBaker.Build(function(em: any)
		local n = info.VertexCount
		local oNormal, oColor, oWeight = base + n * 6, base + n * 9, base + n * 12
		local oTri = oWeight + n * #bones
		local boneIds = {}
		for i, name in ipairs(bones) do
			boneIds[i] = em:AddBone({ Name = name, CFrame = CFrame.identity, Virtual = false })
		end

		local scale = info.Scale / 32767
		local vertexIds, normalIds, colorIds = table.create(n), table.create(n), table.create(n)
		for i = 0, n - 1 do
			local p, q, r = base + i * 6, oNormal + i * 3, oColor + i * 3
			local id = em:AddVertex(Vector3.new(buffer.readi16(raw, p), buffer.readi16(raw, p + 2), buffer.readi16(raw, p + 4)) * scale)
			vertexIds[i + 1] = id
			local normal = Vector3.new(buffer.readi8(raw, q), buffer.readi8(raw, q + 1), buffer.readi8(raw, q + 2))
			normalIds[i + 1] = em:AddNormal(if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis)
			colorIds[i + 1] = em:AddColor(Color3.fromRGB(buffer.readu8(raw, r), buffer.readu8(raw, r + 1), buffer.readu8(raw, r + 2)), 1)
			if #bones > 0 then
				local ids, weights, total = {}, {}, 0
				for k = 1, #bones do
					local w = buffer.readu8(raw, oWeight + i * #bones + k - 1)
					if w > 0 then
						table.insert(ids, boneIds[k])
						table.insert(weights, w)
						total += w
					end
				end
				for k = 1, #weights do
					weights[k] /= total
				end
				em:SetVertexBones(id, ids)
				em:SetVertexBoneWeights(id, weights)
			end
			if i % 200 == 199 then
				breathe()
			end
		end
		for i = 0, info.TriangleCount - 1 do
			local p = oTri + i * 6
			local a, b, c = buffer.readu16(raw, p) + 1, buffer.readu16(raw, p + 2) + 1, buffer.readu16(raw, p + 4) + 1
			local face = em:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
			em:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
			em:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
			if i % 300 == 299 then
				breathe()
			end
		end
	end, #bones > 0)
end

-- ===== Pohon lereng: satu mesh per petak, disusun di sini dari bentuk sederhana tiap jenis (Lereng<Jenis>) =====
local slopes: { [string]: { any } } = {} -- nama petak -> daftar pohonnya
type Shape = { Points: { Vector3 }, Normals: { Vector3 }, Colors: { Color3 }, Faces: { number } }
local shapes: { [string]: Shape } = {}

local function readShape(name: string): Shape
	local known = shapes[name]
	if known then
		return known
	end
	local module = require(script.Parent:WaitForChild(name .. "Mesh1"))
	local raw, base = decode(module.Data), 0
	local shape: Shape = { Points = {}, Normals = {}, Colors = {}, Faces = {} }
	for _, info in ipairs(module.Meshes) do
		local n, first, scale = info.VertexCount, #shape.Points, info.Scale / 32767
		for i = 0, n - 1 do
			local p, q, c = base + i * 6, base + n * 6 + i * 3, base + n * 9 + i * 3
			table.insert(shape.Points, Vector3.new(buffer.readi16(raw, p), buffer.readi16(raw, p + 2), buffer.readi16(raw, p + 4)) * scale + info.Center)
			local normal = Vector3.new(buffer.readi8(raw, q), buffer.readi8(raw, q + 1), buffer.readi8(raw, q + 2))
			table.insert(shape.Normals, if normal.Magnitude > 0 then normal.Unit else Vector3.yAxis)
			table.insert(shape.Colors, Color3.fromRGB(buffer.readu8(raw, c), buffer.readu8(raw, c + 1), buffer.readu8(raw, c + 2)))
		end
		for i = 0, info.TriangleCount * 3 - 1 do
			table.insert(shape.Faces, buffer.readu16(raw, base + n * 12 + i * 2) + first + 1)
		end
		base += info.Bytes
	end
	shapes[name] = shape
	return shape
end

-- Hasilnya berbentuk sama dengan loadModel: satu potong mesh, letaknya dihitung dari titik tengah petak
local function buildSlope(name: string): { any }
	local points: { Vector3 } = {}
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local members = slopes[name]
	for _, tree in ipairs(members) do
		for _, point in ipairs(readShape(tree.Shape).Points) do
			local at = tree.Offset * (point * tree.Scale)
			table.insert(points, at)
			low, high = low:Min(at), high:Max(at)
		end
	end
	local center = (low + high) / 2
	local part = MeshBaker.Build(function(em: any)
		local first = 0
		for _, tree in ipairs(members) do
			local shape = readShape(tree.Shape)
			local vertexIds, normalIds, colorIds = {}, {}, {}
			for i = 1, #shape.Points do
				vertexIds[i] = em:AddVertex(points[first + i] - center)
				normalIds[i] = em:AddNormal(tree.Offset:VectorToWorldSpace(shape.Normals[i]))
				colorIds[i] = em:AddColor(shape.Colors[i], 1)
			end
			for i = 1, #shape.Faces, 3 do
				local a, b, c = shape.Faces[i], shape.Faces[i + 1], shape.Faces[i + 2]
				local face = em:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
				em:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
				em:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
			end
			first += #shape.Points
			breathe()
		end
	end)
	part.Name = "PohonLereng"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.Plaster
	pcall(function()
		(part :: any).DoubleSided = true
	end)
	return { { Part = part, Center = center, Leaf = true } }
end

local function loadModel(name: string)
	if slopes[name] then
		local ok, result = pcall(buildSlope, name)
		templates[name] = if ok then result else false
		if not ok then
			warn("[ModelController] " .. name .. " tidak bisa disusun: " .. tostring(result))
		end
		return
	end
	local built = {}
	local rule = RULES[name]
	local ok, err = pcall(function()
		local first = require(script.Parent:WaitForChild(name .. "Mesh1"))
		local chunks = {}
		for k = 1, first.FileCount do
			local module = require(script.Parent:WaitForChild(name .. "Mesh" .. tostring(k)))
			table.move(module.Data, 1, #module.Data, #chunks + 1, chunks)
			if rule and rule.Always then
				module.Data = nil -- lepaskan memori teks mentah (model lain bisa dimuat ulang)
			end
		end
		local raw = decode(chunks)
		local base = 0
		for _, info in ipairs(first.Meshes) do
			local part = buildMesh(info, raw, base, first.Bones)
			base += info.Bytes
			part.Name = name
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Color = Color3.new(1, 1, 1)
			part.Material = info.Material
			part.CastShadow = string.sub(name, 1, 5) ~= "Baris" and info.Material ~= Enum.Material.Glass
			if info.Material == Enum.Material.Glass then
				part.Transparency = 0.6
			end
			pcall(function()
				(part :: any).DoubleSided = true
			end)
			for _, boneName in ipairs(first.Bones) do
				local bone = Instance.new("Bone")
				bone.Name = boneName
				bone.Parent = part
			end
			table.insert(built, { Part = part, Center = info.Center, Leaf = info.Leaf == true })
		end
	end)
	if ok then
		templates[name] = built
	else
		for _, entry in ipairs(built) do
			entry.Part:Destroy()
		end
		templates[name] = false
		warn("[ModelController] " .. name .. " memakai model cadangan: " .. tostring(err))
	end
end

-- ===== Gerak TANIRO: bernapas, menoleh pelan, jubah berayun, lentera ikut bergoyang =====
local TORSO_PIVOT = CFrame.new(0, 1.5, 0)
local HEAD_PIVOT = CFrame.new(0, 4.9, 0.1)
local CAPE_PIVOT = CFrame.new(0, 4.4, 0.6)
local LANTERN = CFrame.new(-2.632, 5.54, -1.318)

local function about(pivot: CFrame, rotation: CFrame): CFrame
	return pivot * rotation * pivot:Inverse()
end

local function taniroPose(t: number): { CFrame }
	local breath = math.sin(t * 1.7)
	local torso = CFrame.new(0, breath * 0.022, 0)
		* about(TORSO_PIVOT, CFrame.Angles(breath * 0.008, math.sin(t * 0.53) * 0.014, math.sin(t * 0.85) * 0.010))
	local head = torso
		* about(HEAD_PIVOT, CFrame.Angles(math.sin(t * 1.7 - 0.6) * 0.022, math.sin(t * 0.41) * 0.075 + math.sin(t * 0.97) * 0.025, math.sin(t * 0.67) * 0.018))
	local cape = torso
		* about(CAPE_PIVOT, CFrame.Angles(-0.035 + math.sin(t * 1.25) * 0.035 + math.sin(t * 2.3) * 0.012, 0, math.sin(t * 0.9) * 0.022))
	return { CFrame.identity, torso, head, cape }
end

local function stepTaniro(entry: any, t: number)
	if entry.Fallback then
		entry.Fallback:PivotTo(entry.Root * CFrame.new(0, math.sin(t * 2.1) * 0.07, 0) * entry.Offset)
		return
	end
	local pose = taniroPose(t)
	for _, piece in ipairs(entry.Pieces) do
		local c = piece.Center
		for i, bone in ipairs(piece.Bones) do
			-- Pose dihitung dari telapak kaki, sedangkan titik nol mesh ada di tengah potongannya
			local m = pose[i]
			bone.Transform = (m - m.Position) + (m * c - c)
		end
	end
	entry.Lantern.CFrame = entry.Root * pose[2] * LANTERN * CFrame.Angles(0, 0, math.rad(90))
end

-- Salin satu model ke titiknya (dengan skala & warna bila diminta)
local function clonePieces(name: string, entry: any): Model
	local model = Instance.new("Model")
	model.Name = if name == entry.Name and entry.Key then entry.Key else name
	entry.Pieces = {}
	for _, source in ipairs(templates[name]) do
		local part = source.Part:Clone()
		if entry.Scale ~= 1 then
			part.Size = part.Size * entry.Scale
		end
		if entry.Tint and source.Leaf then
			part.Color = entry.Tint
		end
		if entry.TintAll then
			part.Color = entry.TintAll
		end
		part.CFrame = entry.Root * CFrame.new(source.Center * entry.Scale)
		local bones = {}
		for i, boneName in ipairs({ "Akar", "Badan", "Kepala", "Jubah" }) do
			bones[i] = part:FindFirstChild(boneName)
		end
		part.Parent = model
		table.insert(entry.Pieces, { Center = source.Center, Bones = bones })
	end
	return model
end

-- HP memakai satu versi pohon saja (ringan) di semua jarak
-- Rumpun hutan & pohon lereng lebih dekat dari ini diganti pohon satuan yang rinci
local GROUP_DISTANCE, GROUP_DISTANCE_LIGHT = 185, 105
local IS_PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function usesDetail(rule: Rule, low: boolean): boolean
	return not low and not (rule.Tree and IS_PHONE)
end

local function newEntry(name: string, root: CFrame, scale: number): any
	return {
		Name = name,
		NearName = name .. "Dekat",
		FarName = name .. "Jauh",
		SilName = name .. "Siluet",
		Rule = RULES[name],
		Root = root,
		Scale = scale,
		Model = nil, -- tiap versi disalin saat pertama kali dibutuhkan
		Detail = nil, -- versi Dekat
		Distant = nil, -- versi Jauh
		Outline = nil, -- versi Siluet
	}
end
local refresh: (entry: any, eye: Vector3, low: boolean) -> ()

local function dropMembers(entry: any)
	for _, tree in ipairs(entry.Trees or {}) do
		tree.Gone = true
		for _, model in ipairs({ tree.Model or false, tree.Detail or false, tree.Distant or false, tree.Outline or false }) do
			if model then
				model:Destroy()
			end
		end
	end
	entry.Trees = nil
end

-- Rumpun yang didekati: mesh gabungannya disembunyikan, tiap pohonnya tampil sendiri-sendiri di letak yang sama dengan
-- versi rinci/ringan/jauh seperti pohon lain. true = pohon satuannya yang sedang tampil.
local function refreshMembers(entry: any, eye: Vector3, low: boolean, distance: number): boolean
	local span = if low or IS_PHONE then GROUP_DISTANCE_LIGHT else GROUP_DISTANCE
	local ready = distance < span * (if entry.Trees then 1.1 else 1)
	if ready then
		for _, member in ipairs(entry.Members) do
			if not templates[member.Name] then
				ready = false -- mesh pohonnya belum siap; mesh gabungan tetap dipakai
				break
			end
		end
	end
	if not ready then
		if entry.Trees then
			dropMembers(entry)
		end
		return false
	end
	if not entry.Trees then
		entry.Trees = {}
		for _, member in ipairs(entry.Members) do
			table.insert(entry.Trees, newEntry(member.Name, member.CFrame, member.Scale))
		end
	end
	for _, tree in ipairs(entry.Trees) do
		refresh(tree, eye, low)
	end
	return true
end

-- Pilih versi yang tampil: rinci (dekat), ringan (jauh), atau tidak sama sekali
refresh = function(entry: any, eye: Vector3, low: boolean)
	if entry.Gone then
		return
	end
	local rule: Rule = entry.Rule
	local distance = (entry.Root.Position - eye).Magnitude
	local want: Model? = nil
	local far = if low and not rule.Always then rule.Far * LOW_GRAPHICS else rule.Far
	local asTrees = entry.Members ~= nil and refreshMembers(entry, eye, low, distance)
	if distance < far and not asTrees then
		local farName = entry.FarName
		local sil = rule.Sil
		if sil and (low or IS_PHONE) then
			sil *= 0.6
		end
		local keep = 1 -- sedikit kelonggaran supaya tidak bolak-balik berganti di batasnya
		if entry.Current and entry.Current == entry.Outline then
			keep = 0.94
		end
		local mid = rule.Mid
		if mid and low then
			mid *= LOW_GRAPHICS
		elseif mid and rule.Tree and IS_PHONE then
			mid *= 0.55
		end
		local hold = if entry.Current and entry.Current == entry.Distant then 0.92 else 1
		if sil and templates[entry.SilName] and distance > sil * keep then
			entry.Outline = entry.Outline or clonePieces(entry.SilName, entry)
			want = entry.Outline
		elseif mid and templates[farName] and distance > mid * math.max(1, entry.Scale) * hold then
			entry.Distant = entry.Distant or clonePieces(farName, entry)
			want = entry.Distant
		else
			-- Salinan dibuat saat pertama kali dibutuhkan, jadi ribuan pohon tidak memberatkan saat memuat
			entry.Model = entry.Model or clonePieces(entry.Name, entry)
			want = entry.Model
		end
		local nearName = entry.NearName
		local limit = rule.Near
		if limit and usesDetail(rule, low) and templates[nearName] then
			-- Sedikit kelonggaran saat menjauh supaya tidak bolak-balik berganti di batasnya
			local slack = if entry.Detail and entry.Current == entry.Detail then 1.1 else 1
			if distance < limit * math.max(1, entry.Scale) * slack then
				entry.Detail = entry.Detail or clonePieces(nearName, entry)
				want = entry.Detail
			end
		end
	end
	if want ~= entry.Current then
		if entry.Current then
			entry.Current.Parent = nil
		end
		if want then
			want.Parent = folder
		end
		entry.Current = want
	end
end

-- Hutan & gunung: tanpa titik penanda dan tanpa cadangan (tanah pegunungannya sudah ada di Terrain)
local function showStatic(name: string, spot: any)
	if shown[spot] or not templates[name] then
		return
	end
	local entry = newEntry(name, spot.CFrame, spot.Scale)
	entry.Members = spot.Members
	shown[spot] = entry
	table.insert(placed, entry)
end

local function show(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	local name = anchor:GetAttribute("Model")
	local key = anchor:GetAttribute("Cadangan")
	local rule = RULES[name]
	if not rule or templates[name] == nil or shown[anchor] then
		return
	end
	shown[anchor] = true
	local root = anchor.CFrame
	local entry = newEntry(name, root, tonumber(anchor:GetAttribute("Skala")) or 1)
	entry.Anchor = anchor
	entry.Tint = anchor:GetAttribute("Warna")
	entry.TintAll = anchor:GetAttribute("WarnaSemua")
	entry.Key = key

	if templates[name] then
		if name == "Taniro" then
			entry.Model = clonePieces(name, entry)
			local lantern = Instance.new("Part")
			lantern.Name = "Lentera"
			lantern.Shape = Enum.PartType.Cylinder
			lantern.Size = Vector3.new(0.44, 0.42, 0.42)
			lantern.Material = Enum.Material.Neon
			lantern.Color = Color3.fromRGB(255, 214, 112)
			lantern.Transparency = 0.2
			lantern.Anchored = true
			lantern.CanCollide = false
			lantern.CanTouch = false
			lantern.CanQuery = false
			lantern.CastShadow = false
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 218, 124)
			light.Brightness = 1.45
			light.Range = 22
			light.Shadows = false
			light.Parent = lantern
			lantern.Parent = entry.Model
			entry.Lantern = lantern
		end
	else
		local spare = ReplicatedStorage:WaitForChild("ModelCadangan", 20)
		local source = spare and spare:WaitForChild(key, 20)
		if not source or not anchor.Parent then
			shown[anchor] = nil
			return
		end
		local model = source:Clone()
		if rule.Shared then
			-- cadangan tanaman & pohon dipakai bersama, jadi harus dipindah ke titiknya masing-masing
			if entry.Scale ~= 1 then
				model:ScaleTo(entry.Scale)
			end
			model:PivotTo(root)
		end
		entry.Model = model
		entry.Fallback = model
		entry.Offset = root:ToObjectSpace(model:GetPivot())
	end

	shown[anchor] = entry
	table.insert(placed, entry)
	if entry.TintAll then
		entry.TintLink = anchor:GetAttributeChangedSignal("WarnaSemua"):Connect(function()
			entry.TintAll = anchor:GetAttribute("WarnaSemua")
			if entry.Model and not entry.Fallback then
				for _, part in ipairs(entry.Model:GetChildren()) do
					if part:IsA("BasePart") then
						part.Color = entry.TintAll
					end
				end
			end
		end)
	end
	if name == "Taniro" then
		stepTaniro(entry, os.clock())
		table.insert(taniros, entry)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		refresh(entry, camera.CFrame.Position, WeatherVFXController.IsLowGraphics())
	end
end

local function hide(anchor: any)
	local entry = shown[anchor]
	shown[anchor] = nil
	if type(entry) ~= "table" then
		return
	end
	local index = table.find(placed, entry)
	if index then
		table.remove(placed, index)
	end
	entry.Gone = true
	if entry.Trees then
		dropMembers(entry)
	end
	if entry.TintLink then
		entry.TintLink:Disconnect()
	end
	for _, model in ipairs({ entry.Model or false, entry.Detail or false, entry.Distant or false, entry.Outline or false }) do
		if model then
			model:Destroy()
		end
	end
end

-- Jarak pemain ke titik terdekat tiap jenis model
local function nearestAnchors(eye: Vector3): { [string]: number }
	local nearest = {}
	for _, anchor in ipairs(CollectionService:GetTagged(TAG)) do
		local name = anchor:GetAttribute("Model")
		if name and anchor:IsA("BasePart") then
			nearest[name] = math.min(nearest[name] or math.huge, (anchor.Position - eye).Magnitude)
		end
	end
	for name, spots in pairs(statics) do
		local best = nearest[name] or math.huge
		for _, spot in ipairs(spots) do
			best = math.min(best, (spot.Position - eye).Magnitude)
		end
		nearest[name] = best
	end
	return nearest
end

-- Model yang paling perlu dimuat sekarang: versi ringan didahulukan, lalu versi rinci di sekitar pemain
local function nextToLoad(nearest: { [string]: number }, low: boolean): string?
	local pick, best = nil, math.huge
	for name, rule in pairs(RULES) do
		local distance = nearest[name]
		if distance then
			local reach = distance
			if rule.Late then
				distance += 9000 -- urutan terakhir; selama belum siap, bentuk gunungnya sudah ada di Terrain
			end
			if templates[name] == nil and (rule.Always or reach < rule.Far + 150) and distance < best then
				pick, best = name, distance
			end
			-- Urutan: semua versi dasar dulu, lalu versi rinci
			if rule.Near and usesDetail(rule, low) and templates[name] and templates[name .. "Dekat"] == nil and reach < rule.Near + 60 and distance + 4000 < best then
				pick, best = name .. "Dekat", distance + 4000
			end
		end
	end
	return pick
end

-- Seberapa banyak model di sekitar pemain yang sudah siap (0..1), untuk garis kemajuan layar muat
local function measureProgress(nearest: { [string]: number }, low: boolean): number
	local total, done = 0, 0
	for name, rule in pairs(RULES) do
		local distance = nearest[name]
		if distance and not rule.Late and (rule.Always or distance < rule.Far + 150) then
			total += 1
			done += if templates[name] ~= nil then 1 else 0
			if rule.Near and usesDetail(rule, low) and distance < rule.Near + 60 then
				total += 2 -- versi rinci lebih lama disusun
				done += if templates[name .. "Dekat"] ~= nil then 2 else 0
			end
		end
	end
	return if total > 0 then done / total else 0
end

local function unload(name: string)
	for _, variant in ipairs({ name, name .. "Dekat", name .. "Jauh", name .. "Siluet" }) do
		for _, piece in ipairs(templates[variant] or {}) do
			piece.Part:Destroy()
		end
		templates[variant] = nil
	end
	for anchor, entry in pairs(table.clone(shown)) do
		if type(entry) == "table" and entry.Name == name then
			hide(anchor)
		end
	end
end

-- Dipakai pengendali lain (mis. sepeda) untuk meminta bagian mesh. nil bila mesh tidak bisa dibuat.
local requested: { [string]: boolean? } = {}
function ModelController.RequestPieces(name: string): { { Part: MeshPart, Center: Vector3 } }?
	while requested[name] do
		task.wait() -- sedang dibuat untuk peminta lain
	end
	if templates[name] == nil then
		requested[name] = true
		loadModel(name)
		requested[name] = nil
	end
	return templates[name] or nil
end

-- Daftarkan model yang letaknya diatur di layar pemain (dipakai ForestController)
-- `members` (opsional) = pohon satuan { Name, CFrame, Scale } yang menggantikan mesh gabungannya saat didekati
function ModelController.AddStatic(name: string, cf: CFrame, scale: number, members: { any }?)
	assert(RULES[name], "model tanpa aturan tampil: " .. name)
	local spot = { CFrame = cf, Position = cf.Position, Scale = scale, Members = members }
	statics[name] = statics[name] or {}
	table.insert(statics[name], spot)
	showStatic(name, spot)
end

-- Pohon di satu petak lereng gunung. `trees` = { Name, Shape, CFrame, Scale }
function ModelController.AddSlope(name: string, center: Vector3, trees: { any })
	local origin = CFrame.new(center)
	for _, tree in ipairs(trees) do
		tree.Offset = origin:Inverse() * tree.CFrame
	end
	slopes[name] = trees
	RULES[name] = { Far = 3200, Late = true, Shared = true, Tree = true }
	ModelController.AddStatic(name, origin, 1, trees)
end

function ModelController.Init()
	if started then
		return
	end
	started = true
	folder = Instance.new("Folder")
	folder.Name = "ModelDetailLokal"
	folder.Parent = Workspace

	CollectionService:GetInstanceAddedSignal(TAG):Connect(show)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(hide)
	task.spawn(function()
		local reported = false
		while true do
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local nearest = nearestAnchors(eye)
			local low = WeatherVFXController.IsLowGraphics()
			local name = nextToLoad(nearest, low)
			local rule = name and (RULES[name] or RULES[string.gsub(name, "Dekat$", "")])
			local waitForIt = name ~= nil and not (rule and rule.Late)
			if not waitForIt and ReplicatedStorage:GetAttribute("MapReady") == true and next(nearest) ~= nil then
				hurry = false
				localPlayer:SetAttribute("ModelProgress", 1)
				localPlayer:SetAttribute("ModelReady", true)
			end
			if name then
				if waitForIt then
					localPlayer:SetAttribute("ModelReady", false)
					localPlayer:SetAttribute("ModelProgress", measureProgress(nearest, low))
				end
				loadModel(name)
				if RULES[name] and RULES[name].Mid and templates[name] then
					loadModel(name .. "Jauh") -- dimuat sekaligus, supaya pohon di kejauhan langsung memakai versi ini
				end
				if RULES[name] and RULES[name].Sil and templates[name] then
					loadModel(name .. "Siluet")
				end
				if RULES[name] then
					for _, spot in ipairs(statics[name] or {}) do
						showStatic(name, spot)
					end
					for _, anchor in ipairs(CollectionService:GetTagged(TAG)) do
						if anchor:GetAttribute("Model") == name then
							task.spawn(show, anchor)
							breathe()
						end
					end
				end
			else
				-- Titik penanda baru lengkap setelah server selesai membangun peta
				local mapReady = ReplicatedStorage:GetAttribute("MapReady") == true and next(nearest) ~= nil
				if mapReady and not reported then
					-- Satu baris ringkasan di Output supaya mudah dicek: "gagal 0" berarti semua model tampil asli
					reported = true
					local stats = MeshBaker.GetStats()
					print(string.format("[ModelController] Mesh siap: %d dibekukan, %d langsung, gagal %d", stats.Baked, stats.Live, stats.Failed))
				end
				for other, rule in pairs(RULES) do
					if templates[other] and not rule.Always and (nearest[other] or 0) > math.max(UNLOAD_DISTANCE, rule.Far + 300) then
						unload(other)
					end
				end
				task.wait(if mapReady then 1 else 0.1)
			end
		end
	end)

	-- Tampilkan hanya model di sekitar pemain
	local warned: { [string]: boolean } = {}
	task.spawn(function()
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local low = WeatherVFXController.IsLowGraphics()
				-- Ribuan pohon & semak: kerjakan bergiliran supaya tidak ada satu frame yang berat
				local turnStart = os.clock()
				for _, entry in ipairs(table.clone(placed)) do
					-- Satu model yang bermasalah tidak boleh menghentikan pergantian versi semua model lain
					local ok, problem = pcall(refresh, entry, eye, low)
					if not ok and not warned[entry.Name] then
						warned[entry.Name] = true
						warn("[ModelController] " .. entry.Name .. " gagal ditampilkan: " .. tostring(problem))
					end
					if os.clock() - turnStart > 0.003 then
						task.wait()
						turnStart = os.clock()
						eye = camera.CFrame.Position
					end
				end
			end
			task.wait(0.3)
		end
	end)

	-- Transform tulang harus diisi pada PreSimulation, tepat sebelum Roblox menerapkannya
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		for _, entry in ipairs(taniros) do
			if (entry.Root.Position - eye).Magnitude < ANIMATE_DISTANCE then
				stepTaniro(entry, os.clock())
			end
		end
	end)
end

return ModelController
