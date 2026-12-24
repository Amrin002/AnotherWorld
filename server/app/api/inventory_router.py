"""Endpoint REST untuk Personal Inventory, Shared Storage, Equipment, dan Master Config (Tiket T-008)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.worlds_schemas import DerivedStats
from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.game_server.room_manager import room_manager
from app.models.account import Account
from app.services import inventory_service, world_service

router = APIRouter(prefix="/api/v1", tags=["Inventory, Storage & Config"])


class StorageTransferRequest(BaseModel):
    direction: str = Field(..., description="'personal_to_shared' atau 'shared_to_personal'")
    item_code: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(..., gt=0, le=99)


class EquipItemRequest(BaseModel):
    slot: str = Field(..., description="'weapon' atau 'armor'")
    item_code: str | None = Field(default=None, max_length=64)


class EquipItemResponse(BaseModel):
    status: str
    equipment: dict[str, str | None]
    derived: DerivedStats
    personal_inventory: list[dict[str, Any]]


@router.get("/config/master")
async def get_master_config_endpoint() -> dict[str, Any]:
    """Mengambil kamus statis items, crops, dan formulas untuk cache klien."""
    return inventory_service.load_master_config()


@router.get("/worlds/{world_id}/storage")
async def get_storage_snapshot_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    """Mengambil isi Personal Inventory, Shared Storage, dan Equipment karakter."""
    character = await world_service.get_character(db, world_id, current_account)
    return {
        "personal_inventory": await inventory_service.list_personal_inventory(db, character.id),
        "shared_storage": await inventory_service.list_shared_storage(db, world_id),
        "equipment": await inventory_service.list_equipment(db, character.id),
    }


@router.post("/worlds/{world_id}/storage/transfer")
async def transfer_storage_endpoint(
    world_id: uuid.UUID,
    body: StorageTransferRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    """Memindahkan item antara Personal Inventory dan Shared Storage (anti-duplikasi) + sinkron co-op."""
    character = await world_service.get_character(db, world_id, current_account)
    result = await inventory_service.transfer_storage_item(
        db=db,
        world_id=world_id,
        character=character,
        direction=body.direction,
        item_code=body.item_code,
        quantity=body.quantity,
    )
    room = room_manager.rooms.get(world_id)
    if room is not None:
        await room.broadcast(
            {
                "type": "shared_storage_updated",
                "payload": {
                    "shared_storage": result["shared_storage"],
                    "actor_character_id": str(character.id),
                    "reason": body.direction,
                    "item_code": body.item_code,
                },
            }
        )
    return result


@router.post("/worlds/{world_id}/character/equip", response_model=EquipItemResponse)
async def equip_item_endpoint(
    world_id: uuid.UUID,
    body: EquipItemRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> EquipItemResponse:
    """Memasang atau melepas equipment (weapon/armor) dan memperbarui ATK/DEF."""
    character = await world_service.get_character(db, world_id, current_account)
    result = await inventory_service.equip_or_unequip_item(
        db=db,
        character=character,
        slot=body.slot,
        item_code=body.item_code,
    )
    room = room_manager.rooms.get(world_id)
    if room is not None:
        weapon_now = result["equipment"].get("weapon") or "wooden_sword"
        session = room.sessions.get(current_account.id)
        if session is not None:
            session.equipped_weapon = weapon_now
        await room.broadcast(
            {
                "type": "partner_appearance_updated",
                "payload": {
                    "character_id": str(character.id),
                    "name": character.name,
                    "customization": dict(character.customization or {}),
                    "equipped_weapon": weapon_now,
                },
            },
            exclude_account_id=current_account.id,
        )
    return EquipItemResponse(
        status=result["status"],
        equipment=result["equipment"],
        derived=DerivedStats(**result["derived"]),
        personal_inventory=result["personal_inventory"],
    )
