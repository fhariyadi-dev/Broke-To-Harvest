--!strict
-- StarterPlayerScripts/Controllers/PanelKit.luau
-- Potongan tampilan yang dipakai bersama oleh layar utama, menu, toko, dapur, dan cerita warga: teks, kotak, gambar,
-- tombol, keping koin, dan jendela. Tirai & tombol tutupnya dipinjam dari UIController (kit).

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local ItemIcons = require(script.Parent:WaitForChild("ItemIcons"))

local PanelKit = {}

export type Hooks = {
	BeginModal: (boolean) -> Frame,
	CloseButton: (Instance) -> TextButton,
	Close: () -> (),
	Corner: (Instance, number) -> (),
	Stroke: (Instance, Color3, number?) -> (),
	Feel: (GuiButton, GuiObject?, number?) -> (),
	Click: () -> (),
	Fire: (string, ...any) -> (),
}
export type Window = { Win: GuiObject, Header: Frame, Body: ScrollingFrame, Width: number, Height: number, Money: TextLabel? }

local hooks: Hooks

-- Warna alas gambar: lembut, satu keluarga, supaya gambarnya yang menonjol
PanelKit.Tints = {
	Green = Color3.fromRGB(221, 231, 212),
	Sand = Color3.fromRGB(238, 229, 208),
	Blue = Color3.fromRGB(214, 226, 229),
	Clay = Color3.fromRGB(238, 219, 207),
	Grey = Color3.fromRGB(228, 230, 222),
}

function PanelKit.Init(kit: Hooks)
	hooks = kit
end

function PanelKit.Hooks(): Hooks
	return hooks
end

function PanelKit.Text(parent: Instance, content: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = font or UITheme.Font
	lbl.TextSize = size
	lbl.TextColor3 = color
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = UITheme.Clean(content)
	lbl.Parent = parent
	return lbl
end

function PanelKit.Box(parent: Instance, color: Color3, radius: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	hooks.Corner(f, radius)
	return f
end

-- Gambar di dalam kotak tak terlihat; `at` = pojok kiri atas
function PanelKit.Picture(parent: Instance, name: string, size: number, at: UDim2, shape: string?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Gambar" .. name
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.Position = at
	holder.Parent = parent
	ItemIcons.Put(holder, name, size, shape or "kotak", UITheme.Muted)
	return holder
end

-- Tombol: "utama" hijau, "kedua" krem bergaris, "kayu" cokelat, "mati" abu-abu & tidak bisa ditekan
function PanelKit.Button(parent: Instance, content: string, look: string, onClick: (() -> ())?): TextButton
	local btn = Instance.new("TextButton")
	btn.BorderSizePixel = 0
	btn.Font = UITheme.Bold
	btn.TextSize = 14
	btn.Text = UITheme.Clean(content)
	btn.AutoButtonColor = false
	if look == "utama" then
		btn.BackgroundColor3, btn.TextColor3 = UITheme.Green, UITheme.Card
	elseif look == "kayu" then
		btn.BackgroundColor3, btn.TextColor3 = UITheme.Wood, UITheme.Card
	elseif look == "kedua" then
		btn.BackgroundColor3, btn.TextColor3 = UITheme.Window, UITheme.Ink
	else
		btn.BackgroundColor3, btn.TextColor3 = Color3.fromRGB(222, 224, 214), Color3.fromRGB(134, 140, 128)
	end
	btn.Parent = parent
	hooks.Corner(btn, 8)
	if look ~= "mati" and onClick then
		hooks.Feel(btn)
		btn.MouseButton1Click:Connect(function()
			hooks.Click()
			onClick()
		end)
	end
	return btn
end

function PanelKit.Coin(parent: Instance, amount: string, size: number, at: UDim2, width: number): TextLabel
	PanelKit.Picture(parent, "Koin", size + 6, at, "karung")
	local lbl = PanelKit.Text(parent, amount, size, UITheme.Wood, UITheme.Bold)
	lbl.Position = at + UDim2.fromOffset(size + 10, 0)
	lbl.Size = UDim2.fromOffset(width - size - 10, size + 6)
	return lbl
end

-- Jendela dengan judul, dompet (bila `money` diisi), dan badan yang bisa digulir. Tinggi isi diatur lewat PanelKit.Fit.
function PanelKit.Window(title: string, subtitle: string, wide: number, tall: number, money: number?): Window
	local stage = hooks.BeginModal(true)
	local camera = Workspace.CurrentCamera
	local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	local width = math.clamp(math.floor(vp.X - 24), 300, wide)
	local height = math.clamp(math.floor(vp.Y - (if vp.Y < 520 then 52 else 84)), 240, tall)

	local win = Instance.new("TextButton") -- tombol kosong supaya klik di dalam jendela tidak menutupnya
	win.Name = "Jendela"
	win.AutoButtonColor = false
	win.Text = ""
	win.Size = UDim2.fromOffset(width, height)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.BackgroundColor3 = UITheme.Window
	win.BorderSizePixel = 0
	win.Parent = stage
	hooks.Corner(win, 8)
	local grow = Instance.new("UIScale")
	grow.Scale = 0.965
	grow.Parent = win
	TweenService:Create(grow, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 58)
	header.Parent = win
	local side = if money then 172 else 70
	local heading = PanelKit.Text(header, title, 22, UITheme.Ink, UITheme.Bold)
	heading.Position = UDim2.fromOffset(18, 9)
	heading.Size = UDim2.new(1, -(side + 18), 0, 24)
	local sub = PanelKit.Text(header, subtitle, 14, UITheme.Muted)
	sub.Position = UDim2.fromOffset(18, 33)
	sub.Size = UDim2.new(1, -(side + 18), 0, 17)
	local moneyLbl: TextLabel? = nil
	if money then
		local purse = PanelKit.Box(header, UITheme.Card, 8)
		purse.AnchorPoint = Vector2.new(1, 0.5)
		purse.Position = UDim2.new(1, -60, 0.5, 0)
		purse.Size = UDim2.fromOffset(104, 34)
		moneyLbl = PanelKit.Coin(purse, tostring(money), 16, UDim2.fromOffset(8, 6), 92)
	end
	hooks.CloseButton(header).Position = UDim2.new(1, -12, 0.5, 0)

	local body = Instance.new("ScrollingFrame")
	body.Name = "Isi"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 58)
	body.Size = UDim2.new(1, -24, 1, -70)
	body.ScrollBarThickness = 4
	body.ScrollBarImageColor3 = UITheme.Muted
	body.CanvasSize = UDim2.fromOffset(0, 0)
	body.Parent = win
	return { Win = win, Header = header, Body = body, Width = width, Height = height, Money = moneyLbl }
end

-- Tinggi isi sudah diketahui: atur gulirannya, dan pendekkan jendela bila isinya sedikit
function PanelKit.Fit(window: Window, contentHeight: number)
	window.Body.CanvasSize = UDim2.fromOffset(0, contentHeight + 6)
	local wanted = contentHeight + 76
	if wanted < window.Height then
		window.Win.Size = UDim2.fromOffset(window.Width, math.max(170, wanted))
	else
		window.Win.Size = UDim2.fromOffset(window.Width, window.Height)
	end
end

-- Bagi lebar menjadi kolom: jumlah kolom & lebar tiap kartu
function PanelKit.Columns(width: number, least: number, gap: number): (number, number)
	local count = math.max(1, math.floor((width + gap) / (least + gap)))
	return count, math.floor((width - gap * (count - 1)) / count)
end

return PanelKit
