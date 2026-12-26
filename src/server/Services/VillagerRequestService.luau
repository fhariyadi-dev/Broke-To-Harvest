--!strict
-- ServerScriptService/Services/VillagerRequestService.luau
-- Permintaan warga: tiap hari 3 warga (bertanda seru) minta diantarkan hasil panen atau ikan.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local RequestConfig = require(ReplicatedStorage.Configs.RequestConfig)

local VillagerRequestService = {}

local DELIVER_DISTANCE = 30

local DataServiceRef: any = nil
local ToolVisualRef: any = nil
local remotesRef: Folder? = nil
local recordMetric: ((Player, string, number) -> ())? = nil
local villagers: { [string]: { Prompt: ProximityPrompt, Marker: BillboardGui } } = {}

-- Daftarkan NPC yang punya permintaan; NPC lain diabaikan
function VillagerRequestService.Register(name: string, prompt: ProximityPrompt)
	if not RequestConfig.Villagers[name] or not prompt.Parent then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "TandaPermintaan"
	bb.Size = UDim2.fromOffset(38, 38)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6.4, 0)
	bb.MaxDistance = 130
	bb.Enabled = false
	bb.Parent = prompt.Parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(232, 168, 48)
	lbl.TextColor3 = Color3.fromRGB(58, 38, 14)
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextSize = 24
	lbl.Text = "!"
	lbl.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = lbl
	villagers[name] = { Prompt = prompt, Marker = bb }
end

function VillagerRequestService.RefreshMarkers(player: Player)
	local profile = DataServiceRef.Get(player)
	for name, entry in pairs(villagers) do
		local req, isDone = RequestConfig.GetForVillager(profile, name)
		entry.Marker.Enabled = req ~= nil and not isDone
	end
end

-- Tambahkan permintaan hari ini ke dialog warga
function VillagerRequestService.Decorate(player: Player, payload: any): any
	local profile = DataServiceRef.Get(player)
	local req, isDone = RequestConfig.GetForVillager(profile, payload.Name)
	if not req or isDone then
		return payload
	end
	local itemName = RequestConfig.ItemName(req)
	local have = RequestConfig.HaveCount(profile, req)
	local lines = { req.Ask .. "\n(Butuh " .. tostring(req.Qty) .. " " .. itemName .. " • kamu punya " .. tostring(have) .. " • hadiah " .. tostring(RequestConfig.Reward(req)) .. " Koin)" }
	for _, line in ipairs(payload.Lines) do
		table.insert(lines, line)
	end
	payload.Lines = lines
	payload.Request = { Label = "Berikan " .. tostring(req.Qty) .. " " .. itemName, Ready = have >= req.Qty }
	return payload
end

function VillagerRequestService.Deliver(player: Player, name: any)
	if type(name) ~= "string" then
		return
	end
	local entry = villagers[name]
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local spot = if entry then entry.Prompt.Parent else nil
	if not hrp or not hrp:IsA("BasePart") or not spot or not spot:IsA("BasePart") or (hrp.Position - spot.Position).Magnitude > DELIVER_DISTANCE then
		return
	end

	local profile = DataServiceRef.Get(player)
	local req, isDone = RequestConfig.GetForVillager(profile, name)
	if not req or isDone then
		return
	end
	if RequestConfig.HaveCount(profile, req) < req.Qty then
		DataServiceRef.Notify(player, "Belum Cukup", name .. " butuh " .. tostring(req.Qty) .. " " .. RequestConfig.ItemName(req) .. ".", "Warning")
		return
	end

	-- Panen biasa dipakai lebih dulu supaya yang Unggul tetap bisa dijual mahal
	if req.Kind == "Ikan" then
		DataServiceRef.AddCount(profile.Fish, req.Id, -req.Qty)
	else
		local fromNormal = math.min(tonumber(profile.Harvests[req.Id]) or 0, req.Qty)
		if fromNormal > 0 then
			DataServiceRef.AddCount(profile.Harvests, req.Id, -fromNormal)
		end
		if req.Qty > fromNormal then
			DataServiceRef.AddCount(profile.PremiumHarvests, req.Id, -(req.Qty - fromNormal))
		end
	end

	local reward = RequestConfig.Reward(req)
	local helped = RequestConfig.HelpedCount(profile, name) + 1
	profile.VillagerRequests.Done[name] = math.max(1, math.floor(tonumber(profile.Day) or 1))
	profile.VillagerRequests.Count[name] = helped
	DataServiceRef.AddMoney(player, reward)
	DataServiceRef.AddXP(player, RequestConfig.REWARD_XP)
	if recordMetric then
		recordMetric(player, "RequestsDone", 1)
	end

	local lines = { req.Thanks }
	if helped % RequestConfig.GIFT_EVERY == 0 then
		local seedId = CropConfig.Order[(helped // RequestConfig.GIFT_EVERY + #name) % #CropConfig.Order + 1]
		if DataServiceRef.CanStoreItem(player, "Seeds", seedId) then
			DataServiceRef.AddCount(profile.Seeds, seedId, 1)
			table.insert(lines, "Kamu sudah " .. tostring(helped) .. "x membantuku. Ini, bawa pulang 1 bibit " .. CropConfig.Crops[seedId].DisplayName .. "!")
		end
	end
	DataServiceRef.Sync(player)
	ToolVisualRef.FX(spot.Position, "Heart", "+" .. tostring(reward) .. " Koin")
	DataServiceRef.Notify(player, "Permintaan " .. name .. " Terpenuhi", "+" .. tostring(reward) .. " Koin dan +" .. tostring(RequestConfig.REWARD_XP) .. " XP. Sudah " .. tostring(helped) .. "x membantu.", "Success")
	VillagerRequestService.RefreshMarkers(player)

	local dialog = if remotesRef then remotesRef:FindFirstChild("OpenNPCDialog") else nil
	if dialog and dialog:IsA("RemoteEvent") then
		dialog:FireClient(player, { Name = name, Role = "Berterima kasih", Lines = lines, CanOpenQuiz = false })
	end
end

function VillagerRequestService.Init(dataService: any, toolVisual: any, remotes: Folder, onMetric: (Player, string, number) -> ())
	DataServiceRef = dataService
	ToolVisualRef = toolVisual
	remotesRef = remotes
	recordMetric = onMetric
	local remote = remotes:FindFirstChild("VillagerDeliver")
	if remote and remote:IsA("RemoteEvent") then
		remote.OnServerEvent:Connect(function(player, name)
			VillagerRequestService.Deliver(player, name)
		end)
	end
	-- Hari bisa berganti lewat tidur kapan saja; server ini hanya berisi satu pemain
	task.spawn(function()
		while true do
			task.wait(3)
			local player = Players:GetPlayers()[1]
			if player then
				VillagerRequestService.RefreshMarkers(player)
			end
		end
	end)
end

return VillagerRequestService
