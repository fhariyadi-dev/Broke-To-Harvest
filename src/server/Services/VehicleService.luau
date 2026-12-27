--!strict
-- ServerScriptService/Services/VehicleService.luau
-- SEPEDA DESA: membuat sepeda, tempat duduk, dan lampunya, serta memanggil sepeda ke dekat pemain.
-- Saat dikendarai, geraknya dihitung di layar pemain (BikeDrive + BikeMotion) supaya mulus. Di sini letaknya hanya
-- diterima beberapa kali per detik, diperiksa, lalu dipakai sebagai letak resmi sepeda.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local BikeMotion = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("BikeMotion"))

local VehicleService = {}

type BikeEntry = {
	Model: Model,
	Chassis: Part,
	Seat: VehicleSeat,
	Prompt: ProximityPrompt,
	Headlight: SpotLight,
	CurrentYaw: number,
	OwnerUserId: number?,
	DriverPlayer: Player?,
	LastDriver: Player?, -- pengendara yang baru turun; letak terakhirnya masih diterima sebentar
	LeftAt: number,
	MovedAt: number, -- kapan letak terakhir diterima
}

local bikes: { BikeEntry } = {}
local playerBikes: { [number]: BikeEntry } = {}
local vehiclesFolder: Folder? = nil
local speedRemote: RemoteEvent? = nil

local RIDE_HEIGHT = BikeMotion.RideHeight
local MOVE_SLACK = 14 -- kelonggaran jarak (stud) untuk jaringan yang tersendat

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
	weldParts(chassis, p)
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

local function buildWheel(
	chassis: Part,
	model: Model,
	zOffset: number,
	prefix: string
)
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

	-- 2 palang jari-jari perak
	for _, angDeg in ipairs({ 0, 90 }) do
		local rel = CFrame.Angles(math.rad(angDeg), 0, 0)
		makePart(chassis, model, {
			Name = prefix .. "Spoke_" .. tostring(angDeg),
			Size = Vector3.new(0.10, 2.02, 0.10),
			Offset = wheelCenter * rel,
			Color = rimSilver,
			Material = Enum.Material.Metal,
		})
	end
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
	buildWheel(chassis, model, -2.05, "FrontWheel_")
	buildWheel(chassis, model, 2.05, "RearWheel_")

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
	seat.MaxSpeed = BikeMotion.MaxForward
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
		CurrentYaw = yawRad,
		OwnerUserId = nil,
		DriverPlayer = nil,
		LastDriver = nil,
		LeftAt = 0,
		MovedAt = 0,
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
			entry.MovedAt = os.clock()
			if drv and speedRemote then
				speedRemote:FireClient(drv, { Riding = true, SpeedKmh = 0 })
			end
		else
			local prevDriver = entry.DriverPlayer
			if prevDriver and speedRemote then
				speedRemote:FireClient(prevDriver, { Riding = false, SpeedKmh = 0 })
			end
			-- Pemain diletakkan di samping sepeda oleh BikeDrive (letak sepeda paling baru ada di layar pemain)
			entry.LastDriver = prevDriver
			entry.LeftAt = os.clock()
			entry.DriverPlayer = nil
		end
	end)

	CollectionService:AddTag(model, "SepedaDesa")
	table.insert(bikes, entry)
	return entry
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
		if existing.Seat.Occupant then
			return -- sedang dikendarai
		end
		existing.CurrentYaw = yaw
		existing.LastDriver = nil
		existing.Model:PivotTo(uprightCF)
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

	-- Letak sepeda dari pengendaranya. Hanya pengendara sepeda itu sendiri yang diterima, dan jaraknya harus masuk akal.
	local moveRemote = remotes:FindFirstChild("SepedaGerak")
	if moveRemote and moveRemote:IsA("RemoteEvent") then
		moveRemote.OnServerEvent:Connect(function(player, cf)
			if typeof(cf) ~= "CFrame" then
				return
			end
			for _, bike in ipairs(bikes) do
				local driving = bike.DriverPlayer == player
				local justLeft = bike.LastDriver == player and os.clock() - bike.LeftAt < 1.5
				if (driving or justLeft) and bike.Chassis.Parent then
					VehicleService.AcceptMove(bike, cf, os.clock())
					return
				end
			end
		end)
	end
end

function VehicleService.AcceptMove(bike: BikeEntry, cf: CFrame, now: number): boolean
	local p = cf.Position
	-- NaN selalu gagal dibandingkan dengan dirinya sendiri
	if p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or cf.UpVector.Y ~= cf.UpVector.Y then
		return false
	end
	local elapsed = math.min(now - bike.MovedAt, 5)
	local reach = BikeMotion.MaxForward * 1.15 * elapsed + MOVE_SLACK
	if (p - bike.Chassis.Position).Magnitude > reach or cf.UpVector.Y < 0.7 then
		return false
	end
	bike.MovedAt = now
	bike.Chassis.CFrame = cf
	local look = cf.LookVector
	bike.CurrentYaw = math.atan2(-look.X, -look.Z)
	return true
end

return VehicleService
