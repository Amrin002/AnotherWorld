# Changelog — Project Another World

Semua perubahan penting pada desain, arsitektur, dan implementasi proyek dicatat di file ini.

---

## [Unreleased]

### Fase 3 — Prototype (Kode Selesai — Menunggu Tes Lokal)
* Melengkapi daftar tiket detail di `TASKS.md` (`T-007` s/d `T-025`, lengkap dari Fase 4 RPG Core hingga Fase 8 Cross-Platform Release dengan penanda `[MVP v0.1]` vs `[v1.0]`) dan menyinkronkan ringkasannya di `HISTORY.md`.
* Menambahkan `HISTORY.md` — ringkasan lengkap riwayat proyek, seluruh keputusan desain/arsitektur terkunci, daftar file, status verifikasi jujur, dan prompt handoff siap pakai untuk melanjutkan pengembangan di Antigravity.
* `T-006`: Menyelesaikan integrasi klien Godot 4 ↔ server FastAPI — menambahkan 3 Autoload (`GameConfig.gd`, `GameState.gd`, `NetworkManager.gd` dengan REST + WebSocket + `ping/pong` + *auto-reconnect*), `LoginScene.tscn`, `WorldLobbyScene.tscn` (Buat/Gabung Dunia via Invite Code), `RemotePlayer.tscn` (*lerp interpolation*), dan menghubungkan `GreenvaleVillage.gd` ke sinkronisasi 2 pemain real-time.
* `T-005`: Membuat proyek klien Godot 4 (`client/project.godot` Compatibility Renderer + viewport pixel-art `480x270`), `PixelArtFactory.gd` (tekstur 16x16 prosedural tanpa aset eksternal rusak), `Player.tscn`/`Player.gd` (gerakan 4 arah, animasi jalan, kamera, sinyal sinkronisasi 12 Hz), peta uji `GreenvaleVillage.tscn` (Rumah Bersama, Kebun 6x3, tabrakan tembok), serta `client/README.md`.
* `T-004`: Menambahkan Real-Time Game Server WebSocket (`/ws/worlds/{world_id}`) — `world_clock.py` (Jam Dunia UTC), `room_manager.py` (`WorldRoom` maks. 2 pemain & auto-cleanup memori), `ws_router.py` (autentikasi pesan pertama `auth`, `ping/pong`, `player_move` → `player_moved`, `change_region`, dan simpan posisi saat disconnect), serta unit test `tests/test_websocket.py`.
* `T-003`: Menambahkan manajemen dunia bersama & karakter dasar — model `World`, `WorldMembership`, `Character`, migrasi Alembic `0002_create_worlds_and_characters`, service `world_service.py` (Invite Code `AW-XXXX` + kunci `FOR UPDATE` maks. 2 pemain), endpoint `/api/v1/worlds` & `/character`, serta unit test `tests/test_worlds.py`.
* `T-002`: Menambahkan sistem autentikasi independen — model `Account`, migrasi Alembic pertama (`0001_create_accounts`), hashing Argon2 + JWT (`security.py`), error handler standar (`core/errors.py`), endpoint `/api/v1/auth/register`, `/login`, `/me`, dan unit test `tests/test_auth.py`.
* `T-001`: Membuat kerangka awal backend FastAPI (`server/app/main.py`, `settings.py`, `session.py`), template `.env.example`, file balancing awal (`formulas.json`, `crops.json`), unit test `tests/test_health.py`, dan panduan setup Windows (`server/README.md`).

### Fase 2 — Technical Design (Selesai)
* Menambahkan `ARCHITECTURE.md` — menetapkan arsitektur 5 lapisan dengan **Unified Authoritative FastAPI Server (REST + WebSocket + PostgreSQL)** tanpa Godot Headless untuk v0.1–v1.0.
* Menambahkan `DATABASE.md` — ERD lengkap, 11 tabel inti PostgreSQL MVP v0.1, serta pola transaksi `SELECT ... FOR UPDATE` anti-duplikasi.
* Menambahkan `API_SPEC.md` — kontrak lengkap REST API (`/api/v1`) dan protokol WebSocket real-time (`/ws/worlds/{world_id}`), termasuk alur "Gabung Bantu" (1C), Co-op Revive (5A), dan *reconnection*.
* Menambahkan `TDD.md` — arsitektur scene Godot 4, Autoload singletons, *interpolation* gerak 2 pemain, konfigurasi JSON balancing, dan strategi testing.
* Menambahkan `ROADMAP.md` & `TASKS.md` — peta pengembangan Fase 1–8 dan daftar tiket detail untuk Fase 3 (Prototype: `T-001` s/d `T-006`).

### Fase 1 — Design (Selesai)
* Menetapkan identitas game, ruang lingkup MVP v0.1, serta keputusan co-op kritis (`1C, 2A, 3A, 4a-A, 4b-A, 5A, 6A, 7A`).
* Menambahkan `GDD.md` — dokumen lengkap Game Design Document mencakup core loop, 5 wilayah, narasi, jam dunia, atribut & rumus combat, dungeon, life simulation, housing, inventori, dan ekonomi hybrid.
