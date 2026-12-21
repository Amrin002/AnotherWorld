"""Unit test untuk WorldClock, RoomManager, dan WebSocket Auth (Tiket T-004)."""

from datetime import datetime, timedelta, timezone
from unittest.mock import AsyncMock
import uuid
import pytest
from fastapi.testclient import TestClient

from app.game_server.room_manager import PlayerSession, RoomManager
from app.game_server.world_clock import calculate_world_clock
from app.main import app


def test_world_clock_phases_and_day_rollover() -> None:
    """1 hari in-game = 60 menit nyata; menit ke-65 harus masuk Hari 2 fase pagi."""
    created = datetime(2026, 12, 18, 0, 0, 0, tzinfo=timezone.utc)

    morning = calculate_world_clock(created, 60, created + timedelta(minutes=5))
    assert morning["day"] == 1
    assert morning["phase"] == "morning"

    night = calculate_world_clock(created, 60, created + timedelta(minutes=55))
    assert night["day"] == 1
    assert night["phase"] == "night"

    day_two = calculate_world_clock(created, 60, created + timedelta(minutes=65))
    assert day_two["day"] == 2
    assert day_two["minute_of_day"] == 5
    assert day_two["phase"] == "morning"


@pytest.mark.asyncio
async def test_room_manager_broadcast_and_cleanup() -> None:
    """Broadcast mengirim pesan ke rekan saja, dan room dihapus saat semua pemain keluar."""
    manager = RoomManager()
    world_id = uuid.uuid4()
    room = manager.get_or_create_room(world_id)

    ws1 = AsyncMock()
    ws2 = AsyncMock()
    s1 = PlayerSession(
        account_id=uuid.uuid4(),
        character_id=uuid.uuid4(),
        name="Aoi",
        region="greenvale_village",
        x=100.0,
        y=100.0,
        websocket=ws1,
    )
    s2 = PlayerSession(
        account_id=uuid.uuid4(),
        character_id=uuid.uuid4(),
        name="Ren",
        region="greenvale_village",
        x=120.0,
        y=100.0,
        websocket=ws2,
    )

    await room.add_session(s1)
    await room.add_session(s2)
    assert room.get_partner(s1.account_id) is s2

    msg = {"type": "player_moved", "payload": {"x": 110.0, "y": 100.0}}
    await room.broadcast(msg, exclude_account_id=s1.account_id)

    ws1.send_json.assert_not_awaited()
    ws2.send_json.assert_awaited_once_with(msg)

    room.remove_session(s1.account_id)
    room.remove_session(s2.account_id)
    manager.cleanup_room_if_empty(world_id)
    assert world_id not in manager.rooms


def test_websocket_rejects_invalid_token() -> None:
    """Koneksi WebSocket dengan token palsu menerima action_error INVALID_TOKEN."""
    client = TestClient(app)
    world_id = uuid.uuid4()
    with client.websocket_connect(f"/ws/worlds/{world_id}") as ws:
        ws.send_json({"type": "auth", "payload": {"token": "token.palsu.123"}})
        reply = ws.receive_json()
        assert reply["type"] == "action_error"
        assert reply["payload"]["code"] == "INVALID_TOKEN"


def test_world_clock_deterministic_weather_and_npc_schedule() -> None:
    """Cuaca deterministik (hujan di Hari ke-4) dan jadwal NPC berubah sesuai fase malam/siang."""
    created = datetime(2026, 12, 19, 0, 0, 0, tzinfo=timezone.utc)
    # Hari 4 siang (3 * 60 + 20 = 200 menit)
    day4_day = calculate_world_clock(created, 60, created + timedelta(minutes=200))
    assert day4_day["day"] == 4
    assert day4_day["weather"] == "rain"
    assert day4_day["npc_schedule"]["pak_budi"] == "toko_desa"

    # Hari 1 malam (55 menit)
    day1_night = calculate_world_clock(created, 60, created + timedelta(minutes=55))
    assert day1_night["phase"] == "night"
    assert day1_night["weather"] == "sunny"
    assert day1_night["npc_schedule"]["pak_budi"] == "rumah_budi"


def test_valid_regions_cover_all_six_maps() -> None:
    """VALID_REGIONS di ws_router mencakup seluruh 6 wilayah termasuk silverlake & ironpeak (I-003)."""
    from app.game_server.ws_router import VALID_REGIONS

    expected = {
        "greenvale_village",
        "shared_house",
        "whispering_forest",
        "silverlake",
        "ironpeak",
        "ancient_depths",
    }
    assert expected.issubset(VALID_REGIONS)
