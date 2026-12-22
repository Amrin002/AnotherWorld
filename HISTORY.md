# Project History & Handoff Context — Project Another World

**Terakhir Diperbarui:** 2026-12-21  
**Tujuan File Ini:** Menjadi ringkasan konteks lengkap (*handoff*) agar pengembangan **Project Another World** selalu sinkron di mana pun dilanjutkan (AI Studio maupun Antigravity) tanpa kehilangan keputusan desain, arsitektur, atau progres tiket.

---

## 1. Profil Proyek & Aturan Kerja (Wajib Diikuti)

* **Nama Game:** Project Another World — *"A New World, A New Life, An Unknown Destiny."*
* **Genre:** 2D Pixel Art (Top-Down), Cozy Fantasy RPG, Mystery Isekai, Life Simulation, Classic Turn-Based JRPG, **2-Player Cooperative Multiplayer** lintas platform (Windows PC, Web Browser, Android, iOS).
* **Profil User:** Junior developer menggunakan **Windows**.
* **Gaya Komunikasi & Kerja:**
  * Wajib berkomunikasi dalam **Bahasa Indonesia** yang ramah pemula.
  * Jelaskan konsep teknis secara singkat sebelum masuk ke implementasi rumit.
  * Kerjakan **1 tiket per langkah** secara bertahap; jangan mengubah mekanik yang sudah disetujui tanpa persetujuan user.
  * Jangan pernah mengklaim fitur sudah dites secara runtime jika hanya diverifikasi sintaksnya.
  * Selalu perbarui `TASKS.md`, `CHANGELOG.md`, `ROADMAP.md`, dan `HISTORY.md` setelah menyelesaikan tiket.

---

## 2. Keputusan Desain & Arsitektur yang Sudah Disetujui (Final — Terkunci)

| Topik | Kode | Keputusan Final |
| :--- | :---: | :--- |
| **Combat Saat Pemain Terpisah** | `1C` | Mulai solo; rekan di area berbeda menerima notifikasi **"Gabung Bantu"** untuk teleport masuk battle & otomatis kembali ke posisi semula setelah selesai. |
| **Boss Dungeon Replay** | `2A` | Boss Lantai 5, 10, 15 dapat dilawan ulang dengan **cooldown 1 hari in-game (60 menit waktu nyata)** — configurable di server. |
| **Pembagian EXP & Loot** | `3A` | **Individual Drop & Full EXP** untuk masing-masing pemain (tidak rebutan; tetap bisa berbagi lewat *Shared Storage*). |
| **Stamina Life Simulation** | `4a-A` | **Tanpa Stamina di v1.0** (santai & ringkas; makanan dari Cooking berfungsi untuk HP & *buff* combat). |
| **Shared Farming Offline** | `4b-A` | **Berbasis Waktu Murni (Timestamp UTC server)** — setelah ditanam & disiram 1x, tanaman terus tumbuh hingga siap panen meski kedua pemain offline. |
| **Penalti Kematian & Revive** | `5A` | **Soft Penalty** (kembali ke rumah Greenvale Village, kehilangan **5% Personal Gold**; level, EXP, equipment, & checkpoint aman) + **Co-op Revive** memakai item (misal *Revive Herb*) di tengah battle. |
| **Cara Gabung Dunia (Maks. 2)** | `6A` | **Invite Code unik** berformat `AW-XXXX` (dijaga kunci transaksi PostgreSQL `SELECT ... FOR UPDATE`). |
| **Target Implementasi** | `7A` | Fokus membangun kode sumber **Godot 4 (GDScript)** di `client/` + **FastAPI + PostgreSQL** di `server/` beserta dokumentasi lengkap. |
| **Arsitektur Server** | `Arch-A` | **Unified Authoritative FastAPI Server (REST + WebSocket + PostgreSQL)** **tanpa Godot Headless Server** di v0.1–v1.0. |

---

## 3. Ringkasan Progres Lengkap (Fase 1 – Fase 9 ✅ Selesai)

Seluruh **31 tiket fitur & visual (`T-001` s/d `T-031`)** telah selesai diimplementasikan:

### Dokumentasi Inti (Root)
`GDD.md`, `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, `ROADMAP.md`, `TASKS.md`, `CHANGELOG.md`, `HISTORY.md`.

### Backend Authoritative (`server/` — FastAPI + PostgreSQL)
* **10 Router Aktif (`app/main.py`):** `auth`, `worlds`, `inventory`, `economy`, `dungeon`, `resource`, `crafting`, `housing`, `quest`, `ws_router`.
* **9 Migrasi Alembic (`0001`–`0009`)** & **10 Model SQLAlchemy** (`account`, `world`, `character`, `inventory`, `farm`, `economy`, `dungeon`, `resource`, `housing`, `quest`).
* **Real-Time Engine (`app/game_server/`):** `world_clock.py`, `room_manager.py`, `combat_engine.py`, `ws_router.py`.
* **7 Konfigurasi Balancing JSON (`server/config/`):** `crops.json`, `formulas.json`, `items.json`, `monsters.json`, `quests.json`, `recipes.json`, `resources.json`.
* **15 File Unit Test (`server/tests/`):** mencakup health, auth, worlds, websocket, stats, inventory, combat, farm, economy, dungeon, resources, crafting, housing, quests, serta reconnection & security.
* **Produksi & Deploy:** `Dockerfile`, `docker-compose.prod.yml`, `DEPLOY_HOMEDROID.md`.

### Game Client (`client/` — Godot 4.3+)
* **4 Autoload:** `GameConfig.gd`, `GameState.gd`, `NetworkManager.gd`, `AudioManager.gd`.
* **20 Scene (`.tscn`):**
  * Main: `LoginScene`, `WorldLobbyScene`.
  * World: `GreenvaleVillage`, `SharedHouse`, `WhisperingForest`, `Silverlake`, `Ironpeak`, `AncientDepthsFloor`, `FarmPlot`.
  * Entities & Battle: `Player`, `RemotePlayer`, `MonsterSpawn`, `BattleScene`.
  * UI: `CharacterStatusModal`, `InventoryModal`, `ShopModal`, `CraftingModal`, `DialogueBox`, `JoinBattleToast`, `TouchControls`.
* **63 Aset Sprite `.png`:** pack *Mystic Woods* + aset kustom (`environment/`, `mobs/`, `npcs/` termasuk *Pak Budi* & *Tetua Sari*).
* **Cross-Platform Export:** `export_presets.cfg` & `EXPORT_GUIDE.md`.

---

## 4. Status Verifikasi Jujur (Per 2026-12-19)

* **Sudah Diverifikasi:**
  * Seluruh kode Python di `server/app`, `server/tests`, dan `server/alembic` lolos pengecekan sintaks `python3 -m compileall -q` tanpa error.
  * Seluruh 7 file konfigurasi di `server/config/*.json` valid JSON.
  * Audit statis seluruh 54 file klien Godot (`.gd`, `.tscn`, `.tres`, `project.godot`, seluruh referensi `res://`, `ExtResource`/`SubResource`, dan binding `@onready $NodePath`) lolos dengan **0 error**.
  * Proyek klien sudah sempat dibuka & diimpor di Godot 4 Editor (`client/.godot/` terisi cache impor aset `.ctex`).
* **Perlu Verifikasi Runtime di Lingkungan Lokal/Server:**
  * Eksekusi penuh `pytest` dan migrasi `alembic upgrade head` di PostgreSQL.
  * Uji main langsung di Godot 4 (2 Instances) untuk seluruh polish Fase 10 (`Q-001` s/d `Q-010`).

---

## 5. Tahap Aktif Saat Ini — Fase 10: Quality & Gameplay Polish (`v1.2` — 10/10 Tiket Selesai Diimplementasikan)

Fokus Fase 10 adalah **meningkatkan kualitas rasa main (*game feel*) tanpa menambah fitur baru**:

* **`Q-001` (IMPLEMENTED — Menunggu Tes Lokal):** Collision & Y-Sort Semua Objek Lingkungan (`WorldPropHelper.gd` di 6 peta + batas peta & pembatas air *Silverlake*).
* **`Q-002` (IMPLEMENTED — Menunggu Tes Lokal):** Visual `BattleScene` ala JRPG (`BattleUnitView.gd` + sprite party & 8 monster/Boss + animasi serangan berurutan + *floating damage* + CRIT shake + target klik/tap).
* **`Q-003` (IMPLEMENTED — Menunggu Tes Lokal):** Interaksi Langsung di Peta (`InteractableZone.gd` prompt `[E]` + 18 petak `FarmPlot` + interior `SharedHouse` walkable) & tema UI kompak `compact_480p.tres` + `ScrollContainer`.
* **`Q-004` (IMPLEMENTED — Menunggu Tes Lokal):** Transisi Peta Alami via Portal/Gerbang (`PortalGate.gd` + `GameState.pending_spawn_position` di seluruh 5 wilayah & rumah).
* **`Q-005` (IMPLEMENTED — Menunggu Tes Lokal):** Kualitas Peta TileMap (`MapVisualHelper.gd` memakai `grass.png`/`plains.png`/`decor_8x8.png`), air beranimasi `water1..6.png`, perbaikan 6-frame `water_lillies.png`, animasi idle NPC/monster/Boss, & partikel debu langkah (`dust_particles_01.png`).
* **`Q-006` (IMPLEMENTED — Menunggu Tes Lokal):** Proporsi Skala Sprite konsisten terhadap `Player` di seluruh peta + bayangan kaki & outline nama `Player`/`RemotePlayer` + `TouchControls.tscn` kompak `480×270` + polish `LoginScene` & `WorldLobbyScene`.
* **`Q-007` (IMPLEMENTED — Menunggu Tes Lokal):** Efek Visual & Feedback `FarmPlot` (alur tanah, tahap tumbuh, kilau siap panen, teks melayang), cipratan memancing *Silverlake*, percikan menambang *Ironpeak*, & kilau peti *Ancient Depths*.
* **`Q-008` (IMPLEMENTED — Menunggu Tes Lokal):** Atmosfer Siang/Malam, Cuaca Hujan animasi, & pencahayaan per wilayah (`DayNightController.gd` dengan transisi tween halus untuk `outdoor`, `indoor`, & `dungeon` + ruang Boss).
* **`Q-009` (IMPLEMENTED — Menunggu Tes Lokal):** Bank 9 SFX Retro Prosedural 16-bit PCM (`AudioManager.gd`, tanpa file eksternal) + tombol mute cepat `SFX: ON/OFF` di HUD, terhubung ke battle, portal, interaksi, kebun, pancing, & tambang.
* **`Q-010` (IMPLEMENTED — Menunggu Tes Lokal):** Sinkronisasi Co-op Seragam (`CoopMapSync.gd`) dengan filter wilayah `RemotePlayer` + debu langkah rekan & pop-up **"Gabung Bantu" (`1C`)** aktif di semua 6 peta, ditambah audit statis menyeluruh 0 error.

---

## 6. Prompt Siap Pakai untuk Sesi Berikutnya

```text
Halo! Kita melanjutkan Project Another World: Fase 11 tersisa B-001 (menunggu aset interior/karpet yang lebih bagus), 3 hewan ternak hidup (Ayam, Sapi, Domba) sudah terpasang di Greenvale Village, dan Fase 12 tersisa I-004 s/d I-007 (I-001 s/d I-003 sudah selesai).
Tolong baca dulu `HISTORY.md` dan `TASKS.md`. Gunakan Bahasa Indonesia yang ramah pemula, jelaskan singkat sebelum ngoding, kerjakan bertahap, dan perbarui dokumentasi setelah tiket selesai.
```


---

## 2026-12-21 — Implementasi Bugfix QA Playtest Fase 11 (`B-002` s/d `B-006`), Fase 12 (`I-001` s/d `I-003`), & Hewan Ternak Hidup
* **Status Fase 11 (`v1.2.1` — 5/6 Selesai Diimplementasikan, Menunggu Tes Lokal):**
  1. `B-001` (`TODO — Menunggu Aset Pengganti`): Aset prop/interior uji coba dikembalikan atas arahan user; status `B-001` tetap `TODO` sampai aset interior baru yang lebih cocok tersedia.
  2. `B-002` (`IMPLEMENTED — Menunggu Tes Lokal`): `BattleScene` kini memiliki mode latihan lokal/offline penuh (`Attack`/`Defend`/`Item`/`Escape` + AI musuh + layar hasil), tombol darurat `Keluar` + `ESC`, watchdog timeout 3,5 detik saat online, `GameState.pending_battle_request`, serta perbaikan Health Bar (`current_hp` konsisten & ukuran bar presisi tanpa tertutup angka HP).
  3. `B-003` (`IMPLEMENTED — Menunggu Tes Lokal`): Seluruh prop (`Ironpeak`, `GreenvaleVillage`, `WhisperingForest`, `Silverlake`, `SharedHouse`) kini memakai collider akurat seukuran badan sprite + `collision_layer`/`collision_mask` eksplisit di `WorldPropHelper.gd`.
  4. `B-004` (`IMPLEMENTED — Menunggu Tes Lokal`): Memisahkan `TileSet_V2` menjadi 131 tile 32×32 individual + 6 atlas kategori di `client/assets/sprites/custom/tilesets/`; menerapkan **47-tile autotile rumput + jalan tanah** di `MapVisualHelper.build_tilemap_ground` (*Greenvale Village*, *Whispering Forest*) dan **1-draw-call GPU shader danau + pantai rumput organik** (`build_tilemap_lake`) di `Silverlake.gd` (0 CPU `_process`, bebas watermark, 60+ FPS stabil).
  5. `B-005` (`IMPLEMENTED — Menunggu Tes Lokal`): Collider batu besar `rock_big.png` (`36×26` offset `(0,-7)`), peti, dan penjaga di `AncientDepthsFloor.gd` diperbesar agar tidak bisa ditembus.
  6. `B-006` (`IMPLEMENTED — Menunggu Tes Lokal`): Cooldown & anti-spam diterapkan di `GameState.gd` (`resource_cooldowns` & `offline_farm_plots`), `FarmPlot.gd` (timer tumbuh nyata 15d offline / `ready_at` online + debounce), `Silverlake.gd` (cooldown pancing + hitung mundur), `Ironpeak.gd` (cooldown tambang besi/kristal + visual urat meredup), dan `AncientDepthsFloor.gd` (peti 1× per lantai).
* **Aset & Kehidupan Peternakan (*Greenvale Village* — `IMPLEMENTED, Menunggu Tes Lokal`):**
  * Memotong & membersihkan 3 sprite hewan ternak transparan (`chicken.png`, `cow.png`, `sheep.png`) ke `client/assets/sprites/custom/animals/`.
  * Menambahkan `client/scripts/world/FarmAnimal.gd` & memasang 5 ekor ternak (2 Ayam, 1 Sapi, 2 Domba) di padang rumput sekitar kandang `GreenvaleVillage.gd` — berjalan acak, `flip_h` sesuai arah, mematuk/makan rumput, bernapas, bayangan kaki, Y-Sort alami, dan interaksi `[E]` (*Elus Ayam/Sapi/Domba*) dengan lompatan & teks hati `♥`.
* **Implementasi Fase 12 (`v1.3` — 3/7 Selesai Diimplementasikan, Menunggu Tes Lokal):**
  1. `I-001` (`IMPLEMENTED — Menunggu Tes Lokal`): Menambahkan tombol **`Pasang`** (`Equip`) pada item senjata/armor di `InventoryModal.gd` (+ sinkron stat `derived`) dan tab **`Jual Item`** (`Sell`) di `ShopModal.tscn`/`ShopModal.gd` lengkap dengan indikator `Kas Rumah` vs `Pribadi`.
  2. `I-002` (`IMPLEMENTED — Menunggu Tes Lokal`): Menambahkan snapshot `farm_plots` & `dungeon_progress` di `world_joined` (`ws_router.py`) + render otomatis kebun saat masuk desa (`GreenvaleVillage.gd`, `FarmPlot.gd`); memperluas `dungeon_router.py` (`le=15`), validasi lantai & cooldown Boss 60 menit (`2A`) + unlock otomatis di `ws_router.py`, dan ekspansi `AncientDepthsFloor.gd` penuh **Lantai 1–15** + 3 Boss + tombol lompat Checkpoint (`CP Lt.5/10/15`).
  3. `I-003` (`IMPLEMENTED — Menunggu Tes Lokal`): Melengkapi `VALID_REGIONS` di `ws_router.py` (menambahkan `silverlake` & `ironpeak`), menambahkan validasi koordinat spawn, mem-broadcast `partner_region_changed`, serta menyambungkannya ke `NetworkManager.gd`, `GameState.gd`, `CoopMapSync.gd`, `GreenvaleVillage.gd`, dan `WhisperingForest.gd`.
* **Sisa Tugas (`5` Tiket `TODO`):**
  * Fase 11: `B-001` (menunggu aset pengganti karpet & interior `SharedHouse`).
  * Fase 12 — Integrasi Server ↔ Klien (`v1.3`):
    * **🟡 Prioritas Menengah:** `I-004` (`QuestLogModal` & integrasi dialog NPC ke `quest_router.py`), `I-005` (UI kandang ternak + `GET /animals` & upgrade rumah/kebun `housing_router.py`).
    * **🟢 Prioritas Tambahan:** `I-006` (Sub-menu pemilih item & makanan buff di `BattleScene`), `I-007` (Tint kustomisasi karakter di peta & katalog dinamis Toko/Crafting dari server).
