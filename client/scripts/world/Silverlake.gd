extends Node2D

## Wilayah Silverlake (Danau Perak) — Memancing (Tiket T-013 + Q-001 + Q-003 + Q-004).
## Terhubung alami ke selatan Greenvale Village melalui portal tepi selatan.

const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")
const FISH_COOLDOWN_KEY: String = "silverlake:lake_spot_1"
const OFFLINE_FISH_COOLDOWN_SEC: float = 20.0

@onready var player: CharacterBody2D = $Player
@onready var fish_button: Button = $CanvasLayer/HUD/BottomBar/FishButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton

var _is_fishing: bool = false
var _ui_poll_accum: float = 0.0


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	fish_button.pressed.connect(_on_fish_pressed)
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
			"target_region": "silverlake",
			"spawn_x": player.global_position.x if player != null else 240.0,
			"spawn_y": player.global_position.y if player != null else 218.0,
		}
	)
	_decorate_silverlake()
	_setup_interactables_and_portals()
	_setup_touch_controls()
	DayNightController.attach_to_region(self, "outdoor", Color(0.95, 0.99, 1.0))
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "silverlake")
	_refresh_fish_ui()


func _process(delta: float) -> void:
	_ui_poll_accum += delta
	if _ui_poll_accum >= 0.25:
		_ui_poll_accum = 0.0
		_refresh_fish_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and player != null:
		if InteractableZoneScript.trigger_nearest(player.global_position):
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _decorate_silverlake() -> void:
	y_sort_enabled = true
	for bg_name in ["LakeWater", "Shore"]:
		var bg := get_node_or_null(bg_name)
		if bg != null:
			bg.z_index = -10

	# Q-005 + B-004: Air danau GPU shader 1 draw call (bebas watermark & 60+ FPS) + tepi pantai rumput repeat
	MapVisualHelper.build_animated_water(self, Rect2(0, 0, 480, 180), -5)

	var shore_tile := Sprite2D.new()
	shore_tile.name = "TiledGrassShore"
	shore_tile.texture = MapVisualHelper.GRASS_TEX
	shore_tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shore_tile.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	shore_tile.centered = false
	shore_tile.region_enabled = true
	shore_tile.region_rect = Rect2(0, 0, 480, 90)
	shore_tile.position = Vector2(0, 180)
	shore_tile.z_index = -6
	add_child(shore_tile)

	# Tepian pasir lembut di garis pantai
	var sand_edge := ColorRect.new()
	sand_edge.color = Color(0.82, 0.75, 0.56, 0.72)
	sand_edge.position = Vector2(0, 178)
	sand_edge.size = Vector2(480, 6)
	sand_edge.z_index = -5
	add_child(sand_edge)

	# Dermaga kayu pixel-art di tepi danau
	var dock := Sprite2D.new()
	dock.name = "WoodenDock"
	dock.texture = load("res://assets/sprites/custom/environment/wooden_dock.png")
	dock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dock.position = Vector2(240, 174)
	dock.scale = Vector2(0.28, 0.28)
	dock.z_index = -4
	add_child(dock)

	# Dekorasi teratai (sheet 96x16 = 6 frame 16x16) & batu air
	var lily_tex: Texture2D = load("res://assets/sprites/mystic_woods/tilesets/water_lillies.png")
	var lily_spots := [
		{"pos": Vector2(118, 108), "frame": 0},
		{"pos": Vector2(146, 122), "frame": 2},
		{"pos": Vector2(368, 128), "frame": 4},
	]
	for ls in lily_spots:
		var lily := Sprite2D.new()
		lily.texture = lily_tex
		lily.hframes = 6
		lily.vframes = 1
		lily.frame = int(ls["frame"])
		lily.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lily.position = ls["pos"]
		lily.scale = Vector2(1.25, 1.25)
		lily.z_index = -4
		add_child(lily)
		MapVisualHelper.attach_idle_bob(lily, 0.7, 0.02, 1.9)

	var rock_spr := Sprite2D.new()
	rock_spr.texture = load("res://assets/sprites/mystic_woods/objects/rock_in_water_01.png")
	rock_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rock_spr.scale = Vector2(1.4, 1.4)
	rock_spr.position = Vector2(330, 95)
	rock_spr.z_index = -4
	add_child(rock_spr)

	MapVisualHelper.scatter_ground_decor(
		self,
		[
			{"pos": Vector2(98, 206), "frame": 0},
			{"pos": Vector2(168, 224), "frame": 2},
			{"pos": Vector2(304, 212), "frame": 1},
			{"pos": Vector2(368, 232), "frame": 4},
		],
		-5
	)

	# Q-001 + Q-006 + B-003: Objek daratan solid berskala proporsional + collider akurat + pembatas air danau
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/tree_pine.png",
		Vector2(52, 218),
		0.125,
		Vector2(20, 16),
		Vector2(0, -18),
		Vector2(0, -2)
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/bush.png",
		Vector2(415, 212),
		0.12,
		Vector2(16, 12),
		Vector2(0, -5),
		Vector2(0, -4)
	)
	WorldPropHelper.add_blocking_zone(self, Rect2(0, 0, 480, 178), "WaterBoundary")
	WorldPropHelper.add_map_boundaries(self, Rect2(8, 36, 464, 226))


func _setup_interactables_and_portals() -> void:
	# Interaksi [E] memancing di tepi dermaga (dengan status cooldown B-006)
	InteractableZoneScript.create_zone(
		self,
		Vector2(240, 188),
		26.0,
		"Pancing Ikan",
		_on_fish_pressed,
		Vector2(0, -24),
		func() -> String:
			var rem := GameState.get_resource_cooldown_remaining(FISH_COOLDOWN_KEY)
			if _is_fishing:
				return "Memancing..."
			if rem > 0.0:
				return "Ikan Respawn (%dd)" % int(ceil(rem))
			return "Pancing Ikan"
	)

	# Q-004: Portal selatan kembali ke Greenvale Village
	PortalGateScript.create_portal(
		self,
		Vector2(240, 248),
		Vector2(48, 18),
		"↓ Greenvale",
		"res://scenes/world/GreenvaleVillage.tscn",
		"greenvale_village",
		Vector2(180, 340),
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


func _refresh_fish_ui() -> void:
	if fish_button == null:
		return
	var rem := GameState.get_resource_cooldown_remaining(FISH_COOLDOWN_KEY)
	var target_disabled := false
	var target_text := "Pancing Ikan"
	if _is_fishing:
		target_disabled = true
		target_text = "Memancing..."
	elif rem > 0.0:
		target_disabled = true
		target_text = "Tunggu %dd" % int(ceil(rem))
	if fish_button.disabled != target_disabled:
		fish_button.disabled = target_disabled
	if fish_button.text != target_text:
		fish_button.text = target_text


func _parse_remaining_seconds_from_error(msg: String, fallback_sec: float) -> float:
	var rx := RegEx.new()
	rx.compile("(\\d+)\\s*detik")
	var m := rx.search(msg)
	if m != null:
		return maxf(2.0, float(int(m.get_string(1))))
	return fallback_sec


func _on_fish_pressed() -> void:
	var splash_pos := Vector2(240.0, 162.0)
	if _is_fishing:
		return
	var rem := GameState.get_resource_cooldown_remaining(FISH_COOLDOWN_KEY)
	if rem > 0.0:
		var sec_left := int(ceil(rem))
		status_label.text = "Spot pancing sedang regenerasi (%d detik lagi)." % sec_left
		MapVisualHelper.spawn_world_floating_text(self, splash_pos, "Tunggu %dd" % sec_left, Color(1.0, 0.78, 0.52))
		return

	var world_id: String = str(GameState.active_world.get("world_id", ""))
	MapVisualHelper.spawn_pixel_burst(self, splash_pos, Color(0.55, 0.88, 1.0), 7)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("water")

	if world_id.is_empty():
		GameState.set_resource_cooldown_seconds(FISH_COOLDOWN_KEY, OFFLINE_FISH_COOLDOWN_SEC)
		status_label.text = "Mode offline: dapat Ikan Perak x1! (Cooldown %dd)" % int(OFFLINE_FISH_COOLDOWN_SEC)
		MapVisualHelper.spawn_world_floating_text(self, splash_pos, "+1 Ikan Perak!", Color(0.62, 0.92, 1.0))
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_refresh_fish_ui()
		return

	_is_fishing = true
	_refresh_fish_ui()
	status_label.text = "Melempar kail..."
	var res := await NetworkManager.harvest_resource(world_id, "silverlake", "lake_spot_1", "silverlake_fish_spot")
	_is_fishing = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		var err_msg := str(res["error_message"])
		if int(res.get("status", 0)) == 409:
			var parsed_rem := _parse_remaining_seconds_from_error(err_msg, 30.0)
			GameState.set_resource_cooldown_seconds(FISH_COOLDOWN_KEY, parsed_rem)
		status_label.text = err_msg
		MapVisualHelper.spawn_world_floating_text(self, splash_pos, "Belum ada ikan...", Color(1.0, 0.72, 0.55))
		_refresh_fish_ui()
		return
	var data: Dictionary = res["data"]
	var item_code := str(data.get("item_code", "silver_fish"))
	var qty := int(data.get("quantity", 1))
	GameState.set_resource_cooldown_iso(FISH_COOLDOWN_KEY, str(data.get("respawn_at", "")), 300.0)
	status_label.text = "Berhasil memancing %s x%d!" % [item_code, qty]
	MapVisualHelper.spawn_world_floating_text(self, splash_pos, "+%d %s!" % [qty, item_code], Color(0.65, 0.96, 1.0))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	_refresh_fish_ui()


func _on_back_pressed() -> void:
	GameState.set_pending_spawn(Vector2(180.0, 340.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "greenvale_village", "spawn_x": 180.0, "spawn_y": 340.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
