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


---

## 5. Ekspor Android (APK / AAB) — `T-025`
1. Install **OpenJDK 17** dan **Android SDK** (via Android Studio atau `sdkmanager`).
2. Di Godot 4: **Editor** → **Editor Settings** → **Export → Android**, arahkan path **Java SDK Path** dan **Android SDK Path**.
3. Klik **Project** → **Export...** → pilih preset **Android** (`com.anotherworld.game`, `arm64-v8a`, izin `INTERNET` aktif) → klik **Export Project...** → `client/build/android/AnotherWorld.apk`.

---

## 6. Ekspor iOS (Xcode / TestFlight) — `T-025`
1. Buka proyek di **macOS** dengan **Xcode** terinstal.
2. Klik **Project** → **Export...** → pilih preset **iOS** (`com.anotherworld.game`) → ekspor ke `client/build/ios/AnotherWorld.xcodeproj`.
3. Buka `.xcodeproj` di Xcode, pilih *Signing Team* Apple Developer, lalu jalankan ke iPhone/iPad atau unggah ke **TestFlight**.

---

## 7. Checklist QA Lintas 4 Platform (Android ↔ iOS ↔ Web ↔ Windows PC)
- [ ] `TouchControls.tscn` otomatis muncul di Android/iOS dan tersembunyi di Windows PC.
- [ ] Reconnection tengah battle (`T-021`) memulihkan `BattleScene` saat berpindah Wi-Fi ↔ seluler.
- [ ] Offline progression (kebun `T-011`, ternak `T-015`, cooldown Boss `T-017`) tetap berjalan akurat setelah menutup aplikasi.
