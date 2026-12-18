# Task Tracker & Tickets — Project Another World

**Workflow Resmi:** `DISCUSS` → `SPECIFY` → `DOCUMENT` → `CREATE TICKETS` → `IMPLEMENT` → `TEST` → `REVIEW` → `UPDATE DOCUMENTATION`  
**Tahap Aktif Saat Ini:** **Fase 3: Prototype** (`T-001` s/d `T-005` selesai; tinggal `T-006` untuk integrasi 2 pemain!)

---

## Fase 3 — Prototype Tickets (Fokus Saat Ini)

Kita mengerjakan tiket **satu per satu secara berurutan** agar mudah dipahami dan diuji.

### `T-001` — Inisialisasi Kerangka Backend FastAPI & Koneksi PostgreSQL
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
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
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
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
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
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
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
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
* **Status:** `IMPLEMENTED (Menunggu Tes Lokal)`
* **Deskripsi:** Membuat proyek Godot 4 (`client/`) dengan Compatibility Renderer, resolusi pixel art `480x270`, peta uji *Greenvale Village* sederhana, dan `Player.tscn` yang bisa berjalan 4 arah + kamera mengikuti pemain.
* **Tujuan:** Memastikan fondasi visual 2D pixel art, collision, dan kontrol dasar (Keyboard + siap Touch) bekerja mulus sebelum disambungkan ke jaringan.
* **Kriteria Selesai (Acceptance Criteria):**
  * Karakter bisa digerakkan 4 arah (`WASD`/Arrow) dengan animasi idle & walk sederhana.
  * Karakter tidak bisa menembus tembok/batas `TileMapLayer`.
  * `Camera2D` mengikuti karakter dengan mulus.
* **Dependensi:** `TDD.md`.
* **Langkah Implementasi:**
  1. Buat `client/project.godot` dan struktur folder `scenes/` & `scripts/`.
  2. Buat `GreenvaleVillage.tscn` dengan placeholder tileset 16x16.
  3. Buat `Player.tscn` (`CharacterBody2D`, `Camera2D`, `CollisionShape2D`).
* **Kebutuhan Testing:** Jalankan scene di Godot 4, verifikasi gerak, animasi, dan tabrakan tembok.

---

### `T-006` — Integrasi Klien Godot 4 ↔ Server FastAPI (Uji Coba 2 Pemain!)
* **Status:** `TODO`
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

## Backlog Ringkas (Fase 4 — RPG Core, Setelah Fase 3 Selesai)
* `T-007`: Kustomisasi Karakter + Leveling + Alokasi 5 Atribut (Server & Client).
* `T-008`: Personal Inventory, Shared Storage (Anti-Duplikasi) & Equipment (Weapon/Armor).
* `T-009`: Turn-Based Combat Engine di Server + Unit Tests (4 Aksi, 1C Gabung Bantu, 3A Individual Drop, 5A Co-op Revive).
* `T-010`: `BattleScene.tscn` & Pop-up "Gabung Bantu" di Godot 4.
