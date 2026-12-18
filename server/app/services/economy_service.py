"""Layanan Ekonomi Hybrid (Personal Gold & Household Gold) + Audit Log (Tiket T-012)."""

from datetime import datetime, timezone
from typing import Any
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.inventory import InventoryItem
from app.models.world import World
from app.services import inventory_service


async def buy_item(
    db: AsyncSession,
    world: World,
    character: Character,
    item_code: str,
    quantity: int,
    use_household_gold: bool = False,
) -> dict[str, Any]:
    """Membeli item dari NPC Toko (harga 100% dari server/config/items.json) + audit log."""
    if quantity <= 0:
        raise AppError(status_code=400, code="INVALID_QUANTITY", message="Jumlah pembelian harus lebih dari 0.")

    item_def = inventory_service.get_item_definition(item_code)
    unit_price = int(item_def.get("buy_price", 0))
    if unit_price <= 0:
        raise AppError(status_code=400, code="ITEM_NOT_FOR_SALE", message="Item ini tidak dijual di toko.")

    total_cost = unit_price * quantity
    now = datetime.now(timezone.utc)

    if use_household_gold:
        if world.household_gold < total_cost:
            raise AppError(
                status_code=400,
                code="INSUFFICIENT_GOLD",
                message="Saldo Household Gold tidak mencukupi.",
            )
        world.household_gold -= total_cost
        wallet_type = "household"
        balance_after = world.household_gold
    else:
        if character.personal_gold < total_cost:
            raise AppError(
                status_code=400,
                code="INSUFFICIENT_GOLD",
                message="Saldo Personal Gold tidak mencukupi.",
            )
        character.personal_gold -= total_cost
        wallet_type = "personal"
        balance_after = character.personal_gold

    await inventory_service._add_to_personal_inventory(db, character.id, item_code, quantity, now)
    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type=wallet_type,
            delta_gold=-total_cost,
            balance_after=balance_after,
            reason="shop_buy",
            reference_code=item_code,
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "item_code": item_code,
        "quantity": quantity,
        "total_cost": total_cost,
        "personal_gold": character.personal_gold,
        "household_gold": world.household_gold,
    }


async def sell_item(
    db: AsyncSession,
    world: World,
    character: Character,
    item_code: str,
    quantity: int,
) -> dict[str, Any]:
    """Menjual item: hasil tani bersama masuk Household Gold, loot pribadi masuk Personal Gold."""
    if quantity <= 0:
        raise AppError(status_code=400, code="INVALID_QUANTITY", message="Jumlah penjualan harus lebih dari 0.")

    item_def = inventory_service.get_item_definition(item_code)
    unit_price = int(item_def.get("sell_price", 0))
    if unit_price <= 0:
        raise AppError(status_code=400, code="ITEM_NOT_SELLABLE", message="Item ini tidak bisa dijual.")

    inv_res = await db.execute(
        select(InventoryItem)
        .where(
            InventoryItem.character_id == character.id,
            InventoryItem.item_code == item_code,
        )
        .with_for_update()
    )
    inv_row = inv_res.scalar_one_or_none()
    if inv_row is None or inv_row.quantity < quantity:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_ITEM",
            message="Jumlah item di Personal Inventory tidak mencukupi.",
        )

    now = datetime.now(timezone.utc)
    inv_row.quantity -= quantity
    inv_row.updated_at = now
    if inv_row.quantity == 0:
        await db.delete(inv_row)

    total_earned = unit_price * quantity
    is_shared_crop = bool(item_def.get("is_shared_farm_product", False))

    if is_shared_crop:
        world.household_gold += total_earned
        wallet_type = "household"
        balance_after = world.household_gold
    else:
        character.personal_gold += total_earned
        wallet_type = "personal"
        balance_after = character.personal_gold

    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type=wallet_type,
            delta_gold=total_earned,
            balance_after=balance_after,
            reason="shop_sell",
            reference_code=item_code,
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "item_code": item_code,
        "quantity": quantity,
        "total_earned": total_earned,
        "wallet_type": wallet_type,
        "personal_gold": character.personal_gold,
        "household_gold": world.household_gold,
    }


async def donate_to_household(
    db: AsyncSession,
    world: World,
    character: Character,
    amount: int,
) -> dict[str, Any]:
    """Menyumbang Personal Gold -> Household Gold secara atomik dengan 2 catatan audit log."""
    if amount <= 0:
        raise AppError(status_code=400, code="INVALID_AMOUNT", message="Jumlah sumbangan harus lebih dari 0.")
    if character.personal_gold < amount:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_GOLD",
            message="Saldo Personal Gold tidak mencukupi untuk disumbangkan.",
        )

    now = datetime.now(timezone.utc)
    character.personal_gold -= amount
    world.household_gold += amount

    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="personal",
            delta_gold=-amount,
            balance_after=character.personal_gold,
            reason="donate_to_household",
            created_at=now,
        )
    )
    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="household",
            delta_gold=amount,
            balance_after=world.household_gold,
            reason="donate_to_household",
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "donated": amount,
        "personal_gold": character.personal_gold,
        "household_gold": world.household_gold,
    }
