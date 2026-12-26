--!strict
-- ServerScriptService/Services/GhibliMapBuilder.luau
-- Open World Luas (~2200x2400 stud) "Desa Harmoni" (PKM Roblox Semi-Fantasy):
--   * Maskot Ayam 3D "TANIRO (Sang Petani Agung)" sesuai desain mockup PKM (jengger, pial, paruh,
--     caping jerami bertangkai gandum, jubah merah, celemek kulit, & tongkat sabit berlentera)
--   * Pohon 3D Realistis Multi-Spesies (Oak/Beringin berakar & bercabang + Cemara/Pinus Gunung)
--   * Jalanan Lika-Liku Hutan & Pegunungan di luar pedesaan (Selatan, Timur, Barat, Utara)
--   * Pegunungan megah sebelum masuk ke pedesaan + Celah Lembah & Jembatan Kayu
--   * Zona Naskah Pertama: Lahan Penelitian Kampus (Greenhouse, Petak Uji, Dosen Pembimbing,
--     Jalan Pulang Hujan Berkabut & Gerbang Transisi Isekai)

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BuildingShellConfig = require(ReplicatedStorage.Configs.BuildingShellConfig)
local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))
local NPCRigFactory = require(script.Parent:WaitForChild("NPCRigFactory"))
local CustomAssetService = require(script.Parent:WaitForChild("CustomAssetService"))
local VillageDetailBuilder = require(script.Parent:WaitForChild("VillageDetailBuilder"))

local GhibliMapBuilder = {}

export type DialogNPCInfo = {
	Prompt: ProximityPrompt,
	Name: string,
	Role: string,
	Lines: { string },
}

local mapRoot: Model? = nil
local lanternLights: { PointLight } = {}
local lanternOrbs: { BasePart } = {}
local fireflyEmitters: { ParticleEmitter } = {}
local festivalDecorParts: { BasePart } = {}
local expansionVisuals: { [string]: { LockSign: Model?, Weeds: Folder?, Plots: { Model } } } = {}
local allPlotModels: { Model } = {}
local interactivePrompts: {
	Shops: { [string]: ProximityPrompt },
	Bed: ProximityPrompt?,
	Expansions: { [string]: ProximityPrompt },
	ResearchPortal: ProximityPrompt?,
	ResearchDesk: ProximityPrompt?,
	ResearchSamples: { { Prompt: ProximityPrompt, Id: string, Title: string, Note: string } },
	PlotSigns: { { Prompt: ProximityPrompt, Id: string } },
	WeatherStation: ProximityPrompt?,
	OrderBoard: ProximityPrompt?,
	HutDusts: { { Prompt: ProximityPrompt, Model: Model } },
	GloveChest: { Prompt: ProximityPrompt, Lid: BasePart, OpenCF: CFrame }?,
	DialogNPCs: { DialogNPCInfo },
	TrialStation: { Board: ProximityPrompt, BedA: { Soil: BasePart, Prompt: ProximityPrompt }, BedB: { Soil: BasePart, Prompt: ProximityPrompt } }?,
} = {
	Shops = {},
	Bed = nil,
	Expansions = {},
	ResearchPortal = nil,
	ResearchDesk = nil,
	ResearchSamples = {},
	PlotSigns = {},
	WeatherStation = nil,
	OrderBoard = nil,
	HutDusts = {},
	GloveChest = nil,
	DialogNPCs = {},
}

local function makePart(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame?,
	Position: Vector3?,
	Color: Color3?,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	p.Size = props.Size
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.CFrame then
		p.CFrame = props.CFrame
	elseif props.Position then
		p.Position = props.Position
	end
	if props.Color then
		p.Color = props.Color
	end
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Transparency ~= nil then
		p.Transparency = props.Transparency
	end
	if props.CanCollide ~= nil then
		p.CanCollide = props.CanCollide
	end
	if props.Shape then
		p.Shape = props.Shape
	end
	local maxDim = math.max(props.Size.X, props.Size.Y, props.Size.Z)
	if
		props.CanCollide == false
		or (props.Transparency ~= nil and props.Transparency > 0)
		or p.Material == Enum.Material.Neon
		or maxDim < 4.5
	then
		p.CastShadow = false
	end
	p.Parent = props.Parent
	return p
end

local function makeWedge(props: {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
	Parent: Instance,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name or "Wedge"
	w.Size = props.Size
	w.CFrame = props.CFrame
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.SmoothPlastic
	w.Anchored = true
	if props.Transparency ~= nil then
		w.Transparency = props.Transparency
	end
	if props.CanCollide ~= nil then
		w.CanCollide = props.CanCollide
	end
	w.Parent = props.Parent
	return w
end

-- Papan tulis kayu asli (SurfaceGui menempel langsung di kayu depan & belakang -> natural, BUKAN kartu AI melayang!)
local function addCarvedSign(board: BasePart, title: string, subtitle: string?, inkColor: Color3?)
	local mainInk = inkColor or Color3.fromRGB(252, 242, 218)
	local subInk = Color3.fromRGB(232, 218, 186)

	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "CarvedSign_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.LightInfluence = 0.35
		sg.Parent = board

		local pad = Instance.new("Frame")
		pad.Size = UDim2.fromScale(1, 1)
		pad.BackgroundTransparency = 1
		pad.Parent = sg

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -18, if subtitle then 0.56 else 0.86, 0)
		titleLbl.Position = UDim2.new(0, 9, if subtitle then 0.06 else 0.07, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.BuilderSansBold
		titleLbl.Text = title
		titleLbl.TextColor3 = mainInk
		titleLbl.TextStrokeColor3 = Color3.fromRGB(42, 28, 16)
		titleLbl.TextStrokeTransparency = 0.45
		titleLbl.TextScaled = true
		titleLbl.Parent = pad

		if subtitle then
			local subLbl = Instance.new("TextLabel")
			subLbl.Size = UDim2.new(1, -20, 0.34, 0)
			subLbl.Position = UDim2.new(0, 10, 0.60, 0)
			subLbl.BackgroundTransparency = 1
			subLbl.Font = Enum.Font.BuilderSans
			subLbl.Text = subtitle
			subLbl.TextColor3 = subInk
			subLbl.TextStrokeColor3 = Color3.fromRGB(36, 24, 14)
			subLbl.TextStrokeTransparency = 0.55
			subLbl.TextScaled = true
			subLbl.Parent = pad
		end
	end
end

-- Label nama melayang bergaya storybook bersih tanpa kotak gelap kaku (untuk NPC & bangunan utama)
local function addBillboard(parent: BasePart, title: string, subtitle: string?, yOffset: number?, _bgColor: Color3?, maxDist: number?)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SignBillboard"
	bb.Size = UDim2.fromOffset(240, if subtitle then 52 else 30)
	bb.StudsOffset = Vector3.new(0, yOffset or 4, 0)
	bb.MaxDistance = math.min(maxDist or 68, 95)
	bb.AlwaysOnTop = false
	bb.Parent = parent

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, 0, if subtitle then 0.60 else 1, 0)
	titleLabel.Position = UDim2.fromOffset(0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.BuilderSansBold
	titleLabel.Text = title
	titleLabel.TextColor3 = Color3.fromRGB(255, 248, 226)
	titleLabel.TextStrokeColor3 = Color3.fromRGB(34, 24, 16)
	titleLabel.TextStrokeTransparency = 0.2
	titleLabel.TextScaled = true
	titleLabel.Parent = bb

	if subtitle then
		local subLabel = Instance.new("TextLabel")
		subLabel.Size = UDim2.new(1, 0, 0.38, 0)
		subLabel.Position = UDim2.fromScale(0, 0.60)
		subLabel.BackgroundTransparency = 1
		subLabel.Font = Enum.Font.BuilderSans
		subLabel.Text = subtitle
		subLabel.TextColor3 = Color3.fromRGB(238, 224, 188)
		subLabel.TextStrokeColor3 = Color3.fromRGB(32, 22, 14)
		subLabel.TextStrokeTransparency = 0.3
		subLabel.TextScaled = true
		subLabel.Parent = bb
	end
end

local function setupGhibliLighting()
	Lighting.ClockTime = 8.5
	Lighting.GeographicLatitude = 24
	Lighting.Brightness = 2.45
	-- Cahaya bayangan dibuat netral-hangat; warna kebiruan/kehijauan membuat kayu & tanah tampak kelabu
	Lighting.Ambient = Color3.fromRGB(124, 120, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(146, 140, 126)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	Lighting.EnvironmentDiffuseScale = 0.3
	Lighting.EnvironmentSpecularScale = 0.15

	for _, child in ipairs(Lighting:GetChildren()) do
		if
			child:IsA("Atmosphere")
			or child:IsA("BloomEffect")
			or child:IsA("ColorCorrectionEffect")
			or child:IsA("SunRaysEffect")
			or child:IsA("Sky")
			or child:IsA("DepthOfFieldEffect")
		then
			child:Destroy()
		end
	end

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.24
	atmosphere.Offset = 0.28
	atmosphere.Color = Color3.fromRGB(216, 222, 226)
	atmosphere.Decay = Color3.fromRGB(238, 226, 198)
	atmosphere.Glare = 0.14
	atmosphere.Haze = 0.9
	atmosphere.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Brightness = 0.03
	cc.Contrast = 0.06
	cc.Saturation = 0.14
	cc.TintColor = Color3.fromRGB(255, 249, 236)
	cc.Parent = Lighting

	local sunRays = Instance.new("SunRaysEffect")
	sunRays.Intensity = 0.11
	sunRays.Spread = 0.65
	sunRays.Parent = Lighting

	local sky = Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 18
	sky.MoonAngularSize = 15
	sky.StarCount = 5000 -- Langit malam bertabur bintang melimpah!
	sky.Parent = Lighting
end

-- === POHON 3D REALISTIS MULTI-SPESIES (OAK BERCABANG & CEMARA GUNUNG — ANTI TUMPUK, ANTI ACAK-ACAKAN, & ANTI MELAYANG!) ===
local treeSeedCounter = 0
local placedTreeCoords: { { number } } = {}

-- Daftar zona terlarang pohon (rumah warga, toko, gubuk, kebun, greenhouse, lumbung, alun-alun, pos penelitian)
local TREE_BLOCKED_POINTS = {
	{ -98, -112, 26 }, -- RumahWarga_1
	{ -66, -112, 26 }, -- RumahWarga_2
	{ -34, -112, 26 }, -- RumahWarga_3
	{ 34, -112, 26 }, -- RumahWarga_4
	{ 66, -112, 26 }, -- RumahWarga_5
	{ 98, -112, 26 }, -- RumahWarga_6
	{ -100, -163, 26 }, -- RumahWarga_7
	{ -67, -163, 26 }, -- RumahWarga_8
	{ -35, -163, 26 }, -- RumahWarga_9
	{ 67, -163, 26 }, -- RumahWarga_10
	{ 100, -163, 26 }, -- RumahWarga_11
	{ 108, -42, 26 }, -- RumahWarga_Timur
	{ -108, -42, 26 }, -- Balai Desa
	{ -66, -42, 24 }, -- Toko Bibit
	{ -26, -47, 24 }, -- Toko Peralatan
	{ 26, -47, 24 }, -- Pasar Desa
	{ 66, -42, 24 }, -- Toko Pestisida
	{ 0, -10, 32 }, -- Alun-alun
	{ -102, 36, 30 }, -- Greenhouse
	{ -102, 74, 26 }, -- Lumbung
	{ -102, 104, 30 }, -- Kandang Ternak Besar (bebas pohon!)
	{ -124, 14, 22 }, -- Kincir Air
	{ -60, -295, 24 }, -- Kincir Angin
	{ 50, 2136, 36 }, -- Greenhouse Penelitian
	{ 0, 2134, 20 }, -- Gazebo Penelitian
	{ -72, 2141, 28 }, -- Laboratorium Lapangan
}

local function isClearForTree(x: number, z: number): boolean
	-- Jangan pernah menaruh pohon di dalam area 3 lahan pertanian utama & jalan paping kelilingnya!
	if x >= -96 and x <= 94 and z >= 6 and z <= 122 then
		return false
	end
	-- Jangan di dalam halaman Lahan Penelitian Kampus & koridor panjang Jalan Pulang Berkabut (Z = 1745..2174)!
	if x >= -126 and x <= 138 and z >= 2034 and z <= 2224 then
		return false
	end
	if math.abs(x) < 18 and z >= 1745 and z <= 2042 then
		return false
	end
	-- Jangan di atas jalan paping semen utama desa & gang paping permukiman warga!
	if math.abs(x) < 17 and z >= -160 and z <= 128 then
		return false
	end
	if math.abs(z + 10) < 16 and x >= -176 and x <= 150 then
		return false
	end
	if (math.abs(z + 86) < 10 or math.abs(z + 136) < 10) and math.abs(x) <= 108 then
		return false
	end
	-- Jangan di dalam badan air Sungai Selatan & Sungai Barat!
	if z >= 356 and z <= 424 then
		return false
	end
	if x >= -170 and x <= -118 and z >= -320 and z <= 388 then
		return false
	end
	-- Jangan di atas koridor Jalan Tanah Lika-Liku Selatan (diperpanjang hingga Z = 1005), Timur, Barat, & Utara!
	if z >= 110 and z <= 1005 then
		local roadX = TerrainBuilder.GetSouthRoadX(z)
		if math.abs(x - roadX) < 15.5 then
			return false
		end
	end
	if x >= 138 and x <= 790 then
		if math.abs(z - TerrainBuilder.GetEastTrailZ(x)) < 13.0 then
			return false
		end
	end
	if x <= -166 and x >= -790 then
		if math.abs(z - TerrainBuilder.GetWestTrailZ(x)) < 13.0 then
			return false
		end
	end
	if z <= -134 and z >= -750 then
		if math.abs(x - TerrainBuilder.GetNorthTrailX(z)) < 13.0 then
			return false
		end
	end
	-- Jaga area bangunan Gubuk Hutan, jalur batu pijakan teras + sepeda gubuk, serta titik berdiri TANIRO & titik bangun pemain!
	local hutPos = TerrainBuilder.GetForestHutPos()
	local tanPos = TerrainBuilder.GetForestTaniroPos()
	local wakePos = TerrainBuilder.GetForestWakePos()
	local mistPos = TerrainBuilder.GetForestMistPos()
	if (x - hutPos.X) * (x - hutPos.X) + (z - hutPos.Z) * (z - hutPos.Z) < (19.0 * 19.0) then
		return false
	end
	local porchClearX = hutPos.X - 13
	local porchClearZ = hutPos.Z - 2
	if (x - porchClearX) * (x - porchClearX) + (z - porchClearZ) * (z - porchClearZ) < (14.0 * 14.0) then
		return false
	end
	if (x - tanPos.X) * (x - tanPos.X) + (z - tanPos.Z) * (z - tanPos.Z) < (13.5 * 13.5) then
		return false
	end
	if (x - wakePos.X) * (x - wakePos.X) + (z - wakePos.Z) * (z - wakePos.Z) < (12.5 * 12.5) then
		return false
	end
	if (x - mistPos.X) * (x - mistPos.X) + (z - mistPos.Z) * (z - mistPos.Z) < (11.5 * 11.5) then
		return false
	end
	-- Cek jarak aman terhadap semua bangunan & rumah warga
	for _, bp in ipairs(TREE_BLOCKED_POINTS) do
		local dx = x - bp[1]
		local dz = z - bp[2]
		if (dx * dx + dz * dz) < (bp[3] * bp[3]) then
			return false
		end
	end
	-- Cek jarak minimal antar pohon (10.5 stud) agar pepohonan rapi alami, tidak tumpang-tindih acak-acakan!
	for _, pt in ipairs(placedTreeCoords) do
		local dx = x - pt[1]
		local dz = z - pt[2]
		if (dx * dx + dz * dz) < (10.5 * 10.5) then
			return false
		end
	end
	return true
end

-- Pohon lokal (mesh sendiri): batang tabrakan mengikuti bentuk batangnya. Isi: jari-jari, lalu titik-titik batang (x, y, z).
local LOCAL_TREES: { [string]: { Radius: number, Height: number, Crown: Color3, Points: { Vector3 } } } = {
	PohonMangga = { Radius = 0.95, Height = 12, Crown = Color3.fromRGB(62, 112, 48), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 6, 0) } },
	PohonJambu = { Radius = 0.55, Height = 9, Crown = Color3.fromRGB(96, 140, 70), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 5, 0) } },
	PohonTrembesi = { Radius = 1.4, Height = 17, Crown = Color3.fromRGB(86, 126, 58), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 9, 0) } },
	PohonRandu = { Radius = 0.95, Height = 18, Crown = Color3.fromRGB(116, 148, 74), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 13, 0) } },
	PohonPisang = { Radius = 0.7, Height = 8, Crown = Color3.fromRGB(104, 156, 66), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 7, 0) } },
	PohonKelapa = { Radius = 0.6, Height = 19, Crown = Color3.fromRGB(92, 138, 60), Points = { Vector3.new(0, -1, 0), Vector3.new(0.7, 6, 0.3), Vector3.new(2, 13, 0.6) } },
	PohonMahoni = { Radius = 0.9, Height = 21, Crown = Color3.fromRGB(74, 118, 52), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 9, 0) } },
	PohonBeringin = { Radius = 1.9, Height = 15, Crown = Color3.fromRGB(66, 106, 48), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 6, 0) } },
	PohonPinus = { Radius = 0.7, Height = 24, Crown = Color3.fromRGB(58, 96, 58), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 12, 0) } },
	PohonCemara = { Radius = 0.5, Height = 22, Crown = Color3.fromRGB(66, 104, 66), Points = { Vector3.new(0, -1, 0), Vector3.new(0, 11, 0) } },
	PohonPepaya = { Radius = 0.5, Height = 9, Crown = Color3.fromRGB(84, 140, 60), Points = { Vector3.new(0, -1, 0), Vector3.new(0.1, 8, 0.1) } },
}
-- Gaya lama "Oak" / "Pine" dipecah menjadi beberapa jenis supaya hutannya campuran
local TREE_MIX: { [string]: { string } } = {
	Oak = { "PohonMahoni", "PohonTrembesi", "PohonMangga", "PohonRandu", "PohonBeringin", "PohonJambu", "PohonMahoni", "PohonKelapa", "PohonRandu", "PohonPisang" },
	Pine = { "PohonPinus", "PohonCemara", "PohonPinus", "PohonMahoni", "PohonCemara" },
}
local WIDE_TREES: { [string]: number } = { PohonTrembesi = 11.5, PohonBeringin = 9.5, PohonMangga = 7 } -- jari-jari tajuk
local SMALL_TREES: { [string]: boolean } = { PohonMangga = true, PohonJambu = true, PohonPisang = true, PohonPepaya = true }
local recentTrees: { { Kind: string, X: number, Z: number } } = {}

-- Pilih jenis pohon yang berbeda dari tetangganya; pohon bertajuk lebar dijauhkan dari bangunan
local function pickTreeKind(style: string, x: number, z: number, scale: number, seed: number): string
	local mix = TREE_MIX[style] or TREE_MIX.Oak
	local pick, farthest = mix[1], -1
	for offset = 0, #mix - 1 do
		local kind = mix[(seed * 7 + offset) % #mix + 1]
		local fits = true
		local crown = WIDE_TREES[kind]
		if crown then
			for _, bp in ipairs(TREE_BLOCKED_POINTS) do
				local reach = bp[3] * 0.72 + crown * scale
				if (x - bp[1]) ^ 2 + (z - bp[2]) ^ 2 < reach * reach then
					fits = false
					break
				end
			end
		end
		if fits then
			local nearest = 90 * 90
			for index = #recentTrees, math.max(1, #recentTrees - 60), -1 do
				local other = recentTrees[index]
				if other.Kind == kind then
					nearest = math.min(nearest, (other.X - x) ^ 2 + (other.Z - z) ^ 2)
				end
			end
			if nearest > farthest then
				pick, farthest = kind, nearest
			end
		end
	end
	table.insert(recentTrees, { Kind = pick, X = x, Z = z })
	return pick
end

local placeLocalTree: (parent: Instance, kind: string, basePos: Vector3, scale: number, seed: number) -> ()

local function buildRealisticTree(parent: Instance, pos: Vector3, scale: number, style: string?)
	if not isClearForTree(pos.X, pos.Z) then
		return
	end
	-- Sampling 5 titik kontur Terrain di sekitar pangkal batang: tolak tebing vertikal & selalu tanam di titik TERENDAH lereng (0% melayang!)
	local gy0 = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local minGY = gy0
	local maxGY = gy0
	-- Hanya raycast 4 titik sudut bila di lereng bukit (tanah datar cukup 1x raycast -> 5x lebih cepat saat load!)
	if math.abs(gy0) > 1.0 then
		local gy1 = TerrainBuilder.GetGroundY(pos.X - 2.4, pos.Z)
		local gy2 = TerrainBuilder.GetGroundY(pos.X + 2.4, pos.Z)
		local gy3 = TerrainBuilder.GetGroundY(pos.X, pos.Z - 2.4)
		local gy4 = TerrainBuilder.GetGroundY(pos.X, pos.Z + 2.4)
		minGY = math.min(gy0, gy1, gy2, gy3, gy4)
		maxGY = math.max(gy0, gy1, gy2, gy3, gy4)
	end
	if (maxGY - minGY) > 4.2 or minGY < -0.8 then
		return
	end

	table.insert(placedTreeCoords, { pos.X, pos.Z })
	treeSeedCounter += 1
	local seed = treeSeedCounter
	local basePos = Vector3.new(pos.X, minGY, pos.Z)
	local species = if style and LOCAL_TREES[style] then style else pickTreeKind(style or (if seed % 3 == 0 then "Pine" else "Oak"), pos.X, pos.Z, scale, seed)
	-- Pohon buah aslinya kecil; di hutan pun jangan dibesarkan berlebihan
	placeLocalTree(parent, species, basePos, if SMALL_TREES[species] then math.min(scale, 1.25) else scale * 0.92, seed)
end

-- === MODEL DETAIL (TANIRO & BANGKU TAMAN) ===
-- Bentuk 3D-nya dibuat di layar pemain oleh ModelController. Di sini hanya titik penandanya, ditambah
-- model cadangan sederhana untuk perangkat/game yang tidak mengizinkan pembuatan mesh.
local function getSpareFolder(): Folder
	local spare = ReplicatedStorage:FindFirstChild("ModelCadangan")
	if spare then
		return spare :: Folder
	end
	local new = Instance.new("Folder")
	new.Name = "ModelCadangan"
	new.Parent = ReplicatedStorage
	return new
end

local function placeDetailModel(parent: Instance, modelName: string, spareName: string, groundCF: CFrame): Model
	local spare = Instance.new("Model")
	spare.Name = spareName
	spare.Parent = getSpareFolder()

	local anchor = makePart({
		Name = "TitikModelDetail",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = groundCF,
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", modelName)
	anchor:SetAttribute("Cadangan", spareName)
	CollectionService:AddTag(anchor, "ModelDetail")
	return spare
end

-- Baris tanaman lahan riset: bentuk detailnya (mesh) dibuat di layar pemain, sama seperti TANIRO.
local CROP_SPARE_COLORS: { [string]: { Color3 } } = {
	BarisJagung = { Color3.fromRGB(84, 146, 58), Color3.fromRGB(222, 190, 96) },
	BarisKubis = { Color3.fromRGB(104, 160, 92), Color3.fromRGB(160, 204, 130) },
	BarisCabai = { Color3.fromRGB(66, 124, 54), Color3.fromRGB(206, 48, 40) },
	BarisPadi = { Color3.fromRGB(136, 172, 72), Color3.fromRGB(214, 188, 96) },
	BarisStroberi = { Color3.fromRGB(70, 132, 58), Color3.fromRGB(214, 44, 52) },
	BarisTomat = { Color3.fromRGB(78, 138, 62), Color3.fromRGB(206, 58, 42) },
}
local function placeCropStrip(parent: Instance, kind: string, cf: CFrame)
	local spareFolder = getSpareFolder()
	if not spareFolder:FindFirstChild(kind) then
		local spare = Instance.new("Model")
		spare.Name = kind
		local cols = CROP_SPARE_COLORS[kind]
		local tall = if kind == "BarisJagung" or kind == "BarisTomat" then 4.6 elseif kind == "BarisPadi" then 2.2 else 1.3
		for i = 0, 5 do
			local x = -5 + i * 2
			for part = 1, 2 do
				local p = makePart({
					Name = "Tanaman",
					Size = if part == 1 then Vector3.new(1.1, tall, 1.1) else Vector3.new(0.5, 0.5, 0.5),
					CFrame = CFrame.new(x, if part == 1 then tall / 2 else tall * 0.8, if part == 1 then 0 else 0.35),
					Color = cols[part],
					Material = Enum.Material.Grass,
					CanCollide = false,
					Parent = spare,
				})
				local sm = Instance.new("SpecialMesh")
				sm.MeshType = Enum.MeshType.Sphere
				sm.Parent = p
			end
		end
		spare.WorldPivot = CFrame.identity
		spare.Parent = spareFolder
	end
	local anchor = makePart({
		Name = "TitikTanaman",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", kind)
	anchor:SetAttribute("Cadangan", kind)
	CollectionService:AddTag(anchor, "ModelDetail")
end

-- Titik penanda model yang cadangannya dipakai bersama (satu cadangan untuk banyak titik)
local function placeSharedAnchor(parent: Instance, kind: string, cf: CFrame, scale: number): BasePart
	local anchor = makePart({
		Name = "Titik" .. kind,
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", kind)
	anchor:SetAttribute("Cadangan", kind)
	anchor:SetAttribute("Skala", scale)
	CollectionService:AddTag(anchor, "ModelDetail")
	return anchor
end

local function addSpareBall(spare: Instance, size: Vector3, pos: Vector3, color: Color3)
	local p = makePart({ Name = "Daun", Size = size, Position = pos, Color = color, Material = Enum.Material.Grass, CanCollide = false, Parent = spare })
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
end

placeLocalTree = function(parent: Instance, kind: string, basePos: Vector3, scale: number, seed: number)
	local info = LOCAL_TREES[kind]
	local spareFolder = getSpareFolder()
	if not spareFolder:FindFirstChild(kind) then
		local spare = Instance.new("Model")
		spare.Name = kind
		local top = info.Points[#info.Points]
		-- Cadangan terbaik: pohon resmi Roblox. Bila itu pun tidak termuat, baru bentuk sederhana.
		local official = CustomAssetService.CloneSlot("Pohon", info.Height * 1.1, true)
		if official then
			local box, size = official:GetBoundingBox()
			official:PivotTo(CFrame.new(-box.Position.X, size.Y / 2 - box.Position.Y - 1.6, -box.Position.Z) * official:GetPivot())
			official.Parent = spare
		else
			makePart({ Name = "Batang", Size = Vector3.new(info.Height, info.Radius * 2, info.Radius * 2), CFrame = CFrame.new(0, info.Height / 2 - 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 88, 66), Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder, CanCollide = false, Parent = spare })
			for k = 0, 4 do
			local a = k * 2.4
			local reach = if k == 0 then 0 else info.Height * 0.16
			addSpareBall(spare, Vector3.new(1, 0.62, 1) * info.Height * 0.42, Vector3.new(top.X + math.cos(a) * reach, info.Height * (0.92 + (k % 2) * 0.12), top.Z + math.sin(a) * reach), info.Crown)
			end
		end
		spare.WorldPivot = CFrame.identity
		spare.Parent = spareFolder
	end

	local tree = Instance.new("Model")
	tree.Name = kind
	tree.Parent = parent
	-- Tiap pohon punya ukuran, arah hadap, dan kemiringan sendiri
	local size = scale * (0.84 + (seed * 37 % 33) / 100)
	local cf = CFrame.new(basePos - Vector3.new(0, 0.15, 0))
		* CFrame.Angles(math.rad((seed * 13 % 7) - 3) * 0.7, math.rad(seed * 137 % 360), math.rad((seed * 29 % 7) - 3) * 0.7)
	local anchor = placeSharedAnchor(tree, kind, cf, size)
	-- Warna daun sedikit berbeda tiap pohon: lebih tua, lebih muda, atau agak kekuningan
	local shade = 0.82 + (seed * 53 % 19) / 100
	local warm = (seed * 31 % 11) / 100
	anchor:SetAttribute("Warna", Color3.new(math.min(1, shade + warm), math.min(1, shade + warm * 0.35), shade - warm * 0.6))
	for i = 1, #info.Points - 1 do
		local a = cf * (info.Points[i] * size)
		local b = cf * (info.Points[i + 1] * size)
		local trunk = makePart({
			Name = "SlimTrunkCollider",
			Size = Vector3.new((b - a).Magnitude + 0.3, info.Radius * 2 * size, info.Radius * 2 * size),
			CFrame = CFrame.lookAt((a + b) / 2, b, Vector3.xAxis) * CFrame.Angles(0, math.rad(90), 0),
			Transparency = 1,
			Shape = Enum.PartType.Cylinder,
			Parent = tree,
		})
		trunk.CastShadow = false
	end
end

-- Bangunan dari BuildingShellConfig: dinding, lantai, kaca, atap, dan tabrakan perabotnya
local function buildShell(parent: Instance, shellName: string, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = shellName
	model.Parent = parent
	for _, item in ipairs(BuildingShellConfig[shellName]) do
		local row: any = item
		local partCF = cf * CFrame.new(row[2], row[3], row[4]) * CFrame.Angles(0, row[15], 0) * CFrame.Angles(row[14], 0, 0) * CFrame.Angles(0, 0, row[16])
		local props: any = {
			Name = row[1],
			Size = Vector3.new(row[5], row[6], row[7]),
			CFrame = partCF,
			Color = Color3.fromRGB(row[8], row[9], row[10]),
			Material = (Enum.Material :: any)[row[11]],
			Transparency = row[12],
			CanCollide = row[13],
			Parent = model,
		}
		local part: BasePart = if row[17] then makeWedge(props) else makePart(props)
		if row[12] > 0 then
			part.CastShadow = false
		end
	end
	return model
end

-- Kotak-kotak sederhana untuk model cadangan: x, y, z, lebar, tinggi, dalam, warna
local function fillSpare(spare: Model, cf: CFrame, boxes: any)
	for _, b in ipairs(boxes) do
		makePart({ Name = "Cadangan", Size = Vector3.new(b[4], b[5], b[6]), CFrame = cf * CFrame.new(b[1], b[2], b[3]), Color = b[7], Material = Enum.Material.Wood, CanCollide = false, Parent = spare })
	end
end

-- Gumpalan kabut lembut yang hanyut pelan (kabut di sekitar pemain sendiri diatur WeatherVFXController)
local function addMistBank(parent: Instance, name: string, pos: Vector3, size: Vector3, rate: number, puff: number, clear: number)
	local holder = makePart({
		Name = name,
		Size = size,
		Position = pos,
		Transparency = 1,
		CanCollide = false,
		Parent = parent,
	})
	holder.CanQuery = false
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "KabutHanyut"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.Color = ColorSequence.new(Color3.fromRGB(214, 220, 220), Color3.fromRGB(198, 206, 208))
	mist.LightInfluence = 1
	mist.LightEmission = 0
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, puff * 0.7),
		NumberSequenceKeypoint.new(1, puff * 1.35),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, clear),
		NumberSequenceKeypoint.new(0.7, clear + 0.015),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(14, 22)
	mist.Rate = rate
	mist.Speed = NumberRange.new(0.2, 0.7)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Acceleration = Vector3.new(0.05, 0, 0.02)
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-3, 3)
	mist.Parent = holder
end

-- === MASKOT TANIRO — SANG PETANI AGUNG (model Meshy "Harvest Guardian") ===
-- Menghadap `lookAtPos`, yaitu arah kabut tempat pemain pertama kali sadar di hutan.
local function buildTaniroChickenMascot(parent: Instance, pos: Vector3, lookAtPos: Vector3): ProximityPrompt
	local groundY = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local standPos = Vector3.new(pos.X, groundY, pos.Z)
	local cf = CFrame.lookAt(standPos, Vector3.new(lookAtPos.X, standPos.Y, lookAtPos.Z))

	local taniro = Instance.new("Model")
	taniro.Name = "NPC_TANIRO_Chicken3D"
	taniro.Parent = parent

	-- 1. Aura & Lingkaran Cahaya Emas di bawah kaki TANIRO
	local ring = makePart({
		Name = "TaniroAuraRing",
		Size = Vector3.new(0.18, 6.8, 6.8),
		CFrame = cf * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(246, 214, 118),
		Material = Enum.Material.Neon,
		Transparency = 0.52,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = taniro,
	})
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 144)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(154, 246, 178)),
	})
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	sparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparkles.Lifetime = NumberRange.new(1.4, 2.2)
	sparkles.Rate = 7
	sparkles.Speed = NumberRange.new(1.4, 2.8)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.Parent = ring

	-- Anchor permanen untuk ProximityPrompt & Billboard (langsung aktif tanpa menunggu async!)
	local promptAnchor = makePart({
		Name = "TaniroPromptAnchor",
		Size = Vector3.new(2.2, 5.2, 2.2),
		CFrame = cf * CFrame.new(0, 3.0, 0),
		Transparency = 1,
		CanCollide = false,
		Parent = taniro,
	})

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Sapa TANIRO"
	prompt.ObjectText = "TANIRO"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptAnchor

	addBillboard(promptAnchor, "TANIRO", "Sang Petani Agung", 5.4, nil, 90)

	-- Model cadangan TANIRO (hanya tampil bila mesh Meshy tidak bisa dibuat di perangkat pemain):
	--    Topi Caping Jerami + Bulir Padi & Jengger, Syal Merah Bercincin, Jubah & Celemek Emblem Daun,
	--    Sabuk Tali Tambang, Kantong Benih & Gulungan, Tangan Menyambut, & Tongkat Sabit Berlentera!)
	local mascot = placeDetailModel(taniro, "Taniro", "TANIRO", cf)

	local strawMain = Color3.fromRGB(216, 176, 94)
	local strawDark = Color3.fromRGB(164, 122, 54)
	local wheatGold = Color3.fromRGB(246, 206, 76)
	local featherCream = Color3.fromRGB(246, 232, 198)
	local featherGold = Color3.fromRGB(238, 184, 66)
	local combRed = Color3.fromRGB(214, 46, 40)
	local beakAmber = Color3.fromRGB(244, 162, 34)
	local talonIvory = Color3.fromRGB(238, 226, 196)
	local shawlCrimson = Color3.fromRGB(168, 52, 42)
	local robeEmerald = Color3.fromRGB(48, 102, 64)
	local robeDark = Color3.fromRGB(34, 72, 46)
	local apronCream = Color3.fromRGB(228, 212, 178)
	local leatherBrown = Color3.fromRGB(126, 78, 44)
	local ropeHemp = Color3.fromRGB(196, 160, 100)
	local brassGold = Color3.fromRGB(232, 188, 72)
	local woodStaffCol = Color3.fromRGB(104, 68, 38)
	local steelBlade = Color3.fromRGB(204, 212, 222)

	local function addSculpt(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material, meshType: Enum.MeshType?): Part
		local p = makePart({
			Name = name,
			Size = size,
			CFrame = cf * localCF,
			Color = col,
			Material = mat,
			CanCollide = false,
			Parent = mascot,
		})
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = meshType or Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end

	-- === A. SEPASANG KAKI & CAKAR AYAM PENJAGA 3 JARI PERKASA (Menapak Kokoh di Tanah!) ===
	for _, sideSign in ipairs({ -1, 1 }) do
		local lx = sideSign * 0.86
		makePart({
			Name = "RoosterShank",
			Size = Vector3.new(1.35, 0.44, 0.44),
			CFrame = cf * CFrame.new(lx, 0.72, 0.04) * CFrame.Angles(0, 0, math.rad(90)),
			Color = beakAmber,
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = mascot,
		})
		-- 3 Jari cakar depan menyebar + kuku cakar tajam + 1 taji belakang
		for toe = -1, 1 do
			local toeYaw = math.rad(-toe * 28 + sideSign * 6)
			local toeCF = CFrame.new(lx, 0.16, -0.05) * CFrame.Angles(0, toeYaw, 0) * CFrame.new(0, 0, -0.45)
			addSculpt("AvianToe", Vector3.new(0.28, 0.24, 0.86), toeCF, beakAmber, Enum.Material.SmoothPlastic)
			addSculpt("AvianClaw", Vector3.new(0.18, 0.18, 0.42), toeCF * CFrame.new(0, -0.02, -0.46) * CFrame.Angles(math.rad(-14), 0, 0), talonIvory, Enum.Material.SmoothPlastic)
		end
		addSculpt("RearSpur", Vector3.new(0.22, 0.20, 0.56), CFrame.new(lx, 0.18, 0.44), beakAmber, Enum.Material.SmoothPlastic)
	end

	-- === B. JUBAH PENJAGA BERLAPIS, CELEMEK EMBLEM DAUN, & SABUK TALI TAMBANG BESAR ===
	local bodyCore = addSculpt("GuardianTorsoCore", Vector3.new(2.75, 2.95, 2.45), CFrame.new(0, 2.75, 0.06), robeEmerald, Enum.Material.Fabric)
	mascot.PrimaryPart = bodyCore

	-- Rok jubah berlapis di bawah pinggang (menutupi paha dengan celah depan)
	makePart({
		Name = "RobeLowerSkirt",
		Size = Vector3.new(1.75, 2.92, 2.52),
		CFrame = cf * CFrame.new(0, 1.55, 0.10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = robeDark,
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	-- Lis emas tepi bawah jubah & panel kain depan berornamen
	makePart({
		Name = "RobeGoldHem",
		Size = Vector3.new(0.16, 2.98, 2.58),
		CFrame = cf * CFrame.new(0, 0.74, 0.10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = brassGold,
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	-- Celemek kain krem di dada & perut depan + bingkai kulit
	makePart({
		Name = "GuardianApronUpper",
		Size = Vector3.new(1.75, 1.65, 0.28),
		CFrame = cf * CFrame.new(0, 3.05, -1.16) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = apronCream,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = mascot,
	})
	makePart({
		Name = "GuardianApronLower",
		Size = Vector3.new(1.55, 1.48, 0.24),
		CFrame = cf * CFrame.new(0, 1.48, -1.24) * CFrame.Angles(math.rad(6), 0, 0),
		Color = apronCream,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = mascot,
	})
	-- Emblem 5-Helai Daun Hijau Terukir di Tengah Dada Celemek (persis Harvest Rooster Guardian!)
	local emblemBase = CFrame.new(0, 2.98, -1.32)
	addSculpt("LeafEmblemCenter", Vector3.new(0.24, 0.62, 0.10), emblemBase * CFrame.new(0, 0.14, 0), Color3.fromRGB(64, 158, 76), Enum.Material.SmoothPlastic)
	for _, sSign in ipairs({ -1, 1 }) do
		addSculpt("LeafEmblemMid", Vector3.new(0.20, 0.48, 0.09), emblemBase * CFrame.new(sSign * 0.22, 0.02, 0) * CFrame.Angles(0, 0, math.rad(sSign * -34)), Color3.fromRGB(76, 174, 84), Enum.Material.SmoothPlastic)
		addSculpt("LeafEmblemLow", Vector3.new(0.18, 0.40, 0.09), emblemBase * CFrame.new(sSign * 0.30, -0.18, 0) * CFrame.Angles(0, 0, math.rad(sSign * -58)), Color3.fromRGB(58, 146, 68), Enum.Material.SmoothPlastic)
	end

	-- Sabuk Tali Tambang Tebal Melilit Pinggang + Simpul Tengah & Rumbai (Twisted Rope Belt!)
	for seg = 0, 11 do
		local ang = math.rad(seg * 30)
		local rx = math.sin(ang) * 1.38
		local rz = math.cos(ang) * 1.24 + 0.05
		addSculpt(
			"RopeBeltStrand_" .. tostring(seg + 1),
			Vector3.new(0.56, 0.46, 0.56),
			CFrame.new(rx, 2.26 + ((seg % 2) * 0.06), rz),
			if seg % 2 == 0 then ropeHemp else strawDark,
			Enum.Material.Fabric
		)
	end
	-- Simpul tali besar di depan & 2 rumbai menjuntai
	addSculpt("RopeCentralKnot", Vector3.new(0.72, 0.58, 0.52), CFrame.new(-0.08, 2.24, -1.32), ropeHemp, Enum.Material.Fabric)
	addSculpt("RopeTasselL", Vector3.new(0.28, 0.92, 0.28), CFrame.new(-0.36, 1.68, -1.36) * CFrame.Angles(0, 0, math.rad(14)), ropeHemp, Enum.Material.Fabric)
	addSculpt("RopeTasselR", Vector3.new(0.28, 0.85, 0.28), CFrame.new(0.22, 1.72, -1.36) * CFrame.Angles(0, 0, math.rad(-12)), strawDark, Enum.Material.Fabric)

	-- === C. KANTONG BENIH PENUH BULIR PADI & GULUNGAN DI PINGGANG KANAN (+X) ===
	local pouchCF = CFrame.new(1.56, 1.76, -0.22)
	addSculpt("SeedPouchBody", Vector3.new(1.08, 1.15, 1.02), pouchCF, leatherBrown, Enum.Material.Leather)
	makePart({
		Name = "SeedPouchRim",
		Size = Vector3.new(0.24, 0.94, 0.94),
		CFrame = cf * pouchCF * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(98, 60, 34),
		Material = Enum.Material.Leather,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	-- Butiran benih emas & hijau melimpah di mulut kantong
	for b = 1, 7 do
		local bang = math.rad(b * 52)
		addSculpt(
			"PouchSeedGrain_" .. tostring(b),
			Vector3.new(0.24, 0.22, 0.24),
			pouchCF * CFrame.new(math.cos(bang) * 0.26, 0.66 + (b % 2) * 0.08, math.sin(bang) * 0.26),
			if b % 3 == 0 then Color3.fromRGB(116, 186, 86) else wheatGold,
			Enum.Material.SmoothPlastic
		)
	end
	-- Gulungan naskah & tangkai gandum menyembul dari kantong benih
	makePart({
		Name = "PouchScroll",
		Size = Vector3.new(0.86, 0.26, 0.26),
		CFrame = cf * pouchCF * CFrame.new(0.18, 0.84, 0.14) * CFrame.Angles(0, 0, math.rad(72)),
		Color = apronCream,
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	addSculpt("PouchWheatEar", Vector3.new(0.22, 0.78, 0.22), pouchCF * CFrame.new(-0.18, 0.98, -0.10) * CFrame.Angles(math.rad(-14), 0, math.rad(22)), wheatGold, Enum.Material.Grass)

	-- === D. PELINDUNG BAHU, SYAL MERAH TEBAL BERCINCIN EMAS, & EKOR BULU BELAKANG ===
	for _, sideSign in ipairs({ -1, 1 }) do
		addSculpt(
			"ShoulderPauldron",
			Vector3.new(1.12, 0.95, 1.28),
			CFrame.new(sideSign * 1.48, 3.68, 0.04) * CFrame.Angles(0, 0, math.rad(sideSign * -18)),
			leatherBrown,
			Enum.Material.Leather
		)
		addSculpt(
			"PauldronTrim",
			Vector3.new(1.18, 0.22, 1.32),
			CFrame.new(sideSign * 1.50, 3.28, 0.04) * CFrame.Angles(0, 0, math.rad(sideSign * -18)),
			brassGold,
			Enum.Material.Metal
		)
	end
	-- Syal/Selendang Bahu Merah Tebal melingkar leher + Cincin Emas di depan dada!
	addSculpt("ShawlCollarRing", Vector3.new(2.75, 0.92, 2.55), CFrame.new(0, 4.02, 0.02), shawlCrimson, Enum.Material.Fabric)
	addSculpt("ShawlFrontFold", Vector3.new(1.85, 0.72, 0.88), CFrame.new(0, 3.82, -1.04) * CFrame.Angles(math.rad(16), 0, 0), shawlCrimson, Enum.Material.Fabric)
	-- Cincin kancing emas di tengah syal depan
	makePart({
		Name = "ShawlGoldClaspRing",
		Size = Vector3.new(0.20, 0.62, 0.62),
		CFrame = cf * CFrame.new(0, 3.82, -1.46) * CFrame.Angles(0, math.rad(90), 0),
		Color = brassGold,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	addSculpt("ShawlClaspCenter", Vector3.new(0.32, 0.32, 0.24), CFrame.new(0, 3.82, -1.50), shawlCrimson, Enum.Material.Fabric)

	-- 3 Helai Ekor Ayam di belakang punggung
	for tIdx = -1, 1 do
		addSculpt(
			"RoosterTailPlume",
			Vector3.new(0.42, 1.55, 0.85),
			CFrame.new(tIdx * 0.36, 2.55, 1.48) * CFrame.Angles(math.rad(-38), math.rad(tIdx * 18), 0),
			if tIdx == 0 then combRed else featherGold,
			Enum.Material.SmoothPlastic
		)
	end

	-- === E. LENGAN KANAN MENYAMBUT TERBUKA (+X) & LENGAN KIRI MENGGENGGAM TONGKAT SABIT (-X) ===
	-- Lengan Kanan (+X — sisi kiri di pandangan pemain, pose terbuka ramah menyambut!)
	addSculpt("RightUpperArm", Vector3.new(0.88, 1.25, 0.88), CFrame.new(1.78, 3.32, -0.22) * CFrame.Angles(math.rad(-22), 0, math.rad(-38)), robeEmerald, Enum.Material.Fabric)
	addSculpt("RightSleeveCuff", Vector3.new(0.92, 0.45, 0.92), CFrame.new(2.26, 2.95, -0.58) * CFrame.Angles(math.rad(-32), 0, math.rad(-48)), leatherBrown, Enum.Material.Leather)
	local rHandCF = CFrame.new(2.74, 2.86, -0.98) * CFrame.Angles(math.rad(-14), math.rad(-28), math.rad(-18))
	addSculpt("RightPalmOpen", Vector3.new(0.68, 0.32, 0.72), rHandCF, featherCream, Enum.Material.SmoothPlastic)
	for f = -1.5, 1.5, 1 do
		addSculpt("RightFinger", Vector3.new(0.15, 0.16, 0.48), rHandCF * CFrame.new(f * 0.16, 0.04, -0.44) * CFrame.Angles(math.rad(14), math.rad(-f * 10), 0), featherCream, Enum.Material.SmoothPlastic)
	end
	addSculpt("RightThumb", Vector3.new(0.18, 0.16, 0.42), rHandCF * CFrame.new(-0.36, 0.08, -0.10) * CFrame.Angles(math.rad(12), math.rad(38), 0), featherCream, Enum.Material.SmoothPlastic)

	-- Lengan Kiri (-X — sisi kanan di pandangan pemain, memegang erat tongkat sabit!)
	addSculpt("LeftUpperArm", Vector3.new(0.88, 1.28, 0.88), CFrame.new(-1.54, 3.26, -0.35) * CFrame.Angles(math.rad(-34), 0, math.rad(18)), robeEmerald, Enum.Material.Fabric)
	addSculpt("LeftSleeveCuff", Vector3.new(0.92, 0.44, 0.92), CFrame.new(-1.58, 2.86, -0.96) * CFrame.Angles(math.rad(-54), 0, math.rad(12)), leatherBrown, Enum.Material.Leather)
	addSculpt("LeftGripHand", Vector3.new(0.68, 0.62, 0.68), CFrame.new(-1.62, 2.88, -1.28), featherCream, Enum.Material.SmoothPlastic)

	-- === F. KEPALA AYAM PENJAGA BERBULU, PARUH MELENGKUNG, & TOPI CAPING JERAMI BERHIAS PADI & JENGGER! ===
	addSculpt("RoosterHeadBase", Vector3.new(1.75, 1.62, 1.72), CFrame.new(0, 4.78, -0.06), featherCream, Enum.Material.SmoothPlastic)
	-- Rumbai bulu pipi & janggut bulu khas rooster guardian
	for cheek = -2, 2 do
		addSculpt(
			"CheekFeatherPlume_" .. tostring(cheek + 3),
			Vector3.new(0.38, 0.64, 0.46),
			CFrame.new(cheek * 0.34, 4.42, -0.78 + math.abs(cheek) * 0.14) * CFrame.Angles(math.rad(18), math.rad(cheek * -22), math.rad(cheek * 12)),
			if math.abs(cheek) == 1 then featherGold else featherCream,
			Enum.Material.SmoothPlastic
		)
	end
	-- Paruh melengkung emas gagah & pial merah di dagu
	addSculpt("RoosterUpperBeak", Vector3.new(0.56, 0.44, 0.96), CFrame.new(0, 4.68, -1.04) * CFrame.Angles(math.rad(-14), 0, 0), beakAmber, Enum.Material.SmoothPlastic)
	addSculpt("RoosterLowerBeak", Vector3.new(0.42, 0.28, 0.66), CFrame.new(0, 4.46, -0.92) * CFrame.Angles(math.rad(10), 0, 0), Color3.fromRGB(222, 136, 26), Enum.Material.SmoothPlastic)
	for _, ws in ipairs({ -0.22, 0.22 }) do
		addSculpt("RoosterWattle", Vector3.new(0.24, 0.42, 0.24), CFrame.new(ws, 4.28, -0.94), combRed, Enum.Material.SmoothPlastic)
		addSculpt("RoosterEye", Vector3.new(0.24, 0.28, 0.20), CFrame.new(ws * 2.4, 4.94, -0.82), Color3.fromRGB(24, 24, 28), Enum.Material.SmoothPlastic)
		addSculpt("RoosterEyeGlint", Vector3.new(0.08, 0.08, 0.08), CFrame.new(ws * 2.4 + 0.04, 5.00, -0.90), Color3.fromRGB(255, 255, 255), Enum.Material.Neon)
	end

	-- TOPI CAPING ANYAMAN JERAMI LEBAR (3 Tingkat Kerucut Halus + 12 Rusuk Bambu + Jengger & Bulir Padi di Puncak!)
	local hatBaseY = 5.38
	addSculpt("CapingBrimWide", Vector3.new(4.35, 0.62, 4.35), CFrame.new(0, hatBaseY, -0.06) * CFrame.Angles(math.rad(7), 0, 0), strawMain, Enum.Material.WoodPlanks)
	addSculpt("CapingMidCone", Vector3.new(3.15, 0.88, 3.15), CFrame.new(0, hatBaseY + 0.34, -0.02) * CFrame.Angles(math.rad(7), 0, 0), strawMain, Enum.Material.WoodPlanks)
	addSculpt("CapingTopCrown", Vector3.new(1.85, 0.92, 1.85), CFrame.new(0, hatBaseY + 0.72, 0.02) * CFrame.Angles(math.rad(7), 0, 0), strawDark, Enum.Material.WoodPlanks)
	-- 12 Rusuk anyaman bambu radial di permukaan topi caping
	for r = 0, 11 do
		local rAng = math.rad(r * 30)
		makePart({
			Name = "CapingWovenRib_" .. tostring(r + 1),
			Size = Vector3.new(0.08, 0.08, 2.05),
			CFrame = cf * CFrame.new(0, hatBaseY + 0.42, -0.04) * CFrame.Angles(math.rad(7), rAng, 0) * CFrame.Angles(math.rad(-25), 0, 0) * CFrame.new(0, 0, -1.05),
			Color = strawDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = mascot,
		})
	end
	-- Jengger Merah Ayam & 3 Tangkai Bulir Padi Emas di Puncak Topi Caping (ikonik Harvest Rooster Guardian!)
	for c = -1, 1 do
		addSculpt(
			"HatRoosterComb_" .. tostring(c + 2),
			Vector3.new(0.24, 0.66 - math.abs(c) * 0.14, 0.42),
			CFrame.new(-0.18, hatBaseY + 1.28, c * 0.28) * CFrame.Angles(math.rad(c * 14), 0, math.rad(10)),
			combRed,
			Enum.Material.SmoothPlastic
		)
	end
	for w = 1, 3 do
		local wOff = (w - 2) * 0.22
		addSculpt(
			"HatWheatStalk_" .. tostring(w),
			Vector3.new(0.24, 1.15, 0.24),
			CFrame.new(0.32 + wOff * 0.5, hatBaseY + 1.32, wOff * 0.4) * CFrame.Angles(math.rad(-14 + w * 8), 0, math.rad(-36 - w * 10)),
			wheatGold,
			Enum.Material.Grass
		)
	end

	-- === G. TONGKAT SABIT KAYU BERLEKUK + BURUNG KECIL + LENTERA GANTUNG MENYALA DI TANGAN KIRI (-X)! ===
	local staffX = -1.66
	local staffZ = -1.30
	-- Batang tongkat kayu tua 2 segmen sedikit berlekuk alami + lilitan tali
	makePart({
		Name = "ScytheStaffLower",
		Size = Vector3.new(3.6, 0.28, 0.28),
		CFrame = cf * CFrame.new(staffX, 1.85, staffZ) * CFrame.Angles(0, 0, math.rad(92)),
		Color = woodStaffCol,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	makePart({
		Name = "ScytheStaffUpper",
		Size = Vector3.new(3.5, 0.30, 0.30),
		CFrame = cf * CFrame.new(staffX - 0.08, 5.15, staffZ - 0.04) * CFrame.Angles(0, 0, math.rad(88)),
		Color = woodStaffCol,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = mascot,
	})
	-- Lilitan tali jerami di puncak tangkai sabit
	for wIdx = 1, 3 do
		addSculpt("StaffCordWrap", Vector3.new(0.42, 0.16, 0.42), CFrame.new(staffX - 0.10, 6.25 + wIdx * 0.14, staffZ - 0.05), ropeHemp, Enum.Material.Fabric)
	end
	-- Bilah Sabit Panen Melengkung Perak (3 segmen lengkung tajam ke luar!)
	makePart({
		Name = "ScytheBladeBase",
		Size = Vector3.new(1.45, 0.56, 0.12),
		CFrame = cf * CFrame.new(staffX - 0.72, 6.62, staffZ - 0.05) * CFrame.Angles(0, 0, math.rad(-14)),
		Color = steelBlade,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	makePart({
		Name = "ScytheBladeMid",
		Size = Vector3.new(1.45, 0.44, 0.10),
		CFrame = cf * CFrame.new(staffX - 1.65, 6.08, staffZ - 0.05) * CFrame.Angles(0, 0, math.rad(-52)),
		Color = steelBlade,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	makeWedge({
		Name = "ScytheBladeTip",
		Size = Vector3.new(0.10, 1.05, 0.36),
		CFrame = cf * CFrame.new(staffX - 2.18, 5.22, staffZ - 0.05) * CFrame.Angles(0, math.rad(90), math.rad(168)),
		Color = Color3.fromRGB(226, 234, 244),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	-- Patung Burung Kecil Bertengger di Puncak Tongkat Sabit (persis Harvest Rooster Guardian!)
	addSculpt("StaffBirdBody", Vector3.new(0.46, 0.36, 0.62), CFrame.new(staffX - 0.08, 6.96, staffZ - 0.08) * CFrame.Angles(math.rad(-16), math.rad(-18), 0), featherGold, Enum.Material.Wood)
	addSculpt("StaffBirdHead", Vector3.new(0.32, 0.32, 0.32), CFrame.new(staffX - 0.02, 7.16, staffZ - 0.28), featherCream, Enum.Material.Wood)
	addSculpt("StaffBirdBeak", Vector3.new(0.12, 0.10, 0.22), CFrame.new(staffX + 0.02, 7.14, staffZ - 0.46), beakAmber, Enum.Material.Wood)

	-- Lentera Persegi Gantung Berbingkai Besi + Cahaya Panen Hangat di Bawah Pangkal Sabit!
	local lanternPos = CFrame.new(staffX - 0.34, 5.42, staffZ - 0.22)
	makePart({
		Name = "LanternHook",
		Size = Vector3.new(0.08, 0.48, 0.08),
		CFrame = cf * lanternPos * CFrame.new(0, 0.68, 0),
		Color = Color3.fromRGB(54, 56, 62),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	makePart({
		Name = "LanternIronTop",
		Size = Vector3.new(0.76, 0.16, 0.76),
		CFrame = cf * lanternPos * CFrame.new(0, 0.44, 0),
		Color = Color3.fromRGB(54, 56, 62),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	makePart({
		Name = "LanternIronBottom",
		Size = Vector3.new(0.72, 0.14, 0.72),
		CFrame = cf * lanternPos * CFrame.new(0, -0.44, 0),
		Color = Color3.fromRGB(54, 56, 62),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = mascot,
	})
	local staffLantern = makePart({
		Name = "TaniroStaffLantern",
		Size = Vector3.new(0.56, 0.78, 0.56),
		CFrame = cf * lanternPos,
		Color = Color3.fromRGB(255, 224, 132),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = mascot,
	})
	local staffLight = Instance.new("PointLight")
	staffLight.Color = Color3.fromRGB(255, 218, 124)
	staffLight.Brightness = 1.45
	staffLight.Range = 22
	staffLight.Shadows = false
	staffLight.Parent = staffLantern

	return prompt
end

-- === TANAMAN 3D REALISTIS UNTUK PETAK PENELITIAN & RUMAH KACA (CUSTOM 3D ASSET + SCULPTED SPECIALMESH!) ===
local function makeOrganicMesh(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, meshType: Enum.MeshType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = meshType or Enum.MeshType.Sphere
	sm.Parent = p
	p.Parent = parent
	return p
end

local function buildResearchRealisticCrop(parent: Instance, pos: Vector3, kind: string)
	-- 1. Coba pakai aset 3D Studio Toolbox dari ServerStorage/CustomAssets bila tersedia!
	local slotName = "Tanaman_" .. kind
	local targetH = 1.8
	if kind == "Jagung" then
		targetH = 5.0
	elseif kind == "Tomat" then
		targetH = 3.2
	end
	local customCrop = CustomAssetService.CloneSlot(slotName, targetH, true)
	if customCrop then
		customCrop:PivotTo(CFrame.new(pos))
		local boxCF, boxSize = customCrop:GetBoundingBox()
		local bottomY = boxCF.Position.Y - boxSize.Y / 2
		customCrop:PivotTo(customCrop:GetPivot() + Vector3.new(0, pos.Y - bottomY, 0))
		customCrop.Parent = parent
		return
	end

	local crop = Instance.new("Model")
	crop.Name = "Crop3D_" .. kind
	crop.Parent = parent

	-- Gundukan tanah subur 3D di pangkal akar
	makeOrganicMesh(
		crop,
		"SoilMound",
		Vector3.new(1.85, 0.52, 1.85),
		CFrame.new(pos + Vector3.new(0, 0.08, 0)),
		Color3.fromRGB(84, 58, 36),
		Enum.Material.Ground,
		Enum.MeshType.Sphere
	)

	local seedYaw = math.rad(((math.floor(pos.X * 13 + pos.Z * 7)) % 360))

	if kind == "Jagung" then
		-- JAGUNG 3D REALISTIS: Batang silinder beruas + 8 helai daun pita melengkung 2-segmen + 2 tongkol berklobot + rumbai emas
		local stalkH = 4.9
		makePart({
			Name = "CornStalkLower",
			Size = Vector3.new(2.8, 0.34, 0.34),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.35, 0)) * CFrame.Angles(0, seedYaw, math.rad(90)),
			Color = Color3.fromRGB(76, 134, 50),
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = crop,
		})
		makePart({
			Name = "CornStalkUpper",
			Size = Vector3.new(2.4, 0.24, 0.24),
			CFrame = CFrame.new(pos + Vector3.new(0, 3.75, 0)) * CFrame.Angles(0, seedYaw, math.rad(90)),
			Color = Color3.fromRGB(96, 156, 62),
			Material = Enum.Material.Grass,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = crop,
		})

		-- 8 helai daun jagung organik melengkung alami (pangkal naik -> ujung merunduk)
		local leafGreens = {
			Color3.fromRGB(64, 128, 48),
			Color3.fromRGB(78, 146, 56),
			Color3.fromRGB(92, 158, 64),
		}
		for i = 1, 8 do
			local ang = seedYaw + math.rad(i * 137.5)
			local yBase = 0.72 + i * 0.48
			local lenScale = 1.05 - math.abs(i - 4.5) * 0.08
			local lCol = leafGreens[(i % #leafGreens) + 1]

			local innerCF = CFrame.new(pos + Vector3.new(0, yBase, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.Angles(math.rad(28), 0, 0)
				* CFrame.new(0, 0, -0.78 * lenScale)
			makeOrganicMesh(
				crop,
				"CornLeafBase",
				Vector3.new(0.46, 0.10, 1.65 * lenScale),
				innerCF,
				lCol,
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)

			local tipCF = CFrame.new(pos + Vector3.new(0, yBase, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.new(0, 0.42 * lenScale, -1.45 * lenScale)
				* CFrame.Angles(math.rad(-26), 0, 0)
				* CFrame.new(0, 0, -0.58 * lenScale)
			makeOrganicMesh(
				crop,
				"CornLeafTip",
				Vector3.new(0.34, 0.08, 1.25 * lenScale),
				tipCF,
				Color3.fromRGB(98, 164, 68),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end

		-- 2 Tongkol jagung emas berisi + kelobot daun pembungkus + rambut jagung
		for cIdx = 1, 2 do
			local cobAng = seedYaw + math.rad(cIdx * 155 + 25)
			local cobY = if cIdx == 1 then 2.35 else 3.05
			local cobCF = CFrame.new(pos + Vector3.new(0, cobY, 0))
				* CFrame.Angles(0, cobAng, 0)
				* CFrame.new(0, 0, -0.34)
				* CFrame.Angles(math.rad(30), 0, 0)
			makeOrganicMesh(
				crop,
				"CornCob",
				Vector3.new(0.46, 1.22, 0.46),
				cobCF,
				Color3.fromRGB(246, 206, 68),
				Enum.Material.Pebble,
				Enum.MeshType.Sphere
			)
			-- Kelobot hijau memeluk pangkal tongkol
			for h = -1, 1, 2 do
				makeOrganicMesh(
					crop,
					"CornHusk",
					Vector3.new(0.28, 1.05, 0.16),
					cobCF * CFrame.new(h * 0.18, -0.14, 0.08) * CFrame.Angles(math.rad(-10), 0, math.rad(h * -14)),
					Color3.fromRGB(112, 168, 72),
					Enum.Material.LeafyGrass,
					Enum.MeshType.Sphere
				)
			end
			-- Rambut jagung keemasan di ujung tongkol
			makeOrganicMesh(
				crop,
				"CornSilk",
				Vector3.new(0.18, 0.36, 0.18),
				cobCF * CFrame.new(0, 0.64, 0),
				Color3.fromRGB(218, 174, 88),
				Enum.Material.Grass,
				Enum.MeshType.Sphere
			)
		end

		-- Rumbai bunga pucuk jagung (tassel) bercabang lembut
		makeOrganicMesh(
			crop,
			"CornTasselCore",
			Vector3.new(0.22, 0.95, 0.22),
			CFrame.new(pos + Vector3.new(0, stalkH + 0.32, 0)),
			Color3.fromRGB(224, 194, 102),
			Enum.Material.Grass,
			Enum.MeshType.Sphere
		)
		for t = 1, 4 do
			local tAng = seedYaw + math.rad(t * 90)
			makeOrganicMesh(
				crop,
				"CornTasselBranch",
				Vector3.new(0.14, 0.68, 0.14),
				CFrame.new(pos + Vector3.new(0, stalkH + 0.18, 0))
					* CFrame.Angles(0, tAng, 0)
					* CFrame.Angles(math.rad(-34), 0, 0)
					* CFrame.new(0, 0.24, 0),
				Color3.fromRGB(216, 186, 94),
				Enum.Material.Grass,
				Enum.MeshType.Sphere
			)
		end
	elseif kind == "Tomat" then
		-- TOMAT 3D REALISTIS (untuk koleksi dalam Rumah Kaca!): Ajir bambu + rimbun daun organik + buah tomat merah mengilap
		makePart({
			Name = "TomatoStake",
			Size = Vector3.new(3.2, 0.18, 0.18),
			CFrame = CFrame.new(pos + Vector3.new(0.15, 1.55, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(152, 114, 72),
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = crop,
		})
		for i = 1, 7 do
			local ang = seedYaw + math.rad(i * 52)
			local r = if i <= 4 then 0.52 else 0.34
			local y = 0.72 + (i % 4) * 0.56
			makeOrganicMesh(
				crop,
				"TomatoFoliage",
				Vector3.new(1.05, 0.76, 1.05),
				CFrame.new(pos + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r)) * CFrame.Angles(0, ang, math.rad(16)),
				if i % 2 == 0 then Color3.fromRGB(64, 132, 56) else Color3.fromRGB(84, 152, 68),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end
		for f = 1, 5 do
			local fAng = seedYaw + math.rad(f * 72 + 18)
			local fy = 0.85 + (f % 3) * 0.55
			makeOrganicMesh(
				crop,
				"TomatoFruit",
				Vector3.new(0.42, 0.38, 0.42),
				CFrame.new(pos + Vector3.new(math.cos(fAng) * 0.62, fy, math.sin(fAng) * 0.62)),
				Color3.fromRGB(224, 54, 44),
				Enum.Material.SmoothPlastic,
				Enum.MeshType.Sphere
			)
		end
	else
		-- KUBIS / SAWI ORGANIK 3D REALISTIS: 3 lapis kelopak daun melengkung organik + kepala kubis bulat segar
		-- Lapis 1 (luar): 7 daun lebar menyebar melengkung ke luar
		for i = 1, 7 do
			local ang = seedYaw + math.rad((i / 7) * 360)
			local cf = CFrame.new(pos + Vector3.new(0, 0.44, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.new(0, 0, -0.78)
				* CFrame.Angles(math.rad(-32), 0, 0)
			makeOrganicMesh(
				crop,
				"CabbageOuterLeaf",
				Vector3.new(1.18, 0.22, 1.48),
				cf,
				Color3.fromRGB(62, 126, 56),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end
		-- Lapis 2 (tengah): 6 daun hijau zamrud menangkup ke atas
		for i = 1, 6 do
			local ang = seedYaw + math.rad((i / 6) * 360 + 28)
			local cf = CFrame.new(pos + Vector3.new(0, 0.66, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.new(0, 0, -0.52)
				* CFrame.Angles(math.rad(-56), 0, 0)
			makeOrganicMesh(
				crop,
				"CabbageMidLeaf",
				Vector3.new(0.96, 0.20, 1.18),
				cf,
				Color3.fromRGB(92, 158, 76),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end
		-- Lapis 3 (inti): Kepala kubis bulat padat + 3 daun pucuk memeluk
		makeOrganicMesh(
			crop,
			"CabbageHeart",
			Vector3.new(1.12, 0.96, 1.12),
			CFrame.new(pos + Vector3.new(0, 0.68, 0)),
			Color3.fromRGB(148, 204, 114),
			Enum.Material.LeafyGrass,
			Enum.MeshType.Sphere
		)
		for i = 1, 3 do
			local ang = seedYaw + math.rad(i * 120 + 15)
			makeOrganicMesh(
				crop,
				"CabbageInnerLeaf",
				Vector3.new(0.76, 0.18, 0.88),
				CFrame.new(pos + Vector3.new(0, 0.82, 0))
					* CFrame.Angles(0, ang, 0)
					* CFrame.new(0, 0, -0.34)
					* CFrame.Angles(math.rad(-72), 0, 0),
				Color3.fromRGB(124, 186, 98),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end
	end
end

-- === PEMBANTU JALAN TANAH LIKA-LIKU MULUS (JALUR TANAH JELAS, ZERO RUMPUT, ANTI-TENGGELAM!) ===
local function layWindingRoadSegment(parent: Instance, p1: Vector3, p2: Vector3, width: number, color: Color3, material: Enum.Material)
	local flatP1 = Vector3.new(p1.X, 0, p1.Z)
	local flatP2 = Vector3.new(p2.X, 0, p2.Z)
	local dist = (flatP2 - flatP1).Magnitude
	if dist < 0.5 then
		return
	end
	local mid = (flatP1 + flatP2) / 2
	-- Tambah overlap +3.6 stud agar tikungan tidak pernah berlubang!
	local segLen = dist + 3.6
	-- Permukaan atas di Y = 0.36 (jelas di atas tanah Y = 0.0), pondasi tebal sampai Y = -2.44
	local cf = CFrame.lookAt(Vector3.new(mid.X, -1.04, mid.Z), Vector3.new(flatP2.X, -1.04, flatP2.Z))
	makePart({
		Name = "WindingRoadSlab",
		Size = Vector3.new(width, 2.8, segLen),
		CFrame = cf,
		Color = color,
		Material = material,
		Parent = parent,
	})
	-- Jalur tapak tanah padat lebih terang di bagian tengah jalan agar tampak alami seperti jalan setapak pedesaan!
	local trackCF = CFrame.lookAt(Vector3.new(mid.X, 0.37, mid.Z), Vector3.new(flatP2.X, 0.37, flatP2.Z))
	makePart({
		Name = "DirtFootpathTrack",
		Size = Vector3.new(width * 0.56, 0.08, segLen - 0.3),
		CFrame = trackCF,
		Color = Color3.fromRGB(178, 146, 104),
		Material = Enum.Material.Ground,
		CanCollide = false,
		Parent = parent,
	})
end

-- === JEMBATAN KAYU-BATU LENGKUNG 3D REALISTIS (ELEVATED ARCH, 0% PASIR MENEMBUS PAPAN + SUPPORT SLOT 'Jembatan'!) ===
local function buildRealisticArchedBridge(parent: Instance, bridgeName: string, startXZ: Vector3, endXZ: Vector3, width: number)
	local pStart = Vector3.new(startXZ.X, 0, startXZ.Z)
	local pEnd = Vector3.new(endXZ.X, 0, endXZ.Z)
	local spanVec = pEnd - pStart
	local spanLen = spanVec.Magnitude
	local mid = (pStart + pEnd) / 2
	local baseCF = CFrame.lookAt(mid, pEnd)

	local bridge = Instance.new("Model")
	bridge.Name = bridgeName
	bridge:SetAttribute("AssetSlot", "Jembatan")
	bridge:SetAttribute("SlotCFrame", baseCF * CFrame.new(0, 0.4, 0))
	bridge:SetAttribute("SlotSize", Vector3.new(width + 2, 10, spanLen + 4))
	bridge.Parent = parent

	local halfW = width / 2
	local archRise = 2.45
	local baseY = 1.12 -- Ditinggikan jelas di atas jalan tanah (Y=0.36) agar 0% ujung jembatan tenggelam!
	local segments = 14

	local woodDark = Color3.fromRGB(98, 66, 40)
	local woodPlankA = Color3.fromRGB(138, 98, 62)
	local woodPlankB = Color3.fromRGB(126, 88, 54)
	local stoneMain = Color3.fromRGB(132, 128, 120)
	local stoneCap = Color3.fromRGB(154, 150, 140)
	local ropeCol = Color3.fromRGB(186, 154, 102)

	-- 1. Pondasi Batu (Abutment), Tanjakan Papan Masuk Mulus (Approach Ramp), & Pilar Lentera di 4 Sudut!
	local rampLen = 6.2
	local roadTopY = 0.34
	for _, endSign in ipairs({ -1, 1 }) do
		local endZ = endSign * (spanLen / 2 + 0.8)
		makePart({
			Name = "StoneAbutment",
			Size = Vector3.new(width + 3.4, 21.0, 4.8),
			CFrame = baseCF * CFrame.new(0, baseY - 10.4, endZ),
			Color = stoneMain,
			Material = Enum.Material.Cobblestone,
			Parent = bridge,
		})

		-- Tanjakan kayu landai dari permukaan jalan tanah (Y = 0.34) naik mulus ke lantai jembatan (Y = 1.12)!
		local zA = if endSign == -1 then (-spanLen / 2 - rampLen) else (spanLen / 2)
		local zB = if endSign == -1 then (-spanLen / 2) else (spanLen / 2 + rampLen)
		local yA = if endSign == -1 then roadTopY else baseY
		local yB = if endSign == -1 then baseY else roadTopY
		local rMidZ = (zA + zB) * 0.5
		local rMidY = (yA + yB) * 0.5
		local rPitch = math.atan2(yB - yA, zB - zA)
		local rActualLen = math.sqrt((zB - zA) * (zB - zA) + (yB - yA) * (yB - yA)) + 0.25
		local rampCF = baseCF * CFrame.new(0, rMidY, rMidZ) * CFrame.Angles(-rPitch, 0, 0)

		makePart({
			Name = "BridgeApproachRamp",
			Size = Vector3.new(width, 0.65, rActualLen),
			CFrame = rampCF * CFrame.new(0, -0.32, 0),
			Color = woodPlankA,
			Material = Enum.Material.WoodPlanks,
			Parent = bridge,
		})
		-- Bingkai batu pengapit kanan-kiri tanjakan jembatan
		for _, sideSign in ipairs({ -1, 1 }) do
			makePart({
				Name = "RampStoneCurb",
				Size = Vector3.new(1.1, 0.9, rActualLen),
				CFrame = rampCF * CFrame.new(sideSign * (halfW + 0.55), -0.15, 0),
				Color = stoneCap,
				Material = Enum.Material.Cobblestone,
				Parent = bridge,
			})
		end

		for _, sideSign in ipairs({ -1, 1 }) do
			local px = sideSign * (halfW + 0.95)
			makePart({
				Name = "BridgeStonePillar",
				Size = Vector3.new(2.2, 5.4, 2.2),
				CFrame = baseCF * CFrame.new(px, baseY + 2.1, endSign * (spanLen / 2 - 0.5)),
				Color = stoneMain,
				Material = Enum.Material.Cobblestone,
				Parent = bridge,
			})
			makePart({
				Name = "BridgePillarCap",
				Size = Vector3.new(2.6, 0.55, 2.6),
				CFrame = baseCF * CFrame.new(px, baseY + 5.0, endSign * (spanLen / 2 - 0.5)),
				Color = stoneCap,
				Material = Enum.Material.Cobblestone,
				Parent = bridge,
			})
			local lanternOrb = makePart({
				Name = "BridgeLanternOrb",
				Size = Vector3.new(1.0, 1.2, 1.0),
				CFrame = baseCF * CFrame.new(px, baseY + 5.9, endSign * (spanLen / 2 - 0.5)),
				Color = Color3.fromRGB(255, 224, 142),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = bridge,
			})
			makePart({
				Name = "BridgeLanternRoof",
				Size = Vector3.new(1.6, 0.35, 1.6),
				CFrame = baseCF * CFrame.new(px, baseY + 6.65, endSign * (spanLen / 2 - 0.5)),
				Color = Color3.fromRGB(64, 54, 46),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = bridge,
			})
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 218, 134)
			pl.Brightness = 1.1
			pl.Range = 22
			pl.Shadows = false
			pl.Parent = lanternOrb
		end
	end

	-- 2. Dek Papan Kayu Melengkung + Balok Penyangga + Pagar Balustrade & Tali Tambang!
	local function archHeightAt(t: number): number
		return baseY + archRise * math.sin(math.pi * math.clamp(t, 0, 1))
	end

	for i = 0, segments - 1 do
		local t0 = i / segments
		local t1 = (i + 1) / segments
		local tMid = (t0 + t1) * 0.5
		local z0 = -spanLen / 2 + t0 * spanLen
		local z1 = -spanLen / 2 + t1 * spanLen
		local y0 = archHeightAt(t0)
		local y1 = archHeightAt(t1)
		local yMid = (y0 + y1) * 0.5
		local zMid = (z0 + z1) * 0.5
		local segPitch = math.atan2(y1 - y0, z1 - z0)
		local actualLen = math.sqrt((z1 - z0) * (z1 - z0) + (y1 - y0) * (y1 - y0)) + 0.18
		local segCF = baseCF * CFrame.new(0, yMid, zMid) * CFrame.Angles(-segPitch, 0, 0)

		-- Lapisan lantai papan kayu kokoh (mulus dilewati pemain & sepeda!)
		makePart({
			Name = "ArchDeck_" .. tostring(i + 1),
			Size = Vector3.new(width, 0.65, actualLen),
			CFrame = segCF * CFrame.new(0, -0.32, 0),
			Color = if i % 2 == 0 then woodPlankA else woodPlankB,
			Material = Enum.Material.WoodPlanks,
			Parent = bridge,
		})
		-- 2 Papan aksen melintang (cross-planks) di permukaan agar detail tekstur kayu makin realistis
		for _, subOff in ipairs({ -actualLen * 0.24, actualLen * 0.24 }) do
			makePart({
				Name = "DeckPlankRib",
				Size = Vector3.new(width - 0.5, 0.08, actualLen * 0.42),
				CFrame = segCF * CFrame.new(0, 0.03, subOff),
				Color = if (i % 2 == 0) then woodPlankB else woodPlankA,
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				Parent = bridge,
			})
		end
		-- Balok induk memanjang (stringer) di kiri, tengah, & kanan bawah dek
		for _, sx in ipairs({ -halfW + 1.2, 0, halfW - 1.2 }) do
			makePart({
				Name = "ArchStringer",
				Size = Vector3.new(0.85, 0.95, actualLen + 0.15),
				CFrame = segCF * CFrame.new(sx, -1.05, 0),
				Color = woodDark,
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = bridge,
			})
		end

		-- Pagar kayu lengkung (pegangan atas, balok tengah, tali tambang, & tiang baluster!)
		for _, sideSign in ipairs({ -1, 1 }) do
			local rx = sideSign * (halfW + 0.18)
			-- Pegangan atas tebal
			makePart({
				Name = "TopHandrail",
				Size = Vector3.new(0.62, 0.42, actualLen + 0.22),
				CFrame = segCF * CFrame.new(rx, 3.25, 0),
				Color = woodDark,
				Material = Enum.Material.Wood,
				Parent = bridge,
			})
			-- Palang pengaman tengah
			makePart({
				Name = "MidRail",
				Size = Vector3.new(0.36, 0.26, actualLen + 0.16),
				CFrame = segCF * CFrame.new(rx, 1.75, 0),
				Color = woodPlankA,
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = bridge,
			})
			-- Tambang dekoratif hangat di bawah pegangan atas
			makePart({
				Name = "RopeAccent",
				Size = Vector3.new(0.18, 0.18, actualLen + 0.12),
				CFrame = segCF * CFrame.new(rx + sideSign * 0.14, 2.55, 0),
				Color = ropeCol,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				Parent = bridge,
			})
			-- Tiang vertikal pagar (baluster) tiap segmen
			makePart({
				Name = "BridgeBaluster",
				Size = Vector3.new(0.48, 3.5, 0.48),
				CFrame = baseCF * CFrame.new(rx, archHeightAt(tMid) + 1.55, zMid),
				Color = woodDark,
				Material = Enum.Material.Wood,
				Parent = bridge,
			})
		end
	end

	-- 3. Tiang Pancang Log Silinder Kokoh & Palang Silang Menancap Dalam ke Dasar Sungai (Y = -18.0 -> 0% melayang di sungai dalam!)
	for _, pierFrac in ipairs({ 0.22, 0.50, 0.78 }) do
		local pz = -spanLen / 2 + pierFrac * spanLen
		local deckY = archHeightAt(pierFrac)
		local pierH = deckY + 17.8
		for _, sideSign in ipairs({ -1, 1 }) do
			local px = sideSign * (halfW - 1.1)
			makePart({
				Name = "RiverLogPier",
				Size = Vector3.new(pierH, 1.55, 1.55),
				CFrame = baseCF * CFrame.new(px, deckY - pierH / 2 - 0.6, pz) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(78, 56, 38),
				Material = Enum.Material.Wood,
				Shape = Enum.PartType.Cylinder,
				Parent = bridge,
			})
		end
		-- Balok melintang penyatu tiang pancang
		makePart({
			Name = "PierCrossBeam",
			Size = Vector3.new(width - 1.2, 0.85, 0.85),
			CFrame = baseCF * CFrame.new(0, deckY - 1.5, pz),
			Color = woodDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = bridge,
		})
	end
end

local function buildFlowerPatch(parent: Instance, center: Vector3)
	local gy = TerrainBuilder.GetGroundY(center.X, center.Z)
	local colors = {
		Color3.fromRGB(252, 232, 128),
		Color3.fromRGB(255, 250, 240),
		Color3.fromRGB(246, 178, 186),
		Color3.fromRGB(186, 212, 252),
	}
	for i = 1, 6 do
		local angle = (i / 6) * math.pi * 2
		local r = 2.0 + (i % 3) * 1.4
		local fx = center.X + math.cos(angle) * r
		local fz = center.Z + math.sin(angle) * r
		-- Tangkai hijau + kelopak bunga tipis
		makePart({
			Name = "FlowerStem",
			Size = Vector3.new(0.14, 0.8, 0.14),
			Position = Vector3.new(fx, gy + 0.4, fz),
			Color = Color3.fromRGB(82, 146, 66),
			CanCollide = false,
			Parent = parent,
		})
		makePart({
			Name = "Wildflower",
			Size = Vector3.new(0.65, 0.22, 0.65),
			Position = Vector3.new(fx, gy + 0.85, fz),
			Color = colors[(i % #colors) + 1],
			CanCollide = false,
			Parent = parent,
		})
	end
end

-- Semak belukar / rumput liar realistis (menggantikan bola weed di petak terkunci!)
local function buildWildWeedCluster(parent: Instance, pos: Vector3)
	local colors = {
		Color3.fromRGB(86, 128, 62),
		Color3.fromRGB(108, 146, 74),
		Color3.fromRGB(122, 134, 68),
	}
	for i = 1, 7 do
		local ang = math.rad((i / 7) * 360)
		local r = 0.7 + (i % 3) * 0.55
		local h = 1.6 + (i % 3) * 0.5
		makePart({
			Name = "WeedBlade",
			Size = Vector3.new(0.32, h, 0.12),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * r, 0.65 + h * 0.35, math.sin(ang) * r))
				* CFrame.Angles(0, ang, 0)
				* CFrame.Angles(math.rad(28 + (i % 3) * 8), 0, 0),
			Color = colors[(i % #colors) + 1],
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = parent,
		})
	end
end

local function buildFenceSegment(parent: Instance, startPos: Vector3, endPos: Vector3, woodColor: Color3?)
	local delta = endPos - startPos
	local dist = delta.Magnitude
	if dist < 2 then
		return
	end
	local color = woodColor or Color3.fromRGB(148, 110, 74)
	local mid = (startPos + endPos) / 2
	local lookCF = CFrame.lookAt(mid, endPos)

	for _, h in ipairs({ 1.1, 2.3 }) do
		makePart({
			Name = "FenceRail",
			Size = Vector3.new(0.35, 0.35, dist),
			CFrame = lookCF + Vector3.new(0, h, 0),
			Color = color,
			Material = Enum.Material.WoodPlanks,
			Parent = parent,
		})
	end

	local steps = math.max(1, math.floor(dist / 11))
	for i = 0, steps do
		local t = i / steps
		local p = startPos:Lerp(endPos, t)
		makePart({
			Name = "FencePost",
			Size = Vector3.new(0.6, 3.6, 0.6),
			Position = p + Vector3.new(0, 1.3, 0),
			Color = color,
			Material = Enum.Material.Wood,
			Parent = parent,
		})
	end
end

local function buildLantern(parent: Instance, pos: Vector3)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local base = Vector3.new(pos.X, gy, pos.Z)

	local lampModel = Instance.new("Model")
	lampModel.Name = "StreetLantern3D"
	lampModel.Parent = parent

	local ironCol = Color3.fromRGB(44, 48, 52)
	local brassCol = Color3.fromRGB(198, 162, 76)

	-- Pedestal batu granit bawah + kerah besi tempa
	makePart({
		Name = "LanternStonePlinth",
		Size = Vector3.new(1.35, 1.15, 1.35),
		Position = base + Vector3.new(0, 0.35, 0),
		Color = Color3.fromRGB(156, 158, 162),
		Material = Enum.Material.Cobblestone,
		Parent = lampModel,
	})
	makePart({
		Name = "LanternIronCollar",
		Size = Vector3.new(0.85, 0.85, 0.85),
		CFrame = CFrame.new(base + Vector3.new(0, 1.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = ironCol,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = lampModel,
	})
	-- Tiang silinder besi tempa meruncing
	makePart({
		Name = "LanternIronPoleLower",
		Size = Vector3.new(3.6, 0.52, 0.52),
		CFrame = CFrame.new(base + Vector3.new(0, 3.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = ironCol,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = lampModel,
	})
	makePart({
		Name = "LanternIronPoleUpper",
		Size = Vector3.new(3.8, 0.36, 0.36),
		CFrame = CFrame.new(base + Vector3.new(0, 6.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = ironCol,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = lampModel,
	})
	makePart({
		Name = "LanternBrassRing",
		Size = Vector3.new(0.22, 0.62, 0.62),
		CFrame = CFrame.new(base + Vector3.new(0, 4.9, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = brassCol,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = lampModel,
	})
	-- Sangkar kaca lentera klasik + 4 rusuk besi sudut + topi kubah lancip
	makePart({
		Name = "LanternCageBase",
		Size = Vector3.new(1.15, 0.18, 1.15),
		Position = base + Vector3.new(0, 8.45, 0),
		Color = ironCol,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = lampModel,
	})
	makePart({
		Name = "LanternGlassHousing",
		Size = Vector3.new(1.05, 1.35, 1.05),
		Position = base + Vector3.new(0, 9.18, 0),
		Color = Color3.fromRGB(246, 236, 204),
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		CanCollide = false,
		Parent = lampModel,
	})
	for _, cx in ipairs({ -0.52, 0.52 }) do
		for _, cz in ipairs({ -0.52, 0.52 }) do
			makePart({
				Name = "LanternCornerBar",
				Size = Vector3.new(0.09, 1.4, 0.09),
				Position = base + Vector3.new(cx, 9.18, cz),
				Color = ironCol,
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = lampModel,
			})
		end
	end
	makeOrganicMesh(
		lampModel,
		"LanternDomeRoof",
		Vector3.new(1.65, 0.62, 1.65),
		CFrame.new(base + Vector3.new(0, 9.96, 0)),
		ironCol,
		Enum.Material.Metal,
		Enum.MeshType.Sphere
	)
	makePart({
		Name = "LanternSpireFinial",
		Size = Vector3.new(0.18, 0.48, 0.18),
		Position = base + Vector3.new(0, 10.35, 0),
		Color = brassCol,
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = lampModel,
	})

	local orb = makePart({
		Name = "LanternOrb",
		Size = Vector3.new(0.58, 0.72, 0.58),
		Position = base + Vector3.new(0, 9.15, 0),
		Color = Color3.fromRGB(255, 224, 148),
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = lampModel,
	})
	local light = Instance.new("PointLight")
	light.Color = orb.Color
	light.Brightness = 1.45
	light.Range = 24
	light.Shadows = false
	light.Enabled = false
	light.Parent = orb

	table.insert(lanternLights, light)
	table.insert(lanternOrbs, orb)
end

local function buildRoadSign(parent: Instance, pos: Vector3, title: string, subtitle: string, bgColor: Color3?, lookAtPos: Vector3?)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local base = Vector3.new(pos.X, gy, pos.Z)
	local signCF = if lookAtPos
		then CFrame.lookAt(base, Vector3.new(lookAtPos.X, gy, lookAtPos.Z))
		else CFrame.new(base)

	local sign = Instance.new("Model")
	sign.Name = "RoadSign"
	sign.Parent = parent

	-- Dua tiang kayu berada DI SAMPING KIRI & KANAN LUAR papan (px = ±5.65) sehingga 0% menutupi/memotong huruf!
	for _, px in ipairs({ -5.65, 5.65 }) do
		makePart({
			Name = "Post",
			Size = Vector3.new(0.68, 11.4, 0.68),
			CFrame = signCF * CFrame.new(px, 5.1, 0),
			Color = Color3.fromRGB(98, 70, 44),
			Material = Enum.Material.Wood,
			Parent = sign,
		})
	end
	local board = makePart({
		Name = "Board",
		Size = Vector3.new(10.6, 3.6, 0.44),
		CFrame = signCF * CFrame.new(0, 8.6, 0),
		Color = bgColor or Color3.fromRGB(92, 66, 44),
		Material = Enum.Material.WoodPlanks,
		Parent = sign,
	})
	-- Palang bingkai bawah & atap pelindung kayu di atas papan
	makePart({
		Name = "BoardBottomRail",
		Size = Vector3.new(11.4, 0.32, 0.56),
		CFrame = signCF * CFrame.new(0, 6.72, 0),
		Color = Color3.fromRGB(78, 54, 34),
		Material = Enum.Material.Wood,
		Parent = sign,
	})
	makePart({
		Name = "BoardTrim",
		Size = Vector3.new(12.2, 0.44, 1.25),
		CFrame = signCF * CFrame.new(0, 10.62, 0),
		Color = Color3.fromRGB(74, 52, 34),
		Material = Enum.Material.Wood,
		Parent = sign,
	})
	addCarvedSign(board, title, subtitle)
end

-- NPC Fallback & R15
local function buildBlockNPC(
	parent: Instance,
	pos: Vector3,
	lookAtPos: Vector3,
	shirtColor: Color3,
	pantsColor: Color3,
	hatColor: Color3?,
	nameText: string,
	subtitleText: string?,
	actionText: string
): ProximityPrompt
	local npc = Instance.new("Model")
	npc.Name = "NPC_" .. nameText
	npc.Parent = parent

	local cf = CFrame.lookAt(pos, Vector3.new(lookAtPos.X, pos.Y, lookAtPos.Z))
	local skin = Color3.fromRGB(246, 214, 180)

	for _, lx in ipairs({ -0.48, 0.48 }) do
		makePart({ Name = "Shoe", Size = Vector3.new(0.72, 0.38, 1.1), CFrame = cf * CFrame.new(lx, 0.19, -0.1), Color = Color3.fromRGB(48, 42, 38), Parent = npc })
		makePart({ Name = "Leg", Size = Vector3.new(0.68, 1.85, 0.78), CFrame = cf * CFrame.new(lx, 1.3, 0), Color = pantsColor, Parent = npc })
	end
	makePart({ Name = "Belt", Size = Vector3.new(1.88, 0.25, 1.02), CFrame = cf * CFrame.new(0, 2.28, 0), Color = Color3.fromRGB(58, 46, 36), Parent = npc })
	local torso = makePart({ Name = "Torso", Size = Vector3.new(1.85, 1.95, 0.98), CFrame = cf * CFrame.new(0, 3.35, 0), Color = shirtColor, Parent = npc })
	for _, ax in ipairs({ -1.26, 1.26 }) do
		makePart({ Name = "Arm", Size = Vector3.new(0.56, 1.55, 0.62), CFrame = cf * CFrame.new(ax, 3.45, 0), Color = shirtColor, Parent = npc })
		makePart({ Name = "Hand", Size = Vector3.new(0.46, 0.45, 0.46), CFrame = cf * CFrame.new(ax, 2.48, 0), Color = skin, Shape = Enum.PartType.Ball, Parent = npc })
	end
	local head = makePart({ Name = "Head", Size = Vector3.new(1.32, 1.32, 1.32), CFrame = cf * CFrame.new(0, 5.1, 0), Color = skin, Shape = Enum.PartType.Ball, Parent = npc })
	if hatColor then
		makePart({ Name = "HatBrim", Size = Vector3.new(2.3, 0.18, 2.3), CFrame = cf * CFrame.new(0, 5.75, 0), Color = hatColor, Parent = npc })
		makePart({ Name = "HatTop", Size = Vector3.new(1.38, 0.62, 1.38), CFrame = cf * CFrame.new(0, 6.12, 0), Color = hatColor, Parent = npc })
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = nameText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso
	addBillboard(head, nameText, subtitleText, 2.5, Color3.fromRGB(66, 54, 42), 95)
	return prompt
end

local function buildNPC(
	parent: Instance,
	pos: Vector3,
	lookAtPos: Vector3,
	shirtColor: Color3,
	pantsColor: Color3,
	hatColor: Color3?,
	nameText: string,
	subtitleText: string?,
	actionText: string
): ProximityPrompt
	local holder = Instance.new("Model")
	holder.Name = "NPCSlot_" .. nameText
	holder.Parent = parent

	local anchor = makePart({
		Name = "NPCPromptAnchor",
		Size = Vector3.new(1, 1, 1),
		Position = pos + Vector3.new(0, 3.2, 0),
		Transparency = 1,
		CanCollide = false,
		Parent = holder,
	})

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = nameText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	task.spawn(function()
		local rig = NPCRigFactory.Spawn({
			Name = nameText,
			Pos = pos,
			LookAt = lookAtPos,
			Shirt = shirtColor,
			Pants = pantsColor,
			HatColor = hatColor,
			Anchored = true,
			Parent = holder,
		})
		if rig then
			local head = rig:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				addBillboard(head, nameText, subtitleText, 2.2, Color3.fromRGB(66, 54, 42), 95)
			end
		else
			local fallbackPrompt = buildBlockNPC(holder, pos, lookAtPos, shirtColor, pantsColor, hatColor, nameText, subtitleText, actionText)
			fallbackPrompt.Enabled = false
		end
	end)

	return prompt
end

local function addDialogNPC(
	parent: Instance,
	pos: Vector3,
	lookAtPos: Vector3,
	shirtColor: Color3,
	pantsColor: Color3,
	hatColor: Color3?,
	nameText: string,
	roleText: string,
	lines: { string }
)
	local prompt = buildNPC(parent, pos, lookAtPos, shirtColor, pantsColor, hatColor, nameText, roleText, "Bicara dengan " .. nameText)
	table.insert(interactivePrompts.DialogNPCs, {
		Prompt = prompt,
		Name = nameText,
		Role = roleText,
		Lines = lines,
	})
end

-- === TOKO DESA 3D BERINTERIOR TERBUKA (PENJAGA TOKO BERDIRI DI DALAM TOKO DI BALIK MEJA KASIR + RAK BARANG 3D!) ===
local function buildShopBuilding(parent: Instance, shopId: string, title: string, subtitle: string, pos: Vector3, lookAtPos: Vector3, awningColor: Color3, npcShirt: Color3)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local groundedPos = Vector3.new(pos.X, gy, pos.Z)
	local cf = CFrame.lookAt(groundedPos, Vector3.new(lookAtPos.X, groundedPos.Y, lookAtPos.Z))

	local model = Instance.new("Model")
	model.Name = shopId
	model.Parent = parent

	local stoneCol = Color3.fromRGB(136, 130, 120)
	local plasterCol = Color3.fromRGB(244, 234, 212)
	local woodDark = Color3.fromRGB(98, 68, 44)
	local woodMid = Color3.fromRGB(138, 98, 62)
	local floorWood = Color3.fromRGB(146, 108, 72)
	local roofSlate = Color3.fromRGB(76, 106, 94)
	local creamStripe = Color3.fromRGB(248, 240, 222)

	-- 1. Pondasi Batu & Lantai Kayu Toko (permukaan lantai dalam toko di gy + 0.72 -> anti tenggelam!)
	makePart({
		Name = "StoneFoundation",
		Size = Vector3.new(17.2, 2.2, 13.4),
		CFrame = cf * CFrame.new(0, -0.45, -0.3),
		Color = stoneCol,
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	makePart({
		Name = "InteriorWoodFloor",
		Size = Vector3.new(16.2, 0.16, 12.2),
		CFrame = cf * CFrame.new(0, 0.68, -0.2),
		Color = floorWood,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	-- Undakan batu lebar di depan toko agar pemain mudah naik/masuk ke dalam toko
	makePart({
		Name = "FrontEntranceStep",
		Size = Vector3.new(13.6, 0.42, 2.2),
		CFrame = cf * CFrame.new(0, 0.26, -7.5),
		Color = Color3.fromRGB(154, 148, 136),
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})

	-- 2. Dinding Berongga 3 Sisi (Bukan Kotak Padat! Bagian depan terbuka lebar sehingga interior & penjaga di dalam terlihat jelas!)
	-- Dinding Belakang (z = +5.5)
	makePart({
		Name = "BackWainscot",
		Size = Vector3.new(16.4, 2.4, 0.75),
		CFrame = cf * CFrame.new(0, 1.95, 5.5),
		Color = stoneCol,
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	makePart({
		Name = "BackUpperWall",
		Size = Vector3.new(16.4, 6.8, 0.68),
		CFrame = cf * CFrame.new(0, 6.55, 5.5),
		Color = plasterCol,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})

	-- Dinding Kiri & Kanan (x = -7.9 & +7.9) lengkap dengan bukaan Jendela Kaca Asli & Daun Jendela Kayu!
	for _, sx in ipairs({ -7.9, 7.9 }) do
		local sideSign = if sx < 0 then -1 else 1
		makePart({
			Name = "SideWainscot",
			Size = Vector3.new(0.75, 2.6, 10.6),
			CFrame = cf * CFrame.new(sx, 2.05, 0.5),
			Color = stoneCol,
			Material = Enum.Material.Cobblestone,
			Parent = model,
		})
		makePart({
			Name = "SideWallFrontSeg",
			Size = Vector3.new(0.68, 4.0, 3.2),
			CFrame = cf * CFrame.new(sx, 5.35, -3.2),
			Color = plasterCol,
			Parent = model,
		})
		makePart({
			Name = "SideWallBackSeg",
			Size = Vector3.new(0.68, 4.0, 3.4),
			CFrame = cf * CFrame.new(sx, 5.35, 4.1),
			Color = plasterCol,
			Parent = model,
		})
		makePart({
			Name = "SideWallTopSeg",
			Size = Vector3.new(0.68, 2.6, 10.6),
			CFrame = cf * CFrame.new(sx, 8.65, 0.5),
			Color = plasterCol,
			Parent = model,
		})
		-- Kaca jendela samping bening + kusen kayu + daun jendela terbuka
		makePart({
			Name = "SideWindowGlass",
			Size = Vector3.new(0.18, 3.8, 4.0),
			CFrame = cf * CFrame.new(sx, 5.35, 0.45),
			Color = Color3.fromRGB(214, 238, 242),
			Material = Enum.Material.Glass,
			Transparency = 0.48,
			Parent = model,
		})
		makePart({
			Name = "SideWindowMullion",
			Size = Vector3.new(0.28, 3.9, 0.22),
			CFrame = cf * CFrame.new(sx, 5.35, 0.45),
			Color = woodDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
		for _, szOff in ipairs({ -2.35, 2.35 }) do
			makePart({
				Name = "SideShutter",
				Size = Vector3.new(0.18, 3.8, 0.95),
				CFrame = cf * CFrame.new(sx + sideSign * 0.42, 5.35, 0.45 + szOff) * CFrame.Angles(0, math.rad(sideSign * (if szOff < 0 then 22 else -22)), 0),
				Color = awningColor,
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				Parent = model,
			})
		end
	end

	-- Fasad Depan Terbuka Lebar (bukaan 11.4 stud di tengah agar pemain leluasa melihat & masuk ke dalam toko!)
	for _, fx in ipairs({ -7.9, 7.9 }) do
		makePart({
			Name = "FrontCornerPillar",
			Size = Vector3.new(0.95, 9.3, 0.95),
			CFrame = cf * CFrame.new(fx, 5.35, -4.7),
			Color = woodDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	for _, sx in ipairs({ -6.65, 6.65 }) do
		makePart({
			Name = "FrontSideCheekWall",
			Size = Vector3.new(1.8, 8.8, 0.68),
			CFrame = cf * CFrame.new(sx, 5.15, -4.7),
			Color = plasterCol,
			Parent = model,
		})
		makePart({
			Name = "FrontArchPost",
			Size = Vector3.new(0.65, 8.8, 0.8),
			CFrame = cf * CFrame.new(if sx < 0 then -5.65 else 5.65, 5.15, -4.7),
			Color = woodDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	-- Balok ambang atas bukaan depan toko
	makePart({
		Name = "FrontHeaderBeam",
		Size = Vector3.new(16.8, 1.3, 0.88),
		CFrame = cf * CFrame.new(0, 9.35, -4.7),
		Color = woodDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	-- Tiang kayu belakang
	for _, bx in ipairs({ -7.9, 7.9 }) do
		makePart({
			Name = "BackCornerPillar",
			Size = Vector3.new(0.88, 9.3, 0.88),
			CFrame = cf * CFrame.new(bx, 5.35, 5.5),
			Color = woodDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end

	-- 3. Atap Pelana Bertingkat + Kanopi Kain Belang Pasar (Tinggi & Lega, TIDAK menutupi wajah penjaga!)
	makeWedge({
		Name = "GableFront",
		Size = Vector3.new(16.2, 3.6, 5.2),
		CFrame = cf * CFrame.new(0, 11.75, -2.1),
		Color = plasterCol,
		Parent = model,
	})
	makeWedge({
		Name = "GableBack",
		Size = Vector3.new(16.2, 3.6, 5.2),
		CFrame = cf * CFrame.new(0, 11.75, 3.1) * CFrame.Angles(0, math.rad(180), 0),
		Color = plasterCol,
		Parent = model,
	})
	makePart({
		Name = "RoofSlopeFront",
		Size = Vector3.new(18.6, 0.72, 7.8),
		CFrame = cf * CFrame.new(0, 11.75, -2.5) * CFrame.Angles(math.rad(-31), 0, 0),
		Color = roofSlate,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	makePart({
		Name = "RoofSlopeBack",
		Size = Vector3.new(18.6, 0.72, 7.8),
		CFrame = cf * CFrame.new(0, 11.75, 3.5) * CFrame.Angles(math.rad(31), 0, 0),
		Color = roofSlate,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	makePart({
		Name = "RoofRidgeBeam",
		Size = Vector3.new(19.0, 0.62, 0.68),
		CFrame = cf * CFrame.new(0, 13.75, 0.5),
		Color = woodDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})

	-- Kanopi kain belang-belang bergaya ruko pedesaan Eropa/Ghibli di Y = 8.4 (lega!)
	local stripeCount = 7
	local stripeW = 14.0 / stripeCount
	for s = 0, stripeCount - 1 do
		local sx = -7.0 + stripeW * (s + 0.5)
		makePart({
			Name = "AwningStripe_" .. tostring(s + 1),
			Size = Vector3.new(stripeW + 0.04, 0.28, 3.6),
			CFrame = cf * CFrame.new(sx, 8.35, -6.3) * CFrame.Angles(math.rad(-15), 0, 0),
			Color = if s % 2 == 0 then awningColor else creamStripe,
			Material = Enum.Material.Fabric,
			Parent = model,
		})
	end
	for _, bx in ipairs({ -6.8, 6.8 }) do
		makePart({
			Name = "AwningBracket",
			Size = Vector3.new(0.32, 0.32, 3.3),
			CFrame = cf * CFrame.new(bx, 7.8, -6.1) * CFrame.Angles(math.rad(-15), 0, 0),
			Color = woodDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
	end

	-- Papan Nama Kayu Ukir tergantung rapi di fasad atas toko (tidak menabrak topi/nama NPC!)
	local shopSign = makePart({
		Name = "ShopCarvedSignBoard",
		Size = Vector3.new(10.8, 2.3, 0.42),
		CFrame = cf * CFrame.new(0, 10.45, -5.22),
		Color = Color3.fromRGB(76, 54, 36),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	addCarvedSign(shopSign, title, subtitle)

	-- 4. INTERIOR TOKO: Meja Kasir Kayu di Dalam + Lorong Masuk + Rak Pajangan 3 Tingkat + Lampu Gantung Hangat!
	-- Meja kasir di z = -2.2 (di DALAM atap toko), menyisakan lorong masuk di sisi kanan (x = +3.3..+5.3)!
	local counter = makePart({
		Name = "InteriorCounter",
		Size = Vector3.new(7.8, 2.55, 1.85),
		CFrame = cf * CFrame.new(-1.4, 2.02, -2.2),
		Color = woodMid,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	makePart({
		Name = "CounterTopSlab",
		Size = Vector3.new(8.3, 0.24, 2.2),
		CFrame = cf * CFrame.new(-1.4, 3.38, -2.2),
		Color = woodDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	-- Buku catatan dagang & timbangan kuningan kecil di atas meja kasir
	makePart({
		Name = "ShopLedgerBook",
		Size = Vector3.new(1.1, 0.16, 1.4),
		CFrame = cf * CFrame.new(-3.4, 3.56, -2.15) * CFrame.Angles(0, math.rad(16), 0),
		Color = Color3.fromRGB(146, 58, 48),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "ShopCoinJar",
		Size = Vector3.new(0.65, 0.55, 0.65),
		CFrame = cf * CFrame.new(1.4, 3.76, -2.2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(224, 182, 84),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})

	-- Rak Pajangan Kayu 3 Tingkat di dinding belakang dalam toko (z = +4.35) + barang dagangan 3D sesuai jenis toko!
	for _, shelfY in ipairs({ 2.1, 4.0, 5.9 }) do
		makePart({
			Name = "BackDisplayShelf",
			Size = Vector3.new(13.4, 0.28, 1.45),
			CFrame = cf * CFrame.new(0, shelfY, 4.35),
			Color = woodMid,
			Material = Enum.Material.WoodPlanks,
			Parent = model,
		})
	end
	for _, postX in ipairs({ -6.4, 0, 6.4 }) do
		makePart({
			Name = "ShelfVerticalPost",
			Size = Vector3.new(0.36, 6.2, 1.45),
			CFrame = cf * CFrame.new(postX, 3.85, 4.35),
			Color = woodDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end

	-- Isi barang dagangan 3D di rak belakang sesuai identitas toko!
	local itemColors = {
		Color3.fromRGB(218, 76, 64),
		Color3.fromRGB(242, 196, 78),
		Color3.fromRGB(92, 168, 86),
		Color3.fromRGB(148, 106, 188),
	}
	for tierIdx, shelfY in ipairs({ 2.1, 4.0, 5.9 }) do
		for slotIdx = -2, 2 do
			local ix = slotIdx * 2.45
			if math.abs(ix) > 0.2 then
				local c = itemColors[((tierIdx + slotIdx + 4) % #itemColors) + 1]
				if shopId == "TokoPestisida" then
					-- Botol kaca ramuan organik berwarna-warni di rak
					makePart({
						Name = "HerbBottle",
						Size = Vector3.new(0.75, 1.15, 0.75),
						CFrame = cf * CFrame.new(ix, shelfY + 0.72, 4.3),
						Color = c,
						Material = Enum.Material.Glass,
						Transparency = 0.22,
						CanCollide = false,
						Parent = model,
					})
				elseif shopId == "TokoBibit" then
					-- Kantong goni benih & pot kecambah hijau di rak
					makeOrganicMesh(
						model,
						"SeedSack3D",
						Vector3.new(1.15, 1.05, 0.95),
						cf * CFrame.new(ix, shelfY + 0.62, 4.3),
						Color3.fromRGB(212, 186, 138),
						Enum.Material.Fabric,
						Enum.MeshType.Sphere
					)
					makeOrganicMesh(
						model,
						"SeedSprout",
						Vector3.new(0.65, 0.48, 0.65),
						cf * CFrame.new(ix, shelfY + 1.16, 4.3),
						Color3.fromRGB(94, 174, 78),
						Enum.Material.LeafyGrass,
						Enum.MeshType.Sphere
					)
				else
					-- Keranjang panen / kotak perkakas kayu berisi hasil bumi
					makePart({
						Name = "GoodsCrate",
						Size = Vector3.new(1.45, 0.85, 1.05),
						CFrame = cf * CFrame.new(ix, shelfY + 0.56, 4.3),
						Color = Color3.fromRGB(162, 118, 74),
						Material = Enum.Material.WoodPlanks,
						CanCollide = false,
						Parent = model,
					})
					makeOrganicMesh(
						model,
						"CrateGoods3D",
						Vector3.new(1.15, 0.55, 0.85),
						cf * CFrame.new(ix, shelfY + 1.04, 4.3),
						c,
						Enum.Material.SmoothPlastic,
						Enum.MeshType.Sphere
					)
				end
			end
		end
	end

	-- Lampu gantung hangat di langit-langit dalam toko (menerangi penjaga toko & rak!)
	local innerLamp = makePart({
		Name = "ShopInteriorLamp",
		Size = Vector3.new(1.1, 0.8, 1.1),
		CFrame = cf * CFrame.new(0, 8.3, 0.6),
		Color = Color3.fromRGB(255, 228, 152),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	local innerLight = Instance.new("PointLight")
	innerLight.Color = Color3.fromRGB(255, 220, 146)
	innerLight.Brightness = 1.35
	innerLight.Range = 22
	innerLight.Shadows = false
	innerLight.Parent = innerLamp

	-- 5. PENJAGA TOKO BERDIRI DI DALAM TOKO DI BALIK MEJA KASIR (z = +0.65, menapak pas di lantai kayu gy + 0.76!)
	local keeperNames: { [string]: string } = {
		TokoBibit = "Bu Sari",
		TokoPeralatan = "Pak Bima",
		PasarDesa = "Bu Rahayu",
		TokoPestisida = "Pak Raka",
	}
	local keeperLabel = keeperNames[shopId] or ("Penjaga " .. title)
	local npcWorldPos = (cf * CFrame.new(-1.2, 0.76, 0.65)).Position
	local npcLookTarget = (cf * CFrame.new(-1.2, 0.76, -8.0)).Position
	local prompt = buildNPC(
		model,
		npcWorldPos,
		npcLookTarget,
		npcShirt,
		Color3.fromRGB(68, 86, 112),
		Color3.fromRGB(224, 194, 128),
		keeperLabel,
		title,
		"Buka " .. title
	)
	prompt.ObjectText = title
	prompt.MaxActivationDistance = 16
	-- Pindahkan prompt ke meja kasir depan agar sangat responsif saat pemain mendekati meja!
	prompt.Parent = counter
	interactivePrompts.Shops[shopId] = prompt
end

-- === PERUMAHAN PEDESAAN 3D ARSITEKTUR HALF-TIMBERED & BATU ALAM (3 VARIASI + BERANDA KAYU + JENDELA KACA!) ===
local cottageVariantCounter = 0

local function buildGhibliCottage(parent: Instance, name: string, pos: Vector3, lookAtPos: Vector3, roofColor: Color3, isPlayerHouse: boolean, customLabel: string?)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local groundedPos = Vector3.new(pos.X, gy, pos.Z)
	cottageVariantCounter += 1
	local variant = cottageVariantCounter % 3
	local scaleM = if customLabel then 1.14 else 1.0

	local model = Instance.new("Model")
	model.Name = name
	if not isPlayerHouse and not customLabel then
		model:SetAttribute("AssetSlot", "RumahWarga")
		model:SetAttribute("SlotCFrame", CFrame.lookAt(groundedPos, Vector3.new(lookAtPos.X, groundedPos.Y, lookAtPos.Z)))
		model:SetAttribute("SlotSize", Vector3.new(19.5, 15, 18.5))
	end
	model.Parent = parent

	local cf = CFrame.lookAt(groundedPos, Vector3.new(lookAtPos.X, groundedPos.Y, lookAtPos.Z))

	local wallPalettes = {
		Color3.fromRGB(242, 232, 210), -- Krem plester hangat
		Color3.fromRGB(232, 236, 218), -- Gading sage lembut
		Color3.fromRGB(228, 206, 172), -- Kayu cedar madu
	}
	local wallCol = if isPlayerHouse then Color3.fromRGB(164, 124, 86) else wallPalettes[variant + 1]
	local wallMat = if (variant == 2 or isPlayerHouse) then Enum.Material.WoodPlanks else Enum.Material.SmoothPlastic
	local stoneBaseCol = Color3.fromRGB(136, 130, 120)
	local timberDark = Color3.fromRGB(94, 64, 42)
	local timberMid = Color3.fromRGB(132, 92, 58)
	local roofTrimCol = Color3.fromRGB(78, 54, 36)

	local bodyW = 16.4 * scaleM
	local bodyH = 9.0 * scaleM
	local bodyD = 12.4 * scaleM

	-- 1. Pondasi Batu Kali & Dek Beranda Kayu Depan + Tangga Batu
	makePart({
		Name = "StonePlinth",
		Size = Vector3.new(bodyW + 2.4, 2.8, bodyD + 5.8),
		CFrame = cf * CFrame.new(0, -0.45, -1.4 * scaleM),
		Color = stoneBaseCol,
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	makePart({
		Name = "VerandaFloor",
		Size = Vector3.new(bodyW + 1.8, 0.25, bodyD + 5.2),
		CFrame = cf * CFrame.new(0, 0.98, -1.4 * scaleM),
		Color = timberMid,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	makePart({
		Name = "PorchStepsLower",
		Size = Vector3.new(5.8, 0.45, 2.6),
		CFrame = cf * CFrame.new(0, 0.24, -(bodyD * 0.5 + 4.8 * scaleM)),
		Color = Color3.fromRGB(152, 146, 136),
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	makePart({
		Name = "PorchStepsUpper",
		Size = Vector3.new(5.4, 0.48, 1.8),
		CFrame = cf * CFrame.new(0, 0.65, -(bodyD * 0.5 + 3.9 * scaleM)),
		Color = timberMid,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})

	-- 2. Badan Rumah Dua Lapis: Wainscot Batu Bawah + Dinding Atas Plester/Kayu + Rangka Balok Kayu Tudor!
	makePart({
		Name = "LowerStoneWainscot",
		Size = Vector3.new(bodyW + 0.3, 2.6, bodyD + 0.3),
		CFrame = cf * CFrame.new(0, 2.35, 1.0 * scaleM),
		Color = stoneBaseCol,
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	local body = makePart({
		Name = "HouseBody",
		Size = Vector3.new(bodyW, bodyH - 2.2, bodyD),
		CFrame = cf * CFrame.new(0, 2.35 + (bodyH - 2.2) * 0.5 + 1.1, 1.0 * scaleM),
		Color = wallCol,
		Material = wallMat,
		Parent = model,
	})
	-- Rangka kayu vertikal sudut & sabuk kayu horizontal tengah (Half-Timbered Frame)
	for _, cx in ipairs({ -bodyW * 0.5, bodyW * 0.5 }) do
		for _, cz in ipairs({ 1.0 * scaleM - bodyD * 0.5, 1.0 * scaleM + bodyD * 0.5 }) do
			makePart({
				Name = "CornerTimberBeam",
				Size = Vector3.new(0.72, bodyH + 0.4, 0.72),
				CFrame = cf * CFrame.new(cx, 1.0 + bodyH * 0.5, cz),
				Color = timberDark,
				Material = Enum.Material.Wood,
				Parent = model,
			})
		end
		-- Balok silang diagonal di dinding samping rumah agar tampak detail arsitektur pedesaan!
		makePart({
			Name = "SideDiagonalBrace",
			Size = Vector3.new(0.32, 6.4, 0.55),
			CFrame = cf * CFrame.new(cx, 6.5, 1.0 * scaleM) * CFrame.Angles(math.rad(34), 0, 0),
			Color = timberDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
	end
	makePart({
		Name = "MidBeltTimber",
		Size = Vector3.new(bodyW + 0.5, 0.45, bodyD + 0.5),
		CFrame = cf * CFrame.new(0, 3.7, 1.0 * scaleM),
		Color = timberDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})

	-- 3. Beranda Depan Berpagar Kayu, Tiang Ukiran, Bangku Teras & Kanopi Teras
	local porchZ = -(bodyD * 0.5 + 2.9 * scaleM)
	for _, px in ipairs({ -bodyW * 0.5 - 0.3, -2.9, 2.9, bodyW * 0.5 + 0.3 }) do
		makePart({
			Name = "PorchPillar",
			Size = Vector3.new(0.68, 8.4, 0.68),
			CFrame = cf * CFrame.new(px, 5.2, porchZ),
			Color = timberDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	-- Pagar kayu beranda kiri & kanan
	for _, sideSign in ipairs({ -1, 1 }) do
		local railLen = (bodyW * 0.5 + 0.3) - 2.9
		local railCenterX = sideSign * (2.9 + railLen * 0.5)
		makePart({
			Name = "PorchTopRail",
			Size = Vector3.new(railLen, 0.32, 0.38),
			CFrame = cf * CFrame.new(railCenterX, 3.35, porchZ),
			Color = timberDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
		makePart({
			Name = "PorchBottomRail",
			Size = Vector3.new(railLen, 0.24, 0.32),
			CFrame = cf * CFrame.new(railCenterX, 1.75, porchZ),
			Color = timberMid,
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end
	-- Bangku kayu santai di teras depan rumah warga
	makePart({
		Name = "PorchBenchSeat",
		Size = Vector3.new(3.8, 0.28, 1.35),
		CFrame = cf * CFrame.new(-bodyW * 0.30, 2.15, porchZ + 1.35),
		Color = timberMid,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	makePart({
		Name = "PorchCanopy",
		Size = Vector3.new(bodyW + 2.4, 0.55, 5.2),
		CFrame = cf * CFrame.new(0, 9.55, porchZ + 1.4) * CFrame.Angles(math.rad(-15), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = model,
	})

	-- 4. Atap Pelana Curam Berlapis + Jendela Loteng Bulat + Cerobong Bata Berasap Halus
	local gableY = 1.0 + bodyH + 2.3 * scaleM
	makeWedge({
		Name = "RoofGableFront",
		Size = Vector3.new(bodyW - 0.2, 4.6 * scaleM, bodyD * 0.5),
		CFrame = cf * CFrame.new(0, gableY, 1.0 * scaleM - bodyD * 0.25),
		Color = wallCol,
		Material = wallMat,
		Parent = model,
	})
	makeWedge({
		Name = "RoofGableBack",
		Size = Vector3.new(bodyW - 0.2, 4.6 * scaleM, bodyD * 0.5),
		CFrame = cf * CFrame.new(0, gableY, 1.0 * scaleM + bodyD * 0.25) * CFrame.Angles(0, math.rad(180), 0),
		Color = wallCol,
		Material = wallMat,
		Parent = model,
	})
	-- Jendela bundar ventilasi loteng di segitiga atap depan!
	makePart({
		Name = "AtticRoundWindowFrame",
		Size = Vector3.new(0.42, 2.2, 2.2),
		CFrame = cf * CFrame.new(0, gableY - 0.35, 1.0 * scaleM - bodyD * 0.5 - 0.05) * CFrame.Angles(0, math.rad(90), 0),
		Color = timberDark,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})
	makePart({
		Name = "AtticRoundWindowGlass",
		Size = Vector3.new(0.48, 1.65, 1.65),
		CFrame = cf * CFrame.new(0, gableY - 0.35, 1.0 * scaleM - bodyD * 0.5 - 0.06) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(238, 212, 152),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = model,
	})

	local slopeSpan = (bodyD * 0.5) / math.cos(math.rad(35)) + 2.2
	makePart({
		Name = "RoofFront",
		Size = Vector3.new(bodyW + 3.2, 0.78, slopeSpan),
		CFrame = cf * CFrame.new(0, gableY + 0.05, 1.0 * scaleM - bodyD * 0.26) * CFrame.Angles(math.rad(-35), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	makePart({
		Name = "RoofBack",
		Size = Vector3.new(bodyW + 3.2, 0.78, slopeSpan),
		CFrame = cf * CFrame.new(0, gableY + 0.05, 1.0 * scaleM + bodyD * 0.26) * CFrame.Angles(math.rad(35), 0, 0),
		Color = roofColor,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	makePart({
		Name = "RoofRidgeCap",
		Size = Vector3.new(bodyW + 3.6, 0.65, 0.72),
		CFrame = cf * CFrame.new(0, gableY + 2.45 * scaleM, 1.0 * scaleM),
		Color = roofTrimCol,
		Material = Enum.Material.Wood,
		Parent = model,
	})

	local chimney = makePart({
		Name = "Chimney",
		Size = Vector3.new(2.5, 6.8, 2.5),
		CFrame = cf * CFrame.new(bodyW * 0.32, gableY + 1.8, 1.0 * scaleM + 2.2),
		Color = Color3.fromRGB(148, 114, 98),
		Material = Enum.Material.Brick,
		Parent = model,
	})
	makePart({
		Name = "ChimneyCap",
		Size = Vector3.new(3.0, 0.5, 3.0),
		CFrame = cf * CFrame.new(bodyW * 0.32, gableY + 5.3, 1.0 * scaleM + 2.2),
		Color = stoneBaseCol,
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})

	-- 5. Pintu Panel Kayu Ukir + Gagang Kuningan + Jendela Kaca Berbingkai & Daun Jendela (BUKAN Kotak Neon Silau!)
	local frontWallZ = 1.0 * scaleM - bodyD * 0.5
	makePart({
		Name = "DoorFrame",
		Size = Vector3.new(4.3, 6.9, 0.55),
		CFrame = cf * CFrame.new(0, 4.45, frontWallZ - 0.08),
		Color = timberDark,
		Material = Enum.Material.Wood,
		Parent = model,
	})
	local door = makePart({
		Name = "Door",
		Size = Vector3.new(3.6, 6.4, 0.62),
		CFrame = cf * CFrame.new(0, 4.25, frontWallZ - 0.12),
		Color = Color3.fromRGB(122, 80, 48),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	makePart({
		Name = "DoorBrassKnob",
		Size = Vector3.new(0.24, 0.24, 0.28),
		CFrame = cf * CFrame.new(1.25, 4.1, frontWallZ - 0.48),
		Color = Color3.fromRGB(232, 192, 92),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = model,
	})

	-- Jendela depan & samping berbingkai kayu silang + daun jendela terbuka + pot bunga 3D
	local shutterCol = roofColor:Lerp(Color3.fromRGB(64, 82, 72), 0.35)
	for _, xOff in ipairs({ -bodyW * 0.30, bodyW * 0.30 }) do
		makePart({
			Name = "WindowFrame",
			Size = Vector3.new(3.4, 3.6, 0.42),
			CFrame = cf * CFrame.new(xOff, 5.85, frontWallZ - 0.08),
			Color = timberDark,
			Material = Enum.Material.Wood,
			Parent = model,
		})
		-- Cahaya ruang dalam hangat lembut (SmoothPlastic + lapisan Glass bening, TIDAK silau berlebihan!)
		makePart({
			Name = "WindowWarmInterior",
			Size = Vector3.new(2.75, 2.95, 0.32),
			CFrame = cf * CFrame.new(xOff, 5.85, frontWallZ - 0.06),
			Color = Color3.fromRGB(246, 214, 148),
			Material = Enum.Material.SmoothPlastic,
			Parent = model,
		})
		makePart({
			Name = "WindowGlassPane",
			Size = Vector3.new(2.78, 2.98, 0.14),
			CFrame = cf * CFrame.new(xOff, 5.85, frontWallZ - 0.24),
			Color = Color3.fromRGB(218, 238, 242),
			Material = Enum.Material.Glass,
			Transparency = 0.42,
			Parent = model,
		})
		-- Palang kayu silang (+) pada kaca jendela
		makePart({
			Name = "WindowMullionV",
			Size = Vector3.new(0.18, 2.98, 0.24),
			CFrame = cf * CFrame.new(xOff, 5.85, frontWallZ - 0.26),
			Color = timberDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
		makePart({
			Name = "WindowMullionH",
			Size = Vector3.new(2.78, 0.18, 0.24),
			CFrame = cf * CFrame.new(xOff, 5.85, frontWallZ - 0.26),
			Color = timberDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = model,
		})
		-- Sepasang daun jendela kayu terbuka di kiri-kanan jendela
		for _, shSign in ipairs({ -1, 1 }) do
			makePart({
				Name = "WindowShutter",
				Size = Vector3.new(0.82, 3.4, 0.16),
				CFrame = cf * CFrame.new(xOff + shSign * 2.05, 5.85, frontWallZ - 0.26) * CFrame.Angles(0, math.rad(shSign * -18), 0),
				Color = shutterCol,
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				Parent = model,
			})
		end
		-- Kotak tanaman kayu & rumpun bunga 3D di bawah jendela
		makePart({
			Name = "FlowerBox",
			Size = Vector3.new(3.3, 0.78, 0.95),
			CFrame = cf * CFrame.new(xOff, 3.72, frontWallZ - 0.52),
			Color = timberMid,
			Material = Enum.Material.Wood,
			Parent = model,
		})
		for fIdx = -1, 1 do
			makeOrganicMesh(
				model,
				"WindowBloom3D",
				Vector3.new(0.95, 0.72, 0.82),
				cf * CFrame.new(xOff + fIdx * 0.92, 4.24, frontWallZ - 0.52),
				if (fIdx + variant) % 2 == 0 then Color3.fromRGB(236, 112, 118) else Color3.fromRGB(250, 214, 102),
				Enum.Material.LeafyGrass,
				Enum.MeshType.Sphere
			)
		end
	end

	-- Lentera hangat di samping pintu teras setiap rumah desa
	local porchLamp = makePart({
		Name = "PorchWarmLantern",
		Size = Vector3.new(0.72, 0.95, 0.72),
		CFrame = cf * CFrame.new(2.55, 6.45, frontWallZ - 0.55),
		Color = Color3.fromRGB(255, 224, 142),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	local porchLight = Instance.new("PointLight")
	porchLight.Color = Color3.fromRGB(255, 214, 136)
	porchLight.Brightness = 0.95
	porchLight.Range = 16
	porchLight.Shadows = false
	porchLight.Parent = porchLamp

	-- 6. Variasi Samping Rumah Warga agar Perumahan Tampak Hidup & Berbeda-beda!
	if not isPlayerHouse then
		if variant == 0 then
			-- Gudang kayu bakar kecil menempel di sisi kanan rumah!
			makePart({
				Name = "SideWoodshedRoof",
				Size = Vector3.new(3.4, 0.35, 6.4),
				CFrame = cf * CFrame.new(bodyW * 0.5 + 1.5, 5.6, 1.2) * CFrame.Angles(0, 0, math.rad(-20)),
				Color = timberMid,
				Material = Enum.Material.WoodPlanks,
				Parent = model,
			})
			for row = 0, 1 do
				for col = -1, 1 do
					makePart({
						Name = "FirewoodLog",
						Size = Vector3.new(3.6, 0.68, 0.68),
						CFrame = cf * CFrame.new(bodyW * 0.5 + 1.2, 1.45 + row * 0.65, 1.2 + col * 0.74) * CFrame.Angles(0, math.rad(90), 0),
						Color = Color3.fromRGB(124, 86, 52),
						Material = Enum.Material.Wood,
						Shape = Enum.PartType.Cylinder,
						CanCollide = false,
						Parent = model,
					})
				end
			end
		elseif variant == 1 then
			-- Semak taman berbunga rapi di kiri-kanan tangga depan rumah
			for _, sideSign in ipairs({ -1, 1 }) do
				makeOrganicMesh(
					model,
					"GardenShrub3D",
					Vector3.new(3.2, 2.3, 2.8),
					cf * CFrame.new(sideSign * 5.2, 1.25, porchZ - 1.2),
					Color3.fromRGB(78, 138, 68),
					Enum.Material.LeafyGrass,
					Enum.MeshType.Sphere
				)
			end
		else
			-- Pagar halaman kayu rendah di depan kanan-kiri rumah
			for _, sideSign in ipairs({ -1, 1 }) do
				makePart({
					Name = "YardLowFence",
					Size = Vector3.new(5.2, 1.6, 0.28),
					CFrame = cf * CFrame.new(sideSign * 6.0, 1.0, porchZ - 1.6),
					Color = timberMid,
					Material = Enum.Material.WoodPlanks,
					Parent = model,
				})
			end
		end
	end

	if customLabel then
		local hallSign = makePart({
			Name = "HallCarvedSign",
			Size = Vector3.new(8.6, 1.9, 0.36),
			CFrame = cf * CFrame.new(0, 9.85, porchZ - 0.15),
			Color = Color3.fromRGB(74, 54, 36),
			Material = Enum.Material.WoodPlanks,
			Parent = model,
		})
		addCarvedSign(hallSign, customLabel, "Pusat Musyawarah Desa Harmoni")
		addBillboard(body, customLabel, "Pusat Musyawarah Desa", 10.4, Color3.fromRGB(74, 68, 56))
	end
end

local function buildFarmPlot(parent: Instance, plotId: string, areaId: string, pos: Vector3, unlocked: boolean): Model
	local plot = Instance.new("Model")
	plot.Name = plotId
	plot:SetAttribute("PlotId", plotId)
	plot:SetAttribute("AreaId", areaId)
	plot:SetAttribute("Unlocked", unlocked)
	plot.Parent = parent

	makePart({
		Name = "Border",
		Size = Vector3.new(8.2, 1.2, 8.2),
		Position = pos + Vector3.new(0, 0.1, 0),
		Color = Color3.fromRGB(142, 106, 70),
		Material = Enum.Material.WoodPlanks,
		Parent = plot,
	})

	local soil = makePart({
		Name = "Soil",
		Size = Vector3.new(7.4, 1.15, 7.4),
		Position = pos + Vector3.new(0, 0.25, 0),
		Color = if unlocked then Color3.fromRGB(148, 118, 86) else Color3.fromRGB(118, 126, 94),
		Material = Enum.Material.Ground,
		Parent = plot,
	})
	plot.PrimaryPart = soil

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FarmPrompt"
	prompt.ActionText = "Cangkul Tanah"
	prompt.ObjectText = "Petak Kebun"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Enabled = unlocked
	prompt.Parent = soil

	-- Tombol kedua: kesuburan tanah, riwayat tanam, & pemeriksaan daun
	local inspect = Instance.new("ProximityPrompt")
	inspect.Name = "InspectPrompt"
	inspect.ActionText = "Periksa Daun & Tanah"
	inspect.ObjectText = ""
	inspect.KeyboardKeyCode = Enum.KeyCode.R
	inspect.GamepadKeyCode = Enum.KeyCode.ButtonY
	inspect.UIOffset = Vector2.new(0, 78)
	inspect.HoldDuration = 0
	inspect.MaxActivationDistance = 9
	inspect.RequiresLineOfSight = false
	inspect.Enabled = unlocked
	inspect.Parent = soil

	table.insert(allPlotModels, plot)
	return plot
end

local function buildLockSign(parent: Instance, areaId: string, title: string, price: number, pos: Vector3): (Model, ProximityPrompt)
	local signModel = Instance.new("Model")
	signModel.Name = "LockSign_" .. areaId
	signModel.Parent = parent

	makePart({
		Name = "Post",
		Size = Vector3.new(0.6, 4.8, 0.6),
		Position = pos + Vector3.new(0, 2.0, 0),
		Color = Color3.fromRGB(108, 78, 52),
		Material = Enum.Material.Wood,
		Parent = signModel,
	})
	local board = makePart({
		Name = "Board",
		Size = Vector3.new(6.4, 3.0, 0.5),
		Position = pos + Vector3.new(0, 4.4, 0),
		Color = Color3.fromRGB(132, 92, 58),
		Material = Enum.Material.WoodPlanks,
		Parent = signModel,
	})

	addCarvedSign(board, title, "Buka Lahan — " .. tostring(price) .. " G")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Beli & Buka Lahan (" .. tostring(price) .. " G)"
	prompt.ObjectText = title
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = board

	return signModel, prompt
end

-- === RUMAH KACA LUAS & BISA DIMASUKI (INTERIOR WALKABLE + PINTU GANDA TERBUKA + MEJA TANAM 3D!) ===
local function buildGreenhouse(parent: Instance, pos: Vector3, labelTitle: string?, doorFacingX: number?)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local base = Vector3.new(pos.X, gy, pos.Z)
	local doorDir = doorFacingX or -1

	local gh = Instance.new("Model")
	gh.Name = if labelTitle == "Rumah Kaca Riset" then "GreenhousePenelitian" else "GreenhouseBesar"
	gh.Parent = parent

	local W = 26 -- Lebar sumbu X (diperlebar jauh!)
	local L = 30 -- Panjang sumbu Z
	local halfW = W / 2 -- 13
	local halfL = L / 2 -- 15
	local floorTop = 0.75
	local kneeH = 1.7
	local wallTop = floorTop + 9.5 -- 10.25
	local doorW = 8.0
	local doorH = 8.0
	local sideSegLen = (L - doorW) / 2 -- 11.0

	local frameCol = Color3.fromRGB(238, 242, 244)
	local glassCol = Color3.fromRGB(212, 242, 244)
	local kneeCol = Color3.fromRGB(168, 156, 138)

	-- 1. Lantai Batu/Beton Luas + Jalur Masuk Landai (bebas tersangkut!)
	makePart({
		Name = "BaseFloor",
		Size = Vector3.new(W + 0.8, 1.5, L + 0.8),
		Position = base + Vector3.new(0, floorTop - 0.75, 0),
		Color = Color3.fromRGB(178, 168, 150),
		Material = Enum.Material.Cobblestone,
		Parent = gh,
	})
	-- Jalur jalan setapak rapi di dalam rumah kaca (sumbu X & Z)
	makePart({
		Name = "InteriorWalkwayX",
		Size = Vector3.new(W - 2.4, 0.1, 6.8),
		Position = base + Vector3.new(0, floorTop + 0.05, 0),
		Color = Color3.fromRGB(204, 194, 174),
		Material = Enum.Material.Concrete,
		Parent = gh,
	})
	makePart({
		Name = "InteriorWalkwayZ",
		Size = Vector3.new(6.8, 0.1, L - 2.4),
		Position = base + Vector3.new(0, floorTop + 0.05, 0),
		Color = Color3.fromRGB(204, 194, 174),
		Material = Enum.Material.Concrete,
		Parent = gh,
	})
	-- Undakan/ramp masuk di depan pintu ganda
	makePart({
		Name = "EntryRamp",
		Size = Vector3.new(3.6, 0.65, doorW + 1.4),
		Position = base + Vector3.new(doorDir * (halfW + 1.6), 0.30, 0),
		Color = Color3.fromRGB(184, 172, 154),
		Material = Enum.Material.Cobblestone,
		Parent = gh,
	})

	-- 2. Dinding Belakang Penuh (dinding rendah batu + panel kaca bening tinggi)
	local backX = -doorDir * (halfW - 0.3)
	makePart({
		Name = "BackKneeWall",
		Size = Vector3.new(0.6, kneeH, L),
		Position = base + Vector3.new(backX, floorTop + kneeH / 2, 0),
		Color = kneeCol,
		Material = Enum.Material.Brick,
		Parent = gh,
	})
	makePart({
		Name = "BackGlassWall",
		Size = Vector3.new(0.28, wallTop - floorTop - kneeH, L - 0.6),
		Position = base + Vector3.new(backX, floorTop + kneeH + (wallTop - floorTop - kneeH) / 2, 0),
		Color = glassCol,
		Material = Enum.Material.Glass,
		Transparency = 0.62,
		Parent = gh,
	})

	-- 3. Dinding Depan BERPINTU LEBAR (8 stud x 8 stud -> BISA MASUK LELUASA!)
	local frontX = doorDir * (halfW - 0.3)
	for _, zSign in ipairs({ -1, 1 }) do
		local segCenterZ = zSign * (doorW / 2 + sideSegLen / 2)
		makePart({
			Name = "FrontKneeWall",
			Size = Vector3.new(0.6, kneeH, sideSegLen),
			Position = base + Vector3.new(frontX, floorTop + kneeH / 2, segCenterZ),
			Color = kneeCol,
			Material = Enum.Material.Brick,
			Parent = gh,
		})
		makePart({
			Name = "FrontGlassWall",
			Size = Vector3.new(0.28, wallTop - floorTop - kneeH, sideSegLen - 0.3),
			Position = base + Vector3.new(frontX, floorTop + kneeH + (wallTop - floorTop - kneeH) / 2, segCenterZ),
			Color = glassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			Parent = gh,
		})
	end
	-- Kaca atas pintu (transom) + palang kusen putih
	local transomH = (wallTop - floorTop) - doorH
	makePart({
		Name = "DoorTransomGlass",
		Size = Vector3.new(0.28, transomH, doorW),
		Position = base + Vector3.new(frontX, floorTop + doorH + transomH / 2, 0),
		Color = glassCol,
		Material = Enum.Material.Glass,
		Transparency = 0.58,
		Parent = gh,
	})
	makePart({
		Name = "DoorHeaderFrame",
		Size = Vector3.new(0.65, 0.45, doorW + 0.8),
		Position = base + Vector3.new(frontX, floorTop + doorH, 0),
		Color = frameCol,
		Material = Enum.Material.Metal,
		Parent = gh,
	})
	-- Dua Daun Pintu Kaca Terbuka Lebar ke Luar (CanCollide = false agar nyaman dilalui!)
	for _, zSign in ipairs({ -1, 1 }) do
		local hingePos = base + Vector3.new(frontX, floorTop + doorH / 2, zSign * (doorW / 2))
		local openYaw = math.rad(doorDir * zSign * 62)
		local leafCF = CFrame.new(hingePos)
			* CFrame.Angles(0, openYaw, 0)
			* CFrame.new(0, 0, -zSign * (doorW / 4 - 0.15))
		makePart({
			Name = "OpenGlassDoorLeaf",
			Size = Vector3.new(0.22, doorH - 0.25, doorW / 2 - 0.3),
			CFrame = leafCF,
			Color = Color3.fromRGB(206, 240, 244),
			Material = Enum.Material.Glass,
			Transparency = 0.52,
			CanCollide = false,
			Parent = gh,
		})
		makePart({
			Name = "DoorFrameVertical",
			Size = Vector3.new(0.42, doorH, 0.35),
			Position = base + Vector3.new(frontX, floorTop + doorH / 2, zSign * (doorW / 2)),
			Color = frameCol,
			Material = Enum.Material.Metal,
			Parent = gh,
		})
	end

	-- 4. Dinding Utara & Selatan + Kaca Segitiga Gable di Bawah Atap
	for _, zSign in ipairs({ -1, 1 }) do
		local endZ = zSign * (halfL - 0.3)
		makePart({
			Name = "SideKneeWall",
			Size = Vector3.new(W, kneeH, 0.6),
			Position = base + Vector3.new(0, floorTop + kneeH / 2, endZ),
			Color = kneeCol,
			Material = Enum.Material.Brick,
			Parent = gh,
		})
		makePart({
			Name = "SideGlassWall",
			Size = Vector3.new(W - 0.6, wallTop - floorTop - kneeH, 0.28),
			Position = base + Vector3.new(0, floorTop + kneeH + (wallTop - floorTop - kneeH) / 2, endZ),
			Color = glassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			Parent = gh,
		})
		-- Gable kaca segitiga kiri & kanan menutup celah atap pelana (tinggi bertemu di X = 0!)
		local gableH = 4.6
		makeWedge({
			Name = "GableGlassL",
			Size = Vector3.new(0.26, gableH, halfW),
			CFrame = CFrame.new(base + Vector3.new(-halfW / 2, wallTop + gableH / 2, endZ)) * CFrame.Angles(0, math.rad(90), 0),
			Color = glassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			CanCollide = true,
			Parent = gh,
		})
		makeWedge({
			Name = "GableGlassR",
			Size = Vector3.new(0.26, gableH, halfW),
			CFrame = CFrame.new(base + Vector3.new(halfW / 2, wallTop + gableH / 2, endZ)) * CFrame.Angles(0, math.rad(-90), 0),
			Color = glassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.62,
			CanCollide = true,
			Parent = gh,
		})
	end

	-- 5. Rangka Aluminium Putih + Kuda-kuda Atap + Atap Kaca Pelana Lebar
	for _, fx in ipairs({ -halfW + 0.3, halfW - 0.3 }) do
		for dz = -halfL + 0.3, halfL - 0.2, 5.88 do
			if not (fx == frontX and math.abs(dz) < doorW / 2 - 0.2) then
				makePart({
					Name = "FramePost",
					Size = Vector3.new(0.4, wallTop - floorTop + 0.2, 0.4),
					Position = base + Vector3.new(fx, floorTop + (wallTop - floorTop) / 2, dz),
					Color = frameCol,
					Material = Enum.Material.Metal,
					Parent = gh,
				})
			end
		end
		-- Balok eaves horizontal di puncak dinding
		makePart({
			Name = "EavesBeam",
			Size = Vector3.new(0.45, 0.45, L + 0.4),
			Position = base + Vector3.new(fx, wallTop, 0),
			Color = frameCol,
			Material = Enum.Material.Metal,
			Parent = gh,
		})
	end
	for _, dz in ipairs({ -halfL + 0.3, halfL - 0.3 }) do
		makePart({
			Name = "EndBeam",
			Size = Vector3.new(W, 0.45, 0.45),
			Position = base + Vector3.new(0, wallTop, dz),
			Color = frameCol,
			Material = Enum.Material.Metal,
			Parent = gh,
		})
	end

	local roofPitch = math.atan2(4.6, halfW)
	local slopeLen = math.sqrt(halfW * halfW + 4.6 * 4.6) + 1.2
	local ridgeY = wallTop + 4.6

	makePart({
		Name = "GlassRoofL",
		Size = Vector3.new(slopeLen, 0.32, L + 1.2),
		CFrame = CFrame.new(base + Vector3.new(-halfW / 2 - 0.15, wallTop + 2.35, 0)) * CFrame.Angles(0, 0, roofPitch),
		Color = Color3.fromRGB(220, 246, 248),
		Material = Enum.Material.Glass,
		Transparency = 0.56,
		Parent = gh,
	})
	makePart({
		Name = "GlassRoofR",
		Size = Vector3.new(slopeLen, 0.32, L + 1.2),
		CFrame = CFrame.new(base + Vector3.new(halfW / 2 + 0.15, wallTop + 2.35, 0)) * CFrame.Angles(0, 0, -roofPitch),
		Color = Color3.fromRGB(220, 246, 248),
		Material = Enum.Material.Glass,
		Transparency = 0.56,
		Parent = gh,
	})
	local ridgeBeam = makePart({
		Name = "RoofRidgeBeam",
		Size = Vector3.new(0.55, 0.55, L + 1.4),
		Position = base + Vector3.new(0, ridgeY + 0.1, 0),
		Color = frameCol,
		Material = Enum.Material.Metal,
		Parent = gh,
	})
	-- Kuda-kuda atap (trusses) & 2 lampu tumbuh hangat di dalam rumah kaca!
	for _, dz in ipairs({ -10, 0, 10 }) do
		makePart({
			Name = "RoofTieBeam",
			Size = Vector3.new(W - 0.6, 0.28, 0.28),
			Position = base + Vector3.new(0, wallTop + 0.1, dz),
			Color = frameCol,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = gh,
		})
	end
	for _, dz in ipairs({ -7.5, 7.5 }) do
		makePart({
			Name = "LampCord",
			Size = Vector3.new(0.12, 3.6, 0.12),
			Position = base + Vector3.new(0, ridgeY - 1.9, dz),
			Color = Color3.fromRGB(92, 96, 102),
			CanCollide = false,
			Parent = gh,
		})
		local lamp = makePart({
			Name = "GrowLight",
			Size = Vector3.new(2.2, 0.35, 2.2),
			Position = base + Vector3.new(0, ridgeY - 3.7, dz),
			Color = Color3.fromRGB(255, 244, 212),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = gh,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 242, 206)
		pl.Brightness = 1.25
		pl.Range = 28
		pl.Shadows = false
		pl.Parent = lamp
	end

	-- 6. INTERIOR LUAS: 4 Meja Semai Kayu di Kiri-Kanan Lorong Tengah + Tanaman 3D Realistis!
	local benchSpecs = {
		{ Vector3.new(-6.6, 0, -9.2), "Tomat" },
		{ Vector3.new(6.6, 0, -9.2), "Kubis" },
		{ Vector3.new(-6.6, 0, 9.2), "Kubis" },
		{ Vector3.new(6.6, 0, 9.2), "Tomat" },
	}
	for bIdx, spec in ipairs(benchSpecs) do
		local bCenter = base + Vector3.new(spec[1].X, floorTop, spec[1].Z)
		local bKind = spec[2]
		-- Kaki meja kayu 4 sudut
		for _, lx in ipairs({ -3.4, 3.4 }) do
			for _, lz in ipairs({ -2.0, 2.0 }) do
				makePart({
					Name = "BenchLeg",
					Size = Vector3.new(0.35, 1.8, 0.35),
					Position = bCenter + Vector3.new(lx, 0.9, lz),
					Color = Color3.fromRGB(116, 84, 54),
					Material = Enum.Material.Wood,
					Parent = gh,
				})
			end
		end
		-- Bak tanam kayu + tanah subur
		makePart({
			Name = "PlanterBench_" .. tostring(bIdx),
			Size = Vector3.new(7.8, 0.95, 4.8),
			Position = bCenter + Vector3.new(0, 1.95, 0),
			Color = Color3.fromRGB(142, 104, 68),
			Material = Enum.Material.WoodPlanks,
			Parent = gh,
		})
		makePart({
			Name = "PlanterSoil_" .. tostring(bIdx),
			Size = Vector3.new(7.0, 0.9, 4.0),
			Position = bCenter + Vector3.new(0, 2.08, 0),
			Color = Color3.fromRGB(88, 62, 38),
			Material = Enum.Material.Ground,
			Parent = gh,
		})
		-- 3 tanaman 3D realistis berjejer rapi di atas meja semai!
		for col = -1, 1 do
			buildResearchRealisticCrop(gh, bCenter + Vector3.new(col * 2.35, 2.52, 0), bKind)
		end
	end

	-- 7. Papan Nama Ukiran Kayu di Atas Pintu Masuk Rumah Kaca
	local titleStr = labelTitle or "Rumah Kaca Desa"
	local subStr = if labelTitle == "Rumah Kaca Riset" then "Masuk untuk Mengamati Tanaman" else "Pembibitan & Uji Tanaman"
	local signBoard = makePart({
		Name = "GreenhouseSignBoard",
		Size = Vector3.new(7.6, 1.9, 0.35),
		CFrame = CFrame.new(base + Vector3.new(frontX + doorDir * 0.45, floorTop + doorH + 1.05, 0))
			* CFrame.Angles(0, math.rad(if doorDir == -1 then 90 else -90), 0),
		Color = Color3.fromRGB(72, 98, 76),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = gh,
	})
	addCarvedSign(signBoard, titleStr, subStr)
	addBillboard(ridgeBeam, titleStr, subStr, 2.8, nil, 120)
end

local function buildFarmBarn(parent: Instance, pos: Vector3)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local base = Vector3.new(pos.X, gy, pos.Z)

	local barn = Instance.new("Model")
	barn.Name = "LumbungPertanian"
	barn.Parent = parent

	local redWood = Color3.fromRGB(168, 66, 54)
	local creamTrim = Color3.fromRGB(242, 236, 220)
	local roofSlate = Color3.fromRGB(76, 68, 64)

	-- Pondasi batu kali keliling
	makePart({
		Name = "BarnStonePlinth",
		Size = Vector3.new(19.2, 2.2, 21.4),
		Position = base + Vector3.new(0, 0.5, 0),
		Color = Color3.fromRGB(138, 138, 134),
		Material = Enum.Material.Cobblestone,
		Parent = barn,
	})
	local body = makePart({
		Name = "BarnBody",
		Size = Vector3.new(18.0, 11.4, 20.0),
		Position = base + Vector3.new(0, 7.1, 0),
		Color = redWood,
		Material = Enum.Material.WoodPlanks,
		Parent = barn,
	})
	-- Loteng atas (Gambrel Loft)
	makePart({
		Name = "BarnLoftCore",
		Size = Vector3.new(12.2, 4.8, 19.8),
		Position = base + Vector3.new(0, 14.8, 0),
		Color = redWood,
		Material = Enum.Material.WoodPlanks,
		Parent = barn,
	})
	-- Pilaster sudut kayu putih
	for _, cx in ipairs({ -8.85, 8.85 }) do
		for _, cz in ipairs({ -9.85, 9.85 }) do
			makePart({
				Name = "BarnCornerTrim",
				Size = Vector3.new(0.65, 11.6, 0.65),
				Position = base + Vector3.new(cx, 7.1, cz),
				Color = creamTrim,
				Material = Enum.Material.Wood,
				Parent = barn,
			})
		end
	end
	-- Pintu Ganda Lumbung dengan silang X putih klasik menghadap Timur (+X ke arah kebun!)
	for _, dz in ipairs({ -2.4, 2.4 }) do
		makePart({
			Name = "BarnDoubleDoor",
			Size = Vector3.new(0.45, 7.8, 4.4),
			Position = base + Vector3.new(9.15, 5.4, dz),
			Color = Color3.fromRGB(142, 54, 44),
			Material = Enum.Material.WoodPlanks,
			Parent = barn,
		})
		makePart({
			Name = "DoorFrameBorder",
			Size = Vector3.new(0.52, 8.1, 0.32),
			Position = base + Vector3.new(9.2, 5.4, dz + (if dz < 0 then -2.1 else 2.1)),
			Color = creamTrim,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = barn,
		})
		for _, diag in ipairs({ -30, 30 }) do
			makePart({
				Name = "DoorCrossBrace",
				Size = Vector3.new(0.54, 0.28, 8.2),
				CFrame = CFrame.new(base + Vector3.new(9.22, 5.4, dz)) * CFrame.Angles(math.rad(diag), 0, 0),
				Color = creamTrim,
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = barn,
			})
		end
	end
	-- Pintu loteng jerami atas + balok kerekan kayu
	makePart({
		Name = "HayloftDoor",
		Size = Vector3.new(0.45, 3.6, 3.4),
		Position = base + Vector3.new(6.25, 14.6, 0),
		Color = Color3.fromRGB(124, 48, 38),
		Material = Enum.Material.WoodPlanks,
		Parent = barn,
	})
	makePart({
		Name = "HayloftHoistBeam",
		Size = Vector3.new(3.6, 0.45, 0.45),
		Position = base + Vector3.new(7.4, 17.1, 0),
		Color = Color3.fromRGB(98, 68, 44),
		Material = Enum.Material.Wood,
		Parent = barn,
	})
	-- Atap Gambrel 4-kemiringan khas lumbung Eropa/Amerika realistis
	for _, sideSign in ipairs({ -1, 1 }) do
		makePart({
			Name = "GambrelLowerRoof",
			Size = Vector3.new(6.2, 0.65, 22.4),
			CFrame = CFrame.new(base + Vector3.new(sideSign * 8.0, 14.2, 0)) * CFrame.Angles(0, 0, math.rad(-sideSign * 52)),
			Color = roofSlate,
			Material = Enum.Material.Slate,
			Parent = barn,
		})
		makePart({
			Name = "GambrelUpperRoof",
			Size = Vector3.new(7.4, 0.65, 22.4),
			CFrame = CFrame.new(base + Vector3.new(sideSign * 3.1, 18.0, 0)) * CFrame.Angles(0, 0, math.rad(-sideSign * 22)),
			Color = roofSlate,
			Material = Enum.Material.Slate,
			Parent = barn,
		})
	end
	addBillboard(body, "Lumbung Panen", "Penyimpanan Hasil Ladang", 12.2)
end

-- === KINCIR ANGIN 3D REALISTIS SEGI-DELAPAN BERBALKON & LAYAR KISI-KISI KANVAS (GAMBAR 4!) ===
local function buildWindmill(parent: Instance, xzPos: Vector3)
	local gy = TerrainBuilder.GetGroundY(xzPos.X, xzPos.Z)
	local base = Vector3.new(xzPos.X, gy - 0.8, xzPos.Z)

	local wm = Instance.new("Model")
	wm.Name = "KincirAngin"
	wm:SetAttribute("AssetSlot", "KincirAngin")
	wm:SetAttribute("SlotCFrame", CFrame.new(Vector3.new(xzPos.X, gy, xzPos.Z)))
	wm:SetAttribute("SlotSize", Vector3.new(18, 42, 18))
	wm.Parent = parent

	local stoneCol = Color3.fromRGB(138, 136, 130)
	local stoneTrimCol = Color3.fromRGB(168, 166, 158)
	local darkOak = Color3.fromRGB(88, 58, 36)
	local warmPlaster = Color3.fromRGB(238, 226, 202)
	local domeCopper = Color3.fromRGB(78, 96, 86)
	local sailCanvas = Color3.fromRGB(250, 242, 224)

	-- Helper pembuat cincin dinding segi-delapan (Octagonal Masonry / Smock Tower) sehingga 0% kotak kaku!
	local function buildOctagonSection(secName: string, yBottom: number, height: number, radius: number, mat: Enum.Material, col: Color3, withRibs: boolean)
		local facetWidth = 2 * radius * math.tan(math.pi / 8) + 0.28
		local thick = 1.35
		for s = 0, 7 do
			local ang = math.rad(s * 45)
			local cf = CFrame.new(base + Vector3.new(0, yBottom + height * 0.5, 0))
				* CFrame.Angles(0, ang, 0)
				* CFrame.new(0, 0, radius - thick * 0.5)
			makePart({
				Name = secName .. "_Facet_" .. tostring(s + 1),
				Size = Vector3.new(facetWidth, height, thick),
				CFrame = cf,
				Color = col,
				Material = mat,
				Parent = wm,
			})
			if withRibs then
				local ribAng = math.rad(s * 45 + 22.5)
				local rcf = CFrame.new(base + Vector3.new(0, yBottom + height * 0.5, 0))
					* CFrame.Angles(0, ribAng, 0)
					* CFrame.new(0, 0, radius / math.cos(math.pi / 8) - 0.18)
				makePart({
					Name = secName .. "_OakRib_" .. tostring(s + 1),
					Size = Vector3.new(0.58, height + 0.2, 0.58),
					CFrame = rcf,
					Color = darkOak,
					Material = Enum.Material.Wood,
					Parent = wm,
				})
			end
		end
	end

	-- 1. Pondasi Batu Kali Segi-Delapan Kokoh + Tangga Batu & Pintu Kayu Lengkung
	buildOctagonSection("StonePlinth", -1.2, 10.2, 7.8, Enum.Material.Cobblestone, stoneCol, false)
	makePart({
		Name = "PlinthCornice",
		Size = Vector3.new(1.1, 16.6, 16.6),
		CFrame = CFrame.new(base + Vector3.new(0, 9.0, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = stoneTrimCol,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})
	-- Pintu kayu ek lengkung menghadap Selatan (+Z ke arah desa!)
	for step = 1, 3 do
		makePart({
			Name = "MillStep_" .. tostring(step),
			Size = Vector3.new(4.8, 0.65, 1.4),
			Position = base + Vector3.new(0, step * 0.55, 7.6 + (4 - step) * 0.9),
			Color = stoneTrimCol,
			Material = Enum.Material.Cobblestone,
			Parent = wm,
		})
	end
	makePart({
		Name = "MillOakDoor",
		Size = Vector3.new(3.6, 5.8, 0.55),
		Position = base + Vector3.new(0, 4.6, 7.72),
		Color = Color3.fromRGB(112, 74, 44),
		Material = Enum.Material.WoodPlanks,
		Parent = wm,
	})
	makePart({
		Name = "MillDoorArch",
		Size = Vector3.new(0.58, 3.6, 3.6),
		CFrame = CFrame.new(base + Vector3.new(0, 7.4, 7.72)) * CFrame.Angles(0, math.rad(-90), 0),
		Color = darkOak,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})

	-- 2. Balkon Panggung Kayu Segi-Delapan Mengelilingi Menara (Millers' Gallery) + 8 Penyangga Miring!
	makePart({
		Name = "GalleryDeck",
		Size = Vector3.new(0.62, 21.6, 21.6),
		CFrame = CFrame.new(base + Vector3.new(0, 9.55, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(136, 94, 58),
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})
	local railSpan = 2 * 10.3 * math.tan(math.pi / 8) + 0.2
	for s = 0, 7 do
		local ang = math.rad(s * 45)
		local outCF = CFrame.new(base) * CFrame.Angles(0, ang, 0)
		-- Balok siku penyangga balkon dari dinding batu
		makePart({
			Name = "GalleryBrace_" .. tostring(s + 1),
			Size = Vector3.new(0.48, 4.8, 0.48),
			CFrame = outCF * CFrame.new(0, 7.3, 8.8) * CFrame.Angles(math.rad(-36), 0, 0),
			Color = darkOak,
			Material = Enum.Material.Wood,
			Parent = wm,
		})
		-- Tiang & pagar pengaman balkon segi-delapan
		makePart({
			Name = "GalleryPost_" .. tostring(s + 1),
			Size = Vector3.new(0.42, 3.0, 0.42),
			CFrame = CFrame.new(base) * CFrame.Angles(0, ang + math.rad(22.5), 0) * CFrame.new(0, 11.2, 10.4),
			Color = darkOak,
			Material = Enum.Material.Wood,
			Parent = wm,
		})
		makePart({
			Name = "GalleryHandrail_" .. tostring(s + 1),
			Size = Vector3.new(railSpan, 0.28, 0.32),
			CFrame = outCF * CFrame.new(0, 12.45, 10.2),
			Color = darkOak,
			Material = Enum.Material.Wood,
			Parent = wm,
		})
		makePart({
			Name = "GalleryMidrail_" .. tostring(s + 1),
			Size = Vector3.new(railSpan, 0.20, 0.24),
			CFrame = outCF * CFrame.new(0, 11.1, 10.2),
			Color = Color3.fromRGB(122, 84, 52),
			Material = Enum.Material.Wood,
			Parent = wm,
		})
	end

	-- 3. Menara Segi-Delapan Meruncing 3 Tingkat (Tapered Smock Tower: radius 6.3 -> 5.4 -> 4.5) + Sabuk Kayu & Jendela Hangat!
	buildOctagonSection("TowerTier1", 9.7, 7.6, 6.3, Enum.Material.SmoothPlastic, warmPlaster, true)
	buildOctagonSection("TowerTier2", 17.1, 7.4, 5.45, Enum.Material.SmoothPlastic, warmPlaster, true)
	buildOctagonSection("TowerTier3", 24.3, 6.8, 4.65, Enum.Material.SmoothPlastic, warmPlaster, true)

	for idx, tierInfo in ipairs({ { 17.2, 12.9 }, { 24.4, 11.2 }, { 31.0, 9.8 } }) do
		makePart({
			Name = "TowerBeltRing_" .. tostring(idx),
			Size = Vector3.new(0.65, tierInfo[2], tierInfo[2]),
			CFrame = CFrame.new(base + Vector3.new(0, tierInfo[1], 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = darkOak,
			Material = Enum.Material.Wood,
			Shape = Enum.PartType.Cylinder,
			Parent = wm,
		})
	end

	-- Jendela berbingkai kayu bercahaya hangat di 4 penjuru menara
	for _, wSpec in ipairs({ { 0, 13.8, 6.28 }, { 90, 20.6, 5.42 }, { 180, 20.6, 5.42 }, { 270, 13.8, 6.28 }, { 0, 27.2, 4.62 } }) do
		local wcf = CFrame.new(base + Vector3.new(0, wSpec[2], 0))
			* CFrame.Angles(0, math.rad(wSpec[1]), 0)
			* CFrame.new(0, 0, wSpec[3])
		makePart({
			Name = "MillWindowFrame",
			Size = Vector3.new(2.2, 3.0, 0.36),
			CFrame = wcf,
			Color = darkOak,
			Material = Enum.Material.Wood,
			Parent = wm,
		})
		makePart({
			Name = "MillWindowGlow",
			Size = Vector3.new(1.6, 2.4, 0.42),
			CFrame = wcf,
			Color = Color3.fromRGB(255, 226, 152),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = wm,
		})
	end

	-- 4. Atap Kubah Kayu & Tembaga 3D (Domed Cap) + Penunjuk Arah Angin + Ekor Penyeimbang Belakang
	makePart({
		Name = "CapEavesRing",
		Size = Vector3.new(0.85, 11.2, 11.2),
		CFrame = CFrame.new(base + Vector3.new(0, 31.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = darkOak,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})
	makeOrganicMesh(
		wm,
		"WindmillDomeCap",
		Vector3.new(10.6, 7.6, 10.6),
		CFrame.new(base + Vector3.new(0, 33.4, 0)),
		domeCopper,
		Enum.Material.Slate,
		Enum.MeshType.Sphere
	)
	makeOrganicMesh(
		wm,
		"WindmillUpperCap",
		Vector3.new(5.2, 4.2, 5.2),
		CFrame.new(base + Vector3.new(0, 36.6, 0)),
		Color3.fromRGB(92, 112, 100),
		Enum.Material.Slate,
		Enum.MeshType.Sphere
	)
	makePart({
		Name = "WeathervaneSpire",
		Size = Vector3.new(3.4, 0.22, 0.22),
		CFrame = CFrame.new(base + Vector3.new(0, 39.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(214, 178, 86),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		CanCollide = false,
		Parent = wm,
	})
	-- Ekor kayu penyeimbang arah angin di sisi belakang kubah (-Z)
	makePart({
		Name = "RearTailpole",
		Size = Vector3.new(0.55, 0.55, 12.5),
		CFrame = CFrame.new(base + Vector3.new(0, 29.2, -9.2)) * CFrame.Angles(math.rad(26), 0, 0),
		Color = darkOak,
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = wm,
	})

	-- 5. Poros Besi & 4 Bilah Layar Kisi-Kisi Kayu + Kain Kanvas Realistis Berputar Halus!
	makePart({
		Name = "WindshaftNeck",
		Size = Vector3.new(4.8, 1.55, 1.55),
		CFrame = CFrame.new(base + Vector3.new(0, 32.2, 4.8)) * CFrame.Angles(0, math.rad(-90), 0),
		Color = darkOak,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})
	local hub = makePart({
		Name = "BladeHub",
		Size = Vector3.new(2.2, 2.5, 2.5),
		CFrame = CFrame.new(base + Vector3.new(0, 32.2, 7.2)) * CFrame.Angles(0, math.rad(-90), 0),
		Color = Color3.fromRGB(54, 56, 60),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = wm,
	})

	local rotorParts: { { Part: BasePart, Offset: CFrame } } = {}
	local function addRotorPart(pName: string, sz: Vector3, col: Color3, mat: Enum.Material, relOffset: CFrame)
		local p = makePart({
			Name = pName,
			Size = sz,
			CFrame = hub.CFrame * relOffset,
			Color = col,
			Material = mat,
			CanCollide = false,
			Parent = wm,
		})
		table.insert(rotorParts, { Part = p, Offset = relOffset })
	end

	-- Poros kubah depan besi (Nosecone)
	local nose = makeOrganicMesh(
		wm,
		"RotorNoseCone",
		Vector3.new(1.8, 2.1, 2.1),
		hub.CFrame * CFrame.new(1.1, 0, 0),
		Color3.fromRGB(68, 72, 76),
		Enum.Material.Metal,
		Enum.MeshType.Sphere
	)
	table.insert(rotorParts, { Part = nose, Offset = CFrame.new(1.1, 0, 0) })

	-- 4 Bilah Layar (perhatikan sumbu putar hub telah diputar Y+90, sehingga bidang putar bilah berada di bidang Y-Z lokal hub!)
	for i = 0, 3 do
		local baseSpin = CFrame.Angles(math.rad(i * 90), 0, 0)
		local sailCant = CFrame.Angles(0, math.rad(11), 0)
		-- Batang utama kayu ek tebal sepanjang 16.4 stud
		addRotorPart(
			"SailMainSpar_" .. tostring(i + 1),
			Vector3.new(0.48, 16.4, 0.48),
			darkOak,
			Enum.Material.Wood,
			baseSpin * CFrame.new(0.2, 8.6, 0)
		)
		-- Bingkai kayu tepi luar kisi-kisi
		addRotorPart(
			"SailOuterHem_" .. tostring(i + 1),
			Vector3.new(0.22, 13.4, 0.22),
			Color3.fromRGB(116, 78, 48),
			Enum.Material.Wood,
			baseSpin * sailCant * CFrame.new(0.24, 10.1, 2.55)
		)
		-- Kain layar kanvas krem terkembang angin
		addRotorPart(
			"SailCanvas_" .. tostring(i + 1),
			Vector3.new(0.08, 12.8, 2.18),
			sailCanvas,
			Enum.Material.Fabric,
			baseSpin * sailCant * CFrame.new(0.18, 10.1, 1.32)
		)
		-- 7 Palang kisi-kisi kayu melintang di atas kain layar!
		for r = 0, 6 do
			local ry = 3.7 + r * 2.12
			addRotorPart(
				"SailLatticeRung_" .. tostring(i + 1) .. "_" .. tostring(r + 1),
				Vector3.new(0.20, 0.20, 2.55),
				Color3.fromRGB(118, 80, 48),
				Enum.Material.Wood,
				baseSpin * sailCant * CFrame.new(0.26, ry, 1.28)
			)
		end
	end

	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.04 then
			return
		end
		local stepDt = accum
		accum = 0
		if hub.Parent then
			hub.CFrame = hub.CFrame * CFrame.Angles(stepDt * 0.48, 0, 0)
			for _, item in ipairs(rotorParts) do
				item.Part.CFrame = hub.CFrame * item.Offset
			end
		end
	end)
end

local function buildVillageEntrance(parent: Instance)
	local entrance = Instance.new("Model")
	entrance.Name = "GerbangDesaHarmoni"
	entrance.Parent = parent

	for _, x in ipairs({ -11.5, 11.5 }) do
		makePart({
			Name = "GatePillar",
			Size = Vector3.new(1.7, 16.5, 1.7),
			Position = Vector3.new(x, 7.4, 116),
			Color = Color3.fromRGB(118, 82, 52),
			Material = Enum.Material.Wood,
			Parent = entrance,
		})
	end
	local gateBeam = makePart({
		Name = "GateBeam",
		Size = Vector3.new(25.5, 3.6, 1.6),
		Position = Vector3.new(0, 14.8, 116),
		Color = Color3.fromRGB(96, 66, 42),
		Material = Enum.Material.WoodPlanks,
		Parent = entrance,
	})
	addCarvedSign(gateBeam, "Desa Harmoni", "Lembah Subur di Balik Hutan")
end

-- === JALANAN LIKA-LIKU HUTAN & PEGUNUNGAN (SELATAN, TIMUR, BARAT, UTARA!) ===
local function buildWindingForestAndMountainRoads(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "JalanLikaLikuHutanDanPegunungan"
	folder.Parent = parent

	local dirtCol = Color3.fromRGB(154, 120, 82)
	local mountainRoadCol = Color3.fromRGB(138, 108, 76)

	-- 1. JALAN TANAH LIKA-LIKU UTAMA SELATAN: Gerbang Desa (Z = 112) -> Hutan -> Jembatan Sungai Selatan -> Gubuk Tua (Z = 640) -> TANIRO (Z = 926) -> Kabut Tepi Hutan (Z = 975)
	-- Berhenti tepat di tanjakan jembatan (Z = 357 & Z = 423) dan berakhir di Kabut Tepi Hutan (Z = 980)!
	local stepZ = 14
	for z = 112, 968, stepZ do
		local segStart = z
		local segEnd = math.min(982, z + stepZ)
		if segEnd > 357 and segStart < 423 then
			if segStart < 357 then
				segEnd = 357
			elseif segEnd > 423 then
				segStart = 423
			else
				continue
			end
		end
		local x1 = TerrainBuilder.GetSouthRoadX(segStart)
		local x2 = TerrainBuilder.GetSouthRoadX(segEnd)
		local inMountain = segStart >= 490
		layWindingRoadSegment(
			folder,
			Vector3.new(x1, 0, segStart),
			Vector3.new(x2, 0, segEnd),
			if inMountain then 16 else 17,
			if inMountain then mountainRoadCol else dirtCol,
			Enum.Material.Ground
		)

		-- Lentera kayu penunjuk jalan setiap 70 stud di tepi jalan berliku
		if (z % 70) < stepZ then
			local sideSign = if ((math.floor(z / 70)) % 2 == 0) then -1 else 1
			buildLantern(folder, Vector3.new(x1 + sideSign * 11.5, 0, z))
		end

		-- Pohon hutan belantara & cemara gunung rimbun berlapis mengapit kiri-kanan seluruh jalan lika-liku!
		if (z % 22) < stepZ and (z < 350 or z > 425) then
			local styleA = if (z % 44) < 22 then "Pine" else "Oak"
			local styleB = if (z % 44) < 22 then "Oak" else "Pine"
			local distL = 19 + ((z * 7) % 14)
			local distR = 19 + ((z * 11) % 14)
			buildRealisticTree(folder, Vector3.new(x1 - distL, 0, z), 1.45 + ((z % 5) * 0.11), styleA)
			buildRealisticTree(folder, Vector3.new(x1 + distR, 0, z + 5), 1.50 + ((z % 4) * 0.11), styleB)
			buildRealisticTree(folder, Vector3.new(x1 - distL - 22, 0, z + 8), 1.65 + ((z % 3) * 0.12), styleB)
			buildRealisticTree(folder, Vector3.new(x1 + distR + 22, 0, z - 6), 1.70 + ((z % 4) * 0.10), styleA)
			if (z % 56) < stepZ then
				buildFlowerPatch(folder, Vector3.new(x1 - 13, 0, z + 6))
				buildFlowerPatch(folder, Vector3.new(x1 + 13, 0, z - 5))
			end
		end
	end

	-- Jembatan Kayu-Batu Lengkung 3D Realistis Menyeberangi Sungai Selatan (Z = 362..418, anti pasir menembus!)
	buildRealisticArchedBridge(
		folder,
		"JembatanSungaiSelatan",
		Vector3.new(TerrainBuilder.GetSouthRoadX(362), 0, 362),
		Vector3.new(TerrainBuilder.GetSouthRoadX(418), 0, 418),
		16.5
	)

	-- Gerbang Batu Pegunungan Sebelum Masuk ke Desa Harmoni (di Z = 525, di utara Gubuk Tua!)
	local gateX = TerrainBuilder.GetSouthRoadX(525)
	local gateNextX = TerrainBuilder.GetSouthRoadX(511)
	local gateCF = CFrame.lookAt(Vector3.new(gateX, 0, 525), Vector3.new(gateNextX, 0, 511))
	for _, gx in ipairs({ -10.5, 10.5 }) do
		makePart({
			Name = "MountainPassPillar",
			Size = Vector3.new(3.6, 18, 3.6),
			CFrame = gateCF * CFrame.new(gx, 7.5, 0),
			Color = Color3.fromRGB(118, 124, 120),
			Material = Enum.Material.Cobblestone,
			Parent = folder,
		})
	end
	local passArch = makePart({
		Name = "MountainPassArch",
		Size = Vector3.new(25, 3.6, 3.8),
		CFrame = gateCF * CFrame.new(0, 16.5, 0),
		Color = Color3.fromRGB(104, 110, 106),
		Material = Enum.Material.Cobblestone,
		Parent = folder,
	})
	addCarvedSign(passArch, "Celah Pegunungan", "Menuju Sungai & Desa Harmoni")

	-- Kabut Tepi Hutan Natural (lapisan embun tipis luas menyapu tanah — dipadukan dengan kabut 3D Atmosphere di client!)
	local forestMistPos = TerrainBuilder.GetForestMistPos()
	addMistBank(folder, "KabutTepiHutan_1", forestMistPos + Vector3.new(0, 3, 14), Vector3.new(240, 7, 60), 9, 24, 0.90)
	addMistBank(folder, "KabutTepiHutan_2", forestMistPos + Vector3.new(0, 11, 34), Vector3.new(280, 18, 50), 8, 34, 0.90)

	-- Papan penunjuk jalan di sepanjang jalur panjang Hutan Belantara -> Gubuk Tua -> Desa Harmoni
	-- Menggunakan vektor tegak lurus jalan (perpendicular normal) + jarak 22 stud agar 0% papan berada di tengah jalan!
	local function placeSignOffSouthRoad(zAt: number, sideSign: number, title: string, subtitle: string)
		local cx = TerrainBuilder.GetSouthRoadX(zAt)
		local xPrev = TerrainBuilder.GetSouthRoadX(zAt - 12)
		local xNext = TerrainBuilder.GetSouthRoadX(zAt + 12)
		local tangent = Vector3.new(xNext - xPrev, 0, 24).Unit
		local perp = Vector3.new(tangent.Z, 0, -tangent.X) * sideSign
		local signPos = Vector3.new(cx, 0, zAt) + perp * 22.5
		local lookPos = Vector3.new(cx, 0, zAt) - tangent * 18
		buildRoadSign(folder, signPos, title, subtitle, Color3.fromRGB(88, 66, 46), lookPos)
	end

	placeSignOffSouthRoad(230, -1, "Desa Harmoni", "Lurus ke Utara — 110 Langkah")
	placeSignOffSouthRoad(470, 1, "Hutan Belantara Selatan", "Utara: Desa Harmoni  |  Selatan: Gubuk Tua")
	placeSignOffSouthRoad(662, -1, "Gubuk Tua Hutan", "Belok Timur — Bersihkan Gubuk Terbengkalai")
	placeSignOffSouthRoad(902, -1, "Jalur Hutan Belantara", "Ikuti Jalan Setapak ke Utara Menuju Gubuk Tua")

	-- 2. JALAN HUTAN LIKA-LIKU TIMUR (X = 140..764) — diperpanjang jauh ke Rimba Timur!
	for x = 140, 748, 16 do
		local xNext = math.min(764, x + 16)
		local z1 = TerrainBuilder.GetEastTrailZ(x)
		local z2 = TerrainBuilder.GetEastTrailZ(xNext)
		layWindingRoadSegment(folder, Vector3.new(x, 0, z1), Vector3.new(xNext, 0, z2), 13, dirtCol, Enum.Material.Sand)
		if (x % 64) < 16 then
			buildLantern(folder, Vector3.new(x, 0, z1 + 9.5))
		end
		if (x % 32) < 16 then
			buildRealisticTree(folder, Vector3.new(x, 0, z1 - 21 - (x % 14)), 1.55, "Oak")
			buildRealisticTree(folder, Vector3.new(x + 8, 0, z1 + 21 + (x % 16)), 1.65, "Pine")
		end
	end
	buildRoadSign(folder, Vector3.new(154, 0, 4), "Rimba Timur", "Jalan Setapak Hutan", Color3.fromRGB(88, 66, 46), Vector3.new(132, 0, -10))

	-- 3. JALAN HUTAN LIKA-LIKU BARAT (X = -173..-764) — diperpanjang jauh ke Rimba Barat!
	for x = -173, -748, -16 do
		local xNext = math.max(-764, x - 16)
		local z1 = TerrainBuilder.GetWestTrailZ(x)
		local z2 = TerrainBuilder.GetWestTrailZ(xNext)
		layWindingRoadSegment(folder, Vector3.new(x, 0, z1), Vector3.new(xNext, 0, z2), 13, dirtCol, Enum.Material.Sand)
		if (math.abs(x) % 64) < 16 then
			buildLantern(folder, Vector3.new(x, 0, z1 - 9.5))
		end
		if (math.abs(x) % 32) < 16 then
			buildRealisticTree(folder, Vector3.new(x, 0, z1 - 21 - (math.abs(x) % 14)), 1.6, "Pine")
			buildRealisticTree(folder, Vector3.new(x - 6, 0, z1 + 21 + (math.abs(x) % 16)), 1.55, "Oak")
		end
	end
	buildRoadSign(folder, Vector3.new(-178, 0, 4), "Seberang Kali Barat", "Jalan Setapak Hutan Barat", Color3.fromRGB(88, 66, 46), Vector3.new(-156, 0, -10))

	-- 4. JALAN HUTAN LIKA-LIKU UTARA (Z = -136..-724) — diperpanjang jauh ke Bukit & Hutan Utara!
	for z = -136, -708, -16 do
		local zNext = math.max(-724, z - 16)
		local x1 = TerrainBuilder.GetNorthTrailX(z)
		local x2 = TerrainBuilder.GetNorthTrailX(zNext)
		layWindingRoadSegment(folder, Vector3.new(x1, 0, z), Vector3.new(x2, 0, zNext), 12.5, dirtCol, Enum.Material.Sand)
		if (math.abs(z) % 64) < 16 then
			buildLantern(folder, Vector3.new(x1 + 9.5, 0, z))
		end
		if (math.abs(z) % 32) < 16 then
			buildRealisticTree(folder, Vector3.new(x1 - 22 - (math.abs(z) % 14), 0, z), 1.5, "Pine")
			buildRealisticTree(folder, Vector3.new(x1 + 22 + (math.abs(z) % 14), 0, z - 6), 1.6, "Oak")
		end
	end
end

-- === ZONA NASKAH PERTAMA: LAHAN PENELITIAN KAMPUS & JALAN PULANG HUJAN BERKABUT (JARAK PAPAN KE KABUT JAUH ~245 STUD!) ===
local function buildResearchPrologueZone(parent: Instance)
	local zone = Instance.new("Folder")
	zone.Name = "ZonaNaskahPertama_LahanPenelitian"
	zone.Parent = parent

	-- 1. Jalan Pulang: jalan tanah berlumpur (terrain) dengan bekas roda, pagar kayu, lentera, & genangan air hujan
	for _, rutX in ipairs({ -2.7, 2.7 }) do
		for rz = 1764, 2030, 19 do
			makePart({
				Name = "BekasRoda",
				Size = Vector3.new(1.0, 0.12, 13 + (rz % 5)),
				CFrame = CFrame.new(rutX + math.sin(rz * 0.11) * 0.5, TerrainBuilder.GetGroundY(rutX, rz) + 0.02, rz) * CFrame.Angles(0, math.sin(rz * 0.11) * 0.06, 0),
				Color = Color3.fromRGB(84, 66, 50),
				Material = Enum.Material.Mud,
				CanCollide = false,
				Parent = zone,
			})
		end
	end
	buildFenceSegment(zone, Vector3.new(-10, 0, 1758), Vector3.new(-10, 0, 2036))
	buildFenceSegment(zone, Vector3.new(10, 0, 1758), Vector3.new(10, 0, 2036))

	local puddleCoords = {
		{ Vector3.new(-2.6, 0.28, 1790), Vector3.new(4.4, 0.05, 6.5) },
		{ Vector3.new(2.8, 0.28, 1832), Vector3.new(3.8, 0.05, 5.4) },
		{ Vector3.new(-2.2, 0.28, 1876), Vector3.new(4.8, 0.05, 5.6) },
		{ Vector3.new(3.0, 0.28, 1922), Vector3.new(3.8, 0.05, 5.2) },
		{ Vector3.new(-1.8, 0.28, 1968), Vector3.new(5.0, 0.05, 4.8) },
		{ Vector3.new(2.4, 0.28, 2008), Vector3.new(4.0, 0.05, 4.6) },
	}
	for i, pd in ipairs(puddleCoords) do
		makePart({
			Name = "RainPuddle_" .. tostring(i),
			Size = pd[2],
			Position = Vector3.new(pd[1].X, TerrainBuilder.GetGroundY(pd[1].X, pd[1].Z) + 0.07, pd[1].Z),
			Color = Color3.fromRGB(118, 134, 140),
			Material = Enum.Material.Glass,
			Transparency = 0.3,
			CanCollide = false,
			Parent = zone,
		})
	end

	-- Lentera besi tempa sepanjang Jalan Pulang yang panjang
	for _, lz in ipairs({ 1815, 1880, 1945, 2005 }) do
		local sideX = if (lz % 130) == 0 then -12.2 else 12.2
		buildLantern(zone, Vector3.new(sideX, 0, lz))
	end

	-- Kabut lembah: tipis merayap di tanah dekat kebun, makin tebal & tinggi ke ujung jalan
	addMistBank(zone, "KabutLembah_1", Vector3.new(0, 2.5, 1950), Vector3.new(230, 5, 110), 5, 18, 0.945)
	addMistBank(zone, "KabutLembah_2", Vector3.new(0, 4, 1860), Vector3.new(260, 9, 100), 8, 24, 0.92)
	addMistBank(zone, "KabutLembah_3", Vector3.new(0, 8, 1788), Vector3.new(300, 18, 70), 11, 32, 0.89)

	-- Papan Petunjuk Kayu Kecil Natural di tepi Jalan Pulang (menggantikan papan raksasa!)
	do
		local signPos = Vector3.new(-12.2, 0, 2018)
		local sgy = TerrainBuilder.GetGroundY(signPos.X, signPos.Z)
		local smallSign = Instance.new("Model")
		smallSign.Name = "PapanKecilJalanPulang"
		smallSign.Parent = zone

		local signCF = CFrame.lookAt(Vector3.new(signPos.X, sgy, signPos.Z), Vector3.new(0, sgy, 2036))
		-- 1 tiang kayu ramping setinggi dada karakter
		makePart({
			Name = "SmallSignPost",
			Size = Vector3.new(0.34, 4.4, 0.34),
			CFrame = signCF * CFrame.new(0, 2.0, 0),
			Color = Color3.fromRGB(108, 76, 46),
			Material = Enum.Material.Wood,
			Parent = smallSign,
		})
		-- Tutup kayu kecil di ujung tiang
		makePart({
			Name = "SmallSignCap",
			Size = Vector3.new(0.46, 0.16, 0.46),
			CFrame = signCF * CFrame.new(0, 4.25, 0),
			Color = Color3.fromRGB(92, 64, 38),
			Material = Enum.Material.Wood,
			Parent = smallSign,
		})
		-- Bilah papan kayu kecil proporsional (3.4 x 1.05 stud)
		local board = makePart({
			Name = "SmallSignBoard",
			Size = Vector3.new(3.4, 1.05, 0.20),
			CFrame = signCF * CFrame.new(0.45, 3.35, -0.18),
			Color = Color3.fromRGB(134, 96, 58),
			Material = Enum.Material.WoodPlanks,
			Parent = smallSign,
		})
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face
			sg.CanvasSize = Vector2.new(340, 105)
			sg.LightInfluence = 0.45
			sg.Parent = board

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.BuilderSansBold
			lbl.TextSize = 42
			lbl.TextColor3 = Color3.fromRGB(252, 242, 216)
			lbl.TextStrokeColor3 = Color3.fromRGB(54, 36, 20)
			lbl.TextStrokeTransparency = 0.25
			lbl.Text = "Jalan Pulang →"
			lbl.Parent = sg
		end
	end

	-- 2. Halaman & Pagar Lahan Penelitian Kampus (X = -122..134, Z = 2040..2288)
	buildFenceSegment(zone, Vector3.new(-122, 0, 2040), Vector3.new(-11, 0, 2040))
	buildFenceSegment(zone, Vector3.new(11, 0, 2040), Vector3.new(134, 0, 2040))
	buildFenceSegment(zone, Vector3.new(-122, 0, 2288), Vector3.new(134, 0, 2288))
	buildFenceSegment(zone, Vector3.new(-122, 0, 2040), Vector3.new(-122, 0, 2288))
	buildFenceSegment(zone, Vector3.new(134, 0, 2040), Vector3.new(134, 0, 2288))

	local gateGY = TerrainBuilder.GetGroundY(0, 2040)
	for _, gx in ipairs({ -11, 11 }) do
		makePart({
			Name = "ResearchGatePost",
			Size = Vector3.new(1.3, 15.6, 1.3),
			Position = Vector3.new(gx, gateGY + 7.2, 2040),
			Color = Color3.fromRGB(118, 86, 56),
			Material = Enum.Material.Wood,
			Parent = zone,
		})
	end
	local rBeam = makePart({
		Name = "ResearchGateBeam",
		Size = Vector3.new(24.5, 3.6, 1.15),
		Position = Vector3.new(0, gateGY + 14.2, 2040),
		Color = Color3.fromRGB(78, 92, 72),
		Material = Enum.Material.WoodPlanks,
		Parent = zone,
	})
	makePart({
		Name = "ResearchGateCap",
		Size = Vector3.new(25.4, 0.45, 1.85),
		Position = Vector3.new(0, gateGY + 16.2, 2040),
		Color = Color3.fromRGB(64, 76, 58),
		Material = Enum.Material.Wood,
		Parent = zone,
	})
	addCarvedSign(rBeam, "Kebun Riset Fakultas", "Lahan Uji Pertanian Lapangan")

	-- Rumah kaca riset (48 x 40 stud): rangka baja, bedengan tomat berteralis, meja semai, & tandon nutrisi
	do
		local at = Vector3.new(50, TerrainBuilder.GetGroundY(50, 2136), 2136)
		local cf = CFrame.lookAt(at, at + Vector3.new(-10, 0, 0))
		local house = buildShell(zone, "RumahKaca", cf)
		house.Name = "GreenhousePenelitian"
		local spare = placeDetailModel(house, "RumahKacaRinci", "CadanganRumahKaca", cf)
		local steel = Color3.fromRGB(226, 230, 230)
		local boxes: any = { { 0, 18.3, 0, 49, 0.5, 0.6, steel :: any }, { 0, 11.7, -19.7, 48, 0.4, 0.5, steel :: any }, { 0, 11.7, 19.7, 48, 0.4, 0.5, steel :: any } }
		for k = -4, 4 do
			for _, side in ipairs({ -1, 1 }) do
				if not (k == 0 and side == -1) then
					table.insert(boxes, { k * 5.9, 6.2, side * 19.7, 0.4, 11, 0.4, steel :: any })
				end
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			table.insert(boxes, { side * 21.4, 3.5, 3.9, 3.2, 0.3, 25, Color3.fromRGB(142, 104, 68) :: any })
			table.insert(boxes, { side * 13, 3.5, -17.7, 9, 0.3, 2.6, Color3.fromRGB(142, 104, 68) :: any })
		end
		fillSpare(spare, cf, boxes)

		-- Bedengan: dua lajur tomat di tengah, lalu cabai, lalu stroberi & kubis
		for _, side in ipairs({ -1, 1 }) do
			for col, kind in ipairs({ "BarisTomat", "BarisCabai", if side == 1 then "BarisStroberi" else "BarisKubis" }) do
				for k = 0, 1 do
					placeCropStrip(house, kind, cf * CFrame.new(side * 5.2 * col, 1.3, -2.1 + k * 12) * CFrame.Angles(0, math.rad(if (col + k) % 2 == 0 then 90 else -90), 0))
				end
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			local lamp = makePart({ Name = "CahayaRumahKaca", Size = Vector3.new(1, 1, 1), CFrame = cf * CFrame.new(side * 12, 9.6, 3), Transparency = 1, CanCollide = false, Parent = house })
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 242, 210)
			light.Brightness = 0.9
			light.Range = 26
			light.Shadows = false
			light.Parent = lamp
		end
		local sign = makePart({ Name = "PapanRumahKaca", Size = Vector3.new(9.4, 1.9, 0.3), CFrame = cf * CFrame.new(0, 11.1, -20.5), Color = Color3.fromRGB(58, 92, 66), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = house })
		addCarvedSign(sign, "Rumah Kaca Riset", "Masuk untuk Mengamati Tanaman")
	end

	-- Papan keterangan petak uji (kecil, setinggi pinggang)
	local function plotSign(pos: Vector3, look: Vector3, title: string, subtitle: string, noteId: string?)
		local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
		local cf = CFrame.lookAt(Vector3.new(pos.X, gy, pos.Z), Vector3.new(look.X, gy, look.Z))
		for _, px in ipairs({ -1.3, 1.3 }) do
			makePart({ Name = "TiangPapanPetak", Size = Vector3.new(0.16, 3.2, 0.16), CFrame = cf * CFrame.new(px, 1.5, 0.1), Color = Color3.fromRGB(126, 130, 132), Material = Enum.Material.Metal, Parent = zone })
		end
		local board = makePart({ Name = "PapanPetakUji", Size = Vector3.new(3.6, 1.5, 0.14), CFrame = cf * CFrame.new(0, 2.6, 0), Color = Color3.fromRGB(58, 92, 66), Material = Enum.Material.WoodPlanks, Parent = zone })
		addCarvedSign(board, title, subtitle)
		if noteId then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ObjectText = title
			prompt.ActionText = "Amati Petak"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 11
			prompt.RequiresLineOfSight = false
			prompt.Parent = board
			table.insert(interactivePrompts.PlotSigns, { Prompt = prompt, Id = noteId })
		end
	end

	-- Satu blok ladang: guludan tanah memanjang, selang irigasi tetes, dan baris tanaman sungguhan
	local function buildFieldBlock(x0: number, strips: number, z0: number, rows: number, gap: number, kind: string, title: string, subtitle: string, signX: number)
		local length = strips * 12
		for row = 0, rows - 1 do
			local z = z0 + row * gap
			local gy = TerrainBuilder.GetGroundY(x0 + length / 2, z)
			if kind ~= "BarisPadi" then
				makePart({
					Name = "Guludan",
					Size = Vector3.new(length, 1.0, 2.3),
					Position = Vector3.new(x0 + length / 2, gy - 0.12, z),
					Color = if kind == "BarisStroberi" then Color3.fromRGB(46, 48, 52) else Color3.fromRGB(92, 66, 44),
					Material = if kind == "BarisStroberi" then Enum.Material.Fabric else Enum.Material.Ground,
					Parent = zone,
				})
				makePart({
					Name = "SelangIrigasiTetes",
					Size = Vector3.new(length + 1.5, 0.14, 0.14),
					Position = Vector3.new(x0 + length / 2, gy + 0.62, z + 0.62),
					Color = Color3.fromRGB(28, 30, 32),
					Shape = Enum.PartType.Cylinder,
					CanCollide = false,
					Parent = zone,
				})
			end
			for i = 0, strips - 1 do
				local turn = if (i * 7 + row * 3) % 2 == 0 then 0 else math.pi
				placeCropStrip(zone, kind, CFrame.new(x0 + 6 + i * 12, gy, z) * CFrame.Angles(0, turn, 0))
			end
		end
		local signZ = z0 - 3.4
		plotSign(Vector3.new(signX, 0, signZ), Vector3.new(signX, 0, signZ - 10), title, subtitle, string.sub(title, -2))
	end
	buildFieldBlock(-110, 7, 2054, 5, 5.6, "BarisJagung", "Petak Uji A1", "Jagung Manis", -30)
	buildFieldBlock(-110, 7, 2091, 5, 5.4, "BarisKubis", "Petak Uji A2", "Kubis Organik", -30)
	buildFieldBlock(26, 8, 2054, 5, 5.4, "BarisCabai", "Petak Uji B1", "Kontrol Hama", 30)
	buildFieldBlock(26, 8, 2172, 5, 5.4, "BarisStroberi", "Petak Uji B2", "Mulsa Plastik", 30)

	-- Sawah uji: pematang tanah mengelilingi air dangkal
	do
		local gy = TerrainBuilder.GetGroundY(-68, 2190)
		local cx, cz, hx, hz = -68, 2188, 46, 19
		makePart({ Name = "LumpurSawah", Size = Vector3.new(hx * 2, 0.5, hz * 2), Position = Vector3.new(cx, gy - 0.12, cz), Color = Color3.fromRGB(86, 70, 52), Material = Enum.Material.Mud, Parent = zone })
		makePart({ Name = "AirSawah", Size = Vector3.new(hx * 2, 0.1, hz * 2), Position = Vector3.new(cx, gy + 0.42, cz), Color = Color3.fromRGB(116, 142, 138), Material = Enum.Material.Glass, Transparency = 0.42, CanCollide = false, Parent = zone })
		for _, side in ipairs({ -1, 1 }) do
			makePart({ Name = "Pematang", Size = Vector3.new(hx * 2 + 5, 1.7, 2.4), Position = Vector3.new(cx, gy + 0.05, cz + side * (hz + 1.1)), Color = Color3.fromRGB(104, 82, 56), Material = Enum.Material.Ground, Parent = zone })
			makePart({ Name = "Pematang", Size = Vector3.new(2.4, 1.7, hz * 2 + 4), Position = Vector3.new(cx + side * (hx + 1.1), gy + 0.05, cz), Color = Color3.fromRGB(104, 82, 56), Material = Enum.Material.Ground, Parent = zone })
		end
		for row = 0, 5 do
			for i = 0, 6 do
				placeCropStrip(zone, "BarisPadi", CFrame.new(-104 + i * 12, gy - 0.2, 2174 + row * 5.6))
			end
		end
		plotSign(Vector3.new(-26, 0, 2165), Vector3.new(-26, 0, 2150), "Petak Uji C1", "Padi Sawah", "C1")
	end

	-- Laboratorium lapangan, stasiun cuaca, menara air, & kotak kompos
	do
		local at = Vector3.new(-72, TerrainBuilder.GetGroundY(-72, 2141), 2141)
		local cf = CFrame.lookAt(at, at + Vector3.new(10, 0, 0))
		local lab = buildShell(zone, "Laboratorium", cf)
		lab.Name = "LaboratoriumLapangan"
		local spare = placeDetailModel(lab, "LabRinci", "CadanganLaboratorium", cf)
		local pale, dark = Color3.fromRGB(230, 230, 222), Color3.fromRGB(58, 64, 68)
		fillSpare(spare, cf, {
			{ 0, 2.4, 8.9, 27, 3.2, 2.6, pale :: any },
			{ 0, 4.1, 8.9, 27, 0.24, 2.8, dark :: any },
			{ 0, 2.4, 1.2, 12.8, 3.2, 3.3, pale :: any },
			{ 0, 4.1, 1.2, 13, 0.24, 3.6, dark :: any },
			{ -13.9, 4.8, -6.8, 2.7, 8, 4.3, pale :: any },
			{ 14, 4.4, -7.2, 2.7, 7.2, 2.9, pale :: any },
			{ 14, 4.1, 0, 2.8, 0.24, 8, dark :: any },
		})
		for _, lamp in ipairs(lab:GetChildren()) do
			if lamp.Name == "LampuLab" then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 248, 232)
				light.Brightness = 1.1
				light.Range = 20
				light.Shadows = false
				light.Parent = lamp
			end
		end
		local sign = makePart({ Name = "PapanLaboratorium", Size = Vector3.new(11, 1.7, 0.3), CFrame = cf * CFrame.new(0, 11.3, -16.9), Color = Color3.fromRGB(58, 92, 66), Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = lab })
		addCarvedSign(sign, "Laboratorium Lapangan", "Uji Tanah & Penyakit Tanaman")
	end
	do
		local steel = Color3.fromRGB(186, 192, 196)
		local wp = Vector3.new(84, TerrainBuilder.GetGroundY(84, 2106), 2106)
		makePart({ Name = "TiangCuaca", Size = Vector3.new(11, 0.3, 0.3), CFrame = CFrame.new(wp + Vector3.new(0, 5.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = steel, Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = zone })
		makePart({ Name = "LenganCuaca", Size = Vector3.new(4.4, 0.16, 0.16), Position = wp + Vector3.new(0, 9.6, 0), Color = steel, Material = Enum.Material.Metal, CanCollide = false, Parent = zone })
		for k = 0, 2 do
			local a = math.rad(k * 120)
			makePart({ Name = "MangkukAnemometer", Size = Vector3.new(0.5, 0.5, 0.5), Position = wp + Vector3.new(-2.1 + math.cos(a) * 0.7, 10.2, math.sin(a) * 0.7), Color = Color3.fromRGB(44, 48, 52), Shape = Enum.PartType.Ball, CanCollide = false, Parent = zone })
		end
		makePart({ Name = "BalingArahAngin", Size = Vector3.new(1.7, 0.6, 0.08), Position = wp + Vector3.new(2.1, 10.1, 0), Color = Color3.fromRGB(206, 72, 56), CanCollide = false, Parent = zone })
		makePart({ Name = "PanelSurya", Size = Vector3.new(2.4, 0.12, 1.6), CFrame = CFrame.new(wp + Vector3.new(0, 6.6, -0.9)) * CFrame.Angles(math.rad(-34), 0, 0), Color = Color3.fromRGB(28, 40, 74), Material = Enum.Material.Glass, CanCollide = false, Parent = zone })
		for k = 0, 4 do
			makePart({ Name = "SangkarSensor", Size = Vector3.new(1.5, 0.14, 1.5), CFrame = CFrame.new(wp + Vector3.new(0, 4 + k * 0.32, 0)), Color = Color3.fromRGB(240, 242, 240), CanCollide = false, Parent = zone })
		end
		local panel = makePart({ Name = "KotakDataCuaca", Size = Vector3.new(1.5, 1.2, 0.6), Position = wp + Vector3.new(0, 2.6, -0.3), Color = Color3.fromRGB(226, 230, 228), Material = Enum.Material.Metal, Parent = zone })
		addBillboard(panel, "Stasiun Cuaca Mini", "Suhu, angin, & curah hujan", 9.4, nil, 80)
		local weatherPrompt = Instance.new("ProximityPrompt")
		weatherPrompt.ObjectText = "Stasiun Cuaca"
		weatherPrompt.ActionText = "Baca Data Cuaca"
		weatherPrompt.HoldDuration = 0
		weatherPrompt.MaxActivationDistance = 11
		weatherPrompt.RequiresLineOfSight = false
		weatherPrompt.Parent = panel
		interactivePrompts.WeatherStation = weatherPrompt

		local tp = Vector3.new(112, TerrainBuilder.GetGroundY(112, 2104), 2104)
		for _, sx in ipairs({ -2.6, 2.6 }) do
			for _, sz in ipairs({ -2.6, 2.6 }) do
				makePart({ Name = "KakiMenaraAir", Size = Vector3.new(0.5, 13, 0.5), Position = tp + Vector3.new(sx, 6.2, sz), Color = Color3.fromRGB(104, 76, 52), Material = Enum.Material.Wood, Parent = zone })
			end
		end
		makePart({ Name = "LantaiMenaraAir", Size = Vector3.new(7.2, 0.5, 7.2), Position = tp + Vector3.new(0, 12.8, 0), Color = Color3.fromRGB(122, 90, 60), Material = Enum.Material.WoodPlanks, Parent = zone })
		makePart({ Name = "TangkiAir", Size = Vector3.new(6, 6, 6), CFrame = CFrame.new(tp + Vector3.new(0, 16, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 118, 158), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = zone })
		makePart({ Name = "TutupTangki", Size = Vector3.new(0.5, 6.4, 6.4), CFrame = CFrame.new(tp + Vector3.new(0, 19.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(58, 98, 134), Material = Enum.Material.Metal, Shape = Enum.PartType.Cylinder, Parent = zone })
		makePart({ Name = "PipaAir", Size = Vector3.new(13, 0.35, 0.35), CFrame = CFrame.new(tp + Vector3.new(0, 6.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(216, 220, 220), Shape = Enum.PartType.Cylinder, Parent = zone })

		for k = 0, 2 do
			local bp = Vector3.new(90 + k * 6.4, TerrainBuilder.GetGroundY(90 + k * 6.4, 2150), 2150)
			for _, w in ipairs({ { Vector3.new(-2.8, 1.1, 0), Vector3.new(0.3, 2.4, 5) }, { Vector3.new(2.8, 1.1, 0), Vector3.new(0.3, 2.4, 5) }, { Vector3.new(0, 1.1, 2.5), Vector3.new(5.9, 2.4, 0.3) } }) do
				makePart({ Name = "BakKompos", Size = w[2], Position = bp + w[1], Color = Color3.fromRGB(124, 92, 60), Material = Enum.Material.WoodPlanks, Parent = zone })
			end
			makeOrganicMesh(zone, "TumpukanKompos", Vector3.new(5.2, 2.2 + k * 0.5, 4.6), CFrame.new(bp + Vector3.new(0, 0.5, 0.1)), Color3.fromRGB(74 + k * 10, 54 + k * 8, 36), Enum.Material.Ground)
		end
	end

	-- Kebun buah di bagian belakang: lima jenis pohon buah lokal, tidak ada dua yang sama persis
	local orchard = { "PohonMangga", "PohonPisang", "PohonJambu", "PohonKelapa", "PohonPepaya" }
	for row = 0, 1 do
		for col = 0, 9 do
			local tx = -104 + col * 24.5
			if math.abs(tx - 0) > 10 then
				local kind = orchard[(col * 2 + row * 3) % #orchard + 1]
				buildRealisticTree(zone, Vector3.new(tx + math.sin(col * 2.1 + row) * 2.5, 0, 2234 + row * 28 + math.cos(col * 1.7) * 2), 1.02, kind)
			end
		end
	end
	plotSign(Vector3.new(-14, 0, 2222), Vector3.new(-14, 0, 2200), "Kebun Koleksi", "Pohon Buah Lokal")

	local deskGY = TerrainBuilder.GetGroundY(0, 2134)
	local deskPos = Vector3.new(0, deskGY, 2134)
	makePart({
		Name = "ResearchShelterFloor",
		Size = Vector3.new(14, 1.2, 12),
		Position = deskPos + Vector3.new(0, 0.35, 0),
		Color = Color3.fromRGB(154, 118, 82),
		Material = Enum.Material.WoodPlanks,
		Parent = zone,
	})
	for _, px in ipairs({ -6.2, 6.2 }) do
		for _, pz in ipairs({ -5.2, 5.2 }) do
			makePart({
				Name = "ShelterPost",
				Size = Vector3.new(0.55, 7.6, 0.55),
				Position = deskPos + Vector3.new(px, 4.45, pz),
				Color = Color3.fromRGB(112, 78, 52),
				Material = Enum.Material.Wood,
				Parent = zone,
			})
		end
	end
	makePart({
		Name = "ShelterRoof",
		Size = Vector3.new(16, 0.8, 14),
		Position = deskPos + Vector3.new(0, 8.45, 0),
		Color = Color3.fromRGB(74, 108, 84),
		Material = Enum.Material.WoodPlanks,
		Parent = zone,
	})
	local deskTop = makePart({
		Name = "ResearchDesk", -- tabrakan & prompt saja; bentuk mejanya dari model MejaRiset
		Size = Vector3.new(6.6, 2.62, 3.1),
		Position = deskPos + Vector3.new(0, 0.95 + 1.31, 0),
		Transparency = 1,
		Parent = zone,
	})
	local wood = Color3.fromRGB(150, 108, 68)
	local deskCF = CFrame.new(deskPos + Vector3.new(0, 0.95, 0))
	fillSpare(placeDetailModel(zone, "MejaRiset", "CadanganMejaRiset", deskCF), deskCF, {
		{ 0, 2.5, 0, 6.6, 0.22, 3.1, wood :: any },
		{ -2.9, 1.2, 0, 0.3, 2.4, 2.8, wood :: any },
		{ 2.9, 1.2, 0, 0.3, 2.4, 2.8, wood :: any },
		{ -0.6, 2.66, -0.3, 1, 0.08, 1.3, Color3.fromRGB(246, 243, 232) :: any },
	})

	addBillboard(deskTop, "Meja Catatan Lapangan", "Pos Pengamatan Kebun Riset", 4.6, nil, 110)

	local deskPrompt = Instance.new("ProximityPrompt")
	deskPrompt.ActionText = "Selesaikan Catatan Penelitian"
	deskPrompt.ObjectText = "Meja Catatan"
	deskPrompt.HoldDuration = 0.25
	deskPrompt.MaxActivationDistance = 12
	deskPrompt.RequiresLineOfSight = false
	deskPrompt.Parent = deskTop
	interactivePrompts.ResearchDesk = deskPrompt

	-- 2 Stasiun Pengamatan Lapangan Interaktif di Kebun Riset (menghidupkan naskah awal mahasiswa pertanian!)
	local soilProbePos = Vector3.new(-16, TerrainBuilder.GetGroundY(-16, 2094), 2094)
	local soilCF = CFrame.lookAt(soilProbePos, Vector3.new(0, soilProbePos.Y, 2106))
	local soilStation = makePart({
		Name = "StasiunUjiTanah", -- tabrakan & prompt saja; bentuk alatnya dari model AlatPH
		Size = Vector3.new(4, 2.5, 2.3),
		CFrame = soilCF * CFrame.new(0, 1.25, 0),
		Transparency = 1,
		Parent = zone,
	})
	fillSpare(placeDetailModel(zone, "AlatPH", "CadanganAlatPH", soilCF), soilCF, {
		{ 0, 1.25, 0, 4, 2.5, 2.3, Color3.fromRGB(150, 108, 68) :: any },
		{ 0.9, 2.8, 0, 1.5, 0.6, 1.1, Color3.fromRGB(228, 231, 230) :: any },
	})
	addBillboard(soilStation, "Alat Uji pH Tanah", "Sampel Humus Kebun Riset", 3.6, nil, 85)
	local soilPrompt = Instance.new("ProximityPrompt")
	soilPrompt.ActionText = "Periksa pH & Kelembapan Tanah"
	soilPrompt.ObjectText = "Sampel Tanah Uji"
	soilPrompt.HoldDuration = 0.25
	soilPrompt.MaxActivationDistance = 11
	soilPrompt.RequiresLineOfSight = false
	soilPrompt.Parent = soilStation
	table.insert(interactivePrompts.ResearchSamples, {
		Prompt = soilPrompt,
		Id = "TanahUji",
		Title = "Temuan Uji Tanah (pH 6,3)",
		Note = "Tanah lempung berhumus memiliki pH 6,3 (ideal untuk tomat, cabai, jagung, dan kubis). Pupuk kompos organik menjaga kesuburan mikroba tanah!",
	})

	local specimenPos = Vector3.new(16, TerrainBuilder.GetGroundY(16, 2094), 2094)
	local specimenCF = CFrame.lookAt(specimenPos, Vector3.new(0, specimenPos.Y, 2106))
	local specimenBox = makePart({
		Name = "KotakSpesimenTanaman", -- tabrakan & prompt saja; bentuknya dari model SpesimenDaun
		Size = Vector3.new(4.6, 2.5, 2.5),
		CFrame = specimenCF * CFrame.new(0, 1.25, 0),
		Transparency = 1,
		Parent = zone,
	})
	fillSpare(placeDetailModel(zone, "SpesimenDaun", "CadanganSpesimen", specimenCF), specimenCF, {
		{ 0, 1.25, 0, 4.6, 2.4, 2.5, Color3.fromRGB(150, 108, 68) :: any },
		{ -0.4, 2.52, 0, 3, 0.1, 1.7, Color3.fromRGB(246, 243, 232) :: any },
		{ -0.4, 2.6, 0, 2.2, 0.06, 0.8, Color3.fromRGB(120, 140, 70) :: any },
	})
	addBillboard(specimenBox, "Spesimen Daun Layu", "Pengamatan Penyakit Tanaman", 3.6, nil, 85)
	local specPrompt = Instance.new("ProximityPrompt")
	specPrompt.ActionText = "Amati Gejala Penyakit Daun"
	specPrompt.ObjectText = "Spesimen Uji Layu"
	specPrompt.HoldDuration = 0.25
	specPrompt.MaxActivationDistance = 11
	specPrompt.RequiresLineOfSight = false
	specPrompt.Parent = specimenBox
	table.insert(interactivePrompts.ResearchSamples, {
		Prompt = specPrompt,
		Id = "TanamanLayu",
		Title = "Catatan Patologi Tanaman",
		Note = "Bercak cokelat saat hujan menandakan Jamur Daun (atasi dengan Fungisida), sedangkan layu mendadak pada batang adalah Layu Bakteri (Bakterisida)!",
	})

	-- Petak Percobaan: dua petak tomat yang bisa dimainkan (diatur ResearchTrialService)
	do
		for kind, height in pairs({ TomatMuda = 1, TomatRemaja = 2.5, TomatBuah = 4 }) do
			local spare = Instance.new("Model")
			spare.Name = kind
			makePart({ Name = "Batang", Size = Vector3.new(0.14, height, 0.14), Position = Vector3.new(0, height / 2, 0), Color = Color3.fromRGB(104, 138, 66), Material = Enum.Material.Grass, CanCollide = false, Parent = spare })
			addSpareBall(spare, Vector3.new(0.5, 0.7, 0.5) * height, Vector3.new(0, height * 0.65, 0), Color3.fromRGB(78, 138, 62))
			if kind == "TomatBuah" then
				addSpareBall(spare, Vector3.new(0.45, 0.4, 0.45), Vector3.new(0.7, 1.6, -0.5), Color3.fromRGB(214, 60, 44))
			end
			spare.WorldPivot = CFrame.identity
			spare.Parent = getSpareFolder()
		end
		local function trialPrompt(parentPart: BasePart, objectText: string, actionText: string, distance: number): ProximityPrompt
			local p = Instance.new("ProximityPrompt")
			p.ObjectText = objectText
			p.ActionText = actionText
			p.HoldDuration = 0
			p.MaxActivationDistance = distance
			p.RequiresLineOfSight = false
			p.Parent = parentPart
			return p
		end
		local function trialBed(x: number, letter: string)
			local gy = TerrainBuilder.GetGroundY(x, 2099)
			local center = Vector3.new(x, gy, 2099)
			local soil: BasePart = makePart({ Name = "TanahPercobaan" .. letter, Size = Vector3.new(10, 1.1, 6), Position = center + Vector3.new(0, 0.3, 0), Color = Color3.fromRGB(112, 82, 54), Material = Enum.Material.Ground, Parent = zone })
			for _, side in ipairs({ -1, 1 }) do
				makePart({ Name = "PapanBedeng", Size = Vector3.new(10.8, 1.3, 0.4), Position = center + Vector3.new(0, 0.3, side * 3.2), Color = Color3.fromRGB(142, 106, 70), Material = Enum.Material.WoodPlanks, Parent = zone })
				makePart({ Name = "PapanBedeng", Size = Vector3.new(0.4, 1.3, 6), Position = center + Vector3.new(side * 5.2, 0.3, 0), Color = Color3.fromRGB(142, 106, 70), Material = Enum.Material.WoodPlanks, Parent = zone })
			end
			-- Mistar tinggi tanaman, berselang-seling supaya mudah dibaca
			for k = 0, 7 do
				makePart({ Name = "Mistar", Size = Vector3.new(0.34, 0.6, 0.12), Position = center + Vector3.new(-4.6, 1.15 + k * 0.6, 2.5), Color = if k % 2 == 0 then Color3.fromRGB(244, 240, 226) else Color3.fromRGB(196, 74, 58), CanCollide = false, Parent = zone })
			end
			return { Soil = soil, Prompt = trialPrompt(soil, "Petak " .. letter, "Mulai dari papan percobaan", 9) }
		end
		local boardGY = TerrainBuilder.GetGroundY(33, 2099)
		local boardCF = CFrame.lookAt(Vector3.new(33, boardGY, 2099), Vector3.new(10, boardGY, 2103))
		for _, px in ipairs({ -2.6, 2.6 }) do
			makePart({ Name = "TiangPapanPercobaan", Size = Vector3.new(0.4, 5.4, 0.4), CFrame = boardCF * CFrame.new(px, 2.5, 0.15), Color = Color3.fromRGB(108, 76, 46), Material = Enum.Material.Wood, Parent = zone })
		end
		local board = makePart({ Name = "PapanPercobaan", Size = Vector3.new(5.8, 2.7, 0.3), CFrame = boardCF * CFrame.new(0, 3.7, 0), Color = Color3.fromRGB(58, 92, 66), Material = Enum.Material.WoodPlanks, Parent = zone })
		addCarvedSign(board, "Petak Percobaan", "Bandingkan & catat hasilnya")
		interactivePrompts.TrialStation = {
			Board = trialPrompt(board, "Petak Percobaan", "Buka Papan Percobaan", 12),
			BedA = trialBed(44, "A"),
			BedB = trialBed(59, "B"),
		}
	end

	local hendraGY = TerrainBuilder.GetGroundY(9.5, 2130)
	addDialogNPC(
		zone,
		Vector3.new(9.5, hendraGY + 0.1, 2130),
		Vector3.new(0, hendraGY + 0.1, 2120),
		Color3.fromRGB(232, 236, 242),
		Color3.fromRGB(52, 58, 68),
		nil,
		"Dr. Hendra",
		"Dosen Pembimbing",
		{
			"Bagus sekali hasil pengamatan petak jagung, kubis, dan kelembapan tanah sore ini. Catatanmu rapi sekali.",
			"Langit mulai gelap dan kabut hujan turun cepat jauh di ujung jalan keluar arah utara. Bereskan catatanmu di meja, lalu pulanglah hati-hati ya.",
		}
	)

	addDialogNPC(
		zone,
		Vector3.new(-19, TerrainBuilder.GetGroundY(-19, 2116) + 0.1, 2116),
		Vector3.new(-40, 0, 2104),
		Color3.fromRGB(112, 158, 128),
		Color3.fromRGB(58, 62, 78),
		nil,
		"Rani",
		"Mahasiswi Agronomi",
		{
			"Lihat selang hitam di atas guludan itu? Namanya irigasi tetes. Air menetes pelan tepat di akar, jadi jauh lebih hemat daripada menyiram seluruh lahan.",
			"Guludan dibuat supaya akar tidak terendam saat hujan. Di sela-selanya air bisa mengalir keluar.",
			"Mau coba meneliti sendiri? Buka papan Petak Percobaan di depan rumah kaca. Bandingkan dua petak tomat, ukur tiap minggu, lalu ambil kesimpulan.",
		}
	)
	addDialogNPC(
		zone,
		Vector3.new(20, TerrainBuilder.GetGroundY(20, 2166) + 0.1, 2166),
		Vector3.new(40, 0, 2180),
		Color3.fromRGB(196, 148, 92),
		Color3.fromRGB(70, 62, 54),
		Color3.fromRGB(206, 180, 122),
		"Bima",
		"Asisten Kebun",
		{
			"Lembaran gelap di petak stroberi itu mulsa plastik. Gunanya menahan gulma dan menjaga tanah tetap lembap.",
			"Sawah uji di seberang sana kami airi dangkal saja, supaya akar padi tetap dapat udara.",
			"Kalau pakai Petak Percobaan, ingat: ubah SATU hal saja di antara kedua petak. Itu sebabnya perbandingannya bisa dipercaya.",
		}
	)

	-- Pepohonan 3D realistis berjajar mengapit sepanjang Jalan Pulang 265 stud & sekeliling Kebun Riset!
	local researchTrees = {
		{ Vector3.new(-28, 0, 1776), 1.6, "Oak" },
		{ Vector3.new(28, 0, 1782), 1.65, "Pine" },
		{ Vector3.new(-32, 0, 1824), 1.55, "Pine" },
		{ Vector3.new(30, 0, 1834), 1.55, "Oak" },
		{ Vector3.new(-28, 0, 1876), 1.6, "Oak" },
		{ Vector3.new(32, 0, 1886), 1.5, "Pine" },
		{ Vector3.new(-30, 0, 1932), 1.55, "Pine" },
		{ Vector3.new(28, 0, 1942), 1.6, "Oak" },
		{ Vector3.new(-30, 0, 1988), 1.5, "Oak" },
		{ Vector3.new(30, 0, 1996), 1.55, "Pine" },
	}
	for _, rt in ipairs(researchTrees) do
		buildRealisticTree(zone, rt[1], rt[2], rt[3])
	end
	-- Hutan mengelilingi kebun riset: jenis pohonnya campuran, dua lapis tak beraturan di luar pagar
	local forest = { "Oak", "PohonTrembesi", "Pine", "PohonRandu", "Oak", "PohonKelapa", "Pine", "PohonPisang", "Oak" }
	for i = 0, 43 do
		local u = i / 44 * 4
		local side, t = math.floor(u), (u % 1) * 2 - 1
		local out = 20 + (i * 37 % 23)
		local px, pz
		if side == 0 then
			px, pz = 6 + t * 150, 2288 + out
		elseif side == 1 then
			px, pz = -122 - out, 2160 + t * 140
		elseif side == 2 then
			px, pz = 134 + out, 2160 + t * 140
		else
			px, pz = (if t < 0 then -1 else 1) * (40 + math.abs(t) * 110), 2022 - out * 0.9
		end
		buildRealisticTree(zone, Vector3.new(px + math.sin(i * 2.3) * 6, 0, pz + math.cos(i * 1.7) * 5), 1.4 + (i % 5) * 0.12, forest[(i * 5) % #forest + 1])
	end
end

-- === GUBUK PETANI TUA KOTOR & TERBENGKALAI -> BISA DIMASUKI & DIBERSIHKAN (5 TITIK KOTORAN LUAR-DALAM!) ===
local hutGrimeFolderRef: Folder? = nil
local hutRestorableVisuals: { { Part: BasePart, CleanColor: Color3, CleanTransparency: number? } } = {}
local hutRestorableLights: { { Light: PointLight, CleanBrightness: number } } = {}

local hutSpawnCFrame: CFrame? = nil
local function buildWalkableForestHut(parent: Instance, pos: Vector3, lookAtPos: Vector3)
	local gy = TerrainBuilder.GetGroundY(pos.X, pos.Z)
	local groundedPos = Vector3.new(pos.X, gy, pos.Z)
	local cf = CFrame.lookAt(groundedPos, Vector3.new(lookAtPos.X, groundedPos.Y, lookAtPos.Z))

	local hut = Instance.new("Model")
	hut.Name = "RumahPemain_GubukHutan"
	hut.Parent = parent
	-- Titik berdiri di tengah ruangan gubuk, menghadap pintu (lantai setinggi +0.7)
	hutSpawnCFrame = cf * CFrame.new(0, 3.9, 0)

	table.clear(hutRestorableVisuals)
	table.clear(hutRestorableLights)

	-- Palet awal KOTOR/LAPUK BERLUMUT vs Palet BERSIH setelah pemain menyelesaikan Task Bersihkan Gubuk!
	local dirtyWallCol = Color3.fromRGB(92, 80, 64)
	local dirtyDarkCol = Color3.fromRGB(66, 54, 42)
	local dirtyFloorCol = Color3.fromRGB(80, 68, 52)
	local dirtyRoofCol = Color3.fromRGB(78, 66, 50)
	local dirtyGableCol = Color3.fromRGB(98, 84, 66)
	local dirtyGlassCol = Color3.fromRGB(136, 134, 116)

	local cleanWallCol = Color3.fromRGB(152, 112, 74)
	local cleanDarkCol = Color3.fromRGB(102, 70, 44)
	local cleanFloorCol = Color3.fromRGB(128, 92, 58)
	local cleanRoofCol = Color3.fromRGB(132, 86, 52)
	local cleanGableCol = Color3.fromRGB(172, 132, 88)
	local cleanGlassCol = Color3.fromRGB(244, 238, 206)

	local function trackCleanable(p: BasePart, targetCol: Color3, targetTrans: number?)
		table.insert(hutRestorableVisuals, {
			Part = p,
			CleanColor = targetCol,
			CleanTransparency = targetTrans,
		})
		return p
	end

	-- 1. Lantai & Teras Kayu (awalnya kusam berdebu)
	trackCleanable(makePart({
		Name = "HutFloor",
		Size = Vector3.new(20.4, 2.2, 20.0),
		CFrame = cf * CFrame.new(0, -0.4, -1.5),
		Color = dirtyFloorCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanFloorCol, nil)
	trackCleanable(makePart({
		Name = "PorchStep",
		Size = Vector3.new(6.8, 0.55, 2.4),
		CFrame = cf * CFrame.new(0, 0.3, -12.4),
		Color = dirtyWallCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanWallCol, nil)

	-- 2. Empat Dinding Berongga (Interior 18.8 x 8.6 x 14.8 stud — Pintu Terbuka Lebar 5.2 x 7.0!)
	trackCleanable(makePart({
		Name = "BackWall",
		Size = Vector3.new(19.6, 8.8, 0.8),
		CFrame = cf * CFrame.new(0, 5.1, 7.8),
		Color = dirtyWallCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanWallCol, nil)

	for _, sideX in ipairs({ -9.6, 9.6 }) do
		trackCleanable(makePart({
			Name = "SideWallLower",
			Size = Vector3.new(0.8, 3.4, 15.2),
			CFrame = cf * CFrame.new(sideX, 2.4, 0.6),
			Color = dirtyWallCol,
			Material = Enum.Material.WoodPlanks,
			Parent = hut,
		}), cleanWallCol, nil)
		trackCleanable(makePart({
			Name = "SideWallUpper",
			Size = Vector3.new(0.8, 2.4, 15.2),
			CFrame = cf * CFrame.new(sideX, 8.3, 0.6),
			Color = dirtyWallCol,
			Material = Enum.Material.WoodPlanks,
			Parent = hut,
		}), cleanWallCol, nil)
		trackCleanable(makePart({
			Name = "SideWallFrontCol",
			Size = Vector3.new(0.8, 3.2, 4.6),
			CFrame = cf * CFrame.new(sideX, 5.6, -4.7),
			Color = dirtyWallCol,
			Material = Enum.Material.WoodPlanks,
			Parent = hut,
		}), cleanWallCol, nil)
		trackCleanable(makePart({
			Name = "SideWallBackCol",
			Size = Vector3.new(0.8, 3.2, 4.6),
			CFrame = cf * CFrame.new(sideX, 5.6, 5.9),
			Color = dirtyWallCol,
			Material = Enum.Material.WoodPlanks,
			Parent = hut,
		}), cleanWallCol, nil)
		trackCleanable(makePart({
			Name = "SideWindowGlass",
			Size = Vector3.new(0.25, 3.0, 6.0),
			CFrame = cf * CFrame.new(sideX, 5.6, 0.6),
			Color = dirtyGlassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.16,
			Parent = hut,
		}), cleanGlassCol, 0.52)
	end

	trackCleanable(makePart({
		Name = "FrontWallL",
		Size = Vector3.new(7.2, 8.8, 0.8),
		CFrame = cf * CFrame.new(-6.2, 5.1, -6.6),
		Color = dirtyWallCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanWallCol, nil)
	trackCleanable(makePart({
		Name = "FrontWallR",
		Size = Vector3.new(7.2, 8.8, 0.8),
		CFrame = cf * CFrame.new(6.2, 5.1, -6.6),
		Color = dirtyWallCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanWallCol, nil)
	trackCleanable(makePart({
		Name = "FrontDoorHeader",
		Size = Vector3.new(5.6, 1.8, 0.8),
		CFrame = cf * CFrame.new(0, 8.6, -6.6),
		Color = dirtyWallCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanWallCol, nil)
	trackCleanable(makePart({
		Name = "OpenDoorLeaf",
		Size = Vector3.new(0.35, 6.8, 4.2),
		CFrame = cf * CFrame.new(-2.8, 4.1, -4.4) * CFrame.Angles(0, math.rad(16), 0),
		Color = dirtyDarkCol,
		Material = Enum.Material.Wood,
		Parent = hut,
	}), cleanDarkCol, nil)

	for _, wx in ipairs({ -6.2, 6.2 }) do
		trackCleanable(makePart({
			Name = "FrontWindow",
			Size = Vector3.new(3.2, 2.8, 0.92),
			CFrame = cf * CFrame.new(wx, 5.4, -6.6),
			Color = dirtyGlassCol,
			Material = Enum.Material.Glass,
			Transparency = 0.14,
			Parent = hut,
		}), cleanGlassCol, 0.45)
	end

	for _, px in ipairs({ -9.2, 9.2 }) do
		trackCleanable(makePart({
			Name = "PorchPillar",
			Size = Vector3.new(0.75, 8.6, 0.75),
			CFrame = cf * CFrame.new(px, 5.0, -10.8),
			Color = dirtyDarkCol,
			Material = Enum.Material.Wood,
			Parent = hut,
		}), cleanDarkCol, nil)
		local lantern = makePart({
			Name = "PorchLantern",
			Size = Vector3.new(0.78, 1.05, 0.78),
			CFrame = cf * CFrame.new(px * 0.85, 7.6, -10.4),
			Color = Color3.fromRGB(204, 178, 114),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = hut,
		})
		trackCleanable(lantern, Color3.fromRGB(255, 224, 136), nil)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 212, 134)
		pl.Brightness = 0.55
		pl.Range = 18
		pl.Shadows = false
		pl.Parent = lantern
		table.insert(hutRestorableLights, { Light = pl, CleanBrightness = 1.35 })
	end
	trackCleanable(makePart({
		Name = "PorchCanopy",
		Size = Vector3.new(21.2, 0.55, 5.4),
		CFrame = cf * CFrame.new(0, 9.6, -9.0) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = dirtyRoofCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanRoofCol, nil)
	local hutPlaque = makePart({
		Name = "HutNamePlaque",
		Size = Vector3.new(6.4, 1.6, 0.35),
		CFrame = cf * CFrame.new(0, 8.4, -7.15),
		Color = Color3.fromRGB(68, 52, 36),
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	})
	addCarvedSign(hutPlaque, "Gubuk Tua", nil)

	-- 3. Atap Pelana & Cerobong Asap
	trackCleanable(makeWedge({
		Name = "RoofGableFront",
		Size = Vector3.new(19.4, 4.6, 7.6),
		CFrame = cf * CFrame.new(0, 11.8, -3.2),
		Color = dirtyGableCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanGableCol, nil)
	trackCleanable(makeWedge({
		Name = "RoofGableBack",
		Size = Vector3.new(19.4, 4.6, 7.6),
		CFrame = cf * CFrame.new(0, 11.8, 4.4) * CFrame.Angles(0, math.rad(180), 0),
		Color = dirtyGableCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanGableCol, nil)
	trackCleanable(makePart({
		Name = "RoofFront",
		Size = Vector3.new(22.4, 0.85, 11.2),
		CFrame = cf * CFrame.new(0, 12.1, -3.4) * CFrame.Angles(math.rad(-32), 0, 0),
		Color = dirtyRoofCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanRoofCol, nil)
	trackCleanable(makePart({
		Name = "RoofBack",
		Size = Vector3.new(22.4, 0.85, 11.2),
		CFrame = cf * CFrame.new(0, 12.1, 4.6) * CFrame.Angles(math.rad(32), 0, 0),
		Color = dirtyRoofCol,
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	}), cleanRoofCol, nil)
	local chimney = makePart({
		Name = "Chimney",
		Size = Vector3.new(2.4, 6.2, 2.4),
		CFrame = cf * CFrame.new(6.2, 14.0, 3.6),
		Color = Color3.fromRGB(116, 102, 92),
		Material = Enum.Material.Brick,
		Parent = hut,
	})
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(240, 244, 240))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
	smoke.Lifetime = NumberRange.new(3.5, 5.5)
	smoke.Rate = 4
	smoke.Speed = NumberRange.new(2, 3.5)
	smoke.Parent = chimney

	-- === LAPISAN VISUAL KOTORAN, LUMUT ATAP, LUMPUR DINDING & SARANG LABA-LABA (OTOMATIS BERSIH SAAT TASK 5/5 SELESAI!) ===
	local grimeFolder = Instance.new("Folder")
	grimeFolder.Name = "HutGrimeOverlays"
	grimeFolder.Parent = hut
	hutGrimeFolderRef = grimeFolder

	local roofMossOffsets = {
		{ CFrame.new(-5.2, 12.65, -4.1) * CFrame.Angles(math.rad(-32), math.rad(14), 0), Vector3.new(6.2, 0.22, 3.8) },
		{ CFrame.new(4.4, 11.55, -5.2) * CFrame.Angles(math.rad(-32), math.rad(-18), 0), Vector3.new(5.6, 0.22, 3.4) },
		{ CFrame.new(-1.5, 13.45, 3.6) * CFrame.Angles(math.rad(32), math.rad(22), 0), Vector3.new(6.8, 0.22, 4.0) },
		{ CFrame.new(-4.8, 9.88, -9.2) * CFrame.Angles(math.rad(-14), math.rad(10), 0), Vector3.new(5.8, 0.18, 2.8) },
		{ CFrame.new(5.4, 9.75, -9.4) * CFrame.Angles(math.rad(-14), math.rad(-12), 0), Vector3.new(4.8, 0.18, 2.4) },
	}
	for idx, rm in ipairs(roofMossOffsets) do
		makeOrganicMesh(
			grimeFolder,
			"RoofMossGrime_" .. tostring(idx),
			rm[2],
			cf * rm[1],
			if idx % 2 == 0 then Color3.fromRGB(68, 94, 48) else Color3.fromRGB(82, 92, 54),
			Enum.Material.LeafyGrass,
			Enum.MeshType.Sphere
		)
	end

	-- Bercak lumpur & noda lembap di dinding depan, samping, lantai teras & dalam gubuk
	local mudSplatterSpecs = {
		{ CFrame.new(-6.4, 1.55, -7.03), Vector3.new(4.8, 1.6, 0.14), Color3.fromRGB(64, 52, 38) },
		{ CFrame.new(6.1, 1.75, -7.03), Vector3.new(5.2, 1.9, 0.14), Color3.fromRGB(58, 68, 42) },
		{ CFrame.new(-5.2, 0.74, -8.8), Vector3.new(4.4, 0.10, 3.2), Color3.fromRGB(74, 60, 44) },
		{ CFrame.new(4.2, 0.74, -9.6), Vector3.new(3.8, 0.10, 2.8), Color3.fromRGB(68, 78, 46) },
		{ CFrame.new(0.8, 0.74, -4.6), Vector3.new(3.6, 0.10, 3.4), Color3.fromRGB(78, 64, 48) },
		{ CFrame.new(-2.6, 0.74, 1.6), Vector3.new(4.8, 0.10, 3.8), Color3.fromRGB(72, 58, 44) },
	}
	for idx, ms in ipairs(mudSplatterSpecs) do
		makeOrganicMesh(
			grimeFolder,
			"HutMudStain_" .. tostring(idx),
			ms[2],
			cf * ms[1],
			ms[3],
			Enum.Material.Mud,
			Enum.MeshType.Sphere
		)
	end

	-- Jaring Sarang Laba-laba menggantung di sudut teras, ambang pintu, & langit-langit gubuk
	local cobwebSpecs = {
		cf * CFrame.new(-8.2, 8.2, -10.5) * CFrame.Angles(0, 0, math.rad(32)),
		cf * CFrame.new(8.2, 8.2, -10.5) * CFrame.Angles(0, 0, math.rad(-32)),
		cf * CFrame.new(-2.1, 7.1, -6.55) * CFrame.Angles(0, 0, math.rad(28)),
		cf * CFrame.new(-8.6, 7.8, -5.4) * CFrame.Angles(math.rad(18), math.rad(35), math.rad(24)),
		cf * CFrame.new(8.5, 7.8, 6.4) * CFrame.Angles(math.rad(-18), math.rad(-35), math.rad(-24)),
	}
	for idx, wcf in ipairs(cobwebSpecs) do
		makePart({
			Name = "CobwebSheet_" .. tostring(idx),
			Size = Vector3.new(2.5, 2.2, 0.06),
			CFrame = wcf,
			Color = Color3.fromRGB(224, 226, 218),
			Material = Enum.Material.Fabric,
			Transparency = 0.46,
			CanCollide = false,
			Parent = grimeFolder,
		})
	end

	-- 4. INTERIOR GUBUK: Lentera, Tempat Tidur, Meja, Sapu, 5 TITIK KOTORAN INTERAKTIF, & Peti Sarung Tangan!
	local innerLamp = makePart({
		Name = "InteriorLantern",
		Size = Vector3.new(1.0, 1.2, 1.0),
		CFrame = cf * CFrame.new(0, 8.2, 0.8),
		Color = Color3.fromRGB(212, 186, 126),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = hut,
	})
	trackCleanable(innerLamp, Color3.fromRGB(255, 228, 152), nil)
	local iLight = Instance.new("PointLight")
	iLight.Color = Color3.fromRGB(255, 224, 154)
	iLight.Brightness = 0.75
	iLight.Range = 26
	iLight.Shadows = false
	iLight.Parent = innerLamp
	table.insert(hutRestorableLights, { Light = iLight, CleanBrightness = 1.85 })

	local bedFrame = makePart({
		Name = "HutBedFrame",
		Size = Vector3.new(5.2, 1.3, 7.6),
		CFrame = cf * CFrame.new(6.0, 1.35, 3.2),
		Color = dirtyDarkCol,
		Material = Enum.Material.Wood,
		Parent = hut,
	})
	trackCleanable(bedFrame, cleanDarkCol, nil)
	trackCleanable(makePart({
		Name = "HutMattress",
		Size = Vector3.new(4.6, 0.8, 7.0),
		CFrame = cf * CFrame.new(6.0, 2.25, 3.2),
		Color = Color3.fromRGB(168, 158, 138),
		Material = Enum.Material.Fabric,
		Parent = hut,
	}), Color3.fromRGB(228, 218, 196), nil)
	trackCleanable(makePart({
		Name = "HutBlanket",
		Size = Vector3.new(4.7, 0.45, 4.4),
		CFrame = cf * CFrame.new(6.0, 2.6, 1.9),
		Color = Color3.fromRGB(98, 74, 58),
		Material = Enum.Material.Fabric,
		Parent = hut,
	}), Color3.fromRGB(138, 96, 70), nil)
	trackCleanable(makePart({
		Name = "HutPillow",
		Size = Vector3.new(3.2, 0.55, 1.5),
		CFrame = cf * CFrame.new(6.0, 2.75, 5.6),
		Color = Color3.fromRGB(184, 176, 160),
		Material = Enum.Material.Fabric,
		Parent = hut,
	}), Color3.fromRGB(246, 240, 228), nil)
	local bedPrompt = Instance.new("ProximityPrompt")
	bedPrompt.ActionText = "Istirahat hingga Esok Pagi"
	bedPrompt.ObjectText = "Tempat Tidur"
	bedPrompt.HoldDuration = 0.3
	bedPrompt.MaxActivationDistance = 12
	bedPrompt.RequiresLineOfSight = false
	bedPrompt.Parent = bedFrame
	interactivePrompts.Bed = bedPrompt

	trackCleanable(makePart({
		Name = "HutTable",
		Size = Vector3.new(4.8, 2.4, 3.2),
		CFrame = cf * CFrame.new(-6.2, 1.9, -1.8),
		Color = dirtyDarkCol,
		Material = Enum.Material.Wood,
		Parent = hut,
	}), cleanDarkCol, nil)
	trackCleanable(makePart({
		Name = "HutStool",
		Size = Vector3.new(1.8, 1.5, 1.8),
		CFrame = cf * CFrame.new(-3.2, 1.45, -1.8),
		Color = dirtyWallCol,
		Material = Enum.Material.Wood,
		Parent = hut,
	}), cleanWallCol, nil)

	makePart({
		Name = "BroomHandle",
		Size = Vector3.new(0.2, 4.8, 0.2),
		CFrame = cf * CFrame.new(-8.4, 2.9, -4.8) * CFrame.Angles(0, 0, math.rad(14)),
		Color = Color3.fromRGB(142, 102, 62),
		Material = Enum.Material.Wood,
		CanCollide = false,
		Parent = hut,
	})
	makePart({
		Name = "BroomBristles",
		Size = Vector3.new(1.3, 1.1, 0.35),
		CFrame = cf * CFrame.new(-8.8, 1.15, -4.8) * CFrame.Angles(0, 0, math.rad(14)),
		Color = Color3.fromRGB(196, 164, 96),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = hut,
	})

	-- 5 TITIK KOTORAN INTERAKTIF LUAR & DALAM GUBUK (Task Misi 2: Bersihkan Gubuk Tua yang Kotor 0/5!)
	local dustOffsets = {
		{ Vector3.new(-2.4, 0.85, -9.2), "Lumut & Ranting Kering Teras", "Moss" },
		{ Vector3.new(5.6, 3.85, -7.15), "Sarang Laba-laba & Kotoran Jendela", "Web" },
		{ Vector3.new(-0.8, 0.86, -1.8), "Tumpukan Lumpur & Daun Lapuk Lantai", "Mud" },
		{ Vector3.new(-5.8, 3.25, -1.8), "Debu Tebal & Sarang Laba-laba Meja", "Web" },
		{ Vector3.new(-2.6, 0.86, 3.8), "Sampah Ranting & Debu Dekat Peti", "Mud" },
	}
	for i, dSpec in ipairs(dustOffsets) do
		local dustModel = Instance.new("Model")
		dustModel.Name = "HutDust_" .. tostring(i)
		dustModel.Parent = hut

		local kind = dSpec[3]
		local mainPile = makePart({
			Name = "DirtAnchor",
			Size = if kind == "Web" then Vector3.new(2.8, 2.2, 0.65) else Vector3.new(3.4, 0.68, 3.1),
			CFrame = cf * CFrame.new(dSpec[1]) * CFrame.Angles(0, math.rad(i * 34), 0),
			Color = if kind == "Moss"
				then Color3.fromRGB(76, 98, 50)
				elseif kind == "Web" then Color3.fromRGB(214, 216, 206)
				else Color3.fromRGB(108, 92, 70),
			Material = if kind == "Moss"
				then Enum.Material.LeafyGrass
				elseif kind == "Web" then Enum.Material.Fabric
				else Enum.Material.Mud,
			Transparency = if kind == "Web" then 0.34 else 0,
			Shape = if kind == "Web" then Enum.PartType.Block else Enum.PartType.Ball,
			CanCollide = false,
			Parent = dustModel,
		})
		-- Tambahan ranting kering & serakan daun di setiap titik kotoran agar sangat jelas terlihat kotor!
		makePart({
			Name = "BrokenTwig_A",
			Size = Vector3.new(2.4, 0.18, 0.18),
			CFrame = cf * CFrame.new(dSpec[1] + Vector3.new(0.4, 0.18, -0.3)) * CFrame.Angles(0, math.rad(i * 47 + 20), math.rad(6)),
			Color = Color3.fromRGB(88, 64, 42),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = dustModel,
		})
		makePart({
			Name = "DryLeafClump",
			Size = Vector3.new(1.8, 0.36, 1.6),
			CFrame = cf * CFrame.new(dSpec[1] + Vector3.new(-0.7, 0.08, 0.5)) * CFrame.Angles(0, math.rad(i * 62), 0),
			Color = Color3.fromRGB(116, 96, 56),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			Parent = dustModel,
		})

		local dPrompt = Instance.new("ProximityPrompt")
		dPrompt.ActionText = "Sapu & Bersihkan"
		dPrompt.ObjectText = dSpec[2]
		dPrompt.HoldDuration = 0.25
		dPrompt.MaxActivationDistance = 11
		dPrompt.RequiresLineOfSight = false
		dPrompt.Parent = mainPile
		table.insert(interactivePrompts.HutDusts, { Prompt = dPrompt, Model = dustModel })
	end

	-- Peti Kayu Tua di sudut kiri belakang berisi Sarung Tangan Pelindung (Adegan 08-09!)
	local chestBase = makePart({
		Name = "GloveChestBase",
		Size = Vector3.new(3.6, 1.9, 2.4),
		CFrame = cf * CFrame.new(-6.4, 1.65, 5.2) * CFrame.Angles(0, math.rad(20), 0),
		Color = Color3.fromRGB(126, 82, 46),
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	})
	local chestCF = chestBase.CFrame
	local chestLid = makePart({
		Name = "GloveChestLid",
		Size = Vector3.new(3.8, 0.65, 2.6),
		CFrame = chestCF * CFrame.new(0, 1.25, 0),
		Color = Color3.fromRGB(108, 70, 38),
		Material = Enum.Material.WoodPlanks,
		Parent = hut,
	})
	-- Sabuk besi & kunci kuningan peti
	makePart({
		Name = "ChestLatch",
		Size = Vector3.new(0.55, 0.75, 0.25),
		CFrame = chestCF * CFrame.new(0, 0.85, -1.25),
		Color = Color3.fromRGB(218, 178, 82),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = hut,
	})
	-- Sepasang Sarung Tangan Kulit 3D Berjari & Bermanset di dalam peti (terlihat saat peti dibuka!)
	for _, gx in ipairs({ -0.62, 0.62 }) do
		local sideDir = if gx < 0 then -1 else 1
		local gCF = chestCF * CFrame.new(gx, 0.98, 0.05) * CFrame.Angles(0, math.rad(gx * 18), 0)
		makeOrganicMesh(
			hut,
			"GlovePropPalm",
			Vector3.new(0.56, 0.24, 0.62),
			gCF,
			Color3.fromRGB(106, 68, 40),
			Enum.Material.Leather,
			Enum.MeshType.Sphere
		)
		makeOrganicMesh(
			hut,
			"GlovePropCuff",
			Vector3.new(0.62, 0.26, 0.44),
			gCF * CFrame.new(0, 0.02, 0.42),
			Color3.fromRGB(124, 82, 48),
			Enum.Material.Leather,
			Enum.MeshType.Sphere
		)
		makeOrganicMesh(
			hut,
			"GlovePropThumb",
			Vector3.new(0.18, 0.16, 0.36),
			gCF * CFrame.new(-sideDir * 0.28, 0, -0.10) * CFrame.Angles(0, math.rad(sideDir * 28), 0),
			Color3.fromRGB(106, 68, 40),
			Enum.Material.Leather,
			Enum.MeshType.Sphere
		)
		for f = -1.5, 1.5, 1 do
			makeOrganicMesh(
				hut,
				"GlovePropFinger",
				Vector3.new(0.12, 0.15, 0.42),
				gCF * CFrame.new(f * 0.12, -0.01, -0.42),
				Color3.fromRGB(102, 64, 36),
				Enum.Material.Leather,
				Enum.MeshType.Sphere
			)
		end
	end

	local chestPrompt = Instance.new("ProximityPrompt")
	chestPrompt.ActionText = "Buka Peti Kayu"
	chestPrompt.ObjectText = "Peti Kayu Tua"
	chestPrompt.HoldDuration = 0.25
	chestPrompt.MaxActivationDistance = 10
	chestPrompt.RequiresLineOfSight = false
	chestPrompt.Parent = chestBase
	interactivePrompts.GloveChest = {
		Prompt = chestPrompt,
		Lid = chestLid,
		OpenCF = chestCF * CFrame.new(0, 1.8, 1.1) * CFrame.Angles(math.rad(-75), 0, 0),
	}
end

function GhibliMapBuilder.Build()
	setupGhibliLighting()

	-- Serap seluruh aset 3D Toolbox yang mungkin ditaruh lepas di Workspace ke ServerStorage/CustomAssets
	CustomAssetService.HarvestWorkspaceAssets()

	-- Muat paket aset 3D resmi @Roblox secara PARALEL sambil TerrainBuilder berjalan (overlap waktu loading -> jauh lebih cepat!)
	local preloadDone = false
	task.spawn(function()
		CustomAssetService.PreloadAssets()
		preloadDone = true
	end)

	local existing = Workspace:FindFirstChild("DesaHarmoniMap")
	if existing then
		existing:Destroy()
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	table.clear(lanternLights)
	table.clear(lanternOrbs)
	table.clear(fireflyEmitters)
	table.clear(festivalDecorParts)
	table.clear(allPlotModels)
	table.clear(expansionVisuals)
	table.clear(placedTreeCoords)
	table.clear(interactivePrompts.Shops)
	table.clear(interactivePrompts.Expansions)
	table.clear(interactivePrompts.DialogNPCs)
	table.clear(interactivePrompts.HutDusts)
	table.clear(interactivePrompts.ResearchSamples)
	table.clear(interactivePrompts.PlotSigns)
	interactivePrompts.WeatherStation = nil
	interactivePrompts.Bed = nil
	interactivePrompts.ResearchPortal = nil
	interactivePrompts.ResearchDesk = nil
	interactivePrompts.OrderBoard = nil
	interactivePrompts.GloveChest = nil

	local root = Instance.new("Model")
	root.Name = "DesaHarmoniMap"
	root.Parent = Workspace
	mapRoot = root

	-- 1. SMOOTH TERRAIN LUAS + RERUMPUTAN 3D + PEGUNUNGAN SEBELUM DESA + SUNGAI TINGGI
	TerrainBuilder.Build()

	-- Tunggu sebentar jika preload aset 3D masih berjalan (maks 1.5 detik sisa) agar pohon langsung memakai slot 3D tanpa membuat 30.000 part sementara!
	local preloadWaitStart = os.clock()
	while not preloadDone and (os.clock() - preloadWaitStart) < 1.5 do
		task.wait(0.05)
	end

	-- 2. JALANAN LIKA-LIKU HUTAN & PEGUNUNGAN (SELATAN, TIMUR, BARAT, UTARA)
	buildWindingForestAndMountainRoads(root)

	-- 3. ZONA NASKAH PERTAMA: LAHAN PENELITIAN KAMPUS & JALAN PULANG HUJAN BERKABUT
	buildResearchPrologueZone(root)

	-- SpawnLocation UTAMA di Lahan Penelitian Kampus (Naskah Pertama: Penelitian Sore -> Jalan Pulang Berkabut!)
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "SpawnLahanPenelitian"
	spawnLoc.Size = Vector3.new(8, 0.5, 8)
	spawnLoc.CFrame = CFrame.lookAt(Vector3.new(0, 0.55, 2112), Vector3.new(0, 0.55, 2065))
	spawnLoc.Anchored = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 1
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Parent = root

	-- === TEMBOK TRANSPARAN PEMBATAS UJUNG MAP YANG DIPERLUAS LAGI (ANTI JATUH KE VOID & PEMISAH DUA ALAM!) ===
	local boundaryFolder = Instance.new("Folder")
	boundaryFolder.Name = "TembokBatasPeta"
	boundaryFolder.Parent = root

	local boundaryWalls = {
		-- Batas luar Dunia Semi-Fantasy Desa Harmoni (2840 x 2228 stud, selaras dengan terrain -> 0% jatuh ke void!)
		{ "BatasUtara", Vector3.new(0, 130, -1240), Vector3.new(2880, 340, 18) },
		{ "BatasTimur", Vector3.new(1420, 130, -126), Vector3.new(18, 340, 2260) },
		{ "BatasBarat", Vector3.new(-1420, 130, -126), Vector3.new(18, 340, 2260) },
		{ "BatasSelatanHutan", Vector3.new(0, 130, 988), Vector3.new(2880, 340, 18) },
		-- Batas pelindung Zona Penelitian Kampus & Jalan Pulang Panjang (Z = 1750..2352)
		{ "BatasRisetUtara", Vector3.new(0, 80, 1750), Vector3.new(440, 220, 14) },
		{ "BatasRisetSelatan", Vector3.new(0, 80, 2352), Vector3.new(440, 220, 14) },
		{ "BatasRisetTimur", Vector3.new(215, 80, 2051), Vector3.new(14, 220, 616) },
		{ "BatasRisetBarat", Vector3.new(-215, 80, 2051), Vector3.new(14, 220, 616) },
	}
	for _, bw in ipairs(boundaryWalls) do
		makePart({
			Name = bw[1],
			Size = bw[3],
			Position = bw[2],
			Transparency = 1,
			CanCollide = true,
			Parent = boundaryFolder,
		})
	end

	-- 4. JALAN PAPING SEMEN DESA HARMONI (SELURUH JALAN & GANG DALAM DESA MEMAKAI PAPING SEMEN ABU-ABU TERANG + KANSTIN BETON!)
	local roadsFolder = Instance.new("Folder")
	roadsFolder.Name = "Roads"
	roadsFolder.Parent = root

	local paverMainCol = Color3.fromRGB(204, 208, 214)
	local paverBandCol = Color3.fromRGB(164, 170, 178)
	local paverCurbCol = Color3.fromRGB(226, 230, 236)

	local function buildPavedVillageStreet(name: string, p1: Vector3, p2: Vector3, width: number)
		local flat1 = Vector3.new(p1.X, 0, p1.Z)
		local flat2 = Vector3.new(p2.X, 0, p2.Z)
		local len = (flat2 - flat1).Magnitude
		local mid = (flat1 + flat2) * 0.5
		local cf = CFrame.lookAt(mid, flat2)

		-- Badan utama jalan paping semen abu-abu bersih (top Y = 0.38)
		makePart({
			Name = name,
			Size = Vector3.new(width, 2.84, len),
			CFrame = cf * CFrame.new(0, -1.04, 0),
			Color = paverMainCol,
			Material = Enum.Material.Concrete,
			Parent = roadsFolder,
		})
		-- Kanstin semen cetak di sisi kiri & kanan jalan
		for _, sideSign in ipairs({ -1, 1 }) do
			makePart({
				Name = name .. "_Kanstin",
				Size = Vector3.new(0.8, 0.58, len),
				CFrame = cf * CFrame.new(sideSign * (width * 0.5 + 0.32), 0.18, 0),
				Color = paverCurbCol,
				Material = Enum.Material.Concrete,
				Parent = roadsFolder,
			})
		end
		-- Garis nat tengah paping semen memanjang
		if width >= 10 then
			makePart({
				Name = name .. "_CenterSeam",
				Size = Vector3.new(0.55, 0.06, len - 1),
				CFrame = cf * CFrame.new(0, 0.37, 0),
				Color = paverBandCol,
				Material = Enum.Material.Cobblestone,
				CanCollide = false,
				Parent = roadsFolder,
			})
		end
		-- Pola sambungan blok paping semen melintang tiap 6 stud agar tekstur paping semen sangat jelas dari atas maupun dekat!
		local steps = math.floor(len / 6)
		for s = 1, steps - 1 do
			local zOff = -len * 0.5 + s * 6
			makePart({
				Name = name .. "_CementBlockBand",
				Size = Vector3.new(width - 0.5, 0.07, 0.85),
				CFrame = cf * CFrame.new(0, 0.37, zOff),
				Color = if s % 2 == 0 then paverBandCol else Color3.fromRGB(182, 188, 196),
				Material = Enum.Material.Cobblestone,
				CanCollide = false,
				Parent = roadsFolder,
			})
		end
	end

	-- Seluruh Jalan Utama, Gang Permukiman, Pelataran Toko, & Jalur Keliling Ladang di Dalam Desa = PAPING SEMEN (0% jalan tanah di desa!)
	buildPavedVillageStreet("VillageRoadSouth", Vector3.new(0, 0, 10), Vector3.new(0, 0, 120), 18)
	buildPavedVillageStreet("VillageRoadNorth", Vector3.new(0, 0, -154), Vector3.new(0, 0, -28), 18)
	buildPavedVillageStreet("VillageRoadWest", Vector3.new(-123, 0, -10), Vector3.new(-20, 0, -10), 15)
	buildPavedVillageStreet("VillageRoadEast", Vector3.new(20, 0, -10), Vector3.new(142, 0, -10), 15)
	buildPavedVillageStreet("ResidentialLane_1", Vector3.new(-102, 0, -88), Vector3.new(102, 0, -88), 11)
	buildPavedVillageStreet("ResidentialLane_2", Vector3.new(-104, 0, -138), Vector3.new(104, 0, -138), 11)
	buildPavedVillageStreet("FarmNorthWalkway", Vector3.new(-104, 0, 12), Vector3.new(88, 0, 12), 7.5)
	buildPavedVillageStreet("FarmWestWalkway", Vector3.new(-87, 0, 12), Vector3.new(-87, 0, 98), 8)
	buildPavedVillageStreet("FarmSouthWalkway", Vector3.new(-87, 0, 98), Vector3.new(4, 0, 98), 7)
	buildPavedVillageStreet("FarmEastDividerWalkway", Vector3.new(10, 0, 59), Vector3.new(86, 0, 59), 5.5)
	buildPavedVillageStreet("BalaiDesaWalkway", Vector3.new(-104, 0, -10), Vector3.new(-104, 0, -30), 10)
	buildPavedVillageStreet("EastCottageWalkway", Vector3.new(104, 0, -10), Vector3.new(104, 0, -30), 9)

	makePart({
		Name = "MarketPavedForecourt",
		Size = Vector3.new(158, 2.82, 24),
		Position = Vector3.new(0, -1.04, -33),
		Color = Color3.fromRGB(198, 202, 208),
		Material = Enum.Material.Concrete,
		Parent = roadsFolder,
	})
	makePart({
		Name = "MarketPavedTrim",
		Size = Vector3.new(158, 0.07, 1.2),
		Position = Vector3.new(0, 0.37, -44.5),
		Color = paverBandCol,
		Material = Enum.Material.Cobblestone,
		CanCollide = false,
		Parent = roadsFolder,
	})

	makePart({
		Name = "AlunAlunOuterRing",
		Size = Vector3.new(2.86, 50, 50),
		CFrame = CFrame.new(0, -1.03, -10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = paverBandCol,
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = roadsFolder,
	})
	makePart({
		Name = "AlunAlun",
		Size = Vector3.new(2.88, 45, 45),
		CFrame = CFrame.new(0, -1.01, -10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(210, 214, 220),
		Material = Enum.Material.Concrete,
		Shape = Enum.PartType.Cylinder,
		Parent = roadsFolder,
	})
	makePart({
		Name = "AlunAlunInnerMosaic",
		Size = Vector3.new(2.90, 24, 24),
		CFrame = CFrame.new(0, -1.00, -10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(184, 190, 198),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = roadsFolder,
	})

	-- === AIR MANCUR 3D KLASIK BATU PAHAT & PERUNGGU MEGAH (KOLAM BIRU JERNIH BERKILAU, DINDING TINGGI, 0% TENGGELAM!) ===
	do
		local fCenter = Vector3.new(0, 0.48, -10)
		local fountain = Instance.new("Model")
		fountain.Name = "AirMancurAlunAlun3D"
		fountain:SetAttribute("AssetSlot", "AirMancur")
		fountain:SetAttribute("SlotCFrame", CFrame.new(fCenter))
		fountain:SetAttribute("SlotSize", Vector3.new(15.2, 11.2, 15.2))
		fountain.Parent = root

		local stoneWarm = Color3.fromRGB(196, 190, 178)
		local stoneCarved = Color3.fromRGB(162, 158, 148)
		local stoneDeep = Color3.fromRGB(124, 122, 116)
		local stoneCap = Color3.fromRGB(218, 212, 200)
		local bronzeAged = Color3.fromRGB(88, 108, 94)
		local bronzeGold = Color3.fromRGB(162, 128, 68)

		-- 1. Dua Undakan Plinth Batu Pahat Oktagonal Mengangkat Seluruh Air Mancur Jelas di Atas Alun-Alun!
		local octSides = 8
		for stepIdx, st in ipairs({ { Rad = 7.85, Y = 0.22, H = 0.44, Col = stoneDeep }, { Rad = 7.05, Y = 0.62, H = 0.42, Col = stoneCarved } }) do
			local seg = 2 * st.Rad * math.tan(math.pi / octSides) + 0.36
			for s = 0, octSides - 1 do
				local ang = math.rad(s * (360 / octSides))
				local rcf = CFrame.new(fCenter) * CFrame.Angles(0, ang, 0)
				makePart({
					Name = "OctagonStep_" .. tostring(stepIdx) .. "_" .. tostring(s + 1),
					Size = Vector3.new(seg, st.H, 1.45),
					CFrame = rcf * CFrame.new(0, st.Y, st.Rad),
					Color = st.Col,
					Material = Enum.Material.Cobblestone,
					Parent = fountain,
				})
			end
		end

		-- Dasar Kolam Mosaik Biru Cerah (membuat air kolam tampak BIRU JERNIH berkilau dari segala sudut, bukan abu-abu!)
		makePart({
			Name = "FountainPoolMosaicFloor",
			Size = Vector3.new(0.46, 12.6, 12.6),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 0.72, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(78, 166, 196),
			Material = Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})

		-- 2. Dinding Kolam Batu Tinggi (2.35 stud!) + Panel Ukiran + Bibir Marmer + 8 Pilar Sudut Berlentera Hangat!
		local wallRad = 6.22
		local segLen = 2 * wallRad * math.tan(math.pi / octSides) + 0.26
		for s = 0, octSides - 1 do
			local ang = math.rad(s * (360 / octSides))
			local rcf = CFrame.new(fCenter) * CFrame.Angles(0, ang, 0)
			makePart({
				Name = "BasinStoneWall_" .. tostring(s + 1),
				Size = Vector3.new(segLen, 2.25, 1.08),
				CFrame = rcf * CFrame.new(0, 1.85, wallRad),
				Color = stoneCarved,
				Material = Enum.Material.Cobblestone,
				Parent = fountain,
			})
			-- Panel bingkai pahat di luar dinding kolam
			makePart({
				Name = "BasinCarvedPanel_" .. tostring(s + 1),
				Size = Vector3.new(segLen * 0.62, 1.18, 0.22),
				CFrame = rcf * CFrame.new(0, 1.85, wallRad + 0.56),
				Color = stoneWarm,
				Material = Enum.Material.Concrete,
				Parent = fountain,
			})
			makePart({
				Name = "BasinStoneCoping_" .. tostring(s + 1),
				Size = Vector3.new(segLen + 0.28, 0.38, 1.56),
				CFrame = rcf * CFrame.new(0, 3.08, wallRad + 0.05),
				Color = stoneCap,
				Material = Enum.Material.Marble,
				Parent = fountain,
			})
			local cornerAng = math.rad(s * (360 / octSides) + 22.5)
			local ccf = CFrame.new(fCenter) * CFrame.Angles(0, cornerAng, 0) * CFrame.new(0, 2.02, wallRad + 0.38)
			makePart({
				Name = "BasinCornerPillar_" .. tostring(s + 1),
				Size = Vector3.new(1.24, 2.68, 1.24),
				CFrame = ccf,
				Color = stoneWarm,
				Material = Enum.Material.Marble,
				Parent = fountain,
			})
			makePart({
				Name = "BasinCornerCap_" .. tostring(s + 1),
				Size = Vector3.new(1.48, 0.28, 1.48),
				CFrame = ccf * CFrame.new(0, 1.42, 0),
				Color = stoneCap,
				Material = Enum.Material.Marble,
				Parent = fountain,
			})
			makeOrganicMesh(
				fountain,
				"BasinCornerFinial_" .. tostring(s + 1),
				Vector3.new(0.62, 0.72, 0.62),
				ccf * CFrame.new(0, 1.82, 0),
				bronzeGold,
				Enum.Material.Metal,
				Enum.MeshType.Sphere
			)
		end

		-- Permukaan Air Kolam Biru-Toska Jernih & Bercahaya Halus (100% terlihat jelas terisi air bersih!)
		local fountainWater = makePart({
			Name = "FountainWater",
			Size = Vector3.new(1.72, 11.4, 11.4),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 1.82, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(58, 182, 222),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.26,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "FountainWaterShimmer",
			Size = Vector3.new(0.08, 11.3, 11.3),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 2.68, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(132, 226, 248),
			Material = Enum.Material.Glass,
			Transparency = 0.42,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})

		-- 3. Pedestal Batu Berukir Bertingkat di Tengah + 4 Kepala Pancuran Perunggu Antik
		makePart({
			Name = "CentralBasePedestal",
			Size = Vector3.new(2.8, 3.9, 3.9),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 2.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneCarved,
			Material = Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "CentralFlutedColumn",
			Size = Vector3.new(3.1, 2.25, 2.25),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 4.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneWarm,
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		for r = 0, 7 do
			local rAng = math.rad(r * 45)
			makePart({
				Name = "ColumnRib_" .. tostring(r + 1),
				Size = Vector3.new(0.30, 2.85, 0.38),
				CFrame = CFrame.new(fCenter + Vector3.new(math.cos(rAng) * 1.08, 4.25, math.sin(rAng) * 1.08)) * CFrame.Angles(0, -rAng, 0),
				Color = stoneCap,
				Material = Enum.Material.Marble,
				Parent = fountain,
			})
		end

		-- 4 Pancuran Perunggu Lengkung dengan Semburan Air Nyata Melengkung ke Kolam Biru!
		for j = 0, 3 do
			local ang = math.rad(j * 90)
			local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local spoutPos = fCenter + dir * 1.85 + Vector3.new(0, 3.65, 0)
			local spoutCF = CFrame.lookAt(spoutPos, spoutPos + dir)
			makePart({
				Name = "BronzeMedallion_" .. tostring(j + 1),
				Size = Vector3.new(1.05, 1.05, 0.38),
				CFrame = spoutCF * CFrame.new(0, 0, 0.14),
				Color = bronzeAged,
				Material = Enum.Material.Metal,
				Parent = fountain,
			})
			local nozzle = makePart({
				Name = "BronzeSpoutPipe_" .. tostring(j + 1),
				Size = Vector3.new(0.85, 0.32, 0.32),
				CFrame = spoutCF * CFrame.new(0, -0.04, -0.28) * CFrame.Angles(0, math.rad(90), 0),
				Color = bronzeGold,
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				Parent = fountain,
			})
			local jetEmit = Instance.new("ParticleEmitter")
			jetEmit.Name = "SpoutWaterArc_" .. tostring(j + 1)
			jetEmit.EmissionDirection = Enum.NormalId.Left
			jetEmit.Color = ColorSequence.new(Color3.fromRGB(234, 250, 255), Color3.fromRGB(142, 224, 246))
			jetEmit.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.20),
				NumberSequenceKeypoint.new(0.55, 0.36),
				NumberSequenceKeypoint.new(1, 0.48),
			})
			jetEmit.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.14),
				NumberSequenceKeypoint.new(0.75, 0.38),
				NumberSequenceKeypoint.new(1, 1),
			})
			jetEmit.Lifetime = NumberRange.new(0.55, 0.72)
			jetEmit.Rate = 58
			jetEmit.Speed = NumberRange.new(6.2, 7.2)
			jetEmit.SpreadAngle = Vector2.new(4, 4)
			jetEmit.Acceleration = Vector3.new(0, -24, 0)
			jetEmit.Parent = nozzle
		end

		-- 4. TINGKAT 2: Mangkuk Batu Pahat Berlapis (3 ring bertahap) + Air Biru & Air Terjun Halus
		local bowl2Rings = {
			{ Y = 5.42, H = 0.46, D = 3.8, Col = stoneDeep },
			{ Y = 5.78, H = 0.48, D = 5.6, Col = stoneCarved },
			{ Y = 6.14, H = 0.38, D = 6.8, Col = stoneCap },
		}
		for bIdx, br in ipairs(bowl2Rings) do
			makePart({
				Name = "Tier2BowlRing_" .. tostring(bIdx),
				Size = Vector3.new(br.H, br.D, br.D),
				CFrame = CFrame.new(fCenter + Vector3.new(0, br.Y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = br.Col,
				Material = Enum.Material.Marble,
				Shape = Enum.PartType.Cylinder,
				Parent = fountain,
			})
		end
		local t2Water = makePart({
			Name = "Tier2WaterPool",
			Size = Vector3.new(0.24, 6.0, 6.0),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 6.28, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(64, 186, 224),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.22,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})

		local rimCascade = Instance.new("ParticleEmitter")
		rimCascade.Name = "Tier2RimCascade"
		rimCascade.EmissionDirection = Enum.NormalId.Top
		rimCascade.Color = ColorSequence.new(Color3.fromRGB(232, 250, 255), Color3.fromRGB(156, 226, 246))
		rimCascade.Size = NumberSequence.new(0.24, 0.42)
		rimCascade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.7, 0.50),
			NumberSequenceKeypoint.new(1, 1),
		})
		rimCascade.Lifetime = NumberRange.new(0.65, 0.88)
		rimCascade.Rate = 44
		rimCascade.Speed = NumberRange.new(1.5, 2.4)
		rimCascade.SpreadAngle = Vector2.new(82, 82)
		rimCascade.Acceleration = Vector3.new(0, -18, 0)
		rimCascade.Parent = t2Water

		-- 5. TINGKAT 3: Pilar Atas + Mangkuk Mahkota + Guci Perunggu Puncak & Pancuran Air Tinggi
		makePart({
			Name = "UpperFlutedColumn",
			Size = Vector3.new(2.2, 1.42, 1.42),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 7.28, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneWarm,
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "Tier3BowlLower",
			Size = Vector3.new(0.42, 2.8, 2.8),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 8.32, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneCarved,
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "Tier3BowlRim",
			Size = Vector3.new(0.36, 3.85, 3.85),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 8.64, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = stoneCap,
			Material = Enum.Material.Marble,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "Tier3WaterTop",
			Size = Vector3.new(0.22, 3.25, 3.25),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 8.76, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(76, 196, 232),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.20,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		makePart({
			Name = "BronzeUrnStem",
			Size = Vector3.new(1.05, 0.84, 0.84),
			CFrame = CFrame.new(fCenter + Vector3.new(0, 9.25, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = bronzeAged,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = fountain,
		})
		local crownNozzle = makeOrganicMesh(
			fountain,
			"BronzeFinialUrn",
			Vector3.new(1.18, 1.48, 1.18),
			CFrame.new(fCenter + Vector3.new(0, 9.88, 0)),
			bronzeGold,
			Enum.Material.Metal,
			Enum.MeshType.Sphere
		)

		local topJet = Instance.new("ParticleEmitter")
		topJet.Name = "TopFountainPlume"
		topJet.Color = ColorSequence.new(Color3.fromRGB(238, 252, 255), Color3.fromRGB(164, 228, 246))
		topJet.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.45, 0.44),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		topJet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.36),
			NumberSequenceKeypoint.new(1, 1),
		})
		topJet.Lifetime = NumberRange.new(0.90, 1.28)
		topJet.Rate = 64
		topJet.Speed = NumberRange.new(11.0, 14.0)
		topJet.SpreadAngle = Vector2.new(12, 12)
		topJet.Acceleration = Vector3.new(0, -24, 0)
		topJet.Parent = crownNozzle

		local mistSpray = Instance.new("ParticleEmitter")
		mistSpray.Name = "FountainCoolMist"
		mistSpray.Color = ColorSequence.new(Color3.fromRGB(232, 248, 252))
		mistSpray.Size = NumberSequence.new(1.0, 2.4)
		mistSpray.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.84),
			NumberSequenceKeypoint.new(0.5, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		mistSpray.Lifetime = NumberRange.new(1.1, 1.8)
		mistSpray.Rate = 8
		mistSpray.Speed = NumberRange.new(0.8, 1.8)
		mistSpray.SpreadAngle = Vector2.new(65, 65)
		mistSpray.Parent = fountainWater

		-- 4 bangku taman tinggi (besi tempa bersulur & kayu jati) mengelilingi air mancur, menghadap ke tengah.
		-- Lantai alun-alun di Y = 0.43; dudukan 2.8 stud di atas lantai, sandaran 6.4 stud.
		local benchAngles = { 45, 135, 225, 315 }
		for bIdx, bDeg in ipairs(benchAngles) do
			local bAng = math.rad(bDeg)
			local bPos = Vector3.new(fCenter.X + math.cos(bAng) * 16.5, 0.43, fCenter.Z + math.sin(bAng) * 16.5)
			local bCF = CFrame.lookAt(bPos, Vector3.new(fCenter.X, bPos.Y, fCenter.Z))

			local bench = Instance.new("Model")
			bench.Name = "BangkuTamanAlunAlun_" .. tostring(bIdx)
			bench:SetAttribute("AssetSlot", "BangkuTaman")
			bench:SetAttribute("SlotCFrame", bCF)
			bench:SetAttribute("SlotSize", Vector3.new(7.3, 6.4, 3.6))
			bench.Parent = root

			-- Penahan tak terlihat: badan bangku & sandaran
			makePart({
				Name = "BenchBodyCollider",
				Size = Vector3.new(7.2, 2.78, 2.25),
				CFrame = bCF * CFrame.new(0, 1.39, -0.12),
				Transparency = 1,
				Parent = bench,
			})
			makePart({
				Name = "BenchBackCollider",
				Size = Vector3.new(7.2, 3.5, 0.4),
				CFrame = bCF * CFrame.new(0, 4.5, 1.42) * CFrame.Angles(math.rad(13), 0, 0),
				Transparency = 1,
				Parent = bench,
			})
			local benchSeat = Instance.new("Seat")
			benchSeat.Name = "PlazaBenchSeat"
			benchSeat.Size = Vector3.new(5.6, 0.35, 2.4)
			benchSeat.Transparency = 1
			benchSeat.CanCollide = false
			benchSeat.Anchored = true
			benchSeat.CFrame = bCF * CFrame.new(0, 2.78, -0.2)
			benchSeat.Parent = bench

			-- Bangku cadangan dari balok sederhana dengan ukuran yang sama
			local spare = placeDetailModel(bench, "Bangku", bench.Name, bCF)
			local ironCol = Color3.fromRGB(43, 48, 51)
			local woodCol = Color3.fromRGB(153, 92, 48)
			local function sparePart(name: string, size: Vector3, localCF: CFrame, color: Color3, material: Enum.Material)
				makePart({
					Name = name,
					Size = size,
					CFrame = bCF * localCF,
					Color = color,
					Material = material,
					CanCollide = false,
					Parent = spare,
				})
			end
			for _, lx in ipairs({ -3.18, 0, 3.18 }) do
				sparePart("Kaki", Vector3.new(0.22, 2.6, 0.22), CFrame.new(lx, 1.3, -1.1), ironCol, Enum.Material.Metal)
				sparePart("Kaki", Vector3.new(0.22, 2.6, 0.22), CFrame.new(lx, 1.3, 1.0), ironCol, Enum.Material.Metal)
				sparePart("Tiang", Vector3.new(0.22, 3.4, 0.22), CFrame.new(lx, 4.2, 1.42) * CFrame.Angles(math.rad(13), 0, 0), ironCol, Enum.Material.Metal)
				if lx ~= 0 then
					sparePart("TiangTangan", Vector3.new(0.22, 1.2, 0.22), CFrame.new(lx, 3.4, -1.1), ironCol, Enum.Material.Metal)
					sparePart("SandaranTangan", Vector3.new(0.36, 0.16, 2.5), CFrame.new(lx, 4.05, 0.05), woodCol, Enum.Material.Wood)
				end
			end
			for s = 0, 4 do
				sparePart("Dudukan", Vector3.new(7.3, 0.16, 0.4), CFrame.new(0, 2.72, -1.1 + s * 0.46), woodCol, Enum.Material.Wood)
			end
			for s = 0, 5 do
				local tilt = CFrame.new(0, 4.4, 1.3) * CFrame.Angles(math.rad(13), 0, 0)
				sparePart("Sandaran", Vector3.new(7.3, 0.42, 0.14), tilt * CFrame.new(0, -1.15 + s * 0.52, 0), woodCol, Enum.Material.Wood)
			end
		end
	end

	-- Jembatan Sungai Barat Lengkung 3D Realistis (X = -168..-122 menyambung mulus ke Jalur Hutan Barat!)
	local riverFolder = Instance.new("Folder")
	riverFolder.Name = "RiverAndBridges"
	riverFolder.Parent = root

	buildRealisticArchedBridge(
		riverFolder,
		"JembatanSungaiBarat",
		Vector3.new(-168, 0, -10),
		Vector3.new(-122, 0, -10),
		14.5
	)

	-- 5. KINCIR ANGIN DI BUKIT UTARA (terpancang pas di permukaan bukit)
	local hillsFolder = Instance.new("Folder")
	hillsFolder.Name = "GhibliHills"
	hillsFolder.Parent = root
	buildWindmill(hillsFolder, Vector3.new(-60, 0, -295))

	-- 6. BANGUNAN DESA 3D, TOKO, GUBUK PETANI TUA, BALAI DESA & 12 RUMAH WARGA
	local buildingsFolder = Instance.new("Folder")
	buildingsFolder.Name = "Buildings"
	buildingsFolder.Parent = root

	local centerLook = Vector3.new(0, 0, -10)
	buildShopBuilding(buildingsFolder, "TokoBibit", "Toko Bibit", "Benih & Panduan Tanam", Vector3.new(-66, 0, -42), centerLook, Color3.fromRGB(204, 78, 68), Color3.fromRGB(92, 152, 86))
	buildShopBuilding(buildingsFolder, "TokoPeralatan", "Toko Peralatan", "Pupuk & Perkakas Tani", Vector3.new(-26, 0, -47), centerLook, Color3.fromRGB(78, 124, 184), Color3.fromRGB(78, 116, 164))
	buildShopBuilding(buildingsFolder, "PasarDesa", "Pasar Desa", "Jual Panen & Bekal", Vector3.new(26, 0, -47), centerLook, Color3.fromRGB(224, 154, 62), Color3.fromRGB(214, 136, 56))
	buildShopBuilding(buildingsFolder, "TokoPestisida", "Toko Obat Tanaman", "Penawar Hama & Penyakit", Vector3.new(66, 0, -42), centerLook, Color3.fromRGB(142, 98, 174), Color3.fromRGB(128, 86, 162))
	buildGhibliCottage(buildingsFolder, "RumahWarga_Timur", Vector3.new(108, 0, -42), centerLook, Color3.fromRGB(142, 102, 58), false, nil)
	buildGhibliCottage(buildingsFolder, "BalaiDesa", Vector3.new(-108, 0, -42), centerLook, Color3.fromRGB(146, 98, 72), false, "Balai Warga")
	buildVillageEntrance(buildingsFolder)

	-- GUBUK TUA (BISA DIMASUKI!) & TANIRO DI PEDALAMAN HUTAN (Z = 572 & 610 — JAUH DARI DESA HARMONI!)
	local forestHutPos = TerrainBuilder.GetForestHutPos()
	local forestTaniroPos = TerrainBuilder.GetForestTaniroPos()
	local forestWakePos = TerrainBuilder.GetForestWakePos()
	local forestRoadAtHut = Vector3.new(TerrainBuilder.GetSouthRoadX(forestHutPos.Z), 0, forestHutPos.Z)

	-- Gubuk Tua berinterior penuh yang bisa dimasuki pemain (bersihkan debu -> buka peti sarung tangan -> istirahat!)
	buildWalkableForestHut(buildingsFolder, forestHutPos, forestRoadAtHut)

	-- Batu pijakan dari jalan hutan ke teras Gubuk Tua
	for i = 0, 5 do
		local t = i / 5
		local sp = forestRoadAtHut:Lerp(forestHutPos + Vector3.new(-12, 0, 0), t)
		makePart({
			Name = "ForestHutStepStone_" .. tostring(i),
			Size = Vector3.new(0.32, 2.5, 2.1),
			CFrame = CFrame.new(sp + Vector3.new(0, 0.16, ((i % 2) * 2 - 1) * 0.4)) * CFrame.Angles(0, math.rad(i * 22), math.rad(90)),
			Color = Color3.fromRGB(164, 162, 154),
			Material = Enum.Material.Cobblestone,
			Shape = Enum.PartType.Cylinder,
			CanCollide = false,
			Parent = buildingsFolder,
		})
	end

	-- Tungku Kayu Bakar di samping luar Gubuk Hutan (Adegan 11!)
	local hearthPos = forestHutPos + Vector3.new(-4, 0, 14)
	makePart({
		Name = "TungkuBatu",
		Size = Vector3.new(3.2, 2.2, 3.0),
		Position = hearthPos + Vector3.new(0, 1.0, 0),
		Color = Color3.fromRGB(118, 114, 108),
		Material = Enum.Material.Cobblestone,
		Parent = buildingsFolder,
	})
	makePart({
		Name = "TungkuApi",
		Size = Vector3.new(1.2, 0.6, 1.2),
		Position = hearthPos + Vector3.new(0, 1.4, -0.8),
		Color = Color3.fromRGB(255, 138, 48),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = buildingsFolder,
	})
	makePart({
		Name = "PanciTungku",
		Size = Vector3.new(1.5, 1.8, 1.8),
		CFrame = CFrame.new(hearthPos + Vector3.new(0, 2.45, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(54, 56, 60),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
		Parent = buildingsFolder,
	})
	buildLantern(buildingsFolder, forestHutPos + Vector3.new(-14, 0, -7))
	buildLantern(buildingsFolder, forestTaniroPos + Vector3.new(3.5, 0, 2))

	local villageHomes = {
		{ "RumahWarga_1", Vector3.new(-98, 0, -112), Color3.fromRGB(178, 104, 88) },
		{ "RumahWarga_2", Vector3.new(-66, 0, -112), Color3.fromRGB(104, 142, 126) },
		{ "RumahWarga_3", Vector3.new(-34, 0, -112), Color3.fromRGB(168, 134, 92) },
		{ "RumahWarga_4", Vector3.new(34, 0, -112), Color3.fromRGB(118, 132, 156) },
		{ "RumahWarga_5", Vector3.new(66, 0, -112), Color3.fromRGB(186, 116, 96) },
		{ "RumahWarga_6", Vector3.new(98, 0, -112), Color3.fromRGB(96, 136, 114) },
		{ "RumahWarga_7", Vector3.new(-100, 0, -163), Color3.fromRGB(164, 112, 84) },
		{ "RumahWarga_8", Vector3.new(-67, 0, -163), Color3.fromRGB(112, 144, 148) },
		{ "RumahWarga_9", Vector3.new(-35, 0, -163), Color3.fromRGB(150, 96, 104) },
		{ "RumahWarga_10", Vector3.new(67, 0, -163), Color3.fromRGB(92, 120, 140) },
		{ "RumahWarga_11", Vector3.new(100, 0, -163), Color3.fromRGB(172, 126, 72) },
	}
	for _, vh in ipairs(villageHomes) do
		-- Rumah berjajar di sisi utara gang dan menghadap gangnya
		buildGhibliCottage(buildingsFolder, vh[1], vh[2], vh[2] + Vector3.new(0, 0, 30), vh[3], false, nil)
	end

	-- MASKOT AYAM 3D TANIRO (Sang Petani Agung) MENYAMBUT DI JALANAN HUTAN BELANTARA (Z = 926, JAUH DARI GUBUK TUA DI Z = 640!)
	local taniroPrompt = buildTaniroChickenMascot(buildingsFolder, forestTaniroPos, forestWakePos)
	table.insert(interactivePrompts.DialogNPCs, {
		Prompt = taniroPrompt,
		Name = "TANIRO",
		Role = "Sang Petani Agung",
		Lines = {
			"Kukuruyuk! Syukurlah kamu sudah siuman, anak muda... Aku TANIRO. Kabut senja tadi membawamu jauh ke tengah hutan belantara ini.",
			"Susuri jalan setapak hutan belantara ini terus ke arah utara. Agak jauh di balik lekukan rimba sana, ada Gubuk Tua peninggalan yang kuberikan untukmu.",
			"Gubuk itu sudah lama kosong dan sangat kotor — bersihkan seluruh lumut, sarang laba-laba, dan kotorannya terlebih dahulu, lalu buka peti kayu di sudut ruangan untuk memakai sarung tangan penutup kutukanmu!",
			"Setelah itu, barulah lanjutkan perjalanan panjang menyeberangi jembatan sungai menuju Desa Harmoni. Sepeda kayu juga sudah kutitipkan di samping gubuk!",
		},
	})

	addDialogNPC(
		buildingsFolder,
		Vector3.new(-15.5, 0.45, -3.5),
		Vector3.new(0, 0.45, 10),
		Color3.fromRGB(142, 112, 74),
		Color3.fromRGB(58, 52, 46),
		Color3.fromRGB(64, 52, 44),
		"Pak Kades Darmo",
		"Tetua Desa Harmoni",
		{
			"Luar biasa! Kudengar petani dari gubuk timur kini bangkit lagi di bawah bimbingan maskot agung kita, TANIRO!",
			"Warga desa siap membeli hasil panenmu di Pasar Desa dengan Koin Emas. Mari hidupkan kembali Festival Panen kebanggaan lembah ini!",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(-28, 0.1, -78),
		Vector3.new(0, 0.1, -50),
		Color3.fromRGB(152, 128, 96),
		Color3.fromRGB(76, 68, 58),
		Color3.fromRGB(204, 178, 122),
		"Mbah Joyo",
		"Sesepuh Lembah",
		{
			"Hehe, kutukan yang dulu mengurungmu di gubuk perlahan akan sirna bila tanganmu menyatu dengan tanah subur!",
			"Cobalah bersepeda menyusuri jalanan lika-liku hutan timur, seberang kincir air sungai barat, hingga celah pegunungan selatan!",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(34, 0.1, -76),
		Vector3.new(12, 0.1, -54),
		Color3.fromRGB(84, 138, 178),
		Color3.fromRGB(54, 62, 74),
		nil,
		"Dimas",
		"Pemuda Desa",
		{
			"Wah, Sepeda Desa klasikmu keren banget ada keranjang rotannya! Cocok buat gowes keliling hutan & gunung sekitar desa.",
			"Kalau sudah mengumpulkan Koin Emas untuk membuka Kebun Terbengkalai dan Area Ekspansi, total ada 44 petak lahan luas yang bisa kamu tanami lho!",
		}
	)


	-- Warga tambahan di sekitar toko, gang permukiman, balai, & kandang
	addDialogNPC(
		buildingsFolder,
		Vector3.new(-45, 0.1, -31),
		Vector3.new(0, 0.1, -10),
		Color3.fromRGB(176, 96, 120),
		Color3.fromRGB(82, 62, 54),
		nil,
		"Bu Lastri",
		"Penjual Jamu",
		{
			"Mau coba beras kencur, Nak? Bahannya kencur dan beras dari ladang kita sendiri.",
			"Sekarang toko-toko desa berjauhan, jadi enak lewatnya. Dulu berdesakan, orang bawa keranjang saja susah!",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(46, 0.1, -31),
		Vector3.new(0, 0.1, -10),
		Color3.fromRGB(120, 104, 80),
		Color3.fromRGB(60, 56, 52),
		Color3.fromRGB(150, 120, 80),
		"Pak Slamet",
		"Tukang Kayu",
		{
			"Bangku di alun-alun itu buatanku. Besinya ditempa tangan, dudukannya kayu jati tua.",
			"Rumah warga di gang utara juga bertambah. Kalau butuh pagar kebun, tinggal bilang.",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(-79, 0.1, 100),
		Vector3.new(-102, 0.1, 102),
		Color3.fromRGB(146, 120, 74),
		Color3.fromRGB(72, 64, 52),
		Color3.fromRGB(212, 186, 128),
		"Mang Ujang",
		"Penggembala",
		{
			"Sapi, domba, dan ayam di sini kukeluarkan tiap pagi. Kalau rumputnya bagus, mereka lahap sekali!",
			"Kotoran ternak jangan dibuang. Dicampur jerami dan didiamkan, jadinya kompos yang menyuburkan tanah.",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(-50, 0.1, -96),
		Vector3.new(-50, 0.1, -80),
		Color3.fromRGB(188, 146, 86),
		Color3.fromRGB(78, 66, 82),
		nil,
		"Bu Tini",
		"Warga Gang Utara",
		{
			"Di pekarangan aku tanam cabai dan tomat. Dapur jadi tidak pernah kosong.",
			"Tanam berselang-seling itu bagus, lho. Hama jadi bingung mencari tanaman kesukaannya.",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(50, 0.1, -96),
		Vector3.new(50, 0.1, -80),
		Color3.fromRGB(92, 150, 204),
		Color3.fromRGB(66, 74, 96),
		nil,
		"Raka",
		"Anak Desa",
		{
			"Kak, tadi aku lihat ikan besar melompat di dermaga sungai barat!",
			"Kalau sudah besar aku mau jadi petani yang pakai drone!",
		}
	)
	addDialogNPC(
		buildingsFolder,
		Vector3.new(-88, 0.1, -26),
		Vector3.new(-70, 0.1, -10),
		Color3.fromRGB(214, 208, 196),
		Color3.fromRGB(84, 92, 112),
		nil,
		"Bu Endang",
		"Kader Posyandu",
		{
			"Balai Warga hari ini ramai. Ibu-ibu belajar mengolah hasil panen jadi makanan bergizi.",
			"Sayur segar jangan dimasak terlalu lama, ya. Vitaminnya bisa hilang.",
		}
	)

	-- 7. LAHAN PERTANIAN SUPER LUAS (44 PETAK TANAM!)
	local farmsFolder = Instance.new("Folder")
	farmsFolder.Name = "FarmAreas"
	farmsFolder.Parent = root

	buildGreenhouse(farmsFolder, Vector3.new(-102, 0, 36), "Rumah Kaca Desa", 1)
	buildFarmBarn(farmsFolder, Vector3.new(-102, 0, 74))

	buildFenceSegment(farmsFolder, Vector3.new(-82, 0, 16), Vector3.new(-16, 0, 16))
	buildFenceSegment(farmsFolder, Vector3.new(-82, 0, 94), Vector3.new(-16, 0, 94))
	buildFenceSegment(farmsFolder, Vector3.new(-82, 0, 16), Vector3.new(-82, 0, 94))
	buildFenceSegment(farmsFolder, Vector3.new(-16, 0, 16), Vector3.new(-16, 0, 44))
	buildFenceSegment(farmsFolder, Vector3.new(-16, 0, 62), Vector3.new(-16, 0, 94))

	local mainSign = makePart({
		Name = "SignKebunPemain",
		Size = Vector3.new(7.4, 2.8, 0.45),
		Position = Vector3.new(-16, 4.2, 42),
		Color = Color3.fromRGB(104, 72, 44),
		Material = Enum.Material.WoodPlanks,
		Parent = farmsFolder,
	})
	addCarvedSign(mainSign, "Kebun Utama", "16 Petak Ladang Desa")

	local idx = 1
	for row = 0, 3 do
		for col = 0, 3 do
			local px = -70 + col * 14
			local pz = 28 + row * 18
			buildFarmPlot(farmsFolder, "Plot_Main_" .. tostring(idx), "KebunUtama", Vector3.new(px, 0, pz), true)
			idx += 1
		end
	end

	-- Ekspansi 1: Kebun Terbengkalai (12 Petak) — semak realistis (bukan bola!)
	local abandonedWeeds = Instance.new("Folder")
	abandonedWeeds.Name = "Weeds_KebunTerbengkalai"
	abandonedWeeds.Parent = farmsFolder

	buildFenceSegment(farmsFolder, Vector3.new(16, 0, 16), Vector3.new(84, 0, 16), Color3.fromRGB(118, 96, 76))
	buildFenceSegment(farmsFolder, Vector3.new(16, 0, 56), Vector3.new(84, 0, 56), Color3.fromRGB(118, 96, 76))
	buildFenceSegment(farmsFolder, Vector3.new(84, 0, 16), Vector3.new(84, 0, 56), Color3.fromRGB(118, 96, 76))

	local abandonedPlots: { Model } = {}
	local aIdx = 1
	for row = 0, 2 do
		for col = 0, 3 do
			local px = 28 + col * 14
			local pz = 24 + row * 12
			local plot = buildFarmPlot(farmsFolder, "Plot_Abandoned_" .. tostring(aIdx), "KebunTerbengkalai", Vector3.new(px, 0, pz), false)
			table.insert(abandonedPlots, plot)
			buildWildWeedCluster(abandonedWeeds, Vector3.new(px, 0.3, pz))
			aIdx += 1
		end
	end
	local lockSign1, prompt1 = buildLockSign(farmsFolder, "KebunTerbengkalai", "Kebun Terbengkalai (12 Petak)", 600, Vector3.new(16, 0, 36))
	interactivePrompts.Expansions["KebunTerbengkalai"] = prompt1
	expansionVisuals["KebunTerbengkalai"] = { LockSign = lockSign1, Weeds = abandonedWeeds, Plots = abandonedPlots }

	-- Ekspansi 2: Area Ekspansi Masa Depan (16 Petak)
	local expWeeds = Instance.new("Folder")
	expWeeds.Name = "Weeds_AreaEkspansi"
	expWeeds.Parent = farmsFolder

	buildFenceSegment(farmsFolder, Vector3.new(16, 0, 62), Vector3.new(84, 0, 62), Color3.fromRGB(148, 114, 72))
	buildFenceSegment(farmsFolder, Vector3.new(16, 0, 110), Vector3.new(84, 0, 110), Color3.fromRGB(148, 114, 72))
	buildFenceSegment(farmsFolder, Vector3.new(84, 0, 62), Vector3.new(84, 0, 110), Color3.fromRGB(148, 114, 72))

	local expPlots: { Model } = {}
	local eIdx = 1
	for row = 0, 3 do
		for col = 0, 3 do
			local px = 28 + col * 14
			local pz = 70 + row * 11.2
			local plot = buildFarmPlot(farmsFolder, "Plot_Expansion_" .. tostring(eIdx), "AreaEkspansi", Vector3.new(px, 0, pz), false)
			table.insert(expPlots, plot)
			buildWildWeedCluster(expWeeds, Vector3.new(px, 0.3, pz))
			eIdx += 1
		end
	end
	local lockSign2, prompt2 = buildLockSign(farmsFolder, "AreaEkspansi", "Area Ekspansi (16 Petak)", 1500, Vector3.new(16, 0, 86))
	interactivePrompts.Expansions["AreaEkspansi"] = prompt2
	expansionVisuals["AreaEkspansi"] = { LockSign = lockSign2, Weeds = expWeeds, Plots = expPlots }

	-- 8. LAMPU DESA, HUTAN POHON REALISTIS LEBAT & KELOPAK MELAYANG
	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "PropsAndFoliage"
	propsFolder.Parent = root

	local lanternPositions = {
		Vector3.new(-12, 0, 14),
		Vector3.new(12, 0, 14),
		Vector3.new(-12, 0, 56),
		Vector3.new(12, 0, 56),
		Vector3.new(-12, 0, 96),
		Vector3.new(12, 0, 96),
		Vector3.new(-20, 0, -24),
		Vector3.new(20, 0, -24),
		Vector3.new(0, 0, -34),
		Vector3.new(48, 0, 2),
		Vector3.new(-46, 0, -24),
		Vector3.new(46, 0, -24),
		Vector3.new(-82, 0, -96),
		Vector3.new(-50, 0, -146),
		Vector3.new(50, 0, -146),
		Vector3.new(82, 0, -96),
	}
	for _, lPos in ipairs(lanternPositions) do
		buildLantern(propsFolder, lPos)
	end

	-- Pohon realistis beragam di sekitar desa, hutan luar & kaki pegunungan
	local treeSpecs = {
		{ Vector3.new(-116, 0, -34), 1.45, "Oak" },
		{ Vector3.new(-114, 0, 4), 1.35, "Oak" },
		{ Vector3.new(-116, 0, 102), 1.55, "Oak" },
		{ Vector3.new(104, 0, -28), 1.5, "Oak" },
		{ Vector3.new(104, 0, 32), 1.45, "Oak" },
		{ Vector3.new(108, 0, 86), 1.55, "Oak" },
		{ Vector3.new(138, 0, -68), 1.75, "Oak" },
		{ Vector3.new(186, 0, -96), 1.9, "Pine" },
		{ Vector3.new(162, 0, 56), 1.75, "Oak" },
		{ Vector3.new(210, 0, 112), 1.95, "Pine" },
		{ Vector3.new(152, 0, 152), 1.65, "Oak" },
		{ Vector3.new(240, 0, 48), 2.05, "Oak" },
		{ Vector3.new(280, 0, -140), 1.9, "Pine" },
		{ Vector3.new(-180, 0, -64), 1.8, "Oak" },
		{ Vector3.new(-214, 0, 28), 1.95, "Pine" },
		{ Vector3.new(-188, 0, 92), 1.75, "Oak" },
		{ Vector3.new(-228, 0, 154), 1.9, "Pine" },
		{ Vector3.new(-260, 0, -140), 1.95, "Pine" },
		{ Vector3.new(-120, 0, -168), 1.8, "Oak" },
		{ Vector3.new(-58, 0, -182), 1.75, "Pine" },
		{ Vector3.new(64, 0, -178), 1.85, "Oak" },
		{ Vector3.new(124, 0, -162), 1.8, "Pine" },
		-- Hutan lereng pegunungan sebelum masuk desa
		{ Vector3.new(-115, 0, 530), 1.9, "Pine" },
		{ Vector3.new(125, 0, 540), 1.95, "Pine" },
		{ Vector3.new(-135, 0, 680), 2.05, "Pine" },
		{ Vector3.new(140, 0, 690), 2.0, "Pine" },
		{ Vector3.new(-110, 0, 820), 1.85, "Pine" },
		{ Vector3.new(115, 0, 830), 1.85, "Pine" },
	}
	for _, t in ipairs(treeSpecs) do
		buildRealisticTree(propsFolder, t[1], t[2], t[3])
	end

	-- === HUTAN BELANTARA SUPER LEBAT MENGELILINGI TEMPAT SPAWN, JALUR RIMBA PANJANG, & GUBUK TUA! ===
	local woodlandFolder = Instance.new("Folder")
	woodlandFolder.Name = "HutanRimbaGubukLebat"
	woodlandFolder.Parent = propsFolder

	-- 1. Cincin Pepohonan Rimbun Memeluk Langsung Area Sekitar Gubuk Tua (Z = 640) & Sekitar Titik Spawn Kabut (Z = 958)!
	local hutCenter = TerrainBuilder.GetForestHutPos()
	local hutRings = {
		{ radius = 22.0, count = 10, baseScale = 1.55 },
		{ radius = 37.0, count = 12, baseScale = 1.72 },
		{ radius = 54.0, count = 14, baseScale = 1.88 },
	}
	for rIdx, ring in ipairs(hutRings) do
		for i = 1, ring.count do
			local ang = (i / ring.count) * math.pi * 2 + rIdx * 0.42
			local jitterR = ring.radius + math.sin(i * 2.7 + rIdx) * 3.0
			local tx = hutCenter.X + math.cos(ang) * jitterR
			local tz = hutCenter.Z + math.sin(ang) * jitterR
			local tStyle = if (i + rIdx) % 3 == 0 then "Oak" else "Pine"
			local tScale = ring.baseScale + ((i * 7 + rIdx * 3) % 5) * 0.09
			buildRealisticTree(woodlandFolder, Vector3.new(tx, 0, tz), tScale, tStyle)
		end
	end

	-- Cincin Hutan Belantara menutup rapat area belakang & samping tempat spawn kabut (Z = 958..1035)
	local wakeCenter = TerrainBuilder.GetForestWakePos()
	local spawnForestRings = {
		{ radius = 23.0, count = 10, baseScale = 1.62 },
		{ radius = 39.0, count = 12, baseScale = 1.78 },
		{ radius = 58.0, count = 14, baseScale = 1.92 },
	}
	for rIdx, ring in ipairs(spawnForestRings) do
		for i = 1, ring.count do
			local ang = (i / ring.count) * math.pi * 2 + rIdx * 0.55
			local jitterR = ring.radius + math.cos(i * 2.3 + rIdx) * 3.2
			local tx = wakeCenter.X + math.cos(ang) * jitterR
			local tz = wakeCenter.Z + math.sin(ang) * jitterR
			local tStyle = if (i + rIdx) % 3 == 0 then "Oak" else "Pine"
			local tScale = ring.baseScale + ((i * 5 + rIdx * 3) % 5) * 0.09
			buildRealisticTree(woodlandFolder, Vector3.new(tx, 0, tz), tScale, tStyle)
		end
	end

	-- Detail lantai hutan belantara sepanjang jalur Spawn -> TANIRO -> Gubuk Tua: batang kayu tumbang berlumut, pakis hutan, & batu kali!
	for i = 1, 14 do
		local anchorZ = 595 + (i - 1) * 26
		local roadCenterAtZ = TerrainBuilder.GetSouthRoadX(anchorZ)
		local sideSign = if i % 2 == 0 then 1 else -1
		local lx = roadCenterAtZ + sideSign * (17.5 + (i % 4) * 6.5)
		local lz = anchorZ + math.sin(i * 1.9) * 5
		if isClearForTree(lx, lz) then
			local lgy = TerrainBuilder.GetGroundY(lx, lz)
			if i % 2 == 0 then
				makePart({
					Name = "FallenForestLog",
					Size = Vector3.new(6.8, 1.35, 1.35),
					CFrame = CFrame.new(lx, lgy + 0.45, lz) * CFrame.Angles(0, i * 0.7, math.rad(3)),
					Color = Color3.fromRGB(88, 62, 42),
					Material = Enum.Material.Wood,
					Shape = Enum.PartType.Cylinder,
					Parent = woodlandFolder,
				})
				makeOrganicMesh(
					woodlandFolder,
					"LogMossPatch",
					Vector3.new(3.6, 0.42, 1.42),
					CFrame.new(lx, lgy + 1.08, lz) * CFrame.Angles(0, i * 0.7, 0),
					Color3.fromRGB(76, 134, 62),
					Enum.Material.LeafyGrass,
					Enum.MeshType.Sphere
				)
			else
				makeOrganicMesh(
					woodlandFolder,
					"ForestMossBoulder",
					Vector3.new(3.4, 2.1, 2.9),
					CFrame.new(lx, lgy + 0.65, lz) * CFrame.Angles(0, i * 0.5, 0),
					Color3.fromRGB(106, 114, 104),
					Enum.Material.Slate,
					Enum.MeshType.Sphere
				)
				buildWildWeedCluster(woodlandFolder, Vector3.new(lx + 1.5, lgy + 0.05, lz - 1.1))
			end
		end
	end

	-- 2. Hutan Belantara Rimbun & Ringan (FPS Tinggi!) Menyelimuti Koridor Lembah Selatan (Z = 430..1030)
	local fSeed = 0
	for gz = 432, 1028, 36 do
		for gx = -245, 265, 38 do
			fSeed += 1
			local jx = gx + math.sin(fSeed * 1.91) * 9.5
			local jz = gz + math.cos(fSeed * 2.37) * 9.5
			if isClearForTree(jx, jz) then
				local gy = TerrainBuilder.GetGroundY(jx, jz)
				if gy <= 78 then
					local style = if (fSeed % 3 == 0) then "Oak" else "Pine"
					local sc = 1.48 + (fSeed % 5) * 0.11
					buildRealisticTree(woodlandFolder, Vector3.new(jx, 0, jz), sc, style)
				end
			end
		end
	end

	-- 3. Hutan Rimbun Lembah Utara Sungai (Z = 140..348) & Sabuk Hutan Cakrawala (Dioptimalkan agar 60 FPS tanpa lag!)
	for gz = 142, 346, 42 do
		for gx = -250, 270, 44 do
			fSeed += 1
			local jx = gx + math.cos(fSeed * 1.73) * 9.0
			local jz = gz + math.sin(fSeed * 2.19) * 9.0
			if isClearForTree(jx, jz) then
				local gy = TerrainBuilder.GetGroundY(jx, jz)
				if gy <= 56 then
					local style = if (fSeed % 3 == 0) then "Pine" else "Oak"
					local sc = 1.42 + (fSeed % 5) * 0.11
					buildRealisticTree(woodlandFolder, Vector3.new(jx, 0, jz), sc, style)
				end
			end
		end
	end
	for gz = -960, 860, 155 do
		for _, sideSign in ipairs({ -1, 1 }) do
			for ring = 0, 2 do
				fSeed += 1
				local ox = sideSign * (340 + ring * 260) + math.sin(fSeed * 2.1) * 28
				local oz = gz + math.cos(fSeed * 1.7) * 28
				if isClearForTree(ox, oz) then
					local gy = TerrainBuilder.GetGroundY(ox, oz)
					if gy <= 88 then
						buildRealisticTree(woodlandFolder, Vector3.new(ox, 0, oz), 1.72 + (fSeed % 4) * 0.14, if fSeed % 2 == 0 then "Pine" else "Oak")
					end
				end
			end
		end
	end
	for gx = -880, 880, 160 do
		for ring = 0, 1 do
			fSeed += 1
			local ox = gx + math.sin(fSeed * 1.5) * 24
			local oz = -390 - ring * 260 + math.cos(fSeed * 2.2) * 24
			if isClearForTree(ox, oz) then
				local gy = TerrainBuilder.GetGroundY(ox, oz)
				if gy <= 88 then
					buildRealisticTree(woodlandFolder, Vector3.new(ox, 0, oz), 1.66 + (fSeed % 4) * 0.14, if fSeed % 2 == 0 then "Pine" else "Oak")
				end
			end
		end
	end

	buildFlowerPatch(propsFolder, Vector3.new(124, 0, 12))
	buildFlowerPatch(propsFolder, Vector3.new(-118, 0, -64))
	buildFlowerPatch(propsFolder, Vector3.new(114, 0, -56))
	buildFlowerPatch(propsFolder, Vector3.new(-52, 0, 128))
	buildFlowerPatch(propsFolder, Vector3.new(54, 0, 132))

	local mistEmitterPart = makePart({
		Name = "GhibliMistAnchor",
		Size = Vector3.new(260, 2, 260),
		Position = Vector3.new(0, 28, 10),
		Transparency = 1,
		CanCollide = false,
		Parent = propsFolder,
	})
	local petals = Instance.new("ParticleEmitter")
	petals.Name = "FloatingLeaves"
	petals.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 248, 198)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 212)),
	})
	petals.Size = NumberSequence.new(0.36, 0.22)
	petals.Lifetime = NumberRange.new(5, 8)
	petals.Rate = 8
	petals.Speed = NumberRange.new(1.5, 3)
	petals.Acceleration = Vector3.new(1.2, -1.2, 0.4)
	petals.RotSpeed = NumberRange.new(-45, 45)
	petals.Parent = mistEmitterPart

	-- 9. DEKORASI FESTIVAL PANEN
	local festivalFolder = Instance.new("Folder")
	festivalFolder.Name = "FestivalDecor"
	festivalFolder.Parent = root

	for i = 1, 14 do
		local angle = (i / 14) * math.pi * 2
		local fx = math.cos(angle) * 23
		local fz = -10 + math.sin(angle) * 23
		local festLantern = makePart({
			Name = "FestivalLantern_" .. tostring(i),
			Size = Vector3.new(1.9, 2.3, 1.9),
			Position = Vector3.new(fx, 12.0, fz),
			Color = if i % 2 == 0 then Color3.fromRGB(255, 196, 98) else Color3.fromRGB(255, 134, 108),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			Transparency = 1,
			CanCollide = false,
			Parent = festivalFolder,
		})
		local pl = Instance.new("PointLight")
		pl.Color = festLantern.Color
		pl.Range = 20
		pl.Brightness = 1.5
		pl.Shadows = false
		pl.Enabled = false
		pl.Parent = festLantern
		table.insert(festivalDecorParts, festLantern)
	end

	-- 10. DETAIL PEDESAAN ASLI (Kincir Air DI DALAM AIR, Rerumputan Desa, Pos Ronda, Sumur, Kandang Ternak & Kupu-kupu!)
	VillageDetailBuilder.Build(root)

	-- 11. PAPAN PESANAN HARIAN WARGA DESA (Alun-alun sisi Timur Laut -> Daily Orders!)
	local orderBoardPos = Vector3.new(17, TerrainBuilder.GetGroundY(17, -23), -23)
	local boardCF = CFrame.lookAt(orderBoardPos, Vector3.new(0, orderBoardPos.Y, -10))
	for _, bx in ipairs({ -2.4, 2.4 }) do
		makePart({
			Name = "OrderBoardPost",
			Size = Vector3.new(0.45, 6.2, 0.45),
			CFrame = boardCF * CFrame.new(bx, 3.1, 0),
			Color = Color3.fromRGB(108, 74, 46),
			Material = Enum.Material.Wood,
			Parent = propsFolder,
		})
	end
	local orderPanel = makePart({
		Name = "PapanPesananWarga",
		Size = Vector3.new(5.6, 3.4, 0.36),
		CFrame = boardCF * CFrame.new(0, 4.4, 0),
		Color = Color3.fromRGB(154, 114, 70),
		Material = Enum.Material.WoodPlanks,
		Parent = propsFolder,
	})
	makePart({
		Name = "OrderBoardRoof",
		Size = Vector3.new(6.4, 0.45, 1.8),
		CFrame = boardCF * CFrame.new(0, 6.3, 0),
		Color = Color3.fromRGB(132, 74, 48),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
		Parent = propsFolder,
	})
	addCarvedSign(orderPanel, "Papan Pesanan Warga", "Kirim Panen • Bonus Koin & Pupuk")
	local orderPrompt = Instance.new("ProximityPrompt")
	orderPrompt.ActionText = "Lihat Pesanan Harian Warga"
	orderPrompt.ObjectText = "Papan Pesanan Desa"
	orderPrompt.HoldDuration = 0
	orderPrompt.MaxActivationDistance = 12
	orderPrompt.RequiresLineOfSight = false
	orderPrompt.Parent = orderPanel
	interactivePrompts.OrderBoard = orderPrompt

	-- 12. KUNANG-KUNANG MALAM GHIBLI (Otomatis menyala hangat saat Senja & Malam di Desa, Sungai, & TENGAH HUTAN BELANTARA!)
	local fireflyZones = {
		-- Desa & Kebun
		{ Vector3.new(-48, 3.8, 56), Vector3.new(64, 4, 68), 8 },
		{ Vector3.new(50, 3.8, 62), Vector3.new(62, 4, 66), 8 },
		{ Vector3.new(0, 4.2, -10), Vector3.new(56, 4, 56), 8 },
		{ Vector3.new(-138, 3.2, 16), Vector3.new(28, 4, 88), 9 },
		-- Tengah Hutan Belantara Selatan (dari Jembatan -> Celah Pegunungan -> Gubuk Tua -> TANIRO!)
		{ Vector3.new(TerrainBuilder.GetSouthRoadX(480), 4.5, 480), Vector3.new(110, 6, 95), 14 },
		{ Vector3.new(TerrainBuilder.GetSouthRoadX(580), 4.5, 580), Vector3.new(115, 6, 95), 15 },
		{ TerrainBuilder.GetForestHutPos() + Vector3.new(-10, 4.5, 0), Vector3.new(115, 6, 100), 16 },
		{ Vector3.new(TerrainBuilder.GetSouthRoadX(760), 4.5, 760), Vector3.new(120, 6, 100), 16 },
		{ Vector3.new(TerrainBuilder.GetSouthRoadX(880), 4.5, 880), Vector3.new(115, 6, 100), 16 },
		-- Hutan Rimba Timur & Barat
		{ Vector3.new(240, 4.5, -10), Vector3.new(100, 6, 90), 12 },
		{ Vector3.new(-240, 4.5, -10), Vector3.new(100, 6, 90), 12 },
	}
	for fIdx, fz in ipairs(fireflyZones) do
		local ffAnchor = makePart({
			Name = "KunangKunangZone_" .. tostring(fIdx),
			Size = fz[2],
			Position = fz[1],
			Transparency = 1,
			CanCollide = false,
			Parent = propsFolder,
		})
		local ff = Instance.new("ParticleEmitter")
		ff.Name = "KunangKunang"
		ff.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 132)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 255, 114)),
		})
		ff.LightEmission = 1
		ff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.45, 0.30),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		ff.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.02),
			NumberSequenceKeypoint.new(0.75, 0.10),
			NumberSequenceKeypoint.new(1, 1),
		})
		ff.Lifetime = NumberRange.new(3.5, 6.2)
		ff.Rate = fz[3] or 10
		ff.Speed = NumberRange.new(0.5, 1.8)
		ff.SpreadAngle = Vector2.new(180, 50)
		ff.Enabled = false
		ff.Parent = ffAnchor
		table.insert(fireflyEmitters, ff)
	end

	-- Pasang seluruh pohon & prop 3D secara asinkron bertahap (prioritas Zona Spawn Z > 1500 duluan!) agar server TIDAK PERNAH hang saat masuk game!
	task.spawn(function()
		CustomAssetService.Apply(root)
	end)
end

local lastLanternsEnabled: boolean? = nil

function GhibliMapBuilder.SetLanternsEnabled(enabled: boolean)
	if lastLanternsEnabled == enabled then
		return
	end
	lastLanternsEnabled = enabled
	for _, light in ipairs(lanternLights) do
		light.Enabled = enabled
	end
	for _, orb in ipairs(lanternOrbs) do
		orb.Material = if enabled then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for _, ff in ipairs(fireflyEmitters) do
		ff.Enabled = enabled
	end
end

function GhibliMapBuilder.UnlockExpansionVisuals(areaId: string)
	local vis = expansionVisuals[areaId]
	if not vis then
		return
	end
	if vis.LockSign then
		vis.LockSign:Destroy()
		vis.LockSign = nil
	end
	if vis.Weeds then
		vis.Weeds:Destroy()
		vis.Weeds = nil
	end
	for _, plot in ipairs(vis.Plots) do
		plot:SetAttribute("Unlocked", true)
		local soil = plot:FindFirstChild("Soil")
		if soil and soil:IsA("BasePart") then
			soil.Color = Color3.fromRGB(148, 118, 86)
			for _, promptName in ipairs({ "FarmPrompt", "InspectPrompt" }) do
				local prompt = soil:FindFirstChild(promptName)
				if prompt and prompt:IsA("ProximityPrompt") then
					prompt.Enabled = true
				end
			end
		end
	end
end

function GhibliMapBuilder.SetFestivalMode(enabled: boolean)
	for _, part in ipairs(festivalDecorParts) do
		part.Transparency = if enabled then 0 else 1
		local light = part:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = enabled
		end
	end
	GhibliMapBuilder.SetLanternsEnabled(enabled)
end

function GhibliMapBuilder.RestoreCleanHutVisuals()
	if hutGrimeFolderRef and hutGrimeFolderRef.Parent then
		hutGrimeFolderRef:Destroy()
		hutGrimeFolderRef = nil
	end
	for _, item in ipairs(hutRestorableVisuals) do
		if item.Part and item.Part.Parent then
			item.Part.Color = item.CleanColor
			if item.CleanTransparency ~= nil then
				item.Part.Transparency = item.CleanTransparency
			end
		end
	end
	for _, li in ipairs(hutRestorableLights) do
		if li.Light and li.Light.Parent then
			li.Light.Brightness = li.CleanBrightness
		end
	end
end

-- Tempat pemain muncul saat melanjutkan permainan
function GhibliMapBuilder.GetHutSpawnCFrame(): CFrame?
	return hutSpawnCFrame
end

function GhibliMapBuilder.GetPlotModels(): { Model }
	return allPlotModels
end

function GhibliMapBuilder.GetPrompts()
	return interactivePrompts
end

return GhibliMapBuilder
