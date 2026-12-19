extends Node2D

## Wilayah Ironpeak (Puncak Besi) — Menambang bijih besi & kristal (Tiket T-013).

@onready var mine_ore_btn: Button = $CanvasLayer/HUD/BottomBar/MineOreButton
@onready var mine_gem_btn: Button = $CanvasLayer/HUD/BottomBar/MineGemButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton


func _ready() -> void:
	mine_ore_btn.pressed.connect(_on_mine_pressed.bind("ore_vein_1", "ironpeak_ore_vein"))
	mine_gem_btn.pressed.connect(_on_mine_pressed.bind("crystal_1", "ironpeak_crystal"))
	back_button.pressed.connect(_on_back_pressed)
	NetworkManager.send_ws_event("change_region", {"region": "ironpeak", "spawn_x": 160.0, "spawn_y": 140.0})
	_decorate_ironpeak()


func _decorate_ironpeak() -> void:
	var props := [
		{"path": "res://assets/sprites/custom/environment/rock_big.png", "pos": Vector2(75, 90), "scale": 0.22},
		{"path": "res://assets/sprites/custom/environment/rock_big.png", "pos": Vector2(400, 105), "scale": 0.20},
		{"path": "res://assets/sprites/custom/environment/rock_mossy.png", "pos": Vector2(125, 195), "scale": 0.18},
		{"path": "res://assets/sprites/custom/environment/rock_ore.png", "pos": Vector2(210, 110), "scale": 0.26},
		{"path": "res://assets/sprites/custom/environment/rock_ore.png", "pos": Vector2(310, 145), "scale": 0.26},
	]
	for p in props:
		var spr := Sprite2D.new()
		spr.texture = load(p["path"])
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var s: float = float(p["scale"])
		spr.scale = Vector2(s, s)
		spr.position = p["pos"]
		add_child(spr)


func _on_mine_pressed(node_key: String, resource_code: String) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		status_label.text = "Mode offline: menambang %s berhasil!" % resource_code
		return

	status_label.text = "Menambang..."
	var res := await NetworkManager.harvest_resource(world_id, "ironpeak", node_key, resource_code)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return
	var data: Dictionary = res["data"]
	status_label.text = "Dapat %s x%d!" % [str(data.get("item_code", "")), int(data.get("quantity", 1))]


func _on_back_pressed() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "greenvale_village", "spawn_x": 120.0, "spawn_y": 120.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
