--!strict
-- ServerScriptService/Services/VillageDetailBuilder.luau
-- Detail pedesaan asli Indonesia × Studio Ghibli:
--   * Rerumputan hias, pakis, semak, & bunga liar alami di seluruh desa
--   * Pos Ronda dengan kentongan bambu, Sumur timba batu kali, Orang-orangan sawah, Saung sawah
--   * Peti sayur/buah realistis, tumpukan jerami, gerobak kebun, batu pijakan & batu sungai organik

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CustomAssetService = require(script.Parent:WaitForChild("CustomAssetService"))

local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))
local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))

local VillageDetailBuilder = {}
local compostPromptRef: ProximityPrompt? = nil
local wellPromptsRef: { ProximityPrompt } = {}
local fishingPromptsRef: { { Prompt: ProximityPrompt, SpotName: string, StandPos: Vector3, WaterPos: Vector3 } } = {}
local animalPromptsRef: { { Prompt: ProximityPrompt, Id: string, Name: string, Kind: string, Model: Model, Fact: string } } = {}
local liveAnimalsById: { [string]: any } = {}
local weatherBoardPromptRef: ProximityPrompt? = nil
local weatherBoardLabels: { Current: TextLabel?, Next: TextLabel?, Tip: TextLabel? } = {}

function VillageDetailBuilder.GetCompostPrompt(): ProximityPrompt?
	return compostPromptRef
end

function VillageDetailBuilder.GetWellPrompts(): { ProximityPrompt }
	return wellPromptsRef
end

function VillageDetailBuilder.GetFishingPrompts(): { { Prompt: ProximityPrompt, SpotName: string, StandPos: Vector3, WaterPos: Vector3 } }
	return fishingPromptsRef
end

function VillageDetailBuilder.GetAnimalPrompts(): { { Prompt: ProximityPrompt, Id: string, Name: string, Kind: string, Model: Model, Fact: string } }
	return animalPromptsRef
end

function VillageDetailBuilder.GetWeatherBoardPrompt(): ProximityPrompt?
	return weatherBoardPromptRef
end

function VillageDetailBuilder.UpdateWeatherBoard(curText: string, nextText: string, tipText: string)
	if weatherBoardLabels.Current then
		weatherBoardLabels.Current.Text = curText
	end
	if weatherBoardLabels.Next then
		weatherBoardLabels.Next.Text = nextText
	end
	if weatherBoardLabels.Tip then
		weatherBoardLabels.Tip.Text = tipText
	end
end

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

-- 1. Kincir Air Kayu Berputar DI DALAM AIR Sungai Barat (Sungai: X = -158..-130, Air Y = -1.8)
-- Rumah penggilingan berdiri di tepian timur sungai (X = -124.5) dengan pondasi batu menancap ke dasar sungai,
-- sementara poros & roda kincir menjorok keluar ke X = -137.5 sehingga bilahnya tercelup dan memutar air!

-- 2. Sumur Timba Batu Kali 3D Realistis (Tembok Batu 12-Segmen Berongga, Lantai Paving Bebas Rumput, Kerekan Tali & Ember Kayu!)
local function buildVillageWell(parent: Instance, pos: Vector3)
	-- Bersihkan rumput liar tepat di bawah sumur agar tidak pernah menembus lantai batu!
	pcall(function()
		Workspace.Terrain:FillBlock(CFrame.new(pos.X, -0.5, pos.Z), Vector3.new(10.5, 1.4, 10.5), Enum.Material.Cobblestone)
	end)

	local well = Instance.new("Model")
	well.Name = "SumurDesa"
	well:SetAttribute("AssetSlot", "SumurDesa")
	well:SetAttribute("SlotCFrame", CFrame.new(pos + Vector3.new(0, 0.35, 0)))
	well:SetAttribute("SlotSize", Vector3.new(6.8, 9.2, 6.8))
	well.Parent = parent

	local stoneMain = Color3.fromRGB(138, 134, 126)
	local stoneRim = Color3.fromRGB(168, 164, 154)
	local timberDark = Color3.fromRGB(96, 66, 42)
	local timberWarm = Color3.fromRGB(128, 88, 54)
	local roofShingle = Color3.fromRGB(142, 78, 52)
	local ironDark = Color3.fromRGB(48, 50, 54)

	local drinkSpot = makePart({ Name = "TitikMinum", Size = Vector3.new(1, 1, 1), Position = pos + Vector3.new(0, 3, 0), Color = Color3.new(1, 1, 1), Transparency = 1, CanCollide = false, Parent = parent })
	drinkSpot.CanQuery = false
	local drink = Instance.new("ProximityPrompt")
	drink.ActionText = "Minum Air Sumur"
	drink.ObjectText = "Sumur Desa"
	drink.HoldDuration = 0.4
	drink.MaxActivationDistance = 9
	drink.RequiresLineOfSight = false
	drink.Parent = drinkSpot
	table.insert(wellPromptsRef, drink)

	-- 1. Lantai Paving Batu Melingkar (menutup rumput & jadi pijakan alami!)
	makePart({
		Name = "WellCobblePatio",
		Size = Vector3.new(0.45, 9.2, 9.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(152, 148, 140),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})

	-- 2. Dinding Sumur Batu Berongga 12-Segmen + Bibir Batu Pahat + Lubang Air Dalam Gelap
	local segs = 12
	local wRad = 2.38
	local segW = 2 * wRad * math.tan(math.pi / segs) + 0.14
	for i = 0, segs - 1 do
		local ang = math.rad(i * (360 / segs))
		local rcf = CFrame.new(pos) * CFrame.Angles(0, ang, 0)
		makePart({
			Name = "WellMasonry_" .. tostring(i + 1),
			Size = Vector3.new(segW, 2.75, 0.72),
			CFrame = rcf * CFrame.new(0, 1.75, wRad),
			Color = if i % 2 == 0 then stoneMain else Color3.fromRGB(126, 124, 118),
			Material = Enum.Material.Cobblestone,
			Parent = well,
		})
		makePart({
			Name = "WellRimStone_" .. tostring(i + 1),
			Size = Vector3.new(segW + 0.08, 0.34, 0.96),
			CFrame = rcf * CFrame.new(0, 3.22, wRad + 0.04),
			Color = stoneRim,
			Material = Enum.Material.Concrete,
			Parent = well,
		})
	end
	makePart({
		Name = "WellDarkShaft",
		Size = Vector3.new(1.6, 3.9, 3.9),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(22, 34, 40),
		Material = Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	makePart({
		Name = "WellWaterSurface",
		Size = Vector3.new(0.24, 3.85, 3.85),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(54, 134, 162),
		Material = Enum.Material.Glass,
		Transparency = 0.28,
		Reflectance = 0.25,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})

	-- 3. Tiang Kayu Berat + Siku Penopang (Knee Braces) + Atap Sirap Gable Rapi
	for _, px in ipairs({ -2.42, 2.42 }) do
		makePart({
			Name = "WellPostShoe",
			Size = Vector3.new(0.86, 0.45, 0.86),
			Position = pos + Vector3.new(px, 3.45, 0),
			Color = stoneRim,
			Material = Enum.Material.Concrete,
			Parent = well,
		})
		makePart({
			Name = "WellPost",
			Size = Vector3.new(0.56, 4.9, 0.56),
			Position = pos + Vector3.new(px, 5.85, 0),
			Color = timberDark,
			Material = Enum.Material.Wood,
			Parent = well,
		})
		-- Siku penopang diagonal kiri-kanan ke atap
		local braceSign = if px < 0 then 1 else -1
		makePart({
			Name = "WellBrace",
			Size = Vector3.new(0.32, 1.85, 0.32),
			CFrame = CFrame.new(pos + Vector3.new(px + braceSign * 0.55, 7.25, 0)) * CFrame.Angles(0, 0, math.rad(braceSign * 38)),
			Color = timberWarm,
			Material = Enum.Material.Wood,
			Parent = well,
		})
	end
	makePart({
		Name = "WellCrossBeam",
		Size = Vector3.new(5.8, 0.48, 0.52),
		Position = pos + Vector3.new(0, 7.95, 0),
		Color = timberDark,
		Material = Enum.Material.Wood,
		Parent = well,
	})
	makePart({
		Name = "WellRidgeBeam",
		Size = Vector3.new(6.8, 0.44, 0.44),
		Position = pos + Vector3.new(0, 9.48, 0),
		Color = timberDark,
		Material = Enum.Material.Wood,
		Parent = well,
	})
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "WellRoofSlope",
			Size = Vector3.new(7.2, 0.36, 4.15),
			CFrame = CFrame.new(pos + Vector3.new(0, 8.62, side * 1.48)) * CFrame.Angles(math.rad(side * 32), 0, 0),
			Color = roofShingle,
			Material = Enum.Material.WoodPlanks,
			Parent = well,
		})
	end

	-- 4. Kerekan Kayu + Engkol Besi + Lilitan Tali + Ember Kayu Bundar Berikat Besi!
	makePart({
		Name = "WellRoller",
		Size = Vector3.new(4.9, 0.52, 0.52),
		Position = pos + Vector3.new(0, 5.75, 0),
		Color = timberWarm,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	makePart({
		Name = "WellRopeCoil",
		Size = Vector3.new(1.5, 0.64, 0.64),
		Position = pos + Vector3.new(0, 5.75, 0),
		Color = Color3.fromRGB(186, 158, 108),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	-- Engkol putar besi di sisi kanan
	makePart({
		Name = "WellCrankArm",
		Size = Vector3.new(0.18, 1.05, 0.18),
		Position = pos + Vector3.new(2.85, 5.35, 0),
		Color = ironDark,
		Material = Enum.Material.Metal,
		Parent = well,
	})
	makePart({
		Name = "WellCrankHandle",
		Size = Vector3.new(0.75, 0.18, 0.18),
		Position = pos + Vector3.new(3.22, 4.90, 0),
		Color = timberWarm,
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	-- Tali vertikal lurus dari kerekan ke gagang ember
	makePart({
		Name = "WellHangingRope",
		Size = Vector3.new(1.55, 0.10, 0.10),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.92, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(186, 158, 108),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	-- Ember kayu silinder berikat besi (BUKAN kubus melayang!)
	makePart({
		Name = "WellBucketBody",
		Size = Vector3.new(1.15, 1.18, 1.18),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.82, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = timberWarm,
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	for _, bandY in ipairs({ 3.45, 4.18 }) do
		makePart({
			Name = "WellBucketBand",
			Size = Vector3.new(0.12, 1.24, 1.24),
			CFrame = CFrame.new(pos + Vector3.new(0, bandY, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = ironDark,
			Material = Enum.Material.Metal,
			Shape = Enum.PartType.Cylinder,
			Parent = well,
		})
	end
	makePart({
		Name = "WellBucketWater",
		Size = Vector3.new(0.10, 1.02, 1.02),
		CFrame = CFrame.new(pos + Vector3.new(0, 4.35, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(68, 158, 188),
		Material = Enum.Material.Glass,
		Transparency = 0.22,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	-- Ember cadangan diletakkan alami di tepi paving sumur
	makePart({
		Name = "SideBucket",
		Size = Vector3.new(1.05, 1.12, 1.12),
		CFrame = CFrame.new(pos + Vector3.new(2.95, 0.96, 1.85)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = timberWarm,
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
end

-- 3. Pos Ronda / Pos Kamling Pedesaan Asli dengan Kentongan Bambu
local function buildPosRonda(parent: Instance, pos: Vector3)
	local posRonda = Instance.new("Model")
	posRonda.Name = "PosRondaDesa"
	posRonda.Parent = parent

	makePart({
		Name = "Platform",
		Size = Vector3.new(9.5, 1.8, 8.5),
		Position = pos + Vector3.new(0, 0.65, 0),
		Color = Color3.fromRGB(144, 104, 68),
		Material = Enum.Material.WoodPlanks,
		Parent = posRonda,
	})
	makePart({
		Name = "BackWall",
		Size = Vector3.new(9.2, 3.2, 0.45),
		Position = pos + Vector3.new(0, 3.1, 3.9),
		Color = Color3.fromRGB(162, 122, 78),
		Material = Enum.Material.WoodPlanks,
		Parent = posRonda,
	})
	for _, px in ipairs({ -4.2, 4.2 }) do
		for _, pz in ipairs({ -3.8, 3.8 }) do
			makePart({
				Name = "Pillar",
				Size = Vector3.new(0.55, 6.8, 0.55),
				Position = pos + Vector3.new(px, 4.8, pz),
				Color = Color3.fromRGB(116, 84, 52),
				Material = Enum.Material.Wood,
				Parent = posRonda,
			})
		end
	end
	makePart({
		Name = "RoofFront",
		Size = Vector3.new(11.5, 0.55, 5.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.9, -2.2)) * CFrame.Angles(math.rad(-26), 0, 0),
		Color = Color3.fromRGB(154, 92, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = posRonda,
	})
	makePart({
		Name = "RoofBack",
		Size = Vector3.new(11.5, 0.55, 5.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.9, 2.2)) * CFrame.Angles(math.rad(26), 0, 0),
		Color = Color3.fromRGB(154, 92, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = posRonda,
	})
	makePart({
		Name = "KentonganBambu",
		Size = Vector3.new(2.2, 0.72, 0.72),
		CFrame = CFrame.new(pos + Vector3.new(-3.2, 5.4, -3.6)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(186, 154, 92),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = posRonda,
	})
	local bulb = makePart({
		Name = "PosLamp",
		Size = Vector3.new(0.85, 0.85, 0.85),
		Position = pos + Vector3.new(0, 7.6, 0),
		Color = Color3.fromRGB(255, 224, 148),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CanCollide = false,
		Parent = posRonda,
	})
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 214, 134)
	pl.Range = 18
	pl.Brightness = 1.1
	pl.Shadows = false
	pl.Parent = bulb
end

-- 4. Orang-Orangan Sawah (Scarecrow) Bertopi Caping
local function buildScarecrow(parent: Instance, pos: Vector3, yawDeg: number)
	local sc = Instance.new("Model")
	sc.Name = "OrangOranganSawah"
	sc.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart({
		Name = "PoleV",
		Size = Vector3.new(0.4, 7.2, 0.4),
		CFrame = cf * CFrame.new(0, 3.4, 0),
		Color = Color3.fromRGB(122, 86, 54),
		Material = Enum.Material.Wood,
		Parent = sc,
	})
	makePart({
		Name = "PoleH",
		Size = Vector3.new(4.8, 0.36, 0.36),
		CFrame = cf * CFrame.new(0, 4.9, 0),
		Color = Color3.fromRGB(122, 86, 54),
		Material = Enum.Material.Wood,
		Parent = sc,
	})
	makePart({
		Name = "Shirt",
		Size = Vector3.new(2.2, 2.2, 1.1),
		CFrame = cf * CFrame.new(0, 4.6, 0),
		Color = Color3.fromRGB(186, 114, 72),
		Material = Enum.Material.Fabric,
		Parent = sc,
	})
	makePart({
		Name = "SackHead",
		Size = Vector3.new(1.35, 1.35, 1.35),
		CFrame = cf * CFrame.new(0, 6.2, 0),
		Color = Color3.fromRGB(224, 198, 148),
		Material = Enum.Material.Fabric,
		Shape = Enum.PartType.Ball,
		Parent = sc,
	})
	makePart({
		Name = "CapingBrim",
		Size = Vector3.new(0.24, 3.0, 3.0),
		CFrame = cf * CFrame.new(0, 6.95, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 186, 114),
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = sc,
	})
	makePart({
		Name = "CapingTop",
		Size = Vector3.new(0.75, 1.4, 1.4),
		CFrame = cf * CFrame.new(0, 7.35, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(204, 172, 102),
		Material = Enum.Material.WoodPlanks,
		Shape = Enum.PartType.Cylinder,
		Parent = sc,
	})
end

-- 5. Peti Sayur & Buah, Tumpukan Jerami, Gerobak Kebun, & Saung Sawah
local function buildMarketAndFarmProps(parent: Instance)
	local props = Instance.new("Folder")
	props.Name = "PropsPedesaanAsli"
	props.Parent = parent

	-- Peti sayur di samping Pasar Desa, tidak di depan pintu maupun di gang
	local market = VillageLayout.Frame(VillageLayout.Shops.PasarDesa)
	local function beside(x: number, z: number): Vector3
		return (market * CFrame.new(x, 0, z)).Position
	end
	local crates = {
		{ beside(10.6, -5), Color3.fromRGB(176, 66, 52) },
		{ beside(10.8, -2.2), Color3.fromRGB(196, 158, 66) },
		{ beside(10.6, 0.6), Color3.fromRGB(94, 142, 78) },
		{ beside(-10.6, -4.6), Color3.fromRGB(182, 86, 48) },
		{ beside(-10.8, -1.8), Color3.fromRGB(160, 62, 74) },
	}
	for i, c in ipairs(crates) do
		makePart({
			Name = "FruitCrate_" .. tostring(i),
			Size = Vector3.new(2.2, 1.2, 2.2),
			Position = c[1] + Vector3.new(0, 0.6, 0),
			Color = Color3.fromRGB(154, 114, 72),
			Material = Enum.Material.WoodPlanks,
			Parent = props,
		})
		for f = -0.5, 0.5, 0.5 do
			makePart({
				Name = "Produce",
				Size = Vector3.new(0.65, 0.55, 0.65),
				Position = c[1] + Vector3.new(f, 1.32, (i % 2 - 0.5) * 0.4),
				Color = c[2],
				Shape = Enum.PartType.Ball,
				CanCollide = false,
				Parent = props,
			})
		end
	end

	local hayPositions = {
		Vector3.new(-99, 1.05, 60.5),
		Vector3.new(-102.6, 1.05, 60),
		Vector3.new(-100.8, 3.05, 60.3),
		Vector3.new(-106.4, 1.05, 60.8),
	}
	for idx, hp in ipairs(hayPositions) do
		makePart({
			Name = "HayBale_" .. tostring(idx),
			Size = Vector3.new(3.4, 2.1, 2.4),
			CFrame = CFrame.new(hp) * CFrame.Angles(0, math.rad(idx * 22), 0),
			Color = Color3.fromRGB(184, 156, 88),
			Material = Enum.Material.Grass,
			Parent = props,
		})
	end

	-- Tong Kayu 3D & Peti Sayur Realistis (otomatis memakai MeshPart 3D dari Synty Props Pack 6933790012!)
	local barrelCoords = {
		beside(10.7, 4) + Vector3.new(0, 0.1, 0),
		(VillageLayout.Frame(VillageLayout.Shops.TokoBibit) * CFrame.new(10.8, 0.1, -3)).Position,
		Vector3.new(-95.5, 0.1, 61),
		(VillageLayout.Frame(VillageLayout.Shops.TokoPeralatan) * CFrame.new(-10.8, 0.1, -2)).Position,
	}
	for idx, bp in ipairs(barrelCoords) do
		local bModel = Instance.new("Model")
		bModel.Name = "WoodenBarrel3D_" .. tostring(idx)
		bModel:SetAttribute("AssetSlot", "TongKayu")
		bModel:SetAttribute("SlotCFrame", CFrame.new(bp) * CFrame.Angles(0, math.rad(idx * 35), 0))
		bModel:SetAttribute("SlotSize", Vector3.new(2.4, 3.1, 2.4))
		bModel.Parent = props

		makePart({
			Name = "BarrelBody",
			Size = Vector3.new(2.9, 2.3, 2.3),
			CFrame = CFrame.new(bp + Vector3.new(0, 1.45, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(132, 88, 52),
			Material = Enum.Material.WoodPlanks,
			Shape = Enum.PartType.Cylinder,
			Parent = bModel,
		})
		for _, hy in ipairs({ 0.55, 2.35 }) do
			makePart({
				Name = "IronHoop",
				Size = Vector3.new(0.18, 2.42, 2.42),
				CFrame = CFrame.new(bp + Vector3.new(0, hy, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(58, 62, 68),
				Material = Enum.Material.Metal,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = bModel,
			})
		end
	end

	local wbPos = Vector3.new(-20, 0.38, 52)
	local wbModel = Instance.new("Model")
	wbModel.Name = "GerobakKayu3D"
	wbModel:SetAttribute("AssetSlot", "GerobakKayu")
	wbModel:SetAttribute("SlotCFrame", CFrame.new(wbPos))
	wbModel:SetAttribute("SlotSize", Vector3.new(3.2, 2.8, 5.2))
	wbModel.Parent = props

	makePart({
		Name = "WheelbarrowTray",
		Size = Vector3.new(2.2, 1.1, 3.0),
		Position = wbPos + Vector3.new(0, 1.3, 0),
		Color = Color3.fromRGB(162, 106, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = wbModel,
	})
	makePart({
		Name = "WheelbarrowWheel",
		Size = Vector3.new(0.4, 1.3, 1.3),
		Position = wbPos + Vector3.new(0, 0.65, -1.8),
		Color = Color3.fromRGB(64, 54, 46),
		Shape = Enum.PartType.Cylinder,
		Parent = wbModel,
	})
	for _, hx in ipairs({ -0.8, 0.8 }) do
		makePart({
			Name = "WheelbarrowHandle",
			Size = Vector3.new(0.25, 0.25, 2.4),
			Position = wbPos + Vector3.new(hx, 1.25, 2.2),
			Color = Color3.fromRGB(122, 84, 52),
			Material = Enum.Material.Wood,
			Parent = wbModel,
		})
	end

	-- Saung Sawah di tepi padang rumput luar desa (tidak menabrak jalan lika-liku!)
	for _, sp in ipairs({ Vector3.new(-88, 0, 228), Vector3.new(98, 0, 188) }) do
		makePart({
			Name = "SaungFloor",
			Size = Vector3.new(8.4, 1.6, 8.4),
			Position = sp + Vector3.new(0, 0.6, 0),
			Color = Color3.fromRGB(154, 118, 76),
			Material = Enum.Material.WoodPlanks,
			Parent = props,
		})
		for _, sx in ipairs({ -3.6, 3.6 }) do
			for _, sz in ipairs({ -3.6, 3.6 }) do
				makePart({
					Name = "SaungBamboo",
					Size = Vector3.new(0.45, 6.2, 0.45),
					Position = sp + Vector3.new(sx, 4.1, sz),
					Color = Color3.fromRGB(178, 152, 88),
					Material = Enum.Material.Wood,
					Parent = props,
				})
			end
		end
		makePart({
			Name = "SaungRoofL",
			Size = Vector3.new(10.8, 0.6, 6.2),
			CFrame = CFrame.new(sp + Vector3.new(0, 8.0, -2.2)) * CFrame.Angles(math.rad(-25), 0, 0),
			Color = Color3.fromRGB(168, 134, 78),
			Material = Enum.Material.Grass,
			Parent = props,
		})
		makePart({
			Name = "SaungRoofR",
			Size = Vector3.new(10.8, 0.6, 6.2),
			CFrame = CFrame.new(sp + Vector3.new(0, 8.0, 2.2)) * CFrame.Angles(math.rad(25), 0, 0),
			Color = Color3.fromRGB(168, 134, 78),
			Material = Enum.Material.Grass,
			Parent = props,
		})
	end
end

-- Titik penanda model yang dipakai berulang (batu kali, gelagah, tiang papan arah); cadangannya satu untuk semua
local function placeShared(parent: Instance, kind: string, cf: CFrame, scale: number, spareSize: Vector3, spareColor: Color3): Part
	local spareFolder = ReplicatedStorage:FindFirstChild("ModelCadangan")
	if spareFolder and not spareFolder:FindFirstChild(kind) then
		local spare = Instance.new("Model")
		spare.Name = kind
		makePart({ Name = "Cadangan", Size = spareSize, CFrame = CFrame.new(0, spareSize.Y / 2 - 0.3, 0), Color = spareColor, Material = Enum.Material.Slate, CanCollide = false, Parent = spare })
		spare.WorldPivot = CFrame.identity
		spare.Parent = spareFolder
	end
	local anchor = makePart({ Name = "Titik" .. kind, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = cf, Color = Color3.new(1, 1, 1), Transparency = 1, CanCollide = false, Parent = parent })
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", kind)
	anchor:SetAttribute("Cadangan", kind)
	anchor:SetAttribute("Skala", scale)
	CollectionService:AddTag(anchor, "ModelDetail")
	return anchor
end

-- 7. Batu kali dan gelagah di sepanjang tepi kedua sungai; letaknya mengikuti kelokan aliran
local function buildRiverBanks(parent: Instance)
	local banks = Instance.new("Folder")
	banks.Name = "TepiSungai"
	banks.Parent = parent
	local rng = Random.new(20261227)
	local mill = VillageLayout.Mill

	local function place(x: number, z: number, out: Vector3)
		if TerrainBuilder.RoadDistance(x, z) < 3.5 or (x - mill.X) ^ 2 + (z - mill.Z - 4) ^ 2 < 21 ^ 2 or math.abs(z + 44) < 8 and x > -150 then
			return
		end
		local turn = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		if rng:NextNumber() < 0.42 then
			-- Gelagah berakar di air dangkal
			local at = Vector3.new(x, -1.9, z) - out * rng:NextNumber(0.4, 1.6)
			placeShared(banks, "RumputAir", CFrame.new(at) * turn, rng:NextNumber(0.75, 1.25), Vector3.new(2, 4, 2), Color3.fromRGB(96, 124, 70))
		else
			local at = Vector3.new(x, rng:NextNumber(-1.7, -0.9), z) + out * rng:NextNumber(-0.6, 1.2)
			placeShared(banks, "BatuKali", CFrame.new(at) * turn, rng:NextNumber(0.55, 1.25), Vector3.new(5, 2, 4), Color3.fromRGB(122, 122, 114))
		end
	end

	for z = -210, 350, 9 do
		for _, side in ipairs({ -1, 1 }) do
			if rng:NextNumber() < 0.72 then
				local at = z + rng:NextNumber(-3.5, 3.5)
				place(VillageLayout.WestRiverX(at) + side * (VillageLayout.WestRiverHalf(at) + 1.4), at, Vector3.new(side, 0, 0))
			end
		end
	end
	for x = -250, 210, 11 do
		for _, side in ipairs({ -1, 1 }) do
			if rng:NextNumber() < 0.68 then
				local at = x + rng:NextNumber(-4, 4)
				if math.abs(at - 46) > 8 then
					place(at, VillageLayout.SouthRiverZ(at) + side * (VillageLayout.SouthRiverHalf(at) + 1.4), Vector3.new(0, 0, side))
				end
			end
		end
	end
end

-- 8. Rerumputan Hias, Pakis, & Semak Bunga Organik di Sekitar Desa (melengkapi Terrain.Decoration!)
local function buildVillageFloraTufts(parent: Instance)
	local flora = Instance.new("Folder")
	flora.Name = "RerumputanDanPakisDesa"
	flora.Parent = parent

	-- Perdu liar di tepi ladang & gerbang. Pekarangan rumah punya tanamannya sendiri (GhibliMapBuilder);
	-- alun-alun dan gang dibiarkan bersih.
	local tuftCoords: { Vector3 } = {}
	for _, spot in ipairs({
		{ -118, 72 }, { 96, 20 }, { 98, 74 }, { 96, 110 }, { -24, 110 }, { 26, 113 }, { -28, 126 }, { 36, 134 },
		{ -48, 140 }, { 48, 142 }, { -108, 54 }, { -98, 22 }, { 90, -8 }, { -70, 164 }, { 60, 122 },
	}) do
		table.insert(tuftCoords, TerrainBuilder.ClearSpot(spot[1], spot[2], 2.5))
	end

	-- Perdu, paku, dan bunga liar; bentuknya dipasang ModelController di layar pemain
	local kinds = { "SemakPakis", "BungaAster", "SemakDaun", "BungaKenikir", "SemakPakis", "BungaTapakDara" }
	for idx, pos in ipairs(tuftCoords) do
		local kind = kinds[(idx - 1) % #kinds + 1]
		local anchor = makePart({
			Name = "Titik" .. kind,
			Size = Vector3.new(0.2, 0.2, 0.2),
			CFrame = CFrame.new(pos.X, TerrainBuilder.GetGroundY(pos.X, pos.Z), pos.Z) * CFrame.Angles(0, math.rad(idx * 137 % 360), 0),
			Transparency = 1,
			CanCollide = false,
			Parent = flora,
		})
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor:SetAttribute("Model", kind)
		anchor:SetAttribute("Cadangan", kind)
		anchor:SetAttribute("Skala", if string.sub(kind, 1, 5) == "Semak" then 0.55 + (idx % 3) * 0.08 else 1 + (idx % 3) * 0.1)
		CollectionService:AddTag(anchor, "ModelDetail")
	end
end

-- 9. Ikan sungai & kupu-kupu kini dibuat dan digerakkan di sisi pemain (lihat AnimalController), bukan di server.
-- 8. KANDANG TERNAK: satu kandang untuk tiap jenis hewan (sapi, kambing, domba, ayam)
local function placePenModel(parent: Instance, modelName: string, cf: CFrame, boxes: { any })
	-- Bentuk pagar, saung, dan palungnya dibuat ModelController di layar pemain; ini titik penanda + model cadangannya
	local spareFolder = ReplicatedStorage:FindFirstChild("ModelCadangan")
	if not spareFolder then
		spareFolder = Instance.new("Folder")
		spareFolder.Name = "ModelCadangan"
		spareFolder.Parent = ReplicatedStorage
	end
	local spare = Instance.new("Model")
	spare.Name = "Cadangan" .. modelName
	for _, b in ipairs(boxes) do
		makePart({ Name = "Cadangan", Size = Vector3.new(b[4], b[5], b[6]), CFrame = cf * CFrame.new(b[1], b[2], b[3]), Color = Color3.fromRGB(122, 98, 68), Material = Enum.Material.Wood, CanCollide = false, Parent = spare })
	end
	spare.Parent = spareFolder
	local anchor = makePart({ Name = "TitikModelDetail", Size = Vector3.new(0.4, 0.4, 0.4), CFrame = cf, Color = Color3.new(1, 1, 1), Transparency = 1, CanCollide = false, Parent = parent })
	anchor.CanQuery = false
	anchor:SetAttribute("Model", modelName)
	anchor:SetAttribute("Cadangan", spare.Name)
	CollectionService:AddTag(anchor, "ModelDetail")
end

-- Tiap jenis ternak punya kandang sendiri. Letak di dalam kandang dihitung dari titik tengahnya.
--   Zone = daerah jelajah hewan; Obstacles = palung, tiang, dan titian { x, z, jari-jari }
--   Solids = tabrakan tak terlihat { x, y, z, lebar, tinggi, dalam, miringZ, miringX }; Roofs = atap (penahan hujan)
type Zone = { X0: number, X1: number, Z0: number, Z1: number, Floor: number? }
type Pen = {
	Model: string, Title: string, Subtitle: string, Center: Vector3, HalfX: number, HalfZ: number, GateSide: number, Gate: number,
	Zone: Zone, Obstacles: { { number } }, Solids: { { number } }, Roofs: { { number } }, Straw: { number },
}
local PEN_FLOOR_Y = 0.6
local PENS: { [string]: Pen } = {
	Cow = {
		Model = "KandangSapi", Title = "KANDANG SAPI", Subtitle = "Kelompok Ternak Harmoni Makmur",
		Center = Vector3.new(-103.5, 0, 100.5), HalfX = 16.5, HalfZ = 10.5, GateSide = 1, Gate = 7,
		Zone = { X0 = -13, X1 = 13, Z0 = -3, Z1 = 7.4 },
		Obstacles = { { -15.6, -2.6, 0.5 }, { -8.6, -2.6, 0.5 }, { -1.6, -2.6, 0.5 }, { 7, -9.1, 1.6 }, { 10, -9.1, 1.6 }, { -13, -8, 1.5 }, { -9, -8, 1.5 }, { -5, -8, 1.5 }, { 14, 8.6, 1.4 } },
		Solids = {
			{ -8.6, 0.9, -8.05, 11, 1.8, 1.8 }, { 8.5, 0.9, -9.1, 6.4, 1.8, 1.9 }, { -8.6, 2, -9.35, 14, 4, 0.3 }, { 13.6, 1.4, -8.7, 2.7, 2.9, 1.8 }, { 14, 0.8, 8.6, 1.8, 1.6, 2.7 },
			{ -15.6, 3.7, -2.6, 0.7, 7.4, 0.7 }, { -8.6, 3.7, -2.6, 0.7, 7.4, 0.7 }, { -1.6, 3.7, -2.6, 0.7, 7.4, 0.7 },
		},
		Roofs = { { -8.6, 8.6, -6.2, 16.6, 0.3, 9.6 } },
		Straw = { -8.6, 0.2, 14, 7 },
	},
	Goat = {
		Model = "KandangKambing", Title = "KANDANG KAMBING", Subtitle = "Kandang panggung, bersih & kering",
		Center = Vector3.new(-97, 0, 122), HalfX = 10, HalfZ = 8.5, GateSide = 1, Gate = 5,
		Zone = { X0 = 0.4, X1 = 8, Z0 = -5, Z1 = 6.8 },
		Obstacles = { { 0.4, 3.4, 1.3 }, { -1.6, 3.4, 1.3 }, { 5.6, -7.2, 1.2 }, { 7.6, -7.2, 1.2 }, { -2.8, -3.2, 1.6 } },
		Solids = {
			{ -6.4, 1.3, 0, 5.4, 2.6, 13.2 }, { -9.1, 5, 0, 0.3, 5, 13 }, { -6.4, 4, -6.5, 5.2, 3, 0.3 }, { -6.4, 4, 6.5, 5.2, 3, 0.3 },
			{ -3.8, 4, -2.15, 0.3, 2.9, 8.7 }, { -3.8, 4, 5.55, 0.3, 2.9, 1.9 }, { -2.85, 0.9, -3.2, 1.6, 1.8, 6.4 }, { 6.6, 0.9, -7.2, 4, 1.8, 1.6 },
			{ -1.2, 1.3, 3.4, 5.9, 0.2, 2.2, -26.6, 0 },
		},
		Roofs = { { -6.3, 9.3, 0, 7.4, 0.3, 15.4 } },
		Straw = { 3.5, 1, 8, 7 },
	},
	Sheep = {
		Model = "KandangDomba", Title = "KANDANG DOMBA", Subtitle = "Domba ekor tipis & domba garut",
		Center = Vector3.new(-97, 0, 142), HalfX = 10, HalfZ = 8.5, GateSide = 1, Gate = 5,
		Zone = { X0 = -8, X1 = 8, Z0 = -1.4, Z1 = 6.6 },
		Obstacles = { { -8.2, 6.6, 1.7 }, { -9.2, -2.8, 0.5 }, { -4.2, -2.8, 0.5 }, { 0.8, -2.8, 0.5 }, { 6.4, -7.1, 2 } },
		Solids = {
			{ -4.2, 0.9, -6.7, 6.6, 1.8, 1.4 }, { -4.2, 2, -7.6, 10, 4.2, 0.3 }, { -9.2, 1.4, -5.4, 0.3, 2.6, 5.2 }, { 0.8, 1.4, -5.4, 0.3, 2.6, 5.2 }, { 6.4, 0.9, -7.1, 4, 1.8, 1.6 }, { -8.2, 0.8, 6.6, 2.7, 1.6, 1.9 },
		},
		Roofs = { { -4.2, 6.4, -5.2, 12, 0.3, 7.4 } },
		Straw = { -4.2, -4.6, 10, 5 },
	},
	Chicken = {
		Model = "KandangAyam", Title = "KANDANG AYAM", Subtitle = "Ayam kampung petelur",
		Center = Vector3.new(-71, 0, 114), HalfX = 8, HalfZ = 7, GateSide = -1, Gate = 3.8,
		Zone = { X0 = -7, X1 = 7, Z0 = -6, Z1 = 6 },
		Obstacles = { { -3.6, -4.4, 1 }, { -4.4, 4.6, 0.9 }, { 0.2, -5.4, 0.35 }, { 6.6, -5.4, 0.35 }, { 0.2, -1, 0.35 }, { 6.6, -1, 0.35 }, { 2.3, 0.9, 0.9 }, { 2.3, 2.3, 0.8 } },
		Solids = {
			{ 3.4, 4.2, -5.4, 6.4, 3.9, 0.3 }, { 0.2, 4.2, -3.2, 0.3, 3.9, 4.4 }, { 6.6, 4.2, -3.2, 0.3, 3.9, 4.4 }, { 3.4, 2.3, -3.2, 6.8, 0.3, 4.6 }, { 3.4, 4.2, -1, 6.4, 3.9, 0.3 },
			{ 0.2, 1.1, -5.4, 0.5, 2.3, 0.5 }, { 6.6, 1.1, -5.4, 0.5, 2.3, 0.5 }, { 0.2, 1.1, -1, 0.5, 2.3, 0.5 }, { 6.6, 1.1, -1, 0.5, 2.3, 0.5 }, { -3.6, 0.7, -4.4, 1.6, 1.5, 1.6 }, { -4.4, 0.5, 4.6, 1.4, 1.1, 1.4 },
			{ 2.3, 1.1, 1.1, 1.2, 0.2, 4.7, 0, 28.2 },
		},
		Roofs = { { 3.4, 7.2, -3.2, 8, 0.3, 6.6 } },
		Straw = { -1, 1, 9, 7 },
	},
}

local function buildPen(parent: Instance, pen: Pen): Folder
	local folder = Instance.new("Folder")
	folder.Name = pen.Model
	folder.Parent = parent
	local floorCF = CFrame.new(pen.Center + Vector3.new(0, PEN_FLOOR_Y, 0))
	local hx, hz = pen.HalfX, pen.HalfZ

	-- Lantai tanah padat setinggi Y = 0.6 (di atas rumput) + hamparan jerami
	local floor = makePart({ Name = "LantaiKandang", Size = Vector3.new(hx * 2 + 1.6, 1.7, hz * 2 + 1.6), CFrame = floorCF * CFrame.new(0, -0.85, 0), Color = Color3.fromRGB(146, 120, 88), Material = Enum.Material.Ground, Parent = folder })
	CollectionService:AddTag(floor, "LantaiKandang")
	makePart({ Name = "HamparanJerami", Size = Vector3.new(pen.Straw[3], 0.06, pen.Straw[4]), CFrame = floorCF * CFrame.new(pen.Straw[1], 0.02, pen.Straw[2]), Color = Color3.fromRGB(176, 150, 96), Material = Enum.Material.Ground, CanCollide = false, Parent = folder })

	local spareBoxes: { any } = {}
	local function solid(x: number, y: number, z: number, sx: number, sy: number, sz: number, name: string)
		local p = makePart({ Name = name, Size = Vector3.new(sx, sy, sz), CFrame = floorCF * CFrame.new(x, y, z), Color = Color3.new(1, 1, 1), Transparency = 1, Parent = folder })
		p.CastShadow = false
		return p
	end
	-- Pagar keliling dengan satu gerbang terbuka di sisi jalan setapak
	local g = pen.GateSide
	local wing = hz - pen.Gate / 2
	for _, f in ipairs({
		{ 0, -hz, hx * 2, 0.4 }, { 0, hz, hx * 2, 0.4 }, { -g * hx, 0, 0.4, hz * 2 },
		{ g * hx, -(pen.Gate / 2 + wing / 2), 0.4, wing }, { g * hx, pen.Gate / 2 + wing / 2, 0.4, wing },
	}) do
		solid(f[1], 1.8, f[2], f[3], 3.6, f[4], "TabrakanPagar")
		for _, y in ipairs({ 1.2, 2.6 }) do
			table.insert(spareBoxes, { f[1], y, f[2], math.max(f[3], 0.3), 0.3, math.max(f[4], 0.3) })
		end
	end
	for _, b in ipairs(pen.Solids) do
		local p = solid(b[1], b[2], b[3], b[4], b[5], b[6], "TabrakanKandang")
		if b[7] then
			p.CFrame = p.CFrame * CFrame.Angles(math.rad(b[8]), 0, math.rad(b[7]))
		else
			table.insert(spareBoxes, b)
		end
	end
	for _, b in ipairs(pen.Roofs) do
		solid(b[1], b[2], b[3], b[4], b[5], b[6], "AtapKandang")
		table.insert(spareBoxes, b)
	end
	placePenModel(folder, pen.Model, floorCF, spareBoxes)

	-- Papan nama kandang di sebelah gerbang, menghadap jalan setapak
	local boardCF = CFrame.lookAt(
		(floorCF * CFrame.new(g * (hx + 0.55), 0, -(pen.Gate / 2 + 2.9))).Position,
		(floorCF * CFrame.new(g * (hx + 9), 0, -(pen.Gate / 2 + 2.9))).Position
	)
	for _, px in ipairs({ -2, 2 }) do
		makePart({ Name = "TiangPapan", Size = Vector3.new(0.3, 5.4, 0.3), CFrame = boardCF * CFrame.new(px, 2, 0.12), Color = Color3.fromRGB(88, 66, 46), Material = Enum.Material.Wood, Parent = folder })
	end
	local board = makePart({ Name = "PapanNamaKandang", Size = Vector3.new(5, 1.5, 0.2), CFrame = boardCF * CFrame.new(0, 3.9, -0.12), Color = Color3.fromRGB(38, 78, 56), Material = Enum.Material.WoodPlanks, Parent = folder })
	local sg = Instance.new("SurfaceGui")
	sg.Name = "TulisanPapan"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 80
	sg.LightInfluence = 0.75
	sg.MaxDistance = 140
	sg.Parent = board
	for _, line in ipairs({ { pen.Title, 0.1, 0.48, Enum.Font.BuilderSansBold }, { pen.Subtitle, 0.62, 0.26, Enum.Font.BuilderSansMedium } }) do
		local row: any = line
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Position = UDim2.fromScale(0.04, row[2])
		lbl.Size = UDim2.fromScale(0.92, row[3])
		lbl.Font = row[4]
		lbl.Text = row[1]
		lbl.TextColor3 = Color3.fromRGB(232, 230, 216)
		lbl.TextScaled = true
		lbl.Parent = sg
	end
	return folder
end

local function buildLiveVillageLivestock(parent: Instance)
	local penFolder = Instance.new("Folder")
	penFolder.Name = "KandangTernakDesa"
	penFolder.Parent = parent
	for _, kind in ipairs({ "Cow", "Goat", "Sheep", "Chicken" }) do
		buildPen(penFolder, PENS[kind])
	end
	-- Panggung kandang kambing ikut menjadi pijakan hewan
	local deckZone: Zone = { X0 = -7.9, X1 = -5.2, Z0 = -4.6, Z1 = 1.4, Floor = PEN_FLOOR_Y + 2.7 }
	local deck = makePart({ Name = "LantaiPanggung", Size = Vector3.new(5.4, 0.2, 13), Position = PENS.Goat.Center + Vector3.new(-6.4, PEN_FLOOR_Y + 2.6, 0), Color = Color3.fromRGB(150, 126, 80), Material = Enum.Material.Wood, Transparency = 1, Parent = penFolder })
	CollectionService:AddTag(deck, "LantaiKandang")

	-- Jalan setapak tanah yang menghubungkan keempat gerbang
	for _, p in ipairs({ { -83, 125, 6, 50 }, { -81.2, 114, 4, 5 } }) do
		makePart({ Name = "JalanKandang", Size = Vector3.new(p[3], 0.5, p[4]), Position = Vector3.new(p[1], -0.09, p[2]), Color = Color3.fromRGB(140, 114, 82), Material = Enum.Material.Ground, Parent = penFolder })
	end

	-- Kotak Kompos Pupuk Organik Gratis di sisi timur kandang
	local compostBox = makePart({
		Name = "KotakKomposOrganik",
		Size = Vector3.new(3.8, 2.2, 3.0),
		Position = Vector3.new(-73.6, 1.15, 104.6),
		Color = Color3.fromRGB(118, 84, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = penFolder,
	})
	makePart({
		Name = "CompostSoilTop",
		Size = Vector3.new(3.4, 0.45, 2.6),
		Position = compostBox.Position + Vector3.new(0, 1.05, 0),
		Color = Color3.fromRGB(78, 56, 36),
		Material = Enum.Material.Mud,
		CanCollide = false,
		Parent = penFolder,
	})
	local cBB = Instance.new("BillboardGui")
	cBB.Size = UDim2.fromOffset(180, 38)
	cBB.StudsOffset = Vector3.new(0, 2.6, 0)
	cBB.MaxDistance = 60
	cBB.Parent = compostBox
	local cLbl = Instance.new("TextLabel")
	cLbl.Size = UDim2.fromScale(1, 1)
	cLbl.BackgroundTransparency = 1
	cLbl.Font = Enum.Font.BuilderSansBold
	cLbl.TextColor3 = Color3.fromRGB(246, 236, 186)
	cLbl.TextStrokeTransparency = 0.25
	cLbl.TextScaled = true
	cLbl.Text = "Kompos Ternak Organik"
	cLbl.Parent = cBB

	local cPrompt = Instance.new("ProximityPrompt")
	cPrompt.ActionText = "Ambil Pupuk Organik Gratis"
	cPrompt.ObjectText = "Kotak Kompos Kandang"
	cPrompt.HoldDuration = 0.25
	cPrompt.MaxActivationDistance = 11
	cPrompt.RequiresLineOfSight = false
	cPrompt.Parent = compostBox
	compostPromptRef = cPrompt

	-- === TERNAK ===
	-- Server hanya menentukan ke mana hewan berjalan & apa yang dilakukannya. Bentuk 3D dan animasinya
	-- dibuat di layar pemain oleh AnimalController, sehingga gerakannya mulus dan jaringan tetap ringan.
	type AnimalEntry = {
		Model: Model,
		Kind: string,
		Custom: boolean, -- true bila memakai model buatan sendiri dari ServerStorage/CustomAssets
		CenterY: number,
		Pos: Vector3,
		Target: Vector3,
		Yaw: number,
		Speed: number,
		State: string, -- "Walk" | "Graze" | "Idle"
		StateTimer: number,
		Pace: number, -- 1 = jalan santai, di atas itu berlari kecil
		Pen: Pen, -- kandang jenisnya sendiri
		Zone: Zone,
	}
	local KINDS: { [string]: any } = {
		Cow = { Slot = "TernakSapi", Height = 4.8, CenterY = 2.4, Anchor = Vector3.new(2, 3.4, 5.4), WalkSpeed = 2.1, TurnRate = 0.75, Radius = 2.6, GrazeTime = 7 },
		Goat = { Slot = "TernakKambing", Height = 3.4, CenterY = 1.6, Anchor = Vector3.new(1.2, 2.2, 3), WalkSpeed = 2.4, TurnRate = 1.6, Radius = 1.5, GrazeTime = 5 },
		Sheep = { Slot = "TernakDomba", Height = 3.3, CenterY = 1.5, Anchor = Vector3.new(1.4, 2, 3), WalkSpeed = 2.2, TurnRate = 1.3, Radius = 1.65, GrazeTime = 6 },
		Chicken = { Slot = "TernakAyam", Height = 2.0, CenterY = 0.85, Anchor = Vector3.new(0.8, 1.4, 1.2), WalkSpeed = 2.3, TurnRate = 3.6, Radius = 0.7, GrazeTime = 6 },
	}
	local animals: { AnimalEntry } = {}

	table.clear(animalPromptsRef)
	local function attachAnimalPrompt(model: Model, id: string, displayName: string, kind: string, fact: string)
		local host: BasePart? = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if not host then
			return
		end
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "PetAnimalPrompt"
		pr.ActionText = "Elus & Beri Pakan"
		pr.ObjectText = displayName
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.Parent = host
		table.insert(animalPromptsRef, {
			Prompt = pr,
			Id = id,
			Name = displayName,
			Kind = kind,
			Model = model,
			Fact = fact,
		})
	end

	local function pickTarget(kind: string, pen: Pen, zone: Zone): Vector3
		local k = KINDS[kind]
		for _ = 1, 12 do
			local x, z = zone.X0 + math.random() * (zone.X1 - zone.X0), zone.Z0 + math.random() * (zone.Z1 - zone.Z0)
			local free = true
			if not zone.Floor then
				for _, o in ipairs(pen.Obstacles) do
					if math.sqrt((x - o[1]) ^ 2 + (z - o[2]) ^ 2) < o[3] + k.Radius then
						free = false
						break
					end
				end
			end
			if free then
				return pen.Center + Vector3.new(x, 0, z)
			end
		end
		return pen.Center + Vector3.new((zone.X0 + zone.X1) / 2, 0, (zone.Z0 + zone.Z1) / 2)
	end

	local function placeAnimal(a: AnimalEntry)
		local cf = CFrame.new(a.Pos.X, (a.Zone.Floor or PEN_FLOOR_Y) + a.CenterY, a.Pos.Z) * CFrame.Angles(0, a.Yaw, 0)
		if a.Custom then
			a.Model:PivotTo(cf)
		elseif a.Model.PrimaryPart then
			a.Model.PrimaryPart.CFrame = cf
		end
	end

	local function buildAnimal(kind: string, idx: number, variant: number, x: number, z: number, scale: number?, zone: Zone?): AnimalEntry
		local k = KINDS[kind]
		local pen = PENS[kind]
		local size = scale or 1
		local model = CustomAssetService.CloneSlot(k.Slot, k.Height, true)
		local custom = model ~= nil
		local centerY = k.CenterY * size
		local m: Model
		if model then
			m = model
			if size ~= 1 then
				m:ScaleTo(m:GetScale() * size)
			end
			local _, bounds = m:GetBoundingBox()
			centerY = bounds.Y * 0.5
		else
			m = Instance.new("Model")
			-- Jangkar tak terlihat: tempat tombol sapa & balon emote; mesh aslinya ditempel oleh client
			m.PrimaryPart = makePart({
				Name = "Anchor",
				Size = k.Anchor * size,
				Position = pen.Center + Vector3.new(x, centerY, z),
				Color = Color3.new(1, 1, 1),
				Transparency = 1,
				CanCollide = false,
				Parent = m,
			})
			m:SetAttribute("Species", kind)
			m:SetAttribute("Variant", variant)
			m:SetAttribute("Seed", idx + (if kind == "Cow" then 20 elseif kind == "Sheep" then 10 elseif kind == "Goat" then 30 else 0))
			m:SetAttribute("BodyScale", size)
			m:SetAttribute("GroundOffset", centerY)
			m:SetAttribute("Mode", "Walk")
			m:SetAttribute("PetCount", 0)
		end
		m.Name = kind .. "_" .. tostring(idx)
		local entry: AnimalEntry = {
			Model = m, Kind = kind, Custom = custom, CenterY = centerY,
			Pos = pen.Center + Vector3.new(x, 0, z), Target = pickTarget(kind, pen, zone or pen.Zone),
			Yaw = idx * 1.7, Speed = 0, State = "Walk", StateTimer = 6 + idx, Pace = 1,
			Pen = pen, Zone = zone or pen.Zone,
		}
		placeAnimal(entry)
		m.Parent = penFolder
		if not custom then
			CollectionService:AddTag(m, "HewanTernak")
		end
		liveAnimalsById[kind .. "_" .. tostring(idx)] = entry
		table.insert(animals, entry)
		return entry
	end

	for i, spot in ipairs({ { -5, 0 }, { -2, 3 }, { 0, -3 }, { 5, 3 }, { -5, -1.8 }, { 4, 5 } }) do
		local entry = buildAnimal("Chicken", i, i, spot[1], spot[2], if i > 4 then 0.86 else 1)
		if i <= 3 then
			attachAnimalPrompt(
				entry.Model,
				"Chicken_" .. tostring(i),
				"Ayam Kampung #" .. tostring(i),
				"Chicken",
				"Kotoran ayam kaya Nitrogen (N) yang sangat baik untuk mempercepat pertumbuhan daun sayuran!"
			)
		end
	end
	for i, spot in ipairs({ { 5, -2 }, { 4, 4 }, { 7, 1 }, { -6.4, -2 } }) do
		local entry = buildAnimal("Goat", i, i, spot[1], spot[2], if i == 3 then 0.74 else 1, if i == 4 then deckZone else nil)
		attachAnimalPrompt(
			entry.Model,
			"Goat_" .. tostring(i),
			if i == 3 then "Anak Kambing" else "Kambing Kacang #" .. tostring(i),
			"Goat",
			"Kotoran kambing berbutir keras. Hancurkan dan fermentasikan dulu supaya haranya mudah diserap tanaman!"
		)
	end
	for i, spot in ipairs({ { -5, 2 }, { 1, 5 }, { 5, 1 } }) do
		local entry = buildAnimal("Sheep", i, i, spot[1], spot[2])
		attachAnimalPrompt(
			entry.Model,
			"Sheep_" .. tostring(i),
			"Domba Wol #" .. tostring(i),
			"Sheep",
			"Pupuk kandang domba mengandung Kalium (K) tinggi yang membuat buah tomat, cabai, dan stroberi lebih manis!"
		)
	end
	for i, spot in ipairs({ { -8, 4 }, { 8, 3 }, { 1, 5 } }) do
		local entry = buildAnimal("Cow", i, if i == 1 then 1 else 2, spot[1], spot[2], if i == 3 then 0.62 else 1)
		attachAnimalPrompt(
			entry.Model,
			"Cow_" .. tostring(i),
			if i == 1 then "Sapi Perah" elseif i == 2 then "Sapi Bali" else "Anak Sapi Bali",
			"Cow",
			"Sistem integrasi ternak-tanaman memanfaatkan kompos sapi untuk memperbaiki struktur tanah & mengurangi pupuk kimia!"
		)
	end

	local function setState(a: AnimalEntry, state: string, seconds: number)
		a.State = state
		a.StateTimer = seconds
		if not a.Custom then
			a.Model:SetAttribute("Mode", state)
		end
	end

	local function stepAnimal(a: AnimalEntry, dt: number)
		local k = KINDS[a.Kind]
		a.StateTimer -= dt
		local wanted = 0
		if a.State == "Walk" then
			local dx, dz = a.Target.X - a.Pos.X, a.Target.Z - a.Pos.Z
			local dist = math.sqrt(dx * dx + dz * dz)
			if dist < 0.9 or a.StateTimer <= 0 then
				if math.random() < 0.68 then
					setState(a, "Graze", k.GrazeTime * (0.7 + math.random() * 0.9))
				else
					setState(a, "Idle", 2.5 + math.random() * 3.5)
				end
			else
				-- Arah tujuan + dorongan halus menjauhi hewan lain, palung, dan tiang
				local sx, sz = dx / dist, dz / dist
				local function avoid(ox: number, oz: number, gap: number)
					local ax, az = a.Pos.X - ox, a.Pos.Z - oz
					local d = math.sqrt(ax * ax + az * az)
					if d < gap + 1.6 and d > 0.01 then
						local push = ((gap + 1.6 - d) / 1.6) ^ 2 * 1.8
						-- Sedikit menyamping supaya memutar, bukan berhenti berhadapan
						sx += (ax / d - az / d * 0.5) * push
						sz += (az / d + ax / d * 0.5) * push
					end
				end
				for _, other in ipairs(animals) do
					if other ~= a and other.Pen == a.Pen and other.Zone == a.Zone then
						avoid(other.Pos.X, other.Pos.Z, k.Radius + KINDS[other.Kind].Radius)
					end
				end
				if not a.Zone.Floor then
					for _, o in ipairs(a.Pen.Obstacles) do
						avoid(a.Pen.Center.X + o[1], a.Pen.Center.Z + o[2], o[3] + k.Radius)
					end
				end
				local diff = (math.atan2(-sx, -sz) - a.Yaw + math.pi) % (math.pi * 2) - math.pi
				a.Yaw += math.clamp(diff * 2.2, -k.TurnRate, k.TurnRate) * dt
				-- Melambat saat berbelok tajam dan menjelang tiba
				wanted = k.WalkSpeed * a.Pace * math.clamp(math.cos(diff), 0.3, 1) * math.clamp(dist / 1.8, 0.45, 1)
			end
		elseif a.StateTimer <= 0 then
			a.Target = pickTarget(a.Kind, a.Pen, a.Zone)
			a.Pace = if math.random() < 0.28 then 1.55 + math.random() * 0.3 else 0.9 + math.random() * 0.25
			setState(a, "Walk", 9 + math.random() * 5)
		end

		local before = a.Speed
		a.Speed += (wanted - a.Speed) * (1 - math.exp(-3.2 * dt))
		if a.Speed < 0.04 and wanted == 0 then
			a.Speed = 0
			if before == 0 then
				return -- diam: tidak perlu mengirim apa pun lewat jaringan
			end
		end
		local x = a.Pos.X - math.sin(a.Yaw) * a.Speed * dt
		local z = a.Pos.Z - math.cos(a.Yaw) * a.Speed * dt
		a.Pos = Vector3.new(
			math.clamp(x, a.Pen.Center.X + a.Zone.X0 - 0.4, a.Pen.Center.X + a.Zone.X1 + 0.4),
			0,
			math.clamp(z, a.Pen.Center.Z + a.Zone.Z0 - 0.4, a.Pen.Center.Z + a.Zone.Z1 + 0.4)
		)
		placeAnimal(a)
	end

	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 1 / 15 then
			return
		end
		local step = math.min(accum, 0.25)
		accum = 0
		for _, a in ipairs(animals) do
			if a.Model.Parent then
				stepAnimal(a, step)
			end
		end
	end)
end

local function buildFishingPiers(parent: Instance)
	table.clear(fishingPromptsRef)
	local pierSpecs = {
		{ Name = "Dermaga Sungai Barat", Pos = Vector3.new(VillageLayout.WestRiverX(-44) + VillageLayout.WestRiverHalf(-44) - 0.4, 0, -44), Look = Vector3.new(VillageLayout.WestRiverX(-44), 0, -44) },
		{ Name = "Dermaga Sungai Selatan", Pos = Vector3.new(46, 0, VillageLayout.SouthRiverZ(46) - VillageLayout.SouthRiverHalf(46) + 0.4), Look = Vector3.new(46, 0, VillageLayout.SouthRiverZ(46)) },
	}
	for idx, spec in ipairs(pierSpecs) do
		local m = Instance.new("Model")
		m.Name = "DermagaPancing_" .. tostring(idx)
		m.Parent = parent
		local cf = CFrame.lookAt(spec.Pos, spec.Look)

		-- Dek papan kayu menjorok 9 stud ke atas sungai dalam
		local deck = makePart({
			Name = "PierDeck",
			Size = Vector3.new(6.8, 0.55, 10.5),
			CFrame = cf * CFrame.new(0, 0.45, -4.4),
			Color = Color3.fromRGB(142, 102, 64),
			Material = Enum.Material.WoodPlanks,
			Parent = m,
		})
		-- 4 tiang pancang tertanam dalam sampai dasar sungai (-17.8 stud -> 0% melayang!)
		for _, px in ipairs({ -3.0, 3.0 }) do
			for _, pz in ipairs({ -1.2, -8.8 }) do
				makePart({
					Name = "PierPiling",
					Size = Vector3.new(0.75, 21.0, 0.75),
					CFrame = cf * CFrame.new(px, -7.9, pz),
					Color = Color3.fromRGB(96, 66, 40),
					Material = Enum.Material.Wood,
					Parent = m,
				})
			end
		end
		-- Lentera dermaga di tiang belakang-kiri (agar tidak menyilaukan kamera saat memancing!) & joran bambu bersandar
		makePart({
			Name = "PierLantern",
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = cf * CFrame.new(-3.0, 2.95, -1.2),
			Color = Color3.fromRGB(206, 172, 112),
			Material = Enum.Material.SmoothPlastic,
			Shape = Enum.PartType.Ball,
			CanCollide = false,
			Parent = m,
		})
		makePart({
			Name = "FishingRodProp",
			Size = Vector3.new(0.14, 0.14, 6.4),
			CFrame = cf * CFrame.new(-2.4, 2.3, -7.8) * CFrame.Angles(math.rad(-26), math.rad(14), 0),
			Color = Color3.fromRGB(184, 148, 86),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = m,
		})

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(180, 36)
		bb.StudsOffset = Vector3.new(0, 3.4, 0)
		bb.MaxDistance = 65
		bb.Parent = deck
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextColor3 = Color3.fromRGB(224, 246, 255)
		lbl.TextStrokeTransparency = 0.25
		lbl.TextScaled = true
		lbl.Text = spec.Name
		lbl.Parent = bb

		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Memancing di Sungai"
		pr.ObjectText = spec.Name
		pr.HoldDuration = 0
		pr.MaxActivationDistance = 11
		pr.RequiresLineOfSight = false
		pr.Parent = deck
		local standPos = (cf * CFrame.new(0, 0.78, -7.8)).Position
		local waterPos = (cf * CFrame.new(0, -1.78, -22.5)).Position
		table.insert(fishingPromptsRef, {
			Prompt = pr,
			SpotName = spec.Name,
			StandPos = standPos,
			WaterPos = waterPos,
		})
	end
end

-- Reaksi Emote Lucu & Menoleh Senang saat Hewan Ternak Dielus Pemain!
function VillageDetailBuilder.TriggerAnimalPetReaction(animalId: string, _player: Player)
	local a = liveAnimalsById[animalId]
	if not a or not a.Model or not a.Model.Parent then
		return
	end

	-- Berhenti sejenak; kepala yang menoleh halus ke pemain dianimasikan oleh AnimalController
	a.State = "Idle"
	a.StateTimer = 4.6
	if not a.Custom then
		a.Model:SetAttribute("Mode", "Idle")
		a.Model:SetAttribute("PetCount", (a.Model:GetAttribute("PetCount") or 0) + 1)
	end

	local anchorPart = a.Model.PrimaryPart or a.Model:FindFirstChildWhichIsA("BasePart", true)
	if not anchorPart then
		return
	end

	local phrasesByKind: { [string]: { string } } = {
		Cow = { "Mooo~", "Mooo~ Segar sekali!", "Mooo~ Terima kasih!" },
		Goat = { "Mbeeek~", "Mbeeek~ Daunnya enak!", "Mbeeek~ Lagi, dong!" },
		Sheep = { "Mbeee~", "Mbeee~ Wol hangat!", "Mbeee~ Senang disapa!" },
		Chicken = { "Petok-petok~", "Kukuruyuk~", "Petok~ Kenyang!" },
	}
	local list = phrasesByKind[a.Kind] or { "Senang~" }
	local text = list[math.random(1, #list)]

	local oldBB = anchorPart:FindFirstChild("AnimalEmoteBubble")
	if oldBB then
		oldBB:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "AnimalEmoteBubble"
	bb.Size = UDim2.fromOffset(172, 40)
	bb.StudsOffset = Vector3.new(0, if a.Kind == "Cow" then 3.8 elseif a.Kind == "Sheep" or a.Kind == "Goat" then 3.0 else 2.2, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 48
	bb.Parent = anchorPart

	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.fromRGB(252, 246, 232)
	pill.BackgroundTransparency = 0.06
	pill.BorderSizePixel = 0
	pill.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 14)
	cr.Parent = pill
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(214, 166, 98)
	st.Thickness = 1.6
	st.Parent = pill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, 0)
	lbl.Position = UDim2.fromOffset(6, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromRGB(64, 48, 34)
	lbl.Text = text
	lbl.Parent = pill

	-- Semburan partikel hati lembut hangat di atas kepala hewan
	local heartAtt = Instance.new("Attachment")
	heartAtt.Position = Vector3.new(0, if a.Kind == "Cow" then 2.4 else 1.5, 0)
	heartAtt.Parent = anchorPart
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 134, 154)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 142)),
	})
	pe.LightEmission = 0.35
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(0.9, 1.4)
	pe.Speed = NumberRange.new(2.2, 4.2)
	pe.SpreadAngle = Vector2.new(35, 35)
	pe.Rate = 0
	pe.Parent = heartAtt
	pe:Emit(10)

	Debris:AddItem(bb, 3.2)
	Debris:AddItem(heartAtt, 2.0)
end

-- 10. TANDA PETUNJUK PAPAN KAYU REALISTIS DI 5 PERSIMPANGAN JALAN DESA & HUTAN!
-- Tiang papan arah (mesh TiangPetunjuk + BilahArah). Tiap bilah diputar tepat ke arah tujuannya, dan tiangnya
-- digeser ke bahu jalan supaya tidak menghalangi pemain maupun sepeda.
local function buildCrossroadsSignpost(parent: Instance, name: string, near: Vector3, blades: { { Text: string, To: Vector3 } })
	local spot = TerrainBuilder.ClearSpot(near.X, near.Z, 1.6)
	local pos = Vector3.new(spot.X, TerrainBuilder.GetGroundY(spot.X, spot.Z), spot.Z)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	placeShared(m, "TiangPetunjuk", CFrame.new(pos) * CFrame.Angles(0, (pos.X * 0.37) % 0.6 - 0.3, 0), 1, Vector3.new(0.6, 9.6, 0.6), Color3.fromRGB(104, 76, 48))
	makePart({ Name = "TabrakanTiang", Size = Vector3.new(1.1, 9, 1.1), Position = pos + Vector3.new(0, 4.4, 0), Color = Color3.new(1, 1, 1), Transparency = 1, Parent = m })

	for idx, blade in ipairs(blades) do
		local bladeAt = pos + Vector3.new(0, 8.0 - (idx - 1) * 1.2, 0)
		local dx, dz = blade.To.X - pos.X, blade.To.Z - pos.Z
		local bladeCF = CFrame.new(bladeAt) * CFrame.Angles(0, math.atan2(-dz, dx), 0) * CFrame.new(0.15, 0, -0.42)
		placeShared(m, "BilahArah", bladeCF, 1, Vector3.new(5.4, 0.92, 0.24), Color3.fromRGB(138, 104, 68))
		-- Pelat tipis tak terlihat pembawa tulisan di kedua muka bilah
		local plate = makePart({
			Name = "TulisanArah_" .. tostring(idx),
			Size = Vector3.new(4.5, 0.86, 0.27),
			CFrame = bladeCF * CFrame.new(1.55, 0, 0),
			Color = Color3.fromRGB(138, 104, 68),
			Transparency = 1,
			CanCollide = false,
			Parent = m,
		})
		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 60
			sg.LightInfluence = 0.7
			sg.Parent = plate
			local txt = Instance.new("TextLabel")
			txt.Size = UDim2.new(1, -20, 1, -14)
			txt.Position = UDim2.fromOffset(10, 7)
			txt.BackgroundTransparency = 1
			txt.Font = Enum.Font.BuilderSansBold
			txt.TextScaled = true
			txt.TextColor3 = Color3.fromRGB(244, 232, 204)
			txt.TextStrokeColor3 = Color3.fromRGB(46, 32, 20)
			txt.TextStrokeTransparency = 0.5
			txt.Text = blade.Text
			txt.Parent = sg
		end
	end
end

local function buildVillageSignposts(parent: Instance)
	local signFolder = Instance.new("Folder")
	signFolder.Name = "PapanPetunjukPersimpangan"
	signFolder.Parent = parent
	local plaza = Vector3.new(VillageLayout.Plaza.X, 0, VillageLayout.Plaza.Z)
	local function v(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end

	buildCrossroadsSignpost(signFolder, "PapanArah_AlunSelatan", v(12, 3), {
		{ Text = "Alun-alun", To = plaza },
		{ Text = "Kebun Utama", To = v(-8, 60) },
		{ Text = "Hutan & Gubuk Tua", To = v(4, 120) },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_AlunBarat", v(-46, -20), {
		{ Text = "Toko Bibit", To = VillageLayout.FrontOf(VillageLayout.Shops.TokoBibit, 14) },
		{ Text = "Dermaga & Jembatan", To = v(-122, -11) },
		{ Text = "Alun-alun", To = plaza },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_AlunBaratLaut", v(-38, -82), {
		{ Text = "Balai Warga", To = v(-48, -104) },
		{ Text = "Gang Pojok", To = v(-44, -130) },
		{ Text = "Alun-alun", To = plaza },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_GangUtara", v(14, -112), {
		{ Text = "Toko Peralatan", To = v(38, -134) },
		{ Text = "Bukit Kincir Angin", To = v(0, -146) },
		{ Text = "Alun-alun", To = plaza },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_AlunTimur", v(50, -36), {
		{ Text = "Pasar Desa", To = VillageLayout.FrontOf(VillageLayout.Shops.PasarDesa, 14) },
		{ Text = "Toko Obat Tanaman", To = v(120, -30) },
		{ Text = "Alun-alun", To = plaza },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangTimur", v(126, -8), {
		{ Text = "Laboratorium Tua", To = v(170, -8) },
		{ Text = "Toko Obat Tanaman", To = v(116, 16) },
		{ Text = "Pasar & Alun-alun", To = v(100, -42) },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangTenggara", v(116, 42), {
		{ Text = "Toko Obat Tanaman", To = v(114, 66) },
		{ Text = "Rimba Timur", To = v(150, 42) },
		{ Text = "Alun-alun", To = v(114, 4) },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangKebunTernak", v(-94, 34), {
		{ Text = "Kincir Air", To = v(-122, 26) },
		{ Text = "Kandang Ternak", To = v(-88, 90) },
		{ Text = "Kebun & Alun-alun", To = v(-88, 6) },
	})
	-- Gerbang hutan selatan & simpang gubuk tua
	local gateX, hutX = TerrainBuilder.GetSouthRoadX(136), TerrainBuilder.GetSouthRoadX(632)
	buildCrossroadsSignpost(signFolder, "PapanArah_GerbangHutan", v(gateX + 13, 136), {
		{ Text = "Desa Harmoni", To = v(0, 100) },
		{ Text = "Jembatan & Gubuk Tua", To = v(TerrainBuilder.GetSouthRoadX(172), 172) },
	})
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangGubukHutan", v(hutX + 13, 622), {
		{ Text = "Gubuk Petani Tua", To = TerrainBuilder.GetForestHutPos() },
		{ Text = "Desa Harmoni", To = v(TerrainBuilder.GetSouthRoadX(590), 590) },
		{ Text = "TANIRO & Hutan Kabut", To = v(TerrainBuilder.GetSouthRoadX(676), 676) },
	})
end

function VillageDetailBuilder.Build(root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "DetailPedesaanAsli"
	folder.Parent = root

	buildVillageWell(folder, Vector3.new(44, 0, 0.5))
	buildVillageWell(folder, Vector3.new(-100, 0, 44))
	buildPosRonda(folder, Vector3.new(24, 0, 126))
	buildScarecrow(folder, Vector3.new(-48, 0, 56), 35)
	buildScarecrow(folder, Vector3.new(-86, 0, 240), -25)
	buildScarecrow(folder, Vector3.new(94, 0, 196), 20)
	buildMarketAndFarmProps(folder)
	buildRiverBanks(folder)
	buildVillageFloraTufts(folder)
	buildLiveVillageLivestock(folder)
	buildFishingPiers(folder)
	buildVillageSignposts(folder)

	-- 10. PAPAN PREDIKSI CUACA & REKOMENDASI TANAM (di tepi jalan sebelah timur Kebun Utama)
	local boardPos = Vector3.new(-14.2, TerrainBuilder.GetGroundY(-14.2, 33), 33)
	local boardModel = Instance.new("Model")
	boardModel.Name = "PapanPrediksiCuacaDesa"
	boardModel.Parent = folder
	local boardCF = CFrame.lookAt(boardPos, Vector3.new(0, boardPos.Y, 33))

	placePenModel(boardModel, "PapanCuaca", boardCF, { { -3.75, 4, 0, 0.5, 8.2, 0.5 }, { 3.75, 4, 0, 0.5, 8.2, 0.5 }, { 0, 8.5, 0, 9.2, 0.4, 3 } })
	for _, px in ipairs({ -3.75, 3.75 }) do
		makePart({ Name = "ForecastPost", Size = Vector3.new(0.5, 8.2, 0.5), CFrame = boardCF * CFrame.new(px, 4, 0), Transparency = 1, Color = Color3.new(1, 1, 1), Parent = boardModel })
	end
	local panel = makePart({
		Name = "ForecastPanel",
		Size = Vector3.new(6.8, 4.1, 0.36),
		CFrame = boardCF * CFrame.new(0, 5.1, 0),
		Color = Color3.fromRGB(30, 44, 38),
		Material = Enum.Material.Wood,
		Parent = boardModel,
	})

	local sgui = Instance.new("SurfaceGui")
	sgui.Face = Enum.NormalId.Front
	sgui.CanvasSize = Vector2.new(680, 410)
	sgui.LightInfluence = 0.25
	sgui.Parent = panel

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(24, 38, 34)
	bg.BorderSizePixel = 0
	bg.Parent = sgui

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -24, 0, 62)
	header.Position = UDim2.fromOffset(12, 12)
	header.BackgroundColor3 = Color3.fromRGB(48, 96, 68)
	header.Font = Enum.Font.BuilderSansBold
	header.TextSize = 36
	header.TextColor3 = Color3.fromRGB(255, 244, 206)
	header.Text = "Stasiun Prediksi Cuaca Kebun"
	header.Parent = bg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 14)
	hc.Parent = header

	local curLbl = Instance.new("TextLabel")
	curLbl.Size = UDim2.new(1, -36, 0, 66)
	curLbl.Position = UDim2.fromOffset(18, 90)
	curLbl.BackgroundColor3 = Color3.fromRGB(34, 54, 48)
	curLbl.Font = Enum.Font.BuilderSansBold
	curLbl.TextSize = 30
	curLbl.TextColor3 = Color3.fromRGB(244, 252, 246)
	curLbl.Text = "Sekarang: Cerah Hangat"
	curLbl.Parent = bg
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 12)
	cc.Parent = curLbl

	local nextLbl = Instance.new("TextLabel")
	nextLbl.Size = UDim2.new(1, -36, 0, 66)
	nextLbl.Position = UDim2.fromOffset(18, 170)
	nextLbl.BackgroundColor3 = Color3.fromRGB(44, 68, 56)
	nextLbl.Font = Enum.Font.BuilderSansBold
	nextLbl.TextSize = 30
	nextLbl.TextColor3 = Color3.fromRGB(255, 228, 124)
	nextLbl.Text = "Prediksi Berikutnya: Sejuk Berangin"
	nextLbl.Parent = bg
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0, 12)
	nc.Parent = nextLbl

	local tipLbl = Instance.new("TextLabel")
	tipLbl.Size = UDim2.new(1, -36, 0, 138)
	tipLbl.Position = UDim2.fromOffset(18, 250)
	tipLbl.BackgroundColor3 = Color3.fromRGB(250, 244, 224)
	tipLbl.Font = Enum.Font.BuilderSansMedium
	tipLbl.TextSize = 24
	tipLbl.TextWrapped = true
	tipLbl.TextColor3 = Color3.fromRGB(42, 54, 44)
	tipLbl.Text = "Rekomendasi Bibit: Siapkan Stroberi & Jagung untuk cuaca berikutnya!"
	tipLbl.Parent = bg
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 12)
	tc.Parent = tipLbl

	weatherBoardLabels = {
		Current = curLbl,
		Next = nextLbl,
		Tip = tipLbl,
	}

	local wPrompt = Instance.new("ProximityPrompt")
	wPrompt.ActionText = "Baca Ramalan Cuaca & Bibit"
	wPrompt.ObjectText = "Papan Prediksi Cuaca"
	wPrompt.HoldDuration = 0
	wPrompt.MaxActivationDistance = 11
	wPrompt.RequiresLineOfSight = false
	wPrompt.Parent = panel
	weatherBoardPromptRef = wPrompt
end

return VillageDetailBuilder
