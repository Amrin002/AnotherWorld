"""Endpoint REST untuk Ekonomi Hybrid & NPC Toko (/shop/buy, /shop/sell, /economy/donate, Tiket T-012)."""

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
from app.services import economy_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Economy & Shop"])


class ShopBuyRequest(BaseModel):
    item_code: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(default=1, gt=0)
    use_household_gold: bool = False


class ShopSellRequest(BaseModel):
    item_code: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(default=1, gt=0)


class DonateRequest(BaseModel):
    amount: int = Field(..., gt=0)


async def _get_world_or_404(db: AsyncSession, world_id: uuid.UUID) -> World:
    res = await db.execute(select(World).where(World.id == world_id))
    world = res.scalar_one_or_none()
    if world is None:
        raise AppError(status_code=404, code="WORLD_NOT_FOUND", message="Dunia tidak ditemukan.")
    return world


@router.post("/{world_id}/shop/buy")
async def shop_buy_endpoint(
    world_id: uuid.UUID,
    body: ShopBuyRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id)
    return await economy_service.buy_item(
        db=db,
        world=world,
        character=character,
        item_code=body.item_code,
        quantity=body.quantity,
        use_household_gold=body.use_household_gold,
    )


@router.post("/{world_id}/shop/sell")
async def shop_sell_endpoint(
    world_id: uuid.UUID,
    body: ShopSellRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id)
    return await economy_service.sell_item(
        db=db,
        world=world,
        character=character,
        item_code=body.item_code,
        quantity=body.quantity,
    )


@router.post("/{world_id}/economy/donate")
async def economy_donate_endpoint(
    world_id: uuid.UUID,
    body: DonateRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id)
    return await economy_service.donate_to_household(
        db=db,
        world=world,
        character=character,
        amount=body.amount,
    )
