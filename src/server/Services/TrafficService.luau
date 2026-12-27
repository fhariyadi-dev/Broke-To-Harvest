--!strict
-- ServerScriptService/Services/TrafficService.luau
-- Aktivitas kehidupan Warga Lokal Desa Harmoni:
--   * Warga Humanoid R15 yang berjalan menyusuri gang desa. Daftar orang, rute, & percakapannya di VillagerLooks.
--   * Dilengkapi ProximityPrompt ("Ajak Bicara"): saat pemain mengajak bicara, warga otomatis BERHENTI
--     berjalan, menoleh menghadap pemain selama berdialog, lalu kembali melanjutkan langkah setelah dialog selesai!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local VillageLayout = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillageLayout"))
local VillagerLooks = require(ReplicatedStorage:WaitForChild("Configs"):WaitForChild("VillagerLooks"))

local NPCRigFactory = require(script.Parent:WaitForChild("NPCRigFactory"))

local TrafficService = {}

type WalkerConfig = VillagerLooks.Walker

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

-- Titik-titik yang dilalui: tengah gang digeser ke satu sisi, diambil tiap kira-kira 14 stud
local function routeOf(cfg: WalkerConfig): { Vector3 }
	local whole: { Vector3 } = {}
	for _, lane in ipairs(cfg.Lanes) do
		for _, p in ipairs(VillageLayout.LanePath(lane)) do
			table.insert(whole, p)
		end
	end
	local route = {}
	local since = 99
	for i = 2, #whole - 1 do
		since += (whole[i] - whole[i - 1]).Magnitude
		if since >= 14 then
			local along = whole[i + 1] - whole[i - 1]
			if along.Magnitude > 0.1 then
				local unit = along.Unit
				table.insert(route, whole[i] + Vector3.new(-unit.Z, 0, unit.X) * cfg.Side)
				since = 0
			end
		end
	end
	return route
end

local function startVillagerWalk(folder: Instance, cfg: WalkerConfig, openDialogRemote: RemoteEvent?)
	local route = routeOf(cfg)
	if #route < 2 then
		return
	end
	task.spawn(function()
		local look = VillagerLooks.Get(cfg.Name)
		local rig = NPCRigFactory.Spawn({
			Name = cfg.Name,
			Pos = route[1] + Vector3.new(0, 0.3, 0),
			LookAt = route[2],
			Shirt = Color3.fromRGB(140, 120, 96),
			Pants = Color3.fromRGB(66, 60, 54),
			Look = look,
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

		local goal, direction = 2, 1
		while rig.Parent do
			local target = route[goal]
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
					if flat.Magnitude < 2.6 then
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

			goal += direction
			if goal >= 1 and goal <= #route then
				continue
			end
			direction = -direction
			goal += direction * 2

			-- Istirahat sejenak di ujung rute sambil tetap bisa diajak bicara
			local pauseEnd = os.clock() + 2.6 + math.random()
			while rig.Parent and os.clock() < pauseEnd do
				if talkingPlayer ~= nil then
					pauseEnd = os.clock() + 1.2
				end
				task.wait(0.2)
			end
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

	for _, v in ipairs(VillagerLooks.Walkers) do
		startVillagerWalk(folder, v, openDialogRemote)
	end
end

return TrafficService
