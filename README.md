# 🌾 Broke To Harvest — Desa Harmoni (Roblox Educational Farming Game)

Repositori resmi **Broke To Harvest** (*Desa Harmoni*) — gim simulasi & edukasi pertanian *Open-World Semi-Fantasy* berbasis **Roblox Luau** untuk proyek **PKM Universitas**. Gim ini memadukan alur cerita prolog penelitian kampus di sore hujan berkabut, perpindahan alam ke hutan belantara, pembersihan gubuk tua, bimbingan maskot **TANIRO (Sang Petani Agung)**, simulasi bercocok tanam & diagnosa penyakit tanaman, hingga puncak *Festival Panen & Pemulihan Kutukan*.

---

## 🚀 Cara Langsung Menjalankan di Roblox Studio

Anda **tidak perlu menginstal Rojo** untuk langsung mencoba gim ini:

1. Pastikan **Roblox Studio** sudah terinstal di komputer Windows/Mac.
2. Clone atau unduh repositori ini, lalu klik dua kali file **`DesaHarmoni_PKM.rbxlx`**.
3. Pastikan **Home → Game Settings → Security → Allow HTTP Requests / Studio Access to API Services** aktif untuk pemuatan aset pohon 3D resmi & penyimpanan progres.
4. Tekan tombol **Play (F5)** di Roblox Studio!

---

## 🎮 Fitur yang Sudah Terbangun

- **Prolog Penelitian Kampus & Transisi Alam Sinematik:** Dimulai di **Kebun Riset Fakultas** lengkap dengan Rumah Kaca Riset yang dapat dimasuki, petak uji tanaman 3D, serta bimbingan Dr. Hendra sebelum melangkah menembus kabut senja menuju dunia *Semi-Fantasy*.
- **Open-World Luas (4400 × 4240 Stud) & Hutan Belantara:**
  - Jalur setapak berliku menembus **Hutan Belantara** dengan pepohonan 3D realistis, jembatan lengkung kayu-batu, sungai berarus dengan **ikan-ikan Koi & Nila 3D berenang**, kincir air yang berputar di air, serta **Sepeda Desa 3D** anti-tenggelam.
  - **Gubuk Tua Terbengkalai** yang dapat dimasuki & dibersihkan (5 titik lumut, lumpur, dan sarang laba-laba) serta Peti Kayu berisi **Sarung Tangan Kulit 3D**.
  - **Desa Harmoni:** alun-alun batu bundar (jari-jari 42 stud) dengan air mancur di tengah, gang batu yang berkelok, 34 rumah warga dalam 5 bentuk, empat toko yang berjauhan (**Toko Bibit**, **Toko Peralatan**, **Pasar Desa**, **Toko Obat Tanaman**), **Laboratorium Tua** jauh di jalur timur, **kincir air** di sungai yang berkelok, **44 Petak Ladang** (*Kebun Utama*, *Kebun Terbengkalai*, *Area Ekspansi*), dan **Kincir Angin** di bukit utara. Semua letaknya diatur di satu berkas: `src/shared/Configs/VillageLayout.luau`.
  - **Warga:** 38 orang dengan postur, pakaian, dan perlengkapan berbeda (`src/shared/Configs/VillagerLooks.luau`).
  - **Kebutuhan tubuh:** kesehatan, energi, makan, dan minum (`src/shared/Configs/VitalsConfig.luau`). Air sumur desa gratis.
- **UI Seragam & Mode Layar Bersih (`[V]`):** satu keluarga huruf (Builder Sans), palet hijau lumut, kayu, dan gading, serta gambar barang yang dirender dari model 3D (`ItemIcons`, data di `IkonTas*` & `IkonMenu*`). Semua gaya diatur di `UITheme`; layar utama di `HudPanel`, menu di `MenuPanel`, toko di `ShopPanel`. Setiap jendela bisa ditutup dengan tombol X, `N`, `R`, `E`, `Backspace`, atau klik di luar jendela, termasuk saat kamera first person. Menu dibuka dengan `[N]`. Pesan pelajaran tampil 6-9 detik dan bisa dibaca lagi di Jurnal `[J]`.
- **Sistem Bertanam & Edukasi Pertanian:**
  - 6 komoditas musiman (`Tomat`, `Cabai`, `Kubis`, `Jagung`, `Padi`, `Stroberi`) lengkap dengan **Prosedur Cara Menanam** di Toko Bibit & **Buku Edukasi** di HUD.
  - Pertumbuhan visual 3D bertahap (Tahap 1 → 4 sampai berbuah berkilau).
- **Sistem Energi (Stamina):** Aktivitas bertani menguras energi tubuh petani tua. Bila energi menipis, karakter melambat dan muncul peringatan. Isi energi dengan bekal dari Inventaris atau tidur di **Gubuk Petani Tua** (sekaligus maju ke hari berikutnya).
- **Sistem Cuaca & Musim Dinamis:** `Cerah Hangat`, `Sejuk Berangin`, dan `Hujan Rintik` (dengan VFX hujan + penyiraman otomatis saat hujan).
  - Butir hujan berhenti di atap (`RainField`), jadi ruangan tetap kering dan suara hujan teredam di dalam.
- **Tantangan Hama, Bakteri & Penyakit:** Kemunculan *Hama Ulat Buah*, *Layu Bakteri*, dan *Bercak Jamur Daun* lengkap dengan **Notifikasi Peringatan** dan penanganan edukatif menggunakan obat yang tepat (*Pestisida Nabati*, *Bakterisida Hayati*, *Fungisida Organik*).
- **Perbesaran Lahan (Ekspansi):** Mulai dengan 16 petak *Kebun Utama*, lalu buka *Kebun Terbengkalai* (+12 petak, 600 G) dan *Area Ekspansi Masa Depan* (+16 petak, 1.500 G) lewat papan gembok di depan lahan.
- **Maskot TANIRO 3D:** memakai model Meshy *Harvest Rooster Guardian* yang sudah diwarnai (bernapas, menoleh, jubah berayun) dan menghadap pemain yang keluar dari kabut.
- **Hewan 3D Beruas:** sapi, kambing, domba, ayam, ikan, dan kupu-kupu tersusun dari ruas mesh bersendi bulat yang digerakkan 60 FPS di layar pemain: telapak menapak, badan mengayun, merumput, mengunyah, mematuk, berlari kecil. Tinggi berdirinya diukur dari lantai sebenarnya supaya tidak tenggelam.
- **Kandang per Jenis:** sapi, kambing (kandang panggung), domba, dan ayam punya kandang sendiri (`PENS` di `VillageDetailBuilder`). Gubuk Tua, gapura desa, pagar, dan semak hutan memakai mesh yang ditampilkan `ModelController`; pohon punya tiga versi sebentuk (`Dekat`, biasa, `Jauh`).
- **Kebun Riset Kampus:** blok guludan jagung, kubis, cabai, stroberi bermulsa, sawah uji, irigasi tetes, menara air, laboratorium yang bisa dimasuki, rumah kaca 48 x 40 stud, pendopo pos catatan, alat uji pH, dan spesimen daun. Cangkang bangunannya ada di `BuildingShellConfig`; bentuk rincinya mesh yang ditampilkan `ModelController` (versi rinci di dekat pemain, versi ringan dari jauh; pada pohon keduanya sebentuk).
- **Papan Petak & Stasiun Cuaca:** lima petak uji bisa diamati lewat papannya (`PlotNotesConfig`, tercatat di Jurnal), dan stasiun cuaca menampilkan suhu, angin, hujan, serta tanaman yang cocok (angka simulasi).
- **Pohon Beragam:** 11 jenis buatan sendiri (mahoni, trembesi, randu, beringin, pinus, cemara, kelapa, pisang, mangga, jambu, pepaya). Tiap pohon berbeda ukuran, arah, kemiringan, dan warna daun, serta tidak sejenis dengan tetangganya bila memungkinkan.
- **Memancing Seluruh Badan:** kedua tangan menggenggam joran & engkol (IK), joran melengkung mengikuti tarikan ikan. Mendukung avatar `AnimationConstraint` maupun `Motor6D` (`FishingRig`).
- **Kesuburan & Rotasi Tanaman:** tiap petak menyimpan kesuburan dan riwayat tanamnya. Panen mengurangi hara, kompos dan istirahat memulihkannya, dan menanam **keluarga** yang sama berturut-turut menaikkan risiko penyakit (`SoilConfig`).
- **Pencegahan Penyakit (`[R]` Periksa Daun & Tanah):** penyakit diawali gejala selama ±16 detik yang bisa ditangani lebih awal; tanaman sakit yang dibiarkan menular ke petak sebelah; tanaman bisa dicabut.
- **Petak Percobaan di Kebun Riset:** tebak → tanam 2 petak → ukur 4 minggu → simpulkan. Tiga percobaan (kompos, air, mulsa) dengan angka simulasi (`TrialConfig`, `ResearchTrialService`).
- **Cerita Warga:** lima kisah 1-3 langkah (Pak Wahyu, Mang Ujang, Bu Endang, Raka, Nek Ijah; tanda `?` hijau di atas kepalanya). Isinya di `StoryConfig`, aturannya di `StoryService`.
- **Rumah yang Bisa Dimasuki:** Dapur Warga, Rumah Anyam, Rumah Baca, dan Rumah Benih di sekitar alun-alun (`HouseConfig`, kunci `Inside` di `VillageLayout.Houses`).
- **Memasak:** enam masakan dari panen, ikan, telur, dan susu di Dapur Warga atau tungku samping gubuk (`CookConfig`, `HouseService`).
- **Merawat Ternak:** beri pakan sekali sehari, ambil telur & susu, angkut kotoran menjadi pupuk organik (`LivestockConfig`, `LivestockService`).
- **Irigasi Kincir:** setelah salurannya diperbaiki, Kebun Utama tersiram sendiri.
- **Rumput:** `GroundCleaner` mengganti tanah berumput di bawah semua bangunan setelah peta selesai dibangun.
- **Permintaan Warga:** tiap hari 3 dari 9 warga (bertanda seru) minta hasil panen atau ikan (`RequestConfig`, `VillagerRequestService`).
- **Layar muat & perpindahan dunia:** layar bergambar (`SceneScreen` + data `Adegan*` di `src/first`). Baru ditutup setelah peta, karakter, dan model di sekitar pemain siap.
- **Jatah mesh:** semua mesh dibuat lewat `MeshBaker`, yang membekukan hasilnya agar tidak menghabiskan jatah EditableMesh. Di Output, baris `[ModelController] Mesh siap: ... gagal 0` berarti semua model tampil asli.
- **Izin mesh:** sebelum publish, aktifkan **Experience Settings → Security → Allow Mesh / Image APIs**. Bila tidak, TANIRO, bangku, hewan, tanaman riset, pohon buah, dan isi bangunan riset memakai bentuk cadangan sederhana.
- **Penyimpanan Progres:** Koin, inventaris, misi, lahan, dan **isi petak ladang** tersimpan otomatis (tiap 2 menit, saat tidur, dan saat keluar). Tanaman yang sudah disiram tetap tumbuh pelan saat pemain keluar (paling banyak 60% per kali ditinggal, tanah kering setelah 2 jam). Bila data gagal dimuat atau disimpan, pemain diberi peringatan. Saat bermain lagi, pemain langsung muncul di **Gubuk** (kecuali masih menjalani riset kampus).
- **Quest Utama, Koin Emas (`G`) & Ending Pemulihan Kutukan:** 10 misi terarah mulai dari **Riset Lapangan Kampus**, menemui **TANIRO**, membersihkan gubuk, dan bertani di desa hingga berpuncak pada **Ending Festival Panen & Pemulihan Kutukan** (lampion menyala di sore *Golden Hour* + Piagam Pewaris Sang Petani Agung + Mode Bebas).

---

## 💻 Cara Membuka & Mengedit Kode Coding di Roblox Studio

Semua kode pemrograman Luau sudah tertanam rapi di dalam `DesaHarmoni_PKM.rbxlx`. Begini cara membukanya di Roblox Studio:

1. Buka **`DesaHarmoni_PKM.rbxlx`** di Roblox Studio.
2. Di toolbar atas, klik tab **View** → pastikan panel **Explorer** (dan **Properties**) aktif (biasanya muncul di sisi kanan layar).
3. Di panel **Explorer**, klik tanda panah kecil `>` untuk membuka folder kode:
   - **`ReplicatedStorage` → `Configs`** *(Data, Kuis, Audio & Slot 3D Custom)*:
     - `CropConfig` — ubah harga bibit, waktu tumbuh, musim, & prosedur edukasi tanam.
     - `DiseaseConfig` — ubah nama hama/bakteri/jamur, gejala diagnosa, pesan notifikasi, & obatnya.
     - `ShopConfig` — ubah harga pupuk, **upgrade alat permanen** (Cangkul Baja, Penyiram Otomatis), obat, bekal energi, & harga buka lahan.
     - `WeatherConfig` — ubah durasi cuaca & warna atmosfer Ghibli.
     - `QuestConfig` — ubah teks, target, & hadiah 10 misi dari Riset Lapangan hingga Ending Festival Panen & Pemulihan Kutukan.
     - `QuizConfig` — 5 soal Kuis Ilmu Tani oleh TANIRO (Sang Petani Agung).
     - `FishConfig` — ubah 11 jenis ikan, harga jual, peluang tangkapan, & aturan ikan secret (`SecretChance`, `SecretTugs`, `SecretHitsNeeded`).
     - `AchievementConfig` — ubah lencana pencapaian & hadiahnya.
     - `SoilConfig`, `TrialConfig`, `RequestConfig` — kesuburan & rotasi, soal percobaan riset, dan permintaan warga.
     - `AudioConfig` — tempelkan Asset ID audio dari Roblox Toolbox (`"rbxassetid://..."`) untuk BGM Kota, BGM Piano Ghibli, Hujan, dan SFX.
     - `AssetSlotConfig` — tempelkan Asset ID model 3D gratis (`Pohon`, `RumahWarga`, `GedungKota`) dari Roblox Creator Store untuk otomatis menggantikan aset bawaan!
   - **`ReplicatedFirst`** *(Layar Muat)*:
     - `LoadingScreen` — tampilan layar muat saat game pertama dibuka.
   - **`ServerStorage` → `CustomAssets`** *(Drag-and-Drop Model 3D Blender / Toolbox)*:
     - Taruh Model 3D buatan sendiri/Toolbox dengan nama persis `Pohon`, `RumahWarga`, atau `GedungKota` ke folder ini — script otomatis menggantikan aset bawaan saat Play tanpa perlu ubah kode!
   - **`ServerScriptService`** *(Terrain Smooth, NPC R15, Alat Tani, Sepeda & Gameplay)*:
     - `MainServer` — penghubung utama seluruh sistem, Bus Kota ↔ Desa, NPC Dialog, & spawn aman setelah terrain selesai.
     - `Services` → `TerrainBuilder` (Smooth Terrain rumput 3D bergoyang, sungai air asli beriak, & awan 3D volumetrik), `NPCRigFactory` (NPC Humanoid R15 asli beranimasi), `CustomAssetService` (pengganti otomatis model 3D custom), `ToolVisualService` (alat tani dipegang di tangan + VFX partikel & teks melayang), `GhibliMapBuilder`, `MountainTerrain` (pijakan pegunungan), `SignBuilder` (semua papan), `VehicleService` (Sepeda Desa), `TrafficService`, `FarmService` (diagnosa obat edukatif + kesehatan tanaman + tumbuh semalam saat tidur), `EnergyService`, `WeatherService`, `ShopAndQuestService`, `DataService`.
   - **`StarterPlayer` → `StarterPlayerScripts`** *(HUD, GPS, Audio, Cutscene & Efek Hujan)*:
     - `MainClient` — entry point client.
     - `Controllers` → `UIController` (HUD, Panduan Kontrol 1-halaman, Modal Diagnosa Penyakit, Transisi Tidur, Toko + Upgrade, Buku Edukasi, Modal Kuis, Dialog NPC, Speedometer), `WaypointController` (Kompas GPS + Beam cahaya), `AudioController`, `CutsceneController` (+ **Sertifikat Petani Muda** di Ending), `WeatherVFXController`, `FishingController` (minigame memancing) + `FishModels` (ikan 3D), `UITheme` (warna, huruf, & ikon seluruh UI), `FieldPanels` (Periksa Petak & Papan Percobaan), `AnimalController` + `AnimalMotion` (tampilan & gerak hewan), `BikeDrive` (gerak sepeda di layar pemain) + `BikeController` + `BikeRider` (tampilan sepeda & pengendara), `ForestController` (hutan & pegunungan), `SkyController` (langit & cahaya), `PuddleController` (tanah basah & genangan), `PlazaController` (merpati alun-alun), `*Mesh*` (data model hewan, bangunan, sepeda, dan lainnya; jangan diedit manual).
4. **Klik dua kali (double-click)** nama script mana saja di Explorer → editor kode Roblox Studio akan langsung terbuka!
5. Setelah mengedit kode di Roblox Studio, tekan **Ctrl + S** untuk menyimpan perubahan langsung ke file `.rbxlx`, lalu tekan **F5 (Play)** untuk langsung mengujinya.

---

## 🛠️ Cara Edit & Rebuild

### Opsi A — Edit Kode Lalu Build Ulang `.rbxlx`
Setiap kali kamu mengedit file `.luau` di dalam folder `src/`, jalankan perintah ini di terminal untuk memperbarui `DesaHarmoni_PKM.rbxlx`:

```bash
python3 build_rbxlx.py
```

### Opsi B — Sinkronisasi Live Pakai Rojo
File `default.project.json` sudah siap dipakai jika kamu menginstal **Rojo** di VS Code & plugin Rojo di Roblox Studio:

```bash
rojo serve
```

### Opsi C — Mengedit Map Secara Visual di Roblox Studio (Tim 3D / Blender)
Jika tim 3D kamu ingin mengedit atau mengganti model rumah/pohon hasil generator di Edit Mode Roblox Studio:
1. Buka `DesaHarmoni_PKM.rbxlx` di Roblox Studio.
2. Buka menu **View → Command Bar**, lalu jalankan 1 baris ini untuk memunculkan seluruh map di Edit Mode:
   ```lua
   require(game.ServerScriptService.Services.GhibliMapBuilder).Build()
   ```
3. Map `DesaHarmoniMap` akan muncul di `Workspace` dan bisa langsung kamu geser, ubah warna, atau ganti dengan aset Blender!

---

## 🌐 Cara Publish untuk Demo & Penilaian PKM

1. Di Roblox Studio, klik **File → Publish to Roblox**.
2. Isi judul (misal: *Desa Harmoni — Edukasi Pertanian PKM*), deskripsi, dan thumbnail.
3. Buka **Home → Game Settings → Security**, aktifkan **Enable Studio Access to API Services** agar penyimpanan data (`DataStoreService`) aktif penuh.
4. Isi **Max Players = 1** di pengaturan place (*Game Settings → Places → Edit*), karena game ini dirancang satu pemain per server.
5. Set visibilitas ke **Public** agar juri/responden PKM bisa langsung memainkan lewat HP maupun laptop!
