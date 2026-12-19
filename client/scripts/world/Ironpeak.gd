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
