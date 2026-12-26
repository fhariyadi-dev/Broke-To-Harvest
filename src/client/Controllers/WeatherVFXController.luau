--!strict
-- StarterPlayerScripts/Controllers/WeatherVFXController.luau
-- Efek visual air hujan nyata (streak turun deras + cipratan tanah), langit berbintang malam,
-- dan dukungan Mode Grafis Ringan untuk laptop berspesifikasi rendah!

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local WeatherConfig = require(ReplicatedStorage.Configs.WeatherConfig)

local WeatherVFXController = {}

local localPlayer = Players.LocalPlayer
local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil
local splashPart: Part? = nil
local splashEmitter: ParticleEmitter? = nil
local starPart: Part? = nil
local starEmitter: ParticleEmitter? = nil
local mistBlurEffect: BlurEffect? = nil
local mistEmitter: ParticleEmitter? = nil
local currentFogAlpha = 0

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

	-- Kabut hanyut di sekitar pemain: gumpalan besar, sangat tipis, dan bergerak pelan mengikuti angin
	local mistPart = Instance.new("Part")
	mistPart.Name = "ClientMistAnchor"
	mistPart.Size = Vector3.new(150, 10, 150)
	mistPart.Anchored = true
	mistPart.CanCollide = false
	mistPart.CanQuery = false
	mistPart.CanTouch = false
	mistPart.CastShadow = false
	mistPart.Transparency = 1
	mistPart.Parent = Workspace
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "KabutHanyutPemain"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.Color = ColorSequence.new(Color3.fromRGB(212, 218, 218))
	mist.LightInfluence = 1
	mist.LightEmission = 0
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 11),
		NumberSequenceKeypoint.new(1, 24),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.93),
		NumberSequenceKeypoint.new(0.7, 0.945),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(9, 15)
	mist.Speed = NumberRange.new(0.3, 1.1)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Acceleration = Vector3.new(0.12, 0.01, 0.05)
	mist.Rotation = NumberRange.new(0, 360)
	mist.RotSpeed = NumberRange.new(-5, 5)
	mist.Enabled = false
	mist.Parent = mistPart
	mistEmitter = mist

	-- 4. Efek Blur Super Lembut saat memasuki inti kabut 3D (transisi pandangan realistis!)
	local existingBlur = Lighting:FindFirstChild("MistDepthBlur")
	if existingBlur and existingBlur:IsA("BlurEffect") then
		mistBlurEffect = existingBlur
	else
		local b = Instance.new("BlurEffect")
		b.Name = "MistDepthBlur"
		b.Size = 0
		b.Enabled = false
		b.Parent = Lighting
		mistBlurEffect = b
	end

	-- Helper menghitung intensitas Kabut 3D Realistis berdasarkan posisi pemain di Jalan Pulang Berkabut & Kabut Tepi Hutan!
	local function computeReal3DFogAlpha(pos: Vector3): number
		-- 1. Jalan Pulang Berkabut (Z = 2045 -> 1775: kabut lembah realistis menebal bertahap dari gerbang kebun hingga putih pekat!)
		if pos.Z >= 1730 and pos.Z <= 2360 and math.abs(pos.X) <= 215 then
			-- Embun tipis di kebun riset, lalu menebal perlahan sepanjang jalan pulang (tanpa batas yang terlihat)
			local zProgress = math.clamp((2100 - pos.Z) / 320, 0, 1)
			return 0.10 + 0.90 * (zProgress * zProgress * (3 - 2 * zProgress))
		end
		-- 2. Tepi Kabut Hutan Belantara belakang TANIRO (Z = 925 -> 985)
		if pos.Z >= 840 and pos.Z <= 1015 and math.abs(pos.X) <= 160 then
			local fProgress = math.clamp((pos.Z - 850) / 115, 0, 1)
			return fProgress * fProgress * (3 - 2 * fProgress) * 0.62
		end
		return 0
	end

	-- 5. Lentera Terbang & Kembang Api Malam Festival Hari Pasar di atas Alun-alun Desa!
	local function spawnFestivalSkyLantern()
		local sx = (math.random() * 2 - 1) * 78
		local sz = -10 + (math.random() * 2 - 1) * 72
		local startPos = Vector3.new(sx, 11 + math.random() * 5, sz)
		local driftX = (math.random() * 2 - 1) * 26
		local driftZ = (math.random() * 2 - 1) * 26
		local endPos = Vector3.new(sx + driftX, 92 + math.random() * 22, sz + driftZ)

		local lantern = Instance.new("Part")
		lantern.Name = "FestivalSkyLantern"
		lantern.Shape = Enum.PartType.Cylinder
		lantern.Size = Vector3.new(2.2, 1.55, 1.55)
		lantern.CFrame = CFrame.new(startPos) * CFrame.Angles(0, 0, math.rad(90))
		lantern.Anchored = true
		lantern.CanCollide = false
		lantern.CastShadow = false
		lantern.Material = Enum.Material.Neon
		local lanternCols = {
			Color3.fromRGB(255, 204, 114),
			Color3.fromRGB(255, 172, 92),
			Color3.fromRGB(255, 226, 146),
		}
		lantern.Color = lanternCols[math.random(1, #lanternCols)]
		lantern.Transparency = 0.08
		lantern.Parent = Workspace

		local pl = Instance.new("PointLight")
		pl.Color = lantern.Color
		pl.Range = 16
		pl.Brightness = 0.85
		pl.Shadows = false
		pl.Parent = lantern

		local dur = 12 + math.random() * 5
		TweenService:Create(
			lantern,
			TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ CFrame = CFrame.new(endPos) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1 }
		):Play()
		TweenService:Create(pl, TweenInfo.new(dur), { Brightness = 0 }):Play()
		Debris:AddItem(lantern, dur + 0.5)
	end

	local function spawnFestivalFirework()
		local fx = (math.random() * 2 - 1) * 58
		local fz = -15 + (math.random() * 2 - 1) * 52
		local launchPos = Vector3.new(fx, 18, fz)
		local burstPos = Vector3.new(fx + (math.random() * 2 - 1) * 10, 68 + math.random() * 24, fz + (math.random() * 2 - 1) * 10)

		local palettes = {
			{ Color3.fromRGB(255, 218, 104), Color3.fromRGB(255, 142, 72) },
			{ Color3.fromRGB(118, 236, 178), Color3.fromRGB(238, 255, 186) },
			{ Color3.fromRGB(255, 148, 178), Color3.fromRGB(255, 226, 148) },
			{ Color3.fromRGB(134, 206, 255), Color3.fromRGB(236, 244, 255) },
		}
		local pal = palettes[math.random(1, #palettes)]

		local shell = Instance.new("Part")
		shell.Name = "FestivalFirework"
		shell.Shape = Enum.PartType.Ball
		shell.Size = Vector3.new(0.85, 0.85, 0.85)
		shell.Position = launchPos
		shell.Anchored = true
		shell.CanCollide = false
		shell.CastShadow = false
		shell.Material = Enum.Material.Neon
		shell.Color = pal[1]
		shell.Parent = Workspace

		local trail = Instance.new("ParticleEmitter")
		trail.Color = ColorSequence.new(pal[1], pal[2])
		trail.LightEmission = 1
		trail.Size = NumberSequence.new(0.45, 0.05)
		trail.Lifetime = NumberRange.new(0.28, 0.45)
		trail.Speed = NumberRange.new(1, 3)
		trail.Rate = 48
		trail.Parent = shell

		local riseDur = 0.85
		TweenService:Create(shell, TweenInfo.new(riseDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = burstPos }):Play()

		task.delay(riseDur, function()
			if not shell.Parent then
				return
			end
			trail.Enabled = false
			shell.Transparency = 1

			local burst = Instance.new("ParticleEmitter")
			burst.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, pal[1]),
				ColorSequenceKeypoint.new(0.65, pal[2]),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 250, 232)),
			})
			burst.LightEmission = 1
			burst.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.95),
				NumberSequenceKeypoint.new(0.6, 0.55),
				NumberSequenceKeypoint.new(1, 0.05),
			})
			burst.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.75, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
			burst.Lifetime = NumberRange.new(1.1, 1.85)
			burst.Speed = NumberRange.new(14, 28)
			burst.Drag = 2.2
			burst.Acceleration = Vector3.new(0, -10, 0)
			burst.SpreadAngle = Vector2.new(180, 180)
			burst.Rate = 0
			burst.Parent = shell
			burst:Emit(64)

			local flash = Instance.new("PointLight")
			flash.Color = pal[1]
			flash.Range = 54
			flash.Brightness = 3.2
			flash.Shadows = false
			flash.Parent = shell
			TweenService:Create(flash, TweenInfo.new(0.75), { Brightness = 0 }):Play()
		end)

		Debris:AddItem(shell, 3.5)
	end

	local accum = 0
	local lanternTimer = 0
	local fireworkTimer = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		if accum < 0.06 then
			return
		end
		local stepDt = accum
		accum = 0
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil

		-- Festival Hari Pasar / Malam Panen: Lentera Terbang & Kembang Api lembut di atas Alun-alun!
		local isFestivalOn = (Workspace:GetAttribute("MarketFestivalActive") == true)
		if isFestivalOn and not lowGraphicsMode and (currentPhase == "Malam" or currentPhase == "Senja") then
			if hrp and hrp:IsA("BasePart") and hrp.Position.Z < 1400 then
				lanternTimer += stepDt
				if lanternTimer >= 1.65 then
					lanternTimer = 0
					spawnFestivalSkyLantern()
				end
				if currentPhase == "Malam" then
					fireworkTimer += stepDt
					if fireworkTimer >= 4.8 then
						fireworkTimer = 0
						spawnFestivalFirework()
					end
				end
			end
		end

		if rainEmitter and rainEmitter.Enabled and rainPart then
			rainPart.CFrame = CFrame.new(pos.X, pos.Y + 24, pos.Z)
			if splashPart then
				local baseY = if hrp and hrp:IsA("BasePart") then (hrp.Position.Y - 2.6) else math.max(0.2, pos.Y - 8)
				splashPart.CFrame = CFrame.new(pos.X, baseY, pos.Z)
			end
		end
		if starEmitter and starEmitter.Enabled and starPart then
			starPart.CFrame = CFrame.new(pos.X, pos.Y + 165, pos.Z)
		end

		-- === KABUT ATMOSFER 3D REALISTIS (Lighting.Atmosphere Density + Haze + Depth Blur) ===
		local targetAlpha = if hrp and hrp:IsA("BasePart") then computeReal3DFogAlpha(hrp.Position) else 0
		if math.abs(targetAlpha - currentFogAlpha) > 0.002 or targetAlpha > 0.005 then
			currentFogAlpha += (targetAlpha - currentFogAlpha) * math.clamp(stepDt * 1.4, 0, 1)
			local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
			local wCfg = WeatherConfig.Weathers[currentWeather] or WeatherConfig.Weathers.Cerah
			if atmo and wCfg then
				local baseDensity = wCfg.AtmosphereDensity or 0.28
				local baseOffset = wCfg.AtmosphereOffset or 0.25
				local baseCol = if currentPhase == "Malam"
					then Color3.fromRGB(72, 92, 138)
					elseif currentPhase == "Senja" then Color3.fromRGB(246, 186, 146)
					else wCfg.AtmosphereColor
				local baseDecay = if currentPhase == "Malam" then Color3.fromRGB(48, 62, 98) else wCfg.AtmosphereDecay
				-- Kabut asli berwarna abu netral mengikuti cahaya sekitar, bukan biru atau putih menyala
				local fogCol = if currentPhase == "Malam"
					then Color3.fromRGB(84, 94, 110)
					elseif currentPhase == "Senja" then Color3.fromRGB(206, 194, 180)
					else Color3.fromRGB(202, 207, 206)
				local a = currentFogAlpha
				local tint = math.clamp(a * 1.6, 0, 1)

				-- Jarak pandang memendek mulus: tipis dulu, baru rapat menjelang ujung jalan
				atmo.Density = baseDensity + (0.74 - baseDensity) * (a ^ 1.25)
				atmo.Offset = baseOffset * (1 - tint)
				atmo.Haze = 0.8 + 1.9 * a
				atmo.Glare = 0.14 * (1 - tint)
				atmo.Color = baseCol:Lerp(fogCol, tint)
				atmo.Decay = baseDecay:Lerp(fogCol, tint)
			end
			-- Gumpalan kabut yang hanyut melewati pemain
			if mistEmitter then
				mistEmitter.Enabled = currentFogAlpha > 0.06 and not lowGraphicsMode
				mistEmitter.Rate = 2 + 15 * currentFogAlpha
				local floorY = if hrp and hrp:IsA("BasePart") then hrp.Position.Y - 3 else pos.Y - 6
				local mistPart = mistEmitter.Parent
				if mistPart and mistPart:IsA("BasePart") then
					mistPart.CFrame = CFrame.new(pos.X, floorY + 5, pos.Z)
				end
			end
			if mistBlurEffect then
				local blurAmt = math.max(0, (currentFogAlpha - 0.7) / 0.3) * 3
				mistBlurEffect.Size = blurAmt
				mistBlurEffect.Enabled = blurAmt > 0.2
			end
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
