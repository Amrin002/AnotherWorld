extends Node2D

## Wilayah Silverlake (Danau Perak) — Memancing ramah sentuh & desktop (Tiket T-013).

@onready var fish_button: Button = $CanvasLayer/HUD/BottomBar/FishButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton


func _ready() -> void:
	fish_button.pressed.connect(_on_fish_pressed)
	back_button.pressed.connect(_on_back_pressed)
	NetworkManager.send_ws_event("change_region", {"region": "silverlake", "spawn_x": 160.0, "spawn_y": 140.0})
	_decorate_silverlake()


func _decorate_silverlake() -> void:
	var water_tex := TextureRect.new()
	water_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/water1.png")
	water_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water_tex.stretch_mode = TextureRect.STRETCH_TILE
	water_tex.position = Vector2(0, 0)
	water_tex.size = Vector2(480, 180)
	water_tex.z_index = -5
	add_child(water_tex)

	var props := [
		{"path": "res://assets/sprites/mystic_woods/tilesets/water_lillies.png", "pos": Vector2(140, 110), "scale": 1.4},
		{"path": "res://assets/sprites/mystic_woods/objects/rock_in_water_01.png", "pos": Vector2(330, 95), "scale": 1.6},
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(52, 200), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/bush.png", "pos": Vector2(415, 205), "scale": 0.15},
	]
	for p in props:
		var spr := Sprite2D.new()
		spr.texture = load(p["path"])
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var s: float = float(p["scale"])
		spr.scale = Vector2(s, s)
		spr.position = p["pos"]
		add_child(spr)


func _on_fish_pressed() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		status_label.text = "Mode offline: dapat Ikan Perak x1!"
		return

	fish_button.disabled = true
	status_label.text = "Melempar kail..."
	var res := await NetworkManager.harvest_resource(world_id, "silverlake", "lake_spot_1", "silverlake_fish_spot")
	fish_button.disabled = false
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return
	var data: Dictionary = res["data"]
	status_label.text = "Berhasil memancing %s x%d!" % [str(data.get("item_code", "")), int(data.get("quantity", 1))]


func _on_back_pressed() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "greenvale_village", "spawn_x": 120.0, "spawn_y": 120.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
