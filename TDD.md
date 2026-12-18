# Technical Design Document (TDD) — Project Another World

**Status:** Draft v1.0 (Fase 2 — Technical Design)  
**Acuan:** `GDD.md`, `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`  
**Tujuan:** Menjelaskan secara teknis bagaimana setiap komponen di sisi **Godot 4 (Client)** dan **FastAPI (Server)** dirancang dan saling bekerja sama sebelum mulai menulis kode di Fase 3.

---

## 1. Spesifikasi Proyek Godot 4 (Game Client)

### 1.1 Pengaturan Dasar Project (`project.godot`)
* **Engine:** Godot 4.3+ (GDScript).
* **Renderer:** `gl_compatibility` (*Compatibility Renderer*) — paling stabil untuk ekspor Web (HTML5/WebGL2), Android, iOS, dan PC.
* **Resolusi Dasar Pixel Art:** `480 x 270` (rasio 16:9, skala kelipatan bersih ke 960x540, 1440x810, 1920x1080).
* **Stretch Mode:** `viewport` dengan *Aspect* `keep` (atau `expand` untuk layar HP memanjang).
* **Default Texture Filter:** `Nearest` (wajib agar pixel art tajam, tidak buram).

### 1.2 Autoload Singletons (Skrip Global Client)
Agar scene-scene Godot tetap modular dan tidak saling terikat rumit, kita memakai **3 Autoload** saja:

| Autoload | Tanggung Jawab |
| :--- | :--- |
| `GameConfig.gd` | Menyimpan alamat URL server (`API_BASE_URL`, `WS_BASE_URL`) dan *cache* data master dari `GET /config/master`. |
| `GameState.gd` | Menyimpan state lokal hasil kiriman server (`jwt_token`, `account`, `active_world`, `self_character`, `partner_state`, `farm_plots`, `active_battle`). Memancarkan *Signal* saat data berubah agar UI otomatis ter-update. |
| `NetworkManager.gd` | Membungkus `HTTPRequest` (REST API) dan `WebSocketPeer` (Real-Time). Menangani `ping/pong` tiap 15 detik dan *auto-reconnect* jika koneksi terputus. |

### 1.3 Arsitektur Scene Utama (Scene Tree)

```text
Main.tscn (Root Controller — mengatur perpindahan layar)
├── LoginScene.tscn            # Form Register & Login
├── WorldLobbyScene.tscn       # Buat Dunia (Invite Code) / Gabung Dunia / Pilih Dunia
├── CharacterCreateScene.tscn  # Kustomisasi nama, gender, kulit, rambut, pakaian
└── GameRoot.tscn              # Wadah utama saat sudah masuk dunia
    ├── WorldContainer         # Memuat 1 map aktif secara dinamis:
    │   ├── GreenvaleVillage.tscn (TileMapLayer: Ground, Objects, Collision)
    │   ├── SharedHouse.tscn
    │   ├── WhisperingForest.tscn
    │   └── AncientDepthsFloor.tscn
    │       ├── YSortEntities  # Agar urutan depan/belakang karakter rapi
    │       │   ├── Player.tscn         (Karakter lokal)
    │       │   ├── RemotePlayer.tscn   (Karakter rekan via WebSocket)
    │       │   ├── FarmPlot.tscn       (Petak kebun interaktif)
    │       │   └── MonsterSpawn.tscn   (Visual musuh di map)
    ├── BattleScene.tscn       # Tampil saat combat aktif (Turn-Based UI)
    └── UILayer (CanvasLayer)
        ├── TopHUD.tscn        # HP, Level, Jam Dunia, Personal & Household Gold
        ├── TouchControls.tscn # Virtual Joystick & tombol Aksi (tampil di mobile/touch)
        ├── JoinBattleToast.tscn # Pop-up "Rekan sedang bertarung — [Gabung Bantu]" (1C)
        ├── InventoryModal.tscn  # Personal Inventory, Shared Storage & Equipment
        └── ConnectionBanner.tscn # Indikator "Menghubungkan ulang..." saat putus sinyal
```

### 1.4 Mekanik Pergerakan & *Interpolation* 2 Pemain
Agar gerakan rekan terlihat mulus meski jaringan punya jeda (*latency*):
1. **Player Lokal (`Player.gd`):**
   * Membaca input keyboard (`WASD`/Arrow) atau Virtual Joystick.
   * Bergerak memakai `CharacterBody2D.move_and_slide()` dengan tabrakan *TileMap* di klien.
   * Setiap `0.08` detik (~12 Hz) **hanya jika posisi berubah**, mengirim pesan WebSocket `player_move` ke server.
2. **Remote Player (`RemotePlayer.gd`):**
   * Saat menerima `player_moved` dari server, simpan `target_position`.
   * Di `_physics_process(delta)`, pindahkan posisi secara halus menggunakan `position = position.lerp(target_position, min(1.0, delta * 12.0))` dan putar animasi jalan sesuai `facing` & `is_moving`.

---

## 2. Spesifikasi Backend Authoritative (FastAPI — Python)

### 2.1 Library Utama (`server/requirements.txt`)
* `fastapi` + `uvicorn[standard]` — Framework API & WebSocket async yang cepat.
* `sqlalchemy[asyncio]` + `asyncpg` — ORM & driver PostgreSQL asynchronous.
* `alembic` — Migrasi skema database yang rapi dan ter-versi.
* `pydantic` + `pydantic-settings` — Validasi input/output dan konfigurasi `.env`.
* `pwdlib[argon2]` (atau `passlib[bcrypt]`) + `pyjwt` — Hashing password & token JWT.
* `pytest` + `pytest-asyncio` + `httpx` — Pengujian otomatis logika server.

### 2.2 Arsitektur Real-Time Room Manager (`app/game_server/`)
* **`room_manager.py`:** Menyimpan objek `WorldRoom` di memori untuk setiap dunia yang sedang memiliki minimal 1 pemain online.
  * Setiap `WorldRoom` menyimpan koneksi WebSocket aktif (maks. 2 pemain), posisi terakhir di memori, dan referensi `ActiveBattle` (jika ada).
  * Saat 0 pemain online di sebuah dunia, `WorldRoom` otomatis dibersihkan dari memori (hemat RAM 100%).
* **`combat_engine.py`:** Modul Python murni (*pure logic*) untuk menghitung urutan giliran (`AGI`), damage, crit, defend, item (*Heal / Revive Herb*), giliran AI monster, dan hadiah akhir (*Individual Drop*). Karena dipisah dari WebSocket, modul ini sangat mudah dites lewat *unit test*.
* **`world_clock.py`:** Fungsi utilitas murni untuk menghitung hari ke-berapa, menit ke-berapa, fase siang/malam, dan apakah sebuah tanaman/boss sudah melewati `ready_at` / `respawn_at` berdasarkan `datetime.now(timezone.utc)`.

### 2.3 File Konfigurasi Balancing (`server/config/`)
Semua angka penting diletakkan di file JSON terpisah agar mudah diubah tanpa menyentuh kode:

**Contoh `server/config/crops.json`:**
```json
{
  "turnip": {
    "name": "Turnip",
    "seed_item_code": "turnip_seed",
    "harvest_item_code": "turnip_crop",
    "growth_minutes": 15,
    "seed_price": 20,
    "sell_price": 45
  },
  "wheat": {
    "name": "Wheat",
    "seed_item_code": "wheat_seed",
    "harvest_item_code": "wheat_crop",
    "growth_minutes": 30,
    "seed_price": 35,
    "sell_price": 80
  }
}
```

**Contoh `server/config/formulas.json`:**
```json
{
  "max_level": 50,
  "stat_points_per_level": 5,
  "base_hp": 100,
  "hp_per_level": 10,
  "hp_per_vit": 12,
  "atk_per_str": 2.5,
  "matk_per_int": 2.5,
  "def_per_vit": 1.5,
  "base_crit_chance": 0.05,
  "crit_per_luk": 0.005,
  "max_crit_chance": 0.50,
  "crit_multiplier": 1.5,
  "defend_damage_reduction": 0.5,
  "death_personal_gold_loss_rate": 0.05,
  "default_day_length_minutes": 60
}
```

---

## 3. Strategi Pengujian (Testing Strategy)

1. **Unit Tests (`pytest` — wajib untuk logika kritis):**
   * Rumus damage, crit, defend, dan *turn order* berbasis AGI.
   * Alur combat 1C ("Gabung Bantu"), 5A (Revive Herb & penalti 5% Personal Gold), dan 3A (Individual Drop).
   * Simulasi *offline farming* (uji timestamp sebelum & sesudah `ready_at`).
   * Cooldown Boss Dungeon 60 menit (2A).
2. **Concurrency / Anti-Duplication Test:**
   * Menjalankan 2 request async bersamaan (`asyncio.gather`) untuk memanen petak yang sama atau mengambil item terakhir di `shared_storage_items` → memastikan **tepat 1 berhasil dan 1 ditolak**.
3. **Manual Co-op Test (2 Pemain Lokal):**
   * Menjalankan 1 server FastAPI lokal + **2 jendela Godot 4** (menggunakan fitur *Debug → Customize Run Instances → 2 Instances* di Godot 4) untuk menguji jalan bareng, kebun bersama, dan battle berdua secara langsung.

---

## 4. Checklist Lintas Platform (Fase 8)

* **Windows PC:** Ekspor `.exe` standar, pastikan alamat server bisa dikonfigurasi.
* **Web Browser (HTML5):** Gunakan ekspor *single-threaded* + Compatibility Renderer + HTTPS/WSS agar berjalan mulus di Chrome, Firefox, dan Safari.
* **Android:** Aktifkan *Touch Controls* otomatis jika `DisplayServer.is_touchscreen_available()`, tes ukuran tombol sentuh (min. 48dp).
* **iOS:** Membutuhkan macOS + Xcode untuk kompilasi akhir; UI aman dari *notch/safe area* layar HP.

---

*TDD ini menjadi panduan teknis utama kita saat mulai membangun kode di Fase 3 (Prototype).*
