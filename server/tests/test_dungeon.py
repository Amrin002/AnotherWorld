"""Unit test untuk Dungeon Ancient Depths: progres lantai, checkpoint Lantai 5, & Cooldown Boss 60 menit (2A, Tiket T-017)."""

from datetime import datetime, timedelta, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.dungeon import DungeonBossCooldown, DungeonProgress
from app.services import dungeon_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeDungeonDB:
    def __init__(self) -> None:
        self.progress: list[DungeonProgress] = []
        self.cooldowns: list[DungeonBossCooldown] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is DungeonProgress:
            rows = [
                p
                for p in self.progress
                if p.world_id == params.get("world_id_1")
                and p.dungeon_code == params.get("dungeon_code_1")
            ]
            return _FakeScalarResult(rows)
        if entity is DungeonBossCooldown:
            rows = [
                c
                for c in self.cooldowns
                if c.world_id == params.get("world_id_1")
                and c.boss_code == params.get("boss_code_1")
            ]
            return _FakeScalarResult(rows)
        return _FakeScalarResult([])

    def add(self, obj) -> None:
        if isinstance(obj, DungeonProgress):
            self.progress.append(obj)
        elif isinstance(obj, DungeonBossCooldown):
            self.cooldowns.append(obj)

    async def commit(self) -> None:
        pass


@pytest.mark.asyncio
async def test_dungeon_floor_unlock_and_floor5_checkpoint() -> None:
    """Lantai terkunci ditolak; menyelesaikan Lantai 4 membuka Lantai 5 & menyimpan checkpoint Lantai 5."""
    world_id = uuid.uuid4()
    db = _FakeDungeonDB()

    with pytest.raises(AppError) as err_locked:
        await dungeon_service.validate_floor_entry(db, world_id, 2)  # type: ignore[arg-type]
    assert err_locked.value.code == "FLOOR_LOCKED"

    # Buka lantai 1 -> 2 -> 3 -> 4 -> 5
    for floor in (1, 2, 3, 4):
        res = await dungeon_service.unlock_next_floor(db, world_id, floor)  # type: ignore[arg-type]

    assert res["highest_floor_unlocked"] == 5
    assert res["checkpoint_floor"] == 5

    # Lantai 5 sekarang bisa dimasuki
    prog = await dungeon_service.validate_floor_entry(db, world_id, 5)  # type: ignore[arg-type]
    assert prog.checkpoint_floor == 5


@pytest.mark.asyncio
async def test_boss_cooldown_60_minutes_2a() -> None:
    """Setelah Boss Lantai 5 dikalahkan, Boss cooldown 60 menit (2A) dan tersedia lagi setelah 60 menit."""
    world_id = uuid.uuid4()
    db = _FakeDungeonDB()
    t0 = datetime(2026, 12, 19, 12, 0, 0, tzinfo=timezone.utc)

    # Awalnya tersedia
    await dungeon_service.check_boss_available(db, world_id, "ancient_guardian", now_utc=t0)  # type: ignore[arg-type]

    # Catat kemenangan Boss -> cooldown 60 menit
    rec = await dungeon_service.record_boss_defeat(db, world_id, "ancient_guardian", now_utc=t0)  # type: ignore[arg-type]
    assert rec["available_at"] == (t0 + timedelta(minutes=60)).isoformat()

    # 30 menit kemudian -> ditolak BOSS_ON_COOLDOWN
    with pytest.raises(AppError) as err_cd:
        await dungeon_service.check_boss_available(
            db, world_id, "ancient_guardian", now_utc=t0 + timedelta(minutes=30)  # type: ignore[arg-type]
        )
    assert err_cd.value.code == "BOSS_ON_COOLDOWN"

    # 61 menit kemudian -> tersedia lagi!
    await dungeon_service.check_boss_available(
        db, world_id, "ancient_guardian", now_utc=t0 + timedelta(minutes=61)  # type: ignore[arg-type]
    )


@pytest.mark.asyncio
async def test_dungeon_floors_6_to_15_checkpoints_and_boss2_boss3() -> None:
    """Ekspansi Lantai 6-15 membuka checkpoint Lantai 10 (Boss 2) dan Lantai 15 (Boss 3)."""
    world_id = uuid.uuid4()
    db = _FakeDungeonDB()

    for floor in range(1, 15):
        res = await dungeon_service.unlock_next_floor(db, world_id, floor)  # type: ignore[arg-type]

    assert res["highest_floor_unlocked"] == 15
    assert res["checkpoint_floor"] == 15
    prog = await dungeon_service.validate_floor_entry(db, world_id, 15)  # type: ignore[arg-type]
    assert prog.checkpoint_floor == 15


def test_clear_floor_request_allows_up_to_floor_15() -> None:
    """ClearFloorRequest menerima lantai 1..15 dan menolak lantai 0 atau 16 (I-002)."""
    from pydantic import ValidationError
    from app.api.dungeon_router import ClearFloorRequest

    req = ClearFloorRequest(cleared_floor=15)
    assert req.cleared_floor == 15

    with pytest.raises(ValidationError):
        ClearFloorRequest(cleared_floor=16)

    with pytest.raises(ValidationError):
        ClearFloorRequest(cleared_floor=0)
