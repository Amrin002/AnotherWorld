"""Endpoint REST untuk Progres Dungeon Ancient Depths & Cooldown Boss (Tiket T-017)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.models.account import Account
from app.services import dungeon_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Dungeon"])


class ClearFloorRequest(BaseModel):
    cleared_floor: int = Field(..., ge=1, le=dungeon_service.MVP_MAX_FLOOR)


@router.get("/{world_id}/dungeon/progress")
async def get_dungeon_progress_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    progress = await dungeon_service.get_or_create_progress(db, world_id)
    return {
        "dungeon_code": progress.dungeon_code,
        "highest_floor_unlocked": progress.highest_floor_unlocked,
        "checkpoint_floor": progress.checkpoint_floor,
    }


@router.post("/{world_id}/dungeon/clear-floor")
async def clear_dungeon_floor_endpoint(
    world_id: uuid.UUID,
    body: ClearFloorRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    await dungeon_service.validate_floor_entry(db, world_id, body.cleared_floor)
    return await dungeon_service.unlock_next_floor(db, world_id, body.cleared_floor)
