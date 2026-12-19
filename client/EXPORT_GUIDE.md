# Panduan Ekspor Lintas Platform — Project Another World (Godot 4)

File `client/export_presets.cfg` sudah disiapkan untuk **Windows Desktop (.exe)** dan **Web (HTML5 single-threaded + Compatibility Renderer)**.

---

## 1. Install Export Templates di Godot 4 (Cukup 1 Kali)
1. Buka `AnotherWorld/client/project.godot` di **Godot 4**.
2. Klik menu **Editor** → **Manage Export Templates...** → klik **Download and Install**.

---

## 2. Ekspor Windows PC (`.exe`)
1. Klik **Project** → **Export...** → pilih preset **Windows Desktop**.
2. Klik **Export Project...** → hasil tersimpan di `client/build/windows/AnotherWorld.exe` (dengan PCK sudah tertanam di dalam `.exe`).

---

## 3. Ekspor Web Browser (HTML5)
1. Klik **Project** → **Export...** → pilih preset **Web**.
   - `variant/thread_support = false` (single-threaded agar berjalan mulus di Chrome, Edge, Firefox, Safari tanpa perlu header COOP/COEP).
2. Klik **Export Project...** → hasil tersimpan di `client/build/web/index.html`.
3. Pastikan domain hosting Web sudah terdaftar di `CORS_ORIGINS` pada `server/.env`.

---

## 4. Checklist QA Windows PC ↔ Web Browser
- [ ] Pemain 1 (Windows `.exe`) Login → Buat Dunia → catat `invite_code`.
- [ ] Pemain 2 (Web Browser) Login → Join Dunia memakai `invite_code`.
- [ ] Kedua pemain berjalan bersama di Greenvale Village & melihat posisi real-time.
- [ ] Tes tanam/siram/panen bersama (`farm_plot_updated`) dan battle co-op (`BattleScene` + 1C Gabung Bantu).
