# System Architecture Document — Project Another World

**Status:** Draft v1.0 (Fase 2 — Technical Design)  
**Acuan:** `GDD.md`  
**Tujuan:** Menjelaskan arsitektur sistem, evaluasi pemilihan server, alur komunikasi klien–server, keamanan data, serta struktur folder proyek agar mudah dipahami dan dikelola oleh developer pemula hingga rilis lintas platform.

---

## 1. Gambaran Besar Arsitektur (5 Lapisan Terpisah)

Sesuai prinsip desain sistem yang bersih, **Project Another World** memisahkan tanggung jawab menjadi **5 lapisan logis** agar kode mudah dirawat, diuji, dan dikembangkan:

```text
+-------------------------------------------------------------------+
|  1. GAME CLIENT (Godot 4 - GDScript)                              |
|     Android | iOS | Web Browser | Windows PC                      |
|     - Visual 2D Pixel Art, TileMap, Animasi, Audio, UI            |
|     - Input (Touchscreen & Keyboard/Mouse)                        |
|     - Mengirim permintaan aksi ke server & menampilkan hasil      |
+-------------------------+------------------------+----------------+
                          | HTTPS (REST API)       | WSS (WebSocket)
                          v                        v
+-------------------------------------------------------------------+
|  SERVER BACKEND (FastAPI - Python)                                |
|  +------------------------+  +----------------------------------+ |
|  | 2. AUTHENTICATION      |  | 3. BACKEND REST API              | |
|  | - Register & Login     |  | - Manajemen Dunia & Invite Code  | |
|  | - Password Hash (Argon)|  | - Pembuatan Karakter             | |
|  | - Token JWT            |  | - Data Master & Config Balancing | |
|  +------------------------+  +----------------------------------+ |
|  +--------------------------------------------------------------+ |
|  | 4. REAL-TIME GAME SERVER (Hybrid Authoritative Engine)       | |
|  | - World Room Manager (Maks. 2 Pemain / Dunia)                | |
|  | - Sinkronisasi Posisi, Pergerakan & Animasi Serangan         | |
|  | - Real-Time Action Combat (Validasi Hit, HP Mob, Stamina)    | |
|  | - Shared Farming, Shared Storage, Ekonomi & World Clock      | |
|  +--------------------------------------------------------------+ |
+-----------------------------------+-------------------------------+
                                    | SQL (Async + ACID Transaction)
                                    v
+-------------------------------------------------------------------+
|  5. PERSISTENT DATABASE (PostgreSQL)                              |
|  - Akun, Karakter, Dunia, Anggota Dunia, Inventory, Equipment     |
|  - Personal & Household Gold, Petak Kebun, Progres Dungeon        |
+-------------------------------------------------------------------+
```

### Mengapa Klien & Server Dipisah Tegas?
* **Game Client (Godot 4)** hanya bertugas menampilkan gambar, animasi, suara, dan mengirim *niat pemain* (contoh: *"Saya ingin memanen petak kebun (2,3)"* atau *"Saya memilih Attack ke Slime A"*).
* **Server (FastAPI)** bersifat **Authoritative** (pemegang kebenaran mutlak): server yang memeriksa apakah aksi itu sah, menghitung damage/loot/harga, menyimpannya ke PostgreSQL, lalu memberi tahu kedua pemain hasilnya.

---

## 2. Evaluasi Server: Perlukah Godot Headless Server?

Sebelum mengunci arsitektur server, kita mengevaluasi dua pendekatan untuk lapisan **Real-Time Game Server**:

| Aspek Penilaian | Opsi A: FastAPI + WebSocket (Satu Server Otoritatif) | Opsi B: FastAPI + Godot Headless Server Terpisah |
| :--- | :--- | :--- |
| **Kesesuaian Gameplay** | Sangat cocok: maks. 2 pemain, combat *turn-based*, interaksi berbasis aksi/grid. | Lebih cocok untuk *real-time action* cepat dengan *hitbox/physics* berat. |
| **Kompatibilitas Web (HTML5)** | **100% langsung jalan** di Browser, Android, iOS, dan PC lewat WebSocket (`wss://`). | Web Browser tidak bisa memakai ENet/UDP standar Godot (tetap harus pakai WebSocket). |
| **Kompleksitas Pengembangan** | **Rendah–Sedang:** 1 bahasa server (Python), akses langsung ke PostgreSQL. | **Tinggi:** 2 bahasa & 2 server berbeda harus saling sinkron (rawan bug & *race condition*). |
| **Biaya Hosting & RAM** | **Hemat:** 1 layanan Python ringan + 1 PostgreSQL. | **Lebih mahal:** butuh menjalankan instance engine Godot terus-menerus di server. |
| **Pengujian Otomatis (Testing)** | Sangat mudah menulis *unit test* combat, ekonomi, dan anti-duplikasi (`pytest`). | Lebih sulit mengetes logika transaksi database dari dalam Godot Headless. |

### Keputusan Arsitektur (Usulan untuk Disetujui)
Kita memilih **Opsi A: Unified Authoritative FastAPI Server (REST + WebSocket + PostgreSQL)** dengan pemisahan modul internal yang ketat (`auth/`, `api/`, `game_server/`).

> **Alasan Utama & Pola Hybrid Authoritative (`v1.5` Action Combat):** Karena game ini dirancang untuk **maks. 2 pemain per dunia**, satu server FastAPI modular tetap paling ringan, hemat RAM, dan **100% kompatibel dengan Web Browser, Android, iOS, serta Windows PC**. Untuk mendukung **Real-Time Action RPG Combat** secara mulus tanpa server fisika 60Hz, kita menerapkan pola **Hybrid Authoritative**: respons tebasan, *knockback*, dan gerakan monster tampil instan di klien Godot, sementara **server FastAPI memvalidasi jarak, cooldown/stamina serangan, perhitungan damage/CRIT, HP resmi monster & Boss, EXP/loot (`3A`), serta Boss Cooldown (`2A`)**.

---

## 3. Protokol Komunikasi: Kapan Pakai REST API vs WebSocket?

Agar mudah dibayangkan:
* **REST API (`HTTPS`)** seperti **mengirim surat lalu menerima balasan**. Dipakai untuk aksi yang tidak perlu sambungan terus-menerus:
  * Daftar akun & Login (mendapat token **JWT**).
  * Membuat Dunia baru (mendapat **Invite Code**, misal `AW-7392`).
  * Bergabung ke Dunia dengan Invite Code.
  * Membuat karakter & mengambil daftar item/tanaman statis (*game config*).
* **WebSocket (`WSS`)** seperti **panggilan telepon yang terus tersambung**. Dipakai begitu pemain masuk ke dalam dunia:
  * Mengirim posisi berjalan (contoh: 10–15 kali per detik saat bergerak, dengan *interpolation* halus di klien Godot).
  * Melihat teman berjalan, menanam, atau masuk rumah secara langsung.
  * Mengirim dan menerima aksi **Real-Time Action Combat** (`player_attack`, `mob_damaged`, `mob_killed`, `player_damaged`, `quick_use_item`) serta notifikasi **"Teleport Bantu Boss" (`1C`)**.
  * Menerima pembaruan instan saat *Shared Storage*, *Household Gold*, atau *World Clock* berubah.

### Mengapa WebSocket Wajib untuk Cross-Platform?
Browser web (Chrome, Safari, Firefox) **tidak mengizinkan** protokol jaringan UDP/ENet mentah demi keamanan browser. Dengan memakai **HTTPS + WebSocket**, satu kode jaringan yang sama di Godot 4 (`HTTPRequest` + `WebSocketPeer`) dapat berjalan seragam di **Web Browser, Android, iOS, dan Windows PC**.

---

## 4. Keamanan, Anti-Duplikasi & Jam Dunia

### 4.1 Mencegah Item Duplication & Panen Ganda (*Concurrency Control*)
Bayangkan Pemain A dan Pemain B menekan tombol **"Ambil Potion dari Shared Storage"** atau **"Panen Turnip"** di milidetik yang sama persis.

Solusinya di PostgreSQL adalah **Database Transaction + Row-Level Locking (`SELECT ... FOR UPDATE`)**:
1. Permintaan Pemain A masuk duluan → database "mengunci" baris item/petak kebun tersebut selama beberapa milidetik.
2. Permintaan Pemain B menunggu sejenak hingga transaksi Pemain A selesai.
3. Transaksi A selesai (stok berkurang / tanaman jadi kosong) → kunci dibuka.
4. Transaksi B dicek ulang → karena stok sudah 0 / petak sudah kosong, server menolak dengan aman (*"Item sudah diambil rekan"*), sehingga **tidak mungkin terjadi duplikasi**.

### 4.2 World Clock & Simulasi Offline Berbasis Timestamp
* Server hanya menyimpan waktu referensi dalam **UTC** (`world_created_at`, `watered_at`, `boss_last_defeated_at`).
* Saat kedua pemain offline, **tidak ada loop simulasi yang berjalan** di server (hemat CPU 100%).
* Saat pemain login atau memeriksa kebun/dungeon, server menghitung secara langsung:
  * `waktu_tumbuh_terlewati = waktu_server_sekarang - watered_at`
  * Jika `waktu_tumbuh_terlewati >= durasi_tumbuh_tanaman`, status tanaman otomatis **Siap Panen**.
  * Jika `waktu_server_sekarang - boss_last_defeated_at >= 60 menit`, Boss Dungeon kembali tersedia (*Opsi 2A*).

### 4.3 Mekanisme Reconnection (Pemulihan Koneksi)
1. Jika koneksi WebSocket terputus (sinyal HP hilang atau browser refresh), karakter di server ditandai `disconnected` (tidak langsung kalah/hilang).
2. Jika sedang di tengah pertarungan:
   * Pertarungan tetap tersimpan di memori/database server selama masa tunggu (*grace period*, misal 2 menit).
3. Saat pemain login ulang dengan token JWT yang sama, server mengirim **State Snapshot** lengkap:
   * Lokasi/map terakhir, kondisi kebun terbaru, isi inventory, serta layar battle aktif jika pertarungan masih berlangsung.

---

## 5. Arsitektur Klien Godot 4 & Lintas Platform

Untuk memastikan game lancar di Android, iOS, Web, dan Windows PC:
* **Renderer:** Gunakan **Compatibility Renderer** di Godot 4 (ringan untuk pixel art 2D dan paling stabil di WebGL2/HTML5 serta HP spesifikasi menengah).
* **Resolusi Pixel Art:** Gunakan resolusi dasar tetap (usulan: `480x270` atau `640x360` dengan *stretch mode* `canvas_items` / `viewport` dan filter tekstur `Nearest`) agar pixel tetap tajam di semua ukuran layar.
* **Kontrol Adaptif:**
  * **PC / Web Desktop:** Keyboard (`WASD` / Arrow + `Space`/`E`) & Mouse.
  * **Android / iOS / Web Mobile:** Virtual Joystick + tombol aksi sentuh (otomatis tampil pada perangkat layar sentuh).
* **Pemisahan Logika & UI (Modular Scenes):**
  * `NetworkManager` (Autoload/Singleton) menangani REST & WebSocket.
  * `GameState` (Autoload) menyimpan *cache* state dari server.
  * Scene gameplay (`Village`, `Forest`, `Dungeon`, `BattleScene`) hanya membaca state dan mengirim sinyal/event ke `NetworkManager`.

---

## 6. Rencana Struktur Folder Proyek

Proyek disusun rapi dalam satu repositori terstruktur agar dokumentasi, klien, dan server mudah dinavigasi:

```text
project-another-world/
├── GDD.md                    # Game Design Document (Fase 1)
├── ARCHITECTURE.md           # Arsitektur Sistem (Dokumen ini)
├── DATABASE.md               # ERD & Skema PostgreSQL (Berikutnya)
├── API_SPEC.md               # Kontrak REST API & Event WebSocket
├── TDD.md                    # Technical Design & Scene Detail
├── ROADMAP.md                # Tahapan Milestone MVP -> v1.0
├── TASKS.md                  # Daftar Tiket Pekerjaan
├── CHANGELOG.md              # Catatan Perubahan Versi
│
├── client/                   # Proyek Godot 4 (GDScript)
│   ├── project.godot
│   ├── assets/               # Sprites pixel art, tilesets, audio, font
│   ├── scenes/
│   │   ├── main/             # Login, Lobby/Invite Code, Character Creation
│   │   ├── world/            # GreenvaleVillage, WhisperingForest, House, Dungeon
│   │   ├── entities/         # Player, RemotePlayer, Monster, NPC, CropTile
│   │   ├── combat/           # BattleScene (Turn-Based UI & Animation)
│   │   └── ui/               # HUD, Inventory, SharedStorage, JoinBattlePrompt
│   └── scripts/
│       ├── autoload/         # NetworkManager.gd, GameState.gd, Config.gd
│       ├── network/          # RestClient.gd, WsClient.gd
│       └── systems/          # Interpolation, InputAdapter (Touch/Keyboard)
│
└── server/                   # Proyek Backend Authoritative (FastAPI - Python)
    ├── requirements.txt
    ├── .env.example
    ├── config/               # File JSON/YAML balancing (items, crops, monsters, formulas)
    ├── app/
    │   ├── main.py           # Entry point FastAPI
    │   ├── auth/             # Register, Login, JWT, Security
    │   ├── api/              # Endpoint REST (worlds, characters, inventory, farm)
    │   ├── game_server/      # WebSocket manager, RoomState, CombatEngine, WorldClock
    │   ├── models/           # Model tabel PostgreSQL (SQLAlchemy / SQLModel)
    │   ├── schemas/          # Validasi input/output (Pydantic)
    │   └── services/         # Logika bisnis + transaksi database (anti-duplikasi)
    └── tests/                # Pengujian otomatis (combat, transaksi, farming offline)
```

---

## 7. Ringkasan Pemilihan Teknologi

| Komponen | Teknologi | Alasan Singkat untuk Pemula |
| :--- | :--- | :--- |
| **Game Client** | Godot 4 (GDScript) | Ringan, gratis/open-source, sangat kuat untuk 2D pixel art & ekspor multi-platform. |
| **Backend & Game Server** | Python + FastAPI | Sintaks Python mudah dibaca, dokumentasi API otomatis (`/docs`), dukungan WebSocket bawaan. |
| **Database** | PostgreSQL | Sangat handal untuk data relasional (inventory, transaksi gold) dan mendukung *row locking* anti-duplikasi. |
| **Autentikasi** | JWT + Argon2/Bcrypt | Standar industri, aman untuk menyimpan password dan menjaga sesi lintas perangkat. |
| **Konfigurasi Balancing** | File JSON di `server/config/` | Mengubah harga tanaman, HP monster, atau rasio waktu cukup edit JSON tanpa ubah kode. |

---

*Dokumen ini menunggu persetujuan sebelum kita lanjut ke perancangan database (`DATABASE.md`) dan kontrak komunikasi (`API_SPEC.md`).*
