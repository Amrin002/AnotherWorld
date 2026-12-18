# Development Roadmap — Project Another World

**Acuan:** Master Project Prompt (Fase 1–8), `GDD.md`, `ARCHITECTURE.md`  
**Prinsip Kerja:** Bertahap (*incremental*), fokus menyelesaikan **MVP (v0.1)** yang stabil sebelum memperluas konten menuju **v1.0**.

---

## Ringkasan Tahapan (Fase 1 – Fase 8)

| Fase | Fokus Utama | Status |
| :--- | :--- | :--- |
| **Fase 1: Design** | Konsep inti, aturan co-op (1C, 2A, 3A, 4a-A, 4b-A, 5A, 6A), `GDD.md` | ✅ Selesai |
| **Fase 2: Technical Design** | `ARCHITECTURE.md`, `DATABASE.md`, `API_SPEC.md`, `TDD.md`, `ROADMAP.md`, `TASKS.md`, `CHANGELOG.md` | ✅ Selesai |
| **Fase 3: Prototype** | Setup proyek FastAPI + PostgreSQL + Godot 4, Auth/Invite Code, gerak 2 pemain di 1 map | ✅ Kode Selesai *(Menunggu Tes Lokal)* |
| **Fase 4: RPG Core** | Character creation, leveling, 5 atribut, personal inventory, equipment, turn-based combat (1C, 3A, 5A) | 🔜 **Berikutnya** |
| **Fase 5: Life Simulation** | Shared Farming (timestamp offline), Shared Storage, Ekonomi Hybrid, lalu bertahap ke Fishing/Mining/Cooking/Crafting/Housing | ⏳ Menunggu |
| **Fase 6: Adventure** | Whispering Forest, Ancient Depths Lantai 1–5 + Boss 1 *(MVP v0.1 selesai di sini)*, lalu perluasan ke Lantai 6–15 & wilayah lain | ⏳ Menunggu |
| **Fase 7: Persistent World** | World Clock penuh, cuaca, jadwal NPC, *reconnection* penuh, polish *offline progression* | ⏳ Menunggu |
| **Fase 8: Release** | Pengujian & ekspor lintas platform (Windows PC, Web Browser, Android, iOS) + verifikasi multiplayer lintas perangkat | ⏳ Menunggu |

---

## Target Milestone Utama

### Milestone 1 — Playable Multiplayer Prototype *(Akhir Fase 3)*
* 2 akun bisa Register/Login, membuat & bergabung ke 1 dunia lewat **Invite Code**.
* 2 karakter bisa berjalan bersama di peta uji *Greenvale Village* dengan animasi dasar dan sinkronisasi WebSocket yang halus.

### Milestone 2 — MVP Playable v0.1 *(Selesai di pertengahan Fase 6)*
Semua sistem inti sudah bisa dimainkan berdua dari awal hingga menaklukkan Boss pertama:
* **Wilayah:** Greenvale Village + Whispering Forest + Ancient Depths Lantai 1–5 (1 Boss + Cooldown 60 menit).
* **RPG:** Karakter Level 1–10, 5 atribut, 2 slot equipment, Turn-Based Combat (Attack/Defend/Item/Escape), "Gabung Bantu" (1C), Co-op Revive (5A), Individual Drop (3A).
* **Life Sim & Ekonomi:** Shared Farming (2–3 tanaman, *timestamp* offline), 1 Rumah + Shared Storage anti-duplikasi, 1 NPC Toko, Personal & Household Gold.
* **Platform Uji Awal:** Windows PC & Web Browser.

### Milestone 3 — Full Release v1.0 *(Akhir Fase 8)*
* Seluruh 5 wilayah terbuka (*Greenvale Village*, *Whispering Forest*, *Silverlake*, *Ironpeak*, *Ancient Depths* Lantai 1–15 + 3 Boss).
* Seluruh 8 aktivitas *Life Simulation* aktif (Farming, Fishing, Mining, Woodcutting, Gathering, Cooking, Crafting, Animal Raising).
* Upgrade rumah, furnitur/dekorasi, jadwal NPC, quest cerita misteri bertahap, Level maks. 50.
* Stabil dan terverifikasi lintas platform: **Windows PC, Web Browser, Android, dan iOS**.
