"""Endpoint REST untuk Sistem Quest & Dialog NPC Bahasa Indonesia (Tiket T-019)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.models.account import Account
from app.services import quest_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Quests & Lore"])


class QuestActionRequest(BaseModel):
    quest_code: str = Field(..., min_length=1, max_length=64)


@router.get("/{world_id}/quests/catalog")
async def get_quests_catalog_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    return quest_service.load_quests_catalog()


@router.post("/{world_id}/quests/start")
async def start_quest_endpoint(
    world_id: uuid.UUID,
    body: QuestActionRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    await world_service.get_character(db, world_id, current_account)
    return await quest_service.start_quest(db, world_id, body.quest_code)


@router.post("/{world_id}/quests/complete")
async def complete_quest_endpoint(
    world_id: uuid.UUID,
    body: QuestActionRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    return await quest_service.complete_quest(db, world_id, character, body.quest_code)
