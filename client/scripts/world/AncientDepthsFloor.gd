extends Node2D

## Scene Dungeon Ancient Depths Lantai 1-15 & 3 Ruang Boss (Lt. 5, Lt. 10, Lt. 15) — Tiket T-017 + I-002.
## Terhubung alami melalui portal barat (← Whispering Forest) & tangga [E] turun lantai di sisi timur.

const MAX_FLOOR: int = 15
const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@export var current_floor: int = 1

@onready var player: CharacterBody2D = $Player
@onready var top_bar: HBoxContainer = $CanvasLayer/HUD/TopBar
@onready var floor_label: Label = $CanvasLayer/HUD/TopBar/FloorLabel
@onready var next_floor_btn: Button = $CanvasLayer/HUD/TopBar/NextFloorButton
@onready var exit_btn: Button = $CanvasLayer/HUD/TopBar/ExitDungeonButton
@onready var fight_btn: Button = $CanvasLayer/HUD/BottomBar/FightButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel

var _boss_sprite: Sprite2D = null
var _stairs_marker: Sprite2D = null
var _checkpoint_btn: Button = null
var _day_night: DayNightController = null
var _opened_floors: Dictionary = {}
var _highest_floor_unlocked: int = 1
var _checkpoint_floor: int = 1


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	next_floor_btn.pressed.connect(_on_next_floor_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	fight_btn.pressed.connect(_on_fight_pressed)
	GameState.world_joined.connect(_on_world_joined)

	_sync_from_gamestate_progress()
	current_floor = clampi(GameState.current_dungeon_floor, 1, MAX_FLOOR)
	if _is_online_mode():
		current_floor = mini(current_floor, _highest_floor_unlocked)
	GameState.current_dungeon_floor = current_floor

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

	_setup_checkpoint_button()
	_build_dungeon_visuals()
	_setup_interactables_and_portals()
	_setup_touch_controls()
	_day_night = DayNightController.attach_to_region(self, "dungeon", Color.WHITE)
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "ancient_depths")
	_update_floor_ui()

	if _is_online_mode():
		_fetch_dungeon_progress_from_server()


func _is_online_mode() -> bool:
	return not GameState.active_world.is_empty() and not GameState.jwt_token.is_empty()


func _sync_from_gamestate_progress() -> void:
	var prog: Dictionary = GameState.dungeon_progress
	_highest_floor_unlocked = clampi(int(prog.get("highest_floor_unlocked", 1)), 1, MAX_FLOOR)
	_checkpoint_floor = clampi(int(prog.get("checkpoint_floor", 1)), 1, MAX_FLOOR)


func _on_world_joined(_payload: Dictionary) -> void:
	_sync_from_gamestate_progress()
	_update_floor_ui()


func _fetch_dungeon_progress_from_server() -> void:
	var world_id := str(GameState.active_world.get("id", ""))
	if world_id.is_empty():
		return
	var res := await NetworkManager.get_dungeon_progress(world_id)
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.dungeon_progress.merge(res["data"], true)
		_sync_from_gamestate_progress()
		if current_floor > _highest_floor_unlocked:
			current_floor = _highest_floor_unlocked
			GameState.current_dungeon_floor = current_floor
		_update_floor_ui()


func _setup_checkpoint_button() -> void:
	if top_bar == null:
		return
	_checkpoint_btn = Button.new()
	_checkpoint_btn.name = "CheckpointButton"
	_checkpoint_btn.focus_mode = Control.FOCUS_NONE
	_checkpoint_btn.visible = false
	_checkpoint_btn.pressed.connect(_on_jump_checkpoint_pressed)
	top_bar.add_child(_checkpoint_btn)
	top_bar.move_child(_checkpoint_btn, next_floor_btn.get_index())


func _get_floor_encounter(floor_num: int) -> Dictionary:
	if floor_num == 5:
		return {
			"code": "ancient_guardian",
			"name": "Ancient Guardian",
			"is_boss": true,
			"sprite": "res://assets/sprites/custom/mobs/dark_minotaur.png",
			"scale": 0.205,
			"tint": Color.WHITE,
		}
	if floor_num == 10:
		return {
			"code": "obsidian_knight",
			"name": "Obsidian Knight",
			"is_boss": true,
			"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
			"scale": 0.21,
			"tint": Color(0.64, 0.64, 0.88),
		}
	if floor_num == 15:
		return {
			"code": "abyssal_overlord",
			"name": "Abyssal Overlord",
			"is_boss": true,
			"sprite": "res://assets/sprites/custom/mobs/dark_minotaur.png",
			"scale": 0.225,
			"tint": Color(1.0, 0.48, 0.62),
		}
	if floor_num >= 11:
		return {
			"code": "void_stalker",
			"name": "Void Stalker",
			"is_boss": false,
			"sprite": "res://assets/sprites/custom/mobs/goblin_shaman.png",
			"scale": 0.155,
			"tint": Color(0.78, 0.58, 1.0),
		}
	if floor_num >= 6:
		return {
			"code": "crystal_spider",
			"name": "Crystal Spider",
			"is_boss": false,
			"sprite": "res://assets/sprites/custom/mobs/blue_slime.png",
			"scale": 0.155,
			"tint": Color(0.76, 0.94, 1.0),
		}
	return {
		"code": "cave_golem",
		"name": "Cave Golem",
		"is_boss": false,
		"sprite": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.145,
		"tint": Color.WHITE,
	}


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

	var floor_tex := Sprite2D.new()
	floor_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/flooring.png")
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_tex.centered = false
	floor_tex.region_enabled = true
	floor_tex.region_rect = Rect2(0, 0, 432, 196)
	floor_tex.position = Vector2(24, 36)
	floor_tex.z_index = -5
	add_child(floor_tex)

	# Penanda visual tangga batu dungeon di sisi timur ruangan
	_stairs_marker = Sprite2D.new()
	_stairs_marker.name = "DungeonStairs"
	_stairs_marker.texture = load("res://assets/sprites/custom/environment/dungeon_stairs.png")
	_stairs_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stairs_marker.position = Vector2(424, 134)
	_stairs_marker.scale = Vector2(0.26, 0.26)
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
			var enc := _get_floor_encounter(current_floor)
			return "Tantang %s!" % str(enc["name"]) if bool(enc["is_boss"]) else "Lawan %s" % str(enc["name"])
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
			if current_floor >= MAX_FLOOR:
				return "Puncak Dungeon (Lt.15)"
			if _is_online_mode() and (current_floor + 1) > _highest_floor_unlocked:
				return "Lt.%d Terkunci" % (current_floor + 1)
			return "Turun ke Lt. %d" % (current_floor + 1)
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
	var enc := _get_floor_encounter(current_floor)
	var is_boss_floor := bool(enc["is_boss"])
	var enc_name := str(enc["name"])
	var cp_suffix := " | CP:%d" % _checkpoint_floor if _checkpoint_floor > 1 else ""
	floor_label.text = "Ancient Depths Lt.%d/%d%s%s" % [
		current_floor,
		MAX_FLOOR,
		" (BOSS)" if is_boss_floor else "",
		cp_suffix,
	]
	fight_btn.text = "Boss: %s" % enc_name if is_boss_floor else "Lawan %s" % enc_name

	var can_descend := current_floor < MAX_FLOOR
	var next_locked := _is_online_mode() and (current_floor + 1) > _highest_floor_unlocked
	next_floor_btn.visible = can_descend
	next_floor_btn.text = "Lt.%d (Terkunci)" % (current_floor + 1) if next_locked else "Turun Lt.%d" % (current_floor + 1)
	next_floor_btn.disabled = next_locked

	if _checkpoint_btn != null:
		var show_cp := _checkpoint_floor > 1 and current_floor != _checkpoint_floor
		_checkpoint_btn.visible = show_cp
		if show_cp:
			_checkpoint_btn.text = "CP Lt.%d" % _checkpoint_floor

	if _stairs_marker != null:
		_stairs_marker.visible = can_descend
		_stairs_marker.modulate = Color.WHITE if not next_locked else Color(0.55, 0.42, 0.48, 0.85)

	if _boss_sprite != null:
		_boss_sprite.texture = load(str(enc["sprite"]))
		_boss_sprite.modulate = enc["tint"]
		var s := float(enc["scale"])
		MapVisualHelper.update_idle_bob_scale(_boss_sprite, Vector2(s, s))

	if _day_night != null:
		_day_night.set_dungeon_boss_atmosphere(is_boss_floor)


func _on_jump_checkpoint_pressed() -> void:
	if _checkpoint_floor <= 1 or _checkpoint_floor > MAX_FLOOR:
		return
	current_floor = _checkpoint_floor
	GameState.current_dungeon_floor = current_floor
	if player != null:
		player.global_position = Vector2(76.0, 135.0)
	status_label.text = "Berpindah ke Checkpoint Lantai %d!" % current_floor
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_update_floor_ui()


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
	var enc := _get_floor_encounter(current_floor)
	var monsters := [str(enc["code"])]
	GameState.current_dungeon_floor = current_floor
	GameState.set_pending_battle_request(monsters, "ancient_depths", current_floor)
	NetworkManager.send_battle_start(monsters, "ancient_depths", current_floor)
	get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_next_floor_pressed() -> void:
	if current_floor >= MAX_FLOOR:
		status_label.text = "Kamu sudah di Lantai terdalam (Lt. %d)!" % MAX_FLOOR
		return
	var target_floor := current_floor + 1
	if _is_online_mode() and target_floor > _highest_floor_unlocked:
		status_label.text = "Lantai %d terkunci! Kalahkan penjaga Lt.%d terlebih dulu." % [target_floor, current_floor]
		MapVisualHelper.spawn_world_floating_text(self, Vector2(420.0, 122.0), "Terkunci!", Color(1.0, 0.55, 0.45))
		return

	current_floor = target_floor
	GameState.current_dungeon_floor = current_floor
	if player != null:
		player.global_position = Vector2(76.0, 135.0)
	status_label.text = "Turun ke Lantai %d/%d..." % [current_floor, MAX_FLOOR]
	_update_floor_ui()


func _on_exit_pressed() -> void:
	GameState.set_pending_spawn(Vector2(422.0, 140.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "whispering_forest", "spawn_x": 422.0, "spawn_y": 140.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/WhisperingForest.tscn")
