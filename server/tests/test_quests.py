"""Unit test untuk Sistem Quest, Dialog NPC Bahasa Indonesia & Pencegahan Klaim Ganda (Tiket T-019)."""

import uuid
import pytest

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.quest import WorldQuest
from app.services import quest_service


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None


class _FakeQuestDB:
    def __init__(self) -> None:
        self.quests: list[WorldQuest] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        params = stmt.compile().params
        rows = [
            q
            for q in self.quests
            if q.world_id == params.get("world_id_1")
            and q.quest_code == params.get("quest_code_1")
        ]
        return _FakeScalarResult(rows)

    def add(self, obj) -> None:
        if isinstance(obj, WorldQuest):
            self.quests.append(obj)
        elif isinstance(obj, CurrencyTransaction):
            self.transactions.append(obj)

    async def commit(self) -> None:
        pass


@pytest.mark.asyncio
async def test_quest_start_complete_and_prevent_double_claim() -> None:
    """Memulai & menyelesaikan quest memberi EXP/Gold/lore Bahasa Indonesia, dan klaim ulang ditolak."""
    world_id = uuid.uuid4()
    char = Character(
        id=uuid.uuid4(),
        world_id=world_id,
        account_id=uuid.uuid4(),
        name="Aoi",
        customization={},
        level=1,
        exp=0,
        stat_points=0,
        str=5,
        vit=5,
        agi=5,
        int_stat=5,
        luk=5,
        current_hp=170,
        personal_gold=100,
    )
    db = _FakeQuestDB()

    started = await quest_service.start_quest(db, world_id, "q1_panen_pertama")  # type: ignore[arg-type]
    assert started["status"] == "active"
    assert "Pak Budi" in started["npc_name"]

    completed = await quest_service.complete_quest(db, world_id, char, "q1_panen_pertama")  # type: ignore[arg-type]
    assert completed["status"] == "completed"
    assert completed["reward_exp"] == 60
    assert completed["reward_gold"] == 50
    assert char.personal_gold == 150
    assert len(db.transactions) == 1

    # Klaim hadiah kedua kalinya harus ditolak (409 QUEST_ALREADY_COMPLETED)
    with pytest.raises(AppError) as err_dup:
        await quest_service.complete_quest(db, world_id, char, "q1_panen_pertama")  # type: ignore[arg-type]
    assert err_dup.value.code == "QUEST_ALREADY_COMPLETED"
