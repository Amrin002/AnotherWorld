extends Control

## Toko NPC Pedagang Desa (100% Bahasa Indonesia) + Sumbang Kas Rumah (Tiket T-012).

signal closed

const SHOP_ITEMS: Array[Dictionary] = [
	{"code": "turnip_seed", "name": "Bibit Lobak (Turnip)", "price": 15},
	{"code": "health_potion_s", "name": "Ramuan Kesehatan (S)", "price": 25},
	{"code": "revive_herb", "name": "Herbal Kebangkitan", "price": 80},
	{"code": "wooden_sword", "name": "Pedang Kayu (+8 ATK)", "price": 60},
	{"code": "leather_tunic", "name": "Tunik Kulit (+6 DEF)", "price": 70},
]

const FALLBACK_SELL_META: Dictionary = {
	"health_potion_s": {"name": "Ramuan Kesehatan (S)", "sell_price": 10, "is_shared_farm_product": false},
	"revive_herb": {"name": "Herbal Kebangkitan", "sell_price": 30, "is_shared_farm_product": false},
	"turnip_seed": {"name": "Bibit Lobak", "sell_price": 5, "is_shared_farm_product": false},
	"turnip": {"name": "Lobak (Hasil Kebun)", "sell_price": 35, "is_shared_farm_product": true},
	"wooden_sword": {"name": "Pedang Kayu", "sell_price": 25, "is_shared_farm_product": false},
	"iron_blade": {"name": "Pedang Besi", "sell_price": 75, "is_shared_farm_product": false},
	"forest_staff": {"name": "Tongkat Hutan", "sell_price": 100, "is_shared_farm_product": false},
	"leather_tunic": {"name": "Tunik Kulit", "sell_price": 30, "is_shared_farm_product": false},
	"guardian_mail": {"name": "Zirah Penjaga", "sell_price": 180, "is_shared_farm_product": false},
	"ancient_relic_blade": {"name": "Pedang Relik Kuno", "sell_price": 500, "is_shared_farm_product": false},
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


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	donate_button.pressed.connect(_on_donate_pressed)
	buy_tab_btn.pressed.connect(_switch_tab.bind("buy"))
	sell_tab_btn.pressed.connect(_switch_tab.bind("sell"))
	npc_dialog_label.text = "Pak Budi (Pedagang): \"Selamat datang di Toko Desa Greenvale! Mau beli atau jual barang?\""
	_switch_tab("buy")
	refresh_gold()


func _switch_tab(tab_name: String) -> void:
	_active_tab = tab_name
	buy_tab_btn.disabled = (tab_name == "buy")
	sell_tab_btn.disabled = (tab_name == "sell")
	if tab_name == "buy":
		_build_shop_rows()
	else:
		_refresh_sell_inventory()


func _ensure_item_catalog() -> void:
	if not _item_catalog.is_empty():
		return
	var cfg_res := await NetworkManager.get_master_config()
	if not is_inside_tree():
		return
	if cfg_res["ok"] and typeof(cfg_res["data"]) == TYPE_DICTIONARY:
		var items_dict: Variant = cfg_res["data"].get("items", {})
		if typeof(items_dict) == TYPE_DICTIONARY:
			_item_catalog = items_dict


func _get_sell_meta(item_code: String) -> Dictionary:
	if _item_catalog.has(item_code):
		return _item_catalog[item_code]
	if FALLBACK_SELL_META.has(item_code):
		return FALLBACK_SELL_META[item_code]
	return {"name": item_code.replace("_", " ").capitalize(), "sell_price": 0, "is_shared_farm_product": false}


func _build_shop_rows() -> void:
	for child in items_box.get_children():
		child.queue_free()

	for item in SHOP_ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.text = "%s — %dG" % [item["name"], int(item["price"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_buy := Button.new()
		btn_buy.text = "Beli"
		btn_buy.focus_mode = Control.FOCUS_NONE
		btn_buy.pressed.connect(_on_buy_pressed.bind(item["code"], item["name"]))
		row.add_child(lbl)
		row.add_child(btn_buy)
		items_box.add_child(row)


func _refresh_sell_inventory() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		_sellable_inventory = []
		status_label.text = "Mode offline: login ke dunia online untuk menjual barang."
		_build_sell_rows()
		return

	status_label.text = "Memuat barang di tas..."
	await _ensure_item_catalog()
	var res := await NetworkManager.get_storage(world_id)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return
	var data: Dictionary = res["data"]
	_sellable_inventory = data.get("personal_inventory", [])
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
		btn_sell.disabled = (sell_price <= 0)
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


func refresh_gold() -> void:
	var p_gold: int = int(GameState.self_character.get("personal_gold", 0))
	var h_gold: int = int(GameState.active_world.get("household_gold", 0))
	gold_label.text = "Gold Pribadi: %d  |  Kas Rumah: %d" % [p_gold, h_gold]
	if _active_tab == "sell":
		_refresh_sell_inventory()


func _on_buy_pressed(item_code: String, item_name: String) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		status_label.text = "Mode offline: login ke dunia online untuk berbelanja."
		return

	status_label.text = "Memproses pembelian..."
	var res := await NetworkManager.shop_buy(world_id, item_code, 1, false)
	if not is_inside_tree():
		return
	if not res["ok"]:
		npc_dialog_label.text = "Pak Budi: \"Maaf, transaksi belum bisa diproses. Cek lagi saldo Gold kamu ya.\""
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Terima kasih sudah membeli %s! Semoga bermanfaat!\"" % item_name
	status_label.text = "Pembelian berhasil."
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_gold()


func _on_sell_pressed(item_code: String, item_name: String) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Menjual %s..." % item_name
	var res := await NetworkManager.shop_sell(world_id, item_code, 1)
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
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Mantap! %s terjual +%dG masuk ke %s.\"" % [item_name, earned, dest_label]
	status_label.text = "Terjual +%dG (%s)." % [earned, dest_label]
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	refresh_gold()


func _on_donate_pressed() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Menyumbang 25 Gold ke Kas Rumah..."
	var res := await NetworkManager.economy_donate(world_id, 25)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Wah, kompak sekali! 25 Gold sudah masuk ke Kas Rumah Bersama.\""
	status_label.text = "Sumbangan berhasil."
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_gold()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
