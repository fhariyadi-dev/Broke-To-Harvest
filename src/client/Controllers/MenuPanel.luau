--!strict
-- StarterPlayerScripts/Controllers/MenuPanel.luau
-- MENU UTAMA BERGAMBAR: tiap kegiatan punya gambar besar supaya bisa dikenali tanpa membaca.

local UITheme = require(script.Parent:WaitForChild("UITheme"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))

local MenuPanel = {}

export type Item = { Key: string, Title: string, Note: string, Picture: string, Tint: string }

local GROUPS: { { Name: string, Items: { Item } } } = {
	{ Name = "Kegiatan", Items = {
		{ Key = "Tas", Title = "Tas", Note = "Barang & bekal", Picture = "Tas", Tint = "Sand" },
		{ Key = "Peta", Title = "Peta Desa", Note = "Lihat lokasi", Picture = "Peta", Tint = "Green" },
		{ Key = "Cerita", Title = "Cerita Warga", Note = "Bantu tetangga", Picture = "Cerita", Tint = "Clay" },
		{ Key = "Pesanan", Title = "Pesanan", Note = "Kirim hasil tani", Picture = "Pesanan", Tint = "Green" },
		{ Key = "Sepeda", Title = "Sepeda", Note = "Panggil sepeda", Picture = "Sepeda", Tint = "Blue" },
		{ Key = "Gubuk", Title = "Pulang", Note = "Kembali ke gubuk", Picture = "Gubuk", Tint = "Sand" },
	} },
	{ Name = "Belajar", Items = {
		{ Key = "Jurnal", Title = "Jurnal Tani", Note = "Catatan kebunmu", Picture = "Jurnal", Tint = "Sand" },
		{ Key = "Kitab", Title = "Kitab Tani", Note = "Cara bertani", Picture = "Kitab", Tint = "Green" },
		{ Key = "Resep", Title = "Resep", Note = "Masakan desa", Picture = "Masak", Tint = "Clay" },
		{ Key = "Koleksi", Title = "Koleksi", Note = "Ikan & tanaman", Picture = "Koleksi", Tint = "Blue" },
		{ Key = "Lencana", Title = "Lencana", Note = "Hadiah & target", Picture = "Lencana", Tint = "Sand" },
		{ Key = "Sertifikat", Title = "Sertifikat", Note = "Piagam PKM", Picture = "Sertifikat", Tint = "Green" },
	} },
	{ Name = "Bantuan", Items = {
		{ Key = "Panah", Title = "Panah Arah", Note = "Tunjukkan jalan", Picture = "Kompas", Tint = "Sand" },
		{ Key = "Foto", Title = "Mode Foto", Note = "Kartu pos desa", Picture = "Kamera", Tint = "Blue" },
		{ Key = "Pengaturan", Title = "Pengaturan", Note = "Suara & grafis", Picture = "Pengaturan", Tint = "Grey" },
	} },
}

function MenuPanel.Open(onPick: (string) -> ())
	local window = PanelKit.Window("Menu", "Pilih kegiatan", 780, 580)
	local gap = 10
	local inner = window.Width - 24 - 8
	local compact = window.Height < 420 or inner < 520
	local columns, tileW = PanelKit.Columns(inner, if compact then 104 else 116, gap)
	local tileH = if compact then 112 else 132
	local pictureSize = if compact then 56 else 72
	local y = 0
	for _, group in ipairs(GROUPS) do
		local title = PanelKit.Text(window.Body, group.Name, 14, UITheme.Muted, UITheme.Bold)
		title.Position = UDim2.fromOffset(6, y)
		title.Size = UDim2.fromOffset(inner - 12, 20)
		y += 25
		for index, item in ipairs(group.Items) do
			local col, row = (index - 1) % columns, (index - 1) // columns
			local tile = PanelKit.Button(window.Body, "", "kedua", function()
				onPick(item.Key)
			end)
			tile.Name = item.Key
			tile.BackgroundColor3 = UITheme.Card
			tile.Position = UDim2.fromOffset(col * (tileW + gap), y + row * (tileH + gap))
			tile.Size = UDim2.fromOffset(tileW, tileH)
			local stage = PanelKit.Box(tile, (PanelKit.Tints :: any)[item.Tint], 7)
			stage.Position = UDim2.fromOffset(6, 6)
			stage.Size = UDim2.new(1, -12, 0, tileH - 52)
			PanelKit.Picture(stage, item.Picture, pictureSize, UDim2.new(0.5, -pictureSize / 2, 0.5, -pictureSize / 2), "kotak")
			local name = PanelKit.Text(tile, item.Title, 15, UITheme.Ink, UITheme.Bold)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.Position = UDim2.new(0, 4, 1, -43)
			name.Size = UDim2.new(1, -8, 0, 18)
			local note = PanelKit.Text(tile, item.Note, 12, UITheme.Muted)
			note.TextXAlignment = Enum.TextXAlignment.Center
			note.Position = UDim2.new(0, 4, 1, -25)
			note.Size = UDim2.new(1, -8, 0, 16)
		end
		y += math.ceil(#group.Items / columns) * (tileH + gap) + 6
	end
	PanelKit.Fit(window, y - 8)
end

return MenuPanel
