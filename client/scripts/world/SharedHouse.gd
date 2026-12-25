extends Node2D

## Scene Interior Rumah Bersama (T-012 + Q-001 + Q-003 + I-005):
## Interaksi [E] ke Peti Gudang Bersama, Meja Dapur/Crafting, Papan Upgrade Rumah/Kebun,
## Pintu Keluar ke Desa, serta Fasilitas Rumah Terbuka (Ranjang Lv.2, Meja Alkimia Lv.3,
## Perapian Hangat Lv.4, & Altar Kemakmuran Lv.5).

const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const HousingUpgradeModalScript := preload("res://scripts/ui/HousingUpgradeModal.gd")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

@onready var player: CharacterBody2D = $Player
@onready var title_label: Label = $CanvasLayer/HUD/TopBar/TitleLabel
@onready var storage_button: Button = $CanvasLayer/HUD/TopBar/StorageButton
@onready var crafting_button: Button = $CanvasLayer/HUD/TopBar/CraftingButton
@onready var exit_button: Button = $CanvasLayer/HUD/TopBar/ExitButton
@onready var inventory_modal: Control = $CanvasLayer/InventoryModal
@onready var crafting_modal: Control = $CanvasLayer/CraftingModal

var _housing_modal: Control = null
var _facility_nodes: Array[Node] = []


func _ready() -> void:
	GameState.current_region = "shared_house"
	InteractableZoneScript.clear_all_active()
	inventory_modal.visible = false
	crafting_modal.visible = false
	storage_button.pressed.connect(_on_storage_pressed)
	crafting_button.pressed.connect(_on_crafting_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	_setup_housing_modal_and_topbar()

	if player != null and player.has_method("set_camera_limits"):
		player.global_position = GameState.consume_pending_spawn(player.global_position)
		player.set_camera_limits(0, 0, 480, 270)
		if player.has_method("apply_appearance_from_gamestate"):
			player.apply_appearance_from_gamestate()
		player.set("modal_check", _is_any_modal_open)

	_build_interior_visuals()
	_setup_interactables()
	_refresh_unlocked_facilities()
	_setup_touch_controls()
	GameState.housing_changed.connect(_on_housing_changed)
	DayNightController.attach_to_region(self, "indoor", Color.WHITE)
	CoopMapSync.attach(self, get_node_or_null("CanvasLayer/HUD"), player, "shared_house")


func _is_any_modal_open() -> bool:
	return (
		inventory_modal.visible
		or crafting_modal.visible
		or (_housing_modal != null and _housing_modal.visible)
	)


func _close_all_modals() -> void:
	inventory_modal.visible = false
	crafting_modal.visible = false
	if _housing_modal != null:
		_housing_modal.visible = false


func _setup_housing_modal_and_topbar() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas != null:
		_housing_modal = HousingUpgradeModalScript.new()
		_housing_modal.visible = false
		canvas.add_child(_housing_modal)

	var top_bar := get_node_or_null("CanvasLayer/HUD/TopBar")
	if top_bar != null:
		var upgrade_btn := Button.new()
		upgrade_btn.name = "UpgradeButton"
		upgrade_btn.text = "Upgrade"
		upgrade_btn.focus_mode = Control.FOCUS_NONE
		upgrade_btn.pressed.connect(_on_upgrade_pressed)
		top_bar.add_child(upgrade_btn)
		top_bar.move_child(upgrade_btn, top_bar.get_child_count() - 2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _is_any_modal_open():
			_close_all_modals()
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if _is_any_modal_open():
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

	# Karpet di tengah ruangan
	var carpet_spr := Sprite2D.new()
	carpet_spr.texture = load("res://assets/sprites/mystic_woods/tilesets/floors/carpet.png")
	carpet_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	carpet_spr.position = Vector2(240, 155)
	carpet_spr.scale = Vector2(2.0, 2.0)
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

	# Peti Gudang Bersama, Meja Dapur/Crafting, & Meja Cetak Biru Upgrade
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/mystic_woods/objects/chest_01.png",
		Vector2(240, 102),
		1.8,
		Vector2(26, 18),
		Vector2(0, -6),
		Vector2(0, -5),
		4,
		0
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/mystic_woods/objects/chest_02.png",
		Vector2(126, 106),
		1.7,
		Vector2(26, 18),
		Vector2(0, -6),
		Vector2(0, -5),
		4,
		0
	)
	WorldPropHelper.spawn_solid_prop(
		self,
		"res://assets/sprites/custom/village/barrel_crate.png",
		Vector2(354, 106),
		1.15,
		Vector2(26, 16),
		Vector2(0, -6),
		Vector2(0, 0)
	)
	WorldPropHelper.add_map_boundaries(self, Rect2(36, 48, 408, 188))


func _setup_interactables() -> void:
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
		Vector2(126, 112),
		28.0,
		"Dapur & Crafting",
		_on_crafting_pressed,
		Vector2(0, -24)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(354, 112),
		28.0,
		"Upgrade Rumah & Kebun",
		_on_upgrade_pressed,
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


func _on_housing_changed() -> void:
	if is_inside_tree():
		_refresh_unlocked_facilities()


func _refresh_unlocked_facilities() -> void:
	for n in _facility_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_facility_nodes.clear()

	var h_lvl := GameState.get_house_level()
	var h_info: Dictionary = GameState.HOUSE_LEVELS.get(h_lvl, GameState.HOUSE_LEVELS[1])
	if title_label != null:
		title_label.text = "Rumah Lv.%d (%s) • Kas: %dG" % [
			h_lvl,
			str(h_info["title"]),
			GameState.get_household_gold(),
		]

	# Fasilitas Lv.2+: Ranjang Istirahat (pulih 100% HP/MP/STA)
	if h_lvl >= 2:
		var bed_root := _create_facility_visual(
			Vector2(86, 178),
			Color(0.78, 0.28, 0.30),
			Color(0.95, 0.92, 0.85),
			Vector2(32, 20),
			"Ranjang Lv.2"
		)
		InteractableZoneScript.create_zone(
			bed_root,
			Vector2.ZERO,
			28.0,
			"Istirahat di Ranjang",
			_on_use_cozy_bed,
			Vector2(0, -24)
		)

	# Fasilitas Lv.3+: Meja Alkimia (isi ulang Ramuan Kesehatan gratis)
	if h_lvl >= 3:
		var alch_root := _create_facility_visual(
			Vector2(386, 178),
			Color(0.28, 0.52, 0.78),
			Color(0.55, 0.92, 0.98),
			Vector2(28, 18),
			"Alkimia Lv.3"
		)
		InteractableZoneScript.create_zone(
			alch_root,
			Vector2.ZERO,
			28.0,
			"Racik Ramuan",
			_on_use_alchemy_bench,
			Vector2(0, -24)
		)

	# Fasilitas Lv.4+: Perapian Hangat / Lv.5 Altar Kemakmuran (Buff Petualangan!)
	if h_lvl >= 4:
		var is_lv5 := h_lvl >= 5
		var hearth_root := _create_facility_visual(
			Vector2(184, 72),
			Color(0.92, 0.52, 0.18) if not is_lv5 else Color(0.98, 0.82, 0.25),
			Color(1.0, 0.88, 0.45),
			Vector2(26, 16),
			"Altar Lv.5" if is_lv5 else "Perapian Lv.4"
		)
		InteractableZoneScript.create_zone(
			hearth_root,
			Vector2.ZERO,
			28.0,
			"Berkah Altar (+10 ATK)" if is_lv5 else "Perapian (+6 ATK)",
			_on_use_warm_hearth,
			Vector2(0, -22)
		)


func _create_facility_visual(
	pos: Vector2,
	base_color: Color,
	accent_color: Color,
	box_size: Vector2,
	tag_text: String
) -> Node2D:
	var root := StaticBody2D.new()
	root.position = pos
	root.collision_layer = 1
	root.collision_mask = 1
	add_child(root)
	_facility_nodes.append(root)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = box_size
	col.shape = shape
	root.add_child(col)

	var frame := ColorRect.new()
	frame.position = -box_size * 0.5
	frame.size = box_size
	frame.color = Color(0.18, 0.12, 0.08, 0.95)
	root.add_child(frame)

	var body := ColorRect.new()
	body.position = (-box_size * 0.5) + Vector2(2, 2)
	body.size = box_size - Vector2(4, 4)
	body.color = base_color
	root.add_child(body)

	var accent := ColorRect.new()
	accent.position = Vector2(-box_size.x * 0.35, -box_size.y * 0.35)
	accent.size = Vector2(box_size.x * 0.70, 5)
	accent.color = accent_color
	root.add_child(accent)

	var lbl := Label.new()
	lbl.text = tag_text
	lbl.position = Vector2(-34, box_size.y * 0.5 + 1)
	lbl.size = Vector2(68, 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	lbl.add_theme_constant_override("outline_size", 2)
	root.add_child(lbl)
	return root


func _on_use_cozy_bed() -> void:
	GameState.restore_full_village_vitals()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	var fx_pos := player.global_position if player != null else Vector2(86, 170)
	MapVisualHelper.spawn_pixel_burst(self, fx_pos, Color(0.75, 0.96, 1.0), 8)
	MapVisualHelper.spawn_world_floating_text(self, fx_pos - Vector2(0, 14), "HP/MP/STA Penuh! 💤", Color(0.72, 0.96, 1.0))


func _on_use_alchemy_bench() -> void:
	var fx_pos := player.global_position if player != null else Vector2(386, 170)
	if GameState.quick_slots.size() > 0 and int(GameState.quick_slots[0].get("qty", 0)) < 5:
		GameState.quick_slots[0]["qty"] = mini(5, int(GameState.quick_slots[0].get("qty", 0)) + 1)
		GameState.quick_slots_changed.emit()
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		MapVisualHelper.spawn_pixel_burst(self, fx_pos, Color(0.55, 0.95, 0.92), 8)
		MapVisualHelper.spawn_world_floating_text(self, fx_pos - Vector2(0, 14), "+1 Health Potion! ⚗", Color(0.65, 0.98, 0.90))
	else:
		_on_crafting_pressed()


func _on_use_warm_hearth() -> void:
	var is_lv5 := GameState.get_house_level() >= 5
	var atk_b := 10 if is_lv5 else 6
	var def_b := 6 if is_lv5 else 4
	GameState.apply_village_hearth_buff(atk_b, def_b, 60.0)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	var fx_pos := player.global_position if player != null else Vector2(184, 82)
	MapVisualHelper.spawn_pixel_burst(self, fx_pos, Color(1.0, 0.78, 0.30), 10)
	MapVisualHelper.spawn_world_floating_text(
		self,
		fx_pos - Vector2(0, 14),
		"+%d ATK / +%d DEF (60d) 🔥" % [atk_b, def_b],
		Color(1.0, 0.88, 0.45)
	)


func _setup_touch_controls() -> void:
	var hud := get_node_or_null("CanvasLayer/HUD")
	if hud == null:
		return
	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	hud.move_child(touch, 0)
	if touch.has_signal("direction_changed") and player != null:
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(func():
			if player != null and not _is_any_modal_open():
				InteractableZoneScript.trigger_nearest(player.global_position)
		)
	ActionCombatHUDScript.attach(self, hud, player, 28.0, touch)


func _on_storage_pressed() -> void:
	var show := not inventory_modal.visible
	_close_all_modals()
	inventory_modal.visible = show
	if inventory_modal.visible and inventory_modal.has_method("refresh_from_server"):
		inventory_modal.refresh_from_server()


func _on_crafting_pressed() -> void:
	var show := not crafting_modal.visible
	_close_all_modals()
	crafting_modal.visible = show
	if crafting_modal.visible and crafting_modal.has_method("refresh_from_server"):
		crafting_modal.refresh_from_server()


func _on_upgrade_pressed() -> void:
	var show := _housing_modal != null and not _housing_modal.visible
	_close_all_modals()
	if show and _housing_modal != null and _housing_modal.has_method("open_and_refresh"):
		_housing_modal.open_and_refresh()


func _on_exit_pressed() -> void:
	GameState.set_pending_spawn(Vector2(176.0, 152.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "greenvale_village", "spawn_x": 176.0, "spawn_y": 152.0})
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
