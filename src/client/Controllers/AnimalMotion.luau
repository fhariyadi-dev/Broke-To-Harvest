--!strict
-- StarterPlayerScripts/Controllers/AnimalMotion.luau
-- GERAK HEWAN PROSEDURAL (dihitung tiap frame di layar pemain, bukan di server):
--   * Langkah kaki mengikuti jarak tempuh sebenarnya + IK 2 ruas -> telapak menapak, tidak meluncur
--   * Merumput, mengunyah, mematuk, menoleh, kibasan ekor & telinga, bernapas
--   * Perpindahan antar-gerak selalu dihaluskan (tidak pernah melompat dari satu pose ke pose lain)
-- Modul ini hanya berisi matematika: masuk kondisi hewan, keluar CFrame tiap tulang.

local AnimalMotion = {}

export type Input = {
	Speed: number, -- stud/detik
	YawRate: number, -- radian/detik
	Mode: string, -- "Walk" | "Graze" | "Idle"
	LookYaw: number?, -- arah pemain relatif terhadap badan (radian) saat hewan disapa
	Happy: number, -- 1 tepat setelah dielus, turun ke 0
}

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, abs, exp, pi = math.sin, math.cos, math.abs, math.exp, math.pi

local QUADRUPED = {
	Cow = {
		Speed = 2.1, Stride = 1.62, Duty = 0.64, Lift = 0.42, Bob = 0.075, Roll = 0.055, Sway = 0.10, Nod = 0.15, Crouch = 0.12,
		NeckDown = -1.5, HeadDown = 0.82, NeckDrop = V3(0, -0.44, -0.12), Stretch = 1.42, TailAmp = 0.42, TailSpeed = 1.9,
	},
	Goat = {
		Speed = 2.4, Stride = 1.06, Duty = 0.6, Lift = 0.3, Bob = 0.06, Roll = 0.045, Sway = 0.05, Nod = 0.14, Crouch = 0.08,
		NeckDown = -1.7, HeadDown = 0.8, NeckDrop = V3(0, -0.4, -0.06), Stretch = 1.14, TailAmp = 0.35, TailSpeed = 8,
	},
	Sheep = {
		Speed = 2.3, Stride = 0.94, Duty = 0.6, Lift = 0.26, Bob = 0.06, Roll = 0.05, Sway = 0.05, Nod = 0.13, Crouch = 0.07,
		NeckDown = -1.6, HeadDown = 0.9, NeckDrop = V3(0, -0.36, -0.06), Stretch = 1.45, TailAmp = 0.3, TailSpeed = 7,
	},
}
-- Urutan langkah alami hewan berkaki empat: kiri belakang, kiri depan, kanan belakang, kanan depan
local LEGS = {
	{ Side = "L", Front = false, Offset = 0 },
	{ Side = "L", Front = true, Offset = 0.25 },
	{ Side = "R", Front = false, Offset = 0.5 },
	{ Side = "R", Front = true, Offset = 0.75 },
}
local HEN = { Speed = 2.6, Stride = 0.46, Duty = 0.58, Lift = 0.17 }

local function damp(a: number, b: number, rate: number, dt: number): number
	return a + (b - a) * (1 - exp(-rate * dt))
end
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function noise(t: number, seed: number): number
	return math.clamp(math.noise(t, seed * 7.31, seed * 1.7) * 2, -1, 1)
end

function AnimalMotion.new(kind: string, bones: { { Name: string, Pos: Vector3 } }, seed: number): any
	local joints, index = {}, {}
	for i, b in ipairs(bones) do
		joints[b.Name] = b.Pos
		index[b.Name] = i
	end
	return {
		Kind = kind, J = joints, I = index, Seed = seed, T = seed * 13.7, Phase = seed * 0.37 % 1,
		Walk = 0, Graze = 0, Yaw = 0, Look = 0, LookW = 0, Turn = 0, Speed = 0, Pose = {},
	}
end

-- Putar ruas a->b dari pose bawaan ke arah baru
local function aim(from: Vector3, to: Vector3): CFrame
	if from.Magnitude < 1e-4 or to.Magnitude < 1e-4 then
		return CFrame.identity
	end
	return CFrame.fromRotationBetweenVectors(from.Unit, to.Unit)
end

-- IK dua ruas: paha & betis diarahkan supaya pergelangan jatuh tepat di `ankle`
local function solveLeg(s: any, side: string, front: boolean, parent: CFrame, parentJoint: Vector3, ankle: Vector3, footPitch: number)
	local J, pose = s.J, s.Pose
	local up, lo, ft = (if front then "fu" else "hu") .. side, (if front then "fl" else "hl") .. side, (if front then "ff" else "hf") .. side
	local hip = (parent * CF(J[up] - parentJoint)).Position
	local bindU, bindL = J[lo] - J[up], J[ft] - J[lo]
	local l1, l2 = bindU.Magnitude, bindL.Magnitude
	local d = ankle - hip
	local dist = math.clamp(d.Magnitude, abs(l1 - l2) + 0.01, (l1 + l2) * 0.9995)
	local dir = d.Unit
	local pole = V3(0, 0, if front then -1 else 1) -- lutut depan menekuk ke depan, tumit belakang ke belakang
	local side3 = pole - dir * pole:Dot(dir)
	side3 = side3.Unit
	local c = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local knee = hip + dir * (l1 * c) + side3 * (l1 * math.sqrt(1 - c * c))
	local tip = hip + dir * dist
	pose[up] = CF(hip) * aim(bindU, knee - hip)
	pose[lo] = CF(knee) * aim(bindL, tip - knee)
	pose[ft] = CF(tip) * ANG(footPitch, 0, 0)
end

-- Posisi telapak relatif terhadap titik berdiri. Saat menapak, telapak mundur persis secepat badan maju.
local function footPath(s: any, cfg: any, offset: number, joint: Vector3, baseStride: number): (Vector3, number)
	local w = s.Walk
	if w < 0.002 then
		return Vector3.zero, 0
	end
	local f = (s.Phase + offset) % 1
	-- Saat berbelok, kaki sisi luar melangkah lebih panjang daripada sisi dalam
	local stride = baseStride * math.clamp(1 + s.Turn * joint.X / math.max(s.Speed, 0.4), 0.3, 1.7)
	local z, y, pitch, u
	if f < cfg.Duty then
		u = f / cfg.Duty
		z, y, pitch = stride * (u - 0.5), 0, 0
	else
		u = (f - cfg.Duty) / (1 - cfg.Duty)
		z = stride * (0.5 - smooth(u))
		y = cfg.Lift * sin(pi * u)
		pitch = -0.75 * sin(pi * math.min(1, u * 1.25))
		u = 1 - smooth(u)
	end
	-- Saat berbelok, telapak depan & belakang ikut bergeser ke samping
	local stanceTime = baseStride / math.max(s.Speed, 0.4)
	local x = math.clamp(s.Turn * joint.Z * stanceTime, -baseStride * 0.9, baseStride * 0.9) * (0.5 - u)
	-- Ketika mulai/berhenti, telapak diangkat sedikit supaya tidak terseret
	y += cfg.Lift * 0.6 * 4 * w * (1 - w) * math.min(1, abs(z) / (stride * 0.5))
	return V3(x * w, y * math.min(1, w * 1.6), z * w), pitch * w
end

local function quadruped(s: any, cfg: any, inp: Input, dt: number)
	local J, pose, t, seed = s.J, s.Pose, s.T, s.Seed
	local w, g = s.Walk, s.Graze
	local idle = (1 - w) * (1 - g)
	local ph = s.Phase * 2 * pi

	-- Badan: naik-turun 2x per siklus, bergoyang lembut, dan bernapas
	-- Saat diam, berat badan pelan-pelan dipindah dari satu sisi ke sisi lain
	local breathe = sin(t * 1.7) * 0.018
	local shift = noise(t * 0.17, seed + 20) * (1 - w)
	local bounce = math.clamp(s.Speed / cfg.Speed, 0.6, 1.7)
	local bodyPos = J.body + V3(sin(ph) * cfg.Sway * w + shift * cfg.Sway * 1.1, -cfg.Crouch * (1 - 0.75 * g) + cos(ph * 2 + 0.6) * cfg.Bob * bounce * w + breathe * (1 - w) - abs(shift) * 0.03, sin(ph * 2) * 0.03 * w)
	local body = CF(bodyPos) * ANG(sin(ph * 2) * 0.028 * bounce * w - 0.03 * g + noise(t * 0.13, seed + 21) * 0.02 * idle, sin(ph) * 0.055 * w + shift * 0.03, sin(ph) * cfg.Roll * w + shift * 0.045)
	pose.body = body
	local chest = body * CF(J.chest - J.body) * ANG(-0.05 * g + breathe * 0.6 - sin(ph * 2 + 0.7) * 0.03 * w, -sin(ph) * 0.10 * w + s.Turn * 0.16, -sin(ph) * cfg.Roll * 1.1 * w)
	pose.chest = chest

	-- Kepala: mengangguk saat jalan, menyapu rumput saat makan, menengok pelan saat diam
	local tug = math.max(0, sin(t * 2.3 + seed)) ^ 6 -- renggutan rumput
	local fly = math.max(0, noise(t * 0.21, seed + 30) - 0.55) * 2.2 * (1 - g) -- mengibaskan kepala mengusir lalat
	local wander = noise(t * 0.22, seed) * 0.8 * idle + noise(t * 0.45, seed + 3) * 0.34 * g + sin(ph) * 0.05 * w
	local lookTotal = wander * (1 - s.LookW) + s.Look * s.LookW + s.Turn * 0.22
	local neckPitch = cfg.NeckDown * g + (sin(ph * 2 + 1.1) * cfg.Nod - 0.06) * w + (noise(t * 0.3, seed + 9) * 0.22 + sin(t * 1.7 - 0.5) * 0.02) * idle + 0.10 * inp.Happy
	local headPitch = cfg.HeadDown * g + tug * 0.16 * g - sin(ph * 2 + 0.5) * cfg.Nod * 0.7 * w + noise(t * 0.35, seed + 5) * 0.18 * idle
	local neck = chest * CF(J.neck - J.chest + cfg.NeckDrop * g) * ANG(neckPitch, lookTotal * 0.55, 0)
	pose.neck = neck
	local stretch = 1 + (cfg.Stretch - 1) * g
	local head = neck * CF((J.head - J.neck) * stretch) * ANG(headPitch, lookTotal * 0.55, sin(t * 3.4) * 0.16 * inp.Happy + noise(t * 0.4, seed + 6) * 0.10 * idle + sin(t * 17) * 0.30 * fly)
	pose.head = head

	-- Mengunyah: rahang turun dan bergeser ke samping seperti hewan memamah biak
	local chewing = math.max(g * (1 - tug), idle * smooth(noise(t * 0.12, seed + 2) * 3), inp.Happy)
	local chew = t * 6.4
	pose.jaw = head * CF(J.jaw - J.head) * ANG(-(0.5 - 0.5 * cos(chew)) * 0.13 * chewing, sin(chew) * 0.09 * chewing, 0)

	for i, side in ipairs({ "L", "R" }) do
		local x = if i == 1 then -1 else 1
		local burst = math.max(0, noise(t * 0.8, seed + 11 * i) - 0.35) * 1.5 -- kibasan telinga sesekali
		pose["ear" .. side] = head * CF(J["ear" .. side] - J.head) * ANG(0, x * (0.10 * w + burst * sin(t * 24) * 0.5), x * (-0.12 * g + burst * sin(t * 24 + 1) * 0.4 + 0.18 * inp.Happy))
	end

	-- Ekor: tiap ruas menyusul ruas sebelumnya sehingga melecut, bukan kaku seperti tongkat
	local swish = cfg.TailAmp * (0.25 + 0.75 * smooth(noise(t * 0.25, seed + 4) * 1.6 + 0.35) + 0.5 * inp.Happy)
	local rate = cfg.TailSpeed * (1 + inp.Happy * 0.8)
	local tail = body * CF(J.tail1 - J.body) * ANG(0.05 + 0.04 * sin(ph * 2) * w, 0, sin(t * rate) * swish)
	pose.tail1 = tail
	if J.tail2 then
		tail = tail * CF(J.tail2 - J.tail1) * ANG(0.05 * sin(t * rate * 0.7), 0, sin(t * rate - 0.8) * swish * 1.05)
		pose.tail2 = tail
		tail = tail * CF(J.tail3 - J.tail2) * ANG(0, 0, sin(t * rate - 1.6) * swish * 1.3)
		pose.tail3 = tail
	end

	local stride = cfg.Stride * (0.55 + 0.45 * math.clamp(s.Speed / cfg.Speed, 0, 1.4))
	s.Phase = (s.Phase + s.Speed * dt * cfg.Duty / stride) % 1
	for _, leg in ipairs(LEGS) do
		local ankleJoint = J[(if leg.Front then "ff" else "hf") .. leg.Side]
		local off, pitch = footPath(s, cfg, leg.Offset, ankleJoint, stride)
		-- Saat merumput satu kaki depan maju sedikit, seperti hewan sungguhan
		if leg.Front then
			off += V3(0, 0, (if (leg.Side == "L") == (seed % 2 < 1) then -0.22 else 0.10) * cfg.Stride * g)
		end
		solveLeg(s, leg.Side, leg.Front, if leg.Front then chest else body, if leg.Front then J.chest else J.body, ankleJoint + off, pitch)
	end
end

local function hen(s: any, inp: Input, dt: number)
	local J, pose, t, seed = s.J, s.Pose, s.T, s.Seed
	local w, g = s.Walk, s.Graze
	local idle = (1 - w) * (1 - g)
	local ph = s.Phase * 2 * pi

	-- Mematuk: beberapa patukan cepat, lalu menegakkan kepala dan melihat sekeliling
	local cycle = (t * 0.42 + seed * 0.3) % 1
	local alert = smooth((cycle - 0.66) * 14) * (1 - smooth((cycle - 0.94) * 16))
	local beat = (t * 2.1) % 1
	local peck = (if beat < 0.22 then smooth(beat / 0.22) elseif beat < 0.34 then 1 else 1 - smooth((beat - 0.34) / 0.3)) * (1 - alert)
	local down = g * (1 - alert)

	local body = CF(J.body + V3(sin(ph) * 0.035 * w, cos(ph * 2) * 0.032 * w - (0.07 + 0.11 * peck) * down + sin(t * 2.6) * 0.008, 0))
		* ANG(-0.40 * down - 0.16 * peck * down + (0.05 - 0.16 * math.clamp(s.Speed / HEN.Speed - 1, 0, 1)) * w + sin(ph * 2) * 0.03 * w, sin(ph) * 0.11 * w, sin(ph) * 0.12 * w)
	pose.body = body

	-- Kepala ayam diam di tempat selagi badan maju, lalu menyentak ke depan
	local stride = HEN.Stride * (0.6 + 0.4 * math.clamp(s.Speed / HEN.Speed, 0, 1.2))
	local h = (s.Phase * 2 + 0.15) % 1
	local thrust = if h < 0.68 then (h / 0.68 - 0.5) else (0.5 - smooth((h - 0.68) / 0.32))
	local headShift = V3(0, 0, thrust * 0.24 * w)
	-- Tolehan ayam itu cepat dan patah-patah: tahan arah, lalu pindah
	local slot = math.floor(t * 1.1 + seed)
	local k = smooth(((t * 1.1 + seed) % 1) * 7)
	local a0, a1 = noise((slot - 1) * 0.77, seed + 1), noise(slot * 0.77, seed + 1)
	local glance = (a0 + (a1 - a0) * k) * 0.95 * math.max(idle, alert * g)
	local look = glance * (1 - s.LookW) + s.Look * s.LookW
	local neck = body * CF(J.neck - J.body + headShift * 0.5) * ANG(0.55 * down * 0.4 - (1.12 + 0.42 * peck) * down - thrust * 0.22 * w, look * 0.35, 0)
	pose.neck = neck
	local head = neck * CF((J.head - J.neck) * (1 + 0.22 * peck * down) + headShift * 0.6) * ANG((0.42 - 0.2 * peck) * down + thrust * 0.22 * w, look * 0.75, sin(t * 5) * 0.18 * inp.Happy + noise(slot * 0.5, seed + 8) * 0.2 * idle)
	pose.head = head

	pose.tail1 = body * CF(J.tail1 - J.body) * ANG(0.10 * sin(ph * 2) * w + 0.05 * sin(t * 1.9) - 0.12 * down, 0.05 * sin(t * 1.3), 0)
	local flap = math.max(inp.Happy, smooth(noise(t * 0.35, seed + 12) * 5 - 3.0) * idle, smooth(s.Speed / HEN.Speed * 2 - 2.6) * w * 0.9)
	for i, side in ipairs({ "L", "R" }) do
		local x = if i == 1 then -1 else 1
		pose["wing" .. side] = body * CF(J["wing" .. side] - J.body) * ANG(0, -x * 0.12 * flap, x * (0.03 * sin(ph * 2) * w + flap * (0.55 + 0.5 * sin(t * 30))))
	end

	s.Phase = (s.Phase + s.Speed * dt * HEN.Duty / stride) % 1
	for i, side in ipairs({ "L", "R" }) do
		local ankleJoint = J["hf" .. side]
		local off, pitch = footPath(s, HEN, (i - 1) * 0.5, ankleJoint, stride)
		solveLeg(s, side, false, body, J.body, ankleJoint + off, pitch * 1.2)
	end
end

local function fish(s: any, inp: Input)
	-- Gelombang merambat dari kepala ke ekor, makin ke belakang makin lebar
	local J, pose = s.J, s.Pose
	local a = s.Swim or 0
	local amp = 0.75 + 0.55 * math.clamp(s.Speed / 5, 0, 1.4)
	local bend = math.clamp(s.Turn, -1.4, 1.4) * 0.10
	pose.front = CF(J.front) * ANG(0, sin(a) * 0.07 * amp - bend, 0)
	pose.mid = pose.front * CF(J.mid - J.front) * ANG(0, sin(a - 0.9) * 0.12 * amp + bend, 0)
	pose.rear = pose.mid * CF(J.rear - J.mid) * ANG(0, sin(a - 1.9) * 0.24 * amp + bend, 0)
	pose.tail = pose.rear * CF(J.tail - J.rear) * ANG(0, sin(a - 2.9) * 0.40 * amp + bend * 1.5, 0)
end

local function butterfly(s: any)
	-- Kepak cepat diselingi melayang sebentar dengan sayap terbuka
	local J, pose, t = s.J, s.Pose, s.T
	local glide = smooth(noise(t * 0.5, s.Seed) * 3 - 0.4)
	local lift = 0.5 + 0.95 * sin(t * 17 + s.Seed) * (1 - glide)
	pose.body = CF(J.body) * ANG(0.12, 0, 0)
	pose.wingL = pose.body * CF(J.wingL - J.body) * ANG(0, 0, -lift)
	pose.wingR = pose.body * CF(J.wingR - J.body) * ANG(0, 0, lift)
end

-- Majukan gerak satu frame. `out[i]` = perpindahan tulang ke-i dari pose bawaan (ruang model, tanah di Y = 0).
function AnimalMotion.step(s: any, dt: number, inp: Input, out: { CFrame })
	s.T += dt
	s.Speed = damp(s.Speed, inp.Speed, 10, dt)
	s.Turn = damp(s.Turn, math.clamp(inp.YawRate, -3, 3), 6, dt)
	s.Walk = damp(s.Walk, if inp.Speed > 0.12 then 1 else 0, 6, dt)
	s.Graze = damp(s.Graze, if inp.Mode == "Graze" and inp.Speed < 0.25 then 1 else 0, if s.Kind == "Chicken" then 5 else 2.2, dt)
	s.LookW = damp(s.LookW, if inp.LookYaw then 1 else 0, 4, dt)
	if inp.LookYaw then
		s.Look = damp(s.Look, math.clamp(inp.LookYaw, -1.25, 1.25), 5, dt)
	end

	local quad = (QUADRUPED :: any)[s.Kind]
	if quad then
		quadruped(s, quad, inp, dt)
	elseif s.Kind == "Chicken" then
		hen(s, inp, dt)
	elseif s.Kind == "Fish" then
		s.Swim = ((s.Swim or s.Seed) + (3.2 + s.Speed * 1.15) * dt) % (2 * pi)
		fish(s, inp)
	else
		butterfly(s)
	end
	for name, i in pairs(s.I) do
		out[i] = s.Pose[name] * CF(-s.J[name])
	end
end

return AnimalMotion
