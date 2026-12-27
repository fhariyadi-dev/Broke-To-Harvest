--!nonstrict
-- StarterPlayerScripts/Controllers/BikeRider.luau
-- POSE PENGENDARA SEPEDA: naik dari sisi kiri (kaki kanan diayun lewat belakang sadel), lalu mengayuh sungguhan.
-- Telapak kaki menempel pada pedal yang berputar, tangan menggenggam stang, dan badan sedikit bergoyang mengikuti kayuhan.
-- Semua sasaran dihitung dalam ruang sepeda (Chassis): -Z = depan, tanah di Y = -1.29.

local FishingRig = require(script.Parent:WaitForChild("FishingRig"))

local BikeRider = {}

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos = math.rad, math.sin, math.cos

local MOUNT_TIME = 0.95
local GROUND_Y = -1.29
local HIP_SEATED = V3(0, 1.76, 0.92) -- titik sendi pinggul saat duduk di sadel
local GRIP = V3(1.13, 2.46, -0.66)
local CRANK_AT = V3(0, 0.05, 0.42)
local PEDAL_X, PEDAL_R = 0.62, 0.4

local function smooth(t: number, a: number, b: number): number
	local x = math.clamp((t - a) / (b - a), 0, 1)
	return x * x * (3 - 2 * x)
end

local function approach(now: number, goal: number, rate: number, dt: number): number
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end

function BikeRider.new(humanoid: Humanoid): any
	local char = humanoid.Parent :: Model
	local joints = FishingRig.ReadJoints(char)
	local complete = true
	for _, name in ipairs(FishingRig.Limbs) do
		complete = complete and joints[name] ~= nil
	end
	local self: any = {
		Humanoid = humanoid, Char = char, Root = char:FindFirstChild("HumanoidRootPart"),
		Joints = joints, IsR15 = complete, T = 0, Effort = 0, Lean = 8, Steer = 0, Pedaling = false,
	}
	if complete then
		local rest = { HumanoidRootPart = CFrame.identity }
		for _, name in ipairs(FishingRig.Limbs) do
			local j = joints[name]
			rest[name] = rest[j.Part0.Name] * j.C0 * j.C1:Inverse()
		end
		self.Rest = rest
	end
	return self
end

-- Titik pedal (ruang sepeda). side: 1 = kanan, -1 = kiri
local function pedalAt(crank: number, side: number): Vector3
	return CRANK_AT + V3(side * PEDAL_X, side * PEDAL_R * cos(crank), -side * PEDAL_R * sin(crank))
end

function BikeRider.Step(self: any, dt: number, bike: CFrame, crank: number, speed: number, steer: number)
	local root = self.Root
	if not root or not root.Parent then
		return
	end
	self.T += dt
	local m = math.min(self.T / MOUNT_TIME, 1)
	self.Effort = approach(self.Effort, if self.Pedaling then 1 else 0, 5, dt)
	self.Lean = approach(self.Lean, 9 + 7 * self.Effort + math.clamp(speed / 34, 0, 1) * 4, 4, dt)
	self.Steer = approach(self.Steer, steer, 7, dt)
	local effort, seated = self.Effort, smooth(m, 0.35, 0.95)
	local up, right, look = bike.UpVector, bike.RightVector, bike.LookVector
	local J = self.Joints
	local base = root.CFrame

	local function legGoal(side: number, sole: number): (Vector3, number)
		-- (posisi telapak dalam ruang sepeda, sudut jinjit)
		local pedal = pedalAt(crank, side) + V3(0, sole + 0.05, 0.14)
		local low = (0.05 + PEDAL_R - (pedal.Y - sole - 0.05)) / (2 * PEDAL_R) -- 1 saat pedal di bawah
		local tip = 6 + 20 * low
		if m >= 1 then
			return pedal, tip
		end
		local floorY = GROUND_Y + sole
		if side < 0 then
			-- Kaki kiri bertumpu di tanah sampai badan naik, baru mencari pedal
			local ground = V3(-1.75, floorY, 0.45)
			local k = smooth(m, 0.55, 1)
			return ground:Lerp(pedal, k) + V3(0, sin(math.pi * k) * 0.25, 0), tip * k
		end
		-- Kaki kanan: tanah -> diayun tinggi melewati boncengan -> pedal kanan
		local a, b, c = V3(-1.0, floorY, 0.75), V3(-0.55, 1.75, 2.75), V3(1.05, 1.35, 1.75)
		local k1, k2, k3 = smooth(m, 0.05, 0.42), smooth(m, 0.36, 0.7), smooth(m, 0.64, 1)
		return a:Lerp(b, k1):Lerp(c, k2):Lerp(pedal, k3), 24 * (k1 - k3) + tip * k3
	end

	local stroke = sin(crank)
	local lean = (if m < 1 then self.Lean + 16 * sin(math.pi * m) else self.Lean)
	local roll = 2.2 * stroke * effort - self.Steer * 3

	if self.IsR15 then
		local world: { [string]: CFrame } = {}
		local rest = self.Rest
		-- Panggul: berdiri di kiri sepeda -> naik -> duduk
		local legUp, legLow, foot = J.LeftUpperLeg, J.LeftLowerLeg, J.LeftFoot
		local legLength = (legUp.C1.Position - legLow.C0.Position).Magnitude + (legLow.C1.Position - foot.C0.Position).Magnitude + foot.C1.Position.Y + foot.Part1.Size.Y / 2
		local standing = V3(-1.35, GROUND_Y + legLength * 0.985, 0.6)
		local hip = standing:Lerp(HIP_SEATED + V3(0.035 * stroke * effort, 0.02 * cos(crank * 2) * effort, 0), smooth(m, 0.22, 0.82))
		hip += V3(0, sin(math.pi * smooth(m, 0.25, 1)) * 0.34, 0)
		local pelvisRot = ANG(rad(-lean * 0.55), rad(3 * stroke * effort), rad(roll))
		local hipMid = (J.LeftUpperLeg.C0.Position + J.RightUpperLeg.C0.Position) / 2
		world.LowerTorso = bike * CF(hip) * pelvisRot * CF(-hipMid)
		local waist = J.UpperTorso
		world.UpperTorso = world.LowerTorso * waist.C0 * ANG(rad(-lean * 0.75), rad(-2.5 * stroke * effort), rad(-roll * 1.3)) * waist.C1:Inverse()
		local neck = J.Head
		world.Head = world.UpperTorso * neck.C0 * ANG(rad(lean * 1.05), rad(-self.Steer * 16), rad(roll * 0.4)) * neck.C1:Inverse()

		for _, name in ipairs({ "Left", "Right" }) do
			local side = if name == "Left" then -1 else 1
			-- Kaki
			local ju, jl, jf = J[name .. "UpperLeg"], J[name .. "LowerLeg"], J[name .. "Foot"]
			local goal, tip = legGoal(side, jf.Part1.Size.Y / 2)
			local hipAt = (world.LowerTorso * ju.C0).Position
			local footCF = bike * CF(goal) * ANG(rad(-tip), 0, 0) * (rest[name .. "Foot"] - rest[name .. "Foot"].Position)
			local ankle = (footCF * jf.C1).Position
			local a, b = ju.C1.Position, jl.C0.Position
			local c, d = jl.C1.Position, jf.C0.Position
			local pole = (look + up * 0.35 + right * side * (0.12 + 0.5 * (1 - seated))).Unit
			local knee, reach = FishingRig.SolveTwoBone(hipAt, ankle, (b - a).Magnitude, (d - c).Magnitude, pole)
			world[name .. "UpperLeg"] = FishingRig.LimbFrame(hipAt, a, b, (knee - hipAt).Unit, pole)
			world[name .. "LowerLeg"] = FishingRig.LimbFrame(knee, c, d, (reach - knee).Unit, pole)
			world[name .. "Foot"] = CF(reach) * (footCF - footCF.Position) * CF(-jf.C1.Position)

			-- Lengan: menggenggam stang; tangan kanan menyusul saat badan sudah naik
			local au, al, ah = J[name .. "UpperArm"], J[name .. "LowerArm"], J[name .. "Hand"]
			local shoulder = (world.UpperTorso * au.C0).Position
			local grip = bike * V3(side * GRIP.X, GRIP.Y + 0.02 * stroke * side * effort, GRIP.Z)
			if side > 0 and m < 1 then
				grip = (bike * V3(0.1, 1.75, 0.55)):Lerp(grip, smooth(m, 0.5, 0.95)) -- bertumpu di sadel dulu
			end
			local ua, ub = au.C1.Position, al.C0.Position
			local la, lb = al.C1.Position, ah.C0.Position
			local toward = grip - shoulder
			local wristGoal = grip - (if toward.Magnitude > 0.1 then toward.Unit else look) * (ah.Part1.Size.Y * 0.3)
			local out = (right * side * 0.4 - up * 0.9 - look * 0.25).Unit
			local elbow, wrist = FishingRig.SolveTwoBone(shoulder, wristGoal, (ub - ua).Magnitude, (lb - la).Magnitude, out)
			world[name .. "UpperArm"] = FishingRig.LimbFrame(shoulder, ua, ub, (elbow - shoulder).Unit, up)
			world[name .. "LowerArm"] = FishingRig.LimbFrame(elbow, la, lb, (wrist - elbow).Unit, up)
			local handDir = grip - wrist
			handDir = if handDir.Magnitude > 0.05 then handDir.Unit else (wrist - elbow).Unit
			world[name .. "Hand"] = FishingRig.LimbFrame(wrist, ah.C1.Position, ah.C1.Position - V3(0, 1, 0), handDir, up)
		end

		for _, name in ipairs(FishingRig.Limbs) do
			local j = J[name]
			if j.Joint.Parent then
				local parent = if j.Part0 == root then base else world[j.Part0.Name]
				j.Joint.Transform = (parent * j.C0):Inverse() * world[name] * j.C1
			end
		end
		self.World = world
	else
		-- Avatar R6: paha mengikuti pedal, lengan ke stang
		local torso = self.Char:FindFirstChild("Torso")
		if not torso then
			return
		end
		for _, item in ipairs({ { "Right Leg", 1 }, { "Left Leg", -1 }, { "Right Arm", 1 }, { "Left Arm", -1 } }) do
			local j = J[item[1]]
			if j and j.Joint.Parent then
				local isLeg = string.find(item[1], "Leg") ~= nil
				local goal = if isLeg then legGoal(item[2], 0) else V3(item[2] * GRIP.X, GRIP.Y, GRIP.Z)
				local at = (torso.CFrame * j.C0).Position
				local top = V3(j.C1.Position.X, j.C1.Position.Y, 0)
				local frame = FishingRig.LimbFrame(at, top, top - V3(0, 1, 0), (bike * goal - at).Unit, if isLeg then look + up * 0.3 else up)
				j.Joint.Transform = (torso.CFrame * j.C0):Inverse() * frame * j.C1
			end
		end
	end
end

function BikeRider.Release(self: any)
	for _, j in pairs(self.Joints) do
		if j.Joint.Parent then
			j.Joint.Transform = CFrame.identity
		end
	end
end

return BikeRider
