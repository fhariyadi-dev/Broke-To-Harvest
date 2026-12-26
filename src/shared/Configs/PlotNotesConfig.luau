--!strict
-- ReplicatedStorage/Configs/PlotNotesConfig.luau
-- Catatan pengamatan lima petak uji di Kebun Riset. Dibaca lewat papan petak & tercatat di Jurnal Tani.

export type PlotNote = { Id: string, Title: string, Crop: string, Look: string, Why: string }

local PlotNotesConfig = {}

PlotNotesConfig.XP = 10

local Notes: { PlotNote } = {
	{
		Id = "A1",
		Title = "Petak A1",
		Crop = "Jagung Manis",
		Look = "Tanamannya tinggi dan rapat. Di pucuk ada bunga jantan seperti malai, sedangkan rambut di ujung tongkol adalah bagian bunga betina.",
		Why = "Jagung diserbuki angin. Karena itu ia ditanam beberapa baris berdekatan, bukan satu baris panjang, supaya serbuk sarinya sampai ke semua tongkol.",
	},
	{
		Id = "A2",
		Title = "Petak A2",
		Crop = "Kubis Organik",
		Look = "Daun luar melebar, daun dalam menggulung rapat menjadi krop. Tidak ada sisa pestisida di petak ini.",
		Why = "Ulat suka bersembunyi di sela daun kubis. Bila diperiksa rutin, ulat bisa diambil dengan tangan sebelum sempat merusak krop.",
	},
	{
		Id = "B1",
		Title = "Petak B1",
		Crop = "Cabai, Kontrol Hama",
		Look = "Buahnya hijau, lalu jingga, lalu merah. Daun mudanya diperiksa bolak-balik karena kutu biasanya menempel di sisi bawah daun.",
		Why = "Petak kontrol adalah petak pembanding. Tanpa pembanding, kita tidak tahu apakah hama berkurang karena perlakuan atau memang sedang sedikit.",
	},
	{
		Id = "B2",
		Title = "Petak B2",
		Crop = "Stroberi, Mulsa Plastik",
		Look = "Guludannya ditutup lembaran gelap, dan buahnya bersandar di atas lembaran itu, tidak menyentuh tanah.",
		Why = "Mulsa menahan gulma, menjaga tanah tetap lembap, dan membuat buah tetap bersih sehingga tidak mudah busuk.",
	},
	{
		Id = "C1",
		Title = "Petak C1",
		Crop = "Padi Sawah",
		Look = "Airnya dangkal dan dibatasi pematang. Malai yang merunduk dan menguning tandanya bulir sudah berisi.",
		Why = "Genangan dangkal menekan gulma, sedangkan padi tahan karena batangnya menyalurkan udara sampai ke akar. Menjelang panen, sawah dikeringkan.",
	},
}

PlotNotesConfig.Notes = Notes

function PlotNotesConfig.Get(id: any): PlotNote?
	for _, note in ipairs(Notes) do
		if note.Id == id then
			return note
		end
	end
	return nil
end

return PlotNotesConfig
