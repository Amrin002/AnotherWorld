extends Node2D

## Peta Greenvale Village — Multiplayer 2 Pemain + Collision Y-Sort (Q-001) + Interaksi [E] Langsung (Q-003).
## Tetap bisa dijalankan offline secara langsung (F6) tanpa server menyala.

const MAP_WIDTH: int = 640
const MAP_HEIGHT: int = 400
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const FarmAnimalScript := preload("res://scripts/world/FarmAnimal.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const FARM_PLOT_SCENE: PackedScene = preload("res://scenes/world/FarmPlot.tscn")
const REMOTE_PLAYER_SCENE: PackedScene = preload("res://scenes/entities/RemotePlayer.tscn")
const STATUS_MODAL_SCENE: PackedScene = preload("res://scenes/ui/CharacterStatusModal.tscn")
const INVENTORY_MODAL_SCENE: PackedScene = preload("res://scenes/ui/InventoryModal.tscn")
const SHOP_MODAL_SCENE: PackedScene = preload("res://scenes/ui/ShopModal.tscn")
const DIALOGUE_BOX_SCENE: PackedScene = preload("res://scenes/ui/DialogueBox.tscn")
const JOIN_TOAST_SCENE: PackedScene = preload("res://scenes/ui/JoinBattleToast.tscn")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

const TETUA_SARI_LINES: Array[String] = [
	"Selamat datang di Greenvale Village! Kamu dan rekanmu terbangun di dunia ini tanpa ingatan, tapi desa ini selalu ramah menyambut kalian.",
	"Coba dekati Kebun Bersama di selatan lalu tekan [E] untuk menanam dan menyiram bibit. Tanaman tetap tumbuh meski kalian sedang offline!",
	"Jika kalian sudah siap berpetualang, pergi ke Whispering Forest di timur dan selidiki reruntuhan Ancient Depths.",
]

var _remote_player: Node2D = null
var _status_modal: Control = null
var _inventory_modal: Control = null
var _shop_modal: Control = null
var _dialogue_box: PanelContainer = null
var _tetua_line_idx: int = 0
var _farm_plots_by_coord: Dictionary = {}

@onready var ground_layer: Node2D = $GroundLayer
@onready var farm_layer: Node2D = $FarmLayer
@onready var ysort_entities: Node2D = $YSortEntities
@onready var player: CharacterBody2D = $YSortEntities/Player
@onready var title_label: Label = $HUD/MarginContainer/VBoxContainer/TitleLabel
@onready var coord_label: Label = $HUD/MarginContainer/VBoxContainer/CoordLabel
@onready var hint_label: Label = $HUD/MarginContainer/VBoxContainer/HintLabel


func _ready() -> void:
	GameState.current_region = "greenvale_village"
	InteractableZoneScript.clear_all_active()
	_build_ground_tiles()
	_build_farm_grid()

	if player != null:
		player.global_position = GameState.consume_pending_spawn(player.global_position)
		if player.has_method("set_camera_limits"):
			player.set_camera_limits(0, 0, MAP_WIDTH, MAP_HEIGHT)
		if player.has_signal("moved_network_tick"):
			player.moved_network_tick.connect(_on_player_moved_network_tick)
		player.set("modal_check", _is_any_modal_open)

	# Sambungkan sinyal GameState jika bermain Online (Co-op)
	GameState.world_joined.connect(_on_world_joined)
	GameState.partner_connected.connect(_on_partner_connected)
	GameState.partner_disconnected.connect(_on_partner_disconnected)
	GameState.partner_moved.connect(_on_partner_moved)
	GameState.partner_region_changed.connect(_on_partner_region_changed)
	GameState.ws_status_changed.connect(_on_ws_status_changed)
	GameState.partner_attacked.connect(_on_partner_attacked)
	GameState.player_damaged_synced.connect(_on_partner_damage_or_revive)
	GameState.player_revived_synced.connect(_on_partner_revived)

	_apply_initial_hud()
	_setup_mvp_hud()
	_decorate_village_with_custom_sprites()
	_spawn_farm_animals()
	_setup_interactables()
	_setup_portals()
	DayNightController.attach_to_region(self, "outdoor", Color.WHITE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _close_any_open_modal():
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if _dialogue_box != null and _dialogue_box.visible:
			_dialogue_box.visible = false
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
			return
		if _is_any_modal_open():
			return
		if _trigger_map_interact():
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _is_any_modal_open() -> bool:
	return (
		(_status_modal != null and _status_modal.visible)
		or (_inventory_modal != null and _inventory_modal.visible)
		or (_shop_modal != null and _shop_modal.visible)
		or (_dialogue_box != null and _dialogue_box.visible)
	)


func _close_any_open_modal() -> bool:
	var closed_any := false
	for m in [_status_modal, _inventory_modal, _shop_modal, _dialogue_box]:
		if m != null and m.visible:
			m.visible = false
			closed_any = true
	return closed_any


func _trigger_map_interact() -> bool:
	if player == null:
		return false
	return InteractableZoneScript.trigger_nearest(player.global_position)


func _decorate_village_with_custom_sprites() -> void:
	# Ganti placeholder rumah dengan sprite house_main.png & masukkan ke YSortEntities
	var house_node: Node2D = get_node_or_null("SharedHouse")
	if house_node != null:
		if house_node.get_parent() != ysort_entities:
			house_node.reparent(ysort_entities)
		for child_name in ["HouseWallVisual", "HouseRoofVisual", "HouseDoorVisual"]:
			var old_rect := house_node.get_node_or_null(child_name)
			if old_rect != null:
				old_rect.visible = false
		var house_spr := Sprite2D.new()
		house_spr.name = "HouseSprite"
		house_spr.texture = load("res://assets/sprites/custom/environment/house_main.png")
		house_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		house_spr.scale = Vector2(0.22, 0.22)
		house_spr.position = Vector2(0, -14)
		house_node.add_child(house_spr)

	# Pastikan pagar kebun ikut Y-Sort agar pemain bisa berjalan rapi di depan/belakangnya
	var farm_fence: Node2D = get_node_or_null("FarmFenceTop")
	if farm_fence != null and farm_fence.get_parent() != ysort_entities:
		farm_fence.reparent(ysort_entities)

	# Q-001 + Q-006 + B-003: Semua pepohonan, sumur, kandang, semak, dan batu berskala proporsional + collider akurat
	var props := [
		{
			"path": "res://assets/sprites/custom/environment/tree_oak.png",
			"pos": Vector2(56, 90),
			"scale": 0.12,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_pine.png",
			"pos": Vector2(540, 100),
			"scale": 0.125,
			"col_size": Vector2(20, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_apple.png",
			"pos": Vector2(490, 308),
			"scale": 0.165,
			"col_size": Vector2(20, 16),
			"spr_off": Vector2(0, -16),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/tree_oak.png",
			"pos": Vector2(72, 328),
			"scale": 0.12,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -18),
			"col_off": Vector2(0, -2),
		},
		{
			"path": "res://assets/sprites/custom/environment/house_barn.png",
			"pos": Vector2(530, 214),
			"scale": 0.23,
			"col_size": Vector2(68, 36),
			"spr_off": Vector2(0, -20),
			"col_off": Vector2(0, -10),
		},
		{
			"path": "res://assets/sprites/custom/environment/well.png",
			"pos": Vector2(285, 142),
			"scale": 0.20,
			"col_size": Vector2(22, 18),
			"spr_off": Vector2(0, -11),
			"col_off": Vector2(0, -6),
		},
		{
			"path": "res://assets/sprites/custom/environment/bush.png",
			"pos": Vector2(250, 246),
			"scale": 0.12,
			"col_size": Vector2(16, 12),
			"spr_off": Vector2(0, -5),
			"col_off": Vector2(0, -4),
		},
		{
			"path": "res://assets/sprites/custom/environment/rock_mossy.png",
			"pos": Vector2(465, 142),
			"scale": 0.13,
			"col_size": Vector2(22, 16),
			"spr_off": Vector2(0, -6),
			"col_off": Vector2(0, -5),
		},
		{
			"path": "res://assets/sprites/custom/environment/stump.png",
			"pos": Vector2(120, 266),
			"scale": 0.11,
			"col_size": Vector2(14, 12),
			"spr_off": Vector2(0, -5),
			"col_off": Vector2(0, -4),
		},
	]
	for p in props:
		WorldPropHelper.spawn_solid_prop(
			ysort_entities,
			p["path"],
			p["pos"],
			float(p["scale"]),
			p["col_size"],
			p["spr_off"],
			p.get("col_off", Vector2.ZERO)
		)

	# NPC Desa (Pak Budi & Tetua Sari) dengan skala sebanding Player (0.105 -> ~22px)
	WorldPropHelper.spawn_solid_npc(
		ysort_entities,
		"Pak Budi",
		"res://assets/sprites/custom/npcs/merchant_pak_budi.png",
		Vector2(315, 148),
		0.105
	)
	WorldPropHelper.spawn_solid_npc(
		ysort_entities,
		"Tetua Sari",
		"res://assets/sprites/custom/npcs/elder_tetua_sari.png",
		Vector2(248, 148),
		0.105
	)


func _spawn_farm_animals() -> void:
	# Hewan ternak hidup (Ayam, Sapi, Domba) berkeliaran & makan rumput di padang rumput sekitar kandang
	var barn_pasture_chickens := Rect2(468, 236, 120, 48)
	var barn_pasture_large := Rect2(514, 248, 92, 96)
	var animal_defs := [
		{"species": "chicken", "pos": Vector2(496, 250), "rect": barn_pasture_chickens, "prompt_y": -18.0},
		{"species": "chicken", "pos": Vector2(552, 246), "rect": barn_pasture_chickens, "prompt_y": -18.0},
		{"species": "cow", "pos": Vector2(562, 286), "rect": barn_pasture_large, "prompt_y": -26.0},
		{"species": "sheep", "pos": Vector2(532, 316), "rect": barn_pasture_large, "prompt_y": -23.0},
		{"species": "sheep", "pos": Vector2(578, 326), "rect": barn_pasture_large, "prompt_y": -23.0},
	]
	for i in range(animal_defs.size()):
		var cfg: Dictionary = animal_defs[i]
		var animal := FarmAnimalScript.spawn_animal(
			ysort_entities,
			str(cfg["species"]),
			cfg["pos"],
			cfg["rect"],
			i + 1
		)
		InteractableZoneScript.create_zone(
			animal,
			Vector2.ZERO,
			19.0,
			animal.get_pet_prompt(),
			func():
				var p_pos := player.global_position if player != null else animal.global_position
				animal.pet_animal(p_pos),
			Vector2(0, float(cfg["prompt_y"]))
		)


func _setup_interactables() -> void:
	# Q-003: Zona interaksi langsung dengan indikator [E] mengambang
	InteractableZoneScript.create_zone(
		self,
		Vector2(176, 124),
		22.0,
		"Masuk Rumah",
		_on_enter_house,
		Vector2(0, -28)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(315, 148),
		24.0,
		"Toko Pak Budi",
		_on_open_shop,
		Vector2(0, -34)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(248, 148),
		24.0,
		"Bicara Tetua Sari",
		_on_talk_tetua_sari,
		Vector2(0, -34)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(285, 142),
		26.0,
		"Periksa Sumur",
		_on_inspect_well,
		Vector2(0, -30)
	)


func _setup_portals() -> void:
	# Q-004: Gerbang alami di tepi desa menuju 3 wilayah sekitar
	PortalGateScript.create_portal(
		self,
		Vector2(612, 192),
		Vector2(22, 42),
		"→ Hutan",
		"res://scenes/world/WhisperingForest.tscn",
		"whispering_forest",
		Vector2(54, 140),
		Color(0.45, 0.90, 0.52)
	)
	PortalGateScript.create_portal(
		self,
		Vector2(180, 374),
		Vector2(44, 18),
		"↓ Silverlake",
		"res://scenes/world/Silverlake.tscn",
		"silverlake",
		Vector2(240, 218),
		Color(0.38, 0.78, 1.0)
	)
	PortalGateScript.create_portal(
		self,
		Vector2(408, 28),
		Vector2(44, 18),
		"↑ Ironpeak",
		"res://scenes/world/Ironpeak.tscn",
		"ironpeak",
		Vector2(240, 214),
		Color(0.96, 0.72, 0.36)
	)


func _on_talk_tetua_sari() -> void:
	_close_any_open_modal()
	var line := TETUA_SARI_LINES[_tetua_line_idx % TETUA_SARI_LINES.size()]
	_tetua_line_idx += 1
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue("Tetua Sari (Penjaga Desa)", line)


func _on_inspect_well() -> void:
	_close_any_open_modal()
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(
			"Sumur Desa Greenvale",
			"Air sumurnya jernih dan sejuk! Air dari sumur ini dipakai warga untuk menyiram Kebun Bersama."
		)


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

	_dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	_dialogue_box.visible = false
	hud.add_child(_dialogue_box)

	var toast: Control = JOIN_TOAST_SCENE.instantiate()
	hud.add_child(toast)

	# Kontrol layar sentuh otomatis tampil di perangkat mobile/tablet (T-022 + Q-003)
	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	if touch.has_signal("direction_changed") and player != null:
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(_trigger_map_interact)
	ActionCombatHUDScript.attach(self, hud, player, 6.0, touch)

	# Bilah tombol pintasan bawah yang ramping & pas di resolusi 480x270
	var bar := HBoxContainer.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	bar.offset_top = -22.0
	bar.offset_bottom = -4.0
	bar.add_theme_constant_override("separation", 4)
	hud.add_child(bar)

	var buttons := [
		{"text": "Status", "cb": _on_open_status},
		{"text": "Tas", "cb": _on_open_inventory},
		{"text": "Toko", "cb": _on_open_shop},
		{"text": "Rumah", "cb": _on_enter_house},
		{"text": "Hutan", "cb": _on_enter_forest},
	]
	for b in buttons:
		var btn := Button.new()
		btn.text = b["text"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 7)
		btn.pressed.connect(func():
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
			b["cb"].call()
		)
		bar.add_child(btn)

	if AudioManager.has_method("create_mute_button"):
		var mute_btn: Button = AudioManager.create_mute_button()
		mute_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		bar.add_child(mute_btn)


func _on_open_status() -> void:
	var should_show := not _status_modal.visible
	_close_any_open_modal()
	_status_modal.visible = should_show
	if _status_modal.visible and _status_modal.has_method("refresh_from_state"):
		_status_modal.refresh_from_state()


func _on_open_inventory() -> void:
	var should_show := not _inventory_modal.visible
	_close_any_open_modal()
	_inventory_modal.visible = should_show
	if _inventory_modal.visible and _inventory_modal.has_method("refresh_from_server"):
		_inventory_modal.refresh_from_server()


func _on_open_shop() -> void:
	var should_show := not _shop_modal.visible
	_close_any_open_modal()
	_shop_modal.visible = should_show
	if _shop_modal.visible and _shop_modal.has_method("refresh_gold"):
		_shop_modal.refresh_gold()


func _on_enter_house() -> void:
	GameState.set_pending_spawn(Vector2(240.0, 194.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "shared_house", "spawn_x": 240.0, "spawn_y": 194.0})
	get_tree().change_scene_to_file("res://scenes/world/SharedHouse.tscn")


func _on_enter_forest() -> void:
	GameState.set_pending_spawn(Vector2(54.0, 140.0))
	NetworkManager.send_ws_event("change_region", {"target_region": "whispering_forest", "spawn_x": 54.0, "spawn_y": 140.0})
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
	for lbl in [title_label, coord_label, hint_label]:
		if lbl != null:
			lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
			lbl.add_theme_constant_override("outline_size", 2)

	if GameState.active_world.is_empty():
		title_label.text = "Greenvale Village (Mode Offline)"
		hint_label.text = "WASD: Jalan | [E]: Aksi | [Spasi/Klik]: Serang | [1-3]: Item"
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
	hint_label.text = "Hari %d (%s) | WASD: Jalan | [E]: Aksi" % [day_num, phase]

	var plots_data: Variant = payload.get("farm_plots", [])
	if typeof(plots_data) == TYPE_ARRAY:
		_apply_farm_snapshot(plots_data)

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


func _on_partner_region_changed(region_data: Dictionary) -> void:
	_spawn_or_update_remote_player(region_data, true)


func _on_ws_status_changed(connected: bool, status_text: String) -> void:
	if not connected:
		hint_label.text = status_text


func _on_partner_attacked(payload: Dictionary) -> void:
	if str(payload.get("region", "")) != "greenvale_village":
		return
	if _remote_player != null and is_instance_valid(_remote_player) and _remote_player.visible:
		if _remote_player.has_method("play_attack_animation"):
			_remote_player.call("play_attack_animation", str(payload.get("facing", "down")), str(payload.get("weapon_code", "")))


func _on_partner_damage_or_revive(payload: Dictionary) -> void:
	var cid := str(payload.get("character_id", ""))
	if cid.is_empty() or cid == GameState.get_self_character_id():
		return
	if _remote_player != null and is_instance_valid(_remote_player) and _remote_player.has_method("set_downed_state"):
		_remote_player.call("set_downed_state", bool(payload.get("is_downed", false)))


func _on_partner_revived(payload: Dictionary) -> void:
	var target_id := str(payload.get("target_id", ""))
	if target_id.is_empty() or target_id == GameState.get_self_character_id():
		return
	if _remote_player != null and is_instance_valid(_remote_player) and _remote_player.has_method("set_downed_state"):
		_remote_player.call("set_downed_state", false)


func _spawn_or_update_remote_player(data: Dictionary, is_initial: bool) -> void:
	var partner_region := str(data.get("region", GameState.partner_state.get("region", "")))
	var same_region := partner_region.is_empty() or partner_region == "greenvale_village"
	if not same_region:
		if _remote_player != null:
			_remote_player.visible = false
		return

	if _remote_player == null:
		_remote_player = REMOTE_PLAYER_SCENE.instantiate()
		ysort_entities.add_child(_remote_player)
		_remote_player.apply_initial_state(data)
		return

	_remote_player.visible = true
	if is_initial:
		_remote_player.apply_initial_state(data)
	else:
		_remote_player.apply_network_update(data)


func _build_ground_tiles() -> void:
	# Q-005: TileMapLayer nyata memakai tileset Mystic Woods (grass.png & plains.png)
	var path_rects: Array = [
		Rect2(112, 176, 512, 32), # Jalan utama barat-timur menuju Whispering Forest
		Rect2(160, 112, 32, 80),  # Jalan masuk pintu Rumah Bersama
		Rect2(160, 208, 32, 176), # Cabang selatan menuju Silverlake
		Rect2(384, 16, 32, 160),  # Cabang utara menuju Ironpeak
	]
	MapVisualHelper.build_tilemap_ground(
		ground_layer,
		MAP_WIDTH,
		MAP_HEIGHT,
		"grass",
		path_rects,
		Color.WHITE,
		-10
	)

	var decor_spots: Array = [
		{"pos": Vector2(88, 134), "frame": 0},
		{"pos": Vector2(130, 232), "frame": 1},
		{"pos": Vector2(220, 116), "frame": 2},
		{"pos": Vector2(268, 224), "frame": 4},
		{"pos": Vector2(342, 118), "frame": 5},
		{"pos": Vector2(442, 112), "frame": 1},
		{"pos": Vector2(476, 250), "frame": 3},
		{"pos": Vector2(560, 152), "frame": 6},
		{"pos": Vector2(582, 268), "frame": 0},
		{"pos": Vector2(96, 356), "frame": 2},
		{"pos": Vector2(238, 344), "frame": 4},
		{"pos": Vector2(360, 342), "frame": 5},
		{"pos": Vector2(438, 354), "frame": 1},
		{"pos": Vector2(292, 62), "frame": 3},
		{"pos": Vector2(468, 58), "frame": 2},
	]
	MapVisualHelper.scatter_ground_decor(ground_layer, decor_spots, -6)


func _build_farm_grid() -> void:
	# Q-003 + I-003: Gunakan instance FarmPlot.tscn nyata + zona interaksi [E] di setiap petak 6x3
	_farm_plots_by_coord.clear()
	var origin := Vector2(318, 240)
	var tile_size := 20

	for gy in range(3):
		for gx in range(6):
			var plot: Area2D = FARM_PLOT_SCENE.instantiate()
			plot.grid_x = gx
			plot.grid_y = gy
			var plot_pos := origin + Vector2(gx * tile_size, gy * tile_size)
			plot.position = plot_pos
			farm_layer.add_child(plot)
			_farm_plots_by_coord["%d,%d" % [gx, gy]] = plot

			InteractableZoneScript.create_zone(
				self,
				plot_pos,
				13.0,
				"Kebun",
				func(): plot.interact(),
				Vector2(0, -14),
				func() -> String: return plot.get_prompt_text()
			)

	if not GameState.farm_plots_snapshot.is_empty():
		_apply_farm_snapshot(GameState.farm_plots_snapshot)


func _apply_farm_snapshot(plots: Array) -> void:
	for entry in plots:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var gx := int(entry.get("grid_x", -1))
		var gy := int(entry.get("grid_y", -1))
		var key := "%d,%d" % [gx, gy]
		if _farm_plots_by_coord.has(key):
			var plot: Area2D = _farm_plots_by_coord[key]
			if is_instance_valid(plot) and plot.has_method("apply_plot_data"):
				plot.apply_plot_data(entry, true)
