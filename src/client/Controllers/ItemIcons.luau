--!strict
-- StarterPlayerScripts/Controllers/ItemIcons.luau
-- IKON BARANG BERGAMBAR: satu lembar berisi 36 gambar (dirender dari model 3D, disimpan di modul IkonTas<n>) dilukis
-- sekali ke EditableImage, lalu tiap kotak tas memotong bagiannya sendiri. Bila perangkat tidak mengizinkan,
-- yang tampil ikon garis sederhana dari UITheme.

local AssetService = game:GetService("AssetService")

local UITheme = require(script.Parent:WaitForChild("UITheme"))

local ItemIcons = {}

local sheet: any = nil -- EditableImage, atau false bila tidak bisa dibuat
local painting = false
local cells: { [string]: Vector2 } = {}
local cellSize = 84
local waiting: { { Holder: Instance, Name: string } } = {}

local B64 = table.create(256, 0)
for i = 1, 64 do
	B64[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i) + 1] = i - 1
end

-- Isi data: terang (Y) ukuran penuh, warna (Cb, Cr) seperempat ukuran, lalu tembus pandang 4 bit per titik
local function paint(): any
	local first: any = require(script.Parent:WaitForChild("IkonTas1") :: any)
	local width: number, height: number = first.Width, first.Height
	local count, cw, ch = width * height, width // 4, height // 4
	local raw = buffer.create(count + cw * ch * 2 + count // 2 + 3)
	local at = 0
	for k = 1, first.FileCount do
		local module: any = require(script.Parent:WaitForChild("IkonTas" .. tostring(k)) :: any)
		for index, text in ipairs(module.Data) do
			for i = 1, #text, 4 do
				local a, b, c, d = string.byte(text, i, i + 3)
				local v = B64[a + 1] * 262144 + B64[b + 1] * 4096 + B64[c + 1] * 64 + B64[d + 1]
				buffer.writeu8(raw, at, v // 65536)
				buffer.writeu8(raw, at + 1, v // 256 % 256)
				buffer.writeu8(raw, at + 2, v % 256)
				at += 3
			end
			if index % 12 == 0 then
				task.wait()
			end
		end
	end
	local pixels = buffer.create(count * 4)
	local cbAt, crAt, alphaAt = count, count + cw * ch, count + cw * ch * 2
	for y = 0, height - 1 do
		local row, crow = y * width, (y // 4) * cw
		for x = 0, width - 1 do
			local lum = buffer.readu8(raw, row + x)
			local c = crow + x // 4
			local cb, cr = buffer.readu8(raw, cbAt + c) - 128, buffer.readu8(raw, crAt + c) - 128
			local pair = buffer.readu8(raw, alphaAt + (row + x) // 2)
			local p = (row + x) * 4
			buffer.writeu8(pixels, p, math.clamp(lum + 1.402 * cr, 0, 255))
			buffer.writeu8(pixels, p + 1, math.clamp(lum - 0.344 * cb - 0.714 * cr, 0, 255))
			buffer.writeu8(pixels, p + 2, math.clamp(lum + 1.772 * cb, 0, 255))
			buffer.writeu8(pixels, p + 3, (if x % 2 == 0 then pair // 16 else pair % 16) * 17)
		end
		if y % 24 == 23 then
			task.wait()
		end
	end
	local size = Vector2.new(width, height)
	local canvas: any = (AssetService :: any):CreateEditableImage({ Size = size })
	if not canvas then
		error("jatah EditableImage habis")
	end
	canvas:WritePixelsBuffer(Vector2.zero, size, pixels)
	cellSize = first.Cell
	for index, name in ipairs(first.Names) do
		cells[name] = Vector2.new((index - 1) % (width // cellSize), (index - 1) // (width // cellSize)) * cellSize
	end
	return canvas
end

local function fill(holder: Instance, name: string)
	local cell = cells[name]
	if not sheet or not cell or not holder.Parent then
		return
	end
	holder:ClearAllChildren()
	local picture = Instance.new("ImageLabel")
	picture.Name = "Gambar"
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.ScaleType = Enum.ScaleType.Fit;
	(picture :: any).ImageContent = (Content :: any).fromObject(sheet)
	picture.ImageRectOffset = cell
	picture.ImageRectSize = Vector2.new(cellSize, cellSize)
	picture.Parent = holder
end

function ItemIcons.Preload()
	if sheet ~= nil or painting then
		return
	end
	painting = true
	task.spawn(function()
		local ok, result = pcall(paint)
		sheet = if ok then result else false
		painting = false
		if not ok then
			warn("[ItemIcons] Gambar ikon tidak bisa ditampilkan: " .. tostring(result))
		end
		for _, item in ipairs(waiting) do
			fill(item.Holder, item.Name)
		end
		table.clear(waiting)
	end)
end

-- Pasang ikon barang di tengah wadah. `shape` & `color` = ikon garis pengganti selama gambarnya belum siap.
function ItemIcons.Put(parent: Instance, name: string, size: number, shape: string, color: Color3): Frame
	local old = parent:FindFirstChild("IkonBarang")
	if old then
		old:Destroy()
	end
	local holder = Instance.new("Frame")
	holder.Name = "IkonBarang"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	if sheet and cells[name] then
		fill(holder, name)
	else
		UITheme.Icon(holder, shape, math.floor(size * 0.6), color)
		if sheet == nil then
			table.insert(waiting, { Holder = holder, Name = name })
			ItemIcons.Preload()
		end
	end
	return holder
end

return ItemIcons
