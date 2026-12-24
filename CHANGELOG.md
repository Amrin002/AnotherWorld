# Changelog — Project Another World

Semua perubahan penting pada desain, arsitektur, dan implementasi proyek dicatat di file ini.

---

## [1.6.0-dev] — Fase 15: Action Combat v2 (`AC-006`–`AC-008` Selesai Diimplementasikan; `AC-009`–`AC-010` Direncanakan)
* `AC-008` *(Belum Tes)*: Menambahkan stat **Mana (MP)** (`max_mp = 30 + Level*4 + INT*8`, `mp_regen = 4.0 + INT*0.45`) dan **syarat minimum `INT >= 10` untuk Magic** di server (`formulas.json`, `stats_service.py`, `worlds_schemas.py`) serta klien (`GameState.gd`, `CharacterStatusModal.gd`, `ActionCombatHUD.gd`, `Player.gd`, `PlayerProjectile.gd`, `AudioManager.gd`, `project.godot`), lengkap dengan Bar MP biru, status kunci Magic di Panel Status & HUD, dan 3 aksi Skill/Magic (`[Q] Whirlwind Slash`, `[R] Fireball`, `[F] Healing Light`).
* `AC-007` *(Belum Tes)*: Merombak pola serangan monster & Boss di `ActionEnemy.gd` menjadi 5 gaya serangan unik lengkap dengan zona bahaya tanah (*ground telegraph*), animasi senjata musuh, gerakan berjalan ritmis, dan `EnemyProjectile.gd` (`slime_ram` tabrak kenyal + splash, `claw_swipe` 3 goresan cakar, `weapon_slash` ayunan pedang/sabit lebar, `heavy_smash` hantaman gada AoE + shockwave, `ranged_shot` proyektil panah/bola sihir), ditambah 4 SFX prosedural baru (`claw`, `slime_bounce`, `heavy_slam`, `magic_cast`) di `AudioManager.gd`.
* `AC-006` *(Belum Tes)*: Membuat 10 sprite senjata pixel-art 20×20 transparan di `client/assets/sprites/custom/weapons/`, menambahkan `WeaponVisualHelper.gd`, memasang senjata terpasang & animasi ayunan 3 fase + warna jejak tebasan di `Player.gd` & `RemotePlayer.gd`, menyinkronkan `InventoryModal.gd` / `GameState.gd` / `CoopMapSync.gd` / `GreenvaleVillage.gd`, serta menyertakan `equipped_weapon` & bonus ATK/DEF equipment di `ws_router.py`.
* **Perencanaan Fase 15 (`TASKS.md`, `ROADMAP.md`, `HISTORY.md`):** Menambahkan 5 tiket Action Combat v2 (`AC-006`–`AC-010`: senjata & animasi pemain, gaya serangan & animasi senjata musuh, Skill & Magic + MP, ekspansi monster & depth scaling dungeon Lt. 1–15, serta sinkronisasi co-op & unit test v2).

## [1.5.0] — Fase 14: Migrasi Real-Time Action RPG Combat (`AC-001`, `AC-002`, `AC-004` `DONE`; `AC-003`, `AC-005` Belum Tes) + Bugfix `B-007`
* `B-007` *(Belum Tes)*: Memperbaiki bug EXP tidak bertambah di Panel Status & alokasi stat tidak berfungsi (offline maupun online) — melengkapi payload `world_joined`/`_persist_action_rewards` (`current_exp`, `exp_to_next_level`, `stat_points`, `derived`) di `ws_router.py`, menyelaraskan `grant_action_reward`/`apply_mob_killed`/`allocate_offline_stats`/`physical_atk` di `GameState.gd`, memperbarui `CharacterStatusModal.gd` (`-1/+1`, alokasi offline & online, auto-refresh server saat dibuka), serta menambahkan bar `Lv. / EXP` + badge `(+Stat!)` di `ActionCombatHUD.gd`.
* `AC-005` *(Belum Tes; logika server diverifikasi unit test)*: Memperbarui `JoinBattleToast.gd` & `ws_router.py` agar rekan di area lain menerima pop-up **"`<Rekan>` melawan `<Boss>` (Lt.`<N>`) — [Teleport Bantu]" (`1C`)** dan langsung berpindah ke lantai Boss `AncientDepthsFloor.tscn` (tetap menjaga `BattleScene.tscn` lama sebagai arsip fallback), serta menambahkan 7 unit test di `server/tests/test_action_combat.py`.
* `AC-004` *(`DONE`)*: Menambahkan mesin tempur *Hybrid Authoritative* di server (`server/app/game_server/action_combat_engine.py`, `room_manager.py`, `ws_router.py`) beserta sinkronisasi penuh klien (`NetworkManager.gd`, `GameState.gd`, `Player.gd`, `RemotePlayer.gd`, `ActionEnemy.gd`, `CoopMapSync.gd`, `MonsterSpawn.gd`, `WhisperingForest.gd`, `AncientDepthsFloor.gd`, `GreenvaleVillage.gd`) — mencakup validasi jarak/cooldown/stamina, HP & kill monster/Boss otoritatif, **Individual Drop & Full EXP (`3A`)**, **Boss Cooldown 60 menit (`2A`)**, **Co-op Revive Herb (`5A`)** via `[E]`/`3`, serta animasi tebasan rekan real-time.
* `AC-003` *(Belum Tes, sekaligus memenuhi `I-006`)*: Menambahkan **Quick-Slot HUD** (`[1] Pot`, `[2] Sup`, `[3] Herb`) lewat tombol `1`/`2`/`3` di PC atau tap tombol di layar sentuh (`GameState.gd`, `Player.gd`, `ActionCombatHUD.gd`) untuk pulih HP, pulih Combat Stamina, dan *buff* temporer `+6 ATK / +4 DEF (25d)`, serta status **Downed/KO** (`player.png` baris 9) dengan overlay hitung mundur & *Soft Death Penalty* `-5% Personal Gold` kembali ke *Greenvale Village* (`5A`).
* `AC-002` *(`DONE`)*: Menambahkan `client/scripts/entities/ActionEnemy.gd` (katalog 8 monster & 3 Boss, AI *Patrol/Idle → Chase → Telegraph `!` → Attack → Hurt/Knockback → Dead/Respawn*, mini HP bar, *floating damage* + CRIT, hadiah EXP/Gold/drop potion); mengonversi `MonsterSpawn.gd` (*Whispering Forest*) dan `AncientDepthsFloor.gd` (Lt. 1–15 + 3 Boss dengan **Boss HP Banner**) ke pertarungan real-time langsung di peta beserta buka tangga otomatis saat penjaga dikalahkan.
* `AC-001` *(`DONE`)*: Memperbarui `project.godot` (`interact` `E`, `attack` `Space`/`J`, `quick_slot_1..3`), `AudioManager.gd` (`"slash"` & `"hurt"`), `Player.gd` (serang pedang 4 arah + animasi baris `6/7/8`, *slash arc VFX*, `AttackHitbox`, **Combat Stamina** + regen otomatis, *knockback* & *i-frames* 0,8d, `modal_check`), `TouchControls.tscn`/`TouchControls.gd` (tombol **`Serang`**), serta memasang **`ActionCombatHUD.gd`** di seluruh 6 peta.
* **Perencanaan Fase 14 (`GDD.md`, `ARCHITECTURE.md`, `API_SPEC.md`, `TASKS.md`, `ROADMAP.md`, `HISTORY.md`):** Menetapkan desain Real-Time Action RPG Combat (*Hybrid Authoritative* FastAPI) dan 5 tiket bertahap `AC-001` s/d `AC-005`.

## [1.2.1] — Fase 11: Bugfix QA Playtest (`B-002`, `B-003`, `B-006` `DONE`; `B-005`, `B-007` Belum Tes; `B-001`, `B-004` Mencari Aset Baru)
* `B-006` *(`DONE`)*: Menegakkan cooldown & anti-spam resource di mode offline maupun online melalui `GameState.resource_cooldowns` & `offline_farm_plots` — timer pertumbuhan nyata + debounce pada `FarmPlot.gd`, cooldown memancing pada `Silverlake.gd`, cooldown & visual redup urat tambang pada `Ironpeak.gd`, serta batas buka peti 1× per lantai di `AncientDepthsFloor.gd`.
* `B-005` *(Menunggu Tes Lokal)*: Memperbesar & menyelaraskan `CollisionShape2D` batu besar `rock_big.png`, peti, dan penjaga/Boss di `AncientDepthsFloor.gd` agar tidak bisa ditembus karakter.
* `B-004` *(Mencari Aset Baru)*: Implementasi sementara memakai `TileSet_V2` (`MapVisualHelper.build_tilemap_ground` & `build_tilemap_lake` di `Silverlake.gd`) tetap terpasang, namun tiket dibuka kembali untuk mencari aset rumput & air baru yang lebih cocok.
* `B-003` *(`DONE`)*: Menetapkan `collision_layer`/`collision_mask` eksplisit di `WorldPropHelper.gd` dan menyelaraskan collider seluruh prop (batu, urat bijih, pohon, semak, kayu tumbang, sumur, kandang, peti) di `Ironpeak.gd`, `GreenvaleVillage.gd`, `WhisperingForest.gd`, `Silverlake.gd`, dan `SharedHouse.gd`.
* `B-002` *(`DONE`)*: Memperbaiki `BattleScene` stuck & Health Bar dengan fallback pertarungan latihan offline lengkap (`current_hp` konsisten & tinggi bar presisi), tombol darurat `Keluar` + dukungan `ESC`, watchdog timeout 3,5 detik & penanganan error server saat online, serta penyimpanan `GameState.pending_battle_request` dari `MonsterSpawn.gd` dan `AncientDepthsFloor.gd`.
* `B-001` *(Ditunda — Menunggu Aset Pengganti)*: Penggantian `carpet.png` & interior `SharedHouse` ditunda hingga aset yang lebih cocok tersedia.

## [1.3.0-dev] — Fase 12: Integrasi Server ↔ Klien (`I-001` s/d `I-003`, Hewan Ternak Hidup, tersisa `I-004`–`I-007`) & Rencana Fase 13 (`G-001`–`G-004`)
* **Perencanaan Fase 13 (`G-001` s/d `G-004`, `TODO — Belum Dikerjakan`):** Menambahkan 4 tiket peningkatan grafis lanjutan (`v1.4`) di `TASKS.md` & `ROADMAP.md` (aset interior/prop/tileset, sprite unik monster/Boss & animasi, pencahayaan/partikel atmosfer 60+ FPS, dan redesign UI JRPG + ikon item) sesuai arahan user.
* **Peternakan Hidup (*Greenvale Village*, Menunggu Tes Lokal):** Memotong & membersihkan 3 sprite hewan ternak transparan (`chicken.png`, `cow.png`, `sheep.png`) di `client/assets/sprites/custom/animals/`, menambahkan `client/scripts/world/FarmAnimal.gd` (berjalan acak di padang rumput, menoleh, mematuk/makan rumput, bernapas, bayangan kaki, Y-Sort, serta interaksi `[E]` elus dengan lompatan bahagia & `♥`), dan menempatkan 2 Ayam, 1 Sapi, serta 2 Domba di area kandang `GreenvaleVillage.gd`.
* `I-003` *(Menunggu Tes Lokal)*: Menambahkan `"silverlake"` & `"ironpeak"` ke `VALID_REGIONS` di `ws_router.py`, memvalidasi koordinat spawn finite, mengirim konfirmasi `region_changed` + broadcast **`partner_region_changed`** ke rekan, dan menyambungkannya ke `NetworkManager.gd`, `GameState.gd`, `CoopMapSync.gd`, `GreenvaleVillage.gd`, serta `WhisperingForest.gd` agar visibilitas `RemotePlayer` langsung diperbarui saat pindah wilayah.
* `I-002` *(Menunggu Tes Lokal)*: Menyertakan snapshot awal `farm_plots` (`4b-A`) & `dungeon_progress` di payload `world_joined` (`ws_router.py`) beserta pemulihan *silent* petak kebun di `GreenvaleVillage.gd`/`FarmPlot.gd`; memperluas batas `ClearFloorRequest` ke Lantai 15 (`dungeon_router.py`), menegakkan validasi lantai, buka lantai otomatis, & cooldown Boss 60 menit (`2A`) saat battle dungeon di `ws_router.py`, serta meng-upgrade `AncientDepthsFloor.gd` penuh **Lantai 1–15** dengan 3 Boss (`Ancient Guardian`, `Obsidian Knight`, `Abyssal Overlord`), tombol Checkpoint (`CP Lt.5/10/15`), dan info progres di `BattleScene.gd`.
* `I-001` *(Menunggu Tes Lokal)*: Menambahkan tombol **`Pasang`** (`Equip`) untuk item `weapon`/`armor` beserta sinkronisasi stat `derived` di `InventoryModal.gd`, serta tab **`Beli Item` / `Jual Item`** lengkap dengan label dompet (`Kas Rumah` vs `Pribadi`) dan tombol **`Jual 1`** (`/shop/sell`) di `ShopModal.tscn` & `ShopModal.gd`.

## [1.2.0] — Fase 10: Quality & Gameplay Polish (`Q-001` s/d `Q-010`)
* `Q-010` *(Menunggu Tes Lokal)*: Menambahkan `client/scripts/systems/CoopMapSync.gd` agar sinkronisasi `RemotePlayer` (filter wilayah + debu langkah rekan) dan pop-up **"Gabung Bantu" (`1C`)** aktif seragam di seluruh 6 peta, mereset tombol gabung di `JoinBattleToast.gd`, serta menyelesaikan audit statis menyeluruh 54 file klien + 7 config JSON + backend Python (0 error).
* `Q-009` *(Menunggu Tes Lokal)*: Meningkatkan `AudioManager.gd` dengan 9 SFX retro 16-bit PCM `AudioStreamWAV` prosedural (`ui_click`, `interact`, `water`, `harvest`, `portal`, `hit`, `crit`, `heal`, `victory`), 3 channel SFX paralel, tombol mute `SFX: ON/OFF` di HUD desa, dan integrasi suara di battle, portal, interaksi, kebun, memancing, & menambang.
* `Q-008` *(Menunggu Tes Lokal)*: Memperbarui `DayNightController.gd` dengan transisi warna *tween* halus, efek hujan piksel animasi saat `weather == "rain"`, dan suasana `outdoor`/`indoor`/`dungeon` (plus atmosfer ruang Boss Lantai 5) di seluruh 6 peta.
* `Q-007` *(Menunggu Tes Lokal)*: Menambahkan umpan balik visual `FarmPlot.gd` (alur tanah, tahap pertumbuhan, kilau siap panen, teks melayang), percikan & teks hadiah saat memancing di *Silverlake*, menambang di *Ironpeak*, dan membuka peti di *Ancient Depths*.
* `Q-006` *(Menunggu Tes Lokal)*: Menyelaraskan proporsi skala semua pohon, bangunan, batu, NPC, monster, dan Boss terhadap tinggi `Player` (~18px), menambahkan bayangan kaki & outline nama `Player`/`RemotePlayer`, memperkecil `TouchControls.tscn` agar nyaman di `480×270`, serta memoles `LoginScene` & `WorldLobbyScene`.
* `Q-005` *(Menunggu Tes Lokal)*: Menambahkan `client/scripts/systems/MapVisualHelper.gd` (`TileMapLayer` dengan `grass.png` & `plains.png`, taburan `decor_8x8.png`, air beranimasi `water1..6.png`, perbaikan 6-frame `water_lillies.png`, animasi idle/bernapas NPC, monster, & Boss) serta partikel debu langkah (`dust_particles_01.png`) di `Player.gd`.
* `Q-004` *(Menunggu Tes Lokal)*: Menambahkan `client/scripts/systems/PortalGate.gd` (gerbang tepi peta bercahaya + papan penunjuk arah + efek *fade* + jeda anti-loop) dan `GameState.pending_spawn_position` untuk menyambungkan seluruh 5 wilayah secara alami (*Greenvale Village* ↔ *Whispering Forest* ↔ *Ancient Depths*, *Greenvale* ↔ *Silverlake*, *Greenvale* ↔ *Ironpeak*, serta *SharedHouse*) dilengkapi zona interaksi `[E]` dermaga pancing, urat tambang, penjaga/peti/tangga dungeon, dan `TouchControls`.
* `Q-003` *(Menunggu Tes Lokal)*: Menambahkan sistem interaksi peta langsung `client/scripts/systems/InteractableZone.gd` (prompt `[E]` mengambang di atas pintu rumah, *Pak Budi*, *Tetua Sari* + `DialogueBox`, sumur desa, 18 petak kebun `FarmPlot.tscn`, serta interior `SharedHouse` dengan `Player` yang bisa berjalan ke peti gudang, dapur/crafting, dan pintu keluar) + `TouchControls`. Sekaligus menambahkan tema UI global `client/assets/themes/compact_480p.tres` (`default_font_size = 8`), `ScrollContainer`, dan *text wrapping/ellipsis* di seluruh modal & HUD agar tombol tidak kebesaran dan teks tidak keluar layar `480×270`.
* `Q-002` *(Menunggu Tes Lokal)*: Menambahkan `client/scripts/battle/BattleUnitView.gd` dan merombak `BattleScene.tscn` + `BattleScene.gd` menjadi arena JRPG visual (sprite `player.png` + 8 monster/Boss `custom/mobs/`, latar arena per wilayah/Boss, animasi *lunge*/hit-flash/heal/defend berurutan, *floating damage* + CRIT shake, klik/tap pilih target musuh, log nama unit, dan kembali ke peta asal sesuai aturan `1C`/`5A`).
* `Q-001` *(Menunggu Tes Lokal)*: Menambahkan `client/scripts/systems/WorldPropHelper.gd` (`StaticBody2D` + `CollisionShape2D` di bagian dasar objek, batas peta, & zona air) lalu mengaktifkan **Collision solid & Y-Sort akurat** di seluruh 6 peta (`GreenvaleVillage`, `SharedHouse`, `WhisperingForest`, `Silverlake`, `Ironpeak`, `AncientDepthsFloor`), termasuk batas danau *Silverlake* agar karakter tidak bisa berjalan di atas air.
* Menyiapkan dan menyelesaikan seluruh 10 tiket polish kualitas Fase 10 (`Q-001` s/d `Q-010`) serta menyinkronkan dokumentasi `TASKS.md`, `ROADMAP.md`, `CHANGELOG.md`, dan `HISTORY.md`.

---

## [1.1.0] — Fase 9: Visual & Tileset Upgrade (`T-026` s/d `T-031`)
* `T-026`–`T-031`: Mengimpor **63 aset sprite `.png`** (pack *Mystic Woods* + aset kustom untuk lingkungan desa, NPC *Pak Budi* & *Tetua Sari*, serta monster/Boss seperti Slime, Goblin, Skeleton, Minotaur) dan memperbarui visual `Player`, `RemotePlayer`, `GreenvaleVillage`, `SharedHouse`, `WhisperingForest`, `Silverlake`, `Ironpeak`, dan `AncientDepthsFloor`.

---

## [1.0.0] — Fase 4 s/d Fase 8: MVP v0.1 + Full Cross-Platform v1.0 (`T-007` s/d `T-025`)

### Fase 8 — Cross-Platform Release (`T-023`–`T-025`)
* Menambahkan `server/Dockerfile`, `server/docker-compose.prod.yml`, `server/DEPLOY_HOMEDROID.md`, serta `client/export_presets.cfg` dan `client/EXPORT_GUIDE.md` untuk Windows PC, Web Browser, Android, dan iOS.

### Fase 7 — Persistent World & Polish (`T-020`–`T-022`)
* Menambahkan siklus siang/malam & cuaca (`DayNightController.gd` + `world_clock.py`), pemulihan *reconnection* tengah battle & test keamanan (`tests/test_reconnection_and_security.py`), serta `TouchControls.tscn` dan `AudioManager.gd`.

### Fase 6 — Adventure & Dungeon (`T-016`–`T-019`)
* Menambahkan wilayah *Whispering Forest*, *Ancient Depths* Lantai 1–15 (3 Boss + cooldown 60 menit `2A`), migrasi `0006_dungeon_progress` & `0009_world_quests`, `dungeon_router.py`, `quest_router.py`, `DialogueBox.tscn`, serta config `monsters.json` & `quests.json`.

### Fase 5 — Life Simulation & Ekonomi Hybrid (`T-011`–`T-015`)
* Menambahkan *Shared Farming* berbasis timestamp UTC (`0004_farm_plots`, `farm_service.py`, `FarmPlot.tscn`), Ekonomi Hybrid & audit log (`0005_currency_transactions`, `economy_router.py`, `ShopModal.tscn`, `SharedHouse.tscn`), gathering/fishing/mining (`0007_world_resource_nodes`, `Silverlake.tscn`, `Ironpeak.tscn`), Cooking & Crafting (`crafting_router.py`, `CraftingModal.tscn`, `recipes.json`), serta Animal Raising & Housing (`0008_animals_and_housing`, `housing_router.py`).

### Fase 4 — RPG Core (`T-007`–`T-010`)
* Menambahkan `stats_service.py` (EXP curve, leveling, 5 atribut, `CharacterStatusModal.tscn`), Inventory & Shared Storage anti-duplikasi `FOR UPDATE` (`0003_inventory_and_equipment`, `inventory_router.py`, `InventoryModal.tscn`, `items.json`), Turn-Based Combat Engine (`combat_engine.py` — 1C/3A/5A), serta `BattleScene.tscn` & `JoinBattleToast.tscn`.

---

## [0.1.0-prototype] — Fase 1 s/d Fase 3 (`T-001` s/d `T-006`)

### Fase 3 — Prototype (`T-001`–`T-006`)
* `T-006`: Integrasi klien Godot 4 ↔ server FastAPI (`GameConfig`, `GameState`, `NetworkManager`, `LoginScene`, `WorldLobbyScene`, `RemotePlayer` *lerp interpolation*).
* `T-005`: Proyek klien Godot 4 (`project.godot` Compatibility Renderer + `480×270`), `PixelArtFactory.gd`, `Player.tscn`, dan peta uji `GreenvaleVillage.tscn`.
* `T-004`: Real-Time Game Server WebSocket (`/ws/worlds/{world_id}`, `world_clock.py`, `room_manager.py`, `ws_router.py`, `tests/test_websocket.py`).
* `T-003`: Manajemen dunia bersama & karakter (`World`, `WorldMembership`, `Character`, migrasi `0002`, Invite Code `AW-XXXX` + `FOR UPDATE`).
* `T-002`: Sistem autentikasi independen Argon2 + JWT (`accounts`, migrasi `0001`, `/api/v1/auth/*`).
* `T-001`: Kerangka backend FastAPI + koneksi async PostgreSQL (`main.py`, `settings.py`, `session.py`, `formulas.json`, `crops.json`).

### Fase 2 — Technical Design
* Menambahkan `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, `ROADMAP.md`, `TASKS.md`, dan `CHANGELOG.md`.

### Fase 1 — Design
* Menetapkan identitas game, ruang lingkup MVP v0.1, keputusan co-op kritis (`1C, 2A, 3A, 4a-A, 4b-A, 5A, 6A, 7A`), dan menyusun `GDD.md`.
