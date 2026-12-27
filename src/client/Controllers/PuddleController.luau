--!strict
-- StarterPlayerScripts/Controllers/PuddleController.luau
-- TANAH BASAH & GENANGAN: saat hujan, tanah menggelap, genangan melebar perlahan di tempat datar yang tidak beratap,
-- dan tetes hujan membuat riak di permukaannya. Setelah reda, genangan menyusut lalu kering dalam beberapa menit.
-- Letak genangan dihitung dari koordinat, jadi selalu muncul di tempat yang sama. Semuanya hanya di layar pemain.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ModelController = require(script.Parent:WaitForChild("ModelController")) :: any
local SkyController = require(script.Parent:WaitForChild("SkyController"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController")) :: any

local PuddleController = {}

local CELL = 9
local REACH, REACH_LOW = 88, 46
local FILL_SECONDS, DRY_SECONDS = 32, 75
local CHECKS_PER_FRAME = 3
local RIPPLES = 40
local RIPPLE_LIFE = 0.75
local WATER_LEVEL = -1.72 -- permukaan air sungai

-- Seberapa sering tanah ini tergenang
local CHANCE: { [Enum.Material]: number } = {
	[Enum.Material.Ground] = 0.5,
	[Enum.Material.Mud] = 0.62,
	[Enum.Material.Cobblestone] = 0.3,
	[Enum.Material.Grass] = 0.14,
	[Enum.Material.LeafyGrass] = 0.1,
	[Enum.Material.Pebble] = 0.3,
}
-- Badan jalan hutan berupa pelat tanah di atas Terrain
local ROAD_PARTS: { [string]: number } = { WindingRoadSlab = 0.42, DirtFootpathTrack = 0.42 }
local DARKEN = { Enum.Material.Ground, Enum.Material.Mud, Enum.Material.Cobblestone, Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Sand }

type Spot = { At: Vector3, Radius: number, Start: number, Kind: number, Yaw: number }
type Puddle = { Water: BasePart, Rim: BasePart, WaterSize: Vector3, RimSize: Vector3, WaterAt: Vector3, RimAt: Vector3, Spot: Spot, Shown: number }
type Ripple = { Part: BasePart, Size: Vector3, Age: number, Life: number, Radius: number, At: Vector3 }

local folder: Folder
local spots: { [number]: Spot | false } = {}
local puddles: { [number]: Puddle } = {}
local ripples: { Ripple } = {}
local wetness = 0
local paintedAt = -1
local dryColors: { [Enum.Material]: Color3 } = {}
local ready = false
local started = false

-- Angka acak tetap dari koordinat petak (0..1)
function PuddleController.Hash(cx: number, cz: number, salt: number): number
	local v = math.sin(cx * 127.1 + cz * 311.7 + salt * 74.7) * 43758.5453
	return v - math.floor(v)
end
local hash = PuddleController.Hash

-- Basah naik selama hujan dan turun perlahan sesudahnya
function PuddleController.NextWetness(now: number, raining: boolean, dt: number): number
	return math.clamp(now + (if raining then dt / FILL_SECONDS else -dt / DRY_SECONDS), 0, 1)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function castDown(x: number, z: number, top: number): RaycastResult?
	for _ = 1, 8 do
		local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -160, 0), rayParams)
		if not hit then
			return nil
		end
		local part = hit.Instance
		if part:IsA("BasePart") and not part:IsA("Terrain") and part.Transparency > 0.95 and not string.find(part.Name, "Atap") then
			rayParams:AddToFilter(part) -- balok tabrakan tak terlihat
		else
			return hit
		end
	end
	return nil
end

local function soilChance(hit: RaycastResult): number?
	if hit.Instance:IsA("Terrain") then
		return CHANCE[hit.Material]
	end
	return ROAD_PARTS[hit.Instance.Name]
end

-- Genangan hanya di tanah terbuka yang datar. false = petak ini tidak pernah tergenang.
local function survey(cx: number, cz: number, top: number): Spot | false
	local x = (cx + 0.2 + 0.6 * hash(cx, cz, 1)) * CELL
	local z = (cz + 0.2 + 0.6 * hash(cx, cz, 2)) * CELL
	local hit = castDown(x, z, top)
	if not hit or hit.Normal.Y < 0.985 or hash(cx, cz, 3) > (soilChance(hit) or 0) then
		return false
	end
	local radius = 1.1 + 2.3 * hash(cx, cz, 4) ^ 1.6
	local y = hit.Position.Y
	for k = 0, 5 do
		local a = k * math.pi / 3
		local rim = castDown(x + math.cos(a) * radius * 1.1, z + math.sin(a) * radius * 1.1, top)
		if not rim or not soilChance(rim) or math.abs(rim.Position.Y - hit.Position.Y) > 0.16 then
			return false
		end
		y = math.max(y, rim.Position.Y)
	end
	return { At = Vector3.new(x, y, z), Radius = radius, Start = 0.12 + 0.5 * hash(cx, cz, 5), Kind = 1 + math.floor(hash(cx, cz, 6) * 2.999), Yaw = hash(cx, cz, 7) * math.pi * 2 }
end

local function makePuddle(spot: Spot): Puddle?
	local pieces = ModelController.RequestPieces("Genangan" .. spot.Kind)
	if not pieces or #pieces < 2 then
		return nil
	end
	local water, rim = pieces[1], pieces[2]
	if water.Part.Material ~= Enum.Material.SmoothPlastic then
		water, rim = rim, water
	end
	local waterPart, rimPart = water.Part:Clone(), rim.Part:Clone()
	waterPart.Reflectance = 0.34
	for _, part in ipairs({ waterPart, rimPart }) do
		part.Name = "Genangan"
		part.CastShadow = false
		part.Transparency = 1
	end
	return { Water = waterPart, Rim = rimPart, WaterSize = waterPart.Size, RimSize = rimPart.Size, WaterAt = water.Center, RimAt = rim.Center, Spot = spot, Shown = -1 }
end

-- Lebar genangan sekarang (0 = belum ada)
local function growth(spot: Spot): number
	local g = math.clamp((wetness - spot.Start) / (1 - spot.Start), 0, 1)
	return g * (2 - g)
end

local function drawPuddle(p: Puddle)
	local g = growth(p.Spot)
	if math.abs(g - p.Shown) < 0.012 and not (g == 0 and p.Shown ~= 0) then
		return
	end
	p.Shown = g
	if g <= 0 then
		p.Water.Parent, p.Rim.Parent = nil, nil
		return
	end
	local wide = p.Spot.Radius * (0.4 + 0.6 * g)
	local root = CFrame.new(p.Spot.At) * CFrame.Angles(0, p.Spot.Yaw, 0)
	-- Hanya melebar ke samping; tebalnya tetap
	p.Water.Size = Vector3.new(p.WaterSize.X * wide, p.WaterSize.Y, p.WaterSize.Z * wide)
	p.Rim.Size = Vector3.new(p.RimSize.X * wide, p.RimSize.Y, p.RimSize.Z * wide)
	p.Water.CFrame = root * CFrame.new(p.WaterAt.X * wide, p.WaterAt.Y, p.WaterAt.Z * wide)
	p.Rim.CFrame = root * CFrame.new(p.RimAt.X * wide, p.RimAt.Y, p.RimAt.Z * wide)
	local fade = math.clamp(g * 4, 0, 1)
	p.Water.Transparency = 1 - 0.62 * fade
	p.Rim.Transparency = 1 - 0.42 * fade
	p.Water.Parent, p.Rim.Parent = folder, folder
end

-- Tanah basah lebih gelap. Diubah sedikit demi sedikit supaya pergantiannya tidak terlihat.
local roadParts: { { Part: BasePart, Color: Color3 } }? = nil
local function paintGround()
	if math.abs(wetness - paintedAt) < 0.05 and not (wetness == 0 and paintedAt ~= 0) then
		return
	end
	paintedAt = wetness
	local k = 1 - 0.27 * wetness
	for _, material in ipairs(DARKEN) do
		local base = dryColors[material]
		if not base then
			base = Workspace.Terrain:GetMaterialColor(material)
			dryColors[material] = base
		end
		Workspace.Terrain:SetMaterialColor(material, Color3.new(base.R * k, base.G * k, base.B * (k + 0.02 * wetness)))
	end
	if not roadParts then
		local list = {}
		local map = Workspace:FindFirstChild("DesaHarmoniMap")
		for _, d in ipairs(if map then map:GetDescendants() else {}) do
			if d:IsA("BasePart") and ROAD_PARTS[d.Name] then
				table.insert(list, { Part = d, Color = d.Color })
			end
		end
		if #list == 0 then
			return -- peta belum lengkap
		end
		roadParts = list
	end
	for _, road in ipairs(roadParts or {}) do
		road.Part.Color = Color3.new(road.Color.R * k, road.Color.G * k, road.Color.B * k)
	end
end

local cursor = 0
local function scan(eye: Vector3, reach: number)
	local span = math.ceil(reach / CELL)
	local side = span * 2 + 1
	local baseX, baseZ = math.floor(eye.X / CELL), math.floor(eye.Z / CELL)
	local checks = 0
	for _ = 1, 60 do
		cursor = (cursor + 1) % (side * side)
		local cx, cz = baseX + cursor % side - span, baseZ + cursor // side - span
		local key = cx * 8192 + cz
		local spot: any = spots[key]
		if spot == nil then
			checks += 1
			spot = survey(cx, cz, eye.Y + 70)
			spots[key] = spot
		end
		if spot and not puddles[key] and (spot.At - eye).Magnitude < reach and growth(spot) > 0 then
			local made = makePuddle(spot)
			if made then
				puddles[key] = made
			end
		end
		if checks >= CHECKS_PER_FRAME then
			break
		end
	end
end

local ripplePieces: any = nil
local function stepRipples(dt: number, raining: boolean, eye: Vector3, near: { Puddle })
	for _, r in ipairs(ripples) do
		r.Age += dt
		if r.Age >= r.Life then
			if not raining then
				r.Part.Parent = nil
				continue
			end
			-- Jatuh lagi di genangan lain; sebagian di permukaan sungai bila sedang di tepi sungai
			local target: Vector3? = nil
			if #near > 0 and math.random() < 0.85 then
				local p = near[math.random(1, #near)]
				local a, d = math.random() * math.pi * 2, math.sqrt(math.random()) * p.Spot.Radius * (0.4 + 0.6 * p.Shown) * 0.6
				target = p.Spot.At + Vector3.new(math.cos(a) * d, 0.062, math.sin(a) * d)
				r.Radius = math.min(0.75, p.Spot.Radius * 0.35)
			else
				local a, d = math.random() * math.pi * 2, 6 + math.random() * 34
				local x, z = eye.X + math.cos(a) * d, eye.Z + math.sin(a) * d
				local hit = Workspace:Raycast(Vector3.new(x, eye.Y + 40, z), Vector3.new(0, -120, 0), rayParams)
				if hit and hit.Material == Enum.Material.Water then
					target = Vector3.new(x, math.max(hit.Position.Y, WATER_LEVEL) + 0.05, z)
					r.Radius = 0.9
				end
			end
			r.Age = 0
			r.Life = RIPPLE_LIFE * (0.8 + math.random() * 0.5)
			if not target then
				r.Part.Parent = nil
				continue
			end
			r.At = target
			r.Part.Parent = folder
		end
		if r.Part.Parent then
			local t = r.Age / r.Life
			local wide = r.Radius * (0.15 + 0.85 * math.sqrt(t))
			r.Part.Size = Vector3.new(r.Size.X * wide, r.Size.Y, r.Size.Z * wide)
			r.Part.CFrame = CFrame.new(r.At)
			r.Part.Transparency = 0.55 + 0.45 * t
		end
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	dt = math.min(dt, 0.1)
	local raining = Workspace:GetAttribute("CuacaDesa") == "Hujan"
	if not raining and wetness <= 0 and paintedAt == 0 then
		return
	end
	wetness = PuddleController.NextWetness(wetness, raining, dt)
	SkyController.SetWetness(wetness)
	paintGround()
	local low = WeatherVFXController.IsLowGraphics()
	local reach = if low then REACH_LOW else REACH
	local eye = camera.CFrame.Position
	if ready then
		scan(eye, reach)
	end
	local near: { Puddle } = {}
	for key, puddle in pairs(puddles) do
		local distance = (puddle.Spot.At - eye).Magnitude
		if distance > reach + 14 or wetness <= 0 then
			puddle.Water:Destroy()
			puddle.Rim:Destroy()
			puddles[key] = nil
		else
			drawPuddle(puddle)
			if distance < 42 and puddle.Shown > 0.2 then
				table.insert(near, puddle)
			end
		end
	end
	stepRipples(dt, raining and not low, eye, near)
end

function PuddleController.Init()
	if started then
		return
	end
	started = true
	folder = Instance.new("Folder")
	folder.Name = "GenanganLokal"
	folder.Parent = Workspace
	-- Mesh disiapkan sesudah peta di sekitar pemain selesai dimuat
	task.spawn(function()
		local waited = os.clock()
		while Players.LocalPlayer:GetAttribute("ModelReady") ~= true and os.clock() - waited < 40 do
			task.wait(0.5)
		end
		for kind = 1, 3 do
			if not ModelController.RequestPieces("Genangan" .. kind) then
				return -- mesh tidak tersedia: tanah tetap menggelap, tanpa genangan
			end
		end
		ripplePieces = ModelController.RequestPieces("Riak")
		if ripplePieces then
			for i = 1, RIPPLES do
				local part = ripplePieces[1].Part:Clone()
				part.Name = "RiakHujan"
				part.CastShadow = false
				table.insert(ripples, { Part = part, Size = part.Size, Age = i / RIPPLES * RIPPLE_LIFE, Life = RIPPLE_LIFE, Radius = 0.5, At = Vector3.zero })
			end
		end
		ready = true
	end)
	-- Karakter dan kendaraan tidak dihitung sebagai atap
	local function refreshFilter()
		local ignore: { Instance } = { folder }
		local character = Players.LocalPlayer.Character
		if character then
			table.insert(ignore, character)
		end
		local vehicles = Workspace:FindFirstChild("Vehicles")
		if vehicles then
			table.insert(ignore, vehicles)
		end
		rayParams.FilterDescendantsInstances = ignore
	end
	refreshFilter()
	Players.LocalPlayer.CharacterAdded:Connect(function()
		task.defer(refreshFilter)
	end)
	RunService.Heartbeat:Connect(step)
end

return PuddleController
