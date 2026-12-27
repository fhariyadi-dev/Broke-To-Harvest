--!strict
-- ServerScriptService/Services/CustomAssetService.luau
-- Mengelola seluruh aset 3D custom dari Roblox Toolbox / Blender dengan aman & 0% tembok transparan:
--   1. Otomatis menyerap model 3D lepas di Workspace (mis. Mesh_AlpTrees4, Realistic Tree,
--      Shedletsky/Chicken, Insect/Larval Insect, Tanaman) ke ServerStorage/CustomAssets
--      agar TIDAK tertinggal di tengah kebun dan TIDAK menimbulkan tembok transparan!
--   2. Sanitasi penuh: menghapus script liar, menonaktifkan CanCollide pada daun/mesh besar
--      (khusus pohon hanya diberi collider batang tipis di tengah -> 0% tembok transparan!).
--   3. Menyediakan fungsi CloneSlot(slot) untuk FarmService (tanaman & hama 3D) dan TANIRO!

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local AssetSlotConfig = require(ReplicatedStorage.Configs.AssetSlotConfig)

local CustomAssetService = {}

local FOLDER_NAME = "CustomAssets"
local templateCache: { [string]: { Model } | boolean } = {}
local variantCounter = 0
local harvestedOnce = false

local PROTECTED_WORKSPACE_NAMES: { [string]: boolean } = {
	Terrain = true,
	Camera = true,
	DesaHarmoniMap = true,
	Vehicles = true,
	VillageWalkers = true,
	Baseplate = true,
}

local function ensureFolder(): Folder
	local existing = ServerStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = ServerStorage

	local readme = Instance.new("StringValue")
	readme.Name = "BACA_SAYA"
	readme.Value = "Taruh Model 3D (Toolbox/Blender) di sini dengan nama: Pohon (mis. Realistic Tree), PohonCemara (mis. Mesh_AlpTrees4), Jembatan, SarungTangan, TANIRO, Tanaman_Tomat, Tanaman_Cabai, Tanaman_Jagung, Tanaman_Kubis, Tanaman_Padi, Tanaman_Stroberi, Hama, atau RumahWarga."
	readme.Parent = folder
	return folder
end

local function isPlayerCharacter(inst: Instance): boolean
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character == inst then
			return true
		end
	end
	return false
end

local function classifyWorkspaceModel(name: string): string?
	local low = string.lower(name)
	if string.find(low, "shedletsky", 1, true)
		or string.find(low, "telamon", 1, true)
		or string.find(low, "chicken", 1, true)
		or string.find(low, "rooster", 1, true)
		or string.find(low, "taniro", 1, true)
		or string.find(low, "guardian", 1, true)
		or string.find(low, "harvest", 1, true)
		or string.find(low, "meshy", 1, true)
		or string.find(low, "ayam", 1, true)
		or string.find(low, "chica", 1, true)
	then
		return "TANIRO"
	end
	if string.find(low, "alptree", 1, true)
		or string.find(low, "pine", 1, true)
		or string.find(low, "cemara", 1, true)
		or string.find(low, "spruce", 1, true)
	then
		return "PohonCemara"
	end
	if string.find(low, "tree", 1, true)
		or string.find(low, "pohon", 1, true)
		or string.find(low, "oak", 1, true)
	then
		return "Pohon"
	end
	if string.find(low, "insect", 1, true)
		or string.find(low, "larva", 1, true)
		or string.find(low, "ulat", 1, true)
		or string.find(low, "hama", 1, true)
	then
		return "Hama"
	end
	if string.find(low, "tomat", 1, true) then
		return "Tanaman_Tomat"
	end
	if string.find(low, "cabai", 1, true) or string.find(low, "chili", 1, true) or string.find(low, "pepper", 1, true) then
		return "Tanaman_Cabai"
	end
	if string.find(low, "jagung", 1, true) or string.find(low, "corn", 1, true) then
		return "Tanaman_Jagung"
	end
	if string.find(low, "kubis", 1, true) or string.find(low, "cabbage", 1, true) or string.find(low, "sawi", 1, true) or string.find(low, "lettuce", 1, true) or string.find(low, "kol", 1, true) then
		return "Tanaman_Kubis"
	end
	if string.find(low, "padi", 1, true) or string.find(low, "rice", 1, true) or string.find(low, "wheat", 1, true) then
		return "Tanaman_Padi"
	end
	if string.find(low, "stroberi", 1, true) or string.find(low, "strawberr", 1, true) then
		return "Tanaman_Stroberi"
	end
	if string.find(low, "windmill", 1, true) or string.find(low, "kincir", 1, true) then
		return "KincirAngin"
	end
	if string.find(low, "fountain", 1, true) or string.find(low, "airmancur", 1, true) or string.find(low, "mancur", 1, true) then
		return "AirMancur"
	end
	if string.find(low, "well", 1, true) or string.find(low, "sumur", 1, true) then
		return "SumurDesa"
	end
	if string.find(low, "boulder", 1, true) or string.find(low, "rock", 1, true) or string.find(low, "batu", 1, true) then
		return "BatuAlam"
	end
	if string.find(low, "bush", 1, true) or string.find(low, "shrub", 1, true) or string.find(low, "fern", 1, true) or string.find(low, "semak", 1, true) then
		return "SemakHutan"
	end
	if string.find(low, "barrel", 1, true) or string.find(low, "tong", 1, true) then
		return "TongKayu"
	end
	if string.find(low, "crate", 1, true) or string.find(low, "peti", 1, true) then
		return "PetiKayu"
	end
	if string.find(low, "wheelbarrow", 1, true) or string.find(low, "cart", 1, true) or string.find(low, "wagon", 1, true) or string.find(low, "gerobak", 1, true) then
		return "GerobakKayu"
	end
	if string.find(low, "bench", 1, true) or string.find(low, "bangku", 1, true) then
		return "BangkuTaman"
	end
	if string.find(low, "cow", 1, true) or string.find(low, "sapi", 1, true) or string.find(low, "bull", 1, true) or string.find(low, "cattle", 1, true) then
		return "TernakSapi"
	end
	if string.find(low, "sheep", 1, true) or string.find(low, "domba", 1, true) then
		return "TernakDomba"
	end
	if string.find(low, "goat", 1, true) or string.find(low, "kambing", 1, true) then
		return "TernakKambing"
	end
	if string.find(low, "hen", 1, true) or string.find(low, "chick", 1, true) or string.find(low, "ayamkampung", 1, true) then
		return "TernakAyam"
	end
	if string.find(low, "bridge", 1, true) or string.find(low, "jembatan", 1, true) then
		return "Jembatan"
	end
	if string.find(low, "glove", 1, true) or string.find(low, "sarung", 1, true) or string.find(low, "gauntlet", 1, true) then
		return "SarungTangan"
	end
	if string.find(low, "plant", 1, true) or string.find(low, "crop", 1, true) or string.find(low, "tanaman", 1, true) then
		return "Tanaman_Tomat"
	end
	return nil
end

local function wrapAsModel(inst: Instance, name: string): Model?
	if inst:IsA("Model") then
		inst.Name = name
		return inst
	elseif inst:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = name
		inst.Parent = m
		m.PrimaryPart = inst
		return m
	end
	return nil
end

-- Serap model 3D yang sempat ditaruh di Workspace atau langsung di ServerStorage ke ServerStorage/CustomAssets!
function CustomAssetService.HarvestWorkspaceAssets()
	if harvestedOnce then
		return
	end
	harvestedOnce = true

	local folder = ensureFolder()
	local scanSources: { { Parent: Instance, SkipProtected: boolean } } = {
		{ Parent = Workspace, SkipProtected = true },
		{ Parent = ServerStorage, SkipProtected = false },
	}
	for _, src in ipairs(scanSources) do
		for _, child in ipairs(src.Parent:GetChildren()) do
			if child == folder then
				continue
			end
			if src.SkipProtected and (PROTECTED_WORKSPACE_NAMES[child.Name] or isPlayerCharacter(child)) then
				continue
			end
			if child:IsA("Model") or child:IsA("BasePart") or child:IsA("Folder") then
				local slot = classifyWorkspaceModel(child.Name)
				-- Deteksi juga model generik bernama "Model" yang berisi MeshPart pohon/daun/TANIRO
				if not slot and (child:IsA("Model") or child:IsA("Folder")) then
					for _, d in ipairs(child:GetDescendants()) do
						local subSlot = classifyWorkspaceModel(d.Name)
						if subSlot == "TANIRO" then
							slot = "TANIRO"
							break
						end
						local dLow = string.lower(d.Name)
						if string.find(dLow, "leaf", 1, true) or string.find(dLow, "leaves", 1, true) or string.find(dLow, "bark", 1, true) or string.find(dLow, "trunk", 1, true) or string.find(dLow, "tree", 1, true) then
							slot = "Pohon"
							break
						end
					end
				end

				if slot then
					local targetName = slot
					local idx = 1
					while folder:FindFirstChild(targetName) do
						idx += 1
						targetName = slot .. "_" .. tostring(idx)
					end
					local wrapped = wrapAsModel(child, targetName)
					if wrapped then
						wrapped.Parent = folder
						templateCache[slot] = nil
						print("[CustomAssetService] Menyerap aset 3D '" .. child.Name .. "' ke slot '" .. targetName .. "'!")
					else
						child.Parent = folder
					end
				elseif src.SkipProtected and child:IsA("Folder") and #child:GetChildren() == 0 then
					child:Destroy()
				end
			end
		end
	end
end

local function collectFolderVariants(folder: Folder, slot: string): { Model }
	local list: { Model } = {}
	local prefix = slot .. "_"
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			if child.Name == slot or string.sub(child.Name, 1, #prefix) == prefix then
				table.insert(list, child)
			elseif classifyWorkspaceModel(child.Name) == slot then
				table.insert(list, child)
			end
		end
	end
	return list
end

local function findInFolder(slot: string): { Model }?
	local folder = ensureFolder()
	local direct = collectFolderVariants(folder, slot)
	if #direct > 0 then
		return direct
	end
	-- Fallback: jika slot PohonCemara kosong tapi Pohon ada (atau sebaliknya)
	if slot == "PohonCemara" then
		local alt = collectFolderVariants(folder, "Pohon")
		if #alt > 0 then
			return alt
		end
	elseif slot == "Pohon" then
		local alt = collectFolderVariants(folder, "PohonCemara")
		if #alt > 0 then
			return alt
		end
	end
	return nil
end

local function loadFromAssetId(slot: string): Model?
	local ids: any = AssetSlotConfig.AssetIds
	local raw = ids[slot]
	if raw == nil or tostring(raw) == "" then
		return nil
	end
	local idNumber = tonumber(string.match(tostring(raw), "%d+"))
	if not idNumber then
		return nil
	end
	local ok, container = pcall(function()
		return InsertService:LoadAsset(idNumber)
	end)
	if not ok or not container then
		warn("[CustomAssetService] Gagal memuat Asset ID untuk slot '" .. slot .. "': " .. tostring(container))
		return nil
	end
	local box = container :: Model
	local inner = box:FindFirstChildWhichIsA("Model")
	if inner then
		inner.Parent = nil
		box:Destroy()
		return inner
	end
	return box
end

local function getTemplate(slot: string): Model?
	local cached = templateCache[slot]
	if cached == false then
		return nil
	end
	if type(cached) == "table" then
		local list = cached :: { Model }
		if #list > 0 then
			variantCounter += 1
			return list[((variantCounter - 1) % #list) + 1]
		end
		return nil
	end
	local folderList = findInFolder(slot)
	if folderList and #folderList > 0 then
		templateCache[slot] = folderList
		variantCounter += 1
		return folderList[((variantCounter - 1) % #folderList) + 1]
	end
	local fromId = loadFromAssetId(slot)
	if fromId then
		templateCache[slot] = { fromId }
		return fromId
	end
	templateCache[slot] = false
	return nil
end

-- Sanitasi penuh: hapus script liar, Anchored = true, dan MATIKAN CanCollide pada semua foliage/mesh
-- agar 0% TEMBOK TRANSPARAN dari bounding-box MeshPart!
local function sanitize(clone: Model, disableAllCollisions: boolean)
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ProximityPrompt") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CastShadow = false
			if disableAllCollisions then
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
	end
end

-- === OTOMATIS MEMUAT POHON 3D REALISTIS RESMI ROBLOX (TANPA GUNDUKAN TANAH MELAYANG & TANPA POHON MATI!) ===
-- Prioritas 1: Official Roblox Synty Nature Pack (6933438443 — batang pohon lurus bersih tanpa gundukan tanah melayang!)
-- Prioritas 2: Official Roblox Forest Pack (6432306802 — khusus pohon Cemara/Conifer berbatang bersih!)
local OFFICIAL_FOREST_PACK_IDS = { 6933438443, 6432306802 }
local autoLoadedTreesOnce = false
local MAX_TREE_VARIANTS = 10 -- per jenis (cemara / daun lebar); makin banyak makin beragam hutannya

-- Dua model dengan mesh & perbandingan tinggi-lebar yang sama dianggap kembar, jadi cukup diambil satu
local function treeSignature(model: Model): string
	local size = model:GetExtentsSize()
	local ids = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") then
			table.insert(ids, d.MeshId)
		end
	end
	table.sort(ids)
	return string.format("%.1f|", size.Y / math.max(size.X, size.Z, 0.1)) .. table.concat(ids, "|")
end

local NON_TREE_KEYWORDS = {
	"rock", "boulder", "stone", "cliff", "pebble", "bush", "shrub", "fern",
	"grass", "weed", "flower", "mushroom", "log", "stump", "branch", "stick",
	"twig", "ground", "terrain", "pile", "debris", "moss", "clover", "reed",
	"dead", "dying", "bare", "wither", "dry", "burnt", "fallen", "root",
	"mound", "dirt", "soil", "mud", "swamp", "mangrove", "sapling", "seedling",
	"vine", "ivy", "cluster", "group", "scene", "winter", "snow", "hedge",
	"willow", "banyan", "hollow", "gnarled", "twisted", "spooky", "arch",
}

local STRIP_PART_KEYWORDS = {
	"dirt", "mound", "ground", "soil", "terrain", "base", "grass", "rock",
	"stone", "pebble", "shadow", "plane", "plate", "skirt", "root", "decal",
}

local CONIFER_KEYWORDS = {
	"pine", "redwood", "fir", "spruce", "conifer", "cedar", "cypress", "evergreen", "alptree",
}

local BROADLEAF_KEYWORDS = {
	"tree", "oak", "birch", "beech", "maple", "aspen", "elm", "poplar", "ash",
}

local function containsAny(str: string, words: { string }): boolean
	for _, w in ipairs(words) do
		if string.find(str, w, 1, true) then
			return true
		end
	end
	return false
end

local function getPartWorldBounds(p: BasePart): (number, number, number, number, number, number)
	local cf = p.CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	local hx, hy, hz = p.Size.X * 0.5, p.Size.Y * 0.5, p.Size.Z * 0.5
	local wx = math.abs(r00) * hx + math.abs(r01) * hy + math.abs(r02) * hz
	local wy = math.abs(r10) * hx + math.abs(r11) * hy + math.abs(r12) * hz
	local wz = math.abs(r20) * hx + math.abs(r21) * hy + math.abs(r22) * hz
	return x - wx, x + wx, y - wy, y + wy, z - wz, z + wz
end

local function computeModelWorldBounds(model: Model): (boolean, number, number, number, number, number, number)
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	local found = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "SlimTrunkCollider" and d.Name ~= "RootAnchorTrunk" then
			local x0, x1, y0, y1, z0, z1 = getPartWorldBounds(d)
			if x0 < minX then
				minX = x0
			end
			if x1 > maxX then
				maxX = x1
			end
			if y0 < minY then
				minY = y0
			end
			if y1 > maxY then
				maxY = y1
			end
			if z0 < minZ then
				minZ = z0
			end
			if z1 > maxZ then
				maxZ = z1
			end
			found = true
		end
	end
	return found, minX, maxX, minY, maxY, minZ, maxZ
end

-- Bersihkan piringan tanah/lumut/akar liar pada dasar model pohon & tolak model pohon yang memiliki gundukan tanah menyatu!
local function cleanAndValidateTreeModel(model: Model, packId: number, isConifer: boolean): boolean
	-- Pada Forest Pack 6432306802, pohon broadleaf memiliki mesh gundukan tanah coklat & akar menggantung yang menyatu -> tolak broadleaf dari pack ini!
	if packId == 6432306802 and not isConifer then
		return false
	end

	-- 1. Hapus sub-part tanah/akar/batu dasar bila terpisah
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local lowP = string.lower(d.Name)
			if containsAny(lowP, STRIP_PART_KEYWORDS) then
				d:Destroy()
			end
		end
	end

	local okB, minX, maxX, minY, maxY, minZ, maxZ = computeModelWorldBounds(model)
	if not okB then
		return false
	end
	local totalH = maxY - minY
	local totalW = math.max(maxX - minX, maxZ - minZ)
	if totalH < 9.5 or totalH > 190 or totalW < 2.5 or totalW > 105 then
		return false
	end
	-- Proporsi pohon tegak sejati (bukan semak pendek atau kluster melebar)
	if totalH < totalW * 0.92 then
		return false
	end

	local remainingParts: { BasePart } = {}
	local hasLushFoliage = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(remainingParts, d)
			local lp = string.lower(d.Name)
			local col = d.Color
			if
				string.find(lp, "leaf", 1, true)
				or string.find(lp, "leaves", 1, true)
				or string.find(lp, "foliage", 1, true)
				or string.find(lp, "needle", 1, true)
				or string.find(lp, "crown", 1, true)
				or string.find(lp, "canopy", 1, true)
				or (col.G > col.R * 1.04 and col.G > col.B * 1.04)
			then
				hasLushFoliage = true
			end
		end
	end
	if #remainingParts == 0 then
		return false
	end

	-- Cek apakah ada part non-daun di bagian bawah pohon yang melebar seperti piringan/gundukan tanah (seperti gambar 3!)
	for _, p in ipairs(remainingParts) do
		local lp = string.lower(p.Name)
		local col = p.Color
		local isGreen = (col.G > col.R * 1.05 and col.G > col.B * 1.05)
			or string.find(lp, "leaf", 1, true) ~= nil
			or string.find(lp, "leaves", 1, true) ~= nil
			or string.find(lp, "foliage", 1, true) ~= nil
		local x0, x1, y0, y1, z0, z1 = getPartWorldBounds(p)
		local hSpan = math.max(x1 - x0, z1 - z0)
		local vSpan = y1 - y0

		if not isGreen then
			-- Jika part batang menyatu dengan gundukan tanah lebar di bawah (lebar batang > 32% tinggi pohon), tolak model ini!
			if hSpan > math.max(5.2, totalH * 0.30) then
				return false
			end
			-- Jika part dasar pipih & lebar di 35% bawah pohon, hapus/tolak!
			if y1 <= (minY + totalH * 0.38) and hSpan > 3.6 and hSpan > vSpan * 1.1 then
				if #remainingParts > 1 then
					p:Destroy()
				else
					return false
				end
			end
		end
		local _ = y0
	end

	-- Jika model multi-part tidak punya dedaunan hijau sama sekali (pohon kering/mati), tolak!
	if #remainingParts >= 2 and not hasLushFoliage then
		local hasSA = model:FindFirstChildWhichIsA("SurfaceAppearance", true) ~= nil
		if not hasSA then
			return false
		end
	end

	local okAfter = computeModelWorldBounds(model)
	return okAfter
end

local function autoLoadOfficialForestTrees()
	if autoLoadedTreesOnce then
		return
	end
	autoLoadedTreesOnce = true

	local folder = ensureFolder()
	local needTrees = #collectFolderVariants(folder, "Pohon") == 0 or #collectFolderVariants(folder, "PohonCemara") == 0

	-- Muat SEMUA paket resmi @Roblox secara PARALEL (termasuk Synty Nature/Farm/Props/City + Animals jika tersedia!) dengan batas waktu 4 detik!
	local packIdsToLoad: { number } = { 6933438443, 6432306802, 6933790012, 6933556508 }
	local loadedPacks: { [number]: Instance } = {}
	local pending = #packIdsToLoad

	for _, pid in ipairs(packIdsToLoad) do
		task.spawn(function()
			local ok, container = pcall(function()
				return InsertService:LoadAsset(pid)
			end)
			if ok and container then
				loadedPacks[pid] = container
			end
			pending -= 1
		end)
	end

	local waitStart = os.clock()
	while pending > 0 and (os.clock() - waitStart) < 4.0 do
		task.wait(0.05)
	end

	local pineAdded = #collectFolderVariants(folder, "PohonCemara")
	local oakAdded = #collectFolderVariants(folder, "Pohon")

	local seenTrees: { [string]: boolean } = {}
	if needTrees then
		for _, packId in ipairs(OFFICIAL_FOREST_PACK_IDS) do
			if pineAdded >= MAX_TREE_VARIANTS and oakAdded >= MAX_TREE_VARIANTS then
				break
			end
			local packContainer = loadedPacks[packId]
			if packContainer then
				local candidates: { Model } = {}

				for _, inst in ipairs(packContainer:GetDescendants()) do
					if inst:IsA("Model") and inst ~= packContainer then
						local lowName = string.lower(inst.Name)
						local parentLow = if inst.Parent then string.lower(inst.Parent.Name) else ""
						if not containsAny(lowName, NON_TREE_KEYWORDS) and not containsAny(parentLow, NON_TREE_KEYWORDS) then
							local looksLikeTreeName = containsAny(lowName, CONIFER_KEYWORDS)
								or containsAny(lowName, BROADLEAF_KEYWORDS)
								or string.find(parentLow, "tree", 1, true) ~= nil
							if looksLikeTreeName then
								local meshCount = 0
								local partCount = 0
								local subModelWithMesh = 0
								for _, ch in ipairs(inst:GetChildren()) do
									if ch:IsA("Model") and ch:FindFirstChildWhichIsA("MeshPart", true) then
										subModelWithMesh += 1
									end
								end
								for _, d in ipairs(inst:GetDescendants()) do
									if d:IsA("BasePart") then
										partCount += 1
										if d:IsA("MeshPart") then
											meshCount += 1
										end
									end
								end
								if subModelWithMesh <= 1 and meshCount >= 1 and partCount >= 1 and partCount <= 24 then
									table.insert(candidates, inst)
								end
							end
						end
					end
				end

				for _, cand in ipairs(candidates) do
					local low = string.lower(cand.Name)
					local isConifer = containsAny(low, CONIFER_KEYWORDS)
					local needThis = (isConifer and pineAdded < MAX_TREE_VARIANTS) or ((not isConifer) and oakAdded < MAX_TREE_VARIANTS)
					if needThis then
						local extracted = cand:Clone()
						sanitize(extracted, true)
						local signature = treeSignature(extracted)
						if not seenTrees[signature] and cleanAndValidateTreeModel(extracted, packId, isConifer) then
							seenTrees[signature] = true
							local slotName = if isConifer then "PohonCemara" else "Pohon"
							local targetName = slotName
							local idx = 1
							while folder:FindFirstChild(targetName) do
								idx += 1
								targetName = slotName .. "_" .. tostring(idx)
							end
							extracted.Name = targetName
							extracted.Parent = folder
							if isConifer then
								pineAdded += 1
							else
								oakAdded += 1
							end
						else
							extracted:Destroy()
						end
					end
				end
			end
		end

		if (pineAdded + oakAdded) > 0 then
			templateCache["Pohon"] = nil
			templateCache["PohonCemara"] = nil
			print(
				string.format(
					"[CustomAssetService] Pohon 3D bersih siap dipakai (Cemara=%d, Daun Lebar=%d, 0%% akar melayang)!",
					pineAdded,
					oakAdded
				)
			)
		end
	end

	-- Ekstrak aset 3D realistis tambahan dari pack yang SUDAH dimuat di atas (0 panggilan LoadAsset tambahan!)
	local propSpecs: { { PackId: number, Rules: { { Slot: string, Limit: number, MinY: number, MaxY: number, MaxHoriz: number, Match: { string }, Reject: { string } } } } } = {
		{
			PackId = 6933438443,
			Rules = {
				{
					Slot = "BatuAlam",
					Limit = 4,
					MinY = 1.4,
					MaxY = 14.0,
					MaxHoriz = 18.0,
					Match = { "rock", "boulder" },
					Reject = { "wall", "cliff", "arch", "pillar", "bridge", "tile", "ground", "path", "cluster", "group", "pebble", "grass" },
				},
				{
					Slot = "SemakHutan",
					Limit = 4,
					MinY = 1.1,
					MaxY = 7.5,
					MaxHoriz = 11.0,
					Match = { "bush", "shrub", "fern" },
					Reject = { "dead", "dry", "winter", "snow", "tree", "wall", "hedge", "cluster", "group" },
				},
			},
		},
		{
			PackId = 6933790012,
			Rules = {
				{
					Slot = "TongKayu",
					Limit = 3,
					MinY = 1.6,
					MaxY = 6.5,
					MaxHoriz = 6.5,
					Match = { "barrel" },
					Reject = { "broken", "smash", "half", "pile", "group", "cluster", "lid", "piece" },
				},
				{
					Slot = "PetiKayu",
					Limit = 3,
					MinY = 1.3,
					MaxY = 6.0,
					MaxHoriz = 7.0,
					Match = { "crate" },
					Reject = { "broken", "smash", "pile", "group", "cluster", "lid", "piece" },
				},
				{
					Slot = "GerobakKayu",
					Limit = 2,
					MinY = 1.5,
					MaxY = 9.0,
					MaxHoriz = 14.0,
					Match = { "cart", "wagon", "wheelbarrow" },
					Reject = { "broken", "smash", "wheel", "piece", "wreck" },
				},
			},
		},
		{
			PackId = 6933556508,
			Rules = {
				-- BangkuTaman memakai model 3D besi tempa & kayu jati presisi tinggi buatan sendiri (0% bangku miring/tenggelam!)
				{
					Slot = "AirMancur",
					Limit = 1,
					MinY = 2.5,
					MaxY = 18.0,
					MaxHoriz = 22.0,
					Match = { "fountain" },
					Reject = { "drink", "soda", "broken", "wall" },
				},
			},
		},
		{
			PackId = 6933790012,
			Rules = {
				{
					Slot = "SumurDesa",
					Limit = 1,
					MinY = 2.5,
					MaxY = 14.0,
					MaxHoriz = 12.0,
					Match = { "well" },
					Reject = { "broken", "ruin", "wall", "floor", "stair" },
				},
			},
		},
	}

	for _, pGroup in ipairs(propSpecs) do
		local packObj = loadedPacks[pGroup.PackId]
		if packObj then
			for _, inst in ipairs(packObj:GetDescendants()) do
				if (inst:IsA("Model") or inst:IsA("MeshPart")) and inst ~= packObj then
					if inst:IsA("MeshPart") and inst.Parent and inst.Parent:IsA("Model") and inst.Parent ~= packObj then
						continue
					end
					local lowN = string.lower(inst.Name)
					for _, rule in ipairs(pGroup.Rules) do
						if #collectFolderVariants(folder, rule.Slot) < rule.Limit then
							if containsAny(lowN, rule.Match) and not containsAny(lowN, rule.Reject) then
								local cloneInst = inst:Clone()
								local wrapped = wrapAsModel(cloneInst, rule.Slot)
								if wrapped then
									sanitize(wrapped, true)
									local okB, x0, x1, y0, y1, z0, z1 = computeModelWorldBounds(wrapped)
									local h = if okB then (y1 - y0) else 0
									local w = if okB then math.max(x1 - x0, z1 - z0) else 0
									if okB and h >= rule.MinY and h <= rule.MaxY and w <= rule.MaxHoriz then
										local targetName = rule.Slot
										local idx = 1
										while folder:FindFirstChild(targetName) do
											idx += 1
											targetName = rule.Slot .. "_" .. tostring(idx)
										end
										wrapped.Name = targetName
										wrapped.Parent = folder
										templateCache[rule.Slot] = nil
									else
										wrapped:Destroy()
									end
								else
									cloneInst:Destroy()
								end
							end
						end
					end
				end
			end
		end
	end

	-- Bersihkan seluruh container sementara
	for _, packObj in pairs(loadedPacks) do
		if packObj and packObj.Parent == nil then
			pcall(function()
				packObj:Destroy()
			end)
		end
	end
end

function CustomAssetService.PreloadAssets()
	ensureFolder()
	if not AssetSlotConfig.Enabled then
		return
	end
	autoLoadOfficialForestTrees()
end

function CustomAssetService.HasSlot(slot: string): boolean
	if not AssetSlotConfig.Enabled then
		return false
	end
	return getTemplate(slot) ~= nil
end

function CustomAssetService.CloneSlot(slot: string, targetHeight: number?, disableCollisions: boolean?): Model?
	if not AssetSlotConfig.Enabled then
		return nil
	end
	local template = getTemplate(slot)
	if not template then
		return nil
	end
	local clone = template:Clone()
	sanitize(clone, if disableCollisions ~= nil then disableCollisions else true)
	if targetHeight and targetHeight > 0.1 then
		local okBounds, _x0, _x1, y0, y1, _z0, _z1 = computeModelWorldBounds(clone)
		local curH = if okBounds then (y1 - y0) else clone:GetExtentsSize().Y
		if curH > 0.001 then
			local factor = math.clamp(targetHeight / curH, 0.02, 120)
			local okScale = pcall(function()
				clone:ScaleTo(clone:GetScale() * factor)
			end)
			if not okScale then
				-- Fallback skala langsung jika ScaleTo gagal pada MeshPart tunggal
				for _, d in ipairs(clone:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Size = d.Size * factor
					end
				end
			end
		end
	end
	return clone
end

-- === BENTUK BATANG POHON UNTUK TABRAKAN ===
-- Letak & kemiringan batang diukur langsung dari mesh aslinya, sekali per jenis pohon. Hasilnya dipakai
-- untuk memasang tabung tabrakan yang mengikuti batang (termasuk batang miring), tanpa ikut memagari daun.
type TrunkSlice = { Pos: Vector3, Radius: number } -- relatif terhadap pivot model pada skala asli
local trunkCache: { [Model]: { TrunkSlice } } = {}

local function isLeafPart(p: BasePart): boolean
	local low = string.lower(p.Name)
	if containsAny(low, { "leaf", "leaves", "foliage", "needle", "crown", "canopy" }) then
		return true
	elseif containsAny(low, { "trunk", "bark", "branch", "wood", "stem", "log" }) then
		return false
	end
	local c = p.Color
	return c.G > c.R * 1.04 and c.G > c.B * 1.04
end

local function measureTrunk(template: Model): { TrunkSlice }
	local cached = trunkCache[template]
	if cached then
		return cached
	end
	local slices: { TrunkSlice } = {}
	trunkCache[template] = slices
	local temp = template:Clone()
	sanitize(temp, true)
	temp.Parent = Workspace
	local ok, err = pcall(function()
		local origin = Vector3.new(0, 1500, 6000) -- jauh di luar peta
		temp:PivotTo(CFrame.new(origin))
		local found, minX, maxX, minY, maxY, minZ, maxZ = computeModelWorldBounds(temp)
		if not found then
			return
		end
		local wood: { BasePart }, all: { BasePart } = {}, {}
		for _, d in ipairs(temp:GetDescendants()) do
			if d:IsA("BasePart") then
				table.insert(all, d)
				if not isLeafPart(d) then
					table.insert(wood, d)
				end
			end
		end
		-- Bentuk tabrakan bawaan mesh pohon biasanya kotak kasar; buat salinan yang mengikuti lekuk aslinya
		local query: { Instance } = {}
		for _, p in ipairs(if #wood > 0 then wood else all) do
			local precise: any = nil
			if p:IsA("MeshPart") and p.MeshId ~= "" then
				pcall(function()
					local copy = (AssetService :: any):CreateMeshPartAsync((Content :: any).fromUri(p.MeshId), {
						CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
					})
					copy.Size = p.Size
					copy.CFrame = p.CFrame
					copy.Anchored = true
					copy.CanCollide = false
					copy.Parent = temp
					precise = copy
				end)
			end
			local target = precise or p
			target.CanQuery = true
			table.insert(query, target)
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = query

		local height = maxY - minY
		local width = math.max(maxX - minX, maxZ - minZ)
		local step = math.clamp(width / 110, 0.05, 0.4)
		-- Sapuan sejajar sumbu: batang = deretan garis berurutan yang tertumbuk dari dua sisi
		local function scan(y: number, alongX: boolean, near: Vector3?): (Vector3?, number)
			local lo, hi = if alongX then minZ else minX, if alongX then maxZ else maxX
			local from, to = (if alongX then minX else minZ) - 2, (if alongX then maxX else maxZ) + 2
			local best: Vector3?, bestRadius, bestScore = nil, 0, math.huge
			local count, sumMid, sumWidth, firstAt = 0, 0, 0, 0
			local function close(lastAt: number)
				if count == 0 then
					return
				end
				local mid, half = sumMid / count, sumWidth / count / 2
				local across = (firstAt + lastAt) / 2
				local center = if alongX then Vector3.new(mid, y, across) else Vector3.new(across, y, mid)
				local radius = math.min((lastAt - firstAt + step) / 2, half * 1.27)
				local score = if near
					then (Vector3.new(center.X, 0, center.Z) - Vector3.new(near.X, 0, near.Z)).Magnitude
					else -radius
				if radius > height * 0.006 and radius < width * 0.3 and score < bestScore then
					best, bestRadius, bestScore = center, radius, score
				end
				count, sumMid, sumWidth = 0, 0, 0
			end
			for at = lo, hi, step do
				local a = if alongX then Vector3.new(from, y, at) else Vector3.new(at, y, from)
				local b = if alongX then Vector3.new(to, y, at) else Vector3.new(at, y, to)
				local hitA = Workspace:Raycast(a, b - a, params)
				local hitB = if hitA then Workspace:Raycast(b, a - b, params) else nil
				if hitA and hitB then
					local pa = if alongX then hitA.Position.X else hitA.Position.Z
					local pb = if alongX then hitB.Position.X else hitB.Position.Z
					if count == 0 then
						firstAt = at
					end
					count += 1
					sumMid += (pa + pb) / 2
					sumWidth += math.abs(pb - pa)
				else
					close(at - step)
				end
			end
			close(hi)
			return best, bestRadius
		end

		local last: Vector3? = nil
		for _, fraction in ipairs({ 0.13, 0.2, 0.28, 0.37, 0.46 }) do
			local y = minY + height * fraction
			local c1, r1 = scan(y, true, last)
			if c1 then
				local c2, r2 = scan(y, false, c1)
				local center, radius = c1, r1
				if c2 and (c2 - c1).Magnitude < math.max(r1, r2) * 1.5 then
					center, radius = (c1 + c2) / 2, math.min(r1, r2)
				end
				-- Batang asli tidak melompat jauh antarketinggian; bila melompat, itu dahan atau daun
				if last and (Vector3.new(center.X, 0, center.Z) - Vector3.new(last.X, 0, last.Z)).Magnitude > height * 0.09 + radius then
					break
				end
				last = center
				table.insert(slices, { Pos = center - origin, Radius = radius })
			elseif last then
				break
			end
		end
	end)
	temp:Destroy()
	if not ok then
		warn("[CustomAssetService] Batang pohon " .. template.Name .. " tidak terukur: " .. tostring(err))
	end
	return slices
end

local function addTrunkCollider(parent: Instance, from: Vector3, to: Vector3, radius: number)
	local col = Instance.new("Part")
	col.Name = "SlimTrunkCollider"
	col.Shape = Enum.PartType.Cylinder
	col.Size = Vector3.new((to - from).Magnitude + radius * 0.6, radius * 2, radius * 2)
	col.CFrame = CFrame.lookAt((from + to) / 2, to, Vector3.xAxis) * CFrame.Angles(0, math.rad(90), 0)
	col.Anchored = true
	col.CanCollide = true
	col.CanQuery = true
	col.CanTouch = false
	col.Transparency = 1
	col.CastShadow = false
	col.Parent = parent
end

-- Pilih model pohon yang belum dipakai pohon-pohon di sekitarnya, supaya tetangga tidak pernah kembar
local plantedTrees: { { X: number, Z: number, Template: Model } } = {}
local function pickTreeTemplate(slot: string, pos: Vector3): Model?
	local first = getTemplate(slot)
	local list = templateCache[slot]
	if not first or type(list) ~= "table" then
		return first
	end
	local pick: Model, farthest = first, -1
	for offset = 0, #list - 1 do
		local candidate = list[(#plantedTrees * 3 + offset) % #list + 1]
		local nearest = math.huge
		for index = #plantedTrees, math.max(1, #plantedTrees - 120), -1 do
			local tree = plantedTrees[index]
			if tree.Template == candidate then
				nearest = math.min(nearest, (tree.X - pos.X) ^ 2 + (tree.Z - pos.Z) ^ 2)
			end
		end
		if nearest > farthest then
			pick, farthest = candidate, nearest
		end
	end
	table.insert(plantedTrees, { X = pos.X, Z = pos.Z, Template = pick })
	return pick
end

-- Warna daun sedikit berbeda tiap pohon: ada yang lebih tua, lebih muda, atau agak kekuningan
local function tintTree(clone: Model, rng: Random)
	local shade = rng:NextNumber(0.8, 1.0)
	local warm = rng:NextNumber(0, 0.12)
	local tint = Color3.new(math.min(1, shade + warm * 0.6), shade, math.max(0.6, shade - warm))
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") and isLeafPart(d) then
			local surface = d:FindFirstChildOfClass("SurfaceAppearance")
			if surface then
				pcall(function()
					(surface :: any).Color = tint
				end)
			else
				d.Color = Color3.new(d.Color.R * tint.R, d.Color.G * tint.G, d.Color.B * tint.B)
			end
		end
	end
end

function CustomAssetService.Apply(root: Instance): number
	ensureFolder()
	if not AssetSlotConfig.Enabled then
		return 0
	end

	-- Otomatis muat pohon 3D PBR resmi Roblox bila belum ada model pohon custom di folder!
	autoLoadOfficialForestTrees()

	local targets: { Model } = {}
	for _, inst in ipairs(root:GetDescendants()) do
		if inst:IsA("Model") and inst:GetAttribute("AssetSlot") ~= nil then
			table.insert(targets, inst)
		end
	end

	-- Prioritaskan zona spawn pemain (Kebun Riset Z > 1500) lebih dulu agar pohon di depan mata langsung terpasang!
	table.sort(targets, function(a, b)
		local cfA = a:GetAttribute("SlotCFrame")
		local cfB = b:GetAttribute("SlotCFrame")
		local zA = if typeof(cfA) == "CFrame" then cfA.Position.Z else 0
		local zB = if typeof(cfB) == "CFrame" then cfB.Position.Z else 0
		return zA > zB
	end)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { Workspace.Terrain }
	rayParams.IgnoreWater = true

	local replaced = 0
	for tIdx, original in ipairs(targets) do
		if tIdx % 20 == 0 then
			task.wait()
		end
		if not original.Parent then
			continue
		end
		local slot = tostring(original:GetAttribute("AssetSlot"))
		local cf = original:GetAttribute("SlotCFrame")
		local template = if (slot == "Pohon" or slot == "PohonCemara") and typeof(cf) == "CFrame" then pickTreeTemplate(slot, cf.Position) else getTemplate(slot)
		if template and typeof(cf) == "CFrame" then
			local isTree = (slot == "Pohon" or slot == "PohonCemara")
			local isBushOnly = (slot == "SemakHutan")
			local clone = template:Clone()
			local rng = Random.new(replaced * 7919 + 17)
			-- Pohon & semak: matikan CanCollide pada daun agar 0% tembok transparan; batu/tong/peti tetap solid (0% tembus!)
			sanitize(clone, isTree or isBushOnly)

			pcall(function()
				local sizeAttr = original:GetAttribute("SlotSize")
				if typeof(sizeAttr) == "Vector3" then
					local ext = clone:GetExtentsSize()
					if slot == "Jembatan" then
						local curSpan = math.max(ext.X, ext.Z)
						if curSpan > 0.1 then
							clone:ScaleTo(sizeAttr.Z / curSpan)
							if ext.X > ext.Z then
								cf = cf * CFrame.Angles(0, math.rad(90), 0)
							end
						end
					elseif ext.Y > 0.1 then
						local heightBoost = if isTree then rng:NextNumber(0.95, 1.5) else 1.0
						clone:ScaleTo((sizeAttr.Y * heightBoost) / ext.Y)
					end
				end
			end)

			if isTree then
				-- Arah hadap acak, condong sedikit, dan warna daun sendiri-sendiri
				cf = cf * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-3, 3)))
				tintTree(clone, rng)
			end
			clone:PivotTo(cf)

			if isTree then
				-- 1. Hitung AABB World-Space SEJATI agar pangkal batang tepat di atas X,Z target!
				local okB, minX, maxX, minY, maxY, minZ, maxZ = computeModelWorldBounds(clone)
				if okB then
					local baseCutY = minY + (maxY - minY) * 0.25
					local bMinX, bMaxX = math.huge, -math.huge
					local bMinZ, bMaxZ = math.huge, -math.huge
					local foundBase = false
					for _, d in ipairs(clone:GetDescendants()) do
						if d:IsA("BasePart") then
							local x0, x1, y0, _y1, z0, z1 = getPartWorldBounds(d)
							if y0 <= baseCutY then
								if x0 < bMinX then
									bMinX = x0
								end
								if x1 > bMaxX then
									bMaxX = x1
								end
								if z0 < bMinZ then
									bMinZ = z0
								end
								if z1 > bMaxZ then
									bMaxZ = z1
								end
								foundBase = true
							end
						end
					end
					local trunkCenterX = if foundBase then (bMinX + bMaxX) * 0.5 else (minX + maxX) * 0.5
					local trunkCenterZ = if foundBase then (bMinZ + bMaxZ) * 0.5 else (minZ + maxZ) * 0.5
					-- Bila batangnya terukur, pakai letak batang sebenarnya (bukan tengah kotak pohon)
					local trunk = measureTrunk(template)
					local pivot = clone:GetPivot()
					local ratio = clone:GetScale() / math.max(template:GetScale(), 1e-4)
					if #trunk > 0 then
						local foot = pivot * (trunk[1].Pos * ratio)
						trunkCenterX, trunkCenterZ = foot.X, foot.Z
					end
					local shiftX = cf.Position.X - trunkCenterX
					local shiftZ = cf.Position.Z - trunkCenterZ

					-- 2. Raycast permukaan tanah (1x untuk tanah datar, 5x bila di lereng bukit -> 5x lebih ringan!)
					local minGroundY = cf.Position.Y
					local centerHit = Workspace:Raycast(
						Vector3.new(cf.Position.X, 260, cf.Position.Z),
						Vector3.new(0, -320, 0),
						rayParams
					)
					if centerHit then
						minGroundY = centerHit.Position.Y
					end
					if math.abs(minGroundY) > 1.2 then
						local cornerOffsets = { { -2.0, 0 }, { 2.0, 0 }, { 0, -2.0 }, { 0, 2.0 } }
						for _, off in ipairs(cornerOffsets) do
							local hit = Workspace:Raycast(
								Vector3.new(cf.Position.X + off[1], 260, cf.Position.Z + off[2]),
								Vector3.new(0, -320, 0),
								rayParams
							)
							if hit and hit.Position.Y < minGroundY then
								minGroundY = hit.Position.Y
							end
						end
					end

					-- Benamkan pangkal akar secara proporsional (2.8..5.0 stud!) agar SELURUH lengkungan akar tertanam rapi & 0% akar melayang!
					local treeHeight = math.max(10, maxY - minY)
					local rootSink = math.clamp(treeHeight * 0.145, 2.8, 5.0)
					local shiftY = (minGroundY - rootSink) - minY
					clone:PivotTo(clone:GetPivot() + Vector3.new(shiftX, shiftY, shiftZ))

					-- === TABRAKAN BATANG: tabung mengikuti batang dari akar sampai jauh di atas kepala pemain ===
					clone.Parent = original.Parent
					pivot = clone:GetPivot()
					local ceilingY = minGroundY + 13
					local solid = 0
					for sIdx = 1, #trunk do
						local a = pivot * (trunk[sIdx].Pos * ratio)
						local radius = math.clamp(trunk[sIdx].Radius * ratio, 0.55, 3.4)
						if sIdx == 1 then
							-- Ruas paling bawah diteruskan sampai ke dalam tanah
							addTrunkCollider(clone, Vector3.new(a.X, minGroundY - 1.5, a.Z), a + Vector3.new(0, 0.05, 0), radius)
							solid += 1
						end
						local nextSlice = trunk[sIdx + 1]
						if a.Y > ceilingY then
							break
						end
						local b = if nextSlice then pivot * (nextSlice.Pos * ratio) else Vector3.new(a.X, math.max(ceilingY, a.Y + 1), a.Z)
						addTrunkCollider(clone, a, b, radius)
						solid += 1
					end
					if solid == 0 then
						-- Cadangan: batang tidak terukur, pasang tabung lurus di titik tanam
						addTrunkCollider(
							clone,
							Vector3.new(cf.Position.X, minGroundY - 1.5, cf.Position.Z),
							Vector3.new(cf.Position.X, ceilingY, cf.Position.Z),
							math.clamp(treeHeight * 0.028, 0.8, 1.6)
						)
					end
				end
			else
				if slot == "BatuAlam" or slot == "SemakHutan" then
					cf = cf * CFrame.Angles(0, math.rad((replaced * 59) % 360), 0)
					clone:PivotTo(cf)
				end
				local okProp, _x0, _x1, propMinY, _y1, _z0, _z1 = computeModelWorldBounds(clone)
				local sink = if slot == "BatuAlam"
					then 0.42
					elseif slot == "SemakHutan" then 0.22
					elseif slot == "BangkuTaman" then -0.08
					else 0.02
				if okProp then
					clone:PivotTo(clone:GetPivot() + Vector3.new(0, cf.Position.Y - propMinY - sink, 0))
				else
					local boxCF, boxSize = clone:GetBoundingBox()
					local bottomY = boxCF.Position.Y - boxSize.Y / 2
					clone:PivotTo(clone:GetPivot() + Vector3.new(0, cf.Position.Y - bottomY - sink, 0))
				end
				-- Khusus BangkuTaman: pastikan bisa diduduki & kaki tidak pernah tenggelam di lantai batu alun-alun!
				if slot == "BangkuTaman" then
					local seat = Instance.new("Seat")
					seat.Name = "BenchSeat"
					seat.Size = Vector3.new(5.6, 0.35, 1.9)
					seat.Transparency = 1
					seat.CanCollide = false
					seat.Anchored = true
					seat.CFrame = cf * CFrame.new(0, 2.7, -0.3)
					seat.Parent = clone
				end
			end

			clone.Name = original.Name
			clone.Parent = original.Parent
			original:Destroy()
			replaced += 1
		end
	end

	if replaced > 0 then
		print("[CustomAssetService] " .. tostring(replaced) .. " objek diganti dengan model 3D custom (0% tembok transparan).")
	end
	return replaced
end

return CustomAssetService
