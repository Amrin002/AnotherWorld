"""Entry point utama Authoritative Server Project Another World (FastAPI)."""

from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config.settings import get_settings
from app.db.session import check_db_connection, engine

settings = get_settings()


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Dijalankan saat server menyala dan saat server dimatikan dengan rapi."""
    yield
    await engine.dispose()


app = FastAPI(
    title=settings.app_name,
    version="0.1.0-prototype",
    description="Authoritative REST API & WebSocket Game Server untuk Project Another World.",
    lifespan=lifespan,
)

# Mengizinkan klien Web (Godot HTML5) mengakses API dari origin yang terdaftar
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health", tags=["System"])
async def health_check() -> dict[str, str]:
    """Memeriksa apakah server FastAPI dan database PostgreSQL aktif."""
    db_ok = await check_db_connection()
    return {
        "status": "ok" if db_ok else "degraded",
        "app": settings.app_name,
        "database": "connected" if db_ok else "disconnected",
    }
