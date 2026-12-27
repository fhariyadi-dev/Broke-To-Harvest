--!strict
-- StarterPlayerScripts/Controllers/FishModels.luau
-- IKAN 3D: 11 jenis ikan (mesh Ikan<Id>) dengan badan yang meliuk lewat tulang mesh, dipakai saat memancing, serta
-- versi ringannya (Ikan<Id>Kecil) untuk ikan yang berenang di sungai dan kolam. Kepala = -Z, panjang sekitar 2.1 stud.
-- Bila mesh tidak bisa dibuat, dipakai bentuk sederhana dengan warna dari FishConfig.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FishConfig = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("FishConfig"))
local ModelController = require(script.Parent:WaitForChild("ModelController")) :: any

local FishModels = {}

local HINGES = { -0.30, 0.05, 0.38, 0.70 } -- letak engsel badan; harus sama dengan ikan.py
local SWAY = { 0.05, 0.10, 0.17, 0.25 } -- simpangan tiap engsel saat berenang santai, membesar ke arah ekor
local BONE_COUNT = #HINGES + 1

type Skin = { Bones: { Bone }, Center: CFrame }
export type FishHandle = { Update: (cf: CFrame, dt: number, speed: number, turn: number) -> (), Destroy: () -> () }

-- Bengkokan badan: gelombang dari kepala ke ekor ditambah lengkung saat membelok
local function bend(skins: { Skin }, scale: number, phase: number, effort: number, turn: number)
	local pose = table.create(BONE_COUNT, CFrame.identity)
	local at = CFrame.Angles(0, -math.sin(phase + 0.9) * 0.05 * effort, 0)
	pose[1] = at
	for i, z in ipairs(HINGES) do
		local angle = math.sin(phase - i * 0.85) * SWAY[i] * effort + math.clamp(turn, -1.4, 1.4) * 0.10
		at = at * CFrame.new(0, 0, z) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -z)
		pose[i + 1] = at
	end
	for _, skin in ipairs(skins) do
		local c = skin.Center
		for i, bone in ipairs(skin.Bones) do
			local m = pose[i]
			local shift = (m * c).Position - c.Position
			bone.Transform = (m - m.Position) + shift * scale
		end
	end
end

local function plainFish(id: string, scale: number, model: Model): (CFrame) -> ()
	local spec = (FishConfig.Fish :: any)[id] or FishConfig.Fish.Nila
	local function piece(size: Vector3, color: Color3): BasePart
		local part = Instance.new("Part")
		part.Size = size * scale
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Sphere
		shape.Parent = part
		part.Parent = model
		return part
	end
	local body = piece(Vector3.new(0.36, 0.66, 1.6), spec.Color)
	local tail = piece(Vector3.new(0.08, 0.6, 0.55), spec.AccentColor)
	return function(cf: CFrame)
		body.CFrame = cf * CFrame.new(0, 0, -0.2 * scale)
		tail.CFrame = cf * CFrame.new(0, 0, 0.75 * scale)
	end
end

-- Siapkan mesh lebih awal supaya ikan langsung tampil saat menyambar
function FishModels.Preload(id: string)
	task.spawn(function()
		ModelController.RequestPieces("Ikan" .. id)
	end)
end

function FishModels.Spawn(id: string, scale: number): FishHandle
	local model = Instance.new("Model")
	model.Name = "Ikan3D"
	model.Parent = Workspace
	local alive = true
	local place: ((CFrame) -> ())? = nil
	local skins: { Skin } = {}
	local phase = 0
	local lastCF: CFrame? = nil

	task.spawn(function()
		local pieces = ModelController.RequestPieces("Ikan" .. id)
		if not alive then
			return
		end
		if not pieces then
			place = plainFish(id, scale, model)
		else
			local parts: { { Part: BasePart, Offset: CFrame } } = {}
			for _, source in ipairs(pieces) do
				local part = source.Part:Clone()
				part.Size *= scale
				part.CastShadow = false
				local bones = {}
				for i = 1, BONE_COUNT do
					bones[i] = part:WaitForChild("Ruas" .. (i - 1)) :: Bone
				end
				part.Parent = model
				table.insert(parts, { Part = part, Offset = CFrame.new(source.Center * scale) })
				table.insert(skins, { Bones = bones, Center = CFrame.new(source.Center) })
			end
			place = function(cf: CFrame)
				for _, piece in ipairs(parts) do
					piece.Part.CFrame = cf * piece.Offset
				end
			end
		end
		if lastCF and place then
			place(lastCF)
		end
	end)

	return {
		Update = function(cf: CFrame, dt: number, speed: number, turn: number)
			lastCF = cf
			phase += dt * (3.2 + speed * 1.15)
			if place then
				place(cf)
				bend(skins, scale, phase, 0.6 + math.min(speed, 14) * 0.09, turn)
			end
		end,
		Destroy = function()
			alive = false
			model:Destroy()
		end,
	}
end

-- ===== Ikan sungai & kolam =====
-- `path(u)` memberi letak di lintasan; arah hadap dihitung dari titik berikutnya.
type Swimmer = { Parts: { { Part: BasePart, Offset: CFrame } }, Skins: { Skin }, Scale: number, Center: Vector3, Path: (number) -> Vector3, U: number, Rate: number, Phase: number, Seed: number, Yaw: number? }
local swimmers: { Swimmer } = {}
local swimming = false

local function stepSwimmers(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	dt = math.min(dt, 1 / 15)
	local now = os.clock()
	for _, fish in ipairs(swimmers) do
		if (fish.Center - eye).Magnitude > 130 then
			continue
		end
		-- Berenang mengalir: sesekali mengayuh, sesekali meluncur
		local push = 0.62 + 0.55 * math.noise(now * 0.23, fish.Seed)
		fish.U += dt * fish.Rate * push
		local at = fish.Path(fish.U)
		local ahead = fish.Path(fish.U + 0.03 * (if fish.Rate < 0 then -1 else 1))
		local d = ahead - at
		local want = math.atan2(-d.X, -d.Z)
		local yaw = fish.Yaw or want
		local turn = (want - yaw + math.pi) % (2 * math.pi) - math.pi
		yaw += turn * (1 - math.exp(-dt * 5))
		fish.Yaw = yaw
		fish.Phase += dt * (2.6 + push * 5.5)
		local cf = CFrame.new(at + Vector3.new(0, math.sin(now * 0.7 + fish.Seed) * 0.06, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, -math.clamp(turn, -0.4, 0.4))
		for _, piece in ipairs(fish.Parts) do
			piece.Part.CFrame = cf * piece.Offset
		end
		bend(fish.Skins, fish.Scale, fish.Phase, 0.5 + push * 0.5, turn * 2)
	end
end

function FishModels.AddSwimmer(id: string, scale: number, center: Vector3, path: (number) -> Vector3, rate: number, seed: number, parent: Instance)
	local pieces = ModelController.RequestPieces("Ikan" .. id .. "Kecil")
	if not pieces then
		return
	end
	local fish: Swimmer = { Parts = {}, Skins = {}, Scale = scale, Center = center, Path = path, U = seed * 1.37, Rate = rate, Phase = seed, Seed = seed * 7.3 }
	for _, source in ipairs(pieces) do
		local part = source.Part:Clone()
		part.Size *= scale
		part.CastShadow = false
		part.CFrame = CFrame.new(center)
		local bones = {}
		for i = 1, BONE_COUNT do
			bones[i] = part:WaitForChild("Ruas" .. (i - 1)) :: Bone
		end
		part.Parent = parent
		table.insert(fish.Parts, { Part = part, Offset = CFrame.new(source.Center * scale) })
		table.insert(fish.Skins, { Bones = bones, Center = CFrame.new(source.Center) })
	end
	table.insert(swimmers, fish)
	if not swimming then
		swimming = true
		RunService.PreSimulation:Connect(stepSwimmers) -- tepat sebelum Roblox menerapkan pose tulang
	end
end

return FishModels
