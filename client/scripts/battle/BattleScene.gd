extends Control

## Layar pertarungan turn-based (Tiket T-010) dengan 4 tombol aksi, HP bar, log, dan hasil battle.

@onready var turn_label: Label = $Margin/VBox/TopBar/TurnLabel
@onready var enemies_box: VBoxContainer = $Margin/VBox/Arena/EnemiesBox
@onready var party_box: VBoxContainer = $Margin/VBox/Arena/PartyBox
@onready var log_label: RichTextLabel = $Margin/VBox/LogPanel/LogLabel
@onready var attack_btn: Button = $Margin/VBox/ActionBar/AttackButton
@onready var defend_btn: Button = $Margin/VBox/ActionBar/DefendButton
@onready var item_btn: Button = $Margin/VBox/ActionBar/ItemButton
@onready var escape_btn: Button = $Margin/VBox/ActionBar/EscapeButton
@onready var result_panel: PanelContainer = $ResultPanel
@onready var result_title: Label = $ResultPanel/Margin/VBox/ResultTitle
@onready var result_body: Label = $ResultPanel/Margin/VBox/ResultBody
@onready var return_btn: Button = $ResultPanel/Margin/VBox/ReturnButton

var _battle: Dictionary = {}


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
	if not GameState.active_battle.is_empty():
		_battle = GameState.active_battle.duplicate(true)
		_render_battle()


func _on_battle_started(battle_data: Dictionary) -> void:
	_battle = battle_data.duplicate(true)
	result_panel.visible = false
	_append_log("Pertarungan dimulai!")
	_render_battle()


func _on_battle_turn_resolved(turn_data: Dictionary) -> void:
	if turn_data.has("battle"):
		_battle = turn_data["battle"].duplicate(true)

	var events: Array = turn_data.get("events", [])
	for ev in events:
		var act: String = str(ev.get("action", ""))
		if act == "attack":
			var crit_txt := " (CRIT!)" if bool(ev.get("is_crit", false)) else ""
			_append_log("%s menyerang %s: -%d HP%s" % [
				str(ev.get("actor_id", "")),
				str(ev.get("target_id", "")),
				int(ev.get("damage", 0)),
				crit_txt,
			])
		elif act == "defend":
			_append_log("%s bertahan (Damage -50%%)." % str(ev.get("actor_id", "")))
		elif act == "item":
			if bool(ev.get("revived", false)):
				_append_log("%s membangkitkan %s (+%d HP)!" % [
					str(ev.get("actor_id", "")),
					str(ev.get("target_id", "")),
					int(ev.get("healed", 0)),
				])
			else:
				_append_log("%s memulihkan %s (+%d HP)." % [
					str(ev.get("actor_id", "")),
					str(ev.get("target_id", "")),
					int(ev.get("healed", 0)),
				])

	_render_battle()


func _on_battle_ended(ended_data: Dictionary) -> void:
	_set_actions_enabled(false)
	var outcome: String = str(ended_data.get("outcome", "victory"))
	var self_id: String = str(GameState.self_character.get("character_id", GameState.self_character.get("id", "")))

	if outcome == "victory":
		result_title.text = "MENANG!"
		var rewards_map: Dictionary = ended_data.get("rewards_by_player", {})
		var my_reward: Dictionary = rewards_map.get(self_id, {})
		var drops: Array = my_reward.get("drops", [])
		var drop_names: PackedStringArray = PackedStringArray()
		for d in drops:
			drop_names.append("%s x%d" % [str(d.get("item_code", "")), int(d.get("quantity", 1))])
		result_body.text = "EXP: +%d\nGold: +%d\nItem: %s" % [
			int(my_reward.get("exp_gained", 0)),
			int(my_reward.get("gold_gained", 0)),
			", ".join(drop_names) if not drop_names.is_empty() else "-",
		]
	elif outcome == "defeat":
		result_title.text = "KALAH"
		var pen_map: Dictionary = ended_data.get("penalties_by_player", {})
		var my_pen: Dictionary = pen_map.get(self_id, {})
		result_body.text = "Kembali ke Greenvale Village.\nPersonal Gold hilang: -%d (5%%)" % int(my_pen.get("gold_lost", 0))
	else:
		result_title.text = "BERHASIL KABUR"
		result_body.text = "Kamu kembali ke peta dengan selamat."

	result_panel.visible = true


func _render_battle() -> void:
	_clear_children(enemies_box)
	for enemy in _battle.get("enemies", []):
		enemies_box.add_child(_make_unit_row(enemy))

	_clear_children(party_box)
	for player in _battle.get("players", []):
		party_box.add_child(_make_unit_row(player))

	var active_id: String = str(_battle.get("active_actor_id", ""))
	var self_id: String = str(GameState.self_character.get("character_id", GameState.self_character.get("id", "")))
	var is_my_turn: bool = (not active_id.is_empty() and active_id == self_id and str(_battle.get("status", "")) == "active")

	turn_label.text = "Giliranmu!" if is_my_turn else "Menunggu giliran..."
	_set_actions_enabled(is_my_turn)
	if bool(_battle.get("is_boss", false)):
		escape_btn.disabled = true


func _make_unit_row(unit: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	var lbl := Label.new()
	var ko_suffix := " [KO]" if bool(unit.get("is_ko", false)) else ""
	lbl.text = "%s (%d/%d HP)%s" % [
		str(unit.get("name", "?")),
		int(unit.get("current_hp", 0)),
		int(unit.get("max_hp", 1)),
		ko_suffix,
	]
	var bar := ProgressBar.new()
	bar.max_value = max(1, int(unit.get("max_hp", 1)))
	bar.value = int(unit.get("current_hp", 0))
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(140, 10)
	box.add_child(lbl)
	box.add_child(bar)
	return box


func _set_actions_enabled(enabled: bool) -> void:
	attack_btn.disabled = not enabled
	defend_btn.disabled = not enabled
	item_btn.disabled = not enabled
	escape_btn.disabled = not enabled


func _on_attack_pressed() -> void:
	_set_actions_enabled(false)
	NetworkManager.send_battle_action("attack")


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
	get_tree().change_scene_to_file("res://scenes/world/GreenvaleVillage.tscn")


func _on_server_error(_code: String, message: String) -> void:
	_append_log("[color=red]%s[/color]" % message)
	_render_battle()


func _append_log(line: String) -> void:
	log_label.append_text(line + "\n")


func _clear_children(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()
