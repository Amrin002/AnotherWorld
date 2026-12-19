"""Layanan Dungeon Ancient Depths: progres lantai, checkpoint bersama, dan Cooldown Boss 60 menit (2A, Tiket T-017)."""

from datetime import datetime, timedelta, timezone
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.dungeon import DungeonBossCooldown, DungeonProgress

MVP_MAX_FLOOR = 15
CHECKPOINT_FLOORS = (5, 10, 15)
BOSS_COOLDOWN_MINUTES = 60


async def get_or_create_progress(
    db: AsyncSession,
    world_id: uuid.UUID,
    dungeon_code: str = "ancient_depths",
) -> DungeonProgress:
    res = await db.execute(
        select(DungeonProgress).where(
            DungeonProgress.world_id == world_id,
            DungeonProgress.dungeon_code == dungeon_code,
        )
    )
    progress = res.scalar_one_or_none()
    if progress is None:
        progress = DungeonProgress(
            world_id=world_id,
            dungeon_code=dungeon_code,
            highest_floor_unlocked=1,
            checkpoint_floor=1,
            updated_at=datetime.now(timezone.utc),
        )
        db.add(progress)
        await db.commit()
    return progress


async def validate_floor_entry(
    db: AsyncSession,
    world_id: uuid.UUID,
    floor: int,
    dungeon_code: str = "ancient_depths",
) -> DungeonProgress:
    """Memastikan lantai yang dimasuki sudah terbuka pada progres bersama dunia."""
    if floor < 1 or floor > MVP_MAX_FLOOR:
        raise AppError(
            status_code=400,
            code="INVALID_FLOOR",
            message=f"Lantai dungeon harus antara 1 sampai {MVP_MAX_FLOOR}.",
        )
    progress = await get_or_create_progress(db, world_id, dungeon_code)
    if floor > progress.highest_floor_unlocked:
        raise AppError(
            status_code=403,
            code="FLOOR_LOCKED",
            message=f"Lantai {floor} belum terbuka. Lantai tertinggi saat ini: {progress.highest_floor_unlocked}.",
        )
    return progress


async def unlock_next_floor(
    db: AsyncSession,
    world_id: uuid.UUID,
    cleared_floor: int,
    dungeon_code: str = "ancient_depths",
) -> dict[str, Any]:
    """Membuka lantai berikutnya & menyimpan checkpoint Lantai 5 sebagai progres bersama."""
    progress = await get_or_create_progress(db, world_id, dungeon_code)
    next_floor = min(MVP_MAX_FLOOR, cleared_floor + 1)
    if next_floor > progress.highest_floor_unlocked:
        progress.highest_floor_unlocked = next_floor
    for cp in CHECKPOINT_FLOORS:
        if progress.highest_floor_unlocked >= cp:
            progress.checkpoint_floor = cp
    progress.updated_at = datetime.now(timezone.utc)
    await db.commit()
    return {
        "dungeon_code": progress.dungeon_code,
        "highest_floor_unlocked": progress.highest_floor_unlocked,
        "checkpoint_floor": progress.checkpoint_floor,
    }


async def check_boss_available(
    db: AsyncSession,
    world_id: uuid.UUID,
    boss_code: str = "ancient_guardian",
    now_utc: datetime | None = None,
) -> None:
    """Memvalidasi cooldown Boss 60 menit (Opsi 2A). Melempar BOSS_ON_COOLDOWN jika belum lewat."""
    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(DungeonBossCooldown).where(
            DungeonBossCooldown.world_id == world_id,
            DungeonBossCooldown.boss_code == boss_code,
        )
    )
    cooldown = res.scalar_one_or_none()
    if cooldown is not None and now < cooldown.available_at:
        remaining_sec = int((cooldown.available_at - now).total_seconds())
        raise AppError(
            status_code=429,
            code="BOSS_ON_COOLDOWN",
            message=f"Boss sedang cooldown. Tersedia kembali dalam {remaining_sec} detik.",
        )


async def record_boss_defeat(
    db: AsyncSession,
    world_id: uuid.UUID,
    boss_code: str = "ancient_guardian",
    cooldown_minutes: int = BOSS_COOLDOWN_MINUTES,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mencatat kemenangan Boss & mengaktifkan cooldown 60 menit UTC (2A)."""
    now = now_utc or datetime.now(timezone.utc)
    available_at = now + timedelta(minutes=cooldown_minutes)

    res = await db.execute(
        select(DungeonBossCooldown).where(
            DungeonBossCooldown.world_id == world_id,
            DungeonBossCooldown.boss_code == boss_code,
        )
    )
    cooldown = res.scalar_one_or_none()
    if cooldown is None:
        cooldown = DungeonBossCooldown(
            world_id=world_id,
            boss_code=boss_code,
            last_defeated_at=now,
            available_at=available_at,
        )
        db.add(cooldown)
    else:
        cooldown.last_defeated_at = now
        cooldown.available_at = available_at

    await db.commit()
    return {
        "boss_code": boss_code,
        "last_defeated_at": now.isoformat(),
        "available_at": available_at.isoformat(),
    }
