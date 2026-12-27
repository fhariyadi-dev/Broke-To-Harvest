--!strict
-- StarterPlayerScripts/MainClient.client.luau
-- Entry point client game "Desa Harmoni" (PKM Roblox Ghibli Farming).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer

-- Pastikan kursor mouse selalu terlihat normal & tidak terkunci ke bulatan tengah (non-ShiftLock)!
UserInputService.MouseIconEnabled = true
UserInputService.MouseBehavior = Enum.MouseBehavior.Default

-- Layar muat ringan fallback bila ReplicatedFirst/LoadingScreen sudah selesai lebih awal
local bootGui: ScreenGui? = nil
local bootFrame: Frame? = nil
local pgInit = localPlayer:WaitForChild("PlayerGui")
if not ReplicatedStorage:GetAttribute("MapReady") and not pgInit:FindFirstChild("BrokeToHarvestLoadingScreen") then
	local pg = pgInit
	local sg = Instance.new("ScreenGui")
	sg.Name = "DesaHarmoniBootLoader"
	sg.IgnoreGuiInset = true
	sg.ResetOnSpawn = false
	sg.DisplayOrder = 120
	sg.Parent = pg

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(29, 36, 30)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -40, 0, 44)
	title.Position = UDim2.new(0, 20, 0.44, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.BuilderSansBold
	title.TextSize = 34
	title.TextColor3 = Color3.fromRGB(238, 240, 231)
	title.Text = "Desa Harmoni"
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -40, 0, 28)
	sub.Position = UDim2.new(0, 20, 0.52, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.BuilderSansMedium
	sub.TextSize = 17
	sub.TextColor3 = Color3.fromRGB(238, 240, 231)
	sub.Text = "Menyiapkan Kebun Riset & Lembah Desa..."
	sub.Parent = bg

	bootGui = sg
	bootFrame = bg
end

local Controllers = script.Parent:WaitForChild("Controllers")
local UIController = require(Controllers:WaitForChild("UIController"))
local CutsceneController = require(Controllers:WaitForChild("CutsceneController"))
local WeatherVFXController = require(Controllers:WaitForChild("WeatherVFXController"))
local SkyController = require(Controllers:WaitForChild("SkyController"))
local PuddleController = require(Controllers:WaitForChild("PuddleController"))
local WaypointController = require(Controllers:WaitForChild("WaypointController"))
local AudioController = require(Controllers:WaitForChild("AudioController"))
local FieldPanels = require(Controllers:WaitForChild("FieldPanels"))
local FishingRig = require(Controllers:WaitForChild("FishingRig"))
local FishingController = require(Controllers:WaitForChild("FishingController"))
local AnimalController = require(Controllers:WaitForChild("AnimalController"))
local BikeDrive = require(Controllers:WaitForChild("BikeDrive"))
local BikeController = require(Controllers:WaitForChild("BikeController"))
local PlazaController = require(Controllers:WaitForChild("PlazaController"))
local ModelController = require(Controllers:WaitForChild("ModelController"))
local ForestController = require(Controllers:WaitForChild("ForestController"))
local RiverController = require(Controllers:WaitForChild("RiverController"))
local WardrobeController = require(Controllers:WaitForChild("WardrobeController"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

UIController.Init(remotes)
FieldPanels.Init(UIController.GetKit(), remotes)
CutsceneController.Init(remotes)
SkyController.Init()
WeatherVFXController.Init()
PuddleController.Init()
WaypointController.Init()
AudioController.Init()
FishingController.Init(remotes)
ModelController.Init()
ForestController.Init()
AnimalController.Init()
BikeDrive.Init(remotes)
BikeDrive.SetOnSpeed(function(kmh)
	UIController.UpdateVespaHUD(true, kmh)
end)
BikeController.Init()
PlazaController.Init()
RiverController.Init()
WardrobeController.Init()

local introTriggered = false

local syncRemote = remotes:WaitForChild("SyncState") :: RemoteEvent
syncRemote.OnClientEvent:Connect(function(profile)
	UIController.UpdateState(profile)
	WaypointController.SetQuestIndex(profile.ActiveQuestIndex or 1)
	if not introTriggered and not profile.HasWatchedIntro then
		introTriggered = true
		task.delay(0.4, function()
			CutsceneController.PlayIntro()
		end)
	end
end)

local notifyRemote = remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
notifyRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.Kind == "Achievement" then
		UIController.ShowAchievementUnlock(payload)
		AudioController.PlaySFX("LevelUp")
		return
	end
	UIController.ShowToast(payload)
	local titleStr = tostring(if type(payload) == "table" then payload.Title else "")
	if string.find(titleStr, "Naik ke Level", 1, true) then
		AudioController.PlaySFX("LevelUp")
	elseif string.find(titleStr, "Kompos", 1, true) or string.find(titleStr, "Pupuk Organik Gratis", 1, true) then
		AudioController.PlaySFX("Compost")
	elseif payload.Kind == "Danger" or payload.Kind == "Warning" then
		AudioController.PlaySFX("Alert")
	elseif payload.Kind == "Education" then
		AudioController.PlaySFX("Education")
	elseif payload.Kind == "Success" then
		AudioController.PlaySFX("Success")
	end
end)

-- Animasi ayunan lengan kanan halus (R15 & R6) + SFX saat mencangkul, menyiram, menanam, memupuk, mengobati, & panen!
local farmActionBusy = false
local farmActionRemote = remotes:WaitForChild("FarmActionFX") :: RemoteEvent
farmActionRemote.OnClientEvent:Connect(function(payload)
	local kind = if type(payload) == "table" and type(payload.Kind) == "string" then payload.Kind else "Till"
	if kind == "Harvest" then
		AudioController.PlaySFX("Success")
	elseif kind == "Water" or kind == "Fertilize" or kind == "Plant" then
		AudioController.PlaySFX("Compost")
	elseif kind == "Cure" then
		AudioController.PlaySFX("Education")
	else
		AudioController.PlaySFX("Click")
	end

	if farmActionBusy then
		return
	end
	local char = localPlayer.Character
	if not char then
		return
	end
	farmActionBusy = true
	FishingRig.SwingArm(char, kind)
	task.delay(0.4, function()
		farmActionBusy = false
	end)
end)

local weatherRemote = remotes:WaitForChild("WeatherChanged") :: RemoteEvent
weatherRemote.OnClientEvent:Connect(function(info)
	UIController.UpdateWeather(info)
	WeatherVFXController.SetWeather(info.WeatherId, info.TimePhase)
	AudioController.SetWeather(info.WeatherId)
	AudioController.SetTimePhase(info.TimePhase)
end)

local openShopRemote = remotes:WaitForChild("OpenShopUI") :: RemoteEvent
openShopRemote.OnClientEvent:Connect(function(shopId)
	if shopId == "DailyOrders" then
		UIController.OpenDailyOrders()
	elseif type(shopId) == "string" then
		UIController.OpenShop(shopId)
	end
end)

local kitchenRemote = remotes:WaitForChild("OpenKitchen") :: RemoteEvent
kitchenRemote.OnClientEvent:Connect(function()
	UIController.OpenKitchen(true)
end)

local npcDialogRemote = remotes:WaitForChild("OpenNPCDialog") :: RemoteEvent
npcDialogRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then
		UIController.OpenNPCDialog(payload)
	end
end)

local vespaRemote = remotes:WaitForChild("VespaTelemetry") :: RemoteEvent
vespaRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then
		UIController.UpdateVespaHUD(payload.Riding == true, tonumber(payload.SpeedKmh) or 0)
	end
end)

local quizResultRemote = remotes:WaitForChild("QuizResult") :: RemoteEvent
quizResultRemote.OnClientEvent:Connect(function(result)
	if type(result) == "table" then
		UIController.ShowQuizSummary(result)
	end
end)

local endingRemote = remotes:WaitForChild("TriggerEnding") :: RemoteEvent
endingRemote.OnClientEvent:Connect(function(summary)
	AudioController.PlayFestivalMusic()
	CutsceneController.PlayEnding(summary)
end)

local diagnosisRemote = remotes:WaitForChild("OpenDiagnosis") :: RemoteEvent
diagnosisRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then UIController.OpenDiagnosis(payload) end
end)

local sleepRemote = remotes:WaitForChild("PlaySleep") :: RemoteEvent
sleepRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then UIController.PlaySleepTransition(payload) end
end)

local realmRemote = remotes:WaitForChild("PlayRealmTransition") :: RemoteEvent
realmRemote.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" then UIController.PlayRealmTransition(payload) end
end)
-- Gambar hutannya disiapkan setelah layar muat awal selesai, supaya perpindahan dunia muncul tanpa jeda
task.spawn(function()
	while localPlayer:GetAttribute("ModelReady") ~= true or pgInit:FindFirstChild("BrokeToHarvestLoadingScreen") do
		task.wait(1)
	end
	local root = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") and root.Position.Z > 1500 then
		(require(game:GetService("ReplicatedFirst"):WaitForChild("SceneScreen") :: any) :: any).Preload("Hutan")
	end
end)

-- Minta sinkronisasi awal ke server setelah seluruh listener siap
local requestSyncRemote = remotes:WaitForChild("RequestInitialSync") :: RemoteEvent
while not ReplicatedStorage:GetAttribute("MapReady") do
	ReplicatedStorage:GetAttributeChangedSignal("MapReady"):Wait()
end
requestSyncRemote:FireServer()

-- Tunggu karakter selesai spawn sebelum menutup layar muat agar kamera langsung berada di karakter (0% stuck di rumput!)
if bootGui and bootFrame then
	task.spawn(function()
		local waitStart = os.clock()
		while (not localPlayer.Character or not localPlayer.Character:FindFirstChild("HumanoidRootPart")) and (os.clock() - waitStart) < 5.0 do
			task.wait(0.08)
		end
		task.wait(0.2)
		if bootFrame and bootFrame.Parent then
			for _, desc in ipairs(bootFrame:GetDescendants()) do
				if desc:IsA("TextLabel") then
					TweenService:Create(desc, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
				end
			end
			local tw = TweenService:Create(bootFrame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
			tw:Play()
			tw.Completed:Wait()
		end
		if bootGui and bootGui.Parent then
			bootGui:Destroy()
		end
	end)
end
