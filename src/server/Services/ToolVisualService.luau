--!strict
-- ServerScriptService/Services/ToolVisualService.luau
-- 1. Alat tani BENAR-BENAR dipegang karakter (Cangkul, Penyiram, Kantong Bibit, Botol Obat, Keranjang)
--    mengikuti pilihan hotbar 1-5. Otomatis dilepas saat naik Vespa & dipasang lagi saat turun/respawn.
-- 2. Efek partikel + teks melayang (floating text) saat mencangkul, menyiram, menanam, memupuk, mengobati, memanen.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CustomAssetService = require(script.Parent.CustomAssetService)

local ToolVisualService = {}

local currentTool: { [number]: string? } = {}
local playerToolLevels: { [number]: { Cangkul: number, Penyiram: number } } = {}
local glovedPlayers: { [number]: boolean } = {}
local farmActionRemoteRef: RemoteEvent? = nil

function ToolVisualService.SetRemotes(remotes: Folder)
	local rem = remotes:FindFirstChild("FarmActionFX")
	if rem and rem:IsA("RemoteEvent") then
		farmActionRemoteRef = rem
	end
end

local function newPart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function attach(handle: Part, part: Part, offset: CFrame)
	part.CFrame = handle.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
end

local function buildTool(key: string, toolLv: number?): Tool
	local lv = toolLv or 1
	local tool = Instance.new("Tool")
	tool.Name = "Alat_" .. key
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = key

	local wood = Color3.fromRGB(150, 104, 66)

	if key == "Cangkul" then
		tool.GripPos = Vector3.new(0, 0, 1.0)
		local handleCol = if lv >= 3 then Color3.fromRGB(118, 72, 42) elseif lv >= 2 then Color3.fromRGB(132, 88, 54) else wood
		local bladeCol = if lv >= 3
			then Color3.fromRGB(246, 202, 72) -- Emas Agronomi Lv.3!
			elseif lv >= 2 then Color3.fromRGB(212, 224, 236) -- Baja Mengkilap Lv.2!
			else Color3.fromRGB(146, 152, 160)
		local handle = newPart(tool, "Handle", Vector3.new(0.34, 0.34, 3.6), handleCol, Enum.Material.Wood)
		local blade = newPart(tool, "Blade", Vector3.new(1.36, 0.32, 0.84), bladeCol, Enum.Material.Metal)
		if lv >= 2 then
			blade.Reflectance = if lv >= 3 then 0.35 else 0.20
		end
		attach(handle, blade, CFrame.new(0, -0.3, -1.85) * CFrame.Angles(math.rad(-25), 0, 0))
		if lv >= 3 then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = Color3.fromRGB(255, 226, 104)
			sp.Parent = blade
		end
	elseif key == "Siram" then
		local bodyCol = if lv >= 3
			then Color3.fromRGB(246, 202, 74) -- Penyiram Emas Embun Lv.3!
			elseif lv >= 2 then Color3.fromRGB(204, 122, 74) -- Penyiram Tembaga Lv.2!
			else Color3.fromRGB(88, 148, 202)
		local roseCol = if lv >= 3 then Color3.fromRGB(255, 236, 148) elseif lv >= 2 then Color3.fromRGB(232, 168, 112) else Color3.fromRGB(160, 170, 180)
		local handle = newPart(tool, "Handle", Vector3.new(1.1, 1.0, 1.4), bodyCol, Enum.Material.Metal)
		if lv >= 2 then
			handle.Reflectance = if lv >= 3 then 0.35 else 0.18
		end
		local spout = newPart(tool, "Spout", Vector3.new(0.28, 0.28, 1.5), bodyCol, Enum.Material.Metal)
		attach(handle, spout, CFrame.new(0, 0.3, -1.3) * CFrame.Angles(math.rad(-25), 0, 0))
		local rose = newPart(tool, "Rose", Vector3.new(0.7, 0.7, 0.2), roseCol, Enum.Material.Metal)
		attach(handle, rose, CFrame.new(0, 0.62, -1.95))
		local arc = newPart(tool, "Arc", Vector3.new(0.18, 1.1, 0.18), roseCol, Enum.Material.Metal)
		attach(handle, arc, CFrame.new(0, 0.95, 0.45))
		if lv >= 3 then
			local sp = Instance.new("Sparkles")
			sp.SparkleColor = Color3.fromRGB(162, 236, 255)
			sp.Parent = handle
		end
	elseif key == "Bibit" then
		local handle = newPart(tool, "Handle", Vector3.new(0.9, 1.3, 0.6), Color3.fromRGB(236, 222, 190), Enum.Material.Fabric)
		local band = newPart(tool, "Band", Vector3.new(0.95, 0.25, 0.65), Color3.fromRGB(132, 90, 56), Enum.Material.Fabric)
		attach(handle, band, CFrame.new(0, 0.45, 0))
		local stem = newPart(tool, "Stem", Vector3.new(0.12, 0.55, 0.12), Color3.fromRGB(94, 160, 84))
		attach(handle, stem, CFrame.new(0, 0.95, 0))
		local leaf = newPart(tool, "Leaf", Vector3.new(0.45, 0.25, 0.45), Color3.fromRGB(112, 188, 98), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		attach(handle, leaf, CFrame.new(0.15, 1.25, 0))
	elseif key == "Obat" then
		local handle = newPart(tool, "Handle", Vector3.new(0.65, 1.1, 0.65), Color3.fromRGB(170, 120, 206), Enum.Material.Glass)
		local head = newPart(tool, "SprayHead", Vector3.new(0.7, 0.35, 0.9), Color3.fromRGB(110, 114, 120), Enum.Material.Metal)
		attach(handle, head, CFrame.new(0, 0.72, -0.1))
		local nozzle = newPart(tool, "Nozzle", Vector3.new(0.15, 0.15, 0.6), Color3.fromRGB(90, 94, 100), Enum.Material.Metal)
		attach(handle, nozzle, CFrame.new(0, 0.78, -0.7))
	else
		-- Keranjang panen
		local handle = newPart(tool, "Handle", Vector3.new(1.5, 0.9, 1.5), wood, Enum.Material.WoodPlanks)
		local arc = newPart(tool, "BasketArc", Vector3.new(1.4, 0.15, 0.15), Color3.fromRGB(122, 84, 52), Enum.Material.Wood)
		attach(handle, arc, CFrame.new(0, 0.85, 0))
	end

	return tool
end

local function equip(player: Player, key: string?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not char or not hum then
		return
	end

	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") and string.sub(child.Name, 1, 5) == "Alat_" then
			child:Destroy()
		end
	end

	if not key or hum.SeatPart ~= nil or hum.Health <= 0 then
		return
	end
	local levels = playerToolLevels[player.UserId]
	local lv = 1
	if levels then
		if key == "Cangkul" then
			lv = levels.Cangkul or 1
		elseif key == "Siram" then
			lv = levels.Penyiram or 1
		end
	end
	hum:EquipTool(buildTool(key, lv))
end

function ToolVisualService.SetToolLevels(player: Player, levels: { Cangkul: number?, Penyiram: number? })
	playerToolLevels[player.UserId] = {
		Cangkul = levels.Cangkul or 1,
		Penyiram = levels.Penyiram or 1,
	}
	if currentTool[player.UserId] then
		equip(player, currentTool[player.UserId])
	end
end

function ToolVisualService.SetTool(player: Player, key: string?)
	if not key or key == "" or key == "None" then
		currentTool[player.UserId] = nil
		equip(player, nil)
	else
		currentTool[player.UserId] = key
		equip(player, key)
	end
end

-- Pasang sarung tangan kulit 3D menggunakan MeshPart 3D tangan asli Roblox + manset silinder vertikal & gesper kuningan!
local function weldAccessoryPart(parent: Instance, weldTo: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = weldTo.CFrame * offset
	p.Parent = parent
	local w = Instance.new("WeldConstraint")
	w.Part0 = weldTo
	w.Part1 = p
	w.Parent = p
	return p
end

function ToolVisualService.ApplyGloves(player: Player)
	glovedPlayers[player.UserId] = true
	local char = player.Character
	if not char then
		return
	end

	local leatherHand = Color3.fromRGB(106, 68, 40)
	local leatherCuff = Color3.fromRGB(124, 82, 48)
	local leatherDark = Color3.fromRGB(76, 46, 26)
	local brassCol = Color3.fromRGB(228, 188, 88)

	local sides = {
		{ Hand = "LeftHand", Forearm = "LeftLowerArm", R6Arm = "Left Arm", Side = -1 },
		{ Hand = "RightHand", Forearm = "RightLowerArm", R6Arm = "Right Arm", Side = 1 },
	}

	for _, info in ipairs(sides) do
		local hand = char:FindFirstChild(info.Hand)
		local forearm = char:FindFirstChild(info.Forearm)
		local r6Arm = char:FindFirstChild(info.R6Arm)
		local targetPart: BasePart? = nil
		local isR15 = false

		if hand and hand:IsA("BasePart") then
			targetPart = hand
			isR15 = true
		elseif r6Arm and r6Arm:IsA("BasePart") then
			targetPart = r6Arm
		end

		if not targetPart then
			continue
		end
		local old = targetPart:FindFirstChild("ProtectiveGlove3D")
		if old then
			old:Destroy()
		end

		local gloveGroup = Instance.new("Folder")
		gloveGroup.Name = "ProtectiveGlove3D"
		gloveGroup.Parent = targetPart

		-- 1. Prioritas 1: Pakai aset 3D SarungTangan dari ServerStorage/CustomAssets bila ditaruh dari Toolbox!
		local customGlove = CustomAssetService.CloneSlot("SarungTangan", 1.05, true)
		if customGlove then
			if isR15 then
				targetPart.Transparency = 1
			end
			for _, d in ipairs(customGlove:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.Massless = true
				end
			end
			local attachCF = if isR15 then targetPart.CFrame else (targetPart.CFrame * CFrame.new(0, -0.65, 0))
			customGlove:PivotTo(attachCF)
			customGlove.Parent = gloveGroup
			for _, d in ipairs(customGlove:GetDescendants()) do
				if d:IsA("BasePart") then
					local w = Instance.new("WeldConstraint")
					w.Part0 = targetPart
					w.Part1 = d
					w.Parent = d
				end
			end
			continue
		end

		-- 2. Prioritas 2: Gunakan MeshPart 3D Tangan Asli Avatar Roblox (5 jari 3D utuh!) + Manset Kulit Gauntlet 3D!
		if isR15 then
			-- Clone langsung MeshPart 3D tangan asli Roblox (bebas dari override warna putih BodyColors & 100% berjari 3D!)
			local gloveMesh = targetPart:Clone()
			for _, ch in ipairs(gloveMesh:GetChildren()) do
				-- Pertahankan SpecialMesh bila ada, hapus joint/attachment/folder agar tidak merusak rig Humanoid
				if not ch:IsA("SpecialMesh") then
					ch:Destroy()
				end
			end
			gloveMesh.Name = "Glove3DMeshAsset"
			if gloveMesh:IsA("MeshPart") then
				gloveMesh.TextureID = ""
			end
			gloveMesh.Color = leatherHand
			gloveMesh.Material = Enum.Material.Leather
			gloveMesh.Size = targetPart.Size * 1.065
			gloveMesh.Transparency = 0
			gloveMesh.Anchored = false
			gloveMesh.CanCollide = false
			gloveMesh.Massless = true
			gloveMesh.CastShadow = false
			gloveMesh.CFrame = targetPart.CFrame
			gloveMesh.Parent = gloveGroup

			local handWeld = Instance.new("WeldConstraint")
			handWeld.Part0 = targetPart
			handWeld.Part1 = gloveMesh
			handWeld.Parent = gloveMesh

			-- Sembunyikan tangan kulit putih di dalamnya agar jari putih tidak menembus sarung tangan!
			targetPart.Transparency = 1

			-- Manset Gauntlet Kulit 3D vertikal membalut pergelangan lengan bawah (PartType.Cylinder diputar 90° ke sumbu Y!)
			local cuffArm: BasePart = if forearm and forearm:IsA("BasePart") then forearm else targetPart
			local armDiam = math.max(cuffArm.Size.X, cuffArm.Size.Z)
			local baseYOff = if cuffArm == forearm then -(cuffArm.Size.Y * 0.26) else (targetPart.Size.Y * 0.35)

			-- Selongsong kulit pergelangan bawah (menutup kulit putih pergelangan tangan!)
			weldAccessoryPart(
				gloveGroup,
				cuffArm,
				"GauntletSleeve3D",
				Vector3.new(0.54, armDiam * 1.12, armDiam * 1.12),
				CFrame.new(0, baseYOff, 0) * CFrame.Angles(0, 0, math.rad(90)),
				leatherCuff,
				Enum.Material.Leather,
				Enum.PartType.Cylinder
			)
			-- Bibir atas manset kulit melebar (flared cuff rim)
			weldAccessoryPart(
				gloveGroup,
				cuffArm,
				"GauntletFlaredRim3D",
				Vector3.new(0.16, armDiam * 1.20, armDiam * 1.20),
				CFrame.new(0, baseYOff + 0.28, 0) * CFrame.Angles(0, 0, math.rad(90)),
				leatherDark,
				Enum.Material.Leather,
				Enum.PartType.Cylinder
			)
			-- Sabuk pengikat pergelangan + gesper logam kuningan 3D
			weldAccessoryPart(
				gloveGroup,
				cuffArm,
				"GauntletStrap3D",
				Vector3.new(0.10, armDiam * 1.16, armDiam * 1.16),
				CFrame.new(0, baseYOff + 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
				leatherDark,
				Enum.Material.Leather,
				Enum.PartType.Cylinder
			)
			weldAccessoryPart(
				gloveGroup,
				cuffArm,
				"GauntletBrassBuckle3D",
				Vector3.new(0.08, 0.20, 0.22),
				CFrame.new(info.Side * (armDiam * 0.57), baseYOff + 0.05, 0),
				brassCol,
				Enum.Material.Metal,
				nil
			)
		else
			-- Avatar R6: selongsong tangan melengkung vertikal (MeshType.Head sumbu Y!) + manset silinder & gesper kuningan
			local as = targetPart.Size
			local armDiam = math.max(as.X, as.Z)
			local palm = weldAccessoryPart(
				gloveGroup,
				targetPart,
				"R6GloveHand3D",
				Vector3.new(as.X * 1.08, 0.82, as.Z * 1.08),
				CFrame.new(0, -as.Y * 0.30, 0),
				leatherHand,
				Enum.Material.Leather,
				nil
			)
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Head
			sm.Parent = palm

			weldAccessoryPart(
				gloveGroup,
				targetPart,
				"R6GauntletRim3D",
				Vector3.new(0.18, armDiam * 1.18, armDiam * 1.18),
				CFrame.new(0, -as.Y * 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
				leatherDark,
				Enum.Material.Leather,
				Enum.PartType.Cylinder
			)
			weldAccessoryPart(
				gloveGroup,
				targetPart,
				"R6BrassBuckle3D",
				Vector3.new(0.08, 0.20, 0.22),
				CFrame.new(info.Side * (armDiam * 0.58), -as.Y * 0.12, 0),
				brassCol,
				Enum.Material.Metal,
				nil
			)
		end
	end
end

function ToolVisualService.Swing(player: Player, actionKind: string?)
	local char = player.Character
	local tool = if char then char:FindFirstChildWhichIsA("Tool") else nil
	if tool then
		local anim = Instance.new("StringValue")
		anim.Name = "toolanim"
		anim.Value = "Slash"
		anim.Parent = tool
	end
	if farmActionRemoteRef then
		farmActionRemoteRef:FireClient(player, {
			Kind = actionKind or "Till",
		})
	end
end

local FX_STYLES: { [string]: { Color: Color3, Accent: Color3, Count: number, Gravity: boolean, TextColor: Color3, Glow: number } } = {
	Till = { Color = Color3.fromRGB(134, 96, 62), Accent = Color3.fromRGB(186, 148, 102), Count = 22, Gravity = true, TextColor = Color3.fromRGB(246, 224, 184), Glow = 0.05 },
	Water = { Color = Color3.fromRGB(98, 198, 248), Accent = Color3.fromRGB(218, 246, 255), Count = 30, Gravity = true, TextColor = Color3.fromRGB(168, 232, 255), Glow = 0.25 },
	Plant = { Color = Color3.fromRGB(102, 214, 108), Accent = Color3.fromRGB(188, 248, 152), Count = 18, Gravity = false, TextColor = Color3.fromRGB(186, 255, 174), Glow = 0.35 },
	Fertilize = { Color = Color3.fromRGB(146, 218, 96), Accent = Color3.fromRGB(252, 218, 102), Count = 24, Gravity = false, TextColor = Color3.fromRGB(246, 232, 146), Glow = 0.55 },
	Cure = { Color = Color3.fromRGB(122, 244, 178), Accent = Color3.fromRGB(234, 255, 244), Count = 32, Gravity = false, TextColor = Color3.fromRGB(178, 255, 206), Glow = 0.70 },
	Harvest = { Color = Color3.fromRGB(255, 216, 78), Accent = Color3.fromRGB(255, 248, 186), Count = 38, Gravity = false, TextColor = Color3.fromRGB(255, 238, 128), Glow = 0.85 },
	Heart = { Color = Color3.fromRGB(255, 102, 148), Accent = Color3.fromRGB(255, 188, 212), Count = 18, Gravity = false, TextColor = Color3.fromRGB(255, 192, 216), Glow = 0.65 },
	Fail = { Color = Color3.fromRGB(232, 96, 84), Accent = Color3.fromRGB(255, 172, 148), Count = 18, Gravity = true, TextColor = Color3.fromRGB(255, 176, 168), Glow = 0.15 },
}

function ToolVisualService.FX(position: Vector3, kind: string, text: string?)
	local style = FX_STYLES[kind] or FX_STYLES.Plant

	local anchor = Instance.new("Part")
	anchor.Name = "FarmFX"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = position + Vector3.new(0, 1.5, 0)
	anchor.Parent = Workspace

	-- Lapisan 1: Partikel utama aksi (gumpalan tanah / cipratan air / kilau daun / bintang panen)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, style.Accent),
		ColorSequenceKeypoint.new(1, style.Color),
	})
	emitter.LightEmission = style.Glow
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if kind == "Water" then 0.34 else 0.58),
		NumberSequenceKeypoint.new(0.6, if kind == "Water" then 0.24 else 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.55, 1.05)
	emitter.Speed = if kind == "Water" then NumberRange.new(7, 13) elseif kind == "Harvest" then NumberRange.new(6, 12) else NumberRange.new(4.5, 9.5)
	emitter.SpreadAngle = if kind == "Water" then Vector2.new(42, 42) else Vector2.new(75, 75)
	emitter.Acceleration = if style.Gravity then Vector3.new(0, -28, 0) else Vector3.new(0, 5.5, 0)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(style.Count)

	-- Lapisan 2: Gelombang cincin lembut di permukaan tanah (terasa super "juicy" saat siram/pupuk/panen/obati!)
	if kind == "Water" or kind == "Harvest" or kind == "Cure" or kind == "Fertilize" then
		local ring = Instance.new("Part")
		ring.Name = "ActionPulseRing"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = style.Accent
		ring.Transparency = 0.45
		ring.Size = Vector3.new(0.12, 1.4, 1.4)
		ring.CFrame = CFrame.new(position + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = Workspace
		TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.06, 7.6, 7.6),
			Transparency = 1,
		}):Play()
		Debris:AddItem(ring, 0.65)
	end

	-- Lapisan 3: Teks Melayang 3D (Floating Pop Text) yang tajam & memantul naik!
	if text and text ~= "" then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(250, 44)
		bb.StudsOffset = Vector3.new(0, 1.4, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 95
		bb.Parent = anchor

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.BuilderSansBold
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = style.TextColor
		label.TextStrokeColor3 = Color3.fromRGB(22, 18, 14)
		label.TextStrokeTransparency = 0.18
		label.Parent = bb

		TweenService:Create(bb, TweenInfo.new(1.65, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			StudsOffset = Vector3.new(0, 6.2, 0),
		}):Play()
		task.delay(0.75, function()
			if label.Parent then
				TweenService:Create(label, TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
			end
		end)
	end

	Debris:AddItem(anchor, 1.9)
end

function ToolVisualService.Init()
	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(char)
			local humInst = char:WaitForChild("Humanoid", 8)
			task.wait(0.5)
			-- Biarkan tangan kosong saat pertama kali spawn/respawn (tidak menghalangi pandangan!)
			if currentTool[player.UserId] then
				equip(player, currentTool[player.UserId])
			end
			if glovedPlayers[player.UserId] then
				ToolVisualService.ApplyGloves(player)
			end
			if humInst and humInst:IsA("Humanoid") then
				humInst.Seated:Connect(function(active: boolean)
					if active then
						equip(player, nil)
					else
						task.wait(0.25)
						if currentTool[player.UserId] then
							equip(player, currentTool[player.UserId])
						end
					end
				end)
			end
		end)
	end

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(player)
		currentTool[player.UserId] = nil
		playerToolLevels[player.UserId] = nil
		glovedPlayers[player.UserId] = nil
	end)
end

return ToolVisualService
