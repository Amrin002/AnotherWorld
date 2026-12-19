"""Unit test untuk Reconnection Tengah Battle & Audit Keamanan (Tiket T-021)."""

import uuid
from unittest.mock import AsyncMock
import pytest

from app.game_server.combat_engine import Combatant, create_battle
from app.game_server.room_manager import PlayerSession, WorldRoom


@pytest.mark.asyncio
async def test_reconnect_preserves_active_battle_state_and_closes_stale_socket() -> None:
    """Saat pemain reconnect di tengah battle, socket lama ditutup (4009) & active_battle tetap utuh."""
    world_id = uuid.uuid4()
    acc_id = uuid.uuid4()
    char_id = uuid.uuid4()

    room = WorldRoom(world_id)
    old_ws = AsyncMock()
    new_ws = AsyncMock()

    old_session = PlayerSession(
        account_id=acc_id,
        character_id=char_id,
        name="Aoi",
        region="whispering_forest",
        x=120.0,
        y=84.0,
        websocket=old_ws,
    )
    await room.add_session(old_session)

    # Buat active_battle di WorldRoom
    p1 = Combatant(
        actor_id=str(char_id),
        name="Aoi",
        is_player=True,
        max_hp=180,
        current_hp=125,
        atk=30,
        defense=12,
        agi=10,
    )
    room.active_battle = create_battle(initiator=p1, monster_codes=["forest_slime"])

    # Pemain reconnect dengan WebSocket baru
    new_session = PlayerSession(
        account_id=acc_id,
        character_id=char_id,
        name="Aoi",
        region="whispering_forest",
        x=120.0,
        y=84.0,
        websocket=new_ws,
    )
    await room.add_session(new_session)

    # Socket lama ditutup dengan kode 4009, active_battle tetap utuh dengan HP & giliran akurat
    old_ws.close.assert_awaited_once()
    assert room.active_battle is not None
    snapshot = room.active_battle.to_public_dict()
    assert snapshot["status"] == "active"
    assert snapshot["players"][0]["current_hp"] == 125
    assert snapshot["active_actor_id"] == str(char_id)
