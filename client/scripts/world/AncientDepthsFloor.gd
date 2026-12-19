extends Node2D

## Scene Dungeon Ancient Depths Lantai 1-5 & Ruang Boss Lantai 5 (Tiket T-017).

@export var current_floor: int = 1

@onready var floor_label: Label = $CanvasLayer/HUD/TopBar/FloorLabel
@onready var next_floor_btn: Button = $CanvasLayer/HUD/TopBar/NextFloorButton
@onready var exit_btn: Button = $CanvasLayer/HUD/TopBar/ExitDungeonButton
@onready var fight_btn: Button = $CanvasLayer/HUD/BottomBar/FightButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel


var _boss_sprite: Sprite2D = null


func _ready() -> void:
	next_floor_btn.pressed.connect(_on_next_floor_pressed)
	exit_btn.pressed.connect(_on_exit_pressed)
	fight_btn.pressed.connect(_on_fight_pressed)
	_build_dungeon_visuals()
	_update_floor_ui()


func _build_dungeon_visuals() -> void:
	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/flooring.png")
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.position = Vector2(24, 36)
	floor_tex.size = Vector2(432, 196)
	floor_tex.z_index = -5
	add_child(floor_tex)

	var chest := Sprite2D.new()
	chest.texture = load("res://assets/sprites/mystic_woods/objects/chest_02.png")
	chest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chest.hframes = 4
	chest.frame = 0
	chest.position = Vector2(390, 96)
	chest.scale = Vector2(1.8, 1.8)
	add_child(chest)

	var rock := Sprite2D.new()
	rock.texture = load("res://assets/sprites/custom/environment/rock_big.png")
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rock.position = Vector2(78, 86)
	rock.scale = Vector2(0.18, 0.18)
	add_child(rock)

	_boss_sprite = Sprite2D.new()
	_boss_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_boss_sprite.position = Vector2(290, 135)
	_boss_sprite.scale = Vector2(0.18, 0.18)
	add_child(_boss_sprite)


func _update_floor_ui() -> void:
	var is_boss_floor := (current_floor == 5)
	floor_label.text = "Ancient Depths — Lantai %d%s" % [
		current_floor,
		" (RUANG BOSS!)" if is_boss_floor else "",
	]
	fight_btn.text = "Tantang Boss: Ancient Guardian" if is_boss_floor else "Lawan Cave Golem (Lantai %d)" % current_floor
	next_floor_btn.visible = (current_floor < 5)
	if _boss_sprite != null:
		var tex_path := "res://assets/sprites/custom/mobs/dark_minotaur.png" if is_boss_floor else "res://assets/sprites/custom/mobs/armored_minotaur.png"
		_boss_sprite.texture = load(tex_path)
		_boss_sprite.scale = Vector2(0.24, 0.24) if is_boss_floor else Vector2(0.16, 0.16)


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
