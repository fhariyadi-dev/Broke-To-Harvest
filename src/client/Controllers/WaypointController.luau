--!strict
-- StarterPlayerScripts/Controllers/WaypointController.luau
-- Sistem GPS Panah Penunjuk Arah + Garis Beam Cahaya Ghibli + Pilar Tujuan & Kompas Real-Time
-- yang otomatis menuntun pemain ke target Quest aktif dari Kota Sentral hingga Desa Harmoni!

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WaypointController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Target koordinat per nomor Quest aktif (10 Misi mulai dari Riset Lapangan Fakultas!)
local RESEARCH_EXIT_TARGET = { Name = "Jalan Pulang (Arah Utara)", Pos = Vector3.new(0, 4, 1778) }

local QUEST_TARGETS = {
	[1] = { Name = "Kebun Riset — Periksa 3 Titik Riset", Pos = Vector3.new(0, 4, 2110) },
	[2] = { Name = "TANIRO — Tepi Hutan Belantara", Pos = Vector3.new(-19, 4, 926) },
	[3] = { Name = "Gubuk Tua — Bersihkan 5 Kotoran", Pos = Vector3.new(68, 4, 640) },
	[4] = { Name = "Peti Kayu Gubuk — Sarung Tangan", Pos = Vector3.new(68, 4, 640) },
	[5] = { Name = "Toko Bibit — Desa Harmoni", Pos = Vector3.new(-36, 4, -34) },
	[6] = { Name = "Kebun Utama Desa", Pos = Vector3.new(-48, 4, 55) },
	[7] = { Name = "Pasar Desa", Pos = Vector3.new(14, 4, -44) },
	[8] = { Name = "Toko Obat Tanaman", Pos = Vector3.new(38, 4, -34) },
	[9] = { Name = "Kebun Terbengkalai", Pos = Vector3.new(16, 4, 36) },
	[10] = { Name = "Area Ekspansi", Pos = Vector3.new(16, 4, 86) },
}

local currentQuestIndex = 1

-- GPS NONAKTIF saat awal bermain (hanya muncul ketika diaktifkan user dari Menu Pintasan!)
local gpsEnabled = false
local hudHidden = false
local activeTarget: { Name: string, Pos: Vector3 }? = QUEST_TARGETS[1]

local beaconPart: Part? = nil
local beaconLabel: TextLabel? = nil
local beamObj: Beam? = nil
local charAtt: Attachment? = nil
local targetAtt: Attachment? = nil
local compassFrame: Frame? = nil
local compassText: TextLabel? = nil
local compassDir: TextLabel? = nil

local function ensureBeacon()
	if beaconPart and beaconPart.Parent then
		return
	end
	local p = Instance.new("Part")
	p.Name = "ClientGPSBeacon"
	p.Size = Vector3.new(2.2, 46, 2.2)
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 226, 128)
	p.Transparency = 0.72
	p.Shape = Enum.PartType.Cylinder
	p.Parent = Workspace
	beaconPart = p

	local tAtt = Instance.new("Attachment")
	tAtt.Name = "TargetAttachment"
	tAtt.Position = Vector3.new(0, -18, 0)
	tAtt.Parent = p
	targetAtt = tAtt

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 42)
	bb.StudsOffset = Vector3.new(0, 14, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 1600
	bb.Parent = p

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(255, 246, 206)
	lbl.TextStrokeColor3 = Color3.fromRGB(36, 26, 16)
	lbl.TextStrokeTransparency = 0.25
	lbl.Font = Enum.Font.Fondamento
	lbl.TextScaled = true
	lbl.Text = "Arah Tujuan"
	lbl.Parent = bb

	beaconLabel = lbl

	local b = Instance.new("Beam")
	b.Name = "GPSGuideBeam"
	b.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 132)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 234, 152)),
	})
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.25),
		NumberSequenceKeypoint.new(1, 0.55),
	})
	b.Width0 = 0.75
	b.Width1 = 1.6
	b.FaceCamera = true
	b.Segments = 10
	b.Attachment1 = tAtt
	b.Parent = p
	beamObj = b
end

local function applyGPSVisibility()
	local show3D = (activeTarget ~= nil) and gpsEnabled and (not hudHidden)
	if compassFrame then
		-- Sembunyikan kapsul kompas GPS bila GPS nonaktif (hanya tampil ketika user mengaktifkan dari Menu Pintasan!)
		compassFrame.Visible = show3D
	end
	if beaconPart then
		beaconPart.Transparency = if show3D then 0.76 else 1
		local bb = beaconPart:FindFirstChildOfClass("BillboardGui")
		if bb then
			bb.Enabled = show3D
		end
	end
	if beamObj then
		beamObj.Enabled = show3D
	end
end

function WaypointController.SetEnabled(enabled: boolean)
	gpsEnabled = enabled
	playerGui:SetAttribute("GPSEnabled", gpsEnabled)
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
	local gui = Instance.new("ScreenGui")
	gui.Name = "GPSCompassHUD"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	-- Kapsul Kompas Frosted-Glass Minimalis & Ringan (tidak menghalangi pandangan!)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(316, 34)
	bar.Position = UDim2.new(0.5, -158, 0, 12)
	bar.BackgroundColor3 = Color3.fromRGB(16, 24, 30)
	bar.BackgroundTransparency = 0.28
	bar.BorderSizePixel = 0
	bar.Parent = gui

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 17)
	c.Parent = bar

	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(172, 230, 206)
	s.Transparency = 0.40
	s.Thickness = 1
	s.Parent = bar

	local dirBadge = Instance.new("Frame")
	dirBadge.Size = UDim2.fromOffset(22, 22)
	dirBadge.Position = UDim2.new(0, 6, 0.5, -11)
	dirBadge.BackgroundColor3 = Color3.fromRGB(76, 194, 136)
	dirBadge.BorderSizePixel = 0
	dirBadge.Parent = bar

	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(0, 11)
	dc.Parent = dirBadge

	local dir = Instance.new("TextLabel")
	dir.Size = UDim2.fromScale(1, 1)
	dir.BackgroundTransparency = 1
	dir.Font = Enum.Font.GothamBold
	dir.TextSize = 11
	dir.TextColor3 = Color3.fromRGB(14, 26, 20)
	dir.Text = "▲"
	dir.Parent = dirBadge

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.new(1, -96, 1, 0)
	txt.Position = UDim2.fromOffset(34, 0)
	txt.BackgroundTransparency = 1
	txt.Font = Enum.Font.GothamMedium
	txt.TextSize = 12
	txt.TextTruncate = Enum.TextTruncate.AtEnd
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.TextColor3 = Color3.fromRGB(240, 248, 244)
	txt.Text = "Jalan Pulang (Arah Utara)"
	txt.Parent = bar

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.fromOffset(50, 22)
	toggleBtn.Position = UDim2.new(1, -56, 0.5, -11)
	toggleBtn.BackgroundColor3 = Color3.fromRGB(58, 152, 108)
	toggleBtn.BackgroundTransparency = 0.15
	toggleBtn.Font = Enum.Font.GothamBold
	toggleBtn.TextSize = 10
	toggleBtn.TextColor3 = Color3.fromRGB(245, 255, 250)
	toggleBtn.Text = "GPS"
	toggleBtn.Parent = bar

	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 11)
	bc.Parent = toggleBtn

	toggleBtn.MouseButton1Click:Connect(function()
		WaypointController.SetEnabled(false)
	end)

	compassFrame = bar
	compassDir = dir
	compassText = txt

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
	if compassText and activeTarget then
		compassText.Text = activeTarget.Name
	end
	if beaconPart and activeTarget then
		beaconPart.CFrame = CFrame.new(activeTarget.Pos + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end
	applyGPSVisibility()
end

function WaypointController.Init()
	ensureBeacon()
	createCompassBar()

	if beaconPart and activeTarget then
		beaconPart.CFrame = CFrame.new(activeTarget.Pos + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end

	local lastBeaconTxt = ""
	local lastCompassTxt = ""
	local lastDirTxt = ""
	local accum = 0

	-- Throttle update GPS/kompas ke ~8 Hz + hanya ubah GUI text jika berubah (hemat CPU & UI redraw!)
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.12 then
			return
		end
		accum = 0

		if not activeTarget or not gpsEnabled or hudHidden then
			if beamObj and beamObj.Enabled then
				beamObj.Enabled = false
			end
			return
		end

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return
		end

		-- Pasang attachment sumber Beam di karakter
		if not charAtt or charAtt.Parent ~= hrp then
			local existingAtt = hrp:FindFirstChild("GPSOriginAttachment")
			if existingAtt and existingAtt:IsA("Attachment") then
				charAtt = existingAtt
			else
				local a = Instance.new("Attachment")
				a.Name = "GPSOriginAttachment"
				a.Position = Vector3.new(0, 1.5, 0)
				a.Parent = hrp
				charAtt = a
			end
		end

		if beamObj then
			if beamObj.Attachment0 ~= charAtt then
				beamObj.Attachment0 = charAtt
			end
			if beamObj.Attachment1 ~= targetAtt then
				beamObj.Attachment1 = targetAtt
			end
			if not beamObj.Enabled then
				beamObj.Enabled = true
			end
		end

		-- Jika masih di Lahan Penelitian / Jalan Pulang (Z > 1730) saat Quest 2, arahkan GPS ke Jalan Pulang Berkabut (Utara)!
		local resolvedTarget = activeTarget
		if currentQuestIndex == 2 and hrp.Position.Z > 1730 then
			resolvedTarget = RESEARCH_EXIT_TARGET
		end

		if beaconPart and resolvedTarget then
			local wantedPos = resolvedTarget.Pos + Vector3.new(0, 22, 0)
			if (beaconPart.Position - wantedPos).Magnitude > 1 then
				beaconPart.CFrame = CFrame.new(wantedPos) * CFrame.Angles(0, 0, math.rad(90))
			end
		end

		local delta = resolvedTarget.Pos - hrp.Position
		local flatDelta = Vector3.new(delta.X, 0, delta.Z)
		local distMeters = math.floor(flatDelta.Magnitude)

		if beaconLabel then
			local nextBeacon = resolvedTarget.Name .. " (" .. tostring(distMeters) .. "m)"
			if nextBeacon ~= lastBeaconTxt then
				lastBeaconTxt = nextBeacon
				beaconLabel.Text = nextBeacon
			end
		end

		local cam = Workspace.CurrentCamera
		if cam and compassDir and compassText then
			local nextDir = "●"
			local camLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			if camLook.Magnitude > 0.01 and flatDelta.Magnitude > 1 then
				camLook = camLook.Unit
				local targetDir = flatDelta.Unit
				local dot = camLook:Dot(targetDir)
				local crossY = camLook.X * targetDir.Z - camLook.Z * targetDir.X

				if dot > 0.72 then
					nextDir = "▲"
				elseif dot < -0.72 then
					nextDir = "▼"
				elseif crossY > 0 then
					nextDir = "▶"
				else
					nextDir = "◀"
				end
			end
			if nextDir ~= lastDirTxt then
				lastDirTxt = nextDir
				compassDir.Text = nextDir
			end
			local nextCompass = resolvedTarget.Name .. "  —  " .. tostring(distMeters) .. " m"
			if nextCompass ~= lastCompassTxt then
				lastCompassTxt = nextCompass
				compassText.Text = nextCompass
			end
		end
	end)
end

return WaypointController
