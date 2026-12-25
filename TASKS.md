# Task Tracker & Tickets — Project Another World

**Workflow Resmi:** `DISCUSS` → `SPECIFY` → `DOCUMENT` → `CREATE TICKETS` → `IMPLEMENT` → `TEST` → `REVIEW` → `UPDATE DOCUMENTATION`  
**Tahap Aktif Saat Ini:** ✅ **Fase 17: Story & Living World (`v1.8` — `1/7`: `ST-001` `STORY_BIBLE.md` `DONE`, siap lanjut `ST-002`–`ST-007`)** — Fase 12 (`7/7` Belum Tes: `I-001`–`I-007`), Fase 16 (`6/6` Belum Tes: `V-001`–`V-006`), Fase 15 (`3/5` Belum Tes: `AC-006`–`AC-008`, sisa `AC-009`–`AC-010`), Fase 14 (`3 DONE`: `AC-001`, `AC-002`, `AC-004`; `2 Belum Tes`: `AC-003`, `AC-005`), Fase 11 (`3 DONE`: `B-002`, `B-003`, `B-006`; `2 Belum Tes`: `B-005`, `B-007`; `2 Mencari Aset`: `B-001`, `B-004`), Fase 13 (`0/4`, Grafis `G-001`–`G-004` ditunda).

---

## Fase 3 — Prototype Tickets (Selesai Diimplementasikan)

### `T-001` — Inisialisasi Kerangka Backend FastAPI & Koneksi PostgreSQL
* **Status:** `DONE`
* **Deskripsi:** Membuat struktur folder `server/`, file konfigurasi `.env.example`, koneksi database async PostgreSQL, dan endpoint `GET /health`.
* **Tujuan:** Memastikan server backend lokal bisa menyala dan terhubung ke PostgreSQL dengan bersih sebelum menambah fitur autentikasi.
* **Kriteria Selesai (Acceptance Criteria):**
  * Server berjalan di `http://localhost:8000` menggunakan `uvicorn`.
  * `GET /health` mengembalikan `{"status": "ok", "database": "connected"}`.
  * Dokumentasi otomatis Swagger tampil di `http://localhost:8000/docs`.
* **Dependensi:** `ARCHITECTURE.md`, `DATABASE.md`.
* **Langkah Implementasi:**
  1. Buat `server/requirements.txt` dan `server/.env.example`.
  2. Buat `server/app/config/settings.py` dan `server/app/db/session.py`.
  3. Buat `server/app/main.py` dengan route `/health`.
* **Kebutuhan Testing:** Jalankan `pytest` untuk test endpoint `/health`.

---

### `T-002` — Sistem Autentikasi (Register, Login, JWT)
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `accounts` dan endpoint `POST /api/v1/auth/register`, `POST /api/v1/auth/login`, serta `GET /api/v1/auth/me`.
* **Tujuan:** Setiap pemain memiliki akun independen dan token JWT yang aman untuk REST API & WebSocket.
* **Kriteria Selesai (Acceptance Criteria):**
  * Password tersimpan dalam bentuk hash (bukan teks polos).
  * Email/username ganda ditolak dengan kode error standar.
  * Token JWT valid bisa mengakses `/auth/me`; token invalid ditolak `401 Unauthorized`.
* **Dependensi:** `T-001`.
* **Langkah Implementasi:**
  1. Buat model SQLAlchemy `Account` dan migrasi Alembic pertama.
  2. Buat utilitas hashing password & JWT (`app/auth/security.py`).
  3. Buat router `app/auth/router.py` dan schema Pydantic.
* **Kebutuhan Testing:** Unit test `pytest` untuk register, login berhasil, login gagal, dan akses `/auth/me`.

---

### `T-003` — Manajemen Dunia Bersama & Invite Code (Maks. 2 Pemain)
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `worlds`, `world_memberships`, `characters` (dasar) serta endpoint `POST /worlds`, `POST /worlds/join`, dan `GET /worlds`.
* **Tujuan:** Memungkinkan Pemain 1 membuat dunia (mendapat `invite_code`, misal `AW-7392`) dan Pemain 2 bergabung ke dunia yang sama secara aman.
* **Kriteria Selesai (Acceptance Criteria):**
  * Pemain 1 otomatis menjadi `owner` dan mendapat `invite_code` unik.
  * Pemain 2 bisa bergabung memakai `invite_code`.
  * Pemain ke-3 ditolak dengan error `WORLD_FULL` (dijaga transaksi `FOR UPDATE`).
* **Dependensi:** `T-002`.
* **Langkah Implementasi:**
  1. Buat model `World`, `WorldMembership`, dan `Character`.
  2. Buat service `create_world` dan `join_world_by_code` dengan row locking.
  3. Buat endpoint REST di `app/api/worlds.py`.
* **Kebutuhan Testing:** Unit test `pytest` termasuk uji coba pemain ke-3 mencoba masuk (harus gagal `WORLD_FULL`).

---

### `T-004` — WebSocket World Room & Sinkronisasi Posisi 2 Pemain (Server)
* **Status:** `DONE`
* **Deskripsi:** Membangun endpoint `WS /ws/worlds/{world_id}` lengkap dengan autentikasi pesan pertama (`auth`), `ping/pong`, `player_move`, dan broadcast `player_moved`.
* **Tujuan:** Menjadi fondasi real-time multiplayer di mana 2 pemain saling melihat pergerakan satu sama lain.
* **Kriteria Selesai (Acceptance Criteria):**
  * Klien yang mengirim token valid menerima `world_joined`.
  * Gerakan Pemain 1 langsung diteruskan sebagai `player_moved` ke Pemain 2 di dunia yang sama.
  * Jika 1 pemain terputus, rekan menerima `partner_disconnected` dan posisi terakhir tersimpan.
* **Dependensi:** `T-003`.
* **Langkah Implementasi:**
  1. Buat `app/game_server/room_manager.py`.
  2. Buat handler WebSocket `app/game_server/ws_router.py`.
  3. Tambahkan validasi rate-limit ringan & simpan posisi saat disconnect.
* **Kebutuhan Testing:** Test WebSocket 2 klien simultan di `pytest` menggunakan `TestClient.websocket_connect`.

---

### `T-005` — Setup Proyek Godot 4, TileMap Uji & Gerakan Karakter Lokal
* **Status:** `DONE`
* **Deskripsi:** Membuat proyek Godot 4 (`client/`) dengan Compatibility Renderer, resolusi pixel art `480x270`, peta uji *Greenvale Village* sederhana, dan `Player.tscn` yang bisa berjalan 4 arah + kamera mengikuti pemain.
* **Tujuan:** Memastikan fondasi visual 2D pixel art, collision, dan kontrol dasar (Keyboard + siap Touch) bekerja mulus sebelum disambungkan ke jaringan.
* **Kriteria Selesai (Acceptance Criteria):**
  * Karakter bisa digerakkan 4 arah (`WASD`/Arrow) dengan animasi idle & walk sederhana.
  * Karakter tidak bisa menembus tembok/batas peta.
  * `Camera2D` mengikuti karakter dengan mulus.
* **Dependensi:** `TDD.md`.
* **Langkah Implementasi:**
  1. Buat `client/project.godot` dan struktur folder `scenes/` & `scripts/`.
  2. Buat `GreenvaleVillage.tscn` dengan tekstur 16x16 prosedural.
  3. Buat `Player.tscn` (`CharacterBody2D`, `Camera2D`, `CollisionShape2D`).
* **Kebutuhan Testing:** Jalankan scene di Godot 4, verifikasi gerak, animasi, dan tabrakan tembok.

---

### `T-006` — Integrasi Klien Godot 4 ↔ Server FastAPI (Uji Coba 2 Pemain!)
* **Status:** `DONE`
* **Deskripsi:** Membuat Autoload `GameConfig.gd`, `GameState.gd`, `NetworkManager.gd`, layar `LoginScene` + `WorldLobbyScene` (Invite Code), serta `RemotePlayer.tscn` dengan *lerp interpolation*.
* **Tujuan:** Mencapai **Milestone 1 (Playable Multiplayer Prototype)**: 2 pemain bisa login dari 2 jendela Godot dan berjalan bersama di 1 dunia secara real-time.
* **Kriteria Selesai (Acceptance Criteria):**
  * Jendela 1 bisa Register/Login → Buat Dunia → tampil `invite_code`.
  * Jendela 2 bisa Register/Login → masukkan `invite_code` → masuk ke peta yang sama.
  * Kedua karakter saling melihat satu sama lain bergerak mulus secara real-time.
* **Dependensi:** `T-004`, `T-005`.
* **Langkah Implementasi:**
  1. Buat skrip autoload REST & WebSocket di `client/scripts/autoload/`.
  2. Buat UI Login & Lobby Invite Code sederhana.
  3. Hubungkan `Player.gd` & `RemotePlayer.gd` dengan event `player_move` / `player_moved`.
* **Kebutuhan Testing:** Jalankan 2 instance Godot 4 lokal + server FastAPI dan verifikasi sinkronisasi real-time + test putus/sambung ulang.

---

## Fase 4 — RPG Core Tickets (`[MVP v0.1]`)

### `T-007` — Kustomisasi Karakter, EXP Curve, Leveling & Alokasi 5 Atribut `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan perhitungan EXP/Level-up (+5 Stat Points per level, maks. 10 di MVP / 50 di v1.0), endpoint `POST /api/v1/worlds/{world_id}/character/allocate-stats`, perhitungan statistik turunan dari `server/config/formulas.json` (Max HP, Physical/Magic ATK, DEF, Crit%), serta UI Panel Status & Kustomisasi Karakter di Godot 4.
* **Tujuan:** Pemain dapat membentuk gaya bermain bebas (*classless*) dengan mengalokasikan STR, VIT, AGI, INT, dan LUK.
* **Kriteria Selesai (Acceptance Criteria):**
  * Alokasi poin gagal jika melebihi `stat_points` yang tersedia atau bernilai negatif.
  * Statistik turunan (`max_hp`, `physical_atk`, `defense`, `crit_chance`) dihitung 100% di server berdasarkan `formulas.json`.
  * Klien Godot menampilkan panel status, sisa *stat points*, dan tampilan warna pakaian/rambut sesuai kustomisasi.
* **Dependensi:** `T-003`, `T-006`.
* **Langkah Implementasi:**
  1. Buat loader `formulas.json` & fungsi rumus statistik di `server/app/services/stats_service.py`.
  2. Tambahkan endpoint `/allocate-stats` & update response `/character`.
  3. Buat `CharacterStatusModal.tscn` & pilihan kustomisasi di Godot 4.
* **Kebutuhan Testing:** Unit test `pytest` untuk rumus stat, naik level (+5 poin), dan penolakan alokasi poin ilegal.

---

### `T-008` — Personal Inventory, Shared Storage (Anti-Duplikasi) & Equipment `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `inventory_items`, `shared_storage_items`, `character_equipment`, kamus item `server/config/items.json` (5 *Rarity*), endpoint transfer Personal ↔ Shared (`SELECT ... FOR UPDATE`), endpoint pasang/lepas `weapon` & `armor`, serta UI Inventory di Godot 4.
* **Tujuan:** Mendukung penyimpanan pribadi, gudang bersama rumah yang aman dari duplikasi item, dan peningkatan stat dari equipment.
* **Kriteria Selesai (Acceptance Criteria):**
  * Item yang bisa ditumpuk (*stackable*) tergabung rapi dengan `quantity`.
  * Transfer bersamaan oleh 2 pemain dari *Shared Storage* diproses aman tanpa duplikasi.
  * Memasang senjata/armor langsung memperbarui ATK/DEF karakter di server.
* **Dependensi:** `T-007`.
* **Langkah Implementasi:**
  1. Buat model & migrasi Alembic `0003_inventory_and_equipment.py`.
  2. Buat `server/config/items.json` dan `server/app/services/inventory_service.py` dengan `FOR UPDATE`.
  3. Tambahkan endpoint `/storage/transfer`, `/character/equip`, dan `/config/master`.
  4. Buat `InventoryModal.tscn` (tab Personal, Shared Storage, Equipment) di Godot 4.
* **Kebutuhan Testing:** Unit test konkurensi `pytest` (`asyncio.gather` 2 pemain mengambil item terakhir bersamaan → tepat 1 berhasil, 1 ditolak).

---

### `T-009` — Turn-Based Combat Engine di Server (1C, 3A, 5A) `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membangun mesin pertarungan *turn-based* otoritatif di server (`server/app/game_server/combat_engine.py`), kamus monster `server/config/monsters.json`, dan event WebSocket (`battle_start`, `partner_battle_invite`, `battle_join_assist`, `battle_action`, `battle_turn_resolved`, `battle_ended`).
* **Tujuan:** Menyediakan combat JRPG klasik (Attack, Defend, Item, Escape) yang 100% dihitung dan divalidasi server.
* **Kriteria Selesai (Acceptance Criteria):**
  * Urutan giliran ditentukan atribut `AGI` dan hanya aktor aktif yang boleh mengirim aksi.
  * Mendukung notifikasi **"Gabung Bantu" (1C)** bagi rekan yang berada di area berbeda, lalu mengembalikan rekan ke posisi awal setelah battle usai.
  * Kemenangan memberi **Individual Drop & Full EXP (3A)** ke tiap peserta.
  * Mendukung **Co-op Revive (5A)** dengan *Revive Herb*; jika semua kalah, kembali ke Greenvale Village dan kehilangan **5% Personal Gold** (level/EXP/equipment aman).
* **Dependensi:** `T-004`, `T-008`.
* **Langkah Implementasi:**
  1. Buat `server/config/monsters.json` (2–3 monster awal + Boss Lantai 5).
  2. Buat modul pure logic `combat_engine.py` (damage, crit, defend 50%, item heal/revive, escape ditolak untuk Boss, AI monster).
  3. Integrasikan state `active_battle` ke `WorldRoom` & `ws_router.py`.
* **Kebutuhan Testing:** Unit test `pytest` lengkap untuk semua 4 perintah, 1C Gabung Bantu, 3A Individual Drop, dan 5A Revive/Soft Penalty.

---

### `T-010` — `BattleScene.tscn` & Pop-up "Gabung Bantu" di Godot 4 `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membangun tampilan pertarungan *turn-based* terpisah (`BattleScene.tscn`) di Godot 4 dengan 4 tombol aksi besar ramah *touchscreen* & desktop, bar HP party/monster, log damage/crit, animasi serangan ringan, serta pop-up `JoinBattleToast.tscn` untuk fitur **1C**.
* **Tujuan:** Membuat pertarungan terasa seru, jelas dibaca di layar HP maupun PC, dan terhubung mulus dengan `combat_engine.py`.
* **Kriteria Selesai (Acceptance Criteria):**
  * Tombol aksi hanya aktif saat giliran karakter lokal.
  * Rekan yang terpisah melihat pop-up **"Rekan sedang bertarung — [Gabung Bantu]"** dan langsung masuk `BattleScene` saat mengkliknya.
  * Layar hasil (*Victory/Defeat*) menampilkan EXP, Gold, dan item yang didapat sebelum kembali ke peta.
* **Dependensi:** `T-009`.
* **Langkah Implementasi:**
  1. Tambahkan handler event battle di `NetworkManager.gd` & sinyal di `GameState.gd`.
  2. Buat `BattleScene.tscn` + `BattleScene.gd` dan `JoinBattleToast.tscn`.
  3. Sambungkan perpindahan peta ↔ `BattleScene`.
* **Kebutuhan Testing:** Uji 2 jendela Godot lokal: Pemain 1 mulai battle, Pemain 2 menekan "Gabung Bantu", tes Attack/Defend/Revive hingga menang/kalah.

---

## Fase 5 — Life Simulation & Ekonomi Hybrid Tickets

### `T-011` — Shared Farming Berbasis Timestamp UTC Offline (4b-A) `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `farm_plots`, event WebSocket `farm_plant`, `farm_water`, `farm_harvest` (dengan `SELECT ... FOR UPDATE`), serta interaksi petak kebun 6x3 di `GreenvaleVillage.tscn` untuk 2–3 jenis tanaman (`turnip`, `wheat`, `golden_berry`).
* **Tujuan:** Kedua pemain dapat bertani bersama secara real-time, dan tanaman tetap tumbuh mengikuti jam UTC server saat keduanya offline.
* **Kriteria Selesai (Acceptance Criteria):**
  * Setelah ditanam dan disiram 1x, `ready_at` dihitung server; tanaman siap panen walau server sempat kosong/pemain offline.
  * Kedua pemain melihat perubahan petak kebun seketika (`farm_plot_updated`).
  * Panen bersamaan oleh 2 pemain di petak yang sama tidak menghasilkan panen ganda.
* **Dependensi:** `T-008`.
* **Langkah Implementasi:**
  1. Buat model `FarmPlot` & migrasi Alembic `0004_farm_plots.py`.
  2. Buat `farm_service.py` dengan transaksi `FOR UPDATE` & sambungkan ke `ws_router.py`.
  3. Buat `FarmPlot.tscn` interaktif (status kosong / bibit / disiram / siap panen) di Godot 4.
* **Kebutuhan Testing:** Unit test `pytest` simulasi waktu offline sebelum & sesudah `ready_at` + tes panen konkuren.

---

### `T-012` — Ekonomi Hybrid, Rumah Bersama & NPC Toko Pertama `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `currency_transactions` (audit log), endpoint `shop/buy`, `shop/sell`, `economy/donate` (`Personal Gold` → `Household Gold`), scene `SharedHouse.tscn` (akses *Shared Storage*), serta 1 NPC Pedagang di Greenvale Village.
* **Tujuan:** Menghubungkan hasil bertani & petualangan ke sistem ekonomi hybrid yang sepenuhnya divalidasi server.
* **Kriteria Selesai (Acceptance Criteria):**
  * Jual hasil tani bersama menambah `Household Gold`; jual loot pribadi menambah `Personal Gold`.
  * Pemain bisa menyumbang `Personal Gold` ke `Household Gold` dan membeli bibit/potion/equipment (harga 100% dari config server).
  * Setiap perubahan gold tercatat di `currency_transactions`.
* **Dependensi:** `T-008`, `T-011`.
* **Langkah Implementasi:**
  1. Buat model `CurrencyTransaction` & migrasi `0005_currency_transactions.py`.
  2. Buat `economy_service.py` & endpoint `/shop/buy`, `/shop/sell`, `/economy/donate`.
  3. Buat `SharedHouse.tscn`, pintu masuk-keluar desa ↔ rumah, dan `ShopModal.tscn` di Godot 4.
* **Kebutuhan Testing:** Unit test `pytest` saldo kurang ditolak, sumbangan atomik, dan verifikasi catatan audit log.

---

### `T-013` — Woodcutting, Gathering, Fishing (*Silverlake*) & Mining (*Ironpeak*) `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan wilayah *Silverlake* dan *Ironpeak*, tabel `world_resource_nodes` (regenerasi berbasis `respawn_at` UTC), serta aktivitas tebang pohon, kumpul herbal/jamur, memancing, dan menambang bijih/permata (tanpa stamina sesuai `4a-A`).
* **Tujuan:** Memperluas eksplorasi dunia dan menyediakan bahan mentah untuk *Cooking*, *Crafting*, dan *Housing*.
* **Kriteria Selesai (Acceptance Criteria):**
  * Sumber daya yang diambil masuk ke inventory dan otomatis tumbuh kembali setelah durasi `respawn_at` UTC.
  * Mini-interaksi memancing & menambang nyaman dipakai di layar sentuh maupun desktop.
* **Dependensi:** `T-012`.
* **Langkah Implementasi:**
  1. Buat migrasi `world_resource_nodes` & config `resources.json`.
  2. Buat service & event WebSocket gathering/fishing/mining.
  3. Buat scene `Silverlake.tscn` dan `Ironpeak.tscn` di Godot 4.
* **Kebutuhan Testing:** Unit test regenerasi berbasis timestamp + tes 2 pemain mengumpulkan sumber daya di wilayah berbeda.

---

### `T-014` — Sistem Cooking & Crafting di Rumah Bersama `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan resep `server/config/recipes.json`, endpoint validasi crafting/cooking di server, serta stasiun *Kitchen* & *Crafting Table* di dalam `SharedHouse.tscn`.
* **Tujuan:** Mengubah hasil panen, ikan, herbal, kayu, dan bijih menjadi makanan (pemulih HP & *buff* temporer) serta senjata/armor/alat lebih kuat.
* **Kriteria Selesai (Acceptance Criteria):**
  * Server memverifikasi kecukupan bahan (dari Personal Inventory atau Shared Storage) dalam satu transaksi atomik.
  * Makanan hasil masakan bisa dipakai di luar maupun di dalam `BattleScene`.
* **Dependensi:** `T-013`.
* **Langkah Implementasi:**
  1. Buat `recipes.json` dan `crafting_service.py`.
  2. Tambahkan efek *temporary buff* pada `combat_engine.py`.
  3. Buat `CraftingModal.tscn` & `CookingModal.tscn` di Godot 4.
* **Kebutuhan Testing:** Unit test bahan tidak cukup ditolak, transaksi atomik pengurangan bahan + penambahan hasil.

---

### `T-015` — Animal Raising & Housing Upgrades (Furnitur & Perluasan Kebun) `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan tabel `world_animals` (ayam, sapi, domba dengan `next_product_at` UTC), `house_furniture`, serta sistem upgrade level rumah dan perluasan grid lahan tani memakai `Household Gold` + material kayu/batu.
* **Tujuan:** Menjadikan rumah bersama sebagai pusat progresi kooperatif jangka panjang.
* **Kriteria Selesai (Acceptance Criteria):**
  * Hewan ternak menghasilkan telur/susu/wol otomatis saat pemain offline berdasarkan jam UTC server.
  * Upgrade rumah/kebun memotong `Household Gold` secara aman dan langsung terlihat oleh kedua pemain.
* **Dependensi:** `T-014`.
* **Langkah Implementasi:**
  1. Buat migrasi `world_animals` & `house_furniture`.
  2. Buat `housing_service.py` & `animal_service.py`.
  3. Tambahkan UI dekorasi & kandang ternak di Godot 4.
* **Kebutuhan Testing:** Unit test produksi ternak offline & upgrade rumah dengan `Household Gold`.

---

## Fase 6 — Adventure & Dungeon Tickets

### `T-016` — Wilayah *Whispering Forest* & Monster Encounters `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membuat scene peta `WhisperingForest.tscn` terhubung ke timur *Greenvale Village*, visual monster berkeliaran, dan pemicu `battle_start` saat pemain menyentuh monster (langsung berdua jika rekan dekat, atau solo + notifikasi **1C** jika rekan di desa).
* **Tujuan:** Menghubungkan area aman desa dengan area petualangan pertama.
* **Kriteria Selesai (Acceptance Criteria):**
  * Perpindahan *Greenvale Village* ↔ *Whispering Forest* tersinkronisasi melalui `change_region`.
  * Pemain bisa bertarung melawan 2–3 variasi monster hutan dan mendapatkan EXP, *Personal Gold*, serta loot.
* **Dependensi:** `T-010`, `T-012`.
* **Langkah Implementasi:**
  1. Buat `WhisperingForest.tscn` & portal transisi di `GreenvaleVillage.tscn`.
  2. Buat `MonsterSpawn.tscn` pemicu event `battle_start`.
  3. Verifikasi `RemotePlayer` hanya tampil ketika rekan berada di `region` yang sama.
* **Kebutuhan Testing:** Uji 2 pemain: 1 di hutan lawan monster, 1 di desa menerima pop-up "Gabung Bantu".

---

### `T-017` — Dungeon *Ancient Depths* Lantai 1–5 & Boss 1 (🎯 Penutup MVP v0.1!) `[MVP v0.1]`
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `dungeon_progress` & `dungeon_boss_cooldowns`, validasi lantai & checkpoint bersama, Boss Lantai 5 dengan cooldown 1 hari in-game / 60 menit (**2A**), peti harta, dan scene `AncientDepthsFloor.tscn`.
* **Tujuan:** Menyelesaikan **Milestone 2 (MVP Playable v0.1)** — seluruh loop inti game dapat dimainkan berdua dari bertani hingga menaklukkan Boss pertama!
* **Kriteria Selesai (Acceptance Criteria):**
  * Membuka lantai baru & checkpoint Lantai 5 tersimpan sebagai progres bersama dunia.
  * Boss Lantai 5 menolak `Escape`, memvalidasi kemenangan di server, memberi hadiah langka, dan mengaktifkan cooldown 60 menit (**2A**).
  * Setelah kalah di dungeon, checkpoint Lantai 5 tetap terjaga.
* **Dependensi:** `T-016`.
* **Langkah Implementasi:**
  1. Buat model & migrasi `0006_dungeon_progress.py`.
  2. Buat `dungeon_service.py` (validasi lantai, checkpoint, Boss cooldown UTC, peti harta).
  3. Buat `AncientDepthsFloor.tscn` (Lantai 1–4 monster normal, Lantai 5 ruang Boss).
* **Kebutuhan Testing:** Unit test `pytest` cooldown Boss 60 menit + uji playthrough penuh MVP v0.1 dari Register sampai kalahkan Boss Lantai 5!

---

### `T-018` — Ekspansi Dungeon *Ancient Depths* Lantai 6–15 (Boss 2 & Boss 3) `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan monster tingkat menengah (Lantai 6–9), Boss 2 (Lantai 10 + Checkpoint 2), monster elite (Lantai 11–14), Boss 3 (Lantai 15 + Checkpoint 3), status efek dasar (Poison/Stun/Buff), dan equipment *Rare/Epic/Legendary*.
* **Tujuan:** Menyediakan tantangan RPG jangka panjang menuju Level 50.
* **Kriteria Selesai (Acceptance Criteria):**
  * Semua 15 lantai dan 3 Boss memiliki pola serangan, cooldown, checkpoint, dan tabel loot terpisah di `monsters.json`.
* **Dependensi:** `T-017`.
* **Langkah Implementasi:**
  1. Perluas `monsters.json` & `items.json` untuk Lantai 6–15.
  2. Tambahkan dukungan status effect pada `combat_engine.py` dan `BattleScene.tscn`.
* **Kebutuhan Testing:** Unit test mekanik status effect & Boss 2/3; uji balance kesulitan party 2 pemain.

---

### `T-019` — Sistem Quest, Dialog NPC & Narasi Misteri Isekai Bertahap `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Membuat tabel `world_quests`, sistem dialog NPC modular (`server/config/quests.json`), interaksi prasasti/artefak reruntuhan di dungeon, dan progres cerita misteri tanpa cutscene paksa.
* **Tujuan:** Menghidupkan dunia *Another World* dan menyajikan petunjuk bertahap tentang asal-usul kedua karakter.
* **Kriteria Selesai (Acceptance Criteria):**
  * Progres quest cerita tersimpan bersama di server dan memberi hadiah *Personal Gold* / EXP / petunjuk lore.
  * Pemain bebas mengerjakan quest kapan saja tanpa memblokir aktivitas bertani/eksplorasi.
* **Dependensi:** `T-017`.
* **Langkah Implementasi:**
  1. Buat migrasi `world_quests` & `quest_service.py`.
  2. Buat `DialogueBox.tscn` & `QuestLogModal.tscn` di Godot 4.
* **Kebutuhan Testing:** Unit test validasi syarat selesai quest & pencegahan klaim hadiah ganda.

---

## Fase 7 — Persistent World & Polish Tickets (`[v1.0]`)

### `T-020` — World Clock Penuh (Siang/Malam), Cuaca & Jadwal NPC `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menghubungkan `world_clock.py` dengan efek pencahayaan siang/sore/malam (`CanvasModulate`) di Godot 4, sistem cuaca deterministik dari server (cerah/hujan), serta jadwal perpindahan posisi NPC desa sesuai jam in-game.
* **Tujuan:** Membuat dunia terasa hidup dan dinamis meski tanpa simulasi berat saat kosong.
* **Kriteria Selesai (Acceptance Criteria):**
  * Kedua pemain melihat fase waktu dan cuaca yang identik di saat bersamaan.
  * NPC berpindah lokasi (misal toko buka siang, pulang malam) mengikuti jam server.
* **Dependensi:** `T-017`.
* **Langkah Implementasi:**
  1. Tambahkan kalkulator cuaca deterministik di `world_clock.py`.
  2. Tambahkan `DayNightController.gd` & jadwal NPC di `GreenvaleVillage.gd`.
* **Kebutuhan Testing:** Uji konsistensi jam & cuaca pada 2 klien sekaligus.

---

### `T-021` — Reconnection Penuh (Termasuk Tengah Battle) & Audit Keamanan `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Memastikan pemain yang putus sinyal di tengah `BattleScene` otomatis masuk kembali ke giliran battle yang masih aktif saat login ulang (dengan *grace period*), serta audit rate-limiting dan transaksi anti-duplikasi seluruh endpoint.
* **Tujuan:** Menjamin pengalaman multiplayer stabil di jaringan seluler (Android/iOS) dan Web.
* **Kriteria Selesai (Acceptance Criteria):**
  * Menutup & membuka ulang klien saat battle berlangsung langsung memulihkan `BattleScene` dengan HP & giliran akurat.
  * Seluruh tes konkurensi anti-duplikasi (storage, farm, economy, world join) lolos 100%.
* **Dependensi:** `T-010`, `T-017`.
* **Langkah Implementasi:**
  1. Isi field `active_battle` pada pesan `world_joined` di `ws_router.py`.
  2. Tangani pemulihan otomatis `active_battle` di `GameState.gd` & `GreenvaleVillage.gd`.
  3. Tambahkan suite test konkurensi menyeluruh di `server/tests/`.
* **Kebutuhan Testing:** Simulasi matikan internet / refresh tab di tengah battle lalu sambungkan kembali.

---

### `T-022` — Kontrol Layar Sentuh (Mobile), Audio & Polish UI `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menambahkan `TouchControls.tscn` (Virtual Joystick + tombol Interaksi yang otomatis muncul di perangkat sentuh), *safe area* untuk layar ber-notch, serta BGM & SFX *cozy fantasy* dengan tombol *mute*.
* **Tujuan:** Membuat game nyaman dimainkan di Android/iOS sama baiknya dengan PC/Web.
* **Kriteria Selesai (Acceptance Criteria):**
  * Semua tombol UI memiliki ukuran sentuh nyaman (minimal setara 48dp).
  * Virtual Joystick tampil otomatis di layar sentuh dan tersembunyi di desktop.
* **Dependensi:** `T-017`.
* **Langkah Implementasi:**
  1. Buat `TouchControls.tscn` yang mengisi `Player.touch_direction`.
  2. Buat `AudioManager.gd` untuk BGM desa/hutan/battle & SFX aksi.
* **Kebutuhan Testing:** Uji kontrol di layar sentuh HP atau emulator mobile.

---

## Fase 8 — Cross-Platform Release Tickets (`[v1.0]`)

### `T-023` — Deploy Authoritative Server Produksi (HTTPS + WSS + PostgreSQL) `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Menyiapkan Dockerfile/deployment untuk server FastAPI + PostgreSQL terkelola dengan sertifikat SSL (`https://` & `wss://`), rotasi secret `.env`, dan backup database berkala.
* **Tujuan:** Menyediakan 1 server pusat online agar kedua pemain dapat bermain dari mana saja lintas perangkat.
* **Kriteria Selesai (Acceptance Criteria):**
  * `https://<domain>/health` mengembalikan `connected` dan `wss://<domain>/ws/...` dapat diakses dari Browser, PC, dan HP.
* **Dependensi:** `T-021`.
* **Langkah Implementasi:**
  1. Buat `server/Dockerfile` & panduan deploy produksi.
  2. Jalankan migrasi `alembic upgrade head` di database produksi.
* **Kebutuhan Testing:** Uji login, Invite Code, dan WebSocket ke server produksi dari 2 jaringan internet berbeda.

---

### `T-024` — Ekspor & Verifikasi Lintas Platform: Windows PC & Web Browser `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Mengatur preset ekspor Godot 4 untuk **Windows (.exe)** dan **Web (HTML5 single-threaded + Compatibility Renderer)**, lalu menguji permainan co-op antara 1 pemain di Windows PC dan 1 pemain di Web Browser.
* **Tujuan:** Memastikan versi PC dan Web berjalan stabil tanpa masalah CORS/WebSocket/WebGL.
* **Kriteria Selesai (Acceptance Criteria):**
  * Pemain Windows PC dan Pemain Web Browser masuk ke 1 dunia yang sama, bertani, dan menaklukkan Boss bersama tanpa error.
* **Dependensi:** `T-023`.
* **Langkah Implementasi:**
  1. Konfigurasi `export_presets.cfg` untuk Windows & Web.
  2. Hosting hasil build Web di HTTPS dan verifikasi `CORS_ORIGINS` server.
* **Kebutuhan Testing:** Checklist QA lintas browser (Chrome, Edge, Firefox, Safari).

---

### `T-025` — Ekspor & Verifikasi Lintas Platform: Android & iOS `[v1.0]`
* **Status:** `DONE`
* **Deskripsi:** Mengatur preset ekspor Godot 4 untuk **Android (APK/AAB)** dan **iOS (Xcode di macOS)**, lalu memverifikasi co-op lintas semua 4 platform (Android ↔ iOS ↔ Web ↔ Windows PC) pada server dan dunia yang sama.
* **Tujuan:** Mencapai **Milestone 3 (Full Cross-Platform Release v1.0)** sesuai target awal proyek.
* **Kriteria Selesai (Acceptance Criteria):**
  * Semua aturan gameplay, UI sentuh, *reconnection*, dan data dunia konsisten di Android, iOS, Web, dan Windows PC.
* **Dependensi:** `T-022`, `T-024`.
* **Langkah Implementasi:**
  1. Setup Android SDK & ekspor APK uji; tes di perangkat Android asli.
  2. Ekspor proyek Xcode di macOS & tes di perangkat iOS (TestFlight).
* **Kebutuhan Testing:** Sesi uji main co-op end-to-end lintas perangkat + verifikasi *offline progression* setelah menutup aplikasi.


---

## Fase 9 — Visual & Tileset Upgrade (`[v1.1]` — Aset *Mystic Woods*)

### `T-026` — Impor Aset *Mystic Woods* & Upgrade Sprite Karakter (`Player` & `RemotePlayer`) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Menyalin seluruh sprite & tileset `mystic_woods_free_2.2/sprites/` ke `client/assets/sprites/mystic_woods/` dan meng-upgrade `Player.tscn` & `RemotePlayer.tscn` menggunakan `player.png` (animasi idle & walk 4 arah).
* **Kriteria Selesai:** Karakter lokal & rekan tampil menggunakan sprite `player.png` dengan animasi jalan 4 arah yang halus.

---

### `T-027` — Upgrade Lingkungan *Greenvale Village* (Rumput, Jalan, Pagar, Pohon & Dekorasi) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Meng-upgrade `GreenvaleVillage.tscn` memakai `grass.png`, `plains.png`, `fences.png`, `decor_16x16.png`, dan `objects.png` (pohon, semak, batu, pagar kebun).
* **Kriteria Selesai:** Desa Greenvale tampil dengan rumput, jalan, pohon, pagar, dan dekorasi pixel art 16×16 yang rapi.

---

### `T-028` — Upgrade Interior *SharedHouse* (Lantai Kayu, Karpet, Dinding, Pintu & Peti) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Meng-upgrade `SharedHouse.tscn` memakai `floors/wooden.png`, `floors/carpet.png`, `walls/walls.png`, `walls/wooden_door.png`, dan `objects/chest_01.png` untuk peti Gudang Bersama.
* **Kriteria Selesai:** Interior rumah bersama tampil cozy dengan lantai kayu, karpet, dinding, pintu, dan peti harta.

---

### `T-029` — Upgrade *Whispering Forest* & Sprite Monster (`slime.png`, `skeleton.png`) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Meng-upgrade `WhisperingForest.tscn` dan `MonsterSpawn.tscn` memakai rumput hutan, pepohonan/bebatuan dari `objects.png`, serta sprite monster `slime.png` & `skeleton.png`.
* **Kriteria Selesai:** Hutan Berbisik dipenuhi pepohonan, bebatuan, dan monster bersprite asli.

---

### `T-030` — Upgrade *Silverlake* (Danau, Teratai, Batu Air) & *Ironpeak* (Bebatuan & Tambang) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Meng-upgrade `Silverlake.tscn` memakai `water-sheet.png`, `water_lillies.png`, `water_decorations.png`, `rock_in_water_01.png`, serta `Ironpeak.tscn` memakai bebatuan & lantai batu.
* **Kriteria Selesai:** Danau Perak dan Puncak Besi tampil dengan air, teratai, batu air, dan bebatuan tambang 16×16.

---

### `T-031` — Upgrade *Ancient Depths* (Lantai/Dinding Dungeon, Peti Harta & Boss) `[v1.1]`
* **Status:** `DONE`
* **Deskripsi:** Meng-upgrade `AncientDepthsFloor.tscn` memakai `floors/flooring.png`, `walls/walls.png`, `chest_02.png`, serta sprite `skeleton.png` / Boss di Lantai 5.
* **Kriteria Selesai:** Seluruh lantai dungeon dan ruang Boss tampil dengan nuansa reruntuhan batu & peti harta.


---

## Fase 10 — Quality & Gameplay Polish (`[v1.2]` — Tanpa Fitur Baru, Fokus Kualitas Game)

### `Q-001` — Collision & Y-Sort Semua Objek Lingkungan
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Membungkus seluruh pohon, batu, sumur, kandang, pagar, dan NPC dengan `StaticBody2D` + `CollisionShape2D` di bagian dasar objek serta Y-Sort rapi agar tidak ada objek yang bisa ditembus.
* **Implementasi:** Menambahkan helper `client/scripts/systems/WorldPropHelper.gd` (`spawn_solid_prop`, `spawn_solid_npc`, `add_map_boundaries`, `add_blocking_zone`) dan menerapkannya ke seluruh 6 peta (`GreenvaleVillage.gd`, `SharedHouse.gd`, `WhisperingForest.gd`, `Silverlake.gd`, `Ironpeak.gd`, `AncientDepthsFloor.gd`), termasuk *Y-Sort* rumah/pagar, batas tepi peta, dan pembatas air di *Silverlake*.

### `Q-002` — Visual `BattleScene` ala JRPG (Sprite, Animasi Serangan & Floating Damage)
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Mengubah `BattleScene` dari teks polos menjadi arena JRPG visual dengan sprite karakter & monster/Boss, animasi *lunge*/hit-flash, dan angka damage melayang.
* **Implementasi:** Menambahkan `client/scripts/battle/BattleUnitView.gd` (`player.png` animasi idle/slash/KO + mapping seluruh 8 monster/Boss di `monsters.json` ke sprite `custom/mobs/`, bayangan kaki, HP bar warna adaptif, badge status `[DEF/PSN/STN/ATK/KO]`, indikator panah giliran, dan pemilihan target klik/tap) serta memperbarui `BattleScene.tscn` & `BattleScene.gd` dengan latar arena per wilayah/Boss, pemutaran animasi giliran berurutan (*lunge*, *hit-flash*, *screen micro-shake* saat CRIT, *heal/revive/defend glow*), *floating damage*, log nama unit yang rapi, dan kembali otomatis ke wilayah asal (`1C`/`5A`).

### `Q-003` — Interaksi Langsung di Peta (`E` / Tombol Aksi + Prompt Indikator)
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Menambahkan zona interaksi (`Area2D`) + prompt `[E]` pada pintu rumah, NPC (*Pak Budi*, *Tetua Sari*), peti gudang, dan petak kebun (`FarmPlot`) agar semua terasa interaktif langsung di dunia.
* **Implementasi:** Menambahkan `client/scripts/systems/InteractableZone.gd` (prompt `[E]` mengambang yang otomatis memilih objek terdekat), memasang interaksi langsung di `GreenvaleVillage.gd` (pintu rumah, *Pak Budi*, *Tetua Sari* + `DialogueBox`, sumur desa, dan 18 petak `FarmPlot.tscn` interaktif + `TouchControls`) dan `SharedHouse` (`Player` berjalan di dalam rumah + peti gudang, dapur/crafting, dan pintu keluar). Sekaligus menerapkan tema UI global `client/assets/themes/compact_480p.tres` (`project.godot`), `ScrollContainer`, dan `autowrap`/`ellipsis` di seluruh modal & HUD (`CharacterStatusModal`, `ShopModal`, `CraftingModal`, `InventoryModal`, `DialogueBox`, `JoinBattleToast`, `BattleScene`, dan HUD peta) agar tombol tidak kebesaran dan teks tidak keluar layar `480×270`.

### `Q-004` — Transisi Peta Alami via Portal/Gerbang
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Menyambungkan perpindahan antar peta (*Greenvale Village* ↔ *Whispering Forest* ↔ *Ancient Depths* / *Silverlake* / *Ironpeak*) lewat gerbang/jalan di tepi peta.
* **Implementasi:** Menambahkan `client/scripts/systems/PortalGate.gd` (gerbang bercahaya berdenyut, papan penunjuk arah, *arm delay* anti-loop, transisi *fade* hitam singkat) dan `pending_spawn_position` di `GameState.gd` agar karakter tiba tepat di sisi gerbang seberangnya. Menghubungkan seluruh 5 wilayah (*Greenvale Village* Timur ↔ *Whispering Forest* Barat/Timur ↔ *Ancient Depths* Barat + tangga `[E]`, *Greenvale* Selatan ↔ *Silverlake* + dermaga pancing `[E]`, *Greenvale* Utara ↔ *Ironpeak* + urat bijih `[E]`, serta *SharedHouse* ↔ depan pintu rumah).

### `Q-005` — Kualitas Peta TileMap, Animasi Idle & Partikel Langkah
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Merapikan ground/jalan memakai tileset `grass.png`/`plains.png`, animasi idle ringan pada monster & NPC, serta partikel debu (`dust_particles_01.png`) saat karakter berjalan.
* **Implementasi:** Menambahkan `client/scripts/systems/MapVisualHelper.gd` (`TileMapLayer` dengan `grass.png` & `plains.png`, taburan mikro `decor_8x8.png`, animasi air `water1..6.png`, dan animasi idle/bernapas `attach_idle_bob`), menerapkan TileMap + dekorasi di `GreenvaleVillage`, `WhisperingForest`, `Silverlake` (beserta perbaikan 6-frame `water_lillies.png`), `Ironpeak`, animasi idle pada NPC, monster, & Boss `AncientDepthsFloor`, serta partikel debu langkah (`dust_particles_01.png`) di `Player.gd`.

### `Q-006` — Proporsi Skala Sprite & Polish UI Resolusi `480×270`
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Menyelaraskan proporsi ukuran semua sprite terhadap karakter dan merapikan layout/font HUD serta modal agar bersih di desktop maupun layar sentuh.
* **Implementasi:** Menyelaraskan skala semua pohon, rumah, kandang, sumur, batu, semak, NPC (*Pak Budi*, *Tetua Sari*), monster, & Boss berdasarkan dimensi piksel asli agar proporsional terhadap `Player` (~18px), menambahkan bayangan kaki & outline nama tajam pada `Player` & `RemotePlayer`, memperkecil D-Pad & tombol `Aksi` `TouchControls.tscn` agar pas di layar `480×270`, serta merapikan `LoginScene.tscn` dan `WorldLobbyScene.tscn`.

### `Q-007` — Efek Visual & Feedback Kebun Bersama, Memancing & Menambang
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Memperjelas umpan balik visual saat bertani di `FarmPlot`, memancing di *Silverlake*, menambang di *Ironpeak*, dan membuka peti di *Ancient Depths*.
* **Implementasi:** Menambahkan `spawn_world_floating_text` & `spawn_pixel_burst` di `MapVisualHelper.gd`; merapikan visual `FarmPlot.gd` (alur bajakan tanah, 4 tahap tumbuh distinct, kilau & pantulan siap panen, teks melayang `"Ditanam!"` / `"Disiram!"` / `"+1 Panen!"`); serta memasang cipratan air, percikan bijih, kilau peti, dan teks hadiah melayang di `Silverlake.gd`, `Ironpeak.gd`, & `AncientDepthsFloor.gd`.

### `Q-008` — Atmosfer Siang/Malam, Cuaca Hujan & Pencahayaan Wilayah
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Menghidupkan siklus waktu & cuaca dari server (`DayNightController`) di seluruh peta luar ruangan dan memberi suasana khas di dalam rumah serta dungeon.
* **Implementasi:** Meningkatkan `DayNightController.gd` dengan transisi warna *tween* halus, overlay hujan piksel animasi saat `weather == "rain"`, serta mode suasana `outdoor`, `indoor`, dan `dungeon` (termasuk pergeseran atmosfer ruang Boss Lantai 5) lalu memasangnya di seluruh 6 peta (`GreenvaleVillage`, `WhisperingForest`, `Silverlake`, `Ironpeak`, `SharedHouse`, `AncientDepthsFloor`).

### `Q-009` — Efek Suara Retro Prosedural (`AudioManager`) & Tombol Mute HUD
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Memberikan umpan balik suara instan untuk interaksi, panen, portal, dan pertarungan tanpa ketergantungan file `.wav` eksternal, lengkap dengan tombol mute cepat.
* **Implementasi:** Memperbarui `AudioManager.gd` dengan bank 9 SFX 16-bit PCM `AudioStreamWAV` prosedural (`ui_click`, `interact`, `water`, `harvest`, `portal`, `hit`, `crit`, `heal`, `victory`), 3 channel SFX paralel, dan helper tombol `SFX: ON/OFF` di bilah HUD `GreenvaleVillage.gd`, lalu menyambungkannya ke `BattleScene.gd`, `PortalGate.gd`, `InteractableZone.gd`, `FarmPlot.gd`, `Silverlake.gd`, `Ironpeak.gd`, dan `AncientDepthsFloor.gd`.

### `Q-010` — Sinkronisasi Rekan Co-op Seragam, Toast `1C` Semua Peta & Audit Penuh
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Fokus:** Memastikan kehadiran `RemotePlayer` sesuai wilayah dan pop-up **"Gabung Bantu" (`1C`)** aktif di semua 6 peta, ditambah audit konsistensi seluruh klien & server.
* **Implementasi:** Menambahkan `client/scripts/systems/CoopMapSync.gd` untuk menyinkronkan gerak lokal, memfilter `RemotePlayer` per wilayah, dan memasang `JoinBattleToast` di seluruh peta (`WhisperingForest`, `Silverlake`, `Ironpeak`, `AncientDepthsFloor`, `SharedHouse`, serta filter wilayah di `GreenvaleVillage`); menambahkan partikel debu langkah di `RemotePlayer.gd`; mereset tombol gabung di `JoinBattleToast.gd`; serta memverifikasi 0 error pada audit 54 file klien (`.gd`/`.tscn`/`.tres`/`res://`/`@onready`), 7 config JSON, dan seluruh kode Python server.


---

## Fase 11 — Bugfix & Temuan QA Playtest (`[v1.2.1]` — 3 `DONE`, 2 Belum Tes, 2 Mencari Aset Baru)

### `B-001` — Ganti Aset Interior Rumah (`SharedHouse.tscn`)
* **Status:** `TODO (Menunggu Aset Pengganti)`
* **Temuan:** Aset `carpet.png` dari *Mystic Woods Free* memiliki watermark **"Premium Version!"** di tengah ruangan. Ditunda hingga aset interior pengganti yang lebih cocok tersedia sesuai arahan user.

### `B-002` — Fix `BattleScene` Stuck (Tidak Bisa Aksi & Tidak Bisa Keluar)
* **Status:** `DONE`
* **Temuan:** Saat masuk ke `BattleScene`, arena kosong, semua 4 tombol aksi (*Attack/Defend/Item/Escape*) nonaktif, dan tidak ada jalan keluar dari battle (terutama saat mode offline / belum menerima payload `battle_started`).
* **Implementasi:** Menambahkan `pending_battle_request` di `GameState.gd` (diisi oleh `MonsterSpawn.gd` dan `AncientDepthsFloor.gd`), tombol darurat **`Keluar`** (`EmergencyExitButton`) + dukungan `ESC` di `BattleScene.tscn`/`BattleScene.gd`, watchdog timeout 3,5 detik & pemulihan error server saat online, serta **mode latihan pertarungan lokal/offline** lengkap (Attack, Defend -50%, 3× Potion, Escape/Boss No-Escape, AI musuh, animasi lunge/hit-flash/CRIT, dan layar hasil kembali ke wilayah asal).

### `B-003` — Lengkapi Collision Semua Objek di Seluruh Peta
* **Status:** `DONE`
* **Temuan:** Masih ada objek lingkungan (seperti batu besar di *Ironpeak* dan objek dekorasi lain) yang collider-nya terlalu kecil dibanding ukuran sprite sehingga karakter masih bisa masuk ke dalam objek.
* **Implementasi:** Menetapkan `collision_layer = 1` & `collision_mask = 1` eksplisit di `WorldPropHelper.gd` dan menyesuaikan ukuran serta offset `CollisionShape2D` agar menutupi badan solid seluruh prop (batu besar, urat bijih, pohon, semak, kayu tumbang, sumur, kandang, tunggul, & peti) di `Ironpeak.gd`, `GreenvaleVillage.gd`, `WhisperingForest.gd`, `Silverlake.gd`, dan `SharedHouse.gd`.

### `B-004` — Ganti Aset Air *Silverlake* & Tileset Rumput (Bebas Watermark)
* **Status:** `TODO (Mencari Aset Baru)`
* **Temuan:** Aset `water1.png` dari *Mystic Woods Free* menampilkan watermark **"Premium Version!"** berulang di seluruh danau. Implementasi sementara memakai `TileSet_V2` masih akan diganti dengan aset rumput & air baru yang lebih cocok sesuai arahan user.
* **Progres Sementara:** Memisahkan `TileSet_V2` (131 tile 32×32 individual + 6 atlas di `client/assets/sprites/custom/tilesets/`), menerapkan 47-tile autotile rumput + jalan tanah di `MapVisualHelper.build_tilemap_ground` (*Greenvale Village*, *Whispering Forest*) serta GPU shader danau `build_tilemap_lake` di `Silverlake.gd`; status dibuka kembali untuk mencari aset visual pengganti yang lebih baik.

### `B-005` — Tambah Collision Batu di Dungeon *Ancient Depths*
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Temuan:** Aset batu besar (`rock_big.png`) di `AncientDepthsFloor.tscn` memiliki collider terlalu kecil sehingga pemain bisa berjalan masuk ke dalam batu.
* **Implementasi:** Memperbesar dan menyelaraskan collider `rock_big.png` menjadi `Vector2(36, 26)` offset `Vector2(0, -7)` (menutupi penuh badan batu `41×39px`) serta merapikan collider `chest_02.png` dan penjaga/Boss di `AncientDepthsFloor.gd`.

### `B-006` — Fix Spam Farming / Gathering Tanpa Cooldown (Infinite Resource)
* **Status:** `DONE`
* **Temuan:** Fitur farming / gathering (memancing, menambang, panen) masih bisa di-spam terus-menerus hanya dengan menekan `E` tanpa cooldown atau reset spawn sehingga menghasilkan resource tak terbatas (terutama di mode offline).
* **Implementasi:** Menambahkan pelacakan cooldown persisten `GameState.resource_cooldowns` (sinkron ISO `respawn_at` UTC server maupun cooldown offline & tahan pindah peta) + `GameState.offline_farm_plots`:
  * `FarmPlot.gd`: timer tumbuh nyata (`15d` offline / `ready_at` server online), *debounce* 0,45 detik, kunci permintaan online hingga konfirmasi `farm_plot_updated` (lepas instan jika `action_error`), dan penghitung waktu pada prompt `[E]`.
  * `Silverlake.gd` & `Ironpeak.gd`: kunci in-flight & cooldown memancing (`20d` offline / 5m server) serta menambang besi/kristal (`25d`/`35d` offline / 12m–20m server), tombol otomatis nonaktif dengan hitung mundur, dan sprite urat tambang meredup saat regenerasi.
  * `AncientDepthsFloor.gd`: peti per lantai hanya bisa dibuka 1 kali per kunjungan lantai.

### `B-007` — Fix EXP Tidak Masuk ke Panel Status & Gagal Alokasi Stat (Offline & Online)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Temuan:** Saat mengalahkan musuh, teks `+EXP` muncul di atas monster tetapi ketika membuka Panel Status (`CharacterStatusModal`), EXP tetap `0 / 100`, `Sisa Stat Points` tetap `0`, dan tombol `Terapkan Alokasi Stat` tidak menaikkan atribut (terutama di mode offline maupun karena payload online belum mengirim `current_exp`/`stat_points`/`derived`). Selain itu `GameState.get_action_attack_power()` sebelumnya membaca kunci `"attack"` alih-alih `"physical_atk"`.
* **Implementasi:**
  * `server/app/game_server/ws_router.py`: Melengkapi `world_joined["self"]` (`exp`, `exp_to_next_level`, `stat_points`, `str/vit/agi/int_stat/luk`, `max_hp`) dan `_persist_action_rewards` (`current_exp`, `exp_to_next_level`, `stat_points`, `stat_points_gained`, `current_hp`, `max_hp`, `derived`) serta menyinkronkan HP sesi saat naik level.
  * `client/scripts/autoload/GameState.gd`: Menambahkan `ensure_self_character_defaults()`, `recompute_local_derived_stats()` (selaras 100% dengan `formulas.json`), dan `allocate_offline_stats()`; memperbaiki `grant_action_reward()` & `apply_mob_killed()` agar langsung memperbarui `self_character["exp"]`, `level`, `exp_to_next_level`, `stat_points` (`+5` per naik level), dan `derived`; serta memperbaiki `get_action_attack_power()` agar membaca `physical_atk` sehingga kenaikan STR langsung menambah damage pedang.
  * `client/scripts/ui/CharacterStatusModal.gd` & `ActionCombatHUD.gd`: Menyambungkan `action_stats_changed` + refresh otomatis dari server saat modal dibuka di mode online, menambahkan tombol `-1` & dukungan penuh alokasi stat + kustomisasi di mode offline maupun online, serta menambahkan bar **`Lv. / EXP`** (berubah emas `(+5 Stat!)` saat ada poin belum dipakai) di `ActionCombatHUD.gd`.

---

## Fase 12 — Integrasi Server ↔ Klien & Kelengkapan Gameplay (`[v1.3]` — ✅ 7/7 Selesai Diimplementasikan)

### 🔴 Prioritas Tinggi — Alur Main Inti (✅ 3/3 Selesai Diimplementasikan)

#### `I-001` — Tombol `Pasang (Equip)` di `InventoryModal` & Tab `Jual (Sell)` di `ShopModal`
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Prioritas:** `🔴 TINGGI`
* **Temuan Audit:** Di `InventoryModal.gd`, pemain baru bisa transfer Personal ↔ Shared dan *Unequip* — belum ada tombol **Pasang (`Equip`)** untuk senjata/armor di tas Personal. Di `ShopModal.gd`, baru tersedia Beli & Sumbang 25G — belum ada tab/tombol **Jual (`Sell`)** ke `/shop/sell` (hasil panen → `Household Gold`, loot pribadi → `Personal Gold`).
* **Implementasi:**
  * `InventoryModal.gd`: Memuat katalog item dari `/config/master` (+ *fallback*), menampilkan nama ramah & tombol **`Pasang`** pada setiap item kategori `weapon` / `armor` di tab Personal (`NetworkManager.equip_item`), serta langsung menyinkronkan `derived` (`max_hp`, `physical_atk`, `defense`) ke `GameState.self_character`.
  * `ShopModal.tscn` & `ShopModal.gd`: Menambahkan tab **`Beli Item`** dan **`Jual Item`**, menampilkan isi tas pribadi beserta harga jual & label dompet tujuan (`Kas Rumah` untuk hasil panen bersama, `Pribadi` untuk loot), tombol **`Jual 1`** (`NetworkManager.shop_sell`), serta pembaruan saldo `Personal Gold` & `Household Gold` instan.

#### `I-002` — Snapshot Awal Kebun Bersama (`4b-A`) & Sinkronisasi Progres Dungeon Lantai 1–15
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Prioritas:** `🔴 TINGGI`
* **Temuan Audit:** Event `world_joined` di `ws_router.py` belum menyertakan daftar 18 `farm_plots`, sehingga tanaman yang tumbuh secara *offline* belum langsung muncul saat pemain login ulang. Selain itu, `AncientDepthsFloor.gd` baru mendukung Lantai 1–5 tanpa sinkronisasi `GET /dungeon/progress` / `POST /dungeon/clear-floor` (dan `ClearFloorRequest` di `dungeon_router.py` masih dibatasi `le=5`, padahal `monsters.json` sudah memuat Lantai 1–15 + 3 Boss).
* **Implementasi:**
  * `ws_router.py` & `dungeon_router.py`: `world_joined` kini memuat snapshot `farm_plots` (status real-time berdasarkan UTC `4b-A`) & `dungeon_progress`; `ClearFloorRequest` diperluas ke `le=15`; `battle_start` memvalidasi lantai terbuka & cooldown Boss 60 menit (`2A`) via `dungeon_service`; kemenangan battle dungeon otomatis membuka lantai berikutnya (`unlock_next_floor`) & mencatat cooldown Boss (`record_boss_defeat`).
  * `GameState.gd`, `NetworkManager.gd`, `FarmPlot.gd`, `GreenvaleVillage.gd`, `AncientDepthsFloor.gd`, & `BattleScene.gd`: Kebun langsung merender seluruh snapshot `farm_plots` secara *silent* saat masuk/kembali ke desa; `AncientDepthsFloor` diperluas penuh ke **Lantai 1–15** (Cave Golem, Boss 1 Ancient Guardian Lt.5, Crystal Spider, Boss 2 Obsidian Knight Lt.10, Void Stalker, Boss 3 Abyssal Overlord Lt.15), sinkronisasi `GET /dungeon/progress`, kunci lantai belum terbuka saat online, tombol lompat cepat **Checkpoint (`CP Lt.5/10/15`)**, serta info progres terbuka di layar menang `BattleScene`.

#### `I-003` — Sinkronisasi Real-Time Perpindahan Wilayah Rekan (`partner_region_changed`)
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Prioritas:** `🔴 TINGGI`
* **Temuan Audit:** `NetworkManager.gd` belum menangani event perubahan wilayah rekan (`change_region`), sehingga `RemotePlayer` baru hilang/muncul setelah rekan mengirim paket `player_move`. Selain itu `VALID_REGIONS` di `ws_router.py` belum mencantumkan `silverlake` & `ironpeak`.
* **Implementasi:**
  * `ws_router.py`: Menambahkan `"silverlake"` & `"ironpeak"` ke `VALID_REGIONS` (seluruh 6 wilayah), memvalidasi koordinat spawn finite, mengirim konfirmasi `region_changed` ke pengirim, dan mem-broadcast event **`partner_region_changed`** ke rekan.
  * `NetworkManager.gd`, `GameState.gd`, `CoopMapSync.gd`, `GreenvaleVillage.gd`, & `WhisperingForest.gd`: Menambahkan sinyal `partner_region_changed` sehingga `partner_state["region"]` dan visibilitas `RemotePlayer` langsung diperbarui seketika di seluruh 6 wilayah.

---

### 🟡 Prioritas Menengah — Fitur Backend v1.0 ke UI Godot

#### `I-004` — UI `QuestLogModal` & Integrasi Dialog Quest NPC ke Server (`quest_router.py`)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH`
* **Temuan Audit:** Endpoint `/quests/catalog`, `/quests/start`, `/quests/complete` dan 3 quest cerita di `quests.json` sudah siap di server, tetapi Godot belum memiliki `QuestLogModal.tscn` dan dialog *Tetua Sari* masih menggunakan teks statis lokal.
* **Implementasi:**
  * **Backend (`server/`):**
    * `services/quest_service.py`: Menambahkan `list_world_quests()` (status per-dunia `available`/`active`/`completed`, pemetaan `npc_key`, serta *gating* catatan *lore* agar hanya terbuka setelah misi selesai) dan melengkapi payload `complete_quest()` dengan `title`, `level`, `exp`, `exp_to_next_level`, `stat_points`, & `derived`.
    * `api/quest_router.py` & `game_server/ws_router.py`: Menambahkan validasi format `quest_code` ketat (`^[a-z0-9_]+$`), mengembalikan `world_quests` di `GET /quests/catalog`, mengunci baris `Character` (`SELECT ... FOR UPDATE`) saat klaim hadiah (anti-double-claim & anti-race-condition co-op), menyertakan snapshot awal `quests` di `world_joined`, serta menyiarkan event real-time `quests_updated` ke `WorldRoom` saat salah satu pemain memulai atau menyelesaikan misi.
    * `tests/test_quests.py`: Memperluas pengujian untuk `list_world_quests()`, *lore gating*, validasi `QuestActionRequest`, dan siaran WebSocket co-op `quests_updated`.
  * **Klien Godot (`client/`):**
    * `NetworkManager.gd` & `GameState.gd`: Menambahkan helper REST `get_quests_catalog`, `start_quest`, `complete_quest`, handler WS `quests_updated`, sinkronisasi hadiah EXP/Level/Stat/Gold (`apply_quest_completion_rewards`), serta fallback penuh Mode Offline untuk ke-3 misi utama.
    * `QuestLogModal.tscn` & `QuestLogModal.gd`: Membuat UI **Buku Misi & Lore** bergaya perkamen & kayu berukir (`CozyUiThemeHelper`) dengan panggung potret *Tetua Sari* & *Pak Budi*, balon dialog responsif, tab **`Semua` / `Aktif` / `Lore`**, tombol **`Terima Misi`** & **`Klaim Hadiah`**, serta dukungan `ESC` dan sinkronisasi co-op instan.
    * `GreenvaleVillage.gd` & `ShopModal.gd`: Menambahkan tombol **`Misi`** di bilah HUD desa, mendaftarkan `_quest_modal` pada pengecekan modal (otomatis menyembunyikan `ActionCombatHUD`), menghubungkan interaksi `[E]` *Tetua Sari* langsung ke misi miliknya, menambahkan pintasan **`Misi (!)`** di Toko *Pak Budi* serta indikator `(!)` dinamis pada prompt interaksi kedua NPC.

#### `I-005` — Sistem Peternakan Co-op, Offline Progression, & Housing/Farm Upgrades (`BarnModal` + `HousingUpgradeModal`)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH`
* **Implementasi:**
  * **Backend (`server/`):**
    * `config/items.json`: Menambahkan `egg` (25G), `milk` (45G), `wool` (40G) dengan `is_shared_farm_product: true` (hasil jual masuk `Household Gold`) serta `animal_feed` (10G).
    * `models/housing.py` & `alembic/versions/0010_animal_care_fields.py`: Menambahkan kolom `happiness` (0–100) dan `last_fed_at` pada `world_animals`.
    * `services/housing_service.py` & `api/housing_router.py`: Menambahkan `GET /animals`, `POST /animals/{id}/feed`, `GET /housing/status`, validasi kapasitas kandang (`4/6/8/10/12` sesuai level rumah), kunci `SELECT ... FOR UPDATE` pada `World` & `WorldAnimal` (anti-duplikasi klaim & anti-double-spend co-op), akumulasi produksi offline UTC (hingga 3–4× termasuk bonus ternak kenyang & bahagia), upgrade Rumah & Kebun Lv.1–5 memakai `Household Gold`, serta broadcast WebSocket real-time `animals_updated` & `housing_updated`.
    * `services/farm_service.py` & `game_server/ws_router.py`: Menyertakan snapshot `animals` & `housing` pada `world_joined`, serta mendukung ekspansi kebun baris ke-4 (`farm_level >= 2`), percepatan tumbuh (+15% s/d +50%), & bonus hasil panen (+1 s/d +3).
    * `tests/test_housing.py`: Memperluas unit test untuk pakan co-op, akumulasi offline, anti-duplikasi klaim, & batas kapasitas kandang.
  * **Klien Godot (`client/`):**
    * `NetworkManager.gd`, `GameState.gd`, & `ShopModal.gd`: Menambahkan REST & handler WS peternakan/housing, dukungan penuh Mode Online Co-op & Mode Offline (beli/beri makan/klaim/jual ke Kas Rumah/upgrade), serta `Pakan Ternak` di Toko Pak Budi.
    * `BarnModal.gd` & `HousingUpgradeModal.gd`: Modal kompak `480×270` (otomatis menyembunyikan `ActionCombatHUD`) untuk membeli Ayam/Domba/Sapi, memberi makan, memantau kondisi & hitung mundur produksi, tombol **`Klaim Semua`**, serta upgrade Rumah/Kebun & sumbang Kas Rumah cepat.
    * `GreenvaleVillage.gd`, `FarmAnimal.gd`, `FarmPlot.gd`, & `SharedHouse.gd`: Zona `[E] Kelola Kandang` + tombol `Kandang` di bar desa, sinkronisasi sprite ternak hidup + indikator kilau `★` siap panen, pembukaan fisik 6 petak kebun ekspansi di Kebun Lv.2+, perbaikan typo `offline_personal_gold` pada Kotak Surat, serta tombol & meja **Upgrade Rumah & Kebun** plus fasilitas rumah fisik interaktif di `SharedHouse` (**Ranjang Istirahat Lv.2**, **Meja Alkimia Lv.3**, **Perapian Hangat Lv.4**, **Altar Kemakmuran Lv.5**).

---

### 🟢 Prioritas Tambahan — Polish Gameplay Lanjutan

#### `I-006` — Pemilih Item & Makanan Buff di Combat *(Digabung/Dilanjutkan ke `AC-003` Quick-Slot Action Combat)*
* **Status:** `IMPLEMENTED (via AC-003 — Menunggu Tes Lokal)`
* **Prioritas:** `🟢 TAMBAHAN`
* **Temuan Audit:** Sebelumnya merujuk pada sub-menu tombol `Item` di `BattleScene.gd` (*turn-based*). Dengan keputusan beralih ke **Real-Time Action RPG Combat (`v1.5`)**, fungsi penggunaan *Health Potion*, *Turnip Soup* (pulih HP/Stamina + *buff* ATK/DEF), & *Revive Herb* kini sudah aktif langsung melalui **Quick-Slot HUD (`[1]`/`[2]`/`[3]`)** pada tiket **`AC-003`**.

#### `I-007` — Sinkronisasi Tampilan Karakter, Katalog Dinamis Toko/Crafting, & Integration Testing (`I-007A`–`I-007D`)
* **Status:** `IMPLEMENTED (Belum Tes)` *(audit statis, `py_compile`, integritas config, & scan keamanan lolos; menunggu tes lokal `pytest` + Godot 4 + PostgreSQL)*
* **Prioritas:** `🟢 TAMBAHAN` *(Sub-tiket `I-007A` Prioritas 1)*
* **Rincian Sub-Tiket & Implementasi:**
  * **`I-007A` — Character Appearance (`IMPLEMENTED — Belum Tes`):**
    * `client/scripts/systems/CharacterAppearanceHelper.gd`: Utilitas pewarnaan ulang palet piksel presisi pada `player.png` (`288×480`, cache hingga 32 tekstur) untuk menyinkronkan warna rambut (`hair_color`) & pakaian (`tunic_green`/`tunic_blue`/`tunic_red`/`robe_purple`) tanpa merusak warna kulit, mata, outline, sepatu, bayangan, maupun kilau tebasan.
    * `Player.gd`, `RemotePlayer.gd`, `CoopMapSync.gd`, `CharacterStatusModal.gd`, `GameState.gd`, & seluruh 6 peta (`GreenvaleVillage.gd`, `SharedHouse.gd`, `WhisperingForest.gd`, `Silverlake.gd`, `Ironpeak.gd`, `AncientDepthsFloor.gd`): Membaca tampilan karakter langsung dari `GameState`, menghapus override warna hijau statis, dan merender tampilan terbaru rekan secara real-time.
    * `server/app/api/worlds_schemas.py`, `worlds_router.py`, `inventory_router.py`, `room_manager.py`, & `ws_router.py`: Validasi ketat warna hex & daftar outfit resmi, penyimpanan `customization` + `equipped_weapon` di `PlayerSession`, broadcast WS `partner_appearance_updated` real-time ke pemain ke-2 (serta perbaikan bug `get_equipment_map` → `list_equipment` di `ws_router.py`).
  * **`I-007B` — Dynamic Shop Catalog (`IMPLEMENTED — Belum Tes`):**
    * `server/config/items.json`, `economy_service.py`, & `economy_router.py`: Endpoint `GET /api/v1/worlds/{world_id}/shop/catalog` membaca harga otoritatif server secara dinamis (`buy_price > 0`), menolak item non-toko, mengunci baris `World`/`Character` (`SELECT ... FOR UPDATE`), membatasi kuantitas transaksi, serta menyiarkan event WS `economy_updated` untuk saldo Kas Rumah.
    * `ShopModal.gd`, `NetworkManager.gd`, & `GameState.gd`: Memuat daftar barang & harga langsung dari server (dengan fallback `/config/master` dan katalog aman `OFFLINE_FALLBACK_ITEMS` saat offline) dan memperbarui saldo co-op otomatis.
  * **`I-007C` — Dynamic Crafting Catalog (`IMPLEMENTED — Belum Tes`):**
    * `crafting_service.py`, `crafting_router.py`, & `inventory_router.py`: Endpoint `GET /api/v1/worlds/{world_id}/recipes` mengembalikan resep server lengkap dengan stok bahan **Personal + Shared Storage** (`available_personal`, `available_shared`, `available_total`, `can_craft`); `POST /craft` dan `/storage/transfer` memvalidasi bahan secara atomik di server serta menyiarkan event WS `shared_storage_updated` ke rekan co-op.
    * `CraftingModal.gd`, `InventoryModal.gd`, `SharedHouse.gd`, & `GameState.gd`: Menampilkan resep & ketersediaan bahan secara dinamis dari server, auto-refresh saat gudang bersama berubah, serta fallback crafting offline aman dengan bahan awal.
  * **`I-007D` — Integration Testing (`IMPLEMENTED — Belum Tes`):**
    * `server/tests/test_i007_integration.py`: Menambahkan suite pengujian terpadu untuk validasi & broadcast tampilan karakter 2 pemain, katalog toko dinamis & validasi transaksi server, katalog crafting dinamis & konsumsi gabungan Personal + Shared Storage antar 2 pemain, reconnect yang menjaga tampilan terbaru & menutup socket lama (`4009`), serta integritas silang `items.json` ↔ `recipes.json` untuk konsistensi online/offline.

---

## Fase 13 — Peningkatan Grafis & Visual Overhaul (`[v1.4]` — `TODO`, Belum Dikerjakan)

> **Catatan:** Seluruh tiket Fase 13 dicatat sebagai rencana peningkatan grafis jangka menengah dan **sengaja belum dikerjakan** sampai user memberi instruksi / aset visual baru tersedia.

### `G-001` — Upgrade Aset Tileset, Interior Rumah & Prop Lingkungan
* **Status:** `TODO (Belum Dikerjakan)`
* **Fokus:** Mengganti seluruh *placeholder* visual yang tersisa (karpet & furnitur interior `SharedHouse`, dermaga *Silverlake*, urat kristal *Ironpeak*, tangga & tembok/lantai *Ancient Depths*, serta pemanfaatan tebing `cliff_tiles.png` dari `TileSet_V2`) memakai aset pixel-art bergaya seragam dan bebas watermark.
* **Kriteria Selesai:**
  * Tidak ada lagi *placeholder* `ColorRect` untuk objek utama (dermaga, tangga dungeon) maupun aset ber-watermark.
  * Seluruh 6 peta memiliki konsistensi palet warna, tepian kontras, dan proporsi yang menyatu.

### `G-002` — Sprite Unik Monster/Boss (Lt. 1–15) & Animasi Karakter/NPC Lebih Halus
* **Status:** `TODO (Belum Dikerjakan)`
* **Fokus:** Memberikan sprite unik untuk monster & Boss yang saat ini masih berbagi aset (*Crystal Spider*, *Void Stalker*, *Obsidian Knight*, *Abyssal Overlord*, *Wolf/Cave Golem*) serta memperhalus animasi jalan, idle, dan serangan karakter pemain maupun NPC.
* **Kriteria Selesai:**
  * Setiap monster & 3 Boss di `monsters.json` memiliki sprite unik yang langsung dikenali di peta dan `BattleScene`.
  * Animasi pemain & NPC terasa luwes di seluruh arah gerak dan aksi.

### `G-003` — Pencahayaan Atmosfer, Partikel Lingkungan & Efek Visual Combat
* **Status:** `TODO (Belum Dikerjakan)`
* **Fokus:** Menghidupkan suasana dunia dengan cahaya hangat (jendela rumah saat malam, obor/kristal dungeon), partikel alam ringan (kunang-kunang malam di desa, daun gugur/kabut halus di hutan, kilau air), serta efek visual tebasan/sihir di `BattleScene` dengan tetap menjaga performa **60+ FPS**.
* **Kriteria Selesai:**
  * Efek pencahayaan & partikel berjalan mulus di Compatibility Renderer tanpa menurunkan FPS.
  * Serangan, kritikal, heal, dan skill di `BattleScene` memiliki efek visual yang terasa berdampak.

### `G-004` — Redesign Grafis UI/HUD Fantasi & Ikon Item/Equipment
* **Status:** `TODO (Belum Dikerjakan)`
* **Fokus:** Mempercantik seluruh tampilan HUD, modal (`Inventory`, `Shop`, `Crafting`, `Status`, `DialogueBox`), dan menu `BattleScene` dengan bingkai panel pixel-art bergaya JRPG fantasi serta menambahkan ikon visual untuk setiap item, bibit, makanan, senjata, dan armor.
* **Kriteria Selesai:**
  * Seluruh tombol, bar HP/EXP, dan jendela modal tampil rapi dengan gaya RPG fantasi yang tetap tajam di resolusi `480×270`.
  * Daftar item di Tas, Toko, dan Crafting menampilkan ikon sprite masing-masing item.

---

## Fase 14 — Migrasi Real-Time Action RPG Combat (`[v1.5]` — 3 `DONE`, 2 Belum Tes)

> **Keputusan Desain User (2026-12-23):** Pertarungan diubah dari *Turn-Based (`BattleScene`)* ke **Real-Time Action RPG Combat** langsung di peta (*gaya simpel & nyaman di PC + HP: Serang + Knockback + Quick-Slot Potion + Combat Stamina*).

### `AC-001` — Pondasi Aksi Pemain: Serang 4 Arah, Hitbox, Knockback & Stamina Combat *(Dasar — Tahap 1)*
* **Status:** `DONE`
* **Prioritas:** `🔴 TINGGI (Mulai Pertama)`
* **Deskripsi:** Membangun pondasi kontrol & rasa pukul di `Player.gd` + `TouchControls.tscn` + HUD HP & Stamina permanen tanpa perlu masuk `BattleScene`.
* **Implementasi:**
  * `client/project.godot`: Memisahkan `interact` (`E`) dari `attack` (`Space` / `J`) serta menambahkan `quick_slot_1`/`2`/`3` (`1`/`2`/`3`).
  * `client/scripts/entities/Player.gd` & `AudioManager.gd`: Menambahkan serangan pedang 4 arah (`Space`/`J`/Klik Kiri aman lewat `_unhandled_input` + `modal_check`), animasi tebasan `player.png` baris `6/7/8`, efek *slash arc VFX*, `Area2D` `AttackHitbox`, **Combat Stamina** (biaya per ayunan + regenerasi otomatis, Life Sim tetap bebas stamina `4a-A`), *attack cooldown*, *knockback* & *i-frames* 0,8 detik berkedip saat terkena pukul, serta SFX `"slash"` & `"hurt"`.
  * `client/scenes/ui/TouchControls.tscn` & `TouchControls.gd`: Menambahkan tombol **`Serang`** (`AttackButton`) di sebelah `Aksi` untuk layar sentuh HP.
  * `client/scripts/ui/ActionCombatHUD.gd`: HUD kompak `480×270` menampilkan HP Bar adaptif, Stamina Bar, dan badge *buff* masakan terpasang di seluruh 6 peta (`GreenvaleVillage`, `WhisperingForest`, `AncientDepthsFloor`, `Silverlake`, `Ironpeak`, `SharedHouse`).

### `AC-002` — Monster & Boss Real-Time di Peta (`ActionEnemy`: AI Kejar, Serang, Knockback & HP Bar) *(Tahap 2)*
* **Status:** `DONE`
* **Prioritas:** `🔴 TINGGI`
* **Dependensi:** `AC-001`.
* **Deskripsi:** Mengubah monster di *Whispering Forest* dan penjaga/3 Boss di *Ancient Depths* (Lt. 1–15) menjadi musuh hidup yang langsung bisa dipukul di tempat (tidak lagi pindah ke `BattleScene`).
* **Implementasi:**
  * `client/scripts/entities/ActionEnemy.gd`: Katalog lengkap 8 monster & 3 Boss (`forest_slime`, `shadow_wolf`, `cave_golem`, `ancient_guardian`, `crystal_spider`, `obsidian_knight`, `void_stalker`, `abyssal_overlord`) dengan state AI **IDLE/PATROL → CHASE → TELEGRAPH (kedip merah + tanda `!`) → ATTACK → HURT (hit flash + knockback) → DEAD/RESPAWN**, mini HP Bar di atas mob, floating damage + CRIT, dan hadiah EXP/Gold/drop potion.
  * `client/scripts/entities/MonsterSpawn.gd` & `WhisperingForest.gd`: Seluruh titik spawn hutan otomatis berubah menjadi `ActionEnemy` hidup dengan respawn 14 detik.
  * `client/scripts/world/AncientDepthsFloor.gd`: Penjaga tiap lantai (Lt. 1–15) & 3 Boss (Lt. 5, 10, 15) kini bertarung langsung di ruangan dengan **Boss HP Banner** di atas layar; mengalahkan penjaga langsung membuka tangga turun & menyinkronkan `clear_dungeon_floor` saat online.

### `AC-003` — Quick-Slot Potion/Makanan HUD & Sistem Downed / Co-op Revive (`5A`) *(Tahap 3)*
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH`
* **Dependensi:** `AC-001`, `AC-002`.
* **Deskripsi:** Menyediakan pemakaian cepat item penyembuh/makanan *buff* langsung di HUD peta serta mekanik tumbang (*Downed*) & *Revive* rekan secara real-time.
* **Implementasi:**
  * `GameState.gd`, `Player.gd`, & `ActionCombatHUD.gd`: **Quick-Slot HUD** (`[1] Pot`, `[2] Sup`, `[3] Herb`) bisa ditekan lewat angka `1`/`2`/`3` di PC atau langsung diklik/tap di HP untuk memulihkan HP, memulihkan Combat Stamina, dan memberi *buff* temporer `+6 ATK / +4 DEF (25d)`.
  * Saat HP menyentuh `0`, karakter masuk pose **Downed/KO** (baris 9 `player.png`), tidak bisa bergerak/menyerang, dan menampilkan overlay hitung mundur (`5A`: menunggu rekan revive atau bangkit kembali di *Greenvale Village* dengan penalti ringan `-5% Personal Gold`, level/EXP/item/checkpoint aman).

### `AC-004` — Sinkronisasi Server Hybrid Authoritative (`room_manager` & `ws_router`) *(Tahap 4)*
* **Status:** `DONE`
* **Prioritas:** `🟡 MENENGAH`
* **Dependensi:** `AC-002`, `AC-003`.
* **Deskripsi:** Menghubungkan Action Combat ke server FastAPI secara *Hybrid Authoritative* agar 2 pemain bisa mengeroyok monster & Boss bareng tanpa cheat/duplikasi.
* **Implementasi:**
  * `server/app/game_server/action_combat_engine.py`, `room_manager.py`, & `ws_router.py`: Membangun `ActionCombatManager` & `WorldMob` per `WorldRoom` dengan spawn deterministik (`wf_slime_1`, `wf_wolf_1`, `wf_slime_2`, `ad_f{1..15}_guard`), auto-respawn hutan 14 detik, validasi cooldown serangan (`0,26d`), Combat Stamina + regen, jarak serang (`<=105px`), perhitungan damage/CRIT otoritatif dari `formulas.json`, **Individual Drop & Full EXP (`3A`)** ke seluruh kontributor, **Boss Cooldown 60 menit (`2A`)**, unlock lantai & checkpoint dungeon otomatis, serta **Downed/Co-op Revive Herb & Soft Death Penalty `-5% Personal Gold` (`5A`)**.
  * Event WebSocket aktif: `world_mobs_sync`, `request_mobs_sync`, `player_attack` → `partner_attacked` / `mob_damaged` / `mob_killed`, `player_damaged` / `player_respawned`, `quick_use_item` → `quick_item_used`, dan `player_revive` → `player_revived`.
  * `client/scripts/autoload/NetworkManager.gd`, `GameState.gd`, `Player.gd`, `RemotePlayer.gd`, `ActionEnemy.gd`, `CoopMapSync.gd`, `MonsterSpawn.gd`, `WhisperingForest.gd`, `AncientDepthsFloor.gd`, & `GreenvaleVillage.gd`: Sinkronisasi penuh tebasan pedang & slash VFX rekan real-time, pose Downed rekan dengan interaksi `[E] Revive Rekan (Herb)` / Quick-Slot `3`, serta rekonsiliasi HP & kematian monster/Boss otoritatif dari server (mode offline tetap berjalan mandiri).

### `AC-005` — Revisi Notifikasi Co-op `1C` ("Teleport Bantu Boss") & Unit Test Action Combat *(Tahap 5)*
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟢 POLISH & VERIFIKASI`
* **Dependensi:** `AC-004`.
* **Deskripsi:** Menyesuaikan `JoinBattleToast` (`1C`) untuk Action Co-op, menjaga `BattleScene` lama sebagai arsip fallback tanpa merusak kompatibilitas, dan menambah tes otomatis server.
* **Implementasi:**
  * `server/app/game_server/ws_router.py` & `room_manager.py`: Saat 1 pemain memasuki lantai Boss (`5/10/15`) atau mulai menyerang Boss di *Ancient Depths*, server mencatat `active_boss_assist` dan mengirim `boss_assist_invite` ke rekan di wilayah/lantai lain; event `boss_assist_teleport` langsung memindahkan rekan ke lantai Boss (`boss_assist_teleported`) lengkap dengan snapshot mob terkini.
  * `client/scripts/ui/JoinBattleToast.gd`: Menampilkan pop-up **"`<Rekan>` melawan `<Boss>` (Lt.`<N>`) — [Teleport Bantu]"** dan langsung berpindah ke `AncientDepthsFloor.tscn` pada lantai Boss saat diklik (sambil tetap mempertahankan dukungan fallback `BattleScene.tscn` legacy).
  * `server/tests/test_action_combat.py`: Menambahkan 7 unit test `pytest` mencakup spawn/mapping Boss Lt.5/10/15, cooldown/stamina/regen/jarak serang, pembagian `3A` 2 kontributor + respawn hutan 14d, deteksi Boss engage, quick-slot allowlist & buff kedaluwarsa, i-frames/Downed/Revive Herb/penalti `5A` `-5% Gold`, serta isolasi `WorldRoom`.

---

## Fase 15 — Action Combat v2: Senjata, Animasi Serangan Musuh, Skill & Magic, & Ekspansi Dungeon (`[v1.6]` — `5/5` Selesai Diimplementasikan, Belum Tes)

> **Permintaan Desain User (2026-12-24):** Meningkatkan rasa tempur Action RPG menjadi jauh lebih hidup — menambahkan **aset & animasi senjata pemain dan musuh**, mengganti serangan tabrak generik musuh dengan **animasi & gaya serangan spesifik** (tabrak kenyal Slime, cakar 3 goresan, tebasan senjata, hantaman AoE, & proyektil), menambahkan **Skill Fisik & Magic Pemain lengkap dengan stat Mana (MP) & syarat minimum `INT >= 10` untuk Magic**, serta memperbanyak variasi monster & **scaling kesulitan progresif** makin dalam di *Ancient Depths*.

### `AC-006` — Aset Sprite Senjata Pixel-Art (Pemain & Musuh) & Animasi Ayunan Senjata Pemain
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🔴 TINGGI (Tahap 1)`
* **Deskripsi:** Membuat paket aset sprite senjata pixel-art 20×20 transparan untuk pemain dan musuh, lalu menampilkan senjata terpasang di tangan `Player` & `RemotePlayer` lengkap dengan animasi ayunan 3 fase (*wind-up → sweep → follow-through*) dan warna jejak tebasan sesuai senjata.
* **Implementasi:**
  * Membuat 10 sprite senjata pixel-art 20×20 di `client/assets/sprites/custom/weapons/` (`wooden_sword.png`, `iron_blade.png`, `forest_staff.png`, `ancient_relic_blade.png`, `goblin_dagger.png`, `goblin_bow.png`, `shaman_staff.png`, `stone_club.png`, `obsidian_greatsword.png`, `abyssal_scythe.png`).
  * `client/scripts/systems/WeaponVisualHelper.gd`: Mengelola cache tekstur senjata, palet warna jejak tebasan per senjata, grip poros tepat di gagang (`offset (6,-5)`, skala `0.72`), posisi tangan karakter akurat (`y ≈ +9` sesuai piksel `player.png`), cermin horizontal simetris penuh (`scale.x = -1`, sudut terbalik) saat hadap/menebas kiri vs kanan, serta pose senjata musuh simetris.
  * `Player.gd`, `RemotePlayer.gd`, `GameState.gd`, `InventoryModal.gd`, `CoopMapSync.gd`, `GreenvaleVillage.gd`, & `ws_router.py`: Memasang `WeaponPivot` + `WeaponSprite` otomatis sesuai equipment aktif (langsung berubah saat `Equip/Unequip`), menyelaraskan tinggi VFX tebasan/skill & bayangan kaki ke tubuh karakter, ikut tersinkron ke rekan via `partner_attacked` (`weapon_code`), sekaligus menerapkan bonus ATK/DEF equipment di `ws_router.py`.

### `AC-007` — Animasi & Gaya Serangan Unik Monster/Boss (Tabrak Slime, Cakar, Tebasan Senjata, Hantaman & Proyektil)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🔴 TINGGI (Tahap 2)`
* **Dependensi:** `AC-006`.
* **Deskripsi:** Mengganti pola serangan lama musuh (*maju → `!` → nabrak*) menjadi 5 gaya serangan spesifik lengkap dengan **zona bahaya tanah (*ground telegraph*)**, animasi senjata terpegang di tangan musuh, efek tebasan/cakar/shockwave/splash, dan proyektil yang bisa dihindari.
* **Implementasi:**
  * `client/scripts/entities/EnemyProjectile.gd`: Proyektil panah (`arrow`) & bola sihir (`magic_orb`) dengan jejak partikel yang dapat dihindari pemain.
  * `client/scripts/entities/ActionEnemy.gd`: Menerapkan 5 `attack_style` unik (`slime_ram` squash-stretch melompat + percikan slime untuk *Forest Slime*; `claw_swipe` pounce + 3 goresan cakar untuk *Shadow Wolf* & *Crystal Spider*; `weapon_slash` ayunan pedang/sabit lebar untuk *Obsidian Knight* & *Abyssal Overlord*; `heavy_smash` hantaman AoE + shockwave untuk *Cave Golem* & *Ancient Guardian*; `ranged_shot` garis bidik + tembakan proyektil untuk *Void Stalker* & *Goblin Archer*), gerakan berjalan miring ritmis, serta memasang overlay senjata terpisah khusus pada Boss bertangan kosong (*Ancient Guardian* & *Abyssal Overlord*) agar tidak menumpuk senjata bawaan sprite mob lain.
  * `client/scripts/autoload/AudioManager.gd`: Menambahkan 4 SFX prosedural baru (`claw`, `slime_bounce`, `heavy_slam`, `magic_cast`).

### `AC-008` — Stat Mana (MP), Syarat Minimum `INT >= 10` untuk Magic, & Sistem Skill/Magic Pemain (`[Q]`, `[R]`, `[F]`)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🔴 TINGGI (Tahap 3)`
* **Dependensi:** `AC-006`, `AC-007`.
* **Deskripsi:** Menambahkan stat **Mana (MP)** + regenerasi MP/detik yang berskala `INT`, aturan **minimum `INT >= 10`** agar karakter bisa memakai sihir (*Magic*), serta 3 aksi Skill & Magic di PC (`[Q]`, `[R]`, `[F]`) dan layar sentuh HP.
* **Implementasi:**
  * **Server (`server/config/formulas.json`, `stats_service.py`, `worlds_schemas.py`):** Menambahkan rumus `max_mp = 30 + (level * 4) + (INT * 8)`, `mp_regen = 4.0 + (INT * 0.45)`, dan `magic_min_int = 10` (`can_use_magic: int_stat >= 10`) pada `compute_derived_stats()` & schema `DerivedStats`.
  * **Client State & Input (`project.godot`, `GameState.gd`, `AudioManager.gd`):** Menambahkan aksi input `skill_1` (`Q`), `skill_2` (`R`), `skill_3` (`F`), 3 SFX prosedural baru (`whirlwind`, `fireball`, `magic_locked`), serta state & regenerasi MP, cooldown skill, dan validasi `MAGIC_MIN_INT = 10` (`can_use_magic()`, `get_action_magic_power()`, sinkron otomatis saat naik level/alokasi stat).
  * **Skill & Magic (`Player.gd`, `PlayerProjectile.gd`):**
    1. **`Whirlwind Slash` (`[Q]`):** Skill fisik berputar 360° area luas + animasi putar senjata & cincin tebasan (28 Stamina, cooldown 4d, tersedia sejak Level 1 tanpa syarat INT).
    2. **`Fireball` (`[R]`):** Meluncurkan bola api `PlayerProjectile.gd` dengan jejak bara & ledakan AoE `34px` + knockback (22 MP, cooldown 2,5d, **wajib `INT >= 10`**).
    3. **`Healing Light` (`[F]`):** Cahaya penyembuh HP + mendorong mundur musuh sekitar (28 MP, cooldown 8d, **wajib `INT >= 10`**). Jika `INT < 10`, muncul peringatan `"Butuh INT >= 10! (INT: X/10)"` + SFX `magic_locked`.
  * **UI Status & HUD (`CharacterStatusModal.gd`, `ActionCombatHUD.gd`):** Panel Status kini menampilkan **`MP` (termasuk pratinjau `+8 MP` per `+1 INT`)**, **`MP/d` regen**, indikator **`Magic: TERKUNCI (Butuh INT minimal 10)` / `AKAN TERBUKA` / `TERBUKA`**, dan label `[Min.10 Magic]` di baris INT. `ActionCombatHUD` menampilkan **Bar MP biru** + **Skill & Magic Bar** (`[Q]Spin`, `[R]Api`/`[R]INT10`, `[F]Heal`/`[F]INT10`) dengan hitung mundur cooldown dan tombol sentuh nyaman untuk PC & HP.

### `AC-009` — Ekspansi Variasi Monster & Scaling Kesulitan Progresif Dungeon (Lantai 1–15, Multi-Mob & Boss Phase 2)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH (Tahap 4)`
* **Dependensi:** `AC-007`.
* **Deskripsi:** Memperkaya ekosistem monster di *Whispering Forest* & *Ancient Depths* (menambahkan *Aqua Slime*, *Goblin Archer*, *Ember Slime*, *Goblin Shaman*, serta varian *Elite* beraura) dan menerapkan **Progressive Depth Scaling**: semakin dalam lantai dungeon, jumlah musuh per ruangan meningkat (`2` → `3` → `4` kombinasi melee + ranged + Elite), HP/ATK/DEF/kecepatan naik progresif per lantai, hadiah EXP/Gold & peluang drop lebih tinggi, serta 3 Boss (Lt. 5, 10, 15) memasuki **Phase 2 Enrage** di bawah 50% HP.
* **Implementasi:**
  * **Katalog Monster (`server/config/monsters.json` & `ActionEnemy.gd`):** Menambahkan 4 monster baru (`blue_slime` Aqua Slime, `goblin_archer` Goblin Archer, `fire_slime` Ember Slime, `goblin_shaman` Goblin Shaman) sehingga total katalog menjadi 12 monster/Boss dengan variasi gaya serangan melee & ranged.
  * **Whispering Forest (`WhisperingForest.gd` & `action_combat_engine.py`):** Menambah 2 titik spawn baru (`wf_blue_slime_1`, `wf_archer_1`) bersanding dengan `wf_slime_1`, `wf_wolf_1`, dan `wf_slime_2` (total 5 mob deterministik di hutan).
  * **Multi-Mob Dungeon Lt. 1–15 & Depth Scaling (`action_combat_engine.py`, `AncientDepthsFloor.gd`, `ActionEnemy.gd`):** Menerapkan blueprint wave deterministik `DUNGEON_FLOOR_WAVES` (Lt. 1–4: 2 mob; Lt. 6–9: 3 mob termasuk *Elite* beraura emas; Lt. 11–14: 3–4 mob kombinasi melee + ranged + *Elite*; Lt. 5/10/15: Boss dengan pengawal di Lt. 10 & Lt. 15), rumus scaling kedalaman progresif + pengali *Elite* (`1,40× HP`, `1,25× ATK`, `1,20× DEF`, `1,50× EXP/Gold`), penghitung sisa musuh real-time di ruangan, serta tangga keluar & unlock lantai berikutnya yang hanya terbuka setelah seluruh wave ruangan dikalahkan (`is_zone_cleared`).
  * **Boss Phase 2 Enrage (`action_combat_engine.py`, `ActionEnemy.gd`, `AncientDepthsFloor.gd`):** Saat HP Boss menyentuh `<= 50%`, server & klien mengaktifkan **Phase 2 Enrage** (`ATK ×1,25`, aura merah berdenyut, peningkatan kecepatan/ritme serang, tembakan proyektil kipas 3 arah pada Boss ranged/hybrid, teks mengambang `"PHASE 2 ENRAGE!"`, serta pembaruan judul Boss HP Banner).

### `AC-010` — Sinkronisasi Server Co-op Combat v2 (Skill/Magic, MP, Multi-Mob Dungeon & Unit Test)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟢 POLISH & VERIFIKASI (Tahap 5)`
* **Dependensi:** `AC-008`, `AC-009`.
* **Deskripsi:** Menghubungkan seluruh mekanik Combat v2 ke server FastAPI *Hybrid Authoritative* (`action_combat_engine.py`, `room_manager.py`, `ws_router.py`) sehingga 2 pemain saling melihat VFX Skill/Magic rekan, `Healing Light` sungguhan menyembuhkan HP rekan di server, validasi MP & cooldown skill aman dari cheat, multi-mob & depth scaling dungeon tersinkron deterministik antar 2 pemain, serta dilengkapi unit test otomatis di `server/tests/test_action_combat_v2.py`.
* **Implementasi:**
  * **Backend Authoritative (`room_manager.py`, `action_combat_engine.py`, `ws_router.py`):** Menambahkan state `current_mp`/`max_mp`/`mp_regen_rate`/`int_stat`/`skill_cooldowns` serta mekanisme 2 fase anti-cheat Fireball (`pending_fireball_until`, `pending_fireball_hits_left`) pada `PlayerSession`; menerapkan `process_player_skill()` dengan allowlist `SKILL_DEFINITIONS` (`whirlwind`, `fireball`, `healing_light`), penolakan pemain Downed (`PLAYER_DOWNED`), gerbang server `INT >= 10` (`MAGIC_INT_REQUIRED`), validasi cooldown & biaya Stamina/MP + regenerasi MP pasif, validasi tembakan Fireball aktif pada tahap ledakan (`NO_ACTIVE_PROJECTILE`), penyembuhan co-op `healing_light` untuk caster + rekan hidup dalam radius `135px` di wilayah/lantai yang sama (tanpa menghidupkan rekan Downed), pemulihan MP saat respawn, serta handler WS `player_skill` yang menyiarkan `player_vitals_synced`, `partner_skill_used`, `player_healed`, `mob_damaged` (dengan status `phase`/`enraged`), dan `mob_killed` (dengan `remaining_mobs`/`zone_cleared`).
  * **Sinkronisasi Klien Co-op (`NetworkManager.gd`, `GameState.gd`, `Player.gd`, `PlayerProjectile.gd`, `RemotePlayer.gd`, `CoopMapSync.gd`):** Menghubungkan `[Q] Whirlwind`, `[R] Fireball` (cast + impact 2 fase), dan `[F] Healing Light` ke `send_player_skill(...)`; menampilkan VFX Skill/Magic rekan real-time di `RemotePlayer.gd` (cincin Whirlwind, proyektil Fireball visual, aura Healing Light), efek pemulihan HP hijau via `player_healed_synced`, serta sinkronisasi status `enraged` Boss.
  * **Unit Test (`server/tests/test_action_combat.py` & `server/tests/test_action_combat_v2.py`):** Memperbarui uji spawn hutan 5 mob dan menambahkan 4 suite pengujian baru untuk wave multi-mob Lt. 1–15, varian *Elite* & depth scaling, Boss Phase 2 Enrage, gerbang unlock lantai multi-mob, validasi server Skill/Magic (`INT >= 10`, cooldown, MP regen, Fireball 2-fase anti-cheat), serta co-op `Healing Light` (total `11/11` pengujian Combat v1 & v2 lulus).

---

## Fase 16 — Greenvale Village Overhaul: Desa Utama Lebih Hidup (`[v1.7]` — `6/6` Selesai Diimplementasikan, Belum Tes)

> **Permintaan Desain User (2026-12-24):** Fokus menghidupkan **Desa Utama (*Greenvale Village*)** secara bertahap dengan referensi desa cozy pixel-art (alun-alun batu ber-air mancur, deretan pondok beragam atap dengan cerobong asap, kebun berpagar rapi + sarang lebah, kandang ternak berpagar + jerami & bak air, tepian sungai kecil + dermaga/perahu, tenda perkemahan, pohon hijau & daun emas, serta kehidupan atmosfer siang-malam & warga desa).

### `V-001` — Paket Aset Pixel-Art Desa Utama (Bangunan, Alun-alun, Dekorasi & Sungai)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🔴 TINGGI (Tahap 1)`
* **Deskripsi:** Membuat paket 24 aset sprite pixel-art transparan baru di `client/assets/sprites/custom/village/` bergaya hangat & tajam sesuai referensi desa user.
* **Implementasi:**
  * **Bangunan & Tenda:** `cottage_blue.png` (64×64), `cottage_straw.png` (64×64), `wooden_shed.png` (56×56), `camp_tent.png` (44×44).
  * **Alun-alun, Pagar & Prop Desa:** `fountain.png` (40×40), `street_lamp.png` (16×36), `wooden_bench.png` (32×18), `signpost.png` (18×24), `picnic_blanket.png` (32×26), `beehive.png` (18×22), `barrel_crate.png` (28×22), `hay_bale.png` (20×16), `water_trough.png` (28×16), `mailbox.png` (14×22), `wooden_dock.png` (28×30), `rowboat.png` (34×20), `cobblestone_tile.png` (32×32 seamless), `fence_h.png` (24×16), `fence_v.png` (10×24), `campfire.png` (20×18).
  * **Alam Tambahan:** `tree_autumn.png` (44×56), `flower_patch.png` (18×14), `red_mushroom.png` (12×12), `cattails.png` (18×24).

### `V-002` — Tata Letak Ulang Peta & Alun-alun Batu Greenvale Village (Zona Rapi + Sungai Desa)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🔴 TINGGI (Tahap 2)`
* **Dependensi:** `V-001`.
* **Deskripsi:** Memperluas & menata ulang `GreenvaleVillage` (`768×512`) agar terasa seperti desa hidup berkarakter seperti referensi dengan alun-alun batu ber-air mancur, distrik pemukiman rapi, kebun berpagar, peternakan berpagar, dan tepian sungai + perkemahan.
* **Implementasi:**
  * `client/scripts/systems/MapVisualHelper.gd`: Menambahkan `build_tilemap_water_mask()` (46-bitmask autotile tepian sungai + shimmer shader 1 draw call).
  * `client/scenes/world/GreenvaleVillage.tscn` & `client/scripts/world/GreenvaleVillage.gd`: Memperluas peta ke `768×512`, menata **Alun-alun Cobblestone Tengah** + Air Mancur Batu + bangku + papan arah + lampu jalan + tikar piknik, **Rumah Bersama** di `(176, 112)` (spawn default `(176, 152)` tetap kompatibel), **Pondok Tetua Sari** (utara), **Pondok Toko Pak Budi** (tengah timur), **Gudang Kayu** (barat), **Kebun Bersama 6×3 (`4b-A`)** berpagar rapi di timur laut + sarang lebah, **Peternakan Berpagar** di barat daya (`house_barn.png`, jerami, bak air, & 6 ekor ternak hidup termasuk ayam jalan-jalan di alun-alun), serta **Sungai Desa Tenggara** + dermaga kayu yang bisa diinjak + perahu + tenda perkemahan & api unggun, dengan seluruh collider solid & 3 portal (Utara→*Ironpeak*, Timur→*Whispering Forest*, Selatan→*Silverlake*) terhubung rapi.

### `V-003` — Atmosfer & Animasi Lingkungan Hidup (Asap Cerobong, Air Mancur, Lebah/Kupu-kupu & Cahaya Malam)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH (Tahap 3)`
* **Dependensi:** `V-002`.
* **Deskripsi:** Menambahkan animasi atmosfer ringan 60+ FPS di Compatibility Renderer yang selaras otomatis dengan siklus siang/malam `DayNightController`.
* **Implementasi:**
  * `client/scripts/world/VillageAmbienceController.gd` *(NEW)* & `GreenvaleVillage.gd`: Menggambar secara *batched `_draw()`* kepulan asap cerobong dari Rumah Bersama & pondok NPC, percikan + riak konsentris air mancur alun-alun, lebah di sekitar sarang/kebun, kupu-kupu di taman bunga, kedipan lidah api + percikan bara api unggun, kilau permukaan sungai, ayunan lembut perahu di dermaga, serta lapisan additive `_VillageWarmGlow` untuk pendar hangat lampu jalan, jendela pondok, api unggun, dan kunang-kunang malam otomatis sesuai `GameState.world_clock["phase"]`.

### `V-004` — Kehidupan Warga & NPC Desa Dinamis (Warga Baru, Patroli Santai & Balon Obrolan)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟡 MENENGAH (Tahap 4)`
* **Dependensi:** `V-002`.
* **Deskripsi:** Menghidupkan interaksi sosial desa dengan 3 warga baru yang berpatroli santai di zona masing-masing serta balon obrolan mini (*ambient speech bubble*) & dialog responsif siang/malam.
* **Implementasi:**
  * Membuat 3 sprite warga pixel-art transparan 20×28 di `client/assets/sprites/custom/npcs/` (`bima_gardener.png`, `rina_rancher.png`, `kakek_darto.png`).
  * `client/scripts/world/VillageNPC.gd` *(NEW)*: Komponen warga hidup dengan patroli santai dalam area aman (`wander_rect`), animasi berjalan/bernapas, bayangan kaki, Y-Sort, menoleh saat diajak bicara `[E]`, serta balon obrolan mini (`_AmbientSpeechBubble`) responsif terhadap fase `morning`/`day`/`evening`/`night`.
  * `GreenvaleVillage.gd`: Memasang **Bima (Penjaga Kebun)** di depan gerbang kebun, **Rina (Perawat Ternak)** di depan kandang ternak, dan **Kakek Darto (Pemancing Sungai)** di tepi sungai/dermaga, sekaligus memasang balon obrolan otomatis pada *Pak Budi* & *Tetua Sari* + dialog responsif sore/malam.

### `V-005` — Interaksi Detail Desa (Air Mancur Pemulih, Bangku/Piknik, Papan Arah & Suasana Audio)
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟢 POLISH (Tahap 5)`
* **Dependensi:** `V-002`, `V-003`.
* **Deskripsi:** Menambahkan interaksi `[E]` detail desa beserta umpan balik visual & audio hangat di mode offline maupun online.
* **Implementasi:**
  * `client/scripts/autoload/AudioManager.gd`: Menambahkan 2 SFX lembut desa (`fountain_splash` & `cozy_rest`).
  * `client/scripts/autoload/GameState.gd`: Menambahkan `restore_full_village_vitals()` & `restore_partial_village_vitals()`.
  * `GreenvaleVillage.gd`: Menambahkan interaksi `[E]` pada **Air Mancur Alun-alun** (*Segarkan Diri* → pulih HP/MP/Stamina penuh + percikan), **2 Bangku Kayu Alun-alun** & **Tikar Piknik** (*Istirahat/Santai* → pulih sebagian HP/MP/Stamina), **Api Unggun Perkemahan** (*Hangatkan Diri*), **2 Papan Penunjuk Arah** (kompas arah wilayah), serta **Kotak Surat Rumah Bersama** (ringkasan langsung nama dunia, kode invite, waktu/cuaca, Personal/Household Gold, kebun siap panen, & status rekan).

### `V-006` — Sinkronisasi Co-op, Spawn Portal & Audit Performa Desa Utama
* **Status:** `IMPLEMENTED (Belum Tes)`
* **Prioritas:** `🟢 POLISH & VERIFIKASI (Tahap 6)`
* **Dependensi:** `V-002`–`V-005`.
* **Deskripsi:** Menyelaraskan seluruh koordinat spawn balik portal & respawn, menjaga sinkronisasi 18 petak kebun `4b-A` & `RemotePlayer`, serta audit statis + tabrakan menyeluruh.
* **Implementasi:**
  * Menyelaraskan koordinat balik ke `GreenvaleVillage` (`768×512`) di seluruh peta terhubung: `SharedHouse.gd` → `(176, 152)`, `Ironpeak.gd` → `(384, 58)`, `WhisperingForest.gd` → `(706, 272)`, `Silverlake.gd` → `(384, 456)`, serta mempertahankan respawn `5A` `(176, 154)` di `ActionCombatHUD.gd` & `ws_router.py`.
  * Menambahkan `_sanitize_village_spawn()` di `GreenvaleVillage.gd` untuk mencegah posisi simpanan lama/server jatuh ke dalam bangunan atau sungai tenggara.
  * **Fix UI Overlap (`ActionCombatHUD.gd`, `GreenvaleVillage.gd`):** Memindahkan lapisan HUD combat & tombol sentuh ke belakang modal/dialog NPC (`move_child(..., 0)`) dan menyembunyikan otomatis panel vitals serta bar `[Q]/[R]/[F]` & `[1]/[2]/[3]` setiap kali Toko, dialog NPC, Tas, Status, atau Crafting terbuka.
  * Audit statis & geometri penuh: `27/27` PNG valid, `202/202` referensi `res://` valid, `0` overlap collision pada semua titik spawn, portal, dermaga, dan area patroli 3 warga terhadap 51 collider desa, serta backend Python `0` error.

---

## Fase 17 — Story & Living World: *Aetheria* (`[v1.8]` — `1/7`: `ST-001` `DONE`)

> **Arah Narasi Disetujui User (2026-12-25):** Premis *"Dunia yang Tidak Mengingat Masa Lalunya"* (*Aetheria* & fenomena *World Echo*), nuansa **Balanced** (hangat & santai di desa + konflik besar di luar desa), kedalaman misteri **Ringan** (cerita sampingan/penemuan bertahap), **Multiple Endings (3 Jalur Utama) + 1 Secret Ending**, **Tanpa Romance** (fokus persahabatan warga Lv. 1–5 & ikatan Co-op 2 pemain), dan **Combat tetap Real-Time Action RPG**.

### `ST-001` — Story Bible Lengkap *Aetheria* & Dokumentasi Narasi (`STORY_BIBLE.md`)
* **Status:** `DONE`
* **Prioritas:** `🔴 TINGGI (Tahap 1)`
* **Deskripsi:** Menyusun dokumen pedoman resmi `STORY_BIBLE.md` untuk developer, penulis dialog, quest designer, dan AI coding agent mencakup pilar narasi, kosmos *Aetheria* & *World Echo* (6 fragmen opsional di 5 wilayah), struktur 6 babak cerita (*Prologue – Arc 5*), profil lengkap 5 warga inti *Greenvale* (*Tetua Sari*, *Pak Budi*, *Bima*, *Rina*, *Kakek Darto*) + 2 tokoh faksi (*Ksatria Alaric* & *Arsiparis Lyra*), matriks relasi NPC, sistem Persahabatan Lv. 1–5, mekanik pilihan Co-op, 3 Ending Utama + 1 Secret Ending, serta pedoman panjang teks ramah `480×270`.
* **Implementasi:** Membuat `/STORY_BIBLE.md` dan menyinkronkannya ke `GDD.md`, `TASKS.md`, `ROADMAP.md`, `HISTORY.md`, dan `CHANGELOG.md`.

### `ST-002` — Backend Progresi Story Arc, Flag Keputusan Co-op, Afinitas NPC & *World Echo*
* **Status:** `TODO`
* **Prioritas:** `🔴 TINGGI (Tahap 2)`
* **Dependensi:** `ST-001`.
* **Deskripsi:** Menambahkan konfigurasi JSON cerita (`story.json`, `npcs.json`, `world_echoes.json`), tabel database + migrasi Alembic (`world_story_progress`, `npc_friendships`, `world_echoes`), layanan otoritatif FastAPI + kunci transaksi `SELECT ... FOR UPDATE`, endpoint REST, snapshot `world_joined`, broadcast WebSocket real-time (`story_updated`, `npc_friendship_updated`), dan unit test `pytest`.
* **Kriteria Selesai:**
  * Progres *Arc*, fragmen *World Echo*, pilihan keputusan Co-op, dan poin persahabatan NPC (Lv. 1–5) tersimpan aman di PostgreSQL tanpa duplikasi.
  * Kedua pemain menerima sinkronisasi real-time saat rekan menemukan *World Echo*, menaikkan progres *Arc*, atau memilih keputusan bersama.

### `ST-003` — Sistem NPC Hidup: Rutinitas Harian, Dialog Kontekstual, Hadiah & Kartu Warga
* **Status:** `TODO`
* **Prioritas:** `🔴 TINGGI (Tahap 3)`
* **Dependensi:** `ST-002`.
* **Deskripsi:** Menghidupkan 5 warga inti *Greenvale* (*Tetua Sari*, *Pak Budi*, *Bima*, *Rina*, *Kakek Darto*) dengan jadwal lokasi/aktivitas Pagi–Siang–Sore–Malam, dialog dinamis sesuai waktu/cuaca/progres *Arc*, aksi **Ngobrol Harian** & **Beri Hadiah** (item favorit +20 poin), serta UI **Kartu Persahabatan Warga** bergaya perkamen (`CozyUiThemeHelper`) di klien Godot (online + fallback offline).
* **Kriteria Selesai:**
  * Pemain dapat melihat level persahabatan (Lv. 1–5), item favorit yang sudah ditemukan, serta rahasia warga yang terbuka di Lv. 5.
  * Warga berpindah/bereaksi sesuai fase siang-malam dan cuaca tanpa terasa kaku.

### `ST-004` — Integrasi Prologue, Arc 1 & Arc 2 (*Greenvale* → *Whispering Forest* → Lt. 5)
* **Status:** `TODO`
* **Prioritas:** `🟡 MENENGAH (Tahap 4)`
* **Dependensi:** `ST-002`, `ST-003`.
* **Deskripsi:** Menyambungkan alur **Prologue (*The Arrival*)**, **Arc 1 (*A New Beginning*)**, dan **Arc 2 (*The Forgotten Forest*)** ke Buku Misi & Cerita (`QuestLogModal` + tab **Babak Cerita**), memperkaya transisi quest `q1`–`q3` dengan reaksi warga, *World Echo* pertama di Air Mancur & Prasasti Hutan, serta penemuan Artefak Kenangan dari *Ancient Guardian* (Lt. 5).
* **Kriteria Selesai:**
  * Progres `arc_0_prologue` → `arc_1_new_beginning` → `arc_2_forgotten_forest` tercatat otomatis dan tampil rapi di Jurnal Cerita.

### `ST-005` — Integrasi Arc 3 & 6 Titik Interaksi *World Echo* Opsional di 5 Wilayah
* **Status:** `TODO`
* **Prioritas:** `🟡 MENENGAH (Tahap 5)`
* **Dependensi:** `ST-004`.
* **Deskripsi:** Menambahkan 6 objek interaktif *World Echo* bercahaya biru-emas lembut di *Greenvale Village*, *Whispering Forest*, *Silverlake*, *Ironpeak*, dan *Ancient Depths* (Lt. 5 & Lt. 10), menambahkan quest `q4_gema_danau_gunung` & `q5_sumpah_lantai_10` (*Obsidian Knight* Lt. 10), serta tab **Arsip Echo** di Buku Misi & Lore.
* **Kriteria Selesai:**
  * Seluruh 6 *World Echo* dapat ditemukan santai (opsional) dengan efek kilau + SFX lembut, tercatat di server, dan terbaca ulang di Arsip Echo.

### `ST-006` — Quest Pribadi & Rahasia 5 Warga *Greenvale* (Persahabatan Lv. 2, 4 & 5)
* **Status:** `TODO`
* **Prioritas:** `🟡 MENENGAH (Tahap 6)`
* **Dependensi:** `ST-003`.
* **Deskripsi:** Mengimplementasikan rangkaian quest persahabatan pribadi Lv. 2 & Lv. 4 untuk *Tetua Sari*, *Pak Budi*, *Bima*, *Rina*, dan *Kakek Darto* beserta pembukaan **Rahasia Pribadi (Lv. 5)** dan manfaat hangat di desa (bonus resep/hadiah/dialog persahabatan).
* **Kriteria Selesai:**
  * Setiap warga memiliki minimal 2 quest pribadi bertingkat + 1 rahasia Lv. 5 yang tersinkron di mode online maupun offline.

### `ST-007` — Arc 4, Arc 5, Tokoh Faksi (*Alaric* & *Lyra*) & Multiple Endings (+ Secret Ending)
* **Status:** `TODO`
* **Prioritas:** `🟢 POLISH & KLIMAKS (Tahap 7)`
* **Dependensi:** `ST-005`, `ST-006`.
* **Deskripsi:** Menghadirkan sprite & dialog **Ksatria Alaric** dan **Arsiparis Lyra** di *Arc 4* (`q6_persimpangan_aetheria`), membangun **Panel Keputusan Bersama Co-op** bergaya perkamen, klimaks *Arc 5* (`q7_gerbang_dunia` + *Abyssal Overlord* Lt. 15), 3 Epilog Utama (`ending_a_dawn`, `ending_b_home`, `ending_c_chronicle`) + **Secret Ending (`ending_s_true_echo`)**, akses *post-game* bebas di Greenvale, serta pengujian integrasi cerita end-to-end.
* **Kriteria Selesai:**
  * Ke-4 jalur ending dapat dipicu sesuai syarat di `STORY_BIBLE.md`, tersimpan di server, dan setelah epilog pemain kembali ke *Greenvale Village* dengan badge ending aktif.

