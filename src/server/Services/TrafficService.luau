--!strict
-- ServerScriptService/Services/TrafficService.luau
-- Aktivitas kehidupan Desa Semi-Fantasy:
-- 4 warga desa Humanoid R15 ASLI yang berjalan santai mengelilingi jalan desa & sekitar Alun-alun
-- tanpa mobil atau kendaraan modern.

local Workspace = game:GetService("Workspace")

local NPCRigFactory = require(script.Parent:WaitForChild("NPCRigFactory"))

local TrafficService = {}

local function startVillagerWalk(folder: Instance, cfg: {
	Name: string,
	Start: Vector3,
	End: Vector3,
	Speed: number,
	Shirt: Color3,
	Pants: Color3,
	HatColor: Color3?,
})
	task.spawn(function()
		local rig = NPCRigFactory.Spawn({
			Name = cfg.Name,
			Pos = cfg.Start,
			LookAt = cfg.End,
			Shirt = cfg.Shirt,
			Pants = cfg.Pants,
			HatColor = cfg.HatColor,
			Anchored = false,
			Parent = folder,
		})
		if not rig then
			return
		end
		local hum = rig:FindFirstChildOfClass("Humanoid")
		local root = rig:FindFirstChild("HumanoidRootPart")
		if not hum or not root or not root:IsA("BasePart") then
			return
		end
		hum.WalkSpeed = cfg.Speed

		local goingToEnd = true
		while rig.Parent do
			local target = if goingToEnd then cfg.End else cfg.Start
			local tries = 0
			while rig.Parent and tries < 40 do
				local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
				if flat.Magnitude < 3.5 then
					break
				end
				hum:MoveTo(target)
				task.wait(2.5)
				tries += 1
			end
			task.wait(3.0 + math.random())
			goingToEnd = not goingToEnd
		end
	end)
end

function TrafficService.Init()
	local existing = Workspace:FindFirstChild("CityTraffic")
	if existing then
		existing:Destroy()
	end
	local existingVillage = Workspace:FindFirstChild("VillageWalkers")
	if existingVillage then
		existingVillage:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "VillageWalkers"
	folder.Parent = Workspace

	-- 2 Warga Desa Semi-Fantasy ringan berjalan santai di sekitar jalan desa & Alun-alun
	local villagerConfigs = {
		{
			Name = "Warga Lembah 1",
			Start = Vector3.new(-62, 0.45, -10),
			End = Vector3.new(-22, 0.45, -10),
			Speed = 7.5,
			Shirt = Color3.fromRGB(132, 158, 114),
			Pants = Color3.fromRGB(72, 58, 46),
			HatColor = Color3.fromRGB(204, 178, 122),
		},
		{
			Name = "Warga Lembah 2",
			Start = Vector3.new(-4, 0.45, 22),
			End = Vector3.new(-4, 0.45, 96),
			Speed = 7.0,
			Shirt = Color3.fromRGB(168, 116, 88),
			Pants = Color3.fromRGB(64, 54, 48),
			HatColor = nil,
		},
	}

	for _, v in ipairs(villagerConfigs) do
		startVillagerWalk(folder, v)
	end
end

return TrafficService
