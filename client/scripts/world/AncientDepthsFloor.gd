extends Node2D

## Scene Dungeon Ancient Depths Lantai 1-5 & Ruang Boss Lantai 5 (Tiket T-017 + Q-001 + Q-003 + Q-004).
## Terhubung alami melalui portal barat (← Whispering Forest) & tangga [E] turun lantai di sisi timur.

const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@export var current_floor: int = 1

@onready var player: CharacterBody2D = $Player
@onready var floor_label: Label = $CanvasLayer/HUD/TopBar/FloorLabel
@onready var next_floor_btn: Button = $CanvasLayer/HUD/TopBar/NextFloorButton
@onready var exit_btn: Button = $CanvasLayer/HUD/TopBar/ExitDungeonButton
@onready var fight_btn: Button = $CanvasLayer/HUD/BottomBar/FightButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel

var _boss_sprite: Sprite2D = null
var _stairs_marker: ColorRect = null
var _day_night: DayNightController = null
var _opened_floors: Dictionary = {}


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	next_floor_btn.pressed.connect(_on_next_floor_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	fight_btn.pressed.connect(_on_fight_pressed)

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

	_build_dungeon_visuals()
	_setup_interactables_and_portals()
	_setup_touch_controls()
	_day_night = DayNightController.attach_to_region(self, "dungeon", Color.WHITE)
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "ancient_depths")
	_update_floor_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and player != null:
		if InteractableZoneScript.trigger_nearest(player.global_position):
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _build_dungeon_visuals() -> void:
	y_sort_enabled = true
	var bg := get_node_or_null("FloorBg")
	if bg != null:
		bg.z_index = -10

	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/flooring.png")
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.position = Vector2(24, 36)
	floor_tex.size = Vector2(432, 196)
	floor_tex.z_index = -5
	add_child(floor_tex)

	# Penanda visual tangga turun di sisi timur ruangan
	_stairs_marker = ColorRect.new()
	_stairs_marker.color = Color(0.55, 0.35, 0.85, 0.35)
	_stairs_marker.position = Vector2(416, 114)
	_stairs_marker.size = Vector2(26, 42)
	_stairs_marker.z_index = -3
	add_child(_stairs_marker)

	# Q-001 + B-005: Peti harta, batu reruntuhan (rock_big.png), dan penjaga dungeon dengan collider penuh
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/mystic_woods/objects/chest_02.png",
		Vector2(390, 102),
		1.8,
		Vector2(26, 18),
		Vector2(0, -6),
		Vector2(0, -5),
		4,
		0
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/rock_big.png",
		Vector2(78, 96),
		0.18,
		Vector2(36, 26),
		Vector2(0, -10),
		Vector2(0, -7)
	)
	var boss_body := WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/mobs/armored_minotaur.png",
		Vector2(290, 148),
		0.18,
		Vector2(28, 18),
		Vector2(0, -14),
		Vector2(0, -6)
	)
	_boss_sprite = boss_body.get_node("Sprite2D") as Sprite2D
	if _boss_sprite != null:
		MapVisualHelper.attach_idle_bob(_boss_sprite, 1.1, 0.03, 2.4)

	WorldPropHelper.add_map_boundaries(self, Rect2(28, 40, 424, 188))


func _setup_interactables_and_portals() -> void:
	# Interaksi [E] menantang Penjaga/Boss, memeriksa peti harta, dan turun tangga lantai
	InteractableZoneScript.create_zone(
		self,
		Vector2(290, 148),
		36.0,
		"Lawan Penjaga",
		_on_fight_pressed,
		Vector2(0, -34),
		func() -> String:
			return "Tantang Boss!" if current_floor == 5 else "Lawan Cave Golem"
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(390, 102),
		28.0,
		"Buka Peti Harta",
		_on_open_chest,
		Vector2(0, -24),
		func() -> String:
			return "Peti Sudah Dibuka" if _opened_floors.has(current_floor) else "Buka Peti Harta"
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(428, 135),
		24.0,
		"Turun Lantai",
		_on_next_floor_pressed,
		Vector2(0, -26),
		func() -> String:
			return "Lantai Terakhir (Boss)" if current_floor >= 5 else "Turun ke Lt. %d" % (current_floor + 1)
	)

	# Q-004: Portal barat keluar menuju Whispering Forest
	PortalGateScript.create_portal(
		self,
		Vector2(42, 135),
		Vector2(20, 42),
		"← Hutan",
		"res://scenes/world/WhisperingForest.tscn",
		"whispering_forest",
		Vector2(422, 140),
		Color(0.45, 0.90, 0.52)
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


func _update_floor_ui() -> void:
	var is_boss_floor := (current_floor == 5)
	floor_label.text = "Ancient Depths — Lt. %d%s" % [
		current_floor,
		" (BOSS!)" if is_boss_floor else "",
	]
	fight_btn.text = "Tantang Boss" if is_boss_floor else "Lawan Golem (Lt.%d)" % current_floor
	next_floor_btn.visible = (current_floor < 5)
	if _stairs_marker != null:
		_stairs_marker.visible = (current_floor < 5)
	if _boss_sprite != null:
		var tex_path := "res://assets/sprites/custom/mobs/dark_minotaur.png" if is_boss_floor else "res://assets/sprites/custom/mobs/armored_minotaur.png"
		_boss_sprite.texture = load(tex_path)
		var target_scale := Vector2(0.21, 0.21) if is_boss_floor else Vector2(0.145, 0.145)
		MapVisualHelper.update_idle_bob_scale(_boss_sprite, target_scale)
	if _day_night != null:
		_day_night.set_dungeon_boss_atmosphere(is_boss_floor)


func _on_open_chest() -> void:
	if _opened_floors.has(current_floor):
		status_label.text = "Peti reruntuhan Lantai %d sudah dibuka." % current_floor
		MapVisualHelper.spawn_world_floating_text(self, Vector2(390.0, 94.0), "Sudah Dibuka", Color(0.82, 0.85, 0.92))
		return
	_opened_floors[current_floor] = true
	MapVisualHelper.spawn_pixel_burst(self, Vector2(390.0, 96.0), Color(1.0, 0.88, 0.38), 8)
	MapVisualHelper.spawn_world_floating_text(self, Vector2(390.0, 94.0), "Peti Lt.%d!" % current_floor, Color(1.0, 0.90, 0.45))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	status_label.text = "Peti reruntuhan Lantai %d diperiksa! Kalahkan penjaga untuk hadiah utama." % current_floor


func _on_fight_pressed() -> void:
	var is_boss_floor := (current_floor == 5)
	var monsters := ["ancient_guardian"] if is_boss_floor else ["cave_golem"]
	GameState.set_pending_battle_request(monsters, "ancient_depths", current_floor)
	NetworkManager.send_battle_start(monsters, "ancient_depths", current_floor)
	get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_next_floor_pressed() -> void:
	if current_floor < 5:
		current_floor += 1
		if player != null:
			player.global_position = Vector2(76.0, 135.0)
		status_label.text = "Turun ke Lantai %d..." % current_floor
		_update_floor_ui()


func _on_exit_pressed() -> void:
	GameState.set_pending_spawn(Vector2(422.0, 140.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "whispering_forest", "spawn_x": 422.0, "spawn_y": 140.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/WhisperingForest.tscn")
