"""Endpoint REST untuk Sistem Quest & Dialog NPC Bahasa Indonesia (Tiket T-019)."""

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
from app.services import quest_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Quests & Lore"])


class QuestActionRequest(BaseModel):
    quest_code: str = Field(..., min_length=1, max_length=64, pattern=r"^[a-z0-9_]+$")


async def _broadcast_quests_sync(
    world_id: uuid.UUID,
    world_quests: list[dict[str, Any]],
    action: str,
    quest_code: str,
    title: str,
    actor_name: str,
) -> None:
    room = room_manager.rooms.get(world_id)
    if room is None:
        return
    await room.broadcast(
        {
            "type": "quests_updated",
            "payload": {
                "quests": world_quests,
                "world_quests": world_quests,
                "action": action,
                "event": action,
                "quest_code": quest_code,
                "title": title,
                "actor_name": actor_name,
            },
        }
    )


@router.get("/{world_id}/quests/catalog")
async def get_quests_catalog_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    catalog = quest_service.load_quests_catalog()
    world_quests = await quest_service.list_world_quests(db, world_id)
    return {
        "quests": catalog.get("quests", {}),
        "world_quests": world_quests,
    }


@router.post("/{world_id}/quests/start")
async def start_quest_endpoint(
    world_id: uuid.UUID,
    body: QuestActionRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    res = await quest_service.start_quest(db, world_id, body.quest_code)
    world_quests = await quest_service.list_world_quests(db, world_id)
    await _broadcast_quests_sync(
        world_id,
        world_quests,
        "started",
        body.quest_code,
        str(res.get("title", "")),
        character.name,
    )
    return {
        **res,
        "world_quests": world_quests,
    }


@router.post("/{world_id}/quests/complete")
async def complete_quest_endpoint(
    world_id: uuid.UUID,
    body: QuestActionRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    # Kunci baris karakter selama pemberian EXP & Gold hadiah quest
    locked_res = await db.execute(
        select(Character).where(Character.id == character.id).with_for_update()
    )
    locked_char = locked_res.scalar_one_or_none()
    if locked_char is None:
        raise AppError(status_code=404, code="CHARACTER_NOT_FOUND", message="Karakter tidak ditemukan.")
    res = await quest_service.complete_quest(db, world_id, locked_char, body.quest_code)
    world_quests = await quest_service.list_world_quests(db, world_id)
    await _broadcast_quests_sync(
        world_id,
        world_quests,
        "completed",
        body.quest_code,
        str(res.get("title", "")),
        locked_char.name,
    )
    return {
        **res,
        "world_quests": world_quests,
    }
