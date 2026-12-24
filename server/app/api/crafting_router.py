"""Endpoint REST untuk Cooking & Crafting di Rumah Bersama (Tiket T-014)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.game_server.room_manager import room_manager
from app.models.account import Account
from app.services import crafting_service, inventory_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Cooking & Crafting"])


class CraftRequest(BaseModel):
    recipe_code: str = Field(..., min_length=1, max_length=64)


@router.get("/{world_id}/recipes")
async def list_recipes_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    return await crafting_service.list_recipes_with_availability(db, world_id, character)


@router.post("/{world_id}/craft")
async def craft_recipe_endpoint(
    world_id: uuid.UUID,
    body: CraftRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    res = await crafting_service.craft_recipe(db, world_id, character, body.recipe_code)
    personal_inv = await inventory_service.list_personal_inventory(db, character.id)
    shared_inv = await inventory_service.list_shared_storage(db, world_id)

    room = room_manager.rooms.get(world_id)
    if room is not None:
        await room.broadcast(
            {
                "type": "shared_storage_updated",
                "payload": {
                    "shared_storage": shared_inv,
                    "actor_character_id": str(character.id),
                    "reason": "craft",
                    "recipe_code": body.recipe_code,
                },
            }
        )

    return {
        **res,
        "personal_inventory": personal_inv,
        "shared_storage": shared_inv,
    }
