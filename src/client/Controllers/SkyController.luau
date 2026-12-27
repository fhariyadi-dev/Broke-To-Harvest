--!strict
-- StarterPlayerScripts/Controllers/SkyController.luau
-- LANGIT: satu-satunya yang menulis ke Lighting saat bermain. Jam dan cuaca dibaca dari atribut Workspace (diisi server),
-- lalu warna, terang, kabut, dan letak matahari digeser sedikit demi sedikit supaya tidak pernah berkedip atau melompat.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WeatherConfig = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("WeatherConfig"))

local SkyController = {}

local WRITE_EVERY = 1 / 30
local CLOCK_EVERY = 0.1
local BLEND = 0.55 -- kecepatan pergantian cuaca (per detik); sekitar 6 detik sampai selesai
local CLOCK_BLEND = 0.09
local CLOCK_JUMP = 3 -- selisih jam sebesar ini (tidur, tombol Demo) langsung dipindah
local DRY_SPECULAR, WET_SPECULAR = 0.15, 0.42

type Now = { [string]: any }
local now: Now? = nil
local clock = 8.25
local fog, fogGoal = 0, 0
local wet = 0
local started = false

local function mix(a: any, b: any, k: number): any
	if typeof(a) == "Color3" then
		return a:Lerp(b, k)
	end
	return a + (b - a) * k
end

-- Selisih jam terpendek, melewati tengah malam bila lebih dekat
function SkyController.ClockGap(from: number, to: number): number
	return (to - from + 12) % 24 - 12
end

local function write(state: Now)
	Lighting.Ambient = state.Ambient
	Lighting.OutdoorAmbient = state.OutdoorAmbient
	Lighting.Brightness = state.Brightness
	Lighting.EnvironmentSpecularScale = DRY_SPECULAR + (WET_SPECULAR - DRY_SPECULAR) * wet
	local tint = math.clamp(fog * 1.6, 0, 1)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		-- Jarak pandang memendek mulus: tipis dulu, baru rapat menjelang ujung jalan
		atmosphere.Density = state.Density + (0.74 - state.Density) * fog ^ 1.25
		atmosphere.Offset = state.Offset * (1 - tint)
		atmosphere.Haze = 0.9 + 1.8 * fog
		atmosphere.Glare = 0.14 * (1 - tint)
		atmosphere.Color = state.Color:Lerp(state.Fog, tint)
		atmosphere.Decay = state.Decay:Lerp(state.Fog, tint)
	end
	local correction = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if correction then
		correction.TintColor = state.Tint
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity = state.SunRays
	end
end

-- Kabut jalan pulang & tepi hutan (0..1), dihitung WeatherVFXController dari letak pemain
function SkyController.SetFog(alpha: number)
	fogGoal = alpha
end

function SkyController.GetFog(): number
	return fog
end

-- Seberapa basah permukaan dunia (0..1); permukaan basah memantulkan langit lebih kuat
function SkyController.SetWetness(amount: number)
	wet = amount
end

function SkyController.GetClock(): number
	return clock
end

local function step(dt: number)
	local hour = Workspace:GetAttribute("JamDesa")
	local weather = Workspace:GetAttribute("CuacaDesa")
	local target: any = WeatherConfig.SkyFor(if type(weather) == "string" then weather else "Cerah", WeatherConfig.PhaseAt(if type(hour) == "number" then hour else clock))
	local state = now
	if not state then
		state = table.clone(target)
		now = state
	else
		local k = 1 - math.exp(-BLEND * dt)
		for key, value in pairs(target) do
			state[key] = mix(state[key], value, k)
		end
	end
	fog += (fogGoal - fog) * (1 - math.exp(-1.4 * dt))
	write(state :: Now)
end

function SkyController.Init()
	if started then
		return
	end
	started = true
	local sinceWrite, sinceClock = math.huge, math.huge
	RunService.Heartbeat:Connect(function(dt)
		sinceWrite += dt
		sinceClock += dt
		if sinceWrite >= WRITE_EVERY then
			step(math.min(sinceWrite, 0.5))
			sinceWrite = 0
		end
		if sinceClock >= CLOCK_EVERY then
			local hour = Workspace:GetAttribute("JamDesa")
			if type(hour) == "number" then
				local gap = SkyController.ClockGap(clock, hour)
				if math.abs(gap) > CLOCK_JUMP or sinceClock == math.huge then
					clock = hour
				else
					clock = (clock + gap * (1 - math.exp(-CLOCK_BLEND * math.min(sinceClock, 0.5)))) % 24
				end
				Lighting.ClockTime = clock
			end
			sinceClock = 0
		end
	end)
end

return SkyController
