extends Node2D

## Scene Dungeon Ancient Depths Lantai 1-15 & 3 Ruang Boss (Lt. 5, Lt. 10, Lt. 15) — AC-002 Real-Time Combat.
## Penjaga lantai dan 3 Boss bertarung langsung di ruangan; mengalahkan mereka langsung membuka tangga lantai berikutnya!

const MAX_FLOOR: int = 15
const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const ActionEnemyScript := preload("res://scripts/entities/ActionEnemy.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@export var current_floor: int = 1

@onready var player: CharacterBody2D = $Player
@onready var top_bar: HBoxContainer = $CanvasLayer/HUD/TopBar
@onready var floor_label: Label = $CanvasLayer/HUD/TopBar/FloorLabel
@onready var next_floor_btn: Button = $CanvasLayer/HUD/TopBar/NextFloorButton
@onready var exit_btn: Button = $CanvasLayer/HUD/TopBar/ExitDungeonButton
@onready var fight_btn: Button = $CanvasLayer/HUD/BottomBar/FightButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel

var _active_enemy: ActionEnemy = null
var _combat_hud: ActionCombatHUD = null
var _stairs_marker: ColorRect = null
var _checkpoint_btn: Button = null
var _day_night: DayNightController = null
var _opened_floors: Dictionary = {}
var _cleared_floors: Dictionary = {}
var _highest_floor_unlocked: int = 1
var _checkpoint_floor: int = 1


func _ready() -> void:
	GameState.current_region = "ancient_depths"
	InteractableZoneScript.clear_all_active()
	next_floor_btn.pressed.connect(_on_next_floor_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	fight_btn.pressed.connect(_on_fight_pressed)
	GameState.world_joined.connect(_on_world_joined)
	GameState.mob_killed_synced.connect(_on_server_mob_killed)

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
	_setup_touch_and_combat_hud()
	_day_night = DayNightController.attach_to_region(self, "dungeon", Color.WHITE)
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "ancient_depths")
	_spawn_floor_enemy()
	_update_floor_ui()
	_notify_server_floor_entered()

	if _is_online_mode():
		_fetch_dungeon_progress_from_server()


func _is_online_mode() -> bool:
	return not GameState.active_world.is_empty() and not GameState.jwt_token.is_empty()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("world_id", ""))
	return wid


func _sync_from_gamestate_progress() -> void:
	var prog: Dictionary = GameState.dungeon_progress
	_highest_floor_unlocked = clampi(int(prog.get("highest_floor_unlocked", 1)), 1, MAX_FLOOR)
	_checkpoint_floor = clampi(int(prog.get("checkpoint_floor", 1)), 1, MAX_FLOOR)


func _on_world_joined(_payload: Dictionary) -> void:
	_sync_from_gamestate_progress()
	_update_floor_ui()


func _fetch_dungeon_progress_from_server() -> void:
	var world_id := _get_active_world_id()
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
			_spawn_floor_enemy()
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
		return {"code": "ancient_guardian", "name": "Ancient Guardian", "is_boss": true}
	if floor_num == 10:
		return {"code": "obsidian_knight", "name": "Obsidian Knight", "is_boss": true}
	if floor_num == 15:
		return {"code": "abyssal_overlord", "name": "Abyssal Overlord", "is_boss": true}
	if floor_num >= 11:
		return {"code": "void_stalker", "name": "Void Stalker", "is_boss": false}
	if floor_num >= 6:
		return {"code": "crystal_spider", "name": "Crystal Spider", "is_boss": false}
	return {"code": "cave_golem", "name": "Cave Golem", "is_boss": false}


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

	# Penanda visual tangga turun di sisi timur ruangan
	_stairs_marker = ColorRect.new()
	_stairs_marker.color = Color(0.55, 0.35, 0.85, 0.35)
	_stairs_marker.position = Vector2(416, 114)
	_stairs_marker.size = Vector2(26, 42)
	_stairs_marker.z_index = -3
	add_child(_stairs_marker)

	# Peti harta & batu reruntuhan dengan collider penuh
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

	WorldPropHelper.add_map_boundaries(self, Rect2(28, 40, 424, 188))


func _setup_interactables_and_portals() -> void:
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
			if _is_next_floor_locked():
				return "Kalahkan Penjaga Dulu"
			return "Turun ke Lt. %d" % (current_floor + 1)
	)

	# Portal barat keluar menuju Whispering Forest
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


func _spawn_floor_enemy() -> void:
	if _active_enemy != null and is_instance_valid(_active_enemy):
		_active_enemy.queue_free()
		_active_enemy = null

	if _combat_hud != null:
		_combat_hud.hide_boss_bar()

	if _cleared_floors.has(current_floor):
		status_label.text = "Lantai %d aman! Lanjut turun ke tangga timur." % current_floor
		return

	var enc := _get_floor_encounter(current_floor)
	var code := str(enc["code"])
	var enc_name := str(enc["name"])
	var is_boss_floor := bool(enc["is_boss"])

	_active_enemy = ActionEnemyScript.spawn_enemy(
		self,
		code,
		Vector2(290.0, 148.0),
		0.0,
		150.0,
		"ad_f%d_guard" % current_floor
	)
	_active_enemy.defeated.connect(_on_floor_enemy_defeated)
	if is_boss_floor and _combat_hud != null:
		_combat_hud.show_boss_bar(enc_name, _active_enemy.current_hp, _active_enemy.max_hp)
		_active_enemy.hp_changed.connect(func(cur: int, mx: int):
			if _combat_hud != null:
				_combat_hud.show_boss_bar(enc_name, cur, mx)
		)

	status_label.text = "BOSS %s menghadang! [Spasi/Klik] Serang!" % enc_name if is_boss_floor else "%s menjaga Lt.%d! [Spasi/Klik] Serang!" % [enc_name, current_floor]


func _notify_server_floor_entered() -> void:
	if not GameState.is_ws_connected:
		return
	var px := player.global_position.x if player != null else 76.0
	var py := player.global_position.y if player != null else 135.0
	NetworkManager.send_ws_event(
		"change_region",
		{
			"target_region": "ancient_depths",
			"floor": current_floor,
			"spawn_x": px,
			"spawn_y": py,
		}
	)
	NetworkManager.send_request_mobs_sync("ancient_depths", current_floor)


func _on_server_mob_killed(payload: Dictionary) -> void:
	if str(payload.get("region", "")) != "ancient_depths":
		return
	_sync_from_gamestate_progress()
	_update_floor_ui()


func _on_floor_enemy_defeated(enemy: ActionEnemy) -> void:
	_cleared_floors[current_floor] = true
	if _combat_hud != null:
		_combat_hud.hide_boss_bar()

	var next_unlock := mini(MAX_FLOOR, current_floor + 1)
	if next_unlock > _highest_floor_unlocked:
		_highest_floor_unlocked = next_unlock
		GameState.dungeon_progress["highest_floor_unlocked"] = _highest_floor_unlocked
	if current_floor in [5, 10, 15] and current_floor > _checkpoint_floor:
		_checkpoint_floor = current_floor
		GameState.dungeon_progress["checkpoint_floor"] = _checkpoint_floor

	var cleared_name := enemy.display_name if enemy != null else "Penjaga"
	if current_floor >= MAX_FLOOR:
		status_label.text = "SELAMAT! %s dikalahkan — Ancient Depths tuntas!" % cleared_name
		MapVisualHelper.spawn_world_floating_text(self, Vector2(240.0, 96.0), "DUNGEON SELESAI!", Color(1.0, 0.92, 0.35))
	else:
		status_label.text = "%s kalah! Tangga ke Lt.%d terbuka!" % [cleared_name, current_floor + 1]
		MapVisualHelper.spawn_world_floating_text(self, Vector2(412.0, 110.0), "Tangga Terbuka!", Color(0.65, 1.0, 0.58))

	_update_floor_ui()

	if _is_online_mode():
		_sync_clear_floor_to_server(current_floor)


func _sync_clear_floor_to_server(floor_num: int) -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		return
	var res := await NetworkManager.clear_dungeon_floor(world_id, floor_num)
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.dungeon_progress.merge(res["data"], true)
		_sync_from_gamestate_progress()
		_update_floor_ui()


func _is_next_floor_locked() -> bool:
	if current_floor >= MAX_FLOOR:
		return true
	var guardian_alive := _active_enemy != null and is_instance_valid(_active_enemy) and _active_enemy.is_alive()
	if guardian_alive and (current_floor + 1) > _highest_floor_unlocked:
		return true
	return false


func _update_floor_ui() -> void:
	var enc := _get_floor_encounter(current_floor)
	var is_boss_floor := bool(enc["is_boss"])
	var cp_suffix := " | CP:%d" % _checkpoint_floor if _checkpoint_floor > 1 else ""
	floor_label.text = "Ancient Depths Lt.%d/%d%s%s" % [
		current_floor,
		MAX_FLOOR,
		" (BOSS)" if is_boss_floor else "",
		cp_suffix,
	]
	fight_btn.text = "Serang! [Spasi]"

	var can_descend := current_floor < MAX_FLOOR
	var next_locked := _is_next_floor_locked()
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
		_stairs_marker.color = Color(0.55, 0.35, 0.85, 0.44) if not next_locked else Color(0.45, 0.22, 0.25, 0.32)

	if _day_night != null:
		_day_night.set_dungeon_boss_atmosphere(is_boss_floor)


func _on_jump_checkpoint_pressed() -> void:
	if _checkpoint_floor <= 1 or _checkpoint_floor > MAX_FLOOR:
		return
	current_floor = _checkpoint_floor
	GameState.current_dungeon_floor = current_floor
	if player != null:
		player.global_position = Vector2(76.0, 135.0)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_spawn_floor_enemy()
	_update_floor_ui()
	_notify_server_floor_entered()


func _on_open_chest() -> void:
	if _opened_floors.has(current_floor):
		status_label.text = "Peti reruntuhan Lantai %d sudah dibuka." % current_floor
		MapVisualHelper.spawn_world_floating_text(self, Vector2(390.0, 94.0), "Sudah Dibuka", Color(0.82, 0.85, 0.92))
		return
	_opened_floors[current_floor] = true
	var bonus_gold := 15 + (current_floor * 5)
	GameState.grant_action_reward(0, bonus_gold, true)
	MapVisualHelper.spawn_pixel_burst(self, Vector2(390.0, 96.0), Color(1.0, 0.88, 0.38), 8)
	MapVisualHelper.spawn_world_floating_text(self, Vector2(390.0, 94.0), "+%dG +1 Pot!" % bonus_gold, Color(1.0, 0.90, 0.45))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	status_label.text = "Peti Lt.%d dibuka: +%d Gold & +1 Health Potion!" % [current_floor, bonus_gold]


func _on_fight_pressed() -> void:
	if player != null and player.has_method("try_attack"):
		player.call("try_attack")


func _on_next_floor_pressed() -> void:
	if current_floor >= MAX_FLOOR:
		status_label.text = "Kamu sudah di Lantai terdalam (Lt. %d)!" % MAX_FLOOR
		return
	var target_floor := current_floor + 1
	if _is_next_floor_locked():
		status_label.text = "Lantai %d terkunci! Kalahkan penjaga Lt.%d terlebih dulu." % [target_floor, current_floor]
		MapVisualHelper.spawn_world_floating_text(self, Vector2(416.0, 122.0), "Kalahkan Penjaga!", Color(1.0, 0.55, 0.45))
		return

	current_floor = target_floor
	GameState.current_dungeon_floor = current_floor
	if player != null:
		player.global_position = Vector2(76.0, 135.0)
	_spawn_floor_enemy()
	_update_floor_ui()
	_notify_server_floor_entered()


func _on_exit_pressed() -> void:
	GameState.set_pending_spawn(Vector2(422.0, 140.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "whispering_forest", "spawn_x": 422.0, "spawn_y": 140.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/WhisperingForest.tscn")
