extends Control

## Layar pertarungan turn-based ala JRPG (Tiket T-010 + Polish Q-002).
## Menampilkan sprite karakter & monster/Boss, animasi lunge/hit-flash, dan floating damage.

@onready var sky_rect: ColorRect = $SkyRect
@onready var horizon_band: ColorRect = $HorizonBand
@onready var ground_rect: ColorRect = $GroundRect
@onready var ground_stripe: ColorRect = $GroundStripe
@onready var turn_label: Label = $TopBar/TopMargin/TopHBox/TurnLabel
@onready var area_badge_label: Label = $TopBar/TopMargin/TopHBox/AreaBadgeLabel
@onready var battle_stage: Node2D = $StageContainer/BattleStage
@onready var floating_text_layer: Control = $StageContainer/FloatingTextLayer
@onready var log_label: RichTextLabel = $BottomDock/LogPanel/LogMargin/LogLabel
@onready var attack_btn: Button = $BottomDock/ActionBar/AttackButton
@onready var defend_btn: Button = $BottomDock/ActionBar/DefendButton
@onready var item_btn: Button = $BottomDock/ActionBar/ItemButton
@onready var escape_btn: Button = $BottomDock/ActionBar/EscapeButton
@onready var result_panel: PanelContainer = $ResultPanel
@onready var result_title: Label = $ResultPanel/Margin/VBox/ResultTitle
@onready var result_body: Label = $ResultPanel/Margin/VBox/ResultBody
@onready var return_btn: Button = $ResultPanel/Margin/VBox/ReturnButton

const BattleUnitViewScript := preload("res://scripts/battle/BattleUnitView.gd")

const REGION_SCENES: Dictionary = {
	"greenvale_village": "res://scenes/world/GreenvaleVillage.tscn",
	"shared_house": "res://scenes/world/SharedHouse.tscn",
	"whispering_forest": "res://scenes/world/WhisperingForest.tscn",
	"silverlake": "res://scenes/world/Silverlake.tscn",
	"ironpeak": "res://scenes/world/Ironpeak.tscn",
	"ancient_depths": "res://scenes/world/AncientDepthsFloor.tscn",
}

var _battle: Dictionary = {}
var _unit_views: Dictionary = {}  # actor_id -> BattleUnitView
var _selected_enemy_id: String = ""
var _is_animating: bool = false
var _pending_ended_data: Dictionary = {}
var _return_scene_path: String = "res://scenes/world/GreenvaleVillage.tscn"


func _ready() -> void:
	attack_btn.pressed.connect(_on_attack_pressed)
	defend_btn.pressed.connect(_on_defend_pressed)
	item_btn.pressed.connect(_on_item_pressed)
	escape_btn.pressed.connect(_on_escape_pressed)
	return_btn.pressed.connect(_on_return_pressed)

	GameState.battle_started.connect(_on_battle_started)
	GameState.battle_turn_resolved.connect(_on_battle_turn_resolved)
	GameState.battle_ended.connect(_on_battle_ended)
	GameState.server_error_received.connect(_on_server_error)

	result_panel.visible = false
	_set_actions_enabled(false)

	if not GameState.active_battle.is_empty():
		_battle = GameState.active_battle.duplicate(true)
		_apply_arena_theme()
		_sync_stage_units(true)
		_refresh_turn_ui()


func _on_battle_started(battle_data: Dictionary) -> void:
	var was_empty := _battle.is_empty()
	_battle = battle_data.duplicate(true)
	result_panel.visible = false
	_pending_ended_data.clear()
	_apply_arena_theme()
	_sync_stage_units(was_empty)

	if was_empty:
		_append_log("[color=#ffd166]Pertarungan dimulai![/color]")
	else:
		_append_log("[color=#7bdff2]Rekan bergabung membantu pertarungan![/color]")
	_refresh_turn_ui()


func _on_battle_turn_resolved(turn_data: Dictionary) -> void:
	var next_battle: Dictionary = turn_data.get("battle", _battle)
	var events: Array = turn_data.get("events", [])
	_set_actions_enabled(false)
	_is_animating = true

	await _play_turn_events(events)
	if not is_inside_tree():
		return

	_battle = next_battle.duplicate(true)
	_sync_stage_units(false)
	_is_animating = false

	if not _pending_ended_data.is_empty():
		var ended_copy := _pending_ended_data.duplicate(true)
		_pending_ended_data.clear()
		_show_result_modal(ended_copy)
	else:
		_refresh_turn_ui()


func _on_battle_ended(ended_data: Dictionary) -> void:
	_set_actions_enabled(false)
	if _is_animating:
		_pending_ended_data = ended_data.duplicate(true)
		return
	_show_result_modal(ended_data)


func _play_turn_events(events: Array) -> void:
	for ev in events:
		if not is_inside_tree():
			return
		var act: String = str(ev.get("action", ""))
		var actor_id: String = str(ev.get("actor_id", ""))
		var target_id: String = str(ev.get("target_id", ""))
		var actor_name := _resolve_unit_name(actor_id)
		var target_name := _resolve_unit_name(target_id)
		var actor_view: BattleUnitView = _unit_views.get(actor_id)
		var target_view: BattleUnitView = _unit_views.get(target_id)

		if act == "attack":
			var dmg: int = int(ev.get("damage", 0))
			var is_crit: bool = bool(ev.get("is_crit", false))
			var crit_txt := " [color=#ff6b6b][b]CRIT![/b][/color]" if is_crit else ""
			_append_log("%s menyerang %s: [color=#ff9f43]-%d HP[/color]%s" % [actor_name, target_name, dmg, crit_txt])

			if actor_view != null and target_view != null:
				await actor_view.play_attack_lunge(target_view.position)
				if not is_inside_tree():
					return

			if target_view != null:
				if AudioManager.has_method("play_named_sfx"):
					AudioManager.play_named_sfx("crit" if is_crit else "hit")
				var popup_txt := "CRIT! -%d" % dmg if is_crit else "-%d" % dmg
				var popup_color := Color(1.0, 0.38, 0.32) if is_crit else Color(1.0, 0.94, 0.72)
				_spawn_floating_text(target_view.get_popup_anchor(), popup_txt, popup_color, is_crit)
				if is_crit:
					_shake_stage(4.0)
				if ev.has("target_hp"):
					var max_hp := _find_unit_max_hp(target_id)
					target_view.animate_hp_to(int(ev["target_hp"]), max_hp)
				await target_view.play_hit_flash(is_crit)

		elif act == "defend":
			_append_log("[color=#70d6ff]%s bertahan (Damage -50%%).[/color]" % actor_name)
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
			if actor_view != null:
				_spawn_floating_text(actor_view.get_popup_anchor(), "GUARD -50%", Color(0.48, 0.88, 1.0), false)
				await actor_view.play_defend_effect()

		elif act == "item":
			var healed: int = int(ev.get("healed", 0))
			var revived: bool = bool(ev.get("revived", false))
			if revived:
				_append_log("[color=#ffe066]%s membangkitkan %s (+%d HP)![/color]" % [actor_name, target_name, healed])
			else:
				_append_log("[color=#69db7c]%s memulihkan %s (+%d HP).[/color]" % [actor_name, target_name, healed])
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("heal")

			if target_view != null:
				var txt := "REVIVE! +%d" % healed if revived else "+%d HP" % healed
				var col := Color(1.0, 0.88, 0.30) if revived else Color(0.40, 0.96, 0.55)
				_spawn_floating_text(target_view.get_popup_anchor(), txt, col, revived)
				if ev.has("target_hp"):
					var max_hp := _find_unit_max_hp(target_id)
					target_view.animate_hp_to(int(ev["target_hp"]), max_hp)
				await target_view.play_heal_effect(revived)

		elif act == "status_tick":
			var tick_dmg: int = int(ev.get("damage", 0))
			var eff: String = str(ev.get("effect", "poison")).to_upper()
			_append_log("[color=#da77f2]%s terkena %s: -%d HP[/color]" % [actor_name, eff, tick_dmg])
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("hit")
			if actor_view != null:
				_spawn_floating_text(actor_view.get_popup_anchor(), "-%d %s" % [tick_dmg, eff], Color(0.84, 0.48, 1.0), false)
				if ev.has("target_hp"):
					var max_hp := _find_unit_max_hp(actor_id)
					actor_view.animate_hp_to(int(ev["target_hp"]), max_hp)
				await actor_view.play_poison_effect()

		elif act == "escape":
			_append_log("[color=#a5d8ff]%s berhasil melarikan diri![/color]" % actor_name)

		await get_tree().create_timer(0.14).timeout


func _show_result_modal(ended_data: Dictionary) -> void:
	_set_actions_enabled(false)
	var outcome: String = str(ended_data.get("outcome", "victory"))
	var self_id := _get_self_id()

	# Tentukan peta tujuan kembali sesuai aturan 1C & 5A
	if outcome == "defeat":
		_return_scene_path = REGION_SCENES["greenvale_village"]
	else:
		var ret_positions: Dictionary = ended_data.get("return_positions", {})
		if ret_positions.has(self_id):
			var my_ret: Dictionary = ret_positions[self_id]
			var ret_region := str(my_ret.get("region", "greenvale_village"))
			_return_scene_path = str(REGION_SCENES.get(ret_region, REGION_SCENES["greenvale_village"]))
		else:
			var battle_region := str(_battle.get("region", "greenvale_village"))
			_return_scene_path = str(REGION_SCENES.get(battle_region, REGION_SCENES["greenvale_village"]))

	if outcome == "victory":
		if AudioManager.has_method("play_named_sfx"):
			AudioManager.play_named_sfx("victory")
		result_title.text = "MENANG!"
		result_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
		var rewards_map: Dictionary = ended_data.get("rewards_by_player", {})
		var my_reward: Dictionary = rewards_map.get(self_id, {})
		var drops: Array = my_reward.get("drops", [])
		var drop_names: PackedStringArray = PackedStringArray()
		for d in drops:
			drop_names.append("%s x%d" % [str(d.get("item_code", "")), int(d.get("quantity", 1))])
		result_body.text = "EXP: +%d  |  Gold: +%d\nItem: %s" % [
			int(my_reward.get("exp_gained", 0)),
			int(my_reward.get("gold_gained", 0)),
			", ".join(drop_names) if not drop_names.is_empty() else "-",
		]
	elif outcome == "defeat":
		result_title.text = "KALAH"
		result_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
		var pen_map: Dictionary = ended_data.get("penalties_by_player", {})
		var my_pen: Dictionary = pen_map.get(self_id, {})
		result_body.text = "Kembali ke Greenvale Village.\nPersonal Gold hilang: -%d (5%%)\nLevel, EXP & Equipment aman." % int(my_pen.get("gold_lost", 0))
	else:
		result_title.text = "BERHASIL KABUR"
		result_title.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
		result_body.text = "Kamu kembali ke peta dengan selamat."

	result_panel.visible = true


func _apply_arena_theme() -> void:
	var region := str(_battle.get("region", "whispering_forest"))
	var floor_val: Variant = _battle.get("floor", null)
	var is_boss := bool(_battle.get("is_boss", false))

	if is_boss:
		sky_rect.color = Color(0.16, 0.08, 0.18, 1.0)
		horizon_band.color = Color(0.28, 0.11, 0.20, 1.0)
		ground_rect.color = Color(0.18, 0.14, 0.22, 1.0)
		ground_stripe.color = Color(0.55, 0.20, 0.28, 0.75)
	elif region == "ancient_depths":
		sky_rect.color = Color(0.10, 0.12, 0.18, 1.0)
		horizon_band.color = Color(0.16, 0.18, 0.26, 1.0)
		ground_rect.color = Color(0.20, 0.22, 0.27, 1.0)
		ground_stripe.color = Color(0.32, 0.36, 0.44, 0.7)
	else:
		sky_rect.color = Color(0.11, 0.19, 0.24, 1.0)
		horizon_band.color = Color(0.14, 0.26, 0.22, 1.0)
		ground_rect.color = Color(0.17, 0.29, 0.19, 1.0)
		ground_stripe.color = Color(0.29, 0.44, 0.26, 0.75)

	var region_label := region.replace("_", " ").capitalize()
	if floor_val != null and int(floor_val) > 0:
		region_label += " • Lt. %d" % int(floor_val)
	if is_boss:
		region_label += " • BOSS"
	area_badge_label.text = region_label


func _sync_stage_units(instant_hp: bool) -> void:
	var players: Array = _battle.get("players", [])
	var enemies: Array = _battle.get("enemies", [])
	var active_id: String = str(_battle.get("active_actor_id", ""))
	var self_id := _get_self_id()

	# Pastikan target musuh terpilih valid dan masih hidup
	_ensure_valid_enemy_target(enemies)

	var seen_ids: Dictionary = {}

	# Posisi Party di sisi KIRI arena (480x152 stage)
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var pid := str(p.get("actor_id", ""))
		seen_ids[pid] = true
		var slot_pos := _get_party_slot_position(i, players.size())
		var view: BattleUnitView = _get_or_create_unit_view(p, self_id, slot_pos)
		view.position = slot_pos
		view.home_position = slot_pos
		view.apply_unit_state(p, pid == active_id, false, instant_hp)

	# Posisi Musuh / Boss di sisi KANAN arena
	for i in range(enemies.size()):
		var e: Dictionary = enemies[i]
		var eid := str(e.get("actor_id", ""))
		seen_ids[eid] = true
		var slot_pos := _get_enemy_slot_position(i, enemies.size(), bool(_battle.get("is_boss", false)))
		var view: BattleUnitView = _get_or_create_unit_view(e, self_id, slot_pos)
		view.position = slot_pos
		view.home_position = slot_pos
		view.apply_unit_state(e, eid == active_id, eid == _selected_enemy_id and enemies.size() > 1, instant_hp)

	# Hapus unit lama jika ada yang tidak lagi terdaftar
	for old_id in _unit_views.keys():
		if not seen_ids.has(old_id):
			var old_view: BattleUnitView = _unit_views[old_id]
			if is_instance_valid(old_view):
				old_view.queue_free()
			_unit_views.erase(old_id)


func _get_or_create_unit_view(unit: Dictionary, self_id: String, start_pos: Vector2) -> BattleUnitView:
	var uid := str(unit.get("actor_id", ""))
	if _unit_views.has(uid) and is_instance_valid(_unit_views[uid]):
		return _unit_views[uid]

	var view: BattleUnitView = BattleUnitViewScript.new()
	battle_stage.add_child(view)
	view.setup(unit, self_id, start_pos)
	view.unit_clicked.connect(_on_enemy_unit_clicked)
	_unit_views[uid] = view
	return view


func _get_party_slot_position(index: int, total: int) -> Vector2:
	if total <= 1:
		return Vector2(118.0, 88.0)
	var slots := [Vector2(104.0, 62.0), Vector2(138.0, 108.0)]
	return slots[index % slots.size()]


func _get_enemy_slot_position(index: int, total: int, is_boss: bool) -> Vector2:
	if is_boss and total == 1:
		return Vector2(356.0, 90.0)
	if total <= 1:
		return Vector2(356.0, 88.0)
	if total == 2:
		var slots2 := [Vector2(342.0, 62.0), Vector2(376.0, 108.0)]
		return slots2[index % slots2.size()]
	var slots3 := [Vector2(332.0, 54.0), Vector2(382.0, 82.0), Vector2(342.0, 112.0)]
	return slots3[index % slots3.size()]


func _refresh_turn_ui() -> void:
	var active_id: String = str(_battle.get("active_actor_id", ""))
	var self_id := _get_self_id()
	var is_active := str(_battle.get("status", "")) == "active"
	var is_my_turn: bool = (not active_id.is_empty() and active_id == self_id and is_active and not _is_animating)

	if not is_active:
		turn_label.text = "Pertarungan selesai"
	elif is_my_turn:
		turn_label.text = "Giliranmu! Pilih aksi."
		turn_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.35))
	else:
		var active_name := _resolve_unit_name(active_id)
		turn_label.text = "Giliran %s..." % active_name
		turn_label.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))

	_set_actions_enabled(is_my_turn)
	if bool(_battle.get("is_boss", false)):
		escape_btn.disabled = true
		escape_btn.text = "No Escape"
	else:
		escape_btn.text = "Escape"


func _spawn_floating_text(stage_pos: Vector2, text_value: String, color: Color, emphasize: bool = false) -> void:
	var lbl := Label.new()
	lbl.text = text_value
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.custom_minimum_size = Vector2(96, 18)
	var jitter_x := randf_range(-8.0, 8.0)
	lbl.position = stage_pos + Vector2(-48.0 + jitter_x, -6.0)
	lbl.pivot_offset = Vector2(48.0, 9.0)
	lbl.add_theme_font_size_override("font_size", 12 if emphasize else 10)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.06))
	lbl.add_theme_constant_override("outline_size", 3)
	floating_text_layer.add_child(lbl)

	if emphasize:
		lbl.scale = Vector2(1.45, 1.45)

	var tw := create_tween()
	if emphasize:
		tw.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.22)
	tw.tween_callback(lbl.queue_free)


func _shake_stage(strength: float = 4.0) -> void:
	var tw := create_tween()
	tw.tween_property(battle_stage, "position", Vector2(-strength, 1.5), 0.04)
	tw.tween_property(battle_stage, "position", Vector2(strength, -1.5), 0.04)
	tw.tween_property(battle_stage, "position", Vector2(-strength * 0.5, 0.0), 0.04)
	tw.tween_property(battle_stage, "position", Vector2.ZERO, 0.04)


func _on_enemy_unit_clicked(clicked_id: String) -> void:
	for e in _battle.get("enemies", []):
		if str(e.get("actor_id", "")) == clicked_id and not bool(e.get("is_ko", false)):
			_selected_enemy_id = clicked_id
			if AudioManager.has_method("play_named_sfx"):
				AudioManager.play_named_sfx("ui_click")
			_sync_stage_units(true)
			return


func _ensure_valid_enemy_target(enemies: Array) -> void:
	for e in enemies:
		if str(e.get("actor_id", "")) == _selected_enemy_id and not bool(e.get("is_ko", false)):
			return
	_selected_enemy_id = ""
	for e in enemies:
		if not bool(e.get("is_ko", false)):
			_selected_enemy_id = str(e.get("actor_id", ""))
			return


func _resolve_unit_name(actor_id: String) -> String:
	for p in _battle.get("players", []):
		if str(p.get("actor_id", "")) == actor_id:
			return str(p.get("name", actor_id))
	for e in _battle.get("enemies", []):
		if str(e.get("actor_id", "")) == actor_id:
			var full := str(e.get("name", actor_id))
			var idx := full.find("(")
			return full.substr(0, idx).strip_edges() if idx > 0 else full
	return actor_id


func _find_unit_max_hp(actor_id: String) -> int:
	for p in _battle.get("players", []):
		if str(p.get("actor_id", "")) == actor_id:
			return max(1, int(p.get("max_hp", 1)))
	for e in _battle.get("enemies", []):
		if str(e.get("actor_id", "")) == actor_id:
			return max(1, int(e.get("max_hp", 1)))
	return 100


func _get_self_id() -> String:
	return str(GameState.self_character.get("character_id", GameState.self_character.get("id", "")))


func _set_actions_enabled(enabled: bool) -> void:
	attack_btn.disabled = not enabled
	defend_btn.disabled = not enabled
	item_btn.disabled = not enabled
	escape_btn.disabled = not enabled


func _on_attack_pressed() -> void:
	_set_actions_enabled(false)
	NetworkManager.send_battle_action("attack", _selected_enemy_id)


func _on_defend_pressed() -> void:
	_set_actions_enabled(false)
	NetworkManager.send_battle_action("defend")


func _on_item_pressed() -> void:
	_set_actions_enabled(false)
	# Jika ada rekan KO, gunakan Revive Herb (5A), jika tidak pakai Health Potion (S)
	for p in _battle.get("players", []):
		if bool(p.get("is_ko", false)):
			NetworkManager.send_battle_action("item", str(p.get("actor_id", "")), "revive_herb")
			return
	NetworkManager.send_battle_action("item", "", "health_potion_s")


func _on_escape_pressed() -> void:
	_set_actions_enabled(false)
	NetworkManager.send_battle_action("escape")


func _on_return_pressed() -> void:
	get_tree().change_scene_to_file(_return_scene_path)


func _on_server_error(_code: String, message: String) -> void:
	_append_log("[color=#ff6b6b]%s[/color]" % message)
	_refresh_turn_ui()


func _append_log(line: String) -> void:
	log_label.append_text(line + "\n")
