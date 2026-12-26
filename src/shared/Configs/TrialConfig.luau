--!strict
-- ReplicatedStorage/Configs/TrialConfig.luau
-- Percobaan di Kebun Riset: dua petak tomat, SATU perlakuan yang dibedakan, diukur 4 minggu.
-- Angka tinggi tanaman adalah hasil simulasi untuk belajar, bukan data penelitian sungguhan.

export type Trial = {
	Id: string,
	Title: string,
	Question: string,
	LabelA: string,
	LabelB: string,
	PrepareA: string,
	PrepareB: string,
	HeightA: { number }, -- cm, minggu 1-4
	HeightB: { number },
	Conclusions: { string },
	CorrectIndex: number,
	Explanation: string,
}

local TrialConfig = {}

TrialConfig.WEEKS = 4
TrialConfig.WEEK_SECONDS = 3.5 -- jeda tumbuh setelah kedua petak selesai diukur

TrialConfig.Trials = {
	{
		Id = "Kompos",
		Title = "Kompos vs Tanpa Kompos",
		Question = "Apakah kompos membuat tomat tumbuh lebih tinggi?",
		LabelA = "Tanpa kompos",
		LabelB = "Dengan kompos",
		PrepareA = "Tanam bibit (tanpa kompos)",
		PrepareB = "Tanam bibit + kompos",
		HeightA = { 12, 21, 33, 46 },
		HeightB = { 13, 26, 43, 62 },
		Conclusions = {
			"Kompos membantu tomat tumbuh lebih tinggi",
			"Kompos menghambat pertumbuhan tomat",
			"Kompos tidak ada pengaruhnya",
		},
		CorrectIndex = 1,
		Explanation = "Kompos menambah unsur hara dan membuat tanah gembur, sehingga akar lebih mudah menyerap air dan makanan.",
	},
	{
		Id = "Air",
		Title = "Cukup Air vs Kurang Air",
		Question = "Seberapa besar pengaruh penyiraman terhadap tinggi tomat?",
		LabelA = "Jarang disiram",
		LabelB = "Disiram cukup",
		PrepareA = "Tanam bibit (siram seminggu sekali)",
		PrepareB = "Tanam bibit (siram teratur)",
		HeightA = { 11, 17, 24, 31 },
		HeightB = { 12, 23, 37, 52 },
		Conclusions = {
			"Penyiraman tidak berpengaruh",
			"Tomat yang cukup air tumbuh lebih baik",
			"Makin kering tanahnya, makin tinggi tomatnya",
		},
		CorrectIndex = 2,
		Explanation = "Air mengangkut hara dari akar ke daun dan dipakai untuk fotosintesis. Tapi jangan sampai tergenang, karena akar juga butuh udara.",
	},
	{
		Id = "Mulsa",
		Title = "Mulsa Jerami vs Tanah Terbuka",
		Question = "Apa gunanya menutup tanah dengan jerami?",
		LabelA = "Tanah terbuka",
		LabelB = "Ditutup jerami",
		PrepareA = "Tanam bibit (tanah terbuka)",
		PrepareB = "Tanam bibit + tutup jerami",
		HeightA = { 12, 22, 34, 47 },
		HeightB = { 12, 25, 40, 56 },
		Conclusions = {
			"Jerami membuat tomat kekurangan air",
			"Jerami hanya hiasan",
			"Jerami menjaga tanah lembap sehingga tomat tumbuh lebih baik",
		},
		CorrectIndex = 3,
		Explanation = "Mulsa jerami mengurangi penguapan, menahan gulma, dan menjaga suhu tanah. Setelah lapuk, jerami juga menambah bahan organik.",
	},
} :: { Trial }

function TrialConfig.Get(id: any): Trial?
	for _, t in ipairs(TrialConfig.Trials) do
		if t.Id == id then
			return t
		end
	end
	return nil
end

return TrialConfig
