--!strict
-- StarterPlayerScripts/Controllers/FishingController.luau
-- Minigame Memancing 3D Gaya "Fish It!" (Super Responsif + 0% Stuck 99%!):
--   * Setiap ketukan / klik / Spasi LANGSUNG memicu visualisasi nyata:
--     1. Joran 3D (rodGripWeld + upperTip) menyentak tajam ke atas-belakang + melengkung ekstrem!
--     2. Avatar menarik dengan seluruh tubuh (pinggang, bahu, siku, lutut condong ke belakang + tangan kiri memutar reel!).
--     3. Ikan 3D yang meronta-ronta di sungai + cincin riak air melebar + cipratan air meledak di permukaan sungai!
--     4. Tali pancing menyala tegang bergetar + guncangan kamera mikro + teks pop 3D ("TARIK!" / "⭐ TARIK EMAS!").
--   * Selesai 100% langsung memicu tangkapan (fix bug stuck 99%!) & menyimpan ikan (termasuk SECRET!) ke Backpack!

local Debris = game:GetService("Debris")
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
local lastStandPos = Vector3.zero
local lastBobberPos = Vector3.zero
local onServerCaughtCallback: ((any) -> ())? = nil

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

-- Riak Cincin Air 3D Melebar di Permukaan Sungai (ciri khas visual tarikan Fish It!)
local function spawnWaterRippleRing(pos: Vector3, isGold: boolean)
	local ring = Instance.new("Part")
	ring.Name = "FishingRippleRing"
	ring.Anchored = true
	ring.CanCollide = false
	ring.CastShadow = false
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = if isGold then Color3.fromRGB(255, 224, 112) else Color3.fromRGB(218, 246, 255)
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.10, 1.8, 1.8)
	ring.CFrame = CFrame.new(pos.X, -1.68, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.04, if isGold then 10.5 else 7.8, if isGold then 10.5 else 7.8),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.62)
end

-- Teks 3D pop singkat tepat di atas air sungai saat pemain menyentak joran!
local function spawnWaterPopText(pos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Name = "FishPullPop"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = pos + Vector3.new((math.random() - 0.5) * 1.8, 1.5, (math.random() - 0.5) * 1.8)
	anchor.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 38)
	bb.StudsOffset = Vector3.new(0, 0.4, 0)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(16, 22, 26)
	lbl.TextStrokeTransparency = 0.1
	lbl.Text = text
	lbl.Parent = bb

	TweenService:Create(bb, TweenInfo.new(0.72, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		StudsOffset = Vector3.new(0, 4.4, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.72, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 0.80)
end

-- Bangun Joran Pancing 3D Realistis Bertingkat (Lv.1 Bambu -> Lv.2 Karbon -> Lv.3 Emas Harmoni!)
local function build3DFishingRod(char: Model, rodLevel: number): (Model?, Attachment?, Weld?, Weld?, Weld?, CFrame)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return nil, nil, nil, nil, nil, CFrame.identity
	end

	local rod = Instance.new("Model")
	rod.Name = "JoranPancing3D"
	rod.Parent = char

	local isR15 = char:FindFirstChild("RightHand") ~= nil
	local rodDir = Vector3.new(0, -0.78, -0.62).Unit
	local aimCF = CFrame.lookAt(Vector3.zero, rodDir) * CFrame.Angles(0, math.rad(90), 0)
	local baseGripCF = if isR15
		then (CFrame.new(0, -0.18, -0.10) * aimCF)
		else (CFrame.new(0, -0.95, -0.22) * aimCF)

	local corkCol = if rodLevel >= 3 then Color3.fromRGB(96, 62, 34) elseif rodLevel == 2 then Color3.fromRGB(38, 44, 52) else Color3.fromRGB(192, 152, 102)
	local rodWood = if rodLevel >= 3 then Color3.fromRGB(238, 194, 68) elseif rodLevel == 2 then Color3.fromRGB(48, 62, 78) else Color3.fromRGB(118, 76, 44)
	local tipWood = if rodLevel >= 3 then Color3.fromRGB(255, 224, 118) elseif rodLevel == 2 then Color3.fromRGB(92, 168, 214) else Color3.fromRGB(174, 132, 82)
	local brassCol = if rodLevel >= 3 then Color3.fromRGB(255, 216, 78) elseif rodLevel == 2 then Color3.fromRGB(82, 164, 224) else Color3.fromRGB(224, 184, 84)
	local chromeCol = if rodLevel >= 3 then Color3.fromRGB(255, 236, 156) else Color3.fromRGB(218, 226, 232)
	local rodMat = if rodLevel >= 2 then Enum.Material.Metal else Enum.Material.Wood

	local grip = makeRodPart(rod, "CorkGrip", Vector3.new(1.5, 0.25, 0.25), corkCol, Enum.Material.Wood, Enum.PartType.Cylinder)
	local rodGripWeld = weldPart(hand, grip, baseGripCF)

	local reelBody = makeRodPart(rod, "ReelSpool", Vector3.new(0.45, 0.48, 0.48), brassCol, Enum.Material.Metal, Enum.PartType.Cylinder)
	weldPart(grip, reelBody, CFrame.new(0.28, -0.28, 0) * CFrame.Angles(0, math.rad(90), 0))

	local reelCrank = makeRodPart(rod, "ReelCrank", Vector3.new(0.10, 0.40, 0.10), chromeCol, Enum.Material.Metal)
	local reelCrankWeld = weldPart(reelBody, reelCrank, CFrame.new(0.24, 0.12, 0))

	local lowerRod = makeRodPart(rod, "LowerBlank", Vector3.new(4.1, 0.15, 0.15), rodWood, rodMat, Enum.PartType.Cylinder)
	weldPart(grip, lowerRod, CFrame.new(2.7, 0, 0))

	for _, gx in ipairs({ 0.2, 1.5, 2.9 }) do
		local ring = makeRodPart(rod, "GuideRing", Vector3.new(0.07, 0.25, 0.25), chromeCol, Enum.Material.Metal, Enum.PartType.Cylinder)
		weldPart(lowerRod, ring, CFrame.new(gx - 1.2, -0.13, 0) * CFrame.Angles(0, math.rad(90), 0))
	end

	local upperTip = makeRodPart(rod, "UpperFlexTip", Vector3.new(4.2, 0.10, 0.10), tipWood, if rodLevel >= 3 then Enum.Material.Neon else rodMat, Enum.PartType.Cylinder)
	local tipFlexWeld = weldPart(lowerRod, upperTip, CFrame.new(2.0, 0, 0))
	tipFlexWeld.C0 = CFrame.new(2.0, 0, 0)
	tipFlexWeld.C1 = CFrame.new(-2.05, 0, 0)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTipAttachment"
	tipAtt.Position = Vector3.new(2.05, 0, 0)
	tipAtt.Parent = upperTip

	return rod, tipAtt, rodGripWeld, tipFlexWeld, reelCrankWeld, baseGripCF
end

-- Bangun Ikan 3D Meronta di Dalam Air (Fish It! Visual — terlihat berjuang & terciprat air saat ditarik!)
local function buildStrugglingWaterFish(startPos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "StrugglingFish3D"
	m.Parent = Workspace

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.75, 0.90, 2.35)
	body.Color = Color3.fromRGB(48, 128, 162)
	body.Material = Enum.Material.SmoothPlastic
	body.Transparency = 1 -- muncul hanya saat fase REELING!
	body.Anchored = true
	body.CanCollide = false
	body.CastShadow = false
	body.Position = startPos + Vector3.new(0, -0.7, 0)
	body.Parent = m
	m.PrimaryPart = body
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = body

	local tail = Instance.new("Part")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.16, 0.95, 0.90)
	tail.Color = Color3.fromRGB(72, 168, 198)
	tail.Material = Enum.Material.SmoothPlastic
	tail.Transparency = 1
	tail.Anchored = true
	tail.CanCollide = false
	tail.CastShadow = false
	tail.Position = startPos + Vector3.new(0, -0.7, 1.3)
	tail.Parent = m

	return m
end

-- Bangun Pelampung 3D Merah-Putih + Cipratan Air & Percikan Emas
local function build3DBobber(startPos: Vector3): (Model, BasePart, Attachment, ParticleEmitter, ParticleEmitter, BillboardGui)
	local m = Instance.new("Model")
	m.Name = "PelampungPancing3D"
	m.Parent = Workspace

	local core = Instance.new("Part")
	core.Name = "BobberCore"
	core.Size = Vector3.new(0.76, 0.76, 0.76)
	core.Shape = Enum.PartType.Ball
	core.Color = Color3.fromRGB(232, 58, 48)
	core.Material = Enum.Material.SmoothPlastic
	core.Anchored = true
	core.CanCollide = false
	core.CastShadow = false
	core.Position = startPos
	core.Parent = m
	m.PrimaryPart = core

	local lowerWhite = Instance.new("Part")
	lowerWhite.Name = "BobberBottom"
	lowerWhite.Size = Vector3.new(0.70, 0.38, 0.70)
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
	antenna.Size = Vector3.new(0.11, 0.82, 0.11)
	antenna.Color = Color3.fromRGB(255, 228, 92)
	antenna.Material = Enum.Material.Neon
	antenna.Anchored = true
	antenna.CanCollide = false
	antenna.CastShadow = false
	antenna.Position = startPos + Vector3.new(0, 0.56, 0)
	antenna.Parent = m

	local bAtt = Instance.new("Attachment")
	bAtt.Name = "BobberAttachment"
	bAtt.Position = Vector3.new(0, 0.84, 0)
	bAtt.Parent = core

	local splash = Instance.new("ParticleEmitter")
	splash.Name = "WaterSplash"
	splash.Color = ColorSequence.new(Color3.fromRGB(228, 248, 255))
	splash.LightEmission = 0.35
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.52),
		NumberSequenceKeypoint.new(1, 0.06),
	})
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Lifetime = NumberRange.new(0.45, 0.90)
	splash.Speed = NumberRange.new(8, 17)
	splash.SpreadAngle = Vector2.new(60, 60)
	splash.Acceleration = Vector3.new(0, -28, 0)
	splash.Rate = 0
	splash.Parent = core

	local goldSparks = Instance.new("ParticleEmitter")
	goldSparks.Name = "GoldPullSparks"
	goldSparks.Color = ColorSequence.new(Color3.fromRGB(255, 224, 86))
	goldSparks.LightEmission = 1
	goldSparks.Size = NumberSequence.new(0.42, 0)
	goldSparks.Lifetime = NumberRange.new(0.4, 0.85)
	goldSparks.Speed = NumberRange.new(9, 18)
	goldSparks.SpreadAngle = Vector2.new(75, 75)
	goldSparks.Rate = 0
	goldSparks.Parent = core

	local alertBB = Instance.new("BillboardGui")
	alertBB.Name = "BiteAlert"
	alertBB.Size = UDim2.fromOffset(122, 68)
	alertBB.StudsOffset = Vector3.new(0, 3.0, 0)
	alertBB.AlwaysOnTop = true
	alertBB.Enabled = false
	alertBB.Parent = core

	local alertLbl = Instance.new("TextLabel")
	alertLbl.Size = UDim2.fromScale(1, 1)
	alertLbl.BackgroundTransparency = 1
	alertLbl.Font = Enum.Font.GothamBlack
	alertLbl.TextScaled = true
	alertLbl.TextColor3 = Color3.fromRGB(255, 224, 72)
	alertLbl.TextStrokeColor3 = Color3.fromRGB(148, 36, 28)
	alertLbl.TextStrokeTransparency = 0.05
	alertLbl.Text = "!"
	alertLbl.Parent = alertBB

	return m, core, bAtt, splash, goldSparks, alertBB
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
		ant.CFrame = cf * CFrame.new(0, 0.56, 0)
	end
end

-- Ikan 3D Melompat Keluar dari Sungai Menuju Pemain (termasuk IKAN SECRET raksasa berkilau!)
local function spawnLeaping3DFish(fromPos: Vector3, toPos: Vector3, fishInfo: any)
	local fish = Instance.new("Model")
	fish.Name = "IkanTangkapan3D"
	fish.Parent = Workspace

	local sc = if fishInfo and type(fishInfo.ModelScale) == "number" then fishInfo.ModelScale else 1.25
	local mainCol = if fishInfo and typeof(fishInfo.Color) == "Color3" then fishInfo.Color else Color3.fromRGB(244, 122, 46)
	local accentCol = if fishInfo and typeof(fishInfo.AccentColor) == "Color3" then fishInfo.AccentColor else Color3.fromRGB(255, 232, 138)
	local isSecret = fishInfo and fishInfo.Rarity == "SECRET"

	local body = Instance.new("Part")
	body.Size = Vector3.new(0.62 * sc, 0.80 * sc, 1.90 * sc)
	body.Color = mainCol
	body.Material = if isSecret then Enum.Material.Neon else Enum.Material.SmoothPlastic
	body.Reflectance = 0.25
	body.Anchored = true
	body.CanCollide = false
	body.CastShadow = false
	body.Position = fromPos
	body.Parent = fish
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = body

	local tail = Instance.new("Part")
	tail.Size = Vector3.new(0.14 * sc, 0.82 * sc, 0.74 * sc)
	tail.Color = accentCol
	tail.Material = if isSecret then Enum.Material.Neon else Enum.Material.SmoothPlastic
	tail.Anchored = true
	tail.CanCollide = false
	tail.CastShadow = false
	tail.Parent = fish

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accentCol),
		ColorSequenceKeypoint.new(1, mainCol),
	})
	sparkle.LightEmission = 1
	sparkle.Size = NumberSequence.new(if isSecret then 0.65 else 0.30, 0.04)
	sparkle.Lifetime = NumberRange.new(0.45, 0.95)
	sparkle.Rate = if isSecret then 65 else 28
	sparkle.Speed = NumberRange.new(2.5, if isSecret then 9.0 else 4.5)
	sparkle.Parent = body

	if isSecret then
		local light = Instance.new("PointLight")
		light.Color = mainCol
		light.Brightness = 4
		light.Range = 22
		light.Parent = body
	end

	task.spawn(function()
		local dur = if isSecret then 1.35 else 1.0
		local arcH = if isSecret then 9.2 else 6.8
		local t0 = os.clock()
		while fish.Parent do
			local a = math.clamp((os.clock() - t0) / dur, 0, 1)
			local p = fromPos:Lerp(toPos, a) + Vector3.new(0, math.sin(a * math.pi) * arcH, 0)
			local nextA = math.min(1, a + 0.04)
			local pNext = fromPos:Lerp(toPos, nextA) + Vector3.new(0, math.sin(nextA * math.pi) * arcH, 0)
			local cf = if (pNext - p).Magnitude > 0.01 then CFrame.lookAt(p, pNext) else CFrame.new(p)
			local flop = math.sin(os.clock() * 26) * 0.36
			body.CFrame = cf * CFrame.Angles(0, flop, 0)
			tail.CFrame = body.CFrame * CFrame.new(0, 0, 1.05 * sc) * CFrame.Angles(0, -flop * 1.4, 0)
			if a >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		task.wait(if isSecret then 0.65 else 0.30)
		if fish.Parent then
			fish:Destroy()
		end
	end)
end

-- HUD Minigame Mancing Gaya "Fish It!" — Elegan, Tenang, Kontras Jelas, Ramah HP & Tombol Close "X"
local function buildFishingHUD(spotName: string, onCancel: () -> ())
	local old = playerGui:FindFirstChild("FishingMinigameHUD")
	if old then
		old:Destroy()
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "FishingMinigameHUD"
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 35
	sg.Parent = playerGui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(436, 122)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -86)
	card.BackgroundColor3 = Color3.fromRGB(22, 30, 28)
	card.BackgroundTransparency = 0.14
	card.BorderSizePixel = 0
	card.Parent = sg

	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local hudScale = Instance.new("UIScale")
	hudScale.Scale = math.clamp(math.min(vp.X / 490, vp.Y / 380), 0.84, 1.0)
	hudScale.Parent = card

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 16)
	c.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(198, 182, 138)
	st.Transparency = 0.35
	st.Thickness = 1.6
	st.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -92, 0, 24)
	titleLbl.Position = UDim2.fromOffset(14, 10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.fromRGB(242, 238, 224)
	titleLbl.Text = "🎣 " .. spotName .. " — Melempar Kail..."
	titleLbl.Parent = card

	local cancelBtn = Instance.new("TextButton")
	cancelBtn.Size = UDim2.fromOffset(66, 26)
	cancelBtn.Position = UDim2.new(1, -78, 0, 9)
	cancelBtn.BackgroundColor3 = Color3.fromRGB(168, 62, 56)
	cancelBtn.Font = Enum.Font.GothamBlack
	cancelBtn.TextSize = 12
	cancelBtn.TextColor3 = Color3.fromRGB(252, 248, 244)
	cancelBtn.Text = "X Batal"
	cancelBtn.Parent = card
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 10)
	cc.Parent = cancelBtn
	cancelBtn.MouseButton1Click:Connect(onCancel)

	local hintLbl = Instance.new("TextLabel")
	hintLbl.Size = UDim2.new(1, -28, 0, 18)
	hintLbl.Position = UDim2.fromOffset(14, 34)
	hintLbl.BackgroundTransparency = 1
	hintLbl.Font = Enum.Font.GothamMedium
	hintLbl.TextSize = 11
	hintLbl.TextXAlignment = Enum.TextXAlignment.Left
	hintLbl.TextColor3 = Color3.fromRGB(178, 202, 192)
	hintLbl.Text = "Perhatikan pelampung di sungai..."
	hintLbl.Parent = card

	-- Timing Bar Zona Hijau + Zona Emas (gaya Fish It!)
	local timingTrack = Instance.new("Frame")
	timingTrack.Size = UDim2.new(1, -28, 0, 24)
	timingTrack.Position = UDim2.fromOffset(14, 56)
	timingTrack.BackgroundColor3 = Color3.fromRGB(14, 22, 26)
	timingTrack.BorderSizePixel = 0
	timingTrack.Visible = false
	timingTrack.Parent = card
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 12)
	tc.Parent = timingTrack

	local greenZone = Instance.new("Frame")
	greenZone.Size = UDim2.fromScale(0.48, 1)
	greenZone.Position = UDim2.fromScale(0.26, 0)
	greenZone.BackgroundColor3 = Color3.fromRGB(72, 162, 108)
	greenZone.BorderSizePixel = 0
	greenZone.Parent = timingTrack
	local gzc = Instance.new("UICorner")
	gzc.CornerRadius = UDim.new(0, 10)
	gzc.Parent = greenZone

	local goldZone = Instance.new("Frame")
	goldZone.Size = UDim2.fromScale(0.18, 1)
	goldZone.Position = UDim2.fromScale(0.41, 0)
	goldZone.BackgroundColor3 = Color3.fromRGB(218, 174, 62)
	goldZone.BorderSizePixel = 0
	goldZone.Parent = timingTrack
	local glc = Instance.new("UICorner")
	glc.CornerRadius = UDim.new(0, 8)
	glc.Parent = goldZone

	local needle = Instance.new("Frame")
	needle.Size = UDim2.fromOffset(10, 28)
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.BackgroundColor3 = Color3.fromRGB(252, 250, 242)
	needle.BorderSizePixel = 0
	needle.ZIndex = 6
	needle.Parent = timingTrack
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0, 5)
	nc.Parent = needle
	local ns = Instance.new("UIStroke")
	ns.Color = Color3.fromRGB(24, 34, 32)
	ns.Thickness = 2
	ns.Parent = needle

	-- Bar Progres Tangkapan (0% -> 100%)
	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 18)
	progBg.Position = UDim2.fromOffset(14, 88)
	progBg.BackgroundColor3 = Color3.fromRGB(12, 18, 20)
	progBg.BorderSizePixel = 0
	progBg.Visible = false
	progBg.Parent = card
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 9)
	pc.Parent = progBg

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(0.24, 1)
	progFill.BackgroundColor3 = Color3.fromRGB(78, 174, 114)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	local pfc = Instance.new("UICorner")
	pfc.CornerRadius = UDim.new(0, 9)
	pfc.Parent = progFill

	local progLbl = Instance.new("TextLabel")
	progLbl.Size = UDim2.fromScale(1, 1)
	progLbl.BackgroundTransparency = 1
	progLbl.Font = Enum.Font.GothamBold
	progLbl.TextSize = 11
	progLbl.TextColor3 = Color3.fromRGB(246, 250, 246)
	progLbl.Text = "Tarik Ikan: 24%"
	progLbl.Parent = progBg

	-- Tombol Tarik Besar (Ramah HP & PC)
	local actionBtn = Instance.new("TextButton")
	actionBtn.Size = UDim2.new(1, -28, 0, 44)
	actionBtn.Position = UDim2.fromOffset(14, 64)
	actionBtn.BackgroundColor3 = Color3.fromRGB(54, 118, 146)
	actionBtn.Font = Enum.Font.GothamBlack
	actionBtn.TextSize = 14
	actionBtn.TextColor3 = Color3.fromRGB(248, 250, 248)
	actionBtn.Text = "Menunggu Ikan Menyambar..."
	actionBtn.Visible = true
	actionBtn.Parent = card
	local ac = Instance.new("UICorner")
	ac.CornerRadius = UDim.new(0, 12)
	ac.Parent = actionBtn
	local actionScale = Instance.new("UIScale")
	actionScale.Scale = 1
	actionScale.Parent = actionBtn

	return {
		Gui = sg,
		Card = card,
		Title = titleLbl,
		Hint = hintLbl,
		TimingTrack = timingTrack,
		Needle = needle,
		ProgBg = progBg,
		ProgFill = progFill,
		ProgLbl = progLbl,
		ActionBtn = actionBtn,
		ActionScale = actionScale,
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
			elseif payload.Action == "Caught" and type(payload.Fish) == "table" then
				spawnLeaping3DFish(lastBobberPos, lastStandPos + Vector3.new(0, 3.4, 0), payload.Fish)
				if onServerCaughtCallback then
					onServerCaughtCallback(payload.Fish)
				end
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
	lastStandPos = standPos
	local lookDir = Vector3.new(waterPos.X - standPos.X, 0, waterPos.Z - standPos.Z)
	if lookDir.Magnitude < 0.1 then
		lookDir = Vector3.new(0, 0, 1)
	else
		lookDir = lookDir.Unit
	end
	local rightDir = lookDir:Cross(Vector3.new(0, 1, 0)).Unit

	-- 1. Siapkan Joran 3D (dengan Grip Pivot Weld!), Ikan 3D Meronta di Air, Pelampung, & Sendi Karakter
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

	local rodLevel = math.clamp(math.floor(tonumber(payload.RodLevel) or 1), 1, 3)
	local rodLabel = if rodLevel >= 3 then "Joran Emas Lv.3" elseif rodLevel == 2 then "Joran Karbon Lv.2" else "Joran Bambu Lv.1"
	local pullMult = if rodLevel >= 3 then 1.35 elseif rodLevel == 2 then 1.18 else 1.0
	local decayRate = if rodLevel >= 3 then 0.055 elseif rodLevel == 2 then 0.070 else 0.085

	local rodModel, rodTipAtt, rodGripWeld, tipFlexWeld, reelCrankWeld, baseGripCF = build3DFishingRod(char, rodLevel)
	local bobberStart = hrp.Position + lookDir * 3.5 + Vector3.new(0, 2.2, 0)
	local bobberModel, bobberCore, bobberAtt, splashEmitter, goldSparkEmitter, biteAlertBB = build3DBobber(bobberStart)
	local waterFishModel = buildStrugglingWaterFish(waterPos)

	local lineBeam: Beam? = nil
	if rodTipAtt and bobberAtt then
		local b = Instance.new("Beam")
		b.Name = "FishingLineBeam"
		b.Attachment0 = rodTipAtt
		b.Attachment1 = bobberAtt
		local lineCol = if rodLevel >= 3 then Color3.fromRGB(255, 228, 128) elseif rodLevel == 2 then Color3.fromRGB(148, 224, 255) else Color3.fromRGB(238, 248, 255)
		b.Color = ColorSequence.new(lineCol)
		b.Transparency = NumberSequence.new(0.12)
		b.Width0 = 0.065
		b.Width1 = 0.065
		b.CurveSize0 = 2.0
		b.CurveSize1 = 1.5
		b.FaceCamera = true
		b.Segments = 14
		b.Parent = bobberCore
		lineBeam = b
	end

	-- 2. Kamera 3/4 Samping ala Fish It! (memperlihatkan jelas avatar, joran melengkung, tali, & ikan meronta di sungai!)
	local cam = Workspace.CurrentCamera
	local prevCamType = if cam then cam.CameraType else Enum.CameraType.Custom
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local baseCamPos = standPos - lookDir * 5.2 + rightDir * 4.8 + Vector3.new(0, 3.9, 0)
	local baseCamTarget = standPos + lookDir * 7.2 + Vector3.new(0, 0.2, 0)
	local currentCamCF = if cam then cam.CFrame else CFrame.lookAt(baseCamPos, baseCamTarget)

	-- 3. State Mesin Memancing
	local phase = "WINDUP"
	local phaseTime = 0
	local waitDuration = math.max(1.0, (1.8 + math.random() * 1.8) - (rodLevel - 1) * 0.45)
	local biteWindow = 2.6 + (rodLevel - 1) * 0.45
	local reelCrankAngle = 0
	local rodBendAngle = 0
	local rodWhipAngle = 0

	local needlePos = 0.5
	local needleDir = 1
	local needleSpeed = 1.10 + math.random() * 0.42
	local catchProgress = 0.24
	local pullImpulse = 0
	local goldenHits = 0
	local totalPulls = 0
	local finished = false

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
	local bobberPos = bobberStart

	local function setWaterFishVisible(vis: boolean)
		for _, d in ipairs(waterFishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = if vis then 0.22 else 1
			end
		end
	end

	local function cleanupSession(sendCancel: boolean)
		if not isFishing then
			return
		end
		isFishing = false
		activeCleanup = nil
		onServerCaughtCallback = nil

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
		if waterFishModel and waterFishModel.Parent then
			waterFishModel:Destroy()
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

	hud = buildFishingHUD(spotName .. " • " .. rodLabel, function()
		AudioController.PlaySFX("Click")
		cleanupSession(true)
	end)

	onServerCaughtCallback = function(fishInfo: any)
		if hud and hud.Title and hud.Title.Parent then
			local isSec = fishInfo.Rarity == "SECRET"
			hud.Title.Text = if isSec
				then ("🌟 IKAN SECRET! " .. tostring(fishInfo.Icon) .. " " .. tostring(fishInfo.DisplayName))
				else ("🎒 Masuk Backpack: " .. tostring(fishInfo.Icon) .. " " .. tostring(fishInfo.DisplayName))
			hud.Hint.Text = string.format("[%s] %.1f kg • Tersimpan di Backpack (Tas)!", tostring(fishInfo.Rarity), tonumber(fishInfo.WeightKg) or 1.0)
			hud.ActionBtn.BackgroundColor3 = if isSec then Color3.fromRGB(142, 68, 198) else Color3.fromRGB(64, 146, 94)
			hud.ActionBtn.Text = if isSec then "🌟 IKAN SECRET TERSIMPAN DI TAS!" else "Tersimpan di Backpack (Tas)!"
		end
	end

	-- Fungsi penyelesai tangkapan (100% langsung dipanggil saat progress >= 0.995 -> FIX STUCK 99%!)
	local function triggerCatchSuccess()
		if finished then
			return
		end
		finished = true
		catchProgress = 1
		phase = "CELEBRATE"
		phaseTime = 0
		setWaterFishVisible(false)
		lastBobberPos = bobberPos

		local quality = if goldenHits >= 2 or (totalPulls > 0 and (goldenHits / totalPulls) >= 0.35) then "Great" else "Good"
		hud.ProgFill.Size = UDim2.fromScale(1, 1)
		hud.ProgLbl.Text = "Tarik Ikan: 100%!"
		hud.TimingTrack.Visible = false
		hud.ProgBg.Visible = false
		hud.Card.Size = UDim2.fromOffset(436, 122)
		hud.ActionBtn.Position = UDim2.fromOffset(14, 64)
		hud.ActionBtn.Size = UDim2.new(1, -28, 0, 44)
		hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(64, 146, 94)
		hud.ActionBtn.Text = "Berhasil! Ikan Masuk ke Backpack..."
		hud.Title.Text = "🎉 Tangkapan Berhasil (100%)!"
		hud.Hint.Text = "Ikan melompat naik dari sungai!"
		splashEmitter:Emit(48)
		goldSparkEmitter:Emit(36)
		spawnWaterRippleRing(bobberPos, true)
		AudioController.PlaySFX("FishCatch")
		if fishingRemote then
			fishingRemote:FireServer({ Action = "Finish", Quality = quality })
		end
	end

	local lastPullTime = 0

	local function performPullAction()
		local now = os.clock()
		if now - lastPullTime < 0.11 then
			return
		end
		lastPullTime = now

		if phase == "BITING" then
			phase = "REELING"
			phaseTime = 0
			biteAlertBB.Enabled = false
			setWaterFishVisible(true)
			pullImpulse = 1.0
			splashEmitter:Emit(32)
			spawnWaterRippleRing(bobberPos, true)
			AudioController.PlaySFX("Success")
			spawnWaterPopText(bobberPos, "KENA!", Color3.fromRGB(255, 224, 78))

			hud.Card.Size = UDim2.fromOffset(436, 170)
			hud.Title.Text = "🎣 TARIK IKANNYA! Ketuk di Zona Emas!"
			hud.Hint.Text = "Ketuk tombol TARIK / Klik / Spasi berulang hingga 100%!"
			hud.TimingTrack.Visible = true
			hud.ProgBg.Visible = true
			hud.ActionBtn.Position = UDim2.fromOffset(14, 114)
			hud.ActionBtn.Size = UDim2.new(1, -28, 0, 44)
			hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(68, 148, 96)
			hud.ActionBtn.Text = "🎣 TARIK PANCING! (KLIK / SENTUH / SPASI)"
			return
		end

		if phase == "REELING" and not finished then
			totalPulls += 1
			pullImpulse = 1.0
			reelCrankAngle += 3.2

			hud.ActionScale.Scale = 0.92
			TweenService:Create(hud.ActionScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

			local distFromCenter = math.abs(needlePos - 0.5)
			if distFromCenter <= 0.11 then
				goldenHits += 1
				local gain = math.min(0.36, 0.25 * pullMult)
				catchProgress = math.min(1, catchProgress + gain)
				splashEmitter:Emit(32)
				goldSparkEmitter:Emit(26)
				spawnWaterRippleRing(bobberPos, true)
				AudioController.PlaySFX("Success")
				spawnWaterPopText(bobberPos, "⭐ TARIK EMAS! +" .. tostring(math.floor(gain * 100)) .. "%", Color3.fromRGB(255, 226, 78))
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(204, 156, 46)
			elseif distFromCenter <= 0.25 then
				local gain = math.min(0.25, 0.17 * pullMult)
				catchProgress = math.min(1, catchProgress + gain)
				splashEmitter:Emit(24)
				spawnWaterRippleRing(bobberPos, false)
				AudioController.PlaySFX("Click")
				spawnWaterPopText(bobberPos, "TARIK KUAT! +" .. tostring(math.floor(gain * 100)) .. "%", Color3.fromRGB(132, 242, 162))
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(64, 156, 98)
			else
				local gain = math.min(0.18, 0.11 * pullMult)
				catchProgress = math.min(1, catchProgress + gain)
				splashEmitter:Emit(16)
				spawnWaterRippleRing(bobberPos, false)
				AudioController.PlaySFX("Compost")
				spawnWaterPopText(bobberPos, "TARIK! +" .. tostring(math.floor(gain * 100)) .. "%", Color3.fromRGB(178, 232, 255))
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(58, 132, 168)
			end

			-- CEK LANGSUNG 100% SEBELUM DECAY FRAME BERIKUTNYA (FIX STUCK 99%!)
			if catchProgress >= 0.995 then
				triggerCatchSuccess()
			end
		end
	end

	table.insert(connections, hud.ActionBtn.MouseButton1Down:Connect(function()
		performPullAction()
	end))

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape then
			cleanupSession(true)
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			performPullAction()
		elseif (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not processed then
			performPullAction()
		end
	end))

	table.insert(connections, hum.Died:Connect(function()
		cleanupSession(true)
	end))

	-- Loop 60 FPS: Animasi Karakter + Sentakan Joran Grip + Ikan 3D Meronta di Air + Kamera Fish It!
	table.insert(connections, RunService.RenderStepped:Connect(function(dt)
		if not isFishing or not char.Parent then
			cleanupSession(false)
			return
		end
		local cdt = math.min(dt, 0.05)
		phaseTime += cdt
		local now = os.clock()
		local smooth = 1 - math.exp(-cdt * 16.0)
		pullImpulse = math.max(0, pullImpulse - cdt * 3.1)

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
		local targetRodWhip = 0
		local targetCamPos = baseCamPos + Vector3.new(0, breathe * 0.12, 0)
		local targetCamLook = baseCamTarget

		if phase == "WINDUP" then
			local a = math.clamp(phaseTime / 0.40, 0, 1)
			local ease = math.sin(a * math.pi * 0.5)
			targetWaist = CFrame.Angles(math.rad(-14 * ease), math.rad(-28 * ease), math.rad(6 * ease))
			targetNeck = CFrame.Angles(math.rad(8 * ease), math.rad(20 * ease), 0)
			targetRSh = CFrame.Angles(math.rad(145 * ease), math.rad(-14 * ease), math.rad(16 * ease))
			targetREl = CFrame.Angles(math.rad(38 * ease), 0, 0)
			targetLSh = CFrame.Angles(math.rad(46 * ease), math.rad(18 * ease), math.rad(-12 * ease))
			targetLEl = CFrame.Angles(math.rad(48 * ease), 0, 0)
			targetHip = 8 * ease
			targetKnee = -14 * ease
			targetRodBend = -0.22 * ease
			targetRodWhip = 0.55 * ease

			if rodTipAtt then
				bobberPos = rodTipAtt.WorldPosition + Vector3.new(0, -1.2, 0)
				moveBobber(bobberModel, bobberPos, 0)
			end
			if phaseTime >= 0.40 then
				phase = "CAST"
				phaseTime = 0
				bobberStart = if rodTipAtt then rodTipAtt.WorldPosition else (standPos + Vector3.new(0, 5, 0))
				AudioController.PlaySFX("Click")
			end
		elseif phase == "CAST" then
			local a = math.clamp(phaseTime / 0.52, 0, 1)
			local whip = math.sin(math.min(1, a * 1.45) * math.pi * 0.5)
			local settle = math.max(0, (a - 0.55) / 0.45)
			targetWaist = CFrame.Angles(math.rad(18 * whip - 8 * settle), math.rad(14 * whip - 8 * settle), 0)
			targetNeck = CFrame.Angles(math.rad(-10 * whip), math.rad(-8 * whip), 0)
			targetRSh = CFrame.Angles(math.rad(46 + 18 * (1 - whip)), math.rad(6), math.rad(-6))
			targetREl = CFrame.Angles(math.rad(24 + 14 * settle), 0, 0)
			targetLSh = CFrame.Angles(math.rad(42), math.rad(26), math.rad(-14))
			targetLEl = CFrame.Angles(math.rad(68), 0, 0)
			targetHip = 6 * whip
			targetKnee = -10 * whip
			targetRodBend = 0.30 * math.sin(a * math.pi)
			targetRodWhip = -0.35 * whip

			bobberPos = bobberStart:Lerp(waterPos, a) + Vector3.new(0, math.sin(a * math.pi) * 6.5, 0)
			moveBobber(bobberModel, bobberPos, math.sin(a * math.pi) * 0.4)
			targetCamLook = standPos:Lerp(waterPos, 0.55)

			if phaseTime >= 0.52 then
				phase = "WAITING"
				phaseTime = 0
				splashEmitter:Emit(22)
				spawnWaterRippleRing(waterPos, false)
				AudioController.PlaySFX("Compost")
				hud.Title.Text = "🎣 " .. spotName .. " — Menunggu Sambaran"
				hud.Hint.Text = "Tunggu pelampung tenggelam & tanda ! muncul di sungai!"
				hud.ActionBtn.Text = "Menunggu Ikan Menyambar..."
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(54, 118, 146)
			end
		elseif phase == "WAITING" then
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
				lineBeam.Color = ColorSequence.new(Color3.fromRGB(238, 248, 255))
			end
			if phaseTime >= waitDuration then
				phase = "BITING"
				phaseTime = 0
				biteAlertBB.Enabled = true
				splashEmitter:Emit(34)
				spawnWaterRippleRing(bobberPos, true)
				AudioController.PlaySFX("Alert")
				hud.Title.Text = "❗ IKAN MENYAMBAR! TARIK SEKARANG!"
				hud.Hint.Text = "Segera ketuk tombol di bawah atau tekan [SPASI]!"
				hud.ActionBtn.Text = "❗ SENTAK JORAN SEKARANG!"
				hud.ActionBtn.BackgroundColor3 = Color3.fromRGB(206, 118, 42)
			end
		elseif phase == "BITING" then
			local shake = math.sin(now * 36)
			targetWaist = CFrame.Angles(math.rad(-12), math.rad(shake * 5), 0)
			targetNeck = CFrame.Angles(math.rad(-16), 0, 0)
			targetRSh = CFrame.Angles(math.rad(72 + shake * 8), math.rad(6), math.rad(-4))
			targetREl = CFrame.Angles(math.rad(46), 0, 0)
			targetLSh = CFrame.Angles(math.rad(54), math.rad(30), math.rad(-12))
			targetLEl = CFrame.Angles(math.rad(78), 0, 0)
			targetHip = 10
			targetKnee = -18
			targetRodBend = 0.55 + shake * 0.12
			targetRodWhip = 0.25 + shake * 0.12

			bobberPos = waterPos + Vector3.new(shake * 0.65, -0.85 + math.abs(shake) * 0.2, math.cos(now * 28) * 0.45)
			moveBobber(bobberModel, bobberPos, shake * 0.5)
			if math.random() < 0.28 then
				splashEmitter:Emit(5)
			end
			if lineBeam then
				lineBeam.CurveSize0 = 0.2
				lineBeam.CurveSize1 = 0.2
				lineBeam.Color = ColorSequence.new(Color3.fromRGB(255, 224, 112))
			end
			if phaseTime >= biteWindow then
				finished = true
				biteAlertBB.Enabled = false
				if fishingRemote then
					fishingRemote:FireServer({ Action = "Finish", Quality = "Miss" })
				end
				cleanupSession(false)
				return
			end
		elseif phase == "REELING" then
			-- Cek 100% SEBELUM decay agar tidak pernah stuck di 99%!
			if catchProgress >= 0.995 then
				triggerCatchSuccess()
				return
			end

			needlePos += needleDir * needleSpeed * cdt
			if needlePos >= 0.96 then
				needlePos = 0.96
				needleDir = -1
			elseif needlePos <= 0.04 then
				needlePos = 0.04
				needleDir = 1
			end
			hud.Needle.Position = UDim2.fromScale(needlePos, 0.5)

			-- Perlawanan ikan halus (makin ringan dengan Joran Karbon Lv.2 / Emas Lv.3!)
			if pullImpulse <= 0.15 then
				catchProgress = math.max(0, catchProgress - cdt * decayRate)
			end
			hud.ProgFill.Size = UDim2.fromScale(math.max(0.02, catchProgress), 1)
			hud.ProgFill.BackgroundColor3 = if catchProgress >= 0.72
				then Color3.fromRGB(224, 178, 56)
				elseif catchProgress >= 0.35 then Color3.fromRGB(78, 178, 114)
				else Color3.fromRGB(196, 82, 72)
			hud.ProgLbl.Text = "Tarik Ikan: " .. tostring(math.min(100, math.floor(catchProgress * 100 + 0.5))) .. "%"

			-- === VISUALISASI TARIK JORAN 3D GAYA "FISH IT!" (100% Terlihat Dramatis di Setiap Tarikan!) ===
			local tug = math.sin(now * 18)
			local pKick = pullImpulse
			reelCrankAngle += cdt * (6.0 + pKick * 28.0)

			local leanBack = -14 - pKick * 28
			local rodRaise = 72 + pKick * 58 + tug * 7
			local swayX = math.sin(now * 4.8) * 16

			targetWaist = CFrame.Angles(math.rad(leanBack), math.rad(swayX * 0.55 - pKick * 16), math.rad(-swayX * 0.25))
			targetNeck = CFrame.Angles(math.rad(-leanBack * 0.35 - 4), math.rad(swayX * 0.3), 0)
			targetRSh = CFrame.Angles(math.rad(rodRaise), math.rad(swayX * 0.35 - pKick * 12), math.rad(-8 + pKick * 16))
			targetREl = CFrame.Angles(math.rad(36 + pKick * 38), 0, 0)
			local crankSin = math.sin(reelCrankAngle)
			local crankCos = math.cos(reelCrankAngle)
			targetLSh = CFrame.Angles(math.rad(56 + crankSin * 24 + pKick * 16), math.rad(34 + crankCos * 18), math.rad(-14))
			targetLEl = CFrame.Angles(math.rad(74 + crankCos * 28), 0, 0)
			targetHip = 14 + pKick * 16
			targetKnee = -22 - pKick * 20
			targetRodBend = 0.48 + pKick * 0.62 + tug * 0.10
			targetRodWhip = 0.20 + pKick * 0.65

			-- Pelampung + Ikan 3D meronta ditarik makin dekat ke dermaga!
			local pullCloser = catchProgress * 10.5 + pKick * 1.6
			local lateral = math.sin(now * 6.2) * 3.6
			bobberPos = waterPos - lookDir * pullCloser + rightDir * lateral + Vector3.new(0, -0.25 + pKick * 0.95 + math.sin(now * 26) * 0.18, 0)
			lastBobberPos = bobberPos
			moveBobber(bobberModel, bobberPos, tug * 0.55 + pKick * 0.45)

			-- Animasikan Ikan 3D yang meronta-ronta di bawah pelampung!
			local fishThrashYaw = math.sin(now * 22) * 0.65
			local fishWPos = Vector3.new(bobberPos.X, -1.65 + pKick * 0.55, bobberPos.Z)
			local fishBody = waterFishModel:FindFirstChild("Body") :: BasePart?
			local fishTail = waterFishModel:FindFirstChild("Tail") :: BasePart?
			if fishBody then
				fishBody.CFrame = CFrame.lookAt(fishWPos, standPos + Vector3.new(0, -1.65, 0)) * CFrame.Angles(math.rad(-14 - pKick * 25), fishThrashYaw, 0)
				if fishTail then
					fishTail.CFrame = fishBody.CFrame * CFrame.new(0, 0, 1.35) * CFrame.Angles(0, -fishThrashYaw * 1.6, 0)
				end
			end

			if math.random() < (0.24 + pKick * 0.55) then
				splashEmitter:Emit(5)
			end
			if lineBeam then
				lineBeam.CurveSize0 = 0.10
				lineBeam.CurveSize1 = 0.10
				lineBeam.Width0 = 0.065 + pKick * 0.045
				lineBeam.Width1 = 0.065 + pKick * 0.045
				lineBeam.Color = if pKick > 0.20
					then ColorSequence.new(Color3.fromRGB(255, 226, 112))
					else ColorSequence.new(Color3.fromRGB(168, 240, 255))
			end
			-- Kamera mencondong + micro-shake mengikuti sentakan joran!
			local camShake = Vector3.new(math.sin(now * 48) * 0.18 * pKick, math.cos(now * 42) * 0.14 * pKick, 0)
			targetCamPos = baseCamPos - lookDir * (0.5 + pKick * 1.1) + Vector3.new(0, 0.25 + pKick * 0.40, 0) + camShake
			targetCamLook = standPos:Lerp(bobberPos, 0.44) + Vector3.new(0, 0.85, 0)

			if catchProgress <= 0 and not finished then
				finished = true
				setWaterFishVisible(false)
				AudioController.PlaySFX("Alert")
				if fishingRemote then
					fishingRemote:FireServer({ Action = "Finish", Quality = "Miss" })
				end
				cleanupSession(false)
				return
			end
		elseif phase == "CELEBRATE" then
			local a = math.clamp(phaseTime / 0.40, 0, 1)
			targetWaist = CFrame.Angles(math.rad(-16 * a), math.rad(10 * a), 0)
			targetNeck = CFrame.Angles(math.rad(16 * a), 0, 0)
			targetRSh = CFrame.Angles(math.rad(138 * a), math.rad(12 * a), math.rad(14 * a))
			targetREl = CFrame.Angles(math.rad(28 * a), 0, 0)
			targetLSh = CFrame.Angles(math.rad(104 * a), math.rad(-16 * a), math.rad(-24 * a))
			targetLEl = CFrame.Angles(math.rad(36 * a), 0, 0)
			targetHip = 0
			targetKnee = 0
			targetRodBend = 0.08
			targetRodWhip = 0.45 * a
			if rodTipAtt then
				bobberPos = rodTipAtt.WorldPosition + Vector3.new(0, -1.6, 0)
				moveBobber(bobberModel, bobberPos, 0)
			end
			if phaseTime >= 1.95 then
				cleanupSession(false)
				return
			end
		end

		curWaist = curWaist:Lerp(targetWaist, smooth)
		curNeck = curNeck:Lerp(targetNeck, smooth)
		curRSh = curRSh:Lerp(targetRSh, smooth)
		curREl = curREl:Lerp(targetREl, smooth)
		curLSh = curLSh:Lerp(targetLSh, smooth)
		curLEl = curLEl:Lerp(targetLEl, smooth)
		curHipBend += (targetHip - curHipBend) * smooth
		curKneeBend += (targetKnee - curKneeBend) * smooth
		rodBendAngle += (targetRodBend - rodBendAngle) * (1 - math.exp(-cdt * 20))
		rodWhipAngle += (targetRodWhip - rodWhipAngle) * (1 - math.exp(-cdt * 18))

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

		-- Sentak langsung gagang joran & lenturkan ujung joran 3D (100% terlihat nyata!)
		if rodGripWeld and rodGripWeld.Parent then
			rodGripWeld.C0 = baseGripCF * CFrame.Angles(0, 0, rodWhipAngle)
		end
		if tipFlexWeld and tipFlexWeld.Parent then
			tipFlexWeld.C0 = CFrame.new(2.0, 0, 0) * CFrame.Angles(0, 0, -rodBendAngle)
		end
		if reelCrankWeld and reelCrankWeld.Parent then
			reelCrankWeld.C0 = CFrame.new(0.24, 0, 0) * CFrame.Angles(reelCrankAngle, 0, 0) * CFrame.new(0, 0.12, 0)
		end

		if cam then
			local desiredCam = CFrame.lookAt(targetCamPos, targetCamLook)
			currentCamCF = currentCamCF:Lerp(desiredCam, 1 - math.exp(-cdt * 8.0))
			cam.CFrame = currentCamCF
		end
	end))
end

return FishingController
