# Panduan Deploy Server Produksi — HomeDroid (Tanpa Docker) & HTTPS/WSS

Panduan ini disiapkan khusus untuk menjalankan **Project Another World Server** langsung di **HomeDroid / Linux ARM64** tanpa Docker, menggunakan **Python + PostgreSQL + Cloudflare Tunnel (`cloudflared`)**.

---

## 1. Install PostgreSQL & Python di HomeDroid
```bash
pkg update && pkg upgrade -y   # (atau: sudo apt update && sudo apt upgrade -y)
pkg install python postgresql git -y
```

Buat database `another_world`:
```bash
initdb -D $PREFIX/var/lib/postgresql
pg_ctl -D $PREFIX/var/lib/postgresql start
createdb another_world
```

---

## 2. Clone Repo & Install Dependency Backend
```bash
git clone https://github.com/Amrin002/AnotherWorld.git
cd AnotherWorld/server

python -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

Salin `.env.example` menjadi `.env` dan sesuaikan `DATABASE_URL`, `JWT_SECRET_KEY` (acak minimal 32 karakter), serta `CORS_ORIGINS`:
```bash
cp .env.example .env
nano .env
```

---

## 3. Jalankan Migrasi Database & Server FastAPI
```bash
# Pastikan kolom alembic_version cukup lebar (64 karakter)
psql -d another_world -c "CREATE TABLE IF NOT EXISTS alembic_version (version_num VARCHAR(64) NOT NULL PRIMARY KEY);"

# Jalankan seluruh migrasi 0001 s/d 0009
alembic upgrade head

# Nyalakan server produksi
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Verifikasi lokal:
```bash
curl http://localhost:8000/health
# Output: {"status":"ok","app":"Project Another World Server","database":"connected"}
```

---

## 4. Publikasikan ke Internet (HTTPS + WSS) dengan Cloudflare Tunnel
Agar klien **Windows PC, Web Browser, Android, dan iOS** bisa terhubung aman (`https://` & `wss://`) tanpa port forwarding router:

```bash
cloudflared tunnel --url http://localhost:8000
```
*(Untuk domain permanen, gunakan `cloudflared tunnel login` → `cloudflared tunnel create another-world` → arahkan DNS ke subdomain misal `api.domainkamu.com`.)*

Setelah aktif, ubah `api_base_url` dan `ws_base_url` di `client/scripts/autoload/GameConfig.gd`:
- `api_base_url = "https://api.domainkamu.com/api/v1"`
- `ws_base_url = "wss://api.domainkamu.com/ws"`
