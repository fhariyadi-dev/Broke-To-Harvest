--!strict
-- StarterPlayerScripts/Controllers/BikeDrive.luau
-- MENGENDARAI SEPEDA: saat pemain duduk di sadel, sepedanya digerakkan langsung di layar pemain pada setiap frame.
-- Dulu server yang menggerakkannya, sehingga posisi sepeda datang terputus-putus lewat jaringan dan terlihat patah-patah.
-- Server hanya menerima letaknya beberapa kali per detik dan memeriksa apakah masuk akal (lihat VehicleService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BikeMotion = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("BikeMotion"))

local BikeDrive = {}

local TAG = "SepedaDesa"
local SEND_EVERY = 0.1

type Ride = { Chassis: BasePart, Seat: VehicleSeat, State: BikeMotion.State, World: BikeMotion.World, Sent: number, Shown: number, Character: Model }
local ride: Ride? = nil
local remote: RemoteEvent? = nil
local onSpeed: ((number) -> ())? = nil
local started = false

local function buildWorld(character: Model): BikeMotion.World
	local ignore: { Instance } = { character }
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if vehicles then
		table.insert(ignore, vehicles)
	end
	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Exclude
	solid.FilterDescendantsInstances = ignore
	solid.IgnoreWater = true
	solid.RespectCanCollide = true -- daun, tulisan, dan hiasan yang bisa ditembus tidak dihitung
	local water = RaycastParams.new()
	water.FilterType = Enum.RaycastFilterType.Include
	water.FilterDescendantsInstances = { Workspace.Terrain }
	water.IgnoreWater = false
	return {
		Ground = function(at: Vector3): (number?, boolean)
			local down = Vector3.new(0, -40, 0)
			local hit = Workspace:Raycast(at, down, solid)
			local wet = Workspace:Raycast(at, down, water)
			local under = wet ~= nil and wet.Material == Enum.Material.Water and (hit == nil or hit.Position.Y < wet.Position.Y - 0.25)
			return if hit then hit.Position.Y else nil, under
		end,
		Obstacle = function(from: Vector3, direction: Vector3, distance: number): number?
			local hit = Workspace:Raycast(from, direction * distance, solid)
			-- Permukaan landai (tanjakan, lengkung jembatan) bukan hambatan
			if hit and hit.Normal.Y < 0.45 then
				return hit.Distance
			end
			return nil
		end,
	}
end

local function send(cf: CFrame)
	if remote then
		remote:FireServer(cf)
	end
end

local function finish()
	local current = ride
	if not current then
		return
	end
	ride = nil
	local cf = BikeMotion.Frame(current.State)
	current.Chassis.CFrame = cf
	send(cf)
	-- Turun di samping sepeda, di sisi yang kosong
	local root = current.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local side = if current.World.Obstacle(cf.Position + Vector3.new(0, 1, 0), -cf.RightVector, 3.6) then 1 else -1
		task.defer(function()
			if root.Parent then
				root.CFrame = CFrame.new((cf * CFrame.new(side * 2.5, 2.2, 0)).Position) * CFrame.Angles(0, current.State.Yaw, 0)
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end)
	end
end

local function begin(seat: Instance?, character: Model)
	local model = seat and seat.Parent
	if not seat or not seat:IsA("VehicleSeat") or not model or not CollectionService:HasTag(model, TAG) then
		return
	end
	local chassis = model:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") then
		ride = { Chassis = chassis, Seat = seat, State = BikeMotion.new(chassis.CFrame), World = buildWorld(character), Sent = 0, Shown = -1, Character = character }
	end
end

local function step(dt: number)
	local current = ride
	if not current then
		return
	end
	if not current.Chassis.Parent or not current.Seat.Parent then
		ride = nil
		return
	end
	local throttle, steer = current.Seat.ThrottleFloat, current.Seat.SteerFloat
	BikeMotion.Step(current.State, dt, throttle, steer, current.World)
	current.Chassis.CFrame = BikeMotion.Frame(current.State)

	current.Sent += dt
	if current.Sent >= SEND_EVERY then
		current.Sent = 0
		send(current.Chassis.CFrame)
	end
	local kmh = math.floor(math.abs(current.State.Speed) * 0.5 + 0.5)
	if kmh ~= current.Shown then
		current.Shown = kmh
		if onSpeed then
			onSpeed(kmh)
		end
	end
end

function BikeDrive.SetOnSpeed(callback: (number) -> ())
	onSpeed = callback
end

function BikeDrive.Init(remotes: Instance)
	if started then
		return
	end
	started = true
	remote = remotes:WaitForChild("SepedaGerak") :: RemoteEvent
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 20)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Seated:Connect(function(active: boolean, seat: BasePart?)
				finish()
				if active then
					begin(seat, character)
				end
			end)
			humanoid.Died:Connect(finish)
		end
	end
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	-- Sebelum kamera dihitung, supaya kamera, sepeda, dan pengendaranya memakai posisi yang sama
	RunService:BindToRenderStep("SepedaDesa", Enum.RenderPriority.Camera.Value - 10, step)
	-- Letak lama kiriman server bisa menimpa sesaat; kembalikan sebelum pose pengendara dihitung
	RunService.PreSimulation:Connect(function()
		local current = ride
		if current and current.Chassis.Parent then
			current.Chassis.CFrame = BikeMotion.Frame(current.State)
		end
	end)
end

return BikeDrive
