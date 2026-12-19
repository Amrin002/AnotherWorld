extends Node2D

## Wilayah Silverlake (Danau Perak) — Memancing ramah sentuh & desktop (Tiket T-013).

@onready var fish_button: Button = $CanvasLayer/HUD/BottomBar/FishButton
@onready var status_label: Label = $CanvasLayer/HUD/BottomBar/StatusLabel
@onready var back_button: Button = $CanvasLayer/HUD/TopBar/BackButton


func _ready() -> void:
	fish_button.pressed.connect(_on_fish_pressed)
	back_button.pressed.connect(_on_back_pressed)
	NetworkManager.send_ws_event("change_region", {"region": "silverlake", "spawn_x": 160.0, "spawn_y": 140.0})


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
