"""Manajer Room Real-Time untuk sinkronisasi 2 pemain dalam 1 dunia bersama (T-004 + AC-004/AC-005)."""

from dataclasses import dataclass, field
import time
from typing import Any
import uuid
from fastapi import WebSocket

from app.game_server.action_combat_engine import ActionCombatManager


@dataclass
class PlayerSession:
    """State ringan pemain yang sedang online di dalam memori server."""

    account_id: uuid.UUID
    character_id: uuid.UUID
    name: str
    region: str
    x: float
    y: float
    websocket: WebSocket
    facing: str = "down"
    is_moving: bool = False
    last_move_ts: float = field(default_factory=time.monotonic)
    # State Real-Time Action Combat (AC-004, AC-005, AC-010)
    max_hp: int = 120
    current_hp: int = 120
    max_mp: float = 74.0
    current_mp: float = 74.0
    mp_regen_rate: float = 6.25
    int_stat: int = 5
    max_stamina: float = 100.0
    stamina: float = 100.0
    is_downed: bool = False
    atk_buff: int = 0
    def_buff: int = 0
    buff_until_mono: float = 0.0
    last_attack_ts: float = 0.0
    last_hurt_ts: float = 0.0
    last_stamina_ts: float = field(default_factory=time.monotonic)
    last_mp_ts: float = field(default_factory=time.monotonic)
    last_mp_cast_ts: float = 0.0
    skill_cooldowns: dict[str, float] = field(default_factory=dict)
    pending_fireball_until: float = 0.0
    pending_fireball_hits_left: int = 0
    dungeon_floor: int = 1
    return_region: str | None = None
    return_x: float | None = None
    return_y: float | None = None
    customization: dict[str, Any] = field(default_factory=dict)
    equipped_weapon: str = "wooden_sword"

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "online": True,
            "character_id": str(self.character_id),
            "name": self.name,
            "region": self.region,
            "x": round(self.x, 2),
            "y": round(self.y, 2),
            "facing": self.facing,
            "is_moving": self.is_moving,
            "current_hp": self.current_hp,
            "max_hp": self.max_hp,
            "current_mp": round(self.current_mp, 1),
            "max_mp": round(self.max_mp, 1),
            "mp_regen_rate": round(self.mp_regen_rate, 2),
            "stamina": round(self.stamina, 1),
            "is_downed": self.is_downed,
            "dungeon_floor": self.dungeon_floor,
            "customization": dict(self.customization),
            "equipped_weapon": self.equipped_weapon,
        }


class WorldRoom:
    """Menampung sesi WebSocket aktif & state Action Combat untuk 1 dunia (maks. 2 pemain)."""

    def __init__(self, world_id: uuid.UUID) -> None:
        self.world_id = world_id
        self.sessions: dict[uuid.UUID, PlayerSession] = {}
        self.active_battle: Any = None
        self.action_combat: ActionCombatManager = ActionCombatManager()
        self.active_boss_assist: dict[str, Any] | None = None

    async def add_session(self, session: PlayerSession) -> None:
        """Menambahkan sesi pemain; jika akun sama login ulang, tutup koneksi lama."""
        previous = self.sessions.get(session.account_id)
        if previous is not None and previous.websocket is not session.websocket:
            try:
                await previous.websocket.close(
                    code=4009,
                    reason="Akun login dari perangkat atau tab lain.",
                )
            except Exception:
                pass
        self.sessions[session.account_id] = session

    def remove_session(self, account_id: uuid.UUID) -> PlayerSession | None:
        return self.sessions.pop(account_id, None)

    def get_partner(self, account_id: uuid.UUID) -> PlayerSession | None:
        for other_account_id, session in self.sessions.items():
            if other_account_id != account_id:
                return session
        return None

    def is_empty(self) -> bool:
        return len(self.sessions) == 0

    async def send_to_account(
        self,
        account_id: uuid.UUID,
        message: dict[str, Any],
    ) -> None:
        session = self.sessions.get(account_id)
        if session is None:
            return
        try:
            await session.websocket.send_json(message)
        except Exception:
            pass

    async def broadcast(
        self,
        message: dict[str, Any],
        exclude_account_id: uuid.UUID | None = None,
    ) -> None:
        for account_id, session in list(self.sessions.items()):
            if exclude_account_id is not None and account_id == exclude_account_id:
                continue
            try:
                await session.websocket.send_json(message)
            except Exception:
                pass


class RoomManager:
    """Mengelola seluruh WorldRoom aktif dan membersihkan memori jika dunia kosong."""

    def __init__(self) -> None:
        self.rooms: dict[uuid.UUID, WorldRoom] = {}

    def get_or_create_room(self, world_id: uuid.UUID) -> WorldRoom:
        room = self.rooms.get(world_id)
        if room is None:
            room = WorldRoom(world_id)
            self.rooms[world_id] = room
        return room

    def cleanup_room_if_empty(self, world_id: uuid.UUID) -> None:
        room = self.rooms.get(world_id)
        if room is not None and room.is_empty():
            self.rooms.pop(world_id, None)


# Instance global tunggal untuk seluruh koneksi WebSocket di server ini
room_manager = RoomManager()
