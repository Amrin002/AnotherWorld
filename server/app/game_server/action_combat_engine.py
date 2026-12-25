"""Mesin Real-Time Action RPG Combat Hybrid Authoritative di server (AC-004, AC-005, AC-009, AC-010).

Server memegang sumber kebenaran untuk:
- Status, HP, Elite aura, progressive depth scaling, & Boss Phase 2 Enrage per wilayah/lantai (`world_mobs_sync`)
- Gelombang multi-mob deterministik Ancient Depths Lt. 1-15 & variasi monster Whispering Forest
- Validasi attack cooldown, Combat Stamina, Mana (MP) & regenerasi pasif, jarak serangan, & damage/CRIT
- Skill/Magic aktif (`whirlwind`, `fireball`, `healing_light`) beserta syarat `INT >= 10` & heal co-op rekan
- Pembagian Individual Drop & Full EXP (3A) untuk seluruh kontributor
- Status Downed/KO, Co-op Revive Herb, & Soft Death Penalty 5% Personal Gold (5A)
"""

from dataclasses import dataclass, field
import math
import random
import time
from typing import Any

from app.core.errors import AppError
from app.game_server.combat_engine import get_monster_definition

ATTACK_STAMINA_COST = 16.0
MIN_ATTACK_INTERVAL_SEC = 0.26
STAMINA_REGEN_PER_SEC = 30.0
MP_REGEN_DELAY_SEC = 0.75
PLAYER_IFRAME_SEC = 0.65
MAX_ATTACK_RANGE_PX = 125.0  # Toleransi latensi jaringan hybrid authoritative
MAX_REVIVE_RANGE_PX = 95.0
FOREST_RESPAWN_SECONDS = 14.0
MAGIC_MIN_INT = 10
BOSS_PHASE_2_HP_RATIO = 0.50
BOSS_PHASE_2_ATK_MULT = 1.25
FIREBALL_IMPACT_WINDOW_SEC = 1.65

SKILL_DEFINITIONS: dict[str, dict[str, Any]] = {
    "whirlwind": {
        "name": "Whirlwind Slash",
        "cost_type": "stamina",
        "cost": 28.0,
        "cooldown": 4.0,
        "min_int": 0,
        "max_range_px": 118.0,
        "damage_mult": 1.45,
        "stat_key": "physical_atk",
        "heal_radius_px": 0.0,
    },
    "fireball": {
        "name": "Fireball",
        "cost_type": "mp",
        "cost": 22.0,
        "cooldown": 2.5,
        "min_int": MAGIC_MIN_INT,
        "max_range_px": 240.0,
        "damage_mult": 1.60,
        "stat_key": "magic_atk",
        "heal_radius_px": 0.0,
    },
    "healing_light": {
        "name": "Healing Light",
        "cost_type": "mp",
        "cost": 28.0,
        "cooldown": 8.0,
        "min_int": MAGIC_MIN_INT,
        "max_range_px": 100.0,
        "damage_mult": 0.45,
        "stat_key": "magic_atk",
        "heal_radius_px": 135.0,
    },
}

QUICK_ITEMS: dict[str, dict[str, Any]] = {
    "health_potion_s": {
        "name": "Health Potion",
        "hp_restore": 45,
        "stamina_restore": 0.0,
        "atk_buff": 0,
        "def_buff": 0,
        "buff_sec": 0.0,
    },
    "turnip_soup": {
        "name": "Turnip Soup",
        "hp_restore": 30,
        "stamina_restore": 65.0,
        "atk_buff": 6,
        "def_buff": 4,
        "buff_sec": 25.0,
    },
    "revive_herb": {
        "name": "Revive Herb",
        "hp_restore": 35,
        "stamina_restore": 25.0,
        "atk_buff": 0,
        "def_buff": 0,
        "buff_sec": 0.0,
    },
}

# AC-009: Variasi monster Whispering Forest (melee, swift, aqua slime, ranged archer)
FOREST_DEFAULT_SPAWNS: list[tuple[str, str, float, float]] = [
    ("wf_slime_1", "forest_slime", 190.0, 128.0),
    ("wf_wolf_1", "shadow_wolf", 340.0, 178.0),
    ("wf_slime_2", "forest_slime", 238.0, 198.0),
    ("wf_blue_slime_1", "blue_slime", 146.0, 188.0),
    ("wf_archer_1", "goblin_archer", 364.0, 108.0),
]

# AC-009: Blueprint gelombang multi-mob deterministik Ancient Depths Lantai 1-15
# Tuple: (mob_id_suffix, monster_code, x, y, is_elite)
DUNGEON_FLOOR_WAVES: dict[int, list[tuple[str, str, float, float, bool]]] = {
    1: [
        ("guard", "cave_golem", 290.0, 148.0, False),
        ("m2", "blue_slime", 236.0, 188.0, False),
    ],
    2: [
        ("guard", "cave_golem", 290.0, 148.0, False),
        ("m2", "goblin_archer", 344.0, 112.0, False),
    ],
    3: [
        ("guard", "cave_golem", 286.0, 148.0, False),
        ("m2", "goblin_archer", 352.0, 108.0, False),
        ("m3", "blue_slime", 238.0, 192.0, False),
    ],
    4: [
        ("guard", "cave_golem", 286.0, 148.0, True),
        ("m2", "goblin_archer", 352.0, 104.0, False),
        ("m3", "goblin_shaman", 344.0, 192.0, False),
    ],
    5: [
        ("guard", "ancient_guardian", 290.0, 148.0, False),
    ],
    6: [
        ("guard", "crystal_spider", 286.0, 148.0, False),
        ("m2", "fire_slime", 238.0, 190.0, False),
        ("m3", "goblin_archer", 350.0, 108.0, False),
    ],
    7: [
        ("guard", "crystal_spider", 286.0, 146.0, False),
        ("m2", "goblin_shaman", 352.0, 110.0, False),
        ("m3", "fire_slime", 242.0, 192.0, False),
    ],
    8: [
        ("guard", "crystal_spider", 286.0, 146.0, True),
        ("m2", "goblin_shaman", 354.0, 108.0, False),
        ("m3", "cave_golem", 238.0, 190.0, False),
    ],
    9: [
        ("guard", "crystal_spider", 282.0, 142.0, True),
        ("m2", "goblin_shaman", 354.0, 104.0, False),
        ("m3", "fire_slime", 240.0, 192.0, False),
        ("m4", "goblin_archer", 348.0, 192.0, False),
    ],
    10: [
        ("guard", "obsidian_knight", 290.0, 148.0, False),
        ("m2", "goblin_shaman", 354.0, 106.0, False),
    ],
    11: [
        ("guard", "void_stalker", 292.0, 144.0, False),
        ("m2", "fire_slime", 236.0, 188.0, True),
        ("m3", "crystal_spider", 344.0, 186.0, False),
    ],
    12: [
        ("guard", "void_stalker", 292.0, 144.0, False),
        ("m2", "goblin_shaman", 356.0, 106.0, True),
        ("m3", "fire_slime", 236.0, 192.0, False),
        ("m4", "cave_golem", 246.0, 106.0, False),
    ],
    13: [
        ("guard", "void_stalker", 288.0, 142.0, True),
        ("m2", "goblin_shaman", 356.0, 106.0, False),
        ("m3", "crystal_spider", 238.0, 190.0, True),
        ("m4", "fire_slime", 348.0, 192.0, False),
    ],
    14: [
        ("guard", "void_stalker", 286.0, 140.0, True),
        ("m2", "void_stalker", 356.0, 106.0, False),
        ("m3", "goblin_shaman", 352.0, 194.0, True),
        ("m4", "fire_slime", 236.0, 190.0, True),
    ],
    15: [
        ("guard", "abyssal_overlord", 290.0, 148.0, False),
        ("m2", "void_stalker", 354.0, 106.0, False),
        ("m3", "goblin_shaman", 352.0, 194.0, False),
    ],
}


def get_dungeon_floor_monster_code(floor: int) -> str:
    if floor == 5:
        return "ancient_guardian"
    if floor == 10:
        return "obsidian_knight"
    if floor == 15:
        return "abyssal_overlord"
    if floor >= 11:
        return "void_stalker"
    if floor >= 6:
        return "crystal_spider"
    return "cave_golem"


def get_dungeon_floor_wave_blueprint(floor: int) -> list[dict[str, Any]]:
    """Mengembalikan daftar deterministik spawn monster untuk lantai dungeon 1-15."""
    clamped = max(1, min(15, int(floor)))
    wave = DUNGEON_FLOOR_WAVES.get(clamped)
    if not wave:
        code = get_dungeon_floor_monster_code(clamped)
        wave = [("guard", code, 290.0, 148.0, False)]
    return [
        {
            "mob_id": f"ad_f{clamped}_{suffix}",
            "code": code,
            "x": sx,
            "y": sy,
            "is_elite": is_elite,
        }
        for suffix, code, sx, sy, is_elite in wave
    ]


def compute_depth_scaling(floor: int, is_boss: bool, is_elite: bool) -> dict[str, float]:
    """Menghitung pengganda kesulitan progresif berdasarkan kedalaman lantai & status Elite (AC-009)."""
    depth_mult = 1.0 if is_boss or floor <= 1 else (1.0 + (min(15, floor) - 1) * 0.05)
    hp_mult = depth_mult * (1.40 if is_elite else 1.0)
    atk_mult = (1.0 + (depth_mult - 1.0) * 0.65) * (1.25 if is_elite else 1.0)
    def_mult = (1.0 + (depth_mult - 1.0) * 0.50) * (1.20 if is_elite else 1.0)
    reward_mult = (1.0 + (depth_mult - 1.0) * 0.70) * (1.50 if is_elite else 1.0)
    return {
        "hp_mult": round(hp_mult, 3),
        "atk_mult": round(atk_mult, 3),
        "def_mult": round(def_mult, 3),
        "reward_mult": round(reward_mult, 3),
    }


@dataclass
class WorldMob:
    """State otoritatif satu monster, Elite, atau Boss aktif di dalam WorldRoom."""

    mob_id: str
    code: str
    name: str
    region: str
    floor: int
    x: float
    y: float
    max_hp: int
    hp: int
    atk: int
    defense: int
    exp_reward: int
    gold_reward: int
    is_boss: bool = False
    is_elite: bool = False
    phase: int = 1
    enraged: bool = False
    base_atk: int = 0
    alive: bool = True
    respawn_seconds: float = 0.0
    respawn_at_mono: float = 0.0
    contributors: set[str] = field(default_factory=set)

    def __post_init__(self) -> None:
        if self.base_atk <= 0:
            self.base_atk = self.atk

    def check_boss_phase_transition(self) -> bool:
        """Memicu Boss Phase 2 Enrage saat HP Boss <= 50% (AC-009)."""
        if not self.is_boss or not self.alive or self.enraged:
            return False
        if self.hp > 0 and self.hp <= int(self.max_hp * BOSS_PHASE_2_HP_RATIO):
            self.phase = 2
            self.enraged = True
            self.atk = max(self.base_atk + 4, int(round(self.base_atk * BOSS_PHASE_2_ATK_MULT)))
            return True
        return False

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "mob_id": self.mob_id,
            "code": self.code,
            "name": self.name,
            "region": self.region,
            "floor": self.floor,
            "x": round(self.x, 1),
            "y": round(self.y, 1),
            "hp": self.hp,
            "max_hp": self.max_hp,
            "is_boss": self.is_boss,
            "is_elite": self.is_elite,
            "phase": self.phase,
            "enraged": self.enraged,
            "alive": self.alive,
        }


class ActionCombatManager:
    """Mengelola seluruh monster real-time dan validasi tempur untuk satu WorldRoom."""

    def __init__(self) -> None:
        # Key: (region, floor) -> dict[mob_id, WorldMob]
        self._zones: dict[tuple[str, int], dict[str, WorldMob]] = {}

    def _build_mob(
        self,
        mob_id: str,
        code: str,
        region: str,
        floor: int,
        x: float,
        y: float,
        respawn_seconds: float,
        is_elite: bool = False,
    ) -> WorldMob:
        defn = get_monster_definition(code)
        is_boss = bool(defn.get("is_boss", False))
        scale = compute_depth_scaling(floor if region == "ancient_depths" else 0, is_boss, is_elite)
        max_hp = max(10, int(round(int(defn["max_hp"]) * scale["hp_mult"])))
        atk = max(4, int(round(int(defn["atk"]) * scale["atk_mult"])))
        defense = max(1, int(round(int(defn["defense"]) * scale["def_mult"])))
        exp_reward = max(10, int(round(int(defn["exp_reward"]) * scale["reward_mult"])))
        gold_reward = max(5, int(round(int(defn["gold_reward"]) * scale["reward_mult"])))
        base_name = str(defn["name"])
        display_name = f"[ELITE] {base_name}" if is_elite and not is_boss else base_name
        return WorldMob(
            mob_id=mob_id,
            code=code,
            name=display_name,
            region=region,
            floor=floor,
            x=x,
            y=y,
            max_hp=max_hp,
            hp=max_hp,
            atk=atk,
            base_atk=atk,
            defense=defense,
            exp_reward=exp_reward,
            gold_reward=gold_reward,
            is_boss=is_boss,
            is_elite=is_elite and not is_boss,
            phase=1,
            enraged=False,
            alive=True,
            respawn_seconds=respawn_seconds,
        )

    def get_or_spawn_zone(
        self,
        region: str,
        floor: int = 0,
        now_mono: float | None = None,
    ) -> dict[str, WorldMob]:
        now = time.monotonic() if now_mono is None else now_mono
        norm_floor = floor if region == "ancient_depths" else 0
        key = (region, norm_floor)

        if key not in self._zones:
            mobs: dict[str, WorldMob] = {}
            if region == "whispering_forest":
                for mob_id, code, sx, sy in FOREST_DEFAULT_SPAWNS:
                    mobs[mob_id] = self._build_mob(
                        mob_id=mob_id,
                        code=code,
                        region=region,
                        floor=0,
                        x=sx,
                        y=sy,
                        respawn_seconds=FOREST_RESPAWN_SECONDS,
                        is_elite=False,
                    )
            elif region == "ancient_depths" and 1 <= norm_floor <= 15:
                for entry in get_dungeon_floor_wave_blueprint(norm_floor):
                    mobs[entry["mob_id"]] = self._build_mob(
                        mob_id=str(entry["mob_id"]),
                        code=str(entry["code"]),
                        region=region,
                        floor=norm_floor,
                        x=float(entry["x"]),
                        y=float(entry["y"]),
                        respawn_seconds=0.0,
                        is_elite=bool(entry["is_elite"]),
                    )
            self._zones[key] = mobs

        zone = self._zones[key]
        # Auto-respawn monster hutan yang sudah melewati waktu respawn
        for mob in zone.values():
            if not mob.alive and mob.respawn_seconds > 0.0 and now >= mob.respawn_at_mono:
                mob.alive = True
                mob.hp = mob.max_hp
                mob.phase = 1
                mob.enraged = False
                mob.atk = mob.base_atk
                mob.contributors.clear()
        return zone

    def list_zone_mobs_public(
        self,
        region: str,
        floor: int = 0,
        now_mono: float | None = None,
    ) -> list[dict[str, Any]]:
        zone = self.get_or_spawn_zone(region, floor, now_mono)
        return [m.to_public_dict() for m in zone.values()]

    def is_zone_cleared(
        self,
        region: str,
        floor: int = 0,
        now_mono: float | None = None,
    ) -> bool:
        """Benar hanya jika seluruh monster pada zona/lantai sudah dikalahkan (AC-009/AC-010)."""
        zone = self.get_or_spawn_zone(region, floor, now_mono)
        return len(zone) > 0 and all(not m.alive for m in zone.values())

    def count_alive_mobs(
        self,
        region: str,
        floor: int = 0,
        now_mono: float | None = None,
    ) -> int:
        zone = self.get_or_spawn_zone(region, floor, now_mono)
        return sum(1 for m in zone.values() if m.alive)

    def regen_session_vitals(self, session: Any, now_mono: float | None = None) -> None:
        """Meregenerasi Combat Stamina, Mana (MP), dan mengecek kedaluwarsa buff masakan."""
        now = time.monotonic() if now_mono is None else now_mono
        elapsed_sta = max(0.0, now - float(session.last_stamina_ts))
        session.last_stamina_ts = now
        if not session.is_downed and elapsed_sta > 0.0:
            if now - float(session.last_attack_ts) >= 0.45:
                session.stamina = min(
                    float(session.max_stamina),
                    float(session.stamina) + (elapsed_sta * STAMINA_REGEN_PER_SEC),
                )

        # Regenerasi Mana (MP) pasif berbasis INT/mp_regen_rate (AC-010)
        if hasattr(session, "current_mp") and hasattr(session, "max_mp"):
            last_mp_ts = float(getattr(session, "last_mp_ts", now))
            elapsed_mp = max(0.0, now - last_mp_ts)
            session.last_mp_ts = now
            last_mp_cast = float(getattr(session, "last_mp_cast_ts", 0.0))
            regen_rate = float(getattr(session, "mp_regen_rate", 6.25))
            if not session.is_downed and elapsed_mp > 0.0 and (now - last_mp_cast) >= MP_REGEN_DELAY_SEC:
                session.current_mp = min(
                    float(session.max_mp),
                    float(session.current_mp) + (elapsed_mp * regen_rate),
                )

        if session.buff_until_mono > 0.0 and now >= session.buff_until_mono:
            session.atk_buff = 0
            session.def_buff = 0
            session.buff_until_mono = 0.0

    def _apply_damage_to_targets(
        self,
        session: Any,
        zone: dict[str, WorldMob],
        target_mob_ids: list[str],
        mob_positions: dict[str, tuple[float, float]] | None,
        base_power: int,
        damage_mult: float,
        crit_chance: float,
        max_range_px: float,
        now: float,
        rand: Any,
        skill_code: str | None = None,
    ) -> tuple[list[dict[str, Any]], list[dict[str, Any]], WorldMob | None]:
        hits: list[dict[str, Any]] = []
        killed: list[dict[str, Any]] = []
        boss_engaged: WorldMob | None = None

        seen_ids: set[str] = set()
        for raw_id in target_mob_ids[:6]:
            mob_id = str(raw_id)
            if mob_id in seen_ids:
                continue
            seen_ids.add(mob_id)
            mob = zone.get(mob_id)
            if mob is None or not mob.alive:
                continue

            if mob_positions and mob_id in mob_positions:
                mx, my = mob_positions[mob_id]
                if math.isfinite(mx) and math.isfinite(my) and 0.0 <= mx <= 700.0 and 0.0 <= my <= 460.0:
                    mob.x = mx
                    mob.y = my

            dist = math.hypot(mob.x - float(session.x), mob.y - float(session.y))
            if dist > max_range_px:
                continue

            is_crit = rand.random() < crit_chance
            variance = rand.uniform(0.90, 1.12)
            raw_dmg = int(round(base_power * damage_mult * variance * (1.6 if is_crit else 1.0)))
            damage = max(3, raw_dmg - int(mob.defense * 0.35))

            mob.hp = max(0, mob.hp - damage)
            mob.contributors.add(str(session.character_id))
            if mob.is_boss and boss_engaged is None:
                boss_engaged = mob

            phase_changed = mob.check_boss_phase_transition()

            dx = mob.x - float(session.x)
            dy = mob.y - float(session.y)
            norm = math.hypot(dx, dy)
            kb_x = round(dx / norm, 3) if norm > 0.01 else 0.0
            kb_y = round(dy / norm, 3) if norm > 0.01 else 1.0

            hit_ev: dict[str, Any] = {
                "mob_id": mob.mob_id,
                "code": mob.code,
                "attacker_id": str(session.character_id),
                "attacker_name": session.name,
                "damage": damage,
                "is_crit": is_crit,
                "hp_after": mob.hp,
                "max_hp": mob.max_hp,
                "kb_x": kb_x,
                "kb_y": kb_y,
                "region": mob.region,
                "floor": mob.floor,
                "phase": mob.phase,
                "enraged": mob.enraged,
                "phase_changed": phase_changed,
            }
            if skill_code:
                hit_ev["skill_code"] = skill_code
            hits.append(hit_ev)

            if mob.hp <= 0:
                mob.alive = False
                if mob.respawn_seconds > 0.0:
                    mob.respawn_at_mono = now + mob.respawn_seconds
                defn = get_monster_definition(mob.code)
                drop_table = defn.get("drop_table", [])
                # 3A: Individual Drop & Full EXP untuk setiap kontributor!
                rewards_by_character: dict[str, dict[str, Any]] = {}
                for cid in sorted(mob.contributors):
                    drops: list[dict[str, Any]] = []
                    for entry in drop_table:
                        chance = float(entry.get("chance", 0.0)) * (1.25 if mob.is_elite else 1.0)
                        if rand.random() <= min(1.0, chance):
                            drops.append(
                                {
                                    "item_code": str(entry["item_code"]),
                                    "quantity": int(entry.get("quantity", 1)),
                                }
                            )
                    rewards_by_character[cid] = {
                        "exp": mob.exp_reward,
                        "gold": mob.gold_reward,
                        "drops": drops,
                    }
                remaining_mobs = sum(1 for m in zone.values() if m.alive)
                killed.append(
                    {
                        "mob_id": mob.mob_id,
                        "code": mob.code,
                        "name": mob.name,
                        "is_boss": mob.is_boss,
                        "is_elite": mob.is_elite,
                        "region": mob.region,
                        "floor": mob.floor,
                        "remaining_mobs": remaining_mobs,
                        "zone_cleared": remaining_mobs == 0,
                        "contributors": sorted(mob.contributors),
                        "rewards_by_character": rewards_by_character,
                    }
                )

        return hits, killed, boss_engaged

    def process_player_attack(
        self,
        session: Any,
        derived_stats: dict[str, Any],
        region: str,
        floor: int,
        facing: str,
        target_mob_ids: list[str],
        mob_positions: dict[str, tuple[float, float]] | None = None,
        now_mono: float | None = None,
        rng: random.Random | None = None,
    ) -> dict[str, Any]:
        """Memvalidasi ayunan serangan pemain & menghitung damage/kill otoritatif."""
        now = time.monotonic() if now_mono is None else now_mono
        rand = rng or random

        self.regen_session_vitals(session, now)

        if session.is_downed:
            raise AppError(
                status_code=400,
                code="PLAYER_DOWNED",
                message="Kamu sedang tumbang dan tidak bisa menyerang.",
            )

        if now - float(session.last_attack_ts) < MIN_ATTACK_INTERVAL_SEC:
            raise AppError(
                status_code=429,
                code="ATTACK_COOLDOWN",
                message="Serangan terlalu cepat.",
            )

        if float(session.stamina) < ATTACK_STAMINA_COST:
            raise AppError(
                status_code=400,
                code="LOW_STAMINA",
                message="Stamina tidak cukup untuk menyerang.",
            )

        session.stamina = max(0.0, float(session.stamina) - ATTACK_STAMINA_COST)
        session.last_attack_ts = now

        zone = self.get_or_spawn_zone(region, floor, now)
        base_atk = int(derived_stats.get("physical_atk", 18)) + int(session.atk_buff)
        crit_chance = float(derived_stats.get("crit_chance", 0.12))

        hits, killed, boss_engaged = self._apply_damage_to_targets(
            session=session,
            zone=zone,
            target_mob_ids=target_mob_ids,
            mob_positions=mob_positions,
            base_power=base_atk,
            damage_mult=1.0,
            crit_chance=crit_chance,
            max_range_px=MAX_ATTACK_RANGE_PX,
            now=now,
            rand=rand,
        )

        return {
            "facing": facing,
            "stamina_after": round(float(session.stamina), 1),
            "hits": hits,
            "killed": killed,
            "boss_engaged": boss_engaged,
        }

    def process_player_skill(
        self,
        session: Any,
        derived_stats: dict[str, Any],
        region: str,
        floor: int,
        skill_code: str,
        facing: str,
        target_mob_ids: list[str],
        partner_session: Any = None,
        mob_positions: dict[str, tuple[float, float]] | None = None,
        int_stat: int | None = None,
        impact_only: bool = False,
        now_mono: float | None = None,
        rng: random.Random | None = None,
    ) -> dict[str, Any]:
        """Memvalidasi & mengeksekusi Skill/Magic co-op secara otoritatif (AC-010)."""
        now = time.monotonic() if now_mono is None else now_mono
        rand = rng or random

        self.regen_session_vitals(session, now)

        skill_def = SKILL_DEFINITIONS.get(skill_code)
        if skill_def is None:
            raise AppError(
                status_code=400,
                code="INVALID_SKILL",
                message=f"Skill '{skill_code}' tidak dikenali.",
            )

        if session.is_downed:
            raise AppError(
                status_code=400,
                code="PLAYER_DOWNED",
                message="Kamu sedang tumbang dan tidak bisa memakai skill.",
            )

        actual_int = int(int_stat) if int_stat is not None else int(getattr(session, "int_stat", 5))
        min_int = int(skill_def["min_int"])
        if actual_int < min_int:
            raise AppError(
                status_code=400,
                code="MAGIC_INT_REQUIRED",
                message=f"Butuh minimal INT {min_int} untuk menggunakan {skill_def['name']} (INT saat ini: {actual_int}).",
            )

        cooldowns: dict[str, float] = getattr(session, "skill_cooldowns", {})
        if not isinstance(cooldowns, dict):
            cooldowns = {}
            session.skill_cooldowns = cooldowns

        # Validasi fase impact Fireball (tanpa potong MP/CD dua kali, tetapi wajib punya cast aktif!)
        if impact_only:
            if skill_code != "fireball":
                raise AppError(
                    status_code=400,
                    code="INVALID_SKILL_PHASE",
                    message="Fase impact hanya berlaku untuk proyektil Fireball.",
                )
            pending_until = float(getattr(session, "pending_fireball_until", 0.0))
            hits_left = int(getattr(session, "pending_fireball_hits_left", 0))
            if hits_left <= 0 or now > pending_until:
                raise AppError(
                    status_code=400,
                    code="NO_ACTIVE_PROJECTILE",
                    message="Tidak ada proyektil Fireball aktif untuk meledak.",
                )
            session.pending_fireball_hits_left = hits_left - 1
            session.pending_fireball_until = 0.0
        else:
            ready_at = float(cooldowns.get(skill_code, 0.0))
            if now < ready_at - 0.08:
                remaining = round(ready_at - now, 1)
                raise AppError(
                    status_code=429,
                    code="SKILL_COOLDOWN",
                    message=f"{skill_def['name']} masih cooldown ({remaining}d).",
                )

            cost = float(skill_def["cost"])
            if skill_def["cost_type"] == "stamina":
                if float(session.stamina) < cost:
                    raise AppError(
                        status_code=400,
                        code="LOW_STAMINA",
                        message="Stamina tidak cukup untuk memakai skill.",
                    )
                session.stamina = max(0.0, float(session.stamina) - cost)
                session.last_attack_ts = now
            else:
                cur_mp = float(getattr(session, "current_mp", 0.0))
                if cur_mp < cost:
                    raise AppError(
                        status_code=400,
                        code="LOW_MP",
                        message="Mana (MP) tidak cukup untuk merapal sihir.",
                    )
                session.current_mp = max(0.0, cur_mp - cost)
                session.last_mp_cast_ts = now
                session.last_mp_ts = now

            cooldowns[skill_code] = now + float(skill_def["cooldown"])
            if skill_code == "fireball" and not target_mob_ids:
                session.pending_fireball_until = now + FIREBALL_IMPACT_WINDOW_SEC
                session.pending_fireball_hits_left = 1

        zone = self.get_or_spawn_zone(region, floor, now)
        stat_key = str(skill_def["stat_key"])
        base_power = int(derived_stats.get(stat_key, 18)) + int(session.atk_buff)
        crit_chance = float(derived_stats.get("crit_chance", 0.12))

        hits, killed, boss_engaged = self._apply_damage_to_targets(
            session=session,
            zone=zone,
            target_mob_ids=target_mob_ids,
            mob_positions=mob_positions,
            base_power=base_power,
            damage_mult=float(skill_def["damage_mult"]),
            crit_chance=crit_chance,
            max_range_px=float(skill_def["max_range_px"]),
            now=now,
            rand=rand,
            skill_code=skill_code,
        )

        healed_players: list[dict[str, Any]] = []
        if skill_code == "healing_light" and not impact_only:
            heal_amount = 28 + int(round(base_power * 1.15))
            before_self = int(session.current_hp)
            session.current_hp = min(int(session.max_hp), before_self + heal_amount)
            healed_players.append(
                {
                    "character_id": str(session.character_id),
                    "name": session.name,
                    "healer_id": str(session.character_id),
                    "healer_name": session.name,
                    "skill_code": "healing_light",
                    "heal_amount": session.current_hp - before_self,
                    "hp_after": session.current_hp,
                    "max_hp": session.max_hp,
                }
            )
            heal_radius = float(skill_def["heal_radius_px"])
            if (
                partner_session is not None
                and not partner_session.is_downed
                and partner_session.region == region
                and (region != "ancient_depths" or int(partner_session.dungeon_floor) == int(floor))
            ):
                p_dist = math.hypot(
                    float(partner_session.x) - float(session.x),
                    float(partner_session.y) - float(session.y),
                )
                if p_dist <= heal_radius:
                    before_p = int(partner_session.current_hp)
                    partner_session.current_hp = min(
                        int(partner_session.max_hp),
                        before_p + heal_amount,
                    )
                    healed_players.append(
                        {
                            "character_id": str(partner_session.character_id),
                            "name": partner_session.name,
                            "healer_id": str(session.character_id),
                            "healer_name": session.name,
                            "skill_code": "healing_light",
                            "heal_amount": partner_session.current_hp - before_p,
                            "hp_after": partner_session.current_hp,
                            "max_hp": partner_session.max_hp,
                        }
                    )

        return {
            "skill_code": skill_code,
            "skill_name": str(skill_def["name"]),
            "facing": facing,
            "impact_only": impact_only,
            "stamina_after": round(float(session.stamina), 1),
            "mp_after": round(float(getattr(session, "current_mp", 0.0)), 1),
            "max_mp": round(float(getattr(session, "max_mp", 74.0)), 1),
            "hp_after": int(session.current_hp),
            "max_hp": int(session.max_hp),
            "cooldown_sec": float(skill_def["cooldown"]),
            "hits": hits,
            "killed": killed,
            "healed_players": healed_players,
            "boss_engaged": boss_engaged,
        }

    def process_player_damaged(
        self,
        session: Any,
        derived_stats: dict[str, Any],
        region: str,
        floor: int,
        mob_id: str,
        now_mono: float | None = None,
    ) -> dict[str, Any]:
        """Memvalidasi damage serangan monster terhadap pemain dengan i-frames server."""
        now = time.monotonic() if now_mono is None else now_mono
        self.regen_session_vitals(session, now)

        if session.is_downed:
            return {"applied": False, "reason": "already_downed"}

        if now - float(session.last_hurt_ts) < PLAYER_IFRAME_SEC:
            return {"applied": False, "reason": "iframes"}

        zone = self.get_or_spawn_zone(region, floor, now)
        mob = zone.get(mob_id)
        if mob is None or not mob.alive:
            return {"applied": False, "reason": "mob_not_alive"}

        defense = int(derived_stats.get("defense", 5)) + int(session.def_buff)
        damage = max(2, mob.atk - int(defense * 0.45))

        session.last_hurt_ts = now
        session.current_hp = max(0, int(session.current_hp) - damage)
        if session.current_hp <= 0:
            session.is_downed = True
            session.stamina = 0.0

        return {
            "applied": True,
            "character_id": str(session.character_id),
            "name": session.name,
            "mob_id": mob.mob_id,
            "damage": damage,
            "hp_after": session.current_hp,
            "max_hp": session.max_hp,
            "is_downed": session.is_downed,
        }

    def process_quick_use_item(
        self,
        session: Any,
        item_code: str,
        now_mono: float | None = None,
    ) -> dict[str, Any]:
        now = time.monotonic() if now_mono is None else now_mono
        self.regen_session_vitals(session, now)

        item_def = QUICK_ITEMS.get(item_code)
        if item_def is None:
            raise AppError(
                status_code=400,
                code="INVALID_QUICK_ITEM",
                message=f"Item quick-slot '{item_code}' tidak dikenali.",
            )
        if session.is_downed:
            raise AppError(
                status_code=400,
                code="PLAYER_DOWNED",
                message="Tidak bisa memakai item saat tumbang.",
            )

        before_hp = int(session.current_hp)
        session.current_hp = min(int(session.max_hp), before_hp + int(item_def["hp_restore"]))
        hp_gained = session.current_hp - before_hp

        sta_add = float(item_def["stamina_restore"])
        if sta_add > 0.0:
            session.stamina = min(float(session.max_stamina), float(session.stamina) + sta_add)

        buff_sec = float(item_def["buff_sec"])
        if buff_sec > 0.0:
            session.atk_buff = max(int(session.atk_buff), int(item_def["atk_buff"]))
            session.def_buff = max(int(session.def_buff), int(item_def["def_buff"]))
            session.buff_until_mono = max(float(session.buff_until_mono), now + buff_sec)

        return {
            "character_id": str(session.character_id),
            "item_code": item_code,
            "item_name": str(item_def["name"]),
            "hp_gained": hp_gained,
            "hp_after": session.current_hp,
            "max_hp": session.max_hp,
            "stamina_after": round(float(session.stamina), 1),
            "atk_buff": session.atk_buff,
            "def_buff": session.def_buff,
            "buff_sec": buff_sec,
        }

    def process_player_revive(
        self,
        reviver: Any,
        target: Any,
        now_mono: float | None = None,
    ) -> dict[str, Any]:
        """Menghidupkan rekan yang sedang Downed/KO dengan Revive Herb (5A)."""
        now = time.monotonic() if now_mono is None else now_mono
        self.regen_session_vitals(reviver, now)

        if reviver.is_downed:
            raise AppError(
                status_code=400,
                code="REVIVER_DOWNED",
                message="Kamu tidak bisa menghidupkan rekan saat ikut tumbang.",
            )
        if not target.is_downed:
            raise AppError(
                status_code=400,
                code="TARGET_NOT_DOWNED",
                message="Rekanmu tidak sedang tumbang.",
            )
        if reviver.region != target.region:
            raise AppError(
                status_code=400,
                code="DIFFERENT_REGION",
                message="Kamu harus berada di wilayah yang sama dengan rekanmu.",
            )
        dist = math.hypot(float(reviver.x) - float(target.x), float(reviver.y) - float(target.y))
        if dist > MAX_REVIVE_RANGE_PX:
            raise AppError(
                status_code=400,
                code="TOO_FAR_TO_REVIVE",
                message="Dekati rekanmu terlebih dahulu untuk menggunakan Revive Herb.",
            )

        target.is_downed = False
        target.current_hp = max(1, int(round(int(target.max_hp) * 0.50)))
        target.stamina = float(target.max_stamina) * 0.65
        if hasattr(target, "current_mp") and hasattr(target, "max_mp"):
            target.current_mp = max(float(target.current_mp), float(target.max_mp) * 0.65)
        target.last_hurt_ts = now

        return {
            "reviver_id": str(reviver.character_id),
            "reviver_name": reviver.name,
            "target_id": str(target.character_id),
            "target_name": target.name,
            "hp_after": target.current_hp,
            "max_hp": target.max_hp,
            "stamina_after": round(float(target.stamina), 1),
        }

    @staticmethod
    def compute_soft_death_penalty(personal_gold: int) -> tuple[int, int]:
        """Keputusan 5A: potong 5% Personal Gold, level/EXP/item/checkpoint aman."""
        safe_gold = max(0, int(personal_gold))
        penalty = int(math.floor(safe_gold * 0.05))
        return penalty, max(0, safe_gold - penalty)
