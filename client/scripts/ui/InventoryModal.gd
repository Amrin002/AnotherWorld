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

var _personal_items: Array = []
var _shared_items: Array = []
var _equipment: Dictionary = {"weapon": null, "armor": null}


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	unequip_weapon_btn.pressed.connect(_on_equip_pressed.bind("weapon", null))
	unequip_armor_btn.pressed.connect(_on_equip_pressed.bind("armor", null))


func refresh_from_server() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memuat inventory..."
	var res := await NetworkManager.get_storage(world_id)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_personal_items = data.get("personal_inventory", [])
	_shared_items = data.get("shared_storage", [])
	_equipment = data.get("equipment", {"weapon": null, "armor": null})
	status_label.text = ""
	_render_all()


func _render_all() -> void:
	_clear_children(personal_list)
	for item in _personal_items:
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s x%d" % [code, qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn_store := Button.new()
		btn_store.text = "Simpan 1"
		btn_store.pressed.connect(_on_transfer_pressed.bind("personal_to_shared", code, 1))
		row.add_child(lbl)
		row.add_child(btn_store)
		personal_list.add_child(row)

	_clear_children(shared_list)
	for item in _shared_items:
		var code: String = str(item.get("item_code", ""))
		var qty: int = int(item.get("quantity", 0))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s x%d" % [code, qty]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn_take := Button.new()
		btn_take.text = "Ambil 1"
		btn_take.pressed.connect(_on_transfer_pressed.bind("shared_to_personal", code, 1))
		row.add_child(lbl)
		row.add_child(btn_take)
		shared_list.add_child(row)

	var weapon_val: Variant = _equipment.get("weapon", null)
	var armor_val: Variant = _equipment.get("armor", null)
	weapon_label.text = "Weapon: %s" % (str(weapon_val) if weapon_val != null else "(Kosong)")
	armor_label.text = "Armor: %s" % (str(armor_val) if armor_val != null else "(Kosong)")
	unequip_weapon_btn.disabled = (weapon_val == null)
	unequip_armor_btn.disabled = (armor_val == null)


func _on_transfer_pressed(direction: String, item_code: String, quantity: int) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memindahkan item..."
	var res := await NetworkManager.transfer_storage(world_id, direction, item_code, quantity)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_personal_items = data.get("personal_inventory", [])
	_shared_items = data.get("shared_storage", [])
	status_label.text = "Transfer berhasil."
	_render_all()


func _on_equip_pressed(slot: String, item_code: Variant) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Memperbarui equipment..."
	var res := await NetworkManager.equip_item(world_id, slot, item_code)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	_equipment = data.get("equipment", {"weapon": null, "armor": null})
	_personal_items = data.get("personal_inventory", [])
	GameState.self_character["derived"] = data.get("derived", {})
	status_label.text = "Equipment diperbarui."
	_render_all()


func _clear_children(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
