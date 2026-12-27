--!strict
-- StarterPlayerScripts/Controllers/ForestController.luau
-- PEPOHONAN DI SELURUH PETA & PEGUNUNGAN: letaknya dibaca dari ForestLayout dan MountainLayout, bentuknya ditampilkan
-- ModelController (rinci di dekat pemain, makin sederhana di kejauhan). Semuanya hanya ada di layar pemain sehingga
-- server tidak terbebani. Batang di sekitar pemain diberi tabrakan supaya pohon tidak bisa ditembus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Configs = ReplicatedStorage:WaitForChild("Configs")
local ForestLayout = require(Configs:WaitForChild("ForestLayout"))
local MountainLayout = require(Configs:WaitForChild("MountainLayout"))
local ModelController = require(script.Parent:WaitForChild("ModelController")) :: any

local ForestController = {}

local CELL = 32
local REACH = 64 -- jarak batang yang diberi tabrakan; lebih jauh dari jarak tempuh sepeda di antara dua pemeriksaan
local TRUNK_HEIGHT = 14

type Trunk = { X: number, Y: number, Z: number, Radius: number }
local cells: { [number]: { Trunk } } = {}
local started = false

local function cellKey(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end

local function addTrunk(x: number, y: number, z: number, radius: number)
	local key = cellKey(x, z)
	local list = cells[key]
	if not list then
		list = {}
		cells[key] = list
	end
	table.insert(list, { X = x, Y = y, Z = z, Radius = radius })
end

local function numbers(text: string): { number }
	local out = {}
	for piece in string.gmatch(text, "[^,]+") do
		table.insert(out, tonumber(piece) or 0)
	end
	return out
end

local function eachRow(lines: { string }, visit: ({ number }) -> ())
	local clock = os.clock()
	for _, line in ipairs(lines) do
		for row in string.gmatch(line, "[^;]+") do
			visit(numbers(row))
		end
		if os.clock() - clock > 0.004 then
			task.wait()
			clock = os.clock()
		end
	end
end

local function plant()
	for _, mountain in ipairs(MountainLayout) do
		ModelController.AddStatic(mountain.Name, CFrame.new(mountain.X, 0, mountain.Z), 1)
	end
	eachRow(ForestLayout.Trees, function(v)
		local scale = v[5] / 100
		ModelController.AddStatic(ForestLayout.Species[v[1]], CFrame.new(v[2], -0.1, v[3]) * CFrame.Angles(0, math.rad(v[4]), 0), scale)
		addTrunk(v[2], 0, v[3], 0.85 * scale)
	end)
	local kinds: { { { number } } } = {}
	for index, line in ipairs(ForestLayout.Members) do
		kinds[index] = {}
		for row in string.gmatch(line, "[^;]+") do
			table.insert(kinds[index], numbers(row))
		end
	end
	eachRow(ForestLayout.Clumps, function(v)
		local scale = v[5] / 100
		local cf = CFrame.new(v[2], v[6] / 10 - 0.1, v[3]) * CFrame.Angles(0, math.rad(v[4]), 0)
		local members = {}
		for _, m in ipairs(kinds[v[1]]) do
			local at = cf * CFrame.new(m[2] * scale, 0, m[3] * scale) * CFrame.Angles(0, math.rad(m[4]), 0)
			table.insert(members, { Name = ForestLayout.Species[m[1]], CFrame = at, Scale = m[5] * scale })
			addTrunk(at.X, at.Y, at.Z, 0.85 * m[5] * scale)
		end
		ModelController.AddStatic("Hutan" .. v[1], cf, scale, members)
	end)
	-- Pohon di lereng pegunungan, satu baris = satu petak
	local clock = os.clock()
	for index, line in ipairs(ForestLayout.Slopes) do
		local trees, sum = {}, Vector3.zero
		for row in string.gmatch(line, "[^;]+") do
			local v = numbers(row)
			local species, scale = ForestLayout.Species[v[1]], v[6] / 100
			local at = Vector3.new(v[2], v[3], v[4])
			sum += at
			table.insert(trees, { Name = species, Shape = string.gsub(species, "^Pohon", "Lereng"), CFrame = CFrame.new(at) * CFrame.Angles(0, math.rad(v[5]), 0), Scale = scale })
			addTrunk(at.X, at.Y, at.Z, 0.85 * scale)
		end
		ModelController.AddSlope("Lereng" .. index, sum / #trees, trees)
		if os.clock() - clock > 0.004 then
			task.wait()
			clock = os.clock()
		end
	end
end

-- Tabung tak terlihat dipindah-pindahkan ke batang terdekat; jumlahnya tetap sedikit walau pohonnya belasan ribu
local function followPlayer(folder: Folder)
	local active: { [Trunk]: BasePart } = {}
	local spare: { BasePart } = {}
	while true do
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local p = root.Position
			for trunk, part in pairs(table.clone(active)) do
				if (trunk.X - p.X) ^ 2 + (trunk.Z - p.Z) ^ 2 > (REACH + 12) ^ 2 then
					active[trunk] = nil
					part.Parent = nil
					table.insert(spare, part)
				end
			end
			for cx = -2, 2 do
				for cz = -2, 2 do
					for _, trunk in ipairs(cells[cellKey(p.X + cx * CELL, p.Z + cz * CELL)] or {}) do
						if not active[trunk] and (trunk.X - p.X) ^ 2 + (trunk.Z - p.Z) ^ 2 < REACH ^ 2 then
							local part = table.remove(spare)
							if not part then
								local made = Instance.new("Part")
								made.Name = "BatangPohon"
								made.Shape = Enum.PartType.Cylinder
								made.Anchored = true
								made.Transparency = 1
								made.CastShadow = false
								made.CanTouch = false
								part = made
							end
							local body = part :: BasePart
							body.Size = Vector3.new(TRUNK_HEIGHT, trunk.Radius * 2, trunk.Radius * 2)
							body.CFrame = CFrame.new(trunk.X, trunk.Y + TRUNK_HEIGHT / 2 - 1, trunk.Z) * CFrame.Angles(0, 0, math.pi / 2)
							body.Parent = folder
							active[trunk] = body
						end
					end
				end
			end
		end
		task.wait(0.25)
	end
end

function ForestController.Init()
	if started then
		return
	end
	started = true
	local folder = Instance.new("Folder")
	folder.Name = "BatangHutan"
	folder.Parent = Workspace
	task.spawn(plant)
	task.spawn(followPlayer, folder)
end

return ForestController
