"""Unit test untuk Animal Raising (UTC offline) & Housing/Farm Upgrades (Tiket T-015)."""

from datetime import datetime, timedelta, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.housing import WorldAnimal
from app.models.inventory import InventoryItem
from app.models.world import World
from app.services import housing_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeHousingDB:
    def __init__(self) -> None:
        self.animals: list[WorldAnimal] = []
        self.inventory: list[InventoryItem] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is WorldAnimal:
            rows = [
                a
                for a in self.animals
                if a.id == params.get("id_1") and a.world_id == params.get("world_id_1")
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
        if isinstance(obj, WorldAnimal):
            if obj.id is None:
                obj.id = uuid.uuid4()
            self.animals.append(obj)
        elif isinstance(obj, InventoryItem):
            self.inventory.append(obj)
        elif isinstance(obj, CurrencyTransaction):
            self.transactions.append(obj)

    async def commit(self) -> None:
        pass


@pytest.mark.asyncio
async def test_animal_offline_production_utc_and_house_upgrade() -> None:
    """Ayam menghasilkan telur otomatis setelah 30 menit UTC offline; upgrade rumah memotong Household Gold."""
    world = World(id=uuid.uuid4(), name="Greenvale", invite_code="AW-9999", household_gold=400, house_level=1, farm_level=1)
    char = Character(
        id=uuid.uuid4(),
        world_id=world.id,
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
    db = _FakeHousingDB()
    t0 = datetime(2026, 12, 19, 15, 0, 0, tzinfo=timezone.utc)

    bought = await housing_service.buy_animal(db, world, char, "chicken", "Koko", now_utc=t0)  # type: ignore[arg-type]
    assert world.household_gold == 300
    animal_id = uuid.UUID(bought["animal_id"])

    # 10 menit kemudian -> belum siap
    with pytest.raises(AppError) as err_early:
        await housing_service.collect_animal_product(db, world.id, char, animal_id, now_utc=t0 + timedelta(minutes=10))  # type: ignore[arg-type]
    assert err_early.value.code == "PRODUCT_NOT_READY"

    # 35 menit kemudian (offline) -> telur siap diambil!
    collected = await housing_service.collect_animal_product(db, world.id, char, animal_id, now_utc=t0 + timedelta(minutes=35))  # type: ignore[arg-type]
    assert collected["product_item_code"] == "egg"
    assert db.inventory[0].item_code == "egg"

    # Upgrade rumah Lv.1 -> Lv.2 (biaya 200 Household Gold)
    upgraded = await housing_service.upgrade_house_or_farm(db, world, char, "house")  # type: ignore[arg-type]
    assert upgraded["new_level"] == 2
    assert world.household_gold == 100
    assert len(db.transactions) == 2
