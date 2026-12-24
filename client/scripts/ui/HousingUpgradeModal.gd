extends Control

## Modal Upgrade Rumah & Kebun Bersama — Menggunakan Kas Rumah (Household Gold),
## membuka kapasitas kandang, kapasitas & kecepatan kebun, serta fasilitas baru di SharedHouse.

signal closed

var _busy: bool = false
var _gold_label: Label = null
var _content_box: VBoxContainer = null
var _status_label: Label = null
var _donate_btn: Button = null


func _ready() -> void:
	name = "HousingUpgradeModal"
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	GameState.housing_changed.connect(_on_state_changed)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.04, 0.07, 0.58)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.06
	panel.anchor_right = 0.94
	panel.anchor_top = 0.06
	panel.anchor_bottom = 0.90
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.14, 0.20, 0.96)
	style.border_color = Color(0.55, 0.72, 0.92, 0.92)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 4)
	margin.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "Upgrade Rumah & Kebun Bersama"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 8)
	close_btn.pressed.connect(_on_close_pressed)
	header.add_child(close_btn)

	# Saldo Kas Rumah + tombol Sumbang cepat
	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(wallet_row)

	_gold_label = Label.new()
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_label.add_theme_font_size_override("font_size", 8)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	wallet_row.add_child(_gold_label)

	_donate_btn = Button.new()
	_donate_btn.text = "+25G Kas Rumah"
	_donate_btn.focus_mode = Control.FOCUS_NONE
	_donate_btn.add_theme_font_size_override("font_size", 7)
	_donate_btn.pressed.connect(_on_donate_pressed)
	wallet_row.add_child(_donate_btn)

	# Scroll area untuk kartu Rumah & Kebun
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_content_box)

	# Footer status
	_status_label = Label.new()
	_status_label.text = "Semua upgrade memakai Kas Rumah Bersama & dinikmati kedua pemain!"
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_color", Color(0.75, 0.90, 0.98))
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root_vbox.add_child(_status_label)


func open_and_refresh() -> void:
	visible = true
	_render_content()
	if GameState.is_online_world():
		await _fetch_from_server()


func _fetch_from_server() -> void:
	var world_id := str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return
	_status_label.text = "Memuat status rumah & kebun dari server..."
	var res := await NetworkManager.get_housing_status(world_id)
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.apply_housing_updated(res["data"])
		_status_label.text = "Status Rumah & Kebun tersinkron."
	else:
		_status_label.text = str(res.get("error_message", "Gagal memuat status rumah."))
	_render_content()


func _on_state_changed() -> void:
	if visible:
		_render_content()


func _render_content() -> void:
	if _content_box == null:
		return
	GameState.ensure_self_character_defaults()
	var h_gold := GameState.get_household_gold()
	var p_gold := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
	var h_lvl := GameState.get_house_level()
	var f_lvl := GameState.get_farm_level()
	var max_lvl := GameState.MAX_UPGRADE_LEVEL

	_gold_label.text = "Kas Rumah: %dG  |  Gold Pribadi: %dG" % [h_gold, p_gold]
	_donate_btn.disabled = _busy or p_gold < 25

	for child in _content_box.get_children():
		child.queue_free()

	# --- Kartu 1: Rumah Bersama & Fasilitas ---
	var h_info: Dictionary = GameState.HOUSE_LEVELS.get(h_lvl, GameState.HOUSE_LEVELS[1])
	var h_cost := 200 * h_lvl
	var h_is_max := h_lvl >= max_lvl
	var next_h: Dictionary = GameState.HOUSE_LEVELS.get(h_lvl + 1, {})

	var fac_names: PackedStringArray = PackedStringArray()
	for f in GameState.get_unlocked_facilities():
		fac_names.append("✓ " + str(f.get("name", "")))

	var house_next_txt := "Level Maksimal tercapai! Semua fasilitas rumah aktif."
	if not h_is_max and not next_h.is_empty():
		house_next_txt = "Lv.%d (%s): Buka %s — %s" % [
			h_lvl + 1,
			str(next_h["title"]),
			str(next_h["facility_name"]),
			str(next_h["facility_desc"]),
		]

	_add_upgrade_card(
		"Rumah Bersama — Lv.%d/%d (%s)" % [h_lvl, max_lvl, str(h_info["title"])],
		"Kapasitas Kandang: %d ternak\nFasilitas Aktif: %s\nBerikutnya: %s" % [
			int(h_info["barn_capacity"]),
			", ".join(fac_names),
			house_next_txt,
		],
		"Maksimal" if h_is_max else "Upgrade Rumah (%dG)" % h_cost,
		_busy or h_is_max or h_gold < h_cost,
		Color(0.22, 0.25, 0.34, 0.92),
		Color(0.85, 0.68, 0.38, 0.9),
		_on_upgrade_pressed.bind("house")
	)

	# --- Kartu 2: Kapasitas Kebun Bersama ---
	var f_info: Dictionary = GameState.FARM_LEVELS.get(f_lvl, GameState.FARM_LEVELS[1])
	var f_cost := 200 * f_lvl
	var f_is_max := f_lvl >= max_lvl
	var next_f: Dictionary = GameState.FARM_LEVELS.get(f_lvl + 1, {})
	var speed_pct := int(round((float(f_info["speed_mult"]) - 1.0) * 100.0))

	var farm_next_txt := "Kebun mencapai tingkat maksimal!"
	if not f_is_max and not next_f.is_empty():
		farm_next_txt = "Lv.%d (%s): %s" % [f_lvl + 1, str(next_f["title"]), str(next_f["perk_desc"])]

	_add_upgrade_card(
		"Kebun Bersama — Lv.%d/%d (%s)" % [f_lvl, max_lvl, str(f_info["title"])],
		"Kapasitas Kebun: %d | Tumbuh +%d%% | Bonus Panen +%d\nStatus: %s\nBerikutnya: %s" % [
			int(f_info["plot_capacity"]),
			speed_pct,
			int(f_info["bonus_yield"]),
			str(f_info["perk_desc"]),
			farm_next_txt,
		],
		"Maksimal" if f_is_max else "Upgrade Kebun (%dG)" % f_cost,
		_busy or f_is_max or h_gold < f_cost,
		Color(0.16, 0.24, 0.20, 0.92),
		Color(0.45, 0.80, 0.52, 0.9),
		_on_upgrade_pressed.bind("farm")
	)


func _add_upgrade_card(
	card_title: String,
	body_text: String,
	btn_text: String,
	btn_disabled: bool,
	bg_col: Color,
	border_col: Color,
	callback: Callable
) -> void:
	var card := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	card.add_theme_stylebox_override("panel", st)
	_content_box.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_theme_constant_override("margin_top", 4)
	m.add_theme_constant_override("margin_bottom", 4)
	card.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	m.add_child(vbox)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vbox.add_child(top)

	var title_lbl := Label.new()
	title_lbl.text = card_title
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 8)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	top.add_child(title_lbl)

	var btn := Button.new()
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 7)
	btn.disabled = btn_disabled
	btn.pressed.connect(callback)
	top.add_child(btn)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 7)
	body.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vbox.add_child(body)


func _on_upgrade_pressed(target: String) -> void:
	if _busy:
		return
	if not GameState.is_online_world():
		var off := GameState.offline_upgrade_housing(target)
		_status_label.text = str(off.get("message", ""))
		if bool(off.get("ok", false)) and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_render_content()
		return

	_busy = true
	_status_label.text = "Memproses upgrade %s..." % ("Rumah" if target == "house" else "Kebun")
	var world_id := str(GameState.active_world.get("world_id", ""))
	var res := await NetworkManager.upgrade_housing(world_id, target)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_status_label.text = str(res["error_message"])
		_render_content()
		return
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	_status_label.text = "Upgrade berhasil: %s!" % str(res["data"].get("unlock_summary", "Level naik"))
	await _fetch_from_server()


func _on_donate_pressed() -> void:
	if _busy:
		return
	if not GameState.is_online_world():
		var off := GameState.offline_donate_to_household(25)
		_status_label.text = str(off.get("message", ""))
		if bool(off.get("ok", false)) and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("ui_click")
		_render_content()
		return

	_busy = true
	var world_id := str(GameState.active_world.get("world_id", ""))
	var res := await NetworkManager.economy_donate(world_id, 25)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_status_label.text = str(res["error_message"])
		_render_content()
		return
	GameState.self_character["personal_gold"] = int(res["data"].get("personal_gold", 0))
	GameState.set_household_gold(int(res["data"].get("household_gold", 0)))
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_status_label.text = "Berhasil menyumbang 25G ke Kas Rumah Bersama!"
	_render_content()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
