extends Control

## Panel Status Karakter bergaya JRPG Pixel-Art Parchment & Kayu Hangat (T-007 + B-007 + I-007A).
## Menampilkan pratinjau langsung sprite karakter & senjata (bisa diputar 4 arah), status tempur & Magic,
## alokasi 5 atribut (STR/VIT/AGI/INT/LUK), serta kustomisasi warna rambut & pakaian (Online & Offline).

signal closed
signal character_updated(character_data: Dictionary)

const HAIR_PRESETS: Array[Dictionary] = [
	{"label": "Cokelat Tua", "hex": "#3b2f2f"},
	{"label": "Hitam", "hex": "#1e1e24"},
	{"label": "Emas", "hex": "#d9a441"},
	{"label": "Merah", "hex": "#a83232"},
	{"label": "Biru Langit", "hex": "#3a7bd5"},
]

const OUTFIT_PRESETS: Array[Dictionary] = [
	{"label": "Tunik Hijau", "id": "tunic_green", "color": Color("#2e7d32")},
	{"label": "Tunik Biru", "id": "tunic_blue", "color": Color("#1565c0")},
	{"label": "Tunik Merah", "id": "tunic_red", "color": Color("#c62828")},
	{"label": "Jubah Ungu", "id": "robe_purple", "color": Color("#6a1b9a")},
]

const WEAPON_DISPLAY_NAMES: Dictionary = {
	"wooden_sword": "Pedang Kayu",
	"iron_blade": "Pedang Besi",
	"forest_staff": "Tongkat Hutan",
	"ancient_relic_blade": "Pedang Relik",
}

const PREVIEW_FACINGS: Array[String] = ["down", "right", "up", "left"]

var _pending: Dictionary = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
var _selected_hair_idx: int = 0
var _selected_outfit_idx: int = 0
var _preview_facing_idx: int = 0
var _preview_bob_time: float = 0.0
var _fetching_server: bool = false
var _custom_feedback_text: String = ""

# Referensi UI dinamis
var _ribbon_title: Label = null
var _top_gold_label: Label = null
var _speech_label: Label = null
var _portrait_stage: _CharacterPortraitStage = null
var _name_plate_label: Label = null
var _exp_plate_label: Label = null
var _exp_bar_fill: ColorRect = null
var _household_gold_label: Label = null
var _weapon_plate_label: Label = null

var _hp_bar_label: Label = null
var _hp_bar_fill: ColorRect = null
var _mp_bar_label: Label = null
var _mp_bar_fill: ColorRect = null
var _derived_labels: Dictionary = {}
var _magic_req_label: Label = null

var _points_badge_label: Label = null
var _stat_labels: Dictionary = {}
var _stat_sub_buttons: Dictionary = {}
var _stat_add_buttons: Dictionary = {}
var _apply_stats_button: Button = null

var _hair_swatch_buttons: Array[Button] = []
var _outfit_swatch_buttons: Array[Button] = []
var _hair_name_label: Label = null
var _outfit_name_label: Label = null
var _save_custom_button: Button = null
var _close_button: Button = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_cozy_layout()
	visibility_changed.connect(_on_visibility_changed)
	GameState.action_stats_changed.connect(refresh_from_state)
	GameState.self_appearance_changed.connect(_on_external_appearance_changed)
	refresh_from_state()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_close_pressed()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _portrait_stage == null:
		return
	_preview_bob_time += delta * 2.8
	_portrait_stage.set_bob_offset(sin(_preview_bob_time) * 1.4)


func _build_cozy_layout() -> void:
	# 1. Backdrop gelap hangat agar bingkai perkamen menonjol
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.08, 0.05, 0.04, 0.64)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	# 2. Badge Gold Pribadi di kanan atas (seperti badge koin di referensi)
	var gold_plate := PanelContainer.new()
	gold_plate.name = "TopGoldPlate"
	gold_plate.position = Vector2(368, 4)
	gold_plate.size = Vector2(98, 16)
	gold_plate.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_BG, CozyUiThemeHelper.COL_WOOD_LIGHT, 1, 1, 5, 1)
	)
	add_child(gold_plate)

	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 4)
	gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_plate.add_child(gold_row)

	var coin_dot := Label.new()
	coin_dot.text = "●"
	coin_dot.add_theme_font_size_override("font_size", 7)
	coin_dot.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	gold_row.add_child(coin_dot)

	_top_gold_label = Label.new()
	_top_gold_label.text = "0 G"
	_top_gold_label.add_theme_font_size_override("font_size", 7)
	_top_gold_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	gold_row.add_child(_top_gold_label)

	# 3. Bingkai Utama Perkamen + Kayu Berukir (444 x 222 px di tengah 480x270)
	var frame := CozyUiThemeHelper.create_parchment_frame(self, Vector2(18, 20), Vector2(444, 222))

	# 4. Pita Judul Atas tumpang tindih di sisi atas bingkai
	var ribbon := CozyUiThemeHelper.create_top_ribbon(self, 240.0, 7.0, 194.0, "Status Karakter  Lv.1")
	_ribbon_title = ribbon["label"] as Label

	# 5. Area Konten 2 Kolom di dalam bingkai perkamen
	var content_row := HBoxContainer.new()
	content_row.name = "ContentColumns"
	content_row.position = Vector2(10, 12)
	content_row.size = Vector2(424, 202)
	content_row.add_theme_constant_override("separation", 8)
	frame.add_child(content_row)

	_build_left_showcase_column(content_row)
	_build_right_cards_column(content_row)

	# 6. Tombol Keluar terakota mengambang di bawah tengah bingkai (seperti "Exit" di referensi)
	_close_button = Button.new()
	_close_button.name = "ExitButton"
	_close_button.text = "Keluar"
	_close_button.position = Vector2(202, 246)
	_close_button.size = Vector2(76, 18)
	CozyUiThemeHelper.style_terracotta_button(_close_button, 8)
	_close_button.pressed.connect(_on_close_pressed)
	add_child(_close_button)


func _build_left_showcase_column(parent_row: HBoxContainer) -> void:
	var left_col := VBoxContainer.new()
	left_col.name = "LeftShowcase"
	left_col.custom_minimum_size = Vector2(130, 202)
	left_col.add_theme_constant_override("separation", 4)
	parent_row.add_child(left_col)

	# Balon dialog krem di atas potret
	var bubble := CozyUiThemeHelper.create_speech_bubble(left_col, Vector2(130, 28))
	_speech_label = bubble["label"] as Label
	_speech_label.text = "Siap berpetualang!\nAtur stat & gayamu."

	# Bingkai Potret Karakter Hidup (latar kabin kayu hangat + sprite player 3x + senjata)
	var portrait_frame := Panel.new()
	portrait_frame.name = "PortraitFrame"
	portrait_frame.custom_minimum_size = Vector2(130, 98)
	portrait_frame.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#362621"), CozyUiThemeHelper.COL_WOOD_DARK, 2, 1, 0, 0)
	)
	left_col.add_child(portrait_frame)

	_portrait_stage = _CharacterPortraitStage.new()
	_portrait_stage.position = Vector2(2, 2)
	_portrait_stage.size = Vector2(126, 94)
	_portrait_stage.clip_contents = true
	portrait_frame.add_child(_portrait_stage)

	# Plat 1: Nama Karakter + Level + Bar EXP
	var plate_name := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(130, 32))
	var p1_vbox := VBoxContainer.new()
	p1_vbox.add_theme_constant_override("separation", 2)
	plate_name.add_child(p1_vbox)

	_name_plate_label = Label.new()
	_name_plate_label.text = "Petualang  •  Lv.1"
	_name_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_plate_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_plate_label.add_theme_font_size_override("font_size", 7)
	_name_plate_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	p1_vbox.add_child(_name_plate_label)

	var exp_bg := ColorRect.new()
	exp_bg.custom_minimum_size = Vector2(118, 9)
	exp_bg.color = Color("#2b262d")
	p1_vbox.add_child(exp_bg)

	_exp_bar_fill = ColorRect.new()
	_exp_bar_fill.position = Vector2(1, 1)
	_exp_bar_fill.size = Vector2(0, 7)
	_exp_bar_fill.color = Color("#d99b38")
	exp_bg.add_child(_exp_bar_fill)

	_exp_plate_label = Label.new()
	_exp_plate_label.text = "EXP 0 / 100"
	_exp_plate_label.position = Vector2(0, -1)
	_exp_plate_label.size = Vector2(118, 10)
	_exp_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_exp_plate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exp_plate_label.add_theme_font_size_override("font_size", 6)
	_exp_plate_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	exp_bg.add_child(_exp_plate_label)

	# Plat 2: Kas Rumah & Senjata Aktif
	var plate_funds := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(130, 32))
	var p2_vbox := VBoxContainer.new()
	p2_vbox.add_theme_constant_override("separation", 1)
	plate_funds.add_child(p2_vbox)

	_household_gold_label = Label.new()
	_household_gold_label.text = "Kas Rumah: 0 G"
	_household_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_household_gold_label.add_theme_font_size_override("font_size", 7)
	_household_gold_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	p2_vbox.add_child(_household_gold_label)

	_weapon_plate_label = Label.new()
	_weapon_plate_label.text = "Senjata: Pedang Kayu"
	_weapon_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weapon_plate_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_weapon_plate_label.add_theme_font_size_override("font_size", 6)
	_weapon_plate_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_MUTED)
	p2_vbox.add_child(_weapon_plate_label)


func _build_right_cards_column(parent_row: HBoxContainer) -> void:
	var right_col := VBoxContainer.new()
	right_col.name = "RightCards"
	right_col.custom_minimum_size = Vector2(286, 202)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 4)
	parent_row.add_child(right_col)

	_build_combat_summary_card(right_col)
	_build_attributes_card(right_col)
	_build_customization_card(right_col)


func _build_combat_summary_card(parent_col: VBoxContainer) -> void:
	var card := CozyUiThemeHelper.create_framed_card(parent_col, Vector2.ZERO, Vector2(286, 52))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Baris 1: Bar HP & Bar MP berdampingan
	var bars_row := HBoxContainer.new()
	bars_row.add_theme_constant_override("separation", 6)
	vbox.add_child(bars_row)

	var hp_holder := _create_vital_bar(bars_row, Color("#3f9c4f"), "HP 170 / 170")
	_hp_bar_fill = hp_holder["fill"] as ColorRect
	_hp_bar_label = hp_holder["label"] as Label

	var mp_holder := _create_vital_bar(bars_row, Color("#3c7ad9"), "MP 74 / 74")
	_mp_bar_fill = mp_holder["fill"] as ColorRect
	_mp_bar_label = mp_holder["label"] as Label

	# Baris 2: 5 Pill Statistik Turunan (ATK, MATK, DEF, CRIT, MP/d)
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 3)
	vbox.add_child(stats_row)

	for spec in [
		{"key": "atk", "text": "ATK 22"},
		{"key": "matk", "text": "MATK 22"},
		{"key": "def", "text": "DEF 12"},
		{"key": "crit", "text": "CRIT 7.5%"},
		{"key": "mpregen", "text": "MP/d 6.2"},
	]:
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_stylebox_override(
			"panel",
			CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 2, 1)
		)
		stats_row.add_child(pill)

		var lbl := Label.new()
		lbl.text = spec["text"]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 6)
		lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
		pill.add_child(lbl)
		_derived_labels[spec["key"]] = lbl

	# Baris 3: Status Kunci Magic (INT >= 10)
	_magic_req_label = Label.new()
	_magic_req_label.text = "Magic: TERKUNCI — Butuh INT minimal 10"
	_magic_req_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_magic_req_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_magic_req_label.add_theme_font_size_override("font_size", 6)
	vbox.add_child(_magic_req_label)


func _create_vital_bar(parent: HBoxContainer, fill_color: Color, initial_text: String) -> Dictionary:
	var bg := Panel.new()
	bg.custom_minimum_size = Vector2(133, 13)
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#28242b"), CozyUiThemeHelper.COL_INK_DARK, 1, 1, 0, 0)
	)
	parent.add_child(bg)

	var fill := ColorRect.new()
	fill.position = Vector2(1, 1)
	fill.size = Vector2(131, 11)
	fill.color = fill_color
	bg.add_child(fill)

	var lbl := Label.new()
	lbl.text = initial_text
	lbl.position = Vector2(2, 0)
	lbl.size = Vector2(129, 13)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 6)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", CozyUiThemeHelper.COL_INK_DARK)
	lbl.add_theme_constant_override("outline_size", 1)
	bg.add_child(lbl)

	return {"fill": fill, "label": lbl}


func _build_attributes_card(parent_col: VBoxContainer) -> void:
	var card := CozyUiThemeHelper.create_framed_card(parent_col, Vector2.ZERO, Vector2(286, 84))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Header kartu: judul + badge Sisa Stat Points emas
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	vbox.add_child(header)

	var h_title := Label.new()
	h_title.text = "Alokasi 5 Atribut"
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.add_theme_font_size_override("font_size", 7)
	h_title.add_theme_color_override("font_color", CozyUiThemeHelper.COL_PARCHMENT_LIGHT)
	header.add_child(h_title)

	var pts_pill := PanelContainer.new()
	pts_pill.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_LIGHT, 1, 1, 5, 0)
	)
	header.add_child(pts_pill)

	_points_badge_label = Label.new()
	_points_badge_label.text = "Sisa Poin: 0"
	_points_badge_label.add_theme_font_size_override("font_size", 6)
	_points_badge_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	pts_pill.add_child(_points_badge_label)

	# Grid 2 kolom x 3 baris (STR, VIT, AGI, INT, LUK + tombol Terapkan di slot ke-6)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	vbox.add_child(grid)

	var stat_defs := [
		{"key": "str", "name": "STR"},
		{"key": "vit", "name": "VIT"},
		{"key": "agi", "name": "AGI"},
		{"key": "int_stat", "name": "INT"},
		{"key": "luk", "name": "LUK"},
	]

	for entry in stat_defs:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(134, 18)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override(
			"panel",
			CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 4, 1)
		)
		grid.add_child(cell)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		cell.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
		row.add_child(lbl)

		var btn_sub := Button.new()
		btn_sub.text = "-"
		btn_sub.custom_minimum_size = Vector2(18, 14)
		CozyUiThemeHelper.style_slate_button(btn_sub, 7)
		btn_sub.pressed.connect(_on_sub_stat.bind(entry["key"]))
		row.add_child(btn_sub)

		var btn_add := Button.new()
		btn_add.text = "+"
		btn_add.custom_minimum_size = Vector2(18, 14)
		CozyUiThemeHelper.style_terracotta_button(btn_add, 7)
		btn_add.pressed.connect(_on_add_stat.bind(entry["key"]))
		row.add_child(btn_add)

		_stat_labels[entry["key"]] = lbl
		_stat_sub_buttons[entry["key"]] = btn_sub
		_stat_add_buttons[entry["key"]] = btn_add

	# Slot ke-6: Tombol Terapkan Alokasi Stat terakota
	_apply_stats_button = Button.new()
	_apply_stats_button.text = "Terapkan Stat"
	_apply_stats_button.custom_minimum_size = Vector2(134, 18)
	_apply_stats_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CozyUiThemeHelper.style_terracotta_button(_apply_stats_button, 7)
	_apply_stats_button.pressed.connect(_on_apply_stats_pressed)
	grid.add_child(_apply_stats_button)


func _build_customization_card(parent_col: VBoxContainer) -> void:
	var card := CozyUiThemeHelper.create_framed_card(parent_col, Vector2.ZERO, Vector2(286, 58))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Header
	var header := HBoxContainer.new()
	vbox.add_child(header)

	var h_title := Label.new()
	h_title.text = "Kustomisasi Tampilan"
	h_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_title.add_theme_font_size_override("font_size", 7)
	h_title.add_theme_color_override("font_color", CozyUiThemeHelper.COL_PARCHMENT_LIGHT)
	header.add_child(h_title)

	var hint := Label.new()
	hint.text = "Klik warna • Pratinjau kiri"
	hint.add_theme_font_size_override("font_size", 6)
	hint.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_MUTED)
	header.add_child(hint)

	# Baris 1: Swatch Warna Rambut + Nama + Tombol Putar Karakter
	var hair_row := HBoxContainer.new()
	hair_row.add_theme_constant_override("separation", 4)
	vbox.add_child(hair_row)

	var hair_lbl := Label.new()
	hair_lbl.text = "Rambut"
	hair_lbl.custom_minimum_size = Vector2(36, 15)
	hair_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hair_lbl.add_theme_font_size_override("font_size", 7)
	hair_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	hair_row.add_child(hair_lbl)

	_hair_swatch_buttons.clear()
	for i in range(HAIR_PRESETS.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(15, 14)
		btn.tooltip_text = str(HAIR_PRESETS[i]["label"])
		CozyUiThemeHelper.style_swatch_button(btn, Color(HAIR_PRESETS[i]["hex"]), i == 0)
		btn.pressed.connect(_on_select_hair.bind(i))
		hair_row.add_child(btn)
		_hair_swatch_buttons.append(btn)

	_hair_name_label = Label.new()
	_hair_name_label.text = "Cokelat Tua"
	_hair_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hair_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hair_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hair_name_label.add_theme_font_size_override("font_size", 6)
	_hair_name_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	hair_row.add_child(_hair_name_label)

	var rotate_btn := Button.new()
	rotate_btn.text = "Putar"
	rotate_btn.custom_minimum_size = Vector2(54, 15)
	CozyUiThemeHelper.style_slate_button(rotate_btn, 6)
	rotate_btn.pressed.connect(_on_rotate_preview_pressed)
	hair_row.add_child(rotate_btn)

	# Baris 2: Swatch Warna Pakaian + Nama + Tombol Simpan Terakota
	var outfit_row := HBoxContainer.new()
	outfit_row.add_theme_constant_override("separation", 4)
	vbox.add_child(outfit_row)

	var outfit_lbl := Label.new()
	outfit_lbl.text = "Pakaian"
	outfit_lbl.custom_minimum_size = Vector2(36, 15)
	outfit_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	outfit_lbl.add_theme_font_size_override("font_size", 7)
	outfit_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	outfit_row.add_child(outfit_lbl)

	_outfit_swatch_buttons.clear()
	for i in range(OUTFIT_PRESETS.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(15, 14)
		btn.tooltip_text = str(OUTFIT_PRESETS[i]["label"])
		CozyUiThemeHelper.style_swatch_button(btn, OUTFIT_PRESETS[i]["color"], i == 0)
		btn.pressed.connect(_on_select_outfit.bind(i))
		outfit_row.add_child(btn)
		_outfit_swatch_buttons.append(btn)

	_outfit_name_label = Label.new()
	_outfit_name_label.text = "Tunik Hijau"
	_outfit_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outfit_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outfit_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_outfit_name_label.add_theme_font_size_override("font_size", 6)
	_outfit_name_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	outfit_row.add_child(_outfit_name_label)

	_save_custom_button = Button.new()
	_save_custom_button.text = "Simpan"
	_save_custom_button.custom_minimum_size = Vector2(54, 15)
	CozyUiThemeHelper.style_terracotta_button(_save_custom_button, 7)
	_save_custom_button.pressed.connect(_on_save_custom_pressed)
	outfit_row.add_child(_save_custom_button)


func _on_visibility_changed() -> void:
	if visible:
		_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
		_custom_feedback_text = ""
		_preview_facing_idx = 0
		_sync_selected_indices_from_state()
		refresh_from_state()
		refresh_from_server_if_online()


func _on_external_appearance_changed(_custom: Dictionary) -> void:
	if not visible:
		return
	_sync_selected_indices_from_state()
	_refresh_customization_ui()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func _is_online_mode() -> bool:
	return not _get_active_world_id().is_empty() and not GameState.jwt_token.is_empty()


func refresh_from_server_if_online() -> void:
	if _fetching_server or not _is_online_mode():
		return
	var world_id := _get_active_world_id()
	_fetching_server = true
	var res := await NetworkManager.get_character(world_id)
	_fetching_server = false
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.self_character.merge(res["data"], true)
		GameState.sync_action_stats_from_character()
		_sync_selected_indices_from_state()
		refresh_from_state()


func _sync_selected_indices_from_state() -> void:
	var custom := GameState.get_self_customization()
	var hair_hex: String = str(custom.get("hair_color", "#3b2f2f")).to_lower()
	var outfit_id: String = str(custom.get("outfit", "tunic_green"))
	for i in range(HAIR_PRESETS.size()):
		if str(HAIR_PRESETS[i]["hex"]).to_lower() == hair_hex:
			_selected_hair_idx = i
			break
	for i in range(OUTFIT_PRESETS.size()):
		if str(OUTFIT_PRESETS[i]["id"]) == outfit_id:
			_selected_outfit_idx = i
			break


func refresh_from_state() -> void:
	if not is_node_ready() or _ribbon_title == null:
		return
	GameState.ensure_self_character_defaults()
	var c: Dictionary = GameState.self_character
	var char_name: String = str(c.get("name", "Petualang"))
	var level: int = int(c.get("level", GameState.offline_level))
	var exp_val: int = int(c.get("exp", GameState.offline_exp))
	var exp_next: int = int(c.get("exp_to_next_level", GameState.exp_required_for_level(level)))
	var stat_pts: int = int(c.get("stat_points", 0))
	var pending_total: int = _get_pending_total()
	var remaining_pts := maxi(0, stat_pts - pending_total)

	# Header & badge gold atas
	_ribbon_title.text = "Status Karakter  Lv.%d" % level
	var personal_gold: int = int(c.get("personal_gold", GameState.offline_personal_gold)) if _is_online_mode() else GameState.offline_personal_gold
	var household_gold: int = int(GameState.active_world.get("household_gold", GameState.offline_household_gold)) if _is_online_mode() else GameState.offline_household_gold
	_top_gold_label.text = "%d G" % personal_gold

	# Plat kiri (Nama, EXP bar, Kas Rumah, Senjata)
	_name_plate_label.text = "%s  •  Lv.%d" % [char_name, level]
	if exp_next <= 0:
		_exp_plate_label.text = "EXP MAX"
		_exp_bar_fill.size.x = 116.0
	else:
		_exp_plate_label.text = "EXP %d / %d" % [exp_val, exp_next]
		var exp_ratio := clampf(float(exp_val) / float(maxi(1, exp_next)), 0.0, 1.0)
		_exp_bar_fill.size.x = round(116.0 * exp_ratio)

	_household_gold_label.text = "Kas Rumah: %d G" % household_gold
	var weapon_code := WeaponVisualHelper.normalize_player_weapon(GameState.get_equipped_weapon_code())
	var weapon_name := str(WEAPON_DISPLAY_NAMES.get(weapon_code, weapon_code.replace("_", " ").capitalize()))
	_weapon_plate_label.text = "Senjata: %s" % weapon_name

	# Balon dialog karakter
	if not _custom_feedback_text.is_empty():
		_speech_label.text = _custom_feedback_text
	elif remaining_pts > 0:
		_speech_label.text = "Ada %d Poin Stat!\nAyo perkuat dirimu." % remaining_pts
	elif pending_total > 0:
		_speech_label.text = "Klik 'Terapkan Stat'\nuntuk menyimpan!"
	else:
		_speech_label.text = "Siap berpetualang!\nCek stat & gayamu."

	# Kartu 1: Bar HP, Bar MP, Derived Stats, & Status Magic
	var max_hp := maxi(1, GameState.action_max_hp)
	var hp_ratio := clampf(float(GameState.action_hp) / float(max_hp), 0.0, 1.0)
	_hp_bar_fill.size.x = round(131.0 * hp_ratio)
	_hp_bar_label.text = "HP %d / %d" % [GameState.action_hp, max_hp]

	var cur_int: int = int(c.get("int_stat", 5))
	var preview_int: int = cur_int + int(_pending.get("int_stat", 0))
	var preview_max_mp: int = 30 + (level * 4) + (preview_int * 8)
	var max_mp := maxf(1.0, GameState.action_max_mp)
	var mp_ratio := clampf(GameState.action_mp / max_mp, 0.0, 1.0)
	_mp_bar_fill.size.x = round(131.0 * mp_ratio)
	var mp_txt := "MP %d / %d" % [int(round(GameState.action_mp)), int(round(max_mp))]
	if int(_pending.get("int_stat", 0)) > 0:
		mp_txt += " → %d" % preview_max_mp
	_mp_bar_label.text = mp_txt

	var derived: Dictionary = c.get("derived", {})
	var mp_regen_val: float = float(derived.get("mp_regen", GameState.action_mp_regen_rate))
	(_derived_labels["atk"] as Label).text = "ATK %d" % int(derived.get("physical_atk", 22))
	(_derived_labels["matk"] as Label).text = "MATK %d" % int(derived.get("magic_atk", 22))
	(_derived_labels["def"] as Label).text = "DEF %d" % int(derived.get("defense", 12))
	(_derived_labels["crit"] as Label).text = "CRIT %.1f%%" % (float(derived.get("crit_chance", 0.075)) * 100.0)
	(_derived_labels["mpregen"] as Label).text = "MP/d %.1f" % mp_regen_val

	var min_int := GameState.MAGIC_MIN_INT
	if cur_int >= min_int:
		_magic_req_label.text = "★ Magic TERBUKA (INT %d/%d — Fireball [R] & Heal [F] siap!)" % [cur_int, min_int]
		_magic_req_label.add_theme_color_override("font_color", Color("#6cf5df"))
	elif preview_int >= min_int:
		_magic_req_label.text = "★ Magic AKAN TERBUKA! (INT %d → %d / min.%d)" % [cur_int, preview_int, min_int]
		_magic_req_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	else:
		_magic_req_label.text = "Magic TERKUNCI — Butuh INT min.%d (saat ini %d/%d)" % [min_int, cur_int, min_int]
		_magic_req_label.add_theme_color_override("font_color", Color("#ff9c7a"))

	# Kartu 2: Alokasi 5 Atribut
	_points_badge_label.text = "Sisa Poin: %d" % remaining_pts
	_points_badge_label.add_theme_color_override(
		"font_color",
		CozyUiThemeHelper.COL_TEXT_GOLD if remaining_pts > 0 else CozyUiThemeHelper.COL_TEXT_MUTED
	)

	for key in _stat_labels.keys():
		var base_val: int = int(c.get(key, 5))
		var add_val: int = int(_pending.get(key, 0))
		var lbl: Label = _stat_labels[key]
		var short_name := str(key).replace("_stat", "").to_upper()
		var tag := " ★" if (key == "int_stat" and base_val + add_val >= min_int) else ""
		lbl.text = "%s %d%s%s" % [
			short_name,
			base_val,
			(" (+%d)" % add_val) if add_val > 0 else "",
			tag,
		]
		lbl.add_theme_color_override(
			"font_color",
			CozyUiThemeHelper.COL_TEXT_GOLD if add_val > 0 else CozyUiThemeHelper.COL_TEXT_CREAM
		)
		(_stat_sub_buttons[key] as Button).disabled = (add_val <= 0)
		(_stat_add_buttons[key] as Button).disabled = (remaining_pts <= 0)

	_apply_stats_button.disabled = (pending_total <= 0)
	_apply_stats_button.text = "Terapkan (+%d)" % pending_total if pending_total > 0 else "Terapkan Stat"

	# Kartu 3 & Potret Karakter Hidup
	_refresh_customization_ui()


func _refresh_customization_ui() -> void:
	var hair_preset: Dictionary = HAIR_PRESETS[clampi(_selected_hair_idx, 0, HAIR_PRESETS.size() - 1)]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[clampi(_selected_outfit_idx, 0, OUTFIT_PRESETS.size() - 1)]

	for i in range(_hair_swatch_buttons.size()):
		CozyUiThemeHelper.style_swatch_button(
			_hair_swatch_buttons[i],
			Color(HAIR_PRESETS[i]["hex"]),
			i == _selected_hair_idx
		)
	for i in range(_outfit_swatch_buttons.size()):
		CozyUiThemeHelper.style_swatch_button(
			_outfit_swatch_buttons[i],
			OUTFIT_PRESETS[i]["color"],
			i == _selected_outfit_idx
		)

	_hair_name_label.text = str(hair_preset["label"])
	_outfit_name_label.text = str(outfit_preset["label"])

	if _portrait_stage != null:
		var weapon_code := WeaponVisualHelper.normalize_player_weapon(GameState.get_equipped_weapon_code())
		var facing_str: String = PREVIEW_FACINGS[_preview_facing_idx % PREVIEW_FACINGS.size()]
		_portrait_stage.update_character_visual(
			outfit_preset["color"] as Color,
			Color(hair_preset["hex"]),
			weapon_code,
			facing_str
		)


func _get_pending_total() -> int:
	var total := 0
	for v in _pending.values():
		total += int(v)
	return total


func _on_add_stat(stat_key: String) -> void:
	GameState.ensure_self_character_defaults()
	var available: int = int(GameState.self_character.get("stat_points", 0))
	if _get_pending_total() >= available:
		_custom_feedback_text = "Poin kurang! Naik\nlevel dulu untuk +5."
		refresh_from_state()
		return
	_pending[stat_key] = int(_pending[stat_key]) + 1
	_custom_feedback_text = ""
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()


func _on_sub_stat(stat_key: String) -> void:
	if int(_pending.get(stat_key, 0)) <= 0:
		return
	_pending[stat_key] = int(_pending[stat_key]) - 1
	_custom_feedback_text = ""
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()


func _on_apply_stats_pressed() -> void:
	if _get_pending_total() <= 0:
		_custom_feedback_text = "Pilih minimal +1\nstat terlebih dahulu."
		refresh_from_state()
		return

	if not _is_online_mode():
		var local_res := GameState.allocate_offline_stats(_pending)
		if not bool(local_res.get("ok", false)):
			_custom_feedback_text = str(local_res.get("message", "Gagal ubah stat."))
			refresh_from_state()
			return
		_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
		_custom_feedback_text = "Stat diperbarui!\nKekuatan meningkat!"
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("heal")
		refresh_from_state()
		character_updated.emit(GameState.self_character)
		return

	var world_id := _get_active_world_id()
	_custom_feedback_text = "Menyimpan stat\nke server..."
	refresh_from_state()
	var res := await NetworkManager.allocate_stats(world_id, _pending)
	if not is_inside_tree():
		return
	if not res["ok"]:
		_custom_feedback_text = str(res["error_message"])
		refresh_from_state()
		return

	var data: Dictionary = res["data"]
	GameState.self_character["stat_points"] = int(data.get("stat_points_remaining", 0))
	var stats: Dictionary = data.get("stats", {})
	for k in stats.keys():
		GameState.self_character[k] = int(stats[k])
	var derived: Dictionary = data.get("derived", {})
	GameState.self_character["derived"] = derived
	GameState.self_character["max_hp"] = int(derived.get("max_hp", GameState.self_character.get("max_hp", 170)))
	GameState.sync_action_stats_from_character()

	_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
	_custom_feedback_text = "Stat berhasil\ndiperbarui!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("heal")
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_select_hair(idx: int) -> void:
	_selected_hair_idx = idx
	_custom_feedback_text = "Klik 'Simpan' agar\nrambut diterapkan!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_refresh_customization_ui()
	_speech_label.text = _custom_feedback_text


func _on_select_outfit(idx: int) -> void:
	_selected_outfit_idx = idx
	_custom_feedback_text = "Klik 'Simpan' agar\npakaian diterapkan!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_refresh_customization_ui()
	_speech_label.text = _custom_feedback_text


func _on_rotate_preview_pressed() -> void:
	_preview_facing_idx = (_preview_facing_idx + 1) % PREVIEW_FACINGS.size()
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_refresh_customization_ui()


func _on_save_custom_pressed() -> void:
	var hair_preset: Dictionary = HAIR_PRESETS[clampi(_selected_hair_idx, 0, HAIR_PRESETS.size() - 1)]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[clampi(_selected_outfit_idx, 0, OUTFIT_PRESETS.size() - 1)]
	var payload := {
		"gender": str(GameState.self_character.get("customization", {}).get("gender", "neutral")),
		"skin": str(GameState.self_character.get("customization", {}).get("skin", "warm_1")),
		"hair_style": str(GameState.self_character.get("customization", {}).get("hair_style", "short_1")),
		"hair_color": hair_preset["hex"],
		"outfit": outfit_preset["id"],
	}

	if not _is_online_mode():
		GameState.set_self_customization(payload)
		_custom_feedback_text = "Gaya baru disimpan!\nTerlihat keren!"
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("ui_click")
		refresh_from_state()
		character_updated.emit(GameState.self_character)
		return

	var world_id := _get_active_world_id()
	_custom_feedback_text = "Menyimpan tampilan\nke server..."
	refresh_from_state()
	var res := await NetworkManager.update_customization(world_id, payload)
	if not is_inside_tree():
		return
	if not res["ok"]:
		_custom_feedback_text = str(res["error_message"])
		refresh_from_state()
		return

	GameState.self_character.merge(res["data"], true)
	var saved_custom: Variant = res["data"].get("customization", payload)
	if typeof(saved_custom) == TYPE_DICTIONARY:
		GameState.set_self_customization(saved_custom as Dictionary)
	else:
		GameState.set_self_customization(payload)
	_custom_feedback_text = "Tersimpan & sinkron\nke rekan co-op!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_close_pressed() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	visible = false
	closed.emit()


class _CharacterPortraitStage extends Control:
	## Panggung potret karakter hidup berlatar ruangan kabin kayu hangat (mirip latar potret toko di referensi).
	var _hero_sprite: Sprite2D = null
	var _weapon_pivot: Node2D = null
	var _weapon_sprite: Sprite2D = null
	var _base_hero_y: float = 34.0
	var _facing: String = "down"

	func _ready() -> void:
		_hero_sprite = Sprite2D.new()
		_hero_sprite.name = "HeroPreview"
		_hero_sprite.hframes = 6
		_hero_sprite.vframes = 10
		_hero_sprite.frame = 0
		_hero_sprite.scale = Vector2(3.0, 3.0)
		_hero_sprite.position = Vector2(63.0, _base_hero_y)
		_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_hero_sprite)

		_weapon_pivot = Node2D.new()
		_weapon_pivot.name = "PreviewWeaponPivot"
		add_child(_weapon_pivot)

		_weapon_sprite = Sprite2D.new()
		_weapon_sprite.name = "PreviewWeaponSprite"
		_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_weapon_sprite.offset = Vector2(6.0, -5.0)
		_weapon_sprite.scale = Vector2(2.15, 2.15)
		_weapon_pivot.add_child(_weapon_sprite)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Dinding kabin kayu hangat
		draw_rect(Rect2(0, 0, w, h), Color("#463129"))
		for x in range(0, int(w), 14):
			draw_rect(Rect2(x, 0, 1, h - 22), Color("#37251f"))
		# Rak buku / ramuan mini di kiri atas (sentuhan cozy RPG)
		draw_rect(Rect2(8, 12, 28, 3), Color("#7a4d32"))
		draw_rect(Rect2(11, 6, 4, 6), Color("#48b878"))
		draw_rect(Rect2(17, 7, 4, 5), Color("#c84d4d"))
		draw_rect(Rect2(24, 5, 5, 7), Color("#598ed8"))
		# Jendela hangat di kanan atas
		draw_rect(Rect2(w - 36, 10, 26, 22), Color("#2c1810"))
		draw_rect(Rect2(w - 34, 12, 22, 18), Color("#d99a4e"))
		draw_rect(Rect2(w - 34, 12, 22, 8), Color("#f0c878"))
		draw_rect(Rect2(w - 24, 12, 2, 18), Color("#6f4226"))
		draw_rect(Rect2(w - 34, 20, 22, 2), Color("#6f4226"))
		# Lantai papan kayu di bagian bawah
		draw_rect(Rect2(0, h - 22, w, 2), Color("#2c1810"))
		draw_rect(Rect2(0, h - 20, w, 20), Color("#754b31"))
		draw_rect(Rect2(0, h - 13, w, 1), Color("#5c3823"))
		draw_rect(Rect2(0, h - 6, w, 1), Color("#5c3823"))
		# Bayangan kaki lembut di bawah karakter
		var pts := PackedVector2Array()
		for i in range(12):
			var a := float(i) * TAU / 12.0
			pts.append(Vector2(63.0 + cos(a) * 19.0, 84.0 + sin(a) * 5.5))
		draw_colored_polygon(pts, Color(0.08, 0.04, 0.03, 0.42))

	func update_character_visual(
		outfit_col: Color,
		hair_col: Color,
		weapon_code: String,
		facing_str: String
	) -> void:
		_facing = facing_str
		if _hero_sprite == null:
			return
		_hero_sprite.texture = CharacterAppearanceHelper.get_tinted_player_sheet(outfit_col, hair_col)
		_hero_sprite.hframes = 6
		_hero_sprite.vframes = 10
		match _facing:
			"right":
				_hero_sprite.frame = 6
				_hero_sprite.flip_h = false
			"left":
				_hero_sprite.frame = 6
				_hero_sprite.flip_h = true
			"up":
				_hero_sprite.frame = 12
				_hero_sprite.flip_h = false
			_:
				_hero_sprite.frame = 0
				_hero_sprite.flip_h = false

		if _weapon_sprite != null:
			_weapon_sprite.texture = WeaponVisualHelper.get_weapon_texture(weapon_code)
		_apply_weapon_pose(0.0)

	func set_bob_offset(bob_px: float) -> void:
		if _hero_sprite != null:
			_hero_sprite.position.y = _base_hero_y + bob_px
		_apply_weapon_pose(bob_px)

	func _apply_weapon_pose(bob_px: float) -> void:
		if _weapon_pivot == null or _hero_sprite == null:
			return
		var hand_y := 71.0 + bob_px
		match _facing:
			"right":
				_weapon_pivot.position = Vector2(76.5, hand_y)
				_weapon_pivot.scale = Vector2(1.0, 1.0)
				_weapon_pivot.rotation = 0.28
				if _weapon_pivot.get_index() < _hero_sprite.get_index():
					move_child(_weapon_pivot, _hero_sprite.get_index())
			"left":
				_weapon_pivot.position = Vector2(49.5, hand_y)
				_weapon_pivot.scale = Vector2(-1.0, 1.0)
				_weapon_pivot.rotation = -0.28
				if _weapon_pivot.get_index() < _hero_sprite.get_index():
					move_child(_weapon_pivot, _hero_sprite.get_index())
			"up":
				_weapon_pivot.position = Vector2(76.5, hand_y - 3.0)
				_weapon_pivot.scale = Vector2(1.0, 1.0)
				_weapon_pivot.rotation = -0.15
				if _weapon_pivot.get_index() > _hero_sprite.get_index():
					move_child(_weapon_pivot, _hero_sprite.get_index())
			_:
				_weapon_pivot.position = Vector2(76.5, hand_y + 1.5)
				_weapon_pivot.scale = Vector2(1.0, 1.0)
				_weapon_pivot.rotation = 1.12
				if _weapon_pivot.get_index() < _hero_sprite.get_index():
					move_child(_weapon_pivot, _hero_sprite.get_index())
