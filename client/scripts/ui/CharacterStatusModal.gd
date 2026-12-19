extends Control

## Panel Status Karakter, Alokasi 5 Atribut (STR/VIT/AGI/INT/LUK), dan Kustomisasi (Tiket T-007).

signal closed
signal character_updated(character_data: Dictionary)

const HAIR_PRESETS: Array[Dictionary] = [
	{"label": "Cokelat Tua", "hex": "#3b2f2f"},
	{"label": "Hitam", "hex": "#1e1e24"},
	{"label": "Emas", "hex": "#d9a441"},
	{"label": "Merah", "hex": "#a83232"},
	{"label": "Biru Langit", "hex": "#3a7bd5"},
]

const OUTFIT_PRESETS: Array[Dictionary] = [
	{"label": "Tunik Hijau", "id": "tunic_green", "color": Color("#2e7d32")},
	{"label": "Tunik Biru", "id": "tunic_blue", "color": Color("#1565c0")},
	{"label": "Tunik Merah", "id": "tunic_red", "color": Color("#c62828")},
	{"label": "Jubah Ungu", "id": "robe_purple", "color": Color("#6a1b9a")},
]

@onready var title_label: Label = $Panel/Margin/VBox/Header/TitleLabel
@onready var close_button: Button = $Panel/Margin/VBox/Header/CloseButton
@onready var summary_label: Label = $Panel/Margin/VBox/BodyScroll/BodyVBox/SummaryLabel
@onready var derived_label: Label = $Panel/Margin/VBox/BodyScroll/BodyVBox/DerivedLabel
@onready var points_label: Label = $Panel/Margin/VBox/BodyScroll/BodyVBox/PointsLabel
@onready var stats_box: VBoxContainer = $Panel/Margin/VBox/BodyScroll/BodyVBox/StatsBox
@onready var hair_option: OptionButton = $Panel/Margin/VBox/BodyScroll/BodyVBox/CustomBox/HairRow/HairOption
@onready var outfit_option: OptionButton = $Panel/Margin/VBox/BodyScroll/BodyVBox/CustomBox/OutfitRow/OutfitOption
@onready var preview_hair: ColorRect = $Panel/Margin/VBox/BodyScroll/BodyVBox/CustomBox/PreviewRow/PreviewHair
@onready var preview_outfit: ColorRect = $Panel/Margin/VBox/BodyScroll/BodyVBox/CustomBox/PreviewRow/PreviewOutfit
@onready var status_label: Label = $Panel/Margin/VBox/StatusLabel
@onready var save_custom_button: Button = $Panel/Margin/VBox/BodyScroll/BodyVBox/CustomBox/SaveCustomButton

var _pending: Dictionary = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
var _stat_labels: Dictionary = {}


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	save_custom_button.pressed.connect(_on_save_custom_pressed)
	hair_option.item_selected.connect(_on_customization_changed)
	outfit_option.item_selected.connect(_on_customization_changed)

	for preset in HAIR_PRESETS:
		hair_option.add_item(preset["label"])
	for preset in OUTFIT_PRESETS:
		outfit_option.add_item(preset["label"])

	_build_stat_rows()
	refresh_from_state()


func _build_stat_rows() -> void:
	for child in stats_box.get_children():
		child.queue_free()

	var keys := [
		{"key": "str", "name": "STR"},
		{"key": "vit", "name": "VIT"},
		{"key": "agi", "name": "AGI"},
		{"key": "int_stat", "name": "INT"},
		{"key": "luk", "name": "LUK"},
	]

	for entry in keys:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn_add := Button.new()
		btn_add.text = "+1"
		btn_add.pressed.connect(_on_add_stat.bind(entry["key"]))
		row.add_child(lbl)
		row.add_child(btn_add)
		stats_box.add_child(row)
		_stat_labels[entry["key"]] = lbl

	var apply_btn := Button.new()
	apply_btn.text = "Terapkan Alokasi Stat"
	apply_btn.pressed.connect(_on_apply_stats_pressed)
	stats_box.add_child(apply_btn)


func refresh_from_state() -> void:
	var c: Dictionary = GameState.self_character
	var char_name: String = str(c.get("name", "Petualang"))
	var level: int = int(c.get("level", 1))
	var exp_val: int = int(c.get("exp", 0))
	var exp_next: int = int(c.get("exp_to_next_level", 100))
	var stat_pts: int = int(c.get("stat_points", 0))
	var pending_total: int = _get_pending_total()

	title_label.text = "Status — %s" % char_name
	summary_label.text = "Lv.%d  |  EXP: %d / %d  |  HP: %d / %d" % [
		level,
		exp_val,
		exp_next,
		int(c.get("current_hp", 170)),
		int(c.get("max_hp", 170)),
	]

	var derived: Dictionary = c.get("derived", {})
	derived_label.text = "ATK: %d  |  MATK: %d  |  DEF: %d  |  CRIT: %.1f%%" % [
		int(derived.get("physical_atk", 22)),
		int(derived.get("magic_atk", 22)),
		int(derived.get("defense", 12)),
		float(derived.get("crit_chance", 0.075)) * 100.0,
	]

	points_label.text = "Sisa Stat Points: %d" % (stat_pts - pending_total)

	for key in _stat_labels.keys():
		var base_val: int = int(c.get(key, 5))
		var add_val: int = int(_pending.get(key, 0))
		var label_node: Label = _stat_labels[key]
		label_node.text = "%s: %d%s" % [
			key.replace("_stat", "").to_upper(),
			base_val,
			(" (+%d)" % add_val) if add_val > 0 else "",
		]

	_sync_customization_preview(c.get("customization", {}))


func _sync_customization_preview(custom: Dictionary) -> void:
	var hair_hex: String = str(custom.get("hair_color", "#3b2f2f"))
	var outfit_id: String = str(custom.get("outfit", "tunic_green"))
	preview_hair.color = Color(hair_hex)

	for i in range(HAIR_PRESETS.size()):
		if HAIR_PRESETS[i]["hex"] == hair_hex:
			hair_option.selected = i
			break

	for i in range(OUTFIT_PRESETS.size()):
		if OUTFIT_PRESETS[i]["id"] == outfit_id:
			outfit_option.selected = i
			preview_outfit.color = OUTFIT_PRESETS[i]["color"]
			break


func _get_pending_total() -> int:
	var total := 0
	for v in _pending.values():
		total += int(v)
	return total


func _on_add_stat(stat_key: String) -> void:
	var available: int = int(GameState.self_character.get("stat_points", 0))
	if _get_pending_total() >= available:
		status_label.text = "Stat points tidak mencukupi."
		return
	_pending[stat_key] = int(_pending[stat_key]) + 1
	status_label.text = ""
	refresh_from_state()


func _on_apply_stats_pressed() -> void:
	if _get_pending_total() <= 0:
		status_label.text = "Pilih minimal +1 stat terlebih dahulu."
		return

	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	status_label.text = "Menyimpan alokasi stat..."
	var res := await NetworkManager.allocate_stats(world_id, _pending)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	var data: Dictionary = res["data"]
	GameState.self_character["stat_points"] = int(data.get("stat_points_remaining", 0))
	var stats: Dictionary = data.get("stats", {})
	for k in stats.keys():
		GameState.self_character[k] = int(stats[k])
	var derived: Dictionary = data.get("derived", {})
	GameState.self_character["derived"] = derived
	GameState.self_character["max_hp"] = int(derived.get("max_hp", GameState.self_character.get("max_hp", 170)))

	_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
	status_label.text = "Stat berhasil diperbarui!"
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_customization_changed(_idx: int) -> void:
	var hair_preset: Dictionary = HAIR_PRESETS[hair_option.selected]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[outfit_option.selected]
	preview_hair.color = Color(hair_preset["hex"])
	preview_outfit.color = outfit_preset["color"]


func _on_save_custom_pressed() -> void:
	var world_id: String = str(GameState.active_world.get("world_id", ""))
	if world_id.is_empty():
		return

	var hair_preset: Dictionary = HAIR_PRESETS[hair_option.selected]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[outfit_option.selected]
	var payload := {
		"gender": str(GameState.self_character.get("customization", {}).get("gender", "neutral")),
		"skin": str(GameState.self_character.get("customization", {}).get("skin", "warm_1")),
		"hair_style": str(GameState.self_character.get("customization", {}).get("hair_style", "short_1")),
		"hair_color": hair_preset["hex"],
		"outfit": outfit_preset["id"],
	}

	status_label.text = "Menyimpan kustomisasi..."
	var res := await NetworkManager.update_customization(world_id, payload)
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	GameState.self_character = res["data"]
	status_label.text = "Tampilan karakter tersimpan!"
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
