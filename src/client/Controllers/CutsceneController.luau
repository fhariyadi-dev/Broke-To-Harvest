--!strict
-- StarterPlayerScripts/Controllers/CutsceneController.luau
-- Menangani Prolog Semi-Fantasy Isekai (bimbingan dosen -> penelitian lahan sore hujan berkabut ->
-- berkedip masuk tubuh petani tua sakit di gubuk berlatar bangsawan & kutukan -> kedatangan TANIRO Sang Petani Agung)
-- serta Ending Festival Panen & Pemulihan Kutukan Desa Harmoni.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CutsceneController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local markIntroRemote: RemoteEvent? = nil
local isPlaying = false
local onFinishedCallback: (() -> ())? = nil

local function makeCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function createOverlayGui(name: string): ScreenGui
	local existing = playerGui:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = playerGui
	return gui
end

-- Perkecil panel berukuran tetap agar seluruh isi & tombolnya muat di layar HP (di laptop tetap ukuran asli)
local SCREEN_MARGIN = 12
local function fitToScreen(panel: GuiObject, gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local width, height = panel.Size.X.Offset, panel.Size.Y.Offset
	local centerY = panel.Position.Y.Scale

	local function refresh()
		local screen = gui.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end
		local roomX = screen.X - SCREEN_MARGIN * 2
		local roomY = (math.min(centerY, 1 - centerY) * screen.Y - SCREEN_MARGIN) * 2
		scale.Scale = math.clamp(math.min(roomX / width, roomY / height), 0.3, 1)
	end
	refresh()
	local conn = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	panel.Destroying:Connect(function()
		conn:Disconnect()
	end)
end

-- Kecilkan huruf secukupnya bila teks lebih panjang dari ruangnya, supaya tidak menimpa tombol
local function shrinkTextToFit(label: TextLabel)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = label.TextSize
	limit.Parent = label
	label.TextScaled = true
end

function CutsceneController.SetOnFinished(callback: () -> ())
	onFinishedCallback = callback
end

function CutsceneController.Init(remotes: Folder)
	markIntroRemote = remotes:WaitForChild("MarkIntroWatched") :: RemoteEvent
end

function CutsceneController.PlayIntro()
	if isPlaying then
		return
	end
	isPlaying = true

	local gui = createOverlayGui("IntroCutsceneGui")

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(92, 106, 94)
	bg.BackgroundTransparency = 0
	bg.BorderSizePixel = 0
	bg.Parent = gui

	-- Lapisan efek berkedip / transisi dunia lain (blink flash)
	local blinkOverlay = Instance.new("Frame")
	blinkOverlay.Size = UDim2.fromScale(1, 1)
	blinkOverlay.BackgroundColor3 = Color3.fromRGB(232, 239, 226)
	blinkOverlay.BackgroundTransparency = 1
	blinkOverlay.BorderSizePixel = 0
	blinkOverlay.ZIndex = 20
	blinkOverlay.Parent = gui

	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(660, 355)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	card.BorderSizePixel = 0
	card.ZIndex = 5
	card.Parent = bg
	makeCorner(card, 18)
	fitToScreen(card, gui)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(207, 210, 196)
	stroke.Thickness = 1
	stroke.Parent = card

	local badge = Instance.new("TextLabel")
	badge.Size = UDim2.new(1, -48, 0, 34)
	badge.Position = UDim2.fromOffset(24, 22)
	badge.BackgroundTransparency = 1
	badge.Font = Enum.Font.BuilderSansBold
	badge.TextSize = 19
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.TextColor3 = Color3.fromRGB(40, 47, 40)
	badge.Text = ""
	badge.ZIndex = 6
	badge.Parent = card

	local body = Instance.new("TextLabel")
	body.Size = UDim2.new(1, -48, 0, 205)
	body.Position = UDim2.fromOffset(24, 62)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.BuilderSans
	body.TextSize = 22
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextColor3 = Color3.fromRGB(40, 47, 40)
	body.Text = ""
	body.ZIndex = 6
	body.Parent = card

	local stepDots = Instance.new("TextLabel")
	stepDots.Size = UDim2.fromOffset(120, 24)
	stepDots.Position = UDim2.new(0.5, -60, 1, -54)
	stepDots.BackgroundTransparency = 1
	stepDots.Font = Enum.Font.BuilderSansBold
	stepDots.TextSize = 15
	stepDots.TextColor3 = Color3.fromRGB(101, 109, 97)
	stepDots.Text = "1 / 4"
	stepDots.ZIndex = 6
	stepDots.Parent = card

	local nextBtn = Instance.new("TextButton")
	nextBtn.Modal = true -- kursor tetap bebas walau kamera first person
	nextBtn.Size = UDim2.fromOffset(210, 44)
	nextBtn.Position = UDim2.new(1, -234, 1, -64)
	nextBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	nextBtn.Font = Enum.Font.BuilderSansBold
	nextBtn.TextSize = 17
	nextBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	nextBtn.Text = "Lanjut"
	nextBtn.ZIndex = 6
	nextBtn.Parent = card
	makeCorner(nextBtn, 10)

	local skipBtn = Instance.new("TextButton")
	skipBtn.Size = UDim2.fromOffset(124, 36)
	skipBtn.Position = UDim2.fromOffset(24, 296)
	skipBtn.BackgroundColor3 = Color3.fromRGB(226, 228, 216)
	skipBtn.Font = Enum.Font.BuilderSans
	skipBtn.TextSize = 16
	skipBtn.TextColor3 = Color3.fromRGB(40, 47, 40)
	skipBtn.Text = "Lewati Intro"
	skipBtn.ZIndex = 6
	skipBtn.Parent = card
	makeCorner(skipBtn, 8)

	local slides = {
		{
			Badge = "Sore di Kebun Riset",
			Body = "Selepas bimbingan bersama Dr. Hendra, kamu menuntaskan pengamatan petak tanaman hingga senja turun.\n\nSaat bersiap pulang, hujan mulai turun dan kabut dingin menyelimuti jalan keluar kebun...",
			Button = "Lanjut",
			BgColor = Color3.fromRGB(22, 30, 44),
			StrokeColor = Color3.fromRGB(122, 152, 182),
			FlashOnEnter = false,
		},
		{
			Badge = "Sekejap di Balik Kabut",
			Body = "Kepala terasa pusing di tengah rintik hujan. Begitu kelopak mata berkedip, jalanan kampus pun memudar...\n\nKamu memasuki dunia asing di balik pepohonan rimba, dalam raga seorang pemuda bangsawan yang terbuang karena kutukan yang merenggut ibunya.",
			Button = "Lanjut",
			BgColor = Color3.fromRGB(30, 26, 48),
			StrokeColor = Color3.fromRGB(168, 134, 198),
			FlashOnEnter = true,
		},
		{
			Badge = "Gubuk di Pedalaman Hutan",
			Body = "Di ujung jalan hutan yang sunyi, menanti sosok TANIRO bersama sebuah gubuk kayu tua yang berdebu.\n\nBersihkan gubuk itu, temukan sarung tangan kulit di peti kayu untuk menutup kutukanmu, lalu tempuh perjalanan panjang menuju Desa Harmoni.",
			Button = "Mulai di Kebun Riset",
			BgColor = Color3.fromRGB(32, 46, 34),
			StrokeColor = Color3.fromRGB(214, 174, 82),
			FlashOnEnter = false,
		},
	}

	local step = 1
	local done = false

	local function finishIntro()
		if done then
			return
		end
		done = true

		-- Transisi kamera sinematik: Jalan Hutan & TANIRO + Gubuk Hutan -> kembali ke posisi awal mahasiswa di Lahan Penelitian!
		card.Visible = false
		TweenService:Create(bg, TweenInfo.new(0.85), { BackgroundTransparency = 1 }):Play()

		local cam = Workspace.CurrentCamera
		if cam then
			local prevType = cam.CameraType
			cam.CameraType = Enum.CameraType.Scriptable
			-- 1. Sekilas bayangan Jalur Hutan Belantara & Gubuk Tua Kotor di Pedalaman Rimba (Z = 640..950)
			cam.CFrame = CFrame.lookAt(Vector3.new(22, 19, 686), Vector3.new(58, 5, 640))
			local panForest = TweenService:Create(
				cam,
				TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ CFrame = CFrame.lookAt(Vector3.new(28, 14, 662), Vector3.new(60, 4, 640)) }
			)
			panForest:Play()
			panForest.Completed:Wait()

			-- 2. Kembali ke Lahan Penelitian Kampus (posisi respawn awal mahasiswa di Z = 2045..2160!)
			cam.CFrame = CFrame.lookAt(Vector3.new(-34, 18, 2146), Vector3.new(2, 4, 2090))
			local panResearch = TweenService:Create(
				cam,
				TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ CFrame = CFrame.lookAt(Vector3.new(0, 12, 2128), Vector3.new(0, 4, 2060)) }
			)
			panResearch:Play()
			panResearch.Completed:Wait()
			cam.CameraType = prevType
		end

		gui:Destroy()
		isPlaying = false
		if markIntroRemote then
			markIntroRemote:FireServer()
		end
		if onFinishedCallback then
			onFinishedCallback()
		end
	end

	local function renderSlide()
		local s = slides[step]
		if s.FlashOnEnter then
			blinkOverlay.BackgroundTransparency = 0
			TweenService:Create(blinkOverlay, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
			}):Play()
		end
		TweenService:Create(bg, TweenInfo.new(0.5), { BackgroundColor3 = s.BgColor }):Play()
		stroke.Color = s.StrokeColor
		badge.Text = s.Badge
		body.Text = s.Body
		nextBtn.Text = s.Button
		stepDots.Text = tostring(step) .. " / " .. tostring(#slides)
	end

	renderSlide()

	nextBtn.MouseButton1Click:Connect(function()
		step += 1
		if step > #slides then
			task.spawn(finishIntro)
		else
			renderSlide()
		end
	end)

	skipBtn.MouseButton1Click:Connect(function()
		done = true
		gui:Destroy()
		isPlaying = false
		if markIntroRemote then
			markIntroRemote:FireServer()
		end
		if onFinishedCallback then
			onFinishedCallback()
		end
	end)
end

function CutsceneController.PlayEnding(summary: any)
	if isPlaying then
		return
	end
	isPlaying = true

	local gui = createOverlayGui("EndingFestivalGui")
	local cam = Workspace.CurrentCamera
	local prevType = if cam then cam.CameraType else Enum.CameraType.Custom

	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(Vector3.new(-46, 30, 14), Vector3.new(0, 5, -44))
		TweenService:Create(
			cam,
			TweenInfo.new(5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = CFrame.lookAt(Vector3.new(44, 26, 6), Vector3.new(0, 5, -44)) }
		):Play()
	end

	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromOffset(650, 405)
	panel.Position = UDim2.fromScale(0.5, 0.54)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.Parent = gui
	makeCorner(panel, 20)
	fitToScreen(panel, gui)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(207, 210, 196)
	stroke.Thickness = 1.5
	stroke.Parent = panel

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -40, 0, 44)
	header.Position = UDim2.fromOffset(20, 20)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.BuilderSansBold
	header.TextSize = 24
	header.TextColor3 = Color3.fromRGB(101, 109, 97)
	header.Text = "FESTIVAL PANEN & PEMULIHAN KUTUKAN"
	header.Parent = panel

	local stats = summary.Stats or {}
	local storyText = Instance.new("TextLabel")
	storyText.Size = UDim2.new(1, -48, 0, 245)
	storyText.Position = UDim2.fromOffset(24, 72)
	storyText.BackgroundTransparency = 1
	storyText.Font = Enum.Font.BuilderSans
	storyText.TextSize = 19
	storyText.TextWrapped = true
	storyText.TextXAlignment = Enum.TextXAlignment.Left
	storyText.TextYAlignment = Enum.TextYAlignment.Top
	storyText.TextColor3 = Color3.fromRGB(40, 47, 40)
	storyText.Text = string.format(
		"Lampion senja menyala hangat di seluruh Lembah Harmoni! Dari tubuh petani tua terbuang yang didera kutukan di gubuk reot, kini berkat ilmu pertanian dan bimbingan TANIRO (Sang Petani Agung), kutukanmu berangsur pulih dan ladangmu menjadi berkah bagi seluruh desa!\n\nTANIRO tersenyum bangga menyaksikan pencapaianmu:\n• Hari Dilalui: %d Hari\n• Total Hasil Panen: %d Kali\n• Wabah & Penyakit Tanaman Disembuhkan: %d Kasus\n• Lahan Dibangkitkan: %d Area Baru\n• Koin Emas Akhir: %d G\n\nTerima kasih telah bermain & belajar pertanian berkelanjutan!",
		summary.Day or 1,
		stats.CropsHarvested or 0,
		stats.DiseasesCured or 0,
		stats.AreasUnlocked or 0,
		summary.Money or 0
	)
	shrinkTextToFit(storyText)
	storyText.Parent = panel

	local continueBtn = Instance.new("TextButton")
	continueBtn.Modal = true -- kursor tetap bebas walau kamera first person
	continueBtn.Size = UDim2.fromOffset(275, 46)
	continueBtn.Position = UDim2.new(0, 38, 1, -66)
	continueBtn.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
	continueBtn.Font = Enum.Font.BuilderSansBold
	continueBtn.TextSize = 18
	continueBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	continueBtn.Text = "Lanjutkan Mode Bebas"
	continueBtn.Parent = panel
	makeCorner(continueBtn, 12)

	local certBtn = Instance.new("TextButton")
	certBtn.Size = UDim2.fromOffset(275, 46)
	certBtn.Position = UDim2.new(0, 336, 1, -66)
	certBtn.BackgroundColor3 = Color3.fromRGB(128, 98, 64)
	certBtn.Font = Enum.Font.BuilderSansBold
	certBtn.TextSize = 18
	certBtn.TextColor3 = Color3.fromRGB(249, 249, 244)
	certBtn.Text = "Lihat Piagam TANIRO"
	certBtn.Parent = panel
	makeCorner(certBtn, 12)

	certBtn.MouseButton1Click:Connect(function()
		local cert = Instance.new("Frame")
		cert.Size = UDim2.fromOffset(680, 455)
		cert.Position = UDim2.fromScale(0.5, 0.5)
		cert.AnchorPoint = Vector2.new(0.5, 0.5)
		cert.BackgroundColor3 = Color3.fromRGB(249, 249, 244)
		cert.BorderSizePixel = 0
		cert.ZIndex = 10
		cert.Parent = gui
		makeCorner(cert, 10)
		fitToScreen(cert, gui)

		local certStroke = Instance.new("UIStroke")
		certStroke.Color = Color3.fromRGB(207, 210, 196)
		certStroke.Thickness = 6
		certStroke.Parent = cert

		local certText = Instance.new("TextLabel")
		certText.Size = UDim2.new(1, -60, 1, -110)
		certText.Position = UDim2.fromOffset(30, 20)
		certText.BackgroundTransparency = 1
		certText.Font = Enum.Font.BuilderSans
		certText.TextSize = 19
		certText.TextWrapped = true
		certText.TextColor3 = Color3.fromRGB(40, 47, 40)
		certText.Text = string.format(
			"PIAGAM PEWARIS SANG PETANI AGUNG \nBimbingan TANIRO • Desa Harmoni\n\nDiberikan kepada\n%s\n\nyang telah mematahkan kutukan melalui ketekunan bertani dan membangkitkan kembali ladang Lembah Harmoni.\n\nHari dilalui: %d • Panen: %d kali\nPenyakit tanaman diatasi: %d • Lahan diperluas: %d\nSkor Ujian Ilmu Tani TANIRO: %d%%\n\nProyek PKM, Game Edukasi Pertanian Semi-Fantasy Desa Harmoni",
			Players.LocalPlayer.DisplayName,
			summary.Day or 1,
			stats.CropsHarvested or 0,
			stats.DiseasesCured or 0,
			stats.AreasUnlocked or 0,
			summary.QuizBestScore or 0
		)
		shrinkTextToFit(certText)
		certText.Parent = cert

		local closeCert = Instance.new("TextButton")
		closeCert.Modal = true -- kursor tetap bebas walau kamera first person
		closeCert.Size = UDim2.fromOffset(200, 42)
		closeCert.Position = UDim2.new(0.5, -100, 1, -58)
		closeCert.BackgroundColor3 = Color3.fromRGB(78, 116, 72)
		closeCert.Font = Enum.Font.BuilderSansBold
		closeCert.TextSize = 17
		closeCert.TextColor3 = Color3.fromRGB(249, 249, 244)
		closeCert.Text = "Tutup Piagam"
		closeCert.Parent = cert
		makeCorner(closeCert, 10)
		closeCert.MouseButton1Click:Connect(function()
			cert:Destroy()
		end)
	end)

	continueBtn.MouseButton1Click:Connect(function()
		if cam then
			cam.CameraType = prevType
		end
		gui:Destroy()
		isPlaying = false
	end)
end

return CutsceneController
