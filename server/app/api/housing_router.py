"""Endpoint REST untuk Animal Raising & Housing/Farm Upgrades (Tiket T-015)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.core.errors import AppError
from app.db.session import get_db
from app.models.account import Account
from app.models.world import World
from app.services import housing_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Animals & Housing"])


class BuyAnimalRequest(BaseModel):
    species: str = Field(..., description="'chicken', 'cow', atau 'sheep'")
    name: str = Field(default="", max_length=32)


class UpgradeRequest(BaseModel):
    target: str = Field(..., description="'house' atau 'farm'")


async def _get_world(db: AsyncSession, world_id: uuid.UUID) -> World:
    res = await db.execute(select(World).where(World.id == world_id))
    world = res.scalar_one_or_none()
    if world is None:
        raise AppError(status_code=404, code="WORLD_NOT_FOUND", message="Dunia tidak ditemukan.")
    return world


@router.post("/{world_id}/animals/buy")
async def buy_animal_endpoint(
    world_id: uuid.UUID,
    body: BuyAnimalRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id)
    return await housing_service.buy_animal(db, world, character, body.species, body.name)


@router.post("/{world_id}/animals/{animal_id}/collect")
async def collect_animal_endpoint(
    world_id: uuid.UUID,
    animal_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    return await housing_service.collect_animal_product(db, world_id, character, animal_id)


@router.post("/{world_id}/housing/upgrade")
async def upgrade_housing_endpoint(
    world_id: uuid.UUID,
    body: UpgradeRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world(db, world_id)
    return await housing_service.upgrade_house_or_farm(db, world, character, body.target)
