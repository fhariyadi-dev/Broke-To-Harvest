--!strict
-- StarterPlayerScripts/Controllers/WeatherVFXController.luau
-- Efek visual hujan & angin lembut ala Ghibli mengikuti kamera pemain.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WeatherVFXController = {}

local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil

local function ensureRainPart()
	if rainPart and rainPart.Parent then
		return
	end
	local p = Instance.new("Part")
	p.Name = "ClientRainAnchor"
	p.Size = Vector3.new(64, 1, 64)
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "RainDrops"
	emitter.Color = ColorSequence.new(Color3.fromRGB(214, 234, 248))
	emitter.Transparency = NumberSequence.new(0.35, 0.75)
	emitter.Size = NumberSequence.new(0.08, 0.08)
	emitter.Squash = NumberSequence.new(2.2)
	emitter.Lifetime = NumberRange.new(0.8, 1.1)
	emitter.Rate = 90
	emitter.Speed = NumberRange.new(38, 48)
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Enabled = false
	emitter.Parent = p

	rainPart = p
	rainEmitter = emitter

	-- Hanya update posisi part hujan ketika benar-benar sedang hujan (0 beban saat cerah/berangin!)
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		if not rainEmitter or not rainEmitter.Enabled or not rainPart then
			return
		end
		accum += dt
		if accum < 0.05 then
			return
		end
		accum = 0
		local cam = Workspace.CurrentCamera
		if cam then
			local pos = cam.CFrame.Position
			rainPart.CFrame = CFrame.new(pos.X, pos.Y + 34, pos.Z)
		end
	end)
end

function WeatherVFXController.Init()
	ensureRainPart()
end

function WeatherVFXController.SetWeather(weatherId: string)
	ensureRainPart()
	if rainEmitter then
		rainEmitter.Enabled = (weatherId == "Hujan")
	end
end

return WeatherVFXController
