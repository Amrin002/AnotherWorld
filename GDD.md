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
* **Genre:** Fantasy RPG, Mystery Isekai, Open World, Life Simulation, **Real-Time Action RPG (Top-Down)**, Cooperative Multiplayer (2 Pemain). *(Revisi v1.5 dari Turn-Based JRPG atas persetujuan user).*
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
3. **Combat & Progresi:** Kalahkan monster/boss langsung di peta dalam pertarungan **Real-Time Action RPG** (serang, *knockback*, manajemen *Combat Stamina*, dan *Quick-Slot Potion*), dapatkan EXP, *Personal Gold*, dan material langka.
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

### 3.2 Prinsip Narasi (Mystery Isekai — *Aetheria*, Lihat `STORY_BIBLE.md`)
* Dunia **Aetheria** mengusung premis **"Dunia yang Tidak Mengingat Masa Lalunya"** dengan nuansa **Balanced** (hangat & santai di desa + konflik faksi & petualangan di luar desa) dan misteri *World Echo* **Ringan** sebagai penemuan bertahap.
* Cerita dibagi dalam 6 babak (*Prologue – Arc 5*) dengan **3 Ending Utama + 1 Secret Ending**, **tanpa romance** (fokus pada Persahabatan Warga Lv. 1–5 & ikatan Co-op 2 pemain).
* **Minim cutscene paksa:** Pemain bebas menentukan ritme antara bertani, bersahabat dengan warga, dan mengikuti cerita utama maupun fragmen *World Echo* opsional.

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

## 5. Sistem Combat (Real-Time Action RPG — Revisi v1.5)

### 5.1 Mekanik Dasar (Simpel & Nyaman di PC + HP)
* Pertarungan berlangsung **langsung di peta wilayah & dungeon** tanpa berpindah ke layar battle terpisah (*ala Zelda / Stardew Valley*).
* **Kontrol Utama:**
  1. **Serang Langsung (`Space` / Klik Kiri / Tombol `Attack` Layar Sentuh):** Mengayunkan senjata ke arah hadap karakter (*Hitbox `Area2D`*) dengan animasi tebasan, jeda serangan (*attack cooldown*), dan efek dorong (**Knockback**) ke monster.
  2. **Combat Stamina:** Setiap ayunan senjata memotong **Stamina Combat** (regenerasi otomatis secara bertahap saat jeda/tidak menyerang, dan bisa dipercepat dengan makanan hasil *Cooking*).
  3. **Quick-Slot Item (`1`/`2`/`3` atau Tap Ikon HUD):** Meminum *Health Potion*, memakan hidangan *Cooking* (pemulih HP/Stamina & *buff* temporer), atau memakai *Revive Herb* langsung tanpa membuka menu.
  4. **Invulnerability Frames (`i-frames`):** Setelah terkena serangan monster, karakter mendapat jeda kebal singkat (~0,8 detik sambil berkedip) + *knockback* ringan agar tidak langsung tumbang dalam sekejap.
* **Peran Atribut AGI:** Di mode Action Combat, **AGI** mengurangi *attack cooldown* ringan dan meningkatkan kecepatan pemulihan *Combat Stamina* (selain peluang menghindar/kelincahan).

### 5.2 Kebijakan Sinkronisasi Co-op Saat Terpisah *(Revisi Opsi 1C — Action Co-op)*
* Jika kedua pemain berada di wilayah atau lantai dungeon yang sama, keduanya bisa **langsung mengeroyok monster & Boss secara real-time di 1 layar**.
* Jika rekan sedang berada di wilayah lain ketika pemain mulai menghadapi **Boss Dungeon (Lt. 5/10/15)**:
  1. Di layar rekan muncul notifikasi ringan: **"Rekan melawan Boss — [Teleport Bantu]"**.
  2. Jika rekan menekan **Teleport Bantu**, ia langsung berpindah ke lantai Boss untuk ikut bertarung bersama, lalu dapat kembali ke posisinya setelah selesai.
  3. Jika rekan mengabaikan notifikasi, ia tetap bebas melanjutkan aktivitas kebun/eksplorasinya.

### 5.3 Pembagian EXP & Loot *(Disetujui: Opsi 3A)*
* **Individual Drop & Full EXP:** Semua pemain yang ikut memberi damage atau berada di ruang Boss saat musuh kalah memperoleh **EXP penuh** dan masing-masing mendapat *roll loot* pribadi (masuk ke *Personal Inventory*).
* Tidak ada rebutan barang; jika ingin berbagi material atau equipment, pemain dapat menyimpannya di *Shared Storage*.

### 5.4 Sistem Kematian & Co-op Revive *(Disetujui: Opsi 5A)*
* **Status Downed & Co-op Revive di Peta:** Jika HP satu pemain mencapai `0`, ia masuk status **Downed/KO** di tempat (selama masa tunggu singkat). Rekan yang masih hidup dapat mendekat lalu menekan `[E]` memakai *Revive Herb* untuk membangkitkannya di tempat.
* **Soft Death Penalty (Kalah Total / Solo):** Jika semua pemain di area tumbang (atau masa tunggu *Downed* habis saat solo):
  * Kembali ke rumah di **Greenvale Village** dengan HP & Stamina pulih.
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

### 7.1 Aturan Stamina *(Opsi 4a-A + Revisi Combat Stamina v1.5)*
* **Life Simulation Bebas Stamina (`4a-A`):** Aktivitas bertani, menebang pohon, menambang, dan memancing tetap santai tanpa bar stamina yang memblokir aktivitas harian.
* **Combat Stamina (`v1.5`):** Bar stamina khusus dipakai saat **bertarung (Action Combat)** agar serangan tetap strategis (beregenerasi otomatis saat jeda). Makanan hasil **Cooking** berfungsi memulihkan HP/Stamina serta memberi *buff* sementara untuk combat & dungeon.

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
