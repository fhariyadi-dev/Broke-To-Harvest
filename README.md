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
  - **Desa Harmoni Berjalan Paping Semen:** Alun-alun & Air Mancur, **Toko Bibit**, **Toko Peralatan**, **Toko Obat Tanaman**, **Pasar Desa** (ruko terbuka dengan pedagang di balik meja kasir), **Rumah Kaca Desa**, **44 Petak Ladang** (*Kebun Utama*, *Kebun Terbengkalai*, *Area Ekspansi*), permukiman warga, dan **Kincir Angin** di bukit utara.
- **UI/UX Frosted-Glass Modern & Mode Layar Bersih (`[V]`):** Antarmuka ringkas dengan laci *Menu Pintasan* lipat, kartu misi yang dapat dilipat, serta tombol **`👁 Sembunyikan UI [V]`** untuk pengalaman bermain bebas gangguan visual.
- **Sistem Bertanam & Edukasi Pertanian:**
  - 5 komoditas musiman (`Tomat`, `Cabai`, `Jagung`, `Padi`, `Stroberi`) lengkap dengan **Prosedur Cara Menanam** di Toko Bibit & **Buku Edukasi** di HUD.
  - Pertumbuhan visual 3D bertahap (Tahap 1 → 4 sampai berbuah berkilau).
- **Sistem Energi (Stamina):** Aktivitas bertani menguras energi tubuh petani tua. Bila energi menipis, karakter melambat dan muncul peringatan. Isi energi dengan bekal dari Inventaris atau tidur di **Gubuk Petani Tua** (sekaligus maju ke hari berikutnya).
- **Sistem Cuaca & Musim Dinamis:** `Cerah Hangat`, `Sejuk Berangin`, dan `Hujan Rintik` (dengan VFX hujan + penyiraman otomatis saat hujan).
- **Tantangan Hama, Bakteri & Penyakit:** Kemunculan *Hama Ulat Buah*, *Layu Bakteri*, dan *Bercak Jamur Daun* lengkap dengan **Notifikasi Peringatan** dan penanganan edukatif menggunakan obat yang tepat (*Pestisida Nabati*, *Bakterisida Hayati*, *Fungisida Organik*).
- **Perbesaran Lahan (Ekspansi):** Buka *Kebun Terbengkalai* (+6 petak) dan *Area Ekspansi Masa Depan* (+8 petak) lewat papan gembok di depan lahan.
- **Quest Utama, Koin Emas (`G`) & Ending Pemulihan Kutukan:** 7 misi terarah mulai dari menemui **TANIRO** hingga berpuncak pada **Ending Festival Panen & Pemulihan Kutukan** (lampion menyala di sore *Golden Hour* + Piagam Pewaris Sang Petani Agung + Mode Bebas).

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
     - `QuestConfig` — ubah teks misi dari Bimbingan TANIRO hingga Ending Festival Panen & Pemulihan Kutukan.
     - `QuizConfig` — 5 soal Kuis Ilmu Tani oleh TANIRO (Sang Petani Agung).
     - `AudioConfig` — tempelkan Asset ID audio dari Roblox Toolbox (`"rbxassetid://..."`) untuk BGM Kota, BGM Piano Ghibli, Hujan, dan SFX.
     - `AssetSlotConfig` — tempelkan Asset ID model 3D gratis (`Pohon`, `RumahWarga`, `GedungKota`) dari Roblox Creator Store untuk otomatis menggantikan aset bawaan!
   - **`ServerStorage` → `CustomAssets`** *(Drag-and-Drop Model 3D Blender / Toolbox)*:
     - Taruh Model 3D buatan sendiri/Toolbox dengan nama persis `Pohon`, `RumahWarga`, atau `GedungKota` ke folder ini — script otomatis menggantikan aset bawaan saat Play tanpa perlu ubah kode!
   - **`ServerScriptService`** *(Terrain Smooth, NPC R15, Alat Tani, Vespa & Gameplay)*:
     - `MainServer` — penghubung utama seluruh sistem, Bus Kota ↔ Desa, NPC Dialog, & spawn aman setelah terrain selesai.
     - `Services` → `TerrainBuilder` (Smooth Terrain rumput 3D bergoyang, bukit & pegunungan batu, sungai air asli beriak, & awan 3D volumetrik), `NPCRigFactory` (NPC Humanoid R15 asli beranimasi), `CustomAssetService` (pengganti otomatis model 3D custom), `ToolVisualService` (alat tani dipegang di tangan + VFX partikel & teks melayang), `GhibliMapBuilder`, `VehicleService` (Vespa Matic + lampu rem & sein), `TrafficService`, `FarmService` (diagnosa obat edukatif + kesehatan tanaman + tumbuh semalam saat tidur), `EnergyService`, `WeatherService`, `ShopAndQuestService`, `DataService`.
   - **`StarterPlayer` → `StarterPlayerScripts`** *(HUD, GPS, Audio, Cutscene & Efek Hujan)*:
     - `MainClient` — entry point client.
     - `Controllers` → `UIController` (HUD, Panduan Kontrol 1-halaman, Modal Diagnosa Penyakit, Transisi Tidur, Toko + Upgrade, Buku Edukasi, Modal Kuis, Dialog NPC, Speedometer), `WaypointController` (Kompas GPS + Beam cahaya), `AudioController`, `CutsceneController` (+ **Sertifikat Petani Muda** di Ending), `WeatherVFXController`.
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
4. Set visibilitas ke **Public** agar juri/responden PKM bisa langsung memainkan lewat HP maupun laptop!
