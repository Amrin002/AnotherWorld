# API & WebSocket Protocol Specification — Project Another World

**Status:** Draft v1.0 (Fase 2 — Technical Design)  
**Acuan:** `GDD.md`, `ARCHITECTURE.md`, `DATABASE.md`  
**Tujuan:** Menjadi "kontrak bahasa" resmi antara Game Client (Godot 4) dan Authoritative Server (FastAPI) agar keduanya selalu mengirim dan menerima format data yang sama.

---

## 1. Konvensi Umum

### 1.1 Base URL
* **REST API (HTTP/HTTPS):** `https://<host>/api/v1` *(lokal: `http://localhost:8000/api/v1`)*
* **WebSocket (WS/WSS):** `wss://<host>/ws/worlds/{world_id}` *(lokal: `ws://localhost:8000/ws/worlds/{world_id}`)*

### 1.2 Autentikasi (JWT Bearer Token)
* Untuk **REST API**, semua endpoint (kecuali `register` dan `login`) wajib menyertakan header:
  ```http
  Authorization: Bearer <access_token>
  ```
* Untuk **WebSocket**, token **tidak dikirim lewat URL query** (supaya tidak bocor di log server), melainkan dikirim melalui pesan pertama bertipe `"auth"` segera setelah koneksi terbuka.

### 1.3 Format Error Standar (REST API)
Semua error mengembalikan struktur JSON yang seragam agar mudah ditampilkan di UI Godot:
```json
{
  "error": {
    "code": "WORLD_FULL",
    "message": "Dunia ini sudah terisi 2 pemain."
  }
}
```
Kode HTTP yang dipakai: `200 OK`, `201 Created`, `400 Bad Request` (aturan game tidak terpenuhi), `401 Unauthorized` (belum login/token kadaluarsa), `403 Forbidden` (bukan anggota dunia), `404 Not Found`, `409 Conflict` (data duplikat / sedang dikunci transaksi).

---

## 2. REST API Endpoints (Aksi Non-Real-Time)

### 2.1 Autentikasi (`/api/v1/auth`)

| Method | Endpoint | Fungsi |
| :--- | :--- | :--- |
| `POST` | `/auth/register` | Mendaftarkan akun pemain baru. |
| `POST` | `/auth/login` | Login dan mendapatkan `access_token` (JWT). |
| `GET` | `/auth/me` | Mengambil info akun dari token aktif. |

**Contoh `POST /auth/login`:**
```json
// Request
{
  "email": "player1@example.com",
  "password": "password_rahasia_123"
}

// Response (200 OK)
{
  "access_token": "eyJhbGciOiJIUzI1NiIs...",
  "token_type": "bearer",
  "account": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "username": "Aoi"
  }
}
```

---

### 2.2 Manajemen Dunia & Invite Code (`/api/v1/worlds`)

| Method | Endpoint | Fungsi |
| :--- | :--- | :--- |
| `POST` | `/worlds` | Membuat dunia baru (menghasilkan `invite_code`, kebun awal, & dungeon lantai 1). |
| `POST` | `/worlds/join` | Bergabung ke dunia memakai `invite_code` *(Opsi 6A, maks. 2 pemain)*. |
| `GET` | `/worlds` | Melihat daftar dunia yang diikuti akun saat ini. |
| `GET` | `/worlds/{world_id}/state` | Mengambil *snapshot* lengkap dunia (jam UTC, kebun terbaru, dungeon, gold bersama). |

**Contoh `POST /worlds/join`:**
```json
// Request
{
  "invite_code": "AW-7392"
}

// Response (200 OK)
{
  "world_id": "9a1b2c3d-...",
  "name": "Greenvale Baru",
  "role": "member",
  "member_count": 2
}
```

---

### 2.3 Karakter, Atribut & Equipment (`/api/v1/worlds/{world_id}/character`)

| Method | Endpoint | Fungsi |
| :--- | :--- | :--- |
| `POST` | `/worlds/{world_id}/character` | Membuat karakter (1 karakter aktif per akun per dunia). |
| `GET` | `/worlds/{world_id}/character` | Mengambil detail karakter, statistik turunan, equipment, dan personal inventory. |
| `POST` | `/worlds/{world_id}/character/allocate-stats` | Mengalokasikan `stat_points` ke `str`, `vit`, `agi`, `int_stat`, `luk`. |
| `POST` | `/worlds/{world_id}/character/equip` | Memasang atau melepas equipment (`weapon`, `armor`). |

**Contoh `POST /worlds/{world_id}/character/allocate-stats`:**
```json
// Request
{
  "str": 2,
  "vit": 2,
  "agi": 1,
  "int_stat": 0,
  "luk": 0
}

// Response (200 OK)
{
  "stat_points_remaining": 0,
  "stats": { "str": 7, "vit": 7, "agi": 6, "int_stat": 5, "luk": 5 },
  "derived": { "max_hp": 194, "physical_atk": 27, "defense": 15, "crit_chance": 0.075 }
}
```

---

### 2.4 Gudang Bersama & Ekonomi Hybrid (`/api/v1/worlds/{world_id}/...`)

> **Penting:** Klien **tidak pernah** mengirim harga item atau jumlah gold akhir. Klien hanya mengirim `item_code` dan `quantity`; server yang menghitung harga dari `server/config/` dan memvalidasi saldo di dalam transaksi database.

| Method | Endpoint | Fungsi |
| :--- | :--- | :--- |
| `POST` | `/worlds/{world_id}/storage/transfer` | Memindahkan item antara `personal` ↔ `shared` (pakai `FOR UPDATE`, anti-duplikasi). |
| `POST` | `/worlds/{world_id}/economy/donate` | Menyumbang `Personal Gold` → `Household Gold` secara sukarela. |
| `POST` | `/worlds/{world_id}/shop/buy` | Membeli bibit/potion/equipment di NPC toko Greenvale Village. |
| `POST` | `/worlds/{world_id}/shop/sell` | Menjual item pribadi (`Personal Gold`) atau hasil panen bersama (`Household Gold`). |
| `GET` | `/config/master` | Mengambil kamus statis item, bibit tanaman, dan tampilan dasar untuk cache klien. |

**Contoh `POST /worlds/{world_id}/storage/transfer`:**
```json
// Request
{
  "direction": "shared_to_personal",
  "item_code": "health_potion_s",
  "quantity": 2
}

// Response (200 OK)
{
  "status": "ok",
  "personal_inventory": [ ... ],
  "shared_storage": [ ... ]
}
```

---

## 3. Protokol WebSocket Real-Time (`/ws/worlds/{world_id}`)

Semua pesan WebSocket menggunakan format **Envelope JSON** yang seragam:
```json
{
  "type": "nama_event",
  "req_id": "opsional-id-unik-dari-klien",
  "payload": { }
}
```
*Catatan: `C -> S` berarti dikirim dari **Client (Godot) ke Server (FastAPI)**; `S -> C` berarti dikirim dari **Server ke Client**.*

---

### 3.1 Koneksi, Autentikasi & Reconnection

1. **`auth` (`C -> S`)** — Pesan wajib pertama dalam 5 detik setelah WebSocket terhubung:
   ```json
   { "type": "auth", "payload": { "token": "eyJhbGciOi..." } }
   ```
2. **`world_joined` (`S -> C`)** — Balasan server berisi kondisi dunia terkini + status *reconnection*:
   ```json
   {
     "type": "world_joined",
     "payload": {
       "server_time_utc": "2026-12-18T16:30:00Z",
       "world_clock": { "day": 3, "minute_of_day": 24, "phase": "day" },
       "self": { "character_id": "...", "region": "greenvale_village", "x": 120, "y": 84, "current_hp": 170 },
       "partner": { "online": true, "character_id": "...", "name": "Ren", "region": "whispering_forest", "x": 310, "y": 200 },
       "farm_plots": [ ... ],
       "active_battle": null
     }
   }
   ```
   > Jika pemain terputus saat di tengah pertarungan lalu login ulang, `active_battle` berisi state battle lengkap agar klien otomatis masuk kembali ke `BattleScene`.
3. **`partner_connected` / `partner_disconnected` (`S -> C`)** — Memberi tahu saat rekan masuk atau keluar.
4. **`ping` (`C -> S`) & `pong` (`S -> C`)** — Dikirim setiap 15 detik untuk menjaga koneksi tetap hidup.

---

### 3.2 Pergerakan & Perpindahan Wilayah

1. **`player_move` (`C -> S`)** — Dikirim maksimal 10–15 kali/detik hanya saat karakter bergerak:
   ```json
   {
     "type": "player_move",
     "payload": { "x": 128.5, "y": 84.0, "facing": "right", "is_moving": true }
   }
   ```
2. **`player_moved` (`S -> C`)** — Diteruskan server ke rekan (klien Godot melakukan *lerp/interpolation* agar gerak rekan terlihat halus):
   ```json
   {
     "type": "player_moved",
     "payload": { "character_id": "...", "region": "greenvale_village", "x": 128.5, "y": 84.0, "facing": "right", "is_moving": true }
   }
   ```
3. **`change_region` (`C -> S`) & `region_changed` (`S -> C`)** — Saat pemain masuk pintu rumah, pindah ke *Whispering Forest*, atau masuk *Ancient Depths* lantai tertentu (server memvalidasi apakah lantai dungeon sudah terbuka).

---

### 3.3 Shared Farming (Real-Time + Broadcast)

1. **`farm_plant` (`C -> S`):** `{ "grid_x": 2, "grid_y": 3, "seed_item_code": "turnip_seed" }`
2. **`farm_water` (`C -> S`):** `{ "grid_x": 2, "grid_y": 3 }` *(server menetapkan `watered_at = NOW()` dan menghitung `ready_at`)*
3. **`farm_harvest` (`C -> S`):** `{ "grid_x": 2, "grid_y": 3 }` *(server memvalidasi `NOW() >= ready_at` dengan kunci transaksi)*
4. **`farm_plot_updated` (`S -> C` — dikirim ke KEDUA pemain):**
   ```json
   {
     "type": "farm_plot_updated",
     "payload": {
       "grid_x": 2,
       "grid_y": 3,
       "crop_code": "turnip",
       "watered_at": "2026-12-18T16:31:00Z",
       "ready_at": "2026-12-18T16:46:00Z",
       "status": "growing"
     }
   }
   ```

---

### 3.4 Turn-Based Combat + "Gabung Bantu" (1C) + Co-op Revive (5A)

Alur pesan pertarungan yang sepenuhnya dihitung di server:

1. **`battle_start` (`C -> S`):** Pemain menyentuh monster atau menantang Boss di dungeon.
   ```json
   { "type": "battle_start", "payload": { "region": "ancient_depths", "floor": 5, "is_boss": true } }
   ```
   *(Jika `is_boss = true`, server mengecek `dungeon_boss_cooldowns` apakah sudah lewat 60 menit — Opsi 2A).*

2. **`battle_started` (`S -> C`):** Dikirim ke peserta battle:
   ```json
   {
     "type": "battle_started",
     "payload": {
       "battle_id": "btl_8821",
       "is_boss": true,
       "party": [
         { "character_id": "c1", "name": "Aoi", "hp": 170, "max_hp": 170, "ko": false }
       ],
       "enemies": [
         { "enemy_id": "e1", "code": "moss_guardian", "name": "Moss Guardian", "hp": 320, "max_hp": 320 }
       ],
       "turn_order": ["c1", "e1"],
       "active_actor_id": "c1"
     }
   }
   ```

3. **`partner_battle_invite` (`S -> C` — Opsi 1C, dikirim ke rekan jika terpisah):**
   ```json
   {
     "type": "partner_battle_invite",
     "payload": {
       "battle_id": "btl_8821",
       "partner_name": "Aoi",
       "region": "ancient_depths",
       "floor": 5,
       "enemy_summary": "Moss Guardian (Boss)"
     }
   }
   ```

4. **`battle_join_assist` (`C -> S` — saat rekan menekan tombol "Gabung Bantu"):**
   ```json
   { "type": "battle_join_assist", "payload": { "battle_id": "btl_8821" } }
   ```
   → Server menyimpan posisi awal rekan, memasukkannya ke daftar `party` dan `turn_order`, lalu mengirim **`battle_partner_joined` (`S -> C`)** ke kedua pemain.

5. **`battle_action` (`C -> S`):** Hanya diterima jika `active_actor_id` sesuai dengan giliran pemain.
   ```json
   // Contoh menyerang
   { "type": "battle_action", "payload": { "battle_id": "btl_8821", "action": "attack", "target_id": "e1" } }

   // Contoh menghidupkan rekan yang KO (Opsi 5A)
   { "type": "battle_action", "payload": { "battle_id": "btl_8821", "action": "item", "item_code": "revive_herb", "target_id": "c1" } }
   ```
   Nilai `action` yang valid: `"attack"`, `"defend"`, `"item"`, `"escape"` *(escape ditolak jika `is_boss = true`)*.

6. **`battle_turn_resolved` (`S -> C`):** Server mengirim hasil giliran (termasuk giliran monster otomatis) untuk dianimasikan di `BattleScene`:
   ```json
   {
     "type": "battle_turn_resolved",
     "payload": {
       "actor_id": "c1",
       "action": "attack",
       "target_id": "e1",
       "damage": 42,
       "is_crit": true,
       "target_hp_after": 278,
       "next_active_actor_id": "e1"
     }
   }
   ```

7. **`battle_ended` (`S -> C`):**
   * **Menang (`outcome: "victory"` — Opsi 3A Individual Drop & Full EXP):**
     ```json
     {
       "type": "battle_ended",
       "payload": {
         "battle_id": "btl_8821",
         "outcome": "victory",
         "your_reward": {
           "exp_gained": 120,
           "leveled_up": true,
           "new_level": 4,
           "personal_gold_gained": 65,
           "items_gained": [{ "item_code": "ancient_core", "quantity": 1 }]
         },
         "dungeon_unlocked_floor": 6,
         "return_to_previous_position": true
       }
     }
     ```
   * **Kalah (`outcome: "defeat"` — Opsi 5A Soft Penalty):**
     ```json
     {
       "type": "battle_ended",
       "payload": {
         "battle_id": "btl_8821",
         "outcome": "defeat",
         "personal_gold_lost": 12,
         "respawn_region": "greenvale_village",
         "respawn_x": 100,
         "respawn_y": 100
       }
     }
     ```

---

### 3.4b Real-Time Action RPG Combat — Hybrid Authoritative (`v1.5`, Fase 14)

Menggantikan alur *turn-based* pada Fase 14 (`AC-001`–`AC-005`) agar pertarungan terjadi langsung di peta (*Whispering Forest* & *Ancient Depths*) untuk maksimal 2 pemain:

1. **`world_mobs_sync` (`S -> C`):** Snapshot awal & pembaruan status monster/Boss aktif di wilayah/lantai saat pemain masuk atau saat HP/posisi monster disinkronkan.
   ```json
   {
     "type": "world_mobs_sync",
     "payload": {
       "region": "whispering_forest",
       "floor": 0,
       "mobs": [
         { "mob_id": "m_1", "code": "forest_slime", "x": 220.0, "y": 140.0, "hp": 70, "max_hp": 70, "alive": true }
       ]
     }
   }
   ```
2. **`player_attack` (`C -> S`):** Dikirim saat pemain menekan serang (`Space` / klik / tombol sentuh). Server memvalidasi *attack cooldown*, *Combat Stamina*, dan jarak jangkauan senjata ke `target_mob_ids`.
   ```json
   {
     "type": "player_attack",
     "payload": {
       "region": "whispering_forest",
       "facing": "right",
       "x": 204.0,
       "y": 140.0,
       "target_mob_ids": ["m_1"]
     }
   }
   ```
3. **`mob_damaged` & `mob_killed` (`S -> C` — broadcast ke kedua pemain):** Server menghitung damage/CRIT & *knockback vector*, lalu saat HP monster mencapai `0` langsung membagikan **Individual Drop & Full EXP (`3A`)** ke semua kontributor, membuka lantai dungeon berikutnya, dan mencatat **Boss Cooldown 60m (`2A`)**.
4. **`player_damaged` (`C -> S` & `S -> C`):** Klien melaporkan kontak serangan monster (divalidasi jarak & *i-frames* di server). Jika HP menjadi `0`, pemain berstatus **`downed`** sehingga rekan bisa mengirim **`player_revive`** dengan *Revive Herb* (`5A`); jika semua tumbang/solo, server menerapkan penalti **5% Personal Gold** dan memulangkan ke *Greenvale Village*.
5. **`quick_use_item` (`C -> S` & `S -> C`):** Memakai item dari *Quick-Slot* HUD (Potion HP, makanan *Cooking* pemulih Stamina & *buff* sementara).
6. **`boss_assist_invite` (`S -> C`) & `boss_assist_teleport` (`C -> S` — Revisi `1C`):** Saat 1 pemain mulai melawan Boss di *Ancient Depths*, rekan di area lain mendapat tombol **"Teleport Bantu"** untuk langsung hadir di ruang Boss.

---

### 3.5 Event Error WebSocket (`action_error`)
Jika permintaan aksi ditolak (misal: bibit tidak cukup, bukan giliran pemain, atau petak sudah dipanen rekan):
```json
{
  "type": "action_error",
  "req_id": "req_123",
  "payload": {
    "code": "ALREADY_HARVESTED",
    "message": "Tanaman di petak ini sudah dipanen oleh rekanmu."
  }
}
```

---

*Dokumen ini melengkapi kontrak komunikasi klien–server. Langkah terakhir Fase 2: menyusun `TDD.md`, `ROADMAP.md`, `TASKS.md`, dan `CHANGELOG.md` agar kita siap masuk ke Fase 3 (Prototype).*
