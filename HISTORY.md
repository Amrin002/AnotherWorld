# Project History & Handoff Context — Project Another World

**Terakhir Diperbarui:** 2026-12-18  
**Tujuan File Ini:** Menjadi ringkasan konteks lengkap (*handoff*) agar pengembangan **Project Another World** dapat dilanjutkan secara mulus di **Antigravity** (atau sesi/IDE berikutnya) tanpa kehilangan satu pun keputusan desain, arsitektur, atau progres tiket.

---

## 1. Profil Proyek & Aturan Kerja (Wajib Diikuti AI/Developer Selanjutnya)

* **Nama Game:** Project Another World — *"A New World, A New Life, An Unknown Destiny."*
* **Genre:** 2D Pixel Art (Top-Down), Cozy Fantasy RPG, Mystery Isekai, Life Simulation, Classic Turn-Based JRPG, **2-Player Cooperative Multiplayer** lintas platform (Windows PC, Web Browser, Android, iOS).
* **Profil User:** Junior developer menggunakan **Windows** *(catatan: pada akhir sesi ini Python & PostgreSQL belum diinstal di komputer user, sehingga kode backend & Godot dibuat bertahap terlebih dahulu)*.
* **Gaya Komunikasi & Kerja:**
  * Wajib berkomunikasi dalam **Bahasa Indonesia** yang ramah pemula.
  * Jelaskan konsep teknis secara singkat sebelum masuk ke implementasi rumit.
  * Kerjakan **1 tiket per langkah** secara bertahap; jangan mengubah mekanik yang sudah disetujui tanpa persetujuan user.
  * Jangan pernah mengklaim fitur sudah dites secara runtime jika hanya diverifikasi sintaksnya.
  * Selalu perbarui `TASKS.md`, `CHANGELOG.md`, dan `HISTORY.md` setelah menyelesaikan tiket.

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
| **Arsitektur Server** | `Arch-A` | **Unified Authoritative FastAPI Server (REST + WebSocket + PostgreSQL)** **tanpa Godot Headless Server** di v0.1–v1.0 (lebih hemat, mudah di-debug, 1 bahasa server Python, dan langsung kompatibel dengan Web/Android/iOS/PC). |

---

## 3. Kronologi Progres & Daftar File yang Sudah Dibuat

### Fase 1 — Design (✅ Selesai)
* `GDD.md` — Game Design Document lengkap (identitas, core loop, 5 wilayah, narasi bertahap, jam dunia UTC, atribut STR/VIT/AGI/INT/LUK + rumus dasar, combat 1C/3A/5A, dungeon 15 lantai + Boss cooldown 2A, farming 4a-A/4b-A, housing, ekonomi hybrid, dan tabel cakupan MVP v0.1 vs v1.0).

### Fase 2 — Technical Design (✅ Selesai)
* `ARCHITECTURE.md` — Arsitektur 5 lapisan terpisah, evaluasi server (FastAPI-only vs Godot Headless), REST vs WebSocket, anti-duplikasi `FOR UPDATE`, *reconnection*, dan struktur folder.
* `DATABASE.md` — ERD lengkap, 11 tabel inti PostgreSQL MVP v0.1, skrip SQL `CREATE TABLE`, contoh transaksi `FOR UPDATE`, serta rencana tabel v1.0.
* `API_SPEC.md` — Kontrak resmi REST API (`/api/v1/...`) & protokol WebSocket (`/ws/worlds/{world_id}` dengan autentikasi pesan pertama `"auth"`).
* `TDD.md` — Spesifikasi proyek Godot 4 (Compatibility Renderer, viewport pixel-art `480x270`), 3 Autoload, Scene Tree, *lerp interpolation*, JSON balancing, dan strategi testing.
* `ROADMAP.md` — Peta pengembangan Fase 1 s/d Fase 8 & 3 Milestone utama.
* `TASKS.md` — Daftar tiket kerja detail (Fase 3 `T-001`..`T-006` + daftar awal Fase 4 `T-007`..`T-010`).
* `CHANGELOG.md` — Catatan perubahan resmi per fase dan per tiket.

### Fase 3 — Prototype (`T-001` s/d `T-006` — ✅ Kode Selesai, Menunggu Tes Lokal di Windows)

#### Sisi Backend Authoritative (`server/`)
* **`T-001` (Kerangka FastAPI + PostgreSQL):**
  * `server/requirements.txt`, `server/.env.example`, `server/pytest.ini`, `server/README.md`
  * `server/config/formulas.json`, `server/config/crops.json`
  * `server/app/config/settings.py`, `server/app/db/session.py`, `server/app/main.py`
  * `server/tests/test_health.py`
* **`T-002` (Autentikasi Independen Argon2 + JWT):**
  * `server/app/core/errors.py` (format error JSON standar)
  * `server/app/models/account.py`, `server/app/models/__init__.py`
  * `server/app/auth/security.py`, `schemas.py`, `dependencies.py`, `router.py`
  * `server/alembic.ini`, `server/alembic/env.py`, `server/alembic/versions/0001_create_accounts.py`
  * `server/tests/test_auth.py`
* **`T-003` (Manajemen Dunia Bersama, Invite Code & Karakter Dasar):**
  * `server/app/models/world.py`, `server/app/models/character.py`
  * `server/alembic/versions/0002_create_worlds_and_characters.py`
  * `server/app/services/world_service.py` (Invite Code `AW-XXXX` + `SELECT ... FOR UPDATE` maks. 2 pemain)
  * `server/app/api/worlds_schemas.py`, `server/app/api/worlds_router.py`
  * `server/tests/test_worlds.py`
* **`T-004` (WebSocket Real-Time World Room & Jam Dunia UTC):**
  * `server/app/game_server/world_clock.py`
  * `server/app/game_server/room_manager.py`
  * `server/app/game_server/ws_router.py` (`WS /ws/worlds/{world_id}`, pesan `auth`, `ping/pong`, `player_move` → `player_moved`, `change_region`, simpan posisi saat disconnect)
  * `server/tests/test_websocket.py`

#### Sisi Game Client (`client/` — Godot 4.3+)
* **`T-005` (Setup Godot 4, Peta Uji & Karakter Lokal):**
  * `client/project.godot` (Compatibility Renderer, pixel-art `480x270`, input `WASD`/Panah/`E`/`Space`, 3 Autoload)
  * `client/scripts/systems/PixelArtFactory.gd` (tekstur 16x16 prosedural tanpa aset eksternal rusak)
  * `client/scenes/entities/Player.tscn`, `client/scripts/entities/Player.gd`
  * `client/scenes/world/GreenvaleVillage.tscn`, `client/scripts/world/GreenvaleVillage.gd`
  * `client/README.md`
* **`T-006` (Integrasi Client ↔ Server 2 Pemain Real-Time):**
  * `client/scripts/autoload/GameConfig.gd`, `GameState.gd`, `NetworkManager.gd`
  * `client/scenes/entities/RemotePlayer.tscn`, `client/scripts/entities/RemotePlayer.gd` (*lerp interpolation*)
  * `client/scenes/main/LoginScene.tscn` & `LoginScene.gd` (ada tombol *"Tes Map Offline"*)
  * `client/scenes/main/WorldLobbyScene.tscn` & `WorldLobbyScene.gd` (Buat/Gabung Dunia via Invite Code)

---

## 4. Status Verifikasi Jujur Saat Handoff

* **Sudah Terverifikasi:**
  * Seluruh file Python di `server/` (`T-001` s/d `T-004`) lolos pengecekan sintaks `python3 -m py_compile`.
  * File JSON konfigurasi (`formulas.json`, `crops.json`) lolos validasi `python3 -m json.tool`.
* **Belum Dites Secara Runtime (Wajib Dites Saat Setup di Windows):**
  * Instalasi library Python (`pip install -r requirements.txt`), migrasi `alembic upgrade head` ke PostgreSQL lokal, `uvicorn app.main:app --reload`, dan `pytest`.
  * Membuka `client/project.godot` di **Godot 4.3+**, menekan `F5`, serta tes co-op memakai **2 Instances** (*Debug → Customize Run Instances → 2*).

---

## 5. Peta Tiket Selanjutnya (`T-007` s/d `T-025` — Detail Lengkap di `TASKS.md`)

Posisi kita saat ini tepat di pintu masuk **Fase 4: RPG Core**. Seluruh tiket hingga rilis lintas platform sudah dirinci di `TASKS.md`:

* **Fase 4 — RPG Core (`[MVP v0.1]`):**
  * `T-007` *(Prioritas Berikutnya)*: Kustomisasi Karakter, EXP Curve, Leveling & Alokasi 5 Atribut (`STR/VIT/AGI/INT/LUK`) + UI Status Karakter.
  * `T-008`: Personal Inventory, Shared Storage (Anti-Duplikasi `FOR UPDATE`) & Equipment (`weapon`/`armor`).
  * `T-009`: Turn-Based Combat Engine di Server (`combat_engine.py` — 4 Aksi, **1C Gabung Bantu**, **3A Individual Drop**, **5A Co-op Revive & Soft Penalty 5%**).
  * `T-010`: `BattleScene.tscn` & Pop-up **"Gabung Bantu" (1C)** di Godot 4.
* **Fase 5 — Life Simulation & Ekonomi Hybrid:**
  * `T-011` `[MVP v0.1]`: Shared Farming Berbasis Timestamp UTC Offline (**4b-A**) & anti-panen ganda.
  * `T-012` `[MVP v0.1]`: Ekonomi Hybrid (`Personal`/`Household Gold`, audit log), `SharedHouse.tscn` & NPC Toko Pertama.
  * `T-013` `[v1.0]`: Woodcutting, Gathering, Fishing (*Silverlake*) & Mining (*Ironpeak*).
  * `T-014` `[v1.0]`: Cooking & Crafting di Rumah Bersama.
  * `T-015` `[v1.0]`: Animal Raising (offline timestamp) & Housing Upgrades / Furnitur.
* **Fase 6 — Adventure & Dungeon:**
  * `T-016` `[MVP v0.1]`: Wilayah *Whispering Forest* & Monster Encounters.
  * `T-017` `[MVP v0.1 — 🎯 Penutup MVP v0.1]`: Dungeon *Ancient Depths* Lantai 1–5 + Boss 1 (Cooldown 60 menit — **2A**).
  * `T-018` `[v1.0]`: Ekspansi Dungeon Lantai 6–15 (Boss 2 & Boss 3).
  * `T-019` `[v1.0]`: Sistem Quest, Dialog NPC & Narasi Misteri Isekai Bertahap.
* **Fase 7 — Persistent World & Polish (`[v1.0]`):**
  * `T-020`: World Clock Penuh (Siang/Malam), Cuaca & Jadwal NPC.
  * `T-021`: Reconnection Penuh (Termasuk Tengah Battle) & Audit Keamanan/Konkurensi.
  * `T-022`: Kontrol Layar Sentuh (Mobile), Audio & Polish UI.
* **Fase 8 — Cross-Platform Release (`[v1.0]`):**
  * `T-023`: Deploy Authoritative Server Produksi (HTTPS + WSS + PostgreSQL).
  * `T-024`: Ekspor & Uji Co-op: Windows PC & Web Browser (HTML5).
  * `T-025`: Ekspor & Uji Co-op: Android & iOS (verifikasi lintas semua 4 platform).

---

## 6. Prompt Siap Pakai untuk Melanjutkan di Antigravity

Salin dan tempel teks di bawah ini saat membuka proyek ini di Antigravity:

```text
Halo! Kita melanjutkan pengembangan Project Another World (game co-op 2 pemain Godot 4 + FastAPI + PostgreSQL).
Tolong baca dulu file `HISTORY.md`, `GDD.md`, `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, dan `TASKS.md` agar seluruh konteks dan keputusan desain (1C, 2A, 3A, 4a-A, 4b-A, 5A, 6A, 7A) tetap konsisten.

Gunakan Bahasa Indonesia yang ramah pemula, jelaskan singkat sebelum ngoding, dan kerjakan 1 tiket per langkah.
Sekarang kita siap masuk Fase 4 (RPG Core) — mari mulai dari Tiket T-007 (Leveling, EXP Curve, Alokasi 5 Atribut, & UI Status Karakter)!
```
