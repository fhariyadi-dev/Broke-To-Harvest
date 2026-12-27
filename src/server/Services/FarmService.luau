--!strict
-- ServerScriptService/Services/FarmService.luau
-- Sistem bertanam lengkap: Cangkul -> Tanam Bibit -> Pupuk -> Siram -> Tumbuh 4 Tahap 3D
-- -> Tantangan Hama/Bakteri/Jamur (dengan notifikasi edukatif) -> Obati -> Panen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local DiseaseConfig = require(ReplicatedStorage.Configs.DiseaseConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)
local SoilConfig = require(ReplicatedStorage.Configs.SoilConfig)
local CustomAssetService = require(script.Parent:WaitForChild("CustomAssetService"))
local ToolVisualService = require(script.Parent:WaitForChild("ToolVisualService"))

local FarmService = {}

type PlotState = {
	PlotId: string,
	AreaId: string,
	Model: Model,
	Soil: BasePart,
	Prompt: ProximityPrompt,
	State: string, -- "Kosong" | "Dicangkul" | "Tumbuh" | "Terserang" | "SiapPanen"
	CropId: string?,
	OwnerUserId: number?,
	Watered: boolean,
	Fertilized: boolean,
	Progress: number, -- 0 sampai 1
	VisualStage: number, -- 0 sampai 4
	DiseaseId: string?,
	PlantVisual: Model?,
	Health: number,
	DiseaseLabel: TextLabel?,
	-- Tanah: tetap ada walau petak sudah kosong
	Fertility: number, -- 10 sampai 100
	LastCropId: string?,
	Streak: number, -- berapa kali berturut-turut ditanami keluarga yang sama (0 = belum mengulang)
	Rotated: boolean, -- tanaman sekarang beda keluarga dengan sebelumnya
	-- Pencegahan
	Symptom: string?, -- gejala awal; belum menjadi serangan penuh
	SymptomTicks: number,
	SickTicks: number,
	Cleaned: boolean,
	Inspected: boolean,
}

local plotsById: { [string]: PlotState } = {}
local playerSelection: { [number]: { Tool: string, SeedId: string, CureId: string } } = {}

local DataServiceRef: any = nil
local EnergyServiceRef: any = nil
local WeatherServiceRef: any = nil
local QuestCallback: ((Player, string, number) -> ())? = nil
local remotesRef: Folder? = nil

local COLOR_SOIL_DRY = Color3.fromRGB(148, 118, 86)
local COLOR_SOIL_TILLED = Color3.fromRGB(122, 90, 58)
local COLOR_SOIL_WET = Color3.fromRGB(82, 58, 38)

local SYMPTOM_TICKS = 8 -- 8 x 2 detik: waktu untuk menangani gejala sebelum menjadi serangan penuh
local SPREAD_AFTER_TICKS = 5 -- tanaman sakit baru menular setelah 10 detik dibiarkan
local SPREAD_CHANCE = 0.02
local SPREAD_RADIUS = 19
local INSPECT_DISTANCE = 30

-- Tanah subur berwarna lebih gelap, tanah miskin hara lebih pucat
local function soilColor(plot: PlotState): Color3
	local base = if plot.State == "Kosong" then COLOR_SOIL_DRY elseif plot.Watered then COLOR_SOIL_WET else COLOR_SOIL_TILLED
	local f = 1.22 - 0.0032 * plot.Fertility
	return Color3.new(math.min(1, base.R * f), math.min(1, base.G * f), math.min(1, base.B * f))
end

local function clearCrop(plot: PlotState)
	plot.State = "Kosong"
	plot.CropId = nil
	plot.Watered = false
	plot.Fertilized = false
	plot.Progress = 0
	plot.VisualStage = 0
	plot.DiseaseId = nil
	plot.Health = 100
	plot.Rotated = false
	plot.Symptom = nil
	plot.SymptomTicks = 0
	plot.SickTicks = 0
	plot.Cleaned = false
	plot.Inspected = false
end

local function changeFertility(plot: PlotState, delta: number)
	plot.Fertility = math.clamp(plot.Fertility + delta, SoilConfig.MIN, SoilConfig.MAX)
end

local function getSelection(player: Player)
	local sel = playerSelection[player.UserId]
	if not sel then
		sel = {
			Tool = "Cangkul",
			SeedId = "Tomat",
			CureId = "PestisidaNabati",
		}
		playerSelection[player.UserId] = sel
	end
	return sel
end

local function clearPlantVisual(plot: PlotState)
	if plot.PlantVisual then
		plot.PlantVisual:Destroy()
		plot.DiseaseLabel = nil
		plot.PlantVisual = nil
	end
end

local function makePlantPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.LeafyGrass
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Daun / kelopak / buah organik 3D halus memakai SpecialMesh Sphere yang dipipihkan & dilengkungkan (bukan segitiga kotak!)
local function makeOrganicMeshPart(
	parent: Instance,
	name: string,
	scaleVec: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	reflectance: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.LeafyGrass
	if reflectance then
		p.Reflectance = reflectance
	end
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Scale = scaleVec
	sm.Parent = p
	p.Parent = parent
	return p
end

-- Rumpun daun majemuk 3 helai organik 3D (compound leaflet cluster) untuk tomat, cabai, & stroberi
local function addLeafCluster(parent: Instance, origin: Vector3, yawRad: number, pitchDeg: number, length: number, width: number, colMain: Color3, colTip: Color3)
	local baseCF = CFrame.new(origin) * CFrame.Angles(0, yawRad, 0) * CFrame.Angles(math.rad(pitchDeg), 0, 0)
	-- Tangkai daun halus
	makePlantPart(parent, "Petiole", Vector3.new(0.06, 0.06, length * 0.6), baseCF * CFrame.new(0, 0, -length * 0.3), colMain, Enum.Material.Grass)
	-- Daun ujung utama (oval organik halus)
	makeOrganicMeshPart(parent, "LeafTip", Vector3.new(width, 0.07, length * 0.85), baseCF * CFrame.new(0, 0.02, -length * 0.85) * CFrame.Angles(math.rad(-12), 0, 0), colTip, Enum.Material.LeafyGrass)
	-- Sepasang anak daun kiri & kanan
	for _, side in ipairs({ -1, 1 }) do
		makeOrganicMeshPart(
			parent,
			"LeafSide",
			Vector3.new(width * 0.78, 0.06, length * 0.62),
			baseCF * CFrame.new(side * width * 0.48, 0.01, -length * 0.45) * CFrame.Angles(math.rad(-8), math.rad(side * 42), 0),
			colMain,
			Enum.Material.LeafyGrass
		)
	end
end

-- Bangun visual 3D tanaman REALISTIS per spesies (mendukung Custom 3D Asset dari ServerStorage/CustomAssets + 3D SpecialMesh organik!)
local function renderPlantVisual(plot: PlotState)
	clearPlantVisual(plot)
	if not plot.CropId or plot.VisualStage <= 0 then
		return
	end

	local crop = CropConfig.Crops[plot.CropId]
	if not crop then
		return
	end

	local vis = Instance.new("Model")
	vis.Name = "PlantVisual"
	vis.Parent = plot.Model

	local basePos = plot.Soil.Position + Vector3.new(0, plot.Soil.Size.Y / 2, 0)
	local leafColor = crop.LeafColor
	local leafDark = Color3.new(leafColor.R * 0.76, leafColor.G * 0.80, leafColor.B * 0.74)
	local leafLight = Color3.new(
		math.min(1, leafColor.R * 1.16),
		math.min(1, leafColor.G * 1.14),
		math.min(1, leafColor.B * 1.05)
	)
	local diseaseCfg = if plot.DiseaseId then DiseaseConfig.Diseases[plot.DiseaseId] else nil
	if diseaseCfg then
		leafColor = diseaseCfg.TintColor
		leafDark = Color3.new(leafColor.R * 0.78, leafColor.G * 0.78, leafColor.B * 0.78)
		leafLight = leafColor
	elseif plot.Symptom and DiseaseConfig.Diseases[plot.Symptom] then
		-- Gejala awal: baru ujung-ujung daun yang berubah warna, jadi perlu diperhatikan
		local tint = DiseaseConfig.Diseases[plot.Symptom].TintColor
		leafLight = Color3.new(leafLight.R * 0.3 + tint.R * 0.7, leafLight.G * 0.3 + tint.G * 0.7, leafLight.B * 0.3 + tint.B * 0.7)
	end

	local stage = plot.VisualStage
	local cropId = plot.CropId
	local droopBias = if diseaseCfg then 20 else 0

	-- 4 rumpun tanaman alami di dalam 1 petak
	local offsets = {
		{ Vector3.new(-1.7, 0, -1.7), 18 },
		{ Vector3.new(1.7, 0, -1.65), 112 },
		{ Vector3.new(-1.65, 0, 1.7), 208 },
		{ Vector3.new(1.7, 0, 1.7), 302 },
	}

	-- Cek apakah ada Model 3D Custom untuk tanaman ini di ServerStorage/CustomAssets/Tanaman_<CropId>
	local customSlotName = "Tanaman_" .. cropId
	local hasCustomCrop = CustomAssetService.HasSlot(customSlotName)
	local stageScaleH = ({ 1.1, 2.0, 2.9, 3.8 })[math.clamp(stage, 1, 4)]

	for idx, entry in ipairs(offsets) do
		local pBase = basePos + entry[1]
		local yaw0 = math.rad(entry[2])

		-- Gundukan tanah subur 3D di pangkal tiap rumpun
		makeOrganicMeshPart(
			vis,
			"SoilMound",
			Vector3.new(1.45, 0.34, 1.45),
			CFrame.new(pBase + Vector3.new(0, 0.04, 0)),
			if plot.Watered then Color3.fromRGB(74, 52, 34) else Color3.fromRGB(108, 78, 50),
			Enum.Material.Ground
		)

		if hasCustomCrop then
			local customClone = CustomAssetService.CloneSlot(customSlotName, stageScaleH, true)
			if customClone then
				customClone:PivotTo(CFrame.new(pBase) * CFrame.Angles(0, yaw0, 0))
				local boxCF, boxSize = customClone:GetBoundingBox()
				local bottomY = boxCF.Position.Y - boxSize.Y / 2
				customClone:PivotTo(customClone:GetPivot() + Vector3.new(0, pBase.Y - bottomY, 0))
				if diseaseCfg then
					for _, d in ipairs(customClone:GetDescendants()) do
						if d:IsA("BasePart") then
							d.Color = diseaseCfg.TintColor
						end
					end
				end
				customClone.Parent = vis
				continue
			end
		end

		if stage == 1 then
			-- TAHAP 1: Tunas kecambah organik 3D (batang lentur + 2 helai daun kotiledon oval)
			makePlantPart(vis, "SproutStem", Vector3.new(0.10, 0.58, 0.10), CFrame.new(pBase + Vector3.new(0, 0.28, 0)), leafDark, Enum.Material.Grass, Enum.PartType.Cylinder)
			for _, side in ipairs({ -1, 1 }) do
				makeOrganicMeshPart(
					vis,
					"Cotyledon",
					Vector3.new(0.32, 0.07, 0.56),
					CFrame.new(pBase + Vector3.new(0, 0.54, 0))
						* CFrame.Angles(0, yaw0 + (if side == 1 then 0 else math.pi), 0)
						* CFrame.new(0, 0, -0.26)
						* CFrame.Angles(math.rad(-22 - droopBias), 0, 0),
					leafLight,
					Enum.Material.LeafyGrass
				)
			end
		elseif cropId == "Jagung" then
			-- JAGUNG MANIS 3D: Batang beruas silindris, daun melengkung 2-segmen, tongkol emas berklobot, & rumbai!
			local stalkH = 1.6 + stage * 0.92
			makePlantPart(
				vis,
				"CornStalk",
				Vector3.new(stalkH, 0.28, 0.28),
				CFrame.new(pBase + Vector3.new(0, stalkH / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				leafDark,
				Enum.Material.Grass,
				Enum.PartType.Cylinder
			)
			local leafPairs = stage + 2
			for l = 1, leafPairs do
				local ang = yaw0 + math.rad(l * 118)
				local y = 0.55 + (l / (leafPairs + 1)) * (stalkH - 0.5)
				local len = 1.0 + stage * 0.22
				local seg1CF = CFrame.new(pBase + Vector3.new(0, y, 0)) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(16 - droopBias * 0.5), 0, 0)
				makeOrganicMeshPart(vis, "CornLeafBase", Vector3.new(0.28, 0.06, len * 0.72), seg1CF * CFrame.new(0, 0, -len * 0.35), leafColor, Enum.Material.LeafyGrass)
				makeOrganicMeshPart(vis, "CornLeafTip", Vector3.new(0.22, 0.05, len * 0.72), seg1CF * CFrame.new(0, -0.14, -len * 0.88) * CFrame.Angles(math.rad(-42 - droopBias), 0, 0), leafLight, Enum.Material.LeafyGrass)
			end
			if stage >= 3 then
				for t = 1, 4 do
					local tAng = yaw0 + math.rad(t * 90)
					makeOrganicMeshPart(
						vis,
						"CornTassel",
						Vector3.new(0.12, 0.78, 0.12),
						CFrame.new(pBase + Vector3.new(0, stalkH + 0.35, 0)) * CFrame.Angles(0, tAng, 0) * CFrame.Angles(math.rad(22), 0, 0),
						Color3.fromRGB(228, 198, 102),
						Enum.Material.Grass
					)
				end
			end
			if stage >= 4 and not diseaseCfg then
				for c = 1, 2 do
					local cAng = yaw0 + math.rad(c * 170)
					local cY = stalkH * (0.48 + c * 0.14)
					local cobCF = CFrame.new(pBase + Vector3.new(0, cY, 0)) * CFrame.Angles(0, cAng, 0) * CFrame.new(0, 0, -0.34) * CFrame.Angles(math.rad(-26), 0, 0)
					makeOrganicMeshPart(vis, "CornCob", Vector3.new(0.42, 1.05, 0.42), cobCF, crop.FruitColor, Enum.Material.Cobblestone)
					makeOrganicMeshPart(vis, "CornHuskL", Vector3.new(0.32, 0.82, 0.12), cobCF * CFrame.new(-0.18, -0.12, 0.14) * CFrame.Angles(0, 0, math.rad(14)), leafDark, Enum.Material.LeafyGrass)
					makeOrganicMeshPart(vis, "CornHuskR", Vector3.new(0.32, 0.82, 0.12), cobCF * CFrame.new(0.18, -0.12, 0.14) * CFrame.Angles(0, 0, math.rad(-14)), leafColor, Enum.Material.LeafyGrass)
				end
			end
		elseif cropId == "Padi" then
			-- PADI ORGANIK 3D: Rumpun daun ramping melengkung 2-segmen + malai bulir padi emas merunduk!
			local bladeCount = 7 + stage * 2
			local bladeH = 1.15 + stage * 0.56
			for b = 1, bladeCount do
				local ang = yaw0 + math.rad((b / bladeCount) * 360)
				local tilt = math.rad(18 + (b % 3) * 10 + droopBias)
				makeOrganicMeshPart(
					vis,
					"RiceBlade",
					Vector3.new(0.14, bladeH, 0.05),
					CFrame.new(pBase + Vector3.new(0, bladeH * 0.42, 0)) * CFrame.Angles(0, ang, 0) * CFrame.Angles(tilt, 0, 0),
					if b % 2 == 0 then leafColor else leafLight,
					Enum.Material.Grass
				)
			end
			if stage >= 3 then
				local grainCol = if stage >= 4 and not diseaseCfg then crop.FruitColor else Color3.fromRGB(168, 198, 92)
				local panicleCount = if stage >= 4 then 6 else 3
				for g = 1, panicleCount do
					local gAng = yaw0 + math.rad((g / panicleCount) * 360 + 20)
					local archCF = CFrame.new(pBase + Vector3.new(0, bladeH * 0.85, 0)) * CFrame.Angles(0, gAng, 0) * CFrame.new(0, 0, -0.52) * CFrame.Angles(math.rad(62), 0, 0)
					makeOrganicMeshPart(vis, "RicePanicleA", Vector3.new(0.24, 0.68, 0.22), archCF, grainCol, Enum.Material.Grass)
					makeOrganicMeshPart(vis, "RicePanicleB", Vector3.new(0.18, 0.56, 0.18), archCF * CFrame.new(0, -0.45, -0.14) * CFrame.Angles(math.rad(28), 0, 0), grainCol, Enum.Material.Grass)
				end
			end
		elseif cropId == "Stroberi" then
			-- STROBERI DESA 3D: Roset daun trifoliat rimbun organik, bunga putih berkelopak, & buah stroberi mengkilap!
			local clusterCount = 3 + stage
			for cl = 1, clusterCount do
				local ang = yaw0 + math.rad((cl / clusterCount) * 360)
				local colA = if cl % 2 == 0 then leafColor else leafDark
				addLeafCluster(vis, pBase + Vector3.new(0, 0.25, 0), ang, -18 - droopBias * 0.5, 0.82 + stage * 0.14, 0.58 + stage * 0.08, colA, leafLight)
			end
			if stage >= 3 and not diseaseCfg then
				for fl = 1, 3 do
					local fAng = yaw0 + math.rad(fl * 120 + 25)
					local fPos = pBase + Vector3.new(math.cos(fAng) * 0.55, 0.68, math.sin(fAng) * 0.55)
					makeOrganicMeshPart(vis, "StrawberryFlower", Vector3.new(0.32, 0.09, 0.32), CFrame.new(fPos), Color3.fromRGB(255, 252, 246), Enum.Material.SmoothPlastic)
					makeOrganicMeshPart(vis, "FlowerCenter", Vector3.new(0.14, 0.12, 0.14), CFrame.new(fPos + Vector3.new(0, 0.03, 0)), Color3.fromRGB(252, 212, 62), Enum.Material.SmoothPlastic)
				end
			end
			if stage >= 4 and not diseaseCfg then
				for sb = 1, 4 do
					local sAng = yaw0 + math.rad(sb * 90 + 35)
					local sPos = pBase + Vector3.new(math.cos(sAng) * 0.88, 0.36, math.sin(sAng) * 0.88)
					-- Buah stroberi 3D mengerucut halus (2 segmen ovoid tirus + kelopak hijau!)
					makeOrganicMeshPart(vis, "BerryTop", Vector3.new(0.42, 0.38, 0.42), CFrame.new(sPos + Vector3.new(0, 0.06, 0)), crop.FruitColor, Enum.Material.SmoothPlastic, 0.12)
					makeOrganicMeshPart(vis, "BerryTip", Vector3.new(0.26, 0.34, 0.26), CFrame.new(sPos + Vector3.new(0, -0.14, 0)), crop.FruitColor, Enum.Material.SmoothPlastic, 0.12)
					makeOrganicMeshPart(vis, "BerryCalyx", Vector3.new(0.38, 0.10, 0.38), CFrame.new(sPos + Vector3.new(0, 0.24, 0)), leafDark, Enum.Material.LeafyGrass)
				end
			end
		elseif cropId == "Kubis" then
			-- KUBIS ORGANIK 3D: Roset daun lebar menengadah, daun tengah menangkup, & krop bulat yang memadat saat matang!
			local s = 0.42 + stage * 0.16
			for l = 1, 7 do
				local ang = yaw0 + math.rad((l / 7) * 360)
				makeOrganicMeshPart(
					vis,
					"CabbageOuterLeaf",
					Vector3.new(1.10 * s, 0.14, 1.40 * s),
					CFrame.new(pBase + Vector3.new(0, 0.34 * s + 0.12, 0)) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(20 - droopBias), 0, 0) * CFrame.new(0, 0, -0.74 * s),
					if l % 2 == 0 then leafColor else leafDark,
					Enum.Material.LeafyGrass
				)
			end
			if stage >= 3 then
				for l = 1, 6 do
					local ang = yaw0 + math.rad((l / 6) * 360 + 28)
					makeOrganicMeshPart(
						vis,
						"CabbageMidLeaf",
						Vector3.new(0.92 * s, 0.12, 1.06 * s),
						CFrame.new(pBase + Vector3.new(0, 0.40 * s + 0.12, 0)) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(52 - droopBias), 0, 0) * CFrame.new(0, 0, -0.60 * s),
						leafLight,
						Enum.Material.LeafyGrass
					)
				end
			end
			if stage >= 4 then
				makeOrganicMeshPart(
					vis,
					"CabbageHead",
					Vector3.new(1.16 * s, 1.02 * s, 1.16 * s),
					CFrame.new(pBase + Vector3.new(0, 0.68 * s + 0.12, 0)),
					if diseaseCfg then leafLight else crop.FruitColor,
					Enum.Material.LeafyGrass
				)
			end
		elseif cropId == "Cabai" then
			-- CABAI RAWIT 3D: Semak berkayu bercabang, daun rimbun organik, & buah cabai mengkilap melengkung menggantung!
			local bushH = 0.9 + stage * 0.5
			makePlantPart(vis, "ChiliTrunk", Vector3.new(bushH * 0.65, 0.18, 0.18), CFrame.new(pBase + Vector3.new(0, bushH * 0.32, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(92, 114, 62), Enum.Material.Wood, Enum.PartType.Cylinder)
			for br = 1, 4 do
				local bAng = yaw0 + math.rad(br * 90 + 15)
				local bStart = pBase + Vector3.new(0, bushH * 0.42, 0)
				local bTop = pBase + Vector3.new(math.cos(bAng) * (0.45 + stage * 0.14), bushH * (0.85 + (br % 2) * 0.15), math.sin(bAng) * (0.45 + stage * 0.14))
				local bLen = (bTop - bStart).Magnitude
				makePlantPart(vis, "ChiliBranch", Vector3.new(0.10, 0.10, bLen), CFrame.lookAt(bStart, bTop) * CFrame.new(0, 0, -bLen * 0.5), leafDark, Enum.Material.Wood)
				addLeafCluster(vis, bTop, bAng, -14 - droopBias, 0.72 + stage * 0.1, 0.38, leafColor, leafLight)
				if stage >= 4 and not diseaseCfg then
					local chiliCol = if br == 2 then Color3.fromRGB(246, 124, 34) else crop.FruitColor
					local podBase = bTop + Vector3.new(0, -0.26, 0)
					makeOrganicMeshPart(vis, "ChiliUpper", Vector3.new(0.18, 0.42, 0.18), CFrame.new(podBase) * CFrame.Angles(math.rad(10), bAng, 0), chiliCol, Enum.Material.SmoothPlastic, 0.18)
					makeOrganicMeshPart(vis, "ChiliTip", Vector3.new(0.11, 0.36, 0.11), CFrame.new(podBase + Vector3.new(math.cos(bAng) * 0.05, -0.28, math.sin(bAng) * 0.05)) * CFrame.Angles(math.rad(24), bAng, 0), chiliCol, Enum.Material.SmoothPlastic, 0.18)
				end
			end
		else
			-- TOMAT MERAH 3D: Ajir bambu, batang merambat, daun majemuk 3D rimbun organik, & buah tomat mengkilap berkelopak!
			local vineH = 0.95 + stage * 0.65
			if stage >= 3 then
				makePlantPart(vis, "TomatoStake", Vector3.new(vineH + 0.55, 0.16, 0.16), CFrame.new(pBase + Vector3.new(0.22, (vineH + 0.55) / 2, 0.14)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(168, 134, 82), Enum.Material.Wood, Enum.PartType.Cylinder)
			end
			makePlantPart(vis, "TomatoStem", Vector3.new(vineH, 0.20, 0.20), CFrame.new(pBase + Vector3.new(0, vineH / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)), leafDark, Enum.Material.Grass, Enum.PartType.Cylinder)
			local tiers = stage + 3
			for t = 1, tiers do
				local ang = yaw0 + math.rad(t * 108)
				local ty = 0.42 + (t / (tiers + 1)) * (vineH - 0.25)
				local colA = if t % 2 == 0 then leafColor else leafDark
				addLeafCluster(vis, pBase + Vector3.new(0, ty, 0), ang, -16 - droopBias, 0.78 + stage * 0.12, 0.44, colA, leafLight)
			end
			if stage == 3 and not diseaseCfg then
				for bl = 1, 2 do
					local blAng = yaw0 + math.rad(bl * 165)
					makeOrganicMeshPart(vis, "TomatoBlossom", Vector3.new(0.24, 0.10, 0.24), CFrame.new(pBase + Vector3.new(math.cos(blAng) * 0.48, vineH * 0.72, math.sin(blAng) * 0.48)), Color3.fromRGB(252, 224, 72), Enum.Material.SmoothPlastic)
				end
			end
			if stage >= 4 and not diseaseCfg then
				for f = 1, 3 do
					local fAng = yaw0 + math.rad(f * 120 + idx * 18)
					local fY = vineH * (0.42 + f * 0.16)
					local fPos = pBase + Vector3.new(math.cos(fAng) * 0.58, fY, math.sin(fAng) * 0.58)
					-- Buah tomat 3D mengkilap sedikit pipih + tangkai + kelopak bintang hijau
					makeOrganicMeshPart(vis, "TomatoFruit", Vector3.new(0.62, 0.50, 0.62), CFrame.new(fPos), crop.FruitColor, Enum.Material.SmoothPlastic, 0.16)
					makeOrganicMeshPart(vis, "TomatoCalyxA", Vector3.new(0.36, 0.08, 0.12), CFrame.new(fPos + Vector3.new(0, 0.25, 0)), leafDark, Enum.Material.LeafyGrass)
					makeOrganicMeshPart(vis, "TomatoCalyxB", Vector3.new(0.12, 0.08, 0.36), CFrame.new(fPos + Vector3.new(0, 0.25, 0)), leafDark, Enum.Material.LeafyGrass)
				end
			end
		end
	end

	-- Jika terserang Hama Ulat & ada model 3D Hama di ServerStorage/CustomAssets (mis. Larval Insect / Insect), tampilkan di tanaman!
	if plot.DiseaseId == "UlatBuah" and CustomAssetService.HasSlot("Hama") then
		for h = 1, 2 do
			local pestClone = CustomAssetService.CloneSlot("Hama", 0.95, true)
			if pestClone then
				local pOff = if h == 1 then Vector3.new(-1.2, 1.5, -1.2) else Vector3.new(1.3, 1.2, 1.1)
				pestClone:PivotTo(CFrame.new(basePos + pOff) * CFrame.Angles(0, math.rad(h * 115), 0))
				pestClone.Parent = vis
			end
		end
	end

	-- Efek visual peringatan penyakit / hama
	if diseaseCfg then
		local indicator = Instance.new("Part")
		indicator.Name = "DiseaseAnchor"
		indicator.Anchored = true
		indicator.CanCollide = false
		indicator.Transparency = 1
		indicator.Size = Vector3.new(1, 1, 1)
		indicator.Position = basePos + Vector3.new(0, 3.8, 0)
		indicator.Parent = vis

		local particles = Instance.new("ParticleEmitter")
		particles.Color = ColorSequence.new(diseaseCfg.ParticleColor)
		particles.Size = NumberSequence.new(0.4, 0.15)
		particles.Lifetime = NumberRange.new(0.8, 1.5)
		particles.Rate = 5
		particles.Speed = NumberRange.new(1.5, 3)
		particles.Parent = indicator

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(180, 40)
		bb.StudsOffset = Vector3.new(0, 1.8, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 60
		bb.Parent = indicator

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(178, 48, 42)
		lbl.BackgroundTransparency = 0.1
		lbl.TextColor3 = Color3.fromRGB(255, 248, 240)
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextScaled = true
		lbl.Text = diseaseCfg.DisplayName
		lbl.Parent = bb
		plot.DiseaseLabel = lbl

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl
	elseif plot.Symptom then
		local anchor = Instance.new("Part")
		anchor.Name = "SymptomAnchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.Position = basePos + Vector3.new(0, 3.4, 0)
		anchor.Parent = vis

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(150, 30)
		bb.StudsOffset = Vector3.new(0, 1.2, 0)
		bb.MaxDistance = 42
		bb.Parent = anchor
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(196, 142, 52)
		lbl.BackgroundTransparency = 0.12
		lbl.TextColor3 = Color3.fromRGB(255, 250, 236)
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextScaled = true
		lbl.Text = "Daunnya berubah..."
		lbl.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl
	elseif stage >= 4 then
		-- Tanda siap panen berkilau
		local readyAnchor = Instance.new("Part")
		readyAnchor.Name = "ReadyAnchor"
		readyAnchor.Anchored = true
		readyAnchor.CanCollide = false
		readyAnchor.Transparency = 1
		readyAnchor.Size = Vector3.new(1, 1, 1)
		readyAnchor.Position = basePos + Vector3.new(0, 4.4, 0)
		readyAnchor.Parent = vis

		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 240, 152))
		sparkle.Size = NumberSequence.new(0.3, 0)
		sparkle.Lifetime = NumberRange.new(0.7, 1.2)
		sparkle.Rate = 3
		sparkle.Speed = NumberRange.new(1, 2.5)
		sparkle.Parent = readyAnchor
	end

	plot.PlantVisual = vis
end

local function updatePlotPrompt(plot: PlotState)
	if plot.State == "Kosong" then
		plot.Soil.Color = soilColor(plot)
		plot.Prompt.ObjectText = "Petak Kosong • Kesuburan " .. tostring(math.floor(plot.Fertility)) .. "%"
		plot.Prompt.ActionText = "Cangkul Tanah (Alat #2)"
	elseif plot.State == "Dicangkul" then
		plot.Soil.Color = soilColor(plot)
		plot.Prompt.ObjectText = "Tanah Gembur • Kesuburan " .. tostring(math.floor(plot.Fertility)) .. "%"
		plot.Prompt.ActionText = "Tanam Bibit (Alat #3)"
	elseif plot.State == "Terserang" and plot.DiseaseId then
		local d = DiseaseConfig.Diseases[plot.DiseaseId]
		plot.Prompt.ObjectText = (if d then d.DisplayName else "Sakit")
		plot.Prompt.ActionText = "Periksa & Obati Tanaman (Kesehatan " .. tostring(math.floor(plot.Health)) .. "%)"
	elseif plot.State == "Tumbuh" and plot.CropId then
		local crop = CropConfig.Crops[plot.CropId]
		local pct = math.floor(plot.Progress * 100)
		plot.Soil.Color = soilColor(plot)
		plot.Prompt.ObjectText = (if crop then crop.DisplayName else plot.CropId) .. " (" .. tostring(pct) .. "%)"
		if not plot.Watered then
			plot.Prompt.ActionText = "Siram Tanaman (Alat #1)"
		elseif not plot.Fertilized then
			plot.Prompt.ActionText = "Beri Pupuk Organik (Alat #5) / Tunggu"
		else
			plot.Prompt.ActionText = "Sedang Tumbuh Subur..."
		end
	elseif plot.State == "SiapPanen" and plot.CropId then
		local crop = CropConfig.Crops[plot.CropId]
		plot.Prompt.ObjectText = (if crop then crop.DisplayName else plot.CropId) .. " Siap Panen!"
		plot.Prompt.ActionText = "Panen Hasil Kebun"
	end
end

-- Pilih bibit tersedia secara otomatis bila pilihan saat ini habis
local function resolveSeedToPlant(profile: any, preferredId: string): string?
	if (profile.Seeds[preferredId] or 0) > 0 then
		return preferredId
	end
	for _, cropId in ipairs(CropConfig.Order) do
		if (profile.Seeds[cropId] or 0) > 0 then
			return cropId
		end
	end
	return nil
end

local function getToolLevel(profile: any, toolKey: string): number
	if profile and profile.ToolLevels and type(profile.ToolLevels[toolKey]) == "number" then
		return profile.ToolLevels[toolKey]
	end
	if profile and profile.Upgrades and profile.Upgrades[toolKey] then
		return 2
	end
	return 1
end

local function energyFor(profile: any, base: number, kind: string): number
	if kind == "till" then
		local lv = getToolLevel(profile, "Cangkul")
		if lv >= 3 then
			return math.max(1, math.floor(base * 0.3))
		elseif lv >= 2 then
			return math.max(1, math.floor(base * 0.5))
		end
	elseif kind == "water" then
		local lv = getToolLevel(profile, "Penyiram")
		if lv >= 3 then
			return math.max(1, math.floor(base * 0.3))
		elseif lv >= 2 then
			return math.max(1, math.floor(base * 0.5))
		end
	end
	return base
end

local function refreshDiseaseLabel(plot: PlotState)
	if plot.DiseaseLabel and plot.DiseaseId then
		local d = DiseaseConfig.Diseases[plot.DiseaseId]
		if d then
			plot.DiseaseLabel.Text = d.DisplayName .. " (" .. tostring(math.floor(plot.Health)) .. "%)"
		end
	end
end

local function killPlot(plot: PlotState, reason: string)
	local ownerId = plot.OwnerUserId
	clearPlantVisual(plot)
	clearCrop(plot)
	changeFertility(plot, -6)
	updatePlotPrompt(plot)
	ToolVisualService.FX(plot.Soil.Position, "Fail", "Tanaman mati")
	if ownerId then
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			DataServiceRef.Notify(owner, "Tanaman Mati", reason, "Danger")
		end
	end
end

-- Gejala awal berubah menjadi serangan penuh (butuh obat dari toko)
local function becomeSick(plot: PlotState, diseaseId: string, notify: boolean)
	plot.Symptom = nil
	plot.SymptomTicks = 0
	plot.SickTicks = 0
	plot.DiseaseId = diseaseId
	plot.State = "Terserang"
	plot.Health = 100
	renderPlantVisual(plot)
	updatePlotPrompt(plot)
	local owner = if plot.OwnerUserId then Players:GetPlayerByUserId(plot.OwnerUserId) else nil
	local dCfg = DiseaseConfig.Diseases[diseaseId]
	if owner and dCfg then
		if DataServiceRef.RecordJournalDisease then
			DataServiceRef.RecordJournalDisease(owner, diseaseId, false)
			DataServiceRef.Sync(owner)
		end
		if notify then
			DataServiceRef.Notify(owner, "Tantangan: " .. dCfg.DisplayName, dCfg.AlertMessage, "Danger")
		end
	end
end

local function startSymptom(plot: PlotState, diseaseId: string)
	plot.Symptom = diseaseId
	plot.SymptomTicks = 0
	plot.Inspected = false
	renderPlantVisual(plot)
	updatePlotPrompt(plot)
end

-- Tanaman sakit yang dibiarkan menulari satu tetangga yang rentan
local function trySpread(plot: PlotState, weatherFactor: number)
	local diseaseId = plot.DiseaseId
	if not diseaseId or plot.SickTicks < SPREAD_AFTER_TICKS or math.random() >= SPREAD_CHANCE * weatherFactor then
		return
	end
	local targets: { PlotState } = {}
	for _, other in pairs(plotsById) do
		if
			other ~= plot
			and other.AreaId == plot.AreaId
			and other.State == "Tumbuh"
			and other.CropId
			and not other.Symptom
			and other.Progress > 0.1
			and other.Progress < 0.85
			and (other.Soil.Position - plot.Soil.Position).Magnitude <= SPREAD_RADIUS
		then
			local crop = CropConfig.Crops[other.CropId]
			if crop and table.find(crop.PossibleDiseases, diseaseId) and (not other.Cleaned or math.random() < 0.5) then
				table.insert(targets, other)
			end
		end
	end
	if #targets == 0 then
		return
	end
	local victim = targets[math.random(1, #targets)]
	startSymptom(victim, diseaseId)
	local owner = if victim.OwnerUserId then Players:GetPlayerByUserId(victim.OwnerUserId) else nil
	local dCfg = DiseaseConfig.Diseases[diseaseId]
	if owner and dCfg then
		DataServiceRef.Notify(
			owner,
			"Penyakit Mulai Menular",
			dCfg.DisplayName .. " menyebar ke petak sebelah! Obati atau cabut tanaman yang sakit, lalu periksa tetangganya.",
			"Danger"
		)
	end
end

local function describeCureTarget(cureId: string): string
	for _, d in pairs(DiseaseConfig.Diseases) do
		if d.CureItemId == cureId then
			return d.Category .. " (" .. d.DisplayName .. ")"
		end
	end
	return "penyakit tertentu"
end

local function openDiagnosis(player: Player, plot: PlotState)
	if not remotesRef or not plot.DiseaseId then
		return
	end
	local disease = DiseaseConfig.Diseases[plot.DiseaseId]
	if not disease then
		return
	end
	local diagRemote = remotesRef:FindFirstChild("OpenDiagnosis")
	if not diagRemote or not diagRemote:IsA("RemoteEvent") then
		return
	end

	local profile = DataServiceRef.Get(player)
	local cures = {}
	for itemId, item in pairs(ShopConfig.Items) do
		local itemAny: any = item
		if itemAny.Category == "Obat" then
			table.insert(cures, {
				Id = itemId,
				Name = itemAny.DisplayName,
				Description = itemAny.Description,
				Count = profile.Items[itemId] or 0,
			})
		end
	end
	table.sort(cures, function(a, b)
		return a.Name < b.Name
	end)

	local crop = if plot.CropId then CropConfig.Crops[plot.CropId] else nil
	local diseaseAny: any = disease
	diagRemote:FireClient(player, {
		PlotId = plot.PlotId,
		CropName = if crop then crop.DisplayName else "Tanaman",
		DiseaseName = disease.DisplayName,
		Category = disease.Category,
		Symptom = diseaseAny.Symptom or disease.EducationNote,
		Health = math.floor(plot.Health),
		Cures = cures,
	})
end

local function applyCure(player: Player, plotId: any, cureId: any)
	if type(plotId) ~= "string" or type(cureId) ~= "string" then
		return
	end
	local plot = plotsById[plotId]
	if not plot or plot.State ~= "Terserang" or not plot.DiseaseId then
		return
	end
	local disease = DiseaseConfig.Diseases[plot.DiseaseId]
	local itemsAny: any = ShopConfig.Items
	local cureCfg: any = itemsAny[cureId]
	if not disease or not cureCfg or cureCfg.Category ~= "Obat" then
		return
	end

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") and (hrp.Position - plot.Soil.Position).Magnitude > 45 then
		DataServiceRef.Notify(player, "Terlalu Jauh", "Dekati petak tanaman yang sakit terlebih dahulu.", "Warning")
		return
	end

	local profile = DataServiceRef.Get(player)
	if (profile.Items[cureId] or 0) <= 0 then
		DataServiceRef.Notify(player, "Obat Habis", "Kamu belum punya " .. cureCfg.DisplayName .. ". Beli di Toko Pestisida!", "Warning")
		return
	end
	if not EnergyServiceRef.Consume(player, 5) then
		return
	end

	DataServiceRef.AddCount(profile.Items, cureId, -1)
	ToolVisualService.Swing(player, "Cure")

	if cureId == disease.CureItemId then
		local curedDiseaseId = plot.DiseaseId
		plot.DiseaseId = nil
		plot.SickTicks = 0
		plot.State = "Tumbuh"
		plot.Health = 100
		renderPlantVisual(plot)
		updatePlotPrompt(plot)
		if curedDiseaseId and DataServiceRef.RecordJournalDisease then
			DataServiceRef.RecordJournalDisease(player, curedDiseaseId, true)
		end
		DataServiceRef.AddXP(player, 35)
		DataServiceRef.Sync(player)
		ToolVisualService.FX(plot.Soil.Position, "Cure", "Sembuh! +35 XP")
		DataServiceRef.Notify(
			player,
			"Tanaman Sembuh!",
			"Diagnosa tepat! " .. disease.DisplayName .. " berhasil diatasi dengan " .. disease.CureItemName .. ". " .. disease.EducationNote,
			"Success"
		)
		if QuestCallback then
			QuestCallback(player, "DiseasesCured", 1)
		end
	else
		plot.Health = math.max(0, plot.Health - 20)
		DataServiceRef.Sync(player)
		ToolVisualService.FX(plot.Soil.Position, "Fail", "Salah obat! -20%")
		DataServiceRef.Notify(
			player,
			"Obat Kurang Tepat",
			cureCfg.DisplayName .. " ditujukan untuk " .. describeCureTarget(cureId) .. ", sedangkan tanamanmu terserang " .. disease.DisplayName .. " (" .. disease.Category .. "). Gunakan " .. disease.CureItemName .. ". Kesehatan tanaman -20%.",
			"Education"
		)
		if plot.Health <= 0 then
			killPlot(plot, "Tanaman mati karena salah penanganan penyakit. Pelajari lagi Buku Edukasi!")
		else
			refreshDiseaseLabel(plot)
			updatePlotPrompt(plot)
			openDiagnosis(player, plot)
		end
	end
end

local function handlePlotInteraction(player: Player, plot: PlotState)
	local profile = DataServiceRef.Get(player)
	if not profile.UnlockedAreas[plot.AreaId] then
		DataServiceRef.Notify(player, "Lahan Masih Terkunci", "Buka lahan ini terlebih dahulu lewat papan gembok di depan kebun!", "Warning")
		return
	end

	local sel = getSelection(player)

	-- 1. Cangkul tanah kosong
	if plot.State == "Kosong" then
		if not EnergyServiceRef.Consume(player, energyFor(profile, 4, "till")) then
			return
		end
		plot.State = "Dicangkul"
		ToolVisualService.Swing(player, "Till")
		ToolVisualService.FX(plot.Soil.Position, "Till", "Tanah Gembur!")
		plot.OwnerUserId = player.UserId
		local weatherCfg = WeatherServiceRef.GetWeatherConfig()
		plot.Watered = weatherCfg and weatherCfg.AutoWater or false
		updatePlotPrompt(plot)
		return
	end

	-- 2. Tanam bibit di tanah gembur
	if plot.State == "Dicangkul" then
		local seedId = resolveSeedToPlant(profile, sel.SeedId)
		if not seedId then
			DataServiceRef.Notify(
				player,
				"Bibit Habis!",
				"Kamu belum punya bibit. Kunjungi Toko Bibit di dekat alun-alun untuk membeli bibit & baca cara menanamnya.",
				"Warning"
			)
			return
		end

		local crop = CropConfig.Crops[seedId]
		if not EnergyServiceRef.Consume(player, crop.EnergyCost) then
			return
		end

		DataServiceRef.AddCount(profile.Seeds, seedId, -1)
		plot.State = "Tumbuh"
		plot.CropId = seedId
		plot.OwnerUserId = player.UserId
		plot.Progress = 0.05
		plot.Health = 100
		plot.VisualStage = 1
		plot.Fertilized = false
		plot.DiseaseId = nil
		plot.Symptom = nil
		plot.Cleaned = false
		plot.Inspected = false

		-- Rotasi: bandingkan KELUARGA tanaman dengan yang ditanam sebelumnya di petak ini
		local previousFamily = SoilConfig.FamilyOf(plot.LastCropId)
		local family = SoilConfig.FamilyOf(seedId)
		if previousFamily and previousFamily == family then
			plot.Streak += 1
			plot.Rotated = false
		else
			plot.Streak = 0
			plot.Rotated = previousFamily ~= nil
		end
		plot.LastCropId = seedId

		local weatherCfg = WeatherServiceRef.GetWeatherConfig()
		if weatherCfg and weatherCfg.AutoWater then
			plot.Watered = true
		end

		renderPlantVisual(plot)
		updatePlotPrompt(plot)
		if DataServiceRef.RecordJournalCrop then
			DataServiceRef.RecordJournalCrop(player, seedId, "Planted")
		end
		DataServiceRef.AddXP(player, 18)
		DataServiceRef.Sync(player)

		ToolVisualService.Swing(player, "Plant")
		if QuestCallback then
			QuestCallback(player, "CropsPlanted", 1)
			ToolVisualService.FX(plot.Soil.Position, "Plant", crop.DisplayName .. " • +18 XP")
		end

		-- Info kecocokan cuaca musiman (nilai edukasi!)
		local curWeather = WeatherServiceRef.GetCurrentWeather()
		if crop.PreferredWeather[curWeather] then
			DataServiceRef.Notify(
				player,
				"Bibit " .. crop.DisplayName .. " Ditanam!",
				"Cuaca " .. curWeather .. " sangat cocok! Tanaman akan tumbuh lebih cepat (+30%).",
				"Success"
			)
		else
			DataServiceRef.Notify(
				player,
				"Bibit " .. crop.DisplayName .. " Ditanam",
				"Tips Musiman: " .. crop.DisplayName .. " tumbuh paling optimal saat cuaca " .. crop.SeasonLabel .. ".",
				"Education"
			)
		end

		if plot.Streak > 0 then
			DataServiceRef.Notify(
				player,
				"Petak Ini Butuh Rotasi",
				"Keluarga " .. tostring(family) .. " ditanam " .. tostring(plot.Streak + 1) .. "x berturut-turut. Penyakit lebih mudah datang. Lain kali ganti keluarga tanaman.",
				"Warning"
			)
		elseif plot.Rotated then
			DataServiceRef.Notify(
				player,
				"Rotasi Tanaman Bagus!",
				"Dari " .. tostring(previousFamily) .. " ke " .. tostring(family) .. ": siklus penyakit terputus, risikonya turun 30%.",
				"Success"
			)
		end
		if plot.Fertility < 60 then
			DataServiceRef.Notify(
				player,
				"Tanah " .. SoilConfig.Label(plot.Fertility) .. " (" .. tostring(math.floor(plot.Fertility)) .. "%)",
				"Tanaman akan tumbuh lebih lambat. Beri kompos agar kesuburannya naik +" .. tostring(SoilConfig.COMPOST_GAIN) .. "%.",
				"Warning"
			)
		end
		return
	end

	-- 3. Diagnosa & obati hama / bakteri / penyakit (pemain memilih obat sendiri!)
	if plot.State == "Terserang" and plot.DiseaseId then
		ToolVisualService.Swing(player)
		openDiagnosis(player, plot)
		return
	end

	-- 4. Siram atau beri pupuk saat tumbuh
	if plot.State == "Tumbuh" then
		if not plot.Watered then
			if not EnergyServiceRef.Consume(player, energyFor(profile, 3, "water")) then
				return
			end
			plot.Watered = true
			updatePlotPrompt(plot)
			ToolVisualService.Swing(player, "Water")
			ToolVisualService.FX(plot.Soil.Position, "Water", "Disiram! +8 XP")

			-- Bonus Penyiram Tembaga (Lv.2: +1 petak tetangga) & Penyiram Emas (Lv.3: +3 petak tetangga)!
			local waterLv = getToolLevel(profile, "Penyiram")
			local bonusTargets = if waterLv >= 3 then 3 elseif waterLv >= 2 then 1 else 0
			local extraWatered = 0
			if bonusTargets > 0 then
				local candidates: { { Plot: PlotState, Dist: number } } = {}
				for _, other in pairs(plotsById) do
					if
						other ~= plot
						and other.AreaId == plot.AreaId
						and (other.State == "Tumbuh" or other.State == "Dicangkul")
						and not other.Watered
					then
						local d = (other.Soil.Position - plot.Soil.Position).Magnitude
						if d <= 26 then
							table.insert(candidates, { Plot = other, Dist = d })
						end
					end
				end
				table.sort(candidates, function(a, b)
					return a.Dist < b.Dist
				end)
				for i = 1, math.min(bonusTargets, #candidates) do
					local nb = candidates[i].Plot
					nb.Watered = true
					updatePlotPrompt(nb)
					ToolVisualService.FX(nb.Soil.Position, "Water", "Siram Otomatis!")
					extraWatered += 1
				end
			end

			if extraWatered > 0 then
				DataServiceRef.AddXP(player, 12)
				DataServiceRef.Notify(
					player,
					"Siram Ganda (Lv." .. tostring(waterLv) .. ")",
					"Berhasil menyiram petak ini + " .. tostring(extraWatered) .. " petak tetangga sekaligus!",
					"Success"
				)
			else
				DataServiceRef.AddXP(player, 8)
				DataServiceRef.Notify(player, "Tanaman Disiram", "Tanah kini lembap dan tanaman mulai menyerap nutrisi.", "Info")
			end
			return
		elseif not plot.Fertilized and (profile.Items.PupukOrganik or 0) > 0 then
			if not EnergyServiceRef.Consume(player, 3) then
				return
			end
			DataServiceRef.AddCount(profile.Items, "PupukOrganik", -1)
			plot.Fertilized = true
			changeFertility(plot, SoilConfig.COMPOST_GAIN)
			updatePlotPrompt(plot)
			DataServiceRef.Sync(player)
			ToolVisualService.Swing(player, "Fertilize")
			ToolVisualService.FX(plot.Soil.Position, "Fertilize", "Pupuk Organik (+35%)")
			DataServiceRef.Notify(player, "Pupuk Organik Diberikan!", "Pertumbuhan tanaman meningkat +35%. Kesuburan tanah kini " .. tostring(math.floor(plot.Fertility)) .. "%.", "Success")
			return
		else
			DataServiceRef.Notify(player, "Sedang Tumbuh", "Tanaman sudah disiram! Tunggu hingga matang untuk dipanen.", "Info")
			return
		end
	end

	-- 5. Panen tanaman matang (Kualitas Unggul +25% bila dipupuk organik & sehat!)
	if plot.State == "SiapPanen" and plot.CropId then
		local cropId = plot.CropId
		local crop = CropConfig.Crops[cropId]
		local isPremium = plot.Fertilized and (plot.Health >= 90)
		local targetBucket = if isPremium then "PremiumHarvests" else "Harvests"
		if not DataServiceRef.CanStoreItem(player, targetBucket, cropId) then
			return
		end
		if not EnergyServiceRef.Consume(player, 5) then
			return
		end
		profile.PremiumHarvests = profile.PremiumHarvests or {}

		if isPremium then
			DataServiceRef.AddCount(profile.PremiumHarvests, cropId, 1)
			ToolVisualService.Swing(player, "Harvest")
			ToolVisualService.FX(plot.Soil.Position, "Harvest", "+1 " .. (if crop then crop.DisplayName else cropId) .. " Unggul • +45 XP")
		else
			DataServiceRef.AddCount(profile.Harvests, cropId, 1)
			ToolVisualService.Swing(player, "Harvest")
			ToolVisualService.FX(plot.Soil.Position, "Harvest", "+1 " .. (if crop then crop.DisplayName else cropId) .. " • +32 XP")
		end

		-- Reset petak ke kosong
		clearPlantVisual(plot)
		clearCrop(plot)
		-- Hasil panen membawa pergi unsur hara dari tanah
		changeFertility(plot, -(if SoilConfig.Crops[cropId] then SoilConfig.Crops[cropId].Use else 16))
		local soilNote = " Kesuburan tanah kini " .. tostring(math.floor(plot.Fertility)) .. "%."
		if DataServiceRef.RecordJournalCrop then
			DataServiceRef.RecordJournalCrop(player, cropId, "Harvested")
		end
		DataServiceRef.AddXP(player, if isPremium then 45 else 32)
		updatePlotPrompt(plot)
		DataServiceRef.Sync(player)

		if isPremium then
			DataServiceRef.Notify(
				player,
				"Panen Kualitas Unggul! (+25%)",
				"Berkat Pupuk Organik & perawatan sehat, kamu memanen 1x " .. (if crop then crop.DisplayName else cropId) .. " Unggul! Harga jual +25%." .. soilNote,
				"Success"
			)
		else
			DataServiceRef.Notify(
				player,
				"Panen Berhasil!",
				"Kamu memanen 1x " .. (if crop then crop.DisplayName else cropId) .. "! Tips: beri Pupuk Organik untuk Kualitas Unggul (+25%)." .. soilNote,
				"Success"
			)
		end

		if QuestCallback then
			QuestCallback(player, "CropsHarvested", 1)
		end
	end
end

-- === PERIKSA PETAK: kondisi tanah, saran rotasi, gejala awal, & tindakan pencegahan ===
-- Penanganan gejala awal. Ulat dan bercak ringan bisa ditangani tanpa obat; layu bakteri tidak,
-- karena bakterinya sudah ada di dalam batang.
local EARLY_ACTIONS: { [string]: { Label: string, Desc: string, Done: string, Item: string? } } = {
	UlatBuah = {
		Label = "Ambil Ulatnya",
		Desc = "Ulatnya masih sedikit, cukup diambil dengan tangan. Tidak butuh obat.",
		Done = "Ulat diambil sebelum sempat berkembang biak. Rajin memeriksa daun menghemat pestisida!",
	},
	JamurDaun = {
		Label = "Pangkas Daun Bercak",
		Desc = "Buang daun yang berbercak supaya jamurnya tidak menyebar. Tidak butuh obat.",
		Done = "Daun berbercak dibuang jauh dari kebun, jadi sporanya tidak menyebar ke tanaman lain.",
	},
	LayuBakteri = {
		Label = "Kocor Bakterisida Hayati",
		Desc = "Butuh 1 Bakterisida Hayati. Hanya mempan selagi gejalanya masih awal.",
		Done = "Bakteri baik menekan bakteri layu selagi masih awal. Kalau sudah parah, di lapangan tanaman biasanya harus dicabut.",
		Item = "Bakterisida",
	},
}

local function suggestRotation(cropId: string): string
	local family = SoilConfig.FamilyOf(cropId)
	local names: { string } = {}
	for _, id in ipairs(CropConfig.Order) do
		if SoilConfig.FamilyOf(id) ~= family then
			table.insert(names, CropConfig.Crops[id].DisplayName)
		end
	end
	return table.concat(names, ", ")
end

local function canReachPlot(player: Player, plot: PlotState): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return hrp ~= nil and hrp:IsA("BasePart") and (hrp.Position - plot.Soil.Position).Magnitude <= INSPECT_DISTANCE
end

function FarmService.Inspect(player: Player, plotId: string)
	local plot = plotsById[plotId]
	local remote = if remotesRef then remotesRef:FindFirstChild("OpenPlotInspect") else nil
	if not plot or not remote or not remote:IsA("RemoteEvent") or not canReachPlot(player, plot) then
		return
	end
	local profile = DataServiceRef.Get(player)
	if not profile.UnlockedAreas[plot.AreaId] then
		return
	end

	local crop = if plot.CropId then CropConfig.Crops[plot.CropId] else nil
	local compost = profile.Items.PupukOrganik or 0
	local actions: { any } = {}
	local leafTitle, leafText, leafKind = "Belum ada tanaman", "Tidak ada daun yang bisa diperiksa di petak ini.", "Netral"

	if plot.State == "Tumbuh" and plot.Symptom then
		local d: any = DiseaseConfig.Diseases[plot.Symptom]
		local early = EARLY_ACTIONS[plot.Symptom]
		leafTitle = "Gejala awal: " .. d.DisplayName
		leafText = d.Symptom .. " Tangani sekarang sebelum menjadi serangan penuh!"
		leafKind = "Bahaya"
		local stock = if early.Item then (profile.Items[early.Item] or 0) else 1
		table.insert(actions, {
			Id = "TreatEarly",
			Label = early.Label,
			Desc = early.Desc .. (if early.Item then " (Stok: " .. tostring(stock) .. ")" else ""),
			Enabled = stock > 0,
		})
	elseif plot.State == "Terserang" and plot.DiseaseId then
		local d: any = DiseaseConfig.Diseases[plot.DiseaseId]
		leafTitle = d.DisplayName .. " (kesehatan " .. tostring(math.floor(plot.Health)) .. "%)"
		leafText = d.Symptom .. " Bila dibiarkan bisa menular ke petak sebelah."
		leafKind = "Bahaya"
		table.insert(actions, { Id = "Diagnose", Label = "Pilih Obat", Desc = "Buka diagnosa dan pilih obat yang tepat.", Enabled = true })
	elseif plot.State == "Tumbuh" then
		leafTitle = "Daun sehat"
		leafText = if plot.Cleaned
			then "Gulma dan daun tua sudah dibersihkan. Risiko penyakit tinggal setengahnya."
			else "Tidak ada lubang atau bercak. Bersihkan gulma dan daun tua supaya tetap sehat."
		leafKind = "Sehat"
		if not plot.Cleaned then
			table.insert(actions, { Id = "Clean", Label = "Bersihkan Gulma", Desc = "Memotong risiko penyakit menjadi setengah untuk tanaman ini.", Enabled = true })
		end
	elseif plot.State == "SiapPanen" then
		leafTitle, leafText, leafKind = "Siap dipanen", "Tanaman sudah matang dan sehat.", "Sehat"
	end

	if plot.State ~= "SiapPanen" and plot.State ~= "Terserang" and plot.Fertility < SoilConfig.MAX and not plot.Fertilized then
		table.insert(actions, {
			Id = "Compost",
			Label = "Beri Kompos",
			Desc = "Kesuburan +" .. tostring(SoilConfig.COMPOST_GAIN) .. "%" .. (if plot.State == "Tumbuh" then " dan tumbuh +35%" else "") .. ". (Stok: " .. tostring(compost) .. ")",
			Enabled = compost > 0,
		})
	end
	if plot.State == "Tumbuh" or plot.State == "Terserang" then
		table.insert(actions, {
			Id = "Uproot",
			Label = "Cabut Tanaman",
			Desc = if plot.State == "Terserang" then "Memutus penularan. Bibitnya hilang, tapi petak lain selamat." else "Kosongkan petak. Bibitnya tidak kembali.",
			Enabled = true,
			Confirm = true,
		})
	end

	local rotation = "Belum ada riwayat tanam. Bebas menanam apa saja."
	if plot.LastCropId then
		local lastCrop = CropConfig.Crops[plot.LastCropId]
		rotation = (if crop then "Sedang ditanami: " else "Terakhir ditanami: ") .. lastCrop.DisplayName .. " (keluarga " .. tostring(SoilConfig.FamilyOf(plot.LastCropId)) .. ")"
			.. (if plot.Streak > 0 then ", sudah " .. tostring(plot.Streak + 1) .. "x berturut-turut" else "")
			.. ".\nSaran berikutnya: " .. suggestRotation(plot.LastCropId) .. "."
	end

	-- Kebiasaan memeriksa daun dihargai sekali untuk setiap keadaan tanaman
	if plot.State == "Tumbuh" and not plot.Inspected then
		plot.Inspected = true
		profile.Stats.LeafChecks = (profile.Stats.LeafChecks or 0) + 1
		DataServiceRef.AddXP(player, 5)
	end

	remote:FireClient(player, {
		PlotId = plot.PlotId,
		CropName = if crop then crop.DisplayName else nil,
		Progress = math.floor(plot.Progress * 100),
		Fertility = math.floor(plot.Fertility),
		FertilityLabel = SoilConfig.Label(plot.Fertility),
		Rotation = rotation,
		LeafTitle = leafTitle,
		LeafText = leafText,
		LeafKind = leafKind,
		Actions = actions,
	})
end

-- Laporan mikroskop Laboratorium Tua: semua tanaman pemain yang bergejala atau sakit, beserta penanganannya
function FarmService.GetLabReport(player: Player): any
	local profile = DataServiceRef.Get(player)
	local growing, early, sick = 0, 0, 0
	local found: { [string]: { Early: { string }, Sick: { string } } } = {}
	local ids: { string } = {}
	for id in pairs(plotsById) do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local na, nb = tonumber(string.match(a, "%d+$")) or 0, tonumber(string.match(b, "%d+$")) or 0
		return if na == nb then a < b else na < nb
	end)
	local areaNames: { [string]: string } = { KebunTerbengkalai = "Kebun Terbengkalai", AreaEkspansi = "Area Ekspansi" }
	for _, id in ipairs(ids) do
		local plot = plotsById[id]
		local crop = if plot.CropId then CropConfig.Crops[plot.CropId] else nil
		if crop and plot.OwnerUserId == player.UserId then
			growing += 1
			local diseaseId = plot.DiseaseId or plot.Symptom
			if diseaseId and DiseaseConfig.Diseases[diseaseId] then
				local entry = found[diseaseId] or { Early = {}, Sick = {} }
				found[diseaseId] = entry
				local place = crop.DisplayName .. " (petak " .. (string.match(id, "%d+$") or "?") .. (if areaNames[plot.AreaId] then ", " .. areaNames[plot.AreaId] else "") .. ")"
				if plot.DiseaseId then
					sick += 1
					table.insert(entry.Sick, place)
				else
					early += 1
					table.insert(entry.Early, place)
				end
			end
		end
	end

	local sections: { any } = {}
	local healthy = early + sick == 0
	if healthy then
		table.insert(sections, {
			"Hasil sampel",
			if growing > 0 then "Tidak ada hama, bakteri, atau jamur pada tanamanmu. Tetap periksa daun secara rutin." else "Belum ada tanaman di ladangmu. Kembalilah setelah kamu menanam.",
		})
	end
	for _, diseaseId in ipairs({ "UlatBuah", "LayuBakteri", "JamurDaun" }) do
		local d: any = DiseaseConfig.Diseases[diseaseId]
		local entry = found[diseaseId]
		if entry then
			local lines: { string } = {}
			if #entry.Sick > 0 then
				table.insert(lines, "Sudah sakit: " .. table.concat(entry.Sick, ", ") .. ".")
			end
			if #entry.Early > 0 then
				table.insert(lines, "Gejala awal: " .. table.concat(entry.Early, ", ") .. ".")
			end
			local stock = profile.Items[d.CureItemId] or 0
			table.insert(lines, "Obat: " .. d.CureItemName .. " (stok " .. tostring(stock) .. ")." .. (if stock == 0 then " Beli di Toko Obat Tanaman." else ""))
			table.insert(lines, d.EducationNote)
			table.insert(sections, { d.DisplayName, table.concat(lines, "\n") })
		elseif healthy then
			table.insert(sections, { "Kenali: " .. d.DisplayName, d.Symptom .. " Obat: " .. d.CureItemName .. "." })
		end
	end
	return {
		Title = "Laboratorium Tua",
		Subtitle = "Hasil pemeriksaan mikroskop",
		Readings = {
			{ "Tanaman", tostring(growing) },
			{ "Gejala awal", tostring(early) },
			{ "Sakit", tostring(sick) },
		},
		Sections = sections,
	}
end

function FarmService.PlotAction(player: Player, plotId: string, action: string)
	local plot = plotsById[plotId]
	if not plot then
		return
	end
	local profile = DataServiceRef.Get(player)
	if not profile.UnlockedAreas[plot.AreaId] then
		return
	end
	if not canReachPlot(player, plot) then
		DataServiceRef.Notify(player, "Terlalu Jauh", "Dekati petaknya terlebih dahulu.", "Warning")
		return
	end

	if action == "Diagnose" then
		if plot.State == "Terserang" then
			openDiagnosis(player, plot)
		end
	elseif action == "Compost" then
		if plot.State == "SiapPanen" or plot.State == "Terserang" or plot.Fertilized or plot.Fertility >= SoilConfig.MAX then
			return
		end
		if (profile.Items.PupukOrganik or 0) <= 0 then
			DataServiceRef.Notify(player, "Kompos Habis", "Ambil gratis di kandang ternak atau beli di Toko Peralatan.", "Warning")
			return
		end
		if not EnergyServiceRef.Consume(player, 3) then
			return
		end
		DataServiceRef.AddCount(profile.Items, "PupukOrganik", -1)
		plot.OwnerUserId = player.UserId
		if plot.State == "Tumbuh" then
			plot.Fertilized = true
		end
		changeFertility(plot, SoilConfig.COMPOST_GAIN)
		updatePlotPrompt(plot)
		DataServiceRef.Sync(player)
		ToolVisualService.Swing(player, "Fertilize")
		ToolVisualService.FX(plot.Soil.Position, "Fertilize", "Kesuburan " .. tostring(math.floor(plot.Fertility)) .. "%")
	elseif action == "Clean" then
		if plot.State ~= "Tumbuh" or plot.Cleaned or plot.Symptom or not EnergyServiceRef.Consume(player, 2) then
			return
		end
		plot.Cleaned = true
		DataServiceRef.AddXP(player, 8)
		ToolVisualService.Swing(player, "Harvest")
		ToolVisualService.FX(plot.Soil.Position, "Cure", "Bersih! +8 XP")
	elseif action == "TreatEarly" then
		local symptom = plot.Symptom
		local early = if symptom then EARLY_ACTIONS[symptom] else nil
		if plot.State ~= "Tumbuh" or not symptom or not early then
			DataServiceRef.Notify(player, "Keadaan Sudah Berubah", "Periksa lagi petaknya. Gejala tadi sudah berkembang.", "Warning")
			return
		end
		if early.Item and (profile.Items[early.Item] or 0) <= 0 then
			DataServiceRef.Notify(player, "Bakterisida Habis", "Beli di Toko Pestisida, atau cabut tanamannya supaya tidak menular.", "Warning")
			return
		end
		if not EnergyServiceRef.Consume(player, 3) then
			return
		end
		if early.Item then
			DataServiceRef.AddCount(profile.Items, early.Item, -1)
		end
		plot.Symptom = nil
		plot.SymptomTicks = 0
		renderPlantVisual(plot)
		updatePlotPrompt(plot)
		profile.Stats.DiseasesPrevented = (profile.Stats.DiseasesPrevented or 0) + 1
		DataServiceRef.RecordJournalDisease(player, symptom, true)
		DataServiceRef.AddXP(player, 25)
		ToolVisualService.Swing(player, "Cure")
		ToolVisualService.FX(plot.Soil.Position, "Cure", "Tercegah! +25 XP")
		DataServiceRef.Notify(player, "Ketahuan Sejak Awal!", early.Done, "Success")
		if QuestCallback then
			QuestCallback(player, "DiseasesCured", 1)
		end
	elseif action == "Uproot" then
		if (plot.State ~= "Tumbuh" and plot.State ~= "Terserang") or not EnergyServiceRef.Consume(player, 3) then
			return
		end
		local wasSick = plot.State == "Terserang" or plot.Symptom ~= nil
		clearPlantVisual(plot)
		clearCrop(plot)
		updatePlotPrompt(plot)
		DataServiceRef.Sync(player)
		ToolVisualService.Swing(player, "Till")
		ToolVisualService.FX(plot.Soil.Position, "Till", "Tanaman dicabut")
		if wasSick then
			DataServiceRef.AddXP(player, 10)
			DataServiceRef.Notify(
				player,
				"Sumber Penyakit Disingkirkan",
				"Buang atau kubur tanaman sakit jauh dari kebun, jangan dijadikan kompos. Lalu tanam keluarga lain di petak ini.",
				"Education"
			)
		end
	end
end

-- Saluran kincir yang sudah diperbaiki menyiram Kebun Utama terus-menerus
local irrigated = false
function FarmService.SetIrrigation(on: boolean)
	irrigated = on
end

-- Dipanggil saat pemain tidur: tanaman yang sudah disiram tumbuh semalam, tanah mengering lagi
function FarmService.AdvanceDay(): number
	local grown = 0
	for _, plot in pairs(plotsById) do
		if plot.State == "Kosong" and plot.Fertility < SoilConfig.FALLOW_CAP then
			plot.Fertility = math.min(SoilConfig.FALLOW_CAP, plot.Fertility + SoilConfig.FALLOW_PER_DAY)
		end
		if plot.State == "Tumbuh" and plot.Symptom then
			becomeSick(plot, plot.Symptom, true) -- gejala yang ditinggal tidur menjadi serangan penuh
		end
		if plot.State == "Tumbuh" and plot.CropId and plot.Watered then
			plot.Progress = math.min(1, plot.Progress + 0.3)
			grown += 1
			local newStage = 1
			if plot.Progress >= 1 then
				newStage = 4
				plot.State = "SiapPanen"
			elseif plot.Progress >= 0.66 then
				newStage = 3
			elseif plot.Progress >= 0.33 then
				newStage = 2
			end
			plot.VisualStage = newStage
			renderPlantVisual(plot)
		end
		if plot.State == "Tumbuh" then
			plot.Watered = false
		end
		if plot.State == "Terserang" then
			plot.Health = math.max(1, plot.Health - 20)
			refreshDiseaseLabel(plot)
		end
		updatePlotPrompt(plot)
	end
	return grown
end

-- === SIMPAN & PULIHKAN ISI LADANG (tanaman tidak lagi hilang saat pemain keluar) ===
-- Petak hanya boleh disnapshot setelah dipulihkan untuk pemain itu. Tanpa syarat ini, ladang yang
-- belum sempat dipulihkan akan terbaca kosong dan menimpa simpanan lama.
local MIN_RESTORED_SICK_HEALTH = 60 -- beri waktu berjalan ke kebun; pemain selalu muncul di Kebun Riset
local restoredFor: { [number]: boolean } = {}

local function resetPlot(plot: PlotState)
	clearPlantVisual(plot)
	clearCrop(plot)
	plot.OwnerUserId = nil
	plot.Fertility = SoilConfig.START
	plot.LastCropId = nil
	plot.Streak = 0
	updatePlotPrompt(plot)
end

-- Mengembalikan nil bila petak pemain ini belum dipulihkan (artinya: jangan ubah simpanan lama)
function FarmService.SnapshotPlots(player: Player): { [string]: any }?
	if not restoredFor[player.UserId] then
		return nil
	end
	local snapshot: { [string]: any } = {}
	for plotId, plot in pairs(plotsById) do
		local soilUsed = plot.LastCropId ~= nil or plot.Fertility ~= SoilConfig.START
		if plot.OwnerUserId == player.UserId and (plot.State ~= "Kosong" or soilUsed) then
			snapshot[plotId] = {
				State = plot.State,
				CropId = plot.CropId,
				Watered = plot.Watered,
				Fertilized = plot.Fertilized,
				Progress = plot.Progress,
				Health = plot.Health,
				DiseaseId = plot.DiseaseId,
				Fertility = plot.Fertility,
				LastCropId = plot.LastCropId,
				Streak = plot.Streak,
				Rotated = plot.Rotated,
				Symptom = plot.Symptom,
				Cleaned = plot.Cleaned,
			}
		end
	end
	return snapshot
end

-- Pertumbuhan selama pemain tidak bermain. Jauh lebih lambat daripada saat dimainkan, hanya untuk tanaman
-- yang sudah disiram, dan tidak pernah memunculkan penyakit baru.
local OFFLINE_MIN_SECONDS = 60
local OFFLINE_SLOWDOWN = 60 -- tomat (40 detik saat bermain) butuh 40 menit saat ditinggal
local OFFLINE_MAX_PROGRESS = 0.6 -- paling banyak 60% per kali ditinggal
local OFFLINE_DRY_SECONDS = 2 * 3600 -- setelah 2 jam tanah kering dan perlu disiram lagi

export type OfflineReport = { Grown: number, Ready: number, Dry: number }

function FarmService.RestorePlots(player: Player, saved: any, offlineSeconds: number?): (number, OfflineReport)
	local away = math.max(0, offlineSeconds or 0)
	local report: OfflineReport = { Grown = 0, Ready = 0, Dry = 0 }
	if restoredFor[player.UserId] then
		return 0, report
	end
	restoredFor[player.UserId] = true
	if type(saved) ~= "table" then
		return 0, report
	end

	local profile = DataServiceRef.Get(player)
	local restored = 0
	for plotId, data in pairs(saved) do
		local plot = plotsById[plotId]
		if not plot or type(data) ~= "table" or plot.State ~= "Kosong" or not profile.UnlockedAreas[plot.AreaId] then
			continue
		end
		-- Kondisi tanah dipulihkan lebih dulu, termasuk untuk petak yang sedang kosong
		plot.OwnerUserId = player.UserId
		plot.Fertility = math.clamp(tonumber(data.Fertility) or SoilConfig.START, SoilConfig.MIN, SoilConfig.MAX)
		plot.LastCropId = if type(data.LastCropId) == "string" and CropConfig.Crops[data.LastCropId] then data.LastCropId else nil
		plot.Streak = math.clamp(math.floor(tonumber(data.Streak) or 0), 0, 99)
		updatePlotPrompt(plot)
		local hasCrop = type(data.CropId) == "string" and CropConfig.Crops[data.CropId] ~= nil
		if data.State ~= "Dicangkul" and not hasCrop then
			continue -- tanaman sudah tidak ada di CropConfig
		end

		plot.Watered = data.Watered == true
		if data.State == "Dicangkul" then
			plot.State = "Dicangkul"
		else
			local progress = math.clamp(tonumber(data.Progress) or 0.05, 0.05, 1)
			plot.CropId = data.CropId
			plot.Fertilized = data.Fertilized == true
			plot.Rotated = data.Rotated == true
			plot.Cleaned = data.Cleaned == true
			plot.LastCropId = plot.LastCropId or data.CropId -- simpanan lama belum mencatat riwayat tanam
			local symptom = if data.State == "Tumbuh" and type(data.Symptom) == "string" and DiseaseConfig.Diseases[data.Symptom] then data.Symptom else nil
			if away >= OFFLINE_MIN_SECONDS and data.State == "Tumbuh" and plot.Watered and not symptom and progress < 1 then
				local speed = math.max(0.4, 1 + SoilConfig.GrowthBonus(plot.Fertility) + (if plot.Fertilized then 0.35 else 0))
				local gain = away / (CropConfig.Crops[data.CropId].GrowTimeSeconds * OFFLINE_SLOWDOWN) * speed
				progress = math.min(1, progress + math.min(OFFLINE_MAX_PROGRESS, gain))
				if progress >= 1 then
					report.Ready += 1
				else
					report.Grown += 1
					if away >= OFFLINE_DRY_SECONDS then
						plot.Watered = false
						report.Dry += 1
					end
				end
			end
			plot.Symptom = if progress < 1 then symptom else nil
			plot.Progress = progress
			plot.Health = math.clamp(tonumber(data.Health) or 100, 1, 100)
			if data.State == "Terserang" and type(data.DiseaseId) == "string" and DiseaseConfig.Diseases[data.DiseaseId] then
				plot.State = "Terserang"
				plot.DiseaseId = data.DiseaseId
				plot.Health = math.max(MIN_RESTORED_SICK_HEALTH, plot.Health)
			elseif progress >= 1 then
				plot.State = "SiapPanen"
			else
				plot.State = "Tumbuh"
			end
			plot.VisualStage = if progress >= 1 then 4 elseif progress >= 0.66 then 3 elseif progress >= 0.33 then 2 else 1
			renderPlantVisual(plot)
		end
		updatePlotPrompt(plot)
		restored += 1
	end
	return restored, report
end

-- Kosongkan petak milik pemain yang keluar agar tidak tertinggal untuk pemilik server berikutnya
function FarmService.ReleasePlots(player: Player)
	restoredFor[player.UserId] = nil
	for _, plot in pairs(plotsById) do
		if plot.OwnerUserId == player.UserId then
			resetPlot(plot)
		end
	end
end

function FarmService.Init(
	dataService: any,
	energyService: any,
	weatherService: any,
	plotModels: { Model },
	remotes: Folder,
	onQuestProgress: (Player, string, number) -> ()
)
	DataServiceRef = dataService
	EnergyServiceRef = energyService
	WeatherServiceRef = weatherService
	QuestCallback = onQuestProgress
	remotesRef = remotes

	local applyRemote = remotes:FindFirstChild("ApplyCure")
	if applyRemote and applyRemote:IsA("RemoteEvent") then
		applyRemote.OnServerEvent:Connect(function(player, plotId, cureId)
			applyCure(player, plotId, cureId)
		end)
	end

	local plotActionRemote = remotes:FindFirstChild("PlotAction")
	if plotActionRemote and plotActionRemote:IsA("RemoteEvent") then
		plotActionRemote.OnServerEvent:Connect(function(player, plotId, action)
			if type(plotId) == "string" and type(action) == "string" then
				FarmService.PlotAction(player, plotId, action)
			end
		end)
	end

	for _, model in ipairs(plotModels) do
		local plotId = model:GetAttribute("PlotId") :: string
		local areaId = model:GetAttribute("AreaId") :: string
		local soil = model:FindFirstChild("Soil") :: BasePart
		local prompt = soil:FindFirstChild("FarmPrompt") :: ProximityPrompt

		local plotState: PlotState = {
			PlotId = plotId,
			AreaId = areaId,
			Model = model,
			Soil = soil,
			Prompt = prompt,
			State = "Kosong",
			CropId = nil,
			OwnerUserId = nil,
			Watered = false,
			Fertilized = false,
			Progress = 0,
			VisualStage = 0,
			DiseaseId = nil,
			PlantVisual = nil,
			Health = 100,
			DiseaseLabel = nil,
			Fertility = SoilConfig.START,
			LastCropId = nil,
			Streak = 0,
			Rotated = false,
			Symptom = nil,
			SymptomTicks = 0,
			SickTicks = 0,
			Cleaned = false,
			Inspected = false,
		}
		plotsById[plotId] = plotState
		updatePlotPrompt(plotState)

		prompt.Triggered:Connect(function(player)
			handlePlotInteraction(player, plotState)
		end)
		local inspectPrompt = soil:FindFirstChild("InspectPrompt")
		if inspectPrompt and inspectPrompt:IsA("ProximityPrompt") then
			inspectPrompt.Triggered:Connect(function(player)
				FarmService.Inspect(player, plotId)
			end)
		end
	end

	-- Sinkronkan pilihan tool & bibit aktif dari client hotbar
	local selectRemote = remotes:FindFirstChild("SelectLoadout")
	if selectRemote and selectRemote:IsA("RemoteEvent") then
		selectRemote.OnServerEvent:Connect(function(player, payload)
			if type(payload) ~= "table" then
				return
			end
			local sel = getSelection(player)
			if type(payload.Tool) == "string" then
				if payload.Tool == "None" then
					sel.Tool = "Cangkul"
					ToolVisualService.SetTool(player, nil)
				else
					sel.Tool = payload.Tool
					local prof = DataServiceRef.Get(player)
					if prof and prof.ToolLevels then
						ToolVisualService.SetToolLevels(player, prof.ToolLevels)
					end
					ToolVisualService.SetTool(player, payload.Tool)
				end
			end
			if type(payload.SeedId) == "string" and CropConfig.Crops[payload.SeedId] then
				sel.SeedId = payload.SeedId
			end
			if type(payload.CureId) == "string" then
				sel.CureId = payload.CureId
			end
		end)
	end

	-- Loop pertumbuhan & kemunculan tantangan hama/bakteri/jamur tiap 2 detik
	task.spawn(function()
		while true do
			task.wait(2)
			local weatherId = WeatherServiceRef.GetCurrentWeather()
			local weatherCfg = WeatherServiceRef.GetWeatherConfig()

			for _, plot in pairs(plotsById) do
				if plot.State == "Tumbuh" and plot.Symptom then
					plot.SymptomTicks += 1
					if plot.SymptomTicks >= SYMPTOM_TICKS then
						becomeSick(plot, plot.Symptom, true)
						continue
					end
				end
				if plot.State == "Terserang" then
					plot.SickTicks += 1
					trySpread(plot, if weatherCfg then weatherCfg.DiseaseMultiplier else 1)
					plot.Health = plot.Health - 1.5
					if plot.Health <= 0 then
						killPlot(plot, "Tanaman mati karena hama/penyakit tidak segera diobati. Segera tangani lebih cepat lain kali!")
					else
						refreshDiseaseLabel(plot)
						updatePlotPrompt(plot)
					end
				end
				if plot.State == "Tumbuh" and plot.CropId then
					if weatherCfg and weatherCfg.AutoWater and not plot.Watered then
						plot.Watered = true
					end
					if irrigated and plot.AreaId == "KebunUtama" and not plot.Watered then
						plot.Watered = true
						updatePlotPrompt(plot)
					end

					if plot.Watered then
						local crop = CropConfig.Crops[plot.CropId]
						if crop then
							-- Kecepatan tumbuh dipengaruhi kecocokan cuaca & pupuk organik
							local speedMult = 1.0
							if crop.PreferredWeather[weatherId] then
								speedMult += 0.30
							else
								speedMult -= 0.15
							end
							if plot.Fertilized then
								speedMult += 0.35
							end
							speedMult += SoilConfig.GrowthBonus(plot.Fertility)
							-- Bonus Cangkul Baja (Lv.2: +20%) & Cangkul Emas (Lv.3: +40%)
							if plot.OwnerUserId then
								local ownerPlr = Players:GetPlayerByUserId(plot.OwnerUserId)
								if ownerPlr then
									local hoeLv = getToolLevel(DataServiceRef.Get(ownerPlr), "Cangkul")
									if hoeLv >= 3 then
										speedMult += 0.40
									elseif hoeLv >= 2 then
										speedMult += 0.20
									end
								end
							end

							local delta = (2 / crop.GrowTimeSeconds) * math.max(0.4, speedMult)
							if plot.Symptom then
								delta *= 0.25 -- tanaman yang mulai sakit hampir berhenti tumbuh
							end
							plot.Progress = math.min(1, plot.Progress + delta)

							-- Cek serangan hama/bakteri/penyakit saat pertumbuhan 25%-80%
							local diseaseChance = 0.032 * (if weatherCfg then weatherCfg.DiseaseMultiplier else 1)
							diseaseChance *= SoilConfig.DiseaseFactor(plot.Streak, plot.Rotated) * (if plot.Cleaned then 0.5 else 1)
							if not plot.Symptom and plot.Progress > 0.25 and plot.Progress < 0.80 and math.random() < diseaseChance then
								local possible = crop.PossibleDiseases
								if possible and #possible > 0 then
									local chosenDisease = possible[math.random(1, #possible)]
									startSymptom(plot, chosenDisease)
									continue
								end
							end

							-- Perbarui tahap visual 3D (1 -> 2 -> 3 -> 4)
							local newStage = 1
							if plot.Progress >= 1 then
								newStage = 4
								plot.State = "SiapPanen"
								plot.Symptom = nil
							elseif plot.Progress >= 0.66 then
								newStage = 3
							elseif plot.Progress >= 0.33 then
								newStage = 2
							end

							if newStage ~= plot.VisualStage then
								plot.VisualStage = newStage
								renderPlantVisual(plot)
							end
							updatePlotPrompt(plot)
						end
					end
				end
			end
		end
	end)
end

-- === HELPER MODE DEMO PRESENTASI PKM (Dipanggil hanya oleh MainServer untuk Akun Owner/Studio) ===
function FarmService.DemoRipenAll(player: Player): number
	local ripened = 0
	for _, plot in pairs(plotsById) do
		if (plot.State == "Tumbuh" or plot.State == "Terserang") and plot.CropId then
			plot.DiseaseId = nil
			plot.Symptom = nil
			plot.Health = 100
			plot.Watered = true
			plot.Progress = 1
			plot.VisualStage = 4
			plot.State = "SiapPanen"
			plot.Soil.Color = COLOR_SOIL_WET
			renderPlantVisual(plot)
			updatePlotPrompt(plot)
			ripened += 1
		end
	end
	-- Jika belum ada tanaman di kebun, tanam & matangkan 2 petak sampel di Kebun Utama agar siap didemokan langsung!
	if ripened == 0 then
		local sampleCrops = { "Tomat", "Jagung" }
		local planted = 0
		for _, plot in pairs(plotsById) do
			if plot.AreaId == "KebunUtama" and (plot.State == "Kosong" or plot.State == "Dicangkul") then
				planted += 1
				plot.CropId = sampleCrops[planted] or "Tomat"
				plot.OwnerUserId = player.UserId
				plot.DiseaseId = nil
				plot.Health = 100
				plot.Watered = true
				plot.Fertilized = true
				plot.Progress = 1
				plot.VisualStage = 4
				plot.State = "SiapPanen"
				plot.Soil.Color = COLOR_SOIL_WET
				renderPlantVisual(plot)
				updatePlotPrompt(plot)
				ripened += 1
				if planted >= 2 then
					break
				end
			end
		end
	end
	return ripened
end

function FarmService.DemoTriggerDisease(player: Player): (boolean, string)
	local targetPlot: PlotState? = nil
	for _, plot in pairs(plotsById) do
		if plot.State == "Tumbuh" and plot.CropId then
			targetPlot = plot
			break
		end
	end
	-- Jika belum ada petak yang sedang tumbuh, siapkan 1 petak Tomat tahap-2 di Kebun Utama agar juri langsung bisa lihat diagnosis!
	if not targetPlot then
		for _, plot in pairs(plotsById) do
			if plot.AreaId == "KebunUtama" and (plot.State == "Kosong" or plot.State == "Dicangkul") then
				plot.CropId = "Tomat"
				plot.OwnerUserId = player.UserId
				plot.Watered = true
				plot.Progress = 0.48
				plot.VisualStage = 2
				plot.State = "Tumbuh"
				plot.Soil.Color = COLOR_SOIL_WET
				targetPlot = plot
				break
			end
		end
	end
	if not targetPlot or not targetPlot.CropId then
		return false, "Tidak ada petak kosong atau tumbuh untuk simulasi penyakit."
	end
	local crop = CropConfig.Crops[targetPlot.CropId]
	local possible = if crop then crop.PossibleDiseases else nil
	local chosenDisease = if possible and #possible > 0 then possible[math.random(1, #possible)] else "UlatBuah"
	becomeSick(targetPlot, chosenDisease, false)

	local dCfg = DiseaseConfig.Diseases[chosenDisease]
	local dName = if dCfg then dCfg.DisplayName else chosenDisease
	return true, dName
end

return FarmService
