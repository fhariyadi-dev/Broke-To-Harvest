--!strict
-- StarterPlayerScripts/Controllers/BikeController.luau
-- SEPEDA MESH: menempelkan rangka, roda, dan engkol yang rinci pada sepeda dari server. Roda & pedal berputar sesuai
-- jarak tempuh. Balok sepeda lama hanya disembunyikan di layar ini, jadi tetap menjadi cadangan bila mesh gagal dibuat.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BikeRider = require(script.Parent:WaitForChild("BikeRider"))
local ModelController = require(script.Parent:WaitForChild("ModelController"))

local BikeController = {}

local TAG = "SepedaDesa"
local WHEEL_RADIUS = 1.25
local CRANK_RATIO = 0.36 -- pedal berputar lebih lambat daripada roda
local VISIBLE_DISTANCE = 260
local FRONT_WHEEL = CFrame.new(0, 0, -2.05)
local REAR_WHEEL = CFrame.new(0, 0, 2.05)
local CRANK = CFrame.new(0, 0.05, 0.42)

type Piece = { Part: MeshPart, Offset: CFrame, Spin: string, Center: Vector3 }
type Bike = { Chassis: BasePart, Pieces: { Piece }, Angle: number, Crank: number, Speed: number, Seat: VehicleSeat?, Rider: any, Last: Vector3, Folder: Folder, Links: { RBXScriptConnection } }

local bikes: { [Instance]: Bike } = {}
local pending: { [Instance]: boolean } = {}
local started = false

local function hideOriginal(part: Instance)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = 1
	end
end

local function attach(model: Instance)
	if bikes[model] or pending[model] or not model:IsA("Model") then
		return
	end
	pending[model] = true
	-- Dahulukan peta di sekitar pemain; sepeda menyusul sesudahnya
	local waited = os.clock()
	while Players.LocalPlayer:GetAttribute("ModelReady") ~= true and os.clock() - waited < 25 do
		task.wait(0.3)
	end
	local chassis = model:WaitForChild("Chassis", 10)
	local kit: { { Name: string, Offset: CFrame, Spin: string, Tint: boolean } } = {
		{ Name = "SepedaRangka", Offset = CFrame.identity, Spin = "", Tint = true },
		{ Name = "SepedaLengkap", Offset = CFrame.identity, Spin = "", Tint = false },
		{ Name = "SepedaRoda", Offset = FRONT_WHEEL, Spin = "Roda", Tint = false },
		{ Name = "SepedaRoda", Offset = REAR_WHEEL, Spin = "Roda", Tint = false },
		{ Name = "SepedaEngkol", Offset = CRANK, Spin = "Engkol", Tint = false },
	}
	local folder = Instance.new("Folder")
	folder.Name = "SepedaMesh"
	local pieces: { Piece } = {}
	for _, item in ipairs(kit) do
		local source = ModelController.RequestPieces(item.Name)
		if not source then
			-- Mesh tidak tersedia: biarkan sepeda balok tampil
			folder:Destroy()
			pending[model] = nil
			return
		end
		for _, piece in ipairs(source) do
			local part = piece.Part:Clone()
			if item.Tint then
				local paint = model:GetAttribute("WarnaRangka")
				if typeof(paint) == "Color3" then
					part.Color = paint
				end
			end
			part.Parent = folder
			table.insert(pieces, { Part = part, Offset = item.Offset, Spin = item.Spin, Center = piece.Center })
		end
	end
	pending[model] = nil
	if not chassis or not chassis:IsA("BasePart") or not model:IsDescendantOf(Workspace) then
		folder:Destroy()
		return
	end
	for _, d in ipairs(model:GetDescendants()) do
		hideOriginal(d)
	end
	folder.Parent = Workspace
	local seat = model:FindFirstChild("DriverSeat")
	bikes[model] = {
		Chassis = chassis,
		Pieces = pieces,
		Angle = 0,
		Crank = 0,
		Speed = 0,
		Seat = if seat and seat:IsA("VehicleSeat") then seat else nil,
		Rider = nil,
		Last = chassis.Position,
		Folder = folder,
		Links = { model.DescendantAdded:Connect(hideOriginal) },
	}
end

local function detach(model: Instance)
	local bike = bikes[model]
	if not bike then
		return
	end
	bikes[model] = nil
	for _, link in ipairs(bike.Links) do
		link:Disconnect()
	end
	if bike.Rider then
		BikeRider.Release(bike.Rider)
	end
	bike.Folder:Destroy()
end

local moveParts: { BasePart }, moveFrames: { CFrame } = {}, {}
local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for _, bike in pairs(bikes) do
		local frame = bike.Chassis.CFrame
		local near = (frame.Position - eye).Magnitude < VISIBLE_DISTANCE
		bike.Folder.Parent = if near then Workspace else nil
		if near then
			local moved = frame.Position - bike.Last
			if moved.Magnitude < 8 then -- lompatan jauh = sepeda dipanggil ke tempat lain, bukan dikayuh
				local travel = moved:Dot(frame.LookVector) / WHEEL_RADIUS
				bike.Angle = (bike.Angle + travel) % (math.pi * 2)
				bike.Speed += (travel * WHEEL_RADIUS / math.max(dt, 1 / 240) - bike.Speed) * math.min(1, dt * 8)
				-- Pedal hanya berputar saat dikayuh maju; ketika gas dilepas roda terus meluncur dan kaki diam
				if travel > 0 and (not bike.Rider or bike.Rider.Pedaling) then
					bike.Crank = (bike.Crank + travel * CRANK_RATIO) % (math.pi * 2)
				end
			end
			for _, piece in ipairs(bike.Pieces) do
				local cf = frame * piece.Offset
				if piece.Spin ~= "" then
					cf *= CFrame.Angles(-(if piece.Spin == "Roda" then bike.Angle else bike.Crank), 0, 0)
				end
				table.insert(moveParts, piece.Part)
				table.insert(moveFrames, cf * CFrame.new(piece.Center))
			end
		end
		bike.Last = frame.Position
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

-- Pose pengendara: dihitung tepat sebelum Roblox menerapkan pose sendi avatar
local function poseRiders(dt: number)
	for _, bike in pairs(bikes) do
		local occupant = if bike.Seat then bike.Seat.Occupant else nil
		local rider = bike.Rider
		if rider and rider.Humanoid ~= occupant then
			BikeRider.Release(rider)
			bike.Rider = nil
			rider = nil
		end
		if occupant and not rider then
			rider = BikeRider.new(occupant)
			bike.Rider = rider
		end
		if rider and bike.Seat then
			rider.Pedaling = bike.Seat.ThrottleFloat > 0.05
			BikeRider.Step(rider, math.min(dt, 0.05), bike.Chassis.CFrame, bike.Crank, bike.Speed, bike.Seat.SteerFloat)
		end
	end
end

function BikeController.Init()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
		task.spawn(attach, model)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(detach)
	for _, model in ipairs(CollectionService:GetTagged(TAG)) do
		task.spawn(attach, model)
	end
	-- Tepat sesudah BikeDrive menggerakkan sepeda dan sebelum kamera dihitung, supaya semuanya sepaham
	RunService:BindToRenderStep("SepedaMesh", Enum.RenderPriority.Camera.Value - 5, step)
	RunService.PreSimulation:Connect(poseRiders)
end

return BikeController
