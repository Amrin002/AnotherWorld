extends Node2D

## Peta Uji Greenvale Village — sekarang terintegrasi dengan Multiplayer 2 Pemain (Tiket T-006)!
## Tetap bisa dijalankan offline secara langsung (F6) tanpa server menyala.

const MAP_WIDTH: int = 640
const MAP_HEIGHT: int = 400
const REMOTE_PLAYER_SCENE: PackedScene = preload("res://scenes/entities/RemotePlayer.tscn")
const STATUS_MODAL_SCENE: PackedScene = preload("res://scenes/ui/CharacterStatusModal.tscn")
const INVENTORY_MODAL_SCENE: PackedScene = preload("res://scenes/ui/InventoryModal.tscn")
const SHOP_MODAL_SCENE: PackedScene = preload("res://scenes/ui/ShopModal.tscn")
const JOIN_TOAST_SCENE: PackedScene = preload("res://scenes/ui/JoinBattleToast.tscn")

var _remote_player: Node2D = null
var _status_modal: Control = null
var _inventory_modal: Control = null
var _shop_modal: Control = null

@onready var ground_layer: Node2D = $GroundLayer
@onready var farm_layer: Node2D = $FarmLayer
@onready var ysort_entities: Node2D = $YSortEntities
@onready var player: CharacterBody2D = $YSortEntities/Player
@onready var title_label: Label = $HUD/MarginContainer/VBoxContainer/TitleLabel
@onready var coord_label: Label = $HUD/MarginContainer/VBoxContainer/CoordLabel
@onready var hint_label: Label = $HUD/MarginContainer/VBoxContainer/HintLabel


func _ready() -> void:
	_build_ground_tiles()
	_build_farm_grid()

	if player != null:
		if player.has_method("set_camera_limits"):
			player.set_camera_limits(0, 0, MAP_WIDTH, MAP_HEIGHT)
		if player.has_signal("moved_network_tick"):
			player.moved_network_tick.connect(_on_player_moved_network_tick)

	# Sambungkan sinyal GameState jika bermain Online (Co-op)
	GameState.world_joined.connect(_on_world_joined)
	GameState.partner_connected.connect(_on_partner_connected)
	GameState.partner_disconnected.connect(_on_partner_disconnected)
	GameState.partner_moved.connect(_on_partner_moved)
	GameState.ws_status_changed.connect(_on_ws_status_changed)

	_apply_initial_hud()
	_setup_mvp_hud()
	_decorate_village_with_custom_sprites()


func _decorate_village_with_custom_sprites() -> void:
	# Ganti placeholder rumah dengan sprite house_main.png
	var house_node: Node2D = get_node_or_null("SharedHouse")
	if house_node != null:
		for child_name in ["HouseWallVisual", "HouseRoofVisual", "HouseDoorVisual"]:
			var old_rect := house_node.get_node_or_null(child_name)
			if old_rect != null:
				old_rect.visible = false
		var house_spr := Sprite2D.new()
		house_spr.texture = load("res://assets/sprites/custom/environment/house_main.png")
		house_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		house_spr.scale = Vector2(0.24, 0.24)
		house_spr.position = Vector2(0, -10)
		house_node.add_child(house_spr)

	# Tambahkan pepohonan, sumur, kandang, semak, batu, dan NPC Pak Budi + Tetua Sari
	var props := [
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(56, 72), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(540, 82), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/tree_apple.png", "pos": Vector2(490, 290), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(72, 310), "scale": 0.16},
		{"path": "res://assets/sprites/custom/environment/house_barn.png", "pos": Vector2(530, 195), "scale": 0.22},
		{"path": "res://assets/sprites/custom/environment/well.png", "pos": Vector2(285, 130), "scale": 0.22},
		{"path": "res://assets/sprites/custom/environment/bush.png", "pos": Vector2(250, 240), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/rock_mossy.png", "pos": Vector2(465, 135), "scale": 0.15},
		{"path": "res://assets/sprites/custom/environment/stump.png", "pos": Vector2(120, 260), "scale": 0.15},
	]
	for p in props:
		var spr := Sprite2D.new()
		spr.texture = load(p["path"])
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var s: float = float(p["scale"])
		spr.scale = Vector2(s, s)
		spr.position = p["pos"]
		ysort_entities.add_child(spr)

	# NPC Desa (Pak Budi & Tetua Sari)
	_spawn_village_npc("Pak Budi", "res://assets/sprites/custom/npcs/merchant_pak_budi.png", Vector2(315, 138))
	_spawn_village_npc("Tetua Sari", "res://assets/sprites/custom/npcs/elder_tetua_sari.png", Vector2(248, 138))


func _spawn_village_npc(npc_name: String, tex_path: String, pos: Vector2) -> void:
	var holder := Node2D.new()
	holder.position = pos
	var spr := Sprite2D.new()
	spr.texture = load(tex_path)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(0.13, 0.13)
	holder.add_child(spr)

	var lbl := Label.new()
	lbl.text = npc_name
	lbl.position = Vector2(-28, -24)
	lbl.size = Vector2(56, 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	holder.add_child(lbl)
	ysort_entities.add_child(holder)


func _setup_mvp_hud() -> void:
	var hud: CanvasLayer = $HUD
	if hud == null:
		return

	_status_modal = STATUS_MODAL_SCENE.instantiate()
	_status_modal.visible = false
	hud.add_child(_status_modal)

	_inventory_modal = INVENTORY_MODAL_SCENE.instantiate()
	_inventory_modal.visible = false
	hud.add_child(_inventory_modal)

	_shop_modal = SHOP_MODAL_SCENE.instantiate()
	_shop_modal.visible = false
	hud.add_child(_shop_modal)

	var toast: Control = JOIN_TOAST_SCENE.instantiate()
	hud.add_child(toast)

	var bar := HBoxContainer.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	bar.offset_top = -30.0
	bar.offset_bottom = -4.0
	bar.add_theme_constant_override("separation", 4)
	hud.add_child(bar)

	var buttons := [
		{"text": "Status", "cb": _on_open_status},
		{"text": "Inventory", "cb": _on_open_inventory},
		{"text": "Toko Pak Budi", "cb": _on_open_shop},
		{"text": "Rumah", "cb": _on_enter_house},
		{"text": "Ke Hutan", "cb": _on_enter_forest},
	]
	for b in buttons:
		var btn := Button.new()
		btn.text = b["text"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 8)
		btn.pressed.connect(b["cb"])
		bar.add_child(btn)


func _on_open_status() -> void:
	_inventory_modal.visible = false
	_shop_modal.visible = false
	_status_modal.visible = not _status_modal.visible
	if _status_modal.visible and _status_modal.has_method("refresh_from_state"):
		_status_modal.refresh_from_state()


func _on_open_inventory() -> void:
	_status_modal.visible = false
	_shop_modal.visible = false
	_inventory_modal.visible = not _inventory_modal.visible
	if _inventory_modal.visible and _inventory_modal.has_method("refresh_from_server"):
		_inventory_modal.refresh_from_server()


func _on_open_shop() -> void:
	_status_modal.visible = false
	_inventory_modal.visible = false
	_shop_modal.visible = not _shop_modal.visible
	if _shop_modal.visible and _shop_modal.has_method("refresh_gold"):
		_shop_modal.refresh_gold()


func _on_enter_house() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "shared_house", "spawn_x": 240.0, "spawn_y": 135.0})
	get_tree().change_scene_to_file("res://scenes/world/SharedHouse.tscn")


func _on_enter_forest() -> void:
	NetworkManager.send_ws_event("change_region", {"region": "whispering_forest", "spawn_x": 64.0, "spawn_y": 135.0})
	get_tree().change_scene_to_file("res://scenes/world/WhisperingForest.tscn")


func _process(_delta: float) -> void:
	if player != null and coord_label != null:
		var partner_text := "Rekan: Online" if bool(GameState.partner_state.get("online", false)) else "Rekan: Offline"
		coord_label.text = "Pos: (%.0f, %.0f) | %s" % [
			player.global_position.x,
			player.global_position.y,
			partner_text
		]


func _apply_initial_hud() -> void:
	if GameState.active_world.is_empty():
		title_label.text = "Greenvale Village (Mode Offline)"
		hint_label.text = "WASD / Panah: Jalan"
		return

	var code := str(GameState.active_world.get("invite_code", "-"))
	title_label.text = "Greenvale Village | Kode: %s" % code
	hint_label.text = "Menghubungkan ke server..."

	if not GameState.self_character.is_empty():
		var char_name := str(GameState.self_character.get("name", "Player"))
		player.set_character_identity(char_name, Color("#3a8f5c"), Color("#3b2f2f"))


func _on_player_moved_network_tick(pos: Vector2, facing: String, is_moving: bool) -> void:
	NetworkManager.send_player_move(pos, facing, is_moving)


func _on_world_joined(payload: Dictionary) -> void:
	var self_data: Dictionary = payload.get("self", {})
	if not self_data.is_empty() and player != null:
		player.global_position = Vector2(
			float(self_data.get("x", player.global_position.x)),
			float(self_data.get("y", player.global_position.y))
		)
		player.set_character_identity(
			str(self_data.get("name", "Player")),
			Color("#3a8f5c"),
			Color("#3b2f2f")
		)

	var clock: Dictionary = payload.get("world_clock", {})
	var day_num := int(clock.get("day", 1))
	var phase := str(clock.get("phase", "day"))
	hint_label.text = "Hari %d (%s) | WASD / Panah: Jalan" % [day_num, phase]

	var partner: Dictionary = payload.get("partner", {})
	if bool(partner.get("online", false)):
		_spawn_or_update_remote_player(partner, true)

	# T-021: Jika pemain reconnect di tengah battle aktif, otomatis pulihkan BattleScene
	if not GameState.active_battle.is_empty():
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_partner_connected(partner_data: Dictionary) -> void:
	_spawn_or_update_remote_player(partner_data, true)


func _on_partner_disconnected(_partner_data: Dictionary) -> void:
	if _remote_player != null:
		_remote_player.queue_free()
		_remote_player = null


func _on_partner_moved(move_data: Dictionary) -> void:
	_spawn_or_update_remote_player(move_data, false)


func _on_ws_status_changed(connected: bool, status_text: String) -> void:
	if not connected:
		hint_label.text = status_text


func _spawn_or_update_remote_player(data: Dictionary, is_initial: bool) -> void:
	if _remote_player == null:
		_remote_player = REMOTE_PLAYER_SCENE.instantiate()
		ysort_entities.add_child(_remote_player)
		_remote_player.apply_initial_state(data)
		return

	if is_initial:
		_remote_player.apply_initial_state(data)
	else:
		_remote_player.apply_network_update(data)


func _build_ground_tiles() -> void:
	var grass_tex := PixelArtFactory.create_grass_tile()
	var grass_rect := TextureRect.new()
	grass_rect.texture = grass_tex
	grass_rect.stretch_mode = TextureRect.STRETCH_TILE
	grass_rect.size = Vector2(MAP_WIDTH, MAP_HEIGHT)
	grass_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_layer.add_child(grass_rect)

	var path_h := ColorRect.new()
	path_h.color = Color("#c8a878")
	path_h.position = Vector2(110, 176)
	path_h.size = Vector2(460, 32)
	ground_layer.add_child(path_h)

	var path_v := ColorRect.new()
	path_v.color = Color("#c8a878")
	path_v.position = Vector2(160, 118)
	path_v.size = Vector2(32, 80)
	ground_layer.add_child(path_v)


func _build_farm_grid() -> void:
	var soil_tex := PixelArtFactory.create_farm_soil_tile()
	var origin := Vector2(310, 232)
	var tile_size := 20

	for gy in range(3):
		for gx in range(6):
			var plot := Sprite2D.new()
			plot.texture = soil_tex
			plot.centered = false
			plot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			plot.position = origin + Vector2(gx * tile_size, gy * tile_size)
			farm_layer.add_child(plot)
