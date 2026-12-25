"""Unit tests untuk Action Combat v2 (AC-009 & AC-010):
- Variasi monster baru (blue_slime, goblin_archer, fire_slime, goblin_shaman)
- Gelombang multi-mob deterministik Ancient Depths Lt. 1-15, Elite aura, & scaling progresif
- Boss Phase 2 Enrage pada HP <= 50%
- Validasi multi-mob floor clear (`zone_cleared` & `remaining_mobs`)
- Skill & Magic otoritatif server (`whirlwind`, `fireball`, `healing_light`)
- Syarat INT >= 10, konsumsi & regenerasi MP, cooldown skill, anti-cheat Fireball impact_only
- Co-op Healing Light memulihkan rekan hidup yang dekat tanpa memulihkan rekan tumbang/jauh
"""

from dataclasses import dataclass, field
import random
import uuid

import pytest

from app.core.errors import AppError
from app.game_server.action_combat_engine import (
    BOSS_PHASE_2_ATK_MULT,
    MAGIC_MIN_INT,
    MP_REGEN_DELAY_SEC,
    SKILL_DEFINITIONS,
    ActionCombatManager,
    compute_depth_scaling,
    get_dungeon_floor_wave_blueprint,
)


@dataclass
class DummySessionV2:
    character_id: uuid.UUID
    name: str
    region: str = "whispering_forest"
    x: float = 280.0
    y: float = 148.0
    max_hp: int = 160
    current_hp: int = 160
    max_mp: float = 114.0
    current_mp: float = 114.0
    mp_regen_rate: float = 8.5
    int_stat: int = 10
    max_stamina: float = 100.0
    stamina: float = 100.0
    is_downed: bool = False
    atk_buff: int = 0
    def_buff: int = 0
    buff_until_mono: float = 0.0
    last_attack_ts: float = 0.0
    last_hurt_ts: float = 0.0
    last_stamina_ts: float = 100.0
    last_mp_ts: float = 100.0
    last_mp_cast_ts: float = 0.0
    skill_cooldowns: dict[str, float] = field(default_factory=dict)
    pending_fireball_until: float = 0.0
    pending_fireball_hits_left: int = 0
    dungeon_floor: int = 1


def _make_v2_session(
    name: str,
    region: str = "ancient_depths",
    floor: int = 1,
    x: float = 280.0,
    y: float = 148.0,
    int_stat: int = 10,
) -> DummySessionV2:
    return DummySessionV2(
        character_id=uuid.uuid4(),
        name=name,
        region=region,
        x=x,
        y=y,
        int_stat=int_stat,
        dungeon_floor=floor,
    )


def test_dungeon_multi_mob_waves_elites_and_progressive_scaling() -> None:
    mgr = ActionCombatManager()

    # Cek semua 15 lantai terdefinisi deterministik & jumlah mob meningkat bertahap
    for floor in range(1, 16):
        bp = get_dungeon_floor_wave_blueprint(floor)
        assert len(bp) >= 1
        zone = mgr.list_zone_mobs_public("ancient_depths", floor, now_mono=100.0)
        assert len(zone) == len(bp)
        assert all(m["alive"] is True for m in zone)

    # Lt. 1 memiliki 2 mob; Lt. 4 memiliki 3 mob + Elite; Lt. 14 memiliki 4 mob + Elite
    f1 = mgr.list_zone_mobs_public("ancient_depths", 1, now_mono=100.0)
    f4 = mgr.list_zone_mobs_public("ancient_depths", 4, now_mono=100.0)
    f14 = mgr.list_zone_mobs_public("ancient_depths", 14, now_mono=100.0)
    assert len(f1) == 2
    assert len(f4) == 3
    assert any(m["is_elite"] is True for m in f4)
    assert len(f14) == 4
    assert sum(1 for m in f14 if m["is_elite"]) >= 2

    # Cek formula scaling progresif: semakin dalam lantai & Elite -> HP/ATK/reward naik
    s_f1 = compute_depth_scaling(1, is_boss=False, is_elite=False)
    s_f10 = compute_depth_scaling(10, is_boss=False, is_elite=False)
    s_f10_elite = compute_depth_scaling(10, is_boss=False, is_elite=True)
    assert s_f10["hp_mult"] > s_f1["hp_mult"]
    assert s_f10_elite["hp_mult"] > s_f10["hp_mult"]
    assert s_f10_elite["reward_mult"] > s_f10["reward_mult"]

    # Monster baru AC-009 hadir di Whispering Forest & Ancient Depths
    forest_codes = {m["code"] for m in mgr.list_zone_mobs_public("whispering_forest", 0, now_mono=100.0)}
    assert {"forest_slime", "shadow_wolf", "blue_slime", "goblin_archer"}.issubset(forest_codes)
    f6_codes = {m["code"] for m in mgr.list_zone_mobs_public("ancient_depths", 6, now_mono=100.0)}
    f7_codes = {m["code"] for m in mgr.list_zone_mobs_public("ancient_depths", 7, now_mono=100.0)}
    assert "fire_slime" in f6_codes
    assert "goblin_shaman" in f7_codes


def test_boss_phase_2_enrage_and_multi_mob_floor_clear_gating() -> None:
    mgr = ActionCombatManager()
    p1 = _make_v2_session("Aria", region="ancient_depths", floor=5, x=280.0, y=148.0)
    rng = random.Random(10)

    # Boss Lt.5 (Ancient Guardian, max_hp 320): 1 serangan besar turunkan HP <= 50% -> Phase 2 Enrage!
    zone5 = mgr.get_or_spawn_zone("ancient_depths", 5, now_mono=100.0)
    boss = zone5["ad_f5_guard"]
    base_atk = boss.atk
    assert boss.phase == 1 and boss.enraged is False

    res = mgr.process_player_attack(
        p1,
        {"physical_atk": 185, "crit_chance": 0.0},
        "ancient_depths",
        5,
        "right",
        ["ad_f5_guard"],
        now_mono=101.0,
        rng=rng,
    )
    assert len(res["hits"]) == 1
    assert res["hits"][0]["phase"] == 2
    assert res["hits"][0]["enraged"] is True
    assert res["hits"][0]["phase_changed"] is True
    assert boss.atk >= int(round(base_atk * BOSS_PHASE_2_ATK_MULT))

    # Multi-mob Lt.1: membunuh 1 dari 2 mob belum membuka lantai; membunuh mob ke-2 baru zone_cleared=True
    p1.dungeon_floor = 1
    p1.stamina = 100.0
    p1.x, p1.y = 286.0, 148.0
    k1 = mgr.process_player_attack(
        p1,
        {"physical_atk": 320, "crit_chance": 0.0},
        "ancient_depths",
        1,
        "right",
        ["ad_f1_guard"],
        now_mono=102.0,
        rng=rng,
    )
    assert len(k1["killed"]) == 1
    assert k1["killed"][0]["remaining_mobs"] == 1
    assert k1["killed"][0]["zone_cleared"] is False
    assert mgr.is_zone_cleared("ancient_depths", 1, now_mono=102.0) is False

    p1.x, p1.y = 240.0, 185.0
    k2 = mgr.process_player_attack(
        p1,
        {"physical_atk": 320, "crit_chance": 0.0},
        "ancient_depths",
        1,
        "down",
        ["ad_f1_m2"],
        now_mono=103.0,
        rng=rng,
    )
    assert len(k2["killed"]) == 1
    assert k2["killed"][0]["remaining_mobs"] == 0
    assert k2["killed"][0]["zone_cleared"] is True
    assert mgr.is_zone_cleared("ancient_depths", 1, now_mono=103.0) is True


def test_skill_validation_int_gate_mp_regen_and_fireball_impact() -> None:
    mgr = ActionCombatManager()
    mage = _make_v2_session("Aria", region="ancient_depths", floor=1, x=260.0, y=160.0, int_stat=12)
    warrior = _make_v2_session("Bima", region="ancient_depths", floor=1, x=260.0, y=160.0, int_stat=6)
    rng = random.Random(21)

    # Skill tak dikenal ditolak
    with pytest.raises(AppError) as exc_bad:
        mgr.process_player_skill(
            mage, {"magic_atk": 40}, "ancient_depths", 1, "meteor_hack", "right", [], int_stat=12, now_mono=101.0, rng=rng
        )
    assert exc_bad.value.code == "INVALID_SKILL"

    # Warrior dengan INT < 10 ditolak untuk Fireball & Healing Light, tapi boleh Whirlwind!
    assert warrior.int_stat < MAGIC_MIN_INT
    with pytest.raises(AppError) as exc_int:
        mgr.process_player_skill(
            warrior, {"magic_atk": 25}, "ancient_depths", 1, "fireball", "right", [], int_stat=6, now_mono=101.0, rng=rng
        )
    assert exc_int.value.code == "MAGIC_INT_REQUIRED"

    ww = mgr.process_player_skill(
        warrior,
        {"physical_atk": 30, "crit_chance": 0.0},
        "ancient_depths",
        1,
        "whirlwind",
        "right",
        ["ad_f1_guard", "ad_f1_m2"],
        int_stat=6,
        now_mono=101.0,
        rng=rng,
    )
    assert len(ww["hits"]) == 2
    assert ww["stamina_after"] == pytest.approx(100.0 - SKILL_DEFINITIONS["whirlwind"]["cost"], abs=0.2)

    # Cooldown Whirlwind menolak spam
    with pytest.raises(AppError) as exc_cd:
        mgr.process_player_skill(
            warrior,
            {"physical_atk": 30},
            "ancient_depths",
            1,
            "whirlwind",
            "right",
            ["ad_f1_guard"],
            int_stat=6,
            now_mono=102.0,
            rng=rng,
        )
    assert exc_cd.value.code == "SKILL_COOLDOWN"

    # Anti-cheat: Fireball impact_only tanpa cast aktif ditolak
    with pytest.raises(AppError) as exc_no_proj:
        mgr.process_player_skill(
            mage,
            {"magic_atk": 45},
            "ancient_depths",
            1,
            "fireball",
            "right",
            ["ad_f1_guard"],
            int_stat=12,
            impact_only=True,
            now_mono=101.0,
            rng=rng,
        )
    assert exc_no_proj.value.code == "NO_ACTIVE_PROJECTILE"

    # Mage cast Fireball (memotong MP & set proyektil aktif), lalu impact_only meledakkan target tanpa potong MP lagi
    cast_res = mgr.process_player_skill(
        mage,
        {"magic_atk": 45, "crit_chance": 0.0},
        "ancient_depths",
        1,
        "fireball",
        "right",
        [],
        int_stat=12,
        impact_only=False,
        now_mono=101.0,
        rng=rng,
    )
    mp_after_cast = cast_res["mp_after"]
    assert mp_after_cast == pytest.approx(114.0 - SKILL_DEFINITIONS["fireball"]["cost"], abs=0.2)

    impact_res = mgr.process_player_skill(
        mage,
        {"magic_atk": 45, "crit_chance": 0.0},
        "ancient_depths",
        1,
        "fireball",
        "right",
        ["ad_f1_guard"],
        int_stat=12,
        impact_only=True,
        now_mono=101.4,
        rng=rng,
    )
    assert len(impact_res["hits"]) == 1
    assert impact_res["hits"][0]["skill_code"] == "fireball"
    assert impact_res["mp_after"] == pytest.approx(mp_after_cast, abs=0.2)

    # MP tidak pulih selama jeda MP_REGEN_DELAY_SEC, tetapi pulih setelah 2 detik
    mgr.regen_session_vitals(mage, now_mono=101.0 + MP_REGEN_DELAY_SEC + 2.0)
    assert mage.current_mp > mp_after_cast


def test_coop_healing_light_heals_nearby_alive_partner_only() -> None:
    mgr = ActionCombatManager()
    healer = _make_v2_session("Aria", region="ancient_depths", floor=3, x=200.0, y=150.0, int_stat=12)
    partner = _make_v2_session("Bima", region="ancient_depths", floor=3, x=245.0, y=160.0, int_stat=5)
    healer.current_hp = 80
    partner.current_hp = 70
    rng = random.Random(99)

    res = mgr.process_player_skill(
        healer,
        {"magic_atk": 40, "crit_chance": 0.0},
        "ancient_depths",
        3,
        "healing_light",
        "down",
        [],
        partner_session=partner,
        int_stat=12,
        now_mono=101.0,
        rng=rng,
    )
    assert len(res["healed_players"]) == 2
    assert healer.current_hp > 80
    assert partner.current_hp > 70

    # Rekan yang sedang Downed TIDAK dihidupkan oleh Healing Light (wajib Revive Herb 5A)
    partner.current_hp = 0
    partner.is_downed = True
    healer.current_hp = 90
    res2 = mgr.process_player_skill(
        healer,
        {"magic_atk": 40, "crit_chance": 0.0},
        "ancient_depths",
        3,
        "healing_light",
        "down",
        [],
        partner_session=partner,
        int_stat=12,
        now_mono=112.0,
        rng=rng,
    )
    assert len(res2["healed_players"]) == 1
    assert partner.is_downed is True
    assert partner.current_hp == 0
