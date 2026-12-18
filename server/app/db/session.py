"""Konfigurasi koneksi asynchronous ke PostgreSQL menggunakan SQLAlchemy 2.0."""

from collections.abc import AsyncGenerator
from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.orm import DeclarativeBase

from app.config.settings import get_settings

settings = get_settings()

# Engine utama untuk terhubung ke PostgreSQL secara async (non-blocking)
engine = create_async_engine(
    settings.database_url,
    echo=(settings.app_env == "development"),
    pool_pre_ping=True,
)

# Pabrik session database untuk setiap request API
AsyncSessionLocal = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,
)


class Base(DeclarativeBase):
    """Kelas induk untuk semua model tabel PostgreSQL."""


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Dependency FastAPI: membuka session DB dan menutupnya otomatis setelah selesai."""
    async with AsyncSessionLocal() as session:
        yield session


async def check_db_connection() -> bool:
    """Menguji apakah server bisa melakukan query ringan 'SELECT 1' ke PostgreSQL."""
    try:
        async with engine.connect() as conn:
            await conn.execute(text("SELECT 1"))
        return True
    except Exception:
        return False
