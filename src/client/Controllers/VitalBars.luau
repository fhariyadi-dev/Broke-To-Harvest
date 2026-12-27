--!strict
-- StarterPlayerScripts/Controllers/VitalBars.luau
-- Empat bilah kebutuhan tubuh (kesehatan, energi, makan, minum). Dipakai di pojok kanan atas layar dan di jendela Tas.
-- Nilainya dibaca langsung dari Attribute pemain yang dikirim EnergyService, jadi selalu sama di kedua tempat.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))

local VitalBars = {}

local localPlayer = Players.LocalPlayer

local VITALS = {
	{ Key = "VitalHealth", Name = "Kesehatan", Icon = "hati", Picture = "Hati", Color = Color3.fromRGB(178, 92, 78) },
	{ Key = "VitalEnergy", Name = "Energi", Icon = "petir", Picture = "Petir", Color = Color3.fromRGB(190, 154, 82) },
	{ Key = "VitalHunger", Name = "Makan", Icon = "mangkuk", Picture = "Mangkuk", Color = Color3.fromRGB(166, 120, 78) },
	{ Key = "VitalThirst", Name = "Minum", Icon = "tetes", Picture = "Tetes", Color = Color3.fromRGB(96, 142, 158) },
}
local LOW = 25

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

-- Bilah mengisi `host` dalam kisi 2 x 2. `slim` = versi ringkas untuk layar utama; selain itu versi jendela dengan nama.
function VitalBars.Fill(host: GuiObject, slim: boolean, gap: number, short: boolean?)
	local links: { RBXScriptConnection } = {}
	for index, vital in ipairs(VITALS) do
		local col, row = (index - 1) % 2, (index - 1) // 2
		local cell = Instance.new("Frame")
		cell.Name = vital.Name
		cell.BackgroundTransparency = 1
		cell.Size = UDim2.new(0.5, -gap / 2, 0.5, -gap / 2)
		cell.Position = UDim2.new(col * 0.5, col * gap / 2, row * 0.5, row * gap / 2)
		cell.Parent = host

		local iconBox = Instance.new("Frame")
		iconBox.BackgroundTransparency = 1
		iconBox.Size = UDim2.new(0, if slim then 21 else 22, 1, 0)
		iconBox.Parent = cell
		ItemIcons.Put(iconBox, vital.Picture, if slim then 21 else 22, vital.Icon, vital.Color)

		local value = Instance.new("TextLabel")
		value.BackgroundTransparency = 1
		value.Font = UITheme.Bold
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.TextColor3 = UITheme.Ink
		value.Parent = cell

		local track = Instance.new("Frame")
		track.BorderSizePixel = 0
		track.BackgroundColor3 = Color3.fromRGB(221, 224, 212)
		track.Parent = cell
		corner(track, 4)
		if slim then
			value.TextSize = 13
			value.Size = UDim2.new(0, 24, 1, 0)
			value.Position = UDim2.new(1, -24, 0, 0)
			track.AnchorPoint = Vector2.new(0, 0.5)
			track.Position = UDim2.new(0, 26, 0.5, 0)
			track.Size = UDim2.new(1, -54, 0, 7)
		else
			value.TextSize = 13
			value.Size = UDim2.new(0, 34, 0, 18)
			value.Position = UDim2.new(1, -34, 0, 0)
			local title = Instance.new("TextLabel")
			title.BackgroundTransparency = 1
			title.Font = UITheme.Medium
			title.TextSize = 13
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextTruncate = Enum.TextTruncate.AtEnd
			title.TextColor3 = UITheme.Muted
			title.Text = if short and vital.Name == "Kesehatan" then "Sehat" else vital.Name
			title.Size = UDim2.new(1, -52, 0, 18)
			title.Position = UDim2.fromOffset(25, 0)
			title.Parent = cell
			track.Position = UDim2.new(0, 25, 0, 22)
			track.Size = UDim2.new(1, -25, 0, 6)
		end

		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = vital.Color
		fill.Size = UDim2.fromScale(1, 1)
		fill.Parent = track
		corner(fill, 4)

		local function show(animate: boolean)
			local amount = math.clamp(tonumber(localPlayer:GetAttribute(vital.Key)) or 100, 0, 100)
			value.Text = tostring(amount)
			value.TextColor3 = if amount <= LOW then UITheme.Danger else UITheme.Ink
			local goal = UDim2.fromScale(amount / 100, 1)
			if animate then
				TweenService:Create(fill, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = goal }):Play()
			else
				fill.Size = goal
			end
		end
		show(false)
		table.insert(links, localPlayer:GetAttributeChangedSignal(vital.Key):Connect(function()
			show(true)
		end))
	end
	host.Destroying:Connect(function()
		for _, link in ipairs(links) do
			link:Disconnect()
		end
	end)
end

return VitalBars
