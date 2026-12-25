extends Control

## Toko NPC Pedagang Desa bergaya JRPG Pixel-Art Parchment & Kayu Hangat (T-012 + I-001 + I-007B).
## Memuat katalog harga dinamis dari server (dengan fallback aman saat offline),
## menampilkan panggung potret Pak Budi, balon dialog, kartu barang 2 kolom berikon piksel,
## jumlah dimiliki (Owned), tab Beli/Jual, dan tombol sumbang Kas Rumah.

signal closed
signal open_quests_requested(npc_key: String)

const MERCHANT_SPRITE_PATH: String = "res://assets/sprites/custom/npcs/merchant_pak_budi.png"

const OFFLINE_FALLBACK_ITEMS: Dictionary = {
	"turnip_seed": {"code": "turnip_seed", "name": "Bibit Lobak", "category": "seed", "buy_price": 15, "sell_price": 5, "is_shared_farm_product": false},
	"animal_feed": {"code": "animal_feed", "name": "Pakan Ternak", "category": "feed", "buy_price": 10, "sell_price": 4, "is_shared_farm_product": false},
	"health_potion_s": {"code": "health_potion_s", "name": "Health Potion (S)", "category": "consumable", "buy_price": 25, "sell_price": 10, "heal_hp": 60, "is_shared_farm_product": false},
	"revive_herb": {"code": "revive_herb", "name": "Revive Herb", "category": "consumable", "buy_price": 80, "sell_price": 30, "revive": true, "is_shared_farm_product": false},
	"wooden_sword": {"code": "wooden_sword", "name": "Wooden Sword", "category": "weapon", "slot": "weapon", "buy_price": 60, "sell_price": 25, "bonus_atk": 8, "is_shared_farm_product": false},
	"leather_tunic": {"code": "leather_tunic", "name": "Leather Tunic", "category": "armor", "slot": "armor", "buy_price": 70, "sell_price": 30, "bonus_def": 6, "is_shared_farm_product": false},
	"iron_blade": {"code": "iron_blade", "name": "Iron Blade", "category": "weapon", "slot": "weapon", "buy_price": 180, "sell_price": 75, "bonus_atk": 18, "is_shared_farm_product": false},
	"forest_staff": {"code": "forest_staff", "name": "Forest Staff", "category": "weapon", "slot": "weapon", "buy_price": 240, "sell_price": 100, "bonus_atk": 6, "bonus_matk": 24, "is_shared_farm_product": false},
	"guardian_mail": {"code": "guardian_mail", "name": "Guardian Mail", "category": "armor", "slot": "armor", "buy_price": 450, "sell_price": 180, "bonus_def": 20, "is_shared_farm_product": false},
	"turnip": {"code": "turnip", "name": "Lobak Panen", "category": "crop", "buy_price": 0, "sell_price": 35, "is_shared_farm_product": true},
	"egg": {"code": "egg", "name": "Telur Segar", "category": "animal_product", "buy_price": 0, "sell_price": 25, "is_shared_farm_product": true},
	"milk": {"code": "milk", "name": "Susu Sapi", "category": "animal_product", "buy_price": 0, "sell_price": 45, "is_shared_farm_product": true},
	"wool": {"code": "wool", "name": "Wol Domba", "category": "animal_product", "buy_price": 0, "sell_price": 40, "is_shared_farm_product": true},
	"oak_wood": {"code": "oak_wood", "name": "Kayu Ek", "category": "material", "buy_price": 0, "sell_price": 12, "is_shared_farm_product": false},
	"wild_herb_leaf": {"code": "wild_herb_leaf", "name": "Daun Herbal", "category": "material", "buy_price": 0, "sell_price": 14, "is_shared_farm_product": false},
	"silver_fish": {"code": "silver_fish", "name": "Ikan Perak", "category": "material", "buy_price": 0, "sell_price": 32, "is_shared_farm_product": false},
	"iron_ore": {"code": "iron_ore", "name": "Bijih Besi", "category": "material", "buy_price": 0, "sell_price": 24, "is_shared_farm_product": false},
	"raw_gem": {"code": "raw_gem", "name": "Kristal Mentah", "category": "material", "buy_price": 0, "sell_price": 70, "is_shared_farm_product": false},
	"turnip_soup": {"code": "turnip_soup", "name": "Sup Lobak", "category": "consumable", "buy_price": 0, "sell_price": 45, "is_shared_farm_product": false},
	"grilled_silver_fish": {"code": "grilled_silver_fish", "name": "Ikan Bakar", "category": "consumable", "buy_price": 0, "sell_price": 55, "is_shared_farm_product": false},
	"ancient_relic_blade": {"code": "ancient_relic_blade", "name": "Relic Blade", "category": "weapon", "slot": "weapon", "buy_price": 0, "sell_price": 500, "bonus_atk": 42, "bonus_matk": 15, "is_shared_farm_product": false},
}

const CATEGORY_ORDER: Dictionary = {
	"seed": 0,
	"feed": 1,
	"consumable": 2,
	"weapon": 3,
	"armor": 4,
}

# Referensi UI dinamis
var _top_gold_label: Label = null
var _ribbon_title: Label = null
var _speech_label: Label = null
var _merchant_stage: _MerchantPortraitStage = null
var _household_plate_label: Label = null
var _donate_button: Button = null
var _buy_tab_btn: Button = null
var _sell_tab_btn: Button = null
var _quest_shortcut_btn: Button = null
var _source_badge_label: Label = null
var _cards_grid: GridContainer = null
var _empty_label: Label = null
var _close_button: Button = null

var _active_tab: String = "buy"
var _sellable_inventory: Array = []
var _owned_counts: Dictionary = {}
var _item_catalog: Dictionary = {}
var _shop_buy_items: Array = []
var _catalog_source: String = "offline"
var _busy: bool = false
var _bob_time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_cozy_layout()
	visibility_changed.connect(_on_visibility_changed)
	GameState.economy_updated.connect(_on_economy_synced)
	GameState.housing_changed.connect(_on_economy_synced_empty)
	GameState.quests_updated.connect(_on_quests_changed)
	_use_offline_fallback_catalog()
	_sync_owned_counts_from_local()
	_switch_tab("buy")
	_update_gold_plates()
	_update_quest_shortcut_label()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			_on_close_pressed()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _merchant_stage == null:
		return
	_bob_time += delta * 2.4
	_merchant_stage.set_bob_offset(sin(_bob_time) * 1.1)


func _build_cozy_layout() -> void:
	# 1. Backdrop gelap hangat
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.08, 0.05, 0.04, 0.64)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	# 2. Badge Gold Pribadi di kanan atas (seperti 2,575 di referensi)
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
	_top_gold_label.text = "150 G"
	_top_gold_label.add_theme_font_size_override("font_size", 7)
	_top_gold_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	gold_row.add_child(_top_gold_label)

	# 3. Bingkai Perkamen & Kayu Berukir Utama (444 x 222 px)
	var frame := CozyUiThemeHelper.create_parchment_frame(self, Vector2(18, 20), Vector2(444, 222))

	# 4. Pita Judul Atas tumpang tindih
	var ribbon := CozyUiThemeHelper.create_top_ribbon(self, 240.0, 7.0, 198.0, "Toko Desa — Pak Budi")
	_ribbon_title = ribbon["label"] as Label

	# 5. Area Konten 2 Kolom
	var content_row := HBoxContainer.new()
	content_row.name = "ContentColumns"
	content_row.position = Vector2(10, 12)
	content_row.size = Vector2(424, 202)
	content_row.add_theme_constant_override("separation", 8)
	frame.add_child(content_row)

	_build_left_merchant_column(content_row)
	_build_right_catalog_column(content_row)

	# 6. Tombol Keluar terakota mengambang di bawah tengah bingkai
	_close_button = Button.new()
	_close_button.name = "ExitButton"
	_close_button.text = "Keluar"
	_close_button.position = Vector2(202, 246)
	_close_button.size = Vector2(76, 18)
	CozyUiThemeHelper.style_terracotta_button(_close_button, 8)
	_close_button.pressed.connect(_on_close_pressed)
	add_child(_close_button)


func _build_left_merchant_column(parent_row: HBoxContainer) -> void:
	var left_col := VBoxContainer.new()
	left_col.name = "LeftMerchant"
	left_col.custom_minimum_size = Vector2(128, 202)
	left_col.add_theme_constant_override("separation", 3)
	parent_row.add_child(left_col)

	# Balon dialog Pak Budi
	var bubble := CozyUiThemeHelper.create_speech_bubble(left_col, Vector2(128, 30))
	_speech_label = bubble["label"] as Label
	_speech_label.text = "Harga pas & ramah!\nMau beli atau jual?"

	# Panggung Potret Pak Budi di dalam Toko Desa
	var portrait_frame := Panel.new()
	portrait_frame.name = "MerchantPortraitFrame"
	portrait_frame.custom_minimum_size = Vector2(128, 92)
	portrait_frame.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#362621"), CozyUiThemeHelper.COL_WOOD_DARK, 2, 1, 0, 0)
	)
	left_col.add_child(portrait_frame)

	_merchant_stage = _MerchantPortraitStage.new()
	_merchant_stage.position = Vector2(2, 2)
	_merchant_stage.size = Vector2(124, 88)
	_merchant_stage.clip_contents = true
	portrait_frame.add_child(_merchant_stage)

	# Plat 1: Nama Pedagang
	var plate_name := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(128, 21))
	var name_lbl := Label.new()
	name_lbl.text = "Pedagang Pak Budi"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 7)
	name_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	plate_name.add_child(name_lbl)

	# Plat 2: Kas Rumah Bersama (mirip "Guild Funds" di referensi!)
	var plate_funds := CozyUiThemeHelper.create_slate_plate(left_col, Vector2(128, 21))
	_household_plate_label = Label.new()
	_household_plate_label.text = "Kas Rumah: 0 G"
	_household_plate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_household_plate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_household_plate_label.add_theme_font_size_override("font_size", 7)
	_household_plate_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	plate_funds.add_child(_household_plate_label)

	# Tombol Sumbang 25G ke Kas Rumah
	_donate_button = Button.new()
	_donate_button.text = "Sumbang 25G ke Kas"
	_donate_button.custom_minimum_size = Vector2(128, 20)
	CozyUiThemeHelper.style_terracotta_button(_donate_button, 7)
	_donate_button.pressed.connect(_on_donate_pressed)
	left_col.add_child(_donate_button)


func _build_right_catalog_column(parent_row: HBoxContainer) -> void:
	var right_col := VBoxContainer.new()
	right_col.name = "RightCatalog"
	right_col.custom_minimum_size = Vector2(288, 202)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 4)
	parent_row.add_child(right_col)

	# Baris Tab Beli / Jual + Badge sumber katalog (Server / Offline)
	var tab_row := HBoxContainer.new()
	tab_row.custom_minimum_size = Vector2(288, 18)
	tab_row.add_theme_constant_override("separation", 4)
	right_col.add_child(tab_row)

	_buy_tab_btn = Button.new()
	_buy_tab_btn.text = "Beli Item"
	_buy_tab_btn.custom_minimum_size = Vector2(82, 18)
	_buy_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_tab_btn.pressed.connect(_switch_tab.bind("buy"))
	tab_row.add_child(_buy_tab_btn)

	_sell_tab_btn = Button.new()
	_sell_tab_btn.text = "Jual Item"
	_sell_tab_btn.custom_minimum_size = Vector2(82, 18)
	_sell_tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_tab_btn.pressed.connect(_switch_tab.bind("sell"))
	tab_row.add_child(_sell_tab_btn)

	_quest_shortcut_btn = Button.new()
	_quest_shortcut_btn.text = "Misi"
	_quest_shortcut_btn.custom_minimum_size = Vector2(54, 18)
	CozyUiThemeHelper.style_slate_button(_quest_shortcut_btn, 7)
	_quest_shortcut_btn.pressed.connect(_on_open_pak_budi_quests)
	tab_row.add_child(_quest_shortcut_btn)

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

	# Scroll Container untuk Grid 2 Kolom Kartu Barang
	var scroll := ScrollContainer.new()
	scroll.name = "CardsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(scroll)

	var scroll_vbox := VBoxContainer.new()
	scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(scroll_vbox)

	_cards_grid = GridContainer.new()
	_cards_grid.name = "ItemCardsGrid"
	_cards_grid.columns = 2
	_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_grid.add_theme_constant_override("h_separation", 5)
	_cards_grid.add_theme_constant_override("v_separation", 5)
	scroll_vbox.add_child(_cards_grid)

	_empty_label = Label.new()
	_empty_label.visible = false
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.add_theme_font_size_override("font_size", 7)
	_empty_label.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_INK)
	scroll_vbox.add_child(_empty_label)


func _on_visibility_changed() -> void:
	if visible:
		_set_speech("Harga pas & ramah!\nMau beli atau jual?")
		_update_quest_shortcut_label()
		_refresh_catalog_and_view()


func _on_quests_changed(_payload: Dictionary) -> void:
	_update_quest_shortcut_label()


func _update_quest_shortcut_label() -> void:
	if _quest_shortcut_btn == null:
		return
	var pending := GameState.get_pending_quest_count_for_npc("pak_budi")
	_quest_shortcut_btn.text = "Misi (!)" if pending > 0 else "Misi"


func _on_open_pak_budi_quests() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	visible = false
	open_quests_requested.emit("pak_budi")


func _on_economy_synced(_payload: Dictionary) -> void:
	if visible:
		_update_gold_plates()
		if _active_tab == "buy":
			_build_shop_cards()


func _on_economy_synced_empty() -> void:
	if visible:
		_update_gold_plates()


func _set_speech(msg: String) -> void:
	if _speech_label != null:
		_speech_label.text = msg


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	if tab_name == "buy":
		CozyUiThemeHelper.style_terracotta_button(_buy_tab_btn, 7)
		CozyUiThemeHelper.style_slate_button(_sell_tab_btn, 7)
		_build_shop_cards()
	else:
		CozyUiThemeHelper.style_slate_button(_buy_tab_btn, 7)
		CozyUiThemeHelper.style_terracotta_button(_sell_tab_btn, 7)
		_refresh_sell_inventory()
	if AudioManager.has_method("play_named_sfx") and visible:
		AudioManager.play_named_sfx("ui_click")


func _sync_owned_counts_from_local() -> void:
	_owned_counts.clear()
	if _get_active_world_id().is_empty():
		for code_k in GameState.offline_ranch_bag.keys():
			var q := int(GameState.offline_ranch_bag[code_k])
			if q > 0:
				_owned_counts[str(code_k)] = q
		return
	for row in GameState.personal_inventory_snapshot:
		if typeof(row) == TYPE_DICTIONARY:
			var code := str((row as Dictionary).get("item_code", ""))
			var q := int((row as Dictionary).get("quantity", 0))
			if not code.is_empty() and q > 0:
				_owned_counts[code] = q


func _refresh_catalog_and_view() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_use_offline_fallback_catalog()
		_sync_owned_counts_from_local()
		_update_gold_plates()
		if _active_tab == "buy":
			_build_shop_cards()
		else:
			_refresh_sell_inventory()
		return

	_set_speech("Sebentar ya, mengecek\nharga barang terbaru...")
	var cat_res := await NetworkManager.get_shop_catalog(world_id)
	if not is_inside_tree():
		return
	if cat_res["ok"] and typeof(cat_res["data"]) == TYPE_DICTIONARY:
		var data: Dictionary = cat_res["data"]
		var buy_list: Variant = data.get("buy_items", [])
		var all_items := GameState.extract_items_catalog(data)
		if not all_items.is_empty():
			_item_catalog = all_items
			GameState.master_items_catalog = all_items.duplicate(true)
		if typeof(buy_list) == TYPE_ARRAY and not (buy_list as Array).is_empty():
			_shop_buy_items = (buy_list as Array).duplicate(true)
			GameState.shop_catalog_cache = _shop_buy_items.duplicate(true)
			_catalog_source = "server"
		else:
			_rebuild_buy_list_from_catalog(_item_catalog)
			_catalog_source = "server"
		if data.has("personal_gold"):
			GameState.self_character["personal_gold"] = int(data["personal_gold"])
			GameState.offline_personal_gold = int(data["personal_gold"])
		if data.has("household_gold"):
			GameState.active_world["household_gold"] = int(data["household_gold"])
		_set_speech("Harga pas & ramah!\nMau beli atau jual?")
	else:
		await _ensure_item_catalog_from_master()
		if not is_inside_tree():
			return
		if not _item_catalog.is_empty():
			_rebuild_buy_list_from_catalog(_item_catalog)
			_catalog_source = "server"
			_set_speech("Harga pas & ramah!\nMau beli atau jual?")
		else:
			_use_offline_fallback_catalog()
			_set_speech("Katalog lokal dipakai\n(server tak terjangkau).")

	# Ambil juga stok tas agar badge "Dimiliki" akurat di tab Beli maupun Jual
	var st_res := await NetworkManager.get_storage(world_id)
	if not is_inside_tree():
		return
	if st_res["ok"] and typeof(st_res["data"]) == TYPE_DICTIONARY:
		_sellable_inventory = (st_res["data"] as Dictionary).get("personal_inventory", [])
		GameState.personal_inventory_snapshot = _sellable_inventory.duplicate(true)
	_sync_owned_counts_from_local()

	_update_gold_plates()
	if _active_tab == "buy":
		_build_shop_cards()
	else:
		_build_sell_cards()


func _ensure_item_catalog_from_master() -> void:
	if not GameState.master_items_catalog.is_empty():
		_item_catalog = GameState.master_items_catalog.duplicate(true)
		return
	var cfg_res := await NetworkManager.get_master_config()
	if not is_inside_tree():
		return
	if cfg_res["ok"]:
		var extracted := GameState.extract_items_catalog(cfg_res["data"])
		if not extracted.is_empty():
			_item_catalog = extracted
			GameState.master_items_catalog = extracted.duplicate(true)


func _use_offline_fallback_catalog() -> void:
	_item_catalog = OFFLINE_FALLBACK_ITEMS.duplicate(true)
	_rebuild_buy_list_from_catalog(_item_catalog)
	_catalog_source = "offline"


func _rebuild_buy_list_from_catalog(catalog: Dictionary) -> void:
	var list: Array = []
	for code_k in catalog.keys():
		var meta: Variant = catalog[code_k]
		if typeof(meta) != TYPE_DICTIONARY:
			continue
		var m := meta as Dictionary
		var price := int(m.get("buy_price", 0))
		if price <= 0:
			continue
		var entry := m.duplicate(true)
		entry["code"] = str(m.get("code", code_k))
		list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ca := int(CATEGORY_ORDER.get(str(a.get("category", "")), 99))
		var cb := int(CATEGORY_ORDER.get(str(b.get("category", "")), 99))
		if ca != cb:
			return ca < cb
		var pa := int(a.get("buy_price", 0))
		var pb := int(b.get("buy_price", 0))
		if pa != pb:
			return pa < pb
		return str(a.get("code", "")) < str(b.get("code", ""))
	)
	_shop_buy_items = list


func _format_stat_tag(item: Dictionary) -> String:
	var tags: Array[String] = []
	var atk := int(item.get("bonus_atk", 0))
	var matk := int(item.get("bonus_matk", 0))
	var def_b := int(item.get("bonus_def", 0))
	var heal := int(item.get("heal_hp", 0))
	if atk > 0:
		tags.append("+%d ATK" % atk)
	if matk > 0:
		tags.append("+%d MATK" % matk)
	if def_b > 0:
		tags.append("+%d DEF" % def_b)
	if heal > 0:
		tags.append("+%d HP" % heal)
	if bool(item.get("revive", false)):
		tags.append("Revive")
	if not tags.is_empty():
		return " ".join(tags)
	match str(item.get("category", "")):
		"seed":
			return "Bibit Kebun"
		"feed":
			return "Pakan Ternak"
		"crop":
			return "Panen → Kas"
		"animal_product":
			return "Ternak → Kas"
		"material":
			return "Bahan Craft"
		_:
			return "Perlengkapan"


func _get_sell_meta(item_code: String) -> Dictionary:
	if _item_catalog.has(item_code):
		return _item_catalog[item_code]
	if OFFLINE_FALLBACK_ITEMS.has(item_code):
		return OFFLINE_FALLBACK_ITEMS[item_code]
	return {"name": item_code.replace("_", " ").capitalize(), "sell_price": 0, "is_shared_farm_product": false}


func _clear_cards() -> void:
	for child in _cards_grid.get_children():
		child.queue_free()


func _build_shop_cards() -> void:
	_clear_cards()
	if _shop_buy_items.is_empty():
		_empty_label.visible = true
		_empty_label.text = "(Memuat katalog barang toko...)"
		return
	_empty_label.visible = false

	GameState.ensure_self_character_defaults()
	var player_gold: int = int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))

	for item_var in _shop_buy_items:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item := item_var as Dictionary
		var code := str(item.get("code", ""))
		var item_name := str(item.get("name", code))
		var price := int(item.get("buy_price", 0))
		var owned := int(_owned_counts.get(code, 0))
		var stat_tag := _format_stat_tag(item)
		var can_afford := player_gold >= price

		_create_item_card(
			code,
			item_name,
			stat_tag,
			owned,
			"Beli",
			price,
			can_afford and not _busy,
			can_afford,
			"",
			_on_buy_pressed.bind(code, item_name)
		)


func _refresh_sell_inventory() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_sellable_inventory = []
		for code_k in GameState.offline_ranch_bag.keys():
			var q := int(GameState.offline_ranch_bag[code_k])
			if q > 0:
				_sellable_inventory.append({"item_code": str(code_k), "quantity": q})
		_sync_owned_counts_from_local()
		_build_sell_cards()
		return

	_set_speech("Melihat isi tasmu...\nBarang mana mau dijual?")
	if _item_catalog.is_empty():
		await _ensure_item_catalog_from_master()
	var res := await NetworkManager.get_storage(world_id)
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		return
	var data: Dictionary = res["data"]
	_sellable_inventory = data.get("personal_inventory", [])
	GameState.personal_inventory_snapshot = _sellable_inventory.duplicate(true)
	_sync_owned_counts_from_local()
	_set_speech("Pilih barang yang mau\nkamu jual ke toko!")
	if _active_tab == "sell":
		_build_sell_cards()


func _build_sell_cards() -> void:
	_clear_cards()
	var shown := 0
	for item_var in _sellable_inventory:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item := item_var as Dictionary
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		if qty <= 0:
			continue
		var meta := _get_sell_meta(code)
		var sell_price := int(meta.get("sell_price", 0))
		var item_name := str(meta.get("name", code))
		var is_shared_crop := bool(meta.get("is_shared_farm_product", false))
		var wallet_tag := "→ Kas" if is_shared_crop else "→ Pribadi"

		_create_item_card(
			code,
			item_name,
			_format_stat_tag(meta),
			qty,
			"Jual",
			sell_price,
			(sell_price > 0) and not _busy,
			sell_price > 0,
			wallet_tag,
			_on_sell_pressed.bind(code, item_name)
		)
		shown += 1

	_empty_label.visible = (shown == 0)
	if shown == 0:
		_empty_label.text = "Tas pribadi belum memiliki barang untuk dijual.\nPanen kebun, ternak, atau jelajah hutan dulu!"


func _create_item_card(
	item_code: String,
	item_name: String,
	subtitle: String,
	owned_qty: int,
	action_label: String,
	price: int,
	btn_enabled: bool,
	price_positive: bool,
	wallet_hint: String,
	on_action: Callable
) -> void:
	## Kartu barang ala referensi Magic Shop: ikon piksel + kotak nama + strip Dimiliki + strip harga & tombol terakota.
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(134, 62)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_CARD, CozyUiThemeHelper.COL_WOOD_DARK, 2, 1, 4, 3)
	)
	_cards_grid.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	card.add_child(vbox)

	# Baris 1: Slot Ikon Piksel + Kotak Nama & Stat
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 4)
	vbox.add_child(top_row)

	var icon_box := Panel.new()
	icon_box.custom_minimum_size = Vector2(22, 22)
	icon_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(Color("#363038"), CozyUiThemeHelper.COL_WOOD_LIGHT, 1, 1, 0, 0)
	)
	top_row.add_child(icon_box)

	var icon_view := _ShopItemIcon.new()
	icon_view.setup(item_code)
	icon_view.position = Vector2(1, 1)
	icon_view.size = Vector2(20, 20)
	icon_box.add_child(icon_view)

	var name_box := PanelContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.custom_minimum_size = Vector2(0, 22)
	name_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_BG, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 3, 1)
	)
	top_row.add_child(name_box)

	var name_vbox := VBoxContainer.new()
	name_vbox.add_theme_constant_override("separation", 0)
	name_box.add_child(name_vbox)

	var name_lbl := Label.new()
	name_lbl.text = item_name
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_font_size_override("font_size", 6)
	name_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM)
	name_vbox.add_child(name_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.add_theme_font_size_override("font_size", 5)
	sub_lbl.add_theme_color_override("font_color", Color("#b8e6d0"))
	name_vbox.add_child(sub_lbl)

	# Baris 2: Strip Dimiliki (mirip "Owned 5" di referensi!)
	var owned_box := PanelContainer.new()
	owned_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 4, 1)
	)
	vbox.add_child(owned_box)

	var owned_row := HBoxContainer.new()
	owned_row.add_theme_constant_override("separation", 4)
	owned_box.add_child(owned_row)

	var owned_key := Label.new()
	owned_key.text = "Dimiliki"
	owned_key.add_theme_font_size_override("font_size", 6)
	owned_key.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD)
	owned_row.add_child(owned_key)

	var owned_val := Label.new()
	owned_val.text = "%d" % owned_qty
	owned_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	owned_val.add_theme_font_size_override("font_size", 6)
	owned_val.add_theme_color_override(
		"font_color",
		CozyUiThemeHelper.COL_TEXT_CREAM if owned_qty > 0 else CozyUiThemeHelper.COL_TEXT_MUTED
	)
	owned_row.add_child(owned_val)

	if not wallet_hint.is_empty():
		var w_lbl := Label.new()
		w_lbl.text = wallet_hint
		w_lbl.add_theme_font_size_override("font_size", 5)
		w_lbl.add_theme_color_override("font_color", Color("#ffd859") if wallet_hint.find("Kas") >= 0 else CozyUiThemeHelper.COL_TEXT_MUTED)
		owned_row.add_child(w_lbl)

	# Baris 3: Strip Harga + Tombol Terakota Beli/Jual
	var price_row := HBoxContainer.new()
	price_row.add_theme_constant_override("separation", 3)
	vbox.add_child(price_row)

	var price_box := PanelContainer.new()
	price_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_box.add_theme_stylebox_override(
		"panel",
		CozyUiThemeHelper.make_box(CozyUiThemeHelper.COL_SLATE_INNER, CozyUiThemeHelper.COL_WOOD_MID, 1, 1, 4, 1)
	)
	price_row.add_child(price_box)

	var p_hbox := HBoxContainer.new()
	p_hbox.add_theme_constant_override("separation", 3)
	price_box.add_child(p_hbox)

	var p_dot := Label.new()
	p_dot.text = "●"
	p_dot.add_theme_font_size_override("font_size", 6)
	p_dot.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_GOLD if price_positive else Color("#ff8f73"))
	p_hbox.add_child(p_dot)

	var p_lbl := Label.new()
	p_lbl.text = ("%d G" % price) if price > 0 else "Tdk dijual"
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_lbl.add_theme_font_size_override("font_size", 6)
	p_lbl.add_theme_color_override("font_color", CozyUiThemeHelper.COL_TEXT_CREAM if price_positive else Color("#ff9d82"))
	p_hbox.add_child(p_lbl)

	var act_btn := Button.new()
	act_btn.text = action_label
	act_btn.custom_minimum_size = Vector2(36, 15)
	act_btn.disabled = not btn_enabled
	CozyUiThemeHelper.style_terracotta_button(act_btn, 6)
	act_btn.pressed.connect(on_action)
	price_row.add_child(act_btn)


func _update_gold_plates() -> void:
	if _top_gold_label == null:
		return
	GameState.ensure_self_character_defaults()
	var p_gold: int = int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
	var h_gold: int = GameState.get_household_gold()
	_top_gold_label.text = "%d G" % p_gold
	_household_plate_label.text = "Kas Rumah: %d G" % h_gold
	_source_badge_label.text = "Server" if _catalog_source == "server" else "Offline"
	_source_badge_label.add_theme_color_override(
		"font_color",
		Color("#7ef2b8") if _catalog_source == "server" else CozyUiThemeHelper.COL_TEXT_MUTED
	)


func refresh_gold() -> void:
	_update_gold_plates()
	if visible and _active_tab == "buy" and _catalog_source != "server" and not _get_active_world_id().is_empty():
		_refresh_catalog_and_view()
	elif visible and _active_tab == "buy":
		_sync_owned_counts_from_local()
		_build_shop_cards()
	elif _active_tab == "sell":
		_refresh_sell_inventory()


func _on_buy_pressed(item_code: String, item_name: String) -> void:
	if _busy:
		return
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		GameState.ensure_self_character_defaults()
		var meta := _get_sell_meta(item_code)
		var price := int(meta.get("buy_price", 0))
		if price <= 0:
			_set_speech("Maaf, barang ini\ntidak dijual ya.")
			return
		var cur_p := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
		if cur_p < price:
			_set_speech("Gold belum cukup!\nButuh %d G." % price)
			return
		cur_p -= price
		GameState.self_character["personal_gold"] = cur_p
		GameState.offline_personal_gold = cur_p
		GameState.offline_ranch_bag[item_code] = int(GameState.offline_ranch_bag.get(item_code, 0)) + 1
		if item_code == "health_potion_s" and GameState.quick_slots.size() > 0:
			GameState.quick_slots[0]["qty"] = mini(9, int(GameState.quick_slots[0].get("qty", 0)) + 1)
			GameState.quick_slots_changed.emit()
		_set_speech("Terbeli %s!\n(-%d G • Terima kasih!)" % [item_name, price])
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("ui_click")
		_sync_owned_counts_from_local()
		_update_gold_plates()
		_build_shop_cards()
		return

	_busy = true
	_set_speech("Memproses pembelian\n%s..." % item_name)
	var res := await NetworkManager.shop_buy(world_id, item_code, 1, false)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		return

	var data: Dictionary = res["data"]
	var total_cost := int(data.get("total_cost", 0))
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	_owned_counts[item_code] = int(_owned_counts.get(item_code, 0)) + 1
	_set_speech("Terbeli %s!\n(-%d G • Terima kasih!)" % [item_name, total_cost])
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_update_gold_plates()
	_build_shop_cards()


func _on_sell_pressed(item_code: String, item_name: String) -> void:
	if _busy:
		return
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var cur_qty := int(GameState.offline_ranch_bag.get(item_code, 0))
		if cur_qty <= 0:
			return
		var meta := _get_sell_meta(item_code)
		var price := int(meta.get("sell_price", 0))
		if price <= 0:
			return
		GameState.offline_ranch_bag[item_code] = cur_qty - 1
		var is_shared := bool(meta.get("is_shared_farm_product", false))
		if is_shared:
			GameState.set_household_gold(GameState.get_household_gold() + price)
		else:
			var np := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold)) + price
			GameState.self_character["personal_gold"] = np
			GameState.offline_personal_gold = np
		var dest := "Kas Rumah" if is_shared else "Gold Pribadi"
		_set_speech("Mantap! %s\n+%d G ke %s!" % [item_name, price, dest])
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		refresh_gold()
		return

	_busy = true
	_set_speech("Menjual %s..." % item_name)
	var res := await NetworkManager.shop_sell(world_id, item_code, 1)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		return

	var data: Dictionary = res["data"]
	var earned := int(data.get("total_earned", 0))
	var wallet_type := str(data.get("wallet_type", "personal"))
	var dest_label := "Kas Rumah" if wallet_type == "household" else "Gold Pribadi"
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	_set_speech("Mantap! %s\n+%d G ke %s!" % [item_name, earned, dest_label])
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	refresh_gold()


func _on_donate_pressed() -> void:
	if _busy:
		return
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var off_res := GameState.offline_donate_to_household(25)
		if bool(off_res.get("ok", false)):
			_set_speech("Kompak! +25 G masuk\nke Kas Rumah Bersama!")
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
		else:
			_set_speech(str(off_res.get("message", "Gold kurang untuk sumbang.")))
		_update_gold_plates()
		if _active_tab == "buy":
			_build_shop_cards()
		return

	_busy = true
	_set_speech("Menyumbang 25 G\nke Kas Rumah...")
	var res := await NetworkManager.economy_donate(world_id, 25)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		_set_speech(str(res["error_message"]))
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	_set_speech("Kompak! +25 G masuk\nke Kas Rumah Bersama!")
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_update_gold_plates()
	if _active_tab == "buy":
		_build_shop_cards()


func _on_close_pressed() -> void:
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	visible = false
	closed.emit()


class _MerchantPortraitStage extends Control:
	## Panggung interior Toko Desa Pak Budi dengan rak ramuan/barang, meja konter kayu, & sprite Pak Budi.
	var _merchant_sprite: Sprite2D = null
	var _base_y: float = 46.0

	func _ready() -> void:
		_merchant_sprite = Sprite2D.new()
		_merchant_sprite.name = "PakBudiSprite"
		if ResourceLoader.exists(MERCHANT_SPRITE_PATH):
			_merchant_sprite.texture = load(MERCHANT_SPRITE_PATH) as Texture2D
		_merchant_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_merchant_sprite.scale = Vector2(0.35, 0.35)
		_merchant_sprite.position = Vector2(62.0, _base_y)
		add_child(_merchant_sprite)

	func set_bob_offset(bob_px: float) -> void:
		if _merchant_sprite != null:
			_merchant_sprite.position.y = _base_y + bob_px

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Dinding kayu toko hangat
		draw_rect(Rect2(0, 0, w, h), Color("#4a3328"))
		for x in range(0, int(w), 14):
			draw_rect(Rect2(x, 0, 1, h - 18), Color("#3b271e"))
		# Rak botol ramuan di kiri
		draw_rect(Rect2(6, 14, 30, 3), Color("#7d4f32"))
		draw_rect(Rect2(9, 8, 4, 6), Color("#e05353"))
		draw_rect(Rect2(15, 7, 5, 7), Color("#46b87a"))
		draw_rect(Rect2(22, 9, 4, 5), Color("#5896e0"))
		draw_rect(Rect2(28, 7, 4, 7), Color("#e8b84a"))
		draw_rect(Rect2(6, 30, 26, 3), Color("#7d4f32"))
		draw_rect(Rect2(10, 24, 6, 6), Color("#c2894c"))
		draw_rect(Rect2(19, 25, 5, 5), Color("#a86be0"))
		# Lentera gantung hangat di kanan atas
		draw_rect(Rect2(w - 22, 0, 2, 10), Color("#2c1810"))
		draw_rect(Rect2(w - 26, 10, 10, 11), Color("#6f4226"))
		draw_rect(Rect2(w - 24, 12, 6, 7), Color("#ffd866"))
		draw_circle(Vector2(w - 21, 16), 16.0, Color(1.0, 0.78, 0.35, 0.14))
		# Meja konter kayu di bagian bawah
		draw_rect(Rect2(0, h - 18, w, 2), Color("#2c1810"))
		draw_rect(Rect2(0, h - 16, w, 4), Color("#b57c4b"))
		draw_rect(Rect2(0, h - 12, w, 12), Color("#7d4e30"))
		draw_rect(Rect2(0, h - 6, w, 1), Color("#5e3821"))


class _ShopItemIcon extends Control:
	## Ikon piksel 20x20 per item: memakai sprite senjata asli dari WeaponVisualHelper atau ikon piksel kustom tajam.
	var _item_code: String = ""
	var _weapon_sprite: Sprite2D = null

	func setup(code: String) -> void:
		_item_code = code
		if WeaponVisualHelper.WEAPON_PATHS.has(code):
			_weapon_sprite = Sprite2D.new()
			_weapon_sprite.texture = WeaponVisualHelper.get_weapon_texture(code)
			_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_weapon_sprite.position = Vector2(10, 10)
			_weapon_sprite.scale = Vector2(0.85, 0.85)
			add_child(_weapon_sprite)
		queue_redraw()

	func _draw() -> void:
		if _weapon_sprite != null:
			return
		var ink := Color("#241510")
		match _item_code:
			"turnip_seed":
				# Kantong bibit + tunas hijau
				draw_rect(Rect2(5, 8, 10, 9), ink)
				draw_rect(Rect2(6, 9, 8, 7), Color("#c9985a"))
				draw_rect(Rect2(7, 11, 6, 2), Color("#8f5b30"))
				draw_rect(Rect2(8, 4, 4, 4), Color("#49b658"))
				draw_rect(Rect2(6, 5, 3, 2), Color("#70d66d"))
			"animal_feed":
				# Ikat jerami / pakan ternak emas
				draw_rect(Rect2(3, 6, 14, 9), ink)
				draw_rect(Rect2(4, 7, 12, 7), Color("#e0b248"))
				draw_rect(Rect2(5, 8, 10, 2), Color("#f5d472"))
				draw_rect(Rect2(8, 7, 2, 7), Color("#b84336"))
				draw_rect(Rect2(12, 7, 2, 7), Color("#b84336"))
			"health_potion_s":
				# Botol ramuan merah berkilau
				draw_rect(Rect2(8, 3, 4, 3), Color("#b07846"))
				draw_rect(Rect2(7, 6, 6, 2), Color("#d7e8f5"))
				draw_rect(Rect2(5, 8, 10, 9), ink)
				draw_rect(Rect2(6, 9, 8, 7), Color("#d93c46"))
				draw_rect(Rect2(7, 10, 3, 3), Color("#ff8a92"))
			"revive_herb":
				# Daun herbal kebangkitan bercahaya
				draw_rect(Rect2(9, 12, 2, 5), Color("#3f8740"))
				draw_rect(Rect2(4, 6, 6, 6), Color("#49c26b"))
				draw_rect(Rect2(10, 5, 6, 6), Color("#6be687"))
				draw_rect(Rect2(8, 3, 4, 4), Color("#b8ff9e"))
			"leather_tunic":
				# Tunik kulit coklat
				draw_rect(Rect2(4, 4, 12, 12), ink)
				draw_rect(Rect2(5, 5, 10, 10), Color("#9e6238"))
				draw_rect(Rect2(7, 5, 6, 3), Color("#c98a55"))
				draw_rect(Rect2(5, 11, 10, 2), Color("#59351e"))
			"guardian_mail":
				# Zirah baja berkilau emas
				draw_rect(Rect2(4, 4, 12, 12), ink)
				draw_rect(Rect2(5, 5, 10, 10), Color("#7d8ea8"))
				draw_rect(Rect2(6, 6, 8, 4), Color("#b8cbe0"))
				draw_rect(Rect2(9, 6, 2, 8), Color("#ffd859"))
			"turnip":
				# Lobak ungu-putih segar
				draw_rect(Rect2(7, 3, 6, 4), Color("#4ab857"))
				draw_rect(Rect2(5, 7, 10, 9), ink)
				draw_rect(Rect2(6, 8, 8, 4), Color("#a657b8"))
				draw_rect(Rect2(6, 12, 8, 3), Color("#f2ece1"))
			"egg":
				draw_rect(Rect2(6, 5, 8, 11), ink)
				draw_rect(Rect2(7, 6, 6, 9), Color("#f7eed8"))
				draw_rect(Rect2(8, 7, 2, 3), Color.WHITE)
			"milk":
				draw_rect(Rect2(7, 3, 6, 3), Color("#c94c4c"))
				draw_rect(Rect2(6, 6, 8, 11), ink)
				draw_rect(Rect2(7, 7, 6, 9), Color("#e6f2fa"))
				draw_rect(Rect2(7, 10, 6, 3), Color("#5996d9"))
			"wool":
				draw_rect(Rect2(4, 6, 12, 9), ink)
				draw_rect(Rect2(5, 7, 10, 7), Color("#f5f2eb"))
				draw_rect(Rect2(7, 5, 6, 3), Color.WHITE)
			"oak_wood":
				draw_rect(Rect2(3, 7, 14, 7), ink)
				draw_rect(Rect2(4, 8, 12, 5), Color("#8f5932"))
				draw_rect(Rect2(13, 8, 3, 5), Color("#d4a36a"))
			"silver_fish":
				draw_rect(Rect2(4, 7, 10, 6), Color("#8ec4e6"))
				draw_rect(Rect2(14, 6, 3, 8), Color("#6398bd"))
				draw_rect(Rect2(6, 9, 2, 2), ink)
			"iron_ore":
				draw_rect(Rect2(4, 6, 12, 9), ink)
				draw_rect(Rect2(5, 7, 10, 7), Color("#6d727d"))
				draw_rect(Rect2(7, 8, 4, 3), Color("#b4bfd1"))
			"raw_gem":
				draw_rect(Rect2(6, 4, 8, 12), Color("#46c7e8"))
				draw_rect(Rect2(8, 6, 4, 7), Color("#b0f4ff"))
			"turnip_soup", "grilled_silver_fish":
				draw_rect(Rect2(4, 9, 12, 7), ink)
				draw_rect(Rect2(5, 10, 10, 5), Color("#9e5a36"))
				draw_rect(Rect2(6, 9, 8, 3), Color("#f0be59"))
			_:
				draw_rect(Rect2(5, 5, 10, 10), ink)
				draw_rect(Rect2(6, 6, 8, 8), Color("#d6a55e"))
