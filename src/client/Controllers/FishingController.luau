--!strict
-- StarterPlayerScripts/Controllers/FishingController.luau
-- Sistem Memancing 3D Realistis + Animasi Karakter Halus (Non-Stiff R15 & R6) + Minigame Tarik-Ulur ala Fisch/Stardew!
--   * Karakter berdiri di ujung dermaga memegang Joran 3D berkail & reel berputar + tali lengkung dinamis + pelampung di air.
--   * Animasi prosedural halus (Waist, Head, RightShoulder/Elbow, LeftShoulder/Elbow, Hips/Knees) melalui spring lerp:
--     1. Windup & Lempar Kail (parabola pelampung ke sungai + cipratan air)
--     2. Menunggu Sambaran (napas lembut, pelampung bergoyang riak air)
--     3. Sambaran Ikan! (pelampung tenggelam + cipratan besar + tanda "!")
--     4. Tarik-Ulur Minigame (tahan Klik Kiri / [SPASI] menjaga ikon ikan di zona hijau, tangan kiri memutar reel, ujung joran melengkung!)
--     5. Selebrasi + Ikan 3D melompat keluar dari sungai dalam busur berkilau!

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AudioController = require(script.Parent:WaitForChild("AudioController"))

local FishingController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local fishingRemote: RemoteEvent? = nil
local isFishing = false
local activeCleanup: (() -> ())? = nil

type JointMap = {
	IsR15: boolean,
	Waist: Motor6D?,
	RootJoint: Motor6D?,
	Neck: Motor6D?,
	RShoulder: Motor6D?,
	RElbow: Motor6D?,
	RWrist: Motor6D?,
	LShoulder: Motor6D?,
	LElbow: Motor6D?,
	RHip: Motor6D?,
	LHip: Motor6D?,
	RKnee: Motor6D?,
	LKnee: Motor6D?,
}

local function findMotor(char: Model, name: string): Motor6D?
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == name then
			return d
		end
	end
	return nil
end

local function gatherJoints(char: Model): JointMap
	local isR15 = char:FindFirstChild("UpperTorso") ~= nil
	if isR15 then
		return {
			IsR15 = true,
			Waist = findMotor(char, "Waist"),
			RootJoint = findMotor(char, "Root"),
			Neck = findMotor(char, "Neck"),
			RShoulder = findMotor(char, "RightShoulder"),
			RElbow = findMotor(char, "RightElbow"),
			RWrist = findMotor(char, "RightWrist"),
			LShoulder = findMotor(char, "LeftShoulder"),
			LElbow = findMotor(char, "LeftElbow"),
			RHip = findMotor(char, "RightHip"),
			LHip = findMotor(char, "LeftHip"),
			RKnee = findMotor(char, "RightKnee"),
			LKnee = findMotor(char, "LeftKnee"),
		}
	end
	return {
		IsR15 = false,
		Waist = nil,
		RootJoint = findMotor(char, "RootJoint"),
		Neck = findMotor(char, "Neck"),
		RShoulder = findMotor(char, "Right Shoulder"),
		RElbow = nil,
		RWrist = nil,
		LShoulder = findMotor(char, "Left Shoulder"),
		LElbow = nil,
		RHip = findMotor(char, "Right Hip"),
		LHip = findMotor(char, "Left Hip"),
		RKnee = nil,
		LKnee = nil,
	}
end

local function saveOrigC0(joints: JointMap): { [Motor6D]: CFrame }
	local saved: { [Motor6D]: CFrame } = {}
	local all: { Motor6D? } = {
		joints.Waist,
		joints.RootJoint,
		joints.Neck,
		joints.RShoulder,
		joints.RElbow,
		joints.RWrist,
		joints.LShoulder,
		joints.LElbow,
		joints.RHip,
		joints.LHip,
		joints.RKnee,
		joints.LKnee,
	}
	for _, m in ipairs(all) do
		if m and m.Parent then
			saved[m] = m.C0
		end
	end
	return saved
end

local function restoreJoints(saved: { [Motor6D]: CFrame })
	for m, orig in pairs(saved) do
		if m and m.Parent then
			m.C0 = orig
			m.Transform = CFrame.identity
		end
	end
end

local function makeRodPart(parent: Instance, name: string, size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function weldPart(a: BasePart, b: BasePart, offset: CFrame): Weld
	local w = Instance.new("Weld")
	w.Part0 = a
	w.Part1 = b
	w.C0 = offset
	w.Parent = b
	return w
end

-- Bangun Joran Pancing 3D Realistis (Gagang Gabus, Reel Kuningan Berputar, Batang Bambu/Karbon + Ujung Fleksibel Melengkung!)
local function build3DFishingRod(char: Model): (Model?, Attachment?, Weld?, Weld?)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return nil, nil, nil, nil
	end

	local rod = Instance.new("Model")
	rod.Name = "JoranPancing3D"
	rod.Parent = char

	local isR15 = char:FindFirstChild("RightHand") ~= nil
	-- Arahkan sumbu panjang silinder (+X) tepat ke depan-atas di atas sungai (-Y & -Z pada RightHand saat lengan terangkat ke depan!)
	local rodDir = Vector3.new(0, -0.78, -0.62).Unit
	local aimCF = CFrame.lookAt(Vector3.zero, rodDir) * CFrame.Angles(0, math.rad(90), 0)
	local gripOffset = if isR15
		then (CFrame.new(0, -0.18, -0.10) * aimCF)
		else (CFrame.new(0, -0.95, -0.22) * aimCF)

	local corkCol = Color3.fromRGB(192, 152, 102)
	local rodWood = Color3.fromRGB(118, 76, 44)
	local tipWood = Color3.fromRGB(154, 112, 66)
	local brassCol = Color3.fromRGB(224, 184, 84)
	local chromeCol = Color3.fromRGB(212, 220, 226)

	-- 1. Gagang Gabus & Reel Dudukan
	local grip = makeRodPart(rod, "CorkGrip", Vector3.new(1.45, 0.22, 0.22), corkCol, Enum.Material.Wood, Enum.PartType.Cylinder)
	weldPart(hand, grip, gripOffset)

	local reelBody = makeRodPart(rod, "ReelSpool", Vector3.new(0.42, 0.44, 0.44), brassCol, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(grip, reelBody, CFrame.new(0.28, -0.26, 0) * CFrame.Angles(0, math.rad(90), 0))

	local reelCrank = makeRodPart(rod, "ReelCrank", Vector3.new(0.08, 0.34, 0.08), chromeCol, Enum.Material.Metal)
	local reelCrankWeld = weldPart(reelBody, reelCrank, CFrame.new(0.24, 0.10, 0))

	-- 2. Batang Bawah Joran (Lower Blank)
	local lowerRod = makeRodPart(rod, "LowerBlank", Vector3.new(3.8, 0.13, 0.13), rodWood, Enum.Material.Wood, Enum.PartType.Cylinder)
	weldPart(grip, lowerRod, CFrame.new(2.55, 0, 0))

	-- Cincin pemandu senar (Line Guides)
	for _, gx in ipairs({ 0.2, 1.4, 2.8 }) do
		local ring = makeRodPart(rod, "GuideRing", Vector3.new(0.06, 0.22, 0.22), chromeCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(lowerRod, ring, CFrame.new(gx - 1.2, -0.12, 0) * CFrame.Angles(0, math.rad(90), 0))
	end

	-- 3. Ujung Joran Fleksibel (Upper Flex Tip — melengkung turun saat ikan menarik!)
	local upperTip = makeRodPart(rod, "UpperFlexTip", Vector3.new(3.6, 0.08, 0.08), tipWood, Enum.Material.Wood, Enum.PartType.Cylinder)
	local tipFlexWeld = weldPart(lowerRod, upperTip, CFrame.new(1.88, 0, 0) * CFrame.new(1.75, 0, 0))
	tipFlexWeld.C0 = CFrame.new(1.85, 0, 0)
	tipFlexWeld.C1 = CFrame.new(-1.75, 0, 0)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTipAttachment"
	tipAtt.Position = Vector3.new(1.80, 0, 0)
	tipAtt.Parent = upperTip

	return rod, tipAtt, tipFlexWeld, reelCrankWeld
end

-- Bangun Pelampung 3D Merah-Putih + Efek Cipratan Air & Tanda Sambaran "!"
local function build3DBobber(startPos: Vector3): (Model, BasePart, Attachment, ParticleEmitter, BillboardGui)
	local m = Instance.new("Model")
	m.Name = "PelampungPancing3D"
	m.Parent = Workspace

	local core = Instance.new("Part")
	core.Name = "BobberCore"
	core.Size = Vector3.new(0.68, 0.68, 0.68)
	core.Shape = Enum.PartType.Ball
	core.Color = Color3.fromRGB(234, 58, 48)
	core.Material = Enum.Material.SmoothPlastic
	core.Anchored = true
	core.CanCollide = false
	core.CastShadow = false
	core.Position = startPos
	core.Parent = m
	m.PrimaryPart = core

	local lowerWhite = Instance.new("Part")
	lowerWhite.Name = "BobberBottom"
	lowerWhite.Size = Vector3.new(0.62, 0.36, 0.62)
	lowerWhite.Shape = Enum.PartType.Ball
	lowerWhite.Color = Color3.fromRGB(248, 248, 246)
	lowerWhite.Material = Enum.Material.SmoothPlastic
	lowerWhite.Anchored = true
	lowerWhite.CanCollide = false
	lowerWhite.CastShadow = false
	lowerWhite.Position = startPos + Vector3.new(0, -0.18, 0)
	lowerWhite.Parent = m

	local antenna = Instance.new("Part")
	antenna.Name = "BobberAntenna"
	antenna.Size = Vector3.new(0.10, 0.72, 0.10)
	antenna.Color = Color3.fromRGB(255, 232, 92)
	antenna.Material = Enum.Material.Neon
	antenna.Anchored = true
	antenna.CanCollide = false
	antenna.CastShadow = false
	antenna.Position = startPos + Vector3.new(0, 0.50, 0)
	antenna.Parent = m

	local bAtt = Instance.new("Attachment")
	bAtt.Name = "BobberAttachment"
	bAtt.Position = Vector3.new(0, 0.75, 0)
	bAtt.Parent = core

	local splash = Instance.new("ParticleEmitter")
	splash.Name = "WaterSplash"
	splash.Color = ColorSequence.new(Color3.fromRGB(224, 244, 255))
	splash.LightEmission = 0.25
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Lifetime = NumberRange.new(0.45, 0.85)
	splash.Speed = NumberRange.new(5, 11)
	splash.SpreadAngle = Vector2.new(55, 55)
	splash.Acceleration = Vector3.new(0, -24, 0)
	splash.Rate = 0
	splash.Parent = core

	local alertBB = Instance.new("BillboardGui")
	alertBB.Name = "BiteAlert"
	alertBB.Size = UDim2.fromOffset(110, 62)
	alertBB.StudsOffset = Vector3.new(0, 2.8, 0)
	alertBB.AlwaysOnTop = true
	alertBB.Enabled = false
	alertBB.Parent = core

	local alertLbl = Instance.new("TextLabel")
	alertLbl.Size = UDim2.fromScale(1, 1)
	alertLbl.BackgroundTransparency = 1
	alertLbl.Font = Enum.Font.GothamBlack
	alertLbl.TextScaled = true
	alertLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
	alertLbl.TextStrokeColor3 = Color3.fromRGB(168, 36, 28)
	alertLbl.TextStrokeTransparency = 0.08
	alertLbl.Text = "❗"
	alertLbl.Parent = alertBB

	return m, core, bAtt, splash, alertBB
end

local function moveBobber(bobberModel: Model, pos: Vector3, tiltRad: number)
	local core = bobberModel:FindFirstChild("BobberCore") :: BasePart?
	local bot = bobberModel:FindFirstChild("BobberBottom") :: BasePart?
	local ant = bobberModel:FindFirstChild("BobberAntenna") :: BasePart?
	if not core then
		return
	end
	local cf = CFrame.new(pos) * CFrame.Angles(tiltRad, 0, tiltRad * 0.6)
	core.CFrame = cf
	if bot then
		bot.CFrame = cf * CFrame.new(0, -0.18, 0)
	end
	if ant then
		ant.CFrame = cf * CFrame.new(0, 0.50, 0)
	end
end

-- Bangun & animasikan Ikan 3D melompat keluar dari sungai menuju pemain saat tangkapan berhasil!
local function spawnLeaping3DFish(fromPos: Vector3, toPos: Vector3, quality: string)
	local fish = Instance.new("Model")
	fish.Name = "IkanTangkapan3D"
	fish.Parent = Workspace

	local mainCol = if quality == "Great"
		then Color3.fromRGB(255, 204, 48) -- Koi Emas Berkilau!
		elseif quality == "Good" then Color3.fromRGB(244, 114, 48) -- Ikan Mas Oranye
		else Color3.fromRGB(82, 184, 214) -- Ikan Nila Biru-Perak

	local body = Instance.new("Part")
	body.Size = Vector3.new(0.55, 0.72, 1.75)
	body.Color = mainCol
	body.Material = Enum.Material.SmoothPlastic
	body.Reflectance = 0.18
	body.Anchored = true
	body.CanCollide = false
	body.CastShadow = false
	body.Position = fromPos
	body.Parent = fish
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = body

	local tail = Instance.new("Part")
	tail.Size = Vector3.new(0.12, 0.72, 0.65)
	tail.Color = mainCol
	tail.Material = Enum.Material.SmoothPlastic
	tail.Anchored = true
	tail.CanCollide = false
	tail.CastShadow = false
	tail.Parent = fish

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 242, 146))
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(0.28, 0.04)
	sparkle.Lifetime = NumberRange.new(0.35, 0.7)
	sparkle.Rate = 28
	sparkle.Speed = NumberRange.new(1.5, 4.0)
	sparkle.Parent = body

	task.spawn(function()
		local dur = 0.95
		local t0 = os.clock()
		while fish.Parent do
			local a = math.clamp((os.clock() - t0) / dur, 0, 1)
			local p = fromPos:Lerp(toPos, a) + Vector3.new(0, math.sin(a * math.pi) * 6.8, 0)
			local nextA = math.min(1, a + 0.04)
			local pNext = fromPos:Lerp(toPos, nextA) + Vector3.new(0, math.sin(nextA * math.pi) * 6.8, 0)
			local cf = if (pNext - p).Magnitude > 0.01 then CFrame.lookAt(p, pNext) else CFrame.new(p)
			local flop = math.sin(os.clock() * 24) * 0.35
			body.CFrame = cf * CFrame.Angles(0, flop, 0)
			tail.CFrame = body.CFrame * CFrame.new(0, 0, 1.05) * CFrame.Angles(0, -flop * 1.4, 0)
			if a >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		task.wait(0.25)
		if fish.Parent then
			fish:Destroy()
		end
	end)
end

-- Buat HUD Minigame Tarik-Ulur Transparan Ringkas di Bawah Layar (TIDAK menutupi karakter & sungai!)
local function buildFishingHUD(spotName: string, onCancel: () -> ())
	local old = playerGui:FindFirstChild("FishingMinigameHUD")
	if old then
		old:Destroy()
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "FishingMinigameHUD"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 30
	sg.Parent = playerGui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(440, 118)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -82)
	card.BackgroundColor3 = Color3.fromRGB(14, 24, 30)
	card.BackgroundTransparency = 0.18
	card.BorderSizePixel = 0
	card.Parent = sg

	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local hudScale = Instance.new("UIScale")
	hudScale.Scale = math.clamp(math.min(vp.X / 540, vp.Y / 420), 0.72, 1.0)
	hudScale.Parent = card

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 16)
	c.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(134, 224, 212)
	st.Transparency = 0.25
	st.Thickness = 1.5
	st.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -108, 0, 24)
	titleLbl.Position = UDim2.fromOffset(14, 8)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.fromRGB(240, 252, 248)
	titleLbl.Text = "🎣 " .. spotName .. " — Melempar Kail..."
	titleLbl.Parent = card

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Size = UDim2.fromOffset(82, 24)
	cancelBtn.Position = UDim2.new(1, -94, 0, 8)
	cancelBtn.BackgroundColor3 = Color3.fromRGB(156, 62, 58)
	cancelBtn.BackgroundTransparency = 0.15
	cancelBtn.Font = Enum.Font.GothamBold
	cancelBtn.TextSize = 11
	cancelBtn.TextColor3 = Color3.fromRGB(255, 246, 244)
	cancelBtn.Text = "✕ Batal [Esc]"
	cancelBtn.Parent = card
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 8)
	cc.Parent = cancelBtn
	cancelBtn.MouseButton1Click:Connect(onCancel)

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Size = UDim2.new(1, -28, 0, 18)
	hintLbl.Position = UDim2.fromOffset(14, 32)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Font = Enum.Font.GothamMedium
	hintLbl.TextSize = 11
	hintLbl.TextXAlignment = Enum.TextXAlignment.Left
	hintLbl.TextColor3 = Color3.fromRGB(192, 228, 220)
	hintLbl.Text = "Perhatikan pelampung di sungai..."
	hintLbl.Parent = card

	-- Track Tarik-Ulur (Stardew / Fisch Style!)
	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 28)
	track.Position = UDim2.fromOffset(14, 56)
	track.BackgroundColor3 = Color3.fromRGB(18, 42, 56)
	track.BorderSizePixel = 0
	track.Visible = false
	track.Parent = card
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 12)
	tc.Parent = track
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(98, 178, 212)
	ts.Transparency = 0.35
	ts.Thickness = 1.2
	ts.Parent = track

	local catchZone = Instance.new("Frame")
	catchZone.Size = UDim2.fromScale(0.28, 1)
	catchZone.Position = UDim2.fromScale(0.36, 0)
	catchZone.BackgroundColor3 = Color3.fromRGB(74, 206, 128)
	catchZone.BackgroundTransparency = 0.22
	catchZone.BorderSizePixel = 0
	catchZone.Parent = track
	local zc = Instance.new("UICorner")
	zc.CornerRadius = UDim.new(0, 10)
	zc.Parent = catchZone
	local zs = Instance.new("UIStroke")
	zs.Color = Color3.fromRGB(186, 255, 206)
	zs.Thickness = 1.5
	zs.Parent = catchZone

	local fishIcon = Instance.new("TextLabel")
	fishIcon.Size = UDim2.fromOffset(26, 26)
	fishIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	fishIcon.Position = UDim2.fromScale(0.5, 0.5)
	fishIcon.BackgroundColor3 = Color3.fromRGB(255, 216, 86)
	fishIcon.TextColor3 = Color3.fromRGB(26, 34, 40)
	fishIcon.Font = Enum.Font.GothamBold
	fishIcon.TextSize = 15
	fishIcon.Text = "🐟"
	fishIcon.ZIndex = 5
	fishIcon.Parent = track
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 13)
	fc.Parent = fishIcon

	-- Bar Progres Tangkapan (0% -> 100%)
	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 14)
	progBg.Position = UDim2.fromOffset(14, 92)
	progBg.BackgroundColor3 = Color3.fromRGB(10, 18, 24)
	progBg.BorderSizePixel = 0
	progBg.Visible = false
	progBg.Parent = card
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 7)
	pc.Parent = progBg

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(0.25, 1)
	progFill.BackgroundColor3 = Color3.fromRGB(92, 224, 146)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	local pfc = Instance.new("UICorner")
	pfc.CornerRadius = UDim.new(0, 7)
	pfc.Parent = progFill

	local progLbl = Instance.new("TextLabel")
	progLbl.Size = UDim2.fromScale(1, 1)
	progLbl.BackgroundTransparency = 1
	progLbl.Font = Enum.Font.GothamBold
	progLbl.TextSize = 9
	progLbl.TextColor3 = Color3.fromRGB(246, 255, 250)
	progLbl.Text = "Tangkapan: 25%"
	progLbl.Parent = progBg

	-- Tombol Tarik/Hook ramah klik & mobile tepat di dalam kartu saat sambaran/reel
	local actionBtn = Instance.new("TextButton")
	actionBtn.Size = UDim2.new(1, -28, 0, 38)
	actionBtn.Position = UDim2.fromOffset(14, 62)
	actionBtn.BackgroundColor3 = Color3.fromRGB(52, 152, 198)
	actionBtn.Font = Enum.Font.GothamBold
	actionBtn.TextSize = 14
	actionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	actionBtn.Text = "⏳ Menunggu Ikan Menyambar..."
	actionBtn.Visible = true
	actionBtn.Parent = card
	local ac = Instance.new("UICorner")
	ac.CornerRadius = UDim.new(0, 10)
	ac.Parent = actionBtn

	-- Tombol Khusus Tahan Tarik (Ramah HP/Touchscreen & Mouse saat fase REELING!)
	local reelHoldBtn = Instance.new("TextButton")
	reelHoldBtn.Size = UDim2.new(1, -28, 0, 34)
	reelHoldBtn.Position = UDim2.fromOffset(14, 114)
	reelHoldBtn.BackgroundColor3 = Color3.fromRGB(46, 134, 178)
	reelHoldBtn.Font = Enum.Font.GothamBold
	reelHoldBtn.TextSize = 13
	reelHoldBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	reelHoldBtn.Text = "🎣 TAHAN UNTUK TARIK (SENTUH / KLIK / SPASI)"
	reelHoldBtn.Visible = false
	reelHoldBtn.Parent = card
	local rhc = Instance.new("UICorner")
	rhc.CornerRadius = UDim.new(0, 10)
	rhc.Parent = reelHoldBtn

	return {
		Gui = sg,
		Card = card,
		Title = titleLbl,
		Hint = hintLbl,
		Track = track,
		CatchZone = catchZone,
		ZoneStroke = zs,
		FishIcon = fishIcon,
		ProgBg = progBg,
		ProgFill = progFill,
		ProgLbl = progLbl,
		ActionBtn = actionBtn,
		ReelHoldBtn = reelHoldBtn,
	}
end

function FishingController.Init(remotes: Folder)
	local rem = remotes:WaitForChild("FishingState")
	if rem and rem:IsA("RemoteEvent") then
		fishingRemote = rem
		rem.OnClientEvent:Connect(function(payload)
			if type(payload) ~= "table" then
				return
			end
			if payload.Action == "Start" then
				FishingController.StartSession(payload)
			elseif payload.Action == "Stop" then
				if activeCleanup then
					activeCleanup()
				end
			end
		end)
	end
end

function FishingController.StartSession(payload: { SpotName: string, StandPos: Vector3, WaterPos: Vector3 })
	if isFishing then
		return
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hrp or not hrp:IsA("BasePart") or not hum then
		return
	end

	isFishing = true
	local spotName = payload.SpotName or "Sungai Desa"
	local standPos = payload.StandPos or hrp.Position
	local waterPos = payload.WaterPos or (hrp.Position + hrp.CFrame.LookVector * 16 - Vector3.new(0, 2, 0))
	local lookDir = Vector3.new(waterPos.X - standPos.X, 0, waterPos.Z - standPos.Z)
	if lookDir.Magnitude < 0.1 then
		lookDir = Vector3.new(0, 0, 1)
	else
		lookDir = lookDir.Unit
	end
	local rightDir = lookDir:Cross(Vector3.new(0, 1, 0)).Unit

	-- 1. Siapkan Joran 3D, Pelampung 3D, Senar Beam Dinamis, & Referensi Sendi Karakter (jeda Animate bawaan agar gerakan 100% aktif!)
	local joints = gatherJoints(char)
	local origC0 = saveOrigC0(joints)
	local animateScript = char:FindFirstChild("Animate")
	local prevAnimateEnabled = if animateScript and animateScript:IsA("LocalScript") then animateScript.Enabled else false
	if animateScript and animateScript:IsA("LocalScript") then
		animateScript.Enabled = false
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			tr:Stop(0.12)
		end
	end

	local rodModel, rodTipAtt, tipFlexWeld, reelCrankWeld = build3DFishingRod(char)
	local bobberStart = hrp.Position + lookDir * 3.5 + Vector3.new(0, 2.2, 0)
	local bobberModel, bobberCore, bobberAtt, splashEmitter, biteAlertBB = build3DBobber(bobberStart)

	local lineBeam: Beam? = nil
	if rodTipAtt and bobberAtt then
		local b = Instance.new("Beam")
		b.Name = "FishingLineBeam"
		b.Attachment0 = rodTipAtt
		b.Attachment1 = bobberAtt
		b.Color = ColorSequence.new(Color3.fromRGB(238, 248, 255))
		b.Transparency = NumberSequence.new(0.22)
		b.Width0 = 0.045
		b.Width1 = 0.045
		b.CurveSize0 = 2.0
		b.CurveSize1 = 1.5
		b.FaceCamera = true
		b.Segments = 14
		b.Parent = bobberCore
		lineBeam = b
	end

	-- 2. Kamera Sinematik 3/4 Samping-Belakang (memperlihatkan avatar memancing + joran + sungai secara natural!)
	local cam = Workspace.CurrentCamera
	local prevCamType = if cam then cam.CameraType else Enum.CameraType.Custom
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local baseCamPos = standPos - lookDir * 6.4 + rightDir * 5.2 + Vector3.new(0, 4.6, 0)
	local baseCamTarget = standPos + lookDir * 7.5 + Vector3.new(0, 0.4, 0)
	local currentCamCF = if cam then cam.CFrame else CFrame.lookAt(baseCamPos, baseCamTarget)

	-- 3. State Mesin Memancing & Animasi Prosedural Halus (Spring-Damped!)
	-- Phase: "WINDUP" -> "CAST" -> "WAITING" -> "BITING" -> "REELING" -> "CELEBRATE"
	local phase = "WINDUP"
	local phaseTime = 0
	local waitDuration = 2.1 + math.random() * 2.2
	local biteWindow = 1.75
	local isHoldingReel = false
	local reelCrankAngle = 0
	local rodBendAngle = 0

	-- State Minigame Tarik-Ulur (Stardew / Fisch Style)
	local zonePos = 0.36
	local zoneVel = 0
	local zoneWidth = 0.28
	local fishPos = 0.50
	local fishTarget = 0.68
	local fishSpeed = 0.38
	local fishDartTimer = 0.7
	local catchProgress = 0.26
	local inZoneSeconds = 0
	local totalReelSeconds = 0
	local finished = false

	-- Nilai animasi sendi ter-lerp (smooth non-stiff!)
	local curWaist = CFrame.identity
	local curNeck = CFrame.identity
	local curRSh = CFrame.identity
	local curREl = CFrame.identity
	local curLSh = CFrame.identity
	local curLEl = CFrame.identity
	local curHipBend = 0
	local curKneeBend = 0

	local connections: { RBXScriptConnection } = {}
	local hud: any = nil

	local function cleanupSession(sendCancel: boolean)
		if not isFishing then
			return
		end
		isFishing = false
		activeCleanup = nil

		for _, cn in ipairs(connections) do
			cn:Disconnect()
		end
		table.clear(connections)

		restoreJoints(origC0)
		if animateScript and animateScript:IsA("LocalScript") then
			animateScript.Enabled = prevAnimateEnabled
		end
		if rodModel and rodModel.Parent then
			rodModel:Destroy()
		end
		if bobberModel and bobberModel.Parent then
			bobberModel:Destroy()
		end
		if hud and hud.Gui and hud.Gui.Parent then
			hud.Gui:Destroy()
		end
		if cam then
			cam.CameraType = prevCamType
		end
		if sendCancel and fishingRemote then
			fishingRemote:FireServer({ Action = "Cancel" })
		end
	end
	activeCleanup = function()
		cleanupSession(true)
	end

	hud = buildFishingHUD(spotName, function()
		AudioController.PlaySFX("Click")
		cleanupSession(true)
	end)

	local function triggerHook()
		if phase == "BITING" then
			phase = "REELING"
			phaseTime = 0
			biteAlertBB.Enabled = false
			splashEmitter:Emit(24)
			AudioController.PlaySFX("Click")
			hud.Title.Text = "🎣 TARIK-ULUR! Jaga Ikan di Zona Hijau!"
			hud.Hint.Text = "TAHAN tombol di bawah / layar / [SPASI] untuk menggulung, lepas untuk ulur!"
			hud.ActionBtn.Visible = false
			hud.Card.Size = UDim2.fromOffset(440, 156)
			hud.Track.Visible = true
			hud.ProgBg.Visible = true
			hud.ReelHoldBtn.Visible = true
			-- Variasi tingkat perlawanan ikan acak
			fishSpeed = 0.32 + math.random() * 0.26
		end
	end

	-- Input Keyboard, Mouse, & Layar Sentuh Mobile (Space / Klik Kiri / Sentuh Layar / Tombol Tahan!)
	table.insert(connections, hud.ActionBtn.MouseButton1Click:Connect(function()
		triggerHook()
	end))

	table.insert(connections, hud.ReelHoldBtn.MouseButton1Down:Connect(function()
		if phase == "REELING" then
			isHoldingReel = true
		end
	end))
	table.insert(connections, hud.ReelHoldBtn.MouseButton1Up:Connect(function()
		isHoldingReel = false
	end))
	table.insert(connections, hud.ReelHoldBtn.InputBegan:Connect(function(input)
		if phase == "REELING" and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			isHoldingReel = true
		end
	end))
	table.insert(connections, hud.ReelHoldBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			isHoldingReel = false
		end
	end))

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape then
			cleanupSession(true)
			return
		end
		local isPress = (input.KeyCode == Enum.KeyCode.Space)
			or (input.UserInputType == Enum.UserInputType.MouseButton1)
			or (input.UserInputType == Enum.UserInputType.Touch)
		if isPress then
			if phase == "BITING" and not processed then
				triggerHook()
				isHoldingReel = true
			elseif phase == "REELING" and not processed then
				isHoldingReel = true
			elseif not processed and phase == "WAITING" and input.KeyCode == Enum.KeyCode.Space then
				-- Jangan tarik terlalu cepat sebelum ikan menyambar!
				hud.Hint.Text = "Sabar dulu... tunggu pelampung tenggelam & tanda ❗ muncul!"
			end
		end
	end))

	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			isHoldingReel = false
		end
	end))

	table.insert(connections, hum.Died:Connect(function()
		cleanupSession(true)
	end))

	-- Loop utama 60 FPS: Animasi Karakter Halus + Fisika Pelampung/Senar + Minigame Tarik-Ulur + Kamera Sinematik!
	local bobberPos = bobberStart
	table.insert(connections, RunService.RenderStepped:Connect(function(dt)
		if not isFishing or not char.Parent then
			cleanupSession(false)
			return
		end
		local cdt = math.min(dt, 0.05)
		phaseTime += cdt
		local now = os.clock()
		local smooth = 1 - math.exp(-cdt * 11.5)

		-- 1. Tentukan Target Pose Karakter untuk tiap fase (Alami, tidak kaku!)
		local breathe = math.sin(now * 2.1)
		local targetWaist = CFrame.identity
		local targetNeck = CFrame.identity
		local targetRSh = CFrame.identity
		local targetREl = CFrame.identity
		local targetLSh = CFrame.identity
		local targetLEl = CFrame.identity
		local targetHip = 0
		local targetKnee = 0
		local targetRodBend = 0
		local targetCamPos = baseCamPos + Vector3.new(0, breathe * 0.14, 0)
		local targetCamLook = baseCamTarget

		if phase == "WINDUP" then
			local a = math.clamp(phaseTime / 0.42, 0, 1)
			local ease = math.sin(a * math.pi * 0.5)
			-- Tubuh memutar santai ke kanan belakang sambil mengangkat joran ke atas bahu
			targetWaist = CFrame.Angles(math.rad(-10 * ease), math.rad(-26 * ease), math.rad(6 * ease))
			targetNeck = CFrame.Angles(math.rad(8 * ease), math.rad(20 * ease), 0)
			targetRSh = CFrame.Angles(math.rad(142 * ease), math.rad(-14 * ease), math.rad(16 * ease))
			targetREl = CFrame.Angles(math.rad(38 * ease), 0, 0)
			targetLSh = CFrame.Angles(math.rad(46 * ease), math.rad(18 * ease), math.rad(-12 * ease))
			targetLEl = CFrame.Angles(math.rad(48 * ease), 0, 0)
			targetHip = 8 * ease
			targetKnee = -14 * ease
			targetRodBend = -0.18 * ease

			if rodTipAtt then
				bobberPos = rodTipAtt.WorldPosition + Vector3.new(0, -1.2, 0)
				moveBobber(bobberModel, bobberPos, 0)
			end
			if phaseTime >= 0.42 then
				phase = "CAST"
				phaseTime = 0
				bobberStart = if rodTipAtt then rodTipAtt.WorldPosition else (standPos + Vector3.new(0, 5, 0))
				AudioController.PlaySFX("Click")
			end
		elseif phase == "CAST" then
			local a = math.clamp(phaseTime / 0.58, 0, 1)
			-- Ayunan lemparan elastis ke depan dengan follow-through alami!
			local whip = math.sin(math.min(1, a * 1.45) * math.pi * 0.5)
			local settle = math.max(0, (a - 0.55) / 0.45)
			targetWaist = CFrame.Angles(math.rad(16 * whip - 8 * settle), math.rad(14 * whip - 8 * settle), 0)
			targetNeck = CFrame.Angles(math.rad(-10 * whip), math.rad(-8 * whip), 0)
			targetRSh = CFrame.Angles(math.rad(46 + 18 * (1 - whip)), math.rad(6), math.rad(-6))
			targetREl = CFrame.Angles(math.rad(24 + 14 * settle), 0, 0)
			targetLSh = CFrame.Angles(math.rad(42), math.rad(26), math.rad(-14))
			targetLEl = CFrame.Angles(math.rad(68), 0, 0)
			targetHip = 6 * whip
			targetKnee = -10 * whip
			targetRodBend = 0.24 * math.sin(a * math.pi)

			-- Lintasan parabola pelampung meluncur ke tengah sungai!
			bobberPos = bobberStart:Lerp(waterPos, a) + Vector3.new(0, math.sin(a * math.pi) * 6.5, 0)
			moveBobber(bobberModel, bobberPos, math.sin(a * math.pi) * 0.4)
			targetCamLook = standPos:Lerp(waterPos, 0.55)

			if phaseTime >= 0.58 then
				phase = "WAITING"
				phaseTime = 0
				splashEmitter:Emit(18)
				AudioController.PlaySFX("Compost")
				hud.Title.Text = "🎣 " .. spotName .. " — Menunggu Sambaran"
				hud.Hint.Text = "Pelampung mengapung di sungai... bersiap saat muncul tanda ❗!"
				hud.ActionBtn.Text = "⏳ Menunggu Ikan Menyambar..."
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(48, 108, 138)
			end
		elseif phase == "WAITING" then
			-- Postur santai alami: napas halus, tangan kiri siap di gagang reel, kepala mengikuti pelampung
			local sway = math.sin(now * 1.35)
			targetWaist = CFrame.Angles(math.rad(6 + breathe * 1.8), math.rad(sway * 4.5), math.rad(sway * 1.5))
			targetNeck = CFrame.Angles(math.rad(-12 + breathe * 1.5), math.rad(-sway * 5.0), 0)
			targetRSh = CFrame.Angles(math.rad(48 + breathe * 2.4), math.rad(4 + sway * 2), math.rad(-6))
			targetREl = CFrame.Angles(math.rad(34 - breathe * 2.0), 0, 0)
			targetLSh = CFrame.Angles(math.rad(46 + breathe * 1.6), math.rad(28), math.rad(-14))
			targetLEl = CFrame.Angles(math.rad(72), 0, 0)
			targetHip = 5 + breathe * 1.2
			targetKnee = -8 - breathe * 1.5
			targetRodBend = 0.05 + breathe * 0.02

			bobberPos = waterPos + Vector3.new(math.sin(now * 1.4) * 0.45, math.sin(now * 3.2) * 0.14, math.cos(now * 1.1) * 0.35)
			moveBobber(bobberModel, bobberPos, math.sin(now * 2.6) * 0.12)
			if lineBeam then
				lineBeam.CurveSize0 = 2.6
				lineBeam.CurveSize1 = 2.2
			end
			if phaseTime >= waitDuration then
				phase = "BITING"
				phaseTime = 0
				biteAlertBB.Enabled = true
				splashEmitter:Emit(30)
				AudioController.PlaySFX("Alert")
				hud.Title.Text = "❗ IKAN MENYAMBAR! TARIK SEKARANG!"
				hud.Hint.Text = "Segera KLIK tombol di bawah atau tekan [SPASI] sebelum ikannya kabur!"
				hud.ActionBtn.Text = "❗ SENTAK JORAN SEKARANG! [SPASI]"
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(228, 126, 42)
			end
		elseif phase == "BITING" then
			-- Tubuh terkejut sigap menahan getaran joran + pelampung tenggelam bergetar hebat!
			local shake = math.sin(now * 36)
			targetWaist = CFrame.Angles(math.rad(-8), math.rad(shake * 3), 0)
			targetNeck = CFrame.Angles(math.rad(-16), 0, 0)
			targetRSh = CFrame.Angles(math.rad(62 + shake * 4), math.rad(6), math.rad(-4))
			targetREl = CFrame.Angles(math.rad(44), 0, 0)
			targetLSh = CFrame.Angles(math.rad(54), math.rad(30), math.rad(-12))
			targetLEl = CFrame.Angles(math.rad(78), 0, 0)
			targetHip = 10
			targetKnee = -18
			targetRodBend = 0.42 + shake * 0.08

			bobberPos = waterPos + Vector3.new(shake * 0.5, -0.85 + math.abs(shake) * 0.2, math.cos(now * 28) * 0.4)
			moveBobber(bobberModel, bobberPos, shake * 0.45)
			if math.random() < 0.25 then
				splashEmitter:Emit(4)
			end
			if lineBeam then
				lineBeam.CurveSize0 = 0.35
				lineBeam.CurveSize1 = 0.35
			end
			if phaseTime >= biteWindow then
				-- Terlambat menyentak -> ikan kabur!
				finished = true
				biteAlertBB.Enabled = false
				if fishingRemote then
					fishingRemote:FireServer({ Action = "Finish", Quality = "Miss" })
				end
				cleanupSession(false)
				return
			end
		elseif phase == "REELING" then
			totalReelSeconds += cdt

			-- Fisika Minigame Tarik-Ulur (Stardew Valley / Fisch feel!)
			local accel = if isHoldingReel then 2.35 else -2.15
			zoneVel = math.clamp(zoneVel + accel * cdt, -1.15, 1.15)
			zonePos += zoneVel * cdt
			if zonePos < 0 then
				zonePos = 0
				zoneVel = math.max(0, -zoneVel * 0.25)
			elseif zonePos + zoneWidth > 1 then
				zonePos = 1 - zoneWidth
				zoneVel = math.min(0, -zoneVel * 0.25)
			end

			-- Pergerakan ikan organik berliku di sungai
			fishDartTimer -= cdt
			if fishDartTimer <= 0 then
				fishDartTimer = 0.55 + math.random() * 0.95
				fishTarget = 0.08 + math.random() * 0.84
			end
			local fDelta = fishTarget - fishPos
			local fStep = math.clamp(fDelta, -fishSpeed * cdt, fishSpeed * cdt)
			fishPos = math.clamp(fishPos + fStep + math.sin(now * 6.5) * 0.06 * cdt, 0.04, 0.96)

			local inside = (fishPos >= zonePos - 0.015) and (fishPos <= zonePos + zoneWidth + 0.015)
			if inside then
				inZoneSeconds += cdt
				catchProgress = math.min(1, catchProgress + cdt * 0.24)
				hud.CatchZone.BackgroundColor3 = Color3.fromRGB(78, 224, 134)
				hud.ZoneStroke.Color = Color3.fromRGB(204, 255, 218)
			else
				catchProgress = math.max(0, catchProgress - cdt * 0.14)
				hud.CatchZone.BackgroundColor3 = Color3.fromRGB(232, 134, 68)
				hud.ZoneStroke.Color = Color3.fromRGB(255, 206, 148)
			end

			hud.CatchZone.Position = UDim2.fromScale(zonePos, 0)
			hud.FishIcon.Position = UDim2.fromScale(fishPos, 0.5)
			hud.ProgFill.Size = UDim2.fromScale(math.max(0.02, catchProgress), 1)
			hud.ProgFill.BackgroundColor3 = if catchProgress >= 0.72
				then Color3.fromRGB(252, 208, 72)
				elseif inside then Color3.fromRGB(84, 218, 138)
				else Color3.fromRGB(232, 108, 78)
			hud.ProgLbl.Text = "Tangkapan: " .. tostring(math.floor(catchProgress * 100)) .. "%"
			hud.ReelHoldBtn.BackgroundColor3 = if isHoldingReel then Color3.fromRGB(54, 188, 118) else Color3.fromRGB(46, 134, 178)
			hud.ReelHoldBtn.Text = if isHoldingReel then "⚡ MENGGULUNG REEL... (LEPAS UNTUK ULUR)" else "🎣 TAHAN UNTUK TARIK (SENTUH / KLIK / SPASI)"

			-- Animasi Tarik-Ulur Dinamis Penuh Tenaga (Tubuh condong menarik joran ke belakang + tangan kiri memutar reel melingkar!)
			local tug = math.sin(now * 11)
			local crankRate = if isHoldingReel then 14.0 else 3.5
			reelCrankAngle += cdt * crankRate
			local leanBack = if isHoldingReel then -24 else -8
			local pullRaise = if isHoldingReel then 28 else -4
			local swayX = (fishPos - 0.5) * 32

			targetWaist = CFrame.Angles(math.rad(leanBack + tug * 4.5), math.rad(swayX * 0.65), math.rad(-swayX * 0.28))
			targetNeck = CFrame.Angles(math.rad(-leanBack * 0.45 - 6), math.rad(swayX * 0.40), 0)
			targetRSh = CFrame.Angles(math.rad(78 + pullRaise + tug * 10), math.rad(swayX * 0.45), math.rad(-10))
			targetREl = CFrame.Angles(math.rad(42 + (if isHoldingReel then 22 else 4) + tug * 6), 0, 0)
			-- Tangan kiri memutar gagang reel secara melingkar mulus!
			local crankSin = math.sin(reelCrankAngle)
			local crankCos = math.cos(reelCrankAngle)
			targetLSh = CFrame.Angles(math.rad(56 + crankSin * 18), math.rad(34 + crankCos * 14), math.rad(-14))
			targetLEl = CFrame.Angles(math.rad(76 + crankCos * 22), 0, 0)
			targetHip = 14 + (if isHoldingReel then 10 else 2)
			targetKnee = -22 - (if isHoldingReel then 14 else 4)
			targetRodBend = 0.52 + (if isHoldingReel then 0.28 else 0.08) + tug * 0.08

			-- Pelampung bergerak ditarik ikan melintasi air sungai & makin dekat ke dermaga saat progres naik!
			local pullCloser = catchProgress * 7.5
			local lateral = (fishPos - 0.5) * 8.5
			bobberPos = waterPos - lookDir * pullCloser + rightDir * lateral + Vector3.new(0, -0.45 + math.sin(now * 22) * 0.22, 0)
			moveBobber(bobberModel, bobberPos, tug * 0.55)
			if math.random() < 0.30 then
				splashEmitter:Emit(5)
			end
			if lineBeam then
				lineBeam.CurveSize0 = 0.2
				lineBeam.CurveSize1 = 0.2
			end
			-- Kamera ikut mencondong dinamis mengikuti ketegangan tarik-ulur!
			targetCamPos = baseCamPos - lookDir * 0.8 + rightDir * (lateral * 0.14) + Vector3.new(0, 0.3, 0)
			targetCamLook = standPos:Lerp(bobberPos, 0.48) + Vector3.new(0, 1.0, 0)

			if catchProgress >= 1 and not finished then
				finished = true
				phase = "CELEBRATE"
				phaseTime = 0
				local accuracy = inZoneSeconds / math.max(0.1, totalReelSeconds)
				local quality = if accuracy >= 0.72 then "Great" else "Good"
				hud.Track.Visible = false
				hud.ProgBg.Visible = false
				hud.ReelHoldBtn.Visible = false
				hud.Card.Size = UDim2.fromOffset(440, 118)
				hud.ActionBtn.Visible = true
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(64, 178, 102)
				hud.ActionBtn.Text = if quality == "Great" then "✨ SEMPURNA! Ikan Berhasil Ditangkap!" else "🎣 Berhasil Menangkap Ikan!"
				hud.Title.Text = "🎉 Tangkapan Berhasil!"
				hud.Hint.Text = "Ikan segar melompat naik ke dermaga!"
				splashEmitter:Emit(36)
				AudioController.PlaySFX("FishCatch")
				spawnLeaping3DFish(bobberPos, standPos + Vector3.new(0, 3.2, 0), quality)
				if fishingRemote then
					fishingRemote:FireServer({ Action = "Finish", Quality = quality })
				end
			elseif catchProgress <= 0 and not finished then
				finished = true
				AudioController.PlaySFX("Alert")
				if fishingRemote then
					fishingRemote:FireServer({ Action = "Finish", Quality = "Miss" })
				end
				cleanupSession(false)
				return
			end
		elseif phase == "CELEBRATE" then
			-- Pose selebrasi: mengangkat joran tinggi ke langit penuh semangat!
			local a = math.clamp(phaseTime / 0.45, 0, 1)
			targetWaist = CFrame.Angles(math.rad(-14 * a), math.rad(10 * a), 0)
			targetNeck = CFrame.Angles(math.rad(14 * a), 0, 0)
			targetRSh = CFrame.Angles(math.rad(128 * a), math.rad(12 * a), math.rad(14 * a))
			targetREl = CFrame.Angles(math.rad(28 * a), 0, 0)
			targetLSh = CFrame.Angles(math.rad(96 * a), math.rad(-16 * a), math.rad(-24 * a))
			targetLEl = CFrame.Angles(math.rad(36 * a), 0, 0)
			targetHip = 0
			targetKnee = 0
			targetRodBend = 0.08
			if rodTipAtt then
				bobberPos = rodTipAtt.WorldPosition + Vector3.new(0, -1.6, 0)
				moveBobber(bobberModel, bobberPos, 0)
			end
			if phaseTime >= 1.35 then
				cleanupSession(false)
				return
			end
		end

		-- 2. Terapkan Interpolasi Halus ke Seluruh Sendi Tubuh (0% gerakan patah/kaku!)
		curWaist = curWaist:Lerp(targetWaist, smooth)
		curNeck = curNeck:Lerp(targetNeck, smooth)
		curRSh = curRSh:Lerp(targetRSh, smooth)
		curREl = curREl:Lerp(targetREl, smooth)
		curLSh = curLSh:Lerp(targetLSh, smooth)
		curLEl = curLEl:Lerp(targetLEl, smooth)
		curHipBend += (targetHip - curHipBend) * smooth
		curKneeBend += (targetKnee - curKneeBend) * smooth
		rodBendAngle += (targetRodBend - rodBendAngle) * (1 - math.exp(-cdt * 14))

		-- 2. Terapkan Interpolasi Halus langsung ke Motor6D.C0 (100% PASTI BERGERAK & TIDAK PERNAH TERTIMPA IDLE ROBLOX!)
		local function applyC0(m: Motor6D?, offset: CFrame)
			if m and m.Parent and origC0[m] then
				m.C0 = origC0[m] * offset
				m.Transform = CFrame.identity
			end
		end

		if joints.IsR15 then
			applyC0(joints.Waist, curWaist)
			applyC0(joints.Neck, curNeck)
			applyC0(joints.RShoulder, curRSh)
			applyC0(joints.RElbow, curREl)
			applyC0(joints.LShoulder, curLSh)
			applyC0(joints.LElbow, curLEl)
			applyC0(joints.RHip, CFrame.Angles(math.rad(curHipBend), 0, math.rad(3)))
			applyC0(joints.LHip, CFrame.Angles(math.rad(curHipBend), 0, math.rad(-3)))
			applyC0(joints.RKnee, CFrame.Angles(math.rad(curKneeBend), 0, 0))
			applyC0(joints.LKnee, CFrame.Angles(math.rad(curKneeBend), 0, 0))
		else
			applyC0(joints.RootJoint, curWaist)
			applyC0(joints.Neck, curNeck)
			applyC0(joints.RShoulder, curRSh)
			applyC0(joints.LShoulder, curLSh)
		end

		-- Lenturkan ujung joran & putar gagang reel secara nyata!
		if tipFlexWeld and tipFlexWeld.Parent then
			tipFlexWeld.C0 = CFrame.new(1.85, 0, 0) * CFrame.Angles(0, 0, -rodBendAngle)
		end
		if reelCrankWeld and reelCrankWeld.Parent then
			reelCrankWeld.C0 = CFrame.new(0.24, 0, 0) * CFrame.Angles(reelCrankAngle, 0, 0) * CFrame.new(0, 0.12, 0)
		end

		-- Update kamera sinematik lembut
		if cam then
			local desiredCam = CFrame.lookAt(targetCamPos, targetCamLook)
			currentCamCF = currentCamCF:Lerp(desiredCam, 1 - math.exp(-cdt * 6.0))
			cam.CFrame = currentCamCF
		end
	end))
end

return FishingController
