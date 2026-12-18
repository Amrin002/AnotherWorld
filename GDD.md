# Game Design Document (GDD) — Project Another World

**Status:** Draft v1.0 (Fase 1 — Design)  
**Tagline:** *"A New World, A New Life, An Unknown Destiny."*  
**Target Platform:** Android, iOS, Web Browser, Windows PC *(masa depan: Linux & macOS)*  
**Target Rencana Engine & Stack:** Godot 4 (GDScript), FastAPI, PostgreSQL, WebSocket  

---

## 1. Identitas Game & Filosofi Desain

### 1.1 Konsep Utama
Dua orang secara misterius terbangun di dunia fantasi asing tanpa ingatan tentang bagaimana mereka tiba. Mereka menemukan sebuah desa kecil (**Greenvale Village**), mulai membangun kehidupan baru bersama, menjelajahi wilayah sekitar, mengembangkan karakter, serta perlahan mengungkap misteri kedatangan mereka melalui reruntuhan kuno dan dungeon.

### 1.2 Genre & Suasana
* **Genre:** Fantasy RPG, Mystery Isekai, Open World, Life Simulation, Classic Turn-Based JRPG, Cooperative Multiplayer (2 Pemain).
* **Gaya Visual:** 2D Pixel Art, kamera *Top-Down*, atmosfer *cozy fantasy*, lingkungan sederhana namun detail, dan sprite karakter yang mudah dibaca di layar HP maupun monitor PC.

### 1.3 Filosofi Desain Utama
* **Dunia Kecil tapi Bermakna:** Fokus pada 5 wilayah padat aktivitas daripada peta luas yang kosong.
* **Santai namun Berarti:** Aktivitas *life simulation* (bertani, memasak, crafting) selalu memberi manfaat nyata untuk petualangan dan combat.
* **Kooperatif Tanpa Konflik:** Sistem *shared world* dan *individual loot* dirancang agar bermain berdua selalu saling menguntungkan, tidak saling berebut.

---

## 2. Core Gameplay Loop (Alur Bermain Inti)

### 2.1 Loop Harian (Mikro)
1. **Kelola Rumah & Kebun (Greenvale Village):** Panen tanaman yang sudah tumbuh, tanam & siram bibit baru, cek *Shared Storage*, dan siapkan bekal/equipment.
2. **Eksplorasi & Mengumpul:** Jelajahi wilayah luar (*Whispering Forest*, *Silverlake*, *Ironpeak*) atau masuk ke dungeon (*Ancient Depths*) — sendiri maupun berdua.
3. **Combat & Progresi:** Kalahkan monster/boss dalam pertarungan *turn-based*, dapatkan EXP, *Personal Gold*, dan material langka.
4. **Kembali & Berkembang:** Jual hasil panen (*Household Gold*) untuk meng-upgrade rumah/lahan, olah material menjadi senjata/armor/makanan, alokasikan *Stat Points*, lalu bersiap membuka area atau lantai dungeon berikutnya.

### 2.2 Loop Jangka Panjang (Makro)
* Mengembangkan karakter menuju **Level 50** dengan gaya bermain bebas (*classless*).
* Meng-upgrade rumah bersama dan infrastruktur kebun.
* Menaklukkan **15 lantai Dungeon (3 Boss)** bersama.
* Mengumpulkan potongan lore dan artefak misterius untuk mengungkap rahasia dunia.

---

## 3. Sistem Dunia, Narasi & Jam Dunia

### 3.1 Wilayah Dunia (5 Region Awal)
| Wilayah | Peran Utama | Aktivitas Utama | Tahap Rilis |
| :--- | :--- | :--- | :--- |
| **Greenvale Village** | Desa utama & tempat aman | Rumah bersama, lahan tani, NPC, toko, quest awal | **MVP (v0.1)** |
| **Whispering Forest** | Area eksplorasi awal | Monster dasar, tebang pohon (*woodcutting*), gathering herbal | **MVP (v0.1)** *(monster & dasar)* |
| **Ancient Depths** | Dungeon utama (15 lantai) | Monster bertingkat, 3 Boss, checkpoint, peti harta, lore kuno | **MVP (v0.1)** *(Lantai 1–5)* |
| **Silverlake** | Area perairan | Memancing (*fishing*), bahan akuatik, eksplorasi | **v1.0** |
| **Ironpeak** | Area pegunungan & gua | Menambang (*mining*), bijih logam, permata, material langka | **v1.0** |

### 3.2 Prinsip Narasi (Mystery Isekai)
* Cerita disampaikan secara **bertahap** melalui lingkungan (*environmental storytelling*), dialog NPC, deskripsi item/artefak, quest, dan catatan di dungeon.
* **Minim cutscene paksa:** Pemain bebas menentukan ritme antara bertani dan mengikuti cerita.
* Misteri utama tentang alasan kedatangan kedua karakter **tidak dibuka terlalu awal** agar tetap mendukung pembaruan cerita di masa depan.

### 3.3 Jam Dunia (*World Clock*) & Progresi Offline
* **Rasio Waktu:** `1 Hari In-Game = 60 Menit Waktu Nyata` *(nilai ini disimpan di konfigurasi server agar mudah diubah saat balancing)*.
* **Otoritas Waktu:** Seluruh waktu dunia mengikuti jam server (**UTC**), bukan jam perangkat pemain.
* **Simulasi Offline Berbasis Timestamp:** Saat kedua pemain sedang offline, server **tidak** menjalankan simulasi NPC/monster terus-menerus. Ketika salah satu pemain login kembali, server menghitung selisih waktu (`waktu_sekarang - waktu_terakhir_disimpan`) untuk memperbarui:
  * Pertumbuhan tanaman di kebun bersama.
  * Produksi hewan ternak *(v1.0)*.
  * Regenerasi pohon/batu tambang *(v1.0)*.
  * Cooldown Boss Dungeon dan siklus siang-malam/cuaca.

---

## 4. Sistem Karakter & Progresi RPG

### 4.1 Kustomisasi Karakter
* Setiap akun memiliki **1 karakter aktif per dunia**.
* Kustomisasi awal: Nama karakter, presentasi gender, warna kulit, gaya rambut, warna rambut, dan pakaian awal.

### 4.2 Level & Atribut (Bebas Class)
* **Batas Level Awal:** Level 50 *(MVP v0.1: dibatasi sampai Level 10 untuk pengujian awal)*.
* **Poin Atribut:** Setiap naik level memberikan **+5 Stat Points** yang bebas dialokasikan pemain.
* **Tanpa Skill Tree di v1.0:** Pemain tidak dikunci pada satu *class* permanen; peran di party terbentuk secara alami dari alokasi atribut dan senjata yang dipakai.

| Atribut | Fungsi Utama |
| :--- | :--- |
| **STR** (*Strength*) | Meningkatkan serangan fisik (*Physical Attack*). |
| **VIT** (*Vitality*) | Meningkatkan Max HP dan pertahanan (*Defense*). |
| **AGI** (*Agility*) | Menentukan kecepatan dan urutan giliran (*Turn Order*) dalam combat. |
| **INT** (*Intelligence*) | Meningkatkan serangan magis (*Magic Attack*) / efektivitas item tertentu. |
| **LUK** (*Luck*) | Meningkatkan peluang serangan kritikal (*Crit Chance*) dan bonus peluang *loot*. |

### 4.3 Rumus Dasar Statistik (Draft Awal — Configurable di Server)
Semua angka pengali di bawah ini nantinya diletakkan di file konfigurasi server agar mudah diseimbangkan tanpa mengubah kode inti:
* `Max HP = 100 + (Level * 10) + (VIT * 12)`
* `Physical ATK = Weapon_ATK + (STR * 2.5)`
* `Magic ATK = Weapon_MATK + (INT * 2.5)`
* `Defense = Armor_DEF + (VIT * 1.5)`
* `Crit Chance = min(50%, 5% + (LUK * 0.5%))`
* `Turn Speed (Order) = AGI + random(0..3)`
* `Damage Dasar = max(1, (ATK - Defense * 0.6)) * CritMultiplier` *(CritMultiplier = 1.5x; Defend mengurangi damage masuk sebesar 50% selama 1 giliran)*.

---

## 5. Sistem Combat (Classic Turn-Based JRPG)

### 5.1 Mekanik Dasar
* Pertarungan berlangsung di **scene battle terpisah** yang ramah layar sentuh (HP) maupun keyboard/mouse (PC).
* **4 Perintah Utama:**
  1. **Attack:** Serangan dasar menggunakan senjata yang dipakai.
  2. **Defend:** Mengurangi damage yang diterima sebesar 50% sampai giliran berikutnya.
  3. **Item:** Menggunakan item penyembuh, *buff*, atau item kebangkitan (*Revive*).
  4. **Escape:** Mencoba kabur dari pertarungan *(tidak berlaku saat melawan Boss)*.
* **Urutan Giliran:** Ditentukan oleh atribut **AGI** seluruh karakter dan monster di arena battle.

### 5.2 Kebijakan Sinkronisasi Party Saat Terpisah *(Disetujui: Opsi 1C)*
* Jika kedua pemain berada di dekat satu sama lain saat memicu monster (atau masuk ruang Boss bersama), keduanya langsung masuk battle sebagai **1 Party (2 Pemain)**.
* Jika pemain sedang **terpisah di area berbeda**:
  1. Pemain yang bertemu monster langsung memulai pertarungan secara solo.
  2. Di layar rekan yang lain muncul notifikasi ringan: **"Rekan sedang bertarung — [Gabung Bantu]"**.
  3. Jika rekan menekan **Gabung Bantu**, ia langsung masuk ke pertarungan pada giliran berikutnya tanpa mengganggu progres kebun/eksplorasinya. Setelah pertarungan selesai, rekan tersebut otomatis kembali ke posisi semula.
  4. Jika rekan memilih mengabaikan notifikasi, ia tetap bebas melanjutkan aktivitasnya.

### 5.3 Pembagian EXP & Loot *(Disetujui: Opsi 3A)*
* **Individual Drop & Full EXP:** Saat bertarung bersama, **kedua pemain** memperoleh EXP penuh dan masing-masing mendapat *roll loot* pribadi (masuk ke *Personal Inventory*).
* Tidak ada rebutan barang; jika ingin berbagi material atau equipment, pemain dapat menyimpannya di *Shared Storage*.

### 5.4 Sistem Kematian & Co-op Revive *(Disetujui: Opsi 5A)*
* **Co-op Revive di Battle:** Jika satu pemain HP-nya mencapai 0, ia berstatus *KO* namun pertarungan belum berakhir. Rekan yang masih hidup dapat membangkitkannya di tengah battle menggunakan item khusus (misal: *Revive Herb*).
* **Soft Death Penalty (Kalah Total):** Jika semua peserta battle tumbang:
  * Kembali ke rumah di **Greenvale Village** dengan HP pulih sebagian/penuh.
  * Kehilangan **5% Personal Gold**.
  * **Aman & Tidak Hilang:** Level, EXP, seluruh equipment, isi inventory, *Household Gold*, dan checkpoint dungeon tetap utuh.

---

## 6. Sistem Dungeon (*Ancient Depths*)

### 6.1 Struktur 15 Lantai (v1.0)
* **Lantai 1–4:** Monster tingkat dasar *(masuk MVP v0.1)*.
* **Lantai 5:** **Boss 1** + Checkpoint 1 *(masuk MVP v0.1)*.
* **Lantai 6–9:** Monster lebih kuat *(v1.0)*.
* **Lantai 10:** **Boss 2** + Checkpoint 2 *(v1.0)*.
* **Lantai 11–14:** Monster elite *(v1.0)*.
* **Lantai 15:** **Boss 3** + Checkpoint 3 *(v1.0)*.

### 6.2 Aturan Progres & Boss Replay *(Disetujui: Opsi 2A)*
* Progres lantai dan checkpoint dungeon bersifat **Shared** (milik dunia bersama) dan persisten di server.
* **Boss Replay:** Setelah dikalahkan, Boss dapat dilawan ulang setelah **cooldown 1 hari in-game (60 menit waktu nyata)** — dapat diatur melalui konfigurasi server.
* Seluruh kemenangan Boss dan pemberian hadiah wajib divalidasi oleh server.

---

## 7. Sistem Life Simulation & Shared Farming

### 7.1 Aturan Stamina *(Disetujui: Opsi 4a-A)*
* **Tanpa Stamina di v1.0:** Aktivitas bertani, menebang pohon, menambang, dan memancing tidak dibatasi bar stamina agar pengalaman *cozy* tetap santai dan sistem tetap ringkas.
* Makanan hasil **Cooking** tetap memiliki peran vital sebagai pemulih HP dan pemberi *buff* sementara untuk combat & dungeon.

### 7.2 Shared Farming *(Disetujui: Opsi 4b-A)*
* Lahan tani berbasis **grid** dan dimiliki bersama oleh kedua pemain.
* Keduanya bebas menanam, menyiram, memanen, dan meng-upgrade lahan.
* **Pertumbuhan Offline Berbasis Waktu Murni (Timestamp):**
  1. Pemain menanam bibit di petak grid lalu **menyiramnya 1 kali** (`watered_at = waktu_server_UTC`).
  2. Setiap jenis tanaman memiliki durasi tumbuh (misal: *Turnip* = 15 menit, *Wheat* = 30 menit, *Golden Berry* = 60 menit).
  3. Tanaman terus tumbuh mengikuti jam server hingga siap panen meskipun kedua pemain sedang offline.
  4. Saat salah satu pemain memanen, server memvalidasi `waktu_sekarang >= ready_at` menggunakan kunci transaksi database agar tidak terjadi panen ganda (*anti-duplication*).

### 7.3 Aktivitas Life Simulation Lainnya (Bertahap Menuju v1.0)
* **Woodcutting** (*Whispering Forest*) -> kayu untuk upgrade rumah & crafting.
* **Gathering** (herbal, jamur, tanaman liar) -> bahan potion & *Revive Herb*.
* **Fishing** (*Silverlake*) -> ikan untuk bahan masakan & dijual.
* **Mining** (*Ironpeak*) -> bijih logam & permata untuk membuat senjata/armor.
* **Cooking** (dapur rumah) -> makanan pemulih HP & buff atribut sementara.
* **Crafting** (meja kerja rumah) -> senjata, armor, peralatan bertani/tambang.
* **Animal Raising** (ayam, sapi, domba) -> telur, susu, wol berbasis *timestamp* server.

---

## 8. Housing, Inventory & Ekonomi Hybrid

### 8.1 Shared Housing (Rumah Bersama)
* Kedua pemain berbagi **1 rumah utama** di Greenvale Village yang menjadi pusat progresi kooperatif.
* Fasilitas yang dibuka bertahap lewat upgrade: *Shared Storage*, *Bedroom*, *Kitchen*, *Crafting Stations*, *Furniture/Decoration*, dan perluasan lahan tani.

### 8.2 Sistem Inventory (3 Kategori)
1. **Personal Inventory:** Milik masing-masing karakter.
2. **Shared Storage:** Milik bersama di dalam rumah (bisa diakses kedua pemain).
3. **Equipment:** Slot perlengkapan aktif karakter *(MVP: Senjata & Armor; v1.0: ditambah Helm/Aksesoris/Alat)*.

* **Tingkat Kelangkaan (*Rarity*):** `Common` → `Uncommon` → `Rare` → `Epic` → `Legendary`.
* **Keamanan Transaksi:** Semua pemindahan item (khususnya antara *Personal Inventory* dan *Shared Storage*) diproses secara atomik di server/database untuk mencegah duplikasi item saat kedua pemain mengakses gudang bersamaan.

### 8.3 Ekonomi Hybrid (2 Jenis Mata Uang)
* **Personal Gold:** Didapat dari monster, quest pribadi, dan menjual item pribadi. Digunakan untuk membeli equipment pribadi dan consumables.
* **Household Gold:** Didapat dari menjual hasil tani/ternak bersama serta sumbangan sukarela dari *Personal Gold* pemain. Digunakan untuk meng-upgrade rumah, memperluas kebun, dan fasilitas bersama.
* Semua transaksi jual-beli, sumbangan, dan upgrade divalidasi dan dicatat oleh server.

---

## 9. Sistem Multiplayer & Akses Dunia *(Disetujui: Opsi 6A)*

* **Kapasitas:** Maksimal **2 pemain** per dunia, dengan akun independen (dapat bermain dari perangkat berbeda secara lintas platform).
* **Cara Bergabung (*Invite Code*):**
  1. Pemain 1 membuat akun, lalu membuat Dunia baru. Server menghasilkan kode unik (contoh: `AW-7392`).
  2. Pemain 2 membuat akun, lalu memasukkan kode `AW-7392` satu kali.
  3. Server mendaftarkan Pemain 2 sebagai anggota permanen dunia tersebut (kuota penuh 2/2).
* **Authoritative Server:** Klien hanya mengirim *permintaan aksi* (misal: "saya ingin menanam bibit X di petak 2,3" atau "saya menyerang monster B"). Server yang memvalidasi, menghitung hasil, menyimpan ke database, lalu mengirim pembaruan ke kedua klien.
* **Reconnection:** Jika koneksi terputus, pemain dapat login ulang dan langsung melanjutkan di posisi serta kondisi dunia/battle terakhir yang tersimpan di server.

---

## 10. Cakupan MVP (v0.1) vs Rilis Penuh (v1.0)

| Sistem | Cakupan MVP (v0.1) | Pengembangan Menuju v1.0 |
| :--- | :--- | :--- |
| **Platform** | Windows PC & Web Browser | + Android & iOS |
| **Wilayah** | Greenvale Village + Whispering Forest | + Silverlake & Ironpeak |
| **Dungeon** | Ancient Depths Lantai 1–5 (1 Boss) | Lantai 6–15 (Total 3 Boss) |
| **Karakter** | Level 1–10, 5 Atribut, kustomisasi dasar, 2 slot equipment | Level 1–50, kustomisasi penuh, slot equipment lengkap |
| **Combat** | Turn-based 4 aksi, Opsi 1C (Gabung Bantu), 5A (Revive), 3A (Individual Drop) | Tambahan status effect, lebih banyak variasi monster & pola Boss |
| **Life Sim** | Shared Farming (2–3 tanaman, timestamp offline) | + Fishing, Mining, Woodcutting, Gathering, Cooking, Crafting, Animal Raising |
| **Housing & NPC** | 1 Rumah + Shared Storage + 1 NPC Toko | Upgrade rumah, dapur, crafting station, furnitur, jadwal NPC & quest cerita |
| **Ekonomi** | Personal Gold + Household Gold + sumbangan | Toko bertingkat, upgrade kebun/rumah bertahap |

---

*Dokumen ini menjadi acuan resmi Fase 1. Perubahan mekanik yang sudah disetujui hanya akan dilakukan atas persetujuan bersama.*
