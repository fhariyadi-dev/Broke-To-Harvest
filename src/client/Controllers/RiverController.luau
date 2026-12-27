--!strict
-- StarterPlayerScripts/Controllers/RiverController.luau
-- SUNGAI HIDUP: roda kincir diputar arus, alur buih & daun hanyut mengikuti kelokan sungai, dan air jatuh dari talang.
-- Seluruhnya di layar pemain, hanya di sekitar kamera, dan berhenti bila sungainya jauh.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))
local ModelController = require(script.Parent:WaitForChild("ModelController"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local RiverController = {}

local WATER_Y = -1.74
local WINDOW = 85 -- panjang ruas sungai yang diisi di kiri-kanan kamera
local ACTIVE_DISTANCE = 130
local WHEEL_DISTANCE = 420
local WHEEL_SPEED = 0.42 -- radian per detik

type Drifter = { Parts: { BasePart }, Centers: { Vector3 }, Lane: number, Speed: number, Offset: number, Spin: number, Leaf: boolean }
type River = {
	Along: (Vector3) -> number, -- letak kamera di sepanjang sungai
	At: (number, number) -> (Vector3, number), -- (letak, lajur -1..1) -> titik & arah hadap
	Drifters: { Drifter }, Shown: boolean,
}

local folder: Folder? = nil
local rng = Random.new(144)
local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}

local function put(part: BasePart, frame: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, frame)
end

local rivers: { River } = {
	{
		Along = function(eye) return eye.Z end,
		At = function(z, lane)
			local slope = VillageLayout.WestRiverX(z + 1) - VillageLayout.WestRiverX(z - 1)
			return Vector3.new(VillageLayout.WestRiverX(z) + lane * (VillageLayout.WestRiverHalf(z) - 2), WATER_Y, z), math.atan2(slope, 2)
		end,
		Drifters = {}, Shown = false,
	},
	{
		Along = function(eye) return eye.X end,
		At = function(x, lane)
			local slope = VillageLayout.SouthRiverZ(x + 1) - VillageLayout.SouthRiverZ(x - 1)
			return Vector3.new(x, WATER_Y, VillageLayout.SouthRiverZ(x) + lane * (VillageLayout.SouthRiverHalf(x) - 2)), math.atan2(2, slope)
		end,
		Drifters = {}, Shown = false,
	},
}

local function clone(name: string, parent: Instance): ({ BasePart }, { Vector3 })
	local parts: { BasePart }, centers: { Vector3 } = {}, {}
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

local function buildDrifters(root: Instance)
	for _, river in ipairs(rivers) do
		for i = 1, 34 do
			local leaf = i % 4 == 0
			local parts, centers = clone(if leaf then "DaunApung" else "Buih", root)
			for _, part in ipairs(parts) do
				if not leaf then
					part.Transparency = rng:NextNumber(0.62, 0.82)
				end
			end
			local lane = rng:NextNumber(-0.92, 0.92)
			table.insert(river.Drifters, {
				Parts = parts, Centers = centers, Lane = lane,
				Speed = 1.3 + 3.1 * (1 - lane * lane) * rng:NextNumber(0.8, 1.15), -- arus paling deras di tengah
				Offset = rng:NextNumber(0, WINDOW * 2), Spin = rng:NextNumber(-0.25, 0.25), Leaf = leaf,
			})
		end
	end
end

local HIDDEN = CFrame.new(0, -900, 0)
local function stepRiver(river: River, eye: Vector3, now: number, low: boolean)
	local center = river.Along(eye)
	local near = river.At(center, 0)
	local active = (Vector3.new(near.X - eye.X, 0, near.Z - eye.Z)).Magnitude < ACTIVE_DISTANCE and eye.Y < 160
	if not active and not river.Shown then
		return
	end
	river.Shown = active
	for i, d in ipairs(river.Drifters) do
		if not active or (low and i % 2 == 0) then
			for _, part in ipairs(d.Parts) do
				put(part, HIDDEN)
			end
			continue
		end
		local start = center - WINDOW
		local s = start + (d.Offset + d.Speed * now - start) % (WINDOW * 2)
		local sway = math.sin(now * 0.4 + d.Offset) * 0.05
		local at, yaw = river.At(s, math.clamp(d.Lane + sway, -0.96, 0.96))
		local frame = CFrame.new(at) * CFrame.Angles(0, if d.Leaf then d.Offset + now * d.Spin else yaw, 0)
		if d.Leaf then
			frame *= CFrame.new(0, 0.03 + math.sin(now * 1.7 + d.Offset) * 0.02, 0)
		end
		for k, part in ipairs(d.Parts) do
			put(part, frame * CFrame.new(d.Centers[k]))
		end
	end
end

-- ===== Roda kincir =====
type Wheel = { Hub: BasePart, Parts: { BasePart }, Centers: { Vector3 }, Effects: { ParticleEmitter } }
local wheels: { [Instance]: Wheel } = {}

local function waterEmitter(hub: BasePart, at: Vector3, direction: Vector3, size: number, rate: number, speed: number, life: number, spread: number, gravity: number): ParticleEmitter
	local point = Instance.new("Attachment")
	point.CFrame = CFrame.lookAt(at, at + direction, if math.abs(direction.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis)
	point.Parent = hub
	local e = Instance.new("ParticleEmitter")
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = ColorSequence.new(Color3.fromRGB(206, 220, 220))
	e.LightEmission = 0.05
	e.Size = NumberSequence.new(size, size * 1.5)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.8, life)
	e.Rate = rate
	e.Speed = NumberRange.new(speed * 0.8, speed)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, -gravity, 0)
	e.Parent = point
	return e
end

local function addWheel(hub: Instance)
	if not hub:IsA("BasePart") or wheels[hub] or not folder then
		return
	end
	local parts, centers = clone("KincirRoda", folder)
	wheels[hub] = {
		Hub = hub, Parts = parts, Centers = centers,
		Effects = {
			waterEmitter(hub, Vector3.new(0, -3.2, 2.6), Vector3.new(0, 0.5, 1), 0.3, 34, 3.4, 0.7, 28, 12), -- riak di belakang dayung
			waterEmitter(hub, Vector3.new(0, 3.4, 3.4), Vector3.new(0, -1, 0.2), 0.14, 26, 1.5, 0.75, 16, 22), -- tetesan dari dayung yang naik
			waterEmitter(hub, Vector3.new(3.35, 2.3, 13.9), Vector3.new(0, -1, 0.5), 0.24, 38, 3, 0.4, 7, 26), -- jatuh dari talang ke bak
			waterEmitter(hub, Vector3.new(3.35, 0.2, 15.0), Vector3.new(0, 1, 0), 0.2, 20, 2.6, 0.35, 42, 20),
		},
	}
end

local function removeWheel(hub: Instance)
	local wheel = wheels[hub]
	if wheel then
		wheels[hub] = nil
		for _, part in ipairs(wheel.Parts) do
			part:Destroy()
		end
	end
end

local started = false
function RiverController.Init()
	if started then
		return
	end
	started = true
	task.spawn(function()
		-- Rumah, pohon, dan warga di sekitar pemain didahulukan
		local player = game:GetService("Players").LocalPlayer
		while player:GetAttribute("ModelReady") ~= true do
			task.wait(0.5)
		end
		local root = Instance.new("Folder")
		root.Name = "SungaiHidup"
		folder = root
		buildDrifters(root)
		root.Parent = Workspace
		for _, hub in ipairs(CollectionService:GetTagged("RodaKincirAir")) do
			addWheel(hub)
		end
		CollectionService:GetInstanceAddedSignal("RodaKincirAir"):Connect(addWheel)
		CollectionService:GetInstanceRemovedSignal("RodaKincirAir"):Connect(removeWheel)

		RunService.RenderStepped:Connect(function()
			local camera = Workspace.CurrentCamera
			if not camera then
				return
			end
			table.clear(moveParts)
			table.clear(moveFrames)
			local eye, now = camera.CFrame.Position, os.clock()
			local low = WeatherVFXController.IsLowGraphics()
			for _, river in ipairs(rivers) do
				stepRiver(river, eye, now, low)
			end
			for hub, wheel in pairs(wheels) do
				local distance = ((hub :: BasePart).Position - eye).Magnitude
				local near = distance < WHEEL_DISTANCE
				for _, effect in ipairs(wheel.Effects) do
					effect.Enabled = distance < 130
				end
				if near then
					local frame = (hub :: BasePart).CFrame * CFrame.Angles(-now * WHEEL_SPEED, 0, 0)
					for k, part in ipairs(wheel.Parts) do
						put(part, frame * CFrame.new(wheel.Centers[k]))
					end
				end
			end
			if #moveParts > 0 then
				Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	end)
end

return RiverController
