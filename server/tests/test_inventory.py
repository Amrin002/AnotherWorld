"""Unit test untuk Personal Inventory, Shared Storage (anti-duplikasi konkurensi), dan Equipment (Tiket T-008)."""

import asyncio
from datetime import datetime, timezone
import uuid
import pytest
from httpx import ASGITransport, AsyncClient

from app.core.errors import AppError
from app.main import app
from app.models.character import Character
from app.models.inventory import CharacterEquipment, InventoryItem, SharedStorageItem
from app.services import inventory_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None

    def scalars(self):
        return self

    def all(self):
        return list(self._rows)


class _InMemoryRowLockDB:
    """Simulasi AsyncSession dengan row-level lock (`SELECT ... FOR UPDATE`) untuk uji konkurensi."""

    def __init__(self) -> None:
        self.inventory: list[InventoryItem] = []
        self.shared: list[SharedStorageItem] = []
        self.equipment: list[CharacterEquipment] = []
        self._row_lock = asyncio.Lock()
        self._locked_in_tx = False

    async def execute(self, stmt):
        # Jika query memakai FOR UPDATE, akuisisi lock transaksi seperti PostgreSQL
        if getattr(stmt, "_for_update_arg", None) is not None and not self._locked_in_tx:
            await self._row_lock.acquire()
            self._locked_in_tx = True

        # Simulasikan sedikit jeda I/O async agar dua coroutine benar-benar beradu
        await asyncio.sleep(0.01)

        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params

        if entity is SharedStorageItem:
            rows = [
                r
                for r in self.shared
                if (not params.get("world_id_1") or r.world_id == params.get("world_id_1"))
                and (not params.get("item_code_1") or r.item_code == params.get("item_code_1"))
            ]
            return _FakeScalarResult(rows)

        if entity is InventoryItem:
            rows = [
                r
                for r in self.inventory
                if (not params.get("character_id_1") or r.character_id == params.get("character_id_1"))
                and (not params.get("item_code_1") or r.item_code == params.get("item_code_1"))
            ]
            return _FakeScalarResult(rows)

        if entity is CharacterEquipment:
            rows = [
                r
                for r in self.equipment
                if (not params.get("character_id_1") or r.character_id == params.get("character_id_1"))
                and (not params.get("slot_1") or r.slot == params.get("slot_1"))
            ]
            return _FakeScalarResult(rows)

        return _FakeScalarResult([])

    def add(self, obj) -> None:
        if isinstance(obj, InventoryItem):
            self.inventory.append(obj)
        elif isinstance(obj, SharedStorageItem):
            self.shared.append(obj)
        elif isinstance(obj, CharacterEquipment):
            self.equipment.append(obj)

    async def delete(self, obj) -> None:
        if isinstance(obj, InventoryItem) and obj in self.inventory:
            self.inventory.remove(obj)
        elif isinstance(obj, SharedStorageItem) and obj in self.shared:
            self.shared.remove(obj)
        elif isinstance(obj, CharacterEquipment) and obj in self.equipment:
            self.equipment.remove(obj)

    async def commit(self) -> None:
        if self._locked_in_tx:
            self._locked_in_tx = False
            self._row_lock.release()

    def release_if_locked(self) -> None:
        if self._locked_in_tx:
            self._locked_in_tx = False
            self._row_lock.release()


class _SessionView:
    """Tiap request punya state transaksi sendiri namun berbagi tabel & lock yang sama."""

    def __init__(self, store: _InMemoryRowLockDB) -> None:
        self._store = store
        self._holds_lock = False

    async def execute(self, stmt):
        if getattr(stmt, "_for_update_arg", None) is not None and not self._holds_lock:
            await self._store._row_lock.acquire()
            self._holds_lock = True
        await asyncio.sleep(0.01)
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params
        if entity is SharedStorageItem:
            rows = [
                r
                for r in self._store.shared
                if (not params.get("world_id_1") or r.world_id == params.get("world_id_1"))
                and (not params.get("item_code_1") or r.item_code == params.get("item_code_1"))
            ]
            return _FakeScalarResult(rows)
        if entity is InventoryItem:
            rows = [
                r
                for r in self._store.inventory
                if (not params.get("character_id_1") or r.character_id == params.get("character_id_1"))
                and (not params.get("item_code_1") or r.item_code == params.get("item_code_1"))
            ]
            return _FakeScalarResult(rows)
        if entity is CharacterEquipment:
            rows = [
                r
                for r in self._store.equipment
                if (not params.get("character_id_1") or r.character_id == params.get("character_id_1"))
                and (not params.get("slot_1") or r.slot == params.get("slot_1"))
            ]
            return _FakeScalarResult(rows)
        return _FakeScalarResult([])

    def add(self, obj) -> None:
        self._store.add(obj)

    async def delete(self, obj) -> None:
        await self._store.delete(obj)

    async def commit(self) -> None:
        if self._holds_lock:
            self._holds_lock = False
            self._store._row_lock.release()

    def rollback_lock(self) -> None:
        if self._holds_lock:
            self._holds_lock = False
            self._store._row_lock.release()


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
async def test_master_config_endpoint_returns_five_rarities() -> None:
    """Endpoint /api/v1/config/master mengembalikan katalog item 5 rarity, crops, dan formulas."""
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        response = await client.get("/api/v1/config/master")

    assert response.status_code == 200
    body = response.json()
    assert len(body["items"]["rarities"]) == 5
    assert "health_potion_s" in body["items"]["items"]
    assert "wooden_sword" in body["items"]["items"]


@pytest.mark.asyncio
async def test_concurrent_shared_storage_take_prevents_duplication() -> None:
    """2 pemain mengambil 1 item terakhir bersamaan via asyncio.gather -> tepat 1 berhasil, 1 ditolak."""
    world_id = uuid.uuid4()
    char1 = _make_char(world_id, "Aoi")
    char2 = _make_char(world_id, "Ren")

    store = _InMemoryRowLockDB()
    store.shared.append(
        SharedStorageItem(
            id=uuid.uuid4(),
            world_id=world_id,
            item_code="health_potion_s",
            quantity=1,
            updated_at=datetime.now(timezone.utc),
        )
    )

    async def attempt_take(char: Character):
        session = _SessionView(store)
        try:
            return await inventory_service.transfer_storage_item(
                db=session,  # type: ignore[arg-type]
                world_id=world_id,
                character=char,
                direction="shared_to_personal",
                item_code="health_potion_s",
                quantity=1,
            )
        except AppError as exc:
            session.rollback_lock()
            return exc

    res1, res2 = await asyncio.gather(attempt_take(char1), attempt_take(char2))
    results = [res1, res2]
    successes = [r for r in results if isinstance(r, dict) and r.get("status") == "ok"]
    failures = [r for r in results if isinstance(r, AppError)]

    assert len(successes) == 1
    assert len(failures) == 1
    assert failures[0].code == "INSUFFICIENT_SHARED_ITEM"
    assert len(store.shared) == 0
    assert sum(i.quantity for i in store.inventory if i.item_code == "health_potion_s") == 1


@pytest.mark.asyncio
async def test_equip_weapon_and_armor_updates_derived_stats() -> None:
    """Memasang wooden_sword (+8 ATK) & leather_tunic (+6 DEF) langsung memperbarui statistik turunan."""
    world_id = uuid.uuid4()
    char = _make_char(world_id, "Aoi")
    store = _InMemoryRowLockDB()
    now = datetime.now(timezone.utc)
    store.inventory.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="wooden_sword", quantity=1, updated_at=now)
    )
    store.inventory.append(
        InventoryItem(id=uuid.uuid4(), character_id=char.id, item_code="leather_tunic", quantity=1, updated_at=now)
    )

    res_w = await inventory_service.equip_or_unequip_item(
        db=store,  # type: ignore[arg-type]
        character=char,
        slot="weapon",
        item_code="wooden_sword",
    )
    assert res_w["equipment"]["weapon"] == "wooden_sword"
    # Base physical_atk (str=5): 10 + int(5*2.5) = 22; +8 wooden_sword = 30
    assert res_w["derived"]["physical_atk"] == 30

    res_a = await inventory_service.equip_or_unequip_item(
        db=store,  # type: ignore[arg-type]
        character=char,
        slot="armor",
        item_code="leather_tunic",
    )
    assert res_a["equipment"]["armor"] == "leather_tunic"
    # Base defense (vit=5): 5 + int(5*1.5) = 12; +6 leather_tunic = 18
    assert res_a["derived"]["defense"] == 18
    assert len(store.inventory) == 0
