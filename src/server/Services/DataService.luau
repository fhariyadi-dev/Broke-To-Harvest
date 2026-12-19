--!strict
-- ServerScriptService/Services/DataService.luau
-- Manajemen data pemain (uang, energi, inventaris, area terbuka, quest, statistik)
-- dengan DataStoreService + fallback aman untuk pengujian lokal di Roblox Studio.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local DataService = {}

local DATASTORE_NAME = "DesaHarmoni_PKM_SemiFantasy_v3"
local store: DataStore? = nil

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		store = result
	end
end

local profiles: { [number]: any } = {}
local remotesFolder: Folder? = nil

local function deepCopy(tbl: any): any
	if type(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function createDefaultProfile()
	return {
		Money = 300,
		Energy = 100,
		MaxEnergy = 100,
		Day = 1,
		HasWatchedIntro = false,
		HasCompletedEnding = false,
		HasGloves = false,
		QuizBestScore = 0,
		HasClaimedQuizReward = false,
		Upgrades = {
			Cangkul = false,
			Penyiram = false,
		},
		ActiveQuestIndex = 1,
		Seeds = {
			Tomat = 1, -- Bonus 1 bibit awal titipan TANIRO
		},
		Items = {
			PupukOrganik = 1,
			AirMineral = 1,
		},
		Harvests = {},
		PremiumHarvests = {},
		UnlockedAreas = {
			KebunUtama = true,
			KebunTerbengkalai = false,
			AreaEkspansi = false,
		},
		Stats = {
			MetTaniro = 0,
			HutCleaned = 0,
			FoundGloves = 0,
			SeedsBought = 0,
			CropsPlanted = 0,
			CropsHarvested = 0,
			CropsSold = 0,
			DiseasesCured = 0,
			AreasUnlocked = 0,
			EndingReady = 0,
		},
	}
end

local function mergeDefaults(loaded: any, defaults: any): any
	if type(loaded) ~= "table" then
		return deepCopy(defaults)
	end
	local merged = deepCopy(defaults)
	for k, v in pairs(loaded) do
		if type(v) == "table" and type(merged[k]) == "table" then
			for subK, subV in pairs(v) do
				merged[k][subK] = subV
			end
		else
			merged[k] = v
		end
	end
	return merged
end

function DataService.Init(remotes: Folder)
	remotesFolder = remotes

	Players.PlayerAdded:Connect(function(player)
		DataService.LoadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		DataService.SavePlayer(player)
		profiles[player.UserId] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			DataService.SavePlayer(player)
		end
	end)

	-- Tangani pemain yang mungkin sudah masuk sebelum Init selesai
	for _, player in ipairs(Players:GetPlayers()) do
		if not profiles[player.UserId] then
			DataService.LoadPlayer(player)
		end
	end
end

function DataService.LoadPlayer(player: Player)
	local defaultData = createDefaultProfile()
	local loadedData: any = nil

	if store then
		local ok, result = pcall(function()
			return store:GetAsync("Player_" .. tostring(player.UserId))
		end)
		if ok and result then
			loadedData = result
		end
	end

	local profile = mergeDefaults(loadedData, defaultData)
	profiles[player.UserId] = profile
	DataService.Sync(player)
	return profile
end

function DataService.SavePlayer(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not store then
		return
	end
	pcall(function()
		store:SetAsync("Player_" .. tostring(player.UserId), profile)
	end)
end

function DataService.Get(player: Player)
	local profile = profiles[player.UserId]
	if not profile then
		profile = DataService.LoadPlayer(player)
	end
	return profile
end

function DataService.Sync(player: Player)
	local profile = profiles[player.UserId]
	if not profile or not remotesFolder then
		return
	end
	local syncRemote = remotesFolder:FindFirstChild("SyncState")
	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote:FireClient(player, profile)
	end
end

function DataService.Notify(player: Player, title: string, message: string, kind: string?)
	if not remotesFolder then
		return
	end
	local notifyRemote = remotesFolder:FindFirstChild("NotifyPlayer")
	if notifyRemote and notifyRemote:IsA("RemoteEvent") then
		notifyRemote:FireClient(player, {
			Title = title,
			Message = message,
			Kind = kind or "Info", -- "Info" | "Success" | "Warning" | "Danger" | "Education"
		})
	end
end

function DataService.AddMoney(player: Player, amount: number)
	local profile = DataService.Get(player)
	profile.Money = math.max(0, profile.Money + math.floor(amount))
	DataService.Sync(player)
end

function DataService.SpendMoney(player: Player, amount: number): boolean
	local profile = DataService.Get(player)
	if profile.Money < amount then
		return false
	end
	profile.Money -= math.floor(amount)
	DataService.Sync(player)
	return true
end

function DataService.AddCount(bucket: { [string]: number }, key: string, delta: number)
	local current = bucket[key] or 0
	local nextVal = current + delta
	if nextVal <= 0 then
		bucket[key] = nil
	else
		bucket[key] = nextVal
	end
end

return DataService
