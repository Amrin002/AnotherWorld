extends Node

## Menyimpan state klien hasil kiriman server dan memancarkan sinyal ke UI/Scene.

signal world_joined(payload: Dictionary)
signal partner_connected(partner_data: Dictionary)
signal partner_disconnected(partner_data: Dictionary)
signal partner_moved(move_data: Dictionary)
signal partner_region_changed(region_data: Dictionary)
signal ws_status_changed(connected: bool, status_text: String)
signal server_error_received(code: String, message: String)
signal battle_started(battle_data: Dictionary)
signal partner_battle_invite(invite_data: Dictionary)
signal battle_turn_resolved(turn_data: Dictionary)
signal battle_ended(ended_data: Dictionary)
signal farm_plot_updated(plot_data: Dictionary)
signal action_stats_changed
signal quick_slots_changed
signal player_downed_changed(is_downed: bool)
signal action_combat_message(text: String, color: Color)

var jwt_token: String = ""
var account: Dictionary = {}
var active_world: Dictionary = {}
var self_character: Dictionary = {}
var partner_state: Dictionary = {"online": false}
var world_clock: Dictionary = {}
var active_battle: Dictionary = {}
var pending_battle_request: Dictionary = {}
var resource_cooldowns: Dictionary = {}  # "region:node_key" -> unix timestamp (float)
var offline_farm_plots: Dictionary = {}  # "x,y" -> {"status", "crop_code", "ready_at_unix"}
var farm_plots_snapshot: Array = []
var dungeon_progress: Dictionary = {
	"dungeon_code": "ancient_depths",
	"highest_floor_unlocked": 1,
	"checkpoint_floor": 1,
}
var current_dungeon_floor: int = 1
var is_ws_connected: bool = false
var pending_spawn_position: Vector2 = Vector2(-1.0, -1.0)

# Real-Time Action RPG Combat state (AC-001, AC-002, AC-003)
var action_max_hp: int = 120
var action_hp: int = 120
var action_max_stamina: float = 100.0
var action_stamina: float = 100.0
var action_downed: bool = false
var action_atk_buff: int = 0
var action_def_buff: int = 0
var action_buff_timer: float = 0.0
var offline_level: int = 1
var offline_exp: int = 0
var offline_personal_gold: int = 150
var quick_slots: Array = [
	{
		"code": "health_potion_s",
		"short_name": "Pot",
		"name": "Health Potion",
		"qty": 4,
		"hp_restore": 45,
		"stamina_restore": 0.0,
		"atk_buff": 0,
		"def_buff": 0,
		"buff_sec": 0.0,
		"revive": false,
	},
	{
		"code": "turnip_soup",
		"short_name": "Sup",
		"name": "Turnip Soup",
		"qty": 3,
		"hp_restore": 30,
		"stamina_restore": 65.0,
		"atk_buff": 6,
		"def_buff": 4,
		"buff_sec": 25.0,
		"revive": false,
	},
	{
		"code": "revive_herb",
		"short_name": "Herb",
		"name": "Revive Herb",
		"qty": 2,
		"hp_restore": 35,
		"stamina_restore": 25.0,
		"atk_buff": 0,
		"def_buff": 0,
		"buff_sec": 0.0,
		"revive": true,
	},
]


func clear_session() -> void:
	jwt_token = ""
	account = {}
	active_world = {}
	self_character = {}
	partner_state = {"online": false}
	world_clock = {}
	active_battle = {}
	pending_battle_request = {}
	resource_cooldowns = {}
	offline_farm_plots = {}
	farm_plots_snapshot = []
	dungeon_progress = {
		"dungeon_code": "ancient_depths",
		"highest_floor_unlocked": 1,
		"checkpoint_floor": 1,
	}
	current_dungeon_floor = 1
	is_ws_connected = false
	pending_spawn_position = Vector2(-1.0, -1.0)
	reset_action_combat_state()


func set_pending_spawn(pos: Vector2) -> void:
	pending_spawn_position = pos


func consume_pending_spawn(default_pos: Vector2) -> Vector2:
	if pending_spawn_position.x >= 0.0 and pending_spawn_position.y >= 0.0:
		var target := pending_spawn_position
		pending_spawn_position = Vector2(-1.0, -1.0)
		return target
	return default_pos


func set_pending_battle_request(monster_codes: Array, region: String, floor_val: Variant = null) -> void:
	pending_battle_request = {
		"monster_codes": monster_codes.duplicate(),
		"region": region,
		"floor": floor_val,
	}


func consume_pending_battle_request() -> Dictionary:
	var req := pending_battle_request.duplicate(true)
	pending_battle_request = {}
	return req


func set_resource_cooldown_seconds(resource_key: String, seconds: float) -> void:
	if seconds <= 0.0:
		resource_cooldowns.erase(resource_key)
		return
	resource_cooldowns[resource_key] = Time.get_unix_time_from_system() + seconds


func set_resource_cooldown_iso(resource_key: String, iso_utc: String, fallback_seconds: float = 30.0) -> void:
	if iso_utc.is_empty():
		set_resource_cooldown_seconds(resource_key, fallback_seconds)
		return
	var cleaned := iso_utc.strip_edges()
	if cleaned.ends_with("Z"):
		cleaned = cleaned.substr(0, cleaned.length() - 1)
	var plus_idx := cleaned.find("+")
	if plus_idx > 10:
		cleaned = cleaned.substr(0, plus_idx)
	var dot_idx := cleaned.find(".")
	if dot_idx > 10:
		cleaned = cleaned.substr(0, dot_idx)
	var target_unix := Time.get_unix_time_from_datetime_string(cleaned)
	var now_unix := Time.get_unix_time_from_system()
	if target_unix > now_unix:
		resource_cooldowns[resource_key] = float(target_unix)
	else:
		set_resource_cooldown_seconds(resource_key, fallback_seconds)


func get_resource_cooldown_remaining(resource_key: String) -> float:
	if not resource_cooldowns.has(resource_key):
		return 0.0
	var rem := float(resource_cooldowns[resource_key]) - Time.get_unix_time_from_system()
	if rem <= 0.0:
		resource_cooldowns.erase(resource_key)
		return 0.0
	return rem


func apply_world_joined(payload: Dictionary) -> void:
	world_clock = payload.get("world_clock", {})
	var self_data: Dictionary = payload.get("self", {})
	if not self_data.is_empty():
		self_character.merge(self_data, true)
		if self_data.has("household_gold"):
			active_world["household_gold"] = int(self_data["household_gold"])
	partner_state = payload.get("partner", {"online": false})
	var battle_data: Variant = payload.get("active_battle", null)
	if typeof(battle_data) == TYPE_DICTIONARY and not battle_data.is_empty():
		active_battle = battle_data.duplicate(true)
	else:
		active_battle = {}
	var plots_data: Variant = payload.get("farm_plots", null)
	if typeof(plots_data) == TYPE_ARRAY:
		farm_plots_snapshot = plots_data.duplicate(true)
	var prog_data: Variant = payload.get("dungeon_progress", null)
	if typeof(prog_data) == TYPE_DICTIONARY and not prog_data.is_empty():
		dungeon_progress.merge(prog_data, true)
	sync_action_stats_from_character()
	world_joined.emit(payload)


func apply_partner_connected(payload: Dictionary) -> void:
	partner_state = payload.duplicate(true)
	partner_state["online"] = true
	partner_connected.emit(partner_state)


func apply_partner_disconnected(payload: Dictionary) -> void:
	partner_state["online"] = false
	partner_disconnected.emit(payload)


func apply_partner_moved(payload: Dictionary) -> void:
	partner_state["online"] = true
	partner_state.merge(payload, true)
	partner_moved.emit(payload)


func apply_partner_region_changed(payload: Dictionary) -> void:
	partner_state["online"] = true
	partner_state.merge(payload, true)
	partner_region_changed.emit(partner_state)


func apply_battle_started(payload: Dictionary) -> void:
	active_battle = payload.duplicate(true)
	battle_started.emit(active_battle)


func apply_partner_battle_invite(payload: Dictionary) -> void:
	partner_battle_invite.emit(payload)


func apply_battle_turn_resolved(payload: Dictionary) -> void:
	if payload.has("battle"):
		active_battle = payload["battle"].duplicate(true)
	battle_turn_resolved.emit(payload)


func apply_battle_ended(payload: Dictionary) -> void:
	active_battle = {}
	var prog_data: Variant = payload.get("dungeon_progress", null)
	if typeof(prog_data) == TYPE_DICTIONARY and not prog_data.is_empty():
		dungeon_progress.merge(prog_data, true)
	battle_ended.emit(payload)


func apply_farm_plot_updated(payload: Dictionary) -> void:
	var gx := int(payload.get("grid_x", -1))
	var gy := int(payload.get("grid_y", -1))
	if gx >= 0 and gy >= 0:
		var updated := false
		for i in range(farm_plots_snapshot.size()):
			var existing: Variant = farm_plots_snapshot[i]
			if typeof(existing) == TYPE_DICTIONARY and int(existing.get("grid_x", -1)) == gx and int(existing.get("grid_y", -1)) == gy:
				farm_plots_snapshot[i] = payload.duplicate(true)
				updated = true
				break
		if not updated:
			farm_plots_snapshot.append(payload.duplicate(true))
	farm_plot_updated.emit(payload)


# ==============================================================================
# REAL-TIME ACTION RPG COMBAT STATE (AC-001, AC-002, AC-003)
# ==============================================================================

func reset_action_combat_state() -> void:
	action_max_hp = 120
	action_hp = 120
	action_max_stamina = 100.0
	action_stamina = 100.0
	action_downed = false
	action_atk_buff = 0
	action_def_buff = 0
	action_buff_timer = 0.0
	offline_level = 1
	offline_exp = 0
	offline_personal_gold = 150
	quick_slots = [
		{
			"code": "health_potion_s",
			"short_name": "Pot",
			"name": "Health Potion",
			"qty": 4,
			"hp_restore": 45,
			"stamina_restore": 0.0,
			"atk_buff": 0,
			"def_buff": 0,
			"buff_sec": 0.0,
			"revive": false,
		},
		{
			"code": "turnip_soup",
			"short_name": "Sup",
			"name": "Turnip Soup",
			"qty": 3,
			"hp_restore": 30,
			"stamina_restore": 65.0,
			"atk_buff": 6,
			"def_buff": 4,
			"buff_sec": 25.0,
			"revive": false,
		},
		{
			"code": "revive_herb",
			"short_name": "Herb",
			"name": "Revive Herb",
			"qty": 2,
			"hp_restore": 35,
			"stamina_restore": 25.0,
			"atk_buff": 0,
			"def_buff": 0,
			"buff_sec": 0.0,
			"revive": true,
		},
	]
	action_stats_changed.emit()
	quick_slots_changed.emit()
	player_downed_changed.emit(false)


func sync_action_stats_from_character() -> void:
	var derived: Dictionary = self_character.get("derived", {})
	var target_max_hp := int(derived.get("max_hp", 110 + (offline_level * 12)))
	target_max_hp = maxi(80, target_max_hp)
	var prev_max := maxi(1, action_max_hp)
	action_max_hp = target_max_hp
	if action_hp <= 0 and not action_downed:
		action_hp = action_max_hp
	elif prev_max != target_max_hp and not action_downed:
		var ratio := clampf(float(action_hp) / float(prev_max), 0.1, 1.0)
		action_hp = clampi(int(round(ratio * float(action_max_hp))), 1, action_max_hp)
	else:
		action_hp = clampi(action_hp, 0, action_max_hp)
	action_stats_changed.emit()


func get_action_attack_power() -> int:
	var derived: Dictionary = self_character.get("derived", {})
	var base_atk := int(derived.get("attack", 16 + (offline_level * 3)))
	return maxi(10, base_atk + action_atk_buff)


func get_action_defense() -> int:
	var derived: Dictionary = self_character.get("derived", {})
	var base_def := int(derived.get("defense", 4 + offline_level))
	return maxi(1, base_def + action_def_buff)


func get_action_crit_chance() -> float:
	var derived: Dictionary = self_character.get("derived", {})
	var crit_pct := float(derived.get("crit_chance", 0.14))
	if crit_pct > 1.0:
		crit_pct *= 0.01
	return clampf(crit_pct, 0.08, 0.45)


func consume_combat_stamina(cost: float) -> bool:
	if action_downed:
		return false
	if action_stamina < cost:
		return false
	action_stamina = maxf(0.0, action_stamina - cost)
	action_stats_changed.emit()
	return true


func regen_combat_stamina(delta: float, rate: float = 28.0) -> void:
	if action_downed or action_stamina >= action_max_stamina:
		return
	var prev := action_stamina
	action_stamina = minf(action_max_stamina, action_stamina + (rate * delta))
	if absf(action_stamina - prev) >= 0.05:
		action_stats_changed.emit()


func tick_action_buffs(delta: float) -> void:
	if action_buff_timer <= 0.0:
		return
	action_buff_timer = maxf(0.0, action_buff_timer - delta)
	if action_buff_timer <= 0.0:
		action_atk_buff = 0
		action_def_buff = 0
		action_stats_changed.emit()


func apply_action_damage(raw_damage: int) -> int:
	if action_downed:
		return 0
	var defense := get_action_defense()
	var mitigated := maxi(2, raw_damage - int(floor(float(defense) * 0.45)))
	action_hp = maxi(0, action_hp - mitigated)
	action_stats_changed.emit()
	if action_hp <= 0:
		action_downed = true
		action_stamina = 0.0
		player_downed_changed.emit(true)
		action_stats_changed.emit()
	return mitigated


func heal_action_hp(amount: int) -> int:
	if amount <= 0 or action_downed:
		return 0
	var before := action_hp
	action_hp = mini(action_max_hp, action_hp + amount)
	var gained := action_hp - before
	if gained > 0:
		action_stats_changed.emit()
	return gained


func use_quick_slot(slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= quick_slots.size():
		return {"ok": false, "message": "Slot tidak valid."}
	var slot: Dictionary = quick_slots[slot_idx]
	var qty := int(slot.get("qty", 0))
	if qty <= 0:
		return {"ok": false, "message": "%s habis!" % str(slot.get("name", "Item"))}

	var is_revive := bool(slot.get("revive", false))
	if action_downed:
		return {"ok": false, "message": "Sedang tumbang! Tunggu rekan atau bangkit di desa."}

	var hp_add := int(slot.get("hp_restore", 0))
	var sta_add := float(slot.get("stamina_restore", 0.0))
	var atk_b := int(slot.get("atk_buff", 0))
	var def_b := int(slot.get("def_buff", 0))
	var buff_sec := float(slot.get("buff_sec", 0.0))

	if hp_add > 0 and sta_add <= 0.0 and buff_sec <= 0.0 and action_hp >= action_max_hp and not is_revive:
		return {"ok": false, "message": "HP sudah penuh!"}

	slot["qty"] = qty - 1
	quick_slots[slot_idx] = slot

	var hp_gained := heal_action_hp(hp_add)
	if sta_add > 0.0:
		action_stamina = minf(action_max_stamina, action_stamina + sta_add)
	if buff_sec > 0.0:
		action_atk_buff = maxi(action_atk_buff, atk_b)
		action_def_buff = maxi(action_def_buff, def_b)
		action_buff_timer = maxf(action_buff_timer, buff_sec)

	action_stats_changed.emit()
	quick_slots_changed.emit()

	var msg_parts: Array[String] = []
	if hp_gained > 0:
		msg_parts.append("+%d HP" % hp_gained)
	if sta_add > 0.0:
		msg_parts.append("+%d STA" % int(sta_add))
	if buff_sec > 0.0:
		msg_parts.append("+%d ATK" % atk_b)
	var summary := " ".join(msg_parts) if not msg_parts.is_empty() else str(slot.get("name", "Item"))
	return {
		"ok": true,
		"item_name": str(slot.get("name", "Item")),
		"summary": summary,
		"hp_gained": hp_gained,
		"stamina_gained": sta_add,
		"buff_applied": buff_sec > 0.0,
		"revive": is_revive,
	}


func revive_player(hp_ratio: float = 0.5) -> void:
	action_downed = false
	action_hp = maxi(1, int(round(float(action_max_hp) * clampf(hp_ratio, 0.25, 1.0))))
	action_stamina = action_max_stamina * 0.65
	player_downed_changed.emit(false)
	action_stats_changed.emit()


func apply_soft_death_penalty() -> Dictionary:
	# Keputusan 5A: Soft Death Penalty -5% Personal Gold, respawn penuh di Desa.
	var current_gold := int(self_character.get("personal_gold", offline_personal_gold))
	var penalty := int(floor(float(current_gold) * 0.05))
	var remaining := maxi(0, current_gold - penalty)
	if self_character.has("personal_gold"):
		self_character["personal_gold"] = remaining
	offline_personal_gold = remaining
	action_downed = false
	action_hp = action_max_hp
	action_stamina = action_max_stamina
	action_atk_buff = 0
	action_def_buff = 0
	action_buff_timer = 0.0
	player_downed_changed.emit(false)
	action_stats_changed.emit()
	return {"penalty_gold": penalty, "remaining_gold": remaining}


func grant_action_reward(exp_gain: int, gold_gain: int, refill_potion: bool = false) -> Dictionary:
	offline_exp += exp_gain
	offline_personal_gold += gold_gain
	if self_character.has("personal_gold"):
		self_character["personal_gold"] = int(self_character["personal_gold"]) + gold_gain

	var leveled_up := false
	var needed := offline_level * 60
	while offline_exp >= needed:
		offline_exp -= needed
		offline_level += 1
		leveled_up = true
		action_max_hp += 12
		action_hp = action_max_hp
		action_stamina = action_max_stamina
		needed = offline_level * 60

	if refill_potion and quick_slots.size() > 0:
		quick_slots[0]["qty"] = mini(9, int(quick_slots[0].get("qty", 0)) + 1)
		quick_slots_changed.emit()

	action_stats_changed.emit()
	return {
		"exp": exp_gain,
		"gold": gold_gain,
		"leveled_up": leveled_up,
		"level": offline_level,
	}

