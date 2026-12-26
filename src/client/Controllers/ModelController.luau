--!nonstrict
-- StarterPlayerScripts/Controllers/ModelController.luau
-- MENAMPILKAN MODEL 3D DETAIL di layar pemain: maskot TANIRO (model Meshy), bangku taman, & baris tanaman kebun riset.
--   * Server hanya menaruh titik penanda (tag "ModelDetail") + tabrakan + tempat duduk; bentuknya dibuat di sini.
--   * Data bentuk ada di TaniroMesh*.luau & BangkuMesh*.luau. Depan model = -Z, telapak kaki di Y = 0.
--   * Di game yang SUDAH DIPUBLIKASIKAN, aktifkan Experience Settings -> Security -> Allow Mesh / Image APIs.
--     Bila belum aktif, otomatis dipakai model cadangan dari ReplicatedStorage/ModelCadangan.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local ModelController = {}

local TAG = "ModelDetail"
local ANIMATE_DISTANCE = 170
local SHOW_DISTANCE = 330
local CROP_DISTANCE = 175 -- baris tanaman jumlahnya banyak, jadi jarak tampilnya lebih pendek
local CROP_DISTANCE_LOW = 80 -- Mode Grafis Ringan
local MODEL_NAMES = { "Taniro", "Bangku", "BarisJagung", "BarisKubis", "BarisCabai", "BarisPadi", "BarisStroberi" }

local folder: Folder
local templates: { [string]: any } = {} -- nama model -> { Parts, Bones } atau false (pakai cadangan)
local shown: { [Instance]: boolean } = {}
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
	local em = AssetService:CreateEditableMesh()
	if not em then
		error("memori mesh perangkat habis")
	end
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

	local part = AssetService:CreateMeshPartAsync(Content.fromObject(em), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Precise,
	})
	if #bones > 0 and not part.HasSkinnedMesh then
		part:Destroy()
		error("mesh tidak mengenali tulang")
	end
	return part
end

local function loadModel(name: string)
	local built = {}
	local ok, err = pcall(function()
		local first = require(script.Parent:WaitForChild(name .. "Mesh1"))
		local chunks = {}
		for k = 1, first.FileCount do
			local module = require(script.Parent:WaitForChild(name .. "Mesh" .. tostring(k)))
			table.move(module.Data, 1, #module.Data, #chunks + 1, chunks)
			module.Data = nil -- lepaskan memori teks mentah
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
			part.CastShadow = string.sub(name, 1, 5) ~= "Baris"
			pcall(function()
				(part :: any).DoubleSided = true
			end)
			for _, boneName in ipairs(first.Bones) do
				local bone = Instance.new("Bone")
				bone.Name = boneName
				bone.Parent = part
			end
			table.insert(built, { Part = part, Center = info.Center })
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

local function show(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	local name = anchor:GetAttribute("Model")
	local key = anchor:GetAttribute("Cadangan")
	if templates[name] == nil or shown[anchor] then
		return
	end
	shown[anchor] = true
	local root = anchor.CFrame
	local entry: any = { Root = root, IsCrop = string.sub(name, 1, 5) == "Baris" }

	if templates[name] then
		local model = Instance.new("Model")
		model.Name = key
		entry.Pieces = {}
		for _, source in ipairs(templates[name]) do
			local part = source.Part:Clone()
			part.CFrame = root * CFrame.new(source.Center)
			local bones = {}
			for i, boneName in ipairs({ "Akar", "Badan", "Kepala", "Jubah" }) do
				bones[i] = part:FindFirstChild(boneName)
			end
			part.Parent = model
			table.insert(entry.Pieces, { Center = source.Center, Bones = bones })
		end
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
			lantern.Parent = model
			entry.Lantern = lantern
		end
		entry.Model = model
	else
		local spare = ReplicatedStorage:WaitForChild("ModelCadangan", 20)
		local source = spare and spare:WaitForChild(key, 20)
		if not source then
			shown[anchor] = nil
			return
		end
		local model = source:Clone()
		if entry.IsCrop then
			model:PivotTo(root) -- cadangan tanaman dipakai bersama, jadi harus dipindah ke barisnya
		end
		entry.Model = model
		entry.Fallback = model
		entry.Offset = root:ToObjectSpace(model:GetPivot())
	end

	table.insert(placed, entry)
	if name == "Taniro" then
		entry.Model.Parent = folder
		entry.Visible = true
		stepTaniro(entry, os.clock())
		table.insert(taniros, entry)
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
	task.spawn(function()
		-- Muat dulu model yang paling dekat dengan pemain
		local remaining = table.clone(MODEL_NAMES)
		while #remaining > 0 do
			local camera = Workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else Vector3.zero
			local nearest, best = 1, math.huge
			for _, anchor in ipairs(CollectionService:GetTagged(TAG)) do
				local index = table.find(remaining, anchor:GetAttribute("Model"))
				local distance = (anchor.Position - eye).Magnitude
				if index and distance < best then
					nearest, best = index, distance
				end
			end
			local name = table.remove(remaining, nearest)
			loadModel(name)
			for _, anchor in ipairs(CollectionService:GetTagged(TAG)) do
				task.spawn(show, anchor)
			end
		end
	end)

	-- Tampilkan hanya model di sekitar pemain
	task.spawn(function()
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local cropLimit = if WeatherVFXController.IsLowGraphics() then CROP_DISTANCE_LOW else CROP_DISTANCE
				for _, entry in ipairs(placed) do
					local visible = (entry.Root.Position - eye).Magnitude < (if entry.IsCrop then cropLimit else SHOW_DISTANCE)
					if visible ~= (entry.Visible == true) then
						entry.Visible = visible
						entry.Model.Parent = if visible then folder else nil
					end
				end
			end
			task.wait(0.5)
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
