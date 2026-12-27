--!strict
-- ServerScriptService/Services/StoryService.luau
-- Cerita warga: menerima tawaran, mencatat langkah, dan memberi hadiah saat pemain kembali ke warganya.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoryConfig = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("StoryConfig"))
local Builder = require(script.Parent:WaitForChild("LivingVillageBuilder"))

local StoryService = {}

local Data: any = nil
local ToolVisual: any = nil
local Farm: any = nil
local record: (Player, string, number) -> ()
local remotesRef: Folder
local markers: { [string]: BillboardGui } = {}
local shownStep = "" -- langkah "Titik" yang bendanya sedang tampil di dunia

local function stateOf(profile: any, story: StoryConfig.Story): any
	local state = profile.Stories[story.Id]
	return if type(state) == "table" then state else nil
end

local function applyIrrigation(profile: any)
	Builder.SetIrrigation(profile.Irrigation == true)
	Farm.SetIrrigation(profile.Irrigation == true)
end

local function beginStep(profile: any, story: StoryConfig.Story, index: number)
	local state = profile.Stories[story.Id]
	local step = story.Steps[index]
	state.Step = index
	state.Found = {}
	state.Base = if step and step.Metric then tonumber(profile.Stats[step.Metric]) or 0 else 0
end

local function advance(player: Player, story: StoryConfig.Story)
	local profile = Data.Get(player)
	local state = stateOf(profile, story)
	local step = story.Steps[state.Step]
	beginStep(profile, story, state.Step + 1)
	if story.Id == "Kincir" then
		profile.Irrigation = true
		applyIrrigation(profile)
	end
	local after = story.Steps[state.Step]
	local nextText = if after then "Berikutnya: " .. after.Text .. "." else "Temui " .. story.Villager .. " untuk melapor."
	Data.Notify(player, step.Text .. " Selesai", (if step.Lesson then step.Lesson .. " " else "") .. nextText, "Education")
	Data.Sync(player)
end

local function pick(player: Player, story: StoryConfig.Story, index: number)
	local profile = Data.Get(player)
	local state = stateOf(profile, story)
	local step = if state then story.Steps[state.Step] else nil
	if not state or not step or step.Kind ~= "Titik" or state.Found[tostring(index)] then
		return
	end
	state.Found[tostring(index)] = true
	ToolVisual.Swing(player, "Plant")
	Builder.HideStorySpot(index)
	local now, target = StoryConfig.Progress(profile, story)
	if now < target then
		Data.Notify(player, step.Text, tostring(now) .. " dari " .. tostring(target) .. " selesai.", "Success")
		Data.Sync(player)
	end
end

-- Tampilkan benda cerita yang sedang dikerjakan (hanya satu cerita aktif pada satu waktu)
local function refreshSpots(player: Player, profile: any)
	local story = StoryConfig.Get(profile.ActiveStory)
	local state = if story then stateOf(profile, story) else nil
	local step = if story and state and not state.Done then story.Steps[state.Step] else nil
	local key = if story and step and step.Kind == "Titik" then story.Id .. tostring(state.Step) else ""
	if key == shownStep then
		return
	end
	shownStep = key
	Builder.ClearStorySpots()
	if key ~= "" and story and step then
		local list = {}
		for index, spot in ipairs(step.Spots or {}) do
			table.insert(list, { At = spot.At, Model = spot.Model, Yaw = spot.Yaw, Done = state.Found[tostring(index)] == true })
		end
		Builder.ShowStorySpots(list, step.Prompt or "Periksa", story.Title, step.Hold or 0.5, function(who, index)
			pick(who, story, index)
		end)
	end
end

local function refreshMarkers(profile: any)
	for _, story in ipairs(StoryConfig.Stories) do
		local marker = markers[story.Villager]
		if marker then
			local state = stateOf(profile, story)
			local offer = state == nil
			local report = state ~= nil and not state.Done and state.Step > #story.Steps
			marker.Enabled = offer or report
			local lbl = marker:FindFirstChildOfClass("TextLabel")
			if lbl then
				lbl.Text = if report then "✓" else "?"
			end
		end
	end
end

function StoryService.Tick(player: Player)
	local profile = Data.Get(player)
	if not profile or not profile.Stories then
		return
	end
	for _, story in ipairs(StoryConfig.Stories) do
		local state = stateOf(profile, story)
		if state and not state.Done and story.Steps[state.Step] then
			local now, target = StoryConfig.Progress(profile, story)
			if now >= target then
				advance(player, story)
			end
		end
	end
	refreshSpots(player, profile)
	refreshMarkers(profile)
end

function StoryService.Accept(player: Player, id: any)
	local story = StoryConfig.Get(id)
	local profile = Data.Get(player)
	if not story or stateOf(profile, story) then
		return
	end
	profile.Stories[story.Id] = { Step = 1, Base = 0, Found = {}, Done = false }
	beginStep(profile, story, 1)
	profile.ActiveStory = story.Id
	Data.Notify(player, "Cerita Baru: " .. story.Title, story.Steps[1].Text .. ".", "Success")
	Data.Sync(player)
	StoryService.Tick(player)
	;(remotesRef:WaitForChild("OpenNPCDialog") :: RemoteEvent):FireClient(player, { Name = story.Villager, Role = "Cerita warga", Lines = { story.Accept }, CanOpenQuiz = false })
end

function StoryService.Track(player: Player, id: any)
	local story = StoryConfig.Get(id)
	local profile = Data.Get(player)
	local state = if story then stateOf(profile, story) else nil
	if story and state and not state.Done then
		profile.ActiveStory = story.Id
		Data.Sync(player)
		StoryService.Tick(player)
	end
end

local function finish(player: Player, story: StoryConfig.Story): { string }
	local profile = Data.Get(player)
	profile.Stories[story.Id].Done = true
	if profile.ActiveStory == story.Id then
		profile.ActiveStory = ""
		for _, other in ipairs(StoryConfig.Stories) do
			local state = stateOf(profile, other)
			if state and not state.Done then
				profile.ActiveStory = other.Id
				break
			end
		end
	end
	Data.AddMoney(player, story.Money)
	Data.AddXP(player, story.XP)
	local lines = { story.Thanks }
	local gift = story.Gift
	if gift and Data.CanStoreItem(player, gift.Bucket, gift.Id) then
		Data.AddCount(profile[gift.Bucket], gift.Id, gift.Qty)
		table.insert(lines, "Ini ada sedikit oleh-oleh, terima ya.")
	end
	Data.Notify(player, "Cerita Selesai: " .. story.Title, "+" .. tostring(story.Money) .. " koin dan +" .. tostring(story.XP) .. " XP.", "Success")
	record(player, "StoriesDone", 1)
	refreshMarkers(profile)
	return lines
end

-- Sisipkan cerita ke percakapan warga
function StoryService.Decorate(player: Player, payload: any): any
	local story = StoryConfig.ForVillager(payload.Name)
	if not story then
		return payload
	end
	local profile = Data.Get(player)
	payload.Lines = table.clone(payload.Lines)
	StoryService.Tick(player)
	local state = stateOf(profile, story)
	if state == nil then
		table.insert(payload.Lines, 1, story.Offer)
		payload.Story = { Id = story.Id, Label = "Bantu " .. story.Villager }
	elseif not state.Done then
		if state.Step > #story.Steps then
			payload.Lines = finish(player, story)
			payload.Request = nil
		else
			table.insert(payload.Lines, 1, story.Waiting)
		end
	end
	return payload
end

function StoryService.Register(name: string, prompt: ProximityPrompt)
	if not StoryConfig.ForVillager(name) or not prompt.Parent then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "TandaCerita"
	bb.Size = UDim2.fromOffset(36, 36)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 8.2, 0)
	bb.MaxDistance = 130
	bb.Enabled = false
	bb.Parent = prompt.Parent
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(94, 134, 88)
	lbl.TextColor3 = Color3.fromRGB(244, 243, 232)
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextSize = 22
	lbl.Text = "?"
	lbl.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = lbl
	markers[name] = bb
end

function StoryService.Init(dataService: any, toolVisual: any, farmService: any, remotes: Folder, onMetric: (Player, string, number) -> ())
	Data, ToolVisual, Farm, record, remotesRef = dataService, toolVisual, farmService, onMetric, remotes
	;(remotes:WaitForChild("StoryAction") :: RemoteEvent).OnServerEvent:Connect(function(player, payload)
		if type(payload) ~= "table" or type(payload.Id) ~= "string" then
			return
		end
		if payload.Action == "Accept" then
			StoryService.Accept(player, payload.Id)
		elseif payload.Action == "Track" then
			StoryService.Track(player, payload.Id)
		end
	end)
	task.spawn(function()
		local loadedFor: Player? = nil
		while true do
			task.wait(1)
			local player = Players:GetPlayers()[1] -- satu pemain per server
			if player and player:GetAttribute("SpawnReady") == true then
				if loadedFor ~= player then
					loadedFor = player
					applyIrrigation(Data.Get(player))
				end
				local ok, err = pcall(StoryService.Tick, player)
				if not ok then
					warn("[StoryService] " .. tostring(err))
				end
			end
		end
	end)
end

return StoryService
