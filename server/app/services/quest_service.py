"""Layanan Quest Bersama, Dialog NPC Bahasa Indonesia & Pencegahan Klaim Hadiah Ganda (Tiket T-019)."""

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
from app.models.economy import CurrencyTransaction
from app.models.quest import WorldQuest
from app.services import stats_service

QUESTS_PATH = Path(__file__).resolve().parents[2] / "config" / "quests.json"


@lru_cache(maxsize=1)
def load_quests_catalog() -> dict[str, Any]:
    with QUESTS_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def get_quest_definition(quest_code: str) -> dict[str, Any]:
    quests = load_quests_catalog().get("quests", {})
    q = quests.get(quest_code)
    if not q:
        raise AppError(status_code=400, code="UNKNOWN_QUEST", message=f"Quest '{quest_code}' tidak ditemukan.")
    return q


async def start_quest(
    db: AsyncSession, world_id: uuid.UUID, quest_code: str
) -> dict[str, Any]:
    qdef = get_quest_definition(quest_code)
    res = await db.execute(
        select(WorldQuest)
        .where(WorldQuest.world_id == world_id, WorldQuest.quest_code == quest_code)
        .with_for_update()
    )
    existing = res.scalar_one_or_none()
    if existing is not None:
        return {
            "quest_code": quest_code,
            "status": existing.status,
            "npc_name": qdef["npc_name"],
            "dialogue": qdef["dialogue_intro"],
        }

    quest = WorldQuest(
        world_id=world_id,
        quest_code=quest_code,
        status="active",
        started_at=datetime.now(timezone.utc),
    )
    db.add(quest)
    await db.commit()
    return {
        "quest_code": quest_code,
        "status": "active",
        "npc_name": qdef["npc_name"],
        "dialogue": qdef["dialogue_intro"],
    }


async def complete_quest(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    quest_code: str,
) -> dict[str, Any]:
    """Menyelesaikan quest bersama & mencegah klaim hadiah ganda dengan FOR UPDATE."""
    qdef = get_quest_definition(quest_code)
    res = await db.execute(
        select(WorldQuest)
        .where(WorldQuest.world_id == world_id, WorldQuest.quest_code == quest_code)
        .with_for_update()
    )
    quest = res.scalar_one_or_none()
    if quest is None:
        raise AppError(status_code=400, code="QUEST_NOT_STARTED", message="Quest belum dimulai.")
    if quest.status == "completed":
        raise AppError(status_code=409, code="QUEST_ALREADY_COMPLETED", message="Hadiah quest ini sudah pernah diklaim.")

    now = datetime.now(timezone.utc)
    quest.status = "completed"
    quest.completed_at = now

    reward_exp = int(qdef["reward_exp"])
    reward_gold = int(qdef["reward_gold"])
    level_info = stats_service.apply_exp(character, reward_exp, use_mvp_cap=False)
    character.personal_gold += reward_gold

    db.add(
        CurrencyTransaction(
            world_id=world_id,
            character_id=character.id,
            wallet_type="personal",
            delta_gold=reward_gold,
            balance_after=character.personal_gold,
            reason="quest_reward",
            reference_code=quest_code,
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "completed",
        "quest_code": quest_code,
        "npc_name": qdef["npc_name"],
        "dialogue": qdef["dialogue_complete"],
        "lore_hint": qdef["lore_hint"],
        "reward_exp": reward_exp,
        "reward_gold": reward_gold,
        "level_info": level_info,
        "personal_gold": character.personal_gold,
    }
