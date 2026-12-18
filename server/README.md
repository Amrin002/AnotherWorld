# Project Another World — Backend Server (Panduan Windows)

Panduan langkah demi langkah menjalankan server FastAPI + PostgreSQL di Windows.

## 1. Persiapan Awal (Cukup 1 Kali)
Pastikan dua aplikasi ini sudah terinstal di Windows:
1. **Python 3.11 atau 3.12** — saat instalasi, wajib centang **"Add python.exe to PATH"**.
2. **PostgreSQL 15+** — ingat password user `postgres` yang kamu buat saat instalasi.

Buat database baru bernama `another_world` lewat **pgAdmin 4** atau terminal **psql**:
```sql
CREATE DATABASE another_world;
```

## 2. Setup Virtual Environment & Install Library
Buka **PowerShell** di dalam folder `server/`, lalu jalankan:

```powershell
# 1. Buat lingkungan Python terpisah (virtual environment)
python -m venv .venv

# 2. Aktifkan virtual environment
.\.venv\Scripts\Activate.ps1

# (Jika PowerShell menolak script, jalankan dulu sekali:
#  Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser)

# 3. Install seluruh library dari requirements.txt
pip install -r requirements.txt
```

## 3. Buat File `.env`
Salin `.env.example` menjadi `.env`:
```powershell
Copy-Item .env.example .env
```
Buka `server\.env` dan ganti `password_postgres_kamu` dengan password PostgreSQL milikmu.

## 4. Menjalankan Migrasi Database & Server
Masih di PowerShell folder `server/` (dengan `(.venv)` aktif):
```powershell
# Buat / perbarui tabel PostgreSQL otomatis
alembic upgrade head

# Jalankan server FastAPI
uvicorn app.main:app --reload
```
Buka browser dan kunjungi:
* Cek status server & DB: `http://localhost:8000/health`
* Dokumentasi interaktif (Swagger): `http://localhost:8000/docs`

## 5. Menjalankan Unit Test (`pytest`)
```powershell
pytest
```
