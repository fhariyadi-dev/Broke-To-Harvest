--!strict
-- StarterPlayerScripts/Controllers/FishingController.luau
-- Minigame memancing gaya "Fish It!":
--   * Pose badan, tangan menggenggam joran, dan joran melengkung dikerjakan FishingRig (IK + pegas halus).
--   * Lempar -> tunggu -> ikan menyambar -> tarik-ulur -> ikan terangkat menggantung di ujung tali.
--   * Setiap ketukan menyentak joran; progres 100% langsung mengirim hasil ke server.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AnimalController = require(script.Parent:WaitForChild("AnimalController"))
local AudioController = require(script.Parent:WaitForChild("AudioController"))
local FishingRig = require(script.Parent:WaitForChild("FishingRig"))

local FishingController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local fishingRemote: RemoteEvent? = nil
local isFishing = false
local activeCleanup: (() -> ())? = nil
local lastStandPos = Vector3.zero
local lastBobberPos = Vector3.zero
local onServerCaughtCallback: ((any) -> ())? = nil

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
				if not isFishing then
					spawnLeaping3DFish(lastBobberPos, lastStandPos + Vector3.new(0, 3.4, 0), payload.Fish)
				end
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

	-- 1. Joran, ikan, dan pelampung
	local rodLevel = math.clamp(math.floor(tonumber(payload.RodLevel) or 1), 1, 3)
	local rodLabel = if rodLevel >= 3 then "Joran Emas Lv.3" elseif rodLevel == 2 then "Joran Karbon Lv.2" else "Joran Bambu Lv.1"
	local pullMult = if rodLevel >= 3 then 1.35 elseif rodLevel == 2 then 1.18 else 1.0
	local decayRate = if rodLevel >= 3 then 0.055 elseif rodLevel == 2 then 0.070 else 0.085

	local rig = FishingRig.new(char, rodLevel, lookDir)
	local rodTipAtt: Attachment = rig.Rod.TipAttachment
	local bobberStart = hrp.Position + lookDir * 5 + Vector3.new(0, 2.2, 0)
	local bobberModel, bobberCore, bobberAtt, splashEmitter, goldSparkEmitter, biteAlertBB = build3DBobber(bobberStart)
	local waterFishModel = buildStrugglingWaterFish(waterPos)
	local hookedFish = AnimalController.SpawnFish(math.random(1, 5), 1.25, nil) -- nil bila mesh tidak tersedia
	if hookedFish then
		hookedFish.Update(CFrame.new(waterPos.X, -60, waterPos.Z), 1 / 60, 0, 0)
	end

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
	local baseCamPos = standPos - lookDir * 5.4 + rightDir * 7.6 + Vector3.new(0, 3.6, 0)
	local baseCamTarget = standPos + lookDir * 5.4 + Vector3.new(0, -0.2, 0)
	local currentCamCF = if cam then cam.CFrame else CFrame.lookAt(baseCamPos, baseCamTarget)

	-- 3. State Mesin Memancing
	local phase = "WINDUP"
	local phaseTime = 0
	local waitDuration = math.max(1.0, (1.8 + math.random() * 1.8) - (rodLevel - 1) * 0.45)
	local biteWindow = 2.6 + (rodLevel - 1) * 0.45

	local needlePos = 0.5
	local needleDir = 1
	local needleSpeed = 1.10 + math.random() * 0.42
	local catchProgress = 0.24
	local pullImpulse = 0
	local goldenHits = 0
	local totalPulls = 0
	local finished = false

	local fightPhase = math.random() * 10
	local fishPos = waterPos
	local fishYaw = 0
	local reeledIn = 0 -- jarak ikan tertarik yang dihaluskan
	local reeledSpeed = 0
	local caughtInfo: any = nil
	local dangleFish: any = nil

	local connections: { RBXScriptConnection } = {}
	local hud: any = nil
	local bobberPos = bobberStart

	local function setWaterFishVisible(vis: boolean)
		if hookedFish then
			if not vis then
				hookedFish.Update(CFrame.new(waterPos.X, -60, waterPos.Z), 1 / 60, 0, 0)
			end
			return
		end
		for _, d in ipairs(waterFishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = if vis then 0.22 else 1
			end
		end
	end

	-- Tali: melengkung kendur saat menunggu, lurus tegang saat ada ikan
	local function updateLine(slack: number, tight: boolean)
		if not lineBeam then
			return
		end
		local from, to = rodTipAtt.WorldPosition, bobberAtt.WorldPosition
		local d = to - from
		local len = math.max(d.Magnitude, 0.1)
		local dir = d / len
		local side = dir:Cross(Vector3.yAxis)
		side = if side.Magnitude > 0.05 then side.Unit else rightDir
		local function aim(att: Attachment, x: Vector3)
			x = x.Unit
			local z = x:Cross(side:Cross(x)).Unit
			att.WorldCFrame = CFrame.fromMatrix(att.WorldPosition, x, z:Cross(x), z)
		end
		aim(rodTipAtt, dir - Vector3.yAxis * slack)
		aim(bobberAtt, dir + Vector3.yAxis * slack)
		lineBeam.CurveSize0 = len * 0.36
		lineBeam.CurveSize1 = len * 0.36
		lineBeam.Color = ColorSequence.new(if tight then Color3.fromRGB(255, 240, 196) else Color3.fromRGB(238, 248, 255))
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

		FishingRig.Destroy(rig)
		if hookedFish then
			hookedFish.Destroy()
		end
		if dangleFish and dangleFish.Destroy then
			dangleFish.Destroy()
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
		caughtInfo = fishInfo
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
		hud.Hint.Text = "Ikan terangkat dari sungai!"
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
			rig.Kick = 1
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
			rig.Kick = 1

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

	-- Loop utama. PreSimulation = tepat sebelum Roblox menerapkan pose sendi avatar.
	table.insert(connections, RunService.PreSimulation:Connect(function(dt)
		if not isFishing or not char.Parent then
			cleanupSession(false)
			return
		end
		local cdt = math.clamp(dt, 1 / 240, 0.05)
		phaseTime += cdt
		local now = os.clock()
		pullImpulse = math.max(0, pullImpulse - cdt * 2.4)

		local pose = "Hold"
		local tension, reeling, fight = 0, 0, 0
		local slack = 0.45
		local targetCamPos = baseCamPos + Vector3.new(math.sin(now * 0.5) * 0.12, math.sin(now * 0.7) * 0.10, 0)
		local targetCamLook = baseCamTarget
		local tip = rodTipAtt.WorldPosition

		if phase == "WINDUP" then
			-- Joran ditarik ke belakang bahu, pelampung berayun di ujung tali
			pose = "Windup"
			slack = 0.02
			bobberPos = bobberPos:Lerp(tip + Vector3.new(0, -1.7, 0), 1 - math.exp(-cdt * 14))
			moveBobber(bobberModel, bobberPos, 0.1)
			if phaseTime >= 0.72 then
				phase = "CAST"
				phaseTime = 0
				AudioController.PlaySFX("Click")
			end
		elseif phase == "CAST" then
			-- Ayun ke depan; tali lepas saat joran melewati arah bidik
			local release = 0.13
			local flight = 0.78
			pose = if phaseTime < 0.42 then "Cast" else "Settle"
			if phaseTime < release then
				bobberPos = bobberPos:Lerp(tip + (tip - bobberPos).Unit * -1.7, 1 - math.exp(-cdt * 20))
				bobberStart = bobberPos
				slack = 0.02
			else
				local a = math.clamp((phaseTime - release) / flight, 0, 1)
				bobberPos = bobberStart:Lerp(waterPos, a) + Vector3.new(0, 4 * a * (1 - a) * 5.2, 0)
				slack = 0.10 + 0.4 * a
				targetCamLook = standPos:Lerp(waterPos, 0.35 + 0.15 * a)
			end
			moveBobber(bobberModel, bobberPos, math.sin(phaseTime * 9) * 0.4)
			if phaseTime >= release + flight then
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
			pose = if phaseTime < 1 then "Settle" else "Hold"
			-- Pelampung hanyut pelan dan sesekali disenggol ikan
			local nibble = math.max(0, math.noise(now * 1.7, 4.2) - 0.22) * 1.6
			local drop = math.exp(-phaseTime * 5) * math.cos(phaseTime * 16) * 0.35
			bobberPos = waterPos + Vector3.new(math.noise(now * 0.35, 1.5) * 1.1, math.sin(now * 2.2) * 0.08 - nibble * 0.3 - drop, math.noise(now * 0.35, 8.5) * 1.1)
			moveBobber(bobberModel, bobberPos, math.sin(now * 1.8) * 0.10 + nibble * math.sin(now * 14) * 0.4)
			tension = nibble * 0.12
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
			pose = "Bite"
			local jerk = 0.5 + 0.5 * math.sin(now * 9 + math.sin(now * 5))
			tension = 0.38 + jerk * 0.3
			slack = 0.04
			local under = 1 - math.exp(-phaseTime * 9)
			bobberPos = waterPos + Vector3.new(math.noise(now * 1.6, 2.5) * 2.0, -0.75 * under - jerk * 0.25, math.noise(now * 1.6, 7.5) * 2.0)
			moveBobber(bobberModel, bobberPos, 0.35 + jerk * 0.2)
			fishPos = bobberPos
			if math.random() < cdt * 14 then
				splashEmitter:Emit(4)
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

			-- Ikan berenang melawan ke kiri-kanan; badan & joran condong melawannya
			pose = "Reel"
			fightPhase += cdt * 1.1
			local sway = math.clamp(math.noise(fightPhase, 5.5) * 2.4, -1, 1)
			fight = sway
			tension = 0.62 + 0.18 * math.abs(sway) + 0.3 * pullImpulse
			reeling = 0.45 + 0.55 * pullImpulse
			slack = 0
			-- Jarak tarikan dihaluskan dengan pegas supaya ikan tidak melompat tiap ketukan
			local goal = catchProgress * 9.5 + pullImpulse * 0.9
			reeledSpeed += ((goal - reeledIn) * 26 - reeledSpeed * 9.5) * cdt
			reeledIn += reeledSpeed * cdt
			local depth = -0.95 + 0.35 * math.noise(now * 0.9, 9.1) + pullImpulse * 0.45
			local nextFish = waterPos - lookDir * reeledIn + rightDir * sway * 3.4 + Vector3.new(0, depth, 0)
			local moved = nextFish - fishPos
			fishPos = nextFish
			bobberPos = fishPos + Vector3.new(0, 0.55, 0)
			lastBobberPos = bobberPos
			moveBobber(bobberModel, bobberPos, 0.4 + pullImpulse * 0.3)

			-- Ikan menghadap menjauh, membelok mengikuti arah renangnya
			local flatMove = Vector3.new(moved.X, 0, moved.Z) / cdt
			local want = lookDir * 2.2 + flatMove * 0.6
			local yaw = math.atan2(-want.X, -want.Z)
			local turn = (yaw - fishYaw + math.pi) % (2 * math.pi) - math.pi
			fishYaw += turn * (1 - math.exp(-cdt * 6))
			if hookedFish then
				hookedFish.Update(
					CFrame.new(fishPos) * CFrame.Angles(0, fishYaw, 0) * CFrame.Angles(0.12 + pullImpulse * 0.4, 0, -math.clamp(turn, -0.6, 0.6)),
					cdt, 6 + pullImpulse * 6, math.clamp(turn * 6, -3, 3)
				)
			else
				local fishBody = waterFishModel:FindFirstChild("Body") :: BasePart?
				local fishTail = waterFishModel:FindFirstChild("Tail") :: BasePart?
				if fishBody and fishTail then
					fishBody.CFrame = CFrame.new(fishPos) * CFrame.Angles(0, fishYaw + math.sin(now * 11) * 0.25, 0)
					fishTail.CFrame = fishBody.CFrame * CFrame.new(0, 0, 1.35) * CFrame.Angles(0, math.sin(now * 11 - 1) * 0.6, 0)
				end
			end
			if math.random() < cdt * (7 + pullImpulse * 34) then
				splashEmitter:Emit(4)
			end

			targetCamPos = baseCamPos - lookDir * (0.4 + pullImpulse * 0.5) + Vector3.new(0, 0.2, 0)
			targetCamLook = standPos:Lerp(bobberPos, 0.34) + Vector3.new(0, 0.4, 0)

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
			-- Joran diangkat, ikan keluar dari air lalu menggantung dan berayun di ujung tali
			pose = "Catch"
			slack = 0
			local a = math.clamp(phaseTime / 0.85, 0, 1)
			local ease = a * a * (3 - 2 * a)
			local swing = math.exp(-math.max(0, phaseTime - 0.6) * 0.9)
			local hang = tip + Vector3.new(0, -2.5, 0) + lookDir * math.sin(phaseTime * 3.6) * 0.9 * swing + rightDir * math.cos(phaseTime * 2.9) * 0.45 * swing
			bobberPos = lastBobberPos:Lerp(hang, ease) + Vector3.new(0, math.sin(ease * math.pi) * 1.4, 0)
			moveBobber(bobberModel, bobberPos, 0)
			tension = 0.42 + 0.2 * swing
			if not dangleFish and caughtInfo then
				local scale = math.clamp((tonumber(caughtInfo.ModelScale) or 1.2) * 1.05, 0.8, 3)
				dangleFish = AnimalController.SpawnFish(1, scale, caughtInfo.Color)
				if not dangleFish then
					spawnLeaping3DFish(lastBobberPos, lastStandPos + Vector3.new(0, 3.4, 0), caughtInfo)
					dangleFish = {}
				end
				splashEmitter:Emit(30)
			end
			if dangleFish and dangleFish.Update then
				local scale = math.clamp((tonumber(caughtInfo.ModelScale) or 1.2) * 1.05, 0.8, 3)
				local flop = math.sin(now * 13) * 0.22 * (0.35 + swing)
				local faceCam = (rightDir - lookDir).Unit
				-- Mulut di atas (tergantung pada kail), ekor menggelepar di bawah
				dangleFish.Update(
					CFrame.new(bobberPos - Vector3.new(0, 0.45 + 1.05 * scale, 0)) * CFrame.fromMatrix(Vector3.zero, faceCam, Vector3.yAxis, faceCam:Cross(Vector3.yAxis))
						* CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, flop, 0),
					cdt, 7 + 6 * swing, flop * 5
				)
			end
			targetCamPos = baseCamPos + lookDir * 1.2 + Vector3.new(0, 0.7, 0)
			targetCamLook = standPos + lookDir * 2.6 + Vector3.new(0, 1.6, 0)
			if phaseTime >= 3.0 then
				cleanupSession(false)
				return
			end
		end

		FishingRig.Step(rig, cdt, { Phase = pose, Aim = bobberPos, Tension = tension, Reeling = reeling, Fight = fight })
		updateLine(slack, tension > 0.3)

		if cam then
			local desiredCam = CFrame.lookAt(targetCamPos, targetCamLook)
			currentCamCF = currentCamCF:Lerp(desiredCam, 1 - math.exp(-cdt * 4.5))
			cam.CFrame = currentCamCF
		end
	end))
end

return FishingController
