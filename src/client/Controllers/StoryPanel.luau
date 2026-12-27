--!strict
-- StarterPlayerScripts/Controllers/StoryPanel.luau
-- DAFTAR CERITA WARGA: siapa yang butuh bantuan, sampai langkah mana, dan tombol untuk mengikuti petunjuk jalannya.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local StoryConfig = require(ReplicatedStorage.Configs.StoryConfig)
local VillageLayout = require(ReplicatedStorage.Configs.VillageLayout)
local VillagerLooks = require(ReplicatedStorage.Configs.VillagerLooks)

local StoryPanel = {}

-- Tempat berdiri warga pemilik cerita
function StoryPanel.VillagerSpot(name: string): Vector3?
	for _, person: any in ipairs(VillagerLooks.Standing) do
		if person.Name == name then
			if person.At then
				return Vector3.new(person.At[1], 3, person.At[2])
			end
			local angle, far = math.rad(person.Plaza[1]), person.Plaza[2]
			return Vector3.new(VillageLayout.Plaza.X + math.cos(angle) * far, 3, VillageLayout.Plaza.Z + math.sin(angle) * far)
		end
	end
	return nil
end

export type Tracker = { Title: string, Text: string, Picture: string, Now: number, Goal: number, Pos: Vector3? }

-- Cerita yang sedang diikuti, untuk kartu di layar utama & panah arah
function StoryPanel.Current(profile: any): Tracker?
	local story = StoryConfig.Get(profile.ActiveStory)
	local state = if story then (profile.Stories or {})[story.Id] else nil
	if not story or not state or state.Done then
		return nil
	end
	local step = story.Steps[state.Step]
	if not step then
		return { Title = story.Title, Text = "Temui " .. story.Villager, Picture = story.Picture, Now = 1, Goal = 1, Pos = StoryPanel.VillagerSpot(story.Villager) }
	end
	local now, goal = StoryConfig.Progress(profile, story)
	local pos = step.Target
	for index, spot in ipairs(step.Spots or {}) do
		if not (state.Found or {})[tostring(index)] then
			pos = spot.At + Vector3.new(0, 3, 0)
			break
		end
	end
	return { Title = story.Title, Text = step.Text, Picture = story.Picture, Now = now, Goal = goal, Pos = pos }
end

function StoryPanel.Open(profile: any, onTrack: (string, Vector3?) -> ())
	local done = 0
	for _, story in ipairs(StoryConfig.Stories) do
		local state = (profile.Stories or {})[story.Id]
		done += if state and state.Done then 1 else 0
	end
	local window = PanelKit.Window("Cerita Warga", tostring(done) .. " dari " .. tostring(#StoryConfig.Stories) .. " cerita selesai", 720, 560)
	local inner = window.Width - 24 - 8
	local narrow = inner < 520
	local rowH, y = if narrow then 124 else 92, 0
	for _, story in ipairs(StoryConfig.Stories) do
		local state = (profile.Stories or {})[story.Id]
		local card = PanelKit.Box(window.Body, UITheme.Card, 8)
		card.Name = story.Id
		card.Position = UDim2.fromOffset(0, y)
		card.Size = UDim2.fromOffset(inner, rowH)
		local stage = PanelKit.Box(card, if state and state.Done then PanelKit.Tints.Green else PanelKit.Tints.Sand, 7)
		stage.Position = UDim2.fromOffset(8, 8)
		stage.Size = UDim2.fromOffset(76, 76)
		PanelKit.Picture(stage, story.Picture, 64, UDim2.fromOffset(6, 6), "kotak")
		local textW = if narrow then inner - 104 else inner - 250
		local title = PanelKit.Text(card, story.Title, 16, UITheme.Ink, UITheme.Bold)
		title.Position = UDim2.fromOffset(96, 11)
		title.Size = UDim2.fromOffset(textW, 19)
		local who = PanelKit.Text(card, story.Villager, 13, UITheme.Muted, UITheme.Medium)
		who.Position = UDim2.fromOffset(96, 31)
		who.Size = UDim2.fromOffset(textW, 16)

		local line, button, look = "Ajak bicara untuk memulai", "Tunjukkan", "kedua"
		local target = StoryPanel.VillagerSpot(story.Villager)
		if state and state.Done then
			line, button, look = "Selesai, terima kasih!", "", ""
		elseif state then
			local step = story.Steps[state.Step]
			local now, goal = StoryConfig.Progress(profile, story)
			line = if step then step.Text .. " (" .. tostring(now) .. "/" .. tostring(goal) .. ")" else "Kembali ke " .. story.Villager
			target = if step then step.Target else target
			local active = profile.ActiveStory == story.Id
			button, look = if active then "Sedang diikuti" else "Ikuti", if active then "mati" else "utama"
			local track = PanelKit.Box(card, UITheme.Line, 3)
			track.Position = UDim2.fromOffset(96, 76)
			track.Size = UDim2.fromOffset(textW, 5)
			local fill = PanelKit.Box(track, UITheme.Green, 3)
			fill.Size = UDim2.fromScale(math.clamp((state.Step - 1 + (if step then now / goal else 0)) / #story.Steps, 0.02, 1), 1)
		end
		local info = PanelKit.Text(card, line, 14, UITheme.Ink)
		info.Position = UDim2.fromOffset(96, 51)
		info.Size = UDim2.fromOffset(textW, 18)
		if button ~= "" then
			local btn = PanelKit.Button(card, button, look, function()
				onTrack(story.Id, if state then nil else target)
			end)
			btn.Size = UDim2.fromOffset(if narrow then inner - 104 else 132, 34)
			btn.Position = if narrow then UDim2.fromOffset(96, 84) else UDim2.fromOffset(inner - 144, 29)
		end
		y += rowH + 10
	end
	PanelKit.Fit(window, y - 10)
end

return StoryPanel
