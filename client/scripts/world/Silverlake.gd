extends Node2D

## Wilayah Silverlake (Danau Perak) — Memancing (Tiket T-013 + Q-001 + Q-003 + Q-004).
## Terhubung alami ke selatan Greenvale Village melalui portal tepi selatan.

const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@onready var player: CharacterBody2D = $Player
@onready var fish_button: Button = $CanvasLayer/HUD/BottomBar/FishButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton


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

	# Q-005: Air danau beranimasi (water1..6.png) & tepi pantai rumput TileMapLayer
	MapVisualHelper.build_animated_water(self, Rect2(0, 0, 480, 180), -5)

	var shore_tile := TextureRect.new()
	shore_tile.name = "TiledGrassShore"
	shore_tile.texture = MapVisualHelper.GRASS_TEX
	shore_tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shore_tile.stretch_mode = TextureRect.STRETCH_TILE
	shore_tile.position = Vector2(0, 180)
	shore_tile.size = Vector2(480, 90)
	shore_tile.z_index = -6
	add_child(shore_tile)

	# Tepian pasir lembut di garis pantai
	var sand_edge := ColorRect.new()
	sand_edge.color = Color(0.82, 0.75, 0.56, 0.72)
	sand_edge.position = Vector2(0, 178)
	sand_edge.size = Vector2(480, 6)
	sand_edge.z_index = -5
	add_child(sand_edge)

	# Dermaga kayu sederhana di tepi danau
	var dock := ColorRect.new()
	dock.color = Color(0.55, 0.37, 0.21, 1.0)
	dock.position = Vector2(224, 172)
	dock.size = Vector2(32, 18)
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

	# Q-001 + Q-006: Objek daratan solid berskala proporsional + pembatas air danau
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/tree_pine.png",
		Vector2(52, 218),
		0.125,
		Vector2(14, 10),
		Vector2(0, -18)
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/bush.png",
		Vector2(415, 212),
		0.12,
		Vector2(14, 8),
		Vector2(0, -5)
	)
	WorldPropHelper.add_blocking_zone(self, Rect2(0, 0, 480, 178), "WaterBoundary")
	WorldPropHelper.add_map_boundaries(self, Rect2(8, 36, 464, 226))


func _setup_interactables_and_portals() -> void:
	# Interaksi [E] memancing di tepi dermaga
	InteractableZoneScript.create_zone(
		self,
		Vector2(240, 188),
		24.0,
		"Pancing Ikan",
		_on_fish_pressed,
		Vector2(0, -24)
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


func _on_fish_pressed() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	var splash_pos := Vector2(240.0, 162.0)
	MapVisualHelper.spawn_pixel_burst(self, splash_pos, Color(0.55, 0.88, 1.0), 7)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("water")

	if world_id.is_empty():
		status_label.text = "Mode offline: dapat Ikan Perak x1!"
		MapVisualHelper.spawn_world_floating_text(self, splash_pos, "+1 Ikan Perak!", Color(0.62, 0.92, 1.0))
		return

	fish_button.disabled = true
	status_label.text = "Melempar kail..."
	var res := await NetworkManager.harvest_resource(world_id, "silverlake", "lake_spot_1", "silverlake_fish_spot")
	fish_button.disabled = false
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		MapVisualHelper.spawn_world_floating_text(self, splash_pos, "Belum ada ikan...", Color(1.0, 0.72, 0.55))
		return
	var data: Dictionary = res["data"]
	var item_code := str(data.get("item_code", "silver_fish"))
	var qty := int(data.get("quantity", 1))
	status_label.text = "Berhasil memancing %s x%d!" % [item_code, qty]
	MapVisualHelper.spawn_world_floating_text(self, splash_pos, "+%d %s!" % [qty, item_code], Color(0.65, 0.96, 1.0))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")


func _on_back_pressed() -> void:
	GameState.set_pending_spawn(Vector2(180.0, 340.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "greenvale_village", "spawn_x": 180.0, "spawn_y": 340.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
