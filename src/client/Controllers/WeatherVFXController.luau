--!strict
-- StarterPlayerScripts/Controllers/WeatherVFXController.luau
-- Efek visual air hujan nyata (streak turun deras + cipratan tanah), langit berbintang malam,
-- dan dukungan Mode Grafis Ringan untuk laptop berspesifikasi rendah!

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WeatherVFXController = {}

local localPlayer = Players.LocalPlayer
local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil
local splashPart: Part? = nil
local splashEmitter: ParticleEmitter? = nil
local starPart: Part? = nil
local starEmitter: ParticleEmitter? = nil

local currentWeather = "Cerah"
local currentPhase = "Pagi"
local lowGraphicsMode = false

local function applyVFXState()
	local rainOn = (currentWeather == "Hujan") and (not lowGraphicsMode)
	if rainEmitter then
		rainEmitter.Enabled = rainOn
	end
	if splashEmitter then
		splashEmitter.Enabled = rainOn
	end
	if starEmitter then
		starEmitter.Enabled = (currentPhase == "Malam") and (not lowGraphicsMode)
	end

	-- Ikut atur partikel peta (kelopak & kunang-kunang) saat Mode Grafis Ringan aktif
	local mapRoot = Workspace:FindFirstChild("DesaHarmoniMap")
	if mapRoot then
		for _, desc in ipairs(mapRoot:GetDescendants()) do
			if desc:IsA("ParticleEmitter") and (desc.Name == "FloatingLeaves" or desc.Name == "KunangKunang") then
				if lowGraphicsMode then
					desc.Enabled = false
				elseif desc.Name == "FloatingLeaves" then
					desc.Enabled = true
				elseif desc.Name == "KunangKunang" then
					desc.Enabled = (currentPhase == "Malam" or currentPhase == "Senja")
				end
			end
		end
	end
end

local function ensureVFXAnchors()
	if rainPart and rainPart.Parent then
		return
	end

	-- 1. Lapisan Curah Air Hujan Nyata (VelocityParallel -> garis air hujan vertikal jatuh jelas di depan kamera!)
	local p = Instance.new("Part")
	p.Name = "ClientRainAnchor"
	p.Size = Vector3.new(54, 1, 54)
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "RainDrops"
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Color = ColorSequence.new(Color3.fromRGB(224, 240, 255))
	emitter.LightEmission = 0.30
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.5, 0.14),
		NumberSequenceKeypoint.new(1, 0.72),
	})
	emitter.Size = NumberSequence.new(0.24, 0.22)
	emitter.Squash = NumberSequence.new(-2.4)
	emitter.Lifetime = NumberRange.new(0.55, 0.85)
	emitter.Rate = 420
	emitter.Speed = NumberRange.new(52, 66)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.new(4, 4)
	emitter.Enabled = false
	emitter.Parent = p

	-- 2. Cipratan & Kabut Tipis Air Hujan di Permukaan Tanah dekat Pemain
	local sp = Instance.new("Part")
	sp.Name = "ClientRainSplashAnchor"
	sp.Size = Vector3.new(44, 0.5, 44)
	sp.Anchored = true
	sp.CanCollide = false
	sp.CastShadow = false
	sp.Transparency = 1
	sp.Parent = Workspace

	local spEmit = Instance.new("ParticleEmitter")
	spEmit.Name = "RainSplash"
	spEmit.Color = ColorSequence.new(Color3.fromRGB(214, 234, 250))
	spEmit.LightEmission = 0.2
	spEmit.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	spEmit.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(1, 0.45),
	})
	spEmit.Lifetime = NumberRange.new(0.18, 0.34)
	spEmit.Rate = 120
	spEmit.Speed = NumberRange.new(2.5, 5.5)
	spEmit.EmissionDirection = Enum.NormalId.Top
	spEmit.SpreadAngle = Vector2.new(45, 45)
	spEmit.Acceleration = Vector3.new(0, -18, 0)
	spEmit.Enabled = false
	spEmit.Parent = sp

	-- 3. Hamparan Bintang Berkelip di Langit Malam (memperkaya bintang langit malam!)
	local st = Instance.new("Part")
	st.Name = "ClientNightStarsAnchor"
	st.Size = Vector3.new(520, 40, 520)
	st.Anchored = true
	st.CanCollide = false
	st.CastShadow = false
	st.Transparency = 1
	st.Parent = Workspace

	local stEmit = Instance.new("ParticleEmitter")
	stEmit.Name = "NightStarfield"
	stEmit.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 224)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(224, 240, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 232, 186)),
	})
	stEmit.LightEmission = 1
	stEmit.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.5, 0.85),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	stEmit.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.05),
		NumberSequenceKeypoint.new(0.75, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	stEmit.Lifetime = NumberRange.new(4.5, 8.5)
	stEmit.Rate = 55
	stEmit.Speed = NumberRange.new(0, 0.2)
	stEmit.Enabled = false
	stEmit.Parent = st

	rainPart = p
	rainEmitter = emitter
	splashPart = sp
	splashEmitter = spEmit
	starPart = st
	starEmitter = stEmit

	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.06 then
			return
		end
		accum = 0
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		if rainEmitter and rainEmitter.Enabled and rainPart then
			rainPart.CFrame = CFrame.new(pos.X, pos.Y + 24, pos.Z)
			if splashPart then
				local char = localPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				local baseY = if hrp and hrp:IsA("BasePart") then (hrp.Position.Y - 2.6) else math.max(0.2, pos.Y - 8)
				splashPart.CFrame = CFrame.new(pos.X, baseY, pos.Z)
			end
		end
		if starEmitter and starEmitter.Enabled and starPart then
			starPart.CFrame = CFrame.new(pos.X, pos.Y + 165, pos.Z)
		end
	end)
end

function WeatherVFXController.Init()
	ensureVFXAnchors()
end

function WeatherVFXController.SetWeather(weatherId: string, timePhase: string?)
	ensureVFXAnchors()
	currentWeather = weatherId
	if timePhase then
		currentPhase = timePhase
	end
	applyVFXState()
end

function WeatherVFXController.SetLowGraphics(enabled: boolean): boolean
	lowGraphicsMode = enabled
	applyVFXState()
	return lowGraphicsMode
end

function WeatherVFXController.IsLowGraphics(): boolean
	return lowGraphicsMode
end

return WeatherVFXController
