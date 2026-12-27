--!strict
-- StarterPlayerScripts/Controllers/WardrobeController.luau
-- PAKAIAN WARGA: memasang rambut, kerudung, caping, baju bermotif, tas, dan bakul pada warga yang bertanda
-- "WargaBerbusana". Ukurannya mengikuti kepala & badan masing-masing orang. Dipasang hanya saat pemain cukup dekat.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local ModelController = require(script.Parent:WaitForChild("ModelController"))
local WeatherVFXController = require(script.Parent:WaitForChild("WeatherVFXController"))

local WardrobeController = {}

local TAG = "WargaBerbusana"
local SHOW_DISTANCE, HIDE_DISTANCE = 150, 185

-- Bagian tubuh tempat tiap perlengkapan menempel, dan ukuran bagian itu saat modelnya dibuat
local HEAD = { Part = "Head", Size = Vector3.new(1.24, 1.24, 1.24) }
local CHEST = { Part = "UpperTorso", Size = Vector3.new(2, 1.6, 1) }
local HIP = { Part = "LowerTorso", Size = Vector3.new(2, 0.4, 1) }
local SLOTS: { [string]: { Part: string, Size: Vector3 } } = {
	RambutPria = HEAD, RambutAnak = HEAD, RambutPanjang = HEAD, Sanggul = HEAD, Kerudung = HEAD, Caping = HEAD, Peci = HEAD,
	Blangkon = HEAD, TopiRimba = HEAD, Kumis = HEAD, Jenggot = HEAD, Kacamata = HEAD,
	BajuKerah = CHEST, BajuLurik = CHEST, BajuBatik = CHEST, Kebaya = CHEST, Celemek = CHEST, TasSelempang = CHEST, Bakul = CHEST, Selendang = CHEST,
	Sarung = HIP,
}

local dressed: { [Instance]: { Instance } } = {}
local busy: { [Instance]: boolean } = {}

local function dress(model: Instance)
	local text = model:GetAttribute("Busana")
	if dressed[model] or busy[model] or type(text) ~= "string" then
		return
	end
	local ok, list = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if not ok or type(list) ~= "table" then
		return
	end
	busy[model] = true
	local made: { Instance } = {}
	for _, item in ipairs(list) do
		local kind: string, tint = item.Kind, item.Color
		local slot = SLOTS[kind]
		local body = if slot then model:FindFirstChild(slot.Part) else nil
		if not slot or not body or not body:IsA("BasePart") then
			continue
		end
		local source: { any } = ModelController.RequestPieces(kind) or {}
		if not model.Parent then
			break
		end
		local scale = body.Size / slot.Size
		if slot == HIP then
			-- Panjang kain mengikuti panjang kaki, bukan tebal pinggul
			local leg = model:FindFirstChild("LeftUpperLeg")
			scale = Vector3.new(scale.X, if leg and leg:IsA("BasePart") then leg.Size.Y / 1.2 else 1, scale.Z)
		elseif slot == HEAD then
			local even = (body.Size.X + body.Size.Y + body.Size.Z) / 3 / slot.Size.X
			scale = Vector3.new(even, even, even)
		end
		for _, piece in ipairs(source) do
			local part: BasePart = piece.Part:Clone()
			part.Name = kind
			part.Size = part.Size * scale
			if type(tint) == "string" and piece.Part.Material ~= Enum.Material.Metal then
				part.Color = Color3.fromHex(tint)
			end
			part.Anchored = false
			part.Massless = true
			part.CastShadow = false
			part.CFrame = body.CFrame * CFrame.new(piece.Center * scale)
			local weld = Instance.new("Weld")
			weld.Part0 = body
			weld.Part1 = part
			weld.C0 = CFrame.new(piece.Center * scale)
			weld.Parent = part
			part.Parent = model
			table.insert(made, part)
		end
	end
	busy[model] = nil
	if model.Parent then
		dressed[model] = made
	else
		for _, part in ipairs(made) do
			part:Destroy()
		end
	end
end

local function undress(model: Instance)
	local made = dressed[model]
	dressed[model] = nil
	for _, part in ipairs(made or {}) do
		part:Destroy()
	end
end

local started = false
function WardrobeController.Init()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(undress)
	task.spawn(function()
		while true do
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local reach = if WeatherVFXController.IsLowGraphics() then 0.6 else 1
				local nearest, best = nil, math.huge
				for _, model in ipairs(CollectionService:GetTagged(TAG)) do
					local root = model:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						local distance = (root.Position - eye).Magnitude
						if dressed[model] then
							if distance > HIDE_DISTANCE * reach then
								undress(model)
							end
						elseif distance < SHOW_DISTANCE * reach and distance < best then
							nearest, best = model, distance
						end
					end
				end
				if nearest then
					dress(nearest) -- satu orang per putaran supaya tidak tersendat
					task.wait()
					continue
				end
			end
			task.wait(0.5)
		end
	end)
end

return WardrobeController
