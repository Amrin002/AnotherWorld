extends Control

## UI Dapur & Meja Crafting Dinamis dari Server + Sinkronisasi Co-op & Fallback Offline (Tiket T-014 + I-007C).

signal closed

const OFFLINE_FALLBACK_RECIPES: Array[Dictionary] = [
	{
		"code": "turnip_soup",
		"name": "Sup Lobak Hangat",
		"station": "kitchen",
		"output_item_code": "turnip_soup",
		"output_item_name": "Sup Lobak Hangat",
		"output_quantity": 1,
		"heal_hp": 100,
		"buff_atk": 5,
		"ingredients": [
			{"item_code": "turnip", "item_name": "Lobak", "quantity": 2},
			{"item_code": "wild_herb_leaf", "item_name": "Daun Herbal Liar", "quantity": 1},
		],
	},
	{
		"code": "grilled_silver_fish",
		"name": "Ikan Perak Bakar",
		"station": "kitchen",
		"output_item_code": "grilled_silver_fish",
		"output_item_name": "Ikan Perak Bakar",
		"output_quantity": 1,
		"heal_hp": 120,
		"buff_def": 5,
		"ingredients": [
			{"item_code": "silver_fish", "item_name": "Ikan Perak", "quantity": 1},
			{"item_code": "wild_herb_leaf", "item_name": "Daun Herbal Liar", "quantity": 1},
		],
	},
	{
		"code": "craft_iron_blade",
		"name": "Pedang Besi Tempa",
		"station": "crafting_table",
		"output_item_code": "iron_blade",
		"output_item_name": "Iron Blade",
		"output_quantity": 1,
		"ingredients": [
			{"item_code": "iron_ore", "item_name": "Bijih Besi", "quantity": 3},
			{"item_code": "oak_wood", "item_name": "Kayu Ek", "quantity": 2},
		],
	},
]

@onready var recipes_box: VBoxContainer = $Panel/Margin/VBox/RecipesScroll/RecipesBox
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton

var _recipes_list: Array = []
var _busy: bool = false
var _source_mode: String = "offline"


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	visibility_changed.connect(_on_visibility_changed)
	GameState.shared_storage_updated.connect(_on_shared_storage_synced)
	_load_offline_recipes()
	_build_rows()


func _on_visibility_changed() -> void:
	if visible:
		refresh_from_server()


func _on_shared_storage_synced(_payload: Dictionary) -> void:
	if visible and not _busy:
		refresh_from_server()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func refresh_from_server() -> void:
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		_load_offline_recipes()
		status_label.text = "Mode offline: bahan diambil dari tas lokal (tersedia starter crafting)."
		_build_rows()
		return

	status_label.text = "Memuat resep & stok bahan dari server..."
	var res := await NetworkManager.get_recipes(world_id)
	if not is_inside_tree():
		return
	if not res["ok"] or typeof(res["data"]) != TYPE_DICTIONARY:
		_load_offline_recipes()
		status_label.text = "Server belum terjangkau — menampilkan resep fallback."
		_build_rows()
		return

	var data: Dictionary = res["data"]
	var raw_recipes: Variant = data.get("recipes", {})
	var items_meta: Variant = data.get("items_meta", {})
	if typeof(items_meta) == TYPE_DICTIONARY and not (items_meta as Dictionary).is_empty():
		GameState.master_items_catalog = (items_meta as Dictionary).duplicate(true)
	if typeof(data.get("personal_inventory", null)) == TYPE_ARRAY:
		GameState.personal_inventory_snapshot = (data["personal_inventory"] as Array).duplicate(true)
	if typeof(data.get("shared_storage", null)) == TYPE_ARRAY:
		GameState.shared_storage_snapshot = (data["shared_storage"] as Array).duplicate(true)

	var parsed_list: Array = []
	if typeof(raw_recipes) == TYPE_DICTIONARY:
		var rdict := raw_recipes as Dictionary
		GameState.recipes_catalog_cache = rdict.duplicate(true)
		var keys: Array = rdict.keys()
		keys.sort()
		for k in keys:
			var rec_v: Variant = rdict[k]
			if typeof(rec_v) == TYPE_DICTIONARY:
				var rec := (rec_v as Dictionary).duplicate(true)
				rec["code"] = str(rec.get("code", k))
				parsed_list.append(rec)
	elif typeof(raw_recipes) == TYPE_ARRAY:
		parsed_list = (raw_recipes as Array).duplicate(true)

	_recipes_list = parsed_list
	_source_mode = "server"
	status_label.text = "Bahan diambil otomatis dari Tas Pribadi + Gudang Bersama (Sinkron Server)."
	_build_rows()


func _load_offline_recipes() -> void:
	GameState.ensure_offline_craft_starter_materials()
	_recipes_list = []
	for raw in OFFLINE_FALLBACK_RECIPES:
		var rec := raw.duplicate(true)
		var can_craft := true
		var ing_list: Array = []
		for ing in rec.get("ingredients", []):
			var ic := str(ing.get("item_code", ""))
			var needed := int(ing.get("quantity", 1))
			var have := int(GameState.offline_ranch_bag.get(ic, 0))
			if have < needed:
				can_craft = false
			var row_ing := (ing as Dictionary).duplicate(true)
			row_ing["available_personal"] = have
			row_ing["available_shared"] = 0
			row_ing["available_total"] = have
			ing_list.append(row_ing)
		rec["ingredients"] = ing_list
		rec["can_craft"] = can_craft
		_recipes_list.append(rec)
	_source_mode = "offline"


func _station_label(station: String) -> String:
	match station:
		"kitchen":
			return "Dapur"
		"crafting_table":
			return "Meja Craft"
		_:
			return station.replace("_", " ").capitalize()


func _format_recipe_effect(rec: Dictionary) -> String:
	var parts: Array[String] = []
	var out_name := str(rec.get("output_item_name", rec.get("name", "")))
	var out_qty := maxi(1, int(rec.get("output_quantity", 1)))
	if not out_name.is_empty():
		parts.append("Hasil: %s x%d" % [out_name, out_qty])
	var heal := int(rec.get("heal_hp", 0))
	var b_atk := int(rec.get("buff_atk", 0))
	var b_def := int(rec.get("buff_def", 0))
	if heal > 0:
		parts.append("+%d HP" % heal)
	if b_atk > 0:
		parts.append("+%d ATK" % b_atk)
	if b_def > 0:
		parts.append("+%d DEF" % b_def)
	return " | ".join(parts)


func _format_ingredients_line(rec: Dictionary) -> String:
	var parts: Array[String] = []
	var ings: Variant = rec.get("ingredients", [])
	if typeof(ings) == TYPE_ARRAY:
		for ing_v in ings:
			if typeof(ing_v) != TYPE_DICTIONARY:
				continue
			var ing := ing_v as Dictionary
			var iname := str(ing.get("item_name", str(ing.get("item_code", "")).replace("_", " ").capitalize()))
			var needed := int(ing.get("quantity", 1))
			if ing.has("available_total"):
				var avail := int(ing.get("available_total", 0))
				parts.append("%s %d/%d" % [iname, avail, needed])
			else:
				parts.append("%dx %s" % [needed, iname])
	return "Bahan: " + (", ".join(parts) if not parts.is_empty() else "-")


func _build_rows() -> void:
	for child in recipes_box.get_children():
		child.queue_free()

	if _recipes_list.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "(Belum ada resep tersedia)"
		empty_lbl.modulate = Color(0.75, 0.78, 0.85)
		recipes_box.add_child(empty_lbl)
		return

	for rec_v in _recipes_list:
		if typeof(rec_v) != TYPE_DICTIONARY:
			continue
		var rec := rec_v as Dictionary
		var rec_code := str(rec.get("code", ""))
		var rec_name := str(rec.get("name", rec_code))
		var station := _station_label(str(rec.get("station", "crafting_table")))
		var can_craft := bool(rec.get("can_craft", true))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.add_theme_constant_override("separation", 1)

		var title_lbl := Label.new()
		title_lbl.text = "%s [%s]" % [rec_name, station]
		title_lbl.add_theme_font_size_override("font_size", 8)
		title_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if can_craft else Color(0.82, 0.84, 0.90))
		info_box.add_child(title_lbl)

		var ing_lbl := Label.new()
		ing_lbl.text = _format_ingredients_line(rec)
		ing_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ing_lbl.add_theme_font_size_override("font_size", 7)
		ing_lbl.add_theme_color_override("font_color", Color(0.58, 0.96, 0.68) if can_craft else Color(1.0, 0.64, 0.48))
		info_box.add_child(ing_lbl)

		var eff_lbl := Label.new()
		eff_lbl.text = _format_recipe_effect(rec)
		eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff_lbl.add_theme_font_size_override("font_size", 7)
		eff_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
		info_box.add_child(eff_lbl)

		var btn := Button.new()
		btn.text = "Buat" if can_craft else "Kurang"
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = (not can_craft) or _busy
		btn.pressed.connect(_on_craft_pressed.bind(rec_code, rec_name, rec))

		row.add_child(info_box)
		row.add_child(btn)
		recipes_box.add_child(row)


func _on_craft_pressed(recipe_code: String, recipe_name: String, recipe_data: Dictionary) -> void:
	if _busy:
		return
	var world_id := _get_active_world_id()
	if world_id.is_empty():
		var off_res := GameState.offline_craft_recipe(recipe_data)
		status_label.text = str(off_res.get("message", ""))
		if bool(off_res.get("ok", false)) and AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("harvest")
		_load_offline_recipes()
		_build_rows()
		return

	_busy = true
	status_label.text = "Membuat %s..." % recipe_name
	_build_rows()
	var res := await NetworkManager.craft_recipe(world_id, recipe_code)
	_busy = false
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		refresh_from_server()
		return

	var data: Dictionary = res["data"]
	if typeof(data.get("personal_inventory", null)) == TYPE_ARRAY:
		GameState.personal_inventory_snapshot = (data["personal_inventory"] as Array).duplicate(true)
	if typeof(data.get("shared_storage", null)) == TYPE_ARRAY:
		GameState.shared_storage_snapshot = (data["shared_storage"] as Array).duplicate(true)
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("harvest")
	status_label.text = "Berhasil membuat %s! Hasil masuk Tas Pribadi & stok Gudang tersinkron." % recipe_name
	await refresh_from_server()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
