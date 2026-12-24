extends PanelContainer

## Pop-up notifikasi 1C (AC-005 + T-010):
## - Mode Action RPG Boss Assist: "Rekan melawan <Boss> (Lt.<N>) — [Teleport Bantu]"
## - Mode Legacy Fallback: "Rekan sedang bertarung — [Gabung Bantu]" (BattleScene)

@onready var message_label: Label = $Margin/HBox/MessageLabel
@onready var join_button: Button = $Margin/HBox/JoinButton
@onready var dismiss_button: Button = $Margin/HBox/DismissButton

var _mode: String = ""  # "boss_assist" | "legacy_battle"
var _waiting_for_transition: bool = false


func _ready() -> void:
	visible = false
	join_button.pressed.connect(_on_join_pressed)
	dismiss_button.pressed.connect(_on_dismiss_pressed)
	GameState.boss_assist_invite_received.connect(_on_boss_assist_invite)
	GameState.boss_assist_teleported.connect(_on_boss_assist_teleported)
	GameState.partner_battle_invite.connect(_on_partner_battle_invite)
	GameState.battle_started.connect(_on_battle_started)


func _on_boss_assist_invite(invite_data: Dictionary) -> void:
	var partner_name: String = str(invite_data.get("initiator_name", "Rekan"))
	var boss_name: String = str(invite_data.get("boss_name", "Boss Dungeon"))
	var floor_num: int = clampi(int(invite_data.get("floor", 5)), 1, 15)
	_mode = "boss_assist"
	_waiting_for_transition = false
	message_label.text = "%s melawan %s (Lt.%d)!" % [partner_name, boss_name, floor_num]
	join_button.text = "Teleport Bantu"
	join_button.disabled = false
	visible = true
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")


func _on_partner_battle_invite(invite_data: Dictionary) -> void:
	var partner_name: String = str(invite_data.get("initiator_name", "Rekan"))
	var boss_tag := " (BOSS!)" if bool(invite_data.get("is_boss", false)) else ""
	_mode = "legacy_battle"
	_waiting_for_transition = false
	message_label.text = "%s sedang bertarung%s" % [partner_name, boss_tag]
	join_button.text = "Gabung Bantu"
	join_button.disabled = false
	visible = true
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("interact")


func _on_join_pressed() -> void:
	_waiting_for_transition = true
	join_button.disabled = true
	if _mode == "boss_assist":
		NetworkManager.send_boss_assist_teleport()
	else:
		NetworkManager.send_battle_join_assist()


func _on_boss_assist_teleported(_payload: Dictionary) -> void:
	_waiting_for_transition = false
	visible = false
	if AudioManager.has_method("play_named_sfx"):
		AudioManager.play_named_sfx("ui_click")
	get_tree().change_scene_to_file("res://scenes/world/AncientDepthsFloor.tscn")


func _on_battle_started(_battle_data: Dictionary) -> void:
	if _mode == "legacy_battle" and _waiting_for_transition:
		_waiting_for_transition = false
		visible = false
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")


func _on_dismiss_pressed() -> void:
	_waiting_for_transition = false
	visible = false
