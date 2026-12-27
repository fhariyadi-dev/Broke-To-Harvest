--!nonstrict
-- StarterPlayerScripts/Controllers/FishingRig.luau
-- POSE MEMANCING SELURUH BADAN + JORAN 3D YANG MELENGKUNG.
--   * Joran digerakkan lebih dulu, lalu kedua tangan "mengejar" pegangan & engkolnya (IK), sehingga tangan
--     selalu benar-benar menggenggam joran. Kaki tetap menapak walau badan condong atau merendah.
--   * Semua perpindahan memakai pegas teredam: tidak ada pose yang melompat.
--   * Avatar Roblox terbaru memakai AnimationConstraint, yang lama Motor6D. Keduanya didukung di sini.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FishingRig = {}

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, sin, cos, exp = math.rad, math.sin, math.cos, math.exp

local ROD_SEGMENTS = 14
local ROD_LENGTH = 7.6
local LIMBS = {
	"LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
}

-- ===== Membaca sendi avatar =====
local function partOf(att: Instance?): BasePart?
	local node = att
	while node and not node:IsA("BasePart") do
		node = node.Parent
	end
	return node :: BasePart?
end

local function readJoint(d: Instance): any
	if d:IsA("AnimationConstraint") then
		local a0, a1 = (d :: any).Attachment0, (d :: any).Attachment1
		local p0, p1 = partOf(a0), partOf(a1)
		if p0 and p1 then
			return { Joint = d, Part0 = p0, Part1 = p1, C0 = p0.CFrame:ToObjectSpace(a0.WorldCFrame), C1 = p1.CFrame:ToObjectSpace(a1.WorldCFrame) }
		end
	elseif d:IsA("Motor6D") then
		local m = d :: Motor6D
		if m.Part0 and m.Part1 then
			return { Joint = m, Part0 = m.Part0, Part1 = m.Part1, C0 = m.C0, C1 = m.C1 }
		end
	end
	return nil
end

function FishingRig.ReadJoints(char: Model): { [string]: any }
	local joints = {}
	for _, d in ipairs(char:GetDescendants()) do
		local j = readJoint(d)
		if j and j.Part1.Parent == char then
			joints[j.Part1.Name] = j
		end
	end
	return joints
end

-- ===== Alat matematika =====
local function spring(s: any, key: string, goal: number, omega: number, dt: number): number
	local p = s[key]
	if not p then
		p = { goal, 0 }
		s[key] = p
	end
	-- Pegas teredam kritis (solusi eksak, stabil di FPS berapa pun)
	local x, v = p[1] - goal, p[2]
	local e = exp(-omega * dt)
	local k = (v + omega * x) * dt
	p[1] = goal + (x + k) * e
	p[2] = (v - omega * k) * e
	return p[1]
end

local function perpendicular(v: Vector3, axis: Vector3, spare: Vector3): Vector3
	local r = v - axis * v:Dot(axis)
	if r.Magnitude < 1e-3 then
		r = spare - axis * spare:Dot(axis)
	end
	return r.Unit
end

-- Anggota badan yang di pose bawaan memanjang dari `from` ke `to` (ruang part), diarahkan ke `dir`; sisi depannya ke `front`
local function limbFrame(at: Vector3, from: Vector3, to: Vector3, dir: Vector3, front: Vector3): CFrame
	local up = -dir
	local back = -perpendicular(front, dir, V3(0, 1, 0))
	local rot = CFrame.fromMatrix(Vector3.zero, up:Cross(back), up, back)
	local now = rot * (to - from)
	if now.Magnitude > 1e-3 then
		rot = CFrame.fromRotationBetweenVectors(now.Unit, dir) * rot
	end
	return CF(at - rot * from) * rot
end

-- IK dua ruas: kembalikan posisi siku/lutut dan ujung yang terjangkau
local function solveTwoBone(root: Vector3, goal: Vector3, l1: number, l2: number, pole: Vector3): (Vector3, Vector3)
	local d = goal - root
	local dist = math.clamp(d.Magnitude, math.abs(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	local dir = if d.Magnitude > 1e-3 then d.Unit else V3(0, -1, 0)
	local side = perpendicular(pole, dir, V3(0, 0, 1))
	local c = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	return root + dir * (l1 * c) + side * (l1 * math.sqrt(1 - c * c)), root + dir * dist
end

-- Dipakai juga oleh BikeRider
FishingRig.Limbs = LIMBS
FishingRig.LimbFrame = limbFrame
FishingRig.SolveTwoBone = solveTwoBone

-- ===== Joran =====
local function rodPart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local ROD_LOOKS = {
	{ Grip = Color3.fromRGB(192, 152, 102), Blank = Color3.fromRGB(128, 84, 46), Tip = Color3.fromRGB(196, 156, 98), Metal = Color3.fromRGB(206, 170, 92), Material = Enum.Material.Wood },
	{ Grip = Color3.fromRGB(38, 44, 52), Blank = Color3.fromRGB(42, 56, 74), Tip = Color3.fromRGB(92, 168, 214), Metal = Color3.fromRGB(150, 196, 226), Material = Enum.Material.SmoothPlastic },
	{ Grip = Color3.fromRGB(96, 62, 34), Blank = Color3.fromRGB(232, 184, 62), Tip = Color3.fromRGB(255, 224, 118), Metal = Color3.fromRGB(255, 216, 96), Material = Enum.Material.Metal },
}

local function buildRod(level: number): any
	local look = ROD_LOOKS[level]
	local model = Instance.new("Model")
	model.Name = "JoranPancing3D"
	local rod: any = { Model = model, Segments = {}, Guides = {} }
	rod.Butt = rodPart(model, "GagangBawah", V3(1.5, 0.27, 0.27), look.Grip, Enum.Material.Wood, Enum.PartType.Cylinder)
	rod.ButtCap = rodPart(model, "TutupGagang", V3(0.14, 0.33, 0.33), look.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	rod.Fore = rodPart(model, "GagangDepan", V3(0.85, 0.25, 0.25), look.Grip, Enum.Material.Wood, Enum.PartType.Cylinder)
	rod.Seat = rodPart(model, "DudukanGulungan", V3(0.75, 0.2, 0.2), look.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	rod.Stem = rodPart(model, "KakiGulungan", V3(0.12, 0.42, 0.12), look.Metal, Enum.Material.Metal)
	rod.Spool = rodPart(model, "Gulungan", V3(0.42, 0.5, 0.5), Color3.fromRGB(232, 238, 240), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	rod.SpoolRim = rodPart(model, "BibirGulungan", V3(0.09, 0.62, 0.62), look.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
	rod.Arm = rodPart(model, "Engkol", V3(0.07, 0.46, 0.09), look.Metal, Enum.Material.Metal)
	rod.Knob = rodPart(model, "KenopEngkol", V3(0.32, 0.2, 0.2), look.Grip, Enum.Material.Wood, Enum.PartType.Cylinder)
	for i = 1, ROD_SEGMENTS do
		local u = (i - 0.5) / ROD_SEGMENTS
		local w = 0.17 * (1 - u) + 0.045 * u
		rod.Segments[i] = rodPart(model, "Batang", V3(1, w, w), look.Blank:Lerp(look.Tip, u * u), look.Material, Enum.PartType.Cylinder)
		if i % 3 == 2 or i == ROD_SEGMENTS then
			local size = 0.30 * (1 - u) + 0.12 * u
			rod.Guides[i] = rodPart(model, "CincinTali", V3(0.05, size, size), look.Metal, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	rod.TipPart = rodPart(model, "UjungJoran", V3(0.1, 0.1, 0.1), look.Tip, Enum.Material.SmoothPlastic)
	rod.TipAttachment = Instance.new("Attachment")
	rod.TipAttachment.Parent = rod.TipPart
	return rod
end

local function along(from: Vector3, to: Vector3, up: Vector3): CFrame
	return CFrame.lookAt((from + to) / 2, to, up) * ANG(0, rad(90), 0)
end

-- `grip` = titik genggam tangan kanan. Batang makin ke ujung makin melengkung ke arah tarikan tali.
local function poseRod(rod: any, grip: Vector3, dir: Vector3, up: Vector3, pullDir: Vector3, bend: number, crank: number)
	local side = dir:Cross(up).Unit
	rod.Butt.CFrame = along(grip - dir * 1.15, grip + dir * 0.35, up)
	rod.ButtCap.CFrame = along(grip - dir * 1.24, grip - dir * 1.1, up)
	rod.Seat.CFrame = along(grip + dir * 0.3, grip + dir * 1.05, up)
	rod.Fore.CFrame = along(grip + dir * 1.0, grip + dir * 1.85, up)
	local reel = grip + dir * 0.46 - up * 0.42
	rod.Stem.CFrame = CFrame.lookAt(grip + dir * 0.6 - up * 0.2, grip + dir * 2 - up * 0.2, up)
	rod.Spool.CFrame = along(reel - dir * 0.1, reel + dir * 0.32, up)
	rod.SpoolRim.CFrame = along(reel + dir * 0.28, reel + dir * 0.36, up)
	-- Engkol berputar di sisi kiri joran
	local spin = (dir * cos(crank) + up * sin(crank))
	local hub = reel - side * 0.26
	rod.Arm.CFrame = CFrame.fromMatrix(hub + spin * 0.17, side, spin, side:Cross(spin))
	local knob = hub + spin * 0.34 - side * 0.17
	rod.Knob.CFrame = along(knob - side * 0.16, knob + side * 0.16, up)

	local at, d = grip + dir * 1.75, dir
	local step = (ROD_LENGTH - 1.75) / ROD_SEGMENTS
	for i = 1, ROD_SEGMENTS do
		local u = i / ROD_SEGMENTS
		local toward = pullDir - d * pullDir:Dot(d)
		if toward.Magnitude > 1e-3 then
			d = (d + toward * (bend * (0.25 + 1.5 * u * u) / ROD_SEGMENTS)).Unit
		end
		local nextAt = at + d * step
		local cf = along(at, nextAt, up)
		local seg = rod.Segments[i]
		seg.Size = V3(step + 0.05, seg.Size.Y, seg.Size.Z)
		seg.CFrame = cf
		local guide = rod.Guides[i]
		if guide then
			local down = -perpendicular(up, d, side)
			guide.CFrame = along(nextAt - d * 0.03 + down * (guide.Size.Y * 0.6), nextAt + d * 0.03 + down * (guide.Size.Y * 0.6), up)
		end
		at = nextAt
	end
	rod.TipPart.CFrame = CF(at)
	rod.Tip, rod.TipDir, rod.KnobPos = at, d, knob
end

-- ===== Sasaran gerak tiap tahap =====
-- Pitch = sudut joran dari mendatar, Lean > 0 = condong ke sungai, Grip = posisi genggaman terhadap dada (kanan, atas, depan)
local STANCES = {
	Hold = { Pitch = 34, Yaw = 0, Lean = 4, Twist = -16, Crouch = 0.12, Shift = 0, Grip = V3(0.20, -0.36, 0.86), Omega = 6, Two = 1 },
	Windup = { Pitch = 122, Yaw = -30, Lean = -9, Twist = -30, Crouch = 0.24, Shift = -0.28, Grip = V3(1.02, 0.30, 0.50), Omega = 8.5, Two = 0.9 },
	Cast = { Pitch = 16, Yaw = 0, Lean = 15, Twist = 16, Crouch = 0.2, Shift = 0.32, Grip = V3(0.30, 0.10, 1.12), Omega = 19, Two = 1 },
	Settle = { Pitch = 34, Yaw = 0, Lean = 5, Twist = -14, Crouch = 0.12, Shift = 0.05, Grip = V3(0.20, -0.34, 0.88), Omega = 5, Two = 1 },
	Bite = { Pitch = 20, Yaw = 0, Lean = 9, Twist = -12, Crouch = 0.26, Shift = 0.14, Grip = V3(0.20, -0.28, 0.94), Omega = 13, Two = 1 },
	Reel = { Pitch = 52, Yaw = 0, Lean = -11, Twist = -18, Crouch = 0.4, Shift = -0.3, Grip = V3(0.18, -0.34, 0.80), Omega = 9, Two = 1 },
	Catch = { Pitch = 72, Yaw = -8, Lean = -6, Twist = -16, Crouch = 0.1, Shift = -0.1, Grip = V3(0.20, -0.16, 0.84), Omega = 6, Two = 1 },
}

function FishingRig.new(char: Model, level: number, lookDir: Vector3): any
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart
	local joints = FishingRig.ReadJoints(char)
	local complete = true
	for _, name in ipairs(LIMBS) do
		complete = complete and joints[name] ~= nil
	end
	local self: any = {
		Char = char, Root = hrp, Joints = joints, IsR15 = complete, Rod = buildRod(level), S = {}, T = 0,
		Look = lookDir, Crank = 0, CrankSpeed = 0, Kick = 0, Rest = {}, Hidden = {},
	}
	self.Rod.Model.Parent = Workspace

	-- Alat tani di tangan disembunyikan selama memancing
	for _, tool in ipairs(char:GetChildren()) do
		if tool:IsA("Tool") then
			for _, p in ipairs(tool:GetDescendants()) do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 1
					table.insert(self.Hidden, p)
				end
			end
		end
	end

	self.WasAnchored = hrp.Anchored
	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + lookDir)
	hrp.Anchored = true

	if complete then
		-- Pose berdiri bawaan (semua sendi netral), dalam ruang HumanoidRootPart
		local rest = { HumanoidRootPart = CFrame.identity }
		for _, name in ipairs(LIMBS) do
			local j = joints[name]
			rest[name] = rest[j.Part0.Name] * j.C0 * j.C1:Inverse()
		end
		self.Rest = rest
	else
		self.RShoulder = joints["Right Arm"]
		self.LShoulder = joints["Left Arm"]
	end
	return self
end

-- info: Phase, Aim (titik yang ditarik/dilihat), Tension 0..1, Reeling 0..1, Fight -1..1
function FishingRig.Step(self: any, dt: number, info: any)
	self.T += dt
	local t, s = self.T, self.S
	local stance = STANCES[info.Phase] or STANCES.Hold
	local w = stance.Omega
	self.Kick = math.max(0, self.Kick - dt * 2.2)
	local kick = spring(s, "Kick", self.Kick, 16, dt)
	local tension = spring(s, "Tension", info.Tension or 0, 9, dt)
	local fight = spring(s, "Fight", info.Fight or 0, 5, dt)
	local reeling = spring(s, "Reeling", info.Reeling or 0, 7, dt)

	-- Napas selalu ada; saat menggulung, joran diangkat pelan lalu diturunkan (pumping)
	local breathe = sin(t * 1.9)
	local pump = sin(t * 3.1) * reeling
	local shiver = (math.noise(t * 7, 3.1) * 2) * tension
	local pitch = spring(s, "Pitch", stance.Pitch + pump * 9, w, dt) + breathe * 0.9 + kick * 24 + shiver * 2.2
	local yaw = spring(s, "Yaw", stance.Yaw, w, dt) + fight * 16 * tension
	local lean = spring(s, "Lean", stance.Lean - pump * 3, w * 0.8, dt) - kick * 13 + breathe * 0.8
	local twist = spring(s, "Twist", stance.Twist, w * 0.85, dt) + fight * 9 * tension - kick * 5
	local crouch = spring(s, "Crouch", stance.Crouch, w * 0.8, dt) + kick * 0.14 - breathe * 0.012
	local shift = spring(s, "Shift", stance.Shift, w * 0.7, dt) - kick * 0.16
	local gx = spring(s, "GX", stance.Grip.X, w, dt) + fight * 0.10 * tension
	local gy = spring(s, "GY", stance.Grip.Y + pump * 0.13, w, dt) + kick * 0.26 + breathe * 0.012
	local gz = spring(s, "GZ", stance.Grip.Z - pump * 0.08, w, dt) - kick * 0.2
	local bend = spring(s, "Bend", (info.Tension or 0) * 1.5 + (if info.Phase == "Windup" then 0.25 else 0), 14, dt) + kick * 0.75 + shiver * 0.12

	self.CrankSpeed = spring(s, "Crank", 9.5 * (info.Reeling or 0), 6, dt) + kick * 7
	self.Crank += self.CrankSpeed * dt

	local base = self.Root.CFrame
	local up, right, look = base.UpVector, base.RightVector, base.LookVector
	local chest: CFrame
	local world: { [string]: CFrame } = {}
	local J, rest = self.Joints, self.Rest

	if self.IsR15 then
		-- Pinggul: merendah & bergeser, lalu badan atas condong dan berputar
		local hip = rest.LowerTorso
		world.LowerTorso = base * CF(0, -crouch, -shift) * hip * ANG(rad(-lean * 0.35), rad(twist * 0.35), 0)
		local waist = J.UpperTorso
		world.UpperTorso = world.LowerTorso * waist.C0 * ANG(rad(-lean * 0.75), rad(twist * 0.75), rad(-fight * 3 * tension)) * waist.C1:Inverse()
		chest = world.UpperTorso
	else
		chest = (self.Char:FindFirstChild("Torso") or self.Root).CFrame
	end

	-- Joran relatif terhadap arah hadap (bukan dada), supaya bidikannya tenang walau badan bergerak
	local chestSize = if self.IsR15 then J.UpperTorso.Part1.Size.Y / 1.6 else 1
	local grip = chest.Position + right * gx + up * gy * chestSize + look * gz
	local aimYaw = rad(-yaw)
	local flat = (look * cos(aimYaw) + right * sin(-aimYaw)).Unit
	local p = rad(pitch)
	local rodDir = (flat * cos(p) + up * sin(p)).Unit
	local rodUp = (up * cos(p) - flat * sin(p)).Unit
	local pull = info.Aim - (self.Rod.Tip or (grip + rodDir * ROD_LENGTH))
	poseRod(self.Rod, grip, rodDir, rodUp, if pull.Magnitude > 0.1 then pull.Unit else -up, bend, self.Crank)

	if self.IsR15 then
		-- Kepala mengikuti pelampung, dibatasi supaya leher tidak terpuntir
		local neck = J.Head
		local neckBase = world.UpperTorso * neck.C0
		local toAim = neckBase:PointToObjectSpace(info.Aim)
		local hy = math.clamp(math.atan2(-toAim.X, -toAim.Z), -0.9, 0.9)
		local hp = math.clamp(math.atan2(toAim.Y, V3(toAim.X, 0, toAim.Z).Magnitude), -0.55, 0.45)
		world.Head = neckBase * ANG(0, spring(s, "HeadYaw", hy, 6, dt), 0) * ANG(spring(s, "HeadPitch", hp * 0.8, 6, dt), 0, 0) * neck.C1:Inverse()

		local function arm(side: string, goal: Vector3, pole: Vector3, handFront: Vector3)
			local ju, jl, jh = J[side .. "UpperArm"], J[side .. "LowerArm"], J[side .. "Hand"]
			local shoulder = (world.UpperTorso * ju.C0).Position
			local a, b = ju.C1.Position, jl.C0.Position
			local c, d = jl.C1.Position, jh.C0.Position
			local palm = jh.Part1.Size.Y * 0.32 -- titik genggam ada di telapak, sedikit di bawah pergelangan
			local reach = goal - shoulder
			local wristGoal = goal - (if reach.Magnitude > 0.1 then reach.Unit else look) * palm
			local elbow, wrist = solveTwoBone(shoulder, wristGoal, (b - a).Magnitude, (d - c).Magnitude, pole)
			local upperDir, lowerDir = (elbow - shoulder).Unit, (wrist - elbow).Unit
			world[side .. "UpperArm"] = limbFrame(shoulder, a, b, upperDir, -pole)
			world[side .. "LowerArm"] = limbFrame(elbow, c, d, lowerDir, handFront)
			local handDir = goal - wrist
			handDir = if handDir.Magnitude > 0.05 then (handDir.Unit + lowerDir).Unit else lowerDir
			world[side .. "Hand"] = limbFrame(wrist, jh.C1.Position, jh.C1.Position - V3(0, 1, 0), handDir, handFront)
		end
		arm("Right", grip, (-up * 0.85 + right * 0.55 - look * 0.35).Unit, rodDir)
		-- Tangan kiri: memutar engkol saat menggulung, memegang gagang bawah saat melempar
		local casting = if info.Phase == "Windup" or info.Phase == "Cast" then 1 else 0
		local onButt = spring(s, "OnButt", casting, 9, dt)
		local leftGoal = self.Rod.KnobPos:Lerp(grip - rodDir * 0.85, onButt)
		arm("Left", leftGoal, (-up * 0.8 - right * 0.65 - look * 0.25).Unit, (-right * 0.2 + rodDir):Lerp(rodDir, onButt).Unit)

		-- Kaki: telapak menapak tetap, kaki kiri di depan
		local function leg(side: string, footShift: Vector3)
			local ju, jl, jf = J[side .. "UpperLeg"], J[side .. "LowerLeg"], J[side .. "Foot"]
			local hipAt = (world.LowerTorso * ju.C0).Position
			local foot = base * CF(footShift) * rest[side .. "Foot"] * ANG(0, rad(if side == "Left" then 8 else -22), 0)
			local ankle = (foot * jf.C1).Position
			local a, b = ju.C1.Position, jl.C0.Position
			local c, d = jl.C1.Position, jf.C0.Position
			local toe = (look + right * (if side == "Left" then -0.12 else 0.4)).Unit
			local knee, tip = solveTwoBone(hipAt, ankle, (b - a).Magnitude, (d - c).Magnitude, toe)
			world[side .. "UpperLeg"] = limbFrame(hipAt, a, b, (knee - hipAt).Unit, toe)
			world[side .. "LowerLeg"] = limbFrame(knee, c, d, (tip - knee).Unit, toe)
			world[side .. "Foot"] = CF(tip) * (foot - foot.Position) * CF(-jf.C1.Position)
		end
		leg("Left", V3(-0.08, 0, -0.55))
		leg("Right", V3(0.16, 0, 0.5))

		for _, name in ipairs(LIMBS) do
			local j = J[name]
			local parent = if j.Part0 == self.Root then base else world[j.Part0.Name]
			j.Joint.Transform = (parent * j.C0):Inverse() * world[name] * j.C1
		end
	else
		-- Avatar R6: cukup kedua lengan yang mengarah ke joran
		for _, info6 in ipairs({ { self.RShoulder, grip }, { self.LShoulder, self.Rod.KnobPos } }) do
			local j = info6[1]
			if j then
				local shoulder = (chest * j.C0).Position
				local goalCF = limbFrame(shoulder, j.C1.Position, j.C1.Position - V3(0, 1, 0), (info6[2] - shoulder).Unit, up)
				j.Joint.Transform = (chest * j.C0):Inverse() * goalCF * j.C1
			end
		end
	end
	self.World = world
end

function FishingRig.Destroy(self: any)
	for _, j in pairs(self.Joints) do
		if j.Joint.Parent then
			j.Joint.Transform = CFrame.identity
		end
	end
	for _, p in ipairs(self.Hidden) do
		p.LocalTransparencyModifier = 0
	end
	self.Rod.Model:Destroy()
	if self.Root.Parent then
		self.Root.Anchored = self.WasAnchored
	end
end

-- Ayunan lengan singkat saat memakai alat tani (cangkul, siram, panen)
function FishingRig.SwingArm(char: Model, kind: string?): boolean
	local joints = FishingRig.ReadJoints(char)
	local shoulder = joints.RightUpperArm or joints["Right Arm"]
	if not shoulder then
		return false
	end
	local waist, elbow = joints.UpperTorso, joints.RightLowerArm
	local water = kind == "Water"
	local length = if water then 0.85 else 0.62
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreSimulation:Connect(function()
		local u = (os.clock() - started) / length
		if u >= 1 or not shoulder.Joint.Parent then
			connection:Disconnect()
			return
		end
		local function ease(a: number, b: number): number
			local x = math.clamp((u - a) / (b - a), 0, 1)
			return x * x * (3 - 2 * x)
		end
		-- Angkat, ayun turun, lalu kembali. Ditambahkan di atas animasi jalan/diam yang sedang berputar.
		local lift, drop, back = ease(0, 0.36), ease(0.36, 0.58), ease(0.66, 1)
		local angle = if water
			then (58 * lift - 8 * drop) * (1 - back)
			else (128 * lift - 98 * drop) * (1 - back)
		shoulder.Joint.Transform = shoulder.Joint.Transform * ANG(rad(angle), 0, rad((if water then 10 else -8) * lift * (1 - back)))
		if elbow then
			elbow.Joint.Transform = elbow.Joint.Transform * ANG(rad((34 * lift - 24 * drop) * (1 - back)), 0, 0)
		end
		if waist then
			waist.Joint.Transform = waist.Joint.Transform * ANG(rad((8 * lift - 24 * drop) * (1 - back)), 0, 0)
		end
	end)
	return true
end

return FishingRig
