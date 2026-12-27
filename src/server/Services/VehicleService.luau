--!strict
-- ServerScriptService/Services/VehicleService.luau
-- Sistem SEPEDA DESA 3D REALISTIS & 100% ANTI-TENGGELAM:
--   * Menggantikan motor/Kereta Angin dengan Sepeda Klasik Pedesaan berkeranjang rotan, stang,
--     lampu depan, bel kuningan, sadel kulit, pedal, & dua roda berjari-jari yang berputar!
--   * Menggunakan Dual-Wheel Terrain Raycast Kinematic Ground-Tracking (Chassis Anchored = true
--     + Model:PivotTo) sehingga 0% tenggelam ke dalam tanah/terrain, 0% terbalik, 0% nyangkut,
--     otomatis mengikuti kontur jembatan, jalan desa, maupun jalanan lika-liku hutan & pegunungan!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))

local VehicleService = {}

type BikeEntry = {
	Model: Model,
	Chassis: Part,
	Seat: VehicleSeat,
	Prompt: ProximityPrompt,
	Headlight: SpotLight,
	FrontWheelParts: { { Part: BasePart, RelCF: CFrame } },
	RearWheelParts: { { Part: BasePart, RelCF: CFrame } },
	WheelSpinAngle: number,
	CurrentSpeed: number,
	CurrentYaw: number,
	CurrentPitch: number,
	CurrentRoll: number,
	OwnerUserId: number?,
	DriverPlayer: Player?,
}

local bikes: { BikeEntry } = {}
local playerBikes: { [number]: BikeEntry } = {}
local vehiclesFolder: Folder? = nil
local speedRemote: RemoteEvent? = nil

local RIDE_HEIGHT = 1.29 -- Radius roda 1.25 + 0.04 stud -> kedua ban sepeda menapak jelas di atas jalan & papan jembatan!
-- Kecepatan sepeda biasa (+-17 km/jam): sedikit di atas lari pemain, dengan kayuhan yang naik perlahan (0 -> puncak +-2,5 detik)
local MAX_FORWARD_SPEED = 34
local MAX_REVERSE_SPEED = 6
local ACCEL_RATE = 14
local DECEL_RATE = 24
local TURN_SPEED = 1.9

local function weldParts(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function makePart(chassis: Part, parent: Instance, props: {
	Name: string,
	Size: Vector3,
	Offset: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	WeldToChassis: boolean?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.CFrame = chassis.CFrame * props.Offset
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.Metal
	if props.Shape then
		p.Shape = props.Shape
	end
	if props.Transparency ~= nil then
		p.Transparency = props.Transparency
	end
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	if props.WeldToChassis ~= false then
		weldParts(chassis, p)
	end
	return p
end

-- Raycast permukaan padat (tanah, jalan, jembatan) sambil mengabaikan kendaraan, karakter, & dekorasi non-collide
-- PENTING: Masukkan part non-collide (mis. DeckPlankRib jembatan) ke daftar Exclude tanpa menggeser origin ke bawah,
-- sehingga raycast TIDAK PERNAH menembus papan jembatan (ArchDeck) di bawahnya!
local function raycastGround(x: number, yStart: number, z: number, ignoreInstances: { Instance }): (boolean, number, boolean)
	local excludeList: { Instance } = table.clone(ignoreInstances)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList
	params.IgnoreWater = false

	local origin = Vector3.new(x, yStart, z)
	local dir = Vector3.new(0, -260, 0)

	for _ = 1, 10 do
		local res = Workspace:Raycast(origin, dir, params)
		if not res then
			return false, 0, false
		end
		if res.Material == Enum.Material.Water then
			return true, res.Position.Y, true
		end
		local hit = res.Instance
		if hit:IsA("Terrain") or (hit:IsA("BasePart") and hit.CanCollide) then
			return true, res.Position.Y, false
		end
		-- Tambahkan part non-collide (DeckPlankRib, daun, bunga, aura) ke daftar Exclude dan tembak ulang dari origin yang sama!
		table.insert(excludeList, hit)
		params.FilterDescendantsInstances = excludeList
	end
	return false, 0, false
end

local function raycastObstacleForward(origin: Vector3, dirUnit: Vector3, dist: number, ignoreInstances: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreInstances
	params.IgnoreWater = true

	local res = Workspace:Raycast(origin, dirUnit * dist, params)
	if not res then
		return false
	end
	local hit = res.Instance
	if hit:IsA("Terrain") then
		-- Hanya anggap hambatan bila tebing batu curam (normal hampir horizontal!)
		return res.Normal.Y < 0.40
	end
	if hit:IsA("BasePart") and hit.CanCollide then
		-- Abaikan permukaan miring rendah / tanjakan jembatan / jalan paping agar sepeda mulus naik jembatan!
		if res.Normal.Y > 0.30 then
			return false
		end
		local lowName = string.lower(hit.Name)
		if
			string.find(lowName, "ramp", 1, true)
			or string.find(lowName, "archdeck", 1, true)
			or string.find(lowName, "bridge", 1, true)
			or string.find(lowName, "road", 1, true)
			or string.find(lowName, "paving", 1, true)
		then
			return false
		end
		return true
	end
	return false
end

local function buildWheel(
	chassis: Part,
	model: Model,
	zOffset: number,
	prefix: string
): { { Part: BasePart, RelCF: CFrame } }
	local parts: { { Part: BasePart, RelCF: CFrame } } = {}
	local wheelCenter = CFrame.new(0, 0, zOffset)
	local tireColor = Color3.fromRGB(36, 38, 42)
	local rimSilver = Color3.fromRGB(204, 210, 216)

	-- Ban karet sepeda tipis (diameter 2.5 stud -> jari-jari 1.25)
	makePart(chassis, model, {
		Name = prefix .. "Tire",
		Size = Vector3.new(0.28, 2.50, 2.50),
		Offset = wheelCenter,
		Color = tireColor,
		Material = Enum.Material.Rubber,
		Shape = Enum.PartType.Cylinder,
	})
	-- Velg logam perak
	makePart(chassis, model, {
		Name = prefix .. "Rim",
		Size = Vector3.new(0.30, 2.08, 2.08),
		Offset = wheelCenter,
		Color = rimSilver,
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
	})
	-- Lubang bagian dalam transparan gelap + hub tengah
	makePart(chassis, model, {
		Name = prefix .. "Inner",
		Size = Vector3.new(0.32, 1.82, 1.82),
		Offset = wheelCenter,
		Color = Color3.fromRGB(64, 72, 68),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.72,
		Shape = Enum.PartType.Cylinder,
	})
	makePart(chassis, model, {
		Name = prefix .. "Hub",
		Size = Vector3.new(0.46, 0.42, 0.42),
		Offset = wheelCenter,
		Color = Color3.fromRGB(168, 174, 180),
		Material = Enum.Material.Metal,
		Shape = Enum.PartType.Cylinder,
	})

	-- 2 palang jari-jari perak yang ikut berputar saat dikayuh!
	for _, angDeg in ipairs({ 0, 90 }) do
		local rel = CFrame.Angles(math.rad(angDeg), 0, 0)
		local sp = makePart(chassis, model, {
			Name = prefix .. "Spoke_" .. tostring(angDeg),
			Size = Vector3.new(0.10, 2.02, 0.10),
			Offset = wheelCenter * rel,
			Color = rimSilver,
			Material = Enum.Material.Metal,
			WeldToChassis = false,
		})
		sp.Anchored = true
		table.insert(parts, { Part = sp, RelCF = rel })
	end

	return parts
end

function VehicleService.SpawnBicycle(name: string, xzPos: Vector3, yawRad: number, frameColor: Color3, labelText: string): BikeEntry
	if not vehiclesFolder then
		local existing = Workspace:FindFirstChild("Vehicles")
		if existing and existing:IsA("Folder") then
			vehiclesFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "Vehicles"
			f.Parent = Workspace
			vehiclesFolder = f
		end
	end

	local ignore: { Instance } = if vehiclesFolder then { vehiclesFolder } else {}
	local hit, groundY, _ = raycastGround(xzPos.X, 120, xzPos.Z, ignore)
	local spawnY = (if hit then groundY else 0.30) + RIDE_HEIGHT
	local spawnCF = CFrame.new(xzPos.X, spawnY, xzPos.Z) * CFrame.Angles(0, yawRad, 0)

	local model = Instance.new("Model")
	model.Name = name
	model.Parent = vehiclesFolder

	-- 1. Core Chassis (SELALU Anchored = true -> 100% ANTI-TENGGELAM & 0% GLITCH FISIKA!)
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(1.2, 0.6, 4.6)
	chassis.CFrame = spawnCF
	chassis.Transparency = 1
	chassis.Anchored = true
	chassis.CanCollide = false
	chassis.Parent = model
	model.PrimaryPart = chassis
	-- Bentuk rincinya (mesh) dipasang BikeController di layar pemain; balok di bawah ini menjadi cadangannya
	model:SetAttribute("WarnaRangka", frameColor)

	local chrome = Color3.fromRGB(214, 218, 224)
	local leatherBrown = Color3.fromRGB(116, 72, 42)
	local brassGold = Color3.fromRGB(224, 182, 84)
	local wickerTan = Color3.fromRGB(194, 152, 92)

	-- 2. Dua Roda Sepeda Klasik (Depan Z = -2.05, Belakang Z = +2.05)
	local frontWheelParts = buildWheel(chassis, model, -2.05, "FrontWheel_")
	local rearWheelParts = buildWheel(chassis, model, 2.05, "RearWheel_")

	-- Spakbor (Fender) melengkung di atas kedua roda
	makePart(chassis, model, {
		Name = "FrontFender",
		Size = Vector3.new(0.42, 0.14, 1.55),
		Offset = CFrame.new(0, 1.32, -2.02) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = frameColor,
	})
	makePart(chassis, model, {
		Name = "RearFender",
		Size = Vector3.new(0.42, 0.14, 1.65),
		Offset = CFrame.new(0, 1.32, 2.05) * CFrame.Angles(math.rad(10), 0, 0),
		Color = frameColor,
	})

	-- 3. Rangka Sepeda Klasik (Diamond Frame + Garpu Depan + Rantai/Pedal)
	-- Pipa bawah (Down Tube) & Pipa atas (Top Tube)
	makePart(chassis, model, {
		Name = "DownTube",
		Size = Vector3.new(0.22, 0.22, 2.45),
		Offset = CFrame.new(0, 0.65, -0.45) * CFrame.Angles(math.rad(-32), 0, 0),
		Color = frameColor,
	})
	makePart(chassis, model, {
		Name = "TopTube",
		Size = Vector3.new(0.20, 0.20, 2.15),
		Offset = CFrame.new(0, 1.38, -0.35) * CFrame.Angles(math.rad(-6), 0, 0),
		Color = frameColor,
	})
	-- Pipa sadel (Seat Tube)
	makePart(chassis, model, {
		Name = "SeatTube",
		Size = Vector3.new(0.22, 1.4, 0.22),
		Offset = CFrame.new(0, 0.66, 0.58) * CFrame.Angles(math.rad(14), 0, 0),
		Color = frameColor,
	})
	-- Garpu belakang (ChainStay & SeatStay kiri-kanan)
	for _, sx in ipairs({ -0.24, 0.24 }) do
		makePart(chassis, model, {
			Name = "ChainStay",
			Size = Vector3.new(0.14, 0.14, 1.65),
			Offset = CFrame.new(sx, 0.05, 1.28),
			Color = frameColor,
		})
		makePart(chassis, model, {
			Name = "SeatStay",
			Size = Vector3.new(0.14, 0.14, 1.95),
			Offset = CFrame.new(sx, 0.78, 1.32) * CFrame.Angles(math.rad(-40), 0, 0),
			Color = frameColor,
		})
		-- Garpu roda depan (Front Fork)
		makePart(chassis, model, {
			Name = "FrontFork",
			Size = Vector3.new(0.16, 1.95, 0.18),
			Offset = CFrame.new(sx, 0.85, -1.72) * CFrame.Angles(math.rad(-18), 0, 0),
			Color = frameColor,
		})
	end

	-- Gir rantai tengah & pedal kiri-kanan
	makePart(chassis, model, {
		Name = "CrankGear",
		Size = Vector3.new(0.16, 0.88, 0.88),
		Offset = CFrame.new(0.22, 0.06, 0.42),
		Color = chrome,
		Shape = Enum.PartType.Cylinder,
	})
	for _, px in ipairs({ -0.58, 0.58 }) do
		makePart(chassis, model, {
			Name = "Pedal",
			Size = Vector3.new(0.45, 0.14, 0.32),
			Offset = CFrame.new(px, if px > 0 then 0.28 else -0.16, 0.42),
			Color = Color3.fromRGB(48, 48, 52),
		})
	end

	-- 4. Stang Sepeda Krom + Pegangan Kulit + Bel Kuningan + Keranjang Rotan Depan + Lampu!
	makePart(chassis, model, {
		Name = "HeadTube",
		Size = Vector3.new(0.26, 1.35, 0.26),
		Offset = CFrame.new(0, 1.85, -1.42) * CFrame.Angles(math.rad(-16), 0, 0),
		Color = chrome,
	})
	makePart(chassis, model, {
		Name = "HandlebarCenter",
		Size = Vector3.new(2.35, 0.16, 0.16),
		Offset = CFrame.new(0, 2.45, -1.26),
		Color = chrome,
	})
	for _, gx in ipairs({ -1.08, 1.08 }) do
		makePart(chassis, model, {
			Name = "HandleGrip",
			Size = Vector3.new(0.55, 0.22, 0.22),
			Offset = CFrame.new(gx, 2.45, -1.14) * CFrame.Angles(0, math.rad(if gx > 0 then 22 else -22), 0),
			Color = leatherBrown,
			Material = Enum.Material.Leather,
		})
	end
	makePart(chassis, model, {
		Name = "BicycleBell",
		Size = Vector3.new(0.28, 0.24, 0.28),
		Offset = CFrame.new(0.62, 2.60, -1.26),
		Color = brassGold,
		Shape = Enum.PartType.Ball,
	})

	-- Keranjang Rotan Depan berisi sedikit sayuran segar khas petani desa!
	makePart(chassis, model, {
		Name = "FrontBasket",
		Size = Vector3.new(1.35, 0.85, 0.95),
		Offset = CFrame.new(0, 1.98, -2.02),
		Color = wickerTan,
		Material = Enum.Material.WoodPlanks,
	})
	makePart(chassis, model, {
		Name = "BasketGreens",
		Size = Vector3.new(1.05, 0.35, 0.65),
		Offset = CFrame.new(0, 2.42, -2.02),
		Color = Color3.fromRGB(98, 168, 82),
		Material = Enum.Material.Grass,
	})

	-- Lampu depan sepeda klasik
	local lamp = makePart(chassis, model, {
		Name = "BikeHeadlamp",
		Size = Vector3.new(0.45, 0.45, 0.45),
		Offset = CFrame.new(0, 1.62, -2.55),
		Color = Color3.fromRGB(255, 240, 176),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
	})
	local spot = Instance.new("SpotLight")
	spot.Color = Color3.fromRGB(255, 236, 178)
	spot.Brightness = 2.4
	spot.Range = 54
	spot.Angle = 62
	spot.Face = Enum.NormalId.Front
	spot.Shadows = false
	spot.Enabled = false
	spot.Parent = lamp

	-- Boncengan belakang logam
	makePart(chassis, model, {
		Name = "RearRack",
		Size = Vector3.new(0.95, 0.14, 1.65),
		Offset = CFrame.new(0, 1.48, 2.05),
		Color = Color3.fromRGB(72, 76, 82),
	})

	-- 5. Sadel Kulit Sepeda (VehicleSeat di Y = +1.36 -> posisi duduk pemain tegak nyaman di atas sadel!)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(1.05, 0.34, 1.35)
	seat.CFrame = chassis.CFrame * CFrame.new(0, 1.36, 0.8)
	seat.Color = leatherBrown
	seat.Material = Enum.Material.Leather
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = MAX_FORWARD_SPEED
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Anchored = false
	seat.CanCollide = false
	seat.Massless = true
	seat.Parent = model
	weldParts(chassis, seat)

	-- Papan nama melayang bersih bergaya storybook di atas Sepeda
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 28)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 55
	bb.Parent = seat

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(255, 248, 224)
	lbl.TextStrokeColor3 = Color3.fromRGB(36, 26, 18)
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextScaled = true
	lbl.Text = labelText
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Naik Sepeda"
	prompt.ObjectText = labelText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	local entry: BikeEntry = {
		Model = model,
		Chassis = chassis,
		Seat = seat,
		Prompt = prompt,
		Headlight = spot,
		FrontWheelParts = frontWheelParts,
		RearWheelParts = rearWheelParts,
		WheelSpinAngle = 0,
		CurrentSpeed = 0,
		CurrentYaw = yawRad,
		CurrentPitch = 0,
		CurrentRoll = 0,
		OwnerUserId = nil,
		DriverPlayer = nil,
	}

	prompt.Triggered:Connect(function(player)
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum and not seat.Occupant then
			seat:Sit(hum)
		end
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occ = seat.Occupant
		local occupied = (occ ~= nil)
		prompt.Enabled = not occupied
		spot.Enabled = occupied

		if occupied and occ then
			local char = occ.Parent
			local drv = if char then Players:GetPlayerFromCharacter(char) else nil
			entry.DriverPlayer = drv
			if drv and speedRemote then
				speedRemote:FireClient(drv, { Riding = true, SpeedKmh = 0 })
			end
		else
			local prevDriver = entry.DriverPlayer
			entry.CurrentSpeed = 0
			entry.CurrentRoll = 0
			if prevDriver and speedRemote then
				speedRemote:FireClient(prevDriver, { Riding = false, SpeedKmh = 0 })
			end
			-- Pastikan pemain yang turun berdiri aman di atas tanah (anti nyangkut!)
			if prevDriver and prevDriver.Character then
				local hrp = prevDriver.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp:IsA("BasePart") then
					task.defer(function()
						if hrp.Parent then
							local sidePos = (chassis.CFrame * CFrame.new(2.6, 2.2, 0)).Position
							hrp.CFrame = CFrame.new(sidePos) * CFrame.Angles(0, entry.CurrentYaw, 0)
						end
					end)
				end
			end
			entry.DriverPlayer = nil
		end
	end)

	CollectionService:AddTag(model, "SepedaDesa")
	table.insert(bikes, entry)
	return entry
end

local function updateWheelSpokes(entry: BikeEntry)
	local baseCF = entry.Chassis.CFrame
	local spinCF = CFrame.Angles(-entry.WheelSpinAngle, 0, 0)
	local frontCenter = baseCF * CFrame.new(0, 0, -2.05) * spinCF
	local rearCenter = baseCF * CFrame.new(0, 0, 2.05) * spinCF
	for _, item in ipairs(entry.FrontWheelParts) do
		item.Part.CFrame = frontCenter * item.RelCF
	end
	for _, item in ipairs(entry.RearWheelParts) do
		item.Part.CFrame = rearCenter * item.RelCF
	end
end

function VehicleService.SummonMotorForPlayer(player: Player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	-- Sepeda hanya tersedia di kawasan Pedesaan Desa Harmoni (bukan di Gubuk Hutan / Zona Penelitian!)
	if hrp.Position.Z > 180 then
		local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
		local notify = if remotes then remotes:FindFirstChild("NotifyPlayer") else nil
		if notify and notify:IsA("RemoteEvent") then
			notify:FireClient(player, {
				Title = "Sepeda Hanya di Pedesaan",
				Message = "Sepeda desa hanya tersedia untuk berkeliling di kawasan Pedesaan Desa Harmoni.",
				Kind = "Info",
			})
		end
		return
	end

	local targetXZ = (hrp.CFrame * CFrame.new(5.0, 0, -3.5)).Position
	local _, yaw, _ = hrp.CFrame:ToOrientation()
	local ignore: { Instance } = { char }
	if vehiclesFolder then
		table.insert(ignore, vehiclesFolder)
	end
	local hit, groundY, isWater = raycastGround(targetXZ.X, hrp.Position.Y + 18, targetXZ.Z, ignore)
	local safeY = (if hit and not isWater then groundY else math.max(0.25, hrp.Position.Y - 3)) + RIDE_HEIGHT
	local uprightCF = CFrame.new(targetXZ.X, safeY, targetXZ.Z) * CFrame.Angles(0, yaw, 0)

	local existing = playerBikes[player.UserId]
	if existing and existing.Model.Parent then
		existing.CurrentSpeed = 0
		existing.CurrentYaw = yaw
		existing.CurrentPitch = 0
		existing.CurrentRoll = 0
		existing.Model:PivotTo(uprightCF)
		updateWheelSpokes(existing)
	else
		local v = VehicleService.SpawnBicycle(
			"Sepeda_" .. player.Name,
			Vector3.new(targetXZ.X, 0, targetXZ.Z),
			yaw,
			Color3.fromRGB(68, 128, 92),
			"Sepeda " .. player.Name
		)
		v.OwnerUserId = player.UserId
		playerBikes[player.UserId] = v
	end
end

function VehicleService.Init(remotes: Folder)
	local sr = remotes:FindFirstChild("VespaTelemetry")
	if sr and sr:IsA("RemoteEvent") then
		speedRemote = sr
	end

	-- Sepeda HANYA tersedia di kawasan Pedesaan Desa Harmoni (dihapus dari Gubuk Hutan & Zona Penelitian!)
	-- 1. Sepeda Desa di tepi Kebun Utama Pedesaan
	VehicleService.SpawnBicycle(
		"Sepeda_Kebun",
		Vector3.new(-12, 0, 48),
		0,
		Color3.fromRGB(184, 78, 64),
		"Sepeda Kebun Desa"
	)

	-- 2. Sepeda Klasik di tepi Alun-alun / Pedesaan Desa Harmoni
	VehicleService.SpawnBicycle(
		"Sepeda_Desa",
		Vector3.new(31, 0, -11),
		math.rad(90),
		Color3.fromRGB(64, 126, 88),
		"Sepeda Pedesaan"
	)

	-- Pastikan ulang posisi seluruh sepeda parkir tepat di permukaan Terrain setelah dunia termuat penuh!
	task.delay(0.4, function()
		for _, v in ipairs(bikes) do
			if v.Chassis.Parent and not v.Seat.Occupant then
				local p = v.Chassis.Position
				local ignore: { Instance } = if vehiclesFolder then { vehiclesFolder } else {}
				local hit, gy, isWater = raycastGround(p.X, 120, p.Z, ignore)
				if hit and not isWater then
					local targetCF = CFrame.new(p.X, gy + RIDE_HEIGHT, p.Z) * CFrame.Angles(0, v.CurrentYaw, 0)
					v.Model:PivotTo(targetCF)
					updateWheelSpokes(v)
				end
			end
		end
	end)

	local summonRemote = remotes:FindFirstChild("SummonMotor")
	if summonRemote and summonRemote:IsA("RemoteEvent") then
		summonRemote.OnServerEvent:Connect(function(player)
			VehicleService.SummonMotorForPlayer(player)
		end)
	end

	local telemetryTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		local clampedDt = math.min(dt, 0.05)
		telemetryTimer += clampedDt
		local sendTelemetry = telemetryTimer >= 0.12
		if sendTelemetry then
			telemetryTimer = 0
		end

		for _, v in ipairs(bikes) do
			if not v.Chassis.Parent then
				continue
			end

			local seat = v.Seat
			local occ = seat.Occupant
			if not occ then
				if math.abs(v.CurrentSpeed) > 0.1 then
					v.CurrentSpeed = 0
				end
				continue
			end

			local throttle = seat.ThrottleFloat
			local steer = seat.SteerFloat

			local targetSpeed = 0
			if throttle > 0.05 then
				targetSpeed = throttle * MAX_FORWARD_SPEED
			elseif throttle < -0.05 then
				targetSpeed = throttle * MAX_REVERSE_SPEED
			end

			if math.abs(targetSpeed) > math.abs(v.CurrentSpeed) then
				local step = ACCEL_RATE * clampedDt
				if targetSpeed > v.CurrentSpeed then
					v.CurrentSpeed = math.min(targetSpeed, v.CurrentSpeed + step)
				else
					v.CurrentSpeed = math.max(targetSpeed, v.CurrentSpeed - step)
				end
			else
				local step = DECEL_RATE * clampedDt
				if v.CurrentSpeed > targetSpeed then
					v.CurrentSpeed = math.max(targetSpeed, v.CurrentSpeed - step)
				else
					v.CurrentSpeed = math.min(targetSpeed, v.CurrentSpeed + step)
				end
			end

			-- Belok halus responsif (tetap bisa belok pelan saat merayap)
			if math.abs(steer) > 0.05 then
				local dirSign = if v.CurrentSpeed >= -0.5 then 1 else -1
				local speedScale = math.clamp(math.abs(v.CurrentSpeed) / 14, 0.35, 1.0)
				v.CurrentYaw -= steer * TURN_SPEED * speedScale * dirSign * clampedDt
			end

			local yawCF = CFrame.Angles(0, v.CurrentYaw, 0)
			local lookVec = yawCF.LookVector
			local curPos = v.Chassis.Position

			local ignore: { Instance } = {}
			if vehiclesFolder then
				table.insert(ignore, vehiclesFolder)
			end
			if occ.Parent then
				table.insert(ignore, occ.Parent)
			end

			-- Cek hambatan padat di depan sebelum bergerak (anti tembus bangunan/pohon/tebing!)
			local moveDist = v.CurrentSpeed * clampedDt
			local nextX = curPos.X + lookVec.X * moveDist
			local nextZ = curPos.Z + lookVec.Z * moveDist

			if math.abs(moveDist) > 0.005 then
				local checkDir = if moveDist >= 0 then lookVec else -lookVec
				local blocked = raycastObstacleForward(
					Vector3.new(curPos.X, curPos.Y + 0.9, curPos.Z),
					checkDir,
					2.8,
					ignore
				)
				if blocked then
					v.CurrentSpeed = 0
					nextX = curPos.X
					nextZ = curPos.Z
				end
			end

			-- Raycast 3 titik (roda depan, tengah rangka, & roda belakang) agar tidak pernah tenggelam di puncak lengkung jembatan!
			local frontPosX = nextX + lookVec.X * 2.0
			local frontPosZ = nextZ + lookVec.Z * 2.0
			local rearPosX = nextX - lookVec.X * 2.0
			local rearPosZ = nextZ - lookVec.Z * 2.0

			local castY = math.max(curPos.Y + 14, 18)
			local fHit, fY, fWater = raycastGround(frontPosX, castY, frontPosZ, ignore)
			local mHit, mY, mWater = raycastGround(nextX, castY, nextZ, ignore)
			local rHit, rY, rWater = raycastGround(rearPosX, castY, rearPosZ, ignore)

			-- Cegah sepeda nyemplung ke air sungai dalam (harus lewat jembatan!)
			if fWater or mWater or rWater then
				v.CurrentSpeed = 0
				nextX = curPos.X
				nextZ = curPos.Z
			else
				local groundY = curPos.Y - RIDE_HEIGHT
				local targetPitch = 0
				if fHit and rHit then
					groundY = (fY + rY) * 0.5
					if mHit then
						groundY = math.max(groundY, mY)
					end
					targetPitch = math.clamp(math.atan2(fY - rY, 4.0), -0.35, 0.35)
				elseif mHit then
					groundY = mY
				elseif fHit then
					groundY = fY
				elseif rHit then
					groundY = rY
				end
				-- Batas aman bawah agar tidak pernah jatuh/tenggelam!
				groundY = math.max(groundY, -0.5)

				local targetRoll = math.clamp(-steer * (math.abs(v.CurrentSpeed) / MAX_FORWARD_SPEED) * 0.16, -0.16, 0.16)
				v.CurrentPitch += (targetPitch - v.CurrentPitch) * math.min(1, clampedDt * 14)
				v.CurrentRoll += (targetRoll - v.CurrentRoll) * math.min(1, clampedDt * 10)

				local targetY = groundY + RIDE_HEIGHT
				-- Saat menanjak jembatan, naikkan posisi sepeda jauh lebih cepat agar ban 0% menembus papan dek!
				local yLerpRate = if targetY > curPos.Y then 34 else 20
				local smoothY = curPos.Y + (targetY - curPos.Y) * math.min(1, clampedDt * yLerpRate)

				local nextCF = CFrame.new(nextX, smoothY, nextZ)
					* CFrame.Angles(0, v.CurrentYaw, 0)
					* CFrame.Angles(v.CurrentPitch, 0, v.CurrentRoll)

				v.Model:PivotTo(nextCF)
				v.WheelSpinAngle += (v.CurrentSpeed * clampedDt) / 1.25
				updateWheelSpokes(v)
			end

			if sendTelemetry and v.DriverPlayer and speedRemote then
				speedRemote:FireClient(v.DriverPlayer, {
					Riding = true,
					SpeedKmh = math.floor(math.abs(v.CurrentSpeed) * 0.5 + 0.5),
				})
			end
		end
	end)
end

return VehicleService
