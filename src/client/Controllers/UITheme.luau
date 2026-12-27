--!strict
-- StarterPlayerScripts/Controllers/UITheme.luau
-- Satu sumber gaya untuk seluruh tampilan: warna, huruf, ikon garis, dan pembersih teks.
-- Ikon digambar dari Frame biasa, jadi tidak butuh aset gambar maupun emoji.

local UITheme = {}

UITheme.Font = Enum.Font.BuilderSans
UITheme.Medium = Enum.Font.BuilderSansMedium
UITheme.Bold = Enum.Font.BuilderSansBold

UITheme.Window = Color3.fromRGB(236, 237, 228)
UITheme.Card = Color3.fromRGB(249, 249, 244)
UITheme.Line = Color3.fromRGB(207, 210, 196)
UITheme.Ink = Color3.fromRGB(40, 47, 40)
UITheme.Muted = Color3.fromRGB(101, 109, 97)
UITheme.Green = Color3.fromRGB(78, 116, 72)
UITheme.Wood = Color3.fromRGB(128, 98, 64)
UITheme.Danger = Color3.fromRGB(158, 78, 62)
UITheme.Panel = Color3.fromRGB(29, 36, 30)
UITheme.OnDark = Color3.fromRGB(238, 240, 231)

-- Buang emoji & spasi sisanya. Tanda baca biasa seperti • dan ✓ tetap ada.
function UITheme.Clean(raw: any): string
	local out: { string } = {}
	local ok = pcall(function()
		for _, code in utf8.codes(tostring(raw)) do
			local isEmoji = code >= 0x1F000
				or (code >= 0x2600 and code <= 0x27BF and code ~= 0x2713)
				or (code >= 0x2B00 and code <= 0x2BFF)
				or (code >= 0x2300 and code <= 0x23FF)
				or code == 0xFE0F
				or code == 0x200D
			if not isEmoji then
				table.insert(out, utf8.char(code))
			end
		end
	end)
	local text = if ok then table.concat(out) else tostring(raw)
	text = string.gsub(text, "  +", " ")
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	return text
end

-- Bentuk ikon pada kisi 24 x 24: { x, y, lebar, tinggi, sudut membulat, putaran, garis? }
-- Angka ke-7 = tebal garis bila hanya tepinya yang digambar.
type Shape = { number }
local SHAPES: { [string]: { Shape } } = {
	siram = { { 5, 9, 11, 10, 2, 0 }, { 15, 10, 7, 2, 1, -35 }, { 20, 6, 2, 5, 1, -35 }, { 2, 10, 5, 6, 3, 0, 2 }, { 8, 5, 5, 2, 1, 0 }, { 8, 5, 2, 5, 1, 0 } },
	cangkul = { { 12, 3, 2, 20, 1, 32 }, { 13, 2, 9, 3, 1, 32 }, { 18, 5, 4, 7, 1, 18 } },
	bibit = { { 11, 11, 2, 10, 1, 0 }, { 4, 6, 8, 5, 3, 28 }, { 12, 4, 8, 5, 3, -28 }, { 6, 20, 12, 2, 1, 0 } },
	obat = { { 9, 2, 6, 3, 1, 0 }, { 10, 5, 4, 4, 0, 0 }, { 6, 9, 12, 13, 3, 0, 2 }, { 8, 15, 8, 5, 1, 0 } },
	panen = { { 3, 10, 18, 3, 1, 0 }, { 5, 13, 14, 8, 2, 0, 2 }, { 7, 3, 10, 14, 5, 0, 2 }, { 11, 14, 2, 6, 0, 0 } },
	tas = { { 5, 7, 14, 15, 4, 0, 2 }, { 9, 2, 6, 6, 3, 0, 2 }, { 8, 14, 8, 5, 1, 0 } },
	lepas = { { 5, 11, 14, 2, 1, 45 }, { 5, 11, 14, 2, 1, -45 } },
	tutup = { { 5, 11, 14, 2, 1, 45 }, { 5, 11, 14, 2, 1, -45 } },
	ikan = { { 2, 8, 15, 9, 4.5, 0 }, { 15, 7.5, 7, 3, 1, -38 }, { 15, 14.5, 7, 3, 1, 38 }, { 8, 5, 5, 4, 2, 0 } },
	buah = { { 5, 8, 14, 13, 7, 0 }, { 11, 3, 2, 6, 1, 0 }, { 12, 4, 6, 3, 1, -20 } },
	tongkol = { { 8, 3, 8, 17, 4, 0 }, { 5, 11, 4, 10, 2, -18 }, { 15, 11, 4, 10, 2, 18 } },
	bulir = { { 11, 5, 2, 17, 1, 0 }, { 6, 4, 5, 3, 1, 40 }, { 13, 4, 5, 3, 1, -40 }, { 6, 9, 5, 3, 1, 40 }, { 13, 9, 5, 3, 1, -40 } },
	karung = { { 5, 7, 14, 15, 4, 0 }, { 8, 2, 8, 4, 1, 0 } },
	minum = { { 7, 6, 10, 16, 2, 0, 2 }, { 9, 12, 6, 8, 1, 0 }, { 13, 1, 2, 7, 1, 20 } },
	gembok = { { 5, 11, 14, 10, 2, 0 }, { 8, 3, 8, 11, 4, 0, 2 } },
	sarung = { { 7, 9, 10, 11, 3, 0 }, { 7, 3, 2, 9, 1, 0 }, { 11, 2, 2, 9, 1, 0 }, { 15, 3, 2, 9, 1, 0 }, { 3, 11, 6, 3, 1, 35 } },
	kotak = { { 4, 6, 16, 14, 2, 0, 2 }, { 4, 11, 16, 2, 0, 0 } },
	kamera = { { 3, 7, 18, 13, 3, 0, 2 }, { 9, 4, 6, 3, 1, 0 }, { 9, 10, 6, 6, 3, 0, 2 } },
	hati = { { 3, 5, 10, 10, 5, 0 }, { 11, 5, 10, 10, 5, 0 }, { 6.8, 6.6, 10.4, 10.4, 1.5, 45 } },
	petir = { { 9, 1.5, 4, 12.5, 1, 28 }, { 11, 10.5, 4, 12.5, 1, 28 }, { 7, 10.2, 10, 3.6, 1, -12 } },
	mangkuk = { { 3, 10, 18, 3, 1, 0 }, { 5, 11, 14, 9, 5, 0 }, { 9, 3, 2, 5, 1, 0 }, { 13, 3, 2, 5, 1, 0 } },
	tetes = { { 5.5, 8.5, 13, 13, 6.5, 0 }, { 7.6, 5.6, 8.8, 8.8, 1, 45 } },
	lencana = { { 6, 3, 12, 12, 6, 0, 2 }, { 7, 14, 3, 8, 0, 15 }, { 14, 14, 3, 8, 0, -15 } },
}

function UITheme.Icon(parent: Instance, name: string, size: number, color: Color3): Frame
	local host = Instance.new("Frame")
	host.Name = "Ikon"
	host.Size = UDim2.fromOffset(size, size)
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.Position = UDim2.fromScale(0.5, 0.5)
	host.BackgroundTransparency = 1
	host.Parent = parent
	local k = size / 24
	for _, s in ipairs(SHAPES[name] or SHAPES.kotak) do
		local part = Instance.new("Frame")
		local inset = if s[7] then s[7] / 2 else 0
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position = UDim2.fromOffset((s[1] + s[3] / 2) * k, (s[2] + s[4] / 2) * k)
		part.Size = UDim2.fromOffset((s[3] - inset * 2) * k, (s[4] - inset * 2) * k)
		part.Rotation = s[6]
		part.BackgroundColor3 = color
		part.BorderSizePixel = 0
		part.BackgroundTransparency = if s[7] then 1 else 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, s[5] * k)
		corner.Parent = part
		if s[7] then
			local stroke = Instance.new("UIStroke")
			stroke.Color = color
			stroke.Thickness = math.max(1, s[7] * k * 0.8)
			stroke.Parent = part
		end
		part.Parent = host
	end
	return host
end

-- Ganti ikon di sebuah wadah (dipakai kotak detail tas)
function UITheme.SetIcon(parent: Instance, name: string, size: number, color: Color3)
	local old = parent:FindFirstChild("Ikon")
	if old then
		old:Destroy()
	end
	UITheme.Icon(parent, name, size, color)
end

local CROP_SHAPES: { [string]: string } = { Tomat = "buah", Kubis = "buah", Stroberi = "buah", Cabai = "tongkol", Jagung = "tongkol", Padi = "bulir" }
function UITheme.CropIcon(cropId: string): string
	return CROP_SHAPES[cropId] or "buah"
end

local ITEM_SHAPES: { [string]: string } = { PupukOrganik = "karung", PestisidaNabati = "obat", Bakterisida = "obat", Fungisida = "obat" }
function UITheme.ItemIcon(itemId: string): string
	return ITEM_SHAPES[itemId] or "minum"
end

return UITheme
