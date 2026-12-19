"""Mesin pertarungan turn-based otoritatif di server (Tiket T-009: 1C, 3A, 5A)."""

from dataclasses import dataclass, field
from functools import lru_cache
import json
from pathlib import Path
import random
from typing import Any
import uuid

from app.core.errors import AppError
from app.services import inventory_service, stats_service

MONSTERS_PATH = Path(__file__).resolve().parents[2] / "config" / "monsters.json"


@lru_cache(maxsize=1)
def load_monsters_catalog() -> dict[str, Any]:
    with MONSTERS_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def get_monster_definition(monster_code: str) -> dict[str, Any]:
    monsters = load_monsters_catalog().get("monsters", {})
    monster = monsters.get(monster_code)
    if not monster:
        raise AppError(
            status_code=400,
            code="UNKNOWN_MONSTER",
            message=f"Monster '{monster_code}' tidak terdaftar di server.",
        )
    return monster


@dataclass
class Combatant:
    actor_id: str
    name: str
    is_player: bool
    max_hp: int
    current_hp: int
    atk: int
    defense: int
    agi: int
    crit_chance: float = 0.05
    is_defending: bool = False
    personal_gold: int = 0
    monster_code: str | None = None
    joined_as_assist: bool = False
    return_region: str | None = None
    return_x: float | None = None
    return_y: float | None = None
    status_effects: dict[str, int] = field(default_factory=dict)  # poison | stun | atk_buff -> sisa giliran

    @property
    def is_ko(self) -> bool:
        return self.current_hp <= 0

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "actor_id": self.actor_id,
            "name": self.name,
            "is_player": self.is_player,
            "max_hp": self.max_hp,
            "current_hp": self.current_hp,
            "agi": self.agi,
            "is_defending": self.is_defending,
            "is_ko": self.is_ko,
            "joined_as_assist": self.joined_as_assist,
            "status_effects": dict(self.status_effects),
        }


@dataclass
class BattleState:
    battle_id: str = field(default_factory=lambda: str(uuid.uuid4()))
    region: str = "whispering_forest"
    floor: int | None = None
    is_boss: bool = False
    players: dict[str, Combatant] = field(default_factory=dict)
    enemies: dict[str, Combatant] = field(default_factory=dict)
    turn_order: list[str] = field(default_factory=list)
    active_turn_index: int = 0
    status: str = "active"  # active | victory | defeat | escaped

    def __post_init__(self) -> None:
        self.rebuild_turn_order()

    def _all_actors(self) -> dict[str, Combatant]:
        return {**self.players, **self.enemies}

    def rebuild_turn_order(self) -> None:
        actors = list(self._all_actors().values())
        actors.sort(key=lambda c: (-c.agi, not c.is_player, c.actor_id))
        self.turn_order = [a.actor_id for a in actors]
        if self.active_turn_index >= len(self.turn_order):
            self.active_turn_index = 0

    @property
    def active_actor_id(self) -> str | None:
        if self.status != "active" or not self.turn_order:
            return None
        return self.turn_order[self.active_turn_index]

    def add_assist_participant(self, combatant: Combatant) -> None:
        """Fitur 1C (Gabung Bantu): rekan bergabung di tengah battle dengan posisi kembali tersimpan."""
        if self.status != "active":
            raise AppError(status_code=400, code="BATTLE_NOT_ACTIVE", message="Pertarungan sudah selesai.")
        if combatant.actor_id in self.players:
            return
        combatant.joined_as_assist = True
        self.players[combatant.actor_id] = combatant
        current_id = self.active_actor_id
        self.rebuild_turn_order()
        if current_id and current_id in self.turn_order:
            self.active_turn_index = self.turn_order.index(current_id)

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "battle_id": self.battle_id,
            "region": self.region,
            "floor": self.floor,
            "is_boss": self.is_boss,
            "status": self.status,
            "active_actor_id": self.active_actor_id,
            "turn_order": list(self.turn_order),
            "players": [p.to_public_dict() for p in self.players.values()],
            "enemies": [e.to_public_dict() for e in self.enemies.values()],
        }

    def process_player_action(
        self,
        actor_id: str,
        action: str,
        target_id: str | None = None,
        item_code: str | None = None,
        rng: random.Random | None = None,
    ) -> dict[str, Any]:
        """Memvalidasi & mengeksekusi 1 giliran pemain lalu otomatis memproses giliran monster."""
        if self.status != "active":
            raise AppError(status_code=400, code="BATTLE_NOT_ACTIVE", message="Pertarungan sudah berakhir.")
        if actor_id != self.active_actor_id:
            raise AppError(status_code=400, code="NOT_YOUR_TURN", message="Bukan giliran karaktermu.")

        actor = self.players.get(actor_id)
        if actor is None or actor.is_ko:
            raise AppError(status_code=400, code="INVALID_ACTOR", message="Aktor tidak valid atau sedang KO.")

        rand = rng or random.Random()
        formulas = stats_service.load_formulas()
        events: list[dict[str, Any]] = []
        actor.is_defending = False

        if action == "attack":
            target = self._resolve_living_enemy(target_id)
            dmg, is_crit = self._calc_damage(actor, target, formulas, rand)
            target.current_hp = max(0, target.current_hp - dmg)
            events.append(
                {
                    "actor_id": actor.actor_id,
                    "action": "attack",
                    "target_id": target.actor_id,
                    "damage": dmg,
                    "is_crit": is_crit,
                    "target_hp": target.current_hp,
                }
            )
        elif action == "defend":
            actor.is_defending = True
            events.append({"actor_id": actor.actor_id, "action": "defend"})
        elif action == "item":
            if not item_code:
                raise AppError(status_code=400, code="ITEM_REQUIRED", message="Kode item wajib diisi.")
            item_def = inventory_service.get_item_definition(item_code)
            target_ally = self.players.get(target_id or actor.actor_id)
            if target_ally is None:
                raise AppError(status_code=400, code="INVALID_TARGET", message="Target rekan tidak ditemukan.")

            if item_def.get("revive"):
                if not target_ally.is_ko:
                    raise AppError(status_code=400, code="TARGET_NOT_KO", message="Target tidak dalam kondisi KO.")
                revive_hp = max(1, int(target_ally.max_hp * float(item_def.get("revive_hp_percent", 0.5))))
                target_ally.current_hp = revive_hp
                events.append(
                    {
                        "actor_id": actor.actor_id,
                        "action": "item",
                        "item_code": item_code,
                        "target_id": target_ally.actor_id,
                        "revived": True,
                        "healed": revive_hp,
                        "target_hp": target_ally.current_hp,
                    }
                )
            elif item_def.get("heal_hp"):
                if target_ally.is_ko:
                    raise AppError(status_code=400, code="TARGET_IS_KO", message="Gunakan Revive Herb untuk rekan KO.")
                heal = int(item_def["heal_hp"])
                target_ally.current_hp = min(target_ally.max_hp, target_ally.current_hp + heal)
                events.append(
                    {
                        "actor_id": actor.actor_id,
                        "action": "item",
                        "item_code": item_code,
                        "target_id": target_ally.actor_id,
                        "healed": heal,
                        "target_hp": target_ally.current_hp,
                    }
                )
            else:
                raise AppError(status_code=400, code="ITEM_NOT_USABLE_IN_BATTLE", message="Item tidak bisa dipakai di battle.")
        elif action == "escape":
            if self.is_boss:
                raise AppError(status_code=400, code="CANNOT_ESCAPE_BOSS", message="Tidak bisa kabur dari pertarungan Boss!")
            self.status = "escaped"
            events.append({"actor_id": actor.actor_id, "action": "escape", "success": True})
            return {
                "events": events,
                "battle": self.to_public_dict(),
                "ended": self._build_ended_summary(rand),
            }
        else:
            raise AppError(status_code=400, code="INVALID_ACTION", message=f"Aksi '{action}' tidak dikenali.")

        if self._check_end_conditions():
            return {
                "events": events,
                "battle": self.to_public_dict(),
                "ended": self._build_ended_summary(rand),
            }

        self._advance_to_next_living_actor()

        # Jalankan giliran AI monster secara otomatis hingga giliran pemain berikutnya atau battle usai
        while self.status == "active" and self.active_actor_id in self.enemies:
            enemy = self.enemies[self.active_actor_id]
            enemy_event = self._run_enemy_turn(enemy, formulas, rand)
            if enemy_event:
                events.append(enemy_event)
            if self._check_end_conditions():
                break
            self._advance_to_next_living_actor()

        return {
            "events": events,
            "battle": self.to_public_dict(),
            "ended": self._build_ended_summary(rand) if self.status != "active" else None,
        }

    def _resolve_living_enemy(self, target_id: str | None) -> Combatant:
        if target_id and target_id in self.enemies and not self.enemies[target_id].is_ko:
            return self.enemies[target_id]
        for enemy in self.enemies.values():
            if not enemy.is_ko:
                return enemy
        raise AppError(status_code=400, code="NO_LIVING_ENEMY", message="Tidak ada musuh yang tersisa.")

    def apply_status_effect(self, target_id: str, effect: str, turns: int = 2) -> None:
        """Menerapkan status effect dasar (poison / stun / atk_buff) pada aktor."""
        actor = self._all_actors().get(target_id)
        if actor is not None and not actor.is_ko and turns > 0:
            actor.status_effects[effect] = max(actor.status_effects.get(effect, 0), turns)

    def tick_status_effects(self, actor: Combatant) -> list[dict[str, Any]]:
        """Memproses efek poison/stun/atk_buff di awal giliran aktor."""
        tick_events: list[dict[str, Any]] = []
        if "poison" in actor.status_effects:
            poison_dmg = max(1, int(actor.max_hp * 0.08))
            actor.current_hp = max(0, actor.current_hp - poison_dmg)
            tick_events.append(
                {
                    "actor_id": actor.actor_id,
                    "action": "status_tick",
                    "effect": "poison",
                    "damage": poison_dmg,
                    "target_hp": actor.current_hp,
                }
            )
        expired = []
        for eff, rem in actor.status_effects.items():
            if rem <= 1:
                expired.append(eff)
            else:
                actor.status_effects[eff] = rem - 1
        for eff in expired:
            actor.status_effects.pop(eff, None)
        return tick_events

    def _calc_damage(
        self,
        attacker: Combatant,
        defender: Combatant,
        formulas: dict[str, Any],
        rand: random.Random,
    ) -> tuple[int, bool]:
        eff_atk = int(attacker.atk * 1.25) if "atk_buff" in attacker.status_effects else attacker.atk
        base = max(1, int(eff_atk - (defender.defense * 0.5)))
        is_crit = rand.random() < attacker.crit_chance
        if is_crit:
            base = max(1, int(base * float(formulas["crit_multiplier"])))
        if defender.is_defending:
            base = max(1, int(base * float(formulas["defend_damage_reduction"])))
        return base, is_crit

    def _run_enemy_turn(
        self,
        enemy: Combatant,
        formulas: dict[str, Any],
        rand: random.Random,
    ) -> dict[str, Any] | None:
        living_players = [p for p in self.players.values() if not p.is_ko]
        if not living_players:
            return None
        target = rand.choice(living_players)
        dmg, is_crit = self._calc_damage(enemy, target, formulas, rand)
        target.current_hp = max(0, target.current_hp - dmg)
        return {
            "actor_id": enemy.actor_id,
            "action": "attack",
            "target_id": target.actor_id,
            "damage": dmg,
            "is_crit": is_crit,
            "target_hp": target.current_hp,
        }

    def _advance_to_next_living_actor(self) -> None:
        all_actors = self._all_actors()
        total = len(self.turn_order)
        for _ in range(total):
            self.active_turn_index = (self.active_turn_index + 1) % total
            candidate = all_actors.get(self.turn_order[self.active_turn_index])
            if candidate and not candidate.is_ko:
                return

    def _check_end_conditions(self) -> bool:
        if all(e.is_ko for e in self.enemies.values()):
            self.status = "victory"
            return True
        if all(p.is_ko for p in self.players.values()):
            self.status = "defeat"
            return True
        return False

    def _build_ended_summary(self, rand: random.Random) -> dict[str, Any]:
        """Menghitung hadiah 3A (Individual Drop & Full EXP), 5A (Soft Penalty 5% Gold), & 1C return position."""
        formulas = stats_service.load_formulas()
        return_positions: dict[str, dict[str, Any]] = {}
        for p in self.players.values():
            if p.joined_as_assist and p.return_region is not None:
                return_positions[p.actor_id] = {
                    "region": p.return_region,
                    "x": p.return_x,
                    "y": p.return_y,
                }

        if self.status == "victory":
            total_exp = 0
            total_gold = 0
            drop_tables: list[list[dict[str, Any]]] = []
            for enemy in self.enemies.values():
                if enemy.monster_code:
                    mdef = get_monster_definition(enemy.monster_code)
                    total_exp += int(mdef["exp_reward"])
                    total_gold += int(mdef["gold_reward"])
                    drop_tables.append(mdef.get("drop_table", []))

            # 3A: Tiap peserta mendapat Full EXP, Full Gold, dan roll drop independen
            rewards_by_player: dict[str, dict[str, Any]] = {}
            for p_id in self.players:
                drops: list[dict[str, Any]] = []
                for table in drop_tables:
                    for entry in table:
                        if rand.random() <= float(entry["chance"]):
                            drops.append(
                                {
                                    "item_code": entry["item_code"],
                                    "quantity": int(entry["quantity"]),
                                }
                            )
                rewards_by_player[p_id] = {
                    "exp_gained": total_exp,
                    "gold_gained": total_gold,
                    "drops": drops,
                }

            return {
                "outcome": "victory",
                "rewards_by_player": rewards_by_player,
                "return_positions": return_positions,
            }

        if self.status == "defeat":
            # 5A: Soft Penalty — kembali ke Greenvale Village, kehilangan 5% Personal Gold
            loss_rate = float(formulas["death_personal_gold_loss_rate"])
            penalties_by_player: dict[str, dict[str, Any]] = {}
            for p_id, p in self.players.items():
                gold_lost = int(p.personal_gold * loss_rate)
                penalties_by_player[p_id] = {
                    "gold_lost": gold_lost,
                    "respawn_region": "greenvale_village",
                }
            return {
                "outcome": "defeat",
                "penalties_by_player": penalties_by_player,
                "return_positions": return_positions,
            }

        return {
            "outcome": "escaped",
            "return_positions": return_positions,
        }


def create_battle(
    initiator: Combatant,
    monster_codes: list[str],
    region: str = "whispering_forest",
    floor: int | None = None,
    partner_same_area: Combatant | None = None,
) -> BattleState:
    """Membuat instance BattleState baru dari daftar kode monster."""
    players = {initiator.actor_id: initiator}
    if partner_same_area is not None:
        players[partner_same_area.actor_id] = partner_same_area

    enemies: dict[str, Combatant] = {}
    is_boss = False
    for idx, code in enumerate(monster_codes, start=1):
        mdef = get_monster_definition(code)
        if mdef.get("is_boss"):
            is_boss = True
        enemy_id = f"enemy_{idx}_{code}"
        enemies[enemy_id] = Combatant(
            actor_id=enemy_id,
            name=str(mdef["name"]),
            is_player=False,
            max_hp=int(mdef["max_hp"]),
            current_hp=int(mdef["max_hp"]),
            atk=int(mdef["atk"]),
            defense=int(mdef["defense"]),
            agi=int(mdef["agi"]),
            crit_chance=0.05,
            monster_code=code,
        )

    return BattleState(
        region=region,
        floor=floor,
        is_boss=is_boss,
        players=players,
        enemies=enemies,
    )
