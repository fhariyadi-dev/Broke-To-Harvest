--!strict
-- StarterPlayerScripts/MainClient.client.luau
-- Entry point client game "Desa Harmoni" (PKM Roblox Ghibli Farming).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controllers = script.Parent:WaitForChild("Controllers")
local UIController = require(Controllers:WaitForChild("UIController"))
local CutsceneController = require(Controllers:WaitForChild("CutsceneController"))
local WeatherVFXController = require(Controllers:WaitForChild("WeatherVFXController"))
local WaypointController = require(Controllers:WaitForChild("WaypointController"))
local AudioController = require(Controllers:WaitForChild("AudioController"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

UIController.Init(remotes)
CutsceneController.Init(remotes)
CutsceneController.SetOnFinished(function()
	UIController.OpenControlsGuide()
end)
WeatherVFXController.Init()
WaypointController.Init()
AudioController.Init()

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
	UIController.ShowToast(payload)
	if payload.Kind == "Danger" or payload.Kind == "Warning" then
		AudioController.PlaySFX("Alert")
	elseif payload.Kind == "Success" then
		AudioController.PlaySFX("Success")
	end
end)

local weatherRemote = remotes:WaitForChild("WeatherChanged") :: RemoteEvent
weatherRemote.OnClientEvent:Connect(function(info)
	UIController.UpdateWeather(info)
	WeatherVFXController.SetWeather(info.WeatherId)
	AudioController.SetWeather(info.WeatherId)
end)

local openShopRemote = remotes:WaitForChild("OpenShopUI") :: RemoteEvent
openShopRemote.OnClientEvent:Connect(function(shopId)
	if type(shopId) == "string" then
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
