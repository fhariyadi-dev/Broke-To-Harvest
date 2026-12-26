--!nonstrict
-- StarterPlayerScripts/Controllers/ModelController.luau
-- MENAMPILKAN MODEL 3D DETAIL di layar pemain: maskot TANIRO (model Meshy), bangku taman, serta isi kebun riset
-- (tanaman, pohon buah, laboratorium, rumah kaca, meja catatan, alat uji pH, & spesimen daun).
--   * Server hanya menaruh titik penanda (tag "ModelDetail") + tabrakan + tempat duduk; bentuknya dibuat di sini.
--   * Data bentuk ada di <Nama>Mesh*.luau. Depan model = -Z, telapak kaki di Y = 0.
--   * Tanaman & pohon punya dua versi: versi ringan untuk jarak jauh, <Nama>Sedang (pohon), dan <Nama>Dekat yang rinci.
--   * Atribut titik penanda: Model, Cadangan, Skala (angka, opsional), Warna (Color3, opsional).
--   * Di game yang SUDAH DIPUBLIKASIKAN, aktifkan Experience Settings -> Security -> Allow Mesh / Image APIs.
--     Bila belum aktif, otomatis dipakai model cadangan dari ReplicatedStorage/ModelCadangan.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MeshBaker = require(script.Parent:WaitForChild("MeshBaker"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local ModelController = {}

local TAG = "ModelDetail"
local ANIMATE_DISTANCE = 170
local LOW_GRAPHICS = 0.5 -- Mode Grafis Ringan: jarak tampil dipotong setengah & versi rinci tidak dipakai
local UNLOAD_DISTANCE = 900 -- model kebun riset dilepas dari memori setelah pemain pulang ke desa

-- Far = jarak tampil, Mid / Near = jarak pergantian ke versi <Nama>Sedang / <Nama>Dekat, Always = dimuat sejak awal & tidak pernah dilepas
type Rule = { Far: number, Mid: number?, Near: number?, Always: boolean?, Shared: boolean? }
local RULES: { [string]: Rule } = {
	Taniro = { Far = 330, Always = true },
	Bangku = { Far = 330, Always = true },
	LabRinci = { Far = 330 },
	RumahKacaRinci = { Far = 330 },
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
-- Pohon: siluet ringan dari jauh, versi sedang di bawah 210 stud, versi rinci di bawah 60 stud
for _, tree in ipairs({ "Mangga", "Jambu", "Trembesi", "Randu", "Mahoni", "Beringin", "Pinus", "Cemara" }) do
	RULES["Pohon" .. tree] = { Far = 1100, Mid = 210, Near = 60, Shared = true }
end
for _, tree in ipairs({ "Pisang", "Kelapa", "Pepaya" }) do
	RULES["Pohon" .. tree] = { Far = 700, Near = 60, Shared = true }
end

local folder: Folder
local templates: { [string]: any } = {} -- nama model -> { Parts, Bones } atau false (pakai cadangan)
local shown: { [Instance]: any } = {} -- titik penanda -> model yang terpasang di sana
local taniros: { any } = {}
local placed: { any } = {} -- semua model terpasang; yang jauh dari pemain dilepas dulu agar ringan
local started = false

local B64 = table.create(256, 0)
for i = 1, 64 do
	B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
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
		if index % 20 == 0 then
			task.wait() -- cicil supaya game tidak tersendat saat memuat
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
			if i % 900 == 899 then
				task.wait()
			end
		end
		for i = 0, info.TriangleCount - 1 do
			local p = oTri + i * 6
			local a, b, c = buffer.readu16(raw, p) + 1, buffer.readu16(raw, p + 2) + 1, buffer.readu16(raw, p + 4) + 1
			local face = em:AddTriangle(vertexIds[a], vertexIds[b], vertexIds[c])
			em:SetFaceNormals(face, { normalIds[a], normalIds[b], normalIds[c] })
			em:SetFaceColors(face, { colorIds[a], colorIds[b], colorIds[c] })
			if i % 1500 == 1499 then
				task.wait()
			end
		end
	end, #bones > 0)
end

local function loadModel(name: string)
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
	model.Name = name
	entry.Pieces = {}
	for _, source in ipairs(templates[name]) do
		local part = source.Part:Clone()
		if entry.Scale ~= 1 then
			part.Size = part.Size * entry.Scale
		end
		if entry.Tint and source.Leaf then
			part.Color = entry.Tint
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

-- Pilih versi yang tampil: rinci (dekat), ringan (jauh), atau tidak sama sekali
local function refresh(entry: any, eye: Vector3, low: boolean)
	local rule: Rule = entry.Rule
	local distance = (entry.Root.Position - eye).Magnitude
	local want: Model? = nil
	local far = if low and not rule.Always then rule.Far * LOW_GRAPHICS else rule.Far
	if distance < far then
		want = entry.Model
		local reach = math.max(1, entry.Scale)
		for _, level in ipairs({ "Dekat", "Sedang" }) do
			local limit = if level == "Dekat" then rule.Near else rule.Mid
			local allowed = not low or level == "Sedang"
			if limit and allowed and distance < limit * reach and templates[entry.Name .. level] then
				entry.Detail[level] = entry.Detail[level] or clonePieces(entry.Name .. level, entry)
				want = entry.Detail[level]
				break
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
	local entry: any = {
		Anchor = anchor,
		Name = name,
		Rule = rule,
		Detail = {}, -- versi Sedang & Dekat, disalin saat pertama kali dibutuhkan
		Root = root,
		Scale = tonumber(anchor:GetAttribute("Skala")) or 1,
		Tint = anchor:GetAttribute("Warna"),
	}

	if templates[name] then
		entry.Model = clonePieces(name, entry)
		entry.Model.Name = key
		if name == "Taniro" then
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
	if name == "Taniro" then
		stepTaniro(entry, os.clock())
		table.insert(taniros, entry)
	end
	local camera = Workspace.CurrentCamera
	if camera then
		refresh(entry, camera.CFrame.Position, WeatherVFXController.IsLowGraphics())
	end
end

local function hide(anchor: Instance)
	local entry = shown[anchor]
	shown[anchor] = nil
	if type(entry) ~= "table" then
		return
	end
	local index = table.find(placed, entry)
	if index then
		table.remove(placed, index)
	end
	entry.Model:Destroy()
	for _, detail in pairs(entry.Detail) do
		detail:Destroy()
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
	return nearest
end

-- Model yang paling perlu dimuat sekarang: versi ringan didahulukan, lalu versi rinci di sekitar pemain
local function nextToLoad(nearest: { [string]: number }, low: boolean): string?
	local pick, best = nil, math.huge
	for name, rule in pairs(RULES) do
		local distance = nearest[name]
		if distance then
			if templates[name] == nil and (rule.Always or distance < rule.Far + 150) and distance < best then
				pick, best = name, distance
			end
			-- Urutan: semua versi dasar dulu, lalu versi sedang, lalu versi rinci
			if rule.Mid and templates[name] and templates[name .. "Sedang"] == nil and distance < rule.Mid + 80 and distance + 2000 < best then
				pick, best = name .. "Sedang", distance + 2000
			end
			if rule.Near and not low and templates[name] and templates[name .. "Dekat"] == nil and distance < rule.Near + 60 and distance + 4000 < best then
				pick, best = name .. "Dekat", distance + 4000
			end
		end
	end
	return pick
end

local function unload(name: string)
	for _, variant in ipairs({ name, name .. "Sedang", name .. "Dekat" }) do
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
			local name = nextToLoad(nearest, WeatherVFXController.IsLowGraphics())
			if name then
				loadModel(name)
				for _, anchor in ipairs(CollectionService:GetTagged(TAG)) do
					if anchor:GetAttribute("Model") == name then
						task.spawn(show, anchor)
					end
				end
			else
				if not reported then
					-- Satu baris ringkasan di Output supaya mudah dicek: "gagal 0" berarti semua model tampil asli
					reported = true
					local stats = MeshBaker.GetStats()
					print(string.format("[ModelController] Mesh siap: %d dibekukan, %d langsung, gagal %d", stats.Baked, stats.Live, stats.Failed))
				end
				for other, rule in pairs(RULES) do
					if templates[other] and not rule.Always and (nearest[other] or 0) > UNLOAD_DISTANCE then
						unload(other)
					end
				end
				task.wait(1)
			end
		end
	end)

	-- Tampilkan hanya model di sekitar pemain
	task.spawn(function()
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local low = WeatherVFXController.IsLowGraphics()
				for _, entry in ipairs(table.clone(placed)) do
					refresh(entry, eye, low)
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
