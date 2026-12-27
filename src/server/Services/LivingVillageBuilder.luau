--!strict
-- ServerScriptService/Services/LivingVillageBuilder.luau
-- ISI DESA YANG BISA DIPAKAI: bagian dalam rumah, tungku, titik perawatan ternak, saluran air kincir, dan benda cerita.
-- Modul ini hanya membangun & menampilkan. Aturannya ada di HouseService, LivestockService, dan StoryService.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Configs = ReplicatedStorage:WaitForChild("Configs")
local VillageLayout = require(Configs:WaitForChild("VillageLayout"))
local HouseConfig = require(Configs:WaitForChild("HouseConfig"))
local LivestockConfig = require(Configs:WaitForChild("LivestockConfig"))
local TerrainBuilder = require(script.Parent:WaitForChild("TerrainBuilder"))

local LivingVillageBuilder = {}

export type PenView = { Feed: ProximityPrompt, Product: ProximityPrompt?, Dung: ProximityPrompt }

local folder: Folder
local housePrompts: { [string]: ProximityPrompt } = {}
local stovePrompts: { ProximityPrompt } = {}
local stovePositions: { Vector3 } = {}
local penViews: { [string]: PenView } = {}
local grassPrompts: { { Prompt: ProximityPrompt, Anchor: BasePart } } = {}
local ditchWater: { BasePart } = {}
local ditchMud: { BasePart } = {}
local gate: BasePart? = nil

local WOOD = Color3.fromRGB(112, 82, 54)
local STONE = Color3.fromRGB(128, 124, 114)

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = solid == true
	p.Parent = parent
	return p
end

local function hidden(name: string, size: Vector3, cf: CFrame, parent: Instance, solid: boolean): Part
	local p = part(name, size, cf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, parent, solid)
	p.Transparency = 1
	p.CastShadow = false
	return p
end

-- Penanda mesh; client yang menempelkan bentuk aslinya. Bila mesh gagal dibuat, tampil kotak kayu sederhana.
local function mesh(kind: string, cf: CFrame, parent: Instance, spare: Vector3?): BasePart
	local spares = ReplicatedStorage:FindFirstChild("ModelCadangan")
	if spares and not spares:FindFirstChild(kind) then
		local size = spare or Vector3.new(1.6, 1, 1.6)
		local model = Instance.new("Model")
		model.Name = kind
		part("Cadangan", size, CFrame.new(0, size.Y / 2, 0), WOOD, Enum.Material.Wood, model)
		model.WorldPivot = CFrame.identity
		model.Parent = spares
	end
	local anchor = hidden("Titik" .. kind, Vector3.new(0.2, 0.2, 0.2), cf, parent, false)
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor:SetAttribute("Model", kind)
	anchor:SetAttribute("Cadangan", kind)
	anchor:SetAttribute("Skala", 1)
	CollectionService:AddTag(anchor, "ModelDetail")
	return anchor
end
LivingVillageBuilder.PlaceMesh = mesh

local function prompt(at: Vector3, action: string, object: string, hold: number, parent: Instance, reach: number?): ProximityPrompt
	local spot = hidden("Titik" .. object, Vector3.new(1, 1, 1), CFrame.new(at), parent, false)
	spot.CanQuery = false
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.MaxActivationDistance = reach or 9
	pp.RequiresLineOfSight = false
	pp.Parent = spot
	return pp
end

local function onGround(at: Vector3, lift: number?): Vector3
	return Vector3.new(at.X, TerrainBuilder.GetGroundY(at.X, at.Z) + at.Y + (lift or 0), at.Z)
end

local function signText(board: BasePart, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 70
	gui.LightInfluence = 0.75
	gui.MaxDistance = 120
	gui.Parent = board
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromScale(0.05, 0.16)
	lbl.Size = UDim2.fromScale(0.9, 0.68)
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(232, 226, 206)
	lbl.Text = text
	lbl.Parent = gui
end

-- ===== Dalam rumah =====
local function buildInterior(place: any)
	local id: string = place.Inside
	local info = HouseConfig.Houses[id]
	if not info then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Isi" .. id
	model.Parent = folder
	local cf = VillageLayout.Frame(place, TerrainBuilder.GetGroundY(place.X, place.Z))
	mesh(info.Model, cf, model, Vector3.new(4, 2, 2))
	for _, b in ipairs(info.Solids) do
		hidden("TabrakanPerabot", Vector3.new(b[4], b[5], b[6]), cf * CFrame.new(b[1], b[2], b[3]), model, true)
	end
	-- Lampu minyak di langit-langit: selalu menyala redup supaya siang pun ruangannya jelas
	local lamp = hidden("LampuRumah", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(0, if place.Kind == 5 then 6.6 else 7.8, 0.8), model, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 220, 168)
	light.Brightness = 0.85
	light.Range = 20
	light.Shadows = false
	light.Parent = lamp
	-- Papan nama kecil di atas pintu
	local front, top = -5.95, 8.35
	if place.Kind == 5 then
		front, top = -5.0, 7.55
	end
	local board = part("PapanNamaRumah", Vector3.new(4.4, 0.8, 0.16), cf * CFrame.new(0, top - 0.02, front), Color3.fromRGB(74, 56, 40), Enum.Material.WoodPlanks, model)
	signText(board, info.Sign)
	local pp = prompt((cf * CFrame.new(info.PromptAt)).Position, info.Prompt, info.Name, info.Hold, model, 8)
	housePrompts[id] = pp
	if id == "Dapur" then
		table.insert(stovePrompts, pp)
		table.insert(stovePositions, (pp.Parent :: BasePart).Position)
	end
end

local function buildHutStove()
	local hut = TerrainBuilder.GetForestHutPos()
	local at = onGround(Vector3.new(hut.X - 2, 0, hut.Z + 15.5))
	local model = Instance.new("Model")
	model.Name = "TungkuGubuk"
	model.Parent = folder
	mesh("TungkuLuar", CFrame.new(at) * CFrame.Angles(0, math.rad(180), 0), model, Vector3.new(3, 1.6, 2))
	hidden("TabrakanTungku", Vector3.new(3.4, 1.8, 2.2), CFrame.new(at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.rad(180), 0), model, true)
	local pp = prompt(at + Vector3.new(0, 2.2, 0), "Masak", "Tungku", 0, model)
	table.insert(stovePrompts, pp)
	table.insert(stovePositions, at)
end

-- ===== Kandang =====
local function buildPens()
	for _, kind in ipairs(LivestockConfig.Order) do
		local pen = LivestockConfig.Pens[kind]
		local model = Instance.new("Model")
		model.Name = "Rawat" .. kind
		model.Parent = folder
		local view: PenView = {
			Feed = prompt(pen.FeedAt + Vector3.new(0, 1.8, 0), "Beri makan", pen.Name, 0.8, model, 8),
			Product = nil,
			Dung = prompt(pen.DungAt + Vector3.new(0, 1.2, 0), "Angkut ke kompos", "Kotoran ternak", 0.8, model, 7),
		}
		if pen.ProductAt then
			view.Product = prompt(pen.ProductAt + Vector3.new(0, 1.6, 0), pen.ProductLabel or "Ambil", pen.Name, 0.6, model, 8)
		end
		penViews[kind] = view
	end
	for index, at in ipairs(LivestockConfig.GrassSpots) do
		local spot = onGround(at)
		local anchor = mesh("RumpunGajah", CFrame.new(spot) * CFrame.Angles(0, index * 1.9, 0), folder, Vector3.new(3, 5, 3))
		table.insert(grassPrompts, { Prompt = prompt(spot + Vector3.new(0, 2.4, 0), "Potong rumput", "Rumput gajah", 0.9, folder), Anchor = anchor })
	end
end

-- Benda yang muncul & hilang menurut keadaan kandang (tumpukan kotoran, pakan, telur, ember susu)
local penProps: { [string]: BasePart } = {}
function LivingVillageBuilder.ShowPenProp(key: string, kind: string, at: Vector3, visible: boolean)
	local now = penProps[key]
	if visible and not now then
		penProps[key] = mesh(kind, CFrame.new(at) * CFrame.Angles(0, #key * 1.3, 0), folder, Vector3.new(1.4, 0.6, 1.4))
	elseif not visible and now then
		now:Destroy()
		penProps[key] = nil
	end
end

-- ===== Saluran air dari kincir ke Kebun Utama =====
local function ditch(x0: number, z0: number, x1: number, z1: number, parent: Instance)
	local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
	local length = (b - a).Magnitude
	local pieces = math.max(1, math.floor(length / 6 + 0.5))
	for i = 1, pieces do
		local p0, p1 = a:Lerp(b, (i - 1) / pieces), a:Lerp(b, i / pieces)
		local g0, g1 = TerrainBuilder.GetGroundY(p0.X, p0.Z), TerrainBuilder.GetGroundY(p1.X, p1.Z)
		local from, to = p0 + Vector3.new(0, g0, 0), p1 + Vector3.new(0, g1, 0)
		local cf = CFrame.lookAt((from + to) / 2, to)
		local long = (to - from).Magnitude
		for _, side in ipairs({ -1, 1 }) do
			local tone = 0.86 + ((i * 37 + side * 11) % 20) / 100
			part("BatuSaluran", Vector3.new(0.55, 0.9, long + 0.1), cf * CFrame.new(side * 1.05, -0.1, 0), Color3.new(STONE.R * tone, STONE.G * tone, STONE.B * tone), Enum.Material.Cobblestone, parent, true)
		end
		table.insert(ditchMud, part("DasarSaluran", Vector3.new(1.6, 0.4, long + 0.05), cf * CFrame.new(0, -0.12, 0), Color3.fromRGB(104, 82, 58), Enum.Material.Mud, parent, true))
		local water = part("AirSaluran", Vector3.new(1.58, 0.12, long + 0.05), cf * CFrame.new(0, 0.18, 0), Color3.fromRGB(104, 146, 148), Enum.Material.Glass, parent)
		water.Transparency = 1
		water.CastShadow = false
		table.insert(ditchWater, water)
	end
end

local function plankBridge(x: number, z: number, wide: number, parent: Instance)
	local y = TerrainBuilder.GetGroundY(x, z)
	for i = 1, 5 do
		local tone = 0.85 + (i * 29 % 25) / 100
		part("PapanSeberang", Vector3.new(wide / 5 - 0.06, 0.16, 3.4), CFrame.new(x - wide / 2 + (i - 0.5) * wide / 5, y + 0.4, z), Color3.new(WOOD.R * tone, WOOD.G * tone, WOOD.B * tone), Enum.Material.WoodPlanks, parent, true)
	end
	for _, s in ipairs({ -1, 1 }) do
		-- Tanjakan kecil supaya sepeda dan kaki lewat dengan mulus
		part("TepiPapan", Vector3.new(wide, 0.12, 1.4), CFrame.new(x, y + 0.2, z + s * 2.3) * CFrame.Angles(s * 0.27, 0, 0), WOOD, Enum.Material.WoodPlanks, parent, true)
	end
end

local function buildDitch()
	local model = Instance.new("Model")
	model.Name = "SaluranKincir"
	model.Parent = folder
	ditch(-133, 55, -84, 55, model)
	ditch(-79.5, 55, -78, 55, model)
	ditch(-78, 24, -78, 88, model)
	for _, z in ipairs({ 37, 73 }) do
		ditch(-77, z, -22, z, model)
	end
	-- Talang kayu dari bak kincir ke awal saluran
	local from, to = Vector3.new(-139.6, 1.3, 53.6), Vector3.new(-132.6, 0.5, 55)
	local cf = CFrame.lookAt((from + to) / 2, to)
	local long = (to - from).Magnitude
	part("TalangKayu", Vector3.new(1.5, 0.14, long), cf, WOOD, Enum.Material.WoodPlanks, model, true)
	for _, s in ipairs({ -1, 1 }) do
		part("TalangKayu", Vector3.new(0.14, 0.6, long), cf * CFrame.new(s * 0.75, 0.24, 0), WOOD, Enum.Material.WoodPlanks, model, true)
	end
	local flow = part("AirTalang", Vector3.new(1.3, 0.1, long), cf * CFrame.new(0, 0.26, 0), Color3.fromRGB(120, 158, 160), Enum.Material.Glass, model)
	flow.Transparency = 1
	table.insert(ditchWater, flow)
	-- Jembatan papan di gang & di antara petak, lalu pintu air di pagar ladang
	plankBridge(-87.6, 55, 6, model)
	for _, sx in ipairs({ -1, 1 }) do
		part("TiangPintuAir", Vector3.new(0.4, 3, 0.4), CFrame.new(-83.4, 1.2, 55 + sx * 1.5), WOOD, Enum.Material.Wood, model, true)
	end
	part("PalangPintuAir", Vector3.new(0.4, 0.35, 3.8), CFrame.new(-83.4, 2.6, 55), WOOD, Enum.Material.Wood, model)
	gate = part("DaunPintuAir", Vector3.new(0.2, 1.4, 2.2), CFrame.new(-83.4, 0.75, 55), Color3.fromRGB(122, 94, 64), Enum.Material.WoodPlanks, model)
end

function LivingVillageBuilder.SetIrrigation(on: boolean)
	for _, water in ipairs(ditchWater) do
		water.Transparency = if on then 0.35 else 1
	end
	for _, mud in ipairs(ditchMud) do
		mud.Color = if on then Color3.fromRGB(78, 74, 60) else Color3.fromRGB(104, 82, 58)
	end
	local door = gate
	if door then
		door.CFrame = CFrame.new(-83.4, if on then 1.95 else 0.75, 55)
	end
end

-- ===== Benda cerita =====
local storyFolder: Folder? = nil
function LivingVillageBuilder.ShowStorySpots(spots: { any }, action: string, title: string, hold: number, onPick: (Player, number) -> ())
	LivingVillageBuilder.ClearStorySpots()
	local home = Instance.new("Folder")
	home.Name = "TitikCerita"
	home.Parent = folder
	storyFolder = home
	for index, spot in ipairs(spots) do
		if not spot.Done then
			local at = onGround(spot.At)
			local box = Instance.new("Model")
			box.Name = "Titik" .. tostring(index)
			box.Parent = home
			mesh(spot.Model, CFrame.new(at) * CFrame.Angles(0, math.rad(spot.Yaw or 0), 0), box)
			local pp = prompt(at + Vector3.new(0, 1.4, 0), action, title, hold, box, 9)
			local glow = Instance.new("ParticleEmitter")
			glow.Rate = 5
			glow.Lifetime = NumberRange.new(1.2, 2)
			glow.Speed = NumberRange.new(0.6, 1.4)
			glow.SpreadAngle = Vector2.new(30, 30)
			glow.Size = NumberSequence.new(0.16, 0)
			glow.Color = ColorSequence.new(Color3.fromRGB(238, 214, 146))
			glow.LightEmission = 0.4
			glow.Parent = pp.Parent
			pp.Triggered:Connect(function(player)
				onPick(player, index)
			end)
		end
	end
end

function LivingVillageBuilder.HideStorySpot(index: number)
	local box = if storyFolder then storyFolder:FindFirstChild("Titik" .. tostring(index)) else nil
	if box then
		box:Destroy()
	end
end

function LivingVillageBuilder.ClearStorySpots()
	if storyFolder then
		storyFolder:Destroy()
		storyFolder = nil
	end
end

function LivingVillageBuilder.GetHousePrompts(): { [string]: ProximityPrompt }
	return housePrompts
end

function LivingVillageBuilder.GetStoves(): ({ ProximityPrompt }, { Vector3 })
	return stovePrompts, stovePositions
end

function LivingVillageBuilder.GetPenViews(): { [string]: PenView }
	return penViews
end

function LivingVillageBuilder.GetGrassPrompts(): { { Prompt: ProximityPrompt, Anchor: BasePart } }
	return grassPrompts
end

function LivingVillageBuilder.Build(root: Instance)
	folder = Instance.new("Folder")
	folder.Name = "DesaHidup"
	folder.Parent = root
	for _, place in ipairs(VillageLayout.Houses) do
		if (place :: any).Inside then
			buildInterior(place)
		end
	end
	buildHutStove()
	buildPens()
	buildDitch()
	LivingVillageBuilder.SetIrrigation(false)
end

return LivingVillageBuilder
