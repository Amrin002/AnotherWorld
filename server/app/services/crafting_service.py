"""Layanan Cooking & Crafting atomik (memakai bahan Personal Inventory + Shared Storage, Tiket T-014)."""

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
from app.models.inventory import InventoryItem, SharedStorageItem
from app.services import inventory_service

RECIPES_PATH = Path(__file__).resolve().parents[2] / "config" / "recipes.json"


@lru_cache(maxsize=1)
def load_recipes_catalog() -> dict[str, Any]:
    with RECIPES_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def get_recipe_definition(recipe_code: str) -> dict[str, Any]:
    recipes = load_recipes_catalog().get("recipes", {})
    recipe = recipes.get(recipe_code)
    if not recipe:
        raise AppError(
            status_code=400,
            code="UNKNOWN_RECIPE",
            message=f"Resep '{recipe_code}' tidak terdaftar di server.",
        )
    return recipe


async def list_recipes_with_availability(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
) -> dict[str, Any]:
    """Mengembalikan katalog resep dari server lengkap dengan ketersediaan bahan Personal + Shared Storage."""
    raw_catalog = load_recipes_catalog()
    raw_recipes: dict[str, Any] = raw_catalog.get("recipes", {})
    items_meta: dict[str, Any] = inventory_service.load_items_catalog().get("items", {})

    personal_inv = await inventory_service.list_personal_inventory(db, character.id)
    shared_inv = await inventory_service.list_shared_storage(db, world_id)
    p_map = {str(r["item_code"]): int(r["quantity"]) for r in personal_inv}
    s_map = {str(r["item_code"]): int(r["quantity"]) for r in shared_inv}

    enriched_recipes: dict[str, Any] = {}
    for code, rec in raw_recipes.items():
        if not isinstance(rec, dict):
            continue
        out_code = str(rec.get("output_item_code", code))
        out_meta = items_meta.get(out_code, {})
        ing_rows: list[dict[str, Any]] = []
        can_craft = True
        for ing in rec.get("ingredients", []):
            ic = str(ing["item_code"])
            needed = int(ing["quantity"])
            avail_p = p_map.get(ic, 0)
            avail_s = s_map.get(ic, 0)
            avail_total = avail_p + avail_s
            if avail_total < needed:
                can_craft = False
            imeta = items_meta.get(ic, {})
            ing_rows.append(
                {
                    "item_code": ic,
                    "item_name": str(imeta.get("name", ic.replace("_", " ").title())),
                    "quantity": needed,
                    "available_personal": avail_p,
                    "available_shared": avail_s,
                    "available_total": avail_total,
                }
            )
        enriched_recipes[code] = {
            **rec,
            "code": str(rec.get("code", code)),
            "output_item_name": str(out_meta.get("name", rec.get("name", out_code))),
            "ingredients": ing_rows,
            "can_craft": can_craft,
        }

    return {
        "recipes": enriched_recipes,
        "personal_inventory": personal_inv,
        "shared_storage": shared_inv,
        "items_meta": items_meta,
    }


async def craft_recipe(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    recipe_code: str,
) -> dict[str, Any]:
    """Memverifikasi & mengurangi bahan dari Personal + Shared Storage secara atomik lalu memberi hasil."""
    recipe = get_recipe_definition(recipe_code)
    ingredients: list[dict[str, Any]] = recipe.get("ingredients", [])
    now = datetime.now(timezone.utc)

    # Tahap 1: Kunci & verifikasi seluruh bahan tersedia (Personal dulu, sisanya Shared)
    plan: list[tuple[InventoryItem | None, int, SharedStorageItem | None, int]] = []
    for ing in ingredients:
        code = str(ing["item_code"])
        needed = int(ing["quantity"])

        p_res = await db.execute(
            select(InventoryItem)
            .where(InventoryItem.character_id == character.id, InventoryItem.item_code == code)
            .with_for_update()
        )
        p_row = p_res.scalar_one_or_none()
        p_avail = p_row.quantity if p_row else 0

        s_res = await db.execute(
            select(SharedStorageItem)
            .where(SharedStorageItem.world_id == world_id, SharedStorageItem.item_code == code)
            .with_for_update()
        )
        s_row = s_res.scalar_one_or_none()
        s_avail = s_row.quantity if s_row else 0

        if p_avail + s_avail < needed:
            raise AppError(
                status_code=400,
                code="INSUFFICIENT_INGREDIENTS",
                message=f"Bahan '{code}' tidak mencukupi (butuh {needed}, tersedia {p_avail + s_avail}).",
            )

        take_p = min(p_avail, needed)
        take_s = needed - take_p
        plan.append((p_row, take_p, s_row, take_s))

    # Tahap 2: Terapkan pengurangan bahan secara atomik
    for p_row, take_p, s_row, take_s in plan:
        if p_row is not None and take_p > 0:
            p_row.quantity -= take_p
            p_row.updated_at = now
            if p_row.quantity == 0:
                await db.delete(p_row)
        if s_row is not None and take_s > 0:
            s_row.quantity -= take_s
            s_row.updated_at = now
            if s_row.quantity == 0:
                await db.delete(s_row)

    # Tahap 3: Tambahkan item hasil ke Personal Inventory
    out_code = str(recipe["output_item_code"])
    out_qty = int(recipe["output_quantity"])
    await inventory_service._add_to_personal_inventory(db, character.id, out_code, out_qty, now)
    await db.commit()

    return {
        "status": "ok",
        "recipe_code": recipe_code,
        "station": recipe["station"],
        "output_item_code": out_code,
        "output_quantity": out_qty,
    }
