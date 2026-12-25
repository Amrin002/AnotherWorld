extends Control

## Buku Misi & Lore Bersama bergaya JRPG Pixel-Art Parchment & Kayu Hangat (Tiket I-004).
## Terhubung ke /api/v1/worlds/{world_id}/quests/catalog, /quests/start, /quests/complete
## dengan sinkronisasi Co-op WebSocket (quests_updated) dan fallback aman Mode Offline.

signal closed

const ELDER_SPRITE_PATH: String = "res://assets/sprites/custom/npcs/elder_tetua_sari.png"
const MERCHANT_SPRITE_PATH: String = "res://assets/sprites/custom/npcs/merchant_pak_budi.png"

var _top_status_label: Label = null
var _ribbon_title: Label = null
var _speech_label: Label = null
var _npc_stage: _QuestNpcPortraitStage = null
var _npc_name_label: Label = null
var _progress_plate_label: Label = null
var _left_action_btn: Button = null

var _all_tab_btn: Button = null
var _active_tab_btn: Button = null
var _lore_tab_btn: Button = null
var _source_badge_label: Label = null
var _cards_vbox: VBoxContainer = null
var _empty_label: Label = null
var _close_button: Button = null

var _active_tab: String = "all"  # "all" | "active" | "lore"
var _npc_filter: String = ""     # "" | "tetua_sari" | "pak_budi"
var _focused_npc: String = "tetua_sari"
var _quests: Array = []
var _data_source: String = "offline"
var _busy: bool = false
var _bob_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_cozy_layout()
	visibility_changed.connect(_on_visibility_changed)
	GameState.quests_updated.connect(_on_quests_synced)
	GameState.action_stats_changed.connect(_update_top_badge)
	_quests = GameState.get_quests_view()
	_update_left_npc_display("tetua_sari")
	_switch_tab("all")
	_update_top_badge()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_close_pressed()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _npc_stage == null:
		return
	_bob_time += delta * 2.2
	_npc_stage.set_bob_offset(sin(_bob_time) * 1.1)


func open_for_npc(npc_key: String = "") -> void:
	_npc_filter = npc_key
	if not npc_key.is_empty():
		_focused_npc = npc_key
		_active_tab = "all"
	visible = true
	_update_ribbon_and_left_button()
	_update_left_npc_display(_focused_npc)
	_set_default_npc_greeting(_focused_npc)
	_refresh_quests_from_server()


func _build_cozy_layout() -> void:
	# 1. Backdrop gelap hangat
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.08, 0.05, 0.04, 0.64)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	# 2. Badge Level & Gold di kanan atas
	var top_plate := PanelContainer.new()
	top_plate.name = "TopProgressPlate"
	top_plate.position = Vector2(344, 4)
	top_plate.size = Vector2(122, 16)
	top_plate.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_BG, CozyUiThemeHelper.COL_WOOD_LIGHT, 1, 1, 5, 1)
	)
	add_child(top_plate)

	_top_status_label = Label.new()
	_top_status_label.text = "Lv.1 • 150 G"
	_top_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_top_status_label.add_theme_font_size_override("font_size", 7)
	_top_status_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	top_plate.add_child(_top_status_label)

	# 3. Bingkai Perkamen & Kayu Berukir Utama (444 x 222 px)
	var frame := CozyUiThemeHelper.create_parchment_frame(self, Vector2(18, 20), Vector2(444, 222))

	# 4. Pita Judul Atas
	var ribbon := CozyUiThemeHelper.create_top_ribbon(self, 240.0, 7.0, 204.0, "Buku Misi & Lore")
	_ribbon_title = ribbon["label"] as Label

	# 5. Area Konten 2 Kolom
	var content_row := HBoxContainer.new()
	content_row.name = "ContentColumns"
	content_row.position = Vector2(10, 12)
	content_row.size = Vector2(424, 202)
	content_row.add_theme_constant_override("separation", 8)
	frame.add_child(content_row)

	_build_left_npc_column(content_row)
	_build_right_quests_column(content_row)

	# 6. Tombol Keluar terakota mengambang di bawah tengah bingkai
	_close_button = Button.new()
	_close_button.name = "ExitButton"
	_close_button.text = "Keluar"
	_close_button.position = Vector2(202, 246)
	_close_button.size = Vector2(76, 18)
	CozyUiThemeHelper.style_terracotta_button(_close_button, 8)
	_close_button.pressed.connect(_on_close_pressed)
	add_child(_close_button)


func _build_left_npc_column(parent_row: HBoxContainer) -> void:
	var left_col := VBoxContainer.new()
	left_col.name = "LeftNpcColumn"
	left_col.custom_minimum_size = Vector2(128, 202)
	left_col.add_theme_constant_override("separation", 3)
	parent_row.add_child(left_col)

	# Balon dialog NPC pemberi misi
	var bubble := CozyUiThemeHelper.create_speech_bubble(left_col, Vector2(128, 38))
	_speech_label = bubble["label"] as Label
	_speech_label.text = "Selamat datang, petualang!\nMari cek misi desamu."

	# Panggung Potret NPC (Tetua Sari / Pak Budi)
	var portrait_frame := Panel.new()
	portrait_frame.name = "NpcPortraitFrame"
	portrait_frame.custom_minimum_size = Vector2(128, 84)
	portrait_frame.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#2d2430"), CozyUiThemeHelper.COL_WOOD_DARK, 2, 1, 0, 0)
	)
	left_col.add_child(portrait_frame)

	_npc_stage = _QuestNpcPortraitStage.new()
	_npc_stage.position = Vector2(2, 2)
	_npc_stage.size = Vector2(124, 80)
	_npc_stage.clip_contents = true
	portrait_frame.add_child(_npc_stage)

	# Plat 1: Nama NPC
	var plate_name := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(128, 21))
	_npc_name_label = Label.new()
	_npc_name_label.text = "Tetua Sari"
	_npc_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_npc_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_npc_name_label.add_theme_font_size_override("font_size", 7)
	_npc_name_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	plate_name.add_child(_npc_name_label)

	# Plat 2: Progres Misi Dunia
	var plate_prog := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(128, 21))
	_progress_plate_label = Label.new()
	_progress_plate_label.text = "Selesai: 0/3 • Lore: 0"
	_progress_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_plate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_plate_label.add_theme_font_size_override("font_size", 6)
	_progress_plate_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	plate_prog.add_child(_progress_plate_label)

	# Tombol bawah kiri: Lihat Semua Misi / Segarkan
	_left_action_btn = Button.new()
	_left_action_btn.text = "Segarkan Misi"
	_left_action_btn.custom_minimum_size = Vector2(128, 20)
	CozyUiThemeHelper.style_slate_button(_left_action_btn, 7)
	_left_action_btn.pressed.connect(_on_left_action_pressed)
	left_col.add_child(_left_action_btn)


func _build_right_quests_column(parent_row: HBoxContainer) -> void:
	var right_col := VBoxContainer.new()
	right_col.name = "RightQuestsColumn"
	right_col.custom_minimum_size = Vector2(288, 202)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 4)
	parent_row.add_child(right_col)

	# Baris Tab Semua / Aktif / Lore + Badge Server/Offline
	var tab_row := HBoxContainer.new()
	tab_row.custom_minimum_size = Vector2(288, 18)
	tab_row.add_theme_constant_override("separation", 3)
	right_col.add_child(tab_row)

	_all_tab_btn = Button.new()
	_all_tab_btn.text = "Semua"
	_all_tab_btn.custom_minimum_size = Vector2(72, 18)
	_all_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_all_tab_btn.pressed.connect(_switch_tab.bind("all"))
	tab_row.add_child(_all_tab_btn)

	_active_tab_btn = Button.new()
	_active_tab_btn.text = "Aktif"
	_active_tab_btn.custom_minimum_size = Vector2(72, 18)
	_active_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_tab_btn.pressed.connect(_switch_tab.bind("active"))
	tab_row.add_child(_active_tab_btn)

	_lore_tab_btn = Button.new()
	_lore_tab_btn.text = "Lore"
	_lore_tab_btn.custom_minimum_size = Vector2(72, 18)
	_lore_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lore_tab_btn.pressed.connect(_switch_tab.bind("lore"))
	tab_row.add_child(_lore_tab_btn)

	var badge_box := PanelContainer.new()
	badge_box.custom_minimum_size = Vector2(54, 18)
	badge_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 3, 1)
	)
	tab_row.add_child(badge_box)

	_source_badge_label = Label.new()
	_source_badge_label.text = "Offline"
	_source_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_source_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_source_badge_label.add_theme_font_size_override("font_size", 6)
	_source_badge_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_MUTED)
	badge_box.add_child(_source_badge_label)

	# Scroll Container untuk Daftar Kartu Misi & Lore
	var scroll := ScrollContainer.new()
	scroll.name = "QuestsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(scroll)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.name = "QuestCardsList"
	_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(_cards_vbox)

	_empty_label = Label.new()
	_empty_label.visible = false
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.add_theme_font_size_override("font_size", 7)
	_empty_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_INK)
	_cards_vbox.add_child(_empty_label)


func _on_visibility_changed() -> void:
	if visible:
		_update_ribbon_and_left_button()
		_update_top_badge()
		_refresh_quests_from_server()


func _on_quests_synced(payload: Dictionary) -> void:
	_quests = GameState.get_quests_view()
	if not visible:
		return
	var act := str(payload.get("action", ""))
	var actor := str(payload.get("actor_name", ""))
	var self_name := str(GameState.self_character.get("name", ""))
	if not actor.is_empty() and actor != self_name:
		var q_title := str(payload.get("title", "Misi"))
		if act == "started":
			_set_speech("%s baru saja\nmenerima misi '%s'!" % [actor, q_title])
		elif act == "completed":
			_set_speech("%s menyelesaikan\n'%s'! Lore terbuka!" % [actor, q_title])
	_update_progress_plate()
	_rebuild_cards()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func _set_speech(msg: String) -> void:
	if _speech_label != null:
		_speech_label.text = msg


func _set_default_npc_greeting(npc_key: String) -> void:
	if npc_key == "pak_budi":
		_set_speech("Halo petualang! Ada\nmisi panen seru nih!")
	else:
		_set_speech("Prasasti Greenvale\nmenanti jawaban kalian.")


func _update_left_npc_display(npc_key: String) -> void:
	_focused_npc = npc_key if (npc_key == "pak_budi" or npc_key == "tetua_sari") else "tetua_sari"
	if _npc_stage != null:
		_npc_stage.set_npc(_focused_npc)
	if _npc_name_label != null:
		_npc_name_label.text = "Pedagang Pak Budi" if _focused_npc == "pak_budi" else "Tetua Sari"


func _update_ribbon_and_left_button() -> void:
	if _ribbon_title != null:
		if _npc_filter == "tetua_sari":
			_ribbon_title.text = "Misi — Tetua Sari"
		elif _npc_filter == "pak_budi":
			_ribbon_title.text = "Misi — Pak Budi"
		else:
			_ribbon_title.text = "Buku Misi & Lore"
	if _left_action_btn != null:
		if not _npc_filter.is_empty():
			_left_action_btn.text = "Lihat Semua Misi"
		else:
			_left_action_btn.text = "Segarkan Misi"


func _update_top_badge() -> void:
	if _top_status_label == null:
		return
	GameState.ensure_self_character_defaults()
	var lvl := int(GameState.self_character.get("level", GameState.offline_level))
	var gold := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
	_top_status_label.text = "Lv.%d • %d G" % [lvl, gold]


func _update_progress_plate() -> void:
	if _progress_plate_label == null:
		return
	var total := _quests.size()
	var done_count := 0
	for q_var in _quests:
		if typeof(q_var) == TYPE_DICTIONARY and str((q_var as Dictionary).get("status", "")) == "completed":
			done_count += 1
	_progress_plate_label.text = "Selesai: %d/%d • Lore: %d" % [done_count, total, done_count]
	if _source_badge_label != null:
		_source_badge_label.text = "Server" if _data_source == "server" else "Offline"
		_source_badge_label.add_theme_color_override(
			"font_color",
			Color("#7ef2b8") if _data_source == "server" else CozyUiThemeHelper.COL_TEXT_MUTED
		)


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	CozyUiThemeHelper.style_slate_button(_all_tab_btn, 7)
	CozyUiThemeHelper.style_slate_button(_active_tab_btn, 7)
	CozyUiThemeHelper.style_slate_button(_lore_tab_btn, 7)
	match tab_name:
		"all":
			CozyUiThemeHelper.style_terracotta_button(_all_tab_btn, 7)
		"active":
			CozyUiThemeHelper.style_terracotta_button(_active_tab_btn, 7)
		"lore":
			CozyUiThemeHelper.style_terracotta_button(_lore_tab_btn, 7)
	_rebuild_cards()
	if visible and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")


func _on_left_action_pressed() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	if not _npc_filter.is_empty():
		_npc_filter = ""
		_update_ribbon_and_left_button()
		_set_speech("Menampilkan seluruh\nmisi Desa Greenvale!")
		_rebuild_cards()
	else:
		_refresh_quests_from_server()


func _refresh_quests_from_server() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_data_source = "offline"
		_quests = GameState.get_quests_view()
		_update_top_badge()
		_update_progress_plate()
		_rebuild_cards()
		return

	_set_speech("Menyinkronkan buku\nmisi dengan server...")
	var res := await NetworkManager.get_quests_catalog(world_id)
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		var data: Dictionary = res["data"]
		var wq: Variant = data.get("world_quests", null)
		if typeof(wq) == TYPE_ARRAY and not (wq as Array).is_empty():
			_quests = (wq as Array).duplicate(true)
			GameState.world_quests_snapshot = _quests.duplicate(true)
			_data_source = "server"
			_set_default_npc_greeting(_focused_npc)
		else:
			_quests = GameState.get_quests_view()
			_data_source = "server"
	else:
		_quests = GameState.get_quests_view()
		_data_source = "offline"
		_set_speech("Server tak terjangkau.\nMenampilkan data lokal.")

	_update_top_badge()
	_update_progress_plate()
	_rebuild_cards()


func _clear_cards() -> void:
	for child in _cards_vbox.get_children():
		if child != _empty_label:
			child.queue_free()


func _rebuild_cards() -> void:
	_clear_cards()
	var shown := 0

	for q_var in _quests:
		if typeof(q_var) != TYPE_DICTIONARY:
			continue
		var q := q_var as Dictionary
		var status := str(q.get("status", "available"))
		var npc_key := str(q.get("npc_key", "tetua_sari"))

		if _active_tab == "lore":
			_create_lore_card(q)
			shown += 1
			continue

		if not _npc_filter.is_empty() and npc_key != _npc_filter:
			continue
		if _active_tab == "active" and status != "active":
			continue

		_create_quest_card(q)
		shown += 1

	_empty_label.visible = (shown == 0)
	if shown == 0:
		if _active_tab == "active":
			_empty_label.text = "Belum ada misi yang sedang aktif.\nBuka tab 'Semua' untuk menerima misi dari Pak Budi atau Tetua Sari!"
		elif not _npc_filter.is_empty():
			_empty_label.text = "Belum ada misi lain dari NPC ini.\nKlik 'Lihat Semua Misi' di kiri bawah."
		else:
			_empty_label.text = "Belum ada daftar misi tersedia."


func _create_quest_card(q: Dictionary) -> void:
	var code := str(q.get("code", ""))
	var title := str(q.get("title", code))
	var npc_name := str(q.get("npc_name", "Warga Desa"))
	var npc_key := str(q.get("npc_key", "tetua_sari"))
	var status := str(q.get("status", "available"))
	var reward_exp := int(q.get("reward_exp", 0))
	var reward_gold := int(q.get("reward_gold", 0))
	var dialogue_text := str(q.get("dialogue_complete", "")) if status == "completed" else str(q.get("dialogue_intro", ""))
	var lore_unlocked := bool(q.get("lore_unlocked", status == "completed"))
	var lore_hint := str(q.get("lore_hint", ""))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_CARD, CozyUiThemeHelper.COL_WOOD_DARK, 2, 1, 5, 4)
	)
	_cards_vbox.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Baris 1: Ikon Gulungan + Judul & Pemberi Misi + Badge Status
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 4)
	vbox.add_child(header_row)

	var emblem_box := Panel.new()
	emblem_box.custom_minimum_size = Vector2(18, 18)
	emblem_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#363038"), CozyUiThemeHelper.COL_WOOD_LIGHT, 1, 1, 0, 0)
	)
	header_row.add_child(emblem_box)

	var emblem := _QuestStatusEmblem.new()
	emblem.setup(status)
	emblem.position = Vector2(1, 1)
	emblem.size = Vector2(16, 16)
	emblem_box.add_child(emblem)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	header_row.add_child(title_col)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override("font_size", 7)
	title_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	title_col.add_child(title_lbl)

	var npc_lbl := Label.new()
	npc_lbl.text = npc_name
	npc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	npc_lbl.add_theme_font_size_override("font_size", 5)
	npc_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_MUTED)
	title_col.add_child(npc_lbl)

	var status_badge := PanelContainer.new()
	status_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_bg := Color("#785828")
	var badge_text := "BARU"
	var badge_col := CozyUiThemeHelper.COL_TEXT_GOLD
	if status == "active":
		badge_bg = Color("#2e587a")
		badge_text = "AKTIF"
		badge_col = Color("#a8e4ff")
	elif status == "completed":
		badge_bg = Color("#2b6647")
		badge_text = "SELESAI"
		badge_col = Color("#9effc4")
	status_badge.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(badge_bg, CozyUiThemeHelper.COL_INK_DARK, 1, 1, 4, 1)
	)
	header_row.add_child(status_badge)

	var badge_lbl := Label.new()
	badge_lbl.text = badge_text
	badge_lbl.add_theme_font_size_override("font_size", 5)
	badge_lbl.add_theme_color_override("font_color", badge_col)
	status_badge.add_child(badge_lbl)

	# Baris 2: Dialog NPC pemberi misi
	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 4, 2)
	)
	vbox.add_child(desc_box)

	var desc_lbl := Label.new()
	desc_lbl.text = "\"%s\"" % dialogue_text
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 6)
	desc_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_PARCHMENT_LIGHT)
	desc_box.add_child(desc_lbl)

	# Jika sudah selesai dan lore terbuka, tampilkan kotak Lore perkamen keemasan
	if lore_unlocked and not lore_hint.is_empty():
		var lore_box := PanelContainer.new()
		lore_box.add_theme_stylebox_override(
			"panel",
			CozyUiThemeHelper.make_box(Color("#473a2c"), CozyUiThemeHelper.COL_TEXT_GOLD, 1, 1, 4, 2)
		)
		vbox.add_child(lore_box)

		var lore_lbl := Label.new()
		lore_lbl.text = "★ Lore: %s" % lore_hint
		lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lore_lbl.add_theme_font_size_override("font_size", 5)
		lore_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
		lore_box.add_child(lore_lbl)

	# Baris 3: Hadiah EXP & Gold + Tombol Aksi Server
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 4)
	vbox.add_child(footer_row)

	var reward_box := PanelContainer.new()
	reward_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_BG, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 4, 1)
	)
	footer_row.add_child(reward_box)

	var reward_lbl := Label.new()
	reward_lbl.text = "Hadiah: +%d EXP • +%d G" % [reward_exp, reward_gold]
	reward_lbl.add_theme_font_size_override("font_size", 6)
	reward_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	reward_box.add_child(reward_lbl)

	if status == "available":
		var start_btn := Button.new()
		start_btn.text = "Terima Misi"
		start_btn.custom_minimum_size = Vector2(68, 16)
		start_btn.disabled = _busy
		CozyUiThemeHelper.style_terracotta_button(start_btn, 6)
		start_btn.pressed.connect(_on_start_quest_pressed.bind(code, title, npc_key))
		footer_row.add_child(start_btn)
	elif status == "active":
		var done_btn := Button.new()
		done_btn.text = "Klaim Hadiah"
		done_btn.custom_minimum_size = Vector2(72, 16)
		done_btn.disabled = _busy
		CozyUiThemeHelper.style_terracotta_button(done_btn, 6)
		done_btn.pressed.connect(_on_complete_quest_pressed.bind(code, title, npc_key))
		footer_row.add_child(done_btn)
	else:
		var talk_btn := Button.new()
		talk_btn.text = "✓ Selesai"
		talk_btn.custom_minimum_size = Vector2(56, 16)
		CozyUiThemeHelper.style_slate_button(talk_btn, 6)
		talk_btn.pressed.connect(func():
			_update_left_npc_display(npc_key)
			_set_speech("Misi '%s'\nsudah tuntas! ★" % title)
		)
		footer_row.add_child(talk_btn)


func _create_lore_card(q: Dictionary) -> void:
	var title := str(q.get("title", "Catatan Kuno"))
	var npc_name := str(q.get("npc_name", ""))
	var npc_key := str(q.get("npc_key", "tetua_sari"))
	var unlocked := bool(q.get("lore_unlocked", str(q.get("status", "")) == "completed"))
	var lore_hint := str(q.get("lore_hint", ""))

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color("#4d3d30") if unlocked else CozyUiThemeHelper.COL_SLATE_INNER
	var border := CozyUiThemeHelper.COL_TEXT_GOLD if unlocked else CozyUiThemeHelper.COL_WOOD_DARK
	card.add_theme_stylebox_override("panel", CozyUiThemeHelper.make_box(bg, border, 1, 1, 6, 4))
	_cards_vbox.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	card.add_child(vbox)

	var head := Label.new()
	head.text = ("★ %s — %s" % [title, npc_name]) if unlocked else ("🔒 %s (Terkunci)" % title)
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_theme_font_size_override("font_size", 6)
	head.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD if unlocked else CozyUiThemeHelper.COL_TEXT_MUTED)
	vbox.add_child(head)

	var body := Label.new()
	body.text = lore_hint if (unlocked and not lore_hint.is_empty()) else "Selesaikan misi '%s' bersama rekanmu untuk membuka rahasia dunia ini." % title
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM if unlocked else Color("#9e948c"))
	vbox.add_child(body)

	if unlocked:
		var focus_btn := Button.new()
		focus_btn.text = "Dengar Narator"
		focus_btn.custom_minimum_size = Vector2(76, 14)
		focus_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		CozyUiThemeHelper.style_slate_button(focus_btn, 5)
		focus_btn.pressed.connect(func():
			_update_left_npc_display(npc_key)
			_set_speech(lore_hint)
		)
		vbox.add_child(focus_btn)


func _on_start_quest_pressed(quest_code: String, title: String, npc_key: String) -> void:
	if _busy:
		return
	_update_left_npc_display(npc_key)
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var off := GameState.offline_start_quest(quest_code)
		if bool(off.get("ok", false)):
			_set_speech("Misi '%s'\nditerima! Semangat ya!" % title)
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
		else:
			_set_speech(str(off.get("message", "Gagal menerima misi.")))
		_quests = GameState.get_quests_view()
		_update_progress_plate()
		_rebuild_cards()
		return

	_busy = true
	_set_speech("Mencatat misi\n'%s'..." % title)
	_rebuild_cards()
	var res := await NetworkManager.start_quest(world_id, quest_code)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		_rebuild_cards()
		return

	_set_speech("Misi '%s'\nditerima! Ayo kerjakan!" % title)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	await _refresh_quests_from_server()


func _on_complete_quest_pressed(quest_code: String, title: String, npc_key: String) -> void:
	if _busy:
		return
	_update_left_npc_display(npc_key)
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var off := GameState.offline_complete_quest(quest_code)
		if bool(off.get("ok", false)):
			var exp_g := int(off.get("reward_exp", 0))
			var gold_g := int(off.get("reward_gold", 0))
			var lvl_msg := " NAIK LV.%d!" % int(off.get("new_level", 1)) if int(off.get("levels_gained", 0)) > 0 else ""
			_set_speech("Tuntas! +%d EXP, +%d G%s\nLore baru terbuka!" % [exp_g, gold_g, lvl_msg])
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("harvest")
		else:
			_set_speech(str(off.get("message", "Misi belum bisa diklaim.")))
		_quests = GameState.get_quests_view()
		_update_top_badge()
		_update_progress_plate()
		_rebuild_cards()
		return

	_busy = true
	_set_speech("Mengklaim hadiah\n'%s'..." % title)
	_rebuild_cards()
	var res := await NetworkManager.complete_quest(world_id, quest_code)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		_rebuild_cards()
		return

	var data: Dictionary = res["data"]
	GameState.apply_quest_completion_rewards(data)
	var exp_g := int(data.get("reward_exp", 0))
	var gold_g := int(data.get("reward_gold", 0))
	var lvl_msg := " NAIK LV.%d!" % int(data.get("level", 1)) if int(data.get("levels_gained", 0)) > 0 else ""
	_set_speech("Tuntas! +%d EXP, +%d G%s\nLore baru terbuka!" % [exp_g, gold_g, lvl_msg])
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	await _refresh_quests_from_server()


func _on_close_pressed() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	visible = false
	closed.emit()


class _QuestNpcPortraitStage extends Control:
	## Panggung potret NPC pemberi misi (Tetua Sari di pondok prasasti / Pak Budi di toko desa).
	var _sprite: Sprite2D = null
	var _npc_key: String = "tetua_sari"
	var _base_y: float = 42.0

	func _ready() -> void:
		_sprite = Sprite2D.new()
		_sprite.name = "QuestNpcSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.position = Vector2(62.0, _base_y)
		add_child(_sprite)
		set_npc(_npc_key)

	func set_npc(npc_key: String) -> void:
		_npc_key = npc_key
		if _sprite == null:
			return
		var path := MERCHANT_SPRITE_PATH if npc_key == "pak_budi" else ELDER_SPRITE_PATH
		if ResourceLoader.exists(path):
			_sprite.texture = load(path) as Texture2D
		var sc := 0.34 if npc_key == "pak_budi" else 0.32
		_sprite.scale = Vector2(sc, sc)
		queue_redraw()

	func set_bob_offset(bob_px: float) -> void:
		if _sprite != null:
			_sprite.position.y = _base_y + bob_px

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if _npc_key == "pak_budi":
			# Interior toko kayu hangat
			draw_rect(Rect2(0, 0, w, h), Color("#4a3328"))
			for x in range(0, int(w), 14):
				draw_rect(Rect2(x, 0, 1, h - 16), Color("#3b271e"))
			draw_rect(Rect2(8, 14, 28, 3), Color("#7d4f32"))
			draw_rect(Rect2(11, 8, 5, 6), Color("#e05353"))
			draw_rect(Rect2(19, 7, 5, 7), Color("#46b87a"))
			draw_rect(Rect2(27, 9, 5, 5), Color("#e8b84a"))
			draw_rect(Rect2(0, h - 16, w, 2), Color("#2c1810"))
			draw_rect(Rect2(0, h - 14, w, 14), Color("#8c5936"))
		else:
			# Pondok Tetua Sari dengan rak gulungan kuno & lentera cahaya biru-emas
			draw_rect(Rect2(0, 0, w, h), Color("#33293b"))
			for x in range(0, int(w), 16):
				draw_rect(Rect2(x, 0, 1, h - 16), Color("#261e2e"))
			# Rak gulungan perkamen di kiri
			draw_rect(Rect2(6, 14, 28, 3), Color("#7a5236"))
			draw_rect(Rect2(9, 9, 9, 5), Color("#f0d49c"))
			draw_rect(Rect2(21, 9, 9, 5), Color("#e3be7d"))
			draw_rect(Rect2(6, 28, 24, 3), Color("#7a5236"))
			draw_rect(Rect2(9, 23, 8, 5), Color("#9edcf5"))
			# Lentera prasasti di kanan atas
			draw_rect(Rect2(w - 20, 0, 2, 10), Color("#241826"))
			draw_rect(Rect2(w - 24, 10, 10, 10), Color("#5c4466"))
			draw_rect(Rect2(w - 22, 12, 6, 6), Color("#9be8ff"))
			draw_circle(Vector2(w - 19, 15), 16.0, Color(0.55, 0.88, 1.0, 0.14))
			# Meja gulungan batu/kayu di bawah
			draw_rect(Rect2(0, h - 16, w, 2), Color("#201524"))
			draw_rect(Rect2(0, h - 14, w, 4), Color("#9c7856"))
			draw_rect(Rect2(0, h - 10, w, 10), Color("#6b4f3a"))


class _QuestStatusEmblem extends Control:
	var _status: String = "available"

	func setup(status: String) -> void:
		_status = status
		queue_redraw()

	func _draw() -> void:
		var ink := Color("#241510")
		match _status:
			"completed":
				# Bintang emas selesai
				draw_rect(Rect2(6, 2, 4, 12), Color("#ffd859"))
				draw_rect(Rect2(2, 6, 12, 4), Color("#ffd859"))
				draw_rect(Rect2(5, 5, 6, 6), Color("#fff4b8"))
			"active":
				# Gulungan misi aktif berbingkai biru
				draw_rect(Rect2(3, 2, 10, 12), ink)
				draw_rect(Rect2(4, 3, 8, 10), Color("#7cc7f2"))
				draw_rect(Rect2(6, 5, 4, 2), Color("#ffffff"))
				draw_rect(Rect2(6, 9, 4, 2), Color("#ffffff"))
			_:
				# Tanda seru misi baru emas
				draw_rect(Rect2(6, 2, 4, 8), Color("#ffd859"))
				draw_rect(Rect2(7, 3, 2, 6), Color("#fff5cc"))
				draw_rect(Rect2(6, 11, 4, 3), Color("#ffd859"))
