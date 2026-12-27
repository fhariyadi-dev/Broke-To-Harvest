--!strict
-- ServerScriptService/Services/SignBuilder.luau
-- SEMUA PAPAN DI DESA & HUTAN: papan jalan, papan petak, papan nama bangunan, papan pengumuman, dan papan arah.
-- Bentuknya mesh yang ditampilkan ModelController; di sini hanya titik penanda, tabrakan tiang, dan tulisannya.
-- Muka papan = -Z. Tulisan ditulis di pelat tak terlihat yang menempel tepat di bidang kosong papan.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SignBuilder = {}

local INK = Color3.fromRGB(238, 230, 208)
local INK_SOFT = Color3.fromRGB(212, 202, 176)

-- Plate = pusat & ukuran bidang tulis; Posts = tiang { x, z, tebal, tinggi }; Spare = kotak cadangan { x, y, z, lebar, tinggi, dalam }
type Kind = { Plate: { number }, Both: boolean, Posts: { { number } }, Spare: { { number } } }
local KINDS: { [string]: Kind } = {
	PapanJalan = {
		Plate = { 0, 4.07, 0, 6.2, 2.1, 0.27 }, Both = true,
		Posts = { { -3.95, 0, 0.6, 7 }, { 3.95, 0, 0.6, 7 } },
		Spare = { { 0, 4.07, 0, 6.9, 2.4, 0.2 }, { -3.95, 3, 0, 0.5, 6.6, 0.5 }, { 3.95, 3, 0, 0.5, 6.6, 0.5 }, { 0, 7, 0, 9, 0.4, 2 } },
	},
	PapanPetak = {
		Plate = { 0, 2.6, 0, 3.4, 1.36, 0.19 }, Both = true,
		Posts = { { -1.55, 0.16, 0.3, 3.8 }, { 1.55, 0.16, 0.3, 3.8 } },
		Spare = { { 0, 2.6, 0, 3.8, 1.6, 0.14 }, { -1.55, 1.6, 0.16, 0.25, 3.6, 0.25 }, { 1.55, 1.6, 0.16, 0.25, 3.6, 0.25 } },
	},
	PapanNama = {
		Plate = { 0, 0, 0, 8.5, 1.7, 0.23 }, Both = false,
		Posts = {},
		Spare = { { 0, 0, 0, 10.4, 2.2, 0.2 } },
	},
	PapanPengumuman = {
		Plate = { 0, 5.1, 0.02, 6.6, 3.9, 0.02 }, Both = false,
		Posts = { { -3.95, 0, 0.65, 8.5 }, { 3.95, 0, 0.65, 8.5 } },
		Spare = { { 0, 5.1, 0.12, 7.3, 4.7, 0.16 }, { -3.95, 4, 0, 0.6, 8.4, 0.6 }, { 3.95, 4, 0, 0.6, 8.4, 0.6 }, { 0, 9.2, 0, 9.8, 0.4, 3 } },
	},
	TiangArah = {
		Plate = {}, Both = false,
		Posts = { { 0, 0, 1, 9 } },
		Spare = { { 0, 4.6, 0, 0.6, 9.6, 0.6 } },
	},
	BilahPapan = {
		Plate = { 2.7, 0, 0, 4.0, 0.86, 0.24 }, Both = true,
		Posts = {},
		Spare = { { 2.5, 0, 0, 5.6, 1.1, 0.18 } },
	},
}

local function box(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ensureSpare(kind: string)
	local folder = ReplicatedStorage:FindFirstChild("ModelCadangan")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ModelCadangan"
		folder.Parent = ReplicatedStorage
	end
	local home = folder :: Instance
	if home:FindFirstChild(kind) then
		return
	end
	local spare = Instance.new("Model")
	spare.Name = kind
	for _, b in ipairs(KINDS[kind].Spare) do
		local p = box("Cadangan", Vector3.new(b[4], b[5], b[6]), CFrame.new(b[1], b[2], b[3]), spare)
		p.Color = Color3.fromRGB(94, 70, 48)
		p.Material = Enum.Material.Wood
		p.CanCollide = false
	end
	spare.WorldPivot = CFrame.identity
	spare.Parent = home
end

-- Baris-baris tulisan rata tengah; Height = bagian tinggi papan (0..1)
export type Line = { Text: string, Height: number, Bold: boolean?, Soft: boolean? }
function SignBuilder.Write(plate: BasePart, lines: { Line }, both: boolean)
	local total = 0
	for _, line in ipairs(lines) do
		total += line.Height
	end
	for _, face in ipairs(if both then { Enum.NormalId.Front, Enum.NormalId.Back } else { Enum.NormalId.Front }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Tulisan" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = math.clamp(math.floor(360 / plate.Size.X), 45, 110)
		sg.LightInfluence = 0.8
		sg.MaxDistance = 220
		sg.Parent = plate
		local top = (1 - total) / 2
		for _, line in ipairs(lines) do
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromScale(0.02, top)
			label.Size = UDim2.fromScale(0.96, line.Height)
			label.Font = if line.Bold then Enum.Font.BuilderSansBold else Enum.Font.BuilderSansMedium
			label.Text = line.Text
			label.TextColor3 = if line.Soft then INK_SOFT else INK
			label.TextScaled = true
			label.Parent = sg
			top += line.Height
		end
	end
end

-- Pasang papan. Mengembalikan pelat tulisnya (tempat ProximityPrompt), atau titik penandanya bila papan tanpa tulisan.
function SignBuilder.Place(parent: Instance, kind: string, cf: CFrame, scale: number, title: string?, subtitle: string?): Part
	local spec = KINDS[kind]
	assert(spec, "jenis papan tidak dikenal: " .. kind)
	ensureSpare(kind)
	local anchor = box("Titik" .. kind, Vector3.new(0.2, 0.2, 0.2), cf, parent)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", kind)
	anchor:SetAttribute("Cadangan", kind)
	anchor:SetAttribute("Skala", scale)
	CollectionService:AddTag(anchor, "ModelDetail")
	for _, post in ipairs(spec.Posts) do
		local tall = post[4] * scale
		local solid = box("TabrakanPapan", Vector3.new(post[3] * scale, tall, post[3] * scale), cf * CFrame.new(post[1] * scale, tall / 2 - 0.3, post[2] * scale), parent)
		solid.Transparency = 1
	end
	if not title then
		return anchor
	end
	local at = spec.Plate
	local plate = box("Tulisan" .. kind, Vector3.new(at[4], at[5], at[6]) * scale, cf * CFrame.new(Vector3.new(at[1], at[2], at[3]) * scale), parent)
	plate.Transparency = 1
	plate.CanCollide = false
	plate.CanTouch = false
	plate.CastShadow = false
	if subtitle then
		SignBuilder.Write(plate, { { Text = title, Height = 0.5, Bold = true }, { Text = subtitle, Height = 0.27, Soft = true } }, spec.Both)
	else
		SignBuilder.Write(plate, { { Text = title, Height = 0.66, Bold = true } }, spec.Both)
	end
	return plate
end

-- Tiang papan arah. Tulisan tiap bilah dimulai di luar tiang, jadi tidak pernah tertutup batangnya.
function SignBuilder.PlaceSignpost(parent: Instance, pos: Vector3, blades: { { Text: string, To: Vector3 } })
	SignBuilder.Place(parent, "TiangArah", CFrame.new(pos) * CFrame.Angles(0, (pos.X * 0.37) % 0.6 - 0.3, 0), 1)
	for index, blade in ipairs(blades) do
		local dx, dz = blade.To.X - pos.X, blade.To.Z - pos.Z
		local cf = CFrame.new(pos + Vector3.new(0, 8.05 - (index - 1) * 1.4, 0)) * CFrame.Angles(0, math.atan2(-dz, dx), 0)
		SignBuilder.Place(parent, "BilahPapan", cf, 1, blade.Text)
	end
end

return SignBuilder
