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
from app.game_server.room_manager import room_manager
from app.models.account import Account
from app.models.character import Character
from app.models.world import World
from app.services import economy_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Economy & Shop"])


class ShopBuyRequest(BaseModel):
    item_code: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(default=1, gt=0, le=99)
    use_household_gold: bool = False


class ShopSellRequest(BaseModel):
    item_code: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(default=1, gt=0, le=99)


class DonateRequest(BaseModel):
    amount: int = Field(..., gt=0, le=1000000)


async def _get_world_or_404(
    db: AsyncSession,
    world_id: uuid.UUID,
    for_update: bool = False,
) -> World:
    stmt = select(World).where(World.id == world_id)
    if for_update:
        stmt = stmt.with_for_update()
    res = await db.execute(stmt)
    world = res.scalar_one_or_none()
    if world is None:
        raise AppError(status_code=404, code="WORLD_NOT_FOUND", message="Dunia tidak ditemukan.")
    return world


async def _lock_character(db: AsyncSession, character_id: uuid.UUID) -> Character:
    res = await db.execute(
        select(Character).where(Character.id == character_id).with_for_update()
    )
    char = res.scalar_one_or_none()
    if char is None:
        raise AppError(status_code=404, code="CHARACTER_NOT_FOUND", message="Karakter tidak ditemukan.")
    return char


async def _broadcast_economy_sync(world_id: uuid.UUID, household_gold: int) -> None:
    room = room_manager.rooms.get(world_id)
    if room is None:
        return
    await room.broadcast(
        {
            "type": "economy_updated",
            "payload": {"household_gold": int(household_gold)},
        }
    )


@router.get("/{world_id}/shop/catalog")
async def shop_catalog_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    """Mengambil katalog barang & harga dinamis Toko Desa langsung dari server."""
    character = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id, for_update=False)
    catalog = economy_service.get_shop_catalog()
    return {
        "buy_items": catalog["buy_items"],
        "items": catalog["items"],
        "personal_gold": character.personal_gold,
        "household_gold": world.household_gold,
    }


@router.post("/{world_id}/shop/buy")
async def shop_buy_endpoint(
    world_id: uuid.UUID,
    body: ShopBuyRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character_ref = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id, for_update=True)
    character = await _lock_character(db, character_ref.id)
    res = await economy_service.buy_item(
        db=db,
        world=world,
        character=character,
        item_code=body.item_code,
        quantity=body.quantity,
        use_household_gold=body.use_household_gold,
    )
    if body.use_household_gold:
        await _broadcast_economy_sync(world_id, int(res["household_gold"]))
    return res


@router.post("/{world_id}/shop/sell")
async def shop_sell_endpoint(
    world_id: uuid.UUID,
    body: ShopSellRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character_ref = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id, for_update=True)
    character = await _lock_character(db, character_ref.id)
    res = await economy_service.sell_item(
        db=db,
        world=world,
        character=character,
        item_code=body.item_code,
        quantity=body.quantity,
    )
    if res.get("wallet_type") == "household":
        await _broadcast_economy_sync(world_id, int(res["household_gold"]))
    return res


@router.post("/{world_id}/economy/donate")
async def economy_donate_endpoint(
    world_id: uuid.UUID,
    body: DonateRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character_ref = await world_service.get_character(db, world_id, current_account)
    world = await _get_world_or_404(db, world_id, for_update=True)
    character = await _lock_character(db, character_ref.id)
    res = await economy_service.donate_to_household(
        db=db,
        world=world,
        character=character,
        amount=body.amount,
    )
    await _broadcast_economy_sync(world_id, int(res["household_gold"]))
    return res
