"""Layanan Shared Farming berbasis Timestamp UTC Offline dengan SELECT ... FOR UPDATE (Tiket T-011)."""

from datetime import datetime, timedelta, timezone
from functools import lru_cache
import json
from pathlib import Path
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.farm import FarmPlot

CROPS_PATH = Path(__file__).resolve().parents[2] / "config" / "crops.json"
FARM_GRID_WIDTH = 6
FARM_GRID_HEIGHT = 3


@lru_cache(maxsize=1)
def load_crops_catalog() -> dict[str, Any]:
    with CROPS_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def find_crop_by_seed(seed_item_code: str) -> tuple[str, dict[str, Any]]:
    crops = load_crops_catalog()
    for crop_code, cfg in crops.items():
        if cfg.get("seed_item_code") == seed_item_code or crop_code == seed_item_code:
            return crop_code, cfg
    raise AppError(
        status_code=400,
        code="UNKNOWN_SEED",
        message=f"Bibit '{seed_item_code}' tidak terdaftar di katalog tanaman.",
    )


def _max_rows_for_farm_level(farm_level: int) -> int:
    return 4 if int(farm_level or 1) >= 2 else FARM_GRID_HEIGHT


def _growth_speed_for_farm_level(farm_level: int) -> float:
    lvl = max(1, min(5, int(farm_level or 1)))
    return {1: 1.0, 2: 1.15, 3: 1.25, 4: 1.35, 5: 1.50}[lvl]


def _bonus_yield_for_farm_level(farm_level: int) -> int:
    lvl = max(1, min(5, int(farm_level or 1)))
    return {1: 0, 2: 0, 3: 1, 4: 2, 5: 3}[lvl]


def _validate_grid(grid_x: int, grid_y: int, farm_level: int = 1) -> None:
    max_rows = _max_rows_for_farm_level(farm_level)
    if not (0 <= grid_x < FARM_GRID_WIDTH and 0 <= grid_y < max_rows):
        raise AppError(
            status_code=400,
            code="INVALID_FARM_COORD",
            message=f"Koordinat kebun harus dalam rentang x:0..{FARM_GRID_WIDTH - 1}, y:0..{max_rows - 1}.",
        )


async def list_farm_plots(
    db: AsyncSession, world_id: uuid.UUID, now_utc: datetime | None = None
) -> list[dict[str, Any]]:
    result = await db.execute(
        select(FarmPlot)
        .where(FarmPlot.world_id == world_id)
        .order_by(FarmPlot.grid_y, FarmPlot.grid_x)
    )
    rows = result.scalars().all()
    return [r.to_public_dict(now_utc) for r in rows]


async def plant_crop(
    db: AsyncSession,
    world_id: uuid.UUID,
    grid_x: int,
    grid_y: int,
    seed_item_code: str,
    now_utc: datetime | None = None,
    farm_level: int = 1,
) -> dict[str, Any]:
    """Menanam bibit pada petak kosong (SELECT ... FOR UPDATE)."""
    _validate_grid(grid_x, grid_y, farm_level=farm_level)
    crop_code, _cfg = find_crop_by_seed(seed_item_code)
    now = now_utc or datetime.now(timezone.utc)

    res = await db.execute(
        select(FarmPlot)
        .where(
            FarmPlot.world_id == world_id,
            FarmPlot.grid_x == grid_x,
            FarmPlot.grid_y == grid_y,
        )
        .with_for_update()
    )
    plot = res.scalar_one_or_none()
    if plot is None:
        plot = FarmPlot(
            world_id=world_id,
            grid_x=grid_x,
            grid_y=grid_y,
            crop_code=crop_code,
            planted_at=now,
            watered_at=None,
            ready_at=None,
            updated_at=now,
        )
        db.add(plot)
    else:
        if plot.crop_code is not None:
            raise AppError(
                status_code=409,
                code="PLOT_NOT_EMPTY",
                message="Petak kebun ini sudah ditanami.",
            )
        plot.crop_code = crop_code
        plot.planted_at = now
        plot.watered_at = None
        plot.ready_at = None
        plot.updated_at = now

    await db.commit()
    return plot.to_public_dict(now)


async def water_plot(
    db: AsyncSession,
    world_id: uuid.UUID,
    grid_x: int,
    grid_y: int,
    now_utc: datetime | None = None,
    farm_level: int = 1,
) -> dict[str, Any]:
    """Menyiram tanaman 1x untuk menetapkan `ready_at` UTC server (dipercepat oleh farm_level)."""
    _validate_grid(grid_x, grid_y, farm_level=farm_level)
    now = now_utc or datetime.now(timezone.utc)

    res = await db.execute(
        select(FarmPlot)
        .where(
            FarmPlot.world_id == world_id,
            FarmPlot.grid_x == grid_x,
            FarmPlot.grid_y == grid_y,
        )
        .with_for_update()
    )
    plot = res.scalar_one_or_none()
    if plot is None or not plot.crop_code:
        raise AppError(
            status_code=400,
            code="PLOT_EMPTY",
            message="Tidak ada tanaman di petak ini untuk disiram.",
        )
    if plot.watered_at is not None:
        raise AppError(
            status_code=400,
            code="ALREADY_WATERED",
            message="Tanaman ini sudah disiram.",
        )

    crops = load_crops_catalog()
    base_seconds = float(int(crops[plot.crop_code]["growth_minutes"]) * 60)
    speed_mult = _growth_speed_for_farm_level(farm_level)
    growth_seconds = max(60.0, base_seconds / speed_mult)
    plot.watered_at = now
    plot.ready_at = now + timedelta(seconds=growth_seconds)
    plot.updated_at = now

    await db.commit()
    return plot.to_public_dict(now)


async def harvest_plot(
    db: AsyncSession,
    world_id: uuid.UUID,
    grid_x: int,
    grid_y: int,
    now_utc: datetime | None = None,
    farm_level: int = 1,
) -> dict[str, Any]:
    """Memanen tanaman yang sudah melewati `ready_at` UTC secara atomik (anti-panen ganda)."""
    _validate_grid(grid_x, grid_y, farm_level=farm_level)
    now = now_utc or datetime.now(timezone.utc)

    res = await db.execute(
        select(FarmPlot)
        .where(
            FarmPlot.world_id == world_id,
            FarmPlot.grid_x == grid_x,
            FarmPlot.grid_y == grid_y,
        )
        .with_for_update()
    )
    plot = res.scalar_one_or_none()
    if plot is None or not plot.crop_code:
        raise AppError(
            status_code=409,
            code="PLOT_EMPTY",
            message="Petak kebun kosong atau sudah dipanen rekan.",
        )
    if plot.ready_at is None or now < plot.ready_at:
        raise AppError(
            status_code=400,
            code="NOT_READY_TO_HARVEST",
            message="Tanaman belum siap dipanen.",
        )

    crops = load_crops_catalog()
    harvest_item_code = str(crops[plot.crop_code]["harvest_item_code"])
    qty = 1 + _bonus_yield_for_farm_level(farm_level)

    plot.crop_code = None
    plot.planted_at = None
    plot.watered_at = None
    plot.ready_at = None
    plot.updated_at = now

    await db.commit()
    return {
        "harvest_item_code": harvest_item_code,
        "quantity": qty,
        "plot": plot.to_public_dict(now),
    }
