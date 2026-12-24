extends Node2D

## Wilayah Ironpeak (Puncak Besi) — Menambang bijih besi & kristal (Tiket T-013 + Q-001 + Q-003 + Q-004).
## Terhubung alami ke utara Greenvale Village melalui portal tepi selatan.

const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")
const OFFLINE_MINE_COOLDOWNS: Dictionary = {
	"ore_vein_1": 25.0,
	"crystal_1": 35.0,
}

@onready var player: CharacterBody2D = $Player
@onready var mine_ore_btn: Button = $CanvasLayer/HUD/BottomBar/MineOreButton
@onready var mine_gem_btn: Button = $CanvasLayer/HUD/BottomBar/MineGemButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton

var _mining_in_flight: Dictionary = {}
var _vein_sprites: Dictionary = {}


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	mine_ore_btn.pressed.connect(_on_mine_pressed.bind("ore_vein_1", "ironpeak_ore_vein"))
	mine_gem_btn.pressed.connect(_on_mine_pressed.bind("crystal_1", "ironpeak_crystal"))
	back_button.pressed.connect(_on_back_pressed)

	if player != null:
		player.global_position = GameState.consume_pending_spawn(player.global_position)
		if player.has_method("set_camera_limits"):
			player.set_camera_limits(0, 0, 480, 270)
		if not GameState.self_character.is_empty():
			player.set_character_identity(
				str(GameState.self_character.get("name", "Player")),
				Color("#3a8f5c"),
				Color("#3b2f2f")
			)

	NetworkManager.send_ws_event(
		"change_region",
		{
			"target_region": "ironpeak",
			"spawn_x": player.global_position.x if player != null else 240.0,
			"spawn_y": player.global_position.y if player != null else 214.0,
		}
	)
	_decorate_ironpeak()
	_setup_interactables_and_portals()
	_setup_touch_controls()
	DayNightController.attach_to_region(self, "outdoor", Color(0.95, 0.95, 1.0))
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "ironpeak")
	_refresh_mining_ui()


var _ui_poll_accum: float = 0.0


func _process(delta: float) -> void:
	_ui_poll_accum += delta
	if _ui_poll_accum >= 0.25:
		_ui_poll_accum = 0.0
		_refresh_mining_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and player != null:
		if InteractableZoneScript.trigger_nearest(player.global_position):
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _decorate_ironpeak() -> void:
	y_sort_enabled = true
	var ground := get_node_or_null("RockGround")
	if ground != null:
		ground.z_index = -10

	# Q-005: TileMapLayer lantai batu Ironpeak & jalan setapak masuk dari selatan
	MapVisualHelper.build_tilemap_ground(
		self,
		480,
		270,
		"rock",
		[Rect2(208, 176, 64, 96)],
		Color(0.95, 0.94, 1.0),
		-9
	)
	MapVisualHelper.scatter_ground_decor(
		self,
		[
			{"pos": Vector2(118, 86), "frame": 12},
			{"pos": Vector2(268, 94), "frame": 13},
			{"pos": Vector2(362, 136), "frame": 14},
			{"pos": Vector2(158, 174), "frame": 12},
			{"pos": Vector2(342, 212), "frame": 15},
		],
		-6,
		Color(0.75, 0.74, 0.80)
	)

	# Q-001 + Q-006 + B-003: Semua batu besar & urat bijih tambang dibungkus StaticBody2D dengan collider penuh
	var props := [
		{
			"path": "res://assets/sprites/custom/environment/rock_big.png",
			"pos": Vector2(75, 100),
			"scale": 0.18,
			"col_size": Vector2(36, 26),
			"spr_off": Vector2(0, -10),
			"col_off": Vector2(0, -7),
		},
		{
			"path": "res://assets/sprites/custom/environment/rock_big.png",
			"pos": Vector2(400, 115),
			"scale": 0.17,
			"col_size": Vector2(34, 24),
			"spr_off": Vector2(0, -10),
			"col_off": Vector2(0, -7),
		},
		{
			"path": "res://assets/sprites/custom/environment/rock_mossy.png",
			"pos": Vector2(125, 203),
			"scale": 0.14,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -6),
			"col_off": Vector2(0, -5),
		},
		{
			"key": "ore_vein_1",
			"path": "res://assets/sprites/custom/environment/rock_ore.png",
			"pos": Vector2(210, 122),
			"scale": 0.25,
			"col_size": Vector2(24, 18),
			"spr_off": Vector2(0, -11),
			"col_off": Vector2(0, -8),
		},
		{
			"key": "crystal_1",
			"path": "res://assets/sprites/custom/environment/rock_ore.png",
			"pos": Vector2(310, 157),
			"scale": 0.25,
			"col_size": Vector2(24, 18),
			"spr_off": Vector2(0, -11),
			"col_off": Vector2(0, -8),
		},
	]
	for p in props:
		var body := WorldPropHelper.spawn_solid_prop(
			self,
			p["path"],
			p["pos"],
			float(p["scale"]),
			p["col_size"],
			p["spr_off"],
			p.get("col_off", Vector2.ZERO)
		)
		if p.has("key"):
			var spr := body.get_node_or_null("Sprite2D") as Sprite2D
			if spr != null:
				_vein_sprites[str(p["key"])] = spr

	WorldPropHelper.add_map_boundaries(self, Rect2(8, 36, 464, 226))


func _setup_interactables_and_portals() -> void:
	# Interaksi [E] langsung pada dua urat bijih tambang (dengan status cooldown B-006)
	InteractableZoneScript.create_zone(
		self,
		Vector2(210, 122),
		34.0,
		"Tambang Besi",
		_on_mine_pressed.bind("ore_vein_1", "ironpeak_ore_vein"),
		Vector2(0, -28),
		func() -> String:
			return _get_vein_prompt("ore_vein_1", "Tambang Besi")
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(310, 157),
		34.0,
		"Tambang Kristal",
		_on_mine_pressed.bind("crystal_1", "ironpeak_crystal"),
		Vector2(0, -28),
		func() -> String:
			return _get_vein_prompt("crystal_1", "Tambang Kristal")
	)

	# Q-004: Portal selatan kembali ke utara Greenvale Village
	PortalGateScript.create_portal(
		self,
		Vector2(240, 248),
		Vector2(48, 18),
		"↓ Greenvale",
		"res://scenes/world/GreenvaleVillage.tscn",
		"greenvale_village",
		Vector2(408, 62),
		Color(0.60, 0.90, 0.45)
	)


func _setup_touch_controls() -> void:
	var hud := get_node_or_null("CanvasLayer/HUD")
	if hud == null or player == null:
		return
	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	if touch.has_signal("direction_changed"):
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(func(): InteractableZoneScript.trigger_nearest(player.global_position))
	ActionCombatHUDScript.attach(self, hud, player, 28.0, touch)


func _cooldown_key(node_key: String) -> String:
	return "ironpeak:" + node_key


func _get_vein_prompt(node_key: String, default_label: String) -> String:
	if bool(_mining_in_flight.get(node_key, false)):
		return "Menambang..."
	var rem := GameState.get_resource_cooldown_remaining(_cooldown_key(node_key))
	if rem > 0.0:
		return "Regenerasi (%dd)" % int(ceil(rem))
	return default_label


func _refresh_mining_ui() -> void:
	_update_single_vein_ui("ore_vein_1", mine_ore_btn, "Tambang Besi")
	_update_single_vein_ui("crystal_1", mine_gem_btn, "Tambang Kristal")


func _update_single_vein_ui(node_key: String, btn: Button, base_text: String) -> void:
	var rem := GameState.get_resource_cooldown_remaining(_cooldown_key(node_key))
	var busy := bool(_mining_in_flight.get(node_key, false))
	if btn != null:
		var target_disabled := false
		var target_text := base_text
		if busy:
			target_disabled = true
			target_text = "Menambang..."
		elif rem > 0.0:
			target_disabled = true
			target_text = "%s (%dd)" % [base_text.replace("Tambang ", ""), int(ceil(rem))]
		if btn.disabled != target_disabled:
			btn.disabled = target_disabled
		if btn.text != target_text:
			btn.text = target_text
	if _vein_sprites.has(node_key):
		var spr: Sprite2D = _vein_sprites[node_key]
		if is_instance_valid(spr):
			var target_col := Color(0.55, 0.56, 0.62, 1.0) if rem > 0.0 else Color.WHITE
			if spr.modulate != target_col:
				spr.modulate = target_col


func _parse_remaining_seconds_from_error(msg: String, fallback_sec: float) -> float:
	var rx := RegEx.new()
	rx.compile("(\\d+)\\s*detik")
	var m := rx.search(msg)
	if m != null:
		return maxf(2.0, float(int(m.get_string(1))))
	return fallback_sec


func _on_mine_pressed(node_key: String, resource_code: String) -> void:
	var vein_pos := Vector2(210.0, 114.0) if node_key == "ore_vein_1" else Vector2(310.0, 148.0)
	if bool(_mining_in_flight.get(node_key, false)):
		return
	var cd_key := _cooldown_key(node_key)
	var rem := GameState.get_resource_cooldown_remaining(cd_key)
	if rem > 0.0:
		var sec_left := int(ceil(rem))
		status_label.text = "Urat tambang sedang regenerasi (%d detik lagi)." % sec_left
		MapVisualHelper.spawn_world_floating_text(self, vein_pos, "Regenerasi %dd" % sec_left, Color(1.0, 0.78, 0.52))
		return

	var world_id: String = str(GameState.active_world.get("world_id", ""))
	var spark_color := Color(0.98, 0.78, 0.40) if node_key == "ore_vein_1" else Color(0.55, 0.90, 1.0)
	MapVisualHelper.spawn_pixel_burst(self, vein_pos, spark_color, 7)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("hit")

	if world_id.is_empty():
		var offline_cd := float(OFFLINE_MINE_COOLDOWNS.get(node_key, 25.0))
		GameState.set_resource_cooldown_seconds(cd_key, offline_cd)
		var label_name := "Bijih Besi" if node_key == "ore_vein_1" else "Kristal"
		status_label.text = "Mode offline: dapat %s x1! (Cooldown %dd)" % [label_name, int(offline_cd)]
		MapVisualHelper.spawn_world_floating_text(self, vein_pos, "+1 %s!" % label_name, spark_color)
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_refresh_mining_ui()
		return

	_mining_in_flight[node_key] = true
	_refresh_mining_ui()
	status_label.text = "Menambang..."
	var res := await NetworkManager.harvest_resource(world_id, "ironpeak", node_key, resource_code)
	_mining_in_flight[node_key] = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		var err_msg := str(res["error_message"])
		if int(res.get("status", 0)) == 409:
			var parsed_rem := _parse_remaining_seconds_from_error(err_msg, 30.0)
			GameState.set_resource_cooldown_seconds(cd_key, parsed_rem)
		status_label.text = err_msg
		MapVisualHelper.spawn_world_floating_text(self, vein_pos, "Sedang regenerasi", Color(1.0, 0.72, 0.55))
		_refresh_mining_ui()
		return
	var data: Dictionary = res["data"]
	var item_code := str(data.get("item_code", resource_code))
	var qty := int(data.get("quantity", 1))
	var fallback_cd := 720.0 if node_key == "ore_vein_1" else 1200.0
	GameState.set_resource_cooldown_iso(cd_key, str(data.get("respawn_at", "")), fallback_cd)
	status_label.text = "Dapat %s x%d!" % [item_code, qty]
	MapVisualHelper.spawn_world_floating_text(self, vein_pos, "+%d %s!" % [qty, item_code], spark_color)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	_refresh_mining_ui()


func _on_back_pressed() -> void:
	GameState.set_pending_spawn(Vector2(408.0, 62.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "greenvale_village", "spawn_x": 408.0, "spawn_y": 62.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
