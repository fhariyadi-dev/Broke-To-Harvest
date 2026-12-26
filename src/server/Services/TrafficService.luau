--!strict
-- ServerScriptService/Services/TrafficService.luau
-- Aktivitas kehidupan Warga Lokal Desa Harmoni:
--   * 8 warga desa Humanoid R15 ASLI yang berjalan santai mengelilingi jalan paping semen desa & Alun-alun.
--   * Dilengkapi ProximityPrompt ("Ajak Bicara"): saat pemain mengajak bicara, warga otomatis BERHENTI
--     berjalan, menoleh menghadap pemain selama berdialog, lalu kembali melanjutkan langkah setelah dialog selesai!

local Workspace = game:GetService("Workspace")

local NPCRigFactory = require(script.Parent:WaitForChild("NPCRigFactory"))

local TrafficService = {}

type WalkerConfig = {
	Name: string,
	Role: string,
	Start: Vector3,
	End: Vector3,
	Speed: number,
	Shirt: Color3,
	Pants: Color3,
	HatColor: Color3?,
	Lines: { string },
}

-- Dipasang MainServer: menambahkan permintaan warga ke dialog & tanda seru di atas kepala
local decorateDialog: ((Player, any) -> any)? = nil
local registerVillager: ((string, ProximityPrompt) -> ())? = nil

function TrafficService.SetDialogHooks(decorate: (Player, any) -> any, register: (string, ProximityPrompt) -> ())
	decorateDialog = decorate
	registerVillager = register
end

local activeTalkers: { [Player]: () -> () } = {}

local function addWalkerLabel(head: BasePart, nameText: string, roleText: string)
	local bb = Instance.new("BillboardGui")
	bb.Name = "WalkerNameTag"
	bb.Size = UDim2.fromOffset(190, 42)
	bb.StudsOffset = Vector3.new(0, 2.25, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 62
	bb.Parent = head

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.56, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.BuilderSansBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 248, 224)
	title.TextStrokeColor3 = Color3.fromRGB(28, 22, 16)
	title.TextStrokeTransparency = 0.22
	title.Text = nameText
	title.Parent = bb

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, 0, 0.42, 0)
	sub.Position = UDim2.fromScale(0, 0.56)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.BuilderSansBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(196, 236, 208)
	sub.TextStrokeColor3 = Color3.fromRGB(24, 20, 14)
	sub.TextStrokeTransparency = 0.28
	sub.Text = roleText
	sub.Parent = bb
end

local function startVillagerWalk(folder: Instance, cfg: WalkerConfig, openDialogRemote: RemoteEvent?)
	task.spawn(function()
		local rig = NPCRigFactory.Spawn({
			Name = cfg.Name,
			Pos = cfg.Start,
			LookAt = cfg.End,
			Shirt = cfg.Shirt,
			Pants = cfg.Pants,
			HatColor = cfg.HatColor,
			Anchored = false,
			Parent = folder,
		})
		if not rig then
			return
		end
		local hum = rig:FindFirstChildOfClass("Humanoid")
		local root = rig:FindFirstChild("HumanoidRootPart")
		local head = rig:FindFirstChild("Head")
		if not hum or not root or not root:IsA("BasePart") then
			return
		end
		if head and head:IsA("BasePart") then
			addWalkerLabel(head, cfg.Name, cfg.Role)
		end

		hum.WalkSpeed = cfg.Speed

		-- Attachment + AlignOrientation khusus untuk memutar warga menghadap pemain secara mulus saat diajak bicara!
		local rootAtt = Instance.new("Attachment")
		rootAtt.Name = "TalkFacingAttachment"
		rootAtt.Parent = root

		local talkAlign = Instance.new("AlignOrientation")
		talkAlign.Mode = Enum.OrientationAlignmentMode.OneAttachment
		talkAlign.Attachment0 = rootAtt
		talkAlign.MaxTorque = 80000
		talkAlign.Responsiveness = 18
		talkAlign.Enabled = false
		talkAlign.Parent = root

		local talkingPlayer: Player? = nil
		local talkExpiresAt = 0

		local function stopConversation()
			talkingPlayer = nil
			talkAlign.Enabled = false
			hum.AutoRotate = true
			hum.WalkSpeed = cfg.Speed
		end

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "VillagerTalkPrompt"
		prompt.ActionText = "Ajak Bicara"
		prompt.ObjectText = cfg.Name .. " (" .. cfg.Role .. ")"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 11.5
		prompt.RequiresLineOfSight = false
		prompt.Parent = root
		if registerVillager then
			registerVillager(cfg.Name, prompt)
		end

		prompt.Triggered:Connect(function(player: Player)
			-- Jika pemain sebelumnya sedang bicara dengan warga lain, lepaskan warga sebelumnya
			local prevRelease = activeTalkers[player]
			if prevRelease then
				prevRelease()
			end

			talkingPlayer = player
			talkExpiresAt = os.clock() + 45
			activeTalkers[player] = function()
				if talkingPlayer == player then
					stopConversation()
				end
			end

			-- Hentikan langkah warga seketika & hadapkan ke pemain!
			hum.WalkSpeed = 0
			hum.AutoRotate = false
			hum:MoveTo(root.Position)

			local pChar = player.Character
			local pRoot = if pChar then pChar:FindFirstChild("HumanoidRootPart") else nil
			if pRoot and pRoot:IsA("BasePart") then
				local lookPos = Vector3.new(pRoot.Position.X, root.Position.Y, pRoot.Position.Z)
				if (lookPos - root.Position).Magnitude > 0.2 then
					talkAlign.CFrame = CFrame.lookAt(root.Position, lookPos)
					talkAlign.Enabled = true
				end
			end

			if openDialogRemote then
				local payload: any = { Name = cfg.Name, Role = cfg.Role, Lines = cfg.Lines, CanOpenQuiz = false }
				openDialogRemote:FireClient(player, if decorateDialog then decorateDialog(player, payload) else payload)
			end
		end)

		local goingToEnd = true
		while rig.Parent do
			local target = if goingToEnd then cfg.End else cfg.Start
			local stepTicks = 0
			local moveRefreshCounter = 0

			while rig.Parent and stepTicks < 180 do
				-- Mode Berhenti & Berdialog ketika diajak bicara oleh pemain!
				if talkingPlayer ~= nil then
					local plr = talkingPlayer
					local pChar = if plr and plr.Parent then plr.Character else nil
					local pRoot = if pChar then pChar:FindFirstChild("HumanoidRootPart") else nil
					if (not pRoot) or (not pRoot:IsA("BasePart")) or os.clock() > talkExpiresAt then
						stopConversation()
					else
						local dist = (Vector3.new(pRoot.Position.X, 0, pRoot.Position.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
						if dist > 16.5 then
							-- Pemain sudah berjalan menjauh -> lanjutkan aktivitas jalan warga!
							stopConversation()
						else
							hum.WalkSpeed = 0
							hum:MoveTo(root.Position)
							local lookPos = Vector3.new(pRoot.Position.X, root.Position.Y, pRoot.Position.Z)
							if (lookPos - root.Position).Magnitude > 0.2 then
								talkAlign.CFrame = CFrame.lookAt(root.Position, lookPos)
								talkAlign.Enabled = true
							end
						end
					end
					task.wait(0.18)
				else
					local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
					if flat.Magnitude < 3.2 then
						break
					end
					if moveRefreshCounter <= 0 then
						hum.WalkSpeed = cfg.Speed
						hum:MoveTo(target)
						moveRefreshCounter = 8
					end
					moveRefreshCounter -= 1
					stepTicks += 1
					task.wait(0.22)
				end
			end

			-- Istirahat sejenak di ujung rute sambil tetap bisa diajak bicara
			local pauseEnd = os.clock() + 2.6 + math.random()
			while rig.Parent and os.clock() < pauseEnd do
				if talkingPlayer ~= nil then
					pauseEnd = os.clock() + 1.2
				end
				task.wait(0.2)
			end
			goingToEnd = not goingToEnd
		end
	end)
end

function TrafficService.Init(remotes: Folder?)
	local existing = Workspace:FindFirstChild("CityTraffic")
	if existing then
		existing:Destroy()
	end
	local existingVillage = Workspace:FindFirstChild("VillageWalkers")
	if existingVillage then
		existingVillage:Destroy()
	end
	table.clear(activeTalkers)

	local openDialogRemote: RemoteEvent? = nil
	if remotes then
		local od = remotes:FindFirstChild("OpenNPCDialog")
		if od and od:IsA("RemoteEvent") then
			openDialogRemote = od
		end
		local cd = remotes:FindFirstChild("CloseNPCDialog")
		if cd and cd:IsA("RemoteEvent") then
			cd.OnServerEvent:Connect(function(player: Player)
				local release = activeTalkers[player]
				if release then
					activeTalkers[player] = nil
					release()
				end
			end)
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "VillageWalkers"
	folder.Parent = Workspace

	-- 8 Warga Lokal Desa Harmoni berjalan santai di jalanan paping semen desa & semua bisa diajak berdialog!
	local villagerConfigs: { WalkerConfig } = {
		{
			Name = "Kang Asep",
			Role = "Pekebun Ladang",
			Start = Vector3.new(-4, 0.48, 18),
			End = Vector3.new(-4, 0.48, 102),
			Speed = 7.0,
			Shirt = Color3.fromRGB(132, 174, 112),
			Pants = Color3.fromRGB(74, 58, 46),
			HatColor = Color3.fromRGB(218, 192, 126),
			Lines = {
				"Halo! Aku baru saja mengecek saluran irigasi di sepanjang ladang desa. Semenjak jalan desa dipaping rapi, angkut hasil panen jadi jauh lebih ringan!",
				"Tips dariku: kalau cuaca sedang Hujan Rintik, tanaman Padi dan Stroberi tumbuh jauh lebih cepat tanpa perlu kamu siram manual.",
			},
		},
		{
			Name = "Pak Budi",
			Role = "Petani Senior",
			Start = Vector3.new(-86, 0.48, -10),
			End = Vector3.new(-22, 0.48, -10),
			Speed = 7.4,
			Shirt = Color3.fromRGB(168, 118, 86),
			Pants = Color3.fromRGB(64, 54, 48),
			HatColor = Color3.fromRGB(204, 176, 118),
			Lines = {
				"Selamat datang di Desa Harmoni, Nak! Senang rasanya melihat anak muda yang bersemangat merawat tanah lembah ini lagi.",
				"Jangan lupa mampir ke jembatan Sungai Barat ya — kincir air tua kita berputar jernih dan ikan-ikan Koi sering berkumpul di bawahnya!",
			},
		},
		{
			Name = "Bu Ratna",
			Role = "Warga Permukiman",
			Start = Vector3.new(5, 0.48, -32),
			End = Vector3.new(5, 0.48, -124),
			Speed = 6.8,
			Shirt = Color3.fromRGB(186, 112, 118),
			Pants = Color3.fromRGB(68, 62, 74),
			HatColor = nil,
			Lines = {
				"Wah, kamu petani baru yang tinggal di Gubuk Tua tengah hutan itu ya? Kudengar kamu sudah membersihkan gubuk itu sampai kinclong!",
				"Kalau tenagamu mulai habis sehabis mencangkul, mampir saja ke Pasar Desa beli bekal hangat atau beristirahat tidur di gubukmu.",
			},
		},
		{
			Name = "Mbah Wiryo",
			Role = "Perajin Bambu",
			Start = Vector3.new(-68, 0.48, -88),
			End = Vector3.new(66, 0.48, -88),
			Speed = 6.2,
			Shirt = Color3.fromRGB(124, 142, 128),
			Pants = Color3.fromRGB(62, 54, 46),
			HatColor = Color3.fromRGB(194, 166, 108),
			Lines = {
				"Keranjang panen dan pagar bambu di desa ini kebanyakan hasil anyaman tanganku sendiri lho, hehe.",
				"Kalau daun tanamanmu mendadak menguning atau berlubang, segera dekati petaknya dan tekan E untuk memeriksa gejalanya sebelum layu!",
			},
		},
		{
			Name = "Sinta",
			Role = "Pemudi Desa",
			Start = Vector3.new(24, 0.48, -10),
			End = Vector3.new(98, 0.48, -10),
			Speed = 7.6,
			Shirt = Color3.fromRGB(96, 152, 188),
			Pants = Color3.fromRGB(54, 62, 76),
			HatColor = nil,
			Lines = {
				"Air mancur batu tiga tingkat di Alun-alun sekarang jadi tempat favorit warga buat duduk santai sore-sore!",
				"Kabarnya kalau kamu berhasil membuka seluruh lahan ekspansi dan panen besar, desa kita bakal menggelar Festival Panen meriah!",
			},
		},
		{
			Name = "Pak Karto",
			Role = "Petani Padi",
			Start = Vector3.new(-70, 0.48, -138),
			End = Vector3.new(70, 0.48, -138),
			Speed = 6.4,
			Shirt = Color3.fromRGB(150, 132, 92),
			Pants = Color3.fromRGB(66, 58, 48),
			HatColor = Color3.fromRGB(208, 182, 120),
			Lines = {
				"Gang paling utara ini baru, lho. Rumahnya bertambah, tetangga jadi makin ramai.",
				"Padi itu tidak harus terendam terus. Airnya diselingi kering sebentar, akarnya malah lebih kuat.",
			},
		},
		{
			Name = "Mbak Wulan",
			Role = "Pedagang Sayur",
			Start = Vector3.new(-72, 0.48, -28),
			End = Vector3.new(72, 0.48, -28),
			Speed = 7.0,
			Shirt = Color3.fromRGB(196, 120, 150),
			Pants = Color3.fromRGB(72, 64, 86),
			HatColor = nil,
			Lines = {
				"Sayurku dipetik subuh tadi, masih segar! Jual ke pasar jangan menunggu layu, ya.",
				"Dari ujung toko bibit sampai toko obat sekarang jalannya lega sekali.",
			},
		},
		{
			Name = "Kang Dadang",
			Role = "Pengantar Kompos",
			Start = Vector3.new(-78, 0.48, 98),
			End = Vector3.new(-4, 0.48, 98),
			Speed = 6.8,
			Shirt = Color3.fromRGB(108, 128, 88),
			Pants = Color3.fromRGB(62, 56, 48),
			HatColor = Color3.fromRGB(190, 162, 104),
			Lines = {
				"Tiap hari aku angkut kompos dari kandang ke ladang. Tanah yang diberi kompos jadi gembur.",
				"Kalau tanahmu keras, beri kompos dulu sebelum menanam.",
			},
		},
	}

	for _, v in ipairs(villagerConfigs) do
		startVillagerWalk(folder, v, openDialogRemote)
	end
end

return TrafficService
