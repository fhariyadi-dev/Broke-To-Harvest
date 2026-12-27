--!strict
-- ServerScriptService/Services/HouseService.luau
-- Kegiatan di dalam rumah warga dan memasak hasil panen. Semua syarat diperiksa ulang di server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Configs = ReplicatedStorage:WaitForChild("Configs")
local CookConfig = require(Configs:WaitForChild("CookConfig"))
local CropConfig = require(Configs:WaitForChild("CropConfig"))
local FishConfig = require(Configs:WaitForChild("FishConfig"))
local HouseConfig = require(Configs:WaitForChild("HouseConfig"))
local ShopConfig = require(Configs:WaitForChild("ShopConfig"))
local Builder = require(script.Parent:WaitForChild("LivingVillageBuilder"))

local HouseService = {}

local Data: any = nil
local ToolVisual: any = nil
local record: (Player, string, number) -> ()
local lastCook: { [number]: number } = {}

local function rootOf(player: Player): BasePart?
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function nearStove(player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local _, spots = Builder.GetStoves()
	for _, at in ipairs(spots) do
		if (root.Position - at).Magnitude <= CookConfig.REACH then
			return true
		end
	end
	return false
end

-- Pakai hasil panen biasa lebih dulu, dan ikan yang paling murah lebih dulu
local function spend(profile: any, need: CookConfig.Ingredient)
	local left = need.Qty
	if need.Kind == "Panen" then
		for _, bucket in ipairs({ "Harvests", "PremiumHarvests" }) do
			local take = math.min(left, tonumber(profile[bucket][need.Id]) or 0)
			if take > 0 then
				Data.AddCount(profile[bucket], need.Id, -take)
				left -= take
			end
		end
	elseif need.Kind == "Barang" then
		Data.AddCount(profile.Items, need.Id, -left)
	else
		local owned = {}
		for id, qty in pairs(profile.Fish) do
			local fish = FishConfig.Fish[id]
			if fish and fish.Rarity ~= "SECRET" and qty > 0 then
				table.insert(owned, { Id = id, Price = fish.SellPrice, Qty = qty })
			end
		end
		table.sort(owned, function(a, b)
			return a.Price < b.Price
		end)
		for _, fish in ipairs(owned) do
			local take = math.min(left, fish.Qty)
			if take > 0 then
				Data.AddCount(profile.Fish, fish.Id, -take)
				left -= take
			end
		end
	end
end

function HouseService.Cook(player: Player, dishId: any)
	local recipe = CookConfig.Get(dishId)
	local dish: any = if recipe then ShopConfig.Items[recipe.Id] else nil
	if not recipe or not dish or not nearStove(player) then
		return
	end
	local now = os.clock()
	if now - (lastCook[player.UserId] or 0) < CookConfig.COOK_SECONDS * 0.8 then
		return
	end
	local profile = Data.Get(player)
	if not CookConfig.CanCook(profile, recipe, FishConfig.Fish) then
		Data.Notify(player, "Bahannya Kurang", "Lengkapi dulu bahan untuk " .. dish.DisplayName .. ".", "Warning")
		return
	end
	if not Data.CanStoreItem(player, "Items", recipe.Id) then
		return
	end
	lastCook[player.UserId] = now
	for _, need in ipairs(recipe.Needs) do
		spend(profile, need)
	end
	Data.AddCount(profile.Items, recipe.Id, 1)
	Data.AddXP(player, CookConfig.COOK_XP)
	Data.Notify(player, dish.DisplayName .. " Matang", recipe.Fact, "Education")
	record(player, "DishesCooked", 1) -- sekaligus mengirim data terbaru ke layar pemain
end

local function useHouse(player: Player, id: string)
	local house = HouseConfig.Houses[id]
	local profile = Data.Get(player)
	local day = math.max(1, math.floor(tonumber(profile.Day) or 1))
	local first = (tonumber(profile.HouseDays[id]) or 0) < day
	local lesson = house.Lessons[(day + (tonumber(profile.Stats[house.Metric or ""]) or 0)) % #house.Lessons + 1]
	local extra = ""
	if first then
		profile.HouseDays[id] = day
		if house.Money > 0 then
			Data.AddMoney(player, house.Money)
			extra = " Hasilnya laku " .. tostring(house.Money) .. " koin."
		end
		if id == "Benih" then
			local crop = CropConfig.Order[day % #CropConfig.Order + 1]
			if Data.CanStoreItem(player, "Seeds", crop) then
				Data.AddCount(profile.Seeds, crop, 1)
				extra = " Kamu membawa pulang 1 bibit " .. CropConfig.Crops[crop].DisplayName .. "."
			end
		end
		Data.AddXP(player, house.XP)
	end
	ToolVisual.Swing(player, "Plant")
	Data.Notify(player, lesson[1], lesson[2] .. extra, "Education")
	record(player, house.Metric or "BooksRead", 1)
end

function HouseService.Init(dataService: any, toolVisual: any, remotes: Folder, onMetric: (Player, string, number) -> ())
	Data = dataService
	ToolVisual = toolVisual
	record = onMetric
	local kitchen = remotes:WaitForChild("OpenKitchen") :: RemoteEvent
	local stoves = Builder.GetStoves()
	for _, prompt in ipairs(stoves) do
		prompt.Triggered:Connect(function(player)
			kitchen:FireClient(player)
		end)
	end
	for id, prompt in pairs(Builder.GetHousePrompts()) do
		if id ~= "Dapur" then
			prompt.Triggered:Connect(function(player)
				useHouse(player, id)
			end)
		end
	end
	(remotes:WaitForChild("CookDish") :: RemoteEvent).OnServerEvent:Connect(function(player, dishId)
		if type(dishId) == "string" then
			HouseService.Cook(player, dishId)
		end
	end)
end

return HouseService
