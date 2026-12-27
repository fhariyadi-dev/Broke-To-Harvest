--!strict
-- ReplicatedStorage/Configs/BikeMotion.luau
-- GERAK SEPEDA: kayuhan, belokan, tanjakan, dan berhenti di depan hambatan. Hitungannya murni; permukaan tanah dan
-- hambatan diberikan lewat `World`, jadi bisa dijalankan di layar pemain (BikeDrive) maupun diuji tanpa Roblox.

local BikeMotion = {}

BikeMotion.RideHeight = 1.29 -- jari-jari roda 1,25 + sedikit celah: ban menapak tanpa tenggelam
BikeMotion.MaxForward = 34 -- +-17 km/jam, sedikit di atas lari pemain
BikeMotion.MaxReverse = 6
local ACCEL, DECEL, TURN = 14, 24, 1.9
local STEP_UP = 1.35 -- undakan lebih tinggi dari ini dianggap dinding
local STOP_GAP = 2.6 -- jarak pusat sepeda ke hambatan saat berhenti
BikeMotion.LookAhead = 7

export type State = { Position: Vector3, Yaw: number, Pitch: number, Roll: number, Speed: number }
export type World = {
	-- Permukaan padat di bawah titik ini: tinggi (nil bila tidak ada) dan apakah tertutup air
	Ground: (at: Vector3) -> (number?, boolean),
	-- Jarak ke hambatan padat di depan (nil bila kosong)
	Obstacle: (from: Vector3, direction: Vector3, distance: number) -> number?,
}

function BikeMotion.new(cf: CFrame): State
	local look = cf.LookVector
	return { Position = cf.Position, Yaw = math.atan2(-look.X, -look.Z), Pitch = 0, Roll = 0, Speed = 0 }
end

function BikeMotion.Frame(state: State): CFrame
	return CFrame.new(state.Position) * CFrame.Angles(0, state.Yaw, 0) * CFrame.Angles(state.Pitch, 0, state.Roll)
end

local function approach(now: number, goal: number, rate: number, dt: number): number
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end

local function stepOnce(s: State, dt: number, throttle: number, steer: number, world: World)
	local goal = 0
	if throttle > 0.05 then
		goal = throttle * BikeMotion.MaxForward
	elseif throttle < -0.05 then
		goal = throttle * BikeMotion.MaxReverse
	end
	local rate = (if math.abs(goal) > math.abs(s.Speed) and goal * s.Speed >= 0 then ACCEL else DECEL) * dt
	s.Speed += math.clamp(goal - s.Speed, -rate, rate)

	if math.abs(steer) > 0.05 then
		local sign = if s.Speed >= -0.5 then 1 else -1
		s.Yaw -= steer * TURN * math.clamp(math.abs(s.Speed) / 14, 0.35, 1) * sign * dt
	end
	local look = Vector3.new(-math.sin(s.Yaw), 0, -math.cos(s.Yaw))

	-- Melambat halus di depan hambatan, bukan berhenti mendadak
	if math.abs(s.Speed) > 0.05 then
		local ahead = if s.Speed >= 0 then look else -look
		local gap = world.Obstacle(s.Position + Vector3.new(0, 0.9, 0), ahead, BikeMotion.LookAhead)
		if gap then
			local limit = math.max(0, gap - STOP_GAP) * 7
			s.Speed = math.clamp(s.Speed, -limit, limit)
		end
	end

	local from = s.Position
	local nextX, nextZ = from.X + look.X * s.Speed * dt, from.Z + look.Z * s.Speed * dt
	-- Tiga titik: roda depan, tengah rangka, roda belakang. Sinar dimulai sedikit di atas roda supaya palang gapura,
	-- atap, dan dahan di atas kepala tidak dianggap jalan.
	local castY = from.Y + 2.6
	local front, frontWet = world.Ground(Vector3.new(nextX + look.X * 2, castY, nextZ + look.Z * 2))
	local mid, midWet = world.Ground(Vector3.new(nextX, castY, nextZ))
	local rear, rearWet = world.Ground(Vector3.new(nextX - look.X * 2, castY, nextZ - look.Z * 2))
	local floorNow = from.Y - BikeMotion.RideHeight
	local tooHigh = math.max(front or floorNow, mid or floorNow, rear or floorNow) - floorNow > STEP_UP
	if frontWet or midWet or rearWet or tooHigh or not (front or mid or rear) then
		-- Air, dinding rendah, atau tepi kosong: tetap di tempat
		s.Speed = 0
		s.Roll = approach(s.Roll, 0, 10, dt)
		return
	end

	local floor, pitch = floorNow, 0
	if front and rear then
		floor = math.max((front + rear) / 2, mid or -math.huge)
		pitch = math.clamp(math.atan2(front - rear, 4), -0.35, 0.35)
	else
		floor = mid or front or rear or floorNow
	end
	local roll = math.clamp(-steer * math.abs(s.Speed) / BikeMotion.MaxForward * 0.16, -0.16, 0.16)
	s.Pitch = approach(s.Pitch, pitch, 11, dt)
	s.Roll = approach(s.Roll, roll, 8, dt)
	local y = floor + BikeMotion.RideHeight
	s.Position = Vector3.new(nextX, approach(from.Y, y, if y > from.Y then 24 else 14, dt), nextZ)
end

-- Frame yang panjang dibagi menjadi langkah-langkah kecil supaya geraknya sama di semua kecepatan layar
function BikeMotion.Step(state: State, dt: number, throttle: number, steer: number, world: World)
	dt = math.min(dt, 0.12)
	local count = math.max(1, math.ceil(dt / (1 / 45)))
	for _ = 1, count do
		stepOnce(state, dt / count, throttle, steer, world)
	end
end

return BikeMotion
