class_name BattleUnitView
extends Node2D

## Tampilan visual satu unit (pemain atau monster/Boss) di arena BattleScene ala JRPG (Tiket Q-002).
## Menyediakan sprite pixel art, animasi idle, lunge serangan, hit-flash, HP bar halus, dan indikator giliran.

signal unit_clicked(actor_id: String)

const PLAYER_SHEET: Texture2D = preload("res://assets/sprites/mystic_woods/characters/player.png")

const MONSTER_VISUALS: Dictionary = {
	"forest_slime": {
		"path": "res://assets/sprites/custom/mobs/green_slime.png",
		"scale": 0.19,
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"is_boss": false,
	},
	"shadow_wolf": {
		"path": "res://assets/sprites/custom/mobs/goblin_warrior.png",
		"scale": 0.21,
		"tint": Color(0.95, 0.95, 1.0, 1.0),
		"is_boss": false,
	},
	"cave_golem": {
		"path": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.23,
		"tint": Color(0.92, 0.94, 0.98, 1.0),
		"is_boss": false,
	},
	"ancient_guardian": {
		"path": "res://assets/sprites/custom/mobs/dark_minotaur.png",
		"scale": 0.28,
		"tint": Color(1.0, 0.96, 0.92, 1.0),
		"is_boss": true,
	},
	"crystal_spider": {
		"path": "res://assets/sprites/custom/mobs/blue_slime.png",
		"scale": 0.21,
		"tint": Color(0.88, 0.98, 1.0, 1.0),
		"is_boss": false,
	},
	"obsidian_knight": {
		"path": "res://assets/sprites/custom/mobs/armored_minotaur.png",
		"scale": 0.29,
		"tint": Color(0.76, 0.72, 0.92, 1.0),
		"is_boss": true,
	},
	"void_stalker": {
		"path": "res://assets/sprites/custom/mobs/goblin_shaman.png",
		"scale": 0.22,
		"tint": Color(0.86, 0.76, 1.0, 1.0),
		"is_boss": false,
	},
	"abyssal_overlord": {
		"path": "res://assets/sprites/custom/mobs/dark_minotaur.png",
		"scale": 0.31,
		"tint": Color(1.0, 0.72, 0.78, 1.0),
		"is_boss": true,
	},
}

var actor_id: String = ""
var unit_name: String = ""
var is_player: bool = false
var is_local_player: bool = false
var is_boss_unit: bool = false
var is_ko: bool = false
var is_active_turn: bool = false
var is_selected_target: bool = false
var home_position: Vector2 = Vector2.ZERO

var _sprite_root: Node2D
var _shadow: Polygon2D
var _sprite: Sprite2D
var _turn_cursor: Label
var _target_cursor: Label
var _name_label: Label
var _status_label: Label
var _hp_bar: ProgressBar
var _hp_value_label: Label
var _click_btn: Button

var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_tint: Color = Color.WHITE
var _idle_time: float = 0.0
var _player_anim_timer: float = 0.0
var _player_frame: int = 0
var _is_attacking: bool = false
var _hp_tween: Tween


func setup(unit: Dictionary, local_player_id: String, start_pos: Vector2) -> void:
	actor_id = str(unit.get("actor_id", ""))
	unit_name = str(unit.get("name", "?"))
	is_player = bool(unit.get("is_player", false))
	is_local_player = is_player and (actor_id == local_player_id)
	home_position = start_pos
	position = start_pos
	_idle_time = randf() * TAU

	_build_nodes(unit)
	apply_unit_state(unit, false, false, true)


func _build_nodes(unit: Dictionary) -> void:
	# Bayangan lembut di bawah kaki unit
	_shadow = Polygon2D.new()
	_shadow.color = Color(0.0, 0.0, 0.0, 0.36)
	var shadow_rx := 16.0
	var shadow_ry := 5.0
	if not is_player:
		var m_code := _extract_monster_code(unit)
		var m_cfg: Dictionary = MONSTER_VISUALS.get(m_code, {})
		is_boss_unit = bool(m_cfg.get("is_boss", false))
		if is_boss_unit:
			shadow_rx = 26.0
			shadow_ry = 7.0
		else:
			shadow_rx = 18.0
			shadow_ry = 5.5
	var pts := PackedVector2Array()
	for i in range(12):
		var a := float(i) * TAU / 12.0
		pts.append(Vector2(cos(a) * shadow_rx, sin(a) * shadow_ry))
	_shadow.polygon = pts
	_shadow.position = Vector2(0, 12)
	add_child(_shadow)

	# Wadah sprite agar efek lunge/shake tidak mengganggu posisi HUD bar
	_sprite_root = Node2D.new()
	add_child(_sprite_root)

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_root.add_child(_sprite)

	var hud_y_offset := 18.0
	var cursor_y := -30.0
	var bar_width := 76.0

	if is_player:
		_sprite.texture = PLAYER_SHEET
		_sprite.hframes = 6
		_sprite.vframes = 10
		_sprite.frame_coords = Vector2i(0, 1)  # Idle menghadap kanan
		_sprite.flip_h = false
		_base_sprite_scale = Vector2(1.45, 1.45)
		_sprite.scale = _base_sprite_scale
		_sprite.position = Vector2(0, -10)
		_base_tint = Color.WHITE if is_local_player else Color(0.84, 0.94, 1.0, 1.0)
		cursor_y = -34.0
		hud_y_offset = 17.0
	else:
		var m_code := _extract_monster_code(unit)
		var cfg: Dictionary = MONSTER_VISUALS.get(
			m_code,
			{
				"path": "res://assets/sprites/custom/mobs/green_slime.png",
				"scale": 0.20,
				"tint": Color.WHITE,
				"is_boss": false,
			}
		)
		var tex_path: String = str(cfg.get("path", "res://assets/sprites/custom/mobs/green_slime.png"))
		if ResourceLoader.exists(tex_path):
			_sprite.texture = load(tex_path)
		var s: float = float(cfg.get("scale", 0.20))
		_base_sprite_scale = Vector2(s, s)
		_sprite.scale = _base_sprite_scale
		_sprite.flip_h = true  # Musuh menghadap ke kiri (ke arah party)
		_base_tint = cfg.get("tint", Color.WHITE)
		if is_boss_unit:
			_sprite.position = Vector2(0, -18)
			cursor_y = -52.0
			hud_y_offset = 19.0
			bar_width = 104.0
		else:
			_sprite.position = Vector2(0, -10)
			cursor_y = -34.0
			hud_y_offset = 17.0
			bar_width = 82.0

	_sprite.modulate = _base_tint

	# Indikator panah giliran aktif di atas kepala
	_turn_cursor = Label.new()
	_turn_cursor.text = "▼"
	_turn_cursor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn_cursor.position = Vector2(-12, cursor_y)
	_turn_cursor.custom_minimum_size = Vector2(24, 14)
	_turn_cursor.add_theme_font_size_override("font_size", 10)
	_turn_cursor.add_theme_color_override("font_color", Color(1.0, 0.88, 0.25))
	_turn_cursor.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.02))
	_turn_cursor.add_theme_constant_override("outline_size", 3)
	_turn_cursor.visible = false
	add_child(_turn_cursor)

	# Indikator target terpilih (untuk musuh)
	_target_cursor = Label.new()
	_target_cursor.text = "TARGET"
	_target_cursor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_cursor.position = Vector2(-26, cursor_y - 11.0)
	_target_cursor.custom_minimum_size = Vector2(52, 12)
	_target_cursor.add_theme_font_size_override("font_size", 7)
	_target_cursor.add_theme_color_override("font_color", Color(1.0, 0.42, 0.35))
	_target_cursor.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.02))
	_target_cursor.add_theme_constant_override("outline_size", 2)
	_target_cursor.visible = false
	add_child(_target_cursor)

	# Nama unit di bawah kaki
	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.position = Vector2(-bar_width * 0.5 - 12.0, hud_y_offset)
	_name_label.custom_minimum_size = Vector2(bar_width + 24.0, 12)
	_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.add_theme_color_override("font_color", Color(0.96, 0.97, 1.0))
	_name_label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.1))
	_name_label.add_theme_constant_override("outline_size", 3)
	add_child(_name_label)

	# HP Bar ramping khas JRPG (tinggi konsisten 8px tanpa tumpang-tindih label)
	_hp_bar = ProgressBar.new()
	var bar_h := 8.0 if not is_boss_unit else 9.0
	_hp_bar.position = Vector2(-bar_width * 0.5, hud_y_offset + 12.0)
	_hp_bar.custom_minimum_size = Vector2(bar_width, bar_h)
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_theme_font_size_override("font_size", 1)
	_apply_hp_bar_style(1.0)
	add_child(_hp_bar)
	_hp_bar.size = Vector2(bar_width, bar_h)

	# Teks angka HP + badge status
	_hp_value_label = Label.new()
	_hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_value_label.position = Vector2(-bar_width * 0.5 - 6.0, hud_y_offset + 12.0 + bar_h + 2.0)
	_hp_value_label.custom_minimum_size = Vector2(bar_width + 12.0, 10)
	_hp_value_label.add_theme_font_size_override("font_size", 7)
	_hp_value_label.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_hp_value_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	_hp_value_label.add_theme_constant_override("outline_size", 2)
	add_child(_hp_value_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.position = Vector2(-bar_width * 0.5 - 8.0, hud_y_offset + 12.0 + bar_h + 12.0)
	_status_label.custom_minimum_size = Vector2(bar_width + 16.0, 10)
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0))
	_status_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	_status_label.add_theme_constant_override("outline_size", 2)
	add_child(_status_label)

	# Area klik agar pemain bisa memilih musuh target dengan klik/tap
	if not is_player:
		_click_btn = Button.new()
		_click_btn.flat = true
		_click_btn.focus_mode = Control.FOCUS_NONE
		var hit_w := 64.0 if is_boss_unit else 46.0
		var hit_h := 64.0 if is_boss_unit else 46.0
		_click_btn.position = Vector2(-hit_w * 0.5, -hit_h + 14.0)
		_click_btn.size = Vector2(hit_w, hit_h)
		_click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_click_btn.pressed.connect(func(): unit_clicked.emit(actor_id))
		add_child(_click_btn)


func _process(delta: float) -> void:
	_idle_time += delta

	# Animasi panah giliran aktif
	if _turn_cursor != null and _turn_cursor.visible:
		_turn_cursor.position.y = (-52.0 if is_boss_unit else -34.0) + sin(_idle_time * 6.0) * 2.5

	if _is_attacking or _sprite == null:
		return

	if is_ko:
		if is_player:
			_sprite.frame_coords = Vector2i(2, 9)
		return

	if is_player:
		_player_anim_timer += delta
		if _player_anim_timer >= 0.18:
			_player_anim_timer = 0.0
			_player_frame = (_player_frame + 1) % 6
			_sprite.frame_coords = Vector2i(_player_frame, 1)
	else:
		# Animasi bernapas halus untuk monster & Boss
		var bob_amp := 1.4 if not is_boss_unit else 1.8
		var base_y := -18.0 if is_boss_unit else -10.0
		_sprite.position.y = base_y + sin(_idle_time * 3.1) * bob_amp
		var breath := 1.0 + sin(_idle_time * 3.1) * 0.03
		_sprite.scale = Vector2(_base_sprite_scale.x, _base_sprite_scale.y * breath)


func apply_unit_state(
	unit: Dictionary,
	active_turn: bool,
	selected_target: bool,
	instant_hp: bool = false
) -> void:
	unit_name = str(unit.get("name", unit_name))
	is_ko = bool(unit.get("is_ko", false))
	is_active_turn = active_turn and not is_ko
	is_selected_target = selected_target and not is_ko and not is_player

	var max_hp: int = max(1, int(unit.get("max_hp", 1)))
	var cur_hp: int = clampi(int(unit.get("current_hp", unit.get("hp", max_hp))), 0, max_hp)
	var display_name := _compact_name(unit_name)
	if is_local_player:
		display_name += " (Kamu)"
	elif bool(unit.get("joined_as_assist", false)):
		display_name += " ★"
	_name_label.text = display_name

	if instant_hp:
		_hp_bar.max_value = max_hp
		_hp_bar.value = cur_hp
		_apply_hp_bar_style(float(cur_hp) / float(max_hp))
	else:
		animate_hp_to(cur_hp, max_hp)

	_hp_value_label.text = "KO" if is_ko else "%d/%d" % [cur_hp, max_hp]
	_turn_cursor.visible = is_active_turn
	_target_cursor.visible = is_selected_target

	# Kumpulkan badge status (Defend, Poison, Stun, ATK Buff, KO)
	var tags: PackedStringArray = PackedStringArray()
	if is_ko:
		tags.append("[KO]")
	else:
		if bool(unit.get("is_defending", false)):
			tags.append("🛡 DEF")
		var effects: Variant = unit.get("status_effects", {})
		if typeof(effects) == TYPE_DICTIONARY:
			if effects.has("poison"):
				tags.append("☠ PSN(%d)" % int(effects["poison"]))
			if effects.has("stun"):
				tags.append("⚡ STN(%d)" % int(effects["stun"]))
			if effects.has("atk_buff"):
				tags.append("▲ ATK(%d)" % int(effects["atk_buff"]))
	_status_label.text = " ".join(tags)

	# Visual saat KO vs aktif
	if is_ko:
		_sprite.modulate = Color(0.45, 0.45, 0.5, 0.6)
		if is_player:
			_sprite.frame_coords = Vector2i(2, 9)
		else:
			_sprite.rotation_degrees = 18.0
	else:
		_sprite.modulate = _base_tint
		_sprite.rotation_degrees = 0.0


func animate_hp_to(new_hp: int, new_max_hp: int) -> void:
	_hp_bar.max_value = max(1, new_max_hp)
	_hp_value_label.text = "KO" if new_hp <= 0 else "%d/%d" % [new_hp, new_max_hp]
	var ratio := clampf(float(new_hp) / float(max(1, new_max_hp)), 0.0, 1.0)
	_apply_hp_bar_style(ratio)

	if _hp_tween != null and _hp_tween.is_running():
		_hp_tween.kill()
	_hp_tween = create_tween()
	_hp_tween.tween_property(_hp_bar, "value", float(new_hp), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_attack_lunge(target_pos: Vector2) -> void:
	_is_attacking = true
	var dir := target_pos - position
	var lunge_offset := dir * 0.42
	if lunge_offset.length() > 78.0:
		lunge_offset = lunge_offset.normalized() * 78.0

	if is_player:
		_sprite.frame_coords = Vector2i(1, 7)  # Frame serangan menghadap kanan

	var tw := create_tween()
	tw.tween_property(_sprite_root, "position", lunge_offset, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_player:
		tw.tween_callback(func(): _sprite.frame_coords = Vector2i(2, 7))
	else:
		tw.parallel().tween_property(_sprite, "scale", Vector2(_base_sprite_scale.x * 1.14, _base_sprite_scale.y * 0.90), 0.10)
	tw.tween_interval(0.06)
	tw.tween_property(_sprite_root, "position", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	if not is_player:
		tw.parallel().tween_property(_sprite, "scale", _base_sprite_scale, 0.14)
	await tw.finished

	_is_attacking = false
	if is_player and not is_ko:
		_sprite.frame_coords = Vector2i(0, 1)


func play_hit_flash(is_crit: bool = false) -> void:
	var flash_color := Color(2.8, 0.55, 0.55, 1.0) if is_crit else Color(2.3, 2.3, 2.3, 1.0)
	var shake_px := 7.0 if is_crit else 4.0

	var tw := create_tween()
	_sprite.modulate = flash_color
	tw.tween_property(_sprite_root, "position:x", -shake_px, 0.04)
	tw.tween_property(_sprite_root, "position:x", shake_px, 0.05)
	tw.tween_property(_sprite_root, "position:x", -shake_px * 0.5, 0.04)
	tw.tween_property(_sprite_root, "position:x", 0.0, 0.04)
	var end_tint := Color(0.45, 0.45, 0.5, 0.6) if is_ko else _base_tint
	tw.parallel().tween_property(_sprite, "modulate", end_tint, 0.18)
	await tw.finished


func play_defend_effect() -> void:
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color(0.55, 0.95, 1.6, 1.0), 0.10)
	tw.parallel().tween_property(_sprite_root, "scale", Vector2(1.10, 1.10), 0.10)
	tw.tween_property(_sprite, "modulate", _base_tint, 0.18)
	tw.parallel().tween_property(_sprite_root, "scale", Vector2.ONE, 0.18)
	await tw.finished


func play_heal_effect(is_revive: bool = false) -> void:
	var glow := Color(1.8, 1.6, 0.5, 1.0) if is_revive else Color(0.55, 1.8, 0.85, 1.0)
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", glow, 0.12)
	tw.parallel().tween_property(_sprite_root, "position:y", -6.0, 0.12)
	tw.tween_property(_sprite, "modulate", _base_tint, 0.20)
	tw.parallel().tween_property(_sprite_root, "position:y", 0.0, 0.20)
	await tw.finished


func play_poison_effect() -> void:
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate", Color(1.3, 0.5, 1.6, 1.0), 0.10)
	tw.tween_property(_sprite, "modulate", Color(0.45, 0.45, 0.5, 0.6) if is_ko else _base_tint, 0.20)
	await tw.finished


func get_popup_anchor() -> Vector2:
	return position + Vector2(0, -44.0 if is_boss_unit else -28.0)


func _apply_hp_bar_style(ratio: float) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.11, 0.15, 0.92)
	bg.border_width_left = 1
	bg.border_width_top = 1
	bg.border_width_right = 1
	bg.border_width_bottom = 1
	bg.border_color = Color(0.32, 0.36, 0.45, 0.9)
	bg.corner_radius_top_left = 2
	bg.corner_radius_top_right = 2
	bg.corner_radius_bottom_right = 2
	bg.corner_radius_bottom_left = 2
	bg.content_margin_left = 0.0
	bg.content_margin_right = 0.0
	bg.content_margin_top = 0.0
	bg.content_margin_bottom = 0.0

	var fill := StyleBoxFlat.new()
	if ratio > 0.5:
		fill.bg_color = Color(0.24, 0.78, 0.42)
	elif ratio > 0.25:
		fill.bg_color = Color(0.92, 0.68, 0.18)
	else:
		fill.bg_color = Color(0.88, 0.25, 0.25)
	fill.corner_radius_top_left = 1
	fill.corner_radius_top_right = 1
	fill.corner_radius_bottom_right = 1
	fill.corner_radius_bottom_left = 1
	fill.content_margin_left = 0.0
	fill.content_margin_right = 0.0
	fill.content_margin_top = 0.0
	fill.content_margin_bottom = 0.0

	_hp_bar.add_theme_stylebox_override("background", bg)
	_hp_bar.add_theme_stylebox_override("fill", fill)


func _extract_monster_code(unit: Dictionary) -> String:
	var explicit_code := str(unit.get("monster_code", ""))
	if not explicit_code.is_empty():
		return explicit_code

	# Server menyusun actor_id musuh sebagai "enemy_<idx>_<monster_code>"
	var id_str := str(unit.get("actor_id", ""))
	if id_str.begins_with("enemy_"):
		var parts := id_str.split("_", false, 2)
		if parts.size() >= 3:
			return parts[2]

	# Fallback berdasarkan nama
	var lower_name := str(unit.get("name", "")).to_lower()
	for code in MONSTER_VISUALS.keys():
		if lower_name.contains(code.replace("_", " ")):
			return code
	return "forest_slime"


func _compact_name(full_name: String) -> String:
	var paren_idx := full_name.find("(")
	if paren_idx > 0:
		return full_name.substr(0, paren_idx).strip_edges()
	return full_name
