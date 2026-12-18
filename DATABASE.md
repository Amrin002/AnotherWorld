# Database Design Document (ERD & PostgreSQL Schema) — Project Another World

**Status:** Draft v1.0 (Fase 2 — Technical Design)  
**Database Engine:** PostgreSQL 15+  
**Acuan:** `GDD.md`, `ARCHITECTURE.md`  
**Tujuan:** Menentukan struktur tabel, relasi antar-data (ERD), aturan integritas, dan pola transaksi anti-duplikasi untuk seluruh fitur MVP v0.1 hingga persiapan v1.0.

---

## 1. Prinsip Desain Database (Penjelasan Singkat untuk Pemula)

Sebelum melihat tabel, ada **4 prinsip penting** yang kita gunakan di proyek ini:

1. **Data Dinamis di PostgreSQL, Data Statis di File JSON Config:**
   * *Data Dinamis* (berubah saat pemain bermain): akun, karakter, gold, isi tas, petak kebun, progres dungeon → disimpan di **PostgreSQL**.
   * *Data Statis / Master Data* (aturan game): daftar jenis item, harga bibit, stat monster, rumus damage → disimpan di file JSON (`server/config/*.json`).
   * *Kenapa?* Agar kita bisa mengubah keseimbangan game (*balancing*) dengan mudah tanpa harus mengubah struktur database berulang kali. Di database cukup simpan kode itemnya saja (contoh: `item_code = "turnip_seed"`).
2. **Gunakan `UUID` untuk ID Utama:**
   * ID unik acak (contoh: `550e8400-e29b-41d4-a716-446655440000`) lebih aman dibanding angka berurutan (`1, 2, 3`) karena tidak mudah ditebak oleh pengguna luar.
3. **Semua Waktu Wajib `TIMESTAMPTZ` (UTC):**
   * Semua kolom waktu (`planted_at`, `watered_at`, `ready_at`, `respawn_at`) wajib menyimpan zona waktu UTC server agar perhitungan *offline progression* akurat di semua perangkat.
4. **Anti-Duplikasi dengan Transaksi & Row Locking:**
   * Setiap pemindahan item, panen kebun, atau transaksi gold dijalankan di dalam `BEGIN ... COMMIT` dengan kunci baris (`SELECT ... FOR UPDATE`).

---

## 2. Entity-Relationship Diagram (ERD)

```text
+-------------------+          +------------------------+          +-------------------+
|     accounts      | 1      N |   world_memberships    | N      1 |      worlds       |
+-------------------+----------+------------------------+----------+-------------------+
| PK id (UUID)      |          | PK id (UUID)           |          | PK id (UUID)      |
|    email (UNIQUE) |          | FK world_id            |          |    name           |
|    username (UNIQ)|          | FK account_id          |          |    invite_code(UQ)|
|    password_hash  |          |    role (owner/member) |          |    household_gold |
|    created_at     |          |    joined_at           |          |    house_level    |
+-------------------+          +------------------------+          |    farm_level     |
         | 1                                                       |    day_length_min |
         |                                                         |    created_at     |
         | (1 karakter aktif per akun per dunia)                   +-------------------+
         v N                                                         |  |  |  |
+-------------------+                                                |  |  |  +----------------------+
|    characters     | N ---------------------------------------------+  |  |                         |
+-------------------+                                                   |  |                         |
| PK id (UUID)      |                                                   |  |                         |
| FK world_id       |                                                   |  |                         |
| FK account_id     |                                                   |  |                         |
|    name           |                                                   |  |                         |
|    customization  | (JSONB: gender, skin, hair, outfit)               |  |                         |
|    level, exp     |                                                   |  |                         |
|    stat_points    |                                                   |  |                         |
|    str,vit,agi... |                                                   |  |                         |
|    current_hp     |                                                   |  |                         |
|    personal_gold  |                                                   |  |                         |
|    region, x, y   |                                                   |  |                         |
+-------------------+                                                   |  |                         |
   | 1         | 1                                                      |  |                         |
   |           |                                                        v  |                         v
   |           +-------------------------+                +----------------+--+    +-------------------------+
   v N                                   v N              | shared_storage    |    |       farm_plots        |
+----------------------+   +------------------------+     +-------------------+    +-------------------------+
|   inventory_items    |   |  character_equipment   |     | PK id (UUID)      |    | PK id (UUID)            |
+----------------------+   +------------------------+     | FK world_id       |    | FK world_id             |
| PK id (UUID)         |   | PK id (UUID)           |     |    slot_index     |    |    grid_x, grid_y       |
| FK character_id      |   | FK character_id        |     |    item_code      |    |    crop_code (nullable) |
|    slot_index        |   |    slot_type (weapon..)|     |    quantity       |    |    planted_at           |
|    item_code         |   |    item_code           |     |    updated_at     |    |    watered_at           |
|    quantity          |   |    equipped_at         |     +-------------------+    |    ready_at             |
+----------------------+   +------------------------+                              +-------------------------+
                                                                        |
                                                                        v
                                                          +---------------------------+
                                                          |     dungeon_progress      | (1 per world)
                                                          +---------------------------+
                                                          | PK world_id (FK)          |
                                                          |    highest_floor_unlocked |
                                                          |    highest_checkpoint     |
                                                          +---------------------------+
                                                                        | 1
                                                                        v N
                                                          +---------------------------+
                                                          |  dungeon_boss_cooldowns   |
                                                          +---------------------------+
                                                          | PK id (UUID)              |
                                                          | FK world_id               |
                                                          |    boss_floor (5, 10, 15) |
                                                          |    last_defeated_at       |
                                                          |    respawn_at             |
                                                          +---------------------------+

+-------------------------------------------------------------------------------------+
|                            currency_transactions (Audit Log)                        |
+-------------------------------------------------------------------------------------+
| PK id (UUID) | FK world_id | FK character_id | currency_type (personal/household)   |
| amount_delta | balance_after | reason (loot/shop/harvest/donate/death) | created_at |
+-------------------------------------------------------------------------------------+
```

---

## 3. Penjelasan Detail Setiap Tabel (Cakupan MVP v0.1)

### 3.1 `accounts` (Akun Pemain)
Menyimpan kredensial login independen untuk tiap pemain.
* `id` (`UUID`, PK)
* `email` (`VARCHAR(255)`, UNIQUE, NOT NULL)
* `username` (`VARCHAR(32)`, UNIQUE, NOT NULL)
* `password_hash` (`TEXT`, NOT NULL) — wajib di-hash dengan Argon2/Bcrypt, tidak pernah menyimpan password polos.
* `created_at` (`TIMESTAMPTZ`, DEFAULT NOW())

### 3.2 `worlds` (Dunia Bersama)
Satu baris mewakili satu dunia persisten milik 2 pemain.
* `id` (`UUID`, PK)
* `name` (`VARCHAR(64)`, NOT NULL)
* `invite_code` (`VARCHAR(16)`, UNIQUE, NOT NULL) — contoh: `AW-7392` *(Disetujui: Opsi 6A)*.
* `household_gold` (`INTEGER`, NOT NULL, DEFAULT 0, CHECK `>= 0`)
* `house_level` (`INTEGER`, NOT NULL, DEFAULT 1)
* `farm_level` (`INTEGER`, NOT NULL, DEFAULT 1)
* `day_length_minutes` (`INTEGER`, NOT NULL, DEFAULT 60) — rasio jam dunia configurable (1 hari in-game = 60 menit nyata).
* `created_at` (`TIMESTAMPTZ`, DEFAULT NOW())

### 3.3 `world_memberships` (Keanggotaan Dunia — Maks. 2 Pemain)
Menghubungkan akun dengan dunia bersama.
* `id` (`UUID`, PK)
* `world_id` (`UUID`, FK → `worlds.id`, ON DELETE CASCADE)
* `account_id` (`UUID`, FK → `accounts.id`, ON DELETE CASCADE)
* `role` (`VARCHAR(16)`, NOT NULL) — `'owner'` atau `'member'`
* `joined_at` (`TIMESTAMPTZ`, DEFAULT NOW())
* **Aturan Unik:** `UNIQUE (world_id, account_id)` agar akun yang sama tidak bisa gabung 2 kali.
* **Validasi Server:** Saat Pemain 2 memasukkan `invite_code`, server mengunci baris `worlds` (`FOR UPDATE`), mengecek `COUNT(*) < 2`, baru memasukkan baris baru.

### 3.4 `characters` (Karakter Pemain)
Setiap akun memiliki **1 karakter aktif per dunia**.
* `id` (`UUID`, PK)
* `world_id` (`UUID`, FK → `worlds.id`, ON DELETE CASCADE)
* `account_id` (`UUID`, FK → `accounts.id`, ON DELETE CASCADE)
* `name` (`VARCHAR(32)`, NOT NULL)
* `customization` (`JSONB`, NOT NULL) — contoh: `{"gender": "neutral", "skin": "warm_2", "hair_style": "short_1", "hair_color": "#3b2f2f", "outfit": "tunic_green"}`
* `level` (`INTEGER`, NOT NULL, DEFAULT 1, CHECK `level >= 1 AND level <= 50`)
* `exp` (`INTEGER`, NOT NULL, DEFAULT 0, CHECK `exp >= 0`)
* `stat_points` (`INTEGER`, NOT NULL, DEFAULT 0, CHECK `stat_points >= 0`)
* `str`, `vit`, `agi`, `int_stat`, `luk` (`INTEGER`, NOT NULL, DEFAULT 5)
* `current_hp` (`INTEGER`, NOT NULL, DEFAULT 170)
* `personal_gold` (`INTEGER`, NOT NULL, DEFAULT 100, CHECK `personal_gold >= 0`)
* `current_region` (`VARCHAR(32)`, NOT NULL, DEFAULT `'greenvale_village'`)
* `pos_x`, `pos_y` (`REAL`, NOT NULL, DEFAULT `0.0`)
* `updated_at` (`TIMESTAMPTZ`, DEFAULT NOW())
* **Aturan Unik:** `UNIQUE (world_id, account_id)`.

### 3.5 `inventory_items` & `shared_storage_items`
* **`inventory_items` (Personal Inventory):**
  * `id` (`UUID`, PK), `character_id` (`UUID`, FK), `slot_index` (`INTEGER`), `item_code` (`VARCHAR(64)`), `quantity` (`INTEGER`, CHECK `> 0`)
  * `UNIQUE (character_id, slot_index)`
* **`shared_storage_items` (Gudang Bersama Rumah):**
  * `id` (`UUID`, PK), `world_id` (`UUID`, FK), `slot_index` (`INTEGER`), `item_code` (`VARCHAR(64)`), `quantity` (`INTEGER`, CHECK `> 0`), `updated_at` (`TIMESTAMPTZ`)
  * `UNIQUE (world_id, slot_index)`

### 3.6 `character_equipment` (Perlengkapan Terpasang)
* `id` (`UUID`, PK)
* `character_id` (`UUID`, FK → `characters.id`, ON DELETE CASCADE)
* `slot_type` (`VARCHAR(24)`, NOT NULL) — MVP: `'weapon'`, `'armor'` *(v1.0: `'helmet'`, `'accessory'`, `'tool'`)*.
* `item_code` (`VARCHAR(64)`, NOT NULL)
* `equipped_at` (`TIMESTAMPTZ`, DEFAULT NOW())
* **Aturan Unik:** `UNIQUE (character_id, slot_type)` (1 slot hanya bisa memakai 1 item).

### 3.7 `farm_plots` (Lahan Tani Bersama — Berbasis Timestamp UTC)
Mewakili setiap petak grid di kebun bersama *(Disetujui: Opsi 4b-A)*.
* `id` (`UUID`, PK)
* `world_id` (`UUID`, FK → `worlds.id`, ON DELETE CASCADE)
* `grid_x`, `grid_y` (`INTEGER`, NOT NULL)
* `crop_code` (`VARCHAR(64)`, NULLABLE) — `NULL` berarti petak kosong.
* `planted_by_character_id` (`UUID`, FK → `characters.id`, NULLABLE)
* `planted_at` (`TIMESTAMPTZ`, NULLABLE)
* `watered_at` (`TIMESTAMPTZ`, NULLABLE) — saat disiram 1x, pertumbuhan dimulai.
* `ready_at` (`TIMESTAMPTZ`, NULLABLE) — dihitung server saat disiram: `watered_at + durasi_tumbuh_tanaman`.
* **Aturan Unik:** `UNIQUE (world_id, grid_x, grid_y)`.

> **Cara Kerja Offline:** Jika `crop_code IS NOT NULL` dan `ready_at IS NOT NULL` dan `NOW() >= ready_at`, maka tanaman otomatis **Siap Panen** tanpa perlu proses berjalan di server saat pemain offline.

### 3.8 `dungeon_progress` & `dungeon_boss_cooldowns`
* **`dungeon_progress` (1 baris per dunia):**
  * `world_id` (`UUID`, PK & FK → `worlds.id`)
  * `highest_floor_unlocked` (`INTEGER`, NOT NULL, DEFAULT 1)
  * `highest_checkpoint_floor` (`INTEGER`, NOT NULL, DEFAULT 1) — bernilai `1`, `5`, `10`, atau `15`.
  * `updated_at` (`TIMESTAMPTZ`, DEFAULT NOW())
* **`dungeon_boss_cooldowns` (Cooldown Boss Replay — Disetujui: Opsi 2A):**
  * `id` (`UUID`, PK)
  * `world_id` (`UUID`, FK → `worlds.id`)
  * `boss_floor` (`INTEGER`, NOT NULL) — `5`, `10`, atau `15`.
  * `last_defeated_at` (`TIMESTAMPTZ`, NOT NULL)
  * `respawn_at` (`TIMESTAMPTZ`, NOT NULL) — `last_defeated_at + INTERVAL '60 minutes'` (mengikuti `day_length_minutes`).
  * `UNIQUE (world_id, boss_floor)`

### 3.9 `currency_transactions` (Buku Catatan Transaksi Gold)
Mencatat seluruh perubahan *Personal Gold* dan *Household Gold* untuk audit dan debugging.
* `id` (`UUID`, PK)
* `world_id` (`UUID`, FK → `worlds.id`)
* `character_id` (`UUID`, FK → `characters.id`, NULLABLE)
* `currency_type` (`VARCHAR(16)`, NOT NULL) — `'personal'` atau `'household'`
* `amount_delta` (`INTEGER`, NOT NULL) — positif (+) jika masuk, negatif (-) jika keluar.
* `balance_after` (`INTEGER`, NOT NULL)
* `reason` (`VARCHAR(32)`, NOT NULL) — contoh: `'combat_reward'`, `'farm_sell'`, `'shop_buy'`, `'donate_to_household'`, `'death_penalty'`, `'house_upgrade'`
* `created_at` (`TIMESTAMPTZ`, DEFAULT NOW())

---

## 4. Contoh SQL Skema Awal (PostgreSQL — MVP v0.1)

Skema di bawah ini siap digunakan pada tahap migrasi (Alembic / SQLAlchemy) di Fase 3–4:

```sql
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TABLE accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(32) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE worlds (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(64) NOT NULL,
    invite_code VARCHAR(16) UNIQUE NOT NULL,
    household_gold INTEGER NOT NULL DEFAULT 0 CHECK (household_gold >= 0),
    house_level INTEGER NOT NULL DEFAULT 1,
    farm_level INTEGER NOT NULL DEFAULT 1,
    day_length_minutes INTEGER NOT NULL DEFAULT 60 CHECK (day_length_minutes > 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE world_memberships (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    role VARCHAR(16) NOT NULL CHECK (role IN ('owner', 'member')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (world_id, account_id)
);

CREATE TABLE characters (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    account_id UUID NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    name VARCHAR(32) NOT NULL,
    customization JSONB NOT NULL DEFAULT '{}'::jsonb,
    level INTEGER NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 50),
    exp INTEGER NOT NULL DEFAULT 0 CHECK (exp >= 0),
    stat_points INTEGER NOT NULL DEFAULT 0 CHECK (stat_points >= 0),
    str INTEGER NOT NULL DEFAULT 5 CHECK (str >= 1),
    vit INTEGER NOT NULL DEFAULT 5 CHECK (vit >= 1),
    agi INTEGER NOT NULL DEFAULT 5 CHECK (agi >= 1),
    int_stat INTEGER NOT NULL DEFAULT 5 CHECK (int_stat >= 1),
    luk INTEGER NOT NULL DEFAULT 5 CHECK (luk >= 1),
    current_hp INTEGER NOT NULL DEFAULT 170 CHECK (current_hp >= 0),
    personal_gold INTEGER NOT NULL DEFAULT 100 CHECK (personal_gold >= 0),
    current_region VARCHAR(32) NOT NULL DEFAULT 'greenvale_village',
    pos_x REAL NOT NULL DEFAULT 0.0,
    pos_y REAL NOT NULL DEFAULT 0.0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (world_id, account_id)
);

CREATE TABLE inventory_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    character_id UUID NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_index INTEGER NOT NULL CHECK (slot_index >= 0),
    item_code VARCHAR(64) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    UNIQUE (character_id, slot_index)
);

CREATE TABLE shared_storage_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    slot_index INTEGER NOT NULL CHECK (slot_index >= 0),
    item_code VARCHAR(64) NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (world_id, slot_index)
);

CREATE TABLE character_equipment (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    character_id UUID NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_type VARCHAR(24) NOT NULL,
    item_code VARCHAR(64) NOT NULL,
    equipped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, slot_type)
);

CREATE TABLE farm_plots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    grid_x INTEGER NOT NULL,
    grid_y INTEGER NOT NULL,
    crop_code VARCHAR(64),
    planted_by_character_id UUID REFERENCES characters(id) ON DELETE SET NULL,
    planted_at TIMESTAMPTZ,
    watered_at TIMESTAMPTZ,
    ready_at TIMESTAMPTZ,
    UNIQUE (world_id, grid_x, grid_y)
);

CREATE TABLE dungeon_progress (
    world_id UUID PRIMARY KEY REFERENCES worlds(id) ON DELETE CASCADE,
    highest_floor_unlocked INTEGER NOT NULL DEFAULT 1,
    highest_checkpoint_floor INTEGER NOT NULL DEFAULT 1,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE dungeon_boss_cooldowns (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    boss_floor INTEGER NOT NULL CHECK (boss_floor IN (5, 10, 15)),
    last_defeated_at TIMESTAMPTZ NOT NULL,
    respawn_at TIMESTAMPTZ NOT NULL,
    UNIQUE (world_id, boss_floor)
);

CREATE TABLE currency_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    world_id UUID NOT NULL REFERENCES worlds(id) ON DELETE CASCADE,
    character_id UUID REFERENCES characters(id) ON DELETE SET NULL,
    currency_type VARCHAR(16) NOT NULL CHECK (currency_type IN ('personal', 'household')),
    amount_delta INTEGER NOT NULL,
    balance_after INTEGER NOT NULL CHECK (balance_after >= 0),
    reason VARCHAR(32) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_farm_plots_world ON farm_plots(world_id);
CREATE INDEX idx_currency_tx_world_created ON currency_transactions(world_id, created_at DESC);
```

---

## 5. Pola Transaksi Anti-Duplikasi (Contoh Nyata)

Berikut contoh bagaimana server mencegah **panen ganda** jika Pemain A dan Pemain B menekan tombol *Panen* di petak `(2,3)` pada saat bersamaan:

```sql
BEGIN;

-- 1. Kunci baris petak kebun agar permintaan pemain lain menunggu antrian
SELECT id, crop_code, ready_at
FROM farm_plots
WHERE world_id = $1 AND grid_x = $2 AND grid_y = $3
FOR UPDATE;

-- 2. Validasi di server:
--    - Apakah crop_code tidak NULL?
--    - Apakah NOW() >= ready_at?
--    Jika salah satu gagal -> ROLLBACK & kirim error "Petak sudah dipanen / belum siap".

-- 3. Kosongkan petak kebun
UPDATE farm_plots
SET crop_code = NULL, planted_by_character_id = NULL, planted_at = NULL, watered_at = NULL, ready_at = NULL
WHERE id = $plot_id;

-- 4. Tambahkan hasil panen ke Shared Storage (atau Household Gold jika langsung dijual)
-- ...

COMMIT;
```

Pola `SELECT ... FOR UPDATE` yang sama juga digunakan untuk:
* Mengambil item dari `shared_storage_items`.
* Mengurangi `personal_gold` / `household_gold`.
* Memastikan `world_memberships` tidak pernah melebihi **2 pemain**.

---

## 6. Rencana Perluasan Tabel untuk v1.0 (Setelah MVP Stabil)

Agar MVP tetap ringan, tabel berikut **belum dibuat di v0.1**, tetapi disiapkan untuk tahap *Life Simulation* dan *Adventure* lanjutan:
* `world_animals` — hewan ternak (ayam, sapi, domba) + `next_product_at` (UTC).
* `house_furniture` — posisi furnitur dan dekorasi di dalam rumah bersama.
* `world_resource_nodes` — status regenerasi pohon (*Woodcutting*) & urat bijih (*Mining*) berbasis `respawn_at` (UTC).
* `world_quests` — progres quest cerita & NPC bersama.

---

*Dokumen ini siap menjadi acuan pembuatan model database FastAPI (SQLAlchemy). Langkah berikutnya: menyusun kontrak komunikasi klien–server di `API_SPEC.md`.*
