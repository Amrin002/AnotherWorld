"""Mesin Real-Time Action RPG Combat Hybrid Authoritative di server (AC-004 & AC-005).

Server memegang sumber kebenaran untuk:
- Status & HP monster/Boss per wilayah/lantai (`world_mobs_sync`)
- Validasi attack cooldown, Combat Stamina, jarak serangan, & perhitungan damage/CRIT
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
STAMINA_REGEN_PER_SEC = 28.0
PLAYER_IFRAME_SEC = 0.65
MAX_ATTACK_RANGE_PX = 105.0  # Toleransi latensi jaringan hybrid authoritative
MAX_REVIVE_RANGE_PX = 95.0
FOREST_RESPAWN_SECONDS = 14.0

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

FOREST_DEFAULT_SPAWNS: list[tuple[str, str, float, float]] = [
    ("wf_slime_1", "forest_slime", 190.0, 128.0),
    ("wf_wolf_1", "shadow_wolf", 340.0, 178.0),
    ("wf_slime_2", "forest_slime", 238.0, 198.0),
]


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


@dataclass
class WorldMob:
    """State otoritatif satu monster atau Boss aktif di dalam WorldRoom."""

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
    alive: bool = True
    respawn_seconds: float = 0.0
    respawn_at_mono: float = 0.0
    contributors: set[str] = field(default_factory=set)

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
    ) -> WorldMob:
        defn = get_monster_definition(code)
        max_hp = int(defn["max_hp"])
        return WorldMob(
            mob_id=mob_id,
            code=code,
            name=str(defn["name"]),
            region=region,
            floor=floor,
            x=x,
            y=y,
            max_hp=max_hp,
            hp=max_hp,
            atk=int(defn["atk"]),
            defense=int(defn["defense"]),
            exp_reward=int(defn["exp_reward"]),
            gold_reward=int(defn["gold_reward"]),
            is_boss=bool(defn.get("is_boss", False)),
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
                    )
            elif region == "ancient_depths" and 1 <= norm_floor <= 15:
                code = get_dungeon_floor_monster_code(norm_floor)
                mob_id = f"ad_f{norm_floor}_guard"
                mobs[mob_id] = self._build_mob(
                    mob_id=mob_id,
                    code=code,
                    region=region,
                    floor=norm_floor,
                    x=290.0,
                    y=148.0,
                    respawn_seconds=0.0,
                )
            self._zones[key] = mobs

        zone = self._zones[key]
        # Auto-respawn monster hutan yang sudah melewati waktu respawn
        for mob in zone.values():
            if not mob.alive and mob.respawn_seconds > 0.0 and now >= mob.respawn_at_mono:
                mob.alive = True
                mob.hp = mob.max_hp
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

    def regen_session_vitals(self, session: Any, now_mono: float | None = None) -> None:
        """Meregenerasi Combat Stamina dan mengecek kedaluwarsa buff masakan."""
        now = time.monotonic() if now_mono is None else now_mono
        elapsed = max(0.0, now - float(session.last_stamina_ts))
        session.last_stamina_ts = now
        if not session.is_downed and elapsed > 0.0:
            # Beri jeda singkat setelah menyerang agar stamina tidak instan penuh
            if now - float(session.last_attack_ts) >= 0.45:
                session.stamina = min(
                    float(session.max_stamina),
                    float(session.stamina) + (elapsed * STAMINA_REGEN_PER_SEC),
                )
        if session.buff_until_mono > 0.0 and now >= session.buff_until_mono:
            session.atk_buff = 0
            session.def_buff = 0
            session.buff_until_mono = 0.0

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

            # Update posisi terakhir mob jika dilaporkan dalam batas wajar peta
            if mob_positions and mob_id in mob_positions:
                mx, my = mob_positions[mob_id]
                if math.isfinite(mx) and math.isfinite(my) and 0.0 <= mx <= 700.0 and 0.0 <= my <= 460.0:
                    mob.x = mx
                    mob.y = my

            dist = math.hypot(mob.x - float(session.x), mob.y - float(session.y))
            if dist > MAX_ATTACK_RANGE_PX:
                continue

            is_crit = rand.random() < crit_chance
            variance = rand.uniform(0.90, 1.12)
            raw_dmg = int(round(base_atk * variance * (1.6 if is_crit else 1.0)))
            damage = max(3, raw_dmg - int(mob.defense * 0.35))

            mob.hp = max(0, mob.hp - damage)
            mob.contributors.add(str(session.character_id))
            if mob.is_boss and boss_engaged is None:
                boss_engaged = mob

            dx = mob.x - float(session.x)
            dy = mob.y - float(session.y)
            norm = math.hypot(dx, dy)
            kb_x = round(dx / norm, 3) if norm > 0.01 else 0.0
            kb_y = round(dy / norm, 3) if norm > 0.01 else 1.0

            hits.append(
                {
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
                }
            )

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
                        if rand.random() <= float(entry.get("chance", 0.0)):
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
                killed.append(
                    {
                        "mob_id": mob.mob_id,
                        "code": mob.code,
                        "name": mob.name,
                        "is_boss": mob.is_boss,
                        "region": mob.region,
                        "floor": mob.floor,
                        "contributors": sorted(mob.contributors),
                        "rewards_by_character": rewards_by_character,
                    }
                )

        return {
            "facing": facing,
            "stamina_after": round(float(session.stamina), 1),
            "hits": hits,
            "killed": killed,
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
