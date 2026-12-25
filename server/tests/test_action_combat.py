"""Unit tests untuk Real-Time Action RPG Combat Hybrid Authoritative (AC-004 & AC-005).

Memverifikasi:
- Spawn mob deterministik Whispering Forest & Ancient Depths Lt. 1-15 + 3 Boss (Lt. 5/10/15)
- Validasi cooldown serangan, Combat Stamina & regenerasi pasif, jarak serangan (anti-cheat)
- Pembagian Individual Drop & Full EXP (3A) untuk 2 pemain yang berkontribusi membunuh mob/Boss
- Auto-respawn monster hutan setelah 14 detik
- Quick-slot item allowlist, pemulihan HP/Stamina, serta buff & kedaluwarsa Turnip Soup
- I-frames damage monster, status Downed/KO, Co-op Revive Herb (5A), & Soft Death Penalty -5% Gold
- Isolasi ActionCombatManager & active_boss_assist (1C) per WorldRoom
"""

from dataclasses import dataclass
import random
import uuid

import pytest

from app.core.errors import AppError
from app.game_server.action_combat_engine import (
    ATTACK_STAMINA_COST,
    FOREST_RESPAWN_SECONDS,
    MIN_ATTACK_INTERVAL_SEC,
    PLAYER_IFRAME_SEC,
    ActionCombatManager,
    get_dungeon_floor_monster_code,
)
from app.game_server.room_manager import RoomManager


@dataclass
class DummySession:
    character_id: uuid.UUID
    name: str
    region: str = "whispering_forest"
    x: float = 190.0
    y: float = 128.0
    max_hp: int = 120
    current_hp: int = 120
    max_stamina: float = 100.0
    stamina: float = 100.0
    is_downed: bool = False
    atk_buff: int = 0
    def_buff: int = 0
    buff_until_mono: float = 0.0
    last_attack_ts: float = 0.0
    last_hurt_ts: float = 0.0
    last_stamina_ts: float = 0.0
    dungeon_floor: int = 1


def _make_session(name: str, region: str = "whispering_forest", x: float = 190.0, y: float = 128.0) -> DummySession:
    return DummySession(
        character_id=uuid.uuid4(),
        name=name,
        region=region,
        x=x,
        y=y,
        last_stamina_ts=100.0,
    )


def test_zone_spawns_and_dungeon_boss_mapping() -> None:
    mgr = ActionCombatManager()
    forest = mgr.list_zone_mobs_public("whispering_forest", 0, now_mono=100.0)
    assert [m["mob_id"] for m in forest] == [
        "wf_slime_1",
        "wf_wolf_1",
        "wf_slime_2",
        "wf_blue_slime_1",
        "wf_archer_1",
    ]
    assert all(m["alive"] is True for m in forest)

    assert get_dungeon_floor_monster_code(1) == "cave_golem"
    assert get_dungeon_floor_monster_code(5) == "ancient_guardian"
    assert get_dungeon_floor_monster_code(7) == "crystal_spider"
    assert get_dungeon_floor_monster_code(10) == "obsidian_knight"
    assert get_dungeon_floor_monster_code(12) == "void_stalker"
    assert get_dungeon_floor_monster_code(15) == "abyssal_overlord"

    boss_zone = mgr.list_zone_mobs_public("ancient_depths", 5, now_mono=100.0)
    assert len(boss_zone) == 1
    assert boss_zone[0]["mob_id"] == "ad_f5_guard"
    assert boss_zone[0]["code"] == "ancient_guardian"
    assert boss_zone[0]["is_boss"] is True


def test_attack_cooldown_stamina_regen_and_range_guard() -> None:
    mgr = ActionCombatManager()
    p1 = _make_session("Aria", x=190.0, y=128.0)
    stats = {"physical_atk": 22, "defense": 6, "crit_chance": 0.15}
    rng = random.Random(42)

    # Serangan pertama berhasil & memotong stamina
    res1 = mgr.process_player_attack(
        p1, stats, "whispering_forest", 0, "right", ["wf_slime_1"], now_mono=101.0, rng=rng
    )
    assert len(res1["hits"]) == 1
    assert res1["stamina_after"] == pytest.approx(100.0 - ATTACK_STAMINA_COST, abs=0.2)

    # Serangan terlalu cepat -> ATTACK_COOLDOWN
    with pytest.raises(AppError) as exc_cd:
        mgr.process_player_attack(
            p1, stats, "whispering_forest", 0, "right", ["wf_slime_1"],
            now_mono=101.0 + (MIN_ATTACK_INTERVAL_SEC * 0.5), rng=rng
        )
    assert exc_cd.value.code == "ATTACK_COOLDOWN"

    # Target di luar jarak serang (> 105px) diabaikan server
    p1.x = 20.0
    p1.y = 20.0
    res_far = mgr.process_player_attack(
        p1, stats, "whispering_forest", 0, "right", ["wf_wolf_1"], now_mono=102.0, rng=rng
    )
    assert res_far["hits"] == []

    # Stamina habis -> LOW_STAMINA, lalu pulih kembali setelah jeda waktu
    p1.stamina = 10.0
    p1.last_stamina_ts = 102.0
    with pytest.raises(AppError) as exc_sta:
        mgr.process_player_attack(
            p1, stats, "whispering_forest", 0, "right", ["wf_slime_1"], now_mono=102.35, rng=rng
        )
    assert exc_sta.value.code == "LOW_STAMINA"

    # Setelah menunggu 2 detik tanpa menyerang, stamina pulih penuh/cukup
    mgr.regen_session_vitals(p1, now_mono=104.5)
    assert p1.stamina >= ATTACK_STAMINA_COST


def test_coop_3a_individual_drop_full_exp_and_forest_respawn() -> None:
    mgr = ActionCombatManager()
    p1 = _make_session("Aria", x=190.0, y=128.0)
    p2 = _make_session("Bima", x=198.0, y=130.0)
    stats_mid = {"physical_atk": 28, "defense": 6, "crit_chance": 0.0}
    stats_finisher = {"physical_atk": 120, "defense": 6, "crit_chance": 0.0}
    rng = random.Random(7)

    # P1 melukai slime terlebih dahulu
    r1 = mgr.process_player_attack(
        p1, stats_mid, "whispering_forest", 0, "right", ["wf_slime_1"], now_mono=101.0, rng=rng
    )
    assert len(r1["hits"]) == 1
    assert r1["killed"] == []

    # P2 menghabisi slime -> keduanya menerima Full EXP & Gold (aturan 3A)
    r2 = mgr.process_player_attack(
        p2, stats_finisher, "whispering_forest", 0, "left", ["wf_slime_1"], now_mono=101.5, rng=rng
    )
    assert len(r2["killed"]) == 1
    kill = r2["killed"][0]
    assert set(kill["contributors"]) == {str(p1.character_id), str(p2.character_id)}
    rewards = kill["rewards_by_character"]
    assert rewards[str(p1.character_id)]["exp"] == rewards[str(p2.character_id)]["exp"] > 0
    assert rewards[str(p1.character_id)]["gold"] == rewards[str(p2.character_id)]["gold"] > 0

    # Sebelum 14 detik mob masih mati; setelah 14 detik auto-respawn penuh
    before_respawn = mgr.get_or_spawn_zone("whispering_forest", 0, now_mono=101.5 + FOREST_RESPAWN_SECONDS - 1.0)
    assert before_respawn["wf_slime_1"].alive is False
    after_respawn = mgr.get_or_spawn_zone("whispering_forest", 0, now_mono=101.5 + FOREST_RESPAWN_SECONDS + 0.1)
    assert after_respawn["wf_slime_1"].alive is True
    assert after_respawn["wf_slime_1"].hp == after_respawn["wf_slime_1"].max_hp


def test_boss_engage_detection_on_floor_5() -> None:
    mgr = ActionCombatManager()
    p1 = _make_session("Aria", region="ancient_depths", x=275.0, y=148.0)
    p1.dungeon_floor = 5
    stats = {"physical_atk": 35, "defense": 8, "crit_chance": 0.1}
    res = mgr.process_player_attack(
        p1, stats, "ancient_depths", 5, "right", ["ad_f5_guard"], now_mono=101.0, rng=random.Random(1)
    )
    assert res["boss_engaged"] is not None
    assert res["boss_engaged"].code == "ancient_guardian"
    assert res["boss_engaged"].is_boss is True


def test_quick_use_item_buff_expiry_and_allowlist() -> None:
    mgr = ActionCombatManager()
    p1 = _make_session("Aria")
    p1.current_hp = 50
    p1.stamina = 20.0
    p1.last_stamina_ts = 101.0

    # Item tidak dikenal ditolak
    with pytest.raises(AppError) as exc_bad:
        mgr.process_quick_use_item(p1, "god_mode_elixir", now_mono=101.0)
    assert exc_bad.value.code == "INVALID_QUICK_ITEM"

    # Turnip Soup memulihkan HP + Stamina + memberi buff ATK/DEF selama 25 detik
    soup = mgr.process_quick_use_item(p1, "turnip_soup", now_mono=101.0)
    assert soup["hp_after"] == 80
    assert soup["stamina_after"] == pytest.approx(85.0, abs=0.2)
    assert p1.atk_buff == 6
    assert p1.def_buff == 4

    # Setelah 26 detik buff kedaluwarsa
    mgr.regen_session_vitals(p1, now_mono=127.0)
    assert p1.atk_buff == 0
    assert p1.def_buff == 0


def test_player_damaged_iframes_downed_revive_and_soft_death_5a() -> None:
    mgr = ActionCombatManager()
    p1 = _make_session("Aria", x=190.0, y=128.0)
    p2 = _make_session("Bima", x=210.0, y=132.0)
    stats = {"defense": 4}

    # Pastikan zona hutan sudah terbentuk
    mgr.get_or_spawn_zone("whispering_forest", 0, now_mono=100.0)

    # Damage pertama masuk
    d1 = mgr.process_player_damaged(p1, stats, "whispering_forest", 0, "wf_wolf_1", now_mono=101.0)
    assert d1["applied"] is True
    assert d1["hp_after"] < 120

    # Damage kedua di dalam jendela i-frames ditolak
    d2 = mgr.process_player_damaged(
        p1, stats, "whispering_forest", 0, "wf_wolf_1", now_mono=101.0 + (PLAYER_IFRAME_SEC * 0.5)
    )
    assert d2["applied"] is False
    assert d2["reason"] == "iframes"

    # Tumbangkan P1
    p1.current_hp = 2
    d3 = mgr.process_player_damaged(p1, stats, "whispering_forest", 0, "wf_wolf_1", now_mono=103.0)
    assert d3["applied"] is True
    assert d3["is_downed"] is True
    assert p1.is_downed is True

    # P1 yang tumbang tidak boleh menyerang
    with pytest.raises(AppError) as exc_down:
        mgr.process_player_attack(p1, {"physical_atk": 20}, "whispering_forest", 0, "down", ["wf_wolf_1"], now_mono=104.0)
    assert exc_down.value.code == "PLAYER_DOWNED"

    # P2 terlalu jauh -> ditolak
    p2.x = 420.0
    with pytest.raises(AppError) as exc_far:
        mgr.process_player_revive(p2, p1, now_mono=104.5)
    assert exc_far.value.code == "TOO_FAR_TO_REVIVE"

    # P2 mendekat -> Revive Herb berhasil & HP P1 bangkit 50% (60/120)
    p2.x = 205.0
    rev = mgr.process_player_revive(p2, p1, now_mono=105.0)
    assert rev["hp_after"] == 60
    assert p1.is_downed is False

    # Soft Death Penalty 5A: potong 5% Personal Gold
    penalty, remaining = ActionCombatManager.compute_soft_death_penalty(250)
    assert penalty == 12
    assert remaining == 238
    assert ActionCombatManager.compute_soft_death_penalty(0) == (0, 0)


def test_world_room_has_isolated_action_combat_and_boss_assist_slot() -> None:
    rm = RoomManager()
    w1 = uuid.uuid4()
    w2 = uuid.uuid4()
    room1 = rm.get_or_create_room(w1)
    room2 = rm.get_or_create_room(w2)

    assert room1.action_combat is not room2.action_combat
    assert room1.active_boss_assist is None
    room1.active_boss_assist = {
        "boss_code": "ancient_guardian",
        "boss_name": "Ancient Guardian",
        "floor": 5,
    }
    assert room2.active_boss_assist is None
