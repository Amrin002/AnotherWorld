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


def _infer_npc_key(npc_name: str) -> str:
    lower = npc_name.lower()
    if "pak budi" in lower:
        return "pak_budi"
    if "tetua sari" in lower:
        return "tetua_sari"
    return "villager"


async def list_world_quests(
    db: AsyncSession,
    world_id: uuid.UUID,
) -> list[dict[str, Any]]:
    """Mengembalikan seluruh katalog quest beserta status progres dunia (available/active/completed)."""
    catalog_quests: dict[str, Any] = load_quests_catalog().get("quests", {})
    res = await db.execute(
        select(WorldQuest).where(WorldQuest.world_id == world_id)
    )
    rows = res.scalars().all()
    by_code = {str(r.quest_code): r for r in rows}

    items: list[dict[str, Any]] = []
    for code, qdef in catalog_quests.items():
        if not isinstance(qdef, dict):
            continue
        row = by_code.get(str(code))
        status = str(row.status) if row is not None else "available"
        lore_unlocked = status == "completed"
        npc_name = str(qdef.get("npc_name", "Warga Desa"))
        items.append(
            {
                "code": str(qdef.get("code", code)),
                "title": str(qdef.get("title", code)),
                "npc_name": npc_name,
                "npc_key": _infer_npc_key(npc_name),
                "status": status,
                "dialogue_intro": str(qdef.get("dialogue_intro", "")),
                "dialogue_complete": str(qdef.get("dialogue_complete", "")),
                "lore_unlocked": lore_unlocked,
                "lore_hint": str(qdef.get("lore_hint", "")) if lore_unlocked else "",
                "reward_exp": int(qdef.get("reward_exp", 0)),
                "reward_gold": int(qdef.get("reward_gold", 0)),
                "started_at": row.started_at.isoformat() if (row and row.started_at) else None,
                "completed_at": row.completed_at.isoformat() if (row and row.completed_at) else None,
            }
        )
    return items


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
            "title": str(qdef.get("title", quest_code)),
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
        "title": str(qdef.get("title", quest_code)),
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
    derived = stats_service.compute_derived_stats(character)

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
        "title": str(qdef.get("title", quest_code)),
        "npc_name": qdef["npc_name"],
        "dialogue": qdef["dialogue_complete"],
        "lore_hint": qdef["lore_hint"],
        "reward_exp": reward_exp,
        "reward_gold": reward_gold,
        "level_info": level_info,
        "levels_gained": int(level_info.get("levels_gained", 0)),
        "level": character.level,
        "exp": character.exp,
        "exp_to_next_level": stats_service.exp_required_for_next_level(character.level, use_mvp_cap=False),
        "stat_points": character.stat_points,
        "derived": derived,
        "personal_gold": character.personal_gold,
    }
