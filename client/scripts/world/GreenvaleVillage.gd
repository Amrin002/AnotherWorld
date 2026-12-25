extends Node2D

## Peta Greenvale Village — Overhaul Desa Utama Lebih Hidup (Fase 16: V-001 s/d V-006).
## 768x512 cozy pixel-art village: Alun-alun Batu ber-air mancur, distrik pemukiman & toko,
## Kebun Bersama berpagar rapi (4b-A), Zona Peternakan hidup, Sungai/Dermaga/Perahu/Tenda,
## atmosfer siang-malam, warga dinamis + balon obrolan, & interaksi detail desa.

const MAP_WIDTH: int = 768
const MAP_HEIGHT: int = 512
const InteractableZoneScript := preload("res://scripts/systems/InteractableZone.gd")
const PortalGateScript := preload("res://scripts/systems/PortalGate.gd")
const FarmAnimalScript := preload("res://scripts/world/FarmAnimal.gd")
const VillageNPCScript := preload("res://scripts/world/VillageNPC.gd")
const VillageAmbienceScript := preload("res://scripts/world/VillageAmbienceController.gd")
const ActionCombatHUDScript := preload("res://scripts/ui/ActionCombatHUD.gd")
const BarnModalScript := preload("res://scripts/ui/BarnModal.gd")
const HousingUpgradeModalScript := preload("res://scripts/ui/HousingUpgradeModal.gd")
const FARM_PLOT_SCENE: PackedScene = preload("res://scenes/world/FarmPlot.tscn")
const REMOTE_PLAYER_SCENE: PackedScene = preload("res://scenes/entities/RemotePlayer.tscn")
const STATUS_MODAL_SCENE: PackedScene = preload("res://scenes/ui/CharacterStatusModal.tscn")
const INVENTORY_MODAL_SCENE: PackedScene = preload("res://scenes/ui/InventoryModal.tscn")
const SHOP_MODAL_SCENE: PackedScene = preload("res://scenes/ui/ShopModal.tscn")
const QUEST_MODAL_SCENE: PackedScene = preload("res://scenes/ui/QuestLogModal.tscn")
const DIALOGUE_BOX_SCENE: PackedScene = preload("res://scenes/ui/DialogueBox.tscn")
const JOIN_TOAST_SCENE: PackedScene = preload("res://scenes/ui/JoinBattleToast.tscn")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/TouchControls.tscn")

const COBBLESTONE_TEX: Texture2D = preload("res://assets/sprites/custom/village/cobblestone_tile.png")
const VILLAGE_ASSET_DIR: String = "res://assets/sprites/custom/village/"

const TETUA_SARI_LINES: Array[String] = [
	"Selamat datang di Greenvale Village! Alun-alun batu dan air mancur di tengah desa ini selalu menjadi tempat berkumpul warga.",
	"Kebun Bersama yang berpagar di timur laut siap kalian kelola! Tekan [E] untuk menanam & menyiram — tanaman tetap tumbuh meski kalian offline.",
	"Di tenggara ada tepian sungai dan tenda petualang, sedangkan ke timur terdapat Whispering Forest menuju reruntuhan Ancient Depths.",
]

var _remote_player: Node2D = null
var _status_modal: Control = null
var _inventory_modal: Control = null
var _shop_modal: Control = null
var _barn_modal: Control = null
var _housing_modal: Control = null
var _quest_modal: Control = null
var _dialogue_box: PanelContainer = null
var _tetua_line_idx: int = 0
var _farm_plots_by_coord: Dictionary = {}
var _locked_farm_row_nodes: Array[Node] = []
var _pasture_animal_nodes: Array[Node] = []
var _rowboat_sprite: Sprite2D = null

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
		player.global_position = _sanitize_village_spawn(GameState.consume_pending_spawn(player.global_position))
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
	GameState.animals_changed.connect(_on_animals_changed)
	GameState.housing_changed.connect(_on_housing_changed)
	GameState.quests_updated.connect(_on_quests_updated)

	_apply_initial_hud()
	_setup_mvp_hud()
	_decorate_village_with_custom_sprites()
	_spawn_farm_animals()
	_spawn_dynamic_villagers()
	_setup_village_ambience()
	_setup_interactables()
	_setup_portals()
	_refresh_farm_sign_and_expansion()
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
		or (_barn_modal != null and _barn_modal.visible)
		or (_housing_modal != null and _housing_modal.visible)
		or (_quest_modal != null and _quest_modal.visible)
		or (_dialogue_box != null and _dialogue_box.visible)
	)


func _close_any_open_modal() -> bool:
	var closed_any := false
	for m in [_status_modal, _inventory_modal, _shop_modal, _barn_modal, _housing_modal, _quest_modal, _dialogue_box]:
		if m != null and m.visible:
			m.visible = false
			closed_any = true
	return closed_any


func _trigger_map_interact() -> bool:
	if player == null:
		return false
	return InteractableZoneScript.trigger_nearest(player.global_position)


func _spawn_ground_decor_sprite(tex_path: String, pos: Vector2, scale_val: float = 1.0, z_val: int = -4) -> Sprite2D:
	var spr := Sprite2D.new()
	if ResourceLoader.exists(tex_path):
		spr.texture = load(tex_path)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.position = pos
	spr.scale = Vector2(scale_val, scale_val)
	spr.z_index = z_val
	ground_layer.add_child(spr)
	return spr


func _spawn_building_label(parent_body: Node2D, text_val: String, y_offset: float = -42.0) -> void:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.position = Vector2(-48.0, y_offset)
	lbl.size = Vector2(96.0, 12.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	lbl.add_theme_constant_override("outline_size", 2)
	parent_body.add_child(lbl)


func _decorate_village_with_custom_sprites() -> void:
	# 1. Rumah Bersama (Barat Laut) — sprite house_main.png + masuk YSortEntities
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
		var sign_lbl := house_node.get_node_or_null("HouseSign") as Label
		if sign_lbl != null:
			sign_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
			sign_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
			sign_lbl.add_theme_constant_override("outline_size", 2)

	var farm_sign := get_node_or_null("FarmSign") as Label
	if farm_sign != null:
		farm_sign.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
		farm_sign.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
		farm_sign.add_theme_constant_override("outline_size", 2)

	# 2. Bangunan Utama Baru (V-001 + V-002): Pondok Tetua Sari, Pondok Toko Pak Budi, Gudang Kayu, Kandang, & Tenda Kemah
	var straw_body := WorldPropHelper.spawn_solid_prop(
		ysort_entities,
		VILLAGE_ASSET_DIR + "cottage_straw.png",
		Vector2(458, 106),
		1.15,
		Vector2(62, 32),
		Vector2(0, -14),
		Vector2(0, 7)
	)
	_spawn_building_label(straw_body, "Pondok Tetua", -58.0)

	var blue_shop := WorldPropHelper.spawn_solid_prop(
		ysort_entities,
		VILLAGE_ASSET_DIR + "cottage_blue.png",
		Vector2(508, 206),
		1.15,
		Vector2(64, 32),
		Vector2(0, -14),
		Vector2(0, 7)
	)
	_spawn_building_label(blue_shop, "Toko Desa", -58.0)

	WorldPropHelper.spawn_solid_prop(
		ysort_entities,
		VILLAGE_ASSET_DIR + "wooden_shed.png",
		Vector2(72, 212),
		1.12,
		Vector2(54, 26),
		Vector2(0, -14),
		Vector2(0, 5)
	)

	var barn_body := WorldPropHelper.spawn_solid_prop(
		ysort_entities,
		"res://assets/sprites/custom/environment/house_barn.png",
		Vector2(176, 344),
		0.24,
		Vector2(70, 34),
		Vector2(0, -18),
		Vector2(0, -3)
	)
	_spawn_building_label(barn_body, "Kandang Ternak", -58.0)

	WorldPropHelper.spawn_solid_prop(
		ysort_entities,
		VILLAGE_ASSET_DIR + "camp_tent.png",
		Vector2(654, 314),
		1.08,
		Vector2(40, 20),
		Vector2(0, -10),
		Vector2(0, 4)
	)

	# 3. Alun-alun Batu Tengah (Air Mancur, Lampu Jalan, Bangku, Papan Arah, Sumur, Api Unggun)
	var village_props := [
		# Air Mancur Tengah Alun-alun
		{"path": VILLAGE_ASSET_DIR + "fountain.png", "pos": Vector2(384, 272), "scale": 1.12, "col_size": Vector2(36, 22), "spr_off": Vector2(0, -6), "col_off": Vector2(0, 4)},
		# 5 Lampu Jalan Desa
		{"path": VILLAGE_ASSET_DIR + "street_lamp.png", "pos": Vector2(326, 218), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -14), "col_off": Vector2(0, 1)},
		{"path": VILLAGE_ASSET_DIR + "street_lamp.png", "pos": Vector2(442, 218), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -14), "col_off": Vector2(0, 1)},
		{"path": VILLAGE_ASSET_DIR + "street_lamp.png", "pos": Vector2(326, 326), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -14), "col_off": Vector2(0, 1)},
		{"path": VILLAGE_ASSET_DIR + "street_lamp.png", "pos": Vector2(442, 326), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -14), "col_off": Vector2(0, 1)},
		{"path": VILLAGE_ASSET_DIR + "street_lamp.png", "pos": Vector2(116, 248), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -14), "col_off": Vector2(0, 1)},
		# Bangku Kayu Alun-alun
		{"path": VILLAGE_ASSET_DIR + "wooden_bench.png", "pos": Vector2(422, 202), "scale": 1.0, "col_size": Vector2(30, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "wooden_bench.png", "pos": Vector2(346, 336), "scale": 1.0, "col_size": Vector2(30, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -1)},
		# Papan Penunjuk Arah
		{"path": VILLAGE_ASSET_DIR + "signpost.png", "pos": Vector2(312, 246), "scale": 1.0, "col_size": Vector2(12, 8), "spr_off": Vector2(0, -8), "col_off": Vector2(0, 1)},
		{"path": VILLAGE_ASSET_DIR + "signpost.png", "pos": Vector2(576, 246), "scale": 1.0, "col_size": Vector2(12, 8), "spr_off": Vector2(0, -8), "col_off": Vector2(0, 1)},
		# Sumur Desa (Utara Alun-alun)
		{"path": "res://assets/sprites/custom/environment/well.png", "pos": Vector2(332, 154), "scale": 0.20, "col_size": Vector2(22, 14), "spr_off": Vector2(0, -11), "col_off": Vector2(0, -3)},
		# Prop Halaman Rumah, Toko, Kebun & Peternakan
		{"path": VILLAGE_ASSET_DIR + "mailbox.png", "pos": Vector2(124, 148), "scale": 1.0, "col_size": Vector2(10, 8), "spr_off": Vector2(0, -8), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "beehive.png", "pos": Vector2(110, 124), "scale": 1.0, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -6), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "beehive.png", "pos": Vector2(406, 118), "scale": 1.0, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -6), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "beehive.png", "pos": Vector2(546, 98), "scale": 1.0, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -6), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "beehive.png", "pos": Vector2(734, 144), "scale": 1.0, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -6), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "barrel_crate.png", "pos": Vector2(236, 134), "scale": 1.0, "col_size": Vector2(26, 14), "spr_off": Vector2(0, -5), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "barrel_crate.png", "pos": Vector2(506, 130), "scale": 1.0, "col_size": Vector2(26, 14), "spr_off": Vector2(0, -5), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "barrel_crate.png", "pos": Vector2(464, 232), "scale": 1.0, "col_size": Vector2(26, 14), "spr_off": Vector2(0, -5), "col_off": Vector2(0, 0)},
		{"path": VILLAGE_ASSET_DIR + "hay_bale.png", "pos": Vector2(116, 366), "scale": 1.05, "col_size": Vector2(20, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "hay_bale.png", "pos": Vector2(234, 384), "scale": 1.05, "col_size": Vector2(20, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "water_trough.png", "pos": Vector2(114, 444), "scale": 1.05, "col_size": Vector2(28, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "campfire.png", "pos": Vector2(612, 336), "scale": 1.05, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -4), "col_off": Vector2(0, 0)},
		# Pohon Hijau + Pohon Birch Daun Emas (Perimeter & Aksentuasi Desa)
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(52, 68), "scale": 0.125, "col_size": Vector2(22, 16), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "tree_autumn.png", "pos": Vector2(106, 74), "scale": 1.05, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -20), "col_off": Vector2(0, 2)},
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(256, 62), "scale": 0.125, "col_size": Vector2(20, 16), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "tree_autumn.png", "pos": Vector2(314, 72), "scale": 1.0, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -20), "col_off": Vector2(0, 2)},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(544, 52), "scale": 0.12, "col_size": Vector2(22, 16), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		{"path": "res://assets/sprites/custom/environment/tree_pine.png", "pos": Vector2(726, 60), "scale": 0.12, "col_size": Vector2(20, 16), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "tree_autumn.png", "pos": Vector2(52, 148), "scale": 1.02, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -20), "col_off": Vector2(0, 2)},
		{"path": "res://assets/sprites/custom/environment/tree_apple.png", "pos": Vector2(268, 186), "scale": 0.155, "col_size": Vector2(18, 14), "spr_off": Vector2(0, -16), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "tree_autumn.png", "pos": Vector2(274, 384), "scale": 1.0, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -20), "col_off": Vector2(0, 2)},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(310, 466), "scale": 0.12, "col_size": Vector2(22, 16), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		{"path": VILLAGE_ASSET_DIR + "tree_autumn.png", "pos": Vector2(548, 336), "scale": 0.98, "col_size": Vector2(18, 12), "spr_off": Vector2(0, -20), "col_off": Vector2(0, 2)},
		{"path": "res://assets/sprites/custom/environment/tree_apple.png", "pos": Vector2(716, 326), "scale": 0.155, "col_size": Vector2(18, 14), "spr_off": Vector2(0, -16), "col_off": Vector2(0, -1)},
		{"path": "res://assets/sprites/custom/environment/tree_oak.png", "pos": Vector2(442, 462), "scale": 0.115, "col_size": Vector2(20, 14), "spr_off": Vector2(0, -18), "col_off": Vector2(0, -1)},
		# Semak, Batu Berlumut, Batang Tumbang, & Tunggul
		{"path": "res://assets/sprites/custom/environment/bush.png", "pos": Vector2(256, 232), "scale": 0.11, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -5), "col_off": Vector2(0, -3)},
		{"path": "res://assets/sprites/custom/environment/bush.png", "pos": Vector2(546, 234), "scale": 0.11, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -5), "col_off": Vector2(0, -3)},
		{"path": "res://assets/sprites/custom/environment/rock_mossy.png", "pos": Vector2(316, 98), "scale": 0.12, "col_size": Vector2(20, 14), "spr_off": Vector2(0, -6), "col_off": Vector2(0, -4)},
		{"path": "res://assets/sprites/custom/environment/fallen_log.png", "pos": Vector2(218, 56), "scale": 0.13, "col_size": Vector2(28, 14), "spr_off": Vector2(0, -4), "col_off": Vector2(0, -2)},
		{"path": "res://assets/sprites/custom/environment/stump.png", "pos": Vector2(138, 66), "scale": 0.11, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -5), "col_off": Vector2(0, -3)},
		{"path": "res://assets/sprites/custom/environment/stump.png", "pos": Vector2(692, 300), "scale": 0.11, "col_size": Vector2(16, 12), "spr_off": Vector2(0, -5), "col_off": Vector2(0, -3)},
	]
	for p in village_props:
		WorldPropHelper.spawn_solid_prop(
			ysort_entities,
			p["path"],
			p["pos"],
			float(p["scale"]),
			p["col_size"],
			p["spr_off"],
			p.get("col_off", Vector2.ZERO)
		)

	# 4. Pagar Kebun Bersama (Timur Laut) & Pagar Padang Ternak (Barat Daya)
	_build_village_fences()

	# 5. Dekorasi Lantai Walkable (Tikar Piknik, Dermaga Kayu, Perahu, Bunga, Jamur, & Alang-alang Sungai)
	_spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "picnic_blanket.png", Vector2(304, 354), 1.05, -4)
	_spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "wooden_dock.png", Vector2(604, 386), 1.1, -3)
	_rowboat_sprite = _spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "rowboat.png", Vector2(656, 404), 1.05, -3)

	var flowers := [
		Vector2(298, 212), Vector2(462, 168), Vector2(548, 170),
		Vector2(270, 316), Vector2(332, 382), Vector2(478, 326),
		Vector2(104, 294), Vector2(696, 232), Vector2(420, 412),
	]
	for fpos in flowers:
		_spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "flower_patch.png", fpos, 1.0, -4)

	var mushrooms := [
		Vector2(84, 96), Vector2(282, 74), Vector2(734, 94),
		Vector2(48, 276), Vector2(334, 444), Vector2(732, 344),
	]
	for mpos in mushrooms:
		_spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "red_mushroom.png", mpos, 1.0, -4)

	var reeds := [
		Vector2(476, 424), Vector2(526, 456), Vector2(698, 448),
		Vector2(734, 404), Vector2(552, 396),
	]
	for rpos in reeds:
		_spawn_ground_decor_sprite(VILLAGE_ASSET_DIR + "cattails.png", rpos, 1.0, -2)

	# 6. Pembatas Air Sungai Tenggara (mencegah berjalan ke air, dermaga tetap bisa dipijak!)
	WorldPropHelper.add_blocking_zone(self, Rect2(464, 396, 126, 116), "RiverBlockWest")
	WorldPropHelper.add_blocking_zone(self, Rect2(590, 404, 28, 108), "RiverBlockUnderDock")
	WorldPropHelper.add_blocking_zone(self, Rect2(618, 384, 150, 128), "RiverBlockEast")

	# 7. NPC Utama Desa (Pak Budi di depan Toko Biru, Tetua Sari di depan Pondok Jerami) + Balon Obrolan (V-004)
	var pak_budi := WorldPropHelper.spawn_solid_npc(
		ysort_entities,
		"Pak Budi",
		"res://assets/sprites/custom/npcs/merchant_pak_budi.png",
		Vector2(486, 244),
		0.105
	)
	VillageNPCScript.attach_ambient_bubble(
		pak_budi,
		{
			"morning": ["Bibit segar baru tiba!", "Pagi! Mau belanja?"],
			"day": ["Stok ramuan lengkap!", "Jual panen di sini~"],
			"evening": ["Senja indah di alun-alun!", "Sebelum tutup, mampir yuk!"],
			"night": ["Lampu toko tetap nyala~", "Hati-hati kalau ke hutan!"],
			"default": ["Mampir ke Toko Desa!"],
		},
		-46.0,
		11
	)
	var tetua_sari := WorldPropHelper.spawn_solid_npc(
		ysort_entities,
		"Tetua Sari",
		"res://assets/sprites/custom/npcs/elder_tetua_sari.png",
		Vector2(432, 152),
		0.105
	)
	VillageNPCScript.attach_ambient_bubble(
		tetua_sari,
		{
			"morning": ["Udara pagi Greenvale sejuk~", "Semoga harimu berkah."],
			"day": ["Desa terasa makin ramai!", "Air mancur membawa damai."],
			"evening": ["Lentera desa segera menyala.", "Jangan lupa istirahat ya."],
			"night": ["Kunang-kunang bermunculan~", "Malam tenang di Greenvale."],
			"default": ["Selamat datang, petualang."],
		},
		-46.0,
		23
	)


func _build_village_fences() -> void:
	# Pagar Kebun Bersama (x: 564..716, y: 82..190) dengan gerbang masuk lebar di selatan (x: 616..664)
	for fx in [576, 600, 624, 648, 672, 696]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_h.png", Vector2(fx, 82), 1.0, Vector2(24, 10), Vector2(0, -4), Vector2(0, -1))
	for fx in [576, 600, 676, 700]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_h.png", Vector2(fx, 190), 1.0, Vector2(24, 10), Vector2(0, -4), Vector2(0, -1))
	for fy in [98, 122, 146, 170]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_v.png", Vector2(564, fy), 1.0, Vector2(10, 24), Vector2(0, -4), Vector2(0, -4))
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_v.png", Vector2(714, fy), 1.0, Vector2(10, 24), Vector2(0, -4), Vector2(0, -4))

	# Pagar Padang Ternak Barat Daya (rapi di sisi kiri, kanan, dan sebagian depan, gerbang terbuka lebar)
	for fx in [48, 72, 96, 120]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_h.png", Vector2(fx, 332), 1.0, Vector2(24, 10), Vector2(0, -4), Vector2(0, -1))
	for fy in [366, 390, 414, 438, 462]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_v.png", Vector2(256, fy), 1.0, Vector2(10, 24), Vector2(0, -4), Vector2(0, -4))
	for fx in [48, 72, 96, 120, 144, 168, 192, 216, 240]:
		WorldPropHelper.spawn_solid_prop(ysort_entities, VILLAGE_ASSET_DIR + "fence_h.png", Vector2(fx, 480), 1.0, Vector2(24, 10), Vector2(0, -4), Vector2(0, -1))


func _spawn_farm_animals() -> void:
	# Bersihkan hewan ternak lama sebelum menyinkronkan dengan daftar ternak dunia (Co-op/Offline)
	for old_n in _pasture_animal_nodes:
		if is_instance_valid(old_n):
			old_n.queue_free()
	_pasture_animal_nodes.clear()

	var pasture_chickens := Rect2(104, 386, 124, 44)
	var pasture_large := Rect2(54, 392, 186, 74)
	var plaza_roam := Rect2(276, 260, 62, 46)

	# 1 ayam desa ceria di dekat alun-alun (atmosfer desa hidup)
	var plaza_ch := FarmAnimalScript.spawn_animal(ysort_entities, "chicken", Vector2(308, 282), plaza_roam, 99)
	_pasture_animal_nodes.append(plaza_ch)
	InteractableZoneScript.create_zone(
		plaza_ch,
		Vector2.ZERO,
		19.0,
		plaza_ch.get_pet_prompt(),
		func():
			var p_pos := player.global_position if player != null else plaza_ch.global_position
			plaza_ch.pet_animal(p_pos),
		Vector2(0, -18.0)
	)

	var owned_animals := GameState.get_animals_view()
	var spawn_slots := [
		Vector2(142, 404), Vector2(82, 414), Vector2(182, 444), Vector2(226, 430),
		Vector2(154, 456), Vector2(114, 426), Vector2(204, 402), Vector2(76, 452),
		Vector2(168, 414), Vector2(230, 458), Vector2(126, 460), Vector2(96, 396),
	]

	if owned_animals.is_empty():
		# Jika dunia online belum punya ternak, tampilkan 2 ternak contoh di padang agar tetap hangat
		var demo_defs := [
			{"species": "cow", "pos": Vector2(86, 420), "prompt_y": -26.0},
			{"species": "sheep", "pos": Vector2(216, 436), "prompt_y": -23.0},
		]
		for i in range(demo_defs.size()):
			var d: Dictionary = demo_defs[i]
			var a := FarmAnimalScript.spawn_animal(ysort_entities, str(d["species"]), d["pos"], pasture_large, i + 1)
			_pasture_animal_nodes.append(a)
			InteractableZoneScript.create_zone(
				a,
				Vector2.ZERO,
				19.0,
				a.get_pet_prompt(),
				func():
					var p_pos := player.global_position if player != null else a.global_position
					a.pet_animal(p_pos),
				Vector2(0, float(d["prompt_y"]))
			)
		return

	for i in range(owned_animals.size()):
		var entry: Dictionary = owned_animals[i]
		var sp := str(entry.get("species", "chicken"))
		var slot_pos: Vector2 = spawn_slots[i % spawn_slots.size()]
		var area_r := pasture_chickens if sp == "chicken" else pasture_large
		var prompt_y := -18.0 if sp == "chicken" else (-26.0 if sp == "cow" else -23.0)

		var animal := FarmAnimalScript.new()
		animal.species = sp
		animal.custom_name = str(entry.get("name", ""))
		animal.animal_id = str(entry.get("id", ""))
		animal.has_ready_product = bool(entry.get("can_collect", false))
		animal.position = slot_pos
		animal.wander_rect = area_r
		animal._rng.seed = int(Time.get_ticks_usec()) + (i + 1) * 9973
		ysort_entities.add_child(animal)
		_pasture_animal_nodes.append(animal)

		var animal_ref := animal
		InteractableZoneScript.create_zone(
			animal_ref,
			Vector2.ZERO,
			20.0,
			animal_ref.get_pet_prompt(),
			func():
				var p_pos := player.global_position if player != null else animal_ref.global_position
				animal_ref.pet_animal(p_pos)
				if animal_ref.has_ready_product:
					_on_open_barn(),
			Vector2(0, prompt_y),
			func() -> String:
				if animal_ref.has_ready_product:
					return "Panen %s ★" % animal_ref.display_name
				return animal_ref.get_pet_prompt()
		)


func _on_animals_changed() -> void:
	if is_inside_tree():
		_spawn_farm_animals()


func _on_housing_changed() -> void:
	if is_inside_tree():
		_refresh_farm_sign_and_expansion()


func _spawn_dynamic_villagers() -> void:
	# V-004: 3 warga desa baru dengan patroli santai, balon obrolan, & dialog siang/malam
	var villager_defs := [
		{
			"name": "Bima",
			"role": "Penjaga Kebun",
			"texture": "res://assets/sprites/custom/npcs/bima_gardener.png",
			"pos": Vector2(636, 206),
			"wander_rect": Rect2(604, 198, 68, 34),
			"scale": 0.90,
			"speed": 15.0,
			"ambient_lines": {
				"morning": ["Saatnya siram kebun!", "Lebah pagi rajin sekali~"],
				"day": ["Tanaman tumbuh subur!", "Tanah hari ini gembur~"],
				"evening": ["Sore gini enak cek panen.", "Angin kebun sejuk sekali."],
				"night": ["Tanaman tetap tumbuh malam ini!", "Hati-hati gelap di kebun~"],
				"default": ["Kebun Bersama makin hijau!"],
			},
			"dialogue_lines": {
				"morning": [
					"Pagi, petualang! Aku Bima, penjaga kebun. Bibit yang kalian tanam dan siram di petak berpagar akan terus tumbuh bahkan saat kalian offline!",
					"Lebah-lebah di dekat pagar membantu penyerbukan supaya panen lobak dan gandum makin subur."
				],
				"day": [
					"Siang terik begini cocok banget memanen hasil kebun lalu menjualnya ke Pak Budi untuk mengisi Kas Rumah Bersama!",
					"Kalau butuh bibit baru, Toko Pak Budi tepat di sebelah barat daya gerbang kebun ini."
				],
				"evening": [
					"Sore yang hangat! Pastikan semua petak sudah disiram 1x sebelum berangkat ke hutan atau dungeon."
				],
				"night": [
					"Malam sudah turun, tapi jangan khawatir—tanaman di Kebun Bersama tetap tumbuh mengikuti waktu dunia. Istirahatlah kalau lelah!"
				],
				"default": [
					"Halo! Aku Bima. Rawat Kebun Bersama di balik pagar kayu ini bersama rekanmu ya!"
				],
			},
		},
		{
			"name": "Rina",
			"role": "Perawat Ternak",
			"texture": "res://assets/sprites/custom/npcs/rina_rancher.png",
			"pos": Vector2(214, 308),
			"wander_rect": Rect2(186, 294, 58, 24),
			"scale": 0.90,
			"speed": 16.0,
			"ambient_lines": {
				"morning": ["Ayam-ayam bangun pagi!", "Waktunya isi jerami~"],
				"day": ["Sapi & domba sehat semua!", "Coba elus mereka pakai [E]~"],
				"evening": ["Sore-sore ternak makin tenang.", "Si ayam nakal ke alun-alun lagi!"],
				"night": ["Sst, ternak sudah mengantuk~", "Lampu jalan bikin kandang aman."],
				"default": ["Hewan di sini ramah semua!"],
			},
			"dialogue_lines": {
				"morning": [
					"Selamat pagi! Aku Rina, perawat ternak Greenvale. Coba dekati ayam, sapi, atau domba lalu tekan [E] untuk mengelus mereka!"
				],
				"day": [
					"Lihat deh, satu ayam kami suka banget jalan-jalan dekat alun-alun batu. Warga malah senang melihatnya!",
					"Jerami emas dan bak air minum selalu kusiapkan supaya semua ternak di barat daya desa ini bahagia."
				],
				"evening": [
					"Matahari mulai condong ke barat. Kalau capek berpetualang, kamu bisa duduk santai di tikar piknik atau bangku alun-alun."
				],
				"night": [
					"Malam di dekat kandang selalu damai. Dengar suara kunang-kunang dan aliran sungai dari kejauhan?"
				],
				"default": [
					"Halo! Aku Rina. Jangan sungkan menyapa hewan ternak kami ya!"
				],
			},
		},
		{
			"name": "Kakek Darto",
			"role": "Pemancing Sungai",
			"texture": "res://assets/sprites/custom/npcs/kakek_darto.png",
			"pos": Vector2(582, 362),
			"wander_rect": Rect2(566, 352, 40, 20),
			"scale": 0.90,
			"speed": 12.0,
			"ambient_lines": {
				"morning": ["Air sungai pagi jernih~", "Perahu siap didayung!"],
				"day": ["Ikan suka main di dermaga.", "Silverlake di selatan lebih luas!"],
				"evening": ["Api unggun mulai hangat~", "Senja di tepi sungai terbaik!"],
				"night": ["Bintang memantul di sungai~", "Hangatkan diri di api unggun!"],
				"default": ["Suara sungai bikin tenang~"],
			},
			"dialogue_lines": {
				"morning": [
					"Ho ho, pagi anak muda! Aku Kakek Darto. Sungai kecil ini mengalir langsung menuju danau luas Silverlake di arah selatan."
				],
				"day": [
					"Kalau ingin memancing ikan perak sungguhan, ikuti jalan batu ke arah selatan sampai gerbang Silverlake!",
					"Dermaga kayu dan perahu ini sering jadi tempat favorit petualang melepas penat sambil menatap air."
				],
				"evening": [
					"Angin sore di tepi sungai terasa sejuk. Api unggun di sebelah tenda itu boleh kamu pakai untuk menghangatkan diri."
				],
				"night": [
					"Malam begini, duduk dekat api unggun sambil melihat kunang-kunang menari di atas sungai rasanya tak tergantikan."
				],
				"default": [
					"Ho ho! Nikmati ketenangan tepian sungai Greenvale, nak."
				],
			},
		},
	]
	for i in range(villager_defs.size()):
		var cfg: Dictionary = villager_defs[i]
		var npc := VillageNPCScript.spawn_villager(ysort_entities, cfg, i + 1)
		InteractableZoneScript.create_zone(
			npc,
			Vector2.ZERO,
			24.0,
			"Bicara %s" % npc.npc_name,
			func(): _on_talk_villager(npc),
			Vector2(0, -34)
		)


func _setup_village_ambience() -> void:
	# V-003: Atmosfer & animasi hidup 60+ FPS (asap, air mancur, lebah, kupu-kupu, api unggun, & cahaya malam)
	var ambience := VillageAmbienceScript.new()
	ambience.name = "VillageAmbienceController"
	ambience.map_size = Vector2(float(MAP_WIDTH), float(MAP_HEIGHT))
	ambience.chimney_points = [
		Vector2(194, 62),  # Cerobong Rumah Bersama
		Vector2(525, 162), # Cerobong Pondok Toko Pak Budi
	]
	ambience.fountain_pos = Vector2(384, 272)
	ambience.lamp_points = [
		Vector2(326, 198),
		Vector2(442, 198),
		Vector2(326, 306),
		Vector2(442, 306),
		Vector2(116, 228),
	]
	ambience.window_glow_points = [
		Vector2(196, 114), # Jendela Rumah Bersama
		Vector2(472, 110), # Jendela Pondok Tetua Sari
		Vector2(522, 210), # Jendela Pondok Toko Pak Budi
	]
	ambience.campfire_pos = Vector2(612, 334)
	ambience.bee_anchors = [
		Vector2(110, 118),
		Vector2(406, 112),
		Vector2(546, 94),
		Vector2(640, 128),
		Vector2(734, 138),
	]
	ambience.butterfly_anchors = [
		Vector2(298, 210),
		Vector2(462, 166),
		Vector2(332, 378),
		Vector2(548, 168),
		Vector2(480, 324),
	]
	ambience.river_rect = Rect2(472, 396, 276, 102)
	ambience.boat_node = _rowboat_sprite
	add_child(ambience)


func _setup_interactables() -> void:
	# Zona interaksi langsung [E] di desa utama
	InteractableZoneScript.create_zone(
		self,
		Vector2(176, 144),
		22.0,
		"Masuk Rumah",
		_on_enter_house,
		Vector2(0, -28)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(486, 244),
		24.0,
		"Toko Pak Budi",
		_on_open_shop,
		Vector2(0, -34),
		func() -> String:
			if GameState.get_pending_quest_count_for_npc("pak_budi") > 0:
				return "Toko Pak Budi (!)"
			return "Toko Pak Budi"
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(176, 366),
		30.0,
		"Kelola Kandang",
		_on_open_barn,
		Vector2(0, -34),
		func() -> String:
			var ready_n := GameState.get_total_ready_animal_products()
			if ready_n > 0:
				return "Kandang (%d siap!)" % ready_n
			return "Kelola Kandang"
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(432, 152),
		24.0,
		"Bicara Tetua Sari",
		_on_talk_tetua_sari,
		Vector2(0, -34),
		func() -> String:
			if GameState.get_pending_quest_count_for_npc("tetua_sari") > 0:
				return "Tetua Sari (!)"
			return "Bicara Tetua Sari"
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(332, 154),
		24.0,
		"Periksa Sumur",
		_on_inspect_well,
		Vector2(0, -30)
	)
	# V-005: Interaksi detail desa (Air Mancur Pemulih, Bangku, Tikar Piknik, Papan Arah, Kotak Surat, Api Unggun)
	InteractableZoneScript.create_zone(
		self,
		Vector2(384, 272),
		32.0,
		"Segarkan Diri",
		_on_use_fountain,
		Vector2(0, -32)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(422, 202),
		24.0,
		"Istirahat di Bangku",
		func(): _on_rest_spot(Vector2(422, 202), "Bangku Utara Alun-alun", "Kamu duduk sejenak di bangku kayu menikmati semilir angin alun-alun."),
		Vector2(0, -24)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(346, 336),
		24.0,
		"Istirahat di Bangku",
		func(): _on_rest_spot(Vector2(346, 336), "Bangku Selatan Alun-alun", "Gemericik air mancur di dekat bangku membuat lelahmu perlahan hilang."),
		Vector2(0, -24)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(304, 354),
		24.0,
		"Santai di Tikar",
		func(): _on_rest_spot(Vector2(304, 354), "Tikar Piknik Desa", "Piknik kecil di rumput hijau! Tubuh dan pikiran terasa lebih segar."),
		Vector2(0, -22)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(312, 246),
		24.0,
		"Baca Papan Arah",
		_on_read_signpost,
		Vector2(0, -28)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(576, 246),
		24.0,
		"Baca Papan Arah",
		_on_read_signpost,
		Vector2(0, -28)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(124, 148),
		22.0,
		"Cek Kotak Surat",
		_on_check_mailbox,
		Vector2(0, -26)
	)
	InteractableZoneScript.create_zone(
		self,
		Vector2(612, 336),
		26.0,
		"Hangatkan Diri",
		_on_warm_campfire,
		Vector2(0, -24)
	)


func _setup_portals() -> void:
	# 3 Gerbang wilayah di ujung jalan utama desa
	PortalGateScript.create_portal(
		self,
		Vector2(744, 272),
		Vector2(22, 42),
		"→ Hutan",
		"res://scenes/world/WhisperingForest.tscn",
		"whispering_forest",
		Vector2(54, 140),
		Color(0.45, 0.90, 0.52)
	)
	PortalGateScript.create_portal(
		self,
		Vector2(384, 488),
		Vector2(44, 18),
		"↓ Silverlake",
		"res://scenes/world/Silverlake.tscn",
		"silverlake",
		Vector2(240, 218),
		Color(0.38, 0.78, 1.0)
	)
	PortalGateScript.create_portal(
		self,
		Vector2(384, 24),
		Vector2(44, 18),
		"↑ Ironpeak",
		"res://scenes/world/Ironpeak.tscn",
		"ironpeak",
		Vector2(240, 214),
		Color(0.96, 0.72, 0.36)
	)


func _on_talk_villager(npc: VillageNPC) -> void:
	_close_any_open_modal()
	if player != null:
		npc.face_point(player.global_position)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(npc.get_speaker_title(), npc.get_next_dialogue())


func _on_talk_tetua_sari() -> void:
	_close_any_open_modal()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	if _quest_modal != null and _quest_modal.has_method("open_for_npc"):
		_quest_modal.open_for_npc("tetua_sari")
		return
	var phase := str(GameState.world_clock.get("phase", "day")).to_lower()
	var line := ""
	if phase == "night" and (_tetua_line_idx % 2 == 0):
		line = "Malam di Greenvale begitu damai, ya? Lampu alun-alun dan kunang-kunang selalu menemani warga. Jika lelah, segarkan diri di Air Mancur."
	elif phase == "evening" and (_tetua_line_idx % 2 == 0):
		line = "Langit sore mulai keemasan! Jangan lupa cek Kebun Bersama dan simpan barang berharga di Gudang Rumah Bersama."
	else:
		line = TETUA_SARI_LINES[_tetua_line_idx % TETUA_SARI_LINES.size()]
	_tetua_line_idx += 1
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue("Tetua Sari (Penjaga Desa)", line)


func _on_inspect_well() -> void:
	_close_any_open_modal()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("water")
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(
			"Sumur Desa Greenvale",
			"Air sumurnya jernih dan sejuk! Air dari sumur ini dipakai warga untuk menyiram Kebun Bersama."
		)


func _on_use_fountain() -> void:
	# V-005: Air Mancur Alun-alun memulihkan HP, MP, & Stamina penuh di desa
	_close_any_open_modal()
	var restored: Dictionary = GameState.restore_full_village_vitals()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("fountain_splash")
	var fx_pos := player.global_position + Vector2(0, -14) if player != null else Vector2(384, 258)
	MapVisualHelper.spawn_pixel_burst(ysort_entities, Vector2(384, 264), Color(0.55, 0.90, 1.0), 10)
	MapVisualHelper.spawn_pixel_burst(ysort_entities, fx_pos, Color(0.72, 0.98, 1.0), 6)
	MapVisualHelper.spawn_world_floating_text(
		ysort_entities,
		fx_pos - Vector2(0, 8),
		"HP/MP/STA Penuh! ✨",
		Color(0.66, 0.96, 1.0)
	)
	var gained_any := int(restored.get("hp", 0)) > 0 or int(restored.get("mp", 0)) > 0 or int(restored.get("stamina", 0)) > 0
	if hint_label != null:
		hint_label.text = (
			"Segar sekali! HP, MP, & Stamina pulih penuh di Air Mancur Alun-alun."
			if gained_any
			else "Air mancur sejuk! HP, MP, & Stamina kamu sudah penuh."
		)


func _on_rest_spot(spot_pos: Vector2, spot_title: String, msg: String) -> void:
	# V-005: Istirahat santai di bangku kayu atau tikar piknik
	_close_any_open_modal()
	GameState.restore_partial_village_vitals(20, 20.0, 40.0)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	var fx_pos := player.global_position + Vector2(0, -14) if player != null else spot_pos
	MapVisualHelper.spawn_pixel_burst(ysort_entities, fx_pos, Color(1.0, 0.92, 0.62), 6)
	MapVisualHelper.spawn_world_floating_text(ysort_entities, fx_pos - Vector2(0, 8), "Rileks~ ♪", Color(1.0, 0.94, 0.72))
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(spot_title, msg + "\n(+20 HP, +20 MP, +40 Stamina)")


func _on_warm_campfire() -> void:
	# V-005: Hangatkan diri di api unggun tepi sungai
	_close_any_open_modal()
	GameState.restore_partial_village_vitals(15, 28.0, 45.0)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	var fx_pos := Vector2(612, 326)
	MapVisualHelper.spawn_pixel_burst(ysort_entities, fx_pos, Color(1.0, 0.70, 0.30), 8)
	MapVisualHelper.spawn_world_floating_text(ysort_entities, fx_pos - Vector2(0, 10), "Hangat~ 🔥", Color(1.0, 0.82, 0.48))
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(
			"Api Unggun Perkemahan",
			"Cahaya api unggun di tepi sungai menghangatkan tubuhmu sebelum petualangan berikutnya.\n(+15 HP, +28 MP, +45 Stamina)"
		)


func _on_read_signpost() -> void:
	# V-005: Papan Penunjuk Arah Desa
	_close_any_open_modal()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue(
			"Papan Arah Greenvale Village",
			"↑ Utara: Tambang Ironpeak & Pondok Tetua Sari\n"
			+ "→ Timur: Kebun Bersama, Toko Pak Budi, & Whispering Forest (menuju Dungeon)\n"
			+ "↓ Selatan: Danau Silverlake & Tepian Sungai Desa\n"
			+ "← Barat: Rumah Bersama & Kandang Ternak"
		)


func _on_check_mailbox() -> void:
	# V-005: Kotak Surat Rumah Bersama — ringkasan status dunia & kebun
	_close_any_open_modal()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("cozy_rest")
	var world_name := str(GameState.active_world.get("name", "Greenvale (Mode Offline)"))
	var invite_code := str(GameState.active_world.get("invite_code", "-"))
	var day_num := int(GameState.world_clock.get("day", 1))
	var phase := str(GameState.world_clock.get("phase", "day"))
	var weather := str(GameState.world_clock.get("weather", "clear"))
	var p_gold := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
	var h_gold := GameState.get_household_gold()
	var partner_online := bool(GameState.partner_state.get("online", false))
	var partner_name := str(GameState.partner_state.get("name", "Belum bergabung"))
	var ready_plots := 0
	for plot_v in _farm_plots_by_coord.values():
		var plot: Node = plot_v
		if is_instance_valid(plot) and plot.has_method("get_prompt_text"):
			if "Panen" in str(plot.call("get_prompt_text")):
				ready_plots += 1
	var animal_count := GameState.get_animals_view().size()
	var ready_animals := GameState.get_total_ready_animal_products()
	var summary := (
		"Dunia: %s | Kode: %s\n"
		+ "Waktu: Hari %d (%s, cuaca: %s)\n"
		+ "Gold Pribadi: %dG | Kas Rumah: %dG\n"
		+ "Rumah Lv.%d (Kandang %d/%d, %d siap) | Kebun Lv.%d (%d siap)\n"
		+ "Rekan: %s (%s)"
	) % [
		world_name,
		invite_code,
		day_num,
		phase,
		weather,
		p_gold,
		h_gold,
		GameState.get_house_level(),
		animal_count,
		GameState.get_barn_capacity(),
		ready_animals,
		GameState.get_farm_level(),
		ready_plots,
		partner_name,
		"Online" if partner_online else "Offline",
	]
	if _dialogue_box != null and _dialogue_box.has_method("show_dialogue"):
		_dialogue_box.show_dialogue("Kotak Surat Rumah Bersama", summary)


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
	if _shop_modal.has_signal("open_quests_requested"):
		_shop_modal.open_quests_requested.connect(_on_open_quests_for_npc)

	_barn_modal = BarnModalScript.new()
	_barn_modal.visible = false
	hud.add_child(_barn_modal)

	_housing_modal = HousingUpgradeModalScript.new()
	_housing_modal.visible = false
	hud.add_child(_housing_modal)

	_quest_modal = QUEST_MODAL_SCENE.instantiate()
	_quest_modal.visible = false
	hud.add_child(_quest_modal)

	_dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	_dialogue_box.visible = false
	hud.add_child(_dialogue_box)

	var toast: Control = JOIN_TOAST_SCENE.instantiate()
	hud.add_child(toast)

	var touch: Control = TOUCH_CONTROLS_SCENE.instantiate()
	hud.add_child(touch)
	hud.move_child(touch, 0)
	if touch.has_signal("direction_changed") and player != null:
		touch.direction_changed.connect(func(d: Vector2): player.touch_direction = d)
	if touch.has_signal("interact_pressed"):
		touch.interact_pressed.connect(_trigger_map_interact)
	ActionCombatHUDScript.attach(self, hud, player, 6.0, touch)

	var bar := HBoxContainer.new()
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	bar.offset_top = -22.0
	bar.offset_bottom = -4.0
	bar.add_theme_constant_override("separation", 3)
	hud.add_child(bar)

	var buttons := [
		{"text": "Status", "cb": _on_open_status},
		{"text": "Tas", "cb": _on_open_inventory},
		{"text": "Toko", "cb": _on_open_shop},
		{"text": "Misi", "cb": _on_open_quests},
		{"text": "Kandang", "cb": _on_open_barn},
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


func _on_open_barn() -> void:
	var should_show := not _barn_modal.visible
	_close_any_open_modal()
	if should_show and _barn_modal.has_method("open_and_refresh"):
		_barn_modal.open_and_refresh()
	else:
		_barn_modal.visible = false


func _on_open_housing_upgrade() -> void:
	var should_show := not _housing_modal.visible
	_close_any_open_modal()
	if should_show and _housing_modal.has_method("open_and_refresh"):
		_housing_modal.open_and_refresh()
	else:
		_housing_modal.visible = false


func _on_open_quests() -> void:
	var should_show := not _quest_modal.visible
	_close_any_open_modal()
	if should_show and _quest_modal.has_method("open_for_npc"):
		_quest_modal.open_for_npc("")
	else:
		_quest_modal.visible = false


func _on_open_quests_for_npc(npc_key: String) -> void:
	_close_any_open_modal()
	if _quest_modal != null and _quest_modal.has_method("open_for_npc"):
		_quest_modal.open_for_npc(npc_key)


func _on_quests_updated(payload: Dictionary) -> void:
	var actor := str(payload.get("actor_name", ""))
	var self_name := str(GameState.self_character.get("name", ""))
	if actor.is_empty() or actor == self_name:
		return
	var act := str(payload.get("action", ""))
	var q_title := str(payload.get("title", "Misi"))
	if hint_label != null:
		if act == "started":
			hint_label.text = "%s menerima misi bersama: %s" % [actor, q_title]
		elif act == "completed":
			hint_label.text = "%s menyelesaikan misi '%s'! Cek Buku Misi & Lore." % [actor, q_title]
	if player != null and act == "completed":
		MapVisualHelper.spawn_world_floating_text(
			ysort_entities,
			player.global_position + Vector2(0, -24),
			"Misi Selesai! ★",
			Color(1.0, 0.88, 0.42)
		)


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
		hint_label.text = "WASD: Jalan | [E]: Aksi | [Spasi/Klik]: Serang | [Q/R/F]: Skill"
		return

	var code := str(GameState.active_world.get("invite_code", "-"))
	title_label.text = "Greenvale Village | Kode: %s" % code
	hint_label.text = "Menghubungkan ke server..."

	if player != null and player.has_method("apply_appearance_from_gamestate"):
		player.apply_appearance_from_gamestate()


func _on_player_moved_network_tick(pos: Vector2, facing: String, is_moving: bool) -> void:
	NetworkManager.send_player_move(pos, facing, is_moving)


func _sanitize_village_spawn(pos: Vector2) -> Vector2:
	# V-006: Cegah spawn lama/server jatuh ke dalam batas peta, sungai tenggara, atau tengah bangunan
	var p := Vector2(clampf(pos.x, 36.0, float(MAP_WIDTH - 36)), clampf(pos.y, 44.0, float(MAP_HEIGHT - 44)))
	var unsafe_rects: Array[Rect2] = [
		Rect2(128, 82, 96, 54),   # Rumah Bersama
		Rect2(428, 88, 60, 38),   # Pondok Tetua Sari
		Rect2(476, 188, 64, 38),  # Pondok Toko Pak Budi
		Rect2(44, 194, 56, 36),   # Gudang Kayu
		Rect2(138, 316, 76, 44),  # Kandang Ternak
		Rect2(460, 392, 308, 120),# Sungai Tenggara
	]
	for r in unsafe_rects:
		if r.has_point(p):
			return Vector2(176.0, 152.0)
	return p


func _on_world_joined(payload: Dictionary) -> void:
	var self_data: Dictionary = payload.get("self", {})
	if not self_data.is_empty() and player != null:
		var raw_pos := Vector2(
			float(self_data.get("x", player.global_position.x)),
			float(self_data.get("y", player.global_position.y))
		)
		player.global_position = _sanitize_village_spawn(raw_pos)
		if player.has_method("apply_appearance_from_gamestate"):
			player.apply_appearance_from_gamestate()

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
	# V-002: Jalan desa terstruktur + tanah kebun berpagar + Alun-alun Batu tengah + Sungai Desa tenggara
	var path_rects: Array = [
		Rect2(16, 256, 736, 32),   # Jalan utama barat-timur menuju Whispering Forest
		Rect2(368, 16, 32, 480),   # Jalan utama utara-selatan (Ironpeak <-> Alun-alun <-> Silverlake)
		Rect2(320, 208, 128, 128), # Dasar Alun-alun Batu tengah
		Rect2(160, 144, 32, 128),  # Jalan masuk pintu Rumah Bersama
		Rect2(384, 144, 80, 32),   # Jalan menuju Pondok Tetua Sari
		Rect2(448, 224, 64, 48),   # Pelataran Toko Pak Budi
		Rect2(576, 96, 128, 80),   # Area tanah Kebun Bersama (6x3)
		Rect2(624, 176, 32, 96),   # Gerbang selatan Kebun menuju jalan utama
		Rect2(160, 272, 32, 80),   # Jalan menuju pintu Kandang Ternak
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

	# Alun-alun Batu Cobblestone hangat di tengah desa (V-002)
	var plaza_border := ColorRect.new()
	plaza_border.position = Vector2(322, 210)
	plaza_border.size = Vector2(124, 124)
	plaza_border.color = Color(0.56, 0.39, 0.25, 0.92)
	plaza_border.z_index = -9
	ground_layer.add_child(plaza_border)

	var plaza_tex := TextureRect.new()
	plaza_tex.name = "CobblestonePlaza"
	plaza_tex.texture = COBBLESTONE_TEX
	plaza_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plaza_tex.stretch_mode = TextureRect.STRETCH_TILE
	plaza_tex.position = Vector2(326, 214)
	plaza_tex.size = Vector2(116, 116)
	plaza_tex.z_index = -8
	ground_layer.add_child(plaza_tex)

	# Sungai Desa organik di sudut tenggara dengan tepian autotile & riak air GPU (1 draw call)
	var river_rects: Array = [
		Rect2(592, 384, 176, 128),
		Rect2(512, 416, 256, 96),
		Rect2(464, 448, 304, 64),
	]
	MapVisualHelper.build_tilemap_water_mask(
		ground_layer,
		MAP_WIDTH,
		MAP_HEIGHT,
		river_rects,
		-7
	)

	var decor_spots: Array = [
		{"pos": Vector2(88, 174), "frame": 0},
		{"pos": Vector2(138, 224), "frame": 1},
		{"pos": Vector2(236, 198), "frame": 2},
		{"pos": Vector2(288, 134), "frame": 4},
		{"pos": Vector2(342, 108), "frame": 5},
		{"pos": Vector2(534, 140), "frame": 1},
		{"pos": Vector2(524, 298), "frame": 3},
		{"pos": Vector2(704, 216), "frame": 6},
		{"pos": Vector2(96, 382), "frame": 0},
		{"pos": Vector2(286, 424), "frame": 2},
		{"pos": Vector2(416, 376), "frame": 4},
		{"pos": Vector2(572, 356), "frame": 5},
		{"pos": Vector2(214, 92), "frame": 1},
		{"pos": Vector2(492, 68), "frame": 3},
		{"pos": Vector2(674, 64), "frame": 2},
	]
	MapVisualHelper.scatter_ground_decor(ground_layer, decor_spots, -6)


func _build_farm_grid() -> void:
	# 18 petak FarmPlot (6x3) awal + 6 petak ekspansi baris ke-4 yang terbuka di Kebun Lv.2+ (I-005)
	_farm_plots_by_coord.clear()
	var origin := Vector2(590, 104)
	var step_x := 20
	var step_y := 18

	for gy in range(3):
		for gx in range(6):
			_spawn_single_farm_plot(gx, gy, origin + Vector2(gx * step_x, gy * step_y))

	_refresh_farm_sign_and_expansion()

	if not GameState.farm_plots_snapshot.is_empty():
		_apply_farm_snapshot(GameState.farm_plots_snapshot)


func _spawn_single_farm_plot(gx: int, gy: int, plot_pos: Vector2) -> void:
	var key := "%d,%d" % [gx, gy]
	if _farm_plots_by_coord.has(key):
		return
	var plot: Area2D = FARM_PLOT_SCENE.instantiate()
	plot.grid_x = gx
	plot.grid_y = gy
	plot.position = plot_pos
	farm_layer.add_child(plot)
	_farm_plots_by_coord[key] = plot

	InteractableZoneScript.create_zone(
		self,
		plot_pos,
		12.0,
		"Kebun",
		func(): plot.interact(),
		Vector2(0, -14),
		func() -> String: return plot.get_prompt_text()
	)


func _refresh_farm_sign_and_expansion() -> void:
	var f_lvl := GameState.get_farm_level()
	var farm_sign := get_node_or_null("FarmSign") as Label
	if farm_sign != null:
		farm_sign.text = "Kebun Lv.%d (%d kap.)" % [f_lvl, GameState.get_farm_capacity()]

	var house_sign := get_node_or_null("YSortEntities/SharedHouse/HouseSign") as Label
	if house_sign != null:
		house_sign.text = "Rumah Lv.%d" % GameState.get_house_level()

	for locked_n in _locked_farm_row_nodes:
		if is_instance_valid(locked_n):
			locked_n.queue_free()
	_locked_farm_row_nodes.clear()

	var origin := Vector2(590, 104)
	var step_x := 20
	var step_y := 18
	if f_lvl >= 2:
		for gx in range(6):
			_spawn_single_farm_plot(gx, 3, origin + Vector2(gx * step_x, 3 * step_y))
		if not GameState.farm_plots_snapshot.is_empty():
			_apply_farm_snapshot(GameState.farm_plots_snapshot)
	else:
		# Tampilkan penanda halus 6 petak ekspansi yang bisa dibuka di Kebun Lv.2
		for gx in range(6):
			var lock_rect := ColorRect.new()
			lock_rect.position = origin + Vector2(gx * step_x - 7, 3 * step_y - 7)
			lock_rect.size = Vector2(14, 14)
			lock_rect.color = Color(0.28, 0.42, 0.22, 0.48)
			lock_rect.z_index = -3
			farm_layer.add_child(lock_rect)
			_locked_farm_row_nodes.append(lock_rect)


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
