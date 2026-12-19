"""Unit test untuk Woodcutting, Gathering, Fishing (Silverlake) & Mining (Ironpeak) berbasis UTC (Tiket T-013)."""

from datetime import datetime, timedelta, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.character import Character
from app.models.inventory import InventoryItem
from app.models.resource import WorldResourceNode
from app.services import resource_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeResourceDB:
    def __init__(self) -> None:
        self.nodes: list[WorldResourceNode] = []
        self.inventory: list[InventoryItem] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is WorldResourceNode:
            rows = [
                n
                for n in self.nodes
                if n.world_id == params.get("world_id_1")
                and n.region == params.get("region_1")
                and n.node_key == params.get("node_key_1")
            ]
            return _FakeScalarResult(rows)
        if entity is InventoryItem:
            rows = [
                i
                for i in self.inventory
                if i.character_id == params.get("character_id_1")
                and i.item_code == params.get("item_code_1")
            ]
            return _FakeScalarResult(rows)
        return _FakeScalarResult([])

    def add(self, obj) -> None:
        if isinstance(obj, WorldResourceNode):
            self.nodes.append(obj)
        elif isinstance(obj, InventoryItem):
            self.inventory.append(obj)

    async def commit(self) -> None:
        pass


def _make_char(world_id: uuid.UUID, name: str) -> Character:
    return Character(
        id=uuid.uuid4(),
        world_id=world_id,
        account_id=uuid.uuid4(),
        name=name,
        customization={},
        level=1,
        exp=0,
        stat_points=0,
        str=5,
        vit=5,
        agi=5,
        int_stat=5,
        luk=5,
        current_hp=170,
        personal_gold=100,
    )


@pytest.mark.asyncio
async def test_resource_respawn_utc_and_two_players_different_regions() -> None:
    """2 pemain kumpul resource di wilayah berbeda (Silverlake & Ironpeak) + validasi respawn_at UTC."""
    world_id = uuid.uuid4()
    p1 = _make_char(world_id, "Aoi")
    p2 = _make_char(world_id, "Ren")
    db = _FakeResourceDB()
    t0 = datetime(2026, 12, 19, 14, 0, 0, tzinfo=timezone.utc)

    # P1 memancing di Silverlake (respawn 5 menit)
    res_fish = await resource_service.harvest_resource_node(
        db, world_id, p1, "silverlake", "lake_1", "silverlake_fish_spot", now_utc=t0  # type: ignore[arg-type]
    )
    assert res_fish["item_code"] == "silver_fish"
    assert res_fish["quantity"] == 1

    # P2 menambang di Ironpeak (respawn 12 menit) secara independen
    res_ore = await resource_service.harvest_resource_node(
        db, world_id, p2, "ironpeak", "vein_1", "ironpeak_ore_vein", now_utc=t0  # type: ignore[arg-type]
    )
    assert res_ore["item_code"] == "iron_ore"
    assert res_ore["quantity"] == 2

    # 3 menit kemudian -> spot pancing masih respawn
    with pytest.raises(AppError) as err_cd:
        await resource_service.harvest_resource_node(
            db, world_id, p1, "silverlake", "lake_1", "silverlake_fish_spot", now_utc=t0 + timedelta(minutes=3)  # type: ignore[arg-type]
        )
    assert err_cd.value.code == "RESOURCE_RESPAWNING"

    # 6 menit kemudian -> spot pancing tersedia lagi!
    res_fish_2 = await resource_service.harvest_resource_node(
        db, world_id, p1, "silverlake", "lake_1", "silverlake_fish_spot", now_utc=t0 + timedelta(minutes=6)  # type: ignore[arg-type]
    )
    assert res_fish_2["status"] == "ok"
