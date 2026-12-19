extends Node2D

## Scene Interior Rumah Bersama (Tiket T-012) dengan akses Gudang Bersama & pintu keluar ke desa.

@onready var storage_button: Button = $CanvasLayer/HUD/TopBar/StorageButton
@onready var exit_button: Button = $CanvasLayer/HUD/TopBar/ExitButton
@onready var inventory_modal: Control = $CanvasLayer/InventoryModal


func _ready() -> void:
	inventory_modal.visible = false
	storage_button.pressed.connect(_on_storage_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	_build_interior_visuals()


func _build_interior_visuals() -> void:
	var old_chest := get_node_or_null("ChestMarker")
	if old_chest != null:
		old_chest.visible = false

	# Lantai kayu dari Mystic Woods (tiled)
	var floor_tex := TextureRect.new()
	floor_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/wooden.png")
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.stretch_mode = TextureRect.STRETCH_TILE
	floor_tex.position = Vector2(32, 40)
	floor_tex.size = Vector2(416, 200)
	floor_tex.z_index = -5
	add_child(floor_tex)

	# Karpet di tengah ruangan
	var carpet_spr := Sprite2D.new()
	carpet_spr.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/carpet.png")
	carpet_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	carpet_spr.position = Vector2(240, 155)
	carpet_spr.scale = Vector2(2.0, 2.0)
	carpet_spr.z_index = -4
	add_child(carpet_spr)

	# Pintu kayu di bagian bawah
	var door_spr := Sprite2D.new()
	door_spr.texture = load("res://assets/sprites/mystic_woods/tilesets/walls/wooden_door.png")
	door_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	door_spr.position = Vector2(240, 232)
	door_spr.scale = Vector2(1.5, 1.5)
	add_child(door_spr)

	# Peti Gudang Bersama (chest_01.png)
	var chest_spr := Sprite2D.new()
	chest_spr.texture = load("res://assets/sprites/mystic_woods/objects/chest_01.png")
	chest_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chest_spr.hframes = 4
	chest_spr.frame = 0
	chest_spr.position = Vector2(240, 96)
	chest_spr.scale = Vector2(1.8, 1.8)
	add_child(chest_spr)


func _on_storage_pressed() -> void:
	inventory_modal.visible = true
	if inventory_modal.has_method("refresh_from_server"):
		inventory_modal.refresh_from_server()


func _on_exit_pressed() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "greenvale_village", "spawn_x": 120.0, "spawn_y": 120.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
