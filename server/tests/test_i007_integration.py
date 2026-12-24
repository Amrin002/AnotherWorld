"""Integration & unit tests untuk I-007A/B/C/D:
- Character Appearance sync & validasi (I-007A)
- Dynamic Shop Catalog & transaksi tervalidasi server (I-007B)
- Dynamic Crafting Catalog & sinkronisasi inventory co-op (I-007C)
- Pengujian 2 pemain, reconnect, dan konsistensi katalog offline/server (I-007D)
"""

from datetime import datetime, timezone
import uuid
from unittest.mock import AsyncMock
import pytest
from pydantic import ValidationError

from app.api.worlds_schemas import CharacterCustomization
from app.core.errors import AppError
from app.game_server.room_manager import PlayerSession, WorldRoom
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.inventory import InventoryItem, SharedStorageItem
from app.models.world import World
from app.services import crafting_service, economy_service, inventory_service


class _FakeResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None

    def scalars(self):
        return self

    def all(self):
        return list(self._rows)


class _FakeCoopDB:
    """In-memory DB ringan yang mendukung inventory pribadi, shared storage, dan audit transaksi."""

    def __init__(self) -> None:
        self.personal: list[InventoryItem] = []
        self.shared: list[SharedStorageItem] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        entity = stmt.column_descriptions[0]["entity"]
        params = stmt.compile().params

        if entity is InventoryItem:
            char_id = params.get("character_id_1")
            item_code = params.get("item_code_1")
            rows = [
                r
                for r in self.personal
                if (char_id is None or r.character_id == char_id)
                and (item_code is None or r.item_code == item_code)
            ]
            return _FakeResult(rows)

        if entity is SharedStorageItem:
            world_id = params.get("world_id_1")
            item_code = params.get("item_code_1")
            rows = [
                r
                for r in self.shared
                if (world_id is None or r.world_id == world_id)
                and (item_code is None or r.item_code == item_code)
            ]
            return _FakeResult(rows)

        return _FakeResult([])

    def add(self, obj) -> None:
        if isinstance(obj, InventoryItem):
            self.personal.append(obj)
        elif isinstance(obj, SharedStorageItem):
            self.shared.append(obj)
        elif isinstance(obj, CurrencyTransaction):
            self.transactions.append(obj)

    async def delete(self, obj) -> None:
        if isinstance(obj, InventoryItem) and obj in self.personal:
            self.personal.remove(obj)
        elif isinstance(obj, SharedStorageItem) and obj in self.shared:
            self.shared.remove(obj)

    async def commit(self) -> None:
        pass


def _make_world_and_pair() -> tuple[World, Character, Character]:
    world = World(
        id=uuid.uuid4(),
        name="Greenvale Co-op",
        invite_code="AW-7007",
        household_gold=120,
    )
    p1 = Character(
        id=uuid.uuid4(),
        world_id=world.id,
        account_id=uuid.uuid4(),
        name="Aoi",
        customization={
            "gender": "neutral",
            "skin": "fair",
            "hair_style": "short",
            "hair_color": "#4a3222",
            "outfit": "tunic_green",
        },
        level=2,
        exp=40,
        stat_points=0,
        str=6,
        vit=5,
        agi=6,
        int_stat=5,
        luk=5,
        current_hp=180,
        personal_gold=200,
    )
    p2 = Character(
        id=uuid.uuid4(),
        world_id=world.id,
        account_id=uuid.uuid4(),
        name="Ren",
        customization={
            "gender": "neutral",
            "skin": "fair",
            "hair_style": "long",
            "hair_color": "#2f6f9f",
            "outfit": "robe_purple",
        },
        level=2,
        exp=25,
        stat_points=0,
        str=5,
        vit=6,
        agi=5,
        int_stat=7,
        luk=5,
        current_hp=190,
        personal_gold=150,
    )
    return world, p1, p2


# ── I-007A: Character Appearance Validation & Co-op Sync ─────────────────────


def test_character_customization_validates_hex_hair_and_outfit_allowlist() -> None:
    """Validasi skema kustomisasi menerima warna hex valid & outfit resmi, menolak input tidak valid."""
    valid = CharacterCustomization(
        gender="neutral",
        skin="fair",
        hair_style="short",
        hair_color="#D6A34A",
        outfit="tunic_red",
    )
    assert valid.hair_color == "#d6a34a"
    assert valid.outfit == "tunic_red"

    with pytest.raises(ValidationError):
        CharacterCustomization(hair_color="not-a-hex", outfit="tunic_green")

    with pytest.raises(ValidationError):
        CharacterCustomization(hair_color="#4a3222", outfit="dragon_armor_hacked")


@pytest.mark.asyncio
async def test_two_player_appearance_broadcast_and_public_snapshot() -> None:
    """Perubahan tampilan Pemain 1 tersinkron ke PlayerSession dan diterima Pemain 2 secara real-time."""
    world, p1, p2 = _make_world_and_pair()
    room = WorldRoom(world.id)
    ws1 = AsyncMock()
    ws2 = AsyncMock()

    s1 = PlayerSession(
        account_id=p1.account_id,
        character_id=p1.id,
        name=p1.name,
        region="greenvale_village",
        x=240.0,
        y=160.0,
        websocket=ws1,
        customization=dict(p1.customization),
        equipped_weapon="wooden_sword",
    )
    s2 = PlayerSession(
        account_id=p2.account_id,
        character_id=p2.id,
        name=p2.name,
        region="greenvale_village",
        x=280.0,
        y=160.0,
        websocket=ws2,
        customization=dict(p2.customization),
        equipped_weapon="",
    )
    await room.add_session(s1)
    await room.add_session(s2)

    # Pemain 1 mengganti warna rambut & pakaian
    new_custom = CharacterCustomization(
        hair_color="#c44545",
        outfit="tunic_blue",
    ).model_dump()
    s1.customization = new_custom

    await room.broadcast(
        {
            "type": "partner_appearance_updated",
            "payload": {
                "character_id": str(p1.id),
                "name": p1.name,
                "customization": new_custom,
                "equipped_weapon": s1.equipped_weapon,
            },
        },
        exclude_account_id=p1.account_id,
    )

    ws1.send_json.assert_not_awaited()
    ws2.send_json.assert_awaited_once()
    sent = ws2.send_json.call_args.args[0]
    assert sent["type"] == "partner_appearance_updated"
    assert sent["payload"]["customization"]["hair_color"] == "#c44545"
    assert sent["payload"]["customization"]["outfit"] == "tunic_blue"

    # Snapshot publik saat pindah wilayah / join juga membawa kustomisasi terbaru
    pub = s1.to_public_dict()
    assert pub["customization"]["hair_color"] == "#c44545"
    assert pub["customization"]["outfit"] == "tunic_blue"
    assert pub["equipped_weapon"] == "wooden_sword"


# ── I-007B: Dynamic Shop Catalog & Authoritative Transactions ────────────────


@pytest.mark.asyncio
async def test_dynamic_shop_catalog_and_server_validated_purchase() -> None:
    """Katalog toko diambil dinamis dari items.json; item non-toko ditolak & saldo divalidasi server."""
    catalog = economy_service.get_shop_catalog()
    buy_items = catalog["buy_items"]
    assert len(buy_items) >= 5
    codes = [entry["code"] for entry in buy_items]
    assert "turnip_seed" in codes
    assert "health_potion_s" in codes
    assert "wooden_sword" in codes
    # Bahan gathering / makanan hasil craft (buy_price=0) tidak boleh muncul di etalase beli
    assert "oak_wood" not in codes
    assert "turnip_soup" not in codes
    assert all(int(entry["buy_price"]) > 0 for entry in buy_items)

    world, p1, _ = _make_world_and_pair()
    db = _FakeCoopDB()

    # Membeli item non-toko harus ditolak server
    with pytest.raises(AppError) as err_not_sale:
        await economy_service.buy_item(db, world, p1, "oak_wood", 1)  # type: ignore[arg-type]
    assert err_not_sale.value.code == "ITEM_NOT_FOR_SALE"

    # Membeli item berdasarkan harga katalog server (bukan harga klien)
    sword_entry = next(e for e in buy_items if e["code"] == "wooden_sword")
    buy_res = await economy_service.buy_item(db, world, p1, "wooden_sword", 1)  # type: ignore[arg-type]
    assert buy_res["total_cost"] == sword_entry["buy_price"]
    assert p1.personal_gold == 200 - sword_entry["buy_price"]
    assert any(i.item_code == "wooden_sword" and i.quantity == 1 for i in db.personal)


# ── I-007C: Dynamic Crafting Catalog & Co-op Inventory Sync ──────────────────


@pytest.mark.asyncio
async def test_dynamic_crafting_catalog_and_coop_shared_storage_consumption() -> None:
    """Katalog resep menampilkan ketersediaan Personal + Shared secara dinamis dan hasil craft tervalidasi."""
    world, p1, p2 = _make_world_and_pair()
    db = _FakeCoopDB()
    now = datetime.now(timezone.utc)

    # P1 punya 1 turnip di tas pribadi; P2 menyimpan 2 turnip & 1 wild_herb_leaf di Shared Storage
    db.personal.append(
        InventoryItem(id=uuid.uuid4(), character_id=p1.id, item_code="turnip", quantity=1, updated_at=now)
    )
    db.shared.append(
        SharedStorageItem(id=uuid.uuid4(), world_id=world.id, item_code="turnip", quantity=2, updated_at=now)
    )
    db.shared.append(
        SharedStorageItem(id=uuid.uuid4(), world_id=world.id, item_code="wild_herb_leaf", quantity=1, updated_at=now)
    )

    before = await crafting_service.list_recipes_with_availability(db, world.id, p1)  # type: ignore[arg-type]
    soup = before["recipes"]["turnip_soup"]
    assert soup["can_craft"] is True
    turnip_ing = next(i for i in soup["ingredients"] if i["item_code"] == "turnip")
    assert turnip_ing["available_personal"] == 1
    assert turnip_ing["available_shared"] == 2
    assert turnip_ing["available_total"] == 3

    # P1 melakukan craft -> bahan dipakai atomik (personal dulu, lalu shared)
    craft_res = await crafting_service.craft_recipe(db, world.id, p1, "turnip_soup")  # type: ignore[arg-type]
    assert craft_res["status"] == "ok"
    assert craft_res["output_item_code"] == "turnip_soup"
    assert any(i.item_code == "turnip_soup" and i.quantity == 1 for i in db.personal)

    # Setelah craft, P2 mengecek katalog resep: bahan shared tersisa 1 turnip, 0 wild_herb_leaf -> can_craft False
    after_p2 = await crafting_service.list_recipes_with_availability(db, world.id, p2)  # type: ignore[arg-type]
    soup_p2 = after_p2["recipes"]["turnip_soup"]
    assert soup_p2["can_craft"] is False
    assert after_p2["shared_storage"] == [{"item_code": "turnip", "quantity": 1}]


# ── I-007D: Reconnect & Master Config Consistency (Offline/Online Parity) ────


@pytest.mark.asyncio
async def test_reconnect_preserves_updated_appearance_and_notifies_partner() -> None:
    """Saat pemain reconnect, socket lama ditutup dan tampilan terbaru tetap muncul pada snapshot room."""
    world, p1, p2 = _make_world_and_pair()
    room = WorldRoom(world.id)
    old_ws1 = AsyncMock()
    new_ws1 = AsyncMock()
    ws2 = AsyncMock()

    await room.add_session(
        PlayerSession(
            account_id=p1.account_id,
            character_id=p1.id,
            name=p1.name,
            region="whispering_forest",
            x=100.0,
            y=90.0,
            websocket=old_ws1,
            customization=dict(p1.customization),
            equipped_weapon="wooden_sword",
        )
    )
    await room.add_session(
        PlayerSession(
            account_id=p2.account_id,
            character_id=p2.id,
            name=p2.name,
            region="whispering_forest",
            x=130.0,
            y=90.0,
            websocket=ws2,
            customization=dict(p2.customization),
            equipped_weapon="",
        )
    )

    # P1 reconnect membawa kustomisasi terbaru yang tersimpan di DB
    updated_custom = {
        "gender": "neutral",
        "skin": "fair",
        "hair_style": "short",
        "hair_color": "#d6a34a",
        "outfit": "robe_purple",
    }
    await room.add_session(
        PlayerSession(
            account_id=p1.account_id,
            character_id=p1.id,
            name=p1.name,
            region="whispering_forest",
            x=100.0,
            y=90.0,
            websocket=new_ws1,
            customization=updated_custom,
            equipped_weapon="iron_blade",
        )
    )

    old_ws1.close.assert_awaited_once()
    peers_seen_by_p2 = room.list_other_sessions(p2.account_id)
    assert len(peers_seen_by_p2) == 1
    assert peers_seen_by_p2[0]["customization"]["hair_color"] == "#d6a34a"
    assert peers_seen_by_p2[0]["customization"]["outfit"] == "robe_purple"
    assert peers_seen_by_p2[0]["equipped_weapon"] == "iron_blade"


def test_master_items_and_recipes_catalog_integrity() -> None:
    """Semua bahan & output resep di recipes.json terdaftar di items.json untuk konsistensi online/offline."""
    items_map = inventory_service.load_items_catalog().get("items", {})
    recipes = crafting_service.load_recipes_catalog().get("recipes", {})
    assert len(recipes) >= 3

    for code, recipe in recipes.items():
        output_code = recipe["output_item_code"]
        assert output_code in items_map, f"Output resep {code} tidak ada di items.json: {output_code}"
        for ing in recipe["ingredients"]:
            ing_code = ing["item_code"]
            assert ing_code in items_map, f"Bahan resep {code} tidak ada di items.json: {ing_code}"
