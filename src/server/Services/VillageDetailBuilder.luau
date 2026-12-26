--!strict
-- ServerScriptService/Services/VillageDetailBuilder.luau
-- Detail pedesaan asli Indonesia × Studio Ghibli:
--   * Kincir Air kayu 8-jari-jari berputar LANGSUNG DI DALAM AIR Sungai Barat (X = -137.5, bukan di tanah!)
--   * Rerumputan hias, pakis, semak, & bunga liar alami di seluruh desa
--   * Pos Ronda dengan kentongan bambu, Sumur timba batu kali, Orang-orangan sawah, Saung sawah
--   * Peti sayur/buah realistis, tumpukan jerami, gerobak kebun, batu pijakan & batu sungai organik

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local CustomAssetService = require(script.Parent:WaitForChild("CustomAssetService"))

local VillageDetailBuilder = {}
local compostPromptRef: ProximityPrompt? = nil
local fishingPromptsRef: { { Prompt: ProximityPrompt, SpotName: string, StandPos: Vector3, WaterPos: Vector3 } } = {}
local animalPromptsRef: { { Prompt: ProximityPrompt, Id: string, Name: string, Kind: string, Model: Model, Fact: string } } = {}
local liveAnimalsById: { [string]: any } = {}
local weatherBoardPromptRef: ProximityPrompt? = nil
local weatherBoardLabels: { Current: TextLabel?, Next: TextLabel?, Tip: TextLabel? } = {}

function VillageDetailBuilder.GetCompostPrompt(): ProximityPrompt?
	return compostPromptRef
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
local function buildWaterwheel(parent: Instance, millCenter: Vector3)
	local model = Instance.new("Model")
	model.Name = "KincirAirSungai"
	model.Parent = parent

	-- Pondasi batu kali tebal menancap dalam sampai dasar sungai (Y = -17.5..+2.6) -> 0% melayang di sungai dalam!
	makePart({
		Name = "MillStoneFoundation",
		Size = Vector3.new(11.5, 20.2, 13.0),
		Position = millCenter + Vector3.new(0, -7.5, 0),
		Color = Color3.fromRGB(128, 126, 120),
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	-- Badan rumah penggilingan kayu tradisional
	makePart({
		Name = "MillBody",
		Size = Vector3.new(10.0, 7.2, 11.4),
		Position = millCenter + Vector3.new(0.4, 6.2, 0),
		Color = Color3.fromRGB(224, 206, 174),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	-- Balok kayu penyangga sudut dinding
	for _, dx in ipairs({ -4.6, 5.2 }) do
		for _, dz in ipairs({ -5.5, 5.5 }) do
			makePart({
				Name = "MillTimber",
				Size = Vector3.new(0.65, 7.4, 0.65),
				Position = millCenter + Vector3.new(dx, 6.2, dz),
				Color = Color3.fromRGB(108, 74, 46),
				Material = Enum.Material.Wood,
				Parent = model,
			})
		end
	end
	-- Jendela hangat di rumah penggilingan
	makePart({
		Name = "MillWindow",
		Size = Vector3.new(0.4, 2.4, 2.4),
		Position = millCenter + Vector3.new(5.5, 6.4, 0),
		Color = Color3.fromRGB(255, 228, 158),
		Material = Enum.Material.Neon,
		Parent = model,
	})
	-- Atap pelana miring
	makePart({
		Name = "MillRoofL",
		Size = Vector3.new(7.6, 0.75, 13.8),
		CFrame = CFrame.new(millCenter + Vector3.new(-2.4, 11.2, 0)) * CFrame.Angles(0, 0, math.rad(28)),
		Color = Color3.fromRGB(142, 84, 58),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})
	makePart({
		Name = "MillRoofR",
		Size = Vector3.new(7.6, 0.75, 13.8),
		CFrame = CFrame.new(millCenter + Vector3.new(3.2, 11.2, 0)) * CFrame.Angles(0, 0, math.rad(-28)),
		Color = Color3.fromRGB(142, 84, 58),
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})

	-- Penyangga poros kayu yang menjorok dari dinding ke atas aliran sungai (X = -139.8)
	local wheelCenterX = -137.5
	local wheelCenterY = 1.65
	local wheelCenterZ = millCenter.Z

	-- Tiang pancang batu + pondasi dasar tertanam dalam sampai dasar sungai (Y = -19.2 -> 0% melayang di bawah air!)
	makePart({
		Name = "OuterAxlePierStone",
		Size = Vector3.new(2.4, 21.0, 2.8),
		Position = Vector3.new(wheelCenterX - 2.4, -8.7, wheelCenterZ),
		Color = Color3.fromRGB(118, 120, 116),
		Material = Enum.Material.Cobblestone,
		Parent = model,
	})
	makePart({
		Name = "OuterAxlePierFooting",
		Size = Vector3.new(3.6, 3.2, 4.0),
		Position = Vector3.new(wheelCenterX - 2.4, -15.6, wheelCenterZ),
		Color = Color3.fromRGB(102, 104, 100),
		Material = Enum.Material.Slate,
		Parent = model,
	})
	makePart({
		Name = "OuterAxleBracket",
		Size = Vector3.new(1.2, 1.4, 2.0),
		Position = Vector3.new(wheelCenterX - 2.4, wheelCenterY, wheelCenterZ),
		Color = Color3.fromRGB(96, 66, 42),
		Material = Enum.Material.Wood,
		Parent = model,
	})

	-- Poros panjang dari rumah penggilingan (X = -129.5) menembus sampai penyangga luar (X = -140.0)
	local axleLength = math.abs((millCenter.X - 4.2) - (wheelCenterX - 2.5))
	local axleMidX = ((millCenter.X - 4.2) + (wheelCenterX - 2.5)) / 2
	makePart({
		Name = "WaterwheelAxleShaft",
		Size = Vector3.new(axleLength, 1.15, 1.15),
		Position = Vector3.new(axleMidX, wheelCenterY, wheelCenterZ),
		Color = Color3.fromRGB(98, 66, 40),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	-- Hub Kincir Air tepat di atas aliran sungai (X = -137.5, Y = 1.65) -> radius 4.45 -> ujung bawah di Y = -2.80 (DI DALAM AIR Y = -1.8!)
	local hub = makePart({
		Name = "WaterwheelHub",
		Size = Vector3.new(3.4, 1.85, 1.85),
		Position = Vector3.new(wheelCenterX, wheelCenterY, wheelCenterZ),
		Color = Color3.fromRGB(108, 72, 44),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})

	local wheelRadius = 4.45
	local wheelParts: { { Part: BasePart, Offset: CFrame } } = {}
	local spokeCount = 8

	for i = 0, spokeCount - 1 do
		local angle = math.rad(i * (360 / spokeCount))
		local nextAngle = math.rad((i + 1) * (360 / spokeCount))
		local midAngle = (angle + nextAngle) / 2

		-- 2 jari-jari kiri-kanan roda kayu
		for _, sx in ipairs({ -1.15, 1.15 }) do
			local spoke = makePart({
				Name = "Spoke_" .. tostring(i + 1),
				Size = Vector3.new(0.32, 0.42, wheelRadius),
				Color = Color3.fromRGB(118, 80, 48),
				Material = Enum.Material.Wood,
				CanCollide = false,
				Parent = model,
			})
			local spokeOff = CFrame.Angles(angle, 0, 0) * CFrame.new(sx, 0, wheelRadius * 0.5)
			spoke.CFrame = hub.CFrame * spokeOff
			table.insert(wheelParts, { Part = spoke, Offset = spokeOff })

			-- Ring velg kayu luar (oktagonal halus)
			local chordLen = 2 * (wheelRadius * 0.86) * math.sin(math.pi / spokeCount) + 0.35
			local rim = makePart({
				Name = "Rim_" .. tostring(i + 1),
				Size = Vector3.new(0.34, chordLen, 0.55),
				Color = Color3.fromRGB(132, 92, 56),
				Material = Enum.Material.WoodPlanks,
				CanCollide = false,
				Parent = model,
			})
			local rimOff = CFrame.Angles(midAngle, 0, 0) * CFrame.new(sx, 0, wheelRadius * 0.86)
			rim.CFrame = hub.CFrame * rimOff
			table.insert(wheelParts, { Part = rim, Offset = rimOff })
		end

		-- Bilah dayung air lebar yang mencelup dan mengangkat air sungai!
		local blade = makePart({
			Name = "Paddle_" .. tostring(i + 1),
			Size = Vector3.new(2.75, 1.25, 0.28),
			Color = Color3.fromRGB(152, 108, 66),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = model,
		})
		local bladeOff = CFrame.Angles(angle, 0, 0) * CFrame.new(0, 0, wheelRadius) * CFrame.Angles(math.rad(15), 0, 0)
		blade.CFrame = hub.CFrame * bladeOff
		table.insert(wheelParts, { Part = blade, Offset = bladeOff })
	end

	-- Buih putih & cipratan air tepat di permukaan Sungai Barat (Y = -1.75) di bawah kincir!
	local foamPart = makePart({
		Name = "WaterwheelFoam",
		Size = Vector3.new(3.8, 0.16, 5.2),
		Position = Vector3.new(wheelCenterX, -1.72, wheelCenterZ),
		Color = Color3.fromRGB(232, 248, 255),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.42,
		CanCollide = false,
		Parent = model,
	})
	local splash = Instance.new("ParticleEmitter")
	splash.Color = ColorSequence.new(Color3.fromRGB(228, 248, 255))
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0.12),
	})
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Lifetime = NumberRange.new(0.55, 0.95)
	splash.Rate = 18
	splash.Speed = NumberRange.new(3.5, 7.5)
	splash.SpreadAngle = Vector2.new(50, 50)
	splash.Acceleration = Vector3.new(0, -16, 0)
	splash.Parent = foamPart

	-- Putaran halus real-time mengikuti arus sungai!
	local wheelAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		wheelAccum += dt
		if wheelAccum < 0.05 then
			return
		end
		local stepDt = wheelAccum
		wheelAccum = 0
		if hub.Parent then
			hub.CFrame = hub.CFrame * CFrame.Angles(stepDt * 0.95, 0, 0)
			for _, item in ipairs(wheelParts) do
				item.Part.CFrame = hub.CFrame * item.Offset
			end
		end
	end)
end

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

	local crates = {
		{ Vector3.new(20, 0.25, -32), Color3.fromRGB(224, 68, 56) },
		{ Vector3.new(23, 0.25, -32), Color3.fromRGB(246, 206, 74) },
		{ Vector3.new(26, 0.25, -32), Color3.fromRGB(94, 172, 84) },
		{ Vector3.new(-26, 0.25, -26), Color3.fromRGB(234, 96, 46) },
		{ Vector3.new(-29, 0.25, -26), Color3.fromRGB(232, 72, 102) },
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
		Vector3.new(-90, 1.05, 68),
		Vector3.new(-87, 1.05, 71),
		Vector3.new(-88.5, 3.05, 69.5),
		Vector3.new(-90, 1.05, 82),
	}
	for idx, hp in ipairs(hayPositions) do
		makePart({
			Name = "HayBale_" .. tostring(idx),
			Size = Vector3.new(3.4, 2.1, 2.4),
			CFrame = CFrame.new(hp) * CFrame.Angles(0, math.rad(idx * 22), 0),
			Color = Color3.fromRGB(224, 194, 102),
			Material = Enum.Material.Grass,
			Parent = props,
		})
	end

	-- Tong Kayu 3D & Peti Sayur Realistis (otomatis memakai MeshPart 3D dari Synty Props Pack 6933790012!)
	local barrelCoords = {
		Vector3.new(18, 0.38, -32),
		Vector3.new(-24, 0.38, -28),
		Vector3.new(-88, 0.38, 60),
		Vector3.new(54, 0.38, -6),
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

-- 6. Batu Pijakan Alam (Stepping Stones) ke Rumah Pemain, Balai Desa & Permukiman Warga
local function buildSteppingStones(parent: Instance)
	local stones = Instance.new("Folder")
	stones.Name = "BatuPijakanDesa"
	stones.Parent = parent

	local function layStonePath(startPos: Vector3, endPos: Vector3, count: number)
		for i = 0, count do
			local t = i / math.max(1, count)
			local p = startPos:Lerp(endPos, t)
			local jitterX = ((i % 2) * 2 - 1) * 0.55
			makePart({
				Name = "SteppingStone",
				Size = Vector3.new(0.32, 2.4 + (i % 3) * 0.4, 2.0),
				CFrame = CFrame.new(p + Vector3.new(jitterX, 0.14, 0)) * CFrame.Angles(0, math.rad(i * 18), math.rad(90)),
				Color = Color3.fromRGB(168, 166, 158),
				Material = Enum.Material.Cobblestone,
				Shape = Enum.PartType.Cylinder,
				CanCollide = false,
				Parent = stones,
			})
		end
	end

	layStonePath(Vector3.new(24, 0.05, -8), Vector3.new(54, 0.05, -8), 8)
	layStonePath(Vector3.new(-24, 0.05, -24), Vector3.new(-62, 0.05, -32), 9)
	layStonePath(Vector3.new(-10, 0.05, -84), Vector3.new(-42, 0.05, -90), 8)
	layStonePath(Vector3.new(10, 0.05, -84), Vector3.new(44, 0.05, -90), 8)
end

-- 7. Batu-Batu Sungai Organik di Tepian Sungai Barat & Sungai Selatan
local function buildRiverBoulders(parent: Instance)
	local rocks = Instance.new("Folder")
	rocks.Name = "BatuSungaiOrganik"
	rocks.Parent = parent

	local rockCoords = {
		{ Vector3.new(-126, -0.4, 26), Vector3.new(4.2, 2.4, 3.6) },
		{ Vector3.new(-126, -0.4, 0), Vector3.new(3.8, 2.2, 3.2) },
		{ Vector3.new(-161, -0.3, 18), Vector3.new(4.8, 2.8, 4.0) },
		{ Vector3.new(-161, -0.3, -34), Vector3.new(4.6, 2.8, 3.8) },
		{ Vector3.new(-127, -0.3, -72), Vector3.new(4.2, 2.4, 3.4) },
		{ Vector3.new(-128, -0.3, 86), Vector3.new(5.0, 2.9, 4.2) },
		{ Vector3.new(-42, -0.3, 369), Vector3.new(4.8, 2.6, 3.8) },
		{ Vector3.new(46, -0.3, 370), Vector3.new(5.2, 2.8, 4.2) },
		{ Vector3.new(98, -0.3, 411), Vector3.new(6.0, 3.4, 4.8) },
		{ Vector3.new(-118, -0.3, 412), Vector3.new(5.4, 3.0, 4.4) },
	}
	for i, r in ipairs(rockCoords) do
		local rockModel = Instance.new("Model")
		rockModel.Name = "RiverBoulder3D_" .. tostring(i)
		rockModel:SetAttribute("AssetSlot", "BatuAlam")
		rockModel:SetAttribute("SlotCFrame", CFrame.new(r[1]))
		rockModel:SetAttribute("SlotSize", r[2])
		rockModel.Parent = rocks

		local mainRock = makePart({
			Name = "RiverRock_" .. tostring(i),
			Size = r[2],
			CFrame = CFrame.new(r[1] + Vector3.new(0, r[2].Y * 0.28, 0)) * CFrame.Angles(math.rad(i * 11), math.rad(i * 33), 0),
			Color = if i % 2 == 0 then Color3.fromRGB(126, 130, 124) else Color3.fromRGB(112, 122, 108),
			Material = Enum.Material.Rock,
			Parent = rockModel,
		})
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = mainRock
	end
end

-- 8. Rerumputan Hias, Pakis, & Semak Bunga Organik di Sekitar Desa (melengkapi Terrain.Decoration!)
local function buildVillageFloraTufts(parent: Instance)
	local flora = Instance.new("Folder")
	flora.Name = "RerumputanDanPakisDesa"
	flora.Parent = parent

	local tuftCoords = {
		-- Sekitar Alun-alun & Gubuk Petani Tua
		Vector3.new(30, 0, -20),
		Vector3.new(34, 0, 4),
		Vector3.new(56, 0, 12),
		Vector3.new(82, 0, -22),
		Vector3.new(86, 0, 8),
		Vector3.new(-32, 0, 6),
		Vector3.new(-54, 0, -20),
		Vector3.new(-52, 0, 8),
		Vector3.new(-92, 0, -18),
		Vector3.new(-98, 0, 6),
		-- Sekitar jalan permukiman utara
		Vector3.new(-22, 0, -64),
		Vector3.new(24, 0, -62),
		Vector3.new(-64, 0, -76),
		Vector3.new(66, 0, -74),
		Vector3.new(-24, 0, -118),
		Vector3.new(26, 0, -120),
		Vector3.new(-82, 0, -118),
		Vector3.new(84, 0, -112),
		-- Tepian kebun & sungai barat
		Vector3.new(-118, 0, -4),
		Vector3.new(-118, 0, 34),
		Vector3.new(-118, 0, 72),
		Vector3.new(-120, 0, 106),
		Vector3.new(96, 0, 26),
		Vector3.new(96, 0, 64),
		Vector3.new(96, 0, 104),
		Vector3.new(-22, 0, 108),
		Vector3.new(22, 0, 114),
		-- Sekitar gerbang desa
		Vector3.new(-28, 0, 126),
		Vector3.new(28, 0, 126),
		Vector3.new(-48, 0, 140),
		Vector3.new(48, 0, 140),
	}

	local bladeColors = {
		Color3.fromRGB(92, 154, 72),
		Color3.fromRGB(110, 174, 84),
		Color3.fromRGB(78, 138, 66),
	}
	local flowerColors = {
		Color3.fromRGB(252, 232, 118),
		Color3.fromRGB(255, 248, 238),
		Color3.fromRGB(246, 168, 184),
		Color3.fromRGB(178, 206, 252),
	}

	for idx, pos in ipairs(tuftCoords) do
		local shrubModel = Instance.new("Model")
		shrubModel.Name = "VillageBush3D_" .. tostring(idx)
		if idx % 2 == 1 then
			shrubModel:SetAttribute("AssetSlot", "SemakHutan")
			shrubModel:SetAttribute("SlotCFrame", CFrame.new(pos))
			shrubModel:SetAttribute("SlotSize", Vector3.new(2.8, 2.2, 2.8))
		end
		shrubModel.Parent = flora

		-- 5 helai rumput/pakis miring berbentuk kipas alami (bukan bola/kotak!)
		for b = 1, 5 do
			local yaw = math.rad((b / 5) * 360 + idx * 17)
			local tilt = math.rad(24 + (b % 3) * 10)
			local h = 1.35 + ((idx + b) % 3) * 0.45
			makePart({
				Name = "GrassBlade",
				Size = Vector3.new(0.28, h, 0.10),
				CFrame = CFrame.new(pos + Vector3.new(0, h * 0.42, 0))
					* CFrame.Angles(0, yaw, 0)
					* CFrame.Angles(tilt, 0, 0),
				Color = bladeColors[((idx + b) % #bladeColors) + 1],
				Material = Enum.Material.Grass,
				CanCollide = false,
				Parent = shrubModel,
			})
		end
		-- Tambah kuntum bunga liar kecil di setengah rumpun
		if idx % 2 == 0 then
			local fCol = flowerColors[(idx % #flowerColors) + 1]
			for f = 1, 2 do
				local ang = math.rad(idx * 41 + f * 150)
				makePart({
					Name = "FlowerHead",
					Size = Vector3.new(0.42, 0.22, 0.42),
					Position = pos + Vector3.new(math.cos(ang) * 0.75, 1.15, math.sin(ang) * 0.75),
					Color = fCol,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = flora,
				})
			end
		end
	end
end

-- 9. Ikan sungai & kupu-kupu kini dibuat dan digerakkan di sisi pemain (lihat AnimalController), bukan di server.
-- 8. KANDANG TERNAK DESA BESAR (36x26, 0% RUMPUT TEMBUS!) + HEWAN 3D REALISTIS (Custom 3D / Sculpt Organik) + KUPU-KUPU!

local function buildLiveVillageLivestock(parent: Instance)
	local penCenter = Vector3.new(-102, 0, 102)
	local penFolder = Instance.new("Folder")
	penFolder.Name = "KandangTernakDesa"
	penFolder.Parent = parent

	-- Lantai tanah padat & taburan pasir/jerami bersih setinggi Y = 0.6 (menjamin 0% rumput menembus kandang!)
	local halfW, halfD = 18, 13
	local penFloor = makePart({
		Name = "PenFloorBase",
		Size = Vector3.new(halfW * 2 + 2.5, 1.7, halfD * 2 + 2.5),
		Position = penCenter + Vector3.new(0, -0.25, 0), -- permukaan di Y = 0.6, di atas tanah & rumput
		Color = Color3.fromRGB(168, 138, 98),
		Material = Enum.Material.Ground,
		Parent = penFolder,
	})
	CollectionService:AddTag(penFloor, "LantaiKandang")
	local strawBed = makePart({
		Name = "PenStrawBedding",
		Size = Vector3.new(11, 0.14, 9),
		Position = penCenter + Vector3.new(-10.5, 0.58, -6.5),
		Color = Color3.fromRGB(222, 194, 106),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = penFolder,
	})

	CollectionService:AddTag(strawBed, "LantaiKandang")

	-- Saung Teduh Kayu beratap miring di sudut barat-utara kandang untuk berteduh sapi & domba!
	local shedCenter = penCenter + Vector3.new(-11, 0.25, -7.2)
	for _, sx in ipairs({ -5.2, 5.2 }) do
		for _, sz in ipairs({ -4.0, 4.0 }) do
			makePart({ Name = "ShedPost", Size = Vector3.new(0.6, 6.2, 0.6), Position = shedCenter + Vector3.new(sx, 3.1, sz), Color = Color3.fromRGB(106, 72, 44), Material = Enum.Material.Wood, Parent = penFolder })
		end
	end
	makePart({
		Name = "ShedRoof",
		Size = Vector3.new(12.6, 0.55, 10.4),
		CFrame = CFrame.new(shedCenter + Vector3.new(0, 6.4, 0)) * CFrame.Angles(math.rad(10), 0, 0),
		Color = Color3.fromRGB(142, 74, 48),
		Material = Enum.Material.WoodPlanks,
		Parent = penFolder,
	})

	-- Pagar kayu kandang besar kokoh (36 x 26 stud) dengan gerbang lebar menghadap timur
	local fenceCol = Color3.fromRGB(138, 98, 60)
	local postCol = Color3.fromRGB(104, 70, 42)
	for _, sideZ in ipairs({ -halfD, halfD }) do
		makePart({ Name = "PenRailTop", Size = Vector3.new(halfW * 2, 0.36, 0.34), Position = penCenter + Vector3.new(0, 2.85, sideZ), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
		makePart({ Name = "PenRailMid", Size = Vector3.new(halfW * 2, 0.34, 0.30), Position = penCenter + Vector3.new(0, 1.55, sideZ), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	end
	makePart({ Name = "PenRailWestTop", Size = Vector3.new(0.34, 0.36, halfD * 2), Position = penCenter + Vector3.new(-halfW, 2.85, 0), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	makePart({ Name = "PenRailWestMid", Size = Vector3.new(0.30, 0.34, halfD * 2), Position = penCenter + Vector3.new(-halfW, 1.55, 0), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	for _, zSeg in ipairs({ -8.2, 8.2 }) do
		makePart({ Name = "PenRailEastTop", Size = Vector3.new(0.34, 0.36, 9.6), Position = penCenter + Vector3.new(halfW, 2.85, zSeg), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
		makePart({ Name = "PenRailEastMid", Size = Vector3.new(0.30, 0.34, 9.6), Position = penCenter + Vector3.new(halfW, 1.55, zSeg), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	end
	for px = -halfW, halfW, 6 do
		for _, pz in ipairs({ -halfD, halfD }) do
			makePart({ Name = "PenPost", Size = Vector3.new(0.58, 3.6, 0.58), Position = penCenter + Vector3.new(px, 1.8, pz), Color = postCol, Material = Enum.Material.Wood, Parent = penFolder })
		end
	end
	for pz = -halfD + 6, halfD - 6, 6 do
		makePart({ Name = "PenPostW", Size = Vector3.new(0.58, 3.6, 0.58), Position = penCenter + Vector3.new(-halfW, 1.8, pz), Color = postCol, Material = Enum.Material.Wood, Parent = penFolder })
	end

	-- Palung pakan jerami + bak air minum biru jernih di dalam kandang
	makePart({ Name = "HayTrough", Size = Vector3.new(5.6, 1.2, 2.2), Position = penCenter + Vector3.new(4, 0.8, -9.8), Color = Color3.fromRGB(118, 82, 48), Material = Enum.Material.WoodPlanks, Parent = penFolder })
	makePart({ Name = "HayPile", Size = Vector3.new(5.0, 0.85, 1.7), Position = penCenter + Vector3.new(4, 1.55, -9.8), Color = Color3.fromRGB(228, 196, 94), Material = Enum.Material.Grass, CanCollide = false, Parent = penFolder })
	makePart({ Name = "WaterTrough", Size = Vector3.new(4.8, 1.15, 2.0), Position = penCenter + Vector3.new(11, 0.78, -9.8), Color = Color3.fromRGB(122, 122, 118), Material = Enum.Material.Cobblestone, Parent = penFolder })
	makePart({ Name = "WaterFill", Size = Vector3.new(4.2, 0.25, 1.5), Position = penCenter + Vector3.new(11, 1.32, -9.8), Color = Color3.fromRGB(84, 186, 224), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, Parent = penFolder })

	-- Kotak Kompos Pupuk Organik Gratis di sisi timur kandang
	local compostBox = makePart({
		Name = "KotakKomposOrganik",
		Size = Vector3.new(3.8, 2.2, 3.0),
		Position = penCenter + Vector3.new(halfW + 3.2, 1.15, -6.5),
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
	cLbl.Font = Enum.Font.Fondamento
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
	}
	local KINDS: { [string]: any } = {
		Cow = { Slot = "TernakSapi", Height = 4.8, CenterY = 2.4, Anchor = Vector3.new(2, 3.4, 5.4), WalkSpeed = 2.1, TurnRate = 0.75, Radius = 2.9, RangeX = 12.8, RangeZ = 8.6, GrazeTime = 7 },
		Sheep = { Slot = "TernakDomba", Height = 3.3, CenterY = 1.5, Anchor = Vector3.new(1.4, 2, 3), WalkSpeed = 2.2, TurnRate = 1.3, Radius = 1.75, RangeX = 14.6, RangeZ = 10.4, GrazeTime = 6 },
		Chicken = { Slot = "TernakAyam", Height = 2.0, CenterY = 0.85, Anchor = Vector3.new(0.8, 1.4, 1.2), WalkSpeed = 2.3, TurnRate = 3.6, Radius = 0.7, RangeX = 15.8, RangeZ = 11.4, GrazeTime = 6 },
	}
	-- Rintangan di dalam kandang (posisi relatif terhadap tengah kandang, jari-jari)
	local OBSTACLES = {
		{ X = 2.6, Z = -9.8, R = 1.7 }, { X = 5.4, Z = -9.8, R = 1.7 }, -- palung pakan
		{ X = 9.8, Z = -9.8, R = 1.6 }, { X = 12.2, Z = -9.8, R = 1.6 }, -- bak air
		{ X = -16.2, Z = -11.2, R = 0.5 }, { X = -5.8, Z = -11.2, R = 0.5 }, { X = -16.2, Z = -3.2, R = 0.5 }, { X = -5.8, Z = -3.2, R = 0.5 }, -- tiang saung
	}
	local PEN_FLOOR_Y = 0.6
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

	local function pickTarget(kind: string): Vector3
		local k = KINDS[kind]
		for _ = 1, 12 do
			local x, z = (math.random() * 2 - 1) * k.RangeX, (math.random() * 2 - 1) * k.RangeZ
			local free = true
			for _, o in ipairs(OBSTACLES) do
				if math.sqrt((x - o.X) ^ 2 + (z - o.Z) ^ 2) < o.R + k.Radius then
					free = false
					break
				end
			end
			if free then
				return Vector3.new(penCenter.X + x, 0, penCenter.Z + z)
			end
		end
		return Vector3.new(penCenter.X, 0, penCenter.Z)
	end

	local function placeAnimal(a: AnimalEntry)
		local cf = CFrame.new(a.Pos.X, PEN_FLOOR_Y + a.CenterY, a.Pos.Z) * CFrame.Angles(0, a.Yaw, 0)
		if a.Custom then
			a.Model:PivotTo(cf)
		elseif a.Model.PrimaryPart then
			a.Model.PrimaryPart.CFrame = cf
		end
	end

	local function buildAnimal(kind: string, idx: number, variant: number, start: Vector3): AnimalEntry
		local k = KINDS[kind]
		local model = CustomAssetService.CloneSlot(k.Slot, k.Height, true)
		local custom = model ~= nil
		local centerY = k.CenterY
		local m: Model
		if model then
			m = model
			local _, size = m:GetBoundingBox()
			centerY = size.Y * 0.5
		else
			m = Instance.new("Model")
			-- Jangkar tak terlihat: tempat tombol sapa & balon emote; mesh aslinya ditempel oleh client
			m.PrimaryPart = makePart({
				Name = "Anchor",
				Size = k.Anchor,
				Position = penCenter + start + Vector3.new(0, k.CenterY, 0),
				Color = Color3.new(1, 1, 1),
				Transparency = 1,
				CanCollide = false,
				Parent = m,
			})
			m:SetAttribute("Species", kind)
			m:SetAttribute("Variant", variant)
			m:SetAttribute("Seed", idx + (if kind == "Cow" then 20 elseif kind == "Sheep" then 10 else 0))
			m:SetAttribute("GroundOffset", k.CenterY)
			m:SetAttribute("Mode", "Walk")
			m:SetAttribute("PetCount", 0)
		end
		m.Name = kind .. "_" .. tostring(idx)
		local entry: AnimalEntry = {
			Model = m, Kind = kind, Custom = custom, CenterY = centerY,
			Pos = Vector3.new(penCenter.X + start.X, 0, penCenter.Z + start.Z), Target = pickTarget(kind),
			Yaw = idx * 1.7, Speed = 0, State = "Walk", StateTimer = 6 + idx, Pace = 1,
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

	for i = 1, 5 do
		local entry = buildAnimal("Chicken", i, i, Vector3.new(-7 + i * 3.0, 0, 6.4 - (i % 2) * 3.2))
		if i <= 3 then
			attachAnimalPrompt(
				entry.Model,
				"Chicken_" .. tostring(i),
				"🐓 Ayam Kampung #" .. tostring(i),
				"Chicken",
				"Kotoran ayam kaya Nitrogen (N) yang sangat baik untuk mempercepat pertumbuhan daun sayuran!"
			)
		end
	end
	for i = 1, 3 do
		local entry = buildAnimal("Sheep", i, 1, Vector3.new(-14 + i * 6.4, 0, 9.4))
		attachAnimalPrompt(
			entry.Model,
			"Sheep_" .. tostring(i),
			"🐑 Domba Wol #" .. tostring(i),
			"Sheep",
			"Pupuk kandang domba mengandung Kalium (K) tinggi yang membuat buah tomat, cabai, dan stroberi lebih manis!"
		)
	end
	for i = 1, 3 do
		local entry = buildAnimal("Cow", i, i, Vector3.new(-14 + i * 6.6, 0, -1.6))
		attachAnimalPrompt(
			entry.Model,
			"Cow_" .. tostring(i),
			"🐄 Sapi Perah #" .. tostring(i),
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
					if other ~= a then
						avoid(other.Pos.X, other.Pos.Z, k.Radius + KINDS[other.Kind].Radius)
					end
				end
				for _, o in ipairs(OBSTACLES) do
					avoid(penCenter.X + o.X, penCenter.Z + o.Z, o.R + k.Radius)
				end
				local diff = (math.atan2(-sx, -sz) - a.Yaw + math.pi) % (math.pi * 2) - math.pi
				a.Yaw += math.clamp(diff * 2.2, -k.TurnRate, k.TurnRate) * dt
				-- Melambat saat berbelok tajam dan menjelang tiba
				wanted = k.WalkSpeed * a.Pace * math.clamp(math.cos(diff), 0.3, 1) * math.clamp(dist / 1.8, 0.45, 1)
			end
		elseif a.StateTimer <= 0 then
			a.Target = pickTarget(a.Kind)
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
			math.clamp(x, penCenter.X - k.RangeX - 0.6, penCenter.X + k.RangeX + 0.6),
			0,
			math.clamp(z, penCenter.Z - k.RangeZ - 0.6, penCenter.Z + k.RangeZ + 0.6)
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
		{ Name = "Dermaga Sungai Barat", Pos = Vector3.new(-129, 0, -44), Look = Vector3.new(-144, 0, -44) },
		{ Name = "Dermaga Sungai Selatan", Pos = Vector3.new(46, 0, 369), Look = Vector3.new(46, 0, 390) },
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
			Size = Vector3.new(0.65, 0.78, 0.65),
			CFrame = cf * CFrame.new(-3.0, 2.9, -1.2),
			Color = Color3.fromRGB(255, 224, 146),
			Material = Enum.Material.Neon,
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
		lbl.Font = Enum.Font.Fondamento
		lbl.TextColor3 = Color3.fromRGB(224, 246, 255)
		lbl.TextStrokeTransparency = 0.25
		lbl.TextScaled = true
		lbl.Text = "🎣 " .. spec.Name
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
		Cow = { "Mooo~ ❤️", "Mooo~ Segar sekali! 🌿", "Mooo~ Terima kasih! ✨" },
		Sheep = { "Mbeee~ ❤️", "Mbeee~ Wol hangat! ✨", "Mbeee~ Senang disapa! 🌼" },
		Chicken = { "Petok-petok~ ❤️", "Kukuruyuk~ 🌾", "Petok~ Kenyang! ✨" },
	}
	local list = phrasesByKind[a.Kind] or { "Senang~ ❤️" }
	local text = list[math.random(1, #list)]

	local oldBB = anchorPart:FindFirstChild("AnimalEmoteBubble")
	if oldBB then
		oldBB:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "AnimalEmoteBubble"
	bb.Size = UDim2.fromOffset(172, 40)
	bb.StudsOffset = Vector3.new(0, if a.Kind == "Cow" then 3.8 elseif a.Kind == "Sheep" then 3.0 else 2.2, 0)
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
	lbl.Font = Enum.Font.GothamBold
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
local function buildCrossroadsSignpost(
	parent: Instance,
	name: string,
	pos: Vector3,
	blades: { { Text: string, YawDeg: number } }
)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	-- Pondasi batu kali rapi tertanam ke tanah (0% melayang!)
	makePart({
		Name = "StoneBase",
		Size = Vector3.new(2.3, 1.15, 2.3),
		Position = pos + Vector3.new(0, 0.35, 0),
		Color = Color3.fromRGB(134, 136, 132),
		Material = Enum.Material.Cobblestone,
		Parent = m,
	})
	-- Tiang kayu jati hangat kokoh
	makePart({
		Name = "TimberPost",
		Size = Vector3.new(0.54, 9.2, 0.54),
		Position = pos + Vector3.new(0, 4.6, 0),
		Color = Color3.fromRGB(108, 72, 44),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- Tudung besi tempa & lentera petunjuk mini di puncak tiang
	makePart({
		Name = "LanternCap",
		Size = Vector3.new(1.15, 0.24, 1.15),
		Position = pos + Vector3.new(0, 9.65, 0),
		Color = Color3.fromRGB(54, 58, 62),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = m,
	})
	local glow = makePart({
		Name = "SignLanternGlow",
		Size = Vector3.new(0.62, 0.62, 0.62),
		Position = pos + Vector3.new(0, 9.22, 0),
		Color = Color3.fromRGB(255, 226, 154),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = m,
	})
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 214, 136)
	pl.Range = 14
	pl.Brightness = 0.75
	pl.Shadows = false
	pl.Parent = glow

	-- Bilah papan kayu penunjuk arah bertingkat (terbaca jelas dari depan & belakang!)
	for idx, blade in ipairs(blades) do
		local bladeY = 7.85 - (idx - 1) * 1.18
		local bladeCF = CFrame.new(pos + Vector3.new(0, bladeY, 0)) * CFrame.Angles(0, math.rad(blade.YawDeg), 0)
		local plank = makePart({
			Name = "ArrowBlade_" .. tostring(idx),
			Size = Vector3.new(5.4, 0.92, 0.26),
			CFrame = bladeCF * CFrame.new(1.55, 0, 0),
			Color = Color3.fromRGB(146, 102, 62),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = m,
		})
		-- Ujung panah miring (chevron) di sisi ujung bilah
		makePart({
			Name = "ArrowTip_" .. tostring(idx),
			Size = Vector3.new(0.68, 0.68, 0.26),
			CFrame = bladeCF * CFrame.new(4.24, 0, 0) * CFrame.Angles(0, 0, math.rad(45)),
			Color = Color3.fromRGB(146, 102, 62),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
			Parent = m,
		})

		for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face
			sg.CanvasSize = Vector2.new(460, 82)
			sg.LightInfluence = 0.22
			sg.Parent = plank

			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(72, 48, 30)
			bg.BackgroundTransparency = 0.12
			bg.BorderSizePixel = 0
			bg.Parent = sg

			local txt = Instance.new("TextLabel")
			txt.Size = UDim2.new(1, -24, 1, -10)
			txt.Position = UDim2.fromOffset(12, 5)
			txt.BackgroundTransparency = 1
			txt.Font = Enum.Font.Fondamento
			txt.TextScaled = true
			txt.TextColor3 = Color3.fromRGB(252, 242, 214)
			txt.TextStrokeTransparency = 0.45
			txt.Text = blade.Text
			txt.Parent = bg
		end
	end
end

local function buildVillageSignposts(parent: Instance)
	local signFolder = Instance.new("Folder")
	signFolder.Name = "PapanPetunjukPersimpangan"
	signFolder.Parent = parent

	-- Rumus sumbu X jalan hutan selatan (identik TerrainBuilder agar papan selalu di bahu rumput, BUKAN di tengah jalan!)
	local function southRoadCenterX(z: number): number
		if z <= 118 or z >= 1005 then
			return 0
		end
		local envStart = math.clamp((z - 118) / 57, 0, 1)
		local envEnd = math.clamp((1005 - z) / 65, 0, 1)
		local env = envStart * envEnd
		return (math.sin((z - 118) * 0.0145) * 66 + math.sin((z - 118) * 0.032 + 0.8) * 24) * env
	end

	-- 1. Simpang Selatan Alun-alun (bahu rumput tenggara)
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangAlunSelatan", Vector3.new(16, 0.35, 24), {
		{ Text = "Kebun Utama & R. Kaca  →", YawDeg = 180 },
		{ Text = "Alun-alun & Pasar  →", YawDeg = 90 },
		{ Text = "Hutan & Gubuk Tua  →", YawDeg = -90 },
	})

	-- 2. Simpang Barat Alun-alun (bahu rumput barat laut)
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangAlunBarat", Vector3.new(-32, 0.35, -24), {
		{ Text = "Dermaga Pancing  →", YawDeg = 180 },
		{ Text = "Kincir & Permukiman  →", YawDeg = 90 },
		{ Text = "Kebun & Kandang  →", YawDeg = -90 },
	})

	-- 3. Simpang Kebun Utama, Rumah Kaca & Kandang Ternak
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangKebunTernak", Vector3.new(-80, 0.35, 16), {
		{ Text = "Rumah Kaca  →", YawDeg = 205 },
		{ Text = "Kandang Ternak  →", YawDeg = -100 },
		{ Text = "Ladang & Pasar  →", YawDeg = 0 },
	})

	-- 4. Simpang Gerbang Hutan Selatan (bahu rumput kanan jalan)
	buildCrossroadsSignpost(signFolder, "PapanArah_GerbangHutan", Vector3.new(southRoadCenterX(136) + 15.5, 0, 136), {
		{ Text = "Desa Harmoni  →", YawDeg = 90 },
		{ Text = "Jembatan & Gubuk Tua  →", YawDeg = -90 },
	})

	-- 5. Simpang Gubuk Tua & Jalan TANIRO di Hutan Belantara
	buildCrossroadsSignpost(signFolder, "PapanArah_SimpangGubukHutan", Vector3.new(southRoadCenterX(632) + 14.5, 0, 632), {
		{ Text = "Gubuk Petani Tua  →", YawDeg = -10 },
		{ Text = "Desa Harmoni  →", YawDeg = 85 },
		{ Text = "TANIRO & Hutan Kabut  →", YawDeg = -85 },
	})
end

function VillageDetailBuilder.Build(root: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "DetailPedesaanAsli"
	folder.Parent = root

	-- Kincir air tepat di tepi Sungai Barat (rumah di X = -124.5, roda kincir di X = -137.5 DI DALAM AIR!)
	buildWaterwheel(folder, Vector3.new(-124.5, 0, 14))
	buildVillageWell(folder, Vector3.new(46, 0, 10))
	buildVillageWell(folder, Vector3.new(-86, 0, 54))
	buildPosRonda(folder, Vector3.new(22, 0, 104))
	buildScarecrow(folder, Vector3.new(-48, 0, 56), 35)
	buildScarecrow(folder, Vector3.new(-86, 0, 240), -25)
	buildScarecrow(folder, Vector3.new(94, 0, 196), 20)
	buildMarketAndFarmProps(folder)
	buildSteppingStones(folder)
	buildRiverBoulders(folder)
	buildVillageFloraTufts(folder)
	buildLiveVillageLivestock(folder)
	buildFishingPiers(folder)
	buildVillageSignposts(folder)

	-- 10. PAPAN PREDIKSI CUACA & REKOMENDASI TANAM (di tepi timur Kebun Utama, X = -18, Z = 42)
	local boardPos = Vector3.new(-18, 0, 42)
	local boardModel = Instance.new("Model")
	boardModel.Name = "PapanPrediksiCuacaDesa"
	boardModel.Parent = folder
	local boardCF = CFrame.lookAt(boardPos, Vector3.new(0, 0, 42))

	for _, px in ipairs({ -3.1, 3.1 }) do
		makePart({
			Name = "ForecastPost",
			Size = Vector3.new(0.45, 7.6, 0.45),
			CFrame = boardCF * CFrame.new(px, 3.6, 0),
			Color = Color3.fromRGB(102, 68, 40),
			Material = Enum.Material.Wood,
			Parent = boardModel,
		})
	end
	makePart({
		Name = "ForecastRoof",
		Size = Vector3.new(8.2, 0.45, 2.2),
		CFrame = boardCF * CFrame.new(0, 7.6, 0) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = Color3.fromRGB(136, 76, 48),
		Material = Enum.Material.WoodPlanks,
		Parent = boardModel,
	})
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
	header.Font = Enum.Font.Fondamento
	header.TextSize = 36
	header.TextColor3 = Color3.fromRGB(255, 244, 206)
	header.Text = "🌦️ Stasiun Prediksi Cuaca Kebun"
	header.Parent = bg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 14)
	hc.Parent = header

	local curLbl = Instance.new("TextLabel")
	curLbl.Size = UDim2.new(1, -36, 0, 66)
	curLbl.Position = UDim2.fromOffset(18, 90)
	curLbl.BackgroundColor3 = Color3.fromRGB(34, 54, 48)
	curLbl.Font = Enum.Font.GothamBold
	curLbl.TextSize = 30
	curLbl.TextColor3 = Color3.fromRGB(244, 252, 246)
	curLbl.Text = "Sekarang: ☀️ Cerah Hangat"
	curLbl.Parent = bg
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 12)
	cc.Parent = curLbl

	local nextLbl = Instance.new("TextLabel")
	nextLbl.Size = UDim2.new(1, -36, 0, 66)
	nextLbl.Position = UDim2.fromOffset(18, 170)
	nextLbl.BackgroundColor3 = Color3.fromRGB(44, 68, 56)
	nextLbl.Font = Enum.Font.GothamBold
	nextLbl.TextSize = 30
	nextLbl.TextColor3 = Color3.fromRGB(255, 228, 124)
	nextLbl.Text = "Prediksi Berikutnya: 🍃 Sejuk Berangin"
	nextLbl.Parent = bg
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0, 12)
	nc.Parent = nextLbl

	local tipLbl = Instance.new("TextLabel")
	tipLbl.Size = UDim2.new(1, -36, 0, 138)
	tipLbl.Position = UDim2.fromOffset(18, 250)
	tipLbl.BackgroundColor3 = Color3.fromRGB(250, 244, 224)
	tipLbl.Font = Enum.Font.GothamMedium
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
