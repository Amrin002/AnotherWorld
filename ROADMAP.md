# Development Roadmap — Project Another World

**Acuan:** Master Project Prompt (Fase 1–8), `GDD.md`, `ARCHITECTURE.md`, `TASKS.md`  
**Prinsip Kerja:** Bertahap (*incremental*), fokus menyelesaikan **MVP (v0.1)** yang stabil sebelum memperluas konten menuju **v1.0**, **v1.1**, dan **v1.2 (Quality Polish)**.

---

## Ringkasan Tahapan (Fase 1 – Fase 10)

| Fase | Fokus Utama | Status |
| :--- | :--- | :--- |
| **Fase 1: Design** | Konsep inti, aturan co-op (`1C, 2A, 3A, 4a-A, 4b-A, 5A, 6A`), `GDD.md` | ✅ Selesai |
| **Fase 2: Technical Design** | `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, `ROADMAP.md`, `TASKS.md`, `CHANGELOG.md` | ✅ Selesai |
| **Fase 3: Prototype (`T-001`–`T-006`)** | FastAPI + PostgreSQL + Godot 4, Auth/Invite Code, WebSocket gerak 2 pemain | ✅ Selesai |
| **Fase 4: RPG Core (`T-007`–`T-010`)** | Leveling, 5 atribut, Inventory & Shared Storage (`FOR UPDATE`), Equipment, Turn-Based Combat (`1C`, `3A`, `5A`), `BattleScene` | ✅ Selesai |
| **Fase 5: Life Simulation (`T-011`–`T-015`)** | Shared Farming (`4b-A`), Ekonomi Hybrid, Rumah Bersama, Fishing/Mining/Woodcutting, Cooking/Crafting, Animal Raising & Housing | ✅ Selesai |
| **Fase 6: Adventure (`T-016`–`T-019`)** | Whispering Forest, Ancient Depths Lantai 1–15 (3 Boss + Cooldown `2A`), Sistem Quest & Narasi Misteri | ✅ Selesai |
| **Fase 7: Persistent World (`T-020`–`T-022`)** | World Clock siang/malam, Cuaca, Reconnection tengah battle, Audit Keamanan, Touch Controls & AudioManager | ✅ Selesai |
| **Fase 8: Release (`T-023`–`T-025`)** | Dockerfile & Docker Compose produksi, `export_presets.cfg` & `EXPORT_GUIDE.md` (PC, Web, Android, iOS) | ✅ Selesai |
| **Fase 9: Visual Upgrade v1.1 (`T-026`–`T-031`)** | Impor 63 aset sprite (`mystic_woods` + sprite kustom desa, NPC, monster/Boss) di seluruh wilayah | ✅ Selesai |
| **Fase 10: Quality Polish v1.2 (`Q-001`–`Q-010`)** | Collision & Y-Sort, Visual `BattleScene`, Interaksi `[E]`, Portal, TileMap/Idle/Debu, Skala & UI 480p, Feedback Kebun/Pancing/Tambang, Siang-Malam/Hujan, SFX Prosedural, & Sinkronisasi Co-op Seragam | ✅ **10/10 Selesai Diimplementasikan** |
| **Fase 11: Bugfix QA Playtest v1.2.1 (`B-001`–`B-007`)** | `B-002`, `B-003`, `B-006` (`DONE`); `B-005` & `B-007` (EXP/Stat) menunggu tes lokal; `B-001` (interior) & `B-004` (aset rumput/air) mencari aset baru | 🚧 **3 `DONE`, 2 Belum Tes, 2 Mencari Aset** |
| **Fase 12: Integrasi Server ↔ Klien v1.3 (`I-001`–`I-007`)** | Tombol Equip/Sell (`I-001` ✅), snapshot kebun & Dungeon Lt.1–15 (`I-002` ✅), `partner_region_changed` (`I-003` ✅), `QuestLogModal` & Dialog Quest NPC + Lore Co-op (`I-004` ✅), Peternakan Co-op, Offline Progression, & Housing/Farm Upgrades (`I-005` ✅), Quick-Slot item (`I-006` via `AC-003` ✅), Sinkronisasi Tampilan Karakter, Katalog Dinamis Toko/Crafting, & Integration Tests (`I-007A`–`I-007D` ✅) | ✅ **7/7 Selesai Diimplementasikan (Belum Tes)** |
| **Fase 13: Peningkatan Grafis v1.4 (`G-001`–`G-004`)** | Upgrade aset interior/prop/tileset (`G-001`), sprite unik monster/Boss & animasi (`G-002`), pencahayaan & partikel atmosfer 60+ FPS (`G-003`), serta redesign UI JRPG & ikon item (`G-004`) | 🗓️ **0/4 (Direncanakan — Belum Dikerjakan)** |
| **Fase 14: Action RPG Combat v1.5 (`AC-001`–`AC-005`)** | `AC-001`, `AC-002`, `AC-004` (`DONE`); `AC-003` (Quick-Slot & Downed `5A`) & `AC-005` (Boss Teleport `1C`) menunggu tes lokal | 🚧 **3 `DONE`, 2 Belum Tes** |
| **Fase 15: Action Combat v2 (`v1.6` — `AC-006`–`AC-010`)** | 10 aset senjata & animasi senjata pemain (`AC-006` ✅ Belum Tes), 5 gaya serangan unik musuh + ground telegraph + senjata/proyektil musuh (`AC-007` ✅ Belum Tes), stat Mana (MP) + syarat `INT >= 10` & Skill/Magic `[Q]/[R]/[F]` (`AC-008` ✅ Belum Tes), ekspansi monster + multi-mob/depth scaling dungeon Lt. 1–15 + Boss Phase 2 (`AC-009` ✅ Belum Tes), & sinkronisasi server co-op v2 + unit test (`AC-010` ✅ Belum Tes) | ✅ **5/5 Selesai Diimplementasikan (Belum Tes)** |
| **Fase 16: Desa Utama Lebih Hidup (`v1.7` — `V-001`–`V-006`)** | 24 aset pixel-art desa (`V-001`), tata ulang peta `768×512` & alun-alun batu + sungai desa (`V-002`), atmosfer hidup asap/air mancur/lebah/cahaya malam (`V-003`), 3 warga dinamis + balon obrolan (`V-004`), interaksi air mancur/bangku/tikar/papan arah/kotak surat/api unggun + SFX (`V-005`), & sinkronisasi portal balik/co-op + audit (`V-006`) | ✅ **6/6 Selesai Diimplementasikan (Belum Tes)** |
| **Fase 17: Story & Living World *Aetheria* (`v1.8` — `ST-001`–`ST-007`)** | Story Bible lengkap *Aetheria* (`ST-001` ✅ `DONE`), backend progresi Arc/Afinitas/*World Echo* (`ST-002`), NPC hidup & Kartu Persahabatan (`ST-003`), Prologue–Arc 2 (`ST-004`), Arc 3 & 6 *World Echo* (`ST-005`), quest pribadi 5 warga (`ST-006`), serta Arc 4–5, faksi *Alaric*/*Lyra*, & 3 Ending + Secret Ending (`ST-007`) | 🚧 **1/7 (`ST-001` `DONE`)** |

---

## Status Milestone Utama

### Milestone 1 — Playable Multiplayer Prototype *(Akhir Fase 3)* ✅
* 2 akun independen bisa Register/Login, membuat & bergabung ke 1 dunia via **Invite Code**, serta berjalan bersama real-time di *Greenvale Village*.

### Milestone 2 — MVP Playable v0.1 *(Selesai di `T-017`)* ✅
* Seluruh loop inti aktif: Greenvale Village + Shared Farming (offline timestamp) + Rumah Bersama & Shared Storage + Ekonomi Hybrid + Whispering Forest + Ancient Depths Lantai 1–5 (Boss 1 Cooldown 60 menit) + Turn-Based Combat (`1C`, `3A`, `5A`).

### Milestone 3 — Full Feature Release v1.0 & Visual v1.1 *(Selesai di `T-031`)* ✅
* Seluruh 5 wilayah (*Greenvale Village*, *Whispering Forest*, *Silverlake*, *Ironpeak*, *Ancient Depths* Lantai 1–15 + 3 Boss), 8 aktivitas *Life Simulation*, Quest/Dialog, Siang-Malam, Touch Controls, Audio, Docker produksi, Preset Ekspor 4 platform, dan 63 aset sprite pixel art.

### Milestone 4 — Quality & Gameplay Polish v1.2 *(10/10 Tiket — `Q-001` s/d `Q-010`, Menunggu Tes Lokal)* ✅
* Fokus **tanpa menambah fitur baru**, melainkan membuat permainan terasa solid dan nyaman dimainkan:
  * Semua pohon, batu, sumur, kandang, pagar, dan NPC memiliki *collision* solid + *Y-Sort* akurat (`Q-001`) dan skala proporsional terhadap `Player` + UI kompak `480×270` (`Q-006`).
  * `BattleScene` tampil visual ala JRPG dengan sprite, animasi serangan, *floating damage*, dan efek suara prosedural (`Q-002`, `Q-009`).
  * Prompt interaksi `[E]` langsung di peta (`Q-003`), portal perpindahan peta alami (`Q-004`), TileMap + air beranimasi + idle + partikel langkah (`Q-005`), serta umpan balik visual kebun/memancing/menambang (`Q-007`).
  * Atmosfer siang/malam & hujan animasi (`Q-008`), SFX retro prosedural + tombol mute HUD (`Q-009`), serta sinkronisasi `RemotePlayer` + toast **"Gabung Bantu" (`1C`)** seragam di semua 6 peta (`Q-010`).

### Milestone 5 — Stabilitas Playtest & Integrasi Penuh v1.2.1–v1.3 *(Fase 11 `B-001`–`B-006` & Fase 12 `I-001`–`I-007`)* 🔜
* **Fase 11 (`B-001`–`B-006`):** Menutup seluruh temuan QA playtest lokal (aset bebas watermark, `BattleScene` anti-stuck, collision tuntas, dan cooldown anti-spam resource).
* **Fase 12 (`I-001`–`I-007`):** Menyambungkan seluruh kemampuan backend v1.0 yang tersisa ke UI Godot secara terurut berdasarkan prioritas (**🔴 Tinggi:** `I-001`–`I-003`, **🟡 Menengah:** `I-004`–`I-005`, **🟢 Tambahan:** `I-006`–`I-007`).

### Milestone 6 — Peningkatan Grafis & Visual Overhaul v1.4 *(Fase 13 `G-001`–`G-004` — Belum Dikerjakan)* 🗓️
* Meningkatkan kualitas visual secara menyeluruh: prop & interior seragam (`G-001`), sprite unik semua monster/Boss & animasi karakter (`G-002`), pencahayaan/partikel atmosfer ramah performa (`G-003`), serta tema UI JRPG + ikon item (`G-004`).

### Milestone 7 — Real-Time Action RPG Combat v1.5 *(Fase 14 `AC-001`–`AC-005` — 3 `DONE`, 2 Belum Tes)* 🚧
* Fondasi utama (`AC-001`, `AC-002`, `AC-004`) sudah terverifikasi **`DONE`**; `AC-003` (Quick-Slot & Downed `5A`) dan `AC-005` (Teleport Bantu Boss `1C`) siap dites lokal.

### Milestone 8 — Action Combat v2: Senjata, Animasi Musuh, Skill & Magic, & Ekspansi Dungeon v1.6 *(Fase 15 `AC-006`–`AC-010` — `5/5` Selesai Diimplementasikan, Menunggu Tes Lokal)* ✅
* Memperkaya pertarungan real-time secara menyeluruh: aset & animasi senjata pemain (`AC-006` ✅ Belum Tes), 5 gaya serangan unik musuh + ground telegraph + proyektil (`AC-007` ✅ Belum Tes), stat Mana (MP) + syarat minimum `INT >= 10` & Skill/Magic `[Q]/[R]/[F]` (`AC-008` ✅ Belum Tes), ekspansi 12 monster + wave multi-mob/Elite & scaling kesulitan progresif dungeon Lt. 1–15 + Boss Phase 2 Enrage (`AC-009` ✅ Belum Tes), serta sinkronisasi server co-op v2 (`player_skill`, co-op `Healing Light`, validasi anti-cheat) & 11 unit test Combat v1–v2 (`AC-010` ✅ Belum Tes).

### Milestone 9 — Greenvale Village Overhaul: Desa Utama Lebih Hidup v1.7 *(Fase 16 `V-001`–`V-006` — `6/6` Selesai Diimplementasikan, Menunggu Tes Lokal)* ✅
* Merombak total desa utama *Greenvale Village* mengikuti referensi desa cozy pixel-art: 24 aset bangunan/dekorasi/sungai (`V-001`), tata letak `768×512` ber-alun-alun batu & sungai desa (`V-002`), atmosfer hidup siang-malam (`V-003`), 3 warga dinamis + balon obrolan NPC (`V-004`), interaksi air mancur pemulih/bangku/tikar/papan arah/kotak surat/api unggun + SFX (`V-005`), serta sinkronisasi penuh semua portal balik, respawn `5A`, & audit 0 error (`V-006`).

### Milestone 10 — Story Bible & Living World *Aetheria* v1.8 *(Fase 17 `ST-001`–`ST-007` — `1/7`: `ST-001` `DONE`)* 🚧
* Membangun pengalaman cerita JRPG hangat & penuh rasa ingin tahu (*Balanced*, misteri *World Echo* ringan, **Multiple Endings + Secret Ending**, **Tanpa Romance** & fokus persahabatan warga/Co-op, dengan **Real-Time Action RPG Combat** tetap berjalan): diawali penyusunan resmi `STORY_BIBLE.md` (`ST-001` ✅ `DONE`), diikuti backend narasi & afinitas (`ST-002`), NPC hidup (`ST-003`), integrasi 6 babak cerita Prologue–Arc 5 + 6 *World Echo* (`ST-004`–`ST-005`), quest pribadi warga (`ST-006`), dan klimaks faksi + 4 jalur epilog (`ST-007`).
