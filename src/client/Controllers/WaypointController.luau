--!strict
-- StarterPlayerScripts/Controllers/WaypointController.luau
-- Sistem Penunjuk Arah (Wayfinder) Elegan Gaya Skyrim / Zelda BotW / Studio Ghibli:
--   * Strip Kompas Geser Halus (U • TL • T • TG • S • BD • B • BL) + Pin Berlian Emas (◆) di Tengah Atas
--   * Jejak Kunang-Kunang Pemandu Melayang Lembut (TANPA garis pita kuning kaku yang jelek!)
--   * Kristal Berlian Tujuan Berputar Halus di atas Lokasi Misi

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))

local WaypointController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Target koordinat per nomor Quest aktif (10 Misi mulai dari Riset Lapangan Fakultas!)
local RESEARCH_EXIT_TARGET = { Name = "Jalan Pulang (Arah Utara)", Pos = Vector3.new(0, 4, 1778) }

-- Titik di depan pintu toko, mengikuti denah desa
local function shopDoor(id: string): Vector3
	return VillageLayout.FrontOf(VillageLayout.Shops[id], 9) + Vector3.new(0, 4, 0)
end

local QUEST_TARGETS = {
	[1] = { Name = "Kebun Riset, Periksa 3 Titik Riset", Pos = Vector3.new(0, 4, 2110) },
	[2] = { Name = "TANIRO, Tepi Hutan Belantara", Pos = Vector3.new(-19, 4, 926) },
	[3] = { Name = "Gubuk Tua, Bersihkan 5 Kotoran", Pos = Vector3.new(68, 4, 640) },
	[4] = { Name = "Peti Kayu Gubuk, Sarung Tangan", Pos = Vector3.new(68, 4, 640) },
	[5] = { Name = "Toko Bibit, Desa Harmoni", Pos = shopDoor("TokoBibit") },
	[6] = { Name = "Kebun Utama Desa", Pos = Vector3.new(-48, 4, 55) },
	[7] = { Name = "Pasar Desa", Pos = shopDoor("PasarDesa") },
	[8] = { Name = "Toko Obat Tanaman", Pos = shopDoor("TokoPestisida") },
	[9] = { Name = "Kebun Terbengkalai", Pos = Vector3.new(16, 4, 36) },
	[10] = { Name = "Area Ekspansi", Pos = Vector3.new(16, 4, 86) },
}

local currentQuestIndex = 1
local gpsEnabled = false -- Nonaktif saat awal; dibuka dari Menu -> Panah Arah
local hudHidden = false
local activeTarget: { Name: string, Pos: Vector3 }? = QUEST_TARGETS[1]
local storyGuide: { Name: string, Pos: Vector3 }? = nil
local storyGuideManual = false

-- Elemen 3D Wayfinder Elegan (Kristal Berlian Tujuan + 7 Kunang Pemandu Lembut)
local destDiamond: Part? = nil
local destLabel: TextLabel? = nil
local guidingWisps: { Part } = {}

-- Elemen UI Kompas Geser Gaya Skyrim / Zelda BotW
local compassFrame: Frame? = nil
local compassPin: TextLabel? = nil
local compassSubLbl: TextLabel? = nil
local cardinalNodes: { { Deg: number, Lbl: TextLabel } } = {}

local function ensureWayfinder3D()
	if not destDiamond or not destDiamond.Parent then
		local d = Instance.new("Part")
		d.Name = "GPSDestDiamond"
		d.Size = Vector3.new(1.6, 2.2, 1.6)
		d.Anchored = true
		d.CanCollide = false
		d.CastShadow = false
		d.Material = Enum.Material.Neon
		d.Color = Color3.fromRGB(242, 214, 128)
		d.Transparency = 0.28
		d.Parent = Workspace
		destDiamond = d

		local dSpark = Instance.new("ParticleEmitter")
		dSpark.Color = ColorSequence.new(Color3.fromRGB(250, 232, 156), Color3.fromRGB(164, 224, 178))
		dSpark.Size = NumberSequence.new(0.28, 0.04)
		dSpark.Transparency = NumberSequence.new(0.2, 1)
		dSpark.Lifetime = NumberRange.new(0.8, 1.4)
		dSpark.Rate = 10
		dSpark.Speed = NumberRange.new(1.5, 3.2)
		dSpark.SpreadAngle = Vector2.new(180, 180)
		dSpark.Parent = d

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(220, 34)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 1600
		bb.Parent = d

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.BuilderSansBold
		lbl.TextSize = 15
		lbl.TextColor3 = Color3.fromRGB(238, 240, 231)
		lbl.TextStrokeColor3 = Color3.fromRGB(16, 22, 19)
		lbl.TextStrokeTransparency = 0.20
		lbl.Text = "◆ Tujuan"
		lbl.Parent = bb
		destLabel = lbl
	end

	-- 7 Kunang-Kunang Pemandu Melayang Lembut di depan pemain (menggantikan pita garis kuning jelek!)
	if #guidingWisps == 0 then
		for i = 1, 7 do
			local w = Instance.new("Part")
			w.Name = "GuidingWisp_" .. tostring(i)
			w.Shape = Enum.PartType.Ball
			local sz = math.clamp(0.46 - i * 0.04, 0.18, 0.44)
			w.Size = Vector3.new(sz, sz, sz)
			w.Anchored = true
			w.CanCollide = false
			w.CastShadow = false
			w.Material = Enum.Material.Neon
			w.Color = if i % 2 == 0 then Color3.fromRGB(164, 228, 176) else Color3.fromRGB(244, 218, 134)
			w.Transparency = 1
			w.Parent = Workspace

			local trail = Instance.new("ParticleEmitter")
			trail.Color = ColorSequence.new(w.Color)
			trail.Size = NumberSequence.new(0.18, 0.02)
			trail.Transparency = NumberSequence.new(0.35, 1)
			trail.Lifetime = NumberRange.new(0.35, 0.6)
			trail.Rate = 8
			trail.Speed = NumberRange.new(0.2, 0.6)
			trail.Enabled = false
			trail.Parent = w

			table.insert(guidingWisps, w)
		end
	end
end

local function applyGPSVisibility()
	local show = (storyGuide ~= nil or activeTarget ~= nil) and gpsEnabled and (not hudHidden)
	if compassFrame then
		compassFrame.Visible = show
	end
	if destDiamond then
		destDiamond.Transparency = if show then 0.28 else 1
		local bb = destDiamond:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = show
		end
		local pe = destDiamond:FindFirstChildOfClass("ParticleEmitter")
		if pe then
			pe.Enabled = show
		end
	end
	for _, w in ipairs(guidingWisps) do
		if not show then
			w.Transparency = 1
		end
		local pe = w:FindFirstChildOfClass("ParticleEmitter")
		if pe then
			pe.Enabled = show
		end
	end
end

function WaypointController.SetEnabled(enabled: boolean)
	gpsEnabled = enabled
	playerGui:SetAttribute("GPSEnabled", gpsEnabled)
	applyGPSVisibility()
end

-- Tujuan cerita warga. Selama ada, panah mengikuti cerita; bila kosong, kembali ke misi utama.
-- `manual` = dipilih pemain dari daftar cerita, tetap berlaku sampai pemain tiba di sana.
function WaypointController.SetGuide(guide: { Name: string, Pos: Vector3 }?, manual: boolean?)
	if guide == nil and storyGuideManual then
		return
	end
	storyGuide = guide
	storyGuideManual = manual == true
	applyGPSVisibility()
end

function WaypointController.ToggleGPS(): boolean
	WaypointController.SetEnabled(not gpsEnabled)
	return gpsEnabled
end

function WaypointController.IsEnabled(): boolean
	return gpsEnabled
end

local function createCompassBar()
	local old = playerGui:FindFirstChild("GPSCompassHUD")
	if old then
		old:Destroy()
	end
	table.clear(cardinalNodes)

	local gui = Instance.new("ScreenGui")
	gui.Name = "GPSCompassHUD"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Strip Kompas Minimalis Gaya Skyrim / Zelda BotW (Matte Dark-Pine + Brushed Gold!)
	local host = Instance.new("Frame")
	host.Size = UDim2.fromOffset(336, 48)
	host.AnchorPoint = Vector2.new(0.5, 0)
	host.Position = UDim2.new(0.5, 0, 0, 10)
	host.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	host.BackgroundTransparency = 0.04
	host.BorderSizePixel = 0
	host.Visible = false
	host.Parent = gui

	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 8)
	hc.Parent = host

	local hs = Instance.new("UIStroke")
	hs.Color = Color3.fromRGB(196, 200, 184)
	hs.Transparency = 0
	hs.Thickness = 1.2
	hs.Parent = host

	-- Pita kompas terklip tempat huruf arah mata angin (U, TL, T, TG, S, BD, B, BL) meluncur halus!
	local strip = Instance.new("Frame")
	strip.Size = UDim2.new(1, -46, 0, 22)
	strip.Position = UDim2.fromOffset(10, 4)
	strip.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	strip.BackgroundTransparency = 0.35
	strip.ClipsDescendants = true
	strip.BorderSizePixel = 0
	strip.Parent = host

	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 8)
	sc.Parent = strip

	-- Garis tengah vertikal halus
	local midTick = Instance.new("Frame")
	midTick.Size = UDim2.fromOffset(1, 14)
	midTick.Position = UDim2.new(0.5, 0, 0.5, -7)
	midTick.BackgroundColor3 = Color3.fromRGB(158, 78, 62)
	midTick.BackgroundTransparency = 0.55
	midTick.BorderSizePixel = 0
	midTick.Parent = strip

	local cardinals = {
		{ Deg = 0, Label = "U" },
		{ Deg = 45, Label = "TL" },
		{ Deg = 90, Label = "T" },
		{ Deg = 135, Label = "TG" },
		{ Deg = 180, Label = "S" },
		{ Deg = 225, Label = "BD" },
		{ Deg = 270, Label = "B" },
		{ Deg = 315, Label = "BL" },
	}
	for _, cd in ipairs(cardinals) do
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromOffset(26, 20)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Font = if cd.Deg % 90 == 0 then Enum.Font.BuilderSansBold else Enum.Font.BuilderSans
		lbl.TextSize = if cd.Deg % 90 == 0 then 13 else 12
		lbl.TextColor3 = if cd.Deg == 0 then Color3.fromRGB(128, 98, 64) else Color3.fromRGB(101, 109, 97)
		lbl.Text = cd.Label
		lbl.Parent = strip
		table.insert(cardinalNodes, { Deg = cd.Deg, Lbl = lbl })
	end

	-- Pin Berlian Tujuan Emas (◆) meluncur halus di atas pita kompas
	local pin = Instance.new("TextLabel")
	pin.Size = UDim2.fromOffset(20, 20)
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.fromScale(0.5, 0.5)
	pin.BackgroundTransparency = 1
	pin.Font = Enum.Font.BuilderSansBold
	pin.TextSize = 17
	pin.TextColor3 = Color3.fromRGB(128, 98, 64)
	pin.TextStrokeColor3 = Color3.fromRGB(236, 237, 228)
	pin.TextStrokeTransparency = 0.15
	pin.Text = "◆"
	pin.ZIndex = 4
	pin.Parent = strip

	-- Nama Tujuan + Jarak tepat di bawah pita kompas
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -46, 0, 18)
	sub.Position = UDim2.fromOffset(10, 27)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.BuilderSansMedium
	sub.TextSize = 12
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	sub.TextXAlignment = Enum.TextXAlignment.Center
	sub.TextColor3 = Color3.fromRGB(40, 47, 40)
	sub.Text = "◆ Kebun Riset  •  0 m"
	sub.Parent = host

	-- Tombol tutup 'X' ringkas (matikan GPS 1 klik)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(24, 24)
	closeBtn.Position = UDim2.new(1, -30, 0.5, -12)
	closeBtn.BackgroundColor3 = Color3.fromRGB(236, 237, 228)
	closeBtn.Font = Enum.Font.BuilderSansBold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = Color3.fromRGB(40, 47, 40)
	closeBtn.Text = "X"
	closeBtn.Parent = host

	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 8)
	cc.Parent = closeBtn

	closeBtn.MouseButton1Click:Connect(function()
		WaypointController.SetEnabled(false)
	end)

	compassFrame = host
	compassPin = pin
	compassSubLbl = sub

	playerGui:GetAttributeChangedSignal("HideAllHUD"):Connect(function()
		hudHidden = (playerGui:GetAttribute("HideAllHUD") == true)
		applyGPSVisibility()
	end)
	playerGui:GetAttributeChangedSignal("GPSEnabled"):Connect(function()
		local wanted = (playerGui:GetAttribute("GPSEnabled") == true)
		if wanted ~= gpsEnabled then
			gpsEnabled = wanted
			applyGPSVisibility()
		end
	end)
	playerGui:SetAttribute("GPSEnabled", gpsEnabled)
	hudHidden = (playerGui:GetAttribute("HideAllHUD") == true)
	applyGPSVisibility()
end

function WaypointController.SetQuestIndex(questIndex: number)
	currentQuestIndex = questIndex
	activeTarget = QUEST_TARGETS[questIndex]
	applyGPSVisibility()
end

local function normalizeDeg(deg: number): number
	local d = (deg + 180) % 360 - 180
	return d
end

function WaypointController.Init()
	ensureWayfinder3D()
	createCompassBar()

	local lastSubTxt = ""
	local lastDestTxt = ""

	RunService.RenderStepped:Connect(function()
		if not (storyGuide or activeTarget) or not gpsEnabled or hudHidden then
			return
		end

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return
		end

		local resolvedTarget = (storyGuide or activeTarget) :: { Name: string, Pos: Vector3 }
		if storyGuide then
			if storyGuideManual and (storyGuide.Pos - hrp.Position).Magnitude < 12 then
				storyGuide, storyGuideManual = nil, false
			end
		elseif currentQuestIndex == 2 and hrp.Position.Z > 1730 then
			resolvedTarget = RESEARCH_EXIT_TARGET
		end

		local now = os.clock()
		local p = hrp.Position
		local delta = resolvedTarget.Pos - p
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local dist = flat.Magnitude
		local distMeters = math.floor(dist)

		-- 1. Kristal Berlian Tujuan berputar lembut di atas target (memudar saat sudah dekat < 14 stud)
		if destDiamond then
			local bob = math.sin(now * 2.6) * 0.75
			destDiamond.CFrame = CFrame.new(resolvedTarget.Pos + Vector3.new(0, 7.5 + bob, 0))
				* CFrame.Angles(math.rad(45), now * 1.4, math.rad(45))
			destDiamond.Transparency = if dist < 14 then 0.85 else 0.26
			if destLabel then
				local nextDest = "◆ " .. resolvedTarget.Name .. " (" .. tostring(distMeters) .. "m)"
				if nextDest ~= lastDestTxt then
					lastDestTxt = nextDest
					destLabel.Text = nextDest
				end
			end
		end

		-- 2. Jejak 7 Kunang Pemandu Lembut di depan karakter menuju tujuan (BUKAN garis kuning kaku!)
		if dist > 8 then
			local dir = flat / dist
			local sideVec = Vector3.new(-dir.Z, 0, dir.X)
			for i, w in ipairs(guidingWisps) do
				local flow = ((now * 1.35 + (i - 1) / #guidingWisps) % 1)
				local maxSpan = math.min(dist - 3, 28)
				local stepDist = 4.2 + flow * math.max(4, maxSpan - 4.2)
				local sway = math.sin(now * 2.8 + i * 1.1) * 0.65
				local arcY = 1.6 + math.sin(flow * math.pi) * 2.2 + math.cos(now * 3.2 + i) * 0.25
				local wPos = Vector3.new(p.X, p.Y + arcY, p.Z) + dir * stepDist + sideVec * sway
				w.CFrame = CFrame.new(wPos)
				local fade = math.sin(flow * math.pi)
				w.Transparency = math.clamp(1 - fade * 0.82, 0.18, 0.96)
			end
		else
			for _, w in ipairs(guidingWisps) do
				w.Transparency = 1
			end
		end

		-- 3. Update Strip Kompas Geser Halus (Skyrim / Zelda BotW)
		local cam = Workspace.CurrentCamera
		if cam then
			local lv = cam.CFrame.LookVector
			local camDeg = math.deg(math.atan2(lv.X, -lv.Z)) -- 0 = Utara (-Z), 90 = Timur (+X)
			local halfFovSpan = 85

			for _, node in ipairs(cardinalNodes) do
				local diff = normalizeDeg(node.Deg - camDeg)
				local u = 0.5 + (diff / halfFovSpan) * 0.5
				node.Lbl.Visible = (u >= -0.05 and u <= 1.05)
				node.Lbl.Position = UDim2.fromScale(u, 0.5)
			end

			if compassPin and dist > 0.5 then
				local targetDeg = math.deg(math.atan2(flat.X, -flat.Z))
				local diffT = normalizeDeg(targetDeg - camDeg)
				local pinU = math.clamp(0.5 + (diffT / halfFovSpan) * 0.5, 0.04, 0.96)
				compassPin.Position = UDim2.fromScale(pinU, 0.5)
			end

			if compassSubLbl then
				local nextSub = "◆ " .. resolvedTarget.Name .. "  •  " .. tostring(distMeters) .. " m"
				if nextSub ~= lastSubTxt then
					lastSubTxt = nextSub
					compassSubLbl.Text = nextSub
				end
			end
		end
	end)
end

return WaypointController
