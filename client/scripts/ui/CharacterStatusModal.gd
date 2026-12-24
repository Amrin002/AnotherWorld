extends Control

## Panel Status Karakter, Alokasi 5 Atribut (STR/VIT/AGI/INT/LUK), dan Kustomisasi (Tiket T-007 + B-007).
## Bekerja penuh di mode Online (sinkron server PostgreSQL) maupun Offline (lokal).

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
var _magic_req_label: Label = null
var _fetching_server: bool = false


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	save_custom_button.pressed.connect(_on_save_custom_pressed)
	hair_option.item_selected.connect(_on_customization_changed)
	outfit_option.item_selected.connect(_on_customization_changed)
	visibility_changed.connect(_on_visibility_changed)
	GameState.action_stats_changed.connect(refresh_from_state)

	for preset in HAIR_PRESETS:
		hair_option.add_item(preset["label"])
	for preset in OUTFIT_PRESETS:
		outfit_option.add_item(preset["label"])

	_build_stat_rows()
	_ensure_magic_req_label()
	refresh_from_state()


func _ensure_magic_req_label() -> void:
	if _magic_req_label != null and is_instance_valid(_magic_req_label):
		return
	var parent_box := derived_label.get_parent()
	if parent_box == null:
		return
	_magic_req_label = Label.new()
	_magic_req_label.name = "MagicReqLabel"
	_magic_req_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_magic_req_label.add_theme_font_size_override("font_size", 7)
	parent_box.add_child(_magic_req_label)
	parent_box.move_child(_magic_req_label, derived_label.get_index() + 1)


func _on_visibility_changed() -> void:
	if visible:
		_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
		status_label.text = ""
		refresh_from_state()
		refresh_from_server_if_online()


func _get_active_world_id() -> String:
	var wid := str(GameState.active_world.get("world_id", ""))
	if wid.is_empty():
		wid = str(GameState.active_world.get("id", ""))
	return wid


func _is_online_mode() -> bool:
	return not _get_active_world_id().is_empty() and not GameState.jwt_token.is_empty()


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
		row.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn_sub := Button.new()
		btn_sub.text = "-1"
		btn_sub.focus_mode = Control.FOCUS_NONE
		btn_sub.pressed.connect(_on_sub_stat.bind(entry["key"]))
		var btn_add := Button.new()
		btn_add.text = "+1"
		btn_add.focus_mode = Control.FOCUS_NONE
		btn_add.pressed.connect(_on_add_stat.bind(entry["key"]))
		row.add_child(lbl)
		row.add_child(btn_sub)
		row.add_child(btn_add)
		stats_box.add_child(row)
		_stat_labels[entry["key"]] = lbl

	var apply_btn := Button.new()
	apply_btn.text = "Terapkan Alokasi Stat"
	apply_btn.focus_mode = Control.FOCUS_NONE
	apply_btn.pressed.connect(_on_apply_stats_pressed)
	stats_box.add_child(apply_btn)


func refresh_from_server_if_online() -> void:
	if _fetching_server or not _is_online_mode():
		return
	var world_id := _get_active_world_id()
	_fetching_server = true
	var res := await NetworkManager.get_character(world_id)
	_fetching_server = false
	if not is_inside_tree():
		return
	if res["ok"] and typeof(res["data"]) == TYPE_DICTIONARY:
		GameState.self_character.merge(res["data"], true)
		GameState.sync_action_stats_from_character()
		refresh_from_state()


func refresh_from_state() -> void:
	if not is_node_ready():
		return
	GameState.ensure_self_character_defaults()
	var c: Dictionary = GameState.self_character
	var char_name: String = str(c.get("name", "Petualang"))
	var level: int = int(c.get("level", GameState.offline_level))
	var exp_val: int = int(c.get("exp", GameState.offline_exp))
	var exp_next: int = int(c.get("exp_to_next_level", GameState.exp_required_for_level(level)))
	var stat_pts: int = int(c.get("stat_points", 0))
	var pending_total: int = _get_pending_total()
	var remaining_pts := maxi(0, stat_pts - pending_total)

	title_label.text = "Status — %s" % char_name
	var exp_str := "MAX" if exp_next <= 0 else "%d / %d" % [exp_val, exp_next]
	var cur_int: int = int(c.get("int_stat", 5))
	var preview_int: int = cur_int + int(_pending.get("int_stat", 0))
	var preview_max_mp: int = 30 + (level * 4) + (preview_int * 8)
	var mp_str := "%d / %d" % [int(round(GameState.action_mp)), int(round(GameState.action_max_mp))]
	if int(_pending.get("int_stat", 0)) > 0:
		mp_str += " -> %d" % preview_max_mp
	summary_label.text = "Lv.%d  |  EXP: %s  |  HP: %d/%d  |  MP: %s" % [
		level,
		exp_str,
		GameState.action_hp,
		GameState.action_max_hp,
		mp_str,
	]

	var derived: Dictionary = c.get("derived", {})
	var mp_regen_val: float = float(derived.get("mp_regen", GameState.action_mp_regen_rate))
	derived_label.text = "ATK: %d  |  MATK: %d  |  DEF: %d  |  MP/d: %.1f  |  CRIT: %.1f%%" % [
		int(derived.get("physical_atk", 22)),
		int(derived.get("magic_atk", 22)),
		int(derived.get("defense", 12)),
		mp_regen_val,
		float(derived.get("crit_chance", 0.075)) * 100.0,
	]

	if _magic_req_label != null:
		var min_int := GameState.MAGIC_MIN_INT
		if cur_int >= min_int:
			_magic_req_label.text = "Magic: TERBUKA (INT %d/%d — Fireball [R] & Healing Light [F] siap!)" % [cur_int, min_int]
			_magic_req_label.add_theme_color_override("font_color", Color(0.46, 0.96, 0.88))
		elif preview_int >= min_int:
			_magic_req_label.text = "Magic: AKAN TERBUKA setelah Terapkan! (INT %d -> %d / min. %d)" % [cur_int, preview_int, min_int]
			_magic_req_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.40))
		else:
			_magic_req_label.text = "Magic: TERKUNCI — Butuh INT minimal %d (INT saat ini: %d/%d)" % [min_int, cur_int, min_int]
			_magic_req_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.38))

	points_label.text = "Sisa Stat Points: %d" % remaining_pts
	points_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.90, 0.35) if remaining_pts > 0 else Color(0.86, 0.90, 0.96)
	)

	for key in _stat_labels.keys():
		var base_val: int = int(c.get(key, 5))
		var add_val: int = int(_pending.get(key, 0))
		var label_node: Label = _stat_labels[key]
		var extra_hint := " [Min.10 Magic]" if key == "int_stat" and base_val < GameState.MAGIC_MIN_INT else ""
		label_node.text = "%s: %d%s%s" % [
			key.replace("_stat", "").to_upper(),
			base_val,
			(" (+%d)" % add_val) if add_val > 0 else "",
			extra_hint,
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
	GameState.ensure_self_character_defaults()
	var available: int = int(GameState.self_character.get("stat_points", 0))
	if _get_pending_total() >= available:
		status_label.text = "Stat points tidak mencukupi. Naik level dulu untuk +5 poin!"
		return
	_pending[stat_key] = int(_pending[stat_key]) + 1
	status_label.text = ""
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()


func _on_sub_stat(stat_key: String) -> void:
	if int(_pending.get(stat_key, 0)) <= 0:
		return
	_pending[stat_key] = int(_pending[stat_key]) - 1
	status_label.text = ""
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()


func _on_apply_stats_pressed() -> void:
	if _get_pending_total() <= 0:
		status_label.text = "Pilih minimal +1 stat terlebih dahulu."
		return

	if not _is_online_mode():
		var local_res := GameState.allocate_offline_stats(_pending)
		if not bool(local_res.get("ok", false)):
			status_label.text = str(local_res.get("message", "Gagal memperbarui stat."))
			return
		_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
		status_label.text = "Stat berhasil diperbarui!"
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("heal")
		refresh_from_state()
		character_updated.emit(GameState.self_character)
		return

	var world_id := _get_active_world_id()
	status_label.text = "Menyimpan alokasi stat..."
	var res := await NetworkManager.allocate_stats(world_id, _pending)
	if not is_inside_tree():
		return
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
	GameState.sync_action_stats_from_character()

	_pending = {"str": 0, "vit": 0, "agi": 0, "int_stat": 0, "luk": 0}
	status_label.text = "Stat berhasil diperbarui!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("heal")
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_customization_changed(_idx: int) -> void:
	var hair_preset: Dictionary = HAIR_PRESETS[hair_option.selected]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[outfit_option.selected]
	preview_hair.color = Color(hair_preset["hex"])
	preview_outfit.color = outfit_preset["color"]


func _on_save_custom_pressed() -> void:
	var hair_preset: Dictionary = HAIR_PRESETS[hair_option.selected]
	var outfit_preset: Dictionary = OUTFIT_PRESETS[outfit_option.selected]
	var payload := {
		"gender": str(GameState.self_character.get("customization", {}).get("gender", "neutral")),
		"skin": str(GameState.self_character.get("customization", {}).get("skin", "warm_1")),
		"hair_style": str(GameState.self_character.get("customization", {}).get("hair_style", "short_1")),
		"hair_color": hair_preset["hex"],
		"outfit": outfit_preset["id"],
	}

	if not _is_online_mode():
		GameState.set_self_customization(payload)
		status_label.text = "Tampilan karakter tersimpan (Mode Lokal)!"
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("ui_click")
		refresh_from_state()
		character_updated.emit(GameState.self_character)
		return

	var world_id := _get_active_world_id()
	status_label.text = "Menyimpan kustomisasi..."
	var res := await NetworkManager.update_customization(world_id, payload)
	if not is_inside_tree():
		return
	if not res["ok"]:
		status_label.text = str(res["error_message"])
		return

	GameState.self_character.merge(res["data"], true)
	var saved_custom: Variant = res["data"].get("customization", payload)
	if typeof(saved_custom) == TYPE_DICTIONARY:
		GameState.set_self_customization(saved_custom as Dictionary)
	else:
		GameState.set_self_customization(payload)
	status_label.text = "Tampilan karakter tersimpan & tersinkron ke rekan!"
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	refresh_from_state()
	character_updated.emit(GameState.self_character)


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
