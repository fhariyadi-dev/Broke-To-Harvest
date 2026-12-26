--!strict
-- ReplicatedFirst/LoadingScreen.client.luau
-- Layar muat kustom "Broke To Harvest — Desa Harmoni" yang langsung menggantikan
-- layar muat bawaan Roblox ("Tempat xyrooxyzz4...") sejak detik pertama masuk game!

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- Segera hapus layar muat bawaan Roblox agar nama "Tempat xyrooxyzz4..." langsung hilang!
ReplicatedFirst:RemoveDefaultLoadingScreen()

local sg = Instance.new("ScreenGui")
sg.Name = "BrokeToHarvestLoadingScreen"
sg.IgnoreGuiInset = true
sg.ResetOnSpawn = false
sg.DisplayOrder = 150
sg.Parent = playerGui

local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
bg.BorderSizePixel = 0
bg.Parent = sg

local grad = Instance.new("UIGradient")
grad.Rotation = 135
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 42, 34)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(16, 28, 26)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 34, 24)),
})
grad.Parent = bg

local card = Instance.new("Frame")
card.Size = UDim2.fromOffset(480, 210)
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
card.BackgroundTransparency = 0.15
card.BorderSizePixel = 0
card.Parent = bg

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = card

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(190, 196, 178)
stroke.Transparency = 0.25
stroke.Thickness = 2
stroke.Parent = card

local badge = Instance.new("TextLabel")
badge.Size = UDim2.new(1, -40, 0, 22)
badge.Position = UDim2.fromOffset(20, 24)
badge.BackgroundTransparency = 1
badge.Font = Enum.Font.BuilderSansBold
badge.TextSize = 14
badge.TextColor3 = Color3.fromRGB(182, 190, 176)
badge.Text = "GAME EDUKASI PERTANIAN PKM"
badge.Parent = card

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 0, 48)
title.Position = UDim2.fromOffset(20, 48)
title.BackgroundTransparency = 1
title.Font = Enum.Font.BuilderSansBold
title.TextSize = 38
title.TextColor3 = Color3.fromRGB(238, 240, 231)
title.Text = "Broke To Harvest"
title.Parent = card

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -40, 0, 24)
sub.Position = UDim2.fromOffset(20, 96)
sub.BackgroundTransparency = 1
sub.Font = Enum.Font.BuilderSansMedium
sub.TextSize = 16
sub.TextColor3 = Color3.fromRGB(238, 240, 231)
sub.Text = "Desa Harmoni • Menyiapkan Kebun Riset & Lembah Desa..."
sub.Parent = card

local barTrack = Instance.new("Frame")
barTrack.Size = UDim2.new(1, -64, 0, 10)
barTrack.Position = UDim2.fromOffset(32, 142)
barTrack.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
barTrack.BorderSizePixel = 0
barTrack.Parent = card
local btc = Instance.new("UICorner")
btc.CornerRadius = UDim.new(0, 5)
btc.Parent = barTrack

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0.15, 1)
barFill.BackgroundColor3 = Color3.fromRGB(96, 140, 86)
barFill.BorderSizePixel = 0
barFill.Parent = barTrack
local bfc = Instance.new("UICorner")
bfc.CornerRadius = UDim.new(0, 5)
bfc.Parent = barFill

local tip = Instance.new("TextLabel")
tip.Size = UDim2.new(1, -40, 0, 20)
tip.Position = UDim2.fromOffset(20, 168)
tip.BackgroundTransparency = 1
tip.Font = Enum.Font.BuilderSans
tip.TextSize = 13
tip.TextColor3 = Color3.fromRGB(182, 190, 176)
tip.Text = "Tips: Gunakan [Shift] untuk berlari & [V] untuk menyembunyikan UI."
tip.Parent = card

-- Animasi progres halus sambil menunggu game, map server, & karakter siap
task.spawn(function()
	TweenService:Create(barFill, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(0.55, 1),
	}):Play()

	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	sub.Text = "Menghubungkan Kebun Riset, Hutan Belantara & Desa Harmoni..."
	TweenService:Create(barFill, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(0.82, 1),
	}):Play()

	local waitStart = os.clock()
	while not ReplicatedStorage:GetAttribute("MapReady") and (os.clock() - waitStart) < 12.0 do
		task.wait(0.1)
	end

	local charStart = os.clock()
	-- Tunggu karakter DAN posisinya (gubuk / Kebun Riset) siap, supaya tidak terlihat berpindah tempat
	while (not localPlayer.Character or not localPlayer.Character:FindFirstChild("HumanoidRootPart") or not localPlayer:GetAttribute("SpawnReady")) and (os.clock() - charStart) < 12.0 do
		task.wait(0.08)
	end

	sub.Text = "Selamat datang di Desa Harmoni!"
	TweenService:Create(barFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(1, 1),
	}):Play()
	task.wait(0.32)

	-- Fade out halus
	for _, desc in ipairs(bg:GetDescendants()) do
		if desc:IsA("TextLabel") then
			TweenService:Create(desc, TweenInfo.new(0.45), { TextTransparency = 1 }):Play()
		elseif desc:IsA("UIStroke") then
			TweenService:Create(desc, TweenInfo.new(0.45), { Transparency = 1 }):Play()
		elseif desc:IsA("Frame") then
			TweenService:Create(desc, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		end
	end
	local tw = TweenService:Create(bg, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
	tw:Play()
	tw.Completed:Wait()
	if sg.Parent then
		sg:Destroy()
	end
end)
