--!strict
-- ReplicatedFirst/SceneScreen.luau
-- Layar penuh bergambar, dipakai bersama oleh layar muat awal (LoadingScreen) & layar perpindahan dunia (UIController).
-- Gambarnya disimpan di modul Adegan<Nama><n> lalu dilukis ke EditableImage, jadi tidak perlu mengunggah aset.
-- Bila perangkat tidak mengizinkan EditableImage, yang tampil latar warna polos dengan teks yang sama.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local SceneScreen = {}

export type Screen = {
	SetProgress: (ratio: number, status: string?) -> (),
	SetNote: (note: string) -> (),
	Close: (seconds: number?) -> (),
	IsOpen: () -> boolean,
}
export type Options = {
	Name: string,
	Scene: string,
	Title: string,
	Subtitle: string,
	Note: string?,
	Order: number,
	FadeIn: number?,
}

local NIGHT = Color3.fromRGB(18, 24, 19)
local TEXT = Color3.fromRGB(244, 243, 232)
local SOFT = Color3.fromRGB(206, 210, 194)
local LINE = Color3.fromRGB(150, 182, 122)

local B64 = table.create(256, 0)
for i = 1, 64 do
	B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
end

local painted: { [string]: any } = {} -- nama adegan -> EditableImage, atau false bila tidak bisa dibuat

-- Data gambar: Y (terang) ukuran penuh, lalu Cb & Cr (warna) seperempat ukuran
local function paint(scene: string): any
	if painted[scene] ~= nil then
		return painted[scene]
	end
	local ok, image = pcall(function(): any
		local first: any = require(script.Parent:WaitForChild("Adegan" .. scene .. "1", 8) :: any)
		local width: number, height: number = first.Width, first.Height
		local cw = width // 4
		local count = width * height
		local raw = buffer.create(count + cw * (height // 4) * 2 + 3)
		local at = 0
		for k = 1, first.FileCount do
			local module: any = if k == 1 then first else require(script.Parent:WaitForChild("Adegan" .. scene .. tostring(k), 8) :: any)
			for index, text in ipairs(module.Data) do
				for i = 1, #text, 4 do
					local a, b, c, d = string.byte(text, i, i + 3)
					local v = B64[a + 1] * 262144 + B64[b + 1] * 4096 + B64[c + 1] * 64 + B64[d + 1]
					buffer.writeu8(raw, at, v // 65536)
					buffer.writeu8(raw, at + 1, v // 256 % 256)
					buffer.writeu8(raw, at + 2, v % 256)
					at += 3
				end
				if index % 40 == 0 then
					task.wait()
				end
			end
		end
		local pixels = buffer.create(count * 4)
		local cbAt, crAt = count, count + cw * (height // 4)
		for y = 0, height - 1 do
			local row, crow = y * width, (y // 4) * cw
			for x = 0, width - 1 do
				local lum = buffer.readu8(raw, row + x)
				local c = crow + x // 4
				local cb, cr = buffer.readu8(raw, cbAt + c) - 128, buffer.readu8(raw, crAt + c) - 128
				local p = (row + x) * 4
				buffer.writeu8(pixels, p, math.clamp(lum + 1.402 * cr, 0, 255))
				buffer.writeu8(pixels, p + 1, math.clamp(lum - 0.344 * cb - 0.714 * cr, 0, 255))
				buffer.writeu8(pixels, p + 2, math.clamp(lum + 1.772 * cb, 0, 255))
				buffer.writeu8(pixels, p + 3, 255)
			end
			if y % 90 == 89 then
				task.wait()
			end
		end
		local size = Vector2.new(width, height)
		local canvas: any = (AssetService :: any):CreateEditableImage({ Size = size })
		if not canvas then
			error("jatah EditableImage habis")
		end
		canvas:WritePixelsBuffer(Vector2.zero, size, pixels)
		return canvas
	end)
	if not ok then
		warn("[SceneScreen] Gambar " .. scene .. " tidak bisa ditampilkan: " .. tostring(image))
	end
	painted[scene] = if ok then image else false
	return painted[scene]
end

-- Siapkan gambar lebih awal supaya layarnya muncul tanpa jeda
function SceneScreen.Preload(scene: string)
	task.spawn(paint, scene)
end

local function label(parent: Instance, content: string, size: number, color: Color3, font: Enum.Font, order: number): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.new(1, 0, 0, 0)
	lbl.AutomaticSize = Enum.AutomaticSize.Y
	lbl.Font = font
	lbl.TextSize = size
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = color
	lbl.Text = content
	lbl.LayoutOrder = order
	lbl.ZIndex = 4
	lbl.Parent = parent
	return lbl
end

function SceneScreen.Open(options: Options): Screen
	local gui = Instance.new("ScreenGui")
	gui.Name = options.Name
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = options.Order
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- CanvasGroup membuat seluruh layar memudar bersama-sama
	local root = Instance.new("CanvasGroup")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = NIGHT
	root.BorderSizePixel = 0
	root.Active = true -- klik tidak tembus ke tombol di belakangnya
	root.Parent = gui

	local picture = Instance.new("ImageLabel")
	picture.Name = "Gambar"
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(1.02, 1.02)
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Crop
	picture.ImageTransparency = 1
	picture.ZIndex = 1
	picture.Parent = root

	-- Bagian bawah digelapkan supaya teks terbaca
	local shade = Instance.new("Frame")
	shade.Name = "Bayang"
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromScale(0, 1)
	shade.Size = UDim2.fromScale(1, 0.72)
	shade.BackgroundColor3 = NIGHT
	shade.BorderSizePixel = 0
	shade.ZIndex = 2
	shade.Parent = root
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.55, 0.45),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	fade.Parent = shade

	local block = Instance.new("Frame")
	block.AnchorPoint = Vector2.new(0, 1)
	block.Position = UDim2.new(0.06, 0, 1, -44)
	block.Size = UDim2.new(0.88, 0, 0, 0)
	block.AutomaticSize = Enum.AutomaticSize.Y
	block.BackgroundTransparency = 1
	block.ZIndex = 3
	block.Parent = root
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = block

	label(block, options.Title, 46, TEXT, Enum.Font.BuilderSansBold, 1)
	label(block, options.Subtitle, 19, SOFT, Enum.Font.BuilderSans, 2)

	local gap = Instance.new("Frame")
	gap.Size = UDim2.new(1, 0, 0, 14)
	gap.BackgroundTransparency = 1
	gap.LayoutOrder = 3
	gap.Parent = block

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, 0, 0, 3)
	track.BackgroundColor3 = TEXT
	track.BackgroundTransparency = 0.78
	track.BorderSizePixel = 0
	track.LayoutOrder = 4
	track.ZIndex = 4
	track.Parent = block
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = LINE
	fill.BorderSizePixel = 0
	fill.ZIndex = 5
	fill.Parent = track

	local foot = Instance.new("Frame")
	foot.Size = UDim2.new(1, 0, 0, 24)
	foot.BackgroundTransparency = 1
	foot.LayoutOrder = 5
	foot.Parent = block
	local note = label(foot, options.Note or "", 15, SOFT, Enum.Font.BuilderSans, 1)
	note.AutomaticSize = Enum.AutomaticSize.None
	note.Size = UDim2.new(0.66, 0, 1, 0)
	note.TextTruncate = Enum.TextTruncate.AtEnd
	note.TextWrapped = false
	local status = label(foot, "", 15, TEXT, Enum.Font.BuilderSans, 2)
	status.AutomaticSize = Enum.AutomaticSize.None
	status.Size = UDim2.new(0.32, 0, 1, 0)
	status.Position = UDim2.fromScale(0.68, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right
	status.TextWrapped = false

	-- Huruf mengecil di layar HP
	local scale = Instance.new("UIScale")
	scale.Parent = block
	local function fit()
		local screen = gui.AbsoluteSize
		if screen.Y > 0 then
			scale.Scale = math.clamp(math.min(screen.X / 1000, screen.Y / 560), 0.62, 1.25)
			block.Size = UDim2.new(0.88 / scale.Scale, 0, 0, 0)
		end
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local open = true
	if options.FadeIn and options.FadeIn > 0 then
		root.GroupTransparency = 1
		TweenService:Create(root, TweenInfo.new(options.FadeIn), { GroupTransparency = 0 }):Play()
	end
	task.spawn(function()
		local image = paint(options.Scene)
		if image and open and picture.Parent then
			(picture :: any).ImageContent = (Content :: any).fromObject(image)
			TweenService:Create(picture, TweenInfo.new(0.5), { ImageTransparency = 0 }):Play()
			-- Mendekat sangat pelan supaya gambarnya terasa hidup
			TweenService:Create(picture, TweenInfo.new(26, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1.09, 1.09) }):Play()
		end
	end)

	local shown = 0
	local screen = {} :: any
	function screen.SetProgress(ratio: number, text: string?)
		if not open then
			return
		end
		if text then
			status.Text = text
		end
		local target = math.clamp(ratio, 0, 1)
		if target > shown then -- garisnya tidak pernah mundur
			shown = target
			TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(target, 1) }):Play()
		end
	end
	function screen.SetNote(content: string)
		note.Text = content
	end
	function screen.IsOpen(): boolean
		return open
	end
	function screen.Close(seconds: number?)
		if not open then
			return
		end
		open = false
		local tween = TweenService:Create(root, TweenInfo.new(seconds or 0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { GroupTransparency = 1 })
		tween:Play()
		tween.Completed:Wait()
		gui:Destroy()
		local image = painted[options.Scene]
		if image then
			image:Destroy() -- lepaskan memori gambar
		end
		painted[options.Scene] = nil
	end
	return screen
end

return SceneScreen
