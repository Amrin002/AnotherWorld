extends Control

## Toko NPC Pedagang Desa — Katalog Dinamis Server + Fallback Offline (Tiket T-012 + I-001 + I-007B).

signal closed

const OFFLINE_FALLBACK_ITEMS: Dictionary = {
	"turnip_seed": {"code": "turnip_seed", "name": "Bibit Lobak (Turnip)", "category": "seed", "buy_price": 15, "sell_price": 5, "is_shared_farm_product": false},
	"animal_feed": {"code": "animal_feed", "name": "Pakan Ternak", "category": "feed", "buy_price": 10, "sell_price": 4, "is_shared_farm_product": false},
	"health_potion_s": {"code": "health_potion_s", "name": "Health Potion (S)", "category": "consumable", "buy_price": 25, "sell_price": 10, "heal_hp": 60, "is_shared_farm_product": false},
	"revive_herb": {"code": "revive_herb", "name": "Revive Herb", "category": "consumable", "buy_price": 80, "sell_price": 30, "revive": true, "is_shared_farm_product": false},
	"wooden_sword": {"code": "wooden_sword", "name": "Wooden Sword", "category": "weapon", "slot": "weapon", "buy_price": 60, "sell_price": 25, "bonus_atk": 8, "is_shared_farm_product": false},
	"leather_tunic": {"code": "leather_tunic", "name": "Leather Tunic", "category": "armor", "slot": "armor", "buy_price": 70, "sell_price": 30, "bonus_def": 6, "is_shared_farm_product": false},
	"iron_blade": {"code": "iron_blade", "name": "Iron Blade", "category": "weapon", "slot": "weapon", "buy_price": 180, "sell_price": 75, "bonus_atk": 18, "is_shared_farm_product": false},
	"forest_staff": {"code": "forest_staff", "name": "Forest Staff", "category": "weapon", "slot": "weapon", "buy_price": 240, "sell_price": 100, "bonus_atk": 6, "bonus_matk": 24, "is_shared_farm_product": false},
	"guardian_mail": {"code": "guardian_mail", "name": "Guardian Mail", "category": "armor", "slot": "armor", "buy_price": 450, "sell_price": 180, "bonus_def": 20, "is_shared_farm_product": false},
	"turnip": {"code": "turnip", "name": "Lobak (Hasil Kebun)", "category": "crop", "buy_price": 0, "sell_price": 35, "is_shared_farm_product": true},
	"egg": {"code": "egg", "name": "Telur Segar (Ternak)", "category": "animal_product", "buy_price": 0, "sell_price": 25, "is_shared_farm_product": true},
	"milk": {"code": "milk", "name": "Susu Sapi (Ternak)", "category": "animal_product", "buy_price": 0, "sell_price": 45, "is_shared_farm_product": true},
	"wool": {"code": "wool", "name": "Wol Domba (Ternak)", "category": "animal_product", "buy_price": 0, "sell_price": 40, "is_shared_farm_product": true},
	"oak_wood": {"code": "oak_wood", "name": "Kayu Ek", "category": "material", "buy_price": 0, "sell_price": 12, "is_shared_farm_product": false},
	"wild_herb_leaf": {"code": "wild_herb_leaf", "name": "Daun Herbal Liar", "category": "material", "buy_price": 0, "sell_price": 14, "is_shared_farm_product": false},
	"silver_fish": {"code": "silver_fish", "name": "Ikan Perak", "category": "material", "buy_price": 0, "sell_price": 32, "is_shared_farm_product": false},
	"iron_ore": {"code": "iron_ore", "name": "Bijih Besi", "category": "material", "buy_price": 0, "sell_price": 24, "is_shared_farm_product": false},
	"raw_gem": {"code": "raw_gem", "name": "Kristal Mentah", "category": "material", "buy_price": 0, "sell_price": 70, "is_shared_farm_product": false},
	"turnip_soup": {"code": "turnip_soup", "name": "Sup Lobak Hangat", "category": "consumable", "buy_price": 0, "sell_price": 45, "is_shared_farm_product": false},
	"grilled_silver_fish": {"code": "grilled_silver_fish", "name": "Ikan Perak Bakar", "category": "consumable", "buy_price": 0, "sell_price": 55, "is_shared_farm_product": false},
	"ancient_relic_blade": {"code": "ancient_relic_blade", "name": "Ancient Relic Blade", "category": "weapon", "slot": "weapon", "buy_price": 0, "sell_price": 500, "bonus_atk": 42, "bonus_matk": 15, "is_shared_farm_product": false},
}

const CATEGORY_ORDER: Dictionary = {
	"seed": 0,
	"feed": 1,
	"consumable": 2,
	"weapon": 3,
	"armor": 4,
}

@onready var npc_dialog_label: Label = $Panel/Margin/VBox/NpcDialogLabel
@onready var gold_label: Label = $Panel/Margin/VBox/GoldLabel
@onready var buy_tab_btn: Button = $Panel/Margin/VBox/ModeTabs/BuyTabButton
@onready var sell_tab_btn: Button = $Panel/Margin/VBox/ModeTabs/SellTabButton
@onready var items_box: VBoxContainer = $Panel/Margin/VBox/ItemsScroll/ItemsBox
@onready var donate_button: Button = $Panel/Margin/VBox/Footer/DonateButton
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel

var _active_tab: String = "buy"
var _sellable_inventory: Array = []
var _item_catalog: Dictionary = {}
var _shop_buy_items: Array = []
var _catalog_source: String = "offline"
var _busy: bool = false


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	donate_button.pressed.connect(_on_donate_pressed)
	buy_tab_btn.pressed.connect(_switch_tab.bind("buy"))
	sell_tab_btn.pressed.connect(_switch_tab.bind("sell"))
	visibility_changed.connect(_on_visibility_changed)
	GameState.economy_updated.connect(_on_economy_synced)
	GameState.housing_changed.connect(_on_economy_synced_empty)
	npc_dialog_label.text = "Pak Budi (Pedagang): \"Selamat datang di Toko Desa Greenvale! Mau beli atau jual barang?\""
	_use_offline_fallback_catalog()
	_switch_tab("buy")
	refresh_gold()


func _on_visibility_changed() -> void:
	if visible:
		status_label.text = ""
		_refresh_catalog_and_view()


func _on_economy_synced(_payload: Dictionary) -> void:
	if visible:
		_update_gold_label_only()


func _on_economy_synced_empty() -> void:
	if visible:
		_update_gold_label_only()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	buy_tab_btn.disabled = (tab_name == "buy")
	sell_tab_btn.disabled = (tab_name == "sell")
	if tab_name == "buy":
		_build_shop_rows()
	else:
		_refresh_sell_inventory()


func _refresh_catalog_and_view() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_use_offline_fallback_catalog()
		_update_gold_label_only()
		if _active_tab == "buy":
			_build_shop_rows()
		else:
			_refresh_sell_inventory()
		return

	status_label.text = "Memuat katalog harga dari server..."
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
		status_label.text = ""
	else:
		# Fallback tingkat 2: /config/master lalu fallback lokal aman
		await _ensure_item_catalog_from_master()
		if not is_inside_tree():
			return
		if not _item_catalog.is_empty():
			_rebuild_buy_list_from_catalog(_item_catalog)
			_catalog_source = "server"
			status_label.text = ""
		else:
			_use_offline_fallback_catalog()
			status_label.text = "Katalog offline dipakai sementara (server tidak terjangkau)."

	_update_gold_label_only()
	if _active_tab == "buy":
		_build_shop_rows()
	else:
		_refresh_sell_inventory()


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


func _format_shop_item_label(item: Dictionary) -> String:
	var base_name := str(item.get("name", item.get("code", "Item")))
	var price := int(item.get("buy_price", 0))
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
	var suffix := (" (%s)" % "/".join(tags)) if not tags.is_empty() else ""
	return "%s%s — %dG" % [base_name, suffix, price]


func _get_sell_meta(item_code: String) -> Dictionary:
	if _item_catalog.has(item_code):
		return _item_catalog[item_code]
	if OFFLINE_FALLBACK_ITEMS.has(item_code):
		return OFFLINE_FALLBACK_ITEMS[item_code]
	return {"name": item_code.replace("_", " ").capitalize(), "sell_price": 0, "is_shared_farm_product": false}


func _build_shop_rows() -> void:
	for child in items_box.get_children():
		child.queue_free()

	if _shop_buy_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Memuat katalog barang toko...)"
		empty_lbl.modulate = Color(0.78, 0.82, 0.90)
		items_box.add_child(empty_lbl)
		return

	for item_var in _shop_buy_items:
		if typeof(item_var) != TYPE_DICTIONARY:
			continue
		var item := item_var as Dictionary
		var code := str(item.get("code", ""))
		var item_name := str(item.get("name", code))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.text = _format_shop_item_label(item)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_buy := Button.new()
		btn_buy.text = "Beli"
		btn_buy.focus_mode = Control.FOCUS_NONE
		btn_buy.disabled = _busy
		btn_buy.pressed.connect(_on_buy_pressed.bind(code, item_name))
		row.add_child(lbl)
		row.add_child(btn_buy)
		items_box.add_child(row)


func _refresh_sell_inventory() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_sellable_inventory = []
		for code_k in GameState.offline_ranch_bag.keys():
			var q := int(GameState.offline_ranch_bag[code_k])
			if q > 0:
				_sellable_inventory.append({"item_code": str(code_k), "quantity": q})
		status_label.text = "Mode offline: jual hasil ternak/kebun untuk menambah Kas Rumah."
		_build_sell_rows()
		return

	status_label.text = "Memuat barang di tas..."
	if _item_catalog.is_empty():
		await _ensure_item_catalog_from_master()
	var res := await NetworkManager.get_storage(world_id)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return
	var data: Dictionary = res["data"]
	_sellable_inventory = data.get("personal_inventory", [])
	GameState.personal_inventory_snapshot = _sellable_inventory.duplicate(true)
	status_label.text = ""
	if _active_tab == "sell":
		_build_sell_rows()


func _build_sell_rows() -> void:
	for child in items_box.get_children():
		child.queue_free()

	var shown := 0
	for item in _sellable_inventory:
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		if qty <= 0:
			continue
		var meta := _get_sell_meta(code)
		var sell_price := int(meta.get("sell_price", 0))
		var item_name := str(meta.get("name", code))
		var is_shared_crop := bool(meta.get("is_shared_farm_product", false))
		var wallet_tag := "Kas Rumah" if is_shared_crop else "Pribadi"

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		if sell_price > 0:
			lbl.text = "%s x%d (%dG • %s)" % [item_name, qty, sell_price, wallet_tag]
		else:
			lbl.text = "%s x%d (Tdk dijual)" % [item_name, qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_sell := Button.new()
		btn_sell.text = "Jual 1"
		btn_sell.focus_mode = Control.FOCUS_NONE
		btn_sell.disabled = (sell_price <= 0) or _busy
		btn_sell.pressed.connect(_on_sell_pressed.bind(code, item_name))
		row.add_child(lbl)
		row.add_child(btn_sell)
		items_box.add_child(row)
		shown += 1

	if shown == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "(Tidak ada barang di tas pribadi untuk dijual)"
		empty_lbl.modulate = Color(0.75, 0.78, 0.85)
		items_box.add_child(empty_lbl)


func _update_gold_label_only() -> void:
	GameState.ensure_self_character_defaults()
	var p_gold: int = int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
	var h_gold: int = GameState.get_household_gold()
	var tag := "Server" if _catalog_source == "server" else "Offline"
	gold_label.text = "Gold Pribadi: %d  |  Kas Rumah: %d  [%s]" % [p_gold, h_gold, tag]


func refresh_gold() -> void:
	_update_gold_label_only()
	if visible and _active_tab == "buy" and _catalog_source != "server" and not _get_active_world_id().is_empty():
		_refresh_catalog_and_view()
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
			status_label.text = "Item ini tidak dijual."
			return
		var cur_p := int(GameState.self_character.get("personal_gold", GameState.offline_personal_gold))
		if cur_p < price:
			status_label.text = "Gold Pribadi tidak cukup (butuh %dG)." % price
			return
		cur_p -= price
		GameState.self_character["personal_gold"] = cur_p
		GameState.offline_personal_gold = cur_p
		GameState.offline_ranch_bag[item_code] = int(GameState.offline_ranch_bag.get(item_code, 0)) + 1
		if item_code == "health_potion_s" and GameState.quick_slots.size() > 0:
			GameState.quick_slots[0]["qty"] = mini(9, int(GameState.quick_slots[0].get("qty", 0)) + 1)
			GameState.quick_slots_changed.emit()
		npc_dialog_label.text = "Pak Budi: \"Terima kasih membeli %s (Mode Offline)!\"" % item_name
		status_label.text = "Dibeli: %s x1 (-%dG)." % [item_name, price]
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("ui_click")
		_update_gold_label_only()
		return

	_busy = true
	status_label.text = "Memproses pembelian..."
	var res := await NetworkManager.shop_buy(world_id, item_code, 1, false)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		npc_dialog_label.text = "Pak Budi: \"Maaf, transaksi belum bisa diproses. Cek lagi saldo Gold kamu ya.\""
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	var total_cost := int(data.get("total_cost", 0))
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Terima kasih sudah membeli %s (-%dG)! Semoga bermanfaat!\"" % [item_name, total_cost]
	status_label.text = "Pembelian tervalidasi server (-%dG)." % total_cost
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_update_gold_label_only()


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
		var dest := "Kas Rumah Bersama" if is_shared else "Gold Pribadi"
		npc_dialog_label.text = "Pak Budi: \"Mantap! %s terjual +%dG masuk ke %s.\"" % [item_name, price, dest]
		status_label.text = "Terjual +%dG (%s)." % [price, dest]
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		refresh_gold()
		return

	_busy = true
	status_label.text = "Menjual %s..." % item_name
	var res := await NetworkManager.shop_sell(world_id, item_code, 1)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	var earned := int(data.get("total_earned", 0))
	var wallet_type := str(data.get("wallet_type", "personal"))
	var dest_label := "Kas Rumah Bersama" if wallet_type == "household" else "Gold Pribadi"
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Mantap! %s terjual +%dG masuk ke %s.\"" % [item_name, earned, dest_label]
	status_label.text = "Terjual +%dG (%s)." % [earned, dest_label]
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	refresh_gold()


func _on_donate_pressed() -> void:
	if _busy:
		return
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var off_res := GameState.offline_donate_to_household(25)
		status_label.text = str(off_res.get("message", ""))
		if bool(off_res.get("ok", false)):
			npc_dialog_label.text = "Pak Budi: \"Wah, kompak! 25 Gold sudah masuk ke Kas Rumah Bersama.\""
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
		_update_gold_label_only()
		return

	_busy = true
	status_label.text = "Menyumbang 25 Gold ke Kas Rumah..."
	var res := await NetworkManager.economy_donate(world_id, 25)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.offline_personal_gold = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Wah, kompak sekali! 25 Gold sudah masuk ke Kas Rumah Bersama.\""
	status_label.text = "Sumbangan berhasil."
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_update_gold_label_only()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
