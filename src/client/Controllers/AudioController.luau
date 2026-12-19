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
local isMuted = false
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
		if key == trackKey and not isMuted then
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
	if weatherId == "Hujan" and not isMuted then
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
	if isMuted then
		return
	end
	local map = {
		Click = AudioConfig.ClickSFX,
		Success = AudioConfig.SuccessSFX,
		Alert = AudioConfig.AlertSFX,
	}
	local id = map[kind]
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.5
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

function AudioController.ToggleMute(): boolean
	isMuted = not isMuted
	for key, snd in pairs(bgmSounds) do
		local baseVol = (snd:GetAttribute("BaseVolume") :: number?) or 0.4
		snd.Volume = if (not isMuted and key == currentZoneTrack) then baseVol else 0
	end
	if rainSound and isMuted then
		rainSound.Volume = 0
	end
	return isMuted
end

return AudioController
