"""Unit test untuk Sistem Cooking & Crafting atomik (Tiket T-014)."""

from datetime import datetime, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.character import Character
from app.models.inventory import InventoryItem, SharedStorageItem
from app.services import crafting_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeCraftDB:
    def __init__(self) -> None:
        self.personal: list[InventoryItem] = []
        self.shared: list[SharedStorageItem] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is InventoryItem:
            rows = [
                r
                for r in self.personal
                if r.character_id == params.get("character_id_1")
                and r.item_code == params.get("item_code_1")
            ]
            return _FakeScalarResult(rows)
        if entity is SharedStorageItem:
            rows = [
                r
                for r in self.shared
                if r.world_id == params.get("world_id_1")
                and r.item_code == params.get("item_code_1")
            ]
            return _FakeScalarResult(rows)
        return _FakeScalarResult([])

    def add(self, obj) -> None:
        if isinstance(obj, InventoryItem):
            self.personal.append(obj)
        elif isinstance(obj, SharedStorageItem):
            self.shared.append(obj)

    async def delete(self, obj) -> None:
        if isinstance(obj, InventoryItem) and obj in self.personal:
            self.personal.remove(obj)
        elif isinstance(obj, SharedStorageItem) and obj in self.shared:
            self.shared.remove(obj)

    async def commit(self) -> None:
        pass


def _make_char(world_id: uuid.UUID) -> Character:
    return Character(
        id=uuid.uuid4(),
        world_id=world_id,
        account_id=uuid.uuid4(),
        name="Aoi",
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
async def test_craft_rejects_insufficient_ingredients() -> None:
    """Resep ditolak jika total bahan Personal + Shared kurang, tanpa mengurangi bahan apa pun."""
    world_id = uuid.uuid4()
    char = _make_char(world_id)
    db = _FakeCraftDB()
    now = datetime.now(timezone.utc)
    db.personal.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="turnip", quantity=1, updated_at=now)
    )

    with pytest.raises(AppError) as err:
        await crafting_service.craft_recipe(db, world_id, char, "turnip_soup")  # type: ignore[arg-type]
    assert err.value.code == "INSUFFICIENT_INGREDIENTS"
    assert db.personal[0].quantity == 1


@pytest.mark.asyncio
async def test_craft_combines_personal_and_shared_atomically() -> None:
    """Memasak turnip_soup memakai bahan gabungan Personal + Shared dan menambahkan hasil ke Personal."""
    world_id = uuid.uuid4()
    char = _make_char(world_id)
    db = _FakeCraftDB()
    now = datetime.now(timezone.utc)
    db.personal.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="turnip", quantity=1, updated_at=now)
    )
    db.shared.append(
        SharedStorageItem(id=uuid.uuid4(), world_id=world_id, item_code="turnip", quantity=2, updated_at=now)
    )
    db.shared.append(
        SharedStorageItem(id=uuid.uuid4(), world_id=world_id, item_code="wild_herb_leaf", quantity=1, updated_at=now)
    )

    res = await crafting_service.craft_recipe(db, world_id, char, "turnip_soup")  # type: ignore[arg-type]
    assert res["status"] == "ok"
    assert res["output_item_code"] == "turnip_soup"
    # turnip di personal habis, di shared tersisa 1; wild_herb_leaf habis; turnip_soup +1 di personal
    assert [i.item_code for i in db.personal] == ["turnip_soup"]
    assert db.personal[0].quantity == 1
    assert len(db.shared) == 1
    assert db.shared[0].item_code == "turnip"
    assert db.shared[0].quantity == 1
