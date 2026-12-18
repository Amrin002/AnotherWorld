"""Endpoint WebSocket Real-Time (/ws/worlds/{world_id}) sesuai API_SPEC.md (Tiket T-004)."""

import asyncio
from datetime import datetime, timezone
import math
import time
from typing import Any
import uuid
from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from sqlalchemy import select, update

from app.auth.security import decode_access_token
from app.core.errors import AppError
from app.db.session import AsyncSessionLocal
from app.game_server.combat_engine import Combatant, create_battle
from app.game_server.room_manager import PlayerSession, room_manager
from app.game_server.world_clock import calculate_world_clock
from app.models.character import Character
from app.models.world import World, WorldMembership
from app.services import farm_service, stats_service

router = APIRouter(tags=["WebSocket Game Server"])

VALID_FACINGS = {"up", "down", "left", "right"}
VALID_REGIONS = {
    "greenvale_village",
    "shared_house",
    "whispering_forest",
    "ancient_depths",
}
AUTH_TIMEOUT_SECONDS = 5.0
MIN_MOVE_INTERVAL_SECONDS = 0.04  # Maks ~25 pesan gerak/detik
MAX_STEP_DISTANCE_PX = 220.0      # Batas wajar perpindahan per update untuk anti-teleport kasar


async def _send_error(
    websocket: WebSocket,
    code: str,
    message: str,
    req_id: str | None = None,
) -> None:
    payload: dict[str, Any] = {"code": code, "message": message}
    envelope: dict[str, Any] = {"type": "action_error", "payload": payload}
    if req_id:
        envelope["req_id"] = req_id
    await websocket.send_json(envelope)


async def _load_world_and_character(
    world_id: uuid.UUID,
    account_id: uuid.UUID,
) -> tuple[World | None, Character | None, str | None]:
    """Memuat data dunia & karakter dari PostgreSQL sambil memverifikasi keanggotaan."""
    async with AsyncSessionLocal() as db:
        world_res = await db.execute(select(World).where(World.id == world_id))
        world = world_res.scalar_one_or_none()
        if world is None:
            return None, None, "WORLD_NOT_FOUND"

        member_res = await db.execute(
            select(WorldMembership.id).where(
                WorldMembership.world_id == world_id,
                WorldMembership.account_id == account_id,
            )
        )
        if member_res.scalar_one_or_none() is None:
            return None, None, "NOT_WORLD_MEMBER"

        char_res = await db.execute(
            select(Character).where(
                Character.world_id == world_id,
                Character.account_id == account_id,
            )
        )
        character = char_res.scalar_one_or_none()
        if character is None:
            return None, None, "CHARACTER_NOT_FOUND"

        return world, character, None


async def _persist_character_position(
    character_id: uuid.UUID,
    region: str,
    x: float,
    y: float,
) -> None:
    """Menyimpan posisi & wilayah terakhir karakter ke PostgreSQL agar aman saat reconnect."""
    async with AsyncSessionLocal() as db:
        await db.execute(
            update(Character)
            .where(Character.id == character_id)
            .values(
                current_region=region,
                pos_x=x,
                pos_y=y,
                updated_at=datetime.now(timezone.utc),
            )
        )
        await db.commit()


@router.websocket("/ws/worlds/{world_id}")
async def world_websocket_endpoint(
    websocket: WebSocket,
    world_id: uuid.UUID,
) -> None:
    await websocket.accept()

    # 1. Wajib menerima pesan "auth" pertama dalam 5 detik (token tidak lewat URL query)
    try:
        first_msg = await asyncio.wait_for(
            websocket.receive_json(),
            timeout=AUTH_TIMEOUT_SECONDS,
        )
    except (asyncio.TimeoutError, WebSocketDisconnect, ValueError):
        await websocket.close(code=4001, reason="Auth timeout atau pesan tidak valid.")
        return

    if not isinstance(first_msg, dict) or first_msg.get("type") != "auth":
        await _send_error(websocket, "AUTH_REQUIRED", "Pesan pertama wajib bertipe 'auth'.")
        await websocket.close(code=4001)
        return

    token = (first_msg.get("payload") or {}).get("token", "")
    account_id_str = decode_access_token(str(token))
    if not account_id_str:
        await _send_error(websocket, "INVALID_TOKEN", "Token tidak valid atau kedaluwarsa.")
        await websocket.close(code=4001)
        return

    try:
        account_id = uuid.UUID(account_id_str)
    except ValueError:
        await _send_error(websocket, "INVALID_TOKEN", "Format akun di token tidak valid.")
        await websocket.close(code=4001)
        return

    # 2. Verifikasi keanggotaan dunia & keberadaan karakter di PostgreSQL
    world, character, err_code = await _load_world_and_character(world_id, account_id)
    if err_code is not None or world is None or character is None:
        await _send_error(
            websocket,
            err_code or "ACCESS_DENIED",
            "Gagal masuk dunia. Pastikan kamu anggota dunia dan sudah membuat karakter.",
        )
        await websocket.close(code=4003)
        return

    # 3. Masukkan pemain ke WorldRoom dan kirim snapshot awal (world_joined)
    room = room_manager.get_or_create_room(world_id)
    session = PlayerSession(
        account_id=account_id,
        character_id=character.id,
        name=character.name,
        region=character.current_region,
        x=character.pos_x,
        y=character.pos_y,
        websocket=websocket,
    )
    await room.add_session(session)

    partner = room.get_partner(account_id)
    now_utc = datetime.now(timezone.utc)
    await websocket.send_json(
        {
            "type": "world_joined",
            "payload": {
                "server_time_utc": now_utc.isoformat(),
                "world_clock": calculate_world_clock(
                    world.created_at,
                    world.day_length_minutes,
                    now_utc,
                ),
                "self": {
                    **session.to_public_dict(),
                    "level": character.level,
                    "current_hp": character.current_hp,
                    "max_hp": character.max_hp,
                    "personal_gold": character.personal_gold,
                    "household_gold": world.household_gold,
                },
                "partner": partner.to_public_dict() if partner else {"online": False},
                "active_battle": (
                    room.active_battle.to_public_dict() if room.active_battle else None
                ),
            },
        }
    )

    # Beri tahu rekan bahwa pemain ini baru saja online
    await room.broadcast(
        {
            "type": "partner_connected",
            "payload": session.to_public_dict(),
        },
        exclude_account_id=account_id,
    )

    # 4. Loop menerima event real-time dari klien
    try:
        while True:
            message = await websocket.receive_json()
            if not isinstance(message, dict):
                continue

            event_type = message.get("type")
            req_id = message.get("req_id")
            payload = message.get("payload") or {}

            if event_type == "ping":
                await websocket.send_json(
                    {
                        "type": "pong",
                        "req_id": req_id,
                        "payload": {
                            "server_time_utc": datetime.now(timezone.utc).isoformat()
                        },
                    }
                )

            elif event_type == "player_move":
                now_mono = time.monotonic()
                if now_mono - session.last_move_ts < MIN_MOVE_INTERVAL_SECONDS:
                    continue

                try:
                    new_x = float(payload["x"])
                    new_y = float(payload["y"])
                except (KeyError, TypeError, ValueError):
                    await _send_error(websocket, "INVALID_PAYLOAD", "Koordinat x/y tidak valid.", req_id)
                    continue

                if not (math.isfinite(new_x) and math.isfinite(new_y)):
                    continue

                # Cek jarak langkah wajar agar klien tidak bisa teleport sembarangan
                step_dist = math.hypot(new_x - session.x, new_y - session.y)
                if step_dist > MAX_STEP_DISTANCE_PX:
                    await _send_error(
                        websocket,
                        "INVALID_MOVEMENT",
                        "Perpindahan terlalu jauh dalam satu langkah.",
                        req_id,
                    )
                    continue

                facing = str(payload.get("facing", session.facing))
                if facing not in VALID_FACINGS:
                    facing = session.facing

                session.x = new_x
                session.y = new_y
                session.facing = facing
                session.is_moving = bool(payload.get("is_moving", False))
                session.last_move_ts = now_mono

                await room.broadcast(
                    {
                        "type": "player_moved",
                        "payload": {
                            "character_id": str(session.character_id),
                            "region": session.region,
                            "x": round(session.x, 2),
                            "y": round(session.y, 2),
                            "facing": session.facing,
                            "is_moving": session.is_moving,
                        },
                    },
                    exclude_account_id=account_id,
                )

            elif event_type == "change_region":
                target_region = str(payload.get("target_region", ""))
                if target_region not in VALID_REGIONS:
                    await _send_error(
                        websocket,
                        "INVALID_REGION",
                        f"Wilayah '{target_region}' tidak dikenali.",
                        req_id,
                    )
                    continue

                spawn_x = float(payload.get("spawn_x", 120.0))
                spawn_y = float(payload.get("spawn_y", 120.0))
                session.region = target_region
                session.x = spawn_x
                session.y = spawn_y
                session.is_moving = False

                await _persist_character_position(
                    session.character_id,
                    session.region,
                    session.x,
                    session.y,
                )

                await room.broadcast(
                    {
                        "type": "region_changed",
                        "payload": {
                            "character_id": str(session.character_id),
                            "region": session.region,
                            "x": round(session.x, 2),
                            "y": round(session.y, 2),
                        },
                    }
                )

            elif event_type == "battle_start":
                if room.active_battle is not None and room.active_battle.status == "active":
                    await _send_error(websocket, "BATTLE_ALREADY_ACTIVE", "Pertarungan sedang berlangsung.", req_id)
                    continue

                monster_codes = payload.get("monster_codes") or ["forest_slime"]
                region = str(payload.get("region", session.region))
                floor = payload.get("floor")

                derived = stats_service.compute_derived_stats(character)
                initiator = Combatant(
                    actor_id=str(character.id),
                    name=character.name,
                    is_player=True,
                    max_hp=int(derived["max_hp"]),
                    current_hp=character.current_hp,
                    atk=int(derived["physical_atk"]),
                    defense=int(derived["defense"]),
                    agi=character.agi,
                    crit_chance=float(derived["crit_chance"]),
                    personal_gold=character.personal_gold,
                )

                try:
                    battle = create_battle(
                        initiator=initiator,
                        monster_codes=[str(m) for m in monster_codes],
                        region=region,
                        floor=int(floor) if floor is not None else None,
                    )
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue

                room.active_battle = battle
                await room.send_to_account(
                    account_id,
                    {"type": "battle_started", "req_id": req_id, "payload": battle.to_public_dict()},
                )
                # 1C: Jika rekan sedang online di luar battle, kirim undangan "Gabung Bantu"
                other = room.get_partner(account_id)
                if other is not None:
                    await room.send_to_account(
                        other.account_id,
                        {
                            "type": "partner_battle_invite",
                            "payload": {
                                "battle_id": battle.battle_id,
                                "initiator_name": character.name,
                                "region": region,
                                "is_boss": battle.is_boss,
                            },
                        },
                    )

            elif event_type == "battle_join_assist":
                battle = room.active_battle
                if battle is None or battle.status != "active":
                    await _send_error(websocket, "BATTLE_NOT_ACTIVE", "Tidak ada pertarungan aktif.", req_id)
                    continue

                derived = stats_service.compute_derived_stats(character)
                helper = Combatant(
                    actor_id=str(character.id),
                    name=character.name,
                    is_player=True,
                    max_hp=int(derived["max_hp"]),
                    current_hp=character.current_hp,
                    atk=int(derived["physical_atk"]),
                    defense=int(derived["defense"]),
                    agi=character.agi,
                    crit_chance=float(derived["crit_chance"]),
                    personal_gold=character.personal_gold,
                    joined_as_assist=True,
                    return_region=session.region,
                    return_x=session.x,
                    return_y=session.y,
                )
                battle.add_assist_participant(helper)
                await room.broadcast(
                    {"type": "battle_started", "payload": battle.to_public_dict()}
                )

            elif event_type == "battle_action":
                battle = room.active_battle
                if battle is None or battle.status != "active":
                    await _send_error(websocket, "BATTLE_NOT_ACTIVE", "Tidak ada pertarungan aktif.", req_id)
                    continue

                try:
                    resolution = battle.process_player_action(
                        actor_id=str(character.id),
                        action=str(payload.get("action", "")),
                        target_id=payload.get("target_id"),
                        item_code=payload.get("item_code"),
                    )
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue

                await room.broadcast(
                    {
                        "type": "battle_turn_resolved",
                        "req_id": req_id,
                        "payload": {
                            "events": resolution["events"],
                            "battle": resolution["battle"],
                        },
                    }
                )
                if resolution["ended"] is not None:
                    await room.broadcast(
                        {"type": "battle_ended", "payload": resolution["ended"]}
                    )
                    room.active_battle = None

            elif event_type in ("farm_plant", "farm_water", "farm_harvest"):
                try:
                    grid_x = int(payload["grid_x"])
                    grid_y = int(payload["grid_y"])
                except (KeyError, TypeError, ValueError):
                    await _send_error(websocket, "INVALID_PAYLOAD", "Koordinat kebun grid_x/grid_y tidak valid.", req_id)
                    continue

                async with AsyncSessionLocal() as db:
                    try:
                        if event_type == "farm_plant":
                            seed_code = str(payload.get("seed_item_code", ""))
                            plot_data = await farm_service.plant_crop(db, world_id, grid_x, grid_y, seed_code)
                        elif event_type == "farm_water":
                            plot_data = await farm_service.water_plot(db, world_id, grid_x, grid_y)
                        else:
                            harvest_res = await farm_service.harvest_plot(db, world_id, grid_x, grid_y)
                            plot_data = harvest_res["plot"]
                    except AppError as exc:
                        await _send_error(websocket, exc.code, exc.message, req_id)
                        continue

                await room.broadcast(
                    {
                        "type": "farm_plot_updated",
                        "req_id": req_id,
                        "payload": plot_data,
                    }
                )

            else:
                await _send_error(
                    websocket,
                    "UNKNOWN_EVENT",
                    f"Event '{event_type}' belum didukung.",
                    req_id,
                )

    except WebSocketDisconnect:
        pass
    finally:
        # 5. Simpan posisi terakhir ke DB & bersihkan sesi dari memori
        room.remove_session(account_id)
        try:
            await _persist_character_position(
                session.character_id,
                session.region,
                session.x,
                session.y,
            )
        except Exception:
            pass

        await room.broadcast(
            {
                "type": "partner_disconnected",
                "payload": {
                    "character_id": str(session.character_id),
                    "name": session.name,
                },
            },
            exclude_account_id=account_id,
        )
        room_manager.cleanup_room_if_empty(world_id)
