--!strict
-- ServerScriptService/Services/NPCRigFactory.luau
-- Membuat NPC Humanoid R15 ASLI Roblox (bukan balok) lengkap dengan wajah, animasi napas/jalan,
-- warna baju/celana, serta rambut atau topi. Dipakai oleh NPC desa/kota dan pejalan kaki.
-- Fungsi Spawn() boleh yield (menunggu server Roblox) -> panggil di dalam task.spawn.

local Players = game:GetService("Players")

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
	local skin = opts.Skin or Color3.fromRGB(240, 205, 170)

	local ok, created = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = skin
		desc.TorsoColor = opts.Shirt
		desc.LeftArmColor = opts.Shirt
		desc.RightArmColor = opts.Shirt
		desc.LeftLegColor = opts.Pants
		desc.RightLegColor = opts.Pants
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
	for _, handName in ipairs({ "LeftHand", "RightHand" }) do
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

	-- Posisi & arah hadap
	local rootOffset = hum.HipHeight + root.Size.Y / 2
	local extra = if opts.Anchored then 0 else 0.4
	local standPos = opts.Pos + Vector3.new(0, rootOffset + extra, 0)
	local lookTarget = opts.LookAt or (opts.Pos + Vector3.new(0, 0, -1))
	local flatTarget = Vector3.new(lookTarget.X, standPos.Y, lookTarget.Z)
	model.Parent = opts.Parent
	if (flatTarget - standPos).Magnitude > 0.1 then
		model:PivotTo(CFrame.lookAt(standPos, flatTarget))
	else
		model:PivotTo(CFrame.new(standPos))
	end

	-- Wajah bawaan bila belum ada
	if not head:FindFirstChildOfClass("Decal") then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = "rbxasset://textures/face.png"
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end

	-- Topi petani atau rambut
	if opts.HatColor then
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

	root.Anchored = opts.Anchored
	if opts.Anchored then
		pcall(function()
			(hum :: any).EvaluateStateMachine = false
		end)
	else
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
