--!strict
-- ReplicatedFirst/LoadingScreen.client.luau
-- Layar muat awal. Baru ditutup setelah peta, karakter, dan model 3D di sekitar pemain benar-benar siap,
-- jadi pemain tidak melihat pohon atau bangunan yang masih bermunculan.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

ReplicatedFirst:RemoveDefaultLoadingScreen()
local SceneScreen = require(script.Parent:WaitForChild("SceneScreen"))

local localPlayer = Players.LocalPlayer

local TIPS = {
	"Tahan Shift untuk berlari, tekan N untuk membuka menu.",
	"Ganti keluarga tanaman setelah panen supaya tanah tetap subur.",
	"Periksa daun sejak dini. Penyakit yang cepat ketahuan lebih mudah ditangani.",
	"Kompos memulihkan hara tanah yang habis dipakai tanaman.",
	"Catatan pengamatanmu tersimpan di Jurnal. Tekan J untuk membacanya.",
}

local screen = SceneScreen.Open({
	Name = "BrokeToHarvestLoadingScreen",
	Scene = "Kebun",
	Title = "Broke To Harvest",
	Subtitle = "Desa Harmoni",
	Note = TIPS[1],
	Order = 150,
})

task.spawn(function()
	local index = 1
	while true do
		task.wait(4.5)
		if not screen.IsOpen() then
			return
		end
		index = index % #TIPS + 1
		screen.SetNote(TIPS[index])
	end
end)

-- Tunggu sampai `ready` terpenuhi atau batas waktunya habis
local function waitFor(ready: () -> boolean, limit: number, each: (() -> ())?)
	local started = os.clock()
	while not ready() and os.clock() - started < limit do
		if each then
			each()
		end
		task.wait(0.1)
	end
end

local function hasCharacter(): boolean
	local character = localPlayer.Character
	return character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil and localPlayer:GetAttribute("SpawnReady") == true
end

screen.SetProgress(0.06, "Memuat permainan")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
screen.SetProgress(0.18, "Menata desa dan kebun")
waitFor(function()
	return ReplicatedStorage:GetAttribute("MapReady") == true
end, 20)
screen.SetProgress(0.34, "Menyiapkan karaktermu")
waitFor(hasCharacter, 15)
waitFor(function()
	return localPlayer:GetAttribute("ModelReady") == true
end, 35, function()
	local progress = tonumber(localPlayer:GetAttribute("ModelProgress")) or 0
	screen.SetProgress(0.4 + 0.58 * progress, "Menumbuhkan tanaman dan pohon")
end)
screen.SetProgress(1, "Siap")
task.wait(0.45)
screen.Close(0.9)
