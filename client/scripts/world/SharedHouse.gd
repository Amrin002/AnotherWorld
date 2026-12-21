extends Node2D

## Scene Interior Rumah Bersama (Tiket T-012 + Q-001 + Q-003) dengan karakter yang bisa berjalan,
## interaksi [E] langsung ke Peti Gudang Bersama, Meja Dapur/Crafting, dan Pintu Keluar ke Desa.

const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@onready var player: CharacterBody2D = $Player
@onready var storage_button: Button = $CanvasLayer/HUD/TopBar/StorageButton
@onready var crafting_button: Button = $CanvasLayer/HUD/TopBar/CraftingButton
@onready var exit_button: Button = $CanvasLayer/HUD/TopBar/ExitButton
@onready var inventory_modal: Control = $CanvasLayer/InventoryModal
@onready var crafting_modal: Control = $CanvasLayer/CraftingModal


func _ready() -> void:
	InteractableZoneScript.clear_all_active()
	inventory_modal.visible = false
	crafting_modal.visible = false
	storage_button.pressed.connect(_on_storage_pressed)
	crafting_button.pressed.connect(_on_crafting_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	if player != null and player.has_method("set_camera_limits"):
		player.global_position = GameState.consume_pending_spawn(player.global_position)
		player.set_camera_limits(0, 0, 480, 270)
		if not GameState.self_character.is_empty():
			player.set_character_identity(
				str(GameState.self_character.get("name", "Player")),
				Color("#3a8f5c"),
				Color("#3b2f2f")
			)

	_build_interior_visuals()
	_setup_interactables()
	_setup_touch_controls()
	DayNightController.attach_to_region(self, "indoor", Color.WHITE)
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "shared_house")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if inventory_modal.visible or crafting_modal.visible:
			inventory_modal.visible = false
			crafting_modal.visible = false
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if inventory_modal.visible or crafting_modal.visible:
			return
		if player != null and InteractableZoneScript.trigger_nearest(player.global_position):
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _build_interior_visuals() -> void:
	y_sort_enabled = true
	var bg_floor := get_node_or_null("Floor")
	if bg_floor != null:
		bg_floor.z_index = -10

	var old_chest := get_node_or_null("ChestMarker")
	if old_chest != null:
		old_chest.visible = false

	# Lantai kayu dari Mystic Woods (1 draw call GPU repeat)
	var floor_tex := Sprite2D.new()
	floor_tex.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/wooden.png")
	floor_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tex.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_tex.centered = false
	floor_tex.region_enabled = true
	floor_tex.region_rect = Rect2(0, 0, 416, 200)
	floor_tex.position = Vector2(32, 40)
	floor_tex.z_index = -5
	add_child(floor_tex)

	# B-001: Karpet bersih bebas watermark di tengah ruangan
	var carpet_spr := Sprite2D.new()
	carpet_spr.texture = load("res://assets/sprites/custom/environment/carpet_clean.png")
	carpet_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	carpet_spr.position = Vector2(240, 158)
	carpet_spr.scale = Vector2(0.54, 0.54)
	carpet_spr.z_index = -4
	add_child(carpet_spr)

	# Pintu kayu di bagian bawah (visual latar pintu)
	var door_spr := Sprite2D.new()
	door_spr.texture = load("res://assets/sprites/mystic_woods/tilesets/walls/wooden_door.png")
	door_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	door_spr.position = Vector2(240, 232)
	door_spr.scale = Vector2(1.5, 1.5)
	door_spr.z_index = -3
	add_child(door_spr)

	# Q-001 + B-001 + B-003: Furnitur interior solid (dapur, meja crafting, peti gudang, rak buku, tempat tidur)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/kitchen_stove.png",
		Vector2(90, 96),
		0.24,
		Vector2(24, 18),
		Vector2(0, -12),
		Vector2(0, -6)
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/crafting_bench.png",
		Vector2(154, 96),
		0.24,
		Vector2(28, 16),
		Vector2(0, -10),
		Vector2(0, -6)
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/mystic_woods/objects/chest_01.png",
		Vector2(240, 98),
		1.8,
		Vector2(26, 18),
		Vector2(0, -6),
		Vector2(0, -5),
		4,
		0
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/bookshelf.png",
		Vector2(324, 94),
		0.24,
		Vector2(22, 16),
		Vector2(0, -12),
		Vector2(0, -5)
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/environment/house_bed.png",
		Vector2(392, 104),
		0.25,
		Vector2(28, 22),
		Vector2(0, -10),
		Vector2(0, -6)
	)
	WorldPropHelper.add_map_boundaries(self, Rect2(36, 48, 408, 188))


func _setup_interactables() -> void:
	# Q-003 + B-001: Interaksi [E] pada dapur, meja crafting, peti gudang bersama, dan pintu keluar
	InteractableZoneScript.create_zone(
		self,
		Vector2(90, 108),
		26.0,
		"Dapur (Masak)",
		_on_crafting_pressed,
		Vector2(0, -26)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(154, 108),
		28.0,
		"Meja Crafting",
		_on_crafting_pressed,
		Vector2(0, -26)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(240, 108),
		28.0,
		"Buka Gudang",
		_on_storage_pressed,
		Vector2(0, -24)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(240, 224),
		26.0,
		"Keluar ke Desa",
		_on_exit_pressed,
		Vector2(0, -26)
	)


func _setup_touch_controls() -> void:
	var hud := get_node_or_null("CanvasLayer/HUD")
	if hud == null:
		return
	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	if touch.has_signal("direction_changed") and player != null:
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(func():
			if player != null and not inventory_modal.visible and not crafting_modal.visible:
				InteractableZoneScript.trigger_nearest(player.global_position)
		)


func _on_storage_pressed() -> void:
	crafting_modal.visible = false
	inventory_modal.visible = not inventory_modal.visible
	if inventory_modal.visible and inventory_modal.has_method("refresh_from_server"):
		inventory_modal.refresh_from_server()


func _on_crafting_pressed() -> void:
	inventory_modal.visible = false
	crafting_modal.visible = not crafting_modal.visible


func _on_exit_pressed() -> void:
	GameState.set_pending_spawn(Vector2(176.0, 146.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "greenvale_village", "spawn_x": 176.0, "spawn_y": 146.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
