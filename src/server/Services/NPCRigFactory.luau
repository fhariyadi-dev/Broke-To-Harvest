--!strict
-- ServerScriptService/Services/NPCRigFactory.luau
-- Membuat NPC Humanoid R15 ASLI Roblox (bukan balok) lengkap dengan wajah, animasi napas/jalan,
-- warna baju/celana, serta rambut atau topi. Dipakai oleh NPC desa/kota dan pejalan kaki.
-- Fungsi Spawn() boleh yield (menunggu server Roblox) -> panggil di dalam task.spawn.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VillagerLooks = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillagerLooks"))

local NPCRigFactory = {}

export type SpawnOptions = {
	Name: string,
	Pos: Vector3, -- posisi telapak kaki (permukaan tanah)
	LookAt: Vector3?,
	Skin: Color3?,
	Shirt: Color3,
	Pants: Color3,
	HatColor: Color3?,
	HairColor: Color3?,
	Look: VillagerLooks.Look?, -- postur & perlengkapan khusus warga ini
	Anchored: boolean,
	Parent: Instance,
}

-- Animasi R15 resmi Roblox
local IDLE_ANIM_ID = "rbxassetid://507766666"
local WALK_ANIM_ID = "rbxassetid://507777826"

local function addAccessory(head: BasePart, part: Part, offset: CFrame)
	part.CFrame = head.CFrame * offset
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = head.Parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = head
	weld.Part1 = part
	weld.Parent = part
end

local function newPart(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	return p
end

function NPCRigFactory.Spawn(opts: SpawnOptions): Model?
	local look = opts.Look
	local skin = if look then look.Skin else opts.Skin or Color3.fromRGB(214, 170, 130)
	local shirt = if look then look.Shirt else opts.Shirt
	local pants = if look then look.Pants else opts.Pants

	local ok, created = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = skin
		desc.TorsoColor = shirt
		desc.LeftArmColor = shirt
		desc.RightArmColor = shirt
		desc.LeftLegColor = pants
		desc.RightLegColor = pants
		if look then
			desc.HeightScale = look.Height
			desc.WidthScale = look.Width
			desc.DepthScale = (look.Width + 1) / 2
			desc.HeadScale = look.Head
			desc.BodyTypeScale = look.BodyType
			desc.ProportionScale = 0
		end
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not created then
		warn("[NPCRigFactory] Gagal membuat rig R15 untuk " .. opts.Name .. ": " .. tostring(created))
		return nil
	end

	local model = created :: Model
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if not hum or not root or not head or not root:IsA("BasePart") or not head:IsA("BasePart") then
		model:Destroy()
		return nil
	end

	model.Name = opts.Name
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.WalkSpeed = 8

	-- Tangan kulit & sepatu gelap supaya tampak berpakaian
	for _, handName in ipairs(if look and look.Short then { "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm" } else { "LeftHand", "RightHand" }) do
		local hand = model:FindFirstChild(handName)
		if hand and hand:IsA("BasePart") then
			hand.Color = skin
		end
	end
	for _, footName in ipairs({ "LeftFoot", "RightFoot" }) do
		local foot = model:FindFirstChild(footName)
		if foot and foot:IsA("BasePart") then
			foot.Color = Color3.fromRGB(58, 46, 38)
		end
	end

	-- Raycast permukaan padat SEBENARNYA (paping semen, lantai toko kayu, atau terrain) di bawah posisi NPC
	-- Dimulai dari +6.8 stud di atas Pos agar tidak menabrak atap ruko/gazebo, dan melewati dekorasi non-collide!
	local excludeList: { Instance } = { model }
	local exactGroundY = opts.Pos.Y
	for _ = 1, 8 do
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = excludeList
		rp.IgnoreWater = true
		local hit = Workspace:Raycast(Vector3.new(opts.Pos.X, opts.Pos.Y + 6.8, opts.Pos.Z), Vector3.new(0, -24, 0), rp)
		if hit then
			if hit.Instance == Workspace.Terrain or (hit.Instance:IsA("BasePart") and hit.Instance.CanCollide) then
				exactGroundY = hit.Position.Y
				break
			else
				table.insert(excludeList, hit.Instance)
			end
		else
			break
		end
	end

	local function computeLowestFootY(): number
		local minFootY = math.huge
		for _, limbName in ipairs({ "LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg" }) do
			local limb = model:FindFirstChild(limbName)
			if limb and limb:IsA("BasePart") then
				local bottom = limb.Position.Y - limb.Size.Y * 0.5
				if bottom < minFootY then
					minFootY = bottom
				end
			end
		end
		if minFootY == math.huge then
			minFootY = root.Position.Y - 3.0
		end
		return minFootY
	end

	-- Posisi & arah hadap awal (pasang ke Parent dulu agar Motor6D R15 & ukuran kaki terhitung akurat!)
	local estOffset = math.max(hum.HipHeight, 2.05) + root.Size.Y * 0.5
	local standPos = Vector3.new(opts.Pos.X, exactGroundY + estOffset, opts.Pos.Z)
	local lookTarget = opts.LookAt or (opts.Pos + Vector3.new(0, 0, -1))
	local flatTarget = Vector3.new(lookTarget.X, standPos.Y, lookTarget.Z)
	root.Anchored = true
	model.Parent = opts.Parent
	if (flatTarget - standPos).Magnitude > 0.1 then
		model:PivotTo(CFrame.lookAt(standPos, flatTarget))
	else
		model:PivotTo(CFrame.new(standPos))
	end

	-- Snap Tahap 1: Ukur titik terbawah telapak sepatu LeftFoot/RightFoot secara langsung -> 0% tenggelam!
	local footY1 = computeLowestFootY()
	local clearance = if opts.Anchored then 0.03 else 0.32
	model:PivotTo(model:GetPivot() + Vector3.new(0, (exactGroundY - footY1) + clearance, 0))

	-- Wajah bawaan bila belum ada
	if not head:FindFirstChildOfClass("Decal") then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end

	-- Pakaian & perlengkapan (rambut, kerudung, caping, batik, bakul, ...) dipasang WardrobeController di layar pemain
	if look then
		local wear = {}
		for _, item in ipairs(look.Wear) do
			local tint = item.Color
			table.insert(wear, { Kind = item.Kind, Color = if tint then tint:ToHex() else nil })
		end
		model:SetAttribute("Busana", HttpService:JSONEncode(wear))
		CollectionService:AddTag(model, "WargaBerbusana")
	-- Topi petani atau rambut sederhana
	elseif opts.HatColor then
		local hatColor = opts.HatColor
		addAccessory(head, newPart("HatBrim", Vector3.new(0.18, 2.4, 2.4), hatColor, Enum.PartType.Cylinder), CFrame.new(0, 0.58, 0) * CFrame.Angles(0, 0, math.rad(90)))
		addAccessory(head, newPart("HatTop", Vector3.new(0.9, 1.5, 1.5), hatColor, Enum.PartType.Cylinder), CFrame.new(0, 0.98, 0) * CFrame.Angles(0, 0, math.rad(90)))
	else
		local hairColor = opts.HairColor or Color3.fromRGB(54, 42, 34)
		addAccessory(head, newPart("Hair", Vector3.new(1.6, 0.95, 1.65), hairColor, Enum.PartType.Ball), CFrame.new(0, 0.42, 0.06))
	end

	-- Optimasi performa CPU & GPU pada NPC R15: matikan CastShadow/CanCollide di limb & state tidak dipakai
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CastShadow = false
			if opts.Anchored or desc ~= root then
				desc.CanCollide = false
			end
		end
	end

	local disabledStates = {
		Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Ragdoll,
		Enum.HumanoidStateType.GettingUp,
		Enum.HumanoidStateType.Jumping,
		Enum.HumanoidStateType.Swimming,
		Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.Seated,
		Enum.HumanoidStateType.PlatformStanding,
		Enum.HumanoidStateType.Flying,
		Enum.HumanoidStateType.Freefall,
	}
	for _, st in ipairs(disabledStates) do
		pcall(function()
			hum:SetStateEnabled(st, false)
		end)
	end

	if opts.Anchored then
		-- Snap Tahap 2 setelah 1 frame Humanoid menerapkan skala R15 penuh, baru kunci state machine!
		task.delay(0.08, function()
			if model.Parent and root.Parent then
				local footY2 = computeLowestFootY()
				local corr = (exactGroundY - footY2) + 0.03
				if math.abs(corr) > 0.01 then
					model:PivotTo(model:GetPivot() + Vector3.new(0, corr, 0))
				end
				pcall(function()
					(hum :: any).EvaluateStateMachine = false
				end)
			end
		end)
	else
		root.Anchored = false
		pcall(function()
			(root :: BasePart):SetNetworkOwner(nil)
		end)
	end

	-- Animasi napas (idle) + animasi jalan untuk NPC yang bergerak
	pcall(function()
		local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		if animator.Parent == nil then animator.Parent = hum end

		local idleAnim = Instance.new("Animation")
		idleAnim.AnimationId = IDLE_ANIM_ID
		local idleTrack = animator:LoadAnimation(idleAnim)
		idleTrack.Looped = true
		idleTrack.Priority = Enum.AnimationPriority.Idle
		idleTrack:Play()

		if not opts.Anchored then
			local walkAnim = Instance.new("Animation")
			walkAnim.AnimationId = WALK_ANIM_ID
			local walkTrack = animator:LoadAnimation(walkAnim)
			walkTrack.Looped = true
			walkTrack.Priority = Enum.AnimationPriority.Movement
			hum.Running:Connect(function(speed: number)
				if speed > 0.5 then
					if not walkTrack.IsPlaying then walkTrack:Play() end
					walkTrack:AdjustSpeed(math.clamp(speed / 8, 0.6, 1.6))
				else
					walkTrack:Stop(0.2)
				end
			end)
		end
	end)

	return model
end

return NPCRigFactory
