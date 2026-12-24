extends Control

## Modal Kandang Ternak Bersama — Beli ayam/domba/sapi, beri makan, pantau kondisi,
## dan kumpulkan telur/wol/susu (termasuk akumulasi produksi offline & sinkronisasi Co-op).

signal closed

const SPECIES_LIST: Array[Dictionary] = [
	{
		"species": "chicken",
		"label": "Ayam",
		"cost": 100,
		"product": "Telur Segar",
		"rate": "Tiap 30m (Offline aktif)",
		"tex": "res://assets/sprites/custom/animals/chicken.png",
	},
	{
		"species": "sheep",
		"label": "Domba",
		"cost": 200,
		"product": "Wol Domba",
		"rate": "Tiap 45m (Offline aktif)",
		"tex": "res://assets/sprites/custom/animals/sheep.png",
	},
	{
		"species": "cow",
		"label": "Sapi",
		"cost": 250,
		"product": "Susu Sapi",
		"rate": "Tiap 60m (Offline aktif)",
		"tex": "res://assets/sprites/custom/animals/cow.png",
	},
]

var _active_tab: String = "my_animals"
var _busy: bool = false
var _tick_accum: float = 0.0

var _gold_cap_label: Label = null
var _tab_my_btn: Button = null
var _tab_buy_btn: Button = null
var _claim_all_btn: Button = null
var _name_input: LineEdit = null
var _name_row: HBoxContainer = null
var _list_box: VBoxContainer = null
var _status_label: Label = null


func _ready() -> void:
	name = "BarnModal"
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	GameState.animals_changed.connect(_on_state_changed)
	GameState.housing_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	if not visible:
		return
	_tick_accum += delta
	if _tick_accum >= 1.0:
		_tick_accum = 0.0
		if _active_tab == "my_animals" and not _busy:
			_render_content()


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
	style.bg_color = Color(0.11, 0.14, 0.19, 0.96)
	style.border_color = Color(0.68, 0.54, 0.34, 0.95)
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
	title.text = "Kandang Ternak Bersama"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72))
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 8)
	close_btn.pressed.connect(_on_close_pressed)
	header.add_child(close_btn)

	# Info Kas Rumah & Kapasitas
	_gold_cap_label = Label.new()
	_gold_cap_label.add_theme_font_size_override("font_size", 8)
	_gold_cap_label.add_theme_color_override("font_color", Color(0.95, 0.86, 0.45))
	root_vbox.add_child(_gold_cap_label)

	# Tab Bar
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	root_vbox.add_child(tabs)

	_tab_my_btn = Button.new()
	_tab_my_btn.text = "Ternak Saya"
	_tab_my_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_my_btn.focus_mode = Control.FOCUS_NONE
	_tab_my_btn.add_theme_font_size_override("font_size", 8)
	_tab_my_btn.pressed.connect(_switch_tab.bind("my_animals"))
	tabs.add_child(_tab_my_btn)

	_tab_buy_btn = Button.new()
	_tab_buy_btn.text = "Beli Ternak"
	_tab_buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_buy_btn.focus_mode = Control.FOCUS_NONE
	_tab_buy_btn.add_theme_font_size_override("font_size", 8)
	_tab_buy_btn.pressed.connect(_switch_tab.bind("buy"))
	tabs.add_child(_tab_buy_btn)

	_claim_all_btn = Button.new()
	_claim_all_btn.text = "Klaim Semua"
	_claim_all_btn.focus_mode = Control.FOCUS_NONE
	_claim_all_btn.add_theme_font_size_override("font_size", 8)
	_claim_all_btn.pressed.connect(_on_claim_all_pressed)
	tabs.add_child(_claim_all_btn)

	# Input Nama Opsional (hanya tampil di tab Beli Ternak)
	_name_row = HBoxContainer.new()
	_name_row.add_theme_constant_override("separation", 4)
	_name_row.visible = false
	root_vbox.add_child(_name_row)

	var name_lbl := Label.new()
	name_lbl.text = "Nama (opsional):"
	name_lbl.add_theme_font_size_override("font_size", 8)
	_name_row.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Contoh: Koko, Momo, Bulu..."
	_name_input.max_length = 32
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.add_theme_font_size_override("font_size", 8)
	_name_row.add_child(_name_input)

	# Scroll List
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	# Status Footer
	_status_label = Label.new()
	_status_label.text = "Ternak tetap menghasilkan produk saat kamu offline!"
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root_vbox.add_child(_status_label)


func open_and_refresh() -> void:
	visible = true
	_tick_accum = 0.0
	_render_content()
	if GameState.is_online_world():
		await _fetch_from_server()


func _fetch_from_server() -> void:
	var world_id := str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return
	_status_label.text = "Menyinkronkan data kandang dari server..."
	var res := await NetworkManager.get_animals(world_id)
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.apply_animals_updated(res["data"])
		var ready_total := int(res["data"].get("total_ready_products", 0))
		if ready_total > 0:
			_status_label.text = "Ada %d hasil ternak (termasuk produksi offline) siap diklaim!" % ready_total
		else:
			_status_label.text = "Data kandang tersinkron dengan server."
	else:
		_status_label.text = str(res.get("error_message", "Gagal memuat data kandang."))
	_render_content()


func _on_state_changed() -> void:
	if visible:
		_render_content()


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	_render_content()


func _format_countdown(seconds: int) -> String:
	var s := maxi(0, seconds)
	var mins := int(s / 60)
	var rem := s % 60
	if mins > 0:
		return "%dm %02dd" % [mins, rem]
	return "%dd" % rem


func _render_content() -> void:
	if _list_box == null:
		return
	var animals := GameState.get_animals_view()
	var cap := GameState.get_barn_capacity()
	var h_gold := GameState.get_household_gold()
	var ready_total := GameState.get_total_ready_animal_products()

	_gold_cap_label.text = "Kas Rumah: %dG  |  Kandang: %d/%d Ternak (Rumah Lv.%d)" % [
		h_gold,
		animals.size(),
		cap,
		GameState.get_house_level(),
	]
	_tab_my_btn.text = "Ternak Saya (%d)" % animals.size()
	_tab_my_btn.disabled = (_active_tab == "my_animals")
	_tab_buy_btn.disabled = (_active_tab == "buy")
	_name_row.visible = (_active_tab == "buy")
	_claim_all_btn.visible = (_active_tab == "my_animals")
	_claim_all_btn.disabled = (_busy or ready_total <= 0)
	_claim_all_btn.text = "Klaim Semua (%d)" % ready_total if ready_total > 0 else "Klaim Semua"

	for child in _list_box.get_children():
		child.queue_free()

	if _active_tab == "my_animals":
		_render_my_animals(animals)
	else:
		_render_buy_tab(animals.size(), cap, h_gold)


func _render_my_animals(animals: Array) -> void:
	if animals.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Belum ada ternak di kandang.\nBuka tab 'Beli Ternak' memakai Kas Rumah untuk mulai beternak!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 8)
		empty_lbl.add_theme_color_override("font_color", Color(0.82, 0.85, 0.90))
		_list_box.add_child(empty_lbl)
		return

	for a in animals:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		var can_collect := bool(a.get("can_collect", false))
		card_style.bg_color = Color(0.18, 0.21, 0.16, 0.92) if can_collect else Color(0.15, 0.18, 0.24, 0.90)
		card_style.border_color = Color(0.95, 0.78, 0.28, 0.95) if can_collect else Color(0.32, 0.38, 0.48, 0.8)
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(3)
		card.add_theme_stylebox_override("panel", card_style)
		_list_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		# Ikon spesies
		var sp := str(a.get("species", "chicken"))
		var tex_path := "res://assets/sprites/custom/animals/%s.png" % sp
		if ResourceLoader.exists(tex_path):
			var icon := TextureRect.new()
			icon.texture = load(tex_path)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(22, 22)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(icon)

		# Detail kondisi & produksi
		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.add_theme_constant_override("separation", 1)
		row.add_child(info_box)

		var title_lbl := Label.new()
		title_lbl.text = "%s (%s) • ♥%d%% [%s]" % [
			str(a.get("name", "Ternak")),
			str(a.get("species_label", sp.capitalize())),
			int(a.get("happiness", 70)),
			str(a.get("condition_label", "Sehat")),
		]
		title_lbl.add_theme_font_size_override("font_size", 8)
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.88))
		title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info_box.add_child(title_lbl)

		var prod_lbl := Label.new()
		var prod_name := str(a.get("product_name", "Produk"))
		if can_collect:
			var qty := maxi(1, int(a.get("ready_quantity", 1)))
			prod_lbl.text = "Siap Panen: %s x%d!" % [prod_name, qty]
			prod_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
		else:
			var rem := int(a.get("seconds_until_ready", 0))
			prod_lbl.text = "Produksi %s: %s lagi" % [prod_name, _format_countdown(rem)]
			prod_lbl.add_theme_color_override("font_color", Color(0.74, 0.84, 0.94))
		prod_lbl.add_theme_font_size_override("font_size", 7)
		info_box.add_child(prod_lbl)

		# Tombol Beri Makan & Ambil Hasil
		var animal_id := str(a.get("id", ""))
		var btn_feed := Button.new()
		btn_feed.text = "Makan"
		btn_feed.focus_mode = Control.FOCUS_NONE
		btn_feed.add_theme_font_size_override("font_size", 7)
		btn_feed.disabled = _busy or not bool(a.get("can_feed", true))
		btn_feed.pressed.connect(_on_feed_pressed.bind(animal_id))
		row.add_child(btn_feed)

		var btn_collect := Button.new()
		btn_collect.text = "Ambil" if not can_collect else "Klaim!"
		btn_collect.focus_mode = Control.FOCUS_NONE
		btn_collect.add_theme_font_size_override("font_size", 7)
		btn_collect.disabled = _busy or not can_collect
		btn_collect.pressed.connect(_on_collect_pressed.bind(animal_id))
		row.add_child(btn_collect)


func _render_buy_tab(cur_count: int, cap: int, h_gold: int) -> void:
	var barn_full := cur_count >= cap
	for item in SPECIES_LIST:
		var card := PanelContainer.new()
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.15, 0.18, 0.24, 0.90)
		card_style.border_color = Color(0.40, 0.48, 0.60, 0.85)
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(3)
		card.add_theme_stylebox_override("panel", card_style)
		_list_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)

		var tex_path := str(item["tex"])
		if ResourceLoader.exists(tex_path):
			var icon := TextureRect.new()
			icon.texture = load(tex_path)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(24, 24)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			row.add_child(icon)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)

		var title := Label.new()
		title.text = "%s — %dG (Kas Rumah)" % [str(item["label"]), int(item["cost"])]
		title.add_theme_font_size_override("font_size", 8)
		title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
		info.add_child(title)

		var desc := Label.new()
		desc.text = "Hasil: %s • %s" % [str(item["product"]), str(item["rate"])]
		desc.add_theme_font_size_override("font_size", 7)
		desc.add_theme_color_override("font_color", Color(0.76, 0.86, 0.95))
		info.add_child(desc)

		var btn_buy := Button.new()
		btn_buy.text = "Penuh" if barn_full else "Beli"
		btn_buy.focus_mode = Control.FOCUS_NONE
		btn_buy.add_theme_font_size_override("font_size", 8)
		btn_buy.disabled = _busy or barn_full or h_gold < int(item["cost"])
		btn_buy.pressed.connect(_on_buy_pressed.bind(str(item["species"])))
		row.add_child(btn_buy)


func _on_buy_pressed(species: String) -> void:
	if _busy:
		return
	var custom_name := _name_input.text.strip_edges() if _name_input != null else ""
	if not GameState.is_online_world():
		var off := GameState.offline_buy_animal(species, custom_name)
		_status_label.text = str(off.get("message", ""))
		if bool(off.get("ok", false)):
			if _name_input != null:
				_name_input.text = ""
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("harvest")
			_active_tab = "my_animals"
		_render_content()
		return

	_busy = true
	_status_label.text = "Membeli ternak baru..."
	var world_id := str(GameState.active_world.get("world_id", ""))
	var res := await NetworkManager.buy_animal(world_id, species, custom_name)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_status_label.text = str(res["error_message"])
		_render_content()
		return
	if _name_input != null:
		_name_input.text = ""
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	_status_label.text = "%s berhasil dibeli!" % str(res["data"].get("name", "Ternak"))
	_active_tab = "my_animals"
	await _fetch_from_server()


func _on_feed_pressed(animal_id: String) -> void:
	if _busy:
		return
	if not GameState.is_online_world():
		var off := GameState.offline_feed_animal(animal_id)
		_status_label.text = str(off.get("message", ""))
		if bool(off.get("ok", false)) and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("interact")
		_render_content()
		return

	_busy = true
	_status_label.text = "Memberi makan ternak..."
	var world_id := str(GameState.active_world.get("world_id", ""))
	var res := await NetworkManager.feed_animal(world_id, animal_id)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_status_label.text = str(res["error_message"])
		_render_content()
		return
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	var used_prem := bool(res["data"].get("used_premium_feed", false))
	var happy := int(res["data"].get("happiness", 85))
	_status_label.text = "Diberi makan (%s)! Kebahagiaan %d%% & produksi dipercepat." % [
		"Pakan Ternak" if used_prem else "Jerami",
		happy,
	]
	await _fetch_from_server()


func _on_collect_pressed(animal_id: String) -> void:
	if _busy:
		return
	if not GameState.is_online_world():
		var off := GameState.offline_collect_animal(animal_id)
		_status_label.text = str(off.get("message", ""))
		if bool(off.get("ok", false)) and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_render_content()
		return

	_busy = true
	_status_label.text = "Mengumpulkan hasil ternak..."
	var world_id := str(GameState.active_world.get("world_id", ""))
	var res := await NetworkManager.collect_animal(world_id, animal_id)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_status_label.text = str(res["error_message"])
		_render_content()
		return
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	var p_name := str(res["data"].get("product_name", "Hasil Ternak"))
	var qty := int(res["data"].get("quantity", 1))
	_status_label.text = "Klaim berhasil: %s x%d masuk ke tas!" % [p_name, qty]
	await _fetch_from_server()


func _on_claim_all_pressed() -> void:
	if _busy:
		return
	var animals := GameState.get_animals_view()
	var ready_ids: Array[String] = []
	for a in animals:
		if typeof(a) == TYPE_DICTIONARY and bool(a.get("can_collect", false)):
			ready_ids.append(str(a.get("id", "")))
	if ready_ids.is_empty():
		return

	if not GameState.is_online_world():
		var total_items := 0
		for aid in ready_ids:
			var r := GameState.offline_collect_animal(aid)
			if bool(r.get("ok", false)):
				total_items += int(r.get("quantity", 1))
		if total_items > 0 and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_status_label.text = "Semua hasil ternak diklaim (%d produk)! Jual di Toko Pak Budi." % total_items
		_render_content()
		return

	_busy = true
	_status_label.text = "Mengklaim semua hasil ternak..."
	var world_id := str(GameState.active_world.get("world_id", ""))
	var claimed_qty := 0
	for aid in ready_ids:
		var res := await NetworkManager.collect_animal(world_id, aid)
		if not is_inside_tree():
			return
		if res["ok"]:
			claimed_qty += int(res["data"].get("quantity", 1))
	_busy = false
	if claimed_qty > 0 and AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	_status_label.text = "Berhasil klaim %d produk ternak ke tas!" % claimed_qty
	await _fetch_from_server()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
