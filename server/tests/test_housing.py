"""Unit test untuk Animal Raising (pakan, kondisi, UTC offline, anti-duplikasi) & Housing/Farm Upgrades (T-015 + I-005)."""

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


class _FakeScalarsView:
    def __init__(self, rows):
        self._rows = list(rows)

    def all(self):
        return list(self._rows)


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None

    def scalars(self):
        return _FakeScalarsView(self._rows)


class _FakeHousingDB:
    def __init__(self) -> None:
        self.animals: list[WorldAnimal] = []
        self.inventory: list[InventoryItem] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is WorldAnimal:
            if "id_1" in params:
                rows = [
                    a
                    for a in self.animals
                    if a.id == params.get("id_1") and a.world_id == params.get("world_id_1")
                ]
            else:
                rows = [a for a in self.animals if a.world_id == params.get("world_id_1")]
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


def _make_char(world_id: uuid.UUID, name: str = "Aoi") -> Character:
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
async def test_animal_offline_production_utc_and_house_upgrade() -> None:
    """Ayam menghasilkan telur otomatis setelah 30 menit UTC offline; upgrade rumah memotong Household Gold."""
    world = World(id=uuid.uuid4(), name="Greenvale", invite_code="AW-9999", household_gold=400, house_level=1, farm_level=1)
    char = _make_char(world.id, "Aoi")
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
    assert collected["quantity"] == 1
    assert db.inventory[0].item_code == "egg"

    # Upgrade rumah Lv.1 -> Lv.2 (biaya 200 Household Gold)
    upgraded = await housing_service.upgrade_house_or_farm(db, world, char, "house")  # type: ignore[arg-type]
    assert upgraded["new_level"] == 2
    assert upgraded["barn_capacity"] == 6
    assert world.household_gold == 100
    assert len(db.transactions) == 2


@pytest.mark.asyncio
async def test_coop_feed_offline_stack_anti_duplicate_and_barn_capacity() -> None:
    """Co-op 2 pemain: beri makan percepat produksi, klaim offline tidak terduplikasi, & kapasitas kandang mengikuti level rumah."""
    world = World(id=uuid.uuid4(), name="Greenvale", invite_code="AW-1234", household_gold=2000, house_level=1, farm_level=1)
    p1 = _make_char(world.id, "Aoi")
    p2 = _make_char(world.id, "Ren")
    db = _FakeHousingDB()
    t0 = datetime(2026, 12, 20, 8, 0, 0, tzinfo=timezone.utc)

    # Beli 4 ternak (batas Lv.1 = 4)
    cow = await housing_service.buy_animal(db, world, p1, "cow", "Momo", now_utc=t0)  # type: ignore[arg-type]
    await housing_service.buy_animal(db, world, p2, "sheep", "Bulu", now_utc=t0)  # type: ignore[arg-type]
    await housing_service.buy_animal(db, world, p1, "chicken", "Piko", now_utc=t0)  # type: ignore[arg-type]
    await housing_service.buy_animal(db, world, p2, "chicken", "Cici", now_utc=t0)  # type: ignore[arg-type]

    # Hewan ke-5 ditolak saat rumah masih Lv.1
    with pytest.raises(AppError) as err_full:
        await housing_service.buy_animal(db, world, p1, "chicken", "Ekstra", now_utc=t0)  # type: ignore[arg-type]
    assert err_full.value.code == "BARN_FULL"

    # Upgrade rumah ke Lv.2 membuka kapasitas 6 ternak & fasilitas Ranjang Istirahat
    up = await housing_service.upgrade_house_or_farm(db, world, p2, "house")  # type: ignore[arg-type]
    assert up["barn_capacity"] == 6
    assert any(f["code"] == "cozy_bed" for f in up["unlocked_facilities"])

    # Beri makan Sapi oleh Pemain 2 setelah 15 menit (dipercepat + kebahagiaan naik)
    cow_id = uuid.UUID(cow["animal_id"])
    fed = await housing_service.feed_animal(db, world.id, p2, cow_id, now_utc=t0 + timedelta(minutes=15))  # type: ignore[arg-type]
    assert fed["happiness"] == 90
    assert fed["accelerated_seconds"] > 0

    # Offline 4 jam kemudian -> akumulasi susu offline siap diklaim oleh Pemain 1
    t_offline = t0 + timedelta(hours=4)
    claim1 = await housing_service.collect_animal_product(db, world.id, p1, cow_id, now_utc=t_offline)  # type: ignore[arg-type]
    assert claim1["product_item_code"] == "milk"
    assert claim1["quantity"] >= 3

    # Pemain 2 mencoba klaim sapi yang sama di detik yang sama -> ditolak (anti-duplikasi!)
    with pytest.raises(AppError) as err_dup:
        await housing_service.collect_animal_product(db, world.id, p2, cow_id, now_utc=t_offline)  # type: ignore[arg-type]
    assert err_dup.value.code == "PRODUCT_NOT_READY"
