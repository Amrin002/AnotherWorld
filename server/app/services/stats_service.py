"""Layanan perhitungan statistik turunan, EXP curve, leveling, dan alokasi atribut (Tiket T-007)."""

from functools import lru_cache
import json
from pathlib import Path
from typing import Any

from app.core.errors import AppError
from app.models.character import Character

FORMULAS_PATH = Path(__file__).resolve().parents[2] / "config" / "formulas.json"


@lru_cache(maxsize=1)
def load_formulas() -> dict[str, Any]:
    """Membaca dan meng-cache konfigurasi rumus dari server/config/formulas.json."""
    with FORMULAS_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def exp_required_for_next_level(level: int, use_mvp_cap: bool = True) -> int:
    """Menghitung kebutuhan EXP untuk naik dari `level` ke `level + 1`."""
    formulas = load_formulas()
    cap = int(formulas["mvp_max_level"] if use_mvp_cap else formulas["max_level"])
    if level >= cap:
        return 0
    return 50 * level * (level + 1)


def compute_derived_stats(
    character: Character,
    weapon_atk: int = 0,
    weapon_matk: int = 0,
    armor_def: int = 0,
) -> dict[str, int | float | bool]:
    """Menghitung statistik turunan 100% di server berdasarkan formulas.json."""
    formulas = load_formulas()
    max_hp = int(
        formulas["base_hp"]
        + (character.level * formulas["hp_per_level"])
        + (character.vit * formulas["hp_per_vit"])
    )
    max_mp = int(
        formulas.get("base_mp", 30)
        + (character.level * formulas.get("mp_per_level", 4))
        + (character.int_stat * formulas.get("mp_per_int", 8))
    )
    mp_regen = round(
        float(formulas.get("mp_regen_base", 4.0))
        + (character.int_stat * float(formulas.get("mp_regen_per_int", 0.45))),
        2,
    )
    magic_min_int = int(formulas.get("magic_min_int", 10))
    can_use_magic = character.int_stat >= magic_min_int
    physical_atk = 10 + int(character.str * formulas["atk_per_str"]) + weapon_atk
    magic_atk = 10 + int(character.int_stat * formulas["matk_per_int"]) + weapon_matk
    defense = 5 + int(character.vit * formulas["def_per_vit"]) + armor_def
    raw_crit = formulas["base_crit_chance"] + (character.luk * formulas["crit_per_luk"])
    crit_chance = round(min(float(formulas["max_crit_chance"]), raw_crit), 4)

    return {
        "max_hp": max_hp,
        "max_mp": max_mp,
        "mp_regen": mp_regen,
        "magic_min_int": magic_min_int,
        "can_use_magic": can_use_magic,
        "physical_atk": physical_atk,
        "magic_atk": magic_atk,
        "defense": defense,
        "crit_chance": crit_chance,
    }


def apply_exp(
    character: Character,
    gained_exp: int,
    use_mvp_cap: bool = True,
) -> dict[str, int]:
    """Menambahkan EXP dan memproses level-up (+5 stat_points per level, HP penuh)."""
    if gained_exp < 0:
        raise AppError(
            status_code=400,
            code="INVALID_EXP",
            message="EXP yang ditambahkan tidak boleh bernilai negatif.",
        )

    formulas = load_formulas()
    cap = int(formulas["mvp_max_level"] if use_mvp_cap else formulas["max_level"])
    points_per_level = int(formulas["stat_points_per_level"])

    if character.level >= cap:
        character.exp = 0
        return {
            "levels_gained": 0,
            "new_level": character.level,
            "stat_points_gained": 0,
            "exp_to_next_level": 0,
        }

    character.exp += gained_exp
    levels_gained = 0

    while character.level < cap:
        needed = exp_required_for_next_level(character.level, use_mvp_cap=use_mvp_cap)
        if needed <= 0 or character.exp < needed:
            break
        character.exp -= needed
        character.level += 1
        character.stat_points += points_per_level
        levels_gained += 1

    if character.level >= cap:
        character.exp = 0

    if levels_gained > 0:
        derived = compute_derived_stats(character)
        character.current_hp = int(derived["max_hp"])

    return {
        "levels_gained": levels_gained,
        "new_level": character.level,
        "stat_points_gained": levels_gained * points_per_level,
        "exp_to_next_level": exp_required_for_next_level(
            character.level, use_mvp_cap=use_mvp_cap
        ),
    }


def allocate_stat_points(
    character: Character,
    str_add: int = 0,
    vit_add: int = 0,
    agi_add: int = 0,
    int_add: int = 0,
    luk_add: int = 0,
) -> dict[str, Any]:
    """Memvalidasi dan menerapkan alokasi stat_points ke 5 atribut utama."""
    values = (str_add, vit_add, agi_add, int_add, luk_add)
    if any(v < 0 for v in values):
        raise AppError(
            status_code=400,
            code="INVALID_STAT_ALLOCATION",
            message="Nilai alokasi stat tidak boleh negatif.",
        )

    total = sum(values)
    if total <= 0:
        raise AppError(
            status_code=400,
            code="INVALID_STAT_ALLOCATION",
            message="Minimal alokasikan 1 stat point.",
        )

    if total > character.stat_points:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_STAT_POINTS",
            message="Stat points yang tersedia tidak mencukupi.",
        )

    formulas = load_formulas()
    character.stat_points -= total
    character.str += str_add
    character.vit += vit_add
    character.agi += agi_add
    character.int_stat += int_add
    character.luk += luk_add

    derived = compute_derived_stats(character)
    if vit_add > 0:
        hp_gain = int(vit_add * formulas["hp_per_vit"])
        character.current_hp = min(int(derived["max_hp"]), character.current_hp + hp_gain)

    return {
        "stat_points_remaining": character.stat_points,
        "stats": {
            "str": character.str,
            "vit": character.vit,
            "agi": character.agi,
            "int_stat": character.int_stat,
            "luk": character.luk,
        },
        "derived": derived,
    }
