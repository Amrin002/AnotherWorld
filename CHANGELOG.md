# Changelog — Project Another World

Semua perubahan penting pada desain, arsitektur, dan implementasi proyek dicatat di file ini.

---

## [Unreleased]

### Fase 3 — Prototype (Sedang Berjalan)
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
