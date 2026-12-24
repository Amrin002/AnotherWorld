extends Control

## UI Modal Inventory dengan 3 tab: Personal, Shared Storage, dan Equipment (Tiket T-008).

signal closed

@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var personal_list: VBoxContainer = $Panel/Margin/VBox/Tabs/Personal/List
@onready var shared_list: VBoxContainer = $Panel/Margin/VBox/Tabs/Shared/List
@onready var weapon_label: Label = $Panel/Margin/VBox/Tabs/Equipment/WeaponRow/WeaponLabel
@onready var unequip_weapon_btn: Button = $Panel/Margin/VBox/Tabs/Equipment/WeaponRow/UnequipWeaponBtn
@onready var armor_label: Label = $Panel/Margin/VBox/Tabs/Equipment/ArmorRow/ArmorLabel
@onready var unequip_armor_btn: Button = $Panel/Margin/VBox/Tabs/Equipment/ArmorRow/UnequipArmorBtn
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel

const FALLBACK_ITEM_META: Dictionary = {
	"wooden_sword": {"name": "Pedang Kayu", "slot": "weapon"},
	"iron_blade": {"name": "Pedang Besi", "slot": "weapon"},
	"forest_staff": {"name": "Tongkat Hutan", "slot": "weapon"},
	"ancient_relic_blade": {"name": "Pedang Relik Kuno", "slot": "weapon"},
	"leather_tunic": {"name": "Tunik Kulit", "slot": "armor"},
	"guardian_mail": {"name": "Zirah Penjaga", "slot": "armor"},
	"health_potion_s": {"name": "Ramuan Kesehatan (S)"},
	"revive_herb": {"name": "Herbal Kebangkitan"},
	"turnip_seed": {"name": "Bibit Lobak"},
	"turnip": {"name": "Lobak (Turnip)"},
}

var _personal_items: Array = []
var _shared_items: Array = []
var _equipment: Dictionary = {"weapon": null, "armor": null}
var _item_catalog: Dictionary = {}


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	unequip_weapon_btn.pressed.connect(_on_equip_pressed.bind("weapon", null))
	unequip_armor_btn.pressed.connect(_on_equip_pressed.bind("armor", null))
	GameState.shared_storage_updated.connect(_on_shared_storage_synced)


func _on_shared_storage_synced(payload: Dictionary) -> void:
	var shared: Variant = payload.get("shared_storage", null)
	if typeof(shared) == TYPE_ARRAY:
		_shared_items = (shared as Array).duplicate(true)
		if visible:
			_render_all()


func _ensure_item_catalog() -> void:
	if not _item_catalog.is_empty():
		return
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


func _get_item_slot(item_code: String) -> String:
	if _item_catalog.has(item_code):
		var meta: Dictionary = _item_catalog[item_code]
		var slot := str(meta.get("slot", ""))
		if slot == "weapon" or slot == "armor":
			return slot
		var cat := str(meta.get("category", ""))
		if cat == "weapon" or cat == "armor":
			return cat
	if FALLBACK_ITEM_META.has(item_code):
		return str(FALLBACK_ITEM_META[item_code].get("slot", ""))
	return ""


func _get_item_display_name(item_code: String) -> String:
	if _item_catalog.has(item_code):
		return str(_item_catalog[item_code].get("name", item_code))
	if FALLBACK_ITEM_META.has(item_code):
		return str(FALLBACK_ITEM_META[item_code].get("name", item_code))
	return item_code.replace("_", " ").capitalize()


func refresh_from_server() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		_personal_items = []
		for code_k in GameState.offline_ranch_bag.keys():
			var q := int(GameState.offline_ranch_bag[code_k])
			if q > 0:
				_personal_items.append({"item_code": str(code_k), "quantity": q})
		_shared_items = []
		_equipment = {"weapon": GameState.get_equipped_weapon_code(), "armor": null}
		status_label.text = "Mode offline: menampilkan tas lokal. Login online untuk Gudang Bersama."
		_render_all()
		return

	status_label.text = "Memuat inventory..."
	await _ensure_item_catalog()
	var res := await NetworkManager.get_storage(world_id)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_personal_items = data.get("personal_inventory", [])
	_shared_items = data.get("shared_storage", [])
	_equipment = data.get("equipment", {"weapon": null, "armor": null})
	GameState.personal_inventory_snapshot = _personal_items.duplicate(true)
	GameState.shared_storage_snapshot = _shared_items.duplicate(true)
	GameState.set_equipped_weapon_code(_equipment.get("weapon", null))
	status_label.text = ""
	_render_all()


func _render_all() -> void:
	_clear_children(personal_list)
	if _personal_items.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Tas pribadi masih kosong)"
		empty_lbl.modulate = Color(0.75, 0.78, 0.85)
		personal_list.add_child(empty_lbl)
	for item in _personal_items:
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.text = "%s x%d" % [_get_item_display_name(code), qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(lbl)

		var equip_slot := _get_item_slot(code)
		if not equip_slot.is_empty():
			var btn_equip := Button.new()
			btn_equip.text = "Pasang"
			btn_equip.focus_mode = Control.FOCUS_NONE
			btn_equip.pressed.connect(_on_equip_pressed.bind(equip_slot, code))
			row.add_child(btn_equip)

		var btn_store := Button.new()
		btn_store.text = "Simpan 1"
		btn_store.focus_mode = Control.FOCUS_NONE
		btn_store.pressed.connect(_on_transfer_pressed.bind("personal_to_shared", code, 1))
		row.add_child(btn_store)
		personal_list.add_child(row)

	_clear_children(shared_list)
	if _shared_items.is_empty():
		var empty_shared := Label.new()
		empty_shared.text = "(Gudang bersama masih kosong)"
		empty_shared.modulate = Color(0.75, 0.78, 0.85)
		shared_list.add_child(empty_shared)
	for item in _shared_items:
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.text = "%s x%d" % [_get_item_display_name(code), qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_take := Button.new()
		btn_take.text = "Ambil 1"
		btn_take.focus_mode = Control.FOCUS_NONE
		btn_take.pressed.connect(_on_transfer_pressed.bind("shared_to_personal", code, 1))
		row.add_child(lbl)
		row.add_child(btn_take)
		shared_list.add_child(row)

	var weapon_val: Variant = _equipment.get("weapon", null)
	var armor_val: Variant = _equipment.get("armor", null)
	weapon_label.text = "Weapon: %s" % (_get_item_display_name(str(weapon_val)) if weapon_val != null else "(Kosong)")
	armor_label.text = "Armor: %s" % (_get_item_display_name(str(armor_val)) if armor_val != null else "(Kosong)")
	unequip_weapon_btn.disabled = (weapon_val == null)
	unequip_armor_btn.disabled = (armor_val == null)


func _on_transfer_pressed(direction: String, item_code: String, quantity: int) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memindahkan item..."
	var res := await NetworkManager.transfer_storage(world_id, direction, item_code, quantity)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_personal_items = data.get("personal_inventory", [])
	_shared_items = data.get("shared_storage", [])
	status_label.text = "Transfer berhasil."
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	_render_all()


func _on_equip_pressed(slot: String, item_code: Variant) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memperbarui equipment..."
	var res := await NetworkManager.equip_item(world_id, slot, item_code)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_equipment = data.get("equipment", {"weapon": null, "armor": null})
	_personal_items = data.get("personal_inventory", [])
	GameState.set_equipped_weapon_code(_equipment.get("weapon", null))
	var derived: Dictionary = data.get("derived", {})
	if not derived.is_empty():
		GameState.self_character["derived"] = derived
		GameState.self_character["max_hp"] = int(derived.get("max_hp", GameState.self_character.get("max_hp", 120)))
		GameState.self_character["physical_atk"] = int(derived.get("physical_atk", GameState.self_character.get("physical_atk", 24)))
		GameState.self_character["defense"] = int(derived.get("defense", GameState.self_character.get("defense", 8)))
		GameState.sync_action_stats_from_character()
	if item_code != null:
		status_label.text = "%s dipasang! (ATK: %d | DEF: %d)" % [
			_get_item_display_name(str(item_code)),
			int(derived.get("physical_atk", 0)),
			int(derived.get("defense", 0)),
		]
	else:
		status_label.text = "Equipment dilepas. (ATK: %d | DEF: %d)" % [
			int(derived.get("physical_atk", 0)),
			int(derived.get("defense", 0)),
		]
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")
	_render_all()


func _clear_children(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
