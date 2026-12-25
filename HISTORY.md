# Project History & Handoff Context — Project Another World

**Terakhir Diperbarui:** 2026-12-25  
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
| **Sistem Combat (`v1.5`)** | `AC` | **Real-Time Action RPG** langsung di peta (Serang 4 arah + Knockback + Quick-Slot Potion + **Combat Stamina**), pola *Hybrid Authoritative* di FastAPI. *(Disetujui user 2026-12-23 menggantikan Turn-Based).* |
| **Combat Saat Pemain Terpisah** | `1C` | Di wilayah sama langsung keroyok bareng; saat 1 pemain lawan **Boss Dungeon**, rekan di area lain menerima notifikasi **"Teleport Bantu"** untuk langsung berpindah ke ruang Boss. |
| **Boss Dungeon Replay** | `2A` | Boss Lantai 5, 10, 15 dapat dilawan ulang dengan **cooldown 1 hari in-game (60 menit waktu nyata)** — configurable di server. |
| **Pembagian EXP & Loot** | `3A` | **Individual Drop & Full EXP** untuk masing-masing pemain (tidak rebutan; tetap bisa berbagi lewat *Shared Storage*). |
| **Stamina (Life Sim vs Combat)** | `4a-A` | **Life Simulation tanpa stamina** (bertani/pancing/tambang tetap santai); **Combat Stamina** dipakai khusus saat bertarung (regenerasi otomatis + bisa dipulihkan dengan makanan Cooking). |
| **Shared Farming Offline** | `4b-A` | **Berbasis Waktu Murni (Timestamp UTC server)** — setelah ditanam & disiram 1x, tanaman terus tumbuh hingga siap panen meski kedua pemain offline. |
| **Penalti Kematian & Revive** | `5A` | **Soft Penalty** (kembali ke rumah Greenvale Village, kehilangan **5% Personal Gold**; level, EXP, equipment, & checkpoint aman) + **Co-op Revive** memakai item (misal *Revive Herb*) di tengah battle. |
| **Cara Gabung Dunia (Maks. 2)** | `6A` | **Invite Code unik** berformat `AW-XXXX` (dijaga kunci transaksi PostgreSQL `SELECT ... FOR UPDATE`). |
| **Target Implementasi** | `7A` | Fokus membangun kode sumber **Godot 4 (GDScript)** di `client/` + **FastAPI + PostgreSQL** di `server/` beserta dokumentasi lengkap. |
| **Arsitektur Server** | `Arch-A` | **Unified Authoritative FastAPI Server (REST + WebSocket + PostgreSQL)** **tanpa Godot Headless Server** di v0.1–v1.0. |

---

## 3. Ringkasan Progres Lengkap (Fase 1 – Fase 9 ✅ Selesai)

Seluruh **31 tiket fitur & visual (`T-001` s/d `T-031`)** telah selesai diimplementasikan:

### Dokumentasi Inti (Root)
`GDD.md`, `STORY_BIBLE.md`, `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, `ROADMAP.md`, `TASKS.md`, `CHANGELOG.md`, `HISTORY.md`.

### Backend Authoritative (`server/` — FastAPI + PostgreSQL)
* **10 Router Aktif (`app/main.py`):** `auth`, `worlds`, `inventory`, `economy`, `dungeon`, `resource`, `crafting`, `housing`, `quest`, `ws_router`.
* **10 Migrasi Alembic (`0001`–`0010`)** & **10 Model SQLAlchemy** (`account`, `world`, `character`, `inventory`, `farm`, `economy`, `dungeon`, `resource`, `housing`, `quest`).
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
  * UI: `CharacterStatusModal`, `InventoryModal`, `ShopModal`, `QuestLogModal`, `CraftingModal`, `DialogueBox`, `JoinBattleToast`, `TouchControls`.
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
Halo! Kita melanjutkan Project Another World: **Fase 15 (`v1.6` — `AC-006`–`AC-010`) kini `5/5` Selesai Diimplementasikan (Menunggu Tes Lokal)** bersama Fase 12 (`7/7`) & Fase 16 (`6/6`), dan **Fase 17 `ST-001` (`STORY_BIBLE.md` — Dunia Aetheria)** sudah `DONE` serta disimpan rapi untuk dilanjutkan kapan saja! Kita siap melanjutkan ke **`ST-002` (Backend Progresi Story Arc, Afinitas NPC & World Echo)**, atau sisa aset/visual (`B-001`/`B-004` & Fase 13 `G-001`–`G-004`).
Tolong baca dulu `HISTORY.md` dan `TASKS.md`. Gunakan Bahasa Indonesia yang ramah pemula, jelaskan singkat sebelum ngoding, kerjakan bertahap, dan perbarui dokumentasi setelah tiket selesai.
```


---

## 2026-12-21 — Implementasi Bugfix QA Playtest Fase 11 (`B-002` s/d `B-006`), Fase 12 (`I-001` s/d `I-003`), & Hewan Ternak Hidup
* **Status Fase 11 (`v1.2.1` — 3 `DONE`, 2 Belum Tes, 2 Mencari Aset Baru):**
  1. `B-001` (`TODO — Menunggu Aset Pengganti`): Aset prop/interior uji coba dikembalikan atas arahan user; status `B-001` tetap `TODO` sampai aset interior baru yang lebih cocok tersedia.
  2. `B-002` (`DONE`): `BattleScene` kini memiliki mode latihan lokal/offline penuh (`Attack`/`Defend`/`Item`/`Escape` + AI musuh + layar hasil), tombol darurat `Keluar` + `ESC`, watchdog timeout 3,5 detik saat online, `GameState.pending_battle_request`, serta perbaikan Health Bar (`current_hp` konsisten & ukuran bar presisi tanpa tertutup angka HP).
  3. `B-003` (`DONE`): Seluruh prop (`Ironpeak`, `GreenvaleVillage`, `WhisperingForest`, `Silverlake`, `SharedHouse`) kini memakai collider akurat seukuran badan sprite + `collision_layer`/`collision_mask` eksplisit di `WorldPropHelper.gd`.
  4. `B-004` (`TODO — Mencari Aset Baru`): Implementasi sementara `TileSet_V2` sudah terpasang, namun status dibuka kembali untuk mencari aset rumput & air baru yang lebih cocok sesuai arahan user.
  5. `B-005` (`IMPLEMENTED — Menunggu Tes Lokal`): Collider batu besar `rock_big.png` (`36×26` offset `(0,-7)`), peti, dan penjaga di `AncientDepthsFloor.gd` diperbesar agar tidak bisa ditembus.
  6. `B-006` (`DONE`): Cooldown & anti-spam diterapkan di `GameState.gd` (`resource_cooldowns` & `offline_farm_plots`), `FarmPlot.gd` (timer tumbuh nyata 15d offline / `ready_at` online + debounce), `Silverlake.gd` (cooldown pancing + hitung mundur), `Ironpeak.gd` (cooldown tambang besi/kristal + visual urat meredup), dan `AncientDepthsFloor.gd` (peti 1× per lantai).
  7. `B-007` (`IMPLEMENTED — Belum Tes`): Memperbaiki EXP tidak masuk ke Panel Status & alokasi stat gagal di mode offline maupun online (`ws_router.py` mengirim `current_exp`/`exp_to_next_level`/`stat_points`/`derived` lengkap, `GameState.gd` menyinkronkan `self_character` + rumus `formulas.json` + `allocate_offline_stats` + perbaikan kunci `physical_atk`, `CharacterStatusModal.gd` mendukung `-1/+1` & simpan offline/online + refresh server otomatis, serta bar `Lv. / EXP` & badge `(+Stat!)` di `ActionCombatHUD.gd`).
* **Aset & Kehidupan Peternakan (*Greenvale Village* — `IMPLEMENTED, Menunggu Tes Lokal`):**
  * Memotong & membersihkan 3 sprite hewan ternak transparan (`chicken.png`, `cow.png`, `sheep.png`) ke `client/assets/sprites/custom/animals/`.
  * Menambahkan `client/scripts/world/FarmAnimal.gd` & memasang 5 ekor ternak (2 Ayam, 1 Sapi, 2 Domba) di padang rumput sekitar kandang `GreenvaleVillage.gd` — berjalan acak, `flip_h` sesuai arah, mematuk/makan rumput, bernapas, bayangan kaki, Y-Sort alami, dan interaksi `[E]` (*Elus Ayam/Sapi/Domba*) dengan lompatan & teks hati `♥`.
* **Implementasi Fase 12 (`v1.3` — ✅ 7/7 Selesai Diimplementasikan, Menunggu Tes Lokal):**
  1. `I-001` (`IMPLEMENTED — Menunggu Tes Lokal`): Menambahkan tombol **`Pasang`** (`Equip`) pada item senjata/armor di `InventoryModal.gd` (+ sinkron stat `derived`) dan tab **`Jual Item`** (`Sell`) di `ShopModal.tscn`/`ShopModal.gd` lengkap dengan indikator `Kas Rumah` vs `Pribadi`.
  2. `I-002` (`IMPLEMENTED — Menunggu Tes Lokal`): Menambahkan snapshot `farm_plots` & `dungeon_progress` di `world_joined` (`ws_router.py`) + render otomatis kebun saat masuk desa (`GreenvaleVillage.gd`, `FarmPlot.gd`); memperluas `dungeon_router.py` (`le=15`), validasi lantai & cooldown Boss 60 menit (`2A`) + unlock otomatis di `ws_router.py`, dan ekspansi `AncientDepthsFloor.gd` penuh **Lantai 1–15** + 3 Boss + tombol lompat Checkpoint (`CP Lt.5/10/15`).
  3. `I-003` (`IMPLEMENTED — Menunggu Tes Lokal`): Melengkapi `VALID_REGIONS` di `ws_router.py` (menambahkan `silverlake` & `ironpeak`), menambahkan validasi koordinat spawn, mem-broadcast `partner_region_changed`, serta menyambungkannya ke `NetworkManager.gd`, `GameState.gd`, `CoopMapSync.gd`, `GreenvaleVillage.gd`, dan `WhisperingForest.gd`.
  4. `I-004` (`IMPLEMENTED — Belum Tes`): Membangun **`QuestLogModal.tscn` + `QuestLogModal.gd`** bergaya perkamen & kayu berukir (`CozyUiThemeHelper`, panggung potret *Tetua Sari* & *Pak Budi*, tab `Semua`/`Aktif`/`Lore`, terima misi & klaim hadiah EXP/Level/Gold/Lore, fallback offline aman), memperkaya `quest_service.py` (`list_world_quests`, *lore gating*, info level/derived) + `quest_router.py` (validasi `quest_code`, kunci `FOR UPDATE` pada `Character`, broadcast WS `quests_updated`) + `ws_router.py` (snapshot `quests` di `world_joined`), menyambungkannya ke HUD tombol **`Misi`**, interaksi *Tetua Sari*, & pintasan **`Misi (!)`** di Toko *Pak Budi*, serta memperluas `server/tests/test_quests.py`.
  5. `I-005` (`IMPLEMENTED — Belum Tes`): Membangun sistem penuh **Peternakan Co-op, Offline Progression, & Housing/Farm Upgrades** — migrasi `0010_animal_care_fields.py` (`happiness`, `last_fed_at`), item `egg`/`milk`/`wool`/`animal_feed` di `items.json`, `GET /animals`, `POST /animals/{id}/feed`, `GET /housing/status`, kunci `SELECT ... FOR UPDATE` pada `World` & `WorldAnimal` (anti-duplikasi), akumulasi produksi offline UTC, broadcast WS `animals_updated`/`housing_updated` + snapshot `world_joined`, `BarnModal.gd` (beli ayam/domba/sapi, beri makan, kondisi & klaim), `HousingUpgradeModal.gd` (upgrade rumah/kebun Lv.1–5 memakai `Household Gold`), ekspansi fisik 6 petak kebun Lv.2+ di `GreenvaleVillage.gd`, dan fasilitas fisik interaktif di `SharedHouse.gd` (Ranjang Lv.2, Meja Alkimia Lv.3, Perapian Lv.4, Altar Lv.5).
  6. `I-006` (`IMPLEMENTED — Belum Tes`, melalui `AC-003`): Quick-Slot item (`[1] Pot`, `[2] Sup`, `[3] Herb`).
  7. `I-007` (`I-007A`–`I-007D` — `IMPLEMENTED — Belum Tes`): Menambahkan pewarnaan palet piksel rambut & pakaian (`CharacterAppearanceHelper.gd`) yang tersinkron di seluruh 6 wilayah & real-time ke pemain ke-2 (`partner_appearance_updated`, validasi hex/outfit server, perbaikan `list_equipment` di `ws_router.py`); katalog toko dinamis dari server (`GET /shop/catalog`, kunci transaksi `FOR UPDATE`, `economy_updated`, fallback offline aman di `ShopModal.gd`); katalog crafting dinamis dari server (`GET /recipes` dengan stok gabungan Personal + Shared, `shared_storage_updated`, fallback offline aman di `CraftingModal.gd` & `InventoryModal.gd`); serta suite pengujian integrasi `server/tests/test_i007_integration.py`.
* **Implementasi Fase 14 — Real-Time Action RPG Combat (`v1.5` — 3 `DONE`, 2 Belum Tes):**
  1. `AC-001` (`DONE`): Input `attack` (`Space`/`J`/Klik Kiri via `_unhandled_input` + `modal_check`), animasi pedang 4 arah (`player.png` baris `6/7/8`), *slash arc VFX*, `AttackHitbox`, **Combat Stamina** + regenerasi otomatis, *knockback* & *i-frames* 0,8d, SFX `"slash"`/`"hurt"`, tombol **`Serang`** di `TouchControls.tscn`, dan **`ActionCombatHUD.gd`** (HP/Stamina/Buff) di seluruh 6 peta.
  2. `AC-002` (`DONE`): Menambahkan `ActionEnemy.gd` (katalog 8 monster & 3 Boss, AI *Idle/Patrol → Chase → Telegraph `!` → Attack → Hurt/Knockback → Dead/Respawn*, mini HP bar + Boss HP banner), mengonversi `MonsterSpawn.gd` (*Whispering Forest*) dan seluruh ruangan *Ancient Depths Lt. 1–15* (`AncientDepthsFloor.gd`) menjadi pertarungan real-time langsung di peta dengan buka tangga otomatis saat penjaga kalah.
  3. `AC-003` (`IMPLEMENTED — Belum Tes`, sekaligus memenuhi `I-006`): Menambahkan **Quick-Slot HUD** (`[1] Pot`, `[2] Sup`, `[3] Herb`) lewat keyboard `1`/`2`/`3` atau tap tombol untuk pulih HP/Stamina + *buff* ATK/DEF 25d, serta status **Downed/KO** (pose baris 9 `player.png` + overlay hitung mundur & *Soft Death Penalty* `-5% Personal Gold` kembali ke *Greenvale Village* sesuai `5A`).
  4. `AC-004` (`DONE`): Membangun mesin *Hybrid Authoritative* di server (`action_combat_engine.py`, `room_manager.py`, `ws_router.py`) beserta sinkronisasi penuh klien (`NetworkManager.gd`, `GameState.gd`, `Player.gd`, `RemotePlayer.gd`, `ActionEnemy.gd`, `CoopMapSync.gd`, `MonsterSpawn.gd`, `WhisperingForest.gd`, `AncientDepthsFloor.gd`, `GreenvaleVillage.gd`) — mencakup validasi jarak/cooldown/stamina, HP & kill monster/Boss otoritatif, **Individual Drop & Full EXP (`3A`)**, **Boss Cooldown 60 menit (`2A`)**, **Co-op Revive Herb (`5A`)** via `[E]`/`3`, serta animasi tebasan rekan real-time.
  5. `AC-005` (`IMPLEMENTED — Belum Tes`): Memperbarui `JoinBattleToast.gd` & `ws_router.py` untuk notifikasi **`1C` "Teleport Bantu Boss"** langsung ke lantai Boss `AncientDepthsFloor.tscn` (sambil menjaga `BattleScene.tscn` lama sebagai arsip fallback), serta menambahkan 7 unit test server di `server/tests/test_action_combat.py`.
* **Implementasi Fase 15 — Action Combat v2 (`v1.6` — ✅ `5/5` Selesai Diimplementasikan, Belum Tes):**
  1. `AC-006` (`IMPLEMENTED — Belum Tes`): Membuat 10 sprite senjata pixel-art 20×20 transparan di `client/assets/sprites/custom/weapons/` (`wooden_sword`, `iron_blade`, `forest_staff`, `ancient_relic_blade`, `goblin_dagger`, `goblin_bow`, `shaman_staff`, `stone_club`, `obsidian_greatsword`, `abyssal_scythe`), menambahkan `WeaponVisualHelper.gd`, serta memasang & menganimasikan senjata aktif di tangan `Player.gd` & `RemotePlayer.gd` (posisi tepat di tangan `y ≈ +9`, skala `0.72`, cermin horizontal simetris penuh kiri/kanan saat diam & menebas, VFX tebasan/skill sejajar badan, sinkron `InventoryModal.gd`, `GameState.gd`, & `ws_router.py` + bonus ATK/DEF equipment di server).
  2. `AC-007` (`IMPLEMENTED — Belum Tes`): Memperbarui `ActionEnemy.gd` + menambahkan `EnemyProjectile.gd` & 4 SFX baru di `AudioManager.gd` dengan 5 gaya serangan unik (`slime_ram`, `claw_swipe`, `weapon_slash`, `heavy_smash`, `ranged_shot`), zona bahaya tanah (*ground telegraph*), gerakan berjalan ritmis, serta overlay senjata simetris khusus pada Boss bertangan kosong (*Ancient Guardian* & *Abyssal Overlord*) tanpa menumpuk senjata bawaan sprite mob lain.
  3. `AC-008` (`IMPLEMENTED — Belum Tes`): Menambahkan stat **Mana (MP)** (`max_mp = 30 + Level*4 + INT*8`, `mp_regen = 4.0 + INT*0.45`) & **aturan minimum `INT >= 10` untuk Magic** di server (`formulas.json`, `stats_service.py`, `worlds_schemas.py`) dan klien (`GameState.gd`, `CharacterStatusModal.gd`, `ActionCombatHUD.gd`, `Player.gd`, `PlayerProjectile.gd`, `AudioManager.gd`, `project.godot`) beserta 3 Skill/Magic: `[Q] Whirlwind Slash` (Stamina, bebas INT), `[R] Fireball` (22 MP, wajib `INT >= 10`), dan `[F] Healing Light` (28 MP, wajib `INT >= 10`).
  4. `AC-009` (`IMPLEMENTED — Belum Tes`): Menambahkan 4 monster baru (`blue_slime`, `goblin_archer`, `fire_slime`, `goblin_shaman` — total 12 monster di `monsters.json` & `ActionEnemy.gd`), memperluas spawn *Whispering Forest* menjadi 5 mob, menerapkan wave multi-mob deterministik Lt. 1–15 + varian *Elite* beraura & depth scaling progresif (`action_combat_engine.py`, `AncientDepthsFloor.gd`), gerbang tangga/unlock lantai setelah seluruh wave habis, serta **Boss Phase 2 Enrage** (`<= 50% HP`: `ATK ×1,25`, aura merah, proyektil kipas 3 arah, & judul Boss HP Banner).
  5. `AC-010` (`IMPLEMENTED — Belum Tes`): Menyambungkan Skill/Magic, MP & regenerasi MP, serta multi-mob dungeon ke server *Hybrid Authoritative* (`room_manager.py`, `action_combat_engine.py`, `ws_router.py`) dan klien co-op (`NetworkManager.gd`, `GameState.gd`, `Player.gd`, `PlayerProjectile.gd`, `RemotePlayer.gd`, `CoopMapSync.gd`) dengan validasi server `INT >= 10`, cooldown, Fireball 2 fase anti-cheat, penyembuhan co-op `Healing Light` radius `135px`, VFX skill rekan real-time, serta suite pengujian `server/tests/test_action_combat_v2.py` (`11/11` tes Combat v1 & v2 lulus).
* **Implementasi Fase 16 — Greenvale Village Overhaul (`v1.7` — `6/6` Selesai Diimplementasikan, Menunggu Tes Lokal):**
  1. `V-001` (`IMPLEMENTED — Belum Tes`): Membuat 24 aset sprite pixel-art transparan di `client/assets/sprites/custom/village/` (pondok biru/jerami, gudang kayu, tenda, air mancur, lampu jalan, bangku, papan arah, tikar piknik, sarang lebah, tong/peti, jerami, bak air, kotak surat, dermaga, perahu, pohon daun emas, bunga, jamur merah, alang-alang, cobblestone seamless, pagar H/V, dan api unggun).
  2. `V-002` (`IMPLEMENTED — Belum Tes`): Menambahkan `MapVisualHelper.build_tilemap_water_mask()` dan menata ulang `GreenvaleVillage.tscn` + `GreenvaleVillage.gd` menjadi `768×512` dengan Alun-alun Cobblestone + Air Mancur Batu, Rumah Bersama `(176, 112)` (spawn default `(176, 152)` tetap kompatibel), Pondok *Tetua Sari*, Pondok Toko *Pak Budi*, Gudang Kayu, Kebun Bersama 6×3 (`4b-A`) berpagar rapi, Peternakan Berpagar + 6 ternak hidup, serta Sungai Desa Tenggara + dermaga walkable + perahu + perkemahan dan 3 portal wilayah.
  3. `V-003` (`IMPLEMENTED — Belum Tes`): Menambahkan `client/scripts/world/VillageAmbienceController.gd` (batched `_draw()` + `_VillageWarmGlow` additive ringan 60+ FPS) untuk asap cerobong, percikan & riak air mancur, lebah, kupu-kupu, api unggun & percikan bara, kilau sungai, perahu bergoyang lembut, serta pendar hangat lampu/jendela/kunang-kunang malam otomatis sesuai `GameState.world_clock["phase"]`.
  4. `V-004` (`IMPLEMENTED — Belum Tes`): Membuat 3 sprite warga baru (`bima_gardener.png`, `rina_rancher.png`, `kakek_darto.png`), menambahkan `client/scripts/world/VillageNPC.gd` (patroli santai aman, animasi jalan/bernapas, menoleh saat diajak bicara, balon obrolan mini responsif siang/malam), serta memasang *Bima*, *Rina*, *Kakek Darto* + balon obrolan pada *Pak Budi* & *Tetua Sari*.
  5. `V-005` (`IMPLEMENTED — Belum Tes`): Menambahkan 2 SFX desa (`fountain_splash`, `cozy_rest`) di `AudioManager.gd`, helper pemulihan di `GameState.gd`, serta interaksi `[E]` pada Air Mancur Alun-alun (pulih HP/MP/Stamina penuh), 2 Bangku Kayu, Tikar Piknik, Api Unggun, 2 Papan Penunjuk Arah, dan Kotak Surat Rumah (ringkasan langsung status dunia/gold/kebun/rekan).
  6. `V-006` (`IMPLEMENTED — Belum Tes`): Menyelaraskan seluruh spawn balik ke `GreenvaleVillage` dari `SharedHouse.gd` `(176, 152)`, `Ironpeak.gd` `(384, 58)`, `WhisperingForest.gd` `(706, 272)`, `Silverlake.gd` `(384, 456)`, menambahkan `_sanitize_village_spawn()` anti-nyangkut, memperbaiki overlap UI HUD combat & tombol sentuh agar selalu di belakang & otomatis tersembunyi saat modal/dialog NPC terbuka (`ActionCombatHUD.gd`, `GreenvaleVillage.gd`), dan audit statis + geometri 51 collider lolos 0 error.
* **Implementasi Fase 17 — Story & Living World *Aetheria* (`v1.8` — `1/7`: `ST-001` `DONE`):**
  1. `ST-001` (`DONE`): Menyusun `/STORY_BIBLE.md` resmi sesuai arah narasi user (**Balanced**, misteri *World Echo* ringan, **Multiple Endings + Secret Ending**, **Tanpa Romance** & fokus persahabatan warga Lv. 1–5 + Co-op 2 pemain, **Real-Time Action RPG Combat** tetap berjalan), lengkap dengan 6 babak cerita (*Prologue – Arc 5*), 6 fragmen *World Echo* opsional di 5 wilayah, profil mendalam 5 warga inti + 2 tokoh faksi (*Ksatria Alaric* & *Arsiparis Lyra*), dan pendaftaran tiket `ST-001`–`ST-007`.
* **UX Polish & Bugfix (`v1.8.2` — `IMPLEMENTED — Belum Tes`):**
  * Memperbaiki **EXP tidak naik** (sinkronisasi `use_mvp_cap=False` + bonus equipment di `worlds_router.py`/`ws_router.py`, `STAMINA_REGEN_PER_SEC = 30.0`, `MAX_ATTACK_RANGE_PX = 125.0`, `player_vitals_synced`, `send_request_mobs_sync` di *Whispering Forest*, watchdog kill 1 HP di `ActionEnemy.gd`, pencocokan UUID fleksibel di `GameState.gd`/`CoopMapSync.gd`, serta bar EXP selalu tampil + flash di `ActionCombatHUD.gd`).
  * Memperbaiki **collision tembus & Y-Sort** (menyelaraskan `Player`/`RemotePlayer` ke origin telapak kaki `offset=(0,-16)` + collider kaki `12×8`, mengetatkan collider bangunan/pagar/prop `GreenvaleVillage`, menjadikan fasilitas `SharedHouse` dan `VillageNPC` solid).
  * Memperbaiki **pedang mengambang** (mengkalibrasi titik genggam `offset=(5.5,-4.5)` & jangkar tangan di `WeaponVisualHelper.gd` dan potret `CharacterStatusModal.gd`), deteksi modal `CanvasLayer` di `ActionCombatHUD.gd`, dan posisi label papan nama bangunan desa.
* **Sisa Tugas (`12` Tiket `TODO`):**
  * Fase 17 (`v1.8` — Story & Living World, *disimpan untuk dilanjutkan nanti*): `ST-002` (Backend Progresi Story Arc, Afinitas NPC & *World Echo*), `ST-003` (NPC Hidup & Kartu Persahabatan), `ST-004` (Prologue–Arc 2), `ST-005` (Arc 3 & 6 *World Echo*), `ST-006` (Quest Pribadi & Rahasia 5 Warga), `ST-007` (Arc 4–5, Faksi & 4 Ending).
  * Fase 11: `B-001` (menunggu aset pengganti karpet & interior `SharedHouse`), `B-004` (mencari aset rumput & air baru).
  * Fase 13 (`v1.4` — **Dicatat, Belum Dikerjakan**): `G-001`–`G-004` (Grafis & Visual Overhaul).
