"""Unit test untuk Sistem Quest, Status Per-Dunia, Lore Gating, Validasi Input & Broadcast Co-op (T-019 + I-004)."""

import uuid
import pytest
from pydantic import ValidationError

from app.api.quest_router import QuestActionRequest, _broadcast_quests_sync
from app.core.errors import AppError
from app.game_server.room_manager import room_manager
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.quest import WorldQuest
from app.services import quest_service


class _FakeScalarsView:
    def __init__(self, rows):
        self._rows = list(rows)

    def all(self):
        return list(self._rows)


class _FakeScalarResult:
    def __init__(self, rows):
        self._rows = list(rows)

    def scalar_one_or_none(self):
        return self._rows[0] if self._rows else None

    def scalars(self):
        return _FakeScalarsView(self._rows)


class _FakeQuestDB:
    def __init__(self) -> None:
        self.quests: list[WorldQuest] = []
        self.transactions: list[CurrencyTransaction] = []

    async def execute(self, stmt):
        params = stmt.compile().params
        world_id = params.get("world_id_1")
        quest_code = params.get("quest_code_1")
        rows = [
            q
            for q in self.quests
            if q.world_id == world_id
            and (quest_code is None or q.quest_code == quest_code)
        ]
        return _FakeScalarResult(rows)

    def add(self, obj) -> None:
        if isinstance(obj, WorldQuest):
            self.quests.append(obj)
        elif isinstance(obj, CurrencyTransaction):
            self.transactions.append(obj)

    async def commit(self) -> None:
        pass


class _FakeWebSocket:
    def __init__(self) -> None:
        self.sent: list[dict] = []

    async def send_json(self, payload: dict) -> None:
        self.sent.append(payload)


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

    # Awalnya semua 3 quest berstatus available & lore terkunci (tidak bocor sebelum selesai)
    initial_list = await quest_service.list_world_quests(db, world_id)  # type: ignore[arg-type]
    assert len(initial_list) == 3
    q1_init = next(q for q in initial_list if q["code"] == "q1_panen_pertama")
    assert q1_init["status"] == "available"
    assert q1_init["npc_key"] == "pak_budi"
    assert q1_init["lore_unlocked"] is False
    assert q1_init["lore_hint"] == ""

    started = await quest_service.start_quest(db, world_id, "q1_panen_pertama")  # type: ignore[arg-type]
    assert started["status"] == "active"
    assert "Pak Budi" in started["npc_name"]

    active_list = await quest_service.list_world_quests(db, world_id)  # type: ignore[arg-type]
    q1_active = next(q for q in active_list if q["code"] == "q1_panen_pertama")
    assert q1_active["status"] == "active"
    assert q1_active["lore_unlocked"] is False
    assert q1_active["lore_hint"] == ""

    completed = await quest_service.complete_quest(db, world_id, char, "q1_panen_pertama")  # type: ignore[arg-type]
    assert completed["status"] == "completed"
    assert completed["reward_exp"] == 60
    assert completed["reward_gold"] == 50
    assert completed["level"] >= 1
    assert "derived" in completed
    assert char.personal_gold == 150
    assert len(db.transactions) == 1

    # Setelah selesai, lore_unlocked = True dan catatan lore tampil
    done_list = await quest_service.list_world_quests(db, world_id)  # type: ignore[arg-type]
    q1_done = next(q for q in done_list if q["code"] == "q1_panen_pertama")
    assert q1_done["status"] == "completed"
    assert q1_done["lore_unlocked"] is True
    assert len(q1_done["lore_hint"]) > 10

    # Klaim hadiah kedua kalinya harus ditolak (409 QUEST_ALREADY_COMPLETED)
    with pytest.raises(AppError) as err_dup:
        await quest_service.complete_quest(db, world_id, char, "q1_panen_pertama")  # type: ignore[arg-type]
    assert err_dup.value.code == "QUEST_ALREADY_COMPLETED"


def test_quest_action_request_validation() -> None:
    """Kode quest hanya menerima huruf kecil, angka, dan garis bawah."""
    valid = QuestActionRequest(quest_code="q2_prasasti_hutan")
    assert valid.quest_code == "q2_prasasti_hutan"

    with pytest.raises(ValidationError):
        QuestActionRequest(quest_code="../invalid;DROP")


@pytest.mark.asyncio
async def test_quest_coop_websocket_broadcast() -> None:
    """Perubahan quest oleh 1 pemain disiarkan real-time (quests_updated) ke rekan di WorldRoom."""
    from app.game_server.room_manager import PlayerSession

    world_id = uuid.uuid4()
    ws_p1 = _FakeWebSocket()
    ws_p2 = _FakeWebSocket()
    room = room_manager.get_or_create_room(world_id)
    p1 = PlayerSession(
        account_id=uuid.uuid4(),
        character_id=uuid.uuid4(),
        name="Aoi",
        region="greenvale_village",
        x=176.0,
        y=152.0,
        websocket=ws_p1,  # type: ignore[arg-type]
    )
    p2 = PlayerSession(
        account_id=uuid.uuid4(),
        character_id=uuid.uuid4(),
        name="Ren",
        region="greenvale_village",
        x=200.0,
        y=152.0,
        websocket=ws_p2,  # type: ignore[arg-type]
    )
    await room.add_session(p1)
    await room.add_session(p2)
    try:
        db = _FakeQuestDB()
        await quest_service.start_quest(db, world_id, "q2_prasasti_hutan")  # type: ignore[arg-type]
        world_quests = await quest_service.list_world_quests(db, world_id)  # type: ignore[arg-type]
        await _broadcast_quests_sync(
            world_id,
            world_quests,
            "started",
            "q2_prasasti_hutan",
            "Prasasti Cahaya di Hutan Berbisik",
            "Aoi",
        )
        assert len(ws_p1.sent) == 1
        assert len(ws_p2.sent) == 1
        msg = ws_p2.sent[0]
        assert msg["type"] == "quests_updated"
        assert msg["payload"]["action"] == "started"
        assert msg["payload"]["title"] == "Prasasti Cahaya di Hutan Berbisik"
        assert msg["payload"]["actor_name"] == "Aoi"
        assert len(msg["payload"]["quests"]) == 3
    finally:
        await room.remove_session(p1.account_id)
        await room.remove_session(p2.account_id)
