"""Unit test untuk Ekonomi Hybrid (Personal/Household Gold) & Audit Log (Tiket T-012)."""

from datetime import datetime, timezone
import uuid
import pytest

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.inventory import InventoryItem
from app.models.world import World
from app.services import economy_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeEconomyDB:
    def __init__(self) -> None:
        self.inventory: list[InventoryItem] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        params = stmt.compile().params
        rows = [
            i
            for i in self.inventory
            if i.character_id == params.get("character_id_1")
            and i.item_code == params.get("item_code_1")
        ]
        return _FakeScalarResult(rows)

    def add(self, obj) -> None:
        if isinstance(obj, InventoryItem):
            self.inventory.append(obj)
        elif isinstance(obj, CurrencyTransaction):
            self.transactions.append(obj)

    async def delete(self, obj) -> None:
        if isinstance(obj, InventoryItem) and obj in self.inventory:
            self.inventory.remove(obj)

    async def commit(self) -> None:
        pass


def _make_world_and_char():
    world = World(
        id=uuid.uuid4(),
        name="Greenvale",
        invite_code="AW-1234",
        household_gold=50,
    )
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
    return world, char


@pytest.mark.asyncio
async def test_buy_item_rejects_insufficient_gold_and_logs_success() -> None:
    """Saldo kurang ditolak; pembelian sukses mengurangi gold & mencatat audit log."""
    world, char = _make_world_and_char()
    db = _FakeEconomyDB()

    with pytest.raises(AppError) as err:
        await economy_service.buy_item(db, world, char, "iron_blade", 1)  # type: ignore[arg-type]
    assert err.value.code == "INSUFFICIENT_GOLD"
    assert len(db.transactions) == 0

    res = await economy_service.buy_item(db, world, char, "health_potion_s", 2)  # type: ignore[arg-type]
    assert res["total_cost"] == 50
    assert char.personal_gold == 50
    assert len(db.transactions) == 1
    assert db.transactions[0].delta_gold == -50
    assert db.transactions[0].reason == "shop_buy"


@pytest.mark.asyncio
async def test_sell_shared_crop_vs_personal_loot() -> None:
    """Jual hasil tani bersama (turnip) masuk Household Gold; jual loot pribadi masuk Personal Gold."""
    world, char = _make_world_and_char()
    db = _FakeEconomyDB()
    now = datetime.now(timezone.utc)
    db.inventory.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="turnip", quantity=2, updated_at=now)
    )
    db.inventory.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="wooden_sword", quantity=1, updated_at=now)
    )

    res_crop = await economy_service.sell_item(db, world, char, "turnip", 2)  # type: ignore[arg-type]
    assert res_crop["wallet_type"] == "household"
    assert world.household_gold == 50 + 70  # 2 * 35

    res_loot = await economy_service.sell_item(db, world, char, "wooden_sword", 1)  # type: ignore[arg-type]
    assert res_loot["wallet_type"] == "personal"
    assert char.personal_gold == 100 + 25
    assert len(db.transactions) == 2


@pytest.mark.asyncio
async def test_donate_to_household_atomic_and_audited() -> None:
    """Sumbangan Personal -> Household Gold mencatat 2 baris audit log atomik."""
    world, char = _make_world_and_char()
    db = _FakeEconomyDB()

    res = await economy_service.donate_to_household(db, world, char, 40)  # type: ignore[arg-type]
    assert res["personal_gold"] == 60
    assert res["household_gold"] == 90
    assert len(db.transactions) == 2
    assert db.transactions[0].wallet_type == "personal"
    assert db.transactions[0].delta_gold == -40
    assert db.transactions[1].wallet_type == "household"
    assert db.transactions[1].delta_gold == 40
