--!strict
-- ServerScriptService/Services/VillageDetailBuilder.luau
-- Detail pedesaan asli Indonesia × Studio Ghibli:
--   * Kincir Air kayu 8-jari-jari berputar LANGSUNG DI DALAM AIR Sungai Barat (X = -137.5, bukan di tanah!)
--   * Rerumputan hias, pakis, semak, & bunga liar alami di seluruh desa
--   * Pos Ronda dengan kentongan bambu, Sumur timba batu kali, Orang-orangan sawah, Saung sawah
--   * Peti sayur/buah realistis, tumpukan jerami, gerobak kebun, batu pijakan & batu sungai organik

local RunService = game:GetService("RunService")

local VillageDetailBuilder = {}
local compostPromptRef: ProximityPrompt? = nil

function VillageDetailBuilder.GetCompostPrompt(): ProximityPrompt?
	return compostPromptRef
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

	-- Pondasi batu kali tebal menancap dalam sampai dasar sungai (Y = -8.5..+2.6) -> 0% melayang!
	makePart({
		Name = "MillStoneFoundation",
		Size = Vector3.new(11.5, 11.2, 13.0),
		Position = millCenter + Vector3.new(0, -3.0, 0),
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

	local schoolSpecs = {
		-- Kawanan Ikan di Sungai Selatan (Z = 390, permukaan air Y = -1.8 -> berenang jelas di Y = -2.45..-3.15 dekat jembatan!)
		{ Vector3.new(26, -2.50, 390), 16, 8.5, 0.55, true, 1.18 },
		{ Vector3.new(34, -2.75, 388), 14, 7.5, 0.62, false, 1.05 },
		{ Vector3.new(12, -2.55, 392), 18, 8.0, 0.48, true, 1.25 },
		{ Vector3.new(-8, -2.65, 389), 15, 8.5, 0.58, false, 1.12 },
		{ Vector3.new(52, -2.50, 391), 17, 8.2, 0.52, true, 1.20 },
		{ Vector3.new(64, -2.85, 388), 15, 7.0, 0.66, false, 0.98 },
		{ Vector3.new(-32, -2.55, 390), 18, 8.5, 0.50, true, 1.15 },
		{ Vector3.new(-58, -2.70, 391), 20, 8.0, 0.46, false, 1.28 },
		{ Vector3.new(86, -2.60, 390), 19, 8.5, 0.54, true, 1.10 },
		{ Vector3.new(108, -2.80, 389), 16, 7.5, 0.60, false, 1.02 },
		{ Vector3.new(-86, -2.58, 390), 18, 8.2, 0.52, true, 1.18 },
		{ Vector3.new(20, -2.95, 387), 13, 6.8, 0.68, false, 0.94 },
		{ Vector3.new(42, -2.62, 393), 15, 7.6, 0.57, false, 1.14 },
		{ Vector3.new(-18, -2.52, 392), 14, 7.8, 0.61, true, 1.08 },

		-- Kawanan Ikan di Sungai Barat (X = -144, di bawah Jembatan Barat & sekitar Kincir Air!)
		{ Vector3.new(-144, -2.52, -10), 6.5, 16, 0.56, true, 1.16 },
		{ Vector3.new(-143, -2.72, -18), 6.0, 14, 0.63, false, 1.04 },
		{ Vector3.new(-145, -2.58, 6), 6.8, 17, 0.50, true, 1.22 },
		{ Vector3.new(-144, -2.65, 22), 6.2, 15, 0.58, false, 1.12 },
		{ Vector3.new(-143, -2.50, 42), 6.5, 18, 0.49, true, 1.20 },
		{ Vector3.new(-145, -2.80, 64), 6.0, 16, 0.55, false, 1.06 },
		{ Vector3.new(-144, -2.56, -42), 6.4, 17, 0.52, true, 1.15 },
		{ Vector3.new(-143, -2.70, -68), 6.2, 16, 0.59, false, 1.08 },
		{ Vector3.new(-145, -2.60, 88), 6.5, 16, 0.53, false, 1.14 },
		{ Vector3.new(-144, -2.88, -2), 5.8, 13, 0.67, false, 0.96 },

		-- 4 Ikan Koi Mungil Berenang Melingkar di Kolam Air Mancur Alun-Alun (Y = 1.24, pusat 0, -10)!
		{ Vector3.new(0, 1.22, -10), 3.2, 3.2, 0.85, false, 0.56 },
		{ Vector3.new(0, 1.18, -10), 2.7, 2.7, 0.92, false, 0.52 },
		{ Vector3.new(0, 1.24, -10), 3.5, 3.5, 0.78, false, 0.58 },
		{ Vector3.new(0, 1.20, -10), 2.4, 2.4, 0.98, false, 0.50 },
	}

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

-- 8. KANDANG TERNAK DESA HIDUP (Ayam Kampung, Sapi Perah, Kotak Kompos Organik Gratis) & KUPU-KUPU KEBUN!
local function buildLiveVillageLivestockAndButterflies(parent: Instance)
	local penCenter = Vector3.new(-102, 0, 96)
	local penFolder = Instance.new("Folder")
	penFolder.Name = "KandangTernakDesa"
	penFolder.Parent = parent

	-- Pagar kayu kandang ternak (22 x 16 stud) dengan pintu terbuka menghadap timur
	local halfW, halfD = 11, 8
	local fenceCol = Color3.fromRGB(142, 102, 64)
	for _, sideZ in ipairs({ -halfD, halfD }) do
		makePart({ Name = "PenRailTop", Size = Vector3.new(halfW * 2, 0.35, 0.32), Position = penCenter + Vector3.new(0, 2.4, sideZ), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
		makePart({ Name = "PenRailMid", Size = Vector3.new(halfW * 2, 0.32, 0.28), Position = penCenter + Vector3.new(0, 1.3, sideZ), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	end
	makePart({ Name = "PenRailWestTop", Size = Vector3.new(0.32, 0.35, halfD * 2), Position = penCenter + Vector3.new(-halfW, 2.4, 0), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	makePart({ Name = "PenRailWestMid", Size = Vector3.new(0.28, 0.32, halfD * 2), Position = penCenter + Vector3.new(-halfW, 1.3, 0), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	for _, zSeg in ipairs({ -5.5, 5.5 }) do
		makePart({ Name = "PenRailEastTop", Size = Vector3.new(0.32, 0.35, 5.0), Position = penCenter + Vector3.new(halfW, 2.4, zSeg), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
		makePart({ Name = "PenRailEastMid", Size = Vector3.new(0.28, 0.32, 5.0), Position = penCenter + Vector3.new(halfW, 1.3, zSeg), Color = fenceCol, Material = Enum.Material.Wood, Parent = penFolder })
	end
	for px = -halfW, halfW, 5.5 do
		for _, pz in ipairs({ -halfD, halfD }) do
			makePart({ Name = "PenPost", Size = Vector3.new(0.5, 3.0, 0.5), Position = penCenter + Vector3.new(px, 1.5, pz), Color = Color3.fromRGB(116, 80, 48), Material = Enum.Material.Wood, Parent = penFolder })
		end
	end

	-- Bak pakan jerami & palung air minum ternak
	makePart({ Name = "HayTrough", Size = Vector3.new(4.4, 1.0, 1.8), Position = penCenter + Vector3.new(-7.5, 0.5, -5.2), Color = Color3.fromRGB(122, 86, 52), Material = Enum.Material.WoodPlanks, Parent = penFolder })
	makePart({ Name = "HayPile", Size = Vector3.new(3.8, 0.75, 1.4), Position = penCenter + Vector3.new(-7.5, 1.15, -5.2), Color = Color3.fromRGB(224, 192, 92), Material = Enum.Material.Grass, CanCollide = false, Parent = penFolder })

	-- Kotak Kompos Pupuk Organik Gratis di sisi timur kandang (bisa diambil pemain berkala!)
	local compostBox = makePart({
		Name = "KotakKomposOrganik",
		Size = Vector3.new(3.6, 2.1, 2.8),
		Position = penCenter + Vector3.new(halfW + 2.8, 1.05, -4.5),
		Color = Color3.fromRGB(118, 84, 52),
		Material = Enum.Material.WoodPlanks,
		Parent = penFolder,
	})
	makePart({
		Name = "CompostSoilTop",
		Size = Vector3.new(3.2, 0.45, 2.4),
		Position = compostBox.Position + Vector3.new(0, 1.02, 0),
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

	type AnimalEntry = { Model: Model, Center: Vector3, RadX: number, RadZ: number, Speed: number, Phase: number, Kind: string }
	local animals: { AnimalEntry } = {}

	local function buildChicken(idx: number, bodyCol: Color3): Model
		local m = Instance.new("Model")
		m.Name = "AyamKampung_" .. tostring(idx)
		m.Parent = penFolder
		local body = makePart({ Name = "Body", Size = Vector3.new(1.05, 0.9, 1.35), Position = penCenter + Vector3.new(0, 0.85, 0), Color = bodyCol, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = body
		m.PrimaryPart = body
		local head = makePart({ Name = "Head", Size = Vector3.new(0.62, 0.62, 0.65), Position = body.Position + Vector3.new(0, 0.55, -0.58), Color = bodyCol, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		local hsm = Instance.new("SpecialMesh")
		hsm.MeshType = Enum.MeshType.Sphere
		hsm.Parent = head
		makePart({ Name = "Comb", Size = Vector3.new(0.16, 0.30, 0.38), Position = head.Position + Vector3.new(0, 0.34, 0), Color = Color3.fromRGB(218, 48, 42), CanCollide = false, Parent = m })
		makePart({ Name = "Beak", Size = Vector3.new(0.20, 0.16, 0.32), Position = head.Position + Vector3.new(0, -0.05, -0.36), Color = Color3.fromRGB(242, 168, 42), CanCollide = false, Parent = m })
		for _, sx in ipairs({ -0.22, 0.22 }) do
			makePart({ Name = "Leg", Size = Vector3.new(0.12, 0.45, 0.12), Position = body.Position + Vector3.new(sx, -0.55, 0), Color = Color3.fromRGB(234, 158, 40), CanCollide = false, Parent = m })
		end
		return m
	end

	local function buildCow(idx: number, spotCol: Color3): Model
		local m = Instance.new("Model")
		m.Name = "SapiDesa_" .. tostring(idx)
		m.Parent = penFolder
		local body = makePart({ Name = "Body", Size = Vector3.new(2.3, 2.1, 4.1), Position = penCenter + Vector3.new(0, 2.1, 0), Color = Color3.fromRGB(244, 240, 232), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		m.PrimaryPart = body
		makePart({ Name = "SpotA", Size = Vector3.new(2.36, 1.1, 1.4), Position = body.Position + Vector3.new(0, 0.2, 0.4), Color = spotCol, CanCollide = false, Parent = m })
		makePart({ Name = "Head", Size = Vector3.new(1.5, 1.45, 1.65), Position = body.Position + Vector3.new(0, 0.45, -2.55), Color = Color3.fromRGB(244, 240, 232), CanCollide = false, Parent = m })
		makePart({ Name = "Snout", Size = Vector3.new(1.25, 0.72, 0.55), Position = body.Position + Vector3.new(0, 0.08, -3.45), Color = Color3.fromRGB(234, 178, 172), CanCollide = false, Parent = m })
		for _, sx in ipairs({ -0.65, 0.65 }) do
			makePart({ Name = "Horn", Size = Vector3.new(0.22, 0.55, 0.22), Position = body.Position + Vector3.new(sx, 1.32, -2.35), Color = Color3.fromRGB(218, 206, 174), CanCollide = false, Parent = m })
			for _, sz in ipairs({ -1.35, 1.35 }) do
				makePart({ Name = "Leg", Size = Vector3.new(0.48, 1.65, 0.48), Position = body.Position + Vector3.new(sx, -1.25, sz), Color = Color3.fromRGB(238, 232, 224), CanCollide = false, Parent = m })
			end
		end
		return m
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

	local chickenCols = { Color3.fromRGB(248, 242, 228), Color3.fromRGB(196, 118, 62), Color3.fromRGB(236, 212, 162), Color3.fromRGB(142, 86, 52), Color3.fromRGB(246, 238, 224) }
	for i = 1, 5 do
		local cModel = buildChicken(i, chickenCols[i])
		table.insert(animals, {
			Model = cModel,
			Center = penCenter + Vector3.new(-2 + (i - 3) * 2.5, 0.85, 2.2 - (i % 2) * 3.0),
			RadX = 3.2,
			RadZ = 2.6,
			Speed = 0.52 + i * 0.06,
			Phase = i * 1.4,
			Kind = "Chicken",
		})
	end

	local cowSpots = { Color3.fromRGB(52, 48, 46), Color3.fromRGB(132, 82, 48) }
	for i = 1, 2 do
		local cowModel = buildCow(i, cowSpots[i])
		table.insert(animals, {
			Model = cowModel,
			Center = penCenter + Vector3.new(if i == 1 then -3.5 else 3.2, 2.1, if i == 1 then -1.2 else 1.5),
			RadX = 3.8,
			RadZ = 2.8,
			Speed = 0.22 + i * 0.04,
			Phase = i * 2.6,
			Kind = "Cow",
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
					elseif a.Kind == "Chicken" then math.abs(math.sin(now * 5.2 + a.Phase)) * 0.14
					else math.sin(now * 2.2 + a.Phase) * 0.06
				local pNow = Vector3.new(x, a.Center.Y + bobY, z)
				local pNext = Vector3.new(nx, a.Center.Y + bobY, nz)
				if (pNext - pNow).Magnitude > 0.001 then
					a.Model:PivotTo(CFrame.lookAt(pNow, pNext))
				end
			end
		end
	end)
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
end

return VillageDetailBuilder
