--!strict
-- StarterPlayerScripts/Controllers/AudioController.luau
-- Sistem BGM Adaptif Zona (Kota <-> Desa Harmoni Ghibli + Festival Ending) & Rain Ambience
-- menggunakan AudioConfig. Aman tanpa error bila Sound ID masih kosong.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AudioConfig = require(ReplicatedStorage.Configs.AudioConfig)

local AudioController = {}

local localPlayer = Players.LocalPlayer
local isMusicMuted = false
local isSfxMuted = false
local currentZoneTrack = ""

local bgmSounds: { [string]: Sound } = {}
local rainSound: Sound? = nil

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
				snd:Play()
			end
			TweenService:Create(snd, TweenInfo.new(1.8), { Volume = baseVol }):Play()
		else
			TweenService:Create(snd, TweenInfo.new(1.5), { Volume = 0 }):Play()
		end
	end
end

function AudioController.Init()
	local citySnd = createLoopSound("CityBGM", AudioConfig.CityBGM, 0.35)
	if citySnd then
		bgmSounds.City = citySnd
	end
	local villageSnd = createLoopSound("GhibliVillageBGM", AudioConfig.GhibliVillageBGM, 0.42)
	if villageSnd then
		bgmSounds.Village = villageSnd
	end
	local festSnd = createLoopSound("FestivalEndingBGM", AudioConfig.FestivalEndingBGM, 0.45)
	if festSnd then
		bgmSounds.Festival = festSnd
	end
	rainSound = createLoopSound("RainAmbience", AudioConfig.RainAmbience, 0.28)

	-- Mainkan BGM Desa Semi-Fantasy secara otomatis (kecuali saat Festival Ending)
	crossfadeTo("Village")
	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer += dt
		if timer < 2.0 then
			return
		end
		timer = 0
		if currentZoneTrack == "Festival" then
			return
		end
		crossfadeTo("Village")
	end)
end

function AudioController.SetWeather(weatherId: string)
	if not rainSound then
		return
	end
	local baseVol = (rainSound:GetAttribute("BaseVolume") :: number?) or 0.28
	if weatherId == "Hujan" and not isMusicMuted then
		if not rainSound.IsPlaying then
			rainSound:Play()
		end
		TweenService:Create(rainSound, TweenInfo.new(1.5), { Volume = baseVol }):Play()
	else
		TweenService:Create(rainSound, TweenInfo.new(1.5), { Volume = 0 }):Play()
	end
end

function AudioController.PlayFestivalMusic()
	crossfadeTo("Festival")
end

function AudioController.PlaySFX(kind: string)
	if isSfxMuted then
		return
	end
	-- Pilih bunyi & pitch berbeda sesuai interaksi agar game terasa lebih hidup!
	local map = {
		Click = { Id = AudioConfig.ClickSFX, Pitch = 1.0, Vol = 0.42 },
		Success = { Id = AudioConfig.SuccessSFX, Pitch = 1.04, Vol = 0.50 },
		LevelUp = { Id = AudioConfig.SuccessSFX, Pitch = 1.24, Vol = 0.58 },
		FishCatch = { Id = AudioConfig.SuccessSFX, Pitch = 1.15, Vol = 0.52 },
		Compost = { Id = AudioConfig.ClickSFX, Pitch = 0.88, Vol = 0.48 },
		Education = { Id = AudioConfig.ClickSFX, Pitch = 1.18, Vol = 0.46 },
		Alert = { Id = AudioConfig.AlertSFX, Pitch = 1.0, Vol = 0.48 },
	}
	local spec = map[kind] or map.Click
	local id = if spec then spec.Id else nil
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = spec.Vol or 0.48
	s.PlaybackSpeed = spec.Pitch or 1.0
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

function AudioController.SetMusicMuted(muted: boolean): boolean
	isMusicMuted = muted
	for key, snd in pairs(bgmSounds) do
		local baseVol = (snd:GetAttribute("BaseVolume") :: number?) or 0.4
		snd.Volume = if (not isMusicMuted and key == currentZoneTrack) then baseVol else 0
	end
	if rainSound and isMusicMuted then
		rainSound.Volume = 0
	end
	return isMusicMuted
end

function AudioController.SetSfxMuted(muted: boolean): boolean
	isSfxMuted = muted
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
