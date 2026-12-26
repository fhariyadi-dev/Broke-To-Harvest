--!strict
-- ServerScriptService/Services/VillageDetailBuilder.luau
-- Detail pedesaan asli Indonesia × Studio Ghibli:
--   * Kincir Air kayu 8-jari-jari berputar LANGSUNG DI DALAM AIR Sungai Barat (X = -137.5, bukan di tanah!)
--   * Rerumputan hias, pakis, semak, & bunga liar alami di seluruh desa
--   * Pos Ronda dengan kentongan bambu, Sumur timba batu kali, Orang-orangan sawah, Saung sawah
--   * Peti sayur/buah realistis, tumpukan jerami, gerobak kebun, batu pijakan & batu sungai organik

local RunService = game:GetService("RunService")
local CustomAssetService = require(script.Parent:WaitForChild("CustomAssetService"))

local VillageDetailBuilder = {}
local compostPromptRef: ProximityPrompt? = nil
local fishingPromptsRef: { { Prompt: ProximityPrompt, SpotName: string, StandPos: Vector3, WaterPos: Vector3 } } = {}
local animalPromptsRef: { { Prompt: ProximityPrompt, Id: string, Name: string, Kind: string, Model: Model, Fact: string } } = {}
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

	-- Tiang pancang batu + kayu penyangga ujung luar poros di dalam air sungai
	makePart({
		Name = "OuterAxlePierStone",
		Size = Vector3.new(2.2, 9.6, 2.6),
		Position = Vector3.new(wheelCenterX - 2.4, -3.2, wheelCenterZ),
		Color = Color3.fromRGB(118, 120, 116),
		Material = Enum.Material.Cobblestone,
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

-- 2. Sumur Timba Batu Kali Tradisional
local function buildVillageWell(parent: Instance, pos: Vector3)
	local well = Instance.new("Model")
	well.Name = "SumurDesa"
	well.Parent = parent

	makePart({
		Name = "WellRing",
		Size = Vector3.new(2.8, 5.4, 5.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(144, 140, 134),
		Material = Enum.Material.Cobblestone,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	makePart({
		Name = "WellWater",
		Size = Vector3.new(0.3, 4.1, 4.1),
		CFrame = CFrame.new(pos + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(78, 162, 194),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.25,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	for _, px in ipairs({ -2.4, 2.4 }) do
		makePart({
			Name = "WellPost",
			Size = Vector3.new(0.55, 6.4, 0.55),
			Position = pos + Vector3.new(px, 4.4, 0),
			Color = Color3.fromRGB(116, 82, 54),
			Material = Enum.Material.Wood,
			Parent = well,
		})
	end
	makePart({
		Name = "WellRoller",
		Size = Vector3.new(5.2, 0.45, 0.45),
		Position = pos + Vector3.new(0, 5.4, 0),
		Color = Color3.fromRGB(134, 96, 62),
		Material = Enum.Material.Wood,
		Shape = Enum.PartType.Cylinder,
		Parent = well,
	})
	makePart({
		Name = "WellBucket",
		Size = Vector3.new(1.1, 1.2, 1.1),
		Position = pos + Vector3.new(0, 3.6, 0),
		Color = Color3.fromRGB(148, 102, 62),
		Material = Enum.Material.WoodPlanks,
		Parent = well,
	})
	makePart({
		Name = "WellRoofL",
		Size = Vector3.new(6.8, 0.45, 3.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.2, -1.2)) * CFrame.Angles(math.rad(-28), 0, 0),
		Color = Color3.fromRGB(138, 86, 58),
		Material = Enum.Material.WoodPlanks,
		Parent = well,
	})
	makePart({
		Name = "WellRoofR",
		Size = Vector3.new(6.8, 0.45, 3.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.2, 1.2)) * CFrame.Angles(math.rad(28), 0, 0),
		Color = Color3.fromRGB(138, 86, 58),
		Material = Enum.Material.WoodPlanks,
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

-- 9. Kawanan Ikan 3D Hidup (Koi Kohaku, Ikan Mas Kuning, & Nila Biru-Perak) Berenang di Sungai & Air Mancur!
type SwimmingFishEntry = {
	Model: Model,
	Center: Vector3,
	RadX: number,
	RadZ: number,
	Speed: number,
	Phase: number,
	Figure8: boolean,
	Direction: number,
}

local function createFishModel(parent: Instance, idx: number, scale: number, mainCol: Color3, spotCol: Color3?): Model
	local fish = Instance.new("Model")
	fish.Name = "RiverFish3D_" .. tostring(idx)
	fish.Parent = parent

	local function addFishMesh(name: string, sz: Vector3, localCF: CFrame, col: Color3): Part
		local p = makePart({
			Name = name,
			Size = sz,
			CFrame = localCF,
			Color = col,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = fish,
		})
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end

	local body = addFishMesh(
		"FishBody",
		Vector3.new(0.72 * scale, 0.86 * scale, 2.45 * scale),
		CFrame.new(0, 0, 0),
		mainCol
	)
	fish.PrimaryPart = body

	if spotCol then
		addFishMesh(
			"KoiSpotA",
			Vector3.new(0.68 * scale, 0.44 * scale, 0.95 * scale),
			CFrame.new(0, 0.25 * scale, -0.22 * scale),
			spotCol
		)
		addFishMesh(
			"KoiSpotB",
			Vector3.new(0.58 * scale, 0.36 * scale, 0.68 * scale),
			CFrame.new(0.06 * scale, 0.22 * scale, 0.52 * scale),
			spotCol
		)
	end

	-- Sirip punggung, sepasang sirip samping, sirip ekor bercabang V, & mata ikan
	local finCol = if spotCol then spotCol else mainCol:Lerp(Color3.fromRGB(255, 245, 220), 0.35)
	addFishMesh(
		"DorsalFin",
		Vector3.new(0.12 * scale, 0.58 * scale, 0.92 * scale),
		CFrame.new(0, 0.48 * scale, 0.10 * scale) * CFrame.Angles(math.rad(-22), 0, 0),
		finCol
	)
	for _, sideSign in ipairs({ -1, 1 }) do
		addFishMesh(
			"PectoralFin",
			Vector3.new(0.56 * scale, 0.10 * scale, 0.46 * scale),
			CFrame.new(sideSign * 0.42 * scale, -0.14 * scale, -0.32 * scale) * CFrame.Angles(0, math.rad(sideSign * -28), math.rad(sideSign * -18)),
			finCol
		)
		addFishMesh(
			"FishEye",
			Vector3.new(0.14 * scale, 0.14 * scale, 0.14 * scale),
			CFrame.new(sideSign * 0.26 * scale, 0.12 * scale, -0.88 * scale),
			Color3.fromRGB(22, 24, 28)
		)
	end
	addFishMesh(
		"TailFinTop",
		Vector3.new(0.12 * scale, 0.68 * scale, 0.88 * scale),
		CFrame.new(0, 0.22 * scale, 1.38 * scale) * CFrame.Angles(math.rad(26), 0, 0),
		finCol
	)
	addFishMesh(
		"TailFinBottom",
		Vector3.new(0.12 * scale, 0.62 * scale, 0.82 * scale),
		CFrame.new(0, -0.20 * scale, 1.36 * scale) * CFrame.Angles(math.rad(-26), 0, 0),
		finCol
	)

	return fish
end

local function buildAnimatedRiverFish(parent: Instance)
	local fishFolder = Instance.new("Folder")
	fishFolder.Name = "KawananIkanSungai3D"
	fishFolder.Parent = parent

	local palettes: { { Main: Color3, Spot: Color3? } } = {
		{ Main = Color3.fromRGB(246, 96, 36), Spot = Color3.fromRGB(252, 248, 238) }, -- Koi Kohaku Oranye-Putih
		{ Main = Color3.fromRGB(252, 202, 46), Spot = nil }, -- Koi Emas Yamabuki
		{ Main = Color3.fromRGB(248, 244, 236), Spot = Color3.fromRGB(228, 62, 44) }, -- Koi Putih-Merah
		{ Main = Color3.fromRGB(238, 138, 42), Spot = nil }, -- Ikan Mas Kuning Senja
		{ Main = Color3.fromRGB(76, 178, 206), Spot = Color3.fromRGB(218, 242, 248) }, -- Ikan Nila Biru-Perak
	}

	local schoolSpecs: { { any } } = {}

	-- 1. Kawanan Ikan MELIMPAH di sepanjang SUNGAI SELATAN (Z = 390, dari X = -340 s.d. +340, 32 ekor ikan berenang aktif!)
	for fx = -320, 320, 20 do
		local depthY = -2.45 - ((math.abs(fx) % 5) * 0.16)
		local zJitter = ((fx * 7) % 9) - 4
		local sc = 0.96 + ((math.abs(fx) % 4) * 0.10)
		table.insert(schoolSpecs, {
			Vector3.new(fx, depthY, 390 + zJitter * 0.6),
			15 + (math.abs(fx) % 7),
			7.8 + (math.abs(fx) % 3),
			0.46 + ((math.abs(fx) % 5) * 0.05),
			(fx % 40) == 0,
			sc,
		})
	end

	-- 2. Kawanan Ikan MELIMPAH di sepanjang SUNGAI BARAT (X = -144, dari Z = -280 s.d. +340, 32 ekor ikan berenang aktif!)
	for fz = -280, 340, 20 do
		local depthY = -2.45 - ((math.abs(fz) % 5) * 0.16)
		local xJitter = ((fz * 5) % 7) - 3
		local sc = 0.96 + ((math.abs(fz) % 4) * 0.10)
		table.insert(schoolSpecs, {
			Vector3.new(-144 + xJitter * 0.6, depthY, fz),
			6.4 + (math.abs(fz) % 3) * 0.5,
			15 + (math.abs(fz) % 6),
			0.48 + ((math.abs(fz) % 5) * 0.05),
			(fz % 40) == 0,
			sc,
		})
	end

	-- 3. 6 Ikan Koi Mungil Berenang Melingkar di Kolam Air Mancur Alun-Alun (Y = 1.20, pusat 0, -10)!
	for k = 1, 6 do
		table.insert(schoolSpecs, {
			Vector3.new(0, 1.18 + (k % 3) * 0.03, -10),
			2.3 + (k % 4) * 0.4,
			2.3 + (k % 4) * 0.4,
			0.74 + (k % 3) * 0.10,
			false,
			0.50 + (k % 3) * 0.04,
		})
	end

	local activeFish: { SwimmingFishEntry } = {}
	for idx, spec in ipairs(schoolSpecs) do
		local pal = palettes[((idx - 1) % #palettes) + 1]
		local fishModel = createFishModel(fishFolder, idx, spec[6], pal.Main, pal.Spot)
		table.insert(activeFish, {
			Model = fishModel,
			Center = spec[1],
			RadX = spec[2],
			RadZ = spec[3],
			Speed = spec[4],
			Phase = idx * 1.37,
			Figure8 = spec[5],
			Direction = if idx % 2 == 0 then 1 else -1,
		})
	end

	local function evalFishPos(entry: SwimmingFishEntry, t: number): Vector3
		local u = t * entry.Speed * entry.Direction + entry.Phase
		local ox = math.cos(u) * entry.RadX
		local oz = if entry.Figure8 then (math.sin(u * 2) * entry.RadZ * 0.65) else (math.sin(u) * entry.RadZ)
		local oy = math.sin(u * 1.7 + entry.Phase) * 0.12
		return entry.Center + Vector3.new(ox, oy, oz)
	end

	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.05 then
			return
		end
		accum = 0
		local now = os.clock()
		for _, entry in ipairs(activeFish) do
			if entry.Model.Parent then
				local pNow = evalFishPos(entry, now)
				local pNext = evalFishPos(entry, now + 0.08)
				if (pNext - pNow).Magnitude > 0.001 then
					local wiggleYaw = math.sin(now * 8.5 + entry.Phase) * 0.14
					entry.Model:PivotTo(CFrame.lookAt(pNow, pNext) * CFrame.Angles(0, wiggleYaw, 0))
				end
			end
		end
	end)
end

-- 8. KANDANG TERNAK DESA BESAR (36x26, 0% RUMPUT TEMBUS!) + HEWAN 3D REALISTIS (Custom 3D / Sculpt Organik) + KUPU-KUPU!
local function buildLiveVillageLivestockAndButterflies(parent: Instance)
	local penCenter = Vector3.new(-102, 0, 102)
	local penFolder = Instance.new("Folder")
	penFolder.Name = "KandangTernakDesa"
	penFolder.Parent = parent

	-- Lantai tanah padat & taburan pasir/jerami bersih setinggi Y = 0.14 (menjamin 0% rumput menembus kandang!)
	local halfW, halfD = 18, 13
	makePart({
		Name = "PenFloorBase",
		Size = Vector3.new(halfW * 2 + 2.5, 0.36, halfD * 2 + 2.5),
		Position = penCenter + Vector3.new(0, 0.08, 0),
		Color = Color3.fromRGB(168, 138, 98),
		Material = Enum.Material.Ground,
		Parent = penFolder,
	})
	makePart({
		Name = "PenStrawBedding",
		Size = Vector3.new(11, 0.14, 9),
		Position = penCenter + Vector3.new(-10.5, 0.28, -6.5),
		Color = Color3.fromRGB(222, 194, 106),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = penFolder,
	})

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

	type AnimalEntry = { Model: Model, Center: Vector3, RadX: number, RadZ: number, Speed: number, Phase: number, Kind: string, BaseY: number }
	local animals: { AnimalEntry } = {}

	local function addOrganicSphere(m: Model, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?): Part
		local p = makePart({ Name = name, Size = size, CFrame = cf, Color = col, Material = mat or Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
		return p
	end

	local function buildChicken(idx: number, bodyCol: Color3): (Model, number)
		local custom = CustomAssetService.CloneSlot("TernakAyam", 2.0, true)
		if custom then
			custom.Name = "Ayam3D_" .. tostring(idx)
			custom.Parent = penFolder
			local _, bSize = custom:GetBoundingBox()
			return custom, 0.26 + bSize.Y * 0.5
		end
		local m = Instance.new("Model")
		m.Name = "AyamKampung_" .. tostring(idx)
		m.Parent = penFolder
		local origin = penCenter + Vector3.new(0, 1.15, 0)
		local body = addOrganicSphere(m, "Body", Vector3.new(1.15, 1.0, 1.55), CFrame.new(origin), bodyCol)
		m.PrimaryPart = body
		addOrganicSphere(m, "Breast", Vector3.new(0.95, 0.85, 0.9), CFrame.new(origin + Vector3.new(0, 0.1, -0.45)), bodyCol)
		addOrganicSphere(m, "Neck", Vector3.new(0.55, 0.65, 0.55), CFrame.new(origin + Vector3.new(0, 0.45, -0.62)) * CFrame.Angles(math.rad(-22), 0, 0), bodyCol)
		local headPos = origin + Vector3.new(0, 0.82, -0.78)
		addOrganicSphere(m, "Head", Vector3.new(0.62, 0.58, 0.66), CFrame.new(headPos), bodyCol)
		addOrganicSphere(m, "Comb", Vector3.new(0.16, 0.34, 0.46), CFrame.new(headPos + Vector3.new(0, 0.32, 0.04)), Color3.fromRGB(218, 46, 40))
		addOrganicSphere(m, "Wattle", Vector3.new(0.20, 0.24, 0.18), CFrame.new(headPos + Vector3.new(0, -0.22, -0.22)), Color3.fromRGB(214, 42, 38))
		addOrganicSphere(m, "Beak", Vector3.new(0.20, 0.16, 0.38), CFrame.new(headPos + Vector3.new(0, -0.04, -0.42)), Color3.fromRGB(244, 168, 42))
		for _, sx in ipairs({ -0.58, 0.58 }) do
			addOrganicSphere(m, "Wing", Vector3.new(0.24, 0.65, 1.15), CFrame.new(origin + Vector3.new(sx, 0.05, 0.05)) * CFrame.Angles(0, 0, math.rad(sx * 16)), Color3.new(bodyCol.R * 0.9, bodyCol.G * 0.88, bodyCol.B * 0.85))
			makePart({ Name = "Leg", Size = Vector3.new(0.11, 0.62, 0.11), Position = origin + Vector3.new(sx * 0.42, -0.58, 0), Color = Color3.fromRGB(234, 158, 40), CanCollide = false, Parent = m })
		end
		addOrganicSphere(m, "TailFan", Vector3.new(0.45, 0.82, 0.62), CFrame.new(origin + Vector3.new(0, 0.38, 0.78)) * CFrame.Angles(math.rad(34), 0, 0), Color3.new(bodyCol.R * 0.75, bodyCol.G * 0.72, bodyCol.B * 0.68))
		return m, 1.15
	end

	local function buildSheep(idx: number): (Model, number)
		local custom = CustomAssetService.CloneSlot("TernakDomba", 3.3, true)
		if custom then
			custom.Name = "Domba3D_" .. tostring(idx)
			custom.Parent = penFolder
			local _, bSize = custom:GetBoundingBox()
			return custom, 0.26 + bSize.Y * 0.5
		end
		local m = Instance.new("Model")
		m.Name = "DombaDesa_" .. tostring(idx)
		m.Parent = penFolder
		local origin = penCenter + Vector3.new(0, 1.85, 0)
		local woolCol = Color3.fromRGB(246, 242, 232)
		local faceCol = Color3.fromRGB(68, 60, 54)
		local body = addOrganicSphere(m, "WoolCore", Vector3.new(2.05, 1.85, 2.95), CFrame.new(origin), woolCol, Enum.Material.Fabric)
		m.PrimaryPart = body
		for _, off in ipairs({ Vector3.new(-0.65, 0.35, -0.6), Vector3.new(0.65, 0.32, 0.5), Vector3.new(0, 0.55, 0.1), Vector3.new(-0.55, 0.2, 0.75), Vector3.new(0.55, 0.25, -0.55) }) do
			addOrganicSphere(m, "WoolPuff", Vector3.new(1.15, 1.05, 1.25), CFrame.new(origin + off), woolCol, Enum.Material.Fabric)
		end
		addOrganicSphere(m, "Head", Vector3.new(1.05, 1.0, 1.35), CFrame.new(origin + Vector3.new(0, 0.38, -1.78)) * CFrame.Angles(math.rad(-14), 0, 0), faceCol)
		addOrganicSphere(m, "HeadWool", Vector3.new(0.85, 0.45, 0.75), CFrame.new(origin + Vector3.new(0, 0.85, -1.52)), woolCol, Enum.Material.Fabric)
		for _, sx in ipairs({ -0.55, 0.55 }) do
			addOrganicSphere(m, "Ear", Vector3.new(0.55, 0.24, 0.32), CFrame.new(origin + Vector3.new(sx, 0.55, -1.55)) * CFrame.Angles(0, 0, math.rad(sx * -32)), faceCol)
			for _, sz in ipairs({ -0.92, 0.92 }) do
				makePart({ Name = "Leg", Size = Vector3.new(0.32, 1.38, 0.32), Position = origin + Vector3.new(sx * 0.95, -0.98, sz), Color = faceCol, CanCollide = false, Parent = m })
			end
		end
		return m, 1.85
	end

	local function buildCow(idx: number, spotCol: Color3): (Model, number)
		local custom = CustomAssetService.CloneSlot("TernakSapi", 4.8, true)
		if custom then
			custom.Name = "Sapi3D_" .. tostring(idx)
			custom.Parent = penFolder
			local _, bSize = custom:GetBoundingBox()
			return custom, 0.26 + bSize.Y * 0.5
		end
		local m = Instance.new("Model")
		m.Name = "SapiDesa_" .. tostring(idx)
		m.Parent = penFolder
		local origin = penCenter + Vector3.new(0, 2.55, 0)
		local hideCol = Color3.fromRGB(244, 240, 232)
		local body = addOrganicSphere(m, "Torso", Vector3.new(2.55, 2.35, 4.75), CFrame.new(origin), hideCol)
		m.PrimaryPart = body
		addOrganicSphere(m, "Shoulder", Vector3.new(2.35, 2.25, 2.1), CFrame.new(origin + Vector3.new(0, 0.15, -1.35)), hideCol)
		addOrganicSphere(m, "SpotA", Vector3.new(2.60, 1.45, 1.85), CFrame.new(origin + Vector3.new(0.05, 0.28, 0.35)), spotCol)
		addOrganicSphere(m, "SpotB", Vector3.new(2.42, 1.25, 1.45), CFrame.new(origin + Vector3.new(-0.08, 0.12, -1.45)), spotCol)
		addOrganicSphere(m, "Neck", Vector3.new(1.55, 1.65, 1.55), CFrame.new(origin + Vector3.new(0, 0.35, -2.35)) * CFrame.Angles(math.rad(-20), 0, 0), hideCol)
		local headP = origin + Vector3.new(0, 0.65, -3.15)
		addOrganicSphere(m, "Head", Vector3.new(1.45, 1.38, 1.85), CFrame.new(headP) * CFrame.Angles(math.rad(-16), 0, 0), hideCol)
		addOrganicSphere(m, "Snout", Vector3.new(1.22, 0.78, 0.85), CFrame.new(headP + Vector3.new(0, -0.25, -0.82)), Color3.fromRGB(238, 182, 178))
		addOrganicSphere(m, "Udder", Vector3.new(1.15, 0.65, 1.25), CFrame.new(origin + Vector3.new(0, -1.02, 0.95)), Color3.fromRGB(242, 192, 188))
		addOrganicSphere(m, "Tail", Vector3.new(0.22, 1.65, 0.22), CFrame.new(origin + Vector3.new(0, -0.35, 2.38)) * CFrame.Angles(math.rad(14), 0, 0), hideCol)
		for _, sx in ipairs({ -0.68, 0.68 }) do
			addOrganicSphere(m, "Horn", Vector3.new(0.22, 0.72, 0.22), CFrame.new(headP + Vector3.new(sx * 0.88, 0.68, 0.15)) * CFrame.Angles(0, 0, math.rad(sx * -28)), Color3.fromRGB(224, 212, 178))
			addOrganicSphere(m, "Ear", Vector3.new(0.68, 0.32, 0.36), CFrame.new(headP + Vector3.new(sx * 1.15, 0.22, 0.12)) * CFrame.Angles(0, 0, math.rad(sx * -18)), spotCol)
			for _, sz in ipairs({ -1.48, 1.48 }) do
				makePart({ Name = "Leg", Size = Vector3.new(0.46, 1.95, 0.46), Position = origin + Vector3.new(sx, -1.35, sz), Color = hideCol, CanCollide = false, Parent = m })
				makePart({ Name = "Hoof", Size = Vector3.new(0.50, 0.34, 0.54), Position = origin + Vector3.new(sx, -2.28, sz), Color = Color3.fromRGB(54, 48, 44), CanCollide = false, Parent = m })
			end
		end
		return m, 2.55
	end

	local function buildButterfly(idx: number, wingCol: Color3): Model
		local m = Instance.new("Model")
		m.Name = "KupuKupu_" .. tostring(idx)
		m.Parent = penFolder
		local body = makePart({ Name = "Core", Size = Vector3.new(0.12, 0.12, 0.48), Position = Vector3.new(0, 4, 0), Color = Color3.fromRGB(48, 42, 38), CanCollide = false, Parent = m })
		m.PrimaryPart = body
		makePart({ Name = "WingL", Size = Vector3.new(0.62, 0.06, 0.52), CFrame = CFrame.new(body.Position + Vector3.new(-0.34, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(-22)), Color = wingCol, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		makePart({ Name = "WingR", Size = Vector3.new(0.62, 0.06, 0.52), CFrame = CFrame.new(body.Position + Vector3.new(0.34, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(22)), Color = wingCol, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
		return m
	end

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

	local chickenCols = { Color3.fromRGB(248, 242, 228), Color3.fromRGB(196, 118, 62), Color3.fromRGB(236, 212, 162), Color3.fromRGB(142, 86, 52), Color3.fromRGB(246, 238, 224) }
	for i = 1, 5 do
		local cModel, by = buildChicken(i, chickenCols[i])
		if i <= 2 then
			attachAnimalPrompt(
				cModel,
				"Chicken_" .. tostring(i),
				"🐓 Ayam Kampung #" .. tostring(i),
				"Chicken",
				"Kotoran ayam kaya Nitrogen (N) yang sangat baik untuk mempercepat pertumbuhan daun sayuran!"
			)
		end
		table.insert(animals, {
			Model = cModel,
			Center = penCenter + Vector3.new(-6 + i * 3.2, by, 5.2 - (i % 2) * 3.8),
			RadX = 4.6,
			RadZ = 3.4,
			Speed = 0.48 + i * 0.05,
			Phase = i * 1.4,
			Kind = "Chicken",
			BaseY = by,
		})
	end

	for i = 1, 3 do
		local shModel, by = buildSheep(i)
		attachAnimalPrompt(
			shModel,
			"Sheep_" .. tostring(i),
			"🐑 Domba Wol #" .. tostring(i),
			"Sheep",
			"Pupuk kandang domba mengandung Kalium (K) tinggi yang membuat buah tomat, cabai, dan stroberi lebih manis!"
		)
		table.insert(animals, {
			Model = shModel,
			Center = penCenter + Vector3.new(-8 + i * 5.8, by, -1.5 + (i % 2) * 4.5),
			RadX = 5.2,
			RadZ = 3.8,
			Speed = 0.28 + i * 0.04,
			Phase = i * 2.1,
			Kind = "Sheep",
			BaseY = by,
		})
	end

	local cowSpots = { Color3.fromRGB(48, 44, 42), Color3.fromRGB(132, 78, 44), Color3.fromRGB(58, 54, 52) }
	for i = 1, 3 do
		local cowModel, by = buildCow(i, cowSpots[i])
		attachAnimalPrompt(
			cowModel,
			"Cow_" .. tostring(i),
			"🐄 Sapi Perah #" .. tostring(i),
			"Cow",
			"Sistem integrasi ternak-tanaman memanfaatkan kompos sapi untuk memperbaiki struktur tanah & mengurangi pupuk kimia!"
		)
		table.insert(animals, {
			Model = cowModel,
			Center = penCenter + Vector3.new(-9 + i * 6.5, by, 1.5 - (i % 2) * 5.5),
			RadX = 5.6,
			RadZ = 4.2,
			Speed = 0.18 + i * 0.03,
			Phase = i * 2.4,
			Kind = "Cow",
			BaseY = by,
		})
	end

	local butterflySpots = {
		{ Vector3.new(-46, 3.6, 54), Color3.fromRGB(252, 206, 78) },
		{ Vector3.new(-58, 4.0, 42), Color3.fromRGB(122, 218, 252) },
		{ Vector3.new(44, 3.8, 36), Color3.fromRGB(252, 148, 178) },
		{ Vector3.new(54, 3.5, 76), Color3.fromRGB(255, 226, 118) },
		{ Vector3.new(12, 4.2, -10), Color3.fromRGB(168, 236, 142) },
		{ Vector3.new(-14, 3.9, -14), Color3.fromRGB(252, 184, 96) },
		{ Vector3.new(-92, 3.8, 86), Color3.fromRGB(244, 166, 248) },
		{ Vector3.new(112, 3.7, 12), Color3.fromRGB(255, 212, 92) },
	}
	for i, bSpec in ipairs(butterflySpots) do
		local bModel = buildButterfly(i, bSpec[2])
		table.insert(animals, {
			Model = bModel,
			Center = bSpec[1],
			RadX = 5.5,
			RadZ = 4.8,
			Speed = 0.88 + (i % 3) * 0.16,
			Phase = i * 1.15,
			Kind = "Butterfly",
			BaseY = bSpec[1].Y,
		})
	end

	local animAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		animAccum += dt
		if animAccum < 0.06 then
			return
		end
		animAccum = 0
		local now = os.clock()
		for _, a in ipairs(animals) do
			if a.Model.Parent then
				local u = now * a.Speed + a.Phase
				local x = a.Center.X + math.cos(u) * a.RadX
				local z = a.Center.Z + math.sin(u * (if a.Kind == "Butterfly" then 2 else 1)) * a.RadZ
				local nx = a.Center.X + math.cos(u + 0.08) * a.RadX
				local nz = a.Center.Z + math.sin((u + 0.08) * (if a.Kind == "Butterfly" then 2 else 1)) * a.RadZ
				local bobY = if a.Kind == "Butterfly"
					then math.sin(now * 6.5 + a.Phase) * 0.55
					elseif a.Kind == "Chicken" then math.abs(math.sin(now * 5.2 + a.Phase)) * 0.12
					else math.sin(now * 2.2 + a.Phase) * 0.05
				local pNow = Vector3.new(x, a.BaseY + bobY, z)
				local pNext = Vector3.new(nx, a.BaseY + bobY, nz)
				if (pNext - pNow).Magnitude > 0.001 then
					a.Model:PivotTo(CFrame.lookAt(pNow, pNext))
				end
			end
		end
	end)
end

-- 9. DERMAGA PANCING KAYU DI SUNGAI BARAT & SUNGAI SELATAN (Mini-game Memancing Santai!)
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
	buildAnimatedRiverFish(folder)
	buildLiveVillageLivestockAndButterflies(folder)
	buildFishingPiers(folder)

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
