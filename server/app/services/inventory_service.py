"""Layanan Personal Inventory, Shared Storage (anti-duplikasi FOR UPDATE), dan Equipment (Tiket T-008)."""

from datetime import datetime, timezone
from functools import lru_cache
import json
from pathlib import Path
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.character import Character
from app.models.inventory import CharacterEquipment, InventoryItem, SharedStorageItem
from app.services import stats_service

ITEMS_PATH = Path(__file__).resolve().parents[2] / "config" / "items.json"
CROPS_PATH = Path(__file__).resolve().parents[2] / "config" / "crops.json"


@lru_cache(maxsize=1)
def load_items_catalog() -> dict[str, Any]:
    """Membaca dan meng-cache kamus item dari server/config/items.json."""
    with ITEMS_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


@lru_cache(maxsize=1)
def load_master_config() -> dict[str, Any]:
    """Menggabungkan konfigurasi statis items, crops, dan formulas untuk endpoint /config/master."""
    with CROPS_PATH.open("r", encoding="utf-8") as file:
        crops = json.load(file)
    return {
        "items": load_items_catalog(),
        "crops": crops,
        "formulas": stats_service.load_formulas(),
    }


def get_item_definition(item_code: str) -> dict[str, Any]:
    """Mengambil definisi item dari items.json atau melempar AppError jika tidak valid."""
    items = load_items_catalog().get("items", {})
    item_def = items.get(item_code)
    if not item_def:
        raise AppError(
            status_code=400,
            code="UNKNOWN_ITEM",
            message=f"Item '{item_code}' tidak terdaftar di katalog server.",
        )
    return item_def


async def list_personal_inventory(
    db: AsyncSession, character_id: uuid.UUID
) -> list[dict[str, Any]]:
    result = await db.execute(
        select(InventoryItem)
        .where(InventoryItem.character_id == character_id)
        .order_by(InventoryItem.item_code)
    )
    rows = result.scalars().all()
    return [{"item_code": r.item_code, "quantity": r.quantity} for r in rows]


async def list_shared_storage(
    db: AsyncSession, world_id: uuid.UUID
) -> list[dict[str, Any]]:
    result = await db.execute(
        select(SharedStorageItem)
        .where(SharedStorageItem.world_id == world_id)
        .order_by(SharedStorageItem.item_code)
    )
    rows = result.scalars().all()
    return [{"item_code": r.item_code, "quantity": r.quantity} for r in rows]


async def list_equipment(
    db: AsyncSession, character_id: uuid.UUID
) -> dict[str, str | None]:
    result = await db.execute(
        select(CharacterEquipment).where(CharacterEquipment.character_id == character_id)
    )
    rows = result.scalars().all()
    equipped: dict[str, str | None] = {"weapon": None, "armor": None}
    for row in rows:
        equipped[row.slot] = row.item_code
    return equipped


async def get_equipment_bonuses(
    db: AsyncSession, character_id: uuid.UUID
) -> dict[str, int]:
    """Menghitung total bonus ATK/MATK/DEF dari equipment yang sedang dipasang."""
    equipped = await list_equipment(db, character_id)
    bonuses = {"weapon_atk": 0, "weapon_matk": 0, "armor_def": 0}
    items = load_items_catalog().get("items", {})

    weapon_code = equipped.get("weapon")
    if weapon_code and weapon_code in items:
        bonuses["weapon_atk"] += int(items[weapon_code].get("bonus_atk", 0))
        bonuses["weapon_matk"] += int(items[weapon_code].get("bonus_matk", 0))

    armor_code = equipped.get("armor")
    if armor_code and armor_code in items:
        bonuses["armor_def"] += int(items[armor_code].get("bonus_def", 0))

    return bonuses


async def transfer_storage_item(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    direction: str,
    item_code: str,
    quantity: int,
) -> dict[str, Any]:
    """Memindahkan item Personal <-> Shared Storage secara atomik dengan SELECT ... FOR UPDATE."""
    if direction not in ("personal_to_shared", "shared_to_personal"):
        raise AppError(
            status_code=400,
            code="INVALID_TRANSFER_DIRECTION",
            message="Arah transfer harus 'personal_to_shared' atau 'shared_to_personal'.",
        )
    if quantity <= 0:
        raise AppError(
            status_code=400,
            code="INVALID_QUANTITY",
            message="Jumlah item yang dipindahkan harus lebih dari 0.",
        )

    get_item_definition(item_code)
    now = datetime.now(timezone.utc)

    if direction == "personal_to_shared":
        src_res = await db.execute(
            select(InventoryItem)
            .where(
                InventoryItem.character_id == character.id,
                InventoryItem.item_code == item_code,
            )
            .with_for_update()
        )
        src_row = src_res.scalar_one_or_none()
        if src_row is None or src_row.quantity < quantity:
            raise AppError(
                status_code=400,
                code="INSUFFICIENT_ITEM",
                message="Jumlah item di Personal Inventory tidak mencukupi.",
            )

        src_row.quantity -= quantity
        src_row.updated_at = now
        if src_row.quantity == 0:
            await db.delete(src_row)

        dst_res = await db.execute(
            select(SharedStorageItem)
            .where(
                SharedStorageItem.world_id == world_id,
                SharedStorageItem.item_code == item_code,
            )
            .with_for_update()
        )
        dst_row = dst_res.scalar_one_or_none()
        if dst_row is None:
            db.add(
                SharedStorageItem(
                    world_id=world_id,
                    item_code=item_code,
                    quantity=quantity,
                    updated_at=now,
                )
            )
        else:
            dst_row.quantity += quantity
            dst_row.updated_at = now
    else:
        src_res = await db.execute(
            select(SharedStorageItem)
            .where(
                SharedStorageItem.world_id == world_id,
                SharedStorageItem.item_code == item_code,
            )
            .with_for_update()
        )
        src_row = src_res.scalar_one_or_none()
        if src_row is None or src_row.quantity < quantity:
            raise AppError(
                status_code=409,
                code="INSUFFICIENT_SHARED_ITEM",
                message="Item di Shared Storage tidak tersedia atau sudah diambil rekan.",
            )

        src_row.quantity -= quantity
        src_row.updated_at = now
        if src_row.quantity == 0:
            await db.delete(src_row)

        dst_res = await db.execute(
            select(InventoryItem)
            .where(
                InventoryItem.character_id == character.id,
                InventoryItem.item_code == item_code,
            )
            .with_for_update()
        )
        dst_row = dst_res.scalar_one_or_none()
        if dst_row is None:
            db.add(
                InventoryItem(
                    character_id=character.id,
                    item_code=item_code,
                    quantity=quantity,
                    updated_at=now,
                )
            )
        else:
            dst_row.quantity += quantity
            dst_row.updated_at = now

    await db.commit()
    return {
        "status": "ok",
        "personal_inventory": await list_personal_inventory(db, character.id),
        "shared_storage": await list_shared_storage(db, world_id),
    }


async def equip_or_unequip_item(
    db: AsyncSession,
    character: Character,
    slot: str,
    item_code: str | None,
) -> dict[str, Any]:
    """Memasang atau melepas equipment (weapon/armor) dan menghitung ulang statistik turunan."""
    if slot not in ("weapon", "armor"):
        raise AppError(
            status_code=400,
            code="INVALID_EQUIPMENT_SLOT",
            message="Slot equipment hanya mendukung 'weapon' atau 'armor'.",
        )

    now = datetime.now(timezone.utc)
    eq_res = await db.execute(
        select(CharacterEquipment)
        .where(
            CharacterEquipment.character_id == character.id,
            CharacterEquipment.slot == slot,
        )
        .with_for_update()
    )
    current_eq = eq_res.scalar_one_or_none()

    if item_code is None:
        if current_eq is not None:
            old_code = current_eq.item_code
            await db.delete(current_eq)
            await _add_to_personal_inventory(db, character.id, old_code, 1, now)
    else:
        item_def = get_item_definition(item_code)
        if item_def.get("slot") != slot:
            raise AppError(
                status_code=400,
                code="ITEM_SLOT_MISMATCH",
                message=f"Item '{item_code}' tidak bisa dipasang di slot '{slot}'.",
            )

        inv_res = await db.execute(
            select(InventoryItem)
            .where(
                InventoryItem.character_id == character.id,
                InventoryItem.item_code == item_code,
            )
            .with_for_update()
        )
        inv_row = inv_res.scalar_one_or_none()
        if inv_row is None or inv_row.quantity < 1:
            raise AppError(
                status_code=400,
                code="ITEM_NOT_IN_INVENTORY",
                message="Item tidak ditemukan di Personal Inventory.",
            )

        inv_row.quantity -= 1
        inv_row.updated_at = now
        if inv_row.quantity == 0:
            await db.delete(inv_row)

        if current_eq is not None:
            old_code = current_eq.item_code
            current_eq.item_code = item_code
            current_eq.equipped_at = now
            await _add_to_personal_inventory(db, character.id, old_code, 1, now)
        else:
            db.add(
                CharacterEquipment(
                    character_id=character.id,
                    slot=slot,
                    item_code=item_code,
                    equipped_at=now,
                )
            )

    await db.commit()
    equipment = await list_equipment(db, character.id)
    bonuses = await get_equipment_bonuses(db, character.id)
    derived = stats_service.compute_derived_stats(
        character,
        weapon_atk=bonuses["weapon_atk"],
        weapon_matk=bonuses["weapon_matk"],
        armor_def=bonuses["armor_def"],
    )
    return {
        "status": "ok",
        "equipment": equipment,
        "derived": derived,
        "personal_inventory": await list_personal_inventory(db, character.id),
    }


async def _add_to_personal_inventory(
    db: AsyncSession,
    character_id: uuid.UUID,
    item_code: str,
    quantity: int,
    now: datetime,
) -> None:
    inv_res = await db.execute(
        select(InventoryItem)
        .where(
            InventoryItem.character_id == character_id,
            InventoryItem.item_code == item_code,
        )
        .with_for_update()
    )
    row = inv_res.scalar_one_or_none()
    if row is None:
        db.add(
            InventoryItem(
                character_id=character_id,
                item_code=item_code,
                quantity=quantity,
                updated_at=now,
            )
        )
    else:
        row.quantity += quantity
        row.updated_at = now
