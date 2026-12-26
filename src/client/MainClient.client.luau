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
	bg.BackgroundColor3 = Color3.fromRGB(20, 28, 26)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -40, 0, 44)
	title.Position = UDim2.new(0, 20, 0.44, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Fondamento
	title.TextSize = 36
	title.TextColor3 = Color3.fromRGB(246, 236, 208)
	title.Text = "Desa Harmoni"
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -40, 0, 28)
	sub.Position = UDim2.new(0, 20, 0.52, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.TextSize = 15
	sub.TextColor3 = Color3.fromRGB(192, 214, 198)
	sub.Text = "Menyiapkan Kebun Riset & Lembah Desa..."
	sub.Parent = bg

	bootGui = sg
	bootFrame = bg
end

local Controllers = script.Parent:WaitForChild("Controllers")
local UIController = require(Controllers:WaitForChild("UIController"))
local CutsceneController = require(Controllers:WaitForChild("CutsceneController"))
local WeatherVFXController = require(Controllers:WaitForChild("WeatherVFXController"))
local WaypointController = require(Controllers:WaitForChild("WaypointController"))
local AudioController = require(Controllers:WaitForChild("AudioController"))
local FishingController = require(Controllers:WaitForChild("FishingController"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

UIController.Init(remotes)
CutsceneController.Init(remotes)
CutsceneController.SetOnFinished(function()
	UIController.OpenControlsGuide()
end)
WeatherVFXController.Init()
WaypointController.Init()
AudioController.Init()
FishingController.Init(remotes)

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
	local shoulder: Motor6D? = nil
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("Motor6D") and (d.Name == "RightShoulder" or d.Name == "Right Shoulder") then
			shoulder = d
			break
		end
	end
	if not shoulder then
		return
	end

	farmActionBusy = true
	local origC0 = shoulder.C0
	local upAngle = if kind == "Water" then CFrame.Angles(math.rad(68), math.rad(-14), 0) else CFrame.Angles(math.rad(96), 0, math.rad(-10))
	local downAngle = if kind == "Water" then CFrame.Angles(math.rad(42), math.rad(12), math.rad(16)) else CFrame.Angles(math.rad(-22), 0, math.rad(6))

	task.spawn(function()
		local twUp = TweenService:Create(shoulder, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			C0 = origC0 * upAngle,
		})
		twUp:Play()
		twUp.Completed:Wait()
		if shoulder and shoulder.Parent then
			local twDown = TweenService:Create(shoulder, TweenInfo.new(0.13, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				C0 = origC0 * downAngle,
			})
			twDown:Play()
			twDown.Completed:Wait()
		end
		if shoulder and shoulder.Parent then
			local twBack = TweenService:Create(shoulder, TweenInfo.new(0.14, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				C0 = origC0,
			})
			twBack:Play()
			twBack.Completed:Wait()
		end
		farmActionBusy = false
	end)
end)

local weatherRemote = remotes:WaitForChild("WeatherChanged") :: RemoteEvent
weatherRemote.OnClientEvent:Connect(function(info)
	UIController.UpdateWeather(info)
	WeatherVFXController.SetWeather(info.WeatherId, info.TimePhase)
	AudioController.SetWeather(info.WeatherId)
end)

local openShopRemote = remotes:WaitForChild("OpenShopUI") :: RemoteEvent
openShopRemote.OnClientEvent:Connect(function(shopId)
	if shopId == "DailyOrders" then
		UIController.OpenDailyOrders()
	elseif type(shopId) == "string" then
		UIController.OpenShop(shopId)
	end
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
