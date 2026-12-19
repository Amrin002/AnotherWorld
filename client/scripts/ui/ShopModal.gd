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

@onready var npc_dialog_label: Label = $Panel/Margin/VBox/NpcDialogLabel
@onready var gold_label: Label = $Panel/Margin/VBox/GoldLabel
@onready var items_box: VBoxContainer = $Panel/Margin/VBox/ItemsScroll/ItemsBox
@onready var donate_button: Button = $Panel/Margin/VBox/Footer/DonateButton
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	donate_button.pressed.connect(_on_donate_pressed)
	npc_dialog_label.text = "Pak Budi (Pedagang): \"Selamat datang di Toko Desa Greenvale! Mau beli bibit, ramuan, atau perlengkapan petualangan?\""
	_build_shop_rows()
	refresh_gold()


func _build_shop_rows() -> void:
	for child in items_box.get_children():
		child.queue_free()

	for item in SHOP_ITEMS:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s — %dG" % [item["name"], int(item["price"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_buy := Button.new()
		btn_buy.text = "Beli"
		btn_buy.pressed.connect(_on_buy_pressed.bind(item["code"], item["name"]))
		row.add_child(lbl)
		row.add_child(btn_buy)
		items_box.add_child(row)


func refresh_gold() -> void:
	var p_gold: int = int(GameState.self_character.get("personal_gold", 0))
	var h_gold: int = int(GameState.active_world.get("household_gold", 0))
	gold_label.text = "Gold Pribadi: %d  |  Kas Rumah: %d" % [p_gold, h_gold]


func _on_buy_pressed(item_code: String, item_name: String) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memproses pembelian..."
	var res := await NetworkManager.shop_buy(world_id, item_code, 1, false)
	if not res["ok"]:
		npc_dialog_label.text = "Pak Budi: \"Maaf, transaksi belum bisa diproses. Cek lagi saldo Gold kamu ya.\""
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Terima kasih sudah membeli %s! Semoga bermanfaat!\"" % item_name
	status_label.text = "Pembelian berhasil."
	refresh_gold()


func _on_donate_pressed() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Menyumbang 25 Gold ke Kas Rumah..."
	var res := await NetworkManager.economy_donate(world_id, 25)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["personal_gold"] = int(data.get("personal_gold", 0))
	GameState.active_world["household_gold"] = int(data.get("household_gold", 0))
	npc_dialog_label.text = "Pak Budi: \"Wah, kompak sekali! 25 Gold sudah masuk ke Kas Rumah Bersama.\""
	status_label.text = "Sumbangan berhasil."
	refresh_gold()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
