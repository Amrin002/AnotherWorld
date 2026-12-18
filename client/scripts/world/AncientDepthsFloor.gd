extends Node2D

## Scene Dungeon Ancient Depths Lantai 1-5 & Ruang Boss Lantai 5 (Tiket T-017).

@export var current_floor: int = 1

@onready var floor_label: Label = $CanvasLayer/HUD/TopBar/FloorLabel
@onready var next_floor_btn: Button = $CanvasLayer/HUD/TopBar/NextFloorButton
@onready var exit_btn: Button = $CanvasLayer/HUD/TopBar/ExitDungeonButton
@onready var fight_btn: Button = $CanvasLayer/HUD/BottomBar/FightButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel


func _ready() -> void:
	next_floor_btn.pressed.connect(_on_next_floor_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	fight_btn.pressed.connect(_on_fight_pressed)
	_update_floor_ui()


func _update_floor_ui() -> void:
	var is_boss_floor := (current_floor == 5)
	floor_label.text = "Ancient Depths — Lantai %d%s" % [
		current_floor,
		" (RUANG BOSS!)" if is_boss_floor else "",
	]
	fight_btn.text = "Tantang Boss: Ancient Guardian" if is_boss_floor else "Lawan Cave Golem (Lantai %d)" % current_floor
	next_floor_btn.visible = (current_floor < 5)


func _on_fight_pressed() -> void:
	var is_boss_floor := (current_floor == 5)
	var monsters := ["ancient_guardian"] if is_boss_floor else ["cave_golem"]
	NetworkManager.send_battle_start(monsters, "ancient_depths", current_floor)
	get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_next_floor_pressed() -> void:
	if current_floor < 5:
		current_floor += 1
		status_label.text = "Turun ke Lantai %d..." % current_floor
		_update_floor_ui()


func _on_exit_pressed() -> void:
	NetworkManager.send_ws_event(
		"change_region",
		{"region": "whispering_forest", "spawn_x": 200.0, "spawn_y": 135.0}
	)
	get_tree().change_scene_to_file("res://scenes/world/WhisperingForest.tscn")
