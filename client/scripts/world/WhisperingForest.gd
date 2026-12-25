extends Node2D

## Peta Whispering Forest (Tiket T-016 + Q-001 + Q-004): area petualangan di timur Greenvale Village.
## Terhubung alami melalui portal barat (← Greenvale) dan portal timur (→ Ancient Depths).

const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const ActionEnemyScript := preload("res://scripts/entities/ActionEnemy.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@onready var player: CharacterBody2D = $Player
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackToVillageButton
@onready var dungeon_button: Button = $CanvasLayer/HUD/TopBar/EnterDungeonButton
@onready var region_label: Label = $CanvasLayer/HUD/TopBar/RegionLabel
@onready var remote_player: Node2D = $RemotePlayer

var _combat_hud: Control = null


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	back_button.pressed.connect(_on_back_to_village)
	dungeon_button.pressed.connect(_on_enter_dungeon)
	GameState.partner_moved.connect(_on_partner_updated)
	GameState.partner_connected.connect(_on_partner_updated)
	GameState.partner_region_changed.connect(_on_partner_updated)
	GameState.partner_disconnected.connect(_on_partner_disconnected)

	if player != null:
		player.global_position = GameState.consume_pending_spawn(player.global_position)
		if player.has_method("set_camera_limits"):
			player.set_camera_limits(0, 0, 480, 270)
		if player.has_method("apply_appearance_from_gamestate"):
			player.apply_appearance_from_gamestate()

	GameState.current_region = "whispering_forest"
	NetworkManager.send_ws_event(
		"change_region",
		{
			"target_region": "whispering_forest",
			"spawn_x": player.global_position.x if player != null else 54.0,
			"spawn_y": player.global_position.y if player != null else 140.0,
		}
	)
	_sync_remote_visibility()
	_decorate_forest()
	_setup_portals()
	_setup_touch_and_combat_hud()
	ActionEnemyScript.spawn_enemy(self, "forest_slime", Vector2(238, 198), 14.0, 85.0, "wf_slime_2")
	ActionEnemyScript.spawn_enemy(self, "blue_slime", Vector2(146, 188), 14.0, 85.0, "wf_blue_slime_1")
	ActionEnemyScript.spawn_enemy(self, "goblin_archer", Vector2(364, 108), 14.0, 95.0, "wf_archer_1")
	DayNightController.attach_to_region(self, "outdoor", Color(0.92, 0.98, 0.93))
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "whispering_forest", remote_player)
	if GameState.is_ws_connected:
		NetworkManager.send_request_mobs_sync("whispering_forest", 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and player != null:
		if InteractableZoneScript.trigger_nearest(player.global_position):
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _decorate_forest() -> void:
	y_sort_enabled = true
	var ground := get_node_or_null("Ground")
	if ground != null:
		ground.z_index = -10

	# Q-005: TileMapLayer hutan dengan jalan setapak menghubungkan Gerbang Barat ↔ Timur
	MapVisualHelper.build_tilemap_ground(
		self,
		480,
		270,
		"grass",
		[Rect2(0, 128, 480, 32)],
		Color(0.76, 0.88, 0.78),
		-9
	)
	MapVisualHelper.scatter_ground_decor(
		self,
		[
			{"pos": Vector2(88, 92), "frame": 1},
			{"pos": Vector2(210, 76), "frame": 4},
			{"pos": Vector2(335, 96), "frame": 2},
			{"pos": Vector2(124, 192), "frame": 5},
			{"pos": Vector2(246, 218), "frame": 0},
			{"pos": Vector2(362, 198), "frame": 3},
			{"pos": Vector2(416, 176), "frame": 6},
		],
		-6,
		Color(0.84, 0.94, 0.85)
	)

	# Q-001 + Q-006 + B-003: Semua pepohonan, kayu tumbang, batu, dan semak diberi collider akurat
	var props := [
		{
			"path": "res://assets/sprites/custom/environment/tree_pine.png",
			"pos": Vector2(46, 74),
			"scale": 0.125,
			"col_size": Vector2(20, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_oak.png",
			"pos": Vector2(150, 70),
			"scale": 0.12,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_pine.png",
			"pos": Vector2(410, 80),
			"scale": 0.125,
			"col_size": Vector2(20, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_oak.png",
			"pos": Vector2(430, 232),
			"scale": 0.12,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/fallen_log.png",
			"pos": Vector2(165, 212),
			"scale": 0.15,
			"col_size": Vector2(32, 16),
			"spr_off": Vector2(0, -6),
			"col_off": Vector2(0, -5),
		},
		{
			"path": "res://assets/sprites/custom/environment/rock_mossy.png",
			"pos": Vector2(280, 82),
			"scale": 0.13,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -6),
			"col_off": Vector2(0, -5),
		},
		{
			"path": "res://assets/sprites/custom/environment/bush.png",
			"pos": Vector2(95, 232),
			"scale": 0.12,
			"col_size": Vector2(16, 12),
			"spr_off": Vector2(0, -5),
			"col_off": Vector2(0, -4),
		},
	]
	for p in props:
		WorldPropHelper.spawn_solid_prop(
			self,
			p["path"],
			p["pos"],
			float(p["scale"]),
			p["col_size"],
			p["spr_off"],
			p.get("col_off", Vector2.ZERO)
		)

	WorldPropHelper.add_map_boundaries(self, Rect2(8, 36, 464, 226))


func _setup_portals() -> void:
	# Q-004: Gerbang alami Barat (kembali ke Desa) & Timur (masuk Ancient Depths)
	PortalGateScript.create_portal(
		self,
		Vector2(20, 140),
		Vector2(20, 42),
		"← Greenvale",
		"res://scenes/world/GreenvaleVillage.tscn",
		"greenvale_village",
		Vector2(706, 272),
		Color(0.60, 0.90, 0.45)
	)
	PortalGateScript.create_portal(
		self,
		Vector2(458, 140),
		Vector2(20, 42),
		"→ Dungeon",
		"res://scenes/world/AncientDepthsFloor.tscn",
		"ancient_depths",
		Vector2(76, 135),
		Color(0.76, 0.48, 1.0)
	)


func _setup_touch_and_combat_hud() -> void:
	var hud := get_node_or_null("CanvasLayer/HUD")
	if hud == null or player == null:
		return
	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	if touch.has_signal("direction_changed"):
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(func(): InteractableZoneScript.trigger_nearest(player.global_position))
	_combat_hud = ActionCombatHUDScript.attach(self, hud, player, 28.0, touch)


func _sync_remote_visibility() -> void:
	var partner: Dictionary = GameState.partner_state
	var same_region: bool = bool(partner.get("online", false)) and str(partner.get("region", "")) == "whispering_forest"
	remote_player.visible = same_region


func _on_partner_updated(_data: Dictionary) -> void:
	_sync_remote_visibility()


func _on_partner_disconnected(_data: Dictionary) -> void:
	remote_player.visible = false


func _on_back_to_village() -> void:
	GameState.set_pending_spawn(Vector2(706.0, 272.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "greenvale_village", "spawn_x": 706.0, "spawn_y": 272.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")


func _on_enter_dungeon() -> void:
	GameState.set_pending_spawn(Vector2(76.0, 135.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "ancient_depths", "spawn_x": 76.0, "spawn_y": 135.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/AncientDepthsFloor.tscn")
