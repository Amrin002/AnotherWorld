extends Node

## Menyimpan state klien hasil kiriman server dan memancarkan sinyal ke UI/Scene.

signal world_joined(payload: Dictionary)
signal partner_connected(partner_data: Dictionary)
signal partner_disconnected(partner_data: Dictionary)
signal partner_moved(move_data: Dictionary)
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
var is_ws_connected: bool = false
var pending_spawn_position: Vector2 = Vector2(-1.0, -1.0)


func clear_session() -> void:
	jwt_token = ""
	account = {}
	active_world = {}
	self_character = {}
	partner_state = {"online": false}
	world_clock = {}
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


func apply_world_joined(payload: Dictionary) -> void:
	world_clock = payload.get("world_clock", {})
	var self_data: Dictionary = payload.get("self", {})
	if not self_data.is_empty():
		self_character.merge(self_data, true)
	partner_state = payload.get("partner", {"online": false})
	var battle_data: Variant = payload.get("active_battle", null)
	if typeof(battle_data) == TYPE_DICTIONARY and not battle_data.is_empty():
		active_battle = battle_data.duplicate(true)
	else:
		active_battle = {}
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
	battle_ended.emit(payload)


func apply_farm_plot_updated(payload: Dictionary) -> void:
	farm_plot_updated.emit(payload)
