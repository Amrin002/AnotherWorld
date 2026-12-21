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
