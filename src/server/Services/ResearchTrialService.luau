--!strict
-- ServerScriptService/Services/ResearchTrialService.luau
-- Petak Percobaan di Kebun Riset: pemain menebak, menanam dua petak dengan SATU perlakuan berbeda,
-- mengukur tinggi tiap minggu, lalu menarik kesimpulan. Soal & angkanya ada di TrialConfig.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrialConfig = require(ReplicatedStorage.Configs.TrialConfig)

local ResearchTrialService = {}

type Bed = { Soil: BasePart, Prompt: ProximityPrompt }
type Session = {
	Owner: Player,
	Trial: TrialConfig.Trial,
	Guess: number, -- 1 = A lebih tinggi, 2 = B lebih tinggi, 3 = sama saja
	Phase: string, -- "Tanam" | "Ukur" | "Tumbuh" | "Simpulkan" | "Selesai"
	Week: number,
	Ready: { A: boolean, B: boolean }, -- sudah ditanam / sudah diukur pada tahap ini
	Actual: { A: { number }, B: { number } },
	Log: { A: { number }, B: { number } },
	Tries: number,
}

local MAX_DISTANCE = 60

local DataServiceRef: any = nil
local ToolVisualRef: any = nil
local uiRemote: RemoteEvent? = nil
local station: { Board: ProximityPrompt, BedA: Bed, BedB: Bed }
local session: Session? = nil
local plantModels: { [string]: Model } = {}
local bedLabels: { [string]: TextLabel } = {}

local function bedOf(letter: string): Bed
	return if letter == "A" then station.BedA else station.BedB
end

local function plantPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, mesh: Enum.MeshType?)
	local p = Instance.new("Part")
	p.Name = "TanamanPercobaan"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if mesh then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = mesh
		sm.Parent = p
	end
	p.Parent = parent
end

-- 6 tanaman tomat setinggi `cm`. 1 stud mewakili 14 cm, sama dengan skala mistar di bedeng.
local CM_PER_STUD = 14
local MODEL_HEIGHT = { TomatMuda = 1, TomatRemaja = 2.5, TomatBuah = 4 }
local function renderBed(letter: string, cm: number, mulched: boolean, thirsty: boolean)
	local old = plantModels[letter]
	if old then
		old:Destroy()
	end
	local soil = bedOf(letter).Soil
	local model = Instance.new("Model")
	model.Name = "TanamanPercobaan" .. letter
	local top = soil.Position + Vector3.new(0, soil.Size.Y / 2, 0)
	if mulched then
		for i = 0, 13 do
			local x = -4.4 + (i % 7) * 1.45
			local z = if i < 7 then -1.4 else 1.4
			plantPart(model, Vector3.new(1.9, 0.24, 2.7), CFrame.new(top + Vector3.new(x, 0.06, z)) * CFrame.Angles(0, i * 1.9, 0), Color3.fromRGB(208, 178, 104), Enum.Material.Grass, Enum.MeshType.Sphere)
		end
	end
	-- Bentuk tanamannya (mesh) dibuat di layar pemain oleh ModelController; server hanya menentukan jenis, tinggi, & warnanya
	local h = math.max(0.35, cm / CM_PER_STUD)
	local kind = if cm < 18 then "TomatMuda" elseif cm < 50 then "TomatRemaja" else "TomatBuah"
	for i = 0, 5 do
		local own = h * (0.94 + (i * 7 % 5) * 0.03)
		local anchor = Instance.new("Part")
		anchor.Name = "TitikTomat"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.CFrame = CFrame.new(top + Vector3.new(-2.9 + (i % 3) * 2.9, 0, if i < 3 then -1.35 else 1.35)) * CFrame.Angles(0, i * 1.9, 0)
		anchor:SetAttribute("Model", kind)
		anchor:SetAttribute("Cadangan", kind)
		anchor:SetAttribute("Skala", own / MODEL_HEIGHT[kind])
		if thirsty then
			anchor:SetAttribute("Warna", Color3.fromRGB(255, 226, 150))
		end
		CollectionService:AddTag(anchor, "ModelDetail")
		anchor.Parent = model
	end
	model.Parent = soil.Parent
	plantModels[letter] = model
end

local function renderWeek(s: Session, week: number, blend: number?)
	local t = blend or 1
	for _, letter in ipairs({ "A", "B" }) do
		local heights = if letter == "A" then s.Actual.A else s.Actual.B
		local before = if week > 1 then heights[week - 1] else 5
		renderBed(letter, before + (heights[week] - before) * t, s.Trial.Id == "Mulsa" and letter == "B", s.Trial.Id == "Air" and letter == "A" and week >= 2)
	end
end

local function refreshPrompts()
	local s = session
	for _, letter in ipairs({ "A", "B" }) do
		local prompt = bedOf(letter).Prompt
		local label = bedLabels[letter]
		if not s then
			prompt.ActionText = "Mulai dari papan percobaan"
			prompt.Enabled = true
			label.Text = "Petak " .. letter
		else
			local ready = if letter == "A" then s.Ready.A else s.Ready.B
			local log = if letter == "A" then s.Log.A else s.Log.B
			local treatment = if letter == "A" then s.Trial.LabelA else s.Trial.LabelB
			prompt.Enabled = (s.Phase == "Tanam" or s.Phase == "Ukur") and not ready
			local prepare = if letter == "A" then s.Trial.PrepareA else s.Trial.PrepareB
			prompt.ActionText = if s.Phase == "Tanam" then prepare else ("Ukur Tinggi (Minggu " .. tostring(s.Week) .. ")")
			label.Text = letter .. ": " .. treatment .. (if #log > 0 then ("\n" .. tostring(log[#log]) .. " cm") else "")
		end
	end
	station.Board.ActionText = if s and s.Phase == "Simpulkan" then "Buat Kesimpulan" else "Buka Papan Percobaan"
end

local function reset()
	session = nil
	for letter, model in pairs(plantModels) do
		model:Destroy()
		plantModels[letter] = nil
	end
	refreshPrompts()
end

local function sendUI(player: Player, extra: { [string]: any }?)
	if not uiRemote then
		return
	end
	local s = session
	local payload: any = { Trials = DataServiceRef.Get(player).Journal.Trials or {} }
	if s and s.Owner == player then
		payload.Session = {
			TrialId = s.Trial.Id,
			Phase = s.Phase,
			Week = s.Week,
			Guess = s.Guess,
			LogA = s.Log.A,
			LogB = s.Log.B,
		}
	end
	for k, v in pairs(extra or {}) do
		payload[k] = v
	end
	uiRemote:FireClient(player, payload)
end

local function isNear(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	return hrp ~= nil and hrp:IsA("BasePart") and (hrp.Position - station.BedA.Soil.Position).Magnitude <= MAX_DISTANCE
end

function ResearchTrialService.Start(player: Player, trialId: any, guess: any)
	local trial = TrialConfig.Get(trialId)
	local pick = tonumber(guess)
	if not trial or not pick or pick ~= math.floor(pick) or pick < 1 or pick > 3 then
		return
	end
	if session and session.Owner.UserId ~= player.UserId and session.Owner.Parent then
		DataServiceRef.Notify(player, "Petak Sedang Dipakai", "Tunggu peneliti lain selesai dulu.", "Info")
		return
	end
	reset()
	-- Setiap tanaman sedikit berbeda, seperti di lapangan; selisih antarpetak tetap terlihat jelas
	local a, b = {}, {}
	for week = 1, TrialConfig.WEEKS do
		a[week] = trial.HeightA[week] + math.random(-1, 1)
		b[week] = trial.HeightB[week] + math.random(-1, 1)
	end
	session = {
		Owner = player,
		Trial = trial,
		Guess = pick,
		Phase = "Tanam",
		Week = 0,
		Ready = { A = false, B = false },
		Actual = { A = a, B = b },
		Log = { A = {}, B = {} },
		Tries = 0,
	}
	refreshPrompts()
	DataServiceRef.Notify(player, "Percobaan Dimulai", "Tanam bibit di Petak A dan Petak B. Bedanya hanya satu: " .. trial.LabelA .. " / " .. trial.LabelB .. ".", "Education")
end

local function growNextWeek(s: Session)
	s.Phase = "Tumbuh"
	s.Week += 1
	refreshPrompts()
	task.spawn(function()
		for step = 1, 4 do
			task.wait(TrialConfig.WEEK_SECONDS / 4)
			if session ~= s then
				return
			end
			renderWeek(s, s.Week, step / 4)
		end
		s.Phase = "Ukur"
		s.Ready = { A = false, B = false }
		refreshPrompts()
		DataServiceRef.Notify(s.Owner, "Minggu ke-" .. tostring(s.Week) .. " dari " .. tostring(TrialConfig.WEEKS), "Tanaman sudah tumbuh. Ukur tinggi kedua petak.", "Info")
	end)
end

function ResearchTrialService.UseBed(player: Player, letter: string)
	local s = session
	if not s or s.Owner ~= player then
		DataServiceRef.Notify(player, "Petak Percobaan", "Buka papan percobaan dulu untuk memilih apa yang mau diteliti.", "Info")
		return
	end
	local isA = letter == "A"
	local alreadyDone = if isA then s.Ready.A else s.Ready.B
	if alreadyDone or (s.Phase ~= "Tanam" and s.Phase ~= "Ukur") then
		return
	end
	if isA then
		s.Ready.A = true
	else
		s.Ready.B = true
	end
	local spot = bedOf(letter).Soil.Position

	if s.Phase == "Tanam" then
		renderBed(letter, 5, s.Trial.Id == "Mulsa" and not isA, false)
		ToolVisualRef.Swing(player, "Plant")
		ToolVisualRef.FX(spot, "Plant", if isA then s.Trial.LabelA else s.Trial.LabelB)
	else
		local cm = if isA then s.Actual.A[s.Week] else s.Actual.B[s.Week]
		table.insert(if isA then s.Log.A else s.Log.B, cm)
		ToolVisualRef.FX(spot, "Plant", tostring(cm) .. " cm")
	end

	if s.Ready.A and s.Ready.B then
		if s.Week >= TrialConfig.WEEKS then
			s.Phase = "Simpulkan"
			refreshPrompts()
			sendUI(player)
			return
		end
		growNextWeek(s)
	else
		refreshPrompts()
	end
end

function ResearchTrialService.Conclude(player: Player, choice: any)
	local s = session
	if not s or s.Owner ~= player or s.Phase ~= "Simpulkan" then
		return
	end
	local pick = tonumber(choice)
	if not pick or not s.Trial.Conclusions[pick] then
		return
	end
	s.Tries += 1
	if pick ~= s.Trial.CorrectIndex then
		sendUI(player, { Feedback = "Coba lihat lagi tabelnya: petak mana yang lebih tinggi pada minggu ke-4?" })
		return
	end

	local profile = DataServiceRef.Get(player)
	profile.Journal.Trials = profile.Journal.Trials or {}
	local entry = profile.Journal.Trials[s.Trial.Id]
	local isFirst = entry == nil
	profile.Journal.Trials[s.Trial.Id] = {
		A = s.Log.A[#s.Log.A],
		B = s.Log.B[#s.Log.B],
		Runs = (if entry then tonumber(entry.Runs) or 0 else 0) + 1,
	}
	s.Phase = "Selesai"
	profile.Stats.TrialsDone = (profile.Stats.TrialsDone or 0) + 1
	local reward
	if isFirst then
		DataServiceRef.AddMoney(player, 80)
		DataServiceRef.AddXP(player, if s.Tries == 1 then 60 else 40)
		reward = "+80 Koin dan +" .. tostring(if s.Tries == 1 then 60 else 40) .. " XP. Hasilnya tercatat di Jurnal."
	else
		DataServiceRef.AddXP(player, 15)
		reward = "+15 XP. Mengulang percobaan membuat hasilnya makin bisa dipercaya."
	end
	DataServiceRef.Sync(player)
	local guessedRight = s.Guess == 2 -- pada semua percobaan, petak B yang diberi perlakuan lebih baik
	sendUI(player, { Result = { Explanation = s.Trial.Explanation, Reward = reward, GuessedRight = guessedRight } })
	refreshPrompts()
end

function ResearchTrialService.Init(dataService: any, toolVisual: any, trialStation: any, remotes: Folder)
	DataServiceRef = dataService
	ToolVisualRef = toolVisual
	station = trialStation
	local remote = remotes:FindFirstChild("TrialUI")
	if remote and remote:IsA("RemoteEvent") then
		uiRemote = remote
	end

	for _, letter in ipairs({ "A", "B" }) do
		local bed = bedOf(letter)
		local bb = Instance.new("BillboardGui")
		bb.Name = "LabelPetak"
		bb.Size = UDim2.fromOffset(170, 44)
		bb.StudsOffsetWorldSpace = Vector3.new(0, 6.6, 0)
		bb.MaxDistance = 75
		bb.Parent = bed.Soil
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(38, 58, 46)
		lbl.BackgroundTransparency = 0.2
		lbl.TextColor3 = Color3.fromRGB(250, 246, 230)
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextSize = 14
		lbl.TextWrapped = true
		lbl.Text = "Petak " .. letter
		lbl.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl
		bedLabels[letter] = lbl
		bed.Prompt.Triggered:Connect(function(player)
			ResearchTrialService.UseBed(player, letter)
		end)
	end
	station.Board.Triggered:Connect(function(player)
		sendUI(player)
	end)

	local actionRemote = remotes:FindFirstChild("TrialAction")
	if actionRemote and actionRemote:IsA("RemoteEvent") then
		actionRemote.OnServerEvent:Connect(function(player, payload)
			if type(payload) ~= "table" or not isNear(player) then
				return
			end
			if payload.Action == "Start" then
				ResearchTrialService.Start(player, payload.TrialId, payload.Guess)
			elseif payload.Action == "Conclude" then
				ResearchTrialService.Conclude(player, payload.Choice)
			elseif payload.Action == "Reset" and session and session.Owner.UserId == player.UserId then
				reset()
				sendUI(player)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		if session and session.Owner.UserId == player.UserId then
			reset()
		end
	end)
	refreshPrompts()
end

return ResearchTrialService
