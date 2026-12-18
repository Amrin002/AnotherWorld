extends Node2D

## Scene Interior Rumah Bersama (Tiket T-012) dengan akses Gudang Bersama & pintu keluar ke desa.

@onready var storage_button: Button = $CanvasLayer/HUD/TopBar/StorageButton
@onready var exit_button: Button = $CanvasLayer/HUD/TopBar/ExitButton
@onready var inventory_modal: Control = $CanvasLayer/InventoryModal


func _ready() -> void:
	inventory_modal.visible = false
	storage_button.pressed.connect(_on_storage_pressed)
	exit_button.pressed.connect(_on_exit_pressed)


func _on_storage_pressed() -> void:
	inventory_modal.visible = true
	if inventory_modal.has_method("refresh_from_server"):
		inventory_modal.refresh_from_server()


func _on_exit_pressed() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "greenvale_village", "spawn_x": 120.0, "spawn_y": 120.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
