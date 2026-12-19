"""Layanan Animal Raising (produksi ternak UTC offline) & Housing/Farm Upgrades (Tiket T-015)."""

from datetime import datetime, timedelta, timezone
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.housing import HouseFurniture, WorldAnimal
from app.models.world import World
from app.services import inventory_service

ANIMAL_SPECIES_CONFIG: dict[str, dict[str, Any]] = {
    "chicken": {"name_id": "Ayam", "cost": 100, "product": "egg", "interval_minutes": 30},
    "cow": {"name_id": "Sapi", "cost": 250, "product": "milk", "interval_minutes": 60},
    "sheep": {"name_id": "Domba", "cost": 200, "product": "wool", "interval_minutes": 45},
}


async def buy_animal(
    db: AsyncSession,
    world: World,
    character: Character,
    species: str,
    name: str,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Membeli hewan ternak memakai Household Gold & menetapkan jadwal produksi UTC."""
    cfg = ANIMAL_SPECIES_CONFIG.get(species)
    if not cfg:
        raise AppError(status_code=400, code="UNKNOWN_SPECIES", message="Jenis hewan tidak dikenali.")

    cost = int(cfg["cost"])
    if world.household_gold < cost:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_HOUSEHOLD_GOLD",
            message="Kas Rumah (Household Gold) tidak mencukupi untuk membeli ternak.",
        )

    now = now_utc or datetime.now(timezone.utc)
    next_prod = now + timedelta(minutes=int(cfg["interval_minutes"]))
    world.household_gold -= cost

    animal = WorldAnimal(
        world_id=world.id,
        species=species,
        name=name.strip() or cfg["name_id"],
        next_product_at=next_prod,
        created_at=now,
    )
    db.add(animal)
    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="household",
            delta_gold=-cost,
            balance_after=world.household_gold,
            reason="buy_animal",
            reference_code=species,
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "animal_id": str(animal.id),
        "species": species,
        "name": animal.name,
        "next_product_at": next_prod.isoformat(),
        "household_gold": world.household_gold,
    }


async def collect_animal_product(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    animal_id: uuid.UUID,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mengambil hasil ternak (telur/susu/wol) setelah melewati next_product_at UTC."""
    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(WorldAnimal)
        .where(WorldAnimal.id == animal_id, WorldAnimal.world_id == world_id)
        .with_for_update()
    )
    animal = res.scalar_one_or_none()
    if animal is None:
        raise AppError(status_code=404, code="ANIMAL_NOT_FOUND", message="Hewan ternak tidak ditemukan.")
    if now < animal.next_product_at:
        raise AppError(status_code=400, code="PRODUCT_NOT_READY", message="Hasil ternak belum siap diambil.")

    cfg = ANIMAL_SPECIES_CONFIG[animal.species]
    product_code = str(cfg["product"])
    animal.next_product_at = now + timedelta(minutes=int(cfg["interval_minutes"]))

    await inventory_service._add_to_personal_inventory(db, character.id, product_code, 1, now)
    await db.commit()
    return {
        "status": "ok",
        "product_item_code": product_code,
        "quantity": 1,
        "next_product_at": animal.next_product_at.isoformat(),
    }


async def upgrade_house_or_farm(
    db: AsyncSession,
    world: World,
    character: Character,
    target: str,  # "house" | "farm"
) -> dict[str, Any]:
    """Meningkatkan level rumah atau perluasan kebun memakai Household Gold."""
    if target not in ("house", "farm"):
        raise AppError(status_code=400, code="INVALID_UPGRADE_TARGET", message="Target upgrade harus 'house' atau 'farm'.")

    current_lvl = world.house_level if target == "house" else world.farm_level
    cost = 200 * current_lvl
    if world.household_gold < cost:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_HOUSEHOLD_GOLD",
            message=f"Butuh {cost} Household Gold untuk upgrade {target}.",
        )

    now = datetime.now(timezone.utc)
    world.household_gold -= cost
    if target == "house":
        world.house_level += 1
        new_level = world.house_level
    else:
        world.farm_level += 1
        new_level = world.farm_level

    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="household",
            delta_gold=-cost,
            balance_after=world.household_gold,
            reason=f"upgrade_{target}",
            reference_code=f"level_{new_level}",
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "target": target,
        "new_level": new_level,
        "cost": cost,
        "household_gold": world.household_gold,
    }
