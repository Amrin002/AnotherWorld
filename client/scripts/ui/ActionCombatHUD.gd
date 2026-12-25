extends Control
class_name ActionCombatHUD

## HUD Permanen Real-Time Action RPG Combat (AC-001 & AC-003) untuk resolusi 480x270.
## Menampilkan HP Bar, Stamina Bar, Buff Masakan, Quick-Slot Consumables [1][2][3],
## Boss HP Banner, dan Overlay Downed/KO dengan Soft Death Penalty (-5% Personal Gold, 5A).

var _player: Node = null
var _vitals_box: PanelContainer = null
var _skill_bar: HBoxContainer = null
var _quick_bar: HBoxContainer = null
var _hp_fill: ColorRect = null
var _hp_label: Label = null
var _mp_fill: ColorRect = null
var _mp_label: Label = null
var _sta_fill: ColorRect = null
var _sta_label: Label = null
var _exp_fill: ColorRect = null
var _exp_label: Label = null
var _last_exp_seen: int = -1
var _last_level_seen: int = -1
var _exp_flash_timer: float = 0.0
var _buff_label: Label = null
var _quick_buttons: Array[Button] = []
var _skill_buttons: Dictionary = {}

var _boss_panel: PanelContainer = null
var _boss_name_label: Label = null
var _boss_hp_fill: ColorRect = null
var _boss_hp_label: Label = null

var _downed_panel: PanelContainer = null
var _downed_desc: Label = null
var _downed_timer: float = 0.0
var _respawning: bool = false


static func attach(
	_scene: Node,
	hud_parent: Node,
	player_node: Node,
	top_offset: float = 28.0,
	touch_ctrl: Control = null
) -> ActionCombatHUD:
	if hud_parent == null:
		return null
	var existing := hud_parent.get_node_or_null("ActionCombatHUD")
	if existing != null and existing is ActionCombatHUD:
		return existing as ActionCombatHUD

	var hud := ActionCombatHUD.new()
	hud.name = "ActionCombatHUD"
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._player = player_node
	hud._build_ui(top_offset)
	hud_parent.add_child(hud)
	# Tempatkan ActionCombatHUD di lapisan paling belakang HUD agar tidak pernah menutupi Modal/Dialog NPC
	hud_parent.move_child(hud, 0)

	if touch_ctrl != null and touch_ctrl.has_signal("attack_pressed") and player_node != null:
		touch_ctrl.attack_pressed.connect(func():
			if is_instance_valid(player_node) and player_node.has_method("try_attack"):
				player_node.call("try_attack")
		)

	return hud


func _ready() -> void:
	GameState.action_stats_changed.connect(_refresh_vitals)
	GameState.quick_slots_changed.connect(_refresh_quick_slots)
	GameState.player_downed_changed.connect(_on_player_downed_changed)
	_refresh_vitals()
	_refresh_quick_slots()
	_on_player_downed_changed(GameState.action_downed)


func _is_overlay_ui_open() -> bool:
	if is_instance_valid(_player):
		var modal_cb: Variant = _player.get("modal_check")
		if modal_cb is Callable and (modal_cb as Callable).is_valid():
			if bool((modal_cb as Callable).call()):
				return true
	var parent_node := get_parent()
	var containers: Array[Node] = []
	if parent_node != null:
		containers.append(parent_node)
		if parent_node.get_parent() != null and parent_node.get_parent() is CanvasLayer:
			containers.append(parent_node.get_parent())
	for container in containers:
		for child in container.get_children():
			if child == self or child == parent_node or not (child is CanvasItem):
				continue
			if not (child as CanvasItem).visible:
				continue
			var cname := child.name.to_lower()
			if "modal" in cname or "dialogue" in cname or "dialog" in cname or "shop" in cname:
				return true
	return false


func _process(delta: float) -> void:
	if _exp_flash_timer > 0.0:
		_exp_flash_timer = maxf(0.0, _exp_flash_timer - delta)
		if _exp_fill != null:
			var t := clampf(_exp_flash_timer / 0.45, 0.0, 1.0)
			_exp_fill.color = Color(0.56, 0.44, 0.92).lerp(Color(0.98, 0.94, 0.45), t)
	var hide_combat_ui := _is_overlay_ui_open()
	if _vitals_box != null:
		_vitals_box.visible = not hide_combat_ui
	if _skill_bar != null:
		_skill_bar.visible = not hide_combat_ui
	if _quick_bar != null:
		_quick_bar.visible = not hide_combat_ui

	if not hide_combat_ui:
		_refresh_skill_buttons()

	if not hide_combat_ui and GameState.action_buff_timer > 0.0 and _buff_label != null:
		_buff_label.visible = true
		_buff_label.text = "+%d ATK +%d DEF (%ds)" % [
			GameState.action_atk_buff,
			GameState.action_def_buff,
			int(ceil(GameState.action_buff_timer)),
		]
	elif _buff_label != null and _buff_label.visible:
		_buff_label.visible = false

	if GameState.action_downed and not _respawning:
		_downed_timer = maxf(0.0, _downed_timer - delta)
		if _downed_desc != null:
			var partner_online := bool(GameState.partner_state.get("online", false))
			if partner_online:
				_downed_desc.text = "Tunggu rekan mendekat + [E] Revive Herb (%.0fd)\natau kembali ke Greenvale (-5%% Personal Gold)." % ceil(_downed_timer)
			else:
				_downed_desc.text = "Kembali ke Greenvale Village dalam %.0fd\n(Penalti ringan: -5%% Personal Gold, item aman)." % ceil(_downed_timer)
		if _downed_timer <= 0.0:
			_respawn_at_village()


func _build_ui(top_offset: float) -> void:
	# 1. Panel Vitals (HP + MP + Stamina + EXP) di pojok kanan atas
	_vitals_box = PanelContainer.new()
	var vitals_box := _vitals_box
	vitals_box.anchor_left = 1.0
	vitals_box.anchor_right = 1.0
	vitals_box.anchor_top = 0.0
	vitals_box.anchor_bottom = 0.0
	vitals_box.offset_left = -114.0
	vitals_box.offset_right = -6.0
	vitals_box.offset_top = top_offset
	vitals_box.offset_bottom = top_offset + 59.0
	vitals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.09, 0.13, 0.78)
	panel_style.border_color = Color(0.32, 0.40, 0.52, 0.85)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(3)
	panel_style.content_margin_left = 4
	panel_style.content_margin_right = 4
	panel_style.content_margin_top = 3
	panel_style.content_margin_bottom = 3
	vitals_box.add_theme_stylebox_override("panel", panel_style)
	add_child(vitals_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_box.add_child(vbox)

	var hp_holder := _make_bar_row(Color(0.22, 0.78, 0.36), 98.0, 10.0)
	_hp_fill = hp_holder["fill"]
	_hp_label = hp_holder["label"]
	vbox.add_child(hp_holder["root"])

	var mp_holder := _make_bar_row(Color(0.24, 0.56, 0.96), 98.0, 10.0)
	_mp_fill = mp_holder["fill"]
	_mp_label = mp_holder["label"]
	vbox.add_child(mp_holder["root"])

	var sta_holder := _make_bar_row(Color(0.95, 0.72, 0.22), 98.0, 10.0)
	_sta_fill = sta_holder["fill"]
	_sta_label = sta_holder["label"]
	vbox.add_child(sta_holder["root"])

	var exp_holder := _make_bar_row(Color(0.56, 0.44, 0.92), 98.0, 10.0)
	_exp_fill = exp_holder["fill"]
	_exp_label = exp_holder["label"]
	vbox.add_child(exp_holder["root"])

	_buff_label = Label.new()
	_buff_label.anchor_left = 1.0
	_buff_label.anchor_right = 1.0
	_buff_label.anchor_top = 0.0
	_buff_label.anchor_bottom = 0.0
	_buff_label.offset_left = -132.0
	_buff_label.offset_right = -6.0
	_buff_label.offset_top = top_offset + 61.0
	_buff_label.offset_bottom = top_offset + 73.0
	_buff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_buff_label.add_theme_font_size_override("font_size", 7)
	_buff_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	_buff_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09))
	_buff_label.add_theme_constant_override("outline_size", 2)
	_buff_label.visible = false
	_buff_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_buff_label)

	# 2A. Skill & Magic Bar [Q] Spin, [R] Api (INT 10+), [F] Heal (INT 10+) di atas QuickSlotBar
	_skill_bar = HBoxContainer.new()
	var skill_bar := _skill_bar
	skill_bar.name = "SkillMagicBar"
	skill_bar.anchor_left = 0.5
	skill_bar.anchor_right = 0.5
	skill_bar.anchor_top = 1.0
	skill_bar.anchor_bottom = 1.0
	skill_bar.offset_left = -90.0
	skill_bar.offset_right = 90.0
	skill_bar.offset_top = -65.0
	skill_bar.offset_bottom = -49.0
	skill_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	skill_bar.add_theme_constant_override("separation", 4)
	add_child(skill_bar)

	_skill_buttons.clear()
	var skill_defs := [
		{"code": "whirlwind", "label": "[Q]Spin", "is_magic": false},
		{"code": "fireball", "label": "[R]Api", "is_magic": true},
		{"code": "healing_light", "label": "[F]Heal", "is_magic": true},
	]
	for sd in skill_defs:
		var sbtn := Button.new()
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.custom_minimum_size = Vector2(56, 15)
		sbtn.add_theme_font_size_override("font_size", 7)
		var scode := str(sd["code"])
		sbtn.pressed.connect(func():
			if is_instance_valid(_player) and _player.has_method("try_use_skill"):
				_player.call("try_use_skill", scode)
		)
		skill_bar.add_child(sbtn)
		_skill_buttons[scode] = {
			"button": sbtn,
			"base_label": str(sd["label"]),
			"is_magic": bool(sd["is_magic"]),
		}

	# 2B. Quick-Slot Bar [1] [2] [3] di bawah-tengah (di atas BottomBar)
	_quick_bar = HBoxContainer.new()
	var qs_bar := _quick_bar
	qs_bar.name = "QuickSlotBar"
	qs_bar.anchor_left = 0.5
	qs_bar.anchor_right = 0.5
	qs_bar.anchor_top = 1.0
	qs_bar.anchor_bottom = 1.0
	qs_bar.offset_left = -86.0
	qs_bar.offset_right = 86.0
	qs_bar.offset_top = -46.0
	qs_bar.offset_bottom = -28.0
	qs_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	qs_bar.add_theme_constant_override("separation", 4)
	add_child(qs_bar)

	_quick_buttons.clear()
	for idx in range(3):
		var btn := Button.new()
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(54, 16)
		btn.add_theme_font_size_override("font_size", 7)
		var slot_index := idx
		btn.pressed.connect(func():
			if is_instance_valid(_player) and _player.has_method("use_quick_slot"):
				_player.call("use_quick_slot", slot_index)
		)
		qs_bar.add_child(btn)
		_quick_buttons.append(btn)

	# 3. Boss HP Banner (top-center, tampil hanya saat Boss aktif di Dungeon)
	_boss_panel = PanelContainer.new()
	_boss_panel.name = "BossHPBanner"
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.anchor_top = 0.0
	_boss_panel.anchor_bottom = 0.0
	_boss_panel.offset_left = -96.0
	_boss_panel.offset_right = 96.0
	_boss_panel.offset_top = top_offset
	_boss_panel.offset_bottom = top_offset + 28.0
	_boss_panel.visible = false
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var boss_style := StyleBoxFlat.new()
	boss_style.bg_color = Color(0.14, 0.04, 0.07, 0.84)
	boss_style.border_color = Color(0.92, 0.30, 0.36, 0.90)
	boss_style.set_border_width_all(1)
	boss_style.set_corner_radius_all(3)
	boss_style.content_margin_left = 6
	boss_style.content_margin_right = 6
	boss_style.content_margin_top = 2
	boss_style.content_margin_bottom = 3
	_boss_panel.add_theme_stylebox_override("panel", boss_style)
	add_child(_boss_panel)

	var boss_v := VBoxContainer.new()
	boss_v.add_theme_constant_override("separation", 2)
	boss_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(boss_v)

	_boss_name_label = Label.new()
	_boss_name_label.text = "BOSS"
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_font_size_override("font_size", 7)
	_boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.62))
	boss_v.add_child(_boss_name_label)

	var boss_bar := _make_bar_row(Color(0.88, 0.20, 0.28), 180.0, 9.0)
	_boss_hp_fill = boss_bar["fill"]
	_boss_hp_label = boss_bar["label"]
	boss_v.add_child(boss_bar["root"])

	# 4. Downed / KO Overlay Panel (5A Soft Penalty + Co-op Revive Window)
	_downed_panel = PanelContainer.new()
	_downed_panel.name = "DownedOverlay"
	_downed_panel.anchor_left = 0.5
	_downed_panel.anchor_right = 0.5
	_downed_panel.anchor_top = 0.5
	_downed_panel.anchor_bottom = 0.5
	_downed_panel.offset_left = -126.0
	_downed_panel.offset_right = 126.0
	_downed_panel.offset_top = -44.0
	_downed_panel.offset_bottom = 44.0
	_downed_panel.z_index = 20
	_downed_panel.visible = false

	var downed_style := StyleBoxFlat.new()
	downed_style.bg_color = Color(0.10, 0.04, 0.06, 0.92)
	downed_style.border_color = Color(0.95, 0.34, 0.34, 0.95)
	downed_style.set_border_width_all(2)
	downed_style.set_corner_radius_all(4)
	downed_style.content_margin_left = 8
	downed_style.content_margin_right = 8
	downed_style.content_margin_top = 6
	downed_style.content_margin_bottom = 6
	_downed_panel.add_theme_stylebox_override("panel", downed_style)
	add_child(_downed_panel)

	var dv := VBoxContainer.new()
	dv.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_theme_constant_override("separation", 5)
	_downed_panel.add_child(dv)

	var d_title := Label.new()
	d_title.text = "KAMU TUMBANG!"
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_font_size_override("font_size", 9)
	d_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
	dv.add_child(d_title)

	_downed_desc = Label.new()
	_downed_desc.text = "Kembali ke Greenvale Village (-5% Personal Gold)."
	_downed_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_downed_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_downed_desc.add_theme_font_size_override("font_size", 7)
	dv.add_child(_downed_desc)

	var respawn_btn := Button.new()
	respawn_btn.text = "Bangkit di Greenvale (-5% Gold)"
	respawn_btn.focus_mode = Control.FOCUS_NONE
	respawn_btn.add_theme_font_size_override("font_size", 7)
	respawn_btn.pressed.connect(_respawn_at_village)
	dv.add_child(respawn_btn)


func _make_bar_row(fill_color: Color, bar_width: float = 98.0, bar_height: float = 11.0) -> Dictionary:
	var root := Control.new()
	root.custom_minimum_size = Vector2(bar_width, bar_height)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.14, 0.19, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	var fill := ColorRect.new()
	fill.color = fill_color
	fill.position = Vector2(1, 1)
	fill.size = Vector2(bar_width - 2.0, bar_height - 2.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fill)

	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 0.98))
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lbl)

	return {"root": root, "fill": fill, "label": lbl}


func _refresh_vitals() -> void:
	if _hp_fill != null and _hp_label != null:
		var hp_ratio := clampf(float(GameState.action_hp) / float(maxi(1, GameState.action_max_hp)), 0.0, 1.0)
		_hp_fill.size.x = 96.0 * hp_ratio
		if hp_ratio > 0.55:
			_hp_fill.color = Color(0.22, 0.78, 0.36)
		elif hp_ratio > 0.25:
			_hp_fill.color = Color(0.95, 0.74, 0.22)
		else:
			_hp_fill.color = Color(0.92, 0.26, 0.26)
		_hp_label.text = "HP %d/%d" % [GameState.action_hp, GameState.action_max_hp]

	if _mp_fill != null and _mp_label != null:
		var mp_ratio := clampf(GameState.action_mp / maxf(1.0, GameState.action_max_mp), 0.0, 1.0)
		_mp_fill.size.x = 96.0 * mp_ratio
		if GameState.can_use_magic():
			_mp_fill.color = Color(0.24, 0.56, 0.96) if mp_ratio >= 0.25 else Color(0.22, 0.34, 0.64)
			_mp_label.text = "MP %d/%d" % [int(round(GameState.action_mp)), int(round(GameState.action_max_mp))]
		else:
			_mp_fill.color = Color(0.32, 0.36, 0.46)
			_mp_label.text = "MP %d/%d (INT10)" % [int(round(GameState.action_mp)), int(round(GameState.action_max_mp))]

	if _sta_fill != null and _sta_label != null:
		var sta_ratio := clampf(GameState.action_stamina / maxf(1.0, GameState.action_max_stamina), 0.0, 1.0)
		_sta_fill.size.x = 96.0 * sta_ratio
		_sta_fill.color = Color(0.95, 0.72, 0.22) if sta_ratio >= 0.20 else Color(0.75, 0.42, 0.20)
		_sta_label.text = "STA %d/%d" % [int(round(GameState.action_stamina)), int(round(GameState.action_max_stamina))]

	if _exp_fill != null and _exp_label != null:
		GameState.ensure_self_character_defaults()
		var c: Dictionary = GameState.self_character
		var lvl := maxi(1, int(c.get("level", GameState.offline_level)))
		var cur_exp := maxi(0, int(c.get("exp", GameState.offline_exp)))
		var next_exp := int(c.get("exp_to_next_level", GameState.exp_required_for_level(lvl)))
		var pts := maxi(0, int(c.get("stat_points", 0)))
		var exp_ratio := 1.0 if next_exp <= 0 else clampf(float(cur_exp) / float(maxi(1, next_exp)), 0.0, 1.0)
		_exp_fill.size.x = 96.0 * exp_ratio
		if _last_exp_seen >= 0 and (cur_exp != _last_exp_seen or lvl != _last_level_seen):
			_exp_flash_timer = 0.45
		_last_exp_seen = cur_exp
		_last_level_seen = lvl
		if _exp_flash_timer <= 0.0:
			_exp_fill.color = Color(0.84, 0.64, 0.24) if pts > 0 else Color(0.56, 0.44, 0.92)
		if next_exp <= 0:
			_exp_label.text = "Lv.%d MAX (+%d★)" % [lvl, pts] if pts > 0 else "Lv.%d MAX" % lvl
		elif pts > 0:
			_exp_label.text = "Lv.%d %d/%d (+%d★)" % [lvl, cur_exp, next_exp, pts]
		else:
			_exp_label.text = "Lv.%d EXP %d/%d" % [lvl, cur_exp, next_exp]

	_refresh_skill_buttons()


func _refresh_skill_buttons() -> void:
	var magic_unlocked := GameState.can_use_magic()
	for scode in _skill_buttons.keys():
		var info: Dictionary = _skill_buttons[scode]
		var sbtn: Button = info["button"] as Button
		if sbtn == null or not is_instance_valid(sbtn):
			continue
		var base_lbl := str(info["base_label"])
		var is_magic := bool(info["is_magic"])
		var cd := GameState.get_skill_cooldown(scode)
		if is_magic and not magic_unlocked:
			sbtn.text = "%sINT10" % base_lbl.substr(0, 3)
			sbtn.modulate = Color(0.72, 0.72, 0.78, 0.85)
		elif cd > 0.05:
			sbtn.text = "%s %.0fd" % [base_lbl.substr(0, 3), ceil(cd)]
			sbtn.modulate = Color(0.68, 0.76, 0.92, 0.88)
		else:
			sbtn.text = base_lbl
			sbtn.modulate = Color(0.76, 0.94, 1.0, 1.0) if is_magic else Color(1.0, 0.92, 0.72, 1.0)


func _refresh_quick_slots() -> void:
	for idx in range(mini(_quick_buttons.size(), GameState.quick_slots.size())):
		var slot: Dictionary = GameState.quick_slots[idx]
		var qty := int(slot.get("qty", 0))
		var short_name := str(slot.get("short_name", "Item"))
		var btn := _quick_buttons[idx]
		btn.text = "[%d]%s x%d" % [idx + 1, short_name, qty]
		btn.disabled = qty <= 0


func show_boss_bar(boss_name: String, current_hp: int, max_hp: int) -> void:
	if _boss_panel == null:
		return
	_boss_panel.visible = true
	if _boss_name_label != null:
		_boss_name_label.text = "BOSS: %s" % boss_name
	if _boss_hp_fill != null:
		var ratio := clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		_boss_hp_fill.size.x = 178.0 * ratio
	if _boss_hp_label != null:
		_boss_hp_label.text = "%d / %d" % [maxi(0, current_hp), maxi(1, max_hp)]


func hide_boss_bar() -> void:
	if _boss_panel != null:
		_boss_panel.visible = false


func _on_player_downed_changed(is_downed: bool) -> void:
	if _downed_panel == null:
		return
	_downed_panel.visible = is_downed
	if is_downed:
		_respawning = false
		var partner_online := bool(GameState.partner_state.get("online", false))
		_downed_timer = 12.0 if partner_online else 5.0


func _respawn_at_village() -> void:
	if _respawning:
		return
	_respawning = true
	GameState.apply_soft_death_penalty()
	GameState.set_pending_spawn(Vector2(176.0, 154.0))
	NetworkManager.send_ws_event(
		"change_region",
		{"target_region": "greenvale_village", "spawn_x": 176.0, "spawn_y": 154.0}
	)
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")
