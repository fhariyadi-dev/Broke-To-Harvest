--!strict
-- StarterPlayerScripts/Controllers/OrderPanel.luau
-- PESANAN WARGA BERGAMBAR: pesanan besar harian (mulai Level 5) dan permintaan kecil dari tiga warga setiap hari.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local CropConfig = require(ReplicatedStorage.Configs.CropConfig)
local RequestConfig = require(ReplicatedStorage.Configs.RequestConfig)
local ShopConfig = require(ReplicatedStorage.Configs.ShopConfig)

local OrderPanel = {}

local OPEN_LEVEL = 5

function OrderPanel.Open(profile: any)
	local day = tonumber(profile.Day) or 1
	local window = PanelKit.Window("Pesanan Warga", "Hari ke-" .. tostring(day) .. ", hadiahnya di atas harga pasar", 720, 560, tonumber(profile.Money) or 0)
	local body = window.Body
	local inner = window.Width - 24 - 8
	local y = 0

	-- Pesanan besar harian
	local card = PanelKit.Box(body, UITheme.Card, 8)
	card.Name = "PesananHarian"
	local level = tonumber(profile.Level) or 1
	if level < OPEN_LEVEL then
		card.Size = UDim2.fromOffset(inner, 92)
		PanelKit.Picture(card, "Pesanan", 68, UDim2.fromOffset(12, 12), "kotak")
		local title = PanelKit.Text(card, "Pesanan besar terbuka di tingkat 5", 16, UITheme.Ink, UITheme.Bold)
		title.Position = UDim2.fromOffset(94, 14)
		title.Size = UDim2.fromOffset(inner - 106, 20)
		local tip = PanelKit.Text(card, "Tingkatmu sekarang " .. tostring(level) .. ". Panen, memasak, merawat ternak, dan membantu warga menambah pengalaman.", 14, UITheme.Muted)
		tip.TextWrapped = true
		tip.Position = UDim2.fromOffset(94, 37)
		tip.Size = UDim2.fromOffset(inner - 106, 46)
		y = 102
	else
		local templates = ShopConfig.DailyOrderTemplates
		local state = profile.DailyOrder or {}
		local index = math.clamp(tonumber(state.TemplateIndex) or 1, 1, #templates)
		if (state.DayAssigned or 0) ~= day then
			index = ((day - 1 + (state.TotalCompleted or 0)) % #templates) + 1
		end
		local order: any = templates[index]
		local done = state.Completed == true and (state.DayAssigned or 0) == day
		card.Size = UDim2.fromOffset(inner, 178)
		local title = PanelKit.Text(card, order.Title, 17, UITheme.Ink, UITheme.Bold)
		title.Position = UDim2.fromOffset(14, 10)
		title.Size = UDim2.fromOffset(inner - 28, 20)
		local note = PanelKit.Text(card, order.Requester .. ". " .. order.Note, 13, UITheme.Muted)
		note.TextWrapped = true
		note.TextYAlignment = Enum.TextYAlignment.Top
		note.Position = UDim2.fromOffset(14, 31)
		note.Size = UDim2.fromOffset(inner - 28, 32)
		local ready, x = true, 14
		for _, cropId in ipairs(CropConfig.Order) do
			local need = order.Requirements[cropId]
			if need then
				local have = ((profile.Harvests or {})[cropId] or 0) + ((profile.PremiumHarvests or {})[cropId] or 0)
				ready = ready and have >= need
				local slot = PanelKit.Box(card, if have >= need then PanelKit.Tints.Green else PanelKit.Tints.Clay, 7)
				slot.Position = UDim2.fromOffset(x, 68)
				slot.Size = UDim2.fromOffset(104, 52)
				PanelKit.Picture(slot, cropId, 44, UDim2.fromOffset(5, 4), UITheme.CropIcon(cropId))
				local count = PanelKit.Text(slot, tostring(have) .. "/" .. tostring(need), 15, if have >= need then UITheme.Ink else UITheme.Danger, UITheme.Bold)
				count.Position = UDim2.fromOffset(54, 0)
				count.Size = UDim2.new(1, -58, 1, 0)
				x += 112
			end
		end
		PanelKit.Coin(card, "+" .. tostring(order.RewardMoney), 16, UDim2.fromOffset(12, 135), 84)
		PanelKit.Picture(card, "PupukOrganik", 28, UDim2.fromOffset(102, 132), "karung")
		local gift = PanelKit.Text(card, "+" .. tostring(order.BonusPupuk or 0), 15, UITheme.Ink, UITheme.Bold)
		gift.Position = UDim2.fromOffset(134, 135)
		gift.Size = UDim2.fromOffset(30, 22)
		local btn = PanelKit.Button(card, if done then "Selesai untuk hari ini" elseif ready then "Kirim pesanan" else "Panen dulu bahannya", if done or not ready then "mati" else "utama", function()
			PanelKit.Hooks().Fire("ShopAction", { Action = "ClaimDailyOrder" })
			PanelKit.Hooks().Close()
		end)
		btn.AnchorPoint = Vector2.new(1, 0)
		btn.Position = UDim2.fromOffset(inner - 12, 128)
		btn.Size = UDim2.fromOffset(math.min(210, inner - 180), 38)
		y = 188
	end

	local heading = PanelKit.Text(body, "Butuh bantuan hari ini", 14, UITheme.Muted, UITheme.Bold)
	heading.Position = UDim2.fromOffset(6, y)
	heading.Size = UDim2.fromOffset(inner - 12, 20)
	y += 26
	for _, name in ipairs(RequestConfig.Order) do
		local request: any, helped = RequestConfig.GetForVillager(profile, name)
		if request then
			local row = PanelKit.Box(body, UITheme.Card, 8)
			row.Name = name
			row.Position = UDim2.fromOffset(0, y)
			row.Size = UDim2.fromOffset(inner, 66)
			local stage = PanelKit.Box(row, if request.Kind == "Ikan" then PanelKit.Tints.Blue else PanelKit.Tints.Green, 7)
			stage.Position = UDim2.fromOffset(8, 8)
			stage.Size = UDim2.fromOffset(50, 50)
			PanelKit.Picture(stage, request.Id, 44, UDim2.fromOffset(3, 3), "panen")
			local who = PanelKit.Text(row, name, 15, UITheme.Ink, UITheme.Bold)
			who.Position = UDim2.fromOffset(68, 13)
			who.Size = UDim2.fromOffset(inner - 170, 19)
			local have = RequestConfig.HaveCount(profile, request)
			local line = PanelKit.Text(row, if helped then "Sudah kamu bantu" else tostring(request.Qty) .. " " .. RequestConfig.ItemName(request) .. ", kamu punya " .. tostring(have), 14, if helped then UITheme.Green else UITheme.Muted)
			line.Position = UDim2.fromOffset(68, 33)
			line.Size = UDim2.fromOffset(inner - 170, 18)
			if not helped then
				PanelKit.Coin(row, "+" .. tostring(RequestConfig.Reward(request)), 15, UDim2.fromOffset(inner - 92, 22), 84)
			end
			y += 74
		end
	end
	PanelKit.Fit(window, y - 8)
end

return OrderPanel
