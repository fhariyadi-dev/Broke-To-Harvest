--!strict
-- StarterPlayerScripts/Controllers/CookPanel.luau
-- DAPUR & BUKU RESEP: gambar masakan, bahan yang dibutuhkan (punya / perlu), dan tombol masak bila berada di dekat tungku.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local CookConfig = require(ReplicatedStorage.Configs.CookConfig)
local FishConfig = require(ReplicatedStorage.Configs.FishConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)

local CookPanel = {}

local GAINS = { { "HungerRestore", "Mangkuk", "mangkuk" }, { "ThirstRestore", "Tetes", "tetes" }, { "EnergyRestore", "Petir", "petir" }, { "HealthRestore", "Hati", "hati" } }

local openBody: ScrollingFrame? = nil
local redraw: ((any) -> ())? = nil
local busy = false

function CookPanel.Open(profile: any, atStove: boolean, fire: (string, ...any) -> ())
	busy = false
	local window = PanelKit.Window(if atStove then "Memasak" else "Buku Resep", if atStove then "Olah hasil ladang menjadi bekal" else "Masak di Dapur Warga atau tungku gubuk", 800, 560)
	openBody = window.Body
	local gap = 10
	local inner = window.Width - 24 - 8
	local columns, cardW = PanelKit.Columns(inner, 300, gap)
	columns = math.min(columns, 2)
	cardW = math.floor((inner - gap * (columns - 1)) / columns)
	local cardH = 152

	local function draw(now: any)
		window.Body:ClearAllChildren()
		for index, recipe in ipairs(CookConfig.Recipes) do
			local dish: any = ShopConfig.Items[recipe.Id]
			local ready = CookConfig.CanCook(now, recipe, FishConfig.Fish)
			local card = PanelKit.Box(window.Body, UITheme.Card, 8)
			card.Name = recipe.Id
			card.Position = UDim2.fromOffset(((index - 1) % columns) * (cardW + gap), ((index - 1) // columns) * (cardH + gap))
			card.Size = UDim2.fromOffset(cardW, cardH)
			local stage = PanelKit.Box(card, PanelKit.Tints.Sand, 7)
			stage.Position = UDim2.fromOffset(8, 8)
			stage.Size = UDim2.fromOffset(104, 92)
			PanelKit.Picture(stage, recipe.Id, 84, UDim2.fromOffset(10, 4), "mangkuk")

			local name = PanelKit.Text(card, dish.DisplayName, 16, UITheme.Ink, UITheme.Bold)
			name.Position = UDim2.fromOffset(122, 8)
			name.Size = UDim2.new(1, -130, 0, 19)
			local x = 122
			for _, gain in ipairs(GAINS) do
				local amount = dish[gain[1]] or 0
				if amount > 0 then
					PanelKit.Picture(card, gain[2], 17, UDim2.fromOffset(x, 31), gain[3])
					local lbl = PanelKit.Text(card, "+" .. tostring(amount), 13, UITheme.Muted, UITheme.Medium)
					lbl.Position = UDim2.fromOffset(x + 19, 31)
					lbl.Size = UDim2.fromOffset(28, 17)
					x += 52
				end
			end
			-- Bahan: gambar kecil dengan jumlah punya / perlu
			for i, need in ipairs(recipe.Needs) do
				local have = CookConfig.Have(now, need, FishConfig.Fish)
				local enough = have >= need.Qty
				local slot = PanelKit.Box(card, if enough then PanelKit.Tints.Green else PanelKit.Tints.Clay, 7)
				slot.Position = UDim2.fromOffset(122 + (i - 1) * 78, 56)
				slot.Size = UDim2.fromOffset(72, 44)
				PanelKit.Picture(slot, if need.Kind == "IkanApaSaja" then "Nila" else need.Id, 34, UDim2.fromOffset(4, 5), "panen")
				local count = PanelKit.Text(slot, tostring(math.min(have, 99)) .. "/" .. tostring(need.Qty), 13, if enough then UITheme.Ink else UITheme.Danger, UITheme.Bold)
				count.Position = UDim2.fromOffset(40, 0)
				count.Size = UDim2.new(1, -42, 1, 0)
			end

			local look = if not atStove then "mati" elseif ready then "utama" else "mati"
			local text = if not atStove then "Masak di tungku" elseif ready then "Masak" else "Bahan belum lengkap"
			local btn: TextButton
			btn = PanelKit.Button(card, text, look, function()
				if busy then
					return
				end
				busy = true
				btn.Text = "Memasak..."
				local bar = PanelKit.Box(btn, UITheme.Card, 3)
				bar.Position = UDim2.new(0, 8, 1, -7)
				bar.Size = UDim2.fromOffset(0, 3)
				TweenService:Create(bar, TweenInfo.new(CookConfig.COOK_SECONDS, Enum.EasingStyle.Linear), { Size = UDim2.new(1, -16, 0, 3) }):Play()
				task.delay(CookConfig.COOK_SECONDS, function()
					busy = false
					fire("CookDish", recipe.Id)
				end)
			end)
			btn.Position = UDim2.new(0, 8, 1, -44)
			btn.Size = UDim2.new(1, -16, 0, 36)
		end
		PanelKit.Fit(window, math.ceil(#CookConfig.Recipes / columns) * (cardH + gap) - gap)
	end
	redraw = draw
	draw(profile)
end

function CookPanel.Refresh(profile: any)
	if redraw and openBody and openBody.Parent and openBody.Parent.Parent then
		if not busy then
			local spot = openBody.CanvasPosition
			redraw(profile)
			openBody.CanvasPosition = spot
		end
	else
		redraw, openBody = nil, nil
	end
end

return CookPanel
