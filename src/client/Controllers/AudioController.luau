--!strict
-- StarterPlayerScripts/Controllers/AudioController.luau
-- Sistem BGM Adaptif Zona (Kota <-> Desa Harmoni Ghibli + Festival Ending) & Rain Ambience
-- menggunakan AudioConfig. Aman tanpa error bila Sound ID masih kosong.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))

local AudioConfig = require(ReplicatedStorage.Configs.AudioConfig)

local AudioController = {}

local localPlayer = Players.LocalPlayer
local isMusicMuted = false
local isSfxMuted = false
local currentZoneTrack = ""
local currentWeatherId = "Cerah"

local bgmSounds: { [string]: Sound } = {}
local spatialSounds: { Sound } = {}
local rainSound: Sound? = nil
local isSheltered = false
local RAIN_VOLUME = 0.62 -- cukup terdengar di atas musik; di bawah atap turun menjadi separuhnya
local lastBell = 0
local currentPhase = "Pagi"
local cricketSound: Sound? = nil

local function createLoopSound(name: string, soundId: string, baseVol: number): Sound?
	if not soundId or soundId == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Looped = true
	s.Volume = 0
	s:SetAttribute("BaseVolume", baseVol)
	s.Parent = SoundService
	return s
end

local function crossfadeTo(trackKey: string)
	if currentZoneTrack == trackKey then
		return
	end
	currentZoneTrack = trackKey

	for key, snd in pairs(bgmSounds) do
		local baseVol = (snd:GetAttribute("BaseVolume") :: number?) or 0.4
		if key == trackKey and not isMusicMuted then
			if not snd.IsPlaying then
				pcall(function()
					snd:Play()
				end)
			end
			TweenService:Create(snd, TweenInfo.new(1.8), { Volume = baseVol }):Play()
		else
			TweenService:Create(snd, TweenInfo.new(1.5), { Volume = 0 }):Play()
		end
	end
end

local function detectPlayerZoneTrack(): string
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		if hrp.Position.Z >= 1450 then
			return "City" -- Zona Kebun Riset Fakultas & Jalan Kabut (Piano Tenang)
		end
	end
	return "Village" -- Lembah Hutan & Desa Harmoni (Akustik Hangat Ghibli)
end

-- Bel sepeda. Rekaman aslinya dimuat sejak awal; bila tidak bisa diputar, dipakai bunyi bawaan Roblox.
local bellSound: Sound? = nil
local function getBell(): Sound
	if bellSound and bellSound.Parent then
		return bellSound
	end
	local s = Instance.new("Sound")
	s.Name = "BelSepeda"
	s.SoundId = AudioConfig.BicycleBellSFX
	s.Volume = 0.7
	s.Parent = SoundService
	bellSound = s
	return s
end

-- Suara mana yang hidup pada waktu tertentu: "Siang" (burung), "Malam" (jangkrik & kodok), atau "Selalu"
local function timeFactor(when: any): number
	if when == "Malam" then
		return if currentPhase == "Malam" then 1 elseif currentPhase == "Senja" then 0.45 else 0
	elseif when == "Siang" then
		return if currentPhase == "Malam" then 0 elseif currentPhase == "Senja" then 0.5 else 1
	end
	return 1
end

function AudioController.SetTimePhase(phase: any, fade: number?)
	if type(phase) == "string" then
		currentPhase = phase
	end
	local info = TweenInfo.new(fade or 4)
	for _, snd in ipairs(spatialSounds) do
		if snd.Parent then
			local base = (snd:GetAttribute("BaseVolume") :: number?) or 0.35
			local goal = if isSfxMuted then 0 else base * timeFactor(snd:GetAttribute("Waktu"))
			TweenService:Create(snd, info, { Volume = goal }):Play()
		end
	end
	local crickets = cricketSound
	if crickets then
		local base = (crickets:GetAttribute("BaseVolume") :: number?) or 0.2
		local goal = if isSfxMuted then 0 else base * timeFactor("Malam")
		if goal > 0 and not crickets.IsPlaying then
			crickets:Play()
		end
		TweenService:Create(crickets, info, { Volume = goal }):Play()
	end
end

-- SUARA HUJAN: volumenya dihitung ulang terus-menerus dari keadaan sekarang (cuaca, atap, saklar efek suara), bukan
-- hanya saat cuaca berganti. Jadi bila pemutarannya terhenti atau terlambat dimuat, suaranya pulih sendiri.
local function rainEqualizer(sound: Sound): EqualizerSoundEffect
	local eq = sound:FindFirstChildOfClass("EqualizerSoundEffect")
	if not eq then
		eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 0
		eq.MidGain = 0
		eq.HighGain = 0
		eq.Parent = sound
	end
	return eq
end

local function stepRain(dt: number)
	local sound = rainSound
	if not sound then
		return
	end
	local goal = if currentWeatherId == "Hujan" and not isSfxMuted then (if isSheltered then RAIN_VOLUME * 0.55 else RAIN_VOLUME) else 0
	if goal > 0 and not sound.IsPlaying then
		sound:Play()
	elseif goal == 0 and sound.IsPlaying and sound.Volume < 0.005 then
		sound:Stop()
	end
	local blend = 1 - math.exp(-dt * 1.8)
	sound.Volume += (goal - sound.Volume) * blend
	local eq = rainEqualizer(sound)
	eq.HighGain += ((if isSheltered then -9 else 0) - eq.HighGain) * blend
end

function AudioController.Init()
	local citySnd = createLoopSound("CityBGM", AudioConfig.CityBGM, 0.28)
	if citySnd then
		bgmSounds.City = citySnd
	end
	local villageSnd = createLoopSound("GhibliVillageBGM", AudioConfig.GhibliVillageBGM, 0.34)
	if villageSnd then
		bgmSounds.Village = villageSnd
	end
	local festSnd = createLoopSound("FestivalEndingBGM", AudioConfig.FestivalEndingBGM, 0.38)
	if festSnd then
		bgmSounds.Festival = festSnd
	end
	rainSound = createLoopSound("RainAmbience", AudioConfig.RainAmbience, RAIN_VOLUME)

	getBell()

	-- === AUDIO ALAM 3D SPASIAL (Gemericik Sungai, Kincir Air, Air Mancur, & Semilir Hutan!) ===
	local oldSpatial = Workspace:FindFirstChild("DesaHarmoniSpatialAudio")
	if oldSpatial then
		oldSpatial:Destroy()
	end
	local spatialFolder = Instance.new("Folder")
	spatialFolder.Name = "DesaHarmoniSpatialAudio"
	spatialFolder.Parent = Workspace
	table.clear(spatialSounds)

	-- Tiap tempat punya rekamannya sendiri, jadi nadanya hampir tidak perlu diubah.
	-- Pitch yang sedikit berbeda membuat dua sumber dengan rekaman sama tidak terdengar kembar.
	local spatialSpecs = {
		{ Name = "KincirAirSungai", Pos = (VillageLayout.Frame(VillageLayout.Mill) * CFrame.new(-9.4, 1.5, 0)).Position, Id = AudioConfig.WaterwheelAmbience, Vol = 0.55, Pitch = 0.94, MinD = 14, MaxD = 92, LowGain = 2, HighGain = -1 },
		{ Name = "SungaiBaratDermaga", Pos = Vector3.new(VillageLayout.WestRiverX(-44) + 6, 0.5, -44), Id = AudioConfig.RiverAmbience, Vol = 0.45, Pitch = 1.0, MinD = 12, MaxD = 78, LowGain = 0, HighGain = 0 },
		{ Name = "SungaiSelatanDermaga", Pos = Vector3.new(46, 0.5, VillageLayout.SouthRiverZ(46) - 6), Id = AudioConfig.RiverAmbience, Vol = 0.46, Pitch = 0.95, MinD = 12, MaxD = 80, LowGain = 0, HighGain = 0 },
		{ Name = "AirMancurAlunAlun", Pos = Vector3.new(VillageLayout.Plaza.X, 3.0, VillageLayout.Plaza.Z), Id = AudioConfig.FountainAmbience, Vol = 0.40, Pitch = 1.0, MinD = 10, MaxD = 56, LowGain = 0, HighGain = 0 },
		{ Name = "BurungHutanTaniro", Pos = Vector3.new(12, 8.0, 880), Id = AudioConfig.ForestAmbience, Time = "Siang", Vol = 0.32, Pitch = 1.0, MinD = 22, MaxD = 135, LowGain = 0, HighGain = -2 },
		{ Name = "DaunHutanGubuk", Pos = Vector3.new(32, 8.0, 640), Id = AudioConfig.LeavesAmbience, Vol = 0.34, Pitch = 1.0, MinD = 22, MaxD = 130, LowGain = 0, HighGain = -2 },
		-- Kodok di tepi air, hanya terdengar saat senja & malam
		{ Name = "KodokSungaiBarat", Pos = Vector3.new(VillageLayout.WestRiverX(78) + 17, 1, 78), Id = AudioConfig.FrogAmbience, Time = "Malam", Vol = 0.42, Pitch = 1.0, MinD = 12, MaxD = 85, LowGain = 0, HighGain = 0 },
		{ Name = "KodokSungaiSelatan", Pos = Vector3.new(18, 1, VillageLayout.SouthRiverZ(18) - 19), Id = AudioConfig.FrogAmbience, Time = "Malam", Vol = 0.42, Pitch = 0.96, MinD = 12, MaxD = 90, LowGain = 0, HighGain = 0 },
		{ Name = "KodokSawahTimur", Pos = Vector3.new(94, 1, 180), Id = AudioConfig.FrogAmbience, Time = "Malam", Vol = 0.36, Pitch = 1.04, MinD = 12, MaxD = 80, LowGain = 0, HighGain = 0 },
		{ Name = "AnginBukitKincir", Pos = Vector3.new(-85, 16.0, -210), Id = AudioConfig.LeavesAmbience, Vol = 0.34, Pitch = 0.92, MinD = 20, MaxD = 120, LowGain = 0, HighGain = -2 },
	}
	for _, sp in ipairs(spatialSpecs) do
		if sp.Id and sp.Id ~= "" then
			local emitterPart = Instance.new("Part")
			emitterPart.Name = sp.Name
			emitterPart.Anchored = true
			emitterPart.CanCollide = false
			emitterPart.CanQuery = false
			emitterPart.CanTouch = false
			emitterPart.CastShadow = false
			emitterPart.Transparency = 1
			emitterPart.Size = Vector3.new(1, 1, 1)
			emitterPart.Position = sp.Pos
			emitterPart.Parent = spatialFolder

			local snd = Instance.new("Sound")
			snd.Name = sp.Name .. "_3D"
			snd.SoundId = sp.Id
			snd.Looped = true
			snd.Volume = 0
			snd.PlaybackSpeed = sp.Pitch
			snd.RollOffMode = Enum.RollOffMode.InverseTapered
			snd.RollOffMinDistance = sp.MinD
			snd.RollOffMaxDistance = sp.MaxD
			snd:SetAttribute("BaseVolume", sp.Vol)
			snd:SetAttribute("Waktu", sp.Time or "Selalu")
			snd.Parent = emitterPart

			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain = sp.LowGain
			eq.MidGain = 0
			eq.HighGain = sp.HighGain
			eq.Parent = snd

			pcall(function()
				snd:Play()
			end)
			table.insert(spatialSounds, snd)
		end
	end

	cricketSound = createLoopSound("Jangkrik", AudioConfig.CricketAmbience, 0.2)
	AudioController.SetTimePhase(currentPhase)

	-- Crossfade BGM otomatis mengikuti zona karakter (Kebun Riset <-> Desa Harmoni <-> Festival)
	crossfadeTo(detectPlayerZoneTrack())
	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		stepRain(math.min(dt, 0.1))
		timer += dt
		if timer < 1.5 then
			return
		end
		timer = 0
		if currentZoneTrack == "Festival" then
			return
		end
		crossfadeTo(detectPlayerZoneTrack())
	end)
end

function AudioController.SetSheltered(sheltered: boolean)
	isSheltered = sheltered
end

function AudioController.SetWeather(weatherId: string)
	currentWeatherId = weatherId
end

function AudioController.PlayFestivalMusic()
	crossfadeTo("Festival")
end

function AudioController.PlayBell()
	if isSfxMuted or os.clock() - lastBell < 0.35 then
		return
	end
	lastBell = os.clock()
	local bell = getBell()
	if bell.IsLoaded then
		bell.TimePosition = 0
		bell:Play()
		return
	end
	-- Cadangan: dua denting pendek bernada tinggi
	for i = 0, 1 do
		task.delay(i * 0.16, function()
			local ping = Instance.new("Sound")
			ping.SoundId = "rbxasset://sounds/electronicpingshort.wav"
			ping.Volume = 0.6
			ping.PlaybackSpeed = 1.9 + i * 0.12
			ping.Parent = SoundService
			ping:Play()
			task.delay(1.5, function()
				ping:Destroy()
			end)
		end)
	end
end

function AudioController.PlaySFX(kind: string)
	if isSfxMuted then
		return
	end
	-- Pilih bunyi & pitch berbeda sesuai interaksi agar game terasa lebih hidup!
	local map = {
		Click = { Id = AudioConfig.ClickSFX, Pitch = 1.0, Vol = 0.36 },
		Success = { Id = AudioConfig.SuccessSFX, Pitch = 1.02, Vol = 0.44 },
		LevelUp = { Id = AudioConfig.SuccessSFX, Pitch = 1.24, Vol = 0.52 },
		FishCatch = { Id = AudioConfig.SuccessSFX, Pitch = 1.15, Vol = 0.48 },
		Compost = { Id = AudioConfig.ClickSFX, Pitch = 0.86, Vol = 0.42 },
		Education = { Id = AudioConfig.ClickSFX, Pitch = 1.18, Vol = 0.40 },
		Alert = { Id = AudioConfig.AlertSFX, Pitch = 1.0, Vol = 0.42 },
	}
	local spec = map[kind] or map.Click
	local id = if spec then spec.Id else nil
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = spec.Vol or 0.42
	s.PlaybackSpeed = spec.Pitch or 1.0
	s.Parent = SoundService
	pcall(function()
		s:Play()
	end)
	s.Ended:Connect(function()
		if s.Parent then
			s:Destroy()
		end
	end)
	task.delay(5.0, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

function AudioController.SetMusicMuted(muted: boolean): boolean
	isMusicMuted = muted
	for key, snd in pairs(bgmSounds) do
		local baseVol = (snd:GetAttribute("BaseVolume") :: number?) or 0.34
		if not isMusicMuted and key == currentZoneTrack then
			if not snd.IsPlaying then
				pcall(function()
					snd:Play()
				end)
			end
			snd.Volume = baseVol
		else
			snd.Volume = 0
		end
	end
	return isMusicMuted
end

function AudioController.SetSfxMuted(muted: boolean): boolean
	isSfxMuted = muted
	AudioController.SetTimePhase(currentPhase, 0.3) -- sungai, burung, jangkrik ikut saklar ini
	return isSfxMuted
end

function AudioController.IsMusicMuted(): boolean
	return isMusicMuted
end

function AudioController.IsSfxMuted(): boolean
	return isSfxMuted
end

function AudioController.ToggleMute(): boolean
	local nextState = not isMusicMuted
	AudioController.SetMusicMuted(nextState)
	AudioController.SetSfxMuted(nextState)
	return nextState
end

return AudioController
