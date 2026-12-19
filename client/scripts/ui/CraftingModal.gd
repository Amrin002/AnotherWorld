extends Control

## UI Dapur & Meja Crafting di Rumah Bersama (Bahasa Indonesia, Tiket T-014).

signal closed

const RECIPES: Array[Dictionary] = [
	{"code": "turnip_soup", "name": "Sup Lobak Hangat (Dapur)", "desc": "2 Lobak + 1 Herbal → +100 HP, +5 ATK"},
	{"code": "grilled_silver_fish", "name": "Ikan Perak Bakar (Dapur)", "desc": "1 Ikan Perak + 1 Herbal → +120 HP, +5 DEF"},
	{"code": "craft_iron_blade", "name": "Pedang Besi Tempa (Meja Craft)", "desc": "3 Bijih Besi + 2 Kayu Ek → Iron Blade"},
]

@onready var recipes_box: VBoxContainer = $Panel/Margin/VBox/RecipesScroll/RecipesBox
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	_build_rows()


func _build_rows() -> void:
	for child in recipes_box.get_children():
		child.queue_free()

	for rec in RECIPES:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s\n%s" % [rec["name"], rec["desc"]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var btn := Button.new()
		btn.text = "Buat"
		btn.pressed.connect(_on_craft_pressed.bind(rec["code"], rec["name"]))
		row.add_child(lbl)
		row.add_child(btn)
		recipes_box.add_child(row)


func _on_craft_pressed(recipe_code: String, recipe_name: String) -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return
	status_label.text = "Membuat %s..." % recipe_name
	var res := await NetworkManager.craft_recipe(world_id, recipe_code)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return
	status_label.text = "Berhasil membuat %s!" % recipe_name


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
