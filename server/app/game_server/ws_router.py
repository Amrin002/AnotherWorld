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
from app.services import dungeon_service, farm_service, housing_service, inventory_service, quest_service, stats_service

router = APIRouter(tags=["WebSocket Game Server"])

VALID_FACINGS = {"up", "down", "left", "right"}
VALID_REGIONS = {
    "greenvale_village",
    "shared_house",
    "whispering_forest",
    "silverlake",
    "ironpeak",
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


async def _persist_action_rewards(
    rewards_by_character: dict[str, dict[str, Any]],
) -> dict[str, dict[str, Any]]:
    """Menyimpan hadiah 3A (Individual Drop & Full EXP/Gold) ke PostgreSQL secara aman."""
    persisted: dict[str, dict[str, Any]] = {}
    async with AsyncSessionLocal() as db:
        for cid_str, rdata in rewards_by_character.items():
            try:
                cid = uuid.UUID(cid_str)
            except ValueError:
                continue
            res = await db.execute(select(Character).where(Character.id == cid))
            char = res.scalar_one_or_none()
            if char is None:
                continue
            exp_gain = max(0, int(rdata.get("exp", 0)))
            gold_gain = max(0, int(rdata.get("gold", 0)))
            lvl_res = stats_service.apply_exp(char, exp_gain, use_mvp_cap=False)
            bonuses_after = await inventory_service.get_equipment_bonuses(db, char.id)
            derived_after = stats_service.compute_derived_stats(
                char,
                weapon_atk=bonuses_after["weapon_atk"],
                weapon_matk=bonuses_after["weapon_matk"],
                armor_def=bonuses_after["armor_def"],
            )
            char.personal_gold = max(0, int(char.personal_gold) + gold_gain)
            char.updated_at = datetime.now(timezone.utc)
            persisted[cid_str] = {
                "exp": exp_gain,
                "gold": gold_gain,
                "drops": rdata.get("drops", []),
                "leveled_up": int(lvl_res["levels_gained"]) > 0,
                "new_level": int(lvl_res["new_level"]),
                "current_exp": int(char.exp),
                "exp_to_next_level": int(lvl_res["exp_to_next_level"]),
                "stat_points": int(char.stat_points),
                "stat_points_gained": int(lvl_res["stat_points_gained"]),
                "current_hp": int(char.current_hp),
                "max_hp": int(derived_after["max_hp"]),
                "derived": derived_after,
                "personal_gold": int(char.personal_gold),
            }
        await db.commit()
    return persisted


async def _persist_soft_death_respawn(
    character_id: uuid.UUID,
    max_hp: int,
    room: Any,
) -> dict[str, Any]:
    """Menerapkan penalti kematian 5A (-5% Personal Gold) & respawn di Greenvale Village."""
    async with AsyncSessionLocal() as db:
        res = await db.execute(select(Character).where(Character.id == character_id))
        char = res.scalar_one_or_none()
        if char is None:
            return {"penalty_gold": 0, "remaining_gold": 0}
        penalty, remaining = room.action_combat.compute_soft_death_penalty(char.personal_gold)
        char.personal_gold = remaining
        char.current_hp = max_hp
        char.current_region = "greenvale_village"
        char.pos_x = 176.0
        char.pos_y = 154.0
        char.updated_at = datetime.now(timezone.utc)
        await db.commit()
        return {"penalty_gold": penalty, "remaining_gold": remaining}


async def _notify_partner_boss_assist(
    room: Any,
    initiator: PlayerSession,
    boss_name: str,
    boss_code: str,
    floor_num: int,
) -> None:
    """Revisi 1C (AC-005): Kirim undangan 'Teleport Bantu Boss' ke rekan yang di luar ruang Boss."""
    room.active_boss_assist = {
        "initiator_id": str(initiator.character_id),
        "initiator_name": initiator.name,
        "boss_name": boss_name,
        "boss_code": boss_code,
        "region": "ancient_depths",
        "floor": floor_num,
    }
    partner = room.get_partner(initiator.account_id)
    if partner is None:
        return
    if partner.region == "ancient_depths" and partner.dungeon_floor == floor_num:
        return
    await room.send_to_account(
        partner.account_id,
        {
            "type": "boss_assist_invite",
            "payload": dict(room.active_boss_assist),
        },
    )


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
    now_utc = datetime.now(timezone.utc)
    async with AsyncSessionLocal() as db:
        farm_plots = await farm_service.list_farm_plots(db, world_id, now_utc)
        animals_snapshot = await housing_service.list_animals(db, world_id, house_level=world.house_level, now_utc=now_utc)
        housing_snapshot = await housing_service.get_housing_status(db, world, now_utc=now_utc)
        quests_snapshot = await quest_service.list_world_quests(db, world_id)
        dungeon_prog = await dungeon_service.get_or_create_progress(db, world_id)
        equip_map = await inventory_service.list_equipment(db, character.id)
        equip_bonuses = await inventory_service.get_equipment_bonuses(db, character.id)
        derived_init = stats_service.compute_derived_stats(
            character,
            weapon_atk=equip_bonuses["weapon_atk"],
            weapon_matk=equip_bonuses["weapon_matk"],
            armor_def=equip_bonuses["armor_def"],
        )

    init_max_hp = int(derived_init["max_hp"])
    init_cur_hp = min(init_max_hp, max(1, int(character.current_hp)))
    init_max_mp = float(derived_init.get("max_mp", 30 + (character.level * 4) + (character.int_stat * 8)))
    init_mp_regen = float(derived_init.get("mp_regen", 4.0 + (character.int_stat * 0.45)))
    session = PlayerSession(
        account_id=account_id,
        character_id=character.id,
        name=character.name,
        region=character.current_region,
        x=character.pos_x,
        y=character.pos_y,
        websocket=websocket,
        max_hp=init_max_hp,
        current_hp=init_cur_hp,
        max_mp=init_max_mp,
        current_mp=init_max_mp,
        mp_regen_rate=init_mp_regen,
        int_stat=int(character.int_stat),
        customization=dict(character.customization or {}),
        equipped_weapon=equip_map.get("weapon") or "wooden_sword",
    )
    await room.add_session(session)

    partner = room.get_partner(account_id)

    world_mobs = room.action_combat.list_zone_mobs_public(
        session.region,
        session.dungeon_floor if session.region == "ancient_depths" else 0,
    )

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
                    "exp": character.exp,
                    "exp_to_next_level": stats_service.exp_required_for_next_level(
                        character.level, use_mvp_cap=False
                    ),
                    "stat_points": character.stat_points,
                    "str": character.str,
                    "vit": character.vit,
                    "agi": character.agi,
                    "int_stat": character.int_stat,
                    "luk": character.luk,
                    "max_hp": init_max_hp,
                    "personal_gold": character.personal_gold,
                    "household_gold": world.household_gold,
                    "equipped_weapon": equip_map.get("weapon") or "wooden_sword",
                    "derived": derived_init,
                },
                "partner": partner.to_public_dict() if partner else {"online": False},
                "active_battle": (
                    room.active_battle.to_public_dict() if room.active_battle else None
                ),
                "farm_plots": farm_plots,
                "animals": animals_snapshot,
                "housing": housing_snapshot,
                "quests": quests_snapshot,
                "dungeon_progress": {
                    "dungeon_code": dungeon_prog.dungeon_code,
                    "highest_floor_unlocked": dungeon_prog.highest_floor_unlocked,
                    "checkpoint_floor": dungeon_prog.checkpoint_floor,
                },
                "world_mobs": world_mobs,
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

                try:
                    spawn_x = float(payload.get("spawn_x", 120.0))
                    spawn_y = float(payload.get("spawn_y", 120.0))
                except (TypeError, ValueError):
                    await _send_error(websocket, "INVALID_PAYLOAD", "Koordinat spawn tidak valid.", req_id)
                    continue

                if not (math.isfinite(spawn_x) and math.isfinite(spawn_y)):
                    await _send_error(websocket, "INVALID_PAYLOAD", "Koordinat spawn harus berupa angka valid.", req_id)
                    continue

                target_floor = session.dungeon_floor
                if target_region == "ancient_depths" and payload.get("floor") is not None:
                    try:
                        target_floor = int(payload["floor"])
                    except (TypeError, ValueError):
                        await _send_error(websocket, "INVALID_FLOOR", "Nomor lantai dungeon tidak valid.", req_id)
                        continue
                    try:
                        async with AsyncSessionLocal() as db:
                            await dungeon_service.validate_floor_entry(db, world_id, target_floor)
                    except AppError as exc:
                        await _send_error(websocket, exc.code, exc.message, req_id)
                        continue

                session.region = target_region
                session.x = spawn_x
                session.y = spawn_y
                session.is_moving = False
                if target_region == "ancient_depths":
                    session.dungeon_floor = max(1, min(15, target_floor))

                await _persist_character_position(
                    session.character_id,
                    session.region,
                    session.x,
                    session.y,
                )

                region_payload = {
                    "character_id": str(session.character_id),
                    "name": session.name,
                    "region": session.region,
                    "x": round(session.x, 2),
                    "y": round(session.y, 2),
                    "dungeon_floor": session.dungeon_floor,
                    "customization": dict(session.customization),
                    "equipped_weapon": session.equipped_weapon,
                    "online": True,
                }
                await room.send_to_account(
                    account_id,
                    {"type": "region_changed", "req_id": req_id, "payload": region_payload},
                )
                await room.broadcast(
                    {"type": "partner_region_changed", "payload": region_payload},
                    exclude_account_id=account_id,
                )

                # AC-004: Kirim snapshot monster wilayah/lantai yang baru dimasuki
                zone_floor = session.dungeon_floor if session.region == "ancient_depths" else 0
                mobs_snapshot = room.action_combat.list_zone_mobs_public(session.region, zone_floor)
                await room.send_to_account(
                    account_id,
                    {
                        "type": "world_mobs_sync",
                        "payload": {
                            "region": session.region,
                            "floor": zone_floor,
                            "mobs": mobs_snapshot,
                        },
                    },
                )
                # AC-005 (Revisi 1C): Jika masuk lantai Boss & Boss masih hidup, undang rekan Teleport Bantu!
                if session.region == "ancient_depths" and mobs_snapshot:
                    first_mob = mobs_snapshot[0]
                    if bool(first_mob.get("is_boss")) and bool(first_mob.get("alive")):
                        await _notify_partner_boss_assist(
                            room,
                            session,
                            str(first_mob["name"]),
                            str(first_mob["code"]),
                            zone_floor,
                        )

            elif event_type == "battle_start":
                if room.active_battle is not None and room.active_battle.status == "active":
                    await _send_error(websocket, "BATTLE_ALREADY_ACTIVE", "Pertarungan sedang berlangsung.", req_id)
                    continue

                raw_monsters = payload.get("monster_codes") or ["forest_slime"]
                if not isinstance(raw_monsters, list) or not (1 <= len(raw_monsters) <= 4):
                    await _send_error(websocket, "INVALID_PAYLOAD", "Daftar monster tidak valid.", req_id)
                    continue
                monster_codes = [str(m) for m in raw_monsters]

                region = str(payload.get("region", session.region))
                if region not in VALID_REGIONS:
                    region = session.region

                raw_floor = payload.get("floor")
                floor_num: int | None = None
                if raw_floor is not None:
                    try:
                        floor_num = int(raw_floor)
                    except (TypeError, ValueError):
                        await _send_error(websocket, "INVALID_FLOOR", "Nomor lantai dungeon tidak valid.", req_id)
                        continue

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
                        monster_codes=monster_codes,
                        region=region,
                        floor=floor_num,
                    )
                    if region == "ancient_depths" and floor_num is not None:
                        async with AsyncSessionLocal() as db:
                            await dungeon_service.validate_floor_entry(db, world_id, floor_num)
                            if battle.is_boss and battle.enemies:
                                await dungeon_service.check_boss_available(
                                    db,
                                    world_id,
                                    battle.enemies[0].monster_code,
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
                    ended_payload = resolution["ended"]
                    if (
                        ended_payload.get("outcome") == "victory"
                        and battle.region == "ancient_depths"
                        and battle.floor is not None
                    ):
                        async with AsyncSessionLocal() as db:
                            ended_payload["dungeon_progress"] = (
                                await dungeon_service.unlock_next_floor(
                                    db,
                                    world_id,
                                    int(battle.floor),
                                )
                            )
                            if battle.is_boss and battle.enemies:
                                ended_payload["boss_cooldown"] = (
                                    await dungeon_service.record_boss_defeat(
                                        db,
                                        world_id,
                                        battle.enemies[0].monster_code,
                                    )
                                )
                    await room.broadcast(
                        {"type": "battle_ended", "payload": ended_payload}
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
                        w_res = await db.execute(select(World).where(World.id == world_id))
                        fresh_world = w_res.scalar_one_or_none()
                        cur_farm_lvl = int(fresh_world.farm_level) if fresh_world else 1
                        if event_type == "farm_plant":
                            seed_code = str(payload.get("seed_item_code", ""))
                            plot_data = await farm_service.plant_crop(
                                db, world_id, grid_x, grid_y, seed_code, farm_level=cur_farm_lvl
                            )
                        elif event_type == "farm_water":
                            plot_data = await farm_service.water_plot(
                                db, world_id, grid_x, grid_y, farm_level=cur_farm_lvl
                            )
                        else:
                            harvest_res = await farm_service.harvest_plot(
                                db, world_id, grid_x, grid_y, farm_level=cur_farm_lvl
                            )
                            await inventory_service._add_to_personal_inventory(
                                db,
                                session.character_id,
                                str(harvest_res["harvest_item_code"]),
                                int(harvest_res["quantity"]),
                                datetime.now(timezone.utc),
                            )
                            await db.commit()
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

            elif event_type == "request_mobs_sync":
                req_region = str(payload.get("region", session.region))
                if req_region not in VALID_REGIONS:
                    req_region = session.region
                req_floor = 0
                if req_region == "ancient_depths":
                    try:
                        req_floor = max(1, min(15, int(payload.get("floor", session.dungeon_floor))))
                    except (TypeError, ValueError):
                        req_floor = session.dungeon_floor
                    session.dungeon_floor = req_floor
                mobs_snapshot = room.action_combat.list_zone_mobs_public(req_region, req_floor)
                await room.send_to_account(
                    account_id,
                    {
                        "type": "world_mobs_sync",
                        "req_id": req_id,
                        "payload": {
                            "region": req_region,
                            "floor": req_floor,
                            "mobs": mobs_snapshot,
                        },
                    },
                )

            elif event_type == "player_attack":
                atk_region = str(payload.get("region", session.region))
                if atk_region not in VALID_REGIONS:
                    atk_region = session.region
                atk_floor = 0
                if atk_region == "ancient_depths":
                    try:
                        atk_floor = max(1, min(15, int(payload.get("floor", session.dungeon_floor))))
                    except (TypeError, ValueError):
                        atk_floor = session.dungeon_floor
                    session.dungeon_floor = atk_floor

                facing = str(payload.get("facing", session.facing))
                if facing not in VALID_FACINGS:
                    facing = session.facing
                session.facing = facing

                region_changed_for_atk = atk_region != session.region
                if region_changed_for_atk:
                    session.region = atk_region

                raw_x = payload.get("x")
                raw_y = payload.get("y")
                if raw_x is not None and raw_y is not None:
                    try:
                        ax, ay = float(raw_x), float(raw_y)
                        in_bounds = math.isfinite(ax) and math.isfinite(ay) and 0.0 <= ax <= 768.0 and 0.0 <= ay <= 512.0
                        if in_bounds and (region_changed_for_atk or math.hypot(ax - session.x, ay - session.y) <= (MAX_STEP_DISTANCE_PX + 80.0)):
                            session.x = ax
                            session.y = ay
                    except (TypeError, ValueError):
                        pass

                raw_targets = payload.get("target_mob_ids") or []
                target_mob_ids = [str(m) for m in raw_targets[:6]] if isinstance(raw_targets, list) else []

                raw_mob_pos = payload.get("mob_positions")
                mob_positions: dict[str, tuple[float, float]] = {}
                if isinstance(raw_mob_pos, dict):
                    for mid, pos_val in list(raw_mob_pos.items())[:6]:
                        if isinstance(pos_val, dict):
                            try:
                                mx = float(pos_val.get("x", 0.0))
                                my = float(pos_val.get("y", 0.0))
                                if math.isfinite(mx) and math.isfinite(my):
                                    mob_positions[str(mid)] = (mx, my)
                            except (TypeError, ValueError):
                                pass

                # Validasi Boss cooldown 2A jika menyerang Boss dungeon
                zone_mobs = room.action_combat.get_or_spawn_zone(atk_region, atk_floor)
                if atk_region == "ancient_depths":
                    for mid in target_mob_ids:
                        mob_ref = zone_mobs.get(mid)
                        if mob_ref is not None and mob_ref.is_boss and mob_ref.alive:
                            try:
                                async with AsyncSessionLocal() as db:
                                    await dungeon_service.check_boss_available(db, world_id, mob_ref.code)
                            except AppError as exc:
                                await _send_error(websocket, exc.code, exc.message, req_id)
                                target_mob_ids = []
                                break

                async with AsyncSessionLocal() as db:
                    c_res = await db.execute(select(Character).where(Character.id == session.character_id))
                    fresh_char = c_res.scalar_one_or_none() or character
                    atk_equip_map = await inventory_service.list_equipment(db, fresh_char.id)
                    atk_bonuses = await inventory_service.get_equipment_bonuses(db, fresh_char.id)
                    derived_atk = stats_service.compute_derived_stats(
                        fresh_char,
                        weapon_atk=atk_bonuses["weapon_atk"],
                        weapon_matk=atk_bonuses["weapon_matk"],
                        armor_def=atk_bonuses["armor_def"],
                    )

                try:
                    atk_result = room.action_combat.process_player_attack(
                        session=session,
                        derived_stats=derived_atk,
                        region=atk_region,
                        floor=atk_floor,
                        facing=facing,
                        target_mob_ids=target_mob_ids,
                        mob_positions=mob_positions,
                    )
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue

                await room.send_to_account(
                    account_id,
                    {
                        "type": "player_vitals_synced",
                        "req_id": req_id,
                        "payload": {
                            "character_id": str(session.character_id),
                            "hp_after": session.current_hp,
                            "max_hp": session.max_hp,
                            "mp_after": round(float(session.current_mp), 1),
                            "max_mp": round(float(session.max_mp), 1),
                            "stamina_after": atk_result["stamina_after"],
                        },
                    },
                )

                # Broadcast animasi tebasan + senjata ke rekan di dunia yang sama
                await room.broadcast(
                    {
                        "type": "partner_attacked",
                        "payload": {
                            "character_id": str(session.character_id),
                            "name": session.name,
                            "region": atk_region,
                            "floor": atk_floor,
                            "x": round(session.x, 1),
                            "y": round(session.y, 1),
                            "facing": facing,
                            "weapon_code": atk_equip_map.get("weapon") or "wooden_sword",
                        },
                    },
                    exclude_account_id=account_id,
                )

                for hit_ev in atk_result["hits"]:
                    await room.broadcast({"type": "mob_damaged", "payload": hit_ev})

                boss_engaged = atk_result.get("boss_engaged")
                if boss_engaged is not None and boss_engaged.alive:
                    await _notify_partner_boss_assist(
                        room,
                        session,
                        boss_engaged.name,
                        boss_engaged.code,
                        atk_floor,
                    )

                for kill_ev in atk_result["killed"]:
                    persisted_rewards = await _persist_action_rewards(kill_ev["rewards_by_character"])
                    for sess in room.sessions.values():
                        r_mine = persisted_rewards.get(str(sess.character_id))
                        if r_mine and r_mine.get("leveled_up"):
                            sess.max_hp = int(r_mine.get("max_hp", sess.max_hp))
                            sess.current_hp = int(r_mine.get("current_hp", sess.max_hp))
                            derived_up = r_mine.get("derived") or {}
                            if derived_up.get("max_mp"):
                                sess.max_mp = float(derived_up["max_mp"])
                                sess.current_mp = sess.max_mp
                            if derived_up.get("mp_regen"):
                                sess.mp_regen_rate = float(derived_up["mp_regen"])
                    kill_payload: dict[str, Any] = {
                        **kill_ev,
                        "rewards_by_character": persisted_rewards,
                    }
                    if kill_ev["region"] == "ancient_depths" and int(kill_ev["floor"]) >= 1:
                        floor_cleared = bool(kill_ev.get("zone_cleared", False)) or room.action_combat.is_zone_cleared(
                            "ancient_depths", int(kill_ev["floor"])
                        )
                        if floor_cleared or kill_ev["is_boss"]:
                            async with AsyncSessionLocal() as db:
                                if floor_cleared:
                                    kill_payload["dungeon_progress"] = await dungeon_service.unlock_next_floor(
                                        db,
                                        world_id,
                                        int(kill_ev["floor"]),
                                    )
                                if kill_ev["is_boss"]:
                                    kill_payload["boss_cooldown"] = await dungeon_service.record_boss_defeat(
                                        db,
                                        world_id,
                                        str(kill_ev["code"]),
                                    )
                                    room.active_boss_assist = None
                    await room.broadcast({"type": "mob_killed", "payload": kill_payload})

            elif event_type == "player_skill":
                skill_code = str(payload.get("skill_code", "")).strip()
                impact_only = bool(payload.get("impact_only", False))
                sk_region = str(payload.get("region", session.region))
                if sk_region not in VALID_REGIONS:
                    sk_region = session.region
                sk_floor = 0
                if sk_region == "ancient_depths":
                    try:
                        sk_floor = max(1, min(15, int(payload.get("floor", session.dungeon_floor))))
                    except (TypeError, ValueError):
                        sk_floor = session.dungeon_floor
                    session.dungeon_floor = sk_floor

                facing = str(payload.get("facing", session.facing))
                if facing not in VALID_FACINGS:
                    facing = session.facing
                session.facing = facing

                region_changed_for_sk = sk_region != session.region
                if region_changed_for_sk:
                    session.region = sk_region

                raw_x = payload.get("x")
                raw_y = payload.get("y")
                if raw_x is not None and raw_y is not None and not impact_only:
                    try:
                        sx, sy = float(raw_x), float(raw_y)
                        in_bounds = math.isfinite(sx) and math.isfinite(sy) and 0.0 <= sx <= 768.0 and 0.0 <= sy <= 512.0
                        if in_bounds and (region_changed_for_sk or math.hypot(sx - session.x, sy - session.y) <= (MAX_STEP_DISTANCE_PX + 80.0)):
                            session.x = sx
                            session.y = sy
                    except (TypeError, ValueError):
                        pass

                raw_targets = payload.get("target_mob_ids") or []
                target_mob_ids = [str(m) for m in raw_targets[:6]] if isinstance(raw_targets, list) else []

                raw_mob_pos = payload.get("mob_positions")
                mob_positions: dict[str, tuple[float, float]] = {}
                if isinstance(raw_mob_pos, dict):
                    for mid, pos_val in list(raw_mob_pos.items())[:6]:
                        if isinstance(pos_val, dict):
                            try:
                                mx = float(pos_val.get("x", 0.0))
                                my = float(pos_val.get("y", 0.0))
                                if math.isfinite(mx) and math.isfinite(my):
                                    mob_positions[str(mid)] = (mx, my)
                            except (TypeError, ValueError):
                                pass

                zone_mobs = room.action_combat.get_or_spawn_zone(sk_region, sk_floor)
                if sk_region == "ancient_depths":
                    for mid in target_mob_ids:
                        mob_ref = zone_mobs.get(mid)
                        if mob_ref is not None and mob_ref.is_boss and mob_ref.alive:
                            try:
                                async with AsyncSessionLocal() as db:
                                    await dungeon_service.check_boss_available(db, world_id, mob_ref.code)
                            except AppError as exc:
                                await _send_error(websocket, exc.code, exc.message, req_id)
                                target_mob_ids = []
                                break

                async with AsyncSessionLocal() as db:
                    c_res = await db.execute(select(Character).where(Character.id == session.character_id))
                    fresh_char = c_res.scalar_one_or_none() or character
                    sk_equip_map = await inventory_service.list_equipment(db, fresh_char.id)
                    sk_bonuses = await inventory_service.get_equipment_bonuses(db, fresh_char.id)
                    derived_sk = stats_service.compute_derived_stats(
                        fresh_char,
                        weapon_atk=sk_bonuses["weapon_atk"],
                        weapon_matk=sk_bonuses["weapon_matk"],
                        armor_def=sk_bonuses["armor_def"],
                    )
                    session.int_stat = int(fresh_char.int_stat)
                    session.max_mp = float(derived_sk.get("max_mp", session.max_mp))
                    session.current_mp = min(session.max_mp, session.current_mp)
                    session.mp_regen_rate = float(derived_sk.get("mp_regen", session.mp_regen_rate))

                partner_s = room.get_partner(account_id)
                try:
                    skill_result = room.action_combat.process_player_skill(
                        session=session,
                        derived_stats=derived_sk,
                        region=sk_region,
                        floor=sk_floor,
                        skill_code=skill_code,
                        facing=facing,
                        target_mob_ids=target_mob_ids,
                        partner_session=partner_s,
                        mob_positions=mob_positions,
                        int_stat=int(fresh_char.int_stat),
                        impact_only=impact_only,
                    )
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue

                if not impact_only:
                    await room.send_to_account(
                        account_id,
                        {
                            "type": "player_vitals_synced",
                            "req_id": req_id,
                            "payload": {
                                "character_id": str(session.character_id),
                                "skill_code": skill_code,
                                "hp_after": skill_result["hp_after"],
                                "max_hp": skill_result["max_hp"],
                                "mp_after": skill_result["mp_after"],
                                "max_mp": skill_result["max_mp"],
                                "stamina_after": skill_result["stamina_after"],
                                "cooldown_sec": skill_result["cooldown_sec"],
                            },
                        },
                    )
                    await room.broadcast(
                        {
                            "type": "partner_skill_used",
                            "payload": {
                                "character_id": str(session.character_id),
                                "name": session.name,
                                "skill_code": skill_code,
                                "region": sk_region,
                                "floor": sk_floor,
                                "x": round(session.x, 1),
                                "y": round(session.y, 1),
                                "facing": facing,
                                "weapon_code": sk_equip_map.get("weapon") or "wooden_sword",
                            },
                        },
                        exclude_account_id=account_id,
                    )

                for heal_ev in skill_result["healed_players"]:
                    await room.broadcast({"type": "player_healed", "payload": heal_ev})

                for hit_ev in skill_result["hits"]:
                    await room.broadcast({"type": "mob_damaged", "payload": hit_ev})

                boss_engaged = skill_result.get("boss_engaged")
                if boss_engaged is not None and boss_engaged.alive:
                    await _notify_partner_boss_assist(
                        room,
                        session,
                        boss_engaged.name,
                        boss_engaged.code,
                        sk_floor,
                    )

                for kill_ev in skill_result["killed"]:
                    persisted_rewards = await _persist_action_rewards(kill_ev["rewards_by_character"])
                    for sess in room.sessions.values():
                        r_mine = persisted_rewards.get(str(sess.character_id))
                        if r_mine and r_mine.get("leveled_up"):
                            sess.max_hp = int(r_mine.get("max_hp", sess.max_hp))
                            sess.current_hp = int(r_mine.get("current_hp", sess.max_hp))
                            derived_up = r_mine.get("derived") or {}
                            if derived_up.get("max_mp"):
                                sess.max_mp = float(derived_up["max_mp"])
                                sess.current_mp = sess.max_mp
                            if derived_up.get("mp_regen"):
                                sess.mp_regen_rate = float(derived_up["mp_regen"])
                    kill_payload = {
                        **kill_ev,
                        "rewards_by_character": persisted_rewards,
                    }
                    if kill_ev["region"] == "ancient_depths" and int(kill_ev["floor"]) >= 1:
                        floor_cleared = bool(kill_ev.get("zone_cleared", False)) or room.action_combat.is_zone_cleared(
                            "ancient_depths", int(kill_ev["floor"])
                        )
                        if floor_cleared or kill_ev["is_boss"]:
                            async with AsyncSessionLocal() as db:
                                if floor_cleared:
                                    kill_payload["dungeon_progress"] = await dungeon_service.unlock_next_floor(
                                        db,
                                        world_id,
                                        int(kill_ev["floor"]),
                                    )
                                if kill_ev["is_boss"]:
                                    kill_payload["boss_cooldown"] = await dungeon_service.record_boss_defeat(
                                        db,
                                        world_id,
                                        str(kill_ev["code"]),
                                    )
                                    room.active_boss_assist = None
                    await room.broadcast({"type": "mob_killed", "payload": kill_payload})

            elif event_type == "player_damaged":
                dmg_region = str(payload.get("region", session.region))
                if dmg_region not in VALID_REGIONS:
                    dmg_region = session.region
                dmg_floor = session.dungeon_floor if dmg_region == "ancient_depths" else 0
                mob_id = str(payload.get("mob_id", ""))
                if not mob_id:
                    continue

                async with AsyncSessionLocal() as db:
                    c_res = await db.execute(select(Character).where(Character.id == session.character_id))
                    fresh_char = c_res.scalar_one_or_none() or character
                    def_bonuses = await inventory_service.get_equipment_bonuses(db, fresh_char.id)
                    derived_def = stats_service.compute_derived_stats(
                        fresh_char,
                        weapon_atk=def_bonuses["weapon_atk"],
                        weapon_matk=def_bonuses["weapon_matk"],
                        armor_def=def_bonuses["armor_def"],
                    )

                dmg_res = room.action_combat.process_player_damaged(
                    session=session,
                    derived_stats=derived_def,
                    region=dmg_region,
                    floor=dmg_floor,
                    mob_id=mob_id,
                )
                if not dmg_res.get("applied"):
                    continue

                await room.broadcast({"type": "player_damaged", "payload": dmg_res})

                # Cek 5A: Jika pemain tumbang & tidak ada rekan hidup di wilayah sama -> soft death penalty
                if session.is_downed:
                    partner_s = room.get_partner(account_id)
                    partner_can_revive = (
                        partner_s is not None
                        and not partner_s.is_downed
                        and partner_s.region == session.region
                    )
                    if not partner_can_revive:
                        pen = await _persist_soft_death_respawn(session.character_id, session.max_hp, room)
                        session.is_downed = False
                        session.current_hp = session.max_hp
                        session.current_mp = session.max_mp
                        session.stamina = session.max_stamina
                        session.region = "greenvale_village"
                        session.x = 176.0
                        session.y = 154.0
                        await room.broadcast(
                            {
                                "type": "player_respawned",
                                "payload": {
                                    "character_id": str(session.character_id),
                                    "name": session.name,
                                    "penalty_gold": pen["penalty_gold"],
                                    "remaining_gold": pen["remaining_gold"],
                                    "respawn_region": "greenvale_village",
                                    "x": 176.0,
                                    "y": 154.0,
                                    "hp_after": session.current_hp,
                                    "max_hp": session.max_hp,
                                },
                            }
                        )

            elif event_type == "quick_use_item":
                item_code = str(payload.get("item_code", ""))
                try:
                    use_res = room.action_combat.process_quick_use_item(session, item_code)
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue
                await room.broadcast(
                    {"type": "quick_item_used", "req_id": req_id, "payload": use_res}
                )

            elif event_type == "player_revive":
                partner_s = room.get_partner(account_id)
                if partner_s is None:
                    await _send_error(websocket, "PARTNER_OFFLINE", "Tidak ada rekan online untuk dihidupkan.", req_id)
                    continue
                try:
                    rev_res = room.action_combat.process_player_revive(session, partner_s)
                except AppError as exc:
                    await _send_error(websocket, exc.code, exc.message, req_id)
                    continue
                await room.broadcast(
                    {"type": "player_revived", "req_id": req_id, "payload": rev_res}
                )

            elif event_type == "boss_assist_teleport":
                # AC-005 (Revisi 1C): Teleport langsung ke ruang Boss tempat rekan bertarung
                assist = room.active_boss_assist
                if assist is None:
                    await _send_error(websocket, "NO_ACTIVE_BOSS", "Tidak ada pertarungan Boss aktif saat ini.", req_id)
                    continue
                boss_floor = max(1, min(15, int(assist.get("floor", 5))))
                session.return_region = session.region
                session.return_x = session.x
                session.return_y = session.y
                session.region = "ancient_depths"
                session.dungeon_floor = boss_floor
                session.x = 92.0
                session.y = 148.0
                session.is_moving = False

                await _persist_character_position(
                    session.character_id,
                    session.region,
                    session.x,
                    session.y,
                )
                region_payload = {
                    "character_id": str(session.character_id),
                    "name": session.name,
                    "region": "ancient_depths",
                    "x": session.x,
                    "y": session.y,
                    "dungeon_floor": boss_floor,
                    "customization": dict(session.customization),
                    "equipped_weapon": session.equipped_weapon,
                    "online": True,
                }
                await room.broadcast(
                    {"type": "partner_region_changed", "payload": region_payload},
                    exclude_account_id=account_id,
                )
                mobs_snapshot = room.action_combat.list_zone_mobs_public("ancient_depths", boss_floor)
                await room.send_to_account(
                    account_id,
                    {
                        "type": "boss_assist_teleported",
                        "req_id": req_id,
                        "payload": {
                            "region": "ancient_depths",
                            "floor": boss_floor,
                            "spawn_x": session.x,
                            "spawn_y": session.y,
                            "boss_name": str(assist.get("boss_name", "Boss")),
                            "mobs": mobs_snapshot,
                        },
                    },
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
