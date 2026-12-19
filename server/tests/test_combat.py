"""Unit test untuk Turn-Based Combat Engine (Tiket T-009: 1C, 3A, 5A)."""

import random
import pytest

from app.core.errors import AppError
from app.game_server.combat_engine import Combatant, create_battle


def _make_player(actor_id: str, name: str, **overrides) -> Combatant:
    defaults = dict(
        actor_id=actor_id,
        name=name,
        is_player=True,
        max_hp=180,
        current_hp=180,
        atk=40,
        defense=12,
        agi=10,
        crit_chance=0.0,
        personal_gold=200,
    )
    defaults.update(overrides)
    return Combatant(**defaults)


def test_turn_order_by_agi_and_rejects_wrong_turn() -> None:
    """Urutan giliran ditentukan AGI tertinggi dan aktor non-aktif ditolak."""
    p1 = _make_player("p1", "Aoi", agi=12)
    p2 = _make_player("p2", "Ren", agi=6)
    battle = create_battle(initiator=p1, monster_codes=["forest_slime"], partner_same_area=p2)

    assert battle.active_actor_id == "p1"
    with pytest.raises(AppError) as err:
        battle.process_player_action("p2", "attack")
    assert err.value.code == "NOT_YOUR_TURN"


def test_defend_reduces_damage_by_50_percent() -> None:
    """Perintah defend mengurangi damage serangan monster sebesar 50%."""
    p1 = _make_player("p1", "Aoi", agi=10, defense=10, current_hp=100, max_hp=100)
    battle = create_battle(initiator=p1, monster_codes=["shadow_wolf"])
    for e in battle.enemies.values():
        e.crit_chance = 0.0
    rng = random.Random(42)

    res = battle.process_player_action("p1", "defend", rng=rng)
    enemy_hits = [e for e in res["events"] if e["actor_id"] != "p1"]
    assert len(enemy_hits) == 1
    # Shadow Wolf atk=22, p1 def=10 -> base = 22 - 5 = 17; defend 50% -> 8
    assert enemy_hits[0]["damage"] == 8
    assert p1.current_hp == 92


def test_escape_allowed_on_normal_and_rejected_on_boss() -> None:
    """Escape berhasil di monster normal tetapi ditolak pada Boss Lantai 5."""
    p1 = _make_player("p1", "Aoi", agi=15)
    normal_battle = create_battle(initiator=p1, monster_codes=["forest_slime"])
    res = normal_battle.process_player_action("p1", "escape")
    assert normal_battle.status == "escaped"
    assert res["ended"]["outcome"] == "escaped"

    boss_battle = create_battle(initiator=p1, monster_codes=["ancient_guardian"], floor=5)
    assert boss_battle.is_boss is True
    with pytest.raises(AppError) as err:
        boss_battle.process_player_action("p1", "escape")
    assert err.value.code == "CANNOT_ESCAPE_BOSS"


def test_1c_gabung_bantu_and_3a_individual_rewards() -> None:
    """1C: Rekan gabung di tengah battle & dikembalikan ke posisi awal; 3A: Full EXP & Individual Drop."""
    p1 = _make_player("p1", "Aoi", agi=12, atk=90)
    p2 = _make_player(
        "p2",
        "Ren",
        agi=8,
        atk=90,
        return_region="greenvale_village",
        return_x=120.0,
        return_y=84.0,
    )
    battle = create_battle(initiator=p1, monster_codes=["forest_slime"])
    battle.add_assist_participant(p2)

    res = battle.process_player_action("p1", "attack", rng=random.Random(1))
    assert battle.status == "victory"
    ended = res["ended"]
    assert ended["outcome"] == "victory"
    # 3A: Kedua pemain mendapat Full EXP (45) dan Full Gold (20)
    assert ended["rewards_by_player"]["p1"]["exp_gained"] == 45
    assert ended["rewards_by_player"]["p2"]["exp_gained"] == 45
    assert ended["rewards_by_player"]["p1"]["gold_gained"] == 20
    assert ended["rewards_by_player"]["p2"]["gold_gained"] == 20
    # 1C: Posisi kembali rekan tercatat
    assert ended["return_positions"]["p2"] == {
        "region": "greenvale_village",
        "x": 120.0,
        "y": 84.0,
    }


def test_5a_coop_revive_and_defeat_soft_penalty() -> None:
    """5A: Revive Herb membangkitkan rekan KO (50% HP); jika semua kalah kehilangan 5% Personal Gold."""
    p1 = _make_player("p1", "Aoi", agi=12, current_hp=100, max_hp=100, personal_gold=200)
    p2 = _make_player("p2", "Ren", agi=8, current_hp=0, max_hp=160, personal_gold=400)
    battle = create_battle(initiator=p1, monster_codes=["forest_slime"], partner_same_area=p2)

    assert p2.is_ko is True
    res = battle.process_player_action(
        "p1", "item", target_id="p2", item_code="revive_herb", rng=random.Random(10)
    )
    assert p2.is_ko is False
    assert p2.current_hp == 80  # 50% of 160

    # Uji kekalahan total -> 5% Personal Gold hilang, respawn di greenvale_village
    p3 = _make_player("p3", "Solo", agi=10, current_hp=1, max_hp=100, defense=0, personal_gold=200)
    defeat_battle = create_battle(initiator=p3, monster_codes=["shadow_wolf"])
    res_defeat = defeat_battle.process_player_action("p3", "defend", rng=random.Random(2))
    assert defeat_battle.status == "defeat"
    penalty = res_defeat["ended"]["penalties_by_player"]["p3"]
    assert penalty["gold_lost"] == 10  # 5% of 200
    assert penalty["respawn_region"] == "greenvale_village"


def test_status_effects_poison_and_atk_buff_with_boss2() -> None:
    """Status effect poison mengurangi 8% Max HP per tick dan atk_buff meningkatkan ATK +25%."""
    p1 = _make_player("p1", "Aoi", agi=15, max_hp=100, current_hp=100, atk=40)
    battle = create_battle(initiator=p1, monster_codes=["obsidian_knight"], floor=10)
    assert battle.is_boss is True

    battle.apply_status_effect("p1", "poison", turns=2)
    battle.apply_status_effect("p1", "atk_buff", turns=2)
    ticks = battle.tick_status_effects(p1)
    assert len(ticks) == 1
    assert ticks[0]["effect"] == "poison"
    assert ticks[0]["damage"] == 8
    assert p1.current_hp == 92
    assert p1.status_effects["poison"] == 1
    assert p1.status_effects["atk_buff"] == 1
