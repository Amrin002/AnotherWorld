"""Endpoint REST untuk Animal Raising, Feeding, Offline Claims, & Housing/Farm Upgrades (T-015 + I-005)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.core.errors import AppError
from app.db.session import get_db
from app.game_server.room_manager import room_manager
from app.models.account import Account
from app.models.world import World
from app.services import housing_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Animals & Housing"])


class BuyAnimalRequest(BaseModel):
    species: str = Field(..., description="'chicken', 'cow', atau 'sheep'")
    name: str = Field(default="", max_length=32)


class UpgradeRequest(BaseModel):
    target: str = Field(..., description="'house' atau 'farm'")


async def _get_world(db: AsyncSession, world_id: uuid.UUID, for_update: bool = False) -> World:
    stmt = select(World).where(World.id == world_id)
    if for_update:
        stmt = stmt.with_for_update()
    res = await db.execute(stmt)
    world = res.scalar_one_or_none()
    if world is None:
        raise AppError(status_code=404, code="WORLD_NOT_FOUND", message="Dunia tidak ditemukan.")
    return world


async def _broadcast_world_sync(db: AsyncSession, world: World) -> None:
    """Broadcast real-time snapshot ternak & housing ke semua pemain co-op yang sedang online."""
    room = room_manager.rooms.get(world.id)
    if room is None or room.is_empty():
        return
    animals_payload = await housing_service.list_animals(db, world.id, house_level=world.house_level)
    housing_payload = await housing_service.get_housing_status(db, world)
    await room.broadcast({"type": "animals_updated", "payload": animals_payload})
    await room.broadcast({"type": "housing_updated", "payload": housing_payload})


@router.get("/{world_id}/animals")
async def list_animals_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id)
    data = await housing_service.list_animals(db, world.id, house_level=world.house_level)
    data["household_gold"] = int(world.household_gold)
    data["house_level"] = int(world.house_level)
    return data


@router.post("/{world_id}/animals/buy")
async def buy_animal_endpoint(
    world_id: uuid.UUID,
    body: BuyAnimalRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id, for_update=True)
    result = await housing_service.buy_animal(db, world, character, body.species, body.name)
    await _broadcast_world_sync(db, world)
    return result


@router.post("/{world_id}/animals/{animal_id}/feed")
async def feed_animal_endpoint(
    world_id: uuid.UUID,
    animal_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    result = await housing_service.feed_animal(db, world_id, character, animal_id)
    world = await _get_world(db, world_id)
    await _broadcast_world_sync(db, world)
    return result


@router.post("/{world_id}/animals/{animal_id}/collect")
async def collect_animal_endpoint(
    world_id: uuid.UUID,
    animal_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    result = await housing_service.collect_animal_product(db, world_id, character, animal_id)
    world = await _get_world(db, world_id)
    await _broadcast_world_sync(db, world)
    return result


@router.get("/{world_id}/housing/status")
async def housing_status_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id)
    return await housing_service.get_housing_status(db, world)


@router.post("/{world_id}/housing/upgrade")
async def upgrade_housing_endpoint(
    world_id: uuid.UUID,
    body: UpgradeRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id, for_update=True)
    result = await housing_service.upgrade_house_or_farm(db, world, character, body.target)
    await _broadcast_world_sync(db, world)
    return result
