--!strict
-- StarterPlayerScripts/Controllers/PlazaController.luau
-- MERPATI ALUN-ALUN: berjalan dan mematuk di sekitar air mancur, terbang berputar bila didekati pemain, lalu kembali.
-- Seluruhnya di layar pemain (tidak membebani server); berhenti bergerak saat pemain jauh dari alun-alun.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))

local ModelController = require(script.Parent:WaitForChild("ModelController"))

local PlazaController = {}

local CENTER = Vector3.new(VillageLayout.Plaza.X, 0.38, VillageLayout.Plaza.Z)
local COUNT = 16
local ACTIVE_DISTANCE = 190
local SCARE_DISTANCE = 8.5
local HOME_INNER, HOME_OUTER = 12, 24

type Dove = {
	Ground: { BasePart }, Fly: { BasePart }, Wings: { { Part: BasePart, Side: number } },
	GroundCenter: { Vector3 }, FlyCenter: { Vector3 }, WingCenter: { Vector3 },
	Pos: Vector3, Yaw: number, State: string, Timer: number, Goal: Vector3, Peck: number,
	From: Vector3, Travel: number, Length: number, Turn: number, Seed: number,
}

local doves: { Dove } = {}
local folder: Folder? = nil
local rng = Random.new(71)
local started = false

-- Titik di lantai alun-alun yang bebas dari bak bunga, bangku, dan kolam
local function homeSpot(): Vector3
	for _ = 1, 12 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(HOME_INNER, HOME_OUTER)
		local diagonal = math.abs((a % (math.pi / 2)) - math.pi / 4)
		if r < 13.5 or r > 19.5 or diagonal > 0.32 then
			return CENTER + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		end
	end
	return CENTER + Vector3.new(HOME_INNER + 0.5, 0, 0)
end

local function clonePieces(name: string, parent: Instance): ({ BasePart }, { Vector3 })
	local parts: { BasePart } = {}
	local centers: { Vector3 } = {}
	local source: { any } = ModelController.RequestPieces(name) or {}
	for _, piece in ipairs(source) do
		local part: BasePart = piece.Part:Clone()
		part.CastShadow = false
		part.Parent = parent
		table.insert(parts, part)
		table.insert(centers, piece.Center)
	end
	return parts, centers
end

local function build(): boolean
	for _, name in ipairs({ "MerpatiDarat", "MerpatiTerbang", "MerpatiSayap" }) do
		if not ModelController.RequestPieces(name) then
			return false -- mesh tidak tersedia: alun-alun tetap berjalan tanpa merpati
		end
	end
	local root = Instance.new("Folder")
	root.Name = "MerpatiAlunAlun"
	folder = root
	for i = 1, COUNT do
		local ground, groundCenter = clonePieces("MerpatiDarat", root)
		local fly, flyCenter = clonePieces("MerpatiTerbang", root)
		local wings: { { Part: BasePart, Side: number } } = {}
		local wingCenter: { Vector3 } = {}
		for _, side in ipairs({ -1, 1 }) do
			local parts, centers = clonePieces("MerpatiSayap", root)
			for k, part in ipairs(parts) do
				table.insert(wings, { Part = part, Side = side })
				table.insert(wingCenter, centers[k])
			end
		end
		-- Warna bulu sedikit berbeda tiap ekor; satu dua ekor berwarna pucat
		local tone = if i % 5 == 0 then Color3.fromRGB(255, 250, 240) else Color3.fromHSV(0.6, 0.03, 0.78 + (i % 4) * 0.05)
		for _, list in ipairs({ ground, fly }) do
			for _, part in ipairs(list) do
				part.Color = tone
			end
		end
		for _, wing in ipairs(wings) do
			wing.Part.Color = tone
		end
		local pos = homeSpot()
		table.insert(doves, {
			Ground = ground, Fly = fly, Wings = wings, GroundCenter = groundCenter, FlyCenter = flyCenter, WingCenter = wingCenter,
			Pos = pos, Yaw = rng:NextNumber(0, 6.28), State = "Diam", Timer = rng:NextNumber(0.3, 2.5), Goal = pos, Peck = 0,
			From = pos, Travel = 0, Length = 1, Turn = 1, Seed = i * 1.7,
		})
	end
	root.Parent = Workspace
	return true
end

local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
local HIDDEN = CFrame.new(0, -900, 0)
local function put(part: BasePart, frame: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, frame)
end

local function takeOff(dove: Dove, away: Vector3)
	dove.State = "Terbang"
	dove.From = dove.Pos
	dove.Travel = 0
	dove.Turn = if rng:NextNumber() < 0.5 then -1 else 1
	-- Mendarat di sisi yang jauh dari pemain
	local best, bestDistance = homeSpot(), -1
	for _ = 1, 6 do
		local spot = homeSpot()
		local distance = (spot - away).Magnitude
		if distance > bestDistance then
			best, bestDistance = spot, distance
		end
	end
	dove.Goal = best
	dove.Length = rng:NextNumber(4.8, 7)
end

-- Lintasan terbang: naik, melingkari air mancur, lalu turun ke titik pulang
local function flightPoint(dove: Dove, u: number): Vector3
	local a0 = math.atan2(dove.From.Z - CENTER.Z, dove.From.X - CENTER.X)
	local a1 = math.atan2(dove.Goal.Z - CENTER.Z, dove.Goal.X - CENTER.X)
	local sweep = (a1 - a0) % (math.pi * 2)
	if dove.Turn < 0 then
		sweep -= math.pi * 2
	end
	if math.abs(sweep) < 2 then
		sweep += dove.Turn * math.pi * 2
	end
	local e = u * u * (3 - 2 * u)
	local r0 = Vector3.new(dove.From.X - CENTER.X, 0, dove.From.Z - CENTER.Z).Magnitude
	local r1 = Vector3.new(dove.Goal.X - CENTER.X, 0, dove.Goal.Z - CENTER.Z).Magnitude
	local r = r0 + (r1 - r0) * e + math.sin(math.pi * u) * 7
	local a = a0 + sweep * e
	local height = math.sin(math.pi * math.clamp(u, 0, 1)) ^ 0.7 * (13 + dove.Seed % 4)
	return Vector3.new(CENTER.X + math.cos(a) * r, CENTER.Y + height, CENTER.Z + math.sin(a) * r)
end

local function update(dt: number)
	local camera = Workspace.CurrentCamera
	local root = folder
	if not camera or not root then
		return
	end
	local near = (camera.CFrame.Position - CENTER).Magnitude < ACTIVE_DISTANCE
	root.Parent = if near then Workspace else nil
	if not near then
		return
	end
	local character = Players.LocalPlayer.Character
	local body = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local walker = if body and body:IsA("BasePart") then body.Position else Vector3.new(0, -500, 0)
	local now = os.clock()

	for _, dove in ipairs(doves) do
		if dove.State == "Terbang" then
			dove.Travel += dt / dove.Length
			local u = math.min(dove.Travel, 1)
			local here, ahead = flightPoint(dove, u), flightPoint(dove, math.min(u + 0.012, 1.012))
			dove.Pos = here
			local dir = ahead - here
			if dir.Magnitude > 1e-3 then
				local flat = Vector3.new(dir.X, 0, dir.Z)
				if flat.Magnitude > 1e-3 then
					dove.Yaw = math.atan2(-flat.X, -flat.Z)
				end
			end
			local pitch = math.clamp(math.atan2(dir.Y, math.max(0.001, Vector3.new(dir.X, 0, dir.Z).Magnitude)), -0.5, 0.8)
			local frame = CFrame.new(here + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, dove.Yaw, 0) * CFrame.Angles(pitch * 0.8, 0, -dove.Turn * 0.35 * math.sin(math.pi * u))
			-- Kepakan cepat saat naik & mendarat, meluncur sebentar di tengah
			local glide = math.clamp(math.sin(math.pi * u) * 1.7 - 0.9, 0, 1) * 0.6
			local flap = math.sin(now * 30 + dove.Seed) * (1 - glide) * 0.95 + 0.15
			for k, part in ipairs(dove.Fly) do
				put(part, frame * CFrame.new(dove.FlyCenter[k]))
			end
			for k, wing in ipairs(dove.Wings) do
				local c = dove.WingCenter[k]
				-- Sayap kanan = sayap kiri yang diputar setengah lingkaran pada sumbu depan-belakang
				local hinge = CFrame.new(wing.Side * 0.14, 0.08, -0.05)
				local turn = if wing.Side < 0 then CFrame.Angles(0, 0, -flap) else CFrame.Angles(0, 0, math.pi + flap)
				put(wing.Part, frame * hinge * turn * CFrame.new(c))
			end
			for _, part in ipairs(dove.Ground) do
				put(part, HIDDEN)
			end
			if dove.Travel >= 1 then
				dove.State = "Diam"
				dove.Pos = dove.Goal
				dove.Timer = rng:NextNumber(0.6, 2)
			end
		else
			local gap = Vector3.new(walker.X - dove.Pos.X, 0, walker.Z - dove.Pos.Z).Magnitude
			if gap < SCARE_DISTANCE and math.abs(walker.Y - dove.Pos.Y) < 9 then
				takeOff(dove, walker)
			end
			dove.Timer -= dt
			local bob, tilt = 0, 0
			if dove.State == "Jalan" then
				local to = dove.Goal - dove.Pos
				if to.Magnitude < 0.15 or dove.Timer <= 0 then
					dove.State = "Diam"
					dove.Timer = rng:NextNumber(0.5, 2.2)
				else
					local want = math.atan2(-to.X, -to.Z)
					local diff = (want - dove.Yaw + math.pi) % (math.pi * 2) - math.pi
					dove.Yaw += diff * math.min(1, dt * 7)
					dove.Pos += to.Unit * math.min(to.Magnitude, dt * 1.5)
					bob = math.abs(math.sin(now * 9 + dove.Seed)) * 0.035
					tilt = math.sin(now * 18 + dove.Seed) * 0.05
				end
			elseif dove.State == "Patuk" then
				-- Beberapa kali mematuk: badan menunduk cepat, lalu tegak lagi
				dove.Peck += dt * 7.5
				tilt = -math.max(0, math.sin(dove.Peck)) * 0.85
				if dove.Timer <= 0 then
					dove.State = "Diam"
					dove.Timer = rng:NextNumber(0.4, 1.4)
				end
			elseif dove.State == "Diam" and dove.Timer <= 0 then
				if rng:NextNumber() < 0.55 then
					dove.State = "Patuk"
					dove.Peck = 0
					dove.Timer = rng:NextNumber(0.9, 2.6)
				else
					dove.State = "Jalan"
					dove.Timer = 4
					local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(1, 3)
					local spot = dove.Pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
					local flat = Vector3.new(spot.X - CENTER.X, 0, spot.Z - CENTER.Z)
					local radius = flat.Magnitude
					local diagonal = math.abs((math.atan2(flat.Z, flat.X) % (math.pi / 2)) - math.pi / 4)
					if radius > HOME_INNER and radius < HOME_OUTER and (radius < 13.5 or radius > 19.5 or diagonal > 0.3) then
						dove.Goal = spot
					else
						dove.Goal = dove.Pos
					end
				end
			end
			if dove.State ~= "Terbang" then
				-- Berporos di kaki, supaya kaki tetap menapak saat menunduk
				local frame = CFrame.new(dove.Pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, dove.Yaw, 0) * CFrame.new(0, 0.3, 0) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, -0.3, 0)
				for k, part in ipairs(dove.Ground) do
					put(part, frame * CFrame.new(dove.GroundCenter[k]))
				end
				for _, part in ipairs(dove.Fly) do
					put(part, HIDDEN)
				end
				for _, wing in ipairs(dove.Wings) do
					put(wing.Part, HIDDEN)
				end
			end
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

function PlazaController.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local waited = os.clock()
		while Players.LocalPlayer:GetAttribute("ModelReady") ~= true and os.clock() - waited < 25 do
			task.wait(0.4)
		end
		if build() then
			RunService.PreRender:Connect(update)
		end
	end)
end

return PlazaController
