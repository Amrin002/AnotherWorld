"""Entry point utama Authoritative Server Project Another World (FastAPI)."""

from contextlib import asynccontextmanager
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.crafting_router import router as crafting_router
from app.api.dungeon_router import router as dungeon_router
from app.api.housing_router import router as housing_router
from app.api.quest_router import router as quest_router
from app.api.economy_router import router as economy_router
from app.api.resource_router import router as resource_router
from app.api.inventory_router import router as inventory_router
from app.api.worlds_router import router as worlds_router
from app.auth.router import router as auth_router
from app.config.settings import get_settings
from app.core.errors import AppError, app_error_handler
from app.db.session import check_db_connection, engine
from app.game_server.ws_router import router as ws_router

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

# Handler error standar sesuai API_SPEC.md
app.add_exception_handler(AppError, app_error_handler)

# Registrasi router per modul
app.include_router(auth_router)
app.include_router(worlds_router)
app.include_router(inventory_router)
app.include_router(economy_router)
app.include_router(dungeon_router)
app.include_router(resource_router)
app.include_router(crafting_router)
app.include_router(housing_router)
app.include_router(quest_router)
app.include_router(ws_router)


@app.get("/health", tags=["System"])
async def health_check() -> dict[str, str]:
    """Memeriksa apakah server FastAPI dan database PostgreSQL aktif."""
    db_ok = await check_db_connection()
    return {
        "status": "ok" if db_ok else "degraded",
        "app": settings.app_name,
        "database": "connected" if db_ok else "disconnected",
    }
