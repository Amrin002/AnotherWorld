"""Unit test untuk Shared Farming berbasis Timestamp UTC Offline & Panen Konkuren (Tiket T-011)."""

import asyncio
from datetime import datetime, timedelta, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.farm import FarmPlot
from app.services import farm_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None

    def scalars(self):
        return self

    def all(self):
        return list(self._rows)


class _FarmStore:
    def __init__(self) -> None:
        self.plots: list[FarmPlot] = []
        self._lock = asyncio.Lock()


class _FarmSession:
    def __init__(self, store: _FarmStore) -> None:
        self._store = store
        self._holds_lock = False

    async def execute(self, stmt):
        if getattr(stmt, "_for_update_arg", None) is not None and not self._holds_lock:
            await self._store._lock.acquire()
            self._holds_lock = True
        await asyncio.sleep(0.01)
        params = stmt.compile().params
        rows = [
            p
            for p in self._store.plots
            if p.world_id == params.get("world_id_1")
            and p.grid_x == params.get("grid_x_1")
            and p.grid_y == params.get("grid_y_1")
        ]
        return _FakeScalarResult(rows)

    def add(self, obj: FarmPlot) -> None:
        self._store.plots.append(obj)

    async def commit(self) -> None:
        if self._holds_lock:
            self._holds_lock = False
            self._store._lock.release()

    def rollback_lock(self) -> None:
        if self._holds_lock:
            self._holds_lock = False
            self._store._lock.release()


@pytest.mark.asyncio
async def test_offline_utc_growth_before_and_after_ready_at() -> None:
    """Tanaman turnip (15 menit) ditolak sebelum ready_at dan siap panen setelah 15 menit offline."""
    world_id = uuid.uuid4()
    store = _FarmStore()
    t0 = datetime(2026, 12, 19, 10, 0, 0, tzinfo=timezone.utc)

    s1 = _FarmSession(store)
    planted = await farm_service.plant_crop(s1, world_id, 0, 0, "turnip_seed", now_utc=t0)  # type: ignore[arg-type]
    assert planted["status"] == "planted"
    assert planted["crop_code"] == "turnip"

    s2 = _FarmSession(store)
    watered = await farm_service.water_plot(s2, world_id, 0, 0, now_utc=t0)  # type: ignore[arg-type]
    assert watered["status"] == "growing"
    assert watered["ready_at"] == (t0 + timedelta(minutes=15)).isoformat()

    # 10 menit kemudian -> belum siap panen
    s3 = _FarmSession(store)
    with pytest.raises(AppError) as err_early:
        await farm_service.harvest_plot(s3, world_id, 0, 0, now_utc=t0 + timedelta(minutes=10))  # type: ignore[arg-type]
    s3.rollback_lock()
    assert err_early.value.code == "NOT_READY_TO_HARVEST"

    # 16 menit kemudian (pemain baru online lagi) -> siap panen!
    s4 = _FarmSession(store)
    harvested = await farm_service.harvest_plot(s4, world_id, 0, 0, now_utc=t0 + timedelta(minutes=16))  # type: ignore[arg-type]
    assert harvested["harvest_item_code"] == "turnip_crop"
    assert harvested["quantity"] == 1
    assert harvested["plot"]["status"] == "empty"


@pytest.mark.asyncio
async def test_concurrent_harvest_prevents_double_yield() -> None:
    """2 pemain memanen petak yang sama bersamaan via asyncio.gather -> tepat 1 berhasil, 1 ditolak."""
    world_id = uuid.uuid4()
    store = _FarmStore()
    t0 = datetime(2026, 12, 19, 10, 0, 0, tzinfo=timezone.utc)

    s_init = _FarmSession(store)
    await farm_service.plant_crop(s_init, world_id, 2, 1, "wheat_seed", now_utc=t0)  # type: ignore[arg-type]
    s_water = _FarmSession(store)
    await farm_service.water_plot(s_water, world_id, 2, 1, now_utc=t0)  # type: ignore[arg-type]

    t_ready = t0 + timedelta(minutes=35)

    async def try_harvest():
        session = _FarmSession(store)
        try:
            return await farm_service.harvest_plot(session, world_id, 2, 1, now_utc=t_ready)  # type: ignore[arg-type]
        except AppError as exc:
            session.rollback_lock()
            return exc

    r1, r2 = await asyncio.gather(try_harvest(), try_harvest())
    successes = [r for r in (r1, r2) if isinstance(r, dict)]
    failures = [r for r in (r1, r2) if isinstance(r, AppError)]

    assert len(successes) == 1
    assert len(failures) == 1
    assert failures[0].code == "PLOT_EMPTY"
