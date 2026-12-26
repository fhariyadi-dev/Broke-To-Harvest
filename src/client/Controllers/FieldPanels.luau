--!strict
-- StarterPlayerScripts/Controllers/FieldPanels.luau
-- Dua jendela lapangan: "Periksa Petak" (tanah, rotasi, gejala daun) & "Papan Percobaan" (Kebun Riset).
-- Bingkai jendela, sudut, dan garis tepinya dipinjam dari UIController supaya tampilannya seragam.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local TrialConfig = require(ReplicatedStorage.Configs.TrialConfig)

local FieldPanels = {}

local kit: any = nil
local remotesFolder: Folder? = nil

local INK = UITheme.Ink
local GREEN = UITheme.Green
local GREY = Color3.fromRGB(150, 154, 143)
local COLOR_A = Color3.fromRGB(176, 138, 88)
local COLOR_B = UITheme.Green

local function fire(name: string, ...: any)
	local remote = if remotesFolder then remotesFolder:FindFirstChild(name) else nil
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(...)
	end
end

local function text(parent: Instance, content: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl:SetAttribute("Polos", true) -- jangan ditebalkan otomatis oleh jendela
	lbl.BackgroundTransparency = 1
	lbl.Font = font or UITheme.Font
	lbl.TextSize = size
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.TextColor3 = color
	lbl.Text = UITheme.Clean(content)
	lbl.Parent = parent
	return lbl
end

-- Teks yang tingginya mengikuti panjang isinya, supaya tidak terpotong di HP
local function flowText(parent: Instance, content: string, size: number, color: Color3, order: number, font: Enum.Font?): TextLabel
	local lbl = text(parent, content, size, color, font)
	lbl.Size = UDim2.new(1, 0, 0, 0)
	lbl.AutomaticSize = Enum.AutomaticSize.Y
	lbl.LayoutOrder = order
	return lbl
end

local function sheet(scroll: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -12, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = UITheme.Card
	frame.BorderSizePixel = 0
	frame.Parent = scroll
	kit.Corner(frame, 8)
	kit.Padding(frame, 14)
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame
	return frame
end

local function divider(parent: Instance, order: number)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(1, 0, 0, 13)
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order
	holder.Parent = parent
	local line = Instance.new("Frame")
	line.Size = UDim2.new(1, 0, 0, 1)
	line.Position = UDim2.fromOffset(0, 6)
	line.BackgroundColor3 = UITheme.Line
	line.BorderSizePixel = 0
	line.Parent = holder
end

-- Judul kecil + isi dalam satu lembar
local function card(scroll: Instance, title: string, body: string, titleColor: Color3?): Frame
	local frame = sheet(scroll)
	flowText(frame, title, 17, titleColor or INK, 1, UITheme.Bold)
	flowText(frame, body, 16, UITheme.Muted, 2)
	return frame
end

local function button(parent: Instance, label: string, color: Color3, onClick: () -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -12, 0, 44)
	btn.BackgroundColor3 = color
	btn.BorderSizePixel = 0
	btn.Font = UITheme.Bold
	btn.TextSize = 16
	btn.TextWrapped = true
	btn.TextColor3 = UITheme.Card
	btn.Text = label
	btn.Parent = parent
	kit.Corner(btn, 8)
	kit.Feel(btn)
	btn.MouseButton1Click:Connect(onClick)
	return btn
end

-- === PERIKSA PETAK ===
function FieldPanels.OpenPlotInspect(payload: any)
	local cropLine = "Petak kosong"
	if payload.CropName then
		cropLine = tostring(payload.CropName) .. (if payload.Progress >= 100 then ", siap dipanen" else ", tumbuh " .. tostring(payload.Progress) .. "%")
	end
	local scroll = kit.Modal("Periksa Petak", cropLine)
	local page = sheet(scroll)

	-- 1. Daun
	local leafColor = if payload.LeafKind == "Bahaya" then UITheme.Danger elseif payload.LeafKind == "Sehat" then UITheme.Green else INK
	flowText(page, tostring(payload.LeafTitle), 18, leafColor, 1, UITheme.Bold)
	flowText(page, tostring(payload.LeafText), 16, UITheme.Muted, 2)
	divider(page, 3)

	-- 2. Kesuburan tanah
	local fertility = math.clamp(tonumber(payload.Fertility) or 0, 0, 100)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 20)
	row.BackgroundTransparency = 1
	row.LayoutOrder = 4
	row.Parent = page
	local left = text(row, "Kesuburan tanah", 17, INK, UITheme.Bold)
	left.Size = UDim2.new(0.5, 0, 1, 0)
	local right = text(row, tostring(fertility) .. "%  " .. string.lower(tostring(payload.FertilityLabel)), 16, UITheme.Muted)
	right.Size = UDim2.new(0.5, 0, 1, 0)
	right.Position = UDim2.fromScale(0.5, 0)
	right.TextXAlignment = Enum.TextXAlignment.Right
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 8)
	track.BackgroundColor3 = UITheme.Line
	track.BorderSizePixel = 0
	track.LayoutOrder = 5
	track.Parent = page
	kit.Corner(track, 4)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(fertility / 100, 1)
	fill.BackgroundColor3 = if fertility >= 60 then UITheme.Green elseif fertility >= 30 then Color3.fromRGB(176, 138, 78) else UITheme.Danger
	fill.BorderSizePixel = 0
	fill.Parent = track
	kit.Corner(fill, 4)
	divider(page, 6)

	-- 3. Rotasi
	flowText(page, "Rotasi tanaman", 17, INK, 7, UITheme.Bold)
	flowText(page, tostring(payload.Rotation), 16, UITheme.Muted, 8)

	-- 4. Tindakan
	for _, action in ipairs(payload.Actions or {}) do
		local item = Instance.new("Frame")
		item.Size = UDim2.new(1, -12, 0, 62)
		item.BackgroundColor3 = UITheme.Card
		item.BorderSizePixel = 0
		item.Parent = scroll
		kit.Corner(item, 8)
		local desc = text(item, tostring(action.Desc), 16, if action.Enabled then INK else UITheme.Muted)
		desc.Size = UDim2.new(1, -188, 1, -8)
		desc.Position = UDim2.fromOffset(14, 4)
		desc.TextYAlignment = Enum.TextYAlignment.Center

		local baseColor = if not action.Enabled then GREY elseif action.Confirm then UITheme.Danger else GREEN
		local btn: TextButton
		local armed = false
		btn = button(item, tostring(action.Label), baseColor, function()
			if not action.Enabled then
				return
			end
			if action.Confirm and not armed then
				armed = true
				btn.Text = "Yakin? Tekan lagi"
				return
			end
			kit.Close()
			fire("PlotAction", payload.PlotId, action.Id)
		end)
		btn.Size = UDim2.fromOffset(152, 40)
		btn.Position = UDim2.new(1, -163, 0.5, -20)
	end
end

-- === PAPAN PERCOBAAN ===
local function drawResults(scroll: Instance, trial: any, logA: { number }, logB: { number })
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -12, 0, 196)
	frame.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	frame.Parent = scroll
	kit.Corner(frame, 10)
	kit.Stroke(frame, Color3.fromRGB(212, 198, 174), 1.4)

	local title = text(frame, "Tinggi tanaman (cm)", 16, INK, UITheme.Bold)
	title.Size = UDim2.new(1, -24, 0, 18)
	title.Position = UDim2.fromOffset(12, 8)

	for i, entry in ipairs({ { "A: " .. trial.LabelA, COLOR_A }, { "B: " .. trial.LabelB, COLOR_B } }) do
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(12, 12)
		dot.Position = UDim2.new((i - 1) * 0.5, 12, 0, 33)
		dot.BackgroundColor3 = entry[2] :: Color3
		dot.Parent = frame
		kit.Corner(dot, 3)
		local lbl = text(frame, entry[1] :: string, 15, INK)
		lbl.Size = UDim2.new(0.5, -40, 0, 18)
		lbl.Position = UDim2.new((i - 1) * 0.5, 30, 0, 30)
	end

	local highest = 1
	for _, v in ipairs(logA) do
		highest = math.max(highest, v)
	end
	for _, v in ipairs(logB) do
		highest = math.max(highest, v)
	end
	local chartH = 88
	for week = 1, TrialConfig.WEEKS do
		local weekLbl = text(frame, "Minggu " .. tostring(week), 14, Color3.fromRGB(112, 100, 84))
		weekLbl.Size = UDim2.new(0.25, 0, 0, 16)
		weekLbl.Position = UDim2.new((week - 1) * 0.25, 0, 1, -22)
		weekLbl.TextXAlignment = Enum.TextXAlignment.Center
		for i, series in ipairs({ logA, logB }) do
			local value = series[week]
			if value then
				local h = math.max(3, math.floor(value / highest * chartH))
				local bar = Instance.new("Frame")
				bar.Size = UDim2.fromOffset(24, h)
				bar.AnchorPoint = Vector2.new(0.5, 1)
				bar.Position = UDim2.new((week - 0.5) * 0.25, if i == 1 then -15 else 15, 1, -26)
				bar.BackgroundColor3 = if i == 1 then COLOR_A else COLOR_B
				bar.BorderSizePixel = 0
				bar.Parent = frame
				kit.Corner(bar, 4)
				local num = text(frame, tostring(value), 14, INK, UITheme.Bold)
				num.Size = UDim2.fromOffset(30, 14)
				num.AnchorPoint = Vector2.new(0.5, 1)
				num.Position = UDim2.new((week - 0.5) * 0.25, if i == 1 then -15 else 15, 1, -28 - h)
				num.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
	end
end

local function openTrialMenu(records: any)
	local scroll = kit.Modal("Papan Percobaan", "Pilih apa yang mau kamu teliti. Ubah satu hal saja, lalu bandingkan.")
	for _, trial in ipairs(TrialConfig.Trials) do
		local rec = records[trial.Id]
		local note = if rec then ("\n✓ Hasil terakhirmu: A " .. tostring(rec.A) .. " cm, B " .. tostring(rec.B) .. " cm") else ""
		card(scroll, trial.Title, trial.Question .. note)
		button(scroll, if rec then "Ulangi percobaan ini" else "Teliti ini", GREEN, function()
			-- Tebakan (hipotesis) dulu, sebelum melihat hasil
			local guessScroll = kit.Modal("Tebakanmu dulu", trial.Question)
			card(guessScroll, "Petak mana yang akan lebih tinggi?", "Peneliti selalu menulis dugaan sebelum mulai. Tidak apa-apa kalau nanti ternyata salah.")
			for guess, label in ipairs({ "A: " .. trial.LabelA, "B: " .. trial.LabelB, "Sama saja" }) do
				button(guessScroll, label, if guess == 1 then COLOR_A elseif guess == 2 then COLOR_B else GREY, function()
					kit.Close()
					fire("TrialAction", { Action = "Start", TrialId = trial.Id, Guess = guess })
				end)
			end
		end)
	end
	local note = text(scroll, "Angka pada percobaan ini adalah simulasi untuk belajar.", 14, Color3.fromRGB(120, 108, 92))
	note.Size = UDim2.new(1, -12, 0, 20)
end

function FieldPanels.OpenTrial(payload: any)
	local session = payload.Session
	local trial = if session then TrialConfig.Get(session.TrialId) else nil
	if not session or not trial or (session.Phase == "Selesai" and not payload.Result) then
		openTrialMenu(payload.Trials or {})
		return
	end

	local scroll = kit.Modal(trial.Title, trial.Question)
	if payload.Result then
		card(
			scroll,
			if payload.Result.GuessedRight then "Kesimpulanmu tepat, tebakan awalmu juga benar!" else "Kesimpulanmu tepat!",
			(if payload.Result.GuessedRight then "" else "Tebakan awalmu berbeda dengan hasilnya. Itulah gunanya percobaan. ") .. payload.Result.Explanation .. "\n" .. payload.Result.Reward,
			UITheme.Green
		)
	elseif session.Phase == "Simpulkan" then
		card(scroll, "Apa kesimpulanmu?", payload.Feedback or "Bandingkan kedua petak dari minggu ke minggu, lalu pilih kesimpulan yang sesuai datanya.", if payload.Feedback then UITheme.Danger else nil)
	else
		local steps = if session.Phase == "Tanam"
			then "Tanam bibit di Petak A dan Petak B."
			elseif session.Phase == "Ukur" then ("Ukur tinggi tanaman di kedua petak (minggu ke-" .. tostring(session.Week) .. ").")
			else "Tunggu sebentar, tanamannya sedang tumbuh."
		card(scroll, "Langkah sekarang", steps)
	end

	if #session.LogA > 0 or #session.LogB > 0 then
		drawResults(scroll, trial, session.LogA, session.LogB)
	end

	if payload.Result then
		button(scroll, "Coba percobaan lain", GREEN, function()
			openTrialMenu(payload.Trials or {})
		end)
	elseif session.Phase == "Simpulkan" then
		for i, conclusion in ipairs(trial.Conclusions) do
			button(scroll, conclusion, UITheme.Wood, function()
				kit.Close()
				fire("TrialAction", { Action = "Conclude", Choice = i })
			end)
		end
	else
		button(scroll, "Batalkan & pilih percobaan lain", GREY, function()
			fire("TrialAction", { Action = "Reset" })
		end)
	end
end

-- === CATATAN LAPANGAN (papan petak uji & stasiun cuaca) ===
function FieldPanels.OpenNote(payload: any)
	local scroll = kit.Modal(tostring(payload.Title), tostring(payload.Subtitle))
	local page = sheet(scroll)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	if payload.Readings then
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 48)
		row.BackgroundTransparency = 1
		row.LayoutOrder = nextOrder()
		row.Parent = page
		local share = 1 / #payload.Readings
		for i, reading in ipairs(payload.Readings) do
			local value = text(row, tostring(reading[2]), 19, INK, UITheme.Bold)
			value.Size = UDim2.new(share, -6, 0, 24)
			value.Position = UDim2.fromScale((i - 1) * share, 0)
			value.TextWrapped = false
			local label = text(row, tostring(reading[1]), 14, UITheme.Muted)
			label.Size = UDim2.new(share, -6, 0, 18)
			label.Position = UDim2.new((i - 1) * share, 0, 0, 26)
			label.TextWrapped = false
		end
		divider(page, nextOrder())
	end
	for i, section in ipairs(payload.Sections or {}) do
		if i > 1 then
			divider(page, nextOrder())
		end
		flowText(page, tostring(section[1]), 17, INK, nextOrder(), UITheme.Bold)
		flowText(page, tostring(section[2]), 16, UITheme.Muted, nextOrder())
	end
	if payload.Footer then
		local foot = flowText(scroll, tostring(payload.Footer), 14, UITheme.Muted, 100)
		foot.Size = UDim2.new(1, -12, 0, 0)
	end
	local closeBtn = button(scroll, "Tutup", GREEN, function()
		kit.Close()
	end)
	closeBtn.LayoutOrder = 101
end

function FieldPanels.Init(uiKit: any, remotes: Folder)
	kit = uiKit
	remotesFolder = remotes
	local inspectRemote = remotes:WaitForChild("OpenPlotInspect") :: RemoteEvent
	inspectRemote.OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			FieldPanels.OpenPlotInspect(payload)
		end
	end)
	local noteRemote = remotes:WaitForChild("ShowNote") :: RemoteEvent
	noteRemote.OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			FieldPanels.OpenNote(payload)
		end
	end)
	local trialRemote = remotes:WaitForChild("TrialUI") :: RemoteEvent
	trialRemote.OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			FieldPanels.OpenTrial(payload)
		end
	end)
end

return FieldPanels
